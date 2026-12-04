extends Node

## Автообновлятор (подключается через [autoload] как UpdateManager).
signal update_available(release_info: Dictionary)
signal up_to_date(current_version: String)
signal check_failed(error_message: String)
signal download_progress(received_bytes: int, total_bytes: int)
signal update_install_started(message: String)
signal update_install_failed(error_message: String)

const SETTINGS_PATH := "user://update_settings.cfg"
const GITHUB_LATEST_API := "https://api.github.com/repos/mwar-ru/mwai_godot/releases/latest"
const GITHUB_RELEASES_LIST_API := "https://api.github.com/repos/mwar-ru/mwai_godot/releases?per_page=5"
const GITHUB_WEB_LATEST := "https://github.com/mwar-ru/mwai_godot/releases/latest"
const GITHUB_REPO_WEB := "https://github.com/mwar-ru/mwai_godot"

var auto_check_updates: bool = true
var skipped_version: String = ""
var last_release_info: Dictionary = {}
var download_completed_100: bool = false
var last_direct_download_url: String = ""

var _api_http: HTTPRequest
var _dl_http: HTTPRequest
var _is_manual_check: bool = false
var _check_stage: int = 0 # 0 = api /latest, 1 = web /releases/latest (no rate limit), 2 = api /releases list
var _cached_etag: String = ""
var _cached_api_body: String = ""
var _pending_asset_path: String = ""
var _pending_platform: String = ""
var _pending_apk_url: String = ""
var _pending_version: String = ""
var _last_android_apk_uri: Variant = null
var _last_android_apk_fname: String = ""

func _log(msg: String) -> void:
	var logger: Node = get_node_or_null("/root/AppLogger")
	if logger != null and logger.has_method("info"):
		logger.call("info", "UpdateManager: " + msg)

func _log_err(msg: String) -> void:
	var logger: Node = get_node_or_null("/root/AppLogger")
	if logger != null and logger.has_method("error"):
		logger.call("error", "UpdateManager: " + msg)

func _ready() -> void:
	_load_prefs()
	_api_http = HTTPRequest.new()
	_api_http.use_threads = true
	_api_http.timeout = 20.0
	add_child(_api_http)
	_api_http.request_completed.connect(_on_api_completed)

	_dl_http = HTTPRequest.new()
	_dl_http.use_threads = true
	_dl_http.timeout = 300.0
	add_child(_dl_http)
	_dl_http.request_completed.connect(_on_download_completed)

	_log("готов (v%s, auto_check=%s, skipped='%s')" % [get_current_version(), str(auto_check_updates), skipped_version])
	if auto_check_updates and DisplayServer.get_name() != "headless":
		call_deferred("_schedule_startup_check")

func _schedule_startup_check() -> void:
	var t: SceneTreeTimer = get_tree().create_timer(1.5)
	await t.timeout
	if auto_check_updates:
		check_for_updates(false)

func _process(_delta: float) -> void:
	if _dl_http != null and _dl_http.get_http_client_status() == HTTPClient.STATUS_BODY:
		emit_signal("download_progress", _dl_http.get_downloaded_bytes(), _dl_http.get_body_size())

func get_current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.5.16")).strip_edges().trim_prefix("v")

static func compare_semver(a: String, b: String) -> int:
	var pa: Array[int] = _parse_semver(a)
	var pb: Array[int] = _parse_semver(b)
	for i in range(3):
		if pa[i] > pb[i]:
			return 1
		if pa[i] < pb[i]:
			return -1
	return 0

static func _parse_semver(raw: String) -> Array[int]:
	var clean: String = raw.strip_edges().trim_prefix("v").trim_prefix("V")
	if clean.find("-") != -1:
		clean = clean.split("-")[0]
	var parts: PackedStringArray = clean.split(".")
	var out: Array[int] = [0, 0, 0]
	for i in range(mini(3, parts.size())):
		out[i] = maxi(0, int(parts[i]))
	return out

func set_auto_check(enabled: bool) -> void:
	var was_disabled: bool = not auto_check_updates
	auto_check_updates = enabled
	if enabled and was_disabled:
		skipped_version = ""
	_save_prefs()
	if enabled and was_disabled:
		check_for_updates(false)

func skip_version(version_str: String) -> void:
	skipped_version = version_str.strip_edges().trim_prefix("v")
	_save_prefs()

func _request_github_api(url: String, is_web_fallback: bool = false) -> void:
	_api_http.cancel_request()
	_api_http.max_redirects = 5
	var hdr_list: Array[String] = [
		"User-Agent: mwai-godot-updater/" + get_current_version()
	]
	if is_web_fallback:
		# github.com/releases/latest с Accept: application/json не расходует лимит api.github.com (60/час)
		hdr_list.append("Accept: application/json")
	else:
		hdr_list.append("Accept: application/vnd.github+json")
		hdr_list.append("X-GitHub-Api-Version: 2022-11-28")
		if _cached_etag != "" and _cached_api_body != "":
			hdr_list.append("If-None-Match: " + _cached_etag)
	var err: int = _api_http.request(url, PackedStringArray(hdr_list), HTTPClient.METHOD_GET)
	if err != OK:
		_log_err("не удалось запустить запрос %s (код %d)" % [url, err])
		if _is_manual_check:
			emit_signal("check_failed", "Не удалось запустить HTTP-запрос (код %d)" % err)

func check_for_updates(manual: bool = false) -> void:
	_is_manual_check = manual
	_check_stage = 0
	_log("проверка обновлений (manual=%s, current=v%s)..." % [str(manual), get_current_version()])
	_request_github_api(GITHUB_LATEST_API, false)

static func _extract_header_value(headers: PackedStringArray, key_lower: String) -> String:
	for h in headers:
		var colon: int = h.find(":")
		if colon > 0 and h.substr(0, colon).strip_edges().to_lower() == key_lower:
			return h.substr(colon + 1).strip_edges()
	return ""

static func _build_fallback_assets(tag: String) -> Dictionary:
	var base: String = "%s/releases/download/%s" % [GITHUB_REPO_WEB, tag]
	return {
		"windows": "%s/mwai_godot-windows-%s.zip" % [base, tag],
		"linux": "%s/mwai_godot-linux-%s.zip" % [base, tag],
		"android": "%s/mwai_godot-android-%s.apk" % [base, tag],
	}

func _on_api_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	_log("ответ GitHub (stage=%d): result=%d, HTTP=%d, bytes=%d" % [_check_stage, result, response_code, body.size()])
	var body_text: String = body.get_string_from_utf8()

	# 304 Not Modified — используем кэшированный ответ API (не тратит лимит GitHub API)
	if _check_stage == 0 and result == HTTPRequest.RESULT_SUCCESS and response_code == 304 and _cached_api_body != "":
		body_text = _cached_api_body
		response_code = 200

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		# При 403/429 (лимит api.github.com 60 req/h) или 404/0 сразу переключаемся на github.com/releases/latest без API-лимита!
		if _check_stage == 0:
			_log("api.github.com вернул HTTP %d — переключаемся на веб-фолбэк без лимита (%s)" % [response_code, GITHUB_WEB_LATEST])
			_check_stage = 1
			_request_github_api(GITHUB_WEB_LATEST, true)
			return
		if _check_stage == 1 and response_code != 403 and response_code != 429:
			_log("переключаемся на резервный список релизов /releases?per_page=5")
			_check_stage = 2
			_request_github_api(GITHUB_RELEASES_LIST_API, false)
			return
		var err_snip: String = body_text.strip_edges().substr(0, 140)
		_log_err("ошибка проверки обновлений (stage=%d, result=%d, HTTP=%d, body=%s)" % [_check_stage, result, response_code, err_snip])
		if _is_manual_check:
			if response_code == 403 or response_code == 429:
				emit_signal("check_failed", "Лимит запросов GitHub (HTTP %d). Попробуйте через несколько минут." % response_code)
			else:
				emit_signal("check_failed", "Ошибка GitHub (HTTP %d, код %d)" % [response_code, result])
		return

	if _check_stage == 0:
		var etag: String = _extract_header_value(headers, "etag")
		if etag != "":
			_cached_etag = etag
			_cached_api_body = body_text

	var data: Dictionary = {}
	var json: JSON = JSON.new()
	if json.parse(body_text) == OK:
		if json.data is Dictionary:
			data = json.data as Dictionary
		elif json.data is Array:
			for rel_item in (json.data as Array):
				if rel_item is Dictionary and not bool((rel_item as Dictionary).get("draft", false)):
					data = rel_item as Dictionary
					break
	elif _check_stage == 1:
		# Если github.com вернул HTML вместо JSON, вытаскиваем тег из ссылки /releases/tag/vX.Y.Z
		var re_tag: RegEx = RegEx.create_from_string("/mwar-ru/mwai_godot/releases/tag/(v?[0-9]+\\.[0-9]+\\.[0-9]+[^\"'\\s</]*)")
		var m_tag: RegExMatch = re_tag.search(body_text)
		if m_tag != null:
			var found_tag: String = m_tag.get_string(1).strip_edges()
			data = {
				"tag_name": found_tag,
				"name": found_tag,
				"body": "",
				"html_url": "%s/releases/tag/%s" % [GITHUB_REPO_WEB, found_tag],
				"assets": [],
			}

	if data.is_empty():
		if _check_stage == 0:
			_check_stage = 1
			_request_github_api(GITHUB_WEB_LATEST, true)
			return
		_log("релизы не найдены")
		if _is_manual_check:
			emit_signal("up_to_date", get_current_version())
		return

	var tag: String = str(data.get("tag_name", "")).strip_edges()
	var latest: String = tag.trim_prefix("v").trim_prefix("V")
	var current: String = get_current_version()
	_log("сравнение версий: latest=%s vs current=%s" % [latest, current])

	if latest.is_empty() or compare_semver(latest, current) <= 0:
		if _is_manual_check:
			emit_signal("up_to_date", current)
		return

	if not _is_manual_check and not skipped_version.is_empty() and compare_semver(latest, skipped_version) <= 0:
		_log("версия %s пропущена пользователем (skipped=%s)" % [latest, skipped_version])
		return

	var assets_map: Dictionary = {}
	var assets_var: Variant = data.get("assets", [])
	if assets_var is Array:
		for item in (assets_var as Array):
			if not (item is Dictionary):
				continue
			var item_d: Dictionary = item as Dictionary
			var aname: String = str(item_d.get("name", "")).to_lower()
			var url: String = str(item_d.get("browser_download_url", ""))
			if url.is_empty():
				continue
			if aname.contains("windows") or aname.ends_with(".exe"):
				assets_map["windows"] = url
			elif aname.contains("linux"):
				assets_map["linux"] = url
			elif aname.contains("android") or aname.ends_with(".apk"):
				assets_map["android"] = url
			elif aname.contains("macos") or aname.ends_with(".dmg"):
				assets_map["macos"] = url

	# Если ответ пришёл с github.com/releases/latest (без массива assets) — подставляем точные URL артефактов релиза
	if assets_map.is_empty() and tag != "":
		assets_map = _build_fallback_assets(tag)

	last_release_info = {
		"tag": tag,
		"version": latest,
		"current_version": current,
		"name": str(data.get("name", tag)),
		"notes": str(data.get("body", "")).strip_edges(),
		"html_url": str(data.get("html_url", "%s/releases/tag/%s" % [GITHUB_REPO_WEB, tag])),
		"assets": assets_map,
	}
	_log("найдено обновление %s (ассеты: %s)" % [tag, str(assets_map.keys())])
	emit_signal("update_available", last_release_info)

func open_github_release_fallback() -> void:
	var target_url: String = last_direct_download_url.strip_edges()
	if target_url == "" and not last_release_info.is_empty():
		var assets: Dictionary = last_release_info.get("assets", {})
		if OS.has_feature("android") and assets.has("android"):
			target_url = str(assets["android"])
		elif OS.has_feature("windows") and assets.has("windows"):
			target_url = str(assets["windows"])
		elif OS.has_feature("linux") and assets.has("linux"):
			target_url = str(assets["linux"])
		else:
			target_url = str(last_release_info.get("html_url", GITHUB_WEB_LATEST))
	if target_url == "":
		target_url = GITHUB_WEB_LATEST
	_log("ручное открытие ссылки обновления с GitHub: " + target_url)
	OS.shell_open(target_url)

func download_and_apply_update(info: Dictionary = {}) -> void:
	var rel: Dictionary = info if not info.is_empty() else last_release_info
	if rel.is_empty():
		emit_signal("update_install_failed", "Нет данных о релизе.")
		return

	var assets: Dictionary = rel.get("assets", {})
	var html_url: String = str(rel.get("html_url", "https://github.com/mwar-ru/mwai_godot/releases"))
	last_direct_download_url = html_url

	if OS.has_feature("editor") or OS.has_feature("web"):
		download_completed_100 = true
		OS.shell_open(html_url)
		emit_signal("update_install_started", "Открыта страница релиза в браузере.")
		return

	if OS.has_feature("android"):
		var apk_url: String = str(assets.get("android", ""))
		_pending_apk_url = apk_url if apk_url != "" else html_url
		last_direct_download_url = _pending_apk_url
		_pending_version = str(rel.get("version", "latest")).strip_edges()
		if apk_url != "":
			# Проверяем наличие встроенного AndroidRuntime ДО скачивания 45+ МБ, чтобы никогда не делать двойную загрузку
			if not Engine.has_singleton("AndroidRuntime"):
				_log("AndroidRuntime отсутствует в этой сборке — сразу открываем прямую ссылку на APK в браузере")
				download_completed_100 = true
				OS.shell_open(apk_url)
				emit_signal("update_install_started", "Открыта прямая ссылка на APK в браузере (нажмите на скачанный файл для установки).")
				return
			var cached_apk: String = "user://mwai_update_android_%s.apk" % _pending_version.replace(".", "_")
			if FileAccess.file_exists(cached_apk):
				var f_chk: FileAccess = FileAccess.open(cached_apk, FileAccess.READ)
				var f_len: int = f_chk.get_length() if f_chk != null else 0
				if f_chk != null:
					f_chk.close()
				if f_len > 200000:
					_log("используем ранее скачанный Android APK (%d байт)" % f_len)
					download_completed_100 = true
					emit_signal("download_progress", f_len, f_len)
					_install_android_apk(cached_apk)
					return
			_start_desktop_download("android", apk_url, cached_apk)
			return
		download_completed_100 = true
		OS.shell_open(html_url)
		emit_signal("update_install_started", "Открыта страница релиза Android.")
		return

	if OS.has_feature("windows") and assets.has("windows"):
		last_direct_download_url = str(assets["windows"])
		_start_desktop_download("windows", str(assets["windows"]), "user://mwai_update_win.zip")
		return

	if OS.has_feature("linux") and assets.has("linux"):
		last_direct_download_url = str(assets["linux"])
		_start_desktop_download("linux", str(assets["linux"]), "user://mwai_update_linux.zip")
		return

	download_completed_100 = true
	OS.shell_open(str(assets.get("macos", html_url)))
	emit_signal("update_install_started", "Открыта ссылка на скачивание обновления.")

func has_ready_android_apk() -> bool:
	return OS.has_feature("android") and _last_android_apk_uri != null and _last_android_apk_fname != ""

func retry_android_install() -> void:
	if _last_android_apk_uri == null:
		emit_signal("update_install_failed", "Нет готового APK — скачайте обновление заново или через GitHub.")
		return
	if not _launch_android_apk_installer(_last_android_apk_uri, _last_android_apk_fname):
		emit_signal("update_install_failed", "Не удалось открыть системный установщик Android. Попробуйте «🌐 Скачать с GitHub вручную» или откройте «Загрузки/%s»." % _last_android_apk_fname)

func _start_desktop_download(platform: String, url: String, save_path: String) -> void:
	download_completed_100 = false
	_last_android_apk_uri = null
	_last_android_apk_fname = ""
	_pending_platform = platform
	_pending_asset_path = ProjectSettings.globalize_path(save_path)
	_log("скачивание (%s): %s -> %s" % [platform, url, _pending_asset_path])
	_dl_http.cancel_request()
	_dl_http.max_redirects = 8
	_dl_http.download_file = save_path
	var err: int = _dl_http.request(url, PackedStringArray(["User-Agent: mwai-godot-updater/" + get_current_version()]), HTTPClient.METHOD_GET)
	if err != OK:
		_log_err("ошибка старта скачивания (код %d)" % err)
		emit_signal("update_install_failed", "Не удалось начать загрузку обновления (код %d)" % err)

func _check_clear_java_exc(step_name: String) -> String:
	var exc: Variant = JavaClassWrapper.get_exception()
	if exc != null:
		var msg: String = str(exc)
		_log_err("Java exception at %s: %s" % [step_name, msg])
		return msg
	return ""

func _run_android_intent_ui(rt: Object, activity: Variant, intent_obj: Variant, _for_result: bool = false) -> bool:
	if activity == null or intent_obj == null:
		return false
	var launched: Array[bool] = [false]
	var run_fn: Callable = func():
		activity.startActivity(intent_obj)
		var ex: String = _check_clear_java_exc("startActivity")
		launched[0] = (ex == "")
	if rt != null and rt.has_method("createRunnableFromGodotCallable"):
		var runnable: Variant = rt.call("createRunnableFromGodotCallable", run_fn)
		if runnable != null:
			activity.runOnUiThread(runnable)
			var ui_ex: String = _check_clear_java_exc("runOnUiThread")
			return ui_ex == ""
	run_fn.call()
	return launched[0]

func _launch_android_apk_installer(apk_uri: Variant, fname: String) -> bool:
	if apk_uri == null or not Engine.has_singleton("AndroidRuntime"):
		return false
	var rt: Object = Engine.get_singleton("AndroidRuntime")
	if rt == null:
		return false
	var activity: Variant = rt.call("getActivity")
	_check_clear_java_exc("launch.getActivity")
	if activity == null:
		return false
	var uri_cls: Variant = JavaClassWrapper.wrap("android.net.Uri")
	var intent_cls: Variant = JavaClassWrapper.wrap("android.content.Intent")
	_check_clear_java_exc("launch.wrap")
	if uri_cls == null or intent_cls == null:
		return false

	# На Android 8+ (API 26+) проверяем, выдано ли нашему приложению разрешение «Установка неизвестных приложений».
	# Если разрешения нет — сразу открываем системный переключатель для нашего packageName.
	var can_install: bool = true
	var pm: Variant = activity.getPackageManager()
	_check_clear_java_exc("getPackageManager")
	if pm != null:
		var perm_res: Variant = pm.canRequestPackageInstalls()
		var perm_ex: String = _check_clear_java_exc("canRequestPackageInstalls")
		if perm_ex == "" and perm_res is bool:
			can_install = bool(perm_res)
	if not can_install:
		var pkg_name: String = str(activity.getPackageName())
		_check_clear_java_exc("getPackageName")
		var pkg_uri: Variant = uri_cls.parse("package:" + pkg_name)
		var perm_intent: Variant = intent_cls.Intent("android.settings.MANAGE_UNKNOWN_APP_SOURCES", pkg_uri)
		_check_clear_java_exc("MANAGE_UNKNOWN_APP_SOURCES")
		if perm_intent != null:
			perm_intent.addFlags(0x10000000) # FLAG_ACTIVITY_NEW_TASK
			if _run_android_intent_ui(rt, activity, perm_intent, false):
				_log("открыт экран разрешения MANAGE_UNKNOWN_APP_SOURCES для " + pkg_name)
				emit_signal("update_install_started", "Включите «Разрешить установку» в открывшихся настройках Android, вернитесь и нажмите «📦 Установить скачанный APK» (файл в «Загрузки/%s»)." % fname)
				return true

	# Основной совместимый способ на Android 8–15: ACTION_VIEW с MIME application/vnd.android.package-archive
	# и флагами FLAG_GRANT_READ_URI_PERMISSION (1) | FLAG_ACTIVITY_NEW_TASK (0x10000000).
	var inst_intent: Variant = intent_cls.Intent("android.intent.action.VIEW")
	if inst_intent != null:
		inst_intent.setDataAndType(apk_uri, "application/vnd.android.package-archive")
		inst_intent.setFlags(0x10000001)
		if _run_android_intent_ui(rt, activity, inst_intent, false):
			_log("запущен установщик ACTION_VIEW (0x10000001) для " + fname)
			emit_signal("update_install_started", "APK скачан (100%%) — открыт системный установщик Android (файл в «Загрузки/%s»). При необходимости нажмите «📦 Установить скачанный APK» или «🌐 Скачать с GitHub вручную»." % fname)
			return true
	return false

func _install_android_apk(user_apk_path: String) -> void:
	var global_apk_path: String = ProjectSettings.globalize_path(user_apk_path)
	var f_in: FileAccess = FileAccess.open(user_apk_path, FileAccess.READ)
	if f_in == null:
		_log_err("не удалось открыть скачанный APK: " + user_apk_path)
		emit_signal("update_install_failed", "Не удалось прочитать скачанный APK.")
		return
	var apk_len: int = f_in.get_length()
	f_in.close()
	if apk_len < 100000:
		_log_err("скачанный APK слишком мал (%d байт)" % apk_len)
		emit_signal("update_install_failed", "Скачанный APK повреждён или неполный.")
		return

	var saved_to_downloads: bool = false
	var saved_fname: String = ""
	var diag_reason: String = ""

	if Engine.has_singleton("AndroidRuntime"):
		var rt: Object = Engine.get_singleton("AndroidRuntime")
		if rt != null:
			var activity: Variant = rt.call("getActivity")
			_check_clear_java_exc("getActivity")
			if activity != null:
				var uri_cls: Variant = JavaClassWrapper.wrap("android.net.Uri")
				var intent_cls: Variant = JavaClassWrapper.wrap("android.content.Intent")
				var cv_cls: Variant = JavaClassWrapper.wrap("android.content.ContentValues")
				_check_clear_java_exc("wrap_base")
				if uri_cls != null and intent_cls != null and cv_cls != null:
					# 1. Сохраняем APK в публичный MediaStore.Downloads
					var resolver: Variant = activity.getContentResolver()
					var dl_uris: Array = []
					var u_prim: Variant = uri_cls.parse("content://media/external_primary/downloads")
					if u_prim != null:
						dl_uris.append(u_prim)
					var u_ext: Variant = uri_cls.parse("content://media/external/downloads")
					if u_ext != null:
						dl_uris.append(u_ext)
					_check_clear_java_exc("parse_dl_uris")

					if resolver != null and dl_uris.size() > 0:
						var ver_tag: String = _pending_version if _pending_version != "" else "latest"
						var fname: String = "mwai_godot-%s-%d.apk" % [ver_tag, int(Time.get_unix_time_from_system())]
						var out_uri: Variant = null
						var used_pending: bool = false
						for cand_uri in dl_uris:
							var vals: Variant = cv_cls.ContentValues()
							if vals != null:
								vals.put("_display_name", fname)
								vals.put("mime_type", "application/vnd.android.package-archive")
								vals.put("relative_path", "Download/")
								vals.put("is_pending", 1)
								out_uri = resolver.insert(cand_uri, vals)
								_check_clear_java_exc("insert_pending")
								if out_uri != null:
									used_pending = true
									break
							var vals2: Variant = cv_cls.ContentValues()
							if vals2 != null:
								vals2.put("_display_name", fname)
								vals2.put("mime_type", "application/vnd.android.package-archive")
								vals2.put("relative_path", "Download/")
								out_uri = resolver.insert(cand_uri, vals2)
								_check_clear_java_exc("insert_rel")
								if out_uri != null:
									used_pending = false
									break
							var vals3: Variant = cv_cls.ContentValues()
							if vals3 != null:
								vals3.put("_display_name", fname)
								vals3.put("mime_type", "application/vnd.android.package-archive")
								out_uri = resolver.insert(cand_uri, vals3)
								_check_clear_java_exc("insert_min")
								if out_uri != null:
									used_pending = false
									break

						if out_uri != null:
							var os_stream: Variant = resolver.openOutputStream(out_uri)
							_check_clear_java_exc("openOutputStream")
							if os_stream != null:
								var copied_ok: bool = false
								var fis_cls: Variant = JavaClassWrapper.wrap("java.io.FileInputStream")
								var fu_cls: Variant = JavaClassWrapper.wrap("android.os.FileUtils")
								if fis_cls != null and fu_cls != null:
									var fis: Variant = fis_cls.FileInputStream(global_apk_path)
									if fis != null:
										fu_cls.copy(fis, os_stream)
										var copy_ex: String = _check_clear_java_exc("FileUtils.copy")
										fis.close()
										copied_ok = (copy_ex == "")
								if not copied_ok:
									var f_rd: FileAccess = FileAccess.open(user_apk_path, FileAccess.READ)
									if f_rd != null:
										var apk_bytes: PackedByteArray = f_rd.get_buffer(f_rd.get_length())
										f_rd.close()
										var chunk_sz: int = 65536
										var off: int = 0
										var total_sz: int = apk_bytes.size()
										while off < total_sz:
											var end_off: int = mini(off + chunk_sz, total_sz)
											os_stream.write(apk_bytes.slice(off, end_off))
											off = end_off
										var wr_ex: String = _check_clear_java_exc("stream_write")
										copied_ok = (total_sz > 0 and wr_ex == "")
								os_stream.flush()
								os_stream.close()
								_check_clear_java_exc("stream_close")

								if copied_ok and used_pending:
									var fin_vals: Variant = cv_cls.ContentValues()
									if fin_vals != null:
										fin_vals.put("is_pending", 0)
										resolver.update(out_uri, fin_vals, null, null)
										_check_clear_java_exc("clear_is_pending")

								if copied_ok:
									saved_to_downloads = true
									saved_fname = fname
									_last_android_apk_uri = out_uri
									_last_android_apk_fname = fname
									_log("APK сохранён в MediaStore.Downloads: " + fname)
									if _launch_android_apk_installer(out_uri, fname):
										return
									diag_reason = "installer_intent_failed"
								else:
									diag_reason = "copy_failed"
							else:
								diag_reason = "openOutputStream=null"
						else:
							diag_reason = "MediaStore.insert=null"

					# 2. Резервное копирование в папку Download напрямую, если MediaStore отказал
					if not saved_to_downloads:
						var dl_dir: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
						if dl_dir != "":
							var ver_tag2: String = _pending_version if _pending_version != "" else "latest"
							var direct_name: String = "mwai_godot-%s.apk" % ver_tag2
							var direct_path: String = dl_dir.path_join(direct_name)
							var f_src: FileAccess = FileAccess.open(user_apk_path, FileAccess.READ)
							var f_dst: FileAccess = FileAccess.open(direct_path, FileAccess.WRITE)
							if f_src != null and f_dst != null:
								f_dst.store_buffer(f_src.get_buffer(f_src.get_length()))
								f_dst.close()
								f_src.close()
								saved_to_downloads = true
								saved_fname = direct_name
								_log("APK сохранён напрямую в Downloads: " + direct_path)
							else:
								if f_src != null:
									f_src.close()
								if f_dst != null:
									f_dst.close()

					if saved_to_downloads:
						var dl_view: Variant = intent_cls.Intent("android.intent.action.VIEW_DOWNLOADS")
						if dl_view != null:
							dl_view.addFlags(0x10000000)
							_run_android_intent_ui(rt, activity, dl_view, false)
						emit_signal("update_install_started", "APK (100%%) сохранён в «Загрузки/%s» — выберите его для установки или нажмите «🌐 Скачать с GitHub вручную»." % saved_fname)
						return
				else:
					diag_reason = "JavaClassWrapper_base=null"
			else:
				diag_reason = "getActivity=null"
		else:
			diag_reason = "AndroidRuntime=null"
	else:
		diag_reason = "no_AndroidRuntime"

	_log_err("встроенная установка Android не сработала (%s)" % diag_reason)
	emit_signal("update_install_failed", "Не удалось открыть установщик (%s). Нажмите «🌐 Скачать с GitHub вручную» ниже." % diag_reason)

static func _ps_quote(p: String) -> String:
	return p.replace("/", "\\").replace("'", "''")

func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_log("загрузка завершена: result=%d, HTTP=%d" % [result, response_code])
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_log_err("ошибка скачивания (result=%d, HTTP=%d)" % [result, response_code])
		emit_signal("update_install_failed", "Ошибка скачивания обновления (HTTP %d, код %d)" % [response_code, result])
		return

	download_completed_100 = true
	var dl_total: int = maxi(1, _dl_http.get_downloaded_bytes())
	emit_signal("download_progress", dl_total, dl_total)

	if _pending_platform == "android":
		var dl_file: String = _dl_http.download_file
		_install_android_apk(dl_file)
		return

	var exe_path: String = OS.get_executable_path()
	var app_dir: String = exe_path.get_base_dir()
	var pid: int = OS.get_process_id()

	if _pending_platform == "windows":
		var script_path: String = ProjectSettings.globalize_path("user://apply_update.ps1").replace("/", "\\")
		var log_path: String = ProjectSettings.globalize_path("user://apply_update.log")
		var ps_lines: PackedStringArray = PackedStringArray([
			"$ErrorActionPreference = 'Stop'",
			"$zip = '%s'" % _ps_quote(_pending_asset_path),
			"$dst = '%s'" % _ps_quote(app_dir),
			"$exe = '%s'" % _ps_quote(exe_path),
			"$log = '%s'" % _ps_quote(log_path),
			"\"$(Get-Date) Waiting for PID %d...\" | Out-File -FilePath $log -Encoding utf8" % pid,
			"Start-Sleep -Milliseconds 800",
			"while (Get-Process -Id %d -ErrorAction SilentlyContinue) { Start-Sleep -Milliseconds 300 }" % pid,
			"$ok = $false",
			"for ($i = 0; $i -lt 8; $i++) {",
			"  try {",
			"    Expand-Archive -LiteralPath $zip -DestinationPath $dst -Force",
			"    $ok = $true",
			"    break",
			"  } catch {",
			"    \"Retry $($i+1): $($_.Exception.Message)\" | Add-Content -Path $log -Encoding utf8",
			"    Start-Sleep -Milliseconds 600",
			"  }",
			"}",
			"if ($ok) {",
			"  \"Extracted OK\" | Add-Content -Path $log -Encoding utf8",
			"  Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue",
			"}",
			"Start-Process -FilePath $exe -WorkingDirectory $dst"
		])
		var f: FileAccess = FileAccess.open("user://apply_update.ps1", FileAccess.WRITE)
		if f:
			f.store_string("\r\n".join(ps_lines) + "\r\n")
			f.close()
			_log("запуск PowerShell обновления: " + script_path)
			OS.create_process("powershell.exe", PackedStringArray(["-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden", "-File", script_path]))
			emit_signal("update_install_started", "Обновление загружено. Перезапускаем приложение…")
			get_tree().quit()
			return

	elif _pending_platform == "linux":
		var sh_path: String = ProjectSettings.globalize_path("user://apply_update.sh")
		var sh: String = "#!/bin/sh\nwhile kill -0 %d 2>/dev/null; do sleep 0.3; done\nunzip -o \"%s\" -d \"%s\"\nrm -f \"%s\"\nchmod +x \"%s\"\n\"%s\" &\n" % [pid, _pending_asset_path, app_dir, _pending_asset_path, exe_path, exe_path]
		var f: FileAccess = FileAccess.open("user://apply_update.sh", FileAccess.WRITE)
		if f:
			f.store_string(sh)
			f.close()
			_log("запуск sh обновления: " + sh_path)
			OS.create_process("/bin/sh", PackedStringArray([sh_path]))
			emit_signal("update_install_started", "Обновление загружено. Перезапускаем приложение…")
			get_tree().quit()
			return

	emit_signal("update_install_failed", "Не удалось запустить скрипт установки обновления.")

func _load_prefs() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		auto_check_updates = bool(cfg.get_value("updater", "auto_check", true))
		skipped_version = str(cfg.get_value("updater", "skipped_version", ""))

func _save_prefs() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("updater", "auto_check", auto_check_updates)
	cfg.set_value("updater", "skipped_version", skipped_version)
	cfg.save(SETTINGS_PATH)

extends Node

## Автообновлятор (подключается через [autoload] как UpdateManager).
signal update_available(release_info: Dictionary)
signal up_to_date(current_version: String)
signal check_failed(error_message: String)
signal download_progress(received_bytes: int, total_bytes: int)
signal update_install_started(message: String)
signal update_install_failed(error_message: String)

const SETTINGS_PATH := "user://update_settings.cfg"
const GITHUB_MANIFEST_URL := "https://github.com/mwar-ru/mwai_godot/releases/latest/download/release-manifest.json"
const GITHUB_LATEST_API := "https://api.github.com/repos/mwar-ru/mwai_godot/releases/latest"
const GITHUB_RELEASES_LIST_API := "https://api.github.com/repos/mwar-ru/mwai_godot/releases?per_page=5"
const GITHUB_WEB_LATEST := "https://github.com/mwar-ru/mwai_godot/releases/latest"
const GITHUB_REPO_WEB := "https://github.com/mwar-ru/mwai_godot"
const API_FALLBACK_TTL_SEC: int = 21600 # 6 часов между автоматическими резервными обращениями к api.github.com

var auto_check_updates: bool = true
var skipped_version: String = ""
var last_release_info: Dictionary = {}
var download_completed_100: bool = false
var last_direct_download_url: String = ""
var last_auto_check_unix: int = 0
var rate_limit_until_unix: int = 0
var last_announced_release_tag: String = ""
var last_seen_app_version: String = ""
var pending_patch_notes_from_version: String = ""

var _api_http: HTTPRequest = null
var _dl_http: HTTPRequest = null
var _api_req_token: int = 0
var _dl_req_token: int = 0
var _dl_active: bool = false
var _dl_attempt: int = 0
var _dl_url: String = ""
var _dl_save_path: String = ""
var _dl_last_bytes: int = 0
var _dl_last_activity_ms: int = 0
var _is_manual_check: bool = false
var _check_stage: int = 0 # 0 = release-manifest.json (no API limit), 1 = web /releases/latest JSON, 2 = api /latest (ETag), 3 = api /releases
var _cached_etag: String = ""
var _cached_api_body: String = ""
var _pending_asset_path: String = ""
var _pending_platform: String = ""
var _pending_apk_url: String = ""
var _pending_version: String = ""
var _last_android_apk_uri: Variant = null
var _last_android_apk_fname: String = ""
var _last_android_apk_user_path: String = ""
var _waiting_for_install_permission: bool = false

func _log(msg: String) -> void:
	var logger: Node = get_node_or_null("/root/AppLogger")
	if logger != null and logger.has_method("info"):
		logger.call("info", "UpdateManager: " + msg)

func _log_err(msg: String) -> void:
	var logger: Node = get_node_or_null("/root/AppLogger")
	if logger != null and logger.has_method("err"):
		logger.call("err", "UpdateManager: " + msg)

func _recreate_api_http(use_thr: bool = false) -> HTTPRequest:
	_api_req_token += 1
	var tok: int = _api_req_token
	if _api_http != null and is_instance_valid(_api_http):
		_api_http.cancel_request()
		remove_child(_api_http)
		_api_http.queue_free()
	_api_http = HTTPRequest.new()
	_api_http.use_threads = use_thr
	_api_http.timeout = 20.0
	_api_http.max_redirects = 10
	add_child(_api_http)
	_api_http.request_completed.connect(func(res: int, code: int, hdrs: PackedStringArray, body: PackedByteArray):
		if tok != _api_req_token:
			return
		_on_api_completed(res, code, hdrs, body)
	)
	return _api_http

func _recreate_dl_http(use_thr: bool = true) -> HTTPRequest:
	_dl_req_token += 1
	var tok: int = _dl_req_token
	if _dl_http != null and is_instance_valid(_dl_http):
		_dl_http.cancel_request()
		remove_child(_dl_http)
		_dl_http.queue_free()
	_dl_http = HTTPRequest.new()
	_dl_http.use_threads = use_thr
	_dl_http.accept_gzip = false
	_dl_http.timeout = 180.0
	_dl_http.max_redirects = 12
	_dl_http.set_tls_options(TLSOptions.client())
	add_child(_dl_http)
	_dl_http.request_completed.connect(func(res: int, code: int, hdrs: PackedStringArray, body: PackedByteArray):
		if tok != _dl_req_token:
			return
		_on_download_completed(res, code, hdrs, body)
	)
	return _dl_http

func _ready() -> void:
	_load_prefs()
	var cur_v: String = get_current_version()
	if last_seen_app_version != "" and compare_semver(cur_v, last_seen_app_version) > 0:
		pending_patch_notes_from_version = last_seen_app_version
		_log("обнаружено обновление с v%s до v%s — откроем Patch Notes" % [last_seen_app_version, cur_v])
	if last_seen_app_version != cur_v:
		last_seen_app_version = cur_v
		_save_prefs()
	_log("готов (v%s, auto_check=%s, skipped='%s')" % [cur_v, str(auto_check_updates), skipped_version])
	if auto_check_updates and DisplayServer.get_name() != "headless":
		call_deferred("_schedule_startup_check")

func consume_post_update_patch_notes_from() -> String:
	var prev_v: String = pending_patch_notes_from_version.strip_edges()
	pending_patch_notes_from_version = ""
	return prev_v

func _schedule_startup_check() -> void:
	var t: SceneTreeTimer = get_tree().create_timer(1.5)
	await t.timeout
	if auto_check_updates:
		check_for_updates(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _waiting_for_install_permission and OS.has_feature("android"):
			_waiting_for_install_permission = false
			call_deferred("_resume_android_install_after_permission")

func _resume_android_install_after_permission() -> void:
	if _last_android_apk_uri == null or not Engine.has_singleton("AndroidRuntime"):
		return
	var rt: Object = Engine.get_singleton("AndroidRuntime")
	if rt == null:
		return
	var activity: Variant = rt.call("getActivity")
	_check_clear_java_exc("resume.getActivity")
	if activity == null:
		return
	var perm_state: int = _can_android_request_package_installs(activity)
	_log("возврат из настроек Android: canRequestPackageInstalls=%d" % perm_state)
	if perm_state == 1:
		_launch_android_apk_installer(_last_android_apk_uri, _last_android_apk_fname)

func _process(_delta: float) -> void:
	if _dl_active and _dl_http != null and is_instance_valid(_dl_http):
		var st: int = _dl_http.get_http_client_status()
		var got_b: int = _dl_http.get_downloaded_bytes()
		var tot_b: int = _dl_http.get_body_size()
		var now_ms: int = Time.get_ticks_msec()
		if got_b > _dl_last_bytes:
			_dl_last_bytes = got_b
			_dl_last_activity_ms = now_ms
		if st == HTTPClient.STATUS_BODY or got_b > 0:
			emit_signal("download_progress", got_b, tot_b)
		if now_ms - _dl_last_activity_ms > 22000:
			_log_err("таймаут ожидания данных при скачивании (попытка %d, получено %d байт, status=%d)" % [_dl_attempt, got_b, st])
			_retry_or_fail_download("Превышено время ожидания ответа от GitHub")

func get_current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.8.11")).strip_edges().trim_prefix("v")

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
		last_auto_check_unix = 0
	_save_prefs()
	if enabled and was_disabled:
		check_for_updates(false)

func skip_version(version_str: String) -> void:
	skipped_version = version_str.strip_edges().trim_prefix("v")
	_save_prefs()

func has_announced_release(tag_str: String) -> bool:
	var norm: String = tag_str.strip_edges().to_lower()
	return norm != "" and last_announced_release_tag.strip_edges().to_lower() == norm

func mark_release_announced(tag_str: String) -> void:
	var norm: String = tag_str.strip_edges()
	if norm == "":
		return
	last_announced_release_tag = norm
	_save_prefs()

func _request_github_api(url: String, is_web_or_manifest: bool = false) -> void:
	var req: HTTPRequest = _recreate_api_http(false)
	var hdr_list: Array[String] = [
		"User-Agent: mwai-godot-updater/" + get_current_version(),
		"Cache-Control: no-cache",
		"Connection: close",
	]
	if is_web_or_manifest:
		# release-manifest.json и github.com/releases/latest не расходуют лимит api.github.com (60/час по IP)
		hdr_list.append("Accept: application/json")
	else:
		hdr_list.append("Accept: application/vnd.github+json")
		hdr_list.append("X-GitHub-Api-Version: 2022-11-28")
		if not _is_manual_check and _cached_etag != "" and _cached_api_body != "":
			hdr_list.append("If-None-Match: " + _cached_etag)
	var err: int = req.request(url, PackedStringArray(hdr_list), HTTPClient.METHOD_GET)
	if err != OK:
		_log_err("не удалось запустить запрос %s (код %d)" % [url, err])
		if _is_manual_check:
			emit_signal("check_failed", "Не удалось запустить HTTP-запрос (код %d)" % err)

func check_for_updates(manual: bool = false) -> void:
	_is_manual_check = manual
	if manual:
		_cached_etag = ""
		_cached_api_body = ""
	_check_stage = 0
	_log("проверка обновлений (manual=%s, current=v%s)..." % [str(manual), get_current_version()])
	# Стадия 0: release-manifest.json через releases/latest/download (без лимита GitHub API — выполняется при каждом запуске)
	_request_github_api(GITHUB_MANIFEST_URL, true)

static func _extract_header_value(headers: PackedStringArray, key_lower: String) -> String:
	for h in headers:
		var colon: int = h.find(":")
		if colon > 0 and h.substr(0, colon).strip_edges().to_lower() == key_lower:
			return h.substr(colon + 1).strip_edges()
	return ""

func _record_rate_limit(headers: PackedStringArray) -> int:
	var now_unix: int = int(Time.get_unix_time_from_system())
	var retry_after: int = int(_extract_header_value(headers, "retry-after"))
	var reset_unix: int = int(_extract_header_value(headers, "x-ratelimit-reset"))
	var target: int = now_unix + 900
	if retry_after > 0:
		target = now_unix + retry_after
	elif reset_unix > now_unix:
		target = reset_unix + 5
	rate_limit_until_unix = maxi(rate_limit_until_unix, target)
	_save_prefs()
	return maxi(1, int(ceil(float(rate_limit_until_unix - now_unix) / 60.0)))

static func _build_fallback_assets(tag: String) -> Dictionary:
	var clean_tag: String = tag.strip_edges()
	if clean_tag == "":
		return {}
	var base: String = "%s/releases/download/%s" % [GITHUB_REPO_WEB, clean_tag]
	return {
		"windows": "%s/mwai_godot-windows-%s.zip" % [base, clean_tag],
		"linux": "%s/mwai_godot-linux-%s.zip" % [base, clean_tag],
		"android": "%s/mwai_godot-android-%s.apk" % [base, clean_tag],
	}

func _on_api_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	_log("ответ GitHub (stage=%d): result=%d, HTTP=%d, bytes=%d" % [_check_stage, result, response_code, body.size()])
	var body_text: String = body.get_string_from_utf8()

	# 304 Not Modified на стадии API — используем кэшированный ответ API
	if _check_stage == 2 and result == HTTPRequest.RESULT_SUCCESS and response_code == 304 and _cached_api_body != "":
		body_text = _cached_api_body
		response_code = 200

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		# Переход к следующей резервной стадии строго через call_deferred, чтобы не поймать ERR_BUSY на HTTPRequest(use_threads=true)
		if _check_stage == 0:
			_log("release-manifest.json недоступен (HTTP %d, result=%d) — пробуем github.com/releases/latest" % [response_code, result])
			_check_stage = 1
			call_deferred("_request_github_api", GITHUB_WEB_LATEST, true)
			return
		if _check_stage == 1:
			var now_u: int = int(Time.get_unix_time_from_system())
			if rate_limit_until_unix > now_u:
				_log("api.github.com на паузе rate-limit — пропускаем переход на stage 2")
				if _is_manual_check:
					var wait_m: int = maxi(1, int(ceil(float(rate_limit_until_unix - now_u) / 60.0)))
					emit_signal("check_failed", "Лимит GitHub API активен (~%d мин.). Откройте %s" % [wait_m, GITHUB_WEB_LATEST])
				return
			if not _is_manual_check and last_auto_check_unix > 0 and (now_u - last_auto_check_unix) < API_FALLBACK_TTL_SEC:
				_log("резервный переход на api.github.com пропущен по 6ч TTL (прошло %d сек)" % (now_u - last_auto_check_unix))
				return
			if not _is_manual_check:
				last_auto_check_unix = now_u
				_save_prefs()
			_log("веб-проверка github.com вернула HTTP %d (result=%d) — переключаемся на api.github.com/releases/latest" % [response_code, result])
			_check_stage = 2
			call_deferred("_request_github_api", GITHUB_LATEST_API, false)
			return
		if response_code == 403 or response_code == 429:
			var wait_min: int = _record_rate_limit(headers)
			_log_err("GitHub rate limit HTTP %d (пауза ~%d мин.)" % [response_code, wait_min])
			if _is_manual_check:
				emit_signal("check_failed", "Лимит запросов GitHub (HTTP %d). Повторите через ~%d мин. или откройте %s" % [response_code, wait_min, GITHUB_WEB_LATEST])
			return
		if _check_stage == 2:
			_log("переключаемся на резервный список релизов /releases?per_page=5")
			_check_stage = 3
			call_deferred("_request_github_api", GITHUB_RELEASES_LIST_API, false)
			return
		var err_snip: String = body_text.strip_edges().substr(0, 140)
		_log_err("ошибка проверки обновлений (stage=%d, result=%d, HTTP=%d, body=%s)" % [_check_stage, result, response_code, err_snip])
		if _is_manual_check:
			emit_signal("check_failed", "Ошибка GitHub (HTTP %d, код %d)" % [response_code, result])
		return

	if _check_stage == 2:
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
		var re_tag: RegEx = RegEx.create_from_string("/mwar-ru/mwai_godot/releases/tag/(v?[0-9]+\\.[0-9]+\\.[0-9]+[^\"'\\s</\\\\]*)")
		var m_tag: RegExMatch = re_tag.search(body_text)
		if m_tag != null:
			var found_tag: String = m_tag.get_string(1).strip_edges().trim_suffix("\\")
			data = {
				"tag_name": found_tag,
				"name": found_tag,
				"body": "",
				"html_url": "%s/releases/tag/%s" % [GITHUB_REPO_WEB, found_tag],
				"assets": [],
			}

	var parsed_tag: String = str(data.get("tag_name", data.get("tag", ""))).strip_edges()
	if data.is_empty() or parsed_tag == "":
		if _check_stage == 0:
			_check_stage = 1
			call_deferred("_request_github_api", GITHUB_WEB_LATEST, true)
			return
		if _check_stage == 1:
			var now_u2: int = int(Time.get_unix_time_from_system())
			if rate_limit_until_unix > now_u2:
				_log("api.github.com на паузе rate-limit — пропускаем переход на stage 2")
				return
			if not _is_manual_check and last_auto_check_unix > 0 and (now_u2 - last_auto_check_unix) < API_FALLBACK_TTL_SEC:
				_log("резервный переход на api.github.com пропущен по 6ч TTL (прошло %d сек)" % (now_u2 - last_auto_check_unix))
				return
			if not _is_manual_check:
				last_auto_check_unix = now_u2
				_save_prefs()
			_check_stage = 2
			call_deferred("_request_github_api", GITHUB_LATEST_API, false)
			return
		if _check_stage == 2:
			_check_stage = 3
			call_deferred("_request_github_api", GITHUB_RELEASES_LIST_API, false)
			return
		_log("релизы не найдены")
		if _is_manual_check:
			emit_signal("up_to_date", get_current_version())
		return

	var tag: String = parsed_tag
	var latest: String = tag.trim_prefix("v").trim_prefix("V")
	var current: String = get_current_version()
	_log("сравнение версий: latest=%s vs current=%s" % [latest, current])

	if latest.is_empty() or compare_semver(latest, current) <= 0:
		last_release_info.clear()
		download_completed_100 = false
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
			var url: String = str(item_d.get("browser_download_url", item_d.get("url", "")))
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
	elif assets_var is Dictionary:
		var ad: Dictionary = assets_var as Dictionary
		for plat_k in ["windows", "linux", "android", "macos"]:
			var pv: Variant = ad.get(plat_k, null)
			if pv is Dictionary:
				var pu: String = str((pv as Dictionary).get("url", "")).strip_edges()
				if pu != "":
					assets_map[plat_k] = pu
			elif pv is String and str(pv).strip_edges() != "":
				assets_map[plat_k] = str(pv).strip_edges()

	# Дополняем любые отсутствующие платформенные URL из точных шаблонов релиза (на случай частичного манифеста/выкладки)
	if tag != "":
		var fb_assets: Dictionary = _build_fallback_assets(tag)
		for fk in fb_assets.keys():
			if not assets_map.has(fk) or str(assets_map[fk]).strip_edges() == "":
				assets_map[fk] = fb_assets[fk]

	var prev_tag: String = str(last_release_info.get("tag", ""))
	if prev_tag != tag:
		download_completed_100 = false
	last_release_info = {
		"tag": tag,
		"version": latest,
		"current_version": current,
		"name": str(data.get("name", tag)),
		"notes": str(data.get("body", data.get("notes", ""))).strip_edges(),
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
				if _is_valid_apk_file(cached_apk):
					var f_chk: FileAccess = FileAccess.open(cached_apk, FileAccess.READ)
					var f_len: int = f_chk.get_length() if f_chk != null else 0
					if f_chk != null:
						f_chk.close()
					_log("используем ранее скачанный валидный Android APK (%d байт)" % f_len)
					download_completed_100 = true
					emit_signal("download_progress", f_len, f_len)
					_install_android_apk(cached_apk)
					return
				else:
					DirAccess.remove_absolute(ProjectSettings.globalize_path(cached_apk))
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
		if _last_android_apk_user_path != "" and _is_valid_apk_file(_last_android_apk_user_path):
			_install_android_apk(_last_android_apk_user_path)
			return
		emit_signal("update_install_failed", "Нет готового APK — скачайте обновление заново или через GitHub.")
		return
	if not _launch_android_apk_installer(_last_android_apk_uri, _last_android_apk_fname):
		emit_signal("update_install_failed", "Не удалось открыть системный установщик Android. Попробуйте «🌐 Скачать с GitHub вручную» или откройте «Загрузки/%s»." % _last_android_apk_fname)

func _start_desktop_download(platform: String, url: String, save_path: String) -> void:
	download_completed_100 = false
	_last_android_apk_uri = null
	_last_android_apk_fname = ""
	_pending_platform = platform
	_dl_url = url
	_dl_save_path = save_path
	_dl_attempt = 0
	_pending_asset_path = ProjectSettings.globalize_path(save_path)
	_begin_download_attempt(true)

func _begin_download_attempt(use_thr: bool) -> void:
	_dl_attempt += 1
	_dl_active = true
	_dl_last_bytes = 0
	_dl_last_activity_ms = Time.get_ticks_msec()
	if _pending_asset_path != "" and FileAccess.file_exists(_pending_asset_path):
		DirAccess.remove_absolute(_pending_asset_path)
	_log("скачивание (%s, попытка %d, threads=%s): %s -> %s" % [_pending_platform, _dl_attempt, str(use_thr), _dl_url, _pending_asset_path])
	var req: HTTPRequest = _recreate_dl_http(use_thr)
	req.download_file = _dl_save_path
	var hdrs: PackedStringArray = PackedStringArray([
		"User-Agent: mwai-godot-updater/" + get_current_version(),
		"Accept: application/octet-stream, */*",
		"Cache-Control: no-cache",
		"Connection: close",
	])
	var err: int = req.request(_dl_url, hdrs, HTTPClient.METHOD_GET)
	if err != OK:
		_log_err("ошибка старта скачивания (попытка %d, код %d)" % [_dl_attempt, err])
		_retry_or_fail_download("Не удалось начать загрузку обновления (код %d)" % err)

func _retry_or_fail_download(reason: String) -> void:
	_dl_active = false
	if _dl_http != null and is_instance_valid(_dl_http):
		_dl_http.cancel_request()
	if _dl_attempt < 2 and _dl_url != "" and _dl_save_path != "":
		_log("повтор скачивания без фонового потока (non-threaded retry) после ошибки: " + reason)
		call_deferred("_begin_download_attempt", false)
		return
	download_completed_100 = false
	emit_signal("update_install_failed", reason)

static func _is_valid_zip_archive(path: String) -> bool:
	if path == "" or not FileAccess.file_exists(path):
		return false
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var flen: int = f.get_length()
	var hdr: PackedByteArray = f.get_buffer(4)
	f.close()
	if flen < 100000 or hdr.size() < 4:
		return false
	return hdr[0] == 0x50 and hdr[1] == 0x4B and (hdr[2] == 0x03 or hdr[2] == 0x05)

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

func _is_valid_apk_file(path: String) -> bool:
	if path == "" or not FileAccess.file_exists(path):
		return false
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var flen: int = f.get_length()
	var hdr: PackedByteArray = f.get_buffer(4)
	f.close()
	# Настоящий Godot Android APK > 500 КБ и обязан начинаться с ZIP-сигнатуры PK 03 04
	if flen < 500000 or hdr.size() < 4:
		return false
	return hdr[0] == 0x50 and hdr[1] == 0x4B and hdr[2] == 0x03 and hdr[3] == 0x04

func _copy_file_bytes(src_path: String, dst_path: String) -> bool:
	var f_src: FileAccess = FileAccess.open(src_path, FileAccess.READ)
	if f_src == null:
		return false
	var f_dst: FileAccess = FileAccess.open(dst_path, FileAccess.WRITE)
	if f_dst == null:
		f_src.close()
		return false
	var chunk_sz: int = 262144
	while not f_src.eof_reached():
		var buf: PackedByteArray = f_src.get_buffer(chunk_sz)
		if buf.size() > 0:
			f_dst.store_buffer(buf)
	f_dst.flush()
	f_dst.close()
	f_src.close()
	return _is_valid_apk_file(dst_path)

func _can_android_request_package_installs(activity: Variant) -> int:
	if activity == null:
		return -1
	var pm: Variant = activity.getPackageManager()
	_check_clear_java_exc("getPackageManager")
	if pm == null:
		return -1
	var perm_res: Variant = pm.canRequestPackageInstalls()
	var perm_ex: String = _check_clear_java_exc("canRequestPackageInstalls")
	if perm_ex == "" and perm_res != null:
		return 1 if bool(perm_res) else 0
	return -1

func _build_android_fileprovider_uri(activity: Variant, user_apk_path: String, fname: String) -> Variant:
	var fp_cls: Variant = JavaClassWrapper.wrap("androidx.core.content.FileProvider")
	var file_cls: Variant = JavaClassWrapper.wrap("java.io.File")
	_check_clear_java_exc("wrap_FileProvider")
	if fp_cls == null or file_cls == null:
		return null
	var pkg_name: String = str(activity.getPackageName())
	_check_clear_java_exc("fp.getPackageName")
	if pkg_name == "":
		return null
	var authority: String = pkg_name + ".fileprovider"
	var global_apk_path: String = ProjectSettings.globalize_path(user_apk_path)

	# Пробуем стандартные каталоги, которые открывает встроенный в Godot 4 godot_provider_paths.xml
	var candidates: Array[Dictionary] = [
		{"path": global_apk_path, "copy": false, "tag": "filesDir"},
	]
	var cache_dir: Variant = activity.getCacheDir()
	if _check_clear_java_exc("getCacheDir") == "" and cache_dir != null:
		var cp: String = str(cache_dir.getAbsolutePath())
		if _check_clear_java_exc("cacheDir.path") == "" and cp != "":
			candidates.append({"path": cp.path_join(fname), "copy": true, "tag": "cacheDir"})
	var ext_files_dir: Variant = activity.getExternalFilesDir(null)
	if _check_clear_java_exc("getExternalFilesDir") == "" and ext_files_dir != null:
		var efp: String = str(ext_files_dir.getAbsolutePath())
		if _check_clear_java_exc("extFilesDir.path") == "" and efp != "":
			candidates.append({"path": efp.path_join(fname), "copy": true, "tag": "externalFilesDir"})
	var ext_cache_dir: Variant = activity.getExternalCacheDir()
	if _check_clear_java_exc("getExternalCacheDir") == "" and ext_cache_dir != null:
		var ecp: String = str(ext_cache_dir.getAbsolutePath())
		if _check_clear_java_exc("extCacheDir.path") == "" and ecp != "":
			candidates.append({"path": ecp.path_join(fname), "copy": true, "tag": "externalCacheDir"})

	for cand in candidates:
		var cand_path: String = str(cand["path"])
		var tag: String = str(cand["tag"])
		if bool(cand["copy"]):
			if not _copy_file_bytes(user_apk_path, cand_path):
				continue
		var f_obj: Variant = file_cls.File(cand_path)
		if _check_clear_java_exc("new_File_" + tag) != "" or f_obj == null:
			continue
		var fp_uri: Variant = fp_cls.getUriForFile(activity, authority, f_obj)
		var fp_ex: String = _check_clear_java_exc("FileProvider.getUriForFile_" + tag)
		if fp_ex == "" and fp_uri != null:
			_log("FileProvider URI готов (%s): %s" % [tag, str(fp_uri.toString())])
			_check_clear_java_exc("fp_uri.toString")
			return fp_uri
	return null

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

	# На Android 8+ (API 26+) проверяем разрешение «Установка неизвестных приложений».
	# Если разрешения нет — сразу открываем системный переключатель именно для нашего приложения.
	var perm_state: int = _can_android_request_package_installs(activity)
	_log("проверка разрешения Android canRequestPackageInstalls=%d" % perm_state)
	if perm_state == 0:
		var pkg_name: String = str(activity.getPackageName())
		_check_clear_java_exc("getPackageName")
		var pkg_uri: Variant = uri_cls.parse("package:" + pkg_name)
		var perm_intent: Variant = intent_cls.Intent("android.settings.MANAGE_UNKNOWN_APP_SOURCES", pkg_uri)
		_check_clear_java_exc("MANAGE_UNKNOWN_APP_SOURCES")
		if perm_intent != null:
			perm_intent.addFlags(0x10000000) # FLAG_ACTIVITY_NEW_TASK
			_waiting_for_install_permission = true
			if _run_android_intent_ui(rt, activity, perm_intent, false):
				_log("открыт экран разрешения MANAGE_UNKNOWN_APP_SOURCES для " + pkg_name)
				emit_signal("update_install_started", "Включите «Разрешить установку из этого источника» в настройках Android и вернитесь в приложение — установка продолжится автоматически (или нажмите «📦 Установить скачанный APK»).")
				return true
			_waiting_for_install_permission = false

	# Явно выдаём право чтения URI системным установщикам пакетов (Google / AOSP / MIUI / Samsung)
	for installer_pkg in [
		"com.google.android.packageinstaller",
		"com.android.packageinstaller",
		"com.miui.packageinstaller",
		"com.samsung.android.packageinstaller",
	]:
		activity.grantUriPermission(installer_pkg, apk_uri, 1) # FLAG_GRANT_READ_URI_PERMISSION
		_check_clear_java_exc("grantUriPermission_" + installer_pkg)

	# Основной совместимый способ на Android 8–16: ACTION_VIEW с FileProvider content:// URI,
	# MIME application/vnd.android.package-archive и флагами FLAG_GRANT_READ_URI_PERMISSION | FLAG_ACTIVITY_NEW_TASK.
	var inst_intent: Variant = intent_cls.Intent("android.intent.action.VIEW")
	if inst_intent != null:
		inst_intent.setDataAndType(apk_uri, "application/vnd.android.package-archive")
		inst_intent.addFlags(0x10000001)
		inst_intent.putExtra("android.intent.extra.NOT_UNKNOWN_SOURCE", true)
		_check_clear_java_exc("prepare_install_intent")
		if _run_android_intent_ui(rt, activity, inst_intent, false):
			_log("запущен установщик ACTION_VIEW (FileProvider, 0x10000001) для " + fname)
			emit_signal("update_install_started", "APK скачан (100%%) — открыт системный установщик Android (%s). Если система запросит разрешение, включите установку из этого источника и нажмите «📦 Установить скачанный APK»." % fname)
			return true
	return false

func _save_android_apk_copy_to_downloads(activity: Variant, user_apk_path: String, fname: String) -> bool:
	var uri_cls: Variant = JavaClassWrapper.wrap("android.net.Uri")
	var cv_cls: Variant = JavaClassWrapper.wrap("android.content.ContentValues")
	_check_clear_java_exc("dlcopy.wrap")
	if uri_cls == null or cv_cls == null:
		return false
	var resolver: Variant = activity.getContentResolver()
	if resolver == null:
		return false
	var dl_uris: Array = []
	var u_prim: Variant = uri_cls.parse("content://media/external_primary/downloads")
	if u_prim != null:
		dl_uris.append(u_prim)
	var u_ext: Variant = uri_cls.parse("content://media/external/downloads")
	if u_ext != null:
		dl_uris.append(u_ext)
	_check_clear_java_exc("dlcopy.parse_uris")
	var out_uri: Variant = null
	# Пишем БЕЗ is_pending=1, чтобы файл никогда не завис в статусе pending при неоднозначности resolver.update() на API 30+
	for cand_uri in dl_uris:
		var vals: Variant = cv_cls.ContentValues()
		if vals != null:
			vals.put("_display_name", fname)
			vals.put("mime_type", "application/vnd.android.package-archive")
			vals.put("relative_path", "Download/")
			out_uri = resolver.insert(cand_uri, vals)
			_check_clear_java_exc("dlcopy.insert_rel")
			if out_uri != null:
				break
		var vals_min: Variant = cv_cls.ContentValues()
		if vals_min != null:
			vals_min.put("_display_name", fname)
			vals_min.put("mime_type", "application/vnd.android.package-archive")
			out_uri = resolver.insert(cand_uri, vals_min)
			_check_clear_java_exc("dlcopy.insert_min")
			if out_uri != null:
				break
	if out_uri == null:
		return false
	var os_stream: Variant = resolver.openOutputStream(out_uri)
	_check_clear_java_exc("dlcopy.openOutputStream")
	if os_stream == null:
		return false
	var copied_ok: bool = false
	var global_apk_path: String = ProjectSettings.globalize_path(user_apk_path)
	var fis_cls: Variant = JavaClassWrapper.wrap("java.io.FileInputStream")
	var fu_cls: Variant = JavaClassWrapper.wrap("android.os.FileUtils")
	if fis_cls != null and fu_cls != null:
		var fis: Variant = fis_cls.FileInputStream(global_apk_path)
		if fis != null:
			fu_cls.copy(fis, os_stream)
			var copy_ex: String = _check_clear_java_exc("dlcopy.FileUtils.copy")
			fis.close()
			copied_ok = (copy_ex == "")
	if not copied_ok:
		var f_rd: FileAccess = FileAccess.open(user_apk_path, FileAccess.READ)
		if f_rd != null:
			var chunk_sz: int = 65536
			var wrote_any: bool = false
			while not f_rd.eof_reached():
				var chunk: PackedByteArray = f_rd.get_buffer(chunk_sz)
				if chunk.size() > 0:
					os_stream.write(chunk)
					wrote_any = true
			f_rd.close()
			copied_ok = wrote_any and (_check_clear_java_exc("dlcopy.write") == "")
	os_stream.flush()
	os_stream.close()
	_check_clear_java_exc("dlcopy.close")
	return copied_ok

func _install_android_apk(user_apk_path: String) -> void:
	if not _is_valid_apk_file(user_apk_path):
		_log_err("скачанный APK не прошёл проверку целостности/ZIP-заголовка: " + user_apk_path)
		emit_signal("update_install_failed", "Скачанный файл обновления повреждён или неполный. Нажмите «🌐 Скачать с GitHub вручную».")
		return

	_last_android_apk_user_path = user_apk_path
	var ver_tag: String = _pending_version if _pending_version != "" else "latest"
	var fname: String = "mwai_godot-%s.apk" % ver_tag
	var diag_reason: String = ""

	if Engine.has_singleton("AndroidRuntime"):
		var rt: Object = Engine.get_singleton("AndroidRuntime")
		if rt != null:
			var activity: Variant = rt.call("getActivity")
			_check_clear_java_exc("getActivity")
			if activity != null:
				# 1. Основной надёжный путь Android 8–16: FileProvider content://<pkg>.fileprovider/... URI
				# (MediaStore.Downloads URI часто вызывает ошибку «Не удалось обработать пакет» в PackageInstaller!)
				var fp_uri: Variant = _build_android_fileprovider_uri(activity, user_apk_path, fname)
				if fp_uri != null:
					_last_android_apk_uri = fp_uri
					_last_android_apk_fname = fname
					if _launch_android_apk_installer(fp_uri, fname):
						return
					diag_reason = "fileprovider_intent_failed"
				else:
					diag_reason = "fileprovider_uri_null"

				# 2. Резерв: сохраняем копию APK в «Загрузки» (без is_pending=1) и открываем папку Загрузки
				var dl_fname: String = "mwai_godot-%s-%d.apk" % [ver_tag, int(Time.get_unix_time_from_system())]
				var saved_to_downloads: bool = _save_android_apk_copy_to_downloads(activity, user_apk_path, dl_fname)
				if not saved_to_downloads:
					var dl_dir: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
					if dl_dir != "" and _copy_file_bytes(user_apk_path, dl_dir.path_join(dl_fname)):
						saved_to_downloads = true
				if saved_to_downloads:
					var intent_cls: Variant = JavaClassWrapper.wrap("android.content.Intent")
					if intent_cls != null:
						var dl_view: Variant = intent_cls.Intent("android.intent.action.VIEW_DOWNLOADS")
						if dl_view != null:
							dl_view.addFlags(0x10000000)
							_run_android_intent_ui(rt, activity, dl_view, false)
					emit_signal("update_install_started", "APK (100%%) сохранён в «Загрузки/%s» — нажмите на него в Файлах для установки (причина: %s)." % [dl_fname, diag_reason])
					return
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
	_dl_active = false
	_log("загрузка завершена (попытка %d): result=%d, HTTP=%d" % [_dl_attempt, result, response_code])
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_log_err("ошибка скачивания (попытка %d, result=%d, HTTP=%d)" % [_dl_attempt, result, response_code])
		_retry_or_fail_download("Ошибка скачивания обновления (HTTP %d, код %d)" % [response_code, result])
		return

	if _pending_platform == "android":
		var dl_file: String = _dl_save_path
		if not _is_valid_apk_file(dl_file):
			_log_err("скачанный APK невалиден (попытка %d)" % _dl_attempt)
			_retry_or_fail_download("Скачанный APK повреждён или неполный")
			return
		download_completed_100 = true
		var dl_total_a: int = maxi(1, _dl_http.get_downloaded_bytes() if _dl_http != null and is_instance_valid(_dl_http) else _dl_last_bytes)
		emit_signal("download_progress", dl_total_a, dl_total_a)
		_install_android_apk(dl_file)
		return

	if not _is_valid_zip_archive(_dl_save_path):
		_log_err("скачанный ZIP-архив не прошёл проверку целостности (попытка %d): %s" % [_dl_attempt, _pending_asset_path])
		_retry_or_fail_download("Скачанный архив обновления неполный или повреждён")
		return

	download_completed_100 = true
	var dl_total: int = maxi(1, _dl_http.get_downloaded_bytes() if _dl_http != null and is_instance_valid(_dl_http) else _dl_last_bytes)
	emit_signal("download_progress", dl_total, dl_total)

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
			"Start-Process -FilePath $exe -WorkingDirectory $dst",
			"if ($PSCommandPath) { Remove-Item -LiteralPath $PSCommandPath -Force -ErrorAction SilentlyContinue }"
		])
		var f: FileAccess = FileAccess.open("user://apply_update.ps1", FileAccess.WRITE)
		if f:
			# UTF-8 BOM для совместимости и с pwsh (PowerShell 7+), и с Windows PowerShell 5.1
			f.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))
			f.store_buffer(("\r\n".join(ps_lines) + "\r\n").to_utf8_buffer())
			f.close()
			_log("запуск PowerShell обновления (pwsh-first): " + script_path)
			var ps_args: PackedStringArray = PackedStringArray(["-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden", "-File", script_path])
			var launch_pid: int = OS.create_process("pwsh", ps_args)
			if launch_pid <= 0:
				launch_pid = OS.create_process("powershell.exe", ps_args)
			if launch_pid > 0:
				emit_signal("update_install_started", "Обновление загружено. Перезапускаем приложение…")
				get_tree().quit()
				return

	elif _pending_platform == "linux":
		var sh_path: String = ProjectSettings.globalize_path("user://apply_update.sh")
		var sh: String = "#!/bin/sh\nwhile kill -0 %d 2>/dev/null; do sleep 0.3; done\nunzip -o \"%s\" -d \"%s\"\nrm -f \"%s\"\nchmod +x \"%s\"\n\"%s\" &\nrm -f \"$0\"\n" % [pid, _pending_asset_path, app_dir, _pending_asset_path, exe_path, exe_path]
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
		last_auto_check_unix = int(cfg.get_value("updater", "last_auto_check_unix", 0))
		rate_limit_until_unix = int(cfg.get_value("updater", "rate_limit_until_unix", 0))
		last_announced_release_tag = str(cfg.get_value("updater", "last_announced_release_tag", ""))
		last_seen_app_version = str(cfg.get_value("updater", "last_seen_app_version", ""))

func _save_prefs() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("updater", "auto_check", auto_check_updates)
	cfg.set_value("updater", "skipped_version", skipped_version)
	cfg.set_value("updater", "last_auto_check_unix", last_auto_check_unix)
	cfg.set_value("updater", "rate_limit_until_unix", rate_limit_until_unix)
	cfg.set_value("updater", "last_announced_release_tag", last_announced_release_tag)
	cfg.set_value("updater", "last_seen_app_version", last_seen_app_version)
	cfg.save(SETTINGS_PATH)

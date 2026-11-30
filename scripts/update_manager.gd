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

var auto_check_updates: bool = true
var skipped_version: String = ""
var last_release_info: Dictionary = {}

var _api_http: HTTPRequest
var _dl_http: HTTPRequest
var _is_manual_check: bool = false
var _tried_fallback_list: bool = false
var _pending_asset_path: String = ""
var _pending_platform: String = ""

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
	return str(ProjectSettings.get_setting("application/config/version", "0.5.1")).strip_edges().trim_prefix("v")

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

func _request_github_api(url: String) -> void:
	_api_http.cancel_request()
	var headers: PackedStringArray = PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: mwai-godot-updater/" + get_current_version()
	])
	var err: int = _api_http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_log_err("не удалось запустить запрос %s (код %d)" % [url, err])
		if _is_manual_check:
			emit_signal("check_failed", "Не удалось запустить HTTP-запрос (код %d)" % err)

func check_for_updates(manual: bool = false) -> void:
	_is_manual_check = manual
	_tried_fallback_list = false
	_log("проверка обновлений (manual=%s, current=v%s)..." % [str(manual), get_current_version()])
	_request_github_api(GITHUB_LATEST_API)

func _on_api_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_log("ответ GitHub API: result=%d, HTTP=%d, bytes=%d" % [result, response_code, body.size()])
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		if not _tried_fallback_list and (response_code == 404 or response_code == 0):
			_tried_fallback_list = true
			_log("переключаемся на резервный список релизов /releases?per_page=5")
			_request_github_api(GITHUB_RELEASES_LIST_API)
			return
		_log_err("ошибка проверки обновлений (result=%d, HTTP=%d)" % [result, response_code])
		if _is_manual_check:
			emit_signal("check_failed", "Ошибка GitHub API (HTTP %d, код %d)" % [response_code, result])
		return

	var json: JSON = JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK:
		_log_err("некорректный JSON от GitHub Releases")
		if _is_manual_check:
			emit_signal("check_failed", "Некорректный JSON от GitHub Releases")
		return

	var data: Dictionary = {}
	if json.data is Dictionary:
		data = json.data as Dictionary
	elif json.data is Array:
		for rel_item in (json.data as Array):
			if rel_item is Dictionary and not bool((rel_item as Dictionary).get("draft", false)):
				data = rel_item as Dictionary
				break

	if data.is_empty():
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

	last_release_info = {
		"tag": tag,
		"version": latest,
		"current_version": current,
		"name": str(data.get("name", tag)),
		"notes": str(data.get("body", "")).strip_edges(),
		"html_url": str(data.get("html_url", "https://github.com/mwar-ru/mwai_godot/releases")),
		"assets": assets_map,
	}
	_log("найдено обновление %s (ассеты: %s)" % [tag, str(assets_map.keys())])
	emit_signal("update_available", last_release_info)

func download_and_apply_update(info: Dictionary = {}) -> void:
	var rel: Dictionary = info if not info.is_empty() else last_release_info
	if rel.is_empty():
		emit_signal("update_install_failed", "Нет данных о релизе.")
		return

	var assets: Dictionary = rel.get("assets", {})
	var html_url: String = str(rel.get("html_url", "https://github.com/mwar-ru/mwai_godot/releases"))

	if OS.has_feature("editor") or OS.has_feature("web"):
		OS.shell_open(html_url)
		emit_signal("update_install_started", "Открыта страница релиза в браузере.")
		return

	if OS.has_feature("android"):
		OS.shell_open(str(assets.get("android", html_url)))
		emit_signal("update_install_started", "Запущена загрузка Android APK.")
		return

	if OS.has_feature("windows") and assets.has("windows"):
		_start_desktop_download("windows", str(assets["windows"]), "user://mwai_update_win.zip")
		return

	if OS.has_feature("linux") and assets.has("linux"):
		_start_desktop_download("linux", str(assets["linux"]), "user://mwai_update_linux.zip")
		return

	OS.shell_open(str(assets.get("macos", html_url)))
	emit_signal("update_install_started", "Открыта ссылка на скачивание обновления.")

func _start_desktop_download(platform: String, url: String, save_path: String) -> void:
	_pending_platform = platform
	_pending_asset_path = ProjectSettings.globalize_path(save_path)
	_log("скачивание (%s): %s -> %s" % [platform, url, _pending_asset_path])
	_dl_http.cancel_request()
	_dl_http.download_file = save_path
	var err: int = _dl_http.request(url, PackedStringArray(["User-Agent: mwai-godot-updater/" + get_current_version()]), HTTPClient.METHOD_GET)
	if err != OK:
		_log_err("ошибка старта скачивания (код %d)" % err)
		emit_signal("update_install_failed", "Не удалось начать загрузку архива (код %d)" % err)

static func _ps_quote(p: String) -> String:
	return p.replace("/", "\\").replace("'", "''")

func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_log("загрузка завершена: result=%d, HTTP=%d" % [result, response_code])
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_log_err("ошибка скачивания (result=%d, HTTP=%d)" % [result, response_code])
		emit_signal("update_install_failed", "Ошибка скачивания обновления (HTTP %d, код %d)" % [response_code, result])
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

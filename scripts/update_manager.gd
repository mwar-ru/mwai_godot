class_name UpdateManager
extends Node

## Сигналы для UI (стартовый диалог и панель настроек)
signal update_available(release_info: Dictionary)
signal up_to_date(current_version: String)
signal check_failed(error_message: String)
signal download_progress(received_bytes: int, total_bytes: int)
signal update_install_started(message: String)
signal update_install_failed(error_message: String)

const SETTINGS_PATH := "user://update_settings.cfg"
const GITHUB_LATEST_API := "https://api.github.com/repos/mwar-ru/mwai_godot/releases/latest"

var auto_check_updates: bool = true
var skipped_version: String = ""
var last_release_info: Dictionary = {}

var _api_http: HTTPRequest
var _dl_http: HTTPRequest
var _is_manual_check: bool = false
var _pending_asset_path: String = ""
var _pending_platform: String = ""

func _ready() -> void:
	_load_prefs()
	_api_http = HTTPRequest.new()
	_api_http.timeout = 8.0
	add_child(_api_http)
	_api_http.request_completed.connect(_on_api_completed)

	_dl_http = HTTPRequest.new()
	_dl_http.timeout = 120.0
	add_child(_dl_http)
	_dl_http.request_completed.connect(_on_download_completed)

	if auto_check_updates:
		call_deferred("check_for_updates", false)

func _process(_delta: float) -> void:
	if _dl_http and _dl_http.get_http_client_status() == HTTPClient.STATUS_BODY:
		emit_signal("download_progress", _dl_http.get_downloaded_bytes(), _dl_http.get_body_size())

func get_current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.3.2")).strip_edges().trim_prefix("v")

## Консервативное сравнение SemVer (1 если a > b, -1 если a < b, 0 если равны)
static func compare_semver(a: String, b: String) -> int:
	var pa := _parse_semver(a)
	var pb := _parse_semver(b)
	for i in range(3):
		if pa[i] > pb[i]:
			return 1
		if pa[i] < pb[i]:
			return -1
	return 0

static func _parse_semver(raw: String) -> Array[int]:
	var clean := raw.strip_edges().trim_prefix("v").trim_prefix("V")
	if clean.find("-") != -1:
		clean = clean.split("-")[0]
	var parts := clean.split(".")
	var out: Array[int] = [0, 0, 0]
	for i in range(min(3, parts.size())):
		out[i] = max(0, int(parts[i]))
	return out

## Включение/отключение автопроверки в настройках.
## Повторное включение сбрасывает пропущенную версию и запускает проверку заново.
func set_auto_check(enabled: bool) -> void:
	var was_disabled := not auto_check_updates
	auto_check_updates = enabled
	if enabled and was_disabled:
		skipped_version = ""
	_save_prefs()
	if enabled and was_disabled:
		check_for_updates(false)

## Пропустить конкретную версию до выхода более нового релиза или повторного включения автопроверки
func skip_version(version_str: String) -> void:
	skipped_version = version_str.strip_edges().trim_prefix("v")
	_save_prefs()

## Проверка обновлений (manual = true для кнопки «Проверить обновления» в настройках)
func check_for_updates(manual: bool = false) -> void:
	_is_manual_check = manual
	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: mwai-godot-updater/" + get_current_version()
	])
	var err := _api_http.request(GITHUB_LATEST_API, headers, HTTPClient.METHOD_GET)
	if err != OK and manual:
		emit_signal("check_failed", "Не удалось запустить HTTP-запрос (код %d)" % err)

func _on_api_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		if _is_manual_check:
			emit_signal("check_failed", "Ошибка GitHub API (HTTP %d)" % response_code)
		return

	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK or typeof(json.data) != TYPE_DICTIONARY:
		if _is_manual_check:
			emit_signal("check_failed", "Некорректный JSON от GitHub Releases")
		return

	var data: Dictionary = json.data
	var tag := str(data.get("tag_name", "")).strip_edges()
	var latest := tag.trim_prefix("v").trim_prefix("V")
	var current := get_current_version()

	if latest.is_empty() or compare_semver(latest, current) <= 0:
		if _is_manual_check:
			emit_signal("up_to_date", current)
		return

	# Если это автопроверка при запуске и версия уже пропущена пользователем — молчим
	if not _is_manual_check and not skipped_version.is_empty() and compare_semver(latest, skipped_version) <= 0:
		return

	var assets_map := {}
	for item in data.get("assets", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var aname := str(item.get("name", "")).to_lower()
		var url := str(item.get("browser_download_url", ""))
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
	emit_signal("update_available", last_release_info)

## Загрузка и применение обновления на всех поддерживаемых платформах
func download_and_apply_update(info: Dictionary = {}) -> void:
	var rel := info if not info.is_empty() else last_release_info
	if rel.is_empty():
		emit_signal("update_install_failed", "Нет данных о релизе.")
		return

	var assets: Dictionary = rel.get("assets", {})
	var html_url := str(rel.get("html_url", "https://github.com/mwar-ru/mwai_godot/releases"))

	# В редакторе Godot или в Web-сборке открываем страницу релиза безопасно
	if OS.has_feature("editor") or OS.has_feature("web"):
		OS.shell_open(html_url)
		emit_signal("update_install_started", "Открыта страница релиза в браузере.")
		return

	if OS.has_feature("android"):
		# На Android открываем прямую ссылку на .apk — системный загрузчик и Package Installer установят обновление
		var apk_url := str(assets.get("android", html_url))
		OS.shell_open(apk_url)
		emit_signal("update_install_started", "Запущена загрузка Android APK в системном браузере.")
		return

	if OS.has_feature("windows") and assets.has("windows"):
		_start_desktop_download("windows", str(assets["windows"]), "user://mwai_update_win.zip")
		return

	if OS.has_feature("linux") and assets.has("linux"):
		_start_desktop_download("linux", str(assets["linux"]), "user://mwai_update_linux.zip")
		return

	# macOS или платформа без бинарного ассета — открываем страницу скачивания
	OS.shell_open(str(assets.get("macos", html_url)))
	emit_signal("update_install_started", "Открыта ссылка на скачивание обновления.")

func _start_desktop_download(platform: String, url: String, save_path: String) -> void:
	_pending_platform = platform
	_pending_asset_path = ProjectSettings.globalize_path(save_path)
	_dl_http.download_file = save_path
	var err := _dl_http.request(url, PackedStringArray(["User-Agent: mwai-godot-updater"]), HTTPClient.METHOD_GET)
	if err != OK:
		emit_signal("update_install_failed", "Не удалось начать загрузку архива (код %d)" % err)

func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		emit_signal("update_install_failed", "Ошибка скачивания обновления (HTTP %d)" % response_code)
		return

	var exe_path := OS.get_executable_path()
	var app_dir := exe_path.get_base_dir()
	var pid := OS.get_process_id()

	if _pending_platform == "windows":
		var script_path := ProjectSettings.globalize_path("user://apply_update.ps1")
		var ps := """param()
Start-Sleep -Seconds 1
while (Get-Process -Id %d -ErrorAction SilentlyContinue) { Start-Sleep -Milliseconds 300 }
Expand-Archive -Path "%s" -DestinationPath "%s" -Force
Remove-Item -Path "%s" -Force -ErrorAction SilentlyContinue
Start-Process -FilePath "%s"
""" % [pid, _pending_asset_path, app_dir, _pending_asset_path, exe_path]
		var f := FileAccess.open("user://apply_update.ps1", FileAccess.WRITE)
		if f:
			f.store_string(ps)
			f.close()
			OS.create_process("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden", "-File", script_path])
			emit_signal("update_install_started", "Обновление загружено. Перезапускаем приложение…")
			get_tree().quit()
			return

	elif _pending_platform == "linux":
		var sh_path := ProjectSettings.globalize_path("user://apply_update.sh")
		var sh := """#!/bin/sh
while kill -0 %d 2>/dev/null; do sleep 0.3; done
unzip -o "%s" -d "%s"
rm -f "%s"
chmod +x "%s"
"%s" &
""" % [pid, _pending_asset_path, app_dir, _pending_asset_path, exe_path, exe_path]
		var f := FileAccess.open("user://apply_update.sh", FileAccess.WRITE)
		if f:
			f.store_string(sh)
			f.close()
			OS.create_process("/bin/sh", [sh_path])
			emit_signal("update_install_started", "Обновление загружено. Перезапускаем приложение…")
			get_tree().quit()
			return

	emit_signal("update_install_failed", "Не удалось запустить скрипт установки обновления.")

func _load_prefs() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		auto_check_updates = bool(cfg.get_value("updater", "auto_check", true))
		skipped_version = str(cfg.get_value("updater", "skipped_version", ""))

func _save_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("updater", "auto_check", auto_check_updates)
	cfg.set_value("updater", "skipped_version", skipped_version)
	cfg.save(SETTINGS_PATH)

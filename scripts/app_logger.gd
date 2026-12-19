extends Node

## Логгер последнего запуска (подключается через [autoload] как AppLogger).
## Пишет mwai_last_run.log прямо рядом с mwai_godot.exe (на Android/Web — в user://).
## При каждом новом запуске файл очищается.

const LOG_FILENAME := "mwai_last_run.log"
const EVENTS_PATH := "user://system_events.json"
const MAX_EVENTS := 260

signal system_event_added(event: Dictionary)

var log_path: String = ""
var _file: FileAccess = null
var _system_events: Array = []

func _enter_tree() -> void:
	_open_fresh_log()
	_load_system_events()
	info("=== mwar's AI Playground — старт приложения ===")
	info("App version: %s" % str(ProjectSettings.get_setting("application/config/version", "unknown")))
	info("Godot version: %s" % Engine.get_version_info().get("string", "unknown"))
	info("OS: %s (%s) | Model: %s" % [OS.get_name(), OS.get_version(), OS.get_model_name()])
	info("Executable: %s" % OS.get_executable_path())
	info("User data dir: %s" % OS.get_user_data_dir())
	info("Log file: %s" % log_path)
	info("Renderer: %s | Video: %s" % [
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "unknown")),
		RenderingServer.get_video_adapter_name()
	])
	info("DisplayServer dark_mode_supported=%s" % str(DisplayServer.is_dark_mode_supported()))

func _ready() -> void:
	info("Autoload AppLogger ready; initializing ThemeManager cache...")
	ThemeManager.refresh_system_theme()
	info("ThemeManager resolved dark=%s" % str(ThemeManager.is_dark()))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		info("Получен запрос на закрытие окна (WM_CLOSE_REQUEST).")
		_close_log()
	elif what == NOTIFICATION_CRASH:
		err("Обнаружен NOTIFICATION_CRASH! Сохраняем остаток лога.")
		_close_log()
	elif what == NOTIFICATION_PREDELETE:
		_close_log()

func _load_system_events() -> void:
	_system_events.clear()
	if not FileAccess.file_exists(EVENTS_PATH):
		return
	var f: FileAccess = FileAccess.open(EVENTS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Array:
		_system_events = (parsed as Array).duplicate(true)

func _save_system_events() -> void:
	var f: FileAccess = FileAccess.open(EVENTS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_system_events))
		f.close()

func log_event(category: String, level: String, title: String, details: String = "") -> void:
	var ts: String = Time.get_datetime_string_from_system(false, true)
	var clean_lvl: String = level.strip_edges().to_upper()
	var clean_cat: String = category.strip_edges().to_lower()
	var ev: Dictionary = {
		"ts": ts,
		"category": clean_cat,
		"level": clean_lvl,
		"title": title.strip_edges(),
		"details": details.strip_edges().substr(0, 4000)
	}
	_system_events.append(ev)
	while _system_events.size() > MAX_EVENTS:
		_system_events.pop_front()
	_save_system_events()
	_write_line(clean_lvl, "[%s] %s%s" % [clean_cat, title, (" | " + details.substr(0, 240)) if details.strip_edges() != "" else ""])
	system_event_added.emit(ev)

func get_system_events() -> Array:
	return _system_events.duplicate(true)

func clear_system_events() -> void:
	_system_events.clear()
	_save_system_events()

func _open_fresh_log() -> void:
	var candidates: Array[String] = []
	# На десктопе (Windows/Linux/macOS) в собранном билде пишем прямо рядом с .exe
	if not OS.has_feature("editor") and not OS.has_feature("android") and not OS.has_feature("web"):
		var exe_dir := OS.get_executable_path().get_base_dir()
		if not exe_dir.is_empty():
			candidates.append(exe_dir.path_join(LOG_FILENAME))
	# В редакторе пишем в корень проекта, а запасным вариантом — в user://
	if OS.has_feature("editor"):
		candidates.append(ProjectSettings.globalize_path("res://" + LOG_FILENAME))
	candidates.append(ProjectSettings.globalize_path("user://" + LOG_FILENAME))

	for path in candidates:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			_file = f
			log_path = path
			return

func _write_line(level: String, message: String) -> void:
	var ts := Time.get_datetime_string_from_system(false, true)
	var line := "[%s] [%s] %s" % [ts, level, message]
	if _file != null:
		_file.store_line(line)
		_file.flush()
	if level == "ERROR":
		push_error(line)
	elif level == "WARN":
		push_warning(line)

func info(message: String) -> void:
	_write_line("INFO", message)

func warn(message: String) -> void:
	_write_line("WARN", message)
	var ts_w: String = Time.get_datetime_string_from_system(false, true)
	var ev_w: Dictionary = {"ts": ts_w, "category": "background", "level": "WARN", "title": message, "details": ""}
	_system_events.append(ev_w)
	while _system_events.size() > MAX_EVENTS:
		_system_events.pop_front()
	_save_system_events()
	system_event_added.emit(ev_w)

func err(message: String) -> void:
	_write_line("ERROR", message)
	var ts_e: String = Time.get_datetime_string_from_system(false, true)
	var ev_e: Dictionary = {"ts": ts_e, "category": "background", "level": "ERROR", "title": message, "details": ""}
	_system_events.append(ev_e)
	while _system_events.size() > MAX_EVENTS:
		_system_events.pop_front()
	_save_system_events()
	system_event_added.emit(ev_e)

func _close_log() -> void:
	if _file != null:
		_file.flush()
		_file.close()
		_file = null

class_name SessionManager
extends RefCounted

const ApiClient = preload("res://scripts/api_client.gd")
const QuestEngine = preload("res://scripts/quest_engine.gd")

const AUTO_SAVE_PATH = "user://last_session.json"
const AUTO_SAVE_TAIL_PATH = "user://last_session_tail.json"
const FAST_TAIL_ENTRIES: int = 16

var file_dialog: FileDialog
var session_file_dialog: FileDialog
var parent_control: Control

signal quest_blueprint_loaded(blueprint: Dictionary)
signal session_loaded(data: Dictionary)
signal sandbox_game_loaded(data: Dictionary)
signal toast_requested(message: String)

func _init(parent: Control) -> void:
	parent_control = parent

func _ensure_dialogs() -> void:
	if file_dialog != null and is_instance_valid(file_dialog):
		return
	_build_dialogs()

func _build_dialogs() -> void:
	file_dialog = FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.filters = ["*.json ; JSON Files"]
	file_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	file_dialog.file_selected.connect(_on_quest_file_selected)
	parent_control.add_child(file_dialog)

	session_file_dialog = FileDialog.new()
	session_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	session_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	session_file_dialog.filters = ["*.json ; JSON Session"]
	session_file_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	session_file_dialog.file_selected.connect(_on_session_file_selected)
	parent_control.add_child(session_file_dialog)

func open_quest_picker() -> void:
	_ensure_dialogs()
	file_dialog.popup_centered(Vector2(700, 500))

func open_session_picker() -> void:
	_ensure_dialogs()
	session_file_dialog.popup_centered(Vector2(700, 500))

func _on_quest_file_selected(path: String) -> void:
	var f = FileAccess.open(path, FileAccess.READ)
	if not f: return
	var json = JSON.parse_string(f.get_as_text())
	if json is Dictionary:
		if json.get("type") == "sandbox_game" or json.has("sandbox_code"):
			sandbox_game_loaded.emit(json)
		elif json.has("world_graph"):
			quest_blueprint_loaded.emit(json)

func _on_session_file_selected(path: String) -> void:
	var f = FileAccess.open(path, FileAccess.READ)
	if not f: return
	var json = JSON.parse_string(f.get_as_text())
	if json is Dictionary and json.has("config"):
		session_loaded.emit(json)

func has_auto_save() -> bool:
	return FileAccess.file_exists(AUTO_SAVE_PATH)

func load_auto_save() -> Dictionary:
	if not has_auto_save():
		return {}
	var f = FileAccess.open(AUTO_SAVE_PATH, FileAccess.READ)
	if not f:
		return {}
	var json = JSON.parse_string(f.get_as_text())
	f.close()
	if json is Dictionary:
		return json
	return {}

func load_auto_save_fast() -> Dictionary:
	if not has_auto_save():
		return {}
	if FileAccess.file_exists(AUTO_SAVE_TAIL_PATH):
		var full_mt: int = int(FileAccess.get_modified_time(AUTO_SAVE_PATH))
		var tail_mt: int = int(FileAccess.get_modified_time(AUTO_SAVE_TAIL_PATH))
		if tail_mt >= full_mt - 2:
			var tf = FileAccess.open(AUTO_SAVE_TAIL_PATH, FileAccess.READ)
			if tf:
				var tj = JSON.parse_string(tf.get_as_text())
				tf.close()
				if tj is Dictionary and int((tj as Dictionary).get("tail_offset", 0)) > 0:
					var td: Dictionary = tj as Dictionary
					td["_is_tail_only"] = true
					td["_full_archive_path"] = ProjectSettings.globalize_path(AUTO_SAVE_PATH)
					return td
	return load_auto_save()

static func load_older_entries_from_json_path(abs_path: String, expected_tail_offset: int, log_key: String = "chat_story_log") -> Array:
	if abs_path == "" or expected_tail_offset <= 0 or not FileAccess.file_exists(abs_path):
		return []
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return []
	var raw_txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw_txt)
	if not (parsed is Dictionary):
		return []
	var full_arr_v: Variant = (parsed as Dictionary).get(log_key, [])
	if not (full_arr_v is Array):
		return []
	var full_arr: Array = full_arr_v as Array
	var take_cnt: int = mini(expected_tail_offset, full_arr.size())
	if take_cnt <= 0:
		return []
	return full_arr.slice(0, take_cnt)

func auto_save(current_mode: String, story_controller, quest: QuestEngine, api: ApiClient, pending_task: Dictionary = {}, sandbox_state: Dictionary = {}, ui_state: Dictionary = {}) -> void:
	var data = {
		"version": 2,
		"savedAt": Time.get_datetime_string_from_system(),
		"mode": current_mode,
		"chat_story_log": story_controller.chat_story_log,
		"game_story_log": story_controller.game_story_log,
		"dynamic_game_choices": story_controller.dynamic_game_choices,
		"tokens": {
			"game_tokens": story_controller.game_tokens,
			"chat_tokens": story_controller.chat_tokens,
			"game_context_tokens": story_controller.game_context_tokens,
			"chat_context_tokens": story_controller.chat_context_tokens
		},
		"gameState": {
			"active": quest.is_game_active,
			"is_game_over": quest.is_game_over,
			"currentLocation": quest.current_location,
			"inventory": quest.inventory,
			"stats": quest.stats,
			"world_graph": quest.world_graph,
			"visited": quest.visited_locations,
			"revealed": quest.revealed_locations,
			"title": quest.active_campaign_title,
			"setting": quest.active_setting_text,
			"act": quest.current_act,
			"chapter": quest.current_chapter,
			"campaign_stage": quest.campaign_stage,
			"scenario_params": quest.scenario_params
		},
		"pending_generation": pending_task,
		"sandbox_last_state": sandbox_state,
		"ui_state": ui_state
	}
	var f = FileAccess.open(AUTO_SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()
	var chat_arr: Array = story_controller.chat_story_log if story_controller.chat_story_log is Array else []
	if chat_arr.size() > FAST_TAIL_ENTRIES + 4:
		var tail_off: int = chat_arr.size() - FAST_TAIL_ENTRIES
		var tail_data: Dictionary = data.duplicate(false)
		tail_data["chat_story_log"] = chat_arr.slice(tail_off, chat_arr.size())
		tail_data["tail_offset"] = tail_off
		tail_data["total_chat_count"] = chat_arr.size()
		var tf = FileAccess.open(AUTO_SAVE_TAIL_PATH, FileAccess.WRITE)
		if tf:
			tf.store_string(JSON.stringify(tail_data))
			tf.close()
	elif FileAccess.file_exists(AUTO_SAVE_TAIL_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTO_SAVE_TAIL_PATH))

func export_session(current_mode: String, active_log: Array, quest: QuestEngine, api: ApiClient) -> void:
	var downloads_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	var subfolder = "context_quest" if current_mode == "game" else "context_chat"
	var base_folder = downloads_dir + "/mwai_playground/" + subfolder
	DirAccess.make_dir_recursive_absolute(base_folder)

	var file_name = subfolder + "_" + str(int(Time.get_unix_time_from_system())) + ".json"
	var full_path = base_folder + "/" + file_name

	var data = {
		"version": 2,
		"exportedAt": Time.get_datetime_string_from_system(),
		"config": {
			"address": api.base_url,
			"provider": api.provider,
			"authType": api.auth_type,
			"token": "",
			"model": api.model_name
		},
		"mode": current_mode,
		"messages": active_log,
		"gameState": {
			"active": quest.is_game_active,
			"currentLocation": quest.current_location,
			"inventory": quest.inventory,
			"stats": quest.stats,
			"world_graph": quest.world_graph,
			"visited": quest.visited_locations,
			"revealed": quest.revealed_locations,
			"title": quest.active_campaign_title,
			"act": quest.current_act,
			"chapter": quest.current_chapter,
			"campaign_stage": quest.campaign_stage,
			"scenario_params": quest.scenario_params
		}
	}

	var f = FileAccess.open(full_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  "))
		toast_requested.emit("💾 Сессия сохранена в:\n" + full_path)
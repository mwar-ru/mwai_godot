extends Control

var api: ApiClient
var quest: QuestEngine
var prison_demo: PrisonDemoQuest = PrisonDemoQuest.new()
var story: StoryController
var settings_drawer: SettingsDrawer
var session_manager: SessionManager
var choice_manager: ChoiceButtonManager
var layout: LayoutController
var vendor_manager: VendorManager
var vendors_modal: VendorsModal
var model_switcher: ModelSwitcherPopup
var mcp_manager: McpManager
var mcp_modal: McpModal

var ui: Dictionary = {}
var sandbox_manager: SandboxManager
var is_generating: bool = false
var is_bg_expanding: bool = false
var active_pending_task: Dictionary = {}
var _has_virtual_keyboard: bool = false
var _last_kb_height: int = 0
var _current_genre: String = "scifi"
var _pending_update_info: Dictionary = {}
var _mcp_agent_active: bool = false
var _mcp_agent_step: int = 0
var _mcp_agent_messages: Array = []
var _mcp_agent_traces: Array = []
var _mcp_agent_user_text: String = ""
var _mcp_agent_thinking: String = ""

func _log_step(msg: String) -> void:
	var logger: Node = get_node_or_null("/root/AppLogger")
	if logger != null and logger.has_method("info"):
		logger.call("info", msg)

func _ready() -> void:
	_log_step("Main._ready: старт инициализации")
	_has_virtual_keyboard = DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)
	api = ApiClient.new()
	quest = QuestEngine.new()
	story = StoryController.new(quest, api)
	vendor_manager = VendorManager.new()
	mcp_manager = McpManager.new()
	_apply_window_icon()
	ThemeManager.load_prefs()
	theme = CommonStyle.create_base_theme()

	ui = UIBuilder.build(self)
	_log_step("Main._ready: UIBuilder.build завершён")
	layout = LayoutController.new(self, ui)
	ui["welcome_scroll"].resized.connect(layout.update_setting_input_height)

	# Инициализация песочницы мини-игр
	sandbox_manager = SandboxManager.new()
	add_child(sandbox_manager)
	sandbox_manager.setup(self, ui, api)
	sandbox_manager.sandbox_closed.connect(func():
		layout.apply_mode_visibility(story.current_mode, is_generating, quest.is_game_active)
	)

	choice_manager = ChoiceButtonManager.new(
		ui["choices_container"], quest, story,
		handle_choice,
		_on_save_quest_clicked,
		_on_clear_mode_pressed
	)

	session_manager = SessionManager.new(self)
	session_manager.quest_blueprint_loaded.connect(_on_quest_blueprint_loaded)
	session_manager.session_loaded.connect(_on_session_data_loaded)
	session_manager.sandbox_game_loaded.connect(_on_sandbox_game_loaded)
	session_manager.toast_requested.connect(show_toast)

	settings_drawer = SettingsDrawer.new()
	add_child(settings_drawer)
	settings_drawer.setup(api, vendor_manager)
	settings_drawer.open_vendors_requested.connect(_on_open_vendors_pressed)
	settings_drawer.open_mcp_requested.connect(_on_open_mcp_pressed)
	settings_drawer.ui_scale_changed.connect(_on_ui_scale_changed)
	settings_drawer.bg_pattern_changed.connect(_on_bg_pattern_changed)

	vendors_modal = VendorsModal.new()
	add_child(vendors_modal)
	vendors_modal.setup(vendor_manager)
	vendors_modal.vendor_applied.connect(_on_vendor_applied)
	vendors_modal.vendors_changed.connect(func():
		var cur_v: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
		if not cur_v.is_empty():
			api.request_timeout_sec = float(int(cur_v.get("timeout_sec", VendorManager.default_timeout_for_url(api.base_url))))
			settings_drawer.save_settings()
		settings_drawer.build_ui()
		if model_switcher != null and model_switcher.is_open:
			model_switcher.refresh_list()
		update_smartbar_ui()
	)

	mcp_modal = McpModal.new()
	add_child(mcp_modal)
	mcp_modal.setup(mcp_manager)
	mcp_modal.mcp_changed.connect(func(): update_smartbar_ui())

	model_switcher = ModelSwitcherPopup.new()
	add_child(model_switcher)
	model_switcher.setup(vendor_manager, api)
	model_switcher.model_selected.connect(_on_vendor_applied)
	model_switcher.favorites_changed.connect(func(): update_smartbar_ui())
	model_switcher.open_vendors_requested.connect(_on_open_vendors_pressed)
	settings_drawer.settings_changed.connect(update_smartbar_ui)
	settings_drawer.clear_requested.connect(_on_clear_mode_pressed)
	settings_drawer.models_loaded.connect(_on_models_loaded)
	settings_drawer.export_session_requested.connect(func(): session_manager.export_session(story.current_mode, story.get_active_log(), quest, api))
	settings_drawer.import_session_requested.connect(session_manager.open_session_picker)

	_bind_events()
	_bind_updater()
	_apply_theme_to_ui()
	_update_fast_mode_btn_ui()

	var initial_mode = "chat"
	var pending_to_resume = {}

	if session_manager.has_auto_save():
		var saved_data = session_manager.load_auto_save()
		_restore_session_state(saved_data)
		initial_mode = saved_data.get("mode", "chat")
		if saved_data.has("pending_generation") and saved_data["pending_generation"] is Dictionary:
			pending_to_resume = saved_data["pending_generation"].duplicate()

	set_mode(initial_mode)
	_on_viewport_resized()
	_log_step("Main._ready: инициализация успешно завершена (mode=%s)" % initial_mode)

	if pending_to_resume.size() > 0:
		call_deferred("_resume_pending_generation", pending_to_resume)

func _bind_events() -> void:
	api.token_received.connect(_on_token_received)
	api.thinking_token_received.connect(_on_thinking_token_received)
	api.stream_status_changed.connect(_on_stream_status_changed)
	api.stream_finished.connect(_on_stream_finished)
	api.stream_error.connect(_on_stream_error)
	get_viewport().size_changed.connect(_on_viewport_resized)

	story.ui_update_requested.connect(func(): update_smartbar_ui(); rebuild_narrative(); _trigger_auto_save())
	story.story_entry_added.connect(func(): rebuild_narrative(); _trigger_auto_save())
	story.choices_changed.connect(func(): refresh_choices(); _trigger_auto_save())

	story.bg_expansion_state_changed.connect(func(running: bool, msg: String, _tok: int, _elapsed: float):
		is_bg_expanding = running
		if running:
			ui["live_status_label"].text = msg
			ui["live_status_label"].modulate = Color("#38bdf8")
		elif not is_generating:
			ui["live_status_label"].text = "🟢 Модель ожидает ваше действие"
			ui["live_status_label"].modulate = Color("#94a3b8")
			ui["live_thinking_toggle_btn"].visible = false
	)

	ui["mode_chat_btn"].pressed.connect(func(): set_mode("chat"))
	ui["mode_game_btn"].pressed.connect(func(): set_mode("game"))
	ui["smart_bar_button"].pressed.connect(func():
		if settings_drawer != null and settings_drawer.is_open:
			settings_drawer.close()
		if model_switcher != null:
			model_switcher.toggle_below(ui["smart_bar_panel"], ui["smart_bar_button"])
	)
	if ui.has("settings_btn"):
		ui["settings_btn"].pressed.connect(func():
			if model_switcher != null and model_switcher.is_open:
				model_switcher.close()
			settings_drawer.toggle_below(ui["smart_bar_panel"], ui["settings_btn"])
		)
	ui["start_gen_btn"].pressed.connect(_on_start_generate_campaign_pressed)
	ui["load_file_btn"].pressed.connect(func(): session_manager.open_quest_picker())
	if ui.has("demo_prison_btn"):
		ui["demo_prison_btn"].pressed.connect(_on_start_demo_prison_pressed)
	ui["copy_all_button"].pressed.connect(_on_copy_all_pressed)
	ui["fast_mode_btn"].pressed.connect(_on_fast_mode_toggled)
	ui["send_button"].pressed.connect(_submit_input)

	ui["input_text_edit"].gui_input.connect(_on_input_gui_input)
	ui["input_text_edit"].text_changed.connect(_on_input_text_changed)
	ui["narrative_box"].meta_clicked.connect(_on_meta_clicked)
	ui["live_thinking_toggle_btn"].pressed.connect(func(): ui["live_thinking_box"].visible = !ui["live_thinking_box"].visible)

	ui["btn_reset_view"].pressed.connect(func(): ui["map_view"].reset_view())
	ui["btn_zoom_in"].pressed.connect(func(): ui["map_view"].zoom_in())
	ui["btn_zoom_out"].pressed.connect(func(): ui["map_view"].zoom_out())
	ui["map_view"].location_selected.connect(func(loc): handle_choice(RuDeclension.format_move_label(str(loc))))
	if ui.has("vendors_btn"):
		ui["vendors_btn"].pressed.connect(_on_open_vendors_pressed)
	if ui.has("mcp_btn"):
		ui["mcp_btn"].pressed.connect(_on_open_mcp_pressed)
	if ui.has("theme_btn"):
		ui["theme_btn"].pressed.connect(_on_theme_button_pressed)
	if ui.has("update_now_btn"):
		ui["update_now_btn"].pressed.connect(_on_update_now_pressed)
	if ui.has("update_skip_btn"):
		ui["update_skip_btn"].pressed.connect(_on_update_skip_pressed)
	if ui.has("update_close_btn"):
		ui["update_close_btn"].pressed.connect(func(): ui["update_banner"].visible = false)

	for p_key in quest.presets:
		var b = Button.new()
		var p_data = quest.presets[p_key]
		b.text = "📜 " + p_data["name"]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # <--- ПЕРЕНОС ДЛЯ ДЛИННЫХ НАЗВАНИЙ
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(func(): _apply_preset_to_ui(p_data))
		ui["quest_preset_buttons_box"].add_child(b)

	_apply_preset_to_ui(quest.presets["prison"])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_trigger_auto_save()

func _process(_delta: float) -> void:
	# Вызываем только если платформа реально поддерживает экранную клавиатуру (Android/iOS)
	if _has_virtual_keyboard:
		var kb_h = DisplayServer.virtual_keyboard_get_height()
		if kb_h != _last_kb_height:
			_last_kb_height = kb_h
			_on_viewport_resized()

	if is_generating or is_bg_expanding:
		var pulse = 0.45 + 0.55 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006))
		if ui.has("live_status_label"):
			ui["live_status_label"].modulate.a = pulse
	else:
		if ui.has("live_status_label"):
			ui["live_status_label"].modulate.a = 1.0

func _trigger_auto_save() -> void:
	if session_manager:
		session_manager.auto_save(story.current_mode, story, quest, api, active_pending_task)

func _restore_session_state(data: Dictionary) -> void:
	if data.has("chat_story_log") and data["chat_story_log"] is Array and data["chat_story_log"].size() > 0:
		story.chat_story_log = data["chat_story_log"]
	if data.has("game_story_log") and data["game_story_log"] is Array:
		story.game_story_log = data["game_story_log"]
	if data.has("dynamic_game_choices") and data["dynamic_game_choices"] is Array:
		story.dynamic_game_choices = data["dynamic_game_choices"]

	if data.has("tokens"):
		var tok = data["tokens"]
		story.game_tokens = tok.get("game_tokens", 0)
		story.chat_tokens = tok.get("chat_tokens", 0)
		story.game_context_tokens = tok.get("game_context_tokens", 0)
		story.chat_context_tokens = tok.get("chat_context_tokens", 0)

	if data.has("gameState"):
		var gs = data["gameState"]
		quest.is_game_active = gs.get("active", false)
		quest.is_game_over = gs.get("is_game_over", false)
		quest.current_location = gs.get("currentLocation", "Камера")
		quest.inventory = gs.get("inventory", [])
		quest.stats = gs.get("stats", {})
		quest.world_graph = gs.get("world_graph", {})
		quest.visited_locations = gs.get("visited", [])
		quest.revealed_locations = gs.get("revealed", [])
		quest.active_campaign_title = gs.get("title", "Квест")
		quest.active_setting_text = gs.get("setting", "")
		quest.current_act = gs.get("act", 1)

		update_character_ui()
		if ui.has("map_view"):
			ui["map_view"].root_loc = quest.current_location
			ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)

	update_smartbar_ui()
	rebuild_narrative()

func _resume_pending_generation(task: Dictionary) -> void:
	var task_type = task.get("type", "")
	var content = task.get("content", "")
	active_pending_task.clear()
	_trigger_auto_save()

	show_toast("🔄 Восстановление прерванной генерации...")
	match task_type:
		"campaign":
			if ui.has("setting_text_edit") and content != "":
				ui["setting_text_edit"].text = content
			_on_start_generate_campaign_pressed()
		"game_action":
			set_mode("game")
			handle_choice(content)
		"chat_message":
			set_mode("chat")
			ui["narrative_box"].clear()
			ui["narrative_box"].visible = true
			ui["narrative_box"].append_text("[color=#38bdf8][font_size=%d]Вы: %s[/font_size][/color]\n\n" % [layout.current_font_size + 1, content])
			NarrativeManager.scroll_to_bottom(ui)
			set_ui_locked(true); ui["live_thinking_box"].clear()
			active_pending_task = {"type": "chat_message", "content": content}
			_trigger_auto_save()
			story.send_chat_message(content, get_tree())

func _apply_preset_to_ui(preset_data: Dictionary) -> void:
	var pname: String = str(preset_data.get("name", "")).to_lower()
	if pname.contains("мацион") or pname.contains("фрегат") or pname.contains("звезда"):
		_current_genre = "scifi"
	elif pname.contains("фэнтез") or pname.contains("орден"):
		_current_genre = "fantasy"
	elif pname.contains("нуар") or pname.contains("детектив"):
		_current_genre = "noir"
	else:
		_current_genre = "expedition"
	_sync_relief_background()
	if ui.has("setting_text_edit"):
		ui["setting_text_edit"].text = preset_data.get("setting", "")

	var p = preset_data.get("params", {})
	if ui.has("param_diff_opt"):
		match p.get("difficulty", "hard"):
			"easy": ui["param_diff_opt"].selected = 0
			"medium": ui["param_diff_opt"].selected = 1
			"hard": ui["param_diff_opt"].selected = 2
			"nightmare": ui["param_diff_opt"].selected = 3

	var acts_val = p.get("acts", 3)
	if ui.has("param_acts_input"):
		ui["param_acts_input"].text = str(acts_val)
	if ui.has("param_acts_slider"):
		ui["param_acts_slider"].value = clamp(acts_val, 1, 5)

	var locs_val = p.get("locations_count", 5)
	if ui.has("param_loc_input"):
		ui["param_loc_input"].text = str(locs_val)
	if ui.has("param_loc_slider"):
		ui["param_loc_slider"].value = clamp(locs_val, 3, 8)

	if ui.has("param_permadeath_check"):
		ui["param_permadeath_check"].button_pressed = p.get("permadeath", true)

func _collect_scenario_params_from_ui() -> void:
	if not ui.has("param_diff_opt"): return
	var diff_map = ["easy", "medium", "hard", "nightmare"]
	quest.scenario_params["difficulty"] = diff_map[ui["param_diff_opt"].selected]

	if ui.has("param_acts_input") and ui["param_acts_input"].text.is_valid_int():
		quest.scenario_params["acts"] = max(1, int(ui["param_acts_input"].text))
	else:
		quest.scenario_params["acts"] = int(ui["param_acts_slider"].value)

	if ui.has("param_loc_input") and ui["param_loc_input"].text.is_valid_int():
		quest.scenario_params["locations_count"] = max(2, int(ui["param_loc_input"].text))
	else:
		quest.scenario_params["locations_count"] = int(ui["param_loc_slider"].value)

	quest.scenario_params["permadeath"] = ui["param_permadeath_check"].button_pressed

func _on_sandbox_game_loaded(data: Dictionary) -> void:
	set_mode("game")
	sandbox_manager.load_game_from_data(data)
	show_toast("🎮 Мини-игра '%s' загружена!" % data.get("title", "Игра"))
	_trigger_auto_save()

func _on_start_demo_prison_pressed() -> void:
	if is_generating:
		return
	if sandbox_manager != null and sandbox_manager.is_active:
		sandbox_manager.set_game_focus(false)
		sandbox_manager.is_active = false
		if sandbox_manager.sandbox_panel != null:
			sandbox_manager.sandbox_panel.visible = false
	story.current_mode = "game"
	story.game_story_log.clear()
	_current_genre = "scifi"
	var intro_text: String = prison_demo.start_campaign(quest)
	if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
	if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
	if ui.has("messages_scroll"): ui["messages_scroll"].visible = true
	story.add_story_entry("", intro_text, "", {}, "⛓️ Эталонный квест (офлайн) | 0.0s | 0 tok", "offline", "офлайн")
	story.dynamic_game_choices = prison_demo.get_location_choices(quest)
	layout.apply_mode_visibility("game", false, true)
	_sync_relief_background()
	update_character_ui()
	ui["map_view"].root_loc = quest.current_location
	ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
	ui["choices_container"].visible = true
	rebuild_narrative()
	_trigger_auto_save()
	show_toast("⛓️ Запущен эталонный квест «Тюрьма: Колония Мацион» (офлайн)")

func _on_start_generate_campaign_pressed() -> void:
	var s = ui["setting_text_edit"].text.strip_edges()
	if s == "": return
	prison_demo.reset()
	_collect_scenario_params_from_ui()
	if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
	if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
	if ui.has("messages_scroll"): ui["messages_scroll"].visible = true
	ui["live_status_label"].text = "🚀 Создание кампании и карты мира..."
	ui["live_status_label"].modulate = Color("#38bdf8")
	set_ui_locked(true)
	active_pending_task = {"type": "campaign", "content": s}
	_trigger_auto_save()
	story.start_campaign_generation(s, get_tree())

func _on_quest_blueprint_loaded(json: Dictionary) -> void:
	prison_demo.reset()
	quest.apply_generated_blueprint(json, json.get("title", "Загруженный квест"))
	if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
	if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
	if ui.has("messages_scroll"): ui["messages_scroll"].visible = true
	story.game_story_log.clear()
	story.dynamic_game_choices = quest.generate_location_choices()
	story.add_story_entry("", quest.world_graph[quest.current_location].get("desc", "Приключение начинается..."))
	update_character_ui()
	ui["map_view"].root_loc = quest.current_location
	ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
	ui["choices_container"].visible = true
	rebuild_narrative()
	_trigger_auto_save()

func _on_session_data_loaded(json: Dictionary) -> void:
	var cfg = json.get("config", {})
	api.base_url = cfg.get("address", api.base_url)
	api.provider = cfg.get("provider", api.provider)
	api.auth_type = cfg.get("authType", api.auth_type)
	if str(cfg.get("token", "")).strip_edges() != "":
		api.auth_token = cfg["token"]
	api.model_name = cfg.get("model", api.model_name)

	if json.has("mode"): set_mode(json["mode"])
	if json.has("messages"):
		if story.current_mode == "game": story.game_story_log = json["messages"]
		else: story.chat_story_log = json["messages"]

	if json.has("gameState"):
		var gs = json["gameState"]
		quest.is_game_active = gs.get("active", false)
		quest.current_location = gs.get("currentLocation", "Камера")
		quest.inventory = gs.get("inventory", [])
		quest.stats = gs.get("stats", {})
		quest.world_graph = gs.get("world_graph", {})
		quest.visited_locations = gs.get("visited", [])
		quest.revealed_locations = gs.get("revealed", [])
		quest.active_campaign_title = gs.get("title", "Квест")
		update_character_ui()
		ui["map_view"].root_loc = quest.current_location
		ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
		ui["choices_container"].visible = true

	settings_drawer.save_settings()
	settings_drawer.build_ui()
	update_smartbar_ui()
	rebuild_narrative()
	_trigger_auto_save()
	show_toast("Сессия успешно загружена!")

func _on_input_text_changed() -> void:
	var lines = ui["input_text_edit"].get_line_count()
	var font = ui["input_text_edit"].get_theme_font("font")
	var font_sz = ui["input_text_edit"].get_theme_font_size("font_size")
	var line_h = font.get_height(font_sz) if font else 24.0
	ui["input_text_edit"].custom_minimum_size.y = clamp(clamp(lines, 1, 6) * line_h + 24.0, 56.0, 160.0)

func _on_input_gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			if not (event.shift_pressed or event.ctrl_pressed):
				accept_event()
				_submit_input()

func _submit_input() -> void:
	var text = ui["input_text_edit"].text.strip_edges()
	if text == "": return

	if is_generating:
		if story.current_mode == "chat":
			story.chat_queue.append(text)
			ui["input_text_edit"].text = ""; _on_input_text_changed()
			show_toast("Сообщение добавлено в очередь (%d)" % story.chat_queue.size())
		return

	ui["input_text_edit"].text = ""; _on_input_text_changed()

	if story.current_mode == "game":
		if not quest.is_game_active and not sandbox_manager.is_active:
			# Квест ещё не начат — пользователь попросил создать мини-игру!
			set_ui_locked(true)
			ui["live_status_label"].text = "🚀 Генерация игры по запросу..."
			ui["live_status_label"].modulate = Color("#38bdf8")
			sandbox_manager.start_new_game(text)
		elif sandbox_manager.is_active:
			# Песочница уже открыта — пользователь вносит правки в код игры!
			set_ui_locked(true)
			ui["live_status_label"].text = "⚙️ Применение правок к игре..."
			ui["live_status_label"].modulate = Color("#38bdf8")
			sandbox_manager.edit_game(text)
		else:
			# Идет обычный текстовый квест
			handle_choice(text)
	else:
		# Чат (с поддержкой MCP-агента при наличии активных инструментов)
		ui["narrative_box"].clear()
		ui["narrative_box"].visible = true
		ui["narrative_box"].append_text("[color=#38bdf8][font_size=%d]Вы: %s[/font_size][/color]\n\n" % [layout.current_font_size + 1, CommonStyle.escape_bbcode(text)])
		ui["last_user_card"] = ui["narrative_box"]
		NarrativeManager.smart_scroll(ui)
		set_ui_locked(true); ui["live_thinking_box"].clear()
		active_pending_task = {"type": "chat_message", "content": text}
		_trigger_auto_save()
		if mcp_manager != null and mcp_manager.has_active_tools():
			_start_mcp_agent_chat(text)
		else:
			_mcp_agent_active = false
			story.send_chat_message(text, get_tree())

func handle_choice(choice_text: String) -> void:
	if is_generating or quest.is_game_over: return

	if prison_demo != null and prison_demo.is_active:
		var demo_res: Dictionary = prison_demo.handle_choice(choice_text, quest)
		if bool(demo_res.get("handled", false)):
			var d_narr: String = str(demo_res.get("narration", ""))
			var d_deltas_var: Variant = demo_res.get("deltas", [])
			if d_deltas_var is Array and (d_deltas_var as Array).size() > 0:
				var d_parts: PackedStringArray = PackedStringArray()
				for dv in (d_deltas_var as Array):
					d_parts.append(str(dv))
				d_narr += "\n\n[color=#38bdf8]📊 " + " · ".join(d_parts) + "[/color]"
			if bool(demo_res.get("is_ending", false)):
				var end_win: bool = bool(demo_res.get("victory", false))
				var end_ttl: String = str(demo_res.get("ending_title", ""))
				var end_rsn: String = str(demo_res.get("ending_reason", ""))
				d_narr += GameStyle.format_game_over(end_win, (end_ttl + " — " + end_rsn) if end_ttl != "" else end_rsn)
			story.add_story_entry(choice_text, d_narr, "", {}, "⛓️ Эталонный квест (офлайн) | 0.0s | 0 tok", "offline", "офлайн")
			update_character_ui()
			story.dynamic_game_choices = prison_demo.get_location_choices(quest)
			ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
			ui["choices_container"].visible = true
			rebuild_narrative()
			_trigger_auto_save()
			return

	var act_res = quest.execute_action(choice_text)
	if act_res.get("found", false):
		var narr = act_res["narration"]
		if act_res.get("is_ending", false):
			narr += GameStyle.format_game_over(act_res.get("victory", false), "Цель кампании достигнута!" if act_res.get("victory", false) else "Ваша история завершилась поражением.")
		story.add_story_entry(choice_text, narr, "", {}, "🤖 Скрипт | 0.0s | 0 tok", api.model_name, "офлайн")
		update_character_ui()
		story.dynamic_game_choices = quest.generate_location_choices()
		ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
		ui["choices_container"].visible = true
		rebuild_narrative()
		story.check_and_trigger_world_expansion(get_tree())
		_trigger_auto_save()
		return

	var matched_conn: String = ""
	var low_choice: String = CommonStyle.strip_entity_tags(choice_text).strip_edges().to_lower()
	for c_raw in quest.get_connections():
		var c_str: String = str(c_raw)
		if low_choice == c_str.to_lower() or low_choice == ("перейти в " + c_str.to_lower()) or low_choice == RuDeclension.format_move_label(c_str).to_lower():
			matched_conn = c_str
			break
	if matched_conn != "" or choice_text.begins_with("Перейти в "):
		var target_loc: String = matched_conn if matched_conn != "" else choice_text.replace("Перейти в ", "").strip_edges()
		var move_res = quest.try_move(target_loc)
		var narr = move_res.get("narration", "Вы переходите в [локация: " + target_loc + "].") if move_res is Dictionary else ""
		if move_res is Dictionary and move_res.get("is_ending", false):
			narr += GameStyle.format_game_over(move_res.get("victory", false), "Цель кампании достигнута!" if move_res.get("victory", false) else "Ваша история завершилась поражением.")
		story.add_story_entry(choice_text, narr, "", {}, "🤖 Топология | 0.0s | 0 tok", api.model_name, "офлайн")
		update_character_ui()
		story.dynamic_game_choices = quest.generate_location_choices()
		ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
		ui["choices_container"].visible = true
		rebuild_narrative()
		story.check_and_trigger_world_expansion(get_tree())
		_trigger_auto_save()
		return

	ui["narrative_box"].clear()
	ui["narrative_box"].visible = true
	ui["narrative_box"].append_text("[color=#38bdf8][font_size=%d]➤ %s[/font_size][/color]\n\n" % [layout.current_font_size + 1, CommonStyle.strip_entity_tags(choice_text)])
	ui["last_user_card"] = ui["narrative_box"]
	NarrativeManager.smart_scroll(ui)
	set_ui_locked(true); ui["live_thinking_box"].clear()
	active_pending_task = {"type": "game_action", "content": choice_text}
	_trigger_auto_save()
	story.send_player_choice(choice_text, get_tree())

func _on_stream_finished(narrative: String, thinking: String, stats_data: Dictionary) -> void:
	active_pending_task.clear()

	# Если ответ предназначался для генератора мини-игр песочницы
	if sandbox_manager and sandbox_manager.is_generating_game:
		sandbox_manager.on_stream_completed(narrative, thinking, stats_data)
		if not sandbox_manager.is_generating_game:
			set_ui_locked(false)
		update_smartbar_ui()
		return

	if story.current_mode == "chat" and _mcp_agent_active:
		_handle_mcp_agent_turn(narrative, thinking, stats_data)
		return

	var result = story.handle_stream_completed(narrative, thinking, stats_data, ui["setting_text_edit"].text)
	update_smartbar_ui()

	if result.has("blueprint_applied"):
		update_character_ui()
		ui["map_view"].root_loc = result["start_loc"]
		ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
		if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
		if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
		if ui.has("messages_scroll"): ui["messages_scroll"].visible = true
		if ui.has("choices_container"): ui["choices_container"].visible = true
		set_ui_locked(false)
		refresh_choices()
		_trigger_auto_save()
		return

	if result.has("turn_applied"):
		update_character_ui()
		ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
		ui["choices_container"].visible = true
		set_ui_locked(false)
		refresh_choices()
		story.check_and_trigger_world_expansion(get_tree())
		_trigger_auto_save()
		return

	set_ui_locked(false)
	_trigger_auto_save()
	if story.current_mode == "chat" and story.chat_queue.size() > 0:
		var next_text = story.chat_queue.pop_front()
		ui["input_text_edit"].text = next_text
		_submit_input()

func _on_stream_error(msg: String) -> void:
	active_pending_task.clear()
	_mcp_agent_active = false

	if sandbox_manager and sandbox_manager.is_generating_game:
		sandbox_manager.on_stream_error(msg)
		set_ui_locked(false)
		return

	story.add_story_entry(story.pending_user_action, "[color=#f87171]❌ Ошибка обращения к модели:\n" + msg + "[/color]")
	story.pending_user_action = ""
	set_ui_locked(false)
	_trigger_auto_save()

func _on_models_loaded(count: int, err: String) -> void:
	if count > 0:
		story.add_story_entry("", "[color=#38bdf8]🟢 Список моделей обновлен (%d шт.)[/color]" % count)
	else:
		story.add_story_entry("", "[color=#f87171]❌ Ошибка моделей от %s:\n%s[/color]" % [api.base_url, err])

func _on_clear_mode_pressed() -> void:
	active_pending_task.clear()
	story.clear_current_log()
	if story.current_mode == "game":
		prison_demo.reset()
		if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = true
		if ui.has("welcome_panel"): ui["welcome_panel"].visible = true
		if ui.has("messages_scroll"): ui["messages_scroll"].visible = false
		if ui.has("narrative_box"): ui["narrative_box"].visible = false
		if ui.has("choices_container"): ui["choices_container"].visible = false
	_trigger_auto_save()

func _on_save_quest_clicked() -> void:
	var p = quest.export_quest_file()
	if p != "": story.add_story_entry("", "[color=#2ecc71]💾 Сценарий сохранён в файл:\n%s[/color]" % p)

func update_smartbar_ui() -> void:
	var mode_tok: int = story.game_tokens if story.current_mode == "game" else story.chat_tokens
	var ctx_tok: int = story.game_context_tokens if story.current_mode == "game" else story.chat_context_tokens
	var v_dict: Dictionary = vendor_manager.find_vendor_by_url(api.base_url) if vendor_manager != null else {}
	var v_short: String = str(v_dict.get("name", "")).split("(")[0].strip_edges() if not v_dict.is_empty() else ""
	var is_fav: bool = vendor_manager != null and vendor_manager.is_favorite(str(v_dict.get("id", api.base_url)), api.model_name)
	var prefix: String = "★ " if is_fav else "🤖 "
	var vendor_part: String = (" · " + v_short) if v_short != "" else ""
	var is_compact: bool = layout != null and layout.is_mobile_view
	if is_compact:
		ui["smart_bar_button"].text = "%s%s ▾" % [prefix, api.model_name]
	else:
		ui["smart_bar_button"].text = "%s%s%s · %d tok · %d/32k ▾" % [prefix, api.model_name, vendor_part, mode_tok, ctx_tok]
	ui["smart_bar_button"].tooltip_text = "%s%s%s | %d tok | контекст %d/32k (клик — выбор модели)" % [prefix, api.model_name, vendor_part, mode_tok, ctx_tok]
	if ui.has("mcp_btn") and mcp_manager != null:
		var mcp_cnt: int = mcp_manager.get_active_count()
		if is_compact:
			ui["mcp_btn"].text = "🧩"
		elif mcp_cnt > 0:
			ui["mcp_btn"].text = "🧩 MCP (%d)" % mcp_cnt
		else:
			ui["mcp_btn"].text = "🧩 MCP"

func _on_viewport_resized() -> void:
	if _has_virtual_keyboard:
		var kb_height: int = DisplayServer.virtual_keyboard_get_height()
		if kb_height > 0:
			ui["root_margin"].add_theme_constant_override("margin_bottom", kb_height + 8)
		else:
			ui["root_margin"].add_theme_constant_override("margin_bottom", 8)
	else:
		ui["root_margin"].add_theme_constant_override("margin_bottom", 8)

	layout.update_layout(story.current_mode, quest.is_game_active, is_generating, quest, settings_drawer, rebuild_narrative)
	update_smartbar_ui()
	if vendors_modal != null and vendors_modal.visible:
		vendors_modal.resize_modal()
	if mcp_modal != null and mcp_modal.visible:
		mcp_modal.resize_modal()
	if model_switcher != null and model_switcher.is_open:
		model_switcher.resize_popup()
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.call_deferred("_position_drawer")

func _on_ui_scale_changed() -> void:
	_on_viewport_resized()
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.build_ui()
		settings_drawer.call_deferred("_position_drawer")

func _update_fast_mode_btn_ui() -> void:
	ui["fast_mode_btn"].text = "⚡ Быстро" if api.fast_mode else "🧠 С мыслями"
	ui["fast_mode_btn"].modulate = Color("#fbbf24") if api.fast_mode else Color(1, 1, 1, 1)

func _on_fast_mode_toggled() -> void:
	api.fast_mode = !api.fast_mode
	_update_fast_mode_btn_ui()
	settings_drawer.save_settings()

func set_mode(mode: String) -> void:
	if mode != "game" and sandbox_manager != null:
		sandbox_manager.set_game_focus(false)
	story.current_mode = mode
	layout.apply_mode_visibility(mode, is_generating, quest.is_game_active)
	_sync_relief_background()
	update_smartbar_ui()
	rebuild_narrative()
	_trigger_auto_save()

func rebuild_narrative() -> void:
	NarrativeManager.render_messages(
		ui,
		story.get_active_log(),
		story.current_mode,
		layout.current_font_size,
		_on_toggle_think_index,
		func(_txt: String): show_toast("📋 Сообщение скопировано")
	)
	refresh_choices()

func _on_toggle_think_index(idx: int) -> void:
	var log_arr: Array = story.get_active_log()
	if idx >= 0 and idx < log_arr.size():
		log_arr[idx]["thinking_expanded"] = not bool(log_arr[idx].get("thinking_expanded", false))
		rebuild_narrative()
		_trigger_auto_save()

func refresh_choices() -> void:
	if choice_manager:
		choice_manager.refresh(is_generating)

func _on_meta_clicked(meta: Variant) -> void:
	var s = str(meta)
	if s.begins_with("toggle_think_"):
		var idx = int(s.substr(13))
		var log_arr = story.get_active_log()
		if idx >= 0 and idx < log_arr.size():
			log_arr[idx]["thinking_expanded"] = !log_arr[idx].get("thinking_expanded", false)
			rebuild_narrative()
			_trigger_auto_save()

func _on_copy_all_pressed() -> void:
	if sandbox_manager and sandbox_manager.is_active:
		sandbox_manager.copy_current_content()
		return
	var transcript: String = NarrativeManager.build_plain_transcript(story.get_active_log(), story.current_mode)
	if transcript == "" and ui.has("narrative_box"):
		transcript = ui["narrative_box"].get_parsed_text()
	DisplayServer.clipboard_set(transcript)
	show_toast("📋 Весь диалог скопирован в буфер обмена!")

func show_toast(text: String) -> void:
	ui["live_status_label"].text = text
	ui["live_status_label"].modulate = Color("#38bdf8")
	await get_tree().create_timer(2.5).timeout
	if not is_generating and not is_bg_expanding and ui.has("live_status_label"):
		ui["live_status_label"].text = "🟢 Модель ожидает ваше действие"
		ui["live_status_label"].modulate = Color("#94a3b8")

func update_character_ui() -> void:
	var stats_text = ""
	for k in quest.stats:
		var icon = "❤️" if k == "HP" else "⏳"
		stats_text += "%s %s: %s   " % [icon, k, str(quest.stats[k])]
	ui["stats_label"].text = stats_text

	for child in ui["inventory_container"].get_children(): child.queue_free()
	for item in quest.inventory:
		var tag = Button.new()
		tag.text = CommonStyle.strip_entity_tags(str(item))
		tag.disabled = true
		tag.add_theme_stylebox_override("disabled", GameStyle.create_inventory_tag_style())
		ui["inventory_container"].add_child(tag)

func set_ui_locked(locked: bool) -> void:
	is_generating = locked
	var game_focus_locked: bool = sandbox_manager != null and sandbox_manager.is_game_focused
	ui["input_text_edit"].editable = (not locked) and (not game_focus_locked)
	ui["send_button"].disabled = locked
	ui["fast_mode_btn"].disabled = locked

	if not locked and not is_bg_expanding:
		ui["live_status_label"].text = "🟢 Модель ожидает ваше действие"
		ui["live_status_label"].modulate = Color("#94a3b8")
		ui["live_thinking_toggle_btn"].visible = false
		ui["live_thinking_box"].visible = false

	refresh_choices()

func _on_stream_status_changed(status_text: String, elapsed: float, tokens: int) -> void:
	ui["live_status_label"].text = "%s (⏱️ %.1fs | 🔢 %d tok)" % [status_text, elapsed, tokens]
	ui["live_status_label"].modulate = Color("#38bdf8")

func _on_token_received(delta: String) -> void:
	if story.current_mode == "chat":
		ui["narrative_box"].visible = true
		ui["narrative_box"].append_text(CommonStyle.format_bbcode(delta))
		NarrativeManager.scroll_to_bottom(ui)

func _on_thinking_token_received(delta: String) -> void:
	ui["live_thinking_toggle_btn"].visible = true
	ui["live_thinking_box"].append_text(delta)
func _on_open_vendors_pressed() -> void:
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.close()
	if vendors_modal != null:
		vendors_modal.open_modal()

func _on_open_mcp_pressed() -> void:
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.close()
	if mcp_modal != null:
		mcp_modal.open_modal()

func _start_mcp_agent_chat(user_text: String) -> void:
	_mcp_agent_active = true
	_mcp_agent_step = 0
	_mcp_agent_traces.clear()
	_mcp_agent_user_text = user_text
	_mcp_agent_thinking = ""
	_mcp_agent_messages.clear()
	var sys_prompt: String = "Ты — толковый AI-ассистент. Отвечай на языке пользователя, используй Markdown и блоки кода с указанием языка.\n\n" + mcp_manager.build_agent_system_prompt()
	_mcp_agent_messages.append({"role": "system", "content": sys_prompt})
	var hist: Array = story.chat_story_log
	var start_idx: int = max(0, hist.size() - 6)
	for i in range(start_idx, hist.size()):
		var entry_var: Variant = hist[i]
		if entry_var is Dictionary:
			var e: Dictionary = entry_var
			var act: String = str(e.get("action", "")).strip_edges()
			var nar: String = str(e.get("narrative", "")).strip_edges()
			if act != "":
				_mcp_agent_messages.append({"role": "user", "content": act})
			if nar != "":
				_mcp_agent_messages.append({"role": "assistant", "content": nar})
	_mcp_agent_messages.append({"role": "user", "content": user_text})
	api.send_chat(_mcp_agent_messages, get_tree(), false)

func _handle_mcp_agent_turn(narrative: String, thinking: String, stats_data: Dictionary) -> void:
	if thinking.strip_edges() != "":
		_mcp_agent_thinking = (_mcp_agent_thinking + "\n\n" + thinking.strip_edges()).strip_edges()
	story.chat_tokens += int(stats_data.get("content_tokens", 0))
	if int(stats_data.get("prompt_tokens", 0)) > 0:
		story.chat_context_tokens = int(stats_data.get("prompt_tokens", 0))
	var calls: Array[Dictionary] = mcp_manager.extract_mcp_calls(narrative)
	if not calls.is_empty() and _mcp_agent_step < 4:
		_mcp_agent_step += 1
		var res_blocks: Array[String] = []
		for c in calls:
			var t_name: String = str(c.get("tool", ""))
			var s_id: String = str(c.get("serverId", ""))
			var srv: Dictionary = mcp_manager.find_server_for_call(s_id, t_name)
			if srv.is_empty():
				res_blocks.append("Инструмент %s: активный MCP-сервер не найден." % t_name)
				continue
			var srv_name: String = str(srv.get("name", "MCP"))
			ui["live_status_label"].text = "🧩 Выполняю MCP: %s → %s..." % [srv_name, t_name]
			ui["live_status_label"].modulate = Color("#38bdf8")
			var args_var: Variant = c.get("arguments", {})
			var args_d: Dictionary = args_var if args_var is Dictionary else {}
			var call_res: Dictionary = await mcp_manager.call_tool(get_tree(), str(srv.get("id", "")), t_name, args_d)
			var out_txt: String = str(call_res.get("output", ""))
			var is_err: bool = (not bool(call_res.get("ok", false))) or bool(call_res.get("is_error", false))
			_mcp_agent_traces.append({
				"server_name": srv_name,
				"tool_name": t_name,
				"is_error": is_err,
				"output": out_txt.substr(0, 2000)
			})
			res_blocks.append("Результат MCP [%s / %s] (%s):\n%s" % [srv_name, t_name, "ОШИБКА" if is_err else "OK", out_txt.substr(0, 5000)])
		_mcp_agent_messages.append({"role": "assistant", "content": narrative})
		_mcp_agent_messages.append({"role": "user", "content": "[MCP_TOOL_RESULTS]\n" + "\n\n".join(res_blocks) + "\n\nИспользуй эти реальные данные и дай пользователю итоговый ответ в Markdown (или вызови следующий инструмент, если необходимо)."})
		ui["narrative_box"].clear()
		ui["narrative_box"].append_text("[color=#38bdf8][font_size=%d]Вы: %s[/font_size][/color]\n\n" % [layout.current_font_size + 1, CommonStyle.escape_bbcode(_mcp_agent_user_text)])
		api.send_chat(_mcp_agent_messages, get_tree(), false)
		return

	var final_text: String = mcp_manager.strip_mcp_call_blocks(narrative)
	if final_text == "":
		final_text = narrative.strip_edges()
	var entry: Dictionary = {
		"action": _mcp_agent_user_text,
		"narrative": final_text,
		"thinking": _mcp_agent_thinking,
		"thinking_expanded": false,
		"stats": stats_data,
		"model": api.model_name,
		"address": api.base_url,
		"mcp_calls": _mcp_agent_traces.duplicate(true)
	}
	story.chat_story_log.append(entry)
	_mcp_agent_active = false
	update_smartbar_ui()
	rebuild_narrative()
	set_ui_locked(false)
	_trigger_auto_save()
	if story.chat_queue.size() > 0:
		var next_text: String = story.chat_queue.pop_front()
		ui["input_text_edit"].text = next_text
		_submit_input()

func _on_vendor_applied(vendor: Dictionary, model_name: String) -> void:
	if settings_drawer != null:
		settings_drawer.apply_vendor_selection(vendor, model_name)
	update_smartbar_ui()
	show_toast("🔌 Активен: %s (%s)" % [str(vendor.get("name", "")), api.model_name])

func _apply_window_icon() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var tex: Resource = ResourceLoader.load("res://icon.png")
	if tex is Texture2D:
		var img: Image = (tex as Texture2D).get_image()
		if img != null and not img.is_empty():
			var framed: Image = CommonStyle.apply_lime_icon_border(img, true)
			DisplayServer.set_icon(framed)
			_log_step("Main: иконка окна и панели задач с салатовым контуром установлена из res://icon.png")

func _sync_relief_background() -> void:
	if not ui.has("relief_bg"):
		return
	var relief: Control = ui["relief_bg"]
	var pat: String = ThemeManager.bg_pattern
	relief.visible = (pat != "none")
	var g: String = _current_genre if (story != null and story.current_mode == "game") else "scifi"
	if relief.has_method("apply_style"):
		relief.call("apply_style", g, ThemeManager.is_dark(), pat)

func _on_bg_pattern_changed() -> void:
	_sync_relief_background()
	if settings_drawer != null:
		settings_drawer.build_ui()
	show_toast("Фон: " + ThemeManager.get_bg_pattern_label(ThemeManager.bg_pattern))

func _apply_theme_to_ui() -> void:
	var font_sz: int = layout.current_font_size if layout != null else 16
	theme = ThemeManager.create_theme(font_sz)
	if ui.has("theme_btn"):
		ui["theme_btn"].text = ThemeManager.get_mode_label()
	_sync_relief_background()
	if ui.has("map_view"):
		ui["map_view"].queue_redraw()
	if settings_drawer != null:
		settings_drawer.build_ui()
	if sandbox_manager != null:
		sandbox_manager.apply_theme()
	if quest != null and quest.is_game_active:
		update_character_ui()
		refresh_choices()
	if story != null and ui.has("narrative_box"):
		rebuild_narrative()

func _on_theme_button_pressed() -> void:
	ThemeManager.cycle_mode()
	_apply_theme_to_ui()
	show_toast("Тема переключена: " + ThemeManager.get_mode_label())

func _bind_updater() -> void:
	var updater: Node = get_node_or_null("/root/UpdateManager")
	if updater == null:
		_log_step("Main._bind_updater: UpdateManager autoload не найден!")
		return
	if updater.has_signal("update_available"):
		updater.connect("update_available", _on_update_available)
	if updater.has_signal("up_to_date"):
		updater.connect("up_to_date", func(ver: String): show_toast("Установлена актуальная версия v" + ver))
	if updater.has_signal("check_failed"):
		updater.connect("check_failed", func(err_msg: String): show_toast("Обновление: " + err_msg))
	if updater.has_signal("download_progress"):
		updater.connect("download_progress", _on_update_download_progress)
	if updater.has_signal("update_install_started"):
		updater.connect("update_install_started", func(msg: String): show_toast(msg))
	if updater.has_signal("update_install_failed"):
		updater.connect("update_install_failed", func(msg: String): show_toast("Ошибка обновления: " + msg))
	# Если UpdateManager уже успел найти обновление до подключения сигнала — сразу показываем баннер
	var cached_rel: Variant = updater.get("last_release_info")
	if cached_rel is Dictionary and not (cached_rel as Dictionary).is_empty():
		_on_update_available(cached_rel as Dictionary)

func _on_update_available(info: Dictionary) -> void:
	_pending_update_info = info
	if not ui.has("update_banner"):
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var bsb: StyleBoxFlat = StyleBoxFlat.new()
	bsb.bg_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.14)
	bsb.border_color = pal["accent"]
	bsb.set_border_width_all(1)
	bsb.set_corner_radius_all(8)
	bsb.content_margin_left = 10
	bsb.content_margin_right = 10
	bsb.content_margin_top = 6
	bsb.content_margin_bottom = 6
	ui["update_banner"].add_theme_stylebox_override("panel", bsb)
	var ver: String = str(info.get("tag", info.get("version", "")))
	if ui.has("update_banner_label"):
		ui["update_banner_label"].text = "⬆️ Доступно обновление %s (текущая v%s)" % [ver, str(info.get("current_version", ""))]
	ui["update_banner"].visible = true
	show_toast("Доступно обновление %s" % ver)

func _on_update_now_pressed() -> void:
	var updater: Node = get_node_or_null("/root/UpdateManager")
	if updater != null and updater.has_method("download_and_apply_update"):
		updater.call("download_and_apply_update", _pending_update_info)

func _on_update_skip_pressed() -> void:
	var updater: Node = get_node_or_null("/root/UpdateManager")
	var ver: String = str(_pending_update_info.get("version", ""))
	if updater != null and updater.has_method("skip_version") and not ver.is_empty():
		updater.call("skip_version", ver)
	if ui.has("update_banner"):
		ui["update_banner"].visible = false
	show_toast("Версия v%s пропущена до следующего релиза" % ver)

func _on_update_download_progress(received: int, total: int) -> void:
	if total > 0 and ui.has("update_banner_label"):
		var pct: int = int(round(float(received) * 100.0 / float(total)))
		ui["update_banner_label"].text = "Загрузка обновления: %d%%..." % pct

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
var custom_api_manager: CustomApiManager
var web_search_manager: WebSearchManager

var _mmb_scrolling: bool = false
var _mmb_origin: Vector2 = Vector2.ZERO
var _mmb_scroll_accum: float = 0.0
var _mmb_target: ScrollContainer = null
var _mmb_indicator: PanelContainer = null

var ui: Dictionary = {}
var sandbox_manager: SandboxManager
var is_generating: bool = false
var is_bg_expanding: bool = false
var active_pending_task: Dictionary = {}
var _has_virtual_keyboard: bool = false
var _last_kb_height: int = 0
var _current_genre: String = "scifi"
const MAX_MCP_AGENT_STEPS: int = 8

var _pending_update_info: Dictionary = {}
var _is_update_downloading: bool = false
var _mcp_agent_active: bool = false
var _mcp_agent_wrapup: bool = false
var _mcp_agent_step: int = 0
var _mcp_agent_messages: Array = []
var _mcp_agent_traces: Array = []
var _mcp_agent_user_text: String = ""
var _mcp_agent_user_timestamp: String = ""
var _mcp_agent_thinking: String = ""
var _pending_user_timestamp: String = ""

func _log_step(msg: String) -> void:
	var logger: Node = get_node_or_null("/root/AppLogger")
	if logger != null and logger.has_method("info"):
		logger.call("info", msg)

func _format_now_timestamp() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system(false)
	return "%02d.%02d.%04d %02d:%02d" % [
		int(dt.get("day", 1)),
		int(dt.get("month", 1)),
		int(dt.get("year", 2026)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0))
	]

func _stamp_latest_log_entry(user_ts: String = "") -> void:
	var log_arr: Array = story.get_active_log()
	if log_arr.is_empty():
		return
	var last_var: Variant = log_arr[log_arr.size() - 1]
	if last_var is Dictionary:
		var last_d: Dictionary = last_var
		if str(last_d.get("timestamp", "")).strip_edges() == "":
			last_d["timestamp"] = _format_now_timestamp()
		if user_ts != "" and str(last_d.get("user_timestamp", "")).strip_edges() == "":
			last_d["user_timestamp"] = user_ts

func _ready() -> void:
	_log_step("Main._ready: старт инициализации")
	_has_virtual_keyboard = DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)
	api = ApiClient.new()
	quest = QuestEngine.new()
	story = StoryController.new(quest, api)
	vendor_manager = VendorManager.new()
	mcp_manager = McpManager.new()
	custom_api_manager = CustomApiManager.new()
	web_search_manager = WebSearchManager.new()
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
	web_search_manager.enabled = settings_drawer.web_search_enabled
	settings_drawer.open_vendors_requested.connect(_on_open_vendors_pressed)
	settings_drawer.open_mcp_requested.connect(_on_open_mcp_pressed)
	settings_drawer.ui_scale_changed.connect(_on_ui_scale_changed)
	settings_drawer.bg_pattern_changed.connect(_on_bg_pattern_changed)
	if settings_drawer.has_signal("install_update_requested"):
		settings_drawer.install_update_requested.connect(_on_update_now_pressed)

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
	mcp_modal.setup(mcp_manager, custom_api_manager)
	mcp_modal.mcp_changed.connect(func(): update_smartbar_ui())
	_setup_mmb_indicator()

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
	_inject_web_search_btn()
	_apply_theme_to_ui()
	_update_fast_mode_btn_ui()
	_update_web_search_btn_ui()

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
			_set_live_status_color(true)
		elif not is_generating:
			ui["live_status_label"].text = "🟢 Модель ожидает ваше действие"
			_set_live_status_color(false)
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
	# Кнопка установки обновлений перенесена в SettingsDrawer; в статус-баре отображается только текст

	for p_key in quest.presets:
		var b = Button.new()
		var p_data = quest.presets[p_key]
		b.text = "📜 " + p_data["name"]
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(func(): _apply_preset_to_ui(p_data))
		ui["quest_preset_buttons_box"].add_child(b)

	_apply_preset_to_ui(quest.presets["prison"])

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_trigger_auto_save()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_stop_mmb_scroll()

func _setup_mmb_indicator() -> void:
	_mmb_indicator = PanelContainer.new()
	_mmb_indicator.visible = false
	_mmb_indicator.z_index = 220
	_mmb_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mmb_indicator.custom_minimum_size = Vector2(30, 30)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.22, 0.88)
	sb.border_color = Color(0.31, 0.67, 1.0, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(15)
	_mmb_indicator.add_theme_stylebox_override("panel", sb)
	var lbl: Label = Label.new()
	lbl.text = "↕"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_color_override("font_color", Color("#38bdf8"))
	lbl.add_theme_font_size_override("font_size", 15)
	_mmb_indicator.add_child(lbl)
	add_child(_mmb_indicator)

func _stop_mmb_scroll() -> void:
	_mmb_scrolling = false
	_mmb_scroll_accum = 0.0
	_mmb_target = null
	if _mmb_indicator != null:
		_mmb_indicator.visible = false

func _is_scrollable_container(sc: ScrollContainer) -> bool:
	if sc == null or not is_instance_valid(sc) or not sc.is_visible_in_tree():
		return false
	var vb: VScrollBar = sc.get_v_scroll_bar()
	if vb == null:
		return false
	return vb.max_value > vb.page + 1.0

func _get_active_scroll_container() -> ScrollContainer:
	if sandbox_manager != null and sandbox_manager.is_active and sandbox_manager.chat_scroll != null and sandbox_manager.chat_scroll.is_visible_in_tree():
		return sandbox_manager.chat_scroll
	if ui.has("welcome_scroll") and ui["welcome_scroll"] is ScrollContainer and (ui["welcome_scroll"] as ScrollContainer).is_visible_in_tree():
		return ui["welcome_scroll"] as ScrollContainer
	if ui.has("messages_scroll") and ui["messages_scroll"] is ScrollContainer and (ui["messages_scroll"] as ScrollContainer).is_visible_in_tree():
		return ui["messages_scroll"] as ScrollContainer
	return null

func _find_scroll_under_mouse(node: Node, pos: Vector2) -> ScrollContainer:
	if node is Control:
		var ctrl: Control = node as Control
		if not ctrl.visible:
			return null
	var ch_count: int = node.get_child_count()
	for i in range(ch_count - 1, -1, -1):
		var found: ScrollContainer = _find_scroll_under_mouse(node.get_child(i), pos)
		if found != null:
			return found
	if node is ScrollContainer:
		var sc: ScrollContainer = node as ScrollContainer
		if _is_scrollable_container(sc) and sc.get_global_rect().has_point(pos):
			return sc
	return null

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				var sc: ScrollContainer = _find_scroll_under_mouse(self, mb.position)
				if sc == null:
					var fallback_sc: ScrollContainer = _get_active_scroll_container()
					if _is_scrollable_container(fallback_sc):
						sc = fallback_sc
				if sc != null:
					_mmb_scrolling = true
					_mmb_origin = mb.position
					_mmb_scroll_accum = 0.0
					_mmb_target = sc
					if _mmb_indicator != null:
						_mmb_indicator.position = mb.position - Vector2(15, 15)
						_mmb_indicator.visible = true
					get_viewport().set_input_as_handled()
			else:
				if _mmb_scrolling:
					_stop_mmb_scroll()
					get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed:
			return
		if ke.keycode == KEY_ESCAPE and _mmb_scrolling:
			_stop_mmb_scroll()
			get_viewport().set_input_as_handled()
			return
		if (ke.keycode == KEY_PAGEUP or ke.keycode == KEY_PAGEDOWN) and not ke.ctrl_pressed and not ke.alt_pressed and not ke.meta_pressed:
			if (mcp_modal != null and mcp_modal.visible) or (vendors_modal != null and vendors_modal.visible) or (settings_drawer != null and settings_drawer.is_open) or (model_switcher != null and model_switcher.is_open):
				return
			if sandbox_manager != null and sandbox_manager.is_active and sandbox_manager.is_game_focused:
				return
			var focus_owner: Control = get_viewport().gui_get_focus_owner()
			if focus_owner is TextEdit or focus_owner is CodeEdit:
				return
			var sc_key: ScrollContainer = _get_active_scroll_container()
			if sc_key != null:
				var step_y: int = maxi(160, int(round(sc_key.size.y * 0.85)))
				var dir_sign: int = -1 if ke.keycode == KEY_PAGEUP else 1
				sc_key.scroll_vertical = maxi(0, sc_key.scroll_vertical + dir_sign * step_y)
				get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _mmb_scrolling:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) or not is_instance_valid(_mmb_target) or not _mmb_target.is_visible_in_tree():
			_stop_mmb_scroll()
		else:
			var dy: float = get_viewport().get_mouse_position().y - _mmb_origin.y
			if absf(dy) > 10.0:
				var dist: float = absf(dy) - 10.0
				var speed: float = signf(dy) * minf(2800.0, pow(dist / 14.0, 1.45) * 420.0)
				_mmb_scroll_accum += speed * delta
				var step_px: int = int(_mmb_scroll_accum)
				if step_px != 0:
					_mmb_scroll_accum -= float(step_px)
					_mmb_target.scroll_vertical = maxi(0, _mmb_target.scroll_vertical + step_px)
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
	_set_live_status_color(true)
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
			_set_live_status_color(true)
			sandbox_manager.start_new_game(text)
		elif sandbox_manager.is_active:
			# Песочница уже открыта — пользователь вносит правки в код игры!
			set_ui_locked(true)
			ui["live_status_label"].text = "⚙️ Применение правок к игре..."
			_set_live_status_color(true)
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
		_pending_user_timestamp = _format_now_timestamp()
		var has_tools: bool = (mcp_manager != null and mcp_manager.has_active_tools()) or (custom_api_manager != null and custom_api_manager.has_active_apis()) or (web_search_manager != null and web_search_manager.enabled)
		if has_tools:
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
	_stamp_latest_log_entry(_pending_user_timestamp)
	_pending_user_timestamp = ""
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

	rebuild_narrative()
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
	_stamp_latest_log_entry(_pending_user_timestamp)
	_pending_user_timestamp = ""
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
	var is_compact: bool = layout != null and (layout.is_mobile_view or layout.is_compact_bar)
	if is_compact:
		ui["smart_bar_button"].text = "%s%s ▾" % [prefix, api.model_name]
	else:
		ui["smart_bar_button"].text = "%s%s%s · %d tok · %d/32k ▾" % [prefix, api.model_name, vendor_part, mode_tok, ctx_tok]
	ui["smart_bar_button"].tooltip_text = "%s%s%s | %d tok | контекст %d/32k (клик — выбор модели)" % [prefix, api.model_name, vendor_part, mode_tok, ctx_tok]
	if ui.has("mcp_btn"):
		var mcp_cnt: int = (mcp_manager.get_active_count() if mcp_manager != null else 0) + (custom_api_manager.get_active_count() if custom_api_manager != null else 0)
		if is_compact:
			ui["mcp_btn"].text = "🧩"
		elif mcp_cnt > 0:
			ui["mcp_btn"].text = "🧩 MCP (%d)" % mcp_cnt
		else:
			ui["mcp_btn"].text = "🧩 MCP"
	_update_fast_mode_btn_ui()
	_update_web_search_btn_ui()
	if not _is_update_downloading and not _pending_update_info.is_empty():
		_refresh_update_status_label()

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

func _set_live_status_color(is_accent: bool) -> void:
	if not ui.has("live_status_label"):
		return
	var lbl: Label = ui["live_status_label"]
	var pal: Dictionary = ThemeManager.get_palette()
	lbl.modulate = Color(1.0, 1.0, 1.0, lbl.modulate.a)
	lbl.add_theme_color_override("font_color", pal["accent"] if is_accent else pal["text_muted"])

func _update_fast_mode_btn_ui() -> void:
	var btn: Button = ui["fast_mode_btn"]
	var is_compact: bool = layout != null and (layout.is_mobile_view or layout.is_compact_bar)
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.custom_minimum_size.x = 0.0
	if is_compact:
		btn.text = "⚡" if api.fast_mode else "🧠"
	else:
		btn.text = "⚡ Быстро" if api.fast_mode else "🧠 С мыслями"
	btn.tooltip_text = "Быстрый режим (без размышлений)" if api.fast_mode else "Режим с размышлениями"
	btn.modulate = Color.WHITE
	if api.fast_mode:
		var fast_col: Color = Color("#fbbf24") if ThemeManager.is_dark() else Color("#b45309")
		btn.add_theme_color_override("font_color", fast_col)
		btn.add_theme_color_override("font_hover_color", fast_col)
	else:
		btn.remove_theme_color_override("font_color")
		btn.remove_theme_color_override("font_hover_color")

func _on_fast_mode_toggled() -> void:
	api.fast_mode = !api.fast_mode
	_update_fast_mode_btn_ui()
	settings_drawer.save_settings()

func _inject_web_search_btn() -> void:
	if ui.has("web_search_btn") or not ui.has("fast_mode_btn"):
		return
	var fast_btn: Button = ui["fast_mode_btn"]
	var parent_ctrl: Node = fast_btn.get_parent()
	if parent_ctrl == null:
		return
	var ws_btn: Button = Button.new()
	ws_btn.text = "🌐 Поиск"
	ws_btn.custom_minimum_size = Vector2(0, 36)
	ws_btn.tooltip_text = "Включить встроенный поиск в сети (DuckDuckGo / Wikipedia + чтение страниц, без API-ключей)"
	ws_btn.pressed.connect(_on_web_search_toggled)
	parent_ctrl.add_child(ws_btn)
	parent_ctrl.move_child(ws_btn, fast_btn.get_index())
	ui["web_search_btn"] = ws_btn

func _update_web_search_btn_ui() -> void:
	if not ui.has("web_search_btn") or web_search_manager == null:
		return
	var btn: Button = ui["web_search_btn"]
	var is_chat: bool = story == null or story.current_mode == "chat"
	btn.visible = is_chat
	var is_compact: bool = layout != null and (layout.is_mobile_view or layout.is_compact_bar)
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.custom_minimum_size.x = 0.0
	if web_search_manager.enabled:
		btn.text = "🌐" if is_compact else "🌐 Поиск: Вкл"
	else:
		btn.text = "🌐" if is_compact else "🌐 Поиск"
	btn.modulate = Color.WHITE
	if web_search_manager.enabled:
		var ac: Color = ThemeManager.get_palette()["accent"]
		btn.add_theme_color_override("font_color", ac)
		btn.add_theme_color_override("font_hover_color", ac)
		btn.add_theme_color_override("font_pressed_color", ac)
	else:
		btn.remove_theme_color_override("font_color")
		btn.remove_theme_color_override("font_hover_color")
		btn.remove_theme_color_override("font_pressed_color")

func _on_web_search_toggled() -> void:
	if web_search_manager == null:
		return
	web_search_manager.enabled = not web_search_manager.enabled
	if settings_drawer != null:
		settings_drawer.web_search_enabled = web_search_manager.enabled
		settings_drawer.save_settings()
	_update_web_search_btn_ui()
	show_toast("🌐 Поиск в сети включён" if web_search_manager.enabled else "🌐 Поиск в сети выключен")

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
	var s: String = str(meta).strip_edges()
	if s.begins_with("toggle_think_"):
		var idx = int(s.substr(13))
		var log_arr = story.get_active_log()
		if idx >= 0 and idx < log_arr.size():
			log_arr[idx]["thinking_expanded"] = !log_arr[idx].get("thinking_expanded", false)
			rebuild_narrative()
			_trigger_auto_save()
	elif s.begins_with("https://") or s.begins_with("http://"):
		OS.shell_open(s)
	elif s.to_lower().begins_with("www."):
		OS.shell_open("https://" + s)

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
	_set_live_status_color(true)
	await get_tree().create_timer(2.5).timeout
	if not is_generating and not is_bg_expanding and ui.has("live_status_label"):
		ui["live_status_label"].text = "🟢 Модель ожидает ваше действие"
		_set_live_status_color(false)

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
		_set_live_status_color(false)
		ui["live_thinking_toggle_btn"].visible = false
		ui["live_thinking_box"].visible = false

	refresh_choices()

func _on_stream_status_changed(status_text: String, elapsed: float, tokens: int) -> void:
	ui["live_status_label"].text = "%s (⏱️ %.1fs | 🔢 %d tok)" % [status_text, elapsed, tokens]
	_set_live_status_color(true)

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
	_mcp_agent_wrapup = false
	_mcp_agent_step = 0
	_mcp_agent_traces.clear()
	_mcp_agent_user_text = user_text
	_mcp_agent_user_timestamp = _pending_user_timestamp if _pending_user_timestamp != "" else _format_now_timestamp()
	_mcp_agent_thinking = ""
	_mcp_agent_messages.clear()
	var tool_prompts: Array[String] = []
	if web_search_manager != null and web_search_manager.enabled:
		var wp: String = web_search_manager.build_agent_system_prompt()
		if wp != "":
			tool_prompts.append(wp)
	if mcp_manager != null:
		var mp: String = mcp_manager.build_agent_system_prompt()
		if mp != "":
			tool_prompts.append(mp)
	if custom_api_manager != null:
		var ap: String = custom_api_manager.build_agent_system_prompt()
		if ap != "":
			tool_prompts.append(ap)
	var sys_prompt: String = "Ты — толковый AI-ассистент. Отвечай на языке пользователя, используй Markdown и блоки кода с указанием языка.\n\n" + "\n\n".join(tool_prompts)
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
	if not calls.is_empty() and not _mcp_agent_wrapup and _mcp_agent_step < MAX_MCP_AGENT_STEPS:
		_mcp_agent_step += 1
		var res_blocks: Array[String] = []
		var step_had_error: bool = false
		for c in calls:
			var t_name: String = str(c.get("tool", ""))
			var s_id: String = str(c.get("serverId", ""))
			var args_var: Variant = c.get("arguments", {})
			var args_d: Dictionary = args_var if args_var is Dictionary else {}
			if web_search_manager != null and web_search_manager.enabled and WebSearchManager.is_web_call(s_id, t_name):
				var clean_wt: String = "web_fetch" if t_name.strip_edges().to_lower() == "web_fetch" else "web_search"
				if clean_wt == "web_fetch":
					ui["live_status_label"].text = "🌐 Читаю страницу: %s..." % str(args_d.get("url", "")).substr(0, 48)
				else:
					ui["live_status_label"].text = "🌐 Ищу в сети: «%s»..." % str(args_d.get("query", args_d.get("q", ""))).substr(0, 48)
				_set_live_status_color(true)
				var t0_web: int = Time.get_ticks_msec()
				var web_res: Dictionary = await web_search_manager.execute_tool(get_tree(), clean_wt, args_d)
				var elapsed_web_ms: int = maxi(1, Time.get_ticks_msec() - t0_web)
				var web_out: String = str(web_res.get("output", ""))
				var web_err: bool = bool(web_res.get("is_error", false))
				if web_err:
					step_had_error = true
				_mcp_agent_traces.append({
					"server_name": "🌐 Веб-поиск",
					"tool_name": clean_wt,
					"arguments": args_d.duplicate(true),
					"elapsed_ms": elapsed_web_ms,
					"is_error": web_err,
					"output": web_out.substr(0, 6000),
					"expanded": false
				})
				res_blocks.append("Результат [Веб-поиск / %s] (%s):\n%s" % [clean_wt, "ОШИБКА" if web_err else "OK", web_out.substr(0, 6500)])
				continue
			var is_api_call: bool = s_id.begins_with("api:")
			var api_match: Dictionary = {}
			if custom_api_manager != null and is_api_call:
				api_match = custom_api_manager.find_api_and_endpoint(s_id, t_name)
			var srv: Dictionary = {} if is_api_call else mcp_manager.find_server_for_call(s_id, t_name)
			if srv.is_empty() and api_match.is_empty() and custom_api_manager != null:
				api_match = custom_api_manager.find_api_and_endpoint(s_id, t_name)
			if not api_match.is_empty():
				var api_d: Dictionary = api_match["api"]
				var ep_d: Dictionary = api_match["endpoint"]
				var api_name: String = str(api_d.get("name", "Custom API"))
				var ep_label: String = str(ep_d.get("name", t_name))
				ui["live_status_label"].text = "🌐 Выполняю API: %s → %s..." % [api_name, ep_label]
				_set_live_status_color(true)
				var t0_api: int = Time.get_ticks_msec()
				var api_res: Dictionary = await custom_api_manager.execute_endpoint(get_tree(), str(api_d.get("id", "")), str(ep_d.get("id", ep_label)), args_d)
				var elapsed_api_ms: int = maxi(1, Time.get_ticks_msec() - t0_api)
				var api_out: String = str(api_res.get("output", ""))
				var api_err: bool = bool(api_res.get("is_error", true))
				var red_req: Variant = api_res.get("redacted_request", args_d)
				if api_err:
					step_had_error = true
				_mcp_agent_traces.append({
					"server_name": "API: " + api_name,
					"tool_name": ep_label,
					"arguments": red_req if red_req is Dictionary else args_d.duplicate(true),
					"elapsed_ms": elapsed_api_ms,
					"is_error": api_err,
					"output": api_out.substr(0, 6000),
					"expanded": false
				})
				res_blocks.append("Результат Custom API [%s / %s] (%s):\n%s" % [api_name, ep_label, "ОШИБКА" if api_err else "OK", api_out.substr(0, 5000)])
				continue
			if srv.is_empty():
				res_blocks.append("Инструмент %s: активный MCP-сервер или Custom API не найден." % t_name)
				continue
			var srv_name: String = str(srv.get("name", "MCP"))
			ui["live_status_label"].text = "🧩 Выполняю MCP: %s → %s..." % [srv_name, t_name]
			_set_live_status_color(true)
			var t0_mcp: int = Time.get_ticks_msec()
			var call_res: Dictionary = await mcp_manager.call_tool(get_tree(), str(srv.get("id", "")), t_name, args_d)
			var elapsed_mcp_ms: int = maxi(1, Time.get_ticks_msec() - t0_mcp)
			var out_txt: String = str(call_res.get("output", ""))
			var is_err: bool = (not bool(call_res.get("ok", false))) or bool(call_res.get("is_error", false))
			if is_err:
				step_had_error = true
			_mcp_agent_traces.append({
				"server_name": srv_name,
				"tool_name": t_name,
				"arguments": args_d.duplicate(true),
				"elapsed_ms": elapsed_mcp_ms,
				"is_error": is_err,
				"output": out_txt.substr(0, 6000),
				"expanded": false
			})
			res_blocks.append("Результат MCP [%s / %s] (%s):\n%s" % [srv_name, t_name, "ОШИБКА" if is_err else "OK", out_txt.substr(0, 5000)])
		var err_hint: String = " Часть вызовов завершилась ошибкой — проверь точную схему параметров инструмента (типы, enum, имена полей) перед повторным вызовом." if step_had_error else ""
		_mcp_agent_messages.append({"role": "assistant", "content": narrative})
		_mcp_agent_messages.append({"role": "user", "content": "[MCP_TOOL_RESULTS]\n" + "\n\n".join(res_blocks) + "\n\nИспользуй эти реальные данные." + err_hint + " Дай пользователю итоговый ответ в Markdown (или вызови следующий инструмент, если необходимо)."})
		ui["narrative_box"].clear()
		ui["narrative_box"].append_text("[color=#38bdf8][font_size=%d]Вы: %s[/font_size][/color]\n\n" % [layout.current_font_size + 1, CommonStyle.escape_bbcode(_mcp_agent_user_text)])
		api.send_chat(_mcp_agent_messages, get_tree(), false)
		return

	# Если лимит шагов исчерпан, но модель снова прислала только mcp_call — делаем 1 финальный шаг подведения итогов
	var stripped_now: String = mcp_manager.strip_mcp_call_blocks(narrative)
	if not calls.is_empty() and stripped_now == "" and not _mcp_agent_wrapup:
		_mcp_agent_wrapup = true
		ui["live_status_label"].text = "🧩 Формирую итоговый ответ по результатам инструментов..."
		_set_live_status_color(true)
		_mcp_agent_messages.append({"role": "assistant", "content": narrative})
		_mcp_agent_messages.append({"role": "user", "content": "Лимит шагов вызова инструментов исчерпан. Больше НЕ вызывай MCP/API и НЕ пиши блоки mcp_call/api_call — дай пользователю понятный итоговый ответ в Markdown на основе уже полученных результатов (и честно сообщи, если часть вызовов завершилась ошибкой)."})
		ui["narrative_box"].clear()
		ui["narrative_box"].append_text("[color=#38bdf8][font_size=%d]Вы: %s[/font_size][/color]\n\n" % [layout.current_font_size + 1, CommonStyle.escape_bbcode(_mcp_agent_user_text)])
		api.send_chat(_mcp_agent_messages, get_tree(), false)
		return

	var final_text: String = stripped_now
	if final_text == "":
		if calls.is_empty():
			final_text = narrative.strip_edges()
		else:
			final_text = "Достигнут лимит шагов вызова инструментов. Подробности всех выполненных запросов и ответов раскрываются в карточках MCP выше."
	var entry: Dictionary = {
		"action": _mcp_agent_user_text,
		"user_timestamp": _mcp_agent_user_timestamp,
		"narrative": final_text,
		"timestamp": _format_now_timestamp(),
		"thinking": _mcp_agent_thinking,
		"thinking_expanded": false,
		"stats": stats_data,
		"model": api.model_name,
		"address": api.base_url,
		"mcp_calls": _mcp_agent_traces.duplicate(true)
	}
	story.chat_story_log.append(entry)
	_mcp_agent_active = false
	_mcp_agent_wrapup = false
	_pending_user_timestamp = ""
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
	var pal: Dictionary = ThemeManager.get_palette()
	if ui.has("theme_btn"):
		var _compact_t: bool = layout != null and (layout.is_mobile_view or layout.is_compact_bar)
		ui["theme_btn"].text = ThemeManager.get_mode_label().substr(0, 2).strip_edges() if _compact_t else ThemeManager.get_mode_label()
		ui["theme_btn"].tooltip_text = ThemeManager.get_mode_label()
	if ui.has("sb_bg_status"):
		ui["sb_bg_status"].add_theme_color_override("font_color", pal["accent"])
	if ui.has("sb_update_status"):
		ui["sb_update_status"].add_theme_color_override("font_color", pal["accent"])
	if ui.has("welcome_title_lbl"):
		ui["welcome_title_lbl"].add_theme_color_override("font_color", pal["accent"])
	for wl_key in ["welcome_diff_lbl", "welcome_acts_lbl", "welcome_loc_lbl", "welcome_permadeath_lbl"]:
		if ui.has(wl_key):
			ui[wl_key].add_theme_color_override("font_color", pal["text_muted"])
	_set_live_status_color(is_generating or is_bg_expanding)
	if ui.has("fast_mode_btn"):
		_update_fast_mode_btn_ui()
	_update_web_search_btn_ui()
	if layout != null and story != null and quest != null:
		layout.apply_mode_visibility(story.current_mode, is_generating, quest.is_game_active)
	_sync_relief_background()
	if ui.has("map_view"):
		ui["map_view"].queue_redraw()
	if settings_drawer != null:
		settings_drawer.build_ui()
	if vendors_modal != null and vendors_modal.visible:
		vendors_modal.open_modal()
	if mcp_modal != null and mcp_modal.visible:
		mcp_modal.open_modal()
	if model_switcher != null and model_switcher.is_open:
		model_switcher.refresh_list()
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
		updater.connect("up_to_date", func(ver: String):
			_pending_update_info.clear()
			_is_update_downloading = false
			if ui.has("sb_update_status"):
				ui["sb_update_status"].visible = false
			show_toast("Установлена актуальная версия v" + ver)
		)
	if updater.has_signal("check_failed"):
		updater.connect("check_failed", func(err_msg: String): show_toast("Обновление: " + err_msg))
	if updater.has_signal("download_progress"):
		updater.connect("download_progress", _on_update_download_progress)
	if updater.has_signal("update_install_started"):
		updater.connect("update_install_started", func(msg: String):
			_is_update_downloading = false
			if ui.has("sb_update_status"):
				ui["sb_update_status"].text = "✅ Установка обновления..."
				ui["sb_update_status"].visible = true
			show_toast(msg)
		)
	if updater.has_signal("update_install_failed"):
		updater.connect("update_install_failed", func(msg: String):
			_is_update_downloading = false
			_refresh_update_status_label()
			show_toast("Ошибка обновления: " + msg)
		)
	var cached_rel: Variant = updater.get("last_release_info")
	if cached_rel is Dictionary and not (cached_rel as Dictionary).is_empty():
		_on_update_available(cached_rel as Dictionary)

func _refresh_update_status_label() -> void:
	if not ui.has("sb_update_status"):
		return
	var lbl: Label = ui["sb_update_status"]
	if _pending_update_info.is_empty():
		lbl.visible = false
		return
	var ver: String = str(_pending_update_info.get("tag", _pending_update_info.get("version", "")))
	var is_compact: bool = layout != null and layout.is_mobile_view
	lbl.text = ("🆕 %s (⚙️)" % ver) if is_compact else ("🆕 Обновление %s (установка в ⚙️)" % ver)
	lbl.tooltip_text = "Доступно обновление %s — откройте ⚙️ Настройки для установки" % ver
	lbl.add_theme_color_override("font_color", ThemeManager.get_palette()["accent"])
	lbl.visible = true

func _on_update_available(info: Dictionary) -> void:
	_pending_update_info = info
	_is_update_downloading = false
	_refresh_update_status_label()
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.build_ui()
		settings_drawer.call_deferred("_position_drawer")
	var ver: String = str(info.get("tag", info.get("version", "")))
	show_toast("Доступно обновление %s (установка в ⚙️ Настройках)" % ver)

func _on_update_now_pressed() -> void:
	var updater: Node = get_node_or_null("/root/UpdateManager")
	if updater == null:
		return
	var info: Dictionary = _pending_update_info
	if info.is_empty():
		var cached_rel: Variant = updater.get("last_release_info")
		if cached_rel is Dictionary:
			info = cached_rel as Dictionary
	if info.is_empty():
		return
	_pending_update_info = info
	_is_update_downloading = true
	var ver: String = str(info.get("tag", info.get("version", "")))
	if ui.has("sb_update_status"):
		ui["sb_update_status"].text = "⬇️ %s: 0%%" % ver
		ui["sb_update_status"].visible = true
	if updater.has_method("download_and_apply_update"):
		updater.call("download_and_apply_update", info)

func _on_update_skip_pressed() -> void:
	var updater: Node = get_node_or_null("/root/UpdateManager")
	var ver: String = str(_pending_update_info.get("version", ""))
	if updater != null and updater.has_method("skip_version") and not ver.is_empty():
		updater.call("skip_version", ver)
	_pending_update_info.clear()
	_is_update_downloading = false
	if ui.has("sb_update_status"):
		ui["sb_update_status"].visible = false
	show_toast("Версия v%s пропущена до следующего релиза" % ver)

func _on_update_download_progress(received: int, total: int) -> void:
	if not ui.has("sb_update_status"):
		return
	var ver: String = str(_pending_update_info.get("tag", _pending_update_info.get("version", "")))
	if total > 0:
		var pct: int = clampi(int(round(float(received) * 100.0 / float(total))), 0, 100)
		ui["sb_update_status"].text = "⬇️ %s: %d%%" % [ver, pct]
	else:
		var kb: int = maxi(1, int(received / 1024))
		ui["sb_update_status"].text = "⬇️ %s: %d КБ" % [ver, kb]
	ui["sb_update_status"].visible = true

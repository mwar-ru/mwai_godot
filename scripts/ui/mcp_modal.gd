class_name McpModal
extends Control

signal mcp_changed

var mcp_manager: McpManager
var custom_api_manager: CustomApiManager
var web_search_manager: WebSearchManager
var _dim: ColorRect
var _card: PanelContainer
var _margin: MarginContainer
var _is_closing: bool = false
var _root_vbox: VBoxContainer

var _section: String = "mcp"
var _selected_id: String = ""
var _selected_api_id: String = ""
var _active_tab: String = "config"
var _show_token: bool = false
var _status_text: String = ""
var _status_is_error: bool = false
var _checking: bool = false
var _tool_search: String = ""
var _expanded_tool: String = ""
var _expanded_ep_id: String = ""
var _test_args_map: Dictionary = {}
var _test_results_map: Dictionary = {}
var _api_test_results: Dictionary = {}
var _running_tool: String = ""
var _running_ep_id: String = ""
var _revealed_vars: Dictionary = {}
var _new_var_key: String = ""
var _new_var_val: String = ""
var _last_was_narrow: bool = false

func setup(manager: McpManager, api_mgr: CustomApiManager = null, ws_mgr: WebSearchManager = null) -> void:
	mcp_manager = manager
	custom_api_manager = api_mgr if api_mgr != null else CustomApiManager.new()
	web_search_manager = ws_mgr
	visible = false
	z_index = 125
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ensure_ui() -> void:
	if _card != null and is_instance_valid(_card):
		return
	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.0, 0.0, 0.0, 0.62)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(func(ev: InputEvent):
		if CommonStyle.is_press_event(ev):
			close_modal()
	)
	add_child(_dim)

	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.clip_contents = true
	add_child(_card)

	_margin = MarginContainer.new()
	_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.add_theme_constant_override("margin_left", 12)
	_margin.add_theme_constant_override("margin_right", 12)
	_margin.add_theme_constant_override("margin_top", 12)
	_margin.add_theme_constant_override("margin_bottom", 12)
	_card.add_child(_margin)

	_root_vbox = VBoxContainer.new()
	_root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_vbox.clip_contents = true
	_root_vbox.add_theme_constant_override("separation", 8)
	_margin.add_child(_root_vbox)

func open_modal() -> void:
	_ensure_ui()
	_is_closing = false
	if _selected_id == "":
		if mcp_manager != null and mcp_manager.servers.size() > 0:
			_selected_id = str(mcp_manager.servers[0].get("id", ""))
		elif web_search_manager != null:
			_selected_id = WebSearchManager.SERVER_ID
	if custom_api_manager != null and _selected_api_id == "" and custom_api_manager.apis.size() > 0:
		_selected_api_id = str(custom_api_manager.apis[0].get("id", ""))
	visible = true
	resize_modal()
	_rebuild_ui()
	CommonStyle.animate_modal_open(_dim, _card)

func close_modal() -> void:
	if _is_closing:
		return
	_is_closing = true
	CommonStyle.animate_modal_close(_dim, _card, func():
		_is_closing = false
		visible = false
	)

func _input(event: InputEvent) -> void:
	if not visible or _is_closing:
		return
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		close_modal()
		get_viewport().set_input_as_handled()
		return
	# Закрытие по клику/тапу вне окна обрабатывается через _dim.gui_input (не конфликтует с PopupMenu)

func resize_modal() -> void:
	if _card == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		return
	var kb_h: float = CommonStyle.get_virtual_keyboard_height_ui(self)
	var top_safe: float = float(CommonStyle.get_top_safe_inset_ui(self))
	var ui_mult: float = maxf(1.0, float(ThemeManager.last_font_size) / 14.0)
	var is_narrow: bool = vp.x < (720.0 * ui_mult)
	var usable_h: float = maxf(160.0, vp.y - kb_h - top_safe)
	var w: float = ModalsStyle.compute_modal_width(vp.x)
	var h: float = ModalsStyle.compute_modal_max_height(usable_h, kb_h)
	if _margin != null:
		var m: int = 8 if is_narrow else 16
		_margin.add_theme_constant_override("margin_left", m)
		_margin.add_theme_constant_override("margin_right", m)
		_margin.add_theme_constant_override("margin_top", 10 if is_narrow else 14)
		_margin.add_theme_constant_override("margin_bottom", 10 if is_narrow else 14)
	_card.custom_minimum_size = Vector2.ZERO
	_card.anchor_left = 0.0
	_card.anchor_top = 0.0
	_card.anchor_right = 0.0
	_card.anchor_bottom = 0.0
	var pos_y: float = top_safe if (kb_h > 0.0 or h >= usable_h - 2.0) else (top_safe + maxf(0.0, floorf((usable_h - h) * 0.5)))
	_card.position = Vector2(maxf(4.0, floorf((vp.x - w) * 0.5)), pos_y)
	_card.size = Vector2(w, h)
	_card.pivot_offset = Vector2(w * 0.5, h * 0.5)
	if visible and is_narrow != _last_was_narrow:
		_last_was_narrow = is_narrow
		_rebuild_ui()

func _style_label(lbl: Label, col: Color, font_sz: int = 0) -> void:
	lbl.add_theme_color_override("font_color", col)
	if font_sz > 0:
		var scaled_sz: int = maxi(13, int(roundf(float(ThemeManager.last_font_size) * clampf(float(font_sz) / 14.0, 0.86, 1.30))))
		lbl.add_theme_font_size_override("font_size", scaled_sz)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _build_default_args_json(tool: Dictionary) -> String:
	var schema_var: Variant = tool.get("inputSchema", {})
	if not (schema_var is Dictionary):
		return "{}"
	var schema: Dictionary = schema_var
	var props_var: Variant = schema.get("properties", {})
	if not (props_var is Dictionary):
		return "{}"
	var props: Dictionary = props_var
	var req_var: Variant = schema.get("required", [])
	var req_arr: Array = req_var if req_var is Array else []
	var sample: Dictionary = {}
	for k_var in req_arr:
		var k: String = str(k_var)
		var p_var: Variant = props.get(k, {})
		var p: Dictionary = p_var if p_var is Dictionary else {}
		var p_type: String = str(p.get("type", "string"))
		if p.has("default"):
			sample[k] = p["default"]
		elif p_type == "number" or p_type == "integer":
			sample[k] = 0
		elif p_type == "boolean":
			sample[k] = false
		elif p_type == "array":
			sample[k] = []
		elif p_type == "object":
			sample[k] = {}
		else:
			sample[k] = ""
	return JSON.stringify(sample, "  ")

func _get_selected_server() -> Dictionary:
	if mcp_manager == null or mcp_manager.servers.is_empty():
		return {}
	for s in mcp_manager.servers:
		if str(s.get("id", "")) == _selected_id:
			return s
	_selected_id = str(mcp_manager.servers[0].get("id", ""))
	return mcp_manager.servers[0]

func _get_selected_api() -> Dictionary:
	if custom_api_manager == null or custom_api_manager.apis.is_empty():
		return {}
	for a in custom_api_manager.apis:
		if str(a.get("id", "")) == _selected_api_id:
			return a
	_selected_api_id = str(custom_api_manager.apis[0].get("id", ""))
	return custom_api_manager.apis[0]

func _rebuild_ui() -> void:
	if _root_vbox == null or mcp_manager == null:
		return
	for ch in _root_vbox.get_children():
		ch.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var ok_col: Color = Color("#2ecc71") if dark else Color("#15803d")
	var err_col: Color = Color("#f87171") if dark else Color("#dc2626")

	var card_sb: StyleBoxFlat = StyleBoxFlat.new()
	card_sb.bg_color = pal["bg_panel"]
	card_sb.border_color = pal["border"]
	card_sb.set_border_width_all(1)
	card_sb.set_corner_radius_all(12)
	_card.add_theme_stylebox_override("panel", card_sb)

	var vp: Vector2 = get_viewport_rect().size
	var is_narrow: bool = vp.x < 720.0
	_last_was_narrow = is_narrow

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", 6)
	var title: Label = Label.new()
	title.text = "🧩 MCP & Custom API" if is_narrow else "🧩 MCP-сервисы, Custom REST API и Переменные"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", CommonStyle.heading_font_size())
	title.add_theme_color_override("font_color", pal["text"])
	hdr.add_child(title)

	var act_mcp_n: int = mcp_manager.get_active_count() + (custom_api_manager.get_active_count() if custom_api_manager != null else 0)
	var tot_mcp_n: int = mcp_manager.servers.size() + (custom_api_manager.apis.size() if custom_api_manager != null else 0)
	var mcp_live_badge: Label = Label.new()
	if not mcp_manager.global_enabled:
		mcp_live_badge.text = "⚪ MCP выкл"
		mcp_live_badge.add_theme_color_override("font_color", pal["text_muted"])
	elif act_mcp_n > 0:
		mcp_live_badge.text = "🟢 Работает (%d)" % act_mcp_n
		mcp_live_badge.add_theme_color_override("font_color", ok_col)
	elif tot_mcp_n > 0:
		mcp_live_badge.text = "🟡 0/%d" % tot_mcp_n
		mcp_live_badge.add_theme_color_override("font_color", Color("#f59e0b"))
	else:
		mcp_live_badge.text = "⚪ Нет серверов"
		mcp_live_badge.add_theme_color_override("font_color", pal["text_muted"])
	mcp_live_badge.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-1, 12))
	hdr.add_child(mcp_live_badge)

	var close_btn: Button = Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(36, 34)
	close_btn.pressed.connect(close_modal)
	hdr.add_child(close_btn)
	_root_vbox.add_child(hdr)

	# Top 3-section switcher (wraps cleanly on narrow mobile screens)
	var sec_flow: HFlowContainer = HFlowContainer.new()
	sec_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sec_flow.add_theme_constant_override("h_separation", 6)
	sec_flow.add_theme_constant_override("v_separation", 6)

	var mcp_cnt: int = mcp_manager.servers.size() + (1 if web_search_manager != null else 0)
	var api_cnt: int = custom_api_manager.apis.size() if custom_api_manager != null else 0
	var var_cnt: int = custom_api_manager.device_vars.size() if custom_api_manager != null else 0

	var sec_defs: Array[Dictionary] = [
		{"id": "mcp", "label": "🔌 MCP (%d)" % mcp_cnt},
		{"id": "api", "label": "🌐 Custom API (%d)" % api_cnt},
		{"id": "vars", "label": "🔐 Переменные (%d)" % var_cnt}
	]
	for sd in sec_defs:
		var sid_val: String = str(sd["id"])
		var sb: Button = Button.new()
		sb.text = str(sd["label"])
		sb.custom_minimum_size = Vector2(0, 34)
		if _section == sid_val:
			sb.add_theme_color_override("font_color", pal["accent"])
		sb.pressed.connect(func():
			_section = sid_val
			_status_text = ""
			_rebuild_ui()
		)
		sec_flow.add_child(sb)
	_root_vbox.add_child(sec_flow)

	if _status_text != "":
		var st_lbl: Label = Label.new()
		st_lbl.text = _status_text
		_style_label(st_lbl, err_col if _status_is_error else ok_col, 13)
		_root_vbox.add_child(st_lbl)

	if _section == "mcp":
		_build_mcp_section(pal, is_narrow, ok_col, err_col)
	elif _section == "api":
		_build_custom_api_section(pal, is_narrow, ok_col, err_col)
	else:
		_build_vars_section(pal, is_narrow, ok_col, err_col)

func _build_mcp_section(pal: Dictionary, is_narrow: bool, _ok_col: Color, err_col: Color) -> void:
	# Единая область прокрутки для списка MCP и настроек выбранного сервиса
	var main_scroll: ScrollContainer = ScrollContainer.new()
	main_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	CommonStyle.enable_touch_scroll(main_scroll)
	_root_vbox.add_child(main_scroll)

	var body_box: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
	body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	body_box.add_theme_constant_override("separation", 10 if is_narrow else 14)
	main_scroll.add_child(body_box)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(0 if is_narrow else 230, 0)
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_narrow else Control.SIZE_SHRINK_BEGIN
	left_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left_col.add_theme_constant_override("separation", 6)
	body_box.add_child(left_col)

	var add_row: HBoxContainer = HBoxContainer.new()
	add_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_row.add_theme_constant_override("separation", 6)
	var add_btn: Button = Button.new()
	add_btn.text = "+ MCP" if is_narrow else "+ Добавить MCP"
	add_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_btn.clip_text = true
	add_btn.custom_minimum_size = Vector2(0, 34)
	add_btn.pressed.connect(func():
		var created: Dictionary = mcp_manager.add_server()
		_selected_id = str(created.get("id", ""))
		_active_tab = "config"
		_status_text = ""
		mcp_changed.emit()
		_rebuild_ui()
	)
	add_row.add_child(add_btn)

	var tasky_btn: Button = Button.new()
	tasky_btn.text = "+ Tasky"
	tasky_btn.custom_minimum_size = Vector2(72, 34)
	tasky_btn.tooltip_text = "Добавить шаблон https://api.tasky.online/mcp"
	tasky_btn.pressed.connect(func():
		var created: Dictionary = mcp_manager.add_server("Tasky MCP", "https://api.tasky.online/mcp", "")
		_selected_id = str(created.get("id", ""))
		_active_tab = "config"
		_status_text = ""
		mcp_changed.emit()
		_rebuild_ui()
	)
	add_row.add_child(tasky_btn)
	left_col.add_child(add_row)

	var srv_list: VBoxContainer = VBoxContainer.new()
	srv_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srv_list.add_theme_constant_override("separation", 5)
	left_col.add_child(srv_list)

	if web_search_manager != null:
		var ws_sel: bool = (_selected_id == WebSearchManager.SERVER_ID)
		var ws_panel: PanelContainer = PanelContainer.new()
		ws_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var wsb: StyleBoxFlat = StyleBoxFlat.new()
		wsb.bg_color = pal["bg_subtle"] if ws_sel else pal["bg_canvas"]
		wsb.border_color = pal["accent"] if ws_sel else pal["border"]
		wsb.set_border_width_all(1)
		wsb.set_corner_radius_all(8)
		wsb.content_margin_left = 8
		wsb.content_margin_right = 6
		wsb.content_margin_top = 5
		wsb.content_margin_bottom = 5
		ws_panel.add_theme_stylebox_override("panel", wsb)

		var ws_h: HBoxContainer = HBoxContainer.new()
		ws_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ws_h.add_theme_constant_override("separation", 4)
		var ws_btn: Button = Button.new()
		ws_btn.flat = true
		ws_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ws_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ws_btn.clip_text = true
		ws_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ws_btn.text = "🌐 Поиск в сети (2)"
		ws_btn.add_theme_color_override("font_color", pal["accent"] if ws_sel else pal["text"])
		ws_btn.pressed.connect(func():
			_selected_id = WebSearchManager.SERVER_ID
			_status_text = ""
			_rebuild_ui()
		)
		ws_h.add_child(ws_btn)

		var ws_en: CheckBox = CheckBox.new()
		ws_en.set_pressed_no_signal(web_search_manager.enabled)
		ws_en.tooltip_text = "Включить/выключить встроенный Поиск в сети"
		ws_en.toggled.connect(func(pressed_val: bool):
			web_search_manager.enabled = pressed_val
			mcp_changed.emit()
		)
		ws_h.add_child(ws_en)
		ws_panel.add_child(ws_h)
		srv_list.add_child(ws_panel)

	if mcp_manager.servers.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Внешних MCP пока нет.\nНажмите «+ MCP» или «+ Tasky»."
		_style_label(empty_lbl, pal["text_muted"], 12)
		srv_list.add_child(empty_lbl)
	else:
		for s in mcp_manager.servers:
			var sid: String = str(s.get("id", ""))
			var is_sel: bool = (sid == _selected_id)
			var row_panel: PanelContainer = PanelContainer.new()
			row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var rsb: StyleBoxFlat = StyleBoxFlat.new()
			rsb.bg_color = pal["bg_subtle"] if is_sel else pal["bg_canvas"]
			rsb.border_color = pal["accent"] if is_sel else pal["border"]
			rsb.set_border_width_all(1)
			rsb.set_corner_radius_all(8)
			rsb.content_margin_left = 8
			rsb.content_margin_right = 6
			rsb.content_margin_top = 5
			rsb.content_margin_bottom = 5
			row_panel.add_theme_stylebox_override("panel", rsb)

			var row_h: HBoxContainer = HBoxContainer.new()
			row_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row_h.add_theme_constant_override("separation", 4)
			var tools_arr: Array = s.get("tools", []) if s.get("tools") is Array else []
			var sel_btn: Button = Button.new()
			sel_btn.flat = true
			sel_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sel_btn.clip_text = true
			sel_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			sel_btn.text = "%s (%d)" % [str(s.get("name", "MCP")), tools_arr.size()]
			sel_btn.add_theme_color_override("font_color", pal["accent"] if is_sel else pal["text"])
			sel_btn.pressed.connect(func():
				_selected_id = sid
				_status_text = ""
				_rebuild_ui()
			)
			row_h.add_child(sel_btn)

			var en_cb: CheckBox = CheckBox.new()
			en_cb.set_pressed_no_signal(bool(s.get("enabled", true)))
			en_cb.tooltip_text = "Включить/выключить MCP в чате"
			en_cb.toggled.connect(func(pressed_val: bool):
				s["enabled"] = pressed_val
				mcp_manager.save_servers()
				mcp_changed.emit()
			)
			row_h.add_child(en_cb)
			row_panel.add_child(row_h)
			srv_list.add_child(row_panel)

	if is_narrow:
		var sep_h: HSeparator = HSeparator.new()
		sep_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body_box.add_child(sep_h)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_col.add_theme_constant_override("separation", 8)
	body_box.add_child(right_col)

	if _selected_id == WebSearchManager.SERVER_ID and web_search_manager != null:
		_build_builtin_web_search_tab(right_col, pal, is_narrow)
		return

	var cur: Dictionary = _get_selected_server()
	if cur.is_empty():
		var hint: Label = Label.new()
		hint.text = "Добавьте MCP-сервис, укажите адрес (например https://api.tasky.online/mcp) и токен доступа, чтобы проверить подключение и открыть инспектор действий."
		_style_label(hint, pal["text_muted"], 13)
		right_col.add_child(hint)
		return

	var cur_tools: Array = cur.get("tools", []) if cur.get("tools") is Array else []
	var tab_flow: HFlowContainer = HFlowContainer.new()
	tab_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_flow.add_theme_constant_override("h_separation", 6)
	tab_flow.add_theme_constant_override("v_separation", 6)

	var cfg_tab_btn: Button = Button.new()
	cfg_tab_btn.text = "⚙️ Настройка" if is_narrow else "⚙️ Подключение и инструкции"
	cfg_tab_btn.custom_minimum_size = Vector2(0, 34)
	if _active_tab == "config":
		cfg_tab_btn.add_theme_color_override("font_color", pal["accent"])
	cfg_tab_btn.pressed.connect(func():
		_active_tab = "config"
		_rebuild_ui()
	)
	tab_flow.add_child(cfg_tab_btn)

	var insp_tab_btn: Button = Button.new()
	insp_tab_btn.text = "🔍 Инспектор (%d)" % cur_tools.size()
	insp_tab_btn.custom_minimum_size = Vector2(0, 34)
	if _active_tab == "inspector":
		insp_tab_btn.add_theme_color_override("font_color", pal["accent"])
	insp_tab_btn.pressed.connect(func():
		_active_tab = "inspector"
		_rebuild_ui()
	)
	tab_flow.add_child(insp_tab_btn)

	var del_btn: Button = Button.new()
	del_btn.text = "🗑️"
	del_btn.tooltip_text = "Удалить выбранный MCP-сервис"
	del_btn.custom_minimum_size = Vector2(36, 34)
	del_btn.add_theme_color_override("font_color", err_col)
	del_btn.pressed.connect(func():
		mcp_manager.remove_server(str(cur.get("id", "")))
		_selected_id = ""
		_status_text = ""
		mcp_changed.emit()
		_rebuild_ui()
	)
	tab_flow.add_child(del_btn)
	right_col.add_child(tab_flow)

	var content_vbox: VBoxContainer = VBoxContainer.new()
	content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vbox.add_theme_constant_override("separation", 8)
	right_col.add_child(content_vbox)

	if _active_tab == "config":
		_build_config_tab(content_vbox, cur, pal, is_narrow)
	else:
		_build_inspector_tab(content_vbox, cur, pal, is_narrow)

func _build_config_tab(parent: VBoxContainer, srv: Dictionary, pal: Dictionary, is_narrow: bool) -> void:
	var name_lbl: Label = Label.new()
	name_lbl.text = "Название сервиса:"
	_style_label(name_lbl, pal["text_muted"], 13)
	parent.add_child(name_lbl)

	var name_edit: LineEdit = LineEdit.new()
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text = str(srv.get("name", ""))
	name_edit.placeholder_text = "Например: Tasky"
	name_edit.text_changed.connect(func(v: String):
		srv["name"] = v
		mcp_manager.save_servers()
		mcp_changed.emit()
	)
	parent.add_child(name_edit)

	var url_lbl: Label = Label.new()
	url_lbl.text = "Адрес MCP-сервера (Streamable HTTP):"
	_style_label(url_lbl, pal["text_muted"], 13)
	parent.add_child(url_lbl)

	var url_edit: LineEdit = LineEdit.new()
	url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	url_edit.text = str(srv.get("url", ""))
	url_edit.placeholder_text = "https://api.tasky.online/mcp"
	url_edit.text_changed.connect(func(v: String):
		srv["url"] = v.strip_edges()
		mcp_manager.save_servers()
		mcp_changed.emit()
	)
	parent.add_child(url_edit)

	var tok_lbl: Label = Label.new()
	tok_lbl.text = "Токен пользователя (Bearer Token):"
	_style_label(tok_lbl, pal["text_muted"], 13)
	parent.add_child(tok_lbl)

	var tok_row: HBoxContainer = HBoxContainer.new()
	tok_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tok_row.add_theme_constant_override("separation", 6)
	var tok_edit: LineEdit = LineEdit.new()
	tok_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tok_edit.secret = not _show_token
	tok_edit.text = str(srv.get("auth_token", ""))
	tok_edit.placeholder_text = "Вставьте токен (если требуется)"
	tok_edit.text_changed.connect(func(v: String):
		srv["auth_token"] = v
		mcp_manager.save_servers()
	)
	tok_row.add_child(tok_edit)

	var eye_btn: Button = Button.new()
	eye_btn.text = "🙈" if _show_token else "👁️"
	eye_btn.custom_minimum_size = Vector2(38, 34)
	eye_btn.pressed.connect(func():
		_show_token = not _show_token
		tok_edit.secret = not _show_token
		eye_btn.text = "🙈" if _show_token else "👁️"
	)
	tok_row.add_child(eye_btn)
	parent.add_child(tok_row)

	# .md instruction source (local path or direct HTTP/GitHub URL)
	var md_lbl: Label = Label.new()
	md_lbl.text = "Файл .md с инструкцией (локальный путь или ссылка GitHub / URL):"
	_style_label(md_lbl, pal["text_muted"], 13)
	parent.add_child(md_lbl)

	var md_box: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
	md_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	md_box.add_theme_constant_override("separation", 6)

	var srv_id_ref: String = str(srv.get("id", ""))
	var md_edit: LineEdit = LineEdit.new()
	md_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	md_edit.text = str(srv.get("instructions_source", ""))
	md_edit.placeholder_text = "api_docs/tasky.md или https://github.com/.../README.md"
	md_box.add_child(md_edit)

	var md_load_btn: Button = Button.new()
	md_load_btn.text = "⏳" if _checking else "📄 Загрузить .md"
	md_load_btn.disabled = _checking
	md_load_btn.custom_minimum_size = Vector2(0, 34)
	md_load_btn.pressed.connect(func(): _run_load_mcp_md(srv_id_ref))
	md_box.add_child(md_load_btn)
	parent.add_child(md_box)

	var md_cache: String = str(srv.get("instructions_source_cache", "")).strip_edges()
	if md_cache != "":
		var md_ok_lbl: Label = Label.new()
		md_ok_lbl.text = "✓ Загружен .md (%d симв.) — автоматически передаётся ИИ вместе с инструментами." % md_cache.length()
		_style_label(md_ok_lbl, pal["accent"], 12)
		parent.add_child(md_ok_lbl)

	var instr_lbl: Label = Label.new()
	instr_lbl.text = "Инструкции и заметки самообучения для ИИ (текстом):"
	_style_label(instr_lbl, pal["text_muted"], 13)
	parent.add_child(instr_lbl)

	var instr_edit: TextEdit = TextEdit.new()
	instr_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	instr_edit.custom_minimum_size = Vector2(0, 176 if is_narrow else 208)
	instr_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	instr_edit.scroll_smooth = true
	instr_edit.text = str(srv.get("instructions", ""))
	instr_edit.placeholder_text = "Например: перед созданием задачи проверяй список проектов; даты в формате YYYY-MM-DD..."
	instr_edit.text_changed.connect(func():
		var live_s: Dictionary = mcp_manager.get_server_by_id(srv_id_ref)
		if not live_s.is_empty():
			live_s["instructions"] = instr_edit.text
			mcp_manager.save_servers()
	)
	parent.add_child(instr_edit)

	var has_ext_md: bool = (str(srv.get("instructions_source", "")).strip_edges() != "" or md_cache != "")
	var learn_cb: CheckBox = CheckBox.new()
	learn_cb.text = "🧠 Самообучение (ИИ добавляет/обновляет/удаляет правила и разбирает ошибки)"
	learn_cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	learn_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	learn_cb.set_pressed_no_signal(bool(srv.get("self_learning", false)) and not has_ext_md)
	learn_cb.disabled = has_ext_md
	learn_cb.toggled.connect(func(on: bool):
		var live_s: Dictionary = mcp_manager.get_server_by_id(srv_id_ref)
		if not live_s.is_empty():
			live_s["self_learning"] = on
			mcp_manager.save_servers()
	)
	parent.add_child(learn_cb)

	var learn_hint: Label = Label.new()
	learn_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	learn_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	learn_hint.text = "Отключено, пока указан внешний .md файл/ссылка. Очистите поле .md выше, чтобы включить самообучение." if has_ext_md else "ИИ добавляет, обновляет и удаляет правила с датой/временем, а повторяемые ошибки вызова записывает в блок «Предотвращение ошибок»."
	_style_label(learn_hint, pal["text_muted"], 11)
	parent.add_child(learn_hint)

	md_edit.text_changed.connect(func(v: String):
		var live_s: Dictionary = mcp_manager.get_server_by_id(srv_id_ref)
		if live_s.is_empty():
			return
		var clean_v: String = v.strip_edges()
		live_s["instructions_source"] = clean_v
		if clean_v == "":
			live_s["instructions_source_cache"] = ""
		var ext_now: bool = (clean_v != "" or str(live_s.get("instructions_source_cache", "")).strip_edges() != "")
		learn_cb.disabled = ext_now
		if ext_now:
			learn_cb.set_pressed_no_signal(false)
		else:
			learn_cb.set_pressed_no_signal(bool(live_s.get("self_learning", false)))
		learn_hint.text = "Отключено, пока указан внешний .md файл/ссылка. Очистите поле .md выше, чтобы включить самообучение." if ext_now else "ИИ добавляет, обновляет и удаляет правила с датой/временем, а повторяемые ошибки вызова записывает в блок «Предотвращение ошибок»."
		mcp_manager.save_servers()
	)

	var check_btn: Button = Button.new()
	check_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	check_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	check_btn.text = "⏳ Проверка..." if _checking else ("🔌 Проверить и открыть инспектор" if is_narrow else "🔌 Проверить подключение и открыть инспектор")
	check_btn.disabled = _checking
	check_btn.custom_minimum_size = Vector2(0, 40)
	check_btn.add_theme_color_override("font_color", pal["accent"])
	check_btn.pressed.connect(func(): _run_inspect(str(srv.get("id", ""))))
	parent.add_child(check_btn)

func _build_inspector_tab(parent: VBoxContainer, srv: Dictionary, pal: Dictionary, is_narrow: bool) -> void:
	var info_box: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_theme_constant_override("separation", 6)
	var srv_info: Dictionary = srv.get("server_info", {}) if srv.get("server_info") is Dictionary else {}
	var info_lbl: Label = Label.new()
	var s_name: String = str(srv_info.get("name", srv.get("name", "MCP")))
	var s_ver: String = str(srv_info.get("version", ""))
	info_lbl.text = "%s%s · %s" % [s_name, (" v" + s_ver) if s_ver != "" else "", str(srv.get("url", ""))]
	_style_label(info_lbl, pal["text"], 13)
	info_box.add_child(info_lbl)

	var ref_btn: Button = Button.new()
	ref_btn.text = "⏳" if _checking else "🔄 Обновить"
	ref_btn.disabled = _checking
	ref_btn.custom_minimum_size = Vector2(0, 34)
	ref_btn.pressed.connect(func(): _run_inspect(str(srv.get("id", ""))))
	info_box.add_child(ref_btn)
	parent.add_child(info_box)

	var tools_arr: Array = srv.get("tools", []) if srv.get("tools") is Array else []
	if tools_arr.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Инструменты ещё не загружены. Нажмите «🔄 Обновить» или проверьте подключение."
		_style_label(empty_lbl, pal["text_muted"], 13)
		parent.add_child(empty_lbl)
		return

	var search_edit: LineEdit = LineEdit.new()
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_edit.placeholder_text = "Поиск по %d действиям..." % tools_arr.size()
	search_edit.text = _tool_search
	search_edit.text_changed.connect(func(v: String):
		_tool_search = v
		_rebuild_ui()
	)
	parent.add_child(search_edit)

	var q: String = _tool_search.strip_edges().to_lower()
	for t_var in tools_arr:
		if not (t_var is Dictionary):
			continue
		var tool: Dictionary = t_var
		var t_name: String = str(tool.get("name", ""))
		var t_desc: String = str(tool.get("description", ""))
		if q != "" and not t_name.to_lower().contains(q) and not t_desc.to_lower().contains(q):
			continue

		var is_open: bool = (_expanded_tool == t_name)
		var t_panel: PanelContainer = PanelContainer.new()
		t_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_panel.clip_contents = true
		var tsb: StyleBoxFlat = StyleBoxFlat.new()
		tsb.bg_color = pal["bg_canvas"]
		tsb.border_color = pal["border"]
		tsb.set_border_width_all(1)
		tsb.set_corner_radius_all(8)
		tsb.content_margin_left = 8
		tsb.content_margin_right = 8
		tsb.content_margin_top = 8
		tsb.content_margin_bottom = 8
		t_panel.add_theme_stylebox_override("panel", tsb)

		var t_vbox: VBoxContainer = VBoxContainer.new()
		t_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_vbox.add_theme_constant_override("separation", 6)
		t_panel.add_child(t_vbox)

		var schema_var: Variant = tool.get("inputSchema", {})
		var schema: Dictionary = schema_var if schema_var is Dictionary else {}
		var props_var: Variant = schema.get("properties", {})
		var props: Dictionary = props_var if props_var is Dictionary else {}
		var req_var: Variant = schema.get("required", [])
		var req_arr: Array = req_var if req_var is Array else []

		var hdr_btn: Button = Button.new()
		hdr_btn.flat = true
		hdr_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		hdr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr_btn.clip_text = true
		hdr_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hdr_btn.text = "%s %s (%d парам.)" % ["▼" if is_open else "▶", t_name, props.size()]
		hdr_btn.add_theme_color_override("font_color", pal["accent"] if is_open else pal["text"])
		hdr_btn.pressed.connect(func():
			_expanded_tool = "" if _expanded_tool == t_name else t_name
			if not _test_args_map.has(t_name):
				_test_args_map[t_name] = _build_default_args_json(tool)
			_rebuild_ui()
		)
		t_vbox.add_child(hdr_btn)

		if t_desc != "":
			var desc_lbl: Label = Label.new()
			desc_lbl.text = t_desc
			_style_label(desc_lbl, pal["text_muted"], 12)
			t_vbox.add_child(desc_lbl)

		if is_open:
			if not props.is_empty():
				var p_lines: Array[String] = ["Параметры:"]
				for pk_var in props.keys():
					var pk: String = str(pk_var)
					var pv: Dictionary = props[pk_var] if props[pk_var] is Dictionary else {}
					var pt: String = str(pv.get("type", "any"))
					var pd: String = str(pv.get("description", ""))
					var rq: String = " [обяз.]" if req_arr.has(pk) else ""
					p_lines.append("• %s (%s)%s%s" % [pk, pt, rq, (" — " + pd) if pd != "" else ""])
				var p_lbl: Label = Label.new()
				p_lbl.text = "\n".join(p_lines)
				_style_label(p_lbl, pal["text"], 12)
				t_vbox.add_child(p_lbl)

			var run_row: HBoxContainer = HBoxContainer.new()
			run_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var arg_lbl: Label = Label.new()
			arg_lbl.text = "JSON-аргументы для теста:"
			_style_label(arg_lbl, pal["text_muted"], 12)
			run_row.add_child(arg_lbl)

			var run_btn: Button = Button.new()
			run_btn.text = "⏳..." if _running_tool == t_name else "▶ Выполнить"
			run_btn.disabled = (_running_tool != "")
			run_btn.custom_minimum_size = Vector2(0, 32)
			run_btn.add_theme_color_override("font_color", pal["accent"])
			run_btn.pressed.connect(func(): _run_manual_tool(str(srv.get("id", "")), t_name))
			run_row.add_child(run_btn)
			t_vbox.add_child(run_row)

			var args_edit: TextEdit = TextEdit.new()
			args_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			args_edit.custom_minimum_size = Vector2(0, 74)
			args_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			args_edit.text = str(_test_args_map.get(t_name, "{}"))
			args_edit.text_changed.connect(func():
				_test_args_map[t_name] = args_edit.text
			)
			t_vbox.add_child(args_edit)

			if _test_results_map.has(t_name):
				var res_d: Dictionary = _test_results_map[t_name]
				var out_str: String = str(res_d.get("output", ""))
				var out_lang: String = "json" if (out_str.strip_edges().begins_with("{") or out_str.strip_edges().begins_with("[")) else "text"
				var out_box: RichTextLabel = RichTextLabel.new()
				out_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				out_box.fit_content = true
				out_box.scroll_active = false
				out_box.selection_enabled = not (OS.has_feature("android") or OS.has_feature("ios"))
				out_box.mouse_filter = Control.MOUSE_FILTER_PASS
				out_box.bbcode_enabled = true
				out_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				if bool(res_d.get("is_error", false)):
					var err_hex: String = "#f87171" if ThemeManager.is_dark() else "#dc2626"
					out_box.text = "[color=%s][code]%s[/code][/color]" % [err_hex, CommonStyle.escape_bbcode(out_str)]
				else:
					out_box.text = "[code]%s[/code]" % CommonStyle.highlight_code_bbcode(out_str, out_lang)
				t_vbox.add_child(out_box)

		parent.add_child(t_panel)

func _build_headers_editor(parent: VBoxContainer, headers_arr: Array, pal: Dictionary, err_col: Color, on_changed: Callable, title_text: String) -> void:
	var h_hdr: HBoxContainer = HBoxContainer.new()
	h_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lbl: Label = Label.new()
	lbl.text = title_text
	_style_label(lbl, pal["text_muted"], 12)
	h_hdr.add_child(lbl)

	var add_h_btn: Button = Button.new()
	add_h_btn.text = "+ Заголовок"
	add_h_btn.custom_minimum_size = Vector2(0, 28)
	add_h_btn.pressed.connect(func():
		headers_arr.append({"key": "", "value": ""})
		on_changed.call()
		_rebuild_ui()
	)
	h_hdr.add_child(add_h_btn)
	parent.add_child(h_hdr)

	for idx in range(headers_arr.size()):
		if not (headers_arr[idx] is Dictionary):
			continue
		var hd: Dictionary = headers_arr[idx]
		var row: HBoxContainer = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 4)

		var k_edit: LineEdit = LineEdit.new()
		k_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k_edit.size_flags_stretch_ratio = 0.42
		k_edit.placeholder_text = "Authorization"
		k_edit.text = str(hd.get("key", ""))
		k_edit.text_changed.connect(func(v: String):
			hd["key"] = v
			on_changed.call()
		)
		row.add_child(k_edit)

		var v_edit: LineEdit = LineEdit.new()
		v_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v_edit.size_flags_stretch_ratio = 0.58
		v_edit.placeholder_text = "Bearer {{API_KEY}}"
		v_edit.text = str(hd.get("value", ""))
		v_edit.text_changed.connect(func(v: String):
			hd["value"] = v
			on_changed.call()
		)
		row.add_child(v_edit)

		var rm_btn: Button = Button.new()
		rm_btn.text = "✕"
		rm_btn.custom_minimum_size = Vector2(30, 30)
		rm_btn.add_theme_color_override("font_color", err_col)
		var rm_idx: int = idx
		rm_btn.pressed.connect(func():
			if rm_idx >= 0 and rm_idx < headers_arr.size():
				headers_arr.remove_at(rm_idx)
				on_changed.call()
				_rebuild_ui()
		)
		row.add_child(rm_btn)
		parent.add_child(row)

func _build_custom_api_section(pal: Dictionary, is_narrow: bool, _ok_col: Color, err_col: Color) -> void:
	var body_box: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
	body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_box.clip_contents = true
	body_box.add_theme_constant_override("separation", 8 if is_narrow else 12)
	_root_vbox.add_child(body_box)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(0 if is_narrow else 230, 108 if is_narrow else 0)
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_narrow else Control.SIZE_SHRINK_BEGIN
	left_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if is_narrow else Control.SIZE_EXPAND_FILL
	left_col.clip_contents = true
	left_col.add_theme_constant_override("separation", 6)
	body_box.add_child(left_col)

	var add_api_btn: Button = Button.new()
	add_api_btn.text = "+ Custom API"
	add_api_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_api_btn.custom_minimum_size = Vector2(0, 34)
	add_api_btn.pressed.connect(func():
		var created: Dictionary = custom_api_manager.add_api()
		_selected_api_id = str(created.get("id", ""))
		_status_text = "✅ Создан Custom API и сохранён .md в " + custom_api_manager.get_effective_md_path(created)
		_status_is_error = false
		mcp_changed.emit()
		_rebuild_ui()
	)
	left_col.add_child(add_api_btn)

	var api_scroll: ScrollContainer = ScrollContainer.new()
	api_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	api_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	api_scroll.custom_minimum_size = Vector2(0, 68 if is_narrow else 0)
	api_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	CommonStyle.enable_touch_scroll(api_scroll)
	left_col.add_child(api_scroll)

	var api_list: VBoxContainer = VBoxContainer.new()
	api_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	api_list.add_theme_constant_override("separation", 5)
	api_scroll.add_child(api_list)

	if custom_api_manager.apis.is_empty():
		var empty_a: Label = Label.new()
		empty_a.text = "Нет Custom API.\nНажмите «+ Custom API»."
		_style_label(empty_a, pal["text_muted"], 13)
		api_list.add_child(empty_a)
	else:
		for a in custom_api_manager.apis:
			var aid: String = str(a.get("id", ""))
			var is_sel: bool = (aid == _selected_api_id)
			var row_p: PanelContainer = PanelContainer.new()
			row_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var rsb: StyleBoxFlat = StyleBoxFlat.new()
			rsb.bg_color = pal["bg_subtle"] if is_sel else pal["bg_canvas"]
			rsb.border_color = pal["accent"] if is_sel else pal["border"]
			rsb.set_border_width_all(1)
			rsb.set_corner_radius_all(8)
			rsb.content_margin_left = 8
			rsb.content_margin_right = 6
			rsb.content_margin_top = 5
			rsb.content_margin_bottom = 5
			row_p.add_theme_stylebox_override("panel", rsb)

			var row_h: HBoxContainer = HBoxContainer.new()
			row_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row_h.add_theme_constant_override("separation", 4)
			var eps: Array = a.get("endpoints", []) if a.get("endpoints") is Array else []
			var sel_b: Button = Button.new()
			sel_b.flat = true
			sel_b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			sel_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sel_b.clip_text = true
			sel_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			sel_b.text = "%s (%d)" % [str(a.get("name", "API")), eps.size()]
			sel_b.add_theme_color_override("font_color", pal["accent"] if is_sel else pal["text"])
			sel_b.pressed.connect(func():
				_selected_api_id = aid
				_status_text = ""
				_rebuild_ui()
			)
			row_h.add_child(sel_b)

			var en_cb: CheckBox = CheckBox.new()
			en_cb.button_pressed = bool(a.get("enabled", true))
			en_cb.toggled.connect(func(v: bool):
				a["enabled"] = v
				custom_api_manager.save_apis()
				mcp_changed.emit()
			)
			row_h.add_child(en_cb)
			row_p.add_child(row_h)
			api_list.add_child(row_p)

	var right_scroll: ScrollContainer = ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	CommonStyle.enable_touch_scroll(right_scroll)
	body_box.add_child(right_scroll)

	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	right_scroll.add_child(right_v)

	var cur: Dictionary = _get_selected_api()
	if cur.is_empty():
		var hint_a: Label = Label.new()
		hint_a.text = "Добавьте свой REST API (например CRM, Jira, домашний сервер). Секретные ключи задавайте через {{ИМЯ_ПЕРЕМЕННОЙ}} на вкладке «🔐 Переменные» — ИИ их значения не увидит, а описания эндпоинтов сохранятся в .md в папке api_docs."
		_style_label(hint_a, pal["text_muted"], 13)
		right_v.add_child(hint_a)
		return

	var top_a: HBoxContainer = HBoxContainer.new()
	top_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_a.add_theme_constant_override("separation", 6)
	var a_name_edit: LineEdit = LineEdit.new()
	a_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_name_edit.placeholder_text = "Название API (например: My CRM)"
	a_name_edit.text = str(cur.get("name", ""))
	a_name_edit.text_changed.connect(func(v: String):
		cur["name"] = v
		custom_api_manager.save_apis()
		mcp_changed.emit()
	)
	top_a.add_child(a_name_edit)

	var del_a_btn: Button = Button.new()
	del_a_btn.text = "🗑️"
	del_a_btn.custom_minimum_size = Vector2(36, 34)
	del_a_btn.add_theme_color_override("font_color", err_col)
	del_a_btn.pressed.connect(func():
		custom_api_manager.remove_api(str(cur.get("id", "")))
		_selected_api_id = ""
		_status_text = ""
		mcp_changed.emit()
		_rebuild_ui()
	)
	top_a.add_child(del_a_btn)
	right_v.add_child(top_a)

	var base_lbl: Label = Label.new()
	base_lbl.text = "Base URL (можно использовать {{BASE_URL}}):"
	_style_label(base_lbl, pal["text_muted"], 12)
	right_v.add_child(base_lbl)

	var base_edit: LineEdit = LineEdit.new()
	base_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	base_edit.placeholder_text = "https://api.example.com/v1"
	base_edit.text = str(cur.get("base_url", ""))
	base_edit.text_changed.connect(func(v: String):
		cur["base_url"] = v.strip_edges()
		custom_api_manager.save_apis()
		mcp_changed.emit()
	)
	right_v.add_child(base_edit)

	var md_lbl: Label = Label.new()
	md_lbl.text = "Документация .md (пусто = авто-файл в api_docs рядом с программой, либо свой путь / URL):"
	_style_label(md_lbl, pal["text_muted"], 12)
	right_v.add_child(md_lbl)

	var md_edit: LineEdit = LineEdit.new()
	md_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	md_edit.placeholder_text = custom_api_manager.get_effective_md_path(cur)
	md_edit.text = str(cur.get("md_source", ""))
	md_edit.text_changed.connect(func(v: String):
		cur["md_source"] = v.strip_edges()
		custom_api_manager.save_apis()
	)
	right_v.add_child(md_edit)

	var md_btns: HFlowContainer = HFlowContainer.new()
	md_btns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	md_btns.add_theme_constant_override("h_separation", 6)
	md_btns.add_theme_constant_override("v_separation", 6)

	var save_md_btn: Button = Button.new()
	save_md_btn.text = "💾 Сохранить .md"
	save_md_btn.custom_minimum_size = Vector2(0, 32)
	save_md_btn.pressed.connect(func():
		var wres: Dictionary = custom_api_manager.write_api_markdown_doc(cur)
		if bool(wres.get("ok", false)):
			_status_text = "✅ Сохранён .md: " + str(wres.get("path", ""))
			_status_is_error = false
		else:
			_status_text = "❌ " + str(wres.get("error", "Ошибка записи .md"))
			_status_is_error = true
		_rebuild_ui()
	)
	md_btns.add_child(save_md_btn)

	var load_md_btn: Button = Button.new()
	load_md_btn.text = "⏳" if _checking else "📄 Загрузить .md"
	load_md_btn.disabled = _checking
	load_md_btn.custom_minimum_size = Vector2(0, 32)
	load_md_btn.pressed.connect(func(): _run_load_api_md(str(cur.get("id", ""))))
	md_btns.add_child(load_md_btn)
	right_v.add_child(md_btns)

	var desc_edit: TextEdit = TextEdit.new()
	desc_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_edit.custom_minimum_size = Vector2(0, 56)
	desc_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	desc_edit.placeholder_text = "Общее описание API и правила для ИИ..."
	desc_edit.text = str(cur.get("description", ""))
	desc_edit.text_changed.connect(func():
		cur["description"] = desc_edit.text
		custom_api_manager.save_apis()
	)
	right_v.add_child(desc_edit)

	var def_hdrs: Array = cur.get("default_headers", [])
	_build_headers_editor(right_v, def_hdrs, pal, err_col, func(): custom_api_manager.save_apis(), "Заголовки по умолчанию (поддерживают {{VAR}}):")

	# Endpoints
	var ep_top: HBoxContainer = HBoxContainer.new()
	ep_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ep_lbl: Label = Label.new()
	var eps_arr: Array = cur.get("endpoints", [])
	ep_lbl.text = "Эндпоинты (%d):" % eps_arr.size()
	_style_label(ep_lbl, pal["text"], 14)
	ep_top.add_child(ep_lbl)

	var add_ep_btn: Button = Button.new()
	add_ep_btn.text = "+ Запрос"
	add_ep_btn.custom_minimum_size = Vector2(0, 32)
	add_ep_btn.add_theme_color_override("font_color", pal["accent"])
	add_ep_btn.pressed.connect(func():
		var created_ep: Dictionary = custom_api_manager.add_endpoint(str(cur.get("id", "")))
		_expanded_ep_id = str(created_ep.get("id", ""))
		mcp_changed.emit()
		_rebuild_ui()
	)
	ep_top.add_child(add_ep_btn)
	right_v.add_child(ep_top)

	for ep_var in eps_arr:
		if not (ep_var is Dictionary):
			continue
		var ep: Dictionary = ep_var
		var eid: String = str(ep.get("id", ""))
		var is_open: bool = (_expanded_ep_id == eid)

		var ep_panel: PanelContainer = PanelContainer.new()
		ep_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ep_panel.clip_contents = true
		var esb: StyleBoxFlat = StyleBoxFlat.new()
		esb.bg_color = pal["bg_canvas"]
		esb.border_color = pal["accent"] if is_open else pal["border"]
		esb.set_border_width_all(1)
		esb.set_corner_radius_all(8)
		esb.content_margin_left = 8
		esb.content_margin_right = 8
		esb.content_margin_top = 8
		esb.content_margin_bottom = 8
		ep_panel.add_theme_stylebox_override("panel", esb)

		var ep_v: VBoxContainer = VBoxContainer.new()
		ep_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ep_v.add_theme_constant_override("separation", 6)
		ep_panel.add_child(ep_v)

		var ep_hdr_row: HBoxContainer = HBoxContainer.new()
		ep_hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ep_hdr_row.add_theme_constant_override("separation", 4)

		var ep_toggle: Button = Button.new()
		ep_toggle.flat = true
		ep_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ep_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ep_toggle.clip_text = true
		ep_toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ep_toggle.text = "%s [%s] %s · %s" % ["▼" if is_open else "▶", str(ep.get("method", "GET")), str(ep.get("name", "")), str(ep.get("path", "/"))]
		ep_toggle.add_theme_color_override("font_color", pal["accent"] if is_open else pal["text"])
		ep_toggle.pressed.connect(func():
			_expanded_ep_id = "" if _expanded_ep_id == eid else eid
			_rebuild_ui()
		)
		ep_hdr_row.add_child(ep_toggle)

		var test_btn: Button = Button.new()
		test_btn.text = "⏳" if _running_ep_id == eid else "▶ Тест"
		test_btn.disabled = (_running_ep_id != "")
		test_btn.custom_minimum_size = Vector2(0, 30)
		test_btn.add_theme_color_override("font_color", pal["accent"])
		test_btn.pressed.connect(func(): _run_test_api_endpoint(str(cur.get("id", "")), eid))
		ep_hdr_row.add_child(test_btn)

		var del_ep_btn: Button = Button.new()
		del_ep_btn.text = "🗑️"
		del_ep_btn.custom_minimum_size = Vector2(32, 30)
		del_ep_btn.add_theme_color_override("font_color", err_col)
		del_ep_btn.pressed.connect(func():
			custom_api_manager.remove_endpoint(str(cur.get("id", "")), eid)
			mcp_changed.emit()
			_rebuild_ui()
		)
		ep_hdr_row.add_child(del_ep_btn)
		ep_v.add_child(ep_hdr_row)

		if is_open:
			var m_row: HBoxContainer = HBoxContainer.new()
			m_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			m_row.add_theme_constant_override("separation", 6)

			var m_opt: OptionButton = OptionButton.new()
			for hm in CustomApiManager.HTTP_METHODS:
				m_opt.add_item(hm)
			var m_idx: int = CustomApiManager.HTTP_METHODS.find(str(ep.get("method", "GET")).to_upper())
			m_opt.selected = m_idx if m_idx >= 0 else 0
			CommonStyle.bind_option_popup_width(m_opt)
			m_opt.custom_minimum_size = Vector2(92, 32)
			m_opt.item_selected.connect(func(sel_i: int):
				ep["method"] = CustomApiManager.HTTP_METHODS[sel_i]
				custom_api_manager.save_apis()
			)
			m_row.add_child(m_opt)

			var ep_name_e: LineEdit = LineEdit.new()
			ep_name_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ep_name_e.placeholder_text = "Имя функции (create_task)"
			ep_name_e.text = str(ep.get("name", ""))
			ep_name_e.text_changed.connect(func(v: String):
				ep["name"] = v.strip_edges()
				custom_api_manager.save_apis()
			)
			m_row.add_child(ep_name_e)
			ep_v.add_child(m_row)

			var ep_path_e: LineEdit = LineEdit.new()
			ep_path_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ep_path_e.placeholder_text = "Путь: /tasks/{id} или полный URL"
			ep_path_e.text = str(ep.get("path", "/"))
			ep_path_e.text_changed.connect(func(v: String):
				ep["path"] = v.strip_edges()
				custom_api_manager.save_apis()
			)
			ep_v.add_child(ep_path_e)

			var ep_comm_e: LineEdit = LineEdit.new()
			ep_comm_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ep_comm_e.placeholder_text = "Комментарий для ИИ: что делает запрос и какие параметры ожидает"
			ep_comm_e.text = str(ep.get("comment", ""))
			ep_comm_e.text_changed.connect(func(v: String):
				ep["comment"] = v
				custom_api_manager.save_apis()
			)
			ep_v.add_child(ep_comm_e)

			var ep_hdrs: Array = ep.get("headers", [])
			_build_headers_editor(ep_v, ep_hdrs, pal, err_col, func(): custom_api_manager.save_apis(), "Доп. заголовки запроса:")

			var body_lbl: Label = Label.new()
			body_lbl.text = "Пример тела JSON (для POST / PUT / PATCH):"
			_style_label(body_lbl, pal["text_muted"], 12)
			ep_v.add_child(body_lbl)

			var body_e: TextEdit = TextEdit.new()
			body_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			body_e.custom_minimum_size = Vector2(0, 74)
			body_e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			body_e.placeholder_text = "{\"title\": \"Новая задача\"}"
			body_e.text = str(ep.get("body_example", ""))
			body_e.text_changed.connect(func():
				ep["body_example"] = body_e.text
				custom_api_manager.save_apis()
			)
			ep_v.add_child(body_e)

		if _api_test_results.has(eid):
			var tres: Dictionary = _api_test_results[eid]
			var tout: String = str(tres.get("output", ""))
			var tlang: String = "json" if (tout.strip_edges().begins_with("{") or tout.strip_edges().begins_with("[")) else "text"
			var tbox: RichTextLabel = RichTextLabel.new()
			tbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tbox.fit_content = true
			tbox.scroll_active = false
			tbox.selection_enabled = not (OS.has_feature("android") or OS.has_feature("ios"))
			tbox.mouse_filter = Control.MOUSE_FILTER_PASS
			tbox.bbcode_enabled = true
			tbox.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if bool(tres.get("is_error", false)):
				var err_hex: String = "#f87171" if ThemeManager.is_dark() else "#dc2626"
				tbox.text = "[color=%s][code]%s[/code][/color]" % [err_hex, CommonStyle.escape_bbcode(tout.substr(0, 2000))]
			else:
				tbox.text = "[code]%s[/code]" % CommonStyle.highlight_code_bbcode(tout.substr(0, 2000), tlang)
			ep_v.add_child(tbox)

		right_v.add_child(ep_panel)

func _build_vars_section(pal: Dictionary, is_narrow: bool, _ok_col: Color, err_col: Color) -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	CommonStyle.enable_touch_scroll(scroll)
	_root_vbox.add_child(scroll)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(vbox)

	var info_lbl: Label = Label.new()
	info_lbl.text = "🔐 Локальные переменные хранятся ТОЛЬКО на этом устройстве (user://device_vars.json) и НИКОГДА не отправляются нейросети. В заголовках, URL или теле Custom API пишите {{ИМЯ_ПЕРЕМЕННОЙ}} — приложение подставит значение в момент HTTP-запроса и скроет его в логах чата. Также поддерживается {{ENV:ИМЯ}} для системных переменных ОС."
	_style_label(info_lbl, pal["text_muted"], 13)
	vbox.add_child(info_lbl)

	var add_box: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
	add_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_box.add_theme_constant_override("separation", 6)

	var nk_edit: LineEdit = LineEdit.new()
	nk_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nk_edit.size_flags_stretch_ratio = 0.38
	nk_edit.placeholder_text = "ИМЯ (например CRM_TOKEN)"
	nk_edit.text = _new_var_key
	nk_edit.text_changed.connect(func(v: String): _new_var_key = v)
	add_box.add_child(nk_edit)

	var nv_edit: LineEdit = LineEdit.new()
	nv_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv_edit.size_flags_stretch_ratio = 0.62
	nv_edit.secret = true
	nv_edit.placeholder_text = "Секретное значение"
	nv_edit.text = _new_var_val
	nv_edit.text_changed.connect(func(v: String): _new_var_val = v)
	add_box.add_child(nv_edit)

	var add_v_btn: Button = Button.new()
	add_v_btn.text = "💾 Добавить"
	add_v_btn.custom_minimum_size = Vector2(0, 34)
	add_v_btn.add_theme_color_override("font_color", pal["accent"])
	add_v_btn.pressed.connect(func():
		var saved_k: String = custom_api_manager.set_var(_new_var_key, _new_var_val)
		if saved_k == "":
			_status_text = "❌ Укажите корректное имя переменной (латиница, цифры, _)"
			_status_is_error = true
		else:
			_new_var_key = ""
			_new_var_val = ""
			_status_text = "✅ Переменная {{%s}} сохранена локально" % saved_k
			_status_is_error = false
		_rebuild_ui()
	)
	add_box.add_child(add_v_btn)
	vbox.add_child(add_box)

	var names: Array[String] = custom_api_manager.get_var_names()
	if names.is_empty():
		var empty_v: Label = Label.new()
		empty_v.text = "Пока нет сохранённых переменных."
		_style_label(empty_v, pal["text_muted"], 13)
		vbox.add_child(empty_v)
		return

	for vk in names:
		var vp_card: PanelContainer = PanelContainer.new()
		vp_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vsb: StyleBoxFlat = StyleBoxFlat.new()
		vsb.bg_color = pal["bg_canvas"]
		vsb.border_color = pal["border"]
		vsb.set_border_width_all(1)
		vsb.set_corner_radius_all(8)
		vsb.content_margin_left = 8
		vsb.content_margin_right = 8
		vsb.content_margin_top = 6
		vsb.content_margin_bottom = 6
		vp_card.add_theme_stylebox_override("panel", vsb)

		var row: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 6)

		var key_lbl: Label = Label.new()
		key_lbl.text = "{{%s}}" % vk
		key_lbl.custom_minimum_size = Vector2(140, 0)
		key_lbl.add_theme_color_override("font_color", pal["accent"])
		row.add_child(key_lbl)

		var val_row: HBoxContainer = HBoxContainer.new()
		val_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val_row.add_theme_constant_override("separation", 4)

		var is_rev: bool = bool(_revealed_vars.get(vk, false))
		var val_e: LineEdit = LineEdit.new()
		val_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val_e.secret = not is_rev
		val_e.text = str(custom_api_manager.device_vars.get(vk, ""))
		val_e.text_changed.connect(func(v: String):
			custom_api_manager.device_vars[vk] = v
			custom_api_manager.save_vars()
		)
		val_row.add_child(val_e)

		var cp_btn: Button = Button.new()
		cp_btn.text = "📋"
		cp_btn.tooltip_text = "Скопировать {{%s}}" % vk
		cp_btn.custom_minimum_size = Vector2(34, 32)
		cp_btn.pressed.connect(func():
			DisplayServer.clipboard_set("{{%s}}" % vk)
			_status_text = "📋 Скопировано: {{%s}}" % vk
			_status_is_error = false
			_rebuild_ui()
		)
		val_row.add_child(cp_btn)

		var eye_v: Button = Button.new()
		eye_v.text = "🙈" if is_rev else "👁️"
		eye_v.custom_minimum_size = Vector2(34, 32)
		eye_v.pressed.connect(func():
			_revealed_vars[vk] = not is_rev
			_rebuild_ui()
		)
		val_row.add_child(eye_v)

		var rm_v: Button = Button.new()
		rm_v.text = "🗑️"
		rm_v.custom_minimum_size = Vector2(34, 32)
		rm_v.add_theme_color_override("font_color", err_col)
		rm_v.pressed.connect(func():
			custom_api_manager.remove_var(vk)
			_revealed_vars.erase(vk)
			_rebuild_ui()
		)
		val_row.add_child(rm_v)

		row.add_child(val_row)
		vp_card.add_child(row)
		vbox.add_child(vp_card)

func _run_load_mcp_md(server_id: String) -> void:
	if _checking or mcp_manager == null:
		return
	_checking = true
	_status_text = "Загрузка .md инструкции..."
	_status_is_error = false
	_rebuild_ui()
	var res: Dictionary = await mcp_manager.load_server_md_instructions(get_tree(), server_id)
	_checking = false
	if bool(res.get("ok", false)):
		_status_text = "✅ Загружен .md (%d симв.) из %s" % [str(res.get("content", "")).length(), str(res.get("resolved", ""))]
		_status_is_error = false
	else:
		_status_text = "❌ " + str(res.get("error", "Не удалось загрузить .md"))
		_status_is_error = true
	_rebuild_ui()

func _run_load_api_md(api_id: String) -> void:
	if _checking or custom_api_manager == null:
		return
	_checking = true
	_status_text = "Загрузка .md документации Custom API..."
	_status_is_error = false
	_rebuild_ui()
	var res: Dictionary = await custom_api_manager.load_api_md_source(get_tree(), api_id)
	_checking = false
	if bool(res.get("ok", false)):
		_status_text = "✅ Загружен .md (%d симв.) из %s" % [str(res.get("content", "")).length(), str(res.get("resolved", ""))]
		_status_is_error = false
	else:
		_status_text = "❌ " + str(res.get("error", "Не удалось загрузить .md"))
		_status_is_error = true
	_rebuild_ui()

func _run_test_api_endpoint(api_id: String, ep_id: String) -> void:
	if _running_ep_id != "" or custom_api_manager == null:
		return
	_running_ep_id = ep_id
	_rebuild_ui()
	var res: Dictionary = await custom_api_manager.execute_endpoint(get_tree(), api_id, ep_id, {})
	_running_ep_id = ""
	_api_test_results[ep_id] = {
		"is_error": bool(res.get("is_error", true)),
		"output": str(res.get("output", ""))
	}
	_rebuild_ui()

func _run_inspect(server_id: String) -> void:
	if _checking or mcp_manager == null:
		return
	_checking = true
	_status_text = "Подключение к MCP-серверу..."
	_status_is_error = false
	_rebuild_ui()
	var res: Dictionary = await mcp_manager.inspect_server(get_tree(), server_id)
	_checking = false
	if bool(res.get("ok", false)):
		var tools_arr: Array = res.get("tools", []) if res.get("tools") is Array else []
		_status_text = "✅ Подключено! Найдено действий (tools): %d" % tools_arr.size()
		_status_is_error = false
		_active_tab = "inspector"
		mcp_changed.emit()
	else:
		_status_text = "❌ " + str(res.get("error", "Ошибка подключения"))
		_status_is_error = true
	_rebuild_ui()

func _run_manual_tool(server_id: String, tool_name: String) -> void:
	if _running_tool != "" or mcp_manager == null:
		return
	var raw_json: String = str(_test_args_map.get(tool_name, "{}")).strip_edges()
	var parsed: Variant = JSON.parse_string(raw_json if raw_json != "" else "{}")
	if not (parsed is Dictionary):
		_test_results_map[tool_name] = {"is_error": true, "output": "Некорректный JSON-объект аргументов"}
		_rebuild_ui()
		return
	_running_tool = tool_name
	_rebuild_ui()
	var res: Dictionary = await mcp_manager.call_tool(get_tree(), server_id, tool_name, parsed as Dictionary)
	_running_tool = ""
	_test_results_map[tool_name] = {
		"is_error": (not bool(res.get("ok", false))) or bool(res.get("is_error", false)),
		"output": str(res.get("output", ""))
	}
	_rebuild_ui()

func _build_builtin_web_search_tab(parent: VBoxContainer, pal: Dictionary, is_narrow: bool) -> void:
	if web_search_manager == null:
		return
	var hdr: Label = Label.new()
	hdr.text = "🌐 Встроенный MCP: Поиск в сети (из коробки)"
	_style_label(hdr, pal["accent"], 15)
	parent.add_child(hdr)

	var desc: Label = Label.new()
	desc.text = "Встроенные инструменты web_search (DuckDuckGo / Wikipedia) и web_fetch (чтение страниц). Переключатель синхронизирован с кнопкой «🌐 Сеть» у поля ввода."
	_style_label(desc, pal["text_muted"], 12)
	parent.add_child(desc)

	var en_cb: CheckBox = CheckBox.new()
	en_cb.text = "🌐 Поиск в сети включён в чате"
	en_cb.set_pressed_no_signal(web_search_manager.enabled)
	en_cb.toggled.connect(func(on: bool):
		web_search_manager.enabled = on
		mcp_changed.emit()
		_rebuild_ui()
	)
	parent.add_child(en_cb)

	var md_lbl: Label = Label.new()
	md_lbl.text = "Внешний файл .md с инструкцией поиска (локальный путь или URL):"
	_style_label(md_lbl, pal["text_muted"], 13)
	parent.add_child(md_lbl)

	var md_box: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
	md_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	md_box.add_theme_constant_override("separation", 6)

	var md_edit: LineEdit = LineEdit.new()
	md_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	md_edit.text = web_search_manager.instructions_source
	md_edit.placeholder_text = "docs/web_search.md или https://github.com/.../rules.md"
	md_box.add_child(md_edit)

	var md_load_btn: Button = Button.new()
	md_load_btn.text = "⏳" if _checking else "📄 Загрузить .md"
	md_load_btn.disabled = _checking
	md_load_btn.custom_minimum_size = Vector2(0, 34)
	md_load_btn.pressed.connect(func(): _run_load_ws_md())
	md_box.add_child(md_load_btn)
	parent.add_child(md_box)

	var md_cache: String = web_search_manager.instructions_source_cache.strip_edges()
	if md_cache != "":
		var md_ok_lbl: Label = Label.new()
		md_ok_lbl.text = "✓ Загружен .md (%d симв.) — передаётся ИИ при поиске в сети." % md_cache.length()
		_style_label(md_ok_lbl, pal["accent"], 12)
		parent.add_child(md_ok_lbl)

	var instr_hdr_row: HBoxContainer = HBoxContainer.new()
	instr_hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	instr_hdr_row.add_theme_constant_override("separation", 6)
	var instr_lbl: Label = Label.new()
	instr_lbl.text = "Инструкции и правила самообучения для поиска:"
	_style_label(instr_lbl, pal["text_muted"], 13)
	instr_hdr_row.add_child(instr_lbl)

	var reset_btn: Button = Button.new()
	reset_btn.text = "↩️ По умолчанию"
	reset_btn.custom_minimum_size = Vector2(0, 28)
	reset_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	instr_hdr_row.add_child(reset_btn)

	var clear_btn: Button = Button.new()
	clear_btn.text = "🗑️ Очистить"
	clear_btn.custom_minimum_size = Vector2(0, 28)
	clear_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	instr_hdr_row.add_child(clear_btn)
	parent.add_child(instr_hdr_row)

	var instr_edit: TextEdit = TextEdit.new()
	instr_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	instr_edit.custom_minimum_size = Vector2(0, 184 if is_narrow else 216)
	instr_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	instr_edit.scroll_smooth = true
	instr_edit.text = web_search_manager.instructions
	instr_edit.placeholder_text = "Опишите правила поиска, приоритетные источники, требования к проверке дат и ссылок..."
	instr_edit.text_changed.connect(func():
		web_search_manager.instructions = instr_edit.text
		web_search_manager.save_config()
	)
	parent.add_child(instr_edit)

	reset_btn.pressed.connect(func():
		web_search_manager.reset_default_instructions()
		instr_edit.text = web_search_manager.instructions
		_status_text = "Инструкция поиска сброшена на базовую"
		_status_is_error = false
		_rebuild_ui()
	)
	clear_btn.pressed.connect(func():
		web_search_manager.instructions = ""
		web_search_manager.save_config()
		instr_edit.text = ""
	)

	var has_ext_md: bool = (web_search_manager.instructions_source.strip_edges() != "" or md_cache != "")
	var learn_cb: CheckBox = CheckBox.new()
	learn_cb.text = "🧠 Самообучение (правила поиска + предотвращение ошибок)"
	learn_cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	learn_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	learn_cb.set_pressed_no_signal(web_search_manager.self_learning and not has_ext_md)
	learn_cb.disabled = has_ext_md
	learn_cb.toggled.connect(func(on: bool):
		web_search_manager.self_learning = on
		web_search_manager.save_config()
	)
	parent.add_child(learn_cb)

	var learn_hint: Label = Label.new()
	learn_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	learn_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	learn_hint.text = "Отключено, пока указан внешний .md файл/ссылка." if has_ext_md else "ИИ может добавлять, обновлять и удалять правила поиска с датой и временем и фиксировать повторяемые ошибки вызова."
	_style_label(learn_hint, pal["text_muted"], 11)
	parent.add_child(learn_hint)

	md_edit.text_changed.connect(func(v: String):
		var clean_v: String = v.strip_edges()
		web_search_manager.instructions_source = clean_v
		if clean_v == "":
			web_search_manager.instructions_source_cache = ""
		var ext_now: bool = (clean_v != "" or web_search_manager.instructions_source_cache.strip_edges() != "")
		learn_cb.disabled = ext_now
		if ext_now:
			learn_cb.set_pressed_no_signal(false)
		else:
			learn_cb.set_pressed_no_signal(web_search_manager.self_learning)
		learn_hint.text = "Отключено, пока указан внешний .md файл/ссылка." if ext_now else "ИИ может добавлять, обновлять и удалять правила поиска с датой и временем и фиксировать повторяемые ошибки вызова."
		web_search_manager.save_config()
	)

func _run_load_ws_md() -> void:
	if web_search_manager == null or mcp_manager == null or _checking:
		return
	var src: String = web_search_manager.instructions_source.strip_edges()
	if src == "":
		_status_text = "Укажите путь к файлу .md или ссылку (URL / GitHub)."
		_status_is_error = true
		_rebuild_ui()
		return
	_checking = true
	_status_text = "Загружаю .md инструкцию для Поиска в сети..."
	_status_is_error = false
	_rebuild_ui()
	var res: Dictionary = await mcp_manager.fetch_markdown_source(get_tree(), src)
	_checking = false
	if bool(res.get("ok", false)):
		web_search_manager.instructions_source_cache = str(res.get("content", ""))
		web_search_manager.save_config()
		_status_text = "✓ Инструкция .md для Поиска в сети загружена (%d симв.)." % web_search_manager.instructions_source_cache.length()
		_status_is_error = false
	else:
		_status_text = "⚠️ " + str(res.get("error", "Не удалось загрузить .md"))
		_status_is_error = true
	_rebuild_ui()

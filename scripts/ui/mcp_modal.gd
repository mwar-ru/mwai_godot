class_name McpModal
extends Control

signal mcp_changed

var mcp_manager: McpManager
var _card: PanelContainer
var _root_vbox: VBoxContainer
var _selected_id: String = ""
var _active_tab: String = "config"
var _show_token: bool = false
var _status_text: String = ""
var _status_is_error: bool = false
var _checking: bool = false
var _tool_search: String = ""
var _expanded_tool: String = ""
var _test_args_map: Dictionary = {}
var _test_results_map: Dictionary = {}
var _running_tool: String = ""

func setup(manager: McpManager) -> void:
	mcp_manager = manager
	visible = false
	z_index = 125
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			close_modal()
	)
	add_child(dim)

	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_card.add_child(margin)

	_root_vbox = VBoxContainer.new()
	_root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_vbox.add_theme_constant_override("separation", 10)
	margin.add_child(_root_vbox)

func open_modal() -> void:
	if mcp_manager != null and _selected_id == "" and mcp_manager.servers.size() > 0:
		_selected_id = str(mcp_manager.servers[0].get("id", ""))
	visible = true
	resize_modal()
	_rebuild_ui()

func close_modal() -> void:
	visible = false

func resize_modal() -> void:
	if _card == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	var w: float = clampf(vp.x - 32.0, 320.0, 960.0)
	var h: float = clampf(vp.y - 32.0, 360.0, 740.0)
	_card.position = Vector2((vp.x - w) * 0.5, (vp.y - h) * 0.5)
	_card.size = Vector2(w, h)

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

func _rebuild_ui() -> void:
	if _root_vbox == null or mcp_manager == null:
		return
	for ch in _root_vbox.get_children():
		ch.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()
	var card_sb: StyleBoxFlat = StyleBoxFlat.new()
	card_sb.bg_color = pal["bg_panel"]
	card_sb.border_color = pal["border"]
	card_sb.set_border_width_all(1)
	card_sb.set_corner_radius_all(12)
	_card.add_theme_stylebox_override("panel", card_sb)

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	var title: Label = Label.new()
	title.text = "🧩 MCP-сервисы и Инспектор"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	hdr.add_child(title)

	var close_btn: Button = Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(36, 34)
	close_btn.pressed.connect(close_modal)
	hdr.add_child(close_btn)
	_root_vbox.add_child(hdr)

	var vp: Vector2 = get_viewport_rect().size
	var is_narrow: bool = vp.x < 720.0
	var body_box: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
	body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_box.add_theme_constant_override("separation", 12)
	_root_vbox.add_child(body_box)

	# Left sidebar: servers list
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(0 if is_narrow else 235, 130 if is_narrow else 0)
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_narrow else Control.SIZE_SHRINK_BEGIN
	left_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if is_narrow else Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 6)
	body_box.add_child(left_col)

	var add_row: HBoxContainer = HBoxContainer.new()
	add_row.add_theme_constant_override("separation", 6)
	var add_btn: Button = Button.new()
	add_btn.text = "+ Добавить MCP"
	add_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	tasky_btn.custom_minimum_size = Vector2(74, 34)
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

	var srv_scroll: ScrollContainer = ScrollContainer.new()
	srv_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srv_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	srv_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	CommonStyle.enable_touch_scroll(srv_scroll)
	left_col.add_child(srv_scroll)

	var srv_list: VBoxContainer = VBoxContainer.new()
	srv_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srv_list.add_theme_constant_override("separation", 5)
	srv_scroll.add_child(srv_list)

	if mcp_manager.servers.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Нет MCP-сервисов.\nНажмите «+ Добавить MCP» или «+ Tasky»."
		empty_lbl.modulate = pal["text_muted"]
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		srv_list.add_child(empty_lbl)
	else:
		for s in mcp_manager.servers:
			var sid: String = str(s.get("id", ""))
			var is_sel: bool = (sid == _selected_id)
			var row_panel: PanelContainer = PanelContainer.new()
			var rsb: StyleBoxFlat = StyleBoxFlat.new()
			rsb.bg_color = pal["bg_subtle"] if is_sel else pal["bg_canvas"]
			rsb.border_color = pal["accent"] if is_sel else pal["border"]
			rsb.set_border_width_all(1)
			rsb.set_corner_radius_all(8)
			rsb.content_margin_left = 8
			rsb.content_margin_right = 8
			rsb.content_margin_top = 6
			rsb.content_margin_bottom = 6
			row_panel.add_theme_stylebox_override("panel", rsb)

			var row_h: HBoxContainer = HBoxContainer.new()
			row_h.add_theme_constant_override("separation", 6)
			var tools_arr: Array = s.get("tools", []) if s.get("tools") is Array else []
			var sel_btn: Button = Button.new()
			sel_btn.flat = true
			sel_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sel_btn.clip_text = true
			sel_btn.text = "%s (%d)" % [str(s.get("name", "MCP")), tools_arr.size()]
			sel_btn.pressed.connect(func():
				_selected_id = sid
				_status_text = ""
				_rebuild_ui()
			)
			row_h.add_child(sel_btn)

			var en_cb: CheckBox = CheckBox.new()
			en_cb.button_pressed = bool(s.get("enabled", true))
			en_cb.tooltip_text = "Включить/выключить MCP в чате"
			en_cb.toggled.connect(func(pressed_val: bool):
				s["enabled"] = pressed_val
				mcp_manager.save_servers()
				mcp_changed.emit()
			)
			row_h.add_child(en_cb)

			row_panel.add_child(row_h)
			srv_list.add_child(row_panel)

	# Right pane: Config + Inspector
	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	body_box.add_child(right_col)

	var cur: Dictionary = _get_selected_server()
	if cur.is_empty():
		var hint: Label = Label.new()
		hint.text = "Добавьте MCP-сервис, укажите адрес (например https://api.tasky.online/mcp) и токен доступа, чтобы проверить подключение и открыть инспектор действий."
		hint.modulate = pal["text_muted"]
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right_col.add_child(hint)
		return

	var cur_tools: Array = cur.get("tools", []) if cur.get("tools") is Array else []
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)

	var cfg_tab_btn: Button = Button.new()
	cfg_tab_btn.text = "⚙️ Подключение и инструкции"
	cfg_tab_btn.disabled = (_active_tab == "config")
	cfg_tab_btn.pressed.connect(func():
		_active_tab = "config"
		_rebuild_ui()
	)
	tab_row.add_child(cfg_tab_btn)

	var insp_tab_btn: Button = Button.new()
	insp_tab_btn.text = "🔍 Инспектор (%d)" % cur_tools.size()
	insp_tab_btn.disabled = (_active_tab == "inspector")
	insp_tab_btn.pressed.connect(func():
		_active_tab = "inspector"
		_rebuild_ui()
	)
	tab_row.add_child(insp_tab_btn)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.add_child(spacer)

	var del_btn: Button = Button.new()
	del_btn.text = "🗑️"
	del_btn.tooltip_text = "Удалить выбранный MCP-сервис"
	del_btn.custom_minimum_size = Vector2(36, 32)
	del_btn.pressed.connect(func():
		mcp_manager.remove_server(str(cur.get("id", "")))
		_selected_id = ""
		_status_text = ""
		mcp_changed.emit()
		_rebuild_ui()
	)
	tab_row.add_child(del_btn)
	right_col.add_child(tab_row)

	if _status_text != "":
		var st_lbl: Label = Label.new()
		st_lbl.text = _status_text
		st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st_lbl.modulate = Color("#f87171") if _status_is_error else Color("#2ecc71")
		right_col.add_child(st_lbl)

	var content_scroll: ScrollContainer = ScrollContainer.new()
	content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	CommonStyle.enable_touch_scroll(content_scroll)
	right_col.add_child(content_scroll)

	var content_vbox: VBoxContainer = VBoxContainer.new()
	content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vbox.add_theme_constant_override("separation", 8)
	content_scroll.add_child(content_vbox)

	if _active_tab == "config":
		_build_config_tab(content_vbox, cur, pal)
	else:
		_build_inspector_tab(content_vbox, cur, pal)

func _build_config_tab(parent: VBoxContainer, srv: Dictionary, pal: Dictionary) -> void:
	var name_lbl: Label = Label.new()
	name_lbl.text = "Название сервиса:"
	name_lbl.modulate = pal["text_muted"]
	parent.add_child(name_lbl)

	var name_edit: LineEdit = LineEdit.new()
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
	url_lbl.modulate = pal["text_muted"]
	parent.add_child(url_lbl)

	var url_edit: LineEdit = LineEdit.new()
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
	tok_lbl.modulate = pal["text_muted"]
	parent.add_child(tok_lbl)

	var tok_row: HBoxContainer = HBoxContainer.new()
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

	var instr_lbl: Label = Label.new()
	instr_lbl.text = "Дополнительные инструкции для ИИ (сохраняются для этого MCP):"
	instr_lbl.modulate = pal["text_muted"]
	parent.add_child(instr_lbl)

	var instr_edit: TextEdit = TextEdit.new()
	instr_edit.custom_minimum_size = Vector2(0, 110)
	instr_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	instr_edit.text = str(srv.get("instructions", ""))
	instr_edit.placeholder_text = "Например: перед созданием задачи всегда проверяй список проектов; передавай даты в формате YYYY-MM-DD..."
	instr_edit.text_changed.connect(func():
		srv["instructions"] = instr_edit.text
		mcp_manager.save_servers()
	)
	parent.add_child(instr_edit)

	var check_btn: Button = Button.new()
	check_btn.text = "⏳ Проверка подключения..." if _checking else "🔌 Проверить подключение и открыть инспектор"
	check_btn.disabled = _checking
	check_btn.custom_minimum_size = Vector2(0, 40)
	check_btn.pressed.connect(func(): _run_inspect(str(srv.get("id", ""))))
	parent.add_child(check_btn)

func _build_inspector_tab(parent: VBoxContainer, srv: Dictionary, pal: Dictionary) -> void:
	var info_row: HBoxContainer = HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 8)
	var srv_info: Dictionary = srv.get("server_info", {}) if srv.get("server_info") is Dictionary else {}
	var info_lbl: Label = Label.new()
	var s_name: String = str(srv_info.get("name", srv.get("name", "MCP")))
	var s_ver: String = str(srv_info.get("version", ""))
	info_lbl.text = "%s%s · %s" % [s_name, (" v" + s_ver) if s_ver != "" else "", str(srv.get("url", ""))]
	info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_row.add_child(info_lbl)

	var ref_btn: Button = Button.new()
	ref_btn.text = "⏳" if _checking else "🔄 Обновить"
	ref_btn.disabled = _checking
	ref_btn.pressed.connect(func(): _run_inspect(str(srv.get("id", ""))))
	info_row.add_child(ref_btn)
	parent.add_child(info_row)

	var tools_arr: Array = srv.get("tools", []) if srv.get("tools") is Array else []
	if tools_arr.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Инструменты ещё не загружены. Нажмите «🔄 Обновить» или проверьте подключение."
		empty_lbl.modulate = pal["text_muted"]
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(empty_lbl)
		return

	var search_edit: LineEdit = LineEdit.new()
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
		var tsb: StyleBoxFlat = StyleBoxFlat.new()
		tsb.bg_color = pal["bg_canvas"]
		tsb.border_color = pal["border"]
		tsb.set_border_width_all(1)
		tsb.set_corner_radius_all(8)
		tsb.content_margin_left = 10
		tsb.content_margin_right = 10
		tsb.content_margin_top = 8
		tsb.content_margin_bottom = 8
		t_panel.add_theme_stylebox_override("panel", tsb)

		var t_vbox: VBoxContainer = VBoxContainer.new()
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
		hdr_btn.text = "%s %s (%d парам.)" % ["▼" if is_open else "▶", t_name, props.size()]
		hdr_btn.modulate = pal["accent"]
		hdr_btn.pressed.connect(func():
			if _expanded_tool == t_name:
				_expanded_tool = ""
			else:
				_expanded_tool = t_name
				if not _test_args_map.has(t_name):
					_test_args_map[t_name] = _build_default_args_json(tool)
			_rebuild_ui()
		)
		t_vbox.add_child(hdr_btn)

		if t_desc != "":
			var desc_lbl: Label = Label.new()
			desc_lbl.text = t_desc
			desc_lbl.modulate = pal["text_muted"]
			desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t_vbox.add_child(desc_lbl)

		if is_open:
			var params_title: Label = Label.new()
			params_title.text = "Параметры:"
			params_title.add_theme_font_size_override("font_size", 13)
			t_vbox.add_child(params_title)

			if props.is_empty():
				var no_p: Label = Label.new()
				no_p.text = "Параметры не требуются."
				no_p.modulate = pal["text_muted"]
				t_vbox.add_child(no_p)
			else:
				for pk_var in props.keys():
					var pk: String = str(pk_var)
					var pv_var: Variant = props[pk_var]
					var pv: Dictionary = pv_var if pv_var is Dictionary else {}
					var p_type: String = str(pv.get("type", "any"))
					var req_tag: String = " [обязательный]" if req_arr.has(pk) else ""
					var p_desc: String = str(pv.get("description", "")).strip_edges()
					var p_lbl: Label = Label.new()
					p_lbl.text = "• %s (%s)%s%s" % [pk, p_type, req_tag, (": " + p_desc) if p_desc != "" else ""]
					p_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					t_vbox.add_child(p_lbl)

			var test_hdr: HBoxContainer = HBoxContainer.new()
			var test_lbl: Label = Label.new()
			test_lbl.text = "Ручной тест (JSON аргументы):"
			test_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			test_lbl.modulate = pal["text_muted"]
			test_hdr.add_child(test_lbl)

			var run_btn: Button = Button.new()
			run_btn.text = "⏳..." if _running_tool == t_name else "▶ Выполнить"
			run_btn.disabled = (_running_tool == t_name)
			run_btn.pressed.connect(func(): _run_manual_tool(str(srv.get("id", "")), t_name))
			test_hdr.add_child(run_btn)
			t_vbox.add_child(test_hdr)

			var args_edit: TextEdit = TextEdit.new()
			args_edit.custom_minimum_size = Vector2(0, 72)
			args_edit.text = str(_test_args_map.get(t_name, "{}"))
			args_edit.text_changed.connect(func():
				_test_args_map[t_name] = args_edit.text
			)
			t_vbox.add_child(args_edit)

			if _test_results_map.has(t_name):
				var res_d: Dictionary = _test_results_map[t_name]
				var out_box: RichTextLabel = RichTextLabel.new()
				out_box.fit_content = true
				out_box.scroll_active = false
				out_box.selection_enabled = true
				out_box.bbcode_enabled = true
				var col_hex: String = "#f87171" if bool(res_d.get("is_error", false)) else "#2ecc71"
				out_box.text = "[color=%s][code]%s[/code][/color]" % [col_hex, CommonStyle.escape_bbcode(str(res_d.get("output", "")))]
				t_vbox.add_child(out_box)

		parent.add_child(t_panel)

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

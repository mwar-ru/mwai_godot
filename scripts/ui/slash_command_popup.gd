class_name SlashCommandPopup
extends PanelContainer

signal command_selected(cmd_data: Dictionary, execute_now: bool)

var slash_manager: SlashCommandManager = null
var _anchor_control: Control = null
var _scroll: ScrollContainer = null
var _list_vbox: VBoxContainer = null
var _header_lbl: Label = null
var _matches: Array = []
var _row_buttons: Array = []
var _selected_index: int = 0
var is_open: bool = false

func _init() -> void:
	visible = false
	z_index = 95
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true

func setup(manager: SlashCommandManager) -> void:
	slash_manager = manager
	_build_shell()

func _build_shell() -> void:
	for c in get_children():
		c.queue_free()
	var pal: Dictionary = ThemeManager.get_palette()
	add_theme_stylebox_override("panel", ModalsStyle.create_popup_card_style())
	var root: VBoxContainer = VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var hdr_m: MarginContainer = MarginContainer.new()
	hdr_m.add_theme_constant_override("margin_left", 10)
	hdr_m.add_theme_constant_override("margin_right", 10)
	hdr_m.add_theme_constant_override("margin_top", 6)
	hdr_m.add_theme_constant_override("margin_bottom", 2)
	root.add_child(hdr_m)

	_header_lbl = Label.new()
	_header_lbl.text = "Команды · ↑↓ выбор · Enter выполнить · Tab вставить"
	_header_lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-3, 11))
	_header_lbl.add_theme_color_override("font_color", pal["text_muted"])
	hdr_m.add_child(_header_lbl)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_scroll)

	var pad: MarginContainer = MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 6)
	pad.add_theme_constant_override("margin_right", 6)
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_theme_constant_override("margin_bottom", 6)
	_scroll.add_child(pad)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 3)
	pad.add_child(_list_vbox)

func apply_theme() -> void:
	if not is_instance_valid(_list_vbox):
		return
	add_theme_stylebox_override("panel", ModalsStyle.create_popup_card_style())
	var pal: Dictionary = ThemeManager.get_palette()
	if _header_lbl != null and is_instance_valid(_header_lbl):
		_header_lbl.add_theme_color_override("font_color", pal["text_muted"])
		_header_lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-3, 11))
	if is_open:
		_rebuild_rows()
		reposition()

func update_for_input(input_edit: TextEdit) -> void:
	if slash_manager == null or input_edit == null or not is_instance_valid(input_edit):
		close()
		return
	var raw: String = input_edit.text
	if not raw.begins_with("/") or raw.contains("\n"):
		close()
		return
	# Show autocomplete while typing the command token (before first space)
	if raw.contains(" ") or raw.contains("\t"):
		close()
		return
	if raw.count("/") > 1:
		close()
		return
	var query: String = raw.substr(1)
	var found: Array = slash_manager.filter_commands(query)
	if found.is_empty():
		close()
		return
	_anchor_control = input_edit
	_matches = found
	_selected_index = clampi(_selected_index, 0, maxi(0, _matches.size() - 1))
	_rebuild_rows()
	var was_open: bool = is_open
	is_open = true
	visible = true
	reposition()
	if not was_open:
		CommonStyle.animate_popup_open(self)

func close() -> void:
	if not is_open and not visible:
		return
	is_open = false
	visible = false
	_matches.clear()
	_row_buttons.clear()
	_selected_index = 0

func move_selection(delta: int) -> void:
	if not is_open or _matches.is_empty():
		return
	_selected_index = posmod(_selected_index + delta, _matches.size())
	_refresh_selection_visuals()
	_ensure_selected_visible()

func accept_selected(execute_now: bool) -> bool:
	if not is_open or _matches.is_empty():
		return false
	var idx: int = clampi(_selected_index, 0, _matches.size() - 1)
	var item: Dictionary = _matches[idx] as Dictionary
	close()
	command_selected.emit(item, execute_now)
	return true

func reposition() -> void:
	if not is_open or _anchor_control == null or not is_instance_valid(_anchor_control):
		return
	var vp: Vector2 = get_viewport_rect().size
	var ar: Rect2 = _anchor_control.get_global_rect()
	var w: float = clampf(maxf(ar.size.x, 320.0), 260.0, maxf(260.0, vp.x - 16.0))
	var row_h: float = 42.0
	var desired_h: float = 34.0 + float(_matches.size()) * (row_h + 3.0) + 12.0
	var top_safe: float = float(CommonStyle.get_top_safe_inset_ui(self)) + 8.0
	var avail_above: float = maxf(120.0, ar.position.y - top_safe - 8.0)
	var max_h: float = minf(minf(300.0, vp.y * 0.48), avail_above)
	var final_h: float = clampf(desired_h, 68.0, maxf(68.0, max_h))
	var px: float = clampf(ar.position.x, 8.0, maxf(8.0, vp.x - w - 8.0))
	var py: float = maxf(top_safe, ar.position.y - final_h - 6.0)
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	position = Vector2(roundf(px), roundf(py))
	size = Vector2(roundf(w), roundf(final_h))
	pivot_offset = Vector2(size.x * 0.5, size.y)

func _rebuild_rows() -> void:
	if _list_vbox == null or not is_instance_valid(_list_vbox):
		return
	for c in _list_vbox.get_children():
		c.queue_free()
	_row_buttons.clear()
	var pal: Dictionary = ThemeManager.get_palette()
	var main_f: int = CommonStyle.ui_font_size(-1, 13)
	var sub_f: int = CommonStyle.ui_font_size(-3, 11)
	var is_mobile: bool = OS.has_feature("android") or OS.has_feature("ios")
	if _header_lbl != null and is_instance_valid(_header_lbl):
		_header_lbl.text = "Нажмите на команду для выполнения" if is_mobile else "Команды (%d) · ↑↓ выбор · Enter выполнить · Tab вставить" % _matches.size()

	for i in range(_matches.size()):
		var item: Dictionary = _matches[i] as Dictionary
		var is_custom: bool = not bool(item.get("builtin", true))
		var in_term: bool = bool(item.get("run_in_terminal", false))
		var cmd_name: String = str(item.get("name", ""))
		var arg_hint: String = str(item.get("arg_hint", ""))
		var icon: String = str(item.get("icon", "⚡"))
		var desc: String = str(item.get("description", ""))

		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 40)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var idx_copy: int = i
		btn.pressed.connect(func():
			_selected_index = idx_copy
			accept_selected(true)
		)
		btn.mouse_entered.connect(func():
			if _selected_index != idx_copy:
				_selected_index = idx_copy
				_refresh_selection_visuals()
		)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		hbox.offset_left = 10
		hbox.offset_right = -10
		hbox.offset_top = 4
		hbox.offset_bottom = -4
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 8)
		btn.add_child(hbox)

		var cmd_lbl: Label = Label.new()
		cmd_lbl.text = "%s /%s%s" % [icon, cmd_name, (" " + arg_hint) if arg_hint != "" else ""]
		cmd_lbl.add_theme_font_size_override("font_size", main_f)
		cmd_lbl.add_theme_color_override("font_color", pal["accent"] if not is_custom else (Color("#f59e0b") if in_term else Color("#22c55e")))
		cmd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cmd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(cmd_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = desc
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_lbl.clip_text = true
		desc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		desc_lbl.add_theme_font_size_override("font_size", sub_f)
		desc_lbl.add_theme_color_override("font_color", pal["text_muted"])
		desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(desc_lbl)

		var tag_lbl: Label = Label.new()
		var agent_mark: String = " 🤖" if bool(item.get("allow_agent", false)) else ""
		if is_custom:
			tag_lbl.text = ("Терминал" if in_term else "Shell") + agent_mark
			tag_lbl.add_theme_color_override("font_color", Color("#f59e0b") if in_term else Color("#22c55e"))
		else:
			tag_lbl.text = str(item.get("category", "Встроенная")) + agent_mark
			tag_lbl.add_theme_color_override("font_color", pal["text_muted"])
		tag_lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-4, 10))
		tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(tag_lbl)

		_list_vbox.add_child(btn)
		_row_buttons.append(btn)
	_refresh_selection_visuals()

func _refresh_selection_visuals() -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var acc: Color = pal["accent"]
	var sel_bg: Color = Color(acc.r, acc.g, acc.b, 0.18 if ThemeManager.is_dark() else 0.13)
	var sel_border: Color = Color(acc.r, acc.g, acc.b, 0.55)
	var idle_bg: Color = Color(0, 0, 0, 0)
	var hov_bg: Color = Color(acc.r, acc.g, acc.b, 0.10)
	for i in range(_row_buttons.size()):
		var b: Button = _row_buttons[i] as Button
		if b == null or not is_instance_valid(b):
			continue
		var is_sel: bool = (i == _selected_index)
		var sb_norm: StyleBoxFlat = CommonStyle.make_flat_stylebox(sel_bg if is_sel else idle_bg, sel_border if is_sel else Color(0, 0, 0, 0), 1 if is_sel else 0, 8, 4, 4)
		var sb_hov: StyleBoxFlat = CommonStyle.make_flat_stylebox(sel_bg if is_sel else hov_bg, sel_border if is_sel else Color(0, 0, 0, 0), 1 if is_sel else 0, 8, 4, 4)
		b.add_theme_stylebox_override("normal", sb_norm)
		b.add_theme_stylebox_override("hover", sb_hov)
		b.add_theme_stylebox_override("pressed", sb_hov)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _ensure_selected_visible() -> void:
	if _scroll == null or not is_instance_valid(_scroll):
		return
	if _selected_index < 0 or _selected_index >= _row_buttons.size():
		return
	var btn: Button = _row_buttons[_selected_index] as Button
	if btn != null and is_instance_valid(btn):
		_scroll.ensure_control_visible(btn)

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if CommonStyle.is_press_event(event):
		var pos: Vector2 = CommonStyle.get_event_global_pos(event)
		var in_popup: bool = get_global_rect().has_point(pos)
		var in_anchor: bool = _anchor_control != null and is_instance_valid(_anchor_control) and _anchor_control.get_global_rect().has_point(pos)
		if not in_popup and not in_anchor:
			close()

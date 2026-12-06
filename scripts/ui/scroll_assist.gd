class_name ScrollAssist
extends Node

var host: Control
var ui: Dictionary = {}

# Desktop MMB autoscroll state
var _mmb_scrolling: bool = false
var _mmb_origin: Vector2 = Vector2.ZERO
var _mmb_scroll_accum: float = 0.0
var _mmb_target: Control = null
var _mmb_indicator: PanelContainer = null

# Mobile touch swipe + kinetic inertia state
var _touch_active: bool = false
var _touch_index: int = -1
var _touch_dragging: bool = false
var _touch_start_pos: Vector2 = Vector2.ZERO
var _touch_last_pos: Vector2 = Vector2.ZERO
var _touch_target: Control = null
var _touch_velocity_y: float = 0.0
var _inertia_target: Control = null

# Mobile long-tap text selection mode + floating Android-style context bar
var _long_press_tracking: bool = false
var _long_press_elapsed: float = 0.0
var _long_press_start_pos: Vector2 = Vector2.ZERO
var _long_press_target: Control = null
var _selection_mode: bool = false
var _selection_control: Control = null
var _sel_restored_rtl: RichTextLabel = null
var _sel_had_nonempty: bool = false
var _sel_pointer_down: bool = false
var _sel_grace_timer: float = 0.0
var _sel_anchor_pos: Vector2 = Vector2.ZERO
var _sel_menu_bar: PanelContainer = null
var _sel_menu_row: HBoxContainer = null
var _sel_btn_copy: Button = null
var _sel_btn_cut: Button = null
var _sel_btn_paste: Button = null
var _sel_btn_all: Button = null

# Floating quick-scroll handle ("ярлычок" быстрой прокрутки — работает и в ScrollContainer, и в TextEdit!)
var _thumb_handle: PanelContainer = null
var _thumb_label: Label = null
var _thumb_target: Control = null
var _thumb_visible_timer: float = 0.0
var _thumb_dragging: bool = false
var _thumb_touch_index: int = -1
var _thumb_drag_offset_y: float = 0.0
var _hooked_scrollbars: Dictionary = {}
var _tree_hooked: bool = false
var _last_tooltip_ctrl: Control = null
var _last_tooltip_vp_w: float = 0.0

const TOUCH_DEADZONE_PX: float = 10.0
const INERTIA_FRICTION: float = 6.5
const THUMB_WIDTH: float = 30.0
const THUMB_HEIGHT: float = 54.0
const THUMB_IDLE_HIDE_SEC: float = 2.6
const THUMB_FADE_SEC: float = 0.45
const LONG_PRESS_SEC: float = 0.42
const LONG_PRESS_MOVE_LIMIT_PX: float = 14.0

func setup(p_host: Control, p_ui: Dictionary) -> void:
	host = p_host
	ui = p_ui
	_setup_mmb_indicator()
	_setup_thumb_handle()
	_setup_selection_menu()
	_hook_known_scroll_containers()
	if not _tree_hooked and host != null and host.get_tree() != null:
		_tree_hooked = true
		host.get_tree().node_added.connect(_on_tree_node_added)

func _setup_mmb_indicator() -> void:
	if host == null or _mmb_indicator != null:
		return
	_mmb_indicator = PanelContainer.new()
	_mmb_indicator.visible = false
	_mmb_indicator.top_level = true
	_mmb_indicator.z_index = 200
	_mmb_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.20, 0.88)
	sb.border_color = Color("#38BDF8")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	_mmb_indicator.add_theme_stylebox_override("panel", sb)
	var lbl: Label = Label.new()
	lbl.text = "⇅"
	lbl.add_theme_color_override("font_color", Color("#38BDF8"))
	lbl.add_theme_font_size_override("font_size", 14)
	_mmb_indicator.add_child(lbl)
	host.add_child(_mmb_indicator)

func _setup_thumb_handle() -> void:
	if host == null or _thumb_handle != null:
		return
	_thumb_handle = PanelContainer.new()
	_thumb_handle.visible = false
	_thumb_handle.top_level = true
	_thumb_handle.z_index = 240
	_thumb_handle.custom_minimum_size = Vector2(THUMB_WIDTH, THUMB_HEIGHT)
	_thumb_handle.size = Vector2(THUMB_WIDTH, THUMB_HEIGHT)
	_thumb_handle.mouse_filter = Control.MOUSE_FILTER_STOP
	_thumb_handle.mouse_default_cursor_shape = Control.CURSOR_VSIZE
	_apply_thumb_style(false)

	_thumb_label = Label.new()
	_thumb_label.text = "⇅"
	_thumb_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_thumb_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_thumb_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_thumb_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_thumb_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thumb_label.add_theme_font_size_override("font_size", 15)
	_thumb_handle.add_child(_thumb_label)
	_thumb_handle.gui_input.connect(_on_thumb_gui_input)
	host.add_child(_thumb_handle)

func _setup_selection_menu() -> void:
	if host == null or _sel_menu_bar != null:
		return
	_sel_menu_bar = PanelContainer.new()
	_sel_menu_bar.visible = false
	_sel_menu_bar.top_level = true
	_sel_menu_bar.z_index = 270
	_sel_menu_bar.mouse_filter = Control.MOUSE_FILTER_STOP

	_sel_menu_row = HBoxContainer.new()
	_sel_menu_row.add_theme_constant_override("separation", 4)
	_sel_menu_bar.add_child(_sel_menu_row)

	_sel_btn_copy = _make_sel_menu_btn("Копировать", _on_sel_copy_pressed)
	_sel_btn_cut = _make_sel_menu_btn("Вырезать", _on_sel_cut_pressed)
	_sel_btn_paste = _make_sel_menu_btn("Вставить", _on_sel_paste_pressed)
	_sel_btn_all = _make_sel_menu_btn("Выделить всё", _on_sel_all_pressed)

	_sel_menu_row.add_child(_sel_btn_copy)
	_sel_menu_row.add_child(_sel_btn_cut)
	_sel_menu_row.add_child(_sel_btn_paste)
	_sel_menu_row.add_child(_sel_btn_all)

	_apply_selection_menu_style()
	host.add_child(_sel_menu_bar)

func _make_sel_menu_btn(label_text: String, cb: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 34)
	btn.pressed.connect(cb)
	return btn

func _apply_selection_menu_style() -> void:
	if _sel_menu_bar == null:
		return
	var p: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(
		p.get("bg_panel", Color("#141b26")), p["accent"], 1, 14, 8, 5, 10, 0.34 if dark else 0.16
	)
	_sel_menu_bar.add_theme_stylebox_override("panel", sb)
	for btn in [_sel_btn_copy, _sel_btn_cut, _sel_btn_paste, _sel_btn_all]:
		if btn != null:
			var b_norm: StyleBoxFlat = CommonStyle.make_flat_stylebox(
				Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 10, 10, 4
			)
			var b_hov: StyleBoxFlat = CommonStyle.make_flat_stylebox(
				p["bg_subtle"], p["border"], 1, 10, 10, 4
			)
			btn.add_theme_stylebox_override("normal", b_norm)
			btn.add_theme_stylebox_override("hover", b_hov)
			btn.add_theme_stylebox_override("pressed", b_hov)
			btn.add_theme_color_override("font_color", p["text"])
			btn.add_theme_color_override("font_hover_color", p["accent"])
			btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())

func _is_editable_control(ctrl: Control) -> bool:
	if ctrl == null or not is_instance_valid(ctrl):
		return false
	if ctrl is TextEdit:
		return (ctrl as TextEdit).editable
	if ctrl is LineEdit:
		return (ctrl as LineEdit).editable
	return false

func _control_has_selection(ctrl: Control) -> bool:
	if ctrl == null or not is_instance_valid(ctrl):
		return false
	if ctrl is RichTextLabel:
		return not (ctrl as RichTextLabel).get_selected_text().is_empty()
	if ctrl is TextEdit:
		return (ctrl as TextEdit).has_selection()
	if ctrl is LineEdit:
		return (ctrl as LineEdit).has_selection()
	return false

func _control_has_text(ctrl: Control) -> bool:
	if ctrl == null or not is_instance_valid(ctrl):
		return false
	if ctrl is RichTextLabel:
		return not (ctrl as RichTextLabel).get_parsed_text().is_empty()
	if ctrl is TextEdit:
		return not (ctrl as TextEdit).text.is_empty()
	if ctrl is LineEdit:
		return not (ctrl as LineEdit).text.is_empty()
	return false

func _get_selected_text_of(ctrl: Control) -> String:
	if ctrl == null or not is_instance_valid(ctrl):
		return ""
	if ctrl is RichTextLabel:
		return (ctrl as RichTextLabel).get_selected_text()
	if ctrl is TextEdit:
		return (ctrl as TextEdit).get_selected_text()
	if ctrl is LineEdit:
		return (ctrl as LineEdit).get_selected_text()
	return ""

func _deselect_control(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if ctrl is RichTextLabel:
		(ctrl as RichTextLabel).deselect()
	elif ctrl is TextEdit:
		(ctrl as TextEdit).deselect()
	elif ctrl is LineEdit:
		(ctrl as LineEdit).deselect()

func _find_selectable_text_control(node: Node, pos: Vector2) -> Control:
	if node == null or not is_instance_valid(node):
		return null
	if node == _sel_menu_bar or node == _thumb_handle or node == _mmb_indicator:
		return null
	if node is CanvasItem and not (node as CanvasItem).visible:
		return null
	for i in range(node.get_child_count() - 1, -1, -1):
		var found: Control = _find_selectable_text_control(node.get_child(i), pos)
		if found != null:
			return found
	if node is RichTextLabel:
		var rtl: RichTextLabel = node as RichTextLabel
		if rtl.is_visible_in_tree() and rtl.get_global_rect().has_point(pos) and not rtl.get_parsed_text().strip_edges().is_empty():
			return rtl
	elif node is TextEdit:
		var te: TextEdit = node as TextEdit
		if te.is_visible_in_tree() and te.get_global_rect().has_point(pos) and te.selecting_enabled:
			return te
	elif node is LineEdit:
		var le: LineEdit = node as LineEdit
		if le.is_visible_in_tree() and le.get_global_rect().has_point(pos) and le.selecting_enabled:
			return le
	return null

func _is_word_char(ch: String) -> bool:
	if ch.is_empty():
		return false
	var code: int = ch.unicode_at(0)
	if (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code == 95:
		return true
	if (code >= 0x0400 and code <= 0x04FF) or code == 0x0401 or code == 0x0451:
		return true
	return false

func _select_word_in_text_edit(te: TextEdit, global_pos: Vector2) -> void:
	var local_pos: Vector2 = global_pos - te.global_position
	var lc: Vector2i = te.get_line_column_at_pos(Vector2i(int(local_pos.x), int(local_pos.y)))
	var line_idx: int = clampi(lc.y, 0, maxi(0, te.get_line_count() - 1))
	var line_str: String = te.get_line(line_idx)
	if line_str.is_empty():
		return
	var col: int = clampi(lc.x, 0, maxi(0, line_str.length() - 1))
	var start_c: int = col
	var end_c: int = col
	while start_c > 0 and _is_word_char(line_str.substr(start_c - 1, 1)):
		start_c -= 1
	while end_c < line_str.length() and _is_word_char(line_str.substr(end_c, 1)):
		end_c += 1
	if end_c == start_c:
		end_c = mini(line_str.length(), start_c + 1)
	te.select(line_idx, start_c, line_idx, end_c)
	te.set_caret_line(line_idx)
	te.set_caret_column(end_c)

func _select_word_in_line_edit(le: LineEdit, _global_pos: Vector2) -> void:
	var txt: String = le.text
	if txt.is_empty():
		return
	var col: int = clampi(le.caret_column, 0, maxi(0, txt.length() - 1))
	var start_c: int = col
	var end_c: int = col
	while start_c > 0 and _is_word_char(txt.substr(start_c - 1, 1)):
		start_c -= 1
	while end_c < txt.length() and _is_word_char(txt.substr(end_c, 1)):
		end_c += 1
	if end_c == start_c:
		le.select_all()
	else:
		le.select(start_c, end_c)
		le.caret_column = end_c

func _enter_selection_mode(ctrl: Control, global_pos: Vector2) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if _selection_mode and _selection_control != ctrl:
		_exit_selection_mode()
	_selection_mode = true
	_selection_control = ctrl
	_sel_had_nonempty = false
	_sel_grace_timer = 0.45
	_sel_anchor_pos = global_pos
	_touch_active = false
	_touch_dragging = false
	_touch_target = null
	_inertia_target = null
	_long_press_tracking = false

	if OS.has_feature("android") or OS.has_feature("ios"):
		Input.vibrate_handheld(22)

	if ctrl is RichTextLabel:
		var rtl: RichTextLabel = ctrl as RichTextLabel
		if not rtl.selection_enabled:
			rtl.selection_enabled = true
			_sel_restored_rtl = rtl
		rtl.context_menu_enabled = true
		# Синтетический двойной тап выделяет слово прямо под пальцем нативно в RichTextLabel
		var down_ev: InputEventMouseButton = InputEventMouseButton.new()
		down_ev.button_index = MOUSE_BUTTON_LEFT
		down_ev.pressed = true
		down_ev.double_click = true
		down_ev.position = global_pos
		down_ev.global_position = global_pos
		Input.parse_input_event(down_ev)
		var up_ev: InputEventMouseButton = InputEventMouseButton.new()
		up_ev.button_index = MOUSE_BUTTON_LEFT
		up_ev.pressed = false
		up_ev.position = global_pos
		up_ev.global_position = global_pos
		Input.parse_input_event(up_ev)
	elif ctrl is TextEdit:
		var te: TextEdit = ctrl as TextEdit
		te.grab_focus()
		_select_word_in_text_edit(te, global_pos)
	elif ctrl is LineEdit:
		var le: LineEdit = ctrl as LineEdit
		le.grab_focus()
		_select_word_in_line_edit(le, global_pos)

	call_deferred("_refresh_selection_menu")

func _refresh_selection_menu() -> void:
	if _sel_menu_bar == null:
		return
	if not _selection_mode or _selection_control == null or not is_instance_valid(_selection_control):
		_sel_menu_bar.visible = false
		return
	var has_sel: bool = _control_has_selection(_selection_control)
	if has_sel:
		_sel_had_nonempty = true
	var editable: bool = _is_editable_control(_selection_control)
	var has_clip: bool = not DisplayServer.clipboard_get().is_empty()
	var has_txt: bool = _control_has_text(_selection_control)

	if not has_sel and not (editable and has_clip):
		if _sel_had_nonempty or _sel_grace_timer <= 0.0:
			_exit_selection_mode()
			return
		_sel_menu_bar.visible = false
		return

	_apply_selection_menu_style()
	_sel_btn_copy.visible = has_sel
	_sel_btn_cut.visible = has_sel and editable
	_sel_btn_paste.visible = editable and has_clip
	_sel_btn_all.visible = has_txt

	_sel_menu_bar.visible = true
	_sel_menu_bar.reset_size()
	var m_sz: Vector2 = _sel_menu_bar.get_combined_minimum_size()
	_sel_menu_bar.size = m_sz
	var vp: Vector2 = host.get_viewport_rect().size
	var mx: float = clampf(_sel_anchor_pos.x - m_sz.x * 0.5, 8.0, maxf(8.0, vp.x - m_sz.x - 8.0))
	var my: float = _sel_anchor_pos.y - m_sz.y - 26.0
	if my < 10.0:
		my = minf(vp.y - m_sz.y - 10.0, _sel_anchor_pos.y + 28.0)
	_sel_menu_bar.position = Vector2(mx, maxf(8.0, my))

func _exit_selection_mode() -> void:
	if _sel_restored_rtl != null and is_instance_valid(_sel_restored_rtl):
		_sel_restored_rtl.deselect()
		if OS.has_feature("android") or OS.has_feature("ios"):
			_sel_restored_rtl.selection_enabled = false
	_sel_restored_rtl = null
	_selection_mode = false
	_selection_control = null
	_sel_had_nonempty = false
	_sel_pointer_down = false
	_sel_grace_timer = 0.0
	if _sel_menu_bar != null:
		_sel_menu_bar.visible = false

func _check_exit_selection_mode() -> void:
	if not _selection_mode:
		return
	if _selection_control == null or not is_instance_valid(_selection_control) or not _selection_control.is_visible_in_tree():
		_exit_selection_mode()
		return
	var has_sel: bool = _control_has_selection(_selection_control)
	if has_sel:
		_sel_had_nonempty = true
		_refresh_selection_menu()
	else:
		if _sel_had_nonempty or not _is_editable_control(_selection_control):
			_exit_selection_mode()
		else:
			_refresh_selection_menu()

func _on_sel_copy_pressed() -> void:
	if _selection_control == null or not is_instance_valid(_selection_control):
		_exit_selection_mode()
		return
	var txt: String = _get_selected_text_of(_selection_control)
	if not txt.is_empty():
		DisplayServer.clipboard_set(txt)
		if host != null and host.has_method("show_toast"):
			host.call("show_toast", "📋 Текст скопирован")
	_deselect_control(_selection_control)
	_exit_selection_mode()

func _on_sel_cut_pressed() -> void:
	if _selection_control == null or not is_instance_valid(_selection_control):
		_exit_selection_mode()
		return
	var txt: String = _get_selected_text_of(_selection_control)
	if not txt.is_empty():
		DisplayServer.clipboard_set(txt)
		if _selection_control is TextEdit:
			(_selection_control as TextEdit).delete_selection()
		elif _selection_control is LineEdit:
			var le: LineEdit = _selection_control as LineEdit
			le.delete_text(le.get_selection_from_column(), le.get_selection_to_column())
		if host != null and host.has_method("show_toast"):
			host.call("show_toast", "✂️ Вырезано в буфер")
	_deselect_control(_selection_control)
	_exit_selection_mode()

func _on_sel_paste_pressed() -> void:
	if _selection_control == null or not is_instance_valid(_selection_control):
		_exit_selection_mode()
		return
	var clip: String = DisplayServer.clipboard_get()
	if not clip.is_empty():
		if _selection_control is TextEdit:
			var te: TextEdit = _selection_control as TextEdit
			if te.has_selection():
				te.delete_selection()
			te.insert_text_at_caret(clip)
		elif _selection_control is LineEdit:
			var le: LineEdit = _selection_control as LineEdit
			if le.has_selection():
				le.delete_text(le.get_selection_from_column(), le.get_selection_to_column())
			le.insert_text_at_caret(clip)
	_deselect_control(_selection_control)
	_exit_selection_mode()

func _on_sel_all_pressed() -> void:
	if _selection_control == null or not is_instance_valid(_selection_control):
		_exit_selection_mode()
		return
	if _selection_control is RichTextLabel:
		(_selection_control as RichTextLabel).select_all()
	elif _selection_control is TextEdit:
		(_selection_control as TextEdit).select_all()
	elif _selection_control is LineEdit:
		(_selection_control as LineEdit).select_all()
	_sel_had_nonempty = true
	call_deferred("_refresh_selection_menu")

func _apply_thumb_style(active: bool) -> void:
	if _thumb_handle == null:
		return
	var p: Dictionary = ThemeManager.get_palette()
	var accent: Color = p["accent"]
	var dark: bool = ThemeManager.is_dark()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(accent.r, accent.g, accent.b, 0.94) if active else (Color(0.11, 0.16, 0.24, 0.90) if dark else Color(1.0, 1.0, 1.0, 0.94))
	sb.border_color = accent if active else Color(accent.r, accent.g, accent.b, 0.72)
	sb.set_border_width_all(2 if active else 1)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.26 if dark else 0.14)
	sb.shadow_size = 5
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	_thumb_handle.add_theme_stylebox_override("panel", sb)
	if _thumb_label != null:
		_thumb_label.add_theme_color_override("font_color", Color("#FFFFFF") if active else accent)

func _hook_known_scroll_containers() -> void:
	if host == null:
		return
	for k in ["messages_scroll", "choices_scroll", "welcome_scroll"]:
		if ui.has(k) and ui[k] is ScrollContainer:
			_hook_scroll_container(ui[k] as ScrollContainer)
	_hook_tree_scroll_containers(host)

func _on_tree_node_added(node: Node) -> void:
	if node is ScrollContainer:
		_hook_scroll_container(node as ScrollContainer)
	elif node is TextEdit:
		_hook_text_edit(node as TextEdit)

func _hook_tree_scroll_containers(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if ui.has("messages_list") and node == ui["messages_list"]:
		return
	if node is ScrollContainer:
		_hook_scroll_container(node as ScrollContainer)
	elif node is TextEdit:
		_hook_text_edit(node as TextEdit)
	for child in node.get_children():
		_hook_tree_scroll_containers(child)

func _update_hovered_tooltip_wrapping() -> void:
	if host == null or not is_instance_valid(host):
		return
	var vp: Viewport = host.get_viewport()
	if vp == null:
		return
	var hov: Control = vp.gui_get_hovered_control()
	var vp_w: float = vp.get_visible_rect().size.x
	if hov == null or not is_instance_valid(hov):
		_last_tooltip_ctrl = null
		return
	if is_instance_valid(_last_tooltip_ctrl) and hov == _last_tooltip_ctrl and absf(vp_w - _last_tooltip_vp_w) < 8.0 and (hov.tooltip_text == "" or str(hov.get_meta("_wrapped_tooltip", "")) == hov.tooltip_text):
		return
	_last_tooltip_ctrl = hov
	_last_tooltip_vp_w = vp_w
	var cur_tip: String = hov.tooltip_text
	if cur_tip == "":
		return
	var raw_tip: String = cur_tip
	if hov.has_meta("_raw_tooltip") and hov.has_meta("_wrapped_tooltip") and str(hov.get_meta("_wrapped_tooltip")) == cur_tip:
		raw_tip = str(hov.get_meta("_raw_tooltip"))
	else:
		hov.set_meta("_raw_tooltip", raw_tip)
	var max_w: float = clampf(minf(vp_w - 32.0, maxf(260.0, vp_w * 0.72)), 180.0, 520.0)
	var f_sz: int = CommonStyle.caption_font_size()
	var fnt: Font = host.get_theme_font("font", "TooltipLabel")
	if fnt == null:
		fnt = host.get_theme_default_font()
	var wrapped: String = CommonStyle.wrap_tooltip_to_width(raw_tip, fnt, f_sz, max_w)
	hov.set_meta("_wrapped_tooltip", wrapped)
	if hov.tooltip_text != wrapped:
		hov.tooltip_text = wrapped

func _hook_scroll_container(sc: ScrollContainer) -> void:
	if sc == null or not is_instance_valid(sc):
		return
	var sb: VScrollBar = sc.get_v_scroll_bar()
	if sb == null:
		return
	var iid: int = sb.get_instance_id()
	if _hooked_scrollbars.has(iid):
		return
	_hooked_scrollbars[iid] = true
	sb.value_changed.connect(_on_scrollbar_value_changed.bind(sc))

func _hook_text_edit(te: TextEdit) -> void:
	if te == null or not is_instance_valid(te):
		return
	var sb: VScrollBar = te.get_v_scroll_bar()
	if sb == null:
		return
	var iid: int = sb.get_instance_id()
	if _hooked_scrollbars.has(iid):
		return
	_hooked_scrollbars[iid] = true
	sb.value_changed.connect(_on_scrollbar_value_changed.bind(te))

func _get_target_v_scrollbar(target: Control) -> VScrollBar:
	if target == null or not is_instance_valid(target):
		return null
	if target is ScrollContainer:
		return (target as ScrollContainer).get_v_scroll_bar()
	if target is TextEdit:
		return (target as TextEdit).get_v_scroll_bar()
	return null

func _get_target_scroll_ratio(target: Control) -> float:
	var sb: VScrollBar = _get_target_v_scrollbar(target)
	if sb == null:
		return 0.0
	var max_v: float = maxf(0.001, sb.max_value - sb.page)
	if target is ScrollContainer:
		return clampf(float((target as ScrollContainer).scroll_vertical) / max_v, 0.0, 1.0)
	if target is TextEdit:
		return clampf(float((target as TextEdit).scroll_vertical) / max_v, 0.0, 1.0)
	return clampf(sb.value / max_v, 0.0, 1.0)

func _set_target_scroll_ratio(target: Control, ratio: float) -> void:
	var sb: VScrollBar = _get_target_v_scrollbar(target)
	if sb == null:
		return
	var r_clamped: float = clampf(ratio, 0.0, 1.0)
	var max_v: float = maxf(0.0, sb.max_value - sb.page)
	if target is ScrollContainer:
		(target as ScrollContainer).scroll_vertical = int(roundf(r_clamped * max_v))
	elif target is TextEdit:
		(target as TextEdit).scroll_vertical = r_clamped * max_v

func _on_scrollbar_value_changed(_val: float, target: Control) -> void:
	if target == null or not is_instance_valid(target) or not _is_scrollable(target):
		return
	_show_thumb_for(target)

func _show_thumb_for(target: Control) -> void:
	if _thumb_handle == null or target == null or not is_instance_valid(target) or not _is_scrollable(target):
		return
	_thumb_target = target
	_thumb_visible_timer = THUMB_IDLE_HIDE_SEC
	_thumb_handle.visible = true
	_thumb_handle.modulate = Color(1, 1, 1, 1)
	_apply_thumb_style(_thumb_dragging)
	_sync_thumb_position()

func _sync_thumb_position() -> void:
	if _thumb_handle == null or _thumb_target == null or not is_instance_valid(_thumb_target):
		return
	if not _is_scrollable(_thumb_target):
		_thumb_handle.visible = false
		return
	var ratio: float = _get_target_scroll_ratio(_thumb_target)
	var rect: Rect2 = _thumb_target.get_global_rect()
	var vp: Vector2 = host.get_viewport_rect().size
	var top_inset_pad: float = 6.0
	var bot_inset_pad: float = 6.0
	if _thumb_target == ui.get("messages_scroll", null):
		if ui.has("feed_top_spacer") and ui["feed_top_spacer"] is Control:
			top_inset_pad = maxf(6.0, (ui["feed_top_spacer"] as Control).custom_minimum_size.y + 4.0)
		if ui.has("feed_bottom_spacer") and ui["feed_bottom_spacer"] is Control:
			bot_inset_pad = maxf(6.0, (ui["feed_bottom_spacer"] as Control).custom_minimum_size.y + 4.0)
	var thumb_h: float = minf(THUMB_HEIGHT, maxf(30.0, rect.size.y * 0.42))
	var track_top: float = rect.position.y + top_inset_pad
	var track_bottom: float = maxf(track_top + 1.0, rect.position.y + rect.size.y - thumb_h - bot_inset_pad)
	var ty: float = lerpf(track_top, track_bottom, ratio)
	var tx: float = clampf(rect.position.x + rect.size.x - THUMB_WIDTH - 4.0, 4.0, maxf(4.0, vp.x - THUMB_WIDTH - 4.0))
	_thumb_handle.position = Vector2(tx, clampf(ty, 4.0, maxf(4.0, vp.y - thumb_h - 4.0)))
	_thumb_handle.size = Vector2(THUMB_WIDTH, thumb_h)

func _scrub_thumb_to_global_y(global_y: float) -> void:
	if _thumb_target == null or not is_instance_valid(_thumb_target):
		return
	var rect: Rect2 = _thumb_target.get_global_rect()
	var top_inset_pad: float = 6.0
	var bot_inset_pad: float = 6.0
	if _thumb_target == ui.get("messages_scroll", null):
		if ui.has("feed_top_spacer") and ui["feed_top_spacer"] is Control:
			top_inset_pad = maxf(6.0, (ui["feed_top_spacer"] as Control).custom_minimum_size.y + 4.0)
		if ui.has("feed_bottom_spacer") and ui["feed_bottom_spacer"] is Control:
			bot_inset_pad = maxf(6.0, (ui["feed_bottom_spacer"] as Control).custom_minimum_size.y + 4.0)
	var thumb_h: float = minf(THUMB_HEIGHT, maxf(30.0, rect.size.y * 0.42))
	var track_top: float = rect.position.y + top_inset_pad
	var track_bottom: float = maxf(track_top + 1.0, rect.position.y + rect.size.y - thumb_h - bot_inset_pad)
	var desired_top: float = clampf(global_y - _thumb_drag_offset_y, track_top, track_bottom)
	var ratio: float = clampf((desired_top - track_top) / maxf(1.0, track_bottom - track_top), 0.0, 1.0)
	_set_target_scroll_ratio(_thumb_target, ratio)
	_thumb_visible_timer = THUMB_IDLE_HIDE_SEC
	_sync_thumb_position()

func _on_thumb_gui_input(event: InputEvent) -> void:
	if _thumb_handle == null or not _thumb_handle.visible or _thumb_target == null or not is_instance_valid(_thumb_target):
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_thumb_dragging = true
				_thumb_touch_index = -1
				_inertia_target = null
				_thumb_drag_offset_y = mb.position.y
				_thumb_visible_timer = THUMB_IDLE_HIDE_SEC
				_apply_thumb_style(true)
				host.get_viewport().set_input_as_handled()
			elif _thumb_dragging:
				_thumb_dragging = false
				_apply_thumb_style(false)
				_thumb_visible_timer = THUMB_IDLE_HIDE_SEC
				host.get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _thumb_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_scrub_thumb_to_global_y(mm.global_position.y)
		host.get_viewport().set_input_as_handled()

func stop_mmb_scroll() -> void:
	_mmb_scrolling = false
	_mmb_target = null
	_mmb_scroll_accum = 0.0
	if _mmb_indicator != null:
		_mmb_indicator.visible = false

func _is_scrollable(target: Control) -> bool:
	if target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
		return false
	var sb: VScrollBar = _get_target_v_scrollbar(target)
	if sb == null:
		return false
	if target is TextEdit:
		return sb.max_value > sb.page + 0.15
	return sb.max_value > sb.page + 1.0

func _get_active_scroll_container() -> ScrollContainer:
	var candidates: Array[String] = ["messages_scroll", "choices_scroll", "welcome_scroll"]
	for k in candidates:
		if ui.has(k) and ui[k] is ScrollContainer:
			var sc: ScrollContainer = ui[k]
			if sc.is_visible_in_tree():
				return sc
	return null

func _is_point_over_feed_overlay(pos: Vector2) -> bool:
	for k in ["smart_bar_panel", "mobile_top_row", "bottom_dock_panel", "input_container", "choices_scroll"]:
		if ui.has(k) and ui[k] is Control:
			var ctrl: Control = ui[k] as Control
			if ctrl.is_visible_in_tree() and ctrl.get_global_rect().has_point(pos):
				return true
	return false

func _find_scroll_under_pos(node: Node, pos: Vector2) -> Control:
	if node == null or not is_instance_valid(node):
		return null
	if node is CanvasItem and not (node as CanvasItem).visible:
		return null
	var count: int = node.get_child_count()
	for i in range(count - 1, -1, -1):
		var found: Control = _find_scroll_under_pos(node.get_child(i), pos)
		if found != null:
			return found
	if node is TextEdit:
		var te: TextEdit = node as TextEdit
		if te.is_visible_in_tree() and te.get_global_rect().has_point(pos) and _is_scrollable(te):
			_hook_text_edit(te)
			return te
	if node is ScrollContainer:
		var sc: ScrollContainer = node as ScrollContainer
		if sc == ui.get("messages_scroll", null) and _is_point_over_feed_overlay(pos):
			return null
		if sc.is_visible_in_tree() and sc.get_global_rect().has_point(pos) and _is_scrollable(sc):
			_hook_scroll_container(sc)
			return sc
	return null

func _apply_scroll_delta(target: Control, dy_px: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var sb: VScrollBar = _get_target_v_scrollbar(target)
	if sb == null:
		return
	var max_v: float = maxf(0.0, sb.max_value - sb.page)
	if target is ScrollContainer:
		var sc: ScrollContainer = target as ScrollContainer
		sc.scroll_vertical = int(clampf(float(sc.scroll_vertical) + dy_px, 0.0, max_v))
	elif target is TextEdit:
		var te: TextEdit = target as TextEdit
		var lh: float = maxf(14.0, float(te.get_line_height()))
		te.scroll_vertical = clampf(te.scroll_vertical + (dy_px / lh), 0.0, max_v)
	_show_thumb_for(target)

func _input(event: InputEvent) -> void:
	if host == null:
		return

	# 0. Перетаскивание плавающего ярлычка быстрой прокрутки (тач и мышь поверх любых контролов)
	if _thumb_handle != null and _thumb_handle.visible:
		if event is InputEventScreenTouch:
			var t_ev: InputEventScreenTouch = event as InputEventScreenTouch
			var hit_rect: Rect2 = _thumb_handle.get_global_rect().grow(10.0)
			if t_ev.pressed and hit_rect.has_point(t_ev.position):
				_thumb_dragging = true
				_thumb_touch_index = t_ev.index
				_inertia_target = null
				_touch_active = false
				_long_press_tracking = false
				_thumb_drag_offset_y = clampf(t_ev.position.y - _thumb_handle.position.y, 0.0, THUMB_HEIGHT)
				_thumb_visible_timer = THUMB_IDLE_HIDE_SEC
				_apply_thumb_style(true)
				host.get_viewport().set_input_as_handled()
				return
			elif not t_ev.pressed and _thumb_dragging and t_ev.index == _thumb_touch_index:
				_thumb_dragging = false
				_thumb_touch_index = -1
				_apply_thumb_style(false)
				_thumb_visible_timer = THUMB_IDLE_HIDE_SEC
				host.get_viewport().set_input_as_handled()
				return
		elif event is InputEventScreenDrag and _thumb_dragging:
			var d_ev: InputEventScreenDrag = event as InputEventScreenDrag
			if d_ev.index == _thumb_touch_index:
				_scrub_thumb_to_global_y(d_ev.position.y)
				host.get_viewport().set_input_as_handled()
				return
		elif event is InputEventMouseMotion and _thumb_dragging and _thumb_touch_index == -1:
			var mm_ev: InputEventMouseMotion = event as InputEventMouseMotion
			_scrub_thumb_to_global_y(mm_ev.global_position.y)
			host.get_viewport().set_input_as_handled()
			return
		elif event is InputEventMouseButton and _thumb_dragging and _thumb_touch_index == -1:
			var mb_rel: InputEventMouseButton = event as InputEventMouseButton
			if mb_rel.button_index == MOUSE_BUTTON_LEFT and not mb_rel.pressed:
				_thumb_dragging = false
				_apply_thumb_style(false)
				_thumb_visible_timer = THUMB_IDLE_HIDE_SEC
				host.get_viewport().set_input_as_handled()
				return

	# 1. Мобильный тач: режим выделения текста по лонгтапу ИЛИ свайп-прокрутка
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		# Если активен режим выделения текста — пропускаем события выделения и меню без перехвата скроллом
		if _selection_mode:
			if _sel_menu_bar != null and _sel_menu_bar.visible and _sel_menu_bar.get_global_rect().grow(6.0).has_point(te.position):
				return
			if te.pressed:
				if _selection_control != null and is_instance_valid(_selection_control) and _selection_control.get_global_rect().has_point(te.position):
					_sel_pointer_down = true
					_sel_anchor_pos = te.position
					return
				# Тап вне выделенного блока — снимаем выделение и сразу возвращаемся в обычный режим скролла
				_deselect_control(_selection_control)
				_exit_selection_mode()
			else:
				_sel_pointer_down = false
				_sel_anchor_pos = te.position
				call_deferred("_check_exit_selection_mode")
				return

		if te.pressed:
			if not _touch_active:
				_touch_velocity_y = 0.0
				_inertia_target = null
				var sel_ctrl: Control = _find_selectable_text_control(host, te.position)
				if sel_ctrl != null:
					_long_press_tracking = true
					_long_press_elapsed = 0.0
					_long_press_start_pos = te.position
					_long_press_target = sel_ctrl
				else:
					_long_press_tracking = false
					_long_press_target = null
				var sc_t: Control = _find_scroll_under_pos(host, te.position)
				if sc_t != null:
					_touch_active = true
					_touch_index = te.index
					_touch_dragging = false
					_touch_start_pos = te.position
					_touch_last_pos = te.position
					_touch_target = sc_t
		elif te.index == _touch_index or _long_press_tracking:
			_long_press_tracking = false
			_long_press_target = null
			if te.index == _touch_index:
				var was_dragging: bool = _touch_dragging
				if _touch_dragging and _touch_target != null and absf(_touch_velocity_y) > 45.0:
					_inertia_target = _touch_target
				_touch_active = false
				_touch_index = -1
				_touch_dragging = false
				_touch_target = null
				if was_dragging:
					host.get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if _selection_mode:
			_sel_anchor_pos = sd.position
			return
		if _long_press_tracking and sd.position.distance_to(_long_press_start_pos) > LONG_PRESS_MOVE_LIMIT_PX:
			_long_press_tracking = false
			_long_press_target = null
		if _touch_active and sd.index == _touch_index and _touch_target != null and is_instance_valid(_touch_target):
			var total_delta: Vector2 = sd.position - _touch_start_pos
			if not _touch_dragging:
				if absf(total_delta.y) >= TOUCH_DEADZONE_PX and absf(total_delta.y) >= absf(total_delta.x) * 0.85:
					_touch_dragging = true
					_long_press_tracking = false
					_touch_last_pos = sd.position
				else:
					return
			var step_dy: float = sd.position.y - _touch_last_pos.y
			_touch_last_pos = sd.position
			_apply_scroll_delta(_touch_target, -step_dy)
			var vel_y: float = -sd.velocity.y
			if absf(vel_y) < 1.0:
				vel_y = -step_dy * 45.0
			_touch_velocity_y = lerpf(_touch_velocity_y, clampf(vel_y, -3200.0, 3200.0), 0.55)
			host.get_viewport().set_input_as_handled()
		return

	# 2. Колесо мыши + Десктопная прокрутка зажатием средней кнопки мыши (СКМ)
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var wheel_sc: Control = _find_scroll_under_pos(host, mb.position)
			if wheel_sc != null:
				_show_thumb_for(wheel_sc)
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				var target_sc: Control = _find_scroll_under_pos(host, mb.position)
				if target_sc == null:
					target_sc = _get_active_scroll_container()
				if target_sc != null and _is_scrollable(target_sc):
					_mmb_scrolling = true
					_mmb_origin = mb.position
					_mmb_target = target_sc
					_mmb_scroll_accum = 0.0
					if _mmb_indicator != null:
						_mmb_indicator.position = mb.position - Vector2(14, 14)
						_mmb_indicator.visible = true
					_show_thumb_for(target_sc)
					host.get_viewport().set_input_as_handled()
			elif _mmb_scrolling:
				stop_mmb_scroll()
				host.get_viewport().set_input_as_handled()
			return
		if _mmb_scrolling and mb.pressed:
			stop_mmb_scroll()

	# 3. Клавиши PageUp / PageDown / Escape на ПК
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and ke.keycode == KEY_ESCAPE:
			if _selection_mode:
				_deselect_control(_selection_control)
				_exit_selection_mode()
				host.get_viewport().set_input_as_handled()
				return
			if _mmb_scrolling:
				stop_mmb_scroll()
				host.get_viewport().set_input_as_handled()
				return
		if ke.pressed and (ke.keycode == KEY_PAGEUP or ke.keycode == KEY_PAGEDOWN):
			var focus_owner: Control = host.get_viewport().gui_get_focus_owner()
			if focus_owner is TextEdit or focus_owner is CodeEdit:
				var te_f: TextEdit = focus_owner as TextEdit
				if te_f.get_line_count() > 2:
					return
			var mpos: Vector2 = host.get_viewport().get_mouse_position()
			var sc: Control = _find_scroll_under_pos(host, mpos)
			if sc == null:
				sc = _get_active_scroll_container()
			if sc != null and _is_scrollable(sc):
				var step: float = maxf(180.0, sc.size.y * 0.82)
				var dir: float = -1.0 if ke.keycode == KEY_PAGEUP else 1.0
				_apply_scroll_delta(sc, dir * step)
				host.get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	# Автоматический перенос длинных всплывающих подсказок по ширине текущего окна
	_update_hovered_tooltip_wrapping()

	# Отслеживание долгого нажатия (лонгтап -> режим выделения текста на телефоне)
	if _long_press_tracking and not _touch_dragging:
		_long_press_elapsed += delta
		if _long_press_elapsed >= LONG_PRESS_SEC:
			var target_ctrl: Control = _long_press_target
			_long_press_tracking = false
			_long_press_target = null
			if target_ctrl != null and is_instance_valid(target_ctrl) and target_ctrl.is_visible_in_tree():
				_enter_selection_mode(target_ctrl, _long_press_start_pos)

	# Автовыход из режима выделения сразу как только ничего не выделено
	if _selection_mode:
		if _sel_grace_timer > 0.0:
			_sel_grace_timer = maxf(0.0, _sel_grace_timer - delta)
		if not _sel_pointer_down:
			if _selection_control == null or not is_instance_valid(_selection_control) or not _selection_control.is_visible_in_tree():
				_exit_selection_mode()
			elif _control_has_selection(_selection_control):
				_sel_had_nonempty = true
				if _sel_menu_bar != null and not _sel_menu_bar.visible:
					_refresh_selection_menu()
			elif _sel_grace_timer <= 0.0:
				if _sel_had_nonempty or not _is_editable_control(_selection_control):
					_exit_selection_mode()

	# Инерция после отпускания свайпа на мобильных
	if _inertia_target != null:
		if not is_instance_valid(_inertia_target) or not _is_scrollable(_inertia_target) or absf(_touch_velocity_y) < 18.0:
			_inertia_target = null
			_touch_velocity_y = 0.0
		else:
			_apply_scroll_delta(_inertia_target, _touch_velocity_y * delta)
			_touch_velocity_y *= exp(-INERTIA_FRICTION * delta)

	# Автопрокрутка при удержании СКМ
	if _mmb_scrolling:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) or _mmb_target == null or not is_instance_valid(_mmb_target):
			stop_mmb_scroll()
		else:
			var cur_pos: Vector2 = host.get_viewport().get_mouse_position()
			var dy: float = cur_pos.y - _mmb_origin.y
			if absf(dy) > 8.0:
				var eff: float = dy - signf(dy) * 8.0
				var speed: float = signf(eff) * (absf(eff) * 5.8 + pow(absf(eff), 1.45) * 0.14)
				_mmb_scroll_accum += speed * delta
				var whole: int = int(_mmb_scroll_accum)
				if whole != 0:
					_mmb_scroll_accum -= float(whole)
					_apply_scroll_delta(_mmb_target, float(whole))

	# Сопровождение и плавное исчезновение ярлычка быстрой прокрутки
	if _thumb_handle != null and _thumb_handle.visible:
		if _thumb_target == null or not is_instance_valid(_thumb_target) or not _is_scrollable(_thumb_target):
			_thumb_handle.visible = false
			_thumb_dragging = false
		else:
			_sync_thumb_position()
			if _thumb_dragging or _mmb_scrolling or _touch_dragging or _inertia_target != null:
				_thumb_visible_timer = THUMB_IDLE_HIDE_SEC
				_thumb_handle.modulate = Color(1, 1, 1, 1)
			else:
				_thumb_visible_timer -= delta
				if _thumb_visible_timer <= 0.0:
					_thumb_handle.visible = false
				elif _thumb_visible_timer < THUMB_FADE_SEC:
					_thumb_handle.modulate = Color(1, 1, 1, clampf(_thumb_visible_timer / THUMB_FADE_SEC, 0.0, 1.0))

class_name ScrollAssist
extends Node

var host: Control
var ui: Dictionary = {}

# Desktop MMB autoscroll state + horizontal code block drag-pan
var _mmb_scrolling: bool = false
var _mmb_locked: bool = false
var _mmb_press_time_ms: int = 0
var _mmb_moved_far: bool = false
var _mmb_origin: Vector2 = Vector2.ZERO
var _mmb_scroll_accum: float = 0.0
var _mmb_target: Control = null
var _mmb_indicator: PanelContainer = null
var _code_mmb_dragging: bool = false
var _code_mmb_start_mx: float = 0.0
var _code_mmb_start_x: float = 0.0
var _code_mmb_hstate: Dictionary = {}
var _code_mmb_set_fn: Callable = Callable()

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

# Sticky-шапка активного раскрытого сворачиваемого блока (код / мысли / инструмент)
var _sticky_bar: PanelContainer = null
var _sticky_title_btn: Button = null
var _sticky_copy_btn: Button = null
var _sticky_collapse_btn: Button = null
var _sticky_hscroll: HScrollBar = null
var _sticky_hscroll_syncing: bool = false
var _sticky_target_ctrl: Control = null
var _sticky_target_meta: Dictionary = {}
var _sticky_last_kind: String = ""
var _sticky_copied_until_ms: int = 0

# Плавающие кнопки навигации по ленте (фиксированные: вверх/вниз по сообщениям справа сверху, в конец + автопрокрутка справа снизу)
var _btn_step_up: Button = null
var _btn_step_down: Button = null
var _btn_jump_bottom: Button = null
var _nav_scroll_tween: Tween = null
var _nav_suppress_thumb: bool = false
var _suppress_thumb_until_ms: int = 0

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
	_setup_sticky_header()
	_setup_feed_nav_buttons()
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
	if node == _sel_menu_bar or node == _thumb_handle or node == _mmb_indicator or node == _sticky_bar or node == _btn_step_up or node == _btn_step_down or node == _btn_jump_bottom:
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
	elif node is Tree:
		_hook_tree(node as Tree)

func _hook_tree_scroll_containers(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if ui.has("messages_list") and node == ui["messages_list"]:
		return
	if node is ScrollContainer:
		_hook_scroll_container(node as ScrollContainer)
	elif node is TextEdit:
		_hook_text_edit(node as TextEdit)
	elif node is Tree:
		_hook_tree(node as Tree)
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

func _hook_rich_text_label(rtl: RichTextLabel) -> void:
	if rtl == null or not is_instance_valid(rtl):
		return
	var sb: VScrollBar = rtl.get_v_scroll_bar()
	if sb == null:
		return
	var iid: int = sb.get_instance_id()
	if _hooked_scrollbars.has(iid):
		return
	_hooked_scrollbars[iid] = true
	sb.value_changed.connect(_on_scrollbar_value_changed.bind(rtl))

func _find_tree_v_scrollbar(tr: Tree) -> VScrollBar:
	if tr == null or not is_instance_valid(tr):
		return null
	for ch in tr.get_children(true):
		if ch is VScrollBar:
			return ch as VScrollBar
	return null

func _hook_tree(tr: Tree) -> void:
	if tr == null or not is_instance_valid(tr):
		return
	var sb: VScrollBar = _find_tree_v_scrollbar(tr)
	if sb == null:
		return
	var iid: int = sb.get_instance_id()
	if _hooked_scrollbars.has(iid):
		return
	_hooked_scrollbars[iid] = true
	sb.value_changed.connect(_on_scrollbar_value_changed.bind(tr))

func _get_target_v_scrollbar(target: Control) -> VScrollBar:
	if target == null or not is_instance_valid(target):
		return null
	if target is ScrollContainer:
		return (target as ScrollContainer).get_v_scroll_bar()
	if target is TextEdit:
		return (target as TextEdit).get_v_scroll_bar()
	if target is Tree:
		return _find_tree_v_scrollbar(target as Tree)
	if target is RichTextLabel:
		var rtl: RichTextLabel = target as RichTextLabel
		if rtl.scroll_active and not rtl.fit_content:
			return rtl.get_v_scroll_bar()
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
		var sc_r: ScrollContainer = target as ScrollContainer
		var prev_rv: int = sc_r.scroll_vertical
		var next_rv: int = int(roundf(r_clamped * max_v))
		sc_r.scroll_vertical = next_rv
		if sc_r == ui.get("messages_scroll", null):
			NarrativeManager.notify_user_scroll(ui, next_rv < prev_rv or (max_v - float(next_rv)) > 40.0)
	elif target is TextEdit:
		(target as TextEdit).scroll_vertical = r_clamped * max_v
	elif target is Tree or target is RichTextLabel:
		sb.value = r_clamped * max_v
		if target is Tree:
			(target as Tree).queue_redraw()

func _on_scrollbar_value_changed(_val: float, target: Control) -> void:
	if target == null or not is_instance_valid(target) or not _is_scrollable(target):
		return
	if target == ui.get("messages_scroll", null) and (_nav_suppress_thumb or Time.get_ticks_msec() < _suppress_thumb_until_ms):
		return
	_show_thumb_for(target)

func _show_thumb_for(target: Control) -> void:
	if _thumb_handle == null or target == null or not is_instance_valid(target) or not _is_scrollable(target):
		return
	if target == ui.get("messages_scroll", null) and _has_blocking_overlay_open():
		return
	if not _thumb_dragging and target == ui.get("messages_scroll", null) and (_nav_suppress_thumb or Time.get_ticks_msec() < _suppress_thumb_until_ms):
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
	var right_reserve: float = 4.0
	if _thumb_target == ui.get("messages_scroll", null):
		if ui.has("feed_top_spacer") and ui["feed_top_spacer"] is Control:
			top_inset_pad = maxf(6.0, (ui["feed_top_spacer"] as Control).custom_minimum_size.y + 4.0)
		if ui.has("feed_bottom_spacer") and ui["feed_bottom_spacer"] is Control:
			bot_inset_pad = maxf(6.0, (ui["feed_bottom_spacer"] as Control).custom_minimum_size.y + 4.0)
		# В ленте ярлычок всегда располагается левее фиксированных кнопок навигации, чтобы они не скакали
		right_reserve = _get_feed_nav_btn_size() + _get_feed_nav_right_pad() + 8.0
	var thumb_h: float = minf(THUMB_HEIGHT, maxf(30.0, rect.size.y * 0.42))
	var track_top: float = rect.position.y + top_inset_pad
	var track_bottom: float = maxf(track_top + 1.0, rect.position.y + rect.size.y - thumb_h - bot_inset_pad)
	var ty: float = lerpf(track_top, track_bottom, ratio)
	var tx: float = clampf(rect.position.x + rect.size.x - THUMB_WIDTH - right_reserve, 4.0, maxf(4.0, vp.x - THUMB_WIDTH - 4.0))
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
	_mmb_locked = false
	_mmb_moved_far = false
	_mmb_target = null
	_mmb_scroll_accum = 0.0
	if _mmb_indicator != null:
		_mmb_indicator.visible = false

func cancel_inertia() -> void:
	_inertia_target = null
	_touch_velocity_y = 0.0
	_cancel_nav_scroll_tween()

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
	for k in ["smart_bar_panel", "mobile_top_row", "bottom_dock_panel", "input_container", "choices_scroll", "project_banner", "approval_banner"]:
		if ui.has(k) and ui[k] is Control:
			var ctrl: Control = ui[k] as Control
			if ctrl.is_visible_in_tree() and ctrl.get_global_rect().has_point(pos):
				return true
	return false

func _get_open_blocking_overlays() -> Array[Control]:
	var out: Array[Control] = []
	if host == null or not is_instance_valid(host):
		return out
	for prop_name in ["settings_drawer", "model_switcher", "status_controls_popup", "vendors_modal", "mcp_modal", "slash_commands_modal", "project_picker_modal", "image_viewer_modal"]:
		if prop_name in host:
			var v: Variant = host.get(prop_name)
			if v is Control and is_instance_valid(v):
				var ctrl: Control = v as Control
				var opened: bool = ctrl.visible
				if "is_open" in ctrl:
					opened = bool(ctrl.get("is_open")) and ctrl.visible
				if opened and ctrl.is_visible_in_tree():
					out.append(ctrl)
	return out

func _has_blocking_overlay_open() -> bool:
	return not _get_open_blocking_overlays().is_empty()

func _find_code_hpan_under_pos(node: Node, pos: Vector2) -> Dictionary:
	if node == null or not is_instance_valid(node):
		return {}
	if node == host and _has_blocking_overlay_open():
		return {}
	if node is CanvasItem and not (node as CanvasItem).visible:
		return {}
	var count: int = node.get_child_count()
	for i in range(count - 1, -1, -1):
		var found: Dictionary = _find_code_hpan_under_pos(node.get_child(i), pos)
		if not found.is_empty():
			return found
	if node is Control:
		var ctrl: Control = node as Control
		if ctrl.is_visible_in_tree() and ctrl.get_global_rect().has_point(pos) and ctrl.has_meta("_mw_code_hpan"):
			var hp_v: Variant = ctrl.get_meta("_mw_code_hpan")
			if hp_v is Dictionary:
				var hp: Dictionary = hp_v as Dictionary
				var hs_v: Variant = hp.get("hscroll_state", null)
				var fn_v: Variant = hp.get("set_scroll_x_fn", Callable())
				if hs_v is Dictionary and fn_v is Callable and (fn_v as Callable).is_valid():
					if float((hs_v as Dictionary).get("max_x", 0.0)) > 2.0:
						return hp
	return {}

func _find_scroll_under_pos(node: Node, pos: Vector2) -> Control:
	if node == null or not is_instance_valid(node):
		return null
	if node == host:
		var overlays: Array[Control] = _get_open_blocking_overlays()
		for oi in range(overlays.size() - 1, -1, -1):
			var ov: Control = overlays[oi]
			if ov.get_global_rect().has_point(pos):
				return _find_scroll_under_pos(ov, pos)
	if node is CanvasItem and not (node as CanvasItem).visible:
		return null
	var count: int = node.get_child_count()
	for i in range(count - 1, -1, -1):
		var found: Control = _find_scroll_under_pos(node.get_child(i), pos)
		if found != null:
			return found
	if node is Tree:
		var tr: Tree = node as Tree
		if tr.is_visible_in_tree() and tr.get_global_rect().has_point(pos):
			_hook_tree(tr)
			if _is_scrollable(tr):
				return tr
	if node is TextEdit:
		var te: TextEdit = node as TextEdit
		if te.is_visible_in_tree() and te.get_global_rect().has_point(pos) and _is_scrollable(te):
			_hook_text_edit(te)
			return te
	if node is RichTextLabel:
		var rtl: RichTextLabel = node as RichTextLabel
		if rtl.scroll_active and not rtl.fit_content and rtl.is_visible_in_tree() and rtl.get_global_rect().has_point(pos) and _is_scrollable(rtl):
			_hook_rich_text_label(rtl)
			return rtl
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
		var prev_dv: int = sc.scroll_vertical
		var next_dv: int = int(clampf(float(prev_dv) + dy_px, 0.0, max_v))
		sc.scroll_vertical = next_dv
		if sc == ui.get("messages_scroll", null):
			NarrativeManager.notify_user_scroll(ui, dy_px < -0.5 or next_dv < prev_dv or (max_v - float(next_dv)) > 40.0)
	elif target is TextEdit:
		var te: TextEdit = target as TextEdit
		var lh: float = maxf(14.0, float(te.get_line_height()))
		te.scroll_vertical = clampf(te.scroll_vertical + (dy_px / lh), 0.0, max_v)
	elif target is Tree or target is RichTextLabel:
		sb.value = clampf(sb.value + dy_px, 0.0, max_v)
		if target is Tree:
			(target as Tree).queue_redraw()
	_show_thumb_for(target)

func _input(event: InputEvent) -> void:
	if host == null:
		return

	var is_mobile_platform: bool = OS.has_feature("android") or OS.has_feature("ios")

	# 0. Перетаскивание плавающего ярлычка быстрой прокрутки (тач и мышь поверх любых контролов)
	if _thumb_handle != null and _thumb_handle.visible:
		if event is InputEventScreenTouch:
			var t_ev: InputEventScreenTouch = event as InputEventScreenTouch
			if not is_mobile_platform and t_ev.device == -1:
				return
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
			if not is_mobile_platform and d_ev.device == -1:
				return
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

	# 1. Мобильный тач: режим выделения текста по лонгтапу ИЛИ свайп-прокрутка (игнорируем эмуляцию мыши device == -1 на ПК!)
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if not is_mobile_platform and te.device == -1:
			return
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
			if _sticky_bar != null and _sticky_bar.visible and _sticky_bar.get_global_rect().grow(4.0).has_point(te.position):
				return
			for nb in [_btn_step_up, _btn_step_down, _btn_jump_bottom]:
				if nb != null and nb.visible and nb.get_global_rect().grow(4.0).has_point(te.position):
					return
			_nav_suppress_thumb = false
			_suppress_thumb_until_ms = 0
			_cancel_nav_scroll_tween()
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
		if not is_mobile_platform and sd.device == -1:
			return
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

	# 1.5. Горизонтальное панорамирование блока кода зажатой средней кнопкой мыши (СКМ)
	if event is InputEventMouseMotion and _code_mmb_dragging:
		var mm_c: InputEventMouseMotion = event as InputEventMouseMotion
		if _code_mmb_set_fn.is_valid():
			var dx_c: float = mm_c.position.x - _code_mmb_start_mx
			_code_mmb_set_fn.call(_code_mmb_start_x - dx_c)
		host.get_viewport().set_input_as_handled()
		return

	# 2. Колесо мыши + Десктопная прокрутка зажатием средней кнопки мыши (СКМ)
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_nav_suppress_thumb = false
			_suppress_thumb_until_ms = 0
			_cancel_nav_scroll_tween()
			var wheel_sc: Control = _find_scroll_under_pos(host, mb.position)
			if wheel_sc != null:
				if wheel_sc == ui.get("messages_scroll", null) and host != null and host.get_viewport() != null:
					var fo_w: Control = host.get_viewport().gui_get_focus_owner()
					if fo_w != null and fo_w is Tree:
						fo_w.release_focus()
				_show_thumb_for(wheel_sc)
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				if _mmb_scrolling:
					stop_mmb_scroll()
					host.get_viewport().set_input_as_handled()
					return
				var hpan: Dictionary = _find_code_hpan_under_pos(host, mb.position)
				if not hpan.is_empty():
					_code_mmb_dragging = true
					_code_mmb_start_mx = mb.position.x
					_code_mmb_hstate = hpan["hscroll_state"] as Dictionary
					_code_mmb_set_fn = hpan["set_scroll_x_fn"] as Callable
					_code_mmb_start_x = float(_code_mmb_hstate.get("scroll_x", 0.0))
					host.get_viewport().set_input_as_handled()
					return
				var target_sc: Control = _find_scroll_under_pos(host, mb.position)
				if target_sc == null and not _has_blocking_overlay_open() and not _is_point_over_feed_overlay(mb.position):
					target_sc = _get_active_scroll_container()
				if target_sc != null and _is_scrollable(target_sc):
					_mmb_scrolling = true
					_mmb_locked = false
					_mmb_press_time_ms = Time.get_ticks_msec()
					_mmb_moved_far = false
					_mmb_origin = mb.position
					_mmb_target = target_sc
					_mmb_scroll_accum = 0.0
					if _mmb_indicator != null:
						_mmb_indicator.position = mb.position - Vector2(14, 14)
						_mmb_indicator.visible = true
					_show_thumb_for(target_sc)
					host.get_viewport().set_input_as_handled()
			else:
				if _code_mmb_dragging:
					_code_mmb_dragging = false
					host.get_viewport().set_input_as_handled()
					return
				if _mmb_scrolling:
					var held_ms: int = Time.get_ticks_msec() - _mmb_press_time_ms
					var cur_mpos: Vector2 = host.get_viewport().get_mouse_position()
					if cur_mpos.distance_to(_mmb_origin) >= 8.0:
						_mmb_moved_far = true
					if not _mmb_moved_far and held_ms < 280:
						# Короткий клик СКМ — режим фиксации (как в браузерах ПК) до следующего клика/Esc
						_mmb_locked = true
					else:
						# Зажатие и удержание СКМ — остановка при отпускании
						stop_mmb_scroll()
					host.get_viewport().set_input_as_handled()
			return
		if _mmb_scrolling and mb.pressed and mb.button_index != MOUSE_BUTTON_WHEEL_UP and mb.button_index != MOUSE_BUTTON_WHEEL_DOWN:
			stop_mmb_scroll()
			host.get_viewport().set_input_as_handled()
			return

	# 3. Клавиши PageUp / PageDown / Escape на ПК
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and ke.keycode == KEY_ESCAPE:
			if _code_mmb_dragging:
				_code_mmb_dragging = false
				host.get_viewport().set_input_as_handled()
				return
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
			if sc == null and not _is_point_over_feed_overlay(mpos):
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

	# Автопрокрутка СКМ (клик-фиксация или удержание до отпускания)
	if _mmb_scrolling:
		if (not _mmb_locked and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)) or _mmb_target == null or not is_instance_valid(_mmb_target) or not _mmb_target.is_visible_in_tree():
			stop_mmb_scroll()
		else:
			var cur_pos: Vector2 = host.get_viewport().get_mouse_position()
			if not _mmb_locked and cur_pos.distance_to(_mmb_origin) >= 8.0:
				_mmb_moved_far = true
			var dy: float = cur_pos.y - _mmb_origin.y
			if absf(dy) > 8.0:
				var eff: float = dy - signf(dy) * 8.0
				var speed: float = signf(eff) * (absf(eff) * 5.8 + pow(absf(eff), 1.45) * 0.14)
				_mmb_scroll_accum += speed * delta
				var whole: int = int(_mmb_scroll_accum)
				if whole != 0:
					_mmb_scroll_accum -= float(whole)
					_apply_scroll_delta(_mmb_target, float(whole))

	if _code_mmb_dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		_code_mmb_dragging = false

	# Сопровождение и плавное исчезновение ярлычка быстрой прокрутки
	if _thumb_handle != null and _thumb_handle.visible:
		if _thumb_target == null or not is_instance_valid(_thumb_target) or not _is_scrollable(_thumb_target) or (_thumb_target == ui.get("messages_scroll", null) and _has_blocking_overlay_open()):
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

	# Sticky-шапка активного сворачиваемого блока и кнопки быстрой навигации ленты
	_update_sticky_header()
	_update_feed_nav_buttons()

func apply_theme() -> void:
	_apply_sticky_bar_style(_sticky_last_kind if _sticky_last_kind != "" else "code")
	_apply_feed_nav_style()

func _cancel_nav_scroll_tween() -> void:
	if _nav_scroll_tween != null and is_instance_valid(_nav_scroll_tween):
		_nav_scroll_tween.kill()
	_nav_scroll_tween = null

func _get_feed_scroll_container() -> ScrollContainer:
	if ui.is_empty() or not ui.has("messages_scroll"):
		return null
	var sc_v: Variant = ui["messages_scroll"]
	if not (sc_v is ScrollContainer) or not is_instance_valid(sc_v):
		return null
	var sc: ScrollContainer = sc_v as ScrollContainer
	if not sc.is_visible_in_tree():
		return null
	if ui.has("welcome_scroll") and ui["welcome_scroll"] is Control and is_instance_valid(ui["welcome_scroll"]):
		if (ui["welcome_scroll"] as Control).is_visible_in_tree():
			return null
	if ui.has("sandbox_panel") and ui["sandbox_panel"] is Control and is_instance_valid(ui["sandbox_panel"]):
		if (ui["sandbox_panel"] as Control).is_visible_in_tree():
			return null
	return sc

func _get_feed_viewport_bounds(sc: ScrollContainer) -> Vector2:
	var sc_r: Rect2 = sc.get_global_rect()
	var top_y: float = sc_r.position.y + 4.0
	var bottom_y: float = sc_r.end.y - 8.0
	if ui.has("smart_bar_panel") and ui["smart_bar_panel"] is Control and is_instance_valid(ui["smart_bar_panel"]):
		var sb_c: Control = ui["smart_bar_panel"] as Control
		if sb_c.is_visible_in_tree():
			var sb_r: Rect2 = sb_c.get_global_rect()
			if sb_r.size.y > 4.0:
				top_y = maxf(top_y, sb_r.end.y + 4.0)
	if ui.has("mobile_top_row") and ui["mobile_top_row"] is Control and is_instance_valid(ui["mobile_top_row"]):
		var mt_c: Control = ui["mobile_top_row"] as Control
		if mt_c.is_visible_in_tree():
			var mt_r: Rect2 = mt_c.get_global_rect()
			if mt_r.size.y > 4.0:
				top_y = maxf(top_y, mt_r.end.y + 4.0)
	if ui.has("bottom_dock_panel") and ui["bottom_dock_panel"] is Control and is_instance_valid(ui["bottom_dock_panel"]):
		var bd_c: Control = ui["bottom_dock_panel"] as Control
		if bd_c.is_visible_in_tree():
			var bd_r: Rect2 = bd_c.get_global_rect()
			if bd_r.size.y > 4.0:
				bottom_y = minf(bottom_y, bd_r.position.y - 8.0)
	for bot_k in ["choices_scroll", "project_banner", "approval_banner"]:
		if ui.has(bot_k) and ui[bot_k] is Control and is_instance_valid(ui[bot_k]):
			var bc_c: Control = ui[bot_k] as Control
			if bc_c.is_visible_in_tree():
				var bc_r: Rect2 = bc_c.get_global_rect()
				if bc_r.size.y > 4.0:
					bottom_y = minf(bottom_y, bc_r.position.y - 8.0)
	return Vector2(top_y, bottom_y)

func _setup_sticky_header() -> void:
	if host == null or _sticky_bar != null:
		return
	_sticky_bar = PanelContainer.new()
	_sticky_bar.visible = false
	_sticky_bar.top_level = true
	_sticky_bar.z_index = 42
	_sticky_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_sticky_bar.clip_contents = true

	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)

	_sticky_title_btn = Button.new()
	_sticky_title_btn.flat = true
	_sticky_title_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_sticky_title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sticky_title_btn.clip_text = true
	_sticky_title_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sticky_title_btn.focus_mode = Control.FOCUS_NONE
	_sticky_title_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_sticky_title_btn.tooltip_text = "Перейти к началу блока"
	_sticky_title_btn.pressed.connect(_on_sticky_title_pressed)
	row.add_child(_sticky_title_btn)

	_sticky_copy_btn = Button.new()
	_sticky_copy_btn.text = "📋 Копировать"
	_sticky_copy_btn.focus_mode = Control.FOCUS_NONE
	_sticky_copy_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_sticky_copy_btn.tooltip_text = "Копировать содержимое блока"
	_sticky_copy_btn.pressed.connect(_on_sticky_copy_pressed)
	row.add_child(_sticky_copy_btn)

	_sticky_collapse_btn = Button.new()
	_sticky_collapse_btn.text = "▲ Свернуть"
	_sticky_collapse_btn.focus_mode = Control.FOCUS_NONE
	_sticky_collapse_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_sticky_collapse_btn.tooltip_text = "Свернуть этот блок"
	_sticky_collapse_btn.pressed.connect(_on_sticky_collapse_pressed)
	row.add_child(_sticky_collapse_btn)

	var sticky_vbox: VBoxContainer = VBoxContainer.new()
	sticky_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sticky_vbox.add_theme_constant_override("separation", 4)
	sticky_vbox.add_child(row)

	_sticky_hscroll = HScrollBar.new()
	_sticky_hscroll.visible = false
	_sticky_hscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sticky_hscroll.custom_minimum_size = Vector2(0, 12)
	_sticky_hscroll.step = 1.0
	_sticky_hscroll.focus_mode = Control.FOCUS_NONE
	_sticky_hscroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_sticky_hscroll.tooltip_text = "Горизонтальная прокрутка кода (также можно двигать зажатой СКМ по коду)"
	_sticky_hscroll.value_changed.connect(_on_sticky_hscroll_changed)
	sticky_vbox.add_child(_sticky_hscroll)

	_sticky_bar.add_child(sticky_vbox)
	host.add_child(_sticky_bar)
	_apply_sticky_bar_style("code")

func _on_sticky_hscroll_changed(val: float) -> void:
	if _sticky_hscroll_syncing:
		return
	var fn_v: Variant = _sticky_target_meta.get("set_scroll_x_fn", Callable())
	if fn_v is Callable and (fn_v as Callable).is_valid():
		(fn_v as Callable).call(val)

func _apply_sticky_bar_style(kind: String = "code") -> void:
	if _sticky_bar == null or not is_instance_valid(_sticky_bar):
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var is_dark: bool = ThemeManager.is_dark()
	var accent: Color = pal["accent"]
	var border_col: Color = pal["border"]
	var bg_col: Color = pal["bg_subtle"] if is_dark else pal["bg_panel"]
	if kind == "thinking":
		border_col = Color(accent.r, accent.g, accent.b, 0.55)
		bg_col = Color(bg_col.r, bg_col.g, bg_col.b, 0.96)
	elif kind == "tool":
		border_col = Color(0.95, 0.68, 0.28, 0.62) if is_dark else Color(0.80, 0.50, 0.10, 0.55)
		bg_col = Color(bg_col.r, bg_col.g, bg_col.b, 0.96)
	else:
		border_col = Color(accent.r, accent.g, accent.b, 0.45)
		bg_col = Color(bg_col.r, bg_col.g, bg_col.b, 0.96)

	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.24 if is_dark else 0.12)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	_sticky_bar.add_theme_stylebox_override("panel", sb)

	var fs: int = maxi(12, CommonStyle.caption_font_size())
	if _sticky_title_btn != null:
		_sticky_title_btn.add_theme_font_size_override("font_size", fs)
		_sticky_title_btn.add_theme_color_override("font_color", pal["text"])
		_sticky_title_btn.add_theme_color_override("font_hover_color", accent)
	for b_act in [_sticky_copy_btn, _sticky_collapse_btn]:
		if b_act == null:
			continue
		b_act.add_theme_font_size_override("font_size", fs)
		var b_norm: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(pal["bg_canvas"].r, pal["bg_canvas"].g, pal["bg_canvas"].b, 0.65), pal["border"], 1, 6, 8, 3)
		var b_hov: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_hover"], accent, 1, 6, 8, 3)
		b_act.add_theme_stylebox_override("normal", b_norm)
		b_act.add_theme_stylebox_override("hover", b_hov)
		b_act.add_theme_stylebox_override("pressed", b_hov)
		b_act.add_theme_color_override("font_color", pal["text"])
		b_act.add_theme_color_override("font_hover_color", accent)
	if _sticky_hscroll != null and is_instance_valid(_sticky_hscroll):
		var tr_sb: StyleBoxFlat = StyleBoxFlat.new()
		tr_sb.bg_color = Color(pal["bg_canvas"].r, pal["bg_canvas"].g, pal["bg_canvas"].b, 0.55)
		tr_sb.set_corner_radius_all(5)
		tr_sb.content_margin_top = 4
		tr_sb.content_margin_bottom = 4
		var gr_sb: StyleBoxFlat = StyleBoxFlat.new()
		gr_sb.bg_color = Color(accent.r, accent.g, accent.b, 0.55)
		gr_sb.set_corner_radius_all(5)
		var gr_hl: StyleBoxFlat = StyleBoxFlat.new()
		gr_hl.bg_color = Color(accent.r, accent.g, accent.b, 0.85)
		gr_hl.set_corner_radius_all(5)
		_sticky_hscroll.add_theme_stylebox_override("scroll", tr_sb)
		_sticky_hscroll.add_theme_stylebox_override("grabber", gr_sb)
		_sticky_hscroll.add_theme_stylebox_override("grabber_highlight", gr_hl)
		_sticky_hscroll.add_theme_stylebox_override("grabber_pressed", gr_hl)

func _find_sticky_block_recursive(node: Node, top_y: float, bottom_y: float, best: Dictionary) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is Control:
		var ctrl: Control = node as Control
		if not ctrl.visible:
			return
		var r: Rect2 = ctrl.get_global_rect()
		if r.end.y < top_y or r.position.y > bottom_y:
			return
		if ctrl.has_meta("_mw_sticky_block"):
			var meta_v: Variant = ctrl.get_meta("_mw_sticky_block")
			if meta_v is Dictionary:
				var meta: Dictionary = meta_v as Dictionary
				var expanded: bool = true
				var exp_fn: Variant = meta.get("is_expanded_fn", Callable())
				if exp_fn is Callable and (exp_fn as Callable).is_valid():
					expanded = bool((exp_fn as Callable).call())
				if expanded and r.size.y >= 110.0:
					var hdr_y: float = r.position.y
					var hdr_v: Variant = meta.get("header_node", null)
					if hdr_v is Control and is_instance_valid(hdr_v) and (hdr_v as Control).is_visible_in_tree():
						hdr_y = (hdr_v as Control).get_global_rect().position.y
					if hdr_y < top_y - 4.0 and r.end.y > top_y + 44.0:
						# Предпочитаем самый глубокий/вложенный блок (например код внутри развёрнутых мыслей)
						var prev_h: float = float(best.get("height", 1e9))
						if not best.has("ctrl") or r.size.y <= prev_h:
							best["ctrl"] = ctrl
							best["meta"] = meta
							best["rect"] = r
							best["height"] = r.size.y
	for ch in node.get_children():
		_find_sticky_block_recursive(ch, top_y, bottom_y, best)

func _update_sticky_header() -> void:
	if _sticky_bar == null or not is_instance_valid(_sticky_bar):
		return
	if _has_blocking_overlay_open():
		_sticky_bar.visible = false
		_sticky_target_ctrl = null
		_sticky_target_meta = {}
		return
	var sc: ScrollContainer = _get_feed_scroll_container()
	if sc == null:
		_sticky_bar.visible = false
		_sticky_target_ctrl = null
		return
	var bounds: Vector2 = _get_feed_viewport_bounds(sc)
	var top_y: float = bounds.x
	var bottom_y: float = bounds.y
	if bottom_y - top_y < 90.0:
		_sticky_bar.visible = false
		_sticky_target_ctrl = null
		return

	var cards: Array[Control] = NarrativeManager.get_visible_feed_cards(ui)
	var best: Dictionary = {}
	for c in cards:
		_find_sticky_block_recursive(c, top_y, bottom_y, best)

	if not best.has("ctrl"):
		_sticky_bar.visible = false
		_sticky_target_ctrl = null
		_sticky_target_meta = {}
		return

	var ctrl: Control = best["ctrl"] as Control
	var meta: Dictionary = best["meta"] as Dictionary
	var br: Rect2 = best["rect"] as Rect2
	var kind: String = str(meta.get("kind", "code"))

	if _sticky_target_ctrl != ctrl:
		_sticky_copied_until_ms = 0
	_sticky_target_ctrl = ctrl
	_sticky_target_meta = meta

	if kind != _sticky_last_kind:
		_sticky_last_kind = kind
		_apply_sticky_bar_style(kind)

	var title_txt: String = str(meta.get("title", "Блок"))
	if _sticky_title_btn != null and _sticky_title_btn.text != title_txt:
		_sticky_title_btn.text = title_txt

	var copy_v: Variant = meta.get("copy_fn", Callable())
	var can_copy: bool = (copy_v is Callable and (copy_v as Callable).is_valid())
	var sc_r: Rect2 = sc.get_global_rect()
	var is_compact: bool = sc_r.size.x < 430.0
	if _sticky_copy_btn != null:
		_sticky_copy_btn.visible = can_copy
		if can_copy:
			if Time.get_ticks_msec() < _sticky_copied_until_ms:
				_sticky_copy_btn.text = "✓" if is_compact else "✓ Скопировано"
			else:
				_sticky_copy_btn.text = "📋" if is_compact else "📋 Копировать"
	if _sticky_collapse_btn != null:
		_sticky_collapse_btn.text = "▲" if is_compact else "▲ Свернуть"

	if _sticky_hscroll != null and is_instance_valid(_sticky_hscroll):
		var hs_v: Variant = meta.get("hscroll_state", null)
		var fn_v: Variant = meta.get("set_scroll_x_fn", Callable())
		if hs_v is Dictionary and fn_v is Callable and (fn_v as Callable).is_valid() and float((hs_v as Dictionary).get("max_x", 0.0)) > 2.0:
			var hs_d: Dictionary = hs_v as Dictionary
			var cw_s: float = maxf(1.0, float(hs_d.get("content_w", 1.0)))
			var vp_s: float = clampf(float(hs_d.get("clip_w", 1.0)), 1.0, cw_s)
			var sx_s: float = clampf(float(hs_d.get("scroll_x", 0.0)), 0.0, maxf(0.0, cw_s - vp_s))
			_sticky_hscroll.visible = true
			_sticky_hscroll_syncing = true
			_sticky_hscroll.min_value = 0.0
			_sticky_hscroll.max_value = cw_s
			_sticky_hscroll.page = vp_s
			_sticky_hscroll.set_value_no_signal(sx_s)
			_sticky_hscroll_syncing = false
		else:
			_sticky_hscroll.visible = false

	var right_margin: float = _get_feed_nav_btn_size() + _get_feed_nav_right_pad() + 8.0
	var bar_x: float = clampf(br.position.x, sc_r.position.x + 6.0, sc_r.end.x - right_margin - 120.0)
	var max_w: float = maxf(120.0, sc_r.end.x - right_margin - bar_x)
	var bar_w: float = clampf(br.size.x, minf(200.0, max_w), max_w)
	var bar_h: float = maxf(32.0, _sticky_bar.get_combined_minimum_size().y)
	var bar_y: float = minf(top_y, br.end.y - bar_h)

	_sticky_bar.position = Vector2(roundf(bar_x), roundf(bar_y))
	_sticky_bar.size = Vector2(roundf(bar_w), roundf(bar_h))
	_sticky_bar.visible = true

func _on_sticky_title_pressed() -> void:
	if _sticky_target_ctrl == null or not is_instance_valid(_sticky_target_ctrl):
		return
	var sc: ScrollContainer = _get_feed_scroll_container()
	if sc == null:
		return
	var bounds: Vector2 = _get_feed_viewport_bounds(sc)
	var top_y: float = bounds.x
	var max_sc: float = NarrativeManager.get_max_scroll(sc)
	var cur_top: float = _sticky_target_ctrl.get_global_rect().position.y
	var target_v: float = clampf(float(sc.scroll_vertical) + (cur_top - (top_y + 6.0)), 0.0, max_sc)
	_mark_user_scrolled_up()
	_animate_feed_scroll_to(sc, target_v)

func _on_sticky_copy_pressed() -> void:
	var copy_v: Variant = _sticky_target_meta.get("copy_fn", Callable())
	if copy_v is Callable and (copy_v as Callable).is_valid():
		(copy_v as Callable).call()
		_sticky_copied_until_ms = Time.get_ticks_msec() + 1300

func _on_sticky_collapse_pressed() -> void:
	var toggle_v: Variant = _sticky_target_meta.get("toggle_fn", Callable())
	if not (toggle_v is Callable and (toggle_v as Callable).is_valid()):
		return
	var sc: ScrollContainer = _get_feed_scroll_container()
	var restore_v: float = -1.0
	if sc != null and _sticky_target_ctrl != null and is_instance_valid(_sticky_target_ctrl):
		var bounds: Vector2 = _get_feed_viewport_bounds(sc)
		var orig_top_y: float = _sticky_target_ctrl.get_global_rect().position.y
		if orig_top_y < bounds.x:
			restore_v = maxf(0.0, float(sc.scroll_vertical) + (orig_top_y - (bounds.x + 8.0)))
	(toggle_v as Callable).call()
	if _sticky_bar != null:
		_sticky_bar.visible = false
	_sticky_target_ctrl = null
	_sticky_target_meta = {}
	if sc != null and restore_v >= 0.0:
		_mark_user_scrolled_up()
		var apply_restore := func() -> void:
			if sc == null or not is_instance_valid(sc):
				return
			var max_sc: float = NarrativeManager.get_max_scroll(sc)
			sc.scroll_vertical = int(roundf(clampf(restore_v, 0.0, max_sc)))
		apply_restore.call_deferred()

func _get_feed_nav_btn_size() -> float:
	var is_touch: bool = (DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("ios"))
	return 40.0 if is_touch else 34.0

func _get_feed_nav_right_pad() -> float:
	if ui.has("feed_vscrollbar") and ui["feed_vscrollbar"] is Control and is_instance_valid(ui["feed_vscrollbar"]):
		if (ui["feed_vscrollbar"] as Control).visible:
			return 16.0
	return 12.0

func _make_feed_nav_button(tooltip: String, cb: Callable) -> Button:
	var sz: float = _get_feed_nav_btn_size()
	var b: Button = Button.new()
	b.visible = false
	b.top_level = true
	b.z_index = 46
	b.custom_minimum_size = Vector2(sz, sz)
	b.size = Vector2(sz, sz)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = tooltip
	b.pressed.connect(cb)
	host.add_child(b)
	return b

func _setup_feed_nav_buttons() -> void:
	if host == null or _btn_step_up != null:
		return
	_btn_step_up = _make_feed_nav_button("К началу сообщения / выше", _on_step_up_pressed)
	_btn_step_down = _make_feed_nav_button("К концу сообщения / ниже", _on_step_down_pressed)
	_btn_jump_bottom = _make_feed_nav_button("Вниз к последнему сообщению и автопрокрутке", _on_jump_bottom_pressed)
	_apply_feed_nav_style()

func _apply_feed_nav_style() -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var is_dark: bool = ThemeManager.is_dark()
	var accent: Color = pal["accent"]
	var bg_base: Color = pal["bg_subtle"] if is_dark else pal["bg_panel"]
	var sb_n: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(bg_base.r, bg_base.g, bg_base.b, 0.90), pal["border"], 1, 18, 0, 0)
	sb_n.shadow_color = Color(0.0, 0.0, 0.0, 0.24 if is_dark else 0.12)
	sb_n.shadow_size = 4
	sb_n.shadow_offset = Vector2(0, 2)
	var sb_h: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_hover"], accent, 1, 18, 0, 0)
	sb_h.shadow_color = sb_n.shadow_color
	sb_h.shadow_size = 4
	sb_h.shadow_offset = Vector2(0, 2)

	var icon_sz: int = 18 if (DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("ios")) else 16
	var specs: Array = [
		[_btn_step_up, "chevron_up", pal["text"]],
		[_btn_step_down, "chevron_down", pal["text"]],
		[_btn_jump_bottom, "chevrons_down", accent]
	]
	for sp in specs:
		var btn: Button = sp[0] as Button
		if btn == null or not is_instance_valid(btn):
			continue
		btn.text = ""
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		IconManager.apply_button_icon(btn, str(sp[1]), icon_sz, sp[2] as Color)
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_h)

func _hide_all_feed_nav_buttons() -> void:
	for b in [_btn_step_up, _btn_step_down, _btn_jump_bottom]:
		if b != null and is_instance_valid(b):
			b.visible = false

func _update_feed_nav_buttons() -> void:
	if _btn_step_up == null or not is_instance_valid(_btn_step_up):
		return
	if _has_blocking_overlay_open():
		_hide_all_feed_nav_buttons()
		return
	var sc: ScrollContainer = _get_feed_scroll_container()
	if sc == null:
		_hide_all_feed_nav_buttons()
		return
	var max_sc: float = NarrativeManager.get_max_scroll(sc)
	if max_sc < 48.0:
		_hide_all_feed_nav_buttons()
		return
	var bounds: Vector2 = _get_feed_viewport_bounds(sc)
	var top_y: float = bounds.x
	var bottom_y: float = bounds.y
	var sz: float = _get_feed_nav_btn_size()
	if bottom_y - top_y < sz + 24.0:
		_hide_all_feed_nav_buttons()
		return

	var cur_v: float = float(sc.scroll_vertical)
	var show_up: bool = cur_v > 18.0
	var show_down: bool = (max_sc - cur_v) > 28.0

	var sc_r: Rect2 = sc.get_global_rect()
	var right_pad: float = _get_feed_nav_right_pad()
	var fixed_x: float = roundf(maxf(sc_r.position.x + 8.0, sc_r.end.x - sz - right_pad))

	# Фиксированные координаты всех 3 кнопок (не смещаются при появлении ярлычка или скрытии соседней кнопки)
	var up_y: float = roundf(top_y + 6.0)
	var step_down_y: float = roundf(up_y + sz + 6.0)
	var bottom_btn_y: float = roundf(bottom_y - sz - 6.0)
	var can_fit_step_down: bool = (step_down_y + sz + 8.0 <= bottom_btn_y)

	_btn_step_up.position = Vector2(fixed_x, up_y)
	_btn_step_up.size = Vector2(sz, sz)
	_btn_step_up.visible = show_up

	if _btn_step_down != null and is_instance_valid(_btn_step_down):
		_btn_step_down.position = Vector2(fixed_x, step_down_y)
		_btn_step_down.size = Vector2(sz, sz)
		_btn_step_down.visible = show_down and can_fit_step_down

	if _btn_jump_bottom != null and is_instance_valid(_btn_jump_bottom):
		_btn_jump_bottom.position = Vector2(fixed_x, bottom_btn_y)
		_btn_jump_bottom.size = Vector2(sz, sz)
		_btn_jump_bottom.visible = show_down

func _mark_user_scrolled_up() -> void:
	ui["_user_scrolling_until_ms"] = Time.get_ticks_msec() + 1200
	if ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
		(ui["_live_stream_state"] as Dictionary)["auto_scroll"] = false

func _animate_feed_scroll_to(sc: ScrollContainer, target_v: float, on_done: Callable = Callable(), suppress_thumb: bool = false) -> void:
	_cancel_nav_scroll_tween()
	_inertia_target = null
	_touch_velocity_y = 0.0
	if sc == null or not is_instance_valid(sc):
		return
	if suppress_thumb:
		_nav_suppress_thumb = true
		_suppress_thumb_until_ms = Time.get_ticks_msec() + 420
	var start_v: float = float(sc.scroll_vertical)
	if absf(target_v - start_v) < 3.0:
		sc.scroll_vertical = int(roundf(target_v))
		if suppress_thumb:
			_nav_suppress_thumb = false
			_suppress_thumb_until_ms = Time.get_ticks_msec() + 160
		if on_done.is_valid():
			on_done.call()
		return
	_nav_scroll_tween = create_tween()
	_nav_scroll_tween.set_trans(Tween.TRANS_CUBIC)
	_nav_scroll_tween.set_ease(Tween.EASE_OUT)
	_nav_scroll_tween.tween_property(sc, "scroll_vertical", int(roundf(target_v)), 0.22)
	_nav_scroll_tween.finished.connect(func():
		if suppress_thumb:
			_nav_suppress_thumb = false
			_suppress_thumb_until_ms = Time.get_ticks_msec() + 180
		if on_done.is_valid():
			on_done.call()
	)

func _on_step_up_pressed() -> void:
	var sc: ScrollContainer = _get_feed_scroll_container()
	if sc == null:
		return
	var bounds: Vector2 = _get_feed_viewport_bounds(sc)
	var top_y: float = bounds.x
	var max_sc: float = NarrativeManager.get_max_scroll(sc)
	var cards: Array[Control] = NarrativeManager.get_visible_feed_cards(ui)
	var target_v: float = 0.0
	var found: bool = false
	for i in range(cards.size() - 1, -1, -1):
		var c: Control = cards[i]
		if c == null or not is_instance_valid(c):
			continue
		var cr: Rect2 = c.get_global_rect()
		if cr.position.y < top_y - 12.0:
			target_v = clampf(float(sc.scroll_vertical) + (cr.position.y - (top_y + 6.0)), 0.0, max_sc)
			found = true
			break
	if not found:
		target_v = 0.0
	_mark_user_scrolled_up()
	_animate_feed_scroll_to(sc, target_v, Callable(), true)

func _on_step_down_pressed() -> void:
	var sc: ScrollContainer = _get_feed_scroll_container()
	if sc == null:
		return
	var bounds: Vector2 = _get_feed_viewport_bounds(sc)
	var bottom_y: float = bounds.y
	var max_sc: float = NarrativeManager.get_max_scroll(sc)
	var cards: Array[Control] = NarrativeManager.get_visible_feed_cards(ui)
	var target_v: float = max_sc
	for c in cards:
		if c == null or not is_instance_valid(c):
			continue
		var cr: Rect2 = c.get_global_rect()
		if cr.end.y > bottom_y + 12.0:
			target_v = clampf(float(sc.scroll_vertical) + (cr.end.y - (bottom_y - 6.0)), 0.0, max_sc)
			break
	if max_sc - target_v <= 16.0:
		var resume_cb := func() -> void:
			if host != null and is_instance_valid(host) and host.has_method("resume_feed_autoscroll"):
				host.call("resume_feed_autoscroll")
			else:
				NarrativeManager.scroll_to_bottom_and_resume_autoscroll(ui)
		_animate_feed_scroll_to(sc, target_v, resume_cb, true)
	else:
		_mark_user_scrolled_up()
		_animate_feed_scroll_to(sc, target_v, Callable(), true)

func _on_jump_bottom_pressed() -> void:
	var sc: ScrollContainer = _get_feed_scroll_container()
	if sc == null:
		return
	# Сразу возвращаем флаг автопрокрутки, чтобы стриминг не замораживался во время анимации
	ui["_user_scrolling_until_ms"] = 0
	ui["_restore_scroll_from_bottom"] = 0.0
	ui["last_user_card"] = null
	if ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
		var lst: Dictionary = ui["_live_stream_state"] as Dictionary
		lst["auto_scroll"] = true
		lst["last_pinned_v"] = -1
	if host != null and is_instance_valid(host) and "_user_scrolled_up_during_gen" in host:
		host.set("_user_scrolled_up_during_gen", false)
	var max_sc: float = NarrativeManager.get_max_scroll(sc)
	var finish_cb := func() -> void:
		if host != null and is_instance_valid(host) and host.has_method("resume_feed_autoscroll"):
			host.call("resume_feed_autoscroll")
		else:
			NarrativeManager.scroll_to_bottom_and_resume_autoscroll(ui)
	_animate_feed_scroll_to(sc, max_sc, finish_cb, false)

class_name FindInPageBar
extends PanelContainer

var host: Control
var ui: Dictionary = {}
var _sandbox_getter: Callable

var search_input: LineEdit
var count_label: Label
var btn_prev: Button
var btn_next: Button
var btn_close: Button

var _matches: Array[Dictionary] = []
var _current_idx: int = -1
var _highlight_box: PanelContainer = null

func setup(p_host: Control, p_ui: Dictionary, p_sandbox_getter: Callable) -> void:
	host = p_host
	ui = p_ui
	_sandbox_getter = p_sandbox_getter
	visible = false
	top_level = true
	z_index = 260
	mouse_filter = Control.MOUSE_FILTER_STOP

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)

	search_input = LineEdit.new()
	search_input.placeholder_text = "Поиск по окну..."
	search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_input.custom_minimum_size = Vector2(140, 30)
	search_input.clear_button_enabled = true
	search_input.text_changed.connect(_on_query_changed)
	search_input.gui_input.connect(_on_input_gui_input)
	row.add_child(search_input)

	count_label = Label.new()
	count_label.text = "0/0"
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_label.custom_minimum_size = Vector2(46, 30)
	row.add_child(count_label)

	btn_prev = Button.new()
	btn_prev.text = "▲"
	btn_prev.tooltip_text = "Предыдущее совпадение (Shift+Enter)"
	btn_prev.focus_mode = Control.FOCUS_NONE
	btn_prev.custom_minimum_size = Vector2(30, 30)
	btn_prev.pressed.connect(find_prev)
	row.add_child(btn_prev)

	btn_next = Button.new()
	btn_next.text = "▼"
	btn_next.tooltip_text = "Следующее совпадение (Enter)"
	btn_next.focus_mode = Control.FOCUS_NONE
	btn_next.custom_minimum_size = Vector2(30, 30)
	btn_next.pressed.connect(find_next)
	row.add_child(btn_next)

	btn_close = Button.new()
	btn_close.text = "✕"
	btn_close.tooltip_text = "Закрыть поиск (Esc)"
	btn_close.focus_mode = Control.FOCUS_NONE
	btn_close.custom_minimum_size = Vector2(30, 30)
	btn_close.pressed.connect(close_find)
	row.add_child(btn_close)

	_highlight_box = PanelContainer.new()
	_highlight_box.visible = false
	_highlight_box.top_level = true
	_highlight_box.z_index = 235
	_highlight_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(_highlight_box)

	apply_theme()

func apply_theme() -> void:
	var p: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(
		p.get("bg_panel", Color("#141b26")), p["accent"], 1, 12, 8, 6, 10, 0.28 if dark else 0.14
	)
	add_theme_stylebox_override("panel", sb)

	if count_label != null:
		count_label.add_theme_color_override("font_color", p["text_muted"])
		count_label.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())

	if _highlight_box != null:
		var hsb: StyleBoxFlat = StyleBoxFlat.new()
		hsb.bg_color = Color(1.0, 0.78, 0.12, 0.22 if dark else 0.30)
		hsb.border_color = p["accent"]
		hsb.border_width_left = 3
		hsb.border_width_top = 1
		hsb.border_width_right = 1
		hsb.border_width_bottom = 1
		hsb.set_corner_radius_all(6)
		_highlight_box.add_theme_stylebox_override("panel", hsb)

func open_find() -> void:
	# Если открыта песочница на вкладке игры — переключаем на код или лог, чтобы было что искать
	if _sandbox_getter.is_valid():
		var sb_obj: Variant = _sandbox_getter.call()
		if sb_obj != null and bool(sb_obj.get("is_active")):
			var code_box: Variant = sb_obj.get("code_view_box")
			var chat_sc: Variant = sb_obj.get("chat_scroll")
			var code_vis: bool = code_box is Control and (code_box as Control).visible
			var chat_vis: bool = chat_sc is Control and (chat_sc as Control).visible
			if not code_vis and not chat_vis and sb_obj.has_method("_switch_tab"):
				var cur_code: String = str(sb_obj.get("current_code"))
				sb_obj.call("_switch_tab", "code" if not cur_code.is_empty() else "chat")

	apply_theme()
	var was_vis: bool = visible
	visible = true
	reposition()
	if not was_vis:
		CommonStyle.animate_popup_open(self, 8.0)
	search_input.grab_focus()
	search_input.select_all()
	_rebuild_matches(search_input.text)

func close_find() -> void:
	_matches.clear()
	_current_idx = -1
	if _highlight_box != null:
		_highlight_box.visible = false
	_update_counter()
	CommonStyle.animate_popup_close(self, func():
		visible = false
	, 8.0)

func reposition() -> void:
	if not visible or host == null:
		return
	var vp: Vector2 = host.get_viewport_rect().size
	var kb_h: float = CommonStyle.get_virtual_keyboard_height_ui(self)
	var top_safe: float = float(CommonStyle.get_top_safe_inset_ui(self))
	var usable_h: float = maxf(120.0, vp.y - kb_h)
	var bar_w: float = clampf(vp.x - 16.0, 200.0, ModalsStyle.FIND_BAR_MAX_W)
	var bar_h: float = maxf(44.0, float(ThemeManager.last_font_size) + 28.0)
	var top_y: float = maxf(top_safe + 4.0, 8.0)
	if ui.has("smart_bar_panel") and ui["smart_bar_panel"] is Control:
		var sbp: Control = ui["smart_bar_panel"]
		if sbp.is_visible_in_tree():
			top_y = maxf(top_y, sbp.get_global_rect().end.y + 6.0)
	size = Vector2(bar_w, bar_h)
	position = Vector2(clampf(vp.x - bar_w - 8.0, 8.0, maxf(8.0, vp.x - bar_w - 8.0)), minf(top_y, maxf(top_safe, usable_h - bar_h - 8.0)))

func _on_input_gui_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed:
			if ke.keycode == KEY_ESCAPE:
				close_find()
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
				if ke.shift_pressed:
					find_prev()
				else:
					find_next()
				get_viewport().set_input_as_handled()

func _on_query_changed(new_text: String) -> void:
	_rebuild_matches(new_text)

func _rebuild_matches(query_raw: String) -> void:
	_matches.clear()
	_current_idx = -1
	if _highlight_box != null:
		_highlight_box.visible = false

	var q: String = query_raw.strip_edges().to_lower()
	if q.is_empty():
		_update_counter()
		return

	# 1. Проверяем активную песочницу
	if _sandbox_getter.is_valid():
		var sb_obj: Variant = _sandbox_getter.call()
		if sb_obj != null and bool(sb_obj.get("is_active")):
			var code_box: Variant = sb_obj.get("code_view_box")
			var code_edit: Variant = sb_obj.get("code_text_edit")
			var chat_sc: Variant = sb_obj.get("chat_scroll")
			var chat_list: Variant = sb_obj.get("chat_list")
			if code_box is Control and (code_box as Control).visible and code_edit is TextEdit:
				_collect_text_edit_matches(code_edit as TextEdit, null, q)
			elif chat_sc is ScrollContainer and (chat_sc as ScrollContainer).visible and chat_list is Node:
				_collect_tree_matches(chat_list as Node, chat_sc as ScrollContainer, q)
			_finish_search()
			return

	# 2. Основной экран (Чат / Квест / Приветствие)
	if ui.has("welcome_scroll") and ui["welcome_scroll"] is ScrollContainer and (ui["welcome_scroll"] as ScrollContainer).is_visible_in_tree():
		var wsc: ScrollContainer = ui["welcome_scroll"] as ScrollContainer
		_collect_tree_matches(wsc, wsc, q)
	elif ui.has("messages_scroll") and ui["messages_scroll"] is ScrollContainer:
		var msc: ScrollContainer = ui["messages_scroll"] as ScrollContainer
		if msc.is_visible_in_tree():
			var root_list: Node = ui["messages_list"] if ui.has("messages_list") else msc
			_collect_tree_matches(root_list, msc, q)

	_finish_search()

func _finish_search() -> void:
	if not _matches.is_empty():
		_current_idx = 0
		_focus_match(_current_idx)
	_update_counter()

func _collect_text_edit_matches(te: TextEdit, parent_scroll: ScrollContainer, q: String) -> void:
	if te == null or not is_instance_valid(te) or not te.is_visible_in_tree():
		return
	var line_cnt: int = te.get_line_count()
	for ln in range(line_cnt):
		var line_low: String = te.get_line(ln).to_lower()
		var from_i: int = 0
		while true:
			var found_i: int = line_low.find(q, from_i)
			if found_i < 0:
				break
			_matches.append({
				"type": "text_edit",
				"node": te,
				"scroll": parent_scroll,
				"line": ln,
				"col": found_i,
				"len": q.length()
			})
			from_i = found_i + maxi(1, q.length())

func _collect_tree_matches(node: Node, sc: ScrollContainer, q: String) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node == self or node == _highlight_box:
		return
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Button:
		return
	if node is RichTextLabel:
		var rtl: RichTextLabel = node as RichTextLabel
		var plain: String = rtl.get_parsed_text()
		var low: String = plain.to_lower()
		var from_i: int = 0
		while true:
			var found_i: int = low.find(q, from_i)
			if found_i < 0:
				break
			_matches.append({
				"type": "rich",
				"node": rtl,
				"scroll": sc,
				"start": found_i,
				"len": q.length(),
				"total_len": maxi(1, plain.length())
			})
			from_i = found_i + maxi(1, q.length())
		return
	if node is TextEdit:
		_collect_text_edit_matches(node as TextEdit, sc, q)
		return
	if node is Label:
		var lbl: Label = node as Label
		var low_l: String = lbl.text.to_lower()
		var from_l: int = 0
		while true:
			var found_l: int = low_l.find(q, from_l)
			if found_l < 0:
				break
			_matches.append({
				"type": "label",
				"node": lbl,
				"scroll": sc,
				"start": found_l,
				"len": q.length(),
				"total_len": maxi(1, lbl.text.length())
			})
			from_l = found_l + maxi(1, q.length())
		return
	for ch in node.get_children():
		_collect_tree_matches(ch, sc, q)

func find_next() -> void:
	if _matches.is_empty():
		if not search_input.text.strip_edges().is_empty():
			_rebuild_matches(search_input.text)
		return
	_current_idx = (_current_idx + 1) % _matches.size()
	_focus_match(_current_idx)
	_update_counter()

func find_prev() -> void:
	if _matches.is_empty():
		if not search_input.text.strip_edges().is_empty():
			_rebuild_matches(search_input.text)
		return
	_current_idx = (_current_idx - 1 + _matches.size()) % _matches.size()
	_focus_match(_current_idx)
	_update_counter()

func _update_counter() -> void:
	if count_label == null:
		return
	if _matches.is_empty():
		count_label.text = "0/0"
	else:
		count_label.text = "%d/%d" % [_current_idx + 1, _matches.size()]

func _compute_match_local_rect(m: Dictionary) -> Rect2:
	var node: Control = m.get("node", null)
	if node == null or not is_instance_valid(node):
		return Rect2()
	var m_type: String = str(m.get("type", ""))
	if m_type == "rich" and node is RichTextLabel:
		var rtl: RichTextLabel = node as RichTextLabel
		var start_i: int = int(m.get("start", 0))
		var total_l: int = int(m.get("total_len", 1))
		var local_y: float = 0.0
		var line_h: float = maxf(24.0, float(rtl.get_theme_font_size("normal_font_size")) * 1.45)
		if rtl.has_method("get_character_line") and rtl.has_method("get_line_offset"):
			var line_i: int = int(rtl.call("get_character_line", start_i))
			local_y = float(rtl.call("get_line_offset", line_i))
		else:
			local_y = (float(start_i) / float(maxi(1, total_l))) * maxf(0.0, rtl.size.y - line_h)
		return Rect2(Vector2(0.0, clampf(local_y, 0.0, maxf(0.0, rtl.size.y - 16.0))), Vector2(rtl.size.x, minf(line_h, maxf(22.0, rtl.size.y))))
	return Rect2(Vector2.ZERO, Vector2(node.size.x, maxf(22.0, minf(34.0, node.size.y))))

func _focus_match(idx: int) -> void:
	if idx < 0 or idx >= _matches.size():
		return
	var m: Dictionary = _matches[idx]
	var node: Control = m.get("node", null)
	if node == null or not is_instance_valid(node):
		return
	var sc: ScrollContainer = m.get("scroll", null)
	var m_type: String = str(m.get("type", ""))

	if m_type == "text_edit" and node is TextEdit:
		var te: TextEdit = node as TextEdit
		var ln: int = int(m.get("line", 0))
		var col: int = int(m.get("col", 0))
		var length: int = int(m.get("len", 1))
		te.select(ln, col, ln, col + length)
		te.set_caret_line(ln)
		te.set_caret_column(col)
		te.center_viewport_to_caret()
		if _highlight_box != null:
			_highlight_box.visible = false
		if sc != null and is_instance_valid(sc):
			_scroll_container_to_global_y(sc, te.global_position.y + 20.0)
		return

	var local_r: Rect2 = _compute_match_local_rect(m)
	if sc != null and is_instance_valid(sc):
		_scroll_container_to_global_y(sc, node.global_position.y + local_r.position.y)
	call_deferred("_sync_highlight_overlay")

func _scroll_container_to_global_y(sc: ScrollContainer, global_y: float) -> void:
	var sb: VScrollBar = sc.get_v_scroll_bar()
	if sb == null:
		return
	var rel_y: float = (global_y - sc.global_position.y) + float(sc.scroll_vertical)
	var target_y: float = rel_y - sc.size.y * 0.40
	var max_v: float = maxf(0.0, sb.max_value - sb.page)
	sc.scroll_vertical = int(roundf(clampf(target_y, 0.0, max_v)))

func _sync_highlight_overlay() -> void:
	if _highlight_box == null:
		return
	if not visible or _current_idx < 0 or _current_idx >= _matches.size():
		_highlight_box.visible = false
		return
	var m: Dictionary = _matches[_current_idx]
	if str(m.get("type", "")) == "text_edit":
		_highlight_box.visible = false
		return
	var node: Control = m.get("node", null)
	var sc: ScrollContainer = m.get("scroll", null)
	if node == null or not is_instance_valid(node) or not node.is_visible_in_tree():
		_highlight_box.visible = false
		return
	var local_r: Rect2 = _compute_match_local_rect(m)
	var g_rect: Rect2 = Rect2(node.global_position + local_r.position, local_r.size)
	if sc != null and is_instance_valid(sc):
		var clip_r: Rect2 = sc.get_global_rect()
		g_rect = g_rect.intersection(clip_r)
	if g_rect.size.x < 4.0 or g_rect.size.y < 4.0:
		_highlight_box.visible = false
		return
	_highlight_box.position = g_rect.position
	_highlight_box.size = g_rect.size
	_highlight_box.visible = true

func _process(_delta: float) -> void:
	if visible and _highlight_box != null and _current_idx >= 0 and _current_idx < _matches.size():
		_sync_highlight_overlay()

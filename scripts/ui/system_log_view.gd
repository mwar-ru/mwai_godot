class_name SystemLogView
extends Control

signal closed

var is_open: bool = false
var _filter_cat: String = "all" # "all" | "error" | "background" | "startup" | "remote"
var _bg: ColorRect = null
var _header_panel: PanelContainer = null
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _back_btn: Button = null
var _copy_btn: Button = null
var _clear_btn: Button = null
var _filter_btns: Dictionary = {}
var _scroll: ScrollContainer = null
var _list_vbox: VBoxContainer = null
var _connected_logger: bool = false

func _ready() -> void:
	visible = false
	top_level = true
	z_index = 115
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_connect_logger()

func _connect_logger() -> void:
	if _connected_logger:
		return
	var logger: Node = get_node_or_null("/root/AppLogger")
	if logger != null and logger.has_signal("system_event_added"):
		logger.connect("system_event_added", _on_system_event_added)
		_connected_logger = true

func _on_system_event_added(_ev: Dictionary) -> void:
	if is_open:
		_rebuild_list()

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)

	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 10)
	root_margin.add_theme_constant_override("margin_right", 10)
	root_margin.add_theme_constant_override("margin_top", 10)
	root_margin.add_theme_constant_override("margin_bottom", 10)
	add_child(root_margin)

	var outer_v: VBoxContainer = VBoxContainer.new()
	outer_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_v.add_theme_constant_override("separation", 10)
	root_margin.add_child(outer_v)

	_header_panel = PanelContainer.new()
	_header_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_v.add_child(_header_panel)

	var hdr_h: HBoxContainer = HBoxContainer.new()
	hdr_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_h.add_theme_constant_override("separation", 8)
	_header_panel.add_child(hdr_h)

	_back_btn = Button.new()
	_back_btn.text = "← Назад"
	_back_btn.focus_mode = Control.FOCUS_NONE
	_back_btn.custom_minimum_size = Vector2(0, 34)
	_back_btn.pressed.connect(close_view)
	hdr_h.add_child(_back_btn)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 1)
	hdr_h.add_child(title_v)

	_title_lbl = Label.new()
	_title_lbl.text = "🧾 Системный лог"
	_title_lbl.clip_text = true
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_v.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "Ошибки, фоновые действия и результаты команд автозапуска"
	_sub_lbl.clip_text = true
	_sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_v.add_child(_sub_lbl)

	_copy_btn = Button.new()
	_copy_btn.text = "📋"
	_copy_btn.tooltip_text = "Копировать отфильтрованный лог"
	_copy_btn.focus_mode = Control.FOCUS_NONE
	_copy_btn.custom_minimum_size = Vector2(36, 34)
	_copy_btn.pressed.connect(_copy_filtered_log)
	hdr_h.add_child(_copy_btn)

	_clear_btn = Button.new()
	_clear_btn.text = "🗑"
	_clear_btn.tooltip_text = "Очистить журнал системных событий"
	_clear_btn.focus_mode = Control.FOCUS_NONE
	_clear_btn.custom_minimum_size = Vector2(36, 34)
	_clear_btn.pressed.connect(func():
		var logger: Node = get_node_or_null("/root/AppLogger")
		if logger != null and logger.has_method("clear_system_events"):
			logger.call("clear_system_events")
		_rebuild_list()
	)
	hdr_h.add_child(_clear_btn)

	var filters: HFlowContainer = HFlowContainer.new()
	filters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filters.add_theme_constant_override("h_separation", 6)
	filters.add_theme_constant_override("v_separation", 6)
	outer_v.add_child(filters)

	var filter_defs: Array = [
		["all", "Все"],
		["error", "⚠️ Ошибки"],
		["startup", "⚡ Автозапуск"],
		["background", "⚙️ Фон"],
		["remote", "🌐 Удалённый"],
	]
	for fd in filter_defs:
		var fk: String = str(fd[0])
		var fl: String = str(fd[1])
		var fb: Button = Button.new()
		fb.text = fl
		fb.focus_mode = Control.FOCUS_NONE
		fb.custom_minimum_size = Vector2(0, 30)
		fb.pressed.connect(func():
			_filter_cat = fk
			_style_filters()
			_rebuild_list()
		)
		filters.add_child(fb)
		_filter_btns[fk] = fb

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_v.add_child(_scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list_vbox)

	apply_theme()

func _style_filters() -> void:
	for fk in _filter_btns.keys():
		var fb: Button = _filter_btns[fk] as Button
		if fb != null:
			CommonStyle.apply_accent_button_style(fb, str(fk) == _filter_cat, 8, 10, 3)

func apply_theme() -> void:
	if _bg == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	_bg.color = pal["bg_canvas"]
	if _header_panel != null:
		_header_panel.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 12, 12, 8))
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", CommonStyle.heading_font_size())
		_title_lbl.add_theme_color_override("font_color", pal["text"])
	if _sub_lbl != null:
		_sub_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		_sub_lbl.add_theme_color_override("font_color", pal["text_muted"])
	if _back_btn != null:
		CommonStyle.apply_accent_button_style(_back_btn, false, 8, 10, 4)
	if _copy_btn != null:
		CommonStyle.apply_accent_button_style(_copy_btn, false, 8, 8, 4)
	if _clear_btn != null:
		CommonStyle.apply_accent_button_style(_clear_btn, false, 8, 8, 4)
	_style_filters()
	if is_open:
		_rebuild_list()

func open_view() -> void:
	_connect_logger()
	visible = true
	is_open = true
	var top_safe: int = CommonStyle.get_top_safe_inset_ui(self)
	var parent_m: MarginContainer = _header_panel.get_parent().get_parent() as MarginContainer if _header_panel != null else null
	if parent_m != null:
		parent_m.add_theme_constant_override("margin_top", maxi(10, top_safe + 6))
	apply_theme()
	_rebuild_list()

func close_view() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	closed.emit()

func _input(ev: InputEvent) -> void:
	if not is_open:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if (ev as InputEventKey).keycode == KEY_ESCAPE:
			close_view()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()

func _get_filtered_events() -> Array:
	var logger: Node = get_node_or_null("/root/AppLogger")
	if logger == null or not logger.has_method("get_system_events"):
		return []
	var all_v: Variant = logger.call("get_system_events")
	var all_arr: Array = all_v as Array if all_v is Array else []
	var out: Array = []
	for i in range(all_arr.size() - 1, -1, -1):
		var ev_v: Variant = all_arr[i]
		if not (ev_v is Dictionary):
			continue
		var ev: Dictionary = ev_v as Dictionary
		var cat: String = str(ev.get("category", "background")).to_lower()
		var lvl: String = str(ev.get("level", "INFO")).to_upper()
		if _filter_cat == "all":
			out.append(ev)
		elif _filter_cat == "error" and (lvl == "ERROR" or lvl == "WARN"):
			out.append(ev)
		elif _filter_cat == cat:
			out.append(ev)
	return out

func _copy_filtered_log() -> void:
	var items: Array = _get_filtered_events()
	var lines: PackedStringArray = PackedStringArray()
	for ev_v in items:
		if ev_v is Dictionary:
			var ev: Dictionary = ev_v as Dictionary
			var l: String = "[%s] [%s/%s] %s" % [str(ev.get("ts", "")), str(ev.get("level", "INFO")), str(ev.get("category", "")), str(ev.get("title", ""))]
			var det: String = str(ev.get("details", "")).strip_edges()
			if det != "":
				l += "\n" + det
			lines.append(l)
	DisplayServer.clipboard_set("\n\n".join(lines))

func _rebuild_list() -> void:
	if _list_vbox == null:
		return
	for ch in _list_vbox.get_children():
		_list_vbox.remove_child(ch)
		ch.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var red_c: Color = Color("#f87171") if dark else Color("#dc2626")
	var amber_c: Color = Color("#f59e0b") if dark else Color("#b45309")
	var green_c: Color = Color("#22c55e") if dark else Color("#15803d")
	var accent: Color = pal["accent"]
	var items: Array = _get_filtered_events()

	if _sub_lbl != null:
		_sub_lbl.text = "Записей: %d · ошибки, фон и команды автозапуска" % items.size()

	if items.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Записей по выбранному фильтру пока нет."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(0, 14))
		empty_lbl.add_theme_color_override("font_color", pal["text_muted"])
		_list_vbox.add_child(empty_lbl)
		return

	var base_fs: int = maxi(12, ThemeManager.last_font_size - 2)
	var tiny_fs: int = CommonStyle.caption_font_size()
	var cap: int = mini(items.size(), 150)
	for i in range(cap):
		var ev: Dictionary = items[i] as Dictionary
		var ts: String = str(ev.get("ts", ""))
		var lvl: String = str(ev.get("level", "INFO")).to_upper()
		var cat: String = str(ev.get("category", "background")).to_lower()
		var title: String = str(ev.get("title", ""))
		var details: String = str(ev.get("details", "")).strip_edges()

		var col: Color = pal["border"]
		var badge_col: Color = pal["text_muted"]
		if lvl == "ERROR":
			col = Color(red_c.r, red_c.g, red_c.b, 0.72)
			badge_col = red_c
		elif lvl == "WARN":
			col = Color(amber_c.r, amber_c.g, amber_c.b, 0.68)
			badge_col = amber_c
		elif cat == "startup":
			col = Color(green_c.r, green_c.g, green_c.b, 0.52)
			badge_col = green_c
		elif cat == "remote":
			badge_col = accent

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_panel"], col, 1, 10, 12, 8))
		_list_vbox.add_child(card)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var hdr_flow: HFlowContainer = HFlowContainer.new()
		hdr_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr_flow.add_theme_constant_override("h_separation", 8)
		hdr_flow.add_theme_constant_override("v_separation", 2)
		vb.add_child(hdr_flow)

		var ts_lbl: Label = Label.new()
		ts_lbl.text = ts
		ts_lbl.add_theme_font_size_override("font_size", tiny_fs)
		ts_lbl.add_theme_color_override("font_color", pal["text_muted"])
		hdr_flow.add_child(ts_lbl)

		var cat_lbl: Label = Label.new()
		var cat_ru: String = "АВТОЗАПУСК" if cat == "startup" else ("УДАЛЁННЫЙ" if cat == "remote" else ("ФОН" if cat == "background" else cat.to_upper()))
		cat_lbl.text = "[%s · %s]" % [lvl, cat_ru]
		cat_lbl.add_theme_font_size_override("font_size", tiny_fs)
		cat_lbl.add_theme_color_override("font_color", badge_col)
		hdr_flow.add_child(cat_lbl)

		var title_lbl: Label = Label.new()
		title_lbl.text = title
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.add_theme_font_size_override("font_size", base_fs)
		title_lbl.add_theme_color_override("font_color", pal["text"])
		vb.add_child(title_lbl)

		if details != "":
			var det_rtl: RichTextLabel = RichTextLabel.new()
			det_rtl.bbcode_enabled = false
			det_rtl.fit_content = true
			det_rtl.scroll_active = false
			det_rtl.selection_enabled = true
			det_rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			det_rtl.add_theme_font_size_override("normal_font_size", tiny_fs)
			det_rtl.add_theme_color_override("default_color", pal["text_muted"])
			det_rtl.text = details.substr(0, 2400) + ("\n… (вывод обрезан)" if details.length() > 2400 else "")
			vb.add_child(det_rtl)

class_name ModelSwitcherPopup
extends PanelContainer

signal model_selected(vendor: Dictionary, model_name: String)
signal favorites_changed()
signal open_vendors_requested()

var vendor_manager: VendorManager
var api: ApiClient
var is_open: bool = false
var current_anchor: Control = null
var toggle_button: Control = null

var _search_edit: LineEdit
var _list_vbox: VBoxContainer
var _scroll: ScrollContainer
var _query: String = ""
var _group_expanded: Dictionary = {
	"favs": true,
	"recent": true
}

func _ready() -> void:
	visible = false
	z_index = 95
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Внешний контейнер не должен обрезать тень скруглённой рамки — иначе в углах появляются серые треугольники
	clip_contents = false
	custom_minimum_size = Vector2.ZERO

func setup(vm: VendorManager, api_client: ApiClient) -> void:
	vendor_manager = vm
	api = api_client
	_build_shell()

func _build_shell() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()

	clip_contents = false
	custom_minimum_size = Vector2.ZERO
	var pal: Dictionary = ThemeManager.get_palette()
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 12, 8, 8, 12, 0.35 if ThemeManager.is_dark() else 0.14)
	add_theme_stylebox_override("panel", sb)

	var root: VBoxContainer = VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.clip_contents = true
	root.custom_minimum_size = Vector2.ZERO
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "🔍 Поиск модели..."
	_search_edit.clear_button_enabled = true
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.custom_minimum_size = Vector2(0, 36)
	_search_edit.text = _query
	_search_edit.text_changed.connect(func(txt: String):
		_query = txt
		refresh_list()
	)
	root.add_child(_search_edit)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.clip_contents = true
	_scroll.custom_minimum_size = Vector2.ZERO
	CommonStyle.enable_touch_scroll(_scroll)
	root.add_child(_scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.clip_contents = true
	_list_vbox.custom_minimum_size = Vector2.ZERO
	_list_vbox.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list_vbox)

	var sep: HSeparator = HSeparator.new()
	root.add_child(sep)

	var footer_btn: Button = Button.new()
	footer_btn.text = "🔌 Настроить провайдеров и модели"
	footer_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_btn.clip_text = true
	footer_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer_btn.custom_minimum_size = Vector2(0, 32)
	footer_btn.pressed.connect(func():
		close()
		open_vendors_requested.emit()
	)
	root.add_child(footer_btn)

func _active_vendor_id() -> String:
	if vendor_manager == null or api == null:
		return ""
	var matched: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
	if not matched.is_empty():
		return str(matched.get("id", ""))
	return vendor_manager.active_vendor_id

func _is_active_entry(v_dict: Dictionary, m_name: String) -> bool:
	if api == null:
		return false
	var vid: String = str(v_dict.get("id", ""))
	var act_vid: String = _active_vendor_id()
	return m_name == api.model_name and (vid == act_vid or str(v_dict.get("base_url", "")).rstrip("/").to_lower() == api.base_url.rstrip("/").to_lower())

func _make_collapsible_group_header(group_key: String, title_text: String, subtitle_text: String, count: int, is_expanded: bool) -> Control:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var hdr_panel: PanelContainer = PanelContainer.new()
	hdr_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_panel.clip_contents = true
	hdr_panel.custom_minimum_size = Vector2.ZERO
	hdr_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var hsb: StyleBoxFlat = StyleBoxFlat.new()
	hsb.bg_color = Color(pal["bg_subtle"].r, pal["bg_subtle"].g, pal["bg_subtle"].b, 0.75 if dark else 0.85)
	hsb.border_color = Color(pal["border"].r, pal["border"].g, pal["border"].b, 0.55)
	hsb.set_border_width_all(1)
	hsb.set_corner_radius_all(8)
	hsb.content_margin_left = 8
	hsb.content_margin_right = 8
	hsb.content_margin_top = 5
	hsb.content_margin_bottom = 5
	hdr_panel.add_theme_stylebox_override("panel", hsb)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.clip_contents = true
	vbox.custom_minimum_size = Vector2.ZERO
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	hdr_panel.add_child(vbox)

	var arrow: String = "▼" if is_expanded else "▶"
	var title_lbl: Label = Label.new()
	title_lbl.text = "%s %s (%d)" % [arrow, title_text, count]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.max_lines_visible = 2
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	title_lbl.add_theme_color_override("font_color", pal["text"] if is_expanded else pal["text_muted"])
	vbox.add_child(title_lbl)

	if subtitle_text.strip_edges() != "":
		var sub_lbl: Label = Label.new()
		sub_lbl.text = subtitle_text.strip_edges()
		sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub_lbl.max_lines_visible = 2
		sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.add_theme_font_size_override("font_size", maxi(11, CommonStyle.caption_font_size() - 1))
		sub_lbl.add_theme_color_override("font_color", pal["accent"])
		vbox.add_child(sub_lbl)

	var hit_btn: Button = Button.new()
	hit_btn.flat = true
	hit_btn.text = ""
	hit_btn.focus_mode = Control.FOCUS_NONE
	hit_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hit_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var empty_sb: StyleBoxEmpty = StyleBoxEmpty.new()
	hit_btn.add_theme_stylebox_override("normal", empty_sb)
	hit_btn.add_theme_stylebox_override("hover", empty_sb)
	hit_btn.add_theme_stylebox_override("pressed", empty_sb)
	hit_btn.add_theme_stylebox_override("focus", empty_sb)
	hit_btn.pressed.connect(func():
		_group_expanded[group_key] = not is_expanded
		refresh_list()
	)
	hdr_panel.add_child(hit_btn)

	return hdr_panel

func _make_model_row(v_dict: Dictionary, m_name: String, show_vendor_tag: bool) -> HBoxContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var vid: String = str(v_dict.get("id", ""))
	var v_name: String = str(v_dict.get("name", vid))
	var is_act: bool = _is_active_entry(v_dict, m_name)
	var is_fav: bool = vendor_manager.is_favorite(vid, m_name)
	var st: String = vendor_manager.get_model_status(vid, m_name) if vendor_manager != null else ""

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.clip_contents = true
	row.custom_minimum_size = Vector2.ZERO

	var m_btn: Button = Button.new()
	m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	m_btn.custom_minimum_size = Vector2(0, 30)
	m_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	m_btn.clip_text = true
	m_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var short_v: String = v_name.split("(")[0].strip_edges()
	var is_free_m: bool = VendorManager.is_free_model(v_dict, m_name)
	var status_prefix: String = ""
	var status_tip: String = ""
	if st == "ok":
		status_prefix = "🟢 "
		status_tip = " · Проверена и доступна"
	elif st == "limit":
		status_prefix = "⏳ "
		status_tip = " · Лимит запросов / нужен ключ"
	elif is_free_m:
		status_prefix = "🆓 "
		status_tip = " · Free tier"
	var label_txt: String = status_prefix + m_name
	if show_vendor_tag and short_v != "":
		label_txt = "%s · %s" % [label_txt, short_v]
	if is_act:
		label_txt = "✓ " + label_txt
	m_btn.text = label_txt
	m_btn.tooltip_text = "%s (%s)%s" % [m_name, v_name, status_tip]

	var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
	if is_act:
		normal_sb.bg_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.16)
		normal_sb.border_color = pal["accent"]
		normal_sb.set_border_width_all(1)
	else:
		normal_sb.bg_color = Color(0, 0, 0, 0)
	normal_sb.set_corner_radius_all(8)
	normal_sb.content_margin_left = 8
	normal_sb.content_margin_right = 6
	normal_sb.content_margin_top = 4
	normal_sb.content_margin_bottom = 4
	m_btn.add_theme_stylebox_override("normal", normal_sb)

	var hover_sb: StyleBoxFlat = normal_sb.duplicate()
	hover_sb.bg_color = pal["bg_subtle"]
	m_btn.add_theme_stylebox_override("hover", hover_sb)
	if is_act:
		m_btn.add_theme_color_override("font_color", pal["accent"])
	m_btn.pressed.connect(func():
		vendor_manager.set_active(vid, m_name)
		close()
		model_selected.emit(v_dict, m_name)
	)
	row.add_child(m_btn)

	var star_btn: Button = Button.new()
	star_btn.text = "★" if is_fav else "☆"
	star_btn.custom_minimum_size = Vector2(30, 30)
	star_btn.tooltip_text = "Убрать из избранного" if is_fav else "Добавить в избранное"
	var star_sb: StyleBoxFlat = StyleBoxFlat.new()
	star_sb.bg_color = Color(0, 0, 0, 0)
	star_sb.set_corner_radius_all(8)
	star_btn.add_theme_stylebox_override("normal", star_sb)
	var star_hv: StyleBoxFlat = star_sb.duplicate()
	star_hv.bg_color = pal["bg_subtle"]
	star_btn.add_theme_stylebox_override("hover", star_hv)
	star_btn.add_theme_color_override("font_color", Color("#f59e0b") if is_fav else pal["text_muted"])
	star_btn.pressed.connect(func():
		vendor_manager.toggle_favorite(vid, m_name)
		favorites_changed.emit()
		refresh_list()
	)
	row.add_child(star_btn)

	return row

func refresh_list() -> void:
	if _list_vbox == null or vendor_manager == null:
		return
	for c in _list_vbox.get_children():
		_list_vbox.remove_child(c)
		c.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()
	var q: String = _query.strip_edges().to_lower()
	var is_searching: bool = (q != "")
	var enabled_vendors: Array[Dictionary] = vendor_manager.get_enabled_vendors()

	# 1. Избранные модели (по умолчанию развёрнуты)
	var fav_entries: Array[Dictionary] = vendor_manager.get_favorite_entries_for_enabled()
	var shown_favs: Array[Dictionary] = []
	for entry in fav_entries:
		var v_d: Dictionary = entry["vendor"]
		var m_s: String = str(entry["model"])
		var v_n: String = str(v_d.get("name", "")).to_lower()
		if not is_searching or q in m_s.to_lower() or q in v_n:
			shown_favs.append(entry)

	if shown_favs.size() > 0:
		var sec_fav: VBoxContainer = VBoxContainer.new()
		sec_fav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sec_fav.clip_contents = true
		sec_fav.add_theme_constant_override("separation", 3)
		var fav_open: bool = true if is_searching else bool(_group_expanded.get("favs", true))
		sec_fav.add_child(_make_collapsible_group_header("favs", "★ Избранные модели", "", shown_favs.size(), fav_open))
		if fav_open:
			for entry in shown_favs:
				sec_fav.add_child(_make_model_row(entry["vendor"], str(entry["model"]), true))
		_list_vbox.add_child(sec_fav)

	# 2. Последние модели (по умолчанию развёрнуты)
	var rec_entries: Array[Dictionary] = vendor_manager.get_recent_entries_for_enabled()
	var shown_rec: Array[Dictionary] = []
	for entry in rec_entries:
		var v_d: Dictionary = entry["vendor"]
		var m_s: String = str(entry["model"])
		var v_n: String = str(v_d.get("name", "")).to_lower()
		if not is_searching or q in m_s.to_lower() or q in v_n:
			shown_rec.append(entry)

	if shown_rec.size() > 0:
		var sec_rec: VBoxContainer = VBoxContainer.new()
		sec_rec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sec_rec.clip_contents = true
		sec_rec.add_theme_constant_override("separation", 3)
		var rec_open: bool = true if is_searching else bool(_group_expanded.get("recent", true))
		sec_rec.add_child(_make_collapsible_group_header("recent", "🕘 Последние модели", "", shown_rec.size(), rec_open))
		if rec_open:
			for entry in shown_rec:
				sec_rec.add_child(_make_model_row(entry["vendor"], str(entry["model"]), true))
		_list_vbox.add_child(sec_rec)

	# 3. Группы подключённых провайдеров (по умолчанию свёрнуты, кроме поиска; модели без обязательного приватного ключа скрыты)
	var any_provider_shown: bool = false
	for v_dict in enabled_vendors:
		var vid: String = str(v_dict.get("id", ""))
		var v_name: String = str(v_dict.get("name", "Провайдер"))
		var v_lower: String = v_name.to_lower()
		var avail_models: Array[String] = vendor_manager.get_display_models_for_vendor(v_dict)
		if avail_models.is_empty():
			continue
		var matched_models: Array[String] = []
		for ms in avail_models:
			if not is_searching or q in ms.to_lower() or q in v_lower:
				matched_models.append(ms)

		if matched_models.is_empty():
			continue

		any_provider_shown = true
		var grp_key: String = "vendor_" + vid
		var grp_open: bool = true if is_searching else bool(_group_expanded.get(grp_key, false))
		var grp: VBoxContainer = VBoxContainer.new()
		grp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grp.clip_contents = true
		grp.add_theme_constant_override("separation", 3)
		var badge_parts: Array[String] = []
		var lim_short: String = VendorManager.get_vendor_limit_hint_short(v_dict)
		if lim_short != "":
			badge_parts.append(lim_short)
		if bool(v_dict.get("safe_12b_mode", false)):
			badge_parts.append("12B Safe")
		grp.add_child(_make_collapsible_group_header(grp_key, "🔌 " + v_name, " · ".join(badge_parts), matched_models.size(), grp_open))
		if grp_open:
			for ms in matched_models:
				grp.add_child(_make_model_row(v_dict, ms, false))
		_list_vbox.add_child(grp)

	if not any_provider_shown and shown_favs.is_empty() and shown_rec.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Нет доступных моделей по запросу.\nНастройте ключи и модели в «🔌 Провайдеры»."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_color_override("font_color", pal["text_muted"])
		_list_vbox.add_child(empty_lbl)

	if is_open:
		_position_popup(false)
		call_deferred("_position_popup", false)

func toggle_below(anchor: Control, btn: Control) -> void:
	current_anchor = anchor
	toggle_button = btn
	if is_open:
		close()
	else:
		open_popup()

func open_popup() -> void:
	_query = ""
	_build_shell()
	refresh_list()
	is_open = true
	_position_popup(false)
	visible = true
	call_deferred("_position_popup", false)
	CommonStyle.animate_popup_open(self)
	if _search_edit != null and not (OS.has_feature("android") or OS.has_feature("ios")):
		_search_edit.grab_focus()

func _position_popup(animate: bool = false) -> void:
	if not is_open:
		return
	var vp: Vector2 = get_viewport_rect().size
	var kb_h: float = CommonStyle.get_virtual_keyboard_height_ui(self)
	var top_safe: float = float(CommonStyle.get_top_safe_inset_ui(self))
	var top_y: float = maxf(top_safe + 4.0, 56.0)
	var pop_w: float = clampf(vp.x - 16.0, 140.0, 420.0)
	var left_x: float = 8.0
	if current_anchor != null and is_instance_valid(current_anchor):
		var ar: Rect2 = current_anchor.get_global_rect()
		top_y = maxf(top_safe + 4.0, ar.position.y + ar.size.y + 4.0)
	# Ширина и горизонтальная позиция выпадающего списка моделей строго равны кнопке выбора модели (toggle_button)!
	if toggle_button != null and is_instance_valid(toggle_button):
		var br: Rect2 = toggle_button.get_global_rect()
		if br.size.x > 40.0:
			pop_w = minf(br.size.x, maxf(120.0, vp.x - 8.0))
			left_x = clampf(br.position.x, 4.0, maxf(4.0, vp.x - pop_w - 4.0))
			if current_anchor == null or not is_instance_valid(current_anchor):
				top_y = maxf(top_safe + 4.0, br.position.y + br.size.y + 4.0)
	var max_h: float = maxf(140.0, vp.y - kb_h - top_y - 12.0)
	var pop_h: float = minf(max_h, ModalsStyle.MODEL_POPUP_MAX_H)
	custom_minimum_size = Vector2.ZERO
	global_position = Vector2(left_x, top_y)
	size = Vector2(pop_w, pop_h)
	if animate:
		CommonStyle.animate_popup_open(self)

func resize_popup() -> void:
	if is_open:
		_position_popup(false)

func close() -> void:
	if not is_open:
		visible = false
		return
	is_open = false
	CommonStyle.animate_popup_close(self, func():
		if not is_open:
			visible = false
	)

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
		return
	if CommonStyle.is_press_event(event):
		var m_pos: Vector2 = CommonStyle.get_event_global_pos(event)
		var in_popup: bool = get_global_rect().has_point(m_pos)
		var in_btn: bool = toggle_button != null and is_instance_valid(toggle_button) and toggle_button.get_global_rect().has_point(m_pos)
		if not in_popup and not in_btn:
			close()

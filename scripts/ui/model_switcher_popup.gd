class_name ModelSwitcherPopup
extends PanelContainer

signal model_selected(vendor: Dictionary, model_name: String)
signal favorites_changed
signal open_vendors_requested

var vendor_manager: VendorManager
var api: ApiClient
var is_open: bool = false

var current_anchor: Control = null
var toggle_button: Control = null

var _search_edit: LineEdit
var _list_vbox: VBoxContainer
var _scroll: ScrollContainer
var _query: String = ""

func _init() -> void:
	visible = false
	top_level = true
	z_index = 120

func setup(vm: VendorManager, api_client: ApiClient) -> void:
	vendor_manager = vm
	api = api_client
	_build_shell()

func _build_shell() -> void:
	for c in get_children():
		c.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 12, 10, 10, 14, 0.35 if ThemeManager.is_dark() else 0.14)
	add_theme_stylebox_override("panel", sb)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "🔍 Поиск модели или провайдера..."
	_search_edit.clear_button_enabled = true
	_search_edit.custom_minimum_size = Vector2(0, 38)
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
	CommonStyle.enable_touch_scroll(_scroll)
	root.add_child(_scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 10)
	_scroll.add_child(_list_vbox)

	var sep: HSeparator = HSeparator.new()
	root.add_child(sep)

	var footer_btn: Button = Button.new()
	footer_btn.text = "🔌 Настроить провайдеров и модели"
	footer_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_btn.clip_text = true
	footer_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer_btn.custom_minimum_size = Vector2(0, 34)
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

func _make_section_header(title_text: String, badge_text: String = "") -> HBoxContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)

	var lbl: Label = Label.new()
	lbl.text = title_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	lbl.add_theme_color_override("font_color", pal["text_muted"])
	h.add_child(lbl)

	if badge_text != "":
		var b_lbl: Label = Label.new()
		b_lbl.text = badge_text
		b_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		b_lbl.add_theme_color_override("font_color", pal["accent"])
		h.add_child(b_lbl)

	return h

func _make_model_row(v_dict: Dictionary, m_name: String, show_vendor_tag: bool) -> HBoxContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var vid: String = str(v_dict.get("id", ""))
	var v_name: String = str(v_dict.get("name", vid))
	var is_act: bool = _is_active_entry(v_dict, m_name)
	var is_fav: bool = vendor_manager.is_favorite(vid, m_name)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var m_btn: Button = Button.new()
	m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	m_btn.custom_minimum_size = Vector2(0, 32)
	m_btn.clip_text = true
	m_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var short_v: String = v_name.split("(")[0].strip_edges()
	var is_free_m: bool = VendorManager.is_free_model(v_dict, m_name)
	var label_txt: String = ("🆓 " + m_name) if is_free_m else m_name
	if show_vendor_tag and short_v != "":
		label_txt = "%s  ·  %s" % [label_txt, short_v]
	if is_act:
		label_txt = "✓ " + label_txt
	m_btn.text = label_txt
	m_btn.tooltip_text = "%s (%s)%s" % [m_name, v_name, " · Free tier" if is_free_m else ""]

	var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
	if is_act:
		normal_sb.bg_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.16)
		normal_sb.border_color = pal["accent"]
		normal_sb.set_border_width_all(1)
	else:
		normal_sb.bg_color = Color(0, 0, 0, 0)
	normal_sb.set_corner_radius_all(8)
	normal_sb.content_margin_left = 10
	normal_sb.content_margin_right = 8
	normal_sb.content_margin_top = 5
	normal_sb.content_margin_bottom = 5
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
	star_btn.custom_minimum_size = Vector2(34, 36)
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
		c.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()
	var q: String = _query.strip_edges().to_lower()
	var enabled_vendors: Array[Dictionary] = vendor_manager.get_enabled_vendors()

	# 1. Избранные модели (только подключённые провайдеры)
	var fav_entries: Array[Dictionary] = vendor_manager.get_favorite_entries_for_enabled()
	var shown_favs: Array[Dictionary] = []
	for entry in fav_entries:
		var v_d: Dictionary = entry["vendor"]
		var m_s: String = str(entry["model"])
		var v_n: String = str(v_d.get("name", "")).to_lower()
		if q == "" or q in m_s.to_lower() or q in v_n:
			shown_favs.append(entry)

	if shown_favs.size() > 0:
		var sec_fav: VBoxContainer = VBoxContainer.new()
		sec_fav.add_theme_constant_override("separation", 3)
		sec_fav.add_child(_make_section_header("★ Избранные модели"))
		for entry in shown_favs:
			sec_fav.add_child(_make_model_row(entry["vendor"], str(entry["model"]), true))
		_list_vbox.add_child(sec_fav)

	# 2. Последние модели (только подключённые провайдеры)
	var rec_entries: Array[Dictionary] = vendor_manager.get_recent_entries_for_enabled()
	var shown_rec: Array[Dictionary] = []
	for entry in rec_entries:
		var v_d: Dictionary = entry["vendor"]
		var m_s: String = str(entry["model"])
		var v_n: String = str(v_d.get("name", "")).to_lower()
		if q == "" or q in m_s.to_lower() or q in v_n:
			shown_rec.append(entry)

	if shown_rec.size() > 0:
		var sec_rec: VBoxContainer = VBoxContainer.new()
		sec_rec.add_theme_constant_override("separation", 3)
		sec_rec.add_child(_make_section_header("🕘 Последние модели"))
		for entry in shown_rec:
			sec_rec.add_child(_make_model_row(entry["vendor"], str(entry["model"]), true))
		_list_vbox.add_child(sec_rec)

	# 3. Все остальные модели с группировкой по подключённому провайдеру
	var any_provider_shown: bool = false
	for v_dict in enabled_vendors:
		var v_name: String = str(v_dict.get("name", "Провайдер"))
		var v_lower: String = v_name.to_lower()
		var models_var: Variant = v_dict.get("models", [])
		var matched_models: Array[String] = []
		if models_var is Array:
			for m in (models_var as Array):
				var ms: String = str(m).strip_edges()
				if ms == "":
					continue
				if q == "" or q in ms.to_lower() or q in v_lower:
					matched_models.append(ms)

		if matched_models.is_empty() and q != "":
			continue

		any_provider_shown = true
		var grp: VBoxContainer = VBoxContainer.new()
		grp.add_theme_constant_override("separation", 3)
		var badge_parts: Array[String] = []
		var lim_short: String = VendorManager.get_vendor_limit_hint_short(v_dict)
		if lim_short != "":
			badge_parts.append(lim_short)
		if bool(v_dict.get("safe_12b_mode", false)):
			badge_parts.append("12B Safe")
		grp.add_child(_make_section_header("🔌 " + v_name, " · ".join(badge_parts)))

		if matched_models.is_empty():
			var hint_btn: Button = Button.new()
			hint_btn.text = "Нет загруженных моделей — загрузить в «🔌 Провайдеры»"
			hint_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			hint_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hint_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
			hint_btn.add_theme_color_override("font_color", pal["text_muted"])
			hint_btn.flat = true
			hint_btn.pressed.connect(func():
				close()
				open_vendors_requested.emit()
			)
			grp.add_child(hint_btn)
		else:
			for ms in matched_models:
				grp.add_child(_make_model_row(v_dict, ms, false))

		_list_vbox.add_child(grp)

	if not any_provider_shown and shown_favs.is_empty() and shown_rec.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Нет подключённых моделей по запросу.\nВключите провайдеров и загрузите модели в «🔌 Провайдеры»."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_color_override("font_color", pal["text_muted"])
		_list_vbox.add_child(empty_lbl)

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
	CommonStyle.animate_popup_open(self)
	if _search_edit != null and not (OS.has_feature("android") or OS.has_feature("ios")):
		_search_edit.grab_focus()

func _position_popup(animate: bool = false) -> void:
	if not is_open:
		return
	var vp: Vector2 = get_viewport_rect().size
	var kb_h: float = CommonStyle.get_virtual_keyboard_height_ui(self)
	var top_safe: float = float(CommonStyle.get_top_safe_inset_ui(self))
	var max_w: float = maxf(200.0, vp.x - 16.0)
	var is_mob: bool = vp.x < 700.0
	var pop_w: float = max_w if is_mob else minf(max_w, clampf(vp.x * 0.44, 280.0, 480.0))
	var top_y: float = maxf(top_safe + 4.0, 56.0)
	var left_x: float = 8.0
	if current_anchor != null and is_instance_valid(current_anchor):
		var ar: Rect2 = current_anchor.get_global_rect()
		top_y = maxf(top_safe + 4.0, ar.position.y + ar.size.y + 6.0)
	if not is_mob and toggle_button != null and is_instance_valid(toggle_button):
		var br: Rect2 = toggle_button.get_global_rect()
		left_x = clampf(br.position.x, 8.0, maxf(8.0, vp.x - pop_w - 8.0))
	var max_h: float = maxf(140.0, vp.y - kb_h - top_y - 12.0)
	var pop_h: float = minf(max_h, ModalsStyle.MODEL_POPUP_MAX_H)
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

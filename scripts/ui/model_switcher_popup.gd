class_name ModelSwitcherPopup
extends PanelContainer

signal model_selected(vendor: Dictionary, model_name: String)
signal favorites_changed()
signal open_vendors_requested()
signal vendor_models_refreshed(vendor_id: String, base_url: String)
signal remote_refresh_vendor_requested(vendor_id: String)
signal remote_favorite_toggled(vendor_id: String, model_name: String)

var remote_mode_active: bool = false
var vendor_manager: VendorManager
var api: ApiClient
var is_open: bool = false
var current_anchor: Control = null
var toggle_button: Control = null

var _root_vbox: VBoxContainer
var _search_edit: LineEdit
var _list_vbox: VBoxContainer
var _scroll: ScrollContainer
var _query: String = ""
var _filter_mode: String = "all"
var _filter_btns: Dictionary = {}
var _active_banner_lbl: Label = null
var _locked_pos: Vector2 = Vector2.ZERO
var _locked_size: Vector2 = Vector2(260.0, 420.0)
var _group_expanded: Dictionary = {
	"favs": true,
	"recent": true
}

func _ready() -> void:
	visible = false
	top_level = true
	z_index = 95
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	custom_minimum_size = Vector2.ZERO

func setup(vm: VendorManager, api_client: ApiClient) -> void:
	vendor_manager = vm
	api = api_client

func _active_summary_text() -> String:
	if api == null:
		return "Модель не выбрана"
	var m_name: String = api.model_name.strip_edges()
	if m_name == "":
		m_name = "Не выбрана"
	var v_name: String = ""
	if vendor_manager != null:
		var mv: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
		if not mv.is_empty():
			v_name = str(mv.get("name", "")).split("(")[0].strip_edges()
	if v_name != "":
		return "%s · %s" % [m_name, v_name]
	return m_name

func _update_filter_buttons_style() -> void:
	for fk in _filter_btns.keys():
		var fb: Button = _filter_btns[fk] as Button
		if fb != null and is_instance_valid(fb):
			CommonStyle.apply_accent_button_style(fb, str(fk) == _filter_mode, 8, 4, 4)

func _measure_desired_height(max_popup_h: float) -> float:
	var chrome_h: float = 18.0
	if _root_vbox != null and is_instance_valid(_root_vbox):
		var sep: float = float(_root_vbox.get_theme_constant("separation"))
		var vis_count: int = 0
		for ch in _root_vbox.get_children():
			if not (ch is Control) or not (ch as Control).visible:
				continue
			vis_count += 1
			if ch == _scroll:
				continue
			var ch_c: Control = ch as Control
			chrome_h += maxf(ch_c.custom_minimum_size.y, ch_c.get_combined_minimum_size().y)
		if vis_count > 1:
			chrome_h += sep * float(vis_count - 1)
	var list_h: float = 64.0
	if _list_vbox != null and is_instance_valid(_list_vbox):
		list_h = maxf(48.0, _list_vbox.get_combined_minimum_size().y + 6.0)
	var desired_h: float = ceilf(chrome_h + list_h)
	return roundf(clampf(desired_h, minf(220.0, max_popup_h), max_popup_h))

func _compute_target_frame() -> Dictionary:
	var vp: Vector2 = get_viewport_rect().size
	var kb_h: float = CommonStyle.get_virtual_keyboard_height_ui(self)
	var top_safe: float = float(CommonStyle.get_top_safe_inset_ui(self))
	var top_y: float = maxf(top_safe + 4.0, 56.0)
	var pop_w: float = clampf(vp.x - 16.0, 140.0, 420.0)
	var left_x: float = 8.0
	if current_anchor != null and is_instance_valid(current_anchor):
		var ar: Rect2 = current_anchor.get_global_rect()
		top_y = maxf(top_safe + 4.0, ar.position.y + ar.size.y + 4.0)
	# Ширина и горизонтальная позиция выпадающего списка моделей строго равны кнопке выбора модели (toggle_button)
	if toggle_button != null and is_instance_valid(toggle_button):
		var br: Rect2 = toggle_button.get_global_rect()
		if br.size.x > 40.0:
			pop_w = roundf(minf(br.size.x, maxf(120.0, vp.x - 8.0)))
			left_x = roundf(clampf(br.position.x, 4.0, maxf(4.0, vp.x - pop_w - 4.0)))
			if current_anchor == null or not is_instance_valid(current_anchor):
				top_y = maxf(top_safe + 4.0, br.position.y + br.size.y + 4.0)
	# Высота растёт по содержимому вплоть до 85% доступной высоты окна (если 85% > фиксированного максимума; иначе фиксированный максимум с автоуменьшением под маленькое окно)
	var avail_below_h: float = maxf(160.0, vp.y - kb_h - top_y - 12.0)
	var fixed_max_h: float = maxf(ModalsStyle.MODEL_POPUP_MAX_H, 540.0)
	var pct85_h: float = maxf(160.0, (vp.y - kb_h) * 0.85)
	var max_popup_h: float = roundf(minf(avail_below_h, maxf(fixed_max_h, pct85_h)))
	var pop_h: float = _measure_desired_height(max_popup_h)
	return {"pos": Vector2(left_x, roundf(top_y)), "size": Vector2(pop_w, pop_h)}

func _apply_locked_frame() -> void:
	# top_level = true: используем position (не global_position!), чтобы scale анимации открытия (0.96 -> 1.0) не сдвигал список влево
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	custom_minimum_size = Vector2.ZERO
	position = _locked_pos
	size = _locked_size
	pivot_offset = Vector2(_locked_size.x * 0.5, 0.0)

func _build_shell(target_w: float) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_filter_btns.clear()

	clip_contents = false
	custom_minimum_size = Vector2.ZERO
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 12, 8, 8, 12, 0.36 if dark else 0.15)
	add_theme_stylebox_override("panel", sb)

	var root: VBoxContainer = VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.clip_contents = true
	root.custom_minimum_size = Vector2.ZERO
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	_root_vbox = root

	# Шапка с активной моделью и кнопкой закрытия
	var top_card: PanelContainer = PanelContainer.new()
	top_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_card.clip_contents = true
	top_card.custom_minimum_size = Vector2.ZERO
	var top_sb: StyleBoxFlat = StyleBoxFlat.new()
	top_sb.bg_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.14 if dark else 0.10)
	top_sb.border_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.45)
	top_sb.set_border_width_all(1)
	top_sb.set_corner_radius_all(9)
	top_sb.content_margin_left = 8
	top_sb.content_margin_right = 6
	top_sb.content_margin_top = 5
	top_sb.content_margin_bottom = 5
	top_card.add_theme_stylebox_override("panel", top_sb)
	root.add_child(top_card)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.clip_contents = true
	top_row.custom_minimum_size = Vector2.ZERO
	top_row.add_theme_constant_override("separation", 6)
	top_card.add_child(top_row)

	var top_txt: VBoxContainer = VBoxContainer.new()
	top_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_txt.clip_contents = true
	top_txt.custom_minimum_size = Vector2.ZERO
	top_txt.add_theme_constant_override("separation", 1)
	top_row.add_child(top_txt)

	var cap_lbl: Label = Label.new()
	cap_lbl.text = "Активная модель"
	cap_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap_lbl.clip_text = true
	cap_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap_lbl.add_theme_font_size_override("font_size", maxi(10, CommonStyle.caption_font_size() - 1))
	cap_lbl.add_theme_color_override("font_color", pal["text_muted"])
	top_txt.add_child(cap_lbl)

	_active_banner_lbl = Label.new()
	_active_banner_lbl.text = _active_summary_text()
	_active_banner_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_banner_lbl.clip_text = true
	_active_banner_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_active_banner_lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-1, 13))
	_active_banner_lbl.add_theme_color_override("font_color", pal["text"])
	top_txt.add_child(_active_banner_lbl)

	var close_btn: Button = Button.new()
	close_btn.text = "✕"
	close_btn.tooltip_text = "Закрыть выбор модели"
	close_btn.custom_minimum_size = Vector2(28, 28)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cl_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 7, 2, 1)
	close_btn.add_theme_stylebox_override("normal", cl_sb)
	var cl_hv: StyleBoxFlat = cl_sb.duplicate()
	cl_hv.bg_color = pal["bg_hover"]
	close_btn.add_theme_stylebox_override("hover", cl_hv)
	close_btn.add_theme_color_override("font_color", pal["text"])
	close_btn.pressed.connect(close)
	top_row.add_child(close_btn)

	# Строка поиска
	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "🔍 Поиск модели..."
	_search_edit.clear_button_enabled = true
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.custom_minimum_size = Vector2(0, 34)
	_search_edit.text = _query
	var s_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_canvas"], pal["border"], 1, 8, 8, 5)
	_search_edit.add_theme_stylebox_override("normal", s_sb)
	var s_focus: StyleBoxFlat = s_sb.duplicate()
	s_focus.border_color = pal["accent"]
	s_focus.set_border_width_all(2)
	_search_edit.add_theme_stylebox_override("focus", s_focus)
	_search_edit.text_changed.connect(func(txt: String):
		_query = txt
		refresh_list()
	)
	root.add_child(_search_edit)

	# Быстрые фильтры (компактные подписи при узкой кнопке, чтобы не распирать ширину!)
	var filter_row: HBoxContainer = HBoxContainer.new()
	filter_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_row.clip_contents = true
	filter_row.custom_minimum_size = Vector2.ZERO
	filter_row.add_theme_constant_override("separation", 4)
	root.add_child(filter_row)

	var narrow_popup: bool = target_w < 300.0
	for f_item in [
		{"id": "all", "label": "Все"},
		{"id": "favs", "label": "★ Избр." if narrow_popup else "★ Избранные"},
		{"id": "free", "label": "🆓 Free" if narrow_popup else "🆓 Бесплатные"}
	]:
		var fid: String = str(f_item["id"])
		var fbtn: Button = Button.new()
		fbtn.text = str(f_item["label"])
		fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fbtn.custom_minimum_size = Vector2(0, 30)
		fbtn.clip_text = true
		fbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		fbtn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		fbtn.pressed.connect(func():
			_filter_mode = fid
			_update_filter_buttons_style()
			refresh_list()
		)
		filter_row.add_child(fbtn)
		_filter_btns[fid] = fbtn
	_update_filter_buttons_style()

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Скрытый скроллбар исключает горизонтальный сдвиг на 12px при разворачивании/сворачивании провайдеров!
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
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
	footer_btn.text = "🔌 Провайдеры и ключи"
	footer_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_btn.clip_text = true
	footer_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer_btn.custom_minimum_size = Vector2(0, 34)
	CommonStyle.apply_accent_button_style(footer_btn, false, 8, 8, 5)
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

func _make_collapsible_group_header(group_key: String, title_text: String, subtitle_text: String, count: int, is_expanded: bool, refresh_vendor: Dictionary = {}) -> Control:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var hdr_panel: PanelContainer = PanelContainer.new()
	hdr_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_panel.clip_contents = true
	hdr_panel.custom_minimum_size = Vector2(0, 36)
	hdr_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var hsb: StyleBoxFlat = StyleBoxFlat.new()
	hsb.bg_color = Color(pal["bg_subtle"].r, pal["bg_subtle"].g, pal["bg_subtle"].b, 0.92 if dark else 0.96)
	hsb.border_color = pal["accent"] if is_expanded else Color(pal["border"].r, pal["border"].g, pal["border"].b, 0.75)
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

	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.clip_contents = true
	hdr_row.custom_minimum_size = Vector2.ZERO
	hdr_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_row.add_theme_constant_override("separation", 6)
	vbox.add_child(hdr_row)

	var arrow: String = "▾" if is_expanded else "▸"
	var title_lbl: Label = Label.new()
	title_lbl.text = "%s %s" % [arrow, title_text]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	title_lbl.add_theme_color_override("font_color", pal["text"])
	hdr_row.add_child(title_lbl)

	var cnt_panel: PanelContainer = PanelContainer.new()
	cnt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cnt_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cnt_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 6, 5, 1)
	cnt_panel.add_theme_stylebox_override("panel", cnt_sb)
	var cnt_lbl: Label = Label.new()
	cnt_lbl.text = str(count)
	cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cnt_lbl.add_theme_font_size_override("font_size", maxi(10, CommonStyle.caption_font_size() - 1))
	cnt_lbl.add_theme_color_override("font_color", pal["accent"] if is_expanded else pal["text_muted"])
	cnt_panel.add_child(cnt_lbl)
	hdr_row.add_child(cnt_panel)

	if subtitle_text.strip_edges() != "":
		var sub_lbl: Label = Label.new()
		sub_lbl.text = subtitle_text.strip_edges()
		sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub_lbl.clip_text = true
		sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.add_theme_font_size_override("font_size", maxi(10, CommonStyle.caption_font_size() - 1))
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

	if refresh_vendor.is_empty():
		return hdr_panel

	var wrap: HBoxContainer = HBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 4)
	hdr_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_child(hdr_panel)

	var ref_btn: Button = Button.new()
	ref_btn.text = ""
	ref_btn.custom_minimum_size = Vector2(32, 32)
	ref_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ref_btn.focus_mode = Control.FOCUS_NONE
	ref_btn.tooltip_text = "Обновить список моделей и сбросить кэш автоопределения режимов"
	IconManager.apply_button_icon(ref_btn, "refresh", 15, pal["accent"])
	ref_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var r_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_canvas"], pal["border"], 1, 8, 4, 4)
	var r_hv: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_hover"], pal["accent"], 1, 8, 4, 4)
	ref_btn.add_theme_stylebox_override("normal", r_sb)
	ref_btn.add_theme_stylebox_override("hover", r_hv)
	ref_btn.add_theme_stylebox_override("pressed", r_hv)
	ref_btn.add_theme_stylebox_override("disabled", r_sb)
	var rv_copy: Dictionary = refresh_vendor
	ref_btn.pressed.connect(func():
		_refresh_vendor_models_inline(rv_copy, ref_btn)
	)
	wrap.add_child(ref_btn)
	return wrap

func _refresh_vendor_models_inline(v_dict: Dictionary, btn: Button) -> void:
	if vendor_manager == null or v_dict.is_empty():
		return
	var vid: String = str(v_dict.get("id", ""))
	if remote_mode_active:
		remote_refresh_vendor_requested.emit(vid)
		return
	var v_url: String = str(v_dict.get("base_url", ""))
	var v_name: String = str(v_dict.get("name", vid))
	if is_instance_valid(btn):
		btn.disabled = true
		btn.tooltip_text = "Обновление моделей (%s)..." % v_name
	if api != null:
		api.clear_provider_caches(v_url)
	var temp_api: ApiClient = ApiClient.new()
	temp_api.base_url = v_url
	temp_api.provider = str(v_dict.get("protocol", "auto"))
	temp_api.auth_token = str(v_dict.get("auth_token", ""))
	temp_api.clear_provider_caches(v_url)
	var res: Dictionary = await temp_api.fetch_models(get_tree())
	if api != null:
		api.reload_caches()
	if is_instance_valid(btn):
		btn.disabled = false
		btn.tooltip_text = "Обновить список моделей и сбросить кэш автоопределения режимов"
	if res.has("models") and res["models"] is Array and (res["models"] as Array).size() > 0:
		vendor_manager.set_vendor_models(vid, res["models"] as Array)
		_group_expanded["vendor_" + vid] = true
		vendor_models_refreshed.emit(vid, v_url)
		refresh_list()
	else:
		vendor_models_refreshed.emit(vid, v_url)

func _make_model_row(v_dict: Dictionary, m_name: String, show_vendor_tag: bool) -> HBoxContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var vid: String = str(v_dict.get("id", ""))
	var v_name: String = str(v_dict.get("name", vid))
	var is_act: bool = _is_active_entry(v_dict, m_name)
	var is_fav: bool = vendor_manager.is_favorite(vid, m_name)
	var st: String = vendor_manager.get_model_status(vid, m_name) if vendor_manager != null else ""

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.clip_contents = true
	row.custom_minimum_size = Vector2(0, 36)

	var m_btn: Button = Button.new()
	m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	m_btn.custom_minimum_size = Vector2(0, 36)
	m_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	m_btn.clip_text = true
	m_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	m_btn.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-1, 13))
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
		status_tip = " · Бесплатный тариф"
	var label_txt: String = status_prefix + m_name
	if show_vendor_tag and short_v != "":
		label_txt = "%s · %s" % [label_txt, short_v]
	if is_act:
		label_txt = "✓ " + label_txt
	m_btn.text = label_txt
	m_btn.tooltip_text = "%s (%s)%s" % [m_name, v_name, status_tip]

	var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
	if is_act:
		normal_sb.bg_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.20 if dark else 0.14)
		normal_sb.border_color = pal["accent"]
		normal_sb.set_border_width_all(1)
	else:
		normal_sb.bg_color = Color(pal["bg_canvas"].r, pal["bg_canvas"].g, pal["bg_canvas"].b, 0.55 if dark else 0.72)
		normal_sb.border_color = Color(pal["border"].r, pal["border"].g, pal["border"].b, 0.45)
		normal_sb.set_border_width_all(1)
	normal_sb.set_corner_radius_all(8)
	normal_sb.content_margin_left = 8
	normal_sb.content_margin_right = 6
	normal_sb.content_margin_top = 5
	normal_sb.content_margin_bottom = 5
	m_btn.add_theme_stylebox_override("normal", normal_sb)

	var hover_sb: StyleBoxFlat = normal_sb.duplicate()
	hover_sb.bg_color = pal["bg_hover"]
	hover_sb.border_color = pal["accent"]
	m_btn.add_theme_stylebox_override("hover", hover_sb)
	var pressed_sb: StyleBoxFlat = hover_sb.duplicate()
	m_btn.add_theme_stylebox_override("pressed", pressed_sb)
	m_btn.add_theme_color_override("font_color", pal["accent"] if is_act else pal["text"])
	m_btn.add_theme_color_override("font_hover_color", pal["text"])
	m_btn.pressed.connect(func():
		vendor_manager.set_active(vid, m_name)
		close()
		model_selected.emit(v_dict, m_name)
	)
	row.add_child(m_btn)

	var star_btn: Button = Button.new()
	star_btn.text = "★" if is_fav else "☆"
	star_btn.custom_minimum_size = Vector2(32, 36)
	star_btn.tooltip_text = "Убрать из избранного" if is_fav else "Добавить в избранное"
	var star_sb: StyleBoxFlat = StyleBoxFlat.new()
	star_sb.bg_color = Color(0.96, 0.62, 0.04, 0.14) if is_fav else Color(pal["bg_canvas"].r, pal["bg_canvas"].g, pal["bg_canvas"].b, 0.45)
	star_sb.border_color = Color(0.96, 0.62, 0.04, 0.45) if is_fav else Color(pal["border"].r, pal["border"].g, pal["border"].b, 0.40)
	star_sb.set_border_width_all(1)
	star_sb.set_corner_radius_all(8)
	star_btn.add_theme_stylebox_override("normal", star_sb)
	var star_hv: StyleBoxFlat = star_sb.duplicate()
	star_hv.bg_color = pal["bg_hover"]
	star_btn.add_theme_stylebox_override("hover", star_hv)
	star_btn.add_theme_color_override("font_color", Color("#f59e0b") if is_fav else pal["text_muted"])
	star_btn.pressed.connect(func():
		vendor_manager.toggle_favorite(vid, m_name)
		favorites_changed.emit()
		if remote_mode_active:
			remote_favorite_toggled.emit(vid, m_name)
		refresh_list()
	)
	row.add_child(star_btn)

	return row

func refresh_list() -> void:
	if _list_vbox == null or vendor_manager == null:
		return
	var prev_scroll_y: int = _scroll.scroll_vertical if (_scroll != null and is_instance_valid(_scroll)) else 0
	if _active_banner_lbl != null and is_instance_valid(_active_banner_lbl):
		_active_banner_lbl.text = _active_summary_text()
	for c in _list_vbox.get_children():
		_list_vbox.remove_child(c)
		c.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()
	var q: String = _query.strip_edges().to_lower()
	var is_searching: bool = (q != "")
	var only_favs: bool = (_filter_mode == "favs")
	var only_free: bool = (_filter_mode == "free")
	var enabled_vendors: Array[Dictionary] = vendor_manager.get_enabled_vendors()

	# 1. Избранные модели
	var fav_entries: Array[Dictionary] = vendor_manager.get_favorite_entries_for_enabled()
	var shown_favs: Array[Dictionary] = []
	for entry in fav_entries:
		var v_d: Dictionary = entry["vendor"]
		var m_s: String = str(entry["model"])
		var v_n: String = str(v_d.get("name", "")).to_lower()
		if only_free and not VendorManager.is_free_model(v_d, m_s):
			continue
		if not is_searching or q in m_s.to_lower() or q in v_n:
			shown_favs.append(entry)

	if shown_favs.size() > 0:
		var sec_fav: VBoxContainer = VBoxContainer.new()
		sec_fav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sec_fav.clip_contents = true
		sec_fav.custom_minimum_size = Vector2.ZERO
		sec_fav.add_theme_constant_override("separation", 4)
		var fav_open: bool = true if (is_searching or only_favs) else bool(_group_expanded.get("favs", true))
		sec_fav.add_child(_make_collapsible_group_header("favs", "★ Избранные модели", "", shown_favs.size(), fav_open))
		if fav_open:
			for entry in shown_favs:
				sec_fav.add_child(_make_model_row(entry["vendor"], str(entry["model"]), true))
		_list_vbox.add_child(sec_fav)

	# 2. Последние модели
	var shown_rec: Array[Dictionary] = []
	if not only_favs:
		var rec_entries: Array[Dictionary] = vendor_manager.get_recent_entries_for_enabled()
		for entry in rec_entries:
			var v_d: Dictionary = entry["vendor"]
			var m_s: String = str(entry["model"])
			var v_n: String = str(v_d.get("name", "")).to_lower()
			if only_free and not VendorManager.is_free_model(v_d, m_s):
				continue
			if not is_searching or q in m_s.to_lower() or q in v_n:
				shown_rec.append(entry)

	if shown_rec.size() > 0:
		var sec_rec: VBoxContainer = VBoxContainer.new()
		sec_rec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sec_rec.clip_contents = true
		sec_rec.custom_minimum_size = Vector2.ZERO
		sec_rec.add_theme_constant_override("separation", 4)
		var rec_open: bool = true if is_searching else bool(_group_expanded.get("recent", true))
		sec_rec.add_child(_make_collapsible_group_header("recent", "🕘 Последние модели", "", shown_rec.size(), rec_open))
		if rec_open:
			for entry in shown_rec:
				sec_rec.add_child(_make_model_row(entry["vendor"], str(entry["model"]), true))
		_list_vbox.add_child(sec_rec)

	# 3. Группы подключённых провайдеров
	var any_provider_shown: bool = false
	if not only_favs:
		for v_dict in enabled_vendors:
			var vid: String = str(v_dict.get("id", ""))
			var v_name: String = str(v_dict.get("name", "Провайдер"))
			var v_lower: String = v_name.to_lower()
			var avail_models: Array[String] = vendor_manager.get_display_models_for_vendor(v_dict)
			var matched_models: Array[String] = []
			for ms in avail_models:
				if only_free and not VendorManager.is_free_model(v_dict, ms):
					continue
				if not is_searching or q in ms.to_lower() or q in v_lower:
					matched_models.append(ms)

			if matched_models.is_empty():
				if is_searching or only_free:
					continue

			any_provider_shown = true
			var grp_key: String = "vendor_" + vid
			var grp_open: bool = true if (is_searching or only_free) else bool(_group_expanded.get(grp_key, false))
			var grp: VBoxContainer = VBoxContainer.new()
			grp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grp.clip_contents = true
			grp.custom_minimum_size = Vector2.ZERO
			grp.add_theme_constant_override("separation", 4)
			var badge_parts: Array[String] = []
			var lim_short: String = VendorManager.get_vendor_limit_hint_short(v_dict)
			if lim_short != "":
				badge_parts.append(lim_short)
			if bool(v_dict.get("safe_12b_mode", false)):
				badge_parts.append("12B Safe")
			grp.add_child(_make_collapsible_group_header(grp_key, v_name, " · ".join(badge_parts), matched_models.size(), grp_open, v_dict))
			if grp_open:
				for ms in matched_models:
					grp.add_child(_make_model_row(v_dict, ms, false))
			_list_vbox.add_child(grp)

	if not any_provider_shown and shown_favs.is_empty() and shown_rec.is_empty():
		var empty_lbl: Label = Label.new()
		if only_favs:
			empty_lbl.text = "В избранном пока нет моделей.
Нажмите ☆ рядом с нужной моделью на вкладке «Все»."
		elif only_free:
			empty_lbl.text = "Нет бесплатных моделей по запросу.
Подключите провайдеров в «🔌 Провайдеры и ключи»."
		else:
			empty_lbl.text = "Нет доступных моделей по запросу.
Настройте ключи и модели в «🔌 Провайдеры и ключи»."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_color_override("font_color", pal["text_muted"])
		_list_vbox.add_child(empty_lbl)

	if is_open:
		var frame_now: Dictionary = _compute_target_frame()
		_locked_pos = frame_now["pos"]
		_locked_size = frame_now["size"]
		_apply_locked_frame()
		call_deferred("_restore_scroll_and_lock", prev_scroll_y)

func _restore_scroll_and_lock(scroll_y: int) -> void:
	if not is_open:
		return
	var frame_post: Dictionary = _compute_target_frame()
	_locked_pos = frame_post["pos"]
	_locked_size = frame_post["size"]
	_apply_locked_frame()
	if _scroll != null and is_instance_valid(_scroll):
		_scroll.scroll_vertical = maxi(0, scroll_y)

func toggle_below(anchor: Control, btn: Control) -> void:
	current_anchor = anchor
	toggle_button = btn
	if is_open:
		close()
	else:
		open_popup()

func open_popup() -> void:
	_query = ""
	var pre_frame: Dictionary = _compute_target_frame()
	_locked_pos = pre_frame["pos"]
	_locked_size = pre_frame["size"]
	_build_shell(_locked_size.x)
	refresh_list()
	var fit_frame: Dictionary = _compute_target_frame()
	_locked_pos = fit_frame["pos"]
	_locked_size = fit_frame["size"]
	is_open = true
	scale = Vector2.ONE
	_apply_locked_frame()
	visible = true
	CommonStyle.animate_popup_open(self)
	call_deferred("_position_popup", false)
	if _search_edit != null and not (OS.has_feature("android") or OS.has_feature("ios")):
		_search_edit.grab_focus()

func _position_popup(animate: bool = false) -> void:
	if not is_open:
		return
	var frame: Dictionary = _compute_target_frame()
	_locked_pos = frame["pos"]
	_locked_size = frame["size"]
	_apply_locked_frame()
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

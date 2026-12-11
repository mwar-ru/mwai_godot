class_name VendorsModal
extends Control

signal vendor_applied(vendor: Dictionary, model_name: String)
signal vendors_changed

const PROTOCOLS: Array[String] = ["openai", "openai-responses", "ollama", "anthropic", "gemini", "azure-openai", "f5ai"]
const PROTOCOL_LABELS: Dictionary = {
	"openai": "OpenAI Chat",
	"openai-responses": "OpenAI Responses",
	"ollama": "Ollama (/api/chat)",
	"anthropic": "Anthropic",
	"gemini": "Google Gemini",
	"azure-openai": "Azure OpenAI",
	"f5ai": "F5AI"
}
const MAX_DROPDOWN_ROWS: int = 150

var vendor_manager: VendorManager = null
var _backdrop: ColorRect = null
var _header: HBoxContainer = null
var _scroll: ScrollContainer = null
var _list_vbox: VBoxContainer = null
var _status_label: Label = null
var _panel: PanelContainer = null
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _open_dropdown_vid: String = ""
var _dropdown_queries: Dictionary = {}
var _last_was_narrow: bool = false
var _is_closing: bool = false
var _opening_pending: bool = false
var _open_seq: int = 0
var _fit_seq: int = 0
var _proto_opts: Array[OptionButton] = []

func _init() -> void:
	visible = false
	top_level = true
	z_index = 200
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	var vp_node: Viewport = get_viewport()
	if vp_node != null and not vp_node.size_changed.is_connected(_on_viewport_size_changed):
		vp_node.size_changed.connect(_on_viewport_size_changed)

func _on_viewport_size_changed() -> void:
	if visible and _panel != null:
		resize_modal()

func setup(p_vendor_manager: VendorManager) -> void:
	vendor_manager = p_vendor_manager

func _build_shell() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.0, 0.0, 0.0, 0.58)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(func(ev: InputEvent):
		if _is_any_option_popup_open():
			return
		if CommonStyle.is_press_event(ev):
			close_modal()
	)
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.clip_contents = true
	_panel.custom_minimum_size = Vector2.ZERO
	_panel.anchor_left = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 0.0
	_apply_panel_style(_panel, false)
	add_child(_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.clip_contents = true
	root_vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(root_vbox)

	# Адаптивный заголовок модального окна (не распирает мобильный экран)
	var header: HBoxContainer = HBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("separation", 6)
	_header = header

	var title_vbox: VBoxContainer = VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.custom_minimum_size = Vector2(96, 0)
	_title_lbl = Label.new()
	_title_lbl.text = "🔌 Провайдеры и модели"
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.custom_minimum_size = Vector2(0, 0)
	_title_lbl.add_theme_font_size_override("font_size", CommonStyle.heading_font_size())
	title_vbox.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "Выбирайте модели через поиск и закрепляйте ★ избранные"
	_sub_lbl.add_theme_color_override("font_color", ThemeManager.get_palette()["text_muted"])
	_sub_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_lbl.custom_minimum_size = Vector2(0, 0)
	title_vbox.add_child(_sub_lbl)
	header.add_child(title_vbox)

	var hdr_btns: HBoxContainer = HBoxContainer.new()
	hdr_btns.add_theme_constant_override("separation", 4)
	hdr_btns.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var add_btn: Button = Button.new()
	add_btn.text = "+ Добавить"
	add_btn.custom_minimum_size = Vector2(0, 34)
	add_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	add_btn.pressed.connect(_on_add_vendor_pressed)
	hdr_btns.add_child(add_btn)

	var close_btn: Button = Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(34, 34)
	close_btn.pressed.connect(close_modal)
	hdr_btns.add_child(close_btn)
	header.add_child(hdr_btns)

	root_vbox.add_child(header)

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.visible = false
	_status_label.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_status_label)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.custom_minimum_size = Vector2.ZERO
	scroll.clip_contents = true
	CommonStyle.enable_touch_scroll(scroll)
	root_vbox.add_child(scroll)
	_scroll = scroll

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(_list_vbox)

func _apply_panel_style(panel: PanelContainer, is_narrow: bool = false) -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var pad: int = 10 if is_narrow else 16
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = pal["bg_canvas"]
	sb.border_color = pal["border"]
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = 10 if is_narrow else 14
	sb.content_margin_bottom = 10 if is_narrow else 14
	panel.add_theme_stylebox_override("panel", sb)

func _kill_panel_tween() -> void:
	for ctrl in [_backdrop, _panel]:
		if ctrl != null and is_instance_valid(ctrl) and ctrl.has_meta("_mw_anim_tween"):
			var prev: Variant = ctrl.get_meta("_mw_anim_tween")
			if prev is Tween and (prev as Tween).is_valid():
				(prev as Tween).kill()
			ctrl.remove_meta("_mw_anim_tween")

func open_modal() -> void:
	var was_visible: bool = visible and not _is_closing and _panel != null
	_is_closing = false
	_open_seq += 1
	var my_seq: int = _open_seq
	if _panel == null:
		_build_shell()
	if _title_lbl != null and is_instance_valid(_title_lbl):
		_title_lbl.add_theme_font_size_override("font_size", CommonStyle.heading_font_size())
	if _sub_lbl != null and is_instance_valid(_sub_lbl):
		_sub_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		_sub_lbl.add_theme_color_override("font_color", ThemeManager.get_palette()["text_muted"])
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	visible = true
	if not was_visible:
		_opening_pending = true
		_kill_panel_tween()
		if _backdrop != null and is_instance_valid(_backdrop):
			_backdrop.modulate.a = 0.0
		if _panel != null and is_instance_valid(_panel):
			_panel.modulate.a = 0.0
			_panel.scale = Vector2.ONE
	_apply_modal_frame(false)
	refresh_list()
	if was_visible:
		_schedule_content_fit()
	else:
		_finish_open_after_layout(my_seq)

func _finish_open_after_layout(seq: int) -> void:
	await get_tree().process_frame
	if seq != _open_seq or not visible or _is_closing or not is_instance_valid(self):
		return
	# После первого прохода вёрстки ширина заголовка/карточек устаканена — сбрасываем возможный стартовый перерост
	_apply_modal_frame(false)
	await get_tree().process_frame
	if seq != _open_seq or not visible or _is_closing or not is_instance_valid(self):
		return
	_opening_pending = false
	_apply_modal_frame(true)
	CommonStyle.animate_modal_open(_backdrop, _panel)

func _schedule_content_fit() -> void:
	if not visible or _is_closing or _opening_pending or _panel == null or not is_inside_tree():
		return
	_fit_seq += 1
	var seq: int = _fit_seq
	_run_deferred_content_fit(seq)

func _is_any_option_popup_open() -> bool:
	for opt in _proto_opts:
		if opt != null and is_instance_valid(opt):
			var pop: PopupMenu = opt.get_popup()
			if pop != null and pop.visible:
				return true
	return false

func _run_deferred_content_fit(seq: int) -> void:
	await get_tree().process_frame
	if seq != _fit_seq or not visible or _is_closing or _opening_pending or not is_instance_valid(self):
		return
	if _is_any_option_popup_open():
		return
	_apply_modal_frame(true)

func close_modal() -> void:
	if _is_closing:
		return
	_open_seq += 1
	_fit_seq += 1
	_opening_pending = false
	_is_closing = true
	_open_dropdown_vid = ""
	if _panel == null or not is_instance_valid(_panel) or _panel.modulate.a < 0.05:
		_kill_panel_tween()
		_is_closing = false
		visible = false
		return
	CommonStyle.animate_modal_close(_backdrop, _panel, func():
		_is_closing = false
		visible = false
	)

func _is_narrow_layout() -> bool:
	var vp: Vector2 = get_viewport_rect().size
	var ui_mult: float = maxf(1.0, float(ThemeManager.last_font_size) / 14.0)
	return vp.x < (560.0 * ui_mult)

func _measure_desired_height(is_narrow: bool) -> float:
	if _panel == null or _header == null or _list_vbox == null:
		return 0.0
	var pad_v: float = (20.0 if is_narrow else 28.0) + 4.0
	var header_h: float = clampf(_header.get_combined_minimum_size().y, 36.0, 220.0)
	var status_h: float = 0.0
	if _status_label != null and _status_label.visible:
		status_h = maxf(20.0, _status_label.get_combined_minimum_size().y) + 8.0
	var list_h: float = _list_vbox.get_combined_minimum_size().y
	var sum_h: float = 0.0
	var visible_cards: int = 0
	for ch in _list_vbox.get_children():
		if ch is Control and (ch as Control).visible:
			var cc: Control = ch as Control
			sum_h += maxf(cc.size.y, cc.get_combined_minimum_size().y)
			visible_cards += 1
	if visible_cards > 1:
		sum_h += float(visible_cards - 1) * 10.0
	list_h = maxf(list_h, sum_h)
	if list_h <= 1.0:
		return 0.0
	return ceilf(pad_v + header_h + status_h + 8.0 + list_h + 8.0)

func _apply_modal_frame(fit_content: bool = true) -> void:
	if _panel == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		return
	position = Vector2.ZERO
	size = vp
	if _backdrop != null and is_instance_valid(_backdrop):
		_backdrop.position = Vector2.ZERO
		_backdrop.size = vp
	var kb_h: float = CommonStyle.get_virtual_keyboard_height_ui(self)
	var top_safe: float = float(CommonStyle.get_top_safe_inset_ui(self))
	var is_narrow: bool = _is_narrow_layout()
	var usable_h: float = maxf(160.0, vp.y - kb_h - top_safe)
	var w: float = ModalsStyle.compute_modal_width(vp.x)
	var max_h: float = ModalsStyle.compute_modal_max_height(usable_h, kb_h)
	var h: float = max_h
	if fit_content:
		var desired_h: float = _measure_desired_height(is_narrow)
		if desired_h > 10.0:
			h = clampf(desired_h, minf(220.0, max_h), max_h)
	_apply_panel_style(_panel, is_narrow)
	_panel.custom_minimum_size = Vector2.ZERO
	_panel.anchor_left = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 0.0
	var pos_x: float = maxf(4.0, floorf((vp.x - w) * 0.5))
	var pos_y: float = top_safe if (kb_h > 0.0 or h >= usable_h - 2.0) else (top_safe + maxf(0.0, floorf((usable_h - h) * 0.5)))
	_panel.position = Vector2(pos_x, pos_y)
	_panel.size = Vector2(w, h)
	_panel.pivot_offset = Vector2(w * 0.5, h * 0.5)

func resize_modal() -> void:
	if _panel == null:
		return
	if _opening_pending:
		_apply_modal_frame(false)
		return
	if not _is_closing:
		_kill_panel_tween()
		_panel.scale = Vector2.ONE
		_panel.modulate.a = 1.0
		if _backdrop != null and is_instance_valid(_backdrop):
			_backdrop.modulate.a = 1.0
	_apply_modal_frame(true)
	var is_narrow: bool = _is_narrow_layout()
	if visible and is_narrow != _last_was_narrow:
		_last_was_narrow = is_narrow
		refresh_list()
	_schedule_content_fit()

func _input(event: InputEvent) -> void:
	if not visible or _is_closing:
		return
	if _is_any_option_popup_open():
		return
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		if _open_dropdown_vid != "":
			_open_dropdown_vid = ""
			refresh_list()
		else:
			close_modal()
		get_viewport().set_input_as_handled()
		return
	# Закрытие по клику/тапу вне окна обрабатывается через _backdrop.gui_input (не конфликтует с PopupMenu)

func _show_status(msg: String, is_err: bool = false) -> void:
	if _status_label == null:
		return
	_status_label.text = msg
	_status_label.visible = msg != ""
	var pal_st: Dictionary = ThemeManager.get_palette()
	var err_c: Color = Color("#f87171") if ThemeManager.is_dark() else Color("#dc2626")
	_status_label.add_theme_color_override("font_color", err_c if is_err else pal_st["accent"])
	_schedule_content_fit()

func _on_add_vendor_pressed() -> void:
	if vendor_manager == null:
		return
	vendor_manager.add_custom_vendor("Новый провайдер", "http://127.0.0.1:8080/v1", "openai")
	vendors_changed.emit()
	refresh_list()
	_show_status("Добавлен новый провайдер. Укажите URL, ключ и нажмите «🔄 Модели».")

func _get_vendor_favorite_models(vid: String, v_url: String) -> Array[String]:
	var res: Array[String] = []
	if vendor_manager == null:
		return res
	var seen: Dictionary = {}
	for f in vendor_manager.favorites:
		var f_key: String = str(f.get("vendor_id", ""))
		var f_model: String = str(f.get("model", "")).strip_edges()
		if f_model == "" or seen.has(f_model):
			continue
		if vendor_manager.is_favorite(vid, f_model) or (v_url != "" and vendor_manager.is_favorite(v_url, f_model)):
			if f_key == vid or (v_url != "" and f_key.strip_edges().rstrip("/").to_lower() == v_url.strip_edges().rstrip("/").to_lower()) or vendor_manager.get_vendor_by_id(f_key).get("id", "") == vid:
				seen[f_model] = true
				res.append(f_model)
	return res

func _populate_vendor_favorites(vid: String, v_url: String, is_active: bool, favs_host: VBoxContainer, dropdown_list: VBoxContainer, models_arr: Array, pal: Dictionary) -> void:
	for ch in favs_host.get_children():
		favs_host.remove_child(ch)
		ch.queue_free()

	var fav_models: Array[String] = _get_vendor_favorite_models(vid, v_url)
	if fav_models.is_empty():
		var hint: Label = Label.new()
		hint.text = "★ Избранных моделей пока нет — найдите модель в списке выше и нажмите ☆"
		hint.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		hint.add_theme_color_override("font_color", pal["text_muted"])
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		favs_host.add_child(hint)
		return

	var fav_lbl: Label = Label.new()
	fav_lbl.text = "★ Избранные модели (%d):" % fav_models.size()
	fav_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	fav_lbl.add_theme_color_override("font_color", Color("#f59e0b"))
	favs_host.add_child(fav_lbl)

	var fav_flow: HFlowContainer = HFlowContainer.new()
	fav_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fav_flow.add_theme_constant_override("h_separation", 6)
	fav_flow.add_theme_constant_override("v_separation", 6)
	for m_name in fav_models:
		var chip: HBoxContainer = HBoxContainer.new()
		chip.add_theme_constant_override("separation", 2)

		var m_btn: Button = Button.new()
		m_btn.text = "★ " + ("🆓 " if VendorManager.is_free_model_by_id(vid, v_url, m_name) else "") + m_name
		m_btn.custom_minimum_size = Vector2(0, 28)
		m_btn.tooltip_text = "Выбрать модель " + m_name
		if is_active and m_name == vendor_manager.active_model:
			m_btn.add_theme_color_override("font_color", pal["accent"])
			m_btn.add_theme_color_override("font_hover_color", pal["accent"])
		m_btn.pressed.connect(func():
			_activate_vendor(vid, m_name)
		)
		chip.add_child(m_btn)

		var rm_btn: Button = Button.new()
		rm_btn.text = "✕"
		rm_btn.custom_minimum_size = Vector2(26, 28)
		rm_btn.tooltip_text = "Убрать из избранного"
		rm_btn.pressed.connect(func():
			vendor_manager.toggle_favorite(vid, m_name)
			vendors_changed.emit()
			_populate_vendor_favorites(vid, v_url, is_active, favs_host, dropdown_list, models_arr, pal)
			if is_instance_valid(dropdown_list) and _open_dropdown_vid == vid:
				_populate_vendor_dropdown(vid, v_url, is_active, models_arr, str(_dropdown_queries.get(vid, "")), dropdown_list, favs_host, pal)
		)
		chip.add_child(rm_btn)
		fav_flow.add_child(chip)
	favs_host.add_child(fav_flow)

func _populate_vendor_dropdown(vid: String, v_url: String, is_active: bool, models_arr: Array, query: String, dropdown_list: VBoxContainer, favs_host: VBoxContainer, pal: Dictionary) -> void:
	for ch in dropdown_list.get_children():
		dropdown_list.remove_child(ch)
		ch.queue_free()

	var q: String = query.strip_edges().to_lower()
	var matched: Array[String] = []
	for item in models_arr:
		var m_str: String = str(item)
		if q == "" or m_str.to_lower().contains(q):
			matched.append(m_str)

	var count_lbl: Label = Label.new()
	if matched.size() > MAX_DROPDOWN_ROWS:
		count_lbl.text = "Показаны первые %d из %d моделей — уточните поиск для фильтрации" % [MAX_DROPDOWN_ROWS, matched.size()]
	else:
		count_lbl.text = "Найдено моделей: %d из %d · клик выбирает модель, ☆ добавляет в избранное" % [matched.size(), models_arr.size()]
	count_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	count_lbl.add_theme_color_override("font_color", pal["text_muted"])
	count_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dropdown_list.add_child(count_lbl)

	if matched.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Модели по запросу не найдены."
		empty_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		empty_lbl.add_theme_color_override("font_color", pal["text_muted"])
		dropdown_list.add_child(empty_lbl)
		return

	var shown_limit: int = mini(matched.size(), MAX_DROPDOWN_ROWS)
	for mi in range(shown_limit):
		var m_name: String = matched[mi]
		var is_cur: bool = is_active and m_name == vendor_manager.active_model
		var is_fav: bool = vendor_manager.is_favorite(vid, m_name) or (v_url != "" and vendor_manager.is_favorite(v_url, m_name))

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)

		var st_m: String = vendor_manager.get_model_status(vid, m_name) if vendor_manager != null else ""
		var st_ico: String = "🟢 " if st_m == "ok" else ("⏳ " if st_m == "limit" else ("🆓 " if VendorManager.is_free_model_by_id(vid, v_url, m_name) else ""))
		var pick_btn: Button = Button.new()
		pick_btn.text = ("✓ " if is_cur else "") + st_ico + m_name
		pick_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick_btn.clip_text = true
		pick_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pick_btn.custom_minimum_size = Vector2(0, 30)
		pick_btn.tooltip_text = m_name
		if is_cur:
			pick_btn.add_theme_color_override("font_color", pal["accent"])
			pick_btn.add_theme_color_override("font_hover_color", pal["accent"])
		pick_btn.pressed.connect(func():
			_open_dropdown_vid = ""
			_activate_vendor(vid, m_name)
		)
		row.add_child(pick_btn)

		var star_btn: Button = Button.new()
		star_btn.text = "★" if is_fav else "☆"
		star_btn.custom_minimum_size = Vector2(32, 30)
		star_btn.tooltip_text = "Убрать из избранного" if is_fav else "Добавить в избранное"
		if is_fav:
			var star_col: Color = Color("#f59e0b") if ThemeManager.is_dark() else Color("#b45309")
			star_btn.add_theme_color_override("font_color", star_col)
			star_btn.add_theme_color_override("font_hover_color", star_col)
		star_btn.pressed.connect(func():
			vendor_manager.toggle_favorite(vid, m_name)
			vendors_changed.emit()
			_populate_vendor_dropdown(vid, v_url, is_active, models_arr, str(_dropdown_queries.get(vid, "")), dropdown_list, favs_host, pal)
			_populate_vendor_favorites(vid, v_url, is_active, favs_host, dropdown_list, models_arr, pal)
		)
		row.add_child(star_btn)
		dropdown_list.add_child(row)

func refresh_list() -> void:
	if _list_vbox == null or vendor_manager == null:
		return
	_proto_opts.clear()
	for child in _list_vbox.get_children():
		_list_vbox.remove_child(child)
		child.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()
	var is_narrow: bool = _is_narrow_layout()
	_last_was_narrow = is_narrow
	for v_dict in vendor_manager.vendors:
		var vid: String = str(v_dict.get("id", ""))
		var v_url: String = str(v_dict.get("base_url", ""))
		var is_active: bool = (vid == vendor_manager.active_vendor_id)

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var csb: StyleBoxFlat = StyleBoxFlat.new()
		csb.bg_color = pal["bg_panel"]
		csb.border_color = pal["accent"] if is_active else pal["border"]
		csb.set_border_width_all(2 if is_active else 1)
		csb.set_corner_radius_all(10)
		csb.content_margin_left = 12
		csb.content_margin_right = 12
		csb.content_margin_top = 10
		csb.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel", csb)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 8)

		# Строка 1: Вкл/Выкл + Имя + Выбрать + Удалить
		var row1: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
		row1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row1.add_theme_constant_override("separation", 6)
		var row1_top: HBoxContainer = HBoxContainer.new()
		row1_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row1_top.add_theme_constant_override("separation", 6)
		var row1_acts: HBoxContainer = HBoxContainer.new()
		row1_acts.add_theme_constant_override("separation", 6)

		var en_cb: CheckBox = CheckBox.new()
		en_cb.button_pressed = bool(v_dict.get("enabled", false))
		en_cb.tooltip_text = "Включить или выключить провайдера"
		en_cb.toggled.connect(func(pressed: bool):
			vendor_manager.toggle_vendor(vid, pressed)
			vendors_changed.emit()
		)
		row1_top.add_child(en_cb)

		var name_edit: LineEdit = LineEdit.new()
		name_edit.text = str(v_dict.get("name", vid))
		name_edit.placeholder_text = "Название провайдера"
		name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_edit.custom_minimum_size = Vector2(0, 34)
		name_edit.text_changed.connect(func(t: String):
			vendor_manager.update_vendor(vid, {"name": t})
			vendors_changed.emit()
		)
		row1_top.add_child(name_edit)

		var use_btn: Button = Button.new()
		use_btn.text = "✓ Активен" if is_active else "Выбрать"
		use_btn.custom_minimum_size = Vector2(0, 34)
		if is_narrow:
			use_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if is_active:
			use_btn.add_theme_color_override("font_color", pal["accent"])
			use_btn.add_theme_color_override("font_hover_color", pal["accent"])
		use_btn.pressed.connect(func():
			_activate_vendor(vid, "")
		)
		row1_acts.add_child(use_btn)

		if vendor_manager.vendors.size() > 1:
			var del_btn: Button = Button.new()
			del_btn.text = "🗑"
			del_btn.custom_minimum_size = Vector2(34, 34)
			del_btn.tooltip_text = "Удалить провайдера"
			del_btn.pressed.connect(func():
				if _open_dropdown_vid == vid:
					_open_dropdown_vid = ""
				vendor_manager.remove_vendor(vid)
				vendors_changed.emit()
				refresh_list()
			)
			row1_acts.add_child(del_btn)
		row1.add_child(row1_top)
		row1.add_child(row1_acts)
		cv.add_child(row1)

		var limit_hint_txt: String = VendorManager.get_vendor_limit_hint(v_dict)
		if limit_hint_txt != "":
			var lim_lbl: RichTextLabel = RichTextLabel.new()
			lim_lbl.bbcode_enabled = true
			lim_lbl.fit_content = true
			lim_lbl.scroll_active = false
			lim_lbl.selection_enabled = false
			lim_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lim_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lim_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
			var cap_sz: int = CommonStyle.caption_font_size()
			lim_lbl.add_theme_font_size_override("normal_font_size", cap_sz)
			lim_lbl.add_theme_font_size_override("bold_font_size", cap_sz)
			lim_lbl.add_theme_color_override("default_color", pal["accent"] if is_active else pal["text_muted"])
			lim_lbl.text = CommonStyle.linkify_user_bbcode(limit_hint_txt)
			lim_lbl.meta_clicked.connect(func(meta: Variant):
				var u: String = str(meta).strip_edges()
				if u != "":
					OS.shell_open(u)
			)
			cv.add_child(lim_lbl)

		# Строка 2: URL + Протокол
		var row2: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
		row2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_theme_constant_override("separation", 6)

		var url_edit: LineEdit = LineEdit.new()
		url_edit.text = v_url
		url_edit.placeholder_text = "Base URL (https://...)"
		url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		url_edit.custom_minimum_size = Vector2(0, 34)
		url_edit.text_changed.connect(func(t: String):
			vendor_manager.update_vendor(vid, {"base_url": t.strip_edges()})
			vendors_changed.emit()
		)
		row2.add_child(url_edit)

		var proto_opt: OptionButton = OptionButton.new()
		proto_opt.custom_minimum_size = Vector2(0 if is_narrow else 164, 34)
		proto_opt.clip_text = true
		proto_opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		proto_opt.tooltip_text = "Тип API: OpenAI Chat (llama-swap, llama.cpp, LM Studio, vLLM, OpenRouter, DeepSeek, Groq), OpenAI Responses (/v1/responses), Ollama (/api/chat), Anthropic, Gemini, Azure OpenAI, F5AI"
		if is_narrow:
			proto_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cur_proto: String = str(v_dict.get("protocol", "openai"))
		var sel_idx: int = 0
		for pi in range(PROTOCOLS.size()):
			var p_id: String = PROTOCOLS[pi]
			proto_opt.add_item(str(PROTOCOL_LABELS.get(p_id, p_id)))
			if p_id == cur_proto:
				sel_idx = pi
		proto_opt.selected = sel_idx
		CommonStyle.bind_option_popup_width(proto_opt, 220)
		_proto_opts.append(proto_opt)
		proto_opt.item_selected.connect(func(idx: int):
			if idx >= 0 and idx < PROTOCOLS.size():
				vendor_manager.update_vendor(vid, {"protocol": PROTOCOLS[idx]})
				vendors_changed.emit()
		)
		row2.add_child(proto_opt)
		cv.add_child(row2)

		# Строка 3: API Key + Показать ключ + Загрузить модели
		var row3: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
		row3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row3.add_theme_constant_override("separation", 6)
		var row3_key: HBoxContainer = HBoxContainer.new()
		row3_key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row3_key.add_theme_constant_override("separation", 6)

		var key_edit: LineEdit = LineEdit.new()
		key_edit.text = str(v_dict.get("auth_token", ""))
		key_edit.placeholder_text = "API Key / Token (локально)"
		key_edit.secret = true
		key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key_edit.custom_minimum_size = Vector2(0, 34)
		key_edit.text_changed.connect(func(t: String):
			vendor_manager.update_vendor(vid, {"auth_token": t.strip_edges()})
			vendors_changed.emit()
		)
		row3_key.add_child(key_edit)

		var eye_btn: Button = Button.new()
		eye_btn.text = "👁"
		eye_btn.custom_minimum_size = Vector2(34, 34)
		eye_btn.tooltip_text = "Показать / скрыть ключ"
		eye_btn.pressed.connect(func():
			key_edit.secret = not key_edit.secret
		)
		row3_key.add_child(eye_btn)
		row3.add_child(row3_key)

		var fetch_btn: Button = Button.new()
		fetch_btn.text = "🔄 Модели"
		fetch_btn.custom_minimum_size = Vector2(0 if is_narrow else 110, 34)
		if is_narrow:
			fetch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fetch_btn.pressed.connect(func():
			_fetch_models_for_vendor(vid, fetch_btn)
		)
		row3.add_child(fetch_btn)
		cv.add_child(row3)

		# Строка 4: 12B Safe Mode + Таймаут (с)
		var row4: HFlowContainer = HFlowContainer.new()
		row4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row4.add_theme_constant_override("h_separation", 14)
		row4.add_theme_constant_override("v_separation", 6)

		var safe_cb: CheckBox = CheckBox.new()
		safe_cb.text = "12B Safe Mode (7B–14B)"
		safe_cb.tooltip_text = "Упрощённые промпты для локальных 7B–14B моделей"
		safe_cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		safe_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		safe_cb.button_pressed = bool(v_dict.get("safe_12b_mode", false))
		safe_cb.toggled.connect(func(pressed: bool):
			vendor_manager.update_vendor(vid, {"safe_12b_mode": pressed})
			vendors_changed.emit()
		)
		row4.add_child(safe_cb)

		var timeout_box: HBoxContainer = HBoxContainer.new()
		timeout_box.add_theme_constant_override("separation", 6)
		var t_lbl: Label = Label.new()
		t_lbl.text = "⏱️ Таймаут (с):"
		t_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		t_lbl.add_theme_color_override("font_color", pal["text_muted"])
		timeout_box.add_child(t_lbl)

		var t_spin: SpinBox = SpinBox.new()
		t_spin.min_value = 15
		t_spin.max_value = 1800
		t_spin.step = 15
		t_spin.rounded = true
		t_spin.custom_minimum_size = Vector2(92, 30)
		t_spin.tooltip_text = "Таймаут ответа/потока в секундах (300с по умолчанию для localhost/127.*/192.168.*, 120с для облака)"
		var default_t: int = VendorManager.default_timeout_for_url(v_url)
		t_spin.value = clampi(int(v_dict.get("timeout_sec", default_t)), 15, 1800)
		t_spin.value_changed.connect(func(val: float):
			vendor_manager.update_vendor(vid, {"timeout_sec": clampi(int(val), 15, 1800)})
			vendors_changed.emit()
		)
		timeout_box.add_child(t_spin)
		row4.add_child(timeout_box)
		cv.add_child(row4)

		# Строка 5: Выпадающий список моделей с поиском + блок ТОЛЬКО избранных ниже (скрываем модели без обязательного приватного ключа)
		var models_arr: Array = vendor_manager.get_display_models_for_vendor(v_dict)
		var favs_host: VBoxContainer = VBoxContainer.new()
		favs_host.add_theme_constant_override("separation", 5)

		var dropdown_panel: PanelContainer = PanelContainer.new()
		var dropdown_list: VBoxContainer = VBoxContainer.new()
		dropdown_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dropdown_list.add_theme_constant_override("separation", 3)

		if models_arr.size() > 0:
			var picker_row: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
			picker_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			picker_row.add_theme_constant_override("separation", 6)

			var search_edit: LineEdit = LineEdit.new()
			search_edit.text = str(_dropdown_queries.get(vid, ""))
			search_edit.placeholder_text = "🔍 Поиск модели (%d)..." % models_arr.size()
			search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			search_edit.custom_minimum_size = Vector2(0, 34)
			search_edit.clear_button_enabled = true
			picker_row.add_child(search_edit)

			var toggle_dd_btn: Button = Button.new()
			var is_dd_open: bool = (_open_dropdown_vid == vid)
			toggle_dd_btn.text = "▲ Скрыть" if is_dd_open else ("▾ Список (%d)" % models_arr.size())
			toggle_dd_btn.custom_minimum_size = Vector2(0 if is_narrow else 124, 34)
			if is_narrow:
				toggle_dd_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			picker_row.add_child(toggle_dd_btn)
			cv.add_child(picker_row)

			var dsb: StyleBoxFlat = StyleBoxFlat.new()
			dsb.bg_color = pal["bg_canvas"]
			dsb.border_color = pal["border"]
			dsb.set_border_width_all(1)
			dsb.set_corner_radius_all(8)
			dsb.content_margin_left = 8
			dsb.content_margin_right = 8
			dsb.content_margin_top = 6
			dsb.content_margin_bottom = 6
			dropdown_panel.add_theme_stylebox_override("panel", dsb)
			dropdown_panel.visible = is_dd_open
			dropdown_panel.visibility_changed.connect(func():
				_schedule_content_fit()
			)

			var dd_scroll: ScrollContainer = ScrollContainer.new()
			var dd_ui_mult: float = maxf(1.0, float(ThemeManager.last_font_size) / 14.0)
			var dd_h: float = clampf(floorf(get_viewport_rect().size.y * 0.34), 210.0 * dd_ui_mult, 440.0 * dd_ui_mult)
			dd_scroll.custom_minimum_size = Vector2(0, dd_h)
			dd_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dd_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			CommonStyle.enable_touch_scroll(dd_scroll)
			dd_scroll.add_child(dropdown_list)
			dropdown_panel.add_child(dd_scroll)
			cv.add_child(dropdown_panel)

			if is_dd_open:
				_populate_vendor_dropdown(vid, v_url, is_active, models_arr, search_edit.text, dropdown_list, favs_host, pal)

			toggle_dd_btn.pressed.connect(func():
				if _open_dropdown_vid == vid:
					_open_dropdown_vid = ""
					CommonStyle.animate_collapsible(dropdown_panel, false)
					toggle_dd_btn.text = "▾ Список (%d)" % models_arr.size()
				else:
					_open_dropdown_vid = vid
					_populate_vendor_dropdown(vid, v_url, is_active, models_arr, search_edit.text, dropdown_list, favs_host, pal)
					CommonStyle.animate_collapsible(dropdown_panel, true)
					toggle_dd_btn.text = "▲ Скрыть"
			)

			search_edit.focus_entered.connect(func():
				if _open_dropdown_vid != vid:
					_open_dropdown_vid = vid
					dropdown_panel.visible = true
					toggle_dd_btn.text = "▲ Скрыть"
					_populate_vendor_dropdown(vid, v_url, is_active, models_arr, search_edit.text, dropdown_list, favs_host, pal)
			)

			search_edit.text_changed.connect(func(new_q: String):
				_dropdown_queries[vid] = new_q
				_open_dropdown_vid = vid
				dropdown_panel.visible = true
				toggle_dd_btn.text = "▲ Скрыть"
				_populate_vendor_dropdown(vid, v_url, is_active, models_arr, new_q, dropdown_list, favs_host, pal)
			)

		_populate_vendor_favorites(vid, v_url, is_active, favs_host, dropdown_list, models_arr, pal)
		cv.add_child(favs_host)

		card.add_child(cv)
		_list_vbox.add_child(card)
	_schedule_content_fit()

func _activate_vendor(vid: String, chosen_model: String) -> void:
	if vendor_manager == null:
		return
	var v: Dictionary = vendor_manager.get_vendor_by_id(vid)
	if v.is_empty():
		return
	vendor_manager.toggle_vendor(vid, true)
	var target_model: String = chosen_model
	if target_model == "":
		var mlist: Variant = v.get("models", [])
		if mlist is Array and (mlist as Array).size() > 0:
			target_model = str((mlist as Array)[0])
		else:
			target_model = vendor_manager.active_model
	vendor_manager.set_active(vid, target_model)
	vendor_applied.emit(vendor_manager.get_vendor_by_id(vid), target_model)
	vendors_changed.emit()
	refresh_list()
	_show_status("Активный провайдер: %s · %s" % [str(v.get("name", vid)), target_model])

func _fetch_models_for_vendor(vid: String, btn: Button) -> void:
	if vendor_manager == null:
		return
	var v: Dictionary = vendor_manager.get_vendor_by_id(vid)
	if v.is_empty():
		return
	btn.disabled = true
	btn.text = "Загрузка..."
	_show_status("Загружаем модели от %s..." % str(v.get("name", vid)))
	var temp_api: ApiClient = ApiClient.new()
	temp_api.base_url = str(v.get("base_url", ""))
	temp_api.provider = str(v.get("protocol", "auto"))
	temp_api.auth_token = str(v.get("auth_token", ""))
	var res: Dictionary = await temp_api.fetch_models(get_tree())
	if is_instance_valid(btn):
		btn.disabled = false
		btn.text = "🔄 Модели"
	if res.has("models") and res["models"] is Array and (res["models"] as Array).size() > 0:
		var models_arr: Array = res["models"]
		vendor_manager.set_vendor_models(vid, models_arr)
		vendor_manager.toggle_vendor(vid, true)
		_open_dropdown_vid = vid
		vendors_changed.emit()
		refresh_list()
		_show_status("Загружено %d моделей от %s" % [models_arr.size(), str(v.get("name", vid))])
	else:
		_show_status("Ошибка загрузки моделей (%s): %s" % [str(v.get("name", vid)), str(res.get("error", "неизвестно"))], true)

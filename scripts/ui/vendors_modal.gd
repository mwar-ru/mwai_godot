class_name VendorsModal
extends Control

signal vendor_applied(vendor: Dictionary, model_name: String)
signal vendors_changed()
signal models_refreshed(vendor_id: String, base_url: String)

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
var _back_btn: Button = null
var _title_icon: TextureRect = null
var _add_btn: Button = null
var _close_btn: Button = null
var _scroll: ScrollContainer = null
var _list_vbox: VBoxContainer = null
var _status_label: Label = null
var _panel: PanelContainer = null
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _selected_vendor_id: String = ""
var _list_scroll_pos: int = 0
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

	# Адаптивный заголовок модального окна (переключается между Списком и Настройкой провайдера)
	var header: HBoxContainer = HBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 8)
	_header = header

	_back_btn = Button.new()
	_back_btn.text = "Назад"
	_back_btn.custom_minimum_size = Vector2(0, 34)
	_back_btn.tooltip_text = "Вернуться к списку провайдеров"
	_back_btn.visible = false
	_back_btn.pressed.connect(_navigate_to_list)
	header.add_child(_back_btn)

	_title_icon = TextureRect.new()
	_title_icon.custom_minimum_size = Vector2(20, 20)
	_title_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_title_icon)

	var title_vbox: VBoxContainer = VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.custom_minimum_size = Vector2(88, 0)
	title_vbox.add_theme_constant_override("separation", 1)

	_title_lbl = Label.new()
	_title_lbl.text = "Провайдеры и модели"
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.custom_minimum_size = Vector2(0, 0)
	_title_lbl.add_theme_font_size_override("font_size", CommonStyle.heading_font_size())
	title_vbox.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "Нажмите на провайдера для настройки URL, ключа и моделей"
	_sub_lbl.add_theme_color_override("font_color", ThemeManager.get_palette()["text_muted"])
	_sub_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_lbl.custom_minimum_size = Vector2(0, 0)
	title_vbox.add_child(_sub_lbl)
	header.add_child(title_vbox)

	var hdr_btns: HBoxContainer = HBoxContainer.new()
	hdr_btns.add_theme_constant_override("separation", 6)
	hdr_btns.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	_add_btn = Button.new()
	_add_btn.text = "Добавить"
	_add_btn.custom_minimum_size = Vector2(0, 34)
	_add_btn.tooltip_text = "Добавить пользовательского провайдера"
	_add_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	_add_btn.pressed.connect(_on_add_vendor_pressed)
	hdr_btns.add_child(_add_btn)

	_close_btn = Button.new()
	_close_btn.text = ""
	_close_btn.custom_minimum_size = Vector2(34, 34)
	_close_btn.tooltip_text = "Закрыть"
	_close_btn.pressed.connect(close_modal)
	hdr_btns.add_child(_close_btn)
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
	_list_vbox.add_theme_constant_override("separation", 8)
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
	if not was_visible:
		_selected_vendor_id = ""
		_open_dropdown_vid = ""
		_list_scroll_pos = 0
	if _panel == null:
		_build_shell()
	if not was_visible and _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ""
		_status_label.visible = false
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
	_apply_modal_frame(true)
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
	_selected_vendor_id = ""
	if _panel == null or not is_instance_valid(_panel) or _panel.modulate.a < 0.05:
		_kill_panel_tween()
		_is_closing = false
		visible = false
		return
	CommonStyle.animate_modal_close(_backdrop, _panel, func():
		_is_closing = false
		visible = false
	)

func handle_back_request() -> bool:
	if not visible or _is_closing:
		return false
	if _is_any_option_popup_open():
		return true
	if _open_dropdown_vid != "":
		_open_dropdown_vid = ""
		refresh_list()
		return true
	if _selected_vendor_id != "":
		_navigate_to_list()
		return true
	close_modal()
	return true

func _navigate_to_vendor(vid: String) -> void:
	if _scroll != null and is_instance_valid(_scroll) and _selected_vendor_id == "":
		_list_scroll_pos = _scroll.scroll_vertical
	_selected_vendor_id = vid
	_open_dropdown_vid = ""
	_show_status("")
	refresh_list()
	if _scroll != null and is_instance_valid(_scroll):
		_scroll.scroll_vertical = 0
	_schedule_content_fit()

func _navigate_to_list() -> void:
	_selected_vendor_id = ""
	_open_dropdown_vid = ""
	_show_status("")
	refresh_list()
	if _scroll != null and is_instance_valid(_scroll):
		_scroll.set_deferred("scroll_vertical", _list_scroll_pos)
	_schedule_content_fit()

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
		sum_h += float(visible_cards - 1) * 8.0
	list_h = maxf(list_h, sum_h)
	if list_h <= 1.0:
		return 0.0
	return ceilf(pad_v + header_h + status_h + 8.0 + list_h + 10.0)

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
	var w: float = minf(ModalsStyle.compute_modal_width(vp.x), maxf(240.0, vp.x - 12.0))
	var max_h: float = ModalsStyle.compute_modal_max_height(usable_h, kb_h)
	_apply_panel_style(_panel, is_narrow)
	_panel.custom_minimum_size = Vector2.ZERO
	_panel.size.x = w
	var h: float = max_h
	if fit_content:
		var desired_h: float = _measure_desired_height(is_narrow)
		if desired_h > 1.0:
			h = clampf(desired_h, minf(220.0, max_h), max_h)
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
		handle_back_request()
		get_viewport().set_input_as_handled()
		return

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
	var new_vid: String = vendor_manager.add_custom_vendor("Новый провайдер", "http://127.0.0.1:8080/v1", "openai")
	vendors_changed.emit()
	_navigate_to_vendor(new_vid)
	_show_status("Создан новый провайдер. Укажите URL, ключ и нажмите «Обновить модели».")

func _on_restore_defaults_pressed() -> void:
	if vendor_manager == null:
		return
	var restored: int = vendor_manager.restore_default_presets()
	vendors_changed.emit()
	refresh_list()
	if restored > 0:
		_show_status("Восстановлено стандартных провайдеров: %d" % restored)
	else:
		_show_status("Все стандартные провайдеры уже присутствуют в списке.")

func _update_header_state(in_detail: bool, detail_vendor: Dictionary, pal: Dictionary, is_narrow: bool) -> void:
	var fg: Color = pal["text"]
	var acc: Color = pal["accent"]
	var muted: Color = pal["text_muted"]
	if _close_btn != null and is_instance_valid(_close_btn):
		IconManager.apply_button_icon(_close_btn, "close", 16, fg)
		_close_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _add_btn != null and is_instance_valid(_add_btn):
		_add_btn.visible = not in_detail
		_add_btn.text = "" if is_narrow else "Добавить"
		_add_btn.custom_minimum_size = Vector2(36 if is_narrow else 0, 34)
		IconManager.apply_button_icon(_add_btn, "plus", 15, acc)
	if _back_btn != null and is_instance_valid(_back_btn):
		_back_btn.visible = in_detail
		_back_btn.text = "" if is_narrow else "Назад"
		_back_btn.custom_minimum_size = Vector2(36 if is_narrow else 0, 34)
		IconManager.apply_button_icon(_back_btn, "arrow_left", 15, fg)
	if _title_icon != null and is_instance_valid(_title_icon):
		_title_icon.visible = not in_detail
		_title_icon.texture = IconManager.get_icon("plug", 18, acc)
	if in_detail:
		var vid: String = str(detail_vendor.get("id", ""))
		var v_name: String = str(detail_vendor.get("name", vid)).strip_edges()
		if v_name == "":
			v_name = vid
		var proto_id: String = str(detail_vendor.get("protocol", "openai"))
		var proto_lbl: String = str(PROTOCOL_LABELS.get(proto_id, proto_id))
		var is_active: bool = (vid == vendor_manager.active_vendor_id)
		var m_cnt: int = vendor_manager.get_display_models_for_vendor(detail_vendor).size()
		_title_lbl.text = v_name
		_sub_lbl.text = ("Активный провайдер · " if is_active else "") + proto_lbl + (" · %d мод." % m_cnt if m_cnt > 0 else "")
		_sub_lbl.add_theme_color_override("font_color", acc if is_active else muted)
	else:
		_title_lbl.text = "Провайдеры и модели"
		_sub_lbl.text = "Нажмите на провайдера для настройки URL, ключа и моделей"
		_sub_lbl.add_theme_color_override("font_color", muted)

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
		hint.text = "Избранных моделей пока нет — найдите модель в списке выше и отметьте ★"
		hint.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		hint.add_theme_color_override("font_color", pal["text_muted"])
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		favs_host.add_child(hint)
		return

	var fav_lbl: Label = Label.new()
	fav_lbl.text = "★ Избранные модели (%d):" % fav_models.size()
	fav_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	fav_lbl.add_theme_color_override("font_color", Color("#f59e0b") if ThemeManager.is_dark() else Color("#b45309"))
	favs_host.add_child(fav_lbl)

	var fav_flow: HFlowContainer = HFlowContainer.new()
	fav_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fav_flow.add_theme_constant_override("h_separation", 6)
	fav_flow.add_theme_constant_override("v_separation", 6)
	for m_name in fav_models:
		var chip: HBoxContainer = HBoxContainer.new()
		chip.add_theme_constant_override("separation", 2)

		var m_btn: Button = Button.new()
		var disp_m: String = m_name
		if _is_narrow_layout() and disp_m.length() > 26:
			disp_m = disp_m.substr(0, 24) + "…"
		m_btn.text = "★ " + ("🆓 " if VendorManager.is_free_model_by_id(vid, v_url, m_name) else "") + disp_m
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
		rm_btn.text = ""
		rm_btn.custom_minimum_size = Vector2(26, 28)
		rm_btn.tooltip_text = "Убрать из избранного"
		IconManager.apply_button_icon(rm_btn, "close", 13, pal["text_muted"])
		rm_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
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

func _make_section_card(pal: Dictionary, accent_border: bool = false) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var csb: StyleBoxFlat = StyleBoxFlat.new()
	csb.bg_color = pal["bg_panel"]
	csb.border_color = pal["accent"] if accent_border else pal["border"]
	csb.set_border_width_all(2 if accent_border else 1)
	csb.set_corner_radius_all(10)
	csb.content_margin_left = 12
	csb.content_margin_right = 12
	csb.content_margin_top = 10
	csb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", csb)
	return card

func _make_field_caption(text_str: String, pal: Dictionary) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text_str
	lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	lbl.add_theme_color_override("font_color", pal["text_muted"])
	return lbl

func _make_row_open_style(bg_col: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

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

	if _selected_vendor_id != "":
		var sel_v: Dictionary = vendor_manager.get_vendor_by_id(_selected_vendor_id)
		if sel_v.is_empty():
			_selected_vendor_id = ""
		else:
			_update_header_state(true, sel_v, pal, is_narrow)
			_build_vendor_detail_view(sel_v, pal, is_narrow)
			_schedule_content_fit()
			return

	_update_header_state(false, {}, pal, is_narrow)
	_build_vendors_list_view(pal, is_narrow)
	_schedule_content_fit()

func _build_vendors_list_view(pal: Dictionary, _is_narrow: bool) -> void:
	var err_c: Color = Color("#f87171") if ThemeManager.is_dark() else Color("#dc2626")

	if vendor_manager.vendors.is_empty():
		var empty_card: PanelContainer = _make_section_card(pal, false)
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Список провайдеров пуст. Добавьте своего провайдера или верните стандартных преднастроенных провайдеров кнопкой ниже."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", pal["text_muted"])
		empty_card.add_child(empty_lbl)
		_list_vbox.add_child(empty_card)
	else:
		for v_dict in vendor_manager.vendors:
			var vid: String = str(v_dict.get("id", ""))
			var v_name: String = str(v_dict.get("name", vid)).strip_edges()
			if v_name == "":
				v_name = vid
			var is_active: bool = (vid == vendor_manager.active_vendor_id)
			var is_enabled: bool = bool(v_dict.get("enabled", false))

			var row_card: PanelContainer = PanelContainer.new()
			row_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var rsb: StyleBoxFlat = StyleBoxFlat.new()
			rsb.bg_color = pal["bg_panel"]
			rsb.border_color = pal["accent"] if is_active else pal["border"]
			rsb.set_border_width_all(2 if is_active else 1)
			rsb.set_corner_radius_all(10)
			rsb.content_margin_left = 8
			rsb.content_margin_right = 8
			rsb.content_margin_top = 5
			rsb.content_margin_bottom = 5
			row_card.add_theme_stylebox_override("panel", rsb)

			var row_hb: HBoxContainer = HBoxContainer.new()
			row_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row_hb.alignment = BoxContainer.ALIGNMENT_CENTER
			row_hb.add_theme_constant_override("separation", 6)

			# Только галочка включения
			var en_cb: CheckBox = CheckBox.new()
			en_cb.button_pressed = is_enabled
			en_cb.tooltip_text = "Включить или выключить провайдера в списке моделей"
			en_cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row_hb.add_child(en_cb)

			# Кликабельная строка провайдера -> переход на экран настройки этого провайдера
			var open_btn: Button = Button.new()
			open_btn.text = (v_name + "  · активен") if is_active else v_name
			open_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			open_btn.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			open_btn.custom_minimum_size = Vector2(0, 38)
			open_btn.clip_text = true
			open_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			open_btn.tooltip_text = "Открыть настройки провайдера «%s»" % v_name
			open_btn.icon = IconManager.get_icon("chevron_right", 16, pal["accent"] if is_active else pal["text_muted"])
			open_btn.add_theme_stylebox_override("normal", _make_row_open_style(Color(0, 0, 0, 0)))
			open_btn.add_theme_stylebox_override("hover", _make_row_open_style(pal["bg_hover"]))
			open_btn.add_theme_stylebox_override("pressed", _make_row_open_style(pal["bg_subtle"]))
			open_btn.add_theme_stylebox_override("focus", _make_row_open_style(pal["bg_hover"]))
			var txt_col: Color = pal["accent"] if is_active else (pal["text"] if is_enabled else pal["text_muted"])
			open_btn.add_theme_color_override("font_color", txt_col)
			open_btn.add_theme_color_override("font_hover_color", pal["accent"] if is_active else pal["text"])
			open_btn.add_theme_color_override("font_pressed_color", pal["accent"])
			open_btn.pressed.connect(func():
				_navigate_to_vendor(vid)
			)
			row_hb.add_child(open_btn)

			en_cb.toggled.connect(func(pressed: bool):
				vendor_manager.toggle_vendor(vid, pressed)
				var new_col: Color = pal["accent"] if is_active else (pal["text"] if pressed else pal["text_muted"])
				if is_instance_valid(open_btn):
					open_btn.add_theme_color_override("font_color", new_col)
				vendors_changed.emit()
			)

			# Корзина удаления (доступна для любого провайдера; удалённые пресеты не возвращаются сами)
			var del_btn: Button = Button.new()
			del_btn.text = ""
			del_btn.custom_minimum_size = Vector2(36, 36)
			del_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			del_btn.tooltip_text = "Удалить провайдера «%s»" % v_name
			IconManager.apply_button_icon(del_btn, "trash", 16, err_c)
			del_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			del_btn.pressed.connect(func():
				if _open_dropdown_vid == vid:
					_open_dropdown_vid = ""
				vendor_manager.remove_vendor(vid)
				vendors_changed.emit()
				refresh_list()
				_show_status("Провайдер «%s» удалён." % v_name)
			)
			row_hb.add_child(del_btn)

			row_card.add_child(row_hb)
			_list_vbox.add_child(row_card)

	# Отдельная кнопка восстановления стандартных преднастроенных провайдеров
	var missing_cnt: int = vendor_manager.get_missing_default_presets_count()
	var restore_row: HBoxContainer = HBoxContainer.new()
	restore_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restore_row.add_theme_constant_override("separation", 8)

	var restore_btn: Button = Button.new()
	restore_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restore_btn.custom_minimum_size = Vector2(0, 38)
	restore_btn.clip_text = true
	restore_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if missing_cnt > 0:
		restore_btn.text = "Вернуть стандартных провайдеров (+%d)" % missing_cnt
		restore_btn.tooltip_text = "Восстановить удалённые преднастроенные провайдеры без перезаписи существующих"
		restore_btn.disabled = false
		IconManager.apply_button_icon(restore_btn, "rotate_ccw", 15, pal["accent"])
		restore_btn.add_theme_color_override("font_color", pal["accent"])
		restore_btn.add_theme_color_override("font_hover_color", pal["accent"])
	else:
		restore_btn.text = "Вернуть стандартных провайдеров (все добавлены)"
		restore_btn.tooltip_text = "Все преднастроенные провайдеры уже находятся в списке"
		restore_btn.disabled = true
		IconManager.apply_button_icon(restore_btn, "rotate_ccw", 15, pal["text_muted"])
	restore_btn.pressed.connect(_on_restore_defaults_pressed)
	restore_row.add_child(restore_btn)
	_list_vbox.add_child(restore_row)

func _build_vendor_detail_view(v_dict: Dictionary, pal: Dictionary, is_narrow: bool) -> void:
	var vid: String = str(v_dict.get("id", ""))
	var v_url: String = str(v_dict.get("base_url", ""))
	var v_name: String = str(v_dict.get("name", vid))
	var is_active: bool = (vid == vendor_manager.active_vendor_id)
	var err_c: Color = Color("#f87171") if ThemeManager.is_dark() else Color("#dc2626")

	# Верхняя панель состояния и быстрых действий конкретного провайдера
	var top_card: PanelContainer = _make_section_card(pal, is_active)
	var top_box: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
	top_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_box.add_theme_constant_override("separation", 8)

	var en_cb: CheckBox = CheckBox.new()
	en_cb.text = "Включён в списке моделей"
	en_cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	en_cb.button_pressed = bool(v_dict.get("enabled", false))
	en_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	en_cb.toggled.connect(func(pressed: bool):
		vendor_manager.toggle_vendor(vid, pressed)
		vendors_changed.emit()
	)
	top_box.add_child(en_cb)

	var top_acts: HBoxContainer = HBoxContainer.new()
	top_acts.add_theme_constant_override("separation", 6)

	var use_btn: Button = Button.new()
	use_btn.text = "Активен" if is_active else "Выбрать активным"
	use_btn.custom_minimum_size = Vector2(0, 34)
	if is_narrow:
		use_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_active:
		IconManager.apply_button_icon(use_btn, "check", 15, pal["accent"])
		use_btn.add_theme_color_override("font_color", pal["accent"])
		use_btn.add_theme_color_override("font_hover_color", pal["accent"])
	use_btn.pressed.connect(func():
		_activate_vendor(vid, "")
	)
	top_acts.add_child(use_btn)

	var del_btn: Button = Button.new()
	del_btn.text = "" if is_narrow else "Удалить"
	del_btn.custom_minimum_size = Vector2(36, 34)
	del_btn.tooltip_text = "Удалить провайдера"
	IconManager.apply_button_icon(del_btn, "trash", 15, err_c)
	del_btn.add_theme_color_override("font_color", err_c)
	del_btn.add_theme_color_override("font_hover_color", err_c)
	del_btn.pressed.connect(func():
		if _open_dropdown_vid == vid:
			_open_dropdown_vid = ""
		vendor_manager.remove_vendor(vid)
		_selected_vendor_id = ""
		vendors_changed.emit()
		refresh_list()
		_show_status("Провайдер «%s» удалён." % v_name)
	)
	top_acts.add_child(del_btn)
	top_box.add_child(top_acts)
	top_card.add_child(top_box)
	_list_vbox.add_child(top_card)

	# Подсказка по лимитам и получению ключа (с кликабельными ссылками)
	var limit_hint_txt: String = VendorManager.get_vendor_limit_hint(v_dict)
	if limit_hint_txt != "":
		var hint_card: PanelContainer = PanelContainer.new()
		hint_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hsb: StyleBoxFlat = StyleBoxFlat.new()
		hsb.bg_color = pal["bg_subtle"]
		hsb.border_color = pal["border"]
		hsb.set_border_width_all(1)
		hsb.set_corner_radius_all(8)
		hsb.content_margin_left = 10
		hsb.content_margin_right = 10
		hsb.content_margin_top = 8
		hsb.content_margin_bottom = 8
		hint_card.add_theme_stylebox_override("panel", hsb)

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
		hint_card.add_child(lim_lbl)
		_list_vbox.add_child(hint_card)

	# Подсказка для локальных серверов (localhost / 127.* / 192.168.*): настройка metadata в llama-swap / llama.cpp
	if VendorManager.is_local_url(v_url):
		var local_card: PanelContainer = PanelContainer.new()
		local_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lsb: StyleBoxFlat = StyleBoxFlat.new()
		lsb.bg_color = pal["bg_subtle"]
		lsb.border_color = pal["border"]
		lsb.set_border_width_all(1)
		lsb.set_corner_radius_all(8)
		lsb.content_margin_left = 10
		lsb.content_margin_right = 10
		lsb.content_margin_top = 8
		lsb.content_margin_bottom = 8
		local_card.add_theme_stylebox_override("panel", lsb)

		var lv: VBoxContainer = VBoxContainer.new()
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lv.add_theme_constant_override("separation", 6)

		var l_toggle: Button = Button.new()
		l_toggle.flat = true
		l_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
		l_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_toggle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l_toggle.text = "Подсказка: metadata (контекст и размышления)" if is_narrow else "Подсказка: настройка metadata (контекст и размышления в llama-swap / llama.cpp)"
		l_toggle.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		l_toggle.add_theme_color_override("font_color", pal["accent"])
		l_toggle.add_theme_color_override("font_hover_color", pal["accent"])
		l_toggle.add_theme_color_override("font_pressed_color", pal["accent"])
		l_toggle.add_theme_color_override("font_focus_color", pal["accent"])
		IconManager.apply_button_icon(l_toggle, "chevron_down", 14, pal["accent"])
		lv.add_child(l_toggle)

		var yaml_example: String = """models:
  "my-model-thinking":
    metadata:
      context_length: 131072
      max_output_tokens: 16384
      reasoning_mode: "always"\n    reasoning_effort: "medium"\n    reasoning_efforts: ["low", "medium", "high"]     # "always" | "none" | "hybrid"
      reasoning_effort: "medium"   # "none" | "low" | "medium" | "high"
    cmd: llama-server -m model.gguf -c 131072 --port ${PORT}

  "my-model-fast":
    aliases: ["fast"]
    metadata:
      context_length: 131072
      reasoning_mode: "none"       # фиксирует быстрый режим с замком
      reasoning_effort: "none"
    cmd: llama-server -m model.gguf -c 131072 --reasoning-budget 0 --port ${PORT}"""

		var l_body: VBoxContainer = VBoxContainer.new()
		l_body.visible = false
		l_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_body.add_theme_constant_override("separation", 6)

		var l_desc: Label = Label.new()
		l_desc.text = "Укажите в конфиге llama-swap стандартные поля metadata — клиент прочитает их из /v1/models при нажатии «Обновить модели» и автоматически зафиксирует режим размышлений и окно контекста:"
		l_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_desc.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		l_desc.add_theme_color_override("font_color", pal["text"])
		l_body.add_child(l_desc)

		var l_code: TextEdit = TextEdit.new()
		l_code.text = yaml_example
		l_code.editable = false
		l_code.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY if is_narrow else TextEdit.LINE_WRAPPING_NONE
		l_code.scroll_fit_content_height = true
		l_code.scroll_fit_content_width = false
		l_code.custom_minimum_size = Vector2(0, 140)
		l_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_code.add_theme_font_size_override("font_size", maxi(11, CommonStyle.caption_font_size() - 1))
		var l_code_bg: Color = Color("#0b1020") if ThemeManager.is_dark() else Color("#f8fafc")
		var l_code_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(l_code_bg, pal["border"], 1, 6, 8, 6)
		l_code.add_theme_stylebox_override("read_only", l_code_sb)
		l_code.add_theme_stylebox_override("normal", l_code_sb)
		l_code.add_theme_color_override("font_color", pal["text"])
		l_code.add_theme_color_override("font_readonly_color", pal["text"])
		var mono_f: Font = ThemeManager.get_mono_font()
		if mono_f != null:
			l_code.add_theme_font_override("font", mono_f)
		l_body.add_child(l_code)

		var copy_ex_btn: Button = Button.new()
		copy_ex_btn.text = "Копировать пример YAML"
		copy_ex_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		CommonStyle.apply_accent_button_style(copy_ex_btn, false, 8, 10, 4)
		IconManager.apply_button_icon(copy_ex_btn, "copy", 14, pal["text"])
		copy_ex_btn.pressed.connect(func():
			DisplayServer.clipboard_set(yaml_example)
			_show_status("Пример YAML для llama-swap скопирован в буфер обмена.")
		)
		l_body.add_child(copy_ex_btn)

		l_toggle.pressed.connect(func():
			l_body.visible = not l_body.visible
			IconManager.apply_button_icon(l_toggle, "chevron_up" if l_body.visible else "chevron_down", 14, pal["accent"])
			_schedule_content_fit()
		)

		lv.add_child(l_body)
		local_card.add_child(lv)
		_list_vbox.add_child(local_card)

	# Карточка основных настроек подключения
	var conn_card: PanelContainer = _make_section_card(pal, false)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_theme_constant_override("separation", 8)

	cv.add_child(_make_field_caption("Название провайдера", pal))
	var name_edit: LineEdit = LineEdit.new()
	name_edit.text = v_name
	name_edit.placeholder_text = "Название провайдера"
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.custom_minimum_size = Vector2(0, 34)
	name_edit.text_changed.connect(func(t: String):
		vendor_manager.update_vendor(vid, {"name": t})
		if _title_lbl != null and is_instance_valid(_title_lbl):
			_title_lbl.text = t.strip_edges() if t.strip_edges() != "" else vid
		vendors_changed.emit()
	)
	cv.add_child(name_edit)

	cv.add_child(_make_field_caption("Base URL и протокол API", pal))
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
	proto_opt.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	proto_opt.custom_minimum_size = Vector2(0 if is_narrow else 172, 34)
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

	cv.add_child(_make_field_caption("API Key / Token", pal))
	var row3: BoxContainer = VBoxContainer.new() if is_narrow else HBoxContainer.new()
	row3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row3.add_theme_constant_override("separation", 6)
	var row3_key: HBoxContainer = HBoxContainer.new()
	row3_key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row3_key.add_theme_constant_override("separation", 6)

	var key_edit: LineEdit = LineEdit.new()
	key_edit.text = str(v_dict.get("auth_token", ""))
	key_edit.placeholder_text = "API Key / Token (хранится локально)"
	key_edit.secret = true
	key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_edit.custom_minimum_size = Vector2(0, 34)
	key_edit.text_changed.connect(func(t: String):
		vendor_manager.update_vendor(vid, {"auth_token": t.strip_edges()})
		vendors_changed.emit()
	)
	row3_key.add_child(key_edit)

	var eye_btn: Button = Button.new()
	eye_btn.text = ""
	eye_btn.custom_minimum_size = Vector2(36, 34)
	eye_btn.tooltip_text = "Показать / скрыть ключ"
	IconManager.apply_button_icon(eye_btn, "eye", 16, pal["text"])
	eye_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eye_btn.pressed.connect(func():
		key_edit.secret = not key_edit.secret
		IconManager.apply_button_icon(eye_btn, "eye" if key_edit.secret else "eye_off", 16, pal["text"])
	)
	row3_key.add_child(eye_btn)
	row3.add_child(row3_key)

	var fetch_btn: Button = Button.new()
	fetch_btn.text = "Обновить модели"
	fetch_btn.custom_minimum_size = Vector2(0 if is_narrow else 148, 34)
	IconManager.apply_button_icon(fetch_btn, "refresh", 15, pal["accent"])
	if is_narrow:
		fetch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fetch_btn.pressed.connect(func():
		_fetch_models_for_vendor(vid, fetch_btn)
	)
	row3.add_child(fetch_btn)
	cv.add_child(row3)

	# 12B Safe Mode + Таймаут (с)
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
	t_lbl.text = "Таймаут (с):"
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

	conn_card.add_child(cv)
	_list_vbox.add_child(conn_card)

	# Карточка моделей и избранного
	var models_card: PanelContainer = _make_section_card(pal, false)
	var mv: VBoxContainer = VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.add_theme_constant_override("separation", 8)

	var models_arr: Array = vendor_manager.get_display_models_for_vendor(v_dict)
	mv.add_child(_make_field_caption("Доступные модели (%d)" % models_arr.size(), pal))

	var favs_host: VBoxContainer = VBoxContainer.new()
	favs_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
		search_edit.placeholder_text = "Поиск модели (%d)..." % models_arr.size()
		search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		search_edit.custom_minimum_size = Vector2(0, 34)
		search_edit.clear_button_enabled = true
		picker_row.add_child(search_edit)

		var toggle_dd_btn: Button = Button.new()
		var is_dd_open: bool = (_open_dropdown_vid == vid)
		toggle_dd_btn.text = "Скрыть" if is_dd_open else ("Список (%d)" % models_arr.size())
		IconManager.apply_button_icon(toggle_dd_btn, "chevron_up" if is_dd_open else "chevron_down", 15, pal["text"])
		toggle_dd_btn.custom_minimum_size = Vector2(0 if is_narrow else 132, 34)
		if is_narrow:
			toggle_dd_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker_row.add_child(toggle_dd_btn)
		mv.add_child(picker_row)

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
		var dd_h: float = clampf(floorf(get_viewport_rect().size.y * 0.34), 210.0 * dd_ui_mult, 420.0 * dd_ui_mult)
		dd_scroll.custom_minimum_size = Vector2(0, dd_h)
		dd_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dd_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		CommonStyle.enable_touch_scroll(dd_scroll)
		dd_scroll.add_child(dropdown_list)
		dropdown_panel.add_child(dd_scroll)
		mv.add_child(dropdown_panel)

		if is_dd_open:
			_populate_vendor_dropdown(vid, v_url, is_active, models_arr, search_edit.text, dropdown_list, favs_host, pal)

		toggle_dd_btn.pressed.connect(func():
			if _open_dropdown_vid == vid:
				_open_dropdown_vid = ""
				CommonStyle.animate_collapsible(dropdown_panel, false)
				toggle_dd_btn.text = "Список (%d)" % models_arr.size()
				IconManager.apply_button_icon(toggle_dd_btn, "chevron_down", 15, pal["text"])
			else:
				_open_dropdown_vid = vid
				_populate_vendor_dropdown(vid, v_url, is_active, models_arr, search_edit.text, dropdown_list, favs_host, pal)
				CommonStyle.animate_collapsible(dropdown_panel, true)
				toggle_dd_btn.text = "Скрыть"
				IconManager.apply_button_icon(toggle_dd_btn, "chevron_up", 15, pal["text"])
		)

		search_edit.focus_entered.connect(func():
			if _open_dropdown_vid != vid:
				_open_dropdown_vid = vid
				dropdown_panel.visible = true
				toggle_dd_btn.text = "Скрыть"
				IconManager.apply_button_icon(toggle_dd_btn, "chevron_up", 15, pal["text"])
				_populate_vendor_dropdown(vid, v_url, is_active, models_arr, search_edit.text, dropdown_list, favs_host, pal)
		)

		search_edit.text_changed.connect(func(new_q: String):
			_dropdown_queries[vid] = new_q
			_open_dropdown_vid = vid
			dropdown_panel.visible = true
			toggle_dd_btn.text = "Скрыть"
			IconManager.apply_button_icon(toggle_dd_btn, "chevron_up", 15, pal["text"])
			_populate_vendor_dropdown(vid, v_url, is_active, models_arr, new_q, dropdown_list, favs_host, pal)
		)
	else:
		var no_m_lbl: Label = Label.new()
		no_m_lbl.text = "Список моделей пока пуст — укажите Base URL / API-ключ и нажмите «Обновить модели»."
		no_m_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		no_m_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		no_m_lbl.add_theme_color_override("font_color", pal["text_muted"])
		mv.add_child(no_m_lbl)

	_populate_vendor_favorites(vid, v_url, is_active, favs_host, dropdown_list, models_arr, pal)
	mv.add_child(favs_host)

	models_card.add_child(mv)
	_list_vbox.add_child(models_card)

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
	var v_url_f: String = str(v.get("base_url", ""))
	var temp_api: ApiClient = ApiClient.new()
	temp_api.base_url = v_url_f
	temp_api.provider = str(v.get("protocol", "auto"))
	temp_api.auth_token = str(v.get("auth_token", ""))
	temp_api.clear_provider_caches(v_url_f)
	var res: Dictionary = await temp_api.fetch_models(get_tree())
	if is_instance_valid(btn):
		btn.disabled = false
		btn.text = "Обновить модели"
	if res.has("models") and res["models"] is Array and (res["models"] as Array).size() > 0:
		var models_arr: Array = res["models"]
		vendor_manager.set_vendor_models(vid, models_arr)
		vendor_manager.toggle_vendor(vid, true)
		_open_dropdown_vid = vid
		models_refreshed.emit(vid, v_url_f)
		vendors_changed.emit()
		refresh_list()
		_show_status("Загружено %d моделей от %s (кэш режимов и контекста обновлён)" % [models_arr.size(), str(v.get("name", vid))])
	else:
		_show_status("Ошибка загрузки моделей (%s): %s" % [str(v.get("name", vid)), str(res.get("error", "неизвестно"))], true)

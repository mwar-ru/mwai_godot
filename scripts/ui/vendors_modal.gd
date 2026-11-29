class_name VendorsModal
extends Control

signal vendor_applied(vendor: Dictionary, model_name: String)
signal vendors_changed

const PROTOCOLS: Array[String] = ["openai", "ollama", "gemini", "anthropic", "f5ai"]

var vendor_manager: VendorManager = null
var _list_vbox: VBoxContainer = null
var _status_label: Label = null
var _panel: PanelContainer = null

func _init() -> void:
	visible = false
	top_level = true
	z_index = 200
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func setup(p_vendor_manager: VendorManager) -> void:
	vendor_manager = p_vendor_manager
	_build_shell()

func _build_shell() -> void:
	for child in get_children():
		child.queue_free()

	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.56)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_modal()
	)
	add_child(backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(_panel)
	center.add_child(_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(root_vbox)

	# Заголовок модального окна
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)

	var title_vbox: VBoxContainer = VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_lbl: Label = Label.new()
	title_lbl.text = "🔌 Настройка провайдеров и моделей"
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_vbox.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "Включайте нужных вендоров, настраивайте ключи и закрепляйте избранные модели ★"
	sub_lbl.modulate = ThemeManager.get_palette()["text_muted"]
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_vbox.add_child(sub_lbl)
	header.add_child(title_vbox)

	var add_btn: Button = Button.new()
	add_btn.text = "+ Добавить"
	add_btn.custom_minimum_size = Vector2(118, 38)
	add_btn.pressed.connect(_on_add_vendor_pressed)
	header.add_child(add_btn)

	var close_btn: Button = Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(38, 38)
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)

	root_vbox.add_child(header)

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.visible = false
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_vbox.add_child(_status_label)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	CommonStyle.enable_touch_scroll(scroll)
	root_vbox.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(_list_vbox)

func _apply_panel_style(panel: PanelContainer) -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = pal["bg_canvas"]
	sb.border_color = pal["border"]
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)

func open_modal() -> void:
	if _panel == null:
		_build_shell()
	else:
		_apply_panel_style(_panel)
	resize_modal()
	refresh_list()
	visible = true

func close_modal() -> void:
	visible = false

func resize_modal() -> void:
	if _panel == null or not is_inside_tree():
		return
	var vp: Vector2 = get_viewport_rect().size
	var w: float = min(vp.x - 24.0, 920.0)
	var h: float = min(vp.y - 24.0, 680.0)
	_panel.custom_minimum_size = Vector2(max(320.0, w), max(340.0, h))

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close_modal()
		get_viewport().set_input_as_handled()

func _show_status(msg: String, is_err: bool = false) -> void:
	if _status_label == null:
		return
	_status_label.text = msg
	_status_label.modulate = Color("#f87171") if is_err else ThemeManager.get_palette()["accent"]
	_status_label.visible = not msg.is_empty()

func _on_add_vendor_pressed() -> void:
	if vendor_manager == null:
		return
	vendor_manager.add_custom_vendor("Новый провайдер", "https://api.openai.com/v1", "openai")
	vendors_changed.emit()
	refresh_list()
	_show_status("Добавлен новый провайдер. Заполните URL, ключ и нажмите «🔄 Модели».")

func refresh_list() -> void:
	if _list_vbox == null or vendor_manager == null:
		return
	for child in _list_vbox.get_children():
		child.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()

	for v_dict in vendor_manager.vendors:
		var vid: String = str(v_dict.get("id", ""))
		var is_active: bool = (vid == vendor_manager.active_vendor_id)
		var is_enabled: bool = bool(v_dict.get("enabled", false))

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_sb: StyleBoxFlat = StyleBoxFlat.new()
		card_sb.bg_color = pal["bg_panel"]
		card_sb.border_color = pal["accent"] if is_active else pal["border"]
		card_sb.set_border_width_all(2 if is_active else 1)
		card_sb.set_corner_radius_all(10)
		card_sb.content_margin_left = 12
		card_sb.content_margin_right = 12
		card_sb.content_margin_top = 10
		card_sb.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel", card_sb)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 8)

		# Строка 1: Вкл/Выкл + Имя + Выбрать + Удалить
		var row1: HBoxContainer = HBoxContainer.new()
		row1.add_theme_constant_override("separation", 8)

		var toggle_cb: CheckButton = CheckButton.new()
		toggle_cb.button_pressed = is_enabled
		toggle_cb.tooltip_text = "Включить или скрыть провайдера из быстрого списка"
		toggle_cb.toggled.connect(func(pressed: bool):
			vendor_manager.toggle_vendor(vid, pressed)
			vendors_changed.emit()
		)
		row1.add_child(toggle_cb)

		var name_edit: LineEdit = LineEdit.new()
		name_edit.text = str(v_dict.get("name", vid))
		name_edit.placeholder_text = "Название провайдера"
		name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_edit.text_changed.connect(func(t: String):
			vendor_manager.update_vendor(vid, {"name": t})
			vendors_changed.emit()
		)
		row1.add_child(name_edit)

		var use_btn: Button = Button.new()
		use_btn.text = "✓ Активен" if is_active else "Выбрать"
		use_btn.custom_minimum_size = Vector2(104, 36)
		if is_active:
			use_btn.modulate = pal["accent"]
		use_btn.pressed.connect(func():
			_activate_vendor(vid, "")
		)
		row1.add_child(use_btn)

		if vendor_manager.vendors.size() > 1:
			var del_btn: Button = Button.new()
			del_btn.text = "🗑"
			del_btn.custom_minimum_size = Vector2(36, 36)
			del_btn.tooltip_text = "Удалить провайдера"
			del_btn.pressed.connect(func():
				vendor_manager.remove_vendor(vid)
				vendors_changed.emit()
				refresh_list()
			)
			row1.add_child(del_btn)

		cv.add_child(row1)

		# Строка 2: URL + Протокол
		var row2: HBoxContainer = HBoxContainer.new()
		row2.add_theme_constant_override("separation", 8)

		var url_edit: LineEdit = LineEdit.new()
		url_edit.text = str(v_dict.get("base_url", ""))
		url_edit.placeholder_text = "Base URL (например https://generativelanguage.googleapis.com)"
		url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		url_edit.text_changed.connect(func(t: String):
			vendor_manager.update_vendor(vid, {"base_url": t.strip_edges()})
			vendors_changed.emit()
		)
		row2.add_child(url_edit)

		var proto_opt: OptionButton = OptionButton.new()
		proto_opt.custom_minimum_size = Vector2(126, 36)
		var cur_proto: String = str(v_dict.get("protocol", "openai"))
		var sel_idx: int = 0
		for pi in range(PROTOCOLS.size()):
			proto_opt.add_item(PROTOCOLS[pi])
			if PROTOCOLS[pi] == cur_proto:
				sel_idx = pi
		proto_opt.selected = sel_idx
		proto_opt.item_selected.connect(func(idx: int):
			if idx >= 0 and idx < PROTOCOLS.size():
				vendor_manager.update_vendor(vid, {"protocol": PROTOCOLS[idx]})
				vendors_changed.emit()
		)
		row2.add_child(proto_opt)
		cv.add_child(row2)

		# Строка 3: API Key + Показать ключ + Загрузить модели
		var row3: HBoxContainer = HBoxContainer.new()
		row3.add_theme_constant_override("separation", 8)

		var key_edit: LineEdit = LineEdit.new()
		key_edit.text = str(v_dict.get("auth_token", ""))
		key_edit.placeholder_text = "API Key / Token (хранится локально в user://vendors.json)"
		key_edit.secret = true
		key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key_edit.text_changed.connect(func(t: String):
			vendor_manager.update_vendor(vid, {"auth_token": t.strip_edges()})
			vendors_changed.emit()
		)
		row3.add_child(key_edit)

		var eye_btn: Button = Button.new()
		eye_btn.text = "👁"
		eye_btn.custom_minimum_size = Vector2(36, 36)
		eye_btn.tooltip_text = "Показать / скрыть ключ"
		eye_btn.pressed.connect(func():
			key_edit.secret = not key_edit.secret
		)
		row3.add_child(eye_btn)

		var fetch_btn: Button = Button.new()
		fetch_btn.text = "🔄 Модели"
		fetch_btn.custom_minimum_size = Vector2(118, 36)
		fetch_btn.pressed.connect(func():
			_fetch_models_for_vendor(vid, fetch_btn)
		)
		row3.add_child(fetch_btn)
		cv.add_child(row3)

		# Строка 4: 12B Safe Mode + Таймаут (с)
		var row4: HFlowContainer = HFlowContainer.new()
		row4.add_theme_constant_override("h_separation", 14)
		row4.add_theme_constant_override("v_separation", 6)

		var safe_cb: CheckBox = CheckBox.new()
		safe_cb.text = "12B Safe Mode (упрощённые промпты для локальных 7B–14B моделей)"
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
		t_lbl.add_theme_font_size_override("font_size", 13)
		t_lbl.add_theme_color_override("font_color", pal["text_muted"])
		timeout_box.add_child(t_lbl)

		var t_spin: SpinBox = SpinBox.new()
		t_spin.min_value = 15
		t_spin.max_value = 1800
		t_spin.step = 15
		t_spin.rounded = true
		t_spin.custom_minimum_size = Vector2(96, 32)
		t_spin.tooltip_text = "Таймаут ответа/потока в секундах (300с по умолчанию для localhost/127.*/192.168.*, 120с для облака)"
		var default_t: int = VendorManager.default_timeout_for_url(str(v_dict.get("base_url", "")))
		t_spin.value = clampi(int(v_dict.get("timeout_sec", default_t)), 15, 1800)
		t_spin.value_changed.connect(func(val: float):
			vendor_manager.update_vendor(vid, {"timeout_sec": clampi(int(val), 15, 1800)})
			vendors_changed.emit()
		)
		timeout_box.add_child(t_spin)
		row4.add_child(timeout_box)
		cv.add_child(row4)

		var models_var: Variant = v_dict.get("models", [])
		if models_var is Array and (models_var as Array).size() > 0:
			var models_flow: HFlowContainer = HFlowContainer.new()
			models_flow.add_theme_constant_override("h_separation", 6)
			models_flow.add_theme_constant_override("v_separation", 6)
			var models_arr: Array = models_var
			var limit: int = min(models_arr.size(), 24)
			for mi in range(limit):
				var m_name: String = str(models_arr[mi])
				var chip_box: HBoxContainer = HBoxContainer.new()
				chip_box.add_theme_constant_override("separation", 2)

				var m_btn: Button = Button.new()
				m_btn.text = m_name
				m_btn.custom_minimum_size = Vector2(0, 30)
				if is_active and m_name == vendor_manager.active_model:
					m_btn.modulate = pal["accent"]
				m_btn.pressed.connect(func():
					_activate_vendor(vid, m_name)
				)
				chip_box.add_child(m_btn)

				var star_btn: Button = Button.new()
				var is_fav: bool = vendor_manager.is_favorite(str(v_dict.get("base_url", "")), m_name) or vendor_manager.is_favorite(vid, m_name)
				star_btn.text = "★" if is_fav else "☆"
				star_btn.custom_minimum_size = Vector2(28, 30)
				star_btn.tooltip_text = "В избранное"
				star_btn.pressed.connect(func():
					vendor_manager.toggle_favorite(str(v_dict.get("base_url", "")), m_name)
					vendors_changed.emit()
					refresh_list()
				)
				chip_box.add_child(star_btn)
				models_flow.add_child(chip_box)

			cv.add_child(models_flow)

		card.add_child(cv)
		_list_vbox.add_child(card)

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
		vendors_changed.emit()
		refresh_list()
		_show_status("Загружено %d моделей от %s" % [models_arr.size(), str(v.get("name", vid))])
	else:
		_show_status("Ошибка загрузки моделей (%s): %s" % [str(v.get("name", vid)), str(res.get("error", "неизвестно"))], true)

class_name SettingsDrawer
extends PanelContainer

signal settings_changed
signal clear_requested
signal models_loaded(count: int, err: String)
signal export_session_requested
signal import_session_requested
signal open_vendors_requested
signal open_mcp_requested
signal ui_scale_changed
signal bg_pattern_changed
signal install_update_requested
signal open_last_sandbox_requested

var current_anchor: Control = null
var toggle_button: Control = null
var is_open: bool = false
var address_history: Array = []
var available_models: Array = []
var model_history: Array = []
var address_to_last_model: Dictionary = {}
var api: ApiClient
var vendor_manager: VendorManager = VendorManager.new()
var timeout_spin: SpinBox
var web_search_enabled: bool = false
var has_last_sandbox_state: bool = false
var last_sandbox_title: String = ""

const SETTINGS_FILE = "user://settings.json"

func _init() -> void:
	visible = false
	top_level = true
	z_index = 100

func setup(api_client: ApiClient, shared_vendor_manager: VendorManager = null) -> void:
	api = api_client
	if shared_vendor_manager != null:
		vendor_manager = shared_vendor_manager
	load_settings()
	vendor_manager.ensure_vendor_from_api(api.base_url, api.provider, api.auth_token, api.model_name, available_models, int(api.request_timeout_sec))
	if api.request_timeout_sec < 15.0:
		var cur_v: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
		if not cur_v.is_empty():
			api.request_timeout_sec = float(int(cur_v.get("timeout_sec", VendorManager.default_timeout_for_url(api.base_url))))
		else:
			api.request_timeout_sec = api.get_effective_request_timeout()
	build_ui()

func _is_current_portrait() -> bool:
	var win: Window = get_window()
	if win == null:
		return false
	var ws: Vector2i = win.size
	return ws.x < ws.y or ws.x < 750

func set_sandbox_resume_info(available: bool, title: String = "") -> void:
	var changed: bool = (has_last_sandbox_state != available) or (last_sandbox_title != title)
	has_last_sandbox_state = available
	last_sandbox_title = title
	if changed and is_open:
		build_ui()

func build_ui() -> void:
	for child in get_children():
		child.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = pal["bg_panel"]
	sb.border_color = pal["border"]
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	add_theme_stylebox_override("panel", sb)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	add_child(root_vbox)

	var active_v: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
	var active_name: String = str(active_v.get("name", api.base_url)) if not active_v.is_empty() else api.base_url
	var info_lbl: Label = Label.new()
	info_lbl.text = "🔌 Активный провайдер: %s · модель: %s" % [active_name, api.model_name]
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_lbl.add_theme_font_size_override("font_size", 13)
	info_lbl.add_theme_color_override("font_color", pal["text_muted"])
	root_vbox.add_child(info_lbl)

	# Блок раздельного базового масштаба интерфейса (Горизонтальная / Вертикальная)
	var scale_panel: PanelContainer = PanelContainer.new()
	var ssb: StyleBoxFlat = StyleBoxFlat.new()
	ssb.bg_color = pal["bg_canvas"]
	ssb.border_color = pal["border"]
	ssb.set_border_width_all(1)
	ssb.set_corner_radius_all(8)
	ssb.content_margin_left = 10
	ssb.content_margin_right = 10
	ssb.content_margin_top = 8
	ssb.content_margin_bottom = 8
	scale_panel.add_theme_stylebox_override("panel", ssb)

	var scale_vbox: VBoxContainer = VBoxContainer.new()
	scale_vbox.add_theme_constant_override("separation", 6)

	var is_port: bool = _is_current_portrait()
	var scale_hdr: HBoxContainer = HBoxContainer.new()
	scale_hdr.add_theme_constant_override("separation", 8)
	var scale_title: Label = Label.new()
	scale_title.text = "🔍 Базовый масштаб интерфейса (сейчас: %s)" % ("Вертикальная" if is_port else "Горизонтальная")
	scale_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_title.add_theme_font_size_override("font_size", 12)
	scale_title.add_theme_color_override("font_color", pal["text_muted"])
	scale_hdr.add_child(scale_title)

	var reset_scale_btn: Button = Button.new()
	reset_scale_btn.text = "↺ 100%"
	reset_scale_btn.custom_minimum_size = Vector2(72, 26)
	reset_scale_btn.tooltip_text = "Сбросить базовый масштаб для обеих ориентаций до 100%"
	reset_scale_btn.pressed.connect(func():
		ThemeManager.reset_ui_scales()
		ui_scale_changed.emit()
	)
	scale_hdr.add_child(reset_scale_btn)
	scale_vbox.add_child(scale_hdr)

	var scale_flow: HFlowContainer = HFlowContainer.new()
	scale_flow.add_theme_constant_override("h_separation", 14)
	scale_flow.add_theme_constant_override("v_separation", 6)

	# Горизонтальная (ПК / широкий экран)
	var land_box: HBoxContainer = HBoxContainer.new()
	land_box.add_theme_constant_override("separation", 4)
	var land_lbl: Label = Label.new()
	land_lbl.text = ("● " if not is_port else "") + "Горизонтальная (ПК):"
	land_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	land_lbl.add_theme_font_size_override("font_size", 12)
	if not is_port:
		land_lbl.add_theme_color_override("font_color", pal["accent"])
	land_box.add_child(land_lbl)

	var land_minus: Button = Button.new()
	land_minus.text = "−"
	land_minus.custom_minimum_size = Vector2(30, 28)
	land_minus.pressed.connect(func():
		ThemeManager.set_ui_scale_landscape(ThemeManager.ui_scale_landscape - ThemeManager.UI_SCALE_STEP)
		ui_scale_changed.emit()
	)
	land_box.add_child(land_minus)

	var land_val: Label = Label.new()
	land_val.text = "%d%%" % int(round(ThemeManager.ui_scale_landscape * 100.0))
	land_val.custom_minimum_size = Vector2(46, 28)
	land_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	land_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	land_box.add_child(land_val)

	var land_plus: Button = Button.new()
	land_plus.text = "+"
	land_plus.custom_minimum_size = Vector2(30, 28)
	land_plus.pressed.connect(func():
		ThemeManager.set_ui_scale_landscape(ThemeManager.ui_scale_landscape + ThemeManager.UI_SCALE_STEP)
		ui_scale_changed.emit()
	)
	land_box.add_child(land_plus)
	scale_flow.add_child(land_box)

	# Вертикальная (портрет / узкое окно)
	var port_box: HBoxContainer = HBoxContainer.new()
	port_box.add_theme_constant_override("separation", 4)
	var port_lbl: Label = Label.new()
	port_lbl.text = ("● " if is_port else "") + "Вертикальная (портрет):"
	port_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	port_lbl.add_theme_font_size_override("font_size", 12)
	if is_port:
		port_lbl.add_theme_color_override("font_color", pal["accent"])
	port_box.add_child(port_lbl)

	var port_minus: Button = Button.new()
	port_minus.text = "−"
	port_minus.custom_minimum_size = Vector2(30, 28)
	port_minus.pressed.connect(func():
		ThemeManager.set_ui_scale_portrait(ThemeManager.ui_scale_portrait - ThemeManager.UI_SCALE_STEP)
		ui_scale_changed.emit()
	)
	port_box.add_child(port_minus)

	var port_val: Label = Label.new()
	port_val.text = "%d%%" % int(round(ThemeManager.ui_scale_portrait * 100.0))
	port_val.custom_minimum_size = Vector2(46, 28)
	port_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	port_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	port_box.add_child(port_val)

	var port_plus: Button = Button.new()
	port_plus.text = "+"
	port_plus.custom_minimum_size = Vector2(30, 28)
	port_plus.pressed.connect(func():
		ThemeManager.set_ui_scale_portrait(ThemeManager.ui_scale_portrait + ThemeManager.UI_SCALE_STEP)
		ui_scale_changed.emit()
	)
	port_box.add_child(port_plus)
	scale_flow.add_child(port_box)

	scale_vbox.add_child(scale_flow)
	scale_panel.add_child(scale_vbox)
	root_vbox.add_child(scale_panel)

	# Блок выбора фонового узора интерфейса
	var pat_panel: PanelContainer = PanelContainer.new()
	var psb: StyleBoxFlat = StyleBoxFlat.new()
	psb.bg_color = pal["bg_canvas"]
	psb.border_color = pal["border"]
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(10)
	psb.content_margin_left = 10
	psb.content_margin_right = 10
	psb.content_margin_top = 8
	psb.content_margin_bottom = 8
	pat_panel.add_theme_stylebox_override("panel", psb)

	var pat_vbox: VBoxContainer = VBoxContainer.new()
	pat_vbox.add_theme_constant_override("separation", 6)

	var pat_title: Label = Label.new()
	pat_title.text = "🖼️ Фоновый узор (чат, игра и песочница)"
	pat_title.add_theme_font_size_override("font_size", 12)
	pat_title.add_theme_color_override("font_color", pal["text_muted"])
	pat_vbox.add_child(pat_title)

	var pat_flow: HFlowContainer = HFlowContainer.new()
	pat_flow.add_theme_constant_override("h_separation", 6)
	pat_flow.add_theme_constant_override("v_separation", 6)

	for pat_id in ThemeManager.BG_PATTERNS:
		var p_btn: Button = Button.new()
		var is_cur_pat: bool = (ThemeManager.bg_pattern == pat_id)
		p_btn.text = ThemeManager.get_bg_pattern_label(pat_id)
		p_btn.custom_minimum_size = Vector2(96, 30)
		p_btn.add_theme_font_size_override("font_size", 12)
		if is_cur_pat:
			var act_sb: StyleBoxFlat = StyleBoxFlat.new()
			act_sb.bg_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.18)
			act_sb.border_color = pal["accent"]
			act_sb.set_border_width_all(2)
			act_sb.set_corner_radius_all(8)
			act_sb.content_margin_left = 10
			act_sb.content_margin_right = 10
			act_sb.content_margin_top = 4
			act_sb.content_margin_bottom = 4
			p_btn.add_theme_stylebox_override("normal", act_sb)
			p_btn.add_theme_stylebox_override("hover", act_sb)
			p_btn.add_theme_color_override("font_color", pal["accent"])
			p_btn.add_theme_color_override("font_hover_color", pal["accent"])
		var chosen_pat: String = pat_id
		p_btn.pressed.connect(func():
			ThemeManager.set_bg_pattern(chosen_pat)
			bg_pattern_changed.emit()
		)
		pat_flow.add_child(p_btn)

	if ThemeManager.bg_pattern == "tg_random":
		var rnd_btn: Button = Button.new()
		rnd_btn.text = "🎲 Новый узор"
		rnd_btn.custom_minimum_size = Vector2(124, 30)
		rnd_btn.add_theme_font_size_override("font_size", 12)
		rnd_btn.add_theme_color_override("font_color", pal["accent"])
		rnd_btn.pressed.connect(func():
			ThemeManager.reshuffle_bg_pattern()
			bg_pattern_changed.emit()
		)
		pat_flow.add_child(rnd_btn)

	pat_vbox.add_child(pat_flow)
	pat_panel.add_child(pat_vbox)
	root_vbox.add_child(pat_panel)

	var drawer_flow: HFlowContainer = HFlowContainer.new()
	drawer_flow.add_theme_constant_override("h_separation", 8)
	drawer_flow.add_theme_constant_override("v_separation", 8)
	root_vbox.add_child(drawer_flow)

	var vendors_open_btn: Button = Button.new()
	vendors_open_btn.text = "🔌 Настроить провайдеров"
	vendors_open_btn.custom_minimum_size = Vector2(200, 38)
	vendors_open_btn.pressed.connect(func():
		close()
		open_vendors_requested.emit()
	)
	drawer_flow.add_child(vendors_open_btn)

	var mcp_open_btn: Button = Button.new()
	mcp_open_btn.text = "🧩 Настроить MCP"
	mcp_open_btn.custom_minimum_size = Vector2(180, 38)
	mcp_open_btn.pressed.connect(func():
		close()
		open_mcp_requested.emit()
	)
	drawer_flow.add_child(mcp_open_btn)

	var timeout_wrap: HBoxContainer = HBoxContainer.new()
	timeout_wrap.add_theme_constant_override("separation", 6)
	var timeout_lbl: Label = Label.new()
	timeout_lbl.text = "⏱️ Таймаут (с):"
	timeout_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	timeout_wrap.add_child(timeout_lbl)
	timeout_spin = SpinBox.new()
	timeout_spin.min_value = 15
	timeout_spin.max_value = 1800
	timeout_spin.step = 15
	timeout_spin.rounded = true
	timeout_spin.custom_minimum_size = Vector2(92, 38)
	timeout_spin.tooltip_text = "Таймаут ответа/потока модели в секундах (300с для localhost/127.*/192.168.*, 120с для облака)"
	timeout_spin.value = api.get_effective_request_timeout()
	timeout_spin.value_changed.connect(func(val: float):
		var clamped_t: int = clampi(int(val), 15, 1800)
		api.request_timeout_sec = float(clamped_t)
		var mv: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
		if not mv.is_empty():
			vendor_manager.update_vendor(str(mv.get("id", "")), {"timeout_sec": clamped_t})
		save_settings()
	)
	timeout_wrap.add_child(timeout_spin)
	drawer_flow.add_child(timeout_wrap)

	var export_btn: Button = Button.new()
	export_btn.text = "💾 Сохранить"
	export_btn.custom_minimum_size = Vector2(124, 38)
	export_btn.pressed.connect(func():
		close()
		export_session_requested.emit()
	)
	drawer_flow.add_child(export_btn)

	var import_btn: Button = Button.new()
	import_btn.text = "📂 Загрузить"
	import_btn.custom_minimum_size = Vector2(124, 38)
	import_btn.pressed.connect(func():
		close()
		import_session_requested.emit()
	)
	drawer_flow.add_child(import_btn)

	var clear_btn: Button = Button.new()
	clear_btn.text = "❌ Сбросить"
	clear_btn.add_theme_color_override("font_color", Color("#f87171") if ThemeManager.is_dark() else Color("#dc2626"))
	clear_btn.custom_minimum_size = Vector2(120, 38)
	clear_btn.pressed.connect(func():
		close()
		clear_requested.emit()
	)
	drawer_flow.add_child(clear_btn)

	if has_last_sandbox_state:
		var sb_btn: Button = Button.new()
		var sb_title: String = last_sandbox_title.strip_edges()
		if sb_title.length() > 26:
			sb_title = sb_title.substr(0, 24) + "…"
		sb_btn.text = ("🕹️ Песочница: " + sb_title) if sb_title != "" else "🕹️ Вернуться в песочницу"
		sb_btn.tooltip_text = "Перейти в последнее состояние песочницы" + ((": " + last_sandbox_title) if last_sandbox_title != "" else "")
		sb_btn.custom_minimum_size = Vector2(0, 38)
		var sb_ac: Color = ThemeManager.get_palette()["accent"]
		var sb_st: StyleBoxFlat = StyleBoxFlat.new()
		sb_st.bg_color = Color(sb_ac.r, sb_ac.g, sb_ac.b, 0.14 if ThemeManager.is_dark() else 0.10)
		sb_st.border_color = sb_ac
		sb_st.set_border_width_all(1)
		sb_st.set_corner_radius_all(8)
		sb_st.content_margin_left = 12
		sb_st.content_margin_right = 12
		sb_st.content_margin_top = 6
		sb_st.content_margin_bottom = 6
		var sb_st_h: StyleBoxFlat = sb_st.duplicate() as StyleBoxFlat
		sb_st_h.bg_color = Color(sb_ac.r, sb_ac.g, sb_ac.b, 0.25 if ThemeManager.is_dark() else 0.18)
		sb_btn.add_theme_stylebox_override("normal", sb_st)
		sb_btn.add_theme_stylebox_override("hover", sb_st_h)
		sb_btn.add_theme_stylebox_override("pressed", sb_st_h)
		sb_btn.add_theme_color_override("font_color", sb_ac)
		sb_btn.add_theme_color_override("font_hover_color", sb_ac)
		sb_btn.add_theme_color_override("font_pressed_color", sb_ac)
		sb_btn.pressed.connect(func():
			close()
			open_last_sandbox_requested.emit()
		)
		drawer_flow.add_child(sb_btn)

	var ver_str: String = str(ProjectSettings.get_setting("application/config/version", "0.5.3"))
	var check_upd_btn: Button = Button.new()
	check_upd_btn.text = "🔄 Проверить обновления (v%s)" % ver_str
	check_upd_btn.custom_minimum_size = Vector2(0, 38)
	check_upd_btn.pressed.connect(func():
		var upd: Node = get_node_or_null("/root/UpdateManager")
		if upd != null and upd.has_method("check_for_updates"):
			upd.call("check_for_updates", true)
	)
	drawer_flow.add_child(check_upd_btn)

	var upd_node: Node = get_node_or_null("/root/UpdateManager")
	var cached_rel_var: Variant = upd_node.get("last_release_info") if upd_node != null else {}
	if cached_rel_var is Dictionary and not (cached_rel_var as Dictionary).is_empty():
		var rel_d: Dictionary = cached_rel_var as Dictionary
		var new_tag: String = str(rel_d.get("tag", rel_d.get("version", "")))
		var install_upd_btn: Button = Button.new()
		install_upd_btn.text = "⬇️ Установить %s" % new_tag
		install_upd_btn.custom_minimum_size = Vector2(0, 38)
		var ac: Color = ThemeManager.get_palette()["accent"]
		var isb: StyleBoxFlat = StyleBoxFlat.new()
		isb.bg_color = Color(ac.r, ac.g, ac.b, 0.16 if ThemeManager.is_dark() else 0.12)
		isb.border_color = ac
		isb.set_border_width_all(1)
		isb.set_corner_radius_all(8)
		isb.content_margin_left = 12
		isb.content_margin_right = 12
		isb.content_margin_top = 6
		isb.content_margin_bottom = 6
		var isb_h: StyleBoxFlat = isb.duplicate() as StyleBoxFlat
		isb_h.bg_color = Color(ac.r, ac.g, ac.b, 0.28 if ThemeManager.is_dark() else 0.22)
		install_upd_btn.add_theme_stylebox_override("normal", isb)
		install_upd_btn.add_theme_stylebox_override("hover", isb_h)
		install_upd_btn.add_theme_stylebox_override("pressed", isb_h)
		install_upd_btn.add_theme_color_override("font_color", ac)
		install_upd_btn.add_theme_color_override("font_hover_color", ac)
		install_upd_btn.add_theme_color_override("font_pressed_color", ac)
		install_upd_btn.pressed.connect(func():
			close()
			install_update_requested.emit()
		)
		drawer_flow.add_child(install_upd_btn)

	var auto_upd_cb: CheckBox = CheckBox.new()
	auto_upd_cb.text = "Автопроверка обновлений"
	auto_upd_cb.button_pressed = bool(upd_node.get("auto_check_updates")) if upd_node != null else true
	auto_upd_cb.toggled.connect(func(pressed: bool):
		var upd: Node = get_node_or_null("/root/UpdateManager")
		if upd != null and upd.has_method("set_auto_check"):
			upd.call("set_auto_check", pressed)
	)
	drawer_flow.add_child(auto_upd_cb)

func toggle_below(anchor: Control, btn: Control) -> void:
	current_anchor = anchor
	toggle_button = btn
	if is_open:
		close()
	else:
		build_ui()
		visible = true
		is_open = true
		call_deferred("_position_drawer")

func _position_drawer() -> void:
	if not is_open:
		return
	var vp: Vector2 = get_viewport_rect().size
	var top_y: float = 56.0
	if current_anchor != null:
		var ar: Rect2 = current_anchor.get_global_rect()
		top_y = ar.position.y + ar.size.y + 6.0
	global_position = Vector2(10.0, top_y)
	size = Vector2(maxf(280.0, vp.x - 20.0), 0.0)

func close() -> void:
	visible = false
	is_open = false

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		var m_pos: Vector2 = (event as InputEventMouseButton).global_position
		var in_drawer: bool = get_global_rect().has_point(m_pos)
		var in_btn: bool = toggle_button != null and toggle_button.get_global_rect().has_point(m_pos)
		if not in_drawer and not in_btn:
			close()

func save_settings() -> void:
	var data: Dictionary = {
		"base_url": api.base_url,
		"provider": api.provider,
		"auth_type": api.auth_type,
		"auth_token": api.auth_token,
		"model_name": api.model_name,
		"history": address_history,
		"model_history": model_history,
		"fast_mode": api.fast_mode,
		"web_search_enabled": web_search_enabled,
		"request_timeout_sec": api.request_timeout_sec,
		"available_models": available_models,
		"address_to_last_model": address_to_last_model
	}
	var f: FileAccess = FileAccess.open(SETTINGS_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  "))

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_FILE):
		return
	var f: FileAccess = FileAccess.open(SETTINGS_FILE, FileAccess.READ)
	if not f:
		return
	var json: Variant = JSON.parse_string(f.get_as_text())
	if json is Dictionary:
		var d: Dictionary = json
		api.base_url = str(d.get("base_url", api.base_url))
		api.provider = str(d.get("provider", "auto"))
		api.auth_type = str(d.get("auth_type", "auto"))
		api.auth_token = str(d.get("auth_token", ""))
		api.model_name = str(d.get("model_name", api.model_name))
		api.fast_mode = bool(d.get("fast_mode", true))
		web_search_enabled = bool(d.get("web_search_enabled", false))
		api.request_timeout_sec = float(d.get("request_timeout_sec", 0.0))
		address_history = d.get("history", [])
		model_history = d.get("model_history", [])
		available_models = d.get("available_models", [])
		address_to_last_model = d.get("address_to_last_model", {})

func apply_vendor_selection(vendor: Dictionary, model_name: String) -> void:
	api.base_url = str(vendor.get("base_url", api.base_url))
	api.provider = str(vendor.get("protocol", "auto"))
	api.auth_token = str(vendor.get("auth_token", ""))
	api.request_timeout_sec = float(int(vendor.get("timeout_sec", VendorManager.default_timeout_for_url(api.base_url))))
	if model_name != "":
		api.model_name = model_name
	var v_models: Variant = vendor.get("models", [])
	if v_models is Array and (v_models as Array).size() > 0:
		available_models.clear()
		for m in (v_models as Array):
			available_models.append(str(m))
	if not address_history.has(api.base_url):
		address_history.insert(0, api.base_url)
	address_to_last_model[api.base_url] = api.model_name
	vendor_manager.set_active(str(vendor.get("id", "")), api.model_name)
	save_settings()
	build_ui()
	settings_changed.emit()

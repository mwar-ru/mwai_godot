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
signal compress_context_requested
signal theme_mode_changed(mode: int)
signal fast_mode_toggled
signal web_search_toggled
signal top_inset_changed

var current_anchor: Control = null
var toggle_button: Control = null
var is_open: bool = false
var address_history: Array = []
var available_models: Array = []
var model_history: Array = []
var address_to_last_model: Dictionary = {}
var api: ApiClient
var vendor_manager: VendorManager = VendorManager.new()
var mcp_manager: McpManager = null
var custom_api_manager: CustomApiManager = null
var timeout_spin: SpinBox
var web_search_enabled: bool = false
var has_last_sandbox_state: bool = false
var last_sandbox_title: String = ""
var _drawer_scroll: ScrollContainer = null
var _drawer_content: VBoxContainer = null
var _info_lbl: Label = null
var _land_val_lbl: Label = null
var _port_val_lbl: Label = null
var _inset_p_btn: Button = null
var _inset_l_btn: Button = null
var _compress_btn: Button = null
var compress_context_available: bool = true
var compress_context_tooltip: String = "Сжать историю диалога в компактное резюме, сохранив ключевые факты"
var _rebuild_scheduled: bool = false
var _dirty_rebuild: bool = true
var _last_built_update_sig: String = ""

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
	_dirty_rebuild = true

func mark_dirty() -> void:
	_dirty_rebuild = true

func set_mcp_managers(p_mcp: McpManager, p_capi: CustomApiManager) -> void:
	mcp_manager = p_mcp
	custom_api_manager = p_capi
	if is_open:
		build_ui()
	else:
		_dirty_rebuild = true

func _is_current_portrait() -> bool:
	var win: Window = get_window()
	if win == null:
		return false
	var ws: Vector2i = win.size
	return ws.x < ws.y or ws.x < 750

func set_compress_context_state(available: bool, tip: String = "") -> void:
	compress_context_available = available
	if tip != "":
		compress_context_tooltip = tip
	if _compress_btn != null and is_instance_valid(_compress_btn):
		_compress_btn.disabled = not compress_context_available
		_compress_btn.tooltip_text = compress_context_tooltip

func set_sandbox_resume_info(available: bool, title: String = "") -> void:
	var changed: bool = (has_last_sandbox_state != available) or (last_sandbox_title != title)
	has_last_sandbox_state = available
	last_sandbox_title = title
	if changed:
		if is_open:
			build_ui()
		else:
			_dirty_rebuild = true

func _make_section_card(parent: VBoxContainer, title_text: String) -> VBoxContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_canvas"], pal["border"], 1, 9, 10, 7))
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	var lbl: Label = Label.new()
	lbl.text = title_text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	lbl.add_theme_color_override("font_color", pal["text_muted"])
	box.add_child(lbl)
	card.add_child(box)
	parent.add_child(card)
	return box

func _make_flow(parent: VBoxContainer, h_sep: int = 6, v_sep: int = 6) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", h_sep)
	flow.add_theme_constant_override("v_separation", v_sep)
	parent.add_child(flow)
	return flow

func _get_mcp_status_counts() -> Dictionary:
	var conf: int = 0
	var conn: int = 0
	if mcp_manager != null:
		conf += mcp_manager.servers.size()
		conn += mcp_manager.get_active_count()
	if custom_api_manager != null:
		conf += custom_api_manager.apis.size()
		conn += custom_api_manager.get_active_count()
	return {"configured": conf, "connected": conn}

func _compute_update_ui_sig() -> String:
	var upd_n: Node = get_node_or_null("/root/UpdateManager")
	if upd_n == null:
		return ""
	var rel_v: Variant = upd_n.get("last_release_info")
	var tag_s: String = str((rel_v as Dictionary).get("tag", (rel_v as Dictionary).get("version", ""))) if (rel_v is Dictionary) else ""
	var dl_ok: String = "1" if bool(upd_n.get("download_completed_100")) else "0"
	var ready_apk: String = "1" if (upd_n.has_method("has_ready_android_apk") and bool(upd_n.call("has_ready_android_apk"))) else "0"
	return "%s|%s|%s" % [tag_s, dl_ok, ready_apk]

func build_ui() -> void:
	_dirty_rebuild = false
	_last_built_update_sig = _compute_update_ui_sig()
	for child in get_children():
		child.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var small_f: int = CommonStyle.caption_font_size()
	add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 11, 10, 10, 12, 0.30 if dark else 0.14))

	_drawer_scroll = ScrollContainer.new()
	_drawer_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_drawer_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_drawer_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_drawer_scroll.clip_contents = true
	CommonStyle.enable_touch_scroll(_drawer_scroll)
	add_child(_drawer_scroll)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 8)
	_drawer_scroll.add_child(root_vbox)
	_drawer_content = root_vbox

	# ===== 1. МОДЕЛЬ И ИНСТРУМЕНТЫ =====
	var sec_ai: VBoxContainer = _make_section_card(root_vbox, "🤖 Модель и инструменты")
	var active_v: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
	var active_name: String = str(active_v.get("name", api.base_url)) if not active_v.is_empty() else api.base_url
	var info_lbl: Label = Label.new()
	info_lbl.text = "Провайдер: %s · %s" % [active_name, api.model_name]
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_lbl.add_theme_font_size_override("font_size", small_f)
	info_lbl.add_theme_color_override("font_color", pal["text"])
	sec_ai.add_child(info_lbl)
	_info_lbl = info_lbl

	var ai_flow: HFlowContainer = _make_flow(sec_ai, 6, 6)

	var vendors_open_btn: Button = Button.new()
	vendors_open_btn.text = "🔌 Провайдеры"
	vendors_open_btn.custom_minimum_size = Vector2(0, 32)
	vendors_open_btn.pressed.connect(func():
		close()
		open_vendors_requested.emit()
	)
	ai_flow.add_child(vendors_open_btn)

	var mcp_counts: Dictionary = _get_mcp_status_counts()
	var mcp_conf: int = int(mcp_counts["configured"])
	var mcp_conn: int = int(mcp_counts["connected"])
	var mcp_open_btn: Button = Button.new()
	if mcp_conn > 0:
		mcp_open_btn.text = "🟢 MCP (%d)" % mcp_conn
	elif mcp_conf > 0:
		mcp_open_btn.text = "🔴 MCP (0/%d)" % mcp_conf
	else:
		mcp_open_btn.text = "🧩 MCP"
	mcp_open_btn.custom_minimum_size = Vector2(0, 32)
	mcp_open_btn.tooltip_text = "Подключение MCP-сервисов, Custom REST API и инструкций для ИИ"
	mcp_open_btn.pressed.connect(func():
		close()
		open_mcp_requested.emit()
	)
	ai_flow.add_child(mcp_open_btn)

	var compress_btn: Button = Button.new()
	compress_btn.text = "🗜️ Сжать контекст"
	compress_btn.custom_minimum_size = Vector2(0, 32)
	compress_btn.disabled = not compress_context_available
	compress_btn.tooltip_text = compress_context_tooltip
	CommonStyle.apply_accent_button_style(compress_btn, compress_context_available, 8, 10, 4)
	compress_btn.pressed.connect(func():
		close()
		compress_context_requested.emit()
	)
	_compress_btn = compress_btn
	ai_flow.add_child(compress_btn)

	var timeout_wrap: HBoxContainer = HBoxContainer.new()
	timeout_wrap.add_theme_constant_override("separation", 5)
	var timeout_lbl: Label = Label.new()
	timeout_lbl.text = "⏱️ Таймаут (с):"
	timeout_lbl.add_theme_font_size_override("font_size", small_f)
	timeout_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	timeout_wrap.add_child(timeout_lbl)
	timeout_spin = SpinBox.new()
	timeout_spin.min_value = 15
	timeout_spin.max_value = 1800
	timeout_spin.step = 15
	timeout_spin.rounded = true
	timeout_spin.custom_minimum_size = Vector2(78, 30)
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
	ai_flow.add_child(timeout_wrap)

	# ===== 2. ОФОРМЛЕНИЕ И ОБОИ =====
	var sec_look: VBoxContainer = _make_section_card(root_vbox, "🎨 Тема и фоновый узор")
	var theme_flow: HFlowContainer = _make_flow(sec_look, 6, 5)
	for t_item in [
		{"mode": ThemeManager.ThemeMode.SYSTEM, "label": "🌓 Авто"},
		{"mode": ThemeManager.ThemeMode.LIGHT, "label": "☀️ Светлая"},
		{"mode": ThemeManager.ThemeMode.DARK, "label": "🌙 Тёмная"}
	]:
		var tm_val: int = int(t_item["mode"])
		var t_btn: Button = Button.new()
		t_btn.text = str(t_item["label"])
		t_btn.custom_minimum_size = Vector2(0, 30)
		t_btn.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(t_btn, ThemeManager.current_mode == tm_val, 8, 9, 4)
		t_btn.pressed.connect(func():
			theme_mode_changed.emit(tm_val)
		)
		theme_flow.add_child(t_btn)

	var pat_flow: HFlowContainer = _make_flow(sec_look, 5, 5)
	for pat_id in ThemeManager.BG_PATTERNS:
		var p_btn: Button = Button.new()
		p_btn.text = ThemeManager.get_bg_pattern_label(pat_id)
		p_btn.custom_minimum_size = Vector2(0, 28)
		p_btn.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(p_btn, ThemeManager.bg_pattern == pat_id, 8, 8, 3)
		var chosen_pat: String = pat_id
		p_btn.pressed.connect(func():
			ThemeManager.set_bg_pattern(chosen_pat)
			bg_pattern_changed.emit()
		)
		pat_flow.add_child(p_btn)

	if ThemeManager.bg_pattern == "tg_random":
		var rnd_btn: Button = Button.new()
		rnd_btn.text = "🎲 Новый узор"
		rnd_btn.custom_minimum_size = Vector2(0, 28)
		rnd_btn.add_theme_font_size_override("font_size", small_f)
		rnd_btn.add_theme_color_override("font_color", pal["accent"])
		rnd_btn.pressed.connect(func():
			ThemeManager.reshuffle_bg_pattern()
			bg_pattern_changed.emit()
		)
		pat_flow.add_child(rnd_btn)

	# ===== 3. МАСШТАБ И ВЕРХНИЙ ОТСТУП =====
	var is_port: bool = _is_current_portrait()
	var sec_scale: VBoxContainer = _make_section_card(root_vbox, "📐 Масштаб и верхний отступ (сейчас: %s)" % ("Вертикальная" if is_port else "Горизонтальная"))
	var scale_flow: HFlowContainer = _make_flow(sec_scale, 10, 6)

	# Горизонтальная масштаб
	var land_box: HBoxContainer = HBoxContainer.new()
	land_box.add_theme_constant_override("separation", 4)
	var land_lbl: Label = Label.new()
	land_lbl.text = ("● " if not is_port else "") + "Гориз.:"
	land_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	land_lbl.add_theme_font_size_override("font_size", small_f)
	if not is_port:
		land_lbl.add_theme_color_override("font_color", pal["accent"])
	land_box.add_child(land_lbl)
	var land_val: Label = Label.new()
	land_val.text = "%d%%" % int(round(ThemeManager.ui_scale_landscape * 100.0))
	land_val.custom_minimum_size = Vector2(44, 28)
	land_val.add_theme_font_size_override("font_size", small_f)
	land_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	land_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_land_val_lbl = land_val
	var land_minus: Button = Button.new()
	land_minus.text = "−"
	land_minus.custom_minimum_size = Vector2(30, 30)
	land_minus.pressed.connect(func():
		ThemeManager.set_ui_scale_landscape(ThemeManager.ui_scale_landscape - ThemeManager.UI_SCALE_STEP)
		refresh_dynamic_labels()
		ui_scale_changed.emit()
	)
	land_box.add_child(land_minus)
	land_box.add_child(land_val)
	var land_plus: Button = Button.new()
	land_plus.text = "+"
	land_plus.custom_minimum_size = Vector2(30, 30)
	land_plus.pressed.connect(func():
		ThemeManager.set_ui_scale_landscape(ThemeManager.ui_scale_landscape + ThemeManager.UI_SCALE_STEP)
		refresh_dynamic_labels()
		ui_scale_changed.emit()
	)
	land_box.add_child(land_plus)
	scale_flow.add_child(land_box)

	# Вертикальная масштаб
	var port_box: HBoxContainer = HBoxContainer.new()
	port_box.add_theme_constant_override("separation", 4)
	var port_lbl: Label = Label.new()
	port_lbl.text = ("● " if is_port else "") + "Верт.:"
	port_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	port_lbl.add_theme_font_size_override("font_size", small_f)
	if is_port:
		port_lbl.add_theme_color_override("font_color", pal["accent"])
	port_box.add_child(port_lbl)
	var port_val: Label = Label.new()
	port_val.text = "%d%%" % int(round(ThemeManager.ui_scale_portrait * 100.0))
	port_val.custom_minimum_size = Vector2(44, 28)
	port_val.add_theme_font_size_override("font_size", small_f)
	port_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	port_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_port_val_lbl = port_val
	var port_minus: Button = Button.new()
	port_minus.text = "−"
	port_minus.custom_minimum_size = Vector2(30, 30)
	port_minus.pressed.connect(func():
		ThemeManager.set_ui_scale_portrait(ThemeManager.ui_scale_portrait - ThemeManager.UI_SCALE_STEP)
		refresh_dynamic_labels()
		ui_scale_changed.emit()
	)
	port_box.add_child(port_minus)
	port_box.add_child(port_val)
	var port_plus: Button = Button.new()
	port_plus.text = "+"
	port_plus.custom_minimum_size = Vector2(30, 30)
	port_plus.pressed.connect(func():
		ThemeManager.set_ui_scale_portrait(ThemeManager.ui_scale_portrait + ThemeManager.UI_SCALE_STEP)
		refresh_dynamic_labels()
		ui_scale_changed.emit()
	)
	port_box.add_child(port_plus)
	scale_flow.add_child(port_box)

	var reset_scale_btn: Button = Button.new()
	reset_scale_btn.text = "↺ 100%"
	reset_scale_btn.custom_minimum_size = Vector2(0, 30)
	reset_scale_btn.add_theme_font_size_override("font_size", small_f)
	reset_scale_btn.pressed.connect(func():
		ThemeManager.reset_ui_scales()
		refresh_dynamic_labels()
		ui_scale_changed.emit()
	)
	scale_flow.add_child(reset_scale_btn)

	# Верхний отступ под шторку / вырез (раздельно для вертикали и горизонтали)
	var inset_flow: HFlowContainer = _make_flow(sec_scale, 8, 5)
	var inset_lbl: Label = Label.new()
	inset_lbl.text = "Отступ сверху (шторка):"
	inset_lbl.add_theme_font_size_override("font_size", small_f)
	inset_lbl.add_theme_color_override("font_color", pal["text_muted"])
	inset_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inset_flow.add_child(inset_lbl)

	var inset_p_btn: Button = Button.new()
	inset_p_btn.text = "📱 Верт.: " + ("Небольшой" if ThemeManager.top_inset_portrait else "Нет")
	inset_p_btn.custom_minimum_size = Vector2(0, 30)
	inset_p_btn.add_theme_font_size_override("font_size", small_f)
	CommonStyle.apply_accent_button_style(inset_p_btn, ThemeManager.top_inset_portrait, 8, 8, 3)
	_inset_p_btn = inset_p_btn
	inset_p_btn.pressed.connect(func():
		ThemeManager.set_top_inset_portrait(not ThemeManager.top_inset_portrait)
		refresh_dynamic_labels()
		top_inset_changed.emit()
	)
	inset_flow.add_child(inset_p_btn)

	var inset_l_btn: Button = Button.new()
	inset_l_btn.text = "🖥️ Гориз.: " + ("Небольшой" if ThemeManager.top_inset_landscape else "Нет")
	inset_l_btn.custom_minimum_size = Vector2(0, 30)
	inset_l_btn.add_theme_font_size_override("font_size", small_f)
	CommonStyle.apply_accent_button_style(inset_l_btn, ThemeManager.top_inset_landscape, 8, 8, 3)
	_inset_l_btn = inset_l_btn
	inset_l_btn.pressed.connect(func():
		ThemeManager.set_top_inset_landscape(not ThemeManager.top_inset_landscape)
		refresh_dynamic_labels()
		top_inset_changed.emit()
	)
	inset_flow.add_child(inset_l_btn)

	# ===== 4. СЕССИЯ И ОБНОВЛЕНИЯ =====
	var sec_sess: VBoxContainer = _make_section_card(root_vbox, "💾 Сессия и обновления")
	var drawer_flow: HFlowContainer = _make_flow(sec_sess, 6, 6)

	var export_btn: Button = Button.new()
	export_btn.text = "💾 Сохранить"
	export_btn.custom_minimum_size = Vector2(0, 32)
	export_btn.pressed.connect(func():
		close()
		export_session_requested.emit()
	)
	drawer_flow.add_child(export_btn)

	var import_btn: Button = Button.new()
	import_btn.text = "📂 Загрузить"
	import_btn.custom_minimum_size = Vector2(0, 32)
	import_btn.pressed.connect(func():
		close()
		import_session_requested.emit()
	)
	drawer_flow.add_child(import_btn)

	var clear_btn: Button = Button.new()
	clear_btn.text = "❌ Сбросить"
	clear_btn.add_theme_color_override("font_color", Color("#f87171") if dark else Color("#dc2626"))
	clear_btn.custom_minimum_size = Vector2(0, 32)
	clear_btn.pressed.connect(func():
		close()
		clear_requested.emit()
	)
	drawer_flow.add_child(clear_btn)

	if has_last_sandbox_state:
		var sb_btn: Button = Button.new()
		var sb_title: String = last_sandbox_title.strip_edges()
		if sb_title.length() > 24:
			sb_title = sb_title.substr(0, 22) + "…"
		sb_btn.text = ("🕹️ Песочница: " + sb_title) if sb_title != "" else "🕹️ Вернуться в песочницу"
		sb_btn.custom_minimum_size = Vector2(0, 32)
		CommonStyle.apply_accent_button_style(sb_btn, true, 8, 10, 4)
		sb_btn.pressed.connect(func():
			close()
			open_last_sandbox_requested.emit()
		)
		drawer_flow.add_child(sb_btn)

	var ver_str: String = str(ProjectSettings.get_setting("application/config/version", "0.5.6"))
	var check_upd_btn: Button = Button.new()
	check_upd_btn.text = "🔄 Обновления (v%s)" % ver_str
	check_upd_btn.custom_minimum_size = Vector2(0, 32)
	check_upd_btn.pressed.connect(func():
		var upd: Node = get_node_or_null("/root/UpdateManager")
		if upd != null and upd.has_method("check_for_updates"):
			check_upd_btn.text = "⏳ Проверка..."
			check_upd_btn.disabled = true
			upd.call("check_for_updates", true)
	)
	drawer_flow.add_child(check_upd_btn)

	var upd_node: Node = get_node_or_null("/root/UpdateManager")
	var cached_rel_var: Variant = upd_node.get("last_release_info") if upd_node != null else {}
	if cached_rel_var is Dictionary and not (cached_rel_var as Dictionary).is_empty():
		var rel_d: Dictionary = cached_rel_var as Dictionary
		var new_tag: String = str(rel_d.get("tag", rel_d.get("version", "")))
		var is_dl_100: bool = bool(upd_node.get("download_completed_100"))
		var has_ready_apk: bool = upd_node != null and upd_node.has_method("has_ready_android_apk") and bool(upd_node.call("has_ready_android_apk"))
		var install_upd_btn: Button = Button.new()
		if has_ready_apk:
			install_upd_btn.text = "📦 Установить скачанный APK (%s)" % new_tag
		else:
			install_upd_btn.text = ("📦 Запустить установщик %s" % new_tag) if is_dl_100 else ("⬇️ Установить %s" % new_tag)
		install_upd_btn.custom_minimum_size = Vector2(0, 32)
		CommonStyle.apply_accent_button_style(install_upd_btn, true, 8, 10, 4)
		install_upd_btn.pressed.connect(func():
			install_update_requested.emit()
		)
		drawer_flow.add_child(install_upd_btn)
		if is_dl_100:
			var manual_gh_btn: Button = Button.new()
			manual_gh_btn.text = "🌐 Скачать с GitHub вручную"
			manual_gh_btn.tooltip_text = "Открыть страницу релиза или прямое скачивание APK/ZIP в браузере (резервный способ)"
			manual_gh_btn.custom_minimum_size = Vector2(0, 32)
			CommonStyle.apply_accent_button_style(manual_gh_btn, false, 8, 10, 4)
			manual_gh_btn.pressed.connect(func():
				var upd_m: Node = get_node_or_null("/root/UpdateManager")
				if upd_m != null and upd_m.has_method("open_github_release_fallback"):
					upd_m.call("open_github_release_fallback")
			)
			drawer_flow.add_child(manual_gh_btn)

	var auto_upd_cb: CheckBox = CheckBox.new()
	auto_upd_cb.text = "Автопроверка обновлений"
	auto_upd_cb.add_theme_font_size_override("font_size", small_f)
	auto_upd_cb.button_pressed = bool(upd_node.get("auto_check_updates")) if upd_node != null else true
	auto_upd_cb.toggled.connect(func(pressed: bool):
		var upd: Node = get_node_or_null("/root/UpdateManager")
		if upd != null and upd.has_method("set_auto_check"):
			upd.call("set_auto_check", pressed)
	)
	drawer_flow.add_child(auto_upd_cb)

func refresh_dynamic_labels() -> void:
	if _land_val_lbl != null and is_instance_valid(_land_val_lbl):
		_land_val_lbl.text = "%d%%" % int(round(ThemeManager.ui_scale_landscape * 100.0))
	if _port_val_lbl != null and is_instance_valid(_port_val_lbl):
		_port_val_lbl.text = "%d%%" % int(round(ThemeManager.ui_scale_portrait * 100.0))
	if _inset_p_btn != null and is_instance_valid(_inset_p_btn):
		_inset_p_btn.text = "📱 Верт.: " + ("Небольшой" if ThemeManager.top_inset_portrait else "Нет")
		CommonStyle.apply_accent_button_style(_inset_p_btn, ThemeManager.top_inset_portrait, 8, 8, 3)
	if _inset_l_btn != null and is_instance_valid(_inset_l_btn):
		_inset_l_btn.text = "🖥️ Гориз.: " + ("Небольшой" if ThemeManager.top_inset_landscape else "Нет")
		CommonStyle.apply_accent_button_style(_inset_l_btn, ThemeManager.top_inset_landscape, 8, 8, 3)
	if _info_lbl != null and is_instance_valid(_info_lbl) and vendor_manager != null and api != null:
		var av: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
		var aname: String = str(av.get("name", api.base_url)) if not av.is_empty() else api.base_url
		_info_lbl.text = "Провайдер: %s · %s" % [aname, api.model_name]

func schedule_rebuild() -> void:
	if not is_open or _rebuild_scheduled:
		return
	_rebuild_scheduled = true
	call_deferred("_run_scheduled_rebuild")

func _run_scheduled_rebuild() -> void:
	_rebuild_scheduled = false
	if not is_open:
		return
	build_ui()
	call_deferred("_position_drawer", false)

func toggle_below(anchor: Control, btn: Control) -> void:
	current_anchor = anchor
	toggle_button = btn
	if is_open:
		close()
	else:
		if _dirty_rebuild or get_child_count() == 0 or _compute_update_ui_sig() != _last_built_update_sig:
			build_ui()
		else:
			refresh_dynamic_labels()
		is_open = true
		_apply_drawer_width_and_pos()
		modulate.a = 0.0
		visible = true
		_finish_open_after_layout()

func _compute_drawer_frame() -> Dictionary:
	var vp: Vector2 = get_viewport_rect().size
	var kb_h: float = CommonStyle.get_virtual_keyboard_height_ui(self)
	var top_safe: float = float(CommonStyle.get_top_safe_inset_ui(self))
	var top_y: float = maxf(top_safe + 4.0, 52.0)
	if current_anchor != null and is_instance_valid(current_anchor):
		var ar: Rect2 = current_anchor.get_global_rect()
		top_y = maxf(top_safe + 4.0, ar.position.y + ar.size.y + 6.0)
	var drawer_w: float = minf(maxf(200.0, vp.x - 16.0), 740.0)
	var left_x: float = clampf((vp.x - drawer_w) * 0.5, 8.0, maxf(8.0, vp.x - drawer_w - 8.0))
	var avail_h: float = maxf(140.0, vp.y - kb_h - top_y - 10.0)
	return {"left_x": left_x, "top_y": top_y, "w": drawer_w, "avail_h": avail_h}

func _apply_drawer_width_and_pos() -> void:
	var f: Dictionary = _compute_drawer_frame()
	global_position = Vector2(float(f["left_x"]), float(f["top_y"]))
	size = Vector2(float(f["w"]), minf(float(f["avail_h"]), 360.0))

func _finish_open_after_layout() -> void:
	await get_tree().process_frame
	if not is_open or not is_instance_valid(self):
		return
	_position_drawer(true)

func _position_drawer(animate: bool = false) -> void:
	if not is_open:
		return
	var f: Dictionary = _compute_drawer_frame()
	var drawer_w: float = float(f["w"])
	var avail_h: float = float(f["avail_h"])
	global_position = Vector2(float(f["left_x"]), float(f["top_y"]))
	var target_h: float = avail_h
	if _drawer_content != null and is_instance_valid(_drawer_content):
		_drawer_content.reset_size()
		var content_h: float = _drawer_content.get_combined_minimum_size().y + 22.0
		if content_h > 80.0:
			target_h = minf(avail_h, content_h)
	size = Vector2(drawer_w, target_h)
	if animate:
		CommonStyle.animate_popup_open(self)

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
		var in_drawer: bool = get_global_rect().has_point(m_pos)
		var in_btn: bool = toggle_button != null and is_instance_valid(toggle_button) and toggle_button.get_global_rect().has_point(m_pos)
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

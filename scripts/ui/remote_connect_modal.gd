class_name RemoteConnectModal
extends Control

signal closed

var remote_manager: RemoteHostManager = null
var _dim: ColorRect = null
var _card: PanelContainer = null
var _scroll: ScrollContainer = null
var _content: VBoxContainer = null
var _tab: String = "client" # "client" | "host"
var _status_msg: String = ""
var _status_is_err: bool = false

# Host form refs
var _host_en_cb: CheckBox = null
var _host_name_le: LineEdit = null
var _host_pwd_le: LineEdit = null
var _host_req_pwd_cb: CheckBox = null
var _host_port_le: LineEdit = null

# Client form refs
var _cli_host_le: LineEdit = null
var _cli_port_le: LineEdit = null
var _cli_name_le: LineEdit = null
var _cli_pwd_le: LineEdit = null
var _cli_draft: Dictionary = {"host": "", "port": "18480", "name": "", "pwd": ""}

func setup(mgr: RemoteHostManager) -> void:
	remote_manager = mgr
	visible = false
	z_index = 128
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if remote_manager != null:
		remote_manager.discovered_devices_changed.connect(func(_devs: Array):
			if visible and _tab == "client":
				_rebuild()
		)
		remote_manager.server_state_changed.connect(func(_r: bool, _p: int):
			if visible:
				_rebuild()
		)
		remote_manager.client_connected.connect(func(info: Dictionary):
			_status_msg = "✅ Подключено к «%s»" % str(info.get("name", ""))
			_status_is_err = false
			if visible:
				close_modal()
		)
		remote_manager.client_error.connect(func(err_msg: String):
			_status_msg = "❌ " + err_msg
			_status_is_err = true
			if visible:
				_rebuild()
		)

func _ensure_ui() -> void:
	if _card != null and is_instance_valid(_card):
		return
	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.0, 0.0, 0.0, 0.62)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(func(ev: InputEvent):
		if CommonStyle.is_press_event(ev):
			close_modal()
	)
	add_child(_dim)

	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.clip_contents = true
	add_child(_card)

	var mg: MarginContainer = MarginContainer.new()
	mg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mg.add_theme_constant_override("margin_left", 14)
	mg.add_theme_constant_override("margin_right", 14)
	mg.add_theme_constant_override("margin_top", 12)
	mg.add_theme_constant_override("margin_bottom", 12)
	_card.add_child(mg)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mg.add_child(_scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	_scroll.add_child(_content)

var _resize_connected: bool = false

func _ready() -> void:
	_connect_resize()

func _connect_resize() -> void:
	if _resize_connected:
		return
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
		_resize_connected = true

func _on_viewport_resized() -> void:
	if visible:
		resize_modal()

func open_modal(initial_tab: String = "") -> void:
	_ensure_ui()
	_connect_resize()
	if initial_tab != "":
		_tab = initial_tab
	_status_msg = ""
	_status_is_err = false
	if remote_manager != null:
		remote_manager.start_lan_discovery_listener()
	visible = true
	resize_modal()
	_rebuild()

func close_modal() -> void:
	visible = false
	if remote_manager != null:
		remote_manager.stop_lan_discovery_listener()
	closed.emit()

func resize_modal() -> void:
	if _card == null or not is_instance_valid(_card):
		return
	var vp: Vector2 = get_viewport_rect().size
	var w: float = minf(maxf(200.0, vp.x - 16.0), 580.0)
	var h: float = minf(maxf(200.0, vp.y - 28.0), 680.0)
	_card.custom_minimum_size = Vector2.ZERO
	_card.position = Vector2(maxf(8.0, floorf((vp.x - w) * 0.5)), maxf(12.0, floorf((vp.y - h) * 0.5)))
	_card.size = Vector2(w, h)

func _style_input(le: LineEdit) -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.custom_minimum_size = Vector2(0, 34)
	le.add_theme_stylebox_override("normal", CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 8, 8, 4))
	le.add_theme_stylebox_override("focus", CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["accent"], 1, 8, 8, 4))
	le.add_theme_color_override("font_color", pal["text"])
	le.add_theme_color_override("font_placeholder_color", pal["text_muted"])

func _make_card(title: String) -> VBoxContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.clip_contents = true
	pc.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 10, 12, 10))
	_content.add_child(pc)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	pc.add_child(vb)
	if title != "":
		var l: Label = Label.new()
		l.text = title
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(0, 14))
		l.add_theme_color_override("font_color", pal["text"])
		vb.add_child(l)
	return vb

func _rebuild() -> void:
	if _content == null or not is_instance_valid(_content) or remote_manager == null:
		return
	for ch in _content.get_children():
		ch.queue_free()
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var ok_col: Color = Color("#22c55e") if dark else Color("#15803d")
	var err_col: Color = Color("#f87171") if dark else Color("#dc2626")
	var small_f: int = CommonStyle.ui_font_size(-1, 13)

	_card.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 12, 0, 0))

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", 8)
	var t_lbl: Label = Label.new()
	t_lbl.text = "🌐 Удалённый доступ"
	t_lbl.tooltip_text = "Удалённый доступ (LAN / Tailscale)"
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_size_override("font_size", CommonStyle.heading_font_size())
	t_lbl.add_theme_color_override("font_color", pal["text"])
	hdr.add_child(t_lbl)
	var close_b: Button = Button.new()
	close_b.text = "✕"
	close_b.custom_minimum_size = Vector2(34, 34)
	close_b.pressed.connect(close_modal)
	hdr.add_child(close_b)
	_content.add_child(hdr)

	# Switcher tabs
	var tabs: HFlowContainer = HFlowContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 6)
	var btn_cli: Button = Button.new()
	btn_cli.text = "📱 Подключение"
	btn_cli.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_cli.custom_minimum_size = Vector2(128, 36)
	btn_cli.clip_text = true
	CommonStyle.apply_accent_button_style(btn_cli, _tab == "client", 8, 10, 4)
	btn_cli.pressed.connect(func(): _tab = "client"; _rebuild())
	tabs.add_child(btn_cli)

	var srv_dot: String = "🟢" if remote_manager.is_server_running() else "⚪"
	var btn_host: Button = Button.new()
	btn_host.text = "%s Режим сервера" % srv_dot
	btn_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_host.custom_minimum_size = Vector2(128, 36)
	btn_host.clip_text = true
	CommonStyle.apply_accent_button_style(btn_host, _tab == "host", 8, 10, 4)
	btn_host.pressed.connect(func(): _tab = "host"; _rebuild())
	tabs.add_child(btn_host)
	_content.add_child(tabs)

	if _status_msg != "":
		var st_l: Label = Label.new()
		st_l.text = _status_msg
		st_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		st_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st_l.add_theme_font_size_override("font_size", small_f)
		st_l.add_theme_color_override("font_color", err_col if _status_is_err else ok_col)
		_content.add_child(st_l)

	if _tab == "host":
		_build_host_tab(pal, small_f, ok_col)
	else:
		_build_client_tab(pal, small_f, ok_col)

func _build_host_tab(pal: Dictionary, small_f: int, ok_col: Color) -> void:
	var vb: VBoxContainer = _make_card("🖥️ Настройки этого устройства как сервера")

	var st_lbl: Label = Label.new()
	st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st_lbl.add_theme_font_size_override("font_size", small_f)
	if remote_manager.is_server_running():
		st_lbl.text = "🟢 Сервер активен на порту %d (0.0.0.0 — доступен в LAN и Tailscale)" % remote_manager.server_port
		st_lbl.add_theme_color_override("font_color", ok_col)
	else:
		st_lbl.text = "⚪ Сервер выключен. Состояние сервера сохраняется между запусками программы."
		st_lbl.add_theme_color_override("font_color", pal["text_muted"])
	vb.add_child(st_lbl)

	_host_en_cb = CheckBox.new()
	_host_en_cb.text = "Включить режим сервера (сохранять между запусками)"
	_host_en_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host_en_cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_host_en_cb.button_pressed = remote_manager.server_enabled
	_host_en_cb.add_theme_font_size_override("font_size", small_f)
	_host_en_cb.add_theme_color_override("font_color", pal["text"])
	vb.add_child(_host_en_cb)

	var nl: Label = Label.new()
	nl.text = "Имя устройства (показывается клиентам):"
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.add_theme_font_size_override("font_size", small_f)
	nl.add_theme_color_override("font_color", pal["text_muted"])
	vb.add_child(nl)
	_host_name_le = LineEdit.new()
	_host_name_le.text = remote_manager.device_name
	_host_name_le.placeholder_text = RemoteHostManager.get_default_device_name()
	_style_input(_host_name_le)
	vb.add_child(_host_name_le)

	var pl: Label = Label.new()
	pl.text = "Пароль подключения:"
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pl.add_theme_font_size_override("font_size", small_f)
	pl.add_theme_color_override("font_color", pal["text_muted"])
	vb.add_child(pl)
	_host_pwd_le = LineEdit.new()
	_host_pwd_le.text = remote_manager.server_password
	_host_pwd_le.secret = true
	_host_pwd_le.placeholder_text = "Придумайте пароль для клиентов..."
	_style_input(_host_pwd_le)
	vb.add_child(_host_pwd_le)

	var pr_row: HFlowContainer = HFlowContainer.new()
	pr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr_row.add_theme_constant_override("h_separation", 8)
	pr_row.add_theme_constant_override("v_separation", 4)
	var pr_lbl: Label = Label.new()
	pr_lbl.text = "Порт (TCP):"
	pr_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pr_lbl.add_theme_font_size_override("font_size", small_f)
	pr_lbl.add_theme_color_override("font_color", pal["text_muted"])
	pr_row.add_child(pr_lbl)
	_host_port_le = LineEdit.new()
	_host_port_le.text = str(remote_manager.server_port)
	_style_input(_host_port_le)
	_host_port_le.size_flags_horizontal = Control.SIZE_FILL
	_host_port_le.custom_minimum_size = Vector2(92, 34)
	pr_row.add_child(_host_port_le)
	vb.add_child(pr_row)

	_host_req_pwd_cb = CheckBox.new()
	_host_req_pwd_cb.text = "🔒 Запрашивать пароль при каждом подключении"
	_host_req_pwd_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host_req_pwd_cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_host_req_pwd_cb.button_pressed = remote_manager.require_password_every_time
	_host_req_pwd_cb.add_theme_font_size_override("font_size", small_f)
	_host_req_pwd_cb.add_theme_color_override("font_color", pal["text"])
	vb.add_child(_host_req_pwd_cb)

	var act_row: HFlowContainer = HFlowContainer.new()
	act_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.add_theme_constant_override("h_separation", 8)
	act_row.add_theme_constant_override("v_separation", 6)
	var save_b: Button = Button.new()
	save_b.text = "💾 Сохранить и применить"
	save_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_b.custom_minimum_size = Vector2(160, 38)
	save_b.clip_text = true
	CommonStyle.apply_accent_button_style(save_b, true, 8, 12, 4)
	save_b.pressed.connect(func():
		var res: Dictionary = remote_manager.configure_and_apply_server(
			_host_en_cb.button_pressed,
			_host_name_le.text,
			_host_pwd_le.text,
			_host_req_pwd_cb.button_pressed,
			int(_host_port_le.text.strip_edges()) if _host_port_le.text.strip_edges().is_valid_int() else RemoteHostManager.DEFAULT_PORT
		)
		if not bool(res.get("ok", false)):
			_status_msg = "❌ " + str(res.get("error", "Ошибка"))
			_status_is_err = true
		else:
			_status_msg = "✅ Настройки сервера применены" if remote_manager.is_server_running() else "⚪ Сервер остановлен"
			_status_is_err = false
		_rebuild()
	)
	act_row.add_child(save_b)

	var rev_b: Button = Button.new()
	rev_b.text = "🔑 Сбросить токены"
	rev_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rev_b.custom_minimum_size = Vector2(140, 38)
	rev_b.clip_text = true
	CommonStyle.apply_accent_button_style(rev_b, false, 8, 10, 4)
	rev_b.pressed.connect(func():
		remote_manager.revoke_all_trusted_tokens()
		_status_msg = "🔑 Все доверенные клиенты сброшены (потребуется пароль)"
		_status_is_err = false
		_rebuild()
	)
	act_row.add_child(rev_b)
	vb.add_child(act_row)

	# Local IPs (LAN & Tailscale)
	var ips: Array[String] = RemoteHostManager.get_local_ipv4_addresses()
	if not ips.is_empty():
		var ip_vb: VBoxContainer = _make_card("📡 Адреса этого устройства (LAN / Tailscale)")
		for ip in ips:
			var r: HFlowContainer = HFlowContainer.new()
			r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_theme_constant_override("h_separation", 8)
			r.add_theme_constant_override("v_separation", 4)
			var addr_s: String = "%s:%d" % [ip, remote_manager.server_port]
			var tag: String = " (Tailscale)" if ip.begins_with("100.") else " (LAN)"
			var il: Label = Label.new()
			il.text = addr_s + tag
			il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			il.custom_minimum_size = Vector2(140, 0)
			il.add_theme_font_size_override("font_size", small_f)
			il.add_theme_color_override("font_color", pal["text"])
			r.add_child(il)
			var cb: Button = Button.new()
			cb.text = "Копировать"
			cb.custom_minimum_size = Vector2(0, 30)
			CommonStyle.apply_accent_button_style(cb, false, 7, 10, 2)
			var copy_ip: String = ip
			cb.pressed.connect(func():
				DisplayServer.clipboard_set(copy_ip)
				_status_msg = "📋 Скопировано: " + copy_ip
				_status_is_err = false
				_rebuild()
			)
			r.add_child(cb)
			ip_vb.add_child(r)

func _build_client_tab(pal: Dictionary, small_f: int, ok_col: Color) -> void:
	if remote_manager.client_active:
		var act_vb: VBoxContainer = _make_card("🟢 Активное подключение")
		var al: Label = Label.new()
		al.text = "Подключено к: %s (%s:%d)\nЛокальная сессия на этом устройстве сохранена отдельно и не изменяется." % [remote_manager.client_device_name, remote_manager.client_host, remote_manager.client_port]
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		al.add_theme_font_size_override("font_size", small_f)
		al.add_theme_color_override("font_color", ok_col)
		act_vb.add_child(al)
		var dc_b: Button = Button.new()
		dc_b.text = "🔌 Отключиться от сервера"
		dc_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dc_b.custom_minimum_size = Vector2(0, 36)
		dc_b.clip_text = true
		CommonStyle.apply_accent_button_style(dc_b, false, 8, 12, 4)
		dc_b.pressed.connect(func():
			remote_manager.disconnect_client("Отключено пользователем")
			_rebuild()
		)
		act_vb.add_child(dc_b)

	# Saved devices
	if not remote_manager.saved_devices.is_empty():
		var sv_vb: VBoxContainer = _make_card("⭐ Сохранённые устройства (без сохранения чужих сессий)")
		for dev_v in remote_manager.saved_devices:
			if not (dev_v is Dictionary):
				continue
			var dev: Dictionary = dev_v as Dictionary
			var d_id: String = str(dev.get("id", ""))
			var d_name: String = str(dev.get("name", ""))
			var d_host: String = str(dev.get("host", ""))
			var d_port: int = int(dev.get("port", RemoteHostManager.DEFAULT_PORT))
			var d_tok: String = str(dev.get("token", ""))
			var row: HFlowContainer = HFlowContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_constant_override("h_separation", 6)
			row.add_theme_constant_override("v_separation", 4)
			var lbl: Label = Label.new()
			lbl.text = "%s (%s:%d)%s" % [d_name, d_host, d_port, " · авто-вход" if d_tok != "" else " · по паролю"]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.custom_minimum_size = Vector2(140, 0)
			lbl.add_theme_font_size_override("font_size", small_f)
			lbl.add_theme_color_override("font_color", pal["text"])
			row.add_child(lbl)
			var btns_hb: HBoxContainer = HBoxContainer.new()
			btns_hb.add_theme_constant_override("separation", 6)
			var conn_b: Button = Button.new()
			conn_b.text = "Подключить"
			conn_b.custom_minimum_size = Vector2(0, 32)
			CommonStyle.apply_accent_button_style(conn_b, true, 7, 10, 2)
			conn_b.pressed.connect(func():
				if d_tok != "":
					_status_msg = "⏳ Подключаюсь к %s..." % d_name
					_status_is_err = false
					_rebuild()
					remote_manager.connect_to_host(d_host, d_port, d_name, "", d_tok)
				else:
					_cli_draft = {"host": d_host, "port": str(d_port), "name": d_name, "pwd": ""}
					_status_msg = "🔒 Введите пароль ниже для подключения к «%s»" % d_name
					_status_is_err = false
					_rebuild()
			)
			btns_hb.add_child(conn_b)
			var del_b: Button = Button.new()
			del_b.text = "🗑"
			del_b.custom_minimum_size = Vector2(34, 32)
			CommonStyle.apply_accent_button_style(del_b, false, 7, 4, 2)
			del_b.pressed.connect(func():
				remote_manager.remove_saved_device(d_id)
				_rebuild()
			)
			btns_hb.add_child(del_b)
			row.add_child(btns_hb)
			sv_vb.add_child(row)

	# Discovered LAN devices
	var found_devs: Array = remote_manager.get_discovered_devices()
	var lan_vb: VBoxContainer = _make_card("📡 Найдено в локальной сети (LAN)")
	if found_devs.is_empty():
		var empty_l: Label = Label.new()
		empty_l.text = "Поиск серверов в локальной сети... Для Tailscale или другой подсети введите адрес вручную ниже."
		empty_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_l.add_theme_font_size_override("font_size", small_f)
		empty_l.add_theme_color_override("font_color", pal["text_muted"])
		lan_vb.add_child(empty_l)
	else:
		for fd_v in found_devs:
			var fd: Dictionary = fd_v as Dictionary
			var fn: String = str(fd.get("name", ""))
			var fh: String = str(fd.get("host", ""))
			var fp: int = int(fd.get("port", RemoteHostManager.DEFAULT_PORT))
			var fr: HFlowContainer = HFlowContainer.new()
			fr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fr.add_theme_constant_override("h_separation", 6)
			fr.add_theme_constant_override("v_separation", 4)
			var fl: Label = Label.new()
			fl.text = "🖥️ %s (%s:%d)" % [fn, fh, fp]
			fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			fl.custom_minimum_size = Vector2(140, 0)
			fl.add_theme_font_size_override("font_size", small_f)
			fl.add_theme_color_override("font_color", pal["text"])
			fr.add_child(fl)
			var pick_b: Button = Button.new()
			pick_b.text = "Выбрать"
			pick_b.custom_minimum_size = Vector2(0, 30)
			CommonStyle.apply_accent_button_style(pick_b, false, 7, 10, 2)
			pick_b.pressed.connect(func():
				_cli_draft["host"] = fh
				_cli_draft["port"] = str(fp)
				_cli_draft["name"] = fn
				_rebuild()
			)
			fr.add_child(pick_b)
			lan_vb.add_child(fr)

	# Manual connect form (LAN / Tailscale IP or MagicDNS)
	var man_vb: VBoxContainer = _make_card("🔗 Подключение вручную (LAN / Tailscale)")
	_cli_host_le = LineEdit.new()
	_cli_host_le.text = str(_cli_draft.get("host", ""))
	_cli_host_le.placeholder_text = "IP-адрес или Tailscale-имя"
	_cli_host_le.text_changed.connect(func(v: String): _cli_draft["host"] = v)
	_style_input(_cli_host_le)
	man_vb.add_child(_cli_host_le)

	var hp_row: HFlowContainer = HFlowContainer.new()
	hp_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_row.add_theme_constant_override("h_separation", 8)
	hp_row.add_theme_constant_override("v_separation", 6)
	_cli_name_le = LineEdit.new()
	_cli_name_le.text = str(_cli_draft.get("name", ""))
	_cli_name_le.placeholder_text = "Имя устройства (необязательно)"
	_cli_name_le.text_changed.connect(func(v: String): _cli_draft["name"] = v)
	_style_input(_cli_name_le)
	_cli_name_le.custom_minimum_size = Vector2(140, 34)
	hp_row.add_child(_cli_name_le)

	_cli_port_le = LineEdit.new()
	_cli_port_le.text = str(_cli_draft.get("port", "18480"))
	_cli_port_le.placeholder_text = "Порт"
	_cli_port_le.text_changed.connect(func(v: String): _cli_draft["port"] = v)
	_style_input(_cli_port_le)
	_cli_port_le.size_flags_horizontal = Control.SIZE_FILL
	_cli_port_le.custom_minimum_size = Vector2(84, 34)
	hp_row.add_child(_cli_port_le)
	man_vb.add_child(hp_row)

	_cli_pwd_le = LineEdit.new()
	_cli_pwd_le.text = str(_cli_draft.get("pwd", ""))
	_cli_pwd_le.secret = true
	_cli_pwd_le.placeholder_text = "Пароль сервера"
	_cli_pwd_le.text_changed.connect(func(v: String): _cli_draft["pwd"] = v)
	_style_input(_cli_pwd_le)
	man_vb.add_child(_cli_pwd_le)

	var go_b: Button = Button.new()
	go_b.text = "🌐 Подключиться"
	go_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go_b.custom_minimum_size = Vector2(0, 38)
	CommonStyle.apply_accent_button_style(go_b, true, 8, 12, 4)
	go_b.pressed.connect(func():
		var h_s: String = _cli_host_le.text.strip_edges()
		var p_i: int = int(_cli_port_le.text.strip_edges()) if _cli_port_le.text.strip_edges().is_valid_int() else RemoteHostManager.DEFAULT_PORT
		var n_s: String = _cli_name_le.text.strip_edges()
		var pw_s: String = _cli_pwd_le.text
		_status_msg = "⏳ Подключаюсь к %s:%d..." % [h_s, p_i]
		_status_is_err = false
		_rebuild()
		remote_manager.connect_to_host(h_s, p_i, n_s, pw_s, "")
	)
	man_vb.add_child(go_b)

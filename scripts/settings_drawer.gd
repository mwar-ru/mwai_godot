class_name SettingsDrawer
extends PanelContainer

signal settings_changed
signal clear_requested
signal models_loaded(count: int, err: String)
signal export_session_requested
signal import_session_requested
signal open_vendors_requested
signal open_mcp_requested
signal open_remote_modal_requested
signal open_slash_commands_requested
signal open_patch_notes_requested
signal open_system_log_requested
signal ui_scale_changed
signal bg_pattern_changed
signal install_update_requested
signal open_last_sandbox_requested
signal compress_context_requested
signal theme_mode_changed(mode: int)
signal fast_mode_toggled
signal web_search_toggled
signal top_inset_changed
signal input_min_lines_changed
signal code_font_size_changed(new_size: int)
signal code_word_wrap_changed(enabled: bool)
signal project_contexts_dir_changed(new_dir: String)
signal html_preview_mode_changed(enabled: bool)
signal agent_max_steps_changed(new_limit: int)
signal auto_compress_settings_changed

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
var remote_manager: RemoteHostManager = null
var custom_api_manager: CustomApiManager = null
var sound_manager: SoundManager = null
var slash_manager: SlashCommandManager = null
var project_manager: ProjectModeManager = null
var git_manager: GitGithubManager = null
var web_search_manager: WebSearchManager = null
var _current_page: String = "hub" # "hub" | "model_context" | "search_tools" | "projects_git" | "appearance" | "sounds" | "session" | "updates"
var _web_search_key_visible: bool = false
var _web_search_status: String = ""
var _git_section_expanded: bool = true
var _git_creds_expanded: bool = false
var _git_paths_expanded: bool = false
var _git_author_expanded: bool = false
var _git_guide_expanded: bool = false
var _git_token_visible: bool = false
var _git_test_status: String = ""
var _git_dir_dialog: FileDialog = null
var _git_dir_edit_ref: LineEdit = null
var _git_root_dialog: FileDialog = null
var _git_root_edit_ref: LineEdit = null
var auto_compress_enabled: bool = false
var auto_compress_mode: String = "percent"
var auto_compress_percent: int = 75
var auto_compress_tokens: int = 64000
var _sounds_expanded: bool = false
var _sound_file_dialog: FileDialog = null
var _picking_sound_id: String = ""
var _sound_error_text: String = ""
var _sound_path_drafts: Dictionary = {}
var _sound_vol_lbl: Label = null
var timeout_spin: SpinBox
var agent_max_steps: int = 0
var _agent_steps_edit: LineEdit = null
var web_search_enabled: bool = false
var has_last_sandbox_state: bool = false
var last_sandbox_title: String = ""
var _drawer_scroll: ScrollContainer = null
var _drawer_content: VBoxContainer = null
var _info_lbl: Label = null
var _scale_val_lbl: Label = null
var _input_lines_val_lbl: Label = null
var _input_lines_minus_btn: Button = null
var _input_lines_plus_btn: Button = null
var _code_fs_edit: LineEdit = null
var _code_fs_minus_btn: Button = null
var _code_fs_plus_btn: Button = null
var _code_fs_auto_btn: Button = null
var _code_wrap_btn: Button = null
var _proj_ctx_edit: LineEdit = null
var _proj_ctx_dir_dialog: FileDialog = null
var _inset_cur_btn: Button = null
var _compress_btn: Button = null
var compress_context_available: bool = true
var compress_context_tooltip: String = "Сжать историю диалога в компактное резюме, сохранив ключевые факты"
var _rebuild_scheduled: bool = false
var _dirty_rebuild: bool = true
var _last_built_update_sig: String = ""
var _last_built_is_portrait: int = -1

const SETTINGS_FILE = "user://settings.json"

func _init() -> void:
	visible = false
	top_level = true
	z_index = 100

func setup(api_client: ApiClient, shared_vendor_manager: VendorManager = null, shared_sound_manager: SoundManager = null, shared_slash_manager: SlashCommandManager = null) -> void:
	api = api_client
	if shared_vendor_manager != null:
		vendor_manager = shared_vendor_manager
	if shared_sound_manager != null:
		sound_manager = shared_sound_manager
	if shared_slash_manager != null:
		slash_manager = shared_slash_manager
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

func set_project_manager(pm: ProjectModeManager) -> void:
	project_manager = pm
	if is_open:
		build_ui()
	else:
		_dirty_rebuild = true

func set_git_manager(gm: GitGithubManager) -> void:
	git_manager = gm
	if is_open:
		build_ui()
	else:
		_dirty_rebuild = true

func set_remote_manager(p_rem: RemoteHostManager) -> void:
	remote_manager = p_rem

func set_mcp_managers(p_mcp: McpManager, p_capi: CustomApiManager) -> void:
	mcp_manager = p_mcp
	custom_api_manager = p_capi
	if is_open:
		build_ui()
	else:
		_dirty_rebuild = true

func set_web_search_manager(p_wsm: WebSearchManager) -> void:
	web_search_manager = p_wsm
	if is_open:
		build_ui()
	else:
		_dirty_rebuild = true

func _is_current_portrait() -> bool:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x > 0.0 and vp.y > 0.0:
		return vp.x < vp.y
	var win: Window = get_window()
	if win == null:
		return false
	var ws: Vector2i = win.size
	return ws.x < ws.y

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
	card.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_canvas"], pal["border"], 1, 10, 12, 10))
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	var lbl: Label = Label.new()
	lbl.text = title_text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-1, 13))
	lbl.add_theme_color_override("font_color", pal["text"])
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
	var tools_total: int = 0
	var global_on: bool = true
	if mcp_manager != null:
		global_on = mcp_manager.global_enabled
		conf += mcp_manager.servers.size()
		conn += mcp_manager.get_active_count()
		for srv_v in mcp_manager.servers:
			if srv_v is Dictionary:
				var sd: Dictionary = srv_v as Dictionary
				if bool(sd.get("enabled", false)) and sd.get("tools", []) is Array:
					tools_total += (sd.get("tools", []) as Array).size()
	if custom_api_manager != null:
		conf += custom_api_manager.apis.size()
		conn += custom_api_manager.get_active_count()
	return {
		"configured": conf,
		"connected": conn,
		"tools": tools_total,
		"global_enabled": global_on,
		"working": global_on and conn > 0
	}

static func is_os_autostart_supported() -> bool:
	return OS.has_feature("windows") or OS.has_feature("linux") or OS.has_feature("macos")

static func _os_autostart_flag_path() -> String:
	return "user://os_autostart.flag"

static func is_os_autostart_enabled() -> bool:
	if not is_os_autostart_supported():
		return false
	if OS.has_feature("linux"):
		var h_l: String = OS.get_environment("HOME").strip_edges()
		if h_l != "":
			return FileAccess.file_exists(h_l.path_join(".config/autostart/mwar-ai-playground.desktop"))
	elif OS.has_feature("macos"):
		var h_m: String = OS.get_environment("HOME").strip_edges()
		if h_m != "":
			return FileAccess.file_exists(h_m.path_join("Library/LaunchAgents/ru.mwar.aiplayground.plist"))
	return FileAccess.file_exists(_os_autostart_flag_path())

static func set_os_autostart_enabled(enable: bool) -> Dictionary:
	if not is_os_autostart_supported():
		return {"ok": false, "error": "Автозапуск ОС поддерживается только на Windows, Linux и macOS"}
	var exe_p: String = OS.get_executable_path().strip_edges()
	if exe_p == "":
		return {"ok": false, "error": "Не удалось определить путь к исполняемому файлу"}
	if OS.has_feature("windows"):
		var reg_key: String = "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Run"
		var out_arr: Array = []
		var rc: int = 0
		if enable:
			var win_exe: String = exe_p.replace("/", "\\")
			rc = OS.execute("reg", ["add", reg_key, "/v", "mwarAIPlayground", "/t", "REG_SZ", "/d", "\"" + win_exe + "\"", "/f"], out_arr, true)
		else:
			rc = OS.execute("reg", ["delete", reg_key, "/v", "mwarAIPlayground", "/f"], out_arr, true)
		if enable and rc != 0:
			return {"ok": false, "error": "Ошибка реестра Windows (код %d)" % rc}
		if enable:
			var ff: FileAccess = FileAccess.open(_os_autostart_flag_path(), FileAccess.WRITE)
			if ff != null:
				ff.store_string("1")
				ff.close()
		elif FileAccess.file_exists(_os_autostart_flag_path()):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_os_autostart_flag_path()))
		return {"ok": true}
	elif OS.has_feature("linux"):
		var home_l: String = OS.get_environment("HOME").strip_edges()
		var dir_l: String = home_l.path_join(".config/autostart")
		var desk_p: String = dir_l.path_join("mwar-ai-playground.desktop")
		if enable:
			DirAccess.make_dir_recursive_absolute(dir_l)
			var fl: FileAccess = FileAccess.open(desk_p, FileAccess.WRITE)
			if fl == null:
				return {"ok": false, "error": "Не удалось записать " + desk_p}
			fl.store_string("[Desktop Entry]\nType=Application\nName=mwar's AI Playground\nExec=\"" + exe_p + "\"\nTerminal=false\nX-GNOME-Autostart-enabled=true\n")
			fl.close()
		elif FileAccess.file_exists(desk_p):
			DirAccess.remove_absolute(desk_p)
		return {"ok": true}
	elif OS.has_feature("macos"):
		var home_m: String = OS.get_environment("HOME").strip_edges()
		var dir_m: String = home_m.path_join("Library/LaunchAgents")
		var plist_p: String = dir_m.path_join("ru.mwar.aiplayground.plist")
		if enable:
			DirAccess.make_dir_recursive_absolute(dir_m)
			var fm: FileAccess = FileAccess.open(plist_p, FileAccess.WRITE)
			if fm == null:
				return {"ok": false, "error": "Не удалось записать " + plist_p}
			fm.store_string("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">\n<plist version=\"1.0\"><dict>\n<key>Label</key><string>ru.mwar.aiplayground</string>\n<key>ProgramArguments</key><array><string>" + exe_p + "</string></array>\n<key>RunAtLoad</key><true/>\n</dict></plist>\n")
			fm.close()
		elif FileAccess.file_exists(plist_p):
			DirAccess.remove_absolute(plist_p)
		return {"ok": true}
	return {"ok": false, "error": "ОС не поддерживается"}

func _compute_update_ui_sig() -> String:
	var upd_n: Node = get_node_or_null("/root/UpdateManager")
	if upd_n == null:
		return ""
	var rel_v: Variant = upd_n.get("last_release_info")
	var tag_s: String = str((rel_v as Dictionary).get("tag", (rel_v as Dictionary).get("version", ""))) if (rel_v is Dictionary) else ""
	var dl_ok: String = "1" if bool(upd_n.get("download_completed_100")) else "0"
	var ready_apk: String = "1" if (upd_n.has_method("has_ready_android_apk") and bool(upd_n.call("has_ready_android_apk"))) else "0"
	return "%s|%s|%s" % [tag_s, dl_ok, ready_apk]

func _make_compact_notes_preview(raw_notes: String) -> String:
	var lines_out: Array[String] = []
	for ln in raw_notes.replace("\r\n", "\n").split("\n"):
		var s: String = ln.strip_edges()
		if s == "" or s.begins_with("#") or s.begins_with("==="):
			continue
		if s.begins_with("- ") or s.begins_with("* "):
			s = "• " + s.substr(2).strip_edges()
		lines_out.append(s)
		if lines_out.size() >= 2:
			break
	var joined: String = "\n".join(lines_out)
	if joined.length() > 170:
		joined = joined.substr(0, 167) + "…"
	return joined

func _get_page_title(page_id: String) -> String:
	match page_id:
		"model_context":
			return "🤖 Модель и контекст"
		"search_tools":
			return "🌐 Поиск, MCP и команды"
		"projects_git":
			return "🔀 Проекты и Git"
		"appearance":
			return "🎨 Оформление и экран"
		"sounds":
			return "🔔 Звуки и уведомления"
		"updates":
			return "🚀 Система и обновления"
		_:
			return "⚙️ Настройки"

func navigate_to_page(page_id: String) -> void:
	if page_id == "remote":
		close()
		open_remote_modal_requested.emit()
		return
	if _current_page == page_id:
		return
	_current_page = page_id
	build_ui()
	call_deferred("_position_drawer", false)
	if _drawer_scroll != null and is_instance_valid(_drawer_scroll):
		_drawer_scroll.scroll_vertical = 0

func handle_back_request() -> bool:
	if not is_open:
		return false
	if _current_page != "hub":
		navigate_to_page("hub")
		return true
	close()
	return true

func _make_hub_row(parent: VBoxContainer, icon_txt: String, title_txt: String, subtitle_txt: String, page_id: String, highlight: bool = false) -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var wrap: MarginContainer = MarginContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("margin_left", 0)
	wrap.add_theme_constant_override("margin_right", 0)
	wrap.add_theme_constant_override("margin_top", 0)
	wrap.add_theme_constant_override("margin_bottom", 0)

	var row_btn: Button = Button.new()
	row_btn.text = ""
	row_btn.focus_mode = Control.FOCUS_NONE
	row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var acc_c: Color = pal["accent"]
	var acc_soft: Color = Color(acc_c.r, acc_c.g, acc_c.b, 0.16 if ThemeManager.is_dark() else 0.12)
	var bg_col: Color = acc_soft if highlight else pal["bg_subtle"]
	var bd_col: Color = acc_c if highlight else pal["border"]
	var sb_n: StyleBoxFlat = CommonStyle.make_flat_stylebox(bg_col, bd_col, 1, 10, 0, 0)
	var sb_h: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_hover"], acc_c if highlight else pal["border"], 1, 10, 0, 0)
	var sb_p: StyleBoxFlat = CommonStyle.make_flat_stylebox(acc_soft, acc_c, 1, 10, 0, 0)
	row_btn.add_theme_stylebox_override("normal", sb_n)
	row_btn.add_theme_stylebox_override("hover", sb_h)
	row_btn.add_theme_stylebox_override("pressed", sb_p)
	row_btn.pressed.connect(func(): navigate_to_page(page_id))
	wrap.add_child(row_btn)

	var pad: MarginContainer = MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 11)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	wrap.add_child(pad)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 10)
	pad.add_child(hb)

	var ic: Label = Label.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.text = icon_txt
	ic.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ic.custom_minimum_size = Vector2(24, 0)
	ic.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(2, 16))
	hb.add_child(ic)

	var txt_vb: VBoxContainer = VBoxContainer.new()
	txt_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_vb.add_theme_constant_override("separation", 1)
	hb.add_child(txt_vb)

	var t_lbl: Label = Label.new()
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_lbl.text = title_txt
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.clip_text = true
	t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t_lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(0, 14))
	t_lbl.add_theme_color_override("font_color", pal["text"])
	txt_vb.add_child(t_lbl)

	var s_lbl: Label = Label.new()
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_lbl.text = subtitle_txt
	s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_lbl.clip_text = true
	s_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	s_lbl.add_theme_color_override("font_color", pal["accent"] if highlight else pal["text_muted"])
	txt_vb.add_child(s_lbl)

	var chev: Label = Label.new()
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chev.text = "›"
	chev.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chev.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(4, 18))
	chev.add_theme_color_override("font_color", pal["accent"] if highlight else pal["text_muted"])
	hb.add_child(chev)

	parent.add_child(wrap)

func build_ui() -> void:
	_dirty_rebuild = false
	_last_built_update_sig = _compute_update_ui_sig()
	for child in get_children():
		if child == _sound_file_dialog or child == _proj_ctx_dir_dialog or child == _git_dir_dialog or child == _git_root_dialog:
			continue
		child.queue_free()
	_info_lbl = null
	_scale_val_lbl = null
	_input_lines_val_lbl = null
	_input_lines_minus_btn = null
	_input_lines_plus_btn = null
	_code_fs_edit = null
	_code_fs_minus_btn = null
	_code_fs_plus_btn = null
	_code_fs_auto_btn = null
	_code_wrap_btn = null
	_proj_ctx_edit = null
	_inset_cur_btn = null
	_compress_btn = null
	_sound_vol_lbl = null
	_agent_steps_edit = null
	_git_dir_edit_ref = null
	_git_root_edit_ref = null
	timeout_spin = null

	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var small_f: int = CommonStyle.caption_font_size()
	var is_port: bool = _is_current_portrait()
	_last_built_is_portrait = 1 if is_port else 0
	var ver_str: String = str(ProjectSettings.get_setting("application/config/version", "0.6.6"))
	add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 14, 12, 10, 14, 0.34 if dark else 0.16))

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vbox.clip_contents = true
	outer_vbox.custom_minimum_size = Vector2.ZERO
	outer_vbox.add_theme_constant_override("separation", 8)
	add_child(outer_vbox)

	# Шапка панели настроек (Хаб или Подраздел с кнопкой «← Назад»)
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_theme_constant_override("separation", 8)
	outer_vbox.add_child(hdr_row)

	if _current_page != "hub":
		var back_btn: Button = Button.new()
		back_btn.text = "← Назад"
		back_btn.tooltip_text = "Вернуться к разделам настроек (Esc)"
		back_btn.focus_mode = Control.FOCUS_NONE
		back_btn.custom_minimum_size = Vector2(0, 32)
		back_btn.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(back_btn, false, 8, 10, 2)
		back_btn.pressed.connect(func(): navigate_to_page("hub"))
		hdr_row.add_child(back_btn)

	var hdr_title: Label = Label.new()
	hdr_title.text = _get_page_title(_current_page)
	hdr_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_title.clip_text = true
	hdr_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr_title.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(1, 15))
	hdr_title.add_theme_color_override("font_color", pal["text"])
	hdr_row.add_child(hdr_title)

	if _current_page == "hub":
		var ver_badge: PanelContainer = PanelContainer.new()
		ver_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ver_badge.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 7, 8, 2))
		var ver_badge_lbl: Label = Label.new()
		ver_badge_lbl.text = "v" + ver_str
		ver_badge_lbl.add_theme_font_size_override("font_size", small_f)
		ver_badge_lbl.add_theme_color_override("font_color", pal["text_muted"])
		ver_badge.add_child(ver_badge_lbl)
		hdr_row.add_child(ver_badge)

	var close_btn: Button = Button.new()
	close_btn.text = "✕"
	close_btn.tooltip_text = "Закрыть настройки"
	close_btn.custom_minimum_size = Vector2(32, 32)
	var cl_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 8, 4, 2)
	close_btn.add_theme_stylebox_override("normal", cl_sb)
	var cl_hv: StyleBoxFlat = cl_sb.duplicate()
	cl_hv.bg_color = pal["bg_hover"]
	close_btn.add_theme_stylebox_override("hover", cl_hv)
	close_btn.add_theme_color_override("font_color", pal["text"])
	close_btn.pressed.connect(close)
	hdr_row.add_child(close_btn)

	_drawer_scroll = ScrollContainer.new()
	_drawer_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_drawer_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_drawer_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_drawer_scroll.clip_contents = true
	CommonStyle.enable_touch_scroll(_drawer_scroll)
	outer_vbox.add_child(_drawer_scroll)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 6 if _current_page == "hub" else 10)
	_drawer_scroll.add_child(root_vbox)
	_drawer_content = root_vbox

	if _current_page == "hub":
		# ===== ГЛАВНОЕ МЕНЮ НАСТРОЕК (ХАБ) =====
		var active_v_h: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
		var active_name_h: String = str(active_v_h.get("name", api.base_url)) if not active_v_h.is_empty() else api.base_url
		var steps_sub: String = "∞" if agent_max_steps <= 0 else str(agent_max_steps)
		var model_sub: String = "%s · %s · шаги: %s" % [active_name_h, api.model_name, steps_sub]
		_make_hub_row(root_vbox, "🤖", "Модель и контекст", model_sub, "model_context")

		var mcp_counts_h: Dictionary = _get_mcp_status_counts()
		var mcp_conn_h: int = int(mcp_counts_h["connected"])
		var mcp_conf_h: int = int(mcp_counts_h["configured"])
		var mcp_glob_h: bool = bool(mcp_counts_h.get("global_enabled", true))
		var mcp_tools_h: int = int(mcp_counts_h.get("tools", 0))
		var mcp_sub_h: String = ""
		if not mcp_glob_h:
			mcp_sub_h = "⚪ выкл"
		elif mcp_conn_h > 0:
			mcp_sub_h = "🟢 работает (%d%s)" % [mcp_conn_h, (" · %d инстр." % mcp_tools_h) if mcp_tools_h > 0 else ""]
		elif mcp_conf_h > 0:
			mcp_sub_h = "🟡 0/%d" % mcp_conf_h
		else:
			mcp_sub_h = "нет"
		var ws_prov_h: String = web_search_manager.search_provider if web_search_manager != null else "auto"
		var ws_lbl_h: String = "Авто" if ws_prov_h == "auto" else ws_prov_h.capitalize()
		var cmd_cnt_h: int = slash_manager.custom_commands.size() if (slash_manager != null and SlashCommandManager.is_desktop_shell_supported()) else 0
		var tools_sub: String = "MCP: %s · Поиск: %s · /команд: %d" % [mcp_sub_h, ws_lbl_h, cmd_cnt_h]
		_make_hub_row(root_vbox, "🌐", "Поиск, MCP и команды", tools_sub, "search_tools")

		var git_prov_h: String = git_manager.get_provider_label() if git_manager != null else "GitHub"
		var git_st_h: String = "выкл"
		if git_manager != null and git_manager.enabled:
			git_st_h = "подключён" if git_manager.get_provider_token().strip_edges() != "" else "локальный"
		var git_sub: String = "%s (%s) · папки проектов" % [git_prov_h, git_st_h]
		_make_hub_row(root_vbox, "🔀", "Проекты и Git", git_sub, "projects_git")

		var theme_lbl_h: String = "Авто"
		if ThemeManager.current_mode == ThemeManager.ThemeMode.LIGHT:
			theme_lbl_h = "Светлая"
		elif ThemeManager.current_mode == ThemeManager.ThemeMode.DARK:
			theme_lbl_h = "Тёмная"
		var sc_pct_h: int = int(round((ThemeManager.ui_scale_portrait if is_port else ThemeManager.ui_scale_landscape) * 100.0))
		var cfs_h: int = ThemeManager.get_code_font_size()
		var look_sub: String = "%s · масштаб %d%% · код %dpx" % [theme_lbl_h, sc_pct_h, cfs_h]
		_make_hub_row(root_vbox, "🎨", "Оформление и экран", look_sub, "appearance")

		var snd_sub: String = "Звуковые сигналы и уведомления"
		if sound_manager != null:
			var sm_lbl: String = "В фоне"
			if sound_manager.mode == SoundManager.MODE_OFF:
				sm_lbl = "Без звука"
			elif sound_manager.mode == SoundManager.MODE_ALWAYS:
				sm_lbl = "Всегда"
			snd_sub = "%s · громкость %d%%" % [sm_lbl, sound_manager.volume_percent]
		_make_hub_row(root_vbox, "🔔", "Звуки и уведомления", snd_sub, "sounds")

		var rem_sub: String = "Подключение между устройствами (LAN / Tailscale)"
		var rem_badge: bool = false
		if remote_manager != null:
			if remote_manager.client_active:
				rem_sub = "📱 Подключено к: %s (%s)" % [remote_manager.client_device_name, remote_manager.client_host]
				rem_badge = true
			elif remote_manager.is_server_running():
				rem_sub = "🟢 Сервер активен · %s (порт %d)" % [remote_manager.device_name, remote_manager.server_port]
				rem_badge = true
			else:
				var sv_n: int = remote_manager.saved_devices.size()
				rem_sub = "⚪ Сервер выкл" + ((" · сохранённых: %d" % sv_n) if sv_n > 0 else " · LAN / Tailscale")
		_make_hub_row(root_vbox, "📡", "Удалённый доступ (LAN / Tailscale)", rem_sub, "remote", rem_badge)

		var upd_node_h: Node = get_node_or_null("/root/UpdateManager")
		var rel_h_var: Variant = upd_node_h.get("last_release_info") if upd_node_h != null else {}
		var rel_h: Dictionary = (rel_h_var as Dictionary) if (rel_h_var is Dictionary) else {}
		var lat_v_h: String = str(rel_h.get("version", rel_h.get("tag", ""))).strip_edges().trim_prefix("v").trim_prefix("V")
		var has_upd_h: bool = (not rel_h.is_empty()) and lat_v_h != "" and lat_v_h != "<null>"
		if has_upd_h and upd_node_h != null and upd_node_h.has_method("compare_semver"):
			has_upd_h = int(upd_node_h.call("compare_semver", lat_v_h, ver_str)) > 0
		var os_as_h: String = (" · автозапуск ОС вкл" if is_os_autostart_enabled() else "") if is_os_autostart_supported() else ""
		var upd_sub: String = ("Доступно обновление v%s!" % lat_v_h) if has_upd_h else ("v%s%s" % [ver_str, os_as_h])
		_make_hub_row(root_vbox, "🚀", "Система и обновления", upd_sub, "updates", has_upd_h)

	elif _current_page == "model_context":
		# ===== 1. МОДЕЛЬ И КОНТЕКСТ =====
		var sec_ai: VBoxContainer = _make_section_card(root_vbox, "🤖 Модель и контекст")
		var active_v: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
		var active_name: String = str(active_v.get("name", api.base_url)) if not active_v.is_empty() else api.base_url
		var info_box: PanelContainer = PanelContainer.new()
		info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_box.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 8, 10, 6))
		var info_lbl: Label = Label.new()
		info_lbl.text = "%s · %s" % [active_name, api.model_name]
		info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_lbl.add_theme_font_size_override("font_size", small_f)
		info_lbl.add_theme_color_override("font_color", pal["text"])
		info_box.add_child(info_lbl)
		sec_ai.add_child(info_box)
		_info_lbl = info_lbl

		var ai_grid: GridContainer = GridContainer.new()
		ai_grid.columns = 2
		ai_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ai_grid.add_theme_constant_override("h_separation", 8)
		ai_grid.add_theme_constant_override("v_separation", 8)
		sec_ai.add_child(ai_grid)

		var vendors_open_btn: Button = Button.new()
		vendors_open_btn.text = "🔌 Провайдеры"
		vendors_open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vendors_open_btn.custom_minimum_size = Vector2(0, 36)
		vendors_open_btn.clip_text = true
		vendors_open_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		CommonStyle.apply_accent_button_style(vendors_open_btn, false, 8, 10, 4)
		vendors_open_btn.pressed.connect(func():
			close()
			open_vendors_requested.emit()
		)
		ai_grid.add_child(vendors_open_btn)

		var compress_btn: Button = Button.new()
		compress_btn.text = "🗜️ Сжать контекст"
		compress_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		compress_btn.custom_minimum_size = Vector2(0, 36)
		compress_btn.clip_text = true
		compress_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		compress_btn.disabled = not compress_context_available
		compress_btn.tooltip_text = compress_context_tooltip
		CommonStyle.apply_accent_button_style(compress_btn, false, 8, 10, 4)
		compress_btn.pressed.connect(func():
			close()
			compress_context_requested.emit()
		)
		_compress_btn = compress_btn
		ai_grid.add_child(compress_btn)

		var timeout_row: HBoxContainer = HBoxContainer.new()
		timeout_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		timeout_row.add_theme_constant_override("separation", 8)
		var timeout_lbl: Label = Label.new()
		timeout_lbl.text = "⏱️ Таймаут ответа модели (сек):"
		timeout_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		timeout_lbl.add_theme_font_size_override("font_size", small_f)
		timeout_lbl.add_theme_color_override("font_color", pal["text_muted"])
		timeout_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		timeout_row.add_child(timeout_lbl)
		timeout_spin = SpinBox.new()
		timeout_spin.min_value = 15
		timeout_spin.max_value = 1800
		timeout_spin.step = 15
		timeout_spin.rounded = true
		timeout_spin.custom_minimum_size = Vector2(92, 34)
		timeout_spin.value = api.get_effective_request_timeout()
		timeout_spin.value_changed.connect(func(val: float):
			var clamped_t: int = clampi(int(val), 15, 1800)
			api.request_timeout_sec = float(clamped_t)
			var mv: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
			if not mv.is_empty():
				vendor_manager.update_vendor(str(mv.get("id", "")), {"timeout_sec": clamped_t})
			save_settings()
		)
		timeout_row.add_child(timeout_spin)
		sec_ai.add_child(timeout_row)

		var steps_row: HBoxContainer = HBoxContainer.new()
		steps_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		steps_row.add_theme_constant_override("separation", 6)
		var steps_lbl: Label = Label.new()
		steps_lbl.text = "🔄 Лимит шагов агента (0 = ∞):"
		steps_lbl.tooltip_text = "Сколько подряд вызовов инструментов агент может сделать без паузы. 0 — без ограничений."
		steps_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		steps_lbl.add_theme_font_size_override("font_size", small_f)
		steps_lbl.add_theme_color_override("font_color", pal["text_muted"])
		steps_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		steps_row.add_child(steps_lbl)

		var steps_minus: Button = Button.new()
		steps_minus.text = "−"
		steps_minus.focus_mode = Control.FOCUS_NONE
		steps_minus.custom_minimum_size = Vector2(30, 32)
		steps_minus.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(steps_minus, false, 7, 4, 2)

		_agent_steps_edit = LineEdit.new()
		_agent_steps_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_agent_steps_edit.custom_minimum_size = Vector2(54, 32)
		_agent_steps_edit.text = "0" if agent_max_steps <= 0 else str(agent_max_steps)
		_agent_steps_edit.placeholder_text = "0"
		_agent_steps_edit.tooltip_text = "Введите число (0 = без лимита, до 500)"
		_agent_steps_edit.add_theme_font_size_override("font_size", small_f)

		var steps_plus: Button = Button.new()
		steps_plus.text = "+"
		steps_plus.focus_mode = Control.FOCUS_NONE
		steps_plus.custom_minimum_size = Vector2(30, 32)
		steps_plus.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(steps_plus, false, 7, 4, 2)

		var steps_inf_btn: Button = Button.new()
		steps_inf_btn.text = "∞"
		steps_inf_btn.tooltip_text = "Без лимита шагов (0)"
		steps_inf_btn.focus_mode = Control.FOCUS_NONE
		steps_inf_btn.custom_minimum_size = Vector2(34, 32)
		steps_inf_btn.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(steps_inf_btn, agent_max_steps == 0, 7, 6, 2)

		var apply_steps_fn: Callable = func(new_lim: int):
			var cl: int = clampi(new_lim, 0, 500)
			agent_max_steps = cl
			if _agent_steps_edit != null and is_instance_valid(_agent_steps_edit):
				_agent_steps_edit.text = str(cl)
			if is_instance_valid(steps_inf_btn):
				CommonStyle.apply_accent_button_style(steps_inf_btn, cl == 0, 7, 6, 2)
			save_settings()
			agent_max_steps_changed.emit(cl)

		steps_minus.pressed.connect(func():
			var cur_s: int = agent_max_steps
			var next_s: int = maxi(0, cur_s - 5) if cur_s > 5 else (0 if cur_s > 0 else 0)
			apply_steps_fn.call(next_s)
		)
		steps_plus.pressed.connect(func():
			var next_s: int = 10 if agent_max_steps <= 0 else mini(500, agent_max_steps + 5)
			apply_steps_fn.call(next_s)
		)
		steps_inf_btn.pressed.connect(func(): apply_steps_fn.call(0))
		var commit_steps_edit: Callable = func():
			if _agent_steps_edit == null or not is_instance_valid(_agent_steps_edit):
				return
			var raw_s: String = _agent_steps_edit.text.strip_edges()
			if raw_s == "" or raw_s == "∞":
				apply_steps_fn.call(0)
			elif raw_s.is_valid_int():
				apply_steps_fn.call(int(raw_s))
			else:
				_agent_steps_edit.text = str(agent_max_steps)
		_agent_steps_edit.text_submitted.connect(func(_t: String): commit_steps_edit.call())
		_agent_steps_edit.focus_exited.connect(commit_steps_edit)

		steps_row.add_child(steps_minus)
		steps_row.add_child(_agent_steps_edit)
		steps_row.add_child(steps_plus)
		steps_row.add_child(steps_inf_btn)
		sec_ai.add_child(steps_row)

		# Автосжатие контекста (опционально, по умолчанию выключено)
		var ac_cb: CheckBox = CheckBox.new()
		ac_cb.text = "🗜️ Автосжатие контекста"
		ac_cb.button_pressed = auto_compress_enabled
		ac_cb.tooltip_text = "Автоматически сжимать контекст чата после завершения ответа, когда заполнение достигает заданного порога"
		ac_cb.add_theme_font_size_override("font_size", small_f)
		ac_cb.toggled.connect(func(v: bool):
			auto_compress_enabled = v
			save_settings()
			auto_compress_settings_changed.emit()
			_rebuild_preserving_scroll()
		)
		sec_ai.add_child(ac_cb)

		if auto_compress_enabled:
			var ac_mode_row: HBoxContainer = HBoxContainer.new()
			ac_mode_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ac_mode_row.add_theme_constant_override("separation", 6)
			for ac_m in [{"id": "percent", "label": "% от окна модели"}, {"id": "tokens", "label": "Фикс. токены"}]:
				var ac_id: String = str(ac_m["id"])
				var ac_b: Button = Button.new()
				ac_b.text = str(ac_m["label"])
				ac_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ac_b.custom_minimum_size = Vector2(0, 32)
				ac_b.add_theme_font_size_override("font_size", small_f)
				CommonStyle.apply_accent_button_style(ac_b, auto_compress_mode == ac_id, 7, 8, 2)
				ac_b.pressed.connect(func():
					auto_compress_mode = ac_id
					save_settings()
					auto_compress_settings_changed.emit()
					_rebuild_preserving_scroll()
				)
				ac_mode_row.add_child(ac_b)
			sec_ai.add_child(ac_mode_row)

			var ac_val_row: HBoxContainer = HBoxContainer.new()
			ac_val_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ac_val_row.add_theme_constant_override("separation", 6)
			var ac_val_lbl: Label = Label.new()
			ac_val_lbl.text = "Порог (%)" if auto_compress_mode == "percent" else "Порог (токенов)"
			ac_val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ac_val_lbl.add_theme_font_size_override("font_size", small_f)
			ac_val_lbl.add_theme_color_override("font_color", pal["text"])
			ac_val_row.add_child(ac_val_lbl)

			var ac_minus: Button = Button.new()
			ac_minus.text = "−"
			ac_minus.focus_mode = Control.FOCUS_NONE
			ac_minus.custom_minimum_size = Vector2(30, 32)
			ac_minus.add_theme_font_size_override("font_size", small_f)
			CommonStyle.apply_accent_button_style(ac_minus, false, 7, 4, 2)

			var ac_edit: LineEdit = LineEdit.new()
			ac_edit.text = str(auto_compress_percent) if auto_compress_mode == "percent" else str(auto_compress_tokens)
			ac_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
			ac_edit.custom_minimum_size = Vector2(74, 32)
			ac_edit.add_theme_font_size_override("font_size", small_f)

			var ac_plus: Button = Button.new()
			ac_plus.text = "+"
			ac_plus.focus_mode = Control.FOCUS_NONE
			ac_plus.custom_minimum_size = Vector2(30, 32)
			ac_plus.add_theme_font_size_override("font_size", small_f)
			CommonStyle.apply_accent_button_style(ac_plus, false, 7, 4, 2)

			var ac_hint: Label = Label.new()
			ac_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ac_hint.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
			ac_hint.add_theme_color_override("font_color", pal["text_muted"])

			var update_ac_hint: Callable = func():
				var cur_lim: int = int(api.call("get_model_context_limit")) if (api != null and api.has_method("get_model_context_limit")) else 128000
				if cur_lim <= 0:
					cur_lim = 128000
				var eff_thr: int = auto_compress_tokens if auto_compress_mode == "tokens" else maxi(2000, int(round(float(cur_lim) * float(auto_compress_percent) / 100.0)))
				if is_instance_valid(ac_hint):
					ac_hint.text = "Сработает после завершения ответа при ≥ %d tok (окно текущей модели: %d tok)." % [eff_thr, cur_lim]
			update_ac_hint.call()

			var apply_ac_val: Callable = func(v: int):
				if auto_compress_mode == "percent":
					auto_compress_percent = clampi(v, 30, 95)
					if is_instance_valid(ac_edit):
						ac_edit.text = str(auto_compress_percent)
				else:
					auto_compress_tokens = clampi(v, 4000, 1000000)
					if is_instance_valid(ac_edit):
						ac_edit.text = str(auto_compress_tokens)
				save_settings()
				auto_compress_settings_changed.emit()
				update_ac_hint.call()

			ac_minus.pressed.connect(func():
				if auto_compress_mode == "percent":
					apply_ac_val.call(auto_compress_percent - 5)
				else:
					apply_ac_val.call(auto_compress_tokens - 8000)
			)
			ac_plus.pressed.connect(func():
				if auto_compress_mode == "percent":
					apply_ac_val.call(auto_compress_percent + 5)
				else:
					apply_ac_val.call(auto_compress_tokens + 8000)
			)
			var commit_ac_edit: Callable = func():
				if not is_instance_valid(ac_edit):
					return
				var rs: String = ac_edit.text.strip_edges().trim_suffix("%")
				if rs.is_valid_int():
					apply_ac_val.call(int(rs))
				else:
					ac_edit.text = str(auto_compress_percent) if auto_compress_mode == "percent" else str(auto_compress_tokens)
			ac_edit.text_submitted.connect(func(_t: String): commit_ac_edit.call())
			ac_edit.focus_exited.connect(commit_ac_edit)

			ac_val_row.add_child(ac_minus)
			ac_val_row.add_child(ac_edit)
			ac_val_row.add_child(ac_plus)
			sec_ai.add_child(ac_val_row)
			sec_ai.add_child(ac_hint)

	elif _current_page == "search_tools":
		# ===== 2. ПОИСК, MCP И КОМАНДЫ =====
		var sec_tools: VBoxContainer = _make_section_card(root_vbox, "🧩 Инструменты и команды")
		var tools_grid: GridContainer = GridContainer.new()
		tools_grid.columns = 2
		tools_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tools_grid.add_theme_constant_override("h_separation", 8)
		tools_grid.add_theme_constant_override("v_separation", 8)
		sec_tools.add_child(tools_grid)

		var mcp_counts: Dictionary = _get_mcp_status_counts()
		var mcp_conf: int = int(mcp_counts["configured"])
		var mcp_conn: int = int(mcp_counts["connected"])
		var mcp_glob_on: bool = bool(mcp_counts.get("global_enabled", true))
		var mcp_tools_cnt: int = int(mcp_counts.get("tools", 0))
		var mcp_st_panel: PanelContainer = PanelContainer.new()
		mcp_st_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mcp_ok_c: Color = Color("#22c55e") if dark else Color("#15803d")
		var mcp_warn_c: Color = Color("#f59e0b") if dark else Color("#b45309")
		var mcp_dot_col: Color = mcp_ok_c if (mcp_glob_on and mcp_conn > 0) else (pal["text_muted"] if not mcp_glob_on else (mcp_warn_c if mcp_conf > 0 else pal["text_muted"]))
		mcp_st_panel.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(Color(mcp_dot_col.r, mcp_dot_col.g, mcp_dot_col.b, 0.10 if dark else 0.08), Color(mcp_dot_col.r, mcp_dot_col.g, mcp_dot_col.b, 0.35), 1, 8, 10, 6))
		var mcp_st_lbl: Label = Label.new()
		mcp_st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mcp_st_lbl.add_theme_font_size_override("font_size", small_f)
		mcp_st_lbl.add_theme_color_override("font_color", mcp_dot_col if (mcp_glob_on and mcp_conn > 0) else pal["text"])
		if not mcp_glob_on:
			mcp_st_lbl.text = "⚪ Статус MCP: отключён глобально (можно включить в меню над чатом)"
		elif mcp_conn > 0:
			mcp_st_lbl.text = "🟢 Статус MCP: работает · активных серверов/API: %d · инструментов: %d" % [mcp_conn, mcp_tools_cnt]
		elif mcp_conf > 0:
			mcp_st_lbl.text = "🟡 Статус MCP: настроен (%d), но сейчас активных подключений 0" % mcp_conf
		else:
			mcp_st_lbl.text = "⚪ Статус MCP: серверы не добавлены (работают встроенные инструменты)"
		mcp_st_panel.add_child(mcp_st_lbl)
		sec_tools.add_child(mcp_st_panel)
		sec_tools.move_child(mcp_st_panel, 1)

		var mcp_open_btn: Button = Button.new()
		if not mcp_glob_on:
			mcp_open_btn.text = "⚪ MCP (выкл)"
		elif mcp_conn > 0:
			mcp_open_btn.text = "🟢 MCP (%d)" % mcp_conn
		elif mcp_conf > 0:
			mcp_open_btn.text = "🟡 MCP (0/%d)" % mcp_conf
		else:
			mcp_open_btn.text = "🧩 MCP"
		mcp_open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mcp_open_btn.custom_minimum_size = Vector2(0, 36)
		mcp_open_btn.clip_text = true
		mcp_open_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mcp_open_btn.tooltip_text = "Подключение MCP-сервисов, Custom REST API и инструкций для ИИ"
		CommonStyle.apply_accent_button_style(mcp_open_btn, mcp_conn > 0, 8, 10, 4)
		mcp_open_btn.pressed.connect(func():
			close()
			open_mcp_requested.emit()
		)
		tools_grid.add_child(mcp_open_btn)

		var slash_open_btn: Button = Button.new()
		var custom_cnt: int = slash_manager.custom_commands.size() if (slash_manager != null and SlashCommandManager.is_desktop_shell_supported()) else 0
		slash_open_btn.text = "⌨️ Команды (%d)" % custom_cnt if custom_cnt > 0 else "⌨️ Команды /"
		slash_open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slash_open_btn.custom_minimum_size = Vector2(0, 36)
		slash_open_btn.clip_text = true
		slash_open_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		slash_open_btn.tooltip_text = "Встроенные команды / и пользовательские shell-команды (ПК)"
		CommonStyle.apply_accent_button_style(slash_open_btn, custom_cnt > 0, 8, 10, 4)
		slash_open_btn.pressed.connect(func():
			close()
			open_slash_commands_requested.emit()
		)
		tools_grid.add_child(slash_open_btn)

		if web_search_manager != null:
			var sec_ws: VBoxContainer = _make_section_card(root_vbox, "🌐 Поисковик для Веб-поиска")
			var ws_hint: Label = Label.new()
			ws_hint.text = "Режим «Авто» работает бесплатно без ключа (Bing RSS → DuckDuckGo → Wikipedia). Для более точных результатов можно выбрать Tavily, Brave или свой SearXNG."
			ws_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ws_hint.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
			ws_hint.add_theme_color_override("font_color", pal["text_muted"])
			sec_ws.add_child(ws_hint)

			var ws_grid: GridContainer = GridContainer.new()
			ws_grid.columns = 2
			ws_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ws_grid.add_theme_constant_override("h_separation", 6)
			ws_grid.add_theme_constant_override("v_separation", 6)
			sec_ws.add_child(ws_grid)

			var ws_provs: Array = [
				{"id": "auto", "label": "⚡ Авто (бесплатно)"},
				{"id": "tavily", "label": "🔍 Tavily API"},
				{"id": "brave", "label": "🦁 Brave Search"},
				{"id": "searxng", "label": "🧭 SearXNG"},
			]
			var cur_ws_p: String = str(web_search_manager.search_provider).strip_edges().to_lower()
			if not (cur_ws_p in ["auto", "tavily", "brave", "searxng"]):
				cur_ws_p = "auto"
			for wp in ws_provs:
				var wp_id: String = str(wp["id"])
				var wp_btn: Button = Button.new()
				wp_btn.text = str(wp["label"])
				wp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				wp_btn.custom_minimum_size = Vector2(0, 32)
				wp_btn.add_theme_font_size_override("font_size", small_f)
				CommonStyle.apply_accent_button_style(wp_btn, cur_ws_p == wp_id, 8, 6, 4)
				wp_btn.pressed.connect(func():
					web_search_manager.search_provider = wp_id
					web_search_manager.save_config()
					_web_search_status = "✓ Выбран провайдер поиска: %s" % str(wp["label"])
					_rebuild_preserving_scroll()
				)
				ws_grid.add_child(wp_btn)

			var ws_key_le: LineEdit = null
			var ws_url_le: LineEdit = null
			if cur_ws_p == "tavily" or cur_ws_p == "brave":
				var wk_row: HBoxContainer = HBoxContainer.new()
				wk_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				wk_row.add_theme_constant_override("separation", 6)
				ws_key_le = LineEdit.new()
				ws_key_le.text = web_search_manager.search_api_key
				ws_key_le.secret = not _web_search_key_visible
				ws_key_le.placeholder_text = "API-ключ Tavily (tvly-...)" if cur_ws_p == "tavily" else "Brave Search API Subscription Token"
				ws_key_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ws_key_le.custom_minimum_size = Vector2(0, 32)
				ws_key_le.add_theme_font_size_override("font_size", small_f)
				wk_row.add_child(ws_key_le)
				var wk_eye: Button = Button.new()
				wk_eye.text = "🙈" if _web_search_key_visible else "👁"
				wk_eye.custom_minimum_size = Vector2(36, 32)
				CommonStyle.apply_accent_button_style(wk_eye, false, 7, 4, 2)
				wk_eye.pressed.connect(func():
					_web_search_key_visible = not _web_search_key_visible
					ws_key_le.secret = not _web_search_key_visible
					wk_eye.text = "🙈" if _web_search_key_visible else "👁"
				)
				wk_row.add_child(wk_eye)
				sec_ws.add_child(wk_row)
			elif cur_ws_p == "searxng":
				ws_url_le = LineEdit.new()
				ws_url_le.text = web_search_manager.searxng_url
				ws_url_le.placeholder_text = "URL инстанса SearXNG (например, https://search.example.com)"
				ws_url_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ws_url_le.custom_minimum_size = Vector2(0, 32)
				ws_url_le.add_theme_font_size_override("font_size", small_f)
				sec_ws.add_child(ws_url_le)

			if cur_ws_p != "auto":
				var ws_save_btn: Button = Button.new()
				ws_save_btn.text = "💾 Сохранить настройки поиска"
				ws_save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ws_save_btn.custom_minimum_size = Vector2(0, 32)
				ws_save_btn.add_theme_font_size_override("font_size", small_f)
				CommonStyle.apply_accent_button_style(ws_save_btn, true, 8, 8, 4)
				ws_save_btn.pressed.connect(func():
					if ws_key_le != null and is_instance_valid(ws_key_le):
						web_search_manager.search_api_key = ws_key_le.text.strip_edges()
					if ws_url_le != null and is_instance_valid(ws_url_le):
						web_search_manager.searxng_url = ws_url_le.text.strip_edges()
					web_search_manager.save_config()
					_web_search_status = "✓ Настройки веб-поиска сохранены."
					_rebuild_preserving_scroll()
				)
				sec_ws.add_child(ws_save_btn)

			if _web_search_status != "":
				var ws_st: Label = Label.new()
				ws_st.text = _web_search_status
				ws_st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				ws_st.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
				ws_st.add_theme_color_override("font_color", pal["text_muted"])
				sec_ws.add_child(ws_st)
	elif _current_page == "appearance":
		# ===== 2. ОФОРМЛЕНИЕ И ОБОИ =====
		var sec_look: VBoxContainer = _make_section_card(root_vbox, "🎨 Тема и фоновый узор")
		var theme_row: HBoxContainer = HBoxContainer.new()
		theme_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		theme_row.add_theme_constant_override("separation", 6)
		sec_look.add_child(theme_row)
		for t_item in [
			{"mode": ThemeManager.ThemeMode.SYSTEM, "label": "🌓 Авто"},
			{"mode": ThemeManager.ThemeMode.LIGHT, "label": "☀️ Светлая"},
			{"mode": ThemeManager.ThemeMode.DARK, "label": "🌙 Тёмная"}
		]:
			var tm_val: int = int(t_item["mode"])
			var t_btn: Button = Button.new()
			t_btn.text = str(t_item["label"])
			t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t_btn.custom_minimum_size = Vector2(0, 36)
			t_btn.add_theme_font_size_override("font_size", small_f)
			CommonStyle.apply_accent_button_style(t_btn, ThemeManager.current_mode == tm_val, 8, 8, 4)
			t_btn.pressed.connect(func():
				theme_mode_changed.emit(tm_val)
			)
			theme_row.add_child(t_btn)

		var pat_flow: HFlowContainer = _make_flow(sec_look, 6, 6)
		for pat_id in ThemeManager.BG_PATTERNS:
			var p_btn: Button = Button.new()
			p_btn.text = ThemeManager.get_bg_pattern_label(pat_id)
			p_btn.custom_minimum_size = Vector2(0, 32)
			p_btn.add_theme_font_size_override("font_size", small_f)
			CommonStyle.apply_accent_button_style(p_btn, ThemeManager.bg_pattern == pat_id, 8, 10, 4)
			var chosen_pat: String = pat_id
			p_btn.pressed.connect(func():
				ThemeManager.set_bg_pattern(chosen_pat)
				bg_pattern_changed.emit()
			)
			pat_flow.add_child(p_btn)

		if ThemeManager.bg_pattern == "tg_random":
			var rnd_btn: Button = Button.new()
			rnd_btn.text = "🎲 Новый узор"
			rnd_btn.custom_minimum_size = Vector2(0, 32)
			rnd_btn.add_theme_font_size_override("font_size", small_f)
			CommonStyle.apply_accent_button_style(rnd_btn, false, 8, 10, 4)
			rnd_btn.add_theme_color_override("font_color", pal["accent"])
			rnd_btn.pressed.connect(func():
				ThemeManager.reshuffle_bg_pattern()
				bg_pattern_changed.emit()
			)
			pat_flow.add_child(rnd_btn)

		# ===== 3. МАСШТАБ, ПОЛЕ ВВОДА И ЭКРАН (ТОЛЬКО ДЛЯ ТЕКУЩЕЙ ОРИЕНТАЦИИ; ЗНАЧЕНИЯ ХРАНЯТСЯ РАЗДЕЛЬНО) =====
		var orient_title: String = "вертикальная" if is_port else "горизонтальная"
		var sec_scale: VBoxContainer = _make_section_card(root_vbox, "📐 Интерфейс и экран (%s)" % orient_title)

		# Строка 1: Масштаб интерфейса текущей вёрстки
		var scale_row: HBoxContainer = HBoxContainer.new()
		scale_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scale_row.add_theme_constant_override("separation", 6)
		var scale_lbl: Label = Label.new()
		scale_lbl.text = "Масштаб интерфейса"
		scale_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scale_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		scale_lbl.add_theme_font_size_override("font_size", small_f)
		scale_lbl.add_theme_color_override("font_color", pal["text"])
		scale_row.add_child(scale_lbl)
		var scale_minus: Button = Button.new()
		scale_minus.text = "−"
		scale_minus.custom_minimum_size = Vector2(34, 34)
		scale_minus.pressed.connect(func():
			var port_now: bool = _is_current_portrait()
			if port_now:
				ThemeManager.set_ui_scale_portrait(ThemeManager.ui_scale_portrait - ThemeManager.UI_SCALE_STEP)
			else:
				ThemeManager.set_ui_scale_landscape(ThemeManager.ui_scale_landscape - ThemeManager.UI_SCALE_STEP)
			refresh_dynamic_labels()
			ui_scale_changed.emit()
		)
		scale_row.add_child(scale_minus)
		var scale_val: Label = Label.new()
		var cur_scale: float = ThemeManager.ui_scale_portrait if is_port else ThemeManager.ui_scale_landscape
		scale_val.text = "%d%%" % int(round(cur_scale * 100.0))
		scale_val.custom_minimum_size = Vector2(48, 34)
		scale_val.add_theme_font_size_override("font_size", small_f)
		scale_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		scale_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_scale_val_lbl = scale_val
		scale_row.add_child(scale_val)
		var scale_plus: Button = Button.new()
		scale_plus.text = "+"
		scale_plus.custom_minimum_size = Vector2(34, 34)
		scale_plus.pressed.connect(func():
			var port_now: bool = _is_current_portrait()
			if port_now:
				ThemeManager.set_ui_scale_portrait(ThemeManager.ui_scale_portrait + ThemeManager.UI_SCALE_STEP)
			else:
				ThemeManager.set_ui_scale_landscape(ThemeManager.ui_scale_landscape + ThemeManager.UI_SCALE_STEP)
			refresh_dynamic_labels()
			ui_scale_changed.emit()
		)
		scale_row.add_child(scale_plus)
		var reset_scale_btn: Button = Button.new()
		reset_scale_btn.text = "↺"
		reset_scale_btn.tooltip_text = "Сбросить масштаб текущей вёрстки к 100%"
		reset_scale_btn.custom_minimum_size = Vector2(34, 34)
		reset_scale_btn.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(reset_scale_btn, false, 8, 4, 4)
		reset_scale_btn.pressed.connect(func():
			ThemeManager.reset_ui_scale_for_orientation(_is_current_portrait())
			refresh_dynamic_labels()
			ui_scale_changed.emit()
		)
		scale_row.add_child(reset_scale_btn)
		sec_scale.add_child(scale_row)

		# Строка 2: Минимальная высота поля ввода (1–9 строк) для текущей вёрстки
		var lines_row: HBoxContainer = HBoxContainer.new()
		lines_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lines_row.add_theme_constant_override("separation", 6)
		var lines_lbl: Label = Label.new()
		lines_lbl.text = "Строк поля ввода (мин.)"
		lines_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lines_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lines_lbl.add_theme_font_size_override("font_size", small_f)
		lines_lbl.add_theme_color_override("font_color", pal["text"])
		lines_row.add_child(lines_lbl)
		var lines_minus: Button = Button.new()
		lines_minus.text = "−"
		lines_minus.custom_minimum_size = Vector2(34, 34)
		_input_lines_minus_btn = lines_minus
		lines_minus.pressed.connect(func():
			var port_now: bool = _is_current_portrait()
			var cur_l: int = ThemeManager.get_input_min_lines(port_now)
			if port_now:
				ThemeManager.set_input_min_lines_portrait(cur_l - 1)
			else:
				ThemeManager.set_input_min_lines_landscape(cur_l - 1)
			refresh_dynamic_labels()
			input_min_lines_changed.emit()
		)
		lines_row.add_child(lines_minus)
		var lines_val: Label = Label.new()
		var cur_lines: int = ThemeManager.get_input_min_lines(is_port)
		lines_val.text = str(cur_lines)
		lines_val.custom_minimum_size = Vector2(48, 34)
		lines_val.add_theme_font_size_override("font_size", small_f)
		lines_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_input_lines_val_lbl = lines_val
		lines_row.add_child(lines_val)
		var lines_plus: Button = Button.new()
		lines_plus.text = "+"
		lines_plus.custom_minimum_size = Vector2(34, 34)
		_input_lines_plus_btn = lines_plus
		lines_plus.pressed.connect(func():
			var port_now: bool = _is_current_portrait()
			var cur_l: int = ThemeManager.get_input_min_lines(port_now)
			if port_now:
				ThemeManager.set_input_min_lines_portrait(cur_l + 1)
			else:
				ThemeManager.set_input_min_lines_landscape(cur_l + 1)
			refresh_dynamic_labels()
			input_min_lines_changed.emit()
		)
		lines_row.add_child(lines_plus)
		lines_minus.disabled = (cur_lines <= ThemeManager.INPUT_MIN_LINES_MIN)
		lines_plus.disabled = (cur_lines >= ThemeManager.INPUT_MIN_LINES_MAX)
		sec_scale.add_child(lines_row)

		# Строка 2б: Размер шрифта блоков кода Markdown (px, с вводом числа и +/-)
		var code_fs_row: HBoxContainer = HBoxContainer.new()
		code_fs_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		code_fs_row.add_theme_constant_override("separation", 6)
		var code_fs_lbl: Label = Label.new()
		code_fs_lbl.text = "Шрифт кода (Markdown)"
		code_fs_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		code_fs_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		code_fs_lbl.add_theme_font_size_override("font_size", small_f)
		code_fs_lbl.add_theme_color_override("font_color", pal["text"])
		code_fs_row.add_child(code_fs_lbl)
		var cur_code_fs: int = ThemeManager.get_code_font_size()
		var code_fs_minus: Button = Button.new()
		code_fs_minus.text = "−"
		code_fs_minus.custom_minimum_size = Vector2(34, 34)
		_code_fs_minus_btn = code_fs_minus
		code_fs_minus.pressed.connect(func():
			var eff: int = ThemeManager.get_code_font_size()
			var nxt: int = clampi(eff - 1, ThemeManager.CODE_FONT_MIN, ThemeManager.CODE_FONT_MAX)
			ThemeManager.set_code_font_size(nxt)
			refresh_dynamic_labels()
			code_font_size_changed.emit(nxt)
		)
		code_fs_row.add_child(code_fs_minus)
		var code_fs_edit: LineEdit = LineEdit.new()
		code_fs_edit.text = str(cur_code_fs)
		code_fs_edit.placeholder_text = "Авто"
		code_fs_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
		code_fs_edit.custom_minimum_size = Vector2(54, 34)
		code_fs_edit.tooltip_text = "Размер шрифта блоков кода (%d–%d px; 0 или пусто = авто)" % [ThemeManager.CODE_FONT_MIN, ThemeManager.CODE_FONT_MAX]
		code_fs_edit.add_theme_font_size_override("font_size", small_f)
		_code_fs_edit = code_fs_edit
		var commit_code_fs: Callable = func(raw_txt: String):
			var t: String = raw_txt.strip_edges().to_lower()
			var nxt_v: int = 0
			if t == "" or t == "0" or t == "auto" or t == "авто":
				nxt_v = 0
			elif t.is_valid_int():
				nxt_v = clampi(int(t), ThemeManager.CODE_FONT_MIN, ThemeManager.CODE_FONT_MAX)
			else:
				refresh_dynamic_labels()
				return
			if nxt_v != ThemeManager.code_font_size:
				ThemeManager.set_code_font_size(nxt_v)
				code_font_size_changed.emit(nxt_v)
			refresh_dynamic_labels()
		code_fs_edit.text_submitted.connect(func(nt: String):
			commit_code_fs.call(nt)
			code_fs_edit.release_focus()
		)
		code_fs_edit.focus_exited.connect(func():
			commit_code_fs.call(code_fs_edit.text)
		)
		code_fs_row.add_child(code_fs_edit)
		var code_fs_plus: Button = Button.new()
		code_fs_plus.text = "+"
		code_fs_plus.custom_minimum_size = Vector2(34, 34)
		_code_fs_plus_btn = code_fs_plus
		code_fs_plus.pressed.connect(func():
			var eff: int = ThemeManager.get_code_font_size()
			var nxt: int = clampi(eff + 1, ThemeManager.CODE_FONT_MIN, ThemeManager.CODE_FONT_MAX)
			ThemeManager.set_code_font_size(nxt)
			refresh_dynamic_labels()
			code_font_size_changed.emit(nxt)
		)
		code_fs_row.add_child(code_fs_plus)
		var code_fs_auto: Button = Button.new()
		code_fs_auto.text = "↺"
		code_fs_auto.tooltip_text = "Автоматический размер шрифта кода (от основного шрифта)"
		code_fs_auto.custom_minimum_size = Vector2(34, 34)
		code_fs_auto.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(code_fs_auto, ThemeManager.code_font_size == 0, 8, 4, 4)
		_code_fs_auto_btn = code_fs_auto
		code_fs_auto.pressed.connect(func():
			ThemeManager.set_code_font_size(0)
			refresh_dynamic_labels()
			code_font_size_changed.emit(0)
		)
		code_fs_row.add_child(code_fs_auto)
		code_fs_minus.disabled = (cur_code_fs <= ThemeManager.CODE_FONT_MIN)
		code_fs_plus.disabled = (cur_code_fs >= ThemeManager.CODE_FONT_MAX)
		sec_scale.add_child(code_fs_row)

		# Строка 2б: Перенос длинных строк в блоках кода (нумерация сохраняется только на реальных строках)
		var cur_code_wrap: bool = ThemeManager.code_word_wrap
		var code_wrap_btn: Button = Button.new()
		code_wrap_btn.text = "↩️ Перенос строк в блоках кода: " + ("Вкл" if cur_code_wrap else "Выкл")
		code_wrap_btn.tooltip_text = "Переносить длинные строки кода по ширине блока без горизонтальной прокрутки (перенесённые строки не нумеруются)"
		code_wrap_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		code_wrap_btn.custom_minimum_size = Vector2(0, 34)
		code_wrap_btn.clip_text = true
		code_wrap_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		code_wrap_btn.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(code_wrap_btn, cur_code_wrap, 8, 8, 4)
		_code_wrap_btn = code_wrap_btn
		code_wrap_btn.pressed.connect(func():
			var nxt_wrap: bool = not ThemeManager.code_word_wrap
			ThemeManager.set_code_word_wrap(nxt_wrap)
			refresh_dynamic_labels()
			code_word_wrap_changed.emit(nxt_wrap)
		)
		sec_scale.add_child(code_wrap_btn)

		# Строка 3: Верхний отступ / статус-бар для текущей вёрстки
		var cur_inset: bool = ThemeManager.top_inset_portrait if is_port else ThemeManager.top_inset_landscape
		var inset_cur_btn: Button = Button.new()
		inset_cur_btn.text = ("📱 Верхний отступ (шторка): " if is_port else "🖥️ Верхний отступ (статус-бар): ") + ("Вкл" if cur_inset else "Выкл")
		inset_cur_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inset_cur_btn.custom_minimum_size = Vector2(0, 34)
		inset_cur_btn.clip_text = true
		inset_cur_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		inset_cur_btn.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(inset_cur_btn, cur_inset, 8, 8, 4)
		_inset_cur_btn = inset_cur_btn
		inset_cur_btn.pressed.connect(func():
			var port_now: bool = _is_current_portrait()
			if port_now:
				ThemeManager.set_top_inset_portrait(not ThemeManager.top_inset_portrait)
			else:
				ThemeManager.set_top_inset_landscape(not ThemeManager.top_inset_landscape)
			refresh_dynamic_labels()
			top_inset_changed.emit()
		)
		sec_scale.add_child(inset_cur_btn)

	elif _current_page == "sounds":
		# ===== 5. ЗВУКИ И УВЕДОМЛЕНИЯ =====
		if sound_manager != null:
			var sec_snd: VBoxContainer = _make_section_card(root_vbox, "🔔 Звуки и уведомления")
			var mode_row: HBoxContainer = HBoxContainer.new()
			mode_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mode_row.add_theme_constant_override("separation", 6)
			sec_snd.add_child(mode_row)

			var mode_defs: Array = [
				{"id": SoundManager.MODE_OFF, "label": "🔇 Без звука", "tip": "Полностью отключить звуки ответов и уведомления"},
				{"id": SoundManager.MODE_BACKGROUND, "label": "🌙 В фоне", "tip": "Звук только когда окно в трее, свернуто или не в фокусе ОС"},
				{"id": SoundManager.MODE_ALWAYS, "label": "🔊 Всегда", "tip": "Воспроизводить звук на каждый ответ ИИ"},
			]
			for md in mode_defs:
				var m_id: String = str(md["id"])
				var m_btn: Button = Button.new()
				m_btn.text = str(md["label"])
				m_btn.tooltip_text = str(md["tip"])
				m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				m_btn.custom_minimum_size = Vector2(0, 34)
				m_btn.clip_text = true
				m_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				m_btn.add_theme_font_size_override("font_size", small_f)
				CommonStyle.apply_accent_button_style(m_btn, sound_manager.mode == m_id, 8, 6, 4)
				m_btn.pressed.connect(func():
					sound_manager.set_mode(m_id)
					if m_id != SoundManager.MODE_OFF and OS.has_feature("android") and sound_manager.android_notifications_enabled:
						sound_manager.request_android_notification_permission()
					_rebuild_preserving_scroll()
				)
				mode_row.add_child(m_btn)

			var mode_hint: Label = Label.new()
			if sound_manager.mode == SoundManager.MODE_OFF:
				mode_hint.text = "Звуки ответов ИИ и фоновые уведомления отключены."
			elif sound_manager.mode == SoundManager.MODE_ALWAYS:
				mode_hint.text = "Звук играет всегда при ответе ИИ" + (" (в фоне также придёт уведомление Android)." if OS.has_feature("android") else ".")
			else:
				mode_hint.text = "Уведомление со звуком и началом ответа, когда приложение свёрнуто." if OS.has_feature("android") else "Звук только если программа в трее, свёрнута или не в фокусе ОС."
			mode_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			mode_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mode_hint.add_theme_font_size_override("font_size", maxi(10, small_f - 1))
			mode_hint.add_theme_color_override("font_color", pal["text_muted"])
			sec_snd.add_child(mode_hint)

			if OS.has_feature("android"):
				var and_cb: CheckBox = CheckBox.new()
				and_cb.text = "📱 Системные уведомления Android (в фоне)"
				and_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				and_cb.add_theme_font_size_override("font_size", small_f)
				and_cb.add_theme_color_override("font_color", pal["text"])
				and_cb.button_pressed = sound_manager.android_notifications_enabled
				and_cb.toggled.connect(func(pressed: bool):
					sound_manager.set_android_notifications_enabled(pressed)
					if pressed:
						sound_manager.request_android_notification_permission()
				)
				sec_snd.add_child(and_cb)

			var snd_ctrl_row: HBoxContainer = HBoxContainer.new()
			snd_ctrl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			snd_ctrl_row.add_theme_constant_override("separation", 6)
			sec_snd.add_child(snd_ctrl_row)

			var vol_lbl: Label = Label.new()
			vol_lbl.text = "Громкость:"
			vol_lbl.add_theme_font_size_override("font_size", small_f)
			vol_lbl.add_theme_color_override("font_color", pal["text_muted"])
			snd_ctrl_row.add_child(vol_lbl)

			var vol_minus: Button = Button.new()
			vol_minus.text = "−"
			vol_minus.custom_minimum_size = Vector2(30, 30)
			vol_minus.add_theme_font_size_override("font_size", small_f)
			CommonStyle.apply_accent_button_style(vol_minus, false, 7, 4, 2)
			vol_minus.pressed.connect(func():
				sound_manager.set_volume_percent(sound_manager.volume_percent - 10)
				if _sound_vol_lbl != null and is_instance_valid(_sound_vol_lbl):
					_sound_vol_lbl.text = "%d%%" % sound_manager.volume_percent
				sound_manager.preview_sound(SoundManager.SOUND_CHAT_REPLY)
			)
			snd_ctrl_row.add_child(vol_minus)

			_sound_vol_lbl = Label.new()
			_sound_vol_lbl.text = "%d%%" % sound_manager.volume_percent
			_sound_vol_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_sound_vol_lbl.custom_minimum_size = Vector2(40, 0)
			_sound_vol_lbl.add_theme_font_size_override("font_size", small_f)
			_sound_vol_lbl.add_theme_color_override("font_color", pal["text"])
			snd_ctrl_row.add_child(_sound_vol_lbl)

			var vol_plus: Button = Button.new()
			vol_plus.text = "+"
			vol_plus.custom_minimum_size = Vector2(30, 30)
			vol_plus.add_theme_font_size_override("font_size", small_f)
			CommonStyle.apply_accent_button_style(vol_plus, false, 7, 4, 2)
			vol_plus.pressed.connect(func():
				sound_manager.set_volume_percent(sound_manager.volume_percent + 10)
				if _sound_vol_lbl != null and is_instance_valid(_sound_vol_lbl):
					_sound_vol_lbl.text = "%d%%" % sound_manager.volume_percent
				sound_manager.preview_sound(SoundManager.SOUND_CHAT_REPLY)
			)
			snd_ctrl_row.add_child(vol_plus)

			var exp_snd_btn: Button = Button.new()
			exp_snd_btn.text = "🎵 Скрыть звуки ▲" if _sounds_expanded else "🎵 Настроить 5 звуков ▾"
			exp_snd_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			exp_snd_btn.custom_minimum_size = Vector2(0, 32)
			exp_snd_btn.clip_text = true
			exp_snd_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			exp_snd_btn.add_theme_font_size_override("font_size", small_f)
			CommonStyle.apply_accent_button_style(exp_snd_btn, _sounds_expanded, 8, 8, 4)
			exp_snd_btn.pressed.connect(func():
				_sounds_expanded = not _sounds_expanded
				_sound_error_text = ""
				_rebuild_preserving_scroll()
			)
			snd_ctrl_row.add_child(exp_snd_btn)

			if _sounds_expanded:
				if _sound_error_text != "":
					var err_s_lbl: Label = Label.new()
					err_s_lbl.text = "⚠️ " + _sound_error_text
					err_s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					err_s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					err_s_lbl.add_theme_font_size_override("font_size", maxi(10, small_f - 1))
					err_s_lbl.add_theme_color_override("font_color", Color("#e05a5a"))
					sec_snd.add_child(err_s_lbl)

				for sid_v in SoundManager.SOUND_ORDER:
					var sid: String = str(sid_v)
					var scard: PanelContainer = PanelContainer.new()
					scard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					scard.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 8, 8, 6))
					sec_snd.add_child(scard)

					var svb: VBoxContainer = VBoxContainer.new()
					svb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					svb.add_theme_constant_override("separation", 5)
					scard.add_child(svb)

					var s_top: HBoxContainer = HBoxContainer.new()
					s_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					s_top.add_theme_constant_override("separation", 6)
					svb.add_child(s_top)

					var s_cb: CheckBox = CheckBox.new()
					s_cb.text = SoundManager.get_sound_label(sid)
					s_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					s_cb.clip_text = true
					s_cb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
					s_cb.add_theme_font_size_override("font_size", small_f)
					s_cb.add_theme_color_override("font_color", pal["text"])
					s_cb.button_pressed = sound_manager.is_sound_enabled(sid)
					s_cb.toggled.connect(func(pressed: bool):
						sound_manager.set_sound_enabled(sid, pressed)
					)
					s_top.add_child(s_cb)

					var play_btn: Button = Button.new()
					play_btn.text = "▶"
					play_btn.tooltip_text = "Прослушать этот звук"
					play_btn.custom_minimum_size = Vector2(32, 28)
					play_btn.add_theme_font_size_override("font_size", small_f)
					CommonStyle.apply_accent_button_style(play_btn, false, 7, 4, 2)
					play_btn.pressed.connect(func():
						sound_manager.preview_sound(sid)
					)
					s_top.add_child(play_btn)

					var s_bot: HBoxContainer = HBoxContainer.new()
					s_bot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					s_bot.add_theme_constant_override("separation", 5)
					svb.add_child(s_bot)

					var cur_custom: String = sound_manager.get_custom_path(sid)
					var path_le: LineEdit = LineEdit.new()
					path_le.text = str(_sound_path_drafts[sid]) if _sound_path_drafts.has(sid) else cur_custom
					path_le.placeholder_text = "Встроенный звук (.wav / .ogg / .mp3)"
					path_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					path_le.custom_minimum_size = Vector2(0, 28)
					path_le.add_theme_font_size_override("font_size", maxi(10, small_f - 1))
					path_le.add_theme_color_override("font_color", pal["text"])
					path_le.add_theme_color_override("font_placeholder_color", pal["text_muted"])
					path_le.add_theme_stylebox_override("normal", CommonStyle.make_flat_stylebox(pal["bg_canvas"], pal["border"], 1, 6, 6, 3))
					path_le.add_theme_stylebox_override("focus", CommonStyle.make_flat_stylebox(pal["bg_canvas"], pal["accent"], 1, 6, 6, 3))
					var apply_custom_path: Callable = func(raw_p: String):
						var clean_p: String = raw_p.strip_edges()
						if clean_p == sound_manager.get_custom_path(sid):
							return
						if clean_p != "":
							var v_res: Dictionary = sound_manager.validate_custom_sound_file(clean_p)
							if not bool(v_res.get("ok", false)):
								_sound_error_text = str(v_res.get("message", "Не удалось загрузить файл звука"))
								_rebuild_preserving_scroll()
								return
						_sound_error_text = ""
						_sound_path_drafts.erase(sid)
						sound_manager.set_custom_path(sid, clean_p)
						_rebuild_preserving_scroll()
					path_le.text_changed.connect(func(new_t: String): _sound_path_drafts[sid] = new_t)
					path_le.text_submitted.connect(func(new_t: String): apply_custom_path.call(new_t))
					path_le.focus_exited.connect(func(): apply_custom_path.call(path_le.text))
					s_bot.add_child(path_le)

					var pick_btn: Button = Button.new()
					pick_btn.text = "📁"
					pick_btn.tooltip_text = "Выбрать свой аудиофайл (.wav, .ogg, .mp3)"
					pick_btn.custom_minimum_size = Vector2(32, 28)
					pick_btn.add_theme_font_size_override("font_size", small_f)
					CommonStyle.apply_accent_button_style(pick_btn, false, 7, 4, 2)
					pick_btn.pressed.connect(func():
						_open_sound_file_picker(sid)
					)
					s_bot.add_child(pick_btn)

					if cur_custom != "":
						var rst_btn: Button = Button.new()
						rst_btn.text = "↩️"
						rst_btn.tooltip_text = "Вернуть встроенный звук"
						rst_btn.custom_minimum_size = Vector2(32, 28)
						rst_btn.add_theme_font_size_override("font_size", small_f)
						CommonStyle.apply_accent_button_style(rst_btn, false, 7, 4, 2)
						rst_btn.pressed.connect(func():
							_sound_error_text = ""
							_sound_path_drafts.erase(sid)
							sound_manager.set_custom_path(sid, "")
							sound_manager.preview_sound(sid)
							_rebuild_preserving_scroll()
						)
						s_bot.add_child(rst_btn)

	elif _current_page == "projects_git":
		var has_active_proj: bool = project_manager != null and project_manager.is_active and project_manager.active_project_dir != ""
		if git_manager != null:
			var cur_prov: String = str(git_manager.provider).strip_edges().to_lower()
			if not (cur_prov in [GitGithubManager.PROVIDER_GITHUB, GitGithubManager.PROVIDER_GITEA, GitGithubManager.PROVIDER_GITLAB, GitGithubManager.PROVIDER_GENERIC]):
				cur_prov = GitGithubManager.PROVIDER_GITHUB
			var cur_prov_label: String = git_manager.get_provider_label(cur_prov)
			var has_tok: bool = git_manager.get_provider_token(cur_prov).strip_edges() != ""
			var is_configured: bool = git_manager.enabled and (cur_prov == GitGithubManager.PROVIDER_GENERIC or has_tok)

			# ===== 1. ПОДКЛЮЧЕНИЕ GIT И ХОСТИНГА (ПОШАГОВОЕ ИЛИ КОМПАКТНОЕ) =====
			var sec_git: VBoxContainer = _make_section_card(root_vbox, "🔀 Git и хостинг")
			var git_en_cb: CheckBox = CheckBox.new()
			git_en_cb.text = "Включить интеграцию Git и облачного CI"
			git_en_cb.button_pressed = git_manager.enabled
			git_en_cb.add_theme_font_size_override("font_size", small_f)
			git_en_cb.toggled.connect(func(v: bool):
				git_manager.enabled = v
				git_manager.save_config()
				_rebuild_preserving_scroll()
			)
			sec_git.add_child(git_en_cb)

			if not git_manager.enabled:
				var dis_hint: Label = Label.new()
				dis_hint.text = "Включите, чтобы агент мог коммитить, отправлять код (push) и проверять сборки CI."
				dis_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				dis_hint.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
				dis_hint.add_theme_color_override("font_color", pal["text_muted"])
				sec_git.add_child(dis_hint)
			else:
				var show_wizard: bool = (not is_configured) or _git_creds_expanded
				if not show_wizard:
					# Компактная строка статуса, когда всё уже настроено
					var conn_lbl: Label = Label.new()
					conn_lbl.text = "✅ Подключено: %s" % cur_prov_label
					conn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					conn_lbl.add_theme_font_size_override("font_size", small_f)
					conn_lbl.add_theme_color_override("font_color", Color("#34d399") if ThemeManager.is_dark() else Color("#15803d"))
					sec_git.add_child(conn_lbl)

					var quick_row: HBoxContainer = HBoxContainer.new()
					quick_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					quick_row.add_theme_constant_override("separation", 6)

					var q_test_btn: Button = Button.new()
					q_test_btn.text = "🔍 Проверить"
					q_test_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					q_test_btn.custom_minimum_size = Vector2(0, 32)
					q_test_btn.add_theme_font_size_override("font_size", small_f)
					CommonStyle.apply_accent_button_style(q_test_btn, false, 8, 8, 3)
					q_test_btn.pressed.connect(func():
						_git_test_status = "⏳ Проверяю Git и %s..." % cur_prov_label
						_rebuild_preserving_scroll()
						var active_p: String = project_manager.active_project_dir if has_active_proj else ""
						var t_res: Dictionary = await git_manager.test_connection_async(get_tree(), active_p)
						_git_test_status = str(t_res.get("summary", ""))
						_rebuild_preserving_scroll()
					)
					quick_row.add_child(q_test_btn)

					var q_cfg_btn: Button = Button.new()
					q_cfg_btn.text = "⚙️ Провайдер / токен ▾"
					q_cfg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					q_cfg_btn.custom_minimum_size = Vector2(0, 32)
					q_cfg_btn.add_theme_font_size_override("font_size", small_f)
					CommonStyle.apply_accent_button_style(q_cfg_btn, false, 8, 8, 3)
					q_cfg_btn.pressed.connect(func():
						_git_creds_expanded = true
						_rebuild_preserving_scroll()
					)
					quick_row.add_child(q_cfg_btn)
					sec_git.add_child(quick_row)
				else:
					# Шаг 1: Выбор провайдера (компактный выпадающий список)
					var step1_lbl: Label = Label.new()
					step1_lbl.text = "Шаг 1. Выберите провайдера хостинга:"
					step1_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
					step1_lbl.add_theme_color_override("font_color", pal["text_muted"])
					sec_git.add_child(step1_lbl)

					var prov_defs: Array = [
						{"id": GitGithubManager.PROVIDER_GITHUB, "label": "🐙 GitHub"},
						{"id": GitGithubManager.PROVIDER_GITEA, "label": "🍵 Gitea / Forgejo"},
						{"id": GitGithubManager.PROVIDER_GITLAB, "label": "🦊 GitLab"},
						{"id": GitGithubManager.PROVIDER_GENERIC, "label": "🔧 Только локальный Git"},
					]
					var prov_opt: OptionButton = OptionButton.new()
					prov_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					prov_opt.custom_minimum_size = Vector2(0, 34)
					prov_opt.add_theme_font_size_override("font_size", small_f)
					var sel_prov_idx: int = 0
					for pi in range(prov_defs.size()):
						var pd: Dictionary = prov_defs[pi] as Dictionary
						prov_opt.add_item(str(pd["label"]), pi)
						if str(pd["id"]) == cur_prov:
							sel_prov_idx = pi
					prov_opt.selected = sel_prov_idx
					prov_opt.item_selected.connect(func(idx: int):
						if idx >= 0 and idx < prov_defs.size():
							var np: String = str((prov_defs[idx] as Dictionary)["id"])
							if git_manager.provider != np:
								git_manager.provider = np
								git_manager.save_config()
								_git_test_status = ""
								_rebuild_preserving_scroll()
					)
					sec_git.add_child(prov_opt)

					# Шаг 2: Поля только для выбранного провайдера
					var g_url_le: LineEdit = null
					var g_tok_le: LineEdit = null
					if cur_prov != GitGithubManager.PROVIDER_GENERIC:
						var step2_lbl: Label = Label.new()
						step2_lbl.text = "Шаг 2. Доступ к %s (токен хранится отдельно для каждого провайдера):" % cur_prov_label
						step2_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
						step2_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
						step2_lbl.add_theme_color_override("font_color", pal["text_muted"])
						sec_git.add_child(step2_lbl)

					if cur_prov == GitGithubManager.PROVIDER_GITEA or cur_prov == GitGithubManager.PROVIDER_GITLAB:
						g_url_le = LineEdit.new()
						g_url_le.text = git_manager.get_provider_base_url(cur_prov)
						g_url_le.placeholder_text = "URL сервера Gitea (например, https://git.example.com)" if cur_prov == GitGithubManager.PROVIDER_GITEA else "URL сервера GitLab (по умолч. https://gitlab.com)"
						g_url_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						g_url_le.custom_minimum_size = Vector2(0, 32)
						g_url_le.add_theme_font_size_override("font_size", small_f)
						sec_git.add_child(g_url_le)

					if cur_prov != GitGithubManager.PROVIDER_GENERIC:
						var tok_row: HBoxContainer = HBoxContainer.new()
						tok_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						tok_row.add_theme_constant_override("separation", 6)
						g_tok_le = LineEdit.new()
						g_tok_le.text = git_manager.get_provider_token(cur_prov)
						g_tok_le.secret = not _git_token_visible
						if cur_prov == GitGithubManager.PROVIDER_GITHUB:
							g_tok_le.placeholder_text = "GitHub Token PAT (ghp_... / github_pat_...)"
						elif cur_prov == GitGithubManager.PROVIDER_GITEA:
							g_tok_le.placeholder_text = "Gitea / Forgejo Access Token"
						else:
							g_tok_le.placeholder_text = "GitLab Personal Access Token (glpat-...)"
						g_tok_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						g_tok_le.custom_minimum_size = Vector2(0, 32)
						g_tok_le.add_theme_font_size_override("font_size", small_f)
						tok_row.add_child(g_tok_le)
						var tok_eye: Button = Button.new()
						tok_eye.text = "🙈" if _git_token_visible else "👁"
						tok_eye.custom_minimum_size = Vector2(36, 32)
						CommonStyle.apply_accent_button_style(tok_eye, false, 7, 4, 2)
						tok_eye.pressed.connect(func():
							_git_token_visible = not _git_token_visible
							g_tok_le.secret = not _git_token_visible
							tok_eye.text = "🙈" if _git_token_visible else "👁"
						)
						tok_row.add_child(tok_eye)
						sec_git.add_child(tok_row)

					var guide_btn: Button = Button.new()
					guide_btn.text = "▲ Скрыть права токена" if _git_guide_expanded else "📖 Какие права нужны токену (%s)?" % cur_prov_label
					guide_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					guide_btn.custom_minimum_size = Vector2(0, 28)
					guide_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
					CommonStyle.apply_accent_button_style(guide_btn, false, 7, 8, 2)
					guide_btn.pressed.connect(func():
						_git_guide_expanded = not _git_guide_expanded
						_rebuild_preserving_scroll()
					)
					sec_git.add_child(guide_btn)

					if _git_guide_expanded:
						var guide_panel: PanelContainer = PanelContainer.new()
						guide_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						var gp_sb: StyleBoxFlat = StyleBoxFlat.new()
						var gp_base: Color = pal["bg_subtle"]
						gp_sb.bg_color = Color(gp_base.r, gp_base.g, gp_base.b, 0.92)
						gp_sb.border_color = pal["border"]
						gp_sb.set_border_width_all(1)
						gp_sb.set_corner_radius_all(8)
						gp_sb.content_margin_left = 10
						gp_sb.content_margin_right = 10
						gp_sb.content_margin_top = 8
						gp_sb.content_margin_bottom = 8
						guide_panel.add_theme_stylebox_override("panel", gp_sb)
						var gp_vb: VBoxContainer = VBoxContainer.new()
						gp_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						gp_vb.add_theme_constant_override("separation", 6)
						guide_panel.add_child(gp_vb)
						var guide_lbl: Label = Label.new()
						guide_lbl.text = git_manager.get_token_permissions_guide(cur_prov)
						guide_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
						guide_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
						guide_lbl.add_theme_color_override("font_color", pal["text"])
						gp_vb.add_child(guide_lbl)
						var tok_url: String = git_manager.get_token_settings_url(cur_prov)
						if cur_prov == GitGithubManager.PROVIDER_GITHUB:
							tok_url = "https://github.com/settings/tokens/new?scopes=repo,workflow"
						if tok_url != "":
							var open_tok_btn: Button = Button.new()
							open_tok_btn.text = "🌐 Создать токен (%s)" % cur_prov_label
							open_tok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
							open_tok_btn.custom_minimum_size = Vector2(0, 28)
							open_tok_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
							CommonStyle.apply_accent_button_style(open_tok_btn, false, 7, 8, 2)
							open_tok_btn.pressed.connect(func(): OS.shell_open(tok_url))
							gp_vb.add_child(open_tok_btn)
						sec_git.add_child(guide_panel)

					var save_creds_fn: Callable = func():
						if g_url_le != null and is_instance_valid(g_url_le):
							git_manager.set_provider_base_url(cur_prov, g_url_le.text.strip_edges())
						if g_tok_le != null and is_instance_valid(g_tok_le):
							git_manager.set_provider_token(cur_prov, g_tok_le.text.strip_edges())
						git_manager.save_config()

					var g_btn_row: HBoxContainer = HBoxContainer.new()
					g_btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					g_btn_row.add_theme_constant_override("separation", 6)

					var g_save_btn: Button = Button.new()
					g_save_btn.text = "💾 Сохранить"
					g_save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					g_save_btn.custom_minimum_size = Vector2(0, 32)
					g_save_btn.add_theme_font_size_override("font_size", small_f)
					CommonStyle.apply_accent_button_style(g_save_btn, true, 8, 8, 3)
					g_save_btn.pressed.connect(func():
						save_creds_fn.call()
						_git_creds_expanded = false
						_git_test_status = "✓ Подключение %s сохранено." % cur_prov_label
						_rebuild_preserving_scroll()
					)
					g_btn_row.add_child(g_save_btn)

					var g_test_btn: Button = Button.new()
					g_test_btn.text = "🔍 Проверить"
					g_test_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					g_test_btn.custom_minimum_size = Vector2(0, 32)
					g_test_btn.add_theme_font_size_override("font_size", small_f)
					CommonStyle.apply_accent_button_style(g_test_btn, false, 8, 8, 3)
					g_test_btn.pressed.connect(func():
						save_creds_fn.call()
						_git_test_status = "⏳ Проверяю Git и %s..." % cur_prov_label
						_rebuild_preserving_scroll()
						var active_p: String = project_manager.active_project_dir if has_active_proj else ""
						var t_res: Dictionary = await git_manager.test_connection_async(get_tree(), active_p)
						_git_test_status = str(t_res.get("summary", ""))
						_rebuild_preserving_scroll()
					)
					g_btn_row.add_child(g_test_btn)

					if is_configured:
						var hide_c_btn: Button = Button.new()
						hide_c_btn.text = "▲"
						hide_c_btn.tooltip_text = "Свернуть настройки подключения"
						hide_c_btn.custom_minimum_size = Vector2(36, 32)
						CommonStyle.apply_accent_button_style(hide_c_btn, false, 8, 4, 2)
						hide_c_btn.pressed.connect(func():
							_git_creds_expanded = false
							_rebuild_preserving_scroll()
						)
						g_btn_row.add_child(hide_c_btn)
					sec_git.add_child(g_btn_row)

				if _git_test_status != "":
					var g_st_lbl: Label = Label.new()
					g_st_lbl.text = _git_test_status
					g_st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					g_st_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
					g_st_lbl.add_theme_color_override("font_color", pal["text"])
					sec_git.add_child(g_st_lbl)

			# ===== 2. РЕПОЗИТОРИЙ АКТИВНОГО ПРОЕКТА (ЗАДАЁТ ПОЛЬЗОВАТЕЛЬ) =====
			if git_manager.enabled and has_active_proj:
				var pcfg_top: Dictionary = git_manager.get_project_config(project_manager.active_project_dir)
				var sec_repo: VBoxContainer = _make_section_card(root_vbox, "📌 Репозиторий проекта: %s" % project_manager.get_active_project_name())
				var repo_hint: Label = Label.new()
				repo_hint.text = "Имя репозитория задаёте вы — агент не сможет переименовать или подменить его без вашего подтверждения."
				repo_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				repo_hint.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
				repo_hint.add_theme_color_override("font_color", pal["text_muted"])
				sec_repo.add_child(repo_hint)

				var pr_row: HBoxContainer = HBoxContainer.new()
				pr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				pr_row.add_theme_constant_override("separation", 6)
				var p_repo_le: LineEdit = LineEdit.new()
				p_repo_le.text = str(pcfg_top.get("github_repo", ""))
				p_repo_le.placeholder_text = "owner/repo (например, user/my-app)"
				p_repo_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				p_repo_le.custom_minimum_size = Vector2(0, 32)
				p_repo_le.add_theme_font_size_override("font_size", small_f)
				pr_row.add_child(p_repo_le)

				var p_branch_le: LineEdit = LineEdit.new()
				p_branch_le.text = str(pcfg_top.get("default_branch", "main"))
				p_branch_le.placeholder_text = "main"
				p_branch_le.custom_minimum_size = Vector2(82, 32)
				p_branch_le.add_theme_font_size_override("font_size", small_f)
				pr_row.add_child(p_branch_le)

				var p_repo_save: Button = Button.new()
				p_repo_save.text = "💾"
				p_repo_save.tooltip_text = "Сохранить репозиторий и ветку проекта"
				p_repo_save.custom_minimum_size = Vector2(38, 32)
				CommonStyle.apply_accent_button_style(p_repo_save, true, 8, 4, 2)
				p_repo_save.pressed.connect(func():
					var cur_c: Dictionary = git_manager.get_project_config(project_manager.active_project_dir)
					cur_c["github_repo"] = p_repo_le.text.strip_edges()
					cur_c["default_branch"] = p_branch_le.text.strip_edges()
					git_manager.set_project_config(project_manager.active_project_dir, cur_c)
					_git_test_status = "✓ Репозиторий проекта сохранён."
					_rebuild_preserving_scroll()
				)
				pr_row.add_child(p_repo_save)
				sec_repo.add_child(pr_row)

			# ===== 3. ПРАВА И АВТОНОМНОСТЬ АГЕНТА =====
			if git_manager.enabled:
				var sec_perm: VBoxContainer = _make_section_card(root_vbox, "🛡️ Права и автономность агента")
				var git_push_cb: CheckBox = CheckBox.new()
				git_push_cb.text = "Автономный git push, теги, создание репо и public/private"
				git_push_cb.button_pressed = git_manager.allow_push
				git_push_cb.add_theme_font_size_override("font_size", small_f)
				git_push_cb.toggled.connect(func(v: bool):
					git_manager.allow_push = v
					git_manager.save_config()
				)
				sec_perm.add_child(git_push_cb)

				var git_loc_cb: CheckBox = CheckBox.new()
				git_loc_cb.text = "Автономный запуск локальных команд (PowerShell / Bash)"
				git_loc_cb.button_pressed = git_manager.allow_local_commands
				git_loc_cb.add_theme_font_size_override("font_size", small_f)
				git_loc_cb.toggled.connect(func(v: bool):
					git_manager.allow_local_commands = v
					git_manager.save_config()
				)
				sec_perm.add_child(git_loc_cb)

				var perm_hint: Label = Label.new()
				perm_hint.text = "При сборке через GitHub Actions CI локальные команды НЕ нужны — держите их выключенными (команды оболочки ОС выполняются с правами пользователя без песочницы). При выключенных галочках агент покажет точную команду и кнопки «Разрешить / Отклонить». Смена адреса репозитория и доступ к чужим репо заблокированы всегда."
				perm_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				perm_hint.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
				perm_hint.add_theme_color_override("font_color", pal["text_muted"])
				sec_perm.add_child(perm_hint)

		# ===== 3.5. РЕЖИМ ИНТЕРАКТИВНОГО HTML-МАКЕТА (ДЕМО) =====
		if project_manager != null:
			var sec_demo: VBoxContainer = _make_section_card(root_vbox, "🌐 Интерактивный HTML-макет (Демо)")
			var demo_cb: CheckBox = CheckBox.new()
			demo_cb.text = "Режим HTML-макета (.mwai_preview с live-reload)"
			demo_cb.button_pressed = project_manager.html_preview_mode
			demo_cb.add_theme_font_size_override("font_size", small_f)
			demo_cb.toggled.connect(func(v: bool):
				project_manager.set_html_preview_mode(v)
				html_preview_mode_changed.emit(v)
			)
			sec_demo.add_child(demo_cb)

			var demo_hint: Label = Label.new()
			demo_hint.text = "Агент поддерживает интерактивный HTML/CSS/JS прототип в папке .mwai_preview/ (автоматически добавляется в .gitignore и не попадает в Git). Открывается кнопкой «🌐 Демо» в шапке проекта через встроенный локальный сервер 127.0.0.1 с автообновлением страницы в браузере."
			demo_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			demo_hint.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
			demo_hint.add_theme_color_override("font_color", pal["text_muted"])
			sec_demo.add_child(demo_hint)

		# ===== 4. СВОРАЧИВАЕМЫЕ ПУТИ: ПАПКИ ПРОЕКТОВ И ВНЕШНИЙ .GIT =====
		var sec_paths: VBoxContainer = _make_section_card(root_vbox, "📁 Папки проектов и внешний .git")
		var paths_btn: Button = Button.new()
		paths_btn.text = "▲ Свернуть настройки папок" if _git_paths_expanded else "▼ Настроить папки контекстов и внешнего .git"
		paths_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		paths_btn.custom_minimum_size = Vector2(0, 30)
		paths_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		CommonStyle.apply_accent_button_style(paths_btn, false, 8, 8, 3)
		paths_btn.pressed.connect(func():
			_git_paths_expanded = not _git_paths_expanded
			_rebuild_preserving_scroll()
		)
		sec_paths.add_child(paths_btn)

		if _git_paths_expanded:
			if project_manager != null:
				var proj_hint: Label = Label.new()
				proj_hint.text = "Папка хранения чатов и реестра проектов (можно указать облачную папку):"
				proj_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				proj_hint.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
				proj_hint.add_theme_color_override("font_color", pal["text_muted"])
				sec_paths.add_child(proj_hint)

				var proj_edit: LineEdit = LineEdit.new()
				proj_edit.text = project_manager.get_contexts_root_dir()
				proj_edit.placeholder_text = project_manager.get_default_contexts_root_dir()
				proj_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				proj_edit.custom_minimum_size = Vector2(0, 32)
				proj_edit.add_theme_font_size_override("font_size", small_f)
				proj_edit.text_submitted.connect(func(new_p: String): project_contexts_dir_changed.emit(new_p.strip_edges()))
				_proj_ctx_edit = proj_edit
				sec_paths.add_child(proj_edit)

				var proj_btns: HBoxContainer = HBoxContainer.new()
				proj_btns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				proj_btns.add_theme_constant_override("separation", 6)
				var browse_proj_btn: Button = Button.new()
				browse_proj_btn.text = "📂 Обзор"
				browse_proj_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				browse_proj_btn.custom_minimum_size = Vector2(0, 30)
				browse_proj_btn.add_theme_font_size_override("font_size", small_f)
				CommonStyle.apply_accent_button_style(browse_proj_btn, false, 8, 8, 3)
				browse_proj_btn.pressed.connect(_open_project_contexts_dir_picker)
				proj_btns.add_child(browse_proj_btn)

				var apply_proj_btn: Button = Button.new()
				apply_proj_btn.text = "✓ Применить"
				apply_proj_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				apply_proj_btn.custom_minimum_size = Vector2(0, 30)
				apply_proj_btn.add_theme_font_size_override("font_size", small_f)
				CommonStyle.apply_accent_button_style(apply_proj_btn, true, 8, 8, 3)
				apply_proj_btn.pressed.connect(func(): project_contexts_dir_changed.emit(proj_edit.text.strip_edges()))
				proj_btns.add_child(apply_proj_btn)

				var reset_proj_btn: Button = Button.new()
				reset_proj_btn.text = "↺"
				reset_proj_btn.tooltip_text = "Сбросить по умолчанию: " + project_manager.get_default_contexts_root_dir()
				reset_proj_btn.custom_minimum_size = Vector2(36, 30)
				CommonStyle.apply_accent_button_style(reset_proj_btn, false, 8, 4, 2)
				reset_proj_btn.pressed.connect(func(): project_contexts_dir_changed.emit(""))
				proj_btns.add_child(reset_proj_btn)
				sec_paths.add_child(proj_btns)

			if git_manager != null:
				var ext_root_lbl: Label = Label.new()
				ext_root_lbl.text = "Общая папка внешних .git (если пусто — .git внутри каждого проекта):"
				ext_root_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				ext_root_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
				ext_root_lbl.add_theme_color_override("font_color", pal["text_muted"])
				sec_paths.add_child(ext_root_lbl)

				var ext_row: HBoxContainer = HBoxContainer.new()
				ext_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ext_row.add_theme_constant_override("separation", 6)
				var g_ext_root_le: LineEdit = LineEdit.new()
				g_ext_root_le.text = git_manager.external_git_root
				g_ext_root_le.placeholder_text = "Например: ~/GitRepos — внутри создастся <repo>.git"
				g_ext_root_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				g_ext_root_le.custom_minimum_size = Vector2(0, 32)
				g_ext_root_le.add_theme_font_size_override("font_size", small_f)
				_git_root_edit_ref = g_ext_root_le
				ext_row.add_child(g_ext_root_le)
				var ext_pick: Button = Button.new()
				ext_pick.text = "📂"
				ext_pick.custom_minimum_size = Vector2(36, 32)
				CommonStyle.apply_accent_button_style(ext_pick, false, 7, 4, 2)
				ext_pick.pressed.connect(_open_git_root_picker)
				ext_row.add_child(ext_pick)
				sec_paths.add_child(ext_row)

				var p_git_dir_le: LineEdit = null
				var p_remote_le: LineEdit = null
				if has_active_proj:
					var pcfg_adv: Dictionary = git_manager.get_project_config(project_manager.active_project_dir)
					var gd_row: HBoxContainer = HBoxContainer.new()
					gd_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					gd_row.add_theme_constant_override("separation", 6)
					p_git_dir_le = LineEdit.new()
					p_git_dir_le.text = str(pcfg_adv.get("git_dir", ""))
					p_git_dir_le.placeholder_text = "Внешний .git именно этого проекта (опц.)"
					p_git_dir_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					p_git_dir_le.custom_minimum_size = Vector2(0, 32)
					p_git_dir_le.add_theme_font_size_override("font_size", small_f)
					_git_dir_edit_ref = p_git_dir_le
					gd_row.add_child(p_git_dir_le)
					var gd_pick: Button = Button.new()
					gd_pick.text = "📂"
					gd_pick.custom_minimum_size = Vector2(36, 32)
					CommonStyle.apply_accent_button_style(gd_pick, false, 7, 4, 2)
					gd_pick.pressed.connect(_open_git_dir_picker)
					gd_row.add_child(gd_pick)
					sec_paths.add_child(gd_row)

					p_remote_le = LineEdit.new()
					p_remote_le.text = str(pcfg_adv.get("remote_url", ""))
					p_remote_le.placeholder_text = "Remote URL origin (авто при git_init / create_repo)"
					p_remote_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					p_remote_le.custom_minimum_size = Vector2(0, 32)
					p_remote_le.add_theme_font_size_override("font_size", small_f)
					sec_paths.add_child(p_remote_le)

				var save_paths_btn: Button = Button.new()
				save_paths_btn.text = "💾 Сохранить пути Git"
				save_paths_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				save_paths_btn.custom_minimum_size = Vector2(0, 32)
				save_paths_btn.add_theme_font_size_override("font_size", small_f)
				CommonStyle.apply_accent_button_style(save_paths_btn, true, 8, 8, 3)
				save_paths_btn.pressed.connect(func():
					git_manager.external_git_root = GitGithubManager.normalize_path(g_ext_root_le.text.strip_edges())
					if has_active_proj and p_git_dir_le != null and p_remote_le != null:
						var cur_c2: Dictionary = git_manager.get_project_config(project_manager.active_project_dir)
						cur_c2["git_dir"] = p_git_dir_le.text.strip_edges()
						cur_c2["remote_url"] = p_remote_le.text.strip_edges()
						git_manager.set_project_config(project_manager.active_project_dir, cur_c2)
					else:
						git_manager.save_config()
					_git_test_status = "✓ Пути Git сохранены."
					_rebuild_preserving_scroll()
				)
				sec_paths.add_child(save_paths_btn)

		# ===== 5. СВОРАЧИВАЕМЫЙ АВТОР КОММИТОВ =====
		if git_manager != null and git_manager.enabled:
			var sec_auth: VBoxContainer = _make_section_card(root_vbox, "👤 Автор коммитов Git")
			var cur_auth_sum: String = (git_manager.user_name + " <" + git_manager.user_email + ">") if (git_manager.user_name != "" or git_manager.user_email != "") else "из глобального git config"
			var auth_btn: Button = Button.new()
			auth_btn.text = "▲ Скрыть автора коммитов" if _git_author_expanded else "▼ Автор: %s" % cur_auth_sum
			auth_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			auth_btn.custom_minimum_size = Vector2(0, 30)
			auth_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
			CommonStyle.apply_accent_button_style(auth_btn, false, 8, 8, 3)
			auth_btn.pressed.connect(func():
				_git_author_expanded = not _git_author_expanded
				_rebuild_preserving_scroll()
			)
			sec_auth.add_child(auth_btn)

			if _git_author_expanded:
				var g_name_le: LineEdit = LineEdit.new()
				g_name_le.text = git_manager.user_name
				g_name_le.placeholder_text = "user.name (опц., переопределяет глобальный git)"
				g_name_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				g_name_le.custom_minimum_size = Vector2(0, 32)
				g_name_le.add_theme_font_size_override("font_size", small_f)
				sec_auth.add_child(g_name_le)

				var g_mail_le: LineEdit = LineEdit.new()
				g_mail_le.text = git_manager.user_email
				g_mail_le.placeholder_text = "user.email (опц., переопределяет глобальный git)"
				g_mail_le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				g_mail_le.custom_minimum_size = Vector2(0, 32)
				g_mail_le.add_theme_font_size_override("font_size", small_f)
				sec_auth.add_child(g_mail_le)

				var save_auth_btn: Button = Button.new()
				save_auth_btn.text = "💾 Сохранить автора"
				save_auth_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				save_auth_btn.custom_minimum_size = Vector2(0, 30)
				save_auth_btn.add_theme_font_size_override("font_size", small_f)
				CommonStyle.apply_accent_button_style(save_auth_btn, true, 8, 8, 3)
				save_auth_btn.pressed.connect(func():
					git_manager.user_name = g_name_le.text.strip_edges()
					git_manager.user_email = g_mail_le.text.strip_edges()
					git_manager.save_config()
					_git_author_expanded = false
					_rebuild_preserving_scroll()
				)
				sec_auth.add_child(save_auth_btn)
	elif _current_page == "updates":
		# ===== СИСТЕМА И АВТОЗАПУСК =====
		if is_os_autostart_supported():
			var sec_sys: VBoxContainer = _make_section_card(root_vbox, "🖥️ Система и автозапуск")
			var os_as_cb: CheckBox = CheckBox.new()
			os_as_cb.text = "⚡ Запускать приложение при старте системы"
			os_as_cb.add_theme_font_size_override("font_size", small_f)
			os_as_cb.add_theme_color_override("font_color", pal["text"])
			os_as_cb.button_pressed = is_os_autostart_enabled()
			var os_as_status: Label = Label.new()
			os_as_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			os_as_status.add_theme_font_size_override("font_size", small_f)
			os_as_status.add_theme_color_override("font_color", pal["text_muted"])
			os_as_status.text = "Также в разделе «Команды /» можно отметить свои команды галочкой «⚡ Выполнять при запуске» (например, для автоматического старта локального llama-swap / llama-server)."
			os_as_cb.toggled.connect(func(pressed: bool):
				var res_as: Dictionary = set_os_autostart_enabled(pressed)
				if not bool(res_as.get("ok", false)):
					os_as_cb.set_pressed_no_signal(is_os_autostart_enabled())
					os_as_status.text = "❌ " + str(res_as.get("error", "Не удалось изменить автозапуск"))
					os_as_status.add_theme_color_override("font_color", Color("#f87171"))
				else:
					os_as_status.text = "✅ Автозапуск ОС включён" if pressed else "⚪ Автозапуск ОС выключен"
					os_as_status.add_theme_color_override("font_color", Color("#22c55e") if (pressed and dark) else (Color("#15803d") if pressed else pal["text_muted"]))
			)
			sec_sys.add_child(os_as_cb)
			sec_sys.add_child(os_as_status)
		# ===== 7. ОБНОВЛЕНИЯ ПРИЛОЖЕНИЯ =====
		var sec_upd: VBoxContainer = _make_section_card(root_vbox, "🚀 Обновления приложения")
		var upd_top_row: HBoxContainer = HBoxContainer.new()
		upd_top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		upd_top_row.add_theme_constant_override("separation", 8)
		sec_upd.add_child(upd_top_row)

		var upd_ver_lbl: Label = Label.new()
		upd_ver_lbl.text = "Установлена версия v%s" % ver_str
		upd_ver_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		upd_ver_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		upd_ver_lbl.add_theme_font_size_override("font_size", small_f)
		upd_ver_lbl.add_theme_color_override("font_color", pal["text_muted"])
		upd_top_row.add_child(upd_ver_lbl)

		var check_upd_btn: Button = Button.new()
		check_upd_btn.text = "🔄 Проверить"
		check_upd_btn.custom_minimum_size = Vector2(128, 34)
		check_upd_btn.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(check_upd_btn, false, 8, 10, 4)
		check_upd_btn.pressed.connect(func():
			var upd: Node = get_node_or_null("/root/UpdateManager")
			if upd != null and upd.has_method("check_for_updates"):
				check_upd_btn.text = "⏳ Проверка..."
				check_upd_btn.disabled = true
				upd.call("check_for_updates", true)
		)
		upd_top_row.add_child(check_upd_btn)

		var upd_node: Node = get_node_or_null("/root/UpdateManager")
		var cached_rel_var: Variant = upd_node.get("last_release_info") if upd_node != null else {}
		var rel_d: Dictionary = (cached_rel_var as Dictionary) if (cached_rel_var is Dictionary) else {}
		var new_tag: String = str(rel_d.get("tag", rel_d.get("version", ""))).strip_edges()
		var new_ver_clean: String = new_tag.trim_prefix("v").trim_prefix("V")
		var show_rel_card: bool = (not rel_d.is_empty()) and new_ver_clean != "" and new_ver_clean != "<null>"
		if show_rel_card and upd_node != null and upd_node.has_method("compare_semver"):
			show_rel_card = int(upd_node.call("compare_semver", new_ver_clean, ver_str)) > 0
		if show_rel_card:
			var is_dl_100: bool = bool(upd_node.get("download_completed_100"))
			var has_ready_apk: bool = upd_node != null and upd_node.has_method("has_ready_android_apk") and bool(upd_node.call("has_ready_android_apk"))

			var rel_card: PanelContainer = PanelContainer.new()
			rel_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var rel_sb: StyleBoxFlat = StyleBoxFlat.new()
			rel_sb.bg_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.14 if dark else 0.10)
			rel_sb.border_color = pal["accent"]
			rel_sb.set_border_width_all(1)
			rel_sb.set_corner_radius_all(9)
			rel_sb.content_margin_left = 10
			rel_sb.content_margin_right = 10
			rel_sb.content_margin_top = 8
			rel_sb.content_margin_bottom = 8
			rel_card.add_theme_stylebox_override("panel", rel_sb)
			sec_upd.add_child(rel_card)

			var rel_box: VBoxContainer = VBoxContainer.new()
			rel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rel_box.add_theme_constant_override("separation", 6)
			rel_card.add_child(rel_box)

			var rel_hdr: Label = Label.new()
			rel_hdr.text = "✨ Доступно обновление %s" % new_tag
			rel_hdr.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-1, 13))
			rel_hdr.add_theme_color_override("font_color", pal["text"])
			rel_box.add_child(rel_hdr)

			var raw_notes: String = str(rel_d.get("notes", "")).strip_edges()
			var preview_notes: String = _make_compact_notes_preview(raw_notes)
			if preview_notes != "":
				var notes_lbl: Label = Label.new()
				notes_lbl.text = preview_notes
				notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				notes_lbl.add_theme_font_size_override("font_size", maxi(11, small_f - 1))
				notes_lbl.add_theme_color_override("font_color", pal["text_muted"])
				rel_box.add_child(notes_lbl)

			var install_upd_btn: Button = Button.new()
			if has_ready_apk:
				install_upd_btn.text = "📦 Установить скачанный APK (%s)" % new_tag
			else:
				install_upd_btn.text = ("📦 Запустить установщик %s" % new_tag) if is_dl_100 else ("⬆️ Обновить до %s" % new_tag)
			install_upd_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			install_upd_btn.custom_minimum_size = Vector2(0, 38)
			CommonStyle.apply_accent_button_style(install_upd_btn, true, 8, 10, 6)
			install_upd_btn.pressed.connect(func():
				install_update_requested.emit()
			)
			rel_box.add_child(install_upd_btn)

			var manual_gh_btn: Button = Button.new()
			manual_gh_btn.text = "🌐 Скачать с GitHub вручную"
			manual_gh_btn.tooltip_text = "Открыть страницу релиза или прямое скачивание APK/ZIP в браузере (резервный способ)"
			manual_gh_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			manual_gh_btn.custom_minimum_size = Vector2(0, 34)
			CommonStyle.apply_accent_button_style(manual_gh_btn, false, 8, 10, 4)
			manual_gh_btn.pressed.connect(func():
				var upd_m: Node = get_node_or_null("/root/UpdateManager")
				if upd_m != null and upd_m.has_method("open_github_release_fallback"):
					upd_m.call("open_github_release_fallback")
			)
			rel_box.add_child(manual_gh_btn)

		var auto_upd_cb: CheckBox = CheckBox.new()
		auto_upd_cb.text = "Автопроверка обновлений при запуске"
		auto_upd_cb.add_theme_font_size_override("font_size", small_f)
		auto_upd_cb.add_theme_color_override("font_color", pal["text"])
		auto_upd_cb.button_pressed = bool(upd_node.get("auto_check_updates")) if upd_node != null else true
		auto_upd_cb.toggled.connect(func(pressed: bool):
			var upd: Node = get_node_or_null("/root/UpdateManager")
			if upd != null and upd.has_method("set_auto_check"):
				upd.call("set_auto_check", pressed)
		)
		sec_upd.add_child(auto_upd_cb)

		var patch_notes_btn: Button = Button.new()
		patch_notes_btn.text = "📜 История обновлений (Patch Notes)"
		patch_notes_btn.tooltip_text = "Открыть отдельный экран со списком всех релизов и описанием изменений"
		patch_notes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		patch_notes_btn.custom_minimum_size = Vector2(0, 36)
		CommonStyle.apply_accent_button_style(patch_notes_btn, false, 8, 10, 5)
		patch_notes_btn.pressed.connect(func():
			open_patch_notes_requested.emit()
		)
		sec_upd.add_child(patch_notes_btn)

		var sys_log_err_cnt: int = 0
		var app_log_n: Node = get_node_or_null("/root/AppLogger")
		if app_log_n != null and app_log_n.has_method("get_system_events"):
			var evs_v: Variant = app_log_n.call("get_system_events")
			if evs_v is Array:
				for ev_it in (evs_v as Array):
					if ev_it is Dictionary and str((ev_it as Dictionary).get("level", "")).to_upper() == "ERROR":
						sys_log_err_cnt += 1
		var sys_log_btn: Button = Button.new()
		sys_log_btn.text = ("🧾 Системный лог (ошибок: %d)" % sys_log_err_cnt) if sys_log_err_cnt > 0 else "🧾 Системный лог (ошибки и автозапуск)"
		sys_log_btn.tooltip_text = "Показать ошибки, фоновые события и результаты команд автозапуска (без засорения чата)"
		sys_log_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sys_log_btn.custom_minimum_size = Vector2(0, 36)
		CommonStyle.apply_accent_button_style(sys_log_btn, false, 8, 10, 5)
		sys_log_btn.pressed.connect(func():
			open_system_log_requested.emit()
		)
		sec_upd.add_child(sys_log_btn)

func refresh_dynamic_labels() -> void:
	var is_port: bool = _is_current_portrait()
	if _scale_val_lbl != null and is_instance_valid(_scale_val_lbl):
		var cur_scale: float = ThemeManager.ui_scale_portrait if is_port else ThemeManager.ui_scale_landscape
		_scale_val_lbl.text = "%d%%" % int(round(cur_scale * 100.0))
	var cur_lines: int = ThemeManager.get_input_min_lines(is_port)
	if _input_lines_val_lbl != null and is_instance_valid(_input_lines_val_lbl):
		_input_lines_val_lbl.text = str(cur_lines)
	if _input_lines_minus_btn != null and is_instance_valid(_input_lines_minus_btn):
		_input_lines_minus_btn.disabled = (cur_lines <= ThemeManager.INPUT_MIN_LINES_MIN)
	if _input_lines_plus_btn != null and is_instance_valid(_input_lines_plus_btn):
		_input_lines_plus_btn.disabled = (cur_lines >= ThemeManager.INPUT_MIN_LINES_MAX)
	var cur_cfs: int = ThemeManager.get_code_font_size()
	if _code_fs_edit != null and is_instance_valid(_code_fs_edit) and not _code_fs_edit.has_focus():
		_code_fs_edit.text = str(cur_cfs)
	if _code_fs_minus_btn != null and is_instance_valid(_code_fs_minus_btn):
		_code_fs_minus_btn.disabled = (cur_cfs <= ThemeManager.CODE_FONT_MIN)
	if _code_fs_plus_btn != null and is_instance_valid(_code_fs_plus_btn):
		_code_fs_plus_btn.disabled = (cur_cfs >= ThemeManager.CODE_FONT_MAX)
	if _code_fs_auto_btn != null and is_instance_valid(_code_fs_auto_btn):
		CommonStyle.apply_accent_button_style(_code_fs_auto_btn, ThemeManager.code_font_size == 0, 8, 4, 4)
	if _code_wrap_btn != null and is_instance_valid(_code_wrap_btn):
		var cw_on: bool = ThemeManager.code_word_wrap
		_code_wrap_btn.text = "↩️ Перенос строк в блоках кода: " + ("Вкл" if cw_on else "Выкл")
		CommonStyle.apply_accent_button_style(_code_wrap_btn, cw_on, 8, 8, 4)
	if _proj_ctx_edit != null and is_instance_valid(_proj_ctx_edit) and project_manager != null and not _proj_ctx_edit.has_focus():
		_proj_ctx_edit.text = project_manager.get_contexts_root_dir()
	if _inset_cur_btn != null and is_instance_valid(_inset_cur_btn):
		var cur_inset: bool = ThemeManager.top_inset_portrait if is_port else ThemeManager.top_inset_landscape
		_inset_cur_btn.text = ("📱 Верхний отступ (шторка): " if is_port else "🖥️ Верхний отступ (статус-бар): ") + ("Вкл" if cur_inset else "Выкл")
		CommonStyle.apply_accent_button_style(_inset_cur_btn, cur_inset, 8, 8, 4)
	if _info_lbl != null and is_instance_valid(_info_lbl) and vendor_manager != null and api != null:
		var av: Dictionary = vendor_manager.find_vendor_by_url(api.base_url)
		var aname: String = str(av.get("name", api.base_url)) if not av.is_empty() else api.base_url
		_info_lbl.text = "%s · %s" % [aname, api.model_name]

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
		var cur_orient_key: int = 1 if _is_current_portrait() else 0
		if _dirty_rebuild or get_child_count() == 0 or _compute_update_ui_sig() != _last_built_update_sig or cur_orient_key != _last_built_is_portrait:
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
	var is_port: bool = _is_current_portrait()
	var width_ratio: float = 0.95 if is_port else 0.50
	var drawer_w: float = roundf(clampf(vp.x * width_ratio, 220.0, maxf(220.0, vp.x - 8.0)))
	var left_x: float = roundf(clampf((vp.x - drawer_w) * 0.5, 4.0, maxf(4.0, vp.x - drawer_w - 4.0)))
	var avail_h: float = maxf(160.0, vp.y - kb_h - top_y - 10.0)
	return {"left_x": left_x, "top_y": top_y, "w": drawer_w, "avail_h": avail_h}

func _apply_drawer_width_and_pos() -> void:
	var f: Dictionary = _compute_drawer_frame()
	var drawer_w: float = float(f["w"])
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	scale = Vector2.ONE
	position = Vector2(float(f["left_x"]), float(f["top_y"]))
	size = Vector2(drawer_w, minf(float(f["avail_h"]), 420.0))
	pivot_offset = Vector2(drawer_w * 0.5, 0.0)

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
	var target_h: float = avail_h
	if _drawer_content != null and is_instance_valid(_drawer_content):
		_drawer_content.reset_size()
		var content_h: float = _drawer_content.get_combined_minimum_size().y + 78.0
		if content_h > 100.0:
			target_h = minf(avail_h, content_h)
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	position = Vector2(float(f["left_x"]), float(f["top_y"]))
	size = Vector2(drawer_w, target_h)
	pivot_offset = Vector2(drawer_w * 0.5, 0.0)
	if animate:
		CommonStyle.animate_popup_open(self)

func close() -> void:
	if not is_open:
		visible = false
		return
	is_open = false
	if _current_page != "hub":
		_current_page = "hub"
		_dirty_rebuild = true
	CommonStyle.animate_popup_close(self, func():
		if not is_open:
			visible = false
	)

func _rebuild_preserving_scroll() -> void:
	var prev_y: int = _drawer_scroll.scroll_vertical if (_drawer_scroll != null and is_instance_valid(_drawer_scroll)) else 0
	build_ui()
	call_deferred("_position_drawer", false)
	call_deferred("_restore_scroll_y", prev_y)

func _restore_scroll_y(y_pos: int) -> void:
	if _drawer_scroll != null and is_instance_valid(_drawer_scroll):
		_drawer_scroll.scroll_vertical = maxi(0, y_pos)

func _open_sound_file_picker(sound_id: String) -> void:
	_picking_sound_id = sound_id
	if _sound_file_dialog == null or not is_instance_valid(_sound_file_dialog):
		_sound_file_dialog = FileDialog.new()
		_sound_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_sound_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_sound_file_dialog.title = "Выберите аудиофайл (.wav, .ogg, .mp3)"
		_sound_file_dialog.filters = PackedStringArray(["*.wav, *.ogg, *.mp3 ; Аудиофайлы (WAV, OGG, MP3)"])
		_sound_file_dialog.use_native_dialog = not (OS.has_feature("android") or OS.has_feature("ios"))
		_sound_file_dialog.file_selected.connect(_on_sound_file_selected)
		add_child(_sound_file_dialog)
	var cur_p: String = sound_manager.get_custom_path(sound_id) if sound_manager != null else ""
	if cur_p != "" and FileAccess.file_exists(cur_p):
		_sound_file_dialog.current_dir = cur_p.get_base_dir()
	else:
		_sound_file_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if _sound_file_dialog.use_native_dialog:
		_sound_file_dialog.popup()
	else:
		var vp: Vector2 = get_viewport_rect().size
		_sound_file_dialog.popup_centered(Vector2i(int(vp.x * 0.9), int(vp.y * 0.72)))

func _on_sound_file_selected(path: String) -> void:
	if sound_manager == null or _picking_sound_id == "":
		return
	var v_res: Dictionary = sound_manager.validate_custom_sound_file(path)
	if not bool(v_res.get("ok", false)):
		_sound_error_text = str(v_res.get("message", "Не удалось загрузить файл звука"))
		_rebuild_preserving_scroll()
		return
	_sound_error_text = ""
	_sound_path_drafts.erase(_picking_sound_id)
	sound_manager.set_custom_path(_picking_sound_id, path)
	sound_manager.preview_sound(_picking_sound_id)
	_rebuild_preserving_scroll()

func _open_project_contexts_dir_picker() -> void:
	if _proj_ctx_dir_dialog == null or not is_instance_valid(_proj_ctx_dir_dialog):
		_proj_ctx_dir_dialog = FileDialog.new()
		_proj_ctx_dir_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
		_proj_ctx_dir_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_proj_ctx_dir_dialog.title = "Выберите папку для хранения контекстов проектов"
		_proj_ctx_dir_dialog.use_native_dialog = not (OS.has_feature("android") or OS.has_feature("ios"))
		_proj_ctx_dir_dialog.dir_selected.connect(func(chosen_dir: String):
			var norm_p: String = ProjectModeManager.normalize_dir_path(chosen_dir)
			if norm_p != "":
				if _proj_ctx_edit != null and is_instance_valid(_proj_ctx_edit):
					_proj_ctx_edit.text = norm_p
				project_contexts_dir_changed.emit(norm_p)
		)
		add_child(_proj_ctx_dir_dialog)
	var cur_d: String = project_manager.get_contexts_root_dir() if project_manager != null else OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if DirAccess.dir_exists_absolute(cur_d):
		_proj_ctx_dir_dialog.current_dir = cur_d
	else:
		_proj_ctx_dir_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if _proj_ctx_dir_dialog.use_native_dialog:
		_proj_ctx_dir_dialog.popup()
	else:
		var vp: Vector2 = get_viewport_rect().size
		_proj_ctx_dir_dialog.popup_centered(Vector2i(int(vp.x * 0.9), int(vp.y * 0.72)))


func _open_git_dir_picker() -> void:
	if _git_dir_dialog == null or not is_instance_valid(_git_dir_dialog):
		_git_dir_dialog = FileDialog.new()
		_git_dir_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
		_git_dir_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_git_dir_dialog.use_native_dialog = not OS.has_feature("android") and not OS.has_feature("ios")
		_git_dir_dialog.title = "Выберите внешнюю папку Git-репозитория"
		_git_dir_dialog.dir_selected.connect(func(chosen_dir: String):
			var norm_d: String = GitGithubManager.normalize_path(chosen_dir)
			if _git_dir_edit_ref != null and is_instance_valid(_git_dir_edit_ref):
				_git_dir_edit_ref.text = norm_d
		)
		add_child(_git_dir_dialog)
	var start_d: String = _git_dir_edit_ref.text.strip_edges() if (_git_dir_edit_ref != null and is_instance_valid(_git_dir_edit_ref)) else ""
	if start_d == "" or not DirAccess.dir_exists_absolute(start_d):
		start_d = project_manager.active_project_dir if (project_manager != null and project_manager.is_active) else OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if DirAccess.dir_exists_absolute(start_d):
		_git_dir_dialog.current_dir = start_d
	if _git_dir_dialog.use_native_dialog:
		_git_dir_dialog.popup()
	else:
		var vp: Vector2 = get_viewport_rect().size
		_git_dir_dialog.popup_centered(Vector2i(int(minf(vp.x * 0.9, 680.0)), int(minf(vp.y * 0.8, 520.0))))

func _open_git_root_picker() -> void:
	if _git_root_dialog == null or not is_instance_valid(_git_root_dialog):
		_git_root_dialog = FileDialog.new()
		_git_root_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
		_git_root_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_git_root_dialog.use_native_dialog = not OS.has_feature("android") and not OS.has_feature("ios")
		_git_root_dialog.title = "Выберите общую папку для внешних .git-репозиториев"
		_git_root_dialog.dir_selected.connect(func(chosen_dir: String):
			var norm_d: String = GitGithubManager.normalize_path(chosen_dir)
			if _git_root_edit_ref != null and is_instance_valid(_git_root_edit_ref):
				_git_root_edit_ref.text = norm_d
		)
		add_child(_git_root_dialog)
	var start_d: String = _git_root_edit_ref.text.strip_edges() if (_git_root_edit_ref != null and is_instance_valid(_git_root_edit_ref)) else ""
	if start_d != "" and DirAccess.dir_exists_absolute(start_d):
		_git_root_dialog.current_dir = start_d
	if _git_root_dialog.use_native_dialog:
		_git_root_dialog.popup()
	else:
		var vp: Vector2 = get_viewport().get_visible_rect().size
		_git_root_dialog.popup_centered(Vector2i(int(minf(vp.x * 0.9, 680.0)), int(minf(vp.y * 0.8, 520.0))))

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	for dlg in [_sound_file_dialog, _proj_ctx_dir_dialog, _git_dir_dialog, _git_root_dialog]:
		if dlg != null and is_instance_valid(dlg) and dlg.visible:
			return
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		handle_back_request()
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
		"agent_max_steps": agent_max_steps,
		"auto_compress_enabled": auto_compress_enabled,
		"auto_compress_mode": auto_compress_mode,
		"auto_compress_percent": auto_compress_percent,
		"auto_compress_tokens": auto_compress_tokens,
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
		agent_max_steps = maxi(0, int(d.get("agent_max_steps", 0)))
		auto_compress_enabled = bool(d.get("auto_compress_enabled", false))
		var ac_m_raw: String = str(d.get("auto_compress_mode", "percent")).strip_edges()
		auto_compress_mode = ac_m_raw if ac_m_raw in ["percent", "tokens"] else "percent"
		auto_compress_percent = clampi(int(d.get("auto_compress_percent", 75)), 30, 95)
		auto_compress_tokens = clampi(int(d.get("auto_compress_tokens", 64000)), 4000, 1000000)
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

class_name StatusControlsPopup
extends Control

signal toggle_fast_mode
signal toggle_web_search
signal toggle_no_context
signal toggle_temp_context
signal bulk_main_context
signal bulk_temp_context
signal compress_context
signal open_find_in_page
signal attach_file_requested
signal clear_clipboard_cache_requested
signal toggle_project_mode
signal select_project_requested
signal merge_project_agents_requested
signal set_project_agent_mode(mode_name: String)
signal toggle_mcp_global
signal toggle_mcp_server(server_id: String)
signal export_session_requested
signal import_session_requested
signal clear_session_requested
signal open_last_sandbox_requested
signal closed

var is_open: bool = false
var _last_closed_ms: int = 0
var _anchor_control: Control = null
var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _scroll: ScrollContainer = null
var _vbox: VBoxContainer = null
var _anim_tween: Tween = null

var _btn_fast: Button = null
var _btn_web: Button = null
var _btn_ctx: Button = null
var _btn_tmp: Button = null
var _btn_bulk_main: Button = null
var _btn_bulk_tmp: Button = null
var _btn_compress: Button = null
var _btn_find: Button = null
var _btn_attach: Button = null
var _btn_clip_cache: Button = null
var _project_section_hdr: Label = null
var _btn_project_mode: Button = null
var _btn_project_select: Button = null
var _btn_project_merge_agents: Button = null
var _proj_agent_mode_row: HBoxContainer = null
var _btn_proj_mode_auto: Button = null
var _btn_proj_mode_plan: Button = null
var _btn_proj_mode_build: Button = null
var _mcp_section_hdr: Label = null
var _btn_mcp_global: Button = null
var _mcp_servers_grid: GridContainer = null
var _btn_sess_export: Button = null
var _btn_sess_import: Button = null
var _btn_sess_clear: Button = null
var _btn_sess_sandbox: Button = null
var _section_labels: Array[Label] = []

func _ready() -> void:
	visible = false
	top_level = true
	z_index = 92
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()

func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0, 0, 0, 0.01)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(func(ev: InputEvent):
		if CommonStyle.is_press_event(ev):
			_backdrop.accept_event()
			var vp_b: Viewport = get_viewport()
			if vp_b != null:
				vp_b.set_input_as_handled()
			close()
	)
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_panel.add_child(margin)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(_scroll)

	_vbox = VBoxContainer.new()
	_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vbox.add_theme_constant_override("separation", 8)
	_scroll.add_child(_vbox)

	# Секция 1: Режим ответа
	_add_section_header("РЕЖИМ ОТВЕТА")
	var g1: GridContainer = _make_grid()
	_btn_fast = _make_item_btn("Режим размышлений", func(): toggle_fast_mode.emit())
	_btn_web = _make_item_btn("Поиск в сети", func(): toggle_web_search.emit())
	g1.add_child(_btn_fast)
	g1.add_child(_btn_web)
	_vbox.add_child(g1)

	# Секция 2: Контекст диалога
	_add_section_header("КОНТЕКСТ ДИАЛОГА")
	var g2: GridContainer = _make_grid()
	_btn_ctx = _make_item_btn("Учитывать контекст", func(): toggle_no_context.emit())
	_btn_tmp = _make_item_btn("Временный контекст", func(): toggle_temp_context.emit())
	_btn_bulk_main = _make_item_btn("Все сообщения в контекст", func(): bulk_main_context.emit())
	_btn_bulk_tmp = _make_item_btn("Все во временный контекст", func(): bulk_temp_context.emit())
	g2.add_child(_btn_ctx)
	g2.add_child(_btn_tmp)
	g2.add_child(_btn_bulk_main)
	g2.add_child(_btn_bulk_tmp)
	_vbox.add_child(g2)

	_btn_compress = _make_item_btn("Сжать контекст (резюме истории)", func():
		close()
		compress_context.emit()
	)
	_vbox.add_child(_btn_compress)

	# Секция 3: Инструменты и файлы
	_add_section_header("ИНСТРУМЕНТЫ И ФАЙЛЫ")
	var g3: GridContainer = _make_grid()
	_btn_find = _make_item_btn("Поиск по ленте (Ctrl+F)", func():
		close()
		open_find_in_page.emit()
	)
	_btn_attach = _make_item_btn("Прикрепить файл", func():
		close()
		attach_file_requested.emit()
	)
	g3.add_child(_btn_find)
	g3.add_child(_btn_attach)
	_vbox.add_child(g3)

	_btn_clip_cache = _make_item_btn("Очистить кеш буфера обмена", func():
		clear_clipboard_cache_requested.emit()
	)
	_vbox.add_child(_btn_clip_cache)

	# Секция 4: Ведение проекта
	_project_section_hdr = _add_section_header("ВЕДЕНИЕ ПРОЕКТА")
	var g4: GridContainer = _make_grid()
	_btn_project_mode = _make_item_btn("Ведение проекта: Выкл", func():
		close()
		toggle_project_mode.emit()
	)
	_btn_project_select = _make_item_btn("Выбрать папку проекта...", func():
		close()
		select_project_requested.emit()
	)
	g4.add_child(_btn_project_mode)
	g4.add_child(_btn_project_select)
	_vbox.add_child(g4)

	_proj_agent_mode_row = HBoxContainer.new()
	_proj_agent_mode_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_proj_agent_mode_row.add_theme_constant_override("separation", 6)
	_btn_proj_mode_auto = _make_item_btn("Auto", func():
		set_project_agent_mode.emit("auto")
	)
	_btn_proj_mode_plan = _make_item_btn("Plan", func():
		set_project_agent_mode.emit("plan")
	)
	_btn_proj_mode_build = _make_item_btn("Build", func():
		set_project_agent_mode.emit("build")
	)
	_btn_proj_mode_auto.tooltip_text = "Auto (/auto): агент сам решает по контексту — обсуждать план или сразу реализовывать"
	_btn_proj_mode_plan.tooltip_text = "Plan (/plan): жёстко только планирование и обсуждение — запись файлов и git-мутации заблокированы"
	_btn_proj_mode_build.tooltip_text = "Build (/build): жёстко прямая реализация задачи без пауз на согласование плана"
	_btn_proj_mode_auto.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn_proj_mode_plan.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn_proj_mode_build.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_proj_agent_mode_row.add_child(_btn_proj_mode_auto)
	_proj_agent_mode_row.add_child(_btn_proj_mode_plan)
	_proj_agent_mode_row.add_child(_btn_proj_mode_build)
	_proj_agent_mode_row.visible = false
	_vbox.add_child(_proj_agent_mode_row)

	_btn_project_merge_agents = _make_item_btn("Слить AGENTS.md со стандартным", func():
		close()
		merge_project_agents_requested.emit()
	)
	_btn_project_merge_agents.visible = false
	_vbox.add_child(_btn_project_merge_agents)

	# Секция 5: Быстрое управление MCP-серверами
	_mcp_section_hdr = _add_section_header("MCP-СЕРВЕРЫ")
	_mcp_section_hdr.visible = false
	_btn_mcp_global = _make_item_btn("MCP: Вкл", func():
		toggle_mcp_global.emit()
	)
	_btn_mcp_global.visible = false
	_vbox.add_child(_btn_mcp_global)
	_mcp_servers_grid = _make_grid()
	_mcp_servers_grid.visible = false
	_vbox.add_child(_mcp_servers_grid)

	# Секция 6: Сессия и песочница (перенесено из Настроек)
	_add_section_header("СЕССИЯ И ПЕСОЧНИЦА")
	var g_sess: GridContainer = _make_grid()
	_btn_sess_export = _make_item_btn("💾 Сохранить сессию", func():
		close()
		export_session_requested.emit()
	)
	_btn_sess_import = _make_item_btn("📂 Загрузить сессию", func():
		close()
		import_session_requested.emit()
	)
	g_sess.add_child(_btn_sess_export)
	g_sess.add_child(_btn_sess_import)
	_vbox.add_child(g_sess)

	_btn_sess_clear = _make_item_btn("🗑 Сбросить текущий чат / сессию", func():
		close()
		clear_session_requested.emit()
	)
	_vbox.add_child(_btn_sess_clear)

	_btn_sess_sandbox = _make_item_btn("🕹️ Вернуться в песочницу", func():
		close()
		open_last_sandbox_requested.emit()
	)
	_btn_sess_sandbox.visible = false
	_vbox.add_child(_btn_sess_sandbox)

	apply_theme()

func _add_section_header(title: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_section_labels.append(lbl)
	_vbox.add_child(lbl)
	return lbl

func _make_grid() -> GridContainer:
	var g: GridContainer = GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	return g

func _make_item_btn(txt: String, cb: Callable) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0, 36)
	b.pressed.connect(cb)
	return b

func apply_theme() -> void:
	if _panel == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var bg: Color = pal["bg_panel"]
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(bg, pal["border"], 1, 14, 0, 0)
	sb.shadow_color = Color(0, 0, 0, 0.34 if dark else 0.16)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, -4)
	_panel.add_theme_stylebox_override("panel", sb)

	var base_fs: int = ThemeManager.last_font_size
	var hdr_fs: int = maxi(10, base_fs - 4)
	var btn_fs: int = maxi(12, base_fs - 2)
	for lbl in _section_labels:
		lbl.add_theme_font_size_override("font_size", hdr_fs)
		lbl.add_theme_color_override("font_color", pal["text_muted"])

	for b in [_btn_fast, _btn_web, _btn_ctx, _btn_tmp, _btn_bulk_main, _btn_bulk_tmp, _btn_compress, _btn_find, _btn_attach, _btn_clip_cache, _btn_project_mode, _btn_project_select, _btn_proj_mode_auto, _btn_proj_mode_plan, _btn_proj_mode_build, _btn_project_merge_agents, _btn_mcp_global, _btn_sess_export, _btn_sess_import, _btn_sess_clear, _btn_sess_sandbox]:
		if b != null:
			b.add_theme_font_size_override("font_size", btn_fs)
	_style_neutral_btn(_btn_compress, "compress")
	_style_neutral_btn(_btn_find, "search")
	_style_neutral_btn(_btn_attach, "paperclip")
	_style_neutral_btn(_btn_clip_cache, "trash")
	_style_neutral_btn(_btn_project_mode, "folder_code")
	_style_neutral_btn(_btn_project_select, "folder_open")
	_style_neutral_btn(_btn_project_merge_agents, "refresh")
	_style_neutral_btn(_btn_mcp_global, "globe")
	_style_neutral_btn(_btn_sess_export, "save")
	_style_neutral_btn(_btn_sess_import, "folder_open")
	_style_colored_btn(_btn_sess_clear, "trash", Color("#f87171") if dark else Color("#dc2626"), true)
	_style_colored_btn(_btn_sess_sandbox, "play", pal["accent"], true)

func _style_neutral_btn(btn: Button, icon_name: String) -> void:
	if btn == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var sb_n: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 9, 10, 6)
	var sb_h: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_hover"], pal["accent"], 1, 9, 10, 6)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	btn.add_theme_stylebox_override("disabled", sb_n)
	btn.add_theme_stylebox_override("focus", sb_n)
	btn.add_theme_color_override("font_color", pal["text"])
	btn.add_theme_color_override("font_hover_color", pal["text"])
	btn.add_theme_color_override("font_pressed_color", pal["text"])
	btn.add_theme_color_override("font_disabled_color", pal["text_muted"])
	var icon_col: Color = pal["text_muted"] if btn.disabled else pal["text"]
	IconManager.apply_button_icon(btn, icon_name, 16, icon_col)

func _style_colored_btn(btn: Button, icon_name: String, fg: Color, active: bool) -> void:
	if btn == null:
		return
	var dark: bool = ThemeManager.is_dark()
	var pal: Dictionary = ThemeManager.get_palette()
	if btn.disabled:
		_style_neutral_btn(btn, icon_name)
		return
	if not active:
		_style_neutral_btn(btn, icon_name)
		return
	var bg_a: float = 0.18 if dark else 0.13
	var bd_a: float = 0.56 if dark else 0.48
	var sb_n: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(fg.r, fg.g, fg.b, bg_a), Color(fg.r, fg.g, fg.b, bd_a), 1, 9, 10, 6)
	var sb_h: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(fg.r, fg.g, fg.b, bg_a + 0.08), fg, 1, 9, 10, 6)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	btn.add_theme_stylebox_override("focus", sb_n)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	IconManager.apply_button_icon(btn, icon_name, 16, fg)

func sync_state(state: Dictionary) -> void:
	if _panel == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var accent: Color = pal["accent"]
	var green_c: Color = Color("#22c55e") if dark else Color("#15803d")
	var red_c: Color = Color("#f87171") if dark else Color("#dc2626")
	var amber_c: Color = Color("#f59e0b") if dark else Color("#b45309")

	var is_quest_only: bool = bool(state.get("is_quest_only", false))
	var is_chat: bool = bool(state.get("is_chat", true))
	var is_gen: bool = bool(state.get("is_generating", false))

	var fast_mode: bool = bool(state.get("fast_mode", false))
	var cap_locked: bool = bool(state.get("reasoning_locked", false))
	var cap_tip: String = str(state.get("reasoning_tooltip", ""))
	var has_efforts: bool = bool(state.get("reasoning_has_efforts", false))
	var eff_lbl: String = str(state.get("reasoning_effort_label", ""))
	if _btn_fast != null:
		_btn_fast.disabled = cap_locked or is_gen
		var lock_sfx: String = " (зафиксирован)" if cap_locked else (" ▾" if has_efforts else "")
		var eff_sfx: String = (" · " + eff_lbl) if (not fast_mode and eff_lbl != "") else ""
		_btn_fast.text = ("Быстрый режим" + lock_sfx) if fast_mode else ("С размышлениями" + eff_sfx + lock_sfx)
		_btn_fast.tooltip_text = cap_tip
		var fast_ic: String = ("bolt_lock" if fast_mode else "brain_lock") if cap_locked else ("bolt" if fast_mode else "brain")
		_style_colored_btn(_btn_fast, fast_ic, accent, not fast_mode)

	var web_on: bool = bool(state.get("web_search", false))
	if _btn_web != null:
		_btn_web.disabled = is_gen
		_btn_web.text = "Поиск в сети: Вкл" if web_on else "Поиск в сети: Выкл"
		_btn_web.tooltip_text = "Поиск актуальной информации в интернете (DuckDuckGo / Wikipedia)"
		_style_colored_btn(_btn_web, "globe", accent, web_on)

	var no_ctx: bool = bool(state.get("no_context", false))
	if _btn_ctx != null:
		_btn_ctx.disabled = is_gen or is_quest_only
		_btn_ctx.text = "Без контекста" if no_ctx else "Контекст: Вкл"
		_btn_ctx.tooltip_text = "Следующее сообщение не использует и не пополняет историю" if no_ctx else "История диалога передаётся в запрос"
		_style_colored_btn(_btn_ctx, "context_off" if no_ctx else "context_on", red_c if no_ctx else green_c, not is_quest_only)

	var tmp_on: bool = bool(state.get("temp_context", false)) and is_chat
	if _btn_tmp != null:
		_btn_tmp.disabled = is_gen or (not is_chat)
		_btn_tmp.text = "Временный контекст: Вкл" if tmp_on else "Временный контекст"
		_btn_tmp.tooltip_text = "Использовать только сообщения с отметкой временного контекста"
		_style_colored_btn(_btn_tmp, "hourglass", amber_c, tmp_on)

	var bulk_main_on: bool = bool(state.get("bulk_main_all_on", true))
	if _btn_bulk_main != null:
		_btn_bulk_main.disabled = is_gen or (not is_chat)
		_btn_bulk_main.text = "Убрать все из контекста" if bulk_main_on else "Вернуть все в контекст"
		_style_neutral_btn(_btn_bulk_main, "bulk_on")

	var bulk_tmp_on: bool = bool(state.get("bulk_tmp_all_on", false))
	if _btn_bulk_tmp != null:
		_btn_bulk_tmp.disabled = is_gen or (not is_chat)
		_btn_bulk_tmp.text = "Очистить временный контекст" if bulk_tmp_on else "Все во временный контекст"
		_style_colored_btn(_btn_bulk_tmp, "hourglass", amber_c, bulk_tmp_on)

	if _btn_compress != null:
		var can_comp: bool = bool(state.get("compress_available", true)) and is_chat and (not is_gen)
		_btn_compress.disabled = not can_comp
		_btn_compress.visible = is_chat
		_style_neutral_btn(_btn_compress, "compress")

	if _btn_clip_cache != null:
		var c_cnt: int = int(state.get("clip_cache_count", 0))
		var c_sz: int = int(state.get("clip_cache_bytes", 0))
		if c_cnt > 0:
			_btn_clip_cache.text = "Очистить кеш буфера (%d ф., %s)" % [c_cnt, FileAttachmentManager.format_size(c_sz)]
		else:
			_btn_clip_cache.text = "Кеш буфера обмена пуст"
		_btn_clip_cache.disabled = (c_cnt == 0)
		_style_neutral_btn(_btn_clip_cache, "trash")

	var proj_active: bool = bool(state.get("project_active", false))
	var proj_name: String = str(state.get("project_name", ""))
	var proj_agent_mode: String = str(state.get("project_agent_mode", "auto")).strip_edges().to_lower()
	if not (proj_agent_mode in ["auto", "plan", "build"]):
		proj_agent_mode = "auto"
	var proj_mode_lbl: String = "Auto"
	if proj_agent_mode == "plan":
		proj_mode_lbl = "Plan (план)"
	elif proj_agent_mode == "build":
		proj_mode_lbl = "Build (реализация)"
	var amber_c: Color = Color("#f59e0b") if dark else Color("#b45309")
	if _project_section_hdr != null:
		_project_section_hdr.text = ("ВЕДЕНИЕ ПРОЕКТА · РЕЖИМ: %s" % proj_mode_lbl.to_upper()) if proj_active else "ВЕДЕНИЕ ПРОЕКТА"
		if proj_active:
			_project_section_hdr.add_theme_color_override("font_color", amber_c if proj_agent_mode == "plan" else (green_c if proj_agent_mode == "build" else accent))
		else:
			_project_section_hdr.add_theme_color_override("font_color", pal["text_muted"])
	if _proj_agent_mode_row != null:
		_proj_agent_mode_row.visible = proj_active
	if _btn_proj_mode_auto != null:
		var is_a: bool = proj_agent_mode == "auto"
		_btn_proj_mode_auto.disabled = is_gen
		_btn_proj_mode_auto.text = ("✓ Auto" if is_a else "Auto")
		_style_colored_btn(_btn_proj_mode_auto, "star", accent, is_a)
	if _btn_proj_mode_plan != null:
		var is_p: bool = proj_agent_mode == "plan"
		_btn_proj_mode_plan.disabled = is_gen
		_btn_proj_mode_plan.text = ("✓ Plan" if is_p else "Plan")
		_style_colored_btn(_btn_proj_mode_plan, "file_text", amber_c, is_p)
	if _btn_proj_mode_build != null:
		var is_b: bool = proj_agent_mode == "build"
		_btn_proj_mode_build.disabled = is_gen
		_btn_proj_mode_build.text = ("✓ Build" if is_b else "Build")
		_style_colored_btn(_btn_proj_mode_build, "wrench", green_c, is_b)
	if _btn_project_mode != null:
		_btn_project_mode.disabled = is_gen
		_btn_project_mode.text = ("Проект: %s (Выйти)" % proj_name) if proj_active else "Ведение проекта (/project)"
		_btn_project_mode.tooltip_text = "Выйти из режима «Ведение проекта» и вернуть обычный чат" if proj_active else "Открыть последний проект (или «Проект по умолчанию») с отдельным контекстом и автономной работой с файлами"
		_style_colored_btn(_btn_project_mode, "folder_code", green_c if proj_active else accent, proj_active)
	if _btn_project_select != null:
		_btn_project_select.disabled = is_gen
		_btn_project_select.text = "Сменить папку проекта..." if proj_active else "Выбрать папку проекта..."
		_btn_project_select.tooltip_text = "Открыть окно выбора папки проекта (/project_select)"
		_style_neutral_btn(_btn_project_select, "folder_open")
	if _btn_project_merge_agents != null:
		_btn_project_merge_agents.visible = proj_active
		_btn_project_merge_agents.disabled = is_gen
		_btn_project_merge_agents.tooltip_text = "Запустить агента для аккуратного объединения AGENTS.md проекта со стандартным шаблоном (/project_agents merge)"
		_style_neutral_btn(_btn_project_merge_agents, "refresh")

	var mcp_list_v: Variant = state.get("mcp_servers", [])
	var mcp_list: Array = mcp_list_v if mcp_list_v is Array else []
	var has_mcp: bool = not mcp_list.is_empty()
	var mcp_global_on: bool = bool(state.get("mcp_global_enabled", true))
	if _mcp_section_hdr != null:
		_mcp_section_hdr.visible = has_mcp
	if _btn_mcp_global != null:
		_btn_mcp_global.visible = has_mcp
		if has_mcp:
			var en_cnt: int = 0
			for ms_v in mcp_list:
				if ms_v is Dictionary and bool((ms_v as Dictionary).get("enabled", false)):
					en_cnt += 1
			_btn_mcp_global.disabled = is_gen
			_btn_mcp_global.text = ("MCP-серверы: Вкл (%d из %d)" % [en_cnt, mcp_list.size()]) if mcp_global_on else ("MCP-серверы: Все отключены (нажмите для включения)")
			_btn_mcp_global.tooltip_text = "Быстро отключить/включить все MCP-серверы без удаления настроек, чтобы не засорять контекст"
			_style_colored_btn(_btn_mcp_global, "globe", green_c if en_cnt > 0 else accent, mcp_global_on)
	if _mcp_servers_grid != null:
		for ch in _mcp_servers_grid.get_children():
			_mcp_servers_grid.remove_child(ch)
			ch.queue_free()
		_mcp_servers_grid.visible = has_mcp
		if has_mcp:
			var btn_fs_m: int = maxi(12, ThemeManager.last_font_size - 2)
			for ms_v in mcp_list:
				if not (ms_v is Dictionary):
					continue
				var ms: Dictionary = ms_v as Dictionary
				var sid: String = str(ms.get("id", ""))
				var sname: String = str(ms.get("name", "MCP"))
				var sen: bool = bool(ms.get("enabled", false))
				var s_tools: int = int(ms.get("tools_count", 0))
				var sb_btn: Button = _make_item_btn(
					("%s %s%s" % ["✓" if sen else "○", sname, (" (%d)" % s_tools) if s_tools > 0 else ""]),
					func(): toggle_mcp_server.emit(sid)
				)
				sb_btn.disabled = is_gen
				sb_btn.add_theme_font_size_override("font_size", btn_fs_m)
				sb_btn.tooltip_text = "Включить или отключить MCP «%s» (состояние сохраняется между сессиями)" % sname
				_style_colored_btn(sb_btn, "context_on" if sen else "context_off", green_c if mcp_global_on else pal["text_muted"], sen and mcp_global_on)
				_mcp_servers_grid.add_child(sb_btn)
	if _btn_sess_export != null:
		_btn_sess_export.disabled = is_gen
	if _btn_sess_import != null:
		_btn_sess_import.disabled = is_gen
	if _btn_sess_clear != null:
		_btn_sess_clear.disabled = is_gen
		_style_colored_btn(_btn_sess_clear, "trash", red_c, true)
	if _btn_sess_sandbox != null:
		var has_sb: bool = bool(state.get("has_last_sandbox_state", false))
		_btn_sess_sandbox.visible = has_sb
		_btn_sess_sandbox.disabled = is_gen
		if has_sb:
			var sb_t: String = str(state.get("last_sandbox_title", "")).strip_edges()
			if sb_t.length() > 30:
				sb_t = sb_t.substr(0, 28) + "…"
			_btn_sess_sandbox.text = ("🕹️ Песочница: " + sb_t) if sb_t != "" else "🕹️ Вернуться в песочницу"
			_style_colored_btn(_btn_sess_sandbox, "play", accent, true)
	if is_open:
		call_deferred("_position_panel")

func toggle_above(anchor: Control, state: Dictionary) -> void:
	if is_open:
		close()
		return
	if _last_closed_ms > 0 and (Time.get_ticks_msec() - _last_closed_ms) < 280:
		return
	open_above(anchor, state)

func open_above(anchor: Control, state: Dictionary) -> void:
	_anchor_control = anchor
	apply_theme()
	sync_state(state)
	visible = true
	is_open = true
	_position_panel()
	call_deferred("_position_panel")
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	_panel.modulate.a = 0.0
	_anim_tween = create_tween()
	_anim_tween.tween_property(_panel, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _position_panel() -> void:
	if not is_open or _panel == null:
		return
	var vp: Rect2 = get_viewport_rect()
	position = Vector2.ZERO
	size = vp.size
	if _backdrop != null:
		_backdrop.position = Vector2.ZERO
		_backdrop.size = vp.size
	var margin_x: float = 10.0
	var anchor_rect: Rect2 = _anchor_control.get_global_rect() if (_anchor_control != null and is_instance_valid(_anchor_control)) else Rect2(margin_x, vp.size.y - 120.0, vp.size.x - margin_x * 2.0, 32.0)
	var target_w: float = clampf(anchor_rect.size.x, minf(320.0, vp.size.x - margin_x * 2.0), minf(680.0, vp.size.x - margin_x * 2.0))
	var narrow: bool = target_w < 420.0
	for ch in _vbox.get_children():
		if ch is GridContainer:
			(ch as GridContainer).columns = 1 if narrow else 2
	_panel.size.x = target_w
	_vbox.custom_minimum_size.x = maxf(200.0, target_w - 28.0)
	var content_h: float = _vbox.get_combined_minimum_size().y + 24.0
	var max_h: float = maxf(180.0, minf(vp.size.y * 0.65, anchor_rect.position.y - 16.0))
	var final_h: float = minf(content_h, max_h)
	_panel.size = Vector2(target_w, final_h)
	var px: float = clampf(anchor_rect.position.x, margin_x, maxf(margin_x, vp.size.x - target_w - margin_x))
	var py: float = maxf(12.0, anchor_rect.position.y - final_h - 6.0)
	_panel.position = Vector2(px, py)

func _input(ev: InputEvent) -> void:
	if not is_open:
		return
	if ev is InputEventKey and ev.pressed and (ev as InputEventKey).keycode == KEY_ESCAPE:
		close()
		var vp_k: Viewport = get_viewport()
		if vp_k != null:
			vp_k.set_input_as_handled()
		return
	if CommonStyle.is_press_event(ev):
		var m_pos: Vector2 = CommonStyle.get_event_global_pos(ev)
		var inside_panel: bool = _panel != null and is_instance_valid(_panel) and _panel.get_global_rect().has_point(m_pos)
		if not inside_panel:
			close()
			var vp_p: Viewport = get_viewport()
			if vp_p != null:
				vp_p.set_input_as_handled()

func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	_last_closed_ms = Time.get_ticks_msec()
	closed.emit()

class_name SlashCommandsModal
extends Control

signal modal_closed
signal run_command_requested(cmd_name: String)

var slash_manager: SlashCommandManager = null
var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _scroll: ScrollContainer = null
var _content_vbox: VBoxContainer = null
var _is_opening: bool = false

var _editing_id: String = ""
var _name_input: LineEdit = null
var _desc_input: LineEdit = null
var _script_edit: CodeEdit = null
var _terminal_chk: CheckBox = null
var _terminal_hint_lbl: Label = null
var _timeout_row: HBoxContainer = null
var _timeout_spin: SpinBox = null
var _workdir_input: LineEdit = null
var _error_lbl: Label = null
var _save_btn: Button = null
var _cancel_edit_btn: Button = null
var _builtin_expanded: bool = false

func _init() -> void:
	visible = false
	z_index = 120
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func setup(manager: SlashCommandManager) -> void:
	slash_manager = manager
	_build_shell()

func _build_shell() -> void:
	for c in get_children():
		c.queue_free()

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = ModalsStyle.get_dim_color()
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(func(ev: InputEvent):
		if CommonStyle.is_press_event(ev):
			close_modal()
	)
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.clip_contents = true
	add_child(_panel)

func open_modal() -> void:
	if slash_manager == null:
		return
	_editing_id = ""
	_is_opening = true
	visible = true
	_apply_modal_frame()
	_rebuild_content()
	if _backdrop != null and is_instance_valid(_backdrop):
		_backdrop.color = ModalsStyle.get_dim_color()
	if _panel != null and is_instance_valid(_panel):
		CommonStyle.animate_popup_open(_panel)
	call_deferred("_run_deferred_content_fit")

func close_modal() -> void:
	if not visible:
		return
	_is_opening = false
	if _panel != null and is_instance_valid(_panel):
		CommonStyle.animate_popup_close(_panel, func():
			visible = false
			modal_closed.emit()
		)
	else:
		visible = false
		modal_closed.emit()

func apply_theme() -> void:
	if _backdrop != null and is_instance_valid(_backdrop):
		_backdrop.color = ModalsStyle.get_dim_color()
	if visible:
		_apply_modal_frame()
		_rebuild_content()

func reposition() -> void:
	if visible:
		_apply_modal_frame()

func _run_deferred_content_fit() -> void:
	if not visible or not is_instance_valid(self):
		return
	await get_tree().process_frame
	if not visible or not is_instance_valid(self):
		return
	_apply_modal_frame()
	_is_opening = false

func _apply_modal_frame() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	var vp: Vector2 = get_viewport_rect().size
	var kb_h: float = CommonStyle.get_virtual_keyboard_height_ui(self)
	var top_safe: float = float(CommonStyle.get_top_safe_inset_ui(self))
	var usable_h: float = maxf(240.0, vp.y - kb_h - top_safe)
	var w: float = ModalsStyle.compute_modal_width(vp.x)
	var max_h: float = ModalsStyle.compute_modal_max_height(usable_h, kb_h)
	var is_narrow: bool = vp.x < 680.0
	_panel.add_theme_stylebox_override("panel", ModalsStyle.create_modal_card_style(is_narrow))
	_panel.anchor_left = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 0.0
	var h: float = max_h
	if _content_vbox != null and is_instance_valid(_content_vbox) and not _is_opening:
		var content_h: float = _content_vbox.get_combined_minimum_size().y + 36.0
		if content_h > 200.0 and content_h < max_h:
			h = maxf(320.0, content_h)
	var px: float = roundf(maxf(0.0, (vp.x - w) * 0.5))
	var py: float = roundf(top_safe + maxf(0.0, (usable_h - h) * 0.5))
	_panel.position = Vector2(px, py)
	_panel.size = Vector2(roundf(w), roundf(h))
	_panel.pivot_offset = _panel.size * 0.5

func _create_shell_highlighter() -> CodeHighlighter:
	var hl: CodeHighlighter = CodeHighlighter.new()
	var dark: bool = ThemeManager.is_dark()
	var pal: Dictionary = ThemeManager.get_palette()
	hl.number_color = Color("#f59e0b") if dark else Color("#b45309")
	hl.symbol_color = Color("#94a3b8") if dark else Color("#475569")
	hl.function_color = Color("#38bdf8") if dark else Color("#0284c7")
	hl.member_variable_color = Color("#c084fc") if dark else Color("#7e22ce")

	var kw_col: Color = Color("#c084fc") if dark else Color("#7c3aed")
	var cmd_col: Color = Color("#34d399") if dark else Color("#047857")
	var str_col: Color = Color("#fbbf24") if dark else Color("#b45309")
	var comment_col: Color = Color("#64748b") if dark else Color("#6b7280")
	var var_col: Color = Color("#fb7185") if dark else Color("#be123c")

	if SlashCommandManager.get_os_shell_family() == "powershell":
		var ps_keywords: Array = [
			"function", "param", "if", "else", "elseif", "switch", "for", "foreach",
			"while", "do", "try", "catch", "finally", "return", "exit", "break",
			"continue", "throw", "filter", "begin", "process", "end", "in", "class",
			"enum", "using", "true", "false", "null",
		]
		for kw in ps_keywords:
			hl.add_keyword_color(kw, kw_col)
		var ps_cmds: Array = [
			"Start-Process", "Stop-Process", "Get-Process", "Write-Host", "Write-Output",
			"Write-Error", "Write-Warning", "Get-Content", "Set-Content", "Add-Content",
			"Test-Path", "Invoke-RestMethod", "Invoke-WebRequest", "Set-Location",
			"Get-ChildItem", "New-Item", "Remove-Item", "Copy-Item", "Move-Item",
			"Select-Object", "Where-Object", "ForEach-Object", "Out-String", "Out-Null",
			"cd", "ls", "dir", "echo", "cls", "curl", "irm", "iwr", "ii", "git", "python", "node", "npm",
		]
		for cm in ps_cmds:
			hl.add_keyword_color(cm, cmd_col)
		var ps_vars: Array = ["PROFILE", "env", "args", "LASTEXITCODE", "ErrorActionPreference", "PSVersionTable", "PWD", "HOME"]
		for pv in ps_vars:
			hl.add_keyword_color(pv, var_col)
		hl.add_color_region("<#", "#>", comment_col, false)
		hl.add_color_region("#", "", comment_col, true)
		hl.add_color_region("\"", "\"", str_col, false)
		hl.add_color_region("'", "'", str_col, false)
	else:
		var sh_keywords: Array = [
			"if", "then", "else", "elif", "fi", "for", "in", "do", "done", "while",
			"until", "case", "esac", "function", "return", "exit", "local", "export",
			"source", "alias", "unset", "readonly", "declare", "shift", "trap",
			"break", "continue", "select", "true", "false",
		]
		for kw in sh_keywords:
			hl.add_keyword_color(kw, kw_col)
		var sh_cmds: Array = [
			"echo", "printf", "cd", "pwd", "ls", "cat", "grep", "awk", "sed", "curl",
			"wget", "git", "docker", "systemctl", "nohup", "kill", "pkill", "pgrep",
			"ps", "ss", "lsof", "mkdir", "rm", "cp", "mv", "chmod", "chown", "sudo",
			"env", "which", "python3", "python", "node", "npm", "npx", "open", "xdg-open",
		]
		for cm in sh_cmds:
			hl.add_keyword_color(cm, cmd_col)
		var sh_vars: Array = ["HOME", "PATH", "USER", "SHELL", "PWD", "MWAI_ARGS"]
		for sv in sh_vars:
			hl.add_keyword_color(sv, var_col)
		hl.add_color_region("#", "", comment_col, true)
		hl.add_color_region("\"", "\"", str_col, false)
		hl.add_color_region("'", "'", str_col, false)
		hl.add_color_region("`", "`", Color(pal["accent"]), false)
	return hl

func _style_line_edit(le: LineEdit) -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	le.add_theme_stylebox_override("normal", CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 8, 8, 4))
	le.add_theme_stylebox_override("focus", CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["accent"], 1, 8, 8, 4))
	le.add_theme_color_override("font_color", pal["text"])
	le.add_theme_color_override("font_placeholder_color", pal["text_muted"])

func _make_card(parent: VBoxContainer, title_text: String) -> VBoxContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 10, 12, 10))
	parent.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	if title_text != "":
		var lbl: Label = Label.new()
		lbl.text = title_text
		lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(0, 14))
		lbl.add_theme_color_override("font_color", pal["text"])
		vb.add_child(lbl)
	return vb

func _rebuild_content() -> void:
	if _panel == null or not is_instance_valid(_panel) or slash_manager == null:
		return
	var prev_scroll: int = _scroll.scroll_vertical if (_scroll != null and is_instance_valid(_scroll)) else 0
	for c in _panel.get_children():
		c.queue_free()

	var pal: Dictionary = ThemeManager.get_palette()
	var main_f: int = CommonStyle.ui_font_size(-1, 13)
	var small_f: int = CommonStyle.caption_font_size()
	var tiny_f: int = CommonStyle.ui_font_size(-3, 11)
	var is_desktop: bool = SlashCommandManager.is_desktop_shell_supported()
	var shell_info: Dictionary = slash_manager.detect_default_shell()

	var outer_v: VBoxContainer = VBoxContainer.new()
	outer_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_v.add_theme_constant_override("separation", 10)
	_panel.add_child(outer_v)

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", 8)
	outer_v.add_child(hdr)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 2)
	hdr.add_child(title_v)

	var title_lbl: Label = Label.new()
	title_lbl.text = "⌨️ Слэш-команды (/)"
	title_lbl.add_theme_font_size_override("font_size", CommonStyle.heading_font_size())
	title_lbl.add_theme_color_override("font_color", pal["text"])
	title_v.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	if is_desktop:
		sub_lbl.text = "Оболочка: %s · профиль %s подгружается автоматически" % [str(shell_info.get("label", "Shell")), str(shell_info.get("profile_hint", ""))]
	else:
		sub_lbl.text = "Встроенные команды чата (пользовательские shell-команды доступны только в ПК-версии)"
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", tiny_f)
	sub_lbl.add_theme_color_override("font_color", pal["text_muted"])
	title_v.add_child(sub_lbl)

	var close_btn: Button = Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(34, 34)
	close_btn.tooltip_text = "Закрыть"
	CommonStyle.apply_accent_button_style(close_btn, false, 8, 8, 4)
	close_btn.pressed.connect(close_modal)
	hdr.add_child(close_btn)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_v.add_child(_scroll)

	_content_vbox = VBoxContainer.new()
	_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_theme_constant_override("separation", 12)
	_scroll.add_child(_content_vbox)

	if is_desktop:
		_build_desktop_hint_banner(_content_vbox, shell_info, small_f, tiny_f)
		_build_editor_card(_content_vbox, shell_info, main_f, small_f, tiny_f)
		_build_custom_list_card(_content_vbox, main_f, small_f, tiny_f)
	else:
		var mob_card: VBoxContainer = _make_card(_content_vbox, "💻 Пользовательские shell-команды")
		var mob_lbl: Label = Label.new()
		mob_lbl.text = "Выполнение пользовательских команд оболочки (PowerShell / Bash) доступно только в настольной версии для Windows, Linux и macOS. На мобильных устройствах работают все встроенные команды ниже — просто введите / в поле чата."
		mob_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mob_lbl.add_theme_font_size_override("font_size", small_f)
		mob_lbl.add_theme_color_override("font_color", pal["text_muted"])
		mob_card.add_child(mob_lbl)

	_build_builtin_list_card(_content_vbox, small_f, tiny_f)

	if prev_scroll > 0:
		call_deferred("_restore_scroll_y", prev_scroll)

func _restore_scroll_y(y_pos: int) -> void:
	if _scroll != null and is_instance_valid(_scroll):
		_scroll.scroll_vertical = maxi(0, y_pos)

func _build_desktop_hint_banner(parent: VBoxContainer, shell_info: Dictionary, small_f: int, tiny_f: int) -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var acc: Color = pal["accent"]
	var banner: PanelContainer = PanelContainer.new()
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(Color(acc.r, acc.g, acc.b, 0.09 if ThemeManager.is_dark() else 0.06), Color(acc.r, acc.g, acc.b, 0.35), 1, 10, 12, 10))
	parent.add_child(banner)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	banner.add_child(vb)

	var h_lbl: Label = Label.new()
	h_lbl.text = "💡 Как работают пользовательские shell-команды (только ПК)"
	h_lbl.add_theme_font_size_override("font_size", small_f)
	h_lbl.add_theme_color_override("font_color", pal["text"])
	vb.add_child(h_lbl)

	var prof_hint: String = str(shell_info.get("profile_hint", "$PROFILE"))
	var body: Label = Label.new()
	body.text = "• Можно писать как вызов функции/алиаса из профиля %s (подгружается автоматически), так и полноценный многострочный скрипт PowerShell / Bash — команды выполняются через временный скрипт и НЕ сохраняются в историю оболочки.\n• Без галочки «Выполнение в терминале» (фон): подходят ТОЛЬКО разовые команды, которые сами завершаются (или запускают процесс в фоне, например Start-Process ... -WindowStyle Hidden). Вывод вернётся прямо в чат. Если команда держит процесс открытым, она будет остановлена по таймауту.\n• С галочкой «Выполнение в терминале»: открывается отдельное видимое окно терминала и остаётся открытым — подходит для серверов с логами и долгих интерактивных команд.\n• Аргументы после команды (/cmd arg1) доступны в переменной окружения MWAI_ARGS и через {{args}}." % prof_hint
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", tiny_f)
	body.add_theme_color_override("font_color", pal["text_muted"])
	vb.add_child(body)

func _build_editor_card(parent: VBoxContainer, shell_info: Dictionary, main_f: int, small_f: int, tiny_f: int) -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var is_edit: bool = _editing_id != ""
	var editing_data: Dictionary = {}
	if is_edit:
		for c in slash_manager.custom_commands:
			if c is Dictionary and str((c as Dictionary).get("id", "")) == _editing_id:
				editing_data = c as Dictionary
				break

	var card_title: String = "✏️ Редактирование команды /%s" % str(editing_data.get("name", "")) if is_edit else "➕ Новая пользовательская команда"
	var vb: VBoxContainer = _make_card(parent, card_title)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_theme_constant_override("separation", 8)
	vb.add_child(top_row)

	var slash_lbl: Label = Label.new()
	slash_lbl.text = "/"
	slash_lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(2, 14))
	slash_lbl.add_theme_color_override("font_color", pal["accent"])
	top_row.add_child(slash_lbl)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "имя (напр. llama)"
	_name_input.text = str(editing_data.get("name", ""))
	_name_input.custom_minimum_size = Vector2(150, 34)
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.size_flags_stretch_ratio = 0.38
	_style_line_edit(_name_input)
	top_row.add_child(_name_input)

	_desc_input = LineEdit.new()
	_desc_input.placeholder_text = "Краткое описание для подсказки в чате"
	_desc_input.text = str(editing_data.get("description", ""))
	_desc_input.custom_minimum_size = Vector2(180, 34)
	_desc_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desc_input.size_flags_stretch_ratio = 0.62
	_style_line_edit(_desc_input)
	top_row.add_child(_desc_input)

	# Script label + syntax badge
	var sc_hdr: HBoxContainer = HBoxContainer.new()
	sc_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(sc_hdr)

	var sc_lbl: Label = Label.new()
	sc_lbl.text = "Команда или скрипт оболочки:"
	sc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_lbl.add_theme_font_size_override("font_size", small_f)
	sc_lbl.add_theme_color_override("font_color", pal["text_muted"])
	sc_hdr.add_child(sc_lbl)

	var syn_lbl: Label = Label.new()
	syn_lbl.text = "🎨 Подсветка: %s" % ("PowerShell" if SlashCommandManager.get_os_shell_family() == "powershell" else "Bash / Zsh")
	syn_lbl.add_theme_font_size_override("font_size", tiny_f)
	syn_lbl.add_theme_color_override("font_color", pal["accent"])
	sc_hdr.add_child(syn_lbl)

	_script_edit = CodeEdit.new()
	_script_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_script_edit.custom_minimum_size = Vector2(0, 112)
	_script_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_script_edit.gutters_draw_line_numbers = true
	_script_edit.auto_brace_completion_enabled = true
	_script_edit.highlight_current_line = true
	_script_edit.syntax_highlighter = _create_shell_highlighter()
	_script_edit.add_theme_font_size_override("font_size", main_f)
	_script_edit.add_theme_color_override("font_color", pal["text"])
	_script_edit.add_theme_color_override("caret_color", pal["accent"])
	_script_edit.add_theme_color_override("background_color", pal["bg_subtle"])
	_script_edit.add_theme_stylebox_override("normal", CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 8, 8, 6))
	_script_edit.add_theme_stylebox_override("focus", CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["accent"], 1, 8, 8, 6))
	if SlashCommandManager.get_os_shell_family() == "powershell":
		_script_edit.placeholder_text = "# Пример (вызов функции из $PROFILE или скрипт PowerShell):\nllama-bg"
	else:
		_script_edit.placeholder_text = "# Пример (вызов функции из %s или скрипт Bash):\nmy-service-bg" % str(shell_info.get("profile_hint", "~/.bashrc"))
	_script_edit.text = str(editing_data.get("script", ""))
	vb.add_child(_script_edit)

	# Mode checkbox + timeout + workdir
	var opt_row: HBoxContainer = HBoxContainer.new()
	opt_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_row.add_theme_constant_override("separation", 12)
	vb.add_child(opt_row)

	_terminal_chk = CheckBox.new()
	_terminal_chk.text = "🖥️ Выполнение в терминале (открывать видимое окно)"
	_terminal_chk.button_pressed = bool(editing_data.get("run_in_terminal", false))
	_terminal_chk.add_theme_font_size_override("font_size", small_f)
	_terminal_chk.add_theme_color_override("font_color", pal["text"])
	_terminal_chk.toggled.connect(_on_terminal_mode_toggled)
	opt_row.add_child(_terminal_chk)

	_timeout_row = HBoxContainer.new()
	_timeout_row.add_theme_constant_override("separation", 6)
	opt_row.add_child(_timeout_row)

	var t_lbl: Label = Label.new()
	t_lbl.text = "⏱️ Таймаут (сек):"
	t_lbl.add_theme_font_size_override("font_size", tiny_f)
	t_lbl.add_theme_color_override("font_color", pal["text_muted"])
	_timeout_row.add_child(t_lbl)

	_timeout_spin = SpinBox.new()
	_timeout_spin.min_value = SlashCommandManager.MIN_TIMEOUT_SEC
	_timeout_spin.max_value = SlashCommandManager.MAX_TIMEOUT_SEC
	_timeout_spin.step = 1
	_timeout_spin.value = int(editing_data.get("timeout_sec", SlashCommandManager.DEFAULT_TIMEOUT_SEC))
	_timeout_spin.custom_minimum_size = Vector2(76, 30)
	_timeout_row.add_child(_timeout_spin)

	_terminal_hint_lbl = Label.new()
	_terminal_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_terminal_hint_lbl.add_theme_font_size_override("font_size", tiny_f)
	vb.add_child(_terminal_hint_lbl)
	_on_terminal_mode_toggled(_terminal_chk.button_pressed)

	_workdir_input = LineEdit.new()
	_workdir_input.placeholder_text = "Рабочая папка (необязательно, по умолчанию домашняя/текущая)"
	_workdir_input.text = str(editing_data.get("working_dir", ""))
	_workdir_input.custom_minimum_size = Vector2(0, 32)
	_style_line_edit(_workdir_input)
	vb.add_child(_workdir_input)

	_error_lbl = Label.new()
	_error_lbl.visible = false
	_error_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_lbl.add_theme_font_size_override("font_size", small_f)
	_error_lbl.add_theme_color_override("font_color", Color("#f87171"))
	vb.add_child(_error_lbl)

	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.add_theme_constant_override("separation", 8)
	vb.add_child(act_row)

	_save_btn = Button.new()
	_save_btn.text = "💾 Сохранить изменения" if is_edit else "➕ Добавить команду"
	_save_btn.custom_minimum_size = Vector2(180, 36)
	CommonStyle.apply_accent_button_style(_save_btn, true, 8, 12, 4)
	_save_btn.pressed.connect(_on_save_pressed)
	act_row.add_child(_save_btn)

	if is_edit:
		_cancel_edit_btn = Button.new()
		_cancel_edit_btn.text = "Отмена"
		_cancel_edit_btn.custom_minimum_size = Vector2(90, 36)
		CommonStyle.apply_accent_button_style(_cancel_edit_btn, false, 8, 10, 4)
		_cancel_edit_btn.pressed.connect(func():
			_editing_id = ""
			_rebuild_content()
		)
		act_row.add_child(_cancel_edit_btn)

func _on_terminal_mode_toggled(in_term: bool) -> void:
	if _timeout_row != null and is_instance_valid(_timeout_row):
		_timeout_row.visible = not in_term
	if _terminal_hint_lbl == null or not is_instance_valid(_terminal_hint_lbl):
		return
	if in_term:
		_terminal_hint_lbl.text = "🖥️ Режим терминала: откроет отдельное окно терминала и оставит его работать (подходит для долгих процессов и серверов вроде прямого запуска llama-swap)."
		_terminal_hint_lbl.add_theme_color_override("font_color", Color("#f59e0b"))
	else:
		_terminal_hint_lbl.text = "⚡ Фоновый разовый режим: окно терминала не открывается, вывод попадёт в чат. Ограничение: используйте только быстро завершающиеся команды (или запуск в фоне через Start-Process -WindowStyle Hidden), иначе процесс будет прерван по таймауту."
		_terminal_hint_lbl.add_theme_color_override("font_color", Color("#22c55e") if ThemeManager.is_dark() else Color("#15803d"))

func _on_save_pressed() -> void:
	if slash_manager == null or _name_input == null or _script_edit == null:
		return
	var payload: Dictionary = {
		"id": _editing_id,
		"name": _name_input.text,
		"description": _desc_input.text if _desc_input != null else "",
		"script": _script_edit.text,
		"run_in_terminal": _terminal_chk.button_pressed if _terminal_chk != null else false,
		"timeout_sec": int(_timeout_spin.value) if _timeout_spin != null else SlashCommandManager.DEFAULT_TIMEOUT_SEC,
		"working_dir": _workdir_input.text if _workdir_input != null else "",
		"enabled": true,
	}
	var res: Dictionary = slash_manager.upsert_custom_command(payload)
	if not bool(res.get("ok", false)):
		if _error_lbl != null and is_instance_valid(_error_lbl):
			_error_lbl.text = "⚠️ " + str(res.get("message", "Ошибка проверки команды"))
			_error_lbl.visible = true
		return
	_editing_id = ""
	_rebuild_content()
	call_deferred("_apply_modal_frame")

func _build_custom_list_card(parent: VBoxContainer, main_f: int, small_f: int, tiny_f: int) -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var vb: VBoxContainer = _make_card(parent, "💻 Мои shell-команды (%d)" % slash_manager.custom_commands.size())
	if slash_manager.custom_commands.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Пока нет пользовательских команд. Добавьте первую команду выше — она сразу появится в подсказках чата по символу /."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", small_f)
		empty_lbl.add_theme_color_override("font_color", pal["text_muted"])
		vb.add_child(empty_lbl)
		return

	for c in slash_manager.custom_commands:
		if not (c is Dictionary):
			continue
		var d: Dictionary = c as Dictionary
		var cid: String = str(d.get("id", ""))
		var cname: String = str(d.get("name", ""))
		var cdesc: String = str(d.get("description", ""))
		var cscript: String = str(d.get("script", ""))
		var in_term: bool = bool(d.get("run_in_terminal", false))
		var is_en: bool = bool(d.get("enabled", true))

		var row_panel: PanelContainer = PanelContainer.new()
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_panel.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 8, 10, 8))
		vb.add_child(row_panel)

		var row_h: HBoxContainer = HBoxContainer.new()
		row_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_h.add_theme_constant_override("separation", 8)
		row_panel.add_child(row_h)

		var en_chk: CheckBox = CheckBox.new()
		en_chk.button_pressed = is_en
		en_chk.tooltip_text = "Включить или отключить команду"
		en_chk.toggled.connect(func(v: bool):
			slash_manager.toggle_custom_command(cid, v)
		)
		row_h.add_child(en_chk)

		var info_v: VBoxContainer = VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 2)
		row_h.add_child(info_v)

		var top_line: HBoxContainer = HBoxContainer.new()
		top_line.add_theme_constant_override("separation", 8)
		info_v.add_child(top_line)

		var name_lbl: Label = Label.new()
		name_lbl.text = "/%s" % cname
		name_lbl.add_theme_font_size_override("font_size", main_f)
		name_lbl.add_theme_color_override("font_color", Color("#f59e0b") if in_term else Color("#22c55e"))
		top_line.add_child(name_lbl)

		var badge_lbl: Label = Label.new()
		badge_lbl.text = "🖥️ В терминале" if in_term else "⚡ В фоне (%dс)" % int(d.get("timeout_sec", SlashCommandManager.DEFAULT_TIMEOUT_SEC))
		badge_lbl.add_theme_font_size_override("font_size", tiny_f)
		badge_lbl.add_theme_color_override("font_color", pal["text_muted"])
		top_line.add_child(badge_lbl)

		var desc_lbl: Label = Label.new()
		var preview: String = cscript.replace("\n", " ; ")
		if preview.length() > 86:
			preview = preview.substr(0, 83) + "..."
		desc_lbl.text = "%s · %s" % [cdesc, preview] if cdesc != preview else preview
		desc_lbl.clip_text = true
		desc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		desc_lbl.add_theme_font_size_override("font_size", tiny_f)
		desc_lbl.add_theme_color_override("font_color", pal["text_muted"])
		info_v.add_child(desc_lbl)

		var run_btn: Button = Button.new()
		run_btn.text = "▶"
		run_btn.tooltip_text = "Запустить /%s прямо сейчас" % cname
		run_btn.custom_minimum_size = Vector2(34, 32)
		CommonStyle.apply_accent_button_style(run_btn, false, 7, 6, 2)
		run_btn.pressed.connect(func():
			close_modal()
			run_command_requested.emit(cname)
		)
		row_h.add_child(run_btn)

		var edit_btn: Button = Button.new()
		edit_btn.text = "✏️"
		edit_btn.tooltip_text = "Редактировать"
		edit_btn.custom_minimum_size = Vector2(34, 32)
		CommonStyle.apply_accent_button_style(edit_btn, false, 7, 6, 2)
		edit_btn.pressed.connect(func():
			_editing_id = cid
			_rebuild_content()
			if _scroll != null and is_instance_valid(_scroll):
				_scroll.scroll_vertical = 0
		)
		row_h.add_child(edit_btn)

		var del_btn: Button = Button.new()
		del_btn.text = "🗑️"
		del_btn.tooltip_text = "Удалить команду"
		del_btn.custom_minimum_size = Vector2(34, 32)
		CommonStyle.apply_accent_button_style(del_btn, false, 7, 6, 2)
		del_btn.pressed.connect(func():
			if _editing_id == cid:
				_editing_id = ""
			slash_manager.delete_custom_command(cid)
			_rebuild_content()
		)
		row_h.add_child(del_btn)

func _build_builtin_list_card(parent: VBoxContainer, small_f: int, tiny_f: int) -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var builtins: Array = slash_manager.get_builtin_commands()
	var vb: VBoxContainer = _make_card(parent, "")

	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(hdr_row)

	var lbl: Label = Label.new()
	lbl.text = "🔒 Встроенные команды (%d, неудаляемые)" % builtins.size()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(0, 14))
	lbl.add_theme_color_override("font_color", pal["text"])
	hdr_row.add_child(lbl)

	var is_desktop: bool = SlashCommandManager.is_desktop_shell_supported()
	var show_all: bool = _builtin_expanded or not is_desktop
	if is_desktop:
		var tog_btn: Button = Button.new()
		tog_btn.text = "Свернуть ▲" if show_all else "Показать все ▼"
		tog_btn.custom_minimum_size = Vector2(124, 30)
		CommonStyle.apply_accent_button_style(tog_btn, false, 7, 8, 2)
		tog_btn.pressed.connect(func():
			_builtin_expanded = not _builtin_expanded
			_rebuild_content()
		)
		hdr_row.add_child(tog_btn)

	if not show_all:
		var summary_lbl: Label = Label.new()
		summary_lbl.text = "/help · /compact · /clear · /status · /context · /model · /think · /fast · /nocontext · /temp · /search · /providers · /mcp · /settings · /find · /copy · /export · /import · /theme · /chat · /game · /sandbox · /stop · /quit"
		summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary_lbl.add_theme_font_size_override("font_size", tiny_f)
		summary_lbl.add_theme_color_override("font_color", pal["text_muted"])
		vb.add_child(summary_lbl)
		return

	for b in builtins:
		var d: Dictionary = b as Dictionary
		var row: HBoxContainer = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 8)
		vb.add_child(row)

		var nm: Label = Label.new()
		var arg_h: String = str(d.get("arg_hint", ""))
		nm.text = "%s /%s%s" % [str(d.get("icon", "⚡")), str(d.get("name", "")), (" " + arg_h) if arg_h != "" else ""]
		nm.custom_minimum_size = Vector2(165, 0)
		nm.add_theme_font_size_override("font_size", small_f)
		nm.add_theme_color_override("font_color", pal["accent"])
		row.add_child(nm)

		var desc: Label = Label.new()
		desc.text = str(d.get("description", ""))
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", tiny_f)
		desc.add_theme_color_override("font_color", pal["text_muted"])
		row.add_child(desc)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			close_modal()
			get_viewport().set_input_as_handled()

class_name SandboxManager
extends Node

var parent_control: Control
var ui: Dictionary
var api: ApiClient

var is_active: bool = false
var is_generating_game: bool = false
var is_game_focused: bool = false
var current_code: String = ""
var current_game_title: String = "Мини-игра"
var current_game_instance: Control = null
var _active_tab: String = "game"
var has_ever_launched: bool = false
var last_generation_ok: bool = false
var last_saved_state: Dictionary = {}

var conversation_history: Array = []
var auto_repair_attempts: int = 0
const MAX_AUTO_REPAIRS: int = 5

var sandbox_panel: PanelContainer
var title_label: Label
var focus_hint_label: Label
var game_mount_frame: PanelContainer
var game_mount: Control
var chat_scroll: ScrollContainer
var chat_list: VBoxContainer
var _chat_entries: Array[Dictionary] = []
var _chat_plain_entries: Array[String] = []
var _last_user_chat_card: Control = null
var _pending_no_context: bool = false
var code_view_box: VBoxContainer
var code_header_label: Label
var code_text_edit: CodeEdit
var btn_tab_game: Button
var btn_tab_chat: Button
var btn_tab_code: Button
var btn_save: Button
var btn_copy: Button
var btn_find: Button
var btn_restart: Button
var btn_close: Button
var is_fullscreen: bool = false
var _pause_open: bool = false
var _content_area: Control = null
var _game_stage: Control = null
var _fullscreen_overlay: PanelContainer = null
var _pause_btn: Button = null
var _pause_overlay: Control = null
var _pause_card: PanelContainer = null
var _pause_btn_reset: Button = null
var _pause_btn_fs: Button = null
var _pause_title_lbl: Label = null

signal sandbox_closed
signal state_changed

func setup(p_parent: Control, p_ui: Dictionary, p_api: ApiClient) -> void:
	parent_control = p_parent
	ui = p_ui
	api = p_api

func _ensure_sandbox_ui() -> void:
	if sandbox_panel != null and is_instance_valid(sandbox_panel):
		return
	_build_sandbox_ui()
	apply_theme()

func _build_sandbox_ui() -> void:
	sandbox_panel = PanelContainer.new()
	sandbox_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sandbox_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sandbox_panel.custom_minimum_size = Vector2(0, 0)
	sandbox_panel.clip_contents = true
	sandbox_panel.visible = false

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.custom_minimum_size = Vector2(0, 0)
	main_vbox.add_theme_constant_override("separation", 6)
	sandbox_panel.add_child(main_vbox)

	var top_bar: HFlowContainer = HFlowContainer.new()
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_theme_constant_override("h_separation", 6)
	top_bar.add_theme_constant_override("v_separation", 6)

	title_label = Label.new()
	title_label.text = "🎮 Песочница"
	title_label.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(1, 15))
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.clip_text = true
	title_label.custom_minimum_size = Vector2(120, 32)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_bar.add_child(title_label)

	focus_hint_label = Label.new()
	focus_hint_label.text = "Клик по игре — захват ввода · клик по полю снизу — правки"
	focus_hint_label.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	focus_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	focus_hint_label.clip_text = true
	focus_hint_label.custom_minimum_size = Vector2(140, 32)
	focus_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_bar.add_child(focus_hint_label)

	btn_tab_game = Button.new()
	btn_tab_game.text = "🎮 Игра"
	btn_tab_game.focus_mode = Control.FOCUS_NONE
	btn_tab_game.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn_tab_game.custom_minimum_size = Vector2(0, 34)
	btn_tab_game.pressed.connect(func(): _switch_tab("game"))
	top_bar.add_child(btn_tab_game)

	btn_tab_chat = Button.new()
	btn_tab_chat.text = "💬 Лог"
	btn_tab_chat.focus_mode = Control.FOCUS_NONE
	btn_tab_chat.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn_tab_chat.custom_minimum_size = Vector2(0, 34)
	btn_tab_chat.pressed.connect(func(): _switch_tab("chat"))
	top_bar.add_child(btn_tab_chat)

	btn_tab_code = Button.new()
	btn_tab_code.text = "📜 Код"
	btn_tab_code.focus_mode = Control.FOCUS_NONE
	btn_tab_code.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn_tab_code.custom_minimum_size = Vector2(0, 34)
	btn_tab_code.pressed.connect(func(): _switch_tab("code"))
	top_bar.add_child(btn_tab_code)

	btn_copy = Button.new()
	btn_copy.text = "📋"
	btn_copy.focus_mode = Control.FOCUS_NONE
	btn_copy.tooltip_text = "Скопировать текущий код или лог"
	btn_copy.custom_minimum_size = Vector2(36, 34)
	btn_copy.pressed.connect(copy_current_content)
	top_bar.add_child(btn_copy)

	btn_find = Button.new()
	btn_find.text = "🔍"
	btn_find.focus_mode = Control.FOCUS_NONE
	btn_find.tooltip_text = "Поиск по окну (Ctrl+F)"
	btn_find.custom_minimum_size = Vector2(36, 34)
	btn_find.pressed.connect(func():
		if parent_control != null and parent_control.has_method("open_find_in_page"):
			parent_control.call("open_find_in_page")
	)
	top_bar.add_child(btn_find)

	btn_save = Button.new()
	btn_save.text = "💾"
	btn_save.focus_mode = Control.FOCUS_NONE
	btn_save.tooltip_text = "Сохранить мини-игру в файл"
	btn_save.custom_minimum_size = Vector2(36, 34)
	btn_save.pressed.connect(func(): export_sandbox_game())
	top_bar.add_child(btn_save)

	btn_restart = Button.new()
	btn_restart.text = "🔄"
	btn_restart.focus_mode = Control.FOCUS_NONE
	btn_restart.tooltip_text = "Перезапустить игру"
	btn_restart.custom_minimum_size = Vector2(36, 34)
	btn_restart.pressed.connect(restart_current_game)
	top_bar.add_child(btn_restart)

	btn_close = Button.new()
	btn_close.text = "✕"
	btn_close.focus_mode = Control.FOCUS_NONE
	btn_close.tooltip_text = "Свернуть песочницу (последнее состояние можно вернуть из Настроек)"
	btn_close.custom_minimum_size = Vector2(36, 34)
	btn_close.pressed.connect(close_sandbox)
	top_bar.add_child(btn_close)

	main_vbox.add_child(top_bar)

	var content_area: Control = Control.new()
	content_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_area.custom_minimum_size = Vector2(0, 0)
	content_area.clip_contents = true
	main_vbox.add_child(content_area)
	_content_area = content_area

	game_mount_frame = PanelContainer.new()
	game_mount_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_mount_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	game_mount_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	game_mount_frame.custom_minimum_size = Vector2(0, 0)
	game_mount_frame.clip_contents = true
	content_area.add_child(game_mount_frame)

	_game_stage = Control.new()
	_game_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_game_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_game_stage.custom_minimum_size = Vector2(0, 0)
	_game_stage.clip_contents = true
	game_mount_frame.add_child(_game_stage)

	game_mount = Control.new()
	game_mount.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_mount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	game_mount.size_flags_vertical = Control.SIZE_EXPAND_FILL
	game_mount.custom_minimum_size = Vector2(0, 0)
	game_mount.focus_mode = Control.FOCUS_ALL
	game_mount.clip_contents = true
	game_mount.resized.connect(_fit_game_to_mount)
	_game_stage.add_child(game_mount)

	_build_pause_and_fullscreen_controls()

	chat_scroll = ScrollContainer.new()
	chat_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	chat_scroll.visible = false
	CommonStyle.enable_touch_scroll(chat_scroll)
	content_area.add_child(chat_scroll)

	var chat_margin: MarginContainer = MarginContainer.new()
	chat_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_margin.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	chat_margin.add_theme_constant_override("margin_left", 4)
	chat_margin.add_theme_constant_override("margin_right", 8)
	chat_margin.add_theme_constant_override("margin_top", 4)
	chat_margin.add_theme_constant_override("margin_bottom", 12)
	chat_scroll.add_child(chat_margin)

	chat_list = VBoxContainer.new()
	chat_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_list.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	chat_list.add_theme_constant_override("separation", 10)
	chat_margin.add_child(chat_list)

	code_view_box = VBoxContainer.new()
	code_view_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	code_view_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_view_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	code_view_box.add_theme_constant_override("separation", 6)
	code_view_box.visible = false
	content_area.add_child(code_view_box)

	var code_hdr: HBoxContainer = HBoxContainer.new()
	code_hdr.add_theme_constant_override("separation", 8)
	code_header_label = Label.new()
	code_header_label.text = "GDSCRIPT"
	code_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_hdr.add_child(code_header_label)

	var code_copy_btn: Button = Button.new()
	code_copy_btn.text = "📋 Копировать код"
	code_copy_btn.focus_mode = Control.FOCUS_NONE
	code_copy_btn.custom_minimum_size = Vector2(142, 32)
	code_copy_btn.pressed.connect(func():
		if current_code != "":
			DisplayServer.clipboard_set(current_code)
			code_copy_btn.text = "✓ Скопировано"
			if parent_control != null and parent_control.has_method("show_toast"):
				parent_control.call("show_toast", "📋 Код скопирован в буфер!")
			var tr: SceneTree = get_tree()
			if tr != null:
				await tr.create_timer(1.4).timeout
				if is_instance_valid(code_copy_btn):
					code_copy_btn.text = "📋 Копировать код"
	)
	code_hdr.add_child(code_copy_btn)

	var code_find_btn: Button = Button.new()
	code_find_btn.text = "🔍"
	code_find_btn.focus_mode = Control.FOCUS_NONE
	code_find_btn.tooltip_text = "Поиск по коду (Ctrl+F)"
	code_find_btn.custom_minimum_size = Vector2(36, 32)
	code_find_btn.pressed.connect(func():
		if parent_control != null and parent_control.has_method("open_find_in_page"):
			parent_control.call("open_find_in_page")
	)
	code_hdr.add_child(code_find_btn)
	code_view_box.add_child(code_hdr)

	code_text_edit = CodeEdit.new()
	code_text_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_text_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	code_text_edit.editable = false
	code_text_edit.selecting_enabled = true
	code_text_edit.context_menu_enabled = true
	code_text_edit.gutters_draw_line_numbers = true
	code_text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	code_text_edit.syntax_highlighter = _create_gdscript_highlighter()
	code_view_box.add_child(code_text_edit)

	ui["sandbox_panel"] = sandbox_panel
	if ui.has("narrative_container"):
		ui["narrative_container"].add_child(sandbox_panel)
	elif ui.has("left_vbox"):
		var lv: Node = ui["left_vbox"]
		lv.add_child(sandbox_panel)
		if ui.has("messages_scroll") and ui["messages_scroll"].get_parent() == lv:
			lv.move_child(sandbox_panel, ui["messages_scroll"].get_index() + 1)
		elif ui.has("welcome_scroll") and ui["welcome_scroll"].get_parent() == lv:
			lv.move_child(sandbox_panel, ui["welcome_scroll"].get_index() + 1)
	else:
		parent_control.add_child(sandbox_panel)

	# Блокируем выход фокуса стрелками/Tab за пределы game_mount
	var self_path: NodePath = NodePath(".")
	game_mount.focus_neighbor_left = self_path
	game_mount.focus_neighbor_right = self_path
	game_mount.focus_neighbor_top = self_path
	game_mount.focus_neighbor_bottom = self_path
	game_mount.focus_next = self_path
	game_mount.focus_previous = self_path

func _role_color_for_kind(kind: String) -> String:
	var dark: bool = ThemeManager.is_dark()
	match kind:
		"user":
			return "#38bdf8" if dark else "#1d4ed8"
		"ok":
			return "#2ecc71" if dark else "#15803d"
		"warn":
			return "#fbbf24" if dark else "#b45309"
		"error":
			return "#f87171" if dark else "#b91c1c"
		_:
			return "#94a3b8" if dark else "#475569"

func _style_tab_button(btn: Button, is_selected: bool) -> void:
	if btn == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(1)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	if is_selected:
		var ac: Color = pal["accent"]
		sb.bg_color = Color(ac.r, ac.g, ac.b, 0.16)
		sb.border_color = ac
		btn.add_theme_color_override("font_color", ac)
		btn.add_theme_color_override("font_hover_color", ac)
	else:
		sb.bg_color = pal["bg_subtle"]
		sb.border_color = pal["border"]
		btn.add_theme_color_override("font_color", pal["text_muted"])
		btn.add_theme_color_override("font_hover_color", pal["text"])
	btn.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-1, 13))
	btn.add_theme_stylebox_override("normal", sb)
	var hv: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	hv.bg_color = pal["bg_hover"]
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)

func _update_game_frame_style() -> void:
	if game_mount_frame == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var frame_sb: StyleBoxFlat = StyleBoxFlat.new()
	frame_sb.bg_color = pal["bg_canvas"]
	frame_sb.set_corner_radius_all(12)
	if is_game_focused:
		frame_sb.border_color = pal["accent"]
		frame_sb.set_border_width_all(2)
	else:
		frame_sb.border_color = pal["border"]
		frame_sb.set_border_width_all(1)
	frame_sb.content_margin_left = 2
	frame_sb.content_margin_right = 2
	frame_sb.content_margin_top = 2
	frame_sb.content_margin_bottom = 2
	game_mount_frame.add_theme_stylebox_override("panel", frame_sb)

	if focus_hint_label != null:
		focus_hint_label.visible = (_active_tab == "game" and current_game_instance != null)
		if is_game_focused:
			focus_hint_label.text = "● Ввод в игре (клик снаружи или Esc — выход)"
			focus_hint_label.add_theme_color_override("font_color", pal["accent"])
		else:
			focus_hint_label.text = "Кликните по игре для захвата ввода"
			focus_hint_label.add_theme_color_override("font_color", pal["text_muted"])

func apply_theme() -> void:
	if sandbox_panel == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()

	var sb_style: StyleBoxFlat = StyleBoxFlat.new()
	sb_style.bg_color = pal["bg_panel"]
	sb_style.border_color = pal["border"]
	sb_style.set_border_width_all(1)
	sb_style.set_corner_radius_all(12)
	sb_style.content_margin_left = 10
	sb_style.content_margin_right = 10
	sb_style.content_margin_top = 8
	sb_style.content_margin_bottom = 8
	sandbox_panel.add_theme_stylebox_override("panel", sb_style)

	if title_label != null:
		title_label.add_theme_color_override("font_color", pal["accent"])
		title_label.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(1, 15))
	if focus_hint_label != null:
		focus_hint_label.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	for act_b in [btn_copy, btn_find, btn_save, btn_restart, btn_close]:
		if act_b != null:
			(act_b as Button).add_theme_font_size_override("font_size", CommonStyle.ui_font_size(0, 14))
	if btn_close != null:
		btn_close.add_theme_color_override("font_color", Color("#f87171") if dark else Color("#dc2626"))

	_style_tab_button(btn_tab_game, _active_tab == "game")
	_style_tab_button(btn_tab_chat, _active_tab == "chat")
	_style_tab_button(btn_tab_code, _active_tab == "code")
	_update_game_frame_style()

	if code_header_label != null:
		code_header_label.add_theme_color_override("font_color", pal["text_muted"])
		code_header_label.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())

	if code_text_edit != null:
		code_text_edit.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-1, 13))
		var code_sb: StyleBoxFlat = StyleBoxFlat.new()
		code_sb.bg_color = Color("#0b101b") if dark else Color("#f4f7fb")
		code_sb.border_color = pal["border"]
		code_sb.set_border_width_all(1)
		code_sb.set_corner_radius_all(10)
		code_sb.content_margin_left = 10
		code_sb.content_margin_right = 10
		code_sb.content_margin_top = 8
		code_sb.content_margin_bottom = 8
		code_text_edit.add_theme_stylebox_override("normal", code_sb)
		code_text_edit.add_theme_stylebox_override("read_only", code_sb)
		code_text_edit.add_theme_stylebox_override("focus", code_sb)
		code_text_edit.add_theme_color_override("font_color", pal["text"])
		code_text_edit.add_theme_color_override("font_readonly_color", pal["text"])
		code_text_edit.add_theme_color_override("line_number_color", pal["text_muted"])
		code_text_edit.syntax_highlighter = _create_gdscript_highlighter()

	_style_pause_controls()
	_rebuild_chat_cards()

func set_game_focus(captured: bool) -> void:
	if captured and (not is_active or _active_tab != "game" or current_game_instance == null):
		captured = false
	if is_game_focused == captured:
		_update_game_frame_style()
		return
	is_game_focused = captured

	if ui.has("input_text_edit"):
		var inp: TextEdit = ui["input_text_edit"]
		if is_instance_valid(inp):
			if captured:
				if inp.has_focus():
					inp.release_focus()
				inp.editable = false
				inp.focus_mode = Control.FOCUS_NONE
			else:
				inp.focus_mode = Control.FOCUS_ALL
				inp.editable = true

	if captured and game_mount != null and is_instance_valid(game_mount):
		game_mount.grab_focus()
	elif not captured and game_mount != null and is_instance_valid(game_mount) and game_mount.has_focus():
		game_mount.release_focus()

	_update_game_frame_style()

func _input(event: InputEvent) -> void:
	if not is_active or sandbox_panel == null or (not sandbox_panel.visible and not is_fullscreen):
		return
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		if _pause_open:
			set_pause_menu_open(false)
			get_viewport().set_input_as_handled()
			return
		if is_fullscreen:
			set_fullscreen(false)
			get_viewport().set_input_as_handled()
			return
	if _pause_open:
		return
	if _active_tab != "game" or game_mount_frame == null or not game_mount_frame.visible:
		if is_game_focused:
			set_game_focus(false)
		return
	if _pause_btn != null and _pause_btn.visible:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and _pause_btn.get_global_rect().has_point((event as InputEventMouseButton).global_position):
			return
		if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed and _pause_btn.get_global_rect().has_point((event as InputEventScreenTouch).position):
			return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
			var inside: bool = game_mount_frame.get_global_rect().has_point(mb.global_position)
			if inside:
				set_game_focus(true)
			elif is_game_focused:
				set_game_focus(false)
				if ui.has("input_text_edit"):
					var inp_c: Control = ui["input_text_edit"]
					if is_instance_valid(inp_c) and inp_c.get_global_rect().has_point(mb.global_position):
						inp_c.call_deferred("grab_focus")
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			var inside_touch: bool = game_mount_frame.get_global_rect().has_point(st.position)
			if inside_touch:
				set_game_focus(true)
			elif is_game_focused:
				set_game_focus(false)
				if ui.has("input_text_edit"):
					var inp_t: Control = ui["input_text_edit"]
					if is_instance_valid(inp_t) and inp_t.get_global_rect().has_point(st.position):
						inp_t.call_deferred("grab_focus")
		return

	if is_game_focused and event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			set_game_focus(false)
			get_viewport().set_input_as_handled()
			return
		# Не позволяем внешним кнопкам перехватывать фокус во время игры
		var owner: Control = get_viewport().gui_get_focus_owner()
		if owner != null and owner != game_mount and not game_mount.is_ancestor_of(owner):
			owner.release_focus()
			game_mount.grab_focus()

func _create_gdscript_highlighter() -> CodeHighlighter:
	var hl: CodeHighlighter = CodeHighlighter.new()
	var dark: bool = ThemeManager.is_dark()
	hl.number_color = Color("#fbbf24") if dark else Color("#b45309")
	hl.symbol_color = Color("#94a3b8") if dark else Color("#475569")
	hl.function_color = Color("#38bdf8") if dark else Color("#0369a1")
	hl.member_variable_color = Color("#cbd5e1") if dark else Color("#334155")
	var kw_color: Color = Color("#c084fc") if dark else Color("#7e22ce")
	var keywords: Array[String] = [
		"extends", "class_name", "func", "var", "const", "signal", "enum", "static",
		"if", "elif", "else", "for", "while", "match", "break", "continue", "pass",
		"return", "and", "or", "not", "in", "is", "as", "await", "true", "false", "null", "self", "super"
	]
	for kw in keywords:
		hl.add_keyword_color(kw, kw_color)
	var str_color: Color = Color("#86efac") if dark else Color("#15803d")
	hl.add_color_region("\"", "\"", str_color, false)
	hl.add_color_region("'", "'", str_color, false)
	hl.add_color_region("#", "", Color("#64748b"), true)
	return hl

func _on_sandbox_copied(_txt: String) -> void:
	if parent_control != null and parent_control.has_method("show_toast"):
		parent_control.call("show_toast", "📋 Скопировано в буфер обмена")

func _clear_chat_ui() -> void:
	_chat_entries.clear()
	_chat_plain_entries.clear()
	_last_user_chat_card = null
	if chat_list != null:
		for ch in chat_list.get_children():
			ch.queue_free()

func _rebuild_chat_cards() -> void:
	if chat_list == null:
		return
	for ch in chat_list.get_children():
		ch.queue_free()
	_last_user_chat_card = null
	for entry in _chat_entries:
		_render_single_chat_card(
			str(entry.get("role_label", "")),
			str(entry.get("raw_text", "")),
			str(entry.get("kind", "info")),
			bool(entry.get("is_user", false)),
			str(entry.get("meta_line", ""))
		)

func _smart_scroll_chat() -> void:
	if chat_scroll == null or not is_instance_valid(chat_scroll):
		return
	NarrativeManager.smart_scroll_container(chat_scroll, _last_user_chat_card)
	call_deferred("_smart_scroll_chat_delayed")

func _smart_scroll_chat_delayed() -> void:
	if chat_scroll == null or not is_instance_valid(chat_scroll) or not chat_scroll.is_visible_in_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.create_timer(0.14).timeout
	if chat_scroll != null and is_instance_valid(chat_scroll) and chat_scroll.is_visible_in_tree():
		NarrativeManager._apply_smart_scroll(chat_scroll, _last_user_chat_card)

func _set_code_display(code_str: String) -> void:
	if code_text_edit != null:
		code_text_edit.text = code_str
	if code_header_label != null:
		var line_cnt: int = code_str.split("\n").size() if code_str != "" else 0
		code_header_label.text = "GDSCRIPT · %d строк" % line_cnt

func _render_single_chat_card(role_label: String, raw_text: String, kind: String, is_user: bool, meta_line: String) -> void:
	if chat_list == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var font_sz: int = CommonStyle.ui_font_size(0, 15)
	var role_hex: String = _role_color_for_kind(kind)

	var wrap: MarginContainer = MarginContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("margin_left", 36 if is_user else 0)
	wrap.add_theme_constant_override("margin_right", 0 if is_user else 14)

	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", NarrativeManager._make_message_card_style(is_user))
	wrap.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	var role_rtl: RichTextLabel = NarrativeManager._make_rich_label("[color=%s][b]%s[/b][/color]" % [role_hex, CommonStyle.escape_bbcode(role_label)], maxi(12, font_sz - 1))
	hdr_row.add_child(role_rtl)
	hdr_row.add_child(NarrativeManager._create_copy_icon_button(raw_text, _on_sandbox_copied))
	vbox.add_child(hdr_row)

	var is_scroll_anchor: bool = is_user or (role_label != "ИИ-разработчик")
	if is_user:
		vbox.add_child(NarrativeManager._make_rich_label(CommonStyle.linkify_user_bbcode(raw_text), font_sz))
	else:
		var segments: Array[Dictionary] = NarrativeManager._split_markdown_segments(raw_text)
		for seg in segments:
			if str(seg.get("type", "prose")) == "code":
				vbox.add_child(NarrativeManager._create_code_block_panel(str(seg.get("content", "")), str(seg.get("lang", "")), font_sz, _on_sandbox_copied))
			else:
				var prose_s: String = str(seg.get("content", "")).strip_edges()
				if prose_s != "":
					vbox.add_child(NarrativeManager._make_rich_label(CommonStyle.markdown_to_bbcode(prose_s, font_sz), font_sz))
	if is_scroll_anchor:
		_last_user_chat_card = wrap

	if meta_line != "":
		var m_lbl: Label = Label.new()
		m_lbl.text = meta_line
		m_lbl.add_theme_color_override("font_color", pal["text_muted"])
		m_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		vbox.add_child(m_lbl)

	chat_list.add_child(wrap)

func _append_chat_card(role_label: String, raw_text: String, kind: String = "info", is_user: bool = false, meta_line: String = "") -> void:
	_chat_entries.append({
		"role_label": role_label,
		"raw_text": raw_text,
		"kind": kind,
		"is_user": is_user,
		"meta_line": meta_line
	})
	_chat_plain_entries.append((role_label + ": " if role_label != "" else "") + raw_text)
	_render_single_chat_card(role_label, raw_text, kind, is_user, meta_line)
	_smart_scroll_chat()

func _switch_tab(tab: String) -> void:
	_active_tab = tab
	if tab != "game":
		set_game_focus(false)
	game_mount_frame.visible = (tab == "game")
	chat_scroll.visible = (tab == "chat")
	code_view_box.visible = (tab == "code")
	_style_tab_button(btn_tab_game, tab == "game")
	_style_tab_button(btn_tab_chat, tab == "chat")
	_style_tab_button(btn_tab_code, tab == "code")
	_update_game_frame_style()
	if tab == "chat":
		_smart_scroll_chat()
	elif tab == "game":
		call_deferred("_fit_game_to_mount")
	if is_active:
		capture_state_snapshot()

func _get_playable_size() -> Vector2:
	if game_mount != null and game_mount.size.x >= 40.0 and game_mount.size.y >= 40.0:
		return game_mount.size
	if game_mount_frame != null and game_mount_frame.size.x >= 40.0 and game_mount_frame.size.y >= 40.0:
		return Vector2(maxf(40.0, game_mount_frame.size.x - 12.0), maxf(40.0, game_mount_frame.size.y - 12.0))
	if sandbox_panel != null and sandbox_panel.size.x >= 40.0 and sandbox_panel.size.y >= 100.0:
		return Vector2(maxf(240.0, sandbox_panel.size.x - 24.0), maxf(220.0, sandbox_panel.size.y - 64.0))
	var vp: Vector2 = parent_control.get_viewport_rect().size if parent_control != null else Vector2(1200.0, 800.0)
	return Vector2(maxf(280.0, vp.x - 48.0), maxf(240.0, vp.y - 210.0))

func _collect_control_bounds(node: Node, offset: Vector2, bounds: Array) -> void:
	for ch in node.get_children():
		if ch is Control:
			var c: Control = ch as Control
			if not c.visible:
				continue
			var c_min: Vector2 = c.get_combined_minimum_size()
			var c_sz: Vector2 = Vector2(maxf(c.size.x, c_min.x), maxf(c.size.y, c_min.y))
			var c_end: Vector2 = offset + c.position + c_sz
			if c_end.x > float(bounds[0]):
				bounds[0] = c_end.x
			if c_end.y > float(bounds[1]):
				bounds[1] = c_end.y
			if not (c is ScrollContainer):
				_collect_control_bounds(c, offset + c.position, bounds)

func _fix_occluding_bg_children(inst: Control) -> void:
	if inst == null or not is_instance_valid(inst):
		return
	if not inst.has_method("_draw"):
		return
	var inst_sz: Vector2 = inst.size
	for ch in inst.get_children():
		if ch is ColorRect:
			var cr: ColorRect = ch as ColorRect
			var covers_anchors: bool = cr.anchor_right - cr.anchor_left >= 0.85 and cr.anchor_bottom - cr.anchor_top >= 0.85
			var covers_size: bool = inst_sz.x > 40.0 and inst_sz.y > 40.0 and cr.size.x >= inst_sz.x * 0.82 and cr.size.y >= inst_sz.y * 0.82
			if (covers_anchors or covers_size) and cr.z_index <= 0:
				cr.show_behind_parent = true
				cr.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _fit_game_to_mount() -> void:
	if current_game_instance == null or not is_instance_valid(current_game_instance):
		return
	_fix_occluding_bg_children(current_game_instance)
	if game_mount == null or not is_instance_valid(game_mount) or not game_mount.is_visible_in_tree():
		return
	var avail: Vector2 = game_mount.size
	if avail.x < 40.0 or avail.y < 40.0:
		return
	current_game_instance.scale = Vector2.ONE
	current_game_instance.pivot_offset = Vector2.ZERO
	current_game_instance.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	current_game_instance.position = Vector2.ZERO
	current_game_instance.size = avail
	var min_sz: Vector2 = current_game_instance.get_combined_minimum_size()
	var bounds: Array = [min_sz.x, min_sz.y]
	_collect_control_bounds(current_game_instance, Vector2.ZERO, bounds)
	var need_w: float = float(bounds[0])
	var need_h: float = float(bounds[1])
	if need_w > avail.x + 2.0 or need_h > avail.y + 2.0:
		var target_w: float = maxf(avail.x, need_w)
		var target_h: float = maxf(avail.y, need_h)
		var fit_scale: float = clampf(minf(avail.x / maxf(1.0, target_w), avail.y / maxf(1.0, target_h)), 0.30, 1.0)
		current_game_instance.size = Vector2(target_w, target_h)
		current_game_instance.scale = Vector2(fit_scale, fit_scale)
		var scaled_w: float = target_w * fit_scale
		var scaled_h: float = target_h * fit_scale
		current_game_instance.position = Vector2(maxf(0.0, (avail.x - scaled_w) * 0.5), maxf(0.0, (avail.y - scaled_h) * 0.5))
	else:
		current_game_instance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		current_game_instance.scale = Vector2.ONE
		current_game_instance.position = Vector2.ZERO
		current_game_instance.size = avail
	current_game_instance.queue_redraw()

func _fit_game_to_mount_async() -> void:
	_fit_game_to_mount()
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.process_frame
	_fit_game_to_mount()
	await tree.process_frame
	_fit_game_to_mount()

func copy_current_content() -> void:
	if code_view_box.visible and current_code != "":
		DisplayServer.clipboard_set(current_code)
		if parent_control.has_method("show_toast"):
			parent_control.call("show_toast", "📋 Код скопирован в буфер!")
	elif chat_scroll.visible:
		DisplayServer.clipboard_set("\n\n".join(_chat_plain_entries))
		if parent_control.has_method("show_toast"):
			parent_control.call("show_toast", "📋 Лог скопирован в буфер!")
	else:
		if current_code != "":
			DisplayServer.clipboard_set(current_code)
			if parent_control.has_method("show_toast"):
				parent_control.call("show_toast", "📋 Код игры скопирован в буфер!")

func _build_platform_context() -> String:
	var os_name: String = OS.get_name()
	var is_touch: bool = DisplayServer.is_touchscreen_available() or os_name == "Android" or os_name == "iOS"
	var vp: Vector2 = parent_control.get_viewport_rect().size if parent_control != null else Vector2(1280.0, 720.0)
	var play_sz: Vector2 = _get_playable_size()
	var orient: String = "портретная" if play_sz.y > play_sz.x else "горизонтальная"
	var dark: bool = ThemeManager.is_dark()
	var bg_hex: String = "#0D121A" if dark else "#EEF2F6"
	var panel_hex: String = "#151C27" if dark else "#FFFFFF"
	var text_hex: String = "#EDF2F8" if dark else "#131924"
	var accent_hex: String = "#38BDF8" if dark else "#2563EB"

	var ctx: String = "ЦЕЛЕВАЯ ОС, ИГРОВАЯ ОБЛАСТЬ И ТЕМА:\n"
	ctx += "- ОС: %s | Сенсорный экран: %s | Окно: %dx%d | ДОСТУПНАЯ ИГРОВАЯ ОБЛАСТЬ (size): %dx%d px (%s)\n" % [os_name, "ДА" if is_touch else "НЕТ", int(vp.x), int(vp.y), int(play_sz.x), int(play_sz.y), orient]
	ctx += "- КРИТИЧНО ПО РАЗМЕРАМ: ВСЯ игра (поле, HUD, кнопки, сенсорные контролы, отрисовка _draw) ОБЯЗАНА помещаться строго внутри прямоугольника size (%dx%d px) БЕЗ выхода за границы и обрезания! Вычисляй размеры клеток, радиусы, отступы и координаты динамически от size (например, через minf(size.x, size.y)) и обновляй при сигнале resized. Никогда не хардкодь фиксированные 800x600 или гигантские клетки.\n" % [int(play_sz.x), int(play_sz.y)]
	ctx += "- Активная тема: %s (фон %s, панели %s, текст %s, акцент %s). Обязательно соблюдай контраст под активную тему!\n" % [
		"Тёмная" if dark else "Светлая", bg_hex, panel_hex, text_hex, accent_hex
	]
	if is_touch:
		ctx += "- ВАЖНО ДЛЯ ЭТОЙ ОС (%s): пользователь играет на сенсорном экране без физической клавиатуры! Самостоятельно спроектируй удобное встроенное сенсорное управление именно под эту игру (экранные кнопки/крестовина/джойстик, тапы по полю, свайпы/InputEventScreenDrag — выбери наиболее естественный способ для жанра игры). Крупные зоны нажатия (>= 48x48 px), вписанные в %dx%d px.\n" % [os_name, int(play_sz.x), int(play_sz.y)]
	else:
		ctx += "- УПРАВЛЕНИЕ ДЛЯ ЭТОЙ ОС (%s): десктоп (клавиатура и/или мышь). Реализуй отзывчивое управление клавиатурой (WASD/стрелки/Пробел через _input или Input.is_key_pressed) и/или мышью в зависимости от жанра игры. Не загромождай экран мобильными кнопками без необходимости.\n" % os_name
	return ctx

func start_new_game(user_prompt: String, attachments: Array = []) -> void:
	_ensure_sandbox_ui()
	has_ever_launched = true
	is_active = true
	last_generation_ok = false
	is_generating_game = true
	set_game_focus(false)
	auto_repair_attempts = 0
	current_game_title = user_prompt
	title_label.text = "🎮 " + user_prompt

	if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
	if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
	if ui.has("messages_scroll"): ui["messages_scroll"].visible = false
	if ui.has("narrative_box"): ui["narrative_box"].visible = false
	if ui.has("choices_scroll"): ui["choices_scroll"].visible = false
	if ui.has("choices_container"): ui["choices_container"].visible = false
	sandbox_panel.visible = true
	apply_theme()
	_switch_tab("chat")

	_clear_chat_ui()
	_append_chat_card("Вы", user_prompt, "user", true)
	_append_chat_card("Песочница", "⏳ ИИ проектирует игру под %s и пишет чистый код на GDScript..." % OS.get_name(), "info", false)

	var system_prompt: String = "Ты — опытный разработчик игр на Godot 4.7.2 (GDScript).\n"
	system_prompt += "Напиши полностью автономный, компилируемый код мини-игры в ОДНОМ файле GDScript без внешних ресурсов.\n\n"
	system_prompt += _build_platform_context() + "\n"
	system_prompt += "ШПАРГАЛКА GODOT 4.7.2 (СТРОГО СОБЛЮДАЙ — ИНАЧЕ КОД НЕ СКОМПИЛИРУЕТСЯ):\n"
	system_prompt += "1. Первая строка: extends Control. ЗАПРЕЩЕНЫ class_name, @tool, preload(), load(), $NodeName, get_node(). Создавай все узлы через Node.new() и add_child().\n"
	system_prompt += "2. БЕЗ синтаксиса Godot 3! Используй ТОЛЬКО Godot 4.7 API:\n"
	system_prompt += "   - Выравнивание Label: horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER (НЕ ALIGN_CENTER!)\n"
	system_prompt += "   - Случайные числа: randf_range(a, b) и randi_range(a, b) (НЕ rand_range!)\n"
	system_prompt += "   - Клавиши: KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_R и event.keycode (НЕ Key.LEFT и НЕ event.scancode!)\n"
	system_prompt += "   - Сигналы: btn.pressed.connect(_on_click) или btn.pressed.connect(_on_cell.bind(i)) (НЕ connect(\"pressed\", self, ...))\n"
	system_prompt += "   - Тема: add_theme_color_override, add_theme_font_size_override, add_theme_stylebox_override (НЕ add_color_override!)\n"
	system_prompt += "   - Цвета: Color.WHITE, Color.BLACK, Color(\"#38BDF8\") (НЕ Color.white!)\n"
	system_prompt += "   - Анимации: create_tween() (НЕ Tween.new()!)\n"
	system_prompt += "   - Контейнеры и флаги: Control.SIZE_EXPAND_FILL (НЕ SIZE_EXPAND_GROW и НЕ SIZE_GROW!), Control.PRESET_FULL_RECT, BoxContainer.ALIGNMENT_CENTER, MOUSE_BUTTON_LEFT, TextServer.AUTOWRAP_WORD_SMART (НЕ Label.AUTOWRAP_WORD!). Глобальные HORIZONTAL_ALIGNMENT_CENTER / KEY_UP / MOUSE_BUTTON_LEFT пиши БЕЗ префикса Label./Input./Key.!\n"
	system_prompt += "3. Типы и синтаксис GDScript 4.7:\n"
	system_prompt += "   - НЕ используй ':=' — пиши обычный '=' (var x = 0, var btn = Button.new()).\n"
	system_prompt += "   - ЗАПРЕЩЁН тернарный оператор '?'! Пиши ТОЛЬКО: a if cond else b.\n"
	system_prompt += "   - Массивы и словари: [] и {}, НЕ Array.new() и НЕ Dictionary.new(), НЕ Array[Array[int]] (пиши var grid: Array = []).\n"
	system_prompt += "   - НЕ затеняй свойства Control (size, position, name, scale, rotation, visible, theme) — называй переменные board_size, player_pos, cell_size.\n"
	system_prompt += "   - Кнопка — это Button.new() с focus_mode = Control.FOCUS_NONE (у PanelContainer нет pressed и нет text!).\n"
	system_prompt += "4. Графика в 2D-аркадах (Змейка, Арканоид, Тетрис и т.д.): если рисуешь поле в func _draw() корневого Control, НИКОГДА не добавляй полноэкранный дочерний ColorRect или PanelContainer (дочерние узлы в Godot рисуются ПОВЕРХ _draw() родителя и полностью закрывают игру на Android!). Рисуй фон прямо первой строкой _draw() через draw_rect(Rect2(Vector2.ZERO, size), Color(...)) ЛИБО вынеси рисование на дочерний board: Control с board.draw.connect(...) и вызывай board.queue_redraw(). НЕ задавай широкие custom_minimum_size вроде Vector2(400, 60) — используй size_flags_horizontal = Control.SIZE_EXPAND_FILL, чтобы игра идеально помещалась на узком экране смартфона!\n"
	system_prompt += "5. Обязательно добавь понятный HUD (счёт/статус), экран победы/поражения и рабочую кнопку «Заново».\n\n"
	system_prompt += "ШАБЛОН A (настольная игра / сетка на Button):\n"
	system_prompt += "```gdscript\n"
	system_prompt += "extends Control\n\n"
	system_prompt += "var status_lbl: Label\n"
	system_prompt += "var cells: Array = []\n\n"
	system_prompt += "func _ready() -> void:\n"
	system_prompt += "\tset_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)\n"
	system_prompt += "\tvar root = VBoxContainer.new()\n"
	system_prompt += "\troot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)\n"
	system_prompt += "\troot.alignment = BoxContainer.ALIGNMENT_CENTER\n"
	system_prompt += "\tadd_child(root)\n"
	system_prompt += "\tstatus_lbl = Label.new()\n"
	system_prompt += "\tstatus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER\n"
	system_prompt += "\tstatus_lbl.text = \"Ход: X\"\n"
	system_prompt += "\troot.add_child(status_lbl)\n"
	system_prompt += "\tvar center = CenterContainer.new()\n"
	system_prompt += "\troot.add_child(center)\n"
	system_prompt += "\tvar grid = GridContainer.new()\n"
	system_prompt += "\tgrid.columns = 3\n"
	system_prompt += "\tcenter.add_child(grid)\n"
	system_prompt += "\tfor i in range(9):\n"
	system_prompt += "\t\tvar btn = Button.new()\n"
	system_prompt += "\t\tbtn.focus_mode = Control.FOCUS_NONE\n"
	system_prompt += "\t\tbtn.custom_minimum_size = Vector2(84, 84)\n"
	system_prompt += "\t\tbtn.pressed.connect(_on_cell.bind(i))\n"
	system_prompt += "\t\tgrid.add_child(btn)\n"
	system_prompt += "\t\tcells.append(btn)\n\n"
	system_prompt += "func _on_cell(idx: int) -> void:\n"
	system_prompt += "\tcells[idx].text = \"X\"\n"
	system_prompt += "```\n\n"
	system_prompt += "ШАБЛОН B (динамическая 2D-аркада с _draw() и _process(delta)):\n"
	system_prompt += "```gdscript\n"
	system_prompt += "extends Control\n\n"
	system_prompt += "var player_pos: Vector2 = Vector2(200.0, 200.0)\n"
	system_prompt += "var score: int = 0\n"
	system_prompt += "var hud_lbl: Label\n\n"
	system_prompt += "func _ready() -> void:\n"
	system_prompt += "\tset_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)\n"
	system_prompt += "\thud_lbl = Label.new()\n"
	system_prompt += "\thud_lbl.position = Vector2(16, 12)\n"
	system_prompt += "\thud_lbl.text = \"Счёт: 0\"\n"
	system_prompt += "\tadd_child(hud_lbl)\n\n"
	system_prompt += "func _process(delta: float) -> void:\n"
	system_prompt += "\tvar speed = 260.0\n"
	system_prompt += "\tif Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):\n"
	system_prompt += "\t\tplayer_pos.x -= speed * delta\n"
	system_prompt += "\tif Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):\n"
	system_prompt += "\t\tplayer_pos.x += speed * delta\n"
	system_prompt += "\tplayer_pos.x = clampf(player_pos.x, 20.0, maxf(40.0, size.x - 20.0))\n"
	system_prompt += "\tqueue_redraw()\n\n"
	system_prompt += "func _draw() -> void:\n"
	system_prompt += "\tdraw_rect(Rect2(Vector2.ZERO, size), Color(\"#0D121A\"))\n"
	system_prompt += "\tdraw_circle(player_pos, 18.0, Color(\"#38BDF8\"))\n"
	system_prompt += "```\n\n"
	system_prompt += "Выведи ТОЛЬКО полный готовый код игры внутри одного блока ```gdscript ... ``` без длинных пояснений."

	var sb_u_init: Dictionary = {"role": "user", "content": "Создай игру под " + OS.get_name() + ": " + user_prompt}
	if not attachments.is_empty():
		sb_u_init["attachments"] = attachments
	conversation_history = [
		{"role": "system", "content": system_prompt},
		sb_u_init
	]
	capture_state_snapshot()
	state_changed.emit()

	api.send_chat(conversation_history, get_tree(), true, false)

func edit_game(edit_prompt: String, no_context: bool = false, attachments: Array = []) -> void:
	last_generation_ok = false
	is_generating_game = true
	set_game_focus(false)
	auto_repair_attempts = 0
	_append_chat_card("Правка", edit_prompt, "user", true)
	_append_chat_card("Песочница", "⏳ Применение изменений к коду игры...", "info", false)

	var user_msg: String = "Внеси правки в текущую игру (учитывая ОС " + OS.get_name() + " и активную тему): \"" + edit_prompt + "\"\n\n"
	user_msg += _build_platform_context() + "\n"
	user_msg += "Текущий код игры:\n```gdscript\n" + current_code + "\n```\n\n"
	user_msg += "Выдай ПОЛНЫЙ обновлённый код игры в блоке ```gdscript ... ``` с соблюдением правил Godot 4 (Button для кликабельных клеток, без Array.new, без $Node, без '?' тернарного оператора)."

	_pending_no_context = no_context
	has_ever_launched = true
	var edit_u_msg: Dictionary = {"role": "user", "content": user_msg}
	if not attachments.is_empty():
		edit_u_msg["attachments"] = attachments
	var req_msgs: Array = []
	if no_context and conversation_history.size() > 0:
		req_msgs = [conversation_history[0], edit_u_msg]
	else:
		conversation_history.append(edit_u_msg)
		req_msgs = conversation_history
	capture_state_snapshot()
	state_changed.emit()
	api.send_chat(req_msgs, get_tree(), true, false)

func _trigger_auto_repair(error_reason: String) -> void:
	if auto_repair_attempts >= MAX_AUTO_REPAIRS:
		last_generation_ok = false
		_append_chat_card("Диагностика", "❌ Не удалось автоматически исправить код после 5 попыток. Ошибка: %s" % error_reason, "error", false)
		_switch_tab("chat")
		return

	auto_repair_attempts += 1
	is_generating_game = true
	parent_control.call("set_ui_locked", true)
	ui["live_status_label"].text = "🛠️ ИИ исправляет ошибку в коде (попытка %d из %d)..." % [auto_repair_attempts, MAX_AUTO_REPAIRS]
	_append_chat_card("Авто-ремонт", "⚠️ Ошибка в коде (попытка %d): %s. Запущен авто-ремонт..." % [auto_repair_attempts, error_reason], "warn", false)

	var repair_msg: String = "Твой код вызвал ошибку компиляции в Godot 4.7.2:\n"
	repair_msg += "ОШИБКА: " + error_reason + "\n\n"
	repair_msg += "ПРОВЕРЬ И ИСПРАВЬ ПО ШПАРГАЛКЕ GODOT 4.7.2:\n"
	repair_msg += "1. Первая строка: extends Control. Убери class_name, @tool, preload(), load(), $NodeName, get_node().\n"
	repair_msg += "2. Только Godot 4 API: Control.SIZE_EXPAND_FILL (НЕ SIZE_EXPAND_GROW!), HORIZONTAL_ALIGNMENT_CENTER (без Label.), BoxContainer.ALIGNMENT_CENTER, randf_range/randi_range, event.keycode, KEY_SPACE, MOUSE_BUTTON_LEFT, Color.WHITE, btn.pressed.connect(_fn), create_tween().\n"
	repair_msg += "3. Используй Button.new() для кликабельных элементов (у PanelContainer нет pressed и нет text).\n"
	repair_msg += "4. Массивы и словари: [] и {} (НЕ Array.new(), НЕ Dictionary.new(), НЕ Array[Array[int]]).\n"
	repair_msg += "5. Не используй ':=' (пиши обычный '='), удали все '?' тернарные операторы (пиши 'a if cond else b').\n"
	repair_msg += "6. Не затеняй свойства Control (size, position, name, scale, rotation, visible, theme).\n\n"
	repair_msg += "Выдай ПОЛНЫЙ исправленный код внутри одного блока ```gdscript ... ```."

	# Не раздуваем контекст несколькими копиями сломанного кода: оставляем system, исходный запрос и последнюю попытку
	if conversation_history.size() > 4:
		var compact_hist: Array = [conversation_history[0], conversation_history[1], conversation_history[-1]]
		conversation_history = compact_hist
	conversation_history.append({"role": "user", "content": repair_msg})
	api.send_chat(conversation_history, get_tree(), true, false)

func on_stream_completed(narrative: String, _thinking: String, stats: Dictionary) -> void:
	is_generating_game = false
	if not _pending_no_context:
		conversation_history.append({"role": "assistant", "content": narrative})
	_pending_no_context = false

	var used_model: String = api.model_name
	var spent_time: float = float(stats.get("total_time", stats.get("content_time", 0.0)))
	var content_tokens: int = int(stats.get("content_tokens", 0))
	var thinking_tokens: int = int(stats.get("thinking_tokens", 0))
	var total_tokens: int = int(stats.get("total_tokens", content_tokens + thinking_tokens))
	var tok_detail: String = "%d tok (ответ %d + мысли %d)" % [total_tokens, content_tokens, thinking_tokens] if thinking_tokens > 0 else "%d tok" % total_tokens
	var meta_line: String = "🤖 %s | ⏱️ %.1fs | 🔢 %s" % [used_model, spent_time, tok_detail]
	_append_chat_card("ИИ-разработчик", narrative, "ok", false, meta_line)

	var extracted: String = _extract_gdscript(narrative)
	if extracted != "":
		current_code = extracted
		_set_code_display(current_code)
		_compile_and_run(current_code)
	else:
		_append_chat_card("Диагностика", "❌ В ответе не найден блок кода GDScript.", "error", false)
		_trigger_auto_repair("В твоём ответе отсутствует блок кода ```gdscript ... ```. Сгенерируй код игры.")

func get_context_tokens_estimate() -> int:
	return ApiClient.estimate_messages_tokens(conversation_history)

func compress_context() -> Dictionary:
	if conversation_history.size() <= 3:
		return {"ok": false, "reason": "Контекст песочницы уже компактный"}
	var before_tok: int = ApiClient.estimate_messages_tokens(conversation_history)
	var sys_msg: Dictionary = conversation_history[0] if conversation_history[0] is Dictionary else {"role": "system", "content": ""}
	var hist_lines: Array[String] = []
	for i in range(1, conversation_history.size()):
		var m_v: Variant = conversation_history[i]
		if m_v is Dictionary:
			var r_s: String = str((m_v as Dictionary).get("role", "user"))
			var c_s: String = str((m_v as Dictionary).get("content", ""))
			if c_s.length() > 1200:
				c_s = c_s.substr(0, 1200) + "...[код]"
			hist_lines.append("[%s]: %s" % [r_s, c_s])
	var compress_msgs: Array = [
		{"role": "system", "content": "Ты сжимаешь историю разработки мини-игры на Godot 4. Кратко перечисли: 1) концепцию и правила игры; 2) все запрошенные пользователем доработки и исправления; 3) важные требования к управлению и UI. Без кода, только конспект до 10 пунктов."},
		{"role": "user", "content": "Сделай краткое резюме истории разработки игры «%s»:\n\n%s" % [current_game_title, "\n\n".join(hist_lines)]}
	]
	var res: Dictionary = await api.send_chat_background_stream(compress_msgs, get_tree(), func(_e: float, _t: int): pass, false)
	var summary_txt: String = str(res.get("content", "")).strip_edges()
	if summary_txt == "":
		summary_txt = "Игра «%s». Текущая версия кода сохранена ниже." % current_game_title
	var new_hist: Array = [
		sys_msg,
		{"role": "user", "content": "Сжатый контекст разработки игры «%s»:\n%s" % [current_game_title, summary_txt]}
	]
	if current_code.strip_edges() != "":
		new_hist.append({"role": "assistant", "content": "Актуальный код игры:\n```gdscript\n" + current_code + "\n```"})
	conversation_history = new_hist
	var after_tok: int = ApiClient.estimate_messages_tokens(conversation_history)
	_append_chat_card("🗜️ Контекст песочницы сжат", "История правок сжата (%d → %d tok).\n\n%s" % [before_tok, after_tok, summary_txt], "info", false)
	capture_state_snapshot()
	state_changed.emit()
	return {"ok": true, "before": before_tok, "after": after_tok}

func on_stream_error(msg: String) -> void:
	is_generating_game = false
	_append_chat_card("Ошибка API", "❌ " + msg, "error", false)
	_switch_tab("chat")
	capture_state_snapshot()
	state_changed.emit()

func on_stream_canceled(_partial_text: String = "") -> void:
	is_generating_game = false
	_append_chat_card("⏹️ Остановлено", "⏹️ Генерация игры остановлена пользователем.", "warn", false)
	_switch_tab("chat")
	capture_state_snapshot()
	state_changed.emit()

func _extract_gdscript(text: String) -> String:
	var re: RegEx = RegEx.create_from_string("(?s)```(?:gdscript|godot|gd)?\\s*\\n(extends\\s+Control.*?)\\n```")
	var m: RegExMatch = re.search(text)
	if m:
		return m.get_string(1).strip_edges()

	var start: int = text.find("extends Control")
	if start != -1:
		var end: int = text.find("```", start)
		if end != -1:
			return text.substr(start, end - start).strip_edges()
		return text.substr(start).strip_edges()
	return ""

func _sanitize_code(code: String) -> String:
	var clean: String = code.replace("\r\n", "\n")
	# Удаляем class_name и @tool — динамический GDScript.new() не допускает дублирующихся class_name
	var re_cls: RegEx = RegEx.create_from_string("(?m)^[ \\t]*(?:class_name\\s+\\w+|@?tool)\\s*$\\n?")
	clean = re_cls.sub(clean, "", true)

	# Преобразуем C-комментарии // в #
	var re_slash_lines: RegEx = RegEx.create_from_string("(?m)^([ \\t]*)//(.*)$")
	clean = re_slash_lines.sub(clean, "$1#$2", true)

	# Авто-исправления частых ошибок Godot 3 -> Godot 4.7 от малых моделей (gemma4:12b)
	clean = clean.replace("rect_size", "size").replace("rect_position", "position")
	clean = clean.replace("rand_range(", "randf_range(")
	clean = clean.replace("stepify(", "snapped(")
	clean = clean.replace("OS.get_window_size()", "get_viewport_rect().size")
	clean = clean.replace(".scancode", ".keycode")
	clean = clean.replace("set_anchors_preset(", "set_anchors_and_offsets_preset(")
	clean = clean.replace("add_color_override(", "add_theme_color_override(")
	clean = clean.replace("add_font_size_override(", "add_theme_font_size_override(")
	clean = clean.replace("add_constant_override(", "add_theme_constant_override(")
	clean = clean.replace("add_stylebox_override(", "add_theme_stylebox_override(")
	clean = clean.replace("Label.ALIGN_CENTER", "HORIZONTAL_ALIGNMENT_CENTER")
	clean = clean.replace("Label.ALIGN_LEFT", "HORIZONTAL_ALIGNMENT_LEFT")
	clean = clean.replace("Label.ALIGN_RIGHT", "HORIZONTAL_ALIGNMENT_RIGHT")
	clean = clean.replace("Label.VALIGN_CENTER", "VERTICAL_ALIGNMENT_CENTER")
	clean = RegEx.create_from_string("\\bALIGN_CENTER\\b").sub(clean, "HORIZONTAL_ALIGNMENT_CENTER", true)
	clean = RegEx.create_from_string("\\bALIGN_LEFT\\b").sub(clean, "HORIZONTAL_ALIGNMENT_LEFT", true)
	clean = RegEx.create_from_string("\\bALIGN_RIGHT\\b").sub(clean, "HORIZONTAL_ALIGNMENT_RIGHT", true)
	clean = RegEx.create_from_string("\\bVALIGN_CENTER\\b").sub(clean, "VERTICAL_ALIGNMENT_CENTER", true)
	clean = clean.replace(".align =", ".horizontal_alignment =")

	# Частые галлюцинации констант Godot 4 от LLM (включая SIZE_EXPAND_GROW!)
	clean = clean.replace("Control.SIZE_EXPAND_GROW", "Control.SIZE_EXPAND_FILL")
	clean = clean.replace("Control.SIZE_FILL_EXPAND", "Control.SIZE_EXPAND_FILL")
	clean = clean.replace("Control.SIZE_GROW", "Control.SIZE_EXPAND_FILL")
	clean = RegEx.create_from_string("\\bSIZE_EXPAND_GROW\\b").sub(clean, "Control.SIZE_EXPAND_FILL", true)
	clean = clean.replace("Control.PRESET_WIDE", "Control.PRESET_FULL_RECT")
	clean = RegEx.create_from_string("\\bControl\\.PRESET_FULL\\b").sub(clean, "Control.PRESET_FULL_RECT", true)
	clean = RegEx.create_from_string("\\b(?:Label|Control|RichTextLabel)\\.(HORIZONTAL_ALIGNMENT_\\w+|VERTICAL_ALIGNMENT_\\w+)\\b").sub(clean, "$1", true)
	clean = RegEx.create_from_string("\\b(?:BoxContainer|VBoxContainer|HBoxContainer)\\.ALIGN_(BEGIN|CENTER|END)\\b").sub(clean, "BoxContainer.ALIGNMENT_$1", true)
	clean = RegEx.create_from_string("\\b(?:Label|RichTextLabel)\\.AUTOWRAP_(WORD_SMART|WORD|ARBITRARY|OFF)\\b").sub(clean, "TextServer.AUTOWRAP_$1", true)
	clean = RegEx.create_from_string("\\b(?:Input|Key|OS|Event)\\.KEY_([A-Z0-9_]+)\\b").sub(clean, "KEY_$1", true)
	clean = RegEx.create_from_string("\\b(?:MouseButton|Input)\\.(?:MOUSE_BUTTON_)?(LEFT|RIGHT|MIDDLE|WHEEL_UP|WHEEL_DOWN)\\b").sub(clean, "MOUSE_BUTTON_$1", true)
	clean = RegEx.create_from_string("\\bBUTTON_(LEFT|RIGHT|MIDDLE)\\b").sub(clean, "MOUSE_BUTTON_$1", true)
	clean = clean.replace("rand_i_range(", "randi_range(").replace("rand_f_range(", "randf_range(")
	clean = RegEx.create_from_string("(?m)^([ \\t]*)export(?:\\([^\\)]*\\))?\\s+var\\b").sub(clean, "$1@export var", true)

	# Godot 3 Color.lowercase -> Godot 4 Color.UPPERCASE
	var low_colors: Dictionary = {
		"Color.white": "Color.WHITE", "Color.black": "Color.BLACK", "Color.red": "Color.RED",
		"Color.green": "Color.GREEN", "Color.blue": "Color.BLUE", "Color.yellow": "Color.YELLOW",
		"Color.gray": "Color.GRAY", "Color.grey": "Color.GRAY", "Color.cyan": "Color.CYAN",
		"Color.orange": "Color.ORANGE", "Color.purple": "Color.PURPLE", "Color.transparent": "Color.TRANSPARENT",
		"Color.magenta": "Color.MAGENTA", "Color.pink": "Color.PINK", "Color.gold": "Color.GOLD",
		"Color.lime": "Color.LIME", "Color.teal": "Color.TEAL",
		"Color.light_gray": "Color.LIGHT_GRAY", "Color.dark_gray": "Color.DARK_GRAY"
	}
	for ck in low_colors:
		clean = clean.replace(ck, low_colors[ck])

	# Godot 3 obj.connect("sig", self, "_fn") -> obj.sig.connect(_fn)
	var re_conn3: RegEx = RegEx.create_from_string("([\\w\\.]+)\\.connect\\(\"(\\w+)\"\\s*,\\s*self\\s*,\\s*\"(\\w+)\"\\)")
	clean = re_conn3.sub(clean, "$1.$2.connect($3)", true)

	var re_onready: RegEx = RegEx.create_from_string("(?m)^([ \\t]*)onready\\s+var\\b")
	clean = re_onready.sub(clean, "$1@onready var", true)

	clean = clean.replace("Array.new()", "[]")
	clean = clean.replace("Dictionary.new()", "{}")

	clean = RegEx.create_from_string("(?<!:):=([^=])").sub(clean, "= $1", true)

	var re_ternary: RegEx = RegEx.create_from_string("(?m)^([ \\t]*(?:var\\s+\\w+(?:\\s*:\\s*\\w+)?\\s*=|return|[\\w\\[\\]\\.]+\\s*=)\\s*)([^?\\r\\n]+?)\\s*\\?\\s*([^:\\r\\n]+?)\\s*:\\s*([^;\\r\\n]+)$")
	clean = re_ternary.sub(clean, "$1$3 if $2 else $4", true)

	var re_nested_array: RegEx = RegEx.create_from_string("Array\\[\\s*Array\\[[^\\]]*\\]\\s*\\]")
	clean = re_nested_array.sub(clean, "Array", true)

	var re_fake_grid: RegEx = RegEx.create_from_string("(?m)^[ \\t]*\\w+\\.(?:set_rows|set_row_gap|set_column_gap|cell_size|cell_size_min_size|set_anchor_\\w+)\\s*[:=(].*$\\r?\\n?")
	clean = re_fake_grid.sub(clean, "", true)

	var re_fake_cast: RegEx = RegEx.create_from_string("cast\\s*\\([^,]+,\\s*([^\\)]+)\\)")
	clean = re_fake_cast.sub(clean, "$1", true)

	clean = clean.replace(".get_child_at(", ".get_child(")

	var re_key: RegEx = RegEx.create_from_string("\\bKey\\.([A-Z0-9_]+)\\b")
	clean = re_key.sub(clean, "KEY_$1", true)

	var re_arr_cast: RegEx = RegEx.create_from_string("as\\s+Array\\[\\w+\\]")
	clean = re_arr_cast.sub(clean, "", true)

	var re_theme_int: RegEx = RegEx.create_from_string("add_theme_constant_override\\s*\\(\\s*(\"[^\"]+\")\\s*,\\s*\"(\\d+)\"\\s*\\)")
	clean = re_theme_int.sub(clean, "add_theme_constant_override($1, $2)", true)

	var re_offset: RegEx = RegEx.create_from_string("\\bControl\\.OFFSET_\\w+\\b")
	clean = re_offset.sub(clean, "0", true)

	return clean

func _get_godot_log_size() -> int:
	var lp: String = "user://logs/godot.log"
	if not FileAccess.file_exists(lp):
		return -1
	var f: FileAccess = FileAccess.open(lp, FileAccess.READ)
	if f == null:
		return -1
	var sz: int = f.get_length()
	f.close()
	return sz

func _read_godot_log_tail(prev_size: int) -> String:
	if prev_size < 0:
		return ""
	var lp: String = "user://logs/godot.log"
	if not FileAccess.file_exists(lp):
		return ""
	var f: FileAccess = FileAccess.open(lp, FileAccess.READ)
	if f == null:
		return ""
	var cur_sz: int = f.get_length()
	if cur_sz <= prev_size:
		f.close()
		return ""
	f.seek(prev_size)
	var raw: String = f.get_buffer(mini(cur_sz - prev_size, 8192)).get_string_from_utf8()
	f.close()
	var found: Array[String] = []
	for line in raw.replace("\r\n", "\n").split("\n"):
		var t: String = line.strip_edges()
		if t == "":
			continue
		if ("SCRIPT ERROR" in t) or ("Parse Error" in t) or ("Compile Error" in t) or t.begins_with("ERROR:"):
			found.append(t)
			if found.size() >= 4:
				break
	return " | ".join(found).left(480)

func _strip_gd_strings_and_comments(line: String) -> String:
	var out: String = ""
	var in_str: String = ""
	var esc: bool = false
	for i in range(line.length()):
		var ch: String = line[i]
		if in_str != "":
			if esc:
				esc = false
			elif ch == "\\":
				esc = true
			elif ch == in_str:
				in_str = ""
			continue
		if ch == "#":
			break
		if ch == "\"" or ch == "'":
			in_str = ch
			continue
		out += ch
	return out

func _diagnose_compile_error(sanitized: String, err: int, log_tail: String) -> String:
	var hints: Array[String] = []
	var re_cls_const: RegEx = RegEx.create_from_string("\\b([A-Z][A-Za-z0-9_]*)\\.([A-Z][A-Z0-9_]{2,})\\b")
	var re_shadow: RegEx = RegEx.create_from_string("^var\\s+(size|position|name|scale|rotation|visible|theme|focus_mode|mouse_filter|modulate|rect)\\b")
	var lines: PackedStringArray = sanitized.split("\n")
	var in_triple: bool = false
	for idx in range(lines.size()):
		var ln: int = idx + 1
		var raw_l: String = lines[idx]
		if "\"\"\"" in raw_l:
			if raw_l.count("\"\"\"") % 2 == 1:
				in_triple = not in_triple
			continue
		if in_triple:
			continue
		var code_l: String = _strip_gd_strings_and_comments(raw_l)
		if re_cls_const != null:
			for m in re_cls_const.search_all(code_l):
				var cls_name: String = m.get_string(1)
				var const_name: String = m.get_string(2)
				if ClassDB.class_exists(cls_name) and not ClassDB.class_has_integer_constant(cls_name, const_name):
					hints.append("Строка %d: у класса %s нет константы %s в Godot 4." % [ln, cls_name, const_name])
		if re_shadow != null and re_shadow.search(code_l) != null:
			hints.append("Строка %d: переменная затеняет встроенное свойство Control (%s)." % [ln, raw_l.strip_edges()])
		if "?" in code_l:
			hints.append("Строка %d: запрещённый тернарный оператор '?' (используй 'a if cond else b')." % ln)
		if "preload(" in code_l or "load(" in code_l:
			hints.append("Строка %d: запрещены preload()/load() внешних файлов." % ln)
		if "Tween.new()" in code_l:
			hints.append("Строка %d: в Godot 4 нет Tween.new() — используй create_tween()." % ln)
		if "Array.new" in code_l:
			hints.append("Строка %d: Array.new() запрещён — пиши []." % ln)
		if "yield(" in code_l:
			hints.append("Строка %d: в Godot 4 нет yield() — используй await." % ln)
		if raw_l.begins_with("\t ") or raw_l.begins_with(" \t"):
			hints.append("Строка %d: смешаны табы и пробелы в отступе." % ln)
		if hints.size() >= 4:
			break

	if hints.is_empty() and "PanelContainer" in sanitized and ".pressed" in sanitized:
		hints.append("У PanelContainer нет сигнала pressed — используй Button.new().")

	var parts: Array[String] = []
	if log_tail != "":
		parts.append("Godot: " + log_tail)
	if not hints.is_empty():
		parts.append("Найдено: " + "; ".join(hints))
	if parts.is_empty():
		return "Код не скомпилировался движком Godot 4 (ошибка reload() = %d)." % err
	return " | ".join(parts)

func _compile_and_run(code: String, silent: bool = false) -> void:
	set_game_focus(false)
	if is_instance_valid(current_game_instance):
		current_game_instance.queue_free()
		current_game_instance = null

	var sanitized: String = _sanitize_code(code)
	var prev_log_sz: int = _get_godot_log_size()

	var script: GDScript = GDScript.new()
	script.source_code = sanitized
	var err: int = script.reload()

	if err != OK or not script.can_instantiate():
		var log_tail: String = _read_godot_log_tail(prev_log_sz)
		var specific_err: String = _diagnose_compile_error(sanitized, err, log_tail)
		if silent:
			_append_chat_card("Диагностика", "⚠️ Не удалось скомпилировать сохранённый код: " + specific_err, "warn", false)
			_switch_tab("chat")
		else:
			_trigger_auto_repair(specific_err)
		return

	var instance: Variant = script.new()
	if not (instance is Control):
		if silent:
			_switch_tab("chat")
		else:
			_trigger_auto_repair("Скрипт обязан расширять Control (extends Control) в первой строке.")
		return

	has_ever_launched = true
	last_generation_ok = true
	current_code = sanitized
	_set_code_display(current_code)
	current_game_instance = instance as Control
	if not silent:
		_switch_tab("game")
	var play_sz: Vector2 = _get_playable_size()
	current_game_instance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	current_game_instance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current_game_instance.size_flags_vertical = Control.SIZE_EXPAND_FILL
	current_game_instance.size = play_sz

	game_mount.add_child(current_game_instance)
	_fix_occluding_bg_children(current_game_instance)
	call_deferred("_fit_game_to_mount_async")
	auto_repair_attempts = 0
	if not silent:
		_append_chat_card("Песочница", "✅ Игра успешно скомпилирована и запущена!", "ok", false)
	capture_state_snapshot()
	state_changed.emit()

func restart_current_game() -> void:
	if current_code != "":
		_compile_and_run(current_code)

func capture_state_snapshot() -> Dictionary:
	if not has_ever_launched and current_code == "" and _chat_entries.is_empty():
		return last_saved_state
	has_ever_launched = true
	last_saved_state = {
		"has_launched": true,
		"title": current_game_title,
		"sandbox_code": current_code,
		"conversation_history": conversation_history.duplicate(true),
		"chat_entries": _chat_entries.duplicate(true),
		"active_tab": _active_tab
	}
	return last_saved_state

func has_last_state() -> bool:
	return has_ever_launched and not last_saved_state.is_empty()

func get_last_state_title() -> String:
	var t: String = str(last_saved_state.get("title", current_game_title)).strip_edges()
	return t if t != "" else "Мини-игра"

func export_state_for_autosave() -> Dictionary:
	if is_active:
		capture_state_snapshot()
	if not has_last_state():
		return {}
	return last_saved_state.duplicate(true)

func load_saved_state_from_autosave(state: Dictionary) -> void:
	if state.is_empty():
		return
	var launched: bool = bool(state.get("has_launched", false)) or str(state.get("sandbox_code", "")).strip_edges() != ""
	if not launched:
		return
	has_ever_launched = true
	last_saved_state = state.duplicate(true)

func restore_last_state() -> bool:
	if not has_last_state():
		return false
	_ensure_sandbox_ui()
	if is_active:
		sandbox_panel.visible = true
		if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
		if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
		if ui.has("messages_scroll"): ui["messages_scroll"].visible = false
		if ui.has("narrative_box"): ui["narrative_box"].visible = false
		if ui.has("choices_scroll"): ui["choices_scroll"].visible = false
		if ui.has("choices_container"): ui["choices_container"].visible = false
		apply_theme()
		call_deferred("_fit_game_to_mount")
		return true

	var st: Dictionary = last_saved_state.duplicate(true)
	is_active = true
	is_generating_game = false
	set_game_focus(false)
	current_game_title = str(st.get("title", "Мини-игра"))
	title_label.text = "🎮 " + current_game_title
	current_code = str(st.get("sandbox_code", ""))
	_set_code_display(current_code)
	var ch_var: Variant = st.get("conversation_history", [])
	conversation_history = (ch_var as Array).duplicate(true) if ch_var is Array else []

	_clear_chat_ui()
	var ce_var: Variant = st.get("chat_entries", [])
	if ce_var is Array:
		for item_var in (ce_var as Array):
			if item_var is Dictionary:
				var it: Dictionary = item_var
				_append_chat_card(
					str(it.get("role_label", "Песочница")),
					str(it.get("raw_text", "")),
					str(it.get("kind", "info")),
					bool(it.get("is_user", false)),
					str(it.get("meta_line", ""))
				)

	if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
	if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
	if ui.has("messages_scroll"): ui["messages_scroll"].visible = false
	if ui.has("narrative_box"): ui["narrative_box"].visible = false
	if ui.has("choices_scroll"): ui["choices_scroll"].visible = false
	if ui.has("choices_container"): ui["choices_container"].visible = false
	sandbox_panel.visible = true
	apply_theme()

	var saved_tab: String = str(st.get("active_tab", "game"))
	if current_code != "":
		_compile_and_run(current_code, true)
		_switch_tab(saved_tab if (saved_tab == "game" or saved_tab == "chat" or saved_tab == "code") else "game")
	else:
		_switch_tab("chat")
	capture_state_snapshot()
	state_changed.emit()
	return true

func _build_pause_and_fullscreen_controls() -> void:
	if _game_stage == null:
		return
	_pause_btn = Button.new()
	_pause_btn.text = "⏸"
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.tooltip_text = "Пауза / На весь экран / Сброс"
	_pause_btn.z_index = 25
	_pause_btn.custom_minimum_size = Vector2(46, 30)
	_pause_btn.anchor_left = 0.5
	_pause_btn.anchor_right = 0.5
	_pause_btn.anchor_top = 0.0
	_pause_btn.anchor_bottom = 0.0
	_pause_btn.offset_left = -23.0
	_pause_btn.offset_right = 23.0
	_pause_btn.offset_top = 8.0
	_pause_btn.offset_bottom = 38.0
	_pause_btn.pressed.connect(func(): set_pause_menu_open(not _pause_open))
	_game_stage.add_child(_pause_btn)

	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.z_index = 35
	_pause_overlay.visible = false
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_game_stage.add_child(_pause_overlay)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.56)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent):
		if CommonStyle.is_press_event(ev):
			set_pause_menu_open(false)
	)
	_pause_overlay.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(center)

	_pause_card = PanelContainer.new()
	_pause_card.custom_minimum_size = Vector2(SandboxStyle.PAUSE_CARD_WIDTH, 0)
	_pause_card.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_pause_card)

	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	_pause_card.add_child(pv)

	var p_title: Label = Label.new()
	p_title.text = "⏸ Пауза"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_title.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(2, 16))
	pv.add_child(p_title)
	_pause_title_lbl = p_title

	_pause_btn_reset = Button.new()
	_pause_btn_reset.text = "🔄 Сбросить игру"
	_pause_btn_reset.focus_mode = Control.FOCUS_NONE
	_pause_btn_reset.custom_minimum_size = Vector2(216, 42)
	_pause_btn_reset.pressed.connect(func():
		set_pause_menu_open(false)
		restart_current_game()
	)
	pv.add_child(_pause_btn_reset)

	_pause_btn_fs = Button.new()
	_pause_btn_fs.text = "⛶ На весь экран"
	_pause_btn_fs.focus_mode = Control.FOCUS_NONE
	_pause_btn_fs.custom_minimum_size = Vector2(216, 42)
	_pause_btn_fs.pressed.connect(func():
		set_pause_menu_open(false)
		set_fullscreen(not is_fullscreen)
	)
	pv.add_child(_pause_btn_fs)

	_style_pause_controls()

func _style_pause_controls() -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	if _pause_btn != null:
		var bg_p: Color = Color(0.06, 0.09, 0.16, 0.72) if dark else Color(1.0, 1.0, 1.0, 0.84)
		var sb_p: StyleBoxFlat = CommonStyle.make_flat_stylebox(bg_p, pal["border"], 1, 14, 10, 2)
		var sb_h: StyleBoxFlat = sb_p.duplicate() as StyleBoxFlat
		sb_h.border_color = pal["accent"]
		_pause_btn.add_theme_stylebox_override("normal", sb_p)
		_pause_btn.add_theme_stylebox_override("hover", sb_h)
		_pause_btn.add_theme_stylebox_override("pressed", sb_h)
		_pause_btn.add_theme_color_override("font_color", pal["text"])
		_pause_btn.add_theme_color_override("font_hover_color", pal["accent"])
		var top_off: float = 8.0
		if is_fullscreen and parent_control != null:
			top_off = maxf(10.0, float(CommonStyle.get_top_safe_inset_ui(parent_control)) + 4.0)
		_pause_btn.offset_top = top_off
		_pause_btn.offset_bottom = top_off + 30.0
	if _pause_btn != null:
		_pause_btn.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(0, 14))
	if _pause_title_lbl != null:
		_pause_title_lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(2, 16))
	if _pause_btn_reset != null:
		_pause_btn_reset.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(0, 14))
	if _pause_card != null:
		var card_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["accent"], 1, 14, 16, 14, 12, 0.32 if dark else 0.16)
		_pause_card.add_theme_stylebox_override("panel", card_sb)
	if _pause_btn_fs != null:
		_pause_btn_fs.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(0, 14))
		_pause_btn_fs.text = "🗗 Выйти из полного экрана" if is_fullscreen else "⛶ На весь экран"

func set_pause_menu_open(open: bool) -> void:
	_pause_open = open
	if _pause_overlay != null:
		_pause_overlay.visible = open
	if current_game_instance != null and is_instance_valid(current_game_instance):
		current_game_instance.process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT
	if open:
		_style_pause_controls()
		if _pause_card != null:
			CommonStyle.animate_popup_open(_pause_card)

func set_fullscreen(enabled: bool) -> void:
	if is_fullscreen == enabled:
		return
	if enabled and (not is_active or game_mount_frame == null or parent_control == null):
		return
	is_fullscreen = enabled
	if enabled:
		if _active_tab != "game":
			_switch_tab("game")
		if _fullscreen_overlay == null:
			_fullscreen_overlay = PanelContainer.new()
			_fullscreen_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_fullscreen_overlay.z_index = 140
			_fullscreen_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
			parent_control.add_child(_fullscreen_overlay)
		var pal: Dictionary = ThemeManager.get_palette()
		var fs_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_canvas"], pal["bg_canvas"], 0, 0, 0, 0)
		_fullscreen_overlay.add_theme_stylebox_override("panel", fs_sb)
		_fullscreen_overlay.visible = true
		if game_mount_frame.get_parent() != _fullscreen_overlay:
			if game_mount_frame.get_parent() != null:
				game_mount_frame.get_parent().remove_child(game_mount_frame)
			_fullscreen_overlay.add_child(game_mount_frame)
		game_mount_frame.visible = true
		set_game_focus(true)
	else:
		if _content_area != null and game_mount_frame != null and game_mount_frame.get_parent() != _content_area:
			if game_mount_frame.get_parent() != null:
				game_mount_frame.get_parent().remove_child(game_mount_frame)
			_content_area.add_child(game_mount_frame)
			_content_area.move_child(game_mount_frame, 0)
		if _fullscreen_overlay != null:
			_fullscreen_overlay.visible = false
		game_mount_frame.visible = (_active_tab == "game")
	_style_pause_controls()
	_update_game_frame_style()
	call_deferred("_fit_game_to_mount")

func handle_back_request() -> bool:
	if not is_active:
		return false
	if _pause_open:
		set_pause_menu_open(false)
		return true
	if is_fullscreen:
		set_fullscreen(false)
		return true
	return false

func close_sandbox() -> void:
	if _pause_open:
		set_pause_menu_open(false)
	if is_fullscreen:
		set_fullscreen(false)
	if is_active:
		capture_state_snapshot()
	set_game_focus(false)
	if is_instance_valid(current_game_instance):
		current_game_instance.queue_free()
		current_game_instance = null

	is_active = false
	is_generating_game = false
	if sandbox_panel != null:
		sandbox_panel.visible = false

	if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = true
	if ui.has("welcome_panel"): ui["welcome_panel"].visible = true
	state_changed.emit()
	sandbox_closed.emit()

func export_sandbox_game() -> String:
	if current_code == "":
		return ""

	var downloads_dir: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	var base_folder: String = downloads_dir + "/mwai_playground/saved_games"
	DirAccess.make_dir_recursive_absolute(base_folder)

	var safe_title: String = current_game_title.to_lower()
	var re: RegEx = RegEx.create_from_string("[^a-zA-Z0-9_]")
	safe_title = re.sub(safe_title, "_", true).strip_edges()
	if safe_title.length() > 30:
		safe_title = safe_title.substr(0, 30)

	var file_name: String = "game_" + safe_title + "_" + str(int(Time.get_unix_time_from_system())) + ".json"
	var full_path: String = base_folder + "/" + file_name

	var data: Dictionary = {
		"type": "sandbox_game",
		"version": 1,
		"title": current_game_title,
		"saved_at": Time.get_datetime_string_from_system(),
		"sandbox_code": current_code,
		"conversation_history": conversation_history
	}

	var f: FileAccess = FileAccess.open(full_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  "))
		_append_chat_card("Сохранение", "💾 Игра успешно сохранена в файл:\n" + full_path, "ok", false)
		if parent_control.has_method("show_toast"):
			parent_control.call("show_toast", "💾 Игра сохранена в Downloads!")
		return full_path
	return ""

func load_game_from_data(data: Dictionary) -> bool:
	var code: String = str(data.get("sandbox_code", ""))
	if code == "":
		return false
	_ensure_sandbox_ui()

	has_ever_launched = true
	is_active = true
	is_generating_game = false
	set_game_focus(false)
	current_game_title = str(data.get("title", "Загруженная игра"))
	title_label.text = "🎮 " + current_game_title
	current_code = code
	_set_code_display(current_code)
	var ch_var: Variant = data.get("conversation_history", [])
	conversation_history = (ch_var as Array).duplicate(true) if ch_var is Array else []

	if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
	if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
	if ui.has("messages_scroll"): ui["messages_scroll"].visible = false
	if ui.has("narrative_box"): ui["narrative_box"].visible = false
	if ui.has("choices_scroll"): ui["choices_scroll"].visible = false
	if ui.has("choices_container"): ui["choices_container"].visible = false
	sandbox_panel.visible = true
	apply_theme()

	_clear_chat_ui()
	_append_chat_card("Песочница", "📂 Загружена игра: **" + current_game_title + "**", "user", false)

	_compile_and_run(current_code)
	return true

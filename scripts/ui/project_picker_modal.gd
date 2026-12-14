class_name ProjectPickerModal
extends Control

signal project_selected(dir_path: String)
signal exit_project_requested()

var project_manager: ProjectModeManager = null
var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _path_edit: LineEdit = null
var _recent_vbox: VBoxContainer = null
var _exit_btn: Button = null
var _dir_dialog: FileDialog = null
var _is_closing: bool = false

func _init() -> void:
	visible = false
	top_level = true
	z_index = 210
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	var vp_node: Viewport = get_viewport()
	if vp_node != null and not vp_node.size_changed.is_connected(_on_viewport_size_changed):
		vp_node.size_changed.connect(_on_viewport_size_changed)

func _on_viewport_size_changed() -> void:
	if visible and _panel != null:
		resize_modal()

func setup(p_mgr: ProjectModeManager) -> void:
	project_manager = p_mgr

func _build_shell() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.0, 0.0, 0.0, 0.58)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 10)
	_panel.add_child(root_v)

	# Заголовок
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", 8)

	var ic: TextureRect = TextureRect.new()
	ic.custom_minimum_size = Vector2(20, 20)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pal: Dictionary = ThemeManager.get_palette()
	ic.texture = IconManager.get_icon("folder_code", 18, pal["accent"])
	hdr.add_child(ic)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t_lbl: Label = Label.new()
	t_lbl.text = "Ведение проекта — выбор папки"
	t_lbl.add_theme_font_size_override("font_size", CommonStyle.heading_font_size())
	title_v.add_child(t_lbl)
	var s_lbl: Label = Label.new()
	s_lbl.text = "Агент работает автономно строго внутри выбранной папки; история чата сохраняется в самой папке проекта"
	s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	s_lbl.add_theme_color_override("font_color", pal["text_muted"])
	title_v.add_child(s_lbl)
	hdr.add_child(title_v)

	var close_btn: Button = Button.new()
	close_btn.text = ""
	close_btn.custom_minimum_size = Vector2(34, 34)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.tooltip_text = "Закрыть"
	IconManager.apply_button_icon(close_btn, "close", 16, pal["text"])
	close_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_btn.pressed.connect(close_modal)
	hdr.add_child(close_btn)
	root_v.add_child(hdr)

	# Строка ввода пути + Обзор + Открыть
	var path_row: HBoxContainer = HBoxContainer.new()
	path_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_row.add_theme_constant_override("separation", 6)

	_path_edit = LineEdit.new()
	_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_edit.custom_minimum_size = Vector2(0, 36)
	_path_edit.placeholder_text = "Путь к папке проекта..."
	_path_edit.text_submitted.connect(func(_t: String): _confirm_typed_path())
	path_row.add_child(_path_edit)

	var browse_btn: Button = Button.new()
	browse_btn.text = "Обзор..."
	browse_btn.custom_minimum_size = Vector2(0, 36)
	IconManager.apply_button_icon(browse_btn, "folder_open", 15, pal["text"])
	browse_btn.pressed.connect(_open_native_dir_dialog)
	path_row.add_child(browse_btn)

	var open_btn: Button = Button.new()
	open_btn.text = "Открыть"
	open_btn.custom_minimum_size = Vector2(0, 36)
	IconManager.apply_button_icon(open_btn, "check", 15, pal["accent"])
	open_btn.add_theme_color_override("font_color", pal["accent"])
	open_btn.pressed.connect(_confirm_typed_path)
	path_row.add_child(open_btn)
	root_v.add_child(path_row)

	# Быстрые кнопки: Проект по умолчанию + Выйти в обычный чат
	var quick_row: HBoxContainer = HBoxContainer.new()
	quick_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quick_row.add_theme_constant_override("separation", 8)

	var def_btn: Button = Button.new()
	def_btn.text = "Проект по умолчанию (Documents)"
	def_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	def_btn.custom_minimum_size = Vector2(0, 34)
	IconManager.apply_button_icon(def_btn, "folder", 15, pal["text"])
	def_btn.pressed.connect(func():
		var dp: String = ProjectModeManager.get_default_project_dir()
		close_modal()
		project_selected.emit(dp)
	)
	quick_row.add_child(def_btn)

	_exit_btn = Button.new()
	_exit_btn.text = "Выйти в обычный чат"
	_exit_btn.custom_minimum_size = Vector2(0, 34)
	_exit_btn.visible = false
	IconManager.apply_button_icon(_exit_btn, "chat", 15, pal["text_muted"])
	_exit_btn.pressed.connect(func():
		close_modal()
		exit_project_requested.emit()
	)
	quick_row.add_child(_exit_btn)
	root_v.add_child(quick_row)

	var rec_lbl: Label = Label.new()
	rec_lbl.text = "НЕДАВНИЕ ПРОЕКТЫ"
	rec_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	rec_lbl.add_theme_color_override("font_color", pal["text_muted"])
	root_v.add_child(rec_lbl)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	CommonStyle.enable_touch_scroll(scroll)
	root_v.add_child(scroll)

	_recent_vbox = VBoxContainer.new()
	_recent_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recent_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_recent_vbox)

	var ctx_info: Label = Label.new()
	ctx_info.text = "Хранилище контекстов: %s (можно изменить в Настройках)" % ProjectModeManager.get_contexts_root_dir()
	ctx_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctx_info.add_theme_font_size_override("font_size", maxi(10, CommonStyle.caption_font_size() - 1))
	ctx_info.add_theme_color_override("font_color", pal["text_muted"])
	root_v.add_child(ctx_info)

func open_modal() -> void:
	_is_closing = false
	if project_manager != null:
		project_manager.sync_from_shared_registry()
	_build_shell()
	if project_manager != null and _path_edit != null:
		var init_p: String = project_manager.active_project_dir if project_manager.is_active else project_manager.get_target_default_or_last_dir()
		_path_edit.text = init_p
	if _exit_btn != null and project_manager != null:
		_exit_btn.visible = project_manager.is_active
	_refresh_recent_list()
	visible = true
	resize_modal()
	CommonStyle.animate_modal_open(_backdrop, _panel)

func close_modal() -> void:
	if _is_closing or not visible:
		return
	_is_closing = true
	if _panel == null or not is_instance_valid(_panel):
		_is_closing = false
		visible = false
		return
	CommonStyle.animate_modal_close(_backdrop, _panel, func():
		_is_closing = false
		visible = false
	)

func apply_theme() -> void:
	if _panel != null and is_instance_valid(_panel):
		resize_modal()
		_refresh_recent_list()

func resize_modal() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		return
	position = Vector2.ZERO
	size = vp
	if _backdrop != null and is_instance_valid(_backdrop):
		_backdrop.position = Vector2.ZERO
		_backdrop.size = vp
	var pal: Dictionary = ThemeManager.get_palette()
	var is_narrow: bool = vp.x < 600.0
	var pad: int = 10 if is_narrow else 16
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = pal["bg_canvas"]
	sb.border_color = pal["border"]
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", sb)
	var kb_h: float = CommonStyle.get_virtual_keyboard_height_ui(self)
	var top_safe: float = float(CommonStyle.get_top_safe_inset_ui(self))
	var usable_h: float = maxf(200.0, vp.y - kb_h - top_safe)
	var w: float = minf(ModalsStyle.compute_modal_width(vp.x), 720.0)
	var h: float = minf(ModalsStyle.compute_modal_max_height(usable_h, kb_h), maxf(420.0, floorf(usable_h * 0.78)))
	_panel.position = Vector2(maxf(4.0, floorf((vp.x - w) * 0.5)), top_safe + maxf(0.0, floorf((usable_h - h) * 0.5)))
	_panel.size = Vector2(w, h)
	_panel.pivot_offset = Vector2(w * 0.5, h * 0.5)

func _input(event: InputEvent) -> void:
	if not visible or _is_closing:
		return
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		close_modal()
		get_viewport().set_input_as_handled()

func _confirm_typed_path() -> void:
	if _path_edit == null:
		return
	var p: String = _path_edit.text.strip_edges()
	if p == "":
		p = ProjectModeManager.get_default_project_dir()
	close_modal()
	project_selected.emit(p)

func _open_native_dir_dialog() -> void:
	if _dir_dialog != null and is_instance_valid(_dir_dialog):
		_dir_dialog.queue_free()
	_dir_dialog = FileDialog.new()
	_dir_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dir_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_dir_dialog.use_native_dialog = true
	_dir_dialog.title = "Выберите папку проекта"
	var start_dir: String = _path_edit.text.strip_edges() if _path_edit != null else ""
	if start_dir == "" or not DirAccess.dir_exists_absolute(start_dir):
		start_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if start_dir != "" and DirAccess.dir_exists_absolute(start_dir):
		_dir_dialog.current_dir = start_dir
	_dir_dialog.dir_selected.connect(func(chosen_dir: String):
		if _path_edit != null and is_instance_valid(_path_edit):
			_path_edit.text = chosen_dir
		close_modal()
		project_selected.emit(chosen_dir)
	)
	add_child(_dir_dialog)
	_dir_dialog.popup_centered_ratio(0.72)

func _refresh_recent_list() -> void:
	if _recent_vbox == null or project_manager == null:
		return
	for ch in _recent_vbox.get_children():
		_recent_vbox.remove_child(ch)
		ch.queue_free()
	var pal: Dictionary = ThemeManager.get_palette()
	if project_manager.recent_projects.is_empty():
		var emp: Label = Label.new()
		emp.text = "Недавних проектов пока нет. Выберите папку выше или откройте «Проект по умолчанию»."
		emp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		emp.add_theme_color_override("font_color", pal["text_muted"])
		_recent_vbox.add_child(emp)
		return
	for p_dir in project_manager.recent_projects:
		var is_cur: bool = project_manager.is_active and p_dir == project_manager.active_project_dir
		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var csb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["accent"] if is_cur else pal["border"], 2 if is_cur else 1, 8, 8, 6)
		card.add_theme_stylebox_override("panel", csb)

		var row: HBoxContainer = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 6)

		var parts: PackedStringArray = p_dir.split("/", false)
		var short_nm: String = parts[parts.size() - 1] if parts.size() > 0 else p_dir
		var tags: Array[String] = []
		if is_cur:
			tags.append("активен")
		if ProjectModeManager.has_agents_md(p_dir):
			tags.append("AGENTS.md")
		if ProjectModeManager.has_saved_project_context(p_dir):
			tags.append("есть история")
		var suffix: String = (" · " + ", ".join(tags)) if not tags.is_empty() else ""

		var pick_btn: Button = Button.new()
		pick_btn.flat = true
		pick_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick_btn.clip_text = true
		pick_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pick_btn.text = "%s%s\n%s" % [short_nm, suffix, p_dir]
		pick_btn.tooltip_text = p_dir
		pick_btn.add_theme_color_override("font_color", pal["accent"] if is_cur else pal["text"])
		IconManager.apply_button_icon(pick_btn, "folder_code", 16, pal["accent"] if is_cur else pal["text_muted"])
		var target_p: String = p_dir
		pick_btn.pressed.connect(func():
			close_modal()
			project_selected.emit(target_p)
		)
		row.add_child(pick_btn)

		var rm_btn: Button = Button.new()
		rm_btn.text = ""
		rm_btn.custom_minimum_size = Vector2(30, 30)
		rm_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rm_btn.tooltip_text = "Убрать из списка недавних (файлы на диске не удаляются)"
		IconManager.apply_button_icon(rm_btn, "close", 14, pal["text_muted"])
		rm_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rm_btn.pressed.connect(func():
			project_manager.remove_recent_project(target_p)
			_refresh_recent_list()
		)
		row.add_child(rm_btn)

		card.add_child(row)
		_recent_vbox.add_child(card)

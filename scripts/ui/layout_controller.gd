class_name LayoutController
extends RefCounted

var host: Control
var ui: Dictionary = {}
var is_mobile_view: bool = false
var is_compact_bar: bool = false
var current_font_size: int = 14
var current_scale_factor: float = 1.0

# Минимальная высота блока карты и статуса при сужении окна
const MIN_TOP_BLOCK_HEIGHT: float = 210.0

# Кэш состояний для оптимизации ресайза
var _last_is_mobile_view: Variant = null
var _last_font_size: int = -1
var ui_pixel_mult: float = 1.0
var _last_btn_h: float = -1.0
var _last_scale_factor: float = -1.0
var _win_scale_configured: bool = false

func _init(p_host: Control, p_ui: Dictionary) -> void:
	host = p_host
	ui = p_ui

func compute_effective_scale(win: Window, win_size: Vector2i, mobile_layout: bool) -> float:
	var is_touch_os: bool = OS.has_feature("android") or OS.has_feature("ios")
	var scr: int = win.current_screen if win != null else DisplayServer.SCREEN_PRIMARY
	var os_scale: float = maxf(1.0, DisplayServer.screen_get_scale(scr))
	var screen_dpi: int = DisplayServer.screen_get_dpi(scr)
	var base_auto: float = 1.0
	if is_touch_os:
		# На смартфоне/планшете базовый масштаб зависит ТОЛЬКО от инвариантной короткой стороны экрана и DPI.
		# Благодаря этому поворот портрет <-> альбом НЕ меняет content_scale_factor и размер шрифта (если пользовательские % равны),
		# полностью устраняя сброс FreeType-атласа, пересборку всей ленты и многосекундные фризы при смене ориентации!
		var dpi_scale: float = clampf(float(screen_dpi) / 160.0, 1.0, 3.5) if screen_dpi > 60 else 2.0
		var scr_sz: Vector2i = DisplayServer.screen_get_size(scr)
		var short_side: float = float(mini(scr_sz.x, scr_sz.y)) if (scr_sz.x > 0 and scr_sz.y > 0) else float(mini(win_size.x, win_size.y))
		var fit_scale: float = short_side / 400.0
		base_auto = clampf(lerpf(fit_scale, dpi_scale, 0.35), 1.0, 3.25)
	else:
		# На ПК учитываем реальный масштаб ОС и DPI монитора + размер окна, привязывая к чётким шагам 0.25 (без мыла!)
		var dpi_scale: float = clampf(float(screen_dpi) / 96.0, 1.0, 2.5) if screen_dpi > 60 else 1.0
		var native_density: float = clampf(maxf(os_scale, dpi_scale), 1.0, 2.5)
		var logical_w: float = float(win_size.x) / native_density
		var size_adj: float = 1.0
		if logical_w < 840.0:
			size_adj = clampf(logical_w / 860.0, 0.85, 1.0)
		elif logical_w > 1920.0:
			size_adj = 1.15
		base_auto = clampf(roundf(native_density * size_adj * 4.0) / 4.0, 0.75, 2.5)
	var user_mult: float = ThemeManager.ui_scale_portrait if mobile_layout else ThemeManager.ui_scale_landscape
	var final_scale: float = base_auto * user_mult
	# Квантизуем шаг 0.05 на всех ОС (чёткий FreeType и минимум перестроек атласа при ресайзе/повороте)
	final_scale = roundf(final_scale * 20.0) / 20.0
	return clampf(final_scale, 0.65, 3.40)

func update_layout(current_mode: String, quest_active: bool, is_generating: bool, quest, settings_drawer, on_rebuild_narrative: Callable) -> void:
	if not ui.has("narrative_box") or not ui.has("map_panel"):
		return
	var win: Window = host.get_window()
	var win_size: Vector2i = win.size
	var is_touch_os: bool = OS.has_feature("android") or OS.has_feature("ios")
	var is_macos: bool = OS.has_feature("macos")

	# Включаем попиксельную привязку трансформов, но НЕ вершин (snap_2d_vertices_to_pixel = false сохраняет субпиксельный кернинг глифов и гладкие кривые на ПК!)
	win.snap_2d_transforms_to_pixel = true
	win.snap_2d_vertices_to_pixel = false

	# Определяем портретный/узкий режим: на мобильных поворот в альбомный (width > height) сразу даёт широкий макет
	var scr_i: int = win.current_screen if win != null else DisplayServer.SCREEN_PRIMARY
	var os_scale: float = maxf(1.0, DisplayServer.screen_get_scale(scr_i))
	var est_density: float = os_scale
	if not is_touch_os:
		var dpi_i: int = DisplayServer.screen_get_dpi(scr_i)
		if dpi_i > 60:
			est_density = maxf(est_density, float(dpi_i) / 96.0)
		var cal_dpi: int = dpi_i if dpi_i > 48 else 96
		if cal_dpi != ThemeManager._last_calibrated_dpi or absf(est_density - ThemeManager._last_calibrated_scale) > 0.08:
			ThemeManager.recalibrate_fonts_for_display(cal_dpi, est_density)
	var est_logical_w: float = float(win_size.x) / maxf(est_density, 1.0)
	if is_touch_os:
		# Защита от первого кадра на Android, пока окно ещё не приняло портретный размер экрана
		var scr_sz: Vector2i = DisplayServer.screen_get_size(scr_i)
		if win_size == Vector2i(1200, 800) and scr_sz.x > 0 and scr_sz.y > 0:
			win_size = scr_sz
		var scr_ori: int = DisplayServer.screen_get_orientation(scr_i)
		if scr_ori == DisplayServer.SCREEN_PORTRAIT or scr_ori == DisplayServer.SCREEN_REVERSE_PORTRAIT:
			is_mobile_view = true
		else:
			is_mobile_view = (win_size.x < win_size.y)
	else:
		is_mobile_view = (win_size.x < win_size.y or est_logical_w < 740.0)

	# 1. КРИСТАЛЬНО ЧЁТКОЕ МАСШТАБИРОВАНИЕ ШРИФТОВ БЕЗ МЫЛА:
	# На Windows/Linux держим content_scale_factor = 1.0 (родная сетка 1:1 физических пикселей)
	# и масштабируем целые размеры шрифтов и элементов напрямую через effective_ui_scale.
	# На macOS Retina используем целый content_scale_factor (1.0 или 2.0), на мобильных — DPI scale.
	var effective_scale: float = compute_effective_scale(win, win_size, is_mobile_view)
	var target_win_scale: float = 1.0
	if is_touch_os:
		target_win_scale = effective_scale
	elif is_macos:
		target_win_scale = maxf(1.0, roundf(os_scale))
	else:
		target_win_scale = 1.0

	ui_pixel_mult = clampf(effective_scale / maxf(target_win_scale, 0.5), 0.70, 3.0)
	if not _win_scale_configured:
		_win_scale_configured = true
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
		win.content_scale_size = Vector2i(0, 0)
	if absf(target_win_scale - _last_scale_factor) > 0.015:
		_last_scale_factor = target_win_scale
		current_scale_factor = target_win_scale
		if absf(win.content_scale_factor - target_win_scale) > 0.015:
			win.content_scale_factor = target_win_scale

	if is_mobile_view != _last_is_mobile_view:
		_last_is_mobile_view = is_mobile_view
		# Переподключение панелей только при смене ориентации
		if ui["map_panel"].get_parent():
			ui["map_panel"].get_parent().remove_child(ui["map_panel"])
		if ui["char_panel"].get_parent():
			ui["char_panel"].get_parent().remove_child(ui["char_panel"])
		if is_mobile_view:
			ui["mobile_top_row"].add_child(ui["map_panel"])
			ui["mobile_top_row"].add_child(ui["char_panel"])
		else:
			ui["desktop_right_vbox"].add_child(ui["map_panel"])
			ui["desktop_right_vbox"].add_child(ui["char_panel"])

	var vp: Vector2 = Vector2(
		maxf(320.0, float(win_size.x) / maxf(current_scale_factor, 0.5)),
		maxf(320.0, float(win_size.y) / maxf(current_scale_factor, 0.5))
	)
	var logical_vp_x: float = vp.x / maxf(ui_pixel_mult, 0.5)

	is_compact_bar = is_mobile_view or (logical_vp_x < 920.0)
	if ui.has("left_vbox"):
		ui["left_vbox"].custom_minimum_size = Vector2(0, 0)

	# 2. ЦЕЛЫЙ НАТИВНЫЙ РАЗМЕР ШРИФТА (на мобильных инвариантен к повороту экрана — без фриза и без пересборки ленты!)
	var base_pt: float = 15.0 if (is_touch_os or is_mobile_view) else 14.0
	current_font_size = clampi(int(roundf(base_pt * ui_pixel_mult)), 13, 40)
	var font_changed: bool = (current_font_size != _last_font_size)
	if font_changed:
		_last_font_size = current_font_size
		ThemeManager.last_font_size = current_font_size
		host.theme.default_font_size = current_font_size
		host.theme.set_font_size("font_size", "Button", current_font_size)
		host.theme.set_font_size("font_size", "CheckBox", current_font_size)
		host.theme.set_font_size("font_size", "Label", current_font_size)
		host.theme.set_font_size("font_size", "LineEdit", current_font_size)
		host.theme.set_font_size("font_size", "TextEdit", current_font_size)
		host.theme.set_font_size("font_size", "CodeEdit", current_font_size)
		host.theme.set_font_size("font_size", "OptionButton", current_font_size)
		host.theme.set_font_size("font_size", "PopupMenu", current_font_size)
		host.theme.set_font_size("font_size", "CheckButton", current_font_size)
		host.theme.set_font_size("font_size", "SpinBox", current_font_size)
		host.theme.set_font_size("font_size", "TabBar", current_font_size)
		host.theme.set_font_size("font_size", "MenuButton", current_font_size)
		host.theme.set_font_size("font_size", "TooltipLabel", CommonStyle.caption_font_size())
		ui["narrative_box"].add_theme_font_size_override("normal_font_size", current_font_size)
		ui["narrative_box"].add_theme_font_size_override("bold_font_size", current_font_size)
		ui["narrative_box"].add_theme_font_size_override("italics_font_size", current_font_size)
		ui["narrative_box"].add_theme_font_size_override("bold_italics_font_size", current_font_size)
		ui["narrative_box"].add_theme_font_size_override("mono_font_size", current_font_size)
		if ui.has("welcome_title_lbl") and ui["welcome_title_lbl"] is Label:
			(ui["welcome_title_lbl"] as Label).add_theme_font_size_override("font_size", CommonStyle.ui_font_size(2, 16))
		if host != null and host.get("sandbox_manager") != null and host.get("sandbox_manager").has_method("apply_theme"):
			host.get("sandbox_manager").call("apply_theme")
		on_rebuild_narrative.call_deferred()

	# 3. КОМПАКТНАЯ ВЫСОТА ЭЛЕМЕНТОВ ВЕРХНЕЙ ПАНЕЛИ И ПОЛЯ ВВОДА
	var raw_btn_h: float = (34.0 if is_touch_os else 30.0) if is_mobile_view else 28.0
	var base_btn_h: float = roundf(raw_btn_h * ui_pixel_mult)
	var compact_font: int = CommonStyle.caption_font_size()
	if absf(base_btn_h - _last_btn_h) > 0.5 or font_changed:
		_last_btn_h = base_btn_h
		var pad_h: float = roundf(6.0 * ui_pixel_mult)
		ui["smart_bar_button"].custom_minimum_size.y = base_btn_h
		ui["mode_chat_btn"].custom_minimum_size.y = base_btn_h
		ui["mode_game_btn"].custom_minimum_size.y = base_btn_h
		if ui.has("settings_btn"):
			ui["settings_btn"].custom_minimum_size.y = base_btn_h
		if ui.has("send_button") and ui["send_button"] is Button:
			(ui["send_button"] as Button).add_theme_font_size_override("font_size", CommonStyle.ui_font_size(1, 16))
		if host != null and host.has_method("_on_input_text_changed"):
			host.call_deferred("_on_input_text_changed")

	# Компактный шрифт и перенос до 3 строк без обрезки для модели и статусов
	ui["smart_bar_button"].add_theme_font_size_override("font_size", compact_font)
	ui["smart_bar_button"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui["smart_bar_button"].clip_text = false
	ui["mode_chat_btn"].add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-1, 13))
	ui["mode_game_btn"].add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-1, 13))
	if ui.has("sb_tokens_label"):
		ui["sb_tokens_label"].add_theme_font_size_override("font_size", compact_font)
	if ui.has("cutout_time_lbl"):
		ui["cutout_time_lbl"].add_theme_font_size_override("font_size", compact_font)
	if ui.has("cutout_right_lbl"):
		ui["cutout_right_lbl"].add_theme_font_size_override("font_size", compact_font)
	if ui.has("live_status_label"):
		ui["live_status_label"].add_theme_font_size_override("font_size", compact_font)
		ui["live_status_label"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ui["live_status_label"].clip_text = false
		ui["live_status_label"].max_lines_visible = 3
	if ui.has("sb_update_status"):
		ui["sb_update_status"].add_theme_font_size_override("font_size", compact_font)
		ui["sb_update_status"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ui["sb_update_status"].clip_text = false
	if ui.has("sb_bg_status"):
		ui["sb_bg_status"].add_theme_font_size_override("font_size", compact_font)
		ui["sb_bg_status"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ui["sb_bg_status"].clip_text = false
		ui["sb_bg_status"].max_lines_visible = 3

	# Адаптация ширин без переполнения при любом масштабе (даже 160% на узких экранах)
	var icon_w: float = roundf(32.0 * ui_pixel_mult)
	ui["mode_chat_btn"].custom_minimum_size.x = 0.0
	ui["mode_game_btn"].custom_minimum_size.x = 0.0
	ui["smart_bar_button"].custom_minimum_size.x = 48.0
	if ui.has("settings_btn"):
		ui["settings_btn"].custom_minimum_size.x = icon_w
	for hidden_key in ["vendors_btn", "mcp_btn", "theme_btn", "sb_update_status", "sb_tokens_label"]:
		if ui.has(hidden_key):
			ui[hidden_key].visible = false
	for vis_key in ["fast_mode_btn", "web_search_btn", "attach_file_btn", "send_button"]:
		if ui.has(vis_key):
			ui[vis_key].visible = true
	if is_compact_bar:
		ui["mode_chat_btn"].text = "" if logical_vp_x < 460.0 else "Чат"
		ui["mode_game_btn"].text = "" if logical_vp_x < 460.0 else "Игра"
	else:
		ui["mode_chat_btn"].text = "Чат"
		ui["mode_game_btn"].text = "Игра"
	if ui.has("copy_all_button") and ui["copy_all_button"] is Button:
		var cp_b: Button = ui["copy_all_button"] as Button
		cp_b.text = ""
		cp_b.custom_minimum_size = Vector2(maxf(32.0, icon_w), maxf(28.0, base_btn_h))

	# Перестроение settings_drawer планируется отложенно из Main без синхронного подвисания

	# 4. ПОЗИЦИОНИРОВАНИЕ
	var is_sandbox_on: bool = ui.has("sandbox_panel") and ui["sandbox_panel"].visible
	var is_game: bool = (current_mode == "game") and not is_sandbox_on
	if ui.has("quest_preset_buttons_box") and ui["quest_preset_buttons_box"] is GridContainer:
		(ui["quest_preset_buttons_box"] as GridContainer).columns = 1 if (is_mobile_view or logical_vp_x < 680.0) else 2
	if ui.has("welcome_actions_grid") and ui["welcome_actions_grid"] is GridContainer:
		(ui["welcome_actions_grid"] as GridContainer).columns = 1 if (is_mobile_view or logical_vp_x < 680.0) else 3
	if is_mobile_view:
		ui["desktop_right_vbox"].visible = false
		ui["mobile_top_row"].visible = is_game
		var top_h: float = LayoutStyle.get_mobile_top_panel_height(vp.y)
		ui["mobile_top_row"].custom_minimum_size = Vector2(0, top_h)
		ui["map_panel"].custom_minimum_size = Vector2(0, top_h)
		ui["map_panel"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui["map_panel"].size_flags_stretch_ratio = 1.0
		ui["map_panel"].size_flags_vertical = Control.SIZE_EXPAND_FILL
		ui["char_panel"].custom_minimum_size = Vector2(0, top_h)
		ui["char_panel"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui["char_panel"].size_flags_stretch_ratio = 1.0
		ui["char_panel"].size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		var max_right_w: float = maxf(LayoutStyle.DESKTOP_RIGHT_MIN_W, minf(LayoutStyle.DESKTOP_RIGHT_MAX_W * ui_pixel_mult, vp.x * 0.36))
		var right_w: int = int(clampf(vp.x * LayoutStyle.DESKTOP_RIGHT_PANEL_RATIO, LayoutStyle.DESKTOP_RIGHT_MIN_W, max_right_w))
		var map_h: int = int(clampf(vp.y * LayoutStyle.DESKTOP_MAP_HEIGHT_RATIO, LayoutStyle.DESKTOP_MAP_MIN_H, minf(LayoutStyle.DESKTOP_MAP_MAX_H * ui_pixel_mult, vp.y * 0.42)))
		ui["mobile_top_row"].visible = false
		ui["desktop_right_vbox"].visible = is_game
		ui["desktop_right_vbox"].custom_minimum_size = Vector2(right_w, 0)
		ui["map_panel"].custom_minimum_size = Vector2(right_w, map_h)
		ui["char_panel"].custom_minimum_size = Vector2(0, 0)
		ui["char_panel"].size_flags_vertical = Control.SIZE_EXPAND_FILL
		ui["desktop_split"].split_offset = int(maxf(220.0, vp.x - right_w - 28.0))

	GameStyle.style_character_panel(ui["char_panel"], is_mobile_view)
	update_choices_scroll_height()
	update_setting_input_height()
	ui["map_view"].queue_redraw()
	if host != null and host.has_method("_sync_feed_spacers"):
		host.call_deferred("_sync_feed_spacers")

func update_choices_scroll_height() -> void:
	if not ui.has("choices_scroll") or not ui.has("choices_container"):
		return
	var sc: ScrollContainer = ui["choices_scroll"]
	var cc: Control = ui["choices_container"]
	# Прижимаем кнопки вариантов к нижней границе области (над полем ввода), оставляя свободное пространство сверху
	cc.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	if cc is BoxContainer:
		(cc as BoxContainer).alignment = BoxContainer.ALIGNMENT_END
	var ref_h: float = host.get_viewport_rect().size.y
	if ui.has("left_stage") and ui["left_stage"] is Control:
		var ls_h: float = (ui["left_stage"] as Control).size.y
		if ls_h > 120.0:
			ref_h = ls_h
	if ref_h < 120.0:
		return
	var max_h: float = LayoutStyle.get_choices_max_height(ref_h)
	var content_h: float = cc.get_combined_minimum_size().y
	if not cc.visible or cc.get_child_count() == 0 or content_h <= 1.0:
		sc.custom_minimum_size.y = 0.0
	else:
		sc.custom_minimum_size.y = minf(ceilf(content_h + 6.0), max_h)
	if host != null and host.has_method("_sync_feed_spacers"):
		host.call("_sync_feed_spacers")
		host.call_deferred("_sync_feed_spacers")

func update_setting_input_height() -> void:
	if not ui.has("welcome_scroll") or not ui.has("setting_text_edit") or not ui.has("welcome_panel"):
		return
	var scroll: ScrollContainer = ui["welcome_scroll"]
	var panel: VBoxContainer = ui["welcome_panel"]
	var edit: TextEdit = ui["setting_text_edit"]
	var avail: float = scroll.size.y
	if avail < 80.0:
		return
	var min_edit_h: float = 80.0 if not is_mobile_view else 95.0
	var separation: int = panel.get_theme_constant("separation")
	var other_h: float = 0.0
	var visible_count: int = 0
	for child in panel.get_children():
		if child == edit or not (child is Control):
			continue
		var ctrl: Control = child
		if ctrl.visible:
			other_h += ctrl.get_combined_minimum_size().y
			visible_count += 1
	other_h += separation * visible_count
	var target_h: float = maxf(min_edit_h, avail - other_h - 16.0)
	if absf(edit.custom_minimum_size.y - target_h) > 1.0:
		edit.custom_minimum_size.y = target_h

func _style_mode_btn(btn: Button, active: bool) -> void:
	if btn == null:
		return
	btn.modulate = Color.WHITE
	var pal: Dictionary = ThemeManager.get_palette()
	var ac: Color = pal["accent"]
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(
		Color(ac.r, ac.g, ac.b, 0.16 if ThemeManager.is_dark() else 0.12) if active else pal["bg_subtle"],
		ac if active else pal["border"],
		2 if active else 1,
		8, 9, 4
	)
	btn.add_theme_color_override("font_color", ac if active else pal["text_muted"])
	btn.add_theme_color_override("font_hover_color", ac if active else pal["text"])
	btn.add_theme_color_override("font_pressed_color", ac if active else pal["text"])
	btn.add_theme_stylebox_override("normal", sb)
	var hv: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	hv.bg_color = pal["bg_hover"]
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)

func get_input_button_metrics() -> Dictionary:
	var compact_font: int = CommonStyle.caption_font_size()
	var sep_v: float = 2.0
	var est_line_h: float = ceilf(float(current_font_size) * 1.30)
	var min_3_lines_h: float = roundf(3.0 * est_line_h + 8.0)
	var min_2_rows_h: float = roundf(maxf(24.0, float(compact_font) + 8.0) * 2.0 + sep_v)
	var base_stack_h: float = maxf(min_3_lines_h, min_2_rows_h)
	var row_btn_h: float = floorf((base_stack_h - sep_v) / 2.0)
	var stack_h: float = row_btn_h * 2.0 + sep_v
	return {"small_btn_h": row_btn_h, "stack_h": stack_h}

func get_input_stack_height() -> float:
	return float(get_input_button_metrics()["stack_h"])

func update_input_actions_grid(base_input_h: float) -> float:
	var sep: float = 4.0
	var is_touch: bool = OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()
	var btn_sz: float = roundf(clampf((36.0 if is_touch else 32.0) * ui_pixel_mult, 30.0, 44.0))
	var cols: int = 2
	var rows: int = 2
	# Предпочтительно 1 столбец (4 строки), если базовая высота поля ввода позволяет;
	# иначе 2 столбца (2×2), а при малой базовой высоте — все 4 кнопки в 1 строку
	if base_input_h >= 4.0 * btn_sz + 3.0 * sep - 6.0:
		cols = 1
		rows = 4
	elif base_input_h >= 2.0 * btn_sz + sep - 6.0:
		cols = 2
		rows = 2
	else:
		cols = 4
		rows = 1
	if ui.has("input_actions_grid") and ui["input_actions_grid"] is GridContainer:
		var grid: GridContainer = ui["input_actions_grid"] as GridContainer
		if grid.columns != cols:
			grid.columns = cols
		grid.add_theme_constant_override("h_separation", int(sep))
		grid.add_theme_constant_override("v_separation", int(sep))
	for bk in ["fast_mode_btn", "web_search_btn", "attach_file_btn", "send_button"]:
		if ui.has(bk) and ui[bk] is Button:
			var b: Button = ui[bk] as Button
			if absf(b.custom_minimum_size.x - btn_sz) > 0.5 or absf(b.custom_minimum_size.y - btn_sz) > 0.5:
				b.custom_minimum_size = Vector2(btn_sz, btn_sz)
	return float(rows) * btn_sz + float(rows - 1) * sep

func apply_floating_bar_styles() -> void:
	if ui.has("smart_bar_panel") and ui["smart_bar_panel"] is PanelContainer:
		(ui["smart_bar_panel"] as PanelContainer).add_theme_stylebox_override("panel", LayoutStyle.create_floating_top_bar_style())
	if ui.has("bottom_dock_panel") and ui["bottom_dock_panel"] is PanelContainer:
		(ui["bottom_dock_panel"] as PanelContainer).add_theme_stylebox_override("panel", LayoutStyle.create_floating_bottom_dock_style())
	if ui.has("input_text_edit") and ui["input_text_edit"] is TextEdit:
		var te_s: TextEdit = ui["input_text_edit"] as TextEdit
		te_s.add_theme_stylebox_override("normal", LayoutStyle.create_compact_input_style(false))
		te_s.add_theme_stylebox_override("focus", LayoutStyle.create_compact_input_style(true))
	if ui.has("char_panel") and ui["char_panel"] is Control:
		GameStyle.style_character_panel(ui["char_panel"], is_mobile_view)

func apply_mode_visibility(mode: String, is_generating: bool, quest_active: bool, sandbox_active: bool = false) -> void:
	var is_game: bool = (mode == "game")
	var show_sandbox: bool = (is_game and sandbox_active)
	var show_rpg_panels: bool = (is_game and not show_sandbox)
	_style_mode_btn(ui["mode_chat_btn"], mode == "chat")
	_style_mode_btn(ui["mode_game_btn"], mode == "game")
	var show_welcome: bool = (is_game and not quest_active and not is_generating and not show_sandbox)
	if ui.has("sandbox_panel"):
		ui["sandbox_panel"].visible = show_sandbox
	if ui.has("welcome_scroll"):
		ui["welcome_scroll"].visible = show_welcome
	if ui.has("welcome_panel"):
		ui["welcome_panel"].visible = show_welcome
	if ui.has("messages_scroll"):
		ui["messages_scroll"].visible = (not show_welcome and not show_sandbox)
	var show_choices: bool = (is_game and quest_active and not is_generating and not show_sandbox)
	if ui.has("choices_scroll"):
		ui["choices_scroll"].visible = show_choices
	if ui.has("choices_container"):
		ui["choices_container"].visible = show_choices
	if is_mobile_view:
		ui["mobile_top_row"].visible = show_rpg_panels
		ui["desktop_right_vbox"].visible = false
	else:
		ui["mobile_top_row"].visible = false
		ui["desktop_right_vbox"].visible = show_rpg_panels
	var send_hint: String = "(нажмите ✈)" if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else "(Ctrl+Enter — отправить, Enter — новая строка)"
	if show_sandbox:
		ui["input_text_edit"].placeholder_text = "Внести правку в игру песочницы... " + send_hint
	elif is_game:
		ui["input_text_edit"].placeholder_text = "Ваше действие в квесте... " + send_hint
	else:
		ui["input_text_edit"].placeholder_text = "Введите сообщение ассистенту... " + send_hint
	if show_welcome:
		update_setting_input_height()
	if host != null and host.has_method("_sync_feed_spacers"):
		host.call_deferred("_sync_feed_spacers")

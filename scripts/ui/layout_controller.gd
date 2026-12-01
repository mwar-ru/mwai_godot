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
		# На смартфоне/планшете комбинируем физическую плотность экрана (DPI/160) и целевую логическую ширину
		var dpi_scale: float = clampf(float(screen_dpi) / 160.0, 1.0, 3.5) if screen_dpi > 60 else 2.0
		var target_logical_w: float = 400.0 if mobile_layout else 820.0
		var fit_scale: float = float(win_size.x) / target_logical_w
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
	if not is_touch_os:
		# На ПК сохраняем чёткий шаг 0.05 для резкой растеризации шрифтов FreeType
		final_scale = roundf(final_scale * 20.0) / 20.0
	return clampf(final_scale, 0.65, 3.40)

func update_layout(current_mode: String, quest_active: bool, is_generating: bool, quest, settings_drawer, on_rebuild_narrative: Callable) -> void:
	if not ui.has("narrative_box") or not ui.has("map_panel"):
		return
	var win: Window = host.get_window()
	var win_size: Vector2i = win.size
	var is_touch_os: bool = OS.has_feature("android") or OS.has_feature("ios")
	var is_macos: bool = OS.has_feature("macos")

	# Включаем попиксельную привязку 2D-рендера для идеально чётких шрифтов и рамок
	win.snap_2d_transforms_to_pixel = true
	win.snap_2d_vertices_to_pixel = true

	# Определяем портретный/узкий режим: на мобильных поворот в альбомный (width > height) сразу даёт широкий макет
	var scr_i: int = win.current_screen if win != null else DisplayServer.SCREEN_PRIMARY
	var os_scale: float = maxf(1.0, DisplayServer.screen_get_scale(scr_i))
	var est_density: float = os_scale
	if not is_touch_os:
		var dpi_i: int = DisplayServer.screen_get_dpi(scr_i)
		if dpi_i > 60:
			est_density = maxf(est_density, float(dpi_i) / 96.0)
	var est_logical_w: float = float(win_size.x) / maxf(est_density, 1.0)
	if is_touch_os:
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
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	win.content_scale_size = Vector2i(0, 0)
	if absf(target_win_scale - _last_scale_factor) > 0.005:
		_last_scale_factor = target_win_scale
		current_scale_factor = target_win_scale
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

	# 2. ЦЕЛЫЙ НАТИВНЫЙ РАЗМЕР ШРИФТА (чёткая FreeType-растеризация на любом % масштаба Windows)
	var base_pt: float = 15.0 if is_mobile_view else 14.0
	current_font_size = clampi(int(roundf(base_pt * ui_pixel_mult)), 11, 40)
	var font_changed: bool = (current_font_size != _last_font_size)
	if font_changed:
		_last_font_size = current_font_size
		host.theme.default_font_size = current_font_size
		host.theme.set_font_size("font_size", "Button", current_font_size)
		host.theme.set_font_size("font_size", "CheckBox", current_font_size)
		host.theme.set_font_size("font_size", "Label", current_font_size)
		host.theme.set_font_size("font_size", "LineEdit", current_font_size)
		host.theme.set_font_size("font_size", "TextEdit", current_font_size)
		host.theme.set_font_size("font_size", "OptionButton", current_font_size)
		ui["narrative_box"].add_theme_font_size_override("normal_font_size", current_font_size)
		ui["narrative_box"].add_theme_font_size_override("bold_font_size", current_font_size)
		ui["narrative_box"].add_theme_font_size_override("italics_font_size", current_font_size)
		ui["narrative_box"].add_theme_font_size_override("bold_italics_font_size", current_font_size)
		ui["narrative_box"].add_theme_font_size_override("mono_font_size", current_font_size)
		on_rebuild_narrative.call()

	# 3. ПРОПОРЦИОНАЛЬНАЯ ВЫСОТА ЭЛЕМЕНТОВ С УЧЁТОМ ui_pixel_mult
	var raw_btn_h: float = (42.0 if is_touch_os else 36.0) if is_mobile_view else 34.0
	var base_btn_h: float = roundf(raw_btn_h * ui_pixel_mult)
	if absf(base_btn_h - _last_btn_h) > 0.5:
		_last_btn_h = base_btn_h
		var pad_h: float = roundf(6.0 * ui_pixel_mult)
		ui["smart_bar_button"].custom_minimum_size.y = base_btn_h + roundf(2.0 * ui_pixel_mult)
		ui["mode_chat_btn"].custom_minimum_size.y = base_btn_h
		ui["mode_game_btn"].custom_minimum_size.y = base_btn_h
		if ui.has("fast_mode_btn"):
			ui["fast_mode_btn"].custom_minimum_size.y = base_btn_h
		if ui.has("vendors_btn"):
			ui["vendors_btn"].custom_minimum_size.y = base_btn_h
		if ui.has("mcp_btn"):
			ui["mcp_btn"].custom_minimum_size.y = base_btn_h
		if ui.has("settings_btn"):
			ui["settings_btn"].custom_minimum_size.y = base_btn_h
		if ui.has("theme_btn"):
			ui["theme_btn"].custom_minimum_size.y = base_btn_h
		ui["input_text_edit"].custom_minimum_size.y = base_btn_h + pad_h
		ui["send_button"].custom_minimum_size.y = base_btn_h + pad_h
		ui["send_button"].custom_minimum_size.x = base_btn_h + pad_h

	# Адаптация ширин кнопок без жёстких переполнений при сужении окна
	var icon_w: float = roundf(36.0 * ui_pixel_mult)
	ui["mode_chat_btn"].custom_minimum_size.x = 0.0
	ui["mode_game_btn"].custom_minimum_size.x = 0.0
	ui["smart_bar_button"].custom_minimum_size.x = roundf((110.0 if is_compact_bar else 150.0) * ui_pixel_mult)
	if ui.has("fast_mode_btn"):
		ui["fast_mode_btn"].custom_minimum_size.x = 0.0
	if ui.has("web_search_btn"):
		ui["web_search_btn"].custom_minimum_size = Vector2(0.0, base_btn_h)
	if is_compact_bar:
		ui["mode_chat_btn"].text = "💬" if logical_vp_x < 520.0 else "💬 Чат"
		ui["mode_game_btn"].text = "🎮" if logical_vp_x < 520.0 else "🎮 Игра"
		if ui.has("vendors_btn"):
			ui["vendors_btn"].custom_minimum_size.x = icon_w
			ui["vendors_btn"].text = "🔌"
		if ui.has("mcp_btn"):
			ui["mcp_btn"].custom_minimum_size.x = icon_w
			ui["mcp_btn"].text = "🧩"
		if ui.has("settings_btn"):
			ui["settings_btn"].custom_minimum_size.x = icon_w
		if ui.has("theme_btn"):
			ui["theme_btn"].custom_minimum_size.x = icon_w
			ui["theme_btn"].text = ThemeManager.get_mode_label().substr(0, 2).strip_edges()
	else:
		ui["mode_chat_btn"].text = "💬 Чат"
		ui["mode_game_btn"].text = "🎮 Игра"
		if ui.has("vendors_btn"):
			ui["vendors_btn"].custom_minimum_size.x = 0.0
			ui["vendors_btn"].text = "🔌 Провайдеры"
		if ui.has("mcp_btn"):
			ui["mcp_btn"].custom_minimum_size.x = 0.0
			ui["mcp_btn"].text = "🧩 MCP"
		if ui.has("settings_btn"):
			ui["settings_btn"].custom_minimum_size.x = icon_w
		if ui.has("theme_btn"):
			ui["theme_btn"].custom_minimum_size.x = 0.0
			ui["theme_btn"].text = ThemeManager.get_mode_label()

	if settings_drawer and settings_drawer.is_open and font_changed:
		settings_drawer.build_ui()

	# 4. ПОЗИЦИОНИРОВАНИЕ
	var is_sandbox_on: bool = ui.has("sandbox_panel") and ui["sandbox_panel"].visible
	var is_game: bool = (current_mode == "game") and not is_sandbox_on
	if is_mobile_view:
		ui["desktop_right_vbox"].visible = false
		ui["mobile_top_row"].visible = is_game
		var margin_w: float = roundf(16.0 * ui_pixel_mult)
		var sep_w: float = roundf(8.0 * ui_pixel_mult)
		var half_w: int = int(maxf(80.0 * ui_pixel_mult, (vp.x - margin_w - sep_w) * 0.5))
		var top_h: float = maxf(MIN_TOP_BLOCK_HEIGHT * ui_pixel_mult, float(half_w))
		ui["mobile_top_row"].custom_minimum_size = Vector2(0, top_h)
		ui["map_panel"].custom_minimum_size = Vector2(half_w, top_h)
		ui["map_panel"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui["map_panel"].size_flags_vertical = Control.SIZE_EXPAND_FILL
		ui["char_panel"].custom_minimum_size = Vector2(half_w, top_h)
		ui["char_panel"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui["char_panel"].size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		var right_w: int = int(clampf(vp.x * 0.27, 220.0 * ui_pixel_mult, 380.0 * ui_pixel_mult))
		var map_h: int = int(clampf(vp.y * 0.34, 180.0 * ui_pixel_mult, 320.0 * ui_pixel_mult))
		ui["mobile_top_row"].visible = false
		ui["desktop_right_vbox"].visible = is_game
		ui["desktop_right_vbox"].custom_minimum_size = Vector2(right_w, 0)
		ui["map_panel"].custom_minimum_size = Vector2(right_w, map_h)
		ui["char_panel"].custom_minimum_size = Vector2(0, 0)
		ui["char_panel"].size_flags_vertical = Control.SIZE_EXPAND_FILL
		ui["desktop_split"].split_offset = int(vp.x - right_w - roundf(36.0 * ui_pixel_mult))

	update_choices_scroll_height()
	update_setting_input_height()
	ui["map_view"].queue_redraw()

func update_choices_scroll_height() -> void:
	if not ui.has("choices_scroll") or not ui.has("choices_container"):
		return
	var sc: ScrollContainer = ui["choices_scroll"]
	var cc: Control = ui["choices_container"]
	var vp_h: float = host.get_viewport_rect().size.y
	if vp_h < 120.0:
		return
	var max_h: float = maxf(96.0, floorf(vp_h * 0.40))
	var content_h: float = cc.get_combined_minimum_size().y
	if content_h <= 1.0:
		sc.custom_minimum_size.y = 0.0
	else:
		sc.custom_minimum_size.y = minf(content_h + 4.0, max_h)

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
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	if active:
		var ac: Color = pal["accent"]
		sb.bg_color = Color(ac.r, ac.g, ac.b, 0.16 if ThemeManager.is_dark() else 0.12)
		sb.border_color = ac
		sb.set_border_width_all(2)
		btn.add_theme_color_override("font_color", ac)
		btn.add_theme_color_override("font_hover_color", ac)
		btn.add_theme_color_override("font_pressed_color", ac)
	else:
		sb.bg_color = pal["bg_subtle"]
		sb.border_color = pal["border"]
		sb.set_border_width_all(1)
		btn.add_theme_color_override("font_color", pal["text_muted"])
		btn.add_theme_color_override("font_hover_color", pal["text"])
		btn.add_theme_color_override("font_pressed_color", pal["text"])
	btn.add_theme_stylebox_override("normal", sb)
	var hv: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	hv.bg_color = pal["bg_hover"]
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)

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
	if show_sandbox:
		ui["input_text_edit"].placeholder_text = "Внести правку в игру песочницы... (Enter — отправить)"
	elif is_game:
		ui["input_text_edit"].placeholder_text = "Ваше действие в квесте... (Enter — отправить)"
	else:
		ui["input_text_edit"].placeholder_text = "Введите сообщение ассистенту... (Enter — отправить)"
	if show_welcome:
		update_setting_input_height()

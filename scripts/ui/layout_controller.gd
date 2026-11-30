class_name LayoutController
extends RefCounted

var host: Control
var ui: Dictionary = {}
var is_mobile_view: bool = false
var current_font_size: int = 14
var current_scale_factor: float = 1.0

# Минимальная высота блока карты и статуса при сужении окна
const MIN_TOP_BLOCK_HEIGHT: float = 210.0

# Кэш состояний для оптимизации ресайза
var _last_is_mobile_view: Variant = null
var _last_font_size: int = -1
var _last_btn_h: float = -1.0
var _last_scale_factor: float = -1.0

func _init(p_host: Control, p_ui: Dictionary) -> void:
	host = p_host
	ui = p_ui

func compute_effective_scale(win_size: Vector2i, mobile_layout: bool) -> float:
	var is_touch_os: bool = OS.has_feature("android") or OS.has_feature("ios")
	var base_auto: float = 1.0
	if is_touch_os:
		if not mobile_layout:
			# Горизонтальная мобильная вёрстка остаётся крупной и удобной для пальца
			base_auto = clampf(float(win_size.y) / 680.0, 1.0, 1.75)
		else:
			base_auto = clampf(float(win_size.y) / 860.0, 0.95, 2.15)
	else:
		# На ПК используем строго дискретный масштаб (1.0 / 1.25 / 1.5), чтобы шрифты никогда не мылились от дробного скейла
		var short_side: float = minf(float(win_size.x), float(win_size.y))
		if short_side <= 1200.0:
			base_auto = 1.0
		elif short_side <= 1600.0:
			base_auto = 1.25
		else:
			base_auto = 1.5
	var user_mult: float = ThemeManager.ui_scale_portrait if mobile_layout else ThemeManager.ui_scale_landscape
	return clampf(base_auto * user_mult, 0.60, 2.60)

func update_layout(current_mode: String, quest_active: bool, is_generating: bool, quest, settings_drawer, on_rebuild_narrative: Callable) -> void:
	if not ui.has("narrative_box") or not ui.has("map_panel"):
		return
	var win: Window = host.get_window()
	var win_size: Vector2i = win.size

	# Вертикальная ориентация определяется по физическому соотношению сторон окна
	is_mobile_view = (win_size.x < win_size.y or win_size.x < 750)

	# 1. МЯГКОЕ МАСШТАБИРОВАНИЕ ДВИЖКА + РАЗДЕЛЬНЫЙ РУЧНОЙ БАЗОВЫЙ МАСШТАБ
	var target_scale: float = compute_effective_scale(win_size, is_mobile_view)
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	win.content_scale_size = Vector2i(0, 0)
	if absf(target_scale - _last_scale_factor) > 0.005:
		_last_scale_factor = target_scale
		current_scale_factor = target_scale
		win.content_scale_factor = target_scale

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

	# 2. БАЗОВЫЙ РАЗМЕР ШРИФТА: компактный 14px для горизонтального ПК и 18px для вертикального
	current_font_size = 18 if is_mobile_view else 14
	var font_changed: bool = (current_font_size != _last_font_size)
	if font_changed:
		_last_font_size = current_font_size
		host.theme.set_font_size("font_size", "Button", current_font_size)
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

	# 3. ВЫСОТА ЭЛЕМЕНТОВ (1-строчный smart_bar_button и аккуратные кнопки)
	var base_btn_h: float = 44.0 if is_mobile_view else 34.0
	if absf(base_btn_h - _last_btn_h) > 0.5:
		_last_btn_h = base_btn_h
		ui["smart_bar_button"].custom_minimum_size.y = base_btn_h + 2.0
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
		ui["input_text_edit"].custom_minimum_size.y = base_btn_h + 6.0
		ui["send_button"].custom_minimum_size.y = base_btn_h + 6.0
		ui["send_button"].custom_minimum_size.x = base_btn_h + 6.0

	# Адаптация ширин кнопок
	if is_mobile_view:
		ui["mode_chat_btn"].custom_minimum_size.x = 78.0
		ui["mode_game_btn"].custom_minimum_size.x = 78.0
		ui["smart_bar_button"].custom_minimum_size.x = 100.0
		if ui.has("fast_mode_btn"):
			ui["fast_mode_btn"].custom_minimum_size.x = 128.0
		if ui.has("vendors_btn"):
			ui["vendors_btn"].custom_minimum_size.x = 42.0
			ui["vendors_btn"].text = "🔌"
		if ui.has("mcp_btn"):
			ui["mcp_btn"].custom_minimum_size.x = 42.0
			ui["mcp_btn"].text = "🧩"
		if ui.has("settings_btn"):
			ui["settings_btn"].custom_minimum_size.x = 42.0
		if ui.has("theme_btn"):
			ui["theme_btn"].custom_minimum_size.x = 42.0
	else:
		ui["mode_chat_btn"].custom_minimum_size.x = 92.0
		ui["mode_game_btn"].custom_minimum_size.x = 92.0
		ui["smart_bar_button"].custom_minimum_size.x = 160.0
		if ui.has("fast_mode_btn"):
			ui["fast_mode_btn"].custom_minimum_size.x = 132.0
		if ui.has("vendors_btn"):
			ui["vendors_btn"].custom_minimum_size.x = 126.0
			ui["vendors_btn"].text = "🔌 Провайдеры"
		if ui.has("mcp_btn"):
			ui["mcp_btn"].custom_minimum_size.x = 86.0
			ui["mcp_btn"].text = "🧩 MCP"
		if ui.has("settings_btn"):
			ui["settings_btn"].custom_minimum_size.x = 38.0
		if ui.has("theme_btn"):
			ui["theme_btn"].custom_minimum_size.x = 102.0

	if settings_drawer and settings_drawer.is_open and font_changed:
		settings_drawer.build_ui()

	# 4. ПОЗИЦИОНИРОВАНИЕ
	var is_game: bool = (current_mode == "game")
	if is_mobile_view:
		ui["desktop_right_vbox"].visible = false
		ui["mobile_top_row"].visible = is_game
		var margin_w: float = 16.0
		var sep_w: float = 8.0
		var half_w: int = int(maxf(80.0, (vp.x - margin_w - sep_w) * 0.5))
		var top_h: float = maxf(MIN_TOP_BLOCK_HEIGHT, float(half_w))
		ui["mobile_top_row"].custom_minimum_size = Vector2(0, top_h)
		ui["map_panel"].custom_minimum_size = Vector2(half_w, top_h)
		ui["map_panel"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui["map_panel"].size_flags_vertical = Control.SIZE_EXPAND_FILL
		ui["char_panel"].custom_minimum_size = Vector2(half_w, top_h)
		ui["char_panel"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui["char_panel"].size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		var right_w: int = int(clampf(vp.x * 0.27, 280.0, 420.0))
		var map_h: int = int(clampf(vp.y * 0.34, 200.0, 300.0))
		ui["mobile_top_row"].visible = false
		ui["desktop_right_vbox"].visible = is_game
		ui["desktop_right_vbox"].custom_minimum_size = Vector2(right_w, 0)
		ui["map_panel"].custom_minimum_size = Vector2(right_w, map_h)
		ui["char_panel"].custom_minimum_size = Vector2(0, 0)
		ui["char_panel"].size_flags_vertical = Control.SIZE_EXPAND_FILL
		ui["desktop_split"].split_offset = int(vp.x - right_w - 36.0)

	update_setting_input_height()
	ui["map_view"].queue_redraw()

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

func apply_mode_visibility(mode: String, is_generating: bool, quest_active: bool) -> void:
	var is_game: bool = (mode == "game")
	_style_mode_btn(ui["mode_chat_btn"], mode == "chat")
	_style_mode_btn(ui["mode_game_btn"], mode == "game")
	var show_welcome: bool = (is_game and not quest_active and not is_generating)
	if ui.has("welcome_scroll"):
		ui["welcome_scroll"].visible = show_welcome
	if ui.has("welcome_panel"):
		ui["welcome_panel"].visible = show_welcome
	if ui.has("messages_scroll"):
		ui["messages_scroll"].visible = not show_welcome
	if ui.has("choices_container"):
		ui["choices_container"].visible = (is_game and quest_active and not is_generating)
	if is_mobile_view:
		ui["mobile_top_row"].visible = is_game
		ui["desktop_right_vbox"].visible = false
	else:
		ui["mobile_top_row"].visible = false
		ui["desktop_right_vbox"].visible = is_game
	ui["input_text_edit"].placeholder_text = "Ваше действие в квесте... (Enter — отправить)" if is_game else "Введите сообщение ассистенту... (Enter — отправить)"
	if show_welcome:
		update_setting_input_height()

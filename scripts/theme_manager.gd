class_name ThemeManager
extends RefCounted

enum ThemeMode { SYSTEM, LIGHT, DARK }

const PREFS_PATH := "user://theme_prefs.cfg"
const UI_SCALE_MIN: float = 0.65
const UI_SCALE_MAX: float = 1.60
const UI_SCALE_STEP: float = 0.05

static var current_mode: int = ThemeMode.SYSTEM
static var ui_scale_landscape: float = 1.0
static var ui_scale_portrait: float = 1.0
static var _resolved_dark: bool = true
static var _theme_initialized: bool = false

const _DARK_PALETTE := {
	"bg_canvas": Color("#11141B"),
	"bg_panel": Color(0.090, 0.106, 0.141, 0.94),
	"bg_subtle": Color("#1E2330"),
	"bg_hover": Color("#262D3E"),
	"border": Color("#2B3345"),
	"accent": Color("#5AA9E6"),
	"text": Color("#EDF0F5"),
	"text_muted": Color("#8B96AC"),
	"map_line": Color(0.353, 0.663, 0.902, 0.55),
	"map_node": Color("#1E2330"),
	"map_label_bg": Color(0.07, 0.08, 0.11, 0.90),
}

const _LIGHT_PALETTE := {
	"bg_canvas": Color("#F7F5F0"),
	"bg_panel": Color(1.0, 0.996, 0.988, 0.93),
	"bg_subtle": Color("#EFECE4"),
	"bg_hover": Color("#E5E0D4"),
	"border": Color("#D8D1C2"),
	"accent": Color("#1D5D9B"),
	"text": Color("#181A1F"),
	"text_muted": Color("#5E6675"),
	"map_line": Color(0.114, 0.365, 0.608, 0.55),
	"map_node": Color("#FFFFFF"),
	"map_label_bg": Color(0.97, 0.96, 0.94, 0.92),
}

static func load_prefs() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(PREFS_PATH) == OK:
		var saved: int = int(cfg.get_value("theme", "mode", ThemeMode.SYSTEM))
		if saved == ThemeMode.SYSTEM or saved == ThemeMode.LIGHT or saved == ThemeMode.DARK:
			current_mode = saved
		ui_scale_landscape = clampf(float(cfg.get_value("ui", "scale_landscape", 1.0)), UI_SCALE_MIN, UI_SCALE_MAX)
		ui_scale_portrait = clampf(float(cfg.get_value("ui", "scale_portrait", 1.0)), UI_SCALE_MIN, UI_SCALE_MAX)
	refresh_system_theme()

static func save_prefs() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("theme", "mode", current_mode)
	cfg.set_value("ui", "scale_landscape", snappedf(ui_scale_landscape, 0.01))
	cfg.set_value("ui", "scale_portrait", snappedf(ui_scale_portrait, 0.01))
	cfg.save(PREFS_PATH)

static func set_ui_scale_landscape(val: float) -> void:
	ui_scale_landscape = snappedf(clampf(val, UI_SCALE_MIN, UI_SCALE_MAX), 0.01)
	save_prefs()

static func set_ui_scale_portrait(val: float) -> void:
	ui_scale_portrait = snappedf(clampf(val, UI_SCALE_MIN, UI_SCALE_MAX), 0.01)
	save_prefs()

static func reset_ui_scales() -> void:
	ui_scale_landscape = 1.0
	ui_scale_portrait = 1.0
	save_prefs()

static func set_mode(mode: int) -> void:
	current_mode = mode
	save_prefs()
	refresh_system_theme()

static func cycle_mode() -> void:
	if current_mode == ThemeMode.SYSTEM:
		set_mode(ThemeMode.LIGHT)
	elif current_mode == ThemeMode.LIGHT:
		set_mode(ThemeMode.DARK)
	else:
		set_mode(ThemeMode.SYSTEM)

static func get_mode_label() -> String:
	if current_mode == ThemeMode.LIGHT:
		return "☀️ Светлая"
	if current_mode == ThemeMode.DARK:
		return "🌙 Тёмная"
	return "🌓 Авто"

static func refresh_system_theme() -> void:
	_theme_initialized = true
	if current_mode == ThemeMode.LIGHT:
		_resolved_dark = false
	elif current_mode == ThemeMode.DARK:
		_resolved_dark = true
	else:
		if DisplayServer.get_name() != "headless" and DisplayServer.is_dark_mode_supported():
			_resolved_dark = DisplayServer.is_dark_mode()
		else:
			_resolved_dark = true

static func is_dark() -> bool:
	if not _theme_initialized:
		refresh_system_theme()
	return _resolved_dark

static func get_palette() -> Dictionary:
	return _DARK_PALETTE if is_dark() else _LIGHT_PALETTE

static func create_theme(font_size: int = 16) -> Theme:
	refresh_system_theme()
	var p: Dictionary = get_palette()
	var th: Theme = Theme.new()
	th.default_font_size = font_size

	for ctrl in ["Button", "Label", "LineEdit", "TextEdit", "OptionButton", "PopupMenu", "CheckBox"]:
		th.set_font_size("font_size", ctrl, font_size)
		th.set_color("font_color", ctrl, p["text"])
		th.set_color("font_hover_color", ctrl, p["text"])
		th.set_color("font_pressed_color", ctrl, p["text"])
		th.set_color("font_focus_color", ctrl, p["text"])
		th.set_color("font_disabled_color", ctrl, p["text_muted"])

	th.set_color("default_color", "RichTextLabel", p["text"])
	th.set_color("font_placeholder_color", "LineEdit", p["text_muted"])
	th.set_color("font_placeholder_color", "TextEdit", p["text_muted"])
	th.set_color("caret_color", "LineEdit", p["accent"])
	th.set_color("caret_color", "TextEdit", p["accent"])

	var sb_panel: StyleBoxFlat = StyleBoxFlat.new()
	sb_panel.bg_color = p["bg_panel"]
	sb_panel.border_color = p["border"]
	sb_panel.set_border_width_all(1)
	sb_panel.set_corner_radius_all(8)
	sb_panel.content_margin_left = 12
	sb_panel.content_margin_right = 12
	sb_panel.content_margin_top = 10
	sb_panel.content_margin_bottom = 10
	th.set_stylebox("panel", "PanelContainer", sb_panel)

	var sb_popup: StyleBoxFlat = sb_panel.duplicate() as StyleBoxFlat
	sb_popup.border_color = p["accent"]
	th.set_stylebox("panel", "PopupMenu", sb_popup)

	var sb_btn: StyleBoxFlat = StyleBoxFlat.new()
	sb_btn.bg_color = p["bg_subtle"]
	sb_btn.border_color = p["border"]
	sb_btn.set_border_width_all(1)
	sb_btn.set_corner_radius_all(8)
	sb_btn.content_margin_left = 14
	sb_btn.content_margin_right = 14
	sb_btn.content_margin_top = 8
	sb_btn.content_margin_bottom = 8
	th.set_stylebox("normal", "Button", sb_btn)
	th.set_stylebox("normal", "OptionButton", sb_btn)

	var sb_btn_hover: StyleBoxFlat = sb_btn.duplicate() as StyleBoxFlat
	sb_btn_hover.bg_color = p["bg_hover"]
	sb_btn_hover.border_color = p["accent"]
	th.set_stylebox("hover", "Button", sb_btn_hover)
	th.set_stylebox("hover", "OptionButton", sb_btn_hover)

	var sb_btn_pressed: StyleBoxFlat = sb_btn_hover.duplicate() as StyleBoxFlat
	sb_btn_pressed.border_width_left = 2
	sb_btn_pressed.border_width_right = 2
	sb_btn_pressed.border_width_top = 2
	sb_btn_pressed.border_width_bottom = 2
	th.set_stylebox("pressed", "Button", sb_btn_pressed)

	var subtle_col: Color = p["bg_subtle"]
	var sb_btn_disabled: StyleBoxFlat = sb_btn.duplicate() as StyleBoxFlat
	sb_btn_disabled.bg_color = Color(subtle_col, 0.55)
	th.set_stylebox("disabled", "Button", sb_btn_disabled)

	var sb_input: StyleBoxFlat = StyleBoxFlat.new()
	sb_input.bg_color = p["bg_canvas"]
	sb_input.border_color = p["border"]
	sb_input.set_border_width_all(1)
	sb_input.set_corner_radius_all(8)
	sb_input.content_margin_left = 12
	sb_input.content_margin_right = 12
	sb_input.content_margin_top = 8
	sb_input.content_margin_bottom = 8
	th.set_stylebox("normal", "LineEdit", sb_input)
	th.set_stylebox("normal", "TextEdit", sb_input)

	var sb_input_focus: StyleBoxFlat = sb_input.duplicate() as StyleBoxFlat
	sb_input_focus.border_color = p["accent"]
	th.set_stylebox("focus", "LineEdit", sb_input_focus)
	th.set_stylebox("focus", "TextEdit", sb_input_focus)

	if DisplayServer.get_name() != "headless":
		RenderingServer.set_default_clear_color(p["bg_canvas"])
	return th

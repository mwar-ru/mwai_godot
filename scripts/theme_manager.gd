class_name ThemeManager
extends RefCounted

enum ThemeMode { SYSTEM, LIGHT, DARK }

static var current_mode: int = ThemeMode.SYSTEM
static var _resolved_dark: bool = true
static var _theme_initialized: bool = false

const _DARK_PALETTE := {
	"bg_canvas": Color("#11141B"),
	"bg_panel": Color("#171B24"),
	"bg_subtle": Color("#1E2330"),
	"border": Color("#272E3E"),
	"accent": Color("#5AA9E6"),
	"text": Color("#EDF0F5"),
	"text_muted": Color("#828DA3"),
	"map_line": Color(0.353, 0.663, 0.902, 0.55),
	"map_node": Color("#1E2330"),
	"map_label_bg": Color(0.07, 0.08, 0.11, 0.90),
}

const _LIGHT_PALETTE := {
	"bg_canvas": Color("#F7F5F0"),
	"bg_panel": Color("#FFFFFF"),
	"bg_subtle": Color("#EFECE4"),
	"border": Color("#DFD9CC"),
	"accent": Color("#1D5D9B"),
	"text": Color("#181A1F"),
	"text_muted": Color("#687080"),
	"map_line": Color(0.114, 0.365, 0.608, 0.55),
	"map_node": Color("#FFFFFF"),
	"map_label_bg": Color(0.97, 0.96, 0.94, 0.92),
}

static func set_mode(mode: int) -> void:
	current_mode = mode
	refresh_system_theme()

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

static func create_theme(font_size: int = 15) -> Theme:
	refresh_system_theme()
	var p := get_palette()
	var th := Theme.new()
	th.default_font_size = font_size

	for ctrl in ["Button", "Label", "LineEdit", "TextEdit", "OptionButton", "PopupMenu"]:
		th.set_font_size("font_size", ctrl, font_size)
		th.set_color("font_color", ctrl, p["text"])

	var sb_panel := StyleBoxFlat.new()
	sb_panel.bg_color = p["bg_panel"]
	sb_panel.border_color = p["border"]
	sb_panel.set_border_width_all(1)
	sb_panel.set_corner_radius_all(8)
	sb_panel.content_margin_left = 14
	sb_panel.content_margin_right = 14
	sb_panel.content_margin_top = 10
	sb_panel.content_margin_bottom = 10
	th.set_stylebox("panel", "PanelContainer", sb_panel)

	var sb_btn := StyleBoxFlat.new()
	sb_btn.bg_color = p["bg_subtle"]
	sb_btn.border_color = p["border"]
	sb_btn.set_border_width_all(1)
	sb_btn.set_corner_radius_all(8)
	sb_btn.content_margin_left = 14
	sb_btn.content_margin_right = 14
	sb_btn.content_margin_top = 8
	sb_btn.content_margin_bottom = 8
	th.set_stylebox("normal", "Button", sb_btn)

	var sb_btn_hover := sb_btn.duplicate()
	sb_btn_hover.border_color = p["accent"]
	th.set_stylebox("hover", "Button", sb_btn_hover)

	var sb_input := StyleBoxFlat.new()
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

	if DisplayServer.get_name() != "headless":
		RenderingServer.set_default_clear_color(p["bg_canvas"])
	return th

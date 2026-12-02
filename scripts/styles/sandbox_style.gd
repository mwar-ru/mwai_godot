class_name SandboxStyle
extends RefCounted

## ============================================================================
## СТИЛЬ СЦЕНЫ ИГРОВОЙ ПЕСОЧНИЦЫ (SANDBOX)
## Настройте размеры карточек, панелей инструментов и оверлея паузы.
## ============================================================================

const TOOLBAR_BUTTON_MIN_H: float = 30.0
const TOOLBAR_RADIUS: int = 8
const CODE_FONT_DELTA: int = -1
const PAUSE_CARD_WIDTH: float = 340.0
const PAUSE_CARD_RADIUS: int = 16
const PAUSE_CARD_PAD_X: int = 20
const PAUSE_CARD_PAD_Y: int = 18
const DIM_OVERLAY_ALPHA: float = 0.62
const PREVIEW_RADIUS: int = 10

static func create_pause_card_style() -> StyleBoxFlat:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	return CommonStyle.make_flat_stylebox(
		pal["bg_panel"],
		pal["border"],
		1,
		PAUSE_CARD_RADIUS,
		PAUSE_CARD_PAD_X,
		PAUSE_CARD_PAD_Y,
		10,
		0.36 if dark else 0.16
	)

static func create_surface_panel_style() -> StyleBoxFlat:
	var pal: Dictionary = ThemeManager.get_palette()
	return CommonStyle.make_flat_stylebox(pal["bg_canvas"], pal["border"], 1, PREVIEW_RADIUS, 8, 8)

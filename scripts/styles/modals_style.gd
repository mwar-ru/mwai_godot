class_name ModalsStyle
extends RefCounted

## ============================================================================
## СТИЛЬ МОДАЛЬНЫХ ОКОН, ШТОРКИ НАСТРОЕК, ВЫБОРА МОДЕЛЕЙ И ПОИСКА
## Централизованные размеры и скругления для всех всплывающих окон.
## ============================================================================

const MODAL_CORNER_RADIUS: int = 14
const POPUP_CORNER_RADIUS: int = 12
const MODAL_PAD_DESKTOP: int = 16
const MODAL_PAD_MOBILE: int = 10
const MODAL_WIDTH_RATIO: float = 0.85
const MODAL_HEIGHT_RATIO: float = 0.85
const MODAL_FULL_WIDTH_THRESHOLD: float = 900.0
const MODAL_FULL_HEIGHT_THRESHOLD: float = 720.0
const MODAL_MAX_W: float = 980.0
const MODAL_MAX_H: float = 760.0

const DRAWER_MIN_W: float = 280.0
const DRAWER_MAX_W: float = 420.0
const MODEL_POPUP_MAX_H: float = 520.0
const FIND_BAR_MAX_W: float = 390.0
const ROW_MIN_H: float = 34.0

const DIM_ALPHA_DARK: float = 0.56
const DIM_ALPHA_LIGHT: float = 0.36

static func _modal_ui_mult() -> float:
	return maxf(1.0, float(ThemeManager.last_font_size) / 14.0)

static func compute_modal_width(vp_x: float) -> float:
	var avail_x: float = maxf(200.0, vp_x)
	var mult: float = _modal_ui_mult()
	var full_w_thresh: float = MODAL_FULL_WIDTH_THRESHOLD * mult
	if avail_x <= full_w_thresh:
		var pad_small: float = 8.0 if avail_x < (560.0 * mult) else 16.0
		return maxf(200.0, avail_x - pad_small)
	var target_w: float = maxf(full_w_thresh - 16.0, floorf(avail_x * MODAL_WIDTH_RATIO))
	return minf(maxf(200.0, avail_x - 16.0), target_w)

static func compute_modal_max_height(usable_h: float, kb_h: float = 0.0) -> float:
	var avail: float = maxf(160.0, usable_h)
	var full_h_thresh: float = MODAL_FULL_HEIGHT_THRESHOLD * _modal_ui_mult()
	if kb_h > 0.0 or avail <= full_h_thresh:
		return avail
	return minf(avail, maxf(full_h_thresh, floorf(avail * MODAL_HEIGHT_RATIO)))

static func get_dim_color() -> Color:
	return Color(0.0, 0.0, 0.0, DIM_ALPHA_DARK if ThemeManager.is_dark() else DIM_ALPHA_LIGHT)

static func create_modal_card_style(is_narrow: bool = false) -> StyleBoxFlat:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var pad: int = MODAL_PAD_MOBILE if is_narrow else MODAL_PAD_DESKTOP
	var bg_c: Color = pal["bg_panel"]
	var card_bg: Color = Color(bg_c.r, bg_c.g, bg_c.b, 0.92 if dark else 0.95)
	return CommonStyle.make_flat_stylebox(
		card_bg,
		pal["border"],
		1,
		MODAL_CORNER_RADIUS,
		pad,
		pad,
		14,
		0.40 if dark else 0.16
	)

static func create_popup_card_style() -> StyleBoxFlat:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var bg_c: Color = pal["bg_panel"]
	var pop_bg: Color = Color(bg_c.r, bg_c.g, bg_c.b, 0.92 if dark else 0.95)
	return CommonStyle.make_flat_stylebox(
		pop_bg,
		pal["border"],
		1,
		POPUP_CORNER_RADIUS,
		10,
		10,
		10,
		0.32 if dark else 0.14
	)

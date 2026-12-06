class_name LayoutStyle
extends RefCounted

## ============================================================================
## СТИЛЬ КОМПОНОВКИ, РАЗМЕРОВ ПАНЕЛЕЙ И ГРАДИЕНТНЫХ ПОДЛОЖЕК С БЛЮРОМ
## Редактируйте константы ниже, чтобы быстро менять пропорции интерфейса.
## ============================================================================

# --- Брейкпоинты адаптивности (логические px) ---
const MOBILE_MAX_WIDTH: float = 700.0
const COMPACT_BAR_MAX_WIDTH: float = 760.0

# --- Мобильная область карты и статусов персонажа (уменьшена на 1/3) ---
const MOBILE_TOP_PANEL_RATIO: float = 0.19       # Доля высоты экрана (было 0.28)
const MOBILE_TOP_PANEL_MIN_H: float = 86.0       # Минимальная высота (px)
const MOBILE_TOP_PANEL_MAX_RATIO: float = 0.215  # Максимальная доля высоты экрана
const MOBILE_TOP_PANEL_MAX_FLOOR_H: float = 100.0

# --- Десктопная правая панель (карта + персонаж) ---
const DESKTOP_RIGHT_PANEL_RATIO: float = 0.27
const DESKTOP_RIGHT_MIN_W: float = 190.0
const DESKTOP_RIGHT_MAX_W: float = 380.0
const DESKTOP_MAP_HEIGHT_RATIO: float = 0.34
const DESKTOP_MAP_MIN_H: float = 150.0
const DESKTOP_MAP_MAX_H: float = 320.0

# --- Панель вариантов действий в игре ---
const CHOICES_MAX_HEIGHT_RATIO: float = 0.20     # Не выше 20% окна
const CHOICES_MIN_HEIGHT_PX: float = 56.0

# --- Парящие верхняя панель и нижний док ввода ---
const TOP_BAR_RADIUS: int = 12
const BOTTOM_DOCK_RADIUS: int = 12
const BAR_PAD_X: int = 6
const BAR_PAD_Y: int = 3
const INPUT_PAD_X: int = 8
const INPUT_PAD_Y: int = 3
const FLOAT_PANEL_ALPHA_DARK: float = 0.68
const FLOAT_PANEL_ALPHA_LIGHT: float = 0.72

# --- Верхняя и нижняя подложки (плавный градиент + ослабевающий блюр) ---
const TOP_FADE_BLUR_PX: float = 8.5              # Сила блюра у верхнего края (0.0 = без блюра)
const TOP_FADE_FEATHER_PX: float = 24.0          # Плавный заход верхнего блюра на край ленты (px)
const BOTTOM_FADE_BLUR_PX: float = 8.5           # Сила блюра у нижнего края (0.0 = без блюра)
const BOTTOM_FADE_FEATHER_PX: float = 30.0       # Плавный заход нижнего блюра на край ленты (px)
const TOP_FADE_COLOR_DARK: Color = Color(0.03, 0.05, 0.09, 0.64)
const TOP_FADE_COLOR_LIGHT: Color = Color(0.93, 0.95, 0.98, 0.70)
const BOTTOM_FADE_COLOR_DARK: Color = Color(0.03, 0.05, 0.09, 0.56)
const BOTTOM_FADE_COLOR_LIGHT: Color = Color(0.93, 0.95, 0.98, 0.62)

static func get_mobile_top_panel_height(viewport_h: float) -> float:
	return clampf(
		viewport_h * MOBILE_TOP_PANEL_RATIO,
		MOBILE_TOP_PANEL_MIN_H,
		maxf(MOBILE_TOP_PANEL_MAX_FLOOR_H, viewport_h * MOBILE_TOP_PANEL_MAX_RATIO)
	)

static func get_choices_max_height(viewport_h: float) -> float:
	return maxf(CHOICES_MIN_HEIGHT_PX, floorf(viewport_h * CHOICES_MAX_HEIGHT_RATIO))

static func get_top_fade_tint(dark: bool) -> Color:
	return TOP_FADE_COLOR_DARK if dark else TOP_FADE_COLOR_LIGHT

static func get_bottom_fade_tint(dark: bool) -> Color:
	return BOTTOM_FADE_COLOR_DARK if dark else BOTTOM_FADE_COLOR_LIGHT

static func create_floating_top_bar_style() -> StyleBoxFlat:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var bg_c: Color = pal["bg_panel"]
	var float_bg: Color = Color(bg_c.r, bg_c.g, bg_c.b, FLOAT_PANEL_ALPHA_DARK if dark else FLOAT_PANEL_ALPHA_LIGHT)
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(float_bg, pal["border"], 1, TOP_BAR_RADIUS, BAR_PAD_X, BAR_PAD_Y, 0, 0.0)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	sb.shadow_size = 0
	sb.shadow_offset = Vector2.ZERO
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	return sb

static func create_floating_bottom_dock_style() -> StyleBoxFlat:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var bg_c: Color = pal["bg_panel"]
	var float_bg: Color = Color(bg_c.r, bg_c.g, bg_c.b, FLOAT_PANEL_ALPHA_DARK if dark else FLOAT_PANEL_ALPHA_LIGHT)
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(float_bg, pal["border"], 1, BOTTOM_DOCK_RADIUS, BAR_PAD_X, BAR_PAD_Y, 0, 0.0)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
	sb.shadow_size = 0
	sb.shadow_offset = Vector2.ZERO
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	return sb

static func create_compact_input_style(focused: bool = false) -> StyleBoxFlat:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var c_bg: Color = pal["bg_canvas"]
	var alpha_v: float = (0.68 if dark else 0.74) if focused else (0.56 if dark else 0.62)
	var glass_bg: Color = Color(c_bg.r, c_bg.g, c_bg.b, alpha_v)
	var border_c: Color = pal["accent"] if focused else pal["border"]
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(glass_bg, border_c, 1, 9, INPUT_PAD_X, INPUT_PAD_Y, 0, 0.0)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	return sb

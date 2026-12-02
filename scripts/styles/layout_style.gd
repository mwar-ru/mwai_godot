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
const BOTTOM_DOCK_RADIUS: int = 14
const BAR_PAD_X: int = 8
const BAR_PAD_Y: int = 6
const FLOAT_PANEL_ALPHA_DARK: float = 0.94
const FLOAT_PANEL_ALPHA_LIGHT: float = 0.96

# --- Верхняя и нижняя подложки (плавный градиент + ослабевающий блюр) ---
const TOP_FADE_BLUR_PX: float = 7.5              # Сила блюра у верхнего края (0.0 = без блюра)
const BOTTOM_FADE_BLUR_PX: float = 7.5           # Сила блюра у нижнего края (0.0 = без блюра)
const BOTTOM_FADE_FEATHER_PX: float = 28.0       # Плавный заход нижнего блюра на край ленты (px)
const TOP_FADE_COLOR_DARK: Color = Color(0.03, 0.05, 0.09, 0.82)
const TOP_FADE_COLOR_LIGHT: Color = Color(0.93, 0.95, 0.98, 0.88)
const BOTTOM_FADE_COLOR_DARK: Color = Color(0.03, 0.05, 0.09, 0.84)
const BOTTOM_FADE_COLOR_LIGHT: Color = Color(0.93, 0.95, 0.98, 0.90)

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
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(float_bg, pal["border"], 1, TOP_BAR_RADIUS, BAR_PAD_X, BAR_PAD_Y)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.24 if dark else 0.10)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 2)
	return sb

static func create_floating_bottom_dock_style() -> StyleBoxFlat:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var bg_c: Color = pal["bg_panel"]
	var float_bg: Color = Color(bg_c.r, bg_c.g, bg_c.b, FLOAT_PANEL_ALPHA_DARK if dark else FLOAT_PANEL_ALPHA_LIGHT)
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(float_bg, pal["border"], 1, BOTTOM_DOCK_RADIUS, BAR_PAD_X, BAR_PAD_Y)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28 if dark else 0.12)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, -2)
	return sb

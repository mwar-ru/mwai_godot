class_name ChatStyle
extends RefCounted

## ============================================================================
## СТИЛЬ СЦЕНЫ ЧАТА И КАРТОЧЕК СООБЩЕНИЙ
## Настройте отступы, скругления, цвета авторов и кнопок действий в ленте.
## ============================================================================

# --- Карточки сообщений ---
const CARD_RADIUS_MAIN: int = 14
const CARD_RADIUS_TAIL: int = 4
const CARD_PAD_LEFT: int = 14
const CARD_PAD_RIGHT: int = 12
const CARD_PAD_TOP: int = 10
const CARD_PAD_BOTTOM: int = 10
const USER_CARD_INDENT_LEFT: int = 18

# --- Кнопки действий в сообщениях (копирование, контекст, удаление) ---
const ACTION_ICON_SIZE: Vector2 = Vector2(28, 28)
const ACTION_ICON_RADIUS: int = 6

# --- Цвета заголовков и акцентов чата ---
const USER_NAME_DARK: String = "#38bdf8"
const USER_NAME_LIGHT: String = "#1d4ed8"
const ASSISTANT_NAME_DARK: String = "#34d399"
const ASSISTANT_NAME_LIGHT: String = "#047857"
const DELETE_COLOR_DARK: Color = Color("#f87171")
const DELETE_COLOR_LIGHT: Color = Color("#dc2626")

static func create_message_card_style(is_user: bool) -> StyleBoxFlat:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if is_user:
		sb.bg_color = pal.get("user_bubble", pal["bg_subtle"])
		sb.border_color = pal.get("user_border", pal["border"])
		sb.corner_radius_top_left = CARD_RADIUS_MAIN
		sb.corner_radius_top_right = CARD_RADIUS_MAIN
		sb.corner_radius_bottom_left = CARD_RADIUS_MAIN
		sb.corner_radius_bottom_right = CARD_RADIUS_TAIL
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.05)
		sb.shadow_size = 2
	else:
		sb.bg_color = pal["bg_panel"]
		sb.border_color = pal["border"]
		sb.corner_radius_top_left = CARD_RADIUS_MAIN
		sb.corner_radius_top_right = CARD_RADIUS_MAIN
		sb.corner_radius_bottom_left = CARD_RADIUS_TAIL
		sb.corner_radius_bottom_right = CARD_RADIUS_MAIN
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.06)
		sb.shadow_size = 2
	sb.set_border_width_all(1)
	sb.content_margin_left = CARD_PAD_LEFT
	sb.content_margin_right = CARD_PAD_RIGHT
	sb.content_margin_top = CARD_PAD_TOP
	sb.content_margin_bottom = CARD_PAD_BOTTOM
	return sb

static func format_user_message(text: String, font_size: int) -> String:
	var col: String = USER_NAME_DARK if ThemeManager.is_dark() else USER_NAME_LIGHT
	return "[color=%s][font_size=%d][b]Вы:[/b][/font_size][/color] %s\n\n" % [
		col, font_size, CommonStyle.linkify_user_bbcode(text)
	]

static func format_assistant_header(font_size: int) -> String:
	var col: String = ASSISTANT_NAME_DARK if ThemeManager.is_dark() else ASSISTANT_NAME_LIGHT
	return "[color=%s][font_size=%d]🤖%s[b]ИИ:[/b][/font_size][/color]\n" % [col, font_size, CommonStyle.emoji_gap()]

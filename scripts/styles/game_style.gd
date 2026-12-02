class_name GameStyle
extends RefCounted

## ============================================================================
## СТИЛЬ ИГРОВОЙ СЦЕНЫ (КВЕСТ, КНОПКИ ВЫБОРА, СТАТУСЫ ПЕРСОНАЖА, ИНВЕНТАРЬ)
## Меняйте константы ниже, чтобы вручную настраивать размеры и цвета.
## ============================================================================

# --- Кнопки вариантов действий ---
const CHOICE_BG_DARK: Color = Color(0.114, 0.169, 0.251, 0.96)
const CHOICE_BG_LIGHT: Color = Color(0.902, 0.941, 0.992, 0.98)
const CHOICE_HOVER_DARK: Color = Color(0.157, 0.235, 0.353, 0.98)
const CHOICE_HOVER_LIGHT: Color = Color(0.835, 0.902, 0.988, 0.99)
const CHOICE_BORDER_LEFT_WIDTH: int = 3
const CHOICE_CORNER_RADIUS: int = 8
const CHOICE_PAD_X: int = 10
const CHOICE_PAD_Y: int = 4
const CHOICE_MIN_H: float = 26.0
const CHOICE_TITLE_FONT_DELTA: int = -2
const CHOICE_PREVIEW_FONT_DELTA: int = -3

# --- Область статусов персонажа и инвентаря ---
# По умолчанию 0 = точно такой же компактный размер шрифта, как у кнопки выбора модели (smart_bar_button)
const CHAR_STATUS_FONT_DELTA: int = 0
const CHAR_PANEL_MOBILE_PAD_X: int = 6
const CHAR_PANEL_MOBILE_PAD_Y: int = 4
const CHAR_PANEL_DESKTOP_PAD_X: int = 10
const CHAR_PANEL_DESKTOP_PAD_Y: int = 8
const CHAR_PANEL_MOBILE_SEP: int = 3
const INV_TAG_RADIUS: int = 7
const INV_TAG_PAD_X: int = 6
const INV_TAG_PAD_Y: int = 2

static func get_char_status_font_size() -> int:
	return maxi(10, CommonStyle.caption_font_size() + CHAR_STATUS_FONT_DELTA)

static func create_choice_button_style() -> StyleBoxFlat:
	var p: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var ac: Color = p["accent"]
	var bg: Color = CHOICE_BG_DARK if dark else CHOICE_BG_LIGHT
	var bd: Color = Color(ac.r, ac.g, ac.b, 0.36 if dark else 0.42)
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(bg, bd, 1, CHOICE_CORNER_RADIUS, CHOICE_PAD_X, CHOICE_PAD_Y, 2, 0.12 if dark else 0.07)
	sb.border_width_left = CHOICE_BORDER_LEFT_WIDTH
	return sb

static func create_choice_button_hover_style() -> StyleBoxFlat:
	var p: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var ac: Color = p["accent"]
	var bg: Color = CHOICE_HOVER_DARK if dark else CHOICE_HOVER_LIGHT
	var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(bg, ac, 1, CHOICE_CORNER_RADIUS, CHOICE_PAD_X, CHOICE_PAD_Y, 3, 0.16 if dark else 0.10)
	sb.border_width_left = CHOICE_BORDER_LEFT_WIDTH
	return sb

static func create_inventory_tag_style() -> StyleBoxFlat:
	var dark: bool = ThemeManager.is_dark()
	var bg: Color = Color(0.98, 0.75, 0.14, 0.16) if dark else Color(0.71, 0.33, 0.04, 0.10)
	var bd: Color = Color(0.98, 0.75, 0.14, 0.42) if dark else Color(0.71, 0.33, 0.04, 0.35)
	return CommonStyle.make_flat_stylebox(bg, bd, 1, INV_TAG_RADIUS, INV_TAG_PAD_X, INV_TAG_PAD_Y)

static func style_inventory_tag(tag: Button) -> void:
	if tag == null or not is_instance_valid(tag):
		return
	var fsz: int = get_char_status_font_size()
	tag.add_theme_stylebox_override("disabled", create_inventory_tag_style())
	tag.add_theme_font_size_override("font_size", fsz)
	tag.custom_minimum_size = Vector2(0, maxi(18, fsz + 6))

static func _apply_compact_fonts_recursive(node: Node, fsz: int, is_mobile: bool) -> void:
	if node is Label:
		(node as Label).add_theme_font_size_override("font_size", fsz)
	elif node is RichTextLabel:
		var rtl: RichTextLabel = node as RichTextLabel
		rtl.add_theme_font_size_override("normal_font_size", fsz)
		rtl.add_theme_font_size_override("bold_font_size", fsz)
		rtl.add_theme_font_size_override("italics_font_size", fsz)
	elif node is Button:
		var btn: Button = node as Button
		btn.add_theme_font_size_override("font_size", fsz)
		if btn.disabled:
			btn.custom_minimum_size.y = maxi(18, fsz + 6)
	elif is_mobile and node is BoxContainer:
		(node as BoxContainer).add_theme_constant_override("separation", CHAR_PANEL_MOBILE_SEP)
	elif is_mobile and node is HFlowContainer:
		var hf: HFlowContainer = node as HFlowContainer
		hf.add_theme_constant_override("h_separation", 4)
		hf.add_theme_constant_override("v_separation", 3)
	for ch in node.get_children():
		_apply_compact_fonts_recursive(ch, fsz, is_mobile)

static func style_character_panel(char_panel: Control, is_mobile: bool) -> void:
	if char_panel == null or not is_instance_valid(char_panel):
		return
	var fsz: int = get_char_status_font_size()
	if char_panel is PanelContainer:
		var pal: Dictionary = ThemeManager.get_palette()
		var pad_x: int = CHAR_PANEL_MOBILE_PAD_X if is_mobile else CHAR_PANEL_DESKTOP_PAD_X
		var pad_y: int = CHAR_PANEL_MOBILE_PAD_Y if is_mobile else CHAR_PANEL_DESKTOP_PAD_Y
		var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 10, pad_x, pad_y)
		(char_panel as PanelContainer).add_theme_stylebox_override("panel", sb)
	_apply_compact_fonts_recursive(char_panel, fsz, is_mobile)

static func format_player_action(text: String, font_size: int) -> String:
	var col: String = "#38bdf8" if ThemeManager.is_dark() else "#1d4ed8"
	var clean_txt: String = CommonStyle.strip_entity_tags(text)
	return "[color=%s][font_size=%d][b]➤ %s[/b][/font_size][/color]\n\n" % [col, font_size + 1, clean_txt]

static func format_game_over(is_victory: bool, reason: String) -> String:
	var dark: bool = ThemeManager.is_dark()
	var title: String = "🏆 КАМПАНИЯ ЗАВЕРШЕНА: ПОБЕДА!" if is_victory else "💀 ПОРАЖЕНИЕ: ВЫ ПОГИБЛИ!"
	var color: String = ("#2ecc71" if dark else "#15803d") if is_victory else ("#f87171" if dark else "#b91c1c")
	var body_col: String = "#cbd5e1" if dark else "#334155"
	return "\n[color=%s][font_size=22][b]%s[/b][/font_size][/color]\n[color=%s]%s[/color]\n\n" % [
		color, title, body_col, reason
	]

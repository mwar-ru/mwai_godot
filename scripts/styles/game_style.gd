class_name GameStyle
extends RefCounted

static func create_choice_button_style() -> StyleBoxFlat:
	var p: Dictionary = ThemeManager.get_palette()
	return CommonStyle.make_flat_stylebox(p["bg_panel"], p["border"], 1, 10, 12, 6, 2, 0.06)

static func create_choice_button_hover_style() -> StyleBoxFlat:
	var p: Dictionary = ThemeManager.get_palette()
	return CommonStyle.make_flat_stylebox(p["bg_hover"], p["accent"], 1, 10, 12, 6, 2, 0.06)

static func create_inventory_tag_style() -> StyleBoxFlat:
	var dark: bool = ThemeManager.is_dark()
	var bg: Color = Color(0.98, 0.75, 0.14, 0.16) if dark else Color(0.71, 0.33, 0.04, 0.10)
	var bd: Color = Color(0.98, 0.75, 0.14, 0.42) if dark else Color(0.71, 0.33, 0.04, 0.35)
	return CommonStyle.make_flat_stylebox(bg, bd, 1, 8, 8, 4)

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

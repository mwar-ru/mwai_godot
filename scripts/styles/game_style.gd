class_name GameStyle
extends RefCounted

static func create_choice_button_style() -> StyleBoxFlat:
	var p: Dictionary = ThemeManager.get_palette()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = p["bg_panel"]
	sb.border_color = p["border"]
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 11
	sb.content_margin_bottom = 11
	sb.shadow_color = Color(0, 0, 0, 0.06)
	sb.shadow_size = 2
	return sb

static func create_choice_button_hover_style() -> StyleBoxFlat:
	var p: Dictionary = ThemeManager.get_palette()
	var sb: StyleBoxFlat = create_choice_button_style()
	sb.bg_color = p["bg_hover"]
	sb.border_color = p["accent"]
	return sb

static func create_inventory_tag_style() -> StyleBoxFlat:
	var dark: bool = ThemeManager.is_dark()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.75, 0.14, 0.16) if dark else Color(0.71, 0.33, 0.04, 0.10)
	sb.border_color = Color(0.98, 0.75, 0.14, 0.42) if dark else Color(0.71, 0.33, 0.04, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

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

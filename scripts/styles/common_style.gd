class_name CommonStyle
extends RefCounted

const COLOR_BG_PRIMARY   = Color("#121224")
const COLOR_BG_SECONDARY = Color("#1a1a35")
const COLOR_BG_TERTIARY  = Color("#1b2a4e")
const COLOR_BORDER       = Color("#2a2d4a")
const COLOR_ACCENT       = Color("#4facfe")
const COLOR_TEXT_PRIMARY = Color("#ffffff")
const COLOR_TEXT_MUTED   = Color("#94a3b8")

static var _re_item: RegEx
static var _re_loc: RegEx
static var _re_char: RegEx
static var _re_danger: RegEx
static var _regex_ready: bool = false

static func _ensure_regexes() -> void:
	if _regex_ready:
		return
	_re_item = RegEx.create_from_string("(?i)(?:\\[|<)(?:предмет|item|вещь|находка)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_loc = RegEx.create_from_string("(?i)(?:\\[|<)(?:локация|место|place)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_char = RegEx.create_from_string("(?i)(?:\\[|<)(?:персонаж|npc|перс)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_danger = RegEx.create_from_string("(?i)(?:\\[|<)(?:важно|опасность|danger|секрет|clue)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_regex_ready = true

static func format_bbcode(text: String) -> String:
	_ensure_regexes()
	var dark: bool = ThemeManager.is_dark()
	var c_item: String = "#fbbf24" if dark else "#b45309"
	var c_loc: String = "#38bdf8" if dark else "#1d5d9b"
	var c_char: String = "#c084fc" if dark else "#7e22ce"
	var c_danger: String = "#f87171" if dark else "#b91c1c"
	var res: String = text
	res = _re_item.sub(res, "[color=" + c_item + "][b]📦 $1[/b][/color]", true)
	res = _re_loc.sub(res, "[color=" + c_loc + "][b]📍 $1[/b][/color]", true)
	res = _re_char.sub(res, "[color=" + c_char + "][b]👤 $1[/b][/color]", true)
	res = _re_danger.sub(res, "[color=" + c_danger + "][b]⚠️ $1[/b][/color]", true)
	return res

static func create_base_theme(font_size: int = 16) -> Theme:
	return ThemeManager.create_theme(font_size)

static func _on_touch_gui_input(event: InputEvent, node: Variant) -> void:
	if event.get_class() == "InputEventScreenDrag":
		var rel: Variant = event.get("relative")
		if rel != null and rel is Vector2:
			var dy: float = (rel as Vector2).y
			if node.has_method("get_v_scroll_bar"):
				var sb: Variant = node.call("get_v_scroll_bar")
				if sb != null and sb.get("visible"):
					sb.set("value", sb.get("value") - dy)
			elif "scroll_vertical" in node:
				node.set("scroll_vertical", node.get("scroll_vertical") - dy)

static func enable_touch_scroll(node: Variant) -> void:
	if not (node is Control):
		return
	var ctrl: Control = node
	ctrl.gui_input.connect(_on_touch_gui_input.bind(node))

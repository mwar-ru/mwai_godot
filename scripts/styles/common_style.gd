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
static var _re_any_entity: RegEx
static var _re_bold_md: RegEx
static var _re_multi_space: RegEx
static var _re_md_code: RegEx
static var _re_md_link: RegEx
static var _re_md_strike: RegEx
static var _re_md_italic: RegEx
static var _regex_ready: bool = false

static func _ensure_regexes() -> void:
	if _regex_ready:
		return
	_re_item = RegEx.create_from_string("(?i)(?:\\[|<)\\s*(?:предмет|item|вещь|находка)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_loc = RegEx.create_from_string("(?i)(?:\\[|<)\\s*(?:локация|место|place)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_char = RegEx.create_from_string("(?i)(?:\\[|<)\\s*(?:персонаж|npc|перс)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_danger = RegEx.create_from_string("(?i)(?:\\[|<)\\s*(?:важно|опасность|danger|секрет|clue|цель|враг|событие|статус)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_any_entity = RegEx.create_from_string("(?i)(?:\\[|<)\\s*(?:предмет|item|вещь|находка|локация|место|place|персонаж|npc|перс|важно|опасность|danger|секрет|clue|цель|враг|событие|статус)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_bold_md = RegEx.create_from_string("\\*\\*([^*\\n]+)\\*\\*")
	_re_multi_space = RegEx.create_from_string("\\s{2,}")
	_re_md_code = RegEx.create_from_string("\\x60([^\\x60\\n]+)\\x60")
	_re_md_link = RegEx.create_from_string("\\[lb\\]([^\\]]+)\\]\\((https?://[^)\\s]+)\\)")
	_re_md_strike = RegEx.create_from_string("~~([^~\\n]+)~~")
	_re_md_italic = RegEx.create_from_string("(?<!\\*)\\*([^*\\n]+)\\*(?!\\*)")
	_regex_ready = true

static func escape_bbcode(text: String) -> String:
	return text.replace("[", "[lb]")

static func strip_entity_tags(text: String) -> String:
	_ensure_regexes()
	var res: String = _re_any_entity.sub(text, "$1", true)
	res = _re_bold_md.sub(res, "$1", true)
	res = _re_multi_space.sub(res, " ", true)
	return res.strip_edges()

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

static func _format_md_inline(line: String, dark: bool) -> String:
	_ensure_regexes()
	var c_code: String = "#7dd3fc" if dark else "#0369a1"
	var c_link: String = "#38bdf8" if dark else "#1d4ed8"
	var s: String = escape_bbcode(line)
	s = _re_md_link.sub(s, "[url=$2][color=" + c_link + "][u]$1[/u][/color][/url]", true)
	s = _re_md_code.sub(s, "[code][color=" + c_code + "]$1[/color][/code]", true)
	s = _re_bold_md.sub(s, "[b]$1[/b]", true)
	s = _re_md_strike.sub(s, "[s]$1[/s]", true)
	s = _re_md_italic.sub(s, "[i]$1[/i]", true)
	return s

static func markdown_to_bbcode(text: String, base_font_size: int = 16) -> String:
	_ensure_regexes()
	var dark: bool = ThemeManager.is_dark()
	var c_head: String = "#e2e8f0" if dark else "#0f172a"
	var c_quote: String = "#94a3b8" if dark else "#475569"
	var c_bullet: String = "#38bdf8" if dark else "#0284c7"
	var lines: PackedStringArray = text.replace("\r\n", "\n").split("\n")
	var out: Array[String] = []
	for raw_ln in lines:
		var t: String = raw_ln.strip_edges()
		if t == "":
			out.append("")
			continue
		if t == "---" or t == "***" or t == "___":
			out.append("[color=" + c_quote + "]────────────────────[/color]")
			continue
		if t.begins_with("#### "):
			out.append("[font_size=%d][color=%s][b]%s[/b][/color][/font_size]" % [base_font_size + 1, c_head, _format_md_inline(t.substr(5), dark)])
			continue
		if t.begins_with("### "):
			out.append("[font_size=%d][color=%s][b]%s[/b][/color][/font_size]" % [base_font_size + 2, c_head, _format_md_inline(t.substr(4), dark)])
			continue
		if t.begins_with("## "):
			out.append("[font_size=%d][color=%s][b]%s[/b][/color][/font_size]" % [base_font_size + 3, c_head, _format_md_inline(t.substr(3), dark)])
			continue
		if t.begins_with("# "):
			out.append("[font_size=%d][color=%s][b]%s[/b][/color][/font_size]" % [base_font_size + 5, c_head, _format_md_inline(t.substr(2), dark)])
			continue
		if t.begins_with("> "):
			out.append("[color=" + c_quote + "]│ " + _format_md_inline(t.substr(2), dark) + "[/color]")
			continue
		if t.begins_with("- ") or t.begins_with("* ") or t.begins_with("• "):
			out.append("[color=" + c_bullet + "]•[/color] " + _format_md_inline(t.substr(2), dark))
			continue
		out.append(_format_md_inline(raw_ln, dark))
	return "\n".join(out)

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

static func apply_lime_icon_border(src: Image, limit_window_size: bool = false) -> Image:
	if src == null or src.is_empty():
		return src
	var img: Image = src.duplicate()
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if limit_window_size and (img.get_width() > 256 or img.get_height() > 256):
		img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var s: float = float(mini(w, h))
	if s < 8.0:
		return img
	var probe_y: int = mini(h - 1, maxi(1, int(round(s * 0.035))))
	var probe: Color = img.get_pixel(w >> 1, probe_y)
	if probe.a > 0.9 and probe.g > 0.85 and probe.r > 0.35 and probe.r < 0.72 and probe.b < 0.25:
		return img
	var thick: float = maxf(3.0, s * 0.085)
	var r_out: float = s * 0.19
	var inset: int = maxi(2, int(round(thick * 0.72)))
	var inner_w: int = maxi(1, w - inset * 2)
	var inner_h: int = maxi(1, h - inset * 2)
	var inner: Image = img.duplicate()
	inner.resize(inner_w, inner_h, Image.INTERPOLATE_LANCZOS)
	var out: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	out.blit_rect(inner, Rect2i(0, 0, inner_w, inner_h), Vector2i(inset, inset))
	var cx: float = (float(w) - 1.0) * 0.5
	var cy: float = (float(h) - 1.0) * 0.5
	var hx: float = float(w) * 0.5 - 0.5
	var hy: float = float(h) * 0.5 - 0.5
	var bx: float = hx - r_out
	var by: float = hy - r_out
	var skip_x: float = bx - thick - 2.5
	var skip_y: float = by - thick - 2.5
	var lime_outer: Color = Color("#9BFF2A")
	var lime_inner: Color = Color("#6CE600")
	var seam_dark: Color = Color(0.06, 0.16, 0.04, 1.0)
	for y in range(h):
		var dy: float = absf(float(y) - cy)
		var qy: float = dy - by
		var oy: float = maxf(qy, 0.0)
		var y_inner: bool = dy < skip_y
		for x in range(w):
			var dx: float = absf(float(x) - cx)
			if y_inner and dx < skip_x:
				continue
			var qx: float = dx - bx
			var ox: float = maxf(qx, 0.0)
			var d: float = sqrt(ox * ox + oy * oy) + minf(maxf(qx, qy), 0.0) - r_out
			if d > 0.5:
				out.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			elif d >= -thick:
				var t_band: float = clampf(-d / thick, 0.0, 1.0)
				var col: Color = lime_outer.lerp(lime_inner, t_band)
				col.a = clampf(0.5 - d, 0.0, 1.0)
				out.set_pixel(x, y, col)
			elif d >= -thick - 1.5:
				var blend: float = clampf((d + thick + 1.5) / 1.5, 0.0, 1.0) * 0.65
				var base_col: Color = out.get_pixel(x, y)
				out.set_pixel(x, y, base_col.lerp(Color(seam_dark.r, seam_dark.g, seam_dark.b, maxf(base_col.a, 0.9)), blend))
	return out

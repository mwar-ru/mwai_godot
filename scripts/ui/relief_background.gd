class_name ReliefBackground
extends ColorRect

const SHADER_CODE := """
shader_type canvas_item;

uniform vec4 base_color : source_color = vec4(0.933, 0.949, 0.965, 1.0);
uniform vec4 tint_color : source_color = vec4(0.890, 0.918, 0.957, 1.0);
uniform vec4 accent_color : source_color = vec4(0.835, 0.895, 0.965, 1.0);
uniform vec4 line_color : source_color = vec4(0.145, 0.388, 0.922, 0.16);
uniform int pattern_mode = 1;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.02;
		a *= 0.5;
	}
	return v;
}

float hex_dist(vec2 p) {
	p = abs(p);
	float c = dot(p, normalize(vec2(1.0, 1.7320508)));
	return max(c, p.x);
}

void fragment() {
	float g1 = clamp(1.0 - length(UV - vec2(0.16, 0.14)) * 1.12, 0.0, 1.0);
	float g2 = clamp(1.0 - length(UV - vec2(0.86, 0.82)) * 1.15, 0.0, 1.0);
	vec3 bg = mix(base_color.rgb, tint_color.rgb, smoothstep(0.0, 1.0, g1) * 0.82);
	bg = mix(bg, accent_color.rgb, smoothstep(0.0, 1.0, g2) * 0.58);
	float mask = 0.0;
	vec2 px = FRAGCOORD.xy;

	if (pattern_mode == 0) {
		// 0: Топография (чёткие линии высот + координатная сетка)
		vec2 p = px * 0.0042;
		float h = fbm(p);
		float band = abs(fract(h * 11.0) - 0.5);
		float contour = 1.0 - smoothstep(0.0, 0.06, band);
		vec2 g = abs(fract(px / 72.0 - 0.5) - 0.5) * 72.0;
		float grid = (1.0 - smoothstep(0.0, 1.2, min(g.x, g.y))) * 0.35;
		mask = max(contour, grid);
	} else if (pattern_mode == 1) {
		// 1: Соты (градиентные гексагоны с мягкой глубиной ячеек)
		float g3 = clamp(1.0 - length(UV - vec2(0.52, 0.48)) * 1.25, 0.0, 1.0);
		bg = mix(bg, tint_color.rgb, g3 * 0.22);
		vec2 s = vec2(1.0, 1.7320508);
		vec2 uv = px / 48.0;
		vec2 a = mod(uv, s) - s * 0.5;
		vec2 b = mod(uv - s * 0.5, s) - s * 0.5;
		bool pick_a = dot(a, a) < dot(b, b);
		vec2 gv = pick_a ? a : b;
		vec2 cid = uv - gv;
		float cell_tone = hash(floor(cid * 1.5 + 0.5));
		float d = hex_dist(gv);
		float edge = smoothstep(0.458, 0.496, d);
		float inner_fill = (1.0 - smoothstep(0.36, 0.46, d)) * smoothstep(0.45, 0.92, cell_tone) * 0.22;
		float dot_c = (1.0 - smoothstep(0.035, 0.068, length(gv))) * 0.45;
		mask = max(edge, max(dot_c, inner_fill));
	} else if (pattern_mode == 2) {
		// 2: Сетка-точки (аккуратная матрица)
		vec2 cell = fract(px / 28.0) - 0.5;
		float d1 = length(cell * 28.0);
		float main_dot = 1.0 - smoothstep(1.2, 2.3, d1);
		vec2 cell2 = fract((px + vec2(14.0, 14.0)) / 28.0) - 0.5;
		float sub_dot = (1.0 - smoothstep(0.7, 1.6, length(cell2 * 28.0))) * 0.55;
		mask = max(main_dot, sub_dot);
	} else if (pattern_mode == 3) {
		// 3: Волны (геометрические синусоиды)
		float wy = px.y + sin(px.x * 0.055) * 9.0;
		float w1 = abs(fract(wy / 34.0) - 0.5) * 34.0;
		float line1 = 1.0 - smoothstep(0.6, 1.8, w1);
		float wy2 = px.y + cos(px.x * 0.055 + 1.2) * 7.0 + 17.0;
		float w2 = abs(fract(wy2 / 34.0) - 0.5) * 34.0;
		float line2 = (1.0 - smoothstep(0.5, 1.5, w2)) * 0.55;
		mask = max(line1, line2);
	} else if (pattern_mode == 4) {
		// 4: Ромбы (архитектурная решётка)
		vec2 cell = abs(fract(px / 44.0) - 0.5) * 2.0;
		float d = abs(cell.x + cell.y - 1.0);
		float outer_d = 1.0 - smoothstep(0.02, 0.07, d);
		float inner_d = (1.0 - smoothstep(0.02, 0.06, abs(cell.x + cell.y - 0.58))) * 0.55;
		mask = max(outer_d, inner_d);
	} else if (pattern_mode == 5) {
		// 5: Спокойный Telegram-меш градиент (векторные фигуры рисует _overlay)
		float wave = sin(UV.x * 3.14159 + UV.y * 2.2) * 0.5 + 0.5;
		float orb = clamp(1.0 - length(UV - vec2(0.78, 0.22)) * 1.15, 0.0, 1.0);
		bg = mix(bg, accent_color.rgb, orb * 0.34);
		bg = mix(bg, tint_color.rgb, wave * 0.16);
		mask = 0.0;
	}

	vec3 col = mix(bg, line_color.rgb, clamp(mask, 0.0, 1.0) * line_color.a);
	COLOR = vec4(col, 1.0);
}
"""

var _mat: ShaderMaterial
var _overlay: Control
var _active_pat: String = "hex"
var _is_dark: bool = true
var _vector_stroke: Color = Color(0.22, 0.74, 0.97, 0.16)
var _vector_fill: Color = Color(0.22, 0.74, 0.97, 0.05)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: Shader = Shader.new()
	sh.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	material = _mat

	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.clip_contents = true
	_overlay.draw.connect(_draw_tg_overlay)
	add_child(_overlay)
	resized.connect(_on_bg_resized)

	apply_style("scifi", ThemeManager.is_dark(), ThemeManager.bg_pattern)

func _on_bg_resized() -> void:
	if _overlay != null and _overlay.visible:
		_overlay.queue_redraw()

func _is_tg_pattern(pat: String) -> bool:
	return pat == "tg_space" or pat == "tg_nature" or pat == "tg_fantasy" or pat == "tg_random"

func _pattern_to_mode(pat: String) -> int:
	match pat:
		"topo":
			return 0
		"hex":
			return 1
		"dots":
			return 2
		"waves":
			return 3
		"diamonds":
			return 4
		"tg_space", "tg_nature", "tg_fantasy", "tg_random":
			return 5
		_:
			return 1

func _get_tg_palette(pat: String, dark_mode: bool) -> Dictionary:
	var idx: int = 0
	if pat == "tg_space":
		idx = 0
	elif pat == "tg_nature":
		idx = 1
	elif pat == "tg_fantasy":
		idx = 2
	else:
		idx = abs(ThemeManager.bg_random_seed) % 5

	if dark_mode:
		match idx:
			0: # Космос
				return {"base": Color("#0B111E"), "tint": Color("#14223B"), "accent": Color("#1C1A3A"), "stroke": Color(0.45, 0.78, 1.0, 0.16)}
			1: # Природа
				return {"base": Color("#0C1615"), "tint": Color("#132824"), "accent": Color("#1B2D22"), "stroke": Color(0.42, 0.85, 0.68, 0.15)}
			2: # Квесты / Фэнтези
				return {"base": Color("#141118"), "tint": Color("#231B2B"), "accent": Color("#2A2118"), "stroke": Color(0.88, 0.70, 0.42, 0.15)}
			3: # Закат / Лаванда
				return {"base": Color("#13111C"), "tint": Color("#211A31"), "accent": Color("#172536"), "stroke": Color(0.74, 0.62, 0.98, 0.15)}
			_: # Океан
				return {"base": Color("#0B141D"), "tint": Color("#112636"), "accent": Color("#132B2E"), "stroke": Color(0.32, 0.82, 0.88, 0.15)}
	else:
		match idx:
			0: # Космос (светлый)
				return {"base": Color("#ECF2FA"), "tint": Color("#DDE8F8"), "accent": Color("#E4E1F7"), "stroke": Color(0.20, 0.42, 0.82, 0.13)}
			1: # Природа (светлый)
				return {"base": Color("#ECF5F0"), "tint": Color("#DCEEE4"), "accent": Color("#E7F1DE"), "stroke": Color(0.15, 0.52, 0.38, 0.13)}
			2: # Квесты (светлый)
				return {"base": Color("#F5F0E8"), "tint": Color("#ECE2D2"), "accent": Color("#EFE5EE"), "stroke": Color(0.58, 0.40, 0.18, 0.13)}
			3: # Лаванда (светлый)
				return {"base": Color("#F1EEF8"), "tint": Color("#E5DFF4"), "accent": Color("#E2ECF8"), "stroke": Color(0.42, 0.30, 0.74, 0.13)}
			_: # Океан (светлый)
				return {"base": Color("#EAF4F7"), "tint": Color("#D9ECF2"), "accent": Color("#E1EFE9"), "stroke": Color(0.10, 0.46, 0.58, 0.13)}

func apply_style(genre: String, dark_mode: bool, pattern_name: String = "") -> void:
	var active_pat: String = pattern_name if pattern_name != "" else ThemeManager.bg_pattern
	_active_pat = active_pat
	_is_dark = dark_mode
	if active_pat == "none":
		visible = false
		if _overlay != null:
			_overlay.visible = false
		return
	visible = true
	if _mat == null:
		return

	var base: Color = Color("#0D121A") if dark_mode else Color("#EEF2F6")
	var tint: Color = Color("#132033") if dark_mode else Color("#E1EAF6")
	var accent: Color = Color("#181E34") if dark_mode else Color("#E7EBF9")
	var line: Color = Color(0.220, 0.741, 0.973, 0.17) if dark_mode else Color(0.145, 0.388, 0.922, 0.13)

	if _is_tg_pattern(active_pat):
		var tg: Dictionary = _get_tg_palette(active_pat, dark_mode)
		base = tg["base"]
		tint = tg["tint"]
		accent = tg["accent"]
		line = tg["stroke"]
		_vector_stroke = line
		_vector_fill = Color(line.r, line.g, line.b, line.a * 0.32)
	else:
		match genre:
			"fantasy":
				base = Color("#13110E") if dark_mode else Color("#F4EFE6")
				tint = Color("#1F1A12") if dark_mode else Color("#EBE0CE")
				accent = Color("#241B19") if dark_mode else Color("#F0E5DC")
				line = Color(0.831, 0.639, 0.325, 0.17) if dark_mode else Color(0.573, 0.376, 0.125, 0.13)
			"noir":
				base = Color("#0F1116") if dark_mode else Color("#EFEFF1")
				tint = Color("#181D27") if dark_mode else Color("#E2E5EC")
				accent = Color("#1A1A26") if dark_mode else Color("#E8E6EF")
				line = Color(0.580, 0.639, 0.722, 0.15) if dark_mode else Color(0.200, 0.255, 0.333, 0.12)
			"expedition":
				base = Color("#0C141C") if dark_mode else Color("#EDF4F7")
				tint = Color("#132433") if dark_mode else Color("#DCEBF3")
				accent = Color("#14282C") if dark_mode else Color("#E1F0EC")
				line = Color(0.361, 0.761, 0.910, 0.17) if dark_mode else Color(0.059, 0.384, 0.541, 0.13)

	_mat.set_shader_parameter("base_color", base)
	_mat.set_shader_parameter("tint_color", tint)
	_mat.set_shader_parameter("accent_color", accent)
	_mat.set_shader_parameter("line_color", line)
	_mat.set_shader_parameter("pattern_mode", _pattern_to_mode(active_pat))

	if _overlay != null:
		_overlay.visible = _is_tg_pattern(active_pat)
		if _overlay.visible:
			_overlay.queue_redraw()

func _rot(v: Vector2, a: float) -> Vector2:
	return v.rotated(a)

func _draw_poly_rot(c: Control, center: Vector2, pts: Array, angle: float, stroke: Color, fill: Color = Color(0, 0, 0, 0), closed: bool = true) -> void:
	var arr := PackedVector2Array()
	for p in pts:
		arr.append(center + _rot(p as Vector2, angle))
	if fill.a > 0.001 and closed and arr.size() >= 3:
		c.draw_colored_polygon(arr, fill)
	if closed and arr.size() >= 2:
		arr.append(arr[0])
	if arr.size() >= 2:
		c.draw_polyline(arr, stroke, 1.4, true)

func _draw_planet(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	c.draw_circle(pos, r * 0.56, fill)
	c.draw_arc(pos, r * 0.56, 0.0, TAU, 24, stroke, 1.4, true)
	var ring_pts: Array = []
	for i in range(19):
		var t: float = float(i) / 18.0 * TAU
		ring_pts.append(Vector2(cos(t) * r * 1.12, sin(t) * r * 0.34))
	_draw_poly_rot(c, pos, ring_pts, angle, stroke, Color(0, 0, 0, 0), false)
	c.draw_circle(pos + _rot(Vector2(r * 0.95, -r * 0.55), angle), r * 0.11, stroke)

func _draw_star4(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var s: float = r * 0.28
	var pts: Array = [
		Vector2(0, -r), Vector2(s, -s), Vector2(r, 0), Vector2(s, s),
		Vector2(0, r), Vector2(-s, s), Vector2(-r, 0), Vector2(-s, -s)
	]
	_draw_poly_rot(c, pos, pts, angle, stroke, fill, true)

func _draw_crescent(c: Control, pos: Vector2, r: float, angle: float, stroke: Color) -> void:
	c.draw_arc(pos, r * 0.72, angle + 0.55, angle + TAU - 0.55, 20, stroke, 1.5, true)
	var inner_c: Vector2 = pos + _rot(Vector2(r * 0.28, 0.0), angle)
	c.draw_arc(inner_c, r * 0.56, angle + 0.95, angle + TAU - 0.95, 16, stroke, 1.3, true)

func _draw_rocket(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var body: Array = [
		Vector2(0, -r), Vector2(r * 0.34, -r * 0.3), Vector2(r * 0.30, r * 0.55),
		Vector2(-r * 0.30, r * 0.55), Vector2(-r * 0.34, -r * 0.3)
	]
	_draw_poly_rot(c, pos, body, angle, stroke, fill, true)
	_draw_poly_rot(c, pos, [Vector2(-r * 0.30, r * 0.2), Vector2(-r * 0.62, r * 0.68), Vector2(-r * 0.28, r * 0.55)], angle, stroke, Color(0, 0, 0, 0), true)
	_draw_poly_rot(c, pos, [Vector2(r * 0.30, r * 0.2), Vector2(r * 0.62, r * 0.68), Vector2(r * 0.28, r * 0.55)], angle, stroke, Color(0, 0, 0, 0), true)
	c.draw_arc(pos + _rot(Vector2(0, -r * 0.15), angle), r * 0.14, 0.0, TAU, 12, stroke, 1.2, true)

func _draw_leaf(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var pts: Array = [
		Vector2(0, -r), Vector2(r * 0.48, -r * 0.35), Vector2(r * 0.42, r * 0.38),
		Vector2(0, r * 0.82), Vector2(-r * 0.42, r * 0.38), Vector2(-r * 0.48, -r * 0.35)
	]
	_draw_poly_rot(c, pos, pts, angle, stroke, fill, true)
	c.draw_line(pos + _rot(Vector2(0, -r * 0.72), angle), pos + _rot(Vector2(0, r * 1.02), angle), stroke, 1.2, true)

func _draw_pine(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	_draw_poly_rot(c, pos, [Vector2(0, -r), Vector2(r * 0.46, -r * 0.15), Vector2(-r * 0.46, -r * 0.15)], angle, stroke, fill, true)
	_draw_poly_rot(c, pos, [Vector2(0, -r * 0.45), Vector2(r * 0.64, r * 0.48), Vector2(-r * 0.64, r * 0.48)], angle, stroke, fill, true)
	c.draw_line(pos + _rot(Vector2(0, r * 0.48), angle), pos + _rot(Vector2(0, r * 0.92), angle), stroke, 1.6, true)

func _draw_mountain(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var pts: Array = [
		Vector2(-r, r * 0.55), Vector2(-r * 0.25, -r * 0.68), Vector2(r * 0.12, r * 0.08),
		Vector2(r * 0.48, -r * 0.42), Vector2(r, r * 0.55)
	]
	_draw_poly_rot(c, pos, pts, angle, stroke, fill, true)

func _draw_cloud(c: Control, pos: Vector2, r: float, angle: float, stroke: Color) -> void:
	c.draw_arc(pos + _rot(Vector2(-r * 0.34, r * 0.12), angle), r * 0.34, PI * 0.65, PI * 2.0, 14, stroke, 1.4, true)
	c.draw_arc(pos + _rot(Vector2(0.0, -r * 0.08), angle), r * 0.42, PI * 1.05, PI * 2.15, 16, stroke, 1.4, true)
	c.draw_arc(pos + _rot(Vector2(r * 0.40, r * 0.14), angle), r * 0.30, -PI * 0.35, PI * 0.55, 14, stroke, 1.4, true)
	c.draw_line(pos + _rot(Vector2(-r * 0.52, r * 0.42), angle), pos + _rot(Vector2(r * 0.52, r * 0.42), angle), stroke, 1.4, true)

func _draw_d20(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var hex: Array = []
	for i in range(6):
		var t: float = float(i) * TAU / 6.0 - PI * 0.5
		hex.append(Vector2(cos(t) * r * 0.86, sin(t) * r * 0.86))
	_draw_poly_rot(c, pos, hex, angle, stroke, fill, true)
	var tri: Array = [
		Vector2(0, -r * 0.52), Vector2(r * 0.48, r * 0.32), Vector2(-r * 0.48, r * 0.32)
	]
	_draw_poly_rot(c, pos, tri, angle, stroke, Color(0, 0, 0, 0), true)

func _draw_sword(c: Control, pos: Vector2, r: float, angle: float, stroke: Color) -> void:
	c.draw_line(pos + _rot(Vector2(0, -r * 0.95), angle), pos + _rot(Vector2(0, r * 0.85), angle), stroke, 1.6, true)
	c.draw_line(pos + _rot(Vector2(-r * 0.42, r * 0.32), angle), pos + _rot(Vector2(r * 0.42, r * 0.32), angle), stroke, 1.6, true)
	c.draw_circle(pos + _rot(Vector2(0, r * 0.90), angle), r * 0.12, stroke)

func _draw_crown(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var pts: Array = [
		Vector2(-r * 0.72, r * 0.46), Vector2(-r * 0.78, -r * 0.34), Vector2(-r * 0.30, r * 0.04),
		Vector2(0, -r * 0.58), Vector2(r * 0.30, r * 0.04), Vector2(r * 0.78, -r * 0.34),
		Vector2(r * 0.72, r * 0.46)
	]
	_draw_poly_rot(c, pos, pts, angle, stroke, fill, true)

func _draw_compass(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	c.draw_arc(pos, r * 0.78, 0.0, TAU, 22, stroke, 1.3, true)
	_draw_poly_rot(c, pos, [Vector2(0, -r * 0.62), Vector2(r * 0.22, 0), Vector2(0, r * 0.62), Vector2(-r * 0.22, 0)], angle, stroke, fill, true)

func _draw_ufo(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var body: Array = []
	for i in range(15):
		var t: float = float(i) / 14.0 * TAU
		body.append(Vector2(cos(t) * r * 0.92, sin(t) * r * 0.30))
	_draw_poly_rot(c, pos, body, angle, stroke, fill, true)
	c.draw_arc(pos + _rot(Vector2(0, -r * 0.12), angle), r * 0.42, angle + PI, angle + TAU, 12, stroke, 1.3, true)
	c.draw_line(pos + _rot(Vector2(-r * 0.35, r * 0.32), angle), pos + _rot(Vector2(-r * 0.50, r * 0.68), angle), stroke, 1.2, true)
	c.draw_line(pos + _rot(Vector2(0.0, r * 0.34), angle), pos + _rot(Vector2(0.0, r * 0.72), angle), stroke, 1.2, true)
	c.draw_line(pos + _rot(Vector2(r * 0.35, r * 0.32), angle), pos + _rot(Vector2(r * 0.50, r * 0.68), angle), stroke, 1.2, true)

func _draw_satellite(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	_draw_poly_rot(c, pos, [Vector2(-r * 0.26, -r * 0.26), Vector2(r * 0.26, -r * 0.26), Vector2(r * 0.26, r * 0.26), Vector2(-r * 0.26, r * 0.26)], angle, stroke, fill, true)
	_draw_poly_rot(c, pos, [Vector2(-r * 0.95, -r * 0.20), Vector2(-r * 0.36, -r * 0.20), Vector2(-r * 0.36, r * 0.20), Vector2(-r * 0.95, r * 0.20)], angle, stroke, Color(0, 0, 0, 0), true)
	_draw_poly_rot(c, pos, [Vector2(r * 0.36, -r * 0.20), Vector2(r * 0.95, -r * 0.20), Vector2(r * 0.95, r * 0.20), Vector2(r * 0.36, r * 0.20)], angle, stroke, Color(0, 0, 0, 0), true)
	c.draw_line(pos + _rot(Vector2(0, -r * 0.26), angle), pos + _rot(Vector2(0, -r * 0.68), angle), stroke, 1.2, true)

func _draw_comet(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var head: Vector2 = pos + _rot(Vector2(r * 0.45, -r * 0.32), angle)
	c.draw_circle(head, r * 0.28, fill)
	c.draw_arc(head, r * 0.28, 0.0, TAU, 14, stroke, 1.3, true)
	c.draw_line(pos + _rot(Vector2(r * 0.20, -r * 0.14), angle), pos + _rot(Vector2(-r * 0.85, r * 0.58), angle), stroke, 1.3, true)
	c.draw_line(pos + _rot(Vector2(r * 0.26, -r * 0.38), angle), pos + _rot(Vector2(-r * 0.62, r * 0.10), angle), stroke, 1.1, true)
	c.draw_line(pos + _rot(Vector2(r * 0.38, -r * 0.02), angle), pos + _rot(Vector2(-r * 0.36, r * 0.72), angle), stroke, 1.1, true)

func _draw_constellation(c: Control, pos: Vector2, r: float, angle: float, stroke: Color) -> void:
	var pts: Array = [Vector2(-r * 0.82, r * 0.42), Vector2(-r * 0.22, -r * 0.36), Vector2(r * 0.34, r * 0.08), Vector2(r * 0.86, -r * 0.54)]
	_draw_poly_rot(c, pos, pts, angle, stroke, Color(0, 0, 0, 0), false)
	for p in pts:
		c.draw_circle(pos + _rot(p as Vector2, angle), maxf(1.6, r * 0.12), stroke)

func _draw_galaxy(c: Control, pos: Vector2, r: float, angle: float, stroke: Color) -> void:
	var spiral: Array = []
	for i in range(22):
		var t: float = float(i) * 0.42
		var rad: float = (float(i) / 21.0) * r * 0.92
		spiral.append(Vector2(cos(t) * rad, sin(t) * rad * 0.78))
	_draw_poly_rot(c, pos, spiral, angle, stroke, Color(0, 0, 0, 0), false)
	c.draw_circle(pos, maxf(1.8, r * 0.14), stroke)

func _draw_astronaut(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	c.draw_circle(pos, r * 0.68, fill)
	c.draw_arc(pos, r * 0.68, 0.0, TAU, 20, stroke, 1.3, true)
	_draw_poly_rot(c, pos, [Vector2(-r * 0.42, -r * 0.28), Vector2(r * 0.42, -r * 0.28), Vector2(r * 0.42, r * 0.22), Vector2(-r * 0.42, r * 0.22)], angle, stroke, Color(0, 0, 0, 0), true)

func _draw_flower(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	for i in range(5):
		var t: float = angle + float(i) * TAU / 5.0
		var pc: Vector2 = pos + Vector2(cos(t), sin(t)) * (r * 0.46)
		c.draw_circle(pc, r * 0.28, fill)
		c.draw_arc(pc, r * 0.28, 0.0, TAU, 12, stroke, 1.2, true)
	c.draw_arc(pos, r * 0.20, 0.0, TAU, 12, stroke, 1.3, true)

func _draw_sun(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	c.draw_circle(pos, r * 0.40, fill)
	c.draw_arc(pos, r * 0.40, 0.0, TAU, 16, stroke, 1.3, true)
	for i in range(8):
		var t: float = angle + float(i) * TAU / 8.0
		c.draw_line(pos + Vector2(cos(t), sin(t)) * (r * 0.56), pos + Vector2(cos(t), sin(t)) * (r * 0.90), stroke, 1.25, true)

func _draw_mushroom(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var cap: Array = [Vector2(-r * 0.78, r * 0.08), Vector2(-r * 0.64, -r * 0.44), Vector2(0.0, -r * 0.68), Vector2(r * 0.64, -r * 0.44), Vector2(r * 0.78, r * 0.08)]
	_draw_poly_rot(c, pos, cap, angle, stroke, fill, true)
	_draw_poly_rot(c, pos, [Vector2(-r * 0.28, r * 0.08), Vector2(-r * 0.22, r * 0.72), Vector2(r * 0.22, r * 0.72), Vector2(r * 0.28, r * 0.08)], angle, stroke, Color(0, 0, 0, 0), false)

func _draw_raindrop(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var pts: Array = [Vector2(0, -r * 0.88), Vector2(r * 0.54, r * 0.05), Vector2(r * 0.44, r * 0.58), Vector2(0, r * 0.78), Vector2(-r * 0.44, r * 0.58), Vector2(-r * 0.54, r * 0.05)]
	_draw_poly_rot(c, pos, pts, angle, stroke, fill, true)

func _draw_butterfly(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	_draw_poly_rot(c, pos, [Vector2(0, -r * 0.15), Vector2(-r * 0.78, -r * 0.64), Vector2(-r * 0.84, r * 0.14), Vector2(-r * 0.48, r * 0.62), Vector2(0, r * 0.24)], angle, stroke, fill, true)
	_draw_poly_rot(c, pos, [Vector2(0, -r * 0.15), Vector2(r * 0.78, -r * 0.64), Vector2(r * 0.84, r * 0.14), Vector2(r * 0.48, r * 0.62), Vector2(0, r * 0.24)], angle, stroke, fill, true)
	c.draw_line(pos + _rot(Vector2(0, -r * 0.42), angle), pos + _rot(Vector2(0, r * 0.56), angle), stroke, 1.3, true)

func _draw_sprout(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	c.draw_line(pos + _rot(Vector2(0, r * 0.78), angle), pos + _rot(Vector2(0, -r * 0.16), angle), stroke, 1.35, true)
	_draw_poly_rot(c, pos, [Vector2(0, r * 0.06), Vector2(-r * 0.66, -r * 0.06), Vector2(-r * 0.52, -r * 0.54), Vector2(-r * 0.06, -r * 0.34)], angle, stroke, fill, true)
	_draw_poly_rot(c, pos, [Vector2(0, -r * 0.14), Vector2(r * 0.66, -r * 0.26), Vector2(r * 0.56, -r * 0.74), Vector2(r * 0.08, -r * 0.52)], angle, stroke, fill, true)

func _draw_shield(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var pts: Array = [Vector2(0, -r * 0.88), Vector2(r * 0.72, -r * 0.56), Vector2(r * 0.64, r * 0.18), Vector2(0, r * 0.90), Vector2(-r * 0.64, r * 0.18), Vector2(-r * 0.72, -r * 0.56)]
	_draw_poly_rot(c, pos, pts, angle, stroke, fill, true)
	c.draw_line(pos + _rot(Vector2(0, -r * 0.58), angle), pos + _rot(Vector2(0, r * 0.56), angle), stroke, 1.1, true)
	c.draw_line(pos + _rot(Vector2(-r * 0.42, -r * 0.12), angle), pos + _rot(Vector2(r * 0.42, -r * 0.12), angle), stroke, 1.1, true)

func _draw_potion(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var pts: Array = [Vector2(-r * 0.22, -r * 0.84), Vector2(r * 0.22, -r * 0.84), Vector2(r * 0.22, -r * 0.40), Vector2(r * 0.68, r * 0.24), Vector2(r * 0.46, r * 0.78), Vector2(-r * 0.46, r * 0.78), Vector2(-r * 0.68, r * 0.24), Vector2(-r * 0.22, -r * 0.40)]
	_draw_poly_rot(c, pos, pts, angle, stroke, fill, true)
	c.draw_line(pos + _rot(Vector2(-r * 0.44, r * 0.28), angle), pos + _rot(Vector2(r * 0.44, r * 0.28), angle), stroke, 1.2, true)

func _draw_castle(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	var pts: Array = [
		Vector2(-r * 0.66, r * 0.76), Vector2(-r * 0.66, -r * 0.42), Vector2(-r * 0.44, -r * 0.42), Vector2(-r * 0.44, -r * 0.78),
		Vector2(-r * 0.16, -r * 0.78), Vector2(-r * 0.16, -r * 0.48), Vector2(r * 0.16, -r * 0.48), Vector2(r * 0.16, -r * 0.78),
		Vector2(r * 0.44, -r * 0.78), Vector2(r * 0.44, -r * 0.42), Vector2(r * 0.66, -r * 0.42), Vector2(r * 0.66, r * 0.76)
	]
	_draw_poly_rot(c, pos, pts, angle, stroke, fill, true)

func _draw_key(c: Control, pos: Vector2, r: float, angle: float, stroke: Color) -> void:
	c.draw_arc(pos + _rot(Vector2(-r * 0.44, 0), angle), r * 0.34, 0.0, TAU, 16, stroke, 1.35, true)
	c.draw_line(pos + _rot(Vector2(-r * 0.10, 0), angle), pos + _rot(Vector2(r * 0.86, 0), angle), stroke, 1.35, true)
	c.draw_line(pos + _rot(Vector2(r * 0.50, 0), angle), pos + _rot(Vector2(r * 0.50, r * 0.34), angle), stroke, 1.35, true)
	c.draw_line(pos + _rot(Vector2(r * 0.78, 0), angle), pos + _rot(Vector2(r * 0.78, r * 0.26), angle), stroke, 1.35, true)

func _draw_scroll(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	_draw_poly_rot(c, pos, [Vector2(-r * 0.54, -r * 0.68), Vector2(r * 0.54, -r * 0.68), Vector2(r * 0.54, r * 0.68), Vector2(-r * 0.54, r * 0.68)], angle, stroke, fill, true)
	c.draw_line(pos + _rot(Vector2(-r * 0.30, -r * 0.24), angle), pos + _rot(Vector2(r * 0.28, -r * 0.24), angle), stroke, 1.1, true)
	c.draw_line(pos + _rot(Vector2(-r * 0.30, r * 0.04), angle), pos + _rot(Vector2(r * 0.28, r * 0.04), angle), stroke, 1.1, true)
	c.draw_line(pos + _rot(Vector2(-r * 0.30, r * 0.32), angle), pos + _rot(Vector2(r * 0.12, r * 0.32), angle), stroke, 1.1, true)

func _draw_lantern(c: Control, pos: Vector2, r: float, angle: float, stroke: Color, fill: Color) -> void:
	_draw_poly_rot(c, pos, [Vector2(-r * 0.42, -r * 0.54), Vector2(r * 0.42, -r * 0.54), Vector2(r * 0.50, r * 0.52), Vector2(-r * 0.50, r * 0.52)], angle, stroke, fill, true)
	c.draw_arc(pos + _rot(Vector2(0, -r * 0.66), angle), r * 0.24, angle + PI, angle + TAU, 10, stroke, 1.2, true)
	c.draw_arc(pos, r * 0.16, 0.0, TAU, 10, stroke, 1.2, true)

func _draw_micro(c: Control, pos: Vector2, r: float, angle: float, kind: int, stroke: Color, fill: Color) -> void:
	match kind % 3:
		0:
			c.draw_line(pos + _rot(Vector2(0, -r), angle), pos + _rot(Vector2(0, r), angle), stroke, 1.1, true)
			c.draw_line(pos + _rot(Vector2(-r, 0), angle), pos + _rot(Vector2(r, 0), angle), stroke, 1.1, true)
		1:
			c.draw_arc(pos, r * 0.68, 0.0, TAU, 12, stroke, 1.1, true)
		_:
			_draw_poly_rot(c, pos, [Vector2(0, -r * 0.85), Vector2(r * 0.68, 0), Vector2(0, r * 0.85), Vector2(-r * 0.68, 0)], angle, stroke, fill, true)

func _draw_space_motif(idx: int, pos: Vector2, r: float, rot: float) -> void:
	match idx % 10:
		0: _draw_planet(_overlay, pos, r, rot, _vector_stroke, _vector_fill)
		1: _draw_star4(_overlay, pos, r * 0.82, rot, _vector_stroke, _vector_fill)
		2: _draw_crescent(_overlay, pos, r * 0.88, rot, _vector_stroke)
		3: _draw_rocket(_overlay, pos, r * 0.94, rot, _vector_stroke, _vector_fill)
		4: _draw_ufo(_overlay, pos, r * 0.95, rot * 0.5, _vector_stroke, _vector_fill)
		5: _draw_satellite(_overlay, pos, r * 0.92, rot, _vector_stroke, _vector_fill)
		6: _draw_comet(_overlay, pos, r * 0.96, rot, _vector_stroke, _vector_fill)
		7: _draw_constellation(_overlay, pos, r * 0.95, rot, _vector_stroke)
		8: _draw_galaxy(_overlay, pos, r * 0.92, rot, _vector_stroke)
		_: _draw_astronaut(_overlay, pos, r * 0.86, rot * 0.5, _vector_stroke, _vector_fill)

func _draw_nature_motif(idx: int, pos: Vector2, r: float, rot: float) -> void:
	match idx % 10:
		0: _draw_leaf(_overlay, pos, r * 0.94, rot, _vector_stroke, _vector_fill)
		1: _draw_pine(_overlay, pos, r * 0.96, rot * 0.30, _vector_stroke, _vector_fill)
		2: _draw_mountain(_overlay, pos, r * 1.02, rot * 0.18, _vector_stroke, _vector_fill)
		3: _draw_cloud(_overlay, pos, r * 0.95, rot * 0.22, _vector_stroke)
		4: _draw_flower(_overlay, pos, r * 0.88, rot, _vector_stroke, _vector_fill)
		5: _draw_sun(_overlay, pos, r * 0.88, rot, _vector_stroke, _vector_fill)
		6: _draw_mushroom(_overlay, pos, r * 0.88, rot * 0.35, _vector_stroke, _vector_fill)
		7: _draw_raindrop(_overlay, pos, r * 0.82, rot * 0.4, _vector_stroke, _vector_fill)
		8: _draw_butterfly(_overlay, pos, r * 0.92, rot * 0.6, _vector_stroke, _vector_fill)
		_: _draw_sprout(_overlay, pos, r * 0.90, rot * 0.35, _vector_stroke, _vector_fill)

func _draw_fantasy_motif(idx: int, pos: Vector2, r: float, rot: float) -> void:
	match idx % 10:
		0: _draw_d20(_overlay, pos, r * 0.92, rot, _vector_stroke, _vector_fill)
		1: _draw_sword(_overlay, pos, r * 0.96, rot, _vector_stroke)
		2: _draw_crown(_overlay, pos, r * 0.90, rot * 0.35, _vector_stroke, _vector_fill)
		3: _draw_compass(_overlay, pos, r * 0.92, rot, _vector_stroke, _vector_fill)
		4: _draw_shield(_overlay, pos, r * 0.90, rot * 0.35, _vector_stroke, _vector_fill)
		5: _draw_potion(_overlay, pos, r * 0.88, rot * 0.45, _vector_stroke, _vector_fill)
		6: _draw_castle(_overlay, pos, r * 0.92, rot * 0.20, _vector_stroke, _vector_fill)
		7: _draw_key(_overlay, pos, r * 0.92, rot, _vector_stroke)
		8: _draw_scroll(_overlay, pos, r * 0.88, rot * 0.45, _vector_stroke, _vector_fill)
		_: _draw_lantern(_overlay, pos, r * 0.88, rot * 0.35, _vector_stroke, _vector_fill)

func _draw_tg_overlay() -> void:
	if _overlay == null or not _is_tg_pattern(_active_pat):
		return
	var sz: Vector2 = _overlay.size
	if sz.x < 16.0 or sz.y < 16.0:
		return

	var rng := RandomNumberGenerator.new()
	var base_seed: int = 101
	if _active_pat == "tg_space":
		base_seed = 4021
	elif _active_pat == "tg_nature":
		base_seed = 7331
	elif _active_pat == "tg_fantasy":
		base_seed = 9187
	else:
		base_seed = 1337 + ThemeManager.bg_random_seed * 97
	rng.seed = base_seed

	# Плотная телеграмм-сетка с разным масштабом элементов + мелкие акценты в промежутках
	var step: float = 68.0
	var cols: int = int(ceil(sz.x / step)) + 2
	var rows: int = int(ceil(sz.y / step)) + 2
	var size_tiers: Array[float] = [9.5, 12.0, 14.5, 17.5, 20.5]

	for row in range(rows):
		for col in range(cols):
			var jx: float = rng.randf_range(-14.0, 14.0)
			var jy: float = rng.randf_range(-14.0, 14.0)
			var stagger: float = (step * 0.48) if (row % 2 == 1) else 0.0
			var pos := Vector2(col * step + stagger + jx, row * step + jy)
			var tier_r: float = size_tiers[(row * 3 + col * 2 + rng.randi()) % size_tiers.size()]
			var r: float = tier_r + rng.randf_range(-1.4, 1.6)
			var rot: float = rng.randf_range(-0.62, 0.62)
			var pick: int = (row * 7 + col * 3 + rng.randi())

			if _active_pat == "tg_space":
				_draw_space_motif(pick, pos, r, rot)
			elif _active_pat == "tg_nature":
				_draw_nature_motif(pick, pos, r, rot)
			elif _active_pat == "tg_fantasy":
				_draw_fantasy_motif(pick, pos, r, rot)
			else:
				var bucket: int = pick % 30
				if bucket < 10:
					_draw_space_motif(bucket, pos, r, rot)
				elif bucket < 20:
					_draw_nature_motif(bucket - 10, pos, r, rot)
				else:
					_draw_fantasy_motif(bucket - 20, pos, r, rot)

			# Мелкий декоративный акцент между основными рисунками
			if (row + col) % 2 == 0 or rng.randf() > 0.35:
				var fpos := pos + Vector2(step * 0.50 + rng.randf_range(-9.0, 9.0), step * 0.46 + rng.randf_range(-9.0, 9.0))
				var fr: float = rng.randf_range(3.6, 6.2)
				_draw_micro(_overlay, fpos, fr, rng.randf_range(-0.8, 0.8), rng.randi(), _vector_stroke, _vector_fill)

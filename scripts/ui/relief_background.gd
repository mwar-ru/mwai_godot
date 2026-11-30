class_name ReliefBackground
extends ColorRect

const SHADER_CODE := """
shader_type canvas_item;

uniform vec4 base_color : source_color = vec4(0.933, 0.949, 0.965, 1.0);
uniform vec4 tint_color : source_color = vec4(0.890, 0.918, 0.957, 1.0);
uniform vec4 line_color : source_color = vec4(0.145, 0.388, 0.922, 0.16);
uniform int pattern_mode = 0;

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
	float grad = clamp(length(UV - vec2(0.15, 0.10)) * 1.15, 0.0, 1.0);
	vec3 bg = mix(tint_color.rgb, base_color.rgb, grad);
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
		// 1: Соты (гексагональная решётка)
		vec2 s = vec2(1.0, 1.7320508);
		vec2 uv = px / 46.0;
		vec2 a = mod(uv, s) - s * 0.5;
		vec2 b = mod(uv - s * 0.5, s) - s * 0.5;
		vec2 gv = dot(a, a) < dot(b, b) ? a : b;
		float d = hex_dist(gv);
		float edge = smoothstep(0.455, 0.495, d);
		float dot_c = (1.0 - smoothstep(0.04, 0.075, length(gv))) * 0.65;
		mask = max(edge, dot_c);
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
	}

	vec3 col = mix(bg, line_color.rgb, clamp(mask, 0.0, 1.0) * line_color.a);
	COLOR = vec4(col, 1.0);
}
"""

var _mat: ShaderMaterial

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: Shader = Shader.new()
	sh.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	material = _mat
	apply_style("scifi", ThemeManager.is_dark(), ThemeManager.bg_pattern)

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
		_:
			return 0

func apply_style(genre: String, dark_mode: bool, pattern_name: String = "") -> void:
	var active_pat: String = pattern_name if pattern_name != "" else ThemeManager.bg_pattern
	if active_pat == "none":
		visible = false
		return
	visible = true
	if _mat == null:
		return
	var base: Color = Color("#0D121A") if dark_mode else Color("#EEF2F6")
	var tint: Color = Color("#131D2C") if dark_mode else Color("#E3EAF4")
	var line: Color = Color(0.220, 0.741, 0.973, 0.18) if dark_mode else Color(0.145, 0.388, 0.922, 0.14)
	match genre:
		"fantasy":
			base = Color("#13110E") if dark_mode else Color("#F4EFE6")
			tint = Color("#1D1913") if dark_mode else Color("#EBE2D1")
			line = Color(0.831, 0.639, 0.325, 0.18) if dark_mode else Color(0.573, 0.376, 0.125, 0.14)
		"noir":
			base = Color("#0F1116") if dark_mode else Color("#EFEFF1")
			tint = Color("#171A22") if dark_mode else Color("#E3E4E8")
			line = Color(0.580, 0.639, 0.722, 0.16) if dark_mode else Color(0.200, 0.255, 0.333, 0.13)
		"expedition":
			base = Color("#0C141C") if dark_mode else Color("#EDF4F7")
			tint = Color("#13212E") if dark_mode else Color("#DFECF2")
			line = Color(0.361, 0.761, 0.910, 0.18) if dark_mode else Color(0.059, 0.384, 0.541, 0.14)
	_mat.set_shader_parameter("base_color", base)
	_mat.set_shader_parameter("tint_color", tint)
	_mat.set_shader_parameter("line_color", line)
	_mat.set_shader_parameter("pattern_mode", _pattern_to_mode(active_pat))

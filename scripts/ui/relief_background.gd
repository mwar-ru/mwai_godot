class_name ReliefBackground
extends ColorRect

const SHADER_CODE := """
shader_type canvas_item;

uniform vec4 base_color : source_color = vec4(0.968, 0.961, 0.941, 1.0);
uniform vec4 line_color : source_color = vec4(0.114, 0.365, 0.608, 0.065);
uniform float grain_strength = 0.018;
uniform float contour_scale = 5.5;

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

void fragment() {
	vec2 uv = UV * vec2(1.6, 1.0);
	float h = fbm(uv * contour_scale);
	float contour = abs(fract(h * 10.0) - 0.5);
	float line = 1.0 - smoothstep(0.0, 0.045, contour);
	float h_shift = fbm((uv + vec2(0.0025, 0.0025)) * contour_scale);
	float emboss = (h_shift - h) * 0.25;
	float grain = (hash(FRAGCOORD.xy) - 0.5) * grain_strength;
	vec3 col = base_color.rgb + vec3(emboss + grain);
	col = mix(col, line_color.rgb, line * line_color.a);
	COLOR = vec4(col, 1.0);
}
"""

var _mat: ShaderMaterial

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	material = _mat
	apply_style("scifi", ThemeManager.is_dark())

func apply_style(genre: String, dark_mode: bool) -> void:
	if _mat == null:
		return
	var base := Color("#11141B") if dark_mode else Color("#F7F5F0")
	var line := Color(0.353, 0.663, 0.902, 0.08) if dark_mode else Color(0.114, 0.365, 0.608, 0.065)
	var scale := 5.5
	match genre:
		"fantasy":
			base = Color("#161412") if dark_mode else Color("#F6F1E6")
			line = Color(0.851, 0.659, 0.306, 0.085) if dark_mode else Color(0.549, 0.384, 0.149, 0.07)
			scale = 4.2
		"noir":
			base = Color("#121316") if dark_mode else Color("#F2F1EE")
			line = Color(0.580, 0.639, 0.722, 0.07) if dark_mode else Color(0.200, 0.255, 0.333, 0.06)
			scale = 7.0
		"expedition":
			base = Color("#0F161D") if dark_mode else Color("#F1F5F7")
			line = Color(0.220, 0.741, 0.973, 0.085) if dark_mode else Color(0.059, 0.384, 0.541, 0.07)
			scale = 6.2
	_mat.set_shader_parameter("base_color", base)
	_mat.set_shader_parameter("line_color", line)
	_mat.set_shader_parameter("contour_scale", scale)

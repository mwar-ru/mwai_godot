class_name ThemeManager
extends RefCounted

enum ThemeMode { SYSTEM, LIGHT, DARK }

const PREFS_PATH := "user://theme_prefs.cfg"
const UI_SCALE_MIN: float = 0.65
const UI_SCALE_MAX: float = 1.60
const UI_SCALE_STEP: float = 0.05
const INPUT_MIN_LINES_MIN: int = 1
const INPUT_MIN_LINES_MAX: int = 9
const INPUT_MIN_LINES_DEFAULT: int = 3
const BG_PATTERNS: Array[String] = ["hex", "tg_space", "tg_nature", "tg_fantasy", "tg_random", "topo", "dots", "waves", "diamonds", "none"]

static var current_mode: int = ThemeMode.SYSTEM
static var ui_scale_landscape: float = 1.0
static var ui_scale_portrait: float = 1.0
static var input_min_lines_portrait: int = INPUT_MIN_LINES_DEFAULT
static var input_min_lines_landscape: int = INPUT_MIN_LINES_DEFAULT
static var top_inset_portrait: bool = false
static var top_inset_landscape: bool = false
static var last_font_size: int = 16
static var bg_pattern: String = "hex"
static var bg_random_seed: int = 1
static var _resolved_dark: bool = true
static var _theme_initialized: bool = false
static var _desktop_fonts_ready: bool = false
static var _ui_font: Font = null
static var _ui_font_bold: Font = null
static var _ui_font_italic: Font = null
static var _ui_font_bold_italic: Font = null
static var _ui_font_mono: Font = null
static var _ui_font_mono_bold: Font = null
static var _ui_font_mono_italic: Font = null
static var _last_calibrated_dpi: int = 96
static var _last_calibrated_scale: float = 1.0
static var _cached_theme: Theme = null
static var _cached_theme_font_size: int = -1
static var _cached_theme_dark: bool = true
static var _checkbox_icon_cache: Dictionary = {}
const CODE_FONT_MIN: int = 9
const CODE_FONT_MAX: int = 26
static var code_font_size: int = 0 # 0 = Авто (основной шрифт - 2, т.е. на 1 пт меньше прежнего базового)
static var code_word_wrap: bool = false
static var remote_readonly: bool = false

const _DARK_PALETTE := {
	"bg_canvas": Color("#0D121A"),
	"bg_panel": Color(0.082, 0.110, 0.153, 0.88),
	"bg_subtle": Color("#1C2535"),
	"bg_hover": Color("#243147"),
	"user_bubble": Color(0.106, 0.196, 0.322, 0.90),
	"user_border": Color("#2E5282"),
	"border": Color("#253145"),
	"accent": Color("#38BDF8"),
	"text": Color("#EDF2F8"),
	"text_muted": Color("#8A9AB3"),
	"map_line": Color(0.220, 0.741, 0.973, 0.58),
	"map_node": Color("#1C2535"),
	"map_label_bg": Color(0.05, 0.07, 0.10, 0.90),
}

const _LIGHT_PALETTE := {
	"bg_canvas": Color("#EEF2F6"),
	"bg_panel": Color(1.0, 1.0, 1.0, 0.90),
	"bg_subtle": Color("#E5EBF3"),
	"bg_hover": Color("#D9E3F0"),
	"user_bubble": Color(0.863, 0.922, 1.0, 0.92),
	"user_border": Color("#B4D2FA"),
	"border": Color("#CBD6E4"),
	"accent": Color("#2563EB"),
	"text": Color("#131924"),
	"text_muted": Color("#4B5B73"),
	"map_line": Color(0.145, 0.388, 0.922, 0.55),
	"map_node": Color("#FFFFFF"),
	"map_label_bg": Color(0.96, 0.97, 0.99, 0.93),
}

static func load_prefs() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(PREFS_PATH) == OK:
		var saved: int = int(cfg.get_value("theme", "mode", ThemeMode.SYSTEM))
		if saved == ThemeMode.SYSTEM or saved == ThemeMode.LIGHT or saved == ThemeMode.DARK:
			current_mode = saved
		ui_scale_landscape = clampf(float(cfg.get_value("ui", "scale_landscape", 1.0)), UI_SCALE_MIN, UI_SCALE_MAX)
		ui_scale_portrait = clampf(float(cfg.get_value("ui", "scale_portrait", 1.0)), UI_SCALE_MIN, UI_SCALE_MAX)
		input_min_lines_portrait = clampi(int(cfg.get_value("ui", "input_min_lines_portrait", INPUT_MIN_LINES_DEFAULT)), INPUT_MIN_LINES_MIN, INPUT_MIN_LINES_MAX)
		input_min_lines_landscape = clampi(int(cfg.get_value("ui", "input_min_lines_landscape", INPUT_MIN_LINES_DEFAULT)), INPUT_MIN_LINES_MIN, INPUT_MIN_LINES_MAX)
		top_inset_portrait = bool(cfg.get_value("ui", "top_inset_portrait", false))
		top_inset_landscape = bool(cfg.get_value("ui", "top_inset_landscape", false))
		var saved_pat: String = str(cfg.get_value("ui", "bg_pattern_v2", "hex"))
		if BG_PATTERNS.has(saved_pat):
			bg_pattern = saved_pat
		bg_random_seed = maxi(1, int(cfg.get_value("ui", "bg_random_seed", 1)))
		var saved_cfs: int = int(cfg.get_value("ui", "code_font_size", 0))
		code_font_size = clampi(saved_cfs, CODE_FONT_MIN, CODE_FONT_MAX) if saved_cfs > 0 else 0
		code_word_wrap = bool(cfg.get_value("ui", "code_word_wrap", false))
	refresh_system_theme()

static func save_prefs() -> void:
	if remote_readonly:
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("theme", "mode", current_mode)
	cfg.set_value("ui", "scale_landscape", snappedf(ui_scale_landscape, 0.01))
	cfg.set_value("ui", "scale_portrait", snappedf(ui_scale_portrait, 0.01))
	cfg.set_value("ui", "input_min_lines_portrait", input_min_lines_portrait)
	cfg.set_value("ui", "input_min_lines_landscape", input_min_lines_landscape)
	cfg.set_value("ui", "top_inset_portrait", top_inset_portrait)
	cfg.set_value("ui", "top_inset_landscape", top_inset_landscape)
	cfg.set_value("ui", "bg_pattern_v2", bg_pattern)
	cfg.set_value("ui", "bg_random_seed", bg_random_seed)
	cfg.set_value("ui", "code_font_size", code_font_size)
	cfg.set_value("ui", "code_word_wrap", code_word_wrap)
	cfg.save(PREFS_PATH)

static func export_theme_env() -> Dictionary:
	return {
		"mode": current_mode,
		"bg_pattern": bg_pattern,
		"bg_random_seed": bg_random_seed,
		"code_word_wrap": code_word_wrap
	}

static func apply_remote_theme_env(env: Dictionary) -> bool:
	remote_readonly = true
	var changed: bool = false
	var prev_dark: bool = is_dark()
	var nm: int = int(env.get("mode", current_mode))
	if (nm == ThemeMode.SYSTEM or nm == ThemeMode.LIGHT or nm == ThemeMode.DARK) and nm != current_mode:
		current_mode = nm
		changed = true
	var np: String = str(env.get("bg_pattern", bg_pattern))
	if BG_PATTERNS.has(np) and np != bg_pattern:
		bg_pattern = np
		changed = true
	var ns: int = int(env.get("bg_random_seed", bg_random_seed))
	if ns != bg_random_seed:
		bg_random_seed = ns
		changed = true
	var nw: bool = bool(env.get("code_word_wrap", code_word_wrap))
	if nw != code_word_wrap:
		code_word_wrap = nw
		changed = true
	refresh_system_theme()
	if is_dark() != prev_dark:
		changed = true
	if changed:
		_cached_theme = null
	return changed

static func restore_local_theme_env(backup: Dictionary) -> void:
	remote_readonly = false
	if backup.is_empty():
		return
	var bm: int = int(backup.get("mode", ThemeMode.SYSTEM))
	if bm == ThemeMode.SYSTEM or bm == ThemeMode.LIGHT or bm == ThemeMode.DARK:
		current_mode = bm
	var bp: String = str(backup.get("bg_pattern", "hex"))
	if BG_PATTERNS.has(bp):
		bg_pattern = bp
	bg_random_seed = int(backup.get("bg_random_seed", 1))
	code_word_wrap = bool(backup.get("code_word_wrap", false))
	refresh_system_theme()
	_cached_theme = null

static func get_code_font_size(base_font_size: int = -1) -> int:
	if code_font_size >= CODE_FONT_MIN:
		return clampi(code_font_size, CODE_FONT_MIN, CODE_FONT_MAX)
	var bf: int = base_font_size if base_font_size > 0 else last_font_size
	return clampi(bf - 2, CODE_FONT_MIN, CODE_FONT_MAX)

static func set_code_font_size(sz: int) -> void:
	code_font_size = clampi(sz, CODE_FONT_MIN, CODE_FONT_MAX) if sz > 0 else 0
	save_prefs()

static func set_code_word_wrap(enabled: bool) -> void:
	code_word_wrap = enabled
	save_prefs()

static func get_input_min_lines(is_portrait: bool) -> int:
	return input_min_lines_portrait if is_portrait else input_min_lines_landscape

static func set_input_min_lines_portrait(lines: int) -> void:
	input_min_lines_portrait = clampi(lines, INPUT_MIN_LINES_MIN, INPUT_MIN_LINES_MAX)
	save_prefs()

static func set_input_min_lines_landscape(lines: int) -> void:
	input_min_lines_landscape = clampi(lines, INPUT_MIN_LINES_MIN, INPUT_MIN_LINES_MAX)
	save_prefs()

static func set_top_inset_portrait(enabled: bool) -> void:
	top_inset_portrait = enabled
	save_prefs()

static func set_top_inset_landscape(enabled: bool) -> void:
	top_inset_landscape = enabled
	save_prefs()

static func set_bg_pattern(pat: String) -> void:
	if BG_PATTERNS.has(pat):
		bg_pattern = pat
		save_prefs()

static func reshuffle_bg_pattern() -> void:
	bg_random_seed = ((bg_random_seed * 1103515245 + 12345) & 0x7fffffff) % 99991 + 1
	save_prefs()

static func get_bg_pattern_label(pat: String) -> String:
	match pat:
		"hex":
			return "Соты"
		"tg_space":
			return "🌌 Космос"
		"tg_nature":
			return "🌿 Природа"
		"tg_fantasy":
			return "🏰 Квесты"
		"tg_random":
			return "🎲 Случайный"
		"topo":
			return "Топография"
		"dots":
			return "Точки"
		"waves":
			return "Волны"
		"diamonds":
			return "Ромбы"
		"none":
			return "Без узора"
		_:
			return "Соты"

static func set_ui_scale_landscape(val: float) -> void:
	ui_scale_landscape = snappedf(clampf(val, UI_SCALE_MIN, UI_SCALE_MAX), 0.01)
	save_prefs()

static func set_ui_scale_portrait(val: float) -> void:
	ui_scale_portrait = snappedf(clampf(val, UI_SCALE_MIN, UI_SCALE_MAX), 0.01)
	save_prefs()

static func reset_ui_scales() -> void:
	ui_scale_landscape = 1.0
	ui_scale_portrait = 1.0
	save_prefs()

static func reset_ui_scale_for_orientation(is_portrait: bool) -> void:
	if is_portrait:
		ui_scale_portrait = 1.0
	else:
		ui_scale_landscape = 1.0
	save_prefs()

static func set_mode(mode: int) -> void:
	current_mode = mode
	save_prefs()
	refresh_system_theme()

static func cycle_mode() -> void:
	if current_mode == ThemeMode.SYSTEM:
		set_mode(ThemeMode.LIGHT)
	elif current_mode == ThemeMode.LIGHT:
		set_mode(ThemeMode.DARK)
	else:
		set_mode(ThemeMode.SYSTEM)

static func get_mode_label() -> String:
	if current_mode == ThemeMode.LIGHT:
		return "☀️ Светлая"
	if current_mode == ThemeMode.DARK:
		return "🌙 Тёмная"
	return "🌓 Авто"

static func refresh_system_theme() -> void:
	_theme_initialized = true
	if current_mode == ThemeMode.LIGHT:
		_resolved_dark = false
	elif current_mode == ThemeMode.DARK:
		_resolved_dark = true
	else:
		if DisplayServer.get_name() != "headless" and DisplayServer.is_dark_mode_supported():
			_resolved_dark = DisplayServer.is_dark_mode()
		else:
			_resolved_dark = true

static func is_dark() -> bool:
	if not _theme_initialized:
		refresh_system_theme()
	return _resolved_dark

static func get_palette() -> Dictionary:
	return _DARK_PALETTE if is_dark() else _LIGHT_PALETTE

static func recalibrate_fonts_for_display(dpi: int, scale_f: float) -> void:
	if dpi > 48:
		_last_calibrated_dpi = dpi
	_last_calibrated_scale = clampf(scale_f, 1.0, 3.0)
	_desktop_fonts_ready = false
	_ensure_desktop_fonts()

static func _ensure_desktop_fonts() -> void:
	if _desktop_fonts_ready:
		return
	_desktop_fonts_ready = true
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("android") or OS.has_feature("ios"):
		return
	if _last_calibrated_dpi <= 48:
		var scr_d: int = DisplayServer.screen_get_dpi(DisplayServer.SCREEN_PRIMARY)
		_last_calibrated_dpi = scr_d if scr_d > 48 else 96
	var ui_names: PackedStringArray = PackedStringArray(["Segoe UI", "Inter", "SF Pro Text", "Ubuntu", "Noto Sans", "DejaVu Sans"])
	var mono_names: PackedStringArray = PackedStringArray(["Cascadia Mono", "Cascadia Code", "Consolas", "JetBrains Mono", "SF Mono", "DejaVu Sans Mono", "Noto Sans Mono"])
	_ui_font = _make_crisp_system_font(ui_names, 400, false)
	_ui_font_bold = _make_crisp_system_font(ui_names, 700, false)
	_ui_font_italic = _make_crisp_system_font(ui_names, 400, true)
	_ui_font_bold_italic = _make_crisp_system_font(ui_names, 700, true)
	_ui_font_mono = _make_crisp_system_font(mono_names, 400, false)
	_ui_font_mono_bold = _make_crisp_system_font(mono_names, 700, false)
	_ui_font_mono_italic = _make_crisp_system_font(mono_names, 400, true)

static func get_mono_font() -> Font:
	_ensure_desktop_fonts()
	return _ui_font_mono

static func get_mono_bold_font() -> Font:
	_ensure_desktop_fonts()
	return _ui_font_mono_bold if _ui_font_mono_bold != null else _ui_font_mono

static func get_mono_italic_font() -> Font:
	_ensure_desktop_fonts()
	return _ui_font_mono_italic if _ui_font_mono_italic != null else _ui_font_mono

static func _make_crisp_system_font(names: PackedStringArray, weight: int, italic: bool) -> SystemFont:
	var sf: SystemFont = SystemFont.new()
	sf.font_names = names
	sf.font_weight = weight
	sf.font_italic = italic
	# Используем FONT_ANTIALIASING_GRAY + HINTING_LIGHT + SUBPIXEL_POSITIONING_AUTO (при snap_2d_vertices_to_pixel=false):
	# это даёт мягкое равномерное сглаживание контуров букв на всех мониторах и НЕ инвертирует цветные RGBA-глифы эмодзи (в отличие от LCD).
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sf.hinting = TextServer.HINTING_LIGHT
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	sf.force_autohinter = false
	sf.oversampling = 0.0
	sf.allow_system_fallback = true
	sf.multichannel_signed_distance_field = false
	sf.generate_mipmaps = false
	return sf

static func _dist_to_segment(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> float:
	var dx: float = bx - ax
	var dy: float = by - ay
	var len_sq: float = dx * dx + dy * dy
	if len_sq <= 0.0001:
		return sqrt((px - ax) * (px - ax) + (py - ay) * (py - ay))
	var t: float = clampf(((px - ax) * dx + (py - ay) * dy) / len_sq, 0.0, 1.0)
	var cx: float = ax + t * dx
	var cy: float = ay + t * dy
	return sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy))

static func _get_checkbox_icon(checked: bool, dark: bool, disabled: bool, sz: int) -> ImageTexture:
	var key: String = "%d_%d_%d_%d" % [1 if checked else 0, 1 if dark else 0, 1 if disabled else 0, sz]
	if _checkbox_icon_cache.has(key):
		return _checkbox_icon_cache[key] as ImageTexture
	var img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	var inset: float = 1.5
	var box_half: float = half - inset
	var radius: float = clampf(float(sz) * 0.24, 3.0, 6.0)
	var border_w: float = clampf(float(sz) * 0.10, 1.7, 2.4)
	var alpha_mul: float = 0.45 if disabled else 1.0

	var fill_col: Color
	var border_col: Color
	var tick_col: Color
	if checked:
		fill_col = Color("#38BDF8") if dark else Color("#2563EB")
		border_col = Color("#7DD3FC") if dark else Color("#1D4ED8")
		tick_col = Color("#08111E") if dark else Color("#FFFFFF")
	else:
		fill_col = Color("#1E293B") if dark else Color("#FFFFFF")
		border_col = Color("#7C8EA8") if dark else Color("#64748B")
		tick_col = Color(0, 0, 0, 0)

	var p1x: float = float(sz) * 0.25
	var p1y: float = float(sz) * 0.52
	var p2x: float = float(sz) * 0.43
	var p2y: float = float(sz) * 0.71
	var p3x: float = float(sz) * 0.77
	var p3y: float = float(sz) * 0.30
	var tick_half_w: float = clampf(float(sz) * 0.095, 1.35, 2.1)

	for y in range(sz):
		var py: float = float(y) + 0.5
		for x in range(sz):
			var px: float = float(x) + 0.5
			var qx: float = absf(px - half) - (box_half - radius)
			var qy: float = absf(py - half) - (box_half - radius)
			var out_d: float = sqrt(maxf(qx, 0.0) * maxf(qx, 0.0) + maxf(qy, 0.0) * maxf(qy, 0.0))
			var in_d: float = minf(maxf(qx, qy), 0.0)
			var sdf: float = out_d + in_d - radius
			var cov: float = clampf(0.5 - sdf, 0.0, 1.0)
			if cov <= 0.001:
				continue
			var border_t: float = clampf(sdf + border_w + 0.5, 0.0, 1.0)
			var col: Color = fill_col.lerp(border_col, border_t)
			if checked:
				var d1: float = _dist_to_segment(px, py, p1x, p1y, p2x, p2y)
				var d2: float = _dist_to_segment(px, py, p2x, p2y, p3x, p3y)
				var td: float = minf(d1, d2)
				var tick_cov: float = clampf(tick_half_w + 0.55 - td, 0.0, 1.0)
				if tick_cov > 0.001:
					col = col.lerp(tick_col, tick_cov)
			col.a *= cov * alpha_mul
			img.set_pixel(x, y, col)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_checkbox_icon_cache[key] = tex
	return tex

static func create_theme(font_size: int = 16) -> Theme:
	refresh_system_theme()
	_ensure_desktop_fonts()
	last_font_size = font_size
	if _cached_theme != null and _cached_theme_font_size == font_size and _cached_theme_dark == _resolved_dark:
		return _cached_theme
	var p: Dictionary = get_palette()
	var th: Theme = Theme.new()
	th.default_font_size = font_size
	if _ui_font != null:
		th.default_font = _ui_font
		th.set_font("normal_font", "RichTextLabel", _ui_font)
		if _ui_font_bold != null:
			th.set_font("bold_font", "RichTextLabel", _ui_font_bold)
		if _ui_font_italic != null:
			th.set_font("italics_font", "RichTextLabel", _ui_font_italic)
		if _ui_font_bold_italic != null:
			th.set_font("bold_italics_font", "RichTextLabel", _ui_font_bold_italic)
		if _ui_font_mono != null:
			th.set_font("mono_font", "RichTextLabel", _ui_font_mono)
			th.set_font("font", "CodeEdit", _ui_font_mono)
	var accent_col: Color = p["accent"]
	var sel_col: Color = Color(accent_col.r, accent_col.g, accent_col.b, 0.28)

	for ctrl in ["Button", "Label", "LineEdit", "TextEdit", "CodeEdit", "OptionButton", "PopupMenu", "CheckBox", "CheckButton", "SpinBox", "TabBar", "MenuButton"]:
		th.set_font_size("font_size", ctrl, font_size)
		th.set_color("font_color", ctrl, p["text"])
		th.set_color("font_hover_color", ctrl, p["text"])
		th.set_color("font_hover_pressed_color", ctrl, p["text"])
		th.set_color("font_pressed_color", ctrl, p["text"])
		th.set_color("font_focus_color", ctrl, p["text"])
		th.set_color("font_disabled_color", ctrl, p["text_muted"])

	th.set_color("default_color", "RichTextLabel", p["text"])
	th.set_color("selection_color", "RichTextLabel", sel_col)
	th.set_color("selection_color", "LineEdit", sel_col)
	th.set_color("selection_color", "TextEdit", sel_col)
	th.set_color("selection_color", "CodeEdit", sel_col)
	th.set_color("font_placeholder_color", "LineEdit", p["text_muted"])
	th.set_color("font_placeholder_color", "TextEdit", p["text_muted"])
	th.set_color("caret_color", "LineEdit", accent_col)
	th.set_color("caret_color", "TextEdit", accent_col)
	th.set_color("font_readonly_color", "CodeEdit", p["text"])
	th.set_color("title_color", "Window", p["text"])

	var sb_panel: StyleBoxFlat = CommonStyle.make_flat_stylebox(p["bg_panel"], p["border"], 1, 11, 10, 7, 0, 0.0)
	sb_panel.anti_aliasing = true
	sb_panel.anti_aliasing_size = 1.0
	th.set_stylebox("panel", "PanelContainer", sb_panel)
	th.set_stylebox("embedded_border", "Window", sb_panel)

	var sb_popup: StyleBoxFlat = sb_panel.duplicate() as StyleBoxFlat
	sb_popup.border_color = accent_col
	sb_popup.shadow_size = 6
	th.set_stylebox("panel", "PopupMenu", sb_popup)

	var sb_popup_hover: StyleBoxFlat = CommonStyle.make_flat_stylebox(p["bg_hover"], Color(0, 0, 0, 0), 0, 8, 8, 4)
	th.set_stylebox("hover", "PopupMenu", sb_popup_hover)

	var sb_sep: StyleBoxLine = StyleBoxLine.new()
	sb_sep.color = p["border"]
	sb_sep.thickness = 1
	th.set_stylebox("separator", "PopupMenu", sb_sep)
	th.set_stylebox("separator", "HSeparator", sb_sep)

	var sb_btn: StyleBoxFlat = CommonStyle.make_flat_stylebox(p["bg_subtle"], p["border"], 1, 9, 10, 4)
	th.set_stylebox("normal", "Button", sb_btn)
	th.set_stylebox("normal", "OptionButton", sb_btn)
	th.set_stylebox("normal", "MenuButton", sb_btn)

	var sb_btn_hover: StyleBoxFlat = sb_btn.duplicate() as StyleBoxFlat
	sb_btn_hover.bg_color = p["bg_hover"]
	sb_btn_hover.border_color = accent_col
	th.set_stylebox("hover", "Button", sb_btn_hover)
	th.set_stylebox("hover", "OptionButton", sb_btn_hover)
	th.set_stylebox("hover", "MenuButton", sb_btn_hover)

	var sb_btn_pressed: StyleBoxFlat = sb_btn_hover.duplicate() as StyleBoxFlat
	sb_btn_pressed.set_border_width_all(2)
	th.set_stylebox("pressed", "Button", sb_btn_pressed)
	th.set_stylebox("pressed", "OptionButton", sb_btn_pressed)

	var subtle_col: Color = p["bg_subtle"]
	var sb_btn_disabled: StyleBoxFlat = sb_btn.duplicate() as StyleBoxFlat
	sb_btn_disabled.bg_color = Color(subtle_col, 0.55)
	th.set_stylebox("disabled", "Button", sb_btn_disabled)

	var sb_check: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 4, 3)
	for chk_ctrl in ["CheckBox", "CheckButton"]:
		th.set_stylebox("normal", chk_ctrl, sb_check)
		th.set_stylebox("hover", chk_ctrl, sb_check)
		th.set_stylebox("pressed", chk_ctrl, sb_check)
		th.set_stylebox("hover_pressed", chk_ctrl, sb_check)
		th.set_stylebox("focus", chk_ctrl, sb_check)

	var chk_sz: int = clampi(roundi(float(font_size) * 1.18), 18, 26)
	var ico_unchecked: ImageTexture = _get_checkbox_icon(false, _resolved_dark, false, chk_sz)
	var ico_checked: ImageTexture = _get_checkbox_icon(true, _resolved_dark, false, chk_sz)
	var ico_unchecked_dis: ImageTexture = _get_checkbox_icon(false, _resolved_dark, true, chk_sz)
	var ico_checked_dis: ImageTexture = _get_checkbox_icon(true, _resolved_dark, true, chk_sz)
	th.set_icon("unchecked", "CheckBox", ico_unchecked)
	th.set_icon("checked", "CheckBox", ico_checked)
	th.set_icon("unchecked_disabled", "CheckBox", ico_unchecked_dis)
	th.set_icon("checked_disabled", "CheckBox", ico_checked_dis)
	th.set_constant("h_separation", "CheckBox", 8)

	var sb_input: StyleBoxFlat = CommonStyle.make_flat_stylebox(p["bg_canvas"], p["border"], 1, 11, 10, 6)
	th.set_stylebox("normal", "LineEdit", sb_input)
	th.set_stylebox("normal", "TextEdit", sb_input)
	th.set_stylebox("normal", "CodeEdit", sb_input)
	th.set_stylebox("read_only", "CodeEdit", sb_input)

	var sb_input_focus: StyleBoxFlat = sb_input.duplicate() as StyleBoxFlat
	sb_input_focus.border_color = accent_col
	th.set_stylebox("focus", "LineEdit", sb_input_focus)
	th.set_stylebox("focus", "TextEdit", sb_input_focus)
	th.set_stylebox("focus", "CodeEdit", sb_input_focus)

	var sb_scroll_track: StyleBoxFlat = StyleBoxFlat.new()
	sb_scroll_track.bg_color = Color(0, 0, 0, 0)
	sb_scroll_track.content_margin_left = 3
	sb_scroll_track.content_margin_right = 3
	sb_scroll_track.content_margin_top = 3
	sb_scroll_track.content_margin_bottom = 3
	var sb_grabber: StyleBoxFlat = StyleBoxFlat.new()
	var muted_col: Color = p["text_muted"]
	sb_grabber.bg_color = Color(muted_col.r, muted_col.g, muted_col.b, 0.35)
	sb_grabber.set_corner_radius_all(5)
	var sb_grabber_hl: StyleBoxFlat = sb_grabber.duplicate() as StyleBoxFlat
	sb_grabber_hl.bg_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.55)
	for sb_ctrl in ["VScrollBar", "HScrollBar"]:
		th.set_stylebox("scroll", sb_ctrl, sb_scroll_track)
		th.set_stylebox("grabber", sb_ctrl, sb_grabber)
		th.set_stylebox("grabber_highlight", sb_ctrl, sb_grabber_hl)
		th.set_stylebox("grabber_pressed", sb_ctrl, sb_grabber_hl)

	var sb_tip: StyleBoxFlat = CommonStyle.make_flat_stylebox(p["bg_panel"], accent_col, 1, 8, 10, 6, 4, 0.24 if is_dark() else 0.12)
	th.set_stylebox("panel", "TooltipPanel", sb_tip)
	th.set_color("font_color", "TooltipLabel", p["text"])
	th.set_color("font_shadow_color", "TooltipLabel", Color(0, 0, 0, 0))
	th.set_font_size("font_size", "TooltipLabel", CommonStyle.caption_font_size())
	if _ui_font != null:
		th.set_font("font", "TooltipLabel", _ui_font)

	if DisplayServer.get_name() != "headless":
		RenderingServer.set_default_clear_color(p["bg_canvas"])
	_cached_theme = th
	_cached_theme_font_size = font_size
	_cached_theme_dark = _resolved_dark
	return th

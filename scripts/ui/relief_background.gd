class_name ReliefBackground
extends Control

var genre: String = "scifi"
var _cached_pat: String = ""
var _cached_seed: int = -1
var _cached_items: Array[Dictionary] = []
var _is_resizing: bool = false
var _resize_redraw_timer: Timer = null

const RANDOM_KEYS: Array[String] = ["space", "nature", "fantasy", "ocean", "botanical", "aurora"]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_resize_redraw_timer = Timer.new()
	_resize_redraw_timer.one_shot = true
	_resize_redraw_timer.wait_time = 0.14
	_resize_redraw_timer.timeout.connect(_on_resize_redraw_settled)
	add_child(_resize_redraw_timer)
	resized.connect(_on_resized)

func _on_resized() -> void:
	_is_resizing = true
	if _resize_redraw_timer != null:
		_resize_redraw_timer.start()
	queue_redraw()

func _on_resize_redraw_settled() -> void:
	_is_resizing = false
	queue_redraw()

func set_genre(new_genre: String) -> void:
	if genre != new_genre:
		genre = new_genre
		queue_redraw()

func refresh_theme() -> void:
	_cached_pat = ""
	_is_resizing = false
	queue_redraw()

func apply_style(new_genre: String, _is_dark_flag: bool = true, _pat: String = "") -> void:
	genre = new_genre
	_cached_pat = ""
	_is_resizing = false
	queue_redraw()

func _is_tg_pattern(pat: String) -> bool:
	return pat == "tg_space" or pat == "tg_nature" or pat == "tg_fantasy" or pat == "tg_random"

func _get_palette() -> Dictionary:
	var dark: bool = ThemeManager.is_dark()
	match genre:
		"fantasy":
			if dark:
				return {"base": Color("#13110e"), "primary": Color("#d4a353"), "secondary": Color("#826e52"), "accent": Color("#e5a93c")}
			return {"base": Color("#f4efe6"), "primary": Color("#926020"), "secondary": Color("#6e5c45"), "accent": Color("#b4690e")}
		"noir":
			if dark:
				return {"base": Color("#0f1116"), "primary": Color("#94a3b8"), "secondary": Color("#64748b"), "accent": Color("#cbd5e1")}
			return {"base": Color("#efeff1"), "primary": Color("#334155"), "secondary": Color("#4b5563"), "accent": Color("#1e293b")}
		"expedition":
			if dark:
				return {"base": Color("#0c141c"), "primary": Color("#5cc2e8"), "secondary": Color("#4b6c80"), "accent": Color("#38bdf8")}
			return {"base": Color("#edf4f7"), "primary": Color("#0f628a"), "secondary": Color("#47606e"), "accent": Color("#0369a1")}
		_:
			if dark:
				return {"base": Color("#0d121a"), "primary": Color("#38bdf8"), "secondary": Color("#64748b"), "accent": Color("#60a5fa")}
			return {"base": Color("#eef2f6"), "primary": Color("#2563eb"), "secondary": Color("#475569"), "accent": Color("#0284c7")}

func _draw_gradient_quad(sz: Vector2, c_tl: Color, c_tr: Color, c_mid: Color, c_bl: Color, c_br: Color) -> void:
	var cx: float = sz.x * 0.5
	var cy: float = sz.y * 0.5
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(0, sz.y), Vector2(cx, cy)
	])
	# 4 triangles meeting at smooth center color for rich multi-stop mesh gradient
	draw_polygon(PackedVector2Array([pts[0], pts[1], pts[4]]), PackedColorArray([c_tl, c_tr, c_mid]))
	draw_polygon(PackedVector2Array([pts[1], pts[2], pts[4]]), PackedColorArray([c_tr, c_br, c_mid]))
	draw_polygon(PackedVector2Array([pts[2], pts[3], pts[4]]), PackedColorArray([c_br, c_bl, c_mid]))
	draw_polygon(PackedVector2Array([pts[3], pts[0], pts[4]]), PackedColorArray([c_bl, c_tl, c_mid]))

func _ensure_tile_cache(pat: String) -> void:
	var seed_val: int = 104729
	if pat == "tg_nature":
		seed_val = 209311
	elif pat == "tg_fantasy":
		seed_val = 314159
	elif pat == "tg_random":
		seed_val = 77713 + ThemeManager.bg_random_seed * 9973
	if _cached_pat == pat and _cached_seed == seed_val and not _cached_items.is_empty():
		return
	_cached_pat = pat
	_cached_seed = seed_val
	_cached_items = WallpaperMotifs.build_tile_items(WallpaperMotifs.get_motifs_for_pattern(pat), seed_val)

func _draw() -> void:
	var sz: Vector2 = size
	if sz.x <= 2.0 or sz.y <= 2.0:
		return
	var pat: String = ThemeManager.bg_pattern
	var dark: bool = ThemeManager.is_dark()

	if _is_tg_pattern(pat):
		_draw_thematic_dual_gradient(sz, pat, dark)
		return

	if pat == "hex":
		_draw_hex_gradient(sz, dark)
		return

	var pal: Dictionary = _get_palette()
	draw_rect(Rect2(Vector2.ZERO, sz), pal["base"], true)
	if pat == "none" or _is_resizing:
		return

	var line_a: float = 0.24 if dark else 0.19
	var sub_a: float = 0.14 if dark else 0.11
	var c_prim: Color = Color(pal["primary"].r, pal["primary"].g, pal["primary"].b, line_a)
	var c_sec: Color = Color(pal["secondary"].r, pal["secondary"].g, pal["secondary"].b, sub_a)
	var c_acc: Color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, line_a * 1.18)

	match pat:
		"topo":
			_draw_topo(sz, c_prim, c_sec, c_acc)
		"dots":
			_draw_dots(sz, c_prim, c_sec)
		"waves":
			_draw_waves(sz, c_prim, c_sec, c_acc)
		"diamonds":
			_draw_diamonds(sz, c_prim, c_acc)

func _draw_thematic_dual_gradient(sz: Vector2, pat: String, dark: bool) -> void:
	var theme_key: String = "space"
	if pat == "tg_nature":
		theme_key = "nature"
	elif pat == "tg_fantasy":
		theme_key = "fantasy"
	elif pat == "tg_random":
		theme_key = RANDOM_KEYS[absi(ThemeManager.bg_random_seed) % RANDOM_KEYS.size()]

	var pal: Dictionary = WallpaperMotifs.get_dual_palette(theme_key, dark)
	_draw_gradient_quad(sz, pal["bg_tl"], pal["bg_tr"], pal["bg_mid"], pal["bg_bl"], pal["bg_br"])
	if _is_resizing:
		return
	_ensure_tile_cache(pat)

	var stroke_a: float = 0.34 if dark else 0.29
	var fill_a: float = 0.13 if dark else 0.11
	var dot_base: Color = pal["dot"]
	var dot_c: Color = Color(dot_base.r, dot_base.g, dot_base.b, stroke_a * 1.15)

	var ts: float = WallpaperMotifs.TILE_SIZE
	var tiles_x: int = int(ceilf(sz.x / ts)) + 1
	var tiles_y: int = int(ceilf(sz.y / ts)) + 1
	var inv_diag: float = 1.0 / maxf(1.0, sz.x + sz.y)

	for ty in range(tiles_y):
		for tx in range(tiles_x):
			var ox: float = float(tx) * ts
			var oy: float = float(ty) * ts
			for item in _cached_items:
				var pos: Vector2 = Vector2(ox + float(item["x"]), oy + float(item["y"]))
				if pos.x < -56.0 or pos.y < -56.0 or pos.x > sz.x + 56.0 or pos.y > sz.y + 56.0:
					continue
				# Усиленный диагональный градиент слоя узоров (контрастный парный переход к фону)
				var grad_t: float = clampf((pos.x * 0.85 + pos.y * 1.15) * inv_diag, 0.0, 1.0)
				var base_m: Color = WallpaperMotifs.sample_motif_gradient(pal, grad_t)
				var sc_col: Color = Color(base_m.r, base_m.g, base_m.b, stroke_a)
				var fl_col: Color = Color(base_m.r, base_m.g, base_m.b, fill_a)
				WallpaperMotifs.draw_motif(
					self,
					str(item["kind"]),
					pos,
					float(item["rot"]),
					float(item["scale"]),
					sc_col,
					fl_col,
					dot_c
				)

func _draw_hex_gradient(sz: Vector2, dark: bool) -> void:
	if dark:
		_draw_gradient_quad(sz, Color("#081934"), Color("#0b2b3a"), Color("#101e34"), Color("#0c162b"), Color("#201542"))
	else:
		_draw_gradient_quad(sz, Color("#cfe5fb"), Color("#cdf0ea"), Color("#e8f0f9"), Color("#dde9f8"), Color("#e2defa"))
	if _is_resizing:
		return

	var g1: Color = Color("#38bdf8") if dark else Color("#2563eb")
	var g2: Color = Color("#34d399") if dark else Color("#0d9488")
	var g3: Color = Color("#a78bfa") if dark else Color("#6366f1")
	var stroke_a: float = 0.27 if dark else 0.22
	var r: float = 28.0
	var dx: float = r * 1.5
	var dy: float = r * sqrt(3.0)
	var inv_diag: float = 1.0 / maxf(1.0, sz.x + sz.y)

	var col_idx: int = 0
	var x: float = 0.0
	while x < sz.x + r * 2.0:
		var y_off: float = (dy * 0.5) if (col_idx % 2 == 1) else 0.0
		var y: float = -dy + y_off
		while y < sz.y + dy:
			var t: float = clampf((x + y) * inv_diag, 0.0, 1.0)
			var base_c: Color = g1.lerp(g2, t * 2.0) if t < 0.5 else g2.lerp(g3, (t - 0.5) * 2.0)
			var c_ln: Color = Color(base_c.r, base_c.g, base_c.b, stroke_a)
			var pts: PackedVector2Array = PackedVector2Array()
			for k in range(7):
				var a: float = deg_to_rad(60.0 * float(k))
				pts.append(Vector2(x + cos(a) * r, y + sin(a) * r))
			draw_polyline(pts, c_ln, 1.05, true)
			draw_circle(Vector2(x, y), 1.4, Color(base_c.r, base_c.g, base_c.b, stroke_a * 0.9))
			y += dy
		x += dx
		col_idx += 1

func _draw_topo(sz: Vector2, c_prim: Color, c_sec: Color, c_acc: Color) -> void:
	var step: float = 65.0
	var x: float = step
	while x < sz.x:
		draw_line(Vector2(x, 0), Vector2(x, sz.y), c_sec, 1.0)
		x += step
	var y: float = step
	while y < sz.y:
		draw_line(Vector2(0, y), Vector2(sz.x, y), c_sec, 1.0)
		y += step
	var tile: float = 240.0
	var ty: float = 0.0
	while ty < sz.y + tile:
		var tx: float = 0.0
		while tx < sz.x + tile:
			draw_arc(Vector2(tx + 90.0, ty + 150.0), 54.0, 0.0, TAU, 28, c_prim, 1.2, true)
			draw_arc(Vector2(tx + 90.0, ty + 150.0), 32.0, 0.0, TAU, 22, c_prim, 1.0, true)
			draw_line(Vector2(tx + 86.0, ty + 150.0), Vector2(tx + 94.0, ty + 150.0), c_acc, 1.1)
			draw_line(Vector2(tx + 90.0, ty + 146.0), Vector2(tx + 90.0, ty + 154.0), c_acc, 1.1)
			tx += tile
		ty += tile

func _draw_dots(sz: Vector2, c_prim: Color, c_sec: Color) -> void:
	var step: float = 32.0
	var y: float = 12.0
	var row: int = 0
	while y < sz.y + step:
		var x: float = 12.0
		var col: int = 0
		while x < sz.x + step:
			var is_main: bool = ((row + col) % 2 == 0)
			draw_circle(Vector2(x, y), 1.7 if is_main else 1.1, c_prim if is_main else c_sec)
			x += step
			col += 1
		y += step
		row += 1

func _draw_waves(sz: Vector2, c_prim: Color, c_sec: Color, c_acc: Color) -> void:
	var row_h: float = 42.0
	var y: float = 16.0
	var idx: int = 0
	while y < sz.y + row_h:
		var col: Color = c_prim if (idx % 3 == 0) else (c_acc if (idx % 3 == 1) else c_sec)
		var pts: PackedVector2Array = PackedVector2Array()
		var x: float = 0.0
		while x <= sz.x + 24.0:
			pts.append(Vector2(x, y + sin(x * 0.045 + float(idx) * 0.7) * 7.0))
			x += 12.0
		draw_polyline(pts, col, 1.2, true)
		y += row_h
		idx += 1

func _draw_diamonds(sz: Vector2, c_prim: Color, c_acc: Color) -> void:
	var s: float = 48.0
	var y: float = 0.0
	while y < sz.y + s:
		var x: float = 0.0
		while x < sz.x + s:
			var cx: float = x + s * 0.5
			var cy: float = y + s * 0.5
			draw_polyline(PackedVector2Array([Vector2(cx, y), Vector2(x + s, cy), Vector2(cx, y + s), Vector2(x, cy), Vector2(cx, y)]), c_prim, 1.0, true)
			draw_circle(Vector2(cx, cy), 1.3, c_acc)
			x += s
		y += s

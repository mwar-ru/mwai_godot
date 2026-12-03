class_name WallpaperMotifs
extends RefCounted

const TILE_SIZE: float = 540.0

# 12 Space + 12 Nature + 12 Fantasy/RPG + 5 Micro-fillers
const SPACE_MOTIFS: Array[String] = [
	"saturn", "rocket", "moon", "comet", "star8", "galaxy",
	"ufo", "satellite", "constellation", "astronaut", "telescope", "nebula"
]
const NATURE_MOTIFS: Array[String] = [
	"pine", "leaf", "mountain", "cloud", "butterfly", "flower",
	"sun", "mushroom", "raindrop", "sprout", "fern", "acorn"
]
const FANTASY_MOTIFS: Array[String] = [
	"d20", "sword", "castle", "compass", "potion", "lantern",
	"shield", "crown", "key", "scroll", "spellbook", "crystal"
]
const MICRO_FILLERS: Array[String] = [
	"micro_sparkle", "micro_ring", "micro_diamond", "micro_orbit", "micro_tri"
]

# Парные градиенты (v0.5.4): более выраженный живой перелив фона и контрастный градиент узоров
static func get_dual_palette(theme_key: String, dark: bool) -> Dictionary:
	var key: String = theme_key.replace("tg_", "")
	match key:
		"nature":
			if dark:
				return {
					"bg_tl": Color("#041c15"), "bg_tr": Color("#0b2c32"),
					"bg_mid": Color("#0f271e"),
					"bg_bl": Color("#082118"), "bg_br": Color("#2a190e"),
					"m1": Color("#38bdf8"), "m2": Color("#2dd4bf"), "m3": Color("#86efac"),
					"dot": Color("#5eead4")
				}
			return {
				"bg_tl": Color("#d5f0e2"), "bg_tr": Color("#d8edf5"),
				"bg_mid": Color("#e8f4ea"),
				"bg_bl": Color("#dff1e5"), "bg_br": Color("#f5e3cc"),
				"m1": Color("#0369a1"), "m2": Color("#0f766e"), "m3": Color("#15803d"),
				"dot": Color("#0284c7")
			}
		"fantasy":
			if dark:
				return {
					"bg_tl": Color("#130d26"), "bg_tr": Color("#0e1f38"),
					"bg_mid": Color("#1c152e"),
					"bg_bl": Color("#15112a"), "bg_br": Color("#2d190e"),
					"m1": Color("#60a5fa"), "m2": Color("#fbbf24"), "m3": Color("#d8b4fe"),
					"dot": Color("#fcd34d")
				}
			return {
				"bg_tl": Color("#e4dcf7"), "bg_tr": Color("#dce9fb"),
				"bg_mid": Color("#f0ebf5"),
				"bg_bl": Color("#e8e2f6"), "bg_br": Color("#f6e4c8"),
				"m1": Color("#1d4ed8"), "m2": Color("#b45309"), "m3": Color("#7c3aed"),
				"dot": Color("#d97706")
			}
		"ocean":
			if dark:
				return {
					"bg_tl": Color("#041926"), "bg_tr": Color("#082c38"),
					"bg_mid": Color("#0c2134"),
					"bg_bl": Color("#061e2c"), "bg_br": Color("#18163a"),
					"m1": Color("#2dd4bf"), "m2": Color("#38bdf8"), "m3": Color("#a5b4fc"),
					"dot": Color("#5eead4")
				}
			return {
				"bg_tl": Color("#d4f0f0"), "bg_tr": Color("#d8ecfa"),
				"bg_mid": Color("#e5f1fa"),
				"bg_bl": Color("#dcf1ef"), "bg_br": Color("#e1e3f8"),
				"m1": Color("#0f766e"), "m2": Color("#0284c7"), "m3": Color("#4338ca"),
				"dot": Color("#0d9488")
			}
		"botanical":
			if dark:
				return {
					"bg_tl": Color("#071c19"), "bg_tr": Color("#0f2b2d"),
					"bg_mid": Color("#15231f"),
					"bg_bl": Color("#0c201d"), "bg_br": Color("#2d1815"),
					"m1": Color("#34d399"), "m2": Color("#38bdf8"), "m3": Color("#fbbf24"),
					"dot": Color("#6ee7b7")
				}
			return {
				"bg_tl": Color("#daf0e6"), "bg_tr": Color("#dceef4"),
				"bg_mid": Color("#edf0e7"),
				"bg_bl": Color("#e2f0e6"), "bg_br": Color("#f6e3d6"),
				"m1": Color("#059669"), "m2": Color("#0284c7"), "m3": Color("#c2410c"),
				"dot": Color("#0d9488")
			}
		"aurora":
			if dark:
				return {
					"bg_tl": Color("#041b22"), "bg_tr": Color("#0a2a36"),
					"bg_mid": Color("#101e36"),
					"bg_bl": Color("#091e2b"), "bg_br": Color("#25133a"),
					"m1": Color("#2dd4bf"), "m2": Color("#60a5fa"), "m3": Color("#f0abfc"),
					"dot": Color("#38bdf8")
				}
			return {
				"bg_tl": Color("#d6f0ee"), "bg_tr": Color("#dcebfa"),
				"bg_mid": Color("#e7effa"),
				"bg_bl": Color("#dceef0"), "bg_br": Color("#eedff8"),
				"m1": Color("#0d9488"), "m2": Color("#2563eb"), "m3": Color("#a21caf"),
				"dot": Color("#0284c7")
			}
		_:
			# space / random default
			if dark:
				return {
					"bg_tl": Color("#050c22"), "bg_tr": Color("#0c2240"),
					"bg_mid": Color("#111a38"),
					"bg_bl": Color("#0a122e"), "bg_br": Color("#261138"),
					"m1": Color("#38bdf8"), "m2": Color("#818cf8"), "m3": Color("#2dd4bf"),
					"dot": Color("#67e8f9")
				}
			return {
				"bg_tl": Color("#dae6fa"), "bg_tr": Color("#d6eefc"),
				"bg_mid": Color("#e9eaf9"),
				"bg_bl": Color("#dfe7f9"), "bg_br": Color("#f1dff7"),
				"m1": Color("#0284c7"), "m2": Color("#4f46e5"), "m3": Color("#0d9488"),
				"dot": Color("#6366f1")
			}

static func get_motifs_for_pattern(pat: String) -> Array[String]:
	if pat == "tg_space" or pat == "space":
		return SPACE_MOTIFS
	if pat == "tg_nature" or pat == "nature":
		return NATURE_MOTIFS
	if pat == "tg_fantasy" or pat == "fantasy":
		return FANTASY_MOTIFS
	var all_m: Array[String] = []
	all_m.append_array(SPACE_MOTIFS)
	all_m.append_array(NATURE_MOTIFS)
	all_m.append_array(FANTASY_MOTIFS)
	return all_m

static func _torus_dist_sq(ax: float, ay: float, bx: float, by: float) -> float:
	var dx: float = absf(ax - bx)
	var dy: float = absf(ay - by)
	if dx > TILE_SIZE * 0.5:
		dx = TILE_SIZE - dx
	if dy > TILE_SIZE * 0.5:
		dy = TILE_SIZE - dy
	return dx * dx + dy * dy

static func build_tile_items(motifs: Array[String], seed_val: int) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = maxi(1, seed_val * 7919 + 104729)
	var items: Array[Dictionary] = []
	var placed: Array[Dictionary] = []

	# Органический несеточный разброс (toroidal Poisson-like): крупные геройские мотивы + средние + мелкие + микро-акценты
	var tiers: Array[Dictionary] = [
		{"count": 6, "s_min": 1.44, "s_max": 1.72, "r": 50.0, "micro": false},
		{"count": 12, "s_min": 1.06, "s_max": 1.32, "r": 38.0, "micro": false},
		{"count": 18, "s_min": 0.78, "s_max": 1.00, "r": 29.0, "micro": false},
		{"count": 16, "s_min": 0.60, "s_max": 0.76, "r": 22.0, "micro": false},
		{"count": 34, "s_min": 0.52, "s_max": 0.96, "r": 14.0, "micro": true},
	]

	var motif_cursor: int = rng.randi_range(0, maxi(0, motifs.size() - 1))
	for tier in tiers:
		var target_cnt: int = int(tier["count"])
		var s_min: float = float(tier["s_min"])
		var s_max: float = float(tier["s_max"])
		var base_r: float = float(tier["r"])
		var is_micro: bool = bool(tier["micro"])
		for _k in range(target_cnt):
			var best_x: float = rng.randf() * TILE_SIZE
			var best_y: float = rng.randf() * TILE_SIZE
			var accepted: bool = false
			for _attempt in range(28):
				var cx: float = rng.randf() * TILE_SIZE
				var cy: float = rng.randf() * TILE_SIZE
				var ok: bool = true
				for prev in placed:
					var min_d: float = base_r + float(prev["r"])
					if _torus_dist_sq(cx, cy, float(prev["x"]), float(prev["y"])) < min_d * min_d:
						ok = false
						break
				if ok:
					best_x = cx
					best_y = cy
					accepted = true
					break
			if not accepted and not is_micro:
				continue
			var sc: float = lerpf(s_min, s_max, rng.randf())
			var kind: String = ""
			if is_micro:
				kind = MICRO_FILLERS[rng.randi_range(0, MICRO_FILLERS.size() - 1)]
			else:
				kind = motifs[motif_cursor % motifs.size()]
				motif_cursor += 1 + rng.randi_range(0, 2)
			placed.append({"x": best_x, "y": best_y, "r": base_r * 0.92})
			items.append({
				"kind": kind,
				"x": best_x,
				"y": best_y,
				"rot": deg_to_rad((rng.randf() - 0.5) * (96.0 if is_micro else 58.0)),
				"scale": sc,
				"micro": is_micro
			})
	return items

static func sample_motif_gradient(pal: Dictionary, t: float) -> Color:
	var tc: float = clampf(t, 0.0, 1.0)
	var m1: Color = pal["m1"]
	var m2: Color = pal["m2"]
	var m3: Color = pal["m3"]
	if tc < 0.5:
		return m1.lerp(m2, tc * 2.0)
	return m2.lerp(m3, (tc - 0.5) * 2.0)

static func _xf(pt: Vector2, origin: Vector2, rot: float, sc: float) -> Vector2:
	return origin + pt.rotated(rot) * sc

static func _line(ci: CanvasItem, a: Vector2, b: Vector2, o: Vector2, rot: float, sc: float, col: Color, w: float) -> void:
	ci.draw_line(_xf(a, o, rot, sc), _xf(b, o, rot, sc), col, w, true)

static func _poly(ci: CanvasItem, pts: Array, o: Vector2, rot: float, sc: float, stroke_c: Color, fill_c: Color, w: float, closed: bool = true) -> void:
	var arr: PackedVector2Array = PackedVector2Array()
	for p in pts:
		arr.append(_xf(p, o, rot, sc))
	if closed and fill_c.a > 0.004 and arr.size() >= 3:
		ci.draw_colored_polygon(arr, fill_c)
	if closed and arr.size() >= 2:
		var loop_arr: PackedVector2Array = arr.duplicate()
		loop_arr.append(arr[0])
		ci.draw_polyline(loop_arr, stroke_c, w, true)
	elif arr.size() >= 2:
		ci.draw_polyline(arr, stroke_c, w, true)

static func _ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, tilt: float, o: Vector2, rot: float, sc: float, stroke_c: Color, fill_c: Color, w: float, segs: int = 20) -> void:
	var pts: Array = []
	for i in range(segs):
		var a: float = TAU * float(i) / float(segs)
		var p: Vector2 = Vector2(cos(a) * rx, sin(a) * ry).rotated(tilt) + center
		pts.append(p)
	_poly(ci, pts, o, rot, sc, stroke_c, fill_c, w, true)

static func _circle(ci: CanvasItem, center: Vector2, r: float, o: Vector2, rot: float, sc: float, stroke_c: Color, fill_c: Color, w: float) -> void:
	var c: Vector2 = _xf(center, o, rot, sc)
	if fill_c.a > 0.004:
		ci.draw_circle(c, r * sc, fill_c)
	if stroke_c.a > 0.004 and w > 0.0:
		ci.draw_arc(c, r * sc, 0.0, TAU, 22, stroke_c, w, true)

static func draw_motif(ci: CanvasItem, kind: String, origin: Vector2, rot: float, sc: float, stroke_c: Color, fill_c: Color, dot_c: Color) -> void:
	var w: float = 1.25
	var thin: float = 0.85
	var no_fill: Color = Color(0, 0, 0, 0)
	match kind:
		# --- SPACE ---
		"saturn":
			_circle(ci, Vector2.ZERO, 8.5, origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-7.5, -2.5), Vector2(7.5, -2.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-8.0, 2.0), Vector2(8.0, 2.0), origin, rot, sc, stroke_c, thin)
			_ellipse(ci, Vector2.ZERO, 17.5, 4.5, deg_to_rad(-18.0), origin, rot, sc, stroke_c, no_fill, w, 24)
			_ellipse(ci, Vector2.ZERO, 13.8, 3.1, deg_to_rad(-18.0), origin, rot, sc, stroke_c, no_fill, thin, 20)
			_circle(ci, Vector2(-13, -9), 1.7, origin, rot, sc, stroke_c, fill_c, thin)
			ci.draw_circle(_xf(Vector2(13, 8), origin, rot, sc), 1.3 * sc, dot_c)
		"rocket":
			_poly(ci, [Vector2(0, -15.5), Vector2(5.5, -7), Vector2(5.8, 7), Vector2(-5.8, 7), Vector2(-5.5, -7)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-4.0, -8.5), Vector2(4.0, -8.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-5.4, 2.5), Vector2(5.4, 2.5), origin, rot, sc, stroke_c, thin)
			_poly(ci, [Vector2(-5.6, 0.5), Vector2(-11.0, 7.5), Vector2(-5.6, 6.5)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(5.6, 0.5), Vector2(11.0, 7.5), Vector2(5.6, 6.5)], origin, rot, sc, stroke_c, fill_c, w)
			_circle(ci, Vector2(0, -3.5), 2.6, origin, rot, sc, stroke_c, no_fill, w)
			ci.draw_circle(_xf(Vector2(0, -3.5), origin, rot, sc), 1.0 * sc, dot_c)
			_line(ci, Vector2(-2.8, 7.5), Vector2(-2.0, 12.0), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(0, 7.5), Vector2(0, 14.5), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(2.8, 7.5), Vector2(2.0, 12.0), origin, rot, sc, stroke_c, thin)
		"moon":
			var mpts: Array = []
			for i in range(13):
				var a: float = lerpf(deg_to_rad(-65.0), deg_to_rad(145.0), float(i) / 12.0)
				mpts.append(Vector2(cos(a) * 12.0, sin(a) * 12.0))
			for i in range(11):
				var a2: float = lerpf(deg_to_rad(135.0), deg_to_rad(-55.0), float(i) / 10.0)
				mpts.append(Vector2(cos(a2) * 9.0 + 4.2, sin(a2) * 9.0 - 2.2))
			_poly(ci, mpts, origin, rot, sc, stroke_c, fill_c, w)
			_circle(ci, Vector2(-4.8, -1.8), 2.0, origin, rot, sc, stroke_c, no_fill, thin)
			_circle(ci, Vector2(-2.2, 5.5), 1.4, origin, rot, sc, stroke_c, no_fill, thin)
			_line(ci, Vector2(9, -10), Vector2(9, -4), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(6, -7), Vector2(12, -7), origin, rot, sc, stroke_c, thin)
		"comet":
			_circle(ci, Vector2(8, -6), 4.6, origin, rot, sc, stroke_c, fill_c, w)
			_circle(ci, Vector2(8, -6), 2.0, origin, rot, sc, stroke_c, no_fill, thin)
			_line(ci, Vector2(4, -2.5), Vector2(-15, 11), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(5, -7.5), Vector2(-12, 2.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(7, -0.5), Vector2(-8, 13), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(1.5, -4.5), Vector2(-7, 2), origin, rot, sc, stroke_c, thin)
			ci.draw_circle(_xf(Vector2(-13, 6), origin, rot, sc), 1.2 * sc, dot_c)
		"star8":
			_poly(ci, [Vector2(0, -14), Vector2(2.6, -2.6), Vector2(14, 0), Vector2(2.6, 2.6), Vector2(0, 14), Vector2(-2.6, 2.6), Vector2(-14, 0), Vector2(-2.6, -2.6)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-7.5, -7.5), Vector2(7.5, 7.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(7.5, -7.5), Vector2(-7.5, 7.5), origin, rot, sc, stroke_c, thin)
			ci.draw_circle(_xf(Vector2(10.5, -9.5), origin, rot, sc), 1.3 * sc, dot_c)
			ci.draw_circle(_xf(Vector2(-10, 9), origin, rot, sc), 1.1 * sc, dot_c)
		"galaxy":
			var s1: Array = []
			var s2: Array = []
			for i in range(24):
				var t: float = float(i) / 23.0
				var ang: float = t * TAU * 1.45
				var rad: float = 1.5 + t * 14.0
				s1.append(Vector2(cos(ang) * rad, sin(ang) * rad * 0.78))
				if i < 16:
					s2.append(Vector2(-cos(ang) * rad * 0.75, -sin(ang) * rad * 0.6))
			_poly(ci, s1, origin, rot, sc, stroke_c, no_fill, w, false)
			_poly(ci, s2, origin, rot, sc, stroke_c, no_fill, thin, false)
			_circle(ci, Vector2.ZERO, 2.5, origin, rot, sc, stroke_c, dot_c, thin)
			ci.draw_circle(_xf(Vector2(13, -8), origin, rot, sc), 1.2 * sc, dot_c)
		"ufo":
			_ellipse(ci, Vector2(0, 0), 14.5, 4.4, 0.0, origin, rot, sc, stroke_c, fill_c, w, 20)
			_ellipse(ci, Vector2(0, -3.0), 6.5, 4.2, 0.0, origin, rot, sc, stroke_c, fill_c, thin, 16)
			_circle(ci, Vector2(-7, 0), 1.1, origin, rot, sc, stroke_c, no_fill, thin)
			_circle(ci, Vector2(0, 0.8), 1.1, origin, rot, sc, stroke_c, no_fill, thin)
			_circle(ci, Vector2(7, 0), 1.1, origin, rot, sc, stroke_c, no_fill, thin)
			_line(ci, Vector2(-5.5, 4.2), Vector2(-9, 12.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(0, 4.5), Vector2(0, 13.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(5.5, 4.2), Vector2(9, 12.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-7, 9), Vector2(7, 9), origin, rot, sc, stroke_c, thin)
		"satellite":
			_poly(ci, [Vector2(-4.5, -4.5), Vector2(4.5, -4.5), Vector2(4.5, 4.5), Vector2(-4.5, 4.5)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(-16, -4), Vector2(-7, -4), Vector2(-7, 4), Vector2(-16, 4)], origin, rot, sc, stroke_c, no_fill, w)
			_line(ci, Vector2(-11.5, -4), Vector2(-11.5, 4), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-16, 0), Vector2(-4.5, 0), origin, rot, sc, stroke_c, thin)
			_poly(ci, [Vector2(7, -4), Vector2(16, -4), Vector2(16, 4), Vector2(7, 4)], origin, rot, sc, stroke_c, no_fill, w)
			_line(ci, Vector2(11.5, -4), Vector2(11.5, 4), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(4.5, 0), Vector2(16, 0), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(0, -4.5), Vector2(0, -10.5), origin, rot, sc, stroke_c, w)
			_poly(ci, [Vector2(-4, -10.5), Vector2(0, -8.5), Vector2(4, -10.5)], origin, rot, sc, stroke_c, no_fill, thin, false)
			ci.draw_circle(_xf(Vector2(0, -12.5), origin, rot, sc), 1.3 * sc, dot_c)
		"constellation":
			var cpts: Array = [Vector2(-13, 7), Vector2(-5, -4), Vector2(3, 2), Vector2(12, -9), Vector2(14, 3), Vector2(3, 2)]
			_poly(ci, cpts, origin, rot, sc, stroke_c, no_fill, thin, false)
			for idx_c in range(5):
				var cp: Vector2 = cpts[idx_c]
				ci.draw_circle(_xf(cp, origin, rot, sc), (2.2 if idx_c % 2 == 1 else 1.7) * sc, dot_c)
		"astronaut":
			_circle(ci, Vector2(0, -1), 10.2, origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(-6.5, -5), Vector2(6.5, -5), Vector2(6.5, 2.2), Vector2(-6.5, 2.2)], origin, rot, sc, stroke_c, no_fill, w)
			_line(ci, Vector2(-4, -3), Vector2(3, -3), origin, rot, sc, stroke_c, thin)
			_poly(ci, [Vector2(-10.2, -2), Vector2(-13, -2), Vector2(-13, 2), Vector2(-10.2, 2)], origin, rot, sc, stroke_c, no_fill, thin)
			_poly(ci, [Vector2(10.2, -2), Vector2(13, -2), Vector2(13, 2), Vector2(10.2, 2)], origin, rot, sc, stroke_c, no_fill, thin)
			_line(ci, Vector2(-6, 9.2), Vector2(6, 9.2), origin, rot, sc, stroke_c, thin)
		"telescope":
			_poly(ci, [Vector2(-12, 2), Vector2(8, -8), Vector2(11, -3), Vector2(-9, 7)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(5, -6.5), Vector2(8, -1.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-1, 3), Vector2(-7, 14), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(-1, 3), Vector2(0, 14), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-1, 3), Vector2(6, 14), origin, rot, sc, stroke_c, w)
			ci.draw_circle(_xf(Vector2(13, -9), origin, rot, sc), 1.4 * sc, dot_c)
		"nebula":
			_ellipse(ci, Vector2(-3, -1), 8.5, 6.2, 0.3, origin, rot, sc, stroke_c, fill_c, w, 16)
			_ellipse(ci, Vector2(4, 2), 7.5, 5.2, -0.4, origin, rot, sc, stroke_c, fill_c, thin, 16)
			_circle(ci, Vector2(-3, -1), 2.5, origin, rot, sc, stroke_c, no_fill, thin)
			ci.draw_circle(_xf(Vector2(5, 1), origin, rot, sc), 1.4 * sc, dot_c)

		# --- NATURE ---
		"pine":
			_poly(ci, [Vector2(0, -15), Vector2(6.5, -6), Vector2(2.8, -6), Vector2(9.5, 1.5), Vector2(4.5, 1.5), Vector2(12, 9), Vector2(-12, 9), Vector2(-4.5, 1.5), Vector2(-9.5, 1.5), Vector2(-2.8, -6), Vector2(-6.5, -6)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(0, -10), Vector2(0, 14), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(-3, 14), Vector2(3, 14), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-5, 5.5), Vector2(5, 5.5), origin, rot, sc, stroke_c, thin)
		"leaf":
			_poly(ci, [Vector2(-10, 11), Vector2(-11, 1), Vector2(-5, -8), Vector2(4, -13), Vector2(13, -12), Vector2(12, -2), Vector2(6, 6), Vector2(-2, 11)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-12, 13), Vector2(10, -9), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(-5, 6), Vector2(-5, -1), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-1, 2), Vector2(-1, -5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(3, -2), Vector2(3, -8), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-4, 5), Vector2(3, 5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(0, 1), Vector2(7, 1), origin, rot, sc, stroke_c, thin)
		"mountain":
			_poly(ci, [Vector2(-16, 10), Vector2(-4.5, -11), Vector2(2.5, 0.5), Vector2(8, -7), Vector2(17, 10)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(-8, -4.5), Vector2(-5.5, -2.5), Vector2(-3.5, -5), Vector2(-1, -3)], origin, rot, sc, stroke_c, no_fill, thin, false)
			_poly(ci, [Vector2(5.5, -2.5), Vector2(8, -0.8), Vector2(10.5, -3)], origin, rot, sc, stroke_c, no_fill, thin, false)
			_line(ci, Vector2(-4.5, -11), Vector2(-2, 10), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(8, -7), Vector2(6.5, 10), origin, rot, sc, stroke_c, thin)
		"cloud":
			_poly(ci, [Vector2(-11, 7.5), Vector2(-15, 4.5), Vector2(-14, -1), Vector2(-9, -6.5), Vector2(-2, -8.5), Vector2(3, -5.5), Vector2(9, -6.5), Vector2(13, -1), Vector2(15.5, 3.5), Vector2(11, 7.5)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-8, 3.5), Vector2(6, 3.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-6, 10.5), Vector2(-7.5, 13.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(0, 10.5), Vector2(-1.5, 13.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(6, 10.5), Vector2(4.5, 13.5), origin, rot, sc, stroke_c, thin)
		"butterfly":
			_poly(ci, [Vector2(0, -2), Vector2(-7, -11), Vector2(-14, -6), Vector2(-11, 1), Vector2(-13, 6), Vector2(-6, 10), Vector2(0, 4.5), Vector2(6, 10), Vector2(13, 6), Vector2(11, 1), Vector2(14, -6), Vector2(7, -11)], origin, rot, sc, stroke_c, fill_c, w)
			_circle(ci, Vector2(-7.5, -3.5), 2.0, origin, rot, sc, stroke_c, no_fill, thin)
			_circle(ci, Vector2(7.5, -3.5), 2.0, origin, rot, sc, stroke_c, no_fill, thin)
			_line(ci, Vector2(0, -7), Vector2(0, 9), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(0, -6), Vector2(-4.5, -10.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(0, -6), Vector2(4.5, -10.5), origin, rot, sc, stroke_c, thin)
		"flower":
			for i in range(5):
				var a: float = TAU * float(i) / 5.0 - PI * 0.5
				_ellipse(ci, Vector2(cos(a) * 7.5, sin(a) * 7.5), 3.4, 5.0, a + PI * 0.5, origin, rot, sc, stroke_c, fill_c, w, 12)
			_circle(ci, Vector2.ZERO, 3.2, origin, rot, sc, stroke_c, fill_c, w)
			ci.draw_circle(_xf(Vector2.ZERO, origin, rot, sc), 1.3 * sc, dot_c)
		"sun":
			_circle(ci, Vector2.ZERO, 6.0, origin, rot, sc, stroke_c, fill_c, w)
			_circle(ci, Vector2.ZERO, 3.2, origin, rot, sc, stroke_c, no_fill, thin)
			for i in range(12):
				var a: float = TAU * float(i) / 12.0
				var r_out: float = 14.0 if (i % 2 == 0) else 11.5
				_line(ci, Vector2(cos(a) * 9.0, sin(a) * 9.0), Vector2(cos(a) * r_out, sin(a) * r_out), origin, rot, sc, stroke_c, w if (i % 2 == 0) else thin)
		"mushroom":
			_poly(ci, [Vector2(-12.5, 1.5), Vector2(-10, -5), Vector2(-4, -9), Vector2(4, -9), Vector2(10, -5), Vector2(12.5, 1.5)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(-4.5, 1.5), Vector2(-3.5, 11.5), Vector2(3.5, 11.5), Vector2(4.5, 1.5)], origin, rot, sc, stroke_c, fill_c, w)
			_circle(ci, Vector2(-5, -3.5), 1.6, origin, rot, sc, stroke_c, no_fill, thin)
			_circle(ci, Vector2(3.5, -4.5), 1.4, origin, rot, sc, stroke_c, no_fill, thin)
			_line(ci, Vector2(-9, 1.5), Vector2(-4.5, 3.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(9, 1.5), Vector2(4.5, 3.5), origin, rot, sc, stroke_c, thin)
		"raindrop":
			_poly(ci, [Vector2(0, -13), Vector2(6.5, -3.5), Vector2(9.2, 4.5), Vector2(6.0, 10.5), Vector2(0, 12.5), Vector2(-6.0, 10.5), Vector2(-9.2, 4.5), Vector2(-6.5, -3.5)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-4.5, 4.5), Vector2(-1.0, 8.8), origin, rot, sc, stroke_c, thin)
			_ellipse(ci, Vector2(0, 14.5), 8.2, 2.1, 0.0, origin, rot, sc, stroke_c, no_fill, thin, 16)
		"sprout":
			_line(ci, Vector2(0, 12), Vector2(0, -3), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(-7, 12), Vector2(7, 12), origin, rot, sc, stroke_c, thin)
			_poly(ci, [Vector2(0, 2), Vector2(-8, 1), Vector2(-11, -5), Vector2(-4, -8.5), Vector2(0, -4)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(0, -2), Vector2(8, -3), Vector2(11, -9), Vector2(4, -12.5), Vector2(0, -7.5)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-7, -3.5), Vector2(-1, 0.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(7, -7.5), Vector2(1, -3.5), origin, rot, sc, stroke_c, thin)
		"fern":
			_poly(ci, [Vector2(-2, 14), Vector2(-1, 4), Vector2(0.5, -5), Vector2(3, -14)], origin, rot, sc, stroke_c, no_fill, w, false)
			_line(ci, Vector2(-1.5, 9), Vector2(-9, 6), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(-1.5, 9), Vector2(6, 7), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(-1, 4), Vector2(-10, 0), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(-1, 4), Vector2(8, 1.5), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(0, -1), Vector2(-9, -5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(0, -1), Vector2(9, -3.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(1, -6), Vector2(-6, -9.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(1, -6), Vector2(7.5, -8.5), origin, rot, sc, stroke_c, thin)
		"acorn":
			_poly(ci, [Vector2(-8, -2), Vector2(-7.5, 5), Vector2(-3.5, 10.5), Vector2(0, 12.5), Vector2(3.5, 10.5), Vector2(7.5, 5), Vector2(8, -2)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(-10, -2), Vector2(-8, -7), Vector2(0, -8.5), Vector2(8, -7), Vector2(10, -2)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-5, -6.5), Vector2(-2, -2), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(0, -8), Vector2(3, -2), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(0, -8.5), Vector2(1.5, -12.5), origin, rot, sc, stroke_c, w)

		# --- FANTASY / RPG ---
		"d20":
			_poly(ci, [Vector2(0, -14), Vector2(12.5, -7), Vector2(12.5, 7), Vector2(0, 14), Vector2(-12.5, 7), Vector2(-12.5, -7)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(0, -7.5), Vector2(7.2, 5), Vector2(-7.2, 5)], origin, rot, sc, stroke_c, no_fill, w)
			_line(ci, Vector2(0, -14), Vector2(0, -7.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(12.5, -7), Vector2(7.2, 5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-12.5, -7), Vector2(-7.2, 5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(12.5, 7), Vector2(7.2, 5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-12.5, 7), Vector2(-7.2, 5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(0, 14), Vector2(7.2, 5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(0, 14), Vector2(-7.2, 5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(12.5, -7), Vector2(0, -7.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-12.5, -7), Vector2(0, -7.5), origin, rot, sc, stroke_c, thin)
		"sword":
			_poly(ci, [Vector2(11.5, -13.5), Vector2(13.5, -11.5), Vector2(-3, 5), Vector2(-5, 3)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(10, -10), Vector2(-2.5, 2.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-8.5, 0.5), Vector2(-0.5, 8.5), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(-4.5, 4.5), Vector2(-11, 11), origin, rot, sc, stroke_c, 1.6)
			_circle(ci, Vector2(-12.2, 12.2), 2.0, origin, rot, sc, stroke_c, fill_c, thin)
		"castle":
			_poly(ci, [Vector2(-11, 12), Vector2(-11, -6), Vector2(-7, -6), Vector2(-7, -12), Vector2(-2.5, -12), Vector2(-2.5, -8), Vector2(2.5, -8), Vector2(2.5, -12), Vector2(7, -12), Vector2(7, -6), Vector2(11, -6), Vector2(11, 12)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(-4, 12), Vector2(-4, 4), Vector2(-2, 1.5), Vector2(2, 1.5), Vector2(4, 4), Vector2(4, 12)], origin, rot, sc, stroke_c, no_fill, w, false)
			_line(ci, Vector2(0, 1.5), Vector2(0, 12), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-4, 6.5), Vector2(4, 6.5), origin, rot, sc, stroke_c, thin)
			_poly(ci, [Vector2(0, -12), Vector2(0, -16), Vector2(5, -14), Vector2(0, -12)], origin, rot, sc, stroke_c, fill_c, thin)
		"compass":
			_circle(ci, Vector2.ZERO, 12.5, origin, rot, sc, stroke_c, no_fill, w)
			_circle(ci, Vector2.ZERO, 9.6, origin, rot, sc, stroke_c, no_fill, thin)
			_poly(ci, [Vector2(0, -10), Vector2(3, 0), Vector2(0, 10), Vector2(-3, 0)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(-10, 0), Vector2(0, -3), Vector2(10, 0), Vector2(0, 3)], origin, rot, sc, stroke_c, no_fill, thin)
			_line(ci, Vector2(-5.5, -5.5), Vector2(5.5, 5.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(5.5, -5.5), Vector2(-5.5, 5.5), origin, rot, sc, stroke_c, thin)
			ci.draw_circle(_xf(Vector2.ZERO, origin, rot, sc), 1.5 * sc, dot_c)
		"potion":
			_poly(ci, [Vector2(-3.2, -14), Vector2(3.2, -14), Vector2(3.2, -11), Vector2(-3.2, -11)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(-3.5, -11), Vector2(3.5, -11), Vector2(3.5, -5.5), Vector2(10.5, 3.5), Vector2(9.5, 9.5), Vector2(4.5, 12.5), Vector2(-4.5, 12.5), Vector2(-9.5, 9.5), Vector2(-10.5, 3.5), Vector2(-3.5, -5.5)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-8, 4), Vector2(8, 4), origin, rot, sc, stroke_c, thin)
			_circle(ci, Vector2(-3, 7.5), 1.3, origin, rot, sc, stroke_c, no_fill, thin)
			_circle(ci, Vector2(3, 8.5), 1.0, origin, rot, sc, stroke_c, no_fill, thin)
		"lantern":
			_poly(ci, [Vector2(-4.5, -11.5), Vector2(0, -15.5), Vector2(4.5, -11.5)], origin, rot, sc, stroke_c, no_fill, w, false)
			_poly(ci, [Vector2(-7, -9), Vector2(7, -9), Vector2(8.5, 8), Vector2(-8.5, 8)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(-5, 8), Vector2(5, 8), Vector2(5, 12), Vector2(-5, 12)], origin, rot, sc, stroke_c, fill_c, thin)
			_line(ci, Vector2(-3, -9), Vector2(-3.8, 8), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(3, -9), Vector2(3.8, 8), origin, rot, sc, stroke_c, thin)
			_poly(ci, [Vector2(0, -4), Vector2(2.2, 0.5), Vector2(0, 4.2), Vector2(-2.2, 0.5)], origin, rot, sc, stroke_c, dot_c, thin)
		"shield":
			_poly(ci, [Vector2(0, -13.5), Vector2(11.5, -9), Vector2(10, 2.5), Vector2(5.5, 10), Vector2(0, 14.5), Vector2(-5.5, 10), Vector2(-10, 2.5), Vector2(-11.5, -9)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(0, -10.2), Vector2(8.5, -6.8), Vector2(7.5, 1.8), Vector2(4, 7.5), Vector2(0, 11), Vector2(-4, 7.5), Vector2(-7.5, 1.8), Vector2(-8.5, -6.8)], origin, rot, sc, stroke_c, no_fill, thin)
			_line(ci, Vector2(0, -10), Vector2(0, 11), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-7.8, -1.5), Vector2(7.8, -1.5), origin, rot, sc, stroke_c, thin)
		"crown":
			_poly(ci, [Vector2(-11.5, 7.5), Vector2(-13, -6.5), Vector2(-5, 0.5), Vector2(0, -10), Vector2(5, 0.5), Vector2(13, -6.5), Vector2(11.5, 7.5)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-11.5, 10.5), Vector2(11.5, 10.5), origin, rot, sc, stroke_c, w)
			_circle(ci, Vector2(-13, -8), 1.4, origin, rot, sc, stroke_c, fill_c, thin)
			_circle(ci, Vector2(0, -11.5), 1.6, origin, rot, sc, stroke_c, fill_c, thin)
			_circle(ci, Vector2(13, -8), 1.4, origin, rot, sc, stroke_c, fill_c, thin)
			_poly(ci, [Vector2(0, 1), Vector2(2.2, 3.5), Vector2(0, 6), Vector2(-2.2, 3.5)], origin, rot, sc, stroke_c, no_fill, thin)
		"key":
			_circle(ci, Vector2(-7.5, 0), 6.0, origin, rot, sc, stroke_c, no_fill, w)
			_circle(ci, Vector2(-7.5, 0), 2.8, origin, rot, sc, stroke_c, no_fill, thin)
			_line(ci, Vector2(-1.5, 0), Vector2(14, 0), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(6.5, 0), Vector2(6.5, 5.5), origin, rot, sc, stroke_c, w)
			_line(ci, Vector2(6.5, 5.5), Vector2(9, 5.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(11.5, 0), Vector2(11.5, 4.5), origin, rot, sc, stroke_c, w)
		"scroll":
			_poly(ci, [Vector2(-9, -10.5), Vector2(8, -10.5), Vector2(10.5, -8), Vector2(8, -5), Vector2(8, 10.5), Vector2(-9, 10.5), Vector2(-11.5, 8), Vector2(-9, 5)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-5, -4.5), Vector2(4, -4.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-5, -0.5), Vector2(4, -0.5), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-5, 3.5), Vector2(2, 3.5), origin, rot, sc, stroke_c, thin)
			_circle(ci, Vector2(4, 6.5), 2.2, origin, rot, sc, stroke_c, fill_c, thin)
		"spellbook":
			_poly(ci, [Vector2(-10, -12), Vector2(10, -12), Vector2(10, 12), Vector2(-10, 12)], origin, rot, sc, stroke_c, fill_c, w)
			_line(ci, Vector2(-6, -12), Vector2(-6, 12), origin, rot, sc, stroke_c, w)
			_poly(ci, [Vector2(2, -6), Vector2(6.5, 0), Vector2(2, 6), Vector2(-2.5, 0)], origin, rot, sc, stroke_c, no_fill, thin)
			ci.draw_circle(_xf(Vector2(2, 0), origin, rot, sc), 1.4 * sc, dot_c)
			_line(ci, Vector2(-10, -7), Vector2(-6, -7), origin, rot, sc, stroke_c, thin)
			_line(ci, Vector2(-10, 7), Vector2(-6, 7), origin, rot, sc, stroke_c, thin)
		"crystal":
			_poly(ci, [Vector2(0, -14), Vector2(6, -4), Vector2(4, 11), Vector2(-4, 11), Vector2(-6, -4)], origin, rot, sc, stroke_c, fill_c, w)
			_poly(ci, [Vector2(-6, -2), Vector2(-11, 2), Vector2(-9, 11), Vector2(-4, 11)], origin, rot, sc, stroke_c, fill_c, thin)
			_poly(ci, [Vector2(6, -1), Vector2(11, 3), Vector2(9, 11), Vector2(4, 11)], origin, rot, sc, stroke_c, fill_c, thin)
			_line(ci, Vector2(0, -14), Vector2(0, 11), origin, rot, sc, stroke_c, thin)

		# --- MICRO FILLERS ---
		"micro_sparkle":
			_poly(ci, [Vector2(0, -6.5), Vector2(1.4, -1.4), Vector2(6.5, 0), Vector2(1.4, 1.4), Vector2(0, 6.5), Vector2(-1.4, 1.4), Vector2(-6.5, 0), Vector2(-1.4, -1.4)], origin, rot, sc, stroke_c, no_fill, 1.0)
		"micro_ring":
			_circle(ci, Vector2.ZERO, 4.8, origin, rot, sc, stroke_c, no_fill, 1.0)
			ci.draw_circle(_xf(Vector2.ZERO, origin, rot, sc), 1.4 * sc, dot_c)
		"micro_diamond":
			_poly(ci, [Vector2(0, -6), Vector2(4.6, 0), Vector2(0, 6), Vector2(-4.6, 0)], origin, rot, sc, stroke_c, fill_c, 1.0)
		"micro_orbit":
			_ellipse(ci, Vector2.ZERO, 6.5, 2.8, deg_to_rad(-24.0), origin, rot, sc, stroke_c, no_fill, 1.0, 14)
			ci.draw_circle(_xf(Vector2(5.2, -2.0), origin, rot, sc), 1.2 * sc, dot_c)
		"micro_tri":
			_poly(ci, [Vector2(0, -5.5), Vector2(5.2, 4.0), Vector2(-5.2, 4.0)], origin, rot, sc, stroke_c, no_fill, 1.0)

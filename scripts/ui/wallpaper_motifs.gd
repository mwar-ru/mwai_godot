class_name WallpaperMotifs
extends RefCounted

const TILE_SIZE: float = 420.0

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

# Парные градиенты: фон (bg_tl -> bg_mid -> bg_br) и узор (m1 -> m2 -> m3)
# имеют общую родственную цветовую основу в разной тональности и плавно переходят в соседние гармоничные оттенки.
static func get_dual_palette(theme_key: String, dark: bool) -> Dictionary:
	match theme_key:
		"nature":
			if dark:
				# Тёмная природа: фон глубокий хвойно-зелёный -> тёплая умбра; узоры океанический синий -> изумруд -> нефрит
				return {
					"bg_tl": Color("#071a13"), "bg_tr": Color("#0e2524"),
					"bg_mid": Color("#11231a"),
					"bg_bl": Color("#0d1c15"), "bg_br": Color("#231810"),
					"m1": Color("#2496c9"), "m2": Color("#24b88d"), "m3": Color("#6be09a"),
					"dot": Color("#38bdf8")
				}
			return {
				"bg_tl": Color("#e5f4ec"), "bg_tr": Color("#e8f3f6"),
				"bg_mid": Color("#eff5ee"),
				"bg_bl": Color("#ebf4ec"), "bg_br": Color("#f5ece0"),
				"m1": Color("#0369a1"), "m2": Color("#0f8c6c"), "m3": Color("#15803d"),
				"dot": Color("#0284c7")
			}
		"fantasy":
			if dark:
				# Квесты: фон обсидианово-сливовый -> античная бронза; узоры сапфир -> золото -> аметист
				return {
					"bg_tl": Color("#100e1c"), "bg_tr": Color("#111a2a"),
					"bg_mid": Color("#181423"),
					"bg_bl": Color("#141222"), "bg_br": Color("#221711"),
					"m1": Color("#60a5fa"), "m2": Color("#e8a838"), "m3": Color("#c084fc"),
					"dot": Color("#fbbf24")
				}
			return {
				"bg_tl": Color("#f0ecf8"), "bg_tr": Color("#ebf2fb"),
				"bg_mid": Color("#f5f2ed"),
				"bg_bl": Color("#f2eff7"), "bg_br": Color("#f7efe0"),
				"m1": Color("#1d4ed8"), "m2": Color("#b45309"), "m3": Color("#7c3aed"),
				"dot": Color("#d97706")
			}
		"ocean":
			if dark:
				return {
					"bg_tl": Color("#071620"), "bg_tr": Color("#0a232d"),
					"bg_mid": Color("#0d1d2b"),
					"bg_bl": Color("#081924"), "bg_br": Color("#12152e"),
					"m1": Color("#2dd4bf"), "m2": Color("#38bdf8"), "m3": Color("#a5b4fc"),
					"dot": Color("#5eead4")
				}
			return {
				"bg_tl": Color("#e7f6f6"), "bg_tr": Color("#e8f4fb"),
				"bg_mid": Color("#eef5fb"),
				"bg_bl": Color("#eaf5f4"), "bg_br": Color("#eceefa"),
				"m1": Color("#0f766e"), "m2": Color("#0284c7"), "m3": Color("#4338ca"),
				"dot": Color("#0d9488")
			}
		"botanical":
			if dark:
				return {
					"bg_tl": Color("#0a1816"), "bg_tr": Color("#102122"),
					"bg_mid": Color("#151c1a"),
					"bg_bl": Color("#0f1a18"), "bg_br": Color("#231616"),
					"m1": Color("#34d399"), "m2": Color("#38bdf8"), "m3": Color("#f59e0b"),
					"dot": Color("#6ee7b7")
				}
			return {
				"bg_tl": Color("#eaf5f0"), "bg_tr": Color("#ebf4f7"),
				"bg_mid": Color("#f3f4ef"),
				"bg_bl": Color("#edf4ef"), "bg_br": Color("#f8eee7"),
				"m1": Color("#059669"), "m2": Color("#0284c7"), "m3": Color("#c2410c"),
				"dot": Color("#0d9488")
			}
		"aurora":
			if dark:
				return {
					"bg_tl": Color("#07171b"), "bg_tr": Color("#0b2229"),
					"bg_mid": Color("#0f1929"),
					"bg_bl": Color("#0b1922"), "bg_br": Color("#1c122c"),
					"m1": Color("#2dd4bf"), "m2": Color("#60a5fa"), "m3": Color("#e879f9"),
					"dot": Color("#38bdf8")
				}
			return {
				"bg_tl": Color("#e9f6f5"), "bg_tr": Color("#eaf3fb"),
				"bg_mid": Color("#eef4fa"),
				"bg_bl": Color("#eaf4f5"), "bg_br": Color("#f5edf9"),
				"m1": Color("#0d9488"), "m2": Color("#2563eb"), "m3": Color("#a21caf"),
				"dot": Color("#0284c7")
			}
		_:
			# space (default)
			if dark:
				return {
					"bg_tl": Color("#070c1b"), "bg_tr": Color("#0d1c30"),
					"bg_mid": Color("#10162c"),
					"bg_bl": Color("#0b1124"), "bg_br": Color("#1d1029"),
					"m1": Color("#38bdf8"), "m2": Color("#818cf8"), "m3": Color("#2dd4bf"),
					"dot": Color("#67e8f9")
				}
			return {
				"bg_tl": Color("#e9f0fb"), "bg_tr": Color("#e8f4fc"),
				"bg_mid": Color("#f1f0fa"),
				"bg_bl": Color("#ecf0fa"), "bg_br": Color("#f5ebf8"),
				"m1": Color("#0284c7"), "m2": Color("#4f46e5"), "m3": Color("#0d9488"),
				"dot": Color("#6366f1")
			}

static func get_motifs_for_pattern(pat: String) -> Array[String]:
	if pat == "tg_space":
		return SPACE_MOTIFS
	if pat == "tg_nature":
		return NATURE_MOTIFS
	if pat == "tg_fantasy":
		return FANTASY_MOTIFS
	var all_m: Array[String] = []
	all_m.append_array(SPACE_MOTIFS)
	all_m.append_array(NATURE_MOTIFS)
	all_m.append_array(FANTASY_MOTIFS)
	return all_m

static func build_tile_items(motifs: Array[String], seed_val: int) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = maxi(1, seed_val)
	var items: Array[Dictionary] = []
	var cols: int = 7
	var rows: int = 7
	var cell_w: float = TILE_SIZE / float(cols)
	var cell_h: float = TILE_SIZE / float(rows)
	var scale_tiers: Array[float] = [0.78, 0.90, 1.02, 1.14, 1.26]

	for r in range(rows):
		for c in range(cols):
			var stagger_x: float = cell_w * 0.46 if (r % 2 == 1) else 0.0
			var jx: float = (rng.randf() - 0.5) * cell_w * 0.28
			var jy: float = (rng.randf() - 0.5) * cell_h * 0.28
			var px: float = fposmod(float(c) * cell_w + cell_w * 0.5 + stagger_x + jx, TILE_SIZE)
			var py: float = fposmod(float(r) * cell_h + cell_h * 0.5 + jy, TILE_SIZE)
			var idx: int = (r * 5 + c * 3 + rng.randi_range(0, motifs.size() - 1)) % motifs.size()
			var tier: float = scale_tiers[(r * 2 + c + rng.randi_range(0, scale_tiers.size() - 1)) % scale_tiers.size()]
			items.append({
				"kind": motifs[idx],
				"x": px, "y": py,
				"rot": deg_to_rad((rng.randf() - 0.5) * 44.0),
				"scale": tier + (rng.randf() - 0.5) * 0.08,
				"micro": false
			})

			# Interstitial micro-filler #1
			var fx1: float = fposmod(px + cell_w * 0.50 + (rng.randf() - 0.5) * 10.0, TILE_SIZE)
			var fy1: float = fposmod(py + cell_h * 0.48 + (rng.randf() - 0.5) * 10.0, TILE_SIZE)
			items.append({
				"kind": MICRO_FILLERS[(r + c + rng.randi_range(0, MICRO_FILLERS.size() - 1)) % MICRO_FILLERS.size()],
				"x": fx1, "y": fy1,
				"rot": deg_to_rad((rng.randf() - 0.5) * 80.0),
				"scale": 0.62 + rng.randf() * 0.34,
				"micro": true
			})

			# Interstitial micro-filler #2
			if (r + c) % 2 == 0:
				var fx2: float = fposmod(px - cell_w * 0.44 + (rng.randf() - 0.5) * 8.0, TILE_SIZE)
				var fy2: float = fposmod(py + cell_h * 0.46 + (rng.randf() - 0.5) * 8.0, TILE_SIZE)
				items.append({
					"kind": MICRO_FILLERS[(r * 3 + c + 2) % MICRO_FILLERS.size()],
					"x": fx2, "y": fy2,
					"rot": deg_to_rad((rng.randf() - 0.5) * 90.0),
					"scale": 0.48 + rng.randf() * 0.24,
					"micro": true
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

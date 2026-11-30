extends SceneTree

func _initialize() -> void:
	var icon_path: String = ProjectSettings.globalize_path("res://icon.png")
	if not FileAccess.file_exists(icon_path):
		print("[apply_icon_border] icon.png not found at ", icon_path)
		quit(0)
		return
	var img: Image = Image.load_from_file(icon_path)
	if img == null or img.is_empty():
		push_warning("[apply_icon_border] failed to load icon.png")
		quit(0)
		return
	var framed: Image = _apply_lime_border(img)
	var err: Error = framed.save_png(icon_path)
	if err != OK:
		push_warning("[apply_icon_border] save_png failed: " + str(err))
	else:
		print("[apply_icon_border] bright lime silhouette contour applied to ", icon_path)
	quit(0)

static func _apply_lime_border(src: Image) -> Image:
	var img: Image = src.duplicate()
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var s: float = float(mini(w, h))
	if s < 8.0:
		return img

	var lime_hits: int = 0
	var transparent_cnt: int = 0
	var total: int = w * h
	var dist: PackedFloat32Array = PackedFloat32Array()
	dist.resize(total)
	var big_d: float = 100000.0
	for y in range(h):
		var row: int = y * w
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.2:
				transparent_cnt += 1
			if c.a > 0.78 and c.g > 0.88 and c.r > 0.35 and c.r < 0.74 and c.b < 0.25:
				lime_hits += 1
			dist[row + x] = 0.0 if c.a >= 0.45 else big_d

	if lime_hits >= maxi(12, int(s * 0.45)):
		return img

	var out: Image = img.duplicate()
	var lime_bright: Color = Color("#8CFF1A")
	var lime_glow: Color = Color("#7CFF00")

	if transparent_cnt > maxi(8, int(float(total) * 0.025)):
		for y in range(h):
			var row: int = y * w
			for x in range(w):
				var d: float = dist[row + x]
				if d == 0.0:
					continue
				if x > 0:
					d = minf(d, dist[row + x - 1] + 1.0)
				if y > 0:
					var prow: int = (y - 1) * w
					d = minf(d, dist[prow + x] + 1.0)
					if x > 0:
						d = minf(d, dist[prow + x - 1] + 1.4142)
					if x < w - 1:
						d = minf(d, dist[prow + x + 1] + 1.4142)
				dist[row + x] = d
		for y in range(h - 1, -1, -1):
			var row: int = y * w
			for x in range(w - 1, -1, -1):
				var d: float = dist[row + x]
				if d == 0.0:
					continue
				if x < w - 1:
					d = minf(d, dist[row + x + 1] + 1.0)
				if y < h - 1:
					var nrow: int = (y + 1) * w
					d = minf(d, dist[nrow + x] + 1.0)
					if x > 0:
						d = minf(d, dist[nrow + x - 1] + 1.4142)
					if x < w - 1:
						d = minf(d, dist[nrow + x + 1] + 1.4142)
				dist[row + x] = d

		var stroke_w: float = maxf(2.0, s * 0.03)
		var glow_r: float = maxf(5.0, s * 0.072)
		var rim_w: float = maxf(1.5, s * 0.022)
		for y in range(h):
			var row: int = y * w
			for x in range(w):
				var src_c: Color = img.get_pixel(x, y)
				var d: float = dist[row + x]
				if d > 0.0 and d <= glow_r:
					var ga: float = 0.0
					var gc: Color = lime_bright
					if d <= stroke_w:
						ga = 0.96
					else:
						var t_f: float = clampf(1.0 - (d - stroke_w) / maxf(0.5, glow_r - stroke_w), 0.0, 1.0)
						ga = pow(t_f, 1.55) * 0.85
						gc = lime_bright.lerp(lime_glow, 1.0 - t_f)
					var sa: float = src_c.a
					var out_a: float = sa + ga * (1.0 - sa)
					if out_a > 0.001:
						var nr: float = (src_c.r * sa + gc.r * ga * (1.0 - sa)) / out_a
						var ng: float = (src_c.g * sa + gc.g * ga * (1.0 - sa)) / out_a
						var nb: float = (src_c.b * sa + gc.b * ga * (1.0 - sa)) / out_a
						out.set_pixel(x, y, Color(nr, ng, nb, out_a))
				elif d == 0.0:
					var edge_d: float = float(mini(mini(x, w - 1 - x), mini(y, h - 1 - y)))
					if edge_d < rim_w:
						var rim_t: float = clampf(1.0 - edge_d / rim_w, 0.0, 1.0) * 0.82
						out.set_pixel(x, y, src_c.lerp(Color(lime_bright.r, lime_bright.g, lime_bright.b, src_c.a), rim_t))
		return out

	var edge_solid: float = maxf(2.0, s * 0.028)
	var edge_glow: float = maxf(5.0, s * 0.07)
	for y in range(h):
		for x in range(w):
			var edge_d: float = float(mini(mini(x, w - 1 - x), mini(y, h - 1 - y)))
			if edge_d <= edge_glow:
				var src_c: Color = img.get_pixel(x, y)
				var blend: float = 0.92 if edge_d <= edge_solid else pow(clampf(1.0 - (edge_d - edge_solid) / maxf(0.5, edge_glow - edge_solid), 0.0, 1.0), 1.6) * 0.65
				out.set_pixel(x, y, src_c.lerp(Color(lime_bright.r, lime_bright.g, lime_bright.b, src_c.a), blend))
	return out

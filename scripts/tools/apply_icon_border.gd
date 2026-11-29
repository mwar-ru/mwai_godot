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
		print("[apply_icon_border] bright lime contour applied to ", icon_path)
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

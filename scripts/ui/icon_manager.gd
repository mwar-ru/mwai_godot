class_name IconManager
extends RefCounted

static var _cache: Dictionary = {}

static func clear_cache() -> void:
	_cache.clear()

static func _get_svg_body(icon_name: String) -> String:
	match icon_name:
		"send":
			return '<path d="M22 2L11 13"/><path d="M22 2L15 22L11 13L2 9L22 2Z"/>'
		"stop":
			return '<rect x="5" y="5" width="14" height="14" rx="2.5" fill="currentColor" stroke="none"/>'
		"paperclip":
			return '<path d="M21.44 11.05l-9.19 9.19a6 6 0 0 1-8.49-8.49l9.19-9.19a4 4 0 0 1 5.66 5.66l-9.2 9.19a2 2 0 0 1-2.83-2.83l8.49-8.48"/>'
		"copy":
			return '<rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/>'
		"check":
			return '<polyline points="20 6 9 17 4 12"/>'
		"close":
			return '<line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/>'
		"search":
			return '<circle cx="11" cy="11" r="7"/><line x1="21" y1="21" x2="16.65" y2="16.65"/>'
		"settings":
			return '<line x1="4" y1="21" x2="4" y2="14"/><line x1="4" y1="10" x2="4" y2="3"/><line x1="12" y1="21" x2="12" y2="12"/><line x1="12" y1="8" x2="12" y2="3"/><line x1="20" y1="21" x2="20" y2="16"/><line x1="20" y1="12" x2="20" y2="3"/><line x1="2" y1="14" x2="6" y2="14"/><line x1="10" y1="8" x2="14" y2="8"/><line x1="18" y1="16" x2="22" y2="16"/>'
		"chat":
			return '<path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/>'
		"game":
			return '<rect x="2" y="6" width="20" height="12" rx="4"/><line x1="6" y1="12" x2="10" y2="12"/><line x1="8" y1="10" x2="8" y2="14"/><circle cx="15.5" cy="10.5" r="1" fill="currentColor" stroke="none"/><circle cx="18" cy="13" r="1" fill="currentColor" stroke="none"/>'
		"sandbox":
			return '<polygon points="12 2 2 7 12 12 22 7 12 2"/><polyline points="2 17 12 22 22 17"/><polyline points="2 12 12 17 22 12"/>'
		"brain":
			return '<path d="M9.5 3a3.5 3.5 0 0 0-3.3 4.6A3.5 3.5 0 0 0 4 11a3.5 3.5 0 0 0 1.4 2.8A3.5 3.5 0 0 0 9 19.5V21h2V3h-1.5z"/><path d="M14.5 3a3.5 3.5 0 0 1 3.3 4.6A3.5 3.5 0 0 1 20 11a3.5 3.5 0 0 1-1.4 2.8A3.5 3.5 0 0 1 15 19.5V21h-2V3h1.5z"/>'
		"bolt":
			return '<polygon points="13 2 3 14 12 14 11 22 21 10 12 10 13 2"/>'
		"globe":
			return '<circle cx="12" cy="12" r="9"/><line x1="3" y1="12" x2="21" y2="12"/><path d="M12 3a14 14 0 0 1 0 18"/><path d="M12 3a14 14 0 0 0 0 18"/>'
		"context_on":
			return '<path d="M4 6h16"/><path d="M4 12h10"/><path d="M4 18h8"/><polyline points="15 16 17.5 18.5 22 14"/>'
		"context_off":
			return '<path d="M4 6h16"/><path d="M4 12h10"/><path d="M4 18h8"/><line x1="16" y1="14" x2="21" y2="19"/><line x1="21" y1="14" x2="16" y2="19"/>'
		"hourglass":
			return '<path d="M6 2h12"/><path d="M6 22h12"/><path d="M7 2v4.5a5 5 0 0 0 2.2 4.1L12 12l2.8-1.4A5 5 0 0 0 17 6.5V2"/><path d="M17 22v-4.5a5 5 0 0 0-2.2-4.1L12 12l-2.8 1.4A5 5 0 0 0 7 17.5V22"/>'
		"chevron_up":
			return '<polyline points="18 15 12 9 6 15"/>'
		"chevron_down":
			return '<polyline points="6 9 12 15 18 9"/>'
		"chevrons_down":
			return '<polyline points="7 6 12 11 17 6"/><polyline points="7 13 12 18 17 13"/>'
		"lock":
			return '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>'
		"file_text":
			return '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><line x1="8" y1="13" x2="16" y2="13"/><line x1="8" y1="17" x2="13" y2="17"/>'
		"file_code":
			return '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><polyline points="10 13 8 15 10 17"/><polyline points="14 13 16 15 14 17"/>'
		"file_image":
			return '<rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="8.5" cy="8.5" r="1.5" fill="currentColor" stroke="none"/><polyline points="21 15 16 10 5 21"/>'
		"file_doc":
			return '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><rect x="8" y="12" width="8" height="6" rx="1"/>'
		"file_pdf":
			return '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><path d="M8 16v-4h2a1.5 1.5 0 0 1 0 3H8"/><path d="M14 12v4h1.5a2 2 0 0 0 0-4H14"/>'
		"file_warn":
			return '<path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z"/><line x1="12" y1="9" x2="12" y2="13"/><circle cx="12" cy="17" r="1" fill="currentColor" stroke="none"/>'
		"file_generated":
			return '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><path d="M12 18v-6"/><polyline points="9 15 12 18 15 15"/>'
		"folder":
			return '<path d="M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z"/>'
		"external_link":
			return '<path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/><polyline points="15 3 21 3 21 9"/><line x1="10" y1="14" x2="21" y2="3"/>'
		"trash":
			return '<polyline points="3 6 5 6 21 6"/><path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"/><path d="M10 11v6"/><path d="M14 11v6"/><path d="M9 6V4a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2"/>'
		"compress":
			return '<polyline points="4 14 10 14 10 20"/><polyline points="20 10 14 10 14 4"/><line x1="14" y1="10" x2="21" y2="3"/><line x1="3" y1="21" x2="10" y2="14"/>'
		"sun":
			return '<circle cx="12" cy="12" r="4"/><line x1="12" y1="2" x2="12" y2="4"/><line x1="12" y1="20" x2="12" y2="22"/><line x1="4.93" y1="4.93" x2="6.34" y2="6.34"/><line x1="17.66" y1="17.66" x2="19.07" y2="19.07"/><line x1="2" y1="12" x2="4" y2="12"/><line x1="20" y1="12" x2="22" y2="12"/><line x1="6.34" y1="17.66" x2="4.93" y2="19.07"/><line x1="19.07" y1="4.93" x2="17.66" y2="6.34"/>'
		"moon":
			return '<path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/>'
		"plug":
			return '<path d="M12 22v-5"/><path d="M9 8V2"/><path d="M15 8V2"/><path d="M18 8H6v3a6 6 0 0 0 12 0V8z"/>'
		"wrench":
			return '<path d="M14.7 6.3a4 4 0 0 0-5.4 5.4l-6 6a1.5 1.5 0 0 0 2.1 2.1l6-6a4 4 0 0 0 5.4-5.4l-2.2 2.2-2.1-2.1 2.2-2.2z"/>'
		"terminal":
			return '<polyline points="4 17 10 11 4 5"/><line x1="12" y1="19" x2="20" y2="19"/>'
		"bell":
			return '<path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9"/><path d="M13.73 21a2 2 0 0 1-3.46 0"/>'
		"bulk_on":
			return '<rect x="3" y="4" width="14" height="14" rx="2"/><polyline points="7 11 9.5 13.5 14 8.5"/><path d="M21 8v11a2 2 0 0 1-2 2H8"/>'
		"clipboard":
			return '<path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/><rect x="8" y="2" width="8" height="4" rx="1"/>'
		"zoom_in":
			return '<circle cx="11" cy="11" r="7"/><line x1="21" y1="21" x2="16.65" y2="16.65"/><line x1="11" y1="8" x2="11" y2="14"/><line x1="8" y1="11" x2="14" y2="11"/>'
		"zoom_out":
			return '<circle cx="11" cy="11" r="7"/><line x1="21" y1="21" x2="16.65" y2="16.65"/><line x1="8" y1="11" x2="14" y2="11"/>'
		"fit":
			return '<polyline points="15 3 21 3 21 9"/><polyline points="9 21 3 21 3 15"/><line x1="21" y1="3" x2="14" y2="10"/><line x1="3" y1="21" x2="10" y2="14"/>'
		"arrow_left":
			return '<line x1="19" y1="12" x2="5" y2="12"/><polyline points="12 19 5 12 12 5"/>'
		"chevron_right":
			return '<polyline points="9 18 15 12 9 6"/>'
		"rotate_ccw":
			return '<polyline points="1 4 1 10 7 10"/><path d="M3.51 15a9 9 0 1 0 2.13-9.36L1 10"/>'
		"plus":
			return '<line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/>'
		"refresh":
			return '<polyline points="23 4 23 10 17 10"/><polyline points="1 20 1 14 7 14"/><path d="M3.51 9a9 9 0 0 1 14.85-3.36L23 10M1 14l4.64 4.36A9 9 0 0 0 20.49 15"/>'
		"eye":
			return '<path d="M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z"/><circle cx="12" cy="12" r="3"/>'
		"eye_off":
			return '<path d="M17.94 17.94A10.07 10.07 0 0 1 12 20c-7 0-11-8-11-8a18.45 18.45 0 0 1 5.06-5.94"/><path d="M9.9 4.24A9.12 9.12 0 0 1 12 4c7 0 11 8 11 8a18.5 18.5 0 0 1-2.16 3.19"/><line x1="1" y1="1" x2="23" y2="23"/>'
		"star":
			return '<polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/>'
		"brain_lock":
			return '<path d="M9.5 3a3.5 3.5 0 0 0-3.3 4.6A3.5 3.5 0 0 0 4 11a3.5 3.5 0 0 0 1.4 2.8A3.5 3.5 0 0 0 9 19.5V21h2V3h-1.5z"/><path d="M14.5 3a3.5 3.5 0 0 1 3.3 4.6A3.5 3.5 0 0 1 19.5 10"/><rect x="13" y="14" width="9" height="7" rx="1.5"/><path d="M15 14v-2a2.5 2.5 0 0 1 5 0v2"/>'
		"bolt_lock":
			return '<polygon points="12 2 3 13 10.5 13 9.5 21 15 13.5 10.5 13.5 12 2"/><rect x="13" y="14" width="9" height="7" rx="1.5"/><path d="M15 14v-2a2.5 2.5 0 0 1 5 0v2"/>'
		"folder_code":
			return '<path d="M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z"/><polyline points="10 12 8 14 10 16"/><polyline points="14 12 16 14 14 16"/>'
		"folder_open":
			return '<path d="M2 6a2 2 0 0 1 2-2h5l2 2h9a2 2 0 0 1 2 2v2H2V6z"/><path d="M2 10h20l-2 9a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2l-2-9z"/>'
		_:
			return '<circle cx="12" cy="12" r="8"/>'

static func get_icon(icon_name: String, size_px: int = 16, color: Color = Color(-1.0, -1.0, -1.0, 1.0)) -> ImageTexture:
	var c: Color = color
	if c.r < 0.0:
		var pal: Dictionary = ThemeManager.get_palette()
		c = pal.get("text", Color.WHITE) as Color
	var sz: int = clampi(size_px, 12, 48)
	var hex: String = "#" + c.to_html(false)
	var key: String = "%s|%d|%s" % [icon_name, sz, hex]
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var body: String = _get_svg_body(icon_name).replace("currentColor", hex)
	var svg: String = '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="%s" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [hex, body]
	var img: Image = Image.new()
	var scale_f: float = float(sz) / 24.0
	var err: int = img.load_svg_from_string(svg, scale_f)
	if err != OK or img.is_empty():
		img = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	if _cache.size() > 256:
		_cache.clear()
	_cache[key] = tex
	return tex

static func get_icon_for_file_kind(kind: String, supported: bool = true, ext: String = "") -> String:
	if not supported:
		return "file_warn"
	match kind:
		"image":
			return "file_image"
		"pdf":
			return "file_pdf"
		"office":
			return "file_doc"
		"text":
			var code_exts: PackedStringArray = PackedStringArray([
				"py", "gd", "gdshader", "js", "mjs", "cjs", "ts", "tsx", "jsx",
				"html", "htm", "css", "scss", "c", "h", "cpp", "hpp", "cs", "java",
				"kt", "go", "rs", "rb", "php", "swift", "sh", "bash", "ps1", "bat",
				"cmd", "sql", "json", "jsonl", "yaml", "yml", "xml", "toml", "lua", "vue", "svelte"
			])
			if ext.to_lower() in code_exts:
				return "file_code"
			return "file_text"
		_:
			return "file_warn"

static func apply_button_icon(btn: Button, icon_name: String, size_px: int = 16, color: Color = Color(-1.0, -1.0, -1.0, 1.0)) -> void:
	if btn == null:
		return
	btn.icon = get_icon(icon_name, size_px, color)
	btn.expand_icon = false

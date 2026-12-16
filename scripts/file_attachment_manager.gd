class_name FileAttachmentManager
extends RefCounted

const PLAYGROUND_DIR_NAME: String = "mwai_playground"
const GENERATED_SUBDIR: String = "generated_files"
const CLIPBOARD_SUBDIR: String = "clipboard_cache"

const MAX_TEXT_READ_BYTES: int = 2097152 # 2 МБ исходного текстового файла
const MAX_TEXT_CONTEXT_CHARS: int = 48000
const MAX_IMAGE_SOURCE_BYTES: int = 25165824 # 24 МБ исходного изображения
const MAX_IMAGE_EDGE_PX: int = 1600
const MAX_PDF_BYTES: int = 8388608 # 8 МБ нативного PDF
const MAX_OFFICE_BYTES: int = 15728640 # 15 МБ .docx/.xlsx/.pptx/.odt
const THUMB_SIZE_PX: int = 36

const IMAGE_EXTS: Array[String] = [
	"png", "jpg", "jpeg", "webp", "bmp", "tga"
]

const OFFICE_EXTS: Array[String] = [
	"docx", "xlsx", "pptx", "odt"
]

const TEXT_EXTS: Array[String] = [
	"txt", "md", "markdown", "json", "jsonl", "csv", "tsv", "xml", "yaml", "yml",
	"toml", "ini", "cfg", "conf", "env", "log", "sql", "py", "gd", "gdshader",
	"tres", "tscn", "godot", "js", "mjs", "cjs", "ts", "tsx", "jsx", "html", "htm",
	"css", "scss", "less", "vue", "svelte", "c", "h", "cpp", "hpp", "cc", "cs",
	"java", "kt", "kts", "go", "rs", "rb", "php", "swift", "sh", "bash", "zsh",
	"ps1", "psm1", "bat", "cmd", "lua", "r", "dart", "scala", "gradle", "svg",
	"diff", "patch", "tex", "properties", "gitignore", "dockerfile", "makefile"
]

const AI_FILE_GEN_PROMPT_HINT: String = """[ГЕНЕРАЦИЯ И РЕДАКТИРОВАНИЕ ФАЙЛОВ В ЧАТЕ]
Если пользователь просит создать, экспортировать или отредактировать файл (код, текст, Markdown, CSV, JSON, HTML, SVG, скрипт, документ), верни его прямо в ответе в блоке:
```file:имя_файла.расширение
содержимое файла
```
- Чтобы обновить уже созданный ранее в этом чате файл (вместо создания копии _2), используй то же имя или добавь overwrite=true: ```file:script.ps1 overwrite=true``` (при необходимости укажи encoding=utf-8-bom; для .ps1 BOM ставится автоматически).
- Если ты редактируешь файл, прикреплённый пользователем в чат, верни его с тем же именем — приложение автоматически сохранит кодировку и переносы строк оригинала, покажет diff и кнопку «Заменить исходный» для применения в 1 клик.
Используй осмысленные имена файлов без путей (например: report.md, script.ps1, data.csv). Не используй этот формат для обычных примеров кода, если пользователь не просил создать или изменить файл."""

static var _resolved_root_dir: String = ""
static var _next_att_seq: int = 0
static var _re_file_fence: RegEx = null
static var _re_file_xml: RegEx = null
static var _re_xml_tags: RegEx = null

static func _make_id(prefix: String = "att") -> String:
	_next_att_seq += 1
	return "%s_%d_%d" % [prefix, Time.get_ticks_msec(), _next_att_seq]

static func _test_dir_writable(dir_path: String) -> bool:
	if dir_path == "":
		return false
	var err: int = DirAccess.make_dir_recursive_absolute(dir_path)
	if err != OK and not DirAccess.dir_exists_absolute(dir_path):
		return false
	var probe: String = dir_path.path_join(".mwai_probe_%d.tmp" % OS.get_process_id())
	var f: FileAccess = FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("ok")
	f.close()
	DirAccess.remove_absolute(probe)
	return true

static func get_playground_root_dir() -> String:
	if _resolved_root_dir != "" and DirAccess.dir_exists_absolute(_resolved_root_dir):
		return _resolved_root_dir
	var dl_dir: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if dl_dir != "":
		var cand: String = dl_dir.path_join(PLAYGROUND_DIR_NAME)
		if _test_dir_writable(cand):
			_resolved_root_dir = cand
			return _resolved_root_dir
	var fallback: String = ProjectSettings.globalize_path("user://" + PLAYGROUND_DIR_NAME)
	DirAccess.make_dir_recursive_absolute(fallback)
	_resolved_root_dir = fallback
	return _resolved_root_dir

static func get_generated_files_dir() -> String:
	var d: String = get_playground_root_dir().path_join(GENERATED_SUBDIR)
	DirAccess.make_dir_recursive_absolute(d)
	return d

static func get_clipboard_cache_dir() -> String:
	var d: String = get_playground_root_dir().path_join(CLIPBOARD_SUBDIR)
	DirAccess.make_dir_recursive_absolute(d)
	return d

static func get_clipboard_cache_stats() -> Dictionary:
	var dir_path: String = get_clipboard_cache_dir()
	var da: DirAccess = DirAccess.open(dir_path)
	var cnt: int = 0
	var total_bytes: int = 0
	if da != null:
		da.list_dir_begin()
		var fn: String = da.get_next()
		while fn != "":
			if not da.current_is_dir() and not fn.begins_with("."):
				cnt += 1
				var f: FileAccess = FileAccess.open(dir_path.path_join(fn), FileAccess.READ)
				if f != null:
					total_bytes += f.get_length()
					f.close()
			fn = da.get_next()
		da.list_dir_end()
	return {"count": cnt, "bytes": total_bytes, "dir": dir_path}

static func clear_clipboard_cache() -> Dictionary:
	var dir_path: String = get_clipboard_cache_dir()
	var da: DirAccess = DirAccess.open(dir_path)
	var removed: int = 0
	var bytes_freed: int = 0
	if da != null:
		var files_to_rm: PackedStringArray = PackedStringArray()
		da.list_dir_begin()
		var fn: String = da.get_next()
		while fn != "":
			if not da.current_is_dir() and not fn.begins_with("."):
				files_to_rm.append(fn)
			fn = da.get_next()
		da.list_dir_end()
		for fname in files_to_rm:
			var full: String = dir_path.path_join(fname)
			var f: FileAccess = FileAccess.open(full, FileAccess.READ)
			if f != null:
				bytes_freed += f.get_length()
				f.close()
			if DirAccess.remove_absolute(full) == OK:
				removed += 1
	return {"count": removed, "bytes": bytes_freed, "dir": dir_path}

static func format_size(bytes_val: int) -> String:
	if bytes_val < 0:
		return "0 Б"
	if bytes_val < 1024:
		return "%d Б" % bytes_val
	if bytes_val < 1048576:
		return "%.1f КБ" % (float(bytes_val) / 1024.0)
	return "%.2f МБ" % (float(bytes_val) / 1048576.0)

static func protocol_supports_native_pdf(protocol_name: String) -> bool:
	var p: String = protocol_name.strip_edges().to_lower()
	return p == "gemini" or p == "anthropic" or p == "openai-responses"

static func _is_probably_text_bytes(raw: PackedByteArray) -> bool:
	if raw.is_empty():
		return true
	var check_len: int = mini(raw.size(), 2048)
	var bad_ctrl: int = 0
	for i in range(check_len):
		var b: int = raw[i]
		if b == 0:
			return false
		if b < 9 or (b > 13 and b < 32 and b != 27):
			bad_ctrl += 1
	return float(bad_ctrl) / float(maxi(1, check_len)) < 0.04

static func _decode_xml_entities(s: String) -> String:
	return s.replace("&amp;", "&").replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", '"').replace("&apos;", "'").replace("&#10;", "\n").replace("&#13;", "").replace("&#9;", "\t")

static func _strip_xml_tags(xml_str: String) -> String:
	if _re_xml_tags == null:
		_re_xml_tags = RegEx.create_from_string("<[^>]+>")
	return _decode_xml_entities(_re_xml_tags.sub(xml_str, "", true))

static func _extract_office_text(path: String, ext: String) -> Dictionary:
	var zr: ZIPReader = ZIPReader.new()
	if zr.open(path) != OK:
		return {"ok": false, "error": "Не удалось открыть архив документа .%s" % ext, "text": ""}
	var out_parts: PackedStringArray = PackedStringArray()
	if ext == "docx":
		if zr.file_exists("word/document.xml"):
			var xml_s: String = zr.read_file("word/document.xml").get_string_from_utf8()
			xml_s = xml_s.replace("</w:p>", "\n").replace("<w:br/>", "\n").replace("<w:tab/>", "\t")
			out_parts.append(_strip_xml_tags(xml_s).strip_edges())
	elif ext == "odt":
		if zr.file_exists("content.xml"):
			var xml_s: String = zr.read_file("content.xml").get_string_from_utf8()
			xml_s = xml_s.replace("</text:p>", "\n").replace("</text:h>", "\n").replace("<text:line-break/>", "\n").replace("<text:tab/>", "\t")
			out_parts.append(_strip_xml_tags(xml_s).strip_edges())
	elif ext == "pptx":
		var fnames: PackedStringArray = zr.get_files()
		var slide_files: Array[String] = []
		for fn in fnames:
			if fn.begins_with("ppt/slides/slide") and fn.ends_with(".xml"):
				slide_files.append(fn)
		slide_files.sort()
		for idx in range(slide_files.size()):
			var s_xml: String = zr.read_file(slide_files[idx]).get_string_from_utf8()
			s_xml = s_xml.replace("</a:p>", "\n")
			var cleaned_s: String = _strip_xml_tags(s_xml).strip_edges()
			if cleaned_s != "":
				out_parts.append("--- Слайд %d ---\n%s" % [idx + 1, cleaned_s])
	elif ext == "xlsx":
		var shared: Array[String] = []
		if zr.file_exists("xl/sharedStrings.xml"):
			var ss_xml: String = zr.read_file("xl/sharedStrings.xml").get_string_from_utf8()
			var re_si: RegEx = RegEx.create_from_string("(?s)<si[^>]*>(.*?)</si>")
			for m in re_si.search_all(ss_xml):
				shared.append(_strip_xml_tags(m.get_string(1)).strip_edges())
		var fnames: PackedStringArray = zr.get_files()
		var sheet_files: Array[String] = []
		for fn in fnames:
			if fn.begins_with("xl/worksheets/sheet") and fn.ends_with(".xml"):
				sheet_files.append(fn)
		sheet_files.sort()
		var re_row: RegEx = RegEx.create_from_string("(?s)<row[^>]*>(.*?)</row>")
		var re_cell: RegEx = RegEx.create_from_string("(?s)<c([^>]*)>(.*?)</c>")
		var re_val: RegEx = RegEx.create_from_string("(?s)<v>(.*?)</v>")
		var re_inline: RegEx = RegEx.create_from_string("(?s)<t[^>]*>(.*?)</t>")
		for sh_i in range(mini(sheet_files.size(), 6)):
			var sh_xml: String = zr.read_file(sheet_files[sh_i]).get_string_from_utf8()
			var rows_txt: PackedStringArray = PackedStringArray()
			for rm in re_row.search_all(sh_xml):
				var cols: PackedStringArray = PackedStringArray()
				for cm in re_cell.search_all(rm.get_string(1)):
					var attrs: String = cm.get_string(1)
					var inner: String = cm.get_string(2)
					var val_s: String = ""
					if attrs.find('t="s"') != -1:
						var vm: RegExMatch = re_val.search(inner)
						if vm != null:
							var si_idx: int = int(vm.get_string(1))
							if si_idx >= 0 and si_idx < shared.size():
								val_s = shared[si_idx]
					elif attrs.find('t="inlineStr"') != -1:
						var im: RegExMatch = re_inline.search(inner)
						if im != null:
							val_s = _decode_xml_entities(im.get_string(1))
					else:
						var vm2: RegExMatch = re_val.search(inner)
						if vm2 != null:
							val_s = _decode_xml_entities(vm2.get_string(1))
					cols.append(val_s.replace("\t", " ").replace("\n", " "))
				var line_s: String = "\t".join(cols).strip_edges()
				if line_s != "":
					rows_txt.append(line_s)
				if rows_txt.size() >= 300:
					rows_txt.append("... (показаны первые 300 строк листа)")
					break
			if not rows_txt.is_empty():
				out_parts.append("--- Лист %d ---\n%s" % [sh_i + 1, "\n".join(rows_txt)])
	zr.close()
	var combined: String = "\n\n".join(out_parts).strip_edges()
	if combined == "":
		return {"ok": false, "error": "Документ .%s не содержит извлекаемого текста" % ext, "text": ""}
	return {"ok": true, "error": "", "text": combined}

static func _load_image_from_bytes_or_path(path: String, ext: String, raw_bytes: PackedByteArray) -> Image:
	var img: Image = Image.new()
	var err: int = ERR_CANT_OPEN
	if not raw_bytes.is_empty():
		match ext:
			"png":
				err = img.load_png_from_buffer(raw_bytes)
			"jpg", "jpeg":
				err = img.load_jpg_from_buffer(raw_bytes)
			"webp":
				err = img.load_webp_from_buffer(raw_bytes)
			"bmp":
				err = img.load_bmp_from_buffer(raw_bytes)
			"tga":
				err = img.load_tga_from_buffer(raw_bytes)
			_:
				err = img.load_png_from_buffer(raw_bytes)
				if err != OK:
					err = img.load_jpg_from_buffer(raw_bytes)
				if err != OK:
					err = img.load_webp_from_buffer(raw_bytes)
	if err != OK or img.is_empty():
		err = img.load(path)
	if err != OK or img.is_empty():
		return null
	return img

static func _make_thumb_texture(img: Image) -> ImageTexture:
	if img == null or img.is_empty():
		return null
	var t_img: Image = img.duplicate() as Image
	var w: int = t_img.get_width()
	var h: int = t_img.get_height()
	if w > THUMB_SIZE_PX or h > THUMB_SIZE_PX:
		var ratio: float = float(THUMB_SIZE_PX) / float(maxi(w, h))
		var nw: int = maxi(1, int(roundf(float(w) * ratio)))
		var nh: int = maxi(1, int(roundf(float(h) * ratio)))
		t_img.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(t_img)

static func _encode_image_for_llm(img: Image) -> Dictionary:
	var work: Image = img.duplicate() as Image
	var w: int = work.get_width()
	var h: int = work.get_height()
	if maxi(w, h) > MAX_IMAGE_EDGE_PX:
		var scale_f: float = float(MAX_IMAGE_EDGE_PX) / float(maxi(w, h))
		var nw: int = maxi(1, int(roundf(float(w) * scale_f)))
		var nh: int = maxi(1, int(roundf(float(h) * scale_f)))
		work.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
		w = nw
		h = nh
	var has_alpha: bool = work.detect_alpha() != Image.ALPHA_NONE
	var out_bytes: PackedByteArray = PackedByteArray()
	var mime: String = "image/jpeg"
	if has_alpha:
		out_bytes = work.save_png_to_buffer()
		mime = "image/png"
		if out_bytes.size() > 1400000:
			out_bytes = work.save_jpg_to_buffer(0.84)
			mime = "image/jpeg"
	else:
		out_bytes = work.save_jpg_to_buffer(0.85)
		mime = "image/jpeg"
	return {
		"b64": Marshalls.raw_to_base64(out_bytes),
		"mime": mime,
		"w": w,
		"h": h,
	}

static func inspect_file(path: String, protocol_name: String = "openai", from_clipboard: bool = false) -> Dictionary:
	var clean_path: String = path.strip_edges()
	var fname: String = clean_path.get_file()
	if fname == "":
		fname = "file"
	var ext: String = fname.get_extension().to_lower()
	var att: Dictionary = {
		"id": _make_id("att"),
		"name": fname,
		"path": clean_path,
		"ext": ext,
		"kind": "unsupported",
		"mime": "application/octet-stream",
		"size_bytes": 0,
		"supported": false,
		"unsupported_reason": "",
		"from_clipboard": from_clipboard,
		"generated": false,
		"text_content": "",
		"truncated": false,
		"image_b64": "",
		"image_mime": "",
		"image_w": 0,
		"image_h": 0,
		"pdf_b64": "",
		"thumb_tex": null,
	}
	if clean_path == "" or not FileAccess.file_exists(clean_path):
		att["unsupported_reason"] = "Файл не найден или недоступен для чтения"
		return att
	var f: FileAccess = FileAccess.open(clean_path, FileAccess.READ)
	if f == null:
		att["unsupported_reason"] = "Нет доступа к файлу (ошибка открытия)"
		return att
	var f_len: int = f.get_length()
	att["size_bytes"] = f_len
	f.close()

	# 1. Изображения
	if ext in IMAGE_EXTS:
		att["kind"] = "image"
		att["mime"] = "image/png" if ext == "png" else ("image/webp" if ext == "webp" else "image/jpeg")
		if f_len > MAX_IMAGE_SOURCE_BYTES:
			att["unsupported_reason"] = "Изображение слишком большое (%s > 24 МБ) — не передаётся в контекст" % format_size(f_len)
			return att
		var raw_img_bytes: PackedByteArray = FileAccess.get_file_as_bytes(clean_path)
		var img: Image = _load_image_from_bytes_or_path(clean_path, ext, raw_img_bytes)
		if img == null:
			att["unsupported_reason"] = "Не удалось декодировать изображение .%s — не передаётся в контекст" % ext
			return att
		var enc: Dictionary = _encode_image_for_llm(img)
		att["image_b64"] = str(enc.get("b64", ""))
		att["image_mime"] = str(enc.get("mime", "image/jpeg"))
		att["image_w"] = int(enc.get("w", 0))
		att["image_h"] = int(enc.get("h", 0))
		att["thumb_tex"] = _make_thumb_texture(img)
		att["supported"] = att["image_b64"] != ""
		if not bool(att["supported"]):
			att["unsupported_reason"] = "Не удалось подготовить изображение для отправки"
		return att

	# 2. PDF (нативно для Gemini / Anthropic / OpenAI Responses)
	if ext == "pdf":
		att["kind"] = "pdf"
		att["mime"] = "application/pdf"
		if f_len > MAX_PDF_BYTES:
			att["unsupported_reason"] = "PDF слишком большой (%s > 8 МБ) — не передаётся в контекст" % format_size(f_len)
			return att
		var pdf_bytes: PackedByteArray = FileAccess.get_file_as_bytes(clean_path)
		if pdf_bytes.is_empty():
			att["unsupported_reason"] = "PDF-файл пустой или не читается"
			return att
		att["pdf_b64"] = Marshalls.raw_to_base64(pdf_bytes)
		if protocol_supports_native_pdf(protocol_name):
			att["supported"] = true
		else:
			att["supported"] = false
			att["unsupported_reason"] = "PDF не поддерживается протоколом «%s» (поддерживается в Gemini, Anthropic и OpenAI Responses) — файл останется в чате вне контекста" % protocol_name
		return att

	# 3. Office OpenXML (.docx / .xlsx / .pptx / .odt)
	if ext in OFFICE_EXTS:
		att["kind"] = "office"
		att["mime"] = "application/vnd.openxmlformats-officedocument"
		if f_len > MAX_OFFICE_BYTES:
			att["unsupported_reason"] = "Документ .%s слишком большой (%s > 15 МБ)" % [ext, format_size(f_len)]
			return att
		var ex_res: Dictionary = _extract_office_text(clean_path, ext)
		if not bool(ex_res.get("ok", false)):
			att["unsupported_reason"] = str(ex_res.get("error", "Не удалось извлечь текст из документа"))
			return att
		var txt_doc: String = str(ex_res.get("text", ""))
		if txt_doc.length() > MAX_TEXT_CONTEXT_CHARS:
			txt_doc = txt_doc.substr(0, MAX_TEXT_CONTEXT_CHARS) + "\n... [текст документа сокращён до 48 000 символов]"
			att["truncated"] = true
		att["text_content"] = txt_doc
		att["supported"] = true
		return att

	# 4. Текстовые файлы, исходный код, конфиги, логи (или неизвестное расширение с валидным текстом <= 512 КБ)
	var is_known_text: bool = (ext in TEXT_EXTS) or fname.to_lower() in ["dockerfile", "makefile", "readme", "license"]
	if is_known_text or (f_len <= 524288 and ext != "zip" and ext != "rar" and ext != "7z" and ext != "exe" and ext != "dll" and ext != "apk" and ext != "mp3" and ext != "mp4" and ext != "wav" and ext != "ogg" and ext != "avi" and ext != "mkv" and ext != "bin"):
		if f_len > MAX_TEXT_READ_BYTES:
			att["kind"] = "text"
			att["unsupported_reason"] = "Текстовый файл слишком большой (%s > 2 МБ) — не передаётся в контекст" % format_size(f_len)
			return att
		var raw_bytes: PackedByteArray = FileAccess.get_file_as_bytes(clean_path)
		if is_known_text or _is_probably_text_bytes(raw_bytes):
			att["kind"] = "text"
			att["mime"] = "text/plain"
			var decoded: String = raw_bytes.get_string_from_utf8()
			if decoded.begins_with("\ufeff"):
				decoded = decoded.substr(1)
			if decoded.length() > MAX_TEXT_CONTEXT_CHARS:
				decoded = decoded.substr(0, MAX_TEXT_CONTEXT_CHARS) + "\n... [файл сокращён до 48 000 символов]"
				att["truncated"] = true
			att["text_content"] = decoded
			att["supported"] = true
			return att

	# 5. Неподдерживаемый бинарный формат
	var ext_lbl: String = (".%s" % ext) if ext != "" else "без расширения"
	att["kind"] = "unsupported"
	att["supported"] = false
	att["unsupported_reason"] = "Формат %s не поддерживается — файл будет показан в чате, но не попадёт в контекст ИИ" % ext_lbl
	return att

static func revalidate_for_protocol(attachments: Array, protocol_name: String) -> void:
	for i in range(attachments.size()):
		if not (attachments[i] is Dictionary):
			continue
		var a: Dictionary = attachments[i] as Dictionary
		if str(a.get("kind", "")) == "pdf" and str(a.get("pdf_b64", "")) != "":
			if protocol_supports_native_pdf(protocol_name):
				a["supported"] = true
				a["unsupported_reason"] = ""
			else:
				a["supported"] = false
				a["unsupported_reason"] = "PDF не поддерживается протоколом «%s» (поддерживается в Gemini, Anthropic и OpenAI Responses) — файл останется в чате вне контекста" % protocol_name

static func save_clipboard_image(img: Image, protocol_name: String = "openai") -> Dictionary:
	if img == null or img.is_empty():
		return {}
	var dir_path: String = get_clipboard_cache_dir()
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var base_name: String = "clip_%04d%02d%02d_%02d%02d%02d_%03d.png" % [
		int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1)),
		int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0)),
		Time.get_ticks_msec() % 1000
	]
	var full_path: String = dir_path.path_join(base_name)
	if img.save_png(full_path) != OK:
		return {}
	return inspect_file(full_path, protocol_name, true)

static func get_windows_clipboard_file_paths() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not OS.has_feature("windows"):
		return out
	var cmd_text: String = "[Console]::OutputEncoding = [System.Text.Encoding]::UTF8; $f = Get-Clipboard -Format FileDropList -ErrorAction SilentlyContinue; if ($f) { $f | ForEach-Object { $_.FullName } }"
	var res_out: Array = []
	var code: int = OS.execute("pwsh", PackedStringArray(["-NoProfile", "-NonInteractive", "-Command", cmd_text]), res_out, true, false)
	if code != 0 and res_out.is_empty():
		code = OS.execute("powershell", PackedStringArray(["-NoProfile", "-NonInteractive", "-Command", cmd_text]), res_out, true, false)
	if res_out.is_empty():
		return out
	var joined: String = "\n".join(res_out).replace("\r\n", "\n")
	for raw_ln in joined.split("\n"):
		var p: String = raw_ln.strip_edges()
		if p != "" and FileAccess.file_exists(p):
			out.append(p)
	return out

static func _to_win_native_path(p: String) -> String:
	var s: String = p.strip_edges()
	if s.begins_with("user://") or s.begins_with("res://"):
		s = ProjectSettings.globalize_path(s)
	var is_unc: bool = s.begins_with("//") or s.begins_with("\\\\")
	s = s.replace("/", "\\")
	while s.find("\\\\") != -1:
		s = s.replace("\\\\", "\\")
	if is_unc:
		s = "\\" + s
	return s

static func open_attachment_file(path: String) -> Dictionary:
	var clean: String = path.strip_edges()
	if clean.begins_with("user://") or clean.begins_with("res://"):
		clean = ProjectSettings.globalize_path(clean)
	if clean == "":
		return {"ok": false, "error": "У этого вложения не сохранён локальный путь."}
	if not FileAccess.file_exists(clean) and not DirAccess.dir_exists_absolute(clean):
		return {"ok": false, "error": "Файл не найден на устройстве (возможно, удалён или перемещён):\n%s" % clean}
	var target: String = _to_win_native_path(clean) if OS.has_feature("windows") else clean
	var err: int = OS.shell_open(target)
	if err != OK:
		return {"ok": false, "error": "Не удалось открыть файл штатным приложением (код %d)" % err}
	return {"ok": true, "error": ""}

static func open_containing_folder(path: String) -> Dictionary:
	var clean: String = path.strip_edges()
	if clean.begins_with("user://") or clean.begins_with("res://"):
		clean = ProjectSettings.globalize_path(clean)
	var is_dir_direct: bool = clean != "" and DirAccess.dir_exists_absolute(clean)
	var folder: String = clean if is_dir_direct else (clean.get_base_dir() if clean != "" else "")
	if folder == "" or not DirAccess.dir_exists_absolute(folder):
		return {"ok": false, "error": "Папка файла не найдена на устройстве."}
	var has_file: bool = (not is_dir_direct) and FileAccess.file_exists(clean)
	if OS.has_method("shell_show_in_file_manager"):
		var show_target: String = clean if has_file else folder
		if OS.has_feature("windows"):
			show_target = _to_win_native_path(show_target)
		var show_err: int = int(OS.call("shell_show_in_file_manager", show_target, true))
		if show_err == OK:
			return {"ok": true, "error": ""}
	if OS.has_feature("windows"):
		if has_file:
			var win_p: String = _to_win_native_path(clean)
			var pid_sel: int = OS.create_process("explorer.exe", PackedStringArray(["/select,", win_p]))
			if pid_sel > 0:
				return {"ok": true, "error": ""}
		var win_f: String = _to_win_native_path(folder)
		var pid_dir: int = OS.create_process("explorer.exe", PackedStringArray([win_f]))
		if pid_dir > 0:
			return {"ok": true, "error": ""}
	elif OS.has_feature("macos") and has_file:
		var pid_mac: int = OS.create_process("open", PackedStringArray(["-R", clean]))
		if pid_mac > 0:
			return {"ok": true, "error": ""}
	var err: int = OS.shell_open(_to_win_native_path(folder) if OS.has_feature("windows") else folder)
	if err != OK:
		return {"ok": false, "error": "Не удалось открыть папку (код %d)" % err}
	return {"ok": true, "error": ""}

static func _sanitize_generated_filename(raw_name: String) -> String:
	var s: String = raw_name.strip_edges().replace("\\", "/").get_file()
	for bad_ch in ['"', "'", "<", ">", ":", "|", "?", "*", "\n", "\r", "\t"]:
		s = s.replace(bad_ch, "_")
	s = s.strip_edges()
	while s.begins_with("."):
		s = s.substr(1)
	if s == "":
		s = "generated_file.txt"
	if s.length() > 110:
		var e: String = s.get_extension()
		var b: String = s.get_basename().substr(0, 95)
		s = (b + "." + e) if e != "" else b
	return s

static func _unique_target_path(dir_path: String, file_name: String) -> String:
	var base: String = file_name.get_basename()
	var ext: String = file_name.get_extension()
	var cand: String = dir_path.path_join(file_name)
	var idx: int = 2
	while FileAccess.file_exists(cand) and idx < 999:
		var next_name: String = ("%s_%d.%s" % [base, idx, ext]) if ext != "" else ("%s_%d" % [base, idx])
		cand = dir_path.path_join(next_name)
		idx += 1
	return cand

static func _save_minimal_docx(target_path: String, plain_text: String) -> bool:
	var zp: ZIPPacker = ZIPPacker.new()
	if zp.open(target_path) != OK:
		return false
	var ct_xml: String = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>'
	var rels_xml: String = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'
	var paras: PackedStringArray = PackedStringArray()
	for ln in plain_text.replace("\r\n", "\n").split("\n"):
		var esc: String = ln.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
		paras.append('<w:p><w:r><w:t xml:space="preserve">%s</w:t></w:r></w:p>' % esc)
	var doc_xml: String = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>%s</w:body></w:document>' % "".join(paras)
	zp.start_file("[Content_Types].xml")
	zp.write_file(ct_xml.to_utf8_buffer())
	zp.close_file()
	zp.start_file("_rels/.rels")
	zp.write_file(rels_xml.to_utf8_buffer())
	zp.close_file()
	zp.start_file("word/document.xml")
	zp.write_file(doc_xml.to_utf8_buffer())
	zp.close_file()
	zp.close()
	return FileAccess.file_exists(target_path)

static func _sanitize_project_rel_path(raw_name: String) -> String:
	var s: String = raw_name.strip_edges().replace("\\", "/")
	var sp_idx: int = s.find(" ")
	if sp_idx > 0 and s.substr(sp_idx + 1).find("=") != -1:
		s = s.substr(0, sp_idx).strip_edges()
	var parts: PackedStringArray = s.split("/", false)
	var clean_parts: Array[String] = []
	for p in parts:
		var seg: String = p.strip_edges()
		if seg == "" or seg == "." or seg == "..":
			continue
		for bad in [":", "*", "?", "\"", "<", ">", "|"]:
			seg = seg.replace(bad, "_")
		if seg != "":
			clean_parts.append(seg)
	if clean_parts.is_empty():
		return "generated_file.txt"
	return "/".join(clean_parts)

static func _extract_encoding_hint(header_tail: String) -> String:
	var rx: RegEx = RegEx.create_from_string('(?i)encoding\\s*=\\s*["\']?([a-z0-9_-]+)["\']?')
	var m: RegExMatch = rx.search(header_tail)
	if m != null:
		return m.get_string(1).strip_edges().to_lower()
	return ""

static func _extract_overwrite_hint(header_tail: String) -> bool:
	var rx: RegEx = RegEx.create_from_string('(?i)(?:overwrite|replace|edit)\\s*=\\s*["\']?(true|1|yes)["\']?')
	return rx.search(header_tail) != null

static func collect_context_files_from_log(chat_log: Array, current_user_atts: Array = []) -> Array:
	var out: Array = []
	for a_v in current_user_atts:
		if a_v is Dictionary:
			var ad: Dictionary = a_v as Dictionary
			var p: String = str(ad.get("path", "")).strip_edges()
			if p != "" and FileAccess.file_exists(p):
				out.append({"name": str(ad.get("name", p.get_file())), "path": p, "generated": false})
	for i in range(chat_log.size() - 1, -1, -1):
		var ev: Variant = chat_log[i]
		if not (ev is Dictionary):
			continue
		var e: Dictionary = ev as Dictionary
		var u_atts_v: Variant = e.get("attachments", [])
		if u_atts_v is Array:
			for av in (u_atts_v as Array):
				if av is Dictionary:
					var ad2: Dictionary = av as Dictionary
					var p2: String = str(ad2.get("path", "")).strip_edges()
					if p2 != "" and FileAccess.file_exists(p2):
						out.append({"name": str(ad2.get("name", p2.get_file())), "path": p2, "generated": false})
		var g_atts_v: Variant = e.get("generated_files", [])
		if g_atts_v is Array:
			for gv in (g_atts_v as Array):
				if gv is Dictionary:
					var gd: Dictionary = gv as Dictionary
					var p3: String = str(gd.get("path", "")).strip_edges()
					if p3 != "" and FileAccess.file_exists(p3):
						out.append({"name": str(gd.get("name", p3.get_file())), "path": p3, "generated": true})
	return out

static func _find_matching_context_file(safe_name: String, context_files: Array) -> Dictionary:
	var want: String = safe_name.get_file().strip_edges().to_lower()
	if want == "":
		return {}
	for cv in context_files:
		if cv is Dictionary:
			var cd: Dictionary = cv as Dictionary
			if not bool(cd.get("generated", false)) and str(cd.get("name", "")).get_file().strip_edges().to_lower() == want:
				return cd
	for cv2 in context_files:
		if cv2 is Dictionary:
			var cd2: Dictionary = cv2 as Dictionary
			if bool(cd2.get("generated", false)) and str(cd2.get("name", "")).get_file().strip_edges().to_lower() == want:
				return cd2
	return {}

static func apply_generated_file_to_source(file_dict: Dictionary) -> Dictionary:
	var gen_p: String = str(file_dict.get("path", "")).strip_edges()
	var src_p: String = str(file_dict.get("source_path", "")).strip_edges()
	if gen_p == "" or not FileAccess.file_exists(gen_p):
		return {"ok": false, "error": "Сгенерированный файл не найден."}
	if src_p == "":
		return {"ok": false, "error": "Исходный путь файла не задан."}
	var rf: FileAccess = FileAccess.open(gen_p, FileAccess.READ)
	if rf == null:
		return {"ok": false, "error": "Не удалось прочитать сгенерированный файл."}
	var bytes: PackedByteArray = rf.get_buffer(rf.get_length())
	rf.close()
	var wf: FileAccess = FileAccess.open(src_p, FileAccess.WRITE)
	if wf == null:
		return {"ok": false, "error": "Нет прав на перезапись файла: " + src_p}
	wf.store_buffer(bytes)
	wf.close()
	file_dict["applied_to_source"] = true
	return {"ok": true, "path": src_p, "bytes": bytes.size()}

static func extract_and_save_generated_files(raw_text: String, target_root_dir: String = "", context_files: Array = []) -> Dictionary:
	if raw_text == "":
		return {"cleaned_text": "", "files": []}
	var has_marker: bool = raw_text.find("```file:") != -1 or raw_text.find("```file ") != -1 or raw_text.find("<generated_file") != -1
	if not has_marker:
		return {"cleaned_text": raw_text, "files": []}
	if _re_file_fence == null:
		_re_file_fence = RegEx.create_from_string("(?si)```[ \\t]*file[: \\t]+([^\\r\\n`]+)\\r?\\n(.*?)\\r?\\n```")
	if _re_file_xml == null:
		_re_file_xml = RegEx.create_from_string('(?si)<generated_file\\s+([^>]*?)>\\r?\\n?(.*?)\\r?\\n?</generated_file>')
	var is_project_target: bool = target_root_dir.strip_edges() != "" and DirAccess.dir_exists_absolute(target_root_dir.strip_edges())
	var gen_dir: String = target_root_dir.strip_edges() if is_project_target else get_generated_files_dir()
	var saved_files: Array = []
	var cleaned: String = raw_text

	var matches_f: Array[RegExMatch] = _re_file_fence.search_all(cleaned)
	for mi in range(matches_f.size() - 1, -1, -1):
		var m: RegExMatch = matches_f[mi]
		var raw_hdr: String = m.get_string(1).strip_edges()
		var enc_hint: String = _extract_encoding_hint(raw_hdr)
		var wants_overwrite: bool = _extract_overwrite_hint(raw_hdr)
		var safe_name: String = _sanitize_project_rel_path(raw_hdr) if is_project_target else _sanitize_generated_filename(raw_hdr)
		var content_s: String = m.get_string(2)
		var saved: Dictionary = _write_generated_file(gen_dir, safe_name, content_s, is_project_target, enc_hint, wants_overwrite, context_files)
		if not saved.is_empty():
			saved_files.push_front(saved)
			var disp_n: String = str(saved.get("rel_path", saved.get("name", safe_name)))
			var repl: String = "*(Файл сохранён в проект: `%s`)*" % disp_n if is_project_target else ("*(Файл обновлён: `%s`)*" % disp_n if bool(saved.get("overwritten", false)) else "*(Файл сохранён: `%s`)*" % disp_n)
			cleaned = cleaned.substr(0, m.get_start()) + repl + cleaned.substr(m.get_end())

	var rx_name_attr: RegEx = RegEx.create_from_string('(?i)name\\s*=\\s*["\']([^"\']+)["\']')
	var matches_x: Array[RegExMatch] = _re_file_xml.search_all(cleaned)
	for xi in range(matches_x.size() - 1, -1, -1):
		var mx: RegExMatch = matches_x[xi]
		var attrs_s: String = mx.get_string(1)
		var nm_m: RegExMatch = rx_name_attr.search(attrs_s)
		if nm_m == null:
			continue
		var raw_nx: String = nm_m.get_string(1)
		var enc_x: String = _extract_encoding_hint(attrs_s)
		var wants_ov_x: bool = _extract_overwrite_hint(attrs_s)
		var safe_name_x: String = _sanitize_project_rel_path(raw_nx) if is_project_target else _sanitize_generated_filename(raw_nx)
		var content_x: String = mx.get_string(2)
		var saved_x: Dictionary = _write_generated_file(gen_dir, safe_name_x, content_x, is_project_target, enc_x, wants_ov_x, context_files)
		if not saved_x.is_empty():
			saved_files.push_front(saved_x)
			var disp_nx: String = str(saved_x.get("rel_path", saved_x.get("name", safe_name_x)))
			var repl_x: String = "*(Файл сохранён в проект: `%s`)*" % disp_nx if is_project_target else ("*(Файл обновлён: `%s`)*" % disp_nx if bool(saved_x.get("overwritten", false)) else "*(Файл сохранён: `%s`)*" % disp_nx)
			cleaned = cleaned.substr(0, mx.get_start()) + repl_x + cleaned.substr(mx.get_end())

	return {"cleaned_text": cleaned.strip_edges(), "files": saved_files}

static func _write_generated_file(gen_dir: String, safe_name: String, content_s: String, overwrite_in_project: bool = false, requested_encoding: String = "", wants_overwrite: bool = false, context_files: Array = []) -> Dictionary:
	var matched_ctx: Dictionary = {} if overwrite_in_project else _find_matching_context_file(safe_name, context_files)
	var matched_is_gen: bool = bool(matched_ctx.get("generated", false))
	var matched_path: String = str(matched_ctx.get("path", "")).strip_edges()
	var source_path: String = ""
	var source_name: String = ""
	var overwritten_flag: bool = false
	var target_path: String = ""

	if overwrite_in_project:
		target_path = gen_dir.path_join(safe_name)
	elif not matched_ctx.is_empty() and matched_is_gen and matched_path != "":
		target_path = matched_path
		overwritten_flag = true
	elif wants_overwrite and FileAccess.file_exists(gen_dir.path_join(safe_name)):
		target_path = gen_dir.path_join(safe_name)
		overwritten_flag = true
	else:
		target_path = _unique_target_path(gen_dir, safe_name)

	if not overwrite_in_project and not matched_ctx.is_empty() and not matched_is_gen and matched_path != "":
		source_path = matched_path
		source_name = str(matched_ctx.get("name", matched_path.get_file()))

	var parent_d: String = target_path.get_base_dir()
	if parent_d != "" and not DirAccess.dir_exists_absolute(parent_d):
		DirAccess.make_dir_recursive_absolute(parent_d)

	var baseline_path: String = source_path if source_path != "" else (target_path if FileAccess.file_exists(target_path) else "")
	var prev_text: String = ""
	var prev_enc: String = ""
	var had_crlf: bool = false
	if baseline_path != "" and FileAccess.file_exists(baseline_path):
		var r_prev: Dictionary = ProjectModeManager.read_text_with_encoding(baseline_path, 512 * 1024)
		if bool(r_prev.get("ok", false)):
			prev_text = str(r_prev.get("text", ""))
			prev_enc = str(r_prev.get("encoding", ""))
			had_crlf = prev_text.contains("\r\n")

	var to_write: String = content_s
	if had_crlf and not to_write.contains("\r\n"):
		to_write = to_write.replace("\n", "\r\n")

	var final_name: String = target_path.get_file()
	var ext: String = final_name.get_extension().to_lower()
	var ok_write: bool = false
	var enc_used: String = "utf-8"
	if ext == "docx":
		ok_write = _save_minimal_docx(target_path, to_write)
	else:
		enc_used = ProjectModeManager.resolve_write_encoding(safe_name, requested_encoding, prev_enc)
		var w_res: Dictionary = ProjectModeManager.write_text_with_encoding(target_path, to_write, enc_used)
		ok_write = bool(w_res.get("ok", false))
	if not ok_write:
		return {}

	var diff_str: String = ""
	var diff_stats: String = ""
	if baseline_path != "" and ext != "docx":
		var d_info: Dictionary = ProjectModeManager.build_unified_diff(prev_text.replace("\r\n", "\n"), to_write.replace("\r\n", "\n"), final_name)
		diff_str = str(d_info.get("diff", ""))
		diff_stats = str(d_info.get("stats", ""))

	var sz: int = 0
	var fr: FileAccess = FileAccess.open(target_path, FileAccess.READ)
	if fr != null:
		sz = fr.get_length()
		fr.close()
	return {
		"id": _make_id("gen"),
		"name": final_name,
		"rel_path": safe_name if overwrite_in_project else final_name,
		"path": target_path,
		"ext": ext,
		"encoding": enc_used,
		"kind": "office" if ext == "docx" else "text",
		"size_bytes": sz,
		"supported": true,
		"unsupported_reason": "",
		"from_clipboard": false,
		"generated": true,
		"in_project": overwrite_in_project,
		"overwritten": overwritten_flag,
		"source_path": source_path,
		"source_name": source_name,
		"applied_to_source": false,
		"diff": diff_str,
		"diff_stats": diff_stats,
	}

static func strip_heavy_fields_for_history(attachments: Array) -> Array:
	var res: Array = []
	for a_var in attachments:
		if not (a_var is Dictionary):
			continue
		var a: Dictionary = a_var as Dictionary
		var copy: Dictionary = {
			"id": str(a.get("id", "")),
			"name": str(a.get("name", "")),
			"path": str(a.get("path", "")),
			"ext": str(a.get("ext", "")),
			"kind": str(a.get("kind", "unsupported")),
			"mime": str(a.get("mime", "")),
			"size_bytes": int(a.get("size_bytes", 0)),
			"supported": bool(a.get("supported", false)),
			"unsupported_reason": str(a.get("unsupported_reason", "")),
			"from_clipboard": bool(a.get("from_clipboard", false)),
			"generated": bool(a.get("generated", false)),
		}
		res.append(copy)
	return res

static func build_text_attachments_block(attachments: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for a_var in attachments:
		if not (a_var is Dictionary):
			continue
		var a: Dictionary = a_var as Dictionary
		if not bool(a.get("supported", false)):
			continue
		var kind: String = str(a.get("kind", ""))
		if kind == "text" or kind == "office":
			var body: String = str(a.get("text_content", ""))
			if body == "" and str(a.get("path", "")) != "" and FileAccess.file_exists(str(a.get("path", ""))):
				var reinsp: Dictionary = inspect_file(str(a.get("path", "")), "openai", bool(a.get("from_clipboard", false)))
				body = str(reinsp.get("text_content", ""))
			if body != "":
				var fname: String = str(a.get("name", "file"))
				parts.append("[Прикреплённый файл: %s]\n```%s\n%s\n```" % [fname, str(a.get("ext", "")), body])
	return "\n\n".join(parts)

static func collect_binary_parts_for_llm(attachments: Array, protocol_name: String) -> Array:
	var parts: Array = []
	for a_var in attachments:
		if not (a_var is Dictionary):
			continue
		var a: Dictionary = a_var as Dictionary
		if not bool(a.get("supported", false)):
			continue
		var kind: String = str(a.get("kind", ""))
		if kind == "image":
			var b64: String = str(a.get("image_b64", ""))
			var mime: String = str(a.get("image_mime", "image/jpeg"))
			if b64 == "" and str(a.get("path", "")) != "" and FileAccess.file_exists(str(a.get("path", ""))):
				var reinsp: Dictionary = inspect_file(str(a.get("path", "")), protocol_name, bool(a.get("from_clipboard", false)))
				b64 = str(reinsp.get("image_b64", ""))
				mime = str(reinsp.get("image_mime", "image/jpeg"))
			if b64 != "":
				parts.append({"type": "image", "mime": mime, "data": b64, "name": str(a.get("name", "image"))})
		elif kind == "pdf" and protocol_supports_native_pdf(protocol_name):
			var pb64: String = str(a.get("pdf_b64", ""))
			if pb64 == "" and str(a.get("path", "")) != "" and FileAccess.file_exists(str(a.get("path", ""))):
				var reinsp_p: Dictionary = inspect_file(str(a.get("path", "")), protocol_name, bool(a.get("from_clipboard", false)))
				pb64 = str(reinsp_p.get("pdf_b64", ""))
			if pb64 != "":
				parts.append({"type": "pdf", "mime": "application/pdf", "data": pb64, "name": str(a.get("name", "document.pdf"))})
	return parts

static func has_any_supported_attachment(attachments: Array) -> bool:
	for a_var in attachments:
		if a_var is Dictionary and bool((a_var as Dictionary).get("supported", false)):
			return true
	return false

static func is_image_attachment(att_or_path: Variant) -> bool:
	if att_or_path is Dictionary:
		var d: Dictionary = att_or_path as Dictionary
		if str(d.get("kind", "")).to_lower() == "image":
			return true
		var ext_d: String = str(d.get("ext", "")).to_lower()
		if ext_d == "":
			ext_d = str(d.get("path", d.get("name", ""))).get_extension().to_lower()
		return ext_d in IMAGE_EXTS
	var p: String = str(att_or_path).strip_edges()
	if p == "":
		return false
	return p.get_extension().to_lower() in IMAGE_EXTS

static func load_model_preview_image(att: Dictionary) -> Dictionary:
	var path: String = str(att.get("path", "")).strip_edges()
	var fname: String = str(att.get("name", "")).strip_edges()
	if fname == "" and path != "":
		fname = path.get_file()
	if fname == "":
		fname = "image"
	var ext: String = str(att.get("ext", "")).to_lower()
	if ext == "" and path != "":
		ext = path.get_extension().to_lower()
	var orig_bytes: int = int(att.get("size_bytes", 0))
	var orig_w: int = 0
	var orig_h: int = 0
	var b64: String = str(att.get("image_b64", ""))
	var mime: String = str(att.get("image_mime", att.get("mime", "image/jpeg")))

	# Если известен путь к исходнику — читаем исходные размеры/размер файла для точной подписи о сжатии
	var orig_img: Image = null
	if path != "" and FileAccess.file_exists(path):
		var raw: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if not raw.is_empty():
			if orig_bytes <= 0:
				orig_bytes = raw.size()
			orig_img = _load_image_from_bytes_or_path(path, ext, raw)
			if orig_img != null and not orig_img.is_empty():
				orig_w = orig_img.get_width()
				orig_h = orig_img.get_height()

	# Если готовых закодированных байтов в памяти нет — прогоняем через ТОТ ЖЕ пайплайн, что уходит в LLM
	var model_bytes_arr: PackedByteArray = PackedByteArray()
	if b64 != "":
		model_bytes_arr = Marshalls.base64_to_raw(b64)
	elif orig_img != null and not orig_img.is_empty():
		var enc: Dictionary = _encode_image_for_llm(orig_img)
		b64 = str(enc.get("b64", ""))
		mime = str(enc.get("mime", "image/jpeg"))
		if b64 != "":
			model_bytes_arr = Marshalls.base64_to_raw(b64)
	else:
		if path == "":
			return {"ok": false, "error": "Изображение недоступно для просмотра."}
		return {"ok": false, "error": "Файл изображения не найден на устройстве (возможно, перемещён или удалён): " + fname}

	if model_bytes_arr.is_empty():
		return {"ok": false, "error": "Не удалось декодировать изображение для просмотра."}

	var view_img: Image = Image.new()
	var err: int = ERR_CANT_OPEN
	if mime == "image/png":
		err = view_img.load_png_from_buffer(model_bytes_arr)
	elif mime == "image/jpeg" or mime == "image/jpg":
		err = view_img.load_jpg_from_buffer(model_bytes_arr)
	elif mime == "image/webp":
		err = view_img.load_webp_from_buffer(model_bytes_arr)
	if err != OK or view_img.is_empty():
		err = view_img.load_jpg_from_buffer(model_bytes_arr)
	if err != OK or view_img.is_empty():
		err = view_img.load_png_from_buffer(model_bytes_arr)
	if err != OK or view_img.is_empty():
		return {"ok": false, "error": "Ошибка декодирования изображения модели."}

	var model_w: int = view_img.get_width()
	var model_h: int = view_img.get_height()
	var model_bytes: int = model_bytes_arr.size()
	var resized: bool = (orig_w > 0 and orig_h > 0) and (model_w != orig_w or model_h != orig_h)
	var reencoded: bool = resized or (orig_bytes > 0 and absi(orig_bytes - model_bytes) > 1024) or (ext != "" and ((ext != "jpg" and ext != "jpeg" and mime == "image/jpeg") or (ext != "png" and mime == "image/png")))
	var tex: ImageTexture = ImageTexture.create_from_image(view_img)
	return {
		"ok": true,
		"texture": tex,
		"orig_w": orig_w,
		"orig_h": orig_h,
		"model_w": model_w,
		"model_h": model_h,
		"orig_bytes": orig_bytes,
		"model_bytes": model_bytes,
		"mime": mime,
		"resized": resized,
		"compressed": reencoded,
		"name": fname,
		"path": path
	}

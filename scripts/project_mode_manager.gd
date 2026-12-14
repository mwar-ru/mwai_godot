class_name ProjectModeManager
extends RefCounted

const CONFIG_PATH: String = "user://project_mode.json"
const PROJECT_META_DIR: String = ".mwai_project"
const PROJECT_CONTEXT_FILE: String = "chat_context.json"
const MAX_RECENT_PROJECTS: int = 15
const MAX_READ_BYTES: int = 262144
const MAX_AGENTS_TOTAL_CHARS: int = 22000
const MAX_AGENTS_COMPACT_CHARS: int = 8000
const IGNORED_DIRS: Array[String] = [
	".git", ".mwai_project", "node_modules", ".godot", ".venv", "venv",
	"__pycache__", "dist", "build", ".next", ".nuxt", "target", ".idea"
]
const PROJECT_TOOLS: Array[String] = [
	"project_list_files",
	"project_read_file",
	"project_write_file",
	"project_edit_file",
	"project_delete_file",
	"project_search_text"
]

var is_active: bool = false
var active_project_dir: String = ""
var last_project_dir: String = ""
var recent_projects: Array[String] = []
var loaded_agents_files: Array[String] = []

func _init() -> void:
	load_config()

static func get_default_project_dir() -> String:
	var docs: String = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).strip_edges()
	if docs == "":
		docs = OS.get_user_data_dir()
	return normalize_dir_path(docs.path_join("Проект по умолчанию"))

static func normalize_dir_path(raw_path: String) -> String:
	var p: String = raw_path.strip_edges().replace("\\", "/")
	while p.length() > 1 and p.ends_with("/"):
		if p.length() == 3 and p[1] == ":":
			break
		p = p.substr(0, p.length() - 1)
	return p

static func _canonicalize_path(raw_path: String) -> String:
	var p: String = raw_path.strip_edges().replace("\\", "/")
	if p == "":
		return ""
	var prefix: String = ""
	var rest: String = p
	if p.length() >= 2 and p[1] == ":":
		prefix = p.substr(0, 2)
		rest = p.substr(2)
		if rest.begins_with("/"):
			prefix += "/"
			rest = rest.substr(1)
	elif p.begins_with("//"):
		prefix = "//"
		rest = p.substr(2)
	elif p.begins_with("/"):
		prefix = "/"
		rest = p.substr(1)
	var stack: Array[String] = []
	for seg in rest.split("/", false):
		if seg == "" or seg == ".":
			continue
		if seg == "..":
			if not stack.is_empty():
				stack.pop_back()
			else:
				return ""
		else:
			stack.append(seg)
	var joined: String = "/".join(stack)
	if prefix == "":
		return joined
	if prefix.ends_with("/"):
		return prefix + joined
	return prefix + ("/" + joined if joined != "" else "")

static func _path_is_inside_root(canon_target: String, canon_root: String) -> bool:
	if canon_target == "" or canon_root == "":
		return false
	var is_win: bool = OS.get_name() == "Windows"
	var t_cmp: String = canon_target.to_lower() if is_win else canon_target
	var r_cmp: String = canon_root.to_lower() if is_win else canon_root
	if t_cmp == r_cmp:
		return true
	var r_pref: String = r_cmp if r_cmp.ends_with("/") else (r_cmp + "/")
	return t_cmp.begins_with(r_pref)

func get_active_project_name() -> String:
	if active_project_dir == "":
		return ""
	var norm: String = normalize_dir_path(active_project_dir)
	var parts: PackedStringArray = norm.split("/", false)
	if parts.size() > 0:
		return parts[parts.size() - 1]
	return norm

func get_target_default_or_last_dir() -> String:
	if last_project_dir.strip_edges() != "":
		return normalize_dir_path(last_project_dir)
	return get_default_project_dir()

func ensure_project_dir_exists(dir_path: String) -> Dictionary:
	var norm: String = normalize_dir_path(dir_path)
	if norm == "":
		return {"ok": false, "error": "Укажите путь к папке проекта."}
	if not DirAccess.dir_exists_absolute(norm):
		var err: int = DirAccess.make_dir_recursive_absolute(norm)
		if err != OK:
			return {"ok": false, "error": "Не удалось создать папку проекта: %s (код %d)" % [norm, err]}
	return {"ok": true, "path": norm}

func activate_project(dir_path: String) -> Dictionary:
	var ens: Dictionary = ensure_project_dir_exists(dir_path)
	if not bool(ens.get("ok", false)):
		return ens
	var norm: String = str(ens["path"])
	active_project_dir = norm
	last_project_dir = norm
	is_active = true
	_add_recent_project(norm)
	save_config()
	refresh_agents_docs_index()
	return {"ok": true, "path": norm, "name": get_active_project_name()}

func deactivate_project() -> void:
	is_active = false
	loaded_agents_files.clear()
	save_config()

func _add_recent_project(dir_path: String) -> void:
	var norm: String = normalize_dir_path(dir_path)
	if norm == "":
		return
	var is_win: bool = OS.get_name() == "Windows"
	var cmp_new: String = norm.to_lower() if is_win else norm
	for i in range(recent_projects.size() - 1, -1, -1):
		var cmp_ex: String = recent_projects[i].to_lower() if is_win else recent_projects[i]
		if cmp_ex == cmp_new:
			recent_projects.remove_at(i)
	recent_projects.insert(0, norm)
	while recent_projects.size() > MAX_RECENT_PROJECTS:
		recent_projects.pop_back()

func remove_recent_project(dir_path: String) -> void:
	var norm: String = normalize_dir_path(dir_path)
	var is_win: bool = OS.get_name() == "Windows"
	var cmp_rm: String = norm.to_lower() if is_win else norm
	for i in range(recent_projects.size() - 1, -1, -1):
		var cmp_ex: String = recent_projects[i].to_lower() if is_win else recent_projects[i]
		if cmp_ex == cmp_rm:
			recent_projects.remove_at(i)
	if (last_project_dir.to_lower() if is_win else last_project_dir) == cmp_rm:
		last_project_dir = recent_projects[0] if not recent_projects.is_empty() else ""
	save_config()

func save_config() -> void:
	var data: Dictionary = {
		"last_project_dir": last_project_dir,
		"recent_projects": recent_projects
	}
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()

func load_config() -> void:
	recent_projects.clear()
	last_project_dir = ""
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var pd: Dictionary = parsed as Dictionary
		last_project_dir = normalize_dir_path(str(pd.get("last_project_dir", "")))
		var rec_v: Variant = pd.get("recent_projects", [])
		if rec_v is Array:
			for item in (rec_v as Array):
				var s: String = normalize_dir_path(str(item))
				if s != "" and not recent_projects.has(s):
					recent_projects.append(s)

# ==============================================================================
# ХРАНЕНИЕ КОНТЕКСТА ЧАТА ПРОЕКТА ВНУТРИ ПАПКИ ПРОЕКТА (.mwai_project/chat_context.json)
# ==============================================================================

static func get_project_context_file_path(dir_path: String) -> String:
	var norm: String = normalize_dir_path(dir_path)
	if norm == "":
		return ""
	return norm.path_join(PROJECT_META_DIR).path_join(PROJECT_CONTEXT_FILE)

static func has_saved_project_context(dir_path: String) -> bool:
	var cp: String = get_project_context_file_path(dir_path)
	return cp != "" and FileAccess.file_exists(cp)

static func has_agents_md(dir_path: String) -> bool:
	var norm: String = normalize_dir_path(dir_path)
	if norm == "":
		return false
	for cand in ["AGENTS.md", "agents.md", "CLAUDE.md"]:
		if FileAccess.file_exists(norm.path_join(cand)):
			return true
	return false

func save_project_context(chat_log: Array, chat_tokens: int, chat_context_tokens: int) -> bool:
	if not is_active or active_project_dir == "":
		return false
	var meta_dir: String = active_project_dir.path_join(PROJECT_META_DIR)
	if not DirAccess.dir_exists_absolute(meta_dir):
		var derr: int = DirAccess.make_dir_recursive_absolute(meta_dir)
		if derr != OK:
			return false
	var ctx_path: String = meta_dir.path_join(PROJECT_CONTEXT_FILE)
	var payload: Dictionary = {
		"version": 1,
		"project_dir": active_project_dir,
		"saved_at": Time.get_datetime_string_from_system(),
		"chat_story_log": chat_log,
		"chat_tokens": chat_tokens,
		"chat_context_tokens": chat_context_tokens
	}
	var f: FileAccess = FileAccess.open(ctx_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	return true

func load_project_context(dir_path: String) -> Dictionary:
	var ctx_path: String = get_project_context_file_path(dir_path)
	if ctx_path == "" or not FileAccess.file_exists(ctx_path):
		return {}
	var f: FileAccess = FileAccess.open(ctx_path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}

# ==============================================================================
# ПЕСОЧНИЦА ПУТЕЙ СТРОГО ВНУТРИ ПАПКИ ПРОЕКТА
# ==============================================================================

func resolve_safe_path(raw_input: String, allow_root: bool = false, allow_meta_write: bool = false) -> Dictionary:
	if not is_active or active_project_dir == "":
		return {"ok": false, "error": "Режим «Ведение проекта» не активен."}
	var root_canon: String = _canonicalize_path(active_project_dir)
	if root_canon == "":
		return {"ok": false, "error": "Некорректная корневая папка проекта."}
	var cleaned: String = raw_input.strip_edges().replace("\\", "/")
	if cleaned == "" or cleaned == "." or cleaned == "./":
		if allow_root:
			return {"ok": true, "abs_path": root_canon, "rel_path": "."}
		return {"ok": false, "error": "Укажите относительный путь к файлу внутри проекта."}
	var is_abs: bool = cleaned.begins_with("/") or (cleaned.length() >= 2 and cleaned[1] == ":")
	var combined: String = cleaned if is_abs else (root_canon.trim_suffix("/") + "/" + cleaned)
	var target_canon: String = _canonicalize_path(combined)
	if target_canon == "" or not _path_is_inside_root(target_canon, root_canon):
		return {"ok": false, "error": "Доступ запрещён: путь «%s» выходит за пределы папки проекта." % raw_input}
	var rel: String = ""
	if target_canon.length() > root_canon.length():
		rel = target_canon.substr(root_canon.length()).trim_prefix("/")
	if rel == "":
		if allow_root:
			return {"ok": true, "abs_path": root_canon, "rel_path": "."}
		return {"ok": false, "error": "Нельзя выполнять файловую операцию над корневой папкой проекта."}
	var first_seg: String = rel.split("/", false)[0].to_lower()
	if not allow_meta_write and (first_seg == PROJECT_META_DIR.to_lower() or first_seg == ".git"):
		return {"ok": false, "error": "Доступ к служебной папке «%s» запрещён." % first_seg}
	return {"ok": true, "abs_path": target_canon, "rel_path": rel}

# ==============================================================================
# АВТОЧТЕНИЕ AGENTS.md И ССЫЛАЮЩИХСЯ .md ФАЙЛОВ
# ==============================================================================

func _read_text_file_safe(abs_path: String, max_chars: int = 16000) -> String:
	if not FileAccess.file_exists(abs_path):
		return ""
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return ""
	var sz: int = f.get_length()
	if sz > MAX_READ_BYTES:
		var buf: PackedByteArray = f.get_buffer(MAX_READ_BYTES)
		f.close()
		var s_big: String = buf.get_string_from_utf8()
		return s_big.substr(0, mini(s_big.length(), max_chars)) + "\n...[файл обрезан по лимиту]"
	var txt: String = f.get_as_text()
	f.close()
	if txt.length() > max_chars:
		return txt.substr(0, max_chars) + "\n...[файл обрезан по лимиту]"
	return txt

func _extract_referenced_md_paths(md_content: String) -> Array[String]:
	var out: Array[String] = []
	var rx_link: RegEx = RegEx.new()
	rx_link.compile("\\]\\(([^)\\s#]+\\.md)(?:#[^)]*)?\\)")
	for m in rx_link.search_all(md_content):
		var ref_p: String = m.get_string(1).strip_edges().trim_prefix("./")
		if ref_p != "" and not ref_p.begins_with("http://") and not ref_p.begins_with("https://") and not out.has(ref_p):
			out.append(ref_p)
	var rx_code: RegEx = RegEx.new()
	rx_code.compile("`([A-Za-z0-9_./-]+\\.md)`")
	for m2 in rx_code.search_all(md_content):
		var ref_c: String = m2.get_string(1).strip_edges().trim_prefix("./")
		if ref_c != "" and not ref_c.begins_with("http") and not out.has(ref_c):
			out.append(ref_c)
	return out

func refresh_agents_docs_index() -> Array[String]:
	loaded_agents_files.clear()
	if not is_active or active_project_dir == "":
		return loaded_agents_files
	var root_md: String = ""
	for cand in ["AGENTS.md", "agents.md", "CLAUDE.md"]:
		var r: Dictionary = resolve_safe_path(cand)
		if bool(r.get("ok", false)) and FileAccess.file_exists(str(r["abs_path"])):
			root_md = str(r["rel_path"])
			break
	if root_md == "":
		return loaded_agents_files
	loaded_agents_files.append(root_md)
	var root_res: Dictionary = resolve_safe_path(root_md)
	var root_txt: String = _read_text_file_safe(str(root_res["abs_path"]), 16000)
	for ref_p in _extract_referenced_md_paths(root_txt):
		if loaded_agents_files.size() >= 7:
			break
		var rr: Dictionary = resolve_safe_path(ref_p)
		if bool(rr.get("ok", false)) and FileAccess.file_exists(str(rr["abs_path"])):
			var rel_r: String = str(rr["rel_path"])
			if not loaded_agents_files.has(rel_r):
				loaded_agents_files.append(rel_r)
	return loaded_agents_files

func _collect_directory_tree(abs_dir: String, rel_prefix: String, depth: int, max_depth: int, out_lines: Array[String], max_entries: int) -> void:
	if depth > max_depth or out_lines.size() >= max_entries:
		return
	var da: DirAccess = DirAccess.open(abs_dir)
	if da == null:
		return
	var dirs: Array[String] = []
	var files: Array[String] = []
	da.list_dir_begin()
	var nm: String = da.get_next()
	while nm != "":
		if nm != "." and nm != "..":
			if da.current_is_dir():
				if not IGNORED_DIRS.has(nm):
					dirs.append(nm)
			else:
				files.append(nm)
		nm = da.get_next()
	da.list_dir_end()
	dirs.sort()
	files.sort()
	for d in dirs:
		if out_lines.size() >= max_entries:
			return
		var sub_rel: String = (rel_prefix + "/" + d) if rel_prefix != "" else d
		out_lines.append(sub_rel + "/")
		if depth < max_depth:
			_collect_directory_tree(abs_dir.path_join(d), sub_rel, depth + 1, max_depth, out_lines, max_entries)
	for fn in files:
		if out_lines.size() >= max_entries:
			return
		var f_rel: String = (rel_prefix + "/" + fn) if rel_prefix != "" else fn
		out_lines.append(f_rel)

func build_project_system_prompt(compact: bool = false) -> String:
	if not is_active or active_project_dir == "":
		return ""
	var budget: int = MAX_AGENTS_COMPACT_CHARS if compact else MAX_AGENTS_TOTAL_CHARS
	var lines: Array[String] = []
	lines.append("=== РЕЖИМ «ВЕДЕНИЕ ПРОЕКТА» (АВТОНОМНЫЙ ФАЙЛОВЫЙ АГЕНТ) ===")
	lines.append("Рабочая папка проекта: %s" % get_active_project_name())
	lines.append("Правила безопасности и работы:")
	lines.append("1. Все файловые операции выполняются АВТОНОМНО без подтверждения пользователя и СТРОГО внутри папки проекта (выход за пределы корневой папки технически заблокирован).")
	lines.append("2. Перед изменением существующего файла сначала прочитай его через project_read_file, затем используй project_edit_file (точечная замена) или project_write_file (создание/полная перезапись).")
	lines.append("3. Для вызова инструментов проекта используй ТОЧНО этот формат блока:")
	lines.append("<mcp_call>{\"server\":\"project\",\"tool\":\"project_read_file\",\"arguments\":{\"path\":\"README.md\"}}</mcp_call>")
	lines.append("(Также поддерживаются блоки ```mcp_call ... ```.)")
	lines.append("Доступные инструменты проекта (server: \"project\"):")
	lines.append("- project_list_files: {\"path\": \"\", \"max_depth\": 3} — список файлов и папок в проекте")
	lines.append("- project_read_file: {\"path\": \"dir/file.ext\", \"start_line\": 1, \"end_line\": 250} — чтение файла с номерами строк")
	lines.append("- project_write_file: {\"path\": \"dir/file.ext\", \"content\": \"...\"} — создать или полностью перезаписать файл (папки создаются автоматически)")
	lines.append("- project_edit_file: {\"path\": \"dir/file.ext\", \"old_text\": \"точный фрагмент\", \"new_text\": \"новый фрагмент\", \"replace_all\": false} — точечное редактирование файла")
	lines.append("- project_delete_file: {\"path\": \"dir/file.ext\"} — удалить файл или пустую папку внутри проекта")
	lines.append("- project_search_text: {\"query\": \"текст\", \"path\": \"\", \"max_results\": 40} — поиск подстроки по файлам проекта")

	var tree_lines: Array[String] = []
	_collect_directory_tree(active_project_dir, "", 1, 2, tree_lines, 40)
	if tree_lines.is_empty():
		lines.append("\nТекущее содержимое папки проекта: (папка пока пуста)")
	else:
		lines.append("\nСтруктура корня проекта:\n" + "\n".join(tree_lines))

	var docs: Array[String] = refresh_agents_docs_index()
	if not docs.is_empty():
		var used_chars: int = 0
		lines.append("\n=== ИНСТРУКЦИИ ПРОЕКТА (AGENTS.md И СВЯЗАННЫЕ .md) ===")
		lines.append("Строго соблюдай указания из этих документов проекта:")
		for rel_doc in docs:
			if used_chars >= budget:
				break
			var r_doc: Dictionary = resolve_safe_path(rel_doc)
			if not bool(r_doc.get("ok", false)):
				continue
			var rem: int = maxi(500, budget - used_chars)
			var content: String = _read_text_file_safe(str(r_doc["abs_path"]), rem)
			if content.strip_edges() != "":
				lines.append("\n--- Файл: %s ---\n%s" % [rel_doc, content])
				used_chars += content.length()
	return "\n".join(lines)

# ==============================================================================
# ВЫПОЛНЕНИЕ ИНСТРУМЕНТОВ ПРОЕКТА
# ==============================================================================

static func is_project_tool(tool_name: String) -> bool:
	return PROJECT_TOOLS.has(tool_name.strip_edges())

func execute_tool(tool_name: String, args: Dictionary) -> Dictionary:
	var t_name: String = tool_name.strip_edges()
	match t_name:
		"project_list_files":
			return _tool_list_files(args)
		"project_read_file":
			return _tool_read_file(args)
		"project_write_file":
			return _tool_write_file(args)
		"project_edit_file":
			return _tool_edit_file(args)
		"project_delete_file":
			return _tool_delete_file(args)
		"project_search_text":
			return _tool_search_text(args)
		_:
			return {"ok": false, "error": "Неизвестный инструмент проекта: " + t_name}

func _tool_list_files(args: Dictionary) -> Dictionary:
	var sub_p: String = str(args.get("path", "")).strip_edges()
	var max_d: int = clampi(int(args.get("max_depth", 3)), 1, 6)
	var res: Dictionary = resolve_safe_path(sub_p, true, false)
	if not bool(res.get("ok", false)):
		return res
	var abs_p: String = str(res["abs_path"])
	if not DirAccess.dir_exists_absolute(abs_p):
		return {"ok": false, "error": "Папка не найдена: " + str(res["rel_path"])}
	var out: Array[String] = []
	var rel_base: String = "" if str(res["rel_path"]) == "." else str(res["rel_path"])
	_collect_directory_tree(abs_p, rel_base, 1, max_d, out, 250)
	if out.is_empty():
		return {"ok": true, "output": "Папка «%s» пуста." % str(res["rel_path"])}
	var suffix: String = "\n...(показаны первые 250 записей)" if out.size() >= 250 else ""
	return {"ok": true, "output": "Файлы в «%s» (%d):\n%s%s" % [str(res["rel_path"]), out.size(), "\n".join(out), suffix]}

func _tool_read_file(args: Dictionary) -> Dictionary:
	var raw_p: String = str(args.get("path", "")).strip_edges()
	var res: Dictionary = resolve_safe_path(raw_p, false, false)
	if not bool(res.get("ok", false)):
		return res
	var abs_p: String = str(res["abs_path"])
	var rel_p: String = str(res["rel_path"])
	if not FileAccess.file_exists(abs_p):
		return {"ok": false, "error": "Файл не найден: " + rel_p}
	var txt: String = _read_text_file_safe(abs_p, 64000)
	var all_lines: PackedStringArray = txt.split("\n")
	var total_l: int = all_lines.size()
	var start_l: int = maxi(1, int(args.get("start_line", 1)))
	var end_l: int = int(args.get("end_line", 0))
	if end_l <= 0:
		end_l = mini(total_l, start_l + 299)
	else:
		end_l = mini(total_l, maxi(start_l, end_l))
	var out_l: Array[String] = []
	for li in range(start_l - 1, end_l):
		out_l.append("%d: %s" % [li + 1, all_lines[li]])
	var header: String = "Файл %s (строки %d–%d из %d):" % [rel_p, start_l, end_l, total_l]
	return {"ok": true, "output": header + "\n" + "\n".join(out_l)}

func _tool_write_file(args: Dictionary) -> Dictionary:
	var raw_p: String = str(args.get("path", "")).strip_edges()
	var content: String = str(args.get("content", ""))
	var res: Dictionary = resolve_safe_path(raw_p, false, false)
	if not bool(res.get("ok", false)):
		return res
	var abs_p: String = str(res["abs_path"])
	var rel_p: String = str(res["rel_path"])
	var parent_dir: String = abs_p.get_base_dir()
	if parent_dir != "" and not DirAccess.dir_exists_absolute(parent_dir):
		var mk_err: int = DirAccess.make_dir_recursive_absolute(parent_dir)
		if mk_err != OK:
			return {"ok": false, "error": "Не удалось создать родительскую папку для %s (код %d)" % [rel_p, mk_err]}
	var existed: bool = FileAccess.file_exists(abs_p)
	var f: FileAccess = FileAccess.open(abs_p, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Не удалось открыть файл на запись: " + rel_p}
	f.store_string(content)
	f.close()
	if rel_p.to_lower().ends_with(".md"):
		refresh_agents_docs_index()
	var line_cnt: int = content.split("\n").size()
	var action_word: String = "Перезаписан" if existed else "Создан"
	return {"ok": true, "output": "%s файл %s (%d строк, %d байт)." % [action_word, rel_p, line_cnt, content.to_utf8_buffer().size()]}

func _tool_edit_file(args: Dictionary) -> Dictionary:
	var raw_p: String = str(args.get("path", "")).strip_edges()
	var old_text: String = str(args.get("old_text", ""))
	var new_text: String = str(args.get("new_text", ""))
	var replace_all: bool = bool(args.get("replace_all", false))
	if old_text == "":
		return {"ok": false, "error": "Параметр old_text не может быть пустым."}
	var res: Dictionary = resolve_safe_path(raw_p, false, false)
	if not bool(res.get("ok", false)):
		return res
	var abs_p: String = str(res["abs_path"])
	var rel_p: String = str(res["rel_path"])
	if not FileAccess.file_exists(abs_p):
		return {"ok": false, "error": "Файл не найден: " + rel_p}
	var f_r: FileAccess = FileAccess.open(abs_p, FileAccess.READ)
	if f_r == null:
		return {"ok": false, "error": "Не удалось прочитать файл: " + rel_p}
	var orig: String = f_r.get_as_text()
	f_r.close()
	var idx: int = orig.find(old_text)
	if idx == -1:
		return {"ok": false, "error": "Фрагмент old_text не найден в %s. Сначала прочитайте актуальное содержимое через project_read_file." % rel_p}
	var updated: String = ""
	var count_rep: int = 0
	if replace_all:
		count_rep = orig.count(old_text)
		updated = orig.replace(old_text, new_text)
	else:
		count_rep = 1
		updated = orig.substr(0, idx) + new_text + orig.substr(idx + old_text.length())
	var f_w: FileAccess = FileAccess.open(abs_p, FileAccess.WRITE)
	if f_w == null:
		return {"ok": false, "error": "Не удалось сохранить изменения в файл: " + rel_p}
	f_w.store_string(updated)
	f_w.close()
	if rel_p.to_lower().ends_with(".md"):
		refresh_agents_docs_index()
	return {"ok": true, "output": "Файл %s обновлён (выполнено замен: %d)." % [rel_p, count_rep]}

func _tool_delete_file(args: Dictionary) -> Dictionary:
	var raw_p: String = str(args.get("path", "")).strip_edges()
	var res: Dictionary = resolve_safe_path(raw_p, false, false)
	if not bool(res.get("ok", false)):
		return res
	var abs_p: String = str(res["abs_path"])
	var rel_p: String = str(res["rel_path"])
	if not FileAccess.file_exists(abs_p) and not DirAccess.dir_exists_absolute(abs_p):
		return {"ok": false, "error": "Файл или папка не найдены: " + rel_p}
	var err: int = DirAccess.remove_absolute(abs_p)
	if err != OK:
		return {"ok": false, "error": "Не удалось удалить %s (возможно, папка не пуста; код %d)." % [rel_p, err]}
	return {"ok": true, "output": "Удалено: " + rel_p}

func _tool_search_text(args: Dictionary) -> Dictionary:
	var query: String = str(args.get("query", "")).strip_edges()
	if query == "":
		return {"ok": false, "error": "Укажите строку поиска query."}
	var sub_p: String = str(args.get("path", "")).strip_edges()
	var max_res: int = clampi(int(args.get("max_results", 40)), 1, 100)
	var res: Dictionary = resolve_safe_path(sub_p, true, false)
	if not bool(res.get("ok", false)):
		return res
	var abs_p: String = str(res["abs_path"])
	var rel_base: String = "" if str(res["rel_path"]) == "." else str(res["rel_path"])
	var all_entries: Array[String] = []
	_collect_directory_tree(abs_p, rel_base, 1, 5, all_entries, 400)
	var q_low: String = query.to_lower()
	var hits: Array[String] = []
	for entry in all_entries:
		if hits.size() >= max_res:
			break
		if entry.ends_with("/"):
			continue
		var er: Dictionary = resolve_safe_path(entry, false, false)
		if not bool(er.get("ok", false)):
			continue
		var fa_p: String = str(er["abs_path"])
		var f: FileAccess = FileAccess.open(fa_p, FileAccess.READ)
		if f == null:
			continue
		if f.get_length() > MAX_READ_BYTES:
			f.close()
			continue
		var raw_bytes: PackedByteArray = f.get_buffer(f.get_length())
		f.close()
		# Пропускаем бинарные файлы (наличие нулевого байта в начале)
		var is_bin: bool = false
		var check_n: int = mini(raw_bytes.size(), 512)
		for bi in range(check_n):
			if raw_bytes[bi] == 0:
				is_bin = true
				break
		if is_bin:
			continue
		var txt: String = raw_bytes.get_string_from_utf8()
		var flines: PackedStringArray = txt.split("\n")
		for li in range(flines.size()):
			if hits.size() >= max_res:
				break
			if flines[li].to_lower().contains(q_low):
				var snippet: String = flines[li].strip_edges()
				if snippet.length() > 140:
					snippet = snippet.substr(0, 140) + "..."
				hits.append("%s:%d: %s" % [entry, li + 1, snippet])
	if hits.is_empty():
		return {"ok": true, "output": "Совпадений по запросу «%s» не найдено." % query}
	return {"ok": true, "output": "Найдено совпадений (%d):\n%s" % [hits.size(), "\n".join(hits)]}

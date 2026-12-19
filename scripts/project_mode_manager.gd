class_name ProjectModeManager
extends RefCounted

const CONFIG_PATH: String = "user://project_mode.json"
const PROJECT_META_DIR: String = ".mwai_project"
const PREVIEW_DIR_NAME: String = ".mwai_preview"
const PREVIEW_ENTRY_FILE: String = ".mwai_preview/index.html"
const DEFAULT_CONTEXTS_DIR_NAME: String = ".mwai_project_default"
const PROJECT_CONTEXT_FILE: String = "chat_context.json"
const REGISTRY_FILE: String = "registry.json"
const MAX_RECENT_PROJECTS: int = 20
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
	"project_search_text",
	"project_get_standard_agents_template",
	"project_inspect_image",
	"project_generate_icon"
]

const AGENT_MODES: Array[String] = ["auto", "plan", "build"]

static var _contexts_root_override: String = ""

var is_active: bool = false
var was_active_on_exit: bool = false
var html_preview_mode: bool = false
var agent_mode: String = "auto"
var active_project_dir: String = ""
var last_project_dir: String = ""
var contexts_root_dir: String = ""
var recent_projects: Array[String] = []
var loaded_agents_files: Array[String] = []
var reference_attachments: Array[Dictionary] = []
var git_manager: GitGithubManager = null

func _init() -> void:
	load_config()

func set_git_manager(gm: GitGithubManager) -> void:
	git_manager = gm

func set_html_preview_mode(enabled: bool) -> void:
	html_preview_mode = enabled
	save_config()
	if html_preview_mode and is_active and active_project_dir != "":
		ensure_preview_in_gitignore()

func get_html_preview_dir() -> String:
	if active_project_dir == "":
		return ""
	return active_project_dir.path_join(PREVIEW_DIR_NAME)

func has_html_preview() -> bool:
	if not is_active or active_project_dir == "":
		return false
	return FileAccess.file_exists(active_project_dir.path_join(PREVIEW_ENTRY_FILE))

func ensure_preview_in_gitignore() -> bool:
	if active_project_dir == "" or not DirAccess.dir_exists_absolute(active_project_dir):
		return false
	var gi_path: String = active_project_dir.path_join(".gitignore")
	var existing: String = ""
	var existed: bool = FileAccess.file_exists(gi_path)
	if existed:
		existing = _read_text_file_safe(gi_path, 65536)
		var norm_lines: PackedStringArray = existing.replace("\r\n", "\n").split("\n")
		for ln in norm_lines:
			var t: String = ln.strip_edges()
			if t == ".mwai_preview" or t == ".mwai_preview/" or t == "/.mwai_preview" or t == "/.mwai_preview/":
				return true
	var use_crlf: bool = existing.contains("\r\n")
	var nl: String = "\r\n" if use_crlf else "\n"
	var entry: String = "# Local AI HTML demo preview" + nl + ".mwai_preview/" + nl
	var updated: String = ""
	if existing.strip_edges() == "":
		updated = entry
	else:
		updated = existing
		if not updated.ends_with("\n"):
			updated += nl
		updated += nl + entry
	var f: FileAccess = FileAccess.open(gi_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(updated)
	f.close()
	return true

func build_html_preview_create_prompt() -> String:
	return """Создай или обнови интерактивный HTML-макет (демо-прототип) текущего проекта в папке `.mwai_preview/` (главный файл: `.mwai_preview/index.html`).

ТРЕБОВАНИЯ К HTML-МАКЕТУ:
1. Сначала кратко изучи структуру и ключевые файлы проекта (`project_list_files` / `project_read_file`), чтобы макет точно отражал реальную логику, экраны, кнопки, цвета и тексты текущего приложения.
2. Сделай макет полностью интерактивным и самодостаточным (чистый HTML/CSS/JS без внешних CDN, чтобы работал офлайн). Реальные ассеты проекта (например иконку) можно подключать по пути `/__project/путь_к_файлу` (например `/__project/assets/icon/app_icon.png`).
3. Папка `.mwai_preview/` автоматически добавляется в `.gitignore` — не коммить её в Git.
4. После создания `.mwai_preview/index.html` сообщи кратко, что реализовано в демо, чтобы пользователь мог сразу открыть его кнопкой «🌐 Демо»."""

func sync_reference_attachments_from_log(chat_log: Array, current_atts: Array = []) -> void:
	reference_attachments.clear()
	var seen: Dictionary = {}
	var img_exts: Array[String] = ["png", "jpg", "jpeg", "webp", "bmp", "svg", "tga"]
	var collect_from: Callable = func(arr: Array):
		for a_v in arr:
			if not (a_v is Dictionary):
				continue
			var a: Dictionary = a_v as Dictionary
			var p: String = str(a.get("path", "")).strip_edges().replace("\\", "/")
			if p == "" or not FileAccess.file_exists(p):
				continue
			var ext: String = p.get_extension().to_lower()
			if not (ext in img_exts):
				continue
			var k: String = p.to_lower() if OS.get_name() == "Windows" else p
			if seen.has(k):
				continue
			seen[k] = true
			var nm: String = str(a.get("name", p.get_file())).strip_edges()
			if nm == "":
				nm = p.get_file()
			reference_attachments.append({"name": nm, "path": p, "ext": ext})
	collect_from.call(current_atts)
	for i in range(chat_log.size() - 1, -1, -1):
		if reference_attachments.size() >= 16:
			break
		var e_v: Variant = chat_log[i]
		if not (e_v is Dictionary):
			continue
		var e: Dictionary = e_v as Dictionary
		var atts_v: Variant = e.get("attachments", [])
		if atts_v is Array:
			collect_from.call(atts_v as Array)

static func get_default_contexts_root_dir() -> String:
	var dl: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).strip_edges()
	if dl == "":
		dl = OS.get_user_data_dir()
	return normalize_dir_path(dl.path_join("mwai_playground").path_join(DEFAULT_CONTEXTS_DIR_NAME))

static func get_contexts_root_dir() -> String:
	if _contexts_root_override.strip_edges() != "":
		return normalize_dir_path(_contexts_root_override)
	return get_default_contexts_root_dir()

func get_custom_contexts_root_dir() -> String:
	return contexts_root_dir

func set_contexts_root_dir(raw_dir: String) -> Dictionary:
	var norm: String = normalize_dir_path(raw_dir)
	var def_dir: String = get_default_contexts_root_dir()
	var is_win: bool = OS.get_name() == "Windows"
	var target_dir: String = def_dir if norm == "" else norm
	if not DirAccess.dir_exists_absolute(target_dir):
		var err: int = DirAccess.make_dir_recursive_absolute(target_dir)
		if err != OK:
			return {"ok": false, "error": "Не удалось создать папку контекстов: %s (код %d)" % [target_dir, err]}
	var same_as_def: bool = (target_dir.to_lower() == def_dir.to_lower()) if is_win else (target_dir == def_dir)
	contexts_root_dir = "" if same_as_def else target_dir
	_contexts_root_override = contexts_root_dir
	sync_from_shared_registry()
	save_config()
	return {"ok": true, "path": get_contexts_root_dir(), "is_default": same_as_def}

func reset_contexts_root_dir() -> Dictionary:
	return set_contexts_root_dir("")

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
	was_active_on_exit = true
	_add_recent_project(norm)
	save_config()
	var ag_res: Dictionary = ensure_default_agents_md()
	refresh_agents_docs_index()
	return {
		"ok": true,
		"path": norm,
		"name": get_active_project_name(),
		"agents_created": bool(ag_res.get("created", false))
	}

func deactivate_project() -> void:
	is_active = false
	was_active_on_exit = false
	loaded_agents_files.clear()
	save_config()

func get_restore_project_dir() -> String:
	if not was_active_on_exit:
		return ""
	var p: String = normalize_dir_path(last_project_dir)
	if p != "" and DirAccess.dir_exists_absolute(p):
		return p
	return ""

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
		"contexts_root_dir": contexts_root_dir,
		"last_project_dir": last_project_dir,
		"was_active": was_active_on_exit,
		"html_preview_mode": html_preview_mode,
		"agent_mode": agent_mode,
		"recent_projects": recent_projects
	}
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()
	_save_shared_registry_meta()

func load_config() -> void:
	recent_projects.clear()
	last_project_dir = ""
	was_active_on_exit = false
	html_preview_mode = false
	agent_mode = "auto"
	contexts_root_dir = ""
	_contexts_root_override = ""
	if FileAccess.file_exists(CONFIG_PATH):
		var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				var pd: Dictionary = parsed as Dictionary
				contexts_root_dir = normalize_dir_path(str(pd.get("contexts_root_dir", "")))
				_contexts_root_override = contexts_root_dir
				last_project_dir = normalize_dir_path(str(pd.get("last_project_dir", "")))
				was_active_on_exit = bool(pd.get("was_active", false))
				html_preview_mode = bool(pd.get("html_preview_mode", false))
				agent_mode = normalize_agent_mode(str(pd.get("agent_mode", "auto")))
				var rec_v: Variant = pd.get("recent_projects", [])
				if rec_v is Array:
					for item in (rec_v as Array):
						var s: String = normalize_dir_path(str(item))
						if s != "" and not recent_projects.has(s):
							recent_projects.append(s)
	sync_from_shared_registry()

# ==============================================================================
# ЦЕНТРАЛИЗОВАННОЕ ХРАНЕНИЕ КОНТЕКСТА ПРОЕКТОВ ВНЕ ПАПКИ ПРОЕКТА
# (по умолчанию: <Downloads>/mwai_playground/.mwai_project_default, настраивается в Настройках)
# ==============================================================================

static func _load_shared_registry() -> Dictionary:
	var reg_path: String = get_contexts_root_dir().path_join(REGISTRY_FILE)
	if not FileAccess.file_exists(reg_path):
		return {}
	var f: FileAccess = FileAccess.open(reg_path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}

func sync_from_shared_registry() -> void:
	var reg: Dictionary = _load_shared_registry()
	if reg.is_empty():
		return
	var is_win: bool = OS.get_name() == "Windows"
	var reg_rec: Variant = reg.get("recent_projects", [])
	if reg_rec is Array:
		for item in (reg_rec as Array):
			var s: String = normalize_dir_path(str(item))
			if s == "":
				continue
			var exists_in: bool = false
			var cmp_s: String = s.to_lower() if is_win else s
			for ex in recent_projects:
				if (ex.to_lower() if is_win else ex) == cmp_s:
					exists_in = true
					break
			if not exists_in:
				recent_projects.append(s)
	while recent_projects.size() > MAX_RECENT_PROJECTS:
		recent_projects.pop_back()
	if last_project_dir == "":
		last_project_dir = normalize_dir_path(str(reg.get("last_project_dir", "")))

func _save_shared_registry_meta(slug_to_touch: String = "", dir_to_touch: String = "") -> void:
	var root_dir: String = get_contexts_root_dir()
	if not DirAccess.dir_exists_absolute(root_dir):
		if DirAccess.make_dir_recursive_absolute(root_dir) != OK:
			return
	var reg: Dictionary = _load_shared_registry()
	if not reg.has("projects") or not (reg["projects"] is Dictionary):
		reg["projects"] = {}
	var projs: Dictionary = reg["projects"] as Dictionary
	if slug_to_touch != "" and dir_to_touch != "":
		var norm_d: String = normalize_dir_path(dir_to_touch)
		projs[slug_to_touch] = {
			"name": _extract_folder_name(norm_d),
			"path": norm_d,
			"suffix2": _extract_path_suffix2(norm_d),
			"updated_at": Time.get_datetime_string_from_system()
		}
	reg["version"] = 2
	reg["last_project_dir"] = last_project_dir
	reg["recent_projects"] = recent_projects
	reg["updated_at"] = Time.get_datetime_string_from_system()
	var reg_path: String = root_dir.path_join(REGISTRY_FILE)
	var f: FileAccess = FileAccess.open(reg_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(reg, "  "))
		f.close()

static func _extract_folder_name(norm_path: String) -> String:
	var parts: PackedStringArray = norm_path.split("/", false)
	return parts[parts.size() - 1] if parts.size() > 0 else norm_path

static func _extract_path_suffix2(norm_path: String) -> String:
	var parts: PackedStringArray = norm_path.split("/", false)
	if parts.size() >= 2:
		return (parts[parts.size() - 2] + "/" + parts[parts.size() - 1]).to_lower()
	elif parts.size() == 1:
		return parts[0].to_lower()
	return ""

static func _sanitize_slug_part(raw_name: String) -> String:
	var out: String = ""
	var low: String = raw_name.strip_edges().to_lower()
	for i in range(low.length()):
		var ch: String = low[i]
		var code: int = ch.unicode_at(0)
		var is_ok: bool = (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or ch == "_" or ch == "-"
		if is_ok:
			out += ch
		elif not out.ends_with("_") and out != "":
			out += "_"
	out = out.strip_edges().trim_prefix("_").trim_suffix("_")
	if out.length() > 36:
		out = out.substr(0, 36)
	return out if out != "" else "project"

static func _resolve_project_slug(dir_path: String) -> String:
	var norm: String = normalize_dir_path(dir_path)
	if norm == "":
		return ""
	var canon: String = _canonicalize_path(norm)
	var canon_low: String = canon.to_lower()
	var suf2: String = _extract_path_suffix2(norm)
	var fname_low: String = _extract_folder_name(norm).to_lower()
	var reg: Dictionary = _load_shared_registry()
	var projs_v: Variant = reg.get("projects", {})
	if projs_v is Dictionary:
		var projs: Dictionary = projs_v as Dictionary
		# 1) Точное совпадение пути
		for slug_k in projs.keys():
			var item_v: Variant = projs[slug_k]
			if item_v is Dictionary:
				var p_saved: String = _canonicalize_path(normalize_dir_path(str((item_v as Dictionary).get("path", "")))).to_lower()
				if p_saved == canon_low:
					return str(slug_k)
		# 2) Совпадение по двум последним сегментам пути (например, одинаковая папка внутри OneDrive на разных ПК)
		if suf2 != "":
			for slug_k2 in projs.keys():
				var item_v2: Variant = projs[slug_k2]
				if item_v2 is Dictionary:
					if str((item_v2 as Dictionary).get("suffix2", "")).to_lower() == suf2:
						return str(slug_k2)
		# 3) Уникальное совпадение по имени папки проекта (если такое имя в реестре ровно одно)
		if fname_low != "":
			var matched_slug: String = ""
			var match_cnt: int = 0
			for slug_k3 in projs.keys():
				var item_v3: Variant = projs[slug_k3]
				if item_v3 is Dictionary and str((item_v3 as Dictionary).get("name", "")).to_lower() == fname_low:
					matched_slug = str(slug_k3)
					match_cnt += 1
			if match_cnt == 1 and matched_slug != "":
				return matched_slug
	var base_slug: String = _sanitize_slug_part(_extract_folder_name(norm))
	var hash_part: String = canon_low.md5_text().substr(0, 8)
	return "%s_%s" % [base_slug, hash_part]

static func _get_legacy_project_context_path(dir_path: String) -> String:
	var norm: String = normalize_dir_path(dir_path)
	if norm == "":
		return ""
	return norm.path_join(PROJECT_META_DIR).path_join(PROJECT_CONTEXT_FILE)

static func get_project_context_file_path(dir_path: String) -> String:
	var slug: String = _resolve_project_slug(dir_path)
	if slug == "":
		return ""
	return get_contexts_root_dir().path_join(slug).path_join(PROJECT_CONTEXT_FILE)

static func has_saved_project_context(dir_path: String) -> bool:
	var cp: String = get_project_context_file_path(dir_path)
	if cp != "" and FileAccess.file_exists(cp):
		return true
	var leg: String = _get_legacy_project_context_path(dir_path)
	return leg != "" and FileAccess.file_exists(leg)

static func has_agents_md(dir_path: String) -> bool:
	var norm: String = normalize_dir_path(dir_path)
	if norm == "":
		return false
	for cand in ["AGENTS.md", "agents.md", "CLAUDE.md"]:
		if FileAccess.file_exists(norm.path_join(cand)):
			return true
	return false

static func get_default_agents_template(project_name: String = "", settings_ctx: Dictionary = {}) -> String:
	var title_name: String = project_name.strip_edges() if project_name.strip_edges() != "" else "Project"
	var git_enabled: bool = bool(settings_ctx.get("git_enabled", false))
	var allow_push: bool = bool(settings_ctx.get("allow_push", false))
	var uses_external_git: bool = bool(settings_ctx.get("uses_external_git", false))
	var allow_local_cmds: bool = bool(settings_ctx.get("allow_local_commands", false))
	var prov_label: String = str(settings_ctx.get("provider_label", "GitHub"))
	var wf_hint: String = str(settings_ctx.get("workflow_hint", ".github/workflows/*.yml (GitHub Actions)"))

	var sec3: String = ""
	if git_enabled:
		var git_loc_rule: String = "Папка `.git` автоматически создаётся и хранится во **внешней папке Git**, заданной в настройках программы (внутри рабочей папки проекта `.git` не создаётся)." if uses_external_git else "Репозиторий `.git` хранится стандартно внутри папки проекта."
		var push_rule: String = "Агенту разрешены создание репозиториев на %s (`github_create_repo`), безопасная синхронизация (`git_sync`), отправка коммитов (`git_push`) и тегов (`git_tag` + `git_push`). Если пользователь указал имя нового репозитория — создай его сам через `github_create_repo` (локальный/внешний Git и `origin` настроятся автоматически)." % prov_label if allow_push else "Отправка на сервер (`git_push`) и создание репозиториев сейчас отключены в настройках — выполняй локальные коммиты (`git_commit`) и сообщай пользователю, что изменения готовы к отправке."
		var verify_rule: String = "Основной способ сборки и проверки проекта — **CI (%s)**: поддерживай конфигурацию %s, после `git_commit` → `git_push` вызывай `github_actions_wait` для ожидания сборки; если сборка упала — разбери полученный лог ошибки, исправь код и повтори цикл до зелёного результата. Если CI сохраняет скриншоты интерфейса в артефакты — проверяй их визуально через `ci_fetch_artifact_images`." % [prov_label, wf_hint]
		var local_rule: String = "\n- Опционально включён инструмент `project_run_command` — при необходимости можно выполнять быстрые локальные проверки в папке проекта до отправки в CI." if allow_local_cmds else "\n- Локальные команды сборки отключены: НЕ вызывай `project_run_command` и не пиши обходные скрипты для локальной сборки — проверяй всё через CI (%s)." % prov_label
		sec3 = """## 3. Автоматизация Git, %s и CI (встроенные инструменты программы)
В программе включена встроенная интеграция Git и %s (`server: "git"`) — внешние самописные скрипты пуша создавать НЕ нужно:
- %s
- %s
- %s%s
- Перед правкой/пушем при расхождении с удалённой веткой используй безопасный `git_sync`; не используй разрушительный сброс ветки после коммитов.
- Используй понятные сообщения коммитов в стиле Conventional Commits (`feat:`, `fix:`, `chore:`).""" % [prov_label, prov_label, git_loc_rule, push_rule, verify_rule, local_rule]
	else:
		sec3 = """## 3. Базовая схема скриптов воркспейса (Git / GitHub / CI)
Встроенная интеграция Git/GitHub сейчас выключена. Если проект публикуется вручную через скрипты, поддерживай понятные обезличенные скрипты (`scripts/setup_workspace.ps1/.sh` для настройки окружения без личных данных в коде и `scripts/push_release.ps1/.sh` для проверки, коммита, тегирования и отправки в CI), либо включи встроенную интеграцию Git и GitHub в настройках приложения."""

	var tpl: String = """<!-- mwai-agents-template: v2 -->
# AGENTS.md — Инструкции для ИИ-агента (%s)

Этот файл задаёт базовые правила разработки, безопасности, качества кода и автоматизации в проекте и автоматически подстраивается под текущие настройки приложения. Вы можете свободно дополнять его спецификой вашего стека и архитектуры.

## 1. Границы песочницы и безопасность
- Работай строго внутри корневой папки проекта и её подпапок.
- **Никогда не храни в коде, workflow и скриптах личные данные, токены, API-ключи, пароли или приватные email.**
- Для локальных параметров окружения используй некоммитируемые файлы (например, `.env.local`) и обязательно добавляй их в `.gitignore`.
- Перед изменением существующего файла сначала прочитай его (`project_read_file`), затем вноси аккуратные точечные правки (`project_edit_file`).
- **Безопасность кода:** никогда не передавай непроверенные внешние URL/строки напрямую в системную оболочку (`cmd /c start`, `sh -c`, `Process.start`) без строгой проверки схемы (`https`) и допустимого хоста; при запросах к внешним API (например, GitHub API) всегда указывай заголовок `User-Agent` и корректно закрывай HTTP-клиенты/потоки.

## 2. Инженерные принципы и самопроверка перед коммитом
- Поддерживай чистую модульную структуру, избегай дублирования и не ломай существующий рабочий функционал без необходимости.
- **Чек-лист перед каждым `git_commit` / `git_push`** (особенно важен в CI-режиме, чтобы не плодить красные сборки):
  1. Проверь ВСЕ импорты, типы данных, сигнатуры и связанные тесты (юнит/виджет) единым пакетом до коммита — не надейся на «авось соберётся».
  2. Не угадывай недокументированные платформенные/нативные API (Win32, Gradle, шаблоны фреймворков) — сначала проверь документацию или фактическую структуру шаблона.
  3. **Иконки и графика (`project_generate_icon`):** генерируй все платформенные иконки (PNG, Android mipmap, Windows `.ico`, Linux) из **единого полного мастер-дизайна с фоном** за один вызов, чтобы Windows `.ico` не превращался в прозрачный глиф без подложки.
  4. **Гигиена документации:** обновляй `README.md` (описание возможностей, список файлов в структуре) при добавлении новых модулей и функций; в `CHANGELOG.md` пиши только реальные изменения текущей версии без дублирования пунктов из прошлых релизов.
  5. **Безопасность запуска и реальный рантайм (не полагайся только на моки!):** юнит-тесты с заглушками не ловят падения при старте приложения! Никогда не вызывай синхронное обновление UI (`setState` и т.п.) внутри `initState`/конструктора до первого `await`/кадра; оборачивай инициализацию и подписки нативных плагинов (аудио, геймпад, сеть) в `try/catch`; проверяй, что каждый созданный `StreamController` реально подключён к выходному потоку и освобождается в `dispose()`; по возможности добавляй в CI реальный smoke-запуск собранного бинарника (например под Xvfb на Linux или проверку запуска на Windows), а не только сборку + мок-тесты.
- Веди семантическое версионирование (`MAJOR.MINOR.PATCH`, например `0.1.0 -> 0.1.1`) и синхронизируй номер версии везде (манифест, константы в коде, тесты).
- Выполняй поставленную задачу автономно до полного рабочего результата, останавливаясь только когда задача готова, нужны вводные от пользователя или возникла непреодолимая сложность.
- Сообщай кратко и по делу: что изменено, чем проверено и какие шаги (если нужны) требуются от пользователя.

%s

## 4. Дополнительная документация проекта
Если в проекте есть дополнительные `.md`-файлы с архитектурой, спецификациями или правилами стиля — ссылайся на них из этого файла (например, `docs/ARCHITECTURE.md`), и агент будет автоматически подгружать их в контекст.

## 5. Специфика и накопленные знания проекта
*(Фиксируй здесь важные особенности стека, CI и найденные подводные камни проекта — тогда даже после полной очистки контекста чата агент сразу будет о них знать и не повторит старых ошибок.)*
""" % [title_name, sec3]
	return tpl

func get_active_agents_template() -> String:
	var ctx: Dictionary = git_manager.get_agents_template_context(active_project_dir) if git_manager != null else {}
	return get_default_agents_template(get_active_project_name(), ctx)

func ensure_default_agents_md() -> Dictionary:
	if not is_active or active_project_dir == "":
		return {"ok": false, "created": false}
	if has_agents_md(active_project_dir):
		return {"ok": true, "created": false}
	var target: String = active_project_dir.path_join("AGENTS.md")
	var f: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "created": false, "error": "Не удалось создать AGENTS.md"}
	f.store_string(get_active_agents_template())
	f.close()
	return {"ok": true, "created": true, "path": target}

func overwrite_agents_md_with_default() -> Dictionary:
	if not is_active or active_project_dir == "":
		return {"ok": false, "error": "Режим «Ведение проекта» не активен."}
	var target: String = active_project_dir.path_join("AGENTS.md")
	var f: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Не удалось записать AGENTS.md"}
	f.store_string(get_active_agents_template())
	f.close()
	refresh_agents_docs_index()
	return {"ok": true, "path": target}

func needs_agents_md_update() -> Dictionary:
	if not is_active or active_project_dir == "":
		return {"needs": false, "reason": ""}
	var existing_txt: String = ""
	for cand in ["AGENTS.md", "agents.md", "CLAUDE.md"]:
		var r: Dictionary = resolve_safe_path(cand)
		if bool(r.get("ok", false)) and FileAccess.file_exists(str(r["abs_path"])):
			existing_txt = _read_text_file_safe(str(r["abs_path"]), 24000)
			break
	if existing_txt.strip_edges() == "":
		return {"needs": true, "reason": "Файл AGENTS.md отсутствует — нажмите, чтобы создать актуальный шаблон через ИИ."}
	var low: String = existing_txt.to_lower()
	var has_v2_marker: bool = ("mwai-agents-template: v2" in low)
	var missing_parts: Array[String] = []
	if not ("project_edit_file" in low) and not ("project_write_file" in low):
		missing_parts.append("правила правки файлов")
	if git_manager != null and git_manager.enabled and not ("git_commit" in low) and not ("github_actions" in low) and not ("git_sync" in low):
		missing_parts.append("раздел Git/CI")
	if not has_v2_marker and not ("project_generate_icon" in low) and not ("ci_fetch_artifact_images" in low):
		missing_parts.append("чек-лист качества, безопасности и новых инструментов (шаблон v2)")
	if missing_parts.is_empty():
		return {"needs": false, "reason": ""}
	return {
		"needs": true,
		"reason": "AGENTS.md создан в старой версии или вручную (нет: %s). Нажмите, чтобы аккуратно объединить его с актуальным шаблоном (при конфликтах агент сначала уточнит решение у вас)." % ", ".join(missing_parts)
	}

func build_agents_merge_user_prompt() -> String:
	var existing_name: String = "AGENTS.md"
	var existing_txt: String = ""
	for cand in ["AGENTS.md", "agents.md", "CLAUDE.md"]:
		var r: Dictionary = resolve_safe_path(cand)
		if bool(r.get("ok", false)) and FileAccess.file_exists(str(r["abs_path"])):
			existing_name = str(r["rel_path"])
			existing_txt = _read_text_file_safe(str(r["abs_path"]), 16000)
			break
	var default_tpl: String = get_active_agents_template()
	if existing_txt.strip_edges() == "":
		return "Создай файл `AGENTS.md` в корне проекта с базовыми принципами работы, используя этот шаблон:\n\n" + default_tpl
	return """Обнови файл `%s` в корне проекта: аккуратно объедини (смержи) существующие пользовательские инструкции проекта с актуальным рекомендуемым шаблоном ниже (он уже собран под текущие настройки приложения).

СТРОГИЕ ТРЕБОВАНИЯ К СЛИЯНИЮ:
1. Полностью сохрани все специфичные правила, архитектуру, стек, названия и предпочтения пользователя из текущего `%s`.
2. **ОБЯЗАТЕЛЬНАЯ ПРОВЕРКА КОНФЛИКТОВ:** перед записью файла сравни текущий `%s` с новым шаблоном. Если между ними есть смысловые противоречия или конфликты (например: локальные скрипты сборки против CI, особые правила Git/веток/коммитов/версионирования, противоречащие ограничения или нестандартные правила, которые пришлось бы удалить/изменить) — **НЕ перезаписывай файл молча!** Вместо этого чётко перечисли пользователю каждый обнаруженный конфликт с пронумерованными вариантами решения (А: оставить правило проекта / Б: взять правило из шаблона / В: объединить так-то) и дождись его ответа.
3. Если конфликтов нет (чистое дополнение без потери правил проекта) — сразу объедини текст, обязательно сохрани в первой строке маркер `<!-- mwai-agents-template: v2 -->`, запиши итоговый файл через `project_write_file` (в `AGENTS.md`) и кратко перечисли, что добавлено.

=== ТЕКУЩИЙ %s ===
%s

=== АКТУАЛЬНЫЙ РЕКОМЕНДУЕМЫЙ ШАБЛОН ===
%s""" % [existing_name, existing_name, existing_name, existing_name, existing_txt, default_tpl]

func save_project_context(chat_log: Array, chat_tokens: int, chat_context_tokens: int) -> bool:
	if not is_active or active_project_dir == "":
		return false
	var slug: String = _resolve_project_slug(active_project_dir)
	if slug == "":
		return false
	var ctx_dir: String = get_contexts_root_dir().path_join(slug)
	if not DirAccess.dir_exists_absolute(ctx_dir):
		var derr: int = DirAccess.make_dir_recursive_absolute(ctx_dir)
		if derr != OK:
			return false
	var ctx_path: String = ctx_dir.path_join(PROJECT_CONTEXT_FILE)
	var payload: Dictionary = {
		"version": 2,
		"project_slug": slug,
		"project_name": get_active_project_name(),
		"project_dir": active_project_dir,
		"saved_at": Time.get_datetime_string_from_system(),
		"chat_story_log": chat_log,
		"chat_tokens": chat_tokens,
		"chat_context_tokens": chat_context_tokens
	}
	var f: FileAccess = FileAccess.open(ctx_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload))
	f.close()
	var tail_path: String = ctx_dir.path_join("chat_context_tail.json")
	if chat_log.size() > 20:
		var tail_off: int = chat_log.size() - 16
		var t_payload: Dictionary = payload.duplicate(false)
		t_payload["chat_story_log"] = chat_log.slice(tail_off, chat_log.size())
		t_payload["tail_offset"] = tail_off
		t_payload["total_chat_count"] = chat_log.size()
		var tf: FileAccess = FileAccess.open(tail_path, FileAccess.WRITE)
		if tf != null:
			tf.store_string(JSON.stringify(t_payload))
			tf.close()
	elif FileAccess.file_exists(tail_path):
		DirAccess.remove_absolute(tail_path)
	_save_shared_registry_meta(slug, active_project_dir)
	return true

func load_project_context_fast(dir_path: String) -> Dictionary:
	var ctx_path: String = get_project_context_file_path(dir_path)
	if ctx_path != "" and FileAccess.file_exists(ctx_path):
		var tail_path: String = ctx_path.get_base_dir().path_join("chat_context_tail.json")
		if FileAccess.file_exists(tail_path):
			var full_mt: int = int(FileAccess.get_modified_time(ctx_path))
			var tail_mt: int = int(FileAccess.get_modified_time(tail_path))
			if tail_mt >= full_mt - 2:
				var tf: FileAccess = FileAccess.open(tail_path, FileAccess.READ)
				if tf != null:
					var tp: Variant = JSON.parse_string(tf.get_as_text())
					tf.close()
					if tp is Dictionary and int((tp as Dictionary).get("tail_offset", 0)) > 0:
						var td: Dictionary = tp as Dictionary
						td["_is_tail_only"] = true
						td["_full_archive_path"] = ctx_path
						return td
	return load_project_context(dir_path)

func load_project_context(dir_path: String) -> Dictionary:
	var ctx_path: String = get_project_context_file_path(dir_path)
	if ctx_path == "" or not FileAccess.file_exists(ctx_path):
		# Миграция из старого формата v0.7.0 (<PROJECT>/.mwai_project/chat_context.json)
		var leg_path: String = _get_legacy_project_context_path(dir_path)
		if leg_path != "" and FileAccess.file_exists(leg_path):
			ctx_path = leg_path
		else:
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

static func strip_bom_prefix(txt: String) -> String:
	if txt.length() > 0 and txt.unicode_at(0) == 0xFEFF:
		return txt.substr(1)
	return txt

static func detect_file_encoding(abs_path: String) -> String:
	if not FileAccess.file_exists(abs_path):
		return ""
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return ""
	var head: PackedByteArray = f.get_buffer(mini(3, f.get_length()))
	f.close()
	if head.size() >= 3 and head[0] == 0xEF and head[1] == 0xBB and head[2] == 0xBF:
		return "utf-8-bom"
	if head.size() >= 2 and head[0] == 0xFF and head[1] == 0xFE:
		return "utf-16-le"
	return "utf-8"

static func resolve_write_encoding(rel_path: String, requested: String, existing_enc: String = "") -> String:
	var req: String = requested.strip_edges().to_lower().replace("_", "-")
	if req in ["utf-8-bom", "utf8-bom", "utf-8-sig", "utf8-sig", "bom", "utf-8 with bom"]:
		return "utf-8-bom"
	if req in ["utf-8", "utf8", "utf-8-nobom", "utf8-nobom", "utf-8 without bom"]:
		return "utf-8"
	if req in ["utf-16-le", "utf16-le", "utf16le", "utf-16", "utf16"]:
		return "utf-16-le"
	var ext: String = rel_path.get_extension().to_lower()
	if ext in ["ps1", "psm1", "psd1"]:
		return "utf-8-bom"
	if existing_enc == "utf-8-bom" or existing_enc == "utf-16-le":
		return existing_enc
	return "utf-8"

static func write_text_with_encoding(abs_path: String, text: String, encoding: String = "utf-8") -> Dictionary:
	var clean_txt: String = strip_bom_prefix(text)
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "bytes": 0, "encoding": encoding}
	var payload: PackedByteArray = PackedByteArray()
	if encoding == "utf-8-bom":
		payload.append(0xEF)
		payload.append(0xBB)
		payload.append(0xBF)
		payload.append_array(clean_txt.to_utf8_buffer())
	elif encoding == "utf-16-le":
		payload.append(0xFF)
		payload.append(0xFE)
		payload.append_array(clean_txt.to_utf16_buffer())
	else:
		payload.append_array(clean_txt.to_utf8_buffer())
	f.store_buffer(payload)
	f.close()
	return {"ok": true, "bytes": payload.size(), "encoding": encoding}

static func build_unified_diff(rel_path: String, old_text: String, new_text: String, is_new_file: bool = false) -> Dictionary:
	var old_norm: String = strip_bom_prefix(old_text).replace("\r\n", "\n").replace("\r", "\n")
	var new_norm: String = strip_bom_prefix(new_text).replace("\r\n", "\n").replace("\r", "\n")
	var a_lines: PackedStringArray = PackedStringArray() if (is_new_file or old_norm == "") else old_norm.split("\n")
	var b_lines: PackedStringArray = PackedStringArray() if new_norm == "" else new_norm.split("\n")
	var out: Array[String] = []
	out.append("--- " + ("/dev/null" if is_new_file else ("a/" + rel_path)))
	out.append("+++ b/" + rel_path)

	var added: int = 0
	var removed: int = 0
	var ops: Array[Dictionary] = []

	if is_new_file:
		for bl in b_lines:
			ops.append({"t": "+", "s": bl})
			added += 1
	elif old_norm == new_norm:
		return {"diff": "", "added": 0, "removed": 0, "stats": "без изменений"}
	else:
		var na: int = a_lines.size()
		var nb: int = b_lines.size()
		var pref: int = 0
		while pref < na and pref < nb and a_lines[pref] == b_lines[pref]:
			pref += 1
		var suff: int = 0
		while suff < (na - pref) and suff < (nb - pref) and a_lines[na - 1 - suff] == b_lines[nb - 1 - suff]:
			suff += 1
		for pi in range(pref):
			ops.append({"t": " ", "s": a_lines[pi]})
		var mid_a: int = na - pref - suff
		var mid_b: int = nb - pref - suff
		if mid_a * mid_b <= 90000 and mid_a > 0 and mid_b > 0:
			var cols: int = mid_b + 1
			var dp: PackedInt32Array = PackedInt32Array()
			dp.resize((mid_a + 1) * cols)
			for i in range(mid_a - 1, -1, -1):
				var row_off: int = i * cols
				var next_off: int = (i + 1) * cols
				for j in range(mid_b - 1, -1, -1):
					if a_lines[pref + i] == b_lines[pref + j]:
						dp[row_off + j] = dp[next_off + j + 1] + 1
					else:
						var v1: int = dp[next_off + j]
						var v2: int = dp[row_off + j + 1]
						dp[row_off + j] = v1 if v1 >= v2 else v2
			var ii: int = 0
			var jj: int = 0
			while ii < mid_a or jj < mid_b:
				if ii < mid_a and jj < mid_b and a_lines[pref + ii] == b_lines[pref + jj]:
					ops.append({"t": " ", "s": a_lines[pref + ii]})
					ii += 1
					jj += 1
				elif ii < mid_a and (jj >= mid_b or dp[(ii + 1) * cols + jj] >= dp[ii * cols + jj + 1]):
					ops.append({"t": "-", "s": a_lines[pref + ii]})
					removed += 1
					ii += 1
				else:
					ops.append({"t": "+", "s": b_lines[pref + jj]})
					added += 1
					jj += 1
		else:
			for ia in range(mid_a):
				ops.append({"t": "-", "s": a_lines[pref + ia]})
				removed += 1
			for ib in range(mid_b):
				ops.append({"t": "+", "s": b_lines[pref + ib]})
				added += 1
		for si in range(na - suff, na):
			ops.append({"t": " ", "s": a_lines[si]})

	# Собираем ханки (hunks) с 3 строками контекста вокруг изменений
	var ctx_n: int = 3
	var total_ops: int = ops.size()
	var changed_idxs: Array[int] = []
	for oi in range(total_ops):
		if str(ops[oi]["t"]) != " ":
			changed_idxs.append(oi)
	if changed_idxs.is_empty():
		return {"diff": "", "added": 0, "removed": 0, "stats": "без изменений"}

	var hunk_ranges: Array[Vector2i] = []
	var cur_s: int = maxi(0, changed_idxs[0] - ctx_n)
	var cur_e: int = mini(total_ops - 1, changed_idxs[0] + ctx_n)
	for ci in range(1, changed_idxs.size()):
		var ns: int = maxi(0, changed_idxs[ci] - ctx_n)
		var ne: int = mini(total_ops - 1, changed_idxs[ci] + ctx_n)
		if ns <= cur_e + 1:
			cur_e = maxi(cur_e, ne)
		else:
			hunk_ranges.append(Vector2i(cur_s, cur_e))
			cur_s = ns
			cur_e = ne
	hunk_ranges.append(Vector2i(cur_s, cur_e))

	var max_diff_lines: int = 240
	var emitted: int = 0
	for hr in hunk_ranges:
		var a_start: int = 1
		var b_start: int = 1
		for k in range(hr.x):
			var kt: String = str(ops[k]["t"])
			if kt != "+":
				a_start += 1
			if kt != "-":
				b_start += 1
		var a_cnt: int = 0
		var b_cnt: int = 0
		for k2 in range(hr.x, hr.y + 1):
			var kt2: String = str(ops[k2]["t"])
			if kt2 != "+":
				a_cnt += 1
			if kt2 != "-":
				b_cnt += 1
		var b_end_ln: int = b_start + maxi(0, b_cnt - 1)
		var rng_hint: String = ("  стр. %d–%d" % [b_start, b_end_ln]) if b_cnt > 1 else (("  стр. %d" % b_start) if b_cnt == 1 else ("  удал. со стр. %d" % a_start))
		out.append("@@ -%d,%d +%d,%d @@%s" % [a_start, a_cnt, b_start, b_cnt, rng_hint])
		for k3 in range(hr.x, hr.y + 1):
			if emitted >= max_diff_lines:
				out.append("... (diff сокращён: показано %d строк; всего +%d / -%d)" % [max_diff_lines, added, removed])
				break
			out.append(str(ops[k3]["t"]) + str(ops[k3]["s"]))
			emitted += 1
		if emitted >= max_diff_lines:
			break

	return {
		"diff": "\n".join(out),
		"added": added,
		"removed": removed,
		"stats": "+%d / -%d" % [added, removed]
	}

static func read_text_with_encoding(abs_path: String, max_bytes: int = MAX_READ_BYTES) -> Dictionary:
	if not FileAccess.file_exists(abs_path):
		return {"ok": false, "text": "", "encoding": "utf-8", "truncated": false}
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return {"ok": false, "text": "", "encoding": "utf-8", "truncated": false}
	var sz: int = f.get_length()
	var truncated: bool = sz > max_bytes
	var read_len: int = mini(sz, max_bytes)
	var buf: PackedByteArray = f.get_buffer(read_len)
	f.close()
	var enc: String = "utf-8"
	var txt: String = ""
	if buf.size() >= 2 and buf[0] == 0xFF and buf[1] == 0xFE:
		enc = "utf-16-le"
		var body_u16: PackedByteArray = buf.slice(2)
		if body_u16.size() % 2 == 1:
			body_u16.resize(body_u16.size() - 1)
		txt = body_u16.get_string_from_utf16()
	elif buf.size() >= 3 and buf[0] == 0xEF and buf[1] == 0xBB and buf[2] == 0xBF:
		enc = "utf-8-bom"
		txt = buf.slice(3).get_string_from_utf8()
	else:
		txt = strip_bom_prefix(buf.get_string_from_utf8())
	return {"ok": true, "text": txt, "encoding": enc, "truncated": truncated}

func _read_text_file_safe(abs_path: String, max_chars: int = 16000) -> String:
	var r: Dictionary = read_text_with_encoding(abs_path, MAX_READ_BYTES)
	if not bool(r.get("ok", false)):
		return ""
	var txt: String = str(r.get("text", ""))
	if txt.length() > max_chars:
		return txt.substr(0, max_chars) + "\n...[файл обрезан по лимиту]"
	if bool(r.get("truncated", false)):
		return txt + "\n...[файл обрезан по лимиту]"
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
	if is_plan_mode():
		lines.append("=== ЖЁСТКИЙ РЕЖИМ РАБОТЫ: PLAN (ТОЛЬКО ПЛАНИРОВАНИЕ И ОБСУЖДЕНИЕ) ===")
		lines.append("ПОЛЬЗОВАТЕЛЬ ЯВНО ЗАФИКСИРОВАЛ РЕЖИМ PLAN:")
		lines.append("- Разрешено ТОЛЬКО изучать проект (чтение, поиск, список файлов, git_status/git_diff/git_log, просмотр CI).")
		lines.append("- Любое изменение файлов (project_write_file, project_edit_file, project_delete_file, project_generate_icon), а также коммиты/пуш/команды записи ТЕХНИЧЕСКИ ЗАБЛОКИРОВАНЫ.")
		lines.append("- НЕ пытайся менять файлы. Проведи разведку по коду, выдай чёткий пошаговый план (затронутые файлы, архитектура, риски, проверка) и задай уточняющие вопросы, если нужно.")
		lines.append("- В конце коротко напомни: чтобы начать реализацию, пользователь может переключиться на /build или /auto.")
	elif is_build_mode():
		lines.append("=== ЖЁСТКИЙ РЕЖИМ РАБОТЫ: BUILD (ПРЯМАЯ РЕАЛИЗАЦИЯ) ===")
		lines.append("ПОЛЬЗОВАТЕЛЬ ЯВНО ЗАФИКСИРОВАЛ РЕЖИМ BUILD:")
		lines.append("- НЕ останавливайся на обсуждение плана, если только нет критического блокера или нехватки доступов.")
		lines.append("- Сразу переходи к делу: изучи нужные файлы → внеси точечные правки → проверь результат (тесты/импорты/diff/CI) → доведи задачу до конца.")
	else:
		lines.append("=== РЕЖИМ РАБОТЫ: AUTO (ПО КОНТЕКСТУ) ===")
		lines.append("- Сам оценивай задачу по контексту: если запрос требует проектирования, содержит неоднозначности или затрагивает архитектуру — сначала кратко обсуди план и уточни детали; если задача понятна и конкретна — сразу реализуй её под ключ и проверь результат.")
	lines.append("Правила безопасности и работы:")
	if is_plan_mode():
		lines.append("1. Все файловые операции ограничены чтением СТРОГО внутри папки проекта.")
		lines.append("2. Выполняй исследование проекта до конца самостоятельно (чтение, поиск, анализ), затем представь пользователю структурированный план и вопросы для согласования.")
	else:
		lines.append("1. Все файловые операции выполняются АВТОНОМНО без подтверждения пользователя и СТРОГО внутри папки проекта (выход за пределы корневой папки технически заблокирован).")
		lines.append("2. Выполняй задачу пользователя до конца самостоятельно: вызывай нужные инструменты подряд (изучение, чтение, правки, проверки), пока задача не будет полностью выполнена. Останавливайся и обращайся к пользователю ТОЛЬКО если задача завершена, требуются уточняющие вводные или возникла непреодолимая сложность.")
	lines.append("3. Для создания и изменения файлов проекта ВСЕГДА используй project_write_file или project_edit_file (единый механизм записи прямо в проект; блоки ```file:path``` в режиме проекта тоже сохраняются в папку проекта). Перед изменением существующего файла сначала прочитай его через project_read_file.")
	lines.append("4. Кодировка файлов: параметр \"encoding\" поддерживает \"utf-8\", \"utf-8-bom\", \"utf-16-le\". Для PowerShell-скриптов (.ps1/.psm1/.psd1) автоматически применяется \"utf-8-bom\" (UTF-8 with BOM), если не указано иное; при редактировании существующий BOM сохраняется.")
	lines.append("5. ВАЖНО — не путай AGENTS.md проекта с инструкциями внешних MCP-серверов (например Tasky и др.): инструкции MCP относятся ТОЛЬКО к вызовам этих MCP-серверов. Если пользователь просит проверить или сравнить AGENTS.md проекта со стандартным шаблоном программы — вызови инструмент project_get_standard_agents_template и сравнивай именно с ним.")
	lines.append("6. КАЧЕСТВО, БЕЗОПАСНОСТЬ И РЕАЛЬНЫЙ ЗАПУСК: перед git_commit проверь импорты, типы, тесты и документацию (README.md, без дублей в CHANGELOG.md). Не передавай непроверенные URL в cmd/sh без проверки https и хоста, добавляй User-Agent и закрывай HTTP-клиенты. Не угадывай нативные API без проверки шаблона. Помни, что мок-тесты не ловят падения запуска: не вызывай setState синхронно из initState до первого await/кадра, оборачивай подписки нативных плагинов в try/catch, проверяй подключение/dispose всех StreamController и по возможности добавляй smoke-запуск бинарника в CI. Все иконки платформ (PNG, Android mipmap, Windows .ico) генерируй вместе за один вызов project_generate_icon с фоном.")
	lines.append("7. Для вызова инструментов проекта используй ТОЧНО этот формат блока (можно вызывать несколько инструментов подряд):")
	lines.append("<mcp_call>{\"server\":\"project\",\"tool\":\"project_read_file\",\"arguments\":{\"path\":\"README.md\"}}</mcp_call>")
	lines.append("(Также поддерживаются блоки ```mcp_call ... ```.)")
	lines.append("ЗАПРЕЩЕНО оборачивать <mcp_call> в HTML-теги <details>/<summary>, а также писать пустые фразы-обещания («Вызываю инструменты.», «Читаю код...») без реального блока <mcp_call> в том же ответе.")
	lines.append("Доступные инструменты проекта (server: \"project\"):")
	lines.append("- project_list_files: {\"path\": \"\", \"max_depth\": 3} — список файлов и папок в проекте")
	lines.append("- project_read_file: {\"path\": \"dir/file.ext\", \"start_line\": 1, \"end_line\": 250} — чтение файла с номерами строк")
	lines.append("- project_write_file: {\"path\": \"dir/file.ext\", \"content\": \"...\", \"encoding\": \"utf-8|utf-8-bom|utf-16-le\"} — создать или полностью перезаписать файл в проекте (папки создаются автоматически, возвращается git-diff)")
	lines.append("- project_edit_file: {\"path\": \"dir/file.ext\", \"old_text\": \"точный фрагмент\", \"new_text\": \"новый фрагмент\", \"replace_all\": false, \"encoding\": \"\"} — точечное редактирование файла (возвращается git-diff)")
	lines.append("- project_delete_file: {\"path\": \"dir/file.ext\"} — удалить файл или пустую папку внутри проекта")
	lines.append("- project_search_text: {\"query\": \"текст\", \"path\": \"\", \"max_results\": 40} — поиск подстроки по файлам проекта")
	lines.append("- project_get_standard_agents_template: {} — получить встроенный эталонный шаблон AGENTS.md приложения для сравнения или слияния")
	lines.append("- project_inspect_image: {\"path\": \"icon.png\", \"include_image\": false} — проверить размеры, прозрачность, угловые цвета и границы PNG/JPG/WebP/SVG/ICO (из проекта или из референсов). Если результат сомнительный/неоднозначный или нужна визуальная проверка (композиция, логотип, баг вёрстки) — передай \"include_image\": true, чтобы прикрепить саму картинку в vision-контекст следующего шага.")
	lines.append("- project_generate_icon: генерация иконки/ассета приложения (PNG, WebP и мультиразмерный Windows .ico) с нуля по SVG или на основе пользовательского PNG-референса! Параметры: {\"path\": \"assets/icon.png\", \"size\": 512, \"svg\": \"<svg ...>...</svg>\", \"bg_color\": \"#0f172a\", \"bg_gradient_top\": \"#1e293b\", \"bg_gradient_bottom\": \"#0f172a\", \"base_image\": \"имя_прикреплённого_или_проектного.png\", \"base_crop\": {\"x\":0,\"y\":0,\"w\":1,\"h\":1}, \"base_auto_remove_bg\": false, \"base_auto_trim\": true, \"base_scale\": 0.78, \"base_glow_color\": \"#8cff1a\", \"base_glow_radius\": 10, \"overlay_svg\": \"\", \"corner_radius_pct\": 22, \"save_svg_path\": \"\", \"outputs\": [{\"path\": \"app_icon.ico\", \"sizes\": [16,32,48,64,128,256]}, {\"path\": \"icon_192.png\", \"size\": 192}]}. ВАЖНО: генерируй PNG, Android mipmap и Windows .ico ВМЕСТЕ в outputs из одного мастер-холста с фоном (bg_color или bg_gradient_top/bottom), чтобы иконки на всех платформах были идентичны!")
	if html_preview_mode:
		lines.append("")
		lines.append("=== РЕЖИМ ИНТЕРАКТИВНОГО HTML-МАКЕТА (.mwai_preview) ВКЛЮЧЁН ===")
		lines.append("- Поддерживай в проекте живой интерактивный HTML/CSS/JS прототип в папке .mwai_preview/ (точка входа: .mwai_preview/index.html), отражающий текущий интерфейс, логику и дизайн приложения.")
		lines.append("- При добавлении или изменении экранов/функций приложения обновляй .mwai_preview/index.html (без внешних CDN, самодостаточно; реальные файлы/иконки проекта доступны по URL /__project/<относительный_путь>).")
		lines.append("- Папка .mwai_preview/ автоматически добавляется в .gitignore — НЕ добавляй её в коммиты Git! Пользователь открывает её кнопкой «🌐 Демо» в шапке проекта с автоматическим live-reload в браузере.")
	else:
		lines.append("- Подсказка: если пользователь попросит сделать интерактивный HTML-макет/демо проекта — создавай его в .mwai_preview/index.html (папка автоматически добавится в .gitignore, а в шапке проекта появится кнопка «🌐 Демо» с live-reload).")

	if not reference_attachments.is_empty():
		lines.append("\nПрикреплённые пользователем изображения-референсы (доступны для project_inspect_image и base_image в project_generate_icon по имени файла):")
		for ra in reference_attachments:
			lines.append("- %s" % str(ra.get("name", "")))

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

static func normalize_project_tool_name(tool_name: String) -> String:
	var t: String = tool_name.strip_edges().to_lower()
	match t:
		"list_files", "list_dir", "list_directory", "ls":
			return "project_list_files"
		"read_file", "read", "cat", "view_file":
			return "project_read_file"
		"write_file", "create_file", "save_file":
			return "project_write_file"
		"edit_file", "replace_in_file", "patch_file":
			return "project_edit_file"
		"delete_file", "remove_file", "rm":
			return "project_delete_file"
		"search_text", "grep", "search_files", "find_text":
			return "project_search_text"
		"get_standard_agents_template", "standard_agents_template":
			return "project_get_standard_agents_template"
		"inspect_image", "image_info", "check_image":
			return "project_inspect_image"
		"generate_icon", "create_icon", "render_icon", "render_svg", "generate_image", "make_icon":
			return "project_generate_icon"
		_:
			return tool_name.strip_edges()

static func is_project_tool(tool_name: String) -> bool:
	var norm: String = normalize_project_tool_name(tool_name)
	return PROJECT_TOOLS.has(norm)

static func _arg_str(args: Dictionary, keys: Array[String], fallback: String = "") -> String:
	for k in keys:
		if args.has(k):
			var v: Variant = args.get(k)
			if v != null:
				return str(v)
	return fallback

static func normalize_agent_mode(mode_str: String) -> String:
	var m: String = mode_str.strip_edges().to_lower()
	match m:
		"plan", "план", "planning":
			return "plan"
		"build", "билд", "реализация", "код", "code", "exec":
			return "build"
		_:
			return "auto"

static func get_agent_mode_label(mode_str: String) -> String:
	match normalize_agent_mode(mode_str):
		"plan":
			return "Plan (план)"
		"build":
			return "Build (реализация)"
		_:
			return "Auto"

static func get_agent_mode_short_label(mode_str: String) -> String:
	match normalize_agent_mode(mode_str):
		"plan":
			return "План"
		"build":
			return "Build"
		_:
			return "Auto"

static func is_mutating_project_tool(t_name: String) -> bool:
	var norm: String = normalize_project_tool_name(t_name)
	return norm in ["project_write_file", "project_edit_file", "project_delete_file", "project_generate_icon"]

func set_agent_mode(mode_str: String, save: bool = true) -> String:
	agent_mode = normalize_agent_mode(mode_str)
	if save:
		save_config()
	return agent_mode

func is_plan_mode() -> bool:
	return normalize_agent_mode(agent_mode) == "plan"

func is_build_mode() -> bool:
	return normalize_agent_mode(agent_mode) == "build"

func execute_tool(tool_name: String, args: Dictionary) -> Dictionary:
	var t_name: String = normalize_project_tool_name(tool_name)
	if is_plan_mode() and is_mutating_project_tool(t_name):
		return {
			"ok": false,
			"error": "🛑 Режим Plan (только планирование): инструмент '%s' заблокирован. Изменение файлов сейчас запрещено. Представьте план и уточняющие вопросы пользователю; чтобы выполнить правки, попросите переключиться на /build или /auto." % t_name
		}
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
		"project_get_standard_agents_template":
			return {
				"ok": true,
				"output": "=== АКТУАЛЬНЫЙ ЭТАЛОННЫЙ ШАБЛОН AGENTS.md ПРИЛОЖЕНИЯ (собран под текущие настройки, НЕ имеет отношения к внешним MCP-серверам) ===\n\n" + get_active_agents_template()
			}
		"project_inspect_image":
			return _tool_inspect_image(args)
		"project_generate_icon":
			return _tool_generate_icon(args)
		_:
			return {"ok": false, "error": "Неизвестный инструмент проекта: " + t_name}

func _tool_list_files(args: Dictionary) -> Dictionary:
	var sub_p: String = _arg_str(args, ["path", "dir", "directory", "folder"], "").strip_edges()
	var max_d: int = clampi(int(args.get("max_depth", args.get("depth", 3))), 1, 6)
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
	var raw_p: String = _arg_str(args, ["path", "file_path", "filepath", "file", "filename"], "").strip_edges()
	var res: Dictionary = resolve_safe_path(raw_p, false, false)
	if not bool(res.get("ok", false)):
		return res
	var abs_p: String = str(res["abs_path"])
	var rel_p: String = str(res["rel_path"])
	if not FileAccess.file_exists(abs_p):
		return {"ok": false, "error": "Файл не найден: " + rel_p}
	var txt: String = _read_text_file_safe(abs_p, 64000).replace("\r\n", "\n")
	var all_lines: PackedStringArray = txt.split("\n")
	var total_l: int = all_lines.size()
	var start_l: int = maxi(1, int(args.get("start_line", args.get("offset", 1))))
	var end_l: int = int(args.get("end_line", 0))
	if end_l <= 0 and args.has("limit") and int(args.get("limit", 0)) > 0:
		end_l = start_l + int(args.get("limit", 200)) - 1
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
	var raw_p: String = _arg_str(args, ["path", "file_path", "filepath", "file", "filename"], "").strip_edges()
	var content: String = _arg_str(args, ["content", "text", "data", "body"], "")
	var req_enc: String = str(args.get("encoding", "")).strip_edges()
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
	var prev_enc: String = detect_file_encoding(abs_p) if existed else ""
	var prev_content: String = _read_text_file_safe(abs_p, 262144).replace("\r\n", "\n") if existed else ""
	var enc_to_use: String = resolve_write_encoding(rel_p, req_enc, prev_enc)
	var w_res: Dictionary = write_text_with_encoding(abs_p, content, enc_to_use)
	if not bool(w_res.get("ok", false)):
		return {"ok": false, "error": "Не удалось открыть файл на запись: " + rel_p}
	if rel_p.to_lower().ends_with(".md"):
		refresh_agents_docs_index()
	if rel_p == PREVIEW_DIR_NAME or rel_p.begins_with(PREVIEW_DIR_NAME + "/"):
		ensure_preview_in_gitignore()
	var line_cnt: int = content.split("\n").size()
	var action_word: String = "Перезаписан" if existed else "Создан"
	var diff_info: Dictionary = build_unified_diff(rel_p, prev_content, content.replace("\r\n", "\n"), not existed)
	var diff_stats: String = str(diff_info.get("stats", ""))
	var enc_note: String = ", кодировка: %s" % enc_to_use
	var summary: String = "%s файл %s (%d строк, %d байт%s%s)." % [
		action_word, rel_p, line_cnt, int(w_res.get("bytes", 0)), enc_note,
		(", " + diff_stats) if diff_stats != "" else ""
	]
	return {
		"ok": true,
		"output": summary,
		"diff": str(diff_info.get("diff", "")),
		"diff_stats": diff_stats,
		"file_path": abs_p,
		"rel_path": rel_p,
		"encoding": enc_to_use
	}

func _tool_edit_file(args: Dictionary) -> Dictionary:
	var raw_p: String = _arg_str(args, ["path", "file_path", "filepath", "file", "filename"], "").strip_edges()
	var old_text: String = _arg_str(args, ["old_text", "old_string", "search", "find", "target"], "")
	var new_text: String = _arg_str(args, ["new_text", "new_string", "replace", "replacement"], "")
	var replace_all: bool = bool(args.get("replace_all", false))
	var req_enc: String = str(args.get("encoding", "")).strip_edges()
	if old_text == "":
		return {"ok": false, "error": "Параметр old_text не может быть пустым."}
	var res: Dictionary = resolve_safe_path(raw_p, false, false)
	if not bool(res.get("ok", false)):
		return res
	var abs_p: String = str(res["abs_path"])
	var rel_p: String = str(res["rel_path"])
	if not FileAccess.file_exists(abs_p):
		return {"ok": false, "error": "Файл не найден: " + rel_p}
	var read_res: Dictionary = read_text_with_encoding(abs_p, 1024 * 1024)
	if not bool(read_res.get("ok", false)):
		return {"ok": false, "error": "Не удалось прочитать файл: " + rel_p}
	var prev_enc: String = str(read_res.get("encoding", "utf-8"))
	var orig_raw: String = str(read_res.get("text", ""))
	var has_crlf: bool = orig_raw.contains("\r\n")
	var orig: String = orig_raw.replace("\r\n", "\n")
	var old_norm: String = old_text.replace("\r\n", "\n")
	var new_norm: String = new_text.replace("\r\n", "\n")
	var idx: int = orig.find(old_norm)
	if idx == -1:
		var hint_lines: Array[String] = []
		var anchor_q: String = ""
		for cand_ln in old_norm.split("\n"):
			var t_ln: String = cand_ln.strip_edges()
			if t_ln.length() >= 8:
				anchor_q = t_ln.to_lower()
				break
		if anchor_q != "":
			var f_lines: PackedStringArray = orig.split("\n")
			var anchor_short: String = anchor_q.substr(0, mini(anchor_q.length(), 36))
			for li in range(f_lines.size()):
				if f_lines[li].strip_edges().to_lower().find(anchor_short) != -1:
					var lo_i: int = maxi(0, li - 2)
					var hi_i: int = mini(f_lines.size() - 1, li + 2)
					var snip: Array[String] = []
					for si in range(lo_i, hi_i + 1):
						snip.append("%d: %s" % [si + 1, f_lines[si]])
					hint_lines.append("Похожее место около строки %d:\n%s" % [li + 1, "\n".join(snip)])
					break
		var extra_hint: String = ("\n" + "\n".join(hint_lines)) if not hint_lines.is_empty() else ""
		return {"ok": false, "error": ("Фрагмент old_text не найден в %s. Сверьте точные отступы/пробелы или прочитайте нужный диапазон через project_read_file.%s" % [rel_p, extra_hint])}
	var updated: String = ""
	var count_rep: int = 0
	if replace_all:
		count_rep = orig.count(old_norm)
		updated = orig.replace(old_norm, new_norm)
	else:
		count_rep = 1
		updated = orig.substr(0, idx) + new_norm + orig.substr(idx + old_norm.length())
	var enc_to_use: String = resolve_write_encoding(rel_p, req_enc, prev_enc)
	var to_write: String = updated.replace("\n", "\r\n") if has_crlf else updated
	var w_res: Dictionary = write_text_with_encoding(abs_p, to_write, enc_to_use)
	if not bool(w_res.get("ok", false)):
		return {"ok": false, "error": "Не удалось сохранить изменения в файл: " + rel_p}
	if rel_p.to_lower().ends_with(".md"):
		refresh_agents_docs_index()
	if rel_p == PREVIEW_DIR_NAME or rel_p.begins_with(PREVIEW_DIR_NAME + "/"):
		ensure_preview_in_gitignore()
	var diff_info: Dictionary = build_unified_diff(rel_p, orig, updated, false)
	var diff_stats: String = str(diff_info.get("stats", ""))
	var summary: String = "Файл %s обновлён (замен: %d, кодировка: %s%s)." % [
		rel_p, count_rep, enc_to_use, (", " + diff_stats) if diff_stats != "" else ""
	]
	return {
		"ok": true,
		"output": summary,
		"diff": str(diff_info.get("diff", "")),
		"diff_stats": diff_stats,
		"file_path": abs_p,
		"rel_path": rel_p,
		"encoding": enc_to_use
	}

func _tool_delete_file(args: Dictionary) -> Dictionary:
	var raw_p: String = _arg_str(args, ["path", "file_path", "filepath", "file", "filename"], "").strip_edges()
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
	var query: String = _arg_str(args, ["query", "pattern", "text", "needle", "search"], "").strip_edges()
	if query == "":
		return {"ok": false, "error": "Укажите строку поиска query."}
	var sub_p: String = _arg_str(args, ["path", "file_path", "dir", "directory"], "").strip_edges()
	var max_res: int = clampi(int(args.get("max_results", args.get("limit", 40))), 1, 100)
	var res: Dictionary = resolve_safe_path(sub_p, true, false)
	if not bool(res.get("ok", false)):
		return res
	var abs_p: String = str(res["abs_path"])
	var rel_base: String = "" if str(res["rel_path"]) == "." else str(res["rel_path"])
	var all_entries: Array[String] = []
	if FileAccess.file_exists(abs_p) and not DirAccess.dir_exists_absolute(abs_p):
		all_entries.append(rel_base)
	else:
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
		var is_utf16_le: bool = raw_bytes.size() >= 2 and raw_bytes[0] == 0xFF and raw_bytes[1] == 0xFE
		if not is_utf16_le:
			var is_bin: bool = false
			var check_n: int = mini(raw_bytes.size(), 512)
			for bi in range(check_n):
				if raw_bytes[bi] == 0:
					is_bin = true
					break
			if is_bin:
				continue
		var txt: String = ""
		if is_utf16_le:
			var body_u16: PackedByteArray = raw_bytes.slice(2)
			if body_u16.size() % 2 == 1:
				body_u16.resize(body_u16.size() - 1)
			txt = body_u16.get_string_from_utf16()
		else:
			txt = strip_bom_prefix(raw_bytes.get_string_from_utf8())
		var flines: PackedStringArray = txt.replace("\r\n", "\n").split("\n")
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

# ==============================================================================
# ГЕНЕРАЦИЯ ИКОНОК И КОМПОЗИТИНГ ИЗОБРАЖЕНИЙ (SVG + PNG-РЕФЕРЕНСЫ + ICO)
# ==============================================================================

func _resolve_image_source_path(raw_ref: String) -> Dictionary:
	var clean: String = raw_ref.strip_edges().replace("\\", "/")
	if clean == "":
		return {"ok": false, "error": "Пустой путь к изображению."}
	var low_clean: String = clean.to_lower()
	var fname_only: String = clean.get_file().to_lower()
	for ra in reference_attachments:
		var rp: String = str(ra.get("path", "")).replace("\\", "/")
		var rn: String = str(ra.get("name", "")).to_lower()
		if rp != "" and FileAccess.file_exists(rp):
			if rp.to_lower() == low_clean or rn == low_clean or rn == fname_only or rp.get_file().to_lower() == fname_only:
				return {"ok": true, "abs_path": rp, "label": str(ra.get("name", rp.get_file())), "is_reference": true}
	var proj_r: Dictionary = resolve_safe_path(clean, false, false)
	if bool(proj_r.get("ok", false)):
		var ap: String = str(proj_r.get("abs_path", ""))
		if FileAccess.file_exists(ap):
			return {"ok": true, "abs_path": ap, "label": str(proj_r.get("rel_path", clean)), "is_reference": false}
		return {"ok": false, "error": "Файл изображения не найден в проекте: " + str(proj_r.get("rel_path", clean))}
	return {"ok": false, "error": "Изображение «%s» не найдено ни среди файлов проекта, ни среди прикреплённых референсов пользователя." % clean}

static func _load_image_rgba8(abs_path: String, svg_target_px: int = 512) -> Dictionary:
	var ext: String = abs_path.get_extension().to_lower()
	var img: Image = Image.new()
	if ext == "svg":
		var f: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
		if f == null:
			return {"ok": false, "error": "Не удалось открыть SVG: " + abs_path.get_file()}
		var svg_txt: String = strip_bom_prefix(f.get_as_text())
		f.close()
		return _rasterize_svg_rgba8(svg_txt, svg_target_px, svg_target_px)
	if ext == "ico":
		return _decode_ico_rgba8(abs_path)
	var err: int = img.load(abs_path)
	if err != OK or img.is_empty():
		return {"ok": false, "error": "Не удалось декодировать изображение «%s» (код %d)." % [abs_path.get_file(), err]}
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return {"ok": true, "image": img}

static func _read_u16_le(buf: PackedByteArray, off: int) -> int:
	if off + 1 >= buf.size():
		return 0
	return int(buf[off]) | (int(buf[off + 1]) << 8)

static func _read_u32_le(buf: PackedByteArray, off: int) -> int:
	if off + 3 >= buf.size():
		return 0
	return int(buf[off]) | (int(buf[off + 1]) << 8) | (int(buf[off + 2]) << 16) | (int(buf[off + 3]) << 24)

static func _decode_ico_dib_frame(frame: PackedByteArray, dir_w: int, dir_h: int) -> Image:
	if frame.size() < 40:
		return null
	var hdr_sz: int = _read_u32_le(frame, 0)
	if hdr_sz < 40 or hdr_sz > frame.size():
		return null
	var w: int = _read_u32_le(frame, 4)
	var raw_h: int = _read_u32_le(frame, 8)
	if raw_h >= 0x80000000:
		raw_h = 0x100000000 - raw_h
	var h: int = raw_h / 2 if raw_h >= 2 else dir_h
	if w <= 0 or w > 1024:
		w = dir_w
	if h <= 0 or h > 1024:
		h = dir_h
	if w <= 0 or h <= 0:
		return null
	var bpp: int = _read_u16_le(frame, 14)
	var comp: int = _read_u32_le(frame, 16)
	var clr_used: int = _read_u32_le(frame, 32)
	if comp != 0 and comp != 3:
		return null
	var palette_cnt: int = 0
	if bpp <= 8:
		palette_cnt = clr_used if clr_used > 0 else (1 << bpp)
	var pal_off: int = hdr_sz
	var xor_off: int = pal_off + palette_cnt * 4
	var xor_stride: int = ((w * bpp + 31) / 32) * 4
	var and_off: int = xor_off + xor_stride * h
	var and_stride: int = ((w + 31) / 32) * 4
	if xor_off + xor_stride * h > frame.size():
		return null
	var has_and: bool = (and_off + and_stride * h <= frame.size())
	var out_img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var has_any_nonzero_alpha: bool = false
	if bpp == 32:
		for y0 in range(h):
			var row_o: int = xor_off + (h - 1 - y0) * xor_stride
			for x0 in range(w):
				if frame[row_o + x0 * 4 + 3] > 0:
					has_any_nonzero_alpha = true
					break
			if has_any_nonzero_alpha:
				break
	for y in range(h):
		var src_row: int = h - 1 - y
		var row_off: int = xor_off + src_row * xor_stride
		var m_off: int = and_off + src_row * and_stride
		for x in range(w):
			var r_v: int = 0
			var g_v: int = 0
			var b_v: int = 0
			var a_v: int = 255
			if bpp == 32:
				var px: int = row_off + x * 4
				b_v = frame[px]
				g_v = frame[px + 1]
				r_v = frame[px + 2]
				a_v = frame[px + 3] if has_any_nonzero_alpha else 255
			elif bpp == 24:
				var px24: int = row_off + x * 3
				b_v = frame[px24]
				g_v = frame[px24 + 1]
				r_v = frame[px24 + 2]
			elif bpp == 8:
				var idx8: int = frame[row_off + x]
				if idx8 < palette_cnt and pal_off + idx8 * 4 + 2 < frame.size():
					b_v = frame[pal_off + idx8 * 4]
					g_v = frame[pal_off + idx8 * 4 + 1]
					r_v = frame[pal_off + idx8 * 4 + 2]
			elif bpp == 4:
				var byte4: int = frame[row_off + (x >> 1)]
				var idx4: int = (byte4 >> 4) if (x % 2 == 0) else (byte4 & 0x0F)
				if idx4 < palette_cnt and pal_off + idx4 * 4 + 2 < frame.size():
					b_v = frame[pal_off + idx4 * 4]
					g_v = frame[pal_off + idx4 * 4 + 1]
					r_v = frame[pal_off + idx4 * 4 + 2]
			elif bpp == 1:
				var byte1: int = frame[row_off + (x >> 3)]
				var idx1: int = (byte1 >> (7 - (x & 7))) & 1
				if idx1 < palette_cnt and pal_off + idx1 * 4 + 2 < frame.size():
					b_v = frame[pal_off + idx1 * 4]
					g_v = frame[pal_off + idx1 * 4 + 1]
					r_v = frame[pal_off + idx1 * 4 + 2]
			if has_and and (bpp != 32 or not has_any_nonzero_alpha):
				var m_byte: int = frame[m_off + (x >> 3)]
				var m_bit: int = (m_byte >> (7 - (x & 7))) & 1
				if m_bit == 1:
					a_v = 0
			out_img.set_pixel(x, y, Color8(r_v, g_v, b_v, a_v))
	return out_img

static func _decode_ico_rgba8(abs_path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Не удалось открыть ICO: " + abs_path.get_file()}
	var buf: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	if buf.size() < 22:
		return {"ok": false, "error": "Файл ICO «%s» слишком короткий (%d байт)." % [abs_path.get_file(), buf.size()]}
	var reserved: int = _read_u16_le(buf, 0)
	var ico_type: int = _read_u16_le(buf, 2)
	var count: int = _read_u16_le(buf, 4)
	if reserved != 0 or (ico_type != 1 and ico_type != 2) or count <= 0 or count > 64:
		return {"ok": false, "error": "Некорректный заголовок ICO «%s» (type=%d, count=%d)." % [abs_path.get_file(), ico_type, count]}
	var best_img: Image = null
	var best_score: int = -1
	var frames_desc: Array[String] = []
	for i in range(count):
		var e_off: int = 6 + i * 16
		if e_off + 16 > buf.size():
			break
		var fw: int = int(buf[e_off])
		if fw == 0:
			fw = 256
		var fh: int = int(buf[e_off + 1])
		if fh == 0:
			fh = 256
		var bpp: int = _read_u16_le(buf, e_off + 6)
		var bytes_in_res: int = _read_u32_le(buf, e_off + 8)
		var img_off: int = _read_u32_le(buf, e_off + 12)
		if bytes_in_res <= 0 or img_off < 6 or img_off + bytes_in_res > buf.size():
			continue
		var chunk: PackedByteArray = buf.slice(img_off, img_off + bytes_in_res)
		var frame_img: Image = null
		var is_png: bool = (chunk.size() >= 8 and chunk[0] == 0x89 and chunk[1] == 0x50 and chunk[2] == 0x4E and chunk[3] == 0x47)
		if is_png:
			var tmp_img: Image = Image.new()
			if tmp_img.load_png_from_buffer(chunk) == OK and not tmp_img.is_empty():
				frame_img = tmp_img
		else:
			frame_img = _decode_ico_dib_frame(chunk, fw, fh)
		if frame_img != null and not frame_img.is_empty():
			if frame_img.get_format() != Image.FORMAT_RGBA8:
				frame_img.convert(Image.FORMAT_RGBA8)
			frames_desc.append("%dx%d(%s)" % [frame_img.get_width(), frame_img.get_height(), "PNG" if is_png else "BMP"])
			var score: int = frame_img.get_width() * frame_img.get_height() * 10 + bpp
			if score > best_score:
				best_score = score
				best_img = frame_img
	if best_img == null:
		return {"ok": false, "error": "Не удалось декодировать ни один кадр ICO «%s» (кадров в заголовке: %d)." % [abs_path.get_file(), count]}
	return {"ok": true, "image": best_img, "ico_frames": ", ".join(frames_desc)}

static func _rasterize_svg_rgba8(svg_text: String, target_w: int, target_h: int) -> Dictionary:
	var clean_svg: String = svg_text.strip_edges()
	if clean_svg == "":
		return {"ok": false, "error": "Пустой SVG."}
	var probe: Image = Image.new()
	var perr: int = probe.load_svg_from_string(clean_svg, 1.0)
	if perr != OK or probe.is_empty():
		return {"ok": false, "error": "Не удалось разобрать SVG (проверьте корректность XML-тегов и атрибутов viewBox/width/height; код %d)." % perr}
	var base_max: float = maxf(1.0, float(maxi(probe.get_width(), probe.get_height())))
	var want_max: float = float(maxi(target_w, target_h))
	var scale_f: float = clampf(want_max / base_max, 0.25, 16.0)
	var img: Image = Image.new()
	if absf(scale_f - 1.0) < 0.02:
		img = probe
	else:
		var rerr: int = img.load_svg_from_string(clean_svg, scale_f)
		if rerr != OK or img.is_empty():
			img = probe
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != target_w or img.get_height() != target_h:
		img.resize(target_w, target_h, Image.INTERPOLATE_LANCZOS)
	return {"ok": true, "image": img}

static func _parse_color_safe(raw_hex: String, fallback: Color = Color(0, 0, 0, 0)) -> Color:
	var s: String = raw_hex.strip_edges()
	if s == "":
		return fallback
	if Color.html_is_valid(s):
		return Color.html(s)
	return Color.from_string(s, fallback)

static func _alpha_blit(dst: Image, src: Image, pos_x: int, pos_y: int, opacity: float = 1.0, tint: Color = Color(1, 1, 1, 1)) -> void:
	var dw: int = dst.get_width()
	var dh: int = dst.get_height()
	var sw: int = src.get_width()
	var sh: int = src.get_height()
	var op: float = clampf(opacity, 0.0, 1.0)
	var y0: int = maxi(0, -pos_y)
	var y1: int = mini(sh, dh - pos_y)
	var x0: int = maxi(0, -pos_x)
	var x1: int = mini(sw, dw - pos_x)
	for sy in range(y0, y1):
		var dy: int = pos_y + sy
		for sx in range(x0, x1):
			var sc: Color = src.get_pixel(sx, sy)
			var sa: float = sc.a * op * tint.a
			if sa <= 0.001:
				continue
			var sr: float = sc.r * tint.r
			var sg: float = sc.g * tint.g
			var sb: float = sc.b * tint.b
			var dx: int = pos_x + sx
			if sa >= 0.999:
				dst.set_pixel(dx, dy, Color(sr, sg, sb, 1.0))
				continue
			var dc: Color = dst.get_pixel(dx, dy)
			var da: float = dc.a
			var out_a: float = sa + da * (1.0 - sa)
			if out_a <= 0.0001:
				continue
			var or_c: float = (sr * sa + dc.r * da * (1.0 - sa)) / out_a
			var og_c: float = (sg * sa + dc.g * da * (1.0 - sa)) / out_a
			var ob_c: float = (sb * sa + dc.b * da * (1.0 - sa)) / out_a
			dst.set_pixel(dx, dy, Color(or_c, og_c, ob_c, out_a))

static func _trim_transparent_margins(img: Image) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.04:
				if x < min_x:
					min_x = x
				if x > max_x:
					max_x = x
				if y < min_y:
					min_y = y
				if y > max_y:
					max_y = y
	if max_x < min_x or max_y < min_y:
		return img
	var rw: int = max_x - min_x + 1
	var rh: int = max_y - min_y + 1
	if rw == w and rh == h:
		return img
	return img.get_region(Rect2i(min_x, min_y, rw, rh))

static func _remove_bg_color(img: Image, key_col: Color, tol: float, border_flood_only: bool = true) -> Image:
	var out: Image = img.duplicate()
	var w: int = out.get_width()
	var h: int = out.get_height()
	var t_clamped: float = clampf(tol, 0.02, 0.6)
	var soft_t: float = t_clamped * 1.45
	if not border_flood_only:
		for y in range(h):
			for x in range(w):
				var c: Color = out.get_pixel(x, y)
				var d: float = sqrt(pow(c.r - key_col.r, 2.0) + pow(c.g - key_col.g, 2.0) + pow(c.b - key_col.b, 2.0))
				if d <= t_clamped:
					out.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
				elif d < soft_t:
					var f: float = (d - t_clamped) / maxf(0.001, soft_t - t_clamped)
					out.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * f))
		return out
	# Заливка с краёв (flood-fill), чтобы не пробить дырки внутри объекта
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(w * h)
	var queue: Array[int] = []
	for x in range(w):
		queue.append(x)
		queue.append((h - 1) * w + x)
	for y in range(1, h - 1):
		queue.append(y * w)
		queue.append(y * w + (w - 1))
	var head: int = 0
	while head < queue.size():
		var idx: int = queue[head]
		head += 1
		if visited[idx] != 0:
			continue
		visited[idx] = 1
		var x: int = idx % w
		var y: int = idx / w
		var c: Color = out.get_pixel(x, y)
		var d: float = sqrt(pow(c.r - key_col.r, 2.0) + pow(c.g - key_col.g, 2.0) + pow(c.b - key_col.b, 2.0))
		if d <= soft_t:
			var new_a: float = 0.0 if d <= t_clamped else (c.a * ((d - t_clamped) / maxf(0.001, soft_t - t_clamped)))
			out.set_pixel(x, y, Color(c.r, c.g, c.b, new_a))
			if d <= t_clamped * 1.15:
				if x > 0 and visited[idx - 1] == 0:
					queue.append(idx - 1)
				if x < w - 1 and visited[idx + 1] == 0:
					queue.append(idx + 1)
				if y > 0 and visited[idx - w] == 0:
					queue.append(idx - w)
				if y < h - 1 and visited[idx + w] == 0:
					queue.append(idx + w)
	return out

static func _apply_silhouette_glow(img: Image, glow_col: Color, glow_radius_px: float) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var r: float = clampf(glow_radius_px, 2.0, 48.0)
	var pad: int = int(ceilf(r)) + 2
	var nw: int = w + pad * 2
	var nh: int = h + pad * 2
	var total: int = nw * nh
	var dist: PackedFloat32Array = PackedFloat32Array()
	dist.resize(total)
	var big_d: float = 100000.0
	for i in range(total):
		dist[i] = big_d
	for y in range(h):
		var row: int = (y + pad) * nw
		for x in range(w):
			if img.get_pixel(x, y).a >= 0.40:
				dist[row + x + pad] = 0.0
	for y in range(nh):
		var row: int = y * nw
		for x in range(nw):
			var d: float = dist[row + x]
			if d == 0.0:
				continue
			if x > 0:
				d = minf(d, dist[row + x - 1] + 1.0)
			if y > 0:
				var prow: int = (y - 1) * nw
				d = minf(d, dist[prow + x] + 1.0)
				if x > 0:
					d = minf(d, dist[prow + x - 1] + 1.4142)
				if x < nw - 1:
					d = minf(d, dist[prow + x + 1] + 1.4142)
			dist[row + x] = d
	for y in range(nh - 1, -1, -1):
		var row: int = y * nw
		for x in range(nw - 1, -1, -1):
			var d: float = dist[row + x]
			if d == 0.0:
				continue
			if x < nw - 1:
				d = minf(d, dist[row + x + 1] + 1.0)
			if y < nh - 1:
				var nrow: int = (y + 1) * nw
				d = minf(d, dist[nrow + x] + 1.0)
				if x > 0:
					d = minf(d, dist[nrow + x - 1] + 1.4142)
				if x < nw - 1:
					d = minf(d, dist[nrow + x + 1] + 1.4142)
			dist[row + x] = d
	var out: Image = Image.create_empty(nw, nh, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var stroke_w: float = maxf(1.5, r * 0.25)
	for y in range(nh):
		var row: int = y * nw
		for x in range(nw):
			var d: float = dist[row + x]
			if d > 0.0 and d <= r:
				var ga: float = 0.92 if d <= stroke_w else (pow(clampf(1.0 - (d - stroke_w) / maxf(0.5, r - stroke_w), 0.0, 1.0), 1.6) * 0.85)
				out.set_pixel(x, y, Color(glow_col.r, glow_col.g, glow_col.b, ga * glow_col.a))
	_alpha_blit(out, img, pad, pad, 1.0, Color(1, 1, 1, 1))
	return out

static func _apply_rounded_rect_mask(img: Image, radius_pct: float) -> void:
	var pct: float = clampf(radius_pct, 0.0, 50.0)
	if pct <= 0.05:
		return
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_dim: float = float(mini(w, h))
	var rad: float = min_dim * (pct / 100.0)
	var half_w: float = float(w) * 0.5
	var half_h: float = float(h) * 0.5
	var bx: float = half_w - rad
	var by: float = half_h - rad
	for y in range(h):
		var py: float = absf((float(y) + 0.5) - half_h) - by
		if py <= 0.0:
			continue
		for x in range(w):
			var px: float = absf((float(x) + 0.5) - half_w) - bx
			if px <= 0.0:
				continue
			var d: float = sqrt(px * px + py * py) - rad
			if d > 0.75:
				var c0: Color = img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c0.r, c0.g, c0.b, 0.0))
			elif d > -0.75:
				var c1: Color = img.get_pixel(x, y)
				var aa: float = clampf(0.5 - (d / 1.5), 0.0, 1.0)
				img.set_pixel(x, y, Color(c1.r, c1.g, c1.b, c1.a * aa))

static func _encode_ico_from_master(master_img: Image, sizes_raw: Array) -> PackedByteArray:
	var sizes: Array[int] = []
	for sv in sizes_raw:
		var s: int = clampi(int(sv), 16, 256)
		if not (s in sizes):
			sizes.append(s)
	if sizes.is_empty():
		sizes = [16, 24, 32, 48, 64, 128, 256]
	sizes.sort()
	var png_blobs: Array[PackedByteArray] = []
	for s in sizes:
		var copy_img: Image = master_img.duplicate()
		if copy_img.get_width() != s or copy_img.get_height() != s:
			copy_img.resize(s, s, Image.INTERPOLATE_LANCZOS)
		png_blobs.append(copy_img.save_png_to_buffer())
	var count: int = sizes.size()
	var header_len: int = 6 + count * 16
	var out: PackedByteArray = PackedByteArray()
	out.resize(header_len)
	out[0] = 0
	out[1] = 0
	out[2] = 1
	out[3] = 0
	out[4] = count & 0xFF
	out[5] = (count >> 8) & 0xFF
	var data_offset: int = header_len
	for i in range(count):
		var s: int = sizes[i]
		var blob: PackedByteArray = png_blobs[i]
		var b_len: int = blob.size()
		var off: int = 6 + i * 16
		out[off + 0] = 0 if s >= 256 else s
		out[off + 1] = 0 if s >= 256 else s
		out[off + 2] = 0
		out[off + 3] = 0
		out[off + 4] = 1
		out[off + 5] = 0
		out[off + 6] = 32
		out[off + 7] = 0
		out[off + 8] = b_len & 0xFF
		out[off + 9] = (b_len >> 8) & 0xFF
		out[off + 10] = (b_len >> 16) & 0xFF
		out[off + 11] = (b_len >> 24) & 0xFF
		out[off + 12] = data_offset & 0xFF
		out[off + 13] = (data_offset >> 8) & 0xFF
		out[off + 14] = (data_offset >> 16) & 0xFF
		out[off + 15] = (data_offset >> 24) & 0xFF
		data_offset += b_len
	for blob in png_blobs:
		out.append_array(blob)
	return out

func _save_master_to_output(master_img: Image, raw_path: String, out_w: int, out_h: int, ico_sizes: Array) -> Dictionary:
	var res: Dictionary = resolve_safe_path(raw_path, false, false)
	if not bool(res.get("ok", false)):
		return res
	var abs_p: String = str(res["abs_path"])
	var rel_p: String = str(res["rel_path"])
	var parent_dir: String = abs_p.get_base_dir()
	if parent_dir != "" and not DirAccess.dir_exists_absolute(parent_dir):
		var mk_err: int = DirAccess.make_dir_recursive_absolute(parent_dir)
		if mk_err != OK:
			return {"ok": false, "error": "Не удалось создать папку для %s (код %d)" % [rel_p, mk_err]}
	var ext: String = rel_p.get_extension().to_lower()
	if ext == "ico":
		var ico_bytes: PackedByteArray = _encode_ico_from_master(master_img, ico_sizes)
		var f: FileAccess = FileAccess.open(abs_p, FileAccess.WRITE)
		if f == null:
			return {"ok": false, "error": "Не удалось записать ICO: " + rel_p}
		f.store_buffer(ico_bytes)
		f.close()
		return {"ok": true, "rel_path": rel_p, "abs_path": abs_p, "bytes": ico_bytes.size(), "desc": "%s (ICO %d байт)" % [rel_p, ico_bytes.size()]}
	var img_out: Image = master_img.duplicate()
	if out_w > 0 and out_h > 0 and (img_out.get_width() != out_w or img_out.get_height() != out_h):
		img_out.resize(out_w, out_h, Image.INTERPOLATE_LANCZOS)
	var serr: int = ERR_INVALID_DATA
	if ext == "webp":
		serr = img_out.save_webp(abs_p, false, 0.95)
	elif ext == "jpg" or ext == "jpeg":
		serr = img_out.save_jpg(abs_p, 0.94)
	else:
		serr = img_out.save_png(abs_p)
	if serr != OK:
		return {"ok": false, "error": "Не удалось сохранить %s (код %d)" % [rel_p, serr]}
	var fsz: int = 0
	var rf: FileAccess = FileAccess.open(abs_p, FileAccess.READ)
	if rf != null:
		fsz = rf.get_length()
		rf.close()
	return {"ok": true, "rel_path": rel_p, "abs_path": abs_p, "bytes": fsz, "desc": "%s (%dx%d, %d байт)" % [rel_p, img_out.get_width(), img_out.get_height(), fsz]}

func _tool_inspect_image(args: Dictionary) -> Dictionary:
	var raw_p: String = _arg_str(args, ["path", "file", "image", "base_image", "name"], "").strip_edges()
	var src_r: Dictionary = _resolve_image_source_path(raw_p)
	if not bool(src_r.get("ok", false)):
		return src_r
	var loaded: Dictionary = _load_image_rgba8(str(src_r["abs_path"]), 512)
	if not bool(loaded.get("ok", false)):
		return loaded
	var img: Image = loaded["image"] as Image
	var ico_frames_note: String = str(loaded.get("ico_frames", "")).strip_edges()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var trans_cnt: int = 0
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	var step: int = maxi(1, mini(w, h) / 128)
	var sampled: int = 0
	for y in range(0, h, step):
		for x in range(0, w, step):
			sampled += 1
			var a: float = img.get_pixel(x, y).a
			if a < 0.95:
				trans_cnt += 1
			if a > 0.05:
				min_x = mini(min_x, x)
				max_x = maxi(max_x, x)
				min_y = mini(min_y, y)
				max_y = maxi(max_y, y)
	var c_tl: Color = img.get_pixel(0, 0)
	var c_tr: Color = img.get_pixel(maxi(0, w - 1), 0)
	var c_bl: Color = img.get_pixel(0, maxi(0, h - 1))
	var c_br: Color = img.get_pixel(maxi(0, w - 1), maxi(0, h - 1))
	var trans_pct: float = (100.0 * float(trans_cnt) / maxf(1.0, float(sampled)))
	var bbox_s: String = "%d,%d..%d,%d" % [min_x, min_y, max_x, max_y] if max_x >= min_x else "пусто"
	var want_image: bool = bool(args.get("include_image", args.get("vision", args.get("view_image", false))))
	var corners_same: bool = (c_tl.to_html(false) == c_tr.to_html(false)) and (c_tl.to_html(false) == c_bl.to_html(false)) and (c_tl.to_html(false) == c_br.to_html(false))
	var ambiguous_reasons: Array[String] = []
	if max_x < min_x:
		ambiguous_reasons.append("область контента пуста")
	elif trans_pct > 5.0 and trans_pct < 85.0:
		ambiguous_reasons.append("смешанная прозрачность (%.1f%%)" % trans_pct)
	if not corners_same:
		ambiguous_reasons.append("разные цвета в углах")
	if ico_frames_note != "":
		ambiguous_reasons.append("мультиразмерный .ico")
	if w > 0 and h > 0 and (float(maxi(w, h)) / maxf(1.0, float(mini(w, h))) >= 2.6):
		ambiguous_reasons.append("нестандартные пропорции")
	var out_lines: Array[String] = [
		"Изображение: %s%s" % [str(src_r.get("label", raw_p)), " (прикреплённый референс пользователя)" if bool(src_r.get("is_reference", false)) else ""],
		"Размеры: %dx%d px" % [w, h],
	]
	if ico_frames_note != "":
		out_lines.append("Кадры ICO: %s (инспектируется наибольший %dx%d)" % [ico_frames_note, w, h])
	out_lines.append_array([
		"Прозрачные пиксели: %.1f%% (%s)" % [trans_pct, "есть альфа-канал" if trans_cnt > 0 else "непрозрачный фон — при необходимости используйте base_auto_remove_bg: true"],
		"Угловые цвета: #%s, #%s, #%s, #%s" % [c_tl.to_html(false), c_tr.to_html(false), c_bl.to_html(false), c_br.to_html(false)],
		"Область контента (bbox): %s" % bbox_s
	])
	var ret: Dictionary = {"ok": true, "output": "\n".join(out_lines)}
	var abs_img_p: String = str(src_r["abs_path"])
	if want_image:
		var preview_p: String = abs_img_p
		var low_p: String = abs_img_p.to_lower()
		if low_p.ends_with(".ico") or low_p.ends_with(".svg"):
			var tmp_p: String = ProjectSettings.globalize_path("user://tmp_inspect_%s.png" % str(Time.get_ticks_usec()))
			if img.save_png(tmp_p) == OK:
				preview_p = tmp_p
		ret["image_paths"] = [preview_p]
		out_lines.append("Визуальное превью прикреплено к следующему шагу для vision-анализа.")
		ret["output"] = "\n".join(out_lines)
	elif not ambiguous_reasons.is_empty():
		out_lines.append("Подсказка: результат неоднозначен (%s). Если задача требует визуально оценить картинку, вызови project_inspect_image повторно с \"include_image\": true." % ", ".join(ambiguous_reasons))
		ret["output"] = "\n".join(out_lines)
	return ret

func _tool_generate_icon(args: Dictionary) -> Dictionary:
	var primary_path: String = _arg_str(args, ["path", "output", "output_path", "file"], "").strip_edges()
	var outputs_v: Variant = args.get("outputs", [])
	var outputs_arr: Array = outputs_v as Array if outputs_v is Array else []
	if primary_path == "" and outputs_arr.is_empty():
		primary_path = "icon.png"
	var size_i: int = clampi(int(args.get("size", 512)), 16, 2048)
	var canvas_w: int = clampi(int(args.get("width", size_i)), 16, 2048)
	var canvas_h: int = clampi(int(args.get("height", size_i)), 16, 2048)

	var svg_main: String = _arg_str(args, ["svg", "background_svg", "svg_code"], "").strip_edges()
	var overlay_svg: String = _arg_str(args, ["overlay_svg", "foreground_svg"], "").strip_edges()
	var base_img_ref: String = _arg_str(args, ["base_image", "reference_image", "source_image", "input_image"], "").strip_edges()
	var bg_hex: String = _arg_str(args, ["bg_color", "background_color"], "").strip_edges()
	var grad_top_hex: String = _arg_str(args, ["bg_gradient_top", "gradient_top"], "").strip_edges()
	var grad_bot_hex: String = _arg_str(args, ["bg_gradient_bottom", "gradient_bottom"], "").strip_edges()

	if svg_main == "" and base_img_ref == "" and overlay_svg == "" and bg_hex == "" and grad_top_hex == "":
		return {"ok": false, "error": "Укажите svg, base_image, overlay_svg или параметры фона (bg_color / bg_gradient_top)."}

	var canvas: Image = Image.create_empty(canvas_w, canvas_h, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))

	# Слой 1A: Градиентный или сплошной фон
	if grad_top_hex != "" and grad_bot_hex != "":
		var ct: Color = _parse_color_safe(grad_top_hex, Color("#1e293b"))
		var cb: Color = _parse_color_safe(grad_bot_hex, Color("#0f172a"))
		var diag: bool = bool(args.get("bg_gradient_diagonal", false))
		for y in range(canvas_h):
			var fy: float = float(y) / maxf(1.0, float(canvas_h - 1))
			for x in range(canvas_w):
				var t: float = ((float(x) / maxf(1.0, float(canvas_w - 1))) * 0.45 + fy * 0.55) if diag else fy
				canvas.set_pixel(x, y, ct.lerp(cb, t))
	elif bg_hex != "":
		canvas.fill(_parse_color_safe(bg_hex, Color("#0f172a")))

	# Слой 1B: Основной / фоновый SVG (ThorVG)
	if svg_main != "":
		var r_svg: Dictionary = _rasterize_svg_rgba8(svg_main, canvas_w, canvas_h)
		if not bool(r_svg.get("ok", false)):
			return r_svg
		_alpha_blit(canvas, r_svg["image"] as Image, 0, 0, 1.0, Color(1, 1, 1, 1))

	# Слой 2: Пользовательский или проектный PNG-референс (обрезка, удаление фона, трим, свечение, масштаб)
	if base_img_ref != "":
		var src_r: Dictionary = _resolve_image_source_path(base_img_ref)
		if not bool(src_r.get("ok", false)):
			return src_r
		var loaded: Dictionary = _load_image_rgba8(str(src_r["abs_path"]), maxi(canvas_w, canvas_h))
		if not bool(loaded.get("ok", false)):
			return loaded
		var base_img: Image = loaded["image"] as Image
		# Опциональная обрезка части пользовательского PNG (нормализованные 0..1 координаты)
		var crop_v: Variant = args.get("base_crop", null)
		if crop_v is Dictionary:
			var cd: Dictionary = crop_v as Dictionary
			var cx: int = clampi(int(roundf(float(cd.get("x", 0.0)) * float(base_img.get_width()))), 0, maxi(0, base_img.get_width() - 1))
			var cy: int = clampi(int(roundf(float(cd.get("y", 0.0)) * float(base_img.get_height()))), 0, maxi(0, base_img.get_height() - 1))
			var cw_i: int = clampi(int(roundf(float(cd.get("w", 1.0)) * float(base_img.get_width()))), 1, base_img.get_width() - cx)
			var ch_i: int = clampi(int(roundf(float(cd.get("h", 1.0)) * float(base_img.get_height()))), 1, base_img.get_height() - cy)
			base_img = base_img.get_region(Rect2i(cx, cy, cw_i, ch_i))
		var rm_hex: String = _arg_str(args, ["base_remove_bg_color"], "").strip_edges()
		var bg_tol: float = float(args.get("base_bg_tolerance", 0.14))
		if bool(args.get("base_auto_remove_bg", false)):
			var corner_c: Color = base_img.get_pixel(0, 0)
			base_img = _remove_bg_color(base_img, corner_c, bg_tol, true)
		elif rm_hex != "":
			base_img = _remove_bg_color(base_img, _parse_color_safe(rm_hex, Color(1, 1, 1, 1)), bg_tol, true)
		if bool(args.get("base_auto_trim", true)):
			base_img = _trim_transparent_margins(base_img)
		var glow_hex: String = _arg_str(args, ["base_glow_color"], "").strip_edges()
		if glow_hex != "":
			var glow_r: float = float(args.get("base_glow_radius", maxf(6.0, float(mini(canvas_w, canvas_h)) * 0.03)))
			base_img = _apply_silhouette_glow(base_img, _parse_color_safe(glow_hex, Color("#8cff1a")), glow_r)
		var b_scale: float = clampf(float(args.get("base_scale", 0.80)), 0.05, 1.50)
		var target_box_w: float = float(canvas_w) * b_scale
		var target_box_h: float = float(canvas_h) * b_scale
		var aspect: float = float(base_img.get_width()) / maxf(1.0, float(base_img.get_height()))
		var fit_w: int = maxi(1, int(roundf(target_box_w)))
		var fit_h: int = maxi(1, int(roundf(float(fit_w) / maxf(0.01, aspect))))
		if float(fit_h) > target_box_h:
			fit_h = maxi(1, int(roundf(target_box_h)))
			fit_w = maxi(1, int(roundf(float(fit_h) * aspect)))
		base_img.resize(fit_w, fit_h, Image.INTERPOLATE_LANCZOS)
		var off_x: int = int(roundf((float(canvas_w - fit_w) * 0.5) + float(args.get("base_offset_x", 0.0)) * float(canvas_w)))
		var off_y: int = int(roundf((float(canvas_h - fit_h) * 0.5) + float(args.get("base_offset_y", 0.0)) * float(canvas_h)))
		var b_op: float = clampf(float(args.get("base_opacity", 1.0)), 0.0, 1.0)
		var b_tint_hex: String = _arg_str(args, ["base_tint"], "").strip_edges()
		var b_tint: Color = _parse_color_safe(b_tint_hex, Color(1, 1, 1, 1)) if b_tint_hex != "" else Color(1, 1, 1, 1)
		_alpha_blit(canvas, base_img, off_x, off_y, b_op, b_tint)

	# Слой 3: Поверхностный SVG (рамка, блик, бейдж, текст)
	if overlay_svg != "":
		var r_ov: Dictionary = _rasterize_svg_rgba8(overlay_svg, canvas_w, canvas_h)
		if not bool(r_ov.get("ok", false)):
			return r_ov
		_alpha_blit(canvas, r_ov["image"] as Image, 0, 0, 1.0, Color(1, 1, 1, 1))

	# Слой 4: Скруглённая маска (squircle / rounded icon / circle)
	var cr_pct: float = float(args.get("corner_radius_pct", 0.0))
	if cr_pct > 0.05:
		_apply_rounded_rect_mask(canvas, cr_pct)

	var saved_descs: Array[String] = []
	var first_abs: String = ""
	var first_rel: String = ""

	# Сохранение исходного SVG, если указано save_svg_path (впекаем фон/градиент, чтобы SVG совпадал с PNG/.ico)
	var save_svg_p: String = _arg_str(args, ["save_svg_path"], "").strip_edges()
	if save_svg_p != "" and (svg_main != "" or overlay_svg != ""):
		var svg_out_src: String = svg_main if svg_main != "" else overlay_svg
		if (bg_hex != "" or grad_top_hex != "" or grad_bot_hex != "") and svg_out_src.contains("<svg"):
			var open_end: int = svg_out_src.find(">", svg_out_src.find("<svg"))
			if open_end > 0:
				var rx_str: String = (" rx=\"%.1f%%\" ry=\"%.1f%%\"" % [cr_pct, cr_pct]) if cr_pct > 0.05 else ""
				var bg_svg_frag: String = ""
				if grad_top_hex != "" or grad_bot_hex != "":
					var c1s: String = grad_top_hex if grad_top_hex != "" else (bg_hex if bg_hex != "" else "#1e293b")
					var c2s: String = grad_bot_hex if grad_bot_hex != "" else (bg_hex if bg_hex != "" else "#0f172a")
					var x2_v: String = "100%" if bool(args.get("bg_gradient_diagonal", false)) else "0%"
					bg_svg_frag = "<defs><linearGradient id=\"mwaiBg\" x1=\"0%\" y1=\"0%\" x2=\"" + x2_v + "\" y2=\"100%\"><stop offset=\"0%\" stop-color=\"" + c1s + "\"/><stop offset=\"100%\" stop-color=\"" + c2s + "\"/></linearGradient></defs><rect width=\"100%\" height=\"100%\"" + rx_str + " fill=\"url(#mwaiBg)\"/>"
				else:
					bg_svg_frag = "<rect width=\"100%\" height=\"100%\"" + rx_str + " fill=\"" + bg_hex + "\"/>"
				svg_out_src = svg_out_src.substr(0, open_end + 1) + bg_svg_frag + svg_out_src.substr(open_end + 1)
		var w_svg_res: Dictionary = _tool_write_file({"path": save_svg_p, "content": svg_out_src})
		if bool(w_svg_res.get("ok", false)):
			saved_descs.append(save_svg_p + " (SVG)")

	var has_ico_out: bool = primary_path.to_lower().ends_with(".ico")
	var default_ico_sizes: Array = args.get("ico_sizes", [16, 24, 32, 48, 64, 128, 256]) if args.get("ico_sizes", []) is Array else [16, 24, 32, 48, 64, 128, 256]
	if primary_path != "":
		var sr: Dictionary = _save_master_to_output(canvas, primary_path, canvas_w, canvas_h, default_ico_sizes)
		if not bool(sr.get("ok", false)):
			return sr
		saved_descs.append(str(sr.get("desc", primary_path)))
		first_abs = str(sr.get("abs_path", ""))
		first_rel = str(sr.get("rel_path", ""))

	for ov in outputs_arr:
		if not (ov is Dictionary):
			continue
		var od: Dictionary = ov as Dictionary
		var op: String = _arg_str(od, ["path", "file"], "").strip_edges()
		if op == "":
			continue
		if op.to_lower().ends_with(".ico"):
			has_ico_out = true
		var osz: int = clampi(int(od.get("size", 0)), 0, 2048)
		var ow: int = clampi(int(od.get("width", osz)), 0, 2048)
		var oh: int = clampi(int(od.get("height", osz)), 0, 2048)
		var o_icos: Array = od.get("sizes", default_ico_sizes) if od.get("sizes", []) is Array else default_ico_sizes
		var sr2: Dictionary = _save_master_to_output(canvas, op, ow, oh, o_icos)
		if not bool(sr2.get("ok", false)):
			return sr2
		saved_descs.append(str(sr2.get("desc", op)))
		if first_abs == "":
			first_abs = str(sr2.get("abs_path", ""))
			first_rel = str(sr2.get("rel_path", ""))

	# Диагностика прозрачности мастер-холста (предупреждаем, если иконка получилась почти пустой без фона)
	var sample_step: int = maxi(1, int(mini(canvas_w, canvas_h) / 64))
	var tot_px: int = 0
	var transp_px: int = 0
	var sy: int = 0
	while sy < canvas_h:
		var sx: int = 0
		while sx < canvas_w:
			tot_px += 1
			if canvas.get_pixel(sx, sy).a < 0.15:
				transp_px += 1
			sx += sample_step
		sy += sample_step
	var transp_pct: int = int(roundf(100.0 * float(transp_px) / maxf(1.0, float(tot_px))))
	var out_msg: String = "✓ Сгенерированы иконки/изображения (%d):\n- %s" % [saved_descs.size(), "\n- ".join(saved_descs)]
	if has_ico_out and transp_pct >= 72:
		out_msg += "\n⚠️ Внимание: %d%% пикселей холста прозрачны — убедитесь, что для Windows .ico задан фон (bg_color или bg_gradient_top/bottom), чтобы иконка совпадала с Android/Linux." % transp_pct
	return {
		"ok": true,
		"output": out_msg,
		"file_path": first_abs,
		"rel_path": first_rel
	}

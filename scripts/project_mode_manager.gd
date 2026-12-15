class_name ProjectModeManager
extends RefCounted

const CONFIG_PATH: String = "user://project_mode.json"
const PROJECT_META_DIR: String = ".mwai_project"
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
	"project_get_standard_agents_template"
]

static var _contexts_root_override: String = ""

var is_active: bool = false
var was_active_on_exit: bool = false
var active_project_dir: String = ""
var last_project_dir: String = ""
var contexts_root_dir: String = ""
var recent_projects: Array[String] = []
var loaded_agents_files: Array[String] = []
var git_manager: GitGithubManager = null

func _init() -> void:
	load_config()

func set_git_manager(gm: GitGithubManager) -> void:
	git_manager = gm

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

	var sec3: String = ""
	if git_enabled:
		var git_loc_rule: String = "Папка `.git` автоматически создаётся и хранится во **внешней папке Git**, заданной в настройках программы (внутри рабочей папки проекта `.git` не создаётся)." if uses_external_git else "Репозиторий `.git` хранится стандартно внутри папки проекта."
		var push_rule: String = "Агенту разрешены создание репозиториев на GitHub (`github_create_repo`), отправка коммитов (`git_push`) и тегов (`git_tag` + `git_push`). Если пользователь указал имя нового репозитория — создай его сам через `github_create_repo` (локальный/внешний Git и `origin` настроятся автоматически)." if allow_push else "Отправка на сервер (`git_push`) и создание репозиториев сейчас отключены в настройках — выполняй локальные коммиты (`git_commit`) и сообщай пользователю, что изменения готовы к отправке."
		var verify_rule: String = "Основной способ сборки и проверки проекта — **GitHub Actions CI**: поддерживай workflow в `.github/workflows/`, после `git_commit` → `git_push` вызывай `github_actions_wait` для ожидания сборки; если сборка упала — разбери полученный лог ошибки, исправь код и повтори цикл до зелёного результата."
		var local_rule: String = "\n- Опционально включён инструмент `project_run_command` — при необходимости можно выполнять быстрые локальные проверки в папке проекта до отправки на GitHub." if allow_local_cmds else "\n- Локальные команды сборки отключены: не пытайся писать обходные скрипты для локальной сборки, используй GitHub Actions CI."
		sec3 = """## 3. Автоматизация Git, GitHub и CI (встроенные инструменты программы)
В программе включена встроенная интеграция Git и GitHub (`server: "git"`) — внешние самописные скрипты пуша создавать НЕ нужно:
- %s
- %s
- %s%s
- Используй понятные сообщения коммитов в стиле Conventional Commits (`feat:`, `fix:`, `chore:`).""" % [git_loc_rule, push_rule, verify_rule, local_rule]
	else:
		sec3 = """## 3. Базовая схема скриптов воркспейса (Git / GitHub / CI)
Встроенная интеграция Git/GitHub сейчас выключена. Если проект публикуется вручную через скрипты, поддерживай понятные обезличенные скрипты (`scripts/setup_workspace.ps1/.sh` для настройки окружения без личных данных в коде и `scripts/push_release.ps1/.sh` для проверки, коммита, тегирования и отправки в CI), либо включи встроенную интеграцию Git и GitHub в настройках приложения."""

	var tpl: String = """# AGENTS.md — Инструкции для ИИ-агента (%s)

Этот файл задаёт базовые правила разработки, безопасности и автоматизации в проекте и автоматически подстраивается под текущие настройки приложения. Вы можете свободно дополнять его спецификой вашего стека и архитектуры.

## 1. Границы песочницы и безопасность
- Работай строго внутри корневой папки проекта и её подпапок.
- **Никогда не храни в коде, workflow и скриптах личные данные, токены, API-ключи, пароли или приватные email.**
- Для локальных параметров окружения используй некоммитируемые файлы (например, `.env.local`) и обязательно добавляй их в `.gitignore`.
- Перед изменением существующего файла сначала прочитай его (`project_read_file`), затем вноси аккуратные точечные правки (`project_edit_file`).

## 2. Инженерные принципы
- Поддерживай чистую модульную структуру, избегай дублирования и не ломай существующий рабочий функционал без необходимости.
- Веди семантическое версионирование (`MAJOR.MINOR.PATCH`, например `0.1.0 -> 0.1.1`) и обновляй `CHANGELOG.md` при каждом значимом изменении.
- Выполняй поставленную задачу автономно до полного рабочего результата, останавливаясь только когда задача готова, нужны вводные от пользователя или возникла непреодолимая сложность.
- Сообщай кратко и по делу: что изменено, чем проверено и какие шаги (если нужны) требуются от пользователя.

%s

## 4. Дополнительная документация проекта
Если в проекте есть дополнительные `.md`-файлы с архитектурой, спецификациями или правилами стиля — ссылайся на них из этого файла (например, `docs/ARCHITECTURE.md`), и агент будет автоматически подгружать их в контекст.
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

Требования к объединению:
1. Полностью сохрани все специфичные правила, архитектуру, стек и предпочтения пользователя из текущего `%s`.
2. Приведи разделы безопасности, Git/GitHub/CI и автоматизации в соответствие с актуальным шаблоном ниже, избегая дублирования и противоречий.
3. Запиши итоговый файл через инструмент `project_write_file` (в `AGENTS.md`) и кратко сообщи, что было обновлено.

=== ТЕКУЩИЙ %s ===
%s

=== АКТУАЛЬНЫЙ РЕКОМЕНДУЕМЫЙ ШАБЛОН ===
%s""" % [existing_name, existing_name, existing_name, existing_txt, default_tpl]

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
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	_save_shared_registry_meta(slug, active_project_dir)
	return true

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
		out.append("@@ -%d,%d +%d,%d @@" % [a_start, a_cnt, b_start, b_cnt])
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
	lines.append("Правила безопасности и работы:")
	lines.append("1. Все файловые операции выполняются АВТОНОМНО без подтверждения пользователя и СТРОГО внутри папки проекта (выход за пределы корневой папки технически заблокирован).")
	lines.append("2. Выполняй задачу пользователя до конца самостоятельно: вызывай нужные инструменты подряд (изучение, чтение, правки, проверки), пока задача не будет полностью выполнена. Останавливайся и обращайся к пользователю ТОЛЬКО если задача завершена, требуются уточняющие вводные или возникла непреодолимая сложность.")
	lines.append("3. Для создания и изменения файлов проекта ВСЕГДА используй project_write_file или project_edit_file (единый механизм записи прямо в проект; блоки ```file:path``` в режиме проекта тоже сохраняются в папку проекта). Перед изменением существующего файла сначала прочитай его через project_read_file.")
	lines.append("4. Кодировка файлов: параметр \"encoding\" поддерживает \"utf-8\", \"utf-8-bom\", \"utf-16-le\". Для PowerShell-скриптов (.ps1/.psm1/.psd1) автоматически применяется \"utf-8-bom\" (UTF-8 with BOM), если не указано иное; при редактировании существующий BOM сохраняется.")
	lines.append("5. ВАЖНО — не путай AGENTS.md проекта с инструкциями внешних MCP-серверов (например Tasky и др.): инструкции MCP относятся ТОЛЬКО к вызовам этих MCP-серверов. Если пользователь просит проверить или сравнить AGENTS.md проекта со стандартным шаблоном программы — вызови инструмент project_get_standard_agents_template и сравнивай именно с ним.")
	lines.append("6. Для вызова инструментов проекта используй ТОЧНО этот формат блока (можно вызывать несколько инструментов подряд):")
	lines.append("<mcp_call>{\"server\":\"project\",\"tool\":\"project_read_file\",\"arguments\":{\"path\":\"README.md\"}}</mcp_call>")
	lines.append("(Также поддерживаются блоки ```mcp_call ... ```.)")
	lines.append("Доступные инструменты проекта (server: \"project\"):")
	lines.append("- project_list_files: {\"path\": \"\", \"max_depth\": 3} — список файлов и папок в проекте")
	lines.append("- project_read_file: {\"path\": \"dir/file.ext\", \"start_line\": 1, \"end_line\": 250} — чтение файла с номерами строк")
	lines.append("- project_write_file: {\"path\": \"dir/file.ext\", \"content\": \"...\", \"encoding\": \"utf-8|utf-8-bom|utf-16-le\"} — создать или полностью перезаписать файл в проекте (папки создаются автоматически, возвращается git-diff)")
	lines.append("- project_edit_file: {\"path\": \"dir/file.ext\", \"old_text\": \"точный фрагмент\", \"new_text\": \"новый фрагмент\", \"replace_all\": false, \"encoding\": \"\"} — точечное редактирование файла (возвращается git-diff)")
	lines.append("- project_delete_file: {\"path\": \"dir/file.ext\"} — удалить файл или пустую папку внутри проекта")
	lines.append("- project_search_text: {\"query\": \"текст\", \"path\": \"\", \"max_results\": 40} — поиск подстроки по файлам проекта")
	lines.append("- project_get_standard_agents_template: {} — получить встроенный эталонный шаблон AGENTS.md приложения для сравнения или слияния")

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

func execute_tool(tool_name: String, args: Dictionary) -> Dictionary:
	var t_name: String = normalize_project_tool_name(tool_name)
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
		return {"ok": false, "error": "Фрагмент old_text не найден в %s. Сначала прочитайте актуальное содержимое через project_read_file." % rel_p}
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

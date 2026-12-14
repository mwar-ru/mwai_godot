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
	"project_search_text"
]

static var _contexts_root_override: String = ""

var is_active: bool = false
var active_project_dir: String = ""
var last_project_dir: String = ""
var contexts_root_dir: String = ""
var recent_projects: Array[String] = []
var loaded_agents_files: Array[String] = []

func _init() -> void:
	load_config()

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
		"contexts_root_dir": contexts_root_dir,
		"last_project_dir": last_project_dir,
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

static func get_default_agents_template(project_name: String = "") -> String:
	var title_name: String = project_name.strip_edges() if project_name.strip_edges() != "" else "Project"
	var tpl: String = """# AGENTS.md — Инструкции для ИИ-агента (%s)

Этот файл задаёт базовые правила разработки, безопасности и автоматизации релиза в проекте. Вы можете свободно дополнять его спецификой вашего стека и архитектуры.

## 1. Границы песочницы и безопасность
- Работай строго внутри корневой папки проекта и её подпапок.
- **Никогда не храни в коде и скриптах личные данные, токены, API-ключи, пароли или приватные email.**
- Для локальных параметров окружения используй некоммитируемые файлы (например, `.workspace.local.json`, `.env.local`) и обязательно добавляй их в `.gitignore`.
- Перед изменением существующего файла сначала прочитай его (`project_read_file`), затем вноси аккуратные точечные правки (`project_edit_file`).

## 2. Инженерные принципы
- Поддерживай чистую модульную структуру, избегай дублирования и не ломай существующий рабочий функционал без необходимости.
- Веди семантическое версионирование (`MAJOR.MINOR.PATCH`, например `0.1.0 -> 0.1.1`) и обновляй `CHANGELOG.md` при каждом значимом изменении.
- Перед отправкой изменений в репозиторий обязательно проверяй сборку, синтаксис и линтер (если настроены в проекте).
- Сообщай кратко и по делу: что изменено, чем проверено и какие шаги требуются от пользователя.

## 3. Базовая схема скриптов воркспейса (Git / GitHub / CI)
Если проект публикуется в Git / GitHub, поддерживай **два понятных скрипта** (PowerShell `.ps1` для Windows и/или Bash `.sh` для Linux/macOS — в зависимости от ОС):

### Скрипт 1 — Настройка воркспейса (`scripts/setup_workspace.ps1` или `scripts/setup_workspace.sh`)
Назначение: один раз (или при переносе на новое устройство) подготовить окружение без хардкода личных данных:
1. Определить расположение Git-репозитория (учитывать случай, когда путь Git-репозитория отличается от рабочей папки проекта, и сохранять привязку в локальный `.workspace.local.json`).
2. Проверить и при необходимости интерактивно настроить локальные `git config user.name` и `git config user.email` (например, `Your Name`, `you@example.com` — только локально, не в коде).
3. Если используется GitHub — проверить `remote origin` (например, `https://github.com/your-org/your-repo.git`), доступность SSH/HTTPS или GitHub CLI (`gh auth status`), не записывая токены в файлы репозитория.
4. Проверить наличие нужных инструментов сборки/линтера и убедиться, что локальные конфиги добавлены в `.gitignore`.

### Скрипт 2 — Публикация правок / релиза (`scripts/push_release.ps1` или `scripts/push_release.sh`)
Назначение: безопасно закоммитить и отправить изменения на удалённый сервер / CI-сборку одной командой:
1. Прочитать локальные настройки из `.workspace.local.json` (включая путь к Git-репозиторию, если он вынесен отдельно).
2. Запустить локальную проверку (сборка / тесты / линтер) и прервать публикацию при ошибке.
3. Показать краткий `git status` / `git diff --stat`, сформировать понятный коммит (Conventional Commits: `feat:`, `fix:`, `chore:`).
4. При релизе новой версии — создать аннотированный тег `vX.Y.Z` и отправить ветку и тег (`git push` / `git push --tags`), чтобы удалённый CI (например, GitHub Actions) собрал артефакты.

## 4. Дополнительная документация проекта
Если в проекте есть дополнительные `.md`-файлы с архитектурой, спецификациями или правилами стиля — ссылайся на них из этого файла (например, `docs/ARCHITECTURE.md`), и агент будет автоматически подгружать их в контекст.
""" % title_name
	return tpl

func ensure_default_agents_md() -> Dictionary:
	if not is_active or active_project_dir == "":
		return {"ok": false, "created": false}
	if has_agents_md(active_project_dir):
		return {"ok": true, "created": false}
	var target: String = active_project_dir.path_join("AGENTS.md")
	var f: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "created": false, "error": "Не удалось создать AGENTS.md"}
	f.store_string(get_default_agents_template(get_active_project_name()))
	f.close()
	return {"ok": true, "created": true, "path": target}

func overwrite_agents_md_with_default() -> Dictionary:
	if not is_active or active_project_dir == "":
		return {"ok": false, "error": "Режим «Ведение проекта» не активен."}
	var target: String = active_project_dir.path_join("AGENTS.md")
	var f: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Не удалось записать AGENTS.md"}
	f.store_string(get_default_agents_template(get_active_project_name()))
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
	var default_tpl: String = get_default_agents_template(get_active_project_name())
	if existing_txt.strip_edges() == "":
		return "Создай файл `AGENTS.md` в корне проекта с базовыми принципами работы, используя этот шаблон:\n\n" + default_tpl
	return """Обнови файл `%s` в корне проекта: аккуратно объедини (смержи) существующие пользовательские инструкции проекта с базовыми рекомендуемыми принципами работы ниже.

Требования к объединению:
1. Полностью сохрани все специфичные правила, архитектуру, команды и предпочтения пользователя из текущего `%s`.
2. Добавь недостающие разделы из базового шаблона (безопасность песочницы, запрет хранения секретов/личных данных в коде, двухскриптовую схему воркспейса setup_workspace + push_release, семантическое версионирование и проверку перед пушем), избегая дублирования.
3. Запиши итоговый файл через инструмент `project_write_file` (в `AGENTS.md`) и кратко сообщи, что было добавлено и объединено.

=== ТЕКУЩИЙ %s ===
%s

=== БАЗОВЫЙ РЕКОМЕНДУЕМЫЙ ШАБЛОН ===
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

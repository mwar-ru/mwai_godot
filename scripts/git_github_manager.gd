class_name GitGithubManager
extends RefCounted

## Native Desktop Git CLI (supporting both in-project .git and automatic external
## <external_git_root>/<reponame>.git) + Multi-Provider Hosting / CI REST API
## (GitHub, Gitea/Forgejo, GitLab, Generic Git) with automatic Desktop curl TLS fallback.

const CONFIG_PATH: String = "user://git_github_config.json"
const DEFAULT_TIMEOUT_SEC: float = 45.0
const MAX_OUTPUT_CHARS: int = 16000

const PROVIDER_GITHUB: String = "github"
const PROVIDER_GITEA: String = "gitea"
const PROVIDER_GITLAB: String = "gitlab"
const PROVIDER_GENERIC: String = "generic"

const GIT_GITHUB_TOOLS: Array = [
	"git_status",
	"git_diff",
	"git_log",
	"git_commit",
	"git_push",
	"git_pull",
	"git_sync",
	"git_restore",
	"git_branch",
	"git_tag",
	"git_init_or_sync_remote",
	"git_repair_state",
	"github_create_repo",
	"github_set_repo_visibility",
	"github_rename_repo",
	"github_actions_status",
	"github_actions_wait",
	"github_actions_logs",
	"ci_fetch_artifact_images",
	"project_run_command",
]

var enabled: bool = false
var allow_push: bool = false
var allow_local_commands: bool = false
var user_name: String = ""
var user_email: String = ""
var provider: String = PROVIDER_GITHUB
var provider_profiles: Dictionary = {}
## Kept in sync with provider_profiles["github"]["token"] for seamless v0.7.5 backward compatibility
var github_token: String = ""
var external_git_root: String = ""
var default_github_repo: String = ""
## Per-project overrides keyed by normalized project directory path:
## { "<norm_dir>": { "git_dir": String, "remote_url": String, "github_repo": String, "default_branch": String } }
var projects: Dictionary = {}
var _temp_seq: int = 0


func _init() -> void:
	_ensure_default_profiles()
	load_config()


func _ensure_default_profiles() -> void:
	var defaults: Dictionary = {
		PROVIDER_GITHUB: {"base_url": "https://github.com", "token": ""},
		PROVIDER_GITEA: {"base_url": "", "token": ""},
		PROVIDER_GITLAB: {"base_url": "https://gitlab.com", "token": ""},
		PROVIDER_GENERIC: {"base_url": "", "token": ""},
	}
	for k in defaults.keys():
		if not provider_profiles.has(k) or not (provider_profiles[k] is Dictionary):
			provider_profiles[k] = (defaults[k] as Dictionary).duplicate(true)
		else:
			var prof: Dictionary = provider_profiles[k] as Dictionary
			if not prof.has("base_url"):
				prof["base_url"] = str((defaults[k] as Dictionary)["base_url"])
			if not prof.has("token"):
				prof["token"] = ""


static func is_desktop_supported() -> bool:
	var os_name: String = OS.get_name()
	return os_name in ["Windows", "macOS", "Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"]


static func normalize_git_tool_name(tool_name: String) -> String:
	var t: String = tool_name.strip_edges().to_lower()
	match t:
		"status":
			return "git_status"
		"diff":
			return "git_diff"
		"log", "commits":
			return "git_log"
		"commit":
			return "git_commit"
		"push":
			return "git_push"
		"pull", "fetch":
			return "git_pull"
		"sync", "git_sync", "sync_with_remote", "import_remote":
			return "git_sync"
		"restore", "checkout_file", "revert_file":
			return "git_restore"
		"branch", "checkout", "switch":
			return "git_branch"
		"tag":
			return "git_tag"
		"init", "git_init", "sync_remote":
			return "git_init_or_sync_remote"
		"repair", "repair_git", "git_repair", "git_abort_rebase", "git_fix_state", "git_clean_lock":
			return "git_repair_state"
		"create_repo", "create_repository", "github_create_repository", "git_host_create_repo", "host_create_repo":
			return "github_create_repo"
		"set_repo_visibility", "repo_visibility", "git_set_repo_visibility", "make_repo_public", "make_repo_private":
			return "github_set_repo_visibility"
		"rename_repo", "git_rename_repo", "rename_repository":
			return "github_rename_repo"
		"actions_status", "ci_status", "workflow_status", "github_actions", "pipeline_status":
			return "github_actions_status"
		"actions_wait", "wait_actions", "wait_ci", "github_wait_actions", "ci_wait", "pipeline_wait":
			return "github_actions_wait"
		"actions_logs", "ci_logs", "job_logs", "workflow_logs", "pipeline_logs":
			return "github_actions_logs"
		"github_actions_artifacts", "ci_artifacts", "ci_screenshots", "fetch_ci_screenshots", "actions_screenshots":
			return "ci_fetch_artifact_images"
		"run_command", "run_cmd", "exec_command":
			return "project_run_command"
		_:
			return t


static func is_git_github_tool(tool_name: String) -> bool:
	var clean: String = normalize_git_tool_name(tool_name)
	return clean in GIT_GITHUB_TOOLS


static func normalize_path(raw_path: String) -> String:
	var p: String = raw_path.strip_edges().replace("\\", "/")
	while p.ends_with("/") and p.length() > 1 and not (p.length() == 3 and p[1] == ":"):
		p = p.substr(0, p.length() - 1)
	return p


static func normalize_base_url(raw_url: String) -> String:
	var u: String = raw_url.strip_edges()
	while u.ends_with("/"):
		u = u.substr(0, u.length() - 1)
	return u


static func sanitize_repo_name(raw_name: String) -> String:
	var s: String = raw_name.strip_edges()
	if s.contains("/"):
		var parts: PackedStringArray = s.split("/", false)
		if parts.size() > 0:
			s = parts[parts.size() - 1]
	if s.to_lower().ends_with(".git"):
		s = s.substr(0, s.length() - 4)
	var out: String = ""
	for i in range(s.length()):
		var ch: String = s.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var is_alnum: bool = (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
		if is_alnum or ch in ["-", "_", "."]:
			out += ch
		elif ch == " ":
			out += "-"
	out = out.strip_edges()
	while out.begins_with("."):
		out = out.substr(1)
	return out if not out.is_empty() else "project"


func get_active_provider() -> String:
	var p: String = provider.strip_edges().to_lower()
	if p in [PROVIDER_GITHUB, PROVIDER_GITEA, PROVIDER_GITLAB, PROVIDER_GENERIC]:
		return p
	return PROVIDER_GITHUB


func get_provider_label(p_id: String = "") -> String:
	var p: String = p_id.strip_edges().to_lower() if not p_id.strip_edges().is_empty() else get_active_provider()
	match p:
		PROVIDER_GITHUB:
			return "GitHub"
		PROVIDER_GITEA:
			return "Gitea / Forgejo"
		PROVIDER_GITLAB:
			return "GitLab"
		PROVIDER_GENERIC:
			return "Только Git (свой сервер / SSH)"
		_:
			return "GitHub"


func get_provider_token(p_id: String = "") -> String:
	_ensure_default_profiles()
	var p: String = p_id.strip_edges().to_lower() if not p_id.strip_edges().is_empty() else get_active_provider()
	if not provider_profiles.has(p):
		return github_token.strip_edges() if p == PROVIDER_GITHUB else ""
	var prof: Dictionary = provider_profiles[p] as Dictionary
	var tok: String = str(prof.get("token", "")).strip_edges()
	if tok.is_empty() and p == PROVIDER_GITHUB and not github_token.strip_edges().is_empty():
		return github_token.strip_edges()
	return tok


func set_provider_token(p_id: String, tok: String) -> void:
	_ensure_default_profiles()
	var p: String = p_id.strip_edges().to_lower() if not p_id.strip_edges().is_empty() else get_active_provider()
	if not (p in [PROVIDER_GITHUB, PROVIDER_GITEA, PROVIDER_GITLAB, PROVIDER_GENERIC]):
		p = PROVIDER_GITHUB
	var prof: Dictionary = provider_profiles[p] as Dictionary
	prof["token"] = tok.strip_edges()
	provider_profiles[p] = prof
	if p == PROVIDER_GITHUB:
		github_token = tok.strip_edges()


func get_provider_base_url(p_id: String = "") -> String:
	_ensure_default_profiles()
	var p: String = p_id.strip_edges().to_lower() if not p_id.strip_edges().is_empty() else get_active_provider()
	var prof: Dictionary = provider_profiles.get(p, {}) as Dictionary
	var u: String = normalize_base_url(str(prof.get("base_url", "")))
	if u.is_empty():
		if p == PROVIDER_GITHUB:
			return "https://github.com"
		if p == PROVIDER_GITLAB:
			return "https://gitlab.com"
	return u


func set_provider_base_url(p_id: String, url: String) -> void:
	_ensure_default_profiles()
	var p: String = p_id.strip_edges().to_lower() if not p_id.strip_edges().is_empty() else get_active_provider()
	if not (p in [PROVIDER_GITHUB, PROVIDER_GITEA, PROVIDER_GITLAB, PROVIDER_GENERIC]):
		return
	var prof: Dictionary = provider_profiles[p] as Dictionary
	prof["base_url"] = normalize_base_url(url)
	provider_profiles[p] = prof


func get_active_token() -> String:
	return get_provider_token(get_active_provider())


func get_active_base_url() -> String:
	return get_provider_base_url(get_active_provider())


func get_token_settings_url(p_id: String = "") -> String:
	var p: String = p_id.strip_edges().to_lower() if not p_id.strip_edges().is_empty() else get_active_provider()
	var base: String = get_provider_base_url(p)
	match p:
		PROVIDER_GITHUB:
			return "https://github.com/settings/tokens"
		PROVIDER_GITEA:
			return (base + "/user/settings/applications") if not base.is_empty() else "https://docs.gitea.com/development/api-usage"
		PROVIDER_GITLAB:
			return (base + "/-/user_settings/personal_access_tokens") if not base.is_empty() else "https://gitlab.com/-/user_settings/personal_access_tokens"
		_:
			return ""


func get_workflow_hint(p_id: String = "") -> String:
	var p: String = p_id.strip_edges().to_lower() if not p_id.strip_edges().is_empty() else get_active_provider()
	match p:
		PROVIDER_GITHUB:
			return ".github/workflows/*.yml (GitHub Actions)"
		PROVIDER_GITEA:
			return ".gitea/workflows/*.yml или .github/workflows/*.yml (Gitea Actions)"
		PROVIDER_GITLAB:
			return ".gitlab-ci.yml (GitLab CI)"
		_:
			return "локальный Git / произвольный remote"


func get_token_permissions_guide(p_id: String = "") -> String:
	var p: String = p_id.strip_edges().to_lower() if not p_id.strip_edges().is_empty() else get_active_provider()
	match p:
		PROVIDER_GITHUB:
			return "GitHub PAT (рекомендуется Classic PAT с правами: repo + workflow).\n• Для git push, создания репо, смены public/private и переименования:\n  - Classic PAT: галочки repo и workflow.\n  - Fine-grained PAT: Contents (Read & write), Actions (Read & write), Workflows (Read & write), Administration (Read & write — нужно для создания, public/private и переименования)."
		PROVIDER_GITEA:
			return "Gitea / Forgejo Access Token:\n• Настройки → Приложения → Создать токен.\n• Нужные права: write:repository (код, push, создание, видимость, переименование) и read:user."
		PROVIDER_GITLAB:
			return "GitLab Personal Access Token:\n• User Settings → Access Tokens.\n• Нужные права: api (создание, push, CI, видимость public/private, переименование) или write_repository + read_api для базовой работы."
		_:
			return "Режим «Только локальный Git»: токен API не нужен. Используется локальный git CLI и ваши системные SSH-ключи или Credential Manager."


func _extract_host_from_url(url: String) -> String:
	var u: String = url.strip_edges()
	if u.is_empty():
		return ""
	var rx_http: RegEx = RegEx.new()
	rx_http.compile("^https?://(?:[^/@]+@)?([^/]+)")
	var m1: RegExMatch = rx_http.search(u)
	if m1 != null:
		return m1.get_string(1).strip_edges().to_lower()
	var rx_ssh: RegEx = RegEx.new()
	rx_ssh.compile("^(?:ssh://)?(?:[^@]+@)?([^:/]+)")
	var m2: RegExMatch = rx_ssh.search(u)
	if m2 != null:
		return m2.get_string(1).strip_edges().to_lower()
	return ""


func _normalize_repo_id(raw: String) -> String:
	var s: String = raw.strip_edges()
	if s.is_empty():
		return ""
	var from_url: String = _extract_owner_repo_from_url(s)
	if not from_url.is_empty():
		s = from_url
	while s.begins_with("/"):
		s = s.substr(1)
	while s.ends_with("/"):
		s = s.substr(0, s.length() - 1)
	if s.to_lower().ends_with(".git"):
		s = s.substr(0, s.length() - 4)
	return s.strip_edges().to_lower()


func _normalize_remote_url(raw: String) -> String:
	var s: String = raw.strip_edges()
	if s.is_empty():
		return ""
	var rx_cred: RegEx = RegEx.new()
	rx_cred.compile("^(https?://)[^/@]+@")
	s = rx_cred.sub(s, "$1", false)
	while s.ends_with("/"):
		s = s.substr(0, s.length() - 1)
	if s.to_lower().ends_with(".git"):
		s = s.substr(0, s.length() - 4)
	return s.to_lower()


func get_live_origin_url_async(tree: SceneTree, project_dir: String) -> String:
	var norm_proj: String = normalize_path(project_dir)
	if norm_proj.is_empty() or not is_desktop_supported() or tree == null:
		return ""
	var r: Dictionary = await _run_git_async(tree, norm_proj, ["remote", "get-url", "origin"], false, 8.0)
	if bool(r.get("ok", false)):
		return str(r.get("output", "")).strip_edges()
	return ""


func get_bound_project_repo_info(project_dir: String, live_origin_url: String = "") -> Dictionary:
	var pcfg: Dictionary = get_project_config(project_dir)
	var cfg_url: String = str(pcfg.get("remote_url", "")).strip_edges()
	var cfg_repo: String = str(pcfg.get("github_repo", "")).strip_edges()
	if cfg_repo.is_empty() and not cfg_url.is_empty():
		cfg_repo = _extract_owner_repo_from_url(cfg_url)
	var live_url: String = live_origin_url.strip_edges()
	var live_repo: String = _extract_owner_repo_from_url(live_url) if not live_url.is_empty() else ""
	var eff_repo: String = cfg_repo if not cfg_repo.is_empty() else live_repo
	var eff_url: String = cfg_url if not cfg_url.is_empty() else live_url
	return {
		"configured_repo": cfg_repo,
		"configured_url": cfg_url,
		"live_origin_url": live_url,
		"live_origin_repo": live_repo,
		"effective_repo": eff_repo,
		"effective_url": eff_url,
		"has_binding": (not eff_repo.is_empty()) or (not eff_url.is_empty()),
	}


func is_repo_match(bound_repo: String, candidate_repo: String) -> bool:
	var c: String = _normalize_repo_id(candidate_repo)
	if c.is_empty():
		return true
	var b: String = _normalize_repo_id(bound_repo)
	if b.is_empty():
		return false
	if c == b:
		return true
	if not c.contains("/") and b.contains("/"):
		var b_slug: String = b.substr(b.rfind("/") + 1)
		if c == b_slug:
			return true
	return false


func is_remote_url_match(bound_url: String, bound_repo: String, candidate_url: String) -> bool:
	var cu: String = candidate_url.strip_edges()
	if cu.is_empty():
		return true
	var bu: String = bound_url.strip_edges()
	var cand_repo: String = _normalize_repo_id(cu)
	var cand_host: String = _extract_host_from_url(cu)
	if not bu.is_empty():
		if _normalize_remote_url(cu) == _normalize_remote_url(bu):
			return true
		var bound_host: String = _extract_host_from_url(bu)
		var bound_r: String = _normalize_repo_id(bu)
		if not bound_host.is_empty() and not cand_host.is_empty() and bound_host != cand_host:
			return false
		if not bound_r.is_empty() and not cand_repo.is_empty() and bound_r == cand_repo:
			return true
		return false
	if not bound_repo.strip_edges().is_empty():
		if cand_repo.is_empty() or not is_repo_match(bound_repo, cand_repo):
			return false
		var active_host: String = _extract_host_from_url(get_active_base_url())
		if not active_host.is_empty() and not cand_host.is_empty() and cand_host != active_host:
			return false
		return true
	return false


func is_repo_override_different(project_dir: String, requested_repo: String, live_origin_url: String = "") -> bool:
	var req: String = requested_repo.strip_edges()
	if req.is_empty():
		return false
	var info: Dictionary = get_bound_project_repo_info(project_dir, live_origin_url)
	var eff: String = str(info.get("effective_repo", ""))
	if eff.is_empty():
		return true
	return not is_repo_match(eff, req)


func _is_shell_cmd_touching_remote(cmd: String) -> bool:
	var s: String = cmd.strip_edges()
	if s.is_empty():
		return false
	var rx_remote: RegEx = RegEx.new()
	rx_remote.compile("(?i)(?:\\bgit\\s+(?:-C\\s+\\S+\\s+|--git-dir(?:=|\\s+)\\S+\\s+|--work-tree(?:=|\\s+)\\S+\\s+)*(?:remote\\s+(?:set-url|add|remove|rm|rename)|config\\b[^\\n]*remote\\.|(?:push|pull|fetch)\\s+[^\\n]*(?:https?://|ssh://|git@))|\\bgh\\s+repo\\b)")
	return rx_remote.search(s) != null


func check_repo_boundary(project_dir: String, tool_name: String, args: Dictionary, live_origin_url: String = "") -> Dictionary:
	var clean_tool: String = normalize_git_tool_name(tool_name)
	var info: Dictionary = get_bound_project_repo_info(project_dir, live_origin_url)
	var cfg_repo: String = str(info.get("configured_repo", ""))
	var cfg_url: String = str(info.get("configured_url", ""))
	var live_url: String = str(info.get("live_origin_url", ""))
	var eff_repo: String = str(info.get("effective_repo", ""))
	var eff_url: String = str(info.get("effective_url", ""))
	var has_binding: bool = bool(info.get("has_binding", false))
	var bound_label: String = eff_repo if not eff_repo.is_empty() else (eff_url if not eff_url.is_empty() else "(не привязан)")

	# 1) Переименование репозитория ВСЕГДА требует явного подтверждения кнопкой
	if clean_tool == "github_rename_repo":
		var new_nm: String = str(args.get("new_name", args.get("name", ""))).strip_edges()
		var req_r: String = str(args.get("repo", "")).strip_edges()
		var mismatch_note: String = ""
		if not req_r.is_empty() and is_repo_override_different(project_dir, req_r, live_origin_url):
			mismatch_note = "\n⚠️ ВНИМАНИЕ: указан репозиторий «%s», который НЕ совпадает с репозиторием проекта «%s»!" % [req_r, bound_label]
		return {
			"blocked": true,
			"severity": "danger",
			"title": "🛑 Подтвердите переименование репозитория",
			"details": "Агент хочет переименовать репозиторий «%s» → «%s» и изменить адрес origin.%s" % [req_r if not req_r.is_empty() else bound_label, new_nm, mismatch_note],
			"allow_label": "⚠️ Разрешить переименование",
			"decline_label": "🛑 Заблокировать",
		}

	# 2) Создание нового репозитория поверх привязанного или с именем, отличным от имени проекта
	if clean_tool == "github_create_repo":
		var create_nm: String = str(args.get("name", args.get("repo", args.get("repo_name", "")))).strip_edges()
		if has_binding:
			return {
				"blocked": true,
				"severity": "danger",
				"title": "🛑 Подтвердите смену/создание репозитория",
				"details": "У проекта уже привязан репозиторий «%s». Агент предлагает создать новый репозиторий «%s» и переключить на него проект." % [bound_label, create_nm],
				"allow_label": "⚠️ Разрешить создание и смену",
				"decline_label": "🛑 Заблокировать",
			}
		var derived_slug: String = derive_repo_name_for_project(project_dir)
		if not create_nm.is_empty() and not derived_slug.is_empty() and sanitize_repo_name(create_nm).to_lower() != derived_slug.to_lower():
			return {
				"blocked": true,
				"severity": "danger",
				"title": "🛑 Подтвердите имя нового репозитория",
				"details": "Ожидаемое имя по папке проекта: «%s», но агент предлагает создать репозиторий с другим именем «%s»." % [derived_slug, create_nm],
				"allow_label": "⚠️ Создать «%s»" % create_nm,
				"decline_label": "🛑 Заблокировать",
			}

	# 3) Привязка или смена адреса репозитория через git_init_or_sync_remote
	if clean_tool == "git_init_or_sync_remote":
		var req_url: String = str(args.get("remote_url", "")).strip_edges()
		var req_slug: String = str(args.get("repo_name", args.get("name", ""))).strip_edges()
		if not req_url.is_empty():
			if not has_binding:
				return {
					"blocked": true,
					"severity": "danger",
					"title": "🛑 Подтвердите привязку адреса репозитория",
					"details": "У проекта ещё не привязан репозиторий. Агент пытается привязать remote origin к адресу:\n%s" % req_url,
					"allow_label": "⚠️ Разрешить привязку",
					"decline_label": "🛑 Заблокировать",
				}
			if not is_remote_url_match(eff_url, eff_repo, req_url):
				return {
					"blocked": true,
					"severity": "danger",
					"title": "🛑 Заблокирована смена адреса репозитория",
					"details": "Текущий репозиторий проекта: «%s»\nАгент пытается переключить remote origin на другой адрес:\n%s\nБез вашего явного подтверждения смена адреса невозможна." % [bound_label, req_url],
					"allow_label": "⚠️ Разрешить смену адреса",
					"decline_label": "🛑 Заблокировать",
				}
		if not req_slug.is_empty() and not eff_repo.is_empty() and not is_repo_match(eff_repo, req_slug):
			return {
				"blocked": true,
				"severity": "danger",
				"title": "🛑 Несоответствующее имя репозитория",
				"details": "Репозиторий проекта: «%s», но агент передал repo_name=«%s» для инициализации Git." % [bound_label, req_slug],
				"allow_label": "⚠️ Разрешить",
				"decline_label": "🛑 Заблокировать",
			}

	# 4) git_push / git_pull: только привязанный origin, никаких прямых URL и проверка совпадения локального origin с конфигом проекта
	if clean_tool in ["git_push", "git_pull"]:
		var rem: String = str(args.get("remote", "origin")).strip_edges()
		if rem.is_empty():
			rem = "origin"
		if rem != "origin":
			return {
				"blocked": true,
				"severity": "danger",
				"title": "🛑 Заблокирован %s в сторонний remote" % clean_tool,
				"details": "Разрешён только привязанный origin проекта («%s»). Агент пытается выполнить %s с remote=«%s»." % [bound_label, clean_tool, rem],
				"allow_label": "⚠️ Разрешить разово",
				"decline_label": "🛑 Заблокировать",
			}
		if (not cfg_repo.is_empty() or not cfg_url.is_empty()) and not live_url.is_empty():
			if not is_remote_url_match(cfg_url, cfg_repo, live_url):
				return {
					"blocked": true,
					"severity": "danger",
					"title": "🛑 Несовпадение локального origin с репозиторием проекта",
					"details": "В настройках проекта указан репозиторий «%s», но локальный git origin указывает на:\n%s\nОперация %s остановлена до вашего подтверждения." % [cfg_repo if not cfg_repo.is_empty() else cfg_url, live_url, clean_tool],
					"allow_label": "⚠️ Разрешить %s" % clean_tool,
					"decline_label": "🛑 Заблокировать",
				}
		var ref_chk: String = str(args.get("ref", args.get("branch", ""))).strip_edges()
		if ref_chk.begins_with("-") or ref_chk.contains("http://") or ref_chk.contains("https://") or ref_chk.contains("git@"):
			return {
				"blocked": true,
				"severity": "danger",
				"title": "🛑 Подозрительный параметр %s" % clean_tool,
				"details": "Агент передал нестандартный параметр ветки/ссылки «%s» в %s." % [ref_chk, clean_tool],
				"allow_label": "⚠️ Разрешить",
				"decline_label": "🛑 Заблокировать",
			}

	# 5) Все API / CI инструменты: жёсткая проверка соответствия имени репозитория проекту
	if clean_tool in ["github_set_repo_visibility", "github_actions_status", "github_actions_wait", "github_actions_logs", "ci_fetch_artifact_images"]:
		var req_api_repo: String = str(args.get("repo", "")).strip_edges()
		if not req_api_repo.is_empty() and is_repo_override_different(project_dir, req_api_repo, live_origin_url):
			var det_txt: String = ""
			if not has_binding:
				det_txt = "У текущего проекта не привязан репозиторий, но агент вызывает «%s» для «%s».\nДоступ к произвольным репозиториям токена заблокирован без вашего подтверждения." % [clean_tool, req_api_repo]
			else:
				det_txt = "Репозиторий проекта: «%s»\nАгент пытается вызвать «%s» для ДРУГОГО репозитория: «%s».\nДоступ к репозиториям с несоответствующим именем заблокирован без вашего подтверждения." % [bound_label, clean_tool, req_api_repo]
			return {
				"blocked": true,
				"severity": "danger",
				"title": "🛑 Заблокирован доступ к чужому репозиторию",
				"details": det_txt,
				"allow_label": "⚠️ Разрешить разовый доступ",
				"decline_label": "🛑 Заблокировать",
			}

	# 6) Локальные команды: перехват попыток сменить remote или запушить по прямому URL даже при allow_local_commands=true
	if clean_tool == "project_run_command":
		var cmd_txt: String = str(args.get("command", args.get("cmd", ""))).strip_edges()
		if _is_shell_cmd_touching_remote(cmd_txt):
			var prev_cmd: String = cmd_txt.substr(0, 240) + ("..." if cmd_txt.length() > 240 else "")
			return {
				"blocked": true,
				"severity": "danger",
				"title": "🛑 Команда затрагивает адрес удалённого репозитория",
				"details": "Агент пытается выполнить команду, изменяющую remote или обращающуюся к внешнему Git-адресу:\n%s" % prev_cmd,
				"allow_label": "⚠️ Разрешить команду",
				"decline_label": "🛑 Заблокировать",
			}

	return {"blocked": false}


func load_config() -> void:
	_ensure_default_profiles()
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		return
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	enabled = bool(d.get("enabled", false))
	allow_push = bool(d.get("allow_push", false))
	allow_local_commands = bool(d.get("allow_local_commands", false))
	user_name = str(d.get("user_name", "")).strip_edges()
	user_email = str(d.get("user_email", "")).strip_edges()
	var saved_prov: String = str(d.get("provider", PROVIDER_GITHUB)).strip_edges().to_lower()
	provider = saved_prov if saved_prov in [PROVIDER_GITHUB, PROVIDER_GITEA, PROVIDER_GITLAB, PROVIDER_GENERIC] else PROVIDER_GITHUB
	github_token = str(d.get("github_token", "")).strip_edges()
	external_git_root = normalize_path(str(d.get("external_git_root", "")))
	default_github_repo = str(d.get("default_github_repo", "")).strip_edges()

	var raw_profs: Variant = d.get("provider_profiles", null)
	if raw_profs is Dictionary:
		for pk in (raw_profs as Dictionary).keys():
			var pv: Variant = (raw_profs as Dictionary)[pk]
			if pv is Dictionary:
				provider_profiles[str(pk)] = (pv as Dictionary).duplicate(true)
	_ensure_default_profiles()

	# Seamless migration from v0.7.4 / v0.7.5 config where only github_token existed
	var gh_prof: Dictionary = provider_profiles[PROVIDER_GITHUB] as Dictionary
	var gh_prof_tok: String = str(gh_prof.get("token", "")).strip_edges()
	if gh_prof_tok.is_empty() and not github_token.is_empty():
		gh_prof["token"] = github_token
		provider_profiles[PROVIDER_GITHUB] = gh_prof
	elif not gh_prof_tok.is_empty():
		github_token = gh_prof_tok

	var raw_projects: Variant = d.get("projects", {})
	if raw_projects is Dictionary:
		projects = (raw_projects as Dictionary).duplicate(true)
	else:
		projects = {}


func save_config() -> void:
	_ensure_default_profiles()
	var gh_tok: String = get_provider_token(PROVIDER_GITHUB)
	github_token = gh_tok
	var data: Dictionary = {
		"enabled": enabled,
		"allow_push": allow_push,
		"allow_local_commands": allow_local_commands,
		"user_name": user_name.strip_edges(),
		"user_email": user_email.strip_edges(),
		"provider": get_active_provider(),
		"provider_profiles": provider_profiles,
		"github_token": gh_tok,
		"external_git_root": normalize_path(external_git_root),
		"default_github_repo": default_github_repo.strip_edges(),
		"projects": projects,
	}
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()


func get_project_config(project_dir: String) -> Dictionary:
	var key: String = normalize_path(project_dir)
	var base: Dictionary = {
		"git_dir": "",
		"remote_url": "",
		"github_repo": "",
		"default_branch": "main",
	}
	if key.is_empty():
		return base
	var raw: Variant = projects.get(key, null)
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		base["git_dir"] = normalize_path(str(d.get("git_dir", "")))
		base["remote_url"] = str(d.get("remote_url", "")).strip_edges()
		base["github_repo"] = str(d.get("github_repo", "")).strip_edges()
		var br: String = str(d.get("default_branch", "main")).strip_edges()
		base["default_branch"] = br if not br.is_empty() else "main"
	return base


func set_project_config(project_dir: String, cfg: Dictionary) -> void:
	var key: String = normalize_path(project_dir)
	if key.is_empty():
		return
	var clean_branch: String = str(cfg.get("default_branch", "main")).strip_edges()
	if clean_branch.is_empty():
		clean_branch = "main"
	projects[key] = {
		"git_dir": normalize_path(str(cfg.get("git_dir", ""))),
		"remote_url": str(cfg.get("remote_url", "")).strip_edges(),
		"github_repo": str(cfg.get("github_repo", "")).strip_edges(),
		"default_branch": clean_branch,
	}
	save_config()


func derive_repo_name_for_project(project_dir: String, explicit_repo_name: String = "") -> String:
	var exp_c: String = explicit_repo_name.strip_edges()
	if not exp_c.is_empty():
		return sanitize_repo_name(exp_c)
	var pcfg: Dictionary = get_project_config(project_dir)
	var prepo: String = str(pcfg.get("github_repo", "")).strip_edges()
	if not prepo.is_empty():
		return sanitize_repo_name(prepo)
	var premote: String = str(pcfg.get("remote_url", "")).strip_edges()
	var parsed_r: String = _extract_owner_repo_from_url(premote)
	if not parsed_r.is_empty():
		return sanitize_repo_name(parsed_r)
	var norm_p: String = normalize_path(project_dir)
	var parts: PackedStringArray = norm_p.split("/", false)
	if parts.size() > 0:
		return sanitize_repo_name(parts[parts.size() - 1])
	return "project"


func resolve_github_repo(project_dir: String) -> String:
	var pcfg: Dictionary = get_project_config(project_dir)
	var prepo: String = str(pcfg.get("github_repo", "")).strip_edges()
	if not prepo.is_empty():
		return prepo
	var from_rem: String = _extract_owner_repo_from_url(str(pcfg.get("remote_url", "")))
	if not from_rem.is_empty():
		return from_rem
	return ""


func resolve_effective_git_dir(project_dir: String, repo_name_override: String = "") -> String:
	var pcfg: Dictionary = get_project_config(project_dir)
	var ext_dir: String = normalize_path(str(pcfg.get("git_dir", "")))
	if not ext_dir.is_empty():
		var nested_git: String = ext_dir + "/.git"
		if DirAccess.dir_exists_absolute(nested_git):
			return nested_git
		return ext_dir

	var root_ext: String = normalize_path(external_git_root)
	if not root_ext.is_empty() and not project_dir.strip_edges().is_empty():
		var repo_slug: String = derive_repo_name_for_project(project_dir, repo_name_override)
		var dot_git_cand: String = root_ext + "/" + repo_slug + ".git"
		if DirAccess.dir_exists_absolute(dot_git_cand):
			return dot_git_cand
		var nested_cand: String = root_ext + "/" + repo_slug + "/.git"
		if DirAccess.dir_exists_absolute(nested_cand):
			return nested_cand
		return dot_git_cand
	return ""


func get_agents_template_context(project_dir: String = "") -> Dictionary:
	var eff_git: String = resolve_effective_git_dir(project_dir)
	var prov: String = get_active_provider()
	return {
		"git_enabled": enabled,
		"allow_push": allow_push,
		"allow_local_commands": allow_local_commands,
		"provider": prov,
		"provider_label": get_provider_label(prov),
		"workflow_hint": get_workflow_hint(prov),
		"has_token": not get_active_token().is_empty(),
		"uses_external_git": (not normalize_path(external_git_root).is_empty()) or (not eff_git.is_empty()),
	}


func _redact_secrets(text: String) -> String:
	var out: String = text
	var tokens: Array[String] = []
	if not github_token.strip_edges().is_empty():
		tokens.append(github_token.strip_edges())
	for pk in provider_profiles.keys():
		var pv: Variant = provider_profiles[pk]
		if pv is Dictionary:
			var t: String = str((pv as Dictionary).get("token", "")).strip_edges()
			if not t.is_empty() and not (t in tokens):
				tokens.append(t)
	for tok in tokens:
		out = out.replace(tok, "***REDACTED***")
		var b64_gh: String = Marshalls.utf8_to_base64("x-access-token:" + tok)
		if not b64_gh.is_empty():
			out = out.replace(b64_gh, "***REDACTED***")
		var b64_oa: String = Marshalls.utf8_to_base64("oauth2:" + tok)
		if not b64_oa.is_empty():
			out = out.replace(b64_oa, "***REDACTED***")
	return out


func _extract_owner_repo_from_url(url: String) -> String:
	var u: String = url.strip_edges()
	if u.is_empty():
		return ""
	# Handles https://host[:port]/owner/repo(.git), git@host:owner/repo(.git), ssh://git@host/owner/repo(.git), and GitLab nested groups
	var rx_http: RegEx = RegEx.new()
	rx_http.compile("^https?://[^/]+/(.+?)(?:\\.git)?/?$")
	var m1: RegExMatch = rx_http.search(u)
	if m1 != null:
		var path1: String = m1.get_string(1).strip_edges()
		if path1.contains("/"):
			return path1
	var rx_ssh: RegEx = RegEx.new()
	rx_ssh.compile("^(?:ssh://)?[^@]+@[^:/]+[:/](.+?)(?:\\.git)?/?$")
	var m2: RegExMatch = rx_ssh.search(u)
	if m2 != null:
		var path2: String = m2.get_string(1).strip_edges()
		if path2.contains("/"):
			return path2
	return ""


func _build_git_command_args(project_dir: String, git_args: Array, use_auth: bool, skip_repo_prefix: bool = false, repo_name_override: String = "") -> PackedStringArray:
	var final_args: PackedStringArray = PackedStringArray()
	var norm_proj: String = normalize_path(project_dir)
	var actual_git_dir: String = resolve_effective_git_dir(norm_proj, repo_name_override)

	if not skip_repo_prefix:
		if not actual_git_dir.is_empty():
			final_args.append("--git-dir=" + actual_git_dir)
			if not norm_proj.is_empty():
				final_args.append("--work-tree=" + norm_proj)
		elif not norm_proj.is_empty():
			final_args.append("-C")
			final_args.append(norm_proj)

	final_args.append("-c")
	final_args.append("core.quotepath=false")
	final_args.append("-c")
	final_args.append("i18n.logOutputEncoding=utf-8")
	final_args.append("-c")
	final_args.append("i18n.commitEncoding=utf-8")

	if not user_name.strip_edges().is_empty():
		final_args.append("-c")
		final_args.append("user.name=" + user_name.strip_edges())
	if not user_email.strip_edges().is_empty():
		final_args.append("-c")
		final_args.append("user.email=" + user_email.strip_edges())

	var active_tok: String = get_active_token()
	if use_auth and not active_tok.is_empty():
		var auth_user: String = "x-access-token" if get_active_provider() == PROVIDER_GITHUB else "oauth2"
		var b64: String = Marshalls.utf8_to_base64(auth_user + ":" + active_tok)
		final_args.append("-c")
		final_args.append("http.extraHeader=AUTHORIZATION: basic " + b64)

	for a in git_args:
		final_args.append(str(a))
	return final_args


static var _cp1251_uni_to_byte: Dictionary = {}

static func _ensure_cp1251_map() -> void:
	if not _cp1251_uni_to_byte.is_empty():
		return
	for i in range(32):
		_cp1251_uni_to_byte[0x0410 + i] = 0xC0 + i
		_cp1251_uni_to_byte[0x0430 + i] = 0xE0 + i
	var extra: Dictionary = {
		0x0402: 0x80, 0x0403: 0x81, 0x201A: 0x82, 0x0453: 0x83, 0x201E: 0x84, 0x2026: 0x85, 0x2020: 0x86, 0x2021: 0x87,
		0x20AC: 0x88, 0x2030: 0x89, 0x0409: 0x8A, 0x2039: 0x8B, 0x040A: 0x8C, 0x040C: 0x8D, 0x040B: 0x8E, 0x040F: 0x8F,
		0x0452: 0x90, 0x2018: 0x91, 0x2019: 0x92, 0x201C: 0x93, 0x201D: 0x94, 0x2022: 0x95, 0x2013: 0x96, 0x2014: 0x97,
		0x0098: 0x98, 0x2122: 0x99, 0x0459: 0x9A, 0x203A: 0x9B, 0x045A: 0x9C, 0x045C: 0x9D, 0x045B: 0x9E, 0x045F: 0x9F,
		0x00A0: 0xA0, 0x040E: 0xA1, 0x045E: 0xA2, 0x0408: 0xA3, 0x00A4: 0xA4, 0x0490: 0xA5, 0x00A6: 0xA6, 0x00A7: 0xA7,
		0x0401: 0xA8, 0x00A9: 0xA9, 0x0404: 0xAA, 0x00AB: 0xAB, 0x00AC: 0xAC, 0x00AD: 0xAD, 0x00AE: 0xAE, 0x0407: 0xAF,
		0x00B0: 0xB0, 0x00B1: 0xB1, 0x0406: 0xB2, 0x0456: 0xB3, 0x0491: 0xB4, 0x00B5: 0xB5, 0x00B6: 0xB6, 0x00B7: 0xB7,
		0x0451: 0xB8, 0x2116: 0xB9, 0x0454: 0xBA, 0x00BB: 0xBB, 0x0458: 0xBC, 0x0405: 0xBD, 0x0455: 0xBE, 0x0457: 0xBF
	}
	for k in extra.keys():
		_cp1251_uni_to_byte[k] = extra[k]


static func _count_cp1251_mojibake_markers(s: String) -> int:
	var cnt: int = 0
	var n: int = s.length()
	for i in range(n - 1):
		var c1: int = s.unicode_at(i)
		var c2: int = s.unicode_at(i + 1)
		if c1 == 0x0420: # 'Р' (UTF-8 lead 0xD0)
			if (c2 >= 0x00A0 and c2 <= 0x00BF) or (c2 >= 0x0401 and c2 <= 0x040F) or (c2 >= 0x0450 and c2 <= 0x045F) or (c2 >= 0x2013 and c2 <= 0x203A) or c2 == 0x2116 or c2 == 0x2122 or c2 == 0x0490 or c2 == 0x0491:
				cnt += 1
		elif c1 == 0x0421: # 'С' (UTF-8 lead 0xD1)
			if (c2 >= 0x0402 and c2 <= 0x040F) or (c2 >= 0x0452 and c2 <= 0x045F) or (c2 >= 0x2013 and c2 <= 0x203A) or c2 == 0x2122 or c2 == 0x20AC:
				cnt += 1
		elif c1 == 0x0432 and c2 == 0x0402: # 'вЂ' (UTF-8 0xE2 0x80 ...)
			cnt += 1
	return cnt


static func _repair_windows_cp1251_mojibake(text: String) -> String:
	if text.is_empty():
		return text
	if _count_cp1251_mojibake_markers(text) <= 0:
		return text
	_ensure_cp1251_map()
	var lines: PackedStringArray = text.split("\n")
	var changed: bool = false
	for li in range(lines.size()):
		var ln: String = lines[li]
		var before_m: int = _count_cp1251_mojibake_markers(ln)
		if before_m <= 0:
			continue
		var raw: PackedByteArray = PackedByteArray()
		var ok_all: bool = true
		for ci in range(ln.length()):
			var cp: int = ln.unicode_at(ci)
			if cp < 128:
				raw.append(cp)
			elif _cp1251_uni_to_byte.has(cp):
				raw.append(int(_cp1251_uni_to_byte[cp]))
			else:
				ok_all = false
				break
		if not ok_all or raw.is_empty():
			continue
		var decoded: String = raw.get_string_from_utf8()
		if decoded.is_empty() or decoded.contains(String.chr(0xFFFD)):
			continue
		if decoded.length() < ln.length() and _count_cp1251_mojibake_markers(decoded) < before_m:
			lines[li] = decoded
			changed = true
	return "\n".join(lines) if changed else text


func _run_git_async(tree: SceneTree, project_dir: String, git_args: Array, use_auth: bool = false, timeout_sec: float = DEFAULT_TIMEOUT_SEC, skip_repo_prefix: bool = false, repo_name_override: String = "") -> Dictionary:
	if not is_desktop_supported():
		return {"ok": false, "exit_code": -1, "output": "Git CLI поддерживается только на Desktop (Windows/Linux/macOS)."}
	if tree == null:
		return {"ok": false, "exit_code": -1, "output": "SceneTree недоступен."}

	var final_args: PackedStringArray = _build_git_command_args(project_dir, git_args, use_auth, skip_repo_prefix, repo_name_override)
	var state: Dictionary = {
		"done": false,
		"exit_code": -1,
		"output": "",
	}

	var thread: Thread = Thread.new()
	var err: int = thread.start(func() -> void:
		var out_arr: Array = []
		var code: int = OS.execute("git", final_args, out_arr, true, false)
		var joined: String = ""
		for item in out_arr:
			joined += str(item)
		state["exit_code"] = code
		state["output"] = joined
		state["done"] = true
	)
	if err != OK:
		return {"ok": false, "exit_code": -1, "output": "Не удалось запустить поток для git (код %d)." % err}

	var start_ms: int = Time.get_ticks_msec()
	var timed_out: bool = false
	while not bool(state["done"]):
		await tree.process_frame
		if float(Time.get_ticks_msec() - start_ms) / 1000.0 >= timeout_sec:
			timed_out = true
			break

	if not timed_out:
		thread.wait_to_finish()
	else:
		if bool(state["done"]):
			thread.wait_to_finish()
		return {"ok": false, "exit_code": -1, "output": "Превышен таймаут выполнения git (%d сек)." % int(timeout_sec)}

	var raw_out_s: String = _repair_windows_cp1251_mojibake(str(state["output"]))
	var clean_out: String = _redact_secrets(raw_out_s).strip_edges()
	if clean_out.length() > MAX_OUTPUT_CHARS:
		clean_out = clean_out.substr(0, MAX_OUTPUT_CHARS) + "\n... [вывод обрезан]"
	var exit_code: int = int(state["exit_code"])
	return {
		"ok": exit_code == 0,
		"exit_code": exit_code,
		"output": clean_out,
	}


func _resolve_owner_repo_async(tree: SceneTree, project_dir: String, override_repo: String = "") -> String:
	var explicit: String = override_repo.strip_edges()
	if not explicit.is_empty():
		return explicit
	var pcfg: Dictionary = get_project_config(project_dir)
	var proj_repo: String = str(pcfg.get("github_repo", "")).strip_edges()
	if not proj_repo.is_empty():
		return proj_repo
	var from_cfg_remote: String = _extract_owner_repo_from_url(str(pcfg.get("remote_url", "")))
	if not from_cfg_remote.is_empty():
		return from_cfg_remote
	if not project_dir.strip_edges().is_empty() and is_desktop_supported():
		var r: Dictionary = await _run_git_async(tree, project_dir, ["remote", "get-url", "origin"], false, 10.0)
		if bool(r.get("ok", false)):
			var detected: String = _extract_owner_repo_from_url(str(r.get("output", "")))
			if not detected.is_empty():
				return detected
	if not project_dir.strip_edges().is_empty():
		return ""
	return default_github_repo.strip_edges()


func _method_to_string(method: int) -> String:
	match method:
		HTTPClient.METHOD_POST:
			return "POST"
		HTTPClient.METHOD_PUT:
			return "PUT"
		HTTPClient.METHOD_PATCH:
			return "PATCH"
		HTTPClient.METHOD_DELETE:
			return "DELETE"
		HTTPClient.METHOD_HEAD:
			return "HEAD"
		_:
			return "GET"


func _curl_escape_cfg_val(s: String) -> String:
	return s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\r", "").replace("\n", "")


func _curl_http_request_async(tree: SceneTree, url: String, method: int, body_text: String, headers: PackedStringArray, max_redirects: int = 5, timeout_sec: float = 30.0) -> Dictionary:
	if not is_desktop_supported() or tree == null:
		return {"ok": false, "status": 0, "headers": PackedStringArray(), "body": "", "error": "curl fallback недоступен."}

	_temp_seq += 1
	var uid: String = "%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec(), _temp_seq]
	var tmp_dir: String = OS.get_user_data_dir()
	var cfg_path: String = tmp_dir.path_join("_mwai_curl_cfg_%s.txt" % uid)
	var body_in_path: String = tmp_dir.path_join("_mwai_curl_in_%s.bin" % uid)
	var resp_h_path: String = tmp_dir.path_join("_mwai_curl_rh_%s.txt" % uid)
	var resp_b_path: String = tmp_dir.path_join("_mwai_curl_rb_%s.bin" % uid)

	var cfg_lines: PackedStringArray = PackedStringArray()
	cfg_lines.append("url = \"%s\"" % _curl_escape_cfg_val(url))
	cfg_lines.append("request = \"%s\"" % _method_to_string(method))
	for h in headers:
		var hs: String = str(h).strip_edges()
		if not hs.is_empty():
			cfg_lines.append("header = \"%s\"" % _curl_escape_cfg_val(hs))

	var wrote_body_in: bool = false
	if not body_text.is_empty():
		var bf: FileAccess = FileAccess.open(body_in_path, FileAccess.WRITE)
		if bf != null:
			bf.store_buffer(body_text.to_utf8_buffer())
			bf.close()
			wrote_body_in = true
			cfg_lines.append("data-binary = \"@%s\"" % _curl_escape_cfg_val(body_in_path))

	var cf: FileAccess = FileAccess.open(cfg_path, FileAccess.WRITE)
	if cf == null:
		return {"ok": false, "status": 0, "headers": PackedStringArray(), "body": "", "error": "Не удалось создать временный конфиг curl."}
	cf.store_string("\n".join(cfg_lines) + "\n")
	cf.close()

	var curl_exe: String = "curl.exe" if OS.get_name() == "Windows" else "curl"
	var curl_args: PackedStringArray = PackedStringArray([
		"-sS",
		"--max-time", str(int(timeout_sec)),
		"-D", resp_h_path,
		"-o", resp_b_path,
		"-K", cfg_path,
	])
	if max_redirects > 0:
		curl_args.append("-L")
		curl_args.append("--max-redirs")
		curl_args.append(str(max_redirects))

	var state: Dictionary = {"done": false, "exit_code": -1, "stderr": ""}
	var thread: Thread = Thread.new()
	var terr: int = thread.start(func() -> void:
		var out_arr: Array = []
		var ec: int = OS.execute(curl_exe, curl_args, out_arr, true, false)
		var err_txt: String = ""
		for item in out_arr:
			err_txt += str(item)
		state["exit_code"] = ec
		state["stderr"] = err_txt
		state["done"] = true
	)
	if terr != OK:
		DirAccess.remove_absolute(cfg_path)
		if wrote_body_in:
			DirAccess.remove_absolute(body_in_path)
		return {"ok": false, "status": 0, "headers": PackedStringArray(), "body": "", "error": "Не удалось запустить поток curl."}

	var start_ms: int = Time.get_ticks_msec()
	var timed_out: bool = false
	while not bool(state["done"]):
		await tree.process_frame
		if float(Time.get_ticks_msec() - start_ms) / 1000.0 >= (timeout_sec + 4.0):
			timed_out = true
			break

	if not timed_out:
		thread.wait_to_finish()
	elif bool(state["done"]):
		thread.wait_to_finish()

	var raw_h_txt: String = ""
	if FileAccess.file_exists(resp_h_path):
		var hf: FileAccess = FileAccess.open(resp_h_path, FileAccess.READ)
		if hf != null:
			raw_h_txt = hf.get_as_text()
			hf.close()

	var body_str: String = ""
	if FileAccess.file_exists(resp_b_path):
		var rf: FileAccess = FileAccess.open(resp_b_path, FileAccess.READ)
		if rf != null:
			var bbytes: PackedByteArray = rf.get_buffer(rf.get_length())
			rf.close()
			body_str = _redact_secrets(bbytes.get_string_from_utf8())

	# Always delete ephemeral files immediately (contains Authorization header)
	DirAccess.remove_absolute(cfg_path)
	if wrote_body_in:
		DirAccess.remove_absolute(body_in_path)
	if FileAccess.file_exists(resp_h_path):
		DirAccess.remove_absolute(resp_h_path)
	if FileAccess.file_exists(resp_b_path):
		DirAccess.remove_absolute(resp_b_path)

	if timed_out:
		return {"ok": false, "status": 0, "headers": PackedStringArray(), "body": "", "error": "Таймаут curl-запроса."}

	var ec_val: int = int(state["exit_code"])
	var resp_status: int = 0
	var parsed_headers: PackedStringArray = PackedStringArray()
	var norm_h: String = raw_h_txt.replace("\r\n", "\n")
	var blocks: PackedStringArray = norm_h.split("\n\n", false)
	if blocks.size() > 0:
		var last_block: String = blocks[blocks.size() - 1]
		var hlines: PackedStringArray = last_block.split("\n", false)
		for hi in range(hlines.size()):
			var hl: String = hlines[hi].strip_edges()
			if hi == 0 and hl.to_upper().begins_with("HTTP/"):
				var parts: PackedStringArray = hl.split(" ", false)
				if parts.size() >= 2:
					resp_status = int(parts[1])
			elif hl.contains(":"):
				parsed_headers.append(hl)

	if ec_val != 0 and resp_status == 0:
		var err_clean: String = _redact_secrets(str(state["stderr"])).strip_edges()
		return {
			"ok": false,
			"status": 0,
			"headers": parsed_headers,
			"body": body_str,
			"error": "Сетевая ошибка curl (exit=%d): %s" % [ec_val, err_clean.substr(0, 260)],
		}

	var is_ok: bool = resp_status >= 200 and resp_status < 300
	return {
		"ok": is_ok,
		"status": resp_status,
		"headers": parsed_headers,
		"body": body_str,
		"error": "" if is_ok else ("HTTP %d: %s" % [resp_status, body_str.substr(0, 400)]),
	}


func _provider_api_headers(prov: String, send_auth: bool, has_body: bool) -> PackedStringArray:
	var headers: PackedStringArray = PackedStringArray([
		"User-Agent: mwai-godot",
		"Connection: close",
	])
	var tok: String = get_provider_token(prov)
	match prov:
		PROVIDER_GITHUB:
			headers.append("Accept: application/vnd.github+json")
			headers.append("X-GitHub-Api-Version: 2022-11-28")
			if send_auth and not tok.is_empty():
				headers.append("Authorization: Bearer " + tok)
		PROVIDER_GITEA:
			headers.append("Accept: application/json")
			if send_auth and not tok.is_empty():
				headers.append("Authorization: token " + tok)
		PROVIDER_GITLAB:
			headers.append("Accept: application/json")
			if send_auth and not tok.is_empty():
				headers.append("PRIVATE-TOKEN: " + tok)
		_:
			headers.append("Accept: application/json")
			if send_auth and not tok.is_empty():
				headers.append("Authorization: Bearer " + tok)
	if has_body:
		headers.append("Content-Type: application/json")
	return headers


func _http_request_async(tree: SceneTree, url: String, method: int = HTTPClient.METHOD_GET, body_text: String = "", send_auth: bool = true, max_redirects: int = 5, prov_override: String = "") -> Dictionary:
	if tree == null or tree.root == null:
		return {"ok": false, "status": 0, "headers": PackedStringArray(), "body": "", "error": "SceneTree недоступен."}

	var prov: String = prov_override if not prov_override.is_empty() else get_active_provider()
	var headers: PackedStringArray = _provider_api_headers(prov, send_auth, not body_text.is_empty())

	var http: HTTPRequest = HTTPRequest.new()
	http.timeout = 30.0
	http.max_redirects = max_redirects
	http.set_tls_options(TLSOptions.client())
	tree.root.add_child(http)

	var req_err: int = http.request(url, headers, method, body_text)
	if req_err != OK:
		http.queue_free()
		if is_desktop_supported():
			return await _curl_http_request_async(tree, url, method, body_text, headers, max_redirects, 30.0)
		return {"ok": false, "status": 0, "headers": PackedStringArray(), "body": "", "error": "Ошибка запуска HTTPRequest (код %d)." % req_err}

	var completed: Array = await http.request_completed
	http.queue_free()

	var result_code: int = int(completed[0])
	var response_code: int = int(completed[1])
	var resp_headers: PackedStringArray = completed[2]
	var body_bytes: PackedByteArray = completed[3]
	var body_str: String = _redact_secrets(body_bytes.get_string_from_utf8())

	if result_code != HTTPRequest.RESULT_SUCCESS:
		# Desktop fallback via system curl (uses OS TLS / SChannel / system proxy; permanently fixes Godot mbedTLS result=5)
		if is_desktop_supported():
			var curl_res: Dictionary = await _curl_http_request_async(tree, url, method, body_text, headers, max_redirects, 30.0)
			if bool(curl_res.get("ok", false)) or int(curl_res.get("status", 0)) > 0:
				return curl_res
		return {
			"ok": false,
			"status": response_code,
			"headers": resp_headers,
			"body": body_str,
			"error": "Сетевая ошибка HTTPRequest (result=%d, status=%d)." % [result_code, response_code],
		}

	return {
		"ok": response_code >= 200 and response_code < 300,
		"status": response_code,
		"headers": resp_headers,
		"body": body_str,
		"error": "" if (response_code >= 200 and response_code < 300) else ("HTTP %d: %s" % [response_code, body_str.substr(0, 400)]),
	}


func _find_header_value(headers: PackedStringArray, header_name: String) -> String:
	var needle: String = header_name.to_lower() + ":"
	for h in headers:
		var s: String = str(h)
		if s.to_lower().begins_with(needle):
			return s.substr(needle.length()).strip_edges()
	return ""


func test_connection_async(tree: SceneTree, project_dir: String = "") -> Dictionary:
	var lines: Array[String] = []
	var all_ok: bool = true
	var prov: String = get_active_provider()
	var prov_lbl: String = get_provider_label(prov)
	var tok: String = get_active_token()
	var base: String = get_active_base_url()

	if is_desktop_supported():
		var gv: Dictionary = await _run_git_async(tree, "", ["--version"], false, 10.0, true)
		if bool(gv.get("ok", false)):
			lines.append("✓ Git: " + str(gv.get("output", "")))
		else:
			all_ok = false
			lines.append("✗ Git не найден в PATH: " + str(gv.get("output", "")))

		var root_ext: String = normalize_path(external_git_root)
		if not root_ext.is_empty():
			if DirAccess.dir_exists_absolute(root_ext):
				lines.append("✓ Общая папка внешних .git: " + root_ext)
			else:
				lines.append("ℹ Папка внешних .git будет создана автоматически: " + root_ext)

		if not project_dir.strip_edges().is_empty():
			var ext_git: String = resolve_effective_git_dir(project_dir)
			var st: Dictionary = await _run_git_async(tree, project_dir, ["status", "-sb"], false, 15.0)
			if bool(st.get("ok", false)):
				var first_line: String = str(st.get("output", "")).split("\n")[0]
				var mode_lbl: String = ("внешний " + ext_git) if not ext_git.is_empty() else "в папке проекта"
				lines.append("✓ Репозиторий (%s): %s" % [mode_lbl, first_line])
			else:
				var plan_lbl: String = ("создастся в " + ext_git) if not ext_git.is_empty() else "создастся внутри проекта"
				lines.append("ℹ Проект ещё не инициализирован в Git (%s — агент сделает это сам)." % plan_lbl)
	else:
		lines.append("ℹ Git CLI доступен только на Desktop (REST API хостинга работает везде).")

	if prov == PROVIDER_GENERIC:
		lines.append("ℹ Хостинг: %s (проверка REST API не требуется)." % prov_lbl)
		return {"ok": all_ok, "summary": "\n".join(lines)}

	if prov == PROVIDER_GITEA and base.is_empty():
		all_ok = false
		lines.append("✗ Gitea / Forgejo: укажите URL сервера (например https://git.example.com).")
		return {"ok": all_ok, "summary": "\n".join(lines)}

	if not tok.is_empty():
		var user_url: String = ""
		if prov == PROVIDER_GITHUB:
			user_url = "https://api.github.com/user"
		elif prov == PROVIDER_GITEA:
			user_url = base + "/api/v1/user"
		elif prov == PROVIDER_GITLAB:
			user_url = base + "/api/v4/user"
		var me: Dictionary = await _http_request_async(tree, user_url, HTTPClient.METHOD_GET, "", true)
		if bool(me.get("ok", false)):
			var parsed_me: Variant = JSON.parse_string(str(me.get("body", "")))
			var login: String = "?"
			if parsed_me is Dictionary:
				var pm_d: Dictionary = parsed_me as Dictionary
				login = str(pm_d.get("login", pm_d.get("username", "?")))
			lines.append("✓ %s API: авторизован как @%s" % [prov_lbl, login])
			if prov == PROVIDER_GITHUB:
				var hdrs_var: Variant = me.get("headers", PackedStringArray())
				var hdrs_arr: PackedStringArray = hdrs_var if hdrs_var is PackedStringArray else PackedStringArray()
				var scopes_hdr: String = _find_header_value(hdrs_arr, "x-oauth-scopes")
				if not scopes_hdr.is_empty():
					var sc_low: String = scopes_hdr.to_lower()
					var has_repo: bool = sc_low.contains("repo")
					var has_wf: bool = sc_low.contains("workflow")
					lines.append("  Права токена: %s%s" % [scopes_hdr, "" if (has_repo and has_wf) else " (⚠ для полного CI нужны repo и workflow)"])
				else:
					lines.append("  Тип токена: Fine-grained PAT (нужны права Administration, Contents, Actions, Workflows: Read & write).")
		else:
			all_ok = false
			lines.append("✗ %s API (токен): %s" % [prov_lbl, str(me.get("error", ""))])
	else:
		lines.append("ℹ Токен %s не задан (создание репо и push по HTTPS недоступны)." % prov_lbl)

	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, "")
	if not owner_repo.is_empty():
		var repo_url: String = ""
		if prov == PROVIDER_GITHUB:
			repo_url = "https://api.github.com/repos/" + owner_repo
		elif prov == PROVIDER_GITEA:
			repo_url = base + "/api/v1/repos/" + owner_repo
		elif prov == PROVIDER_GITLAB:
			repo_url = base + "/api/v4/projects/" + owner_repo.uri_encode()
		if not repo_url.is_empty():
			var rr: Dictionary = await _http_request_async(tree, repo_url, HTTPClient.METHOD_GET, "", not tok.is_empty())
			if bool(rr.get("ok", false)):
				var parsed_rr: Variant = JSON.parse_string(str(rr.get("body", "")))
				var def_br: String = str((parsed_rr as Dictionary).get("default_branch", "main")) if parsed_rr is Dictionary else "main"
				lines.append("✓ Репозиторий %s: %s (ветка %s)" % [prov_lbl, owner_repo, def_br])
			else:
				lines.append("⚠ Репозиторий %s (%s): %s" % [prov_lbl, owner_repo, str(rr.get("error", ""))])

	return {"ok": all_ok, "summary": "\n".join(lines)}


func build_agent_system_prompt(project_dir: String, compact: bool = false) -> String:
	if not enabled:
		return ""
	var prov: String = get_active_provider()
	var prov_lbl: String = get_provider_label(prov)
	var wf_hint: String = get_workflow_hint(prov)
	var pcfg: Dictionary = get_project_config(project_dir)
	var eff_git: String = resolve_effective_git_dir(project_dir)
	var root_ext: String = normalize_path(external_git_root)
	var push_note: String = "РАЗРЕШЁН (allow_push=true — можно пушить, создавать репо и менять public/private автономно)" if allow_push else "ТРЕБУЕТ ПОДТВЕРЖДЕНИЯ ПОЛЬЗОВАТЕЛЯ (allow_push=false — вызови инструмент, приложение покажет пользователю кнопки подтверждения; при отказе подготовь скрипт/инструкцию вручную)"
	var repo_hint: String = str(pcfg.get("github_repo", "")).strip_edges()
	var git_loc_note: String = ""
	if not eff_git.is_empty():
		git_loc_note = "внешняя папка Git (в рабочей папке проекта .git НЕ создаётся; используется --git-dir автоматически)"
	elif not root_ext.is_empty():
		git_loc_note = "общая внешняя папка Git (приложение само создаст <reponame>.git вне проекта)"
	else:
		git_loc_note = "стандартный .git внутри папки проекта"

	var local_cmd_note: String = "project_run_command (РАЗРЕШЁН автономно)" if allow_local_commands else ("ВЫКЛЮЧЕН (allow_local_commands=false) — работай ПОЛНОСТЬЮ АВТОНОМНО через код и CI (" + prov_lbl + "), НЕ вызывай project_run_command для проверок окружения (python/flutter/node --version) или генерации ассетов!")

	if compact:
		var t_list: String = "git_sync, git_status, git_diff, git_log, git_commit, git_push, git_pull, git_restore, git_branch, git_tag, git_init_or_sync_remote, git_repair_state, github_create_repo, github_set_repo_visibility, github_rename_repo, github_actions_status, github_actions_wait, github_actions_logs, ci_fetch_artifact_images" + (", project_run_command" if allow_local_commands else "")
		return "\n\n[GIT_HOST_TOOLS] Провайдер: %s (CI: %s). Инструменты (server=\"git\"): %s. Push/Create: %s. Git-хранилище: %s." % [prov_lbl, wf_hint, t_list, push_note, git_loc_note]

	var lines: Array[String] = [
		"",
		"=== ВСТРОЕННАЯ ИНТЕГРАЦИЯ GIT И %s CI (server=\"git\") ===" % prov_lbl.to_upper(),
		"Тебе доступны встроенные инструменты для полностью автономной работы с Git и %s БЕЗ внешних скриптов:" % prov_lbl,
		"- Активный хостинг: %s (CI-файл: %s)" % [prov_lbl, wf_hint],
		"- Хранение Git: %s" % git_loc_note,
		"- Git push / теги / создание репо: %s" % push_note,
		"- Репозиторий проекта: %s" % (repo_hint if not repo_hint.is_empty() else "определяется автоматически из origin или задаётся при github_create_repo"),
		"- Локальные команды сборки: %s" % local_cmd_note,
		"",
		"Доступные инструменты (вызывай через <mcp_call>{\"server\":\"git\",\"tool\":\"...\",\"arguments\":{...}}</mcp_call>):",
		"1. git_sync {\"branch\": \"\"} — РЕКОМЕНДУЕМЫЙ безопасный импорт и синхронизация с %s (fetch + авто-fast-forward или безопасный 3-way merge без потери локальных файлов и коммитов)." % prov_lbl,
		"2. github_create_repo (алиас: create_repo) {\"name\": \"my-app\", \"private\": true, \"description\": \"\", \"branch\": \"main\"} — создать новый репозиторий на %s, автоматически инициализировать Git (во внешней папке, если настроена) и привязать origin." % prov_lbl,
		"3. git_init_or_sync_remote {\"remote_url\": \"\", \"repo_name\": \"\", \"branch\": \"main\"} — инициализировать Git для проекта и настроить origin.",
		"4. git_status {} — статус ветки и изменённых файлов.",
		"5. git_diff {\"staged\": false, \"path\": \"\"} — просмотр диффа.",
		"6. git_log {\"limit\": 10} — история последних коммитов.",
		"7. git_commit {\"message\": \"...\", \"files\": [], \"stage_all\": true} — индексация и коммит.",
		"8. git_push {\"remote\": \"origin\", \"ref\": \"\", \"tags\": false} — отправка коммитов/тегов на %s (первый push автоматически настраивает upstream -u)." % prov_lbl,
		"9. git_pull {\"remote\": \"origin\", \"branch\": \"\", \"rebase\": false} — подтянуть изменения с удалённого репозитория (предпочитай git_sync без rebase).",
		"10. git_restore {\"path\": \"file.ext\", \"staged\": false} — откатить локальные изменения файла.",
		"11. git_branch {\"action\": \"list|create|checkout\", \"name\": \"\"} — работа с ветками.",
		"12. git_tag {\"action\": \"list|create\", \"name\": \"v0.1.0\", \"message\": \"\"} — просмотр и создание тегов.",
		"13. github_actions_status (алиас: ci_status) {\"repo\": \"\", \"limit\": 5, \"run_id\": 0} — мгновенный статус последних сборок CI (%s)." % prov_lbl,
		"14. github_actions_wait (алиас: ci_wait) {\"repo\": \"\", \"run_id\": 0, \"branch\": \"\", \"timeout_sec\": 300} — ДОЖДАТЬСЯ завершения сборки CI после push! Если сборка упадёт — инструмент сам вернёт хвост лога упавшего job'а.",
		"15. github_actions_logs (алиас: ci_logs) {\"repo\": \"\", \"job_id\": 123456, \"tail_lines\": 180} — прочитать лог конкретного job'а CI.",
		"16. ci_fetch_artifact_images (алиас: ci_screenshots) {\"repo\": \"\", \"run_id\": 0, \"artifact_name\": \"\", \"max_images\": 4} — скачать PNG/JPG/WebP скриншоты из артефакта сборки CI и прикрепить их в визуальный контекст.",
		"17. git_repair_state {\"action\": \"abort_and_clean|continue_rebase|sync_branch_to_remote\", \"branch\": \"main\"} — безопасно починить зависший rebase/merge/index.lock или продолжить rebase (continue_rebase). Не удаляет локальные коммиты без force_discard_local=true и подтверждения пользователя!",
		"18. github_set_repo_visibility {\"visibility\": \"public|private\", \"repo\": \"\"} — переключить видимость репозитория (public/private) на %s." % prov_lbl,
		"19. github_rename_repo {\"new_name\": \"new-repo-name\", \"repo\": \"\"} — переименовать репозиторий на %s и обновить origin (ВСЕГДА требует подтверждения пользователя!)." % prov_lbl,
		"20. project_run_command {\"command\": \"...\", \"timeout_sec\": 60} — выполнить команду в папке проекта (ТОЛЬКО если allow_local_commands=true или пользователь явно попросил локальный запуск).",
	]
	lines.append("")
	lines.append("СТАНДАРТНЫЙ АВТОНОМНЫЙ ЦИКЛ И БЕЗОПАСНОСТЬ:")
	lines.append("- ПРОСТОЙ И БЕЗОПАСНЫЙ GIT: перед началом правок в существующем репозитории (особенно если правки могли прийти с другого устройства через %s) вызови git_sync — он безопасно подтянет свежие коммиты без rebase и без потери файлов." % prov_lbl)
	lines.append("- НИКОГДА не вызывай git_repair_state(sync_branch_to_remote) после создания локальных коммитов! Для продолжения rebase после правки конфликтов используй git_repair_state(action=\"continue_rebase\"), а для синхронизации веток — git_sync.")
	if not allow_local_commands:
		lines.append("- РЕЖИМ ПОЛНОЙ АВТОНОМНОСТИ ЧЕРЕЗ CI (allow_local_commands=false): НЕ вызывай project_run_command вообще — даже для проверок python/flutter/git --version или генерации WAV/иконок! Реализуй генерацию звуков/ассетов прямо в коде приложения или внутри шагов CI workflow, чтобы не прерывать пользователя лишними запросами разрешений.")
	lines.append("- ЖЁСТКАЯ ЗАЩИТА РЕПОЗИТОРИЯ: ты привязан строго к репозиторию активного проекта. Доступ к репозиториям с другим именем, привязка/смена remote_url, git push/pull в не-origin и github_rename_repo ЗАБЛОКИРОВАНЫ на уровне приложения и невозможны без явного нажатия кнопки подтверждения пользователем.")
	lines.append("- Если пользователь нажал «Отклонить» / «Заблокировать» ([USER_DECLINED_ACTION] или [REPO_BOUNDARY_DENIED]) — НЕ пытайся обойти запрет; при [USER_DECLINED_ACTION] реши задачу чистым кодом/CI или подготовь команды для ручного выполнения, при [REPO_BOUNDARY_DENIED] оставайся строго в рамках текущего репозитория проекта.")
	lines.append("- Стандартный цикл: git_sync → правки → git_commit → git_push → github_actions_wait → анализ лога при падении → исправление до зелёной сборки.")
	lines.append("- КАЧЕСТВО ПЕРЕД КОММИТОМ И РЕЛИЗОМ: перед git_commit/git_push проверь все изменённые файлы и тесты единым пакетом (импорты, типы, обновлённые тесты, актуальность README.md и отсутствие дублей в CHANGELOG.md), чтобы не тратить циклы CI на мелкие ошибки. Перед тегом (git_tag) убедись, что CI на main зелёный и версия синхронизирована везде.")
	lines.append("- НИКОГДА не записывай токены/пароли в файлы проекта, workflow или URL remote — авторизация происходит автоматически.")
	return "\n".join(lines)


func execute_tool_async(tree: SceneTree, project_dir: String, tool_name: String, args: Dictionary, status_cb: Callable = Callable(), is_canceled_cb: Callable = Callable()) -> Dictionary:
	if not enabled:
		return {"ok": false, "error": "Интеграция Git / хостинга выключена в настройках."}
	var clean_tool: String = normalize_git_tool_name(tool_name)
	var norm_proj: String = normalize_path(project_dir)

	# Defense-in-depth: жёсткая проверка границ репозитория и адреса remote прямо перед выполнением
	if clean_tool in ["git_push", "git_pull", "git_sync", "git_init_or_sync_remote", "github_create_repo", "github_set_repo_visibility", "github_rename_repo", "github_actions_status", "github_actions_wait", "github_actions_logs", "ci_fetch_artifact_images", "project_run_command"]:
		var live_orig: String = ""
		if clean_tool != "project_run_command":
			live_orig = await get_live_origin_url_async(tree, norm_proj)
		var sec_chk: Dictionary = check_repo_boundary(norm_proj, clean_tool, args, live_orig)
		if bool(sec_chk.get("blocked", false)) and not bool(args.get("_user_approved", false)):
			return {"ok": false, "error": "🛑 Доступ заблокирован защитой границ репозитория: " + str(sec_chk.get("details", "несоответствующий репозиторий или попытка смены адреса без явного подтверждения пользователя."))}

	match clean_tool:
		"git_status":
			return await _tool_git_status(tree, norm_proj)
		"git_diff":
			return await _tool_git_diff(tree, norm_proj, args)
		"git_log":
			return await _tool_git_log(tree, norm_proj, args)
		"git_commit":
			return await _tool_git_commit(tree, norm_proj, args)
		"git_push":
			return await _tool_git_push(tree, norm_proj, args)
		"git_pull":
			return await _tool_git_pull(tree, norm_proj, args)
		"git_sync":
			return await _tool_git_sync(tree, norm_proj, args)
		"git_restore":
			return await _tool_git_restore(tree, norm_proj, args)
		"git_branch":
			return await _tool_git_branch(tree, norm_proj, args)
		"git_tag":
			return await _tool_git_tag(tree, norm_proj, args)
		"git_init_or_sync_remote":
			return await _tool_git_init_or_sync_remote(tree, norm_proj, args)
		"git_repair_state":
			return await _tool_git_repair_state(tree, norm_proj, args)
		"github_create_repo":
			return await _tool_create_repo(tree, norm_proj, args)
		"github_set_repo_visibility":
			return await _tool_set_repo_visibility(tree, norm_proj, args)
		"github_rename_repo":
			return await _tool_rename_repo(tree, norm_proj, args)
		"github_actions_status":
			return await _tool_ci_status(tree, norm_proj, args)
		"github_actions_wait":
			return await _tool_ci_wait(tree, norm_proj, args, status_cb, is_canceled_cb)
		"github_actions_logs":
			return await _tool_ci_logs(tree, norm_proj, args)
		"ci_fetch_artifact_images":
			return await _tool_ci_fetch_artifact_images(tree, norm_proj, args)
		"project_run_command":
			return await _tool_project_run_command(tree, norm_proj, args)
		_:
			return {"ok": false, "error": "Неизвестный Git/CI инструмент: " + tool_name}


func _tool_git_status(tree: SceneTree, project_dir: String) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	var r: Dictionary = await _run_git_async(tree, project_dir, ["status", "--short", "--branch"])
	if not bool(r.get("ok", false)):
		return {"ok": false, "error": str(r.get("output", "git status завершился с ошибкой"))}
	var out: String = str(r.get("output", ""))
	return {"ok": true, "text": out if not out.is_empty() else "Рабочее дерево чистое."}


func _tool_git_diff(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	var git_args: Array = ["diff"]
	if bool(args.get("staged", false)) or bool(args.get("cached", false)):
		git_args.append("--staged")
	if bool(args.get("stat", false)):
		git_args.append("--stat")
	var rel_path: String = str(args.get("path", args.get("file_path", ""))).strip_edges()
	if not rel_path.is_empty():
		git_args.append("--")
		git_args.append(rel_path)
	var r: Dictionary = await _run_git_async(tree, project_dir, git_args)
	if not bool(r.get("ok", false)):
		return {"ok": false, "error": str(r.get("output", "git diff завершился с ошибкой"))}
	var out: String = str(r.get("output", ""))
	return {"ok": true, "text": out if not out.is_empty() else "Нет отличий (diff пуст)."}


func _tool_git_log(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	var limit: int = clampi(int(args.get("limit", args.get("count", 10))), 1, 50)
	var r: Dictionary = await _run_git_async(tree, project_dir, ["log", "-n", str(limit), "--oneline", "--decorate"])
	if not bool(r.get("ok", false)):
		return {"ok": false, "error": str(r.get("output", "git log завершился с ошибкой"))}
	return {"ok": true, "text": str(r.get("output", ""))}


func _tool_git_commit(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	var message: String = str(args.get("message", args.get("msg", ""))).strip_edges()
	if message.is_empty():
		return {"ok": false, "error": "Нужно указать непустое сообщение коммита (message)."}

	var files_var: Variant = args.get("files", [])
	var files: Array = files_var if files_var is Array else []
	var stage_all: bool = bool(args.get("stage_all", files.is_empty()))

	if not files.is_empty():
		var add_args: Array = ["add", "--"]
		for fp in files:
			var s: String = str(fp).strip_edges()
			if not s.is_empty():
				add_args.append(s)
		var ar: Dictionary = await _run_git_async(tree, project_dir, add_args)
		if not bool(ar.get("ok", false)):
			return {"ok": false, "error": "git add ошибка: " + str(ar.get("output", ""))}
	elif stage_all:
		var ar2: Dictionary = await _run_git_async(tree, project_dir, ["add", "-A"])
		if not bool(ar2.get("ok", false)):
			return {"ok": false, "error": "git add -A ошибка: " + str(ar2.get("output", ""))}

	var cr: Dictionary = await _run_git_async(tree, project_dir, ["commit", "-m", message])
	if not bool(cr.get("ok", false)):
		return {"ok": false, "error": "git commit ошибка: " + str(cr.get("output", ""))}
	return {"ok": true, "text": str(cr.get("output", "Коммит создан."))}


func _tool_git_push(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	if not allow_push and not bool(args.get("_user_approved", false)):
		return {"ok": false, "error": "Отправка на сервер (git push) отключена в настройках безопасности и не была подтверждена пользователем."}

	var remote: String = str(args.get("remote", "origin")).strip_edges()
	if remote.is_empty():
		remote = "origin"
	var ref_name: String = str(args.get("ref", args.get("branch", ""))).strip_edges()
	var push_tags: bool = bool(args.get("tags", false))
	var set_up: bool = bool(args.get("set_upstream", false))

	if ref_name.is_empty() and not push_tags:
		var br_chk: Dictionary = await _run_git_async(tree, project_dir, ["rev-parse", "--abbrev-ref", "HEAD"], false, 10.0)
		if bool(br_chk.get("ok", false)):
			var cur_br: String = str(br_chk.get("output", "")).strip_edges()
			if not cur_br.is_empty() and cur_br != "HEAD":
				var up_chk: Dictionary = await _run_git_async(tree, project_dir, ["rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{u}"], false, 10.0)
				if not bool(up_chk.get("ok", false)):
					ref_name = cur_br
					set_up = true

	var git_args: Array = ["push"]
	if set_up:
		git_args.append("-u")
	git_args.append(remote)
	if not ref_name.is_empty():
		git_args.append(ref_name)
	if push_tags:
		git_args.append("--tags")

	var pr: Dictionary = await _run_git_async(tree, project_dir, git_args, true, 90.0)
	if not bool(pr.get("ok", false)):
		return {"ok": false, "error": "git push ошибка: " + str(pr.get("output", ""))}
	var out: String = str(pr.get("output", ""))
	return {"ok": true, "text": out if not out.is_empty() else "git push выполнен успешно."}


func _tool_git_pull(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	var remote: String = str(args.get("remote", "origin")).strip_edges()
	if remote.is_empty():
		remote = "origin"
	var branch: String = str(args.get("branch", "")).strip_edges()
	var git_args: Array = ["pull"]
	if bool(args.get("rebase", false)):
		git_args.append("--rebase")
	else:
		git_args.append("--no-rebase")
	git_args.append(remote)
	if not branch.is_empty():
		git_args.append(branch)
	var r: Dictionary = await _run_git_async(tree, project_dir, git_args, true, 90.0)
	if not bool(r.get("ok", false)):
		return {"ok": false, "error": "git pull ошибка: " + str(r.get("output", ""))}
	var out: String = str(r.get("output", ""))
	return {"ok": true, "text": out if not out.is_empty() else "git pull выполнен успешно."}


func _tool_git_sync(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	if not is_desktop_supported():
		return {"ok": false, "error": "Локальная синхронизация Git поддерживается только на Desktop."}
	var pcfg: Dictionary = get_project_config(project_dir)
	var target_branch: String = str(args.get("branch", "")).strip_edges()
	if target_branch.is_empty():
		var br_r: Dictionary = await _run_git_async(tree, project_dir, ["symbolic-ref", "--short", "HEAD"], false, 15.0)
		if bool(br_r.get("ok", false)) and not str(br_r.get("output", "")).strip_edges().is_empty():
			target_branch = str(br_r.get("output", "")).strip_edges()
		else:
			target_branch = str(pcfg.get("default_branch", "main")).strip_edges()
	if target_branch.is_empty():
		target_branch = "main"

	# 1) Проверяем, нет ли зависшего rebase / merge
	var actual_git_dir: String = resolve_effective_git_dir(project_dir)
	if actual_git_dir.is_empty() or not DirAccess.dir_exists_absolute(actual_git_dir):
		var rev_g: Dictionary = await _run_git_async(tree, project_dir, ["rev-parse", "--absolute-git-dir"], false, 15.0)
		if bool(rev_g.get("ok", false)):
			actual_git_dir = normalize_path(str(rev_g.get("output", "")).strip_edges())
	if not actual_git_dir.is_empty() and (DirAccess.dir_exists_absolute(actual_git_dir + "/rebase-merge") or DirAccess.dir_exists_absolute(actual_git_dir + "/rebase-apply") or FileAccess.file_exists(actual_git_dir + "/MERGE_HEAD")):
		return {"ok": false, "error": "В репозитории есть незавершённый rebase/merge. Сначала завершите его через git_repair_state(action=\"continue_rebase\") или безопасно отмените через git_repair_state(action=\"abort_and_clean\")."}

	# 2) Скачиваем обновления с origin
	var fr: Dictionary = await _run_git_async(tree, project_dir, ["fetch", "origin", "--prune"], true, 60.0)
	if not bool(fr.get("ok", false)):
		return {"ok": false, "error": "Не удалось получить обновления с origin: " + str(fr.get("output", ""))}

	# Проверяем существование origin/<target_branch>
	var ref_chk: Dictionary = await _run_git_async(tree, project_dir, ["rev-parse", "--verify", "origin/" + target_branch], false, 15.0)
	if not bool(ref_chk.get("ok", false)):
		return {"ok": true, "text": "Удалённая ветка origin/%s ещё не создана (первый push создаст её). Локальные файлы сохранены." % target_branch}

	# 3) Проверяем detached HEAD — если есть локальные коммиты на detached HEAD, привязываем их к ветке без потери
	var head_sym: Dictionary = await _run_git_async(tree, project_dir, ["symbolic-ref", "--short", "HEAD"], false, 15.0)
	if not bool(head_sym.get("ok", false)):
		var attach_r: Dictionary = await _run_git_async(tree, project_dir, ["checkout", "-B", target_branch], false, 20.0)
		if not bool(attach_r.get("ok", false)):
			return {"ok": false, "error": "Репозиторий в состоянии detached HEAD, не удалось привязать к ветке %s: %s" % [target_branch, str(attach_r.get("output", ""))]}

	# 4) Считаем ahead / behind относительно origin/<branch>
	var lr_r: Dictionary = await _run_git_async(tree, project_dir, ["rev-list", "--left-right", "--count", "HEAD...origin/" + target_branch], false, 15.0)
	var ahead_n: int = 0
	var behind_n: int = 0
	if bool(lr_r.get("ok", false)):
		var parts: PackedStringArray = str(lr_r.get("output", "")).strip_edges().split("\t")
		if parts.size() >= 2:
			ahead_n = int(parts[0])
			behind_n = int(parts[1])
		else:
			var sp_parts: PackedStringArray = str(lr_r.get("output", "")).strip_edges().split(" ", false)
			if sp_parts.size() >= 2:
				ahead_n = int(sp_parts[0])
				behind_n = int(sp_parts[1])

	if behind_n == 0:
		return {"ok": true, "text": "✓ Ветка %s синхронизирована с origin/%s (локальных коммитов впереди: %d, отставание: 0)." % [target_branch, target_branch, ahead_n]}

	# 5) Есть новые коммиты на сервере (например, с другого устройства) — проверяем рабочее дерево
	var por: Dictionary = await _run_git_async(tree, project_dir, ["status", "--porcelain"], false, 15.0)
	var is_dirty: bool = bool(por.get("ok", false)) and not str(por.get("output", "")).strip_edges().is_empty()
	var stashed: bool = false
	var notes: Array[String] = []
	if is_dirty:
		var st_r: Dictionary = await _run_git_async(tree, project_dir, ["stash", "push", "-u", "-m", "mwai-auto-sync"], false, 30.0)
		if not bool(st_r.get("ok", false)):
			return {"ok": false, "error": "На сервере есть %d новых коммитов, но не удалось временно сохранить локальные правки в stash: %s. Сначала сделайте git_commit." % [behind_n, str(st_r.get("output", ""))]}
		stashed = true
		notes.append("✓ Локальные незакоммиченные правки временно спрятаны в stash.")

	var sync_ok: bool = false
	var sync_out: String = ""
	if ahead_n == 0:
		var ff_r: Dictionary = await _run_git_async(tree, project_dir, ["merge", "--ff-only", "origin/" + target_branch], false, 45.0)
		sync_ok = bool(ff_r.get("ok", false))
		sync_out = str(ff_r.get("output", "")).strip_edges()
		if sync_ok:
			notes.append("✓ Импортировано %d новых коммитов с origin/%s (fast-forward)." % [behind_n, target_branch])
	else:
		var mg_r: Dictionary = await _run_git_async(tree, project_dir, ["merge", "--no-edit", "origin/" + target_branch], false, 60.0)
		sync_ok = bool(mg_r.get("ok", false))
		sync_out = str(mg_r.get("output", "")).strip_edges()
		if sync_ok:
			notes.append("✓ Безопасно объединены локальные коммиты (%d) и обновления с origin/%s (%d) через 3-way merge без потери файлов." % [ahead_n, target_branch, behind_n])

	if not sync_ok:
		var st_err: String = "Не удалось автоматически объединить ветку %s с origin/%s (ahead=%d, behind=%d):\n%s" % [target_branch, target_branch, ahead_n, behind_n, sync_out]
		if stashed:
			st_err += "\n(Ваши незакоммиченные правки сохранены в git stash и НЕ потеряны.)"
		return {"ok": false, "error": st_err}

	if stashed:
		var pop_r: Dictionary = await _run_git_async(tree, project_dir, ["stash", "pop"], false, 30.0)
		if bool(pop_r.get("ok", false)):
			notes.append("✓ Локальные незакоммиченные правки восстановлены поверх обновлённого кода.")
		else:
			notes.append("⚠️ Обновления с origin/%s импортированы, но при возврате локальных правок из stash возник конфликт:\n%s" % [target_branch, str(pop_r.get("output", "")).strip_edges()])

	if not sync_out.is_empty():
		notes.append(sync_out)
	return {"ok": true, "text": "\n".join(notes)}


func _tool_git_restore(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	var rel_p: String = str(args.get("path", args.get("file_path", ""))).strip_edges()
	if rel_p.is_empty():
		return {"ok": false, "error": "Укажите путь файла (path) для отката."}
	var git_args: Array = ["restore"]
	if bool(args.get("staged", false)):
		git_args.append("--staged")
	git_args.append("--")
	git_args.append(rel_p)
	var r: Dictionary = await _run_git_async(tree, project_dir, git_args)
	if not bool(r.get("ok", false)):
		return {"ok": false, "error": "git restore ошибка: " + str(r.get("output", ""))}
	return {"ok": true, "text": "Изменения в %s откачены." % rel_p}


func _tool_git_branch(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	var action: String = str(args.get("action", "list")).strip_edges().to_lower()
	var name: String = str(args.get("name", args.get("branch", ""))).strip_edges()

	if action == "list" or name.is_empty():
		var lr: Dictionary = await _run_git_async(tree, project_dir, ["branch", "-a"])
		return {"ok": bool(lr.get("ok", false)), "text": str(lr.get("output", "")), "error": "" if bool(lr.get("ok", false)) else str(lr.get("output", ""))}
	elif action == "create":
		var cr: Dictionary = await _run_git_async(tree, project_dir, ["checkout", "-b", name])
		return {"ok": bool(cr.get("ok", false)), "text": str(cr.get("output", "")), "error": "" if bool(cr.get("ok", false)) else str(cr.get("output", ""))}
	elif action == "checkout" or action == "switch":
		var sw: Dictionary = await _run_git_async(tree, project_dir, ["checkout", name])
		return {"ok": bool(sw.get("ok", false)), "text": str(sw.get("output", "")), "error": "" if bool(sw.get("ok", false)) else str(sw.get("output", ""))}
	return {"ok": false, "error": "Неизвестное действие git_branch: " + action + " (ожидается list, create или checkout)."}


func _tool_git_tag(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	var action: String = str(args.get("action", "list")).strip_edges().to_lower()
	var name: String = str(args.get("name", args.get("tag", ""))).strip_edges()
	var msg: String = str(args.get("message", "")).strip_edges()

	if action == "list" or name.is_empty():
		var lr: Dictionary = await _run_git_async(tree, project_dir, ["tag", "-l", "--sort=-creatordate"])
		var out: String = str(lr.get("output", ""))
		return {"ok": bool(lr.get("ok", false)), "text": out if not out.is_empty() else "Тегов пока нет.", "error": "" if bool(lr.get("ok", false)) else out}
	elif action == "create":
		var tag_args: Array = ["tag"]
		if not msg.is_empty():
			tag_args.append("-a")
			tag_args.append(name)
			tag_args.append("-m")
			tag_args.append(msg)
		else:
			tag_args.append(name)
		var tr: Dictionary = await _run_git_async(tree, project_dir, tag_args)
		if not bool(tr.get("ok", false)):
			return {"ok": false, "error": str(tr.get("output", "git tag ошибка"))}
		return {"ok": true, "text": "Тег %s создан." % name}
	return {"ok": false, "error": "Неизвестное действие git_tag: " + action}


func _tool_git_init_or_sync_remote(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	var pcfg: Dictionary = get_project_config(project_dir)
	var repo_name_arg: String = str(args.get("repo_name", args.get("name", ""))).strip_edges()
	var remote_url: String = str(args.get("remote_url", pcfg.get("remote_url", ""))).strip_edges()
	var branch: String = str(args.get("branch", pcfg.get("default_branch", "main"))).strip_edges()
	if branch.is_empty():
		branch = "main"

	var detected_owner_repo: String = _extract_owner_repo_from_url(remote_url)
	if repo_name_arg.is_empty() and not detected_owner_repo.is_empty():
		repo_name_arg = sanitize_repo_name(detected_owner_repo)

	var actual_git_dir: String = resolve_effective_git_dir(project_dir, repo_name_arg)
	var notes: Array[String] = []

	var check_rev: Dictionary = await _run_git_async(tree, project_dir, ["rev-parse", "--is-inside-work-tree"], false, 15.0, false, repo_name_arg)
	if not bool(check_rev.get("ok", false)):
		if not actual_git_dir.is_empty():
			DirAccess.make_dir_recursive_absolute(actual_git_dir)
			var ir: Dictionary = await _run_git_async(tree, project_dir, ["init", "-b", branch], false, 20.0, false, repo_name_arg)
			if not bool(ir.get("ok", false)):
				ir = await _run_git_async(tree, project_dir, ["init"], false, 20.0, false, repo_name_arg)
			if not bool(ir.get("ok", false)):
				return {"ok": false, "error": "Не удалось инициализировать внешний git_dir: " + str(ir.get("output", ""))}
			await _run_git_async(tree, project_dir, ["config", "core.bare", "false"], false, 10.0, false, repo_name_arg)
			notes.append("Инициализирован внешний Git-репозиторий: %s (в папке проекта .git не создавался)" % actual_git_dir)
		else:
			var ir2: Dictionary = await _run_git_async(tree, project_dir, ["init", "-b", branch], false, 20.0)
			if not bool(ir2.get("ok", false)):
				ir2 = await _run_git_async(tree, project_dir, ["init"], false, 20.0)
			if not bool(ir2.get("ok", false)):
				return {"ok": false, "error": "Не удалось выполнить git init: " + str(ir2.get("output", ""))}
			notes.append("Инициализирован Git-репозиторий в папке проекта.")

	if not remote_url.is_empty():
		var cur_remote: Dictionary = await _run_git_async(tree, project_dir, ["remote", "get-url", "origin"], false, 10.0, false, repo_name_arg)
		if bool(cur_remote.get("ok", false)):
			var sr: Dictionary = await _run_git_async(tree, project_dir, ["remote", "set-url", "origin", remote_url], false, 10.0, false, repo_name_arg)
			if bool(sr.get("ok", false)):
				notes.append("Remote origin обновлён: " + remote_url)
		else:
			var ar: Dictionary = await _run_git_async(tree, project_dir, ["remote", "add", "origin", remote_url], false, 10.0, false, repo_name_arg)
			if bool(ar.get("ok", false)):
				notes.append("Remote origin добавлен: " + remote_url)

	var next_cfg: Dictionary = pcfg.duplicate(true)
	if not actual_git_dir.is_empty() and str(next_cfg.get("git_dir", "")).is_empty():
		next_cfg["git_dir"] = actual_git_dir
	if not remote_url.is_empty():
		next_cfg["remote_url"] = remote_url
	if not detected_owner_repo.is_empty():
		next_cfg["github_repo"] = detected_owner_repo
	next_cfg["default_branch"] = branch
	set_project_config(project_dir, next_cfg)

	return {"ok": true, "text": "\n".join(notes) if not notes.is_empty() else "Репозиторий уже инициализирован и готов."}


func _tool_create_repo(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	var prov: String = get_active_provider()
	var prov_lbl: String = get_provider_label(prov)
	if prov == PROVIDER_GENERIC:
		return {"ok": false, "error": "Создание репозитория через API недоступно в режиме «Только Git». Используйте git_init_or_sync_remote с готовым URL."}
	var user_ok: bool = bool(args.get("_user_approved", false))
	if not allow_push and not user_ok:
		return {"ok": false, "error": "Создание репозитория отключено в настройках и не было подтверждено пользователем."}
	var existing_cfg_repo: String = resolve_github_repo(project_dir)
	if not existing_cfg_repo.is_empty() and not user_ok:
		return {"ok": false, "error": "У проекта уже задан репозиторий «%s». Замена или создание нового репозитория требует подтверждения пользователя." % existing_cfg_repo}
	var tok: String = get_active_token()
	if tok.is_empty():
		return {"ok": false, "error": "Для создания репозитория на %s укажите токен доступа в настройках." % prov_lbl}

	var raw_name: String = str(args.get("name", args.get("repo", args.get("repo_name", "")))).strip_edges()
	var repo_name: String = sanitize_repo_name(raw_name) if not raw_name.is_empty() else derive_repo_name_for_project(project_dir)
	var description: String = str(args.get("description", "")).strip_edges()
	var is_private: bool = bool(args.get("private", true))
	var branch: String = str(args.get("branch", args.get("default_branch", "main"))).strip_edges()
	if branch.is_empty():
		branch = "main"
	var auto_init_git: bool = bool(args.get("auto_init_git", true))

	var api_url: String = ""
	var payload: Dictionary = {}
	var base: String = get_active_base_url()

	if prov == PROVIDER_GITHUB:
		api_url = "https://api.github.com/user/repos"
		payload = {"name": repo_name, "description": description, "private": is_private, "auto_init": false}
	elif prov == PROVIDER_GITEA:
		if base.is_empty():
			return {"ok": false, "error": "Укажите URL сервера Gitea / Forgejo в настройках."}
		api_url = base + "/api/v1/user/repos"
		payload = {"name": repo_name, "description": description, "private": is_private, "auto_init": false, "default_branch": branch}
	elif prov == PROVIDER_GITLAB:
		api_url = base + "/api/v4/projects"
		payload = {
			"name": repo_name,
			"path": repo_name,
			"description": description,
			"visibility": "private" if is_private else "public",
			"default_branch": branch,
			"initialize_with_readme": false,
		}

	var res: Dictionary = await _http_request_async(tree, api_url, HTTPClient.METHOD_POST, JSON.stringify(payload), true)
	if not bool(res.get("ok", false)):
		var st_code: int = int(res.get("status", 0))
		if st_code == 422 or st_code == 409 or st_code == 400:
			var err_b: String = str(res.get("body", "")).to_lower()
			if err_b.contains("already") or err_b.contains("taken") or err_b.contains("exists"):
				return {"ok": false, "error": "Репозиторий «%s» уже существует на %s. Используйте git_init_or_sync_remote с его URL." % [repo_name, prov_lbl]}
		return {"ok": false, "error": "Не удалось создать репозиторий на %s: %s" % [prov_lbl, str(res.get("error", ""))]}

	var parsed: Variant = JSON.parse_string(str(res.get("body", "")))
	if not (parsed is Dictionary):
		return {"ok": false, "error": "%s вернул некорректный JSON при создании репозитория." % prov_lbl}
	var pd: Dictionary = parsed as Dictionary
	var full_name: String = str(pd.get("full_name", pd.get("path_with_namespace", repo_name)))
	var clone_url: String = str(pd.get("clone_url", pd.get("http_url_to_repo", "%s/%s.git" % [base, full_name])))
	var html_url: String = str(pd.get("html_url", pd.get("web_url", "%s/%s" % [base, full_name])))

	var msg_lines: Array[String] = [
		"✓ Создан %s репозиторий %s: %s (%s)" % ["приватный" if is_private else "публичный", prov_lbl, full_name, html_url],
	]

	if not project_dir.is_empty():
		var pcfg: Dictionary = get_project_config(project_dir)
		pcfg["github_repo"] = full_name
		pcfg["remote_url"] = clone_url
		pcfg["default_branch"] = branch
		if str(pcfg.get("git_dir", "")).is_empty() and not normalize_path(external_git_root).is_empty():
			pcfg["git_dir"] = normalize_path(external_git_root) + "/" + repo_name + ".git"
		set_project_config(project_dir, pcfg)

		if auto_init_git and is_desktop_supported():
			var init_res: Dictionary = await _tool_git_init_or_sync_remote(tree, project_dir, {
				"remote_url": clone_url,
				"repo_name": repo_name,
				"branch": branch,
				"_user_approved": true,
			})
			if bool(init_res.get("ok", false)):
				msg_lines.append(str(init_res.get("text", "")))
			else:
				msg_lines.append("⚠ Локальная инициализация Git: " + str(init_res.get("error", "")))

	return {"ok": true, "text": "\n".join(msg_lines)}


func _remove_dir_recursive_safe(dir_path: String, allowed_parent: String) -> bool:
	var norm_d: String = normalize_path(dir_path)
	var norm_p: String = normalize_path(allowed_parent)
	if norm_d.is_empty() or norm_p.is_empty() or not norm_d.begins_with(norm_p + "/"):
		return false
	if not DirAccess.dir_exists_absolute(norm_d):
		return false
	var da: DirAccess = DirAccess.open(norm_d)
	if da == null:
		return false
	da.list_dir_begin()
	var entry: String = da.get_next()
	while entry != "":
		if entry != "." and entry != "..":
			var full_p: String = norm_d + "/" + entry
			if da.current_is_dir():
				_remove_dir_recursive_safe(full_p, norm_p)
			else:
				DirAccess.remove_absolute(full_p)
		entry = da.get_next()
	da.list_dir_end()
	return DirAccess.remove_absolute(norm_d) == OK


func _tool_git_repair_state(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if project_dir.is_empty():
		return {"ok": false, "error": "Не открыта папка проекта."}
	if not is_desktop_supported():
		return {"ok": false, "error": "Восстановление локального Git поддерживается только на Desktop."}
	var action: String = str(args.get("action", "abort_and_clean")).strip_edges().to_lower()
	var pcfg: Dictionary = get_project_config(project_dir)
	var target_branch: String = str(args.get("branch", pcfg.get("default_branch", "main"))).strip_edges()
	if target_branch.is_empty():
		target_branch = "main"

	var actual_git_dir: String = resolve_effective_git_dir(project_dir)
	if actual_git_dir.is_empty() or not DirAccess.dir_exists_absolute(actual_git_dir):
		var rev_g: Dictionary = await _run_git_async(tree, project_dir, ["rev-parse", "--absolute-git-dir"], false, 15.0)
		if bool(rev_g.get("ok", false)):
			actual_git_dir = normalize_path(str(rev_g.get("output", "")).strip_edges())
		elif DirAccess.dir_exists_absolute(project_dir + "/.git"):
			actual_git_dir = normalize_path(project_dir + "/.git")

	var notes: Array[String] = []
	if action == "continue_rebase":
		if bool(args.get("stage_all", true)):
			await _run_git_async(tree, project_dir, ["add", "-A"], false, 20.0)
		var cr: Dictionary = await _run_git_async(tree, project_dir, ["-c", "core.editor=true", "rebase", "--continue"], false, 45.0)
		if not bool(cr.get("ok", false)):
			var cr_out: String = str(cr.get("output", "")).strip_edges()
			return {"ok": false, "error": "git rebase --continue не завершён:\n" + cr_out}
		notes.append("✓ Rebase успешно продолжен/завершён без потери локальных коммитов.")
		var cr_txt: String = str(cr.get("output", "")).strip_edges()
		if not cr_txt.is_empty():
			notes.append(cr_txt)
	elif action == "sync_branch_to_remote":
		var por: Dictionary = await _run_git_async(tree, project_dir, ["status", "--porcelain"], false, 15.0)
		if bool(por.get("ok", false)) and not str(por.get("output", "")).strip_edges().is_empty():
			return {"ok": false, "error": "Рабочая папка содержит незакоммиченные изменения. Сначала сделайте git_commit или откатите ненужные файлы, чтобы не потерять правки."}
		var fr: Dictionary = await _run_git_async(tree, project_dir, ["fetch", "origin"], true, 60.0)
		if not bool(fr.get("ok", false)):
			return {"ok": false, "error": "Не удалось выполнить git fetch origin: " + str(fr.get("output", ""))}
		# ЖЁСТКАЯ ЗАЩИТА ОТ ПОТЕРИ ЛОКАЛЬНЫХ КОММИТОВ: проверяем, нет ли в HEAD коммитов, которых нет на origin/<branch>
		var force_discard: bool = bool(args.get("force_discard_local", false)) and bool(args.get("_user_approved", false))
		var unpushed_r: Dictionary = await _run_git_async(tree, project_dir, ["rev-list", "--count", "origin/" + target_branch + "..HEAD"], false, 15.0)
		var unpushed_cnt: int = int(str(unpushed_r.get("output", "0")).strip_edges()) if bool(unpushed_r.get("ok", false)) else 0
		if unpushed_cnt > 0 and not force_discard:
			var sym_chk: Dictionary = await _run_git_async(tree, project_dir, ["symbolic-ref", "--short", "HEAD"], false, 10.0)
			if not bool(sym_chk.get("ok", false)):
				# Detached HEAD с локальными коммитами — безопасно привязываем текущие коммиты к ветке вместо их уничтожения!
				var save_co: Dictionary = await _run_git_async(tree, project_dir, ["checkout", "-B", target_branch], false, 20.0)
				if bool(save_co.get("ok", false)):
					notes.append("🛡️ Обнаружено %d локальных коммитов на detached HEAD — они СОХРАНЕНЫ и привязаны к ветке %s (сброс к origin/%s отменён, чтобы не уничтожить вашу работу)." % [unpushed_cnt, target_branch, target_branch])
					notes.append("Теперь вызовите git_sync (для слияния с origin/%s) или git_push." % target_branch)
				else:
					return {"ok": false, "error": "🛡️ Отказ: в HEAD есть %d локальных коммитов, отсутствующих на origin/%s. Сброс заблокирован для защиты ваших файлов! Используйте git_sync или передайте force_discard_local=true (потребует подтверждения пользователя)." % [unpushed_cnt, target_branch]}
			else:
				return {"ok": false, "error": "🛡️ Отказ: локальная ветка содержит %d неотправленных коммитов, которых нет на origin/%s. Операция sync_branch_to_remote заблокирована, чтобы не уничтожить ваши файлы! Используйте git_sync для безопасного объединения с origin или git_push." % [unpushed_cnt, target_branch]}
		else:
			var co: Dictionary = await _run_git_async(tree, project_dir, ["checkout", "-B", target_branch, "origin/" + target_branch], false, 30.0)
			if not bool(co.get("ok", false)):
				return {"ok": false, "error": "Не удалось переключить ветку %s на origin/%s: %s" % [target_branch, target_branch, str(co.get("output", ""))]}
			notes.append("✓ Ветка %s синхронизирована с origin/%s." % [target_branch, target_branch])
	else:
		for abort_cmd in [["rebase", "--abort"], ["merge", "--abort"], ["cherry-pick", "--abort"]]:
			var ar: Dictionary = await _run_git_async(tree, project_dir, abort_cmd, false, 15.0)
			if bool(ar.get("ok", false)):
				notes.append("✓ Выполнено git %s" % " ".join(abort_cmd))
		if not actual_git_dir.is_empty() and DirAccess.dir_exists_absolute(actual_git_dir):
			for state_dir in ["rebase-merge", "rebase-apply"]:
				var sd_path: String = actual_git_dir + "/" + state_dir
				if DirAccess.dir_exists_absolute(sd_path):
					if _remove_dir_recursive_safe(sd_path, actual_git_dir):
						notes.append("✓ Удалён зависший каталог %s" % state_dir)
			for state_file in ["MERGE_HEAD", "MERGE_MSG", "MERGE_MODE", "CHERRY_PICK_HEAD", "REVERT_HEAD", "AUTO_MERGE", "index.lock", "HEAD.lock", "ORIG_HEAD.lock"]:
				var sf_path: String = actual_git_dir + "/" + state_file
				if FileAccess.file_exists(sf_path):
					if DirAccess.remove_absolute(sf_path) == OK:
						notes.append("✓ Удалён зависший файл %s" % state_file)
		if notes.is_empty():
			notes.append("Зависших состояний rebase/merge/lock не обнаружено.")

	var st_after: Dictionary = await _run_git_async(tree, project_dir, ["status", "--short", "--branch"], false, 15.0)
	if bool(st_after.get("ok", false)):
		notes.append("Текущий git status:\n" + str(st_after.get("output", "")).strip_edges())
	return {"ok": true, "text": "\n".join(notes)}


func _tool_set_repo_visibility(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	var prov: String = get_active_provider()
	var prov_lbl: String = get_provider_label(prov)
	if prov == PROVIDER_GENERIC:
		return {"ok": false, "error": "Смена видимости репозитория через API недоступна в режиме «Только Git»."}
	if not allow_push and not bool(args.get("_user_approved", false)):
		return {"ok": false, "error": "Изменение видимости репозитория отключено в настройках (allow_push=false) и не подтверждено пользователем."}
	var tok: String = get_active_token()
	if tok.is_empty():
		return {"ok": false, "error": "Для смены видимости репозитория на %s укажите токен доступа в настройках." % prov_lbl}

	var vis_str: String = str(args.get("visibility", "")).strip_edges().to_lower()
	var is_private: bool = true
	if vis_str == "public":
		is_private = false
	elif vis_str == "private":
		is_private = true
	elif args.has("private"):
		is_private = bool(args.get("private", true))
	else:
		return {"ok": false, "error": "Укажите параметр visibility: \"public\" или \"private\"."}

	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, str(args.get("repo", "")))
	if owner_repo.is_empty():
		return {"ok": false, "error": "Не удалось определить репозиторий (owner/repo). Укажите его в настройках проекта."}

	var base: String = get_active_base_url()
	var api_url: String = ""
	var method: int = HTTPClient.METHOD_PATCH
	var payload: Dictionary = {}
	if prov == PROVIDER_GITHUB:
		api_url = "https://api.github.com/repos/%s" % owner_repo
		payload = {"private": is_private}
	elif prov == PROVIDER_GITEA:
		if base.is_empty():
			return {"ok": false, "error": "Укажите URL сервера Gitea / Forgejo в настройках."}
		api_url = "%s/api/v1/repos/%s" % [base, owner_repo]
		payload = {"private": is_private}
	elif prov == PROVIDER_GITLAB:
		method = HTTPClient.METHOD_PUT
		api_url = "%s/api/v4/projects/%s" % [base, owner_repo.uri_encode()]
		payload = {"visibility": "private" if is_private else "public"}

	var res: Dictionary = await _http_request_async(tree, api_url, method, JSON.stringify(payload), true)
	if not bool(res.get("ok", false)):
		var st_c: int = int(res.get("status", 0))
		var perm_hint: String = ""
		if st_c == 403 or st_c == 404:
			perm_hint = "\n💡 Проверьте права токена: " + get_token_permissions_guide(prov)
		return {"ok": false, "error": "Не удалось изменить видимость %s на %s: %s%s" % [owner_repo, prov_lbl, str(res.get("error", "")), perm_hint]}
	return {"ok": true, "text": "✓ Репозиторий %s на %s теперь %s." % [owner_repo, prov_lbl, "приватный (private)" if is_private else "публичный (public)"]}


func _tool_rename_repo(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	var prov: String = get_active_provider()
	var prov_lbl: String = get_provider_label(prov)
	if prov == PROVIDER_GENERIC:
		return {"ok": false, "error": "Переименование репозитория через API недоступно в режиме «Только Git»."}
	if not bool(args.get("_user_approved", false)):
		return {"ok": false, "error": "Переименование репозитория ВСЕГДА требует явного подтверждения пользователя."}
	var tok: String = get_active_token()
	if tok.is_empty():
		return {"ok": false, "error": "Для переименования репозитория на %s укажите токен доступа в настройках." % prov_lbl}

	var raw_new: String = str(args.get("new_name", args.get("name", ""))).strip_edges()
	var new_slug: String = sanitize_repo_name(raw_new)
	if raw_new.is_empty() or new_slug.is_empty():
		return {"ok": false, "error": "Укажите корректное новое имя репозитория в параметре new_name."}

	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, str(args.get("repo", "")))
	if owner_repo.is_empty():
		return {"ok": false, "error": "Не удалось определить текущий репозиторий (owner/repo)."}

	var base: String = get_active_base_url()
	var api_url: String = ""
	var method: int = HTTPClient.METHOD_PATCH
	var payload: Dictionary = {}
	if prov == PROVIDER_GITHUB:
		api_url = "https://api.github.com/repos/%s" % owner_repo
		payload = {"name": new_slug}
	elif prov == PROVIDER_GITEA:
		if base.is_empty():
			return {"ok": false, "error": "Укажите URL сервера Gitea / Forgejo в настройках."}
		api_url = "%s/api/v1/repos/%s" % [base, owner_repo]
		payload = {"name": new_slug}
	elif prov == PROVIDER_GITLAB:
		method = HTTPClient.METHOD_PUT
		api_url = "%s/api/v4/projects/%s" % [base, owner_repo.uri_encode()]
		payload = {"name": new_slug, "path": new_slug}

	var res: Dictionary = await _http_request_async(tree, api_url, method, JSON.stringify(payload), true)
	if not bool(res.get("ok", false)):
		var st_c: int = int(res.get("status", 0))
		var perm_hint: String = ""
		if st_c == 403 or st_c == 404:
			perm_hint = "\n💡 Проверьте права токена: " + get_token_permissions_guide(prov)
		return {"ok": false, "error": "Не удалось переименовать %s на %s: %s%s" % [owner_repo, prov_lbl, str(res.get("error", "")), perm_hint]}

	var parsed: Variant = JSON.parse_string(str(res.get("body", "")))
	var new_full: String = owner_repo.substr(0, owner_repo.rfind("/") + 1) + new_slug if owner_repo.contains("/") else new_slug
	var new_clone: String = "%s/%s.git" % [base, new_full]
	if parsed is Dictionary:
		var pd: Dictionary = parsed as Dictionary
		new_full = str(pd.get("full_name", pd.get("path_with_namespace", new_full)))
		new_clone = str(pd.get("clone_url", pd.get("http_url_to_repo", new_clone)))

	var out_lines: Array[String] = ["✓ Репозиторий переименован: %s → %s" % [owner_repo, new_full]]
	if not project_dir.is_empty():
		var pcfg: Dictionary = get_project_config(project_dir)
		pcfg["github_repo"] = new_full
		pcfg["remote_url"] = new_clone
		set_project_config(project_dir, pcfg)
		if is_desktop_supported():
			var sr: Dictionary = await _run_git_async(tree, project_dir, ["remote", "set-url", "origin", new_clone], false, 15.0)
			if bool(sr.get("ok", false)):
				out_lines.append("✓ Обновлён локальный remote origin → " + new_clone)
	return {"ok": true, "text": "\n".join(out_lines)}


func _tool_ci_status(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	var prov: String = get_active_provider()
	if prov == PROVIDER_GENERIC:
		return {"ok": false, "error": "Статус CI недоступен в режиме «Только Git»."}
	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, str(args.get("repo", "")))
	if owner_repo.is_empty():
		return {"ok": false, "error": "Не удалось определить репозиторий (owner/repo). Создайте/привяжите репозиторий или передайте параметр repo."}

	if prov == PROVIDER_GITLAB:
		return await _tool_gitlab_ci_status(tree, owner_repo, args)
	if prov == PROVIDER_GITEA:
		return await _tool_gitea_ci_status(tree, owner_repo, args)
	return await _tool_github_actions_status(tree, owner_repo, args)


func _tool_github_actions_status(tree: SceneTree, owner_repo: String, args: Dictionary) -> Dictionary:
	var specific_run_id: int = int(args.get("run_id", 0))
	var limit: int = clampi(int(args.get("limit", 5)), 1, 15)
	var send_auth: bool = not get_provider_token(PROVIDER_GITHUB).is_empty()
	var lines: Array[String] = ["GitHub Actions (%s):" % owner_repo]

	if specific_run_id <= 0:
		var url_runs: String = "https://api.github.com/repos/%s/actions/runs?per_page=%d" % [owner_repo, limit]
		var res: Dictionary = await _http_request_async(tree, url_runs, HTTPClient.METHOD_GET, "", send_auth)
		if not bool(res.get("ok", false)):
			return {"ok": false, "error": "Ошибка получения workflow runs: " + str(res.get("error", ""))}
		var parsed: Variant = JSON.parse_string(str(res.get("body", "")))
		if not (parsed is Dictionary):
			return {"ok": false, "error": "Некорректный JSON-ответ от GitHub Actions."}
		var parsed_d: Dictionary = parsed as Dictionary
		var runs_var: Variant = parsed_d.get("workflow_runs", [])
		var runs: Array = runs_var if runs_var is Array else []
		if runs.is_empty():
			return {"ok": true, "text": "В репозитории %s пока нет запусков GitHub Actions." % owner_repo}
		for run_v in runs:
			if not (run_v is Dictionary):
				continue
			var run: Dictionary = run_v as Dictionary
			var rid: int = int(run.get("id", 0))
			var name: String = str(run.get("name", "workflow"))
			var st: String = str(run.get("status", "?"))
			var concl: String = str(run.get("conclusion", ""))
			var br: String = str(run.get("head_branch", ""))
			var sha: String = str(run.get("head_sha", "")).substr(0, 7)
			var title: String = str(run.get("display_title", ""))
			lines.append("- run_id=%d | %s | status=%s | conclusion=%s | branch=%s (%s) | %s" % [rid, name, st, concl if not concl.is_empty() else "-", br, sha, title])
		if runs.size() > 0 and runs[0] is Dictionary:
			specific_run_id = int((runs[0] as Dictionary).get("id", 0))

	if specific_run_id > 0:
		var url_jobs: String = "https://api.github.com/repos/%s/actions/runs/%d/jobs" % [owner_repo, specific_run_id]
		var jres: Dictionary = await _http_request_async(tree, url_jobs, HTTPClient.METHOD_GET, "", send_auth)
		if bool(jres.get("ok", false)):
			var jparsed: Variant = JSON.parse_string(str(jres.get("body", "")))
			if jparsed is Dictionary:
				var jobs_var: Variant = (jparsed as Dictionary).get("jobs", [])
				var jobs: Array = jobs_var if jobs_var is Array else []
				if not jobs.is_empty():
					lines.append("")
					lines.append("Jobs для run_id=%d:" % specific_run_id)
					for jv in jobs:
						if not (jv is Dictionary):
							continue
						var job: Dictionary = jv as Dictionary
						var jid: int = int(job.get("id", 0))
						var jname: String = str(job.get("name", "job"))
						var jst: String = str(job.get("status", "?"))
						var jconcl: String = str(job.get("conclusion", ""))
						lines.append("  • job_id=%d | %s | status=%s | conclusion=%s" % [jid, jname, jst, jconcl if not jconcl.is_empty() else "-"])
						var steps_var: Variant = job.get("steps", [])
						if steps_var is Array:
							for sv in (steps_var as Array):
								if sv is Dictionary and str((sv as Dictionary).get("conclusion", "")) == "failure":
									lines.append("      ✗ упавший шаг: %s" % str((sv as Dictionary).get("name", "")))

	return {"ok": true, "text": "\n".join(lines)}


func _tool_gitlab_ci_status(tree: SceneTree, owner_repo: String, args: Dictionary) -> Dictionary:
	var base: String = get_provider_base_url(PROVIDER_GITLAB)
	var enc_repo: String = owner_repo.uri_encode()
	var pid: int = int(args.get("run_id", 0))
	var limit: int = clampi(int(args.get("limit", 5)), 1, 15)
	var send_auth: bool = not get_provider_token(PROVIDER_GITLAB).is_empty()
	var lines: Array[String] = ["GitLab CI (%s):" % owner_repo]

	if pid <= 0:
		var purl: String = "%s/api/v4/projects/%s/pipelines?per_page=%d" % [base, enc_repo, limit]
		var res: Dictionary = await _http_request_async(tree, purl, HTTPClient.METHOD_GET, "", send_auth)
		if not bool(res.get("ok", false)):
			return {"ok": false, "error": "Ошибка получения GitLab pipelines: " + str(res.get("error", ""))}
		var parsed: Variant = JSON.parse_string(str(res.get("body", "")))
		if not (parsed is Array):
			return {"ok": false, "error": "Некорректный JSON-ответ от GitLab CI."}
		var pipes: Array = parsed as Array
		if pipes.is_empty():
			return {"ok": true, "text": "В проекте %s пока нет пайплайнов GitLab CI." % owner_repo}
		for pv in pipes:
			if not (pv is Dictionary):
				continue
			var p: Dictionary = pv as Dictionary
			lines.append("- run_id=%d | status=%s | ref=%s | sha=%s" % [int(p.get("id", 0)), str(p.get("status", "?")), str(p.get("ref", "")), str(p.get("sha", "")).substr(0, 7)])
		if pipes.size() > 0 and pipes[0] is Dictionary:
			pid = int((pipes[0] as Dictionary).get("id", 0))

	if pid > 0:
		var jurl: String = "%s/api/v4/projects/%s/pipelines/%d/jobs" % [base, enc_repo, pid]
		var jres: Dictionary = await _http_request_async(tree, jurl, HTTPClient.METHOD_GET, "", send_auth)
		if bool(jres.get("ok", false)):
			var jp: Variant = JSON.parse_string(str(jres.get("body", "")))
			if jp is Array and not (jp as Array).is_empty():
				lines.append("")
				lines.append("Jobs для pipeline_id=%d:" % pid)
				for jv in (jp as Array):
					if jv is Dictionary:
						var jd: Dictionary = jv as Dictionary
						lines.append("  • job_id=%d | %s (%s) | status=%s" % [int(jd.get("id", 0)), str(jd.get("name", "job")), str(jd.get("stage", "")), str(jd.get("status", "?"))])

	return {"ok": true, "text": "\n".join(lines)}


func _tool_gitea_ci_status(tree: SceneTree, owner_repo: String, args: Dictionary) -> Dictionary:
	var base: String = get_provider_base_url(PROVIDER_GITEA)
	if base.is_empty():
		return {"ok": false, "error": "Укажите URL сервера Gitea / Forgejo в настройках."}
	var limit: int = clampi(int(args.get("limit", 5)), 1, 15)
	var send_auth: bool = not get_provider_token(PROVIDER_GITEA).is_empty()
	var url_tasks: String = "%s/api/v1/repos/%s/actions/tasks?limit=%d" % [base, owner_repo, limit]
	var res: Dictionary = await _http_request_async(tree, url_tasks, HTTPClient.METHOD_GET, "", send_auth)
	if bool(res.get("ok", false)):
		var parsed: Variant = JSON.parse_string(str(res.get("body", "")))
		if parsed is Dictionary:
			var runs_v: Variant = (parsed as Dictionary).get("workflow_runs", [])
			if runs_v is Array and not (runs_v as Array).is_empty():
				var lines: Array[String] = ["Gitea Actions (%s):" % owner_repo]
				for rv in (runs_v as Array):
					if rv is Dictionary:
						var rd: Dictionary = rv as Dictionary
						lines.append("- run_id=%d | %s | status=%s | branch=%s | %s" % [int(rd.get("id", 0)), str(rd.get("name", "workflow")), str(rd.get("status", "?")), str(rd.get("head_branch", "")), str(rd.get("display_title", ""))])
				return {"ok": true, "text": "\n".join(lines)}
	# Fallback to commit combined status on default branch
	var branch: String = str(args.get("branch", "main")).strip_edges()
	var st_url: String = "%s/api/v1/repos/%s/commits/%s/status" % [base, owner_repo, branch.uri_encode()]
	var sres: Dictionary = await _http_request_async(tree, st_url, HTTPClient.METHOD_GET, "", send_auth)
	if not bool(sres.get("ok", false)):
		return {"ok": false, "error": "Ошибка получения статуса Gitea CI: " + str(sres.get("error", ""))}
	var sp: Variant = JSON.parse_string(str(sres.get("body", "")))
	if not (sp is Dictionary):
		return {"ok": true, "text": "Нет данных CI в Gitea для %s (%s)." % [owner_repo, branch]}
	var sd: Dictionary = sp as Dictionary
	var slines: Array[String] = ["Gitea Commit Status (%s @ %s): state=%s" % [owner_repo, branch, str(sd.get("state", "pending"))]]
	var statuses_v: Variant = sd.get("statuses", [])
	if statuses_v is Array:
		for stv in (statuses_v as Array):
			if stv is Dictionary:
				var std: Dictionary = stv as Dictionary
				slines.append("  • %s: %s — %s" % [str(std.get("context", "ci")), str(std.get("status", "?")), str(std.get("description", ""))])
	return {"ok": true, "text": "\n".join(slines)}


func _tool_ci_wait(tree: SceneTree, project_dir: String, args: Dictionary, status_cb: Callable = Callable(), is_canceled_cb: Callable = Callable()) -> Dictionary:
	var prov: String = get_active_provider()
	if prov == PROVIDER_GENERIC:
		return {"ok": false, "error": "Ожидание CI недоступно в режиме «Только Git»."}
	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, str(args.get("repo", "")))
	if owner_repo.is_empty():
		return {"ok": false, "error": "Не удалось определить репозиторий (owner/repo)."}
	if prov == PROVIDER_GITLAB:
		return await _tool_gitlab_ci_wait(tree, project_dir, owner_repo, args, status_cb, is_canceled_cb)
	if prov == PROVIDER_GITEA:
		return await _tool_gitea_ci_wait(tree, owner_repo, args, status_cb, is_canceled_cb)
	return await _tool_github_actions_wait(tree, project_dir, owner_repo, args, status_cb, is_canceled_cb)


func _tool_github_actions_wait(tree: SceneTree, project_dir: String, owner_repo: String, args: Dictionary, status_cb: Callable = Callable(), is_canceled_cb: Callable = Callable()) -> Dictionary:
	var target_run_id: int = int(args.get("run_id", 0))
	var branch_filter: String = str(args.get("branch", "")).strip_edges()
	var timeout_sec: float = clampf(float(args.get("timeout_sec", 300)), 15.0, 900.0)
	var poll_sec: float = clampf(float(args.get("poll_interval_sec", 12)), 5.0, 30.0)
	var tail_lines: int = clampi(int(args.get("tail_lines", 160)), 30, 400)
	var send_auth: bool = not get_provider_token(PROVIDER_GITHUB).is_empty()

	var start_ms: int = Time.get_ticks_msec()
	var last_run: Dictionary = {}
	var initial_wait_done: bool = false
	var consecutive_errors: int = 0

	if target_run_id <= 0:
		var t_init: SceneTreeTimer = tree.create_timer(4.0)
		await t_init.timeout

	while true:
		if is_canceled_cb.is_valid() and bool(is_canceled_cb.call()):
			return {"ok": false, "error": "Ожидание сборки GitHub Actions отменено пользователем."}

		var elapsed_s: float = float(Time.get_ticks_msec() - start_ms) / 1000.0
		var url: String = ""
		if target_run_id > 0:
			url = "https://api.github.com/repos/%s/actions/runs/%d" % [owner_repo, target_run_id]
		else:
			url = "https://api.github.com/repos/%s/actions/runs?per_page=5" % owner_repo
			if not branch_filter.is_empty():
				url += "&branch=" + branch_filter.uri_encode()

		var res: Dictionary = await _http_request_async(tree, url, HTTPClient.METHOD_GET, "", send_auth)
		if not bool(res.get("ok", false)):
			consecutive_errors += 1
			if consecutive_errors < 4 and elapsed_s < timeout_sec:
				if status_cb.is_valid():
					status_cb.call("⚠ Сетевой сбой опроса GitHub Actions (попытка %d/3), повторяю..." % consecutive_errors)
				await tree.create_timer(4.0).timeout
				continue
			return {"ok": false, "error": "Ошибка опроса GitHub Actions: " + str(res.get("error", ""))}
		consecutive_errors = 0

		var parsed: Variant = JSON.parse_string(str(res.get("body", "")))
		if not (parsed is Dictionary):
			return {"ok": false, "error": "Некорректный JSON от GitHub Actions."}
		var pd: Dictionary = parsed as Dictionary

		var run_d: Dictionary = {}
		if target_run_id > 0:
			run_d = pd
		else:
			var runs_v: Variant = pd.get("workflow_runs", [])
			var runs_arr: Array = runs_v if runs_v is Array else []
			if not runs_arr.is_empty() and runs_arr[0] is Dictionary:
				run_d = runs_arr[0] as Dictionary
				target_run_id = int(run_d.get("id", 0))

		if run_d.is_empty():
			if elapsed_s < 30.0 and not initial_wait_done:
				if status_cb.is_valid():
					status_cb.call("⏳ Жду запуск GitHub Actions (%ds)..." % int(elapsed_s))
				await tree.create_timer(5.0).timeout
				continue
			return {"ok": true, "text": "Запусков GitHub Actions в %s не найдено (возможно, в репозитории ещё нет workflow в .github/workflows/)." % owner_repo}

		initial_wait_done = true
		last_run = run_d
		var r_status: String = str(run_d.get("status", ""))
		var r_concl: String = str(run_d.get("conclusion", ""))
		var r_name: String = str(run_d.get("name", "workflow"))
		var r_id: int = int(run_d.get("id", target_run_id))

		if r_status == "completed":
			var out_lines: Array[String] = [
				"GitHub Actions завершён (%s): %s | run_id=%d | conclusion=%s (за %d сек)" % [owner_repo, r_name, r_id, r_concl, int(elapsed_s)],
			]
			var jurl: String = "https://api.github.com/repos/%s/actions/runs/%d/jobs" % [owner_repo, r_id]
			var jres: Dictionary = await _http_request_async(tree, jurl, HTTPClient.METHOD_GET, "", send_auth)
			var failed_job_ids: Array[int] = []
			if bool(jres.get("ok", false)):
				var jp: Variant = JSON.parse_string(str(jres.get("body", "")))
				if jp is Dictionary:
					var jobs_v: Variant = (jp as Dictionary).get("jobs", [])
					if jobs_v is Array:
						for jv in (jobs_v as Array):
							if not (jv is Dictionary):
								continue
							var jd: Dictionary = jv as Dictionary
							var jid: int = int(jd.get("id", 0))
							var jname: String = str(jd.get("name", "job"))
							var jconcl: String = str(jd.get("conclusion", ""))
							out_lines.append("  • job_id=%d | %s | conclusion=%s" % [jid, jname, jconcl])
							if jconcl == "failure" and jid > 0:
								failed_job_ids.append(jid)
			if r_concl != "success" and not failed_job_ids.is_empty():
				var log_res: Dictionary = await _tool_ci_logs(tree, project_dir, {
					"repo": owner_repo,
					"job_id": failed_job_ids[0],
					"tail_lines": tail_lines,
				})
				if bool(log_res.get("ok", false)):
					out_lines.append("")
					out_lines.append(str(log_res.get("text", "")))
			return {"ok": true, "text": "\n".join(out_lines)}

		if elapsed_s >= timeout_sec:
			return {
				"ok": true,
				"text": "Таймаут ожидания (%d сек): run_id=%d (%s) всё ещё в статусе %s. Вызовите github_actions_wait повторно с run_id=%d, чтобы дождаться окончания." % [int(timeout_sec), r_id, r_name, r_status, r_id],
			}

		if status_cb.is_valid():
			status_cb.call("⏳ Жду GitHub Actions (%s · %s · %d/%ds)..." % [r_name, r_status, int(elapsed_s), int(timeout_sec)])

		var sleep_left: float = poll_sec
		while sleep_left > 0.0:
			if is_canceled_cb.is_valid() and bool(is_canceled_cb.call()):
				return {"ok": false, "error": "Ожидание сборки GitHub Actions отменено пользователем."}
			var step_t: float = minf(1.0, sleep_left)
			await tree.create_timer(step_t).timeout
			sleep_left -= step_t

	return {"ok": true, "text": "Ожидание завершено: " + str(last_run.get("status", "unknown"))}


func _tool_gitlab_ci_wait(tree: SceneTree, project_dir: String, owner_repo: String, args: Dictionary, status_cb: Callable = Callable(), is_canceled_cb: Callable = Callable()) -> Dictionary:
	var base: String = get_provider_base_url(PROVIDER_GITLAB)
	var enc_repo: String = owner_repo.uri_encode()
	var pid: int = int(args.get("run_id", 0))
	var timeout_sec: float = clampf(float(args.get("timeout_sec", 300)), 15.0, 900.0)
	var poll_sec: float = clampf(float(args.get("poll_interval_sec", 12)), 5.0, 30.0)
	var tail_lines: int = clampi(int(args.get("tail_lines", 160)), 30, 400)
	var send_auth: bool = not get_provider_token(PROVIDER_GITLAB).is_empty()
	var start_ms: int = Time.get_ticks_msec()
	var consecutive_errors: int = 0

	if pid <= 0:
		await tree.create_timer(4.0).timeout

	while true:
		if is_canceled_cb.is_valid() and bool(is_canceled_cb.call()):
			return {"ok": false, "error": "Ожидание GitLab CI отменено пользователем."}
		var elapsed_s: float = float(Time.get_ticks_msec() - start_ms) / 1000.0
		var url: String = ("%s/api/v4/projects/%s/pipelines/%d" % [base, enc_repo, pid]) if pid > 0 else ("%s/api/v4/projects/%s/pipelines?per_page=3" % [base, enc_repo])
		var res: Dictionary = await _http_request_async(tree, url, HTTPClient.METHOD_GET, "", send_auth)
		if not bool(res.get("ok", false)):
			consecutive_errors += 1
			if consecutive_errors < 4 and elapsed_s < timeout_sec:
				await tree.create_timer(4.0).timeout
				continue
			return {"ok": false, "error": "Ошибка опроса GitLab CI: " + str(res.get("error", ""))}
		consecutive_errors = 0

		var parsed: Variant = JSON.parse_string(str(res.get("body", "")))
		var pipe_d: Dictionary = {}
		if pid > 0 and parsed is Dictionary:
			pipe_d = parsed as Dictionary
		elif parsed is Array and not (parsed as Array).is_empty() and (parsed as Array)[0] is Dictionary:
			pipe_d = (parsed as Array)[0] as Dictionary
			pid = int(pipe_d.get("id", 0))

		if pipe_d.is_empty():
			if elapsed_s < 30.0:
				await tree.create_timer(5.0).timeout
				continue
			return {"ok": true, "text": "Пайплайнов GitLab CI в %s не найдено." % owner_repo}

		var st: String = str(pipe_d.get("status", ""))
		if st in ["success", "failed", "canceled", "skipped", "manual"]:
			var out_lines: Array[String] = ["GitLab CI завершён (%s): pipeline_id=%d | status=%s (за %d сек)" % [owner_repo, pid, st, int(elapsed_s)]]
			var jurl: String = "%s/api/v4/projects/%s/pipelines/%d/jobs" % [base, enc_repo, pid]
			var jres: Dictionary = await _http_request_async(tree, jurl, HTTPClient.METHOD_GET, "", send_auth)
			var failed_jid: int = 0
			if bool(jres.get("ok", false)):
				var jp: Variant = JSON.parse_string(str(jres.get("body", "")))
				if jp is Array:
					for jv in (jp as Array):
						if jv is Dictionary:
							var jd: Dictionary = jv as Dictionary
							var jid: int = int(jd.get("id", 0))
							var jst: String = str(jd.get("status", ""))
							out_lines.append("  • job_id=%d | %s | status=%s" % [jid, str(jd.get("name", "job")), jst])
							if jst == "failed" and failed_jid == 0:
								failed_jid = jid
			if st != "success" and failed_jid > 0:
				var lres: Dictionary = await _tool_ci_logs(tree, project_dir, {"repo": owner_repo, "job_id": failed_jid, "tail_lines": tail_lines})
				if bool(lres.get("ok", false)):
					out_lines.append("")
					out_lines.append(str(lres.get("text", "")))
			return {"ok": true, "text": "\n".join(out_lines)}

		if elapsed_s >= timeout_sec:
			return {"ok": true, "text": "Таймаут ожидания GitLab CI (%d сек): pipeline_id=%d всё ещё %s." % [int(timeout_sec), pid, st]}

		if status_cb.is_valid():
			status_cb.call("⏳ Жду GitLab CI (pipeline #%d · %s · %d/%ds)..." % [pid, st, int(elapsed_s), int(timeout_sec)])

		var sleep_left: float = poll_sec
		while sleep_left > 0.0:
			if is_canceled_cb.is_valid() and bool(is_canceled_cb.call()):
				return {"ok": false, "error": "Ожидание GitLab CI отменено пользователем."}
			var step_t: float = minf(1.0, sleep_left)
			await tree.create_timer(step_t).timeout
			sleep_left -= step_t

	return {"ok": true, "text": "Ожидание GitLab CI завершено."}


func _tool_gitea_ci_wait(tree: SceneTree, owner_repo: String, args: Dictionary, status_cb: Callable = Callable(), is_canceled_cb: Callable = Callable()) -> Dictionary:
	var timeout_sec: float = clampf(float(args.get("timeout_sec", 240)), 15.0, 900.0)
	var poll_sec: float = clampf(float(args.get("poll_interval_sec", 12)), 5.0, 30.0)
	var start_ms: int = Time.get_ticks_msec()
	await tree.create_timer(4.0).timeout
	while true:
		if is_canceled_cb.is_valid() and bool(is_canceled_cb.call()):
			return {"ok": false, "error": "Ожидание Gitea CI отменено пользователем."}
		var elapsed_s: float = float(Time.get_ticks_msec() - start_ms) / 1000.0
		var st_res: Dictionary = await _tool_gitea_ci_status(tree, owner_repo, args)
		if bool(st_res.get("ok", false)):
			var txt: String = str(st_res.get("text", ""))
			var low: String = txt.to_lower()
			if low.contains("status=success") or low.contains("status=failure") or low.contains("status=cancelled") or low.contains("state=success") or low.contains("state=failure") or low.contains("state=error"):
				return st_res
		if elapsed_s >= timeout_sec:
			return st_res
		if status_cb.is_valid():
			status_cb.call("⏳ Жду Gitea CI (%d/%ds)..." % [int(elapsed_s), int(timeout_sec)])
		var sleep_left: float = poll_sec
		while sleep_left > 0.0:
			if is_canceled_cb.is_valid() and bool(is_canceled_cb.call()):
				return {"ok": false, "error": "Ожидание Gitea CI отменено пользователем."}
			var step_t: float = minf(1.0, sleep_left)
			await tree.create_timer(step_t).timeout
			sleep_left -= step_t
	return {"ok": true, "text": "Ожидание Gitea CI завершено."}


func _tool_ci_logs(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	var prov: String = get_active_provider()
	if prov == PROVIDER_GENERIC:
		return {"ok": false, "error": "Логи CI недоступны в режиме «Только Git»."}
	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, str(args.get("repo", "")))
	if owner_repo.is_empty():
		return {"ok": false, "error": "Не удалось определить репозиторий (owner/repo)."}
	var job_id: int = int(args.get("job_id", 0))
	if job_id <= 0:
		return {"ok": false, "error": "Укажите job_id (его можно получить через github_actions_status / ci_status)."}
	var tail_lines: int = clampi(int(args.get("tail_lines", 180)), 20, 600)

	var raw_log: String = ""
	if prov == PROVIDER_GITLAB:
		var base: String = get_provider_base_url(PROVIDER_GITLAB)
		var url_gl: String = "%s/api/v4/projects/%s/jobs/%d/trace" % [base, owner_repo.uri_encode(), job_id]
		var gl_res: Dictionary = await _http_request_async(tree, url_gl, HTTPClient.METHOD_GET, "", not get_provider_token(PROVIDER_GITLAB).is_empty())
		if not bool(gl_res.get("ok", false)):
			return {"ok": false, "error": "Не удалось получить лог GitLab job_id=%d: %s" % [job_id, str(gl_res.get("error", ""))]}
		raw_log = str(gl_res.get("body", ""))
	elif prov == PROVIDER_GITEA:
		return {"ok": false, "error": "Gitea REST API не предоставляет скачивание сырых логов job_id напрямую — откройте сборку в веб-интерфейсе Gitea."}
	else:
		var url: String = "https://api.github.com/repos/%s/actions/jobs/%d/logs" % [owner_repo, job_id]
		# CRITICAL: Do NOT auto-follow 302 with Authorization header (Azure Blob SAS rejects Bearer header with HTTP 400).
		var first_res: Dictionary = await _http_request_async(tree, url, HTTPClient.METHOD_GET, "", not get_provider_token(PROVIDER_GITHUB).is_empty(), 0)
		var status: int = int(first_res.get("status", 0))
		if status in [301, 302, 303, 307, 308]:
			var hdrs_var: Variant = first_res.get("headers", PackedStringArray())
			var hdrs_arr: PackedStringArray = hdrs_var if hdrs_var is PackedStringArray else PackedStringArray()
			var location: String = _find_header_value(hdrs_arr, "location")
			if location.is_empty():
				return {"ok": false, "error": "GitHub вернул редирект %d без заголовка Location." % status}
			var second_res: Dictionary = await _http_request_async(tree, location, HTTPClient.METHOD_GET, "", false, 3)
			if not bool(second_res.get("ok", false)):
				return {"ok": false, "error": "Ошибка загрузки лога по редиректу: " + str(second_res.get("error", ""))}
			raw_log = str(second_res.get("body", ""))
		elif bool(first_res.get("ok", false)):
			raw_log = str(first_res.get("body", ""))
		else:
			return {"ok": false, "error": "Не удалось получить лог job_id=%d: %s" % [job_id, str(first_res.get("error", ""))]}

	var all_lines: PackedStringArray = raw_log.split("\n")
	var start_idx: int = maxi(0, all_lines.size() - tail_lines)
	var slice: Array[String] = []
	for i in range(start_idx, all_lines.size()):
		slice.append(all_lines[i])
	var result_text: String = "\n".join(slice).strip_edges()
	if result_text.length() > MAX_OUTPUT_CHARS:
		result_text = result_text.substr(result_text.length() - MAX_OUTPUT_CHARS)
	var header_line: String = "Лог CI (%s, repo=%s, job_id=%d, показано последних %d из %d строк):\n" % [get_provider_label(prov), owner_repo, job_id, slice.size(), all_lines.size()]
	return {"ok": true, "text": header_line + result_text}


func _tool_project_run_command(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if not allow_local_commands and not bool(args.get("_user_approved", false)):
		return {"ok": false, "error": "Локальные команды сборки отключены в настройках и не были подтверждены пользователем."}
	if not is_desktop_supported():
		return {"ok": false, "error": "Локальные команды поддерживаются только на Desktop."}
	if project_dir.is_empty() or not DirAccess.dir_exists_absolute(project_dir):
		return {"ok": false, "error": "Не открыта папка проекта."}
	var cmd: String = str(args.get("command", args.get("cmd", ""))).strip_edges()
	if cmd.is_empty():
		return {"ok": false, "error": "Укажите команду в параметре command."}
	var timeout_sec: float = clampf(float(args.get("timeout_sec", 60)), 5.0, 300.0)

	var exe: String = ""
	var shell_args: PackedStringArray = PackedStringArray()
	if OS.get_name() == "Windows":
		exe = "powershell.exe"
		var escaped_dir: String = project_dir.replace("'", "''")
		var script_body: String = "[Console]::OutputEncoding = [System.Text.Encoding]::UTF8; Set-Location -LiteralPath '%s'; %s" % [escaped_dir, cmd]
		shell_args = PackedStringArray(["-NoLogo", "-NoProfile", "-NonInteractive", "-Command", script_body])
	else:
		exe = "/bin/bash"
		var escaped_u: String = project_dir.replace("'", "'\\''")
		shell_args = PackedStringArray(["-lc", "cd '%s' && %s" % [escaped_u, cmd]])

	var state: Dictionary = {"done": false, "exit_code": -1, "output": ""}
	var thread: Thread = Thread.new()
	var err: int = thread.start(func() -> void:
		var out_arr: Array = []
		var code: int = OS.execute(exe, shell_args, out_arr, true, false)
		var joined: String = ""
		for item in out_arr:
			joined += str(item)
		state["exit_code"] = code
		state["output"] = joined
		state["done"] = true
	)
	if err != OK:
		return {"ok": false, "error": "Не удалось запустить поток команды (код %d)." % err}

	var start_ms: int = Time.get_ticks_msec()
	var timed_out: bool = false
	while not bool(state["done"]):
		await tree.process_frame
		if float(Time.get_ticks_msec() - start_ms) / 1000.0 >= timeout_sec:
			timed_out = true
			break
	if not timed_out:
		thread.wait_to_finish()
	else:
		if bool(state["done"]):
			thread.wait_to_finish()
		return {"ok": false, "error": "Таймаут выполнения локальной команды (%d сек)." % int(timeout_sec)}

	var clean_out: String = _redact_secrets(_repair_windows_cp1251_mojibake(str(state["output"]))).strip_edges()
	if clean_out.length() > 12000:
		clean_out = clean_out.substr(clean_out.length() - 12000)
	var ec: int = int(state["exit_code"])
	var summary: String = "Exit code: %d\n%s" % [ec, clean_out if not clean_out.is_empty() else "(пустой вывод)"]
	return {"ok": ec == 0, "text": summary, "error": "" if ec == 0 else summary}


func _http_download_bytes_async(tree: SceneTree, url: String, send_auth: bool = true, max_redirects: int = 5, prov_override: String = "") -> Dictionary:
	if tree == null or tree.root == null:
		return {"ok": false, "status": 0, "bytes": PackedByteArray(), "error": "SceneTree недоступен."}
	var prov: String = prov_override if not prov_override.is_empty() else get_active_provider()
	var current_url: String = url
	var use_auth: bool = send_auth
	var last_headers: PackedStringArray = PackedStringArray()
	for _hop in range(max_redirects + 1):
		var req_headers: PackedStringArray = _provider_api_headers(prov, use_auth, false)
		last_headers = req_headers
		var http: HTTPRequest = HTTPRequest.new()
		http.timeout = 45.0
		http.max_redirects = 0
		http.use_threads = false
		http.set_tls_options(TLSOptions.client())
		tree.root.add_child(http)
		var err: int = http.request(current_url, req_headers, HTTPClient.METHOD_GET)
		if err != OK:
			http.queue_free()
			break
		var res: Array = await http.request_completed
		http.queue_free()
		var r_code: int = int(res[0])
		var status: int = int(res[1])
		var resp_h: PackedStringArray = res[2] if res[2] is PackedStringArray else PackedByteArray()
		var raw_b: PackedByteArray = res[3] if res[3] is PackedByteArray else PackedByteArray()
		if r_code != HTTPRequest.RESULT_SUCCESS:
			break
		if status in [301, 302, 303, 307, 308]:
			var loc: String = _find_header_value(resp_h, "Location")
			if loc.is_empty():
				return {"ok": false, "status": status, "bytes": PackedByteArray(), "error": "Пустой редирект Location."}
			current_url = loc
			use_auth = false # Never leak PAT/Bearer token to Azure Blob / S3 signed artifact URLs
			continue
		if status >= 200 and status < 300:
			return {"ok": true, "status": status, "bytes": raw_b, "error": ""}
		return {"ok": false, "status": status, "bytes": raw_b, "error": "HTTP %d при скачивании артефакта." % status}

	# Desktop curl fallback (handles TLS result=5 and signed 302 redirects cleanly)
	if is_desktop_supported():
		_temp_seq += 1
		var uid: String = "%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec(), _temp_seq]
		var tmp_dir: String = OS.get_user_data_dir()
		var cfg_p: String = tmp_dir.path_join("_mwai_dl_cfg_%s.txt" % uid)
		var out_p: String = tmp_dir.path_join("_mwai_dl_bin_%s.zip" % uid)
		var cfg_l: PackedStringArray = PackedStringArray([
			"url = \"%s\"" % _curl_escape_cfg_val(current_url),
			"request = \"GET\"",
		])
		for h in last_headers:
			var hs: String = str(h).strip_edges()
			if not hs.is_empty():
				cfg_l.append("header = \"%s\"" % _curl_escape_cfg_val(hs))
		var cf: FileAccess = FileAccess.open(cfg_p, FileAccess.WRITE)
		if cf != null:
			cf.store_string("\n".join(cfg_l) + "\n")
			cf.close()
			var curl_exe: String = "curl.exe" if OS.get_name() == "Windows" else "curl"
			var c_args: PackedStringArray = PackedStringArray(["-sS", "-f", "-L", "--max-time", "45", "-o", out_p, "-K", cfg_p])
			var st: Dictionary = {"done": false, "ec": -1}
			var th: Thread = Thread.new()
			if th.start(func() -> void:
				var out_a: Array = []
				st["ec"] = OS.execute(curl_exe, c_args, out_a, true, false)
				st["done"] = true
			) == OK:
				var t0: int = Time.get_ticks_msec()
				while not bool(st["done"]):
					await tree.process_frame
					if Time.get_ticks_msec() - t0 > 48000:
						break
				if bool(st["done"]):
					th.wait_to_finish()
			DirAccess.remove_absolute(cfg_p)
			var dl_bytes: PackedByteArray = FileAccess.get_file_as_bytes(out_p) if FileAccess.file_exists(out_p) else PackedByteArray()
			if FileAccess.file_exists(out_p):
				DirAccess.remove_absolute(out_p)
			if int(st.get("ec", -1)) == 0 and not dl_bytes.is_empty():
				return {"ok": true, "status": 200, "bytes": dl_bytes, "error": ""}
	return {"ok": false, "status": 0, "bytes": PackedByteArray(), "error": "Не удалось скачать бинарный артефакт CI."}


func _tool_ci_fetch_artifact_images(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	var prov: String = get_active_provider()
	if prov == PROVIDER_GENERIC:
		return {"ok": false, "error": "Провайдер «Только Git» не поддерживает загрузку CI-артефактов."}
	if prov == PROVIDER_GITEA:
		return {"ok": false, "error": "Загрузка бинарных артефактов CI пока поддерживается для GitHub Actions и GitLab CI."}
	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, str(args.get("repo", "")))
	if owner_repo.is_empty():
		return {"ok": false, "error": "Не удалось определить owner/repo для загрузки CI-артефактов."}
	var want_name: String = str(args.get("artifact_name", args.get("name", ""))).strip_edges().to_lower()
	var run_id: int = int(args.get("run_id", args.get("pipeline_id", 0)))
	var max_imgs: int = clampi(int(args.get("max_images", 4)), 1, 8)

	var zip_bytes: PackedByteArray = PackedByteArray()
	var chosen_art_name: String = ""
	var available_names: Array[String] = []

	if prov == PROVIDER_GITHUB:
		if run_id <= 0:
			var runs_r: Dictionary = await _http_request_async(tree, "https://api.github.com/repos/%s/actions/runs?per_page=5" % owner_repo)
			if not bool(runs_r.get("ok", false)):
				return {"ok": false, "error": "Ошибка получения списка прогонов GitHub Actions: " + str(runs_r.get("error", ""))}
			var rp: Variant = JSON.parse_string(str(runs_r.get("body", "")))
			if rp is Dictionary:
				var wr_v: Variant = (rp as Dictionary).get("workflow_runs", [])
				if wr_v is Array and not (wr_v as Array).is_empty() and (wr_v as Array)[0] is Dictionary:
					run_id = int(((wr_v as Array)[0] as Dictionary).get("id", 0))
		if run_id <= 0:
			return {"ok": false, "error": "Не найден запуск GitHub Actions (workflow run) для %s." % owner_repo}
		var arts_r: Dictionary = await _http_request_async(tree, "https://api.github.com/repos/%s/actions/runs/%d/artifacts?per_page=30" % [owner_repo, run_id])
		if not bool(arts_r.get("ok", false)):
			return {"ok": false, "error": "Ошибка получения списка артефактов run #%d: %s" % [run_id, str(arts_r.get("error", ""))]}
		var ap: Variant = JSON.parse_string(str(arts_r.get("body", "")))
		var arts_arr: Array = []
		if ap is Dictionary and (ap as Dictionary).get("artifacts", []) is Array:
			arts_arr = (ap as Dictionary)["artifacts"] as Array
		if arts_arr.is_empty():
			return {"ok": false, "error": "У запуска #%d нет артефактов. Добавьте шаг actions/upload-artifact со скриншотами PNG в workflow." % run_id}
		var chosen_art: Dictionary = {}
		var fallback_art: Dictionary = {}
		for a_var in arts_arr:
			if not (a_var is Dictionary):
				continue
			var ad: Dictionary = a_var as Dictionary
			if bool(ad.get("expired", false)):
				continue
			var an: String = str(ad.get("name", ""))
			available_names.append("%s (%d KB)" % [an, int(int(ad.get("size_in_bytes", 0)) / 1024)])
			var an_low: String = an.to_lower()
			if fallback_art.is_empty():
				fallback_art = ad
			if not want_name.is_empty():
				if want_name in an_low:
					chosen_art = ad
					break
			elif chosen_art.is_empty() and ("screenshot" in an_low or "visual" in an_low or "preview" in an_low or "image" in an_low or "ui" in an_low or "render" in an_low):
				chosen_art = ad
		if chosen_art.is_empty():
			chosen_art = fallback_art
		if chosen_art.is_empty():
			return {"ok": false, "error": "Все артефакты запуска #%d просрочены или недоступны." % run_id}
		chosen_art_name = str(chosen_art.get("name", "artifact"))
		var dl_url: String = str(chosen_art.get("archive_download_url", ""))
		if dl_url.is_empty():
			return {"ok": false, "error": "У артефакта «%s» отсутствует archive_download_url." % chosen_art_name}
		var dl_r: Dictionary = await _http_download_bytes_async(tree, dl_url, true, 5, PROVIDER_GITHUB)
		if not bool(dl_r.get("ok", false)):
			return {"ok": false, "error": "Ошибка скачивания артефакта «%s»: %s" % [chosen_art_name, str(dl_r.get("error", ""))]}
		zip_bytes = dl_r.get("bytes", PackedByteArray()) as PackedByteArray
	elif prov == PROVIDER_GITLAB:
		var gl_base: String = get_active_base_url().trim_suffix("/")
		var enc_proj: String = owner_repo.uri_encode()
		var job_id: int = int(args.get("job_id", 0))
		if job_id <= 0:
			var jr: Dictionary = await _http_request_async(tree, "%s/api/v4/projects/%s/jobs?per_page=10" % [gl_base, enc_proj])
			if not bool(jr.get("ok", false)):
				return {"ok": false, "error": "Ошибка получения jobs GitLab CI: " + str(jr.get("error", ""))}
			var jp: Variant = JSON.parse_string(str(jr.get("body", "")))
			if jp is Array:
				for jv in (jp as Array):
					if jv is Dictionary and (jv as Dictionary).get("artifacts_file", null) is Dictionary:
						var jd: Dictionary = jv as Dictionary
						var jn: String = str(jd.get("name", ""))
						available_names.append(jn)
						if want_name.is_empty() or want_name in jn.to_lower():
							job_id = int(jd.get("id", 0))
							chosen_art_name = jn
							break
		if job_id <= 0:
			return {"ok": false, "error": "В последних GitLab CI jobs не найдено артефактов."}
		var gl_dl: Dictionary = await _http_download_bytes_async(tree, "%s/api/v4/projects/%s/jobs/%d/artifacts" % [gl_base, enc_proj, job_id], true, 5, PROVIDER_GITLAB)
		if not bool(gl_dl.get("ok", false)):
			return {"ok": false, "error": "Ошибка скачивания артефакта GitLab job #%d: %s" % [job_id, str(gl_dl.get("error", ""))]}
		zip_bytes = gl_dl.get("bytes", PackedByteArray()) as PackedByteArray
		run_id = job_id

	if zip_bytes.is_empty():
		return {"ok": false, "error": "Скачанный ZIP-артефакт «%s» пуст." % chosen_art_name}

	var cache_dir: String = OS.get_user_data_dir().path_join("ci_artifacts_cache").path_join("run_%d" % run_id)
	DirAccess.make_dir_recursive_absolute(cache_dir)
	var tmp_zip: String = cache_dir.path_join("_artifact.zip")
	var zf: FileAccess = FileAccess.open(tmp_zip, FileAccess.WRITE)
	if zf == null:
		return {"ok": false, "error": "Не удалось сохранить временный ZIP-артефакт на диск."}
	zf.store_buffer(zip_bytes)
	zf.close()

	var zr: ZIPReader = ZIPReader.new()
	var zerr: int = zr.open(tmp_zip)
	if zerr != OK:
		DirAccess.remove_absolute(tmp_zip)
		return {"ok": false, "error": "Артефакт «%s» не является корректным ZIP-архивом (код %d)." % [chosen_art_name, zerr]}
	var z_files: PackedStringArray = zr.get_files()
	var img_paths: Array[String] = []
	var img_summaries: Array[String] = []
	for rel_f in z_files:
		if img_paths.size() >= max_imgs:
			break
		var low_f: String = rel_f.to_lower()
		if low_f.ends_with("/") or not (low_f.ends_with(".png") or low_f.ends_with(".jpg") or low_f.ends_with(".jpeg") or low_f.ends_with(".webp")):
			continue
		var ib: PackedByteArray = zr.read_file(rel_f)
		if ib.is_empty():
			continue
		var safe_name: String = "%02d_%s" % [img_paths.size() + 1, rel_f.get_file().replace(" ", "_")]
		var out_img_p: String = cache_dir.path_join(safe_name)
		var wf: FileAccess = FileAccess.open(out_img_p, FileAccess.WRITE)
		if wf == null:
			continue
		wf.store_buffer(ib)
		wf.close()
		var dim_s: String = ""
		var im: Image = Image.new()
		if im.load(out_img_p) == OK:
			dim_s = " (%dx%d)" % [im.get_width(), im.get_height()]
		img_paths.append(out_img_p)
		img_summaries.append("- %s%s -> %s" % [rel_f, dim_s, out_img_p])
	zr.close()
	DirAccess.remove_absolute(tmp_zip)

	if img_paths.is_empty():
		return {
			"ok": false,
			"error": "В артефакте «%s» (run #%d) не найдено изображений PNG/JPG/WebP. Файлы внутри: %s. Доступные артефакты: %s" % [chosen_art_name, run_id, ", ".join(Array(z_files).slice(0, 12)), ", ".join(available_names)],
		}
	var out_text: String = "Скачаны скриншоты из CI-артефакта «%s» (run #%d, всего %d шт.):\n%s\n\nИзображения прикреплены к следующему шагу — визуально проанализируй UI/вёрстку и исправь найденные дефекты." % [chosen_art_name, run_id, img_paths.size(), "\n".join(img_summaries)]
	return {"ok": true, "text": out_text, "image_paths": img_paths}

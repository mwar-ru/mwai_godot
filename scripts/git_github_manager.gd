class_name GitGithubManager
extends RefCounted

## Native Desktop Git CLI (supporting both in-project .git and automatic external
## <external_git_root>/<reponame>.git) + GitHub REST API / Actions polling engine
## for zero-touch autonomous coding agents in Project Mode.

const CONFIG_PATH := "user://git_github_config.json"
const DEFAULT_TIMEOUT_SEC := 45.0
const MAX_OUTPUT_CHARS := 16000

const GIT_GITHUB_TOOLS := [
	"git_status",
	"git_diff",
	"git_log",
	"git_commit",
	"git_push",
	"git_pull",
	"git_restore",
	"git_branch",
	"git_tag",
	"git_init_or_sync_remote",
	"github_create_repo",
	"github_actions_status",
	"github_actions_wait",
	"github_actions_logs",
	"project_run_command",
]

var enabled: bool = false
var allow_push: bool = false
var allow_local_commands: bool = false
var user_name: String = ""
var user_email: String = ""
var github_token: String = ""
var external_git_root: String = ""
var default_github_repo: String = ""
## Per-project overrides keyed by normalized project directory path:
## { "<norm_dir>": { "git_dir": String, "remote_url": String, "github_repo": String, "default_branch": String } }
var projects: Dictionary = {}


func _init() -> void:
	load_config()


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
		"restore", "checkout_file", "revert_file":
			return "git_restore"
		"branch", "checkout", "switch":
			return "git_branch"
		"tag":
			return "git_tag"
		"init", "git_init", "sync_remote":
			return "git_init_or_sync_remote"
		"create_repo", "create_repository", "github_create_repository":
			return "github_create_repo"
		"actions_status", "ci_status", "workflow_status", "github_actions":
			return "github_actions_status"
		"actions_wait", "wait_actions", "wait_ci", "github_wait_actions", "ci_wait":
			return "github_actions_wait"
		"actions_logs", "ci_logs", "job_logs", "workflow_logs":
			return "github_actions_logs"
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


func load_config() -> void:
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
	github_token = str(d.get("github_token", "")).strip_edges()
	external_git_root = normalize_path(str(d.get("external_git_root", "")))
	default_github_repo = str(d.get("default_github_repo", "")).strip_edges()
	var raw_projects: Variant = d.get("projects", {})
	if raw_projects is Dictionary:
		projects = (raw_projects as Dictionary).duplicate(true)
	else:
		projects = {}


func save_config() -> void:
	var data: Dictionary = {
		"enabled": enabled,
		"allow_push": allow_push,
		"allow_local_commands": allow_local_commands,
		"user_name": user_name.strip_edges(),
		"user_email": user_email.strip_edges(),
		"github_token": github_token.strip_edges(),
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
	return {
		"git_enabled": enabled,
		"allow_push": allow_push,
		"allow_local_commands": allow_local_commands,
		"has_token": not github_token.strip_edges().is_empty(),
		"uses_external_git": (not normalize_path(external_git_root).is_empty()) or (not eff_git.is_empty()),
	}


func _redact_secrets(text: String) -> String:
	var out: String = text
	var tok: String = github_token.strip_edges()
	if not tok.is_empty():
		out = out.replace(tok, "***REDACTED***")
		var b64: String = Marshalls.utf8_to_base64("x-access-token:" + tok)
		if not b64.is_empty():
			out = out.replace(b64, "***REDACTED***")
	return out


func _extract_owner_repo_from_url(url: String) -> String:
	var u: String = url.strip_edges()
	if u.is_empty():
		return ""
	var rx := RegEx.new()
	rx.compile("github\\.com[:/]([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+?)(?:\\.git)?/?$")
	var m: RegExMatch = rx.search(u)
	if m != null:
		return m.get_string(1)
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

	if not user_name.strip_edges().is_empty():
		final_args.append("-c")
		final_args.append("user.name=" + user_name.strip_edges())
	if not user_email.strip_edges().is_empty():
		final_args.append("-c")
		final_args.append("user.email=" + user_email.strip_edges())

	if use_auth and not github_token.strip_edges().is_empty():
		var b64: String = Marshalls.utf8_to_base64("x-access-token:" + github_token.strip_edges())
		final_args.append("-c")
		final_args.append("http.extraHeader=AUTHORIZATION: basic " + b64)

	for a in git_args:
		final_args.append(str(a))
	return final_args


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

	var clean_out: String = _redact_secrets(str(state["output"])).strip_edges()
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
	return default_github_repo.strip_edges()


func _github_http_request_async(tree: SceneTree, url: String, method: int = HTTPClient.METHOD_GET, body_text: String = "", send_auth: bool = true, max_redirects: int = 5) -> Dictionary:
	if tree == null or tree.root == null:
		return {"ok": false, "status": 0, "headers": PackedStringArray(), "body": "", "error": "SceneTree недоступен."}

	var http := HTTPRequest.new()
	http.timeout = 30.0
	http.max_redirects = max_redirects
	tree.root.add_child(http)

	var headers: PackedStringArray = PackedStringArray([
		"Accept: application/vnd.github+json",
		"X-GitHub-Api-Version: 2022-11-28",
		"User-Agent: mwai-godot",
	])
	if send_auth and not github_token.strip_edges().is_empty():
		headers.append("Authorization: Bearer " + github_token.strip_edges())
	if not body_text.is_empty():
		headers.append("Content-Type: application/json")

	var req_err: int = http.request(url, headers, method, body_text)
	if req_err != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "headers": PackedStringArray(), "body": "", "error": "Ошибка запуска HTTPRequest (код %d)." % req_err}

	var completed: Array = await http.request_completed
	http.queue_free()

	var result_code: int = int(completed[0])
	var response_code: int = int(completed[1])
	var resp_headers: PackedStringArray = completed[2]
	var body_bytes: PackedByteArray = completed[3]
	var body_str: String = _redact_secrets(body_bytes.get_string_from_utf8())

	if result_code != HTTPRequest.RESULT_SUCCESS:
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
		lines.append("ℹ Git CLI доступен только на Desktop (GitHub API работает везде).")

	if not github_token.strip_edges().is_empty():
		var me: Dictionary = await _github_http_request_async(tree, "https://api.github.com/user", HTTPClient.METHOD_GET, "", true)
		if bool(me.get("ok", false)):
			var parsed_me: Variant = JSON.parse_string(str(me.get("body", "")))
			var login: String = str((parsed_me as Dictionary).get("login", "?")) if parsed_me is Dictionary else "?"
			var hdrs_var: Variant = me.get("headers", PackedStringArray())
			var hdrs_arr: PackedStringArray = hdrs_var if hdrs_var is PackedStringArray else PackedStringArray()
			var scopes_hdr: String = _find_header_value(hdrs_arr, "x-oauth-scopes")
			lines.append("✓ GitHub API: авторизован как @" + login)
			if not scopes_hdr.is_empty():
				var sc_low: String = scopes_hdr.to_lower()
				var has_repo: bool = sc_low.contains("repo")
				var has_wf: bool = sc_low.contains("workflow")
				lines.append("  Права токена: %s%s" % [scopes_hdr, "" if (has_repo and has_wf) else " (⚠ для полного CI нужны repo и workflow)"])
			else:
				lines.append("  Тип токена: Fine-grained PAT (нужны права Administration, Contents, Actions, Workflows: Read & write).")
		else:
			all_ok = false
			lines.append("✗ GitHub API (токен): " + str(me.get("error", "")))
	else:
		lines.append("ℹ GitHub PAT не задан (создание репо и push недоступны).")

	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, "")
	if not owner_repo.is_empty():
		var rr: Dictionary = await _github_http_request_async(tree, "https://api.github.com/repos/" + owner_repo, HTTPClient.METHOD_GET, "", not github_token.strip_edges().is_empty())
		if bool(rr.get("ok", false)):
			var parsed_rr: Variant = JSON.parse_string(str(rr.get("body", "")))
			var def_br: String = str((parsed_rr as Dictionary).get("default_branch", "main")) if parsed_rr is Dictionary else "main"
			lines.append("✓ Репозиторий GitHub: %s (ветка %s)" % [owner_repo, def_br])
		else:
			lines.append("⚠ Репозиторий GitHub (%s): %s" % [owner_repo, str(rr.get("error", ""))])

	return {"ok": all_ok, "summary": "\n".join(lines)}


func build_agent_system_prompt(project_dir: String, compact: bool = false) -> String:
	if not enabled:
		return ""
	var pcfg: Dictionary = get_project_config(project_dir)
	var eff_git: String = resolve_effective_git_dir(project_dir)
	var root_ext: String = normalize_path(external_git_root)
	var push_note: String = "РАЗРЕШЁН (allow_push=true — можно создавать репо, пушить коммиты и теги)" if allow_push else "ОТКЛЮЧЁН в настройках (только локальные коммиты/ветки, без push и создания репо)"
	var repo_hint: String = str(pcfg.get("github_repo", "")).strip_edges()
	var git_loc_note: String = ""
	if not eff_git.is_empty():
		git_loc_note = "внешняя папка Git (в рабочей папке проекта .git НЕ создаётся; используется --git-dir автоматически)"
	elif not root_ext.is_empty():
		git_loc_note = "общая внешняя папка Git (приложение само создаст <reponame>.git вне проекта)"
	else:
		git_loc_note = "стандартный .git внутри папки проекта"

	var local_cmd_note: String = "project_run_command (опционально включён)" if allow_local_commands else "отключены — проверка сборки ведётся через GitHub Actions CI"

	if compact:
		var t_list: String = "git_status, git_diff, git_log, git_commit, git_push, git_pull, git_restore, git_branch, git_tag, git_init_or_sync_remote, github_create_repo, github_actions_status, github_actions_wait, github_actions_logs"
		if allow_local_commands:
			t_list += ", project_run_command"
		return "\n\n[GIT_GITHUB_TOOLS] Инструменты Git/GitHub (server=\"git\"): %s. Push/Create: %s. Git-хранилище: %s. Основная проверка сборки — GitHub Actions (после git_push вызывай github_actions_wait)." % [t_list, push_note, git_loc_note]

	var lines: Array[String] = [
		"",
		"=== ВСТРОЕННАЯ ИНТЕГРАЦИЯ GIT И GITHUB ACTIONS (server=\"git\") ===",
		"Тебе доступны встроенные инструменты для полностью автономной работы с Git и GitHub БЕЗ внешних скриптов:",
		"- Хранение Git: %s" % git_loc_note,
		"- Git push / теги / создание репо: %s" % push_note,
		"- Репозиторий проекта: %s" % (repo_hint if not repo_hint.is_empty() else "определяется автоматически из origin или задаётся при github_create_repo"),
		"- Локальные команды сборки: %s" % local_cmd_note,
		"",
		"Доступные инструменты (вызывай через <mcp_call>{\"server\":\"git\",\"tool\":\"...\",\"arguments\":{...}}</mcp_call>):",
		"1. github_create_repo {\"name\": \"my-app\", \"private\": true, \"description\": \"\", \"branch\": \"main\"} — создать новый репозиторий на GitHub, автоматически инициализировать Git (во внешней папке, если настроена) и привязать origin.",
		"2. git_init_or_sync_remote {\"remote_url\": \"\", \"repo_name\": \"\", \"branch\": \"main\"} — инициализировать Git для проекта и настроить origin.",
		"3. git_status {} — статус ветки и изменённых файлов.",
		"4. git_diff {\"staged\": false, \"path\": \"\"} — просмотр диффа.",
		"5. git_log {\"limit\": 10} — история последних коммитов.",
		"6. git_commit {\"message\": \"...\", \"files\": [], \"stage_all\": true} — индексация и коммит (если Git ещё не инициализирован, сначала вызови git_init_or_sync_remote или github_create_repo).",
		"7. git_push {\"remote\": \"origin\", \"ref\": \"\", \"tags\": false} — отправка коммитов/тегов на GitHub (первый push автоматически настраивает upstream -u).",
		"8. git_pull {\"remote\": \"origin\", \"branch\": \"\", \"rebase\": false} — подтянуть изменения с удалённого репозитория.",
		"9. git_restore {\"path\": \"file.ext\", \"staged\": false} — откатить локальные изменения файла.",
		"10. git_branch {\"action\": \"list|create|checkout\", \"name\": \"\"} — работа с ветками.",
		"11. git_tag {\"action\": \"list|create\", \"name\": \"v0.1.0\", \"message\": \"\"} — просмотр и создание тегов.",
		"12. github_actions_status {\"repo\": \"\", \"limit\": 5, \"run_id\": 0} — мгновенный статус последних сборок GitHub Actions.",
		"13. github_actions_wait {\"repo\": \"\", \"run_id\": 0, \"branch\": \"\", \"timeout_sec\": 300} — ДОЖДАТЬСЯ завершения сборки GitHub Actions после push! Если сборка упадёт — инструмент сам вернёт хвост лога упавшего job'а.",
		"14. github_actions_logs {\"repo\": \"\", \"job_id\": 123456, \"tail_lines\": 180} — прочитать лог конкретного job'а GitHub Actions.",
	]
	if allow_local_commands:
		lines.append("15. project_run_command {\"command\": \"...\", \"timeout_sec\": 60} — (опционально) выполнить команду сборки/теста внутри папки проекта.")
	lines.append("")
	lines.append("СТАНДАРТНЫЙ АВТОНОМНЫЙ ЦИКЛ РАЗРАБОТКИ (GitHub Actions по умолчанию):")
	lines.append("- Если проект новый и пользователь назвал имя репозитория — вызови github_create_repo, сразу получишь готовый Git и origin.")
	lines.append("- Создай/отредактируй файлы проекта (включая .github/workflows/*.yml при необходимости CI).")
	lines.append("- Сделай git_commit → git_push → github_actions_wait.")
	lines.append("- Если сборка на GitHub Actions упала, проанализируй возвращённый лог ошибки, исправь код, снова сделай git_commit → git_push → github_actions_wait и доведи сборку до зелёного статуса!")
	lines.append("- НИКОГДА не записывай токены/пароли в файлы проекта, workflow или URL remote — авторизация происходит автоматически.")
	return "\n".join(lines)


func execute_tool_async(tree: SceneTree, project_dir: String, tool_name: String, args: Dictionary, status_cb: Callable = Callable(), is_canceled_cb: Callable = Callable()) -> Dictionary:
	if not enabled:
		return {"ok": false, "error": "Интеграция Git и GitHub выключена в настройках."}
	var clean_tool: String = normalize_git_tool_name(tool_name)
	var norm_proj: String = normalize_path(project_dir)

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
		"git_restore":
			return await _tool_git_restore(tree, norm_proj, args)
		"git_branch":
			return await _tool_git_branch(tree, norm_proj, args)
		"git_tag":
			return await _tool_git_tag(tree, norm_proj, args)
		"git_init_or_sync_remote":
			return await _tool_git_init_or_sync_remote(tree, norm_proj, args)
		"github_create_repo":
			return await _tool_github_create_repo(tree, norm_proj, args)
		"github_actions_status":
			return await _tool_github_actions_status(tree, norm_proj, args)
		"github_actions_wait":
			return await _tool_github_actions_wait(tree, norm_proj, args, status_cb, is_canceled_cb)
		"github_actions_logs":
			return await _tool_github_actions_logs(tree, norm_proj, args)
		"project_run_command":
			return await _tool_project_run_command(tree, norm_proj, args)
		_:
			return {"ok": false, "error": "Неизвестный Git/GitHub инструмент: " + tool_name}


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
	if not allow_push:
		return {"ok": false, "error": "Отправка на сервер (git push) отключена в настройках безопасности. Включите опцию «Разрешить агенту git push, теги и создание репо» в настройках Git и GitHub."}

	var remote: String = str(args.get("remote", "origin")).strip_edges()
	if remote.is_empty():
		remote = "origin"
	var ref_name: String = str(args.get("ref", args.get("branch", ""))).strip_edges()
	var push_tags: bool = bool(args.get("tags", false))
	var set_up: bool = bool(args.get("set_upstream", false))

	# Auto-detect current branch & set upstream on first push so git never fails with "has no upstream branch"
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
	git_args.append(remote)
	if not branch.is_empty():
		git_args.append(branch)
	var r: Dictionary = await _run_git_async(tree, project_dir, git_args, true, 90.0)
	if not bool(r.get("ok", false)):
		return {"ok": false, "error": "git pull ошибка: " + str(r.get("output", ""))}
	var out: String = str(r.get("output", ""))
	return {"ok": true, "text": out if not out.is_empty() else "git pull выполнен успешно."}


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

	# Persist resolved linkage for this project automatically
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


func _tool_github_create_repo(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if not allow_push:
		return {"ok": false, "error": "Создание репозитория на GitHub отключено. Включите опцию «Разрешить агенту git push, теги и создание репо» в настройках Git и GitHub."}
	if github_token.strip_edges().is_empty():
		return {"ok": false, "error": "Для создания репозитория на GitHub необходимо указать GitHub Token (PAT) в настройках."}

	var raw_name: String = str(args.get("name", args.get("repo", args.get("repo_name", "")))).strip_edges()
	var repo_name: String = sanitize_repo_name(raw_name) if not raw_name.is_empty() else derive_repo_name_for_project(project_dir)
	var description: String = str(args.get("description", "")).strip_edges()
	var is_private: bool = bool(args.get("private", true))
	var branch: String = str(args.get("branch", args.get("default_branch", "main"))).strip_edges()
	if branch.is_empty():
		branch = "main"
	var auto_init_git: bool = bool(args.get("auto_init_git", true))

	var payload: Dictionary = {
		"name": repo_name,
		"description": description,
		"private": is_private,
		"auto_init": false,
	}
	var res: Dictionary = await _github_http_request_async(tree, "https://api.github.com/user/repos", HTTPClient.METHOD_POST, JSON.stringify(payload), true)
	if not bool(res.get("ok", false)):
		var st_code: int = int(res.get("status", 0))
		if st_code == 422:
			return {"ok": false, "error": "Репозиторий «%s» уже существует на вашем аккаунте GitHub (HTTP 422). Используйте git_init_or_sync_remote с его URL." % repo_name}
		return {"ok": false, "error": "Не удалось создать репозиторий на GitHub: " + str(res.get("error", ""))}

	var parsed: Variant = JSON.parse_string(str(res.get("body", "")))
	if not (parsed is Dictionary):
		return {"ok": false, "error": "GitHub вернул некорректный JSON при создании репозитория."}
	var pd: Dictionary = parsed as Dictionary
	var full_name: String = str(pd.get("full_name", repo_name))
	var clone_url: String = str(pd.get("clone_url", "https://github.com/%s.git" % full_name))
	var html_url: String = str(pd.get("html_url", "https://github.com/" + full_name))

	var msg_lines: Array[String] = [
		"✓ Создан %s репозиторий GitHub: %s (%s)" % ["приватный" if is_private else "публичный", full_name, html_url],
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
			})
			if bool(init_res.get("ok", false)):
				msg_lines.append(str(init_res.get("text", "")))
			else:
				msg_lines.append("⚠ Локальная инициализация Git: " + str(init_res.get("error", "")))

	return {"ok": true, "text": "\n".join(msg_lines)}


func _tool_github_actions_status(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, str(args.get("repo", "")))
	if owner_repo.is_empty():
		return {"ok": false, "error": "Не удалось определить GitHub репозиторий (owner/repo). Создайте/привяжите репозиторий или передайте параметр repo."}

	var specific_run_id: int = int(args.get("run_id", 0))
	var limit: int = clampi(int(args.get("limit", 5)), 1, 15)
	var send_auth: bool = not github_token.strip_edges().is_empty()
	var lines: Array[String] = ["GitHub Actions (%s):" % owner_repo]

	if specific_run_id <= 0:
		var url_runs: String = "https://api.github.com/repos/%s/actions/runs?per_page=%d" % [owner_repo, limit]
		var res: Dictionary = await _github_http_request_async(tree, url_runs, HTTPClient.METHOD_GET, "", send_auth)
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
			var run: Dictionary = run_v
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
		var jres: Dictionary = await _github_http_request_async(tree, url_jobs, HTTPClient.METHOD_GET, "", send_auth)
		if bool(jres.get("ok", false)):
			var jparsed: Variant = JSON.parse_string(str(jres.get("body", "")))
			if jparsed is Dictionary:
				var jparsed_d: Dictionary = jparsed as Dictionary
				var jobs_var: Variant = jparsed_d.get("jobs", [])
				var jobs: Array = jobs_var if jobs_var is Array else []
				if not jobs.is_empty():
					lines.append("")
					lines.append("Jobs для run_id=%d:" % specific_run_id)
					for jv in jobs:
						if not (jv is Dictionary):
							continue
						var job: Dictionary = jv
						var jid: int = int(job.get("id", 0))
						var jname: String = str(job.get("name", "job"))
						var jst: String = str(job.get("status", "?"))
						var jconcl: String = str(job.get("conclusion", ""))
						lines.append("  • job_id=%d | %s | status=%s | conclusion=%s" % [jid, jname, jst, jconcl if not jconcl.is_empty() else "-"])
						var steps_var: Variant = job.get("steps", [])
						if steps_var is Array:
							for sv in steps_var:
								if sv is Dictionary and str((sv as Dictionary).get("conclusion", "")) == "failure":
									lines.append("      ✗ упавший шаг: %s" % str((sv as Dictionary).get("name", "")))

	return {"ok": true, "text": "\n".join(lines)}


func _tool_github_actions_wait(tree: SceneTree, project_dir: String, args: Dictionary, status_cb: Callable = Callable(), is_canceled_cb: Callable = Callable()) -> Dictionary:
	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, str(args.get("repo", "")))
	if owner_repo.is_empty():
		return {"ok": false, "error": "Не удалось определить GitHub репозиторий (owner/repo)."}
	var target_run_id: int = int(args.get("run_id", 0))
	var branch_filter: String = str(args.get("branch", "")).strip_edges()
	var timeout_sec: float = clampf(float(args.get("timeout_sec", 300)), 15.0, 900.0)
	var poll_sec: float = clampf(float(args.get("poll_interval_sec", 12)), 5.0, 30.0)
	var tail_lines: int = clampi(int(args.get("tail_lines", 160)), 30, 400)
	var send_auth: bool = not github_token.strip_edges().is_empty()

	var start_ms: int = Time.get_ticks_msec()
	var last_run: Dictionary = {}
	var initial_wait_done: bool = false

	# If waiting immediately after git push without a run_id, give GitHub 4s to register the workflow run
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

		var res: Dictionary = await _github_http_request_async(tree, url, HTTPClient.METHOD_GET, "", send_auth)
		if not bool(res.get("ok", false)):
			return {"ok": false, "error": "Ошибка опроса GitHub Actions: " + str(res.get("error", ""))}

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
			var jres: Dictionary = await _github_http_request_async(tree, jurl, HTTPClient.METHOD_GET, "", send_auth)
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
				var log_res: Dictionary = await _tool_github_actions_logs(tree, project_dir, {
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

		# Sleep in 1-second slices so cancellation responds promptly
		var sleep_left: float = poll_sec
		while sleep_left > 0.0:
			if is_canceled_cb.is_valid() and bool(is_canceled_cb.call()):
				return {"ok": false, "error": "Ожидание сборки GitHub Actions отменено пользователем."}
			var step_t: float = minf(1.0, sleep_left)
			await tree.create_timer(step_t).timeout
			sleep_left -= step_t

	return {"ok": true, "text": "Ожидание завершено: " + str(last_run.get("status", "unknown"))}


func _tool_github_actions_logs(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, str(args.get("repo", "")))
	if owner_repo.is_empty():
		return {"ok": false, "error": "Не удалось определить GitHub репозиторий (owner/repo)."}
	var job_id: int = int(args.get("job_id", 0))
	if job_id <= 0:
		return {"ok": false, "error": "Укажите job_id (его можно получить через github_actions_status)."}
	var tail_lines: int = clampi(int(args.get("tail_lines", 180)), 20, 600)

	var url: String = "https://api.github.com/repos/%s/actions/jobs/%d/logs" % [owner_repo, job_id]
	# CRITICAL: Do NOT auto-follow 302 with Authorization header (Azure Blob SAS rejects Bearer header with HTTP 400).
	var first_res: Dictionary = await _github_http_request_async(tree, url, HTTPClient.METHOD_GET, "", not github_token.strip_edges().is_empty(), 0)
	var status: int = int(first_res.get("status", 0))
	var raw_log: String = ""

	if status in [301, 302, 303, 307, 308]:
		var hdrs_var: Variant = first_res.get("headers", PackedStringArray())
		var hdrs_arr: PackedStringArray = hdrs_var if hdrs_var is PackedStringArray else PackedStringArray()
		var location: String = _find_header_value(hdrs_arr, "location")
		if location.is_empty():
			return {"ok": false, "error": "GitHub вернул редирект %d без заголовка Location." % status}
		var second_res: Dictionary = await _github_http_request_async(tree, location, HTTPClient.METHOD_GET, "", false, 3)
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
	var header_line: String = "Лог GitHub Actions (repo=%s, job_id=%d, показано последних %d из %d строк):\n" % [owner_repo, job_id, slice.size(), all_lines.size()]
	return {"ok": true, "text": header_line + result_text}


func _tool_project_run_command(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	if not allow_local_commands:
		return {"ok": false, "error": "Локальные команды сборки отключены в настройках (по умолчанию проверка выполняется через GitHub Actions CI). Включите опцию в настройках Git и GitHub, если нужна локальная сборка."}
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
		var script_body: String = "Set-Location -LiteralPath '%s'; %s" % [escaped_dir, cmd]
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

	var clean_out: String = _redact_secrets(str(state["output"])).strip_edges()
	if clean_out.length() > 12000:
		clean_out = clean_out.substr(clean_out.length() - 12000)
	var ec: int = int(state["exit_code"])
	var summary: String = "Exit code: %d\n%s" % [ec, clean_out if not clean_out.is_empty() else "(пустой вывод)"]
	return {"ok": ec == 0, "text": summary, "error": "" if ec == 0 else summary}

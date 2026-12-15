class_name GitGithubManager
extends RefCounted

## Native Desktop Git CLI (with external --git-dir support) and GitHub REST API integration
## for autonomous coding agents in Project Mode.

const CONFIG_PATH := "user://git_github_config.json"
const DEFAULT_TIMEOUT_SEC := 45.0
const MAX_OUTPUT_CHARS := 16000

const GIT_GITHUB_TOOLS := [
	"git_status",
	"git_diff",
	"git_log",
	"git_commit",
	"git_push",
	"git_branch",
	"git_tag",
	"git_init_or_sync_remote",
	"github_actions_status",
	"github_actions_logs",
]

var enabled: bool = false
var allow_push: bool = false
var user_name: String = ""
var user_email: String = ""
var github_token: String = ""
var default_github_repo: String = ""
## Per-project overrides keyed by normalized project directory path:
## { "<norm_dir>": { "git_dir": String, "remote_url": String, "github_repo": String, "default_branch": String } }
var projects: Dictionary = {}


func _init() -> void:
	load_config()


static func is_desktop_supported() -> bool:
	var os_name: String = OS.get_name()
	return os_name in ["Windows", "macOS", "Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"]


static func is_git_github_tool(tool_name: String) -> bool:
	var clean: String = tool_name.strip_edges().to_lower()
	return clean in GIT_GITHUB_TOOLS


static func normalize_path(raw_path: String) -> String:
	var p: String = raw_path.strip_edges().replace("\\", "/")
	while p.ends_with("/") and p.length() > 1 and not (p.length() == 3 and p[1] == ":"):
		p = p.substr(0, p.length() - 1)
	return p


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
	var d: Dictionary = parsed
	enabled = bool(d.get("enabled", false))
	allow_push = bool(d.get("allow_push", false))
	user_name = str(d.get("user_name", "")).strip_edges()
	user_email = str(d.get("user_email", "")).strip_edges()
	github_token = str(d.get("github_token", "")).strip_edges()
	default_github_repo = str(d.get("default_github_repo", "")).strip_edges()
	var raw_projects: Variant = d.get("projects", {})
	if raw_projects is Dictionary:
		projects = raw_projects.duplicate(true)
	else:
		projects = {}


func save_config() -> void:
	var data: Dictionary = {
		"enabled": enabled,
		"allow_push": allow_push,
		"user_name": user_name.strip_edges(),
		"user_email": user_email.strip_edges(),
		"github_token": github_token.strip_edges(),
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
		var d: Dictionary = raw
		base["git_dir"] = str(d.get("git_dir", "")).strip_edges()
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
		"git_dir": str(cfg.get("git_dir", "")).strip_edges(),
		"remote_url": str(cfg.get("remote_url", "")).strip_edges(),
		"github_repo": str(cfg.get("github_repo", "")).strip_edges(),
		"default_branch": clean_branch,
	}
	save_config()


func _resolve_actual_git_dir(project_dir: String) -> String:
	var pcfg: Dictionary = get_project_config(project_dir)
	var ext_dir: String = normalize_path(str(pcfg.get("git_dir", "")))
	if ext_dir.is_empty():
		return ""
	var nested_git: String = ext_dir + "/.git"
	if DirAccess.dir_exists_absolute(nested_git):
		return nested_git
	return ext_dir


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


func _build_git_command_args(project_dir: String, git_args: Array, use_auth: bool, skip_repo_prefix: bool = false) -> PackedStringArray:
	var final_args: PackedStringArray = PackedStringArray()
	var norm_proj: String = normalize_path(project_dir)
	var actual_git_dir: String = _resolve_actual_git_dir(norm_proj)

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


func _run_git_async(tree: SceneTree, project_dir: String, git_args: Array, use_auth: bool = false, timeout_sec: float = DEFAULT_TIMEOUT_SEC, skip_repo_prefix: bool = false) -> Dictionary:
	if not is_desktop_supported():
		return {"ok": false, "exit_code": -1, "output": "Git CLI поддерживается только на Desktop (Windows/Linux/macOS)."}
	if tree == null:
		return {"ok": false, "exit_code": -1, "output": "SceneTree недоступен."}

	var final_args: PackedStringArray = _build_git_command_args(project_dir, git_args, use_auth, skip_repo_prefix)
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
		# Detach gracefully on timeout; wait briefly if it just finished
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

		if not project_dir.strip_edges().is_empty():
			var ext_git: String = _resolve_actual_git_dir(project_dir)
			var st: Dictionary = await _run_git_async(tree, project_dir, ["status", "-sb"], false, 15.0)
			if bool(st.get("ok", false)):
				var first_line: String = str(st.get("output", "")).split("\n")[0]
				var mode_lbl: String = ("внешний " + ext_git) if not ext_git.is_empty() else "в папке проекта"
				lines.append("✓ Репозиторий (%s): %s" % [mode_lbl, first_line])
			else:
				lines.append("⚠ Репозиторий проекта: " + str(st.get("output", "")).substr(0, 180))
	else:
		lines.append("ℹ Git CLI доступен только на Desktop (GitHub API работает везде).")

	if not github_token.strip_edges().is_empty():
		var me: Dictionary = await _github_http_request_async(tree, "https://api.github.com/user", HTTPClient.METHOD_GET, "", true)
		if bool(me.get("ok", false)):
			var parsed_me: Variant = JSON.parse_string(str(me.get("body", "")))
			var login: String = str((parsed_me as Dictionary).get("login", "?")) if parsed_me is Dictionary else "?"
			lines.append("✓ GitHub API: авторизован как @" + login)
		else:
			all_ok = false
			lines.append("✗ GitHub API (токен): " + str(me.get("error", "")))
	else:
		lines.append("ℹ GitHub PAT не задан (доступны только публичные репозитории без push).")

	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, "")
	if not owner_repo.is_empty():
		var rr: Dictionary = await _github_http_request_async(tree, "https://api.github.com/repos/" + owner_repo, HTTPClient.METHOD_GET, "", not github_token.strip_edges().is_empty())
		if bool(rr.get("ok", false)):
			var parsed_rr: Variant = JSON.parse_string(str(rr.get("body", "")))
			var def_br: String = str((parsed_rr as Dictionary).get("default_branch", "main")) if parsed_rr is Dictionary else "main"
			lines.append("✓ Репозиторий GitHub: %s (ветка %s)" % [owner_repo, def_br])
		else:
			all_ok = false
			lines.append("✗ Репозиторий GitHub (%s): %s" % [owner_repo, str(rr.get("error", ""))])

	return {"ok": all_ok, "summary": "\n".join(lines)}


func build_agent_system_prompt(project_dir: String, compact: bool = false) -> String:
	if not enabled:
		return ""
	var pcfg: Dictionary = get_project_config(project_dir)
	var ext_git: String = _resolve_actual_git_dir(project_dir)
	var push_note: String = "РАЗРЕШЁН (allow_push=true)" if allow_push else "ОТКЛЮЧЁН в настройках (только локальные коммиты/ветки, без push)"
	var repo_hint: String = str(pcfg.get("github_repo", "")).strip_edges()
	if repo_hint.is_empty():
		repo_hint = default_github_repo.strip_edges()
	var git_loc_note: String = ("внешняя git-директория: " + ext_git + " (в папке проекта .git НЕ создаётся)") if not ext_git.is_empty() else "стандартный .git внутри папки проекта"

	if compact:
		return "\n\n[GIT_GITHUB_TOOLS] Встроены инструменты Git и GitHub (server=\"git\"): git_status, git_diff, git_log, git_commit, git_push, git_branch, git_tag, git_init_or_sync_remote, github_actions_status, github_actions_logs. Push: %s. Репозиторий: %s." % [push_note, repo_hint if not repo_hint.is_empty() else "автоопределение"]

	var lines: Array[String] = [
		"",
		"=== ВСТРОЕННАЯ ИНТЕГРАЦИЯ GIT И GITHUB (server=\"git\") ===",
		"Тебе доступны встроенные инструменты для автономной работы с Git и GitHub Actions БЕЗ внешних скриптов:",
		"- Конфигурация Git: %s" % git_loc_note,
		"- Git push / tag push: %s" % push_note,
		"- GitHub репозиторий: %s" % (repo_hint if not repo_hint.is_empty() else "(определяется автоматически из origin)"),
		"",
		"Доступные инструменты (вызывай через <mcp_call>{\"server\":\"git\",\"tool\":\"...\",\"arguments\":{...}}</mcp_call>):",
		"1. git_status {} — текущий статус ветки и изменённых файлов.",
		"2. git_diff {\"staged\": false, \"path\": \"\"} — просмотр диффа изменений.",
		"3. git_log {\"limit\": 10} — последние коммиты.",
		"4. git_commit {\"message\": \"...\", \"files\": [], \"stage_all\": true} — индексация и локальный коммит.",
		"5. git_push {\"remote\": \"origin\", \"ref\": \"\", \"tags\": false} — отправка коммитов/тегов на GitHub (если разрешено).",
		"6. git_branch {\"action\": \"list|create|checkout\", \"name\": \"\"} — просмотр, создание и переключение веток.",
		"7. git_tag {\"action\": \"list|create\", \"name\": \"v1.0.0\", \"message\": \"\"} — просмотр и создание тегов.",
		"8. git_init_or_sync_remote {\"remote_url\": \"\", \"branch\": \"main\"} — инициализация Git (в т.ч. внешнего --git-dir) и настройка origin.",
		"9. github_actions_status {\"repo\": \"\", \"limit\": 5, \"run_id\": 0} — статус последних сборок GitHub Actions и список job'ов.",
		"10. github_actions_logs {\"repo\": \"\", \"job_id\": 123456, \"tail_lines\": 180} — скачать и прочитать лог упавшего job'а из GitHub Actions для диагностики ошибок сборки.",
		"",
		"АВТОНОМНЫЙ ЦИКЛ СБОРКИ И ИСПРАВЛЕНИЯ:",
		"- После правок кода можешь проверить git_status / git_diff, сделать git_commit и (если разрешено и требуется задачей) git_push.",
		"- Чтобы проверить сборку на GitHub Actions, вызови github_actions_status; если job упал (conclusion=failure), получи его job_id и вызови github_actions_logs, разбери ошибку, исправь код и повтори цикл.",
		"- НИКОГДА не записывай токены/пароли в файлы проекта или в URL remote — авторизация выполняется менеджером автоматически и безопасно.",
	]
	return "\n".join(lines)


func execute_tool_async(tree: SceneTree, project_dir: String, tool_name: String, args: Dictionary) -> Dictionary:
	if not enabled:
		return {"ok": false, "error": "Интеграция Git и GitHub выключена в настройках."}
	var clean_tool: String = tool_name.strip_edges().to_lower()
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
		"git_branch":
			return await _tool_git_branch(tree, norm_proj, args)
		"git_tag":
			return await _tool_git_tag(tree, norm_proj, args)
		"git_init_or_sync_remote":
			return await _tool_git_init_or_sync_remote(tree, norm_proj, args)
		"github_actions_status":
			return await _tool_github_actions_status(tree, norm_proj, args)
		"github_actions_logs":
			return await _tool_github_actions_logs(tree, norm_proj, args)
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
		return {"ok": false, "error": "Отправка на сервер (git push) отключена в настройках безопасности. Включите опцию «Разрешить агенту git push / tag» в настройках Git и GitHub."}

	var remote: String = str(args.get("remote", "origin")).strip_edges()
	if remote.is_empty():
		remote = "origin"
	var ref_name: String = str(args.get("ref", args.get("branch", ""))).strip_edges()
	var push_tags: bool = bool(args.get("tags", false))

	var git_args: Array = ["push"]
	if bool(args.get("set_upstream", false)):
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
	var actual_git_dir: String = _resolve_actual_git_dir(project_dir)
	var remote_url: String = str(args.get("remote_url", pcfg.get("remote_url", ""))).strip_edges()
	var branch: String = str(args.get("branch", pcfg.get("default_branch", "main"))).strip_edges()
	if branch.is_empty():
		branch = "main"

	var notes: Array[String] = []
	var check_rev: Dictionary = await _run_git_async(tree, project_dir, ["rev-parse", "--is-inside-work-tree"])
	if not bool(check_rev.get("ok", false)):
		if not actual_git_dir.is_empty():
			DirAccess.make_dir_recursive_absolute(actual_git_dir)
			var ir: Dictionary = await _run_git_async(tree, project_dir, ["init", "-b", branch], false, 20.0)
			if not bool(ir.get("ok", false)):
				return {"ok": false, "error": "Не удалось инициализировать внешний git_dir: " + str(ir.get("output", ""))}
			notes.append("Инициализирован внешний Git-репозиторий: " + actual_git_dir)
		else:
			var ir2: Dictionary = await _run_git_async(tree, project_dir, ["init", "-b", branch], false, 20.0)
			if not bool(ir2.get("ok", false)):
				return {"ok": false, "error": "Не удалось выполнить git init: " + str(ir2.get("output", ""))}
			notes.append("Инициализирован Git-репозиторий в папке проекта.")

	if not remote_url.is_empty():
		var cur_remote: Dictionary = await _run_git_async(tree, project_dir, ["remote", "get-url", "origin"])
		if bool(cur_remote.get("ok", false)):
			var sr: Dictionary = await _run_git_async(tree, project_dir, ["remote", "set-url", "origin", remote_url])
			if bool(sr.get("ok", false)):
				notes.append("Remote origin обновлён: " + remote_url)
		else:
			var ar: Dictionary = await _run_git_async(tree, project_dir, ["remote", "add", "origin", remote_url])
			if bool(ar.get("ok", false)):
				notes.append("Remote origin добавлен: " + remote_url)

	return {"ok": true, "text": "\n".join(notes) if not notes.is_empty() else "Репозиторий уже инициализирован и готов."}


func _tool_github_actions_status(tree: SceneTree, project_dir: String, args: Dictionary) -> Dictionary:
	var owner_repo: String = await _resolve_owner_repo_async(tree, project_dir, str(args.get("repo", "")))
	if owner_repo.is_empty():
		return {"ok": false, "error": "Не удалось определить GitHub репозиторий (owner/repo). Укажите его в настройках Git и GitHub или в параметре repo."}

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
								if sv is Dictionary and str(sv.get("conclusion", "")) == "failure":
									lines.append("      ✗ упавший шаг: %s" % str(sv.get("name", "")))

	return {"ok": true, "text": "\n".join(lines)}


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

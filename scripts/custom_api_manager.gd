class_name CustomApiManager
extends RefCounted

const APIS_CONFIG_PATH: String = "user://custom_apis.json"
const VARS_CONFIG_PATH: String = "user://device_vars.json"
const REQUEST_TIMEOUT_SEC: float = 25.0
const MAX_RESPONSE_BYTES: int = 4194304
const HTTP_METHODS: Array[String] = ["GET", "POST", "PUT", "PATCH", "DELETE"]

var apis: Array[Dictionary] = []
var device_vars: Dictionary = {}
var _resolved_env_secrets: Dictionary = {}

func _init() -> void:
	load_all()

func load_all() -> void:
	apis.clear()
	device_vars.clear()
	if FileAccess.file_exists(APIS_CONFIG_PATH):
		var f: FileAccess = FileAccess.open(APIS_CONFIG_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Array:
				for item_var in (parsed as Array):
					if item_var is Dictionary:
						apis.append(_normalize_api(item_var as Dictionary))
	if FileAccess.file_exists(VARS_CONFIG_PATH):
		var vf: FileAccess = FileAccess.open(VARS_CONFIG_PATH, FileAccess.READ)
		if vf != null:
			var vparsed: Variant = JSON.parse_string(vf.get_as_text())
			vf.close()
			if vparsed is Dictionary:
				for k_var in (vparsed as Dictionary).keys():
					var ck: String = sanitize_var_key(str(k_var))
					if ck != "":
						device_vars[ck] = str((vparsed as Dictionary)[k_var])

func save_apis() -> void:
	var f: FileAccess = FileAccess.open(APIS_CONFIG_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(apis, "\t"))
	f.close()

func save_vars() -> void:
	var f: FileAccess = FileAccess.open(VARS_CONFIG_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(device_vars, "\t"))
	f.close()

static func sanitize_var_key(raw_key: String) -> String:
	var cleaned: String = raw_key.strip_edges().replace("{", "").replace("}", "").to_upper()
	var re: RegEx = RegEx.create_from_string("[^A-Z0-9_]")
	cleaned = re.sub(cleaned, "_", true)
	while cleaned.contains("__"):
		cleaned = cleaned.replace("__", "_")
	return cleaned.trim_prefix("_").trim_suffix("_")

static func slugify_name(raw_name: String) -> String:
	var low: String = raw_name.strip_edges().to_lower()
	var re: RegEx = RegEx.create_from_string("[^a-z0-9_\\-]+")
	var slug: String = re.sub(low, "_", true).trim_prefix("_").trim_suffix("_")
	if slug == "":
		slug = "custom_api"
	return slug.substr(0, 48)

static func get_default_docs_dir() -> String:
	var os_name: String = OS.get_name()
	if os_name != "Android" and os_name != "iOS" and os_name != "Web":
		var exe_dir: String = OS.get_executable_path().get_base_dir()
		if exe_dir != "":
			var exe_docs: String = exe_dir.path_join("api_docs")
			if DirAccess.make_dir_recursive_absolute(exe_docs) == OK:
				var probe: String = exe_docs.path_join(".mwai_probe")
				var pf: FileAccess = FileAccess.open(probe, FileAccess.WRITE)
				if pf != null:
					pf.store_string("ok")
					pf.close()
					DirAccess.remove_absolute(probe)
					return exe_docs
	var user_docs: String = ProjectSettings.globalize_path("user://api_docs")
	DirAccess.make_dir_recursive_absolute(user_docs)
	return user_docs

func _normalize_headers(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for h_var in (raw as Array):
			if h_var is Dictionary:
				var hd: Dictionary = h_var
				out.append({
					"key": str(hd.get("key", "")),
					"value": str(hd.get("value", ""))
				})
	return out

func _normalize_endpoint(d: Dictionary) -> Dictionary:
	var m: String = str(d.get("method", "GET")).strip_edges().to_upper()
	if not HTTP_METHODS.has(m):
		m = "GET"
	return {
		"id": str(d.get("id", "ep_%d_%d" % [Time.get_ticks_msec(), randi() % 9999])),
		"name": str(d.get("name", "request")).strip_edges(),
		"method": m,
		"path": str(d.get("path", "/")).strip_edges(),
		"headers": _normalize_headers(d.get("headers", [])),
		"body_example": str(d.get("body_example", "")),
		"comment": str(d.get("comment", ""))
	}

func _normalize_api(d: Dictionary) -> Dictionary:
	var raw_eps: Variant = d.get("endpoints", [])
	var eps: Array = []
	if raw_eps is Array:
		for ep_var in (raw_eps as Array):
			if ep_var is Dictionary:
				eps.append(_normalize_endpoint(ep_var as Dictionary))
	return {
		"id": str(d.get("id", "capi_%d_%d" % [Time.get_unix_time_from_system(), randi() % 9999])),
		"name": str(d.get("name", "Custom API")),
		"base_url": str(d.get("base_url", "")).strip_edges(),
		"description": str(d.get("description", "")),
		"enabled": bool(d.get("enabled", true)),
		"default_headers": _normalize_headers(d.get("default_headers", [{"key": "Accept", "value": "application/json"}])),
		"endpoints": eps,
		"md_source": str(d.get("md_source", "")).strip_edges(),
		"md_source_cache": str(d.get("md_source_cache", ""))
	}

func add_api(api_name: String = "", base_url: String = "", desc: String = "") -> Dictionary:
	var aid: String = "capi_%d_%d" % [Time.get_unix_time_from_system(), randi() % 9999]
	var entry: Dictionary = _normalize_api({
		"id": aid,
		"name": api_name if api_name.strip_edges() != "" else ("Custom API %d" % (apis.size() + 1)),
		"base_url": base_url.strip_edges(),
		"description": desc,
		"enabled": true,
		"default_headers": [
			{"key": "Accept", "value": "application/json"}
		],
		"endpoints": [
			{
				"id": "ep_%d_1" % Time.get_ticks_msec(),
				"name": "get_items",
				"method": "GET",
				"path": "/items",
				"headers": [],
				"body_example": "",
				"comment": "Получить список элементов"
			}
		],
		"md_source": "",
		"md_source_cache": ""
	})
	apis.append(entry)
	save_apis()
	write_api_markdown_doc(entry)
	return entry

func remove_api(api_id: String) -> void:
	for i in range(apis.size() - 1, -1, -1):
		if str(apis[i].get("id", "")) == api_id:
			apis.remove_at(i)
	save_apis()

func get_api(api_id: String) -> Dictionary:
	var clean_id: String = api_id.trim_prefix("api:")
	for a in apis:
		if str(a.get("id", "")) == clean_id:
			return a
	return {}

func add_endpoint(api_id: String, ep_name: String = "", method: String = "GET", path: String = "/") -> Dictionary:
	var api_d: Dictionary = get_api(api_id)
	if api_d.is_empty():
		return {}
	var eps: Array = api_d.get("endpoints", [])
	var ep: Dictionary = _normalize_endpoint({
		"id": "ep_%d_%d" % [Time.get_ticks_msec(), randi() % 9999],
		"name": ep_name if ep_name.strip_edges() != "" else ("endpoint_%d" % (eps.size() + 1)),
		"method": method,
		"path": path,
		"headers": [],
		"body_example": "{\n  \"key\": \"value\"\n}" if method != "GET" and method != "DELETE" else "",
		"comment": ""
	})
	eps.append(ep)
	api_d["endpoints"] = eps
	save_apis()
	return ep

func remove_endpoint(api_id: String, ep_id: String) -> void:
	var api_d: Dictionary = get_api(api_id)
	if api_d.is_empty():
		return
	var eps: Array = api_d.get("endpoints", [])
	for i in range(eps.size() - 1, -1, -1):
		if eps[i] is Dictionary and str((eps[i] as Dictionary).get("id", "")) == ep_id:
			eps.remove_at(i)
	api_d["endpoints"] = eps
	save_apis()

func set_var(raw_key: String, val: String) -> String:
	var ck: String = sanitize_var_key(raw_key)
	if ck == "":
		return ""
	device_vars[ck] = val
	save_vars()
	return ck

func remove_var(key: String) -> void:
	device_vars.erase(key)
	save_vars()

func get_var_names() -> Array[String]:
	var names: Array[String] = []
	for k_var in device_vars.keys():
		names.append(str(k_var))
	names.sort()
	return names

func resolve_vars(text: String) -> String:
	if text == "" or not text.contains("{{"):
		return text
	var re: RegEx = RegEx.create_from_string("\\{\\{\\s*([A-Za-z0-9_:-]+)\\s*\\}\\}")
	var matches: Array[RegExMatch] = re.search_all(text)
	if matches.is_empty():
		return text
	var out: String = text
	for i in range(matches.size() - 1, -1, -1):
		var m: RegExMatch = matches[i]
		var token: String = m.get_string(1).strip_edges()
		var replacement: String = ""
		var found: bool = false
		if token.begins_with("ENV:") or token.begins_with("env:"):
			var env_key: String = token.substr(4).strip_edges()
			if OS.has_environment(env_key):
				replacement = OS.get_environment(env_key)
				found = true
				_resolved_env_secrets[token] = replacement
		elif device_vars.has(token):
			replacement = str(device_vars[token])
			found = true
		elif device_vars.has(token.to_upper()):
			replacement = str(device_vars[token.to_upper()])
			found = true
		elif OS.has_environment(token):
			replacement = OS.get_environment(token)
			found = true
			_resolved_env_secrets[token] = replacement
		elif OS.has_environment(token.to_upper()):
			replacement = OS.get_environment(token.to_upper())
			found = true
			_resolved_env_secrets[token.to_upper()] = replacement
		if found:
			out = out.substr(0, m.get_start()) + replacement + out.substr(m.get_end())
	return out

func redact_vars(text: String) -> String:
	var out: String = text
	for k_var in device_vars.keys():
		var k: String = str(k_var)
		var v: String = str(device_vars[k_var])
		if v.length() >= 3 and out.contains(v):
			out = out.replace(v, "{{%s}}" % k)
	for ek_var in _resolved_env_secrets.keys():
		var ek: String = str(ek_var)
		var ev: String = str(_resolved_env_secrets[ek_var])
		if ev.length() >= 3 and out.contains(ev):
			out = out.replace(ev, "{{%s}}" % ek)
	return out

func get_effective_md_path(api_dict: Dictionary) -> String:
	var custom_src: String = str(api_dict.get("md_source", "")).strip_edges()
	if custom_src != "":
		return custom_src
	return get_default_docs_dir().path_join(slugify_name(str(api_dict.get("name", "custom_api"))) + ".md")

func generate_markdown_doc(api_dict: Dictionary) -> String:
	var bt: String = String.chr(96)
	var fence: String = bt + bt + bt
	var lines: Array[String] = [
		"# " + str(api_dict.get("name", "Custom API")),
		"",
		"- **Base URL:** %s%s%s" % [bt, str(api_dict.get("base_url", "")), bt],
		"- **API ID:** %sapi:%s%s" % [bt, str(api_dict.get("id", "")), bt]
	]
	var desc: String = str(api_dict.get("description", "")).strip_edges()
	if desc != "":
		lines.append("")
		lines.append("## Описание и правила")
		lines.append(desc)

	var def_hdrs: Array = api_dict.get("default_headers", [])
	if def_hdrs.size() > 0:
		lines.append("")
		lines.append("## Заголовки по умолчанию")
		for h_var in def_hdrs:
			if h_var is Dictionary:
				var hk: String = str((h_var as Dictionary).get("key", "")).strip_edges()
				var hv: String = redact_vars(str((h_var as Dictionary).get("value", "")))
				if hk != "":
					lines.append("- %s%s%s: %s%s%s" % [bt, hk, bt, bt, hv, bt])

	lines.append("")
	lines.append("## Эндпоинты")
	var eps: Array = api_dict.get("endpoints", [])
	for ep_var in eps:
		if not (ep_var is Dictionary):
			continue
		var ep: Dictionary = ep_var
		lines.append("")
		lines.append("### %s — %s%s %s%s" % [str(ep.get("name", "request")), bt, str(ep.get("method", "GET")), str(ep.get("path", "/")), bt])
		var comm: String = str(ep.get("comment", "")).strip_edges()
		if comm != "":
			lines.append(comm)
		var ep_hdrs: Array = ep.get("headers", [])
		if ep_hdrs.size() > 0:
			lines.append("Заголовки:")
			for eh_var in ep_hdrs:
				if eh_var is Dictionary:
					var ehk: String = str((eh_var as Dictionary).get("key", "")).strip_edges()
					var ehv: String = redact_vars(str((eh_var as Dictionary).get("value", "")))
					if ehk != "":
						lines.append("- %s%s%s: %s%s%s" % [bt, ehk, bt, bt, ehv, bt])
		var body_ex: String = redact_vars(str(ep.get("body_example", "")).strip_edges())
		if body_ex != "":
			lines.append("Пример тела запроса:")
			lines.append(fence + "json")
			lines.append(body_ex)
			lines.append(fence)
	lines.append("")
	return "\n".join(lines)

func write_api_markdown_doc(api_dict: Dictionary) -> Dictionary:
	var target: String = get_effective_md_path(api_dict)
	if McpManager.is_remote_url(target):
		return {"ok": false, "path": target, "error": "Указана внешняя веб-ссылка — локальный .md не перезаписывается"}
	var resolved: String = McpManager.resolve_local_md_path(target)
	if resolved == "":
		return {"ok": false, "path": "", "error": "Некорректный путь .md"}
	var parent_dir: String = resolved.get_base_dir()
	if parent_dir != "":
		DirAccess.make_dir_recursive_absolute(parent_dir)
	var f: FileAccess = FileAccess.open(resolved, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "path": resolved, "error": "Не удалось записать .md: " + resolved}
	var doc_txt: String = generate_markdown_doc(api_dict)
	f.store_string(doc_txt)
	f.close()
	api_dict["md_source_cache"] = doc_txt
	save_apis()
	return {"ok": true, "path": resolved, "error": ""}

func load_api_md_source(tree: SceneTree, api_id: String) -> Dictionary:
	var api_d: Dictionary = get_api(api_id)
	if api_d.is_empty():
		return {"ok": false, "content": "", "resolved": "", "error": "API не найден"}
	var src: String = get_effective_md_path(api_d)
	var res: Dictionary = await McpManager.fetch_markdown_source(tree, src)
	if bool(res.get("ok", false)):
		api_d["md_source_cache"] = str(res.get("content", ""))
		save_apis()
	return res

func has_active_apis() -> bool:
	return get_active_count() > 0

func get_active_count() -> int:
	var count: int = 0
	for a in apis:
		if not bool(a.get("enabled", false)):
			continue
		if str(a.get("base_url", "")).strip_edges() == "":
			continue
		var eps: Variant = a.get("endpoints", [])
		if eps is Array and (eps as Array).size() > 0:
			count += 1
	return count

func find_api_and_endpoint(server_id: String, tool_name: String) -> Dictionary:
	var clean_sid: String = server_id.trim_prefix("api:")
	var low_tool: String = tool_name.strip_edges().to_lower()
	if clean_sid != "":
		var api_d: Dictionary = get_api(clean_sid)
		if not api_d.is_empty() and bool(api_d.get("enabled", false)):
			var eps: Array = api_d.get("endpoints", [])
			for ep_var in eps:
				if ep_var is Dictionary:
					var ep: Dictionary = ep_var
					if str(ep.get("name", "")).to_lower() == low_tool or str(ep.get("id", "")) == tool_name:
						return {"api": api_d, "endpoint": ep}
	for a in apis:
		if not bool(a.get("enabled", false)):
			continue
		var eps: Array = a.get("endpoints", [])
		for ep_var in eps:
			if ep_var is Dictionary:
				var ep: Dictionary = ep_var
				if str(ep.get("name", "")).to_lower() == low_tool or str(ep.get("id", "")) == tool_name:
					return {"api": a, "endpoint": ep}
	return {}

func build_agent_system_prompt() -> String:
	var active: Array[Dictionary] = []
	for a in apis:
		if not bool(a.get("enabled", false)):
			continue
		if str(a.get("base_url", "")).strip_edges() == "":
			continue
		var eps: Variant = a.get("endpoints", [])
		if eps is Array and (eps as Array).size() > 0:
			active.append(a)
	if active.is_empty():
		return ""

	var bt: String = String.chr(96)
	var fence: String = bt + bt + bt
	var lines: Array[String] = [
		"ПОДКЛЮЧЁННЫЕ ПОЛЬЗОВАТЕЛЬСКИЕ REST API:",
		"Ты можешь вызывать настроенные REST API так же, как MCP-инструменты, выводя блок:",
		fence + "mcp_call",
		"{\"serverId\": \"api:<API_ID>\", \"tool\": \"<имя_эндпоинта>\", \"arguments\": {\"path_params\": {}, \"query\": {}, \"body\": {}, \"headers\": {}}}",
		fence,
		"Передавай только нужные поля в arguments (path_params для {param} в пути, query для ?a=b, body для JSON-тела POST/PUT/PATCH).",
		"Секретные ключи и токены хранятся локально на устройстве пользователя и подставляются приложением автоматически. Тебе НИКОГДА не передаются их значения."
	]

	var var_names: Array[String] = get_var_names()
	if not var_names.is_empty():
		var placeholders: Array[String] = []
		for vn in var_names:
			placeholders.append("{{%s}}" % vn)
		lines.append("Доступные имена локальных переменных (подставляются приложением при выполнении): " + ", ".join(placeholders))

	for a in active:
		var aid: String = str(a.get("id", ""))
		lines.append("\n### Custom API \"%s\" (serverId: \"api:%s\")" % [str(a.get("name", "API")), aid])
		lines.append("Base URL: " + str(a.get("base_url", "")))
		var desc: String = str(a.get("description", "")).strip_edges()
		if desc != "":
			lines.append("Описание: " + desc)
		var md_src: String = str(a.get("md_source", "")).strip_edges()
		var md_body: String = ""
		if md_src != "":
			if not McpManager.is_remote_url(md_src):
				var lres: Dictionary = McpManager.read_local_markdown(md_src)
				if bool(lres.get("ok", false)):
					md_body = str(lres.get("content", "")).strip_edges()
				else:
					md_body = str(a.get("md_source_cache", "")).strip_edges()
			else:
				md_body = str(a.get("md_source_cache", "")).strip_edges()
		if md_body != "":
			lines.append("ДОКУМЕНТАЦИЯ ИЗ .MD (%s):\n%s" % [md_src, md_body.substr(0, 10000)])
		lines.append("Эндпоинты:")
		var eps: Array = a.get("endpoints", [])
		for ep_var in eps:
			if not (ep_var is Dictionary):
				continue
			var ep: Dictionary = ep_var
			var comm: String = str(ep.get("comment", "")).strip_edges()
			var comm_part: String = (" — " + comm) if comm != "" else ""
			lines.append("- %s%s%s (%s %s)%s" % [bt, str(ep.get("name", "")), bt, str(ep.get("method", "GET")), str(ep.get("path", "/")), comm_part])
			var body_ex: String = redact_vars(str(ep.get("body_example", "")).strip_edges())
			if body_ex != "":
				lines.append("  Пример JSON body: " + body_ex.replace("\n", " ").substr(0, 420))
	return "\n".join(lines)

func _method_to_enum(method_str: String) -> int:
	match method_str.to_upper():
		"POST": return HTTPClient.METHOD_POST
		"PUT": return HTTPClient.METHOD_PUT
		"PATCH": return HTTPClient.METHOD_PATCH
		"DELETE": return HTTPClient.METHOD_DELETE
		_: return HTTPClient.METHOD_GET

func execute_endpoint(tree: SceneTree, api_id: String, ep_id_or_name: String, call_args: Dictionary = {}) -> Dictionary:
	var api_d: Dictionary = get_api(api_id)
	if api_d.is_empty():
		return {"ok": false, "status": 0, "is_error": true, "output": "Custom API не найден", "redacted_request": {}}
	var ep: Dictionary = {}
	var low_ep: String = ep_id_or_name.strip_edges().to_lower()
	for ep_var in (api_d.get("endpoints", []) as Array):
		if ep_var is Dictionary:
			var d: Dictionary = ep_var
			if str(d.get("id", "")) == ep_id_or_name or str(d.get("name", "")).to_lower() == low_ep:
				ep = d
				break
	if ep.is_empty():
		return {"ok": false, "status": 0, "is_error": true, "output": "Эндпоинт не найден: " + ep_id_or_name, "redacted_request": {}}
	if tree == null or tree.root == null:
		return {"ok": false, "status": 0, "is_error": true, "output": "SceneTree недоступен", "redacted_request": {}}

	var base_url: String = str(api_d.get("base_url", "")).strip_edges().trim_suffix("/")
	var raw_path: String = str(ep.get("path", "/")).strip_edges()
	var path_params_var: Variant = call_args.get("path_params", {})
	var path_params: Dictionary = path_params_var if path_params_var is Dictionary else {}
	var p_re: RegEx = RegEx.create_from_string("\\{([A-Za-z0-9_\\-]+)\\}")
	var p_matches: Array[RegExMatch] = p_re.search_all(raw_path)
	for i in range(p_matches.size() - 1, -1, -1):
		var pm: RegExMatch = p_matches[i]
		var pname: String = pm.get_string(1)
		if path_params.has(pname):
			raw_path = raw_path.substr(0, pm.get_start()) + str(path_params[pname]).uri_encode() + raw_path.substr(pm.get_end())
		elif call_args.has(pname):
			raw_path = raw_path.substr(0, pm.get_start()) + str(call_args[pname]).uri_encode() + raw_path.substr(pm.get_end())

	var full_url_tpl: String = raw_path if McpManager.is_remote_url(raw_path) else (base_url + (raw_path if raw_path.begins_with("/") else ("/" + raw_path)))
	var query_var: Variant = call_args.get("query", {})
	if query_var is Dictionary and not (query_var as Dictionary).is_empty():
		var q_parts: Array[String] = []
		for qk_var in (query_var as Dictionary).keys():
			var qk: String = str(qk_var)
			var qv: String = str((query_var as Dictionary)[qk_var])
			q_parts.append("%s=%s" % [qk.uri_encode(), qv.uri_encode()])
		full_url_tpl += ("&" if full_url_tpl.contains("?") else "?") + "&".join(q_parts)

	var final_url: String = resolve_vars(full_url_tpl)
	if not McpManager.is_remote_url(final_url):
		return {"ok": false, "status": 0, "is_error": true, "output": "Некорректный итоговый URL (ожидается http:// или https://): " + redact_vars(final_url), "redacted_request": {}}

	# Merge headers: default -> endpoint -> call_args
	var header_map: Dictionary = {}
	for h_var in (api_d.get("default_headers", []) as Array):
		if h_var is Dictionary:
			var hk: String = str((h_var as Dictionary).get("key", "")).strip_edges()
			if hk != "":
				header_map[hk] = str((h_var as Dictionary).get("value", ""))
	for h_var in (ep.get("headers", []) as Array):
		if h_var is Dictionary:
			var hk: String = str((h_var as Dictionary).get("key", "")).strip_edges()
			if hk != "":
				header_map[hk] = str((h_var as Dictionary).get("value", ""))
	var extra_h: Variant = call_args.get("headers", {})
	if extra_h is Dictionary:
		for hk_var in (extra_h as Dictionary).keys():
			var hk: String = str(hk_var).strip_edges()
			if hk != "":
				header_map[hk] = str((extra_h as Dictionary)[hk_var])

	var method_str: String = str(ep.get("method", "GET")).to_upper()
	var body_str: String = ""
	if method_str != "GET":
		if call_args.has("body"):
			var bv: Variant = call_args["body"]
			body_str = bv if bv is String else JSON.stringify(McpManager.normalize_json_numbers(bv))
		else:
			body_str = str(ep.get("body_example", "")).strip_edges()
	var resolved_body: String = resolve_vars(body_str)

	var has_ct: bool = false
	var req_headers: PackedStringArray = PackedStringArray(["User-Agent: mwai-playground/0.5.6"])
	var redacted_headers: Dictionary = {}
	for hk_var in header_map.keys():
		var hk: String = str(hk_var)
		var raw_hv: String = str(header_map[hk_var])
		if hk.to_lower() == "content-type":
			has_ct = true
		var resolved_hv: String = resolve_vars(raw_hv)
		req_headers.append("%s: %s" % [hk, resolved_hv])
		var low_hk: String = hk.to_lower()
		if low_hk.contains("auth") or low_hk.contains("token") or low_hk.contains("key") or low_hk.contains("secret") or low_hk.contains("cookie"):
			redacted_headers[hk] = redact_vars(raw_hv) if raw_hv.contains("{{") else "•••"
		else:
			redacted_headers[hk] = redact_vars(raw_hv)
	if not has_ct and resolved_body != "":
		req_headers.append("Content-Type: application/json")
		redacted_headers["Content-Type"] = "application/json"

	var redacted_req: Dictionary = {
		"method": method_str,
		"url": redact_vars(full_url_tpl),
		"headers": redacted_headers
	}
	if body_str != "":
		redacted_req["body"] = redact_vars(body_str)

	var req: HTTPRequest = HTTPRequest.new()
	req.accept_gzip = true
	req.timeout = REQUEST_TIMEOUT_SEC
	req.body_size_limit = MAX_RESPONSE_BYTES
	req.max_redirects = 5
	tree.root.add_child(req)

	var req_err: int = req.request(final_url, req_headers, _method_to_enum(method_str), resolved_body)
	if req_err != OK:
		req.queue_free()
		return {"ok": false, "status": 0, "is_error": true, "output": "Ошибка запуска HTTPRequest (код %d)" % req_err, "redacted_request": redacted_req}

	var completed: Array = await req.request_completed
	req.queue_free()

	var result_code: int = int(completed[0])
	var status_code: int = int(completed[1])
	var body_bytes: PackedByteArray = completed[3]

	if result_code != HTTPRequest.RESULT_SUCCESS:
		var net_err: String = "Таймаут запроса к Custom API" if result_code == HTTPRequest.RESULT_TIMEOUT else ("Сетевая ошибка HTTPRequest (result=%d, HTTP %d)" % [result_code, status_code])
		return {"ok": false, "status": status_code, "is_error": true, "output": net_err, "redacted_request": redacted_req}

	if body_bytes.size() >= 2 and body_bytes[0] == 0x1F and body_bytes[1] == 0x8B:
		var unzipped: PackedByteArray = body_bytes.decompress_dynamic(MAX_RESPONSE_BYTES, FileAccess.COMPRESSION_GZIP)
		if unzipped.size() > 0:
			body_bytes = unzipped

	var raw_text: String = redact_vars(body_bytes.get_string_from_utf8())
	var parsed_out: Variant = JSON.parse_string(raw_text)
	var pretty_out: String = JSON.stringify(parsed_out, "  ") if (parsed_out is Dictionary or parsed_out is Array) else raw_text
	var is_ok: bool = status_code >= 200 and status_code < 300
	var final_out: String = ("HTTP %d\n%s" % [status_code, pretty_out]) if not is_ok else (pretty_out if pretty_out != "" else ("HTTP %d (пустой ответ)" % status_code))
	return {
		"ok": is_ok,
		"status": status_code,
		"is_error": not is_ok,
		"output": final_out,
		"redacted_request": redacted_req
	}

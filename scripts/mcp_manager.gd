class_name McpManager
extends RefCounted

const CONFIG_PATH: String = "user://mcp_servers.json"
const REQUEST_TIMEOUT_SEC: float = 25.0
const MAX_RESPONSE_BYTES: int = 4194304
const MAX_MD_BYTES: int = 262144

var global_enabled: bool = true
var servers: Array[Dictionary] = []
var _sessions: Dictionary = {}
var _proto_versions: Dictionary = {}

func _init() -> void:
	load_servers()

func load_servers() -> void:
	servers.clear()
	global_enabled = true
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Array:
		for item_var in (parsed as Array):
			if item_var is Dictionary:
				servers.append(_normalize_server(item_var as Dictionary))
	elif parsed is Dictionary:
		var pd: Dictionary = parsed as Dictionary
		global_enabled = bool(pd.get("global_enabled", true))
		var arr_v: Variant = pd.get("servers", [])
		if arr_v is Array:
			for item_var in (arr_v as Array):
				if item_var is Dictionary:
					servers.append(_normalize_server(item_var as Dictionary))

var remote_readonly: bool = false

func export_remote_view() -> Dictionary:
	var safe_s: Array = []
	for s in servers:
		var tools_arr: Array = s.get("tools", []) if s.get("tools", []) is Array else []
		var t_brief: Array = []
		for tv in tools_arr:
			if tv is Dictionary:
				t_brief.append({"name": str((tv as Dictionary).get("name", "")), "description": str((tv as Dictionary).get("description", "")).substr(0, 120)})
		safe_s.append({
			"id": str(s.get("id", "")),
			"name": str(s.get("name", "")),
			"url": str(s.get("url", "")),
			"enabled": bool(s.get("enabled", true)),
			"tools": t_brief,
			"last_status": str(s.get("last_status", ""))
		})
	return {"global_enabled": global_enabled, "servers": safe_s}

func backup_local_view() -> Dictionary:
	return {"global_enabled": global_enabled, "servers": servers.duplicate(true)}

func apply_remote_view(data: Dictionary) -> void:
	remote_readonly = true
	global_enabled = bool(data.get("global_enabled", true))
	servers.clear()
	var rv: Variant = data.get("servers", [])
	if rv is Array:
		for sv in (rv as Array):
			if sv is Dictionary:
				servers.append(_normalize_server(sv as Dictionary))

func restore_local_view(backup: Dictionary) -> void:
	remote_readonly = false
	if backup.is_empty():
		return
	global_enabled = bool(backup.get("global_enabled", true))
	servers.clear()
	var bv: Variant = backup.get("servers", [])
	if bv is Array:
		for sv in (bv as Array):
			if sv is Dictionary:
				servers.append((sv as Dictionary).duplicate(true))

func save_servers() -> void:
	if remote_readonly:
		return
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f == null:
		return
	var payload: Dictionary = {"global_enabled": global_enabled, "servers": servers}
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()

func set_global_enabled(v: bool) -> void:
	global_enabled = v
	save_servers()

func set_server_enabled(server_id: String, v: bool) -> void:
	for s in servers:
		if str(s.get("id", "")) == server_id:
			s["enabled"] = v
			save_servers()
			return

func get_servers_summary() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in servers:
		var tv: Variant = s.get("tools", [])
		var t_cnt: int = (tv as Array).size() if tv is Array else 0
		out.append({
			"id": str(s.get("id", "")),
			"name": str(s.get("name", "MCP")),
			"enabled": bool(s.get("enabled", false)),
			"tools_count": t_cnt
		})
	return out

func _normalize_server(d: Dictionary) -> Dictionary:
	var raw_tools: Variant = d.get("tools", [])
	var tools_arr: Array = raw_tools if raw_tools is Array else []
	var raw_info: Variant = d.get("server_info", {})
	var info_dict: Dictionary = raw_info if raw_info is Dictionary else {}
	return {
		"id": str(d.get("id", "mcp_" + str(Time.get_ticks_msec()))),
		"name": str(d.get("name", "MCP Сервис")),
		"url": str(d.get("url", "")).strip_edges(),
		"auth_token": str(d.get("auth_token", "")),
		"enabled": bool(d.get("enabled", true)),
		"instructions": str(d.get("instructions", "")),
		"instructions_source": str(d.get("instructions_source", "")).strip_edges(),
		"instructions_source_cache": str(d.get("instructions_source_cache", "")),
		"self_learning": bool(d.get("self_learning", false)),
		"tools": tools_arr,
		"server_info": info_dict,
		"protocol_version": str(d.get("protocol_version", "2025-03-26"))
	}

func add_server(srv_name: String = "", srv_url: String = "", srv_instructions: String = "", srv_md_source: String = "") -> Dictionary:
	var sid: String = "mcp_%d_%d" % [Time.get_unix_time_from_system(), randi() % 9999]
	var entry: Dictionary = _normalize_server({
		"id": sid,
		"name": srv_name if srv_name.strip_edges() != "" else ("MCP Сервис %d" % (servers.size() + 1)),
		"url": srv_url.strip_edges(),
		"auth_token": "",
		"enabled": true,
		"instructions": srv_instructions,
		"instructions_source": srv_md_source.strip_edges(),
		"instructions_source_cache": "",
		"self_learning": false,
		"tools": []
	})
	servers.append(entry)
	save_servers()
	return entry

func get_server_by_id(server_id: String) -> Dictionary:
	for s in servers:
		if str(s.get("id", "")) == server_id:
			return s
	return {}

func remove_server(server_id: String) -> void:
	for i in range(servers.size() - 1, -1, -1):
		if str(servers[i].get("id", "")) == server_id:
			servers.remove_at(i)
	_sessions.erase(server_id)
	_proto_versions.erase(server_id)
	save_servers()

static func is_server_self_learning_active(srv: Dictionary) -> bool:
	if not bool(srv.get("self_learning", false)):
		return false
	var md_src: String = str(srv.get("instructions_source", "")).strip_edges()
	var md_cache: String = str(srv.get("instructions_source_cache", "")).strip_edges()
	return md_src == "" and md_cache == ""

func get_server(server_id: String) -> Dictionary:
	for s in servers:
		if str(s.get("id", "")) == server_id:
			return s
	return {}

static func is_remote_url(raw: String) -> bool:
	var low: String = raw.strip_edges().to_lower()
	return low.begins_with("http://") or low.begins_with("https://")

static func normalize_md_url(raw_url: String) -> String:
	var u: String = raw_url.strip_edges()
	var gh_re: RegEx = RegEx.create_from_string("^https?://(?:www\\.)?github\\.com/([^/]+)/([^/]+)/blob/(.+)$")
	var gh_m: RegExMatch = gh_re.search(u)
	if gh_m != null:
		return "https://raw.githubusercontent.com/%s/%s/%s" % [gh_m.get_string(1), gh_m.get_string(2), gh_m.get_string(3)]
	var gl_re: RegEx = RegEx.create_from_string("^https?://([^/]*gitlab[^/]*)/(.+?)/-/blob/(.+)$")
	var gl_m: RegExMatch = gl_re.search(u)
	if gl_m != null:
		return "https://%s/%s/-/raw/%s" % [gl_m.get_string(1), gl_m.get_string(2), gl_m.get_string(3)]
	return u

static func resolve_local_md_path(raw_path: String) -> String:
	var p: String = raw_path.strip_edges()
	if (p.begins_with("\"") and p.ends_with("\"")) or (p.begins_with("'") and p.ends_with("'")):
		p = p.substr(1, p.length() - 2).strip_edges()
	if p == "":
		return ""
	if p.begins_with("user://") or p.begins_with("res://") or p.is_absolute_path():
		return p
	var exe_dir: String = OS.get_executable_path().get_base_dir()
	var exe_candidate: String = exe_dir.path_join(p)
	if FileAccess.file_exists(exe_candidate):
		return exe_candidate
	var user_candidate: String = ProjectSettings.globalize_path("user://").path_join(p)
	if FileAccess.file_exists(user_candidate):
		return user_candidate
	return exe_candidate

static func read_local_markdown(raw_path: String) -> Dictionary:
	var resolved: String = resolve_local_md_path(raw_path)
	if resolved == "":
		return {"ok": false, "content": "", "resolved": "", "error": "Путь к файлу не указан"}
	if not FileAccess.file_exists(resolved):
		return {"ok": false, "content": "", "resolved": resolved, "error": "Локальный файл не найден: " + resolved}
	var f: FileAccess = FileAccess.open(resolved, FileAccess.READ)
	if f == null:
		return {"ok": false, "content": "", "resolved": resolved, "error": "Не удалось открыть файл: " + resolved}
	var txt: String = f.get_as_text()
	f.close()
	var bom: String = String.chr(0xFEFF)
	txt = txt.trim_prefix(bom)
	if txt.length() > MAX_MD_BYTES:
		txt = txt.substr(0, MAX_MD_BYTES)
	return {"ok": true, "content": txt, "resolved": resolved, "error": ""}

static func fetch_markdown_source(tree: SceneTree, raw_source: String) -> Dictionary:
	var src: String = raw_source.strip_edges()
	if src == "":
		return {"ok": false, "content": "", "resolved": "", "error": "Укажите локальный путь к .md или прямую ссылку http(s)://"}
	if not is_remote_url(src):
		return read_local_markdown(src)
	if tree == null or tree.root == null:
		return {"ok": false, "content": "", "resolved": src, "error": "SceneTree недоступен"}

	var target_url: String = normalize_md_url(src)
	var headers: PackedStringArray = PackedStringArray([
		"Accept: text/markdown, text/plain, */*",
		"User-Agent: mwai-playground/0.5.6"
	])
	var req: HTTPRequest = HTTPRequest.new()
	req.accept_gzip = true
	req.timeout = 15.0
	req.body_size_limit = MAX_MD_BYTES
	req.max_redirects = 5
	tree.root.add_child(req)

	var req_err: int = req.request(target_url, headers, HTTPClient.METHOD_GET)
	if req_err != OK:
		req.queue_free()
		return {"ok": false, "content": "", "resolved": target_url, "error": "Ошибка HTTPRequest (код %d)" % req_err}

	var completed: Array = await req.request_completed
	req.queue_free()

	var result_code: int = int(completed[0])
	var status_code: int = int(completed[1])
	var body_bytes: PackedByteArray = completed[3]

	if result_code != HTTPRequest.RESULT_SUCCESS:
		var net_err: String = "Таймаут загрузки .md" if result_code == HTTPRequest.RESULT_TIMEOUT else ("Сетевая ошибка загрузки .md (result=%d, HTTP %d)" % [result_code, status_code])
		return {"ok": false, "content": "", "resolved": target_url, "error": net_err}
	if status_code < 200 or status_code >= 300:
		return {"ok": false, "content": "", "resolved": target_url, "error": "Сервер вернул HTTP %d" % status_code}

	if body_bytes.size() >= 2 and body_bytes[0] == 0x1F and body_bytes[1] == 0x8B:
		var unzipped: PackedByteArray = body_bytes.decompress_dynamic(MAX_MD_BYTES, FileAccess.COMPRESSION_GZIP)
		if unzipped.size() > 0:
			body_bytes = unzipped

	var bom: String = String.chr(0xFEFF)
	var txt: String = body_bytes.get_string_from_utf8().trim_prefix(bom)
	return {"ok": true, "content": txt, "resolved": target_url, "error": ""}

func load_server_md_instructions(tree: SceneTree, server_id: String) -> Dictionary:
	var srv: Dictionary = get_server(server_id)
	if srv.is_empty():
		return {"ok": false, "content": "", "resolved": "", "error": "MCP-сервер не найден"}
	var src: String = str(srv.get("instructions_source", "")).strip_edges()
	var res: Dictionary = await fetch_markdown_source(tree, src)
	if bool(res.get("ok", false)):
		srv["instructions_source_cache"] = str(res.get("content", ""))
		save_servers()
	return res

func has_active_tools() -> bool:
	return get_active_count() > 0

func get_active_count() -> int:
	if not global_enabled:
		return 0
	var count: int = 0
	for s in servers:
		if not bool(s.get("enabled", false)):
			continue
		if str(s.get("url", "")).strip_edges() == "":
			continue
		var tools_var: Variant = s.get("tools", [])
		if tools_var is Array and (tools_var as Array).size() > 0:
			count += 1
	return count

func find_server_for_call(server_id: String, tool_name: String) -> Dictionary:
	if not global_enabled:
		return {}
	if server_id != "":
		var exact: Dictionary = get_server(server_id)
		if not exact.is_empty() and bool(exact.get("enabled", false)):
			return exact
	for s in servers:
		if not bool(s.get("enabled", false)):
			continue
		var tools_var: Variant = s.get("tools", [])
		if tools_var is Array:
			for t_var in (tools_var as Array):
				if t_var is Dictionary and str((t_var as Dictionary).get("name", "")) == tool_name:
					return s
	for s in servers:
		if bool(s.get("enabled", false)) and str(s.get("url", "")).strip_edges() != "":
			return s
	return {}

func _describe_schema_node(node: Dictionary, depth: int = 0) -> String:
	var raw_type: Variant = node.get("type", "")
	var type_str: String = ""
	if raw_type is Array:
		var t_parts: Array[String] = []
		for rt in (raw_type as Array):
			t_parts.append(str(rt))
		type_str = "|".join(t_parts)
	elif raw_type != null:
		type_str = str(raw_type)

	var enum_str: String = ""
	var enum_var: Variant = node.get("enum", null)
	if enum_var is Array and (enum_var as Array).size() > 0:
		var e_parts: Array[String] = []
		var e_arr: Array = enum_var as Array
		for i in range(mini(12, e_arr.size())):
			e_parts.append(JSON.stringify(e_arr[i]))
		enum_str = " enum:[%s]" % ", ".join(e_parts)

	var def_str: String = ""
	if node.has("default"):
		def_str = " default:" + JSON.stringify(node.get("default"))

	var sub_props_var: Variant = node.get("properties", null)
	if (type_str.contains("object") or sub_props_var is Dictionary) and sub_props_var is Dictionary and depth < 2:
		var sub_props: Dictionary = sub_props_var as Dictionary
		if not sub_props.is_empty():
			var sub_req_var: Variant = node.get("required", [])
			var sub_req: Array = sub_req_var if sub_req_var is Array else []
			var inner_parts: Array[String] = []
			var count: int = 0
			for sk_var in sub_props.keys():
				if count >= 10:
					break
				count += 1
				var sk: String = str(sk_var)
				var sp_var: Variant = sub_props[sk_var]
				var sp: Dictionary = sp_var if sp_var is Dictionary else {}
				var s_mark: String = "*" if sub_req.has(sk) else ""
				inner_parts.append("%s%s: %s" % [sk, s_mark, _describe_schema_node(sp, depth + 1)])
			return "{%s}%s" % [", ".join(inner_parts), def_str]

	var items_var: Variant = node.get("items", null)
	if type_str.contains("array") and items_var is Dictionary and depth < 2:
		return "array<%s>%s%s" % [_describe_schema_node(items_var as Dictionary, depth + 1), enum_str, def_str]

	var base_t: String = type_str if type_str != "" else ("enum" if enum_str != "" else "any")
	return "%s%s%s" % [base_t, enum_str, def_str]

func _summarize_tool_params(tool: Dictionary) -> String:
	var schema_var: Variant = tool.get("inputSchema", {})
	if not (schema_var is Dictionary):
		return "(без параметров)"
	var schema: Dictionary = schema_var
	var props_var: Variant = schema.get("properties", {})
	if not (props_var is Dictionary) or (props_var as Dictionary).is_empty():
		return "(без параметров)"
	var props: Dictionary = props_var
	var req_var: Variant = schema.get("required", [])
	var req_arr: Array = req_var if req_var is Array else []
	var parts: Array[String] = []
	for key_var in props.keys():
		var k: String = str(key_var)
		var p_var: Variant = props[key_var]
		var p: Dictionary = p_var if p_var is Dictionary else {}
		var shape: String = _describe_schema_node(p, 0)
		var req_mark: String = "*" if req_arr.has(k) else ""
		var desc: String = str(p.get("description", "")).strip_edges()
		if desc.length() > 220:
			desc = desc.substr(0, 220) + "..."
		var desc_part: String = (": " + desc) if desc != "" else ""
		parts.append("%s%s (%s)%s" % [k, req_mark, shape, desc_part])
	return "; ".join(parts)

func build_agent_system_prompt() -> String:
	if not global_enabled:
		return ""
	var active: Array[Dictionary] = []
	for s in servers:
		if not bool(s.get("enabled", false)):
			continue
		if str(s.get("url", "")).strip_edges() == "":
			continue
		var tools_var: Variant = s.get("tools", [])
		if tools_var is Array and (tools_var as Array).size() > 0:
			active.append(s)
	if active.is_empty():
		return ""

	var bt: String = String.chr(96)
	var fence: String = bt + bt + bt
	var lines: Array[String] = [
		"=== ВНЕШНИЕ MCP-СЕРВЕРЫ (относятся ТОЛЬКО к вызовам соответствующих MCP-инструментов, НЕ к AGENTS.md проекта) ===",
		"У пользователя подключены внешние MCP-сервисы. Если запрос пользователя требует данных или действий из подключённого сервиса, НЕ выдумывай ответ — вызови нужный инструмент. НЕ путай инструкции внешних MCP-серверов с файлом AGENTS.md проекта и его стандартным шаблоном.",
		"Если обычный вопрос не связан с MCP-сервисами, отвечай напрямую без вызова инструментов.",
		"СТРОГО соблюдай имена параметров, типы данных и допустимые значения (enum) из описания каждого инструмента. Не выдумывай вложенные объекты сортировки/фильтров, если в схеме указана строка или другой тип.",
		"",
		"Чтобы вызвать инструмент, выведи блок в точном формате:",
		fence + "mcp_call",
		"{\"serverId\": \"<ID сервиса>\", \"tool\": \"<имя инструмента>\", \"arguments\": { ... }}",
		fence,
		"ЗАПРЕЩЕНО оборачивать вызовы инструментов в HTML-теги <details>/<summary>, а также писать пустые фразы-обещания («Вызываю инструменты.», «Читаю...») без реального блока <mcp_call> в том же ответе.",
		"Опционально можно добавить поле \"extract\": {\"path\": \"...\", \"where\": {...}, \"search\": \"...\", \"fields\": [...], \"excludeFields\": [...], \"aggregate\": {...}} — система локально кодом вычленит нужный фрагмент из полного ответа без траты контекста.",
		"",
		"Система выполнит указанные вызовы и пришлёт сообщение [MCP_TOOL_RESULTS] с реальными ответами. После этого либо сделай следующий шаг, либо дай аккуратный итоговый ответ в Markdown.",
		"Если инструмент вернул ошибку валидации параметров — внимательно проверь схему параметров и исправь аргументы в следующем вызове.",
		"",
		"ПОДКЛЮЧЁННЫЕ MCP-СЕРВИСЫ:"
	]

	var learning_ids: Array[String] = []
	for s_chk in active:
		if is_server_self_learning_active(s_chk):
			learning_ids.append(str(s_chk.get("id", "")))
	if not learning_ids.is_empty():
		lines.append("")
		lines.append("САМООБУЧЕНИЕ MCP (для сервисов: %s):" % ", ".join(learning_ids))
		lines.append("Ты можешь добавлять новые проверенные правила, ПЕРЕЗАПИСЫВАТЬ устаревшие или УДАЛЯТЬ неактуальные заметки в самом конце ответа скрытым блоком (время и дата добавляются системой автоматически):")
		lines.append(fence + "mcp_learn")
		lines.append("{\"serverId\": \"<ID сервиса>\", \"action\": \"add|update|delete\", \"section\": \"rules|errors\", \"match\": \"фрагмент старого правила для update/delete\", \"note\": \"Краткое проверенное правило (1-2 предложения)\"}")
		lines.append(fence)
		lines.append("Используй action=\"update\" с match, если правило устарело или уточнилось; action=\"delete\" с match, если старая заметка больше не верна; section=\"errors\" — только для повторяемых ошибок формирования вызова (неверные поля/типы/enum). Не сохраняй разовые данные и секреты.")
	for s in active:
		var learn_tag: String = " [самообучение ВКЛ]" if is_server_self_learning_active(s) else ""
		lines.append("\n### Сервис \"%s\" (serverId: \"%s\")%s" % [str(s.get("name", "MCP")), str(s.get("id", "")), learn_tag])
		var instr: String = str(s.get("instructions", "")).strip_edges()
		if instr != "":
			lines.append("ОБЯЗАТЕЛЬНЫЕ ИНСТРУКЦИИ ПОЛЬЗОВАТЕЛЯ ДЛЯ ЭТОГО MCP:\n" + instr)
		var md_src: String = str(s.get("instructions_source", "")).strip_edges()
		var md_body: String = ""
		if md_src != "" and not is_remote_url(md_src):
			var local_res: Dictionary = read_local_markdown(md_src)
			if bool(local_res.get("ok", false)):
				md_body = str(local_res.get("content", "")).strip_edges()
			else:
				md_body = str(s.get("instructions_source_cache", "")).strip_edges()
		else:
			md_body = str(s.get("instructions_source_cache", "")).strip_edges()
		if md_body != "":
			lines.append("ИНСТРУКЦИЯ ИЗ MARKDOWN (%s):\n%s" % [md_src if md_src != "" else "загруженный .md", md_body.substr(0, 12000)])
		lines.append("Доступные инструменты:")
		var tools_arr: Array = s.get("tools", [])
		for t_var in tools_arr:
			if not (t_var is Dictionary):
				continue
			var t: Dictionary = t_var
			var t_name: String = str(t.get("name", ""))
			var t_desc: String = str(t.get("description", "")).strip_edges()
			if t_desc.length() > 260:
				t_desc = t_desc.substr(0, 260) + "..."
			var desc_s: String = (" — " + t_desc) if t_desc != "" else ""
			lines.append("- %s%s%s%s\n  Параметры: %s" % [bt, t_name, bt, desc_s, _summarize_tool_params(t)])
	return "\n".join(lines)

static func normalize_json_numbers(val: Variant) -> Variant:
	if val is float:
		var fv: float = val
		if not is_nan(fv) and not is_inf(fv) and absf(fv) <= 9007199254740991.0 and fv == floor(fv):
			return int(fv)
		return fv
	if val is Dictionary:
		var out_d: Dictionary = {}
		for k in (val as Dictionary).keys():
			out_d[k] = normalize_json_numbers((val as Dictionary)[k])
		return out_d
	if val is Array:
		var out_a: Array = []
		for item in (val as Array):
			out_a.append(normalize_json_numbers(item))
		return out_a
	return val

func _escape_raw_newlines_in_json_strings(s: String) -> String:
	var out: PackedStringArray = PackedStringArray()
	var in_str: bool = false
	var esc: bool = false
	var n: int = s.length()
	for i in range(n):
		var ch: String = s.substr(i, 1)
		if in_str:
			if esc:
				out.append(ch)
				esc = false
			elif ch == "\\":
				out.append(ch)
				esc = true
			elif ch == "\"":
				out.append(ch)
				in_str = false
			elif ch == "\n":
				out.append("\\n")
			elif ch == "\r":
				continue
			elif ch == "\t":
				out.append("\\t")
			else:
				out.append(ch)
		else:
			if ch == "\"":
				in_str = true
			out.append(ch)
	return "".join(out)

func _repair_invalid_json_escapes(s: String) -> String:
	var out: PackedStringArray = PackedStringArray()
	var in_str: bool = false
	var n: int = s.length()
	var i: int = 0
	while i < n:
		var ch: String = s.substr(i, 1)
		if in_str:
			if ch == "\\":
				if i + 1 < n:
					var nxt: String = s.substr(i + 1, 1)
					if nxt in ["\"", "\\", "/", "b", "f", "n", "r", "t", "u"]:
						out.append(ch)
						out.append(nxt)
						i += 2
						continue
					else:
						# Автопочинка невалидных escape-последовательностей вроде \. \d \s C:\Users
						out.append("\\\\")
						out.append(nxt)
						i += 2
						continue
				else:
					out.append("\\\\")
					i += 1
					continue
			elif ch == "\"":
				in_str = false
				out.append(ch)
			else:
				out.append(ch)
		else:
			if ch == "\"":
				in_str = true
			out.append(ch)
		i += 1
	return "".join(out)

func _try_parse_call_json_variant(raw_json: String) -> Variant:
	var s: String = raw_json.strip_edges()
	if s == "":
		return null
	# Снимаем случайные внутренние markdown-фенсы (```json ... ```) внутри <mcp_call>
	if s.begins_with("```"):
		var nl_idx: int = s.find("\n")
		if nl_idx != -1:
			s = s.substr(nl_idx + 1).strip_edges()
		if s.ends_with("```"):
			s = s.substr(0, s.length() - 3).strip_edges()
	# Снимаем гибридные обёртки вида <function=mcp_call> <parameter=server":"project"{"tool":...} </>
	var prefix_server: String = ""
	if not s.begins_with("{") and not s.begins_with("["):
		var first_b: int = s.find("{")
		var first_a: int = s.find("[")
		var start_j: int = -1
		if first_b != -1 and (first_a == -1 or first_b < first_a):
			start_j = first_b
		elif first_a != -1:
			start_j = first_a
		if start_j > 0:
			var head_prefix: String = s.substr(0, start_j)
			var re_ps: RegEx = RegEx.create_from_string("(?i)server[\\x22\\x27\\s:=<>]+([a-z0-9_\\-]+)")
			var m_ps: RegExMatch = re_ps.search(head_prefix)
			if m_ps != null:
				prefix_server = m_ps.get_string(1).strip_edges()
			s = s.substr(start_j).strip_edges()
			var close_ch_j: String = "}" if s.begins_with("{") else "]"
			var last_j: int = s.rfind(close_ch_j)
			if last_j > 0:
				s = s.substr(0, last_j + 1).strip_edges()
	var inject_srv: Callable = func(v: Variant) -> Variant:
		if prefix_server == "" or v == null:
			return v
		if v is Dictionary:
			var d: Dictionary = v as Dictionary
			if not d.has("server") and not d.has("serverId") and not d.has("server_id"):
				d["server"] = prefix_server
			return d
		elif v is Array:
			for el in (v as Array):
				if el is Dictionary:
					var ed: Dictionary = el as Dictionary
					if not ed.has("server") and not ed.has("serverId") and not ed.has("server_id"):
						ed["server"] = prefix_server
		return v
	if (s.begins_with("{") or s.begins_with("[")) and JSON.parse_string(s) == null:
		var bal_open: String = s.substr(0, 1)
		var bal_close: String = "]" if bal_open == "[" else "}"
		var b_depth: int = 0
		var b_in_str: bool = false
		var b_esc: bool = false
		var b_end: int = -1
		for b_idx in range(s.length()):
			var b_ch: String = s.substr(b_idx, 1)
			if b_in_str:
				if b_esc:
					b_esc = false
				elif b_ch == "\\":
					b_esc = true
				elif b_ch == "\"":
					b_in_str = false
			else:
				if b_ch == "\"":
					b_in_str = true
				elif b_ch == bal_open:
					b_depth += 1
				elif b_ch == bal_close:
					b_depth -= 1
					if b_depth == 0:
						b_end = b_idx + 1
						break
		if b_end > 0 and b_end < s.length():
			var tail_after_bal: String = s.substr(b_end).strip_edges()
			if tail_after_bal != "" and not tail_after_bal.begins_with("{") and not tail_after_bal.begins_with("["):
				s = s.substr(0, b_end).strip_edges()
	var parsed: Variant = JSON.parse_string(s)
	if parsed != null:
		return inject_srv.call(parsed)
	# Исправляем висячие запятые перед } или ] и случайные переносы строк
	var re_trail: RegEx = RegEx.create_from_string(",\\s*([\\}\\]])")
	var fixed: String = re_trail.sub(s, "$1", true)
	parsed = JSON.parse_string(fixed)
	if parsed != null:
		return inject_srv.call(parsed)
	# Экранируем буквальные переносы строк/табы внутри JSON-строк (часто при записи файлов)
	var fixed_nl: String = _escape_raw_newlines_in_json_strings(fixed)
	if fixed_nl != fixed:
		parsed = JSON.parse_string(fixed_nl)
		if parsed != null:
			return inject_srv.call(parsed)
		fixed = fixed_nl
	# Чиним невалидные JSON escape-последовательности (\. \d в регулярках, C:\Users в путях)
	var fixed_esc: String = _repair_invalid_json_escapes(fixed)
	if fixed_esc != fixed:
		parsed = JSON.parse_string(fixed_esc)
		if parsed != null:
			return inject_srv.call(parsed)
		fixed = fixed_esc
	# Если внутри одного блока несколько JSON-объектов подряд (по строкам)
	var multi: Array = []
	var pos: int = 0
	var flen: int = fixed.length()
	while pos < flen:
		var obj_s: int = fixed.find("{", pos)
		if obj_s == -1:
			break
		var depth: int = 0
		var in_str: bool = false
		var esc: bool = false
		var obj_e: int = -1
		for idx in range(obj_s, flen):
			var ch: String = fixed.substr(idx, 1)
			if in_str:
				if esc:
					esc = false
				elif ch == "\\":
					esc = true
				elif ch == "\"":
					in_str = false
			else:
				if ch == "\"":
					in_str = true
				elif ch == "{":
					depth += 1
				elif ch == "}":
					depth -= 1
					if depth == 0:
						obj_e = idx + 1
						break
		if obj_e > obj_s:
			var one: Variant = JSON.parse_string(fixed.substr(obj_s, obj_e - obj_s))
			if one is Dictionary:
				multi.append(one)
			pos = obj_e
		else:
			break
	if not multi.is_empty():
		return inject_srv.call(multi)
	return null

func _infer_server_for_tool_name(tool_name: String) -> String:
	var low: String = tool_name.strip_edges().to_lower()
	if low == "":
		return ""
	if low == "project_run_command" or low == "run_command" or low.begins_with("git_") or low.begins_with("github_") or low.begins_with("ci_") or low in ["create_repo", "ci_status", "ci_wait", "ci_logs", "ci_screenshots"]:
		return "git"
	if low.begins_with("project_") or low in ["list_files", "read_file", "write_file", "edit_file", "delete_file", "search_text", "generate_icon", "inspect_image", "get_standard_agents_template"]:
		return "project"
	if low.begins_with("web_") or low in ["search_web", "fetch_url", "fetch_page", "search"]:
		return "web_search"
	for s_var in servers:
		if s_var is Dictionary:
			var srv: Dictionary = s_var
			if not bool(srv.get("enabled", false)):
				continue
			var tools_v: Variant = srv.get("tools", [])
			if tools_v is Array:
				for tv in (tools_v as Array):
					if tv is Dictionary and str((tv as Dictionary).get("name", "")).strip_edges().to_lower() == low:
						return str(srv.get("id", ""))
	return ""

func _trim_xml_param_value(raw_val: String) -> String:
	var v: String = raw_val.replace("\r\n", "\n")
	if v.begins_with("\n"):
		v = v.substr(1)
	if v.ends_with("\n"):
		v = v.substr(0, v.length() - 1)
	if not v.contains("\n"):
		return v.strip_edges()
	return v

func _try_parse_xml_function_call(raw_body: String) -> Variant:
	var s: String = raw_body.strip_edges()
	var s_low: String = s.to_lower()
	if s == "" or not (s_low.contains("<function") or s_low.contains("<invoke")):
		return null
	var re_fn: RegEx = RegEx.create_from_string("(?is)<(?:function|invoke)(?:\\s*=\\s*|\\s+(?:name|tool)\\s*=\\s*)[\\x22\\x27]?([a-zA-Z0-9_:\\.\\-]+)[\\x22\\x27]?\\s*>([\\s\\S]*?)(?:</(?:function|invoke)>|$)")
	var fn_matches: Array[RegExMatch] = re_fn.search_all(s)
	if fn_matches.is_empty():
		return null
	var re_param: RegEx = RegEx.create_from_string("(?is)<parameter(?:\\s*=\\s*|\\s+name\\s*=\\s*)[\\x22\\x27]?([a-zA-Z0-9_\\-]+)[\\x22\\x27]?\\s*>([\\s\\S]*?)</parameter>")
	var text_keys: Array[String] = ["content", "old_text", "new_text", "path", "file_path", "filepath", "file", "filename", "message", "command", "query", "svg", "overlay_svg", "url", "body", "note", "encoding", "branch", "remote", "remote_url", "repo", "repo_name", "new_name", "visibility", "action", "artifact_name", "save_svg_path", "base_image"]
	var out_items: Array = []
	for mf in fn_matches:
		var fn_name: String = mf.get_string(1).strip_edges()
		if fn_name == "":
			continue
		var fn_body: String = mf.get_string(2)
		var params: Dictionary = {}
		for mp in re_param.search_all(fn_body):
			var pk: String = mp.get_string(1).strip_edges()
			if pk == "":
				continue
			var pv_str: String = _trim_xml_param_value(mp.get_string(2))
			var pk_low: String = pk.to_lower()
			if pk_low in ["arguments", "args", "params", "parameters", "extract", "outputs", "files", "sizes", "base_crop"]:
				var parsed_sub: Variant = _try_parse_call_json_variant(pv_str)
				if parsed_sub != null:
					params[pk] = parsed_sub
				else:
					params[pk] = pv_str
			elif pk_low in text_keys:
				params[pk] = pv_str
			else:
				var trimmed_v: String = pv_str.strip_edges()
				if trimmed_v == "true":
					params[pk] = true
				elif trimmed_v == "false":
					params[pk] = false
				elif trimmed_v.is_valid_int():
					params[pk] = int(trimmed_v)
				elif trimmed_v.is_valid_float():
					params[pk] = float(trimmed_v)
				elif (trimmed_v.begins_with("{") and trimmed_v.ends_with("}")) or (trimmed_v.begins_with("[") and trimmed_v.ends_with("]")):
					var p_obj: Variant = JSON.parse_string(trimmed_v)
					params[pk] = p_obj if p_obj != null else pv_str
				else:
					params[pk] = pv_str
		var fn_low: String = fn_name.to_lower()
		if fn_low in ["mcp_call", "tool_call", "api_call"]:
			var inner_tool: String = str(params.get("tool", params.get("name", params.get("endpoint", "")))).strip_edges()
			var inner_srv: String = str(params.get("server", params.get("serverId", params.get("server_id", "")))).strip_edges()
			var inner_args: Variant = params.get("arguments", params.get("args", params.get("params", {})))
			if inner_tool != "":
				out_items.append({"server": inner_srv, "tool": inner_tool, "arguments": inner_args if inner_args is Dictionary else {}})
		else:
			var inferred_srv: String = _infer_server_for_tool_name(fn_name)
			out_items.append({"server": inferred_srv, "tool": fn_name, "arguments": params})
	if out_items.is_empty():
		return null
	return out_items

func _append_parsed_call_json(raw_json: String, kind: String, calls: Array[Dictionary]) -> void:
	var parsed: Variant = _try_parse_call_json_variant(raw_json)
	if parsed == null:
		parsed = _try_parse_xml_function_call(raw_json)
	var items: Array = []
	if parsed is Array:
		items = parsed as Array
	elif parsed is Dictionary:
		items.append(parsed)
	for item_var in items:
		if not (item_var is Dictionary):
			continue
		var item: Dictionary = item_var
		var t_name: String = str(item.get("tool", item.get("endpoint", item.get("name", "")))).strip_edges()
		if t_name == "":
			continue
		var sid: String = str(item.get("serverId", item.get("server", item.get("server_id", item.get("serverld", item.get("apiId", item.get("api_id", ""))))))) .strip_edges()
		if sid == "":
			sid = _infer_server_for_tool_name(t_name)
		if kind == "api_call" and sid != "" and not sid.begins_with("api:"):
			sid = "api:" + sid
		var args_var: Variant = item.get("arguments", item.get("args", item.get("params", item.get("parameters", {}))))
		if args_var is String:
			var parsed_as: Variant = JSON.parse_string(str(args_var))
			if parsed_as is Dictionary:
				args_var = parsed_as
		var norm_args: Variant = normalize_json_numbers(args_var) if args_var is Dictionary else {}
		var args: Dictionary = norm_args if norm_args is Dictionary else {}
		var extract_var: Variant = item.get("extract", item.get("filter", item.get("query", {})))
		var norm_extract: Variant = normalize_json_numbers(extract_var) if extract_var is Dictionary else {}
		var extract_dict: Dictionary = norm_extract if norm_extract is Dictionary else {}
		calls.append({
			"serverId": sid,
			"tool": t_name,
			"arguments": args,
			"extract": extract_dict
		})

func _find_unfenced_call_ranges(text: String) -> Array[Dictionary]:
	var ranges: Array[Dictionary] = []
	var re: RegEx = RegEx.create_from_string("(?im)(?:^|\\n)[ \\t]*(?:\\x60{0,2})(mcp_call|api_call|tool_call)(?:\\x60{0,2})[ \\t]*:?[ \\t]*\\r?\\n?[ \\t]*([\\[{])")
	var search_pos: int = 0
	var txt_len: int = text.length()
	while search_pos < txt_len:
		var m: RegExMatch = re.search(text, search_pos)
		if m == null:
			break
		var kind: String = m.get_string(1).to_lower()
		var json_start: int = m.get_end(0) - 1
		var open_ch: String = text.substr(json_start, 1)
		var close_ch: String = "]" if open_ch == "[" else "}"
		var depth: int = 0
		var in_str: bool = false
		var esc: bool = false
		var json_end: int = -1
		for idx in range(json_start, txt_len):
			var ch: String = text.substr(idx, 1)
			if in_str:
				if esc:
					esc = false
				elif ch == "\\":
					esc = true
				elif ch == "\"":
					in_str = false
			else:
				if ch == "\"":
					in_str = true
				elif ch == open_ch:
					depth += 1
				elif ch == close_ch:
					depth -= 1
					if depth == 0:
						json_end = idx + 1
						break
		if json_end > json_start:
			ranges.append({
				"start": m.get_start(0),
				"end": json_end,
				"kind": kind,
				"json": text.substr(json_start, json_end - json_start)
			})
			search_pos = json_end
		else:
			search_pos = m.get_end(0)
	return ranges

func extract_mcp_calls(text: String) -> Array[Dictionary]:
	var calls: Array[Dictionary] = []
	# 1) Fenced ```mcp_call / ```api_call / ```tool_call
	var re_fence: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60[ \\t]*(mcp_call|api_call|tool_call)\\b[^\\n]*\\n([\\s\\S]*?)\\x60\\x60\\x60")
	for m in re_fence.search_all(text):
		var kind: String = m.get_string(1).to_lower()
		var raw_json: String = m.get_string(2).strip_edges()
		if raw_json != "":
			_append_parsed_call_json(raw_json, kind, calls)
	var rest: String = re_fence.sub(text, "", true)
	# 2a) Парные внешние XML-теги целиком (JSON или нативный Qwen <function=...><parameter=...>)
	for tag_nm in ["tool_call", "mcp_call", "api_call"]:
		var re_pair: RegEx = RegEx.create_from_string("(?is)<" + tag_nm + "(?:\\s[^>]*)?>([\\s\\S]*?)</" + tag_nm + ">")
		for mp in re_pair.search_all(rest):
			var raw_p: String = mp.get_string(1).strip_edges()
			if raw_p != "":
				_append_parsed_call_json(raw_p, tag_nm, calls)
		rest = re_pair.sub(rest, "", true)
	# 2a-bb) Парные квадратные теги BBCode: [mcp_call]...[/mcp_call], [tool_call]...[/tool_call], [api_call]...[/api_call]
	for bb_nm in ["tool_call", "mcp_call", "api_call"]:
		var re_bb: RegEx = RegEx.create_from_string("(?is)\\[" + bb_nm + "(?:\\s[^\\]]*)?\\]([\\s\\S]*?)\\[/" + bb_nm + "\\]")
		for mb in re_bb.search_all(rest):
			var raw_b: String = mb.get_string(1).strip_edges()
			if raw_b != "":
				_append_parsed_call_json(raw_b, bb_nm, calls)
		rest = re_bb.sub(rest, "", true)
	# 2б) Гибридные XML-вызовы без внешнего закрывающего тега (<tool_call>...<function=...>...</invoke|function>)
	var re_xml: RegEx = RegEx.create_from_string("(?is)<(mcp_call|api_call|tool_call)(?:\\s[^>]*)?>([\\s\\S]*?)</(?:invoke|function)>")
	for mx in re_xml.search_all(rest):
		var kind_x: String = mx.get_string(1).to_lower()
		var raw_x: String = mx.get_string(2).strip_edges()
		if raw_x != "":
			_append_parsed_call_json(raw_x, kind_x, calls)
	rest = re_xml.sub(rest, "", true)
	# 2б-fn) Отдельные <function=TOOL>...</function> и <invoke name=TOOL>...</invoke> без обёртки <tool_call>
	var re_solo_fn: RegEx = RegEx.create_from_string("(?is)<(?:function|invoke)(?:\\s*=\\s*|\\s+(?:name|tool)\\s*=\\s*)[\\x22\\x27]?[a-zA-Z0-9_:\\.\\-]+[\\x22\\x27]?\\s*>[\\s\\S]*?</(?:function|invoke)>")
	for mfn in re_solo_fn.search_all(rest):
		var raw_fn: String = mfn.get_string(0).strip_edges()
		if raw_fn != "":
			_append_parsed_call_json(raw_fn, "tool_call", calls)
	rest = re_solo_fn.sub(rest, "", true)
	# 2в) Незакрытый тег <mcp_call>/<tool_call> или [mcp_call]/[tool_call] в конце ответа с завершённым JSON внутри
	var re_unclosed: RegEx = RegEx.create_from_string("(?is)(?:<|\\[)(mcp_call|api_call|tool_call)(?:\\s[^>\\]]*)?(?:>|\\])([\\s\\S]+)$")
	var mu: RegExMatch = re_unclosed.search(rest)
	if mu != null:
		var raw_u: String = mu.get_string(2).strip_edges()
		if raw_u.contains("{") and raw_u.contains("}"):
			var before_cnt: int = calls.size()
			_append_parsed_call_json(raw_u, mu.get_string(1).to_lower(), calls)
			if calls.size() > before_cnt:
				rest = rest.substr(0, mu.get_start(0))
	# 3) Unfenced fallback (mcp_call { ... })
	var unfenced: Array[Dictionary] = _find_unfenced_call_ranges(rest)
	for r in unfenced:
		_append_parsed_call_json(str(r.get("json", "")), str(r.get("kind", "mcp_call")), calls)
	return calls

func has_truncated_tool_call(text: String) -> bool:
	var low: String = text.to_lower()
	if not (low.contains("<tool_call") or low.contains("<mcp_call") or low.contains("<api_call") or low.contains("[tool_call") or low.contains("[mcp_call") or low.contains("[api_call") or low.contains("<function") or low.contains("<invoke") or low.contains("```mcp_call") or low.contains("```tool_call") or low.contains("```api_call")):
		return false
	var rest: String = text
	for tag_nm in ["tool_call", "mcp_call", "api_call"]:
		var re_pair: RegEx = RegEx.create_from_string("(?is)<" + tag_nm + "(?:\\s[^>]*)?>[\\s\\S]*?</" + tag_nm + ">")
		rest = re_pair.sub(rest, "", true)
		var re_bb: RegEx = RegEx.create_from_string("(?is)\\[" + tag_nm + "(?:\\s[^\\]]*)?\\][\\s\\S]*?\\[/" + tag_nm + "\\]")
		rest = re_bb.sub(rest, "", true)
	var re_solo_fn: RegEx = RegEx.create_from_string("(?is)<(?:function|invoke)(?:\\s*=\\s*|\\s+(?:name|tool)\\s*=\\s*)[^>]*>[\\s\\S]*?</(?:function|invoke)>")
	rest = re_solo_fn.sub(rest, "", true)
	var re_open_xml: RegEx = RegEx.create_from_string("(?is)(?:<|\\[)(?:mcp_call|api_call|tool_call)(?:\\s[^>\\]]*)?(?:>|\\])[\\s\\S]*$")
	if re_open_xml.search(rest) != null:
		return true
	var re_open_fn: RegEx = RegEx.create_from_string("(?is)<(?:function|invoke)(?:\\s*=\\s*|\\s+(?:name|tool)\\s*=\\s*)[^>]*>[\\s\\S]*$")
	if re_open_fn.search(rest) != null:
		return true
	var re_closed_fence: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60[ \\t]*(?:mcp_call|api_call|tool_call)\\b[^\\n]*\\n[\\s\\S]*?\\x60\\x60\\x60")
	var rest_f: String = re_closed_fence.sub(rest, "", true)
	var re_open_fence: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60[ \\t]*(?:mcp_call|api_call|tool_call)\\b[\\s\\S]*$")
	return re_open_fence.search(rest_f) != null

func has_unparsed_tool_call_block(text: String) -> bool:
	if has_truncated_tool_call(text):
		return true
	var re_closed: RegEx = RegEx.create_from_string("(?is)(?:<(?:mcp_call|tool_call|api_call)(?:\\s[^>]*)?>[\\s\\S]*?</(?:mcp_call|tool_call|api_call)>|\\[(?:mcp_call|tool_call|api_call)(?:\\s[^\\]]*)?\\][\\s\\S]*?\\[/(?:mcp_call|tool_call|api_call)\\]|\\x60\\x60\\x60[ \\t]*(?:mcp_call|tool_call|api_call)\\b[^\\n]*\\n[\\s\\S]*?\\x60\\x60\\x60|<(?:function|invoke)(?:\\s*=\\s*|\\s+(?:name|tool)\\s*=\\s*)[^>]*>[\\s\\S]*?</(?:function|invoke)>)")
	return re_closed.search(text) != null

func strip_mcp_call_blocks(text: String) -> String:
	var re_fence: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60[ \\t]*(?:mcp_call|api_call|tool_call)\\b[^\\n]*\\n[\\s\\S]*?\\x60\\x60\\x60")
	var cleaned: String = re_fence.sub(text, "", true)
	# 1) Полные парные внешние теги XML и BBCode целиком (включая вложенные <function>...</function>)
	for tag_nm in ["tool_call", "mcp_call", "api_call"]:
		var re_pair: RegEx = RegEx.create_from_string("(?is)<" + tag_nm + "(?:\\s[^>]*)?>[\\s\\S]*?</" + tag_nm + ">")
		cleaned = re_pair.sub(cleaned, "", true)
		var re_bb: RegEx = RegEx.create_from_string("(?is)\\[" + tag_nm + "(?:\\s[^\\]]*)?\\][\\s\\S]*?\\[/" + tag_nm + "\\]")
		cleaned = re_bb.sub(cleaned, "", true)
	# 2) Гибридные блоки с </invoke> / </function> и отдельные <function=...> / <invoke ...>
	var re_xml: RegEx = RegEx.create_from_string("(?is)<(mcp_call|api_call|tool_call)(?:\\s[^>]*)?>[\\s\\S]*?</(?:mcp_call|api_call|tool_call|invoke|function)>")
	cleaned = re_xml.sub(cleaned, "", true)
	var re_solo_fn: RegEx = RegEx.create_from_string("(?is)<(?:function|invoke)(?:\\s*=\\s*|\\s+(?:name|tool)\\s*=\\s*)[^>]*>[\\s\\S]*?</(?:function|invoke)>")
	cleaned = re_solo_fn.sub(cleaned, "", true)
	# 3) Любые незакрытые / оборванные вызовы в конце ответа (даже без закрывающей })
	var re_unclosed: RegEx = RegEx.create_from_string("(?is)(?:<|\\[)(?:mcp_call|api_call|tool_call)(?:\\s[^>\\]]*)?(?:>|\\])[\\s\\S]*$")
	cleaned = re_unclosed.sub(cleaned, "", true)
	var re_unclosed_fn: RegEx = RegEx.create_from_string("(?is)<(?:function|invoke)(?:\\s*=\\s*|\\s+(?:name|tool)\\s*=\\s*)[^>]*>[\\s\\S]*$")
	cleaned = re_unclosed_fn.sub(cleaned, "", true)
	var re_unclosed_fence: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60[ \\t]*(?:mcp_call|api_call|tool_call)\\b[\\s\\S]*$")
	cleaned = re_unclosed_fence.sub(cleaned, "", true)
	# 4) Осиротевшие служебные закрывающие/гибридные теги (</tool_call>, [/mcp_call], </function>, </parameter>, </invoke>)
	var re_orphan_close: RegEx = RegEx.create_from_string("(?is)(?:</(?:tool_call|mcp_call|api_call)>|\\[/(?:tool_call|mcp_call|api_call)\\])")
	cleaned = re_orphan_close.sub(cleaned, "", true)
	var re_orphan_lines: RegEx = RegEx.create_from_string("(?im)^[ \\t]*(?:</?(?:tool_call|mcp_call|api_call|invoke|function|parameter)(?:=[^>\\n]*)?>|\\[/?(?:tool_call|mcp_call|api_call)\\])[ \\t]*$")
	cleaned = re_orphan_lines.sub(cleaned, "", true)
	var ranges: Array[Dictionary] = _find_unfenced_call_ranges(cleaned)
	for i in range(ranges.size() - 1, -1, -1):
		var r: Dictionary = ranges[i]
		var st: int = int(r.get("start", 0))
		var en: int = int(r.get("end", 0))
		cleaned = cleaned.substr(0, st) + cleaned.substr(en)
	# 5) Убираем пустые HTML-обёртки <details> (с <summary> и без), в т.ч. вложенные и незакрытые пустые хвосты, и утекшие хвосты JSON
	var re_empty_det: RegEx = RegEx.create_from_string("(?is)<details(?:\\s[^>]*)?>\\s*(?:<summary(?:\\s[^>]*)?>[\\s\\S]*?</summary>\\s*)?</details>")
	for _det_pass in range(3):
		var next_det: String = re_empty_det.sub(cleaned, "", true)
		if next_det == cleaned:
			break
		cleaned = next_det
	var re_open_empty_det: RegEx = RegEx.create_from_string("(?is)<details(?:\\s[^>]*)?>\\s*(?:<summary(?:\\s[^>]*)?>[\\s\\S]*?</summary>)?\\s*$")
	cleaned = re_open_empty_det.sub(cleaned, "", true)
	var re_leaked_edit_tail: RegEx = RegEx.create_from_string("(?is)\\n[^\\n]*\"old_text\"\\s*:\\s*\"[^\"]*\"\\s*,\\s*\"path\"\\s*:\\s*\"[^\"]*\"\\s*\\}+[ \\t]*$")
	cleaned = re_leaked_edit_tail.sub(cleaned, "", true)
	var re_blanks: RegEx = RegEx.create_from_string("\\n{3,}")
	cleaned = re_blanks.sub(cleaned, "\n\n", true)
	return cleaned.strip_edges()

static func format_learn_timestamp() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system(false)
	return "%04d-%02d-%02d %02d:%02d" % [
		int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1)),
		int(dt.get("hour", 0)), int(dt.get("minute", 0))
	]

static func _strip_bullet_stamp(line: String) -> String:
	var s: String = line.strip_edges()
	if s.begins_with("- "):
		s = s.substr(2).strip_edges()
	if s.begins_with("["):
		var close_i: int = s.find("]")
		if close_i > 0 and close_i < 24:
			s = s.substr(close_i + 1).strip_edges()
	return s

static func _word_overlap_ratio(a: String, b: String) -> float:
	var wa: PackedStringArray = a.to_lower().split(" ", false)
	var wb: PackedStringArray = b.to_lower().split(" ", false)
	if wa.is_empty() or wb.is_empty():
		return 0.0
	var set_b: Dictionary = {}
	for w in wb:
		if w.length() >= 3:
			set_b[w] = true
	if set_b.is_empty():
		return 0.0
	var total_a: int = 0
	var hit: int = 0
	for w in wa:
		if w.length() >= 3:
			total_a += 1
			if set_b.has(w):
				hit += 1
	if total_a == 0:
		return 0.0
	return float(hit) / float(maxi(total_a, set_b.size()))

static func apply_structured_learn_mutation(cur_instr: String, item: Dictionary) -> Dictionary:
	var action: String = str(item.get("action", "add")).strip_edges().to_lower()
	if action == "replace" or action == "overwrite" or action == "edit":
		action = "update"
	elif action == "remove" or action == "del":
		action = "delete"
	var section_key: String = str(item.get("section", "rules")).strip_edges().to_lower()
	var target_hdr: String = "## Предотвращение ошибок" if (section_key == "errors" or section_key == "error") else "## Авто-заметки (самообучение)"
	var match_str: String = str(item.get("match", item.get("old_note", item.get("target", "")))).strip_edges()
	var note: String = str(item.get("note", item.get("rule", item.get("text", "")))).strip_edges()
	if action != "delete" and note.length() < 6:
		return {"changed": false, "text": cur_instr, "summary": ""}
	if action == "delete" and match_str == "" and note == "":
		return {"changed": false, "text": cur_instr, "summary": ""}
	var stamp: String = format_learn_timestamp()
	var raw_lines: PackedStringArray = cur_instr.replace("\r\n", "\n").split("\n")
	var lines: Array[String] = []
	for ln in raw_lines:
		lines.append(ln)

	while lines.size() > 0 and lines[-1].strip_edges() == "":
		lines.pop_back()

	var needle: String = (match_str if match_str != "" else note).to_lower()
	if action == "delete":
		var removed: int = 0
		for idx in range(lines.size() - 1, -1, -1):
			var s_line: String = lines[idx].strip_edges()
			if s_line.begins_with("##"):
				continue
			var body_low: String = _strip_bullet_stamp(s_line).to_lower()
			if body_low != "" and (body_low.find(needle) != -1 or _word_overlap_ratio(body_low, needle) >= 0.65):
				lines.remove_at(idx)
				removed += 1
		if removed == 0:
			return {"changed": false, "text": cur_instr, "summary": ""}
		return {"changed": true, "text": "\n".join(lines).strip_edges(), "summary": "удалено правил: %d" % removed}

	var bullet: String = "- [%s] %s" % [stamp, note]
	var norm_note: String = note.to_lower().replace("  ", " ")
	var hit_idx: int = -1
	for idx in range(lines.size()):
		var s_line: String = lines[idx].strip_edges()
		if not s_line.begins_with("- "):
			continue
		var body_low: String = _strip_bullet_stamp(s_line).to_lower().replace("  ", " ")
		if match_str != "" and body_low.find(match_str.to_lower()) != -1:
			hit_idx = idx
			break
		if body_low == norm_note or body_low.find(norm_note) != -1 or norm_note.find(body_low) != -1:
			hit_idx = idx
			break
		if _word_overlap_ratio(body_low, norm_note) >= 0.68:
			hit_idx = idx
			break

	if hit_idx >= 0:
		var prev_body: String = _strip_bullet_stamp(lines[hit_idx]).to_lower().replace("  ", " ")
		if prev_body == norm_note and action != "update":
			return {"changed": false, "text": cur_instr, "summary": ""}
		lines[hit_idx] = bullet
		var out_upd: String = "\n".join(lines).strip_edges()
		if out_upd.length() > 10000:
			out_upd = out_upd.substr(out_upd.length() - 10000)
		return {"changed": true, "text": out_upd, "summary": "обновлено: " + note}

	var hdr_idx: int = -1
	for idx in range(lines.size()):
		if lines[idx].strip_edges().to_lower() == target_hdr.to_lower():
			hdr_idx = idx
			break
	if hdr_idx >= 0:
		var ins_idx: int = hdr_idx + 1
		while ins_idx < lines.size() and not lines[ins_idx].strip_edges().begins_with("## "):
			ins_idx += 1
		while ins_idx > hdr_idx + 1 and lines[ins_idx - 1].strip_edges() == "":
			ins_idx -= 1
		lines.insert(ins_idx, bullet)
	else:
		if lines.size() > 0:
			lines.append("")
		lines.append(target_hdr)
		lines.append(bullet)

	var final_txt: String = "\n".join(lines).strip_edges()
	if final_txt.length() > 10000:
		final_txt = final_txt.substr(final_txt.length() - 10000)
	return {"changed": true, "text": final_txt, "summary": "добавлено: " + note}

static func analyze_tool_error_for_learning(tool_name: String, args_dict: Dictionary, err_output: String) -> Dictionary:
	var raw: String = err_output.strip_edges()
	if raw.is_empty():
		return {}
	var low: String = raw.to_lower()
	var transient_markers: Array[String] = [
		"таймаут", "timeout", "timed out", "connection refused", "не удалось подключиться",
		"не удалось загрузить страницу", "tls", "ssl", "dns", "network", "socket",
		"http 500", "http 502", "http 503", "http 504", "http 429", "rate limit",
		"too many requests", "http 401", "http 403", "unauthorized", "forbidden",
		"token expired", "ничего не найдено"
	]
	for tm in transient_markers:
		if tm in low:
			return {}
	var ai_mistake_markers: Array[String] = [
		"unknown tool", "method not found", "tool not found", "не найден",
		"missing required", "required property", "is required", "обязательный параметр",
		"укажите параметр", "укажите непустой параметр", "invalid_type", "invalid type",
		"validation error", "invalid params", "-32602", "invalid argument", "unknown argument",
		"unexpected keyword", "additional properties", "enum", "must be a", "expected ",
		"http 400", "http 422", "bad request", "unprocessable", "разрешены только публичные http"
	]
	var matched_reason: String = ""
	for mk in ai_mistake_markers:
		if mk in low:
			matched_reason = mk
			break
	if matched_reason == "":
		return {}
	var short_err: String = raw.replace("\r", " ").replace("\n", " ").strip_edges()
	while short_err.contains("  "):
		short_err = short_err.replace("  ", " ")
	if short_err.length() > 170:
		short_err = short_err.substr(0, 170) + "..."
	var keys_list: Array[String] = []
	for k in args_dict.keys():
		keys_list.append(str(k))
	var keys_hint: String = (" (переданы поля: %s)" % ", ".join(keys_list)) if not keys_list.is_empty() else " (передан пустой набор параметров)"
	var rule_txt: String = "Инструмент \"%s\"%s: исправляй параметры перед вызовом — %s" % [tool_name, keys_hint, short_err]
	return {
		"action": "update",
		"section": "errors",
		"match": "Инструмент \"%s\"" % tool_name,
		"note": rule_txt.substr(0, 320)
	}

func record_autonomous_error_lesson(server_id: String, tool_name: String, args_dict: Dictionary, err_output: String) -> String:
	var lesson: Dictionary = analyze_tool_error_for_learning(tool_name, args_dict, err_output)
	if lesson.is_empty():
		return ""
	for i in range(servers.size()):
		var srv: Dictionary = servers[i]
		if str(srv.get("id", "")) != server_id:
			continue
		if not is_server_self_learning_active(srv):
			return ""
		var cur_instr: String = str(srv.get("instructions", "")).strip_edges()
		var res: Dictionary = apply_structured_learn_mutation(cur_instr, lesson)
		if bool(res.get("changed", false)):
			srv["instructions"] = str(res.get("text", cur_instr))
			save_servers()
			return "%s: %s" % [str(srv.get("name", "MCP")), str(lesson.get("note", ""))]
		return ""
	return ""

func extract_mcp_learn_notes(text: String) -> Array[Dictionary]:
	var notes: Array[Dictionary] = []
	var re: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60mcp_learn\\s*([\\s\\S]*?)\\x60\\x60\\x60")
	var matches: Array[RegExMatch] = re.search_all(text)
	for m in matches:
		var raw_json: String = m.get_string(1).strip_edges()
		if raw_json == "":
			continue
		var parsed: Variant = JSON.parse_string(raw_json)
		var items: Array = []
		if parsed is Array:
			items = parsed
		elif parsed is Dictionary:
			items = [parsed]
		for it in items:
			if it is Dictionary:
				var d: Dictionary = it
				var sid: String = str(d.get("serverId", d.get("server_id", ""))).strip_edges()
				var action: String = str(d.get("action", "add")).strip_edges().to_lower()
				var section: String = str(d.get("section", "rules")).strip_edges().to_lower()
				var match_s: String = str(d.get("match", d.get("old_note", d.get("target", "")))).strip_edges()
				var note: String = str(d.get("note", d.get("rule", d.get("text", "")))).strip_edges()
				if (action == "delete" or action == "remove") and (match_s.length() >= 4 or note.length() >= 4):
					notes.append({"serverId": sid, "action": "delete", "section": section, "match": match_s.substr(0, 220), "note": note.substr(0, 420)})
				elif note.length() >= 8:
					notes.append({"serverId": sid, "action": action, "section": section, "match": match_s.substr(0, 220), "note": note.substr(0, 420)})
	return notes

func strip_mcp_learn_blocks(text: String) -> String:
	var re: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60mcp_learn\\s*[\\s\\S]*?\\x60\\x60\\x60")
	return re.sub(text, "", true).strip_edges()

func apply_mcp_learn_notes(notes: Array[Dictionary], web_search_mgr: Variant = null) -> Array[String]:
	var applied: Array[String] = []
	if notes.is_empty():
		return applied
	var changed: bool = false
	for item in notes:
		var sid: String = str(item.get("serverId", "")).strip_edges()
		var sid_low: String = sid.to_lower()
		if (sid_low == WebSearchManager.SERVER_ID or sid_low == "builtin:web_search" or sid_low == "web_search" or sid_low == "веб-поиск" or sid_low == "поиск в сети") and web_search_mgr != null:
			if web_search_mgr.has_method("apply_learn_note"):
				var ws_sum: String = str(web_search_mgr.call("apply_learn_note", item))
				if ws_sum != "":
					applied.append("Поиск в сети: " + ws_sum)
			continue
		var target_idx: int = -1
		for i in range(servers.size()):
			var s: Dictionary = servers[i]
			if not is_server_self_learning_active(s):
				continue
			if sid != "" and (str(s.get("id", "")) == sid or str(s.get("name", "")).to_lower() == sid_low):
				target_idx = i
				break
		if target_idx < 0 and sid == "":
			var candidates: Array[int] = []
			for i in range(servers.size()):
				if bool(servers[i].get("enabled", false)) and is_server_self_learning_active(servers[i]):
					candidates.append(i)
			if candidates.size() == 1:
				target_idx = candidates[0]
		if target_idx < 0:
			continue
		var srv: Dictionary = servers[target_idx]
		var cur_instr: String = str(srv.get("instructions", "")).strip_edges()
		var res: Dictionary = apply_structured_learn_mutation(cur_instr, item)
		if bool(res.get("changed", false)):
			srv["instructions"] = str(res.get("text", cur_instr))
			applied.append("%s: %s" % [str(srv.get("name", "MCP")), str(res.get("summary", ""))])
			changed = true
	if changed:
		save_servers()
	return applied

func _parse_rpc_body(raw_text: String, content_type: String, expected_id: int) -> Dictionary:
	var bom: String = String.chr(0xFEFF)
	var trimmed: String = raw_text.trim_prefix(bom).strip_edges()
	if trimmed == "":
		return {}
	var looks_like_sse: bool = (
		content_type.contains("text/event-stream")
		or trimmed.begins_with("event:")
		or trimmed.begins_with("data:")
		or trimmed.begins_with("id:")
		or trimmed.begins_with(":")
		or trimmed.contains("\ndata:")
	)
	if looks_like_sse:
		var normalized: String = trimmed.replace("\r\n", "\n")
		var blocks: PackedStringArray = normalized.split("\n\n", false)
		var fallback: Dictionary = {}
		for blk in blocks:
			var lines: PackedStringArray = blk.split("\n", false)
			var data_parts: Array[String] = []
			for ln in lines:
				if ln.begins_with("data:"):
					data_parts.append(ln.substr(5).strip_edges())
			if data_parts.is_empty():
				continue
			var parsed_var: Variant = JSON.parse_string("\n".join(data_parts))
			if parsed_var is Dictionary:
				var d: Dictionary = parsed_var
				fallback = d
				if expected_id > 0 and str(d.get("id", "")) == str(expected_id):
					return d
		if not fallback.is_empty():
			return fallback
	var parsed: Variant = JSON.parse_string(trimmed)
	if parsed is Dictionary:
		return parsed as Dictionary
	if parsed is Array:
		for it in (parsed as Array):
			if it is Dictionary:
				var d: Dictionary = it
				if expected_id <= 0 or str(d.get("id", "")) == str(expected_id):
					return d
	return {}

static func _is_local_or_lan_host(host: String) -> bool:
	var h: String = host.strip_edges().to_lower()
	return h == "localhost" or h == "127.0.0.1" or h == "::1" or h.begins_with("192.168.") or h.begins_with("10.") or h.begins_with("172.") or h.ends_with(".local")

static func _parse_http_url(raw_url: String) -> Dictionary:
	var s: String = raw_url.strip_edges()
	var is_ssl: bool = s.begins_with("https://")
	var rest: String = s.substr(8) if is_ssl else (s.substr(7) if s.begins_with("http://") else s)
	var slash_i: int = rest.find("/")
	var host_port: String = rest.substr(0, slash_i) if slash_i != -1 else rest
	var path_s: String = rest.substr(slash_i) if slash_i != -1 else "/"
	var host_s: String = host_port
	var port_i: int = 443 if is_ssl else 80
	var colon_i: int = host_port.rfind(":")
	if colon_i != -1 and host_port.find("]") < colon_i:
		host_s = host_port.substr(0, colon_i)
		var p_str: String = host_port.substr(colon_i + 1)
		if p_str.is_valid_int():
			port_i = int(p_str)
	return {"is_ssl": is_ssl, "host": host_s, "port": port_i, "path": path_s}

func _send_rpc_via_httpclient(tree: SceneTree, clean_url: String, headers: PackedStringArray, body_str: String, unsafe_tls: bool = false) -> Dictionary:
	var u: Dictionary = _parse_http_url(clean_url)
	var host_s: String = str(u.get("host", ""))
	var port_i: int = int(u.get("port", 443))
	var path_s: String = str(u.get("path", "/"))
	var is_ssl: bool = bool(u.get("is_ssl", false))
	if host_s == "":
		return {"ok": false, "result": HTTPRequest.RESULT_CANT_RESOLVE, "status": 0, "headers": PackedStringArray(), "body": PackedByteArray()}

	var client: HTTPClient = HTTPClient.new()
	var tls_opt: TLSOptions = null
	if is_ssl:
		tls_opt = TLSOptions.client_unsafe() if (unsafe_tls or _is_local_or_lan_host(host_s)) else TLSOptions.client()
	var err: int = client.connect_to_host(host_s, port_i, tls_opt)
	if err != OK:
		client.close()
		return {"ok": false, "result": HTTPRequest.RESULT_CANT_CONNECT, "status": 0, "headers": PackedStringArray(), "body": PackedByteArray()}

	var t0: int = Time.get_ticks_msec()
	var max_ms: int = int(REQUEST_TIMEOUT_SEC * 1000.0)
	while client.get_status() == HTTPClient.STATUS_CONNECTING or client.get_status() == HTTPClient.STATUS_RESOLVING:
		client.poll()
		if Time.get_ticks_msec() - t0 > 15000:
			client.close()
			return {"ok": false, "result": HTTPRequest.RESULT_TIMEOUT, "status": 0, "headers": PackedStringArray(), "body": PackedByteArray()}
		await tree.process_frame

	var st_after_conn: int = client.get_status()
	if st_after_conn != HTTPClient.STATUS_CONNECTED:
		client.close()
		var mapped_r: int = HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR if st_after_conn == HTTPClient.STATUS_TLS_HANDSHAKE_ERROR else HTTPRequest.RESULT_CONNECTION_ERROR
		return {"ok": false, "result": mapped_r, "status": 0, "headers": PackedStringArray(), "body": PackedByteArray()}

	var hc_headers: PackedStringArray = headers.duplicate()
	hc_headers.append("Accept-Encoding: identity")
	err = client.request(HTTPClient.METHOD_POST, path_s, hc_headers, body_str)
	if err != OK:
		client.close()
		return {"ok": false, "result": HTTPRequest.RESULT_CONNECTION_ERROR, "status": 0, "headers": PackedStringArray(), "body": PackedByteArray()}

	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		client.poll()
		if Time.get_ticks_msec() - t0 > max_ms:
			client.close()
			return {"ok": false, "result": HTTPRequest.RESULT_TIMEOUT, "status": 0, "headers": PackedStringArray(), "body": PackedByteArray()}
		await tree.process_frame

	if not client.has_response():
		var st_no_resp: int = client.get_status()
		client.close()
		var r_nr: int = HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR if st_no_resp == HTTPClient.STATUS_TLS_HANDSHAKE_ERROR else HTTPRequest.RESULT_CONNECTION_ERROR
		return {"ok": false, "result": r_nr, "status": 0, "headers": PackedStringArray(), "body": PackedByteArray()}

	var status_c: int = client.get_response_code()
	var resp_h: PackedStringArray = client.get_response_headers()
	var body_buf: PackedByteArray = PackedByteArray()
	while client.get_status() == HTTPClient.STATUS_BODY:
		client.poll()
		var ch: PackedByteArray = client.read_response_body_chunk()
		if ch.size() > 0:
			if body_buf.size() + ch.size() <= MAX_RESPONSE_BYTES:
				body_buf.append_array(ch)
			else:
				break
		if Time.get_ticks_msec() - t0 > max_ms:
			client.close()
			return {"ok": false, "result": HTTPRequest.RESULT_TIMEOUT, "status": status_c, "headers": resp_h, "body": body_buf}
		await tree.process_frame
	client.close()
	return {"ok": true, "result": HTTPRequest.RESULT_SUCCESS, "status": status_c, "headers": resp_h, "body": body_buf}

func _send_rpc(tree: SceneTree, url_str: String, token: String, session_id: String, payload: Dictionary, protocol_version: String = "") -> Dictionary:
	var clean_url: String = url_str.strip_edges()
	if clean_url == "" or (not clean_url.begins_with("http://") and not clean_url.begins_with("https://")):
		return {"ok": false, "status": 0, "error": "Укажите корректный URL (http:// или https://)", "session_id": session_id, "rpc": {}, "raw_text": ""}
	if tree == null or tree.root == null:
		return {"ok": false, "status": 0, "error": "SceneTree недоступен", "session_id": session_id, "rpc": {}, "raw_text": ""}

	var headers: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json, text/event-stream",
		"Connection: close",
		"User-Agent: mwai-playground-mcp/0.6.6"
	])
	var clean_tok: String = token.strip_edges()
	if clean_tok != "":
		if clean_tok.to_lower().begins_with("bearer "):
			headers.append("Authorization: " + clean_tok)
		else:
			headers.append("Authorization: Bearer " + clean_tok)
	if session_id.strip_edges() != "":
		headers.append("Mcp-Session-Id: " + session_id.strip_edges())
	if protocol_version.strip_edges() != "":
		headers.append("MCP-Protocol-Version: " + protocol_version.strip_edges())

	var body_str: String = JSON.stringify(normalize_json_numbers(payload))
	var u_info: Dictionary = _parse_http_url(clean_url)
	var is_ssl_url: bool = bool(u_info.get("is_ssl", false))
	var is_local_url: bool = _is_local_or_lan_host(str(u_info.get("host", "")))

	var result_code: int = HTTPRequest.RESULT_CONNECTION_ERROR
	var status_code: int = 0
	var resp_headers: PackedStringArray = PackedStringArray()
	var body_bytes: PackedByteArray = PackedByteArray()

	# Попытка 1 (и 2 при сетевом/TLS сбое): HTTPRequest с явными TLSOptions и Connection: close
	for attempt in range(2):
		var req: HTTPRequest = HTTPRequest.new()
		req.accept_gzip = true
		req.timeout = REQUEST_TIMEOUT_SEC
		req.body_size_limit = MAX_RESPONSE_BYTES
		req.max_redirects = 5
		if attempt > 0:
			req.use_threads = false
		if is_ssl_url:
			req.set_tls_options(TLSOptions.client_unsafe() if is_local_url else TLSOptions.client())
		tree.root.add_child(req)
		var req_err: int = req.request(clean_url, headers, HTTPClient.METHOD_POST, body_str)
		if req_err != OK:
			req.queue_free()
			result_code = HTTPRequest.RESULT_CANT_CONNECT
			status_code = 0
		else:
			var completed: Array = await req.request_completed
			req.queue_free()
			result_code = int(completed[0])
			status_code = int(completed[1])
			resp_headers = completed[2]
			body_bytes = completed[3]
		if result_code == HTTPRequest.RESULT_SUCCESS:
			break
		# Если сбой транспорта / TLS (например, result=5 после сна или разрыва сокета) — короткая пауза и повтор
		if attempt == 0 and result_code != HTTPRequest.RESULT_TIMEOUT:
			await tree.create_timer(0.25).timeout

	# Попытка 3 (резервный чистый HTTPClient при стойком TLS/socket сбое HTTPRequest, например result=5 / result=4)
	if result_code != HTTPRequest.RESULT_SUCCESS and result_code != HTTPRequest.RESULT_TIMEOUT:
		var hc_res: Dictionary = await _send_rpc_via_httpclient(tree, clean_url, headers, body_str, false)
		if not bool(hc_res.get("ok", false)) and is_ssl_url and int(hc_res.get("result", 0)) == HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:
			hc_res = await _send_rpc_via_httpclient(tree, clean_url, headers, body_str, true)
		if bool(hc_res.get("ok", false)):
			result_code = HTTPRequest.RESULT_SUCCESS
			status_code = int(hc_res.get("status", 0))
			resp_headers = hc_res.get("headers", PackedStringArray()) as PackedStringArray
			body_bytes = hc_res.get("body", PackedByteArray()) as PackedByteArray

	if result_code != HTTPRequest.RESULT_SUCCESS:
		var net_err: String = "Таймаут ожидания ответа MCP-сервера" if result_code == HTTPRequest.RESULT_TIMEOUT else ("Сетевая ошибка HTTPRequest (result=%d, HTTP %d)" % [result_code, status_code])
		return {"ok": false, "status": status_code, "error": net_err, "session_id": session_id, "rpc": {}, "raw_text": ""}

	var next_session: String = session_id
	var content_type: String = ""
	for h_line in resp_headers:
		var colon_i: int = h_line.find(":")
		if colon_i == -1:
			continue
		var hk: String = h_line.substr(0, colon_i).strip_edges().to_lower()
		var hv: String = h_line.substr(colon_i + 1).strip_edges()
		if hk == "mcp-session-id" and hv != "":
			next_session = hv
		elif hk == "content-type":
			content_type = hv.to_lower()

	if body_bytes.size() >= 2 and body_bytes[0] == 0x1F and body_bytes[1] == 0x8B:
		var unzipped: PackedByteArray = body_bytes.decompress_dynamic(MAX_RESPONSE_BYTES, FileAccess.COMPRESSION_GZIP)
		if unzipped.size() > 0:
			body_bytes = unzipped

	var raw_text: String = body_bytes.get_string_from_utf8()
	var exp_id: int = int(payload.get("id", 0))
	var rpc: Dictionary = _parse_rpc_body(raw_text, content_type, exp_id)
	var is_ok: bool = status_code >= 200 and status_code < 300
	var err_msg: String = ""
	if not is_ok:
		var rpc_err_txt: String = ""
		if rpc.has("error") and rpc["error"] is Dictionary:
			rpc_err_txt = str((rpc["error"] as Dictionary).get("message", ""))
		err_msg = "HTTP %d: %s" % [status_code, rpc_err_txt if rpc_err_txt != "" else raw_text.substr(0, 220)]
	elif rpc.has("error") and rpc["error"] is Dictionary:
		err_msg = str((rpc["error"] as Dictionary).get("message", "Ошибка JSON-RPC"))
		is_ok = false
	elif exp_id > 0 and rpc.is_empty():
		is_ok = false
		err_msg = "Сервер вернул HTTP %d (%s), но ответ не распознан как JSON-RPC: %s" % [status_code, content_type if content_type != "" else "unknown", raw_text.substr(0, 180)]
	return {
		"ok": is_ok,
		"status": status_code,
		"error": err_msg,
		"session_id": next_session,
		"content_type": content_type,
		"rpc": rpc,
		"raw_text": raw_text
	}

func _initialize_session(tree: SceneTree, url_str: String, token: String) -> Dictionary:
	var init_res: Dictionary = await _send_rpc(tree, url_str, token, "", {
		"jsonrpc": "2.0",
		"id": 1,
		"method": "initialize",
		"params": {
			"protocolVersion": "2025-03-26",
			"capabilities": {},
			"clientInfo": {
				"name": "mwar's AI Playground",
				"version": "0.5.6"
			}
		}
	})
	if not bool(init_res.get("ok", false)):
		return init_res
	var sid: String = str(init_res.get("session_id", ""))
	var rpc_dict: Dictionary = init_res.get("rpc", {})
	var init_result: Dictionary = rpc_dict.get("result", {}) if rpc_dict.get("result") is Dictionary else {}
	var proto_ver: String = str(init_result.get("protocolVersion", "2025-03-26"))
	init_res["protocol_version"] = proto_ver
	var notif_res: Dictionary = await _send_rpc(tree, url_str, token, sid, {
		"jsonrpc": "2.0",
		"method": "notifications/initialized"
	}, proto_ver)
	var notif_sid: String = str(notif_res.get("session_id", ""))
	if notif_sid != "":
		init_res["session_id"] = notif_sid
	return init_res

func inspect_server(tree: SceneTree, server_id: String) -> Dictionary:
	var srv: Dictionary = get_server(server_id)
	if srv.is_empty():
		return {"ok": false, "error": "MCP-сервер не найден"}
	var url_str: String = str(srv.get("url", "")).strip_edges()
	var token: String = str(srv.get("auth_token", ""))
	if url_str == "":
		return {"ok": false, "error": "Укажите URL MCP-сервера"}

	var init_res: Dictionary = await _initialize_session(tree, url_str, token)
	if not bool(init_res.get("ok", false)):
		return {"ok": false, "error": "Ошибка initialize: " + str(init_res.get("error", ""))}

	var sid: String = str(init_res.get("session_id", ""))
	if sid != "":
		_sessions[server_id] = sid

	var rpc_dict: Dictionary = init_res.get("rpc", {})
	var init_result: Dictionary = rpc_dict.get("result", {}) if rpc_dict.get("result") is Dictionary else {}
	var srv_info: Dictionary = init_result.get("serverInfo", {}) if init_result.get("serverInfo") is Dictionary else {}
	var proto_ver: String = str(init_res.get("protocol_version", "2025-03-26"))
	_proto_versions[server_id] = proto_ver

	var tools_clean: Array = []
	var cursor: String = ""
	for page in range(10):
		var req_params: Dictionary = {"cursor": cursor} if cursor != "" else {}
		var tools_res: Dictionary = await _send_rpc(tree, url_str, token, sid, {
			"jsonrpc": "2.0",
			"id": 2 + page,
			"method": "tools/list",
			"params": req_params
		}, proto_ver)

		if page == 0 and cursor == "" and not bool(tools_res.get("ok", false)):
			var retry_res: Dictionary = await _send_rpc(tree, url_str, token, sid, {
				"jsonrpc": "2.0",
				"id": 20,
				"method": "tools/list"
			}, proto_ver)
			if bool(retry_res.get("ok", false)):
				tools_res = retry_res

		if not bool(tools_res.get("ok", false)):
			return {"ok": false, "error": "Ошибка tools/list: " + str(tools_res.get("error", ""))}

		var next_sid: String = str(tools_res.get("session_id", sid))
		if next_sid != "":
			sid = next_sid
			_sessions[server_id] = next_sid

		var t_rpc: Dictionary = tools_res.get("rpc", {})
		var t_result: Dictionary = t_rpc.get("result", {}) if t_rpc.get("result") is Dictionary else {}
		var raw_tools_var: Variant = t_result.get("tools", t_rpc.get("tools", []))
		if raw_tools_var is Array:
			for item_var in (raw_tools_var as Array):
				if item_var is Dictionary:
					var item: Dictionary = item_var
					var t_name: String = str(item.get("name", "")).strip_edges()
					if t_name != "":
						tools_clean.append({
							"name": t_name,
							"description": str(item.get("description", "")),
							"inputSchema": item.get("inputSchema", {"type": "object", "properties": {}})
						})
		var next_cursor: String = str(t_result.get("nextCursor", "")).strip_edges()
		if next_cursor == "":
			break
		cursor = next_cursor

	srv["tools"] = tools_clean
	srv["server_info"] = srv_info
	srv["protocol_version"] = proto_ver
	if str(srv.get("name", "")).begins_with("MCP Сервис") and str(srv_info.get("name", "")).strip_edges() != "":
		srv["name"] = str(srv_info.get("name", ""))
	save_servers()
	return {"ok": true, "tools": tools_clean, "server_info": srv_info, "protocol_version": proto_ver}

func call_tool(tree: SceneTree, server_id: String, tool_name: String, arguments: Dictionary) -> Dictionary:
	var srv: Dictionary = get_server(server_id)
	if srv.is_empty():
		return {"ok": false, "is_error": true, "output": "MCP-сервер не найден"}
	var url_str: String = str(srv.get("url", "")).strip_edges()
	var token: String = str(srv.get("auth_token", ""))
	var sid: String = str(_sessions.get(server_id, ""))
	var proto_ver: String = str(_proto_versions.get(server_id, srv.get("protocol_version", "2025-03-26")))

	if sid == "":
		var init_res: Dictionary = await _initialize_session(tree, url_str, token)
		if not bool(init_res.get("ok", false)):
			return {"ok": false, "is_error": true, "output": "Ошибка инициализации MCP: " + str(init_res.get("error", ""))}
		sid = str(init_res.get("session_id", ""))
		proto_ver = str(init_res.get("protocol_version", proto_ver))
		_proto_versions[server_id] = proto_ver
		if sid != "":
			_sessions[server_id] = sid

	var call_res: Dictionary = await _send_rpc(tree, url_str, token, sid, {
		"jsonrpc": "2.0",
		"id": 10,
		"method": "tools/call",
		"params": {
			"name": tool_name,
			"arguments": arguments
		}
	}, proto_ver)

	var call_st: int = int(call_res.get("status", 0))
	var should_reinit: bool = (not bool(call_res.get("ok", false))) and (call_st == 0 or call_st == 400 or call_st == 401 or call_st == 404 or call_st == 405 or call_st == 502 or call_st == 503)
	if should_reinit:
		_sessions.erase(server_id)
		if call_st == 0:
			await tree.create_timer(0.25).timeout
		var reinit: Dictionary = await _initialize_session(tree, url_str, token)
		if bool(reinit.get("ok", false)):
			sid = str(reinit.get("session_id", ""))
			proto_ver = str(reinit.get("protocol_version", proto_ver))
			_proto_versions[server_id] = proto_ver
			if sid != "":
				_sessions[server_id] = sid
			call_res = await _send_rpc(tree, url_str, token, sid, {
				"jsonrpc": "2.0",
				"id": 11,
				"method": "tools/call",
				"params": {
					"name": tool_name,
					"arguments": arguments
				}
			}, proto_ver)

	if not bool(call_res.get("ok", false)):
		return {"ok": false, "is_error": true, "output": str(call_res.get("error", "Ошибка вызова инструмента"))}

	var next_sid: String = str(call_res.get("session_id", sid))
	if next_sid != "":
		_sessions[server_id] = next_sid

	var rpc: Dictionary = call_res.get("rpc", {})
	var res_dict: Dictionary = rpc.get("result", {}) if rpc.get("result") is Dictionary else {}
	var is_err: bool = bool(res_dict.get("isError", false))
	var content_var: Variant = res_dict.get("content", [])
	var out_parts: Array[String] = []
	if content_var is Array:
		for c_var in (content_var as Array):
			if c_var is Dictionary:
				var cd: Dictionary = c_var
				if cd.has("text"):
					out_parts.append(str(cd["text"]))
				else:
					out_parts.append(JSON.stringify(cd, "  "))
	var out_str: String = "\n\n".join(out_parts) if not out_parts.is_empty() else JSON.stringify(res_dict, "  ")
	return {"ok": true, "is_error": is_err, "output": out_str}

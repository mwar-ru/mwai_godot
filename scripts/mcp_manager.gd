class_name McpManager
extends RefCounted

const CONFIG_PATH: String = "user://mcp_servers.json"
const REQUEST_TIMEOUT_SEC: float = 25.0
const MAX_RESPONSE_BYTES: int = 4194304
const MAX_MD_BYTES: int = 262144

var servers: Array[Dictionary] = []
var _sessions: Dictionary = {}
var _proto_versions: Dictionary = {}

func _init() -> void:
	load_servers()

func load_servers() -> void:
	servers.clear()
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

func save_servers() -> void:
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(servers, "\t"))
	f.close()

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
		"User-Agent: mwai-playground/0.5.4"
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
		"РЕЖИМ MCP-АГЕНТА:",
		"У пользователя подключены внешние MCP-сервисы. Если запрос пользователя требует данных или действий из подключённого сервиса, НЕ выдумывай ответ — вызови нужный инструмент.",
		"Если обычный вопрос не связан с MCP-сервисами, отвечай напрямую без вызова инструментов.",
		"СТРОГО соблюдай имена параметров, типы данных и допустимые значения (enum) из описания каждого инструмента. Не выдумывай вложенные объекты сортировки/фильтров, если в схеме указана строка или другой тип.",
		"",
		"Чтобы вызвать инструмент, выведи блок в точном формате:",
		fence + "mcp_call",
		"{\"serverId\": \"<ID сервиса>\", \"tool\": \"<имя инструмента>\", \"arguments\": { ... }}",
		fence,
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
		lines.append("Если в ходе работы ты выявил устойчивую рабочую практику, правильный формат параметра, структуру большого JSON-ответа и готовый шаблон \"extract\" (path/fields/excludeFields) или последовательность вызовов, которой ещё нет в заметках — в самом конце ответа добавь скрытый блок:")
		lines.append(fence + "mcp_learn")
		lines.append("{\"serverId\": \"<ID сервиса>\", \"note\": \"Краткое проверенное правило (1-2 предложения)\"}")
		lines.append(fence)
		lines.append("Добавляй блок ТОЛЬКО при реально полезном и проверенном наблюдении. Не дублируй существующие заметки и не сохраняй разовые данные/секреты.")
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

func _append_parsed_call_json(raw_json: String, kind: String, calls: Array[Dictionary]) -> void:
	var parsed: Variant = JSON.parse_string(raw_json)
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
		var sid: String = str(item.get("serverId", item.get("server_id", item.get("serverld", item.get("apiId", item.get("api_id", "")))))).strip_edges()
		if kind == "api_call" and sid != "" and not sid.begins_with("api:"):
			sid = "api:" + sid
		var args_var: Variant = item.get("arguments", item.get("args", item.get("params", {})))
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
	var re: RegEx = RegEx.create_from_string("(?im)(?:^|\\n)[ \\t]*(?:\\x60{0,2})(mcp_call|api_call)(?:\\x60{0,2})[ \\t]*:?[ \\t]*\\r?\\n?[ \\t]*([\\[{])")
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
	var re: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60(mcp_call|api_call)\\s*([\\s\\S]*?)\\x60\\x60\\x60")
	var matches: Array[RegExMatch] = re.search_all(text)
	for m in matches:
		var kind: String = m.get_string(1).to_lower()
		var raw_json: String = m.get_string(2).strip_edges()
		if raw_json == "":
			continue
		_append_parsed_call_json(raw_json, kind, calls)
	if calls.is_empty():
		var without_fenced: String = re.sub(text, "", true)
		var unfenced: Array[Dictionary] = _find_unfenced_call_ranges(without_fenced)
		for r in unfenced:
			_append_parsed_call_json(str(r.get("json", "")), str(r.get("kind", "mcp_call")), calls)
	return calls

func strip_mcp_call_blocks(text: String) -> String:
	var re: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60(?:mcp_call|api_call)\\s*[\\s\\S]*?\\x60\\x60\\x60")
	var cleaned: String = re.sub(text, "", true)
	var ranges: Array[Dictionary] = _find_unfenced_call_ranges(cleaned)
	for i in range(ranges.size() - 1, -1, -1):
		var r: Dictionary = ranges[i]
		var st: int = int(r.get("start", 0))
		var en: int = int(r.get("end", 0))
		cleaned = cleaned.substr(0, st) + cleaned.substr(en)
	return cleaned.strip_edges()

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
				var note: String = str(d.get("note", d.get("rule", d.get("text", "")))).strip_edges()
				if note.length() >= 8:
					notes.append({"serverId": sid, "note": note.substr(0, 420)})
	return notes

func strip_mcp_learn_blocks(text: String) -> String:
	var re: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60mcp_learn\\s*[\\s\\S]*?\\x60\\x60\\x60")
	return re.sub(text, "", true).strip_edges()

func apply_mcp_learn_notes(notes: Array[Dictionary]) -> Array[String]:
	var applied: Array[String] = []
	if notes.is_empty():
		return applied
	var changed: bool = false
	var dt: Dictionary = Time.get_datetime_dict_from_system(false)
	var stamp: String = "%02d.%02d.%04d" % [int(dt.get("day", 1)), int(dt.get("month", 1)), int(dt.get("year", 2026))]
	for item in notes:
		var sid: String = str(item.get("serverId", "")).strip_edges()
		var note: String = str(item.get("note", "")).strip_edges()
		if note == "":
			continue
		var target_idx: int = -1
		for i in range(servers.size()):
			var s: Dictionary = servers[i]
			if not is_server_self_learning_active(s):
				continue
			if sid != "" and (str(s.get("id", "")) == sid or str(s.get("name", "")).to_lower() == sid.to_lower()):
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
		var norm_note: String = note.to_lower().replace("  ", " ")
		if cur_instr.to_lower().find(norm_note) != -1:
			continue
		var bullet: String = "- [%s] %s" % [stamp, note]
		var updated: String = (cur_instr + "\n" + bullet) if cur_instr != "" else bullet
		if updated.length() > 8000:
			updated = updated.substr(updated.length() - 8000)
		srv["instructions"] = updated
		applied.append("%s: %s" % [str(srv.get("name", "MCP")), note])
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

func _send_rpc(tree: SceneTree, url_str: String, token: String, session_id: String, payload: Dictionary, protocol_version: String = "") -> Dictionary:
	var clean_url: String = url_str.strip_edges()
	if clean_url == "" or (not clean_url.begins_with("http://") and not clean_url.begins_with("https://")):
		return {"ok": false, "status": 0, "error": "Укажите корректный URL (http:// или https://)", "session_id": session_id, "rpc": {}, "raw_text": ""}
	if tree == null or tree.root == null:
		return {"ok": false, "status": 0, "error": "SceneTree недоступен", "session_id": session_id, "rpc": {}, "raw_text": ""}

	var headers: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json, text/event-stream",
		"User-Agent: mwai-playground-mcp/0.5.4"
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

	var req: HTTPRequest = HTTPRequest.new()
	req.accept_gzip = true
	req.timeout = REQUEST_TIMEOUT_SEC
	req.body_size_limit = MAX_RESPONSE_BYTES
	req.max_redirects = 5
	tree.root.add_child(req)

	var body_str: String = JSON.stringify(normalize_json_numbers(payload))
	var req_err: int = req.request(clean_url, headers, HTTPClient.METHOD_POST, body_str)
	if req_err != OK:
		req.queue_free()
		return {"ok": false, "status": 0, "error": "Ошибка запуска HTTPRequest (код %d)" % req_err, "session_id": session_id, "rpc": {}, "raw_text": ""}

	var completed: Array = await req.request_completed
	req.queue_free()

	var result_code: int = int(completed[0])
	var status_code: int = int(completed[1])
	var resp_headers: PackedStringArray = completed[2]
	var body_bytes: PackedByteArray = completed[3]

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
				"version": "0.5.4"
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

	if not bool(call_res.get("ok", false)) and (int(call_res.get("status", 0)) == 400 or int(call_res.get("status", 0)) == 404):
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

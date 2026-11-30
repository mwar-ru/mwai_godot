class_name McpManager
extends RefCounted

const CONFIG_PATH: String = "user://mcp_servers.json"
const REQUEST_TIMEOUT_SEC: float = 25.0
const MAX_RESPONSE_BYTES: int = 524288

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
		"tools": tools_arr,
		"server_info": info_dict,
		"protocol_version": str(d.get("protocol_version", "2025-03-26"))
	}

func add_server(srv_name: String = "", srv_url: String = "", srv_instructions: String = "") -> Dictionary:
	var sid: String = "mcp_%d_%d" % [Time.get_unix_time_from_system(), randi() % 9999]
	var entry: Dictionary = _normalize_server({
		"id": sid,
		"name": srv_name if srv_name.strip_edges() != "" else ("MCP Сервис %d" % (servers.size() + 1)),
		"url": srv_url.strip_edges(),
		"auth_token": "",
		"enabled": true,
		"instructions": srv_instructions,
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

func get_server(server_id: String) -> Dictionary:
	for s in servers:
		if str(s.get("id", "")) == server_id:
			return s
	return {}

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
		var p_type: String = str(p.get("type", "any"))
		var req_mark: String = "*" if req_arr.has(k) else ""
		var desc: String = str(p.get("description", "")).strip_edges()
		if desc.length() > 110:
			desc = desc.substr(0, 110) + "..."
		var desc_part: String = (": " + desc) if desc != "" else ""
		parts.append("%s%s (%s)%s" % [k, req_mark, p_type, desc_part])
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
		"",
		"Чтобы вызвать инструмент, выведи блок в точном формате:",
		fence + "mcp_call",
		"{\"serverId\": \"<ID сервиса>\", \"tool\": \"<имя инструмента>\", \"arguments\": { ... }}",
		fence,
		"",
		"Система выполнит указанные вызовы и пришлёт сообщение [MCP_TOOL_RESULTS] с реальными ответами. После этого либо сделай следующий шаг, либо дай аккуратный итоговый ответ в Markdown.",
		"",
		"ПОДКЛЮЧЁННЫЕ MCP-СЕРВИСЫ:"
	]

	for s in active:
		lines.append("\n### Сервис \"%s\" (serverId: \"%s\")" % [str(s.get("name", "MCP")), str(s.get("id", ""))])
		var instr: String = str(s.get("instructions", "")).strip_edges()
		if instr != "":
			lines.append("ОБЯЗАТЕЛЬНЫЕ ИНСТРУКЦИИ ПОЛЬЗОВАТЕЛЯ ДЛЯ ЭТОГО MCP:\n" + instr)
		lines.append("Доступные инструменты:")
		var tools_arr: Array = s.get("tools", [])
		for t_var in tools_arr:
			if not (t_var is Dictionary):
				continue
			var t: Dictionary = t_var
			var t_name: String = str(t.get("name", ""))
			var t_desc: String = str(t.get("description", "")).strip_edges()
			if t_desc.length() > 200:
				t_desc = t_desc.substr(0, 200) + "..."
			var desc_s: String = (" — " + t_desc) if t_desc != "" else ""
			lines.append("- %s%s%s%s\n  Параметры: %s" % [bt, t_name, bt, desc_s, _summarize_tool_params(t)])
	return "\n".join(lines)

func extract_mcp_calls(text: String) -> Array[Dictionary]:
	var calls: Array[Dictionary] = []
	var re: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60mcp_call\\s*([\\s\\S]*?)\\x60\\x60\\x60")
	var matches: Array[RegExMatch] = re.search_all(text)
	for m in matches:
		var raw_json: String = m.get_string(1).strip_edges()
		if raw_json == "":
			continue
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
			var t_name: String = str(item.get("tool", item.get("name", ""))).strip_edges()
			if t_name == "":
				continue
			var sid: String = str(item.get("serverId", item.get("server_id", ""))).strip_edges()
			var args_var: Variant = item.get("arguments", item.get("args", {}))
			var args: Dictionary = args_var if args_var is Dictionary else {}
			calls.append({
				"serverId": sid,
				"tool": t_name,
				"arguments": args
			})
	return calls

func strip_mcp_call_blocks(text: String) -> String:
	var re: RegEx = RegEx.create_from_string("(?is)\\x60\\x60\\x60mcp_call\\s*[\\s\\S]*?\\x60\\x60\\x60")
	return re.sub(text, "", true).strip_edges()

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
		"User-Agent: mwai-playground-mcp/0.4.5"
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

	var body_str: String = JSON.stringify(payload)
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
				"version": "0.4.5"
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
	# Best-effort initialized notification (update session_id if server refreshes it)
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

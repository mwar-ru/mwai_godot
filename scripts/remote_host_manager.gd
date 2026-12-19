class_name RemoteHostManager
extends Node

signal server_state_changed(running: bool, port: int)
signal discovered_devices_changed(devices: Array)
signal client_connected(device_info: Dictionary)
signal client_disconnected(reason: String)
signal client_state_received(snapshot: Dictionary)
signal client_error(message: String)
signal toast_requested(message: String)
signal remote_project_tree_received(rel_dir: String, entries: Array, err_msg: String)
signal remote_project_image_received(rel_path: String, data_dict: Dictionary, err_msg: String)

const HOST_CFG_PATH: String = "user://remote_host_config.json"
const SAVED_DEVICES_PATH: String = "user://remote_saved_devices.json"
const LAST_SESSION_PATH: String = "user://remote_last_session.json"
const DEFAULT_PORT: int = 18480
const DISCOVERY_PORT: int = 18481

var server_enabled: bool = false
var device_name: String = ""
var server_password: String = ""
var require_password_every_time: bool = false
var server_port: int = DEFAULT_PORT
var _trusted_tokens: Dictionary = {} # token -> {"created_at": unix, "client_name": str}

var _tcp_server: TCPServer = null
var _server_running: bool = false
var _clients: Array = [] # Array of {"peer": StreamPeerTCP, "buf": PackedByteArray, "created_ms": int}

var _udp_beacon: PacketPeerUDP = null
var _udp_listener: PacketPeerUDP = null
var _last_beacon_ms: int = 0
var _discovered_map: Dictionary = {} # "ip:port" -> Dictionary

# Client mode state (ephemeral — remote history is NEVER saved to local disk)
var client_active: bool = false
var client_host: String = ""
var client_port: int = DEFAULT_PORT
var client_device_name: String = ""
var client_token: String = ""
var client_require_pwd: bool = false
var _client_poll_timer: float = 0.0
var _client_poll_in_flight: bool = false
var _client_last_rev: String = ""
var _client_last_ws_rev: String = ""
var _client_last_log_rev: String = ""
var _client_fail_count: int = 0
var _http_poll: HTTPRequest = null
var _http_action: HTTPRequest = null
var _http_auth: HTTPRequest = null
var _action_queue: Array[Dictionary] = []
var _action_in_flight: bool = false
var _pending_auth_ctx: Dictionary = {}

var saved_devices: Array = [] # [{id, name, host, port, token, last_connected_at}]

# Host callbacks wired from Main
var on_build_host_snapshot: Callable = Callable()
var on_execute_host_action: Callable = Callable()
var on_build_project_tree: Callable = Callable()
var on_read_project_image: Callable = Callable()
var last_active_session: Dictionary = {}

func _ready() -> void:
	_load_host_config()
	_load_saved_devices()
	_load_last_session()
	_http_poll = HTTPRequest.new()
	_http_poll.timeout = 8.0
	_http_poll.request_completed.connect(_on_poll_request_completed)
	add_child(_http_poll)

	_http_action = HTTPRequest.new()
	_http_action.timeout = 20.0
	_http_action.request_completed.connect(_on_action_request_completed)
	add_child(_http_action)

	_http_auth = HTTPRequest.new()
	_http_auth.timeout = 10.0
	_http_auth.request_completed.connect(_on_auth_request_completed)
	add_child(_http_auth)

	if server_enabled:
		start_server()

func _exit_tree() -> void:
	stop_server()
	stop_lan_discovery_listener()

static func get_default_device_name() -> String:
	var n: String = OS.get_environment("COMPUTERNAME").strip_edges()
	if n == "":
		n = OS.get_environment("HOSTNAME").strip_edges()
	if n == "":
		n = OS.get_environment("USER").strip_edges()
	if n == "":
		n = OS.get_name()
	return n

static func get_local_ipv4_addresses() -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	for raw_ip in IP.get_local_addresses():
		var ip: String = str(raw_ip).strip_edges()
		if ip.contains(":") or ip == "127.0.0.1" or ip == "0.0.0.0" or ip.begins_with("169.254."):
			continue
		if not seen.has(ip):
			seen[ip] = true
			out.append(ip)
	return out

func _hash_secret(raw_pwd: String) -> String:
	return ("mwai_v1:" + raw_pwd).sha256_text()

func _generate_token() -> String:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var seed_str: String = "%d_%d_%d_%s" % [Time.get_ticks_usec(), rng.randi(), rng.randi(), device_name]
	return seed_str.sha256_text().substr(0, 40)

func _load_host_config() -> void:
	device_name = get_default_device_name()
	if not FileAccess.file_exists(HOST_CFG_PATH):
		return
	var f: FileAccess = FileAccess.open(HOST_CFG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	server_enabled = bool(d.get("server_enabled", false))
	var dn: String = str(d.get("device_name", "")).strip_edges()
	if dn != "":
		device_name = dn
	server_password = str(d.get("server_password", ""))
	require_password_every_time = bool(d.get("require_password_every_time", false))
	server_port = clampi(int(d.get("server_port", DEFAULT_PORT)), 1024, 65530)
	var tt_v: Variant = d.get("trusted_tokens", {})
	if tt_v is Dictionary:
		_trusted_tokens = (tt_v as Dictionary).duplicate(true)

func save_host_config() -> void:
	var d: Dictionary = {
		"server_enabled": server_enabled,
		"device_name": device_name.strip_edges() if device_name.strip_edges() != "" else get_default_device_name(),
		"server_password": server_password,
		"require_password_every_time": require_password_every_time,
		"server_port": server_port,
		"trusted_tokens": _trusted_tokens
	}
	var f: FileAccess = FileAccess.open(HOST_CFG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
		f.close()

func _load_saved_devices() -> void:
	saved_devices.clear()
	if not FileAccess.file_exists(SAVED_DEVICES_PATH):
		return
	var f: FileAccess = FileAccess.open(SAVED_DEVICES_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Array:
		for item in (parsed as Array):
			if item is Dictionary:
				saved_devices.append((item as Dictionary).duplicate(true))

func save_saved_devices() -> void:
	var f: FileAccess = FileAccess.open(SAVED_DEVICES_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(saved_devices))
		f.close()

func _load_last_session() -> void:
	last_active_session.clear()
	if not FileAccess.file_exists(LAST_SESSION_PATH):
		return
	var f: FileAccess = FileAccess.open(LAST_SESSION_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		last_active_session = (parsed as Dictionary).duplicate(true)

func _save_last_session() -> void:
	if last_active_session.is_empty():
		if FileAccess.file_exists(LAST_SESSION_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(LAST_SESSION_PATH))
		return
	var f: FileAccess = FileAccess.open(LAST_SESSION_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(last_active_session))
		f.close()

func _log_remote_event(level: String, title: String, details: String = "") -> void:
	var logger: Node = get_node_or_null("/root/AppLogger")
	if logger != null and logger.has_method("log_event"):
		logger.call("log_event", "remote", level, title, details)

func has_saved_last_session() -> bool:
	return not last_active_session.is_empty() and str(last_active_session.get("host", "")).strip_edges() != "" and str(last_active_session.get("token", "")).strip_edges() != ""

func try_auto_reconnect_last_session() -> bool:
	if client_active or not has_saved_last_session():
		return false
	var h: String = str(last_active_session.get("host", "")).strip_edges()
	var p: int = int(last_active_session.get("port", DEFAULT_PORT))
	var n: String = str(last_active_session.get("name", "")).strip_edges()
	var t: String = str(last_active_session.get("token", "")).strip_edges()
	if h == "" or t == "":
		return false
	_log_remote_event("INFO", "Автовосстановление удалённой сессии: %s" % (n if n != "" else h), "%s:%d" % [h, p])
	connect_to_host(h, p, n, "", t)
	return true

func upsert_saved_device(dev_name: String, host_addr: String, port_num: int, token_str: String, save_token: bool) -> void:
	var clean_host: String = host_addr.strip_edges()
	var clean_name: String = dev_name.strip_edges() if dev_name.strip_edges() != "" else clean_host
	var dev_id: String = "%s:%d" % [clean_host.to_lower(), port_num]
	var now_s: String = Time.get_datetime_string_from_system(false, true)
	var found_idx: int = -1
	for i in range(saved_devices.size()):
		if saved_devices[i] is Dictionary and str((saved_devices[i] as Dictionary).get("id", "")) == dev_id:
			found_idx = i
			break
	var rec: Dictionary = {
		"id": dev_id,
		"name": clean_name,
		"host": clean_host,
		"port": port_num,
		"token": token_str if save_token else "",
		"last_connected_at": now_s
	}
	if found_idx >= 0:
		saved_devices[found_idx] = rec
	else:
		saved_devices.insert(0, rec)
	save_saved_devices()

func remove_saved_device(dev_id: String) -> void:
	for i in range(saved_devices.size() - 1, -1, -1):
		if saved_devices[i] is Dictionary and str((saved_devices[i] as Dictionary).get("id", "")) == dev_id:
			saved_devices.remove_at(i)
	save_saved_devices()

func revoke_all_trusted_tokens() -> void:
	_trusted_tokens.clear()
	save_host_config()

func is_server_running() -> bool:
	return _server_running and _tcp_server != null and _tcp_server.is_listening()

func configure_and_apply_server(enabled_val: bool, dev_name: String, pwd: String, req_pwd_each: bool, port_val: int) -> Dictionary:
	var clean_name: String = dev_name.strip_edges()
	if clean_name == "":
		clean_name = get_default_device_name()
	var clean_port: int = clampi(port_val, 1024, 65530)
	if enabled_val and pwd.strip_edges() == "":
		return {"ok": false, "error": "Задайте пароль для удалённого доступа"}
	var need_restart: bool = is_server_running() and (clean_port != server_port)
	var pwd_changed: bool = (pwd != server_password)
	server_enabled = enabled_val
	device_name = clean_name
	server_password = pwd
	require_password_every_time = req_pwd_each
	server_port = clean_port
	if pwd_changed or req_pwd_each:
		_trusted_tokens.clear()
	save_host_config()
	if enabled_val:
		if need_restart:
			stop_server()
		if not is_server_running():
			var ok_s: bool = start_server()
			if not ok_s:
				server_enabled = false
				save_host_config()
				return {"ok": false, "error": "Не удалось открыть порт %d (возможно, занят другим приложением)" % server_port}
	else:
		stop_server()
	return {"ok": true}

func start_server() -> bool:
	stop_server()
	_tcp_server = TCPServer.new()
	var err: Error = _tcp_server.listen(server_port, "0.0.0.0")
	if err != OK:
		_tcp_server = null
		_server_running = false
		server_state_changed.emit(false, server_port)
		return false
	_server_running = true
	_udp_beacon = PacketPeerUDP.new()
	_udp_beacon.set_broadcast_enabled(true)
	_udp_beacon.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	_last_beacon_ms = 0
	server_state_changed.emit(true, server_port)
	return true

func stop_server() -> void:
	for c_v in _clients:
		if c_v is Dictionary:
			var p: StreamPeerTCP = (c_v as Dictionary).get("peer", null) as StreamPeerTCP
			if p != null:
				p.disconnect_from_host()
	_clients.clear()
	if _tcp_server != null:
		_tcp_server.stop()
		_tcp_server = null
	if _udp_beacon != null:
		_udp_beacon.close()
		_udp_beacon = null
	var was_running: bool = _server_running
	_server_running = false
	if was_running:
		server_state_changed.emit(false, server_port)

func start_lan_discovery_listener() -> void:
	if _udp_listener != null:
		return
	_udp_listener = PacketPeerUDP.new()
	var err: Error = _udp_listener.bind(DISCOVERY_PORT, "0.0.0.0")
	if err != OK:
		_udp_listener.close()
		_udp_listener = null

func stop_lan_discovery_listener() -> void:
	if _udp_listener != null:
		_udp_listener.close()
		_udp_listener = null

func get_discovered_devices() -> Array:
	var now_ms: int = Time.get_ticks_msec()
	var out: Array = []
	var expired: Array[String] = []
	for k in _discovered_map.keys():
		var d: Dictionary = _discovered_map[k]
		if now_ms - int(d.get("seen_ms", 0)) > 15000:
			expired.append(str(k))
		else:
			out.append(d.duplicate(true))
	for ek in expired:
		_discovered_map.erase(ek)
	return out

func _process(delta: float) -> void:
	if _server_running and _tcp_server != null:
		_poll_tcp_server()
		_send_lan_beacon_if_due()
	if _udp_listener != null:
		_poll_udp_discovery()
	if client_active:
		_client_poll_timer += delta
		if _client_poll_timer >= 0.65 and not _client_poll_in_flight:
			_client_poll_timer = 0.0
			_client_fetch_state()

func _send_lan_beacon_if_due() -> void:
	if _udp_beacon == null:
		return
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_beacon_ms < 2500:
		return
	_last_beacon_ms = now_ms
	var payload: Dictionary = {
		"app": "mwai_playground",
		"name": device_name,
		"port": server_port,
		"require_password_every_time": require_password_every_time
	}
	_udp_beacon.put_packet(JSON.stringify(payload).to_utf8_buffer())

func _poll_udp_discovery() -> void:
	var changed: bool = false
	var my_ips: Array[String] = get_local_ipv4_addresses()
	while _udp_listener != null and _udp_listener.get_available_packet_count() > 0:
		var pkt: PackedByteArray = _udp_listener.get_packet()
		var sender_ip: String = _udp_listener.get_packet_ip()
		if sender_ip == "" or sender_ip == "127.0.0.1":
			continue
		var parsed: Variant = JSON.parse_string(pkt.get_string_from_utf8())
		if not (parsed is Dictionary):
			continue
		var d: Dictionary = parsed as Dictionary
		if str(d.get("app", "")) != "mwai_playground":
			continue
		var p_port: int = int(d.get("port", DEFAULT_PORT))
		var p_name: String = str(d.get("name", sender_ip)).strip_edges()
		if _server_running and p_port == server_port and my_ips.has(sender_ip):
			continue
		var key: String = "%s:%d" % [sender_ip, p_port]
		var prev_has: bool = _discovered_map.has(key)
		_discovered_map[key] = {
			"name": p_name,
			"host": sender_ip,
			"port": p_port,
			"require_password_every_time": bool(d.get("require_password_every_time", false)),
			"seen_ms": Time.get_ticks_msec()
		}
		if not prev_has:
			changed = true
	if changed:
		discovered_devices_changed.emit(get_discovered_devices())

func _poll_tcp_server() -> void:
	while _tcp_server.is_connection_available():
		var peer: StreamPeerTCP = _tcp_server.take_connection()
		if peer != null:
			peer.set_no_delay(true)
			_clients.append({
				"peer": peer,
				"buf": PackedByteArray(),
				"out_buf": PackedByteArray(),
				"out_offset": 0,
				"writing": false,
				"created_ms": Time.get_ticks_msec()
			})

	var now_ms: int = Time.get_ticks_msec()
	for i in range(_clients.size() - 1, -1, -1):
		var c: Dictionary = _clients[i]
		var peer: StreamPeerTCP = c["peer"] as StreamPeerTCP
		peer.poll()
		var st: int = peer.get_status()
		if st == StreamPeerTCP.STATUS_NONE or st == StreamPeerTCP.STATUS_ERROR or (now_ms - int(c["created_ms"]) > 25000):
			peer.disconnect_from_host()
			_clients.remove_at(i)
			continue
		if bool(c.get("writing", false)):
			var ob: PackedByteArray = c["out_buf"] as PackedByteArray
			var off: int = int(c.get("out_offset", 0))
			if off < ob.size():
				var end_i: int = mini(ob.size(), off + 65536)
				var chunk: PackedByteArray = ob.slice(off, end_i)
				var wr: Array = peer.put_partial_data(chunk)
				var err_code: int = int(wr[0])
				var sent_n: int = int(wr[1])
				if err_code != OK:
					peer.disconnect_from_host()
					_clients.remove_at(i)
					continue
				off += sent_n
				c["out_offset"] = off
			if off >= ob.size():
				peer.disconnect_from_host()
				_clients.remove_at(i)
			continue
		var avail: int = peer.get_available_bytes()
		if avail > 0:
			var got: Array = peer.get_data(avail)
			if int(got[0]) == OK and got[1] is PackedByteArray:
				var buf: PackedByteArray = c["buf"] as PackedByteArray
				buf.append_array(got[1] as PackedByteArray)
				c["buf"] = buf
		var req_check: Dictionary = _try_parse_http_request(c["buf"] as PackedByteArray)
		if bool(req_check.get("ready", false)):
			var resp_pkt: PackedByteArray = _handle_http_request(req_check)
			c["out_buf"] = resp_pkt
			c["out_offset"] = 0
			c["writing"] = true
			var wr0: Array = peer.put_partial_data(resp_pkt.slice(0, mini(resp_pkt.size(), 65536)))
			if int(wr0[0]) != OK:
				peer.disconnect_from_host()
				_clients.remove_at(i)
			else:
				var sent0: int = int(wr0[1])
				c["out_offset"] = sent0
				if sent0 >= resp_pkt.size():
					peer.disconnect_from_host()
					_clients.remove_at(i)

func _try_parse_http_request(raw: PackedByteArray) -> Dictionary:
	if raw.size() < 12:
		return {"ready": false}
	var text: String = raw.get_string_from_utf8()
	var sep_idx: int = text.find("\r\n\r\n")
	if sep_idx == -1:
		return {"ready": false}
	var head_str: String = text.substr(0, sep_idx)
	var lines: PackedStringArray = head_str.split("\r\n")
	if lines.is_empty():
		return {"ready": false}
	var req_parts: PackedStringArray = lines[0].split(" ", false)
	if req_parts.size() < 2:
		return {"ready": false}
	var method: String = req_parts[0].to_upper()
	var path: String = req_parts[1]
	var headers: Dictionary = {}
	for li in range(1, lines.size()):
		var colon: int = lines[li].find(":")
		if colon > 0:
			headers[lines[li].substr(0, colon).strip_edges().to_lower()] = lines[li].substr(colon + 1).strip_edges()
	var content_len: int = int(str(headers.get("content-length", "0")))
	var header_bytes_len: int = (head_str + "\r\n\r\n").to_utf8_buffer().size()
	if raw.size() < header_bytes_len + content_len:
		return {"ready": false}
	var body_bytes: PackedByteArray = raw.slice(header_bytes_len, header_bytes_len + content_len) if content_len > 0 else PackedByteArray()
	return {
		"ready": true,
		"method": method,
		"path": path,
		"headers": headers,
		"body": body_bytes.get_string_from_utf8()
	}

func _build_http_json_packet(status_code: int, status_text: String, payload: Dictionary) -> PackedByteArray:
	var body_bytes: PackedByteArray = JSON.stringify(payload).to_utf8_buffer()
	var hdr: String = "HTTP/1.1 %d %s\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [status_code, status_text, body_bytes.size()]
	var pkt: PackedByteArray = hdr.to_utf8_buffer()
	pkt.append_array(body_bytes)
	return pkt

static func _parse_query_params(full_path: String) -> Dictionary:
	var out: Dictionary = {}
	var q_pos: int = full_path.find("?")
	if q_pos == -1:
		return out
	var qs: String = full_path.substr(q_pos + 1)
	for pair in qs.split("&", false):
		var eq: int = pair.find("=")
		if eq > 0:
			var k: String = pair.substr(0, eq).uri_decode()
			var v: String = pair.substr(eq + 1).uri_decode()
			out[k] = v
	return out

func _is_bearer_authorized(headers: Dictionary) -> bool:
	var auth_h: String = str(headers.get("authorization", "")).strip_edges()
	if not auth_h.begins_with("Bearer "):
		return false
	var tok: String = auth_h.substr(7).strip_edges()
	return tok != "" and _trusted_tokens.has(tok)

func _handle_http_request(req: Dictionary) -> PackedByteArray:
	var method: String = str(req.get("method", "GET"))
	var full_path: String = str(req.get("path", "/"))
	var path_only: String = full_path.split("?", true, 1)[0]
	var query_params: Dictionary = _parse_query_params(full_path)
	var headers: Dictionary = req.get("headers", {}) as Dictionary
	var body_str: String = str(req.get("body", ""))

	if method == "GET" and path_only == "/api/ping":
		return _build_http_json_packet(200, "OK", {
			"ok": true,
			"app": "mwai_playground",
			"device_name": device_name,
			"require_password_every_time": require_password_every_time
		})

	if method == "POST" and path_only == "/api/auth":
		var parsed: Variant = JSON.parse_string(body_str)
		if not (parsed is Dictionary):
			return _build_http_json_packet(400, "Bad Request", {"ok": false, "error": "Некорректный JSON"})
		var bd: Dictionary = parsed as Dictionary
		var req_name: String = str(bd.get("device_name", "")).strip_edges()
		var req_pwd: String = str(bd.get("password", ""))
		var req_tok: String = str(bd.get("token", "")).strip_edges()
		var client_lbl: String = str(bd.get("client_name", "Client")).strip_edges()

		# Проверка имени устройства (если клиент его указал)
		if req_name != "" and req_name.to_lower() != device_name.strip_edges().to_lower():
			return _build_http_json_packet(401, "Unauthorized", {"ok": false, "error": "Имя устройства не совпадает (на сервере: «%s»)" % device_name})

		# Авторизация по сохранённому токену (если на сервере НЕ включён запрос пароля каждый раз)
		if req_tok != "" and not require_password_every_time and _trusted_tokens.has(req_tok):
			return _build_http_json_packet(200, "OK", {
				"ok": true,
				"token": req_tok,
				"device_name": device_name,
				"require_password_every_time": false
			})

		if req_pwd == "":
			return _build_http_json_packet(401, "Unauthorized", {
				"ok": false,
				"need_password": true,
				"device_name": device_name,
				"error": "Требуется пароль сервера"
			})

		if req_pwd != server_password:
			return _build_http_json_packet(401, "Unauthorized", {"ok": false, "error": "Неверный пароль"})

		var new_tok: String = _generate_token()
		_trusted_tokens[new_tok] = {
			"created_at": Time.get_unix_time_from_system(),
			"client_name": client_lbl
		}
		if not require_password_every_time:
			save_host_config()
		toast_requested.emit("🌐 Подключился клиент: %s" % client_lbl)
		return _build_http_json_packet(200, "OK", {
			"ok": true,
			"token": new_tok,
			"device_name": device_name,
			"require_password_every_time": require_password_every_time
		})

	if not _is_bearer_authorized(headers):
		return _build_http_json_packet(401, "Unauthorized", {"ok": false, "error": "Сессия не авторизована"})

	if method == "GET" and path_only == "/api/state":
		var snap: Dictionary = {}
		if on_build_host_snapshot.is_valid():
			var s_v: Variant = on_build_host_snapshot.call(query_params)
			if s_v is Dictionary:
				snap = s_v as Dictionary
		snap["ok"] = true
		snap["device_name"] = device_name
		return _build_http_json_packet(200, "OK", snap)

	if method == "POST" and path_only == "/api/action":
		var act_v: Variant = JSON.parse_string(body_str)
		if not (act_v is Dictionary):
			return _build_http_json_packet(400, "Bad Request", {"ok": false, "error": "Некорректная команда"})
		var res: Dictionary = {"ok": false, "error": "Хост не готов"}
		if on_execute_host_action.is_valid():
			var r_v: Variant = on_execute_host_action.call(act_v as Dictionary)
			if r_v is Dictionary:
				res = r_v as Dictionary
		return _build_http_json_packet(200, "OK", res)

	if method == "GET" and path_only == "/api/project/tree":
		var rel_dir: String = str(query_params.get("path", "")).strip_edges()
		var t_res: Dictionary = {"ok": false, "error": "Дерево проекта недоступно на хосте", "entries": []}
		if on_build_project_tree.is_valid():
			var tr_v: Variant = on_build_project_tree.call(rel_dir)
			if tr_v is Dictionary:
				t_res = tr_v as Dictionary
		return _build_http_json_packet(200, "OK", t_res)

	if method == "GET" and path_only == "/api/project/image":
		var img_rel: String = str(query_params.get("path", "")).strip_edges()
		var i_res: Dictionary = {"ok": false, "error": "Чтение изображений недоступно на хосте"}
		if on_read_project_image.is_valid():
			var ir_v: Variant = on_read_project_image.call(img_rel)
			if ir_v is Dictionary:
				i_res = ir_v as Dictionary
		return _build_http_json_packet(200, "OK", i_res)

	return _build_http_json_packet(404, "Not Found", {"ok": false, "error": "App-to-App Remote API only"})

# ==================== CLIENT MODE ====================

func connect_to_host(host_addr: String, port_num: int, target_device_name: String, pwd: String, saved_token: String = "") -> void:
	var clean_host: String = host_addr.strip_edges().trim_prefix("http://").trim_prefix("https://").trim_suffix("/")
	if clean_host == "":
		client_error.emit("Укажите IP или Tailscale-адрес сервера")
		return
	var p: int = clampi(port_num, 1024, 65530)
	_http_auth.cancel_request()
	_pending_auth_ctx = {
		"host": clean_host,
		"port": p,
		"device_name": target_device_name.strip_edges(),
		"had_password": pwd != ""
	}
	var payload: Dictionary = {
		"device_name": target_device_name.strip_edges(),
		"password": pwd,
		"token": saved_token,
		"client_name": get_default_device_name()
	}
	var url: String = "http://%s:%d/api/auth" % [clean_host, p]
	var err: Error = _http_auth.request(url, PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		client_error.emit("Ошибка сети при подключении к %s:%d" % [clean_host, p])

func _on_auth_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		client_error.emit("Не удалось связаться с сервером %s:%d (проверьте сеть/Tailscale и порт)" % [str(_pending_auth_ctx.get("host", "")), int(_pending_auth_ctx.get("port", DEFAULT_PORT))])
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	var d: Dictionary = parsed as Dictionary if parsed is Dictionary else {}
	if response_code != 200 or not bool(d.get("ok", false)):
		client_error.emit(str(d.get("error", "Ошибка авторизации (HTTP %d)" % response_code)))
		return
	client_active = true
	client_host = str(_pending_auth_ctx.get("host", ""))
	client_port = int(_pending_auth_ctx.get("port", DEFAULT_PORT))
	client_device_name = str(d.get("device_name", _pending_auth_ctx.get("device_name", client_host)))
	client_token = str(d.get("token", ""))
	client_require_pwd = bool(d.get("require_password_every_time", false))
	_client_last_rev = ""
	_client_last_ws_rev = ""
	_client_last_log_rev = ""
	_client_fail_count = 0
	_client_poll_timer = 0.0
	_action_queue.clear()
	_action_in_flight = false
	upsert_saved_device(client_device_name, client_host, client_port, client_token, not client_require_pwd)
	if not client_require_pwd and client_token != "":
		last_active_session = {
			"host": client_host,
			"port": client_port,
			"name": client_device_name,
			"token": client_token
		}
		_save_last_session()
	_log_remote_event("INFO", "Подключено к хосту: %s" % client_device_name, "%s:%d" % [client_host, client_port])
	client_connected.emit({
		"name": client_device_name,
		"host": client_host,
		"port": client_port,
		"require_password_every_time": client_require_pwd
	})
	_client_fetch_state()

func disconnect_client(reason: String = "", clear_saved_session: bool = true) -> void:
	if not client_active:
		if clear_saved_session and not last_active_session.is_empty():
			last_active_session.clear()
			_save_last_session()
		return
	client_active = false
	_client_poll_in_flight = false
	_client_last_rev = ""
	_client_last_ws_rev = ""
	_client_last_log_rev = ""
	_client_fail_count = 0
	_action_queue.clear()
	_action_in_flight = false
	if clear_saved_session:
		last_active_session.clear()
		_save_last_session()
	if _http_poll != null:
		_http_poll.cancel_request()
	if _http_action != null:
		_http_action.cancel_request()
	_log_remote_event("INFO", "Отключено от хоста", reason)
	client_disconnected.emit(reason)

func force_refresh_client_state() -> void:
	if not client_active:
		return
	_client_last_rev = ""
	_client_last_ws_rev = ""
	_client_last_log_rev = ""
	if not _client_poll_in_flight:
		_client_fetch_state()

func _client_fetch_state() -> void:
	if not client_active or _http_poll == null or _client_poll_in_flight:
		return
	_client_poll_in_flight = true
	var url: String = "http://%s:%d/api/state?rev=%s&ws_rev=%s&log_rev=%s" % [
		client_host,
		client_port,
		_client_last_rev.uri_encode(),
		_client_last_ws_rev.uri_encode(),
		_client_last_log_rev.uri_encode()
	]
	var hdrs: PackedStringArray = PackedStringArray(["Authorization: Bearer " + client_token])
	var err: Error = _http_poll.request(url, hdrs, HTTPClient.METHOD_GET)
	if err != OK:
		_client_poll_in_flight = false
		_client_fail_count += 1
		if _client_fail_count >= 6:
			disconnect_client("Потеряна связь с сервером")

func _on_poll_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_client_poll_in_flight = false
	if not client_active:
		return
	if response_code == 401:
		disconnect_client("Сервер сбросил сессию — подключитесь повторно")
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_client_fail_count += 1
		if _client_fail_count >= 6:
			disconnect_client("Сервер перестал отвечать")
		return
	_client_fail_count = 0
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		return
	var snap: Dictionary = parsed as Dictionary
	if bool(snap.get("unchanged", false)):
		return
	var rev: String = str(snap.get("rev", ""))
	var ws_rev: String = str(snap.get("ws_rev", ""))
	if ws_rev != "":
		_client_last_ws_rev = ws_rev
	var log_rev: String = str(snap.get("log_rev", ""))
	if log_rev != "":
		_client_last_log_rev = log_rev
	if rev == "" or rev != _client_last_rev:
		_client_last_rev = rev
		client_state_received.emit(snap)

func client_send_action(action_name: String, params: Dictionary = {}) -> void:
	if not client_active or _http_action == null:
		return
	var payload: Dictionary = params.duplicate(true)
	payload["action"] = action_name
	if action_name == "send_chat" and str(payload.get("sender_device", "")).strip_edges() == "":
		payload["sender_device"] = get_default_device_name()
	_action_queue.append(payload)
	if not _action_in_flight:
		_dispatch_next_client_action()

func client_fetch_project_tree(rel_dir: String = "") -> void:
	if not client_active:
		return
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = 10.0
	add_child(req)
	var clean_rel: String = rel_dir.strip_edges()
	req.request_completed.connect(func(result: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray):
		req.queue_free()
		if not client_active:
			return
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			remote_project_tree_received.emit(clean_rel, [], "Ошибка загрузки дерева (HTTP %d)" % code)
			return
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary and bool((parsed as Dictionary).get("ok", false)):
			var pd: Dictionary = parsed as Dictionary
			var arr_v: Variant = pd.get("entries", [])
			remote_project_tree_received.emit(clean_rel, arr_v as Array if arr_v is Array else [], "")
		else:
			var err_s: String = str((parsed as Dictionary).get("error", "Не удалось прочитать папку")) if parsed is Dictionary else "Некорректный ответ сервера"
			remote_project_tree_received.emit(clean_rel, [], err_s)
	)
	var url: String = "http://%s:%d/api/project/tree?path=%s" % [client_host, client_port, clean_rel.uri_encode()]
	var hdrs: PackedStringArray = PackedStringArray(["Authorization: Bearer " + client_token])
	var err: Error = req.request(url, hdrs, HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		remote_project_tree_received.emit(clean_rel, [], "Ошибка запроса дерева")

func client_fetch_project_image(rel_path: String) -> void:
	if not client_active:
		return
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = 18.0
	add_child(req)
	var clean_rel: String = rel_path.strip_edges()
	req.request_completed.connect(func(result: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray):
		req.queue_free()
		if not client_active:
			return
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			remote_project_image_received.emit(clean_rel, {}, "Ошибка загрузки картинки (HTTP %d)" % code)
			return
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary and bool((parsed as Dictionary).get("ok", false)):
			remote_project_image_received.emit(clean_rel, parsed as Dictionary, "")
		else:
			var err_s: String = str((parsed as Dictionary).get("error", "Не удалось загрузить изображение")) if parsed is Dictionary else "Некорректный ответ сервера"
			remote_project_image_received.emit(clean_rel, {}, err_s)
	)
	var url: String = "http://%s:%d/api/project/image?path=%s" % [client_host, client_port, clean_rel.uri_encode()]
	var hdrs: PackedStringArray = PackedStringArray(["Authorization: Bearer " + client_token])
	var err: Error = req.request(url, hdrs, HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		remote_project_image_received.emit(clean_rel, {}, "Ошибка запроса изображения")

func _dispatch_next_client_action() -> void:
	if not client_active or _http_action == null or _action_in_flight or _action_queue.is_empty():
		return
	_action_in_flight = true
	var payload: Dictionary = _action_queue.pop_front() as Dictionary
	var url: String = "http://%s:%d/api/action" % [client_host, client_port]
	var hdrs: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + client_token
	])
	var err: Error = _http_action.request(url, hdrs, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		_action_in_flight = false
		toast_requested.emit("⚠️ Не удалось отправить команду на сервер")
		call_deferred("_dispatch_next_client_action")

func _on_action_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_action_in_flight = false
	if not client_active:
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		toast_requested.emit("⚠️ Команда не доставлена на сервер (HTTP %d)" % response_code)
	else:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary:
			var pd: Dictionary = parsed as Dictionary
			if not bool(pd.get("ok", true)):
				toast_requested.emit("⚠️ " + str(pd.get("error", "Ошибка на сервере")))
			elif str(pd.get("toast", "")) != "":
				toast_requested.emit(str(pd.get("toast", "")))
	if not _action_queue.is_empty():
		_dispatch_next_client_action()
	else:
		_client_poll_timer = 0.55

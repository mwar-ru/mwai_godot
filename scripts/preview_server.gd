class_name PreviewServer
extends Node

const PORT_START: int = 18420
const PORT_END: int = 18460
const MAX_REQUEST_BYTES: int = 65536
const CLIENT_TIMEOUT_MS: int = 3500
const CLOSE_GRACE_MS: int = 180

var _tcp: TCPServer = null
var _clients: Array[Dictionary] = []
var _port: int = 0
var _project_dir: String = ""
var _preview_dir: String = ""
var _version_counter: int = 1

func is_running() -> bool:
	return _tcp != null and _tcp.is_listening() and _port > 0

func get_url() -> String:
	if not is_running():
		return ""
	return "http://127.0.0.1:%d/" % _port

func get_preview_dir() -> String:
	return _preview_dir

func get_project_dir() -> String:
	return _project_dir

func bump_version() -> void:
	_version_counter += 1

func start_for_project(project_dir: String, preview_dir_name: String = ".mwai_preview") -> Dictionary:
	var norm_proj: String = project_dir.strip_edges().replace("\\", "/")
	while norm_proj.ends_with("/") and norm_proj.length() > 1 and not (norm_proj.length() == 3 and norm_proj[1] == ":"):
		norm_proj = norm_proj.substr(0, norm_proj.length() - 1)
	if norm_proj == "" or not DirAccess.dir_exists_absolute(norm_proj):
		return {"ok": false, "error": "Папка проекта не найдена."}
	var prev_dir: String = norm_proj.path_join(preview_dir_name)
	if not DirAccess.dir_exists_absolute(prev_dir):
		return {"ok": false, "error": "Папка предпросмотра %s не найдена." % preview_dir_name}
	if is_running() and _project_dir == norm_proj and _preview_dir == prev_dir:
		bump_version()
		return {"ok": true, "url": get_url(), "port": _port}
	stop_server()
	_project_dir = norm_proj
	_preview_dir = prev_dir
	_tcp = TCPServer.new()
	var bound_port: int = 0
	for p in range(PORT_START, PORT_END + 1):
		if _tcp.listen(p, "127.0.0.1") == OK:
			bound_port = p
			break
	if bound_port == 0:
		if _tcp.listen(0, "127.0.0.1") == OK:
			bound_port = _tcp.get_local_port()
	if bound_port <= 0 or not _tcp.is_listening():
		_tcp = null
		_port = 0
		return {"ok": false, "error": "Не удалось запустить локальный HTTP-сервер на 127.0.0.1."}
	_port = bound_port
	_version_counter += 1
	return {"ok": true, "url": get_url(), "port": _port}

func stop_server() -> void:
	for c in _clients:
		var peer: StreamPeerTCP = c.get("peer", null) as StreamPeerTCP
		if peer != null:
			peer.disconnect_from_host()
	_clients.clear()
	if _tcp != null:
		_tcp.stop()
		_tcp = null
	_port = 0
	_project_dir = ""
	_preview_dir = ""

func _exit_tree() -> void:
	stop_server()

func _process(_delta: float) -> void:
	if _tcp == null or not _tcp.is_listening():
		return
	var accepted: int = 0
	while _tcp.is_connection_available() and accepted < 12:
		var conn: StreamPeerTCP = _tcp.take_connection()
		if conn != null:
			conn.set_no_delay(true)
			_clients.append({
				"peer": conn,
				"buf": "",
				"created_ms": Time.get_ticks_msec(),
				"responded_ms": 0
			})
		accepted += 1
	if _clients.is_empty():
		return
	var now_ms: int = Time.get_ticks_msec()
	for i in range(_clients.size() - 1, -1, -1):
		var c: Dictionary = _clients[i]
		var peer: StreamPeerTCP = c.get("peer", null) as StreamPeerTCP
		if peer == null:
			_clients.remove_at(i)
			continue
		peer.poll()
		var st: int = peer.get_status()
		var resp_ms: int = int(c.get("responded_ms", 0))
		if resp_ms > 0:
			if st != StreamPeerTCP.STATUS_CONNECTED or (now_ms - resp_ms) >= CLOSE_GRACE_MS:
				peer.disconnect_from_host()
				_clients.remove_at(i)
			continue
		if st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
			peer.disconnect_from_host()
			_clients.remove_at(i)
			continue
		if (now_ms - int(c.get("created_ms", now_ms))) > CLIENT_TIMEOUT_MS:
			peer.disconnect_from_host()
			_clients.remove_at(i)
			continue
		if st != StreamPeerTCP.STATUS_CONNECTED:
			continue
		var avail: int = peer.get_available_bytes()
		if avail > 0:
			var rd: Array = peer.get_data(mini(avail, MAX_REQUEST_BYTES))
			if rd.size() >= 2 and int(rd[0]) == OK:
				var chunk: PackedByteArray = rd[1] as PackedByteArray
				var next_buf: String = str(c.get("buf", "")) + chunk.get_string_from_utf8()
				c["buf"] = next_buf
				if next_buf.length() > MAX_REQUEST_BYTES:
					_send_text_response(peer, 413, "Payload Too Large", "text/plain; charset=utf-8", "Request too large")
					c["responded_ms"] = now_ms
					continue
				if next_buf.contains("\r\n\r\n") or next_buf.contains("\n\n"):
					_handle_http_request(peer, next_buf)
					c["responded_ms"] = now_ms

func _handle_http_request(peer: StreamPeerTCP, raw_req: String) -> void:
	var first_nl: int = raw_req.find("\n")
	var req_line: String = (raw_req.substr(0, first_nl) if first_nl != -1 else raw_req).strip_edges()
	var parts: PackedStringArray = req_line.split(" ", false)
	if parts.size() < 2:
		_send_text_response(peer, 400, "Bad Request", "text/plain; charset=utf-8", "Bad Request")
		return
	var method: String = parts[0].to_upper()
	if method != "GET" and method != "HEAD":
		_send_text_response(peer, 405, "Method Not Allowed", "text/plain; charset=utf-8", "Only GET/HEAD allowed")
		return
	var raw_target: String = parts[1]
	var q_pos: int = raw_target.find("?")
	if q_pos != -1:
		raw_target = raw_target.substr(0, q_pos)
	var h_pos: int = raw_target.find("#")
	if h_pos != -1:
		raw_target = raw_target.substr(0, h_pos)
	var clean_path: String = _url_decode(raw_target).replace("\\", "/")

	if clean_path == "/__mwai_ver":
		_send_text_response(peer, 200, "OK", "text/plain; charset=utf-8", str(_version_counter), method == "HEAD")
		return

	var base_root: String = _preview_dir
	var rel_sub: String = clean_path
	var is_project_asset: bool = false
	if clean_path.begins_with("/__project/"):
		base_root = _project_dir
		rel_sub = clean_path.substr("/__project/".length())
		is_project_asset = true
	else:
		if rel_sub.begins_with("/"):
			rel_sub = rel_sub.substr(1)
		if rel_sub == "" or rel_sub.ends_with("/"):
			rel_sub += "index.html"

	var resolved: String = _resolve_safe_file(base_root, rel_sub, is_project_asset)
	if resolved == "" or not FileAccess.file_exists(resolved):
		_send_text_response(peer, 404, "Not Found", "text/plain; charset=utf-8", "Not Found: " + clean_path, method == "HEAD")
		return

	var ext: String = resolved.get_extension().to_lower()
	var mime: String = _mime_for_ext(ext)
	var f: FileAccess = FileAccess.open(resolved, FileAccess.READ)
	if f == null:
		_send_text_response(peer, 500, "Internal Server Error", "text/plain; charset=utf-8", "Failed to read file", method == "HEAD")
		return
	var body: PackedByteArray = f.get_buffer(f.get_length())
	f.close()

	if not is_project_asset and (ext == "html" or ext == "htm"):
		var html_txt: String = body.get_string_from_utf8()
		var injected: String = _inject_live_reload_script(html_txt)
		body = injected.to_utf8_buffer()

	_send_bytes_response(peer, 200, "OK", mime, body, method == "HEAD")

func _resolve_safe_file(root_dir: String, rel_path: String, block_sensitive: bool) -> String:
	if root_dir == "":
		return ""
	var cleaned: String = rel_path.strip_edges().replace("\\", "/")
	while cleaned.begins_with("/"):
		cleaned = cleaned.substr(1)
	if cleaned == "" or cleaned.contains(String.chr(0)) or cleaned.contains(":"):
		return ""
	var segs: PackedStringArray = cleaned.split("/", false)
	var safe_segs: Array[String] = []
	for seg in segs:
		var s: String = seg.strip_edges()
		if s == "" or s == ".":
			continue
		if s == "..":
			return ""
		if block_sensitive:
			var low: String = s.to_lower()
			if low == ".git" or low == ".mwai_project" or low.begins_with(".env"):
				return ""
		safe_segs.append(s)
	if safe_segs.is_empty():
		return ""
	var joined: String = root_dir.path_join("/".join(safe_segs)).replace("\\", "/")
	var root_prefix: String = root_dir.replace("\\", "/")
	if not root_prefix.ends_with("/"):
		root_prefix += "/"
	var check_a: String = joined.to_lower() if OS.get_name() == "Windows" else joined
	var check_b: String = root_prefix.to_lower() if OS.get_name() == "Windows" else root_prefix
	if not check_a.begins_with(check_b):
		return ""
	return joined

func _inject_live_reload_script(html_txt: String) -> String:
	if html_txt.contains("/__mwai_ver"):
		return html_txt
	var snippet: String = "\n<script>(function(){var v=null;setInterval(function(){fetch('/__mwai_ver',{cache:'no-store'}).then(function(r){return r.ok?r.text():null;}).then(function(t){if(!t)return;if(v===null){v=t;}else if(t!==v){location.reload();}}).catch(function(){});},1200);})();</script>\n"
	var low: String = html_txt.to_lower()
	var idx: int = low.rfind("</body>")
	if idx != -1:
		return html_txt.substr(0, idx) + snippet + html_txt.substr(idx)
	return html_txt + snippet

func _send_text_response(peer: StreamPeerTCP, code: int, status_txt: String, mime: String, text: String, head_only: bool = false) -> void:
	_send_bytes_response(peer, code, status_txt, mime, text.to_utf8_buffer(), head_only)

func _send_bytes_response(peer: StreamPeerTCP, code: int, status_txt: String, mime: String, body: PackedByteArray, head_only: bool = false) -> void:
	var hdr: String = "HTTP/1.1 %d %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store, no-cache, must-revalidate\r\nConnection: close\r\n\r\n" % [
		code, status_txt, mime, body.size()
	]
	var out: PackedByteArray = hdr.to_utf8_buffer()
	if not head_only and not body.is_empty():
		out.append_array(body)
	peer.put_data(out)

static func _url_decode(raw: String) -> String:
	var out_bytes: PackedByteArray = PackedByteArray()
	var i: int = 0
	var n: int = raw.length()
	while i < n:
		var ch: String = raw.substr(i, 1)
		if ch == "%" and i + 2 < n:
			var hex_s: String = raw.substr(i + 1, 2)
			if hex_s.is_valid_hex_number(false):
				out_bytes.append(hex_s.hex_to_int())
				i += 3
				continue
		if ch == "+":
			out_bytes.append(32)
		else:
			out_bytes.append_array(ch.to_utf8_buffer())
		i += 1
	return out_bytes.get_string_from_utf8()

static func _mime_for_ext(ext: String) -> String:
	match ext:
		"html", "htm":
			return "text/html; charset=utf-8"
		"css":
			return "text/css; charset=utf-8"
		"js", "mjs":
			return "application/javascript; charset=utf-8"
		"json", "map":
			return "application/json; charset=utf-8"
		"svg":
			return "image/svg+xml"
		"png":
			return "image/png"
		"jpg", "jpeg":
			return "image/jpeg"
		"webp":
			return "image/webp"
		"gif":
			return "image/gif"
		"ico":
			return "image/x-icon"
		"wasm":
			return "application/wasm"
		"wav":
			return "audio/wav"
		"mp3":
			return "audio/mpeg"
		"ogg":
			return "audio/ogg"
		"woff2":
			return "font/woff2"
		"woff":
			return "font/woff"
		"ttf":
			return "font/ttf"
		"txt", "md":
			return "text/plain; charset=utf-8"
		_:
			return "application/octet-stream"

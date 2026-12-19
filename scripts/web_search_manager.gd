class_name WebSearchManager
extends RefCounted

const SERVER_ID: String = "__builtin_web__"
const SERVER_NAME: String = "Веб-поиск"
const USER_AGENT: String = "Mozilla/5.0 (compatible; mwai-playground/0.8.10; +https://github.com/mwar-ru/mwai_godot)"
const BROWSER_UA: String = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
const CONFIG_PATH: String = "user://web_search_config.json"
const DEFAULT_INSTRUCTIONS: String = "Проверяй актуальность дат и цифр с учётом текущей даты пользователя.\nПредпочитай официальные, первичные и авторитетные источники (документация, госреестры, официальные релизы, ведущие СМИ).\nЕсли сниппета из web_search недостаточно — открывай страницу через web_fetch и проверяй факты по тексту источника.\nПри спорных или свежих фактах сопоставляй минимум 2 источника и указывай ссылки и даты публикаций в итоговом ответе.\nЕсли точных данных не найдено — прямо сообщи об этом, не выдумывай ссылки и показатели."

var enabled: bool = false
var instructions: String = DEFAULT_INSTRUCTIONS
var instructions_source: String = ""
var instructions_source_cache: String = ""
var self_learning: bool = false
var search_provider: String = "auto" # "auto" | "tavily" | "brave" | "searxng"
var search_api_key: String = ""
var searxng_url: String = ""
var _curl_seq: int = 0

func _init() -> void:
	load_config()

func load_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		instructions = DEFAULT_INSTRUCTIONS
		return
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var d: Dictionary = parsed
		if d.has("instructions"):
			instructions = str(d.get("instructions", DEFAULT_INSTRUCTIONS))
		instructions_source = str(d.get("instructions_source", "")).strip_edges()
		instructions_source_cache = str(d.get("instructions_source_cache", ""))
		self_learning = bool(d.get("self_learning", false))
		var sp: String = str(d.get("search_provider", "auto")).strip_edges().to_lower()
		search_provider = sp if sp in ["auto", "tavily", "brave", "searxng"] else "auto"
		search_api_key = str(d.get("search_api_key", "")).strip_edges()
		searxng_url = str(d.get("searxng_url", "")).strip_edges()

func save_config() -> void:
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"instructions": instructions,
			"instructions_source": instructions_source,
			"instructions_source_cache": instructions_source_cache,
			"self_learning": self_learning,
			"search_provider": search_provider,
			"search_api_key": search_api_key.strip_edges(),
			"searxng_url": searxng_url.strip_edges()
		}, "  "))
		f.close()

func reset_default_instructions() -> void:
	instructions = DEFAULT_INSTRUCTIONS
	save_config()

func is_self_learning_active() -> bool:
	if not self_learning:
		return false
	if instructions_source.strip_edges() != "" or instructions_source_cache.strip_edges() != "":
		return false
	return true

func apply_learn_note(item: Dictionary) -> String:
	if not is_self_learning_active():
		return ""
	var res: Dictionary = McpManager.apply_structured_learn_mutation(instructions, item)
	if bool(res.get("changed", false)):
		instructions = str(res.get("text", instructions))
		save_config()
		return str(res.get("summary", ""))
	return ""

func record_autonomous_error_lesson(tool_name: String, args_dict: Dictionary, err_output: String) -> String:
	if not is_self_learning_active():
		return ""
	var lesson: Dictionary = McpManager.analyze_tool_error_for_learning(tool_name, args_dict, err_output)
	if lesson.is_empty():
		return ""
	var res: Dictionary = McpManager.apply_structured_learn_mutation(instructions, lesson)
	if bool(res.get("changed", false)):
		instructions = str(res.get("text", instructions))
		save_config()
		return "Поиск в сети: " + str(lesson.get("note", ""))
	return ""

static func is_web_call(server_id: String, tool_name: String) -> bool:
	var sid: String = server_id.strip_edges().to_lower()
	var tn: String = tool_name.strip_edges().to_lower()
	if sid == SERVER_ID or sid == "web" or sid == "web_search" or sid == "builtin_web":
		return true
	return tn in ["web_search", "web_fetch", "fetch_page", "fetch_url", "read_url", "http_get", "search_web"]

func build_agent_system_prompt() -> String:
	if not enabled:
		return ""
	var bt: String = String.chr(96)
	var fence: String = bt + bt + bt
	var lines: Array[String] = [
		"РЕЖИМ ПОИСКА В СЕТИ (ВСТРОЕННЫЙ MCP, ВКЛЮЧЁН ПОЛЬЗОВАТЕЛЕМ):",
		"У тебя есть встроенные инструменты для поиска актуальной информации в интернете и чтения веб-страниц.",
		"Используй их, если пользователь спрашивает о свежих событиях, новостях, актуальных версиях ПО, ценах, погоде, курсах, документации или фактах, которые нужно проверить в интернете.",
		"Если вопрос не требует выхода в интернет (математика, объяснение базовых понятий, рефакторинг кода из переписки), отвечай напрямую без лишних вызовов.",
		"",
		"Формат вызова (выведи ТОЛЬКО блок " + fence + "mcp_call ... " + fence + " без выдуманного результата):",
		fence + "mcp_call",
		"{\"serverId\": \"" + SERVER_ID + "\", \"tool\": \"web_search\", \"arguments\": {\"query\": \"поисковый запрос\", \"max_results\": 5}}",
		fence,
		"",
		"### Сервис \"" + SERVER_NAME + "\" (serverId: \"" + SERVER_ID + "\")%s" % (" [самообучение ВКЛ]" if is_self_learning_active() else ""),
		"Доступные инструменты:",
		"- " + bt + "web_search" + bt + " — поиск информации в интернете (заголовки, ссылки, сниппеты).",
		"  Параметры: query* (string): КОРОТКИЙ чистый поисковый запрос из 3-6 ключевых слов (БЕЗ путей вроде a/b/c и длинных списков слов, например: flutter build apk output path); max_results (integer default:5): количество результатов от 1 до 8",
		"- " + bt + "web_fetch" + bt + " — загрузить и прочитать текстовое содержимое конкретной веб-страницы по URL (из результатов поиска или напрямую по известному URL документации: pub.dev, docs.flutter.dev, docs.godotengine.org, github.com и т.д.).",
		"  Параметры: url* (string): полный URL страницы (https://...)",
		"",
		"ОБЯЗАТЕЛЬНОЕ ПРАВИЛО ОФОРМЛЕНИЯ ССЫЛОК:",
		"- НЕ используй голые числовые сноски вроде " + bt + "[1, 3, 5]" + bt + " без самих ссылок!",
		"- Всегда давай кликабельные Markdown-ссылки " + bt + "[Название](https://...)" + bt + " прямо в тексте ответа и в конце добавляй краткий список «**Источники:**» со ссылками " + bt + "[Заголовок](https://...)" + bt + " на использованные страницы."
	]
	var instr_clean: String = instructions.strip_edges()
	if instr_clean != "":
		lines.append("ОБЯЗАТЕЛЬНЫЕ ИНСТРУКЦИИ ДЛЯ ПОИСКА В СЕТИ:\n" + instr_clean)
	var md_src: String = instructions_source.strip_edges()
	var md_body: String = ""
	if md_src != "" and not McpManager.is_remote_url(md_src):
		var lres: Dictionary = McpManager.read_local_markdown(md_src)
		if bool(lres.get("ok", false)):
			md_body = str(lres.get("content", "")).strip_edges()
		else:
			md_body = instructions_source_cache.strip_edges()
	else:
		md_body = instructions_source_cache.strip_edges()
	if md_body != "":
		lines.append("ИНСТРУКЦИЯ ИЗ MARKDOWN (%s):\n%s" % [md_src if md_src != "" else "загруженный .md", md_body.substr(0, 12000)])
	if is_self_learning_active():
		lines.append("Для встроенного поиска (" + SERVER_ID + ") включено самообучение: ты можешь добавлять, обновлять или удалять правила поиска блоком " + fence + "mcp_learn с serverId=\"" + SERVER_ID + "\" (action: add|update|delete, section: rules|errors, match, note).")
	return "\n".join(lines)

static func _strip_html(raw: String) -> String:
	var s: String = raw
	var re_cmt: RegEx = RegEx.create_from_string("(?s)<!--[\\s\\S]*?-->")
	s = re_cmt.sub(s, " ", true)
	var re_script: RegEx = RegEx.create_from_string("(?is)<(script|style|noscript|svg|iframe|object|embed|template)[^>]*>[\\s\\S]*?</\\1>")
	s = re_script.sub(s, " ", true)
	var re_br: RegEx = RegEx.create_from_string("(?i)<(br|p|div|li|tr|h[1-6])[^>]*>")
	s = re_br.sub(s, "\n", true)
	var re_tag: RegEx = RegEx.create_from_string("<[^>]+>")
	s = re_tag.sub(s, " ", true)
	s = _decode_entities(s)
	var re_ws: RegEx = RegEx.create_from_string("[ \\t]+")
	s = re_ws.sub(s, " ", true)
	var re_nl: RegEx = RegEx.create_from_string("\\n{3,}")
	s = re_nl.sub(s, "\n\n", true)
	return s.strip_edges()

static func _decode_entities(text: String) -> String:
	var out: String = text
	out = out.replace("&amp;", "&").replace("&lt;", "<").replace("&gt;", ">")
	out = out.replace("&quot;", "\"").replace("&#39;", "'").replace("&apos;", "'")
	out = out.replace("&nbsp;", " ").replace("&mdash;", "—").replace("&ndash;", "–")
	out = out.replace("&laquo;", "«").replace("&raquo;", "»")
	out = out.replace("&rsquo;", "’").replace("&lsquo;", "‘").replace("&rdquo;", "”").replace("&ldquo;", "“")
	out = out.replace("&hellip;", "…").replace("&copy;", "©").replace("&reg;", "®").replace("&trade;", "™")
	var re_hex: RegEx = RegEx.create_from_string("&#[xX]([0-9a-fA-F]{1,6});")
	var hm: RegExMatch = re_hex.search(out)
	var hex_guard: int = 0
	while hm != null and hex_guard < 80:
		hex_guard += 1
		var hv: int = ("0x" + hm.get_string(1)).hex_to_int()
		var h_rep: String = String.chr(hv) if (hv >= 32 and hv <= 0x10FFFF) else " "
		out = out.substr(0, hm.get_start()) + h_rep + out.substr(hm.get_end())
		hm = re_hex.search(out)
	var re_dec: RegEx = RegEx.create_from_string("&#([0-9]{1,7});")
	var dm: RegExMatch = re_dec.search(out)
	var dec_guard: int = 0
	while dm != null and dec_guard < 80:
		dec_guard += 1
		var dv: int = int(dm.get_string(1))
		var d_rep: String = String.chr(dv) if (dv >= 32 and dv <= 0x10FFFF) else " "
		out = out.substr(0, dm.get_start()) + d_rep + out.substr(dm.get_end())
		dm = re_dec.search(out)
	return out

static func _is_safe_public_url(url_str: String) -> bool:
	var low: String = url_str.strip_edges().to_lower()
	if not (low.begins_with("http://") or low.begins_with("https://")):
		return false
	var no_scheme: String = low.substr(low.find("://") + 3)
	var slash_i: int = no_scheme.find("/")
	var host: String = no_scheme if slash_i < 0 else no_scheme.substr(0, slash_i)
	var colon_i: int = host.find(":")
	if colon_i >= 0:
		host = host.substr(0, colon_i)
	if host == "" or host == "localhost" or host.ends_with(".local") or host == "0.0.0.0" or host == "::1":
		return false
	if host.begins_with("127.") or host.begins_with("10.") or host.begins_with("192.168.") or host.begins_with("169.254.") or host.begins_with("[::1]"):
		return false
	if host.begins_with("172."):
		var octs: PackedStringArray = host.split(".")
		if octs.size() >= 2 and octs[1].is_valid_int():
			var second_o: int = int(octs[1])
			if second_o >= 16 and second_o <= 31:
				return false
	return true

static func _sanitize_url(raw_url: String) -> String:
	var u: String = raw_url.strip_edges()
	while u.length() >= 2 and ((u.begins_with("\"") and u.ends_with("\"")) or (u.begins_with("'") and u.ends_with("'")) or (u.begins_with("<") and u.ends_with(">")) or (u.begins_with("`") and u.ends_with("`"))):
		u = u.substr(1, u.length() - 2).strip_edges()
	u = u.replace("\r", "").replace("\n", "").replace("\t", "")
	if u == "":
		return ""
	var low: String = u.to_lower()
	if not low.begins_with("http://") and not low.begins_with("https://"):
		if not u.contains("://") and u.contains(".") and not u.contains(" "):
			u = "https://" + u
	u = u.replace(" ", "%20")
	return u

static func _sanitize_search_query(raw_q: String) -> String:
	var q: String = raw_q.replace("\r", " ").replace("\n", " ").replace("\t", " ").replace("`", " ").strip_edges()
	var re_ws: RegEx = RegEx.create_from_string("\\s+")
	q = re_ws.sub(q, " ", true)
	while q.length() >= 2 and ((q.begins_with("\"") and q.ends_with("\"")) or (q.begins_with("'") and q.ends_with("'"))):
		q = q.substr(1, q.length() - 2).strip_edges()
	return q.substr(0, 260).strip_edges()

static func _is_desktop_os() -> bool:
	return OS.get_name() in ["Windows", "macOS", "Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"]

func _curl_request_async(tree: SceneTree, url_str: String, method_str: String, headers: PackedStringArray, body_str: String, timeout_sec: float = 12.0) -> Dictionary:
	if not _is_desktop_os() or tree == null:
		return {"ok": false, "code": 0, "body": "", "error": "curl недоступен"}
	_curl_seq += 1
	var uid: String = "%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec(), _curl_seq]
	var tmp_d: String = OS.get_user_data_dir()
	var cfg_p: String = tmp_d.path_join("_mwai_ws_cfg_%s.txt" % uid)
	var in_p: String = tmp_d.path_join("_mwai_ws_in_%s.bin" % uid)
	var out_p: String = tmp_d.path_join("_mwai_ws_out_%s.bin" % uid)
	var cfg_lines: PackedStringArray = PackedStringArray([
		"url = \"%s\"" % url_str.replace("\\", "\\\\").replace("\"", "\\\""),
		"request = \"%s\"" % method_str,
	])
	for h in headers:
		var hs: String = str(h).strip_edges()
		if hs != "":
			cfg_lines.append("header = \"%s\"" % hs.replace("\\", "\\\\").replace("\"", "\\\""))
	var has_in: bool = false
	if body_str != "":
		var bf: FileAccess = FileAccess.open(in_p, FileAccess.WRITE)
		if bf != null:
			bf.store_buffer(body_str.to_utf8_buffer())
			bf.close()
			has_in = true
			cfg_lines.append("data-binary = \"@%s\"" % in_p.replace("\\", "\\\\").replace("\"", "\\\""))
	var cf: FileAccess = FileAccess.open(cfg_p, FileAccess.WRITE)
	if cf == null:
		return {"ok": false, "code": 0, "body": "", "error": "curl cfg write error"}
	cf.store_string("\n".join(cfg_lines) + "\n")
	cf.close()

	var exe: String = "curl.exe" if OS.get_name() == "Windows" else "curl"
	var args: PackedStringArray = PackedStringArray([
		"-sSL", "--compressed", "--max-redirs", "5", "--max-time", str(int(timeout_sec)),
		"-w", "\n__MWAI_HTTP_CODE__:%{http_code}",
		"-o", out_p, "-K", cfg_p
	])
	var st: Dictionary = {"done": false, "ec": -1, "meta": ""}
	var th: Thread = Thread.new()
	var terr: int = th.start(func() -> void:
		var arr: Array = []
		var ec: int = OS.execute(exe, args, arr, true, false)
		var s: String = ""
		for x in arr:
			s += str(x)
		st["ec"] = ec
		st["meta"] = s
		st["done"] = true
	)
	if terr != OK:
		DirAccess.remove_absolute(cfg_p)
		if has_in:
			DirAccess.remove_absolute(in_p)
		return {"ok": false, "code": 0, "body": "", "error": "curl thread start failed"}
	var t0: int = Time.get_ticks_msec()
	var timed_out: bool = false
	while not bool(st["done"]):
		await tree.process_frame
		if float(Time.get_ticks_msec() - t0) / 1000.0 >= (timeout_sec + 3.0):
			timed_out = true
			break
	if not timed_out:
		th.wait_to_finish()
	elif bool(st["done"]):
		th.wait_to_finish()

	var resp_body: String = ""
	if FileAccess.file_exists(out_p):
		var rf: FileAccess = FileAccess.open(out_p, FileAccess.READ)
		if rf != null:
			resp_body = _decode_http_body(rf.get_buffer(rf.get_length()))
			rf.close()
	DirAccess.remove_absolute(cfg_p)
	if has_in:
		DirAccess.remove_absolute(in_p)
	if FileAccess.file_exists(out_p):
		DirAccess.remove_absolute(out_p)
	if timed_out:
		return {"ok": false, "code": 0, "body": "", "error": "curl timeout"}

	var meta_s: String = str(st["meta"])
	var http_code: int = 0
	var marker: String = "__MWAI_HTTP_CODE__:"
	var mpos: int = meta_s.rfind(marker)
	if mpos >= 0:
		http_code = int(meta_s.substr(mpos + marker.length()).strip_edges())
	var ok_c: bool = (int(st["ec"]) == 0 and http_code >= 200 and http_code < 400)
	return {"ok": ok_c, "code": http_code, "body": resp_body, "error": "" if ok_c else ("curl HTTP %d (ec=%d)" % [http_code, int(st["ec"])])}

func _http_request_raw(tree: SceneTree, url_str: String, method: int = HTTPClient.METHOD_GET, extra_headers: PackedStringArray = PackedStringArray(), body_str: String = "", timeout_sec: float = 12.0) -> Dictionary:
	var hdr_map: Dictionary = {
		"user-agent": "User-Agent: " + USER_AGENT,
		"accept": "Accept: text/html,application/xhtml+xml,application/xml,application/json;q=0.9,*/*;q=0.8",
		"accept-language": "Accept-Language: ru-RU,ru;q=0.9,en-US;q=0.8,en;q=0.7",
		"connection": "Connection: close"
	}
	for eh in extra_headers:
		var ehs: String = str(eh).strip_edges()
		var ci: int = ehs.find(":")
		if ci > 0:
			hdr_map[ehs.substr(0, ci).strip_edges().to_lower()] = ehs
	var headers: PackedStringArray = PackedStringArray()
	for hk in hdr_map.keys():
		headers.append(str(hdr_map[hk]))
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = timeout_sec
	req.max_redirects = 5
	req.set_tls_options(TLSOptions.client())
	tree.root.add_child(req)
	var err: int = req.request(url_str, headers, method, body_str)
	var method_str: String = "POST" if method == HTTPClient.METHOD_POST else "GET"
	if err != OK:
		req.queue_free()
		if _is_desktop_os():
			return await _curl_request_async(tree, url_str, method_str, headers, body_str, timeout_sec)
		return {"ok": false, "code": 0, "body": "", "content_type": "", "error": "HTTPRequest init failed (%d)" % err}
	var res: Array = await req.request_completed
	req.queue_free()
	var r_code: int = int(res[0])
	var http_code: int = int(res[1])
	var resp_hdrs: PackedStringArray = res[2] if res.size() > 2 and res[2] is PackedStringArray else PackedStringArray()
	var ctype: String = ""
	for rh in resp_hdrs:
		var rhs: String = str(rh)
		if rhs.to_lower().begins_with("content-type:"):
			ctype = rhs.substr(13).strip_edges().to_lower()
			break
	var body_bytes: PackedByteArray = res[3]
	var body_str_out: String = _decode_http_body(body_bytes)
	if r_code != HTTPRequest.RESULT_SUCCESS:
		if _is_desktop_os():
			var cres: Dictionary = await _curl_request_async(tree, url_str, method_str, headers, body_str, timeout_sec)
			if bool(cres.get("ok", false)) or int(cres.get("code", 0)) > 0:
				return cres
		return {"ok": false, "code": http_code, "body": body_str_out, "content_type": ctype, "error": "HTTP %d (result=%d)" % [http_code, r_code]}
	if http_code < 200 or http_code >= 300:
		return {"ok": false, "code": http_code, "body": body_str_out, "content_type": ctype, "error": "HTTP %d" % http_code}
	return {"ok": true, "code": http_code, "body": body_str_out, "content_type": ctype, "error": ""}

static func _decode_http_body(raw_bytes: PackedByteArray) -> String:
	if raw_bytes.size() >= 2 and raw_bytes[0] == 0x1F and raw_bytes[1] == 0x8B:
		var unz: PackedByteArray = raw_bytes.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		if not unz.is_empty():
			return unz.get_string_from_utf8()
	return raw_bytes.get_string_from_utf8()

func _http_get(tree: SceneTree, url_str: String, timeout_sec: float = 12.0) -> Dictionary:
	return await _http_request_raw(tree, url_str, HTTPClient.METHOD_GET, PackedStringArray(), "", timeout_sec)

static func _unwrap_ddg_url(raw_href: String) -> String:
	var href: String = _decode_entities(raw_href.strip_edges())
	if href.begins_with("//"):
		href = "https:" + href
	var uddg_pos: int = href.find("uddg=")
	if uddg_pos >= 0:
		var encoded: String = href.substr(uddg_pos + 5)
		var amp_pos: int = encoded.find("&")
		if amp_pos >= 0:
			encoded = encoded.substr(0, amp_pos)
		var decoded: String = encoded.uri_decode()
		if decoded.begins_with("http://") or decoded.begins_with("https://"):
			return decoded
	return href

static func _strip_cdata(s: String) -> String:
	var t: String = s.strip_edges()
	if t.begins_with("<![CDATA[") and t.ends_with("]]>"):
		t = t.substr(9, t.length() - 12)
	return _strip_html(t)

func _search_bing_rss(tree: SceneTree, query: String, max_results: int, diag: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var url: String = "https://www.bing.com/search?format=rss&q=" + query.uri_encode()
	var resp: Dictionary = await _http_get(tree, url, 12.0)
	if not bool(resp.get("ok", false)):
		diag.append("Bing RSS: " + str(resp.get("error", "ошибка")))
		return out
	var xml: String = str(resp.get("body", ""))
	var re_item: RegEx = RegEx.create_from_string("(?is)<item>([\\s\\S]*?)</item>")
	var re_title: RegEx = RegEx.create_from_string("(?is)<title>([\\s\\S]*?)</title>")
	var re_link: RegEx = RegEx.create_from_string("(?is)<link>([\\s\\S]*?)</link>")
	var re_desc: RegEx = RegEx.create_from_string("(?is)<description>([\\s\\S]*?)</description>")
	for m in re_item.search_all(xml):
		if out.size() >= max_results:
			break
		var chunk: String = m.get_string(1)
		var mt: RegExMatch = re_title.search(chunk)
		var ml: RegExMatch = re_link.search(chunk)
		var md: RegExMatch = re_desc.search(chunk)
		var title_s: String = _strip_cdata(mt.get_string(1)) if mt != null else ""
		var link_s: String = _decode_entities(ml.get_string(1).strip_edges()) if ml != null else ""
		var desc_s: String = _strip_cdata(md.get_string(1)) if md != null else ""
		if title_s != "" and (link_s.begins_with("http://") or link_s.begins_with("https://")):
			out.append({"title": title_s, "url": link_s, "snippet": desc_s})
	return out

func _parse_ddg_anchors(html: String, max_results: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var re_a: RegEx = RegEx.create_from_string("(?is)<a\\b([^>]*)>([\\s\\S]*?)</a>")
	var re_href: RegEx = RegEx.create_from_string("(?i)href\\s*=\\s*[\"']([^\"']+)[\"']")
	var re_snip: RegEx = RegEx.create_from_string("(?is)class\\s*=\\s*[\"'][^\"']*(?:result__snippet|result-snippet)[^\"']*[\"'][^>]*>([\\s\\S]*?)</(?:a|div|span|td)>")
	var snips: Array[RegExMatch] = re_snip.search_all(html)
	var snip_idx: int = 0
	for m in re_a.search_all(html):
		if out.size() >= max_results:
			break
		var attrs: String = m.get_string(1)
		var low_a: String = attrs.to_lower()
		if not (low_a.contains("result__a") or low_a.contains("result-link")):
			continue
		var hm: RegExMatch = re_href.search(attrs)
		if hm == null:
			continue
		var href: String = _unwrap_ddg_url(hm.get_string(1))
		var title: String = _strip_html(m.get_string(2))
		var snippet: String = _strip_html(snips[snip_idx].get_string(1)) if snip_idx < snips.size() else ""
		snip_idx += 1
		if title != "" and (href.begins_with("http://") or href.begins_with("https://")):
			out.append({"title": title, "url": href, "snippet": snippet})
	return out

func _search_ddg_lite(tree: SceneTree, query: String, max_results: int, diag: Array[String]) -> Array[Dictionary]:
	var url: String = "https://lite.duckduckgo.com/lite/"
	var body_p: String = "q=" + query.uri_encode()
	var resp: Dictionary = await _http_request_raw(tree, url, HTTPClient.METHOD_POST, PackedStringArray(["User-Agent: " + BROWSER_UA, "Content-Type: application/x-www-form-urlencoded", "Referer: https://lite.duckduckgo.com/"]), body_p, 12.0)
	if not bool(resp.get("ok", false)):
		diag.append("DuckDuckGo Lite: " + str(resp.get("error", "ошибка")))
		return []
	var html: String = str(resp.get("body", ""))
	if int(resp.get("code", 0)) == 202 or html.to_lower().contains("anomaly-modal") or html.to_lower().contains("bots use duckduckgo"):
		diag.append("DuckDuckGo Lite: антибот-капча (HTTP 202)")
		return []
	return _parse_ddg_anchors(html, max_results)

func _search_ddg_html(tree: SceneTree, query: String, max_results: int, diag: Array[String]) -> Array[Dictionary]:
	var url: String = "https://html.duckduckgo.com/html/"
	var body_p: String = "q=" + query.uri_encode() + "&kl=wt-wt"
	var resp: Dictionary = await _http_request_raw(tree, url, HTTPClient.METHOD_POST, PackedStringArray(["User-Agent: " + BROWSER_UA, "Content-Type: application/x-www-form-urlencoded", "Referer: https://html.duckduckgo.com/", "Origin: https://html.duckduckgo.com"]), body_p, 12.0)
	if not bool(resp.get("ok", false)):
		diag.append("DuckDuckGo HTML: " + str(resp.get("error", "ошибка")))
		return []
	var html: String = str(resp.get("body", ""))
	if int(resp.get("code", 0)) == 202 or html.to_lower().contains("anomaly-modal") or html.to_lower().contains("bots use duckduckgo"):
		diag.append("DuckDuckGo HTML: антибот-капча")
		return []
	return _parse_ddg_anchors(html, max_results)

static func _unwrap_yahoo_url(raw_href: String) -> String:
	var href: String = _decode_entities(raw_href.strip_edges())
	var ru_pos: int = href.find("/RU=")
	if ru_pos >= 0:
		var rest: String = href.substr(ru_pos + 4)
		var rk_pos: int = rest.find("/RK=")
		if rk_pos < 0:
			rk_pos = rest.find("/RS=")
		var enc: String = rest.substr(0, rk_pos) if rk_pos >= 0 else rest
		var dec: String = enc.uri_decode()
		if dec.begins_with("http://") or dec.begins_with("https://"):
			return dec
	return href

func _search_yahoo_html(tree: SceneTree, query: String, max_results: int, diag: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var url: String = "https://search.yahoo.com/search?p=" + query.uri_encode() + "&n=" + str(maxi(max_results, 8))
	var resp: Dictionary = await _http_request_raw(tree, url, HTTPClient.METHOD_GET, PackedStringArray(["User-Agent: " + BROWSER_UA, "Referer: https://search.yahoo.com/"]), "", 12.0)
	if not bool(resp.get("ok", false)):
		diag.append("Yahoo: " + str(resp.get("error", "ошибка")))
		return out
	var html: String = str(resp.get("body", ""))
	var re_block: RegEx = RegEx.create_from_string("(?is)<div[^>]*class=[\"'][^\"']*\\b(?:algo|dd\\s+algo)[^\"']*[\"'][^>]*>([\\s\\S]*?)</div>\\s*</div>")
	var re_a: RegEx = RegEx.create_from_string("(?is)<a\\b([^>]*)>([\\s\\S]*?)</a>")
	var re_href: RegEx = RegEx.create_from_string("(?i)href\\s*=\\s*[\"']([^\"']+)[\"']")
	var re_p: RegEx = RegEx.create_from_string("(?is)<p[^>]*>([\\s\\S]*?)</p>")
	var seen_u: Dictionary = {}
	for bm in re_block.search_all(html):
		if out.size() >= max_results:
			break
		var chunk: String = bm.get_string(1)
		var best_u: String = ""
		var best_t: String = ""
		for am in re_a.search_all(chunk):
			var hm: RegExMatch = re_href.search(am.get_string(1))
			if hm == null:
				continue
			var u_c: String = _unwrap_yahoo_url(hm.get_string(1))
			if not (u_c.begins_with("http://") or u_c.begins_with("https://")):
				continue
			if u_c.to_lower().contains("yahoo.com/") or u_c.to_lower().contains("bing.com/aclick"):
				continue
			var t_c: String = _strip_html(am.get_string(2))
			if t_c.length() >= 4:
				best_u = u_c
				best_t = t_c
				break
		if best_u == "" or seen_u.has(best_u):
			continue
		seen_u[best_u] = true
		var sn_s: String = ""
		var pm: RegExMatch = re_p.search(chunk)
		if pm != null:
			sn_s = _strip_html(pm.get_string(1)).substr(0, 360)
		out.append({"title": best_t.substr(0, 180), "url": best_u, "snippet": sn_s})
	if out.is_empty():
		var re_h3: RegEx = RegEx.create_from_string("(?is)<h3[^>]*class=[\"'][^\"']*title[^\"']*[\"'][^>]*>[\\s\\S]*?<a\\b([^>]*)>([\\s\\S]*?)</a>")
		for hm3 in re_h3.search_all(html):
			if out.size() >= max_results:
				break
			var hrm: RegExMatch = re_href.search(hm3.get_string(1))
			if hrm == null:
				continue
			var u3: String = _unwrap_yahoo_url(hrm.get_string(1))
			if not (u3.begins_with("http://") or u3.begins_with("https://")) or u3.to_lower().contains("yahoo.com/"):
				continue
			var t3: String = _strip_html(hm3.get_string(2))
			if t3 != "" and not seen_u.has(u3):
				seen_u[u3] = true
				out.append({"title": t3.substr(0, 180), "url": u3, "snippet": ""})
	return out

static func _extract_dev_tags(query: String) -> Array[String]:
	var q_l: String = " " + query.to_lower() + " "
	var known_tags: Array[String] = [
		"flutter", "dart", "godot", "gdscript", "python", "rust", "golang", "typescript", "javascript",
		"react", "nextjs", "vue", "svelte", "angular", "nodejs", "docker", "kubernetes", "cmake",
		"kotlin", "swift", "unity", "unreal", "firebase", "postgresql", "sqlite", "nginx", "linux",
		"android", "ios", "macos", "windows", "github-actions", "git", "audioplayers", "winforms", "wpf"
	]
	var found: Array[String] = []
	for t in known_tags:
		var re_tb: RegEx = RegEx.create_from_string("(?i)(?:^|[^a-z0-9_])" + t.replace("-", "\\-") + "(?:$|[^a-z0-9_])")
		if re_tb != null and re_tb.search(q_l) != null:
			if not found.has(t):
				found.append(t)
	return found

func _search_stackoverflow(tree: SceneTree, query: String, max_results: int, diag: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dev_tags: Array[String] = _extract_dev_tags(query)
	var primary_tags: Array[String] = []
	for t in dev_tags:
		if not (t in ["windows", "linux", "macos", "android", "ios", "git"]):
			primary_tags.append(t)
			if primary_tags.size() >= 2:
				break
	var kws_so: Array[String] = _extract_query_keywords(query)
	var focused_words: Array[String] = []
	for kw in kws_so:
		if primary_tags.has(kw):
			continue
		focused_words.append(kw)
		if focused_words.size() >= 4:
			break
	var q_param: String = " ".join(focused_words) if not focused_words.is_empty() else query
	var tag_param: String = ("&tagged=" + ";".join(primary_tags)) if not primary_tags.is_empty() else ""
	var url: String = "https://api.stackexchange.com/2.3/search/advanced?order=desc&sort=relevance&site=stackoverflow&pagesize=%d%s&q=%s" % [clampi(max_results, 1, 8), tag_param, q_param.uri_encode()]
	var resp: Dictionary = await _http_request_raw(tree, url, HTTPClient.METHOD_GET, PackedStringArray(["Accept: application/json"]), "", 10.0)
	if not bool(resp.get("ok", false)):
		diag.append("StackOverflow API: " + str(resp.get("error", "ошибка")))
		return out
	var parsed: Variant = JSON.parse_string(str(resp.get("body", "")))
	if not (parsed is Dictionary):
		return out
	var items_v: Variant = (parsed as Dictionary).get("items", [])
	if not (items_v is Array):
		return out
	for iv in (items_v as Array):
		if not (iv is Dictionary):
			continue
		var it: Dictionary = iv as Dictionary
		var link_s: String = str(it.get("link", "")).strip_edges()
		var title_s: String = _decode_entities(str(it.get("title", "")).strip_edges())
		if link_s == "" or title_s == "":
			continue
		var tags_arr: Array[String] = []
		var tv: Variant = it.get("tags", [])
		if tv is Array:
			for t_item in (tv as Array):
				tags_arr.append(str(t_item))
		var ans_cnt: int = int(it.get("answer_count", 0))
		var sc_val: int = int(it.get("score", 0))
		var answered_s: String = "есть принятый ответ" if bool(it.get("is_answered", false)) else ("ответов: %d" % ans_cnt)
		var sn_s: String = "StackOverflow · рейтинг %d · %s · теги: %s" % [sc_val, answered_s, ", ".join(tags_arr)]
		out.append({"title": title_s, "url": link_s, "snippet": sn_s})
	return out

func _search_github_issues(tree: SceneTree, query: String, max_results: int, diag: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kws: Array[String] = _extract_query_keywords(query)
	var raw_trim: String = " ".join(kws.slice(0, mini(5, kws.size()))) if not kws.is_empty() else query
	var trimmed: String = raw_trim.replace(":", " ").replace("\"", " ").replace("(", " ").replace(")", " ").strip_edges()
	if trimmed == "":
		return out
	var url: String = "https://api.github.com/search/issues?q=%s&sort=relevance&per_page=%d" % [(trimmed + " is:issue").uri_encode(), clampi(max_results, 1, 8)]
	var hdrs: PackedStringArray = PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: " + USER_AGENT])
	var resp: Dictionary = await _http_request_raw(tree, url, HTTPClient.METHOD_GET, hdrs, "", 10.0)
	if not bool(resp.get("ok", false)):
		diag.append("GitHub Issues API: " + str(resp.get("error", "ошибка")))
		return out
	var parsed: Variant = JSON.parse_string(str(resp.get("body", "")))
	if not (parsed is Dictionary):
		return out
	var items_v: Variant = (parsed as Dictionary).get("items", [])
	if not (items_v is Array):
		return out
	for iv in (items_v as Array):
		if not (iv is Dictionary):
			continue
		var it: Dictionary = iv as Dictionary
		var link_s: String = str(it.get("html_url", "")).strip_edges()
		var title_s: String = str(it.get("title", "")).strip_edges()
		if link_s == "" or title_s == "":
			continue
		var body_s: String = str(it.get("body", "")).replace("\r", " ").replace("\n", " ").strip_edges()
		if body_s.length() > 180:
			body_s = body_s.substr(0, 180) + "..."
		var st_s: String = str(it.get("state", "open"))
		var cm_n: int = int(it.get("comments", 0))
		out.append({"title": title_s, "url": link_s, "snippet": "GitHub Issue (%s · %d комм.): %s" % [st_s, cm_n, body_s]})
	return out

func _search_github_web(tree: SceneTree, query: String, max_results: int, diag: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var url: String = "https://api.github.com/search/repositories?q=%s&sort=stars&order=desc&per_page=%d" % [query.uri_encode(), clampi(max_results, 1, 6)]
	var resp: Dictionary = await _http_request_raw(tree, url, HTTPClient.METHOD_GET, PackedStringArray(["Accept: application/vnd.github+json"]), "", 10.0)
	if not bool(resp.get("ok", false)):
		diag.append("GitHub Search: " + str(resp.get("error", "ошибка")))
		return out
	var parsed: Variant = JSON.parse_string(str(resp.get("body", "")))
	if not (parsed is Dictionary):
		return out
	var items_v: Variant = (parsed as Dictionary).get("items", [])
	if not (items_v is Array):
		return out
	for iv in (items_v as Array):
		if not (iv is Dictionary):
			continue
		var it: Dictionary = iv as Dictionary
		var html_u: String = str(it.get("html_url", "")).strip_edges()
		var fn_s: String = str(it.get("full_name", "")).strip_edges()
		if html_u == "" or fn_s == "":
			continue
		var desc_s: String = str(it.get("description", "")).strip_edges()
		var stars_i: int = int(it.get("stargazers_count", 0))
		var lang_s: String = str(it.get("language", "")).strip_edges()
		var meta_s: String = "★ %d%s" % [stars_i, (" · " + lang_s) if lang_s != "" else ""]
		out.append({"title": fn_s + " (GitHub)", "url": html_u, "snippet": (desc_s + " (" + meta_s + ")") if desc_s != "" else meta_s})
	return out

func _search_wikipedia(tree: SceneTree, query: String, max_results: int, diag: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var has_cyr: bool = false
	for i in range(query.length()):
		var c: int = query.unicode_at(i)
		if c >= 0x0400 and c <= 0x04FF:
			has_cyr = true
			break
	var lang: String = "ru" if has_cyr else "en"
	# Полнотекстовый поиск Wikipedia (list=search вместо префиксного opensearch)
	var url: String = "https://%s.wikipedia.org/w/api.php?action=query&list=search&srsearch=%s&srlimit=%d&utf8=1&format=json" % [lang, query.uri_encode(), max_results]
	var resp: Dictionary = await _http_get(tree, url, 10.0)
	if not bool(resp.get("ok", false)):
		diag.append("Wikipedia: " + str(resp.get("error", "ошибка")))
		return out
	var parsed: Variant = JSON.parse_string(str(resp.get("body", "")))
	if not (parsed is Dictionary):
		return out
	var q_obj: Variant = (parsed as Dictionary).get("query", {})
	if not (q_obj is Dictionary):
		return out
	var arr_v: Variant = (q_obj as Dictionary).get("search", [])
	if not (arr_v is Array):
		return out
	for item_v in (arr_v as Array):
		if not (item_v is Dictionary):
			continue
		var item: Dictionary = item_v as Dictionary
		var title_s: String = str(item.get("title", "")).strip_edges()
		if title_s == "":
			continue
		var page_url: String = "https://%s.wikipedia.org/wiki/%s" % [lang, title_s.replace(" ", "_").uri_encode()]
		var snip_s: String = _strip_html(str(item.get("snippet", "")))
		out.append({"title": title_s, "url": page_url, "snippet": snip_s})
	return out

func _search_tavily(tree: SceneTree, query: String, max_results: int, diag: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var key: String = search_api_key.strip_edges()
	if key == "":
		diag.append("Tavily: не указан API-ключ")
		return out
	var payload: String = JSON.stringify({"api_key": key, "query": query, "max_results": max_results, "search_depth": "basic"})
	var resp: Dictionary = await _http_request_raw(tree, "https://api.tavily.com/search", HTTPClient.METHOD_POST, PackedStringArray(["Content-Type: application/json"]), payload, 15.0)
	if not bool(resp.get("ok", false)):
		diag.append("Tavily: " + str(resp.get("error", "ошибка")))
		return out
	var parsed: Variant = JSON.parse_string(str(resp.get("body", "")))
	if parsed is Dictionary:
		var res_v: Variant = (parsed as Dictionary).get("results", [])
		if res_v is Array:
			for r_v in (res_v as Array):
				if r_v is Dictionary:
					var rd: Dictionary = r_v as Dictionary
					var u: String = str(rd.get("url", "")).strip_edges()
					if u != "":
						out.append({"title": str(rd.get("title", u)), "url": u, "snippet": str(rd.get("content", "")).substr(0, 400)})
	return out

func _search_brave(tree: SceneTree, query: String, max_results: int, diag: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var key: String = search_api_key.strip_edges()
	if key == "":
		diag.append("Brave Search: не указан API-ключ")
		return out
	var url: String = "https://api.search.brave.com/res/v1/web/search?q=%s&count=%d" % [query.uri_encode(), max_results]
	var resp: Dictionary = await _http_request_raw(tree, url, HTTPClient.METHOD_GET, PackedStringArray(["X-Subscription-Token: " + key, "Accept: application/json"]), "", 15.0)
	if not bool(resp.get("ok", false)):
		diag.append("Brave Search: " + str(resp.get("error", "ошибка")))
		return out
	var parsed: Variant = JSON.parse_string(str(resp.get("body", "")))
	if parsed is Dictionary:
		var web_v: Variant = (parsed as Dictionary).get("web", {})
		if web_v is Dictionary:
			var res_v: Variant = (web_v as Dictionary).get("results", [])
			if res_v is Array:
				for r_v in (res_v as Array):
					if r_v is Dictionary:
						var rd: Dictionary = r_v as Dictionary
						var u: String = str(rd.get("url", "")).strip_edges()
						if u != "":
							out.append({"title": str(rd.get("title", u)), "url": u, "snippet": str(rd.get("description", "")).substr(0, 400)})
	return out

func _search_searxng(tree: SceneTree, query: String, max_results: int, diag: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var base_u: String = searxng_url.strip_edges()
	while base_u.ends_with("/"):
		base_u = base_u.substr(0, base_u.length() - 1)
	if base_u == "" or (not base_u.to_lower().begins_with("http://") and not base_u.to_lower().begins_with("https://")):
		diag.append("SearXNG: некорректный URL сервера")
		return out
	var url: String = "%s/search?format=json&q=%s" % [base_u, query.uri_encode()]
	var resp: Dictionary = await _http_request_raw(tree, url, HTTPClient.METHOD_GET, PackedStringArray(["Accept: application/json"]), "", 15.0)
	if not bool(resp.get("ok", false)):
		diag.append("SearXNG: " + str(resp.get("error", "ошибка")))
		return out
	var parsed: Variant = JSON.parse_string(str(resp.get("body", "")))
	if parsed is Dictionary:
		var res_v: Variant = (parsed as Dictionary).get("results", [])
		if res_v is Array:
			for r_v in (res_v as Array):
				if out.size() >= max_results:
					break
				if r_v is Dictionary:
					var rd: Dictionary = r_v as Dictionary
					var u: String = str(rd.get("url", "")).strip_edges()
					if u != "":
						out.append({"title": str(rd.get("title", u)), "url": u, "snippet": str(rd.get("content", "")).substr(0, 400)})
	return out

static func _get_generic_query_words() -> Dictionary:
	return {
		"build": true, "app": true, "path": true, "file": true, "files": true, "code": true,
		"error": true, "issue": true, "release": true, "output": true, "outputs": true,
		"change": true, "changed": true, "update": true, "version": true, "latest": true,
		"2023": true, "2024": true, "2025": true, "2026": true, "2027": true,
		"install": true, "download": true, "free": true, "guide": true, "docs": true,
		"help": true, "play": true, "work": true, "make": true, "create": true, "project": true,
		"example": true, "test": true, "fix": true, "best": true, "new": true, "get": true,
		"set": true, "run": true, "start": true, "open": true, "add": true, "check": true,
		"windows": true, "linux": true, "android": true, "macos": true, "web": true,
		"data": true, "list": true, "info": true, "name": true, "text": true, "page": true,
		"site": true, "link": true, "tool": true, "default": true, "config": true, "custom": true,
		"сборка": true, "файл": true, "ошибка": true, "путь": true, "версия": true, "проект": true,
		"пример": true, "настройка": true, "обновление": true, "запуск": true, "установка": true
	}

static func _extract_query_keywords(query: String) -> Array[String]:
	var stop_words: Dictionary = {
		"the": true, "and": true, "for": true, "with": true, "from": true, "that": true,
		"this": true, "what": true, "how": true, "why": true, "when": true, "where": true,
		"into": true, "not": true, "are": true, "was": true, "can": true, "use": true,
		"using": true, "does": true, "did": true, "have": true, "has": true, "you": true,
		"что": true, "как": true, "для": true, "или": true, "при": true, "это": true,
		"все": true, "уже": true, "нет": true, "есть": true, "про": true, "над": true,
		"под": true, "без": true, "если": true, "чтобы": true, "где": true, "когда": true
	}
	var low: String = query.to_lower().replace("/", " ").replace("\\", " ").replace(".", " ")
	var tokens: Array[String] = []
	var seen: Dictionary = {}
	var cur: String = ""
	for i in range(low.length()):
		var c: int = low.unicode_at(i)
		var is_alnum: bool = (c >= 48 and c <= 57) or (c >= 97 and c <= 122) or (c >= 0x0400 and c <= 0x04FF) or c == 45 or c == 95
		if is_alnum:
			cur += low.substr(i, 1)
		else:
			if cur != "":
				var tok: String = cur.strip_edges().trim_prefix("-").trim_suffix("-")
				if tok.length() >= 3 and not stop_words.has(tok) and not seen.has(tok):
					seen[tok] = true
					tokens.append(tok)
				cur = ""
	if cur != "":
		var tok_e: String = cur.strip_edges().trim_prefix("-").trim_suffix("-")
		if tok_e.length() >= 3 and not stop_words.has(tok_e) and not seen.has(tok_e):
			seen[tok_e] = true
			tokens.append(tok_e)
	if tokens.size() > 14:
		return tokens.slice(0, 14)
	return tokens

static func _normalize_search_query(query: String) -> String:
	var cleaned: String = query.replace("/", " ").replace("\\", " ").replace("\"", " ").replace("'", " ").strip_edges()
	var re_ws: RegEx = RegEx.create_from_string("\\s+")
	cleaned = re_ws.sub(cleaned, " ", true)
	var parts: PackedStringArray = cleaned.split(" ", false)
	var dedup: Array[String] = []
	var seen: Dictionary = {}
	for p in parts:
		var pl: String = p.to_lower()
		if pl == "" or seen.has(pl):
			continue
		seen[pl] = true
		dedup.append(p)
		if dedup.size() >= 8:
			break
	return " ".join(dedup)

static func _simplify_search_query(query: String) -> String:
	var kws: Array[String] = _extract_query_keywords(query)
	if kws.is_empty():
		return ""
	var generic_w: Dictionary = _get_generic_query_words()
	var specific: Array[String] = []
	var others: Array[String] = []
	for kw in kws:
		if kw.length() > 26:
			continue
		if not generic_w.has(kw):
			specific.append(kw)
		else:
			others.append(kw)
	var picked: Array[String] = []
	for s in specific:
		picked.append(s)
		if picked.size() >= 4:
			break
	for o in others:
		if picked.size() >= 5:
			break
		picked.append(o)
	if picked.is_empty():
		picked = kws.slice(0, mini(4, kws.size()))
	return " ".join(picked)

static func _looks_like_dev_query(query: String) -> bool:
	var q: String = query.to_lower()
	var dev_markers: Array[String] = [
		"flutter", "dart", "godot", "gdscript", "python", "javascript", "typescript", "react", "vite",
		"node", "npm", "pip", "cargo", "rust", "golang", "kotlin", "swift", "java", "gradle", "cmake",
		"apk", "aab", "pub.dev", "pubspec", "github", "actions", "workflow", "docker", "kubernetes",
		"git ", "bash", "powershell", "sql", "postgres", "sqlite", "firebase", "api", "sdk", "json",
		"yaml", "toml", "regex", "http", "oauth", "ssl", "tls", "linux", "android", "xcode", "compiler",
		"exception", "traceback", "stack", "library", "package", "widget", "shader", "audioplayers"
	]
	for dm in dev_markers:
		if q.contains(dm):
			return true
	return false

static func _filter_relevant_results(query: String, results: Array[Dictionary], max_results: int) -> Array[Dictionary]:
	if results.is_empty():
		return []
	var kws: Array[String] = _extract_query_keywords(query)
	if kws.is_empty():
		var q_raw: String = query.strip_edges().to_lower()
		if q_raw.length() >= 2:
			kws.append(q_raw)
		else:
			return results.slice(0, mini(max_results, results.size()))
	var generic_w: Dictionary = _get_generic_query_words()
	var specific_kws: Array[String] = []
	for kw in kws:
		if not generic_w.has(kw):
			specific_kws.append(kw)
	var has_specific: bool = not specific_kws.is_empty()
	var q_low: String = query.to_lower()
	var spam_domains: Array[String] = [
		"roblox.com", "win-rar.com", "7-zip.org", "rarlab.com",
		"softonic.com", "uptodown.com", "download.cnet.com"
	]
	var scored: Array[Dictionary] = []
	for r in results:
		var title_l: String = str(r.get("title", "")).to_lower()
		var url_l: String = str(r.get("url", "")).to_lower()
		var snip_l: String = str(r.get("snippet", "")).to_lower()
		var hay: String = title_l + " " + url_l + " " + snip_l
		var is_spam: bool = false
		for sd in spam_domains:
			var sd_root: String = sd.split(".")[0]
			if url_l.contains(sd) and not q_low.contains(sd_root):
				is_spam = true
				break
		if is_spam:
			continue
		var sc: int = 0
		var hits: int = 0
		var spec_hits: int = 0
		for kw in kws:
			var is_spec: bool = not generic_w.has(kw)
			var in_tu: bool = title_l.contains(kw) or url_l.contains(kw)
			var in_any: bool = in_tu or snip_l.contains(kw)
			if in_any:
				if is_spec:
					sc += 5 if in_tu else 3
					spec_hits += 1
				else:
					sc += 2 if in_tu else 1
				hits += 1
			elif is_spec and kw.length() >= 6:
				var stem: String = kw.substr(0, kw.length() - 1 if kw.length() <= 7 else 6)
				if stem.length() >= 5 and hay.contains(stem):
					sc += 2
					hits += 1
					spec_hits += 1
		# Жёсткий порог релевантности: если в запросе указана технология (flutter, godot, dart, rust, python...),
		# результат обязан содержать хотя бы один тех-тег (иначе WinForms/C# не пролезет в запрос про Flutter!)
		var req_dev_tags: Array[String] = _extract_dev_tags(query)
		var primary_anchors: Array[String] = []
		for dt_a in req_dev_tags:
			if not (dt_a in ["windows", "linux", "macos", "android", "ios", "git"]):
				primary_anchors.append(dt_a)
		if not primary_anchors.is_empty():
			var has_anchor: bool = false
			for pa in primary_anchors:
				if hay.contains(pa):
					has_anchor = true
					sc += 6
					break
			if not has_anchor:
				continue
		if has_specific and spec_hits < 1:
			continue
		var min_hits: int = 2 if kws.size() >= 3 else 1
		if hits < min_hits:
			continue
		if sc >= 3:
			scored.append({"score": sc, "item": r})
	if scored.is_empty():
		return []
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("score", 0)) > int(b.get("score", 0)))
	var out: Array[Dictionary] = []
	for i in range(mini(max_results, scored.size())):
		out.append(scored[i]["item"] as Dictionary)
	return out

func execute_tool(tree: SceneTree, tool_name: String, arguments: Dictionary) -> Dictionary:
	var clean_tool: String = tool_name.strip_edges().to_lower()
	if clean_tool == "web_fetch":
		var raw_url: String = _sanitize_url(str(arguments.get("url", arguments.get("link", ""))))
		if raw_url == "":
			return {"ok": false, "is_error": true, "output": "Ошибка: укажите корректный параметр \"url\" (https://...) для чтения страницы."}
		if not _is_safe_public_url(raw_url):
			return {"ok": false, "is_error": true, "output": "Ошибка: разрешены только публичные http/https адреса (получено: %s)." % raw_url}
		var fetch_res: Dictionary = await _http_request_raw(tree, raw_url, HTTPClient.METHOD_GET, PackedStringArray(["User-Agent: " + BROWSER_UA]), "", 15.0)
		if not bool(fetch_res.get("ok", false)):
			var f_code: int = int(fetch_res.get("code", 0))
			var f_hint: String = ""
			if f_code == 403 or f_code == 401 or f_code == 429:
				f_hint = " (сайт ограничил автоматический доступ — выберите другой источник из web_search или официальный API)"
			elif f_code == 404:
				f_hint = " (страница не найдена — проверьте URL или выполните новый web_search)"
			return {"ok": false, "is_error": true, "output": "Не удалось загрузить страницу %s: %s%s" % [raw_url, str(fetch_res.get("error", "ошибка сети")), f_hint]}
		var f_ctype: String = str(fetch_res.get("content_type", "")).to_lower()
		if f_ctype.contains("application/pdf") or f_ctype.contains("application/zip") or f_ctype.contains("application/octet-stream") or f_ctype.begins_with("image/") or f_ctype.begins_with("audio/") or f_ctype.begins_with("video/"):
			return {"ok": false, "is_error": true, "output": "Страница %s имеет бинарный тип (%s) и не может быть прочитана как текст. Найдите текстовую страницу или документацию." % [raw_url, f_ctype]}
		var raw_body: String = str(fetch_res.get("body", ""))
		var is_plain_or_json: bool = f_ctype.contains("application/json") or f_ctype.contains("text/plain") or f_ctype.contains("text/markdown") or raw_url.to_lower().ends_with(".md") or raw_url.to_lower().ends_with(".json") or raw_url.to_lower().ends_with(".txt")
		var title_str: String = ""
		var text_clean: String = ""
		if is_plain_or_json:
			text_clean = raw_body.strip_edges().substr(0, 10000)
		else:
			var re_t: RegEx = RegEx.create_from_string("(?is)<title[^>]*>([\\s\\S]*?)</title>")
			var tm: RegExMatch = re_t.search(raw_body)
			if tm != null:
				title_str = _strip_html(tm.get_string(1)).substr(0, 180)
			text_clean = _strip_html(raw_body).substr(0, 9000)
		var hdr_parts: Array[String] = []
		if title_str != "":
			hdr_parts.append("Заголовок: " + title_str)
		hdr_parts.append("URL: " + raw_url)
		if f_ctype != "":
			hdr_parts.append("Тип: " + f_ctype.split(";")[0].strip_edges())
		var final_out: String = "\n".join(hdr_parts) + "\n\n" + (text_clean if text_clean != "" else "(страница не содержит текста)")
		return {"ok": true, "is_error": false, "output": final_out}

	# Default: web_search
	var query: String = _sanitize_search_query(str(arguments.get("query", arguments.get("q", arguments.get("text", "")))))
	if query == "":
		return {"ok": false, "is_error": true, "output": "Ошибка: укажите непустой параметр \"query\" для поиска в сети."}
	var max_res: int = clampi(int(arguments.get("max_results", arguments.get("limit", 5))), 1, 8)
	var diag: Array[String] = []
	var engine_name: String = ""
	var results: Array[Dictionary] = []

	# 1) Пользовательский поисковый движок (если выбран в настройках)
	if search_provider == "tavily":
		engine_name = "Tavily"
		results = await _search_tavily(tree, query, max_res, diag)
	elif search_provider == "brave":
		engine_name = "Brave Search"
		results = await _search_brave(tree, query, max_res, diag)
	elif search_provider == "searxng":
		engine_name = "SearXNG"
		results = await _search_searxng(tree, query, max_res, diag)

	if not results.is_empty():
		var custom_rel: Array[Dictionary] = _filter_relevant_results(query, results, max_res)
		if not custom_rel.is_empty():
			results = custom_rel
		else:
			diag.append(engine_name + ": нерелевантная выдача отклонена")
			results = []

	# 2) Бесплатный многоступенчатый fallback со строгой проверкой релевантности:
	# Нормализованный запрос -> DuckDuckGo HTML (POST) -> Yahoo Search -> DuckDuckGo Lite
	# -> (для dev-запросов) StackOverflow JSON API -> упрощённый запрос (Yahoo / DDG / Bing RSS) -> GitHub -> Wikipedia
	var norm_q: String = _normalize_search_query(query)
	var active_q: String = norm_q if norm_q != "" else query
	var simp_q: String = _simplify_search_query(query)
	var cand_lim: int = maxi(max_res * 2, 8)
	var is_dev_q: bool = _looks_like_dev_query(query)

	if results.is_empty():
		var ddg_h: Array[Dictionary] = await _search_ddg_html(tree, active_q, cand_lim, diag)
		var rel_dh: Array[Dictionary] = _filter_relevant_results(query, ddg_h, max_res)
		if not rel_dh.is_empty():
			engine_name = "DuckDuckGo"
			results = rel_dh
		elif not ddg_h.is_empty():
			diag.append("DuckDuckGo HTML: нерелевантная выдача отклонена")

	if results.is_empty():
		var yh_r: Array[Dictionary] = await _search_yahoo_html(tree, active_q, cand_lim, diag)
		var rel_yh: Array[Dictionary] = _filter_relevant_results(query, yh_r, max_res)
		if not rel_yh.is_empty():
			engine_name = "Yahoo Search"
			results = rel_yh
		elif not yh_r.is_empty():
			diag.append("Yahoo Search: нерелевантная выдача отклонена")

	if results.is_empty():
		var ddg_l: Array[Dictionary] = await _search_ddg_lite(tree, active_q, cand_lim, diag)
		var rel_dl: Array[Dictionary] = _filter_relevant_results(query, ddg_l, max_res)
		if not rel_dl.is_empty():
			engine_name = "DuckDuckGo Lite"
			results = rel_dl
		elif not ddg_l.is_empty():
			diag.append("DuckDuckGo Lite: нерелевантная выдача отклонена")

	if results.size() < mini(3, max_res) and is_dev_q:
		var so_q: String = active_q
		var so_r: Array[Dictionary] = await _search_stackoverflow(tree, so_q, cand_lim, diag)
		var rel_so: Array[Dictionary] = _filter_relevant_results(query, so_r, max_res)
		if not rel_so.is_empty():
			engine_name = "StackOverflow" if results.is_empty() else (engine_name + " + StackOverflow")
			for sr_i in rel_so:
				var dup_s: bool = false
				for ex_i in results:
					if str(ex_i.get("url", "")) == str(sr_i.get("url", "")):
						dup_s = true
						break
				if not dup_s and results.size() < max_res:
					results.append(sr_i)
	if results.size() < mini(3, max_res) and is_dev_q:
		var ghi_r: Array[Dictionary] = await _search_github_issues(tree, active_q, cand_lim, diag)
		var rel_ghi: Array[Dictionary] = _filter_relevant_results(query, ghi_r, max_res)
		if not rel_ghi.is_empty():
			engine_name = "GitHub Issues" if results.is_empty() else (engine_name + " + GitHub Issues")
			for gr_i in rel_ghi:
				var dup_g: bool = false
				for ex_g in results:
					if str(ex_g.get("url", "")) == str(gr_i.get("url", "")):
						dup_g = true
						break
				if not dup_g and results.size() < max_res:
					results.append(gr_i)

	if results.is_empty() and simp_q != "" and simp_q.to_lower() != active_q.to_lower():
		var s_yh: Array[Dictionary] = await _search_yahoo_html(tree, simp_q, cand_lim, diag)
		var rel_syh: Array[Dictionary] = _filter_relevant_results(query, s_yh, max_res)
		if not rel_syh.is_empty():
			engine_name = "Yahoo Search (упрощённый запрос)"
			results = rel_syh
		if results.is_empty():
			var s_dh: Array[Dictionary] = await _search_ddg_html(tree, simp_q, cand_lim, diag)
			var rel_sdh: Array[Dictionary] = _filter_relevant_results(query, s_dh, max_res)
			if not rel_sdh.is_empty():
				engine_name = "DuckDuckGo (упрощённый запрос)"
				results = rel_sdh

	if results.is_empty():
		var bing_q: String = simp_q if simp_q != "" else active_q
		var bing_r: Array[Dictionary] = await _search_bing_rss(tree, bing_q, cand_lim, diag)
		var rel_b: Array[Dictionary] = _filter_relevant_results(query, bing_r, max_res)
		if not rel_b.is_empty():
			engine_name = "Bing"
			results = rel_b
		elif not bing_r.is_empty():
			diag.append("Bing: нерелевантная выдача отклонена (мусор/заглушка)")

	if results.is_empty() and is_dev_q:
		var gh_q: String = simp_q if simp_q != "" else active_q
		var gh_r: Array[Dictionary] = await _search_github_web(tree, gh_q, max_res, diag)
		var rel_gh: Array[Dictionary] = _filter_relevant_results(query, gh_r, max_res)
		if not rel_gh.is_empty():
			engine_name = "GitHub"
			results = rel_gh

	if results.is_empty():
		var wiki_q: String = simp_q if simp_q != "" else active_q
		var wiki_r: Array[Dictionary] = await _search_wikipedia(tree, wiki_q, max_res, diag)
		var rel_w: Array[Dictionary] = _filter_relevant_results(query, wiki_r, max_res)
		if not rel_w.is_empty():
			engine_name = "Wikipedia"
			results = rel_w

	if results.is_empty():
		var diag_note: String = (" (диагностика: " + "; ".join(diag) + ")") if not diag.is_empty() else ""
		return {"ok": true, "is_error": false, "output": "По запросу \"%s\" ничего не найдено%s. Попробуйте упростить или переформулировать запрос." % [query, diag_note]}
	var blocks: Array[String] = []
	for i in range(results.size()):
		var r: Dictionary = results[i]
		var line: String = "%d. %s\n   URL: %s" % [i + 1, str(r.get("title", "")), str(r.get("url", ""))]
		var sn: String = str(r.get("snippet", "")).strip_edges()
		if sn != "":
			line += "\n   " + sn
		blocks.append(line)
	return {
		"ok": true,
		"is_error": false,
		"output": "Результаты поиска (%s) по запросу \"%s\":\n\n%s" % [engine_name, query, "\n\n".join(blocks)]
	}

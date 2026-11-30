class_name WebSearchManager
extends RefCounted

const SERVER_ID: String = "__builtin_web__"
const SERVER_NAME: String = "Веб-поиск"
const MAX_BODY_BYTES: int = 524288
const REQUEST_TIMEOUT_SEC: float = 15.0

var enabled: bool = false

static func is_web_call(server_id: String, tool_name: String) -> bool:
	var sid: String = server_id.strip_edges().to_lower()
	var tn: String = tool_name.strip_edges().to_lower()
	if sid == SERVER_ID or sid == "web" or sid == "web_search" or sid == "builtin_web":
		return true
	return tn == "web_search" or tn == "web_fetch"

func build_agent_system_prompt() -> String:
	if not enabled:
		return ""
	var lines: Array[String] = [
		"РЕЖИМ ПОИСКА В СЕТИ (ВКЛЮЧЁН ПОЛЬЗОВАТЕЛЕМ):",
		"У тебя есть встроенные инструменты для поиска актуальной информации в интернете и чтения веб-страниц.",
		"Используй их, если пользователь спрашивает о свежих событиях, новостях, актуальных версиях ПО, ценах, погоде, курсах, документации или фактах, требующих проверки в сети.",
		"Если вопрос не требует выхода в интернет, отвечай напрямую без лишних вызовов.",
		"",
		"Формат вызова (выведи ТОЛЬКО блок ```mcp_call ... ``` без выдуманного результата):",
		"```mcp_call",
		"{\"serverId\": \"__builtin_web__\", \"tool\": \"web_search\", \"arguments\": {\"query\": \"поисковый запрос\", \"max_results\": 5}}",
		"```",
		"",
		"### Сервис \"Веб-поиск\" (serverId: \"__builtin_web__\")",
		"Доступные инструменты:",
		"- `web_search` — поиск информации в интернете (заголовки, ссылки, сниппеты).",
		"  Параметры: query* (string): поисковый запрос; max_results (integer default:5): число результатов от 1 до 8",
		"- `web_fetch` — загрузить и прочитать текстовое содержимое веб-страницы по URL из результатов поиска.",
		"  Параметры: url* (string): полный URL страницы (https://...)",
		"",
		"ОБЯЗАТЕЛЬНОЕ ПРАВИЛО ОФОРМЛЕНИЯ ССЫЛОК:",
		"- НЕ используй голые числовые сноски вроде `[1, 3, 5]` без самих ссылок!",
		"- Всегда давай кликабельные Markdown-ссылки `[Название](https://...)` прямо в тексте ответа и в конце добавляй краткий список «**Источники:**» со ссылками `[Заголовок](https://...)` на использованные страницы."
	]
	return "\n".join(lines)

func execute_tool(tree: SceneTree, tool_name: String, arguments: Dictionary) -> Dictionary:
	var clean_tool: String = tool_name.strip_edges().to_lower()
	if clean_tool == "web_fetch":
		var raw_url: String = str(arguments.get("url", arguments.get("link", ""))).strip_edges()
		return await _fetch_web_page(tree, raw_url, 10000)
	var query: String = str(arguments.get("query", arguments.get("q", arguments.get("text", "")))).strip_edges()
	var max_res: int = clampi(int(arguments.get("max_results", arguments.get("limit", 5))), 1, 8)
	return await _web_search(tree, query, max_res)

func _parse_url(raw_url: String) -> Dictionary:
	var clean: String = raw_url.strip_edges()
	var is_ssl: bool = clean.begins_with("https://")
	var is_http: bool = clean.begins_with("http://")
	if not is_ssl and not is_http:
		return {}
	var rest: String = clean.substr(8) if is_ssl else clean.substr(7)
	var slash_pos: int = rest.find("/")
	var host_part: String = rest if slash_pos == -1 else rest.substr(0, slash_pos)
	var req_path: String = "/" if slash_pos == -1 else rest.substr(slash_pos)
	var at_pos: int = host_part.find("@")
	if at_pos != -1:
		return {}
	var host: String = host_part
	var port: int = 443 if is_ssl else 80
	var colon_pos: int = host_part.rfind(":")
	if colon_pos != -1 and not host_part.ends_with("]"):
		host = host_part.substr(0, colon_pos)
		port = int(host_part.substr(colon_pos + 1))
	if host.strip_edges() == "":
		return {}
	return {"is_ssl": is_ssl, "host": host, "port": port, "path": req_path, "origin": ("https://" if is_ssl else "http://") + host_part}

func _resolve_redirect(base_info: Dictionary, location: String) -> String:
	var loc: String = location.strip_edges()
	if loc.begins_with("https://") or loc.begins_with("http://"):
		return loc
	if loc.begins_with("//"):
		return ("https:" if bool(base_info.get("is_ssl", true)) else "http:") + loc
	if loc.begins_with("/"):
		return str(base_info.get("origin", "")) + loc
	return str(base_info.get("origin", "")) + "/" + loc

func _http_get_text(tree: SceneTree, raw_url: String, extra_headers: Array[String] = [], max_redirects: int = 3) -> Dictionary:
	var cur_url: String = raw_url.strip_edges()
	for hop in range(max_redirects + 1):
		var u: Dictionary = _parse_url(cur_url)
		if u.is_empty():
			return {"ok": false, "status": 0, "body": "", "url": cur_url, "error": "Некорректный URL (поддерживаются только http:// и https://)."}
		var client: HTTPClient = HTTPClient.new()
		var tls_opt: TLSOptions = TLSOptions.client() if bool(u["is_ssl"]) else null
		var err: int = client.connect_to_host(str(u["host"]), int(u["port"]), tls_opt)
		if err != OK:
			client.close()
			return {"ok": false, "status": 0, "body": "", "url": cur_url, "error": "Не удалось подключиться к %s (код %d)" % [str(u["host"]), err]}

		var start_ms: int = Time.get_ticks_msec()
		while client.get_status() == HTTPClient.STATUS_CONNECTING or client.get_status() == HTTPClient.STATUS_RESOLVING:
			client.poll()
			if (Time.get_ticks_msec() - start_ms) / 1000.0 > REQUEST_TIMEOUT_SEC:
				client.close()
				return {"ok": false, "status": 0, "body": "", "url": cur_url, "error": "Таймаут подключения к %s" % str(u["host"])}
			await tree.process_frame

		if client.get_status() != HTTPClient.STATUS_CONNECTED:
			client.close()
			return {"ok": false, "status": 0, "body": "", "url": cur_url, "error": "Сбой TCP/TLS соединения с %s" % str(u["host"])}

		var hdrs: Array[String] = [
			"User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36",
			"Accept-Language: ru-RU,ru;q=0.9,en-US;q=0.8,en;q=0.7",
			"Accept-Encoding: identity"
		]
		for eh in extra_headers:
			hdrs.append(eh)
		err = client.request(HTTPClient.METHOD_GET, str(u["path"]), PackedStringArray(hdrs))
		if err != OK:
			client.close()
			return {"ok": false, "status": 0, "body": "", "url": cur_url, "error": "Ошибка HTTP-запроса (код %d)" % err}

		while client.get_status() == HTTPClient.STATUS_REQUESTING:
			client.poll()
			if (Time.get_ticks_msec() - start_ms) / 1000.0 > REQUEST_TIMEOUT_SEC:
				client.close()
				return {"ok": false, "status": 0, "body": "", "url": cur_url, "error": "Таймаут ожидания ответа от %s" % str(u["host"])}
			await tree.process_frame

		var code: int = client.get_response_code()
		var resp_headers: Dictionary = client.get_response_headers_as_dictionary()
		var ct: String = ""
		var loc: String = ""
		for hk in resp_headers.keys():
			var hkl: String = str(hk).to_lower()
			if hkl == "content-type":
				ct = str(resp_headers[hk]).to_lower()
			elif hkl == "location":
				loc = str(resp_headers[hk])

		if code >= 300 and code < 400 and loc != "" and hop < max_redirects:
			client.close()
			cur_url = _resolve_redirect(u, loc)
			continue

		var body_bytes: PackedByteArray = PackedByteArray()
		while client.get_status() == HTTPClient.STATUS_BODY:
			client.poll()
			var chunk: PackedByteArray = client.read_response_body_chunk()
			if chunk.size() > 0:
				if body_bytes.size() + chunk.size() > MAX_BODY_BYTES:
					var remain: int = MAX_BODY_BYTES - body_bytes.size()
					if remain > 0:
						body_bytes.append_array(chunk.slice(0, remain))
					break
				body_bytes.append_array(chunk)
			if (Time.get_ticks_msec() - start_ms) / 1000.0 > REQUEST_TIMEOUT_SEC:
				break
			await tree.process_frame
		client.close()

		var body_txt: String = body_bytes.get_string_from_utf8()
		return {"ok": code >= 200 and code < 300, "status": code, "body": body_txt, "content_type": ct, "url": cur_url, "error": "" if (code >= 200 and code < 300) else "HTTP %d" % code}
	return {"ok": false, "status": 0, "body": "", "url": cur_url, "error": "Слишком много перенаправлений"}

static func _decode_html_entities(s: String) -> String:
	var out: String = s.replace("&amp;", "&").replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"").replace("&#39;", "'").replace("&apos;", "'").replace("&nbsp;", " ")
	var re_dec: RegEx = RegEx.create_from_string("&#(\\d+);")
	if re_dec != null:
		var matches: Array[RegExMatch] = re_dec.search_all(out)
		for i in range(matches.size() - 1, -1, -1):
			var m: RegExMatch = matches[i]
			var cp: int = int(m.get_string(1))
			if cp > 0 and cp <= 0x10FFFF:
				out = out.substr(0, m.get_start()) + char(cp) + out.substr(m.get_end())
	var re_hex: RegEx = RegEx.create_from_string("&#[xX]([0-9a-fA-F]+);")
	if re_hex != null:
		var matches_h: Array[RegExMatch] = re_hex.search_all(out)
		for i in range(matches_h.size() - 1, -1, -1):
			var m: RegExMatch = matches_h[i]
			var cp: int = m.get_string(1).hex_to_int()
			if cp > 0 and cp <= 0x10FFFF:
				out = out.substr(0, m.get_start()) + char(cp) + out.substr(m.get_end())
	return out

static func _strip_html(html: String) -> String:
	var s: String = html
	for pat in ["(?is)<script[^>]*>.*?</script>", "(?is)<style[^>]*>.*?</style>", "(?is)<noscript[^>]*>.*?</noscript>", "(?is)<svg[^>]*>.*?</svg>"]:
		var re_rm: RegEx = RegEx.create_from_string(pat)
		if re_rm != null:
			s = re_rm.sub(s, " ", true)
	var re_br: RegEx = RegEx.create_from_string("(?i)<(?:br|/p|/div|/li|/h[1-6]|/tr|/section|/article)\\b[^>]*>")
	if re_br != null:
		s = re_br.sub(s, "\n", true)
	var re_tag: RegEx = RegEx.create_from_string("(?s)<[^>]+>")
	if re_tag != null:
		s = re_tag.sub(s, " ", true)
	s = _decode_html_entities(s)
	var re_sp: RegEx = RegEx.create_from_string("[ \\t\\r]+")
	if re_sp != null:
		s = re_sp.sub(s, " ", true)
	var re_nl: RegEx = RegEx.create_from_string("\\n{3,}")
	if re_nl != null:
		s = re_nl.sub(s, "\n\n", true)
	return s.strip_edges()

static func _unwrap_ddg_url(raw_href: String) -> String:
	var href: String = _decode_html_entities(raw_href).strip_edges()
	if href.begins_with("//"):
		href = "https:" + href
	var uddg_pos: int = href.find("uddg=")
	if uddg_pos != -1 and "duckduckgo.com" in href:
		var part: String = href.substr(uddg_pos + 5)
		var amp_pos: int = part.find("&")
		if amp_pos != -1:
			part = part.substr(0, amp_pos)
		var decoded: String = part.uri_decode()
		if decoded.begins_with("http://") or decoded.begins_with("https://"):
			return decoded
	if href.begins_with("http://") or href.begins_with("https://"):
		return href
	return ""

func _search_ddg_html(tree: SceneTree, query: String, max_results: int) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var url: String = "https://html.duckduckgo.com/html/?q=" + query.uri_encode()
	var resp: Dictionary = await _http_get_text(tree, url, ["Accept: text/html,application/xhtml+xml;q=0.9,*/*;q=0.8"], 1)
	if not bool(resp.get("ok", false)):
		return hits
	var html: String = str(resp.get("body", ""))
	var re_link: RegEx = RegEx.create_from_string("(?is)<a[^>]*class=\"[^\"]*result__a[^\"]*\"[^>]*href=\"([^\"]+)\"[^>]*>(.*?)</a>")
	var re_snip: RegEx = RegEx.create_from_string("(?is)<(?:a|div|span)[^>]*class=\"[^\"]*result__snippet[^\"]*\"[^>]*>(.*?)</(?:a|div|span)>")
	if re_link == null:
		return hits
	var link_matches: Array[RegExMatch] = re_link.search_all(html)
	var snip_matches: Array[RegExMatch] = re_snip.search_all(html) if re_snip != null else []
	for i in range(link_matches.size()):
		if hits.size() >= max_results:
			break
		var lm: RegExMatch = link_matches[i]
		var clean_url: String = _unwrap_ddg_url(lm.get_string(1))
		var title: String = _strip_html(lm.get_string(2)).replace("\n", " ").strip_edges()
		if clean_url == "" or title == "":
			continue
		var next_pos: int = link_matches[i + 1].get_start() if i + 1 < link_matches.size() else html.length()
		var snippet: String = ""
		for sm in snip_matches:
			if sm.get_start() > lm.get_start() and sm.get_start() < next_pos:
				snippet = _strip_html(sm.get_string(1)).replace("\n", " ").strip_edges()
				break
		hits.append({"title": title, "url": clean_url, "snippet": snippet, "source": "DuckDuckGo"})
	return hits

func _search_ddg_instant(tree: SceneTree, query: String, max_results: int) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var url: String = "https://api.duckduckgo.com/?q=" + query.uri_encode() + "&format=json&no_html=1&skip_disambig=1"
	var resp: Dictionary = await _http_get_text(tree, url, ["Accept: application/json"], 1)
	if not bool(resp.get("ok", false)):
		return hits
	var parsed: Variant = JSON.parse_string(str(resp.get("body", "")))
	if not (parsed is Dictionary):
		return hits
	var d: Dictionary = parsed
	var abs_txt: String = str(d.get("AbstractText", "")).strip_edges()
	var abs_url: String = str(d.get("AbstractURL", "")).strip_edges()
	if abs_txt != "" and (abs_url.begins_with("http://") or abs_url.begins_with("https://")):
		hits.append({"title": str(d.get("Heading", query)), "url": abs_url, "snippet": abs_txt, "source": "DuckDuckGo Instant"})
	var rel_var: Variant = d.get("RelatedTopics", [])
	if rel_var is Array:
		for item in (rel_var as Array):
			if hits.size() >= max_results:
				break
			if item is Dictionary:
				var it: Dictionary = item
				var txt: String = str(it.get("Text", "")).strip_edges()
				var fu: String = str(it.get("FirstURL", "")).strip_edges()
				if txt != "" and (fu.begins_with("http://") or fu.begins_with("https://")):
					hits.append({"title": txt.substr(0, 72), "url": fu, "snippet": txt, "source": "DuckDuckGo Instant"})
	return hits

func _search_wikipedia(tree: SceneTree, query: String, max_results: int) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var re_cyr: RegEx = RegEx.create_from_string("[А-Яа-яЁё]")
	var has_cyr: bool = re_cyr != null and re_cyr.search(query) != null
	var langs: Array[String] = ["ru", "en"] if has_cyr else ["en", "ru"]
	for lang in langs:
		if hits.size() >= max_results:
			break
		var url: String = "https://%s.wikipedia.org/w/api.php?action=query&list=search&srsearch=%s&srlimit=%d&utf8=1&format=json" % [lang, query.uri_encode(), max_results]
		var resp: Dictionary = await _http_get_text(tree, url, ["Accept: application/json"], 1)
		if not bool(resp.get("ok", false)):
			continue
		var parsed: Variant = JSON.parse_string(str(resp.get("body", "")))
		if not (parsed is Dictionary):
			continue
		var q_obj: Variant = (parsed as Dictionary).get("query", {})
		if not (q_obj is Dictionary):
			continue
		var list_var: Variant = (q_obj as Dictionary).get("search", [])
		if not (list_var is Array):
			continue
		for item in (list_var as Array):
			if hits.size() >= max_results:
				break
			if item is Dictionary:
				var it: Dictionary = item
				var title: String = str(it.get("title", "")).strip_edges()
				if title == "":
					continue
				var page_url: String = "https://%s.wikipedia.org/wiki/%s" % [lang, title.replace(" ", "_").uri_encode()]
				var snip: String = _strip_html(str(it.get("snippet", ""))).replace("\n", " ").strip_edges()
				hits.append({"title": title, "url": page_url, "snippet": snip, "source": "Wikipedia (%s)" % lang})
	return hits

func _web_search(tree: SceneTree, query: String, max_results: int) -> Dictionary:
	if query == "":
		return {"ok": false, "is_error": true, "output": "Ошибка: укажите непустой параметр 'query' для поиска в сети."}
	var hits: Array[Dictionary] = await _search_ddg_html(tree, query, max_results)
	var engine: String = "DuckDuckGo"
	if hits.is_empty():
		var inst: Array[Dictionary] = await _search_ddg_instant(tree, query, max_results)
		var wiki: Array[Dictionary] = await _search_wikipedia(tree, query, max_results)
		for h in inst:
			if hits.size() < max_results:
				hits.append(h)
		for h in wiki:
			if hits.size() < max_results:
				hits.append(h)
		engine = "DuckDuckGo Instant + Wikipedia" if not inst.is_empty() else "Wikipedia"
	if hits.is_empty():
		return {"ok": true, "is_error": false, "output": "По запросу \"%s\" ничего не найдено. Попробуйте переформулировать запрос (короче или на английском)." % query}
	var parts: Array[String] = ["Результаты поиска (%s) по запросу \"%s\":" % [engine, query]]
	for i in range(hits.size()):
		var h: Dictionary = hits[i]
		var block: String = "%d. %s\n   URL: %s" % [i + 1, str(h.get("title", "")), str(h.get("url", ""))]
		var sn: String = str(h.get("snippet", "")).strip_edges()
		if sn != "":
			block += "\n   " + sn
		parts.append(block)
	return {"ok": true, "is_error": false, "output": "\n\n".join(parts)}

func _fetch_web_page(tree: SceneTree, raw_url: String, max_chars: int) -> Dictionary:
	if raw_url == "" or (not raw_url.begins_with("http://") and not raw_url.begins_with("https://")):
		return {"ok": false, "is_error": true, "output": "Ошибка: укажите корректный URL страницы (http:// или https://)."}
	var resp: Dictionary = await _http_get_text(tree, raw_url, ["Accept: text/html, text/plain, application/json;q=0.9, */*;q=0.5"], 3)
	if not bool(resp.get("ok", false)):
		return {"ok": false, "is_error": true, "output": "Не удалось загрузить страницу: " + str(resp.get("error", "HTTP ошибка"))}
	var body: String = str(resp.get("body", ""))
	var ct: String = str(resp.get("content_type", ""))
	var title: String = ""
	var text: String = ""
	if "html" in ct or body.strip_edges().begins_with("<"):
		var re_t: RegEx = RegEx.create_from_string("(?is)<title[^>]*>(.*?)</title>")
		if re_t != null:
			var tm: RegExMatch = re_t.search(body)
			if tm != null:
				title = _strip_html(tm.get_string(1)).replace("\n", " ").strip_edges()
		text = _strip_html(body)
	else:
		text = body.strip_edges()
	if text.length() > max_chars:
		text = text.substr(0, max_chars) + "\n…[текст сокращён]"
	var hdr: String = ("Заголовок: %s\n" % title) if title != "" else ""
	hdr += "URL: %s\n\n" % str(resp.get("url", raw_url))
	return {"ok": true, "is_error": false, "output": (hdr + text).strip_edges()}

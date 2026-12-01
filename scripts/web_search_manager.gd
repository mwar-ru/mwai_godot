class_name WebSearchManager
extends RefCounted

const SERVER_ID: String = "__builtin_web__"
const SERVER_NAME: String = "Веб-поиск"
const USER_AGENT: String = "Mozilla/5.0 (compatible; mwai-playground/0.5.5; +https://github.com/mwar-ru/mwai_godot)"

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
	var bt: String = String.chr(96)
	var fence: String = bt + bt + bt
	return "\n".join([
		"РЕЖИМ ПОИСКА В СЕТИ (ВКЛЮЧЁН ПОЛЬЗОВАТЕЛЕМ):",
		"У тебя есть встроенные инструменты для поиска актуальной информации в интернете и чтения веб-страниц.",
		"Используй их, если пользователь спрашивает о свежих событиях, новостях, актуальных версиях ПО, ценах, погоде, курсах, документации или фактах, которые нужно проверить в интернете.",
		"Если вопрос не требует выхода в интернет (математика, объяснение базовых понятий, рефакторинг кода из переписки), отвечай напрямую без лишних вызовов.",
		"",
		"Формат вызова (выведи ТОЛЬКО блок " + fence + "mcp_call ... " + fence + " без выдуманного результата):",
		fence + "mcp_call",
		"{\"serverId\": \"" + SERVER_ID + "\", \"tool\": \"web_search\", \"arguments\": {\"query\": \"поисковый запрос\", \"max_results\": 5}}",
		fence,
		"",
		"### Сервис \"" + SERVER_NAME + "\" (serverId: \"" + SERVER_ID + "\")",
		"Доступные инструменты:",
		"- " + bt + "web_search" + bt + " — поиск информации в интернете (заголовки, ссылки, сниппеты).",
		"  Параметры: query* (string): поисковый запрос; max_results (integer default:5): количество результатов от 1 до 8",
		"- " + bt + "web_fetch" + bt + " — загрузить и прочитать текстовое содержимое конкретной веб-страницы по URL из результатов поиска.",
		"  Параметры: url* (string): полный URL страницы (https://...)",
		"",
		"ОБЯЗАТЕЛЬНОЕ ПРАВИЛО ОФОРМЛЕНИЯ ССЫЛОК:",
		"- НЕ используй голые числовые сноски вроде " + bt + "[1, 3, 5]" + bt + " без самих ссылок!",
		"- Всегда давай кликабельные Markdown-ссылки " + bt + "[Название](https://...)" + bt + " прямо в тексте ответа и в конце добавляй краткий список «**Источники:**» со ссылками " + bt + "[Заголовок](https://...)" + bt + " на использованные страницы."
	])

static func _strip_html(raw: String) -> String:
	var s: String = raw
	var re_script: RegEx = RegEx.create_from_string("(?is)<(script|style|noscript|svg)[^>]*>[\\s\\S]*?</\\1>")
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
	if host.begins_with("127.") or host.begins_with("10.") or host.begins_with("192.168.") or host.begins_with("169.254."):
		return false
	return true

func _http_get(tree: SceneTree, url_str: String, timeout_sec: float = 12.0) -> Dictionary:
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = timeout_sec
	req.max_redirects = 5
	tree.root.add_child(req)
	var headers: PackedStringArray = PackedStringArray([
		"User-Agent: " + USER_AGENT,
		"Accept: text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8",
		"Accept-Language: ru-RU,ru;q=0.9,en-US;q=0.8,en;q=0.7"
	])
	var err: int = req.request(url_str, headers, HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		return {"ok": false, "code": 0, "body": "", "error": "HTTPRequest init failed (%d)" % err}
	var res: Array = await req.request_completed
	req.queue_free()
	var r_code: int = int(res[0])
	var http_code: int = int(res[1])
	var body_bytes: PackedByteArray = res[3]
	var body_str: String = body_bytes.get_string_from_utf8()
	if r_code != HTTPRequest.RESULT_SUCCESS or http_code < 200 or http_code >= 400:
		return {"ok": false, "code": http_code, "body": body_str, "error": "HTTP %d (code %d)" % [http_code, r_code]}
	return {"ok": true, "code": http_code, "body": body_str, "error": ""}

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

func _search_ddg_html(tree: SceneTree, query: String, max_results: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var url: String = "https://html.duckduckgo.com/html/?q=" + query.uri_encode()
	var resp: Dictionary = await _http_get(tree, url, 12.0)
	if not bool(resp.get("ok", false)):
		return out
	var html: String = str(resp.get("body", ""))
	var re_link: RegEx = RegEx.create_from_string("(?is)<a[^>]*class=\"[^\"]*result__a[^\"]*\"[^>]*href=\"([^\"]+)\"[^>]*>([\\s\\S]*?)</a>")
	var re_snip: RegEx = RegEx.create_from_string("(?is)class=\"[^\"]*result__snippet[^\"]*\"[^>]*>([\\s\\S]*?)</(?:a|div|span)>")
	var links: Array[RegExMatch] = re_link.search_all(html)
	var snips: Array[RegExMatch] = re_snip.search_all(html)
	for i in range(mini(links.size(), max_results)):
		var href: String = _unwrap_ddg_url(links[i].get_string(1))
		var title: String = _strip_html(links[i].get_string(2))
		var snippet: String = _strip_html(snips[i].get_string(1)) if i < snips.size() else ""
		if title != "" and (href.begins_with("http://") or href.begins_with("https://")):
			out.append({"title": title, "url": href, "snippet": snippet})
	return out

func _search_wikipedia(tree: SceneTree, query: String, max_results: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var has_cyr: bool = false
	for i in range(query.length()):
		var c: int = query.unicode_at(i)
		if c >= 0x0400 and c <= 0x04FF:
			has_cyr = true
			break
	var lang: String = "ru" if has_cyr else "en"
	var url: String = "https://%s.wikipedia.org/w/api.php?action=opensearch&search=%s&limit=%d&namespace=0&format=json" % [lang, query.uri_encode(), max_results]
	var resp: Dictionary = await _http_get(tree, url, 10.0)
	if not bool(resp.get("ok", false)):
		return out
	var parsed: Variant = JSON.parse_string(str(resp.get("body", "")))
	if not (parsed is Array) or (parsed as Array).size() < 4:
		return out
	var arr: Array = parsed
	var titles: Array = arr[1] if arr[1] is Array else []
	var descs: Array = arr[2] if arr[2] is Array else []
	var urls: Array = arr[3] if arr[3] is Array else []
	for i in range(mini(titles.size(), urls.size())):
		out.append({
			"title": str(titles[i]),
			"url": str(urls[i]),
			"snippet": str(descs[i]) if i < descs.size() else ""
		})
	return out

func execute_tool(tree: SceneTree, tool_name: String, arguments: Dictionary) -> Dictionary:
	var clean_tool: String = tool_name.strip_edges().to_lower()
	if clean_tool == "web_fetch":
		var raw_url: String = str(arguments.get("url", arguments.get("link", ""))).strip_edges()
		if raw_url == "":
			return {"ok": false, "is_error": true, "output": "Ошибка: укажите параметр \"url\" (https://...) для чтения страницы."}
		if not _is_safe_public_url(raw_url):
			return {"ok": false, "is_error": true, "output": "Ошибка: разрешены только публичные http/https адреса."}
		var fetch_res: Dictionary = await _http_get(tree, raw_url, 15.0)
		if not bool(fetch_res.get("ok", false)):
			return {"ok": false, "is_error": true, "output": "Не удалось загрузить страницу: " + str(fetch_res.get("error", "ошибка сети"))}
		var raw_html: String = str(fetch_res.get("body", ""))
		var title_str: String = ""
		var re_t: RegEx = RegEx.create_from_string("(?is)<title[^>]*>([\\s\\S]*?)</title>")
		var tm: RegExMatch = re_t.search(raw_html)
		if tm != null:
			title_str = _strip_html(tm.get_string(1)).substr(0, 180)
		var text_clean: String = _strip_html(raw_html).substr(0, 9000)
		var hdr_parts: Array[String] = []
		if title_str != "":
			hdr_parts.append("Заголовок: " + title_str)
		hdr_parts.append("URL: " + raw_url)
		var final_out: String = "\n".join(hdr_parts) + "\n\n" + (text_clean if text_clean != "" else "(страница не содержит текста)")
		return {"ok": true, "is_error": false, "output": final_out}

	# Default: web_search
	var query: String = str(arguments.get("query", arguments.get("q", arguments.get("text", "")))).strip_edges()
	if query == "":
		return {"ok": false, "is_error": true, "output": "Ошибка: укажите непустой параметр \"query\" для поиска в сети."}
	var max_res: int = clampi(int(arguments.get("max_results", arguments.get("limit", 5))), 1, 8)
	var engine_name: String = "DuckDuckGo"
	var results: Array[Dictionary] = await _search_ddg_html(tree, query, max_res)
	if results.is_empty():
		engine_name = "Wikipedia"
		results = await _search_wikipedia(tree, query, max_res)
	if results.is_empty():
		return {"ok": true, "is_error": false, "output": "По запросу \"%s\" ничего не найдено. Попробуйте переформулировать запрос (короче или на английском)." % query}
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

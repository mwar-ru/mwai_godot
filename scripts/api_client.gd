class_name ApiClient
extends RefCounted

const QuestMasterPromptScript = preload("res://scripts/quest/quest_master_prompt.gd")

var base_url: String = "http://localhost:11434/v1"
var provider: String = "auto"
var auth_type: String = "auto"
var auth_token: String = ""
var model_name: String = "qwen2.5:latest"
var fast_mode: bool = true
var request_timeout_sec: float = 0.0

const CONNECTION_TIMEOUT_SEC: float = 15.0
const DEFAULT_CLOUD_TIMEOUT_SEC: float = 120.0
const DEFAULT_LOCAL_TIMEOUT_SEC: float = 300.0
const MIN_REQUEST_TIMEOUT_SEC: float = 15.0
const MAX_REQUEST_TIMEOUT_SEC: float = 1800.0

signal token_received(delta: String)
signal thinking_token_received(delta: String)
signal stream_status_changed(status_text: String, elapsed_sec: float, token_count: int)
signal stream_finished(narrative: String, thinking: String, stats: Dictionary)
signal stream_error(error_message: String)
signal model_context_limit_updated(limit_tokens: int)

const MODEL_CTX_CACHE_PATH: String = "user://model_ctx_cache.json"
const DEFAULT_CONTEXT_WINDOW: int = 128000
var _model_ctx_cache: Dictionary = {}
var _ctx_cache_loaded: bool = false
var _last_partial_narrative: String = ""
var _last_partial_thinking: String = ""
var _stream_partial_emitted: bool = false

func _init() -> void:
	_load_ctx_cache()

static func _ctx_cache_key(p_url: String, p_model: String) -> String:
	var u: String = p_url.strip_edges().to_lower().trim_suffix("/")
	var m: String = p_model.strip_edges().to_lower()
	return u + "|" + m

func _load_ctx_cache() -> void:
	if _ctx_cache_loaded:
		return
	_ctx_cache_loaded = true
	if not FileAccess.file_exists(MODEL_CTX_CACHE_PATH):
		return
	var f: FileAccess = FileAccess.open(MODEL_CTX_CACHE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		_model_ctx_cache = (parsed as Dictionary).duplicate(true)

func _save_ctx_cache() -> void:
	var f: FileAccess = FileAccess.open(MODEL_CTX_CACHE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_model_ctx_cache))
		f.close()

func record_model_context_limit(p_url: String, p_model: String, limit_tokens: int, save_now: bool = true) -> void:
	if limit_tokens < 1024 or p_model.strip_edges() == "":
		return
	_load_ctx_cache()
	var k_full: String = _ctx_cache_key(p_url, p_model)
	var changed: bool = (int(_model_ctx_cache.get(k_full, 0)) != limit_tokens)
	_model_ctx_cache[k_full] = limit_tokens
	if not is_local_host(str(_parse_url(p_url).get("host", ""))):
		var k_model: String = "|" + p_model.strip_edges().to_lower()
		if int(_model_ctx_cache.get(k_model, 0)) != limit_tokens:
			changed = true
		_model_ctx_cache[k_model] = limit_tokens
	if changed and save_now:
		_save_ctx_cache()

static func _extract_ctx_limit_from_dict(m: Dictionary) -> int:
	for k in ["loaded_context_length", "context_length", "context_window", "max_model_len", "max_context_length", "inputTokenLimit", "input_token_limit", "num_ctx", "n_ctx", "max_input_tokens"]:
		if m.has(k):
			var v: int = int(m[k])
			if v >= 1024:
				return v
	var tp: Variant = m.get("top_provider", null)
	if tp is Dictionary:
		var v2: int = int((tp as Dictionary).get("context_length", 0))
		if v2 >= 1024:
			return v2
	var lim: Variant = m.get("limits", null)
	if lim is Dictionary:
		var v3: int = int((lim as Dictionary).get("context", (lim as Dictionary).get("context_length", (lim as Dictionary).get("input", 0))))
		if v3 >= 1024:
			return v3
	return 0

static func _known_cloud_context_limit(p_model: String) -> int:
	var m: String = p_model.strip_edges().to_lower()
	if m == "":
		return 0
	if "gemini-3" in m or "gemini-2.5" in m or "gemini-2.0" in m or "gemini-1.5" in m or "gemini-flash" in m or "gemini-pro" in m:
		return 1048576
	if "gpt-4.1" in m:
		return 1047576
	if "gpt-5" in m:
		return 400000
	if "claude-3" in m or "claude-4" in m or "claude-sonnet" in m or "claude-opus" in m or "claude-haiku" in m or "o3" in m or "o4" in m:
		return 200000
	if "gpt-4o" in m or "o1" in m or "deepseek" in m or "qwen3" in m or "qwen2.5" in m or "llama-3.3" in m or "llama-3.1" in m or "mistral-large" in m:
		return 128000
	return 0

func get_model_context_limit(p_url: String = "", p_model: String = "") -> int:
	_load_ctx_cache()
	var use_url: String = p_url if p_url.strip_edges() != "" else base_url
	var use_model: String = p_model if p_model.strip_edges() != "" else model_name
	var k_full: String = _ctx_cache_key(use_url, use_model)
	if _model_ctx_cache.has(k_full) and int(_model_ctx_cache[k_full]) >= 1024:
		return int(_model_ctx_cache[k_full])
	var host_s: String = str(_parse_url(use_url).get("host", ""))
	if not is_local_host(host_s):
		var k_model: String = "|" + use_model.strip_edges().to_lower()
		if _model_ctx_cache.has(k_model) and int(_model_ctx_cache[k_model]) >= 1024:
			return int(_model_ctx_cache[k_model])
	var known: int = _known_cloud_context_limit(use_model)
	if known >= 1024:
		return known
	return DEFAULT_CONTEXT_WINDOW

static func _ollama_model_matches(candidate: String, target: String) -> bool:
	var c: String = candidate.strip_edges().to_lower()
	var t: String = target.strip_edges().to_lower()
	if c == "" or t == "":
		return false
	if c == t:
		return true
	if not (":" in t) and c == t + ":latest":
		return true
	if not (":" in c) and t == c + ":latest":
		return true
	return false

func _http_json_get(tree: SceneTree, url_str: String, headers: PackedStringArray, timeout_sec: float = 6.0) -> Variant:
	if tree == null or tree.root == null:
		return null
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = timeout_sec
	tree.root.add_child(req)
	var err: int = req.request(url_str, headers, HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		return null
	var res: Array = await req.request_completed
	req.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200:
		return null
	return JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())

func fetch_active_model_context_limit(tree: SceneTree) -> int:
	var cached_before: int = get_model_context_limit(base_url, model_name)
	if tree == null or tree.root == null or model_name.strip_edges() == "":
		return cached_before
	var prov: String = detect_provider()
	var u: Dictionary = _parse_url(base_url)
	var scheme: String = "https" if bool(u.get("is_ssl", false)) else "http"
	var host_s: String = str(u.get("host", "localhost"))
	var port_i: int = int(u.get("port", 443 if scheme == "https" else 80))
	var port_part: String = "" if ((scheme == "https" and port_i == 443) or (scheme == "http" and port_i == 80)) else (":" + str(port_i))
	var origin: String = "%s://%s%s" % [scheme, host_s, port_part]
	var path_prefix: String = str(u.get("path_prefix", ""))
	var is_local_srv: bool = is_local_host(host_s)

	# Для Ollama и ЛЮБОГО локального сервера (включая OpenAI-compatible URL /v1) сначала проверяем живой /api/ps и LM Studio /api/v0/models
	if prov == "ollama" or is_local_srv:
		var op: String = path_prefix.trim_suffix("/v1")
		var found_ctx: int = 0
		var is_ollama_alive: bool = false
		# 1) Опрашиваем /api/ps — именно там Ollama отдаёт фактический загруженный context_length (напр. 65536 = 64k)!
		var ps_parsed: Variant = await _http_json_get(tree, origin + op + "/api/ps", _get_headers(prov), 4.0)
		if ps_parsed is Dictionary and (ps_parsed as Dictionary).has("models"):
			is_ollama_alive = true
			var ps_models: Variant = (ps_parsed as Dictionary).get("models", [])
			if ps_models is Array:
				for pm_var in (ps_models as Array):
					if pm_var is Dictionary:
						var pm: Dictionary = pm_var as Dictionary
						var pm_name: String = str(pm.get("model", pm.get("name", "")))
						if _ollama_model_matches(pm_name, model_name):
							var ps_ctx: int = _extract_ctx_limit_from_dict(pm)
							if ps_ctx >= 1024:
								found_ctx = ps_ctx
								break
		# 1б) Если сервер не Ollama, но локальный (например LM Studio) — пробуем /api/v0/models (loaded_context_length)
		if found_ctx < 1024 and not is_ollama_alive and is_local_srv:
			var lms_parsed: Variant = await _http_json_get(tree, origin + "/api/v0/models", _get_headers(prov), 3.0)
			if lms_parsed is Dictionary and (lms_parsed as Dictionary).get("data") is Array:
				for lms_var in ((lms_parsed as Dictionary)["data"] as Array):
					if lms_var is Dictionary:
						var lms_m: Dictionary = lms_var as Dictionary
						var lms_id: String = str(lms_m.get("id", ""))
						if _ollama_model_matches(lms_id, model_name):
							var lms_ctx: int = _extract_ctx_limit_from_dict(lms_m)
							if lms_ctx >= 1024:
								found_ctx = lms_ctx
								break
		# 1в) Если Ollama запущена на этом же ПК, а модель ещё не загружена в VRAM — проверяем OLLAMA_CONTEXT_LENGTH
		if found_ctx < 1024 and is_ollama_alive:
			var hl_env: String = host_s.strip_edges().to_lower()
			if hl_env == "localhost" or hl_env == "127.0.0.1" or hl_env == "::1":
				var env_ctx_s: String = OS.get_environment("OLLAMA_CONTEXT_LENGTH").strip_edges()
				if env_ctx_s.is_valid_int() and int(env_ctx_s) >= 1024:
					found_ctx = int(env_ctx_s)
		# 2) Если модель ещё не загружена в /api/ps — проверяем /api/show (сначала parameters num_ctx, затем model_info)
		if found_ctx < 1024 and (prov == "ollama" or is_ollama_alive):
			var url_show: String = origin + op + "/api/show"
			var req: HTTPRequest = HTTPRequest.new()
			req.timeout = 6.0
			tree.root.add_child(req)
			var body_json: String = JSON.stringify({"name": model_name, "model": model_name})
			var err: int = req.request(url_show, _get_headers(prov), HTTPClient.METHOD_POST, body_json)
			if err == OK:
				var res: Array = await req.request_completed
				req.queue_free()
				if int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200:
					var parsed: Variant = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
					if parsed is Dictionary:
						var d: Dictionary = parsed as Dictionary
						var params_str: String = str(d.get("parameters", ""))
						if params_str != "":
							var re_ctx: RegEx = RegEx.create_from_string("(?im)^\\s*num_ctx\\s+(\\d+)")
							var cm: RegExMatch = re_ctx.search(params_str)
							if cm != null:
								var nv: int = int(cm.get_string(1))
								if nv >= 1024:
									found_ctx = nv
						# Если в кэше уже сохранён меньший реальный лимит из /api/ps — не затираем его теоретическим максимумом весов!
						if found_ctx < 1024 and not _model_ctx_cache.has(_ctx_cache_key(base_url, model_name)) and d.get("model_info") is Dictionary:
							var mi: Dictionary = d["model_info"]
							for mk in mi.keys():
								var mks: String = str(mk).to_lower()
								if mks.ends_with(".context_length") or mks == "context_length":
									var mv: int = int(mi[mk])
									if mv >= 1024:
										found_ctx = mv
										break
			else:
				req.queue_free()
		if found_ctx >= 1024:
			record_model_context_limit(base_url, model_name, found_ctx, true)
			model_context_limit_updated.emit(found_ctx)
			return found_ctx
		if prov == "ollama" or is_ollama_alive:
			return cached_before

	if prov == "gemini":
		var clean_m: String = model_name.strip_edges()
		if clean_m.begins_with("models/"):
			clean_m = clean_m.substr(7)
		var gp: String = path_prefix.trim_suffix("/v1beta").trim_suffix("/v1")
		var g_url: String = origin + gp + "/v1beta/models/" + clean_m.uri_encode()
		if auth_token.strip_edges() != "":
			g_url += "?key=" + auth_token.strip_edges().uri_encode()
		var g_parsed: Variant = await _http_json_get(tree, g_url, _get_headers(prov), 6.0)
		if g_parsed is Dictionary:
			var g_ctx: int = _extract_ctx_limit_from_dict(g_parsed as Dictionary)
			if g_ctx >= 1024:
				record_model_context_limit(base_url, model_name, g_ctx, true)
				model_context_limit_updated.emit(g_ctx)
				return g_ctx
		return cached_before

	# OpenAI-compatible / OpenRouter / F5AI / vLLM / LM Studio: запрашиваем /models, если ещё нет в кэше
	if not _model_ctx_cache.has(_ctx_cache_key(base_url, model_name)):
		var m_url: String = origin + (path_prefix if path_prefix != "" else "/v1") + "/models"
		var m_parsed: Variant = await _http_json_get(tree, m_url, _get_headers(prov), 6.0)
		var m_arr: Array = []
		if m_parsed is Array:
			m_arr = m_parsed as Array
		elif m_parsed is Dictionary:
			var dm: Variant = (m_parsed as Dictionary).get("data", (m_parsed as Dictionary).get("models", []))
			if dm is Array:
				m_arr = dm as Array
		var target_low: String = model_name.strip_edges().to_lower()
		for item_var in m_arr:
			if item_var is Dictionary:
				var item: Dictionary = item_var as Dictionary
				var item_id: String = str(item.get("code", item.get("id", item.get("model", item.get("name", ""))))).strip_edges().to_lower()
				if item_id.begins_with("models/"):
					item_id = item_id.substr(7)
				if item_id == target_low or _ollama_model_matches(item_id, target_low):
					var m_ctx: int = _extract_ctx_limit_from_dict(item)
					if m_ctx >= 1024:
						record_model_context_limit(base_url, model_name, m_ctx, true)
						model_context_limit_updated.emit(m_ctx)
						return m_ctx
	return cached_before

static func estimate_tokens(text: String) -> int:
	var s: String = text.strip_edges()
	if s.is_empty():
		return 0
	var non_ascii: int = 0
	var total_len: int = s.length()
	for i in range(total_len):
		if s.unicode_at(i) > 127:
			non_ascii += 1
	var ascii_len: int = total_len - non_ascii
	var est: float = (float(non_ascii) / 2.6) + (float(ascii_len) / 3.9)
	return maxi(1, int(ceilf(est)))

static func estimate_messages_tokens(messages: Array) -> int:
	var total: int = 0
	for m in messages:
		if m is Dictionary:
			total += estimate_tokens(str((m as Dictionary).get("content", ""))) + 4
	return total

static func is_local_host(host: String) -> bool:
	var h: String = host.strip_edges().to_lower()
	if h.begins_with("[") and h.ends_with("]"):
		h = h.substr(1, h.length() - 2)
	return h == "localhost" or h == "::1" or h == "0.0.0.0" or h.begins_with("127.") or h.begins_with("192.168.") or h.begins_with("10.") or h.begins_with("172.") or h.ends_with(".local")

func get_effective_request_timeout(u: Dictionary = {}) -> float:
	if request_timeout_sec >= MIN_REQUEST_TIMEOUT_SEC:
		return clampf(request_timeout_sec, MIN_REQUEST_TIMEOUT_SEC, MAX_REQUEST_TIMEOUT_SEC)
	var parsed: Dictionary = u if not u.is_empty() else _parse_url(base_url)
	var h: String = str(parsed.get("host", ""))
	return DEFAULT_LOCAL_TIMEOUT_SEC if is_local_host(h) else DEFAULT_CLOUD_TIMEOUT_SEC

func detect_provider() -> String:
	var explicit: String = provider.strip_edges().to_lower()
	if explicit != "" and explicit != "auto":
		if explicit == "openai":
			return "openai-compatible"
		return explicit

	var host: String = base_url.to_lower()
	if "api.f5ai.ru" in host:
		return "f5ai"
	elif "api.anthropic.com" in host:
		return "anthropic"
	elif "generativelanguage.googleapis.com" in host:
		return "gemini"
	elif "openrouter.ai" in host:
		return "openai-compatible"
	elif "api.deepseek.com" in host:
		return "openai-compatible"
	elif "api.groq.com" in host:
		return "openai-compatible"
	elif "api.together.xyz" in host:
		return "openai-compatible"
	elif "api.mistral.ai" in host:
		return "openai-compatible"
	elif "api.openai.com" in host:
		return "openai"
	elif ":11434" in host or "ollama" in host:
		return "ollama"
	elif "localhost" in host or "127.0.0.1" in host or host.begins_with("http://192.168.") or host.begins_with("http://10.") or host.begins_with("http://172."):
		return "ollama"
	return "openai-compatible"

func _mask_endpoint(ep: String) -> String:
	var re_key: RegEx = RegEx.create_from_string("([?&]key=)[^&]+")
	if re_key != null:
		return re_key.sub(ep, "$1***", true)
	return ep

func _parse_url(url: String) -> Dictionary:
	var clean: String = url.strip_edges()
	var is_ssl: bool = clean.begins_with("https://")
	var without_proto: String = clean.replace("https://", "").replace("http://", "")
	var host_part: String = without_proto
	var path_prefix: String = ""
	var slash_pos: int = without_proto.find("/")
	if slash_pos != -1:
		host_part = without_proto.substr(0, slash_pos)
		path_prefix = without_proto.substr(slash_pos)
	path_prefix = path_prefix.rstrip("/")

	var host: String = host_part
	var port: int = 443 if is_ssl else 80
	if ":" in host_part:
		var p: PackedStringArray = host_part.split(":")
		host = p[0]
		port = int(p[1])
	elif not is_ssl and ("11434" in clean or host == "localhost"):
		port = 11434
	return {"is_ssl": is_ssl, "host": host, "port": port, "path_prefix": path_prefix}

func _get_tls_options(u: Dictionary) -> TLSOptions:
	if not bool(u.get("is_ssl", false)):
		return null
	var h: String = str(u.get("host", "")).to_lower()
	if h == "localhost" or h == "127.0.0.1" or h.begins_with("192.168.") or h.begins_with("10.") or h.begins_with("172.") or h.ends_with(".local"):
		return TLSOptions.client_unsafe()
	return TLSOptions.client()

func _get_headers(active_provider: String) -> PackedStringArray:
	var h: Array[String] = [
		"Content-Type: application/json",
		"Accept: application/json",
		"User-Agent: Mozilla/5.0 mwar-AI-Playground/0.5.9"
	]
	var tok: String = auth_token.strip_edges()
	if tok == "" and ("opencode.ai" in base_url.to_lower()):
		tok = "public"
	elif tok == "" and ("llm7.io" in base_url.to_lower()):
		tok = "unused"
	if tok != "":
		match active_provider:
			"anthropic":
				h.append("x-api-key: " + tok)
				h.append("anthropic-version: 2023-06-01")
			"gemini":
				pass
			"f5ai":
				h.append("X-Auth-Token: " + tok)
			_:
				h.append("Authorization: Bearer " + tok)
	return PackedStringArray(h)

static func build_current_datetime_context() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system(false)
	var tz: Dictionary = Time.get_time_zone_from_system()
	var bias_min: int = int(tz.get("bias", 0))
	var tz_name: String = str(tz.get("name", "")).strip_edges()
	var sign_ch: String = "+" if bias_min >= 0 else "-"
	var abs_min: int = absi(bias_min)
	var tz_h: int = int(abs_min / 60)
	var tz_m: int = abs_min % 60
	var utc_str: String = "UTC%s%02d:%02d" % [sign_ch, tz_h, tz_m]
	var weekdays: Array[String] = ["воскресенье", "понедельник", "вторник", "среда", "четверг", "пятница", "суббота"]
	var wd_idx: int = clampi(int(dt.get("weekday", 0)), 0, 6)
	var date_str: String = "%04d-%02d-%02d %02d:%02d:%02d" % [
		int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1)),
		int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))
	]
	var tz_label: String = ("%s (%s)" % [tz_name, utc_str]) if tz_name != "" else utc_str
	return "[Текущая дата и время пользователя: %s (%s), часовой пояс: %s. Опирайся на эту дату и время при любых вопросах о текущем времени, дате, расписании, событиях и сроках.]" % [date_str, weekdays[wd_idx], tz_label]

func _inject_current_datetime(msgs: Array) -> void:
	var dt_line: String = build_current_datetime_context()
	var re_prev: RegEx = RegEx.create_from_string("^\\[Текущая дата и время пользователя:[^\\n]*\\]\\n*")
	for m in msgs:
		if m is Dictionary and str(m.get("role", "")) == "system":
			var cur: String = str(m.get("content", ""))
			if re_prev != null:
				cur = re_prev.sub(cur, "", false).strip_edges(true, false)
			m["content"] = (dt_line + "\n\n" + cur) if cur != "" else dt_line
			return
	msgs.insert(0, {"role": "system", "content": dt_line})

func _ensure_has_user_message(msgs: Array, is_game: bool) -> void:
	for m in msgs:
		if m is Dictionary and str(m.get("role", "")) == "user" and str(m.get("content", "")).strip_edges() != "":
			return
	var fallback_prompt: String = "Выполни инструкцию выше и верни ответ строго в формате JSON." if is_game else "Продолжи."
	msgs.append({"role": "user", "content": fallback_prompt})

static func _messages_total_chars(msgs: Array) -> int:
	var total_c: int = 0
	var total_b: int = 0
	for m in msgs:
		if m is Dictionary:
			var s: String = str((m as Dictionary).get("content", ""))
			total_c += s.length() + 24
			total_b += s.to_utf8_buffer().size() + 24
	return maxi(total_c, int(ceilf(float(total_b) * 0.72)))

func _enforce_pollinations_char_limit(msgs: Array, max_total_chars: int = 11000) -> void:
	if _messages_total_chars(msgs) <= max_total_chars:
		return
	# 1) Сначала сжимаем слишком длинный системный промпт (например, схемы MCP/WebSearch при включённом поиске даже в режиме «Без контекста»)
	for i in range(msgs.size()):
		if msgs[i] is Dictionary and str(msgs[i].get("role", "")) == "system":
			var sc: String = str(msgs[i].get("content", ""))
			if sc.length() > 2800:
				msgs[i]["content"] = sc.substr(0, 1900) + "\n...\n" + sc.substr(sc.length() - 800)
	# 2) Удаляем самые старые промежуточные сообщения истории между первым system и последним user
	while msgs.size() > 2 and _messages_total_chars(msgs) > max_total_chars:
		var remove_idx: int = 1 if str(msgs[0].get("role", "")) == "system" else 0
		if remove_idx >= msgs.size() - 1:
			break
		msgs.remove_at(remove_idx)
	# 3) Если всё ещё больше лимита (очень длинное последнее сообщение пользователя), подрезаем его до безопасного бюджета
	if _messages_total_chars(msgs) > max_total_chars and msgs.size() > 0:
		var last_m: Dictionary = msgs[msgs.size() - 1]
		var lc: String = str(last_m.get("content", ""))
		if lc.length() > 4800:
			last_m["content"] = lc.substr(0, 3200) + "\n... [текст сокращён под лимит 16 000 символов бесплатного Pollinations API] ...\n" + lc.substr(lc.length() - 1200)

func _build_gemini_request(effective_msgs: Array, is_game: bool) -> Dictionary:
	var contents: Array = []
	var sys_parts: Array[String] = []
	for m in effective_msgs:
		if not (m is Dictionary):
			continue
		var role_str: String = str(m.get("role", "user"))
		var text_str: String = str(m.get("content", "")).strip_edges()
		if text_str == "":
			continue
		if role_str == "system":
			sys_parts.append(text_str)
		else:
			var g_role: String = "model" if role_str == "assistant" else "user"
			if contents.size() > 0 and str(contents[-1].get("role", "")) == g_role:
				var prev_parts: Array = contents[-1]["parts"]
				prev_parts[0]["text"] = str(prev_parts[0].get("text", "")) + "\n\n" + text_str
			else:
				contents.append({"role": g_role, "parts": [{"text": text_str}]})

	if contents.is_empty():
		var user_kick: String = "Выполни системную инструкцию и верни ответ строго в формате JSON." if is_game else "Привет."
		contents.append({"role": "user", "parts": [{"text": user_kick}]})
	elif str(contents[0].get("role", "")) == "model":
		contents.insert(0, {"role": "user", "parts": [{"text": "Начни."}]})

	var gen_cfg: Dictionary = {"temperature": 0.35 if is_game else 0.7}
	if is_game:
		gen_cfg["responseMimeType"] = "application/json"

	var payload: Dictionary = {
		"contents": contents,
		"generationConfig": gen_cfg
	}
	if not sys_parts.is_empty():
		payload["systemInstruction"] = {"parts": [{"text": "\n\n".join(sys_parts)}]}
	return payload

func _build_anthropic_request(effective_msgs: Array, is_game: bool) -> Dictionary:
	var sys_parts: Array[String] = []
	var anth_msgs: Array = []
	for m in effective_msgs:
		if not (m is Dictionary):
			continue
		var role_str: String = str(m.get("role", "user"))
		var text_str: String = str(m.get("content", "")).strip_edges()
		if text_str == "":
			continue
		if role_str == "system":
			sys_parts.append(text_str)
		else:
			var a_role: String = "assistant" if role_str == "assistant" else "user"
			if anth_msgs.size() > 0 and str(anth_msgs[-1].get("role", "")) == a_role:
				anth_msgs[-1]["content"] = str(anth_msgs[-1].get("content", "")) + "\n\n" + text_str
			else:
				anth_msgs.append({"role": a_role, "content": text_str})

	if anth_msgs.is_empty():
		var user_kick: String = "Выполни системную инструкцию и верни ответ строго в формате JSON." if is_game else "Продолжи."
		anth_msgs.append({"role": "user", "content": user_kick})
	elif str(anth_msgs[0].get("role", "")) == "assistant":
		anth_msgs.insert(0, {"role": "user", "content": "Начни."})

	var payload: Dictionary = {
		"model": model_name,
		"messages": anth_msgs,
		"max_tokens": 4096,
		"stream": true
	}
	if not sys_parts.is_empty():
		payload["system"] = "\n\n".join(sys_parts)
	return payload

func _extract_delta(json: Dictionary) -> Dictionary:
	var r_chunk: String = ""
	var c_chunk: String = ""
	if json.has("choices") and json["choices"] is Array and json["choices"].size() > 0:
		var ch0: Dictionary = json["choices"][0]
		var delta_obj: Dictionary = ch0.get("delta", ch0.get("message", {}))
		r_chunk = str(delta_obj.get("reasoning_content", delta_obj.get("reasoning", "")))
		var raw_c: Variant = delta_obj.get("content", "")
		c_chunk = str(raw_c) if raw_c != null else ""
	elif json.has("message"):
		var msg_obj: Variant = json["message"]
		if msg_obj is Dictionary:
			r_chunk = str(msg_obj.get("thinking", ""))
			c_chunk = str(msg_obj.get("content", ""))
		elif msg_obj is String:
			c_chunk = msg_obj
	elif json.has("response"):
		c_chunk = str(json["response"])
	elif json.has("candidates") and json["candidates"] is Array and json["candidates"].size() > 0:
		var cand0: Dictionary = json["candidates"][0]
		var content_obj: Dictionary = cand0.get("content", {})
		var parts: Array = content_obj.get("parts", [])
		for p in parts:
			if p is Dictionary:
				if bool(p.get("thought", false)):
					r_chunk += str(p.get("text", ""))
				else:
					c_chunk += str(p.get("text", ""))
	elif str(json.get("type", "")) == "content_block_delta":
		var d: Dictionary = json.get("delta", {})
		if str(d.get("type", "")) == "thinking_delta":
			r_chunk = str(d.get("thinking", ""))
		else:
			c_chunk = str(d.get("text", ""))
	return {"r": r_chunk, "c": c_chunk}

func _process_stream_chunk(json: Dictionary, req_fast_mode: bool, is_game: bool, state: Dictionary) -> void:
	state["stream_parsed_any"] = true
	var delta: Dictionary = _extract_delta(json)
	var r_chunk: String = str(delta.get("r", ""))
	var c_chunk: String = str(delta.get("c", ""))

	if r_chunk != "":
		state["is_in_reasoning_field"] = true
		state["thinking_tokens"] = int(state["thinking_tokens"]) + int(ceil(r_chunk.length() / 3.0))
		if not req_fast_mode:
			state["thinking_text"] = str(state["thinking_text"]) + r_chunk
			thinking_token_received.emit(r_chunk)

	if c_chunk != "":
		if bool(state["is_in_reasoning_field"]):
			state["is_in_reasoning_field"] = false
			if int(state["thinking_end_time"]) == 0:
				state["thinking_end_time"] = Time.get_ticks_msec()

		if int(state["content_start_time"]) == 0 and not bool(state["is_in_think_tag"]):
			state["content_start_time"] = Time.get_ticks_msec()

		if "<think>" in c_chunk:
			state["is_in_think_tag"] = true
			var parts: PackedStringArray = c_chunk.split("<think>", false, 1)
			c_chunk = parts[1] if parts.size() > 1 else ""

		if bool(state["is_in_think_tag"]):
			if "</think>" in c_chunk:
				var parts: PackedStringArray = c_chunk.split("</think>", false, 1)
				var th_part: String = parts[0]
				var post_part: String = parts[1] if parts.size() > 1 else ""

				state["thinking_tokens"] = int(state["thinking_tokens"]) + int(ceil(th_part.length() / 3.0))
				if not req_fast_mode:
					state["thinking_text"] = str(state["thinking_text"]) + th_part
					thinking_token_received.emit(th_part)

				state["is_in_think_tag"] = false
				if int(state["thinking_end_time"]) == 0:
					state["thinking_end_time"] = Time.get_ticks_msec()
				c_chunk = post_part
			else:
				state["thinking_tokens"] = int(state["thinking_tokens"]) + int(ceil(c_chunk.length() / 3.0))
				if not req_fast_mode:
					state["thinking_text"] = str(state["thinking_text"]) + c_chunk
					thinking_token_received.emit(c_chunk)
				c_chunk = ""

		if c_chunk != "":
			state["narrative_text"] = str(state["narrative_text"]) + c_chunk
			state["content_tokens"] = int(state["content_tokens"]) + int(ceil(c_chunk.length() / 3.0))
			if not is_game:
				token_received.emit(c_chunk)

	var usage: Variant = json.get("usage", {})
	if usage is Dictionary:
		var u_d: Dictionary = usage
		if u_d.has("prompt_tokens") and int(u_d["prompt_tokens"]) > 0:
			state["prompt_tokens"] = int(u_d["prompt_tokens"])
			state["usage_exact"] = true
		if u_d.has("input_tokens") and int(u_d["input_tokens"]) > 0:
			state["prompt_tokens"] = int(u_d["input_tokens"])
			state["usage_exact"] = true
		if u_d.has("completion_tokens") and int(u_d["completion_tokens"]) > 0:
			state["api_output_tokens"] = int(u_d["completion_tokens"])
			state["usage_exact"] = true
		if u_d.has("output_tokens") and int(u_d["output_tokens"]) > 0:
			state["api_output_tokens"] = int(u_d["output_tokens"])
			state["usage_exact"] = true
		var c_det: Variant = u_d.get("completion_tokens_details", {})
		if c_det is Dictionary and (c_det as Dictionary).has("reasoning_tokens"):
			state["api_thinking_tokens"] = int((c_det as Dictionary)["reasoning_tokens"])
		elif u_d.has("reasoning_tokens"):
			state["api_thinking_tokens"] = int(u_d["reasoning_tokens"])
	var msg_obj: Variant = json.get("message", {})
	if msg_obj is Dictionary:
		var m_usage: Variant = (msg_obj as Dictionary).get("usage", {})
		if m_usage is Dictionary:
			var mu_d: Dictionary = m_usage
			if mu_d.has("input_tokens") and int(mu_d["input_tokens"]) > 0:
				var in_t: int = int(mu_d["input_tokens"]) + int(mu_d.get("cache_read_input_tokens", 0)) + int(mu_d.get("cache_creation_input_tokens", 0))
				state["prompt_tokens"] = in_t
				state["usage_exact"] = true
			if mu_d.has("output_tokens") and int(mu_d["output_tokens"]) > 0:
				state["api_output_tokens"] = int(mu_d["output_tokens"])
				state["usage_exact"] = true
	var usage_meta: Variant = json.get("usageMetadata", {})
	if usage_meta is Dictionary:
		var um_d: Dictionary = usage_meta
		if um_d.has("promptTokenCount") and int(um_d["promptTokenCount"]) > 0:
			state["prompt_tokens"] = int(um_d["promptTokenCount"])
			state["usage_exact"] = true
		var cand_t: int = int(um_d.get("candidatesTokenCount", 0))
		var th_t: int = int(um_d.get("thoughtsTokenCount", 0))
		var tot_um: int = int(um_d.get("totalTokenCount", 0))
		var p_um: int = int(um_d.get("promptTokenCount", state["prompt_tokens"]))
		if th_t == 0 and tot_um > 0 and p_um > 0 and cand_t > 0 and tot_um > p_um + cand_t:
			th_t = tot_um - p_um - cand_t
		if cand_t > 0:
			state["api_content_tokens"] = cand_t
			state["usage_exact"] = true
		if th_t > 0:
			state["api_thinking_tokens"] = th_t
			state["usage_exact"] = true
		if cand_t + th_t > 0:
			state["api_output_tokens"] = cand_t + th_t
	if json.has("prompt_eval_count") and int(json["prompt_eval_count"]) > 0:
		state["prompt_tokens"] = int(json["prompt_eval_count"])
		state["usage_exact"] = true
	if json.has("eval_count") and int(json["eval_count"]) > 0:
		state["api_output_tokens"] = int(json["eval_count"])
		state["usage_exact"] = true

func send_chat(messages: Array, tree: SceneTree, is_game: bool = false, expect_json: bool = true) -> void:
	var req_fast_mode: bool = fast_mode
	var active_prov: String = detect_provider()
	var u: Dictionary = _parse_url(base_url)
	var client: HTTPClient = HTTPClient.new()
	var err: int = client.connect_to_host(str(u["host"]), int(u["port"]), _get_tls_options(u))
	if err != OK:
		stream_error.emit("Ошибка подключения к %s:%d (код %d)" % [str(u["host"]), int(u["port"]), err])
		client.close()
		return

	var conn_start: int = Time.get_ticks_msec()
	while client.get_status() == HTTPClient.STATUS_CONNECTING or client.get_status() == HTTPClient.STATUS_RESOLVING:
		client.poll()
		if (Time.get_ticks_msec() - conn_start) / 1000.0 > CONNECTION_TIMEOUT_SEC:
			stream_error.emit("Таймаут соединения с %s:%d" % [str(u["host"]), int(u["port"])])
			client.close()
			return
		await tree.process_frame

	if client.get_status() != HTTPClient.STATUS_CONNECTED:
		stream_error.emit("Сбой соединения с %s (Статус %d)" % [str(u["host"]), client.get_status()])
		client.close()
		return

	var endpoint: String = ""
	var payload_dict: Dictionary = {}
	var effective_msgs: Array = messages.duplicate(true)
	_inject_current_datetime(effective_msgs)
	var use_json_mode: bool = is_game and expect_json

	var host_l: String = str(u.get("host", "")).to_lower()
	var is_local_srv: bool = is_local_host(host_l)
	var is_zai_host: bool = ("z.ai" in host_l) or ("bigmodel.cn" in host_l)
	var is_pollinations_host: bool = ("pollinations.ai" in host_l)
	var is_opencode_host: bool = ("opencode.ai" in host_l)
	var is_llm7_host: bool = ("llm7.io" in host_l)
	var req_model_name: String = model_name.strip_edges().trim_prefix("opencode/") if is_opencode_host else model_name.strip_edges()
	if use_json_mode:
		var is_compact_qm: bool = is_local_srv or (is_pollinations_host and (auth_token.strip_edges() == "" or auth_token.strip_edges().to_lower() == "public"))
		QuestMasterPromptScript.enhance_game_messages(effective_msgs, is_compact_qm)
	if is_pollinations_host and (auth_token.strip_edges() == "" or auth_token.strip_edges().to_lower() == "public"):
		_enforce_pollinations_char_limit(effective_msgs, 11000)
	if req_fast_mode and (active_prov == "ollama" or (is_local_srv and active_prov != "gemini" and active_prov != "anthropic")):
		var sys_found: bool = false
		for m in effective_msgs:
			if m is Dictionary and str(m.get("role", "")) == "system":
				m["content"] = "/no_think\nRespond directly. Do not reason.\n" + str(m.get("content", ""))
				sys_found = true
				break
		if not sys_found:
			effective_msgs.insert(0, {"role": "system", "content": "/no_think\nRespond directly. Do not reason."})

	var path_prefix: String = str(u.get("path_prefix", ""))

	match active_prov:
		"ollama":
			_ensure_has_user_message(effective_msgs, use_json_mode)
			var ollama_path: String = path_prefix.trim_suffix("/v1")
			endpoint = ollama_path + "/api/chat"
			payload_dict = {
				"model": model_name,
				"messages": effective_msgs,
				"stream": true,
				"options": {"temperature": 0.35 if is_game else 0.7}
			}
			if use_json_mode:
				payload_dict["format"] = "json"
			if req_fast_mode:
				payload_dict["think"] = false
				payload_dict["options"]["think"] = false
		"f5ai":
			_ensure_has_user_message(effective_msgs, use_json_mode)
			endpoint = path_prefix + "/chat/completions"
			payload_dict = {
				"model": model_name,
				"messages": effective_msgs,
				"temperature": 0.4 if is_game else 0.7
			}
		"anthropic":
			endpoint = path_prefix.trim_suffix("/v1") + "/v1/messages"
			payload_dict = _build_anthropic_request(effective_msgs, use_json_mode)
		"gemini":
			var clean_model: String = model_name.strip_edges()
			if clean_model.begins_with("models/"):
				clean_model = clean_model.substr(7)
			endpoint = path_prefix.trim_suffix("/v1beta").trim_suffix("/v1") + "/v1beta/models/" + clean_model + ":streamGenerateContent?alt=sse"
			if auth_token.strip_edges() != "":
				endpoint += "&key=" + auth_token.strip_edges().uri_encode()
			payload_dict = _build_gemini_request(effective_msgs, use_json_mode)
		_:
			_ensure_has_user_message(effective_msgs, use_json_mode)
			endpoint = path_prefix + "/chat/completions"
			if not endpoint.begins_with("/"):
				endpoint = "/" + endpoint
			payload_dict = {
				"model": req_model_name,
				"messages": effective_msgs,
				"stream": true,
				"temperature": 0.4 if is_game else 0.7
			}
			if not is_zai_host and not is_pollinations_host:
				payload_dict["stream_options"] = {"include_usage": true}
			if req_fast_mode:
				if is_zai_host:
					payload_dict["thinking"] = {"type": "disabled"}
				elif is_local_srv:
					payload_dict["think"] = false

	err = client.request(HTTPClient.METHOD_POST, endpoint, _get_headers(active_prov), JSON.stringify(payload_dict))
	if err != OK:
		stream_error.emit("Ошибка запроса на %s (код %d)" % [_mask_endpoint(endpoint), err])
		client.close()
		return

	var req_timeout: float = get_effective_request_timeout(u)
	var start_time: int = Time.get_ticks_msec()
	var req_last_emit_ms: int = 0
	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		client.poll()
		var now_r: int = Time.get_ticks_msec()
		var elapsed: float = (now_r - start_time) / 1000.0
		if elapsed > req_timeout:
			stream_error.emit("Таймаут ответа сервера (%.0fs). Увеличьте таймаут в «🔌 Провайдеры» или настройках." % req_timeout)
			client.close()
			return
		if req_last_emit_ms == 0 or now_r - req_last_emit_ms >= 150:
			req_last_emit_ms = now_r
			var wait_text: String = "⏳ Ожидание ответа..." if not is_game else "⏳ Ожидание мастера..."
			stream_status_changed.emit(wait_text, elapsed, 0)
		await tree.process_frame

	var response_code: int = client.get_response_code()
	if response_code >= 400:
		var err_body: String = ""
		while client.get_status() == HTTPClient.STATUS_BODY:
			client.poll()
			var chunk: PackedByteArray = client.read_response_body_chunk()
			if chunk.size() > 0:
				err_body += chunk.get_string_from_utf8()
			await tree.process_frame
		client.close()
		var clean_err: String = err_body.strip_edges()
		if is_opencode_host and response_code == 429 and ("FreeUsageLimitError" in clean_err or "Free models work in OpenCode" in clean_err):
			clean_err += "\n💡 Подсказка: сервер OpenCode Zen ограничил анонимные запросы без персонального ключа. Переключитесь на Pollinations AI (🟢 openai-fast) или укажите бесплатный ключ с https://opencode.ai/auth в «🔌 Провайдеры»."
		elif is_pollinations_host and (response_code == 402 or response_code == 429) and ("FREE_LIMIT" in clean_err or "45 seconds" in clean_err):
			clean_err += "\n💡 Подсказка: бесплатный пул Pollinations AI без ключа разрешает 1 ответ в 45 секунд с одного IP. Подождите ~45 сек или добавьте бесплатный ключ БЕЗ карты (Groq / OpenRouter / Google Gemini) в «🔌 Провайдеры»."
		elif is_llm7_host and (response_code == 429 or response_code == 402):
			clean_err += "\n💡 Подсказка: анонимный пул LLM7 AI перегружен или требует пополнения баланса (https://dash.llm7.io/#/billing). Переключитесь на Pollinations AI (openai-fast, без ключа) или добавьте бесплатный ключ БЕЗ карты в Groq / OpenRouter / Google Gemini."
		stream_error.emit("HTTP %d от %s: %s" % [response_code, _mask_endpoint(endpoint), clean_err])
		return

	_last_partial_narrative = ""
	_last_partial_thinking = ""
	_stream_partial_emitted = false
	var state: Dictionary = {
		"thinking_tokens": 0, "content_tokens": 0, "prompt_tokens": 0,
		"api_output_tokens": 0, "api_content_tokens": 0, "api_thinking_tokens": 0, "usage_exact": false,
		"thinking_end_time": 0, "content_start_time": 0,
		"stream_parsed_any": false, "is_in_think_tag": false, "is_in_reasoning_field": false,
		"narrative_text": "", "thinking_text": ""
	}
	var raw_stream: String = ""
	var buffer: String = ""
	var utf8_carry: PackedByteArray = PackedByteArray()
	var last_chunk_time: int = Time.get_ticks_msec()
	var last_status_emit_ms: int = 0
	var last_status_key: String = ""

	while client.get_status() == HTTPClient.STATUS_BODY:
		var frame_start_ms: int = Time.get_ticks_msec()
		var reads_this_frame: int = 0
		while client.get_status() == HTTPClient.STATUS_BODY and reads_this_frame < 4:
			client.poll()
			var chunk: PackedByteArray = client.read_response_body_chunk()
			reads_this_frame += 1
			if chunk.size() <= 0:
				break
			last_chunk_time = Time.get_ticks_msec()
			var dec: Dictionary = _decode_utf8_stream_chunk(chunk, utf8_carry)
			utf8_carry = dec["carry"] as PackedByteArray
			var chunk_str: String = str(dec["text"])
			if chunk_str != "":
				if not bool(state["stream_parsed_any"]) and raw_stream.length() < 65536:
					raw_stream += chunk_str
				buffer += chunk_str

				var lines: PackedStringArray = buffer.split("\n")
				buffer = lines[-1]

				for i in range(lines.size() - 1):
					var line: String = lines[i].strip_edges()
					if line == "" or line == "data: [DONE]" or line == "[DONE]":
						continue

					var raw_json: String = ""
					if line.begins_with("data:"):
						raw_json = line.substr(5).strip_edges()
					elif line.begins_with("{") and line.ends_with("}"):
						raw_json = line

					if raw_json == "" or raw_json == "[DONE]":
						continue

					var json: Variant = JSON.parse_string(raw_json)
					if json is Dictionary:
						_process_stream_chunk(json as Dictionary, req_fast_mode, is_game, state)
			if Time.get_ticks_msec() - frame_start_ms >= 4:
				break

		var now_ms: int = Time.get_ticks_msec()
		var elapsed: float = (now_ms - start_time) / 1000.0
		var total_cur: int = int(state["thinking_tokens"]) + int(state["content_tokens"])
		var is_thinking_now: bool = bool(state["is_in_reasoning_field"]) or bool(state["is_in_think_tag"])

		var st_txt: String = ""
		var st_tok: int = total_cur
		if total_cur == 0:
			st_txt = "⏳ Ожидание ответа..." if not is_game else "⏳ Просчёт ситуации мастером..."
			st_tok = 0
		elif is_thinking_now and not req_fast_mode:
			st_txt = "💭 Размышление..." if not is_game else "💭 Мастер обдумывает ход..."
			st_tok = int(state["thinking_tokens"])
		else:
			st_txt = "✍️ Печатает..." if not is_game else "✍️ Формирование сцены..."

		if st_txt != last_status_key or now_ms - last_status_emit_ms >= 150:
			last_status_key = st_txt
			last_status_emit_ms = now_ms
			stream_status_changed.emit(st_txt, elapsed, st_tok)

		if (now_ms - last_chunk_time) / 1000.0 > req_timeout:
			client.close()
			_emit_partial_and_error(state, req_fast_mode, is_game, start_time, effective_msgs, "Таймаут ожидания потока данных (%.0fs). Увеличьте таймаут в «🔌 Провайдеры» или настройках." % req_timeout)
			return
		await tree.process_frame

	if utf8_carry.size() > 0:
		var tail_str: String = utf8_carry.get_string_from_utf8()
		if not bool(state["stream_parsed_any"]) and raw_stream.length() < 65536:
			raw_stream += tail_str
		buffer += tail_str
		utf8_carry = PackedByteArray()

	var end_status: int = client.get_status()
	client.close()
	if (end_status == HTTPClient.STATUS_CONNECTION_ERROR or end_status == HTTPClient.STATUS_TLS_HANDSHAKE_ERROR or end_status == HTTPClient.STATUS_CANT_CONNECT) and (str(state["narrative_text"]).strip_edges() != "" or str(state["thinking_text"]).strip_edges() != ""):
		_emit_partial_and_error(state, req_fast_mode, is_game, start_time, effective_msgs, "Соединение с сервером прервано до завершения ответа (статус %d)." % end_status)
		return

	if buffer.strip_edges() != "":
		var line: String = buffer.strip_edges()
		var raw_json: String = ""
		if line.begins_with("data:"):
			raw_json = line.substr(5).strip_edges()
		elif line.begins_with("{") and line.ends_with("}"):
			raw_json = line

		if raw_json != "" and raw_json != "[DONE]":
			var json: Variant = JSON.parse_string(raw_json)
			if json is Dictionary:
				_process_stream_chunk(json as Dictionary, req_fast_mode, is_game, state)

	if not bool(state["stream_parsed_any"]) and raw_stream.strip_edges() != "":
		var trimmed: String = raw_stream.strip_edges()
		var parsed_fb: Variant = JSON.parse_string(trimmed)
		if parsed_fb is Dictionary:
			var json_fb: Dictionary = parsed_fb
			if json_fb.has("error"):
				stream_error.emit("Ошибка API: " + str(json_fb["error"]))
				return
			var extracted: String = str(_extract_delta(json_fb).get("c", ""))
			if extracted == "" and json_fb.has("choices") and json_fb["choices"] is Array and json_fb["choices"].size() > 0:
				extracted = str(json_fb["choices"][0].get("message", {}).get("content", ""))
			if extracted != "":
				state["narrative_text"] = extracted
				state["content_tokens"] = int(ceil(extracted.length() / 3.0))
				if not is_game:
					token_received.emit(extracted)
			var usage_fb: Variant = json_fb.get("usage", {})
			if usage_fb is Dictionary:
				var ufb: Dictionary = usage_fb
				if ufb.has("prompt_tokens"):
					state["prompt_tokens"] = int(ufb["prompt_tokens"])
					state["usage_exact"] = true
				if ufb.has("completion_tokens"):
					state["api_output_tokens"] = int(ufb["completion_tokens"])
					state["usage_exact"] = true
				var cd_fb: Variant = ufb.get("completion_tokens_details", {})
				if cd_fb is Dictionary and (cd_fb as Dictionary).has("reasoning_tokens"):
					state["api_thinking_tokens"] = int((cd_fb as Dictionary)["reasoning_tokens"])
		elif parsed_fb is Array:
			for item in parsed_fb:
				if item is Dictionary:
					_process_stream_chunk(item as Dictionary, req_fast_mode, is_game, state)

	var end_time: int = Time.get_ticks_msec()
	var total_sec: float = (end_time - start_time) / 1000.0

	var narrative_str: String = str(state["narrative_text"])
	var thinking_str: String = str(state["thinking_text"])
	var extracted_think: String = LLMJsonParser.extract_think_tag(narrative_str)
	if extracted_think != "":
		if not req_fast_mode and thinking_str == "":
			thinking_str = extracted_think
		narrative_str = LLMJsonParser.strip_think_tag(narrative_str)

	var est_think_tok: int = int(state["thinking_tokens"])
	var est_cont_tok: int = int(state["content_tokens"])
	if est_cont_tok == 0 and narrative_str.strip_edges() != "":
		est_cont_tok = estimate_tokens(narrative_str)
	if est_think_tok == 0 and thinking_str.strip_edges() != "":
		est_think_tok = estimate_tokens(thinking_str)

	var api_out_tok: int = int(state["api_output_tokens"])
	var api_cont_tok: int = int(state["api_content_tokens"])
	var api_th_tok: int = int(state["api_thinking_tokens"])

	var final_think_tok: int = est_think_tok
	var final_cont_tok: int = est_cont_tok
	var final_total_tok: int = est_think_tok + est_cont_tok

	if api_out_tok > 0:
		final_total_tok = api_out_tok
		if api_th_tok > 0:
			final_think_tok = api_th_tok
			final_cont_tok = api_cont_tok if api_cont_tok > 0 else maxi(0, api_out_tok - api_th_tok)
		elif est_think_tok > 0 and est_think_tok < api_out_tok:
			final_think_tok = est_think_tok
			final_cont_tok = api_out_tok - est_think_tok
		else:
			final_think_tok = 0
			final_cont_tok = api_out_tok
	else:
		final_total_tok = final_think_tok + final_cont_tok

	if req_fast_mode:
		thinking_str = ""
		# Если API реально потратил скрытые токены размышлений — сохраняем их в total_tokens, чтобы счётчик был 100% честным
		if api_out_tok <= 0:
			final_think_tok = 0
			final_total_tok = final_cont_tok

	if int(state["prompt_tokens"]) == 0:
		state["prompt_tokens"] = estimate_messages_tokens(effective_msgs)

	var thinking_sec: float = 0.0
	var content_sec: float = total_sec
	if final_think_tok > 0:
		var th_end: int = int(state["thinking_end_time"])
		if th_end == 0:
			th_end = int(state["content_start_time"]) if int(state["content_start_time"]) > 0 else end_time
		thinking_sec = (th_end - start_time) / 1000.0
		content_sec = max(0.0, total_sec - thinking_sec)

	var stats_dict: Dictionary = {
		"content_tokens": final_cont_tok, "content_time": content_sec,
		"thinking_tokens": final_think_tok, "thinking_time": thinking_sec,
		"total_tokens": final_total_tok, "total_time": total_sec,
		"prompt_tokens": int(state["prompt_tokens"]),
		"usage_exact": bool(state["usage_exact"])
	}
	_last_partial_narrative = narrative_str.strip_edges()
	_last_partial_thinking = thinking_str
	if not is_game and _last_partial_narrative == "" and _last_partial_thinking.strip_edges() == "":
		stream_error.emit("Сервер закрыл поток, не вернув текста ответа.")
		return
	stream_finished.emit(narrative_str.strip_edges(), thinking_str, stats_dict)

static func _decode_utf8_stream_chunk(chunk: PackedByteArray, carry: PackedByteArray) -> Dictionary:
	var combined: PackedByteArray = carry.duplicate() if carry.size() > 0 else PackedByteArray()
	if chunk.size() > 0:
		combined.append_array(chunk)
	var total: int = combined.size()
	if total == 0:
		return {"text": "", "carry": PackedByteArray()}
	var cut: int = total
	var back_limit: int = mini(3, total)
	for back in range(1, back_limit + 1):
		var idx: int = total - back
		var b: int = combined[idx]
		if (b & 0x80) == 0:
			break
		if (b & 0xC0) == 0xC0:
			var expected_len: int = 2
			if (b & 0xF8) == 0xF0:
				expected_len = 4
			elif (b & 0xF0) == 0xE0:
				expected_len = 3
			elif (b & 0xE0) == 0xC0:
				expected_len = 2
			else:
				break
			if back < expected_len:
				cut = idx
			break
	if cut == total:
		return {"text": combined.get_string_from_utf8(), "carry": PackedByteArray()}
	var ready_bytes: PackedByteArray = combined.slice(0, cut)
	var rem_bytes: PackedByteArray = combined.slice(cut, total)
	return {"text": ready_bytes.get_string_from_utf8() if ready_bytes.size() > 0 else "", "carry": rem_bytes}

func _emit_partial_and_error(state: Dictionary, req_fast_mode: bool, is_game: bool, start_time: int, effective_msgs: Array, err_msg: String) -> void:
	var part_n: String = LLMJsonParser.strip_think_tag(str(state.get("narrative_text", ""))).strip_edges()
	var part_t: String = str(state.get("thinking_text", "")).strip_edges()
	if part_t == "" and not req_fast_mode:
		part_t = LLMJsonParser.extract_think_tag(str(state.get("narrative_text", ""))).strip_edges()
	_last_partial_narrative = part_n
	_last_partial_thinking = part_t
	if not is_game and (part_n != "" or part_t != ""):
		_stream_partial_emitted = true
		var elapsed_s: float = maxf(0.1, float(Time.get_ticks_msec() - start_time) / 1000.0)
		var c_tok: int = maxi(int(state.get("content_tokens", 0)), estimate_tokens(part_n) if part_n != "" else 0)
		var t_tok: int = maxi(int(state.get("thinking_tokens", 0)), estimate_tokens(part_t) if part_t != "" else 0)
		var p_tok: int = int(state.get("prompt_tokens", 0))
		if p_tok <= 0:
			p_tok = estimate_messages_tokens(effective_msgs)
		var st_d: Dictionary = {
			"content_tokens": c_tok, "content_time": elapsed_s,
			"thinking_tokens": t_tok, "thinking_time": 0.0,
			"total_tokens": c_tok + t_tok, "total_time": elapsed_s,
			"prompt_tokens": p_tok, "usage_exact": false,
			"interrupted": true
		}
		var final_n: String = part_n if part_n != "" else "*(Поток прерван на этапе размышлений)*"
		final_n += "\n\n⚠️ *[Ответ прерван: %s]*" % err_msg
		stream_finished.emit(final_n, part_t, st_d)
		return
	stream_error.emit(err_msg)

func send_chat_background_stream(messages: Array, tree: SceneTree, on_progress: Callable, expect_json: bool = true) -> Dictionary:
	var req_fast_mode: bool = fast_mode
	var active_prov: String = detect_provider()
	var u: Dictionary = _parse_url(base_url)
	var client: HTTPClient = HTTPClient.new()
	var err: int = client.connect_to_host(str(u["host"]), int(u["port"]), _get_tls_options(u))
	if err != OK:
		client.close()
		return {"error": "Connection error"}

	var conn_start: int = Time.get_ticks_msec()
	while client.get_status() == HTTPClient.STATUS_CONNECTING or client.get_status() == HTTPClient.STATUS_RESOLVING:
		client.poll()
		if (Time.get_ticks_msec() - conn_start) / 1000.0 > CONNECTION_TIMEOUT_SEC:
			client.close()
			return {"error": "Connect timeout"}
		await tree.process_frame

	if client.get_status() != HTTPClient.STATUS_CONNECTED:
		client.close()
		return {"error": "Connect failed"}

	var effective_msgs: Array = messages.duplicate(true)
	_inject_current_datetime(effective_msgs)
	var host_l: String = str(u.get("host", "")).to_lower()
	var is_local_srv: bool = is_local_host(host_l)
	var is_zai_host: bool = ("z.ai" in host_l) or ("bigmodel.cn" in host_l)
	if req_fast_mode and (active_prov == "ollama" or (is_local_srv and active_prov != "gemini" and active_prov != "anthropic")):
		var sys_found: bool = false
		for m in effective_msgs:
			if m is Dictionary and str(m.get("role", "")) == "system":
				m["content"] = "/no_think\nRespond directly. Do not reason.\n" + str(m.get("content", ""))
				sys_found = true
				break
		if not sys_found:
			effective_msgs.insert(0, {"role": "system", "content": "/no_think\nRespond directly. Do not reason."})

	var path_prefix: String = str(u.get("path_prefix", ""))
	var endpoint: String = path_prefix + "/chat/completions"
	var payload: Dictionary = {}

	match active_prov:
		"gemini":
			var clean_model: String = model_name.strip_edges()
			if clean_model.begins_with("models/"):
				clean_model = clean_model.substr(7)
			endpoint = path_prefix.trim_suffix("/v1beta").trim_suffix("/v1") + "/v1beta/models/" + clean_model + ":streamGenerateContent?alt=sse"
			if auth_token.strip_edges() != "":
				endpoint += "&key=" + auth_token.strip_edges().uri_encode()
			payload = _build_gemini_request(effective_msgs, expect_json)
		"anthropic":
			endpoint = path_prefix.trim_suffix("/v1") + "/v1/messages"
			payload = _build_anthropic_request(effective_msgs, expect_json)
		"ollama":
			_ensure_has_user_message(effective_msgs, expect_json)
			var ollama_path: String = path_prefix.trim_suffix("/v1")
			endpoint = ollama_path + "/api/chat"
			payload = {
				"model": model_name,
				"messages": effective_msgs,
				"stream": true,
				"options": {"temperature": 0.4}
			}
			if expect_json:
				payload["format"] = "json"
			if req_fast_mode:
				payload["think"] = false
				payload["options"]["think"] = false
		"f5ai":
			_ensure_has_user_message(effective_msgs, expect_json)
			endpoint = path_prefix + "/chat/completions"
			payload = {
				"model": model_name,
				"messages": effective_msgs,
				"temperature": 0.5
			}
		_:
			_ensure_has_user_message(effective_msgs, expect_json)
			endpoint = path_prefix + "/chat/completions"
			if not endpoint.begins_with("/"):
				endpoint = "/" + endpoint
			var bg_model: String = model_name.strip_edges().trim_prefix("opencode/") if ("opencode.ai" in host_l) else model_name.strip_edges()
			payload = {
				"model": bg_model,
				"messages": effective_msgs,
				"temperature": 0.5,
				"stream": true
			}
			if req_fast_mode:
				if is_zai_host:
					payload["thinking"] = {"type": "disabled"}
				elif is_local_srv:
					payload["think"] = false

	err = client.request(HTTPClient.METHOD_POST, endpoint, _get_headers(active_prov), JSON.stringify(payload))
	if err != OK:
		client.close()
		return {"error": "Request failed on %s" % _mask_endpoint(endpoint)}

	var req_timeout: float = get_effective_request_timeout(u)
	var start_time: int = Time.get_ticks_msec()
	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		client.poll()
		var elapsed: float = (Time.get_ticks_msec() - start_time) / 1000.0
		if elapsed > req_timeout:
			client.close()
			return {"error": "Таймаут ответа сервера (%.0fs)" % req_timeout}
		on_progress.call(elapsed, 0)
		await tree.process_frame

	var response_code: int = client.get_response_code()
	if response_code >= 400:
		var err_body: String = ""
		while client.get_status() == HTTPClient.STATUS_BODY:
			client.poll()
			var err_chunk: PackedByteArray = client.read_response_body_chunk()
			if err_chunk.size() > 0:
				err_body += err_chunk.get_string_from_utf8()
			await tree.process_frame
		client.close()
		return {"error": "HTTP %d от %s: %s" % [response_code, _mask_endpoint(endpoint), err_body.strip_edges()]}

	var full_text: String = ""
	var tokens: int = 0
	var buffer: String = ""
	var last_chunk_time: int = Time.get_ticks_msec()

	while client.get_status() == HTTPClient.STATUS_BODY:
		client.poll()
		var chunk: PackedByteArray = client.read_response_body_chunk()
		if chunk.size() > 0:
			last_chunk_time = Time.get_ticks_msec()
			var s: String = chunk.get_string_from_utf8()
			buffer += s
			var lines: PackedStringArray = buffer.split("\n")
			buffer = lines[-1]
			for i in range(lines.size() - 1):
				var line: String = lines[i].strip_edges()
				if line == "" or line == "data: [DONE]" or line == "[DONE]":
					continue
				var raw_json: String = ""
				if line.begins_with("data:"):
					raw_json = line.substr(5).strip_edges()
				elif line.begins_with("{") and line.ends_with("}"):
					raw_json = line
				if raw_json == "" or raw_json == "[DONE]":
					continue

				var json: Variant = JSON.parse_string(raw_json)
				if json is Dictionary:
					var delta_txt: String = str(_extract_delta(json as Dictionary).get("c", ""))
					if delta_txt != "":
						full_text += delta_txt
						tokens += int(ceil(delta_txt.length() / 3.0))

		var elapsed: float = (Time.get_ticks_msec() - start_time) / 1000.0
		if (Time.get_ticks_msec() - last_chunk_time) / 1000.0 > req_timeout:
			client.close()
			return {"error": "Таймаут потока данных (%.0fs)" % req_timeout}
		on_progress.call(elapsed, tokens)
		await tree.process_frame

	client.close()

	if full_text == "" and buffer.strip_edges() != "":
		var trimmed: String = buffer.strip_edges()
		if trimmed.begins_with("{") and trimmed.ends_with("}"):
			var json_tail: Variant = JSON.parse_string(trimmed)
			if json_tail is Dictionary:
				var jt: Dictionary = json_tail
				full_text = str(_extract_delta(jt).get("c", ""))
				if full_text == "" and jt.has("choices") and jt["choices"] is Array and jt["choices"].size() > 0:
					full_text = str(jt["choices"][0].get("message", {}).get("content", ""))
				tokens = int(ceil(full_text.length() / 3.0))

	full_text = LLMJsonParser.strip_think_tag(full_text)
	return {"content": full_text, "tokens": tokens}

func fetch_models(tree: SceneTree) -> Dictionary:
	var active_prov: String = detect_provider()
	var u: Dictionary = _parse_url(base_url)
	var client: HTTPClient = HTTPClient.new()
	var err: int = client.connect_to_host(str(u["host"]), int(u["port"]), _get_tls_options(u))
	if err != OK:
		client.close()
		return {"error": "Не удалось подключиться к %s:%d (код %d)" % [str(u["host"]), int(u["port"]), err]}

	var conn_start: int = Time.get_ticks_msec()
	while client.get_status() == HTTPClient.STATUS_CONNECTING or client.get_status() == HTTPClient.STATUS_RESOLVING:
		client.poll()
		if (Time.get_ticks_msec() - conn_start) / 1000.0 > CONNECTION_TIMEOUT_SEC:
			client.close()
			return {"error": "Таймаут подключения к %s" % str(u["host"])}
		await tree.process_frame

	if client.get_status() != HTTPClient.STATUS_CONNECTED:
		client.close()
		return {"error": "Ошибка TCP/SSL соединения с %s" % str(u["host"])}

	var path_prefix: String = str(u.get("path_prefix", ""))
	var endpoints_to_try: Array[String] = []
	match active_prov:
		"ollama":
			var op: String = path_prefix.trim_suffix("/v1")
			endpoints_to_try.append(op + "/api/tags")
			endpoints_to_try.append(path_prefix + "/models")
		"f5ai":
			endpoints_to_try.append(path_prefix + "/models?type=llm")
			endpoints_to_try.append(path_prefix + "/models")
		"gemini":
			var ep: String = path_prefix.trim_suffix("/v1beta").trim_suffix("/v1") + "/v1beta/models"
			if auth_token.strip_edges() != "":
				ep += "?key=" + auth_token.strip_edges().uri_encode()
			endpoints_to_try.append(ep)
		"anthropic":
			endpoints_to_try.append(path_prefix.trim_suffix("/v1") + "/v1/models?limit=1000")
		_:
			endpoints_to_try.append(path_prefix + "/models")
			endpoints_to_try.append(path_prefix + "/v1/models")
			endpoints_to_try.append("/v1/models")
			endpoints_to_try.append("/models")

	var response_body: String = ""
	var response_code: int = 0
	for ep in endpoints_to_try:
		err = client.request(HTTPClient.METHOD_GET, ep, _get_headers(active_prov))
		if err != OK:
			continue
		var models_timeout: float = clampf(get_effective_request_timeout(u), CONNECTION_TIMEOUT_SEC, 60.0)
		var req_start: int = Time.get_ticks_msec()
		while client.get_status() == HTTPClient.STATUS_REQUESTING:
			client.poll()
			if (Time.get_ticks_msec() - req_start) / 1000.0 > models_timeout:
				client.close()
				return {"error": "Таймаут ответа от %s (%.0fs)" % [str(u["host"]), models_timeout]}
			await tree.process_frame
		response_code = client.get_response_code()
		response_body = ""
		while client.get_status() == HTTPClient.STATUS_BODY:
			client.poll()
			var chunk: PackedByteArray = client.read_response_body_chunk()
			if chunk.size() > 0:
				response_body += chunk.get_string_from_utf8()
			await tree.process_frame
		if response_code == 200:
			break

	client.close()

	if response_code >= 400:
		return {"error": "HTTP %d от %s: %s" % [response_code, str(u["host"]), response_body.strip_edges()]}

	var json: Variant = JSON.parse_string(response_body)
	var raw_models: Array = []
	if json is Array:
		raw_models = json
	elif json is Dictionary:
		var jm: Variant = json.get("data", json.get("models", []))
		if jm is Array:
			raw_models = jm

	var list: Array[String] = []
	var ctx_updated: bool = false
	for m in raw_models:
		if m is Dictionary:
			var m_dict: Dictionary = m as Dictionary
			var m_id: String = str(m_dict.get("code", m_dict.get("id", m_dict.get("model", m_dict.get("name", "")))))
			if m_id.begins_with("models/"):
				m_id = m_id.substr(7)
			if m_id != "":
				var ctx_lim: int = _extract_ctx_limit_from_dict(m_dict)
				if ctx_lim >= 1024:
					record_model_context_limit(base_url, m_id, ctx_lim, false)
					ctx_updated = true
				if not list.has(m_id):
					list.append(m_id)
		elif m is String:
			var s_id: String = str(m)
			if s_id != "" and not list.has(s_id):
				list.append(s_id)
	if ctx_updated:
		_save_ctx_cache()

	if list.size() == 0:
		return {"error": "Список моделей пуст"}
	return {"models": list}

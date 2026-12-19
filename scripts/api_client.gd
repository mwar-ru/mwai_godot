class_name ApiClient
extends RefCounted

const QuestMasterPromptScript = preload("res://scripts/quest/quest_master_prompt.gd")

var base_url: String = "http://localhost:11434/v1"
var provider: String = "auto"
var auth_type: String = "auto"
var auth_token: String = ""
var model_name: String = "qwen2.5:latest"
var fast_mode: bool = true
var reasoning_effort: String = "" # "" = model default | "none" | "minimal" | "low" | "medium" | "high" | "xhigh"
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
signal stream_canceled(partial_narrative: String, partial_thinking: String, stats: Dictionary)
signal model_context_limit_updated(limit_tokens: int)
signal model_reasoning_capability_updated(capability: String, reason: String)
signal reasoning_efforts_discovered(supported_efforts: Array, suggested_effort: String, bad_effort: String)
signal context_overflow_detected(prompt_tokens: int, ctx_limit: int, raw_err: String)
static var _prompt_token_scale: float = 1.0

const MODEL_CTX_CACHE_PATH: String = "user://model_ctx_cache.json"
const REASONING_CACHE_PATH: String = "user://model_reasoning_cache.json"
const REASONING_HYBRID: String = "hybrid"
const REASONING_ONLY: String = "thinking_only"
const REASONING_NONE: String = "no_thinking_only"
const DEFAULT_CONTEXT_WINDOW: int = 128000
var _model_ctx_cache: Dictionary = {}
var _ctx_cache_loaded: bool = false
var _model_reasoning_cache: Dictionary = {}
var _reasoning_cache_loaded: bool = false
var _no_think_streak: Dictionary = {}
var _last_partial_narrative: String = ""
var _last_partial_thinking: String = ""
var _stream_partial_emitted: bool = false
var _cancel_requested: bool = false
var _has_active_request: bool = false
var _active_stream_client: HTTPClient = null

func is_stream_active() -> bool:
	return _has_active_request or _active_stream_client != null

func cancel_active_stream() -> void:
	_cancel_requested = true
	if _active_stream_client != null:
		_active_stream_client.close()
		_active_stream_client = null

func _init() -> void:
	_load_ctx_cache()
	_load_reasoning_cache()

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
func _load_reasoning_cache() -> void:
	if _reasoning_cache_loaded:
		return
	_reasoning_cache_loaded = true
	if not FileAccess.file_exists(REASONING_CACHE_PATH):
		return
	var f: FileAccess = FileAccess.open(REASONING_CACHE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		_model_reasoning_cache = parsed as Dictionary

func _save_reasoning_cache() -> void:
	var f: FileAccess = FileAccess.open(REASONING_CACHE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_model_reasoning_cache))
		f.close()

func reload_caches() -> void:
	_ctx_cache_loaded = false
	_reasoning_cache_loaded = false
	_model_ctx_cache.clear()
	_model_reasoning_cache.clear()
	_load_ctx_cache()
	_load_reasoning_cache()

func clear_reasoning_cache_for_url(p_url: String) -> void:
	_load_reasoning_cache()
	var u_prefix: String = p_url.strip_edges().to_lower().trim_suffix("/") + "|"
	if u_prefix == "|":
		return
	var rm_keys: Array[String] = []
	for k in _model_reasoning_cache.keys():
		if str(k).begins_with(u_prefix):
			rm_keys.append(str(k))
	for rk in rm_keys:
		_model_reasoning_cache.erase(rk)
	var streak_rm: Array[String] = []
	for sk in _no_think_streak.keys():
		if str(sk).begins_with(u_prefix):
			streak_rm.append(str(sk))
	for srk in streak_rm:
		_no_think_streak.erase(srk)
	_save_reasoning_cache()

func clear_ctx_cache_for_url(p_url: String) -> void:
	_load_ctx_cache()
	var u_prefix: String = p_url.strip_edges().to_lower().trim_suffix("/") + "|"
	if u_prefix == "|":
		return
	var rm_keys: Array[String] = []
	for k in _model_ctx_cache.keys():
		if str(k).begins_with(u_prefix):
			rm_keys.append(str(k))
	for rk in rm_keys:
		_model_ctx_cache.erase(rk)
	_save_ctx_cache()

func clear_provider_caches(p_url: String) -> void:
	clear_reasoning_cache_for_url(p_url)
	clear_ctx_cache_for_url(p_url)

# RFC 8259 safe JSON serializer: Godot JSON.stringify leaves raw ASCII control chars (e.g. U+001B ESC from ANSI CI logs)
# unescaped inside JSON strings, causing strict servers like llama.cpp (nlohmann::json) to reject requests with HTTP 400.
static func safe_json_stringify(val: Variant) -> String:
	var raw_s: String = JSON.stringify(val)
	var n: int = raw_s.length()
	var has_ctrl: bool = false
	for i in range(n):
		if raw_s.unicode_at(i) < 32:
			has_ctrl = true
			break
	if not has_ctrl:
		return raw_s
	var out_parts: PackedStringArray = PackedStringArray()
	var chunk_start: int = 0
	for i in range(n):
		var cp: int = raw_s.unicode_at(i)
		if cp < 32:
			if i > chunk_start:
				out_parts.append(raw_s.substr(chunk_start, i - chunk_start))
			out_parts.append("\\u%04x" % cp)
			chunk_start = i + 1
	if chunk_start < n:
		out_parts.append(raw_s.substr(chunk_start))
	return "".join(out_parts)

static func _reasoning_source_priority(src: String) -> int:
	match src:
		"manual": return 6
		"metadata": return 5
		"props": return 3
		"runtime": return 2
		"heuristic": return 1
		_: return 0

static func infer_reasoning_from_model_info(p_model: String, meta_dict: Dictionary = {}) -> Dictionary:
	var m_low: String = p_model.strip_edges().to_lower()
	var aliases: Array[String] = []
	if meta_dict.has("meta") and meta_dict["meta"] is Dictionary:
		var meta_obj: Dictionary = meta_dict["meta"] as Dictionary
		if meta_obj.has("llamaswap") and meta_obj["llamaswap"] is Dictionary:
			var ls_obj: Dictionary = meta_obj["llamaswap"] as Dictionary
			var al_v: Variant = ls_obj.get("aliases", [])
			if al_v is Array:
				for a in (al_v as Array):
					var as_s: String = str(a).strip_edges().to_lower()
					if as_s != "":
						aliases.append(as_s)
	# 0) Явные стандартные метаданные модели (top-level / meta / meta.llamaswap): reasoning, reasoning_mode, reasoning_effort, supports_thinking
	var meta_sources: Array[Dictionary] = [meta_dict]
	if meta_dict.has("meta") and meta_dict["meta"] is Dictionary:
		var m_top: Dictionary = meta_dict["meta"] as Dictionary
		meta_sources.append(m_top)
		if m_top.has("llamaswap") and m_top["llamaswap"] is Dictionary:
			meta_sources.append(m_top["llamaswap"] as Dictionary)
	if meta_dict.has("metadata") and meta_dict["metadata"] is Dictionary:
		meta_sources.append(meta_dict["metadata"] as Dictionary)
	var meta_default_effort: String = ""
	var meta_efforts: Array[String] = []
	for ms_d in meta_sources:
		if meta_default_effort == "" and ms_d.has("reasoning_effort"):
			var de_s: String = normalize_effort_name(str(ms_d["reasoning_effort"]))
			if de_s != "" and de_s != "none":
				meta_default_effort = de_s
		if meta_efforts.is_empty():
			for ek in ["reasoning_efforts", "supported_reasoning_efforts", "effort_levels"]:
				if ms_d.has(ek) and ms_d[ek] is Array:
					for ev in (ms_d[ek] as Array):
						var ne: String = normalize_effort_name(str(ev))
						if ne != "" and ne != "none" and not meta_efforts.has(ne):
							meta_efforts.append(ne)
					if not meta_efforts.is_empty():
						break
	if meta_efforts.is_empty() and meta_default_effort != "":
		meta_efforts = ["low", "medium", "high"]
		if not meta_efforts.has(meta_default_effort):
			if meta_default_effort == "minimal":
				meta_efforts.insert(0, "minimal")
			else:
				meta_efforts.append(meta_default_effort)

	for ms_d in meta_sources:
		if ms_d.has("supports_thinking") and not bool(ms_d["supports_thinking"]):
			return {"mode": REASONING_NONE, "source": "metadata", "reason": "Метаданные провайдера: supports_thinking = false", "default_effort": "", "efforts": []}
		if ms_d.has("reasoning"):
			var rv: Variant = ms_d["reasoning"]
			if rv is bool:
				if not (rv as bool):
					return {"mode": REASONING_NONE, "source": "metadata", "reason": "Метаданные провайдера: reasoning = false", "default_effort": "", "efforts": []}
			else:
				var rs: String = str(rv).strip_edges().to_lower()
				if rs in ["none", "off", "false", "disabled", "no", "0"]:
					return {"mode": REASONING_NONE, "source": "metadata", "reason": "Метаданные провайдера: reasoning = " + rs, "default_effort": "", "efforts": []}
				elif rs in ["always", "only", "required", "forced", "on_only"]:
					return {"mode": REASONING_ONLY, "source": "metadata", "reason": "Метаданные провайдера: reasoning = " + rs, "default_effort": meta_default_effort, "efforts": meta_efforts}
				elif rs in ["hybrid", "optional", "auto", "toggle"]:
					return {"mode": REASONING_HYBRID, "source": "metadata", "reason": "Метаданные провайдера: гибридный режим", "default_effort": meta_default_effort, "efforts": meta_efforts}
		if ms_d.has("reasoning_mode"):
			var rms: String = str(ms_d["reasoning_mode"]).strip_edges().to_lower()
			if rms in ["none", "off", "false", "disabled", "no_thinking", "no_thinking_only"]:
				return {"mode": REASONING_NONE, "source": "metadata", "reason": "Метаданные провайдера: reasoning_mode = " + rms, "default_effort": "", "efforts": []}
			elif rms in ["always", "only", "required", "forced", "thinking_only"]:
				return {"mode": REASONING_ONLY, "source": "metadata", "reason": "Метаданные провайдера: reasoning_mode = " + rms, "default_effort": meta_default_effort, "efforts": meta_efforts}
			elif rms in ["hybrid", "optional", "auto", "toggle"]:
				return {"mode": REASONING_HYBRID, "source": "metadata", "reason": "Метаданные провайдера: гибридный режим", "default_effort": meta_default_effort, "efforts": meta_efforts}
		if ms_d.has("reasoning_effort"):
			var ref_s: String = str(ms_d["reasoning_effort"]).strip_edges().to_lower()
			if ref_s in ["none", "off", "0", "disabled"]:
				return {"mode": REASONING_NONE, "source": "metadata", "reason": "Метаданные провайдера: reasoning_effort = " + ref_s, "default_effort": "", "efforts": []}
			elif ref_s in ["minimal", "low", "medium", "high", "xhigh", "max"]:
				return {"mode": REASONING_ONLY, "source": "metadata", "reason": "Метаданные провайдера: reasoning_effort = " + ref_s, "default_effort": meta_default_effort, "efforts": meta_efforts}
	# 1) Ollama /api/show capabilities
	if meta_dict.has("capabilities") and meta_dict["capabilities"] is Array:
		var caps: Array = meta_dict["capabilities"] as Array
		if caps.size() > 0:
			var has_th_cap: bool = false
			for c in caps:
				var cs: String = str(c).strip_edges().to_lower()
				if cs == "thinking" or cs == "reasoning":
					has_th_cap = true
					break
			if not has_th_cap:
				return {"mode": REASONING_NONE, "source": "metadata", "reason": "Ollama: модель не поддерживает размышления"}
	# 2) OpenRouter / OpenAI-compatible supported_parameters & required_parameters
	if meta_dict.has("required_parameters") and meta_dict["required_parameters"] is Array:
		for rp in (meta_dict["required_parameters"] as Array):
			var rps: String = str(rp).strip_edges().to_lower()
			if rps == "reasoning" or rps == "include_reasoning":
				return {"mode": REASONING_ONLY, "source": "metadata", "reason": "Провайдер требует режим размышлений для этой модели"}
	if meta_dict.has("supported_parameters") and meta_dict["supported_parameters"] is Array:
		var sp: Array = meta_dict["supported_parameters"] as Array
		if sp.size() > 0:
			var sp_has_r: bool = false
			for p in sp:
				var ps: String = str(p).strip_edges().to_lower()
				if ps == "reasoning" or ps == "include_reasoning" or ps == "reasoning_effort":
					sp_has_r = true
					break
			if not sp_has_r:
				return {"mode": REASONING_NONE, "source": "metadata", "reason": "Провайдер не поддерживает размышления для этой модели"}
	# 3) Консервативные эвристики по ID модели и алиасам llama-swap
	var all_names: Array[String] = [m_low]
	for a in aliases:
		all_names.append(a)
	for nm in all_names:
		var base_nm: String = nm.split("/")[-1]
		if base_nm.ends_with("-nothink") or base_nm.ends_with("_nothink") or base_nm.ends_with("-no-think") or base_nm.ends_with("-nonthinking") or "nothink" in base_nm or "no-think" in base_nm or "no_think" in base_nm:
			return {"mode": REASONING_NONE, "source": "heuristic", "reason": "Модель настроена без размышлений (%s)" % p_model}
		if base_nm == "fast" or base_nm.ends_with("-fast") or base_nm.ends_with("_fast") or base_nm == "openai-fast":
			return {"mode": REASONING_NONE, "source": "heuristic", "reason": "Быстрый профиль без размышлений (%s)" % p_model}
	for nm in all_names:
		var base_nm: String = nm.split("/")[-1]
		if base_nm == "thinking" or base_nm == "reasoning" or base_nm == "reasoner" or base_nm.ends_with("-thinking") or base_nm.ends_with("_thinking") or base_nm.ends_with(":thinking") or base_nm.ends_with("-reasoner") or base_nm.ends_with("_reasoner"):
			return {"mode": REASONING_ONLY, "source": "heuristic", "reason": "Модель работает только с размышлениями (%s)" % p_model}
		if "deepseek-r1" in base_nm or "deepseek-reasoner" in base_nm or base_nm.begins_with("qwq") or base_nm == "o1" or base_nm.begins_with("o1-") or base_nm == "o3" or base_nm.begins_with("o3-") or base_nm.begins_with("o4-mini") or "gemini-2.5-pro" in base_nm or "kimi-k2-thinking" in base_nm or "minimax-m1" in base_nm:
			return {"mode": REASONING_ONLY, "source": "heuristic", "reason": "Модель всегда использует размышления (%s)" % p_model}
	var core_m: String = m_low.split("/")[-1]
	if core_m.begins_with("gpt-4o") or core_m.begins_with("gpt-4.1") or core_m.begins_with("gpt-3.5") or core_m.begins_with("codestral") or core_m.begins_with("mistral-nemo") or core_m.begins_with("llama-3") or core_m.begins_with("llama3") or core_m.begins_with("gemma-2") or core_m.begins_with("gemma2") or core_m.begins_with("gemma-3") or core_m.begins_with("gemma3") or core_m.begins_with("qwen2.5") or core_m.begins_with("qwen2") or core_m.begins_with("claude-3-5") or core_m.begins_with("claude-3.5") or core_m.begins_with("gemini-1.5") or (core_m.begins_with("gemini-2.0-flash") and not ("thinking" in core_m)):
		return {"mode": REASONING_NONE, "source": "heuristic", "reason": "Классическая модель без режима размышлений (%s)" % p_model}
	return {"mode": REASONING_HYBRID, "source": "heuristic", "reason": ""}

static func normalize_effort_name(raw_eff: String) -> String:
	var s: String = raw_eff.strip_edges().to_lower()
	match s:
		"none", "off", "fast", "disabled", "0", "false":
			return "none"
		"minimal", "min":
			return "minimal"
		"low", "l":
			return "low"
		"medium", "med", "m", "normal", "default":
			return "medium"
		"high", "h":
			return "high"
		"xhigh", "max", "maximum", "xh", "extra_high":
			return "xhigh"
		_:
			return ""

static func format_reasoning_effort_short(eff: String) -> String:
	match normalize_effort_name(eff):
		"none": return "⚡"
		"minimal": return "Min"
		"low": return "L"
		"medium": return "M"
		"high": return "H"
		"xhigh": return "Max"
		_: return ""

static func format_reasoning_effort_ru(eff: String) -> String:
	match normalize_effort_name(eff):
		"none": return "Без размышлений"
		"minimal": return "Минимум (Minimal)"
		"low": return "Низкий (Low)"
		"medium": return "Средний (Medium)"
		"high": return "Высокий (High)"
		"xhigh": return "Максимум (xHigh)"
		_: return "По умолчанию"

func record_model_reasoning_capability(p_url: String, p_model: String, cap_mode: String, source: String, reason: String = "", save_now: bool = true, default_effort: String = "", efforts: Array = []) -> void:
	if p_model.strip_edges() == "":
		return
	_load_reasoning_cache()
	var key: String = _ctx_cache_key(p_url, p_model)
	var prev: Dictionary = _model_reasoning_cache.get(key, {}) if (_model_reasoning_cache.get(key, {}) is Dictionary) else {}
	var prev_src: String = str(prev.get("source", ""))
	var prev_mode: String = str(prev.get("mode", ""))
	var prev_de: String = str(prev.get("default_effort", ""))
	var prev_ef: Array = prev.get("efforts", []) if (prev.get("efforts", []) is Array) else []
	var prev_verified: bool = bool(prev.get("efforts_verified", false))
	if prev_src == "manual" and source != "manual":
		return
	if not prev.is_empty() and _reasoning_source_priority(source) < _reasoning_source_priority(prev_src):
		return
	var norm_de: String = normalize_effort_name(default_effort)
	if norm_de == "" or norm_de == "none":
		norm_de = prev_de
	var norm_ef: Array = []
	for ev in efforts:
		var ne: String = normalize_effort_name(str(ev))
		if ne != "" and ne != "none" and not norm_ef.has(ne):
			norm_ef.append(ne)
	var keep_verified: bool = prev_verified and not prev_ef.is_empty() and cap_mode != REASONING_NONE
	if keep_verified:
		norm_ef = prev_ef.duplicate()
		if norm_de == "" or not norm_ef.has(norm_de):
			norm_de = prev_de if (prev_de != "" and norm_ef.has(prev_de)) else pick_middle_reasoning_effort(norm_ef)
	elif norm_ef.is_empty() and not prev_ef.is_empty() and cap_mode != REASONING_NONE:
		norm_ef = prev_ef.duplicate()
	if norm_ef.is_empty() and cap_mode != REASONING_NONE and norm_de != "" and (source == "metadata" or source == "manual"):
		norm_ef = ["low", "medium", "high"]
		if not norm_ef.has(norm_de):
			norm_ef.append(norm_de)
	if cap_mode == REASONING_NONE:
		norm_de = ""
		norm_ef = []
		keep_verified = false
	var changed: bool = (prev_mode != cap_mode) or (prev_src != source) or (prev_de != norm_de) or (str(prev_ef) != str(norm_ef)) or (prev_verified != keep_verified)
	_model_reasoning_cache[key] = {"mode": cap_mode, "source": source, "reason": reason, "default_effort": norm_de, "efforts": norm_ef, "efforts_verified": keep_verified}
	if save_now and changed:
		_save_reasoning_cache()
	if changed and _ctx_cache_key(base_url, model_name) == key:
		model_reasoning_capability_updated.emit(cap_mode, reason)

static func pick_middle_reasoning_effort(efforts: Array) -> String:
	var order: Array[String] = ["minimal", "low", "medium", "high", "xhigh"]
	var active: Array[String] = []
	for lvl in order:
		for ev in efforts:
			if normalize_effort_name(str(ev)) == lvl and not active.has(lvl):
				active.append(lvl)
	if active.is_empty():
		return ""
	return active[int(active.size() / 2)]

static func parse_unsupported_reasoning_effort_error(raw_err: String) -> Dictionary:
	var res: Dictionary = {"matched": false, "bad_effort": "", "supported_efforts": [], "supports_none": false, "suggested_effort": ""}
	var msg_text: String = raw_err
	var j_start: int = raw_err.find("{")
	if j_start >= 0:
		var parsed_j: Variant = JSON.parse_string(raw_err.substr(j_start))
		if parsed_j is Dictionary:
			var pd: Dictionary = parsed_j as Dictionary
			if pd.has("error") and pd["error"] is Dictionary:
				var em: String = str((pd["error"] as Dictionary).get("message", "")).strip_edges()
				if em != "":
					msg_text = em
			elif pd.has("message"):
				var em2: String = str(pd.get("message", "")).strip_edges()
				if em2 != "":
					msg_text = em2
	var low: String = msg_text.to_lower()
	if not ("reasoning_effort" in low or "reasoning.effort" in low or ("effort" in low and ("supported levels" in low or "supported values" in low or "allowed values" in low))):
		return res
	if not ("not supported" in low or "unsupported" in low or "invalid" in low or "supported levels" in low or "supported values" in low or "allowed" in low):
		return res

	var bad_eff: String = ""
	var re_bad: RegEx = RegEx.new()
	if re_bad.compile("(?i)(?:reasoning[_.]effort|invalid value[:\\s]+)[\\s\\\\\"'`]+([a-z0-9_-]+)") == OK:
		var m_bad: RegExMatch = re_bad.search(msg_text)
		if m_bad != null:
			bad_eff = normalize_effort_name(m_bad.get_string(1))

	var markers: Array[String] = [
		"supported levels:",
		"supported values are:",
		"supported values:",
		"allowed levels:",
		"allowed values:",
		"valid levels:",
		"valid values:"
	]
	var list_tail: String = ""
	for mk in markers:
		var mi: int = low.find(mk)
		if mi >= 0:
			list_tail = msg_text.substr(mi + mk.length())
			break
	if list_tail == "":
		return res

	var cut_idx: int = list_tail.length()
	for stop_ch in ["\"", "}", "\n", "\r", ";", "."]:
		var si: int = list_tail.find(stop_ch)
		if si >= 0 and si < cut_idx:
			cut_idx = si
	list_tail = list_tail.substr(0, cut_idx)

	var norm_tail: String = list_tail.replace("[", " ").replace("]", " ").replace("(", " ").replace(")", " ").replace("'", " ").replace("`", " ").replace("/", ",").replace(" or ", ",").replace(" and ", ",")
	var found_active: Array[String] = []
	var supports_none: bool = false
	for part in norm_tail.split(","):
		var tok: String = normalize_effort_name(part.strip_edges())
		if tok == "":
			continue
		if tok == "none":
			supports_none = true
		elif not found_active.has(tok):
			found_active.append(tok)

	var ordered_active: Array[String] = []
	for lvl in ["minimal", "low", "medium", "high", "xhigh"]:
		if found_active.has(lvl):
			ordered_active.append(lvl)
	if ordered_active.is_empty():
		return res

	var suggested: String = pick_middle_reasoning_effort(ordered_active)
	res["matched"] = true
	res["bad_effort"] = bad_eff
	res["supported_efforts"] = ordered_active
	res["supports_none"] = supports_none
	res["suggested_effort"] = suggested
	return res

func _handle_unsupported_reasoning_effort_error(raw_err: String) -> Dictionary:
	var parsed: Dictionary = parse_unsupported_reasoning_effort_error(raw_err)
	if not bool(parsed.get("matched", false)):
		return {"handled": false}
	var sup_effs: Array = parsed.get("supported_efforts", [])
	var suggested: String = str(parsed.get("suggested_effort", "")).strip_edges()
	var bad_eff: String = str(parsed.get("bad_effort", "")).strip_edges()
	if sup_effs.is_empty() or suggested == "":
		return {"handled": false}
	var supports_none: bool = bool(parsed.get("supports_none", false))

	_load_reasoning_cache()
	var key: String = _ctx_cache_key(base_url, model_name)
	var prev: Dictionary = _model_reasoning_cache.get(key, {}) if (_model_reasoning_cache.get(key, {}) is Dictionary) else {}
	var cur_cap: Dictionary = get_model_reasoning_capability(base_url, model_name)
	var cap_mode: String = str(prev.get("mode", cur_cap.get("mode", REASONING_HYBRID)))
	if cap_mode == REASONING_NONE:
		cap_mode = REASONING_HYBRID if supports_none else REASONING_ONLY
	var prev_src: String = str(prev.get("source", cur_cap.get("source", "runtime")))
	var reason_txt: String = "Подтверждённые сервером уровни: " + ", ".join(sup_effs)
	_model_reasoning_cache[key] = {
		"mode": cap_mode,
		"source": prev_src if prev_src != "" else "runtime",
		"reason": reason_txt,
		"default_effort": suggested,
		"efforts": sup_effs.duplicate(),
		"efforts_verified": true
	}
	_save_reasoning_cache()

	reasoning_effort = suggested
	if suggested != "none" and not supports_none:
		fast_mode = false

	model_reasoning_capability_updated.emit(cap_mode, reason_txt)
	reasoning_efforts_discovered.emit(sup_effs.duplicate(), suggested, bad_eff)

	var sup_labels: Array[String] = []
	for lv in sup_effs:
		var lvs: String = str(lv)
		sup_labels.append("%s (%s)" % [format_reasoning_effort_ru(lvs), lvs])
	var bad_part: String = ("«%s» (%s)" % [format_reasoning_effort_ru(bad_eff), bad_eff]) if bad_eff != "" else "выбранный уровень"
	var sug_label: String = "«%s» (%s)" % [format_reasoning_effort_ru(suggested), suggested]
	var friendly: String = (
		"Уровень размышлений %s не поддерживается шаблоном модели.\n" % bad_part
		+ "✅ Реальные уровни модели сохранены и обновлены в интерфейсе: %s.\n" % ", ".join(sup_labels)
		+ "🧠 Автоматически выбран средний из доступных: %s.\n\n" % sug_label
		+ "👉 Нажмите «▶ Продолжить с места обрыва» — запрос сразу продолжится с уровнем %s. Либо сначала выберите другой уровень на кнопке размышлений и затем нажмите «▶ Продолжить с места обрыва»." % sug_label
	)
	return {
		"handled": true,
		"friendly_message": friendly,
		"supported_efforts": sup_effs,
		"suggested_effort": suggested,
		"bad_effort": bad_eff
	}

func get_model_reasoning_effort_options(p_url: String = "", p_model: String = "") -> Array[String]:
	var use_url: String = p_url if p_url.strip_edges() != "" else base_url
	var use_model: String = p_model if p_model.strip_edges() != "" else model_name
	var cap: Dictionary = get_model_reasoning_capability(use_url, use_model)
	var cap_mode: String = str(cap.get("mode", REASONING_HYBRID))
	if cap_mode == REASONING_NONE:
		return []
	var cached_ef_v: Variant = cap.get("efforts", [])
	if cached_ef_v is Array and not (cached_ef_v as Array).is_empty():
		var res_c: Array[String] = []
		for ev in (cached_ef_v as Array):
			var ne: String = normalize_effort_name(str(ev))
			if ne != "" and ne != "none" and not res_c.has(ne):
				res_c.append(ne)
		if not res_c.is_empty():
			return res_c
	var cached_de: String = normalize_effort_name(str(cap.get("default_effort", "")))
	if cached_de != "" and cached_de != "none":
		var res_d: Array[String] = ["low", "medium", "high"]
		if not res_d.has(cached_de):
			if cached_de == "minimal":
				res_d.insert(0, "minimal")
			else:
				res_d.append(cached_de)
		return res_d
	var m_low: String = use_model.strip_edges().to_lower()
	var core_m: String = m_low.split("/")[-1]
	var u: Dictionary = _parse_url(use_url)
	var host_l: String = str(u.get("host", "")).to_lower()
	var is_loc: bool = is_local_host(host_l)
	var prov_s: String = detect_provider()
	# Gemini 3 / Gemini 2.5
	if prov_s == "gemini" or "gemini-3" in core_m or "gemini-2.5" in core_m:
		if "gemini-3" in core_m:
			return ["minimal", "low", "medium", "high"]
		if "gemini-2.5" in core_m or "thinking" in core_m:
			return ["low", "medium", "high"]
	# OpenAI o1/o3/o4/gpt-5 + Responses + Azure
	if "gpt-5" in core_m or core_m == "o3" or core_m.begins_with("o3-") or core_m.begins_with("o4-"):
		if "gpt-5.2" in core_m or "gpt-5.4" in core_m or "codex" in core_m or "o3" in core_m:
			return ["minimal", "low", "medium", "high", "xhigh"]
		return ["minimal", "low", "medium", "high"]
	if core_m == "o1" or core_m.begins_with("o1-"):
		return ["low", "medium", "high"]
	# Anthropic Claude 3.7 / 4+
	if prov_s == "anthropic" or "claude-3-7" in core_m or "claude-3.7" in core_m or "claude-4" in core_m or "claude-sonnet-4" in core_m or "claude-opus-4" in core_m or "claude-haiku-4" in core_m:
		return ["low", "medium", "high"]
	# OpenRouter / F5AI / OpenAI Responses
	if "openrouter.ai" in host_l or prov_s == "f5ai" or prov_s == "openai-responses" or prov_s == "azure-openai":
		return ["low", "medium", "high"]
	# Ollama: gpt-oss / qwen4 support explicit effort levels
	if prov_s == "ollama":
		if "gpt-oss" in core_m or "qwen4" in core_m or "qwen-4" in core_m:
			return ["low", "medium", "high"]
		return []
	# Local OpenAI-compatible (llama-swap / llama.cpp / vLLM / LM Studio)
	if is_loc:
		if cap_mode == REASONING_ONLY or "qwen4" in core_m or "qwen-4" in core_m or "qwen3" in core_m or "qwen-3" in core_m or "gpt-oss" in core_m or "deepseek-r1" in core_m or "nemotron" in core_m or "glm-4" in core_m or "glm-5" in core_m or "thinking" in core_m or "reasoner" in core_m:
			return ["low", "medium", "high"]
	return []

func get_model_default_reasoning_effort(p_url: String = "", p_model: String = "") -> String:
	var use_url: String = p_url if p_url.strip_edges() != "" else base_url
	var use_model: String = p_model if p_model.strip_edges() != "" else model_name
	var cap: Dictionary = get_model_reasoning_capability(use_url, use_model)
	var de: String = normalize_effort_name(str(cap.get("default_effort", "")))
	if de != "" and de != "none":
		return de
	var opts: Array[String] = get_model_reasoning_effort_options(use_url, use_model)
	if opts.has("medium"):
		return "medium"
	if not opts.is_empty():
		return opts[0]
	return ""

func get_effective_reasoning_effort(p_fast_override: int = -1) -> String:
	var use_fast: bool = fast_mode if p_fast_override < 0 else (p_fast_override == 1)
	var cap: Dictionary = get_model_reasoning_capability(base_url, model_name)
	var cap_mode: String = str(cap.get("mode", REASONING_HYBRID))
	if cap_mode == REASONING_NONE:
		return "none"
	if use_fast and cap_mode != REASONING_ONLY:
		return "none"
	var opts: Array[String] = get_model_reasoning_effort_options(base_url, model_name)
	var chosen: String = normalize_effort_name(reasoning_effort)
	if chosen != "" and chosen != "none" and (opts.is_empty() or opts.has(chosen)):
		return chosen
	return get_model_default_reasoning_effort(base_url, model_name)

func set_model_reasoning_manual_override(p_url: String, p_model: String) -> void:
	record_model_reasoning_capability(p_url, p_model, REASONING_HYBRID, "manual", "Ручное управление пользователем", true)

func get_model_reasoning_capability(p_url: String, p_model: String) -> Dictionary:
	_load_reasoning_cache()
	var key: String = _ctx_cache_key(p_url, p_model)
	if _model_reasoning_cache.has(key) and _model_reasoning_cache[key] is Dictionary:
		var entry: Dictionary = _model_reasoning_cache[key] as Dictionary
		if str(entry.get("source", "")) == "manual":
			return {"mode": REASONING_HYBRID, "source": "manual", "reason": "Ручное управление"}
		var cm: String = str(entry.get("mode", REASONING_HYBRID))
		if cm == REASONING_ONLY or cm == REASONING_NONE or cm == REASONING_HYBRID:
			return entry
	return infer_reasoning_from_model_info(p_model, {})

func _apply_llama_props_dict(props: Dictionary) -> int:
	var found_ctx: int = 0
	var dgs: Variant = props.get("default_generation_settings", {})
	if dgs is Dictionary:
		var dgs_d: Dictionary = dgs as Dictionary
		var n_ctx_v: int = int(dgs_d.get("n_ctx", 0))
		if n_ctx_v >= 1024:
			found_ctx = n_ctx_v
		var params_v: Variant = dgs_d.get("params", {})
		if params_v is Dictionary:
			var pd: Dictionary = params_v as Dictionary
			if found_ctx < 1024:
				var p_n_ctx: int = int(pd.get("n_ctx", 0))
				if p_n_ctx >= 1024:
					found_ctx = p_n_ctx
			if pd.has("reasoning_budget") and int(pd["reasoning_budget"]) == 0:
				var cur_p_cap: Dictionary = get_model_reasoning_capability(base_url, model_name)
				var cur_p_src: String = str(cur_p_cap.get("source", ""))
				if cur_p_src != "metadata" and cur_p_src != "manual":
					record_model_reasoning_capability(base_url, model_name, REASONING_NONE, "props", "llama-server: --reasoning off (reasoning_budget = 0)", true)
	if found_ctx < 1024:
		for tk in ["n_ctx", "total_ctx", "n_ctx_train", "context_length"]:
			if props.has(tk):
				var tv: int = int(props[tk])
				if tv >= 1024:
					found_ctx = tv
					break
	var caps_v: Variant = props.get("chat_template_caps", {})
	if caps_v is Dictionary:
		var cd: Dictionary = caps_v as Dictionary
		if cd.has("supports_thinking") and not bool(cd["supports_thinking"]):
			var cur_s_cap: Dictionary = get_model_reasoning_capability(base_url, model_name)
			var cur_s_src: String = str(cur_s_cap.get("source", ""))
			if cur_s_src != "metadata" and cur_s_src != "manual":
				record_model_reasoning_capability(base_url, model_name, REASONING_NONE, "props", "llama-server: шаблон модели без размышлений", true)
	return found_ctx

static func _extract_ctx_limit_from_slots(parsed: Variant) -> int:
	var arr: Array = []
	if parsed is Array:
		arr = parsed as Array
	elif parsed is Dictionary:
		var sv: Variant = (parsed as Dictionary).get("slots", (parsed as Dictionary).get("data", []))
		if sv is Array:
			arr = sv as Array
	for item in arr:
		if item is Dictionary:
			var n_ctx: int = int((item as Dictionary).get("n_ctx", 0))
			if n_ctx >= 1024:
				return n_ctx
	return 0

static func _find_loaded_llama_swap_model_id(running_parsed: Variant, models_parsed: Variant, target_model: String) -> String:
	var target_low: String = target_model.strip_edges().to_lower()
	if target_low == "":
		return ""
	var canonical_id: String = target_model.strip_edges()
	var aliases_for_target: Array = [target_low]
	var loaded_from_models: String = ""
	if models_parsed is Dictionary and (models_parsed as Dictionary).get("data") is Array:
		for mv in ((models_parsed as Dictionary)["data"] as Array):
			if not (mv is Dictionary):
				continue
			var md: Dictionary = mv as Dictionary
			var mid: String = str(md.get("id", "")).strip_edges()
			var mid_low: String = mid.to_lower()
			var m_aliases: Array = []
			var meta_v: Variant = md.get("meta", null)
			if meta_v is Dictionary and (meta_v as Dictionary).get("llamaswap") is Dictionary:
				var av: Variant = ((meta_v as Dictionary)["llamaswap"] as Dictionary).get("aliases", [])
				if av is Array:
					for a in (av as Array):
						m_aliases.append(str(a).strip_edges().to_lower())
			var is_match: bool = _ollama_model_matches(mid_low, target_low) or m_aliases.has(target_low)
			if is_match and mid != "":
				canonical_id = mid
				if not aliases_for_target.has(mid_low):
					aliases_for_target.append(mid_low)
				for a in m_aliases:
					if not aliases_for_target.has(a):
						aliases_for_target.append(a)
				var st_v: Variant = md.get("status", null)
				var st_s: String = ""
				if st_v is Dictionary:
					st_s = str((st_v as Dictionary).get("value", (st_v as Dictionary).get("state", ""))).strip_edges().to_lower()
				elif st_v is String:
					st_s = str(st_v).strip_edges().to_lower()
				if st_s == "loaded" or st_s == "ready" or st_s == "running":
					loaded_from_models = mid
				break

	var run_candidates: Array = []
	if running_parsed is Array:
		run_candidates = running_parsed as Array
	elif running_parsed is Dictionary:
		var rd: Dictionary = running_parsed as Dictionary
		if rd.get("running") is Array:
			run_candidates = rd["running"] as Array
		elif rd.get("models") is Array:
			run_candidates = rd["models"] as Array
		elif rd.get("models") is Dictionary:
			var rmd: Dictionary = rd["models"] as Dictionary
			for rk in rmd.keys():
				var entry_v: Variant = rmd[rk]
				if entry_v is Dictionary:
					var copy_d: Dictionary = (entry_v as Dictionary).duplicate()
					if not copy_d.has("model"):
						copy_d["model"] = str(rk)
					run_candidates.append(copy_d)
				else:
					run_candidates.append({"model": str(rk)})
	for rc in run_candidates:
		var rm_name: String = ""
		var rm_state: String = ""
		if rc is String:
			rm_name = str(rc).strip_edges()
		elif rc is Dictionary:
			var rcd: Dictionary = rc as Dictionary
			rm_name = str(rcd.get("model", rcd.get("modelId", rcd.get("id", rcd.get("name", ""))))).strip_edges()
			rm_state = str(rcd.get("state", rcd.get("status", ""))).strip_edges().to_lower()
		if rm_name == "" or rm_state == "stopped" or rm_state == "unloaded":
			continue
		var rm_low: String = rm_name.to_lower()
		for alias_s in aliases_for_target:
			if _ollama_model_matches(rm_low, str(alias_s)):
				return rm_name
	if loaded_from_models != "":
		return loaded_from_models
	return ""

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
	var ctx_keys: Array[String] = ["loaded_context_length", "context_length", "context_window", "max_model_len", "max_context_length", "inputTokenLimit", "input_token_limit", "num_ctx", "n_ctx", "max_input_tokens"]
	var sources: Array[Dictionary] = [m]
	if m.has("meta") and m["meta"] is Dictionary:
		var m_meta: Dictionary = m["meta"] as Dictionary
		sources.append(m_meta)
		if m_meta.has("llamaswap") and m_meta["llamaswap"] is Dictionary:
			sources.append(m_meta["llamaswap"] as Dictionary)
	if m.has("metadata") and m["metadata"] is Dictionary:
		sources.append(m["metadata"] as Dictionary)
	for src_d in sources:
		for k in ctx_keys:
			if src_d.has(k):
				var v: int = int(src_d[k])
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

func _http_json_get_once(tree: SceneTree, url_str: String, headers: PackedStringArray, timeout_sec: float = 6.0) -> Dictionary:
	if tree == null or tree.root == null:
		return {"ok": false, "code": 0, "data": null}
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = timeout_sec
	tree.root.add_child(req)
	var err: int = req.request(url_str, headers, HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		return {"ok": false, "code": 0, "data": null}
	var res: Array = await req.request_completed
	req.queue_free()
	var r_code: int = int(res[0])
	var http_code: int = int(res[1])
	if r_code != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "code": 0, "data": null}
	if http_code != 200:
		return {"ok": true, "code": http_code, "data": null}
	return {"ok": true, "code": 200, "data": JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())}

func _http_json_get(tree: SceneTree, url_str: String, headers: PackedStringArray, timeout_sec: float = 6.0) -> Variant:
	var r1: Dictionary = await _http_json_get_once(tree, url_str, headers, timeout_sec)
	if bool(r1.get("ok", false)):
		return r1.get("data", null)
	if url_str.begins_with("http://localhost:") or url_str.begins_with("http://localhost/"):
		var alt_url: String = url_str.replace("http://localhost", "http://127.0.0.1")
		var r2: Dictionary = await _http_json_get_once(tree, alt_url, headers, timeout_sec)
		if bool(r2.get("ok", false)):
			return r2.get("data", null)
	return null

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
		# 1б) Если сервер не Ollama, но локальный — безопасно опрашиваем llama-swap (/running + /v1/models -> /upstream/<m>/props, /props?model=, /slots), прямой llama-server (/props, /slots) и LM Studio (/api/v0/models)
		if not is_ollama_alive and is_local_srv:
			var running_parsed: Variant = await _http_json_get(tree, origin + "/running", _get_headers(prov), 2.0)
			var local_models_parsed: Variant = await _http_json_get(tree, origin + (path_prefix if path_prefix != "" else "/v1") + "/models", _get_headers(prov), 2.5)
			var is_llama_swap: bool = (running_parsed != null)
			if not is_llama_swap and local_models_parsed is Dictionary and (local_models_parsed as Dictionary).get("data") is Array:
				for lm_item in ((local_models_parsed as Dictionary)["data"] as Array):
					if lm_item is Dictionary and str((lm_item as Dictionary).get("owned_by", "")).to_lower().contains("llama-swap"):
						is_llama_swap = true
						break
			var loaded_swap_id: String = _find_loaded_llama_swap_model_id(running_parsed, local_models_parsed, model_name)
			if loaded_swap_id != "":
				var enc_id: String = loaded_swap_id.uri_encode()
				var up_props: Variant = await _http_json_get(tree, origin + "/upstream/" + enc_id + "/props", _get_headers(prov), 2.5)
				if up_props is Dictionary:
					var p_ctx: int = _apply_llama_props_dict(up_props as Dictionary)
					if p_ctx >= 1024:
						found_ctx = p_ctx
				if found_ctx < 1024:
					var q_props: Variant = await _http_json_get(tree, origin + "/props?model=" + enc_id, _get_headers(prov), 2.5)
					if q_props is Dictionary:
						var qp_ctx: int = _apply_llama_props_dict(q_props as Dictionary)
						if qp_ctx >= 1024:
							found_ctx = qp_ctx
				if found_ctx < 1024:
					var up_slots: Variant = await _http_json_get(tree, origin + "/upstream/" + enc_id + "/slots", _get_headers(prov), 2.5)
					var sl_ctx: int = _extract_ctx_limit_from_slots(up_slots)
					if sl_ctx >= 1024:
						found_ctx = sl_ctx
				if found_ctx < 1024:
					var q_slots: Variant = await _http_json_get(tree, origin + "/slots?model=" + enc_id, _get_headers(prov), 2.5)
					var qsl_ctx: int = _extract_ctx_limit_from_slots(q_slots)
					if qsl_ctx >= 1024:
						found_ctx = qsl_ctx
			elif not is_llama_swap:
				var direct_props: Variant = await _http_json_get(tree, origin + "/props", _get_headers(prov), 2.0)
				if direct_props is Dictionary:
					var dp_ctx: int = _apply_llama_props_dict(direct_props as Dictionary)
					if dp_ctx >= 1024:
						found_ctx = dp_ctx
				if found_ctx < 1024:
					var direct_slots: Variant = await _http_json_get(tree, origin + "/slots", _get_headers(prov), 2.0)
					var ds_ctx: int = _extract_ctx_limit_from_slots(direct_slots)
					if ds_ctx >= 1024:
						found_ctx = ds_ctx
			if found_ctx < 1024:
				var lms_parsed: Variant = await _http_json_get(tree, origin + "/api/v0/models", _get_headers(prov), 2.5)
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
			var body_json: String = safe_json_stringify({"name": model_name, "model": model_name})
			var err: int = req.request(url_show, _get_headers(prov), HTTPClient.METHOD_POST, body_json)
			if err == OK:
				var res: Array = await req.request_completed
				req.queue_free()
				if int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200:
					var parsed: Variant = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
					if parsed is Dictionary:
						var d: Dictionary = parsed as Dictionary
						var show_inf: Dictionary = infer_reasoning_from_model_info(model_name, d)
						if str(show_inf.get("source", "")) == "metadata":
							record_model_reasoning_capability(base_url, model_name, str(show_inf["mode"]), "metadata", str(show_inf.get("reason", "")), true)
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

static func estimate_tokens_raw(text: String) -> int:
	var s: String = text.strip_edges()
	if s.is_empty():
		return 0
	var non_ascii: int = 0
	var punct_digit: int = 0
	var total_len: int = s.length()
	for i in range(total_len):
		var cp: int = s.unicode_at(i)
		if cp > 127:
			non_ascii += 1
		elif not ((cp >= 65 and cp <= 90) or (cp >= 97 and cp <= 122) or cp == 32):
			punct_digit += 1
	var plain_ascii: int = total_len - non_ascii - punct_digit
	var est: float = (float(non_ascii) / 1.95) + (float(punct_digit) / 2.45) + (float(plain_ascii) / 3.6)
	return maxi(1, int(ceilf(est)))

static func estimate_tokens(text: String) -> int:
	var base_est: int = estimate_tokens_raw(text)
	if base_est <= 0:
		return 0
	return maxi(1, int(ceilf(float(base_est) * clampf(_prompt_token_scale, 1.0, 1.75))))

static func calibrate_token_scale(exact_prompt_tokens: int, messages: Array) -> void:
	if exact_prompt_tokens < 400 or messages.is_empty():
		return
	var raw_total: int = 0
	for m in messages:
		if m is Dictionary:
			var md: Dictionary = m as Dictionary
			raw_total += estimate_tokens_raw(str(md.get("content", ""))) + 4
			var atts: Variant = md.get("attachments", [])
			if atts is Array:
				for a_var in (atts as Array):
					if a_var is Dictionary and bool((a_var as Dictionary).get("supported", false)):
						var ak: String = str((a_var as Dictionary).get("kind", ""))
						if ak == "image":
							raw_total += 320
						elif ak == "pdf":
							raw_total += 1200
						else:
							raw_total += estimate_tokens_raw(str((a_var as Dictionary).get("text_content", "")))
	if raw_total <= 200:
		return
	var observed: float = clampf(float(exact_prompt_tokens) / float(raw_total), 1.0, 1.75)
	_prompt_token_scale = clampf(lerpf(_prompt_token_scale, observed, 0.45), 1.0, 1.75)

static func parse_context_overflow_error(raw_err: String) -> Dictionary:
	var s: String = raw_err.strip_edges()
	var low: String = s.to_lower()
	var p_tok: int = 0
	var c_lim: int = 0
	var matched: bool = false
	var parsed: Variant = JSON.parse_string(s)
	if parsed is Dictionary:
		var pd: Dictionary = parsed as Dictionary
		var err_d: Dictionary = pd.get("error", {}) as Dictionary if pd.get("error") is Dictionary else pd
		var etype: String = str(err_d.get("type", "")).to_lower()
		var emsg: String = str(err_d.get("message", ""))
		if err_d.has("n_prompt_tokens"):
			p_tok = int(err_d.get("n_prompt_tokens", 0))
		if err_d.has("n_ctx"):
			c_lim = int(err_d.get("n_ctx", 0))
		if "exceed_context" in etype or "context_length" in etype or p_tok > 0 and c_lim > 0:
			matched = true
		if emsg != "":
			s = emsg
			low = emsg.to_lower()
	if not matched:
		if "exceeds the available context size" in low or "exceed_context_size_error" in low or "context_length_exceeded" in low or "maximum context length" in low or "prompt is too long" in low or "context window" in low and "exceed" in low:
			matched = true
	if matched and (p_tok <= 0 or c_lim <= 0):
		var re1: RegEx = RegEx.create_from_string("request\\s*\\((\\d+)\\s*tokens?\\)\\s*exceeds.*?\\((\\d+)\\s*tokens?\\)")
		var m1: RegExMatch = re1.search(s)
		if m1 != null:
			if p_tok <= 0:
				p_tok = int(m1.get_string(1))
			if c_lim <= 0:
				c_lim = int(m1.get_string(2))
		else:
			var re2: RegEx = RegEx.create_from_string("maximum context length is\\s*(\\d+).*?(\\d+)\\s*tokens")
			var m2: RegExMatch = re2.search(low)
			if m2 != null:
				if c_lim <= 0:
					c_lim = int(m2.get_string(1))
				if p_tok <= 0:
					p_tok = int(m2.get_string(2))
	return {"matched": matched, "prompt_tokens": p_tok, "ctx_limit": c_lim}

static func estimate_messages_tokens(messages: Array) -> int:
	var total: int = 0
	for m in messages:
		if m is Dictionary:
			var md: Dictionary = m as Dictionary
			total += estimate_tokens(str(md.get("content", ""))) + 4
			var atts: Variant = md.get("attachments", [])
			if atts is Array:
				for a_var in (atts as Array):
					if a_var is Dictionary and bool((a_var as Dictionary).get("supported", false)):
						var ak: String = str((a_var as Dictionary).get("kind", ""))
						if ak == "image":
							total += 280
						elif ak == "pdf":
							total += 1200
						else:
							total += estimate_tokens(str((a_var as Dictionary).get("text_content", "")))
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
	elif "openai.azure.com" in host or "cognitiveservices.azure.com" in host or "services.ai.azure.com" in host:
		return "azure-openai"
	elif host.ends_with("/responses"):
		return "openai-responses"
	elif "openrouter.ai" in host or "api.deepseek.com" in host or "api.groq.com" in host or "api.together.xyz" in host or "api.mistral.ai" in host:
		return "openai-compatible"
	elif "api.openai.com" in host:
		return "openai-compatible"
	elif ":11434" in host or "ollama" in host:
		return "ollama"
	elif "/v1" in host:
		return "openai-compatible"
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
	var query_str: String = ""
	var q_pos: int = clean.find("?")
	if q_pos != -1:
		query_str = clean.substr(q_pos + 1)
		clean = clean.substr(0, q_pos)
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
	return {"is_ssl": is_ssl, "host": host, "port": port, "path_prefix": path_prefix, "query": query_str}

func _connect_client(tree: SceneTree, u: Dictionary, check_cancel: bool = false) -> Dictionary:
	var hosts_to_try: Array[String] = [str(u["host"])]
	if str(u["host"]).to_lower() == "localhost":
		hosts_to_try.append("127.0.0.1")
	var port_i: int = int(u["port"])
	var last_err_msg: String = "Сбой соединения с %s:%d" % [str(u["host"]), port_i]
	for h_idx in range(hosts_to_try.size()):
		if check_cancel and _cancel_requested:
			return {"client": null, "error": "", "canceled": true}
		var try_host: String = hosts_to_try[h_idx]
		var client: HTTPClient = HTTPClient.new()
		var err: int = client.connect_to_host(try_host, port_i, _get_tls_options(u))
		if err != OK:
			client.close()
			last_err_msg = "Ошибка подключения к %s:%d (код %d)" % [try_host, port_i, err]
			continue
		var conn_start: int = Time.get_ticks_msec()
		var try_timeout: float = 4.0 if (h_idx == 0 and hosts_to_try.size() > 1) else CONNECTION_TIMEOUT_SEC
		while client.get_status() == HTTPClient.STATUS_CONNECTING or client.get_status() == HTTPClient.STATUS_RESOLVING:
			if check_cancel and _cancel_requested:
				client.close()
				return {"client": null, "error": "", "canceled": true}
			client.poll()
			if (Time.get_ticks_msec() - conn_start) / 1000.0 > try_timeout:
				client.close()
				last_err_msg = "Таймаут соединения с %s:%d" % [try_host, port_i]
				break
			await tree.process_frame
		if check_cancel and _cancel_requested:
			client.close()
			return {"client": null, "error": "", "canceled": true}
		if client.get_status() == HTTPClient.STATUS_CONNECTED:
			return {"client": client, "error": ""}
		last_err_msg = "Сбой соединения с %s:%d (Статус %d)" % [try_host, port_i, client.get_status()]
		client.close()
	return {"client": null, "error": last_err_msg}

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
			"azure-openai":
				h.append("api-key: " + tok)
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
		if m is Dictionary and str(m.get("role", "")) == "user":
			var has_txt: bool = str(m.get("content", "")).strip_edges() != ""
			var has_att: bool = m.has("attachments") and m["attachments"] is Array and FileAttachmentManager.has_any_supported_attachment(m["attachments"] as Array)
			if has_txt or has_att:
				return
	var fallback_prompt: String = "Выполни инструкцию выше и верни ответ строго в формате JSON." if is_game else "Продолжи."
	msgs.append({"role": "user", "content": fallback_prompt})

func _expand_text_attachments_in_messages(msgs: Array) -> void:
	for i in range(msgs.size()):
		if not (msgs[i] is Dictionary):
			continue
		var m: Dictionary = msgs[i] as Dictionary
		var atts: Variant = m.get("attachments", [])
		if not (atts is Array) or (atts as Array).is_empty():
			continue
		var block: String = FileAttachmentManager.build_text_attachments_block(atts as Array)
		if block != "":
			var cur_c: String = str(m.get("content", "")).strip_edges()
			m["content"] = (cur_c + "\n\n" + block) if cur_c != "" else block

func _format_openai_chat_messages(msgs: Array, active_prov: String) -> Array:
	var out: Array = []
	for m_var in msgs:
		if not (m_var is Dictionary):
			continue
		var m: Dictionary = m_var as Dictionary
		var role_s: String = str(m.get("role", "user"))
		var txt_s: String = str(m.get("content", ""))
		var bin_parts: Array = []
		if role_s == "user" and m.has("attachments") and m["attachments"] is Array:
			bin_parts = FileAttachmentManager.collect_binary_parts_for_llm(m["attachments"] as Array, active_prov)
		var img_parts: Array = []
		for bp in bin_parts:
			if bp is Dictionary and str((bp as Dictionary).get("type", "")) == "image":
				img_parts.append(bp)
		if img_parts.is_empty():
			out.append({"role": role_s, "content": txt_s})
		else:
			var c_arr: Array = []
			if txt_s.strip_edges() != "":
				c_arr.append({"type": "text", "text": txt_s})
			else:
				c_arr.append({"type": "text", "text": "Проанализируй прикреплённое изображение."})
			for ip in img_parts:
				var d: Dictionary = ip as Dictionary
				var data_uri: String = "data:%s;base64,%s" % [str(d.get("mime", "image/jpeg")), str(d.get("data", ""))]
				c_arr.append({"type": "image_url", "image_url": {"url": data_uri}})
			out.append({"role": role_s, "content": c_arr})
	return out

func _format_ollama_messages(msgs: Array) -> Array:
	var out: Array = []
	for m_var in msgs:
		if not (m_var is Dictionary):
			continue
		var m: Dictionary = m_var as Dictionary
		var role_s: String = str(m.get("role", "user"))
		var txt_s: String = str(m.get("content", ""))
		var entry: Dictionary = {"role": role_s, "content": txt_s}
		if role_s == "user" and m.has("attachments") and m["attachments"] is Array:
			var bin_parts: Array = FileAttachmentManager.collect_binary_parts_for_llm(m["attachments"] as Array, "ollama")
			var imgs: Array = []
			for bp in bin_parts:
				if bp is Dictionary and str((bp as Dictionary).get("type", "")) == "image":
					imgs.append(str((bp as Dictionary).get("data", "")))
			if not imgs.is_empty():
				entry["images"] = imgs
				if txt_s.strip_edges() == "":
					entry["content"] = "Проанализируй прикреплённое изображение."
		out.append(entry)
	return out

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

func _build_gemini_request(effective_msgs: Array, is_game: bool, req_fast_mode: bool = false) -> Dictionary:
	var contents: Array = []
	var sys_parts: Array[String] = []
	for m in effective_msgs:
		if not (m is Dictionary):
			continue
		var md: Dictionary = m as Dictionary
		var role_str: String = str(md.get("role", "user"))
		var text_str: String = str(md.get("content", "")).strip_edges()
		var bin_parts: Array = []
		if role_str == "user" and md.has("attachments") and md["attachments"] is Array:
			bin_parts = FileAttachmentManager.collect_binary_parts_for_llm(md["attachments"] as Array, "gemini")
		if text_str == "" and bin_parts.is_empty():
			continue
		if role_str == "system":
			sys_parts.append(text_str)
		else:
			var g_role: String = "model" if role_str == "assistant" else "user"
			var msg_parts: Array = []
			if text_str != "":
				msg_parts.append({"text": text_str})
			elif not bin_parts.is_empty():
				msg_parts.append({"text": "Проанализируй прикреплённые файлы."})
			for bp in bin_parts:
				if bp is Dictionary:
					var bd: Dictionary = bp as Dictionary
					msg_parts.append({"inline_data": {"mime_type": str(bd.get("mime", "image/jpeg")), "data": str(bd.get("data", ""))}})
			if contents.size() > 0 and str(contents[-1].get("role", "")) == g_role:
				var prev_parts: Array = contents[-1]["parts"]
				for mp in msg_parts:
					prev_parts.append(mp)
			else:
				contents.append({"role": g_role, "parts": msg_parts})

	if contents.is_empty():
		var user_kick: String = "Выполни системную инструкцию и верни ответ строго в формате JSON." if is_game else "Привет."
		contents.append({"role": "user", "parts": [{"text": user_kick}]})
	elif str(contents[0].get("role", "")) == "model":
		contents.insert(0, {"role": "user", "parts": [{"text": "Начни."}]})

	var gen_cfg: Dictionary = {"temperature": 0.35 if is_game else 0.7}
	if is_game:
		gen_cfg["responseMimeType"] = "application/json"
	var clean_m_low: String = model_name.strip_edges().to_lower()
	var eff_g: String = get_effective_reasoning_effort(1 if req_fast_mode else 0)
	if "gemini-3" in clean_m_low:
		if eff_g == "none":
			gen_cfg["thinkingConfig"] = {"thinkingLevel": "MINIMAL"}
		elif eff_g in ["minimal", "low", "medium", "high", "xhigh"]:
			var g_lvl: String = "HIGH" if eff_g == "xhigh" else eff_g.to_upper()
			gen_cfg["thinkingConfig"] = {"thinkingLevel": g_lvl, "includeThoughts": true}
	elif "gemini-2.5" in clean_m_low or "thinking" in clean_m_low:
		if eff_g == "none":
			gen_cfg["thinkingConfig"] = {"thinkingBudget": 0}
		elif eff_g in ["minimal", "low", "medium", "high", "xhigh"]:
			var g_bud: int = 8192
			match eff_g:
				"minimal": g_bud = 512
				"low": g_bud = 2048
				"medium": g_bud = 8192
				"high": g_bud = 20480
				"xhigh": g_bud = 24576
			gen_cfg["thinkingConfig"] = {"thinkingBudget": g_bud, "includeThoughts": true}

	var payload: Dictionary = {
		"contents": contents,
		"generationConfig": gen_cfg
	}
	if not sys_parts.is_empty():
		payload["systemInstruction"] = {"parts": [{"text": "\n\n".join(sys_parts)}]}
	return payload

func _build_anthropic_request(effective_msgs: Array, is_game: bool, req_fast_mode: bool = false) -> Dictionary:
	var sys_parts: Array[String] = []
	var anth_msgs: Array = []
	for m in effective_msgs:
		if not (m is Dictionary):
			continue
		var md: Dictionary = m as Dictionary
		var role_str: String = str(md.get("role", "user"))
		var text_str: String = str(md.get("content", "")).strip_edges()
		var bin_parts: Array = []
		if role_str == "user" and md.has("attachments") and md["attachments"] is Array:
			bin_parts = FileAttachmentManager.collect_binary_parts_for_llm(md["attachments"] as Array, "anthropic")
		if text_str == "" and bin_parts.is_empty():
			continue
		if role_str == "system":
			sys_parts.append(text_str)
		else:
			var a_role: String = "assistant" if role_str == "assistant" else "user"
			var blocks: Array = []
			for bp in bin_parts:
				if not (bp is Dictionary):
					continue
				var bd: Dictionary = bp as Dictionary
				var btype: String = str(bd.get("type", ""))
				if btype == "image":
					blocks.append({"type": "image", "source": {"type": "base64", "media_type": str(bd.get("mime", "image/jpeg")), "data": str(bd.get("data", ""))}})
				elif btype == "pdf":
					blocks.append({"type": "document", "source": {"type": "base64", "media_type": "application/pdf", "data": str(bd.get("data", ""))}})
			if text_str != "":
				blocks.append({"type": "text", "text": text_str})
			elif not blocks.is_empty():
				blocks.append({"type": "text", "text": "Проанализируй прикреплённые файлы."})
			var content_val: Variant = text_str if bin_parts.is_empty() else blocks
			if anth_msgs.size() > 0 and str(anth_msgs[-1].get("role", "")) == a_role:
				var prev_c: Variant = anth_msgs[-1].get("content", "")
				if prev_c is String and content_val is String:
					anth_msgs[-1]["content"] = str(prev_c) + "\n\n" + str(content_val)
				else:
					var merged: Array = []
					if prev_c is Array:
						merged.append_array(prev_c as Array)
					elif str(prev_c) != "":
						merged.append({"type": "text", "text": str(prev_c)})
					merged.append_array(blocks)
					anth_msgs[-1]["content"] = merged
			else:
				anth_msgs.append({"role": a_role, "content": content_val})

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
	var eff_a: String = get_effective_reasoning_effort(1 if req_fast_mode else 0)
	var am_low: String = model_name.strip_edges().to_lower()
	var anth_supports_th: bool = ("claude-3-7" in am_low) or ("claude-3.7" in am_low) or ("claude-4" in am_low) or ("claude-sonnet-4" in am_low) or ("claude-opus-4" in am_low) or ("claude-haiku-4" in am_low)
	if eff_a in ["minimal", "low", "medium", "high", "xhigh"] and (anth_supports_th or reasoning_effort.strip_edges() != ""):
		var a_bud: int = 8192
		match eff_a:
			"minimal": a_bud = 1024
			"low": a_bud = 2048
			"medium": a_bud = 8192
			"high": a_bud = 16384
			"xhigh": a_bud = 24576
		payload["thinking"] = {"type": "enabled", "budget_tokens": a_bud}
		payload["max_tokens"] = maxi(4096, a_bud + 4096)
	return payload

func _build_openai_responses_request(messages: Array, is_game: bool, req_fast_mode: bool) -> Dictionary:
	var sys_parts: Array[String] = []
	var input_msgs: Array = []
	for m in messages:
		if not (m is Dictionary):
			continue
		var md: Dictionary = m as Dictionary
		var role_s: String = str(md.get("role", "user"))
		var txt_s: String = str(md.get("content", ""))
		if role_s == "system":
			sys_parts.append(txt_s)
		else:
			var out_role: String = "assistant" if role_s == "assistant" else "user"
			var bin_parts: Array = []
			if out_role == "user" and md.has("attachments") and md["attachments"] is Array:
				bin_parts = FileAttachmentManager.collect_binary_parts_for_llm(md["attachments"] as Array, "openai-responses")
			if bin_parts.is_empty():
				input_msgs.append({"role": out_role, "content": txt_s})
			else:
				var r_parts: Array = []
				if txt_s.strip_edges() != "":
					r_parts.append({"type": "input_text", "text": txt_s})
				else:
					r_parts.append({"type": "input_text", "text": "Проанализируй прикреплённые файлы."})
				for bp in bin_parts:
					if not (bp is Dictionary):
						continue
					var bd: Dictionary = bp as Dictionary
					var btype: String = str(bd.get("type", ""))
					if btype == "image":
						r_parts.append({"type": "input_image", "image_url": "data:%s;base64,%s" % [str(bd.get("mime", "image/jpeg")), str(bd.get("data", ""))]})
					elif btype == "pdf":
						r_parts.append({"type": "input_file", "filename": str(bd.get("name", "document.pdf")), "file_data": "data:application/pdf;base64," + str(bd.get("data", ""))})
				input_msgs.append({"role": out_role, "content": r_parts})
	if input_msgs.is_empty():
		input_msgs.append({"role": "user", "content": "Выполни системную инструкцию и верни ответ в JSON." if is_game else "Продолжи."})
	var payload: Dictionary = {
		"model": model_name.strip_edges(),
		"input": input_msgs,
		"stream": true
	}
	if not sys_parts.is_empty():
		payload["instructions"] = "\n\n".join(sys_parts)
	var eff_r: String = get_effective_reasoning_effort(1 if req_fast_mode else 0)
	if eff_r in ["minimal", "low", "medium", "high", "xhigh"]:
		payload["reasoning"] = {"summary": "auto", "effort": eff_r}
	elif not req_fast_mode:
		payload["reasoning"] = {"summary": "auto"}
	return payload

func _extract_delta(json: Dictionary) -> Dictionary:
	var r_chunk: String = ""
	var c_chunk: String = ""
	var tc_arr: Array = []
	var ev_type: String = str(json.get("type", ""))
	if ev_type == "response.output_text.delta":
		c_chunk = str(json.get("delta", ""))
		return {"r": r_chunk, "c": c_chunk}
	elif ev_type == "response.reasoning_summary_text.delta" or ev_type == "response.reasoning_text.delta":
		r_chunk = str(json.get("delta", ""))
		return {"r": r_chunk, "c": c_chunk}
	elif ev_type == "response.completed" or ev_type == "response.created" or ev_type == "response.in_progress" or ev_type == "response.output_item.added" or ev_type == "response.output_item.done" or ev_type == "response.content_part.added" or ev_type == "response.content_part.done" or ev_type == "response.output_text.done" or ev_type == "response.reasoning_summary_part.added" or ev_type == "response.reasoning_summary_part.done":
		return {"r": "", "c": ""}
	if json.has("choices") and json["choices"] is Array and json["choices"].size() > 0:
		var ch0: Dictionary = json["choices"][0]
		var delta_obj: Dictionary = ch0.get("delta", ch0.get("message", {}))
		var raw_r: Variant = delta_obj.get("reasoning_content", null)
		if raw_r == null or str(raw_r) == "":
			raw_r = delta_obj.get("reasoning", null)
		r_chunk = str(raw_r) if raw_r != null else ""
		var raw_c: Variant = delta_obj.get("content", "")
		c_chunk = str(raw_c) if raw_c != null else ""
		var raw_tc: Variant = delta_obj.get("tool_calls", null)
		if raw_tc is Array:
			tc_arr = raw_tc as Array
	elif json.has("message"):
		var msg_obj: Variant = json["message"]
		if msg_obj is Dictionary:
			r_chunk = str((msg_obj as Dictionary).get("thinking", ""))
			c_chunk = str((msg_obj as Dictionary).get("content", ""))
			var m_tc: Variant = (msg_obj as Dictionary).get("tool_calls", null)
			if m_tc is Array:
				tc_arr = m_tc as Array
		elif msg_obj is String:
			c_chunk = msg_obj
	elif json.has("response") and json["response"] is String:
		c_chunk = str(json["response"])
	elif json.has("candidates") and json["candidates"] is Array and json["candidates"].size() > 0:
		var cand0: Dictionary = json["candidates"][0]
		var content_obj: Dictionary = cand0.get("content", {})
		var parts: Array = content_obj.get("parts", [])
		for p in parts:
			if p is Dictionary:
				if bool(p.get("thought", false)):
					r_chunk += str(p.get("text", ""))
				elif p.has("functionCall") and p["functionCall"] is Dictionary:
					tc_arr.append(p["functionCall"])
				else:
					c_chunk += str(p.get("text", ""))
	elif str(json.get("type", "")) == "content_block_delta":
		var d: Dictionary = json.get("delta", {})
		if str(d.get("type", "")) == "thinking_delta":
			r_chunk = str(d.get("thinking", ""))
		else:
			c_chunk = str(d.get("text", ""))
	var res_d: Dictionary = {"r": r_chunk, "c": c_chunk}
	if not tc_arr.is_empty():
		res_d["tc"] = tc_arr
	return res_d

func _accumulate_native_tool_calls(tc_arr: Array, state: Dictionary) -> void:
	if tc_arr.is_empty():
		return
	var ntc_v: Variant = state.get("native_tool_calls", {})
	var ntc_map: Dictionary = (ntc_v as Dictionary) if ntc_v is Dictionary else {}
	for tci in range(tc_arr.size()):
		var tc_item: Variant = tc_arr[tci]
		if not (tc_item is Dictionary):
			continue
		var tc_d: Dictionary = tc_item as Dictionary
		var idx_key: String = str(int(tc_d.get("index", tci)))
		if not ntc_map.has(idx_key):
			ntc_map[idx_key] = {"name": "", "args_str": ""}
		var slot: Dictionary = ntc_map[idx_key] as Dictionary
		var fn_v: Variant = tc_d.get("function", null)
		if fn_v is Dictionary:
			var fn_d: Dictionary = fn_v as Dictionary
			var fn_nm: String = str(fn_d.get("name", "")).strip_edges()
			if fn_nm != "":
				slot["name"] = fn_nm
			var fn_args_v: Variant = fn_d.get("arguments", null)
			if fn_args_v is Dictionary:
				slot["args_str"] = JSON.stringify(fn_args_v)
			elif fn_args_v != null:
				slot["args_str"] = str(slot.get("args_str", "")) + str(fn_args_v)
		elif tc_d.has("name"):
			var direct_nm: String = str(tc_d.get("name", "")).strip_edges()
			if direct_nm != "":
				slot["name"] = direct_nm
			if tc_d.has("args"):
				slot["args_str"] = JSON.stringify(tc_d["args"]) if tc_d["args"] is Dictionary else str(tc_d["args"])
	state["native_tool_calls"] = ntc_map

func _materialize_native_tool_calls(state: Dictionary) -> String:
	var ntc_v: Variant = state.get("native_tool_calls", {})
	if not (ntc_v is Dictionary) or (ntc_v as Dictionary).is_empty():
		return ""
	var ntc_map: Dictionary = ntc_v as Dictionary
	var idx_keys: Array[int] = []
	for k in ntc_map.keys():
		idx_keys.append(int(k))
	idx_keys.sort()
	var out_blocks: Array[String] = []
	for ik in idx_keys:
		var slot_v: Variant = ntc_map.get(str(ik), {})
		if not (slot_v is Dictionary):
			continue
		var slot: Dictionary = slot_v as Dictionary
		var t_nm: String = str(slot.get("name", "")).strip_edges()
		if t_nm == "":
			continue
		var raw_a: String = str(slot.get("args_str", "")).strip_edges()
		var parsed_a: Variant = JSON.parse_string(raw_a) if raw_a != "" else {}
		var args_val: Variant = parsed_a if parsed_a is Dictionary else ({} if raw_a == "" else raw_a)
		out_blocks.append("<mcp_call>" + safe_json_stringify({"tool": t_nm, "arguments": args_val}) + "</mcp_call>")
	return "\n".join(out_blocks)

func _process_stream_chunk(json: Dictionary, req_fast_mode: bool, is_game: bool, state: Dictionary) -> void:
	state["stream_parsed_any"] = true
	state["sse_events_count"] = int(state.get("sse_events_count", 0)) + 1
	if json.has("choices") and json["choices"] is Array and (json["choices"] as Array).size() > 0:
		var ch0_fr: Variant = (json["choices"] as Array)[0]
		if ch0_fr is Dictionary:
			var fr_v: Variant = (ch0_fr as Dictionary).get("finish_reason", null)
			if fr_v != null and str(fr_v).strip_edges() != "" and str(fr_v).strip_edges() != "null":
				state["finish_reason"] = str(fr_v).strip_edges()
	elif json.has("done_reason") and str(json.get("done_reason", "")).strip_edges() != "":
		state["finish_reason"] = str(json.get("done_reason", "")).strip_edges()
	var delta: Dictionary = _extract_delta(json)
	var r_chunk: String = str(delta.get("r", ""))
	var c_chunk: String = str(delta.get("c", ""))
	if delta.has("tc") and delta["tc"] is Array:
		_accumulate_native_tool_calls(delta["tc"] as Array, state)
		var now_tok_tc: int = Time.get_ticks_msec()
		if int(state.get("first_token_time", 0)) == 0:
			state["first_token_time"] = now_tok_tc
		state["last_token_time"] = now_tok_tc

	if r_chunk != "":
		state["is_in_reasoning_field"] = true
		state["thinking_tokens"] = int(state["thinking_tokens"]) + int(ceil(r_chunk.length() / 3.0))
		state["raw_thinking_text"] = str(state.get("raw_thinking_text", "")) + r_chunk
		state["thinking_text"] = str(state["thinking_text"]) + r_chunk
		thinking_token_received.emit(r_chunk)
		if req_fast_mode and not bool(state.get("_rt_think_locked", false)) and str(state.get("raw_thinking_text", "")).strip_edges().length() >= 4:
			state["_rt_think_locked"] = true
			record_model_reasoning_capability(base_url, model_name, REASONING_ONLY, "runtime", "Модель размышляет несмотря на быстрый режим", true)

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

				var now_tok_th: int = Time.get_ticks_msec()
				if int(state.get("first_token_time", 0)) == 0:
					state["first_token_time"] = now_tok_th
				state["last_token_time"] = now_tok_th
				state["thinking_tokens"] = int(state["thinking_tokens"]) + int(ceil(th_part.length() / 3.0))
				state["raw_thinking_text"] = str(state.get("raw_thinking_text", "")) + th_part
				state["thinking_text"] = str(state["thinking_text"]) + th_part
				thinking_token_received.emit(th_part)
				if req_fast_mode and not bool(state.get("_rt_think_locked", false)) and str(state.get("raw_thinking_text", "")).strip_edges().length() >= 4:
					state["_rt_think_locked"] = true
					record_model_reasoning_capability(base_url, model_name, REASONING_ONLY, "runtime", "Модель размышляет несмотря на быстрый режим", true)

				state["is_in_think_tag"] = false
				if int(state["thinking_end_time"]) == 0:
					state["thinking_end_time"] = Time.get_ticks_msec()
				c_chunk = post_part
			else:
				state["thinking_tokens"] = int(state["thinking_tokens"]) + int(ceil(c_chunk.length() / 3.0))
				state["raw_thinking_text"] = str(state.get("raw_thinking_text", "")) + c_chunk
				state["thinking_text"] = str(state["thinking_text"]) + c_chunk
				thinking_token_received.emit(c_chunk)
				if req_fast_mode and not bool(state.get("_rt_think_locked", false)) and str(state.get("raw_thinking_text", "")).strip_edges().length() >= 4:
					state["_rt_think_locked"] = true
					record_model_reasoning_capability(base_url, model_name, REASONING_ONLY, "runtime", "Модель размышляет несмотря на быстрый режим", true)
				c_chunk = ""

		if c_chunk != "":
			state["narrative_text"] = str(state["narrative_text"]) + c_chunk
			var now_tok_c: int = Time.get_ticks_msec()
			if int(state.get("first_token_time", 0)) == 0:
				state["first_token_time"] = now_tok_c
			state["last_token_time"] = now_tok_c
			state["content_tokens"] = int(state["content_tokens"]) + int(ceil(c_chunk.length() / 3.0))
			if not is_game:
				token_received.emit(c_chunk)

	var usage: Variant = json.get("usage", {})
	if (not (usage is Dictionary) or (usage as Dictionary).is_empty()) and json.has("response") and json["response"] is Dictionary:
		usage = (json["response"] as Dictionary).get("usage", {})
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
		var c_det: Variant = u_d.get("completion_tokens_details", u_d.get("output_tokens_details", {}))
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
	if json.has("eval_duration") and float(json["eval_duration"]) > 0.0:
		state["api_eval_duration_sec"] = float(json["eval_duration"]) / 1000000000.0
	var tm_v: Variant = json.get("timings", null)
	if tm_v is Dictionary:
		var tm_d: Dictionary = tm_v as Dictionary
		if tm_d.has("predicted_per_second") and float(tm_d["predicted_per_second"]) > 0.0:
			state["api_tok_per_sec"] = float(tm_d["predicted_per_second"])
		elif tm_d.has("predicted_ms") and float(tm_d["predicted_ms"]) > 0.0:
			state["api_eval_duration_sec"] = float(tm_d["predicted_ms"]) / 1000.0
	if usage is Dictionary and (usage as Dictionary).has("completion_time") and float((usage as Dictionary)["completion_time"]) > 0.0:
		state["api_eval_duration_sec"] = float((usage as Dictionary)["completion_time"])

func send_chat(messages: Array, tree: SceneTree, is_game: bool = false, expect_json: bool = true, retry_attempt: int = 0) -> void:
	_cancel_requested = false
	_has_active_request = true
	var req_start_ms: int = Time.get_ticks_msec()
	var req_fast_mode: bool = fast_mode
	var active_prov: String = detect_provider()
	var u: Dictionary = _parse_url(base_url)
	var conn_res: Dictionary = await _connect_client(tree, u, true)
	if bool(conn_res.get("canceled", false)) or _cancel_requested:
		var c_cl: Variant = conn_res.get("client", null)
		if c_cl is HTTPClient:
			(c_cl as HTTPClient).close()
		_emit_stream_canceled({}, req_fast_mode, req_start_ms, messages)
		return
	if conn_res.get("client", null) == null:
		_has_active_request = false
		stream_error.emit(str(conn_res.get("error", "Сбой соединения")))
		return
	var client: HTTPClient = conn_res["client"] as HTTPClient
	var err: int = OK

	var endpoint: String = ""
	var payload_dict: Dictionary = {}
	var effective_msgs: Array = messages.duplicate(true)
	_expand_text_attachments_in_messages(effective_msgs)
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
	var active_r_cap: String = str(get_model_reasoning_capability(base_url, model_name).get("mode", REASONING_HYBRID))
	if req_fast_mode and active_r_cap != REASONING_NONE and (active_prov == "ollama" or (is_local_srv and active_prov != "gemini" and active_prov != "anthropic")):
		var sys_found: bool = false
		for m in effective_msgs:
			if m is Dictionary and str(m.get("role", "")) == "system":
				m["content"] = "/no_think\nRespond directly. Do not reason.\n" + str(m.get("content", ""))
				sys_found = true
				break
		if not sys_found:
			effective_msgs.insert(0, {"role": "system", "content": "/no_think\nRespond directly. Do not reason."})

	var path_prefix: String = str(u.get("path_prefix", ""))

	var eff_now: String = get_effective_reasoning_effort(1 if req_fast_mode else 0)
	var effort_opts_now: Array[String] = get_model_reasoning_effort_options(base_url, model_name)
	var is_openrouter_host: bool = ("openrouter.ai" in host_l)
	match active_prov:
		"ollama":
			_ensure_has_user_message(effective_msgs, use_json_mode)
			var ollama_path: String = path_prefix.trim_suffix("/v1")
			endpoint = ollama_path + "/api/chat"
			payload_dict = {
				"model": model_name,
				"messages": _format_ollama_messages(effective_msgs),
				"stream": true,
				"options": {"temperature": 0.35 if is_game else 0.7}
			}
			if use_json_mode:
				payload_dict["format"] = "json"
			if req_fast_mode and active_r_cap != REASONING_ONLY:
				payload_dict["think"] = false
				payload_dict["options"]["think"] = false
			elif eff_now in ["low", "medium", "high"] and not effort_opts_now.is_empty():
				payload_dict["think"] = eff_now
		"f5ai":
			_ensure_has_user_message(effective_msgs, use_json_mode)
			endpoint = path_prefix + "/chat/completions"
			payload_dict = {
				"model": model_name,
				"messages": _format_openai_chat_messages(effective_msgs, active_prov),
				"temperature": 0.4 if is_game else 0.7
			}
			if eff_now in ["minimal", "low", "medium", "high", "xhigh"] and (reasoning_effort.strip_edges() != "" or not effort_opts_now.is_empty()):
				payload_dict["reasoning_effort"] = eff_now
		"anthropic":
			endpoint = path_prefix.trim_suffix("/v1") + "/v1/messages"
			payload_dict = _build_anthropic_request(effective_msgs, use_json_mode, req_fast_mode)
		"gemini":
			var clean_model: String = model_name.strip_edges()
			if clean_model.begins_with("models/"):
				clean_model = clean_model.substr(7)
			endpoint = path_prefix.trim_suffix("/v1beta").trim_suffix("/v1") + "/v1beta/models/" + clean_model + ":streamGenerateContent?alt=sse"
			if auth_token.strip_edges() != "":
				endpoint += "&key=" + auth_token.strip_edges().uri_encode()
			payload_dict = _build_gemini_request(effective_msgs, use_json_mode, req_fast_mode)
		"openai-responses":
			var resp_base: String = path_prefix if path_prefix != "" else "/v1"
			endpoint = resp_base if resp_base.ends_with("/responses") else (resp_base + "/responses")
			if not endpoint.begins_with("/"):
				endpoint = "/" + endpoint
			var resp_q: String = str(u.get("query", "")).strip_edges()
			if resp_q != "":
				endpoint += "?" + resp_q
			payload_dict = _build_openai_responses_request(effective_msgs, is_game, req_fast_mode)
		"azure-openai":
			_ensure_has_user_message(effective_msgs, use_json_mode)
			endpoint = path_prefix if path_prefix.ends_with("/chat/completions") else (path_prefix + "/chat/completions")
			if not endpoint.begins_with("/"):
				endpoint = "/" + endpoint
			var az_q: String = str(u.get("query", "")).strip_edges()
			if az_q == "" and "/deployments/" in endpoint:
				az_q = "api-version=2024-10-21"
			if az_q != "":
				endpoint += "?" + az_q
			payload_dict = {
				"model": req_model_name,
				"messages": _format_openai_chat_messages(effective_msgs, active_prov),
				"stream": true,
				"temperature": 0.4 if is_game else 0.7
			}
			if eff_now in ["minimal", "low", "medium", "high", "xhigh"] and (reasoning_effort.strip_edges() != "" or not effort_opts_now.is_empty()):
				payload_dict["reasoning_effort"] = eff_now
		_:
			_ensure_has_user_message(effective_msgs, use_json_mode)
			endpoint = path_prefix if path_prefix.ends_with("/chat/completions") else (path_prefix + "/chat/completions")
			if not endpoint.begins_with("/"):
				endpoint = "/" + endpoint
			var oai_q: String = str(u.get("query", "")).strip_edges()
			if oai_q != "":
				endpoint += "?" + oai_q
			payload_dict = {
				"model": req_model_name,
				"messages": _format_openai_chat_messages(effective_msgs, active_prov),
				"stream": true,
				"temperature": 0.4 if is_game else 0.7
			}
			if not is_zai_host and not is_pollinations_host:
				payload_dict["stream_options"] = {"include_usage": true}
			if eff_now == "none":
				if is_zai_host:
					payload_dict["thinking"] = {"type": "disabled"}
				elif is_openrouter_host:
					payload_dict["reasoning"] = {"effort": "none"}
				elif is_local_srv:
					payload_dict["think"] = false
					payload_dict["reasoning_effort"] = "none"
					payload_dict["chat_template_kwargs"] = {"enable_thinking": false}
			elif eff_now in ["minimal", "low", "medium", "high", "xhigh"] and (reasoning_effort.strip_edges() != "" or not effort_opts_now.is_empty()):
				if is_openrouter_host:
					payload_dict["reasoning"] = {"effort": eff_now}
				elif not is_zai_host and not is_pollinations_host:
					payload_dict["reasoning_effort"] = eff_now

	if _cancel_requested:
		client.close()
		_emit_stream_canceled({}, req_fast_mode, req_start_ms, effective_msgs)
		return
	err = client.request(HTTPClient.METHOD_POST, endpoint, _get_headers(active_prov), safe_json_stringify(payload_dict))
	if err != OK:
		_has_active_request = false
		stream_error.emit("Ошибка запроса на %s (код %d)" % [_mask_endpoint(endpoint), err])
		client.close()
		return

	_active_stream_client = client
	var req_timeout: float = get_effective_request_timeout(u)
	var start_time: int = Time.get_ticks_msec()
	var req_last_emit_ms: int = 0
	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		if _cancel_requested:
			client.close()
			_emit_stream_canceled({}, req_fast_mode, start_time, effective_msgs)
			return
		client.poll()
		var now_r: int = Time.get_ticks_msec()
		var elapsed: float = (now_r - start_time) / 1000.0
		if elapsed > req_timeout:
			_has_active_request = false
			_active_stream_client = null
			stream_error.emit("Таймаут ответа сервера (%.0fs). Увеличьте таймаут в «🔌 Провайдеры» или настройках." % req_timeout)
			client.close()
			return
		if req_last_emit_ms == 0 or now_r - req_last_emit_ms >= 150:
			req_last_emit_ms = now_r
			var wait_text: String = "⏳ Ожидание ответа..." if not is_game else "⏳ Ожидание мастера..."
			stream_status_changed.emit(wait_text, elapsed, 0)
		await tree.process_frame

	if _cancel_requested:
		client.close()
		_emit_stream_canceled({}, req_fast_mode, start_time, effective_msgs)
		return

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
		_has_active_request = false
		_active_stream_client = null
		if response_code == 400 or response_code == 413 or response_code == 422:
			var eff_fix: Dictionary = _handle_unsupported_reasoning_effort_error(clean_err)
			if bool(eff_fix.get("handled", false)):
				stream_error.emit(str(eff_fix.get("friendly_message", clean_err)))
				return
			var ovf: Dictionary = parse_context_overflow_error(clean_err)
			if bool(ovf.get("matched", false)):
				var ovf_p: int = int(ovf.get("prompt_tokens", 0))
				var ovf_ctx: int = int(ovf.get("ctx_limit", 0))
				if ovf_ctx >= 1024:
					record_model_context_limit(base_url, model_name, ovf_ctx)
				if ovf_p > 0:
					calibrate_token_scale(ovf_p, effective_msgs)
				if context_overflow_detected.get_connections().size() > 0:
					context_overflow_detected.emit(ovf_p, ovf_ctx if ovf_ctx >= 1024 else get_model_context_limit(), clean_err)
					return
		stream_error.emit("HTTP %d от %s: %s" % [response_code, _mask_endpoint(endpoint), clean_err])
		return

	if is_local_srv:
		fetch_active_model_context_limit(tree)
	_last_partial_narrative = ""
	_last_partial_thinking = ""
	_stream_partial_emitted = false
	var state: Dictionary = {
		"thinking_tokens": 0, "content_tokens": 0, "prompt_tokens": 0,
		"api_output_tokens": 0, "api_content_tokens": 0, "api_thinking_tokens": 0, "usage_exact": false,
		"first_token_time": 0, "last_token_time": 0, "api_tok_per_sec": 0.0, "api_eval_duration_sec": 0.0,
		"thinking_end_time": 0, "content_start_time": 0,
		"stream_parsed_any": false, "is_in_think_tag": false, "is_in_reasoning_field": false,
		"narrative_text": "", "thinking_text": "", "finish_reason": "", "sse_events_count": 0, "native_tool_calls": {}
	}
	var raw_bytes_received: int = 0
	var raw_stream: String = ""
	var buffer: String = ""
	var utf8_carry: PackedByteArray = PackedByteArray()
	var last_chunk_time: int = Time.get_ticks_msec()
	var last_status_emit_ms: int = 0
	var last_status_key: String = ""

	while client.get_status() == HTTPClient.STATUS_BODY:
		if _cancel_requested:
			client.close()
			_emit_stream_canceled(state, req_fast_mode, start_time, effective_msgs)
			return
		var frame_start_ms: int = Time.get_ticks_msec()
		var reads_this_frame: int = 0
		while client.get_status() == HTTPClient.STATUS_BODY and reads_this_frame < 4:
			client.poll()
			var chunk: PackedByteArray = client.read_response_body_chunk()
			reads_this_frame += 1
			if chunk.size() <= 0:
				break
			raw_bytes_received += chunk.size()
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
	if _active_stream_client == client:
		_active_stream_client = null
	if _cancel_requested:
		_emit_stream_canceled(state, req_fast_mode, start_time, effective_msgs)
		return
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
				_has_active_request = false
				stream_error.emit("Ошибка API: " + str(json_fb["error"]))
				return
			var delta_fb: Dictionary = _extract_delta(json_fb)
			if delta_fb.has("tc") and delta_fb["tc"] is Array:
				_accumulate_native_tool_calls(delta_fb["tc"] as Array, state)
			var extracted: String = str(delta_fb.get("c", ""))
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
		if thinking_str == "":
			thinking_str = extracted_think
		narrative_str = LLMJsonParser.strip_think_tag(narrative_str)
	var native_calls_xml: String = _materialize_native_tool_calls(state)
	if native_calls_xml != "" and not narrative_str.contains("<mcp_call") and not narrative_str.contains("<tool_call"):
		narrative_str = (narrative_str.strip_edges() + "\n" + native_calls_xml).strip_edges()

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

	var raw_think_str: String = str(state.get("raw_thinking_text", "")).strip_edges()
	if raw_think_str == "" and extracted_think.strip_edges() != "":
		raw_think_str = extracted_think.strip_edges()
	var raw_had_thinking: bool = (raw_think_str != "" or est_think_tok > 0 or api_th_tok > 0)
	var r_key: String = _ctx_cache_key(base_url, model_name)
	if req_fast_mode and raw_had_thinking:
		# Сервер проигнорировал быстрый режим и всё равно выполнил размышления — фиксируем thinking_only и не теряем мысли
		_no_think_streak[r_key] = 0
		if thinking_str == "" and raw_think_str != "":
			thinking_str = raw_think_str
		record_model_reasoning_capability(base_url, model_name, REASONING_ONLY, "runtime", "Сервер выполнил размышления несмотря на быстрый режим", true)
	elif not req_fast_mode:
		if raw_had_thinking:
			_no_think_streak[r_key] = 0
			var cur_cap: Dictionary = get_model_reasoning_capability(base_url, model_name)
			if str(cur_cap.get("mode", "")) == REASONING_NONE and str(cur_cap.get("source", "")) != "manual":
				record_model_reasoning_capability(base_url, model_name, REASONING_HYBRID, "runtime", "Модель вернула размышления", true)
		elif final_cont_tok >= 35:
			var st_cnt: int = int(_no_think_streak.get(r_key, 0)) + 1
			_no_think_streak[r_key] = st_cnt
			if st_cnt >= 2:
				record_model_reasoning_capability(base_url, model_name, REASONING_NONE, "runtime", "Модель не возвращает размышления на уровне провайдера", true)
	if req_fast_mode and not raw_had_thinking:
		thinking_str = ""
		# Если API реально потратил скрытые токены размышлений — сохраняем их в total_tokens, чтобы счётчик был 100% честным
		if api_out_tok <= 0:
			final_think_tok = 0
			final_total_tok = final_cont_tok

	if int(state["prompt_tokens"]) > 0 and bool(state.get("usage_exact", false)):
		calibrate_token_scale(int(state["prompt_tokens"]), effective_msgs)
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

	var gen_sec: float = 0.0
	var tok_per_sec: float = 0.0
	var api_tps: float = float(state.get("api_tok_per_sec", 0.0))
	var api_eval_s: float = float(state.get("api_eval_duration_sec", 0.0))
	var first_tok_ms: int = int(state.get("first_token_time", 0))
	var last_tok_ms: int = int(state.get("last_token_time", 0))
	if api_tps > 0.05:
		tok_per_sec = api_tps
		gen_sec = (float(final_total_tok) / api_tps) if final_total_tok > 0 else 0.0
	elif api_eval_s > 0.02 and final_total_tok > 0:
		gen_sec = api_eval_s
		tok_per_sec = float(final_total_tok) / api_eval_s
	elif first_tok_ms > 0 and final_total_tok > 0:
		var eff_end_ms: int = last_tok_ms if last_tok_ms > first_tok_ms else end_time
		gen_sec = maxf(0.0, float(eff_end_ms - first_tok_ms) / 1000.0)
		if gen_sec >= 0.08:
			tok_per_sec = float(final_total_tok) / gen_sec
		elif total_sec >= 0.05:
			gen_sec = total_sec
			tok_per_sec = float(final_total_tok) / total_sec
	elif total_sec >= 0.05 and final_total_tok > 0:
		gen_sec = total_sec
		tok_per_sec = float(final_total_tok) / total_sec
	var stats_dict: Dictionary = {
		"content_tokens": final_cont_tok, "content_time": content_sec,
		"thinking_tokens": final_think_tok, "thinking_time": thinking_sec,
		"total_tokens": final_total_tok, "total_time": total_sec,
		"gen_time": snappedf(gen_sec, 0.01),
		"tok_per_sec": snappedf(tok_per_sec, 0.1),
		"prompt_tokens": int(state["prompt_tokens"]),
		"usage_exact": bool(state["usage_exact"])
	}
	_last_partial_narrative = narrative_str.strip_edges()
	_last_partial_thinking = thinking_str
	var fin_reason: String = str(state.get("finish_reason", "")).strip_edges()
	if not is_game and _last_partial_narrative == "" and _last_partial_thinking.strip_edges() == "":
		var fr_diag: String = fin_reason if fin_reason != "" else "none"
		if retry_attempt == 0 and not _cancel_requested and tree != null:
			stream_status_changed.emit("🔄 Пустой поток (finish_reason=%s) — повторяю запрос к модели..." % fr_diag, total_sec, 0)
			await tree.create_timer(0.8).timeout
			if _cancel_requested:
				_emit_stream_canceled(state, req_fast_mode, start_time, effective_msgs)
				return
			_has_active_request = false
			send_chat(messages, tree, is_game, expect_json, 1)
			return
		_has_active_request = false
		stream_error.emit("Сервер закрыл поток, не вернув текста ответа (HTTP %d, байт=%d, SSE=%d, finish_reason=%s, %.1fs). Возможно, сервер перезагружал модель или оборвал соединение — можно нажать «Продолжить»." % [response_code, raw_bytes_received, int(state.get("sse_events_count", 0)), fr_diag, total_sec])
		return
	_has_active_request = false
	if not is_game and _last_partial_narrative == "" and _last_partial_thinking.strip_edges() != "":
		if fin_reason == "length":
			narrative_str = "⚠️ Модель исчерпала лимит вывода (max_tokens / контекст) на этапе размышлений и не успела вывести ответ. Нажмите «Продолжить» или понизьте уровень размышлений."
		else:
			narrative_str = "⚠️ Модель вернула только блок размышлений без итогового ответа (finish_reason=%s). Нажмите «Продолжить», чтобы завершить шаг." % (fin_reason if fin_reason != "" else "stop")
		_last_partial_narrative = narrative_str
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

func _emit_stream_canceled(state: Dictionary, req_fast_mode: bool, start_time: int, effective_msgs: Array) -> void:
	_cancel_requested = false
	_has_active_request = false
	_active_stream_client = null
	var raw_n: String = str(state.get("narrative_text", ""))
	var part_t: String = str(state.get("thinking_text", "")).strip_edges()
	var part_n: String = LLMJsonParser.strip_think_tag(raw_n)
	# Если поток остановлен прямо внутри незакрытого тега <think>...</think>
	var open_th_idx: int = part_n.to_lower().find("<think>")
	if open_th_idx != -1:
		var tail_th: String = part_n.substr(open_th_idx + 7).strip_edges()
		if tail_th != "":
			part_t = (part_t + ("\n" if part_t != "" else "") + tail_th).strip_edges()
		part_n = part_n.substr(0, open_th_idx)
	part_n = part_n.strip_edges()
	if part_t == "":
		part_t = LLMJsonParser.extract_think_tag(raw_n).strip_edges()
	_last_partial_narrative = part_n
	_last_partial_thinking = part_t
	var elapsed_s: float = maxf(0.1, float(Time.get_ticks_msec() - start_time) / 1000.0)
	var c_tok: int = maxi(int(state.get("content_tokens", 0)), estimate_tokens(part_n) if part_n != "" else 0)
	var t_tok: int = maxi(int(state.get("thinking_tokens", 0)), estimate_tokens(part_t) if part_t != "" else 0)
	var p_tok: int = int(state.get("prompt_tokens", 0))
	if p_tok <= 0:
		p_tok = estimate_messages_tokens(effective_msgs)
	var st_d: Dictionary = {
		"content_tokens": c_tok,
		"content_time": elapsed_s,
		"thinking_tokens": t_tok,
		"thinking_time": 0.0,
		"total_tokens": c_tok + t_tok,
		"total_time": elapsed_s,
		"prompt_tokens": p_tok,
		"usage_exact": false,
		"canceled_by_user": true
	}
	stream_canceled.emit(part_n, part_t, st_d)

func _emit_partial_and_error(state: Dictionary, req_fast_mode: bool, is_game: bool, start_time: int, effective_msgs: Array, err_msg: String) -> void:
	_has_active_request = false
	_active_stream_client = null
	var part_n: String = LLMJsonParser.strip_think_tag(str(state.get("narrative_text", ""))).strip_edges()
	var part_t: String = str(state.get("thinking_text", "")).strip_edges()
	if part_t == "":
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
	var conn_res: Dictionary = await _connect_client(tree, u)
	if conn_res.get("client", null) == null:
		return {"error": str(conn_res.get("error", "Connect failed"))}
	var client: HTTPClient = conn_res["client"] as HTTPClient
	var err: int = OK

	var effective_msgs: Array = messages.duplicate(true)
	_inject_current_datetime(effective_msgs)
	var host_l: String = str(u.get("host", "")).to_lower()
	var is_local_srv: bool = is_local_host(host_l)
	var is_zai_host: bool = ("z.ai" in host_l) or ("bigmodel.cn" in host_l)
	var active_r_cap: String = str(get_model_reasoning_capability(base_url, model_name).get("mode", REASONING_HYBRID))
	if req_fast_mode and active_r_cap != REASONING_NONE and (active_prov == "ollama" or (is_local_srv and active_prov != "gemini" and active_prov != "anthropic")):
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
		"openai-responses":
			var r_base: String = path_prefix if path_prefix != "" else "/v1"
			endpoint = r_base if r_base.ends_with("/responses") else (r_base + "/responses")
			if not endpoint.begins_with("/"):
				endpoint = "/" + endpoint
			payload = _build_openai_responses_request(effective_msgs, expect_json, req_fast_mode)
		"azure-openai":
			_ensure_has_user_message(effective_msgs, expect_json)
			endpoint = path_prefix if path_prefix.ends_with("/chat/completions") else (path_prefix + "/chat/completions")
			if not endpoint.begins_with("/"):
				endpoint = "/" + endpoint
			var bg_az_q: String = str(u.get("query", "")).strip_edges()
			if bg_az_q == "" and "/deployments/" in endpoint:
				bg_az_q = "api-version=2024-10-21"
			if bg_az_q != "":
				endpoint += "?" + bg_az_q
			payload = {
				"model": model_name,
				"messages": effective_msgs,
				"temperature": 0.5,
				"stream": true
			}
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
			endpoint = path_prefix if path_prefix.ends_with("/chat/completions") else (path_prefix + "/chat/completions")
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
					payload["reasoning_effort"] = "none"
					payload["chat_template_kwargs"] = {"enable_thinking": false}
				elif is_local_srv:
					payload["think"] = false

	err = client.request(HTTPClient.METHOD_POST, endpoint, _get_headers(active_prov), safe_json_stringify(payload))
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
	var conn_res: Dictionary = await _connect_client(tree, u)
	if conn_res.get("client", null) == null:
		return {"error": str(conn_res.get("error", "Ошибка TCP/SSL соединения"))}
	var client: HTTPClient = conn_res["client"] as HTTPClient
	var err: int = OK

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
		"azure-openai":
			var az_mq: String = str(u.get("query", "")).strip_edges()
			var q_sfx: String = ("?" + az_mq) if az_mq != "" else "?api-version=2024-10-21"
			endpoints_to_try.append("/openai/models" + q_sfx)
			endpoints_to_try.append(path_prefix + "/models" + q_sfx)
			endpoints_to_try.append("/v1/models")
		"openai-responses":
			var rp_base: String = path_prefix.trim_suffix("/responses")
			endpoints_to_try.append((rp_base if rp_base != "" else "/v1") + "/models")
			endpoints_to_try.append("/v1/models")
		_:
			var op_clean: String = path_prefix.trim_suffix("/chat/completions")
			endpoints_to_try.append(op_clean + "/models")
			endpoints_to_try.append(op_clean + "/v1/models")
			endpoints_to_try.append("/v1/models")
			endpoints_to_try.append("/models")

	var response_body: String = ""
	var response_code: int = 0
	for ep in endpoints_to_try:
		if client.get_status() != HTTPClient.STATUS_CONNECTED:
			client.close()
			var rc: Dictionary = await _connect_client(tree, u)
			if rc.get("client", null) == null:
				break
			client = rc["client"] as HTTPClient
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
				var r_inf: Dictionary = infer_reasoning_from_model_info(m_id, m_dict)
				if str(r_inf.get("mode", REASONING_HYBRID)) != REASONING_HYBRID or str(r_inf.get("source", "")) == "metadata" or str(r_inf.get("default_effort", "")) != "":
					record_model_reasoning_capability(base_url, m_id, str(r_inf["mode"]), str(r_inf.get("source", "heuristic")), str(r_inf.get("reason", "")), false, str(r_inf.get("default_effort", "")), r_inf.get("efforts", []) if (r_inf.get("efforts", []) is Array) else [])
				if not list.has(m_id):
					list.append(m_id)
		elif m is String:
			var s_id: String = str(m)
			if s_id != "" and not list.has(s_id):
				list.append(s_id)
	if ctx_updated:
		_save_ctx_cache()
	_save_reasoning_cache()

	if list.size() == 0:
		return {"error": "Список моделей пуст"}
	return {"models": list}

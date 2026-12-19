class_name VendorManager
extends RefCounted

const VENDORS_PATH := "user://vendors.json"
const DEFAULT_LOCAL_TIMEOUT_SEC: int = 300
const DEFAULT_CLOUD_TIMEOUT_SEC: int = 120
const MAX_RECENT_MODELS: int = 6
const Z_AI_FREE_MODELS: Array[String] = [
	"glm-4.7-flash",
	"glm-4.5-flash",
	"glm-4-flash",
	"glm-4-flash-250414",
	"glm-4.6v-flash",
]
const OPENCODE_FREE_MODELS: Array[String] = [
	"big-pickle",
	"iceman-free",
	"deepseek-v4.1-flash-free",
	"mimo-v2.6-flash-free",
	"flint-40b-free",
	"nemotron-3.5-super-vl-free",
	"nemotron-3.5-lightning-free",
	"jev-1.13-free",
	"hy4-flash-free",
	"seaglass-alpha-free",
]
const OPENCODE_RETIRED_MODELS: Array[String] = [
	"glm-4.7-free",
	"minimax-m2.5-free",
	"deepseek-r1-0528-free",
	"deepseek-v3-0324-free",
	"qwen3-coder-free",
]
const LLM7_FREE_MODELS: Array[String] = [
	"gpt-oss:20b",
	"mistral-Nemo-Instruct-2407",
	"codestral-latest",
]
const POLLINATIONS_FREE_MODELS: Array[String] = [
	"openai-fast",
]
const POLLINATIONS_KEY_ONLY_MODELS: Array[String] = [
	"openai-large",
	"qwen-coder",
	"deepseek",
	"deepseek-reasoning",
	"mistral",
	"gemini",
	"llama",
]

var vendors: Array[Dictionary] = []
var favorites: Array[Dictionary] = []
var recent_models: Array[Dictionary] = []
var model_status: Dictionary = {}
var active_vendor_id: String = "pollinations_free"
var active_model: String = "openai-fast"
var deleted_builtin_ids: Array[String] = []

func _init() -> void:
	load_config()

func set_model_status(vid: String, model_name: String, status: String) -> void:
	var k: String = vid.strip_edges() + "::" + model_name.strip_edges()
	if status == "":
		model_status.erase(k)
	else:
		model_status[k] = status

func get_model_status(vid: String, model_name: String) -> String:
	var k: String = vid.strip_edges() + "::" + model_name.strip_edges()
	return str(model_status.get(k, ""))

static func has_non_public_key(v: Dictionary) -> bool:
	var tok: String = str(v.get("auth_token", v.get("api_key", ""))).strip_edges()
	return tok != "" and tok.to_lower() != "public"

static func vendor_requires_private_key(v: Dictionary) -> bool:
	var v_url: String = str(v.get("base_url", "")).strip_edges()
	var vid: String = str(v.get("id", "")).strip_edges()
	if is_local_url(v_url) or str(v.get("protocol", "")).to_lower() == "ollama":
		return false
	if is_pollinations_vendor_fields(vid, v_url):
		return false
	if is_opencode_vendor_fields(vid, v_url):
		return false
	return true

static func is_llm7_vendor_fields(vid: String, base_url: String) -> bool:
	var id_low: String = vid.strip_edges().to_lower()
	var url_low: String = base_url.strip_edges().to_lower()
	return id_low == "llm7_free" or id_low == "llm7" or ("api.llm7.io" in url_low) or ("llm7.io" in url_low)

static func is_llm7_vendor(v: Dictionary) -> bool:
	return is_llm7_vendor_fields(str(v.get("id", "")), str(v.get("base_url", "")))

static func is_z_ai_vendor_fields(vid: String, base_url: String) -> bool:
	var id_low: String = vid.strip_edges().to_lower()
	var url_low: String = base_url.strip_edges().to_lower()
	return id_low == "z_ai" or id_low == "zai" or ("api.z.ai" in url_low) or ("bigmodel.cn" in url_low)

static func is_z_ai_vendor(v: Dictionary) -> bool:
	return is_z_ai_vendor_fields(str(v.get("id", "")), str(v.get("base_url", "")))

static func is_opencode_vendor_fields(vid: String, base_url: String) -> bool:
	var id_low: String = vid.strip_edges().to_lower()
	var url_low: String = base_url.strip_edges().to_lower()
	return id_low == "opencode_free" or id_low == "opencode" or ("opencode.ai" in url_low)

static func is_opencode_vendor(v: Dictionary) -> bool:
	return is_opencode_vendor_fields(str(v.get("id", "")), str(v.get("base_url", "")))

static func is_pollinations_vendor_fields(vid: String, base_url: String) -> bool:
	var id_low: String = vid.strip_edges().to_lower()
	var url_low: String = base_url.strip_edges().to_lower()
	return id_low == "pollinations_free" or id_low == "pollinations" or ("pollinations.ai" in url_low)

static func is_pollinations_vendor(v: Dictionary) -> bool:
	return is_pollinations_vendor_fields(str(v.get("id", "")), str(v.get("base_url", "")))

static func detect_local_opencode_token() -> String:
	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web"):
		return ""
	var env_key: String = OS.get_environment("OPENCODE_API_KEY").strip_edges()
	if env_key != "" and env_key.to_lower() != "public":
		return env_key
	var home: String = OS.get_environment("USERPROFILE").strip_edges()
	if home == "":
		home = OS.get_environment("HOME").strip_edges()
	var candidates: Array[String] = []
	if home != "":
		candidates.append(home.path_join(".local/share/opencode/auth.json"))
		candidates.append(home.path_join(".config/opencode/auth.json"))
		candidates.append(home.path_join(".config/opencode/opencode.json"))
	var local_app: String = OS.get_environment("LOCALAPPDATA").strip_edges()
	if local_app != "":
		candidates.append(local_app.path_join("opencode/auth.json"))
	var roaming_app: String = OS.get_environment("APPDATA").strip_edges()
	if roaming_app != "":
		candidates.append(roaming_app.path_join("opencode/auth.json"))
	for p in candidates:
		if FileAccess.file_exists(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.READ)
			if f != null:
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				f.close()
				if parsed is Dictionary:
					var d: Dictionary = parsed as Dictionary
					for k in ["opencode", "opencode-zen", "zen"]:
						if d.get(k) is Dictionary:
							var sub: Dictionary = d[k]
							var found_k: String = str(sub.get("key", sub.get("apiKey", sub.get("token", "")))).strip_edges()
							if found_k != "" and found_k.to_lower() != "public":
								return found_k
					var top_k: String = str(d.get("apiKey", d.get("key", ""))).strip_edges()
					if top_k != "" and top_k.to_lower() != "public":
						return top_k
	return ""

static func get_vendor_limit_hint(v: Dictionary) -> String:
	var vid: String = str(v.get("id", ""))
	var v_url: String = str(v.get("base_url", ""))
	if is_llm7_vendor_fields(vid, v_url):
		if has_non_public_key(v):
			return "🔑 Ключ LLM7 AI подключён · Баланс и ключи → https://dash.llm7.io/#/billing"
		return "⚠️ Анонимный пул LLM7 перегружен (HTTP 429), а выдача ключей переведена на баланс → https://dash.llm7.io/#/billing · Для работы без карты используйте Pollinations AI (без ключа) или бесплатный ключ Groq / OpenRouter / Gemini"
	if is_pollinations_vendor_fields(vid, v_url):
		return "🆓 Работает из коробки без ключей и регистрации (GPT-6 Luna / openai-fast) · Лимит без ключа: до 16 000 символов контекста и ~1 запрос раз в 45 сек по IP · Свой бесплатный ключ для снятия лимита → https://enter.pollinations.ai"
	if is_opencode_vendor_fields(vid, v_url):
		if has_non_public_key(v):
			return "🆓 Ключ OpenCode Zen подключён (модели *-free и big-pickle) · Управление ключом → https://opencode.ai/auth"
		return "🔑 Бесплатные модели OpenCode работают только внутри экосистемы OpenCode или с персональным ключом (без него сервер возвращает HTTP 429 FreeUsageLimitError) · Авторизация и ключ → https://opencode.ai/auth · Подписка Go → https://opencode.ai/go"
	if is_z_ai_vendor_fields(vid, v_url):
		return "🆓 Модели GLM-*-Flash бесплатны с API-ключом Z.AI (до 5 одновременных потоков) · Получить ключ → https://z.ai"
	var u_low: String = v_url.to_lower()
	if "generativelanguage.googleapis.com" in u_low or vid == "gemini":
		return "🆓 Бесплатный ключ БЕЗ привязки карты (Google AI Studio: до 15 RPM / 1 000–1 500 запр./сутки на Flash) · Получить ключ → https://aistudio.google.com/apikey"
	if "openrouter.ai" in u_low or vid == "openrouter":
		return "🆓 Бесплатный ключ БЕЗ привязки карты (модели :free, 20 RPM / 50 запр./сутки) · Получить ключ → https://openrouter.ai/keys"
	if "api.groq.com" in u_low or vid == "groq":
		return "🆓 Бесплатный ключ БЕЗ привязки карты (Groq Free Tier: ~30 RPM, очень быстрый ответ) · Получить ключ → https://console.groq.com/keys"
	return ""

static func get_vendor_limit_hint_short(v: Dictionary) -> String:
	var vid: String = str(v.get("id", ""))
	var v_url: String = str(v.get("base_url", ""))
	if is_llm7_vendor_fields(vid, v_url):
		if has_non_public_key(v):
			return "🔑 Ключ LLM7 AI подключён"
		return "🔑 Нужен ключ/баланс LLM7 (анонимный пул перегружен)"
	if is_pollinations_vendor_fields(vid, v_url):
		return "🟢 Без ключа · openai-fast, ~1 запрос / 45 сек"
	if is_opencode_vendor_fields(vid, v_url):
		if has_non_public_key(v):
			return "🆓 Персональный ключ OpenCode · Модели *-free и big-pickle"
		return "🔑 Нужен ключ с opencode.ai/auth (вне OpenCode CLI)"
	if is_z_ai_vendor_fields(vid, v_url):
		return "ℹ️ GLM-*-Flash бесплатны с ключом Z.AI · До 5 потоков"
	return ""

static func is_free_model_by_id(vid: String, v_url: String, model_name: String) -> bool:
	var m: String = model_name.strip_edges().to_lower()
	if m == "":
		return false
	if is_llm7_vendor_fields(vid, v_url):
		for lm in LLM7_FREE_MODELS:
			if lm.to_lower() == m:
				return true
		return false
	if is_pollinations_vendor_fields(vid, v_url):
		return POLLINATIONS_FREE_MODELS.has(m)
	if is_opencode_vendor_fields(vid, v_url):
		var clean_oc: String = m.trim_prefix("opencode/")
		if OPENCODE_RETIRED_MODELS.has(clean_oc):
			return false
		return OPENCODE_FREE_MODELS.has(clean_oc) or clean_oc.ends_with("-free") or clean_oc == "big-pickle"
	if m.ends_with(":free") or m.ends_with("-free") or m == "big-pickle" or m == "opencode/big-pickle":
		return true
	if is_z_ai_vendor_fields(vid, v_url):
		if Z_AI_FREE_MODELS.has(m):
			return true
		if ("glm-" in m) and ("flash" in m) and not ("flashx" in m):
			return true
	return false

static func is_free_model(v: Dictionary, model_name: String) -> bool:
	return is_free_model_by_id(str(v.get("id", "")), str(v.get("base_url", "")), model_name)

static func merge_known_models(v: Dictionary, raw_models: Array) -> Array[String]:
	var clean_list: Array[String] = []
	var vid: String = str(v.get("id", ""))
	var v_url: String = str(v.get("base_url", ""))
	var has_key: bool = has_non_public_key(v)
	if is_z_ai_vendor(v):
		for fm in Z_AI_FREE_MODELS:
			if not clean_list.has(fm):
				clean_list.append(fm)
		for m in raw_models:
			var s_z: String = str(m).strip_edges()
			if s_z != "" and not clean_list.has(s_z):
				clean_list.append(s_z)
		return clean_list
	elif is_opencode_vendor(v):
		for m in raw_models:
			var s_oc: String = str(m).strip_edges().trim_prefix("opencode/")
			if s_oc == "" or OPENCODE_RETIRED_MODELS.has(s_oc.to_lower()):
				continue
			if is_free_model_by_id(vid, v_url, s_oc) and not clean_list.has(s_oc):
				clean_list.append(s_oc)
		for fm in OPENCODE_FREE_MODELS:
			if not clean_list.has(fm):
				clean_list.append(fm)
		# Платные модели OpenCode Zen добавляем ТОЛЬКО если указан непубличный API-ключ
		if has_key:
			for m in raw_models:
				var s_paid: String = str(m).strip_edges().trim_prefix("opencode/")
				if s_paid != "" and not OPENCODE_RETIRED_MODELS.has(s_paid.to_lower()) and not clean_list.has(s_paid):
					clean_list.append(s_paid)
		return clean_list
	elif is_llm7_vendor(v):
		for fm in LLM7_FREE_MODELS:
			if not clean_list.has(fm):
				clean_list.append(fm)
		if has_key:
			for m in raw_models:
				var s_l: String = str(m).strip_edges()
				if s_l != "" and not clean_list.has(s_l):
					clean_list.append(s_l)
		return clean_list
	elif is_pollinations_vendor(v):
		for fm in POLLINATIONS_FREE_MODELS:
			if not clean_list.has(fm):
				clean_list.append(fm)
		if has_key:
			for m in raw_models:
				var s_p: String = str(m).strip_edges()
				if s_p == "":
					continue
				if not clean_list.has(s_p):
					clean_list.append(s_p)
		return clean_list
	for m in raw_models:
		var s: String = str(m).strip_edges()
		if s != "" and not clean_list.has(s):
			clean_list.append(s)
	return clean_list

func get_display_models_for_vendor(v: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if v.is_empty():
		return out
	var has_key: bool = has_non_public_key(v)
	# Провайдеры, которым обязательно нужен непубличный API-ключ, без ключа не показывают модели
	if vendor_requires_private_key(v) and not has_key:
		return out
	var vid: String = str(v.get("id", ""))
	var models_var: Variant = v.get("models", [])
	if not (models_var is Array):
		return out
	var is_oc: bool = is_opencode_vendor(v)
	var is_poll: bool = is_pollinations_vendor(v)
	var is_l7: bool = is_llm7_vendor(v)
	for m_var in (models_var as Array):
		var ms: String = str(m_var).strip_edges()
		if ms == "":
			continue
		var st: String = get_model_status(vid, ms)
		if st == "unavailable":
			continue
		if is_oc:
			if OPENCODE_RETIRED_MODELS.has(ms.to_lower()):
				continue
			# Без непубличного ключа платные модели OpenCode Zen и модели, требующие CLI-авторизацию, не показываем
			if not has_key and (not is_free_model(v, ms) or st != "ok"):
				continue
		elif is_l7 and not has_key:
			if not is_free_model(v, ms):
				continue
		elif is_poll and not has_key:
			if POLLINATIONS_KEY_ONLY_MODELS.has(ms.to_lower()) or not is_free_model(v, ms):
				continue
		if not out.has(ms):
			out.append(ms)
	return out

static func is_local_url(url: String) -> bool:
	var s: String = url.strip_edges().to_lower()
	if s.begins_with("https://"):
		s = s.substr(8)
	elif s.begins_with("http://"):
		s = s.substr(7)
	var slash_idx: int = s.find("/")
	if slash_idx != -1:
		s = s.substr(0, slash_idx)
	var host: String = s
	if host.begins_with("["):
		var br: int = host.find("]")
		if br != -1:
			host = host.substr(1, br - 1)
	else:
		var colon: int = host.find(":")
		if colon != -1:
			host = host.substr(0, colon)
	return host == "localhost" or host == "::1" or host == "0.0.0.0" or host.begins_with("127.") or host.begins_with("192.168.") or host.begins_with("10.") or host.begins_with("172.") or host.ends_with(".local")

static func default_timeout_for_url(url: String) -> int:
	return DEFAULT_LOCAL_TIMEOUT_SEC if is_local_url(url) else DEFAULT_CLOUD_TIMEOUT_SEC

func _default_vendors() -> Array[Dictionary]:
	var oc_tok: String = detect_local_opencode_token()
	return [
		{
			"id": "pollinations_free",
			"name": "Pollinations AI (🆓 Бесплатно без ключа)",
			"protocol": "openai",
			"base_url": "https://text.pollinations.ai/openai",
			"auth_token": "",
			"enabled": true,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": POLLINATIONS_FREE_MODELS.duplicate()
		},
		{
			"id": "llm7_free",
			"name": "LLM7 AI (🔑 Ключ/баланс)",
			"protocol": "openai",
			"base_url": "https://api.llm7.io/v1",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": LLM7_FREE_MODELS.duplicate()
		},
		{
			"id": "opencode_free",
			"name": "OpenCode Zen (🔑 Ключ OpenCode)",
			"protocol": "openai",
			"base_url": "https://opencode.ai/zen/v1",
			"auth_token": oc_tok,
			"enabled": (oc_tok != ""),
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": OPENCODE_FREE_MODELS.duplicate()
		},
		{
			"id": "ollama_local",
			"name": "Ollama (Локальный)",
			"protocol": "ollama",
			"base_url": "http://localhost:11434/v1",
			"auth_token": "",
			"enabled": true,
			"safe_12b_mode": true,
			"timeout_sec": DEFAULT_LOCAL_TIMEOUT_SEC,
			"models": ["gemma4:12b", "qwen3:14b"]
		},
		{
			"id": "gemini",
			"name": "Google Gemini",
			"protocol": "gemini",
			"base_url": "https://generativelanguage.googleapis.com",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": ["gemini-2.5-flash", "gemini-flash-lite-latest", "gemini-2.5-pro"]
		},
		{
			"id": "openrouter",
			"name": "OpenRouter",
			"protocol": "openai",
			"base_url": "https://openrouter.ai/api/v1",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": []
		},
		{
			"id": "deepseek",
			"name": "DeepSeek",
			"protocol": "openai",
			"base_url": "https://api.deepseek.com/v1",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": ["deepseek-chat", "deepseek-reasoner"]
		},
		{
			"id": "z_ai",
			"name": "Z.AI / Zhipu GLM (🆓 Free Flash)",
			"protocol": "openai",
			"base_url": "https://api.z.ai/api/paas/v4",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": Z_AI_FREE_MODELS.duplicate()
		},
		{
			"id": "groq",
			"name": "Groq Cloud",
			"protocol": "openai",
			"base_url": "https://api.groq.com/openai/v1",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": ["llama-3.3-70b-versatile", "qwen-qwq-32b"]
		},
		{
			"id": "mistral",
			"name": "Mistral AI",
			"protocol": "openai",
			"base_url": "https://api.mistral.ai/v1",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": ["mistral-small-latest", "mistral-large-latest", "codestral-latest"]
		},
		{
			"id": "together",
			"name": "Together AI",
			"protocol": "openai",
			"base_url": "https://api.together.xyz/v1",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": ["meta-llama/Llama-3.3-70B-Instruct-Turbo", "deepseek-ai/DeepSeek-R1"]
		},
		{
			"id": "lmstudio_local",
			"name": "LM Studio (Локальный)",
			"protocol": "openai",
			"base_url": "http://localhost:1234/v1",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": true,
			"timeout_sec": DEFAULT_LOCAL_TIMEOUT_SEC,
			"models": []
		},
		{
			"id": "llama_swap_local",
			"name": "llama-swap / llama.cpp (Локальный)",
			"protocol": "openai",
			"base_url": "http://127.0.0.1:8080/v1",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_LOCAL_TIMEOUT_SEC,
			"models": []
		}
	]

func get_enabled_vendors() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for v in vendors:
		if bool(v.get("enabled", false)):
			list.append(v)
	return list

func get_vendor_by_id(vid: String) -> Dictionary:
	for v in vendors:
		if str(v.get("id", "")) == vid:
			return v
	return {}

func get_active_vendor() -> Dictionary:
	var v: Dictionary = get_vendor_by_id(active_vendor_id)
	if not v.is_empty():
		return v
	var en: Array[Dictionary] = get_enabled_vendors()
	if en.size() > 0:
		return en[0]
	if vendors.size() > 0:
		return vendors[0]
	return {}

func find_vendor_by_url(url: String) -> Dictionary:
	var target: String = url.strip_edges().rstrip("/").to_lower()
	if target == "":
		return {}
	for v in vendors:
		if str(v.get("base_url", "")).strip_edges().rstrip("/").to_lower() == target:
			return v
	return {}

func _resolve_vendor_key_matches(stored_key: String, query_key: String) -> bool:
	if stored_key == query_key:
		return true
	var v_by_id: Dictionary = get_vendor_by_id(query_key)
	if not v_by_id.is_empty():
		var v_url: String = str(v_by_id.get("base_url", "")).strip_edges().rstrip("/").to_lower()
		if v_url != "" and stored_key.strip_edges().rstrip("/").to_lower() == v_url:
			return true
	var v_by_stored: Dictionary = get_vendor_by_id(stored_key)
	if not v_by_stored.is_empty():
		var s_url: String = str(v_by_stored.get("base_url", "")).strip_edges().rstrip("/").to_lower()
		if s_url != "" and query_key.strip_edges().rstrip("/").to_lower() == s_url:
			return true
	return false

func ensure_vendor_from_api(url: String, proto: String, token: String, model: String, models_list: Array = [], timeout_sec: int = 0) -> void:
	var clean_url: String = url.strip_edges()
	if clean_url == "":
		return
	var existing: Dictionary = find_vendor_by_url(clean_url)
	if not existing.is_empty():
		var vid: String = str(existing.get("id", ""))
		existing["enabled"] = true
		if token.strip_edges() != "" and str(existing.get("auth_token", "")).strip_edges() == "":
			existing["auth_token"] = token.strip_edges()
		if not existing.has("timeout_sec") or int(existing.get("timeout_sec", 0)) < 15:
			existing["timeout_sec"] = timeout_sec if timeout_sec >= 15 else default_timeout_for_url(clean_url)
		if models_list.size() > 0:
			existing["models"] = merge_known_models(existing, models_list)
		elif model != "" and existing.has("models") and existing["models"] is Array and not (existing["models"] as Array).has(model):
			(existing["models"] as Array).insert(0, model)
		active_vendor_id = vid
		if model != "":
			active_model = model
			add_recent_model(vid, model, false)
		save_config()
		return
	var detected_proto: String = proto if (proto != "" and proto != "auto") else "openai"
	var low_u: String = clean_url.to_lower()
	if "generativelanguage.googleapis.com" in low_u:
		detected_proto = "gemini"
	elif "api.anthropic.com" in low_u:
		detected_proto = "anthropic"
	elif "openai.azure.com" in low_u or "cognitiveservices.azure.com" in low_u or "services.ai.azure.com" in low_u:
		detected_proto = "azure-openai"
	elif low_u.ends_with("/responses"):
		detected_proto = "openai-responses"
	elif ":11434" in low_u or "ollama" in low_u:
		detected_proto = "ollama"
	var new_id: String = "custom_" + str(Time.get_ticks_msec())
	var m_arr: Array = models_list.duplicate() if models_list.size() > 0 else ([model] if model != "" else [])
	var eff_timeout: int = timeout_sec if timeout_sec >= 15 else default_timeout_for_url(clean_url)
	vendors.append({
		"id": new_id,
		"name": clean_url.replace("https://", "").replace("http://", "").split("/")[0],
		"protocol": detected_proto,
		"base_url": clean_url,
		"auth_token": token.strip_edges(),
		"enabled": true,
		"safe_12b_mode": detected_proto == "ollama" or is_local_url(clean_url),
		"timeout_sec": eff_timeout,
		"models": m_arr
	})
	active_vendor_id = new_id
	if model != "":
		active_model = model
		add_recent_model(new_id, model, false)
	save_config()

func toggle_vendor(vid: String, is_enabled: bool) -> void:
	for v in vendors:
		if str(v.get("id", "")) == vid:
			v["enabled"] = is_enabled
			break
	save_config()

func update_vendor(vid: String, fields: Dictionary) -> void:
	for v in vendors:
		if str(v.get("id", "")) == vid:
			for k in fields.keys():
				v[k] = fields[k]
			break
	save_config()

func set_vendor_models(vid: String, models_arr: Array) -> void:
	var target: Dictionary = get_vendor_by_id(vid)
	var clean_list: Array[String] = merge_known_models(target, models_arr)
	update_vendor(vid, {"models": clean_list})

func add_custom_vendor(v_name: String, base_url: String, protocol: String = "openai") -> String:
	var vid: String = "custom_" + str(Time.get_unix_time_from_system()) + "_" + str(vendors.size())
	vendors.append({
		"id": vid,
		"name": v_name,
		"protocol": protocol,
		"base_url": base_url,
		"auth_token": "",
		"enabled": true,
		"safe_12b_mode": is_local_url(base_url),
		"timeout_sec": default_timeout_for_url(base_url),
		"models": []
	})
	save_config()
	return vid

func get_builtin_vendor_ids() -> Array[String]:
	var ids: Array[String] = []
	for def_v in _default_vendors():
		var did: String = str(def_v.get("id", "")).strip_edges()
		if did != "" and not ids.has(did):
			ids.append(did)
	return ids

func is_builtin_vendor_id(vid: String) -> bool:
	return get_builtin_vendor_ids().has(vid.strip_edges())

func get_missing_default_presets_count() -> int:
	var missing: int = 0
	for def_v in _default_vendors():
		var did: String = str(def_v.get("id", "")).strip_edges()
		if did != "" and get_vendor_by_id(did).is_empty():
			missing += 1
	return missing

func restore_default_presets() -> int:
	var restored: int = 0
	var defaults: Array[Dictionary] = _default_vendors()
	for idx in range(defaults.size()):
		var def_v: Dictionary = defaults[idx]
		var def_id: String = str(def_v.get("id", "")).strip_edges()
		if def_id == "":
			continue
		if deleted_builtin_ids.has(def_id):
			deleted_builtin_ids.erase(def_id)
		if get_vendor_by_id(def_id).is_empty():
			vendors.insert(mini(idx, vendors.size()), def_v)
			restored += 1
	deleted_builtin_ids.clear()
	if active_vendor_id == "" and vendors.size() > 0:
		var poll_v: Dictionary = get_vendor_by_id("pollinations_free")
		if not poll_v.is_empty() and bool(poll_v.get("enabled", false)):
			active_vendor_id = "pollinations_free"
			active_model = "openai-fast"
		else:
			var en_list: Array[Dictionary] = get_enabled_vendors()
			var fallback_v: Dictionary = en_list[0] if en_list.size() > 0 else vendors[0]
			active_vendor_id = str(fallback_v.get("id", ""))
			var disp: Array[String] = get_display_models_for_vendor(fallback_v)
			active_model = disp[0] if disp.size() > 0 else ""
	save_config()
	return restored

func remove_vendor(vid: String) -> bool:
	var clean_vid: String = vid.strip_edges()
	if clean_vid == "":
		return false
	var removed: bool = false
	for i in range(vendors.size()):
		if str(vendors[i].get("id", "")) == clean_vid:
			vendors.remove_at(i)
			removed = true
			break
	if not removed:
		return false
	if is_builtin_vendor_id(clean_vid) and not deleted_builtin_ids.has(clean_vid):
		deleted_builtin_ids.append(clean_vid)
	if active_vendor_id == clean_vid:
		var en_list: Array[Dictionary] = get_enabled_vendors()
		var next_v: Dictionary = {}
		if en_list.size() > 0:
			next_v = en_list[0]
		elif vendors.size() > 0:
			next_v = vendors[0]
		if not next_v.is_empty():
			active_vendor_id = str(next_v.get("id", ""))
			var next_models: Array[String] = get_display_models_for_vendor(next_v)
			active_model = next_models[0] if next_models.size() > 0 else ""
		else:
			active_vendor_id = ""
			active_model = ""
	save_config()
	return true

func add_recent_model(vid: String, model_name: String, do_save: bool = true) -> void:
	var clean_m: String = model_name.strip_edges()
	if vid.strip_edges() == "" or clean_m == "":
		return
	for i in range(recent_models.size() - 1, -1, -1):
		if str(recent_models[i].get("vendor_id", "")) == vid and str(recent_models[i].get("model", "")) == clean_m:
			recent_models.remove_at(i)
	recent_models.insert(0, {"vendor_id": vid, "model": clean_m})
	while recent_models.size() > MAX_RECENT_MODELS:
		recent_models.pop_back()
	if do_save:
		save_config()

func set_active(vid: String, model_name: String) -> void:
	if vid.strip_edges() != "":
		active_vendor_id = vid.strip_edges()
	var clean_m: String = model_name.strip_edges()
	if clean_m != "":
		active_model = clean_m
		add_recent_model(active_vendor_id, clean_m, false)
	save_config()

func toggle_favorite(vid_or_url: String, model_name: String) -> bool:
	var canonical_id: String = vid_or_url
	var by_url: Dictionary = find_vendor_by_url(vid_or_url)
	if not by_url.is_empty():
		canonical_id = str(by_url.get("id", vid_or_url))
	for i in range(favorites.size() - 1, -1, -1):
		var f_vid: String = str(favorites[i].get("vendor_id", ""))
		if _resolve_vendor_key_matches(f_vid, canonical_id) and str(favorites[i].get("model", "")) == model_name:
			favorites.remove_at(i)
			save_config()
			return false
	favorites.append({"vendor_id": canonical_id, "model": model_name})
	save_config()
	return true

func is_favorite(vid_or_url: String, model_name: String) -> bool:
	for f in favorites:
		if _resolve_vendor_key_matches(str(f.get("vendor_id", "")), vid_or_url) and str(f.get("model", "")) == model_name:
			return true
	return false

func get_favorite_entries_for_enabled() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	var seen: Dictionary = {}
	var enabled_list: Array[Dictionary] = get_enabled_vendors()
	for f in favorites:
		var f_key: String = str(f.get("vendor_id", ""))
		var f_model: String = str(f.get("model", "")).strip_edges()
		if f_model == "":
			continue
		for v in enabled_list:
			var vid: String = str(v.get("id", ""))
			if not _resolve_vendor_key_matches(f_key, vid):
				continue
			var allowed: Array[String] = get_display_models_for_vendor(v)
			if not allowed.has(f_model):
				continue
			var dedup: String = vid + "::" + f_model
			if seen.has(dedup):
				continue
			seen[dedup] = true
			res.append({"vendor": v, "model": f_model})
			break
	return res

func get_recent_entries_for_enabled() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	var seen: Dictionary = {}
	var enabled_list: Array[Dictionary] = get_enabled_vendors()
	for r in recent_models:
		var r_key: String = str(r.get("vendor_id", ""))
		var r_model: String = str(r.get("model", "")).strip_edges()
		if r_model == "":
			continue
		for v in enabled_list:
			var vid: String = str(v.get("id", ""))
			if not _resolve_vendor_key_matches(r_key, vid):
				continue
			var allowed: Array[String] = get_display_models_for_vendor(v)
			if not allowed.has(r_model):
				continue
			var dedup: String = vid + "::" + r_model
			if seen.has(dedup):
				continue
			seen[dedup] = true
			res.append({"vendor": v, "model": r_model})
			break
	return res

var remote_readonly: bool = false

func export_remote_workspace_view() -> Dictionary:
	var safe_v: Array = []
	for v in vendors:
		if not (v is Dictionary):
			continue
		var vd: Dictionary = v as Dictionary
		var clean: Dictionary = {
			"id": str(vd.get("id", "")),
			"name": str(vd.get("name", "")),
			"base_url": str(vd.get("base_url", "")),
			"protocol": str(vd.get("protocol", "openai")),
			"enabled": bool(vd.get("enabled", true)),
			"models": (vd.get("models", []) as Array).duplicate(true) if vd.get("models", []) is Array else [],
			"has_key": has_non_public_key(vd),
			"auth_token": "__remote_host__" if has_non_public_key(vd) else ""
		}
		safe_v.append(clean)
	return {
		"vendors": safe_v,
		"favorites": favorites.duplicate(true),
		"recent_models": recent_models.duplicate(true),
		"active_vendor_id": active_vendor_id,
		"active_model": active_model,
		"model_status": model_status.duplicate(true)
	}

func backup_local_workspace_view() -> Dictionary:
	return {
		"vendors": vendors.duplicate(true),
		"favorites": favorites.duplicate(true),
		"recent_models": recent_models.duplicate(true),
		"active_vendor_id": active_vendor_id,
		"active_model": active_model,
		"model_status": model_status.duplicate(true)
	}

func apply_remote_workspace_view(data: Dictionary) -> void:
	remote_readonly = true
	vendors.clear()
	var rv: Variant = data.get("vendors", [])
	if rv is Array:
		for item in (rv as Array):
			if item is Dictionary:
				vendors.append((item as Dictionary).duplicate(true))
	favorites.clear()
	var rf: Variant = data.get("favorites", [])
	if rf is Array:
		for item in (rf as Array):
			if item is Dictionary:
				favorites.append((item as Dictionary).duplicate(true))
	recent_models.clear()
	var rr: Variant = data.get("recent_models", [])
	if rr is Array:
		for item in (rr as Array):
			if item is Dictionary:
				recent_models.append((item as Dictionary).duplicate(true))
	active_vendor_id = str(data.get("active_vendor_id", ""))
	active_model = str(data.get("active_model", ""))
	var rms: Variant = data.get("model_status", {})
	if rms is Dictionary:
		model_status = (rms as Dictionary).duplicate(true)

func restore_local_workspace_view(backup: Dictionary) -> void:
	remote_readonly = false
	if backup.is_empty():
		return
	vendors.clear()
	for item in (backup.get("vendors", []) as Array):
		if item is Dictionary:
			vendors.append((item as Dictionary).duplicate(true))
	favorites.clear()
	for item in (backup.get("favorites", []) as Array):
		if item is Dictionary:
			favorites.append((item as Dictionary).duplicate(true))
	recent_models.clear()
	for item in (backup.get("recent_models", []) as Array):
		if item is Dictionary:
			recent_models.append((item as Dictionary).duplicate(true))
	active_vendor_id = str(backup.get("active_vendor_id", ""))
	active_model = str(backup.get("active_model", ""))
	var bms: Variant = backup.get("model_status", {})
	if bms is Dictionary:
		model_status = (bms as Dictionary).duplicate(true)

func save_config() -> void:
	if remote_readonly:
		return
	var data: Dictionary = {
		"vendors": vendors,
		"favorites": favorites,
		"recent_models": recent_models,
		"active_vendor_id": active_vendor_id,
		"active_model": active_model,
		"deleted_builtin_ids": deleted_builtin_ids,
	}
	var f: FileAccess = FileAccess.open(VENDORS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  "))

func load_config() -> void:
	# По умолчанию отмечаем проверенные безключевые модели Pollinations как доступные (🟢)
	for pm in POLLINATIONS_FREE_MODELS:
		set_model_status("pollinations_free", pm, "ok")
	deleted_builtin_ids.clear()
	if not FileAccess.file_exists(VENDORS_PATH):
		vendors = _default_vendors()
		active_vendor_id = "pollinations_free"
		active_model = "openai-fast"
		save_config()
		return
	var f: FileAccess = FileAccess.open(VENDORS_PATH, FileAccess.READ)
	if not f:
		vendors = _default_vendors()
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	var loaded_from_file: bool = false
	if parsed is Dictionary and parsed.has("vendors"):
		loaded_from_file = true
		vendors.clear()
		for v in parsed["vendors"]:
			if v is Dictionary:
				vendors.append(v)
		favorites.clear()
		for fav in parsed.get("favorites", []):
			if fav is Dictionary:
				favorites.append(fav)
		recent_models.clear()
		for rec in parsed.get("recent_models", []):
			if rec is Dictionary:
				recent_models.append(rec)
		var del_var: Variant = parsed.get("deleted_builtin_ids", [])
		if del_var is Array:
			for del_id in (del_var as Array):
				var ds: String = str(del_id).strip_edges()
				if ds != "" and not deleted_builtin_ids.has(ds):
					deleted_builtin_ids.append(ds)
		active_vendor_id = str(parsed.get("active_vendor_id", ""))
		active_model = str(parsed.get("active_model", ""))
	if not loaded_from_file:
		vendors = _default_vendors()
		active_vendor_id = "pollinations_free"
		active_model = "openai-fast"
		save_config()
		return
	if vendors.is_empty() and deleted_builtin_ids.is_empty():
		vendors = _default_vendors()
		active_vendor_id = "pollinations_free"
		active_model = "openai-fast"
		save_config()
		return
	var changed: bool = false
	var defaults: Array[Dictionary] = _default_vendors()
	for idx in range(defaults.size()):
		var def_v: Dictionary = defaults[idx]
		var def_id: String = str(def_v["id"])
		if deleted_builtin_ids.has(def_id):
			continue
		if get_vendor_by_id(def_id).is_empty():
			if def_id == "llm7_free" or def_id == "pollinations_free" or def_id == "opencode_free":
				vendors.insert(mini(idx, vendors.size()), def_v)
			else:
				vendors.append(def_v)
			changed = true
	for v in vendors:
		if not v.has("timeout_sec") or int(v.get("timeout_sec", 0)) < 15:
			v["timeout_sec"] = default_timeout_for_url(str(v.get("base_url", "")))
			changed = true
		if is_opencode_vendor(v):
			var cur_tok: String = str(v.get("auth_token", "")).strip_edges()
			if cur_tok == "" or cur_tok.to_lower() == "public":
				var det_tok: String = detect_local_opencode_token()
				if cur_tok != det_tok:
					v["auth_token"] = det_tok
					changed = true
		if is_llm7_vendor(v) and not has_non_public_key(v):
			if bool(v.get("enabled", false)):
				v["enabled"] = false
				changed = true
			if str(v.get("name", "")) == "LLM7 AI (🆓 Бесплатно без ключа)":
				v["name"] = "LLM7 AI (🔑 Ключ/баланс)"
				changed = true
		if is_z_ai_vendor(v) or is_opencode_vendor(v) or is_pollinations_vendor(v) or is_llm7_vendor(v):
			var cur_models: Array = v.get("models", []) if v.get("models", []) is Array else []
			var merged_models: Array[String] = merge_known_models(v, cur_models)
			if merged_models != cur_models:
				v["models"] = merged_models
				changed = true
	# Если выбранная модель или провайдер недоступны, аккуратно выбираем доступный включённый провайдер, не воскрешая удалённые пресеты
	var act_v: Dictionary = get_vendor_by_id(active_vendor_id)
	var allowed_act: Array[String] = get_display_models_for_vendor(act_v)
	if act_v.is_empty() or not bool(act_v.get("enabled", false)) or not allowed_act.has(active_model):
		if not act_v.is_empty() and bool(act_v.get("enabled", false)) and not allowed_act.is_empty():
			active_model = allowed_act[0]
			changed = true
		else:
			var picked: bool = false
			var poll_v: Dictionary = get_vendor_by_id("pollinations_free")
			if not poll_v.is_empty() and bool(poll_v.get("enabled", false)):
				active_vendor_id = "pollinations_free"
				active_model = "openai-fast"
				picked = true
				changed = true
			if not picked:
				for en_v in get_enabled_vendors():
					var en_models: Array[String] = get_display_models_for_vendor(en_v)
					if not en_models.is_empty():
						active_vendor_id = str(en_v.get("id", ""))
						active_model = en_models[0]
						picked = true
						changed = true
						break
			if not picked and act_v.is_empty():
				if vendors.size() > 0:
					var first_v: Dictionary = vendors[0]
					active_vendor_id = str(first_v.get("id", ""))
					var first_m: Array[String] = get_display_models_for_vendor(first_v)
					active_model = first_m[0] if not first_m.is_empty() else ""
				else:
					active_vendor_id = ""
					active_model = ""
				changed = true
	if changed:
		save_config()

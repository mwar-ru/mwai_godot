class_name VendorManager
extends RefCounted

const VENDORS_PATH := "user://vendors.json"
const DEFAULT_LOCAL_TIMEOUT_SEC: int = 300
const DEFAULT_CLOUD_TIMEOUT_SEC: int = 120

var vendors: Array[Dictionary] = []
var favorites: Array[Dictionary] = []
var active_vendor_id: String = "ollama_local"
var active_model: String = "gemma4:12b"

func _init() -> void:
	load_config()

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
	return [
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
			"id": "groq",
			"name": "Groq",
			"protocol": "openai",
			"base_url": "https://api.groq.com/openai/v1",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": []
		},
		{
			"id": "openai",
			"name": "OpenAI",
			"protocol": "openai",
			"base_url": "https://api.openai.com/v1",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": ["gpt-4o-mini", "gpt-4o"]
		},
		{
			"id": "anthropic",
			"name": "Anthropic Claude",
			"protocol": "anthropic",
			"base_url": "https://api.anthropic.com",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"timeout_sec": DEFAULT_CLOUD_TIMEOUT_SEC,
			"models": ["claude-sonnet-4-20250514", "claude-3-5-haiku-latest"]
		}
	]

func get_enabled_vendors() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for v in vendors:
		if bool(v.get("enabled", false)):
			res.append(v)
	return res

func get_vendor_by_id(vid: String) -> Dictionary:
	for v in vendors:
		if str(v.get("id", "")) == vid:
			return v
	return {}

func find_vendor_by_url(url: String) -> Dictionary:
	var norm: String = url.strip_edges().rstrip("/").to_lower()
	if norm == "":
		return {}
	for v in vendors:
		var v_norm: String = str(v.get("base_url", "")).strip_edges().rstrip("/").to_lower()
		if v_norm == norm:
			return v
	return {}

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
			existing["models"] = models_list.duplicate()
		elif model != "" and existing.has("models") and existing["models"] is Array and not (existing["models"] as Array).has(model):
			(existing["models"] as Array).insert(0, model)
		active_vendor_id = vid
		if model != "":
			active_model = model
		save_config()
		return
	var detected_proto: String = proto if (proto != "" and proto != "auto") else "openai"
	if "generativelanguage.googleapis.com" in clean_url.to_lower():
		detected_proto = "gemini"
	elif "api.anthropic.com" in clean_url.to_lower():
		detected_proto = "anthropic"
	elif ":11434" in clean_url.to_lower() or "ollama" in clean_url.to_lower():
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
	var clean_list: Array[String] = []
	for m in models_arr:
		var s: String = str(m).strip_edges()
		if s != "" and not clean_list.has(s):
			clean_list.append(s)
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

func remove_vendor(vid: String) -> void:
	if vendors.size() <= 1:
		return
	for i in range(vendors.size()):
		if str(vendors[i].get("id", "")) == vid:
			vendors.remove_at(i)
			break
	if active_vendor_id == vid and vendors.size() > 0:
		active_vendor_id = str(vendors[0].get("id", ""))
	save_config()

func set_active(vid: String, model_name: String) -> void:
	active_vendor_id = vid
	if model_name.strip_edges() != "":
		active_model = model_name.strip_edges()
	save_config()

func toggle_favorite(vid_or_url: String, model_name: String) -> bool:
	for i in range(favorites.size()):
		if str(favorites[i].get("vendor_id", "")) == vid_or_url and str(favorites[i].get("model", "")) == model_name:
			favorites.remove_at(i)
			save_config()
			return false
	favorites.append({"vendor_id": vid_or_url, "model": model_name})
	save_config()
	return true

func is_favorite(vid_or_url: String, model_name: String) -> bool:
	for f in favorites:
		if str(f.get("vendor_id", "")) == vid_or_url and str(f.get("model", "")) == model_name:
			return true
	return false

func save_config() -> void:
	var data: Dictionary = {
		"vendors": vendors,
		"favorites": favorites,
		"active_vendor_id": active_vendor_id,
		"active_model": active_model,
	}
	var f: FileAccess = FileAccess.open(VENDORS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  "))

func load_config() -> void:
	if not FileAccess.file_exists(VENDORS_PATH):
		vendors = _default_vendors()
		save_config()
		return
	var f: FileAccess = FileAccess.open(VENDORS_PATH, FileAccess.READ)
	if not f:
		vendors = _default_vendors()
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary and parsed.has("vendors"):
		vendors.clear()
		for v in parsed["vendors"]:
			if v is Dictionary:
				vendors.append(v)
		favorites.clear()
		for fav in parsed.get("favorites", []):
			if fav is Dictionary:
				favorites.append(fav)
		active_vendor_id = str(parsed.get("active_vendor_id", "ollama_local"))
		active_model = str(parsed.get("active_model", "gemma4:12b"))
	if vendors.is_empty():
		vendors = _default_vendors()
	else:
		# Дополняем встроенные пресеты (например, Google Gemini) и timeout_sec, если их не было в v0.4.0
		var changed: bool = false
		for def_v in _default_vendors():
			if get_vendor_by_id(str(def_v["id"])).is_empty():
				vendors.append(def_v)
				changed = true
		for v in vendors:
			if not v.has("timeout_sec") or int(v.get("timeout_sec", 0)) < 15:
				v["timeout_sec"] = default_timeout_for_url(str(v.get("base_url", "")))
				changed = true
		if changed:
			save_config()

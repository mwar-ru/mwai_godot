class_name VendorManager
extends RefCounted

const VENDORS_PATH := "user://vendors.json"

var vendors: Array[Dictionary] = []
var favorites: Array[Dictionary] = [] # [{"vendor_id": "...", "model": "..."}]
var active_vendor_id: String = "ollama_local"
var active_model: String = "gemma4:12b"

func _init() -> void:
	load_config()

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
			"models": ["gemma4:12b", "qwen3:14b"]
		},
		{
			"id": "openrouter",
			"name": "OpenRouter",
			"protocol": "openai",
			"base_url": "https://openrouter.ai/api/v1",
			"auth_token": "",
			"enabled": false,
			"safe_12b_mode": false,
			"models": []
		}
	]

func get_enabled_vendors() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for v in vendors:
		if v.get("enabled", false):
			res.append(v)
	return res

func get_vendor_by_id(vid: String) -> Dictionary:
	for v in vendors:
		if v.get("id", "") == vid:
			return v
	return {}

func toggle_vendor(vid: String, is_enabled: bool) -> void:
	for v in vendors:
		if v.get("id", "") == vid:
			v["enabled"] = is_enabled
			break
	save_config()

func toggle_favorite(vid: String, model_name: String) -> bool:
	for i in range(favorites.size()):
		if favorites[i].get("vendor_id") == vid and favorites[i].get("model") == model_name:
			favorites.remove_at(i)
			save_config()
			return false
	favorites.append({"vendor_id": vid, "model": model_name})
	save_config()
	return true

func is_favorite(vid: String, model_name: String) -> bool:
	for f in favorites:
		if f.get("vendor_id") == vid and f.get("model") == model_name:
			return true
	return false

func select_model(vid: String, model_name: String, api: ApiClient) -> void:
	var v := get_vendor_by_id(vid)
	if v.is_empty():
		return
	active_vendor_id = vid
	active_model = model_name
	api.base_url = v.get("base_url", api.base_url)
	api.auth_token = v.get("auth_token", "")
	api.model_name = model_name
	save_config()

func save_config() -> void:
	var f := FileAccess.open(VENDORS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"vendors": vendors,
			"favorites": favorites,
			"active_vendor_id": active_vendor_id,
			"active_model": active_model
		}, "  "))

func load_config() -> void:
	if not FileAccess.file_exists(VENDORS_PATH):
		vendors = _default_vendors()
		favorites = [{"vendor_id": "ollama_local", "model": "gemma4:12b"}]
		return
	var f := FileAccess.open(VENDORS_PATH, FileAccess.READ)
	if not f:
		vendors = _default_vendors()
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary and parsed.get("vendors", []) is Array and parsed["vendors"].size() > 0:
		vendors.clear()
		for v in parsed["vendors"]:
			if v is Dictionary:
				vendors.append(v)
		favorites.clear()
		for fav in parsed.get("favorites", []):
			if fav is Dictionary:
				favorites.append(fav)
		active_vendor_id = str(parsed.get("active_vendor_id", vendors[0].get("id", "")))
		active_model = str(parsed.get("active_model", ""))
	else:
		vendors = _default_vendors()

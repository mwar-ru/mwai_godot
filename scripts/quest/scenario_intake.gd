class_name ScenarioIntake
extends RefCounted

static func analyze(setting_text: String) -> Dictionary:
	var text := setting_text.strip_edges()
	var lower := text.to_lower()
	var score := 0
	if text.length() >= 120: score += 15
	if text.length() >= 320: score += 20
	if text.length() >= 650: score += 20
	if "локац" in lower or "комнат" in lower or "сектор" in lower: score += 15
	if "инвентар" in lower or "предмет" in lower: score += 10
	if "цель" in lower or "финал" in lower or "концовк" in lower: score += 15
	if "hp" in lower or "дней" in lower or "кредит" in lower: score += 10

	var detail_level := "full_architect"
	if score >= 65:
		detail_level = "gap_fill"
	elif score >= 35:
		detail_level = "guided"

	var genre := "scifi"
	if "фэнтез" in lower or "цитадел" in lower or "маги" in lower:
		genre = "fantasy"
	elif "детектив" in lower or "нуар" in lower or "улик" in lower:
		genre = "noir"
	elif "арктик" in lower or "экспедиц" in lower or "ледник" in lower:
		genre = "expedition"

	var fields: Array[Dictionary] = [
		_make_field("hero_name", "Ваше имя / позывной", _extract(text, "(?i)(?:имя героя|ваше имя|рейнджер|герой)\s*[:—-]\s*([^\n,.]{2,28})")),
		_make_field("world_place", "Планета / Место действия", _extract(text, "(?i)(?:планет[аеы]|колони[яи]|цитадел[ьи]|станци[яи])\s*[:—-]?\s*[«"']?([^\n,.»"']{2,28})")),
		_make_field("ship_or_gear", "Корабль / Транспорт", _extract(text, "(?i)(?:корабл[ья]|шаттл|вездеход)\s*[:—-]?\s*[«"']?([^\n,.»"']{2,28})")),
		_make_field("antagonist", "Антагонист / Надзиратель", _extract(text, "(?i)(?:начальник|надзиратель|антагонист|противник)\s*[:—-]\s*([^\n,.]{2,28})")),
		_make_field("key_object", "Ключевой объект / Улика", _extract(text, "(?i)(?:артефакт|реликвия|компромат|улика)\s*[:—-]\s*([^\n,.]{2,28})")),
		_make_field("main_goal", "Главная цель", _extract(text, "(?i)(?:главная цель|цель)\s*[:—-]\s*([^\n.]{6,90})"))
	]

	return {
		"score": mini(100, score),
		"detail_level": detail_level,
		"genre": genre,
		"fields": fields.slice(0, 10)
	}

static func _make_field(key: String, label: String, val: String) -> Dictionary:
	return {"key": key, "label": label, "value": val, "prefilled": val != ""}

static func _extract(text: String, pattern: String) -> String:
	var re := RegEx.create_from_string(pattern)
	if re == null:
		return ""
	var m := re.search(text)
	return m.get_string(1).strip_edges() if m else ""

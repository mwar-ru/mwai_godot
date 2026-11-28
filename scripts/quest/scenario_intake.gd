class_name ScenarioIntake
extends RefCounted

static func analyze(text: String) -> Dictionary:
	var clean := text.strip_edges()
	var score := 0
	if clean.length() > 80:
		score += 15
	if clean.length() > 260:
		score += 20
	if clean.length() > 520:
		score += 15
	if clean.to_lower().contains("локац"):
		score += 18
	if clean.to_lower().contains("стат") or clean.to_lower().contains("hp"):
		score += 12
	if clean.to_lower().contains("цель"):
		score += 12
	if clean.to_lower().contains("инвентар"):
		score += 8

	var level := "full_architect"
	if score >= 68:
		level = "gap_fill"
	elif score >= 34:
		level = "guided"

	var fields: Array[Dictionary] = [
		_make_field("hero_name", "Ваше имя / позывной", _extract(clean, "(?i)(?:имя героя|ваше имя|рейнджер|герой)\\s*[:—-]\\s*([^\\n,.]{2,28})")),
		_make_field("world_place", "Планета / Место действия", _extract(clean, "(?i)(?:планет[аеы]|колони[яи]|цитадел[ьи]|станци[яи])\\s*[:—-]?\\s*[«\"']?([^\\n,.»\"']{2,28})")),
		_make_field("ship_or_gear", "Корабль / Транспорт", _extract(clean, "(?i)(?:корабл[ья]|шаттл|вездеход)\\s*[:—-]?\\s*[«\"']?([^\\n,.»\"']{2,28})")),
		_make_field("antagonist", "Антагонист / Надзиратель", _extract(clean, "(?i)(?:начальник|надзиратель|антагонист|противник)\\s*[:—-]\\s*([^\\n,.]{2,28})")),
		_make_field("key_object", "Ключевой объект / Улика", _extract(clean, "(?i)(?:артефакт|реликвия|компромат|улика)\\s*[:—-]\\s*([^\\n,.]{2,28})")),
		_make_field("main_goal", "Главная цель", _extract(clean, "(?i)(?:главная цель|цель)\\s*[:—-]\\s*([^\\n.]{6,90})")),
	]
	return {"score": mini(100, score), "level": level, "fields": fields}

static func _make_field(k: String, lbl: String, val: String) -> Dictionary:
	return {"key": k, "label": lbl, "value": val, "prefilled": not val.is_empty()}

static func _extract(text: String, pattern: String) -> String:
	var re := RegEx.create_from_string(pattern)
	if re == null:
		return ""
	var m := re.search(text)
	return m.get_string(1).strip_edges() if m else ""

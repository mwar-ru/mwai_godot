class_name RuDeclension
extends RefCounted

## Предзаготовленные падежи и предложные формы для скриптованных словосочетаний
const BUILTIN_LEXICON := {
	"камера №412": {"nom": "камера №412", "gen": "камеры №412", "acc": "камеру №412", "to": "в камеру №412", "in": "в камере №412", "from": "из камеры №412"},
	"прогулочный двор": {"nom": "прогулочный двор", "gen": "прогулочного двора", "acc": "прогулочный двор", "to": "в прогулочный двор", "in": "в прогулочном дворе", "from": "из прогулочного двора"},
	"столовая": {"nom": "столовая", "gen": "столовой", "acc": "столовую", "to": "в столовую", "in": "в столовой", "from": "из столовой"},
	"промзона": {"nom": "промзона", "gen": "промзоны", "acc": "промзону", "to": "в промзону", "in": "в промзоне", "from": "из промзоны"},
	"тюремная библиотека": {"nom": "тюремная библиотека", "gen": "тюремной библиотеки", "acc": "тюремную библиотеку", "to": "в тюремную библиотеку", "in": "в тюремной библиотеке", "from": "из тюремной библиотеки"},
	"медблок": {"nom": "медблок", "gen": "медблока", "acc": "медблок", "to": "в медблок", "in": "в медблоке", "from": "из медблока"},
	"карцер": {"nom": "карцер", "gen": "карцера", "acc": "карцер", "to": "в карцер", "in": "в карцере", "from": "из карцера"},
	"кабинет начальника": {"nom": "кабинет начальника", "gen": "кабинета начальника", "acc": "кабинет начальника", "to": "в кабинет начальника", "in": "в кабинете начальника", "from": "из кабинета начальника"},
	"вентиляционный коллектор": {"nom": "вентиляционный коллектор", "gen": "вентиляционного коллектора", "acc": "вентиляционный коллектор", "to": "в вентиляционный коллектор", "in": "в вентиляционном коллекторе", "from": "из вентиляционного коллектора"},
	"схема вентиляции": {"nom": "схема вентиляции", "gen": "схемы вентиляции", "acc": "схему вентиляции", "ins": "схемой вентиляции"},
	"тюремная отмычка": {"nom": "тюремная отмычка", "gen": "тюремной отмычки", "acc": "тюремную отмычку", "ins": "тюремной отмычкой"},
	"стальной ломик": {"nom": "стальной ломик", "gen": "стального ломика", "acc": "стальной ломик", "ins": "стальным ломиком"},
	"лазерный резак": {"nom": "лазерный резак", "gen": "лазерного резака", "acc": "лазерный резак", "ins": "лазерным резаком"},
	"пропуск техперсонала": {"nom": "пропуск техперсонала", "gen": "пропуска техперсонала", "acc": "пропуск техперсонала", "ins": "пропуском техперсонала"},
	"компромат на коменданта": {"nom": "компромат на коменданта", "gen": "компромата на коменданта", "acc": "компромат на коменданта", "ins": "компроматом на коменданта"},
}

static func inflect(entity_name: String, form: String, custom_lexicon: Dictionary = {}) -> String:
	var clean := entity_name.strip_edges()
	if clean.is_empty():
		return ""
	var low := clean.to_lower()
	var entry: Dictionary = {}
	if custom_lexicon.has(clean):
		entry = custom_lexicon[clean]
	elif custom_lexicon.has(low):
		entry = custom_lexicon[low]
	elif BUILTIN_LEXICON.has(low):
		entry = BUILTIN_LEXICON[low]

	if not entry.is_empty():
		if entry.has(form):
			return str(entry[form])
		if form == "to":
			return "в " + str(entry.get("acc", entry.get("nom", clean)))
		if form == "in":
			return "в " + str(entry.get("prep", entry.get("nom", clean)))
		if form == "from":
			return "из " + str(entry.get("gen", entry.get("nom", clean)))
		return str(entry.get("nom", clean))

	if form == "to":
		return "в «%s»" % clean
	if form == "in":
		return "в «%s»" % clean
	if form == "from":
		return "из «%s»" % clean
	return "«%s»" % clean

static func format_move_label(target_loc: String, custom_lexicon: Dictionary = {}) -> String:
	return "Перейти " + inflect(target_loc, "to", custom_lexicon)

static func format_missing_item(required_item: String, custom_lexicon: Dictionary = {}) -> String:
	return "Для этого не хватает [предмет: %s]. Поищите нужную вещь в других помещениях." % inflect(required_item, "gen", custom_lexicon)

static func pluralize(value: int, one: String, few: String, many: String) -> String:
	var n := absi(value)
	var mod100 := n % 100
	var mod10 := n % 10
	var word := many
	if mod100 < 11 or mod100 > 19:
		if mod10 == 1:
			word = one
		elif mod10 >= 2 and mod10 <= 4:
			word = few
	return "%d %s" % [value, word]

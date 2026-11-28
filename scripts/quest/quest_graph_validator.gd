class_name QuestGraphValidator
extends RefCounted

static func validate_and_repair(
	world_graph: Dictionary,
	start_loc: String,
	inventory: Array,
	genre: String = "scifi"
) -> Array[String]:
	var fixes: Array[String] = []
	if world_graph.is_empty():
		world_graph[start_loc] = {
			"desc": _fallback_desc(start_loc, genre),
			"connections": [],
			"scripted_actions": [],
			"key_role": "start"
		}
		fixes.append("Создан стартовый узел (граф был пуст).")
		return fixes

	# 1. Двусторонняя связность и очистка полей
	for loc in world_graph.keys():
		var node: Dictionary = world_graph[loc]
		if not (node.get("connections") is Array): node["connections"] = []
		if not (node.get("scripted_actions") is Array): node["scripted_actions"] = []
		if str(node.get("desc", "")).strip_edges().length() < 12:
			node["desc"] = _fallback_desc(loc, genre)
			fixes.append("Заполнено описание: " + loc)
		for target in node["connections"].duplicate():
			if world_graph.has(target):
				if not world_graph[target].has("connections"):
					world_graph[target]["connections"] = []
				if not world_graph[target]["connections"].has(loc):
					world_graph[target]["connections"].append(loc)

	# 2. BFS-проверка связности и пришивание "островов"
	var reachable := _bfs(world_graph, start_loc, true)
	for loc in world_graph.keys():
		if not reachable.has(loc):
			var anchor: String = reachable[0]
			world_graph[anchor]["connections"].append(loc)
			world_graph[loc]["connections"].append(anchor)
			reachable = _bfs(world_graph, start_loc, true)
			fixes.append("Присоединена изолированная локация: " + loc)

	# 3. Защита от софтлоков по ключам (requires)
	var unlocked := _bfs(world_graph, start_loc, false)
	var obtainable: Array[String] = []
	for it in inventory:
		obtainable.append(str(it).strip_edges())
	for loc in unlocked:
		for act in world_graph[loc].get("scripted_actions", []):
			for add_it in act.get("inventory_add", []):
				obtainable.append(str(add_it).strip_edges())

	var required_keys: Array[String] = []
	for loc in world_graph.keys():
		var n: Dictionary = world_graph[loc]
		var r := str(n.get("requires", "")).strip_edges()
		if n.get("locked", false) and r != "" and not required_keys.has(r):
			required_keys.append(r)
		for act in n.get("scripted_actions", []):
			var ar := str(act.get("requires", "")).strip_edges()
			if ar != "" and not required_keys.has(ar):
				required_keys.append(ar)

	for key_item in required_keys:
		if not obtainable.has(key_item) and unlocked.size() > 0:
			var host_loc: String = unlocked[unlocked.size() - 1]
			world_graph[host_loc]["scripted_actions"].insert(0, {
				"text": "Обыскать тайник (" + key_item + ")",
				"preview": "Найти ключевой предмет",
				"narration": "Осматривая [локация: " + host_loc + "], вы находите [предмет: " + key_item + "].",
				"inventory_add": [key_item],
				"once": true
			})
			obtainable.append(key_item)
			fixes.append("Предотвращён софтлок: ключ '" + key_item + "' добавлен в " + host_loc)

	return fixes

static func _bfs(graph: Dictionary, start: String, ignore_locks: bool) -> Array[String]:
	var visited: Array[String] = [start]
	var queue: Array[String] = [start]
	while queue.size() > 0:
		var curr: String = queue.pop_front()
		for next in graph.get(curr, {}).get("connections", []):
			if not graph.has(next) or visited.has(next):
				continue
			if not ignore_locks and graph[next].get("locked", false):
				continue
			visited.append(next)
			queue.append(next)
	return visited

static func _fallback_desc(loc: String, genre: String) -> String:
	match genre:
		"fantasy":
			return "Пределы [локация: %s]. Старые каменные своды хранят следы недавних событий." % loc
		"noir":
			return "Уголок [локация: %s]. Сквозь запотевшее стекло пробивается тусклый свет ночных фонарей." % loc
		"expedition":
			return "Сектор [локация: %s]. За стенами воет ветер, а приборы едва слышно гудят." % loc
		_:
			return "Отсек [локация: %s]. Мягко гудят системы жизнеобеспечения, а аварийные лампы очерчивают коридор." % loc

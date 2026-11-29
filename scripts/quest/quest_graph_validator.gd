class_name QuestGraphValidator
extends RefCounted

static func validate_and_repair(
	world_graph: Dictionary,
	start_loc: String,
	initial_inventory: Array,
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
		fixes.append("EMPTY_GRAPH_RESCUED")
		return fixes

	if not world_graph.has(start_loc):
		start_loc = str(world_graph.keys()[0])
		fixes.append("START_NORMALIZED")

	# 1. Двусторонние связи
	for loc in world_graph.keys():
		var node: Dictionary = world_graph[loc]
		var conns: Array = node.get("connections", [])
		var valid: Array = []
		for c in conns:
			var target := str(c).strip_edges()
			if target != loc and world_graph.has(target) and not valid.has(target):
				valid.append(target)
		node["connections"] = valid

	for loc in world_graph.keys():
		for target in world_graph[loc].get("connections", []):
			if not world_graph[target]["connections"].has(loc):
				world_graph[target]["connections"].append(loc)

	# 2. BFS-связность: пришиваем все оторванные острова
	var reachable := _bfs(world_graph, start_loc, true)
	for loc in world_graph.keys():
		if not reachable.has(loc):
			var anchor := str(reachable[0])
			world_graph[anchor]["connections"].append(loc)
			world_graph[loc]["connections"].append(anchor)
			reachable = _bfs(world_graph, start_loc, true)
			fixes.append("ISLAND_CONNECTED:" + str(loc))

	# 3. Заполнение пустых описаний по жанру и очистка тегов в кнопках scripted_actions
	for loc in world_graph.keys():
		var node: Dictionary = world_graph[loc]
		if str(node.get("desc", "")).strip_edges().length() < 12:
			node["desc"] = _fallback_desc(str(loc), genre)
			fixes.append("DESC_FILLED:" + str(loc))
		for act in node.get("scripted_actions", []):
			if act is Dictionary:
				var a_dict: Dictionary = act
				if a_dict.has("text"):
					a_dict["text"] = CommonStyle.strip_entity_tags(str(a_dict["text"]))
				if a_dict.has("preview"):
					a_dict["preview"] = CommonStyle.strip_entity_tags(str(a_dict["preview"]))
				if a_dict.has("requires") and str(a_dict["requires"]).strip_edges() != "":
					a_dict["requires"] = CommonStyle.strip_entity_tags(str(a_dict["requires"]))

	# 4. Проверка отсутствия софтлоков по ключам
	var unlocked_nodes := _bfs(world_graph, start_loc, false)
	var obtainable := {}
	for item in initial_inventory:
		obtainable[str(item).strip_edges()] = true
	for loc in unlocked_nodes:
		for act in world_graph[loc].get("scripted_actions", []):
			if act is Dictionary:
				for add_item in act.get("inventory_add", []):
					obtainable[str(add_item).strip_edges()] = true

	var required_keys := {}
	for loc in world_graph.keys():
		var node: Dictionary = world_graph[loc]
		if node.get("locked", false) and str(node.get("requires", "")).strip_edges() != "":
			required_keys[str(node["requires"]).strip_edges()] = true
		for act in node.get("scripted_actions", []):
			if act is Dictionary and str(act.get("requires", "")).strip_edges() != "":
				required_keys[str(act["requires"]).strip_edges()] = true

	for key_item in required_keys.keys():
		if not obtainable.has(key_item):
			var host := str(unlocked_nodes[mini(1, unlocked_nodes.size() - 1)])
			var acts: Array = world_graph[host].get("scripted_actions", [])
			acts.push_front({
				"text": "Обыскать тайник в поисках " + RuDeclension.inflect(str(key_item), "gen"),
				"preview": "Найти необходимый предмет (" + RuDeclension.inflect(str(key_item), "nom") + ")",
				"narration": "В скрытой нише обнаруживается [предмет: " + RuDeclension.inflect(str(key_item), "nom") + "].",
				"inventory_add": [key_item],
				"once": true
			})
			world_graph[host]["scripted_actions"] = acts
			obtainable[key_item] = true
			fixes.append("SOFTLOCK_PREVENTED:" + str(key_item))

	return fixes

static func _bfs(graph: Dictionary, start: String, ignore_locks: bool) -> Array:
	var visited := [start]
	var queue := [start]
	while not queue.is_empty():
		var curr = queue.pop_front()
		for next in graph.get(curr, {}).get("connections", []):
			if not graph.has(next) or visited.has(next):
				continue
			if not ignore_locks and graph[next].get("locked", false):
				continue
			visited.append(next)
			queue.append(next)
	return visited

static func _fallback_desc(loc: String, genre: String) -> String:
	var loc_in := RuDeclension.inflect(loc, "in")
	match genre:
		"fantasy":
			return "Вы находитесь [локация: %s]. Каменные своды хранят запах дыма и сырости." % loc_in
		"noir":
			return "Вы находитесь [локация: %s]. Сквозь дождь пробивается тусклый свет фонарей." % loc_in
		"expedition":
			return "Вы находитесь [локация: %s]. Снаружи воет ледяной ветер, а приборы едва заметно гудят." % loc_in
		_:
			return "Вы находитесь [локация: %s]. Приглушённо гудят контуры жизнеобеспечения." % loc_in

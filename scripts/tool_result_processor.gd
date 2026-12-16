class_name ToolResultProcessor
extends RefCounted

const DIRECT_RESULT_LIMIT: int = 24000
const LARGE_PREVIEW_LIMIT: int = 3600
const TRACE_PREVIEW_LIMIT: int = 24000
const MAX_BUFFERED_RESULTS: int = 24

var _entries: Array[Dictionary] = []
var _seq: int = 0

func clear() -> void:
	_entries.clear()
	_seq = 0

static func is_local_data_call(server_id: String, tool_name: String) -> bool:
	var s: String = server_id.strip_edges().to_lower()
	var t: String = tool_name.strip_edges().to_lower()
	if t == "query_result" or t == "read_result" or t == "search_result" or t == "list_results":
		return true
	return s == "local" or s == "_local" or s == "data" or s == "buffer" or s == "builtin:data"

static func build_system_prompt() -> String:
	var bt: String = String.chr(96)
	var fence: String = bt + bt + bt
	var lines: Array[String] = [
		"ЛОКАЛЬНАЯ ОБРАБОТКА БОЛЬШИХ ОТВЕТОВ (БЕЗ ПОТЕРИ ДАННЫХ И БЕЗ ЛИШНИХ ТОКЕНОВ):",
		"Все ответы MCP/API/Веб сохраняются в локальном буфере ПОЛНОСТЬЮ (resultId: \"res_1\", \"res_2\", ...).",
		"Если ответ больше 24 000 симв., система НЕ обрезает его молча, а присылает структуру JSON, примеры элементов и resultId.",
		"НИКОГДА не делай вывод «запись не найдена», если ответ пришёл как превью буфера — сначала выполни локальный фильтр по resultId!",
		"",
		"Способ 1 (быстрее всего — если знаешь структуру ответа): добавь поле \"extract\" прямо в блок " + fence + "mcp_call" + fence + " (оно выполнится локально кодом поверх полного ответа и вернёт тебе только нужный фрагмент):",
		fence + "mcp_call",
		"{\"serverId\": \"<ID>\", \"tool\": \"list_users\", \"arguments\": {}, \"extract\": {\"path\": \"users\", \"where\": {\"id\": 4000}, \"fields\": [\"id\", \"name\", \"role\", \"group_id\"]}}",
		fence,
		"",
		"Способ 2 (по уже полученному resultId из буфера, 0 сетевых запросов):",
		fence + "mcp_call",
		"{\"serverId\": \"local\", \"tool\": \"query_result\", \"arguments\": {\"resultId\": \"res_1\", \"path\": \"users\", \"where\": {\"id\": 4000}, \"fields\": [\"id\", \"name\", \"role\"]}}",
		fence,
		"Поддерживаемые параметры extract / query_result:",
		"- path (string): путь к массиву/объекту через точку (напр. \"users\", \"data.items\", \"\" для корня). Если не указан — автопоиск основного массива.",
		"- where (object): фильтр по полям (включая вложенные \"a.b\" и операторы: $eq, $ne, $gt, $gte, $lt, $lte, $in, $nin, $contains, $icontains, $regex, $exists).",
		"- search (string): регистронезависимый поиск подстроки по всему элементу JSON или строкам текста.",
		"- regex (string): поиск по регулярному выражению.",
		"- fields (array) / excludeFields (array): оставить только нужные поля или убрать громоздкие (напр. photo, html, description).",
		"- sortBy (string) + sortOrder (\"asc\"|\"desc\"): сортировка найденных записей.",
		"- aggregate (object): точный расчёт кодом ({\"op\": \"count\"|\"sum\"|\"avg\"|\"min\"|\"max\"|\"group_count\"|\"group_sum\", \"field\": \"work_time\", \"groupBy\": \"user_id\"}).",
		"- offset (int) + limit (int): постраничное чтение массива (или символов текста при не-JSON ответе).",
		"- Также доступен {\"serverId\": \"local\", \"tool\": \"list_results\", \"arguments\": {}} для списка сохранённых буферов."
	]
	return "\n".join(lines)

func store(source: String, tool_name: String, raw_text: String) -> Dictionary:
	_seq += 1
	var rid: String = "res_%d" % _seq
	var parsed_info: Dictionary = _try_parse_json(raw_text)
	var entry: Dictionary = {
		"id": rid,
		"source": source,
		"tool": tool_name,
		"raw_text": raw_text,
		"is_json": bool(parsed_info.get("is_json", false)),
		"parsed_json": parsed_info.get("value", null)
	}
	_entries.append(entry)
	if _entries.size() > MAX_BUFFERED_RESULTS:
		_entries.remove_at(0)
	return entry

func get_entry(result_id: String) -> Dictionary:
	var clean: String = result_id.strip_edges()
	if clean == "":
		return _entries[_entries.size() - 1] if not _entries.is_empty() else {}
	for e in _entries:
		if str(e.get("id", "")) == clean:
			return e
	return {}

func list_summary() -> String:
	if _entries.is_empty():
		return "Буфер результатов пуст."
	var lines: Array[String] = []
	for e in _entries:
		var kind_s: String = "JSON" if bool(e.get("is_json", false)) else "Text"
		lines.append("- %s: [%s / %s] · %d симв. · %s" % [
			str(e.get("id", "")),
			str(e.get("source", "")),
			str(e.get("tool", "")),
			str(e.get("raw_text", "")).length(),
			kind_s
		])
	return "\n".join(lines)

func execute_local_call(tool_name: String, args: Dictionary) -> Dictionary:
	var clean_t: String = tool_name.strip_edges().to_lower()
	if clean_t == "list_results":
		return {"is_error": false, "output": list_summary()}
	var rid: String = str(args.get("resultId", args.get("result_id", args.get("id", "")))).strip_edges()
	var entry: Dictionary = get_entry(rid)
	if entry.is_empty():
		return {
			"is_error": true,
			"output": "Буфер \"%s\" не найден. Доступные буферы:\n%s" % [rid if rid != "" else "(последний)", list_summary()]
		}
	return {"is_error": false, "output": execute_query_on_entry(entry, args)}

static func strip_ansi_and_control(text: String) -> String:
	if text == "":
		return ""
	var cleaned: String = text.replace("\r\n", "\n").replace("\r", "\n")
	# Strip ANSI CSI (ESC[...m / cursor) and OSC (ESC]...BEL/ST) escape sequences cleanly
	if cleaned.find(String.chr(27)) >= 0:
		var re_csi: RegEx = RegEx.new()
		if re_csi.compile("\u001b\\[[0-9;?]*[ -/]*[@-~]") == OK:
			cleaned = re_csi.sub(cleaned, "", true)
		var re_osc: RegEx = RegEx.new()
		if re_osc.compile("\u001b\\][^\u0007\u001b]*(?:\u0007|\u001b\\\\)") == OK:
			cleaned = re_osc.sub(cleaned, "", true)
	var n: int = cleaned.length()
	var has_bad: bool = false
	for i in range(n):
		var cp: int = cleaned.unicode_at(i)
		if cp < 32 and cp != 9 and cp != 10:
			has_bad = true
			break
	if not has_bad:
		return cleaned
	var out_parts: PackedStringArray = PackedStringArray()
	var start_i: int = 0
	for i in range(n):
		var cp: int = cleaned.unicode_at(i)
		if cp < 32 and cp != 9 and cp != 10:
			if i > start_i:
				out_parts.append(cleaned.substr(start_i, i - start_i))
			start_i = i + 1
	if start_i < n:
		out_parts.append(cleaned.substr(start_i))
	return "".join(out_parts)

func format_tool_output(source: String, tool_name: String, raw_text: String, is_error: bool, extract_spec: Dictionary = {}) -> Dictionary:
	var cleaned_raw: String = strip_ansi_and_control(raw_text)
	var safe_raw: String = cleaned_raw if cleaned_raw != "" else "(пустой ответ)"
	var entry: Dictionary = store(source, tool_name, safe_raw)
	var rid: String = str(entry.get("id", "res_1"))
	var st_lbl: String = "ОШИБКА" if is_error else "OK"

	if not is_error and not extract_spec.is_empty():
		var extracted: String = execute_query_on_entry(entry, extract_spec)
		var hdr: String = "Результат [%s / %s] (%s, resultId=\"%s\", полный ответ %d симв. сохранён в буфере, применён локальный extract):" % [
			source, tool_name, st_lbl, rid, safe_raw.length()
		]
		return {
			"result_id": rid,
			"agent_text": hdr + "\n" + extracted,
			"trace_text": extracted + "\n\n[Полный ответ: %d симв., буфер: %s]" % [safe_raw.length(), rid],
			"was_truncated": false,
			"was_extracted": true
		}

	if safe_raw.length() <= DIRECT_RESULT_LIMIT:
		return {
			"result_id": rid,
			"agent_text": "Результат [%s / %s] (%s, resultId=\"%s\", %d симв.):\n%s" % [
				source, tool_name, st_lbl, rid, safe_raw.length(), safe_raw
			],
			"trace_text": safe_raw,
			"was_truncated": false,
			"was_extracted": false
		}

	if bool(entry.get("is_json", false)):
		var parsed_val: Variant = entry.get("parsed_json", null)
		var minified: String = JSON.stringify(parsed_val)
		if minified.length() <= DIRECT_RESULT_LIMIT:
			var tr_txt: String = safe_raw if safe_raw.length() <= TRACE_PREVIEW_LIMIT else (
				safe_raw.substr(0, TRACE_PREVIEW_LIMIT) + "\n\n… [показаны первые %d из %d симв., ИИ получил 100%% данных в сжатом JSON]" % [TRACE_PREVIEW_LIMIT, safe_raw.length()]
			)
			return {
				"result_id": rid,
				"agent_text": "Результат [%s / %s] (%s, resultId=\"%s\", полный JSON сжат %d→%d симв. без потерь):\n%s" % [
					source, tool_name, st_lbl, rid, safe_raw.length(), minified.length(), minified
				],
				"trace_text": tr_txt,
				"was_truncated": false,
				"was_extracted": false
			}

		var schema_summary: String = summarize_json_structure(parsed_val)
		var preview: String = minified.substr(0, LARGE_PREVIEW_LIMIT)
		var env_lines: Array[String] = [
			"Результат [%s / %s] (%s, resultId=\"%s\"):" % [source, tool_name, st_lbl, rid],
			"⚠️ БОЛЬШОЙ ОТВЕТ: всего %d симв. (в сжатом JSON: %d симв.). Полный ответ сохранён БЕЗ ПОТЕРЬ в локальном буфере \"%s\"." % [safe_raw.length(), minified.length(), rid],
			"ВАЖНО: ниже показана только структура и начало ответа! НЕ считай, что нужной записи нет — вызови {\"serverId\": \"local\", \"tool\": \"query_result\", \"arguments\": {\"resultId\": \"%s\", ...}} чтобы мгновенно найти нужные записи (where / search / fields / aggregate / offset+limit) по ВСЕМУ ответу." % rid,
			"",
			"СТРУКТУРА ПОЛНОГО JSON:",
			schema_summary,
			"",
			"НАЧАЛО ОТВЕТА (первые %d из %d симв.):" % [preview.length(), minified.length()],
			preview + "…"
		]
		return {
			"result_id": rid,
			"agent_text": "\n".join(env_lines),
			"trace_text": safe_raw.substr(0, TRACE_PREVIEW_LIMIT) + "\n\n… [ПОЛНЫЙ ОТВЕТ: %d симв. сохранён в буфере %s — ИИ может фильтровать его через local/query_result]" % [safe_raw.length(), rid],
			"was_truncated": true,
			"was_extracted": false
		}

	var raw_lines: PackedStringArray = safe_raw.replace("\r\n", "\n").split("\n")
	var head: String = safe_raw.substr(0, LARGE_PREVIEW_LIMIT)
	var tail_start: int = maxi(0, safe_raw.length() - 1200)
	var tail: String = safe_raw.substr(tail_start)
	var txt_lines: Array[String] = [
		"Результат [%s / %s] (%s, resultId=\"%s\"):" % [source, tool_name, st_lbl, rid],
		"⚠️ БОЛЬШОЙ ТЕКСТОВЫЙ ОТВЕТ: всего %d симв. (%d строк). Полный текст сохранён в локальном буфере \"%s\"." % [safe_raw.length(), raw_lines.size(), rid],
		"Чтобы найти нужный фрагмент или прочитать дальше, вызови {\"serverId\": \"local\", \"tool\": \"query_result\", \"arguments\": {\"resultId\": \"%s\", \"search\": \"...\"}} или {\"resultId\": \"%s\", \"offset\": %d, \"limit\": 12000}." % [rid, rid, LARGE_PREVIEW_LIMIT],
		"",
		"--- НАЧАЛО (0..%d) ---" % head.length(),
		head,
		"--- КОНЕЦ (последние %d симв.) ---" % tail.length(),
		tail
	]
	return {
		"result_id": rid,
		"agent_text": "\n".join(txt_lines),
		"trace_text": safe_raw.substr(0, TRACE_PREVIEW_LIMIT) + "\n\n… [ПОЛНЫЙ ОТВЕТ: %d симв. сохранён в буфере %s]" % [safe_raw.length(), rid],
		"was_truncated": true,
		"was_extracted": false
	}

static func _try_parse_json(raw: String) -> Dictionary:
	var trimmed: String = raw.strip_edges()
	if trimmed == "" or (not trimmed.begins_with("{") and not trimmed.begins_with("[")):
		return {"is_json": false, "value": null}
	var j: JSON = JSON.new()
	if j.parse(trimmed) != OK:
		return {"is_json": false, "value": null}
	return {"is_json": true, "value": McpManager.normalize_json_numbers(j.data)}

static func _get_by_dot_path(obj: Variant, dot_path: String) -> Dictionary:
	var clean: String = dot_path.strip_edges()
	if clean == "":
		return {"found": true, "val": obj}
	var parts: PackedStringArray = clean.split(".", false)
	var cur: Variant = obj
	for p in parts:
		var part: String = p.strip_edges()
		if cur == null:
			return {"found": false, "val": null}
		if cur is Array:
			var arr: Array = cur
			if part.is_valid_int():
				var idx: int = int(part)
				if idx >= 0 and idx < arr.size():
					cur = arr[idx]
				else:
					return {"found": false, "val": null}
			else:
				return {"found": false, "val": null}
		elif cur is Dictionary:
			var d: Dictionary = cur
			if d.has(part):
				cur = d[part]
			else:
				return {"found": false, "val": null}
		else:
			return {"found": false, "val": null}
	return {"found": true, "val": cur}

static func _find_primary_array(data: Variant) -> Dictionary:
	if data is Array:
		return {"found": true, "path": "", "arr": data}
	if not (data is Dictionary):
		return {"found": false, "path": "", "arr": []}
	var best_path: String = ""
	var best_arr: Array = []
	var found: bool = false
	var rec: Dictionary = data
	for k_var in rec.keys():
		var k: String = str(k_var)
		var v: Variant = rec[k_var]
		if v is Array:
			var a: Array = v
			if not found or a.size() > best_arr.size():
				found = true
				best_path = k
				best_arr = a
		elif v is Dictionary:
			var sub: Dictionary = v
			for k2_var in sub.keys():
				var v2: Variant = sub[k2_var]
				if v2 is Array:
					var a2: Array = v2
					if not found or a2.size() > best_arr.size():
						found = true
						best_path = "%s.%s" % [k, str(k2_var)]
						best_arr = a2
	return {"found": found, "path": best_path, "arr": best_arr}

static func _describe_type(v: Variant) -> String:
	if v == null:
		return "null"
	if v is Array:
		return "array[%d]" % (v as Array).size()
	if v is Dictionary:
		return "object"
	if v is bool:
		return "bool"
	if v is int:
		return "int"
	if v is float:
		return "float"
	return "string"

static func _compact_sample(item: Variant, max_len: int = 360) -> String:
	var s: String = JSON.stringify(item)
	if s.length() <= max_len:
		return s
	return s.substr(0, max_len) + "…"

static func _describe_array_lines(label: String, arr: Array, out_lines: Array[String]) -> void:
	var field_types: Dictionary = {}
	var sample_n: int = mini(arr.size(), 30)
	for i in range(sample_n):
		var el: Variant = arr[i]
		if el is Dictionary:
			var ed: Dictionary = el
			for k_var in ed.keys():
				var k: String = str(k_var)
				if not field_types.has(k):
					field_types[k] = []
				var ts: Array = field_types[k]
				var t_name: String = _describe_type(ed[k_var])
				if not ts.has(t_name):
					ts.append(t_name)
	var field_parts: Array[String] = []
	var fk_count: int = 0
	for k_var in field_types.keys():
		if fk_count >= 24:
			break
		fk_count += 1
		var ts: Array = field_types[k_var]
		var t_strs: Array[String] = []
		for t_item in ts:
			t_strs.append(str(t_item))
		field_parts.append("%s(%s)" % [str(k_var), "|".join(t_strs)])
	var field_summary: String = ", ".join(field_parts) if not field_parts.is_empty() else (_describe_type(arr[0]) if arr.size() > 0 else "empty")
	out_lines.append("- %s: Array[%d] · поля: %s" % [label, arr.size(), field_summary])
	if arr.size() > 0:
		out_lines.append("  Первый элемент [0]: " + _compact_sample(arr[0]))
	if arr.size() > 2:
		out_lines.append("  Второй элемент [1]: " + _compact_sample(arr[1]))
	if arr.size() > 1:
		out_lines.append("  Последний элемент [%d]: %s" % [arr.size() - 1, _compact_sample(arr[arr.size() - 1])])

static func summarize_json_structure(data: Variant) -> String:
	var lines: Array[String] = []
	if data is Array:
		_describe_array_lines("(корень, path=\"\")", data as Array, lines)
	elif data is Dictionary:
		var d: Dictionary = data
		var keys_s: Array[String] = []
		for k_var in d.keys():
			if keys_s.size() >= 20:
				break
			keys_s.append(str(k_var))
		lines.append("Корень: Object (%d ключей: %s)" % [d.size(), ", ".join(keys_s)])
		var shown: int = 0
		for k_var in d.keys():
			if shown >= 16:
				break
			shown += 1
			var k: String = str(k_var)
			var v: Variant = d[k_var]
			if v is Array:
				_describe_array_lines("path=\"%s\"" % k, v as Array, lines)
			elif v is Dictionary:
				var sub: Dictionary = v
				var nested_arrs: Array[String] = []
				for sk_var in sub.keys():
					if sub[sk_var] is Array:
						nested_arrs.append(str(sk_var))
				if not nested_arrs.is_empty():
					for idx in range(mini(4, nested_arrs.size())):
						var sk: String = nested_arrs[idx]
						_describe_array_lines("path=\"%s.%s\"" % [k, sk], sub[sk] as Array, lines)
				else:
					lines.append("- %s: Object(%d ключей) = %s" % [k, sub.size(), _compact_sample(sub, 220)])
			else:
				lines.append("- %s: %s = %s" % [k, _describe_type(v), _compact_sample(v, 160)])
	else:
		lines.append("Корень: " + _describe_type(data))
	return "\n".join(lines)

static func _to_number(v: Variant) -> Dictionary:
	if v is int:
		return {"ok": true, "val": float(v)}
	if v is float:
		var fv: float = v
		if not is_nan(fv) and not is_inf(fv):
			return {"ok": true, "val": fv}
		return {"ok": false, "val": 0.0}
	if v is String:
		var s: String = (v as String).strip_edges()
		if s != "" and s.is_valid_float():
			return {"ok": true, "val": float(s)}
	return {"ok": false, "val": 0.0}

static func _loosely_equal(actual: Variant, expected: Variant) -> bool:
	if actual == null and expected == null:
		return true
	if actual == null or expected == null:
		return false
	if actual is bool or expected is bool:
		return str(actual).to_lower() == str(expected).to_lower()
	var na: Dictionary = _to_number(actual)
	var nb: Dictionary = _to_number(expected)
	if bool(na["ok"]) and bool(nb["ok"]):
		return absf(float(na["val"]) - float(nb["val"])) < 0.000001
	return str(actual) == str(expected)

static func _matches_condition(actual: Variant, cond: Variant, exists: bool) -> bool:
	if cond is Dictionary:
		var ops: Dictionary = cond
		var has_op: bool = false
		for k_var in ops.keys():
			if str(k_var).begins_with("$"):
				has_op = true
				break
		if has_op:
			for k_var in ops.keys():
				var op: String = str(k_var)
				if not op.begins_with("$"):
					continue
				var target: Variant = ops[k_var]
				if op == "$eq":
					if not _loosely_equal(actual, target):
						return false
				elif op == "$ne":
					if _loosely_equal(actual, target):
						return false
				elif op == "$gt" or op == "$gte" or op == "$lt" or op == "$lte":
					var na: Dictionary = _to_number(actual)
					var nb: Dictionary = _to_number(target)
					if bool(na["ok"]) and bool(nb["ok"]):
						var fa: float = float(na["val"])
						var fb: float = float(nb["val"])
						if op == "$gt" and not (fa > fb): return false
						if op == "$gte" and not (fa >= fb): return false
						if op == "$lt" and not (fa < fb): return false
						if op == "$lte" and not (fa <= fb): return false
					else:
						var sa: String = str(actual) if actual != null else ""
						var sb: String = str(target) if target != null else ""
						if op == "$gt" and not (sa > sb): return false
						if op == "$gte" and not (sa >= sb): return false
						if op == "$lt" and not (sa < sb): return false
						if op == "$lte" and not (sa <= sb): return false
				elif op == "$in":
					if not (target is Array):
						return false
					var hit_in: bool = false
					for t_el in (target as Array):
						if _loosely_equal(actual, t_el):
							hit_in = true
							break
					if not hit_in:
						return false
				elif op == "$nin":
					if target is Array:
						for t_el in (target as Array):
							if _loosely_equal(actual, t_el):
								return false
				elif op == "$contains":
					if actual is Array:
						var hit_c: bool = false
						for el in (actual as Array):
							if _loosely_equal(el, target):
								hit_c = true
								break
						if not hit_c:
							return false
					elif not str(actual if actual != null else "").contains(str(target if target != null else "")):
						return false
				elif op == "$icontains":
					var needle: String = str(target if target != null else "").to_lower()
					if actual is Array:
						var hit_ic: bool = false
						for el in (actual as Array):
							if str(el if el != null else "").to_lower().contains(needle):
								hit_ic = true
								break
						if not hit_ic:
							return false
					elif not str(actual if actual != null else "").to_lower().contains(needle):
						return false
				elif op == "$regex":
					var re: RegEx = RegEx.new()
					if re.compile("(?i)" + str(target if target != null else "")) != OK:
						return false
					if re.search(str(actual if actual != null else "")) == null:
						return false
				elif op == "$exists":
					var is_present: bool = exists and actual != null
					if bool(target) != is_present:
						return false
			return true
	return _loosely_equal(actual, cond)

static func _matches_where(item: Variant, where_dict: Dictionary) -> bool:
	for field_var in where_dict.keys():
		var field_path: String = str(field_var)
		var lookup: Dictionary = _get_by_dot_path(item, field_path)
		if not _matches_condition(lookup.get("val", null), where_dict[field_var], bool(lookup.get("found", false))):
			return false
	return true

static func _project_item(item: Variant, fields: Array, exclude_fields: Array) -> Variant:
	if not (item is Dictionary):
		return item
	var rec: Dictionary = item
	if not fields.is_empty():
		var out_d: Dictionary = {}
		for f_var in fields:
			var f: String = str(f_var).strip_edges()
			if f == "":
				continue
			if f.contains("."):
				var lk: Dictionary = _get_by_dot_path(rec, f)
				if bool(lk.get("found", false)):
					out_d[f] = lk.get("val", null)
			elif rec.has(f):
				out_d[f] = rec[f]
		return out_d
	if not exclude_fields.is_empty():
		var ex_map: Dictionary = {}
		for x_var in exclude_fields:
			ex_map[str(x_var).strip_edges()] = true
		var out_ex: Dictionary = {}
		for k_var in rec.keys():
			if not ex_map.has(str(k_var)):
				out_ex[k_var] = rec[k_var]
		return out_ex
	return item

static func _compute_aggregate(items: Array, agg: Dictionary) -> Dictionary:
	var op: String = str(agg.get("op", "count")).strip_edges().to_lower()
	var field: String = str(agg.get("field", "")).strip_edges()
	var group_by: String = str(agg.get("groupBy", agg.get("group_by", ""))).strip_edges()

	if op == "count":
		return {"op": "count", "count": items.size()}

	if op == "group_count" or op == "group_sum":
		var groups: Dictionary = {}
		for it in items:
			var g_key: String = "all"
			if group_by != "":
				var glk: Dictionary = _get_by_dot_path(it, group_by)
				var gv: Variant = glk.get("val", null)
				g_key = str(gv) if gv != null else "(null)"
			if op == "group_count":
				groups[g_key] = int(groups.get(g_key, 0)) + 1
			else:
				var flk: Dictionary = _get_by_dot_path(it, field) if field != "" else {"found": true, "val": it}
				var nv: Dictionary = _to_number(flk.get("val", null))
				var delta: float = float(nv["val"]) if bool(nv["ok"]) else 0.0
				groups[g_key] = float(groups.get(g_key, 0.0)) + delta
		return {"op": op, "groupBy": group_by, "field": field, "totalMatched": items.size(), "groups": McpManager.normalize_json_numbers(groups)}

	var nums: Array[float] = []
	for it in items:
		var flk: Dictionary = _get_by_dot_path(it, field) if field != "" else {"found": true, "val": it}
		var nv: Dictionary = _to_number(flk.get("val", null))
		if bool(nv["ok"]):
			nums.append(float(nv["val"]))
	if nums.is_empty():
		return {"op": op, "field": field, "count": 0, "value": null}
	var total: float = 0.0
	var mn: float = nums[0]
	var mx: float = nums[0]
	for n in nums:
		total += n
		if n < mn: mn = n
		if n > mx: mx = n
	var avg_v: float = total / float(nums.size())
	if op == "sum":
		return McpManager.normalize_json_numbers({"op": "sum", "field": field, "count": nums.size(), "value": total})
	if op == "avg":
		return {"op": "avg", "field": field, "count": nums.size(), "value": avg_v}
	if op == "min":
		return McpManager.normalize_json_numbers({"op": "min", "field": field, "count": nums.size(), "value": mn})
	if op == "max":
		return McpManager.normalize_json_numbers({"op": "max", "field": field, "count": nums.size(), "value": mx})
	return McpManager.normalize_json_numbers({"op": op, "field": field, "count": nums.size(), "sum": total, "avg": avg_v, "min": mn, "max": mx})

static func _execute_text_query(raw_text: String, spec: Dictionary, rid: String) -> String:
	var total_len: int = raw_text.length()
	var search_s: String = str(spec.get("search", "")).strip_edges()
	var regex_s: String = str(spec.get("regex", "")).strip_edges()
	var offset: int = maxi(0, int(spec.get("offset", 0)))
	var limit: int = clampi(int(spec.get("limit", 12000)), 200, DIRECT_RESULT_LIMIT)

	if search_s != "" or regex_s != "":
		var lines: PackedStringArray = raw_text.replace("\r\n", "\n").split("\n")
		var re: RegEx = null
		if regex_s != "":
			re = RegEx.new()
			if re.compile("(?i)" + regex_s) != OK:
				return "Ошибка регулярного выражения \"%s\"" % regex_s
		var needle: String = search_s.to_lower()
		var hits: Array[String] = []
		var total_hits: int = 0
		for i in range(lines.size()):
			var ln: String = lines[i]
			var matched: bool = (re.search(ln) != null) if re != null else ln.to_lower().contains(needle)
			if matched:
				total_hits += 1
				if hits.size() < 80:
					hits.append("[L%d] %s" % [i + 1, ln.substr(0, 400)])
		var body: String = "\n".join(hits) if not hits.is_empty() else "(совпадений не найдено)"
		return "Поиск по тексту %s (всего %d симв., %d строк → совпадений: %d):\n%s" % [
			rid, total_len, lines.size(), total_hits, body.substr(0, DIRECT_RESULT_LIMIT)
		]

	var chunk: String = raw_text.substr(offset, limit)
	var next_off: int = offset + chunk.length()
	var note: String = (
		"\n[Показано %d..%d из %d симв. Для продолжения вызови query_result с offset=%d, limit=%d]" % [offset, next_off, total_len, next_off, limit]
	) if next_off < total_len else (
		"\n[Конец буфера %s: %d..%d из %d симв.]" % [rid, offset, next_off, total_len]
	)
	return chunk + note

static func execute_query_on_entry(entry: Dictionary, spec: Dictionary) -> String:
	var rid: String = str(entry.get("id", "res_1"))
	var raw_text: String = str(entry.get("raw_text", ""))
	if not bool(entry.get("is_json", false)):
		return _execute_text_query(raw_text, spec, rid)

	var root_json: Variant = entry.get("parsed_json", null)
	var has_path: bool = spec.has("path") and spec["path"] != null
	var path_s: String = str(spec.get("path", "")).strip_edges() if has_path else ""
	var where_var: Variant = spec.get("where", {})
	var where_dict: Dictionary = where_var if where_var is Dictionary else {}
	var search_s: String = str(spec.get("search", "")).strip_edges()
	var regex_s: String = str(spec.get("regex", "")).strip_edges()
	var fields_arr: Array = spec["fields"] if spec.get("fields", null) is Array else []
	var ex_arr: Array = spec["excludeFields"] if spec.get("excludeFields", null) is Array else []
	var sort_by: String = str(spec.get("sortBy", spec.get("sort_by", ""))).strip_edges()
	var sort_desc: bool = str(spec.get("sortOrder", spec.get("sort_order", "asc"))).strip_edges().to_lower() == "desc"
	var agg_var: Variant = spec.get("aggregate", {})
	var agg_dict: Dictionary = agg_var if agg_var is Dictionary else {}

	var has_ops: bool = (
		not where_dict.is_empty() or search_s != "" or regex_s != "" or sort_by != ""
		or not agg_dict.is_empty() or not fields_arr.is_empty() or not ex_arr.is_empty()
		or spec.has("offset") or spec.has("limit")
	)

	var target: Variant = root_json
	var resolved_path: String = path_s
	if has_path:
		var lk: Dictionary = _get_by_dot_path(root_json, path_s)
		if not bool(lk.get("found", false)):
			return "Путь \"%s\" не найден в %s.\nСтруктура %s:\n%s" % [path_s, rid, rid, summarize_json_structure(root_json)]
		target = lk.get("val", null)
	elif has_ops:
		var prim: Dictionary = _find_primary_array(root_json)
		if bool(prim.get("found", false)):
			target = prim.get("arr", [])
			resolved_path = str(prim.get("path", ""))

	if not (target is Array):
		var proj: Variant = _project_item(target, fields_arr, ex_arr)
		var out_s: String = JSON.stringify(proj)
		if out_s.length() <= DIRECT_RESULT_LIMIT:
			return "Извлечено из %s (path=\"%s\"):\n%s" % [rid, resolved_path, out_s]
		return "Значение по path=\"%s\" в %s слишком велико (%d симв.):\n%s…" % [resolved_path, rid, out_s.length(), out_s.substr(0, DIRECT_RESULT_LIMIT)]

	var src_arr: Array = target as Array
	var total_items: int = src_arr.size()
	var items: Array = src_arr

	if not where_dict.is_empty():
		var filtered: Array = []
		for it in items:
			if _matches_where(it, where_dict):
				filtered.append(it)
		items = filtered

	if search_s != "":
		var needle: String = search_s.to_lower()
		var searched: Array = []
		for it in items:
			if JSON.stringify(it).to_lower().contains(needle):
				searched.append(it)
		items = searched

	if regex_s != "":
		var re: RegEx = RegEx.new()
		if re.compile("(?i)" + regex_s) != OK:
			return "Ошибка регулярного выражения \"%s\"" % regex_s
		var reg_out: Array = []
		for it in items:
			if re.search(JSON.stringify(it)) != null:
				reg_out.append(it)
		items = reg_out

	var matched_count: int = items.size()

	if not agg_dict.is_empty():
		var agg_res: Dictionary = _compute_aggregate(items, agg_dict)
		return "Агрегация по %s (path=\"%s\", всего элементов: %d, после фильтра: %d):\n%s" % [
			rid, resolved_path, total_items, matched_count, JSON.stringify(agg_res)
		]

	if sort_by != "":
		var sorted: Array = items.duplicate()
		sorted.sort_custom(func(a: Variant, b: Variant) -> bool:
			var la: Dictionary = ToolResultProcessor._get_by_dot_path(a, sort_by)
			var lb: Dictionary = ToolResultProcessor._get_by_dot_path(b, sort_by)
			var va: Variant = la.get("val", null)
			var vb: Variant = lb.get("val", null)
			var na: Dictionary = ToolResultProcessor._to_number(va)
			var nb: Dictionary = ToolResultProcessor._to_number(vb)
			if bool(na["ok"]) and bool(nb["ok"]):
				return float(na["val"]) > float(nb["val"]) if sort_desc else float(na["val"]) < float(nb["val"])
			var sa: String = str(va if va != null else "")
			var sb: String = str(vb if vb != null else "")
			return sa > sb if sort_desc else sa < sb
		)
		items = sorted

	var offset: int = maxi(0, int(spec.get("offset", 0)))
	var limit: int = clampi(int(spec.get("limit", 50)), 1, 200)
	var end_i: int = mini(items.size(), offset + limit)
	var sliced: Array = []
	for idx in range(offset, end_i):
		sliced.append(_project_item(items[idx], fields_arr, ex_arr))

	var payload: String = JSON.stringify(sliced)
	var shown_count: int = sliced.size()
	if payload.length() > DIRECT_RESULT_LIMIT:
		var safe_slice: Array = []
		var running_len: int = 2
		for el in sliced:
			var el_str: String = JSON.stringify(el)
			if running_len + el_str.length() + 2 > DIRECT_RESULT_LIMIT and not safe_slice.is_empty():
				break
			safe_slice.append(el)
			running_len += el_str.length() + 1
		payload = JSON.stringify(safe_slice)
		shown_count = safe_slice.size()

	var remaining: int = matched_count - (offset + shown_count)
	var page_note: String = (
		" · показаны [%d..%d], осталось ещё %d (используй offset=%d или fields/where)" % [offset, offset + shown_count - 1, remaining, offset + shown_count]
	) if remaining > 0 else ""

	return "Фильтр %s (path=\"%s\", всего: %d, совпало: %d%s):\n%s" % [
		rid, resolved_path, total_items, matched_count, page_note, payload
	]

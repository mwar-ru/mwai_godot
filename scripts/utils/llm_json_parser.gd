class_name LLMJsonParser
extends RefCounted

static var _regex_inited: bool = false
static var _re_think_clean: RegEx
static var _re_fence_clean: RegEx
static var _re_trailing_comma: RegEx
static var _re_clean_comma: RegEx
static var _re_think_tag_extract: RegEx
static var _re_narr_fallback: RegEx

static func _ensure_static_regex() -> void:
	if _regex_inited:
		return
	_re_think_clean = RegEx.create_from_string("(?s)<think>.*?</think>")
	_re_fence_clean = RegEx.create_from_string("(?i)```(?:json)?|```")
	_re_trailing_comma = RegEx.create_from_string(",\\s*$")
	_re_clean_comma = RegEx.create_from_string(",\\s*([}\\]])")
	_re_think_tag_extract = RegEx.create_from_string("(?s)^\\s*<think>(.*?)</think>\\s*")
	_re_narr_fallback = RegEx.create_from_string('(?s)"narration"\\s*:\\s*"((?:[^"\\\\]|\\\\.)*)"')
	_regex_inited = true

static func escape_raw_newlines_in_strings(raw: String) -> String:
	var in_str := false
	var esc := false
	var out := ""
	for i in range(raw.length()):
		var c := raw[i]
		if in_str:
			if esc:
				out += c
				esc = false
			elif c == "\\":
				out += c
				esc = true
			elif c == '"':
				out += c
				in_str = false
			elif c == "\n":
				out += "\\n"
			elif c == "\r":
				pass
			elif c == "\t":
				out += "\\t"
			else:
				out += c
		else:
			if c == '"':
				in_str = true
			out += c
	return out

static func repair_and_close_json(raw: String) -> String:
	_ensure_static_regex()
	var safe_raw := escape_raw_newlines_in_strings(raw)
	var in_str := false
	var esc := false
	var stack: Array[String] = []
	var res := ""

	for i in range(safe_raw.length()):
		var c := safe_raw[i]
		res += c
		if c == '"' and not esc:
			in_str = not in_str
		elif not in_str:
			if c == '{':
				stack.append("}")
			elif c == '[':
				stack.append("]")
			elif c == '}' or c == ']':
				if stack.size() > 0 and stack[-1] == c:
					stack.pop_back()
		esc = (c == "\\" and not esc)

	if in_str:
		res += '"'
	res = _re_trailing_comma.sub(res, "")
	while stack.size() > 0:
		res += stack.pop_back()
	return _re_clean_comma.sub(res, "$1", true)

static func extract_and_parse(text: String, expected_key: String = "") -> Variant:
	if text.strip_edges() == "":
		return null
	_ensure_static_regex()
	var cleaned := _re_think_clean.sub(text.strip_edges(), "", true).strip_edges()
	cleaned = _re_fence_clean.sub(cleaned, "", true).strip_edges()
	if not ("{" in cleaned):
		return null

	var start_idx := -1
	if expected_key != "" and ('"' + expected_key + '"') in cleaned:
		start_idx = cleaned.rfind("{", cleaned.find('"' + expected_key + '"'))
	if start_idx == -1:
		start_idx = cleaned.find("{")

	if start_idx != -1:
		var candidate := cleaned.substr(start_idx)
		var direct = JSON.parse_string(candidate)
		if direct != null:
			return direct
		var repaired := repair_and_close_json(candidate)
		var parsed = JSON.parse_string(repaired)
		if parsed != null:
			return parsed
		var sanitised := repaired.replace("«", "'").replace("»", "'").replace("“", "'").replace("”", "'")
		parsed = JSON.parse_string(sanitised)
		if parsed != null:
			return parsed

	var fb := {"narration": "", "choices": [], "inventory_add": [], "sub_actions": []}
	var m_narr := _re_narr_fallback.search(cleaned)
	if m_narr:
		fb["narration"] = m_narr.get_string(1).replace("\\n", "\n").replace('\\"', '"')
	else:
		fb["narration"] = cleaned
	return fb

static func extract_think_tag(text: String) -> String:
	_ensure_static_regex()
	var m := _re_think_tag_extract.search(text)
	return m.get_string(1).strip_edges() if m else ""

static func strip_think_tag(text: String) -> String:
	_ensure_static_regex()
	return _re_think_tag_extract.sub(text, "").strip_edges()

class_name CommonStyle
extends RefCounted

const COLOR_BG_PRIMARY   = Color("#121224")
const COLOR_BG_SECONDARY = Color("#1a1a35")
const COLOR_BG_TERTIARY  = Color("#1b2a4e")
const COLOR_BORDER       = Color("#2a2d4a")
const COLOR_ACCENT       = Color("#4facfe")
const COLOR_TEXT_PRIMARY = Color("#ffffff")
const COLOR_TEXT_MUTED   = Color("#94a3b8")
const UI_ANIM_DURATION: float = 0.22

static var _center_map_icon_cache: Dictionary = {}
static var _blur_fade_shader: Shader = null
static var _android_kb_cache_px: int = 0
static var _android_kb_cache_ms: int = 0

static var _re_item: RegEx
static var _re_loc: RegEx
static var _re_char: RegEx
static var _re_danger: RegEx
static var _re_any_entity: RegEx
static var _re_bold_md: RegEx
static var _re_bold_italic_md: RegEx
static var _re_multi_space: RegEx
static var _re_md_code: RegEx
static var _re_md_link: RegEx
static var _re_angle_url: RegEx
static var _re_bare_url: RegEx
static var _re_bbcode_protect: RegEx
static var _re_md_strike: RegEx
static var _re_md_italic: RegEx
static var _re_md_italic_under: RegEx
static var _re_ordered_list: RegEx
static var _re_md_table_sep: RegEx
static var _regex_ready: bool = false

static func _ensure_regexes() -> void:
	if _regex_ready:
		return
	_re_item = RegEx.create_from_string("(?i)(?:\\[|<)\\s*(?:предмет|item|вещь|находка)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_loc = RegEx.create_from_string("(?i)(?:\\[|<)\\s*(?:локация|место|place)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_char = RegEx.create_from_string("(?i)(?:\\[|<)\\s*(?:персонаж|npc|перс)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_danger = RegEx.create_from_string("(?i)(?:\\[|<)\\s*(?:важно|опасность|danger|секрет|clue|цель|враг|событие|статус)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_any_entity = RegEx.create_from_string("(?i)(?:\\[|<)\\s*(?:предмет|item|вещь|находка|локация|место|place|персонаж|npc|перс|важно|опасность|danger|секрет|clue|цель|враг|событие|статус)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	_re_bold_italic_md = RegEx.create_from_string("(?<!\\*)\\*\\*\\*([^*\\n]+)\\*\\*\\*(?!\\*)")
	_re_bold_md = RegEx.create_from_string("\\*\\*([^*\\n]+)\\*\\*")
	_re_multi_space = RegEx.create_from_string("\\s{2,}")
	_re_md_code = RegEx.create_from_string("\\x60([^\\x60\\n]+)\\x60")
	_re_md_link = RegEx.create_from_string("\\[lb\\]([^\\]\\n]+)\\]\\((https?://[^()\\s]+(?:\\([^()\\s]*\\)[^()\\s]*)*)(?:\\s+\"[^\"]*\")?\\)")
	_re_angle_url = RegEx.create_from_string("<(https?://[^<>\\s]+)>")
	_re_bare_url = RegEx.create_from_string("(?i)(?:https?://|(?<![\\w/])www\\.)[^\\s<>\"'\\x60]+")
	_re_bbcode_protect = RegEx.create_from_string("\\[(?:url=[^\\]]+\\][\\s\\S]*?\\[/url|code\\][\\s\\S]*?\\[/code)\\]")
	_re_md_strike = RegEx.create_from_string("~~([^~\\n]+)~~")
	_re_md_italic = RegEx.create_from_string("(?<!\\*)\\*([^*\\n]+)\\*(?!\\*)")
	_re_md_italic_under = RegEx.create_from_string("(?<![A-Za-zА-Яа-яЁё0-9_/])_([^_\\s\\n](?:[^_\\n]*[^_\\s\\n])?)_(?![A-Za-zА-Яа-яЁё0-9_/])")
	_re_ordered_list = RegEx.create_from_string("^(\\s*)(\\d{1,3})\\.\\s+(.*)$")
	_re_md_table_sep = RegEx.create_from_string("^\\|?(?:\\s*:?-{2,}:?\\s*\\|)+\\s*:?-{2,}:?\\s*\\|?$|^\\|\\s*:?-{2,}:?\\s*\\|$")
	_regex_ready = true

static func escape_bbcode(text: String) -> String:
	return text.replace("[", "[lb]")

static func _split_url_trailing(raw_url: String) -> Array[String]:
	var u: String = raw_url
	var tail: String = ""
	while u.length() > 0:
		if u.ends_with("[lb]"):
			tail = "[lb]" + tail
			u = u.substr(0, u.length() - 4)
			continue
		var last: String = u.substr(u.length() - 1, 1)
		if last == "." or last == "," or last == ";" or last == ":" or last == "!" or last == "?" or last == "]" or last == "}" or last == ">" or last == "*" or last == "_" or last == "~" or last == "\"" or last == "'" or last.unicode_at(0) == 96:
			tail = last + tail
			u = u.substr(0, u.length() - 1)
			continue
		if last == ")":
			if u.count(")") > u.count("("):
				tail = last + tail
				u = u.substr(0, u.length() - 1)
				continue
		break
	return [u, tail]

static func _linkify_bare_urls(text: String, c_link: String) -> String:
	_ensure_regexes()
	var saved: Array[String] = []
	var s: String = text
	var prot_matches: Array[RegExMatch] = _re_bbcode_protect.search_all(s)
	for i in range(prot_matches.size() - 1, -1, -1):
		var pm: RegExMatch = prot_matches[i]
		var tok: String = "%%MWPROT_%d%%" % saved.size()
		saved.append(pm.get_string(0))
		s = s.substr(0, pm.get_start()) + tok + s.substr(pm.get_end())

	var url_matches: Array[RegExMatch] = _re_bare_url.search_all(s)
	for i in range(url_matches.size() - 1, -1, -1):
		var um: RegExMatch = url_matches[i]
		var raw_u: String = um.get_string(0)
		var parts: Array[String] = _split_url_trailing(raw_u)
		var clean_u: String = parts[0]
		var tail: String = parts[1]
		if clean_u == "":
			continue
		var href: String = ("https://" + clean_u) if clean_u.to_lower().begins_with("www.") else clean_u
		var repl: String = "[url=%s][color=%s][u]%s[/u][/color][/url]%s" % [href, c_link, clean_u, tail]
		s = s.substr(0, um.get_start()) + repl + s.substr(um.get_end())

	for idx in range(saved.size()):
		s = s.replace("%%MWPROT_%d%%" % idx, saved[idx])
	return s

static func linkify_user_bbcode(raw_text: String) -> String:
	_ensure_regexes()
	var dark: bool = ThemeManager.is_dark()
	var c_link: String = "#38bdf8" if dark else "#1d4ed8"
	var s: String = escape_bbcode(raw_text)
	s = _re_md_link.sub(s, "[url=$2][color=" + c_link + "][u]$1[/u][/color][/url]", true)
	s = _re_angle_url.sub(s, "[url=$1][color=" + c_link + "][u]$1[/u][/color][/url]", true)
	s = _linkify_bare_urls(s, c_link)
	return s

static func strip_entity_tags(text: String) -> String:
	_ensure_regexes()
	var res: String = _re_any_entity.sub(text, "$1", true)
	res = _re_bold_md.sub(res, "$1", true)
	res = _re_multi_space.sub(res, " ", true)
	return res.strip_edges()

static func emoji_gap() -> String:
	return "  " if OS.has_feature("android") else " "

static func format_bbcode(text: String) -> String:
	_ensure_regexes()
	var dark: bool = ThemeManager.is_dark()
	var c_item: String = "#fbbf24" if dark else "#b45309"
	var c_loc: String = "#38bdf8" if dark else "#1d5d9b"
	var c_char: String = "#c084fc" if dark else "#7e22ce"
	var c_danger: String = "#f87171" if dark else "#b91c1c"
	var gap: String = emoji_gap()
	var res: String = text
	res = _re_item.sub(res, "[color=" + c_item + "]📦" + gap + "[b]$1[/b][/color]", true)
	res = _re_loc.sub(res, "[color=" + c_loc + "]📍" + gap + "[b]$1[/b][/color]", true)
	res = _re_char.sub(res, "[color=" + c_char + "]👤" + gap + "[b]$1[/b][/color]", true)
	res = _re_danger.sub(res, "[color=" + c_danger + "]⚠️" + gap + "[b]$1[/b][/color]", true)
	res = _re_bold_md.sub(res, "[b]$1[/b]", true)
	return res

static func _apply_inline_emphasis(text: String) -> String:
	var s: String = text
	s = _re_bold_italic_md.sub(s, "[b][i]$1[/i][/b]", true)
	s = _re_bold_md.sub(s, "[b]$1[/b]", true)
	s = _re_md_strike.sub(s, "[s]$1[/s]", true)
	s = _re_md_italic.sub(s, "[i]$1[/i]", true)
	s = _re_md_italic_under.sub(s, "[i]$1[/i]", true)
	return s

static func _format_md_inline(line: String, dark: bool) -> String:
	_ensure_regexes()
	var c_code: String = "#7dd3fc" if dark else "#0369a1"
	var c_link: String = "#38bdf8" if dark else "#1d4ed8"
	var s: String = escape_bbcode(line)

	# 1. Изолируем инлайн-код ('...'), чтобы символы *, _, ~ и URL внутри не искажались
	var code_tokens: Array[String] = []
	var code_matches: Array[RegExMatch] = _re_md_code.search_all(s)
	for i in range(code_matches.size() - 1, -1, -1):
		var cm: RegExMatch = code_matches[i]
		var tok: String = "%%MWC_%d%%" % code_tokens.size()
		code_tokens.append("[code][color=%s]%s[/color][/code]" % [c_code, cm.get_string(1)])
		s = s.substr(0, cm.get_start()) + tok + s.substr(cm.get_end())

	# 2. Изолируем Markdown-ссылки [текст](url) — форматируем текст внутри, НЕ трогая href
	var link_tokens: Array[String] = []
	var md_matches: Array[RegExMatch] = _re_md_link.search_all(s)
	for i in range(md_matches.size() - 1, -1, -1):
		var lm: RegExMatch = md_matches[i]
		var lbl_fmt: String = _apply_inline_emphasis(lm.get_string(1))
		var href_s: String = lm.get_string(2)
		var tok: String = "%%MWL_%d%%" % link_tokens.size()
		link_tokens.append("[url=%s][color=%s][u]%s[/u][/color][/url]" % [href_s, c_link, lbl_fmt])
		s = s.substr(0, lm.get_start()) + tok + s.substr(lm.get_end())

	# 3. Изолируем авто-ссылки <https://...>
	var ang_matches: Array[RegExMatch] = _re_angle_url.search_all(s)
	for i in range(ang_matches.size() - 1, -1, -1):
		var am: RegExMatch = ang_matches[i]
		var au: String = am.get_string(1)
		var tok: String = "%%MWL_%d%%" % link_tokens.size()
		link_tokens.append("[url=%s][color=%s][u]%s[/u][/color][/url]" % [au, c_link, au])
		s = s.substr(0, am.get_start()) + tok + s.substr(am.get_end())

	# 4. Изолируем голые URL (с отсечением хвостовых **, _, ~, знаков препинания и несбалансированных скобок)
	var bare_matches: Array[RegExMatch] = _re_bare_url.search_all(s)
	for i in range(bare_matches.size() - 1, -1, -1):
		var um: RegExMatch = bare_matches[i]
		var parts: Array[String] = _split_url_trailing(um.get_string(0))
		var clean_u: String = parts[0]
		var tail: String = parts[1]
		if clean_u == "":
			continue
		var href: String = ("https://" + clean_u) if clean_u.to_lower().begins_with("www.") else clean_u
		var tok: String = "%%MWL_%d%%" % link_tokens.size()
		link_tokens.append("[url=%s][color=%s][u]%s[/u][/color][/url]" % [href, c_link, clean_u])
		s = s.substr(0, um.get_start()) + tok + tail + s.substr(um.get_end())

	# 5. Применяем жирный / зачёркнутый / курсив только к безопасному тексту с плейсхолдерами
	s = _apply_inline_emphasis(s)

	# 6. Восстанавливаем ссылки, затем инлайн-код (позволяет коду быть внутри текста ссылки)
	for idx in range(link_tokens.size()):
		s = s.replace("%%MWL_%d%%" % idx, link_tokens[idx])
	for idx in range(code_tokens.size()):
		s = s.replace("%%MWC_%d%%" % idx, code_tokens[idx])
	return s

static func markdown_to_bbcode(text: String, base_font_size: int = 16) -> String:
	_ensure_regexes()
	var dark: bool = ThemeManager.is_dark()
	var c_head: String = "#e2e8f0" if dark else "#0f172a"
	var c_quote: String = "#94a3b8" if dark else "#475569"
	var c_bullet: String = "#38bdf8" if dark else "#0284c7"
	var lines: PackedStringArray = text.replace("\r\n", "\n").split("\n")
	var out: Array[String] = []
	var prev_was_table: bool = false
	for idx in range(lines.size()):
		var raw_ln: String = lines[idx]
		var t: String = raw_ln.strip_edges()
		if t == "":
			prev_was_table = false
			out.append("")
			continue
		if _re_md_table_sep.search(t) != null:
			prev_was_table = true
			continue
		if t.begins_with("|") and t.ends_with("|") and t.count("|") >= 2:
			var next_is_sep: bool = (idx + 1 < lines.size()) and (_re_md_table_sep.search(lines[idx + 1].strip_edges()) != null)
			if prev_was_table or next_is_sep:
				var inner: String = t.substr(1, t.length() - 2)
				var raw_cells: PackedStringArray = inner.split("|")
				var fmt_cells: Array[String] = []
				for rc in raw_cells:
					var cell_s: String = _format_md_inline(rc.strip_edges(), dark)
					if next_is_sep:
						fmt_cells.append("[b]%s[/b]" % cell_s)
					else:
						fmt_cells.append(cell_s)
				out.append(("  [color=%s]│[/color] " % c_quote).join(fmt_cells))
				prev_was_table = true
				continue
		prev_was_table = false
		if t == "---" or t == "***" or t == "___" or (t.length() >= 4 and (t == "-".repeat(t.length()) or t == "*".repeat(t.length()) or t == "_".repeat(t.length()))):
			out.append("[color=" + c_quote + "]────────────────────[/color]")
			continue
		if t.begins_with("###### ") or t.begins_with("##### ") or t.begins_with("#### "):
			var cut4: int = t.find(" ") + 1
			out.append("[font_size=%d][color=%s][b]%s[/b][/color][/font_size]" % [base_font_size + 1, c_head, _format_md_inline(t.substr(cut4), dark)])
			continue
		if t.begins_with("### "):
			out.append("[font_size=%d][color=%s][b]%s[/b][/color][/font_size]" % [base_font_size + 2, c_head, _format_md_inline(t.substr(4), dark)])
			continue
		if t.begins_with("## "):
			out.append("[font_size=%d][color=%s][b]%s[/b][/color][/font_size]" % [base_font_size + 3, c_head, _format_md_inline(t.substr(3), dark)])
			continue
		if t.begins_with("# "):
			out.append("[font_size=%d][color=%s][b]%s[/b][/color][/font_size]" % [base_font_size + 5, c_head, _format_md_inline(t.substr(2), dark)])
			continue
		if t == ">" or t.begins_with("> "):
			var q_body: String = t.substr(2) if t.begins_with("> ") else ""
			out.append("[color=" + c_quote + "]│ " + _format_md_inline(q_body, dark) + "[/color]")
			continue
		var lead_ws_len: int = raw_ln.length() - raw_ln.strip_edges(true, false).length()
		var indent_s: String = "  ".repeat(mini(3, lead_ws_len / 2)) if lead_ws_len >= 2 else ""
		if t.begins_with("- ") or t.begins_with("* ") or t.begins_with("• "):
			out.append(indent_s + "[color=" + c_bullet + "]•[/color] " + _format_md_inline(t.substr(2), dark))
			continue
		var ol_m: RegExMatch = _re_ordered_list.search(raw_ln)
		if ol_m != null:
			var ol_ws: String = ol_m.get_string(1)
			var ol_ind: String = "  ".repeat(mini(3, ol_ws.length() / 2)) if ol_ws.length() >= 2 else ""
			out.append(ol_ind + "[color=" + c_bullet + "][b]" + ol_m.get_string(2) + ".[/b][/color] " + _format_md_inline(ol_m.get_string(3), dark))
			continue
		out.append(_format_md_inline(raw_ln, dark))
	return "\n".join(out)

static func _get_lang_keywords(fam: String) -> Dictionary:
	var words: PackedStringArray = PackedStringArray()
	if fam == "gdscript":
		words = PackedStringArray(["func", "var", "const", "class", "class_name", "extends", "signal", "enum", "static", "if", "elif", "else", "for", "while", "match", "when", "break", "continue", "pass", "return", "and", "or", "not", "in", "is", "as", "await", "yield", "self", "super", "true", "false", "null", "preload", "load", "void", "int", "float", "bool"])
	elif fam == "python":
		words = PackedStringArray(["def", "class", "if", "elif", "else", "for", "while", "try", "except", "finally", "with", "as", "import", "from", "return", "yield", "pass", "break", "continue", "lambda", "and", "or", "not", "in", "is", "None", "True", "False", "async", "await", "raise", "del", "global", "nonlocal", "assert", "self", "cls", "match", "case", "type"])
	elif fam == "js":
		words = PackedStringArray(["function", "const", "let", "var", "class", "extends", "new", "return", "if", "else", "for", "while", "do", "switch", "case", "default", "break", "continue", "try", "catch", "finally", "throw", "import", "export", "from", "as", "async", "await", "yield", "typeof", "instanceof", "in", "of", "delete", "void", "true", "false", "null", "undefined", "this", "super", "interface", "type", "enum", "implements", "public", "private", "protected", "readonly", "abstract", "override", "declare", "namespace", "keyof", "infer", "satisfies", "string", "number", "boolean", "any", "unknown", "never", "object", "symbol", "bigint"])
	elif fam == "rust":
		words = PackedStringArray(["fn", "let", "mut", "const", "static", "pub", "crate", "super", "self", "Self", "mod", "use", "struct", "enum", "union", "trait", "impl", "type", "where", "for", "in", "while", "loop", "if", "else", "match", "return", "break", "continue", "as", "ref", "move", "async", "await", "dyn", "unsafe", "extern", "true", "false"])
	elif fam == "go":
		words = PackedStringArray(["package", "import", "func", "return", "var", "const", "type", "struct", "interface", "map", "chan", "go", "defer", "select", "case", "default", "switch", "if", "else", "for", "range", "break", "continue", "fallthrough", "goto", "nil", "true", "false", "iota"])
	elif fam == "cfamily":
		words = PackedStringArray(["if", "else", "for", "while", "do", "switch", "case", "default", "break", "continue", "return", "goto", "class", "struct", "union", "enum", "interface", "namespace", "package", "using", "import", "public", "private", "protected", "internal", "static", "const", "readonly", "final", "volatile", "extern", "inline", "constexpr", "virtual", "override", "abstract", "sealed", "async", "await", "new", "delete", "this", "super", "base", "try", "catch", "finally", "throw", "throws", "sizeof", "typedef", "typename", "template", "operator", "friend", "explicit", "noexcept", "void", "int", "float", "double", "bool", "boolean", "char", "short", "long", "unsigned", "signed", "auto", "var", "val", "fun", "object", "companion", "data", "lateinit", "suspend", "string", "true", "false", "null", "nullptr", "nil", "echo", "function", "extends", "implements", "end", "def", "module", "require", "begin", "rescue", "ensure", "elsif", "unless", "until", "then", "attr_accessor", "attr_reader"])
	elif fam == "sql":
		words = PackedStringArray(["select", "from", "where", "join", "inner", "left", "right", "full", "cross", "outer", "on", "as", "and", "or", "not", "in", "is", "null", "insert", "into", "values", "update", "set", "delete", "create", "table", "index", "view", "trigger", "function", "procedure", "alter", "drop", "truncate", "add", "column", "constraint", "foreign", "references", "unique", "check", "default", "group", "by", "order", "asc", "desc", "having", "limit", "offset", "fetch", "distinct", "all", "union", "intersect", "except", "case", "when", "then", "else", "end", "exists", "between", "like", "ilike", "primary", "key", "true", "false", "with", "recursive", "returning", "conflict", "do", "nothing", "begin", "commit", "rollback", "transaction", "explain", "analyze"])
	elif fam == "shell":
		words = PackedStringArray(["if", "then", "else", "elif", "elseif", "fi", "for", "foreach", "in", "do", "done", "while", "until", "case", "esac", "switch", "default", "break", "continue", "function", "return", "exit", "export", "local", "readonly", "declare", "unset", "source", "trap", "try", "catch", "finally", "throw", "param", "begin", "process", "end", "filter", "true", "false", "echo", "printf", "read", "test", "git", "npm", "npx", "node", "python", "python3", "pip", "uv", "cargo", "go", "docker", "kubectl", "curl", "wget", "ssh", "scp", "tar", "unzip", "grep", "sed", "awk", "find", "chmod", "chown", "mkdir", "rm", "cp", "mv", "cat", "ls", "cd", "pwd", "sudo", "pwsh", "powershell", "godot"])
	elif fam == "lua":
		words = PackedStringArray(["local", "function", "end", "if", "then", "elseif", "else", "for", "in", "do", "while", "repeat", "until", "return", "break", "goto", "and", "or", "not", "true", "false", "nil", "self"])
	elif fam == "docker":
		words = PackedStringArray(["from", "run", "cmd", "label", "maintainer", "expose", "env", "add", "copy", "entrypoint", "volume", "user", "workdir", "arg", "onbuild", "stopsignal", "healthcheck", "shell", "as"])
	elif fam == "json":
		words = PackedStringArray(["true", "false", "null"])
	elif fam == "yaml":
		words = PackedStringArray(["true", "false", "null", "yes", "no", "on", "off"])
	else:
		words = PackedStringArray(["if", "else", "elif", "for", "while", "do", "switch", "case", "match", "return", "break", "continue", "func", "function", "def", "fn", "class", "struct", "enum", "interface", "var", "let", "const", "static", "public", "private", "import", "export", "from", "try", "catch", "finally", "throw", "new", "async", "await", "yield", "pass", "end", "true", "false", "null", "nil", "None", "True", "False", "self", "this", "and", "or", "not", "in", "is", "as"])
	var d: Dictionary = {}
	for w in words:
		d[w] = true
	return d

static func _get_lang_builtins(fam: String) -> Dictionary:
	var words: PackedStringArray = PackedStringArray()
	if fam == "python":
		words = PackedStringArray(["print", "len", "range", "enumerate", "zip", "map", "filter", "sorted", "reversed", "list", "dict", "set", "tuple", "frozenset", "str", "int", "float", "bool", "bytes", "bytearray", "object", "type", "isinstance", "issubclass", "super", "open", "input", "abs", "min", "max", "sum", "any", "all", "round", "repr", "hash", "id", "dir", "vars", "getattr", "setattr", "hasattr", "delattr", "callable", "iter", "next", "format", "chr", "ord", "hex", "bin", "oct", "pow", "divmod", "property", "staticmethod", "classmethod", "slice", "memoryview", "eval", "exec", "compile", "breakpoint", "NotImplemented", "Ellipsis"])
	elif fam == "gdscript":
		words = PackedStringArray(["print", "prints", "printt", "push_error", "push_warning", "str", "clampi", "clampf", "maxi", "mini", "maxf", "minf", "abs", "absf", "absi", "lerp", "round", "roundf", "floor", "ceil", "snapped", "is_instance_valid", "range", "typeof", "len", "String", "Array", "Dictionary", "Variant", "Vector2", "Vector2i", "Vector3", "Color", "Rect2", "Node", "Control", "Callable", "Signal", "PackedStringArray", "PackedByteArray", "FileAccess", "DirAccess", "Time", "OS", "JSON", "RegEx"])
	elif fam == "js":
		words = PackedStringArray(["console", "window", "document", "globalThis", "process", "fetch", "setTimeout", "setInterval", "clearTimeout", "clearInterval", "Promise", "Array", "Object", "Map", "Set", "WeakMap", "WeakSet", "JSON", "Math", "Date", "RegExp", "Error", "TypeError", "Symbol", "BigInt", "Number", "String", "Boolean", "Record", "Partial", "Required", "Readonly", "Pick", "Omit", "Exclude", "Extract", "ReturnType", "Awaited", "parseInt", "parseFloat", "isNaN", "isFinite", "require"])
	elif fam == "rust":
		words = PackedStringArray(["i8", "i16", "i32", "i64", "i128", "isize", "u8", "u16", "u32", "u64", "u128", "usize", "f32", "f64", "bool", "char", "str", "String", "Vec", "Option", "Result", "Some", "None", "Ok", "Err", "Box", "Rc", "Arc", "RefCell", "Mutex", "HashMap", "HashSet", "BTreeMap", "Path", "PathBuf", "Cow", "Pin", "Future"])
	elif fam == "go":
		words = PackedStringArray(["make", "new", "len", "cap", "append", "copy", "delete", "close", "panic", "recover", "complex", "real", "imag", "clear", "min", "max", "error", "string", "int", "int8", "int16", "int32", "int64", "uint", "uint8", "uint16", "uint32", "uint64", "uintptr", "float32", "float64", "bool", "byte", "rune", "any", "comparable"])
	elif fam == "sql":
		words = PackedStringArray(["count", "sum", "avg", "min", "max", "coalesce", "nullif", "cast", "now", "current_timestamp", "lower", "upper", "trim", "substr", "substring", "length", "concat", "integer", "int", "bigint", "smallint", "serial", "bigserial", "numeric", "decimal", "real", "double", "varchar", "char", "text", "boolean", "bool", "date", "timestamp", "timestamptz", "json", "jsonb", "uuid", "bytea"])
	elif fam == "cfamily":
		words = PackedStringArray(["std", "size_t", "uint8_t", "uint16_t", "uint32_t", "uint64_t", "int8_t", "int16_t", "int32_t", "int64_t", "printf", "fprintf", "snprintf", "malloc", "calloc", "realloc", "free", "memcpy", "memset", "strlen", "vector", "string", "map", "unordered_map", "set", "pair", "tuple", "optional", "unique_ptr", "shared_ptr", "cout", "cerr", "endl", "String", "List", "Map", "Set", "ArrayList", "HashMap", "Optional", "Stream", "Task", "IEnumerable", "Console", "System", "vec2", "vec3", "vec4", "mat3", "mat4", "sampler2D"])
	var d: Dictionary = {}
	for w in words:
		d[w] = true
	return d

static func _is_ascii_alpha(ch: String) -> bool:
	var c: int = ch.unicode_at(0)
	return (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95 or c == 36

static func _is_ascii_digit(ch: String) -> bool:
	var c: int = ch.unicode_at(0)
	return c >= 48 and c <= 57

static func _is_pascal_type(word: String) -> bool:
	if word.length() < 2:
		return false
	var first: int = word.unicode_at(0)
	if first < 65 or first > 90:
		return false
	for idx in range(1, word.length()):
		var cc: int = word.unicode_at(idx)
		if cc >= 97 and cc <= 122:
			return true
	return false

static func _is_upper_const(word: String) -> bool:
	if word.length() < 3:
		return false
	for idx in range(word.length()):
		var cc: int = word.unicode_at(idx)
		var ok: bool = (cc >= 65 and cc <= 90) or (cc >= 48 and cc <= 57) or cc == 95
		if not ok:
			return false
	return true

static func _highlight_html_tag(tag_str: String, c_kw: String, c_prop: String, c_str: String) -> String:
	var n: int = tag_str.length()
	if n < 2:
		return escape_bbcode(tag_str)
	var out: PackedStringArray = PackedStringArray()
	var i: int = 0
	# Открывающий '<' или '</' или '<!' или '<?'
	var open_end: int = 1
	if n > 1:
		var s1: String = tag_str.substr(1, 1)
		if s1 == "/" or s1 == "!" or s1 == "?":
			open_end = 2
	var tn_end: int = open_end
	while tn_end < n:
		var tc: String = tag_str.substr(tn_end, 1)
		if tc == " " or tc == "\t" or tc == "\n" or tc == ">" or tc == "/":
			break
		tn_end += 1
	out.append("[color=%s]%s[/color]" % [c_kw, escape_bbcode(tag_str.substr(0, tn_end))])
	i = tn_end
	while i < n:
		var c: String = tag_str.substr(i, 1)
		if c == "\"" or c == "'":
			var j: int = i + 1
			while j < n and tag_str.substr(j, 1) != c:
				j += 1
			if j < n:
				j += 1
			out.append("[color=%s]%s[/color]" % [c_str, escape_bbcode(tag_str.substr(i, j - i))])
			i = j
			continue
		if c == ">" or (c == "/" and i + 1 < n and tag_str.substr(i + 1, 1) == ">"):
			var cl_len: int = 2 if c == "/" else 1
			out.append("[color=%s]%s[/color]" % [c_kw, escape_bbcode(tag_str.substr(i, cl_len))])
			i += cl_len
			continue
		if _is_ascii_alpha(c) or c == ":" or c == "@" or c == "-":
			var j2: int = i + 1
			while j2 < n:
				var c2: String = tag_str.substr(j2, 1)
				if c2 == "=" or c2 == " " or c2 == "\t" or c2 == "\n" or c2 == ">" or c2 == "/":
					break
				j2 += 1
			out.append("[color=%s]%s[/color]" % [c_prop, escape_bbcode(tag_str.substr(i, j2 - i))])
			i = j2
			continue
		out.append(escape_bbcode(c))
		i += 1
	return "".join(out)

static func _is_py_str_prefix(s: String) -> bool:
	var lo: String = s.to_lower()
	return lo == "f" or lo == "r" or lo == "b" or lo == "u" or lo == "fr" or lo == "rf" or lo == "br" or lo == "rb"

static func highlight_code_bbcode(code: String, lang: String = "") -> String:
	var src: String = code.replace("\r\n", "\n")
	if src.length() > 32000:
		return escape_bbcode(src)
	var l: String = lang.strip_edges().to_lower()
	var fam: String = "generic"
	var hash_comm: bool = true
	var slash_comm: bool = true
	var dash_comm: bool = false
	var ci_kw: bool = false
	var is_json: bool = false
	var is_yaml: bool = false
	var is_css: bool = false
	var is_html: bool = false
	var is_diff: bool = false
	var is_c_preproc: bool = false
	var is_py: bool = false
	var is_shell: bool = false
	var is_rust: bool = false

	if l == "gdscript" or l == "gd" or l == "godot":
		fam = "gdscript"
		slash_comm = false
	elif l == "python" or l == "py" or l == "python3" or l == "py3" or l == "pyi" or l == "cython":
		fam = "python"
		is_py = true
		slash_comm = false
	elif l == "js" or l == "javascript" or l == "mjs" or l == "cjs" or l == "ts" or l == "typescript" or l == "jsx" or l == "tsx":
		fam = "js"
		hash_comm = false
	elif l == "rs" or l == "rust":
		fam = "rust"
		is_rust = true
		hash_comm = false
	elif l == "go" or l == "golang":
		fam = "go"
		hash_comm = false
	elif l == "c" or l == "h" or l == "cpp" or l == "cxx" or l == "cc" or l == "hpp" or l == "c++" or l == "cs" or l == "csharp" or l == "c#" or l == "java" or l == "kt" or l == "kotlin" or l == "swift" or l == "dart" or l == "php" or l == "rb" or l == "ruby" or l == "glsl" or l == "gdshader" or l == "shader" or l == "hlsl":
		fam = "cfamily"
		is_c_preproc = (l == "c" or l == "h" or l == "cpp" or l == "cxx" or l == "cc" or l == "hpp" or l == "c++" or l == "glsl" or l == "gdshader" or l == "shader" or l == "hlsl")
		hash_comm = (l == "rb" or l == "ruby" or l == "php")
		if l == "rb" or l == "ruby":
			slash_comm = false
		if l == "php":
			is_shell = true
	elif l == "sql" or l == "postgres" or l == "postgresql" or l == "sqlite" or l == "mysql" or l == "tsql" or l == "plsql":
		fam = "sql"
		hash_comm = false
		dash_comm = true
		ci_kw = true
	elif l == "sh" or l == "bash" or l == "zsh" or l == "shell" or l == "fish" or l == "ps1" or l == "powershell" or l == "pwsh" or l == "bat" or l == "cmd":
		fam = "shell"
		is_shell = true
		slash_comm = false
		ci_kw = (l == "ps1" or l == "powershell" or l == "pwsh" or l == "bat" or l == "cmd")
	elif l == "lua":
		fam = "lua"
		hash_comm = false
		slash_comm = false
		dash_comm = true
	elif l == "dockerfile" or l == "docker":
		fam = "docker"
		slash_comm = false
		ci_kw = true
	elif l == "json" or l == "jsonc":
		fam = "json"
		is_json = true
		hash_comm = false
		slash_comm = (l == "jsonc")
	elif l == "css" or l == "scss" or l == "sass" or l == "less":
		is_css = true
		is_yaml = true
		slash_comm = true
		hash_comm = false
	elif l == "yaml" or l == "yml" or l == "toml" or l == "ini" or l == "cfg" or l == "conf" or l == "env" or l == "dotenv" or l == "makefile" or l == "make" or l == "mk":
		fam = "yaml"
		is_yaml = true
		slash_comm = false
		hash_comm = true
		ci_kw = (l == "yaml" or l == "yml")
	elif l == "html" or l == "htm" or l == "xml" or l == "svg" or l == "vue" or l == "svelte":
		is_html = true
		hash_comm = false
		slash_comm = false
	elif l == "diff" or l == "patch":
		is_diff = true

	var dark: bool = ThemeManager.is_dark()
	var c_kw: String = "#c084fc" if dark else "#7c3aed"
	var c_str: String = "#6ee7b7" if dark else "#0f766e"
	var c_num: String = "#fbbf24" if dark else "#b45309"
	var c_com: String = "#64748b" if dark else "#64748b"
	var c_fn: String = "#60a5fa" if dark else "#1d4ed8"
	var c_type: String = "#38bdf8" if dark else "#0369a1"
	var c_dec: String = "#f472b6" if dark else "#be185d"
	var c_prop: String = "#22d3ee" if dark else "#0e7490"
	var c_del: String = "#f87171" if dark else "#dc2626"

	# Спецрежим для diff / patch
	if is_diff:
		var d_lines: PackedStringArray = src.split("\n")
		var d_out: PackedStringArray = PackedStringArray()
		for dl in d_lines:
			if dl.begins_with("+++") or dl.begins_with("---"):
				d_out.append("[color=%s][b]%s[/b][/color]" % [c_com, escape_bbcode(dl)])
			elif dl.begins_with("@@"):
				d_out.append("[color=%s]%s[/color]" % [c_prop, escape_bbcode(dl)])
			elif dl.begins_with("+"):
				d_out.append("[color=%s]%s[/color]" % [c_str, escape_bbcode(dl)])
			elif dl.begins_with("-"):
				d_out.append("[color=%s]%s[/color]" % [c_del, escape_bbcode(dl)])
			else:
				d_out.append(escape_bbcode(dl))
		return "\n".join(d_out)

	var kw_dict: Dictionary = _get_lang_keywords(fam)
	var bi_dict: Dictionary = _get_lang_builtins(fam)
	var n: int = src.length()
	var i: int = 0
	var out: PackedStringArray = PackedStringArray()

	while i < n:
		var ch: String = src.substr(i, 1)
		var nxt: String = src.substr(i + 1, 1) if i + 1 < n else ""

		# HTML/XML теги и комментарии
		if is_html:
			if src.substr(i, 4) == "<!--":
				var cend: int = src.find("-->", i + 4)
				var cstop: int = n if cend == -1 else cend + 3
				out.append("[color=%s][i]%s[/i][/color]" % [c_com, escape_bbcode(src.substr(i, cstop - i))])
				i = cstop
				continue
			if ch == "<":
				var gt: int = src.find(">", i + 1)
				if gt != -1:
					out.append(_highlight_html_tag(src.substr(i, gt - i + 1), c_kw, c_prop, c_str))
					i = gt + 1
					continue

		# Блочные комментарии /* ... */
		if slash_comm and ch == "/" and nxt == "*":
			var bend: int = src.find("*/", i + 2)
			var bstop: int = n if bend == -1 else bend + 2
			out.append("[color=%s][i]%s[/i][/color]" % [c_com, escape_bbcode(src.substr(i, bstop - i))])
			i = bstop
			continue

		# Директивы препроцессора C/C++/GLSL (#include, #define, #pragma) и атрибуты Rust (#[...])
		if is_c_preproc and ch == "#":
			var p_nl: int = src.find("\n", i)
			var p_stop: int = n if p_nl == -1 else p_nl
			out.append("[color=%s]%s[/color]" % [c_dec, escape_bbcode(src.substr(i, p_stop - i))])
			i = p_stop
			continue
		if is_rust and ch == "#" and (nxt == "[" or (nxt == "!" and i + 2 < n and src.substr(i + 2, 1) == "[")):
			var r_end: int = src.find("]", i + 1)
			if r_end != -1:
				out.append("[color=%s]%s[/color]" % [c_dec, escape_bbcode(src.substr(i, r_end - i + 1))])
				i = r_end + 1
				continue

		# Строчные комментарии //, #, --
		if (slash_comm and ch == "/" and nxt == "/") or (hash_comm and ch == "#") or (dash_comm and ch == "-" and nxt == "-"):
			var nl: int = src.find("\n", i)
			var lstop: int = n if nl == -1 else nl
			out.append("[color=%s][i]%s[/i][/color]" % [c_com, escape_bbcode(src.substr(i, lstop - i))])
			i = lstop
			continue

		# CSS hex-цвета (#rrggbb)
		if is_css and ch == "#" and nxt != "" and (_is_ascii_digit(nxt) or (nxt >= "a" and nxt <= "f") or (nxt >= "A" and nxt <= "F")):
			var hc: int = i + 1
			while hc < n:
				var hch: String = src.substr(hc, 1)
				if not (_is_ascii_digit(hch) or (hch >= "a" and hch <= "f") or (hch >= "A" and hch <= "F")):
					break
				hc += 1
			out.append("[color=%s]%s[/color]" % [c_num, escape_bbcode(src.substr(i, hc - i))])
			i = hc
			continue

		# TOML / INI секции [section.name] в начале строки
		if is_yaml and not is_css and ch == "[" and (i == 0 or src.substr(i - 1, 1) == "\n"):
			var s_rb: int = src.find("]", i + 1)
			var s_nl: int = src.find("\n", i + 1)
			if s_rb != -1 and (s_nl == -1 or s_rb < s_nl):
				out.append("[color=%s][b]%s[/b][/color]" % [c_dec, escape_bbcode(src.substr(i, s_rb - i + 1))])
				i = s_rb + 1
				continue

		# Python / GDScript префиксы строк f"...", r'...', b"""...""", fr"..."
		if is_py and _is_ascii_alpha(ch):
			var p_len: int = 0
			if i + 2 < n and _is_py_str_prefix(src.substr(i, 2)) and (src.substr(i + 2, 1) == "\"" or src.substr(i + 2, 1) == "'"):
				p_len = 2
			elif i + 1 < n and _is_py_str_prefix(ch) and (nxt == "\"" or nxt == "'"):
				p_len = 1
			if p_len > 0:
				var q_pos: int = i + p_len
				var q_ch: String = src.substr(q_pos, 1)
				var q_tri: String = q_ch + q_ch + q_ch
				if src.substr(q_pos, 3) == q_tri:
					var jt: int = src.find(q_tri, q_pos + 3)
					var t_stop: int = n if jt == -1 else jt + 3
					out.append("[color=%s]%s[/color]" % [c_str, escape_bbcode(src.substr(i, t_stop - i))])
					i = t_stop
					continue
				var js: int = q_pos + 1
				while js < n:
					var jsc: String = src.substr(js, 1)
					if jsc == "\\":
						js += 2
						continue
					if jsc == q_ch:
						js += 1
						break
					if jsc == "\n":
						break
					js += 1
				out.append("[color=%s]%s[/color]" % [c_str, escape_bbcode(src.substr(i, js - i))])
				i = js
				continue

		# Тройные кавычки """...""" и '''...''' (Python / GDScript / Kotlin / Swift)
		if (ch == "\"" or ch == "'") and src.substr(i, 3) == (ch + ch + ch):
			var tri_q: String = ch + ch + ch
			var jt2: int = i + 3
			while jt2 < n:
				if src.substr(jt2, 1) == "\\":
					jt2 += 2
					continue
				if src.substr(jt2, 3) == tri_q:
					jt2 += 3
					break
				jt2 += 1
			out.append("[color=%s]%s[/color]" % [c_str, escape_bbcode(src.substr(i, jt2 - i))])
			i = jt2
			continue

		# Строки "...", '...', backtick
		if ch == "\"" or ch == "'" or ch.unicode_at(0) == 96:
			var j: int = i + 1
			while j < n:
				var jc: String = src.substr(j, 1)
				if jc == "\\":
					j += 2
					continue
				if jc == ch:
					j += 1
					break
				if jc == "\n" and ch.unicode_at(0) != 96:
					break
				j += 1
			var lit: String = src.substr(i, j - i)
			var col_s: String = c_str
			if is_json and ch == "\"":
				var kk: int = j
				while kk < n and (src.substr(kk, 1) == " " or src.substr(kk, 1) == "\t"):
					kk += 1
				if kk < n and src.substr(kk, 1) == ":":
					col_s = c_prop
			out.append("[color=%s]%s[/color]" % [col_s, escape_bbcode(lit)])
			i = j
			continue

		# Переменные Shell / PowerShell / PHP ($var, $ENV:PATH, $ {VAR})
		if is_shell and ch == "$":
			if nxt == "{":
				var cb: int = src.find("}", i + 2)
				if cb != -1:
					out.append("[color=%s]%s[/color]" % [c_prop, escape_bbcode(src.substr(i, cb - i + 1))])
					i = cb + 1
					continue
			elif nxt != "" and (_is_ascii_alpha(nxt) or _is_ascii_digit(nxt) or nxt == "_" or nxt == "?" or nxt == "@"):
				var jv: int = i + 1
				while jv < n:
					var cv: String = src.substr(jv, 1)
					if not (_is_ascii_alpha(cv) or _is_ascii_digit(cv) or cv == ":"):
						break
					jv += 1
				out.append("[color=%s]%s[/color]" % [c_prop, escape_bbcode(src.substr(i, jv - i))])
				i = jv
				continue

		# Декораторы @export, @onready, @dataclass, @media, @Component
		if ch == "@" and nxt != "" and _is_ascii_alpha(nxt):
			var j2: int = i + 1
			while j2 < n:
				var c2: String = src.substr(j2, 1)
				if not (_is_ascii_alpha(c2) or _is_ascii_digit(c2) or c2 == "." or (is_css and c2 == "-")):
					break
				j2 += 1
			out.append("[color=%s]%s[/color]" % [c_dec, escape_bbcode(src.substr(i, j2 - i))])
			i = j2
			continue

		# Числа (десятичные, 0x.., 0b.., 1_000, 1e-5, CSS-единицы)
		if _is_ascii_digit(ch):
			var j3: int = i + 1
			while j3 < n:
				var c3: String = src.substr(j3, 1)
				if not (_is_ascii_digit(c3) or c3 == "." or c3 == "_" or c3 == "x" or c3 == "X" or c3 == "b" or c3 == "B" or c3 == "o" or c3 == "O" or c3 == "e" or c3 == "E" or (c3 >= "a" and c3 <= "f") or (c3 >= "A" and c3 <= "F")):
					break
				j3 += 1
			if is_css and j3 < n:
				var u_end: int = j3
				while u_end < n and (_is_ascii_alpha(src.substr(u_end, 1)) or src.substr(u_end, 1) == "%"):
					u_end += 1
				j3 = u_end
			out.append("[color=%s]%s[/color]" % [c_num, escape_bbcode(src.substr(i, j3 - i))])
			i = j3
			continue

		# Идентификаторы, ключевые слова, встроенные функции/типы, функции, константы
		if _is_ascii_alpha(ch):
			var j4: int = i + 1
			while j4 < n:
				var c4: String = src.substr(j4, 1)
				if not (_is_ascii_alpha(c4) or _is_ascii_digit(c4) or ((is_yaml or is_shell) and c4 == "-")):
					break
				j4 += 1
			var word: String = src.substr(i, j4 - i)
			var look: String = word.to_lower() if ci_kw else word
			var pk: int = j4
			while pk < n and (src.substr(pk, 1) == " " or src.substr(pk, 1) == "\t"):
				pk += 1
			var next_non_ws: String = src.substr(pk, 1) if pk < n else ""
			if is_yaml and (next_non_ws == ":" or (not is_css and next_non_ws == "=")):
				out.append("[color=%s]%s[/color]" % [c_prop, escape_bbcode(word)])
			elif kw_dict.has(look):
				out.append("[color=%s][b]%s[/b][/color]" % [c_kw, escape_bbcode(word)])
			elif is_rust and next_non_ws == "!":
				out.append("[color=%s]%s![/color]" % [c_dec, escape_bbcode(word)])
				j4 = pk + 1
			elif bi_dict.has(look):
				out.append("[color=%s]%s[/color]" % [c_type, escape_bbcode(word)])
			elif next_non_ws == "(":
				out.append("[color=%s]%s[/color]" % [c_fn, escape_bbcode(word)])
			elif is_py and word.begins_with("__") and word.ends_with("__") and word.length() > 4:
				out.append("[color=%s]%s[/color]" % [c_prop, escape_bbcode(word)])
			elif _is_pascal_type(word):
				out.append("[color=%s]%s[/color]" % [c_type, escape_bbcode(word)])
			elif _is_upper_const(word):
				out.append("[color=%s]%s[/color]" % [c_num, escape_bbcode(word)])
			else:
				out.append(escape_bbcode(word))
			i = j4
			continue

		out.append(escape_bbcode(ch))
		i += 1

	return "".join(out)

static func create_base_theme(font_size: int = 16) -> Theme:
	return ThemeManager.create_theme(font_size)

static func make_flat_stylebox(bg: Color, border: Color, border_w: int = 1, radius: int = 10, pad_h: int = 10, pad_v: int = 4, shadow_sz: int = 0, shadow_alpha: float = 0.0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if shadow_sz > 0 and shadow_alpha > 0.0:
		sb.shadow_color = Color(0, 0, 0, shadow_alpha)
		sb.shadow_size = shadow_sz
	return sb

static func apply_accent_button_style(btn: Button, active: bool, radius: int = 8, pad_h: int = 10, pad_v: int = 4) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var dark: bool = ThemeManager.is_dark()
	var p: Dictionary = ThemeManager.get_palette()
	var accent: Color = p["accent"]
	var sig: String = "%d:%d:%d:%d:%d:%s" % [1 if active else 0, 1 if dark else 0, radius, pad_h, pad_v, accent.to_html(false)]
	if btn.has_meta("_mw_accent_sig") and str(btn.get_meta("_mw_accent_sig")) == sig:
		return
	btn.set_meta("_mw_accent_sig", sig)
	if active:
		var sb: StyleBoxFlat = make_flat_stylebox(Color(accent.r, accent.g, accent.b, 0.22), accent, 1, radius, pad_h, pad_v)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", make_flat_stylebox(Color(accent.r, accent.g, accent.b, 0.30), accent, 1, radius, pad_h, pad_v))
		btn.add_theme_color_override("font_color", accent)
		btn.add_theme_color_override("font_hover_color", accent)
	else:
		btn.remove_theme_stylebox_override("normal")
		btn.remove_theme_stylebox_override("hover")
		btn.remove_theme_color_override("font_color")
		btn.remove_theme_color_override("font_hover_color")

static func _on_touch_gui_input(event: InputEvent, node: Variant) -> void:
	if event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if not (OS.has_feature("android") or OS.has_feature("ios")) and sd.device == -1:
			return
		var rel: Variant = event.get("relative")
		if rel != null and rel is Vector2:
			var dy: float = (rel as Vector2).y
			if node.has_method("get_v_scroll_bar"):
				var sb: Variant = node.call("get_v_scroll_bar")
				if sb != null and sb.get("visible"):
					sb.set("value", sb.get("value") - dy)
			elif "scroll_vertical" in node:
				node.set("scroll_vertical", node.get("scroll_vertical") - dy)

static func enable_touch_scroll(node: Variant) -> void:
	if not (node is Control):
		return
	var ctrl: Control = node
	ctrl.gui_input.connect(_on_touch_gui_input.bind(node))

# ===== АДАПТИВНЫЕ ШРИФТЫ, КЛАВИАТУРА, ВЕРХНИЙ ВЫРЕЗ И ПЛАВНЫЕ АНИМАЦИИ =====

static func ui_font_size(delta: int = 0, min_sz: int = 13) -> int:
	return maxi(min_sz, ThemeManager.last_font_size + delta)

static func caption_font_size() -> int:
	return maxi(13, int(roundf(float(ThemeManager.last_font_size) * 0.88)))

static func heading_font_size() -> int:
	return maxi(15, int(roundf(float(ThemeManager.last_font_size) * 1.15)))

static func get_virtual_keyboard_height_px(force_probe: bool = false, allow_android_probe: bool = true) -> int:
	var ds_px: int = 0
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		ds_px = DisplayServer.virtual_keyboard_get_height()
	if ds_px > 0:
		_android_kb_cache_px = ds_px
		_android_kb_cache_ms = Time.get_ticks_msec()
		return ds_px
	if not OS.has_feature("android"):
		return 0
	if not allow_android_probe and not force_probe:
		return _android_kb_cache_px
	var now_ms: int = Time.get_ticks_msec()
	if not force_probe and (now_ms - _android_kb_cache_ms) < 55:
		return _android_kb_cache_px
	_android_kb_cache_ms = now_ms
	_android_kb_cache_px = _query_android_keyboard_height_px()
	return _android_kb_cache_px

static func _query_android_keyboard_height_px() -> int:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return 0
	var rt: Object = Engine.get_singleton("AndroidRuntime")
	if rt == null or not rt.has_method("getActivity"):
		return 0
	var act_j: Variant = rt.call("getActivity")
	if act_j == null or not (act_j is JavaObject):
		return 0
	var win_j: Variant = (act_j as JavaObject).call("getWindow")
	if JavaClassWrapper.get_exception() != null or win_j == null or not (win_j is JavaObject):
		return 0
	var decor_j: Variant = (win_j as JavaObject).call("getDecorView")
	if JavaClassWrapper.get_exception() != null or decor_j == null or not (decor_j is JavaObject):
		return 0
	var best_px: int = 0
	var decor_h: int = int((decor_j as JavaObject).call("getHeight"))
	if JavaClassWrapper.get_exception() != null or decor_h <= 0:
		decor_h = DisplayServer.window_get_size().y
	# 1. Android WindowInsets (Type.ime() = 8 на API 30+ и getSystemWindowInsetBottom - getStableInsetBottom на API 23+)
	var root_insets: Variant = (decor_j as JavaObject).call("getRootWindowInsets")
	if JavaClassWrapper.get_exception() == null and root_insets != null and root_insets is JavaObject:
		var ri_obj: JavaObject = root_insets as JavaObject
		var ime_insets: Variant = ri_obj.call("getInsets", 8)
		if JavaClassWrapper.get_exception() == null and ime_insets != null:
			var s_insets: String = str(ime_insets)
			var b_pos: int = s_insets.find("bottom=")
			if b_pos != -1:
				var tail: String = s_insets.substr(b_pos + 7)
				var num_s: String = ""
				for ci in range(tail.length()):
					var ch: String = tail.substr(ci, 1)
					if ch >= "0" and ch <= "9":
						num_s += ch
					elif num_s != "":
						break
				if num_s != "":
					best_px = maxi(best_px, int(num_s))
		var sys_bot_v: Variant = ri_obj.call("getSystemWindowInsetBottom")
		if JavaClassWrapper.get_exception() == null and (sys_bot_v is int or sys_bot_v is float):
			var sys_bot: int = int(sys_bot_v)
			var stable_bot: int = 0
			var st_v: Variant = ri_obj.call("getStableInsetBottom")
			if JavaClassWrapper.get_exception() == null and (st_v is int or st_v is float):
				stable_bot = maxi(0, int(st_v))
			var net_ime: int = sys_bot - stable_bot
			if decor_h > 0 and net_ime > int(float(decor_h) * 0.12):
				best_px = maxi(best_px, net_ime)
			elif decor_h > 0 and sys_bot > int(float(decor_h) * 0.16):
				best_px = maxi(best_px, sys_bot)
	# 2. Универсальный фолбэк через DecorView.getWindowVisibleDisplayFrame(Rect) (работает даже в immersive_mode=true)
	var rect_cls: Variant = JavaClassWrapper.wrap("android.graphics.Rect")
	if JavaClassWrapper.get_exception() == null and rect_cls != null:
		var rect_obj: Variant = (rect_cls as JavaClass).call("Rect")
		if JavaClassWrapper.get_exception() != null or rect_obj == null:
			rect_obj = rect_cls.Rect()
		if JavaClassWrapper.get_exception() == null and rect_obj != null and rect_obj is JavaObject:
			(decor_j as JavaObject).call("getWindowVisibleDisplayFrame", rect_obj)
			if JavaClassWrapper.get_exception() == null:
				var s_rect: String = str(rect_obj)
				var c_idx: int = s_rect.rfind(",")
				var p_idx: int = s_rect.rfind(")")
				if c_idx != -1 and p_idx > c_idx:
					var vis_bottom: int = int(s_rect.substr(c_idx + 1, p_idx - c_idx - 1).strip_edges())
					if decor_h > 0 and vis_bottom > 0:
						var diff: int = decor_h - vis_bottom
						if diff > int(float(decor_h) * 0.13):
							best_px = maxi(best_px, diff)
	return best_px

static func get_virtual_keyboard_height_ui(node: Node) -> float:
	var kb_px: int = get_virtual_keyboard_height_px()
	if kb_px <= 0:
		return 0.0
	var scale_f: float = 1.0
	if node != null and node.is_inside_tree():
		var win: Window = node.get_window()
		if win != null:
			scale_f = maxf(win.content_scale_factor, 1.0)
	return ceilf(float(kb_px) / scale_f)

static func get_top_safe_inset_ui(node: Node) -> int:
	var scale_f: float = 1.0
	var is_port: bool = false
	if node != null and node.is_inside_tree():
		var win: Window = node.get_window()
		if win != null:
			scale_f = maxf(win.content_scale_factor, 1.0)
			is_port = (win.size.x < win.size.y)
	var want_top: bool = ThemeManager.top_inset_portrait if is_port else ThemeManager.top_inset_landscape
	if not want_top:
		return 6
	var safe_r: Rect2i = DisplayServer.get_display_safe_area()
	var safe_top_px: int = int(ceilf(float(safe_r.position.y) / scale_f))
	return clampi(safe_top_px, 28, 56) if safe_top_px > 6 else 30

static func is_press_event(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		return mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if ev is InputEventScreenTouch:
		return (ev as InputEventScreenTouch).pressed
	return false

static func get_event_global_pos(ev: InputEvent) -> Vector2:
	if ev is InputEventMouseButton:
		return (ev as InputEventMouseButton).global_position
	if ev is InputEventScreenTouch:
		return (ev as InputEventScreenTouch).position
	return Vector2(-99999.0, -99999.0)

static func _kill_anim_tween(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if ctrl.has_meta("_mw_anim_tween"):
		var old_tw: Variant = ctrl.get_meta("_mw_anim_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
		ctrl.remove_meta("_mw_anim_tween")

static func animate_popup_open(ctrl: Control, _slide_px: float = 0.0, duration: float = UI_ANIM_DURATION) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	_kill_anim_tween(ctrl)
	ctrl.pivot_offset = Vector2(ctrl.size.x * 0.5, 0.0)
	ctrl.scale = Vector2(0.96, 0.84)
	ctrl.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw: Tween = ctrl.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.016)
	tw.tween_callback(func():
		if is_instance_valid(ctrl):
			ctrl.pivot_offset = Vector2(ctrl.size.x * 0.5, 0.0)
	)
	tw.tween_property(ctrl, "scale", Vector2.ONE, duration)
	tw.parallel().tween_property(ctrl, "modulate:a", 1.0, duration)
	ctrl.set_meta("_mw_anim_tween", tw)

static func animate_popup_close(ctrl: Control, on_done: Callable, _slide_px: float = 0.0, duration: float = UI_ANIM_DURATION) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_inside_tree() or not ctrl.visible:
		if on_done.is_valid():
			on_done.call()
		return
	_kill_anim_tween(ctrl)
	ctrl.pivot_offset = Vector2(ctrl.size.x * 0.5, 0.0)
	var tw: Tween = ctrl.create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_IN)
	tw.tween_property(ctrl, "scale", Vector2(0.96, 0.84), duration)
	tw.tween_property(ctrl, "modulate:a", 0.0, duration)
	tw.finished.connect(func():
		if is_instance_valid(ctrl):
			ctrl.scale = Vector2.ONE
			ctrl.modulate.a = 1.0
		if on_done.is_valid():
			on_done.call()
	)
	ctrl.set_meta("_mw_anim_tween", tw)

static func animate_modal_open(backdrop: Control, card: Control, duration: float = UI_ANIM_DURATION) -> void:
	if card == null or not is_instance_valid(card) or not card.is_inside_tree():
		return
	_kill_anim_tween(card)
	if backdrop != null and is_instance_valid(backdrop):
		_kill_anim_tween(backdrop)
		backdrop.modulate.a = 0.0
		var btw: Tween = backdrop.create_tween()
		btw.set_trans(Tween.TRANS_CUBIC)
		btw.set_ease(Tween.EASE_OUT)
		btw.tween_interval(0.016)
		btw.tween_property(backdrop, "modulate:a", 1.0, duration)
		backdrop.set_meta("_mw_anim_tween", btw)
	var target_y: float = card.position.y
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.93, 0.93)
	card.position.y = target_y + 18.0
	card.modulate.a = 0.0
	var tw: Tween = card.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.016)
	tw.tween_callback(func():
		if is_instance_valid(card):
			card.pivot_offset = card.size * 0.5
	)
	tw.tween_property(card, "scale", Vector2.ONE, duration)
	tw.parallel().tween_property(card, "position:y", target_y, duration)
	tw.parallel().tween_property(card, "modulate:a", 1.0, duration)
	card.set_meta("_mw_anim_tween", tw)

static func animate_modal_close(backdrop: Control, card: Control, on_done: Callable, duration: float = UI_ANIM_DURATION) -> void:
	if card == null or not is_instance_valid(card) or not card.is_inside_tree():
		if on_done.is_valid():
			on_done.call()
		return
	_kill_anim_tween(card)
	if backdrop != null and is_instance_valid(backdrop):
		_kill_anim_tween(backdrop)
		var btw: Tween = backdrop.create_tween()
		btw.set_trans(Tween.TRANS_CUBIC)
		btw.set_ease(Tween.EASE_IN)
		btw.tween_property(backdrop, "modulate:a", 0.0, duration)
		backdrop.set_meta("_mw_anim_tween", btw)
	var orig_y: float = card.position.y
	card.pivot_offset = card.size * 0.5
	var tw: Tween = card.create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_IN)
	tw.tween_property(card, "scale", Vector2(0.94, 0.94), duration)
	tw.tween_property(card, "position:y", orig_y + 16.0, duration)
	tw.tween_property(card, "modulate:a", 0.0, duration)
	tw.finished.connect(func():
		if is_instance_valid(card):
			card.scale = Vector2.ONE
			card.position.y = orig_y
			card.modulate.a = 1.0
		if backdrop != null and is_instance_valid(backdrop):
			backdrop.modulate.a = 1.0
		if on_done.is_valid():
			on_done.call()
	)
	card.set_meta("_mw_anim_tween", tw)

static func animate_collapsible(ctrl: Control, show_it: bool, duration: float = UI_ANIM_DURATION) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	_kill_anim_tween(ctrl)
	if not ctrl.is_inside_tree():
		ctrl.visible = show_it
		ctrl.scale = Vector2.ONE
		ctrl.modulate.a = 1.0
		return
	if show_it:
		ctrl.visible = true
		ctrl.pivot_offset = Vector2(ctrl.size.x * 0.5, 0.0)
		ctrl.scale = Vector2(1.0, 0.82)
		ctrl.modulate.a = 0.0
		var tw: Tween = ctrl.create_tween()
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.016)
		tw.tween_callback(func():
			if is_instance_valid(ctrl):
				ctrl.pivot_offset = Vector2(ctrl.size.x * 0.5, 0.0)
		)
		tw.tween_property(ctrl, "scale", Vector2.ONE, duration)
		tw.parallel().tween_property(ctrl, "modulate:a", 1.0, duration)
		ctrl.set_meta("_mw_anim_tween", tw)
	else:
		if not ctrl.visible:
			return
		ctrl.pivot_offset = Vector2(ctrl.size.x * 0.5, 0.0)
		var tw: Tween = ctrl.create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.set_ease(Tween.EASE_IN)
		tw.tween_property(ctrl, "scale", Vector2(1.0, 0.82), duration)
		tw.tween_property(ctrl, "modulate:a", 0.0, duration)
		tw.finished.connect(func():
			if is_instance_valid(ctrl):
				ctrl.visible = false
				ctrl.scale = Vector2.ONE
				ctrl.modulate.a = 1.0
		)
		ctrl.set_meta("_mw_anim_tween", tw)

static func create_center_map_icon(col: Color) -> ImageTexture:
	var key: String = col.to_html(true)
	if _center_map_icon_cache.has(key):
		return _center_map_icon_cache[key] as ImageTexture
	var sz: int = 16
	var img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx: float = 7.5
	var cy: float = 7.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = float(x) - cx
			var dy: float = float(y) - cy
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = 0.0
			# Внешнее кольцо прицела (радиус ~4.7)
			var ring_d: float = absf(d - 4.7)
			if ring_d < 1.15:
				a = maxf(a, clampf(1.0 - maxf(0.0, ring_d - 0.35) / 0.80, 0.0, 1.0))
			# Центральная точка (радиус ~1.7)
			if d < 2.1:
				a = maxf(a, clampf(1.0 - maxf(0.0, d - 1.25) / 0.85, 0.0, 1.0))
			# 4 короткие засечки (север, юг, запад, восток)
			if (x == 7 or x == 8) and (y <= 1 or y >= 14):
				a = maxf(a, 0.92)
			if (y == 7 or y == 8) and (x <= 1 or x >= 14):
				a = maxf(a, 0.92)
			if a > 0.01:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * a))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_center_map_icon_cache[key] = tex
	return tex

static func apply_lime_icon_border(src: Image, limit_window_size: bool = false) -> Image:
	if src == null or src.is_empty():
		return src
	var img: Image = src.duplicate()
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if limit_window_size and (img.get_width() > 256 or img.get_height() > 256):
		img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var s: float = float(mini(w, h))
	if s < 8.0:
		return img

	# Идемпотентность: если яркая салатовая подсветка контура уже нанесена — не дублируем
	var lime_hits: int = 0
	var transparent_cnt: int = 0
	var total: int = w * h
	var dist: PackedFloat32Array = PackedFloat32Array()
	dist.resize(total)
	var big_d: float = 100000.0
	for y in range(h):
		var row: int = y * w
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.2:
				transparent_cnt += 1
			if c.a > 0.78 and c.g > 0.88 and c.r > 0.35 and c.r < 0.74 and c.b < 0.25:
				lime_hits += 1
			dist[row + x] = 0.0 if c.a >= 0.45 else big_d

	if lime_hits >= maxi(12, int(s * 0.45)):
		return img

	var out: Image = img.duplicate()
	var lime_bright: Color = Color("#8CFF1A")
	var lime_glow: Color = Color("#7CFF00")

	if transparent_cnt > maxi(8, int(float(total) * 0.025)):
		# 2-проходное точное преобразование расстояний (Chamfer 8-connected) по силуэту существующей иконки
		for y in range(h):
			var row: int = y * w
			for x in range(w):
				var d: float = dist[row + x]
				if d == 0.0:
					continue
				if x > 0:
					d = minf(d, dist[row + x - 1] + 1.0)
				if y > 0:
					var prow: int = (y - 1) * w
					d = minf(d, dist[prow + x] + 1.0)
					if x > 0:
						d = minf(d, dist[prow + x - 1] + 1.4142)
					if x < w - 1:
						d = minf(d, dist[prow + x + 1] + 1.4142)
				dist[row + x] = d
		for y in range(h - 1, -1, -1):
			var row: int = y * w
			for x in range(w - 1, -1, -1):
				var d: float = dist[row + x]
				if d == 0.0:
					continue
				if x < w - 1:
					d = minf(d, dist[row + x + 1] + 1.0)
				if y < h - 1:
					var nrow: int = (y + 1) * w
					d = minf(d, dist[nrow + x] + 1.0)
					if x > 0:
						d = minf(d, dist[nrow + x - 1] + 1.4142)
					if x < w - 1:
						d = minf(d, dist[nrow + x + 1] + 1.4142)
				dist[row + x] = d

		var stroke_w: float = maxf(2.0, s * 0.03)
		var glow_r: float = maxf(5.0, s * 0.072)
		var rim_w: float = maxf(1.5, s * 0.022)
		for y in range(h):
			var row: int = y * w
			for x in range(w):
				var src_c: Color = img.get_pixel(x, y)
				var d: float = dist[row + x]
				if d > 0.0 and d <= glow_r:
					var ga: float = 0.0
					var gc: Color = lime_bright
					if d <= stroke_w:
						ga = 0.96
					else:
						var t_f: float = clampf(1.0 - (d - stroke_w) / maxf(0.5, glow_r - stroke_w), 0.0, 1.0)
						ga = pow(t_f, 1.55) * 0.85
						gc = lime_bright.lerp(lime_glow, 1.0 - t_f)
					# Оригинальная иконка рисуется ПОВЕРХ подсветки (размер иконки 100% неизменен!)
					var sa: float = src_c.a
					var out_a: float = sa + ga * (1.0 - sa)
					if out_a > 0.001:
						var nr: float = (src_c.r * sa + gc.r * ga * (1.0 - sa)) / out_a
						var ng: float = (src_c.g * sa + gc.g * ga * (1.0 - sa)) / out_a
						var nb: float = (src_c.b * sa + gc.b * ga * (1.0 - sa)) / out_a
						out.set_pixel(x, y, Color(nr, ng, nb, out_a))
				elif d == 0.0:
					var edge_d: float = float(mini(mini(x, w - 1 - x), mini(y, h - 1 - y)))
					if edge_d < rim_w:
						var rim_t: float = clampf(1.0 - edge_d / rim_w, 0.0, 1.0) * 0.82
						out.set_pixel(x, y, src_c.lerp(Color(lime_bright.r, lime_bright.g, lime_bright.b, src_c.a), rim_t))
		return out

	# Если иконка полностью непрозрачная до самых краёв — мягкая салатовая подсветка по внешнему контуру без сжатия
	var edge_solid: float = maxf(2.0, s * 0.028)
	var edge_glow: float = maxf(5.0, s * 0.07)
	for y in range(h):
		for x in range(w):
			var edge_d: float = float(mini(mini(x, w - 1 - x), mini(y, h - 1 - y)))
			if edge_d <= edge_glow:
				var src_c: Color = img.get_pixel(x, y)
				var blend: float = 0.92 if edge_d <= edge_solid else pow(clampf(1.0 - (edge_d - edge_solid) / maxf(0.5, edge_glow - edge_solid), 0.0, 1.0), 1.6) * 0.65
				out.set_pixel(x, y, src_c.lerp(Color(lime_bright.r, lime_bright.g, lime_bright.b, src_c.a), blend))
	return out

static func create_tray_icon_texture(src: Image, badge_col: Color, show_badge: bool) -> ImageTexture:
	var img: Image = null
	if src != null and not src.is_empty():
		img = src.duplicate()
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		if img.get_width() != 64 or img.get_height() != 64:
			img.resize(64, 64, Image.INTERPOLATE_LANCZOS)
	else:
		img = Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color("#12161f"))
		for y in range(64):
			for x in range(64):
				if x < 3 or x >= 61 or y < 3 or y >= 61:
					img.set_pixel(x, y, Color("#8CFF1A"))
	if not show_badge:
		return ImageTexture.create_from_image(img)
	var cx: float = 47.5
	var cy: float = 47.5
	var r_fill: float = 12.8
	var r_ring: float = 15.6
	var ring_col: Color = Color(0.05, 0.07, 0.11, 0.97)
	for y in range(28, 64):
		for x in range(28, 64):
			var dx: float = float(x) + 0.5 - cx
			var dy: float = float(y) + 0.5 - cy
			var d: float = sqrt(dx * dx + dy * dy)
			if d > r_ring + 0.8:
				continue
			var dst_c: Color = img.get_pixel(x, y)
			var ring_a: float = clampf(r_ring + 0.55 - d, 0.0, 1.0) * ring_col.a
			var cur_r: float = dst_c.r
			var cur_g: float = dst_c.g
			var cur_b: float = dst_c.b
			var cur_a: float = dst_c.a
			if ring_a > 0.001:
				var out_a1: float = ring_a + cur_a * (1.0 - ring_a)
				cur_r = (ring_col.r * ring_a + cur_r * cur_a * (1.0 - ring_a)) / maxf(0.001, out_a1)
				cur_g = (ring_col.g * ring_a + cur_g * cur_a * (1.0 - ring_a)) / maxf(0.001, out_a1)
				cur_b = (ring_col.b * ring_a + cur_b * cur_a * (1.0 - ring_a)) / maxf(0.001, out_a1)
				cur_a = out_a1
			var fill_a: float = clampf(r_fill + 0.55 - d, 0.0, 1.0)
			if fill_a > 0.001:
				var hdx: float = float(x) + 0.5 - (cx - 3.6)
				var hdy: float = float(y) + 0.5 - (cy - 3.6)
				var hl: float = clampf(1.0 - sqrt(hdx * hdx + hdy * hdy) / 9.2, 0.0, 1.0) * 0.24
				var bc: Color = badge_col.lightened(hl)
				var out_a2: float = fill_a + cur_a * (1.0 - fill_a)
				cur_r = (bc.r * fill_a + cur_r * cur_a * (1.0 - fill_a)) / maxf(0.001, out_a2)
				cur_g = (bc.g * fill_a + cur_g * cur_a * (1.0 - fill_a)) / maxf(0.001, out_a2)
				cur_b = (bc.b * fill_a + cur_b * cur_a * (1.0 - fill_a)) / maxf(0.001, out_a2)
				cur_a = out_a2
			img.set_pixel(x, y, Color(cur_r, cur_g, cur_b, cur_a))
	return ImageTexture.create_from_image(img)

static func _measure_text_px(text: String, font: Font, font_size: int) -> float:
	if font != null:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return float(text.length()) * float(font_size) * 0.56

static func wrap_tooltip_to_width(text: String, font: Font, font_size: int, max_width_px: float) -> String:
	var raw: String = text.replace("\r\n", "\n").replace("\r", "\n")
	if raw.strip_edges() == "":
		return raw
	var limit_w: float = maxf(140.0, max_width_px)
	var out_lines: Array[String] = []
	var paras: PackedStringArray = raw.split("\n", true)
	for para in paras:
		if para == "":
			out_lines.append("")
			continue
		if _measure_text_px(para, font, font_size) <= limit_w:
			out_lines.append(para)
			continue
		var words: PackedStringArray = para.split(" ", false)
		var cur: String = ""
		for w in words:
			var candidate: String = w if cur == "" else (cur + " " + w)
			if _measure_text_px(candidate, font, font_size) <= limit_w:
				cur = candidate
			else:
				if cur != "":
					out_lines.append(cur)
					cur = ""
				if _measure_text_px(w, font, font_size) <= limit_w:
					cur = w
				else:
					# Принудительный перенос сверхдлинного URL/токена без пробелов
					var chunk: String = ""
					for ci in range(w.length()):
						var ch: String = w.substr(ci, 1)
						if chunk != "" and _measure_text_px(chunk + ch, font, font_size) > limit_w:
							out_lines.append(chunk)
							chunk = ch
						else:
							chunk += ch
					cur = chunk
		if cur != "":
			out_lines.append(cur)
	return "\n".join(out_lines)

static func _get_progressive_blur_fade_shader() -> Shader:
	if _blur_fade_shader != null:
		return _blur_fade_shader
	var sh: Shader = Shader.new()
	sh.code = """shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 tint_color : source_color = vec4(0.03, 0.05, 0.09, 0.84);
uniform float max_blur_px = 7.5;
uniform float from_top = 1.0;
uniform float uniform_fill = 0.0;

void fragment() {
	float t = mix(mix(UV.y, 1.0 - UV.y, from_top), 1.0, uniform_fill);
	float blur_w = smoothstep(0.0, 1.0, t);
	float tint_w = pow(blur_w, 1.15);
	float r = max_blur_px * blur_w;

	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 col = texture(screen_tex, uv).rgb * 0.20;
	if (r > 0.25) {
		float r1 = r * 0.55;
		float d1 = r1 * 0.7071;
		float d2 = r * 0.7071;
		col += texture(screen_tex, clamp(uv + vec2(r1, 0.0) * px, vec2(0.001), vec2(0.999))).rgb * 0.08;
		col += texture(screen_tex, clamp(uv + vec2(-r1, 0.0) * px, vec2(0.001), vec2(0.999))).rgb * 0.08;
		col += texture(screen_tex, clamp(uv + vec2(0.0, r1) * px, vec2(0.001), vec2(0.999))).rgb * 0.08;
		col += texture(screen_tex, clamp(uv + vec2(0.0, -r1) * px, vec2(0.001), vec2(0.999))).rgb * 0.08;
		col += texture(screen_tex, clamp(uv + vec2(d1, d1) * px, vec2(0.001), vec2(0.999))).rgb * 0.06;
		col += texture(screen_tex, clamp(uv + vec2(-d1, d1) * px, vec2(0.001), vec2(0.999))).rgb * 0.06;
		col += texture(screen_tex, clamp(uv + vec2(d1, -d1) * px, vec2(0.001), vec2(0.999))).rgb * 0.06;
		col += texture(screen_tex, clamp(uv + vec2(-d1, -d1) * px, vec2(0.001), vec2(0.999))).rgb * 0.06;
		col += texture(screen_tex, clamp(uv + vec2(r, 0.0) * px, vec2(0.001), vec2(0.999))).rgb * 0.04;
		col += texture(screen_tex, clamp(uv + vec2(-r, 0.0) * px, vec2(0.001), vec2(0.999))).rgb * 0.04;
		col += texture(screen_tex, clamp(uv + vec2(0.0, r) * px, vec2(0.001), vec2(0.999))).rgb * 0.04;
		col += texture(screen_tex, clamp(uv + vec2(0.0, -r) * px, vec2(0.001), vec2(0.999))).rgb * 0.04;
		col += texture(screen_tex, clamp(uv + vec2(d2, d2) * px, vec2(0.001), vec2(0.999))).rgb * 0.02;
		col += texture(screen_tex, clamp(uv + vec2(-d2, d2) * px, vec2(0.001), vec2(0.999))).rgb * 0.02;
		col += texture(screen_tex, clamp(uv + vec2(d2, -d2) * px, vec2(0.001), vec2(0.999))).rgb * 0.02;
		col += texture(screen_tex, clamp(uv + vec2(-d2, -d2) * px, vec2(0.001), vec2(0.999))).rgb * 0.02;
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	float ta = clamp(tint_color.a * tint_w, 0.0, 1.0);
	vec3 final_rgb = mix(col, tint_color.rgb, ta);
	float seam_a = smoothstep(0.0, 0.14, t);
	COLOR = vec4(final_rgb, seam_a);
}
"""
	_blur_fade_shader = sh
	return _blur_fade_shader

static func create_progressive_blur_fade_material(tint: Color, blur_px: float, from_top: bool, uniform_fill: bool = false) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _get_progressive_blur_fade_shader()
	mat.set_shader_parameter("tint_color", tint)
	mat.set_shader_parameter("max_blur_px", maxf(0.0, blur_px))
	mat.set_shader_parameter("from_top", 1.0 if from_top else 0.0)
	mat.set_shader_parameter("uniform_fill", 1.0 if uniform_fill else 0.0)
	return mat

static func bind_option_popup_width(opt: OptionButton, min_popup_w: int = 0) -> void:
	if opt == null or not is_instance_valid(opt):
		return
	# Открытие по отпусканию кнопки мыши предотвращает мгновенное закрытие PopupMenu
	# при mouse-up, когда список раскрывается вверх над курсором или после фокуса в LineEdit.
	opt.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	var pop: PopupMenu = opt.get_popup()
	if pop == null:
		return
	pop.allow_search = false
	if pop.has_meta("_bound_btn_width"):
		return
	pop.set_meta("_bound_btn_width", true)
	pop.about_to_popup.connect(func():
		if not is_instance_valid(opt) or not is_instance_valid(pop):
			return
		var w: int = maxi(maxi(80, min_popup_w), int(roundf(opt.size.x)))
		pop.min_size.x = w
		pop.max_size.x = maxi(w, 280)
	)

class_name SlashCommandManager
extends Node

signal commands_changed
signal shell_command_started(cmd_name: String, in_terminal: bool)
signal shell_command_finished(cmd_name: String, exit_code: int, output_text: String, timed_out: bool, in_terminal: bool)
signal _job_completed(job_id: String, result: Dictionary)

const CONFIG_PATH: String = "user://slash_commands.json"
const TMP_SUBDIR: String = "slash_tmp"
const DEFAULT_TIMEOUT_SEC: int = 20
const MIN_TIMEOUT_SEC: int = 3
const MAX_TIMEOUT_SEC: int = 120
const MAX_OUTPUT_CHARS: int = 12000

const BUILTIN_COMMANDS: Array = [
	{
		"name": "help",
		"aliases": ["?"],
		"icon": "📖",
		"category": "Справка",
		"description": "Показать список всех встроенных и пользовательских команд",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "compact",
		"aliases": ["compress"],
		"icon": "🗜️",
		"category": "Контекст",
		"description": "Сжать историю диалога в краткую сводку для экономии контекста",
		"takes_args": false,
		"allow_while_generating": false,
	},
	{
		"name": "clear",
		"aliases": ["reset", "new"],
		"icon": "🧹",
		"category": "Чат",
		"description": "Очистить историю текущего режима (чат или игра)",
		"takes_args": false,
		"allow_while_generating": false,
	},
	{
		"name": "status",
		"aliases": ["info"],
		"icon": "📊",
		"category": "Справка",
		"description": "Показать активную модель, провайдера, режим и статистику сессии",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "context",
		"aliases": ["ctx"],
		"icon": "📚",
		"category": "Контекст",
		"description": "Подробная статистика сообщений и токенов в контексте",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "model",
		"aliases": ["m"],
		"icon": "🤖",
		"category": "ИИ",
		"description": "Открыть выбор модели или переключить модель (/model <имя>)",
		"takes_args": true,
		"arg_hint": "[имя модели]",
		"allow_while_generating": false,
	},
	{
		"name": "think",
		"aliases": ["reasoning"],
		"icon": "🧠",
		"category": "Режим",
		"description": "Включить размышления или задать уровень (/think low|medium|high|off)",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "fast",
		"aliases": ["nothink"],
		"icon": "⚡",
		"category": "Режим",
		"description": "Включить быстрый режим без размышлений",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "nocontext",
		"aliases": ["noctx"],
		"icon": "🧼",
		"category": "Контекст",
		"description": "Переключить режим «Без контекста» для изолированных запросов",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "temp",
		"aliases": ["branch"],
		"icon": "🧪",
		"category": "Контекст",
		"description": "Переключить режим «Временный контекст»",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "search",
		"aliases": ["web"],
		"icon": "🌐",
		"category": "Инструмент",
		"description": "Включить или выключить веб-поиск для ответов ИИ",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "commands",
		"aliases": ["cmd"],
		"icon": "⌨️",
		"category": "Настройки",
		"description": "Открыть редактор слэш-команд и shell-команд ПК",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "providers",
		"aliases": ["vendors"],
		"icon": "🔌",
		"category": "Настройки",
		"description": "Открыть окно «Провайдеры и ключи»",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "mcp",
		"aliases": ["tools"],
		"icon": "🧩",
		"category": "Настройки",
		"description": "Открыть окно «MCP и инструменты»",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "settings",
		"aliases": ["config"],
		"icon": "⚙️",
		"category": "Настройки",
		"description": "Открыть панель настроек приложения",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "find",
		"aliases": ["grep"],
		"icon": "🔎",
		"category": "Чат",
		"description": "Открыть поиск по переписке (Ctrl+F)",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "copy",
		"aliases": [],
		"icon": "📋",
		"category": "Чат",
		"description": "Скопировать переписку текущего режима в буфер обмена",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "export",
		"aliases": ["save"],
		"icon": "💾",
		"category": "Сессия",
		"description": "Экспортировать текущую сессию в файл",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "import",
		"aliases": ["load"],
		"icon": "📂",
		"category": "Сессия",
		"description": "Импортировать сохранённую сессию из файла",
		"takes_args": false,
		"allow_while_generating": false,
	},
	{
		"name": "theme",
		"aliases": [],
		"icon": "🎨",
		"category": "Интерфейс",
		"description": "Переключить тему оформления (/theme dark|light|system)",
		"takes_args": true,
		"arg_hint": "[dark|light|system]",
		"allow_while_generating": true,
	},
	{
		"name": "chat",
		"aliases": [],
		"icon": "💬",
		"category": "Режим",
		"description": "Переключиться в режим «Чат»",
		"takes_args": false,
		"allow_while_generating": false,
	},
	{
		"name": "game",
		"aliases": [],
		"icon": "🎮",
		"category": "Режим",
		"description": "Переключиться в режим «Игра»",
		"takes_args": false,
		"allow_while_generating": false,
	},
	{
		"name": "sandbox",
		"aliases": [],
		"icon": "🕹️",
		"category": "Режим",
		"description": "Открыть последнюю игру в Песочнице",
		"takes_args": false,
		"allow_while_generating": false,
	},
	{
		"name": "stop",
		"aliases": ["cancel"],
		"icon": "⏹️",
		"category": "ИИ",
		"description": "Остановить текущую генерацию ответа ИИ",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "project",
		"aliases": ["proj", "проект"],
		"icon": "📁",
		"category": "Проект",
		"description": "Режим «Ведение проекта»: открыть последний проект или проект по умолчанию (/project [off | путь])",
		"takes_args": true,
		"arg_hint": "[off | путь к папке]",
		"allow_while_generating": false,
	},
	{
		"name": "project_select",
		"aliases": ["project_open", "proj_open", "проект_выбор"],
		"icon": "📂",
		"category": "Проект",
		"description": "Выбрать или создать папку для режима «Ведение проекта»",
		"takes_args": false,
		"allow_while_generating": false,
	},
	{
		"name": "auto",
		"aliases": ["авто"],
		"icon": "🧭",
		"category": "Проект",
		"description": "Режим агента Auto — по контексту сам выбирает: планировать или сразу реализовывать",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "plan",
		"aliases": ["план"],
		"icon": "📋",
		"category": "Проект",
		"description": "Жёсткий режим Plan — только анализ, обсуждение и план (запись файлов и git-мутации заблокированы)",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "build",
		"aliases": ["билд", "реализация", "код"],
		"icon": "🛠️",
		"category": "Проект",
		"description": "Жёсткий режим Build — прямая реализация задачи без лишних остановок на согласование плана",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "project_agents",
		"aliases": ["agents_init", "agents_merge", "агент_инструкции"],
		"icon": "📝",
		"category": "Проект",
		"description": "Объединить (смержить) AGENTS.md с базовыми принципами (/project_agents [merge | reset])",
		"takes_args": true,
		"arg_hint": "[merge | reset]",
		"allow_while_generating": false,
	},
	{
		"name": "clear_clipboard_cache",
		"aliases": ["clearclip", "clipcache"],
		"icon": "🧹",
		"category": "Файлы",
		"description": "Очистить кеш файлов из буфера обмена (Загрузки/mwai_playground/clipboard_cache)",
		"takes_args": false,
		"allow_while_generating": true,
		"agent_capable": true,
	},
	{
		"name": "remote",
		"aliases": ["lan", "tailscale", "сервер", "хост"],
		"icon": "📡",
		"category": "Сеть",
		"description": "Удалённый доступ (LAN / Tailscale): сервер и подключение к другому устройству",
		"takes_args": false,
		"allow_while_generating": true,
	},
	{
		"name": "quit",
		"aliases": ["exit"],
		"icon": "🚪",
		"category": "Приложение",
		"description": "Закрыть приложение (аналог Ctrl+Q)",
		"takes_args": false,
		"allow_while_generating": true,
	},
]

const AGENT_ELIGIBLE_BUILTINS: Array = [
	"status", "context", "compact", "model", "think", "fast",
	"nocontext", "temp", "search", "theme", "providers", "mcp",
	"commands", "settings", "find", "copy", "export", "clear",
]

var custom_commands: Array = []
var agent_builtin_commands: Dictionary = {}
var _active_jobs: Array = []
var _startup_job_cmds: Dictionary = {}
var _poll_timer: Timer = null
var _cached_shell_info: Dictionary = {}
var _job_seq: int = 0

func _ready() -> void:
	load_commands()
	_poll_timer = Timer.new()
	_poll_timer.wait_time = 0.12
	_poll_timer.one_shot = false
	_poll_timer.timeout.connect(_on_poll_jobs)
	add_child(_poll_timer)

func _exit_tree() -> void:
	for j in _active_jobs:
		if j is Dictionary:
			var pid: int = int((j as Dictionary).get("pid", -1))
			if pid > 0 and OS.is_process_running(pid):
				OS.kill(pid)
			_cleanup_job_files(j as Dictionary)
	_active_jobs.clear()

static func is_desktop_shell_supported() -> bool:
	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web"):
		return false
	return OS.has_feature("windows") or OS.has_feature("linux") or OS.has_feature("macos")

static func get_os_shell_family() -> String:
	if OS.has_feature("windows"):
		return "powershell"
	return "bash"

func detect_default_shell() -> Dictionary:
	if not _cached_shell_info.is_empty():
		return _cached_shell_info
	if not is_desktop_shell_supported():
		_cached_shell_info = {
			"family": "none",
			"executable": "",
			"label": "Мобильная платформа (только встроенные команды)",
			"profile_hint": "",
		}
		return _cached_shell_info
	if OS.has_feature("windows"):
		var pwsh_path: String = _find_windows_pwsh()
		if pwsh_path != "":
			_cached_shell_info = {
				"family": "powershell",
				"executable": pwsh_path,
				"label": "PowerShell 7 (pwsh)",
				"profile_hint": "$PROFILE",
				"wt_path": _find_windows_terminal(),
			}
		else:
			_cached_shell_info = {
				"family": "powershell",
				"executable": "powershell.exe",
				"label": "Windows PowerShell",
				"profile_hint": "$PROFILE",
				"wt_path": _find_windows_terminal(),
			}
		return _cached_shell_info
	var env_shell: String = OS.get_environment("SHELL").strip_edges()
	var sh_exec: String = env_shell if (env_shell != "" and FileAccess.file_exists(env_shell)) else ("/bin/zsh" if OS.has_feature("macos") and FileAccess.file_exists("/bin/zsh") else "/bin/bash")
	var sh_base: String = sh_exec.get_file().to_lower()
	var is_zsh: bool = sh_base.contains("zsh")
	_cached_shell_info = {
		"family": "bash",
		"executable": sh_exec,
		"label": "Zsh (%s)" % sh_exec if is_zsh else "Bash (%s)" % sh_exec,
		"profile_hint": "~/.zshrc" if is_zsh else "~/.bashrc",
		"is_zsh": is_zsh,
	}
	return _cached_shell_info

func _find_windows_pwsh() -> String:
	var candidates: Array = [
		"C:/Program Files/PowerShell/7/pwsh.exe",
		"C:/Program Files/PowerShell/7-preview/pwsh.exe",
	]
	var local_app: String = OS.get_environment("LOCALAPPDATA").strip_edges()
	if local_app != "":
		candidates.append(local_app.path_join("Microsoft/WindowsApps/pwsh.exe"))
	var user_prof: String = OS.get_environment("USERPROFILE").strip_edges()
	if user_prof != "":
		candidates.append(user_prof.path_join("scoop/shims/pwsh.exe"))
		candidates.append(user_prof.path_join(".dotnet/tools/pwsh.exe"))
	var path_env: String = OS.get_environment("PATH")
	for seg in path_env.split(";", false):
		var dir_s: String = seg.strip_edges().trim_suffix("\\").trim_suffix("/")
		if dir_s != "":
			candidates.append(dir_s.path_join("pwsh.exe"))
	for c in candidates:
		var p: String = str(c)
		if FileAccess.file_exists(p):
			return p
	return ""

func _find_windows_terminal() -> String:
	var local_app: String = OS.get_environment("LOCALAPPDATA").strip_edges()
	if local_app != "":
		var p: String = local_app.path_join("Microsoft/WindowsApps/wt.exe")
		if FileAccess.file_exists(p):
			return p
	return ""

static func normalize_command_name(raw_name: String) -> String:
	var s: String = raw_name.strip_edges().to_lower()
	while s.begins_with("/"):
		s = s.substr(1)
	var out: String = ""
	for i in range(s.length()):
		var ch: String = s.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var is_az: bool = (code >= 97 and code <= 122)
		var is_num: bool = (code >= 48 and code <= 57)
		if is_az or is_num or ch == "_" or ch == "-":
			out += ch
	return out

func is_builtin_name(cmd_name: String) -> bool:
	var norm: String = normalize_command_name(cmd_name)
	if norm == "":
		return false
	for b in BUILTIN_COMMANDS:
		var d: Dictionary = b as Dictionary
		if str(d.get("name", "")) == norm:
			return true
		var aliases: Array = d.get("aliases", [])
		if aliases.has(norm):
			return true
	return false

static func is_builtin_agent_eligible(cmd_name: String) -> bool:
	return AGENT_ELIGIBLE_BUILTINS.has(normalize_command_name(cmd_name))

func is_builtin_agent_allowed(cmd_name: String) -> bool:
	var norm: String = normalize_command_name(cmd_name)
	if not AGENT_ELIGIBLE_BUILTINS.has(norm):
		return false
	return bool(agent_builtin_commands.get(norm, false))

func set_builtin_agent_allowed(cmd_name: String, allowed: bool) -> void:
	var norm: String = normalize_command_name(cmd_name)
	if not AGENT_ELIGIBLE_BUILTINS.has(norm):
		return
	if allowed:
		agent_builtin_commands[norm] = true
	else:
		agent_builtin_commands.erase(norm)
	save_commands()
	commands_changed.emit()

func set_custom_agent_allowed(cmd_id: String, allowed: bool) -> void:
	for i in range(custom_commands.size()):
		if custom_commands[i] is Dictionary and str((custom_commands[i] as Dictionary).get("id", "")) == cmd_id:
			(custom_commands[i] as Dictionary)["allow_agent"] = allowed
			save_commands()
			commands_changed.emit()
			return

func set_custom_run_on_startup(cmd_id: String, enabled_val: bool) -> void:
	for i in range(custom_commands.size()):
		if custom_commands[i] is Dictionary and str((custom_commands[i] as Dictionary).get("id", "")) == cmd_id:
			(custom_commands[i] as Dictionary)["run_on_startup"] = enabled_val
			save_commands()
			commands_changed.emit()
			return

func get_startup_commands() -> Array:
	var out: Array = []
	if not is_desktop_shell_supported():
		return out
	for c in custom_commands:
		if c is Dictionary:
			var cd: Dictionary = c as Dictionary
			if bool(cd.get("enabled", true)) and bool(cd.get("run_on_startup", false)):
				out.append(cd.duplicate(true))
	return out

func is_startup_command_active(cmd_name: String) -> bool:
	var k: String = cmd_name.strip_edges().to_lower()
	return int(_startup_job_cmds.get(k, 0)) > 0

func consume_startup_command_flag(cmd_name: String) -> bool:
	var k: String = cmd_name.strip_edges().to_lower()
	var cnt: int = int(_startup_job_cmds.get(k, 0))
	if cnt <= 0:
		return false
	if cnt == 1:
		_startup_job_cmds.erase(k)
	else:
		_startup_job_cmds[k] = cnt - 1
	return true

func run_startup_commands() -> int:
	var cmds: Array = get_startup_commands()
	var launched: int = 0
	for c in cmds:
		if c is Dictionary:
			var cd: Dictionary = c as Dictionary
			var cn: String = str(cd.get("name", "")).strip_edges().to_lower()
			var res: Dictionary = execute_custom_command(cd, "", true)
			if bool(res.get("ok", false)):
				launched += 1
				if cn != "" and not bool(res.get("in_terminal", false)):
					_startup_job_cmds[cn] = int(_startup_job_cmds.get(cn, 0)) + 1
				var logger: Node = get_node_or_null("/root/AppLogger")
				if logger != null and logger.has_method("log_event"):
					var st_note: String = "Открыто окно терминала" if bool(res.get("in_terminal", false)) else "Запущено в фоне"
					logger.call("log_event", "startup", "INFO", "Автозапуск /%s" % str(cd.get("name", cn)), st_note)
			else:
				var logger_e: Node = get_node_or_null("/root/AppLogger")
				if logger_e != null and logger_e.has_method("log_event"):
					logger_e.call("log_event", "startup", "ERROR", "Ошибка автозапуска /%s" % str(cd.get("name", cn)), str(res.get("message", "Не удалось запустить команду")))
	return launched

func get_agent_allowed_commands() -> Array:
	var out: Array = []
	if is_desktop_shell_supported():
		for c in custom_commands:
			if not (c is Dictionary):
				continue
			var cd: Dictionary = (c as Dictionary).duplicate(true)
			if bool(cd.get("enabled", true)) and bool(cd.get("allow_agent", false)):
				cd["builtin"] = false
				out.append(cd)
	for b in BUILTIN_COMMANDS:
		var bd: Dictionary = b as Dictionary
		var bname: String = str(bd.get("name", ""))
		if is_builtin_agent_allowed(bname):
			var copy_b: Dictionary = bd.duplicate(true)
			copy_b["builtin"] = true
			copy_b["allow_agent"] = true
			out.append(copy_b)
	return out

func has_agent_commands() -> bool:
	return not get_agent_allowed_commands().is_empty()

static func is_slash_call(srv_id: String, tool_name: String) -> bool:
	var sl: String = srv_id.strip_edges().to_lower()
	if sl == "slash_cmd" or sl == "slash" or sl == "slash_commands" or sl == "commands" or sl == "cmd":
		return true
	var tl: String = tool_name.strip_edges().to_lower()
	return tl.begins_with("/") or tl.begins_with("slash_")

func resolve_agent_command(tool_name: String) -> Dictionary:
	var tok: String = tool_name.strip_edges().to_lower()
	while tok.begins_with("/"):
		tok = tok.substr(1)
	if tok.begins_with("slash_"):
		tok = tok.substr(6)
	elif tok.begins_with("cmd_"):
		tok = tok.substr(4)
	tok = normalize_command_name(tok)
	if tok == "":
		return {}
	for item in get_agent_allowed_commands():
		var d: Dictionary = item as Dictionary
		if str(d.get("name", "")).to_lower() == tok:
			return d
		var aliases: Variant = d.get("aliases", [])
		if aliases is Array and (aliases as Array).has(tok):
			return d
	return {}

func build_agent_system_prompt(compact: bool = false) -> String:
	var allowed: Array = get_agent_allowed_commands()
	if allowed.is_empty():
		return ""
	var lines: PackedStringArray = PackedStringArray()
	if compact:
		lines.append("Команды приложения (только Чат): <mcp_call>{\"server\":\"slash_cmd\",\"tool\":\"<имя>\",\"arguments\":{\"args\":\"\"}}</mcp_call>.")
		var items_c: PackedStringArray = PackedStringArray()
		for c in allowed:
			var d: Dictionary = c as Dictionary
			items_c.append("%s (%s)" % [str(d.get("name", "")), str(d.get("description", "")).substr(0, 60)])
		lines.append("Доступны: " + "; ".join(items_c))
		return "\n".join(lines)
	lines.append("⌨️ РАЗРЕШЁННЫЕ КОМАНДЫ ПРИЛОЖЕНИЯ И SHELL (доступны только в режиме Чата):")
	lines.append("Пользователь явно разрешил тебе вызывать перечисленные ниже команды как инструменты через блок:")
	lines.append("<mcp_call>{\"server\":\"slash_cmd\",\"tool\":\"<имя_команды>\",\"arguments\":{\"args\":\"\"}}</mcp_call>")
	lines.append("Правила: 1) Вызывай команду ТОЛЬКО по явной просьбе пользователя выполнить это действие; 2) Поле arguments.args необязательно (передавай туда аргумент, если команда его принимает, например имя модели или тему dark/light/system); 3) Не придумывай команды вне этого списка.")
	lines.append("Список разрешённых команд:")
	for c in allowed:
		var d: Dictionary = c as Dictionary
		var cname: String = str(d.get("name", ""))
		var cdesc: String = str(d.get("description", ""))
		var is_b: bool = bool(d.get("builtin", false))
		var kind_tag: String = "Встроенная" if is_b else ("Shell, окно терминала" if bool(d.get("run_in_terminal", false)) else "Shell, фон")
		var ah: String = str(d.get("arg_hint", ""))
		var arg_note: String = (" | аргументы: " + ah) if ah != "" else ""
		lines.append("- `%s` [%s]: %s%s" % [cname, kind_tag, cdesc, arg_note])
	return "\n".join(lines)

func get_builtin_commands() -> Array:
	var out: Array = []
	for b in BUILTIN_COMMANDS:
		var d: Dictionary = (b as Dictionary).duplicate(true)
		d["builtin"] = true
		d["enabled"] = true
		d["agent_eligible"] = is_builtin_agent_eligible(str(d.get("name", "")))
		d["allow_agent"] = is_builtin_agent_allowed(str(d.get("name", "")))
		out.append(d)
	return out

func get_all_commands(include_disabled: bool = false) -> Array:
	var out: Array = []
	if is_desktop_shell_supported():
		for c in custom_commands:
			if not (c is Dictionary):
				continue
			var cd: Dictionary = (c as Dictionary).duplicate(true)
			if not include_disabled and not bool(cd.get("enabled", true)):
				continue
			cd["builtin"] = false
			cd["icon"] = "🖥️" if bool(cd.get("run_in_terminal", false)) else "💻"
			cd["category"] = "Терминал" if bool(cd.get("run_in_terminal", false)) else "Shell"
			cd["takes_args"] = false
			cd["allow_while_generating"] = true
			out.append(cd)
	for b in get_builtin_commands():
		out.append(b)
	return out

func filter_commands(query_raw: String) -> Array:
	var q: String = query_raw.strip_edges().to_lower()
	while q.begins_with("/"):
		q = q.substr(1)
	var all_cmds: Array = get_all_commands(false)
	if q == "":
		return all_cmds
	var prefix_matches: Array = []
	var alias_matches: Array = []
	var contains_matches: Array = []
	for c in all_cmds:
		var d: Dictionary = c as Dictionary
		var nm: String = str(d.get("name", "")).to_lower()
		var desc: String = str(d.get("description", "")).to_lower()
		var aliases: Array = d.get("aliases", [])
		if nm.begins_with(q):
			prefix_matches.append(d)
		else:
			var matched_alias: bool = false
			for a in aliases:
				if str(a).to_lower().begins_with(q):
					matched_alias = true
					break
			if matched_alias:
				alias_matches.append(d)
			elif nm.contains(q) or desc.contains(q):
				contains_matches.append(d)
	var merged: Array = []
	merged.append_array(prefix_matches)
	merged.append_array(alias_matches)
	merged.append_array(contains_matches)
	return merged

func resolve_command(cmd_token_raw: String) -> Dictionary:
	var tok: String = cmd_token_raw.strip_edges().to_lower()
	while tok.begins_with("/"):
		tok = tok.substr(1)
	if tok == "":
		return {}
	for b in BUILTIN_COMMANDS:
		var d: Dictionary = (b as Dictionary).duplicate(true)
		if str(d.get("name", "")) == tok:
			d["builtin"] = true
			return d
		var aliases: Array = d.get("aliases", [])
		if aliases.has(tok):
			d["builtin"] = true
			return d
	if is_desktop_shell_supported():
		for c in custom_commands:
			if c is Dictionary and bool((c as Dictionary).get("enabled", true)):
				if str((c as Dictionary).get("name", "")).to_lower() == tok:
					var cd: Dictionary = (c as Dictionary).duplicate(true)
					cd["builtin"] = false
					cd["allow_while_generating"] = true
					return cd
	return {}

static func parse_slash_input(raw_text: String) -> Dictionary:
	var trimmed: String = raw_text.strip_edges()
	if not trimmed.begins_with("/"):
		return {"is_slash": false}
	if trimmed.contains("\n"):
		return {"is_slash": false}
	var sp_idx: int = trimmed.find(" ")
	var tab_idx: int = trimmed.find("\t")
	var split_idx: int = -1
	if sp_idx != -1 and tab_idx != -1:
		split_idx = mini(sp_idx, tab_idx)
	elif sp_idx != -1:
		split_idx = sp_idx
	elif tab_idx != -1:
		split_idx = tab_idx
	var first_tok: String = trimmed if split_idx == -1 else trimmed.substr(0, split_idx)
	var args_str: String = "" if split_idx == -1 else trimmed.substr(split_idx + 1).strip_edges()
	# Ignore Unix filesystem paths like /usr/bin/env
	if first_tok.count("/") > 1:
		return {"is_slash": false}
	var cmd_name: String = first_tok.substr(1).to_lower()
	if cmd_name == "":
		return {"is_slash": false}
	return {
		"is_slash": true,
		"name": cmd_name,
		"args": args_str,
		"raw": trimmed,
	}

func validate_custom_command(raw_name: String, script_text: String, editing_id: String = "") -> Dictionary:
	var norm: String = normalize_command_name(raw_name)
	if norm == "":
		return {"ok": false, "message": "Укажите имя команды (латинские буквы, цифры, _ или -)."}
	if norm.length() > 32:
		return {"ok": false, "message": "Имя команды слишком длинное (макс. 32 символа)."}
	if is_builtin_name(norm):
		return {"ok": false, "message": "Имя /%s занято встроенной неудаляемой командой." % norm}
	for c in custom_commands:
		if c is Dictionary:
			var cid: String = str((c as Dictionary).get("id", ""))
			if cid != editing_id and str((c as Dictionary).get("name", "")) == norm:
				return {"ok": false, "message": "Команда /%s уже существует." % norm}
	if script_text.strip_edges() == "":
		return {"ok": false, "message": "Введите команду или скрипт для выполнения в оболочке."}
	return {"ok": true, "name": norm, "message": ""}

func upsert_custom_command(data: Dictionary) -> Dictionary:
	var edit_id: String = str(data.get("id", "")).strip_edges()
	var raw_name: String = str(data.get("name", ""))
	var script_text: String = str(data.get("script", ""))
	var check: Dictionary = validate_custom_command(raw_name, script_text, edit_id)
	if not bool(check.get("ok", false)):
		return check
	var norm_name: String = str(check.get("name", ""))
	var desc: String = str(data.get("description", "")).strip_edges()
	if desc == "":
		var first_line: String = script_text.strip_edges().split("\n")[0].strip_edges()
		if first_line.length() > 54:
			first_line = first_line.substr(0, 51) + "..."
		desc = first_line
	var entry: Dictionary = {
		"id": edit_id if edit_id != "" else "cmd_%d_%d" % [Time.get_unix_time_from_system(), randi() % 100000],
		"name": norm_name,
		"description": desc,
		"script": script_text.strip_edges(),
		"run_in_terminal": bool(data.get("run_in_terminal", false)),
		"allow_agent": bool(data.get("allow_agent", false)),
		"run_on_startup": bool(data.get("run_on_startup", false)),
		"enabled": bool(data.get("enabled", true)),
		"timeout_sec": clampi(int(data.get("timeout_sec", DEFAULT_TIMEOUT_SEC)), MIN_TIMEOUT_SEC, MAX_TIMEOUT_SEC),
		"working_dir": str(data.get("working_dir", "")).strip_edges(),
	}
	var replaced: bool = false
	for i in range(custom_commands.size()):
		if custom_commands[i] is Dictionary and str((custom_commands[i] as Dictionary).get("id", "")) == entry["id"]:
			custom_commands[i] = entry
			replaced = true
			break
	if not replaced:
		custom_commands.append(entry)
	save_commands()
	commands_changed.emit()
	return {"ok": true, "entry": entry, "message": ""}

func delete_custom_command(cmd_id: String) -> bool:
	for i in range(custom_commands.size()):
		if custom_commands[i] is Dictionary and str((custom_commands[i] as Dictionary).get("id", "")) == cmd_id:
			custom_commands.remove_at(i)
			save_commands()
			commands_changed.emit()
			return true
	return false

func toggle_custom_command(cmd_id: String, enabled_val: bool) -> void:
	for i in range(custom_commands.size()):
		if custom_commands[i] is Dictionary and str((custom_commands[i] as Dictionary).get("id", "")) == cmd_id:
			(custom_commands[i] as Dictionary)["enabled"] = enabled_val
			save_commands()
			commands_changed.emit()
			return

var remote_readonly: bool = false

func export_remote_view() -> Array:
	var out: Array = []
	for cv in custom_commands:
		if cv is Dictionary:
			var c: Dictionary = cv as Dictionary
			out.append({
				"id": str(c.get("id", "")),
				"name": str(c.get("name", "")),
				"description": str(c.get("description", "")),
				"enabled": bool(c.get("enabled", true)),
				"agent_allowed": bool(c.get("agent_allowed", false)),
				"run_on_startup": bool(c.get("run_on_startup", false)),
				"script": ""
			})
	return out

func backup_local_view() -> Array:
	return custom_commands.duplicate(true)

func apply_remote_view(arr: Array) -> void:
	remote_readonly = true
	custom_commands = arr.duplicate(true)
	commands_changed.emit()

func restore_local_view(backup: Array) -> void:
	remote_readonly = false
	custom_commands = backup.duplicate(true)
	commands_changed.emit()

func save_commands() -> void:
	if remote_readonly:
		return
	var payload: Dictionary = {
		"version": 2,
		"commands": custom_commands,
		"agent_builtins": agent_builtin_commands,
	}
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))

func load_commands() -> void:
	custom_commands.clear()
	agent_builtin_commands.clear()
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return
	var pd: Dictionary = parsed as Dictionary
	var ab_var: Variant = pd.get("agent_builtins", {})
	if ab_var is Dictionary:
		for k in (ab_var as Dictionary).keys():
			var norm_k: String = normalize_command_name(str(k))
			if AGENT_ELIGIBLE_BUILTINS.has(norm_k) and bool((ab_var as Dictionary)[k]):
				agent_builtin_commands[norm_k] = true
	var arr: Variant = pd.get("commands", [])
	if not (arr is Array):
		return
	for item in (arr as Array):
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var nm: String = normalize_command_name(str(d.get("name", "")))
		var sc: String = str(d.get("script", "")).strip_edges()
		if nm == "" or sc == "" or is_builtin_name(nm):
			continue
		custom_commands.append({
			"id": str(d.get("id", "cmd_%d" % custom_commands.size())),
			"name": nm,
			"description": str(d.get("description", nm)).strip_edges(),
			"script": sc,
			"run_in_terminal": bool(d.get("run_in_terminal", false)),
			"allow_agent": bool(d.get("allow_agent", false)),
			"run_on_startup": bool(d.get("run_on_startup", false)),
			"enabled": bool(d.get("enabled", true)),
			"timeout_sec": clampi(int(d.get("timeout_sec", DEFAULT_TIMEOUT_SEC)), MIN_TIMEOUT_SEC, MAX_TIMEOUT_SEC),
			"working_dir": str(d.get("working_dir", "")).strip_edges(),
		})

func _ensure_tmp_dir() -> String:
	var user_dir: String = OS.get_user_data_dir()
	var tmp_global: String = user_dir.path_join(TMP_SUBDIR)
	DirAccess.make_dir_recursive_absolute(tmp_global)
	return tmp_global

func _write_utf8_bom_file(abs_path: String, content: String) -> bool:
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return false
	var bom: PackedByteArray = PackedByteArray([0xEF, 0xBB, 0xBF])
	f.store_buffer(bom)
	f.store_buffer(content.to_utf8_buffer())
	return true

func _write_utf8_file(abs_path: String, content: String) -> bool:
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(content)
	return true

static func _ps_single_quote(s: String) -> String:
	return "'" + s.replace("'", "''") + "'"

static func _sh_single_quote(s: String) -> String:
	return "'" + s.replace("'", "'\"'\"'") + "'"

static func _strip_ansi(raw_s: String) -> String:
	var rx: RegEx = RegEx.new()
	rx.compile(char(27) + "\\[[0-9;?]*[ -/]*[@-~]")
	return rx.sub(raw_s, "", true)

func execute_custom_command(cmd_entry: Dictionary, args_str: String = "", silent_chat_notice: bool = false) -> Dictionary:
	if not is_desktop_shell_supported():
		return {"ok": false, "message": "Пользовательские shell-команды доступны только в ПК-версии (Windows / Linux / macOS)."}
	var cmd_name: String = str(cmd_entry.get("name", "custom"))
	var raw_script: String = str(cmd_entry.get("script", "")).strip_edges()
	if raw_script == "":
		return {"ok": false, "message": "Скрипт команды /%s пуст." % cmd_name}
	var in_terminal: bool = bool(cmd_entry.get("run_in_terminal", false))
	var timeout_sec: int = clampi(int(cmd_entry.get("timeout_sec", DEFAULT_TIMEOUT_SEC)), MIN_TIMEOUT_SEC, MAX_TIMEOUT_SEC)
	var work_dir: String = str(cmd_entry.get("working_dir", "")).strip_edges()
	var expanded_script: String = raw_script.replace("{{args}}", args_str)
	var shell_info: Dictionary = detect_default_shell()
	var tmp_dir: String = _ensure_tmp_dir()
	_job_seq += 1
	var job_id: String = "%d_%d" % [Time.get_ticks_msec(), _job_seq]

	if OS.has_feature("windows"):
		return _launch_windows_command(cmd_name, expanded_script, args_str, work_dir, in_terminal, timeout_sec, shell_info, tmp_dir, job_id, silent_chat_notice)
	return _launch_unix_command(cmd_name, expanded_script, args_str, work_dir, in_terminal, timeout_sec, shell_info, tmp_dir, job_id, silent_chat_notice)

func execute_custom_command_async(cmd_entry: Dictionary, args_str: String = "") -> Dictionary:
	var launch: Dictionary = execute_custom_command(cmd_entry, args_str, true)
	if not bool(launch.get("ok", false)):
		return {"is_error": true, "output": str(launch.get("message", "Не удалось запустить shell-команду."))}
	if bool(launch.get("in_terminal", false)):
		return {"is_error": false, "output": str(launch.get("output", "Команда открыта в отдельном окне терминала."))}
	var target_id: String = str(launch.get("job_id", ""))
	if target_id == "":
		return {"is_error": true, "output": "Внутренняя ошибка отслеживания процесса команды."}
	while is_inside_tree():
		var sig_res: Array = await _job_completed
		if sig_res.size() >= 2 and str(sig_res[0]) == target_id:
			var r: Dictionary = sig_res[1] as Dictionary
			var exit_code: int = int(r.get("exit_code", 0))
			var timed_out: bool = bool(r.get("timed_out", false))
			var out_txt: String = str(r.get("output", "")).strip_edges()
			if timed_out:
				var msg: String = "Команда прервана по таймауту (в фоновом режиме допустимы только разовые команды)."
				if out_txt != "":
					msg += "\nЧастичный вывод:\n" + out_txt
				return {"is_error": true, "output": msg}
			if exit_code != 0:
				var err_msg: String = "Команда завершилась с кодом %d." % exit_code
				if out_txt != "":
					err_msg += "\n" + out_txt
				return {"is_error": true, "output": err_msg}
			return {"is_error": false, "output": out_txt if out_txt != "" else "Команда успешно выполнена (код 0, вывод пуст)."}
	return {"is_error": true, "output": "Выполнение команды было прервано."}

func _launch_windows_command(
	cmd_name: String,
	user_script: String,
	args_str: String,
	work_dir: String,
	in_terminal: bool,
	timeout_sec: int,
	shell_info: Dictionary,
	tmp_dir: String,
	job_id: String,
	silent_chat_notice: bool = false
) -> Dictionary:
	var exe: String = str(shell_info.get("executable", "powershell.exe"))
	var label: String = str(shell_info.get("label", "PowerShell"))
	var script_path: String = tmp_dir.path_join("cmd_%s.ps1" % job_id)
	var cd_line: String = ("Set-Location -LiteralPath " + _ps_single_quote(work_dir) + "\n") if work_dir != "" else ""
	var env_args_line: String = "$env:MWAI_ARGS = " + _ps_single_quote(args_str) + "\n"
	var profile_loader: String = "if ($PROFILE -and (Test-Path -LiteralPath $PROFILE)) { try { . $PROFILE } catch {} }\n"
	var no_history_ps: String = "try { if (Get-Module PSReadLine) { Set-PSReadLineOption -HistorySaveStyle SaveNothing -ErrorAction SilentlyContinue } } catch {}\ntry { Clear-History -ErrorAction SilentlyContinue } catch {}\n"

	if in_terminal:
		var term_ps: String = ""
		term_ps += "try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false); $OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch {}\n"
		term_ps += "try { $Host.UI.RawUI.WindowTitle = " + _ps_single_quote("mwai: /" + cmd_name) + " } catch {}\n"
		term_ps += profile_loader
		term_ps += no_history_ps
		term_ps += cd_line
		term_ps += env_args_line
		term_ps += "Write-Host " + _ps_single_quote("[mwai] Запуск команды /" + cmd_name) + " -ForegroundColor Cyan\n"
		term_ps += user_script + "\n"
		term_ps += no_history_ps
		if not _write_utf8_bom_file(script_path, term_ps):
			return {"ok": false, "message": "Не удалось создать временный скрипт для /%s." % cmd_name}
		var wt_path: String = str(shell_info.get("wt_path", ""))
		var pid: int = -1
		if wt_path != "" and FileAccess.file_exists(wt_path):
			var wt_args: PackedStringArray = PackedStringArray([
				"new-tab",
				"--title", "/" + cmd_name,
				"--",
				exe, "-NoExit", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script_path
			])
			pid = OS.create_process(wt_path, wt_args, false)
		if pid <= 0:
			var ps_args: PackedStringArray = PackedStringArray([
				"-NoExit", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script_path
			])
			pid = OS.create_process(exe, ps_args, true)
		if pid <= 0:
			return {"ok": false, "message": "Не удалось открыть окно терминала (%s) для /%s." % [label, cmd_name]}
		var term_msg: String = "Команда открыта в отдельном окне терминала (%s)." % label
		if not silent_chat_notice:
			shell_command_started.emit(cmd_name, true)
			shell_command_finished.emit(cmd_name, 0, term_msg, false, true)
		return {"ok": true, "in_terminal": true, "job_id": job_id, "output": term_msg, "message": ""}

	var out_path: String = tmp_dir.path_join("out_%s.txt" % job_id)
	var code_path: String = tmp_dir.path_join("code_%s.txt" % job_id)
	var bg_ps: String = ""
	bg_ps += "$ErrorActionPreference = 'Continue'\n"
	bg_ps += "try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false); $OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch {}\n"
	bg_ps += profile_loader
	bg_ps += no_history_ps
	bg_ps += cd_line
	bg_ps += env_args_line
	bg_ps += "$__mwai_out = " + _ps_single_quote(out_path) + "\n"
	bg_ps += "$__mwai_code = " + _ps_single_quote(code_path) + "\n"
	bg_ps += "$__mwai_exit = 0\n"
	bg_ps += "$global:LASTEXITCODE = 0\n"
	bg_ps += "try {\n"
	bg_ps += "	$__res = & {\n"
	bg_ps += user_script + "\n"
	bg_ps += "	} *>&1\n"
	bg_ps += "	if ($null -ne $__res) { ($__res | Out-String -Width 4096) | Set-Content -LiteralPath $__mwai_out -Encoding utf8 } else { '' | Set-Content -LiteralPath $__mwai_out -Encoding utf8 }\n"
	bg_ps += "	if ($null -ne $LASTEXITCODE -and $LASTEXITCODE -ne 0) { $__mwai_exit = [int]$LASTEXITCODE }\n"
	bg_ps += "} catch {\n"
	bg_ps += "	($_ | Out-String -Width 4096) | Set-Content -LiteralPath $__mwai_out -Encoding utf8\n"
	bg_ps += "	$__mwai_exit = 1\n"
	bg_ps += "}\n"
	bg_ps += "Set-Content -LiteralPath $__mwai_code -Value \"$__mwai_exit\" -Encoding ascii\n"
	bg_ps += "exit $__mwai_exit\n"

	if not _write_utf8_bom_file(script_path, bg_ps):
		return {"ok": false, "message": "Не удалось создать временный скрипт для /%s." % cmd_name}
	var run_args: PackedStringArray = PackedStringArray([
		"-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-File", script_path
	])
	var pid: int = OS.create_process(exe, run_args, false)
	if pid <= 0:
		_remove_if_exists(script_path)
		return {"ok": false, "message": "Не удалось запустить оболочку (%s) для /%s." % [label, cmd_name]}
	_register_background_job(job_id, cmd_name, pid, script_path, out_path, code_path, timeout_sec, silent_chat_notice)
	if not silent_chat_notice:
		shell_command_started.emit(cmd_name, false)
	return {"ok": true, "in_terminal": false, "job_id": job_id, "message": ""}

func _launch_unix_command(
	cmd_name: String,
	user_script: String,
	args_str: String,
	work_dir: String,
	in_terminal: bool,
	timeout_sec: int,
	shell_info: Dictionary,
	tmp_dir: String,
	job_id: String,
	silent_chat_notice: bool = false
) -> Dictionary:
	var exe: String = str(shell_info.get("executable", "/bin/bash"))
	var label: String = str(shell_info.get("label", "Bash"))
	var is_zsh: bool = bool(shell_info.get("is_zsh", false))
	var script_path: String = tmp_dir.path_join("cmd_%s.sh" % job_id)
	var rc_loader: String = ""
	var no_history_sh: String = ""
	if is_zsh:
		rc_loader = "setopt aliases 2>/dev/null || true\n[ -f \"$HOME/.zshrc\" ] && source \"$HOME/.zshrc\" 2>/dev/null || true\n"
		no_history_sh = "unset HISTFILE; export HISTSIZE=0; export SAVEHIST=0; setopt NO_SHARE_HISTORY NO_APPEND_HISTORY 2>/dev/null || true\n"
	else:
		rc_loader = "shopt -s expand_aliases 2>/dev/null || true\n[ -f \"$HOME/.bashrc\" ] && source \"$HOME/.bashrc\" 2>/dev/null || true\n"
		no_history_sh = "unset HISTFILE; export HISTSIZE=0; export HISTFILESIZE=0; set +o history 2>/dev/null || true\n"
	var cd_line: String = ("cd " + _sh_single_quote(work_dir) + "\n") if work_dir != "" else ""
	var env_args_line: String = "export MWAI_ARGS=" + _sh_single_quote(args_str) + "\n"

	if in_terminal:
		var term_sh: String = "#!" + exe + "\n"
		term_sh += no_history_sh + rc_loader + no_history_sh + cd_line + env_args_line
		term_sh += "echo " + _sh_single_quote("[mwai] Запуск команды /" + cmd_name) + "\n"
		term_sh += user_script + "\n"
		term_sh += "echo ''\nread -r -p 'Нажмите Enter для закрытия окна...' _ || true\n"
		if not _write_utf8_file(script_path, term_sh):
			return {"ok": false, "message": "Не удалось создать временный скрипт для /%s." % cmd_name}
		OS.execute("chmod", PackedStringArray(["+x", script_path]))
		var pid: int = -1
		if OS.has_feature("macos"):
			var quiet_exec: String = " HISTFILE= " + _sh_single_quote(script_path)
			var apple_cmd: String = "tell application \"Terminal\" to do script " + "\"" + quiet_exec.replace("\"", "\\\"") + "\""
			pid = OS.create_process("osascript", PackedStringArray(["-e", apple_cmd, "-e", "tell application \"Terminal\" to activate"]), false)
		else:
			var term_spec: Dictionary = _find_linux_terminal()
			if not term_spec.is_empty():
				var t_bin: String = str(term_spec["bin"])
				var t_args: PackedStringArray = PackedStringArray()
				for a in (term_spec["prefix"] as Array):
					t_args.append(str(a))
				t_args.append(exe)
				t_args.append(script_path)
				pid = OS.create_process(t_bin, t_args, false)
		if pid <= 0:
			return {"ok": false, "message": "Не удалось найти или открыть системный терминал для /%s." % cmd_name}
		var term_msg_u: String = "Команда открыта в отдельном окне терминала (%s)." % label
		if not silent_chat_notice:
			shell_command_started.emit(cmd_name, true)
			shell_command_finished.emit(cmd_name, 0, term_msg_u, false, true)
		return {"ok": true, "in_terminal": true, "job_id": job_id, "output": term_msg_u, "message": ""}

	var out_path: String = tmp_dir.path_join("out_%s.txt" % job_id)
	var code_path: String = tmp_dir.path_join("code_%s.txt" % job_id)
	var bg_sh: String = "#!" + exe + "\n"
	bg_sh += no_history_sh + rc_loader + no_history_sh + cd_line + env_args_line
	bg_sh += "{\n" + user_script + "\n} >" + _sh_single_quote(out_path) + " 2>&1\n"
	bg_sh += "echo $? >" + _sh_single_quote(code_path) + "\n"
	if not _write_utf8_file(script_path, bg_sh):
		return {"ok": false, "message": "Не удалось создать временный скрипт для /%s." % cmd_name}
	var pid: int = OS.create_process(exe, PackedStringArray([script_path]), false)
	if pid <= 0:
		_remove_if_exists(script_path)
		return {"ok": false, "message": "Не удалось запустить оболочку (%s) для /%s." % [label, cmd_name]}
	_register_background_job(job_id, cmd_name, pid, script_path, out_path, code_path, timeout_sec, silent_chat_notice)
	if not silent_chat_notice:
		shell_command_started.emit(cmd_name, false)
	return {"ok": true, "in_terminal": false, "job_id": job_id, "message": ""}

func _find_linux_terminal() -> Dictionary:
	var candidates: Array = [
		{"bin": "x-terminal-emulator", "prefix": ["-e"]},
		{"bin": "gnome-terminal", "prefix": ["--"]},
		{"bin": "konsole", "prefix": ["-e"]},
		{"bin": "xfce4-terminal", "prefix": ["-x"]},
		{"bin": "alacritty", "prefix": ["-e"]},
		{"bin": "kitty", "prefix": []},
		{"bin": "wezterm", "prefix": ["start", "--"]},
		{"bin": "xterm", "prefix": ["-e"]},
	]
	var path_dirs: PackedStringArray = OS.get_environment("PATH").split(":", false)
	for c in candidates:
		var b: String = str((c as Dictionary)["bin"])
		for d in path_dirs:
			var full: String = d.path_join(b)
			if FileAccess.file_exists(full):
				return {"bin": full, "prefix": (c as Dictionary)["prefix"]}
	return {}

func _register_background_job(job_id: String, cmd_name: String, pid: int, script_path: String, out_path: String, code_path: String, timeout_sec: int, silent_chat_notice: bool = false) -> void:
	_active_jobs.append({
		"job_id": job_id,
		"name": cmd_name,
		"pid": pid,
		"script_path": script_path,
		"out_path": out_path,
		"code_path": code_path,
		"started_ms": Time.get_ticks_msec(),
		"timeout_ms": timeout_sec * 1000,
		"silent_chat_notice": silent_chat_notice,
	})
	if _poll_timer != null and _poll_timer.is_stopped():
		_poll_timer.start()

func _on_poll_jobs() -> void:
	if _active_jobs.is_empty():
		if _poll_timer != null:
			_poll_timer.stop()
		return
	var now_ms: int = Time.get_ticks_msec()
	var idx: int = _active_jobs.size() - 1
	while idx >= 0:
		var job: Dictionary = _active_jobs[idx] as Dictionary
		var pid: int = int(job.get("pid", -1))
		var code_path: String = str(job.get("code_path", ""))
		var running: bool = pid > 0 and OS.is_process_running(pid)
		var elapsed_ms: int = now_ms - int(job.get("started_ms", now_ms))
		var timeout_ms: int = int(job.get("timeout_ms", DEFAULT_TIMEOUT_SEC * 1000))
		var finished_by_file: bool = code_path != "" and FileAccess.file_exists(code_path) and not running
		if not running or finished_by_file:
			_finish_job(job, false)
			_active_jobs.remove_at(idx)
		elif elapsed_ms >= timeout_ms:
			if pid > 0 and OS.is_process_running(pid):
				OS.kill(pid)
			_finish_job(job, true)
			_active_jobs.remove_at(idx)
		idx -= 1
	if _active_jobs.is_empty() and _poll_timer != null:
		_poll_timer.stop()

func _finish_job(job: Dictionary, timed_out: bool) -> void:
	var cmd_name: String = str(job.get("name", "custom"))
	var out_path: String = str(job.get("out_path", ""))
	var code_path: String = str(job.get("code_path", ""))
	var exit_code: int = 124 if timed_out else 0
	if not timed_out and code_path != "" and FileAccess.file_exists(code_path):
		var cf: FileAccess = FileAccess.open(code_path, FileAccess.READ)
		if cf != null:
			var c_txt: String = cf.get_as_text().strip_edges()
			if c_txt.is_valid_int():
				exit_code = int(c_txt)
	var out_text: String = ""
	if out_path != "" and FileAccess.file_exists(out_path):
		var of: FileAccess = FileAccess.open(out_path, FileAccess.READ)
		if of != null:
			out_text = _strip_ansi(of.get_as_text()).replace("\r\n", "\n").strip_edges()
	if out_text.length() > MAX_OUTPUT_CHARS:
		out_text = out_text.substr(0, MAX_OUTPUT_CHARS) + "\n... (вывод обрезан)"
	_cleanup_job_files(job)
	var jid: String = str(job.get("job_id", ""))
	if jid != "":
		_job_completed.emit(jid, {
			"cmd_name": cmd_name,
			"exit_code": exit_code,
			"output": out_text,
			"timed_out": timed_out,
		})
	var logger_j: Node = get_node_or_null("/root/AppLogger")
	if bool(job.get("silent_chat_notice", false)):
		var is_st_j: bool = consume_startup_command_flag(cmd_name)
		if is_st_j and logger_j != null and logger_j.has_method("log_event"):
			var lvl_j: String = "ERROR" if (timed_out or exit_code != 0) else "INFO"
			var t_j: String = ("Таймаут автозапуска /%s" % cmd_name) if timed_out else (("✅ Автозапуск /%s завершён" % cmd_name) if exit_code == 0 else ("❌ Автозапуск /%s завершился с кодом %d" % [cmd_name, exit_code]))
			logger_j.call("log_event", "startup", lvl_j, t_j, out_text if out_text != "" else "(вывод пуст)")
	else:
		if logger_j != null and logger_j.has_method("log_event"):
			var lvl_m: String = "ERROR" if (timed_out or exit_code != 0) else "INFO"
			var t_m: String = ("Таймаут команды /%s" % cmd_name) if timed_out else (("Команда /%s выполнена" % cmd_name) if exit_code == 0 else ("Команда /%s завершилась с кодом %d" % [cmd_name, exit_code]))
			logger_j.call("log_event", "background", lvl_m, t_m, out_text if out_text != "" else "(вывод пуст)")
		shell_command_finished.emit(cmd_name, exit_code, out_text, timed_out, false)

func _cleanup_job_files(job: Dictionary) -> void:
	_remove_if_exists(str(job.get("script_path", "")))
	_remove_if_exists(str(job.get("out_path", "")))
	_remove_if_exists(str(job.get("code_path", "")))

func _remove_if_exists(abs_path: String) -> void:
	if abs_path != "" and FileAccess.file_exists(abs_path):
		DirAccess.remove_absolute(abs_path)

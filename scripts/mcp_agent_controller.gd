class_name McpAgentController
extends Node

const MAX_STEPS: int = 10

var host: Control
var ui: Dictionary = {}
var api: ApiClient
var story: StoryController
var mcp_manager: McpManager
var custom_api_manager: CustomApiManager
var web_search_manager: WebSearchManager
var slash_manager: SlashCommandManager = null
var project_manager: ProjectModeManager = null
var git_manager: GitGithubManager = null

var _on_rebuild: Callable
var _on_toast: Callable
var _on_set_locked: Callable
var _on_autosave: Callable
var _on_format_now: Callable
var _on_stamp_latest: Callable

var _active: bool = false
var _paused: bool = false
var _canceled_by_user: bool = false
var max_steps_limit: int = 0
var _step: int = 0
var _step_budget: int = 0
var _messages: Array = []
var _traces: Array = []
var _pending_narrative: String = ""
var _pending_calls: Array[Dictionary] = []
var _user_text: String = ""
var _user_timestamp: String = ""
var _user_attachments: Array = []
var _thinking: String = ""
var _no_context: bool = false
var _use_temp_context: bool = false
var _est_prev_ctx_tokens: int = 0
var _est_user_msg_tokens: int = 0
var _first_prompt_tokens: int = 0
var _acc_content_tokens: int = 0
var _acc_thinking_tokens: int = 0
var _acc_total_tokens: int = 0
var _acc_content_time: float = 0.0
var _acc_thinking_time: float = 0.0
var _acc_total_time: float = 0.0
var _acc_gen_time: float = 0.0
var _acc_gen_tokens: int = 0
var _last_step_tok_per_sec: float = 0.0
var _acc_steps: int = 0

var _banner: PanelContainer = null
var _label: Label = null
var _continue_btn: Button = null
var _cancel_btn: Button = null
var result_processor: ToolResultProcessor = ToolResultProcessor.new()

func setup(
	p_host: Control,
	p_ui: Dictionary,
	p_api: ApiClient,
	p_story: StoryController,
	p_mcp: McpManager,
	p_custom_api: CustomApiManager,
	p_web_search: WebSearchManager,
	p_on_rebuild: Callable,
	p_on_toast: Callable,
	p_on_set_locked: Callable,
	p_on_autosave: Callable,
	p_on_format_now: Callable,
	p_on_stamp_latest: Callable
) -> void:
	host = p_host
	ui = p_ui
	api = p_api
	story = p_story
	mcp_manager = p_mcp
	custom_api_manager = p_custom_api
	web_search_manager = p_web_search
	_on_rebuild = p_on_rebuild
	_on_toast = p_on_toast
	_on_set_locked = p_on_set_locked
	_on_autosave = p_on_autosave
	_on_format_now = p_on_format_now
	_on_stamp_latest = p_on_stamp_latest
	_setup_banner()

func set_slash_manager(p_slash: SlashCommandManager) -> void:
	slash_manager = p_slash

func set_project_manager(p_mgr: ProjectModeManager) -> void:
	project_manager = p_mgr

func set_git_manager(g_mgr: GitGithubManager) -> void:
	git_manager = g_mgr

func is_active() -> bool:
	return _active

func is_paused() -> bool:
	return _paused

func get_pending_user_text() -> String:
	return _user_text

func get_pending_user_timestamp() -> String:
	return _user_timestamp

func is_no_context() -> bool:
	return _no_context

func is_temp_context() -> bool:
	return _use_temp_context

func _setup_banner() -> void:
	if not ui.has("left_vbox") or _banner != null:
		return
	var left_vbox: VBoxContainer = ui["left_vbox"]
	_banner = PanelContainer.new()
	_banner.visible = false
	_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var row: HFlowContainer = HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	_banner.add_child(row)

	_label = Label.new()
	_label.text = "⚠️ Превышено число обращений к инструментам. Продолжить выполнение?"
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.custom_minimum_size = Vector2(180, 0)
	row.add_child(_label)

	var btns: HBoxContainer = HBoxContainer.new()
	btns.add_theme_constant_override("separation", 6)
	btns.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(btns)

	_continue_btn = Button.new()
	_continue_btn.text = "▶ Продолжить"
	_continue_btn.custom_minimum_size = Vector2(0, 32)
	_continue_btn.pressed.connect(_on_continue_pressed)
	btns.add_child(_continue_btn)

	_cancel_btn = Button.new()
	_cancel_btn.text = "✕ Отменить"
	_cancel_btn.custom_minimum_size = Vector2(0, 32)
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	btns.add_child(_cancel_btn)

	var insert_idx: int = left_vbox.get_child_count()
	if ui.has("bottom_dock_panel") and ui["bottom_dock_panel"].get_parent() == left_vbox:
		insert_idx = ui["bottom_dock_panel"].get_index()
	elif ui.has("input_container") and ui["input_container"].get_parent() == left_vbox:
		insert_idx = ui["input_container"].get_index()
	elif ui.has("status_update_row") and ui["status_update_row"].get_parent() == left_vbox:
		insert_idx = ui["status_update_row"].get_index()
	elif ui.has("live_status_label") and ui["live_status_label"].get_parent() == left_vbox:
		insert_idx = ui["live_status_label"].get_index()
	left_vbox.add_child(_banner)
	left_vbox.move_child(_banner, insert_idx)
	style_banner()

func style_banner() -> void:
	if _banner == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.24, 0.17, 0.05, 0.94) if dark else Color(1.0, 0.96, 0.86, 0.98)
	sb.border_color = Color("#f59e0b") if dark else Color("#d97706")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_banner.add_theme_stylebox_override("panel", sb)
	if _label != null:
		_label.add_theme_color_override("font_color", pal["text"])
	if _continue_btn != null:
		var ac: Color = pal["accent"]
		var csb: StyleBoxFlat = StyleBoxFlat.new()
		csb.bg_color = Color(ac.r, ac.g, ac.b, 0.20 if dark else 0.14)
		csb.border_color = ac
		csb.set_border_width_all(1)
		csb.set_corner_radius_all(8)
		csb.content_margin_left = 10
		csb.content_margin_right = 10
		csb.content_margin_top = 4
		csb.content_margin_bottom = 4
		_continue_btn.add_theme_stylebox_override("normal", csb)
		_continue_btn.add_theme_color_override("font_color", ac)
		_continue_btn.add_theme_color_override("font_hover_color", ac)
	if _cancel_btn != null:
		var rc: Color = Color("#f87171") if dark else Color("#dc2626")
		var rsb: StyleBoxFlat = StyleBoxFlat.new()
		rsb.bg_color = Color(rc.r, rc.g, rc.b, 0.14)
		rsb.border_color = Color(rc.r, rc.g, rc.b, 0.55)
		rsb.set_border_width_all(1)
		rsb.set_corner_radius_all(8)
		rsb.content_margin_left = 10
		rsb.content_margin_right = 10
		rsb.content_margin_top = 4
		rsb.content_margin_bottom = 4
		_cancel_btn.add_theme_stylebox_override("normal", rsb)
		_cancel_btn.add_theme_color_override("font_color", rc)
		_cancel_btn.add_theme_color_override("font_hover_color", rc)

func set_max_steps_limit(limit: int) -> void:
	max_steps_limit = maxi(0, limit)
	if not _active and not _paused:
		_step_budget = max_steps_limit

func clear_paused_state() -> void:
	_paused = false
	_active = false
	_step = 0
	_step_budget = max_steps_limit
	_messages.clear()
	_traces.clear()
	_pending_narrative = ""
	_pending_calls.clear()
	_user_text = ""
	_user_timestamp = ""
	_user_attachments.clear()
	_thinking = ""
	_no_context = false
	_use_temp_context = false
	_est_prev_ctx_tokens = 0
	_est_user_msg_tokens = 0
	_first_prompt_tokens = 0
	_acc_content_tokens = 0
	_acc_thinking_tokens = 0
	_acc_total_tokens = 0
	_acc_content_time = 0.0
	_acc_thinking_time = 0.0
	_acc_total_time = 0.0
	_acc_gen_time = 0.0
	_acc_gen_tokens = 0
	_last_step_tok_per_sec = 0.0
	_acc_steps = 0
	if _banner != null:
		_banner.visible = false

func on_stream_error() -> void:
	clear_paused_state()
	if host != null and host.has_method("clear_live_stream"):
		host.call("clear_live_stream")

func _on_continue_pressed() -> void:
	if not _paused:
		return
	var saved_narr: String = _pending_narrative
	var saved_calls: Array[Dictionary] = _pending_calls.duplicate(true)
	_paused = false
	_active = true
	var extra_steps: int = max_steps_limit if max_steps_limit > 0 else MAX_STEPS
	_step_budget = _step + extra_steps
	_pending_narrative = ""
	_pending_calls.clear()
	if _banner != null:
		_banner.visible = false
	_on_set_locked.call(true)
	_execute_calls(saved_narr, saved_calls)

func _on_cancel_pressed() -> void:
	if not _paused:
		return
	clear_paused_state()
	if host != null and host.has_method("clear_live_stream"):
		host.call("clear_live_stream")
	_on_set_locked.call(false)
	_on_rebuild.call()
	_on_autosave.call()
	ui["live_status_label"].text = "Запрос к инструментам отменён и удалён из контекста."
	if host != null and host.has_method("_dispatch_next_queued_request"):
		host.call_deferred("_dispatch_next_queued_request")

func cancel_by_user() -> Dictionary:
	_canceled_by_user = true
	return export_interrupted_snapshot()

func set_banner_visible_for_mode(mode: String) -> void:
	if _banner != null:
		_banner.visible = (_paused and mode == "chat")

func clear_result_buffer() -> void:
	if result_processor != null:
		result_processor.clear()

func start_chat(user_text: String, user_ts: String, no_context: bool = false, use_temp_context: bool = false, user_attachments: Array = []) -> void:
	if _paused:
		clear_paused_state()
	if story != null and story.chat_story_log.is_empty():
		clear_result_buffer()
	_active = true
	_paused = false
	_canceled_by_user = false
	_step = 0
	_step_budget = max_steps_limit
	_traces.clear()
	_pending_narrative = ""
	_pending_calls.clear()
	_user_text = user_text
	_user_timestamp = user_ts
	_user_attachments = user_attachments.duplicate(true)
	_thinking = ""
	_no_context = no_context
	_use_temp_context = use_temp_context
	_first_prompt_tokens = 0
	_acc_content_tokens = 0
	_acc_thinking_tokens = 0
	_acc_total_tokens = 0
	_acc_content_time = 0.0
	_acc_thinking_time = 0.0
	_acc_total_time = 0.0
	_acc_gen_time = 0.0
	_acc_gen_tokens = 0
	_last_step_tok_per_sec = 0.0
	_acc_steps = 0
	_messages.clear()
	if _banner != null:
		_banner.visible = false

	var is_keyless_pollinations: bool = api != null and ("pollinations.ai" in api.base_url.to_lower()) and (api.auth_token.strip_edges() == "" or api.auth_token.strip_edges().to_lower() == "public")
	var is_chat_mode: bool = true
	var tool_prompts: Array[String] = []
	if is_keyless_pollinations:
		if web_search_manager != null and web_search_manager.enabled:
			tool_prompts.append("Веб-поиск: <mcp_call>{\"server\":\"web_search\",\"tool\":\"search\",\"arguments\":{\"query\":\"...\"}}</mcp_call> или fetch_page {\"url\":\"https://...\"}.")
		if mcp_manager != null and mcp_manager.has_active_tools():
			var mp_c: String = mcp_manager.build_agent_system_prompt()
			if mp_c.length() > 1600:
				mp_c = mp_c.substr(0, 1600)
			if mp_c != "":
				tool_prompts.append(mp_c)
		if custom_api_manager != null and custom_api_manager.has_active_apis():
			var ap_c: String = custom_api_manager.build_agent_system_prompt()
			if ap_c.length() > 1000:
				ap_c = ap_c.substr(0, 1000)
			if ap_c != "":
				tool_prompts.append(ap_c)
		if is_chat_mode and slash_manager != null and slash_manager.has_agent_commands():
			var sp_c: String = slash_manager.build_agent_system_prompt(true)
			if sp_c != "":
				tool_prompts.append(sp_c)
		if is_chat_mode and project_manager != null and project_manager.is_active:
			var prj_c: String = project_manager.build_project_system_prompt(true)
			if prj_c != "":
				tool_prompts.append(prj_c)
			if git_manager != null and git_manager.enabled:
				var git_c: String = git_manager.build_agent_system_prompt(project_manager.active_project_dir, true)
				if git_c != "":
					tool_prompts.append(git_c)
	else:
		if web_search_manager != null and web_search_manager.enabled:
			var wp: String = web_search_manager.build_agent_system_prompt()
			if wp != "":
				tool_prompts.append(wp)
		if mcp_manager != null:
			var mp: String = mcp_manager.build_agent_system_prompt()
			if mp != "":
				tool_prompts.append(mp)
		if custom_api_manager != null:
			var ap: String = custom_api_manager.build_agent_system_prompt()
			if ap != "":
				tool_prompts.append(ap)
		if is_chat_mode and slash_manager != null and slash_manager.has_agent_commands():
			var sp: String = slash_manager.build_agent_system_prompt(false)
			if sp != "":
				tool_prompts.append(sp)
		if is_chat_mode and project_manager != null and project_manager.is_active:
			var prj_p: String = project_manager.build_project_system_prompt(false)
			if prj_p != "":
				tool_prompts.append(prj_p)
			if git_manager != null and git_manager.enabled:
				var git_p: String = git_manager.build_agent_system_prompt(project_manager.active_project_dir, false)
				if git_p != "":
					tool_prompts.append(git_p)
		if not tool_prompts.is_empty():
			tool_prompts.append(ToolResultProcessor.build_system_prompt())

	var is_proj_mode_now: bool = is_chat_mode and project_manager != null and project_manager.is_active
	var file_gen_hint: String = ("В режиме проекта создавай и изменяй файлы прямо в проекте через project_write_file / project_edit_file (блоки file:path также сохраняются непосредственно в папку проекта, НЕ в generated_files).") if is_proj_mode_now else FileAttachmentManager.AI_FILE_GEN_PROMPT_HINT
	var sys_prompt: String = "Ты — толковый AI-ассистент. Отвечай на языке пользователя, используй Markdown и блоки кода с указанием языка.\n\n" + file_gen_hint + "\n\n" + "\n\n".join(tool_prompts)
	_messages.append({"role": "system", "content": sys_prompt})

	if use_temp_context:
		var hist_t: Array = story.chat_story_log
		for i in range(hist_t.size()):
			var entry_var: Variant = hist_t[i]
			if entry_var is Dictionary:
				var e: Dictionary = entry_var
				var act_s: String = str(e.get("action", "")).strip_edges()
				var nar_s: String = str(e.get("narrative", "")).strip_edges()
				var u_tmp: bool = bool(e.get("user_temp_context", false))
				var a_tmp: bool = bool(e.get("assistant_temp_context", false))
				if u_tmp and act_s != "":
					_messages.append({"role": "user", "content": act_s})
				if a_tmp and nar_s != "":
					if bool(e.get("is_summary", false)):
						_messages.append({"role": "system", "content": "Краткое резюме предыдущего диалога:\n" + nar_s})
					else:
						_messages.append({"role": "assistant", "content": nar_s})
	elif not no_context:
		var hist: Array = story.chat_story_log
		for i in range(hist.size()):
			var entry_var: Variant = hist[i]
			if entry_var is Dictionary:
				var e: Dictionary = entry_var
				var act_s: String = str(e.get("action", "")).strip_edges()
				var nar_s: String = str(e.get("narrative", "")).strip_edges()
				var u_in: bool = bool(e.get("user_in_context", true))
				var a_in: bool = bool(e.get("assistant_in_context", true))
				if u_in and act_s != "":
					_messages.append({"role": "user", "content": act_s})
				if a_in and nar_s != "":
					if bool(e.get("is_summary", false)):
						_messages.append({"role": "system", "content": "Краткое резюме предыдущего диалога:\n" + nar_s})
					else:
						_messages.append({"role": "assistant", "content": nar_s})

	_est_prev_ctx_tokens = ApiClient.estimate_messages_tokens(_messages)
	_est_user_msg_tokens = ApiClient.estimate_tokens(user_text)
	var cur_u_msg: Dictionary = {"role": "user", "content": user_text}
	if not _user_attachments.is_empty():
		cur_u_msg["attachments"] = _user_attachments
	_messages.append(cur_u_msg)

	var start_status: String = "🤖 Думаю (инструменты активны)..."
	ui["live_status_label"].text = start_status
	if host != null and host.has_method("begin_live_stream"):
		host.call("begin_live_stream", user_text, start_status, "chat", _user_attachments)
	api.send_chat(_messages, host.get_tree(), false)

func _sync_live_traces(active_call: Dictionary = {}) -> void:
	if host == null or not host.has_method("update_live_stream_traces"):
		return
	var combined: Array = []
	for tr in _traces:
		combined.append(tr)
	if not active_call.is_empty():
		combined.append(active_call)
	host.call("update_live_stream_traces", combined)

func _execute_calls(narrative: String, calls: Array[Dictionary]) -> void:
	_step += 1
	# Сохраняем промежуточные пояснения модели хронологически прямо перед вызовами инструментов этого шага
	var step_note: String = mcp_manager.strip_mcp_call_blocks(narrative)
	step_note = mcp_manager.strip_mcp_learn_blocks(step_note).strip_edges()
	if step_note != "":
		_traces.append({
			"kind": "note",
			"text": step_note,
			"step": _step
		})
		_sync_live_traces()
	var results_blocks: Array[String] = []
	var tool_image_paths: Array[String] = []
	var had_errors: bool = false
	for call_item in calls:
		var srv_id: String = str(call_item.get("serverId", "")).strip_edges()
		var tool_name: String = str(call_item.get("tool", "")).strip_edges()
		var args_var: Variant = call_item.get("arguments", {})
		var args_dict: Dictionary = args_var if args_var is Dictionary else {}
		var extract_var: Variant = call_item.get("extract", {})
		var extract_dict: Dictionary = extract_var if extract_var is Dictionary else {}

		if project_manager != null and project_manager.is_active and not GitGithubManager.is_git_github_tool(tool_name) and (srv_id.to_lower() == "project" or ProjectModeManager.is_project_tool(tool_name)):
			var prj_srv_label: String = "📁 Проект: " + project_manager.get_active_project_name()
			var p_target: String = str(args_dict.get("path", args_dict.get("query", ""))).strip_edges()
			var st_prj: String = "📁 Проект → %s%s" % [tool_name, (" (" + p_target.substr(0, 42) + ")") if p_target != "" else ""]
			ui["live_status_label"].text = st_prj
			if host != null and host.has_method("set_live_stream_status"):
				host.call("set_live_stream_status", st_prj)
			_sync_live_traces({
				"server_name": prj_srv_label,
				"tool_name": tool_name,
				"arguments": args_dict.duplicate(true),
				"output": "",
				"is_error": false,
				"running": true,
				"elapsed_ms": 0,
				"expanded": false
			})
			var p_t0: int = Time.get_ticks_msec()
			var p_res: Dictionary = project_manager.execute_tool(tool_name, args_dict)
			var p_dt: int = maxi(1, Time.get_ticks_msec() - p_t0)
			var p_ok: bool = bool(p_res.get("ok", false))
			var p_err: bool = not p_ok
			if p_err:
				had_errors = true
			var p_out: String = str(p_res.get("output", p_res.get("error", ""))).strip_edges()
			if p_out == "":
				p_out = "(пустой ответ)"
			var p_fmt: Dictionary = result_processor.format_tool_output(prj_srv_label, tool_name, p_out, p_err, extract_dict)
			var p_diff: String = str(p_res.get("diff", ""))
			var p_diff_stats: String = str(p_res.get("diff_stats", ""))
			var p_file_path: String = str(p_res.get("file_path", ""))
			var p_rel_path: String = str(p_res.get("rel_path", ""))
			var p_encoding: String = str(p_res.get("encoding", ""))
			_traces.append({
				"server_name": prj_srv_label,
				"tool_name": tool_name,
				"arguments": args_dict.duplicate(true),
				"output": str(p_fmt.get("trace_text", "")),
				"diff": p_diff,
				"diff_stats": p_diff_stats,
				"file_path": p_file_path,
				"rel_path": p_rel_path,
				"encoding": p_encoding,
				"is_error": p_err,
				"elapsed_ms": p_dt,
				"expanded": false
			})
			_sync_live_traces()
			if p_ok and ProjectModeManager.normalize_project_tool_name(tool_name) in ["project_write_file", "project_edit_file", "project_delete_file", "project_generate_icon"] and host != null and host.has_method("_refresh_project_tree_if_open"):
				host.call("_refresh_project_tree_if_open")
			results_blocks.append(str(p_fmt.get("agent_text", "")))
			continue
		if git_manager != null and git_manager.enabled and project_manager != null and project_manager.is_active and (srv_id.to_lower() in ["git", "github", "git_github"] or GitGithubManager.is_git_github_tool(tool_name)):
			var norm_git_tool: String = GitGithubManager.normalize_git_tool_name(tool_name)
			var git_srv_label: String = "⚙️ Локальная команда" if norm_git_tool == "project_run_command" else "🔀 Git / GitHub"
			var st_git: String = ("⚙️ %s..." % norm_git_tool) if norm_git_tool == "project_run_command" else ("🔀 %s..." % norm_git_tool)
			ui["live_status_label"].text = st_git
			if host != null and host.has_method("set_live_stream_status"):
				host.call("set_live_stream_status", st_git)
			_sync_live_traces({
				"server_name": git_srv_label,
				"tool_name": norm_git_tool,
				"arguments": args_dict.duplicate(true),
				"output": "",
				"is_error": false,
				"running": true,
				"elapsed_ms": 0,
				"expanded": false
			})
			var g_t0: int = Time.get_ticks_msec()
			var git_status_cb: Callable = func(msg: String):
				if _canceled_by_user:
					return
				ui["live_status_label"].text = msg
				if host != null and host.has_method("set_live_stream_status"):
					host.call("set_live_stream_status", msg)
			var git_cancel_cb: Callable = func() -> bool:
				return _canceled_by_user
			var g_res: Dictionary = await git_manager.execute_tool_async(host.get_tree(), project_manager.active_project_dir, norm_git_tool, args_dict, git_status_cb, git_cancel_cb)
			if _canceled_by_user:
				return
			var g_dt: int = maxi(1, Time.get_ticks_msec() - g_t0)
			var g_ok: bool = bool(g_res.get("ok", false))
			var g_err: bool = not g_ok
			if g_err:
				had_errors = true
			var g_out: String = str(g_res.get("text", g_res.get("error", ""))).strip_edges()
			if g_out == "":
				g_out = "(пустой ответ)"
			var g_fmt: Dictionary = result_processor.format_tool_output(git_srv_label, norm_git_tool, g_out, g_err, extract_dict)
			_traces.append({
				"server_name": git_srv_label,
				"tool_name": norm_git_tool,
				"arguments": args_dict.duplicate(true),
				"output": str(g_fmt.get("trace_text", "")),
				"is_error": g_err,
				"elapsed_ms": g_dt,
				"expanded": false
			})
			_sync_live_traces()
			if g_ok and (norm_git_tool in ["git_branch", "git_pull", "git_restore", "project_run_command"]) and host != null and host.has_method("_refresh_project_tree_if_open"):
				host.call("_refresh_project_tree_if_open")
			if g_ok and g_res.has("image_paths") and g_res["image_paths"] is Array:
				for ip_var in g_res["image_paths"]:
					var ip_s: String = str(ip_var).strip_edges()
					if ip_s != "" and FileAccess.file_exists(ip_s) and not (ip_s in tool_image_paths):
						tool_image_paths.append(ip_s)
			results_blocks.append(str(g_fmt.get("agent_text", "")))
			continue
		if ToolResultProcessor.is_local_data_call(srv_id, tool_name):
			var clean_local: String = "list_results" if tool_name.to_lower() == "list_results" else "query_result"
			var st_loc: String = "⚙️ Локальный фильтр: %s..." % clean_local
			ui["live_status_label"].text = st_loc
			if host != null and host.has_method("set_live_stream_status"):
				host.call("set_live_stream_status", st_loc)
			_sync_live_traces({
				"server_name": "⚙️ Локальный фильтр",
				"tool_name": clean_local,
				"arguments": args_dict.duplicate(true),
				"output": "",
				"is_error": false,
				"running": true,
				"elapsed_ms": 0,
				"expanded": false
			})
			var l_t0: int = Time.get_ticks_msec()
			var l_res: Dictionary = result_processor.execute_local_call(clean_local, args_dict)
			var l_dt: int = maxi(1, Time.get_ticks_msec() - l_t0)
			var l_err: bool = bool(l_res.get("is_error", false))
			if l_err:
				had_errors = true
			var l_out: String = str(l_res.get("output", "")).strip_edges()
			_traces.append({
				"server_name": "⚙️ Локальный фильтр",
				"tool_name": clean_local,
				"arguments": args_dict.duplicate(true),
				"output": l_out,
				"is_error": l_err,
				"elapsed_ms": l_dt,
				"expanded": false
			})
			_sync_live_traces()
			results_blocks.append("Результат [Локальный фильтр / %s] (%s):\n%s" % [
				clean_local, "ОШИБКА" if l_err else "OK", l_out
			])
			continue

		if web_search_manager != null and web_search_manager.enabled and WebSearchManager.is_web_call(srv_id, tool_name):
			var clean_t: String = "web_fetch" if tool_name.to_lower() == "web_fetch" else "web_search"
			var st_web: String = ("🌐 Читаю страницу: %s..." % str(args_dict.get("url", "")).substr(0, 48)) if clean_t == "web_fetch" else ("🌐 Ищу в сети: «%s»..." % str(args_dict.get("query", args_dict.get("q", ""))).substr(0, 48))
			ui["live_status_label"].text = st_web
			if host != null and host.has_method("set_live_stream_status"):
				host.call("set_live_stream_status", st_web)
			_sync_live_traces({
				"server_name": "🌐 Веб-поиск",
				"tool_name": clean_t,
				"arguments": args_dict.duplicate(true),
				"output": "",
				"is_error": false,
				"running": true,
				"elapsed_ms": 0,
				"expanded": false
			})
			var w_t0: int = Time.get_ticks_msec()
			var w_res: Dictionary = await web_search_manager.execute_tool(host.get_tree(), clean_t, args_dict)
			if _canceled_by_user:
				return
			var w_dt: int = maxi(1, Time.get_ticks_msec() - w_t0)
			var w_err: bool = bool(w_res.get("is_error", false))
			var w_out: String = str(w_res.get("output", "")).strip_edges()
			if w_err:
				had_errors = true
				var learned_w: String = web_search_manager.record_autonomous_error_lesson(clean_t, args_dict, w_out)
				if learned_w != "" and _on_toast.is_valid():
					_on_toast.call("🛡️ Самообучение (Поиск в сети): добавлено правило ошибки")
			if w_out == "":
				w_out = "(пустой ответ)"
			var w_fmt: Dictionary = result_processor.format_tool_output("Веб-поиск", clean_t, w_out, w_err, extract_dict)
			var w_trace_args: Dictionary = args_dict.duplicate(true)
			if not extract_dict.is_empty():
				w_trace_args["_extract"] = extract_dict.duplicate(true)
			_traces.append({
				"server_name": "🌐 Веб-поиск",
				"tool_name": clean_t,
				"arguments": w_trace_args,
				"output": str(w_fmt.get("trace_text", "")),
				"is_error": w_err,
				"elapsed_ms": w_dt,
				"expanded": false
			})
			_sync_live_traces()
			results_blocks.append(str(w_fmt.get("agent_text", "")))
			continue

		if slash_manager != null and SlashCommandManager.is_slash_call(srv_id, tool_name):
			var allowed_cmd: Dictionary = slash_manager.resolve_agent_command(tool_name)
			if allowed_cmd.is_empty():
				had_errors = true
				var denied_msg: String = "Команда «%s» не разрешена для вызова ИИ-агентом. Включите галочку «🤖 Агенту» в /commands." % tool_name
				_traces.append({
					"server_name": "⌨️ Команда",
					"tool_name": "/" + tool_name.trim_prefix("/"),
					"arguments": args_dict.duplicate(true),
					"output": denied_msg,
					"is_error": true,
					"elapsed_ms": 1,
					"expanded": false
				})
				_sync_live_traces()
				results_blocks.append("Результат [Команда /%s] (ОШИБКА):\n%s" % [tool_name.trim_prefix("/"), denied_msg])
				continue
			var slash_err: bool = await _run_agent_slash_command(allowed_cmd, args_dict, extract_dict, results_blocks)
			if _canceled_by_user:
				return
			if slash_err:
				had_errors = true
			continue

		var is_explicit_api: bool = srv_id.begins_with("api:")
		var api_match: Dictionary = {}
		if custom_api_manager != null and is_explicit_api:
			api_match = custom_api_manager.find_api_and_endpoint(srv_id, tool_name)
		var matched_mcp: Dictionary = {} if is_explicit_api else mcp_manager.find_server_for_call(srv_id, tool_name)
		if matched_mcp.is_empty() and api_match.is_empty() and custom_api_manager != null:
			api_match = custom_api_manager.find_api_and_endpoint(srv_id, tool_name)

		if not api_match.is_empty():
			var api_d: Dictionary = api_match["api"]
			var ep_d: Dictionary = api_match["endpoint"]
			var api_id: String = str(api_d.get("id", ""))
			var api_name: String = str(api_d.get("name", "Custom API"))
			var ep_label: String = str(ep_d.get("name", tool_name))
			var st_api: String = "🌐 Выполняю API: %s → %s..." % [api_name, ep_label]
			ui["live_status_label"].text = st_api
			if host != null and host.has_method("set_live_stream_status"):
				host.call("set_live_stream_status", st_api)
			_sync_live_traces({
				"server_name": "API: " + api_name,
				"tool_name": ep_label,
				"arguments": args_dict.duplicate(true),
				"output": "",
				"is_error": false,
				"running": true,
				"elapsed_ms": 0,
				"expanded": false
			})
			var t0_api: int = Time.get_ticks_msec()
			var api_res: Dictionary = await custom_api_manager.execute_endpoint(host.get_tree(), api_id, str(ep_d.get("id", ep_label)), args_dict)
			if _canceled_by_user:
				return
			var dt_api: int = maxi(1, Time.get_ticks_msec() - t0_api)
			var is_err_api: bool = bool(api_res.get("is_error", true))
			if is_err_api:
				had_errors = true
			var out_api: String = str(api_res.get("output", "")).strip_edges()
			if out_api == "":
				out_api = "(пустой ответ)"
			var req_redacted: Variant = api_res.get("redacted_request", args_dict)
			var api_trace_args: Dictionary = (req_redacted as Dictionary).duplicate(true) if req_redacted is Dictionary else args_dict.duplicate(true)
			if not extract_dict.is_empty():
				api_trace_args["_extract"] = extract_dict.duplicate(true)
			var api_fmt: Dictionary = result_processor.format_tool_output("API: " + api_name, ep_label, out_api, is_err_api, extract_dict)
			_traces.append({
				"server_name": "API: " + api_name,
				"tool_name": ep_label,
				"arguments": api_trace_args,
				"output": str(api_fmt.get("trace_text", "")),
				"is_error": is_err_api,
				"elapsed_ms": dt_api,
				"expanded": false
			})
			_sync_live_traces()
			results_blocks.append(str(api_fmt.get("agent_text", "")))
			continue

		if matched_mcp.is_empty():
			if slash_manager != null and slash_manager.has_agent_commands():
				var fb_cmd: Dictionary = slash_manager.resolve_agent_command(tool_name)
				if not fb_cmd.is_empty():
					var fb_err: bool = await _run_agent_slash_command(fb_cmd, args_dict, extract_dict, results_blocks)
					if _canceled_by_user:
						return
					if fb_err:
						had_errors = true
					continue
			had_errors = true
			results_blocks.append("Инструмент %s: активный MCP-сервер или Custom API не найден." % tool_name)
			continue

		var target_id: String = str(matched_mcp.get("id", ""))
		var target_name: String = str(matched_mcp.get("name", "MCP"))
		var st_mcp: String = "🧩 Выполняю MCP: %s → %s..." % [target_name, tool_name]
		ui["live_status_label"].text = st_mcp
		if host != null and host.has_method("set_live_stream_status"):
			host.call("set_live_stream_status", st_mcp)
		_sync_live_traces({
			"server_name": target_name,
			"tool_name": tool_name,
			"arguments": args_dict.duplicate(true),
			"output": "",
			"is_error": false,
			"running": true,
			"elapsed_ms": 0,
			"expanded": false
		})
		var t0: int = Time.get_ticks_msec()
		var res: Dictionary = await mcp_manager.call_tool(host.get_tree(), target_id, tool_name, args_dict)
		if _canceled_by_user:
			return
		var dt_ms: int = maxi(1, Time.get_ticks_msec() - t0)
		var is_err: bool = (not bool(res.get("ok", false))) or bool(res.get("is_error", false))
		var out_text: String = str(res.get("output", res.get("error", ""))).strip_edges()
		if is_err:
			had_errors = true
			var learned_m: String = mcp_manager.record_autonomous_error_lesson(target_id, tool_name, args_dict, out_text)
			if learned_m != "" and _on_toast.is_valid():
				_on_toast.call("🛡️ Самообучение MCP (%s): добавлено правило ошибки" % target_name)
		if out_text == "":
			out_text = "(пустой ответ)"

		var mcp_fmt: Dictionary = result_processor.format_tool_output(target_name, tool_name, out_text, is_err, extract_dict)
		var mcp_trace_args: Dictionary = args_dict.duplicate(true)
		if not extract_dict.is_empty():
			mcp_trace_args["_extract"] = extract_dict.duplicate(true)
		_traces.append({
			"server_name": target_name,
			"tool_name": tool_name,
			"arguments": mcp_trace_args,
			"output": str(mcp_fmt.get("trace_text", "")),
			"is_error": is_err,
			"elapsed_ms": dt_ms,
			"expanded": false
		})
		_sync_live_traces()
		results_blocks.append(str(mcp_fmt.get("agent_text", "")))

	if _canceled_by_user:
		return
	_messages.append({"role": "assistant", "content": narrative})
	var err_hint: String = " Часть вызовов завершилась ошибкой — проверь точную схему параметров инструмента (типы, enum, имена полей) перед повторным вызовом." if had_errors else ""
	var img_atts: Array = []
	var img_hint: String = ""
	if not tool_image_paths.is_empty():
		var proto_s: String = api.get_active_protocol() if (api != null and api.has_method("get_active_protocol")) else "openai"
		var img_names: Array[String] = []
		for tip in tool_image_paths:
			if img_atts.size() >= 6:
				break
			var att_d: Dictionary = FileAttachmentManager.inspect_file(tip, proto_s, false)
			if bool(att_d.get("supported", false)) and str(att_d.get("kind", "")) == "image":
				img_atts.append(att_d)
				img_names.append(str(att_d.get("name", tip.get_file())))
		if not img_atts.is_empty():
			img_hint = "\n\n🖼️ К этому сообщению прикреплено %d скриншот(ов) из артефактов CI (%s). Визуально проанализируй их на предмет багов вёрстки, обрезанных элементов, шрифтов, контраста или ошибок рендера и при необходимости сразу исправь код проекта." % [img_atts.size(), ", ".join(img_names)]
	var next_u_msg: Dictionary = {
		"role": "user",
		"content": "[MCP_TOOL_RESULTS]\n" + "\n\n".join(results_blocks) + img_hint + "\n\nИспользуй эти реальные данные." + err_hint + " Продолжай выполнять задачу автономно до полного завершения (вызывай следующие инструменты без остановки, пока все необходимые шаги не будут сделаны). Остановись и дай итоговый ответ в Markdown только когда задача полностью выполнена, требуются вводные от пользователя или возникла непреодолимая сложность."
	}
	if not img_atts.is_empty():
		next_u_msg["attachments"] = img_atts
	_messages.append(next_u_msg)
	var next_status: String = "🤖 Формирую ответ по данным инструментов (шаг %d)..." % _step
	ui["live_status_label"].text = next_status
	if host != null and host.has_method("reset_live_stream_turn"):
		host.call("reset_live_stream_turn", next_status)
	elif host != null and host.has_method("set_live_stream_status"):
		host.call("set_live_stream_status", next_status)
	else:
		ui["narrative_box"].clear()
		ui["narrative_box"].visible = true
		var fs: int = host.layout.current_font_size + 1 if host.get("layout") != null else 15
		ui["narrative_box"].append_text("[color=#38bdf8][font_size=%d]Вы: %s[/font_size][/color]\n\n" % [fs, CommonStyle.escape_bbcode(_user_text)])
	_compact_agent_messages_if_needed()
	api.send_chat(_messages, host.get_tree(), false)

func _compact_agent_messages_if_needed() -> void:
	if api == null or _messages.size() < 8:
		return
	var ctx_lim: int = int(api.call("get_model_context_limit")) if api.has_method("get_model_context_limit") else 128000
	if ctx_lim <= 0:
		ctx_lim = 128000
	var threshold: int = int(float(ctx_lim) * 0.82)
	if host != null and host.has_method("get_auto_compress_threshold_tokens"):
		var cfg_thr: int = int(host.call("get_auto_compress_threshold_tokens"))
		if cfg_thr > 0:
			threshold = mini(threshold, cfg_thr)
	var cur_est: int = ApiClient.estimate_messages_tokens(_messages)
	if cur_est < threshold:
		return
	# Compact older intermediate tool-result turns while keeping system prompt, initial request, and last 6 turns intact
	var keep_tail: int = 6
	var end_idx: int = _messages.size() - keep_tail
	var compacted_any: bool = false
	for i in range(2, end_idx):
		var m_var: Variant = _messages[i]
		if not (m_var is Dictionary):
			continue
		var m: Dictionary = m_var
		var c_str: String = str(m.get("content", ""))
		if m.has("attachments") and c_str.begins_with("[MCP_TOOL_RESULTS]"):
			m.erase("attachments")
			compacted_any = true
		if c_str.length() > 700:
			if c_str.begins_with("[MCP_TOOL_RESULTS]"):
				m["content"] = c_str.substr(0, 520) + "\n... [промежуточный вывод инструмента сокращён для экономии контекста]"
			else:
				m["content"] = c_str.substr(0, 520) + "\n... [сокращено]"
			compacted_any = true
	if compacted_any and _on_toast.is_valid():
		var after_est: int = ApiClient.estimate_messages_tokens(_messages)
		_on_toast.call("🗜️ Рабочий контекст агента уплотнён (%d → %d tok)" % [cur_est, after_est])

func _run_agent_slash_command(cmd_d: Dictionary, args_dict: Dictionary, extract_dict: Dictionary, results_blocks: Array[String]) -> bool:
	var c_name: String = str(cmd_d.get("name", ""))
	var is_builtin: bool = bool(cmd_d.get("builtin", false))
	var arg_s: String = ""
	for k in ["args", "arg", "value", "query", "model", "theme"]:
		if args_dict.has(k) and str(args_dict.get(k, "")).strip_edges() != "":
			arg_s = str(args_dict.get(k, "")).strip_edges()
			break
	var st_cmd: String = "⌨️ Выполняю команду /%s..." % c_name
	ui["live_status_label"].text = st_cmd
	if host != null and host.has_method("set_live_stream_status"):
		host.call("set_live_stream_status", st_cmd)
	_sync_live_traces({
		"server_name": "⌨️ Команда" if is_builtin else "💻 Shell-команда",
		"tool_name": "/" + c_name,
		"arguments": args_dict.duplicate(true),
		"output": "",
		"is_error": false,
		"running": true,
		"elapsed_ms": 0,
		"expanded": false
	})
	var t0_s: int = Time.get_ticks_msec()
	var s_res: Dictionary = {}
	if is_builtin:
		if host != null and host.has_method("execute_builtin_command_for_agent"):
			var raw_r: Variant = await host.call("execute_builtin_command_for_agent", c_name, arg_s)
			if raw_r is Dictionary:
				s_res = raw_r as Dictionary
			else:
				s_res = {"is_error": false, "output": str(raw_r)}
		else:
			s_res = {"is_error": true, "output": "Встроенные команды недоступны для агента."}
	else:
		s_res = await slash_manager.execute_custom_command_async(cmd_d, arg_s)
	var dt_s: int = maxi(1, Time.get_ticks_msec() - t0_s)
	var s_err: bool = bool(s_res.get("is_error", false))
	var s_out: String = str(s_res.get("output", "")).strip_edges()
	if s_out == "":
		s_out = "(вывод пуст)"
	var s_fmt: Dictionary = result_processor.format_tool_output("Команда /" + c_name, "/" + c_name, s_out, s_err, extract_dict)
	var s_trace_args: Dictionary = args_dict.duplicate(true)
	if not extract_dict.is_empty():
		s_trace_args["_extract"] = extract_dict.duplicate(true)
	_traces.append({
		"server_name": "⌨️ Команда" if is_builtin else "💻 Shell-команда",
		"tool_name": "/" + c_name,
		"arguments": s_trace_args,
		"output": str(s_fmt.get("trace_text", "")),
		"is_error": s_err,
		"elapsed_ms": dt_s,
		"expanded": false
	})
	_sync_live_traces()
	results_blocks.append(str(s_fmt.get("agent_text", "")))
	return s_err

func handle_turn(narrative: String, thinking: String, stats_data: Dictionary) -> void:
	if _canceled_by_user:
		return
	if thinking.strip_edges() != "":
		_thinking = (_thinking + "\n\n" + thinking.strip_edges()).strip_edges()
	var step_cont: int = int(stats_data.get("content_tokens", 0))
	var step_th: int = int(stats_data.get("thinking_tokens", 0))
	var step_tot: int = int(stats_data.get("total_tokens", step_cont + step_th))
	var step_p: int = int(stats_data.get("prompt_tokens", 0))
	_acc_steps += 1
	_acc_content_tokens += step_cont
	_acc_thinking_tokens += step_th
	_acc_total_tokens += step_tot
	_acc_content_time += float(stats_data.get("content_time", 0.0))
	_acc_thinking_time += float(stats_data.get("thinking_time", 0.0))
	_acc_total_time += float(stats_data.get("total_time", stats_data.get("content_time", 0.0)))
	var step_tps: float = float(stats_data.get("tok_per_sec", 0.0))
	var step_gt: float = float(stats_data.get("gen_time", 0.0))
	if step_gt > 0.01 and step_tot > 0:
		_acc_gen_time += step_gt
		_acc_gen_tokens += step_tot
	elif step_tps > 0.01 and step_tot > 0:
		_acc_gen_time += float(step_tot) / step_tps
		_acc_gen_tokens += step_tot
	if step_tps > 0.01:
		_last_step_tok_per_sec = step_tps
	if _first_prompt_tokens == 0 and step_p > 0:
		_first_prompt_tokens = step_p
	story.chat_tokens += step_tot
	if not _no_context and step_p > 0:
		story.chat_context_tokens = step_p

	var calls: Array[Dictionary] = mcp_manager.extract_mcp_calls(narrative)
	if not calls.is_empty():
		if _step_budget <= 0 or _step < _step_budget:
			_execute_calls(narrative, calls)
			return
		# Лимит шагов: пауза с кнопками «Продолжить» и «Отменить»
		_active = false
		_paused = true
		_pending_narrative = narrative
		_pending_calls = calls.duplicate(true)
		_on_set_locked.call(false)
		ui["live_status_label"].text = "⚠️ Превышено число обращений к инструментам (%d)" % _step
		if _label != null:
			_label.text = "⚠️ Превышено число обращений к инструментам (%d). Продолжить выполнение?" % _step
		if _banner != null:
			_banner.visible = (story.current_mode == "chat")
			style_banner()
		var summary_lines: Array[String] = []
		for tr in _traces:
			var tr_d: Dictionary = tr
			var st_ico: String = "❌" if bool(tr_d.get("is_error", false)) else "✅"
			summary_lines.append("%s %s → %s (%d мс)" % [st_ico, str(tr_d.get("server_name", "MCP")), str(tr_d.get("tool_name", "")), int(tr_d.get("elapsed_ms", 0))])
		var trace_preview: String = ("\n[color=#94a3b8]" + "\n".join(summary_lines) + "[/color]") if not summary_lines.is_empty() else ""
		var fs_p: int = host.layout.current_font_size + 1 if host.get("layout") != null else 15
		ui["narrative_box"].clear()
		ui["narrative_box"].visible = true
		ui["narrative_box"].append_text(
			"[color=#38bdf8][font_size=%d]Вы: %s[/font_size][/color]%s\n\n[color=#f59e0b][b]⚠️ Превышено число обращений к инструментам (%d).[/b] Нажмите «Продолжить» или «Отменить» ниже.[/color]" % [
				fs_p,
				CommonStyle.escape_bbcode(_user_text),
				trace_preview,
				_step
			]
		)
		NarrativeManager.scroll_to_bottom(ui)
		return

	# Итоговый ответ: обрабатываем mcp_learn (самообучение) и очищаем скрытые блоки
	var learn_notes: Array[Dictionary] = mcp_manager.extract_mcp_learn_notes(narrative)
	var clean_answer: String = mcp_manager.strip_mcp_call_blocks(narrative)
	clean_answer = mcp_manager.strip_mcp_learn_blocks(clean_answer)
	if clean_answer == "":
		clean_answer = narrative.strip_edges()

	if learn_notes.size() > 0:
		var applied: Array[String] = mcp_manager.apply_mcp_learn_notes(learn_notes, web_search_manager)
		if applied.size() > 0 and _on_toast.is_valid():
			_on_toast.call("🧠 Самообучение MCP: обновлено правил — %d" % applied.size())

	var total_in: int = _first_prompt_tokens if _first_prompt_tokens > 0 else (_est_prev_ctx_tokens + _est_user_msg_tokens)
	var msg_in: int = mini(total_in, _est_user_msg_tokens)
	var prev_in: int = maxi(0, total_in - msg_in)
	var agg_tps: float = 0.0
	if _acc_gen_time > 0.05 and _acc_gen_tokens > 0:
		agg_tps = snappedf(float(_acc_gen_tokens) / _acc_gen_time, 0.1)
	elif _last_step_tok_per_sec > 0.0:
		agg_tps = snappedf(_last_step_tok_per_sec, 0.1)
	var agg_stats: Dictionary = {
		"content_tokens": _acc_content_tokens,
		"content_time": _acc_content_time,
		"thinking_tokens": _acc_thinking_tokens,
		"thinking_time": _acc_thinking_time,
		"total_tokens": _acc_total_tokens,
		"total_time": _acc_total_time,
		"gen_time": _acc_gen_time,
		"tok_per_sec": agg_tps,
		"prompt_tokens": total_in,
		"agent_steps": _acc_steps
	}
	var target_proj_dir: String = project_manager.active_project_dir if (project_manager != null and project_manager.is_active) else ""
	var ctx_files: Array = FileAttachmentManager.collect_context_files_from_log(story.chat_story_log, _user_attachments) if (target_proj_dir == "" and story != null) else []
	var gen_res: Dictionary = FileAttachmentManager.extract_and_save_generated_files(clean_answer, target_proj_dir, ctx_files)
	var final_answer_txt: String = str(gen_res.get("cleaned_text", clean_answer))
	var gen_files_arr: Array = gen_res.get("files", []) if gen_res.get("files", []) is Array else []
	var saved_u_atts: Array = FileAttachmentManager.strip_heavy_fields_for_history(_user_attachments)
	var entry: Dictionary = {
		"action": _user_text,
		"attachments": saved_u_atts,
		"generated_files": gen_files_arr,
		"user_timestamp": _user_timestamp,
		"user_stats": {
			"prompt_tokens": total_in,
			"prev_context_tokens": prev_in,
			"message_tokens": msg_in
		},
		"narrative": final_answer_txt,
		"timestamp": _on_format_now.call(),
		"thinking": _thinking,
		"thinking_expanded": false,
		"stats": agg_stats,
		"model": api.model_name,
		"address": api.base_url,
		"mcp_calls": _traces.duplicate(true),
		"user_in_context": (not _no_context) and (not _use_temp_context),
		"assistant_in_context": (not _no_context) and (not _use_temp_context),
		"user_temp_context": _use_temp_context,
		"assistant_temp_context": _use_temp_context
	}
	var used_mcp_sound: bool = _traces.size() > 0
	var used_thinking_sound: bool = _thinking.strip_edges() != "" or _acc_thinking_tokens > 0
	story.chat_story_log.append(entry)
	if not _no_context and not _use_temp_context and host.has_method("_recalculate_chat_context_tokens"):
		host.call("_recalculate_chat_context_tokens")
	clear_paused_state()
	if host != null and host.has_method("clear_live_stream"):
		host.call("clear_live_stream")
	if host.has_method("update_smartbar_ui"):
		host.call("update_smartbar_ui")
	if story != null and story.current_mode == "chat":
		_on_rebuild.call()
	else:
		NarrativeManager.invalidate_mode_cache(ui, "chat")
		if _on_toast.is_valid():
			_on_toast.call("💬 Ответ в Чате готов")
	_on_set_locked.call(false)
	if host != null and host.has_method("_notify_ai_event"):
		var s_id: String = SoundManager.SOUND_CHAT_MCP if used_mcp_sound else (SoundManager.SOUND_CHAT_THINKING if used_thinking_sound else SoundManager.SOUND_CHAT_REPLY)
		host.call("_notify_ai_event", s_id, clean_answer)
	_on_autosave.call()
	if not _no_context and not _use_temp_context and host != null and host.has_method("_maybe_auto_compress_context"):
		host.call_deferred("_maybe_auto_compress_context")
	if host != null and host.has_method("_dispatch_next_queued_request"):
		host.call_deferred("_dispatch_next_queued_request")

func export_interrupted_snapshot() -> Dictionary:
	if not _active and not _paused and _traces.is_empty() and _thinking.strip_edges() == "" and _pending_narrative.strip_edges() == "":
		return {}
	var snap: Dictionary = {
		"user_text": _user_text,
		"user_timestamp": _user_timestamp,
		"attachments": FileAttachmentManager.strip_heavy_fields_for_history(_user_attachments),
		"traces": _traces.duplicate(true),
		"mcp_calls": _traces.duplicate(true),
		"thinking": _thinking,
		"partial_narrative": _pending_narrative,
		"no_context": _no_context,
		"temp_context": _use_temp_context,
		"est_prev_ctx_tokens": _est_prev_ctx_tokens,
		"est_user_msg_tokens": _est_user_msg_tokens,
		"first_prompt_tokens": _first_prompt_tokens,
		"acc_content_tokens": _acc_content_tokens,
		"acc_thinking_tokens": _acc_thinking_tokens,
		"acc_total_tokens": _acc_total_tokens,
		"acc_content_time": _acc_content_time,
		"acc_thinking_time": _acc_thinking_time,
		"acc_total_time": _acc_total_time,
		"acc_steps": maxi(1, _acc_steps)
	}
	clear_paused_state()
	return snap

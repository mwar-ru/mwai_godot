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
signal _user_approval_resolved(approved: bool)
var _waiting_user_approval: bool = false
var _step: int = 0
var _step_budget: int = 0
var _overflow_retries: int = 0
var _stream_error_retries: int = 0
var _intent_nudges: int = 0
var _truncated_call_retries: int = 0
var _last_step_prompt_tokens: int = 0
var _pending_continue_user_note: String = ""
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
var _hallucination_nudges: int = 0
var _self_check_nudges: int = 0
var _modified_files: Array[String] = []
var _verified_after_edit: bool = false
var _recent_call_sigs: Dictionary = {}
var _step_cards_emitted: int = 0
var _user_bubble_committed: bool = false
var _cur_step_thinking: String = ""
var _cur_step_stats: Dictionary = {}
var _cur_step_traces_start: int = 0
var _cur_step_user_text: String = ""
var _cur_step_user_ts: String = ""
var _cur_step_user_atts: Array = []
var _cur_step_collapsed_title: String = ""
var _cur_step_collapsed_body: String = ""
var _cur_step_sender_device: String = ""
var _cur_step_is_system: bool = false
var _reasoning_loop_retries: int = 0
var _active_running_trace: Dictionary = {}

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
	_overflow_retries = 0
	_stream_error_retries = 0
	_intent_nudges = 0
	_truncated_call_retries = 0
	_self_check_nudges = 0
	_modified_files.clear()
	_verified_after_edit = false
	_recent_call_sigs.clear()
	_last_step_prompt_tokens = 0
	_pending_continue_user_note = ""
	_messages.clear()
	_traces.clear()
	_pending_narrative = ""
	_pending_calls.clear()
	_user_text = ""
	_hallucination_nudges = 0
	_step_cards_emitted = 0
	_user_bubble_committed = false
	_cur_step_thinking = ""
	_cur_step_stats.clear()
	_cur_step_traces_start = 0
	_cur_step_user_text = ""
	_cur_step_user_ts = ""
	_cur_step_user_atts.clear()
	_cur_step_collapsed_title = ""
	_cur_step_collapsed_body = ""
	_cur_step_sender_device = ""
	_cur_step_is_system = false
	_reasoning_loop_retries = 0
	_active_running_trace.clear()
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

func _resolve_user_approval(approved: bool) -> void:
	if _waiting_user_approval:
		_waiting_user_approval = false
		_user_approval_resolved.emit(approved)

func _check_git_tool_approval_async(norm_tool: String, args_dict: Dictionary) -> Dictionary:
	if git_manager == null or project_manager == null:
		return {"needs": false}
	var proj_dir: String = project_manager.active_project_dir

	# 1) Жёсткая проверка границ репозитория и смены адреса remote (ВСЕГДА требует кнопки подтверждения, независимо от настроек)
	var live_origin: String = ""
	if host != null and norm_tool in ["git_push", "git_pull", "git_sync", "git_init_or_sync_remote", "github_create_repo", "github_set_repo_visibility", "github_rename_repo", "github_actions_status", "github_actions_wait", "github_actions_logs", "ci_fetch_artifact_images"]:
		live_origin = await git_manager.get_live_origin_url_async(host.get_tree(), proj_dir)
	var boundary: Dictionary = git_manager.check_repo_boundary(proj_dir, norm_tool, args_dict, live_origin)
	if bool(boundary.get("blocked", false)):
		return {
			"needs": true,
			"is_repo_boundary": true,
			"severity": str(boundary.get("severity", "danger")),
			"title": str(boundary.get("title", "🛑 Защита границ репозитория")),
			"details": str(boundary.get("details", "")),
			"allow_label": str(boundary.get("allow_label", "⚠️ Подтвердить и выполнить")),
			"decline_label": str(boundary.get("decline_label", "🛑 Заблокировать"))
		}

	# 2) Ограниченные действия при отключённом allow_push
	if not git_manager.allow_push and norm_tool in ["git_push", "github_create_repo", "github_set_repo_visibility"]:
		var det_s: String = ""
		if norm_tool == "git_push":
			var rem_s: String = str(args_dict.get("remote", "origin")).strip_edges()
			var ref_s: String = str(args_dict.get("ref", args_dict.get("branch", ""))).strip_edges()
			det_s = "Агент хочет выполнить git push (%s%s). Опция «Разрешить push» сейчас выключена в настройках." % [rem_s, (" " + ref_s) if not ref_s.is_empty() else ""]
		elif norm_tool == "github_create_repo":
			var nm_s: String = str(args_dict.get("name", args_dict.get("repo", ""))).strip_edges()
			var priv_s: String = "приватный" if bool(args_dict.get("private", true)) else "публичный"
			det_s = "Агент хочет создать %s репозиторий «%s». Опция «Разрешить push и создание репо» сейчас выключена." % [priv_s, nm_s]
		else:
			var vis_s: String = str(args_dict.get("visibility", "private" if bool(args_dict.get("private", true)) else "public"))
			det_s = "Агент хочет изменить видимость репозитория на «%s». Опция «Разрешить push» сейчас выключена." % vis_s
		return {
			"needs": true,
			"title": "🔒 Разрешить действие Git / хостинга?",
			"details": det_s
		}

	# 3) Разрушительный сброс локальных коммитов в git_repair_state (force_discard_local=true)
	if norm_tool == "git_repair_state" and bool(args_dict.get("force_discard_local", false)):
		var br_s: String = str(args_dict.get("branch", "main")).strip_edges()
		return {
			"needs": true,
			"severity": "danger",
			"title": "⚠️ Подтвердить сброс локальной ветки до origin?",
			"details": "Агент запросил git_repair_state с force_discard_local=true для ветки «%s». Неотправленные локальные коммиты будут удалены (reset --hard origin/%s)." % [br_s, br_s],
			"allow_label": "⚠️ Да, сбросить к origin",
			"decline_label": "✕ Отклонить (сохранить коммиты)"
		}

	# 4) Локальные команды при отключённом allow_local_commands
	if not git_manager.allow_local_commands and norm_tool == "project_run_command":
		var cmd_s: String = str(args_dict.get("command", args_dict.get("cmd", ""))).strip_edges()
		if cmd_s.length() > 240:
			cmd_s = cmd_s.substr(0, 240) + "..."
		return {
			"needs": true,
			"title": "🔒 Разрешить запуск локальной команды?",
			"details": "Команда в папке проекта: %s\nОпция локальных команд сейчас выключена в настройках." % cmd_s
		}

	return {"needs": false}

func _request_user_approval_async(req_info: Dictionary) -> bool:
	if host == null or not host.has_method("show_agent_approval_prompt"):
		return false
	_waiting_user_approval = true
	var wait_st: String = "🔒 Ожидаю подтверждения пользователя..."
	if ui.has("live_status_label"):
		ui["live_status_label"].text = wait_st
	if host.has_method("set_live_stream_status"):
		host.call("set_live_stream_status", wait_st)
	host.call("show_agent_approval_prompt", req_info, func(ok_v: bool): _resolve_user_approval(ok_v))
	var approved: bool = await _user_approval_resolved
	_waiting_user_approval = false
	return approved and not _canceled_by_user

func retry_after_reasoning_loop(partial_narrative: String = "", partial_thinking: String = "", stats_data: Dictionary = {}) -> bool:
	if not _active or _canceled_by_user or api == null or host == null:
		return false
	_reasoning_loop_retries += 1
	var p_th: String = partial_thinking.strip_edges()
	if p_th != "":
		_thinking = (_thinking + "\n\n" + p_th).strip_edges()
		_cur_step_thinking = (_cur_step_thinking + "\n\n" + p_th).strip_edges()
	if not stats_data.is_empty():
		_cur_step_stats = stats_data.duplicate(true)
		var lc: int = int(stats_data.get("content_tokens", 0))
		var lt: int = int(stats_data.get("thinking_tokens", 0))
		var ltot: int = int(stats_data.get("total_tokens", lc + lt))
		_acc_steps += 1
		_acc_content_tokens += lc
		_acc_thinking_tokens += lt
		_acc_total_tokens += ltot
		_acc_content_time += float(stats_data.get("content_time", 0.0))
		_acc_thinking_time += float(stats_data.get("thinking_time", 0.0))
		_acc_total_time += float(stats_data.get("total_time", stats_data.get("content_time", 0.0)))
		if story != null:
			story.chat_tokens += ltot
	var loop_prompt: String = "[REASONING_LOOP_DETECTED] Твои внутренние размышления зациклились (повторяющиеся слова/короткие фразы вроде «Ладно», «Хорошо», «Пишу», «Финал», «OK») и были остановлены. Полностью останови самосомнения: не пиши пустые междометия, сформулируй ОДНО конкретное действие и сразу либо вызови инструмент <mcp_call>, либо выдай готовый ответ пользователю."
	_messages.append({
		"role": "user",
		"content": loop_prompt
	})
	var lp_st: String = "🔄 Размышления зациклились — перезапускаю шаг кратко (%d/2)..." % _reasoning_loop_retries
	if ui.has("live_status_label"):
		ui["live_status_label"].text = lp_st
	_commit_flawed_attempt_and_queue_system_trigger(
		partial_narrative.strip_edges(),
		"🔄 Зацикливание размышлений (%d/2)" % _reasoning_loop_retries,
		"Перезапуск: зацикливание размышлений (%d/2)" % _reasoning_loop_retries,
		loop_prompt,
		lp_st
	)
	_compact_agent_messages_if_needed()
	api.send_chat(_messages, host.get_tree(), false)
	return true

func can_auto_retry_stream_error(err_msg: String) -> bool:
	if not _active or _canceled_by_user or _stream_error_retries >= 2:
		return false
	if api == null or host == null or host.get_tree() == null:
		return false
	var low: String = err_msg.to_lower()
	for fatal_m in ["http 400", "http 401", "http 403", "http 404", "freeusagelimiterror", "free_limit", "modelnotfounderror", "exceed_context_size", "reasoning_effort", "неверный api", "unauthorized", "forbidden", "invalid_api_key"]:
		if fatal_m in low:
			return false
	for trans_m in ["сервер закрыл поток", "пустой поток", "сбой соединения", "ошибка запроса", "таймаут", "соединение с сервером прервано", "ошибка подключения", "переподключ", "http 429", "http 500", "http 502", "http 503", "http 504", "timed out", "connection", "stream", "reset"]:
		if trans_m in low:
			return true
	return false

func retry_after_stream_error(err_msg: String, partial_narrative: String = "", partial_thinking: String = "") -> void:
	if not can_auto_retry_stream_error(err_msg):
		return
	_stream_error_retries += 1
	var attempt_n: int = _stream_error_retries
	var p_th_se: String = partial_thinking.strip_edges()
	if p_th_se != "" and _cur_step_thinking == "":
		_cur_step_thinking = p_th_se
	var wait_s: float = 2.0 if ("http 429" in err_msg.to_lower()) else (0.9 * float(attempt_n))
	var st_msg: String = "🔄 Сбой потока — автоматически повторяю запрос (%d/2)..." % attempt_n
	if ui.has("live_status_label") and ui["live_status_label"] != null:
		ui["live_status_label"].text = st_msg
	var p_nar_se: String = partial_narrative.strip_edges()
	var err_quote_se: String = "> ❌ " + err_msg.strip_edges().replace("\n", "\n> ")
	var combined_err_se: String = (p_nar_se + "\n\n" + err_quote_se) if p_nar_se != "" else err_quote_se
	_commit_flawed_attempt_and_queue_system_trigger(
		combined_err_se,
		"⚠️ Сбой потока — автоповтор (%d/2)" % attempt_n,
		"Автоповтор после сбоя потока (%d/2)" % attempt_n,
		"Повтор того же запроса в модель после сбоя:\n" + err_msg.strip_edges(),
		st_msg
	)
	var tr: SceneTree = host.get_tree()
	if tr != null:
		await tr.create_timer(wait_s).timeout
	if not _active or _canceled_by_user or api == null or host == null:
		return
	_compact_agent_messages_if_needed()
	api.send_chat(_messages, host.get_tree(), false)

func on_stream_error() -> void:
	clear_paused_state()
	if host != null and host.has_method("clear_live_stream"):
		host.call("clear_live_stream")

func _on_continue_pressed() -> void:
	if not _paused:
		return
	if ui.has("input_text_edit") and ui["input_text_edit"] != null:
		var extra_in: String = str(ui["input_text_edit"].text).strip_edges()
		if extra_in != "":
			_pending_continue_user_note = extra_in
			ui["input_text_edit"].text = ""
			if host != null and host.has_method("_on_input_text_changed"):
				host.call("_on_input_text_changed")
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
	if _waiting_user_approval:
		if host != null and host.has_method("hide_agent_approval_prompt"):
			host.call("hide_agent_approval_prompt")
		_resolve_user_approval(false)
	return export_interrupted_snapshot()

func set_banner_visible_for_mode(mode: String) -> void:
	if _banner != null:
		_banner.visible = (_paused and mode == "chat")

func clear_result_buffer() -> void:
	if result_processor != null:
		result_processor.clear()

func start_chat(user_text: String, user_ts: String, no_context: bool = false, use_temp_context: bool = false, user_attachments: Array = [], sender_device: String = "") -> void:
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
	_hallucination_nudges = 0
	_step_cards_emitted = 0
	_user_bubble_committed = false
	_cur_step_thinking = ""
	_cur_step_stats.clear()
	_cur_step_traces_start = 0
	_cur_step_user_text = user_text
	_cur_step_user_ts = user_ts
	_cur_step_user_atts = user_attachments.duplicate(true)
	_cur_step_collapsed_title = ""
	_cur_step_collapsed_body = ""
	_cur_step_sender_device = sender_device.strip_edges()
	_cur_step_is_system = false
	_reasoning_loop_retries = 0
	if host != null and host.has_method("consume_pending_user_collapsed_meta"):
		var cm_v: Variant = host.call("consume_pending_user_collapsed_meta")
		if cm_v is Dictionary:
			var cm: Dictionary = cm_v as Dictionary
			_cur_step_collapsed_title = str(cm.get("title", ""))
			_cur_step_collapsed_body = str(cm.get("body", ""))
	_messages.clear()
	if _banner != null:
		_banner.visible = false

	var is_keyless_pollinations: bool = api != null and ("pollinations.ai" in api.base_url.to_lower()) and (api.auth_token.strip_edges() == "" or api.auth_token.strip_edges().to_lower() == "public")
	var is_chat_mode: bool = true
	var tool_prompts: Array[String] = []
	if is_keyless_pollinations:
		if web_search_manager != null and web_search_manager.enabled:
			tool_prompts.append("Веб-поиск: <mcp_call>{\"serverId\":\"builtin_web_search\",\"tool\":\"web_search\",\"arguments\":{\"query\":\"...\"}}</mcp_call> или <mcp_call>{\"serverId\":\"builtin_web_search\",\"tool\":\"web_fetch\",\"arguments\":{\"url\":\"https://...\"}}</mcp_call>.")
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

	_overflow_retries = 0
	_stream_error_retries = 0
	_intent_nudges = 0
	_truncated_call_retries = 0
	_self_check_nudges = 0
	_modified_files.clear()
	_verified_after_edit = false
	_recent_call_sigs.clear()
	_last_step_prompt_tokens = 0
	_pending_continue_user_note = ""
	_compact_agent_messages_if_needed()
	var start_status: String = "🤖 Думаю (инструменты активны)..."
	ui["live_status_label"].text = start_status
	if host != null and host.has_method("begin_live_stream"):
		host.call("begin_live_stream", user_text, start_status, "chat", _user_attachments, _cur_step_sender_device)
	api.send_chat(_messages, host.get_tree(), false)

static func _now_hms() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	return "%02d:%02d:%02d" % [int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))]

func _sync_live_traces(active_call: Dictionary = {}) -> void:
	var now_s: String = _now_hms()
	for ti in range(_traces.size()):
		var tv: Variant = _traces[ti]
		if tv is Dictionary:
			var td: Dictionary = tv as Dictionary
			if str(td.get("called_at", "")).strip_edges() == "":
				td["called_at"] = now_s
	if host == null or not host.has_method("update_live_stream_traces"):
		return
	var combined: Array = []
	for ti in range(_cur_step_traces_start, _traces.size()):
		combined.append(_traces[ti])
	if not active_call.is_empty():
		var ac_copy: Dictionary = active_call.duplicate(true)
		if str(ac_copy.get("called_at", "")).strip_edges() == "":
			ac_copy["called_at"] = now_s
		_active_running_trace = ac_copy.duplicate(true)
		combined.append(ac_copy)
	else:
		_active_running_trace.clear()
	host.call("update_live_stream_traces", combined)
	if active_call.is_empty() and host.has_method("save_live_recovery_checkpoint"):
		host.call("save_live_recovery_checkpoint", true)

func _commit_agent_step_card(step_commentary: String, step_issue_label: String = "", allow_asst_in_ctx: bool = true) -> void:
	if story == null:
		return
	var step_traces: Array = []
	for ti in range(_cur_step_traces_start, _traces.size()):
		var tv: Variant = _traces[ti]
		if tv is Dictionary:
			var td: Dictionary = tv as Dictionary
			if str(td.get("kind", "")) == "note":
				continue
			if str(td.get("called_at", "")).strip_edges() == "":
				td["called_at"] = _now_hms()
			step_traces.append(td.duplicate(true))
	var show_user: bool = (_cur_step_user_text.strip_edges() != "") or (not _cur_step_user_atts.is_empty())
	var saved_u_atts: Array = FileAttachmentManager.strip_heavy_fields_for_history(_cur_step_user_atts) if show_user else []
	var step_p_tok: int = int(_cur_step_stats.get("prompt_tokens", 0))
	var u_stats: Dictionary = {}
	if show_user:
		var tot_in: int = step_p_tok if step_p_tok > 0 else (_est_prev_ctx_tokens + _est_user_msg_tokens)
		var msg_in: int = mini(tot_in, _est_user_msg_tokens if _step_cards_emitted == 0 else ApiClient.estimate_tokens(_cur_step_user_text))
		var prev_in: int = maxi(0, tot_in - msg_in)
		u_stats = {"prompt_tokens": tot_in, "prev_context_tokens": prev_in, "message_tokens": msg_in}
	var st_dict: Dictionary = _cur_step_stats.duplicate(true)
	st_dict["agent_step_index"] = (_step + 1) if step_issue_label != "" else _step
	var clean_comm: String = step_commentary.strip_edges()
	var u_is_sys: bool = show_user and _cur_step_is_system
	var u_ctx_on: bool = show_user and (not u_is_sys) and (not _no_context) and (not _use_temp_context)
	var u_tmp_on: bool = show_user and (not u_is_sys) and _use_temp_context
	var a_ctx_on: bool = allow_asst_in_ctx and (clean_comm != "") and (step_issue_label == "") and (not _no_context) and (not _use_temp_context)
	var a_tmp_on: bool = allow_asst_in_ctx and (clean_comm != "") and (step_issue_label == "") and _use_temp_context
	var step_entry: Dictionary = {
		"action": _cur_step_user_text if show_user else "",
		"attachments": saved_u_atts,
		"user_timestamp": _cur_step_user_ts if show_user else "",
		"user_stats": u_stats,
		"narrative": clean_comm,
		"timestamp": _on_format_now.call(),
		"thinking": _cur_step_thinking,
		"thinking_expanded": false,
		"stats": st_dict,
		"model": api.model_name if api != null else "",
		"address": api.base_url if api != null else "",
		"mcp_calls": step_traces,
		"is_agent_step_card": true,
		"user_in_context": u_ctx_on,
		"assistant_in_context": a_ctx_on,
		"user_temp_context": u_tmp_on,
		"assistant_temp_context": a_tmp_on
	}
	if step_issue_label != "":
		step_entry["step_issue_label"] = step_issue_label
	if u_is_sys:
		step_entry["is_system_trigger"] = true
	if show_user and _cur_step_sender_device != "" and not u_is_sys:
		step_entry["sender_device"] = _cur_step_sender_device
	if show_user and _cur_step_collapsed_title != "":
		step_entry["action_collapsed_title"] = _cur_step_collapsed_title
		step_entry["action_collapsed_body"] = _cur_step_collapsed_body
	story.chat_story_log.append(step_entry)
	_user_bubble_committed = true
	_step_cards_emitted += 1
	_cur_step_traces_start = _traces.size()
	_cur_step_thinking = ""
	_cur_step_stats.clear()
	_cur_step_user_text = ""
	_cur_step_user_ts = ""
	_cur_step_user_atts.clear()
	_cur_step_collapsed_title = ""
	_cur_step_collapsed_body = ""
	_cur_step_sender_device = ""
	_cur_step_is_system = false
	_active_running_trace.clear()

func _commit_flawed_attempt_and_queue_system_trigger(attempt_text: String, issue_label: String, sys_title: String, sys_prompt: String, next_status: String) -> void:
	_commit_agent_step_card(attempt_text, issue_label, false)
	_cur_step_user_text = sys_prompt
	_cur_step_user_ts = _on_format_now.call()
	_cur_step_user_atts.clear()
	_cur_step_sender_device = ""
	_cur_step_is_system = true
	_cur_step_collapsed_title = sys_title
	_cur_step_collapsed_body = sys_prompt
	if host != null and host.has_method("commit_agent_step_card_to_ui"):
		host.call("commit_agent_step_card_to_ui", next_status, sys_prompt, [], "", sys_title, sys_prompt, true)
	elif host != null and host.has_method("reset_live_stream_turn"):
		host.call("reset_live_stream_turn", next_status)
	elif host != null and host.has_method("set_live_stream_status"):
		host.call("set_live_stream_status", next_status)

func _execute_calls(narrative: String, calls: Array[Dictionary]) -> void:
	_step += 1
	_intent_nudges = 0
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
	if host != null and host.has_method("reset_live_stream_turn"):
		host.call("reset_live_stream_turn", "⏳ Выполняю инструменты...")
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

		if project_manager != null and project_manager.is_active and not GitGithubManager.is_git_github_tool(tool_name) and not WebSearchManager.is_web_call("", tool_name) and (srv_id.to_lower() == "project" or ProjectModeManager.is_project_tool(tool_name)):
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
			if host != null and host.get_tree() != null:
				await host.get_tree().process_frame
				if _canceled_by_user:
					_active_running_trace.clear()
					return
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
			var norm_p_tool: String = ProjectModeManager.normalize_project_tool_name(tool_name)
			if p_ok and norm_p_tool in ["project_write_file", "project_edit_file", "project_delete_file", "project_generate_icon"]:
				var mf_path: String = p_rel_path if p_rel_path != "" else p_target
				if mf_path != "" and not _modified_files.has(mf_path):
					_modified_files.append(mf_path)
				if norm_p_tool != "project_delete_file":
					_verified_after_edit = false
				if host != null and host.has_method("_refresh_project_tree_if_open"):
					host.call("_refresh_project_tree_if_open")
			elif p_ok and norm_p_tool == "project_read_file" and not _modified_files.is_empty():
				for mf in _modified_files:
					if p_target.ends_with(mf) or mf.ends_with(p_target):
						_verified_after_edit = true
						break
			var call_sig_p: String = "project|%s|%s" % [norm_p_tool, JSON.stringify(args_dict)]
			var rep_p: int = int(_recent_call_sigs.get(call_sig_p, 0)) + 1
			_recent_call_sigs[call_sig_p] = rep_p
			if p_res.has("image_paths") and p_res["image_paths"] is Array:
				for pip_var in p_res["image_paths"]:
					var pip_s: String = str(pip_var).strip_edges()
					if pip_s != "" and FileAccess.file_exists(pip_s) and not (pip_s in tool_image_paths):
						tool_image_paths.append(pip_s)
			var out_blk_p: String = str(p_fmt.get("agent_text", ""))
			if (p_err and rep_p >= 2) or rep_p >= 3:
				out_blk_p += "\n[LOOP_BREAKER] Ты повторяешь один и тот же вызов (%s) уже %d-й раз! СМЕНИ СТРАТЕГИЮ: проверь путь/содержимое файла через project_search_text или project_read_file с диапазоном строк, не повторяй идентичные аргументы." % [norm_p_tool, rep_p]
			results_blocks.append(out_blk_p)
			continue
		if git_manager != null and git_manager.enabled and project_manager != null and project_manager.is_active and (srv_id.to_lower() in ["git", "github", "git_github"] or GitGithubManager.is_git_github_tool(tool_name)):
			var norm_git_tool: String = GitGithubManager.normalize_git_tool_name(tool_name)
			var git_srv_label: String = "⚙️ Локальная команда" if norm_git_tool == "project_run_command" else "🔀 Git / GitHub"
			if project_manager != null and project_manager.is_plan_mode() and norm_git_tool in ["project_run_command", "git_commit", "git_push", "git_tag", "git_create_repo", "git_init", "git_checkout", "git_branch", "git_merge", "git_pull", "git_sync", "git_restore", "git_repair_state"]:
				var plan_blk_msg: String = "🛑 Режим Plan (только планирование): действие «%s» заблокировано. В режиме Plan разрешены только чтение и диагностика (git_status, git_diff, git_log, github_actions_status/logs). Представьте план пользователю; для выполнения переключитесь на /build или /auto." % norm_git_tool
				var plan_ts: String = str(_on_format_now.call()) if _on_format_now.is_valid() else ""
				_traces.append({
					"server_name": git_srv_label,
					"tool_name": norm_git_tool,
					"arguments": args_dict.duplicate(true),
					"output": plan_blk_msg,
					"is_error": true,
					"running": false,
					"elapsed_ms": 1,
					"expanded": false,
					"timestamp": plan_ts
				})
				_sync_live_traces()
				results_blocks.append("Результат [%s / %s] (PLAN_MODE_BLOCK):\n%s" % [git_srv_label, norm_git_tool, plan_blk_msg])
				had_errors = true
				continue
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
			if norm_git_tool in ["project_run_command", "github_actions_wait", "github_actions_logs", "git_push", "git_status", "git_diff"]:
				_verified_after_edit = true
			var g_t0: int = Time.get_ticks_msec()
			var git_status_cb: Callable = func(msg: String):
				if _canceled_by_user:
					return
				ui["live_status_label"].text = msg
				if host != null and host.has_method("set_live_stream_status"):
					host.call("set_live_stream_status", msg)
			var git_cancel_cb: Callable = func() -> bool:
				return _canceled_by_user
			var exec_git_args: Dictionary = args_dict.duplicate(true)
			exec_git_args.erase("_user_approved")
			var appr_req: Dictionary = await _check_git_tool_approval_async(norm_git_tool, args_dict)
			if _canceled_by_user:
				return
			if bool(appr_req.get("needs", false)):
				var appr_ok: bool = await _request_user_approval_async(appr_req)
				if _canceled_by_user:
					return
				var appr_ts: String = str(_on_format_now.call()) if _on_format_now.is_valid() else ""
				if appr_ok:
					_traces.append({
						"kind": "approval",
						"decision": "approved",
						"title": str(appr_req.get("title", "Подтверждение действия")),
						"details": str(appr_req.get("details", "")),
						"tool_name": norm_git_tool,
						"server_name": git_srv_label,
						"timestamp": appr_ts
					})
					_sync_live_traces()
					exec_git_args["_user_approved"] = true
					ui["live_status_label"].text = st_git
					if host != null and host.has_method("set_live_stream_status"):
						host.call("set_live_stream_status", st_git)
				else:
					var is_boundary_block: bool = bool(appr_req.get("is_repo_boundary", false))
					_traces.append({
						"kind": "approval",
						"decision": "blocked" if is_boundary_block else "declined",
						"title": str(appr_req.get("title", "Подтверждение действия")),
						"details": str(appr_req.get("details", "")),
						"tool_name": norm_git_tool,
						"server_name": git_srv_label,
						"timestamp": appr_ts
					})
					_sync_live_traces()
					if is_boundary_block:
						results_blocks.append("Результат [%s / %s] (REPO_BOUNDARY_DENIED):\n[REPO_BOUNDARY_DENIED] Пользователь ЗАБЛОКИРОВАЛ обращение к репозиторию с несоответствующим именем или смену адреса репозитория в «%s» (аргументы: %s). НЕ пытайся обойти блокировку, не меняй remote origin и не обращайся к другим репозиториям — работай строго в рамках привязанного репозитория текущего проекта." % [git_srv_label, norm_git_tool, norm_git_tool, JSON.stringify(args_dict)])
					else:
						results_blocks.append("Результат [%s / %s] (USER_DECLINED):\n[USER_DECLINED_ACTION] Пользователь отклонил автоматическое выполнение действия «%s» (аргументы: %s). НЕ пытайся обойти запрет и не вызывай этот инструмент повторно — подготовь чистый готовый скрипт или пошаговые команды для ОС %s, чтобы пользователь выполнил их сам." % [git_srv_label, norm_git_tool, norm_git_tool, JSON.stringify(args_dict), OS.get_name()])
					continue
			var g_res: Dictionary = await git_manager.execute_tool_async(host.get_tree(), project_manager.active_project_dir, norm_git_tool, exec_git_args, git_status_cb, git_cancel_cb)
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
			if g_ok and (norm_git_tool in ["git_branch", "git_pull", "git_sync", "git_restore", "git_repair_state", "project_run_command"]) and host != null and host.has_method("_refresh_project_tree_if_open"):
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
			var tn_w: String = tool_name.to_lower()
			var clean_t: String = "web_fetch" if (tn_w in ["web_fetch", "fetch_page", "fetch_url", "read_url", "http_get"] or (args_dict.has("url") and not args_dict.has("query") and not args_dict.has("q"))) else "web_search"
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
			img_hint = "\n\n🖼️ К этому сообщению прикреплено %d изображение(й) для визуальной проверки (проект / артефакты CI: %s). Визуально проанализируй их в контексте текущей задачи (композиция, читаемость, прозрачность/фон, баги вёрстки, шрифты, контраст) и при необходимости скорректируй код или ассеты." % [img_atts.size(), ", ".join(img_names)]
	# Фиксируем завершённый раунд инструментов отдельной карточкой в ленте (со своими токенами, временем и мыслями)
	_commit_agent_step_card(step_note)
	var queued_addon: String = ""
	var injected_u_text: String = ""
	var injected_u_atts: Array = []
	var injected_s_dev: String = ""
	if host != null and host.has_method("drain_queued_chat_requests_for_agent"):
		var q_v: Variant = host.call("drain_queued_chat_requests_for_agent")
		if q_v is Array and not (q_v as Array).is_empty():
			var q_parts: Array[String] = []
			var first_q_ts: String = ""
			for qi_v in (q_v as Array):
				if qi_v is Dictionary:
					var qi: Dictionary = qi_v as Dictionary
					var qt: String = str(qi.get("text", "")).strip_edges()
					if qt != "":
						q_parts.append(qt)
					if first_q_ts == "":
						first_q_ts = str(qi.get("timestamp", ""))
					if injected_s_dev == "":
						injected_s_dev = str(qi.get("sender_device", "")).strip_edges()
					var qa_v: Variant = qi.get("attachments", [])
					if qa_v is Array:
						for qa in (qa_v as Array):
							injected_u_atts.append(qa)
							img_atts.append(qa)
			if not q_parts.is_empty() or not injected_u_atts.is_empty():
				injected_u_text = "\n\n".join(q_parts)
				_cur_step_user_text = injected_u_text
				_cur_step_user_ts = first_q_ts if first_q_ts != "" else _on_format_now.call()
				_cur_step_user_atts = injected_u_atts.duplicate(true)
				_cur_step_sender_device = injected_s_dev
				_cur_step_is_system = false
				_cur_step_collapsed_title = ""
				_cur_step_collapsed_body = ""
				queued_addon = "\n\n[НОВОЕ СООБЩЕНИЕ ПОЛЬЗОВАТЕЛЯ ВО ВРЕМЯ ВЫПОЛНЕНИЯ ЗАДАЧИ]:\n" + (injected_u_text if injected_u_text != "" else "(пользователь прикрепил файлы)") + "\nОБЯЗАТЕЛЬНО учти это сообщение прямо сейчас в следующих шагах!"
				if _on_toast.is_valid():
					_on_toast.call("⚡ Учтено сообщений из очереди на лету: %d" % (q_v as Array).size())
	var user_note_addon: String = ""
	if _pending_continue_user_note != "":
		user_note_addon = "\n\n[УТОЧНЕНИЕ ОТ ПОЛЬЗОВАТЕЛЯ ПРИ ПРОДОЛЖЕНИИ]:\n" + _pending_continue_user_note
		_pending_continue_user_note = ""
	var next_u_msg: Dictionary = {
		"role": "user",
		"content": "[MCP_TOOL_RESULTS]\n" + "\n\n".join(results_blocks) + img_hint + queued_addon + user_note_addon + "\n\nИспользуй эти реальные данные." + err_hint + " Продолжай выполнять задачу автономно до полного завершения (вызывай следующие инструменты без остановки, пока все необходимые шаги не будут сделаны). Остановись и дай итоговый ответ в Markdown только когда задача полностью выполнена, требуются вводные от пользователя или возникла непреодолимая сложность."
	}
	if not img_atts.is_empty():
		next_u_msg["attachments"] = img_atts
	_messages.append(next_u_msg)
	var next_status: String = "🤖 Формирую ответ по данным инструментов (шаг %d)..." % (_step + 1)
	ui["live_status_label"].text = next_status
	if host != null and host.has_method("commit_agent_step_card_to_ui"):
		host.call("commit_agent_step_card_to_ui", next_status, injected_u_text, injected_u_atts, injected_s_dev)
	elif host != null and host.has_method("reset_live_stream_turn"):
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

func _compact_agent_messages_if_needed(force_target_tokens: int = 0) -> bool:
	if api == null or _messages.size() < 3:
		return false
	var ctx_lim: int = int(api.call("get_model_context_limit")) if api.has_method("get_model_context_limit") else 128000
	if ctx_lim <= 0:
		ctx_lim = 128000
	var reserve_tok: int = clampi(int(float(ctx_lim) * 0.14), 4096, 12288)
	var safe_ceiling: int = maxi(4096, ctx_lim - reserve_tok)
	var threshold: int = mini(safe_ceiling, int(float(ctx_lim) * 0.80))
	if force_target_tokens > 0:
		threshold = maxi(3072, mini(safe_ceiling, force_target_tokens))
	elif host != null and host.has_method("get_auto_compress_threshold_tokens"):
		var cfg_thr: int = int(host.call("get_auto_compress_threshold_tokens"))
		if cfg_thr > 0:
			threshold = mini(safe_ceiling, mini(threshold, cfg_thr))
	var start_est: int = maxi(ApiClient.estimate_messages_tokens(_messages), _last_step_prompt_tokens)
	if start_est < threshold:
		return false
	var compacted_any: bool = false
	var keep_tail_1: int = mini(4, maxi(1, _messages.size() - 1))
	var end_idx_1: int = maxi(1, _messages.size() - keep_tail_1)
	for i in range(1, end_idx_1):
		var m_var: Variant = _messages[i]
		if not (m_var is Dictionary):
			continue
		var m: Dictionary = m_var as Dictionary
		var c_str: String = str(m.get("content", ""))
		if m.has("attachments") and c_str.begins_with("[MCP_TOOL_RESULTS]"):
			m.erase("attachments")
			compacted_any = true
		if c_str.length() > 480:
			if c_str.begins_with("[MCP_TOOL_RESULTS]"):
				m["content"] = c_str.substr(0, 380) + "\n... [вывод инструмента сокращён для экономии контекста]"
			else:
				m["content"] = c_str.substr(0, 420) + "\n... [промежуточный шаг сжат системой]"
			compacted_any = true
	var cur_est: int = ApiClient.estimate_messages_tokens(_messages)
	if cur_est >= threshold and _messages.size() > 5:
		var keep_tail_2: int = mini(3, _messages.size() - 2)
		var cut_end: int = _messages.size() - keep_tail_2
		var digest_lines: Array[String] = []
		for i in range(1, cut_end):
			var mv2: Variant = _messages[i]
			if not (mv2 is Dictionary):
				continue
			var md2: Dictionary = mv2 as Dictionary
			var role2: String = str(md2.get("role", "user"))
			var txt2: String = str(md2.get("content", "")).strip_edges().replace("\n", " ")
			if txt2.length() > 180:
				txt2 = txt2.substr(0, 180) + "..."
			if txt2 != "":
				digest_lines.append("[%s] %s" % [role2, txt2])
		if digest_lines.size() > 14:
			var kept_d: Array[String] = []
			for di in range(4):
				kept_d.append(digest_lines[di])
			kept_d.append("... (пропущено %d промежуточных шагов) ..." % (digest_lines.size() - 12))
			for di in range(digest_lines.size() - 8, digest_lines.size()):
				kept_d.append(digest_lines[di])
			digest_lines = kept_d
		var new_msgs: Array = [_messages[0]]
		var anchor_parts: Array[String] = []
		if _user_text.strip_edges() != "":
			anchor_parts.append("[ИСХОДНАЯ ЦЕЛЬ ЗАДАЧИ]\n" + _user_text.strip_edges().substr(0, 600))
		if not _modified_files.is_empty():
			anchor_parts.append("[УЖЕ ИЗМЕНЁННЫЕ ФАЙЛЫ В ЭТОЙ ЗАДАЧЕ]\n- " + "\n- ".join(_modified_files))
		if not digest_lines.is_empty():
			anchor_parts.append("[СЖАТАЯ ИСТОРИЯ ПРЕДЫДУЩИХ ШАГОВ]\n" + "\n".join(digest_lines))
		if not anchor_parts.is_empty():
			new_msgs.append({"role": "system", "content": "\n\n".join(anchor_parts)})
		for ti in range(cut_end, _messages.size()):
			new_msgs.append(_messages[ti])
		_messages = new_msgs
		compacted_any = true
		cur_est = ApiClient.estimate_messages_tokens(_messages)
	if cur_est >= threshold:
		var target_tok: int = int(float(threshold) * 0.85)
		for i in range(_messages.size() - 1, 0, -1):
			if cur_est < target_tok:
				break
			var mv3: Variant = _messages[i]
			if not (mv3 is Dictionary):
				continue
			var md3: Dictionary = mv3 as Dictionary
			var c3: String = str(md3.get("content", ""))
			if md3.has("attachments") and i < _messages.size() - 1:
				md3.erase("attachments")
				compacted_any = true
			if c3.length() > 1600:
				var excess_tok: int = maxi(500, cur_est - target_tok)
				var trim_chars: int = excess_tok * 2
				var new_len: int = maxi(1000, c3.length() - trim_chars)
				if new_len < c3.length():
					var head_n: int = int(float(new_len) * 0.45)
					var tail_n: int = maxi(300, new_len - head_n)
					md3["content"] = c3.substr(0, head_n) + "\n... [середина сокращена для укладки в контекст модели] ...\n" + c3.substr(c3.length() - tail_n)
					compacted_any = true
					cur_est = ApiClient.estimate_messages_tokens(_messages)
	if compacted_any:
		_last_step_prompt_tokens = 0
		if _on_toast.is_valid():
			var after_est: int = ApiClient.estimate_messages_tokens(_messages)
			_on_toast.call("🗜️ Контекст агента автоматически уплотнён (%d → %d tok)" % [start_est, after_est])
	return compacted_any

func handle_context_overflow_retry(prompt_tokens: int, ctx_limit: int) -> bool:
	if not _active or _canceled_by_user or api == null or host == null:
		return false
	if _overflow_retries >= 3:
		return false
	_overflow_retries += 1
	var eff_ctx: int = ctx_limit if ctx_limit >= 2048 else (int(api.call("get_model_context_limit")) if api.has_method("get_model_context_limit") else 32768)
	var ratio: float = 0.66 if _overflow_retries == 1 else (0.48 if _overflow_retries == 2 else 0.34)
	var target_tok: int = maxi(3072, int(float(eff_ctx) * ratio))
	_compact_agent_messages_if_needed(target_tok)
	var st_ovf: String = "🗜️ Контекст (%d > %d) сжат — продолжаю (попытка %d/3)..." % [prompt_tokens, eff_ctx, _overflow_retries]
	if ui.has("live_status_label"):
		ui["live_status_label"].text = st_ovf
	if host.has_method("set_live_stream_status"):
		host.call("set_live_stream_status", st_ovf)
	if _on_toast.is_valid():
		_on_toast.call(st_ovf)
	api.send_chat(_messages, host.get_tree(), false)
	return true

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

func _has_actionable_tools() -> bool:
	if project_manager != null and project_manager.is_active:
		return true
	if git_manager != null and git_manager.enabled:
		return true
	if web_search_manager != null and web_search_manager.enabled:
		return true
	if mcp_manager != null and mcp_manager.has_active_tools():
		return true
	if custom_api_manager != null and custom_api_manager.has_active_apis():
		return true
	if slash_manager != null and slash_manager.has_agent_commands():
		return true
	return false

func _looks_like_unexecuted_intent(raw_text: String) -> bool:
	var txt: String = mcp_manager.strip_mcp_call_blocks(raw_text) if mcp_manager != null else raw_text
	if mcp_manager != null:
		txt = mcp_manager.strip_mcp_learn_blocks(txt)
	var re_det_tags: RegEx = RegEx.create_from_string("(?is)</?(?:details|summary)(?:\\s[^>]*)?>")
	txt = re_det_tags.sub(txt, " ", true)
	txt = txt.strip_edges()
	if txt.is_empty() or txt.length() > 2400:
		return false
	var lo_full: String = txt.to_lower()
	var ne_lines: Array[String] = []
	for raw_ln in txt.split("\n"):
		var tr_ln: String = raw_ln.strip_edges()
		if tr_ln != "":
			ne_lines.append(tr_ln)
	if ne_lines.is_empty():
		return false
	var strip_md_edges: Callable = func(s_in: String) -> String:
		var res: String = s_in.strip_edges()
		while res.length() > 0 and res.substr(0, 1) in ["*", "_", "`", ">", "-", " "]:
			res = res.substr(1).strip_edges()
		while res.length() > 0 and res.substr(res.length() - 1, 1) in ["*", "_", "`"]:
			res = res.substr(0, res.length() - 1).strip_edges()
		return res
	var last_line: String = str(strip_md_edges.call(ne_lines[ne_lines.size() - 1]))
	if last_line == "" or last_line.ends_with("?"):
		return false
	var last_dot: int = last_line.rfind(". ")
	var last_bang: int = last_line.rfind("! ")
	var sep_idx: int = maxi(last_dot, last_bang)
	var last_sent: String = str(strip_md_edges.call(last_line.substr(sep_idx + 2) if sep_idx != -1 else last_line))
	var last_line_lo: String = last_line.to_lower()
	var last_sent_lo: String = last_sent.to_lower()
	var cond_markers: Array[String] = ["если ", "при необходимости", "могу ", "вы можете", "можно ", "if needed", "if you want", "i can "]
	var is_conditional_tail: bool = false
	for cm in cond_markers:
		if last_sent_lo.contains(cm):
			is_conditional_tail = true
			break
	var done_markers: Array[String] = ["готово", "выполнено", "завершено", "сделано", "исправлено", "добавлено", "обновлено", "исправил", "добавил", "обновил", "done", "completed", "finished"]
	var check_done_target: String = lo_full if txt.length() <= 320 else last_sent_lo
	for dm in done_markers:
		if check_done_target.contains(dm):
			return false
	var intent_prefixes: Array[String] = [
		"вызываю", "читаю", "дочитываю", "смотрю", "просматриваю", "проверяю", "перепроверяю",
		"изучаю", "ищу", "открываю", "анализирую", "исследую", "сверяю", "выполняю",
		"запускаю", "правлю", "редактирую", "обновляю", "приступаю", "начинаю",
		"дополняю", "пишу", "создаю", "исправляю", "продолжаю",
		"calling ", "invoking ", "reading ", "checking ", "inspecting ", "searching ", "looking at", "opening ",
		"analyzing ", "running ", "updating ", "editing ", "fixing ", "writing ",
		"project_list_files", "project_read_file", "project_write_file", "project_edit_file", "project_search_text", "project_inspect_image", "web_search", "web_fetch"
	]
	var match_prefix: Callable = func(cand: String, ip: String) -> bool:
		if ip.ends_with(" "):
			return cand.begins_with(ip)
		return cand == ip or cand.begins_with(ip + " ") or cand.begins_with(ip + ".") or cand.begins_with(ip + ",") or cand.begins_with(ip + ":") or cand.begins_with(ip + "—") or cand.begins_with(ip + "-")
	var tail_safe: bool = (not is_conditional_tail) and (not last_sent_lo.contains("```")) and (not last_sent_lo.contains("?")) and last_sent.length() <= 220
	if tail_safe:
		for ip in intent_prefixes:
			if bool(match_prefix.call(last_sent_lo, ip)) or bool(match_prefix.call(last_line_lo, ip)):
				return true
		if last_line.ends_with(":") and last_line.length() <= 180:
			if txt.length() <= 220:
				return true
			for act_w in ["читаю", "вызываю", "провер", "посмотр", "изуч", "откро", "запущ", "инструмент", "reading", "checking", "calling", "inspect"]:
				if last_line_lo.contains(act_w):
					return true
	var intent_markers: Array[String] = [
		"вызываю инструмент", "для чтения кода", "читаю хвост", "прочитаю хвост", "продолжу чтение",
		"проверю", "посмотрю", "изучу", "открою", "прочитаю", "ознакомлюсь",
		"начну с", "сначала провер", "сначала посмотр", "сначала изуч", "сначала прочита",
		"сейчас провер", "сейчас посмотр", "сейчас изуч", "сейчас чита", "сейчас запущ", "сейчас откро", "сейчас ищ",
		"теперь провер", "теперь посмотр", "теперь изуч", "теперь чита", "далее чита", "далее провер",
		"давай провер", "давайте провер", "давайте посмотр", "перейду к", "приступлю к",
		"выполню проверку", "проанализирую текущ", "продолжаю чтен", "продолжаю провер",
		"calling tool", "invoking tool",
		"let me check", "let me inspect", "let me look", "let me read", "let me examine",
		"i will check", "i'll check", "i'll inspect", "i'll look", "i'll read", "i'll start by", "let's check", "first, let me",
		"i'm reading", "i'm checking", "i am reading", "i am checking", "now reading", "now checking"
	]
	if tail_safe:
		for im in intent_markers:
			if last_sent_lo.contains(im):
				return true
	if txt.length() <= 320 and not txt.contains("```") and not txt.contains("?") and not txt.contains("\n- ") and not txt.contains("\n* ") and not txt.contains("\n1."):
		for ip in intent_prefixes:
			if bool(match_prefix.call(lo_full, ip)):
				return true
		for im in intent_markers:
			if lo_full.contains(im) and not is_conditional_tail:
				return true
	return false

func _looks_like_hallucinated_work(raw_text: String) -> bool:
	var txt: String = mcp_manager.strip_mcp_call_blocks(raw_text) if mcp_manager != null else raw_text
	if mcp_manager != null:
		txt = mcp_manager.strip_mcp_learn_blocks(txt)
	txt = txt.strip_edges()
	if txt == "":
		return false
	if txt.contains("[MCP_TOOL_RESULTS]") or txt.contains("[TOOL_RESULT]") or txt.contains("\nПользователь:") or txt.contains("\nUser:"):
		return true
	if _step == 0 and _traces.is_empty() and project_manager != null and project_manager.is_active:
		var lo: String = txt.to_lower()
		var claim_markers: Array[String] = [
			"я прочитал файл", "прочитал файл", "изучил код проекта", "внёс изменения в",
			"внес изменения в", "обновил файл", "отредактировал файл", "создал файл",
			"исправил в файле", "сделал коммит", "запушил изменения", "отправил в github",
			"i have updated the file", "i edited the file", "i created the file", "i committed and pushed"
		]
		for cm in claim_markers:
			if lo.contains(cm):
				return true
	return false

func handle_turn(narrative: String, thinking: String, stats_data: Dictionary) -> void:
	if _canceled_by_user:
		return
	_overflow_retries = 0
	_stream_error_retries = 0
	var clean_step_th: String = thinking.strip_edges()
	if clean_step_th != "":
		_thinking = (_thinking + "\n\n" + clean_step_th).strip_edges()
		_cur_step_thinking = (_cur_step_thinking + "\n\n" + clean_step_th).strip_edges()
	_cur_step_stats = stats_data.duplicate(true)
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
	if step_p > 0:
		_last_step_prompt_tokens = step_p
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
			var tr_kind: String = str(tr_d.get("kind", ""))
			if tr_kind == "note":
				continue
			if tr_kind == "approval":
				var dec_s: String = str(tr_d.get("decision", "declined"))
				var d_ico: String = "✅" if dec_s == "approved" else ("🛑" if dec_s == "blocked" else "❌")
				summary_lines.append("%s Решение пользователя: %s (%s)" % [d_ico, str(tr_d.get("tool_name", "")), dec_s])
				continue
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

	# Авто-повтор при оборванном/повреждённом блоке вызова инструмента (<tool_call>/<mcp_call> без закрытия или нераспознанный блок)
	var has_unparsed_call: bool = (mcp_manager != null and (mcp_manager.has_unparsed_tool_call_block(narrative) if mcp_manager.has_method("has_unparsed_tool_call_block") else mcp_manager.has_truncated_tool_call(narrative)))
	if _truncated_call_retries < 2 and _has_actionable_tools() and has_unparsed_call:
		_truncated_call_retries += 1
		var partial_clean: String = mcp_manager.strip_mcp_call_blocks(narrative)
		partial_clean = mcp_manager.strip_mcp_learn_blocks(partial_clean).strip_edges()
		if partial_clean != "":
			_messages.append({"role": "assistant", "content": partial_clean})
		_messages.append({
			"role": "user",
			"content": "[TOOL_CALL_SYNTAX_ERROR] Твой последний вызов инструмента был оборван или имел некорректный синтаксис (битый JSON, смешанный XML <function=...>/<parameter=...> или лишние HTML-теги <details>). НЕ оборачивай вызов в <details>/<summary> и НЕ пиши XML-параметры — отправь СТРОГО валидный JSON внутри <mcp_call>{\"server\":\"...\",\"tool\":\"...\",\"arguments\":{...}}</mcp_call>. Если редактируешь большой файл, используй project_edit_file вместо перезаписи целиком."
		})
		var retry_st: String = "🔧 Вызов инструмента был повреждён/оборван — прошу модель повторить корректно (%d/2)..." % _truncated_call_retries
		ui["live_status_label"].text = retry_st
		_commit_flawed_attempt_and_queue_system_trigger(
			narrative.strip_edges(),
			"🔧 Повреждённый/оборванный вызов инструмента (%d/2)" % _truncated_call_retries,
			"Повреждённый вызов инструмента — автоисправление (%d/2)" % _truncated_call_retries,
			str(_messages[_messages.size() - 1].get("content", "")),
			retry_st
		)
		_compact_agent_messages_if_needed()
		api.send_chat(_messages, host.get_tree(), false)
		return

	# Авто-подталкивание при «холостом намерении» (модель пообещала проверить/вызвать инструменты, но не вывела <mcp_call>) или при остановке на одних размышлениях
	var is_think_only_stub: bool = narrative.strip_edges().begins_with("⚠️ Модель вернула только блок размышлений")
	if _intent_nudges < 3 and _has_actionable_tools() and (is_think_only_stub or _looks_like_unexecuted_intent(narrative)):
		_intent_nudges += 1
		var stub_txt: String = "" if is_think_only_stub else mcp_manager.strip_mcp_call_blocks(narrative)
		if stub_txt != "":
			stub_txt = mcp_manager.strip_mcp_learn_blocks(stub_txt).strip_edges()
			var re_st_det: RegEx = RegEx.create_from_string("(?is)</?(?:details|summary)(?:\\s[^>]*)?>")
			stub_txt = re_st_det.sub(stub_txt, " ", true).strip_edges()
			if stub_txt != "":
				_messages.append({"role": "assistant", "content": stub_txt})
		var continue_prompt: String = "[AGENT_CONTINUE] Ты завершил размышления без текстового ответа и без вызова инструмента. Сразу выведи <mcp_call>{\"server\":\"...\",\"tool\":\"...\",\"arguments\":{...}}</mcp_call> или дай полноценный итоговый ответ пользователю." if is_think_only_stub else ("[AGENT_CONTINUE] Ты описал намерение выполнить действие («%s»), но не вызвал ни одного инструмента. НЕ пиши текстовые заглушки вроде «Вызываю инструменты.» / «Читаю...» и НЕ оборачивай вызов в <details>. Сразу вызови нужный инструмент в блоке <mcp_call>{\"server\":\"...\",\"tool\":\"...\",\"arguments\":{...}}</mcp_call> и выполни задачу до конца. Если инструменты больше не требуются, дай полноценный итоговый ответ пользователю." % stub_txt.substr(0, 160))
		_messages.append({"role": "user", "content": continue_prompt})
		var nudge_st: String = "🤖 Модель описала намерение без вызова инструмента — автоматически продолжаю (%d/3)..." % _intent_nudges
		ui["live_status_label"].text = nudge_st
		var n_issue: String = ("💭 Только размышления без ответа (%d/3)" if is_think_only_stub else "⚠️ Намерение без вызова инструмента (%d/3)") % _intent_nudges
		var n_sys_t: String = ("Автопродолжение: только размышления (%d/3)" if is_think_only_stub else "Автопродолжение: намерение без инструмента (%d/3)") % _intent_nudges
		_commit_flawed_attempt_and_queue_system_trigger(
			narrative.strip_edges(),
			n_issue,
			n_sys_t,
			continue_prompt,
			nudge_st
		)
		_compact_agent_messages_if_needed()
		api.send_chat(_messages, host.get_tree(), false)
		return

	# Анти-галлюцинация: защита от самодиалога и выдуманных правок при 0 реальных вызовов инструментов
	if _hallucination_nudges < 2 and not (project_manager != null and project_manager.is_plan_mode()) and _has_actionable_tools() and _looks_like_hallucinated_work(narrative):
		_hallucination_nudges += 1
		_messages.append({
			"role": "user",
			"content": "[HALLUCINATION_GUARD] Стоп! Ты НЕ вызвал ни одного реального инструмента, но описал выполненные изменения или сымитировал диалог/вывод инструментов. Никогда не выдумывай результаты чтения/редактирования файлов и не пиши реплики за пользователя. Выполни реальное действие через <mcp_call>{\"server\":\"...\",\"tool\":\"...\",\"arguments\":{...}}</mcp_call> прямо сейчас."
		})
		var h_st: String = "🛡️ Обнаружен самодиалог/выдуманное действие — запрашиваю реальный вызов (%d/2)..." % _hallucination_nudges
		ui["live_status_label"].text = h_st
		_commit_flawed_attempt_and_queue_system_trigger(
			narrative.strip_edges(),
			"🛡️ Самодиалог / выдуманные действия (%d/2)" % _hallucination_nudges,
			"Стоп-триггер: самодиалог / выдумка (%d/2)" % _hallucination_nudges,
			str(_messages[_messages.size() - 1].get("content", "")),
			h_st
		)
		_compact_agent_messages_if_needed()
		api.send_chat(_messages, host.get_tree(), false)
		return

	# Авто-самопроверка после правок файлов в режиме проекта (1 раз на задачу)
	if _self_check_nudges < 1 and project_manager != null and project_manager.is_active and not project_manager.is_plan_mode() and not _modified_files.is_empty() and not _verified_after_edit and (_step_budget <= 0 or _step < _step_budget):
		_self_check_nudges += 1
		var sc_clean: String = mcp_manager.strip_mcp_call_blocks(narrative)
		sc_clean = mcp_manager.strip_mcp_learn_blocks(sc_clean).strip_edges()
		if sc_clean != "":
			_messages.append({"role": "assistant", "content": sc_clean})
		var files_list_s: String = ", ".join(_modified_files.slice(0, mini(8, _modified_files.size())))
		_messages.append({
			"role": "user",
			"content": "[SELF_CHECK_GUARD] Ты изменил файлы (%s), но ещё НЕ выполнил проверку после последней правки. Перед итоговым ответом убедись, что код корректный: проверь изменённые места/импорты/ссылки (или запусти проверку/git_diff/CI, если доступно), исправь найденные огрехи и только затем дай финальный ответ пользователю." % files_list_s
		})
		var sc_st: String = "🔎 Самопроверка изменённых файлов перед завершением..."
		ui["live_status_label"].text = sc_st
		_commit_flawed_attempt_and_queue_system_trigger(
			narrative.strip_edges(),
			"🔎 Ответ без проверки изменённых файлов",
			"Запрос самопроверки после правок",
			str(_messages[_messages.size() - 1].get("content", "")),
			sc_st
		)
		_compact_agent_messages_if_needed()
		api.send_chat(_messages, host.get_tree(), false)
		return

	# Итоговый ответ: обрабатываем mcp_learn (самообучение) и очищаем скрытые блоки
	var learn_notes: Array[Dictionary] = mcp_manager.extract_mcp_learn_notes(narrative)
	var clean_answer: String = mcp_manager.strip_mcp_call_blocks(narrative)
	clean_answer = mcp_manager.strip_mcp_learn_blocks(clean_answer)
	if clean_answer == "":
		if has_unparsed_call:
			clean_answer = "⚠️ Вызов инструмента моделью оказался оборван или нераспознан (нажмите «▶ Продолжить», чтобы модель повторила шаг):\n\n" + narrative.strip_edges()
		else:
			clean_answer = narrative.strip_edges()
	elif has_unparsed_call:
		clean_answer += "\n\n⚠️ В ответе содержался нераспознанный блок вызова инструмента (не выполнен)."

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
	var target_proj_dir: String = project_manager.active_project_dir if (project_manager != null and project_manager.is_active and not project_manager.is_plan_mode()) else ""
	var ctx_files: Array = FileAttachmentManager.collect_context_files_from_log(story.chat_story_log, _user_attachments) if (target_proj_dir == "" and story != null) else []
	var gen_res: Dictionary = FileAttachmentManager.extract_and_save_generated_files(clean_answer, target_proj_dir, ctx_files)
	var final_answer_txt: String = str(gen_res.get("cleaned_text", clean_answer))
	var gen_files_arr: Array = gen_res.get("files", []) if gen_res.get("files", []) is Array else []
	var final_show_user: bool = (not _user_bubble_committed) or (_cur_step_user_text.strip_edges() != "") or (not _cur_step_user_atts.is_empty())
	var final_u_text: String = _cur_step_user_text if _user_bubble_committed else _user_text
	var final_u_ts: String = _cur_step_user_ts if _user_bubble_committed else _user_timestamp
	var final_u_atts: Array = FileAttachmentManager.strip_heavy_fields_for_history(_cur_step_user_atts if _user_bubble_committed else _user_attachments) if final_show_user else []
	var rem_traces: Array = []
	for rti in range(_cur_step_traces_start, _traces.size()):
		var rtv: Variant = _traces[rti]
		if rtv is Dictionary and str((rtv as Dictionary).get("kind", "")) != "note":
			rem_traces.append((rtv as Dictionary).duplicate(true))
	var final_stats: Dictionary = _cur_step_stats.duplicate(true) if (_step_cards_emitted > 0 and not _cur_step_stats.is_empty()) else agg_stats
	if _step_cards_emitted > 0:
		final_stats["agent_step_index"] = _step + 1
	var final_thinking: String = _cur_step_thinking if _step_cards_emitted > 0 else _thinking
	var final_u_stats: Dictionary = {"prompt_tokens": total_in, "prev_context_tokens": prev_in, "message_tokens": msg_in} if final_show_user else {}
	var final_u_is_sys: bool = final_show_user and _cur_step_is_system
	var entry: Dictionary = {
		"action": final_u_text if final_show_user else "",
		"attachments": final_u_atts,
		"generated_files": gen_files_arr,
		"user_timestamp": final_u_ts if final_show_user else "",
		"user_stats": final_u_stats,
		"narrative": final_answer_txt,
		"timestamp": _on_format_now.call(),
		"thinking": final_thinking,
		"thinking_expanded": false,
		"stats": final_stats,
		"model": api.model_name,
		"address": api.base_url,
		"mcp_calls": rem_traces,
		"user_in_context": final_show_user and (not final_u_is_sys) and (not _no_context) and (not _use_temp_context),
		"assistant_in_context": (not _no_context) and (not _use_temp_context),
		"user_temp_context": final_show_user and (not final_u_is_sys) and _use_temp_context,
		"assistant_temp_context": _use_temp_context
	}
	if final_u_is_sys:
		entry["is_system_trigger"] = true
	if final_show_user and _cur_step_sender_device != "" and not final_u_is_sys:
		entry["sender_device"] = _cur_step_sender_device
	if final_show_user and _cur_step_collapsed_title != "":
		entry["action_collapsed_title"] = _cur_step_collapsed_title
		entry["action_collapsed_body"] = _cur_step_collapsed_body
	_cur_step_is_system = false
	var used_mcp_sound: bool = _traces.size() > 0
	var used_thinking_sound: bool = _thinking.strip_edges() != "" or _acc_thinking_tokens > 0
	story.chat_story_log.append(entry)
	if host != null and host.has_method("clear_live_recovery_checkpoint"):
		host.call("clear_live_recovery_checkpoint")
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

func peek_live_snapshot() -> Dictionary:
	if not _active and not _paused and _traces.is_empty() and _active_running_trace.is_empty() and _thinking.strip_edges() == "" and _pending_narrative.strip_edges() == "":
		return {}
	var cur_tr: Array = []
	for pti in range(_cur_step_traces_start, _traces.size()):
		cur_tr.append(_traces[pti].duplicate(true))
	if not _active_running_trace.is_empty():
		cur_tr.append(_active_running_trace.duplicate(true))
	return {
		"user_text": _cur_step_user_text if _user_bubble_committed else _user_text,
		"user_timestamp": _cur_step_user_ts if _user_bubble_committed else _user_timestamp,
		"sender_device": _cur_step_sender_device,
		"user_is_system": _cur_step_is_system,
		"user_system_title": _cur_step_collapsed_title,
		"step_cards_emitted": _step_cards_emitted,
		"attachments": FileAttachmentManager.strip_heavy_fields_for_history(_cur_step_user_atts if _user_bubble_committed else _user_attachments),
		"traces": cur_tr,
		"mcp_calls": _traces.duplicate(true),
		"thinking": _cur_step_thinking if _step_cards_emitted > 0 else _thinking,
		"partial_narrative": _pending_narrative,
		"no_context": _no_context,
		"temp_context": _use_temp_context,
		"acc_content_tokens": _acc_content_tokens,
		"acc_thinking_tokens": _acc_thinking_tokens,
		"acc_total_tokens": _acc_total_tokens,
		"acc_content_time": _acc_content_time,
		"acc_thinking_time": _acc_thinking_time,
		"acc_total_time": _acc_total_time,
		"acc_steps": maxi(1, _acc_steps)
	}

func export_interrupted_snapshot() -> Dictionary:
	if not _active and not _paused and _traces.is_empty() and _thinking.strip_edges() == "" and _pending_narrative.strip_edges() == "":
		return {}
	var rem_tr: Array = []
	for rti in range(_cur_step_traces_start, _traces.size()):
		rem_tr.append(_traces[rti])
	var snap_u_text: String = _cur_step_user_text if _user_bubble_committed else _user_text
	var snap_u_ts: String = _cur_step_user_ts if _user_bubble_committed else _user_timestamp
	var snap_u_atts: Array = FileAttachmentManager.strip_heavy_fields_for_history(_cur_step_user_atts if _user_bubble_committed else _user_attachments)
	var snap_th: String = _cur_step_thinking if _step_cards_emitted > 0 else _thinking
	var snap: Dictionary = {
		"user_text": snap_u_text,
		"user_timestamp": snap_u_ts,
		"attachments": snap_u_atts,
		"user_bubble_committed": _user_bubble_committed,
		"user_is_system": _cur_step_is_system,
		"action_collapsed_title": _cur_step_collapsed_title,
		"action_collapsed_body": _cur_step_collapsed_body,
		"traces": rem_tr.duplicate(true),
		"mcp_calls": rem_tr.duplicate(true),
		"thinking": snap_th,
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

extends Control

var api: ApiClient
var quest: QuestEngine
var prison_demo: PrisonDemoQuest = PrisonDemoQuest.new()
var story: StoryController
var settings_drawer: SettingsDrawer
var session_manager: SessionManager
var choice_manager: ChoiceButtonManager
var layout: LayoutController
var vendor_manager: VendorManager
var vendors_modal: VendorsModal
var model_switcher: ModelSwitcherPopup
var mcp_manager: McpManager
var mcp_modal: McpModal
var custom_api_manager: CustomApiManager
var web_search_manager: WebSearchManager
var sound_manager: SoundManager
var slash_manager: SlashCommandManager
var slash_popup: SlashCommandPopup
var slash_modal: SlashCommandsModal
var remote_manager: RemoteHostManager = null
var remote_modal: RemoteConnectModal = null
var _remote_client_banner: PanelContainer = null
var _remote_client_banner_lbl: Label = null
var _remote_local_backup: Dictionary = {}
var _remote_last_log_sig: String = ""
var _remote_last_approval_sig: String = ""
var _remote_last_live_text: String = ""
var _remote_last_live_status: String = ""
var _remote_last_live_thinking: String = ""
var _remote_last_live_traces_sig: String = ""
var _remote_last_live_user_text: String = ""
var _remote_optimistic_user_text: String = ""
var _remote_last_smartbar_sig: String = ""
var _remote_last_live_step_idx: int = -1
var _remote_client_follow_bottom: bool = true
var _remote_expanded_think_keys: Dictionary = {}
var _remote_queue_items: Array = []
var _remote_last_queue_sig: String = ""
var _remote_cached_tree_rev: String = ""
var _remote_cached_tree_dir: String = ""
var _remote_cached_tree_rev_ms: int = 0
var _dbg_last_scroll_log_ms: int = 0
var _remote_project_active: bool = false
var _remote_project_name: String = ""
var _remote_last_tree_rev: String = ""
var _remote_tree_pending_items: Dictionary = {}
var _remote_img_cache_paths: Array[String] = []
var _pending_sender_device: String = ""
var _live_status_text: String = ""
var _live_elapsed_sec: float = 0.0
var _live_output_tokens: int = 0
var _live_thinking_text: String = ""
var _approval_active_info: Dictionary = {}
var _pending_post_agent_action: String = ""
var _pending_post_project_dir: String = ""
var _user_preferred_fast_mode: bool = true
const MODEL_EFFORT_PREFS_PATH: String = "user://model_reasoning_efforts.json"
const LIVE_RECOVERY_CHECKPOINT_PATH: String = "user://live_recovery_checkpoint.json"
var _live_checkpoint_last_ms: int = 0
var _last_crash_recovered: bool = false
var _model_effort_prefs: Dictionary = {}
var _reasoning_effort_backdrop: Control = null
var _reasoning_effort_popup: PanelContainer = null

var scroll_assist: ScrollAssist
var find_bar: FindInPageBar
var mcp_agent: McpAgentController

var ui: Dictionary = {}
var sandbox_manager: SandboxManager
var is_generating: bool = false
var is_bg_expanding: bool = false
var active_pending_task: Dictionary = {}
var _has_virtual_keyboard: bool = false
var _last_kb_height: int = 0
var _kb_probe_until_ms: int = 0
var _startup_overlay: ColorRect = null
var _startup_title_lbl: Label = null
var _startup_status_lbl: Label = null
var _startup_box: VBoxContainer = null
var _pending_sandbox_restore_for_game: bool = false
var _ctx_stats_frame: int = -1
var _ctx_stats_log_size: int = -1
var _ctx_stats_cache: Dictionary = {}
var _cached_temp_on: int = -1
var _cached_temp_chars: int = -1
var _cached_temp_tokens: int = 0
var _current_genre: String = "scifi"

var _pending_update_info: Dictionary = {}
var _is_update_downloading: bool = false
var _inline_update_dismissed: bool = false
var _inline_update_tag: String = ""
var _update_status_text: String = ""
var _pending_user_timestamp: String = ""
var _syncing_feed_vbar: bool = false
var _resize_timer: Timer = null
var _autosave_timer: Timer = null
var _cutout_fade_dark_cache: int = -1
var _bottom_fade_dark_cache: int = -1
var _last_root_bot_margin: int = 0
var _kb_locked_bottom_y: float = -1.0
var _kb_anim_lock_until_ms: int = 0
var _kb_applying_scroll: bool = false
var _last_bot_reserve_h: float = 0.0
var _last_screen_idx: int = -1
var _last_screen_dpi: int = -1
var _screen_check_accum: float = 0.0
var _last_win_size: Vector2i = Vector2i.ZERO
var _pending_resize_force: bool = false
var _is_applying_resize: bool = false
var _narrative_rebuild_pending: bool = false
var _cutout_clock_accum: float = 0.0
var no_context_mode: bool = false
var temp_context_mode: bool = false
var _pending_plain_chat: Dictionary = {}
var _mode_scroll_from_bottom: Dictionary = {}
var _mode_rendered_count: Dictionary = {}
var _mode_initialized: bool = false
var _startup_settle_done: bool = false
var _scene_fade_gen: int = 0
var _is_compressing_context: bool = false
var _live_stream_text: String = ""
var _live_stream_clean_text: String = ""
var _live_stream_shown_len: int = 0
var _live_stream_reveal_accum: float = 0.0
var _live_stream_status: String = ""
var _live_stream_dirty: bool = false
var _live_stream_last_render_ms: int = 0
var _live_thinking_pending: String = ""
var _live_thinking_flush_ms: int = 0
var _live_status_accent_cache: int = -1
var _resize_cooldown_until_ms: int = 0
const SINGLE_INSTANCE_PORT: int = 49873
const INSTANCE_LOCK_FILE: String = "user://instance_lock.json"
const INSTANCE_WAKEUP_FILE: String = "user://instance_wakeup.sig"
const TRAY_STATE_IDLE: int = 0
const TRAY_STATE_GENERATING: int = 1
const TRAY_STATE_UNREAD_READY: int = 2
const TRAY_STATE_ERROR: int = 3
var _instance_udp: UDPServer = null
var _instance_bound_port: int = SINGLE_INSTANCE_PORT
var _instance_heartbeat_accum: float = 0.0
var request_queue: Array = []
var _queue_seq: int = 0
var _active_gen_mode: String = ""
var _active_gen_kind: String = ""
var _active_gen_action: String = ""
var _stop_holding: bool = false
var _stop_hold_elapsed: float = 0.0
var _stop_hold_triggered: bool = false
var _clear_queue_on_cancel: bool = false
var _pending_user_collapsed_meta: Dictionary = {}
var _think_loop_buf: String = ""
var _think_loop_last_check_len: int = 0
var _think_loop_aborted: bool = false
var _think_loop_retries: int = 0
var _interrupt_promote_id: String = ""
var _suppress_story_entry_signal: bool = false
const STOP_HOLD_CLEAR_QUEUE_SEC: float = 3.0
var _tray_indicator: StatusIndicator = null
var _tray_menu: PopupMenu = null
var _tray_textures: Dictionary = {}
var _last_tray_state: int = -1
var _is_hidden_in_tray: bool = false
var _tray_saved_win_mode: int = Window.MODE_WINDOWED
var _is_quitting_app: bool = false
var _app_has_focus: bool = true
var _tray_has_error: bool = false
var _tray_has_unread_response: bool = false
var _tray_unread_mode: String = ""
var _user_scrolled_up_during_gen: bool = false
var _bg_archive_thread: Thread = null
var _bg_archive_loading: bool = false
var _bg_archive_for_project: bool = false
var _bg_archive_gen: int = 0
var _last_scroll_autosave_ms: int = 0
var status_controls_popup: StatusControlsPopup = null
var image_viewer_modal: ImageViewerModal = null
var patch_notes_view: PatchNotesView = null
var system_log_view: SystemLogView = null
var pending_attachments: Array = []
var _file_picker_dialog: FileDialog = null
var project_manager: ProjectModeManager = null
var preview_server: PreviewServer = null
var git_manager: GitGithubManager = null
var _last_auto_compress_log_size: int = -1
var project_picker_modal: ProjectPickerModal = null
var _regular_chat_backup: Dictionary = {}
var _project_banner: PanelContainer = null
var _project_banner_blur: ColorRect = null
var _project_banner_chrome: PanelContainer = null
var _project_banner_icon: TextureRect = null
var _project_banner_title_btn: Button = null
var _project_banner_badge: Label = null
var _project_banner_demo_btn: Button = null
var _project_banner_agents_btn: Button = null
var _project_banner_switch_btn: Button = null
var _project_banner_exit_btn: Button = null
var _approval_banner: PanelContainer = null
var _approval_title_lbl: Label = null
var _approval_details_lbl: Label = null
var _approval_allow_btn: Button = null
var _approval_decline_btn: Button = null
var _approval_callback: Callable = Callable()
var _approval_severity: String = "warn"
var _project_tree_wrap: PanelContainer = null
var _project_tree_pin_btn: Button = null
var _project_tree: Tree = null
var _project_tree_menu: PopupMenu = null
var _project_tree_expanded: bool = false
var _project_tree_pinned: bool = false
var _suppress_next_spacer_snap: bool = false
var _project_tree_menu_item: Dictionary = {}

func _log_step(msg: String) -> void:
	var logger: Node = get_node_or_null("/root/AppLogger")
	if logger != null and logger.has_method("info"):
		logger.call("info", msg)

func _format_now_timestamp() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system(false)
	return "%02d.%02d.%04d %02d:%02d" % [
		int(dt.get("day", 1)),
		int(dt.get("month", 1)),
		int(dt.get("year", 2026)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0))
	]

func _stamp_latest_log_entry(user_ts: String = "") -> void:
	var log_arr: Array = story.get_active_log()
	if log_arr.is_empty():
		return
	var last_var: Variant = log_arr[log_arr.size() - 1]
	if last_var is Dictionary:
		var last_d: Dictionary = last_var
		if str(last_d.get("timestamp", "")).strip_edges() == "":
			last_d["timestamp"] = _format_now_timestamp()
		if user_ts != "" and str(last_d.get("user_timestamp", "")).strip_edges() == "":
			last_d["user_timestamp"] = user_ts
		if api != null:
			if str(last_d.get("model", "")).strip_edges() == "":
				last_d["model"] = api.model_name
			if str(last_d.get("address", "")).strip_edges() == "":
				last_d["address"] = api.base_url

func _compute_startup_font_mult() -> float:
	var win: Window = get_window()
	var win_scale: float = win.content_scale_factor if win != null else 1.0
	if win_scale < 0.25:
		win_scale = 1.0
	var scr: int = DisplayServer.window_get_current_screen()
	var scr_sz: Vector2i = DisplayServer.screen_get_size(scr)
	var dpi: float = float(DisplayServer.screen_get_dpi(scr))
	var os_scale: float = DisplayServer.screen_get_scale(scr)
	var is_touch_os: bool = OS.has_feature("android") or OS.has_feature("ios") or OS.get_name() == "Android" or OS.get_name() == "iOS"
	var target_density: float = 1.0
	if is_touch_os:
		var short_side: float = float(mini(scr_sz.x, scr_sz.y)) if (scr_sz.x > 0 and scr_sz.y > 0) else 1080.0
		var width_mult: float = clampf(short_side / 400.0, 1.25, 3.8)
		var dpi_mult: float = clampf(dpi / 160.0, 1.25, 3.8) if dpi > 80.0 else width_mult
		target_density = lerpf(width_mult, dpi_mult, 0.35)
	else:
		var dpi_mult_d: float = clampf(dpi / 96.0, 1.0, 2.5) if dpi > 60.0 else 1.0
		target_density = maxf(os_scale if os_scale >= 1.0 else 1.0, dpi_mult_d)
	return clampf(target_density / win_scale, 1.0, 3.8)

func _update_startup_overlay_scale() -> void:
	if _startup_overlay == null or not is_instance_valid(_startup_overlay):
		return
	var mult: float = _compute_startup_font_mult()
	var title_sz: int = clampi(int(roundf(34.0 * mult)), 28, 128)
	var status_sz: int = clampi(int(roundf(23.0 * mult)), 19, 86)
	var sep_px: int = clampi(int(roundf(16.0 * mult)), 12, 56)
	if _startup_box != null and is_instance_valid(_startup_box):
		_startup_box.add_theme_constant_override("separation", sep_px)
		var p_node: Node = _startup_box.get_parent()
		if p_node is MarginContainer:
			var pad_x: int = clampi(int(roundf(28.0 * mult)), 24, 120)
			(p_node as MarginContainer).add_theme_constant_override("margin_left", pad_x)
			(p_node as MarginContainer).add_theme_constant_override("margin_right", pad_x)
	if _startup_title_lbl != null and is_instance_valid(_startup_title_lbl):
		_startup_title_lbl.add_theme_font_size_override("font_size", title_sz)
	if _startup_status_lbl != null and is_instance_valid(_startup_status_lbl):
		_startup_status_lbl.add_theme_font_size_override("font_size", status_sz)

func _build_startup_overlay() -> void:
	if _startup_overlay != null and is_instance_valid(_startup_overlay):
		return
	_startup_overlay = ColorRect.new()
	_startup_overlay.color = Color("#12161f")
	_startup_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_startup_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_startup_overlay.z_index = 4096
	add_child(_startup_overlay)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_startup_overlay.add_child(margin)
	_startup_box = VBoxContainer.new()
	_startup_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_startup_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_startup_box.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(_startup_box)
	_startup_title_lbl = Label.new()
	_startup_title_lbl.text = "⚡ mwar's AI Playground"
	_startup_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_startup_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_startup_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_startup_title_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	_startup_box.add_child(_startup_title_lbl)
	_startup_status_lbl = Label.new()
	_startup_status_lbl.text = "Запуск и подготовка интерфейса..."
	_startup_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_startup_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_startup_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_startup_status_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	_startup_box.add_child(_startup_status_lbl)
	_update_startup_overlay_scale()

func _set_startup_progress(status_text: String) -> void:
	if _startup_status_lbl != null and is_instance_valid(_startup_status_lbl):
		_startup_status_lbl.text = status_text

func _hide_startup_overlay() -> void:
	if _startup_overlay == null or not is_instance_valid(_startup_overlay):
		return
	var ov: ColorRect = _startup_overlay
	_startup_overlay = null
	_startup_title_lbl = null
	_startup_status_lbl = null
	_startup_box = null
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ov, "modulate:a", 0.0, 0.16)
	tw.tween_callback(ov.queue_free)

func _ready() -> void:
	_log_step("Main._ready: старт инициализации")
	get_tree().set_auto_accept_quit(false)
	get_tree().set_quit_on_go_back(false)
	if _check_and_notify_existing_instance():
		return
	_has_virtual_keyboard = DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) or OS.has_feature("android") or OS.has_feature("ios")
	if OS.has_feature("android") or OS.has_feature("ios"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	get_window().snap_2d_transforms_to_pixel = true
	get_window().snap_2d_vertices_to_pixel = false
	_cleanup_windows_dpi_compat_layer()
	_build_startup_overlay()
	call_deferred("_finish_startup_async")

func _finish_startup_async() -> void:
	var tree: SceneTree = get_tree()
	if tree != null:
		await tree.process_frame
	_set_startup_progress("Инициализация модулей и темы...")
	api = ApiClient.new()
	quest = QuestEngine.new()
	story = StoryController.new(quest, api)
	vendor_manager = VendorManager.new()
	mcp_manager = McpManager.new()
	custom_api_manager = CustomApiManager.new()
	web_search_manager = WebSearchManager.new()
	_apply_window_icon()
	ThemeManager.load_prefs()
	theme = CommonStyle.create_base_theme()
	if tree != null:
		await tree.process_frame
	_set_startup_progress("Построение сцены...")

	ui = UIBuilder.build(self)
	_log_step("Main._ready: UIBuilder.build завершён")
	layout = LayoutController.new(self, ui)
	ui["welcome_scroll"].resized.connect(layout.update_setting_input_height)

	# Инициализация песочницы мини-игр
	sandbox_manager = SandboxManager.new()
	add_child(sandbox_manager)
	sandbox_manager.setup(self, ui, api)
	sandbox_manager.sandbox_closed.connect(func():
		layout.apply_mode_visibility(story.current_mode, is_generating, quest.is_game_active, false)
		_trigger_auto_save()
	)
	sandbox_manager.state_changed.connect(_on_sandbox_state_changed)

	choice_manager = ChoiceButtonManager.new(
		ui["choices_container"], quest, story,
		handle_choice,
		_on_save_quest_clicked,
		_on_clear_mode_pressed
	)

	session_manager = SessionManager.new(self)
	session_manager.quest_blueprint_loaded.connect(_on_quest_blueprint_loaded)
	session_manager.session_loaded.connect(_on_session_data_loaded)
	session_manager.sandbox_game_loaded.connect(_on_sandbox_game_loaded)
	session_manager.toast_requested.connect(show_toast)

	_resize_timer = Timer.new()
	_resize_timer.one_shot = true
	_resize_timer.wait_time = 0.04 if (OS.has_feature("android") or OS.has_feature("ios")) else 0.12
	_resize_timer.timeout.connect(_apply_debounced_resize)
	add_child(_resize_timer)

	_autosave_timer = Timer.new()
	_autosave_timer.one_shot = true
	_autosave_timer.wait_time = 0.65
	_autosave_timer.timeout.connect(_flush_auto_save)
	add_child(_autosave_timer)

	var _w_dpi: Window = get_window()
	if _w_dpi != null and _w_dpi.has_signal("dpi_changed"):
		_w_dpi.connect("dpi_changed", func():
			if not _is_applying_resize:
				_schedule_viewport_resize(true)
		)

	sound_manager = SoundManager.new()
	add_child(sound_manager)
	if OS.has_feature("android") and sound_manager.android_notifications_enabled and sound_manager.mode != SoundManager.MODE_OFF:
		sound_manager.request_android_notification_permission()

	slash_manager = SlashCommandManager.new()
	add_child(slash_manager)
	slash_manager.shell_command_started.connect(func(cmd_name: String, in_term: bool):
		if not in_term:
			show_toast("⏳ Выполнение /%s..." % cmd_name)
	)
	slash_manager.shell_command_finished.connect(_on_shell_command_finished)
	slash_manager.commands_changed.connect(func():
		if settings_drawer != null:
			if settings_drawer.is_open:
				settings_drawer.build_ui()
			else:
				settings_drawer.mark_dirty()
	)

	settings_drawer = SettingsDrawer.new()
	add_child(settings_drawer)
	settings_drawer.setup(api, vendor_manager, sound_manager, slash_manager)
	_load_model_effort_prefs()
	_user_preferred_fast_mode = api.fast_mode
	if api.has_signal("model_reasoning_capability_updated"):
		api.model_reasoning_capability_updated.connect(_on_model_reasoning_capability_updated)
	if api.has_signal("reasoning_efforts_discovered"):
		api.reasoning_efforts_discovered.connect(_on_api_reasoning_efforts_discovered)
	if api.has_signal("context_overflow_detected"):
		api.context_overflow_detected.connect(_on_api_context_overflow)
	settings_drawer.set_mcp_managers(mcp_manager, custom_api_manager)
	web_search_manager.enabled = settings_drawer.web_search_enabled
	settings_drawer.open_vendors_requested.connect(_on_open_vendors_pressed)
	settings_drawer.open_mcp_requested.connect(_on_open_mcp_pressed)
	settings_drawer.open_slash_commands_requested.connect(_on_open_slash_commands_pressed)
	if settings_drawer.has_signal("open_patch_notes_requested"):
		settings_drawer.open_patch_notes_requested.connect(_on_open_patch_notes_pressed)
	if settings_drawer.has_signal("open_system_log_requested"):
		settings_drawer.open_system_log_requested.connect(_on_open_system_log_pressed)
	settings_drawer.ui_scale_changed.connect(_on_ui_scale_changed)
	settings_drawer.bg_pattern_changed.connect(_on_bg_pattern_changed)
	if settings_drawer.has_signal("theme_mode_changed"):
		settings_drawer.theme_mode_changed.connect(_on_theme_mode_selected)
	if settings_drawer.has_signal("fast_mode_toggled"):
		settings_drawer.fast_mode_toggled.connect(_on_fast_mode_toggled)
	if settings_drawer.has_signal("web_search_toggled"):
		settings_drawer.web_search_toggled.connect(_on_web_search_toggled)
	if settings_drawer.has_signal("top_inset_changed"):
		settings_drawer.top_inset_changed.connect(_on_top_inset_changed)
	if settings_drawer.has_signal("input_min_lines_changed"):
		settings_drawer.input_min_lines_changed.connect(_on_input_min_lines_changed)
	if settings_drawer.has_signal("install_update_requested"):
		settings_drawer.install_update_requested.connect(_on_update_now_pressed)
	if settings_drawer.has_signal("open_last_sandbox_requested"):
		settings_drawer.open_last_sandbox_requested.connect(_on_open_last_sandbox_requested)
	if settings_drawer.has_signal("compress_context_requested"):
		settings_drawer.compress_context_requested.connect(_on_compress_context_requested)
	if settings_drawer.has_signal("code_font_size_changed"):
		settings_drawer.code_font_size_changed.connect(_on_code_font_size_changed)
	if settings_drawer.has_signal("code_word_wrap_changed"):
		settings_drawer.code_word_wrap_changed.connect(_on_code_word_wrap_changed)
	if settings_drawer.has_signal("project_contexts_dir_changed"):
		settings_drawer.project_contexts_dir_changed.connect(_on_project_contexts_dir_changed)
	if settings_drawer.has_signal("html_preview_mode_changed"):
		settings_drawer.html_preview_mode_changed.connect(_on_html_preview_mode_changed)
	if settings_drawer.has_signal("agent_max_steps_changed"):
		settings_drawer.agent_max_steps_changed.connect(_on_agent_max_steps_changed)

	vendors_modal = VendorsModal.new()
	add_child(vendors_modal)
	vendors_modal.setup(vendor_manager)
	vendors_modal.vendor_applied.connect(_on_vendor_applied)
	if vendors_modal.has_signal("models_refreshed"):
		vendors_modal.models_refreshed.connect(_on_vendor_models_refreshed)
	vendors_modal.vendors_changed.connect(func():
		var cur_v: Dictionary = vendor_manager.get_vendor_by_id(vendor_manager.active_vendor_id)
		if cur_v.is_empty():
			cur_v = vendor_manager.find_vendor_by_url(api.base_url)
		if not cur_v.is_empty():
			var nv_url: String = str(cur_v.get("base_url", "")).strip_edges()
			if nv_url != "":
				api.base_url = nv_url
			api.provider = str(cur_v.get("protocol", "auto"))
			api.auth_token = str(cur_v.get("auth_token", ""))
			api.request_timeout_sec = float(int(cur_v.get("timeout_sec", VendorManager.default_timeout_for_url(api.base_url))))
			settings_drawer.save_settings()
		if settings_drawer.is_open:
			settings_drawer.build_ui()
		else:
			settings_drawer.mark_dirty()
		if model_switcher != null and model_switcher.is_open:
			model_switcher.refresh_list()
		update_smartbar_ui()
	)

	mcp_modal = McpModal.new()
	add_child(mcp_modal)
	mcp_modal.setup(mcp_manager, custom_api_manager, web_search_manager)
	mcp_modal.mcp_changed.connect(func(): update_smartbar_ui())

	slash_modal = SlashCommandsModal.new()
	add_child(slash_modal)
	slash_modal.setup(slash_manager)
	slash_modal.run_command_requested.connect(_execute_slash_command_by_name)

	slash_popup = SlashCommandPopup.new()
	add_child(slash_popup)
	slash_popup.setup(slash_manager)
	slash_popup.command_selected.connect(_on_slash_popup_selected)
	scroll_assist = ScrollAssist.new()
	add_child(scroll_assist)
	scroll_assist.setup(self, ui)

	find_bar = FindInPageBar.new()
	add_child(find_bar)
	find_bar.setup(self, ui, func(): return sandbox_manager)
	_setup_find_in_page_button()

	mcp_agent = McpAgentController.new()
	add_child(mcp_agent)
	mcp_agent.setup(
		self, ui, api, story, mcp_manager, custom_api_manager, web_search_manager,
		append_latest_narrative_entry, show_toast, set_ui_locked, _trigger_auto_save, _format_now_timestamp, _stamp_latest_log_entry
	)
	mcp_agent.set_slash_manager(slash_manager)
	project_manager = ProjectModeManager.new()
	preview_server = PreviewServer.new()
	add_child(preview_server)
	git_manager = GitGithubManager.new()
	project_manager.set_git_manager(git_manager)
	mcp_agent.set_project_manager(project_manager)
	mcp_agent.set_git_manager(git_manager)
	if settings_drawer != null:
		if mcp_agent.has_method("set_max_steps_limit"):
			mcp_agent.set_max_steps_limit(settings_drawer.agent_max_steps)
		if settings_drawer.has_method("set_project_manager"):
			settings_drawer.set_project_manager(project_manager)
		if settings_drawer.has_method("set_git_manager"):
			settings_drawer.set_git_manager(git_manager)
		if settings_drawer.has_method("set_web_search_manager"):
			settings_drawer.set_web_search_manager(web_search_manager)

	model_switcher = ModelSwitcherPopup.new()
	add_child(model_switcher)
	model_switcher.setup(vendor_manager, api)
	model_switcher.model_selected.connect(_on_vendor_applied)
	model_switcher.favorites_changed.connect(func(): update_smartbar_ui())
	model_switcher.open_vendors_requested.connect(_on_open_vendors_pressed)
	if model_switcher.has_signal("vendor_models_refreshed"):
		model_switcher.vendor_models_refreshed.connect(_on_vendor_models_refreshed)
	if model_switcher.has_signal("remote_refresh_vendor_requested"):
		model_switcher.remote_refresh_vendor_requested.connect(func(vid: String):
			if remote_manager != null and remote_manager.client_active:
				remote_manager.client_send_action("refresh_vendor_models", {"vendor_id": vid})
				show_toast("🔄 Запрошено обновление моделей на хосте...")
		)
	if model_switcher.has_signal("remote_favorite_toggled"):
		model_switcher.remote_favorite_toggled.connect(func(vid: String, m_name: String):
			if remote_manager != null and remote_manager.client_active:
				remote_manager.client_send_action("toggle_favorite_model", {"vendor_id": vid, "model_name": m_name})
		)
	settings_drawer.settings_changed.connect(update_smartbar_ui)
	settings_drawer.clear_requested.connect(_on_clear_mode_pressed)
	settings_drawer.models_loaded.connect(_on_models_loaded)
	settings_drawer.export_session_requested.connect(func(): session_manager.export_session(story.current_mode, story.get_active_log(), quest, api))
	settings_drawer.import_session_requested.connect(session_manager.open_session_picker)

	remote_manager = RemoteHostManager.new()
	remote_manager.on_build_host_snapshot = Callable(self, "_build_remote_host_snapshot")
	remote_manager.on_execute_host_action = Callable(self, "_execute_remote_host_action")
	remote_manager.on_build_project_tree = Callable(self, "_build_remote_project_tree_listing")
	remote_manager.on_read_project_image = Callable(self, "_read_remote_project_image_b64")
	remote_manager.remote_project_tree_received.connect(_on_remote_project_tree_received)
	remote_manager.remote_project_image_received.connect(_on_remote_project_image_received)
	remote_manager.client_connected.connect(_on_remote_client_connected)
	remote_manager.client_disconnected.connect(_on_remote_client_disconnected)
	remote_manager.client_state_received.connect(_on_remote_client_state_received)
	remote_manager.toast_requested.connect(show_toast)
	add_child(remote_manager)

	remote_modal = RemoteConnectModal.new()
	add_child(remote_modal)
	remote_modal.setup(remote_manager)
	if settings_drawer != null:
		if settings_drawer.has_method("set_remote_manager"):
			settings_drawer.set_remote_manager(remote_manager)
		if settings_drawer.has_signal("open_remote_modal_requested"):
			settings_drawer.open_remote_modal_requested.connect(_on_open_remote_modal_pressed)
	_setup_remote_client_banner()

	_bind_events()
	status_controls_popup = StatusControlsPopup.new()
	add_child(status_controls_popup)
	status_controls_popup.toggle_fast_mode.connect(_on_fast_mode_toggled)
	status_controls_popup.toggle_web_search.connect(_on_web_search_toggled)
	status_controls_popup.toggle_no_context.connect(_on_no_context_toggled)
	status_controls_popup.toggle_temp_context.connect(_on_temp_context_toggled)
	status_controls_popup.bulk_main_context.connect(_on_bulk_main_context_pressed)
	status_controls_popup.bulk_temp_context.connect(_on_bulk_temp_context_pressed)
	status_controls_popup.compress_context.connect(_on_compress_context_requested)
	status_controls_popup.open_find_in_page.connect(open_find_in_page)
	status_controls_popup.attach_file_requested.connect(_on_attach_file_pressed)
	status_controls_popup.clear_clipboard_cache_requested.connect(_on_clear_clipboard_cache_requested)
	status_controls_popup.toggle_project_mode.connect(_on_toggle_project_mode_pressed)
	status_controls_popup.select_project_requested.connect(_on_open_project_picker_pressed)
	status_controls_popup.merge_project_agents_requested.connect(func(): _handle_project_agents_slash_command("merge"))
	status_controls_popup.set_project_agent_mode.connect(_set_project_agent_mode)
	status_controls_popup.toggle_mcp_global.connect(_on_toggle_mcp_global)
	status_controls_popup.toggle_mcp_server.connect(_on_toggle_mcp_server)
	status_controls_popup.export_session_requested.connect(func(): session_manager.export_session(story.current_mode, story.get_active_log(), quest, api))
	status_controls_popup.import_session_requested.connect(session_manager.open_session_picker)
	status_controls_popup.clear_session_requested.connect(_on_clear_mode_pressed)
	status_controls_popup.open_last_sandbox_requested.connect(_on_open_last_sandbox_requested)
	status_controls_popup.closed.connect(_sync_status_drawer_chevron)
	project_picker_modal = ProjectPickerModal.new()
	add_child(project_picker_modal)
	project_picker_modal.setup(project_manager)
	project_picker_modal.project_selected.connect(_enter_project_mode)
	project_picker_modal.exit_project_requested.connect(_exit_project_mode)
	_setup_project_banner()
	_setup_approval_banner()
	image_viewer_modal = ImageViewerModal.new()
	add_child(image_viewer_modal)
	image_viewer_modal.open_external_requested.connect(_on_open_attachment_path_external)
	patch_notes_view = PatchNotesView.new()
	add_child(patch_notes_view)
	system_log_view = SystemLogView.new()
	add_child(system_log_view)
	NarrativeManager.set_attachment_callbacks(Callable(self, "_on_open_attachment_path"), Callable(self, "_on_open_attachment_folder"))
	NarrativeManager.set_action_callbacks(Callable(self, "resume_interrupted_entry"), Callable(self, "_on_apply_generated_file_pressed"))
	if get_window() != null and get_window().has_signal("files_dropped"):
		get_window().files_dropped.connect(_on_window_files_dropped)
	_apply_model_reasoning_mode(false)
	if api.has_signal("model_context_limit_updated"):
		api.model_context_limit_updated.connect(func(_lim: int): update_smartbar_ui())
	if api.has_method("fetch_active_model_context_limit"):
		api.fetch_active_model_context_limit(get_tree())
	if not (OS.has_feature("android") or OS.has_feature("ios")):
		get_tree().create_timer(0.25).timeout.connect(_apply_window_icon)
	if ui.has("live_status_label"):
		ui["live_status_label"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ui["live_status_label"].clip_text = false
		ui["live_status_label"].max_lines_visible = 3
		ui["live_status_label"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_ensure_inline_update_row()
	_bind_updater()
	_apply_theme_to_ui()
	_update_mcp_status_dot()

	var initial_mode: String = "chat"
	var pending_to_resume: Dictionary = {}
	var restore_sandbox_on_start: bool = false
	if tree != null:
		await tree.process_frame
	_set_startup_progress("Восстановление сессии и истории...")

	if session_manager.has_auto_save():
		var saved_data: Dictionary = session_manager.load_auto_save_fast()
		_restore_session_state(saved_data, true)
		if bool(saved_data.get("_is_tail_only", false)):
			_start_bg_history_archive_load(str(saved_data.get("_full_archive_path", "")), int(saved_data.get("tail_offset", 0)), false)
		initial_mode = str(saved_data.get("mode", "chat"))
		if saved_data.has("ui_state") and saved_data["ui_state"] is Dictionary:
			restore_sandbox_on_start = bool((saved_data["ui_state"] as Dictionary).get("sandbox_active", false))
		if saved_data.has("pending_generation") and saved_data["pending_generation"] is Dictionary:
			pending_to_resume = saved_data["pending_generation"].duplicate()

	# Сначала применяем точные размеры вьюпорта/шрифтов/спейсеров, и ТОЛЬКО ПОТОМ рендерим сцену и выставляем сохранённый скролл
	_apply_viewport_resize_now(true)
	_pending_sandbox_restore_for_game = false
	if restore_sandbox_on_start and sandbox_manager != null and sandbox_manager.has_last_state():
		if initial_mode == "game":
			set_mode("game")
			if sandbox_manager.restore_last_state():
				layout.apply_mode_visibility("game", is_generating, quest.is_game_active, true)
				_sync_relief_background()
				update_smartbar_ui()
		else:
			_pending_sandbox_restore_for_game = true
			set_mode(initial_mode)
	else:
		set_mode(initial_mode)
	var recovered_crash: bool = false
	if initial_mode == "chat" and not restore_sandbox_on_start and project_manager != null:
		var restore_proj_dir: String = project_manager.get_restore_project_dir()
		if restore_proj_dir != "":
			_enter_project_mode(restore_proj_dir, true)
			recovered_crash = _last_crash_recovered
		else:
			recovered_crash = _recover_crash_checkpoint_if_any()
	elif initial_mode == "chat" and not restore_sandbox_on_start:
		recovered_crash = _recover_crash_checkpoint_if_any()
	if recovered_crash:
		pending_to_resume.clear()
	ui["_initial_snap_until_ms"] = Time.get_ticks_msec() + 650
	if ui.has("_feed_render_job") and ui["_feed_render_job"] is Dictionary:
		(ui["_feed_render_job"] as Dictionary)["ready_at_ms"] = Time.get_ticks_msec() + 450
	_hide_startup_overlay()
	get_tree().create_timer(0.75).timeout.connect(func(): _startup_settle_done = true)
	call_deferred("_refresh_free_vendors_models_async")
	call_deferred("_run_startup_slash_commands")
	call_deferred("_maybe_open_post_update_patch_notes")
	call_deferred("_maybe_restore_remote_session")
	_log_step("Main._ready: инициализация успешно завершена (mode=%s, sandbox=%s)" % [initial_mode, str(restore_sandbox_on_start)])

	if pending_to_resume.size() > 0:
		call_deferred("_resume_pending_generation", pending_to_resume)

func _bind_events() -> void:
	api.token_received.connect(_on_token_received)
	api.thinking_token_received.connect(_on_thinking_token_received)
	api.stream_status_changed.connect(_on_stream_status_changed)
	api.stream_finished.connect(_on_stream_finished)
	api.stream_canceled.connect(_on_stream_canceled)
	api.stream_error.connect(_on_stream_error)
	get_viewport().size_changed.connect(_schedule_viewport_resize.bind(false))
	if get_viewport().has_signal("gui_focus_changed"):
		get_viewport().gui_focus_changed.connect(_on_viewport_focus_changed)

	story.ui_update_requested.connect(func(): update_smartbar_ui(); rebuild_narrative(); _trigger_auto_save())
	story.story_entry_added.connect(func():
		if not _suppress_story_entry_signal:
			append_latest_narrative_entry()
		_trigger_auto_save()
	)
	story.choices_changed.connect(func(): refresh_choices(); _trigger_auto_save())

	story.bg_expansion_state_changed.connect(func(running: bool, msg: String, _tok: int, _elapsed: float):
		is_bg_expanding = running
		if running:
			ui["live_status_label"].text = msg
			_set_live_status_color(true)
		elif not is_generating:
			_refresh_idle_status()
			ui["live_thinking_toggle_btn"].visible = false
		_update_tray_indicator()
	)

	ui["mode_chat_btn"].pressed.connect(func(): set_mode("chat"))
	ui["mode_game_btn"].pressed.connect(func(): set_mode("game"))
	ui["smart_bar_button"].pressed.connect(func():
		if settings_drawer != null and settings_drawer.is_open:
			settings_drawer.close()
		if model_switcher != null:
			model_switcher.toggle_below(ui["smart_bar_panel"], ui["smart_bar_button"])
	)
	if ui.has("settings_btn"):
		ui["settings_btn"].pressed.connect(func():
			if model_switcher != null and model_switcher.is_open:
				model_switcher.close()
			settings_drawer.toggle_below(ui["smart_bar_panel"], ui["settings_btn"])
		)
	ui["start_gen_btn"].pressed.connect(_on_start_generate_campaign_pressed)
	ui["load_file_btn"].pressed.connect(func(): session_manager.open_quest_picker())
	if ui.has("demo_prison_btn"):
		ui["demo_prison_btn"].pressed.connect(_on_start_demo_prison_pressed)
	ui["copy_all_button"].pressed.connect(_on_copy_all_pressed)
	if ui.has("attach_file_btn"):
		ui["attach_file_btn"].pressed.connect(_on_attach_file_pressed)
	if ui.has("status_drawer_trigger"):
		ui["status_drawer_trigger"].pressed.connect(_on_status_drawer_trigger_pressed)
	if ui.has("fast_mode_btn"):
		ui["fast_mode_btn"].pressed.connect(_on_fast_mode_toggled)
	if ui.has("web_search_btn"):
		ui["web_search_btn"].pressed.connect(_on_web_search_toggled)
	if ui.has("no_context_btn"):
		ui["no_context_btn"].pressed.connect(_on_no_context_toggled)
	if ui.has("temp_context_btn"):
		ui["temp_context_btn"].pressed.connect(_on_temp_context_toggled)
	ui["send_button"].pressed.connect(_on_send_or_stop_pressed)
	ui["send_button"].button_down.connect(_on_send_or_stop_down)
	ui["send_button"].button_up.connect(_on_send_or_stop_up)

	ui["input_text_edit"].gui_input.connect(_on_input_gui_input)
	ui["input_text_edit"].text_changed.connect(_on_input_text_changed)
	ui["input_text_edit"].resized.connect(_on_input_text_changed)
	for sp_key in ["smart_bar_panel", "mobile_top_row", "bottom_dock_panel", "choices_scroll", "top_safe_spacer", "left_stage"]:
		if ui.has(sp_key) and ui[sp_key] is Control:
			(ui[sp_key] as Control).resized.connect(_sync_feed_spacers)
	if ui.has("choices_container") and ui["choices_container"] is Control:
		var cc_w: Control = ui["choices_container"] as Control
		cc_w.resized.connect(func():
			if layout != null:
				layout.update_choices_scroll_height()
			_sync_feed_spacers()
		)
		if cc_w is Container:
			(cc_w as Container).sort_children.connect(func():
				if layout != null:
					layout.update_choices_scroll_height()
				_sync_feed_spacers()
			)
	if ui.has("messages_scroll") and ui["messages_scroll"] is ScrollContainer and ui.has("feed_vscrollbar") and ui["feed_vscrollbar"] is VScrollBar:
		var m_sc_w: ScrollContainer = ui["messages_scroll"] as ScrollContainer
		var f_vb_w: VScrollBar = ui["feed_vscrollbar"] as VScrollBar
		if f_vb_w.get_parent() != null:
			f_vb_w.get_parent().move_child(f_vb_w, f_vb_w.get_parent().get_child_count() - 1)
		ui["_sync_feed_vbar_cb"] = Callable(self, "_sync_feed_vscrollbar_values")
		var nat_vb: VScrollBar = m_sc_w.get_v_scroll_bar()
		if nat_vb != null:
			nat_vb.value_changed.connect(func(new_v: float):
				var now_ms_v: int = Time.get_ticks_msec()
				var prev_sv: float = float(ui.get("_last_nat_scroll_v", new_v))
				ui["_last_nat_scroll_v"] = new_v
				if _startup_settle_done and m_sc_w.visible and now_ms_v - _dbg_last_scroll_log_ms >= 350:
					var jump_d: float = absf(new_v - prev_sv)
					var drop_top: bool = (prev_sv > 450.0 and new_v <= 24.0)
					if jump_d >= 350.0 or drop_top:
						_dbg_last_scroll_log_ms = now_ms_v
						var d_auto: bool = false
						if ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
							d_auto = bool((ui["_live_stream_state"] as Dictionary).get("auto_scroll", false))
						var d_max: int = int(roundf(NarrativeManager.get_max_scroll(m_sc_w)))
						var d_busy: bool = now_ms_v < int(ui.get("_user_scrolling_until_ms", 0))
						var d_prog: bool = now_ms_v < int(ui.get("_programmatic_scroll_until_ms", 0))
						var d_anc: bool = (ui.get("last_user_card", null) != null)
						var d_job: bool = ui.has("_feed_render_job")
						var d_rb: int = int(roundf(float(ui.get("_restore_scroll_from_bottom", 0.0))))
						_log_step("[SCROLL_JUMP] %d->%d max=%d gen=%s remote=%s auto=%s busy=%s prog=%s rest_b=%d job=%s anc=%s" % [int(roundf(prev_sv)), int(roundf(new_v)), d_max, str(is_generating), str(remote_manager != null and remote_manager.client_active), str(d_auto), str(d_busy), str(d_prog), d_rb, str(d_job), str(d_anc)])
				if not _syncing_feed_vbar and not _kb_applying_scroll and now_ms_v >= int(ui.get("_programmatic_scroll_until_ms", 0)) and not ui.has("_prepend_lock"):
					if new_v < prev_sv - 4.0:
						NarrativeManager.notify_user_scroll(ui, true)
						if is_generating:
							_user_scrolled_up_during_gen = true
				if not _kb_applying_scroll and now_ms_v >= _kb_anim_lock_until_ms:
					_kb_locked_bottom_y = float(m_sc_w.scroll_vertical) + m_sc_w.size.y - _last_bot_reserve_h
				_sync_feed_vscrollbar_values()
				if is_generating and m_sc_w.visible:
					var live_auto_now: bool = false
					if ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
						live_auto_now = bool((ui["_live_stream_state"] as Dictionary).get("auto_scroll", false))
					var dist_gen: float = maxf(0.0, NarrativeManager.get_max_scroll(m_sc_w) - float(m_sc_w.scroll_vertical))
					if not live_auto_now and dist_gen > 48.0:
						_user_scrolled_up_during_gen = true
					elif dist_gen <= 24.0:
						_user_scrolled_up_during_gen = false
				if _tray_has_unread_response:
					_check_clear_tray_unread_on_view()
				if _startup_settle_done and not _syncing_feed_vbar and not _kb_applying_scroll and now_ms_v >= int(ui.get("_initial_snap_until_ms", 0)) and not ui.has("_prepend_lock"):
					_capture_current_mode_scroll_state()
					if now_ms_v - _last_scroll_autosave_ms >= 6000:
						_last_scroll_autosave_ms = now_ms_v
						_trigger_auto_save(false)
			)
			nat_vb.changed.connect(_sync_feed_vscrollbar_values)
		m_sc_w.resized.connect(_on_messages_scroll_resized)
		m_sc_w.visibility_changed.connect(_sync_feed_vscrollbar_values)
		f_vb_w.value_changed.connect(func(v: float):
			if _syncing_feed_vbar:
				return
			_kb_anim_lock_until_ms = 0
			ui["_kb_anim_lock_until_ms"] = 0
			_syncing_feed_vbar = true
			ui["_syncing_feed_vbar"] = true
			m_sc_w.scroll_vertical = int(roundf(v))
			_kb_locked_bottom_y = float(m_sc_w.scroll_vertical) + m_sc_w.size.y - _last_bot_reserve_h
			_syncing_feed_vbar = false
			ui["_syncing_feed_vbar"] = false
			var dist_gen_f: float = maxf(0.0, NarrativeManager.get_max_scroll(m_sc_w) - float(m_sc_w.scroll_vertical))
			NarrativeManager.notify_user_scroll(ui, dist_gen_f > 32.0)
			if is_generating and m_sc_w.visible:
				_user_scrolled_up_during_gen = (dist_gen_f > 48.0)
			if _tray_has_unread_response:
				_check_clear_tray_unread_on_view()
			if _startup_settle_done:
				_capture_current_mode_scroll_state()
				_trigger_auto_save(false)
		)
	ui["narrative_box"].meta_clicked.connect(_on_meta_clicked)
	ui["live_thinking_toggle_btn"].pressed.connect(func(): CommonStyle.animate_collapsible(ui["live_thinking_box"], not ui["live_thinking_box"].visible))

	ui["btn_reset_view"].pressed.connect(func(): ui["map_view"].reset_view())
	_apply_map_center_button_icon()
	ui["btn_zoom_in"].pressed.connect(func(): ui["map_view"].zoom_in())
	ui["btn_zoom_out"].pressed.connect(func(): ui["map_view"].zoom_out())
	ui["map_view"].location_selected.connect(func(loc): handle_choice(RuDeclension.format_move_label(str(loc))))
	if ui.has("vendors_btn"):
		ui["vendors_btn"].pressed.connect(_on_open_vendors_pressed)
	if ui.has("mcp_btn"):
		ui["mcp_btn"].pressed.connect(_on_open_mcp_pressed)
	if ui.has("theme_btn"):
		ui["theme_btn"].pressed.connect(_on_theme_button_pressed)
	# Кнопка установки обновлений перенесена в SettingsDrawer; в статус-баре отображается только текст

	for p_key in quest.presets:
		var b = Button.new()
		var p_data = quest.presets[p_key]
		b.text = "📜 " + p_data["name"]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.clip_text = false
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(func(): _apply_preset_to_ui(p_data))
		ui["quest_preset_buttons_box"].add_child(b)

	_apply_preset_to_ui(quest.presets["prison"])

func _setup_find_in_page_button() -> void:
	# Кнопки поиска и массового управления контекстом перенесены в раскрывающееся меню строки статуса (StatusControlsPopup).
	# В строке статуса справа остаётся только кнопка копирования всей переписки.
	if ui.has("copy_all_button") and ui["copy_all_button"] is Button:
		var cp_btn: Button = ui["copy_all_button"] as Button
		cp_btn.text = ""
		cp_btn.tooltip_text = "Копировать всю переписку текущего режима"
		IconManager.apply_button_icon(cp_btn, "copy", 15)

func open_find_in_page() -> void:
	if find_bar != null:
		find_bar.open_find()

func _handle_back_request() -> void:
	if _reasoning_effort_popup != null and is_instance_valid(_reasoning_effort_popup):
		_close_reasoning_effort_menu()
		return
	if patch_notes_view != null and patch_notes_view.is_open:
		patch_notes_view.close_view()
		return
	if system_log_view != null and system_log_view.is_open:
		system_log_view.close_view()
		return
	if image_viewer_modal != null and (image_viewer_modal.is_open or image_viewer_modal.visible):
		image_viewer_modal.close()
		return
	if status_controls_popup != null and status_controls_popup.is_open:
		status_controls_popup.close()
		return
	if project_picker_modal != null and project_picker_modal.visible:
		project_picker_modal.close_modal()
		return
	if session_manager != null:
		if session_manager.file_dialog != null and session_manager.file_dialog.visible:
			session_manager.file_dialog.hide()
			return
		if session_manager.session_file_dialog != null and session_manager.session_file_dialog.visible:
			session_manager.session_file_dialog.hide()
			return
	if sandbox_manager != null and sandbox_manager.is_active and sandbox_manager.has_method("handle_back_request") and sandbox_manager.handle_back_request():
		return
	if find_bar != null and find_bar.visible:
		find_bar.close_find()
		return
	if slash_popup != null and slash_popup.is_open:
		slash_popup.close()
		return
	if slash_modal != null and slash_modal.visible:
		slash_modal.close_modal()
		return
	if model_switcher != null and model_switcher.is_open:
		model_switcher.close()
		return
	if vendors_modal != null and vendors_modal.visible:
		vendors_modal.handle_back_request()
		return
	if remote_modal != null and remote_modal.visible:
		remote_modal.close_modal()
		return
	if mcp_modal != null and mcp_modal.visible:
		mcp_modal.close_modal()
		return
	if settings_drawer != null and settings_drawer.is_open:
		if settings_drawer.has_method("handle_back_request"):
			settings_drawer.handle_back_request()
		else:
			settings_drawer.close()
		return
	if ui.has("live_thinking_box") and ui["live_thinking_box"].visible:
		CommonStyle.animate_collapsible(ui["live_thinking_box"], false)
		return
	if sandbox_manager != null and sandbox_manager.is_active:
		sandbox_manager.close_sandbox()
		return
	# Выход из приложения — только из голого экрана Чата или Игры без открытых меню
	_quit_application()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mbe_iv: InputEventMouseButton = event as InputEventMouseButton
		if mbe_iv.pressed and mbe_iv.button_index == MOUSE_BUTTON_XBUTTON1 and image_viewer_modal != null and (image_viewer_modal.is_open or image_viewer_modal.visible):
			image_viewer_modal.close()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if image_viewer_modal != null and (image_viewer_modal.is_open or image_viewer_modal.visible):
			if image_viewer_modal.handle_shortcut_key(ke):
				get_viewport().set_input_as_handled()
				return
		if _reasoning_effort_popup != null and is_instance_valid(_reasoning_effort_popup):
			if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
				_close_reasoning_effort_menu()
				get_viewport().set_input_as_handled()
				return
		if status_controls_popup != null and status_controls_popup.is_open:
			if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
				status_controls_popup.close()
				get_viewport().set_input_as_handled()
				return
		if settings_drawer != null and settings_drawer.is_open:
			if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
				if settings_drawer.has_method("handle_back_request"):
					settings_drawer.handle_back_request()
				else:
					settings_drawer.close()
				get_viewport().set_input_as_handled()
				return
		if ke.pressed and not ke.echo:
			if (ke.keycode == KEY_Q or ke.physical_keycode == KEY_Q) and (ke.ctrl_pressed or ke.meta_pressed) and not ke.alt_pressed and not ke.shift_pressed:
				get_viewport().set_input_as_handled()
				_quit_application()
				return
			if ke.keycode == KEY_BACK or ke.physical_keycode == KEY_BACK:
				_handle_back_request()
				get_viewport().set_input_as_handled()
				return
			if (ke.keycode == KEY_F or ke.physical_keycode == KEY_F) and (ke.ctrl_pressed or ke.meta_pressed):
				open_find_in_page()
				get_viewport().set_input_as_handled()
				return
			if find_bar != null and find_bar.visible:
				if ke.keycode == KEY_ESCAPE:
					find_bar.close_find()
					get_viewport().set_input_as_handled()
					return
				if ke.keycode == KEY_F3:
					if ke.shift_pressed:
						find_bar.find_prev()
					else:
						find_bar.find_next()
					get_viewport().set_input_as_handled()
					return

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_request()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_trigger_auto_save(true)
		if _is_quitting_app:
			return
		if _tray_indicator != null and is_instance_valid(_tray_indicator) and _tray_indicator.visible:
			_minimize_to_tray()
		else:
			_quit_application()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_app_has_focus = false
		if _startup_settle_done:
			_trigger_auto_save(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_app_has_focus = true
		if sound_manager != null:
			sound_manager.cancel_android_notifications()
		if _tray_has_unread_response:
			call_deferred("_check_clear_tray_unread_on_view")
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == Window.NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_app_has_focus = true
		if sound_manager != null:
			sound_manager.cancel_android_notifications()
		if _tray_has_unread_response:
			call_deferred("_check_clear_tray_unread_on_view")
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == Window.NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_app_has_focus = false
		if scroll_assist != null:
			scroll_assist.stop_mmb_scroll()
		if _startup_settle_done:
			_trigger_auto_save(true)
	elif what == NOTIFICATION_WM_SIZE_CHANGED:
		if not _is_applying_resize:
			_schedule_viewport_resize(false)
	elif what == Window.NOTIFICATION_WM_DPI_CHANGE:
		if not _is_applying_resize:
			_schedule_viewport_resize(true)

func _has_text_input_focus() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var fc: Control = vp.gui_get_focus_owner()
	return fc != null and (fc is TextEdit or fc is LineEdit or fc is CodeEdit)

func _kick_android_keyboard_probe() -> void:
	if not _has_virtual_keyboard:
		return
	_kb_probe_until_ms = maxi(_kb_probe_until_ms, Time.get_ticks_msec() + 1800)
	var h_now: int = _poll_virtual_keyboard_height(true)
	if h_now != _last_kb_height:
		_last_kb_height = h_now
		_update_root_margins()
		_reposition_open_overlays()

func _on_viewport_focus_changed(ctrl: Control) -> void:
	if not _has_virtual_keyboard:
		return
	if ctrl != null and (ctrl is TextEdit or ctrl is LineEdit or ctrl is CodeEdit):
		_kick_android_keyboard_probe()
	else:
		_kb_probe_until_ms = maxi(_kb_probe_until_ms, Time.get_ticks_msec() + 900)

func _poll_virtual_keyboard_height(force_probe: bool = false) -> int:
	var now_ms: int = Time.get_ticks_msec()
	var should_probe: bool = force_probe or (now_ms < _kb_probe_until_ms) or _has_text_input_focus() or (_last_kb_height > 0)
	return CommonStyle.get_virtual_keyboard_height_px(should_probe, force_probe)

func _process(delta: float) -> void:
	# На мобильных обновляем отступ под экранную клавиатуру и сдвигаем открытые модалки/меню выше клавиатуры
	if _has_virtual_keyboard:
		var kb_h: int = _poll_virtual_keyboard_height(false)
		if kb_h != _last_kb_height:
			_last_kb_height = kb_h
			_update_root_margins()
			_reposition_open_overlays()
		if _kb_anim_lock_until_ms > 0:
			if Time.get_ticks_msec() < _kb_anim_lock_until_ms:
				_enforce_kb_bottom_anchor()
			else:
				_kb_anim_lock_until_ms = 0
				ui["_kb_anim_lock_until_ms"] = 0
	else:
		if _instance_udp != null and _instance_udp.is_listening():
			_instance_udp.poll()
			if _instance_udp.is_connection_available():
				var peer_u: PacketPeerUDP = _instance_udp.take_connection()
				if peer_u != null:
					var _pkt_u: PackedByteArray = peer_u.get_packet()
				_restore_from_tray()
		_instance_heartbeat_accum += delta
		if _instance_heartbeat_accum >= 1.5:
			_instance_heartbeat_accum = 0.0
			_write_instance_lock_heartbeat()
		# На десктопе отслеживаем перенос окна на другой монитор / смену DPI и сигнальный файл пробуждения из трея
		_screen_check_accum += delta
		if _screen_check_accum >= 0.35:
			_screen_check_accum = 0.0
			if FileAccess.file_exists(INSTANCE_WAKEUP_FILE):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(INSTANCE_WAKEUP_FILE))
				_restore_from_tray()
			if _tray_has_unread_response:
				_check_clear_tray_unread_on_view()
			var win_sc: Window = get_window()
			if win_sc != null:
				var sc_idx: int = win_sc.current_screen
				var sc_dpi: int = DisplayServer.screen_get_dpi(sc_idx)
				if _last_screen_idx == -1:
					_last_screen_idx = sc_idx
					_last_screen_dpi = sc_dpi
				elif sc_idx != _last_screen_idx or sc_dpi != _last_screen_dpi:
					_last_screen_idx = sc_idx
					_last_screen_dpi = sc_dpi
					ThemeManager.recalibrate_fonts_for_display(sc_dpi, maxf(1.0, DisplayServer.screen_get_scale(sc_idx)))
					_apply_viewport_resize_now(true)
					_apply_theme_to_ui()

	if ui.has("cutout_status_bar") and ui["cutout_status_bar"].visible:
		_cutout_clock_accum += delta
		if _cutout_clock_accum >= 5.0:
			_cutout_clock_accum = 0.0
			_update_cutout_status_bar()

	NarrativeManager.step_background_render(ui)
	if remote_manager != null and remote_manager.client_active and ui.has("messages_scroll"):
		var r_sc_p: ScrollContainer = ui["messages_scroll"] as ScrollContainer
		if r_sc_p != null and is_instance_valid(r_sc_p) and r_sc_p.visible:
			var r_max_p: float = NarrativeManager.get_max_scroll(r_sc_p)
			var r_dist_p: float = maxf(0.0, r_max_p - float(r_sc_p.scroll_vertical))
			if Time.get_ticks_msec() < int(ui.get("_user_scrolling_until_ms", 0)):
				_remote_client_follow_bottom = (r_dist_p <= 72.0)
			elif r_dist_p <= 18.0:
				_remote_client_follow_bottom = true

	if _live_thinking_pending != "":
		var now_t_ms: int = Time.get_ticks_msec()
		if _live_thinking_flush_ms == 0 or now_t_ms - _live_thinking_flush_ms >= 35:
			_live_thinking_flush_ms = now_t_ms
			if ui.has("live_thinking_toggle_btn") and is_instance_valid(ui["live_thinking_toggle_btn"]):
				ui["live_thinking_toggle_btn"].visible = true
			if ui.has("live_thinking_box") and is_instance_valid(ui["live_thinking_box"]):
				(ui["live_thinking_box"] as RichTextLabel).append_text(_live_thinking_pending)
			_live_thinking_pending = ""

	if _stop_holding:
		var has_txt_hold: bool = ui.has("input_text_edit") and (ui["input_text_edit"] as TextEdit).text.strip_edges() != ""
		if not is_generating or has_txt_hold:
			_stop_holding = false
			_stop_hold_elapsed = 0.0
			_refresh_send_stop_button()
		else:
			_stop_hold_elapsed += delta
			if _stop_hold_elapsed >= STOP_HOLD_CLEAR_QUEUE_SEC:
				_stop_holding = false
				_stop_hold_elapsed = 0.0
				_stop_hold_triggered = true
				_request_stop_generation(true)
			elif _stop_hold_elapsed >= 0.22:
				_refresh_send_stop_button()

	if _live_stream_clean_text != "" and ui.has("live_stream_body"):
		if _live_stream_shown_len > _live_stream_clean_text.length():
			_live_stream_shown_len = _live_stream_clean_text.length()
			_live_stream_dirty = true
		var backlog: int = _live_stream_clean_text.length() - _live_stream_shown_len
		if backlog > 0:
			var is_rem_cli_tw: bool = (remote_manager != null and remote_manager.client_active)
			var rate: float = clampf(36.0 + float(backlog) * 2.4, 36.0, 260.0) if is_rem_cli_tw else (70.0 + float(backlog) * 7.5)
			_live_stream_reveal_accum += clampf(delta, 0.004, 0.05) * rate
			var step: int = int(floorf(_live_stream_reveal_accum))
			if step > 0:
				_live_stream_reveal_accum -= float(step)
				_live_stream_shown_len = mini(_live_stream_clean_text.length(), _live_stream_shown_len + step)
				_live_stream_dirty = true
		if _live_stream_dirty:
			_live_stream_dirty = false
			NarrativeManager.update_live_stream_card(ui, _live_stream_clean_text.substr(0, _live_stream_shown_len), _live_stream_status, layout.current_font_size, Callable(self, "_on_live_code_copied"), true)
		if remote_manager != null and remote_manager.client_active and ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
			(ui["_live_stream_state"] as Dictionary)["auto_scroll"] = _remote_client_follow_bottom
		if story != null and str(ui.get("live_stream_mode", "")) == story.current_mode:
			NarrativeManager.pin_live_stream_bottom_if_needed(ui)

	if is_generating or is_bg_expanding:
		var pulse: float = 0.45 + 0.55 * (0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.006))
		if ui.has("live_status_label"):
			ui["live_status_label"].modulate.a = pulse
	elif ui.has("live_status_label") and absf((ui["live_status_label"] as CanvasItem).modulate.a - 1.0) > 0.005:
		ui["live_status_label"].modulate.a = 1.0

func _trigger_auto_save(immediate: bool = false) -> void:
	if remote_manager != null and remote_manager.client_active:
		return
	if immediate or _autosave_timer == null:
		if _autosave_timer != null:
			_autosave_timer.stop()
		_flush_auto_save()
	else:
		_autosave_timer.start()

func _capture_current_mode_scroll_state() -> void:
	if not _mode_initialized or not _startup_settle_done:
		return
	if sandbox_manager != null and sandbox_manager.is_active:
		return
	if ui.has("messages_scroll"):
		var sc_cur: ScrollContainer = ui["messages_scroll"] as ScrollContainer
		if sc_cur != null and is_instance_valid(sc_cur) and sc_cur.visible:
			var cur_max: float = NarrativeManager.get_max_scroll(sc_cur)
			var dist_b: float = maxf(0.0, cur_max - float(sc_cur.scroll_vertical))
			_mode_scroll_from_bottom[story.current_mode] = 0.0 if dist_b <= 24.0 else dist_b
			var refs_d: Variant = ui.get("msg_card_refs", {})
			if refs_d is Dictionary and (refs_d as Dictionary).size() > 0:
				_mode_rendered_count[story.current_mode] = (refs_d as Dictionary).size()

func _flush_auto_save() -> void:
	if _bg_archive_loading:
		return
	if session_manager:
		_capture_current_mode_scroll_state()
		var sb_state: Dictionary = sandbox_manager.export_state_for_autosave() if sandbox_manager != null else {}
		var ui_state: Dictionary = {
			"mode_scroll_from_bottom": _mode_scroll_from_bottom.duplicate(),
			"mode_rendered_count": _mode_rendered_count.duplicate(),
			"sandbox_active": (sandbox_manager != null and sandbox_manager.is_active)
		}
		if project_manager != null and project_manager.is_active:
			project_manager.save_project_context(story.chat_story_log, story.chat_tokens, story.chat_context_tokens)
			if _regular_chat_backup.has("chat_story_log"):
				var p_log: Array = story.chat_story_log
				var p_tok: int = story.chat_tokens
				var p_ctx: int = story.chat_context_tokens
				story.chat_story_log = _regular_chat_backup["chat_story_log"]
				story.chat_tokens = int(_regular_chat_backup.get("chat_tokens", 0))
				story.chat_context_tokens = int(_regular_chat_backup.get("chat_context_tokens", 0))
				session_manager.auto_save(story.current_mode, story, quest, api, active_pending_task, sb_state, ui_state)
				story.chat_story_log = p_log
				story.chat_tokens = p_tok
				story.chat_context_tokens = p_ctx
			return
		session_manager.auto_save(story.current_mode, story, quest, api, active_pending_task, sb_state, ui_state)

func _restore_session_state(data: Dictionary, defer_render: bool = false) -> void:
	if data.has("chat_story_log") and data["chat_story_log"] is Array and data["chat_story_log"].size() > 0:
		story.chat_story_log = data["chat_story_log"]
	if data.has("game_story_log") and data["game_story_log"] is Array:
		story.game_story_log = data["game_story_log"]
	if data.has("dynamic_game_choices") and data["dynamic_game_choices"] is Array:
		story.dynamic_game_choices = data["dynamic_game_choices"]

	if data.has("tokens"):
		var tok = data["tokens"]
		story.game_tokens = tok.get("game_tokens", 0)
		story.chat_tokens = tok.get("chat_tokens", 0)
		story.game_context_tokens = tok.get("game_context_tokens", 0)
		story.chat_context_tokens = tok.get("chat_context_tokens", 0)

	if data.has("gameState"):
		var gs = data["gameState"]
		quest.is_game_active = gs.get("active", false)
		quest.is_game_over = gs.get("is_game_over", false)
		quest.current_location = gs.get("currentLocation", "Камера")
		quest.inventory = gs.get("inventory", [])
		quest.stats = gs.get("stats", {})
		quest.world_graph = gs.get("world_graph", {})
		quest.visited_locations = gs.get("visited", [])
		quest.revealed_locations = gs.get("revealed", [])
		quest.active_campaign_title = gs.get("title", "Квест")
		quest.active_setting_text = gs.get("setting", "")
		quest.current_act = gs.get("act", 1)

		update_character_ui()
		if ui.has("map_view"):
			ui["map_view"].root_loc = quest.current_location
			ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)

	if data.has("sandbox_last_state") and data["sandbox_last_state"] is Dictionary and sandbox_manager != null:
		sandbox_manager.load_saved_state_from_autosave(data["sandbox_last_state"])
		if settings_drawer != null and settings_drawer.has_method("set_sandbox_resume_info"):
			settings_drawer.set_sandbox_resume_info(sandbox_manager.has_last_state(), sandbox_manager.get_last_state_title())

	if data.has("ui_state") and data["ui_state"] is Dictionary:
		var u_st: Dictionary = data["ui_state"] as Dictionary
		var sc_map: Variant = u_st.get("mode_scroll_from_bottom", {})
		if sc_map is Dictionary:
			_mode_scroll_from_bottom.clear()
			for mk in (sc_map as Dictionary).keys():
				_mode_scroll_from_bottom[str(mk)] = maxf(0.0, float((sc_map as Dictionary)[mk]))
		var rc_map: Variant = u_st.get("mode_rendered_count", {})
		if rc_map is Dictionary:
			_mode_rendered_count.clear()
			for rk in (rc_map as Dictionary).keys():
				_mode_rendered_count[str(rk)] = clampi(int((rc_map as Dictionary)[rk]), 5, 120)

	update_smartbar_ui()
	if not defer_render:
		rebuild_narrative()

func _resume_pending_generation(task: Dictionary) -> void:
	var task_type = task.get("type", "")
	var content = task.get("content", "")
	active_pending_task.clear()
	_trigger_auto_save()

	show_toast("🔄 Восстановление прерванной генерации...")
	match task_type:
		"campaign":
			if ui.has("setting_text_edit") and content != "":
				ui["setting_text_edit"].text = content
			_on_start_generate_campaign_pressed()
		"game_action":
			set_mode("game")
			handle_choice(content)
		"chat_message":
			set_mode("chat")
			ui["input_text_edit"].text = content
			_submit_input()

func _apply_preset_to_ui(preset_data: Dictionary) -> void:
	var pname: String = str(preset_data.get("name", "")).to_lower()
	if pname.contains("мацион") or pname.contains("фрегат") or pname.contains("звезда"):
		_current_genre = "scifi"
	elif pname.contains("фэнтез") or pname.contains("орден"):
		_current_genre = "fantasy"
	elif pname.contains("нуар") or pname.contains("детектив"):
		_current_genre = "noir"
	else:
		_current_genre = "expedition"
	_sync_relief_background()
	if ui.has("setting_text_edit"):
		ui["setting_text_edit"].text = preset_data.get("setting", "")

	var p = preset_data.get("params", {})
	if ui.has("param_diff_opt"):
		match p.get("difficulty", "hard"):
			"easy": ui["param_diff_opt"].selected = 0
			"medium": ui["param_diff_opt"].selected = 1
			"hard": ui["param_diff_opt"].selected = 2
			"nightmare": ui["param_diff_opt"].selected = 3

	var acts_val = p.get("acts", 3)
	if ui.has("param_acts_input"):
		ui["param_acts_input"].text = str(acts_val)
	if ui.has("param_acts_slider"):
		ui["param_acts_slider"].value = clamp(acts_val, 1, 5)

	var locs_val = p.get("locations_count", 5)
	if ui.has("param_loc_input"):
		ui["param_loc_input"].text = str(locs_val)
	if ui.has("param_loc_slider"):
		ui["param_loc_slider"].value = clamp(locs_val, 3, 8)

	if ui.has("param_permadeath_check"):
		ui["param_permadeath_check"].button_pressed = p.get("permadeath", true)

func _collect_scenario_params_from_ui() -> void:
	if not ui.has("param_diff_opt"): return
	var diff_map = ["easy", "medium", "hard", "nightmare"]
	quest.scenario_params["difficulty"] = diff_map[ui["param_diff_opt"].selected]

	if ui.has("param_acts_input") and ui["param_acts_input"].text.is_valid_int():
		quest.scenario_params["acts"] = max(1, int(ui["param_acts_input"].text))
	else:
		quest.scenario_params["acts"] = int(ui["param_acts_slider"].value)

	if ui.has("param_loc_input") and ui["param_loc_input"].text.is_valid_int():
		quest.scenario_params["locations_count"] = max(2, int(ui["param_loc_input"].text))
	else:
		quest.scenario_params["locations_count"] = int(ui["param_loc_slider"].value)

	quest.scenario_params["permadeath"] = ui["param_permadeath_check"].button_pressed

func _on_sandbox_game_loaded(data: Dictionary) -> void:
	story.current_mode = "game"
	if sandbox_manager.load_game_from_data(data):
		layout.apply_mode_visibility("game", is_generating, quest.is_game_active, true)
		_sync_relief_background()
		update_smartbar_ui()
		show_toast("🎮 Мини-игра '%s' загружена!" % data.get("title", "Игра"))
		_trigger_auto_save()

func _on_sandbox_state_changed() -> void:
	if settings_drawer != null and sandbox_manager != null and settings_drawer.has_method("set_sandbox_resume_info"):
		settings_drawer.set_sandbox_resume_info(sandbox_manager.has_last_state(), sandbox_manager.get_last_state_title())
	_trigger_auto_save()

func _on_open_last_sandbox_requested() -> void:
	if sandbox_manager == null or not sandbox_manager.has_last_state():
		return
	story.current_mode = "game"
	if sandbox_manager.restore_last_state():
		layout.apply_mode_visibility("game", is_generating, quest.is_game_active, true)
		_sync_relief_background()
		update_smartbar_ui()
		_trigger_auto_save()
		show_toast("🕹️ Песочница: " + sandbox_manager.get_last_state_title())

func _on_start_demo_prison_pressed() -> void:
	if is_generating:
		return
	if sandbox_manager != null and sandbox_manager.is_active:
		sandbox_manager.close_sandbox()
	story.current_mode = "game"
	story.game_story_log.clear()
	_current_genre = "scifi"
	var intro_text: String = prison_demo.start_campaign(quest)
	if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
	if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
	if ui.has("messages_scroll"): ui["messages_scroll"].visible = true
	story.add_story_entry("", intro_text, "", {}, "⛓️ Эталонный квест (офлайн) | 0.0s | 0 tok", "offline", "офлайн")
	story.dynamic_game_choices = prison_demo.get_location_choices(quest)
	layout.apply_mode_visibility("game", false, true)
	_sync_relief_background()
	update_character_ui()
	ui["map_view"].root_loc = quest.current_location
	ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
	if ui.has("choices_scroll"): ui["choices_scroll"].visible = true
	ui["choices_container"].visible = true
	rebuild_narrative()
	_trigger_auto_save()
	show_toast("⛓️ Запущен эталонный квест «Тюрьма: Колония Мацион» (офлайн)")

func _on_start_generate_campaign_pressed() -> void:
	var s = ui["setting_text_edit"].text.strip_edges()
	if s == "": return
	prison_demo.reset()
	_collect_scenario_params_from_ui()
	if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
	if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
	if ui.has("messages_scroll"): ui["messages_scroll"].visible = true
	ui["live_status_label"].text = "🚀 Создание кампании и карты мира..."
	_set_live_status_color(true)
	_active_gen_mode = "game"
	_active_gen_kind = "campaign"
	_active_gen_action = s
	set_ui_locked(true)
	begin_live_stream(s, "🚀 Создание кампании и карты мира...", "game")
	active_pending_task = {"type": "campaign", "content": s}
	_trigger_auto_save()
	story.start_campaign_generation(s, get_tree())

func _on_quest_blueprint_loaded(json: Dictionary) -> void:
	if sandbox_manager != null and sandbox_manager.is_active:
		sandbox_manager.close_sandbox()
	prison_demo.reset()
	quest.apply_generated_blueprint(json, json.get("title", "Загруженный квест"))
	if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
	if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
	if ui.has("messages_scroll"): ui["messages_scroll"].visible = true
	story.game_story_log.clear()
	story.dynamic_game_choices = quest.generate_location_choices()
	story.add_story_entry("", quest.world_graph[quest.current_location].get("desc", "Приключение начинается..."))
	update_character_ui()
	ui["map_view"].root_loc = quest.current_location
	ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
	if ui.has("choices_scroll"): ui["choices_scroll"].visible = true
	ui["choices_container"].visible = true
	rebuild_narrative()
	_trigger_auto_save()

func _on_session_data_loaded(json: Dictionary) -> void:
	var cfg = json.get("config", {})
	api.base_url = cfg.get("address", api.base_url)
	api.provider = cfg.get("provider", api.provider)
	api.auth_type = cfg.get("authType", api.auth_type)
	if str(cfg.get("token", "")).strip_edges() != "":
		api.auth_token = cfg["token"]
	api.model_name = cfg.get("model", api.model_name)

	if json.has("mode"): set_mode(json["mode"])
	if json.has("messages"):
		if story.current_mode == "game": story.game_story_log = json["messages"]
		else: story.chat_story_log = json["messages"]

	if json.has("gameState"):
		var gs = json["gameState"]
		quest.is_game_active = gs.get("active", false)
		quest.current_location = gs.get("currentLocation", "Камера")
		quest.inventory = gs.get("inventory", [])
		quest.stats = gs.get("stats", {})
		quest.world_graph = gs.get("world_graph", {})
		quest.visited_locations = gs.get("visited", [])
		quest.revealed_locations = gs.get("revealed", [])
		quest.active_campaign_title = gs.get("title", "Квест")
		update_character_ui()
		ui["map_view"].root_loc = quest.current_location
		ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
		if ui.has("choices_scroll"): ui["choices_scroll"].visible = true
		ui["choices_container"].visible = true

	settings_drawer.save_settings()
	settings_drawer.build_ui()
	update_smartbar_ui()
	rebuild_narrative()
	_trigger_auto_save()
	show_toast("Сессия успешно загружена!")

func _is_input_toggle_icon_only() -> bool:
	if layout != null and (layout.is_mobile_view or layout.is_compact_bar):
		return true
	var tg: GridContainer = ui.get("input_toggles_grid", null) as GridContainer
	return tg != null and tg.columns == 4

func _on_input_min_lines_changed() -> void:
	_on_input_text_changed()
	call_deferred("_sync_feed_spacers")

func _on_input_text_changed() -> void:
	if not ui.has("input_text_edit"):
		return
	var te: TextEdit = ui["input_text_edit"]
	var win: Window = get_window()
	var is_port: bool = layout.is_mobile_view if layout != null else (win != null and win.size.x < win.size.y)
	var min_lines: int = ThemeManager.get_input_min_lines(is_port)
	var max_lines: int = maxi(10, min_lines + 1)
	var vis_lines: int = 0
	var lc: int = te.get_line_count()
	for li in range(lc):
		vis_lines += maxi(1, 1 + te.get_line_wrap_count(li))
	var target_lines: int = clampi(vis_lines, min_lines, max_lines)
	var lh: float = float(te.get_line_height())
	if lh <= 4.0:
		var font: Font = te.get_theme_font("font")
		var font_sz: int = te.get_theme_font_size("font_size")
		lh = font.get_height(font_sz) if font != null else 22.0
	var pad_v: float = float(LayoutStyle.INPUT_PAD_Y * 2 + 2)
	var real_min_h: float = roundf(float(min_lines) * lh + pad_v)
	var grid_h: float = layout.update_input_actions_grid(real_min_h) if (layout != null and layout.has_method("update_input_actions_grid")) else 36.0
	var min_h: float = maxf(real_min_h, grid_h)
	var max_h: float = maxf(min_h, float(max_lines) * lh + pad_v)
	var new_h: float = roundf(clampf(float(target_lines) * lh + pad_v, min_h, max_h))
	if absf(te.custom_minimum_size.y - new_h) > 0.5:
		te.custom_minimum_size.y = new_h
		call_deferred("_sync_feed_spacers")
	if slash_popup != null:
		slash_popup.update_for_input(te)
	_refresh_send_stop_button()

func _on_input_gui_input(event: InputEvent) -> void:
	if _has_virtual_keyboard and CommonStyle.is_press_event(event):
		_kick_android_keyboard_probe()
		if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and ui.has("input_text_edit"):
			DisplayServer.virtual_keyboard_show((ui["input_text_edit"] as TextEdit).text)
	if event is InputEventKey and event.pressed and not event.echo:
		var ke: InputEventKey = event as InputEventKey
		if slash_popup != null and slash_popup.is_open:
			if ke.keycode == KEY_UP:
				slash_popup.move_selection(-1)
				accept_event()
				return
			if ke.keycode == KEY_DOWN:
				slash_popup.move_selection(1)
				accept_event()
				return
			if ke.keycode == KEY_ESCAPE:
				slash_popup.close()
				accept_event()
				return
			if ke.keycode == KEY_TAB:
				slash_popup.accept_selected(false)
				accept_event()
				return
			if (ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER) and not ke.shift_pressed:
				slash_popup.accept_selected(true)
				accept_event()
				return
		if ke.keycode == KEY_V and (ke.ctrl_pressed or ke.meta_pressed) and not ke.alt_pressed:
			if _try_paste_clipboard_attachment():
				accept_event()
				return
		if ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
			# Enter всегда переносит строку (чинит вставку многострочного текста на мобильных); на ПК отправка по Ctrl+Enter / Cmd+Enter
			if not _has_virtual_keyboard and (ke.ctrl_pressed or ke.meta_pressed):
				accept_event()
				_submit_input()

func _has_submittable_input() -> bool:
	var has_text: bool = ui.has("input_text_edit") and (ui["input_text_edit"] as TextEdit).text.strip_edges() != ""
	return has_text or (not pending_attachments.is_empty())

func _refresh_send_stop_button() -> void:
	if not ui.has("send_button") or not (ui["send_button"] is Button):
		return
	var sb: Button = ui["send_button"] as Button
	var has_content: bool = _has_submittable_input()
	var is_stop_mode: bool = is_generating and not has_content
	sb.disabled = false
	var pal: Dictionary = ThemeManager.get_palette()
	if is_stop_mode:
		var holding_vis: bool = _stop_holding and _stop_hold_elapsed >= 0.22
		if holding_vis:
			var rem_s: float = maxf(0.0, STOP_HOLD_CLEAR_QUEUE_SEC - _stop_hold_elapsed)
			sb.text = "%.1f" % rem_s
			IconManager.apply_button_icon(sb, "stop", 14, Color.WHITE)
		else:
			sb.text = ""
			IconManager.apply_button_icon(sb, "stop", 16, Color.WHITE)
		var q_cnt: int = request_queue.size()
		if q_cnt > 0:
			sb.tooltip_text = "Короткое нажатие: остановить текущий ответ\nУдерживайте 3 сек: остановить и очистить очередь (%d)" % q_cnt
		else:
			sb.tooltip_text = "Остановить текущий ответ (удерживайте 3 сек, чтобы также очистить очередь)"
		var pct: float = clampf(_stop_hold_elapsed / STOP_HOLD_CLEAR_QUEUE_SEC, 0.0, 1.0) if holding_vis else 0.0
		var red_n: StyleBoxFlat = StyleBoxFlat.new()
		red_n.bg_color = Color(0.82 + 0.14 * pct, 0.18 - 0.06 * pct, 0.22 - 0.06 * pct, 0.92 + 0.08 * pct)
		red_n.border_color = Color(1.0, 0.45, 0.48, 0.95) if holding_vis else Color(0.95, 0.35, 0.38, 0.78)
		red_n.set_border_width_all(2 if holding_vis else 1)
		red_n.set_corner_radius_all(12)
		var red_h: StyleBoxFlat = red_n.duplicate() as StyleBoxFlat
		red_h.bg_color = Color(0.90, 0.22, 0.26, 1.0)
		var red_p: StyleBoxFlat = red_n.duplicate() as StyleBoxFlat
		red_p.bg_color = Color(0.72, 0.14, 0.18, 1.0)
		sb.add_theme_stylebox_override("normal", red_n)
		sb.add_theme_stylebox_override("hover", red_h)
		sb.add_theme_stylebox_override("pressed", red_p)
		sb.add_theme_stylebox_override("focus", red_h)
		sb.add_theme_color_override("font_color", Color.WHITE)
		sb.add_theme_color_override("font_hover_color", Color.WHITE)
		sb.add_theme_color_override("font_pressed_color", Color.WHITE)
	else:
		sb.text = ""
		IconManager.apply_button_icon(sb, "send", 17, Color.WHITE)
		if is_generating:
			sb.tooltip_text = "Добавить запрос в очередь (сейчас в очереди: %d)" % request_queue.size()
		else:
			sb.tooltip_text = "Отправить сообщение (Ctrl+Enter)"
		var acc_n: StyleBoxFlat = StyleBoxFlat.new()
		acc_n.bg_color = pal["accent"]
		acc_n.border_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.85)
		acc_n.set_border_width_all(1)
		acc_n.set_corner_radius_all(12)
		var acc_h: StyleBoxFlat = acc_n.duplicate() as StyleBoxFlat
		acc_h.bg_color = pal["accent"].lightened(0.12)
		var acc_p: StyleBoxFlat = acc_n.duplicate() as StyleBoxFlat
		acc_p.bg_color = pal["accent"].darkened(0.12)
		sb.add_theme_stylebox_override("normal", acc_n)
		sb.add_theme_stylebox_override("hover", acc_h)
		sb.add_theme_stylebox_override("pressed", acc_p)
		sb.add_theme_stylebox_override("focus", acc_h)
		sb.add_theme_color_override("font_color", Color.WHITE)
		sb.add_theme_color_override("font_hover_color", Color.WHITE)
		sb.add_theme_color_override("font_pressed_color", Color.WHITE)

func _on_send_or_stop_down() -> void:
	if is_generating and not _has_submittable_input():
		_stop_holding = true
		_stop_hold_elapsed = 0.0
		_stop_hold_triggered = false

func _on_send_or_stop_up() -> void:
	if _stop_holding:
		_stop_holding = false
		_stop_hold_elapsed = 0.0
		_refresh_send_stop_button()

func _on_send_or_stop_pressed() -> void:
	if _stop_hold_triggered:
		_stop_hold_triggered = false
		return
	if is_generating and not _has_submittable_input():
		_request_stop_generation(false)
	else:
		_submit_input()

func _refresh_queue_placeholders_ui() -> void:
	if story == null or layout == null:
		return
	var q_src: Array = _remote_queue_items if (remote_manager != null and remote_manager.client_active) else request_queue
	NarrativeManager.render_queued_placeholders(
		ui,
		q_src,
		story.current_mode,
		"chat" if (remote_manager != null and remote_manager.client_active) else _active_gen_mode,
		layout.current_font_size,
		Callable(self, "_on_queue_item_interrupt"),
		Callable(self, "_on_queue_item_remove"),
		_interrupt_promote_id
	)
	_refresh_send_stop_button()

func _enqueue_request(mode: String, target_kind: String, text: String, req_no_ctx: bool, req_tmp_ctx: bool, req_atts: Array = [], sender_device: String = "") -> void:
	_queue_seq += 1
	var q_item: Dictionary = {
		"id": "q_%d_%d" % [Time.get_ticks_msec(), _queue_seq],
		"mode": mode,
		"target_kind": target_kind,
		"text": text,
		"attachments": req_atts.duplicate(true),
		"timestamp": _format_now_timestamp(),
		"no_context": req_no_ctx,
		"temp_context": req_tmp_ctx,
		"sender_device": sender_device
	}
	request_queue.append(q_item)
	_refresh_queue_placeholders_ui()
	if story != null and story.current_mode == mode:
		NarrativeManager.smart_scroll(ui)
	show_toast("⏳ Добавлено в очередь (#%d)" % request_queue.size())

func _on_queue_item_remove(item_id: String) -> void:
	if remote_manager != null and remote_manager.client_active:
		remote_manager.client_send_action("remove_queue_item", {"id": item_id})
		return
	for i in range(request_queue.size()):
		var it: Variant = request_queue[i]
		if it is Dictionary and str((it as Dictionary).get("id", "")) == item_id:
			request_queue.remove_at(i)
			break
	if _interrupt_promote_id == item_id:
		_interrupt_promote_id = ""
	_refresh_queue_placeholders_ui()
	show_toast("✕ Запрос удалён из очереди")

func _on_queue_item_interrupt(item_id: String) -> void:
	if remote_manager != null and remote_manager.client_active:
		remote_manager.client_send_action("interrupt_queue_item", {"id": item_id})
		return
	var found_idx: int = -1
	for i in range(request_queue.size()):
		var it: Variant = request_queue[i]
		if it is Dictionary and str((it as Dictionary).get("id", "")) == item_id:
			found_idx = i
			break
	if found_idx == -1:
		return
	if found_idx > 0:
		var moved: Variant = request_queue[found_idx]
		request_queue.remove_at(found_idx)
		request_queue.insert(0, moved)
	_interrupt_promote_id = item_id
	_clear_queue_on_cancel = false
	_refresh_queue_placeholders_ui()
	if is_generating:
		_request_stop_generation(false, true)
	else:
		_dispatch_next_queued_request()

func _request_stop_generation(clear_all_queue: bool, is_steer_interrupt: bool = false) -> void:
	if remote_manager != null and remote_manager.client_active:
		remote_manager.client_send_action("stop_generation", {"clear_queue": clear_all_queue})
		show_toast("⏹️ Команда остановки отправлена на сервер")
		return
	_stop_holding = false
	_stop_hold_elapsed = 0.0
	if clear_all_queue:
		request_queue.clear()
		_interrupt_promote_id = ""
		_refresh_queue_placeholders_ui()
	if not is_generating:
		if clear_all_queue:
			show_toast("🧹 Очередь очищена")
		_refresh_send_stop_button()
		return
	_clear_queue_on_cancel = clear_all_queue
	if is_steer_interrupt:
		show_toast("⚡ Останавливаю текущий ответ и вклиниваюсь...")
	elif clear_all_queue:
		show_toast("⏹️ Остановка и очистка очереди...")
	else:
		show_toast("⏹️ Остановка текущего ответа...")
	if api != null and api.is_stream_active():
		api.cancel_active_stream()
	else:
		# Остановка во время шага MCP/Shell инструмента (когда HTTP-поток к LLM ещё не открыт)
		_on_stream_canceled(_live_stream_text, "", {"canceled_by_user": true})

func drain_queued_chat_requests_for_agent() -> Array:
	var drained: Array = []
	if request_queue.is_empty():
		return drained
	var kept: Array = []
	for q_it in request_queue:
		if q_it is Dictionary and str((q_it as Dictionary).get("mode", "")) == "chat":
			drained.append((q_it as Dictionary).duplicate(true))
		else:
			kept.append(q_it)
	if not drained.is_empty():
		request_queue = kept
		_refresh_queue_placeholders_ui()
	return drained

func consume_pending_user_collapsed_meta() -> Dictionary:
	var copy_m: Dictionary = _pending_user_collapsed_meta.duplicate(true)
	_pending_user_collapsed_meta.clear()
	return copy_m

func _dismiss_all_cutoff_resume_buttons() -> void:
	if story == null:
		return
	var changed: bool = false
	for e_v in story.chat_story_log:
		if e_v is Dictionary:
			var ed: Dictionary = e_v as Dictionary
			if (bool(ed.get("interrupted_error", false)) or bool(ed.get("stopped_by_user", false))) and not bool(ed.get("resume_dismissed", false)):
				ed["resume_dismissed"] = true
				changed = true
	if changed and story.current_mode == "chat":
		rebuild_narrative()

func _dispatch_next_queued_request() -> void:
	if is_generating or _is_compressing_context:
		return
	if request_queue.is_empty():
		# Подбираем на всякий случай устаревший story.chat_queue, если он остался от старой сессии
		if story != null and story.chat_queue.size() > 0:
			var legacy_txt: String = str(story.chat_queue.pop_front()).strip_edges()
			if legacy_txt != "":
				_launch_chat_request(legacy_txt, no_context_mode, temp_context_mode)
				return
		_interrupt_promote_id = ""
		_refresh_queue_placeholders_ui()
		return
	var next_var: Variant = request_queue.pop_front()
	if not (next_var is Dictionary):
		call_deferred("_dispatch_next_queued_request")
		return
	var item: Dictionary = next_var as Dictionary
	if _interrupt_promote_id == str(item.get("id", "")):
		_interrupt_promote_id = ""
	_refresh_queue_placeholders_ui()
	var q_mode: String = str(item.get("mode", "chat"))
	var q_kind: String = str(item.get("target_kind", q_mode))
	var q_text: String = str(item.get("text", "")).strip_edges()
	var q_atts_var: Variant = item.get("attachments", [])
	var q_atts: Array = (q_atts_var as Array).duplicate(true) if q_atts_var is Array else []
	var q_ts: String = str(item.get("timestamp", ""))
	var q_no_ctx: bool = bool(item.get("no_context", false))
	var q_tmp_ctx: bool = bool(item.get("temp_context", false))
	var q_sender_dev: String = str(item.get("sender_device", "")).strip_edges()
	if q_text == "" and q_atts.is_empty():
		call_deferred("_dispatch_next_queued_request")
		return
	if q_mode == "chat":
		_launch_chat_request(q_text, q_no_ctx, q_tmp_ctx, q_ts, q_atts, q_sender_dev)
	elif q_kind == "sandbox_new" or q_kind == "sandbox_edit":
		_launch_sandbox_request(q_kind, q_text, q_no_ctx, q_atts)
	else:
		handle_choice(q_text, q_atts)

func _launch_sandbox_request(target_kind: String, text: String, req_no_ctx: bool, req_atts: Array = []) -> void:
	FileAttachmentManager.revalidate_for_protocol(req_atts, _get_active_protocol_name())
	_active_gen_mode = "game"
	_active_gen_kind = target_kind
	_active_gen_action = text
	set_ui_locked(true)
	if target_kind == "sandbox_new":
		ui["live_status_label"].text = "Генерация игры по запросу..."
		_set_live_status_color(true)
		sandbox_manager.start_new_game(text, req_atts)
		if story.current_mode == "game":
			layout.apply_mode_visibility("game", true, quest.is_game_active, true)
	else:
		ui["live_status_label"].text = "Применение правок к игре..."
		_set_live_status_color(true)
		sandbox_manager.edit_game(text, req_no_ctx, req_atts)

func _launch_chat_request(text: String, req_no_ctx: bool, req_tmp_ctx: bool, custom_ts: String = "", req_atts: Array = [], sender_device: String = "") -> void:
	_think_loop_retries = 0
	_think_loop_aborted = false
	_dismiss_all_cutoff_resume_buttons()
	FileAttachmentManager.revalidate_for_protocol(req_atts, _get_active_protocol_name())
	# Если текст пуст и среди вложений нет ни одного поддерживаемого файла — отвечаем мгновенно локально без обращения к LLM
	if text == "" and not req_atts.is_empty() and not FileAttachmentManager.has_any_supported_attachment(req_atts):
		_append_unsupported_only_files_entry(req_atts, custom_ts)
		call_deferred("_dispatch_next_queued_request")
		return
	if mcp_agent != null and mcp_agent.is_paused():
		mcp_agent.clear_paused_state()
	_active_gen_mode = "chat"
	_active_gen_kind = "chat"
	_active_gen_action = text
	set_ui_locked(true)
	ui["live_thinking_box"].clear()
	active_pending_task = {"type": "chat_message", "content": text}
	_trigger_auto_save()
	_pending_user_timestamp = custom_ts if custom_ts != "" else _format_now_timestamp()
	_pending_sender_device = sender_device.strip_edges()
	story.pending_user_action = text
	_mode_scroll_from_bottom["chat"] = 0.0
	if story.current_mode == "chat":
		ui["_restore_scroll_from_bottom"] = 0.0
	var saved_atts_meta: Array = FileAttachmentManager.strip_heavy_fields_for_history(req_atts)
	var has_tools: bool = (mcp_manager != null and mcp_manager.has_active_tools()) or (custom_api_manager != null and custom_api_manager.has_active_apis()) or (web_search_manager != null and web_search_manager.enabled) or (slash_manager != null and slash_manager.has_agent_commands()) or (project_manager != null and project_manager.is_active)
	if project_manager != null and project_manager.is_active and project_manager.has_method("sync_reference_attachments_from_log"):
		project_manager.sync_reference_attachments_from_log(story.chat_story_log, req_atts)
	if has_tools and mcp_agent != null:
		_pending_plain_chat = {
			"user_text": text,
			"attachments": saved_atts_meta,
			"user_ts": _pending_user_timestamp,
			"no_context": req_no_ctx,
			"temp_context": req_tmp_ctx,
			"sender_device": _pending_sender_device
		}
		begin_live_stream(text, "Подготовка инструментов...", "chat", req_atts, _pending_sender_device)
		mcp_agent.start_chat(text, _pending_user_timestamp, req_no_ctx, req_tmp_ctx, req_atts, _pending_sender_device)
		save_live_recovery_checkpoint(true)
	else:
		if mcp_agent != null:
			mcp_agent.clear_paused_state()
		begin_live_stream(text, "Отправка запроса...", "chat", req_atts, _pending_sender_device)
		var built: Dictionary = _build_chat_messages_for_llm(text, req_no_ctx, req_tmp_ctx, req_atts)
		var col_m: Dictionary = consume_pending_user_collapsed_meta()
		_pending_plain_chat = {
			"user_text": text,
			"attachments": saved_atts_meta,
			"user_ts": _pending_user_timestamp,
			"no_context": req_no_ctx,
			"temp_context": req_tmp_ctx,
			"est_prev_ctx": int(built["est_prev_ctx"]),
			"est_msg": int(built["est_msg"]),
			"messages": (built["messages"] as Array).duplicate(true),
			"overflow_retried": false,
			"action_collapsed_title": str(col_m.get("title", "")),
			"action_collapsed_body": str(col_m.get("body", "")),
			"sender_device": _pending_sender_device
		}
		save_live_recovery_checkpoint(true)
		api.send_chat(built["messages"], get_tree(), false)

func _submit_input() -> void:
	var text: String = ui["input_text_edit"].text.strip_edges()
	var cur_atts: Array = pending_attachments.duplicate(true)
	if text == "" and cur_atts.is_empty():
		return
	if slash_popup != null and slash_popup.is_open:
		slash_popup.close()

	if slash_manager != null and cur_atts.is_empty():
		var parsed_slash: Dictionary = SlashCommandManager.parse_slash_input(text)
		if bool(parsed_slash.get("is_slash", false)):
			var cmd_name: String = str(parsed_slash.get("name", ""))
			var cmd_args: String = str(parsed_slash.get("args", ""))
			var resolved: Dictionary = slash_manager.resolve_command(cmd_name)
			if not resolved.is_empty():
				if is_generating and not bool(resolved.get("allow_while_generating", false)):
					show_toast("Дождитесь завершения генерации или введите /stop")
					return
				ui["input_text_edit"].text = ""
				_on_input_text_changed()
				_execute_slash_command(resolved, cmd_args)
				return
			ui["input_text_edit"].text = ""
			_on_input_text_changed()
			_append_system_notice_to_chat("Команда /" + cmd_name, "Неизвестная команда **/%s**.\n\nВведите `/help` чтобы посмотреть все доступные команды, или `/commands` чтобы настроить свои." % cmd_name)
			return

	# В режиме клиента отправляем сообщение напрямую на удалённый сервер
	if remote_manager != null and remote_manager.client_active:
		ui["input_text_edit"].text = ""
		_on_input_text_changed()
		var my_cli_dev: String = RemoteHostManager.get_default_device_name()
		_remote_client_follow_bottom = true
		ui["_restore_scroll_from_bottom"] = 0.0
		if not is_generating:
			_remote_optimistic_user_text = text
			_remote_last_live_user_text = text
			_remote_last_live_text = ""
			_remote_last_live_status = "📤 Отправка на хост..."
			_remote_last_live_thinking = ""
			_remote_last_live_traces_sig = ""
			_remote_last_live_step_idx = -1
			clear_live_stream()
			ui.erase("_keep_scroll_for_next_live_card")
			begin_live_stream(text, "📤 Отправка на хост...", "chat", [], my_cli_dev)
			show_toast("📡 Отправлено на сервер %s" % remote_manager.client_device_name)
		else:
			show_toast("⏳ Добавлено в очередь на %s" % remote_manager.client_device_name)
		remote_manager.client_send_action("send_chat", {"text": text, "sender_device": my_cli_dev})
		return

	# В режиме игры/песочницы при пустом тексте требуется хотя бы 1 поддерживаемый файл
	if story.current_mode == "game" and text == "" and not FileAttachmentManager.has_any_supported_attachment(cur_atts):
		show_toast("Прикреплённые файлы не поддерживаются текущей моделью — добавьте текст или поддерживаемый файл")
		return

	ui["input_text_edit"].text = ""
	pending_attachments.clear()
	_rebuild_pending_attachments_ui()
	_on_input_text_changed()

	# В чате, если отправлены только неподдерживаемые файлы без текста — сразу фиксируем их в ленте без вызова ИИ
	if story.current_mode == "chat" and text == "" and not cur_atts.is_empty() and not FileAttachmentManager.has_any_supported_attachment(cur_atts):
		_append_unsupported_only_files_entry(cur_atts, _format_now_timestamp())
		return

	if is_generating:
		var cur_m: String = story.current_mode
		var t_kind: String = "chat"
		if cur_m == "game":
			if sandbox_manager != null and sandbox_manager.is_active:
				t_kind = "sandbox_edit"
			elif not quest.is_game_active:
				t_kind = "sandbox_new"
			else:
				t_kind = "game_choice"
		_enqueue_request(cur_m, t_kind, text, no_context_mode, temp_context_mode, cur_atts)
		return

	if story.current_mode == "game":
		if not quest.is_game_active and not sandbox_manager.is_active:
			_launch_sandbox_request("sandbox_new", text, no_context_mode, cur_atts)
		elif sandbox_manager.is_active:
			_launch_sandbox_request("sandbox_edit", text, no_context_mode, cur_atts)
		else:
			handle_choice(text, cur_atts)
	else:
		_launch_chat_request(text, no_context_mode, temp_context_mode, "", cur_atts)

func handle_choice(choice_text: String, req_atts: Array = []) -> void:
	if quest.is_game_over: return
	if is_generating:
		_enqueue_request("game", "game_choice", choice_text, false, false, req_atts)
		return

	if prison_demo != null and prison_demo.is_active:
		var demo_res: Dictionary = prison_demo.handle_choice(choice_text, quest)
		if bool(demo_res.get("handled", false)):
			var d_narr: String = str(demo_res.get("narration", ""))
			var d_deltas_var: Variant = demo_res.get("deltas", [])
			if d_deltas_var is Array and (d_deltas_var as Array).size() > 0:
				var d_parts: PackedStringArray = PackedStringArray()
				for dv in (d_deltas_var as Array):
					d_parts.append(str(dv))
				d_narr += "\n\n[color=#38bdf8]📊 " + " · ".join(d_parts) + "[/color]"
			if bool(demo_res.get("is_ending", false)):
				var end_win: bool = bool(demo_res.get("victory", false))
				var end_ttl: String = str(demo_res.get("ending_title", ""))
				var end_rsn: String = str(demo_res.get("ending_reason", ""))
				d_narr += GameStyle.format_game_over(end_win, (end_ttl + " — " + end_rsn) if end_ttl != "" else end_rsn)
			story.add_story_entry(choice_text, d_narr, "", {}, "⛓️ Эталонный квест (офлайн) | 0.0s | 0 tok", "offline", "офлайн")
			update_character_ui()
			story.dynamic_game_choices = prison_demo.get_location_choices(quest)
			ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
			if ui.has("choices_scroll"): ui["choices_scroll"].visible = true
			ui["choices_container"].visible = true
			append_latest_narrative_entry()
			_trigger_auto_save()
			return

	var act_res = quest.execute_action(choice_text)
	if act_res.get("found", false):
		var narr = act_res["narration"]
		if act_res.get("is_ending", false):
			narr += GameStyle.format_game_over(act_res.get("victory", false), "Цель кампании достигнута!" if act_res.get("victory", false) else "Ваша история завершилась поражением.")
		story.add_story_entry(choice_text, narr, "", {}, "🤖 Скрипт | 0.0s | 0 tok", api.model_name, "офлайн")
		update_character_ui()
		story.dynamic_game_choices = quest.generate_location_choices()
		ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
		if ui.has("choices_scroll"): ui["choices_scroll"].visible = true
		ui["choices_container"].visible = true
		append_latest_narrative_entry()
		story.check_and_trigger_world_expansion(get_tree())
		_trigger_auto_save()
		return

	var matched_conn: String = ""
	var low_choice: String = CommonStyle.strip_entity_tags(choice_text).strip_edges().to_lower()
	for c_raw in quest.get_connections():
		var c_str: String = str(c_raw)
		if low_choice == c_str.to_lower() or low_choice == ("перейти в " + c_str.to_lower()) or low_choice == RuDeclension.format_move_label(c_str).to_lower():
			matched_conn = c_str
			break
	if matched_conn != "" or choice_text.begins_with("Перейти в "):
		var target_loc: String = matched_conn if matched_conn != "" else choice_text.replace("Перейти в ", "").strip_edges()
		var move_res = quest.try_move(target_loc)
		var narr = move_res.get("narration", "Вы переходите в [локация: " + target_loc + "].") if move_res is Dictionary else ""
		if move_res is Dictionary and move_res.get("is_ending", false):
			narr += GameStyle.format_game_over(move_res.get("victory", false), "Цель кампании достигнута!" if move_res.get("victory", false) else "Ваша история завершилась поражением.")
		story.add_story_entry(choice_text, narr, "", {}, "🤖 Топология | 0.0s | 0 tok", api.model_name, "офлайн")
		update_character_ui()
		story.dynamic_game_choices = quest.generate_location_choices()
		ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
		if ui.has("choices_scroll"): ui["choices_scroll"].visible = true
		ui["choices_container"].visible = true
		append_latest_narrative_entry()
		story.check_and_trigger_world_expansion(get_tree())
		_trigger_auto_save()
		return

	_active_gen_mode = "game"
	_active_gen_kind = "game_choice"
	_active_gen_action = choice_text
	_pending_user_timestamp = _format_now_timestamp()
	set_ui_locked(true)
	ui["live_thinking_box"].clear()
	var game_prompt_choice: String = choice_text
	if not req_atts.is_empty():
		var att_blk_g: String = FileAttachmentManager.build_text_attachments_block(req_atts)
		if att_blk_g != "":
			game_prompt_choice = (choice_text + "\n\n" + att_blk_g) if choice_text != "" else att_blk_g
	begin_live_stream(choice_text, "Мастер готовит ход...", "game", req_atts)
	active_pending_task = {"type": "game_action", "content": choice_text}
	_trigger_auto_save()
	var prev_m_g: String = story.current_mode
	if prev_m_g != "game":
		story.current_mode = "game"
	story.send_player_choice(game_prompt_choice, get_tree())
	if prev_m_g != "game":
		story.current_mode = prev_m_g

func _extract_partial_game_narrative(raw_text: String) -> String:
	var cleaned: String = NarrativeManager.heal_partial_markdown(raw_text)
	if cleaned == "":
		return ""
	if cleaned.begins_with("{") or cleaned.find("\"narrative\"") != -1:
		var re_n: RegEx = RegEx.create_from_string("(?s)\"narrative\"\\s*:\\s*\"((?:\\\\.|[^\"\\\\])*)")
		var m: RegExMatch = re_n.search(cleaned)
		if m != null:
			var extracted: String = m.get_string(1).replace("\\n", "\n").replace("\\\"", "\"").replace("\\\\", "\\").strip_edges()
			if extracted != "":
				return NarrativeManager.heal_partial_markdown(extracted)
		return ""
	return cleaned

func _on_stream_canceled(partial_narrative: String, partial_thinking: String, stats_data: Dictionary) -> void:
	if _think_loop_aborted:
		_think_loop_aborted = false
		_think_loop_buf = ""
		_think_loop_last_check_len = 0
		if _think_loop_retries < 2 and mcp_agent != null and mcp_agent.is_active() and mcp_agent.has_method("retry_after_reasoning_loop"):
			_think_loop_retries += 1
			show_toast("🔄 Размышления модели зациклились — перезапускаю шаг кратко")
			var lp_nar: String = partial_narrative if partial_narrative.strip_edges() != "" else _live_stream_text
			var lp_th: String = partial_thinking.strip_edges()
			if lp_th == "" and ui.has("live_thinking_box") and ui["live_thinking_box"] is RichTextLabel:
				lp_th = (ui["live_thinking_box"] as RichTextLabel).get_parsed_text().strip_edges()
				if _live_thinking_pending.strip_edges() != "":
					lp_th = (lp_th + _live_thinking_pending).strip_edges()
			if bool(mcp_agent.call("retry_after_reasoning_loop", lp_nar, lp_th, stats_data)):
				return
	active_pending_task.clear()
	_stop_holding = false
	_stop_hold_elapsed = 0.0
	var origin_mode: String = _active_gen_mode if _active_gen_mode != "" else story.current_mode
	var origin_action: String = _active_gen_action
	_active_gen_mode = ""
	_active_gen_kind = ""
	_active_gen_action = ""

	if sandbox_manager != null and sandbox_manager.is_generating_game:
		sandbox_manager.on_stream_canceled(partial_narrative)
		clear_live_stream()
		set_ui_locked(false)
		update_smartbar_ui()
		_trigger_auto_save()
		if _clear_queue_on_cancel:
			_clear_queue_on_cancel = false
			request_queue.clear()
			_refresh_queue_placeholders_ui()
		else:
			call_deferred("_dispatch_next_queued_request")
		return

	var pc_copy: Dictionary = _pending_plain_chat.duplicate(true)
	_pending_plain_chat.clear()
	var agent_snap: Dictionary = {}
	if mcp_agent != null and (mcp_agent.is_active() or mcp_agent.is_paused()):
		agent_snap = mcp_agent.cancel_by_user()

	var part_raw: String = partial_narrative if partial_narrative.strip_edges() != "" else _live_stream_text
	if part_raw.strip_edges() == "" and agent_snap.has("partial_narrative"):
		part_raw = str(agent_snap.get("partial_narrative", ""))

	var part_think: String = partial_thinking.strip_edges()
	var live_th_box: String = (ui["live_thinking_box"] as RichTextLabel).get_parsed_text().strip_edges() if (ui.has("live_thinking_box") and ui["live_thinking_box"] is RichTextLabel) else ""
	if _live_thinking_pending.strip_edges() != "":
		live_th_box = (live_th_box + _live_thinking_pending).strip_edges()
	if part_think == "":
		part_think = live_th_box
	if agent_snap.has("thinking") and str(agent_snap.get("thinking", "")).strip_edges() != "":
		var snap_th: String = str(agent_snap.get("thinking", "")).strip_edges()
		if part_think == "":
			part_think = snap_th
		elif not part_think.begins_with(snap_th):
			part_think = (snap_th + "\n\n" + part_think).strip_edges()

	clear_live_stream()

	if origin_mode == "chat":
		var already_u_comm: bool = bool(agent_snap.get("user_bubble_committed", false))
		var u_txt: String = str(agent_snap.get("user_text", "")).strip_edges() if already_u_comm else str(pc_copy.get("user_text", agent_snap.get("user_text", origin_action))).strip_edges()
		if not already_u_comm and u_txt == "":
			u_txt = story.pending_user_action.strip_edges()
		var u_ts: String = (str(agent_snap.get("user_timestamp", "")) if u_txt != "" else "") if already_u_comm else str(pc_copy.get("user_ts", agent_snap.get("user_timestamp", _pending_user_timestamp))).strip_edges()
		var c_no_ctx: bool = bool(pc_copy.get("no_context", agent_snap.get("no_context", no_context_mode)))
		var c_tmp_ctx: bool = bool(pc_copy.get("temp_context", agent_snap.get("temp_context", temp_context_mode)))
		var c_traces: Array = []
		if agent_snap.has("traces") and agent_snap["traces"] is Array:
			c_traces = (agent_snap["traces"] as Array).duplicate(true)
		var healed: String = NarrativeManager.heal_partial_markdown(part_raw)
		var has_real_content: bool = (healed != "") or (not c_traces.is_empty())
		var final_nar: String = ""
		if has_real_content:
			final_nar = healed + "\n\n> ⏹️ _Ответ остановлен пользователем_"
		elif part_think != "":
			final_nar = "> ⏹️ _Ответ остановлен пользователем на этапе размышлений_"
		else:
			final_nar = "> ⏹️ _Генерация остановлена пользователем до начала ответа_"
		var c_tok: int = int(stats_data.get("content_tokens", 0)) + int(agent_snap.get("acc_content_tokens", 0))
		var th_tok: int = int(stats_data.get("thinking_tokens", 0)) + int(agent_snap.get("acc_thinking_tokens", 0))
		var tot_out: int = maxi(c_tok + th_tok, int(stats_data.get("total_tokens", 0)))
		story.chat_tokens += tot_out
		var merged_stats: Dictionary = stats_data.duplicate(true)
		merged_stats["content_tokens"] = c_tok
		merged_stats["thinking_tokens"] = th_tok
		merged_stats["total_tokens"] = tot_out
		merged_stats["canceled_by_user"] = true
		var c_atts_var: Variant = pc_copy.get("attachments", agent_snap.get("attachments", []))
		var c_atts: Array = (c_atts_var as Array).duplicate(true) if c_atts_var is Array else []
		var c_is_sys: bool = bool(agent_snap.get("user_is_system", false))
		var entry_c: Dictionary = {
			"action": u_txt,
			"attachments": c_atts,
			"user_timestamp": u_ts if u_ts != "" else _format_now_timestamp(),
			"narrative": final_nar,
			"timestamp": _format_now_timestamp(),
			"thinking": part_think,
			"thinking_expanded": false,
			"mcp_calls": c_traces,
			"stats": merged_stats,
			"stopped_by_user": true,
			"model": api.model_name if api != null else "",
			"address": api.base_url if api != null else "",
			"user_in_context": (not c_is_sys) and (not c_no_ctx) and (not c_tmp_ctx),
			"assistant_in_context": has_real_content and (not c_no_ctx) and (not c_tmp_ctx),
			"user_temp_context": (not c_is_sys) and c_tmp_ctx,
			"assistant_temp_context": has_real_content and c_tmp_ctx
		}
		if c_is_sys:
			entry_c["is_system_trigger"] = true
			var c_col_t: String = str(agent_snap.get("action_collapsed_title", "")).strip_edges()
			var c_col_b: String = str(agent_snap.get("action_collapsed_body", ""))
			if c_col_t != "":
				entry_c["action_collapsed_title"] = c_col_t
				entry_c["action_collapsed_body"] = c_col_b
		var c_sdev: String = str(pc_copy.get("sender_device", _pending_sender_device)).strip_edges()
		if c_sdev != "" and not c_is_sys:
			entry_c["sender_device"] = c_sdev
		story.chat_story_log.append(entry_c)
		clear_live_recovery_checkpoint()
		_pending_user_timestamp = ""
		_pending_sender_device = ""
		story.pending_user_action = ""
		if not c_no_ctx and not c_tmp_ctx:
			_recalculate_chat_context_tokens()
		update_smartbar_ui()
		if story.current_mode == "chat":
			append_latest_narrative_entry()
		else:
			NarrativeManager.invalidate_mode_cache(ui, "chat")
		set_ui_locked(false)
		_trigger_auto_save()
	else:
		var g_act: String = origin_action if origin_action != "" else story.pending_user_action
		var healed_g: String = _extract_partial_game_narrative(part_raw)
		var final_g: String = (healed_g + "\n\n> ⏹️ _Ход остановлен пользователем_") if healed_g != "" else "> ⏹️ _Генерация хода остановлена пользователем_"
		var g_entry: Dictionary = {
			"action": g_act,
			"user_timestamp": _pending_user_timestamp if _pending_user_timestamp != "" else _format_now_timestamp(),
			"narrative": final_g,
			"thinking": part_think,
			"thinking_expanded": false,
			"stats": stats_data,
			"stopped_by_user": true,
			"timestamp": _format_now_timestamp(),
			"model": api.model_name if api != null else "",
			"address": api.base_url if api != null else ""
		}
		story.game_story_log.append(g_entry)
		_pending_user_timestamp = ""
		story.pending_user_action = ""
		update_smartbar_ui()
		if story.current_mode == "game":
			append_latest_narrative_entry()
		else:
			NarrativeManager.invalidate_mode_cache(ui, "game")
		set_ui_locked(false)
		_trigger_auto_save()

	if _clear_queue_on_cancel:
		_clear_queue_on_cancel = false
		request_queue.clear()
		_interrupt_promote_id = ""
		_refresh_queue_placeholders_ui()
	elif not (_pending_post_agent_action in ["exit_project", "enter_project"]):
		call_deferred("_dispatch_next_queued_request")

func _on_stream_finished(narrative: String, thinking: String, stats_data: Dictionary) -> void:
	active_pending_task.clear()
	var origin_mode: String = _active_gen_mode if _active_gen_mode != "" else story.current_mode
	if vendor_manager != null and api != null:
		vendor_manager.set_model_status(vendor_manager.active_vendor_id, api.model_name, "ok")
	if api != null and (api.detect_provider() == "ollama" or ApiClient.is_local_host(str(api._parse_url(api.base_url).get("host", "")))):
		api.fetch_active_model_context_limit(get_tree())

	# Если ответ предназначался для генератора мини-игр песочницы
	if sandbox_manager and sandbox_manager.is_generating_game:
		sandbox_manager.on_stream_completed(narrative, thinking, stats_data)
		if not sandbox_manager.is_generating_game:
			_active_gen_mode = ""
			_active_gen_kind = ""
			_active_gen_action = ""
			set_ui_locked(false)
			if sandbox_manager.last_generation_ok:
				_notify_ai_event(SoundManager.SOUND_GAME_SCENE, "Игра «%s» сгенерирована и готова к запуску!" % sandbox_manager.current_game_title)
			else:
				_notify_ai_event(SoundManager.SOUND_ERROR, "Не удалось скомпилировать игру в песочнице.")
			call_deferred("_dispatch_next_queued_request")
		update_smartbar_ui()
		return

	if origin_mode == "chat" and mcp_agent != null and mcp_agent.is_active():
		_pending_plain_chat.clear()
		story.pending_user_action = ""
		mcp_agent.handle_turn(narrative, thinking, stats_data)
		if not mcp_agent.is_active():
			_active_gen_mode = ""
			_active_gen_kind = ""
			_active_gen_action = ""
		return

	_active_gen_mode = ""
	_active_gen_kind = ""
	_active_gen_action = ""

	if origin_mode == "chat" and not _pending_plain_chat.is_empty():
		var pc: Dictionary = _pending_plain_chat.duplicate(true)
		_pending_plain_chat.clear()
		clear_live_stream()
		var pc_no_ctx: bool = bool(pc.get("no_context", false))
		var pc_tmp_ctx: bool = bool(pc.get("temp_context", false))
		var est_prev: int = int(pc.get("est_prev_ctx", 0))
		var est_msg: int = int(pc.get("est_msg", 0))
		var api_prompt_tok: int = int(stats_data.get("prompt_tokens", 0))
		var total_in: int = api_prompt_tok if api_prompt_tok > 0 else (est_prev + est_msg)
		var msg_in: int = mini(total_in, est_msg)
		var prev_in: int = maxi(0, total_in - msg_in)
		var c_tok: int = int(stats_data.get("content_tokens", 0))
		var th_tok: int = int(stats_data.get("thinking_tokens", 0))
		var tot_out: int = int(stats_data.get("total_tokens", c_tok + th_tok))
		story.chat_tokens += tot_out
		var pc_atts_var: Variant = pc.get("attachments", [])
		var pc_atts: Array = (pc_atts_var as Array).duplicate(true) if pc_atts_var is Array else []
		var target_proj_dir: String = project_manager.active_project_dir if (project_manager != null and project_manager.is_active and not project_manager.is_plan_mode()) else ""
		var ctx_files: Array = FileAttachmentManager.collect_context_files_from_log(story.chat_story_log, pc_atts)
		var gen_res: Dictionary = FileAttachmentManager.extract_and_save_generated_files(narrative, target_proj_dir, ctx_files)
		var final_nar_text: String = str(gen_res.get("cleaned_text", narrative))
		var gen_files: Array = gen_res.get("files", []) if gen_res.get("files", []) is Array else []
		var entry: Dictionary = {
			"action": str(pc.get("user_text", "")),
			"attachments": pc_atts,
			"generated_files": gen_files,
			"user_timestamp": str(pc.get("user_ts", "")),
			"user_stats": {
				"prompt_tokens": total_in,
				"prev_context_tokens": prev_in,
				"message_tokens": msg_in
			},
			"narrative": final_nar_text,
			"timestamp": _format_now_timestamp(),
			"thinking": thinking,
			"thinking_expanded": false,
			"stats": stats_data,
			"model": api.model_name,
			"address": api.base_url,
			"user_in_context": (not pc_no_ctx) and (not pc_tmp_ctx),
			"assistant_in_context": (not pc_no_ctx) and (not pc_tmp_ctx),
			"user_temp_context": pc_tmp_ctx,
			"assistant_temp_context": pc_tmp_ctx
		}
		if str(pc.get("action_collapsed_title", "")) != "":
			entry["action_collapsed_title"] = str(pc.get("action_collapsed_title", ""))
			entry["action_collapsed_body"] = str(pc.get("action_collapsed_body", ""))
		var f_sdev: String = str(pc.get("sender_device", _pending_sender_device)).strip_edges()
		if f_sdev != "":
			entry["sender_device"] = f_sdev
		story.chat_story_log.append(entry)
		_pending_user_timestamp = ""
		_pending_sender_device = ""
		if not pc_no_ctx and not pc_tmp_ctx:
			_recalculate_chat_context_tokens()
		update_smartbar_ui()
		if story.current_mode == "chat":
			append_latest_narrative_entry()
		else:
			NarrativeManager.invalidate_mode_cache(ui, "chat")
			show_toast("💬 Ответ в Чате готов")
		set_ui_locked(false)
		if not gen_files.is_empty():
			show_toast("Сохранено сгенерированных файлов: %d" % gen_files.size())
		var pc_has_think: bool = thinking.strip_edges() != "" or th_tok > 0
		clear_live_recovery_checkpoint()
		_notify_ai_event(SoundManager.SOUND_CHAT_THINKING if pc_has_think else SoundManager.SOUND_CHAT_REPLY, final_nar_text)
		_trigger_auto_save()
		if not pc_no_ctx and not pc_tmp_ctx:
			call_deferred("_maybe_auto_compress_context")
		call_deferred("_dispatch_next_queued_request")
		return

	clear_live_stream()
	var prev_view_mode: String = story.current_mode
	var bg_mode_swap: bool = (origin_mode != prev_view_mode)
	if bg_mode_swap:
		_suppress_story_entry_signal = true
		story.current_mode = origin_mode
	var result = story.handle_stream_completed(narrative, thinking, stats_data, ui["setting_text_edit"].text)
	_stamp_latest_log_entry(_pending_user_timestamp)
	_pending_user_timestamp = ""
	if bg_mode_swap:
		story.current_mode = prev_view_mode
		_suppress_story_entry_signal = false
		NarrativeManager.invalidate_mode_cache(ui, origin_mode)
	update_smartbar_ui()

	if result.has("blueprint_applied"):
		update_character_ui()
		ui["map_view"].root_loc = result["start_loc"]
		ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
		if story.current_mode == "game":
			if ui.has("welcome_scroll"): ui["welcome_scroll"].visible = false
			if ui.has("welcome_panel"): ui["welcome_panel"].visible = false
			if ui.has("messages_scroll"): ui["messages_scroll"].visible = true
			if ui.has("choices_scroll"): ui["choices_scroll"].visible = true
			if ui.has("choices_container"): ui["choices_container"].visible = true
		else:
			show_toast("🗺️ Кампания в Игре готова")
		set_ui_locked(false)
		refresh_choices()
		_notify_ai_event(SoundManager.SOUND_GAME_SCENE, narrative)
		_trigger_auto_save()
		call_deferred("_dispatch_next_queued_request")
		return

	if result.has("turn_applied"):
		update_character_ui()
		ui["map_view"].update_data(quest.world_graph, quest.current_location, quest.visited_locations, quest.revealed_locations)
		if story.current_mode == "game":
			if ui.has("choices_scroll"): ui["choices_scroll"].visible = true
			ui["choices_container"].visible = true
		else:
			show_toast("🎭 Ход в Игре готов")
		set_ui_locked(false)
		refresh_choices()
		_notify_ai_event(SoundManager.SOUND_GAME_SCENE, narrative)
		story.check_and_trigger_world_expansion(get_tree())
		_trigger_auto_save()
		call_deferred("_dispatch_next_queued_request")
		return

	if not bg_mode_swap:
		append_latest_narrative_entry()
	else:
		show_toast("💬 Ответ в Чате готов" if origin_mode == "chat" else "🎭 Ход в Игре готов")
	set_ui_locked(false)
	if origin_mode == "chat":
		var fb_has_think: bool = thinking.strip_edges() != "" or int(stats_data.get("thinking_tokens", 0)) > 0
		_notify_ai_event(SoundManager.SOUND_CHAT_THINKING if fb_has_think else SoundManager.SOUND_CHAT_REPLY, narrative)
	else:
		_notify_ai_event(SoundManager.SOUND_GAME_SCENE, narrative)
	_trigger_auto_save()
	call_deferred("_dispatch_next_queued_request")

func _on_stream_error(msg: String) -> void:
	var err_origin_mode: String = _active_gen_mode if _active_gen_mode != "" else story.current_mode
	if not (sandbox_manager and sandbox_manager.is_generating_game) and err_origin_mode == "chat" and mcp_agent != null and mcp_agent.is_active() and mcp_agent.has_method("can_auto_retry_stream_error") and bool(mcp_agent.call("can_auto_retry_stream_error", msg)):
		_tray_has_error = false
		var retry_p_th: String = (ui["live_thinking_box"] as RichTextLabel).get_parsed_text().strip_edges() if (ui.has("live_thinking_box") and ui["live_thinking_box"] is RichTextLabel) else ""
		if _live_thinking_pending.strip_edges() != "":
			retry_p_th = (retry_p_th + _live_thinking_pending).strip_edges()
		mcp_agent.call("retry_after_stream_error", msg, _live_stream_text.strip_edges(), retry_p_th)
		return
	active_pending_task.clear()
	_active_gen_mode = ""
	_active_gen_kind = ""
	_active_gen_action = ""
	_tray_has_error = true
	_tray_has_unread_response = false
	_notify_ai_event(SoundManager.SOUND_ERROR, msg)
	if vendor_manager != null and api != null:
		if "HTTP 429" in msg or "HTTP 402" in msg or "FreeUsageLimitError" in msg or "FREE_LIMIT" in msg:
			vendor_manager.set_model_status(vendor_manager.active_vendor_id, api.model_name, "limit")
		elif "HTTP 401" in msg or "HTTP 403" in msg or "HTTP 404" in msg or "ModelNotFoundError" in msg:
			vendor_manager.set_model_status(vendor_manager.active_vendor_id, api.model_name, "unavailable")
		if model_switcher != null and model_switcher.is_open:
			model_switcher.refresh_list()
	var pc_copy: Dictionary = _pending_plain_chat.duplicate(true)
	_pending_plain_chat.clear()
	var err_action: String = str(pc_copy.get("user_text", "")).strip_edges()
	var err_ts: String = str(pc_copy.get("user_ts", _pending_user_timestamp)).strip_edges()
	var err_no_ctx: bool = bool(pc_copy.get("no_context", no_context_mode))
	var err_tmp_ctx: bool = bool(pc_copy.get("temp_context", temp_context_mode))
	var interrupted_snap: Dictionary = {}
	if mcp_agent != null:
		if mcp_agent.has_method("export_interrupted_snapshot"):
			interrupted_snap = mcp_agent.export_interrupted_snapshot()
		if err_action == "" and mcp_agent.has_method("get_pending_user_text"):
			err_action = str(mcp_agent.call("get_pending_user_text")).strip_edges()
		if err_ts == "" and mcp_agent.has_method("get_pending_user_timestamp"):
			err_ts = str(mcp_agent.call("get_pending_user_timestamp")).strip_edges()
		mcp_agent.on_stream_error()
	if err_action == "":
		err_action = str(interrupted_snap.get("user_text", story.pending_user_action)).strip_edges()
	if err_ts == "":
		err_ts = str(interrupted_snap.get("user_timestamp", "")).strip_edges()
	var partial_text: String = _live_stream_text.strip_edges()
	var partial_think: String = (ui["live_thinking_box"] as RichTextLabel).get_parsed_text().strip_edges() if (ui.has("live_thinking_box") and ui["live_thinking_box"] is RichTextLabel) else ""
	if _live_thinking_pending.strip_edges() != "":
		partial_think = (partial_think + _live_thinking_pending).strip_edges()
	if partial_text == "" and interrupted_snap.has("partial_narrative"):
		partial_text = str(interrupted_snap.get("partial_narrative", "")).strip_edges()
	if interrupted_snap.has("thinking") and str(interrupted_snap.get("thinking", "")).strip_edges() != "":
		var snap_err_th: String = str(interrupted_snap.get("thinking", "")).strip_edges()
		if partial_think == "":
			partial_think = snap_err_th
		elif not partial_think.begins_with(snap_err_th) and not snap_err_th.ends_with(partial_think):
			partial_think = snap_err_th + "\n\n" + partial_think
	var interrupted_mcp_calls: Array = []
	if interrupted_snap.has("mcp_calls") and interrupted_snap["mcp_calls"] is Array and not (interrupted_snap["mcp_calls"] as Array).is_empty():
		interrupted_mcp_calls = (interrupted_snap["mcp_calls"] as Array).duplicate(true)
	elif interrupted_snap.has("traces") and interrupted_snap["traces"] is Array and not (interrupted_snap["traces"] as Array).is_empty():
		interrupted_mcp_calls = (interrupted_snap["traces"] as Array).duplicate(true)
	clear_live_stream()

	if sandbox_manager and sandbox_manager.is_generating_game:
		sandbox_manager.on_stream_error(msg)
		set_ui_locked(false)
		call_deferred("_dispatch_next_queued_request")
		return

	if err_origin_mode == "chat":
		var healed_err_part: String = NarrativeManager.heal_partial_markdown(partial_text)
		var quoted_msg: String = "> " + msg.strip_edges().replace("\n", "\n> ")
		var err_block: String = "> ❌ **Ошибка обращения к модели:**\n" + quoted_msg
		var combined_nar: String = (healed_err_part + "\n\n> ⚠️ **Ответ прерван:**\n" + err_block) if healed_err_part != "" else err_block
		var err_atts: Array = []
		if pc_copy.has("attachments") and pc_copy["attachments"] is Array:
			err_atts = (pc_copy["attachments"] as Array).duplicate(true)
		elif interrupted_snap.has("attachments") and interrupted_snap["attachments"] is Array:
			err_atts = (interrupted_snap["attachments"] as Array).duplicate(true)
		var err_stats: Dictionary = {}
		var acc_ct: int = int(interrupted_snap.get("acc_content_tokens", 0))
		var acc_th: int = int(interrupted_snap.get("acc_thinking_tokens", 0))
		var acc_tot: int = maxi(acc_ct + acc_th, int(interrupted_snap.get("acc_total_tokens", 0)))
		var acc_time: float = float(interrupted_snap.get("acc_total_time", 0.0))
		if acc_tot > 0 or acc_time > 0.0 or not interrupted_mcp_calls.is_empty():
			err_stats = {
				"content_tokens": acc_ct,
				"thinking_tokens": acc_th,
				"total_tokens": acc_tot,
				"total_time": acc_time,
				"thinking_time": float(interrupted_snap.get("acc_thinking_time", 0.0)),
				"content_time": float(interrupted_snap.get("acc_content_time", 0.0)),
				"agent_steps": int(interrupted_snap.get("acc_steps", 1))
			}
			story.chat_tokens += acc_tot
		var e_is_sys: bool = bool(interrupted_snap.get("user_is_system", false))
		var err_entry: Dictionary = {
			"action": err_action,
			"attachments": FileAttachmentManager.strip_heavy_fields_for_history(err_atts),
			"user_timestamp": err_ts if err_ts != "" else _format_now_timestamp(),
			"narrative": combined_nar,
			"thinking": partial_think,
			"mcp_calls": interrupted_mcp_calls,
			"stats": err_stats,
			"interrupted_error": true,
			"timestamp": _format_now_timestamp(),
			"model": api.model_name if api != null else "",
			"address": api.base_url if api != null else "",
			"user_in_context": (not e_is_sys) and (not bool(interrupted_snap.get("user_bubble_committed", false)) or err_action != "") and (not err_no_ctx) and (not err_tmp_ctx),
			"assistant_in_context": ((healed_err_part != "") or (not interrupted_mcp_calls.is_empty())) and (not err_no_ctx) and (not err_tmp_ctx),
			"user_temp_context": (not e_is_sys) and (not bool(interrupted_snap.get("user_bubble_committed", false)) or err_action != "") and err_tmp_ctx,
			"assistant_temp_context": ((healed_err_part != "") or (not interrupted_mcp_calls.is_empty())) and err_tmp_ctx
		}
		if e_is_sys:
			err_entry["is_system_trigger"] = true
			var e_col_t: String = str(interrupted_snap.get("action_collapsed_title", "")).strip_edges()
			var e_col_b: String = str(interrupted_snap.get("action_collapsed_body", ""))
			if e_col_t != "":
				err_entry["action_collapsed_title"] = e_col_t
				err_entry["action_collapsed_body"] = e_col_b
		var e_sdev: String = str(pc_copy.get("sender_device", _pending_sender_device)).strip_edges()
		if e_sdev != "" and not e_is_sys:
			err_entry["sender_device"] = e_sdev
		story.chat_story_log.append(err_entry)
		clear_live_recovery_checkpoint()
		_ctx_stats_frame = -1
		_pending_user_timestamp = ""
		_pending_sender_device = ""
		story.pending_user_action = ""
		if not err_no_ctx and not err_tmp_ctx:
			_recalculate_chat_context_tokens()
		update_smartbar_ui()
		if story.current_mode == "chat":
			append_latest_narrative_entry()
		else:
			NarrativeManager.invalidate_mode_cache(ui, "chat")
		set_ui_locked(false)
		_trigger_auto_save()
		call_deferred("_dispatch_next_queued_request")
		return

	var game_err_block: String = "[color=#f87171]❌ Ошибка обращения к модели:\n" + msg + "[/color]"
	var game_combined: String = (NarrativeManager.heal_partial_markdown(partial_text) + "\n\n[color=#fbbf24]⚠️ Ответ прерван:[/color]\n" + game_err_block) if partial_text != "" else game_err_block
	var prev_em: String = story.current_mode
	if prev_em != "game":
		_suppress_story_entry_signal = true
		story.current_mode = "game"
	story.add_story_entry(err_action, game_combined)
	_stamp_latest_log_entry(_pending_user_timestamp)
	if prev_em != "game":
		story.current_mode = prev_em
		_suppress_story_entry_signal = false
		NarrativeManager.invalidate_mode_cache(ui, "game")
	_pending_user_timestamp = ""
	story.pending_user_action = ""
	set_ui_locked(false)
	_trigger_auto_save()
	call_deferred("_dispatch_next_queued_request")

func _on_models_loaded(count: int, err: String) -> void:
	if count > 0:
		var ok_msg: String = ("🟢 **Список моделей обновлён (%d шт.)**" % count) if story.current_mode == "chat" else ("[color=#38bdf8]🟢 Список моделей обновлен (%d шт.)[/color]" % count)
		story.add_story_entry("", ok_msg)
		if api != null and api.has_method("fetch_active_model_context_limit"):
			api.fetch_active_model_context_limit(get_tree())
	else:
		_tray_has_error = true
		_update_tray_indicator()
		var fail_msg: String = ("> ❌ **Ошибка моделей от %s:**\n> %s" % [api.base_url, err.replace("\n", "\n> ")]) if story.current_mode == "chat" else ("[color=#f87171]❌ Ошибка моделей от %s:\n%s[/color]" % [api.base_url, err])
		story.add_story_entry("", fail_msg)

func _on_clear_mode_pressed() -> void:
	if remote_manager != null and remote_manager.client_active:
		remote_manager.client_send_action("clear_chat")
		return
	active_pending_task.clear()
	var kept_q: Array[Dictionary] = []
	for q_it in request_queue:
		if str(q_it.get("mode", "")) != story.current_mode:
			kept_q.append(q_it)
	request_queue = kept_q
	_refresh_queue_placeholders_ui()
	_tray_has_error = false
	_tray_has_unread_response = false
	_tray_unread_mode = ""
	_update_tray_indicator()
	if story.current_mode == "chat" and mcp_agent != null and (mcp_agent.is_paused() or mcp_agent.is_active()):
		mcp_agent.clear_paused_state()
	story.clear_current_log()
	if story.current_mode == "game":
		if sandbox_manager != null and sandbox_manager.is_active:
			sandbox_manager.close_sandbox()
		prison_demo.reset()
		layout.apply_mode_visibility("game", false, false, false)
	_trigger_auto_save()

func _on_save_quest_clicked() -> void:
	var p = quest.export_quest_file()
	if p != "": story.add_story_entry("", "[color=#2ecc71]💾 Сценарий сохранён в файл:\n%s[/color]" % p)

func _get_device_battery_info() -> Dictionary:
	var now_ms: int = Time.get_ticks_msec()
	var cached_ms: int = int(ui.get("_bat_cache_ms", -999999))
	if now_ms - cached_ms < 15000 and ui.has("_bat_cache_val") and ui["_bat_cache_val"] is Dictionary:
		return ui["_bat_cache_val"] as Dictionary
	var res: Dictionary = {"pct": -1, "charging": false}
	# Android (Godot 4.4+ / 4.7.2): AndroidRuntime -> BatteryManager с очисткой JNI-исключений
	if Engine.has_singleton("AndroidRuntime"):
		var ar: Variant = Engine.get_singleton("AndroidRuntime")
		if ar != null:
			var ctx: Variant = ar.call("getApplicationContext")
			JavaClassWrapper.get_exception()
			if ctx != null:
				var bm: Variant = ctx.call("getSystemService", "batterymanager")
				JavaClassWrapper.get_exception()
				if bm != null:
					var pct_val: int = int(bm.call("getIntProperty", 4))
					JavaClassWrapper.get_exception()
					if pct_val >= 0 and pct_val <= 100:
						var st_val: int = int(bm.call("getIntProperty", 6))
						JavaClassWrapper.get_exception()
						var is_chg: bool = (st_val == 2 or st_val == 5)
						res = {"pct": pct_val, "charging": is_chg}
	# Linux ноутбуки/устройства: /sys/class/power_supply/BAT*
	elif OS.get_name() == "Linux":
		for bat_dir in ["/sys/class/power_supply/BAT0", "/sys/class/power_supply/BAT1"]:
			var cap_p: String = bat_dir + "/capacity"
			if FileAccess.file_exists(cap_p):
				var f: FileAccess = FileAccess.open(cap_p, FileAccess.READ)
				if f != null:
					var pct_s: String = f.get_as_text().strip_edges()
					f.close()
					if pct_s.is_valid_int():
						var is_chg_l: bool = false
						var st_p: String = bat_dir + "/status"
						if FileAccess.file_exists(st_p):
							var fs: FileAccess = FileAccess.open(st_p, FileAccess.READ)
							if fs != null:
								var st_s: String = fs.get_as_text().strip_edges().to_lower()
								fs.close()
								is_chg_l = (st_s == "charging" or st_s == "full")
						res = {"pct": clampi(int(pct_s), 0, 100), "charging": is_chg_l}
						break
	ui["_bat_cache_ms"] = now_ms
	ui["_bat_cache_val"] = res
	return res

func _build_chat_messages_for_llm(user_text: String, bypass_context: bool, use_temp_context: bool = false, user_attachments: Array = []) -> Dictionary:
	var msgs: Array = [
		{"role": "system", "content": "Ты — толковый AI-ассистент. Отвечай на языке пользователя, используй Markdown и блоки кода с указанием языка.\n\n" + FileAttachmentManager.AI_FILE_GEN_PROMPT_HINT}
	]
	if use_temp_context:
		for entry_var in story.chat_story_log:
			if entry_var is Dictionary:
				var e_t: Dictionary = entry_var
				var act_t: String = str(e_t.get("action", "")).strip_edges()
				var nar_t: String = str(e_t.get("narrative", "")).strip_edges()
				var atts_t: Array = e_t.get("attachments", []) if e_t.get("attachments", []) is Array else []
				if bool(e_t.get("user_temp_context", false)) and (act_t != "" or FileAttachmentManager.has_any_supported_attachment(atts_t)):
					var um_t: Dictionary = {"role": "user", "content": act_t}
					if not atts_t.is_empty():
						um_t["attachments"] = atts_t
					msgs.append(um_t)
				if bool(e_t.get("assistant_temp_context", false)) and nar_t != "":
					if bool(e_t.get("is_summary", false)):
						msgs.append({"role": "system", "content": "Краткое резюме предыдущего диалога:\n" + nar_t})
					else:
						msgs.append({"role": "assistant", "content": nar_t})
	elif not bypass_context:
		for entry_var in story.chat_story_log:
			if entry_var is Dictionary:
				var e: Dictionary = entry_var
				var act_s: String = str(e.get("action", "")).strip_edges()
				var nar_s: String = str(e.get("narrative", "")).strip_edges()
				var atts_s: Array = e.get("attachments", []) if e.get("attachments", []) is Array else []
				var u_in: bool = bool(e.get("user_in_context", true))
				var a_in: bool = bool(e.get("assistant_in_context", true))
				if u_in and (act_s != "" or FileAttachmentManager.has_any_supported_attachment(atts_s)):
					var um_s: Dictionary = {"role": "user", "content": act_s}
					if not atts_s.is_empty():
						um_s["attachments"] = atts_s
					msgs.append(um_s)
				if a_in and nar_s != "":
					if bool(e.get("is_summary", false)):
						msgs.append({"role": "system", "content": "Краткое резюме предыдущего диалога:\n" + nar_s})
					else:
						msgs.append({"role": "assistant", "content": nar_s})
	var est_prev_ctx: int = 0 if (bypass_context and not use_temp_context) else ApiClient.estimate_messages_tokens(msgs)
	var cur_msg: Dictionary = {"role": "user", "content": user_text}
	if not user_attachments.is_empty():
		cur_msg["attachments"] = user_attachments
	var est_msg: int = ApiClient.estimate_messages_tokens([cur_msg])
	msgs.append(cur_msg)
	return {"messages": msgs, "est_prev_ctx": est_prev_ctx, "est_msg": est_msg}

func _recalculate_chat_context_tokens() -> void:
	var included_msgs: Array = []
	for entry_var in story.chat_story_log:
		if entry_var is Dictionary:
			var e: Dictionary = entry_var
			var act_s: String = str(e.get("action", "")).strip_edges()
			var nar_s: String = str(e.get("narrative", "")).strip_edges()
			if bool(e.get("user_in_context", true)) and act_s != "":
				included_msgs.append({"role": "user", "content": act_s})
			if bool(e.get("assistant_in_context", true)) and nar_s != "":
				included_msgs.append({"role": "assistant", "content": nar_s})
	story.chat_context_tokens = ApiClient.estimate_messages_tokens(included_msgs)

func _sync_compress_button_state() -> void:
	if settings_drawer == null or not settings_drawer.has_method("set_compress_context_state"):
		return
	var is_sb: bool = (story.current_mode == "game") and sandbox_manager != null and sandbox_manager.is_active
	var can_compress: bool = ((story.current_mode == "chat") or is_sb) and (not is_generating) and (not _is_compressing_context)
	var tip: String = "Сжать историю диалога в компактное резюме, сохранив ключевые факты"
	if story.current_mode == "game" and not is_sb:
		tip = "Сжатие контекста доступно только в режиме Чата и в Игровой песочнице (недоступно в текстовом квесте)"
	elif is_generating or _is_compressing_context:
		tip = "Дождитесь завершения текущей генерации"
	settings_drawer.set_compress_context_state(can_compress, tip)

func get_auto_compress_threshold_tokens() -> int:
	if settings_drawer == null or not settings_drawer.auto_compress_enabled:
		return 0
	var ctx_lim: int = _get_active_context_limit()
	var reserve_tok: int = clampi(int(float(ctx_lim) * 0.14), 4096, 12288)
	var safe_max: int = maxi(2048, ctx_lim - reserve_tok)
	if settings_drawer.auto_compress_mode == "tokens":
		return mini(safe_max, clampi(settings_drawer.auto_compress_tokens, 4000, 1000000))
	var pct: int = clampi(settings_drawer.auto_compress_percent, 30, 95)
	return mini(safe_max, maxi(2000, int(round(float(ctx_lim) * float(pct) / 100.0))))

func _maybe_auto_compress_context() -> void:
	if settings_drawer == null or not settings_drawer.auto_compress_enabled:
		return
	if is_generating or _is_compressing_context:
		return
	if mcp_agent != null and (mcp_agent.is_active() or mcp_agent.is_paused()):
		return
	if story == null or story.current_mode != "chat":
		return
	var log_sz: int = story.chat_story_log.size()
	if log_sz == 0 or log_sz == _last_auto_compress_log_size:
		return
	var threshold_tok: int = get_auto_compress_threshold_tokens()
	if threshold_tok <= 0:
		return
	var eff_ctx: int = story.chat_context_tokens
	var last_var: Variant = story.chat_story_log[log_sz - 1]
	if last_var is Dictionary:
		var le: Dictionary = last_var
		var ust: Variant = le.get("user_stats", {})
		if ust is Dictionary:
			var pt: int = int((ust as Dictionary).get("prompt_tokens", 0))
			var st_v: Variant = le.get("stats", {})
			var ot: int = int((st_v as Dictionary).get("content_tokens", 0)) if st_v is Dictionary else 0
			eff_ctx = maxi(eff_ctx, pt + ot)
	if eff_ctx < threshold_tok:
		return
	_last_auto_compress_log_size = log_sz
	_run_compress_context(true)

func _on_compress_context_requested() -> void:
	_run_compress_context(false)

func _run_compress_context(auto_triggered: bool = false) -> void:
	if is_generating or _is_compressing_context:
		if not auto_triggered:
			show_toast("Дождитесь завершения текущего запроса")
		return
	var is_sb: bool = (story.current_mode == "game") and sandbox_manager != null and sandbox_manager.is_active
	if story.current_mode == "game" and not is_sb:
		if not auto_triggered:
			show_toast("Сжатие контекста недоступно в текстовом квесте")
		return
	if is_sb:
		_is_compressing_context = true
		set_ui_locked(true)
		_sync_compress_button_state()
		ui["live_status_label"].text = "🗜️ Сжимаю контекст песочницы..."
		_set_live_status_color(true)
		var sb_res: Dictionary = await sandbox_manager.compress_context()
		_is_compressing_context = false
		set_ui_locked(false)
		_sync_compress_button_state()
		if bool(sb_res.get("ok", false)):
			story.game_context_tokens = int(sb_res.get("after", 0))
			update_smartbar_ui()
			_trigger_auto_save()
			show_toast("🗜️ Контекст песочницы сжат: %d → %d tok" % [int(sb_res.get("before", 0)), int(sb_res.get("after", 0))])
		elif not auto_triggered:
			show_toast(str(sb_res.get("reason", "Контекст песочницы уже компактный")))
		call_deferred("_dispatch_next_queued_request")
		return

	# Сжатие контекста Чата: собираем включённые в контекст сообщения
	# При автосжатии и наличии ≥3 активных ходов оставляем самый последний ход нетронутым для непрерывности работы
	var active_indices: Array[int] = []
	for idx_i in range(story.chat_story_log.size()):
		var entry_var: Variant = story.chat_story_log[idx_i]
		if entry_var is Dictionary:
			var e_chk: Dictionary = entry_var
			var has_u: bool = bool(e_chk.get("user_in_context", true)) and str(e_chk.get("action", "")).strip_edges() != ""
			var has_a: bool = bool(e_chk.get("assistant_in_context", true)) and str(e_chk.get("narrative", "")).strip_edges() != ""
			if has_u or has_a:
				active_indices.append(idx_i)
	var preserve_last_idx: int = -1
	if auto_triggered and active_indices.size() >= 3:
		preserve_last_idx = active_indices[active_indices.size() - 1]

	var ctx_lines: Array[String] = []
	var compress_indices: Array[int] = []
	var included_count: int = 0
	for idx_i in active_indices:
		if idx_i == preserve_last_idx:
			continue
		compress_indices.append(idx_i)
		var e: Dictionary = story.chat_story_log[idx_i]
		var act_s: String = str(e.get("action", "")).strip_edges()
		var nar_s: String = str(e.get("narrative", "")).strip_edges()
		if bool(e.get("user_in_context", true)) and act_s != "":
			ctx_lines.append("Пользователь: " + act_s)
			included_count += 1
		if bool(e.get("assistant_in_context", true)) and nar_s != "":
			ctx_lines.append("Ассистент: " + nar_s)
			included_count += 1
	if included_count < 2:
		if not auto_triggered:
			show_toast("Контекст чата уже компактный — сжимать нечего")
		return

	var before_tok: int = maxi(story.chat_context_tokens, ApiClient.estimate_tokens("\n".join(ctx_lines)))
	_is_compressing_context = true
	set_ui_locked(true)
	_sync_compress_button_state()
	ui["live_status_label"].text = "🗜️ Автосжатие контекста чата..." if auto_triggered else "🗜️ Сжимаю контекст чата..."
	_set_live_status_color(true)

	var compress_msgs: Array = [
		{"role": "system", "content": "Ты сжимаешь историю диалога для сохранения рабочей памяти (контекста). Составь плотное, точное и структурированное резюме на языке диалога: 1) цель и тема обсуждения; 2) все важные факты, пути файлов, числа, ID, имена, код/решения; 3) текущее состояние и открытые вопросы. Без воды."},
		{"role": "user", "content": "Сожми следующий контекст диалога:\n\n" + "\n\n".join(ctx_lines)}
	]
	var t0_c: int = Time.get_ticks_msec()
	var res: Dictionary = await api.send_chat_background_stream(
		compress_msgs,
		get_tree(),
		func(el: float, tok: int):
			if ui.has("live_status_label"):
				var pref: String = "🗜️ Автосжатие" if auto_triggered else "🗜️ Сжимаю контекст"
				ui["live_status_label"].text = "%s... (⏱️ %.1fs | 🔢 %d tok)" % [pref, el, tok],
		false
	)
	var dt_c: float = (Time.get_ticks_msec() - t0_c) / 1000.0
	_is_compressing_context = false

	if res.has("error") or str(res.get("content", "")).strip_edges() == "":
		_tray_has_error = true
		_tray_has_unread_response = false
		set_ui_locked(false)
		_sync_compress_button_state()
		show_toast("❌ Не удалось сжать контекст: " + str(res.get("error", "пустой ответ")))
		call_deferred("_dispatch_next_queued_request")
		return

	var summary_txt: String = str(res.get("content", "")).strip_edges()
	var sum_tok: int = int(res.get("tokens", ApiClient.estimate_tokens(summary_txt)))
	# Исключаем сжатые сообщения из контекста (не удаляя их из ленты!), а резюме включаем в контекст
	for c_idx in compress_indices:
		if c_idx >= 0 and c_idx < story.chat_story_log.size() and story.chat_story_log[c_idx] is Dictionary:
			(story.chat_story_log[c_idx] as Dictionary)["user_in_context"] = false
			(story.chat_story_log[c_idx] as Dictionary)["assistant_in_context"] = false

	var sum_entry: Dictionary = {
		"action": "",
		"narrative": summary_txt,
		"timestamp": _format_now_timestamp(),
		"thinking": "",
		"thinking_expanded": false,
		"stats": {
			"content_tokens": sum_tok,
			"content_time": dt_c,
			"thinking_tokens": 0,
			"thinking_time": 0.0,
			"total_tokens": sum_tok,
			"total_time": dt_c,
			"prompt_tokens": before_tok
		},
		"model": api.model_name,
		"address": api.base_url,
		"is_summary": true,
		"auto_compressed": auto_triggered,
		"user_in_context": false,
		"assistant_in_context": true
	}
	if preserve_last_idx >= 0 and preserve_last_idx <= story.chat_story_log.size():
		story.chat_story_log.insert(preserve_last_idx, sum_entry)
	else:
		story.chat_story_log.append(sum_entry)
	_last_auto_compress_log_size = story.chat_story_log.size()
	story.chat_tokens += sum_tok
	_recalculate_chat_context_tokens()
	set_ui_locked(false)
	_sync_compress_button_state()
	update_smartbar_ui()
	rebuild_narrative()
	_trigger_auto_save()
	var toast_pref: String = "🗜️ Автосжатие контекста" if auto_triggered else "🗜️ Контекст сжат"
	show_toast("%s: %d → %d tok" % [toast_pref, before_tok, story.chat_context_tokens])
	if auto_triggered and request_queue.is_empty() and story.current_mode == "chat" and not story.chat_story_log.is_empty():
		var last_i: int = story.chat_story_log.size() - 1
		var last_ev: Variant = story.chat_story_log[last_i]
		if last_ev is Dictionary:
			var last_ed: Dictionary = last_ev as Dictionary
			if bool(last_ed.get("interrupted_error", false)) and not bool(last_ed.get("auto_resumed_after_compress", false)):
				var last_n_low: String = str(last_ed.get("narrative", "")).to_lower()
				if last_n_low.contains("exceed_context_size") or last_n_low.contains("context") or last_n_low.contains("контекст"):
					last_ed["auto_resumed_after_compress"] = true
					call_deferred("resume_interrupted_entry", last_i)
					return
	call_deferred("_dispatch_next_queued_request")

func _format_compact_num(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (float(n) / 1000000.0)
	if n >= 1000:
		return "%.1fk" % (float(n) / 1000.0)
	return str(n)

func _get_active_context_limit() -> int:
	if api != null and api.has_method("get_model_context_limit"):
		var lim: int = int(api.call("get_model_context_limit"))
		if lim > 0:
			return lim
	return 128000

func _format_ctx_limit(n: int) -> String:
	match n:
		4096:
			return "4k"
		8192:
			return "8k"
		16384:
			return "16k"
		32768:
			return "32k"
		65536:
			return "64k"
		131072:
			return "128k"
		262144:
			return "256k"
		524288:
			return "512k"
		1048576:
			return "1M"
		2097152:
			return "2M"
	if n >= 1000000 and (n % 1000000 == 0 or n % 1048576 == 0):
		var m_val: int = int(roundf(float(n) / 1048576.0)) if n % 1048576 == 0 else (n / 1000000)
		return "%dM" % m_val
	if n >= 1024 and n % 1024 == 0:
		return "%dk" % (n / 1024)
	if n >= 1000 and n % 1000 == 0:
		return "%dk" % (n / 1000)
	return _format_compact_num(n)

func _format_tokens_summary(mode_tok: int, ctx_tok: int) -> String:
	var lim_str: String = _format_ctx_limit(_get_active_context_limit())
	return "🔢 %s tok · ctx %s/%s" % [_format_compact_num(mode_tok), _format_compact_num(ctx_tok), lim_str]

func _update_cutout_fade_texture(dark: bool) -> void:
	var fade_item: CanvasItem = ui.get("cutout_fade_bg", null) as CanvasItem
	var status_blur_item: CanvasItem = ui.get("cutout_status_blur_bg", null) as CanvasItem
	if fade_item == null and status_blur_item == null:
		return
	var dark_key: int = 1 if dark else 0
	var need_fade: bool = fade_item != null and (_cutout_fade_dark_cache != dark_key or fade_item.material == null)
	var need_status: bool = status_blur_item != null and (_cutout_fade_dark_cache != dark_key or status_blur_item.material == null)
	if not need_fade and not need_status:
		return
	_cutout_fade_dark_cache = dark_key
	var top_tint: Color = LayoutStyle.get_top_fade_tint(dark)
	if fade_item != null:
		fade_item.material = CommonStyle.create_progressive_blur_fade_material(
			top_tint,
			LayoutStyle.TOP_FADE_BLUR_PX,
			true,
			false
		)
	if status_blur_item != null:
		status_blur_item.material = CommonStyle.create_progressive_blur_fade_material(
			top_tint,
			LayoutStyle.TOP_FADE_BLUR_PX,
			true,
			true
		)

func _update_bottom_fade_texture(dark: bool) -> void:
	if not ui.has("bottom_fade_bg") or not (ui["bottom_fade_bg"] is CanvasItem):
		return
	var dark_key: int = 1 if dark else 0
	var fade_item: CanvasItem = ui["bottom_fade_bg"] as CanvasItem
	if _bottom_fade_dark_cache == dark_key and fade_item.material != null:
		return
	_bottom_fade_dark_cache = dark_key
	fade_item.material = CommonStyle.create_progressive_blur_fade_material(
		LayoutStyle.get_bottom_fade_tint(dark),
		LayoutStyle.BOTTOM_FADE_BLUR_PX,
		false
	)

func _apply_map_center_button_icon() -> void:
	if not ui.has("btn_reset_view") or not (ui["btn_reset_view"] is Button):
		return
	var btn: Button = ui["btn_reset_view"] as Button
	var pal: Dictionary = ThemeManager.get_palette()
	btn.text = ""
	btn.icon = CommonStyle.create_center_map_icon(pal["text"])
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.expand_icon = false
	btn.clip_text = false
	btn.custom_minimum_size = Vector2(30, 28)
	btn.tooltip_text = "Центрировать карту"

func _update_cutout_status_bar() -> void:
	var dark: bool = ThemeManager.is_dark()
	_update_cutout_fade_texture(dark)
	if not ui.has("cutout_status_bar"):
		return
	var bar: Control = ui["cutout_status_bar"]
	if not bar.visible:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	if ui.has("cutout_bg_panel") and ui["cutout_bg_panel"] is PanelContainer:
		var bg_p: PanelContainer = ui["cutout_bg_panel"] as PanelContainer
		if not bg_p.has_meta("_empty_sb_set"):
			bg_p.set_meta("_empty_sb_set", true)
			bg_p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var outline_c: Color = Color(0.02, 0.04, 0.08, 0.85) if dark else Color(1.0, 1.0, 1.0, 0.85)
	var dt: Dictionary = Time.get_datetime_dict_from_system(false)
	var weekdays_ru: Array[String] = ["Вс", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб"]
	var wd_idx: int = clampi(int(dt.get("weekday", 0)), 0, 6)
	var time_str: String = "%02d:%02d · %s, %02d.%02d" % [
		int(dt.get("hour", 0)), int(dt.get("minute", 0)),
		weekdays_ru[wd_idx],
		int(dt.get("day", 1)), int(dt.get("month", 1))
	]
	var bat_info: Dictionary = _get_device_battery_info()
	var bat_pct: int = int(bat_info.get("pct", -1))
	var left_str: String = time_str
	if bat_pct >= 0:
		var bat_icon: String = "⚡" if bool(bat_info.get("charging", false)) else "🔋"
		left_str = "%s · %s %d%%" % [time_str, bat_icon, bat_pct]
	var theme_key: int = 1 if dark else 0
	if ui.has("cutout_time_lbl"):
		var tl: Label = ui["cutout_time_lbl"]
		if tl.text != left_str:
			tl.text = left_str
		if int(tl.get_meta("_theme_k", -1)) != theme_key:
			tl.set_meta("_theme_k", theme_key)
			tl.add_theme_color_override("font_color", pal["text"])
			tl.add_theme_color_override("font_outline_color", outline_c)
			tl.add_theme_constant_override("outline_size", 2)
	var mode_tok: int = story.game_tokens if story.current_mode == "game" else story.chat_tokens
	var ctx_tok: int = story.game_context_tokens if story.current_mode == "game" else story.chat_context_tokens
	var tok_str: String = _format_tokens_summary(mode_tok, ctx_tok)
	if ui.has("cutout_right_lbl"):
		var rl: Label = ui["cutout_right_lbl"]
		if rl.text != tok_str:
			rl.text = tok_str
		if int(rl.get_meta("_theme_k", -1)) != theme_key:
			rl.set_meta("_theme_k", theme_key)
			rl.add_theme_color_override("font_color", pal["text"])
			rl.add_theme_color_override("font_outline_color", outline_c)
			rl.add_theme_constant_override("outline_size", 2)

func update_smartbar_ui() -> void:
	var mode_tok: int = story.game_tokens if story.current_mode == "game" else story.chat_tokens
	var ctx_tok: int = story.game_context_tokens if story.current_mode == "game" else story.chat_context_tokens
	var v_dict: Dictionary = vendor_manager.find_vendor_by_url(api.base_url) if vendor_manager != null else {}
	var v_short: String = str(v_dict.get("name", "")).split("(")[0].strip_edges() if not v_dict.is_empty() else ""
	var is_fav: bool = vendor_manager != null and vendor_manager.is_favorite(str(v_dict.get("id", api.base_url)), api.model_name)
	var prefix: String = "★ " if is_fav else "🤖 "
	var vendor_part: String = (" · " + v_short) if v_short != "" else ""
	var is_compact: bool = layout != null and (layout.is_mobile_view or layout.is_compact_bar)
	var tok_summary: String = _format_tokens_summary(mode_tok, ctx_tok)
	var lim_str: String = _format_ctx_limit(_get_active_context_limit())
	var cutout_on: bool = ui.has("cutout_status_bar") and (ui["cutout_status_bar"] as Control).visible
	var model_head: String = ("%s%s ▾" % [prefix, api.model_name]) if is_compact else ("%s%s%s ▾" % [prefix, api.model_name, vendor_part])
	var btn_parts: Array[String] = [model_head]
	if (not cutout_on) or (not is_compact):
		btn_parts.append(tok_summary)
	if _update_status_text != "":
		btn_parts.append(_update_status_text)
	ui["smart_bar_button"].text = " · ".join(btn_parts)
	ui["smart_bar_button"].tooltip_text = "%s%s%s | %d tok | контекст %d/%s%s (клик — выбор модели)" % [
		prefix, api.model_name, vendor_part, mode_tok, ctx_tok, lim_str,
		(" | " + _update_status_text) if _update_status_text != "" else ""
	]
	if ui.has("sb_tokens_label"):
		ui["sb_tokens_label"].visible = false
	if ui.has("sb_update_status"):
		ui["sb_update_status"].visible = false
	_update_cutout_status_bar()
	_update_bottom_fade_texture(ThemeManager.is_dark())
	_apply_map_center_button_icon()
	_update_mcp_status_dot()
	_update_fast_mode_btn_ui()
	_update_web_search_btn_ui()
	_update_no_context_btn_ui()
	_update_temp_context_btn_ui()
	_update_bulk_context_buttons_ui()
	_refresh_idle_status()
	call_deferred("_on_input_text_changed")
	_sync_compress_button_state()
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.refresh_dynamic_labels()
	call_deferred("_sync_feed_spacers")

func _update_mcp_status_dot() -> void:
	if not ui.has("mcp_status_dot"):
		return
	var dot: Panel = ui["mcp_status_dot"]
	var configured_total: int = (mcp_manager.servers.size() if mcp_manager != null else 0) + (custom_api_manager.apis.size() if custom_api_manager != null else 0)
	var connected_total: int = (mcp_manager.get_active_count() if mcp_manager != null else 0) + (custom_api_manager.get_active_count() if custom_api_manager != null else 0)
	if connected_total > 0:
		dot.visible = true
		var sb_ok: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color("#22c55e"), ThemeManager.get_palette()["bg_panel"], 1, 5, 0, 0)
		dot.add_theme_stylebox_override("panel", sb_ok)
	elif configured_total > 0:
		dot.visible = true
		var sb_err: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color("#ef4444"), ThemeManager.get_palette()["bg_panel"], 1, 5, 0, 0)
		dot.add_theme_stylebox_override("panel", sb_err)
	else:
		dot.visible = false

func _update_root_margins() -> void:
	if not ui.has("root_margin"):
		return
	var win: Window = get_window()
	var scale_f: float = maxf(win.content_scale_factor if win != null else 1.0, 1.0)
	var is_port: bool = layout.is_mobile_view if layout != null else (win.size.x < win.size.y)
	var want_top_inset: bool = ThemeManager.top_inset_portrait if is_port else ThemeManager.top_inset_landscape
	var top_m: int = 6
	if want_top_inset:
		var safe_r: Rect2i = DisplayServer.get_display_safe_area()
		var safe_top_px: int = int(ceilf(float(safe_r.position.y) / scale_f))
		top_m = clampi(safe_top_px, 28, 56) if safe_top_px > 6 else 30
	var bot_m: int = 6
	if _has_virtual_keyboard:
		var kb_h: int = maxi(_last_kb_height, CommonStyle.get_virtual_keyboard_height_px(false, false))
		if kb_h > 0:
			bot_m = int(ceilf(float(kb_h) / scale_f)) + 4
	# Для сквозной прокрутки ленты под верхним/нижним баром убираем верхний/нижний margin у root_margin (кроме клавиатуры)
	# и переносим top_m на top_safe_spacer внутри left_vbox.
	var has_top_sp: bool = ui.has("top_safe_spacer") and ui["top_safe_spacer"] is Control
	var use_stage_top: bool = has_top_sp
	ui["root_margin"].add_theme_constant_override("margin_left", 8)
	ui["root_margin"].add_theme_constant_override("margin_right", 8)
	var actual_bot_m: int = (bot_m if bot_m > 6 else 0) if has_top_sp else bot_m
	var bot_delta: int = actual_bot_m - _last_root_bot_margin
	_last_root_bot_margin = actual_bot_m
	# ДО изменения margin_bottom фиксируем точную нижнюю видимую линию ленты (прямо над панелью ввода/действий)
	if _has_virtual_keyboard and bot_delta != 0:
		var now_kb_ms: int = Time.get_ticks_msec()
		var sc_kb: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
		if sc_kb != null and is_instance_valid(sc_kb) and sc_kb.visible:
			if now_kb_ms >= _kb_anim_lock_until_ms or _kb_locked_bottom_y < 0.0:
				_kb_locked_bottom_y = float(sc_kb.scroll_vertical) + sc_kb.size.y - _last_bot_reserve_h
			_kb_anim_lock_until_ms = now_kb_ms + 360
			ui["_kb_anim_lock_until_ms"] = _kb_anim_lock_until_ms
			call_deferred("_apply_kb_bottom_anchor_lock")
	ui["root_margin"].add_theme_constant_override("margin_top", 0 if use_stage_top else top_m)
	ui["root_margin"].add_theme_constant_override("margin_bottom", actual_bot_m)
	if has_top_sp:
		(ui["top_safe_spacer"] as Control).custom_minimum_size.y = float(top_m) if use_stage_top else 0.0
	if ui.has("cutout_status_bar"):
		var bar: Control = ui["cutout_status_bar"]
		bar.visible = want_top_inset
		var bar_h: int = maxi(26, top_m)
		if want_top_inset:
			bar.offset_bottom = bar_h
			_update_cutout_status_bar()
		if ui.has("status_bar_blur_copy") and ui["status_bar_blur_copy"] is CanvasItem:
			(ui["status_bar_blur_copy"] as CanvasItem).visible = want_top_inset
		if ui.has("cutout_status_blur_bg") and ui["cutout_status_blur_bg"] is Control:
			var sb_blur: Control = ui["cutout_status_blur_bg"] as Control
			sb_blur.visible = want_top_inset
			if want_top_inset:
				sb_blur.offset_top = 0.0
				sb_blur.offset_bottom = float(bar_h)
	if ui.has("sb_tokens_label"):
		ui["sb_tokens_label"].visible = false
	call_deferred("_sync_feed_spacers")

func _on_messages_scroll_resized() -> void:
	if _has_virtual_keyboard and _kb_anim_lock_until_ms > 0 and Time.get_ticks_msec() < _kb_anim_lock_until_ms:
		_enforce_kb_bottom_anchor()

func _apply_kb_bottom_anchor_lock() -> void:
	_sync_feed_spacers()
	_enforce_kb_bottom_anchor()

func _enforce_kb_bottom_anchor() -> void:
	if _kb_locked_bottom_y < 0.0:
		return
	var sc: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
	if sc == null or not is_instance_valid(sc) or not sc.visible:
		return
	var vbar: VScrollBar = sc.get_v_scroll_bar()
	var list: Control = ui.get("messages_list", null) as Control
	var content_h: float = list.size.y if (list != null and is_instance_valid(list)) else (vbar.max_value if vbar != null else 0.0)
	var max_f: float = maxf(0.0, content_h - sc.size.y)
	if vbar != null:
		max_f = maxf(max_f, maxf(0.0, vbar.max_value - vbar.page))
	var target_v: int = clampi(int(roundf(_kb_locked_bottom_y - (sc.size.y - _last_bot_reserve_h))), 0, int(roundf(max_f)))
	_kb_applying_scroll = true
	sc.scroll_vertical = target_v
	_kb_applying_scroll = false
	_sync_feed_vscrollbar_values()

func _sync_feed_vscrollbar_values() -> void:
	if not ui.has("messages_scroll") or not ui.has("feed_vscrollbar"):
		return
	var m_sc: ScrollContainer = ui["messages_scroll"] as ScrollContainer
	var f_vb: VScrollBar = ui["feed_vscrollbar"] as VScrollBar
	if m_sc == null or f_vb == null:
		return
	var nat_vb: VScrollBar = m_sc.get_v_scroll_bar()
	if nat_vb == null or not m_sc.visible:
		f_vb.visible = false
		return
	var max_v: float = nat_vb.max_value
	var page_v: float = nat_vb.page
	var has_scroll: bool = (max_v > page_v + 1.5)
	f_vb.visible = has_scroll
	if not has_scroll:
		return
	_syncing_feed_vbar = true
	ui["_syncing_feed_vbar"] = true
	f_vb.min_value = nat_vb.min_value
	f_vb.max_value = max_v
	f_vb.page = page_v
	f_vb.step = nat_vb.step
	f_vb.value = nat_vb.value
	_syncing_feed_vbar = false
	ui["_syncing_feed_vbar"] = false

func _sync_feed_spacers() -> void:
	var ls_c: Control = ui.get("left_stage", null) as Control
	var lv_b: Control = ui.get("left_vbox", null) as Control
	var lv_sep: float = float(lv_b.get_theme_constant("separation")) if lv_b != null else 4.0
	var top_open_y: float = 0.0
	var sb_vis: bool = ui.has("smart_bar_panel") and ui["smart_bar_panel"] is Control and (ui["smart_bar_panel"] as Control).visible
	var top_sp_h: float = 0.0
	if ui.has("top_safe_spacer") and ui["top_safe_spacer"] is Control and (ui["top_safe_spacer"] as Control).visible:
		var ts_ctrl: Control = ui["top_safe_spacer"] as Control
		top_sp_h = maxf(ts_ctrl.size.y, ts_ctrl.custom_minimum_size.y)
	if sb_vis:
		var sb_c: Control = ui["smart_bar_panel"] as Control
		var sb_h: float = maxf(sb_c.size.y, sb_c.get_combined_minimum_size().y)
		top_open_y = top_sp_h + sb_h + (lv_sep if top_sp_h > 0.5 else 0.0)
	if ui.has("mobile_top_row") and ui["mobile_top_row"] is Control and (ui["mobile_top_row"] as Control).visible:
		var mtr_c: Control = ui["mobile_top_row"] as Control
		var mtr_h: float = maxf(mtr_c.size.y, mtr_c.custom_minimum_size.y)
		if mtr_h > 1.0:
			top_open_y += lv_sep + mtr_h
	# В горизонтальной вёрстке правая колонка (карта + статус) выравнивается вровень с верхней строкой сразу под статус-баром без пустого зазора
	if ui.has("desktop_right_top_spacer") and ui["desktop_right_top_spacer"] is Control:
		var dr_vbox_c: Control = ui.get("desktop_right_vbox", null) as Control
		var dr_sep: float = float(dr_vbox_c.get_theme_constant("separation")) if dr_vbox_c != null else 4.0
		var right_top_h: float = maxf(0.0, top_sp_h + (lv_sep if top_sp_h > 0.5 else 0.0) - dr_sep)
		(ui["desktop_right_top_spacer"] as Control).custom_minimum_size.y = roundf(right_top_h)
	if ui.has("feed_top_spacer") and ui["feed_top_spacer"] is Control:
		(ui["feed_top_spacer"] as Control).custom_minimum_size.y = roundf(top_open_y + 10.0)

	# Верхняя подложка с прогрессивным градиентом и блюром: полосу статус-бара покрывает полноширинный cutout_status_blur_bg,
	# а cutout_fade_bg в left_stage бесшовно продолжает градиент вниз под верхней панелью без двойного затемнения
	_update_cutout_fade_texture(ThemeManager.is_dark())
	var status_bar_h: float = 0.0
	if ui.has("cutout_status_bar") and ui["cutout_status_bar"] is Control and (ui["cutout_status_bar"] as Control).visible:
		status_bar_h = maxf(0.0, (ui["cutout_status_bar"] as Control).offset_bottom)
	if ui.has("cutout_status_blur_bg") and ui["cutout_status_blur_bg"] is Control:
		var sb_blur_c: Control = ui["cutout_status_blur_bg"] as Control
		sb_blur_c.visible = status_bar_h > 0.5
		if sb_blur_c.visible:
			sb_blur_c.offset_top = 0.0
			sb_blur_c.offset_bottom = roundf(status_bar_h)
	if ui.has("status_bar_blur_copy") and ui["status_bar_blur_copy"] is CanvasItem:
		(ui["status_bar_blur_copy"] as CanvasItem).visible = status_bar_h > 0.5
	if ui.has("cutout_fade_bg") and ui["cutout_fade_bg"] is Control:
		var fade_bg: Control = ui["cutout_fade_bg"] as Control
		var fade_end_y: float = roundf(top_open_y + LayoutStyle.TOP_FADE_FEATHER_PX)
		fade_bg.visible = sb_vis and fade_end_y > status_bar_h + 2.0
		if fade_bg.visible:
			fade_bg.offset_top = roundf(status_bar_h)
			fade_bg.offset_bottom = fade_end_y

	# Детерминированно суммируем высоты видимых нижних панелей внутри left_vbox (НИКОГДА не используем запаздывающий global_position.y,
	# который после скрытия клавиатуры Android временно застревал на высоте клавиатуры и растягивал подложку на пол-экрана!)
	var pass_b: Control = ui.get("narrative_container", null) as Control
	var edge_b: Control = ui.get("bottom_edge_spacer", null) as Control
	var choices_c: Control = ui.get("choices_scroll", null) as Control
	var any_bot_vis: bool = false
	var bot_reserve_h: float = 0.0
	var vis_bot_count: int = 0
	if lv_b != null:
		var after_pass: bool = (pass_b == null)
		for ch_n in lv_b.get_children():
			if ch_n == pass_b:
				after_pass = true
				continue
			if not after_pass:
				continue
			if ch_n is Control and (ch_n as Control).visible:
				var ch_ctrl: Control = ch_n as Control
				var ch_min_h: float = maxf(ch_ctrl.custom_minimum_size.y, ch_ctrl.get_combined_minimum_size().y)
				var ch_h: float = ch_min_h if (ch_ctrl == _project_banner and _project_tree_wrap != null and not _project_tree_wrap.visible) else maxf(ch_ctrl.size.y, ch_min_h)
				if ch_ctrl == choices_c:
					var cc_in: Control = ui.get("choices_container", null) as Control
					if cc_in != null and cc_in.visible and cc_in.get_child_count() > 0:
						var ref_h: float = ls_c.size.y if (ls_c != null and ls_c.size.y > 120.0) else get_viewport_rect().size.y
						var max_ch_h: float = LayoutStyle.get_choices_max_height(ref_h)
						ch_h = maxf(ch_h, minf(ceilf(cc_in.get_combined_minimum_size().y + 6.0), max_ch_h))
				if ch_ctrl != edge_b:
					any_bot_vis = true
				bot_reserve_h += ch_h
				vis_bot_count += 1
	if vis_bot_count > 1:
		bot_reserve_h += lv_sep * float(vis_bot_count - 1)
	if ls_c != null and ls_c.size.y > 160.0:
		bot_reserve_h = minf(bot_reserve_h, ls_c.size.y * 0.68)

	var can_pin_now: bool = _can_pin_project_tree()
	if _project_tree_pin_btn != null and is_instance_valid(_project_tree_pin_btn):
		_project_tree_pin_btn.visible = can_pin_now
	if not can_pin_now and _project_tree_pinned:
		_project_tree_pinned = false
	var is_tree_pinned_split: bool = can_pin_now and _project_tree_pinned and _project_tree_expanded and _project_banner != null and _project_banner.visible
	# При закреплённом дереве проекта (Pin) сужаем ленту ровно до шапки дерева, чтобы она не заезжала под дерево!
	if ui.has("messages_scroll") and ui["messages_scroll"] is ScrollContainer:
		var m_sc: ScrollContainer = ui["messages_scroll"] as ScrollContainer
		m_sc.offset_top = 0.0
		m_sc.offset_bottom = -roundf(bot_reserve_h + 6.0) if is_tree_pinned_split else 0.0
	_last_bot_reserve_h = bot_reserve_h
	if ui.has("feed_bottom_spacer") and ui["feed_bottom_spacer"] is Control:
		var bot_sp_ctrl: Control = ui["feed_bottom_spacer"] as Control
		var prev_sp_h: float = bot_sp_ctrl.custom_minimum_size.y
		var next_sp_h: float = 14.0 if is_tree_pinned_split else roundf(bot_reserve_h + 26.0)
		bot_sp_ctrl.custom_minimum_size.y = next_sp_h
		var sup_snap: bool = _suppress_next_spacer_snap
		_suppress_next_spacer_snap = false
		# Если нижний спейсер вырос (например, появились или перенеслись строки вариантов действий),
		# доскролливаем ленту так, чтобы блок со сценой никогда не заезжал под варианты действий
		if not sup_snap and next_sp_h > prev_sp_h + 1.0 and not (_has_virtual_keyboard and Time.get_ticks_msec() < _kb_anim_lock_until_ms):
			var m_sc2: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
			if m_sc2 != null and is_instance_valid(m_sc2) and m_sc2.visible:
				var vb2: VScrollBar = m_sc2.get_v_scroll_bar()
				var old_max2: float = maxf(0.0, vb2.max_value - vb2.page) if vb2 != null else 0.0
				if Time.get_ticks_msec() < int(ui.get("_initial_snap_until_ms", 0)) + 220 or (old_max2 - float(m_sc2.scroll_vertical)) <= 40.0:
					ui["_initial_snap_until_ms"] = maxi(int(ui.get("_initial_snap_until_ms", 0)), Time.get_ticks_msec() + 120)

	# Нижняя полупрозрачная подложка-градиент с блюром под всеми нижними блоками
	if ui.has("bottom_fade_bg") and ui["bottom_fade_bg"] is Control:
		_update_bottom_fade_texture(ThemeManager.is_dark())
		var bot_fade: Control = ui["bottom_fade_bg"] as Control
		bot_fade.visible = any_bot_vis and not is_tree_pinned_split
		if any_bot_vis and ls_c != null:
			var bot_fade_h: float = bot_reserve_h + LayoutStyle.BOTTOM_FADE_FEATHER_PX
			var max_bf_h: float = maxf(80.0, ls_c.size.y * 0.65) if ls_c.size.y > 120.0 else 360.0
			bot_fade.offset_top = -roundf(clampf(bot_fade_h, 0.0, max_bf_h))
			bot_fade.offset_bottom = 0.0

	# Выделенный скроллбар ленты строго в открытой рабочей зоне (не заходит на верхнюю панель и варианты действий)
	if ui.has("feed_vscrollbar") and ui["feed_vscrollbar"] is VScrollBar:
		var f_vb: VScrollBar = ui["feed_vscrollbar"] as VScrollBar
		f_vb.offset_top = roundf(top_open_y + 4.0)
		f_vb.offset_bottom = -roundf(bot_reserve_h + 4.0)
		_sync_feed_vscrollbar_values()
	if _has_virtual_keyboard and _kb_anim_lock_until_ms > 0 and Time.get_ticks_msec() < _kb_anim_lock_until_ms:
		_enforce_kb_bottom_anchor()

func _schedule_viewport_resize(force: bool = false) -> void:
	if force:
		_pending_resize_force = true
	if _resize_timer != null:
		_resize_timer.start()
	else:
		_apply_viewport_resize_now(force)

func _apply_debounced_resize() -> void:
	var force: bool = _pending_resize_force
	_pending_resize_force = false
	_apply_viewport_resize_now(force)

func _on_viewport_resized() -> void:
	var win: Window = get_window()
	var cur_sz: Vector2i = win.size if win != null else Vector2i.ZERO
	# При повороте экрана (смена портрет <-> альбом) фиксируем текущую видимую карточку и применяем макет мгновенно без ожидания таймера
	var was_port: bool = (_last_win_size.x < _last_win_size.y)
	var now_port: bool = (cur_sz.x < cur_sz.y)
	if _last_win_size != Vector2i.ZERO and cur_sz != Vector2i.ZERO and was_port != now_port:
		var rot_snap: Dictionary = NarrativeManager.capture_visible_scroll_anchor(ui)
		if not rot_snap.is_empty():
			rot_snap["until_ms"] = Time.get_ticks_msec() + 240
			ui["_rotation_anchor"] = rot_snap
		if _resize_timer != null:
			_resize_timer.stop()
		_apply_viewport_resize_now(true)
		return
	_schedule_viewport_resize(true)

func _reposition_open_overlays() -> void:
	if vendors_modal != null and vendors_modal.visible:
		vendors_modal.resize_modal()
	if mcp_modal != null and mcp_modal.visible:
		mcp_modal.resize_modal()
	if model_switcher != null and model_switcher.is_open:
		model_switcher.resize_popup()
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.call_deferred("_position_drawer", false)
	if find_bar != null and find_bar.visible:
		find_bar.reposition()
	if slash_modal != null and slash_modal.visible:
		slash_modal.reposition()
	if slash_popup != null and slash_popup.is_open:
		slash_popup.reposition()

func _request_rebuild_narrative() -> void:
	if _narrative_rebuild_pending:
		return
	if story.get_active_log().is_empty():
		return
	if ui.has("messages_scroll") and not ui["messages_scroll"].visible:
		return
	_narrative_rebuild_pending = true
	call_deferred("_do_deferred_rebuild_narrative")

func _do_deferred_rebuild_narrative() -> void:
	_narrative_rebuild_pending = false
	rebuild_narrative()

func _apply_viewport_resize_now(force: bool = false) -> void:
	if _is_applying_resize:
		return
	var now_ms: int = Time.get_ticks_msec()
	if not force and now_ms < _resize_cooldown_until_ms:
		return
	var win: Window = get_window()
	var cur_sz: Vector2i = win.size if win != null else Vector2i.ZERO
	if not force and cur_sz == _last_win_size and cur_sz != Vector2i.ZERO:
		_update_root_margins()
		return
	_is_applying_resize = true
	_last_win_size = cur_sz
	layout.update_layout(story.current_mode, quest.is_game_active, is_generating, quest, settings_drawer, _request_rebuild_narrative)
	if _startup_overlay != null and is_instance_valid(_startup_overlay):
		_update_startup_overlay_scale()
	_on_input_text_changed()
	call_deferred("_on_input_text_changed")
	_update_root_margins()
	_update_project_tree_adaptive_height()
	update_smartbar_ui()
	_reposition_open_overlays()
	if settings_drawer != null:
		if force and settings_drawer.is_open:
			settings_drawer.schedule_rebuild()
		elif force:
			settings_drawer.mark_dirty()
	_resize_cooldown_until_ms = Time.get_ticks_msec() + 140
	_is_applying_resize = false

func _on_ui_scale_changed() -> void:
	# Объединяем быстрые нажатия +/- в один плавный пересчёт без фризов
	_schedule_viewport_resize(true)

func _on_code_font_size_changed(_new_size: int) -> void:
	if story != null:
		rebuild_narrative()
		NarrativeManager.refresh_live_stream_theme(ui, layout.current_font_size if layout != null else 16, func(_txt: String): show_toast("📋 Сообщение скопировано"))
	var eff_c: int = ThemeManager.get_code_font_size()
	show_toast("🔤 Шрифт кода: %s" % (("Авто (%d px)" % eff_c) if ThemeManager.code_font_size <= 0 else ("%d px" % ThemeManager.code_font_size)))

func _on_code_word_wrap_changed(enabled: bool) -> void:
	if story != null:
		rebuild_narrative()
		NarrativeManager.refresh_live_stream_theme(ui, layout.current_font_size if layout != null else 16, func(_txt: String): show_toast("📋 Сообщение скопировано"))
	show_toast("↩️ Перенос строк в блоках кода: %s" % ("включён" if enabled else "выключен"))

func _on_project_contexts_dir_changed(new_dir: String) -> void:
	if project_manager == null:
		return
	var res: Dictionary = project_manager.reset_contexts_root_dir() if new_dir.strip_edges() == "" else project_manager.set_contexts_root_dir(new_dir)
	if not bool(res.get("ok", false)):
		show_toast("❌ " + str(res.get("error", "Не удалось изменить папку контекстов")))
		return
	if settings_drawer != null:
		settings_drawer.refresh_dynamic_labels()
	if project_picker_modal != null and project_picker_modal.visible:
		project_picker_modal._refresh_recent_list()
	if project_manager.is_active and story != null:
		project_manager.save_project_context(story.chat_story_log, story.chat_tokens, story.chat_context_tokens)
	show_toast("📁 Контексты проектов: " + str(res.get("path", project_manager.get_contexts_root_dir())))

func _sync_android_window_background(bg_col: Color) -> void:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return
	var rt: Object = Engine.get_singleton("AndroidRuntime")
	if rt == null:
		return
	var act: Variant = rt.call("getActivity")
	if act == null or not (act is JavaObject):
		return
	var r_i: int = clampi(int(roundf(bg_col.r * 255.0)), 0, 255)
	var g_i: int = clampi(int(roundf(bg_col.g * 255.0)), 0, 255)
	var b_i: int = clampi(int(roundf(bg_col.b * 255.0)), 0, 255)
	# Знаковый 32-bit ARGB int для Android Color (0xFFRRGGBB -> отрицательный int32)
	var argb_u: int = (0xFF << 24) | (r_i << 16) | (g_i << 8) | b_i
	var argb_s: int = argb_u - 0x100000000 if argb_u >= 0x80000000 else argb_u
	var apply_cb: Callable = func():
		var win_j: Variant = (act as JavaObject).call("getWindow")
		if JavaClassWrapper.get_exception() != null or win_j == null:
			return
		(win_j as JavaObject).call("setNavigationBarColor", argb_s)
		JavaClassWrapper.get_exception()
		(win_j as JavaObject).call("setStatusBarColor", argb_s)
		JavaClassWrapper.get_exception()
		(win_j as JavaObject).call("setNavigationBarContrastEnforced", false)
		JavaClassWrapper.get_exception()
		var decor_j: Variant = (win_j as JavaObject).call("getDecorView")
		if JavaClassWrapper.get_exception() == null and decor_j != null:
			(decor_j as JavaObject).call("setBackgroundColor", argb_s)
			JavaClassWrapper.get_exception()
			var root_v: Variant = (decor_j as JavaObject).call("getRootView")
			if JavaClassWrapper.get_exception() == null and root_v != null:
				(root_v as JavaObject).call("setBackgroundColor", argb_s)
				JavaClassWrapper.get_exception()
	var runnable: Variant = rt.call("createRunnableFromGodotCallable", apply_cb)
	if JavaClassWrapper.get_exception() == null and runnable != null:
		(act as JavaObject).call("runOnUiThread", runnable)
		JavaClassWrapper.get_exception()

func _on_top_inset_changed() -> void:
	_update_root_margins()
	update_smartbar_ui()
	_reposition_open_overlays()
	show_toast("Верхний отступ обновлён")

func _on_theme_mode_selected(mode: int) -> void:
	ThemeManager.set_mode(mode)
	_apply_theme_to_ui()
	show_toast("Тема: " + ThemeManager.get_mode_label())

func _set_live_status_color(is_accent: bool) -> void:
	if not ui.has("live_status_label"):
		return
	var cache_k: int = (2 if ThemeManager.is_dark() else 0) + (1 if is_accent else 0)
	if _live_status_accent_cache == cache_k:
		return
	_live_status_accent_cache = cache_k
	var lbl: Label = ui["live_status_label"]
	var pal: Dictionary = ThemeManager.get_palette()
	lbl.modulate = Color(1.0, 1.0, 1.0, lbl.modulate.a)
	lbl.add_theme_color_override("font_color", pal["accent"] if is_accent else pal["text_muted"])

func _apply_model_reasoning_mode(show_notice: bool = false) -> void:
	if api == null:
		return
	var cap: Dictionary = api.get_model_reasoning_capability(api.base_url, api.model_name)
	var cap_mode: String = str(cap.get("mode", ApiClient.REASONING_HYBRID))
	var cap_reason: String = str(cap.get("reason", ""))
	var prev_fast: bool = api.fast_mode
	var pref_key: String = ApiClient._ctx_cache_key(api.base_url, api.model_name)
	var saved_eff: String = ApiClient.normalize_effort_name(str(_model_effort_prefs.get(pref_key, "")))
	var eff_opts: Array[String] = api.get_model_reasoning_effort_options(api.base_url, api.model_name)
	if saved_eff != "" and saved_eff != "none" and (eff_opts.is_empty() or eff_opts.has(saved_eff)):
		api.reasoning_effort = saved_eff
	else:
		api.reasoning_effort = ""
	if cap_mode == ApiClient.REASONING_ONLY:
		api.fast_mode = false
		if show_notice and prev_fast != api.fast_mode:
			var eff_lbl: String = ApiClient.format_reasoning_effort_ru(api.get_effective_reasoning_effort(0))
			show_toast("🧠 Авто: размышления (%s)" % eff_lbl + (" — " + cap_reason if cap_reason != "" else ""))
	elif cap_mode == ApiClient.REASONING_NONE:
		api.fast_mode = true
		if show_notice and prev_fast != api.fast_mode:
			show_toast("🔒⚡ Авто: быстрый режим без размышлений" + (" (" + cap_reason + ")" if cap_reason != "" else ""))
	else:
		if saved_eff == "none":
			api.fast_mode = true
		elif saved_eff != "":
			api.fast_mode = false
		else:
			api.fast_mode = _user_preferred_fast_mode
	_update_fast_mode_btn_ui()
	if prev_fast != api.fast_mode and settings_drawer != null:
		settings_drawer.save_settings()

func _on_model_reasoning_capability_updated(_cap: String, _reason: String) -> void:
	_apply_model_reasoning_mode(true)
	_sync_status_controls_popup_state()

func _on_api_context_overflow(prompt_tokens: int, ctx_limit: int, raw_err: String) -> void:
	var eff_ctx: int = ctx_limit if ctx_limit >= 1024 else _get_active_context_limit()
	if mcp_agent != null and mcp_agent.is_active() and mcp_agent.has_method("handle_context_overflow_retry"):
		if bool(mcp_agent.call("handle_context_overflow_retry", prompt_tokens, eff_ctx)):
			return
	if not _pending_plain_chat.is_empty() and not bool(_pending_plain_chat.get("overflow_retried", false)):
		var pm_var: Variant = _pending_plain_chat.get("messages", [])
		if pm_var is Array and (pm_var as Array).size() > 2:
			_pending_plain_chat["overflow_retried"] = true
			var msgs: Array = (pm_var as Array).duplicate(true)
			var target_tok: int = maxi(3072, int(float(eff_ctx) * 0.68))
			while msgs.size() > 2 and ApiClient.estimate_messages_tokens(msgs) > target_tok:
				msgs.remove_at(1)
			if ApiClient.estimate_messages_tokens(msgs) > target_tok and msgs.size() >= 2 and msgs[msgs.size() - 1] is Dictionary:
				var last_m: Dictionary = msgs[msgs.size() - 1] as Dictionary
				var lc_s: String = str(last_m.get("content", ""))
				if lc_s.length() > 3000:
					last_m["content"] = lc_s.substr(0, 1400) + "\n... [сокращено под лимит контекста] ...\n" + lc_s.substr(lc_s.length() - 1200)
			_pending_plain_chat["messages"] = msgs
			var toast_ov: String = "🗜️ Контекст (%d > %d) — сокращаю историю и повторяю запрос..." % [prompt_tokens, eff_ctx]
			show_toast(toast_ov)
			set_live_stream_status(toast_ov)
			api.send_chat(msgs, get_tree(), false)
			return
	_on_stream_error("HTTP 400 (контекст %d > %d): %s" % [prompt_tokens, eff_ctx, raw_err])

func _on_api_reasoning_efforts_discovered(supported_efforts: Array, suggested_effort: String, _bad_effort: String) -> void:
	if api == null:
		return
	_close_reasoning_effort_menu()
	var pref_key: String = ApiClient._ctx_cache_key(api.base_url, api.model_name)
	var norm_sug: String = ApiClient.normalize_effort_name(suggested_effort)
	if norm_sug != "":
		_model_effort_prefs[pref_key] = norm_sug
		_save_model_effort_prefs()
		api.reasoning_effort = norm_sug
		if norm_sug != "none":
			api.fast_mode = false
	_update_fast_mode_btn_ui()
	_sync_status_controls_popup_state()
	if not supported_efforts.is_empty() and norm_sug != "":
		show_toast("🧠 Уровни модели сохранены — выбран «%s»" % ApiClient.format_reasoning_effort_ru(norm_sug))

func _on_vendor_models_refreshed(_vendor_id: String, _base_url: String) -> void:
	if api != null:
		if api.has_method("reload_caches"):
			api.reload_caches()
		_apply_model_reasoning_mode(true)
		if api.has_method("fetch_active_model_context_limit"):
			api.fetch_active_model_context_limit(get_tree())
	if model_switcher != null and model_switcher.is_open:
		model_switcher.refresh_list()
	_refresh_idle_status()
	update_smartbar_ui()
	_sync_status_controls_popup_state()
	show_toast("🔄 Список моделей и автоопределение размышлений обновлены")

func _load_model_effort_prefs() -> void:
	if not FileAccess.file_exists(MODEL_EFFORT_PREFS_PATH):
		return
	var f: FileAccess = FileAccess.open(MODEL_EFFORT_PREFS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		_model_effort_prefs = (parsed as Dictionary).duplicate(true)

func _save_model_effort_prefs() -> void:
	var f: FileAccess = FileAccess.open(MODEL_EFFORT_PREFS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_model_effort_prefs))
		f.close()

func _close_reasoning_effort_menu() -> void:
	if _reasoning_effort_popup != null and is_instance_valid(_reasoning_effort_popup):
		_reasoning_effort_popup.queue_free()
	_reasoning_effort_popup = null
	if _reasoning_effort_backdrop != null and is_instance_valid(_reasoning_effort_backdrop):
		_reasoning_effort_backdrop.queue_free()
	_reasoning_effort_backdrop = null

func _set_reasoning_effort_selection(choice: String, quiet: bool = false) -> void:
	if api == null:
		return
	var cap: Dictionary = api.get_model_reasoning_capability(api.base_url, api.model_name)
	var cap_mode: String = str(cap.get("mode", ApiClient.REASONING_HYBRID))
	var norm_c: String = ApiClient.normalize_effort_name(choice)
	var pref_key: String = ApiClient._ctx_cache_key(api.base_url, api.model_name)
	if norm_c == "none":
		if cap_mode == ApiClient.REASONING_ONLY:
			if not quiet:
				show_toast("🔒 Эта модель всегда использует размышления — можно менять только их уровень")
			return
		api.fast_mode = true
		_user_preferred_fast_mode = true
		_model_effort_prefs[pref_key] = "none"
	else:
		if cap_mode == ApiClient.REASONING_NONE:
			if not quiet:
				show_toast("🔒 Модель работает без размышлений")
			return
		api.fast_mode = false
		_user_preferred_fast_mode = false
		api.reasoning_effort = norm_c
		if norm_c != "":
			_model_effort_prefs[pref_key] = norm_c
		else:
			_model_effort_prefs.erase(pref_key)
	_save_model_effort_prefs()
	_close_reasoning_effort_menu()
	_update_fast_mode_btn_ui()
	_refresh_idle_status()
	_sync_status_controls_popup_state()
	if settings_drawer != null:
		settings_drawer.save_settings()
	if not quiet:
		if api.fast_mode:
			show_toast("⚡ Быстрый режим (без размышлений)")
		else:
			var eff_now: String = api.get_effective_reasoning_effort(0)
			if eff_now != "" and eff_now != "none":
				show_toast("🧠 Размышления: %s" % ApiClient.format_reasoning_effort_ru(eff_now))
			else:
				show_toast("🧠 Режим с размышлениями")

func _open_reasoning_effort_menu(anchor: Control = null) -> void:
	if _reasoning_effort_popup != null and is_instance_valid(_reasoning_effort_popup):
		_close_reasoning_effort_menu()
		return
	if api == null:
		return
	var cap: Dictionary = api.get_model_reasoning_capability(api.base_url, api.model_name)
	var cap_mode: String = str(cap.get("mode", ApiClient.REASONING_HYBRID))
	var eff_opts: Array[String] = api.get_model_reasoning_effort_options(api.base_url, api.model_name)
	if eff_opts.is_empty():
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var vp: Vector2 = get_viewport_rect().size
	var small_f: int = CommonStyle.caption_font_size()

	var bd: Control = Control.new()
	bd.top_level = true
	bd.z_index = 139
	bd.position = Vector2.ZERO
	bd.size = vp
	bd.mouse_filter = Control.MOUSE_FILTER_STOP
	bd.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			_close_reasoning_effort_menu()
			get_viewport().set_input_as_handled()
	)
	add_child(bd)
	_reasoning_effort_backdrop = bd

	var panel: PanelContainer = PanelContainer.new()
	panel.top_level = true
	panel.z_index = 140
	panel.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 12, 8, 8, 12, 0.34 if dark else 0.18))
	add_child(panel)
	_reasoning_effort_popup = panel

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var hdr: Label = Label.new()
	hdr.text = "🧠 Уровень размышлений"
	hdr.add_theme_font_size_override("font_size", small_f)
	hdr.add_theme_color_override("font_color", pal["text_muted"])
	vb.add_child(hdr)

	if cap_mode == ApiClient.REASONING_ONLY:
		var sub_l: Label = Label.new()
		sub_l.text = "Модель всегда размышляет (отключение недоступно)"
		sub_l.add_theme_font_size_override("font_size", maxi(10, small_f - 1))
		sub_l.add_theme_color_override("font_color", pal["text_muted"])
		vb.add_child(sub_l)

	var cur_eff: String = api.get_effective_reasoning_effort()
	var def_eff: String = api.get_model_default_reasoning_effort(api.base_url, api.model_name)

	if cap_mode != ApiClient.REASONING_ONLY:
		var off_btn: Button = Button.new()
		var off_sel: bool = api.fast_mode or cur_eff == "none"
		off_btn.text = ("✓ " if off_sel else "   ") + "⚡ Без размышлений (Быстро)"
		off_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		off_btn.custom_minimum_size = Vector2(228, 32)
		off_btn.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(off_btn, off_sel, 8, 8, 4)
		off_btn.pressed.connect(func(): _set_reasoning_effort_selection("none"))
		vb.add_child(off_btn)

	for lvl in eff_opts:
		var is_sel: bool = (not api.fast_mode) and (cur_eff == lvl)
		var is_def: bool = (lvl == def_eff and def_eff != "")
		var b: Button = Button.new()
		b.text = ("✓ " if is_sel else "   ") + "🧠 " + ApiClient.format_reasoning_effort_ru(lvl) + (" ★" if is_def else "")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(228, 32)
		b.add_theme_font_size_override("font_size", small_f)
		CommonStyle.apply_accent_button_style(b, is_sel, 8, 8, 4)
		var chosen_lvl: String = lvl
		b.pressed.connect(func(): _set_reasoning_effort_selection(chosen_lvl))
		vb.add_child(b)

	panel.reset_size()
	var min_sz: Vector2 = panel.get_combined_minimum_size()
	var pop_w: float = maxf(246.0, min_sz.x)
	var pop_h: float = min_sz.y
	panel.size = Vector2(pop_w, pop_h)
	var target_ctrl: Control = anchor if (anchor != null and is_instance_valid(anchor)) else (ui.get("fast_mode_btn", null) as Control)
	var px: float = vp.x - pop_w - 12.0
	var py: float = vp.y - pop_h - 80.0
	if target_ctrl != null and is_instance_valid(target_ctrl):
		var gr: Rect2 = target_ctrl.get_global_rect()
		px = clampf(gr.position.x + gr.size.x - pop_w, 8.0, maxf(8.0, vp.x - pop_w - 8.0))
		py = clampf(gr.position.y - pop_h - 8.0, 8.0, maxf(8.0, vp.y - pop_h - 8.0))
	panel.position = Vector2(px, py)

func _update_fast_mode_btn_ui() -> void:
	if not ui.has("fast_mode_btn") or api == null:
		return
	var btn: Button = ui["fast_mode_btn"] as Button
	btn.visible = true
	btn.text = ""
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cap: Dictionary = api.get_model_reasoning_capability(api.base_url, api.model_name)
	var cap_mode: String = str(cap.get("mode", ApiClient.REASONING_HYBRID))
	var cap_reason: String = str(cap.get("reason", ""))
	var eff_opts: Array[String] = api.get_model_reasoning_effort_options(api.base_url, api.model_name)
	var has_efforts: bool = not eff_opts.is_empty()
	var is_locked: bool = (cap_mode == ApiClient.REASONING_NONE) or (cap_mode == ApiClient.REASONING_ONLY and not has_efforts)
	btn.disabled = is_generating or is_locked
	var pal: Dictionary = ThemeManager.get_palette()
	var is_thinking: bool = not api.fast_mode
	var ic_name: String = ("brain_lock" if is_thinking else "bolt_lock") if is_locked else ("brain" if is_thinking else "bolt")
	var accent_c: Color = pal["accent"]
	var ic_col: Color = (Color(accent_c.r, accent_c.g, accent_c.b, 0.72) if is_thinking else pal["text_muted"]) if is_locked else (accent_c if is_thinking else pal["text_muted"])
	IconManager.apply_button_icon(btn, ic_name, 17, ic_col)
	var eff_now: String = api.get_effective_reasoning_effort()
	var badge_lbl: Label = btn.get_node_or_null("EffortBadge") as Label
	if badge_lbl == null:
		badge_lbl = Label.new()
		badge_lbl.name = "EffortBadge"
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		badge_lbl.offset_right = -2
		badge_lbl.offset_bottom = 0
		badge_lbl.offset_left = -22
		badge_lbl.offset_top = -13
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		btn.add_child(badge_lbl)
	if has_efforts and is_thinking and eff_now != "" and eff_now != "none":
		badge_lbl.visible = true
		badge_lbl.text = ApiClient.format_reasoning_effort_short(eff_now)
		badge_lbl.add_theme_font_size_override("font_size", 9)
		badge_lbl.add_theme_color_override("font_color", accent_c)
	else:
		badge_lbl.visible = false
	if cap_mode == ApiClient.REASONING_NONE:
		btn.tooltip_text = "🔒 Зафиксировано моделью: без размышлений" + (" (" + cap_reason + ")" if cap_reason != "" else "") + "\nДля сброса кеша нажмите «Обновить модели» у провайдера."
	elif cap_mode == ApiClient.REASONING_ONLY and has_efforts:
		btn.tooltip_text = "🧠 Размышления (всегда вкл) · Уровень: %s\nНажмите, чтобы выбрать уровень размышлений." % ApiClient.format_reasoning_effort_ru(eff_now)
	elif cap_mode == ApiClient.REASONING_ONLY:
		btn.tooltip_text = "🔒 Зафиксировано моделью: только с размышлениями" + (" (" + cap_reason + ")" if cap_reason != "" else "") + "\nДля сброса кеша нажмите «Обновить модели» у провайдера."
	elif has_efforts:
		btn.tooltip_text = ("⚡ Быстро (без размышлений)\nНажмите, чтобы выбрать уровень размышлений." if api.fast_mode else ("🧠 Размышления · Уровень: %s\nНажмите, чтобы сменить уровень или выключить." % ApiClient.format_reasoning_effort_ru(eff_now)))
	else:
		btn.tooltip_text = "Режим: Быстро (без размышлений) — нажмите для включения размышлений" if api.fast_mode else "Режим: С размышлениями — нажмите для быстрого режима"
	CommonStyle.apply_accent_button_style(btn, is_thinking and not is_locked, 8, 4, 4)

func _on_fast_mode_toggled() -> void:
	if remote_manager != null and remote_manager.client_active:
		remote_manager.client_send_action("toggle_fast_mode")
		return
	var cap: Dictionary = api.get_model_reasoning_capability(api.base_url, api.model_name)
	var cap_mode: String = str(cap.get("mode", ApiClient.REASONING_HYBRID))
	var eff_opts: Array[String] = api.get_model_reasoning_effort_options(api.base_url, api.model_name)
	if cap_mode == ApiClient.REASONING_NONE:
		show_toast("🔒 Модель работает без размышлений (обновите модели для перепроверки)")
		_update_fast_mode_btn_ui()
		return
	if not eff_opts.is_empty():
		if status_controls_popup != null and status_controls_popup.is_open:
			status_controls_popup.close()
		_open_reasoning_effort_menu(ui.get("fast_mode_btn", null) as Control)
		return
	if cap_mode == ApiClient.REASONING_ONLY:
		show_toast("🔒 Модель работает только с размышлениями (обновите модели для перепроверки)")
		_update_fast_mode_btn_ui()
		return
	api.fast_mode = !api.fast_mode
	_user_preferred_fast_mode = api.fast_mode
	_update_fast_mode_btn_ui()
	_refresh_idle_status()
	_sync_status_controls_popup_state()
	settings_drawer.save_settings()
	show_toast("Быстрый режим" if api.fast_mode else "Режим с размышлениями")

func _update_web_search_btn_ui() -> void:
	if not ui.has("web_search_btn") or web_search_manager == null:
		return
	var btn: Button = ui["web_search_btn"] as Button
	btn.visible = true
	btn.text = ""
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pal: Dictionary = ThemeManager.get_palette()
	var is_on: bool = web_search_manager.enabled
	IconManager.apply_button_icon(btn, "globe", 17, pal["accent"] if is_on else pal["text_muted"])
	btn.tooltip_text = "Поиск в сети: ВКЛ (DuckDuckGo / Wikipedia)" if is_on else "Поиск в сети: ВЫКЛ — нажмите, чтобы включить"
	CommonStyle.apply_accent_button_style(btn, is_on, 8, 4, 4)

func _update_no_context_btn_ui() -> void:
	if not ui.has("no_context_btn"):
		return
	var btn: Button = ui["no_context_btn"]
	btn.visible = true
	var is_quest_only: bool = (story.current_mode == "game") and (sandbox_manager == null or not sandbox_manager.is_active)
	btn.disabled = is_generating or is_quest_only
	var is_compact: bool = _is_input_toggle_icon_only()
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.custom_minimum_size.x = 40.0 if is_compact else 112.0
	var ctx_on: bool = not no_context_mode
	if is_compact:
		btn.text = "✓" if ctx_on else "✕"
	else:
		btn.text = "✓ Контекст" if ctx_on else "✕ Без конт."
	if is_quest_only:
		btn.tooltip_text = "В текстовом квесте контекст управляется движком квеста"
	elif no_context_mode:
		btn.tooltip_text = "Без контекста (✕) — следующее сообщение и ответ не используют и не пополняют общий контекст"
	else:
		btn.tooltip_text = "Контекст включён (✓) — нажмите, чтобы отправить сообщение без истории диалога"
	var dark: bool = ThemeManager.is_dark()
	var pal: Dictionary = ThemeManager.get_palette()
	if is_quest_only:
		var dis_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 7, 6, 2)
		btn.add_theme_stylebox_override("normal", dis_sb)
		btn.add_theme_stylebox_override("hover", dis_sb)
		btn.add_theme_stylebox_override("pressed", dis_sb)
		btn.add_theme_stylebox_override("disabled", dis_sb)
		btn.add_theme_stylebox_override("focus", dis_sb)
		btn.add_theme_color_override("font_color", pal["text_muted"])
		btn.add_theme_color_override("font_disabled_color", pal["text_muted"])
	else:
		var fg: Color = (Color("#22c55e") if dark else Color("#15803d")) if ctx_on else (Color("#f87171") if dark else Color("#dc2626"))
		var bg_a: float = (0.16 if dark else 0.13) if ctx_on else (0.18 if dark else 0.13)
		var bd_a: float = 0.52 if dark else 0.48
		var sb_norm: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(fg.r, fg.g, fg.b, bg_a), Color(fg.r, fg.g, fg.b, bd_a), 1, 7, 6, 2)
		var sb_hov: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(fg.r, fg.g, fg.b, bg_a + 0.10), fg, 1, 7, 6, 2)
		btn.add_theme_stylebox_override("normal", sb_norm)
		btn.add_theme_stylebox_override("hover", sb_hov)
		btn.add_theme_stylebox_override("pressed", sb_hov)
		btn.add_theme_stylebox_override("disabled", sb_norm)
		btn.add_theme_stylebox_override("focus", sb_norm)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", fg)
		btn.add_theme_color_override("font_pressed_color", fg)
		btn.add_theme_color_override("font_focus_color", fg)
		btn.add_theme_color_override("font_disabled_color", Color(fg.r, fg.g, fg.b, 0.55))

func _on_no_context_toggled() -> void:
	if remote_manager != null and remote_manager.client_active:
		remote_manager.client_send_action("toggle_no_context")
		return
	no_context_mode = not no_context_mode
	if no_context_mode and temp_context_mode:
		temp_context_mode = false
		_update_temp_context_btn_ui()
	_update_no_context_btn_ui()
	_refresh_idle_status()
	_sync_status_controls_popup_state()
	show_toast("Режим «Без контекста» включён" if no_context_mode else "Обычный режим с контекстом")

func _update_temp_context_btn_ui() -> void:
	if not ui.has("temp_context_btn"):
		return
	var btn: Button = ui["temp_context_btn"]
	var is_chat: bool = (story.current_mode == "chat")
	btn.disabled = is_generating or (not is_chat)
	var is_compact: bool = _is_input_toggle_icon_only()
	var tmp_on: bool = temp_context_mode and is_chat
	if is_compact:
		btn.text = "⏳" if tmp_on else "⏱️"
	else:
		btn.text = "⏳ Вр.: Вкл" if tmp_on else "⏱️ Вр.: Выкл"
	if not is_chat:
		btn.tooltip_text = "Временный контекст доступен в режиме Чата"
	elif tmp_on:
		btn.tooltip_text = "Временный контекст ВКЛ: в запрос идут только сообщения с меткой ⏳, а новые ответы попадают во временный контекст"
	else:
		btn.tooltip_text = "Временный контекст ВЫКЛ: нажмите для отдельного временного контекста без загрязнения основной ветки"
	var dark: bool = ThemeManager.is_dark()
	var pal: Dictionary = ThemeManager.get_palette()
	if not is_chat:
		var dis_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 7, 5, 2)
		btn.add_theme_stylebox_override("normal", dis_sb)
		btn.add_theme_stylebox_override("hover", dis_sb)
		btn.add_theme_stylebox_override("pressed", dis_sb)
		btn.add_theme_stylebox_override("disabled", dis_sb)
		btn.add_theme_color_override("font_color", pal["text_muted"])
		btn.add_theme_color_override("font_disabled_color", pal["text_muted"])
	else:
		var fg: Color = (Color("#f59e0b") if dark else Color("#b45309")) if tmp_on else pal["text_muted"]
		var bg_c: Color = Color(fg.r, fg.g, fg.b, 0.18 if dark else 0.14) if tmp_on else pal["bg_subtle"]
		var bd_c: Color = Color(fg.r, fg.g, fg.b, 0.56 if dark else 0.50) if tmp_on else pal["border"]
		var sb_norm: StyleBoxFlat = CommonStyle.make_flat_stylebox(bg_c, bd_c, 1, 7, 5, 2)
		var sb_hov: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(fg.r, fg.g, fg.b, 0.26 if dark else 0.20), fg, 1, 7, 5, 2)
		btn.add_theme_stylebox_override("normal", sb_norm)
		btn.add_theme_stylebox_override("hover", sb_hov)
		btn.add_theme_stylebox_override("pressed", sb_hov)
		btn.add_theme_stylebox_override("focus", sb_norm)
		btn.add_theme_stylebox_override("disabled", sb_norm)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", fg)
		btn.add_theme_color_override("font_pressed_color", fg)
		btn.add_theme_color_override("font_focus_color", fg)
		btn.add_theme_color_override("font_disabled_color", Color(fg.r, fg.g, fg.b, 0.55))

func _on_temp_context_toggled() -> void:
	if remote_manager != null and remote_manager.client_active:
		remote_manager.client_send_action("toggle_temp_context")
		return
	temp_context_mode = not temp_context_mode
	if temp_context_mode and no_context_mode:
		no_context_mode = false
		_update_no_context_btn_ui()
	_update_temp_context_btn_ui()
	_refresh_idle_status()
	_sync_status_controls_popup_state()
	show_toast("Временный контекст включён" if temp_context_mode else "Обычный контекст активен")

func _count_context_stats() -> Dictionary:
	var cur_frame: int = Engine.get_process_frames()
	var log_sz: int = story.chat_story_log.size() if story != null else 0
	if cur_frame == _ctx_stats_frame and log_sz == _ctx_stats_log_size and not _ctx_stats_cache.is_empty():
		return _ctx_stats_cache
	var total_msgs: int = 0
	var main_on: int = 0
	var temp_on: int = 0
	var temp_chars: int = 0
	var temp_msgs: Array = []
	for entry_var in story.chat_story_log:
		if entry_var is Dictionary:
			var e: Dictionary = entry_var
			var act_s: String = str(e.get("action", "")).strip_edges()
			var nar_s: String = str(e.get("narrative", "")).strip_edges()
			if act_s != "":
				total_msgs += 1
				if bool(e.get("user_in_context", true)):
					main_on += 1
				if bool(e.get("user_temp_context", false)):
					temp_on += 1
					temp_chars += act_s.length()
					temp_msgs.append({"role": "user", "content": act_s})
			if nar_s != "":
				total_msgs += 1
				if bool(e.get("assistant_in_context", true)):
					main_on += 1
				if bool(e.get("assistant_temp_context", false)):
					temp_on += 1
					temp_chars += nar_s.length()
					temp_msgs.append({"role": "assistant", "content": nar_s})
	if temp_on == 0:
		_cached_temp_on = 0
		_cached_temp_chars = 0
		_cached_temp_tokens = 0
	elif temp_on != _cached_temp_on or temp_chars != _cached_temp_chars:
		_cached_temp_on = temp_on
		_cached_temp_chars = temp_chars
		_cached_temp_tokens = ApiClient.estimate_messages_tokens(temp_msgs)
	_ctx_stats_cache = {
		"total": total_msgs,
		"main_on": main_on,
		"temp_on": temp_on,
		"temp_tokens": _cached_temp_tokens
	}
	_ctx_stats_frame = cur_frame
	_ctx_stats_log_size = log_sz
	return _ctx_stats_cache

func _get_active_modes_short_summary() -> String:
	var tags: PackedStringArray = PackedStringArray()
	if project_manager != null and project_manager.is_active:
		tags.append("Проект: %s (%s)" % [project_manager.get_active_project_name(), ProjectModeManager.get_agent_mode_short_label(project_manager.agent_mode)])
	if api != null:
		tags.append("Быстро" if api.fast_mode else "Мысли")
	if web_search_manager != null and web_search_manager.enabled:
		tags.append("Сеть")
	if no_context_mode:
		tags.append("Без контекста")
	elif temp_context_mode:
		tags.append("Врем. контекст")
	if not pending_attachments.is_empty():
		tags.append("Файлов: %d" % pending_attachments.size())
	return " · ".join(tags)

func _get_idle_status_text() -> String:
	var mode_tags: String = _get_active_modes_short_summary()
	var sfx: String = (" · " + mode_tags) if mode_tags != "" else ""
	if story == null or story.current_mode != "chat":
		return "Готово" + sfx
	if temp_context_mode:
		var st_t: Dictionary = _count_context_stats()
		return "Временный контекст: %d сообщ. (~%s tok)%s" % [int(st_t["temp_on"]), _format_compact_num(int(st_t["temp_tokens"])), sfx]
	if no_context_mode:
		var clean_tags: String = mode_tags.replace(" · Без контекста", "").replace("Без контекста · ", "").replace("Без контекста", "").strip_edges()
		return "Без контекста · разовый запрос" + ((" · " + clean_tags) if clean_tags != "" else "")
	var st_m: Dictionary = _count_context_stats()
	if int(st_m["total"]) > 0:
		return "Контекст: %d/%d сообщ. (~%s tok)%s" % [int(st_m["main_on"]), int(st_m["total"]), _format_compact_num(story.chat_context_tokens), sfx]
	return "Модель готова" + sfx

func _refresh_idle_status() -> void:
	_sync_status_controls_popup_state()
	if is_generating or is_bg_expanding or not ui.has("live_status_label"):
		_update_inline_update_bar()
		return
	ui["live_status_label"].text = _get_idle_status_text()
	_set_live_status_color(temp_context_mode or no_context_mode)
	_update_inline_update_bar()

func _refresh_context_ui_light() -> void:
	var mode_tok: int = story.game_tokens if story.current_mode == "game" else story.chat_tokens
	var ctx_tok: int = story.game_context_tokens if story.current_mode == "game" else story.chat_context_tokens
	var v_dict: Dictionary = vendor_manager.find_vendor_by_url(api.base_url) if vendor_manager != null else {}
	var v_short: String = str(v_dict.get("name", "")).split("(")[0].strip_edges() if not v_dict.is_empty() else ""
	var is_fav: bool = vendor_manager != null and vendor_manager.is_favorite(str(v_dict.get("id", api.base_url)), api.model_name)
	var prefix: String = "★ " if is_fav else "🤖 "
	var vendor_part: String = (" · " + v_short) if v_short != "" else ""
	var is_compact: bool = layout != null and (layout.is_mobile_view or layout.is_compact_bar)
	var tok_summary: String = _format_tokens_summary(mode_tok, ctx_tok)
	var lim_str: String = _format_ctx_limit(_get_active_context_limit())
	var cutout_on: bool = ui.has("cutout_status_bar") and (ui["cutout_status_bar"] as Control).visible
	var model_head: String = ("%s%s ▾" % [prefix, api.model_name]) if is_compact else ("%s%s%s ▾" % [prefix, api.model_name, vendor_part])
	var btn_parts: Array[String] = [model_head]
	if (not cutout_on) or (not is_compact):
		btn_parts.append(tok_summary)
	if _update_status_text != "":
		btn_parts.append(_update_status_text)
	ui["smart_bar_button"].text = " · ".join(btn_parts)
	ui["smart_bar_button"].tooltip_text = "%s%s%s | %d tok | контекст %d/%s%s (клик — выбор модели)" % [
		prefix, api.model_name, vendor_part, mode_tok, ctx_tok, lim_str,
		(" | " + _update_status_text) if _update_status_text != "" else ""
	]
	_update_cutout_status_bar()
	_update_bulk_context_buttons_ui()
	_refresh_idle_status()
	_sync_compress_button_state()

func _update_bulk_context_buttons_ui() -> void:
	var show_bulk: bool = (story != null and story.current_mode == "chat")
	var st: Dictionary = _count_context_stats() if show_bulk else {"total": 0, "main_on": 0, "temp_on": 0}
	var dark: bool = ThemeManager.is_dark()
	var pal: Dictionary = ThemeManager.get_palette()
	var compact_lbl: bool = layout != null and (layout.is_mobile_view or layout.is_compact_bar)
	if ui.has("bulk_context_btn") and ui["bulk_context_btn"] is Button:
		var bm: Button = ui["bulk_context_btn"] as Button
		bm.visible = show_bulk
		if show_bulk:
			var any_main: bool = int(st["main_on"]) > 0
			bm.text = ("☑" if any_main else "☐") if compact_lbl else ("☑ Все" if any_main else "☐ Все")
			bm.tooltip_text = "Массово: исключить ВСЕ сообщения из основного контекста (%d/%d)" % [int(st["main_on"]), int(st["total"])] if any_main else "Массово: включить ВСЕ сообщения в основной контекст"
			var bm_sig: int = (2 if dark else 0) + (1 if any_main else 0)
			if int(bm.get_meta("_bulk_sig", -1)) != bm_sig:
				bm.set_meta("_bulk_sig", bm_sig)
				var fg: Color = (Color("#22c55e") if dark else Color("#15803d")) if any_main else (Color("#f87171") if dark else Color("#dc2626"))
				var sb_n: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(fg.r, fg.g, fg.b, 0.14 if dark else 0.11), Color(fg.r, fg.g, fg.b, 0.65), 2, 8, 6, 2)
				var sb_h: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(fg.r, fg.g, fg.b, 0.25 if dark else 0.20), fg, 2, 8, 6, 2)
				bm.add_theme_stylebox_override("normal", sb_n)
				bm.add_theme_stylebox_override("hover", sb_h)
				bm.add_theme_stylebox_override("pressed", sb_h)
				bm.add_theme_color_override("font_color", fg)
				bm.add_theme_color_override("font_hover_color", fg)
	if ui.has("bulk_temp_context_btn") and ui["bulk_temp_context_btn"] is Button:
		var bt: Button = ui["bulk_temp_context_btn"] as Button
		bt.visible = show_bulk
		if show_bulk:
			var any_tmp: bool = int(st["temp_on"]) > 0
			bt.text = ("⏳+" if any_tmp else "⏱️+") if compact_lbl else ("⏳ Все" if any_tmp else "⏱️ Все")
			bt.tooltip_text = "Массово: убрать ВСЕ сообщения из временного контекста (%d)" % int(st["temp_on"]) if any_tmp else "Массово: добавить ВСЕ сообщения во временный контекст"
			var bt_sig: int = (2 if dark else 0) + (1 if any_tmp else 0)
			if int(bt.get_meta("_bulk_sig", -1)) != bt_sig:
				bt.set_meta("_bulk_sig", bt_sig)
				var fg_t: Color = (Color("#f59e0b") if dark else Color("#b45309")) if any_tmp else pal["text_muted"]
				var bg_t: Color = Color(fg_t.r, fg_t.g, fg_t.b, 0.16 if dark else 0.13) if any_tmp else pal["bg_subtle"]
				var bd_t: Color = Color(fg_t.r, fg_t.g, fg_t.b, 0.68) if any_tmp else pal["border"]
				var sb_tn: StyleBoxFlat = CommonStyle.make_flat_stylebox(bg_t, bd_t, 2, 8, 6, 2)
				var sb_th: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(fg_t.r, fg_t.g, fg_t.b, 0.26 if dark else 0.20), fg_t, 2, 8, 6, 2)
				bt.add_theme_stylebox_override("normal", sb_tn)
				bt.add_theme_stylebox_override("hover", sb_th)
				bt.add_theme_stylebox_override("pressed", sb_th)
				bt.add_theme_color_override("font_color", fg_t)
				bt.add_theme_color_override("font_hover_color", fg_t)

func _on_bulk_main_context_pressed() -> void:
	if story.current_mode != "chat" or story.chat_story_log.is_empty():
		return
	var st: Dictionary = _count_context_stats()
	var target_val: bool = (int(st["main_on"]) == 0)
	for entry_var in story.chat_story_log:
		if entry_var is Dictionary:
			var e: Dictionary = entry_var
			e["user_in_context"] = target_val
			e["assistant_in_context"] = target_val
	_recalculate_chat_context_tokens()
	NarrativeManager.update_all_context_visuals(ui, story.chat_story_log)
	_refresh_context_ui_light()
	_trigger_auto_save()
	show_toast("☑ Все сообщения включены в основной контекст" if target_val else "☐ Все сообщения исключены из основного контекста")

func _on_bulk_temp_context_pressed() -> void:
	if story.current_mode != "chat" or story.chat_story_log.is_empty():
		return
	var st: Dictionary = _count_context_stats()
	var target_val: bool = (int(st["temp_on"]) == 0)
	for entry_var in story.chat_story_log:
		if entry_var is Dictionary:
			var e: Dictionary = entry_var
			e["user_temp_context"] = target_val
			e["assistant_temp_context"] = target_val
	NarrativeManager.update_all_context_visuals(ui, story.chat_story_log)
	_refresh_context_ui_light()
	_trigger_auto_save()
	show_toast("⏳ Все сообщения добавлены во временный контекст" if target_val else "⏱️ Временный контекст очищен")

func _on_web_search_toggled() -> void:
	if remote_manager != null and remote_manager.client_active:
		remote_manager.client_send_action("toggle_web_search")
		return
	if web_search_manager == null:
		return
	web_search_manager.enabled = not web_search_manager.enabled
	if settings_drawer != null:
		settings_drawer.web_search_enabled = web_search_manager.enabled
		settings_drawer.save_settings()
	_update_web_search_btn_ui()
	_refresh_idle_status()
	_sync_status_controls_popup_state()
	show_toast("Поиск в сети включён" if web_search_manager.enabled else "Поиск в сети выключен")

func _play_scene_fade_in(targets: Array) -> void:
	_scene_fade_gen += 1
	var my_gen: int = _scene_fade_gen
	var valid_ctrls: Array[Control] = []
	for t in targets:
		if t is Control and is_instance_valid(t) and (t as Control).visible:
			var c: Control = t as Control
			CommonStyle._kill_anim_tween(c)
			c.modulate.a = 0.82
			valid_ctrls.append(c)
	if valid_ctrls.is_empty() or my_gen != _scene_fade_gen:
		return
	for c in valid_ctrls:
		if is_instance_valid(c):
			var tw: Tween = c.create_tween()
			c.set_meta("_mw_anim_tw", tw)
			tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(c, "modulate:a", 1.0, 0.11)

func set_mode(mode: String) -> void:
	var prev_mode: String = story.current_mode
	var is_switching: bool = _mode_initialized and (prev_mode != mode)
	if _mode_initialized:
		NarrativeManager.save_active_mode_job(ui, prev_mode)
		if ui.has("messages_scroll"):
			var sc_prev: ScrollContainer = ui["messages_scroll"] as ScrollContainer
			if sc_prev != null and is_instance_valid(sc_prev) and sc_prev.visible:
				var prev_max: float = NarrativeManager.get_max_scroll(sc_prev)
				var dist_b: float = maxf(0.0, prev_max - float(sc_prev.scroll_vertical))
				_mode_scroll_from_bottom[prev_mode] = 0.0 if dist_b <= 24.0 else dist_b
				var refs_d: Variant = ui.get("msg_card_refs", {})
				if refs_d is Dictionary and (refs_d as Dictionary).size() > 0:
					_mode_rendered_count[prev_mode] = (refs_d as Dictionary).size()
	_mode_initialized = true
	if mode != "game" and sandbox_manager != null:
		sandbox_manager.set_game_focus(false)
	elif mode == "game" and _pending_sandbox_restore_for_game and sandbox_manager != null and sandbox_manager.has_last_state():
		_pending_sandbox_restore_for_game = false
		sandbox_manager.restore_last_state()
	story.current_mode = mode
	ui["_restore_scroll_from_bottom"] = float(_mode_scroll_from_bottom.get(mode, 0.0))
	ui["_restore_tail_count"] = int(_mode_rendered_count.get(mode, 4))
	var sb_on: bool = (mode == "game") and sandbox_manager != null and sandbox_manager.is_active
	layout.apply_mode_visibility(mode, is_generating, quest.is_game_active, sb_on)
	if mcp_agent != null:
		mcp_agent.set_banner_visible_for_mode(mode)
	_update_project_banner()
	_sync_relief_background()
	_update_root_margins()
	_update_no_context_btn_ui()
	_sync_compress_button_state()
	_apply_svg_icons_theme()
	_sync_status_controls_popup_state()
	update_smartbar_ui()
	var active_log: Array = story.get_active_log()
	if is_switching and NarrativeManager.can_reuse_mode_cache(ui, active_log, mode, layout.current_font_size):
		_kb_anim_lock_until_ms = 0
		_kb_locked_bottom_y = -1.0
		ui["_kb_anim_lock_until_ms"] = 0
		if mode == "game" and not sb_on:
			refresh_choices()
		_sync_feed_spacers()
		NarrativeManager.activate_cached_mode(ui, mode)
		NarrativeManager.set_live_stream_visible_for_mode(ui, mode)
		_refresh_queue_placeholders_ui()
		call_deferred("_sync_feed_spacers")
	else:
		rebuild_narrative()
		NarrativeManager.set_live_stream_visible_for_mode(ui, mode)
	if is_switching:
		var fade_targets: Array = []
		for k in ["messages_scroll", "welcome_scroll", "choices_scroll"]:
			if ui.has(k):
				fade_targets.append(ui[k])
		if sandbox_manager != null and sandbox_manager.sandbox_panel != null:
			fade_targets.append(sandbox_manager.sandbox_panel)
		_play_scene_fade_in(fade_targets)
	if _tray_has_unread_response:
		call_deferred("_check_clear_tray_unread_on_view")
	_trigger_auto_save()

func _rebuild_narrative_preserve_scroll() -> void:
	var sc: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
	var prev_scroll: int = sc.scroll_vertical if sc != null else 0
	NarrativeManager.render_messages(
		ui,
		story.get_active_log(),
		story.current_mode,
		layout.current_font_size,
		_on_toggle_think_index,
		func(_txt: String): show_toast("📋 Сообщение скопировано"),
		_on_toggle_context_index,
		_on_toggle_temp_context_index,
		_on_delete_message_index
	)
	refresh_choices()
	if sc != null:
		call_deferred("_restore_messages_scroll", prev_scroll)

func _restore_messages_scroll(target_y: int) -> void:
	var sc: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
	if sc == null or not is_instance_valid(sc):
		return
	await get_tree().process_frame
	if is_instance_valid(sc):
		sc.scroll_vertical = maxi(0, target_y)

func append_latest_narrative_entry() -> void:
	_kb_anim_lock_until_ms = 0
	_kb_locked_bottom_y = -1.0
	ui["_kb_anim_lock_until_ms"] = 0
	var log_arr: Array = story.get_active_log()
	if log_arr.is_empty():
		rebuild_narrative()
		return
	# Сначала обновляем варианты действий и нижний спейсер, чтобы smart_scroll сразу учитывал высоту кнопок выбора!
	refresh_choices()
	_sync_feed_spacers()
	var keep_scroll: bool = _user_scrolled_up_during_gen
	if ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
		var live_auto: bool = bool((ui["_live_stream_state"] as Dictionary).get("auto_scroll", true))
		if live_auto:
			keep_scroll = false
			_user_scrolled_up_during_gen = false
		else:
			keep_scroll = true
	if keep_scroll:
		ui["_preserve_scroll_on_append"] = true
	NarrativeManager.append_entry_cards(
		ui,
		log_arr,
		log_arr.size() - 1,
		story.current_mode,
		layout.current_font_size,
		_on_toggle_think_index,
		func(_txt: String): show_toast("📋 Сообщение скопировано"),
		_on_toggle_context_index,
		_on_toggle_temp_context_index,
		_on_delete_message_index
	)
	_refresh_queue_placeholders_ui()
	call_deferred("_sync_feed_spacers")

func resume_feed_autoscroll() -> void:
	_user_scrolled_up_during_gen = false
	NarrativeManager.scroll_to_bottom_and_resume_autoscroll(ui)

func rebuild_narrative() -> void:
	_kb_anim_lock_until_ms = 0
	_kb_locked_bottom_y = -1.0
	ui["_kb_anim_lock_until_ms"] = 0
	# Сначала обновляем варианты действий и нижний спейсер, чтобы smart_scroll сразу учитывал высоту кнопок выбора!
	refresh_choices()
	_sync_feed_spacers()
	NarrativeManager.render_messages(
		ui,
		story.get_active_log(),
		story.current_mode,
		layout.current_font_size,
		_on_toggle_think_index,
		func(_txt: String): show_toast("📋 Сообщение скопировано"),
		_on_toggle_context_index,
		_on_toggle_temp_context_index,
		_on_delete_message_index
	)
	_refresh_queue_placeholders_ui()
	call_deferred("_sync_feed_spacers")

func _on_toggle_think_index(idx: int) -> void:
	var log_arr: Array = story.get_active_log()
	if idx >= 0 and idx < log_arr.size():
		log_arr[idx]["thinking_expanded"] = not bool(log_arr[idx].get("thinking_expanded", false))
		if remote_manager != null and remote_manager.client_active and log_arr[idx] is Dictionary:
			var te_d: Dictionary = log_arr[idx] as Dictionary
			var tk_key: String = str(te_d.get("timestamp", "")) + "|" + str(te_d.get("narrative", "")).substr(0, 24)
			if tk_key != "|":
				_remote_expanded_think_keys[tk_key] = bool(te_d.get("thinking_expanded", false))
		var updated_in_place: bool = NarrativeManager.rebuild_single_entry_in_place(
			ui,
			log_arr,
			idx,
			story.current_mode,
			layout.current_font_size,
			_on_toggle_think_index,
			func(_txt: String): show_toast("📋 Сообщение скопировано"),
			_on_toggle_context_index,
			_on_toggle_temp_context_index,
			_on_delete_message_index
		)
		if not updated_in_place:
			_rebuild_narrative_preserve_scroll()
		call_deferred("_sync_feed_vscrollbar_values")
		_trigger_auto_save()

func _on_toggle_context_index(idx: int, is_user_msg: bool) -> void:
	if story.current_mode != "chat":
		return
	if remote_manager != null and remote_manager.client_active:
		var off_c: int = int(_remote_local_backup.get("remote_tail_offset", 0))
		remote_manager.client_send_action("toggle_context_entry", {"index": off_c + idx, "is_user": is_user_msg})
		return
	var log_arr: Array = story.chat_story_log
	if idx < 0 or idx >= log_arr.size() or not (log_arr[idx] is Dictionary):
		return
	var e: Dictionary = log_arr[idx]
	var key: String = "user_in_context" if is_user_msg else "assistant_in_context"
	var next_val: bool = not bool(e.get(key, true))
	e[key] = next_val
	_recalculate_chat_context_tokens()
	NarrativeManager.update_message_context_visuals(ui, idx, e)
	_refresh_context_ui_light()
	_trigger_auto_save()
	show_toast("✓ Сообщение включено в контекст" if next_val else "⊘ Сообщение исключено из контекста")

func _on_toggle_temp_context_index(idx: int, is_user_msg: bool) -> void:
	if story.current_mode != "chat":
		return
	if remote_manager != null and remote_manager.client_active:
		var off_t: int = int(_remote_local_backup.get("remote_tail_offset", 0))
		remote_manager.client_send_action("toggle_temp_context_entry", {"index": off_t + idx, "is_user": is_user_msg})
		return
	var log_arr: Array = story.chat_story_log
	if idx < 0 or idx >= log_arr.size() or not (log_arr[idx] is Dictionary):
		return
	var e: Dictionary = log_arr[idx]
	var key: String = "user_temp_context" if is_user_msg else "assistant_temp_context"
	var next_val: bool = not bool(e.get(key, false))
	e[key] = next_val
	NarrativeManager.update_message_context_visuals(ui, idx, e)
	_refresh_context_ui_light()
	_trigger_auto_save()
	show_toast("⏳ Сообщение добавлено во временный контекст" if next_val else "⏱️ Сообщение убрано из временного контекста")

func _on_delete_message_index(idx: int, is_user_msg: bool) -> void:
	if story.current_mode != "chat":
		return
	if remote_manager != null and remote_manager.client_active:
		var off_d: int = int(_remote_local_backup.get("remote_tail_offset", 0))
		remote_manager.client_send_action("delete_message", {"index": off_d + idx, "is_user": is_user_msg})
		return
	if is_generating:
		show_toast("Дождитесь завершения текущей генерации")
		return
	var log_arr: Array = story.get_active_log()
	if idx < 0 or idx >= log_arr.size() or not (log_arr[idx] is Dictionary):
		return
	var e: Dictionary = log_arr[idx]
	if is_user_msg:
		e["action"] = ""
		e.erase("user_timestamp")
		e.erase("user_stats")
		e.erase("is_system_trigger")
		e.erase("action_collapsed_title")
		e.erase("action_collapsed_body")
		e["user_in_context"] = false
		e["user_temp_context"] = false
	else:
		e["narrative"] = ""
		e["thinking"] = ""
		e.erase("stats")
		e.erase("mcp_calls")
		e.erase("meta")
		e.erase("step_issue_label")
		e["assistant_in_context"] = false
		e["assistant_temp_context"] = false
	var entry_removed: bool = false
	var has_any_mcp: bool = (e.get("mcp_calls", []) is Array and not (e.get("mcp_calls", []) as Array).is_empty())
	if str(e.get("action", "")).strip_edges() == "" and str(e.get("narrative", "")).strip_edges() == "" and str(e.get("thinking", "")).strip_edges() == "" and str(e.get("step_issue_label", "")).strip_edges() == "" and not has_any_mcp:
		log_arr.remove_at(idx)
		entry_removed = true
	NarrativeManager.remove_entry_part_in_place(ui, idx, is_user_msg, entry_removed)
	if story.current_mode == "chat":
		_recalculate_chat_context_tokens()
		_refresh_context_ui_light()
	else:
		update_smartbar_ui()
	call_deferred("_sync_feed_vscrollbar_values")
	_trigger_auto_save()
	show_toast("🗑 Сообщение удалено из истории и контекста")

func refresh_choices() -> void:
	if choice_manager:
		choice_manager.refresh(is_generating)
	if layout != null:
		layout.call_deferred("update_choices_scroll_height")
	call_deferred("_sync_feed_spacers")

func _on_meta_clicked(meta: Variant) -> void:
	var s: String = str(meta).strip_edges()
	if s.begins_with("toggle_think_"):
		var idx = int(s.substr(13))
		var log_arr = story.get_active_log()
		if idx >= 0 and idx < log_arr.size():
			log_arr[idx]["thinking_expanded"] = !log_arr[idx].get("thinking_expanded", false)
			rebuild_narrative()
			_trigger_auto_save()
	elif s.begins_with("https://") or s.begins_with("http://"):
		OS.shell_open(s)
	elif s.to_lower().begins_with("www."):
		OS.shell_open("https://" + s)

func _on_copy_all_pressed() -> void:
	if sandbox_manager and sandbox_manager.is_active:
		sandbox_manager.copy_current_content()
		return
	var transcript: String = NarrativeManager.build_plain_transcript(story.get_active_log(), story.current_mode)
	if transcript == "" and ui.has("narrative_box"):
		transcript = ui["narrative_box"].get_parsed_text()
	DisplayServer.clipboard_set(transcript)
	show_toast("📋 Весь диалог скопирован в буфер обмена!")

func show_toast(text: String) -> void:
	ui["live_status_label"].text = text
	_set_live_status_color(true)
	await get_tree().create_timer(2.5).timeout
	if not is_generating and not is_bg_expanding and ui.has("live_status_label"):
		_refresh_idle_status()

func update_character_ui() -> void:
	var stats_text = ""
	for k in quest.stats:
		var icon = "❤️" if k == "HP" else "⏳"
		stats_text += "%s %s: %s   " % [icon, k, str(quest.stats[k])]
	ui["stats_label"].text = stats_text

	for child in ui["inventory_container"].get_children(): child.queue_free()
	for item in quest.inventory:
		var tag = Button.new()
		tag.text = CommonStyle.strip_entity_tags(str(item))
		tag.disabled = true
		GameStyle.style_inventory_tag(tag)
		ui["inventory_container"].add_child(tag)
	if ui.has("char_panel") and ui["char_panel"] is Control:
		GameStyle.style_character_panel(ui["char_panel"], layout != null and layout.is_mobile_view)

func set_ui_locked(locked: bool) -> void:
	var was_generating: bool = is_generating
	is_generating = locked
	ui["_is_generating_now"] = locked
	if not locked and ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
		(ui["_live_stream_state"] as Dictionary)["auto_scroll"] = false
	if locked:
		_tray_has_error = false
		_tray_has_unread_response = false
		_tray_unread_mode = ""
		_user_scrolled_up_during_gen = false
	elif was_generating and not _tray_has_error:
		var paused_by_agent: bool = (story != null and story.current_mode == "chat" and mcp_agent != null and mcp_agent.is_paused())
		if not paused_by_agent:
			if not _is_window_active_and_focused() or _user_scrolled_up_during_gen or not _is_feed_scrolled_to_latest_response():
				_tray_has_unread_response = true
				_tray_unread_mode = story.current_mode if story != null else "chat"
			_user_scrolled_up_during_gen = false
	_update_tray_indicator()
	var game_focus_locked: bool = sandbox_manager != null and sandbox_manager.is_game_focused
	ui["input_text_edit"].editable = not game_focus_locked
	ui["send_button"].disabled = false
	if not locked:
		_stop_holding = false
		_stop_hold_elapsed = 0.0
	_refresh_send_stop_button()
	_update_fast_mode_btn_ui()
	if ui.has("web_search_btn"):
		ui["web_search_btn"].disabled = locked
	_update_no_context_btn_ui()
	_update_temp_context_btn_ui()
	_sync_compress_button_state()
	_sync_status_controls_popup_state()
	if not locked and _pending_post_agent_action != "":
		var pa: String = _pending_post_agent_action
		_pending_post_agent_action = ""
		call_deferred("_run_post_agent_action", pa)

	if not locked and not is_bg_expanding:
		_refresh_idle_status()
		ui["live_thinking_toggle_btn"].visible = false
		ui["live_thinking_box"].visible = false

	refresh_choices()

func begin_live_stream(user_text: String, status_text: String = "", target_mode: String = "", user_attachments: Array = [], sender_device: String = "", system_title: String = "", is_system_trigger: bool = false) -> void:
	_think_loop_buf = ""
	_think_loop_last_check_len = 0
	_live_stream_text = ""
	_live_stream_clean_text = ""
	_live_stream_shown_len = 0
	_live_stream_reveal_accum = 0.0
	_live_stream_status = status_text
	_live_stream_dirty = false
	_live_stream_last_render_ms = 0
	_live_thinking_pending = ""
	_live_thinking_flush_ms = 0
	var eff_mode: String = target_mode if target_mode != "" else story.current_mode
	NarrativeManager.begin_live_stream_card(ui, user_text, status_text, eff_mode, layout.current_font_size, story.current_mode, user_attachments, sender_device, system_title, is_system_trigger)

func reset_live_stream_turn(status_text: String = "") -> void:
	_live_stream_text = ""
	_live_stream_clean_text = ""
	_live_stream_shown_len = 0
	_live_stream_reveal_accum = 0.0
	_live_stream_status = status_text
	_live_stream_dirty = false
	_live_stream_last_render_ms = 0
	_think_loop_buf = ""
	_think_loop_last_check_len = 0
	NarrativeManager.reset_live_stream_body_for_next_step(ui, status_text, layout.current_font_size)

func commit_agent_step_card_to_ui(next_status: String = "", next_user_text: String = "", next_user_atts: Array = [], next_sender_device: String = "", next_collapsed_title: String = "", _next_collapsed_body: String = "", next_is_system: bool = false) -> void:
	if _pending_sender_device != "" and story != null and not story.chat_story_log.is_empty():
		var last_ag_v: Variant = story.chat_story_log[story.chat_story_log.size() - 1]
		if last_ag_v is Dictionary:
			var last_ag_d: Dictionary = last_ag_v as Dictionary
			if str(last_ag_d.get("action", "")).strip_edges() != "" and not bool(last_ag_d.get("is_system_trigger", false)) and str(last_ag_d.get("sender_device", "")).strip_edges() == "":
				last_ag_d["sender_device"] = _pending_sender_device
				_pending_sender_device = ""
	var next_sdev_clean: String = "" if next_is_system else next_sender_device.strip_edges()
	if next_sdev_clean != "":
		_pending_sender_device = next_sdev_clean
	clear_live_stream()
	if ui.has("live_thinking_box") and ui["live_thinking_box"] is RichTextLabel and is_instance_valid(ui["live_thinking_box"]):
		(ui["live_thinking_box"] as RichTextLabel).clear()
		(ui["live_thinking_box"] as RichTextLabel).visible = false
	if ui.has("live_thinking_toggle_btn") and ui["live_thinking_toggle_btn"] is Control and is_instance_valid(ui["live_thinking_toggle_btn"]):
		(ui["live_thinking_toggle_btn"] as Control).visible = false
	if story != null and story.current_mode == "chat":
		append_latest_narrative_entry()
	else:
		NarrativeManager.invalidate_mode_cache(ui, "chat")
	update_smartbar_ui()
	begin_live_stream(next_user_text, next_status, "chat", next_user_atts, next_sdev_clean, next_collapsed_title, next_is_system)
	save_live_recovery_checkpoint(true)

func set_live_stream_status(status_text: String) -> void:
	_live_stream_status = status_text
	if ui.has("live_stream_status_lbl") and ui["live_stream_status_lbl"] is Label and is_instance_valid(ui["live_stream_status_lbl"]):
		var st_l: Label = ui["live_stream_status_lbl"] as Label
		st_l.text = status_text
		st_l.visible = status_text.strip_edges() != ""
	var st_d: Dictionary = ui.get("_live_stream_state", {}) as Dictionary
	var w_l_v: Variant = st_d.get("wait_lbl", null)
	if w_l_v is Label and is_instance_valid(w_l_v) and status_text.strip_edges() != "":
		(w_l_v as Label).text = status_text

func update_live_stream_traces(traces: Array) -> void:
	if layout == null:
		return
	if not ui.has("live_stream_traces_box"):
		return
	NarrativeManager.sync_live_stream_traces(ui, traces, layout.current_font_size, Callable(self, "_on_live_code_copied"))
	if story != null and story.current_mode == "chat":
		NarrativeManager.pin_live_stream_bottom_if_needed(ui)

func clear_live_stream() -> void:
	_live_stream_text = ""
	_live_stream_clean_text = ""
	_live_stream_shown_len = 0
	_live_stream_reveal_accum = 0.0
	_live_stream_status = ""
	_live_stream_dirty = false
	_live_thinking_pending = ""
	_live_thinking_flush_ms = 0
	_live_status_text = ""
	_live_elapsed_sec = 0.0
	_live_output_tokens = 0
	_live_thinking_text = ""
	NarrativeManager.clear_live_stream_card(ui)

func _on_live_code_copied(_txt: String) -> void:
	show_toast("📋 Код скопирован")

func _on_stream_status_changed(status_text: String, elapsed: float, tokens: int) -> void:
	_live_status_text = status_text
	_live_elapsed_sec = elapsed
	_live_output_tokens = tokens
	ui["live_status_label"].text = "%s (⏱️ %.1fs | 🔢 %d tok)" % [status_text, elapsed, tokens]
	if "🔄" in status_text:
		set_live_stream_status(status_text)
	_set_live_status_color(true)

func _on_token_received(delta: String) -> void:
	var is_chat_gen: bool = (_active_gen_mode == "chat") or (_active_gen_mode == "" and story.current_mode == "chat")
	if is_chat_gen:
		if not ui.has("live_stream_body"):
			begin_live_stream("", "✍️ Ответ...", "chat")
		_live_stream_text += delta
		if _live_stream_text.find("<") == -1 and _live_stream_text.find("```") == -1 and not _live_stream_text.ends_with("`"):
			_live_stream_clean_text = _live_stream_text.strip_edges(true, false)
		else:
			var prev_clean_len: int = _live_stream_clean_text.length()
			_live_stream_clean_text = NarrativeManager.clean_live_stream_preview(_live_stream_text)
			if _live_stream_clean_text.length() == prev_clean_len:
				var raw_low: String = _live_stream_text.to_lower()
				if raw_low.contains("mcp_call") or raw_low.contains("<tool_call") or raw_low.contains("```tool_call"):
					var prep_st: String = "🧩 Готовлю вызов инструмента..."
					if _live_stream_status != prep_st:
						set_live_stream_status(prep_st)
		if _live_stream_shown_len == 0 and _live_stream_clean_text != "":
			_live_stream_shown_len = mini(6, _live_stream_clean_text.length())
			_live_stream_reveal_accum = 0.0
			_live_stream_dirty = false
			NarrativeManager.update_live_stream_card(ui, _live_stream_clean_text.substr(0, _live_stream_shown_len), _live_stream_status, layout.current_font_size, Callable(self, "_on_live_code_copied"), true)
			if story.current_mode == "chat":
				NarrativeManager.pin_live_stream_bottom_if_needed(ui)
		save_live_recovery_checkpoint(false)

func _normalize_loop_token(s: String) -> String:
	var out: String = s.to_lower().strip_edges()
	for ch in [".", ",", "!", "?", ":", ";", "\"", "'", "(", ")", "[", "]", "-", "—", "•", "*"]:
		out = out.replace(ch, "")
	return out.strip_edges()

func _detect_reasoning_loop(buf: String) -> bool:
	if buf.length() < 56:
		return false
	var tail: String = buf.substr(maxi(0, buf.length() - 2000))
	# 1) Длинные дословные повторы фраз
	if tail.length() >= 1200:
		for clen in [48, 84, 128]:
			if tail.length() >= clen * 4:
				var probe: String = tail.substr(tail.length() - clen).strip_edges()
				if probe.length() >= 28 and tail.count(probe) >= 4:
					return true
	var lines: PackedStringArray = tail.split("\n", false)
	var long_lines: Array[String] = []
	var short_lines: Array[String] = []
	for ln in lines:
		var s_ln: String = ln.strip_edges()
		if s_ln == "":
			continue
		if s_ln.length() >= 18:
			long_lines.append(s_ln)
		var norm_ln: String = _normalize_loop_token(s_ln)
		if norm_ln != "":
			short_lines.append(norm_ln)
	# 2) Повторы длинных строк
	if long_lines.size() >= 12:
		var uniq_l: Dictionary = {}
		var start_l: int = long_lines.size() - 12
		for k in range(start_l, long_lines.size()):
			uniq_l[long_lines[k].substr(0, 64)] = true
		if uniq_l.size() <= 3:
			return true
	# 3a) Ультракороткие колебания/выкрики ("Пишу.", "Финал.", "Действую.", "OK.", "Хорошо.", "Финальный ответ.")
	if short_lines.size() >= 8:
		var c_win: int = mini(12, short_lines.size())
		var c_start: int = short_lines.size() - c_win
		var uniq_c: Dictionary = {}
		var sum_c_len: int = 0
		var chatter_cnt: int = 0
		var chatter_words: Array[String] = ["пишу", "финал", "финальный", "действую", "ok", "ок", "хорошо", "ладно", "давай", "начинаю", "готово", "все", "всё", "так", "ответ", "да", "поехали", "делаю", "продолжаю", "щас", "сейчас", "стоп", "я", "ready", "writing", "final", "acting", "done", "go", "yes", "okay", "well", "now", "next"]
		for k in range(c_start, short_lines.size()):
			var nl_c: String = short_lines[k]
			sum_c_len += nl_c.length()
			uniq_c[nl_c.substr(0, 24)] = true
			if nl_c.length() <= 20:
				var parts_c: PackedStringArray = nl_c.split(" ", false)
				if parts_c.size() > 0 and parts_c.size() <= 3:
					var all_chatter: bool = true
					for pw in parts_c:
						if not (pw in chatter_words):
							all_chatter = false
							break
					if all_chatter:
						chatter_cnt += 1
		var avg_c_len: float = float(sum_c_len) / float(c_win)
		if avg_c_len <= 18.0 and chatter_cnt >= 6 and uniq_c.size() <= 7:
			return true
		if avg_c_len <= 16.0 and uniq_c.size() <= 4:
			return true
	# 3b) Короткие зацикленные выкрики ("Пишу.", "Я пишу.", "Финал.", "Ладно.", "Хорошо.", "OK.")
	if short_lines.size() >= 14:
		var win_n: int = mini(24, short_lines.size())
		var start_s: int = short_lines.size() - win_n
		var uniq_s: Dictionary = {}
		var sum_len: int = 0
		for k in range(start_s, short_lines.size()):
			var nl: String = short_lines[k]
			sum_len += nl.length()
			uniq_s[nl.substr(0, 32)] = true
		var avg_len: float = float(sum_len) / float(win_n)
		if avg_len <= 28.0:
			if (win_n >= 24 and uniq_s.size() <= 8) or (win_n >= 14 and uniq_s.size() <= 6):
				return true
	# 4) Коллапс словаря по последним ~48 словам
	var tail_w: String = tail.substr(maxi(0, tail.length() - 600)).replace("\n", " ").replace("\t", " ")
	var raw_words: PackedStringArray = tail_w.split(" ", false)
	var words: Array[String] = []
	for rw in raw_words:
		var nw: String = _normalize_loop_token(rw)
		if nw != "":
			words.append(nw)
	if words.size() >= 48:
		var w_start: int = words.size() - 48
		var uniq_w: Dictionary = {}
		var w_chars: int = 0
		for k in range(w_start, words.size()):
			uniq_w[words[k]] = true
			w_chars += words[k].length()
		if w_chars >= 120 and uniq_w.size() <= 10:
			return true
	return false

func _on_thinking_token_received(delta: String) -> void:
	_live_thinking_pending += delta
	_live_thinking_text += delta
	if _live_thinking_text.length() > 7000:
		_live_thinking_text = _live_thinking_text.substr(_live_thinking_text.length() - 5500)
	_think_loop_buf += delta
	if _think_loop_buf.length() > 4200:
		_think_loop_buf = _think_loop_buf.substr(_think_loop_buf.length() - 3200)
		_think_loop_last_check_len = mini(_think_loop_last_check_len, _think_loop_buf.length())
	if not _think_loop_aborted and _think_loop_buf.length() - _think_loop_last_check_len >= 40:
		_think_loop_last_check_len = _think_loop_buf.length()
		if _detect_reasoning_loop(_think_loop_buf):
			_think_loop_aborted = true
			var lp_snip: String = _think_loop_buf.substr(maxi(0, _think_loop_buf.length() - 180)).replace("\n", " | ")
			_log_step("[THINK_LOOP] обнаружено зацикливание (retry=%d), хвост: %s" % [_think_loop_retries, lp_snip])
			if api != null and api.has_method("cancel_active_request"):
				api.call_deferred("cancel_active_request")
	save_live_recovery_checkpoint(false)

func _on_open_vendors_pressed() -> void:
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.close()
	if vendors_modal != null:
		vendors_modal.open_modal()

func _on_open_mcp_pressed() -> void:
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.close()
	if mcp_modal != null:
		mcp_modal.open_modal()

func _run_startup_slash_commands() -> void:
	if slash_manager == null or not SlashCommandManager.is_desktop_shell_supported():
		return
	var cnt: int = slash_manager.run_startup_commands()
	if cnt > 0:
		show_toast("⚡ Запущено автокоманд при старте: %d" % cnt)

func _on_open_slash_commands_pressed() -> void:
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.close()
	if slash_modal != null:
		slash_modal.open_modal()

func _on_open_patch_notes_pressed() -> void:
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.close()
	if patch_notes_view != null:
		patch_notes_view.open_view("")

func _on_open_system_log_pressed() -> void:
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.close()
	if system_log_view != null:
		system_log_view.open_view()

func _maybe_open_post_update_patch_notes() -> void:
	var updater: Node = get_node_or_null("/root/UpdateManager")
	if updater == null or not updater.has_method("consume_post_update_patch_notes_from"):
		return
	var prev_ver: String = str(updater.call("consume_post_update_patch_notes_from")).strip_edges()
	if prev_ver != "" and patch_notes_view != null:
		patch_notes_view.open_view(prev_ver)

func _maybe_restore_remote_session() -> void:
	if remote_manager == null or not remote_manager.has_method("has_saved_last_session"):
		return
	if remote_manager.has_saved_last_session() and not remote_manager.client_active:
		remote_manager.try_auto_reconnect_last_session()

func _on_slash_popup_selected(cmd_data: Dictionary, execute_now: bool) -> void:
	var cmd_name: String = str(cmd_data.get("name", ""))
	if cmd_name == "":
		return
	if not execute_now:
		var te: TextEdit = ui.get("input_text_edit", null) as TextEdit
		if te != null:
			var suffix: String = " " if bool(cmd_data.get("takes_args", false)) else ""
			te.text = "/" + cmd_name + suffix
			te.set_caret_line(0)
			te.set_caret_column(te.text.length())
			te.grab_focus()
			_on_input_text_changed()
		return
	if is_generating and not bool(cmd_data.get("allow_while_generating", false)):
		show_toast("⏳ Дождитесь завершения генерации или введите /stop")
		return
	if ui.has("input_text_edit"):
		ui["input_text_edit"].text = ""
		_on_input_text_changed()
	_execute_slash_command(cmd_data, "")

func _execute_slash_command_by_name(cmd_name: String) -> void:
	if slash_manager == null:
		return
	var resolved: Dictionary = slash_manager.resolve_command(cmd_name)
	if not resolved.is_empty():
		_execute_slash_command(resolved, "")

func _append_system_notice_to_chat(title_badge: String, markdown_body: String) -> void:
	if story == null:
		return
	var entry: Dictionary = {
		"action": "",
		"narrative": markdown_body,
		"model": title_badge,
		"assistant_in_context": false,
		"assistant_temp_context": false,
		"user_in_context": false,
		"user_temp_context": false,
		"timestamp": _format_now_timestamp()
	}
	story.chat_story_log.append(entry)
	_recalculate_chat_context_tokens()
	if story.current_mode == "chat":
		append_latest_narrative_entry()
		_refresh_context_ui_light()
	else:
		NarrativeManager.invalidate_mode_cache(ui)
		show_toast(title_badge + " (вывод добавлен в Чат)")
	_trigger_auto_save(true)

func _on_shell_command_finished(cmd_name: String, exit_code: int, output_text: String, timed_out: bool, in_terminal: bool) -> void:
	if slash_manager != null and slash_manager.has_method("consume_startup_command_flag") and slash_manager.consume_startup_command_flag(cmd_name):
		var st_logger: Node = get_node_or_null("/root/AppLogger")
		if st_logger != null and st_logger.has_method("log_event"):
			var st_lvl: String = "ERROR" if (timed_out or exit_code != 0) else "INFO"
			var st_ttl: String = ("Автозапуск /%s" % cmd_name) + (" (в терминале)" if in_terminal else (" (таймаут)" if timed_out else (" — код %d" % exit_code)))
			st_logger.call("log_event", "startup", st_lvl, st_ttl, output_text)
		return
	if in_terminal:
		_append_system_notice_to_chat("🖥️ /" + cmd_name, "🖥️ **Команда `/%s` запущена в отдельном окне терминала.**\n\n%s" % [cmd_name, output_text])
		return
	if timed_out:
		var hint_md: String = "⏱️ **Команда `/%s` прервана по таймауту.**\n\nВ фоновом режиме работают только разовые команды, которые сами завершаются (или запускают процесс в фоне, например `Start-Process ... -WindowStyle Hidden`).\nЕсли команда должна держать терминал открытым, включите галочку **«🖥️ Выполнение в терминале»** в `/commands`." % cmd_name
		if output_text != "":
			hint_md += "\n\nЧастичный вывод:\n```text\n%s\n```" % output_text
		_append_system_notice_to_chat("⏱️ /" + cmd_name, hint_md)
		_notify_ai_event(SoundManager.SOUND_ERROR, "Таймаут команды /" + cmd_name)
		return
	var ok: bool = (exit_code == 0)
	var status_hdr: String = "✅ **Команда `/%s` выполнена**" % cmd_name if ok else "❌ **Команда `/%s` завершилась с кодом %d**" % [cmd_name, exit_code]
	var body: String = status_hdr
	if output_text != "":
		body += "\n\n```text\n%s\n```" % output_text
	else:
		body += "\n\n_(Вывод пуст)_"
	_append_system_notice_to_chat(("💻 /" if ok else "❌ /") + cmd_name, body)
	if not ok:
		_notify_ai_event(SoundManager.SOUND_ERROR, "Ошибка команды /" + cmd_name)

func _format_slash_help_markdown() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("📖 **Доступные слэш-команды**")
	if SlashCommandManager.is_desktop_shell_supported() and slash_manager != null and not slash_manager.custom_commands.is_empty():
		lines.append("")
		lines.append("**💻 Пользовательские shell-команды (ПК):**")
		for c in slash_manager.custom_commands:
			if c is Dictionary and bool((c as Dictionary).get("enabled", true)):
				var cd: Dictionary = c as Dictionary
				var mode_tag: String = "🖥️ терминал" if bool(cd.get("run_in_terminal", false)) else "⚡ фон"
				lines.append("- `/%s` _(%s)_ — %s" % [str(cd.get("name", "")), mode_tag, str(cd.get("description", ""))])
	lines.append("")
	lines.append("**🔒 Встроенные команды:**")
	for b in SlashCommandManager.BUILTIN_COMMANDS:
		var bd: Dictionary = b as Dictionary
		var ah: String = str(bd.get("arg_hint", ""))
		var sig: String = "/%s%s" % [str(bd.get("name", "")), (" " + ah) if ah != "" else ""]
		lines.append("- %s `%s` — %s" % [str(bd.get("icon", "⚡")), sig, str(bd.get("description", ""))])
	lines.append("")
	lines.append("_Начните ввод с `/` для автодополнения. Настройка команд: `/commands`._")
	return "\n".join(lines)

func _show_live_slash_info(kind: String) -> void:
	if api != null and ApiClient.is_local_host(str(api._parse_url(api.base_url).get("host", ""))):
		await api.fetch_active_model_context_limit(get_tree())
		update_smartbar_ui()
	if kind == "status":
		_append_system_notice_to_chat("📊 /status", _format_slash_status_markdown())
	else:
		_append_system_notice_to_chat("📚 /context", _format_slash_context_markdown())

func _format_slash_status_markdown() -> String:
	var app_ver: String = str(ProjectSettings.get_setting("application/config/version", "0.6.6"))
	var cur_v: Dictionary = vendor_manager.find_vendor_by_url(api.base_url) if vendor_manager != null else {}
	var v_name: String = str(cur_v.get("name", api.base_url)) if not cur_v.is_empty() else api.base_url
	var proto: String = api.detect_provider()
	var r_info: Dictionary = api.get_model_reasoning_capability(api.base_url, api.model_name)
	var r_mode: String = str(r_info.get("mode", ApiClient.REASONING_HYBRID))
	var mode_str: String = "⚡ Быстро" if api.fast_mode else "🧠 Мысли"
	if r_mode == ApiClient.REASONING_NONE:
		mode_str += " (🔒 только без размышлений)"
	elif r_mode == ApiClient.REASONING_ONLY:
		mode_str += " (🔒 только с размышлениями)"
	var stats: Dictionary = _count_context_stats()
	var main_tok: int = story.chat_context_tokens if story != null else 0
	var ctx_lim: int = _get_active_context_limit()
	var mcp_active: int = mcp_manager.get_connected_server_count() if (mcp_manager != null and mcp_manager.has_method("get_connected_server_count")) else (1 if (mcp_manager != null and mcp_manager.has_active_tools()) else 0)
	var lines: PackedStringArray = PackedStringArray([
		"📊 **Статус сессии (v%s)**" % app_ver,
		"- **Провайдер:** %s (`%s`, протокол `%s`)" % [v_name, api.base_url, proto],
		"- **Модель:** `%s`" % api.model_name,
		"- **Режим ответа:** %s" % mode_str,
		"- **Контекст:** ~%s / %s токенов (основной: %d сообщ., временный: %d сообщ.)" % [_format_compact_num(main_tok), _format_ctx_limit(ctx_lim), int(stats.get("main_on", 0)), int(stats.get("temp_on", 0))],
		"- **Веб-поиск:** %s · **MCP:** %s" % ["Вкл" if (web_search_manager != null and web_search_manager.enabled) else "Выкл", "Активен (%d)" % mcp_active if mcp_active > 0 else "Не подключён"],
	])
	if slash_manager != null and SlashCommandManager.is_desktop_shell_supported():
		var sh: Dictionary = slash_manager.detect_default_shell()
		lines.append("- **Оболочка ПК:** %s · пользовательских команд: %d" % [str(sh.get("label", "Shell")), slash_manager.custom_commands.size()])
	return "\n".join(lines)

func _format_slash_context_markdown() -> String:
	var stats: Dictionary = _count_context_stats()
	var main_tok: int = story.chat_context_tokens if story != null else 0
	var temp_tok: int = int(stats.get("temp_tokens", 0))
	var main_cnt: int = int(stats.get("main_on", 0))
	var temp_cnt: int = int(stats.get("temp_on", 0))
	var total_msgs: int = int(stats.get("total", 0))
	var lim: int = _get_active_context_limit()
	var pct: float = (float(main_tok) / float(maxi(1, lim))) * 100.0
	var mode_flag: String = "Без контекста" if no_context_mode else ("Временный контекст" if temp_context_mode else "Основной контекст")
	var can_compact: bool = settings_drawer != null and settings_drawer.compress_context_available
	return "📚 **Статистика контекста чата**\n- **Активный режим отправки:** %s\n- **Основной контекст:** %d сообщ. (~%s токенов, %.1f%% от окна %s)\n- **Временный контекст:** %d сообщ. (~%s токенов)\n- **Всего сообщений в чате:** %d\n- **Сжатие `/compact`:** %s" % [
		mode_flag,
		main_cnt, _format_compact_num(main_tok), pct, _format_ctx_limit(lim),
		temp_cnt, _format_compact_num(temp_tok),
		total_msgs,
		"Доступно (введите `/compact`)" if can_compact else "Пока недоступно"
	]

func _try_switch_model_by_query(query: String) -> bool:
	var q: String = query.strip_edges().to_lower()
	if q == "" or vendor_manager == null:
		return false
	var best_vendor: Dictionary = {}
	var best_model: String = ""
	var best_rank: int = 99
	for v in vendor_manager.vendors:
		if not (v is Dictionary) or not bool((v as Dictionary).get("enabled", true)):
			continue
		var vd: Dictionary = v as Dictionary
		var models_v: Variant = vd.get("models", [])
		if not (models_v is Array):
			continue
		for m in (models_v as Array):
			var ms: String = str(m)
			var ml: String = ms.to_lower()
			var rank: int = 99
			if ml == q:
				rank = 0
			elif ml.begins_with(q):
				rank = 1
			elif ml.contains(q):
				rank = 2
			if rank < best_rank:
				best_rank = rank
				best_vendor = vd
				best_model = ms
				if rank == 0:
					break
		if best_rank == 0:
			break
	if best_model != "" and not best_vendor.is_empty():
		_on_vendor_applied(best_vendor, best_model)
		show_toast("🤖 Модель переключена: %s" % best_model)
		return true
	return false

func _execute_slash_command(cmd: Dictionary, args_str: String = "") -> void:
	var is_builtin: bool = bool(cmd.get("builtin", true))
	var cmd_name: String = str(cmd.get("name", ""))
	if not is_builtin:
		if slash_manager == null:
			return
		var res: Dictionary = slash_manager.execute_custom_command(cmd, args_str)
		if not bool(res.get("ok", false)):
			_append_system_notice_to_chat("❌ /" + cmd_name, "❌ " + str(res.get("message", "Не удалось запустить команду.")))
		return

	match cmd_name:
		"remote":
			_on_open_remote_modal_pressed()
		"help":
			_append_system_notice_to_chat("📖 /help", _format_slash_help_markdown())
		"compact":
			var is_sb_act: bool = (story.current_mode == "game") and sandbox_manager != null and sandbox_manager.is_active
			if story.current_mode != "chat" and not is_sb_act:
				show_toast("Сжатие контекста работает в режиме «Чат» и в Песочнице")
				return
			if settings_drawer != null and not settings_drawer.compress_context_available:
				show_toast(settings_drawer.compress_context_tooltip if settings_drawer.compress_context_tooltip != "" else "Сжатие контекста сейчас недоступно")
				return
			_on_compress_context_requested()
		"clear":
			_on_clear_mode_pressed()
			show_toast("🧹 История очищена")
		"status":
			_show_live_slash_info("status")
		"context":
			_show_live_slash_info("context")
		"model":
			if args_str != "":
				if not _try_switch_model_by_query(args_str):
					show_toast("Модель «%s» не найдена. Открываю список моделей..." % args_str)
					if model_switcher != null and ui.has("smart_bar_panel") and ui.has("smart_bar_button"):
						model_switcher.toggle_below(ui["smart_bar_panel"], ui["smart_bar_button"])
			else:
				if model_switcher != null and ui.has("smart_bar_panel") and ui.has("smart_bar_button"):
					model_switcher.toggle_below(ui["smart_bar_panel"], ui["smart_bar_button"])
		"think":
			var cap_t: Dictionary = api.get_model_reasoning_capability(api.base_url, api.model_name)
			if str(cap_t.get("mode", ApiClient.REASONING_HYBRID)) == ApiClient.REASONING_NONE:
				show_toast("🔒 Модель работает без размышлений — переключение заблокировано")
			else:
				var t_arg: String = args_str.strip_edges().to_lower()
				if t_arg == "default" or t_arg == "auto":
					_set_reasoning_effort_selection("")
				elif t_arg != "":
					var ne_t: String = ApiClient.normalize_effort_name(t_arg)
					if ne_t != "":
						_set_reasoning_effort_selection(ne_t)
					else:
						show_toast("Укажите уровень: /think low | medium | high | minimal | xhigh | off")
				else:
					_set_reasoning_effort_selection(api.reasoning_effort)
		"fast":
			var cap_f: Dictionary = api.get_model_reasoning_capability(api.base_url, api.model_name)
			if str(cap_f.get("mode", ApiClient.REASONING_HYBRID)) == ApiClient.REASONING_ONLY:
				show_toast("🔒 Модель работает только с размышлениями — переключение заблокировано")
			else:
				api.fast_mode = true
				_user_preferred_fast_mode = true
				_update_fast_mode_btn_ui()
				_sync_status_controls_popup_state()
				if settings_drawer != null:
					settings_drawer.save_settings()
				show_toast("⚡ Включён быстрый режим без размышлений")
		"nocontext":
			_on_no_context_toggled()
			show_toast("🧼 Режим «Без контекста»: %s" % ("Вкл" if no_context_mode else "Выкл"))
		"temp":
			_on_temp_context_toggled()
			show_toast("🧪 Временный контекст: %s" % ("Вкл" if temp_context_mode else "Выкл"))
		"search":
			_on_web_search_toggled()
			show_toast("🌐 Веб-поиск: %s" % ("Вкл" if (web_search_manager != null and web_search_manager.enabled) else "Выкл"))
		"commands":
			_on_open_slash_commands_pressed()
		"providers":
			_on_open_vendors_pressed()
		"mcp":
			_on_open_mcp_pressed()
		"settings":
			if settings_drawer != null and ui.has("smart_bar_panel") and ui.has("settings_btn"):
				settings_drawer.toggle_below(ui["smart_bar_panel"], ui["settings_btn"])
		"find":
			open_find_in_page()
		"copy":
			_on_copy_all_pressed()
		"export":
			if session_manager != null:
				session_manager.export_session(story.current_mode, story.get_active_log(), quest, api)
		"import":
			if session_manager != null:
				session_manager.open_session_picker()
		"theme":
			var a_low: String = args_str.strip_edges().to_lower()
			if a_low == "dark" or a_low == "темная" or a_low == "тёмная":
				_on_theme_mode_selected(ThemeManager.ThemeMode.DARK)
			elif a_low == "light" or a_low == "светлая":
				_on_theme_mode_selected(ThemeManager.ThemeMode.LIGHT)
			elif a_low == "system" or a_low == "auto" or a_low == "системная":
				_on_theme_mode_selected(ThemeManager.ThemeMode.SYSTEM)
			else:
				_on_theme_button_pressed()
			show_toast("🎨 Тема обновлена")
		"chat":
			set_mode("chat")
		"game":
			set_mode("game")
		"sandbox":
			_on_open_last_sandbox_requested()
		"stop":
			if is_generating:
				var clear_q: bool = args_str.strip_edges().to_lower() in ["all", "queue", "все", "всё"]
				_request_stop_generation(clear_q)
			elif not request_queue.is_empty():
				request_queue.clear()
				_refresh_queue_placeholders_ui()
				show_toast("🧹 Очередь очищена")
			else:
				show_toast("Сейчас ничего не генерируется")
		"project":
			_handle_project_slash_command(args_str)
		"project_select":
			_on_open_project_picker_pressed()
		"auto":
			_set_project_agent_mode("auto")
		"plan":
			_set_project_agent_mode("plan")
		"build":
			_set_project_agent_mode("build")
		"project_agents":
			_handle_project_agents_slash_command(args_str)
		"clear_clipboard_cache":
			_on_clear_clipboard_cache_requested(true)
		"quit":
			_quit_application()

func _run_post_agent_action(action_name: String) -> void:
	if is_generating:
		return
	if action_name == "compact":
		if settings_drawer == null or settings_drawer.compress_context_available:
			_on_compress_context_requested()
	elif action_name == "clear":
		_on_clear_mode_pressed()
		show_toast("🧹 История очищена (по команде агента)")
	elif action_name == "exit_project":
		_exit_project_mode()
	elif action_name == "enter_project":
		var next_dir: String = _pending_post_project_dir
		_pending_post_project_dir = ""
		if next_dir != "":
			_enter_project_mode(next_dir)

func execute_builtin_command_for_agent(cmd_name: String, args_str: String = "") -> Dictionary:
	if story == null or story.current_mode != "chat":
		return {"is_error": true, "output": "Выполнение команд агентом доступно только в режиме Чата."}
	if slash_manager == null or not slash_manager.is_builtin_agent_allowed(cmd_name):
		return {"is_error": true, "output": "Встроенная команда /%s не разрешена для агента." % cmd_name}
	match cmd_name:
		"status":
			if api != null and ApiClient.is_local_host(str(api._parse_url(api.base_url).get("host", ""))):
				await api.fetch_active_model_context_limit(get_tree())
				update_smartbar_ui()
			return {"is_error": false, "output": _format_slash_status_markdown()}
		"context":
			if api != null and ApiClient.is_local_host(str(api._parse_url(api.base_url).get("host", ""))):
				await api.fetch_active_model_context_limit(get_tree())
				update_smartbar_ui()
			return {"is_error": false, "output": _format_slash_context_markdown()}
		"compact":
			if settings_drawer != null and not settings_drawer.compress_context_available:
				return {"is_error": true, "output": settings_drawer.compress_context_tooltip if settings_drawer.compress_context_tooltip != "" else "Сжатие контекста сейчас недоступно."}
			_pending_post_agent_action = "compact"
			return {"is_error": false, "output": "Сжатие контекста (/compact) запланировано и запустится сразу после завершения этого ответа."}
		"clear":
			_pending_post_agent_action = "clear"
			return {"is_error": false, "output": "Очистка истории чата (/clear) запланирована и выполнится сразу после завершения этого ответа."}
		"model":
			if args_str != "":
				if _try_switch_model_by_query(args_str):
					return {"is_error": false, "output": "Активная модель переключена на %s." % api.model_name}
				return {"is_error": true, "output": "Модель «%s» не найдена среди активных провайдеров." % args_str}
			if model_switcher != null and ui.has("smart_bar_panel") and ui.has("smart_bar_button"):
				model_switcher.toggle_below(ui["smart_bar_panel"], ui["smart_bar_button"])
			return {"is_error": false, "output": "Открыт выбор модели. Текущая модель: %s." % api.model_name}
		"think":
			var cap_at: Dictionary = api.get_model_reasoning_capability(api.base_url, api.model_name)
			if str(cap_at.get("mode", ApiClient.REASONING_HYBRID)) == ApiClient.REASONING_NONE:
				return {"is_error": true, "output": "Модель зафиксирована в режиме без размышлений."}
			var at_arg: String = ApiClient.normalize_effort_name(args_str) if args_str.strip_edges() != "" else api.reasoning_effort
			_set_reasoning_effort_selection(at_arg, true)
			var eff_out: String = api.get_effective_reasoning_effort()
			return {"is_error": false, "output": "Режим размышлений обновлён: %s." % ApiClient.format_reasoning_effort_ru(eff_out)}
		"fast":
			var cap_af: Dictionary = api.get_model_reasoning_capability(api.base_url, api.model_name)
			if str(cap_af.get("mode", ApiClient.REASONING_HYBRID)) == ApiClient.REASONING_ONLY:
				return {"is_error": true, "output": "Модель зафиксирована в режиме с обязательными размышлениями."}
			api.fast_mode = true
			_user_preferred_fast_mode = true
			_update_fast_mode_btn_ui()
			_sync_status_controls_popup_state()
			if settings_drawer != null:
				settings_drawer.save_settings()
			return {"is_error": false, "output": "Включён быстрый режим без размышлений (⚡ Быстро)."}
		"nocontext":
			_on_no_context_toggled()
			return {"is_error": false, "output": "Режим «Без контекста»: %s." % ("Вкл" if no_context_mode else "Выкл")}
		"temp":
			_on_temp_context_toggled()
			return {"is_error": false, "output": "Режим «Временный контекст»: %s." % ("Вкл" if temp_context_mode else "Выкл")}
		"search":
			_on_web_search_toggled()
			return {"is_error": false, "output": "Веб-поиск: %s." % ("Вкл" if (web_search_manager != null and web_search_manager.enabled) else "Выкл")}
		"theme":
			var a_low: String = args_str.strip_edges().to_lower()
			if a_low == "dark" or a_low == "темная" or a_low == "тёмная":
				_on_theme_mode_selected(ThemeManager.ThemeMode.DARK)
			elif a_low == "light" or a_low == "светлая":
				_on_theme_mode_selected(ThemeManager.ThemeMode.LIGHT)
			elif a_low == "system" or a_low == "auto" or a_low == "системная":
				_on_theme_mode_selected(ThemeManager.ThemeMode.SYSTEM)
			else:
				_on_theme_button_pressed()
			return {"is_error": false, "output": "Тема оформления обновлена."}
		"providers":
			_on_open_vendors_pressed()
			return {"is_error": false, "output": "Открыто окно «Провайдеры и ключи»."}
		"mcp":
			_on_open_mcp_pressed()
			return {"is_error": false, "output": "Открыто окно «MCP и инструменты»."}
		"commands":
			_on_open_slash_commands_pressed()
			return {"is_error": false, "output": "Открыт редактор слэш-команд (/commands)."}
		"settings":
			if settings_drawer != null and ui.has("smart_bar_panel") and ui.has("settings_btn"):
				settings_drawer.toggle_below(ui["smart_bar_panel"], ui["settings_btn"])
			return {"is_error": false, "output": "Открыта панель настроек."}
		"find":
			open_find_in_page()
			return {"is_error": false, "output": "Открыт поиск по переписке."}
		"copy":
			_on_copy_all_pressed()
			return {"is_error": false, "output": "Переписка текущего режима скопирована в буфер обмена."}
		"clear_clipboard_cache":
			var cc_res: Dictionary = FileAttachmentManager.clear_clipboard_cache()
			_sync_status_controls_popup_state()
			var cc_cnt: int = int(cc_res.get("deleted_count", 0))
			var cc_b: int = int(cc_res.get("freed_bytes", 0))
			if cc_cnt == 0:
				return {"is_error": false, "output": "Кеш буфера обмена (%s) уже пуст." % str(cc_res.get("dir", ""))}
			return {"is_error": false, "output": "Очищено файлов из кеша буфера обмена: %d (освобождено %s)." % [cc_cnt, FileAttachmentManager.format_size(cc_b)]}
		"export":
			if session_manager != null:
				session_manager.export_session(story.current_mode, story.get_active_log(), quest, api)
				return {"is_error": false, "output": "Запущен экспорт текущей сессии."}
			return {"is_error": true, "output": "Менеджер сессий недоступен."}
	return {"is_error": true, "output": "Команда /%s не поддерживается для вызова агентом." % cmd_name}

func _on_vendor_applied(vendor: Dictionary, model_name: String) -> void:
	if remote_manager != null and remote_manager.client_active:
		var r_vid: String = str(vendor.get("id", ""))
		var r_m: String = model_name.strip_edges()
		remote_manager.client_send_action("select_model", {"vendor_id": r_vid, "model_name": r_m})
		if api != null:
			api.model_name = r_m
			api.base_url = str(vendor.get("base_url", api.base_url))
		update_smartbar_ui()
		show_toast("📡 Переключаю модель на хосте: %s" % r_m)
		return
	if settings_drawer != null:
		settings_drawer.apply_vendor_selection(vendor, model_name)
	_apply_model_reasoning_mode(true)
	if api.has_method("fetch_active_model_context_limit"):
		api.fetch_active_model_context_limit(get_tree())
	update_smartbar_ui()
	show_toast("🔌 Активен: %s (%s)" % [str(vendor.get("name", "")), api.model_name])

func _is_desktop_tray_platform() -> bool:
	return DisplayServer.get_name() != "headless" and not (OS.has_feature("android") or OS.has_feature("ios"))

func _write_instance_lock_heartbeat() -> void:
	if not _is_desktop_tray_platform() or _is_quitting_app:
		return
	var f: FileAccess = FileAccess.open(INSTANCE_LOCK_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"pid": OS.get_process_id(), "ts": Time.get_unix_time_from_system(), "port": _instance_bound_port}))
		f.close()

func _send_instance_wakeup_signal(target_port: int = SINGLE_INSTANCE_PORT) -> void:
	var fw: FileAccess = FileAccess.open(INSTANCE_WAKEUP_FILE, FileAccess.WRITE)
	if fw != null:
		fw.store_string(str(Time.get_unix_time_from_system()))
		fw.close()
	if target_port > 0:
		var peer: PacketPeerUDP = PacketPeerUDP.new()
		if peer.set_dest_address("127.0.0.1", target_port) == OK:
			peer.put_packet("WAKEUP".to_utf8_buffer())
		peer.close()

func _check_and_notify_existing_instance() -> bool:
	if not _is_desktop_tray_platform():
		return false
	var my_pid: int = OS.get_process_id()
	var now_ts: float = Time.get_unix_time_from_system()
	var lock_active: bool = false
	var lk_pid: int = -1
	var lk_port: int = SINGLE_INSTANCE_PORT
	var lk_age: float = 9999.0
	if FileAccess.file_exists(INSTANCE_LOCK_FILE):
		var fl: FileAccess = FileAccess.open(INSTANCE_LOCK_FILE, FileAccess.READ)
		if fl != null:
			var parsed: Variant = JSON.parse_string(fl.get_as_text())
			fl.close()
			if parsed is Dictionary:
				var d_lk: Dictionary = parsed as Dictionary
				lk_pid = int(d_lk.get("pid", -1))
				var lk_ts: float = float(d_lk.get("ts", 0.0))
				lk_port = int(d_lk.get("port", SINGLE_INSTANCE_PORT))
				lk_age = absf(now_ts - lk_ts)
				if lk_pid > 0 and lk_pid != my_pid and lk_age < 5.0:
					lock_active = true

	# Если найден свежий heartbeat другого PID — проверяем, действительно ли занят его UDP-порт (защита от зарезервированных портов Windows Hyper-V/WSL и зависших lock-файлов после краша)
	if lock_active:
		var probe_port: int = lk_port if lk_port > 0 else SINGLE_INSTANCE_PORT
		var probe_udp: UDPServer = UDPServer.new()
		var probe_err: int = probe_udp.listen(probe_port, "127.0.0.1")
		if probe_err != OK or lk_port <= 0:
			if probe_udp.is_listening():
				probe_udp.stop()
			_log_step("Main: обнаружен активный экземпляр (pid=%d, age=%.1fs, port=%d) — передаём фокус и выходим" % [lk_pid, lk_age, probe_port])
			_send_instance_wakeup_signal(probe_port)
			_is_quitting_app = true
			get_tree().quit(0)
			return true
		# Порт свободен — предыдущий процесс уже завершился; используем этот сокет сами
		_instance_udp = probe_udp
		_instance_bound_port = probe_port
		_log_step("Main: найден устаревший instance_lock (pid=%d), порт %d свободен — запускаемся нормально" % [lk_pid, probe_port])
	else:
		# Пробуем основной порт и резервные (на Windows 11 Hyper-V/WSL может резервировать диапазон 49152..65535!)
		var candidate_ports: Array[int] = [SINGLE_INSTANCE_PORT, 38741, 38742, 38743, 0]
		_instance_bound_port = 0
		for cand_p in candidate_ports:
			var try_udp: UDPServer = UDPServer.new()
			var err_u: int = try_udp.listen(cand_p, "127.0.0.1")
			if err_u == OK:
				_instance_udp = try_udp
				_instance_bound_port = cand_p
				if cand_p != SINGLE_INSTANCE_PORT:
					_log_step("Main: порт %d занят ОС/Windows — single-instance переключён на резервный порт %d" % [SINGLE_INSTANCE_PORT, cand_p])
				break
			try_udp.stop()
		if _instance_udp == null:
			_log_step("Main: UDP single-instance недоступен (ограничение ОС/фаервола) — работаем через файловый wakeup")

	if FileAccess.file_exists(INSTANCE_WAKEUP_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(INSTANCE_WAKEUP_FILE))
	_write_instance_lock_heartbeat()
	return false

func _cleanup_single_instance_guard() -> void:
	if _instance_udp != null:
		if _instance_udp.is_listening():
			_instance_udp.stop()
		_instance_udp = null
	if FileAccess.file_exists(INSTANCE_LOCK_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(INSTANCE_LOCK_FILE))
	if FileAccess.file_exists(INSTANCE_WAKEUP_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(INSTANCE_WAKEUP_FILE))

func _is_window_active_and_focused() -> bool:
	if _is_hidden_in_tray:
		return false
	if OS.has_feature("android") or OS.has_feature("ios"):
		return _app_has_focus
	var win: Window = get_window()
	if win == null:
		return false
	if win.mode == Window.MODE_MINIMIZED or win.unfocusable:
		return false
	return _app_has_focus and win.has_focus()

func _notify_ai_event(sound_id: String, preview_text: String = "") -> void:
	if sound_manager == null:
		return
	var in_bg: bool = not _is_window_active_and_focused()
	sound_manager.notify_ai_event(sound_id, preview_text, in_bg)

func _is_feed_scrolled_to_latest_response() -> bool:
	if _tray_unread_mode != "" and story != null and story.current_mode != _tray_unread_mode:
		return false
	if story != null and story.current_mode == "game" and sandbox_manager != null and sandbox_manager.is_active:
		return ui.has("sandbox_panel") and (ui["sandbox_panel"] as Control).visible
	if not ui.has("messages_scroll") or not (ui["messages_scroll"] is ScrollContainer):
		return true
	var sc: ScrollContainer = ui["messages_scroll"] as ScrollContainer
	if sc == null or not is_instance_valid(sc) or not sc.visible:
		return false
	var max_sc: float = NarrativeManager.get_max_scroll(sc)
	var dist_b: float = maxf(0.0, max_sc - float(sc.scroll_vertical))
	return dist_b <= 120.0

func _check_clear_tray_unread_on_view() -> void:
	if not _tray_has_unread_response:
		return
	if not _is_window_active_and_focused():
		return
	if not _is_feed_scrolled_to_latest_response():
		return
	_tray_has_unread_response = false
	_tray_unread_mode = ""
	_update_tray_indicator()

func _compute_desired_tray_state() -> int:
	if is_generating or is_bg_expanding or _is_compressing_context:
		return TRAY_STATE_GENERATING
	if _tray_has_error:
		return TRAY_STATE_ERROR
	if _tray_has_unread_response:
		return TRAY_STATE_UNREAD_READY
	return TRAY_STATE_IDLE

func _update_tray_indicator() -> void:
	if _tray_indicator == null or not is_instance_valid(_tray_indicator):
		return
	var st: int = _compute_desired_tray_state()
	if st == _last_tray_state:
		return
	_last_tray_state = st
	if _tray_textures.has(st) and _tray_textures[st] is Texture2D:
		_tray_indicator.icon = _tray_textures[st] as Texture2D
	match st:
		TRAY_STATE_GENERATING:
			_tray_indicator.tooltip = "mwar's AI Playground — Генерация ответа..."
		TRAY_STATE_UNREAD_READY:
			_tray_indicator.tooltip = "mwar's AI Playground — Готов ответ от ИИ"
		TRAY_STATE_ERROR:
			_tray_indicator.tooltip = "mwar's AI Playground — Ошибка последнего запроса"
		_:
			_tray_indicator.tooltip = "mwar's AI Playground"

func _setup_system_tray(base_img: Image) -> void:
	if _tray_indicator != null or not _is_desktop_tray_platform():
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR):
		return
	_tray_textures[TRAY_STATE_IDLE] = CommonStyle.create_tray_icon_texture(base_img, Color.WHITE, false)
	_tray_textures[TRAY_STATE_GENERATING] = CommonStyle.create_tray_icon_texture(base_img, Color("#3b82f6"), true)
	_tray_textures[TRAY_STATE_UNREAD_READY] = CommonStyle.create_tray_icon_texture(base_img, Color("#22c55e"), true)
	_tray_textures[TRAY_STATE_ERROR] = CommonStyle.create_tray_icon_texture(base_img, Color("#ef4444"), true)
	_tray_menu = PopupMenu.new()
	_tray_menu.add_item("Открыть окно", 1)
	_tray_menu.add_item("Свернуть в трей", 2)
	_tray_menu.add_separator()
	_tray_menu.add_item("Выход (Ctrl+Q)", 3)
	_tray_menu.id_pressed.connect(_on_tray_menu_id_pressed)
	add_child(_tray_menu)
	_tray_indicator = StatusIndicator.new()
	add_child(_tray_indicator)
	_tray_indicator.menu = _tray_menu.get_path()
	_tray_indicator.visible = true
	_tray_indicator.pressed.connect(_on_tray_indicator_pressed)
	_last_tray_state = -1
	_update_tray_indicator()

func _on_tray_indicator_pressed(mouse_button: int, _mouse_pos: Vector2i) -> void:
	if mouse_button == MOUSE_BUTTON_LEFT:
		_restore_from_tray()

func _on_tray_menu_id_pressed(id: int) -> void:
	match id:
		1:
			_restore_from_tray()
		2:
			_minimize_to_tray()
		3:
			_quit_application()

func _minimize_to_tray() -> void:
	var win: Window = get_window()
	if win == null:
		return
	if win.mode != Window.MODE_MINIMIZED:
		_tray_saved_win_mode = win.mode
	_is_hidden_in_tray = true
	_app_has_focus = false
	win.mode = Window.MODE_MINIMIZED
	win.unfocusable = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)

func _restore_from_tray() -> void:
	var win: Window = get_window()
	if win == null:
		return
	_is_hidden_in_tray = false
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, false)
	win.unfocusable = false
	var target_mode: int = _tray_saved_win_mode if _tray_saved_win_mode != Window.MODE_MINIMIZED else Window.MODE_WINDOWED
	win.mode = target_mode as Window.Mode
	var was_topmost: bool = win.always_on_top
	if not was_topmost:
		win.always_on_top = true
	DisplayServer.window_move_to_foreground()
	win.grab_focus()
	if not was_topmost:
		call_deferred("_clear_temporary_topmost")
	_app_has_focus = true
	call_deferred("_check_clear_tray_unread_on_view")

func _clear_temporary_topmost() -> void:
	var win: Window = get_window()
	if win != null:
		win.always_on_top = false
		win.grab_focus()

func _quit_application() -> void:
	if _is_quitting_app:
		return
	_is_quitting_app = true
	_trigger_auto_save(true)
	_cleanup_single_instance_guard()
	if _tray_indicator != null and is_instance_valid(_tray_indicator):
		_tray_indicator.visible = false
	get_tree().quit()

func _apply_window_icon() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var framed: Image = null
	var tex: Resource = ResourceLoader.load("res://icon.png")
	if tex is Texture2D:
		var img: Image = (tex as Texture2D).get_image()
		if img != null and not img.is_empty():
			framed = CommonStyle.apply_lime_icon_border(img, true)
			DisplayServer.set_icon(framed)
			_log_step("Main: иконка окна и панели задач с салатовым контуром установлена из res://icon.png")
	_setup_system_tray(framed)

func _sync_relief_background() -> void:
	if not ui.has("relief_bg"):
		return
	var relief: Control = ui["relief_bg"]
	var pat: String = ThemeManager.bg_pattern
	relief.visible = (pat != "none")
	var g: String = _current_genre if (story != null and story.current_mode == "game") else "scifi"
	if relief.has_method("apply_style"):
		relief.call("apply_style", g, ThemeManager.is_dark(), pat)

func _on_bg_pattern_changed() -> void:
	_sync_relief_background()
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.schedule_rebuild()
	show_toast("Фон: " + ThemeManager.get_bg_pattern_label(ThemeManager.bg_pattern))

func _apply_theme_to_ui() -> void:
	var font_sz: int = layout.current_font_size if layout != null else 16
	theme = ThemeManager.create_theme(font_sz)
	var pal: Dictionary = ThemeManager.get_palette()
	if ui.has("base_bg_rect") and ui["base_bg_rect"] is ColorRect:
		(ui["base_bg_rect"] as ColorRect).color = pal["bg_canvas"]
	RenderingServer.set_default_clear_color(pal["bg_canvas"])
	_sync_android_window_background(pal["bg_canvas"])
	if ui.has("theme_btn"):
		var _compact_t: bool = layout != null and (layout.is_mobile_view or layout.is_compact_bar)
		ui["theme_btn"].text = ThemeManager.get_mode_label().substr(0, 2).strip_edges() if _compact_t else ThemeManager.get_mode_label()
		ui["theme_btn"].tooltip_text = ThemeManager.get_mode_label()
	if ui.has("sb_bg_status"):
		ui["sb_bg_status"].add_theme_color_override("font_color", pal["accent"])
	if ui.has("sb_update_status"):
		ui["sb_update_status"].add_theme_color_override("font_color", pal["accent"])
	if ui.has("sb_tokens_label"):
		ui["sb_tokens_label"].add_theme_color_override("font_color", pal["text_muted"])
	_update_cutout_status_bar()
	_update_mcp_status_dot()
	if mcp_agent != null:
		mcp_agent.style_banner()
	NarrativeWelcomeBuilder.apply_theme(ui)
	_set_live_status_color(is_generating or is_bg_expanding)
	_update_inline_update_bar()
	if ui.has("fast_mode_btn"):
		_update_fast_mode_btn_ui()
	_update_web_search_btn_ui()
	_update_no_context_btn_ui()
	_update_temp_context_btn_ui()
	_update_bulk_context_buttons_ui()
	_apply_svg_icons_theme()
	_rebuild_pending_attachments_ui()
	if status_controls_popup != null:
		status_controls_popup.apply_theme()
	if image_viewer_modal != null:
		image_viewer_modal.apply_theme()
	if patch_notes_view != null:
		patch_notes_view.apply_theme()
	if system_log_view != null:
		system_log_view.apply_theme()
	if project_picker_modal != null:
		project_picker_modal.apply_theme()
	_style_project_banner()
	_style_approval_banner()
	_refresh_idle_status()
	if layout != null:
		layout.apply_floating_bar_styles()
	if layout != null and story != null and quest != null:
		var sb_act: bool = sandbox_manager != null and sandbox_manager.is_active
		layout.apply_mode_visibility(story.current_mode, is_generating, quest.is_game_active, sb_act)
	_sync_relief_background()
	if ui.has("map_view"):
		ui["map_view"].queue_redraw()
	if settings_drawer != null:
		if settings_drawer.is_open:
			settings_drawer.build_ui()
		else:
			settings_drawer.mark_dirty()
	if vendors_modal != null and vendors_modal.visible:
		vendors_modal.open_modal()
	if mcp_modal != null and mcp_modal.visible:
		mcp_modal.open_modal()
	if model_switcher != null and model_switcher.is_open:
		model_switcher.refresh_list()
	if sandbox_manager != null:
		sandbox_manager.apply_theme()
	if find_bar != null:
		find_bar.apply_theme()
	if scroll_assist != null and scroll_assist.has_method("apply_theme"):
		scroll_assist.apply_theme()
	if slash_popup != null:
		slash_popup.apply_theme()
	if slash_modal != null:
		slash_modal.apply_theme()
	if quest != null and quest.is_game_active:
		update_character_ui()
		refresh_choices()
	_refresh_send_stop_button()
	if ui.has("live_thinking_box") and ui["live_thinking_box"] is RichTextLabel and is_instance_valid(ui["live_thinking_box"]):
		var ltb: RichTextLabel = ui["live_thinking_box"] as RichTextLabel
		var ltb_dark: bool = ThemeManager.is_dark()
		ltb.add_theme_color_override("default_color", Color("#94a3b8") if ltb_dark else Color("#475569"))
		var ltb_bg: Color = Color(pal["bg_subtle"].r, pal["bg_subtle"].g, pal["bg_subtle"].b, 0.94)
		ltb.add_theme_stylebox_override("normal", CommonStyle.make_flat_stylebox(ltb_bg, pal["border"], 1, 8, 8, 6))
	if story != null and ui.has("narrative_box"):
		NarrativeManager.invalidate_mode_cache(ui)
		rebuild_narrative()
		NarrativeManager.refresh_live_stream_theme(ui, font_sz, func(_txt: String): show_toast("📋 Сообщение скопировано"))
	_update_bottom_fade_texture(ThemeManager.is_dark())
	call_deferred("_sync_feed_spacers")

func _on_theme_button_pressed() -> void:
	ThemeManager.cycle_mode()
	_apply_theme_to_ui()
	show_toast("Тема переключена: " + ThemeManager.get_mode_label())

func _bind_updater() -> void:
	var updater: Node = get_node_or_null("/root/UpdateManager")
	if updater == null:
		_log_step("Main._bind_updater: UpdateManager autoload не найден!")
		return
	if updater.has_signal("update_available"):
		updater.connect("update_available", _on_update_available)
	if updater.has_signal("up_to_date"):
		updater.connect("up_to_date", func(ver: String):
			_pending_update_info.clear()
			_is_update_downloading = false
			_update_status_text = ""
			_update_inline_update_bar()
			update_smartbar_ui()
			if settings_drawer != null:
				if settings_drawer.is_open:
					settings_drawer.schedule_rebuild()
				else:
					settings_drawer.mark_dirty()
			show_toast("Установлена актуальная версия v" + ver)
		)
	if updater.has_signal("check_failed"):
		updater.connect("check_failed", func(err_msg: String):
			if settings_drawer != null:
				if settings_drawer.is_open:
					settings_drawer.schedule_rebuild()
				else:
					settings_drawer.mark_dirty()
			show_toast("Обновление: " + err_msg)
		)
	if updater.has_signal("download_progress"):
		updater.connect("download_progress", _on_update_download_progress)
	if updater.has_signal("update_install_started"):
		updater.connect("update_install_started", func(msg: String):
			_is_update_downloading = false
			_inline_update_dismissed = true
			_update_status_text = "✅ Установка обновления..."
			_update_inline_update_bar()
			update_smartbar_ui()
			if settings_drawer != null:
				if settings_drawer.is_open:
					settings_drawer.schedule_rebuild()
				else:
					settings_drawer.mark_dirty()
			show_toast(msg)
		)
	if updater.has_signal("update_install_failed"):
		updater.connect("update_install_failed", func(msg: String):
			_is_update_downloading = false
			_refresh_update_status_label()
			_update_inline_update_bar()
			if settings_drawer != null:
				if settings_drawer.is_open:
					settings_drawer.schedule_rebuild()
				else:
					settings_drawer.mark_dirty()
			show_toast("Ошибка обновления: " + msg)
		)
	var cached_rel: Variant = updater.get("last_release_info")
	if cached_rel is Dictionary and not (cached_rel as Dictionary).is_empty():
		_on_update_available(cached_rel as Dictionary)

func _refresh_update_status_label() -> void:
	if _pending_update_info.is_empty():
		_update_status_text = ""
	else:
		var ver: String = str(_pending_update_info.get("tag", _pending_update_info.get("version", "")))
		_update_status_text = "🆕 %s (⚙️)" % ver
	update_smartbar_ui()

func _ensure_inline_update_row() -> void:
	if not ui.has("live_status_label") or ui.has("status_update_row"):
		return
	var lbl: Label = ui["live_status_label"] as Label
	if lbl == null or not is_instance_valid(lbl):
		return
	var parent: Node = lbl.get_parent()
	if parent == null:
		return
	var idx: int = lbl.get_index()
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	parent.remove_child(lbl)
	parent.add_child(row)
	parent.move_child(row, idx)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lbl)

	var upd_btn: Button = Button.new()
	upd_btn.text = "⬆️ Обновить"
	upd_btn.visible = false
	upd_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	upd_btn.custom_minimum_size = Vector2(0, 26)
	upd_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	upd_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	upd_btn.pressed.connect(func():
		_inline_update_dismissed = true
		_update_inline_update_bar()
		_on_update_now_pressed()
	)
	row.add_child(upd_btn)

	var dismiss_btn: Button = Button.new()
	dismiss_btn.text = "✕"
	dismiss_btn.tooltip_text = "Скрыть уведомление об обновлении"
	dismiss_btn.visible = false
	dismiss_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	dismiss_btn.custom_minimum_size = Vector2(26, 26)
	dismiss_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dismiss_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
	dismiss_btn.pressed.connect(func():
		_inline_update_dismissed = true
		_update_inline_update_bar()
	)
	row.add_child(dismiss_btn)

	ui["status_update_row"] = row
	ui["inline_update_btn"] = upd_btn
	ui["inline_update_dismiss_btn"] = dismiss_btn
	_update_inline_update_bar()

func _update_inline_update_bar() -> void:
	if not ui.has("inline_update_btn") or not ui.has("inline_update_dismiss_btn"):
		return
	var upd_btn: Button = ui["inline_update_btn"] as Button
	var dis_btn: Button = ui["inline_update_dismiss_btn"] as Button
	if upd_btn == null or not is_instance_valid(upd_btn) or dis_btn == null or not is_instance_valid(dis_btn):
		return
	var should_show: bool = (
		not _pending_update_info.is_empty()
		and not _is_update_downloading
		and not _inline_update_dismissed
		and not is_generating
		and not is_bg_expanding
	)
	upd_btn.visible = should_show
	dis_btn.visible = should_show
	if not should_show:
		return
	var ver_tag: String = str(_pending_update_info.get("tag", _pending_update_info.get("version", ""))).strip_edges()
	upd_btn.text = ("⬆️ Обновить (%s)" % ver_tag) if ver_tag != "" else "⬆️ Обновить"
	upd_btn.tooltip_text = "Скачать и установить обновление %s" % ver_tag
	CommonStyle.apply_accent_button_style(upd_btn, true, 7, 9, 2)
	var pal: Dictionary = ThemeManager.get_palette()
	var d_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 7, 6, 2)
	dis_btn.add_theme_stylebox_override("normal", d_sb)
	var d_hv: StyleBoxFlat = d_sb.duplicate()
	d_hv.bg_color = pal["bg_hover"]
	dis_btn.add_theme_stylebox_override("hover", d_hv)
	dis_btn.add_theme_color_override("font_color", pal["text_muted"])

func _append_release_notes_to_chat(info: Dictionary) -> void:
	if story == null or info.is_empty():
		return
	var tag: String = str(info.get("tag", info.get("version", ""))).strip_edges()
	if tag == "":
		return
	var updater: Node = get_node_or_null("/root/UpdateManager")
	if updater != null and updater.has_method("has_announced_release") and bool(updater.call("has_announced_release", tag)):
		return
	for existing_v in story.chat_story_log:
		if existing_v is Dictionary and str((existing_v as Dictionary).get("release_note_tag", "")) == tag:
			if updater != null and updater.has_method("mark_release_announced"):
				updater.call("mark_release_announced", tag)
			return
	var notes_raw: String = str(info.get("notes", "")).strip_edges()
	var body_md: String = notes_raw if notes_raw != "" else "Установлена версия %s. Подробности релиза доступны на GitHub." % tag
	var entry: Dictionary = {
		"action": "",
		"narrative": "✨ **Обновление %s**\n\n%s" % [tag, body_md],
		"model": "Обновление " + tag,
		"assistant_in_context": false,
		"assistant_temp_context": false,
		"user_in_context": false,
		"user_temp_context": false,
		"release_note_tag": tag,
		"timestamp": Time.get_time_string_from_system().substr(0, 5)
	}
	story.chat_story_log.append(entry)
	if updater != null and updater.has_method("mark_release_announced"):
		updater.call("mark_release_announced", tag)
	_recalculate_chat_context_tokens()
	if story.current_mode == "chat":
		append_latest_narrative_entry()
		_refresh_context_ui_light()
	else:
		NarrativeManager.invalidate_mode_cache(ui)
	_trigger_auto_save(true)

func _on_update_available(info: Dictionary) -> void:
	var new_tag: String = str(info.get("tag", info.get("version", ""))).strip_edges()
	if new_tag != "" and new_tag != _inline_update_tag:
		_inline_update_dismissed = false
		_inline_update_tag = new_tag
	_pending_update_info = info
	_is_update_downloading = false
	_refresh_update_status_label()
	_update_inline_update_bar()
	if settings_drawer != null:
		if settings_drawer.is_open:
			settings_drawer.build_ui()
			settings_drawer.call_deferred("_position_drawer")
		else:
			settings_drawer.mark_dirty()
	var ver: String = str(info.get("tag", info.get("version", "")))
	show_toast("Доступно обновление %s (кнопка «Обновить» в статусе или ⚙️ Настройках)" % ver)

func _on_update_now_pressed() -> void:
	var updater: Node = get_node_or_null("/root/UpdateManager")
	if updater == null:
		return
	var info: Dictionary = _pending_update_info
	if info.is_empty():
		var cached_rel: Variant = updater.get("last_release_info")
		if cached_rel is Dictionary:
			info = cached_rel as Dictionary
	_inline_update_dismissed = true
	_update_inline_update_bar()
	if updater.has_method("has_ready_android_apk") and bool(updater.call("has_ready_android_apk")):
		if updater.has_method("retry_android_install"):
			updater.call("retry_android_install")
		return
	if info.is_empty():
		return
	_pending_update_info = info
	_is_update_downloading = true
	var ver: String = str(info.get("tag", info.get("version", "")))
	_update_status_text = "⬇️ %s: 0%%" % ver
	update_smartbar_ui()
	if updater.has_method("download_and_apply_update"):
		updater.call("download_and_apply_update", info)

func _on_update_skip_pressed() -> void:
	var updater: Node = get_node_or_null("/root/UpdateManager")
	var ver: String = str(_pending_update_info.get("version", ""))
	if updater != null and updater.has_method("skip_version") and not ver.is_empty():
		updater.call("skip_version", ver)
	_pending_update_info.clear()
	_is_update_downloading = false
	_inline_update_dismissed = true
	_update_status_text = ""
	_update_inline_update_bar()
	update_smartbar_ui()
	show_toast("Версия v%s пропущена до следующего релиза" % ver)

func _on_update_download_progress(received: int, total: int) -> void:
	var ver: String = str(_pending_update_info.get("tag", _pending_update_info.get("version", "")))
	var reached_100: bool = false
	if total > 0:
		var pct: int = clampi(int(round(float(received) * 100.0 / float(total))), 0, 100)
		_update_status_text = "⬇️ %s: %d%%" % [ver, pct]
		if pct >= 100:
			reached_100 = true
	else:
		var kb: int = maxi(1, int(received / 1024))
		_update_status_text = "⬇️ %s: %d КБ" % [ver, kb]
	update_smartbar_ui()
	if reached_100 and settings_drawer != null:
		if settings_drawer.is_open:
			settings_drawer.schedule_rebuild()
		else:
			settings_drawer.mark_dirty()

func _cleanup_windows_dpi_compat_layer() -> void:
	if not OS.has_feature("windows"):
		return
	var exe_path: String = OS.get_executable_path().replace("/", "\\")
	if exe_path == "":
		return
	# Удаляем устаревший ключ ~ HIGHDPIAWARE из реестра (записанный в 0.5.11), который переводил окно в System-DPI и вызывал DWM-растяжение на втором мониторе
	OS.create_process("reg.exe", ["delete", "HKCU\\Software\\Microsoft\\Windows NT\\CurrentVersion\\AppCompatFlags\\Layers", "/v", exe_path, "/f"])

func _probe_model_chat_status_async(tree: SceneTree, v_url: String, tok: String, model_id: String) -> String:
	if tree == null or tree.root == null:
		return ""
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = 7.0
	tree.root.add_child(req)
	var u_clean: String = v_url.strip_edges().rstrip("/")
	var ep: String = u_clean + "/chat/completions"
	var eff_tok: String = tok.strip_edges()
	if eff_tok == "" and ("opencode.ai" in u_clean.to_lower()):
		eff_tok = "public"
	var hdrs: Array[String] = ["Content-Type: application/json", "Accept: application/json"]
	if eff_tok != "":
		hdrs.append("Authorization: Bearer " + eff_tok)
	var body: String = JSON.stringify({
		"model": model_id,
		"messages": [{"role": "user", "content": "ok"}],
		"max_tokens": 1,
		"stream": false
	})
	var err: int = req.request(ep, PackedStringArray(hdrs), HTTPClient.METHOD_POST, body)
	if err != OK:
		req.queue_free()
		return ""
	var res: Array = await req.request_completed
	req.queue_free()
	var r_res: int = int(res[0])
	var r_code: int = int(res[1])
	if r_res != HTTPRequest.RESULT_SUCCESS:
		return ""
	if r_code >= 200 and r_code < 300:
		return "ok"
	if r_code == 429 or r_code == 402:
		return "limit"
	if r_code == 401 or r_code == 403 or r_code == 404:
		return "unavailable"
	return ""

func _refresh_free_vendors_models_async() -> void:
	if vendor_manager == null or api == null:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.create_timer(1.2).timeout
	for vid in ["pollinations_free", "opencode_free"]:
		var v: Dictionary = vendor_manager.get_vendor_by_id(vid)
		if v.is_empty() or not bool(v.get("enabled", false)):
			continue
		var v_url: String = str(v.get("base_url", "")).strip_edges()
		if v_url == "":
			continue
		var v_tok: String = str(v.get("auth_token", v.get("api_key", ""))).strip_edges()
		var probe: ApiClient = ApiClient.new()
		probe.base_url = v_url
		probe.provider = str(v.get("protocol", "openai"))
		probe.auth_token = v_tok
		var res: Dictionary = await probe.fetch_models(tree)
		if res.has("models") and res["models"] is Array and (res["models"] as Array).size() > 0:
			var fetched: Array = res["models"] as Array
			var merged: Array = VendorManager.merge_known_models(v, fetched)
			vendor_manager.set_vendor_models(vid, merged)
			if vid == "pollinations_free":
				for pm in merged:
					if VendorManager.is_free_model(v, str(pm)):
						vendor_manager.set_model_status(vid, str(pm), "ok")
			elif vid == "opencode_free":
				var test_m: String = "big-pickle" if merged.has("big-pickle") else str(merged[0])
				var oc_st: String = await _probe_model_chat_status_async(tree, v_url, v_tok, test_m)
				if oc_st != "":
					for om in merged:
						if VendorManager.is_free_model(v, str(om)):
							vendor_manager.set_model_status(vid, str(om), oc_st)
					# Если активен opencode_free без ключа и сервер вернул 429 limit, автоматически переключаем на доступный pollinations_free (openai-fast)
					if oc_st != "ok" and vendor_manager.active_vendor_id == "opencode_free" and not is_generating:
						var pv: Dictionary = vendor_manager.get_vendor_by_id("pollinations_free")
						if not pv.is_empty():
							pv["enabled"] = true
							vendor_manager.set_active("pollinations_free", "openai-fast")
							_on_vendor_applied(pv, "openai-fast")
			if model_switcher != null and model_switcher.is_open:
				model_switcher.refresh_list()
			if vendors_modal != null and vendors_modal.visible:
				vendors_modal.refresh_list()

# ==============================================================================
# v0.6.7: РАСКРЫВАЮЩЕЕСЯ МЕНЮ СТРОКИ СТАТУСА, SVG-ПИКТОГРАММЫ И ФАЙЛОВЫЕ ВЛОЖЕНИЯ
# ==============================================================================

func _get_active_protocol_name() -> String:
	if api == null:
		return "openai"
	return api.detect_provider()

func _apply_svg_icons_theme() -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var fg: Color = pal["text"]
	var muted: Color = pal["text_muted"]
	var acc: Color = pal["accent"]
	var is_chat_m: bool = story == null or story.current_mode == "chat"
	if ui.has("mode_chat_btn") and ui["mode_chat_btn"] is Button:
		IconManager.apply_button_icon(ui["mode_chat_btn"] as Button, "chat", 15, acc if is_chat_m else fg)
	if ui.has("mode_game_btn") and ui["mode_game_btn"] is Button:
		IconManager.apply_button_icon(ui["mode_game_btn"] as Button, "game", 15, acc if not is_chat_m else fg)
	if ui.has("settings_btn") and ui["settings_btn"] is Button:
		IconManager.apply_button_icon(ui["settings_btn"] as Button, "settings", 16, fg)
	if ui.has("copy_all_button") and ui["copy_all_button"] is Button:
		var cp_b: Button = ui["copy_all_button"] as Button
		cp_b.text = ""
		IconManager.apply_button_icon(cp_b, "copy", 15, muted)
	if ui.has("attach_file_btn") and ui["attach_file_btn"] is Button:
		var ab: Button = ui["attach_file_btn"] as Button
		ab.text = ""
		var ab_col: Color = acc if not pending_attachments.is_empty() else fg
		IconManager.apply_button_icon(ab, "paperclip", 18, ab_col)
	_update_fast_mode_btn_ui()
	_update_web_search_btn_ui()
	if ui.has("status_drawer_trigger") and ui["status_drawer_trigger"] is Button:
		var t_btn: Button = ui["status_drawer_trigger"] as Button
		var sb_tn: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 7, 4, 2)
		var sb_th: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(acc.r, acc.g, acc.b, 0.12), Color(acc.r, acc.g, acc.b, 0.30), 1, 7, 4, 2)
		t_btn.add_theme_stylebox_override("normal", sb_tn)
		t_btn.add_theme_stylebox_override("hover", sb_th)
		t_btn.add_theme_stylebox_override("pressed", sb_th)
		t_btn.add_theme_stylebox_override("focus", sb_tn)
	_sync_status_drawer_chevron()
	_refresh_send_stop_button()

func _sync_status_drawer_chevron() -> void:
	if not ui.has("status_drawer_chevron") or not (ui["status_drawer_chevron"] is TextureRect):
		return
	var chev: TextureRect = ui["status_drawer_chevron"] as TextureRect
	var pal: Dictionary = ThemeManager.get_palette()
	var opened: bool = status_controls_popup != null and status_controls_popup.is_open
	chev.texture = IconManager.get_icon("chevron_down" if opened else "chevron_up", 14, pal["accent"] if opened else pal["text_muted"])

func _build_status_controls_state() -> Dictionary:
	var is_chat: bool = story == null or story.current_mode == "chat"
	var sb_act: bool = sandbox_manager != null and sandbox_manager.is_active
	var is_quest_only: bool = (not is_chat) and (not sb_act)
	var cap: Dictionary = api.get_model_reasoning_capability(api.base_url, api.model_name) if api != null else {}
	var cap_mode: String = str(cap.get("mode", ApiClient.REASONING_HYBRID))
	var cap_reason: String = str(cap.get("reason", ""))
	var eff_opts_s: Array[String] = api.get_model_reasoning_effort_options(api.base_url, api.model_name) if api != null else []
	var has_efforts_s: bool = not eff_opts_s.is_empty()
	var eff_now_s: String = api.get_effective_reasoning_effort() if api != null else ""
	var is_locked: bool = (cap_mode == ApiClient.REASONING_NONE) or (cap_mode == ApiClient.REASONING_ONLY and not has_efforts_s)
	var cap_tip: String = "Выбрать уровень размышлений" if has_efforts_s else "Переключить быстрый режим / размышления"
	if cap_mode == ApiClient.REASONING_NONE:
		cap_tip = "🔒 Зафиксировано моделью: без размышлений" + (" (" + cap_reason + ")" if cap_reason != "" else "") + "\nДля сброса нажмите «Обновить модели» у провайдера."
	elif cap_mode == ApiClient.REASONING_ONLY and has_efforts_s:
		cap_tip = "🧠 Уровень размышлений: %s (модель всегда размышляет; нажмите для выбора уровня)" % ApiClient.format_reasoning_effort_ru(eff_now_s)
	elif cap_mode == ApiClient.REASONING_ONLY:
		cap_tip = "🔒 Зафиксировано моделью: только с размышлениями" + (" (" + cap_reason + ")" if cap_reason != "" else "") + "\nДля сброса нажмите «Обновить модели» у провайдера."
	var st_cnt: Dictionary = _count_context_stats() if is_chat else {"main_on": 0, "temp_on": 0}
	var clip_st: Dictionary = FileAttachmentManager.get_clipboard_cache_stats()
	return {
		"fast_mode": api.fast_mode if api != null else false,
		"reasoning_locked": is_locked,
		"reasoning_tooltip": cap_tip,
		"reasoning_has_efforts": has_efforts_s,
		"reasoning_effort_label": ApiClient.format_reasoning_effort_ru(eff_now_s) if (has_efforts_s and eff_now_s != "" and eff_now_s != "none") else "",
		"web_search": web_search_manager != null and web_search_manager.enabled,
		"is_quest_only": is_quest_only,
		"is_chat": is_chat,
		"is_generating": is_generating,
		"no_context": no_context_mode,
		"temp_context": temp_context_mode,
		"bulk_main_all_on": int(st_cnt.get("main_on", 0)) > 0,
		"bulk_tmp_all_on": int(st_cnt.get("temp_on", 0)) > 0,
		"compress_available": settings_drawer == null or settings_drawer.compress_context_available,
		"clip_cache_count": int(clip_st.get("count", 0)),
		"clip_cache_bytes": int(clip_st.get("bytes", 0)),
		"project_active": project_manager != null and project_manager.is_active,
		"project_name": project_manager.get_active_project_name() if project_manager != null else "",
		"project_agent_mode": project_manager.agent_mode if project_manager != null else "auto",
		"mcp_global_enabled": mcp_manager.global_enabled if mcp_manager != null else true,
		"mcp_servers": mcp_manager.get_servers_summary() if mcp_manager != null else [],
		"has_last_sandbox_state": sandbox_manager != null and sandbox_manager.has_last_state(),
		"last_sandbox_title": sandbox_manager.get_last_state_title() if sandbox_manager != null else ""
	}

func _sync_status_controls_popup_state() -> void:
	if status_controls_popup != null and status_controls_popup.is_open:
		status_controls_popup.sync_state(_build_status_controls_state())
	_sync_status_drawer_chevron()

func _on_status_drawer_trigger_pressed() -> void:
	if status_controls_popup == null:
		return
	var anchor: Control = ui.get("status_drawer_panel", ui.get("status_update_row", ui.get("status_drawer_trigger", null))) as Control
	status_controls_popup.toggle_above(anchor, _build_status_controls_state())
	_sync_status_drawer_chevron()

func _on_attach_file_pressed() -> void:
	if status_controls_popup != null and status_controls_popup.is_open:
		status_controls_popup.close()
	if _file_picker_dialog != null and is_instance_valid(_file_picker_dialog):
		_file_picker_dialog.queue_free()
	_file_picker_dialog = FileDialog.new()
	_file_picker_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_picker_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_file_picker_dialog.use_native_dialog = true
	_file_picker_dialog.title = "Выберите файлы для прикрепления"
	var dl_dir: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if dl_dir != "":
		_file_picker_dialog.current_dir = dl_dir
	_file_picker_dialog.files_selected.connect(func(paths: PackedStringArray):
		_attach_file_paths(paths, false)
	)
	_file_picker_dialog.file_selected.connect(func(p: String):
		_attach_file_paths(PackedStringArray([p]), false)
	)
	add_child(_file_picker_dialog)
	_file_picker_dialog.popup_centered_ratio(0.72)

func _on_window_files_dropped(files: PackedStringArray) -> void:
	if files.is_empty():
		return
	_attach_file_paths(files, false)

func _try_paste_clipboard_attachment() -> bool:
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) and DisplayServer.clipboard_has_image():
		var clip_img: Image = DisplayServer.clipboard_get_image()
		if clip_img != null and not clip_img.is_empty():
			var att_img: Dictionary = FileAttachmentManager.save_clipboard_image(clip_img, _get_active_protocol_name())
			if not att_img.is_empty():
				pending_attachments.append(att_img)
				_rebuild_pending_attachments_ui()
				_refresh_idle_status()
				show_toast("Изображение из буфера прикреплено (%s)" % str(att_img.get("size_label", "")))
				return true
	if OS.get_name() == "Windows":
		var clip_txt: String = DisplayServer.clipboard_get().strip_edges() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else ""
		if clip_txt == "":
			var drop_paths: PackedStringArray = FileAttachmentManager.get_windows_clipboard_file_paths()
			if not drop_paths.is_empty():
				_attach_file_paths(drop_paths, true)
				return true
	return false

func _attach_file_paths(paths: PackedStringArray, from_clipboard: bool = false) -> void:
	if paths.is_empty():
		return
	var proto: String = _get_active_protocol_name()
	var added_ok: int = 0
	var added_unsup: int = 0
	var first_unsup_reason: String = ""
	for raw_p in paths:
		var p: String = str(raw_p).strip_edges()
		if p == "":
			continue
		var att: Dictionary = FileAttachmentManager.inspect_file(p, proto, from_clipboard)
		if att.is_empty():
			continue
		pending_attachments.append(att)
		if bool(att.get("supported", false)):
			added_ok += 1
		else:
			added_unsup += 1
			if first_unsup_reason == "":
				first_unsup_reason = str(att.get("name", "")) + ": " + str(att.get("unsupported_reason", "не поддерживается"))
	_rebuild_pending_attachments_ui()
	_refresh_idle_status()
	if added_unsup > 0 and added_ok == 0:
		show_toast("Не поддерживается (вне контекста): %s" % first_unsup_reason)
	elif added_unsup > 0:
		show_toast("Прикреплено: %d (не поддерживается: %d — не попадут в контекст)" % [added_ok + added_unsup, added_unsup])
	elif added_ok == 1:
		var last_a: Dictionary = pending_attachments[pending_attachments.size() - 1]
		show_toast("Прикреплён файл: %s (%s)" % [str(last_a.get("name", "")), str(last_a.get("size_label", ""))])
	elif added_ok > 1:
		show_toast("Прикреплено файлов: %d" % added_ok)

func _remove_pending_attachment_by_id(att_id: String) -> void:
	for i in range(pending_attachments.size()):
		var a_var: Variant = pending_attachments[i]
		if a_var is Dictionary and str((a_var as Dictionary).get("id", "")) == att_id:
			pending_attachments.remove_at(i)
			break
	_rebuild_pending_attachments_ui()
	_refresh_idle_status()

func _rebuild_pending_attachments_ui() -> void:
	if not ui.has("pending_attachments_scroll") or not ui.has("pending_attachments_box"):
		return
	var sc: ScrollContainer = ui["pending_attachments_scroll"] as ScrollContainer
	var box: HBoxContainer = ui["pending_attachments_box"] as HBoxContainer
	for ch in box.get_children():
		ch.queue_free()
	if pending_attachments.is_empty():
		sc.visible = false
		_apply_svg_icons_theme()
		call_deferred("_sync_feed_spacers")
		return
	FileAttachmentManager.revalidate_for_protocol(pending_attachments, _get_active_protocol_name())
	sc.visible = true
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var chip_fs: int = maxi(11, ThemeManager.last_font_size - 3)
	for a_var in pending_attachments:
		if not (a_var is Dictionary):
			continue
		var a: Dictionary = a_var as Dictionary
		var att_id: String = str(a.get("id", ""))
		var att_path: String = str(a.get("path", ""))
		var att_name: String = str(a.get("name", "Файл"))
		var att_sz: String = str(a.get("size_label", ""))
		var is_sup: bool = bool(a.get("supported", false))
		var reason: String = str(a.get("unsupported_reason", ""))
		var kind: String = str(a.get("kind", "unsupported"))
		var ext: String = str(a.get("ext", ""))

		var chip: PanelContainer = PanelContainer.new()
		var bg_c: Color = Color(0.24, 0.16, 0.05, 0.92) if (not is_sup and dark) else (Color(1.0, 0.95, 0.85, 0.98) if not is_sup else pal["bg_subtle"])
		var bd_c: Color = (Color("#f59e0b") if dark else Color("#d97706")) if not is_sup else pal["border"]
		chip.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(bg_c, bd_c, 1, 9, 7, 4))
		var is_img_chip: bool = FileAttachmentManager.is_image_attachment(a)
		var act_hint: String = "Клик — просмотр (как видит модель)" if is_img_chip else "Клик — открыть файл"
		chip.tooltip_text = ("%s (%s)\nВне контекста: %s\n%s" % [att_name, att_sz, reason, act_hint]) if not is_sup else ("%s (%s)\n%s" % [att_name, att_sz, act_hint])

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		chip.add_child(row)

		var thumb_var: Variant = a.get("thumb_tex", null)
		if thumb_var is Texture2D:
			var tr: TextureRect = TextureRect.new()
			tr.texture = thumb_var as Texture2D
			tr.custom_minimum_size = Vector2(24, 24)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(tr)
		else:
			var ic_tr: TextureRect = TextureRect.new()
			var ic_name: String = IconManager.get_icon_for_file_kind(kind, is_sup, ext)
			var ic_col: Color = (Color("#f59e0b") if dark else Color("#b45309")) if not is_sup else pal["accent"]
			ic_tr.texture = IconManager.get_icon(ic_name, 16, ic_col)
			ic_tr.custom_minimum_size = Vector2(18, 18)
			ic_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(ic_tr)

		var open_btn: Button = Button.new()
		open_btn.flat = true
		open_btn.focus_mode = Control.FOCUS_NONE
		open_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var short_n: String = att_name if att_name.length() <= 24 else (att_name.substr(0, 14) + "…" + att_name.substr(att_name.length() - 8))
		open_btn.text = short_n + ((" · " + att_sz) if att_sz != "" else "") + (" · вне контекста" if not is_sup else "")
		open_btn.add_theme_font_size_override("font_size", chip_fs)
		var fg_c: Color = (Color("#fbbf24") if dark else Color("#92400e")) if not is_sup else pal["text"]
		open_btn.add_theme_color_override("font_color", fg_c)
		open_btn.add_theme_color_override("font_hover_color", pal["accent"])
		open_btn.pressed.connect(_on_open_attachment_path.bind(a))
		row.add_child(open_btn)

		var rm_btn: Button = Button.new()
		rm_btn.flat = true
		rm_btn.focus_mode = Control.FOCUS_NONE
		rm_btn.custom_minimum_size = Vector2(22, 22)
		rm_btn.tooltip_text = "Убрать файл"
		IconManager.apply_button_icon(rm_btn, "close", 13, pal["text_muted"])
		rm_btn.pressed.connect(_remove_pending_attachment_by_id.bind(att_id))
		row.add_child(rm_btn)

		box.add_child(chip)
	_apply_svg_icons_theme()
	call_deferred("_sync_feed_spacers")

func _on_open_attachment_path(target: Variant) -> void:
	if FileAttachmentManager.is_image_attachment(target) and image_viewer_modal != null:
		var att_d: Dictionary = (target as Dictionary) if (target is Dictionary) else {"path": str(target), "name": str(target).get_file(), "kind": "image"}
		var prev: Dictionary = FileAttachmentManager.load_model_preview_image(att_d)
		if bool(prev.get("ok", false)):
			image_viewer_modal.open_preview(prev)
		else:
			show_toast(str(prev.get("error", "Не удалось открыть изображение")))
		return
	var path_str: String = str((target as Dictionary).get("path", "")) if (target is Dictionary) else str(target)
	_on_open_attachment_path_external(path_str)

func _on_open_attachment_path_external(path: String) -> void:
	var res: Dictionary = FileAttachmentManager.open_attachment_file(path)
	if not bool(res.get("ok", false)):
		show_toast(str(res.get("error", "Не удалось открыть файл")))

func _on_open_attachment_folder(path: String) -> void:
	var res: Dictionary = FileAttachmentManager.open_containing_folder(path)
	if not bool(res.get("ok", false)):
		show_toast(str(res.get("error", "Не удалось открыть папку")))

func _on_clear_clipboard_cache_requested(post_chat_notice: bool = false) -> void:
	var res: Dictionary = FileAttachmentManager.clear_clipboard_cache()
	_sync_status_controls_popup_state()
	var cnt: int = int(res.get("deleted_count", 0))
	var freed: int = int(res.get("freed_bytes", 0))
	var msg: String = "Кеш буфера обмена уже пуст." if cnt == 0 else ("Очищено файлов из кеша буфера: %d (освобождено %s)." % [cnt, FileAttachmentManager.format_size(freed)])
	show_toast(msg)
	if post_chat_notice and story != null and story.current_mode == "chat":
		_append_system_notice_to_chat("Команда /clear_clipboard_cache", msg + "\nПапка кеша: `" + str(res.get("dir", "")) + "`")

func _append_unsupported_only_files_entry(atts: Array, ts: String) -> void:
	var saved_atts: Array = FileAttachmentManager.strip_heavy_fields_for_history(atts)
	var lines: PackedStringArray = PackedStringArray()
	for a_var in saved_atts:
		if a_var is Dictionary:
			var a: Dictionary = a_var as Dictionary
			lines.append("- **" + str(a.get("name", "файл")) + "** — " + str(a.get("unsupported_reason", "формат не поддерживается")))
	var notice_md: String = "Прикреплённые файлы не поддерживаются текущей моделью и **не были переданы в контекст** (запрос к ИИ не отправлялся):\n\n" + "\n".join(lines)
	var entry: Dictionary = {
		"action": "",
		"attachments": saved_atts,
		"user_timestamp": ts if ts != "" else _format_now_timestamp(),
		"narrative": notice_md,
		"timestamp": _format_now_timestamp(),
		"thinking": "",
		"thinking_expanded": false,
		"stats": {},
		"model": "Локальная проверка",
		"address": "",
		"user_in_context": false,
		"assistant_in_context": false,
		"user_temp_context": false,
		"assistant_temp_context": false
	}
	story.chat_story_log.append(entry)
	update_smartbar_ui()
	if story.current_mode == "chat":
		append_latest_narrative_entry()
	else:
		NarrativeManager.invalidate_mode_cache(ui, "chat")
	_trigger_auto_save()
	show_toast("Файлы сохранены в ленте с пометкой «вне контекста»")

# ==============================================================================
# РЕЖИМ «ВЕДЕНИЕ ПРОЕКТА» (v0.7.0)
# ==============================================================================

func _on_agent_max_steps_changed(new_limit: int) -> void:
	if mcp_agent != null and mcp_agent.has_method("set_max_steps_limit"):
		mcp_agent.set_max_steps_limit(new_limit)
	show_toast("🔄 Лимит шагов агента: " + ("без лимита (∞)" if new_limit <= 0 else str(new_limit)))

func _on_toggle_mcp_global() -> void:
	if mcp_manager == null:
		return
	if remote_manager != null and remote_manager.client_active:
		remote_manager.client_send_action("toggle_mcp_global")
		return
	mcp_manager.set_global_enabled(not mcp_manager.global_enabled)
	_update_mcp_status_dot()
	_sync_status_controls_popup_state()
	if settings_drawer != null:
		if settings_drawer.is_open:
			settings_drawer.schedule_rebuild()
		else:
			settings_drawer.mark_dirty()
	show_toast("🧩 MCP-серверы: " + ("включены" if mcp_manager.global_enabled else "все временно отключены"))

func _on_toggle_mcp_server(server_id: String) -> void:
	if mcp_manager == null:
		return
	var cur_en: bool = false
	var srv_nm: String = server_id
	for s_v in mcp_manager.servers:
		if s_v is Dictionary and str((s_v as Dictionary).get("id", "")) == server_id:
			cur_en = bool((s_v as Dictionary).get("enabled", true))
			srv_nm = str((s_v as Dictionary).get("name", server_id))
			break
	mcp_manager.set_server_enabled(server_id, not cur_en)
	_update_mcp_status_dot()
	_sync_status_controls_popup_state()
	if settings_drawer != null:
		if settings_drawer.is_open:
			settings_drawer.schedule_rebuild()
		else:
			settings_drawer.mark_dirty()
	show_toast("🧩 MCP «%s»: %s" % [srv_nm, "включён" if (not cur_en) else "отключён"])

func _on_open_remote_modal_pressed() -> void:
	if settings_drawer != null and settings_drawer.is_open:
		settings_drawer.close()
	if remote_modal != null:
		remote_modal.open_modal()

func _setup_remote_client_banner() -> void:
	if not ui.has("left_vbox") or _remote_client_banner != null:
		return
	var left_vbox: VBoxContainer = ui["left_vbox"] as VBoxContainer
	if left_vbox == null:
		return
	_remote_client_banner = PanelContainer.new()
	_remote_client_banner.visible = false
	_remote_client_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hb: HBoxContainer = HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 8)
	_remote_client_banner.add_child(hb)

	_remote_client_banner_lbl = Label.new()
	_remote_client_banner_lbl.text = "🌐 Подключено к серверу"
	_remote_client_banner_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_remote_client_banner_lbl.clip_text = true
	_remote_client_banner_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hb.add_child(_remote_client_banner_lbl)

	var ref_b: Button = Button.new()
	ref_b.text = "🔄"
	ref_b.tooltip_text = "Обновить состояние с сервера"
	ref_b.custom_minimum_size = Vector2(32, 28)
	ref_b.pressed.connect(func():
		if remote_manager != null:
			remote_manager.force_refresh_client_state()
	)
	hb.add_child(ref_b)

	var dc_b: Button = Button.new()
	dc_b.text = "Отключиться"
	dc_b.custom_minimum_size = Vector2(108, 28)
	dc_b.pressed.connect(func():
		if remote_manager != null:
			remote_manager.disconnect_client("Отключено пользователем")
	)
	hb.add_child(dc_b)

	left_vbox.add_child(_remote_client_banner)
	left_vbox.move_child(_remote_client_banner, 0)
	_style_remote_client_banner()

func _style_remote_client_banner() -> void:
	if _remote_client_banner == null:
		return
	var dark: bool = ThemeManager.is_dark()
	var fg: Color = Color("#38bdf8") if dark else Color("#0369a1")
	_remote_client_banner.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(Color(fg.r, fg.g, fg.b, 0.16 if dark else 0.12), Color(fg.r, fg.g, fg.b, 0.50), 1, 8, 10, 6))
	if _remote_client_banner_lbl != null:
		_remote_client_banner_lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(-1, 13))
		_remote_client_banner_lbl.add_theme_color_override("font_color", fg)

static func _compute_traces_sig(tr_arr: Array) -> String:
	if tr_arr.is_empty():
		return "0"
	var parts: Array[String] = [str(tr_arr.size())]
	for tv in tr_arr:
		if tv is Dictionary:
			var td: Dictionary = tv as Dictionary
			parts.append("%s:%d:%d:%d:%d:%s" % [
				str(td.get("tool_name", "")),
				1 if bool(td.get("running", false)) else 0,
				1 if bool(td.get("is_error", false)) else 0,
				int(td.get("elapsed_ms", 0)),
				str(td.get("output", "")).length(),
				str(td.get("called_at", ""))
			])
		else:
			parts.append(str(tv).substr(0, 16))
	return "|".join(parts).sha256_text().substr(0, 12)

func _build_remote_host_snapshot(query_params: Dictionary = {}) -> Dictionary:
	var live_tr: Array = []
	var step_idx_now: int = 0
	var live_sdev_now: String = _pending_sender_device if is_generating else ""
	var live_u_is_sys_now: bool = false
	var live_u_sys_title_now: String = ""
	var agent_has_snap: bool = false
	var agent_u_now: String = ""
	if mcp_agent != null and mcp_agent.has_method("peek_live_snapshot"):
		var ps_v: Variant = mcp_agent.call("peek_live_snapshot")
		if ps_v is Dictionary and not (ps_v as Dictionary).is_empty():
			var ps_d: Dictionary = ps_v as Dictionary
			agent_has_snap = true
			if ps_d.get("traces", []) is Array:
				live_tr = (ps_d.get("traces", []) as Array).duplicate(true)
			step_idx_now = int(ps_d.get("step_cards_emitted", 0))
			live_u_is_sys_now = bool(ps_d.get("user_is_system", false))
			live_u_sys_title_now = str(ps_d.get("user_system_title", ""))
			if live_u_is_sys_now:
				live_sdev_now = ""
			else:
				var ag_sd: String = str(ps_d.get("sender_device", "")).strip_edges()
				if ag_sd != "":
					live_sdev_now = ag_sd
			agent_u_now = str(ps_d.get("user_text", ""))
	var total_entries: int = story.chat_story_log.size() if story != null else 0
	var theme_env: Dictionary = ThemeManager.export_theme_env()
	var mcp_sig: String = "%d|%d" % [1 if (mcp_manager != null and mcp_manager.global_enabled) else 0, mcp_manager.servers.size() if mcp_manager != null else 0]
	var v_sig: String = "%s|%s|%d|%d" % [
		vendor_manager.active_vendor_id if vendor_manager != null else "",
		vendor_manager.active_model if vendor_manager != null else "",
		vendor_manager.vendors.size() if vendor_manager != null else 0,
		vendor_manager.favorites.size() if vendor_manager != null else 0
	]
	if vendor_manager != null:
		for vv in vendor_manager.vendors:
			if vv is Dictionary:
				var vm_arr: Variant = (vv as Dictionary).get("models", [])
				v_sig += ",%s:%d:%d" % [str((vv as Dictionary).get("id", "")), (vm_arr as Array).size() if vm_arr is Array else 0, 1 if bool((vv as Dictionary).get("enabled", true)) else 0]
	var ws_rev: String = ("%s|%s|%s|%d|%s|%s|%d" % [
		v_sig,
		mcp_sig,
		str(theme_env.get("mode", 0)) + ":" + str(theme_env.get("bg_pattern", "")) + ":" + str(theme_env.get("bg_random_seed", 1)) + ":" + str(1 if bool(theme_env.get("code_word_wrap", false)) else 0),
		1 if (web_search_manager != null and web_search_manager.enabled) else 0,
		web_search_manager.search_provider if web_search_manager != null else "",
		project_manager.get_active_project_name() if (project_manager != null and project_manager.is_active) else "",
		slash_manager.custom_commands.size() if slash_manager != null else 0
	]).sha256_text().substr(0, 16)
	var has_approval: bool = _approval_banner != null and is_instance_valid(_approval_banner) and _approval_banner.visible and not _approval_active_info.is_empty()
	var appr_sig: String = str(_approval_active_info.get("title", "")) + "|" + str(_approval_active_info.get("details", "")).substr(0, 64) if has_approval else ""
	var p_active_now: bool = project_manager != null and project_manager.is_active
	var tree_rev_now: String = ""
	if p_active_now:
		var cur_pd: String = project_manager.active_project_dir
		var now_tr_ms: int = Time.get_ticks_msec()
		if cur_pd != _remote_cached_tree_dir or now_tr_ms - _remote_cached_tree_rev_ms >= 5000:
			var root_list: Dictionary = _build_remote_project_tree_listing("")
			var e_arr_v: Variant = root_list.get("entries", [])
			var e_cnt_now: int = (e_arr_v as Array).size() if e_arr_v is Array else 0
			var e_names_s: String = ""
			if e_arr_v is Array:
				for e_it in (e_arr_v as Array):
					if e_it is Dictionary:
						e_names_s += str((e_it as Dictionary).get("name", "")) + ","
			_remote_cached_tree_dir = cur_pd
			_remote_cached_tree_rev = (cur_pd + "|" + str(e_cnt_now) + "|" + e_names_s).sha256_text().substr(0, 12)
			_remote_cached_tree_rev_ms = now_tr_ms
		tree_rev_now = _remote_cached_tree_rev
	var live_u_now: String = agent_u_now
	if is_generating and _active_gen_mode == "chat" and (not agent_has_snap or (step_idx_now == 0 and live_u_now == "")):
		live_u_now = _active_gen_action if _active_gen_action != "" else str(ui.get("_live_stream_user_text", ""))
	var last_ts_h: String = ""
	var last_len_h: int = 0
	if story != null and total_entries > 0:
		var last_eh: Variant = story.chat_story_log[total_entries - 1]
		if last_eh is Dictionary:
			last_ts_h = str((last_eh as Dictionary).get("timestamp", ""))
			last_len_h = str((last_eh as Dictionary).get("narrative", "")).length()
	var live_tr_sig_now: String = _compute_traces_sig(live_tr)
	var q_brief: Array = []
	var q_sig_parts: Array[String] = []
	for q_v in request_queue:
		if q_v is Dictionary:
			var qd: Dictionary = q_v as Dictionary
			var q_id: String = str(qd.get("id", ""))
			var q_sd: String = str(qd.get("sender_device", "")).strip_edges()
			var q_tx: String = str(qd.get("text", "")).substr(0, 240)
			q_brief.append({
				"id": q_id,
				"mode": str(qd.get("mode", "chat")),
				"target_kind": str(qd.get("target_kind", "chat")),
				"text": q_tx,
				"timestamp": str(qd.get("timestamp", "")),
				"no_context": bool(qd.get("no_context", false)),
				"temp_context": bool(qd.get("temp_context", false)),
				"sender_device": q_sd
			})
			q_sig_parts.append(q_id + ":" + q_sd + ":" + str(q_tx.length()))
	var q_sig_now: String = "|".join(q_sig_parts)
	var log_rev_now: String = "%d|%s|%d" % [total_entries, last_ts_h, last_len_h]
	var rev_s: String = "%d|%d|%d|%s|%s|%d|%s|%s|%s|%s|%d|%d|%d|%d|%s|%d|%d|%s|%s|%d|%d|%s|%d|%s" % [
		total_entries,
		1 if is_generating else 0,
		_live_stream_text.length(),
		_live_stream_status + "|" + _live_status_text,
		api.model_name if api != null else "",
		story.chat_tokens if story != null else 0,
		q_sig_now,
		live_tr_sig_now,
		ws_rev,
		appr_sig.sha256_text().substr(0, 8) if appr_sig != "" else "",
		1 if (api != null and api.fast_mode) else 0,
		1 if no_context_mode else 0,
		1 if temp_context_mode else 0,
		1 if (web_search_manager != null and web_search_manager.enabled) else 0,
		project_manager.agent_mode if project_manager != null else "auto",
		_live_output_tokens,
		_live_thinking_text.length(),
		str(int(_live_elapsed_sec)),
		tree_rev_now,
		live_u_now.length(),
		step_idx_now,
		live_sdev_now,
		1 if live_u_is_sys_now else 0,
		live_u_sys_title_now
	]
	var send_log_now: bool = (str(query_params.get("log_rev", "")) != log_rev_now)
	if str(query_params.get("rev", "")) == rev_s and str(query_params.get("ws_rev", "")) == ws_rev and not send_log_now:
		return {"unchanged": true, "rev": rev_s, "ws_rev": ws_rev, "log_rev": log_rev_now}
	var start_i: int = maxi(0, total_entries - 36)
	var tail_entries: Array = []
	if send_log_now and story != null:
		for i in range(start_i, total_entries):
			var ev: Variant = story.chat_story_log[i]
			if ev is Dictionary:
				tail_entries.append((ev as Dictionary).duplicate(true))
	var ctx_lim: int = int(api.call("get_model_context_limit")) if (api != null and api.has_method("get_model_context_limit")) else 128000
	var out: Dictionary = {
		"rev": rev_s,
		"ws_rev": ws_rev,
		"log_rev": log_rev_now,
		"mode": story.current_mode if story != null else "chat",
		"model_name": api.model_name if api != null else "",
		"base_url": api.base_url if api != null else "",
		"provider": api.provider if api != null else "auto",
		"reasoning_effort": api.reasoning_effort if api != null else "",
		"context_limit": ctx_lim,
		"is_generating": is_generating,
		"live_status": _live_stream_status,
		"live_status_short": _live_status_text,
		"live_elapsed_sec": _live_elapsed_sec,
		"live_tokens": _live_output_tokens,
		"live_thinking": _live_thinking_text.substr(maxi(0, _live_thinking_text.length() - 3500)),
		"live_user_text": live_u_now,
		"live_user_is_system": live_u_is_sys_now,
		"live_user_system_title": live_u_sys_title_now,
		"live_sender_device": live_sdev_now,
		"live_step_idx": step_idx_now,
		"live_text": _live_stream_clean_text if _live_stream_clean_text != "" else _live_stream_text,
		"live_traces": live_tr,
		"chat_tokens": story.chat_tokens if story != null else 0,
		"chat_context_tokens": story.chat_context_tokens if story != null else 0,
		"fast_mode": api.fast_mode if api != null else false,
		"web_search": web_search_manager != null and web_search_manager.enabled,
		"web_search_provider": web_search_manager.search_provider if web_search_manager != null else "auto",
		"no_context": no_context_mode,
		"temp_context": temp_context_mode,
		"project_active": p_active_now,
		"project_name": project_manager.get_active_project_name() if p_active_now else "",
		"project_agent_mode": project_manager.agent_mode if project_manager != null else "auto",
		"project_tree_rev": tree_rev_now,
		"pending_approval": _approval_active_info.duplicate(true) if has_approval else {},
		"queue": q_brief,
		"total_entries": total_entries,
		"tail_offset": start_i
	}
	if send_log_now:
		out["chat_log"] = tail_entries
	if str(query_params.get("ws_rev", "")) != ws_rev:
		out["workspace"] = {
			"theme_env": theme_env,
			"vendors": vendor_manager.export_remote_workspace_view() if vendor_manager != null else {},
			"mcp": mcp_manager.export_remote_view() if mcp_manager != null else {},
			"slash_commands": slash_manager.export_remote_view() if slash_manager != null else []
		}
	return out

func _execute_remote_host_action(act: Dictionary) -> Dictionary:
	var kind: String = str(act.get("action", "")).strip_edges()
	match kind:
		"send_chat":
			var txt: String = str(act.get("text", "")).strip_edges()
			if txt == "":
				return {"ok": false, "error": "Пустое сообщение"}
			var s_dev: String = str(act.get("sender_device", "")).strip_edges()
			if s_dev == "":
				s_dev = "Устройство"
			if story.current_mode != "chat":
				set_mode("chat")
			if is_generating:
				_enqueue_request("chat", "chat", txt, no_context_mode, temp_context_mode, [], s_dev)
			else:
				_launch_chat_request(txt, no_context_mode, temp_context_mode, "", [], s_dev)
			return {"ok": true}
		"stop_generation":
			_request_stop_generation(bool(act.get("clear_queue", false)), false)
			return {"ok": true}
		"remove_queue_item":
			_on_queue_item_remove(str(act.get("id", "")))
			return {"ok": true}
		"interrupt_queue_item":
			_on_queue_item_interrupt(str(act.get("id", "")))
			return {"ok": true}
		"toggle_fast_mode":
			_on_fast_mode_toggled()
			return {"ok": true}
		"toggle_web_search":
			_on_web_search_toggled()
			return {"ok": true}
		"toggle_no_context":
			_on_no_context_toggled()
			return {"ok": true}
		"toggle_temp_context":
			_on_temp_context_toggled()
			return {"ok": true}
		"clear_chat":
			_on_clear_mode_pressed()
			return {"ok": true}
		"select_model":
			if vendor_manager == null:
				return {"ok": false, "error": "Менеджер моделей недоступен"}
			var vid: String = str(act.get("vendor_id", "")).strip_edges()
			var m_name: String = str(act.get("model_name", "")).strip_edges()
			var v_d: Dictionary = vendor_manager.get_vendor_by_id(vid)
			if v_d.is_empty():
				return {"ok": false, "error": "Провайдер не найден на хосте"}
			vendor_manager.set_active(vid, m_name)
			_on_vendor_applied(v_d, m_name)
			return {"ok": true, "toast": "🔌 Хост переключён на: %s" % m_name}
		"toggle_favorite_model":
			if vendor_manager == null:
				return {"ok": false, "error": "Менеджер моделей недоступен"}
			var f_vid: String = str(act.get("vendor_id", "")).strip_edges()
			var f_m: String = str(act.get("model_name", "")).strip_edges()
			vendor_manager.toggle_favorite(f_vid, f_m)
			update_smartbar_ui()
			return {"ok": true}
		"refresh_vendor_models":
			if vendor_manager == null:
				return {"ok": false, "error": "Менеджер моделей недоступен"}
			var rv_id: String = str(act.get("vendor_id", "")).strip_edges()
			var rv_d: Dictionary = vendor_manager.get_vendor_by_id(rv_id)
			if rv_d.is_empty():
				return {"ok": false, "error": "Провайдер не найден на хосте"}
			_refresh_single_vendor_models_on_host(rv_d)
			return {"ok": true, "toast": "🔄 Обновляю модели на хосте..."}
		"toggle_mcp_global":
			_on_toggle_mcp_global()
			return {"ok": true}
		"set_project_agent_mode":
			var rm_mode: String = str(act.get("mode", "auto"))
			_set_project_agent_mode(rm_mode)
			return {"ok": true}
		"toggle_context_entry":
			var c_idx: int = int(act.get("index", -1))
			var c_u: bool = bool(act.get("is_user", false))
			_on_toggle_context_index(c_idx, c_u)
			return {"ok": true}
		"toggle_temp_context_entry":
			var t_idx: int = int(act.get("index", -1))
			var t_u: bool = bool(act.get("is_user", false))
			_on_toggle_temp_context_index(t_idx, t_u)
			return {"ok": true}
		"delete_message":
			var d_idx: int = int(act.get("index", -1))
			var d_u: bool = bool(act.get("is_user", false))
			_on_delete_message_index(d_idx, d_u)
			return {"ok": true}
		"approval_response":
			var appr: bool = bool(act.get("approved", false))
			if _approval_callback.is_valid():
				_finish_agent_approval_prompt(appr)
				return {"ok": true, "toast": "✅ Подтверждено на хосте" if appr else "❌ Отклонено на хосте"}
			return {"ok": false, "error": "На хосте нет активного запроса подтверждения"}
	return {"ok": false, "error": "Неизвестная команда: " + kind}

func _refresh_single_vendor_models_on_host(v_dict: Dictionary) -> void:
	if vendor_manager == null or v_dict.is_empty():
		return
	var vid: String = str(v_dict.get("id", ""))
	var v_url: String = str(v_dict.get("base_url", ""))
	var temp_api: ApiClient = ApiClient.new()
	temp_api.base_url = v_url
	temp_api.provider = str(v_dict.get("protocol", "auto"))
	temp_api.auth_token = str(v_dict.get("auth_token", ""))
	temp_api.clear_provider_caches(v_url)
	var res: Dictionary = await temp_api.fetch_models(get_tree())
	if api != null:
		api.reload_caches()
	if res.has("models") and res["models"] is Array and (res["models"] as Array).size() > 0:
		vendor_manager.set_vendor_models(vid, res["models"] as Array)
		_on_vendor_models_refreshed(vid, v_url)
		show_toast("🔄 Модели обновлены (по запросу клиента): %s" % str(v_dict.get("name", vid)))

func _on_remote_client_connected(info: Dictionary) -> void:
	if _remote_local_backup.is_empty() and story != null:
		_remote_local_backup = {
			"chat_log": story.chat_story_log.duplicate(true),
			"chat_tokens": story.chat_tokens,
			"chat_context_tokens": story.chat_context_tokens,
			"mode": story.current_mode,
			"no_context": no_context_mode,
			"temp_context": temp_context_mode,
			"web_search": web_search_manager != null and web_search_manager.enabled,
			"theme_env": ThemeManager.export_theme_env(),
			"vendors": vendor_manager.backup_local_workspace_view() if vendor_manager != null else {},
			"mcp": mcp_manager.backup_local_view() if mcp_manager != null else {},
			"slash": slash_manager.backup_local_view() if slash_manager != null else [],
			"api_model": api.model_name if api != null else "",
			"api_url": api.base_url if api != null else "",
			"api_provider": api.provider if api != null else "auto",
			"api_fast": api.fast_mode if api != null else true,
			"api_effort": api.reasoning_effort if api != null else "",
			"project_agent_mode": project_manager.agent_mode if project_manager != null else "auto",
			"remote_tail_offset": 0
		}
	if model_switcher != null:
		model_switcher.remote_mode_active = true
	_remote_last_log_sig = ""
	_remote_last_approval_sig = ""
	_remote_last_live_text = ""
	_remote_last_live_status = ""
	_remote_last_live_thinking = ""
	_remote_last_live_traces_sig = ""
	_remote_last_live_user_text = ""
	_remote_optimistic_user_text = ""
	_remote_last_smartbar_sig = ""
	_remote_last_live_step_idx = -1
	_remote_client_follow_bottom = true
	_remote_expanded_think_keys.clear()
	_remote_queue_items.clear()
	_remote_last_queue_sig = ""
	_refresh_queue_placeholders_ui()
	_remote_project_active = false
	_remote_project_name = ""
	_remote_last_tree_rev = ""
	_remote_tree_pending_items.clear()
	_project_tree_expanded = false
	_project_tree_pinned = false
	if story != null and story.current_mode != "chat":
		set_mode("chat")
	if _remote_client_banner != null:
		_style_remote_client_banner()
		var nm: String = str(info.get("name", ""))
		var hs: String = str(info.get("host", ""))
		var pt: int = int(info.get("port", RemoteHostManager.DEFAULT_PORT))
		_remote_client_banner_lbl.text = "🌐 Подключено к: %s (%s:%d)" % [nm, hs, pt]
		_remote_client_banner.visible = true
	show_toast("🌐 Подключено к «%s» (окружение хоста загружается, локальное сохранено)" % str(info.get("name", "")))

func _on_remote_client_disconnected(reason: String) -> void:
	if _remote_client_banner != null:
		_remote_client_banner.visible = false
	if model_switcher != null:
		model_switcher.remote_mode_active = false
	hide_agent_approval_prompt()
	clear_live_stream()
	set_ui_locked(false)
	if not _remote_local_backup.is_empty() and story != null:
		ThemeManager.restore_local_theme_env(_remote_local_backup.get("theme_env", {}) as Dictionary)
		if vendor_manager != null:
			vendor_manager.restore_local_workspace_view(_remote_local_backup.get("vendors", {}) as Dictionary)
		if mcp_manager != null:
			mcp_manager.restore_local_view(_remote_local_backup.get("mcp", {}) as Dictionary)
		if slash_manager != null:
			slash_manager.restore_local_view(_remote_local_backup.get("slash", []) as Array)
		if api != null:
			api.model_name = str(_remote_local_backup.get("api_model", api.model_name))
			api.base_url = str(_remote_local_backup.get("api_url", api.base_url))
			api.provider = str(_remote_local_backup.get("api_provider", api.provider))
			api.fast_mode = bool(_remote_local_backup.get("api_fast", api.fast_mode))
			api.reasoning_effort = str(_remote_local_backup.get("api_effort", api.reasoning_effort))
		if web_search_manager != null:
			web_search_manager.enabled = bool(_remote_local_backup.get("web_search", false))
		if project_manager != null and _remote_local_backup.has("project_agent_mode"):
			project_manager.set_agent_mode(str(_remote_local_backup.get("project_agent_mode", "auto")), false)
		no_context_mode = bool(_remote_local_backup.get("no_context", false))
		temp_context_mode = bool(_remote_local_backup.get("temp_context", false))
		story.chat_story_log = (_remote_local_backup.get("chat_log", []) as Array).duplicate(true)
		story.chat_tokens = int(_remote_local_backup.get("chat_tokens", 0))
		story.chat_context_tokens = int(_remote_local_backup.get("chat_context_tokens", 0))
		var prev_m: String = str(_remote_local_backup.get("mode", "chat"))
		_remote_local_backup.clear()
		_apply_theme_to_ui()
		if story.current_mode != prev_m:
			set_mode(prev_m)
		else:
			rebuild_narrative()
		if model_switcher != null and model_switcher.is_open:
			model_switcher.refresh_list()
		if settings_drawer != null:
			settings_drawer.mark_dirty()
		update_smartbar_ui()
	_remote_last_log_sig = ""
	_remote_last_approval_sig = ""
	_remote_last_live_text = ""
	_remote_last_live_status = ""
	_remote_last_live_thinking = ""
	_remote_last_live_traces_sig = ""
	_remote_last_live_user_text = ""
	_remote_optimistic_user_text = ""
	_remote_last_smartbar_sig = ""
	_remote_last_live_step_idx = -1
	_remote_client_follow_bottom = true
	_remote_expanded_think_keys.clear()
	_remote_queue_items.clear()
	_remote_last_queue_sig = ""
	_remote_project_active = false
	_remote_project_name = ""
	_remote_last_tree_rev = ""
	_remote_tree_pending_items.clear()
	_project_tree_expanded = false
	_project_tree_pinned = false
	if _project_tree != null and is_instance_valid(_project_tree):
		_project_tree.clear()
	_update_project_banner()
	if reason != "":
		show_toast("🔌 " + reason)

func _on_remote_client_state_received(snap: Dictionary) -> void:
	if story == null or remote_manager == null or not remote_manager.client_active:
		return
	var ws_v: Variant = snap.get("workspace", null)
	if ws_v is Dictionary:
		var ws: Dictionary = ws_v as Dictionary
		if ws.has("theme_env") and ws["theme_env"] is Dictionary:
			if ThemeManager.apply_remote_theme_env(ws["theme_env"] as Dictionary):
				_apply_theme_to_ui()
		if ws.has("vendors") and ws["vendors"] is Dictionary and vendor_manager != null:
			vendor_manager.apply_remote_workspace_view(ws["vendors"] as Dictionary)
			if model_switcher != null and model_switcher.is_open:
				model_switcher.refresh_list()
		if ws.has("mcp") and ws["mcp"] is Dictionary and mcp_manager != null:
			mcp_manager.apply_remote_view(ws["mcp"] as Dictionary)
			_update_mcp_status_dot()
		if ws.has("slash_commands") and ws["slash_commands"] is Array and slash_manager != null:
			slash_manager.apply_remote_view(ws["slash_commands"] as Array)
		if settings_drawer != null:
			settings_drawer.mark_dirty()
	if api != null:
		api.model_name = str(snap.get("model_name", api.model_name))
		api.base_url = str(snap.get("base_url", api.base_url))
		api.provider = str(snap.get("provider", api.provider))
		api.fast_mode = bool(snap.get("fast_mode", api.fast_mode))
		api.reasoning_effort = str(snap.get("reasoning_effort", api.reasoning_effort))
		var r_ctx_lim: int = int(snap.get("context_limit", 0))
		if r_ctx_lim > 0 and api.has_method("record_model_context_limit"):
			api.record_model_context_limit(api.base_url, api.model_name, r_ctx_lim, false)
	if web_search_manager != null:
		web_search_manager.enabled = bool(snap.get("web_search", web_search_manager.enabled))
		web_search_manager.search_provider = str(snap.get("web_search_provider", web_search_manager.search_provider))
	if project_manager != null and snap.has("project_agent_mode"):
		project_manager.set_agent_mode(str(snap.get("project_agent_mode", "auto")), false)
	story.chat_tokens = int(snap.get("chat_tokens", 0))
	story.chat_context_tokens = int(snap.get("chat_context_tokens", 0))
	no_context_mode = bool(snap.get("no_context", false))
	temp_context_mode = bool(snap.get("temp_context", false))
	if snap.has("chat_log") and snap.get("chat_log", null) is Array:
		_remote_local_backup["remote_tail_offset"] = int(snap.get("tail_offset", 0))
		var r_log: Array = snap.get("chat_log", []) as Array
		var r_tot: int = int(snap.get("total_entries", r_log.size()))
		var last_ts: String = str((r_log[r_log.size() - 1] as Dictionary).get("timestamp", "")) if (not r_log.is_empty() and r_log[r_log.size() - 1] is Dictionary) else ""
		var last_len: int = str((r_log[r_log.size() - 1] as Dictionary).get("narrative", "")).length() if (not r_log.is_empty() and r_log[r_log.size() - 1] is Dictionary) else 0
		var log_sig: String = "%d|%s|%d" % [r_tot, last_ts, last_len]
		if log_sig != _remote_last_log_sig:
			var first_remote_sync: bool = (_remote_last_log_sig == "")
			_remote_last_log_sig = log_sig
			if first_remote_sync or _remote_client_follow_bottom:
				ui["_restore_scroll_from_bottom"] = 0.0
			elif ui.has("messages_scroll"):
				var r_sc: ScrollContainer = ui["messages_scroll"] as ScrollContainer
				if r_sc != null and is_instance_valid(r_sc) and r_sc.visible:
					var r_dist_b: float = maxf(0.0, NarrativeManager.get_max_scroll(r_sc) - float(r_sc.scroll_vertical))
					ui["_restore_scroll_from_bottom"] = r_dist_b
					var r_refs: Variant = ui.get("msg_card_refs", {})
					if r_refs is Dictionary and (r_refs as Dictionary).size() > 0:
						ui["_restore_tail_count"] = (r_refs as Dictionary).size()
			var r_log_copy: Array = r_log.duplicate(true)
			if not _remote_expanded_think_keys.is_empty():
				for r_it_v in r_log_copy:
					if r_it_v is Dictionary:
						var r_it_d: Dictionary = r_it_v as Dictionary
						var r_tk_key: String = str(r_it_d.get("timestamp", "")) + "|" + str(r_it_d.get("narrative", "")).substr(0, 24)
						if _remote_expanded_think_keys.has(r_tk_key):
							r_it_d["thinking_expanded"] = bool(_remote_expanded_think_keys[r_tk_key])
			story.chat_story_log = r_log_copy
			rebuild_narrative()
	var r_prj_act: bool = bool(snap.get("project_active", false))
	var r_prj_nm: String = str(snap.get("project_name", "")) if r_prj_act else ""
	var r_tree_rev: String = str(snap.get("project_tree_rev", "")) if r_prj_act else ""
	var prj_changed: bool = (r_prj_act != _remote_project_active) or (r_prj_nm != _remote_project_name)
	_remote_project_active = r_prj_act
	_remote_project_name = r_prj_nm
	if prj_changed:
		if not r_prj_act:
			_project_tree_expanded = false
			_project_tree_pinned = false
			_remote_last_tree_rev = ""
			_remote_tree_pending_items.clear()
			if _project_tree != null and is_instance_valid(_project_tree):
				_project_tree.clear()
		_update_project_banner()
	if r_prj_act and _project_tree_expanded and (r_tree_rev != _remote_last_tree_rev or (_project_tree != null and _project_tree.get_root() == null)):
		_remote_last_tree_rev = r_tree_rev
		remote_manager.client_fetch_project_tree("")
	var r_gen: bool = bool(snap.get("is_generating", false))
	if r_gen:
		var r_st: String = str(snap.get("live_status", "⏳ Сервер генерирует ответ..."))
		var r_st_short: String = str(snap.get("live_status_short", "")).strip_edges()
		var r_el: float = float(snap.get("live_elapsed_sec", 0.0))
		var r_tok: int = int(snap.get("live_tokens", 0))
		var r_th: String = str(snap.get("live_thinking", ""))
		var r_txt: String = str(snap.get("live_text", ""))
		var r_u_txt: String = str(snap.get("live_user_text", ""))
		var r_u_is_sys: bool = bool(snap.get("live_user_is_system", false))
		var r_u_sys_title: String = str(snap.get("live_user_system_title", ""))
		var r_s_dev: String = "" if r_u_is_sys else str(snap.get("live_sender_device", "")).strip_edges()
		var r_step_idx: int = int(snap.get("live_step_idx", 0))
		if not is_generating:
			set_ui_locked(true)
		var user_just_sent_here: bool = (not r_u_is_sys) and (_remote_optimistic_user_text != "" and (r_u_txt == _remote_optimistic_user_text or r_u_txt == ""))
		if user_just_sent_here:
			_remote_client_follow_bottom = true
		var step_changed_r: bool = (_remote_last_live_step_idx >= 0 and r_step_idx != _remote_last_live_step_idx)
		var need_new_live_card: bool = (not ui.has("live_stream_body")) or step_changed_r or (r_u_txt != "" and r_u_txt != _remote_last_live_user_text)
		if need_new_live_card:
			_remote_last_live_step_idx = r_step_idx
			var eff_u_txt: String = r_u_txt if (step_changed_r or r_u_is_sys) else (r_u_txt if r_u_txt != "" else _remote_optimistic_user_text)
			_remote_last_live_user_text = eff_u_txt
			if r_u_txt != "" and r_u_txt == _remote_optimistic_user_text:
				_remote_optimistic_user_text = ""
			_remote_last_live_text = ""
			_remote_last_live_status = ""
			_remote_last_live_thinking = ""
			_remote_last_live_traces_sig = ""
			if not _remote_client_follow_bottom and not user_just_sent_here:
				ui["_keep_scroll_for_next_live_card"] = true
			else:
				ui.erase("_keep_scroll_for_next_live_card")
			clear_live_stream()
			if ui.has("live_thinking_box") and is_instance_valid(ui["live_thinking_box"]):
				var th_clr: Node = ui["live_thinking_box"]
				if th_clr.has_method("clear"):
					th_clr.call("clear")
				th_clr.set("visible", false)
			if ui.has("live_thinking_toggle_btn") and is_instance_valid(ui["live_thinking_toggle_btn"]):
				ui["live_thinking_toggle_btn"].visible = false
			begin_live_stream(eff_u_txt, r_st, "chat", [], r_s_dev, r_u_sys_title, r_u_is_sys)
		if ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
			(ui["_live_stream_state"] as Dictionary)["auto_scroll"] = _remote_client_follow_bottom
		if r_st != _remote_last_live_status:
			set_live_stream_status(r_st)
		if ui.has("live_status_label") and ui["live_status_label"] is Label and is_instance_valid(ui["live_status_label"]):
			var disp_s: String = r_st_short if r_st_short != "" else r_st
			var next_lbl_s: String = ("%s (⏱️ %.1fs | 🔢 %d tok)" % [disp_s, r_el, r_tok]) if (r_el > 0.0 or r_tok > 0) else disp_s
			if (ui["live_status_label"] as Label).text != next_lbl_s:
				(ui["live_status_label"] as Label).text = next_lbl_s
				_set_live_status_color(true)
		if r_th != "":
			if ui.has("live_thinking_toggle_btn") and is_instance_valid(ui["live_thinking_toggle_btn"]):
				ui["live_thinking_toggle_btn"].visible = true
			if r_th != _remote_last_live_thinking and ui.has("live_thinking_box") and is_instance_valid(ui["live_thinking_box"]):
				_remote_last_live_thinking = r_th
				var th_b: Node = ui["live_thinking_box"]
				if th_b.has_method("set_text"):
					th_b.call("set_text", r_th)
				elif "text" in th_b:
					th_b.set("text", r_th)
		if r_txt != _remote_last_live_text or r_st != _remote_last_live_status:
			var prev_clean_len: int = _live_stream_clean_text.length()
			_remote_last_live_text = r_txt
			_remote_last_live_status = r_st
			_live_stream_text = r_txt
			_live_stream_clean_text = r_txt
			_live_stream_status = r_st
			if r_txt == "":
				_live_stream_shown_len = 0
				_live_stream_reveal_accum = 0.0
				_live_stream_dirty = false
				if prev_clean_len > 0:
					NarrativeManager.reset_live_stream_body_for_next_step(ui, r_st, layout.current_font_size)
				else:
					NarrativeManager.update_live_stream_card(ui, "", r_st, layout.current_font_size, Callable(self, "_on_live_code_copied"), true)
			else:
				if _live_stream_clean_text.length() < prev_clean_len:
					_live_stream_shown_len = _live_stream_clean_text.length()
					_live_stream_reveal_accum = 0.0
				elif _live_stream_shown_len == 0:
					if _live_stream_clean_text.length() > 600 and prev_clean_len == 0:
						_live_stream_shown_len = maxi(0, _live_stream_clean_text.length() - 120)
					else:
						_live_stream_shown_len = mini(4, _live_stream_clean_text.length())
					_live_stream_reveal_accum = 0.0
				_live_stream_dirty = true
		var r_tr_v: Variant = snap.get("live_traces", [])
		if r_tr_v is Array:
			var r_tr_arr: Array = r_tr_v as Array
			var tr_sig: String = _compute_traces_sig(r_tr_arr)
			if tr_sig != _remote_last_live_traces_sig:
				_remote_last_live_traces_sig = tr_sig
				update_live_stream_traces(r_tr_arr)
	else:
		var wait_opt: bool = false
		if _remote_optimistic_user_text != "":
			if story != null and not story.chat_story_log.is_empty():
				var last_rv: Variant = story.chat_story_log[story.chat_story_log.size() - 1]
				if last_rv is Dictionary and str((last_rv as Dictionary).get("action", "")).strip_edges() == _remote_optimistic_user_text.strip_edges():
					_remote_optimistic_user_text = ""
			if _remote_optimistic_user_text != "":
				wait_opt = true
		if not wait_opt:
			if ui.has("live_stream_body"):
				clear_live_stream()
			_remote_last_live_text = ""
			_remote_last_live_status = ""
			_remote_last_live_thinking = ""
			_remote_last_live_traces_sig = ""
			_remote_last_live_user_text = ""
			_remote_last_live_step_idx = -1
		if is_generating:
			set_ui_locked(false)
	var rq_v: Variant = snap.get("queue", [])
	var rq_arr: Array = rq_v as Array if rq_v is Array else []
	var rq_parts: Array[String] = []
	for rqi_v in rq_arr:
		if rqi_v is Dictionary:
			var rqd: Dictionary = rqi_v as Dictionary
			rq_parts.append(str(rqd.get("id", "")) + ":" + str(rqd.get("sender_device", "")) + ":" + str(str(rqd.get("text", "")).length()))
	var rq_sig: String = "|".join(rq_parts)
	if rq_sig != _remote_last_queue_sig:
		_remote_last_queue_sig = rq_sig
		_remote_queue_items = rq_arr.duplicate(true)
		_refresh_queue_placeholders_ui()
	var pa_v: Variant = snap.get("pending_approval", {})
	var pa: Dictionary = pa_v as Dictionary if pa_v is Dictionary else {}
	if not pa.is_empty():
		var pa_sig: String = str(pa.get("title", "")) + "|" + str(pa.get("details", "")).substr(0, 64)
		if pa_sig != _remote_last_approval_sig:
			_remote_last_approval_sig = pa_sig
			show_agent_approval_prompt(pa, Callable())
	elif _remote_last_approval_sig != "":
		_remote_last_approval_sig = ""
		hide_agent_approval_prompt()
	if _remote_client_banner_lbl != null:
		var r_mdl: String = str(snap.get("model_name", ""))
		var r_prj: String = str(snap.get("project_name", "")) if bool(snap.get("project_active", false)) else ""
		_remote_client_banner_lbl.text = "🌐 %s%s%s" % [
			remote_manager.client_device_name,
			(" · " + r_mdl) if r_mdl != "" else "",
			(" · 📁 " + r_prj) if r_prj != "" else ""
		]
	var sb_sig: String = "%s|%d|%d|%d|%d|%d|%d|%s|%s" % [
		str(snap.get("model_name", "")),
		story.chat_tokens,
		story.chat_context_tokens,
		1 if (api != null and api.fast_mode) else 0,
		1 if no_context_mode else 0,
		1 if temp_context_mode else 0,
		1 if (web_search_manager != null and web_search_manager.enabled) else 0,
		project_manager.agent_mode if project_manager != null else "auto",
		str(snap.get("project_name", "")) if r_prj_act else ""
	]
	if sb_sig != _remote_last_smartbar_sig:
		_remote_last_smartbar_sig = sb_sig
		update_smartbar_ui()

func _setup_project_banner() -> void:
	if not ui.has("left_vbox") or _project_banner != null:
		return
	var left_vbox: VBoxContainer = ui["left_vbox"] as VBoxContainer
	if left_vbox == null:
		return
	_project_banner = PanelContainer.new()
	ui["project_banner"] = _project_banner
	_project_banner.visible = false
	_project_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_project_banner.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_project_banner.resized.connect(func(): call_deferred("_sync_feed_spacers"))

	_project_banner_blur = ColorRect.new()
	_project_banner_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_project_banner_blur.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_project_banner_blur.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_project_banner.add_child(_project_banner_blur)

	_project_banner_chrome = PanelContainer.new()
	_project_banner_chrome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_project_banner_chrome.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_project_banner.add_child(_project_banner_chrome)

	var outer_vb: VBoxContainer = VBoxContainer.new()
	outer_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vb.add_theme_constant_override("separation", 6)
	_project_banner_chrome.add_child(outer_vb)

	var flow: HFlowContainer = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	outer_vb.add_child(flow)

	var left_row: HBoxContainer = HBoxContainer.new()
	left_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_row.custom_minimum_size = Vector2(200, 0)
	left_row.add_theme_constant_override("separation", 5)
	left_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	flow.add_child(left_row)

	_project_banner_icon = TextureRect.new()
	_project_banner_icon.custom_minimum_size = Vector2(16, 16)
	_project_banner_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_project_banner_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left_row.add_child(_project_banner_icon)

	_project_banner_title_btn = Button.new()
	_project_banner_title_btn.flat = true
	_project_banner_title_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_project_banner_title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_project_banner_title_btn.clip_text = true
	_project_banner_title_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_project_banner_title_btn.focus_mode = Control.FOCUS_NONE
	_project_banner_title_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_project_banner_title_btn.pressed.connect(_on_toggle_project_file_tree)
	left_row.add_child(_project_banner_title_btn)

	_project_banner_badge = Label.new()
	_project_banner_badge.visible = false
	left_row.add_child(_project_banner_badge)

	var btns: HFlowContainer = HFlowContainer.new()
	btns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.alignment = FlowContainer.ALIGNMENT_END
	btns.add_theme_constant_override("h_separation", 4)
	btns.add_theme_constant_override("v_separation", 4)
	flow.add_child(btns)

	_project_banner_demo_btn = Button.new()
	_project_banner_demo_btn.text = "🌐 Демо"
	_project_banner_demo_btn.tooltip_text = "Открыть интерактивный HTML-макет (.mwai_preview/index.html) в браузере"
	_project_banner_demo_btn.focus_mode = Control.FOCUS_NONE
	_project_banner_demo_btn.custom_minimum_size = Vector2(0, 24)
	_project_banner_demo_btn.visible = false
	_project_banner_demo_btn.pressed.connect(_on_project_demo_btn_pressed)
	btns.add_child(_project_banner_demo_btn)

	_project_banner_agents_btn = Button.new()
	_project_banner_agents_btn.text = "⇄ AGENTS"
	_project_banner_agents_btn.tooltip_text = "Слить AGENTS.md проекта со стандартным шаблоном через ИИ (не теряя правила проекта)"
	_project_banner_agents_btn.focus_mode = Control.FOCUS_NONE
	_project_banner_agents_btn.custom_minimum_size = Vector2(0, 24)
	_project_banner_agents_btn.pressed.connect(func(): _handle_project_agents_slash_command("merge"))
	btns.add_child(_project_banner_agents_btn)

	_project_banner_switch_btn = Button.new()
	_project_banner_switch_btn.text = "Папка"
	_project_banner_switch_btn.tooltip_text = "Выбрать или сменить папку проекта"
	_project_banner_switch_btn.focus_mode = Control.FOCUS_NONE
	_project_banner_switch_btn.custom_minimum_size = Vector2(0, 24)
	_project_banner_switch_btn.pressed.connect(_on_open_project_picker_pressed)
	btns.add_child(_project_banner_switch_btn)

	_project_banner_exit_btn = Button.new()
	_project_banner_exit_btn.text = "Выйти"
	_project_banner_exit_btn.tooltip_text = "Выйти из режима проекта в обычный чат"
	_project_banner_exit_btn.focus_mode = Control.FOCUS_NONE
	_project_banner_exit_btn.custom_minimum_size = Vector2(0, 24)
	_project_banner_exit_btn.pressed.connect(_exit_project_mode)
	btns.add_child(_project_banner_exit_btn)

	# Раскрываемое дерево файлов и папок проекта
	_project_tree_wrap = PanelContainer.new()
	_project_tree_wrap.visible = false
	_project_tree_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vb.add_child(_project_tree_wrap)

	var tree_vb: VBoxContainer = VBoxContainer.new()
	tree_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_vb.add_theme_constant_override("separation", 4)
	_project_tree_wrap.add_child(tree_vb)

	var tree_bar: HBoxContainer = HBoxContainer.new()
	tree_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_bar.add_theme_constant_override("separation", 6)
	tree_vb.add_child(tree_bar)

	var tree_hint: Label = Label.new()
	tree_hint.text = "Дерево файлов (двойной клик — открыть, ПКМ — меню)"
	tree_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_hint.clip_text = true
	tree_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tree_hint.name = "TreeHintLbl"
	tree_bar.add_child(tree_hint)

	var tree_open_root_btn: Button = Button.new()
	tree_open_root_btn.text = "🗂 Открыть папку"
	tree_open_root_btn.focus_mode = Control.FOCUS_NONE
	tree_open_root_btn.custom_minimum_size = Vector2(0, 24)
	tree_open_root_btn.name = "TreeOpenRootBtn"
	tree_open_root_btn.pressed.connect(func():
		if project_manager != null and project_manager.active_project_dir != "":
			OS.shell_open(project_manager.active_project_dir)
	)
	tree_bar.add_child(tree_open_root_btn)

	var tree_ref_btn: Button = Button.new()
	tree_ref_btn.text = "🔄 Обновить"
	tree_ref_btn.focus_mode = Control.FOCUS_NONE
	tree_ref_btn.custom_minimum_size = Vector2(0, 24)
	tree_ref_btn.name = "TreeRefBtn"
	tree_ref_btn.pressed.connect(_rebuild_project_file_tree)
	tree_bar.add_child(tree_ref_btn)

	_project_tree_pin_btn = Button.new()
	_project_tree_pin_btn.text = "📌 Закрепить"
	_project_tree_pin_btn.tooltip_text = "Закрепить дерево открытым и сузить ленту чата над ним (доступно при достаточной высоте экрана)"
	_project_tree_pin_btn.focus_mode = Control.FOCUS_NONE
	_project_tree_pin_btn.custom_minimum_size = Vector2(0, 24)
	_project_tree_pin_btn.name = "TreePinBtn"
	_project_tree_pin_btn.pressed.connect(_on_toggle_project_tree_pin)
	tree_bar.add_child(_project_tree_pin_btn)

	_project_tree = Tree.new()
	_project_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_project_tree.custom_minimum_size = Vector2(0, 210)
	_project_tree.hide_root = true
	_project_tree.select_mode = Tree.SELECT_SINGLE
	_project_tree.allow_rmb_select = true
	_project_tree.item_collapsed.connect(_on_project_tree_item_collapsed)
	_project_tree.item_activated.connect(_on_project_tree_item_activated)
	_project_tree.item_mouse_selected.connect(_on_project_tree_item_mouse_selected)
	_project_tree.empty_clicked.connect(_on_project_tree_empty_clicked)
	tree_vb.add_child(_project_tree)

	_project_tree_menu = PopupMenu.new()
	_project_tree_menu.id_pressed.connect(_on_project_tree_menu_id_pressed)
	add_child(_project_tree_menu)

	var insert_idx: int = left_vbox.get_child_count()
	if ui.has("bottom_dock_panel") and ui["bottom_dock_panel"].get_parent() == left_vbox:
		insert_idx = ui["bottom_dock_panel"].get_index()
	elif ui.has("input_container") and ui["input_container"].get_parent() == left_vbox:
		insert_idx = ui["input_container"].get_index()
	left_vbox.add_child(_project_banner)
	left_vbox.move_child(_project_banner, insert_idx)
	_style_project_banner()

func _can_pin_project_tree() -> bool:
	var avail_h: float = get_viewport_rect().size.y
	if ui.has("left_stage") and ui["left_stage"] is Control and is_instance_valid(ui["left_stage"]):
		var ls_h: float = (ui["left_stage"] as Control).size.y
		if ls_h > 120.0:
			avail_h = ls_h
	var is_mob_port: bool = layout != null and layout.is_mobile_view and get_viewport_rect().size.x < get_viewport_rect().size.y
	return (avail_h >= 620.0) and not is_mob_port

func _count_visible_tree_rows(item: TreeItem, depth: int = 0) -> int:
	if item == null or not is_instance_valid(item) or depth > 32:
		return 0
	var total: int = 0
	var ch: TreeItem = item.get_first_child()
	while ch != null and is_instance_valid(ch):
		total += 1
		if not ch.collapsed:
			total += _count_visible_tree_rows(ch, depth + 1)
		ch = ch.get_next()
	return total

func _get_last_visible_tree_item(item: TreeItem, depth: int = 0) -> TreeItem:
	if item == null or not is_instance_valid(item) or depth > 32:
		return null
	var last_found: TreeItem = null
	var ch: TreeItem = item.get_first_child()
	while ch != null and is_instance_valid(ch):
		last_found = ch
		if not ch.collapsed:
			var nested: TreeItem = _get_last_visible_tree_item(ch, depth + 1)
			if nested != null:
				last_found = nested
		ch = ch.get_next()
	return last_found

func _update_project_tree_adaptive_height(allow_deferred_refit: bool = true) -> void:
	if _project_tree == null or not is_instance_valid(_project_tree):
		return
	var fs: int = _project_tree.get_theme_font_size("font_size")
	if fs <= 0:
		fs = maxi(11, ThemeManager.last_font_size - 3)
	var avail_h: float = get_viewport_rect().size.y
	if ui.has("left_stage") and ui["left_stage"] is Control and is_instance_valid(ui["left_stage"]):
		var ls_h: float = (ui["left_stage"] as Control).size.y
		if ls_h > 120.0:
			avail_h = ls_h
	var max_ratio: float = 0.36 if _project_tree_pinned else 0.34
	var max_h: float = clampf(floorf(avail_h * max_ratio), 140.0, 420.0)
	var root_it: TreeItem = _project_tree.get_root()
	var row_cnt: int = _count_visible_tree_rows(root_it) if root_it != null else 4
	var fnt: Font = _project_tree.get_theme_font("font")
	var fnt_h: float = ceilf(fnt.get_height(fs)) if fnt != null else ceilf(float(fs) * 1.45)
	var v_sep: float = float(maxi(0, _project_tree.get_theme_constant("v_separation")))
	var in_top: float = float(maxi(0, _project_tree.get_theme_constant("inner_item_margin_top")))
	var in_bot: float = float(maxi(0, _project_tree.get_theme_constant("inner_item_margin_bottom")))
	var sel_sb: StyleBox = _project_tree.get_theme_stylebox("selected")
	var item_pad_v: float = (sel_sb.get_margin(SIDE_TOP) + sel_sb.get_margin(SIDE_BOTTOM)) if sel_sb != null else 4.0
	var panel_sb: StyleBox = _project_tree.get_theme_stylebox("panel")
	var panel_pad_v: float = (panel_sb.get_margin(SIDE_TOP) + panel_sb.get_margin(SIDE_BOTTOM)) if panel_sb != null else 10.0
	var row_h: float = maxf(28.0, fnt_h + v_sep + in_top + in_bot + item_pad_v + 2.0)
	var est_h: float = ceilf(float(maxi(2, row_cnt)) * row_h + panel_pad_v + 10.0)
	var target_h: float = est_h
	var last_it: TreeItem = _get_last_visible_tree_item(root_it) if root_it != null else null
	if last_it != null and is_instance_valid(last_it):
		var last_rect: Rect2 = _project_tree.get_item_area_rect(last_it)
		if last_rect.size.y > 4.0:
			var exact_bottom: float = last_rect.position.y + _project_tree.get_scroll().y + last_rect.size.y
			if exact_bottom > 4.0:
				var exact_h: float = ceilf(exact_bottom + panel_pad_v + v_sep + 10.0)
				target_h = exact_h if not allow_deferred_refit else maxf(est_h, exact_h)
	var desired_h: float = clampf(target_h, 76.0, max_h)
	if absf(_project_tree.custom_minimum_size.y - desired_h) > 1.0:
		_project_tree.custom_minimum_size = Vector2(0.0, desired_h)
	if _project_tree_pin_btn != null and is_instance_valid(_project_tree_pin_btn):
		var can_pin: bool = _can_pin_project_tree()
		_project_tree_pin_btn.visible = can_pin
		if not can_pin and _project_tree_pinned:
			_project_tree_pinned = false
	if allow_deferred_refit and _project_tree.visible:
		call_deferred("_update_project_tree_adaptive_height", false)
	_suppress_next_spacer_snap = true
	call_deferred("_sync_feed_spacers")
	call_deferred("_sync_feed_vscrollbar_values")

func _on_toggle_project_tree_pin() -> void:
	if not _can_pin_project_tree():
		_project_tree_pinned = false
		show_toast("Недостаточно высоты экрана для закрепления дерева")
		return
	_suppress_next_spacer_snap = true
	_project_tree_pinned = not _project_tree_pinned
	_style_project_banner()
	_update_project_tree_adaptive_height()
	_sync_feed_spacers()
	call_deferred("_sync_feed_spacers")
	call_deferred("_sync_feed_vscrollbar_values")
	show_toast("📌 Дерево проекта закреплено" if _project_tree_pinned else "📌 Дерево проекта откреплено")

func _setup_approval_banner() -> void:
	if not ui.has("left_vbox") or _approval_banner != null:
		return
	var left_vbox: VBoxContainer = ui["left_vbox"] as VBoxContainer
	if left_vbox == null:
		return
	_approval_banner = PanelContainer.new()
	ui["approval_banner"] = _approval_banner
	_approval_banner.visible = false
	_approval_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	_approval_banner.add_child(vb)

	_approval_title_lbl = Label.new()
	_approval_title_lbl.text = "🔒 Требуется подтверждение действия"
	_approval_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_approval_title_lbl)

	_approval_details_lbl = Label.new()
	_approval_details_lbl.text = ""
	_approval_details_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_approval_details_lbl)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_theme_constant_override("separation", 8)
	vb.add_child(btn_row)

	_approval_allow_btn = Button.new()
	_approval_allow_btn.text = "✅ Разрешить и выполнить"
	_approval_allow_btn.focus_mode = Control.FOCUS_NONE
	_approval_allow_btn.custom_minimum_size = Vector2(0, 32)
	_approval_allow_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_approval_allow_btn.pressed.connect(func(): _finish_agent_approval_prompt(true))
	btn_row.add_child(_approval_allow_btn)

	_approval_decline_btn = Button.new()
	_approval_decline_btn.text = "❌ Отклонить (подготовить скрипт)"
	_approval_decline_btn.focus_mode = Control.FOCUS_NONE
	_approval_decline_btn.custom_minimum_size = Vector2(0, 32)
	_approval_decline_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_approval_decline_btn.pressed.connect(func(): _finish_agent_approval_prompt(false))
	btn_row.add_child(_approval_decline_btn)

	var insert_idx: int = left_vbox.get_child_count()
	if _project_banner != null and _project_banner.get_parent() == left_vbox:
		insert_idx = _project_banner.get_index()
	elif ui.has("bottom_dock_panel") and ui["bottom_dock_panel"].get_parent() == left_vbox:
		insert_idx = ui["bottom_dock_panel"].get_index()
	left_vbox.add_child(_approval_banner)
	left_vbox.move_child(_approval_banner, insert_idx)
	_style_approval_banner()

func _style_approval_banner() -> void:
	if _approval_banner == null or not is_instance_valid(_approval_banner):
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var is_danger: bool = (_approval_severity == "danger")
	var warn_c: Color = (Color("#f87171") if dark else Color("#dc2626")) if is_danger else (Color("#f59e0b") if dark else Color("#d97706"))
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if is_danger:
		sb.bg_color = Color(0.22, 0.07, 0.08, 0.97) if dark else Color(1.0, 0.94, 0.94, 0.98)
	else:
		sb.bg_color = Color(0.18, 0.14, 0.06, 0.96) if dark else Color(1.0, 0.98, 0.92, 0.98)
	sb.border_color = Color(warn_c.r, warn_c.g, warn_c.b, 0.85 if is_danger else 0.72)
	sb.set_border_width_all(2 if is_danger else 1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	_approval_banner.add_theme_stylebox_override("panel", sb)
	var fs: int = maxi(12, int(layout.current_font_size) - 2) if layout != null else 13
	if _approval_title_lbl != null:
		_approval_title_lbl.add_theme_font_size_override("font_size", fs + 1)
		_approval_title_lbl.add_theme_color_override("font_color", warn_c)
	if _approval_details_lbl != null:
		_approval_details_lbl.add_theme_font_size_override("font_size", fs)
		_approval_details_lbl.add_theme_color_override("font_color", pal["text"])
	if _approval_allow_btn != null:
		var ok_c: Color = (Color("#d97706") if dark else Color("#b45309")) if is_danger else (Color("#16a34a") if dark else Color("#15803d"))
		var ab_sb: StyleBoxFlat = StyleBoxFlat.new()
		ab_sb.bg_color = ok_c
		ab_sb.set_corner_radius_all(8)
		ab_sb.content_margin_left = 12
		ab_sb.content_margin_right = 12
		ab_sb.content_margin_top = 4
		ab_sb.content_margin_bottom = 4
		_approval_allow_btn.add_theme_stylebox_override("normal", ab_sb)
		var ab_hv: StyleBoxFlat = ab_sb.duplicate() as StyleBoxFlat
		ab_hv.bg_color = ok_c.lightened(0.12)
		_approval_allow_btn.add_theme_stylebox_override("hover", ab_hv)
		_approval_allow_btn.add_theme_stylebox_override("pressed", ab_hv)
		_approval_allow_btn.add_theme_color_override("font_color", Color.WHITE)
		_approval_allow_btn.add_theme_font_size_override("font_size", fs)
	if _approval_decline_btn != null:
		var db_sb: StyleBoxFlat = StyleBoxFlat.new()
		db_sb.bg_color = pal["bg_subtle"] if dark else Color("#FFFFFF")
		db_sb.border_color = pal["border"]
		db_sb.set_border_width_all(1)
		db_sb.set_corner_radius_all(8)
		db_sb.content_margin_left = 12
		db_sb.content_margin_right = 12
		db_sb.content_margin_top = 4
		db_sb.content_margin_bottom = 4
		_approval_decline_btn.add_theme_stylebox_override("normal", db_sb)
		var db_hv: StyleBoxFlat = db_sb.duplicate() as StyleBoxFlat
		db_hv.bg_color = pal["bg_hover"]
		db_hv.border_color = pal["accent"]
		_approval_decline_btn.add_theme_stylebox_override("hover", db_hv)
		_approval_decline_btn.add_theme_stylebox_override("pressed", db_hv)
		_approval_decline_btn.add_theme_color_override("font_color", pal["text"])
		_approval_decline_btn.add_theme_color_override("font_hover_color", pal["text"])
		_approval_decline_btn.add_theme_color_override("font_pressed_color", pal["text"])
		_approval_decline_btn.add_theme_font_size_override("font_size", fs)

func show_agent_approval_prompt(info: Dictionary, cb: Callable) -> void:
	if _approval_banner == null:
		_setup_approval_banner()
	if _approval_banner == null:
		if cb.is_valid():
			cb.call(false)
		return
	_approval_callback = cb
	_approval_severity = str(info.get("severity", "warn"))
	_approval_active_info = info.duplicate(true)
	var title_s: String = str(info.get("title", "🔒 Требуется подтверждение действия"))
	var det_s: String = str(info.get("details", ""))
	var allow_s: String = str(info.get("allow_label", "✅ Разрешить и выполнить"))
	var decline_s: String = str(info.get("decline_label", "❌ Отклонить (подготовить скрипт)"))
	if _approval_title_lbl != null:
		_approval_title_lbl.text = title_s
	if _approval_details_lbl != null:
		_approval_details_lbl.text = det_s
	if _approval_allow_btn != null:
		_approval_allow_btn.text = allow_s
	if _approval_decline_btn != null:
		_approval_decline_btn.text = decline_s
	_style_approval_banner()
	_approval_banner.visible = true
	_notify_ai_event(SoundManager.SOUND_CHAT_REPLY, title_s)

func hide_agent_approval_prompt() -> void:
	_approval_callback = Callable()
	_approval_severity = "warn"
	_approval_active_info.clear()
	if _approval_banner != null and is_instance_valid(_approval_banner):
		_approval_banner.visible = false

func _finish_agent_approval_prompt(approved: bool) -> void:
	var cb: Callable = _approval_callback
	_approval_callback = Callable()
	_approval_severity = "warn"
	_approval_active_info.clear()
	if _approval_banner != null and is_instance_valid(_approval_banner):
		_approval_banner.visible = false
	if remote_manager != null and remote_manager.client_active and not cb.is_valid():
		remote_manager.client_send_action("approval_response", {"approved": approved})
		_remote_last_approval_sig = ""
		return
	if cb.is_valid():
		cb.call(approved)

func _style_project_banner() -> void:
	if _project_banner == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var green_c: Color = Color("#22c55e") if dark else Color("#15803d")
	var bd_c: Color = Color(green_c.r, green_c.g, green_c.b, 0.56 if dark else 0.48)
	# Маска со скруглёнными углами для backdrop blur
	var mask_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(1, 1, 1, 1), Color(0, 0, 0, 0), 0, 10, 0, 0)
	_project_banner.add_theme_stylebox_override("panel", mask_sb)
	if _project_banner_blur != null:
		var blur_tint: Color = Color(0.06, 0.14, 0.10, 0.80) if dark else Color(0.88, 0.96, 0.91, 0.86)
		_project_banner_blur.material = CommonStyle.create_progressive_blur_fade_material(blur_tint, 14.0, false, true)
	if _project_banner_chrome != null:
		var chrome_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(green_c.r, green_c.g, green_c.b, 0.08 if dark else 0.07), bd_c, 1, 10, 10, 6)
		_project_banner_chrome.add_theme_stylebox_override("panel", chrome_sb)
	var fs: int = maxi(11, ThemeManager.last_font_size - 3)
	if _project_banner_icon != null:
		_project_banner_icon.texture = IconManager.get_icon("folder_code", 17, green_c)
	if _project_banner_title_btn != null:
		_project_banner_title_btn.add_theme_font_size_override("font_size", fs)
		_project_banner_title_btn.add_theme_color_override("font_color", pal["text"])
		_project_banner_title_btn.add_theme_color_override("font_hover_color", pal["accent"])
		_project_banner_title_btn.add_theme_color_override("font_pressed_color", pal["accent"])
	if _project_banner_badge != null:
		_project_banner_badge.add_theme_font_size_override("font_size", maxi(10, fs - 1))
		_project_banner_badge.add_theme_color_override("font_color", green_c)
	var demo_srv_live: bool = preview_server != null and preview_server.is_running() and project_manager != null and preview_server.get_project_dir() == project_manager.active_project_dir
	for b in [_project_banner_demo_btn, _project_banner_agents_btn, _project_banner_switch_btn, _project_banner_exit_btn]:
		if b != null:
			b.add_theme_font_size_override("font_size", maxi(10, fs - 2))
			CommonStyle.apply_accent_button_style(b, (b == _project_banner_demo_btn and demo_srv_live), 6, 6, 2)
	if _project_banner_switch_btn != null:
		IconManager.apply_button_icon(_project_banner_switch_btn, "folder_open", 14, pal["text"])
	if _project_tree_wrap != null:
		var wrap_bg: Color = Color(pal["bg_panel"].r, pal["bg_panel"].g, pal["bg_panel"].b, 0.90 if dark else 0.92)
		_project_tree_wrap.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(wrap_bg, pal["border"], 1, 8, 8, 6))
		var hint_n: Node = _project_tree_wrap.find_child("TreeHintLbl", true, false)
		if hint_n is Label:
			(hint_n as Label).add_theme_font_size_override("font_size", maxi(10, fs - 1))
			(hint_n as Label).add_theme_color_override("font_color", pal["text_muted"])
		for bname in ["TreeOpenRootBtn", "TreeRefBtn"]:
			var bn: Node = _project_tree_wrap.find_child(bname, true, false)
			if bn is Button:
				(bn as Button).add_theme_font_size_override("font_size", maxi(10, fs - 1))
				CommonStyle.apply_accent_button_style(bn as Button, false, 6, 8, 2)
	if _project_tree_pin_btn != null:
		_project_tree_pin_btn.visible = _can_pin_project_tree()
		_project_tree_pin_btn.text = "📌 Закреплено" if _project_tree_pinned else "📌 Закрепить"
		_project_tree_pin_btn.add_theme_font_size_override("font_size", maxi(10, fs - 1))
		CommonStyle.apply_accent_button_style(_project_tree_pin_btn, _project_tree_pinned, 6, 8, 2)
	if _project_tree != null:
		var acc: Color = pal["accent"]
		var txt_c: Color = pal["text"]
		var mut_c: Color = pal["text_muted"]
		var tree_bg: Color = Color(pal["bg_canvas"].r, pal["bg_canvas"].g, pal["bg_canvas"].b, 0.94)
		var hov_bg: Color = Color(acc.r, acc.g, acc.b, 0.22 if dark else 0.14)
		var sel_bg: Color = Color(acc.r, acc.g, acc.b, 0.34 if dark else 0.22)
		_project_tree.add_theme_font_size_override("font_size", maxi(11, fs))
		_project_tree.add_theme_color_override("font_color", txt_c)
		_project_tree.add_theme_color_override("font_hovered_color", txt_c)
		_project_tree.add_theme_color_override("font_hovered_dimmed_color", txt_c)
		_project_tree.add_theme_color_override("font_selected_color", txt_c)
		_project_tree.add_theme_color_override("font_hovered_selected_color", txt_c)
		_project_tree.add_theme_color_override("font_disabled_color", mut_c)
		_project_tree.add_theme_color_override("guide_color", Color(pal["border"].r, pal["border"].g, pal["border"].b, 0.45))
		_project_tree.add_theme_color_override("relationship_line_color", Color(pal["border"].r, pal["border"].g, pal["border"].b, 0.55))
		_project_tree.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(tree_bg, pal["border"], 1, 6, 4, 4))
		_project_tree.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_project_tree.add_theme_stylebox_override("hovered", CommonStyle.make_flat_stylebox(hov_bg, Color(acc.r, acc.g, acc.b, 0.35), 1, 5, 4, 2))
		_project_tree.add_theme_stylebox_override("hovered_dimmed", CommonStyle.make_flat_stylebox(hov_bg, Color(0, 0, 0, 0), 0, 5, 4, 2))
		_project_tree.add_theme_stylebox_override("selected", CommonStyle.make_flat_stylebox(sel_bg, Color(acc.r, acc.g, acc.b, 0.55), 1, 5, 4, 2))
		_project_tree.add_theme_stylebox_override("selected_focus", CommonStyle.make_flat_stylebox(sel_bg, acc, 1, 5, 4, 2))

func _on_toggle_project_file_tree() -> void:
	_suppress_next_spacer_snap = true
	_project_tree_expanded = not _project_tree_expanded
	if not _project_tree_expanded:
		_project_tree_pinned = false
		if _project_tree != null and is_instance_valid(_project_tree) and _project_tree.has_focus():
			_project_tree.release_focus()
	if _project_tree_wrap != null:
		_project_tree_wrap.visible = _project_tree_expanded
	if _project_tree_expanded:
		_rebuild_project_file_tree()
	_update_project_banner()
	_update_project_tree_adaptive_height()
	_sync_feed_spacers()
	call_deferred("_sync_feed_spacers")
	call_deferred("_sync_feed_vscrollbar_values")

func _refresh_project_tree_if_open() -> void:
	if preview_server != null and preview_server.is_running():
		preview_server.bump_version()
	if project_manager != null and project_manager.is_active:
		project_manager.refresh_agents_docs_index()
		_refresh_project_agents_banner_state()
	if _project_tree_expanded and _project_tree != null:
		_rebuild_project_file_tree()

func _refresh_project_agents_banner_state() -> void:
	if project_manager == null or not project_manager.is_active:
		return
	if _project_banner_badge != null:
		var docs_n: int = project_manager.loaded_agents_files.size()
		if docs_n == 1:
			_project_banner_badge.text = "· 📄 AGENTS"
			_project_banner_badge.tooltip_text = "Загруженная инструкция проекта: " + str(project_manager.loaded_agents_files[0])
			_project_banner_badge.visible = true
		elif docs_n > 1:
			_project_banner_badge.text = "· 📄 AGENTS +%d" % (docs_n - 1)
			_project_banner_badge.tooltip_text = "Загруженные инструкции (%d шт.): %s" % [docs_n, ", ".join(project_manager.loaded_agents_files)]
			_project_banner_badge.visible = true
		else:
			_project_banner_badge.visible = false
	if _project_banner_demo_btn != null:
		var has_demo: bool = project_manager.has_html_preview()
		var demo_mode_on: bool = project_manager.html_preview_mode
		_project_banner_demo_btn.visible = has_demo or demo_mode_on
		if has_demo:
			var srv_live: bool = preview_server != null and preview_server.is_running() and preview_server.get_project_dir() == project_manager.active_project_dir
			_project_banner_demo_btn.text = "🌐 Демо ●" if srv_live else "🌐 Демо"
			_project_banner_demo_btn.tooltip_text = ("Открыть живое HTML-демо в браузере (" + preview_server.get_url() + ", автообновление активно)") if srv_live else "Запустить локальный сервер (.mwai_preview/index.html) и открыть интерактивное демо в браузере"
			CommonStyle.apply_accent_button_style(_project_banner_demo_btn, srv_live, 6, 6, 2)
		elif demo_mode_on:
			_project_banner_demo_btn.text = "🌐 +Демо"
			_project_banner_demo_btn.tooltip_text = "Попросить ИИ создать интерактивный HTML-макет текущего проекта в .mwai_preview/index.html (в .gitignore)"
			CommonStyle.apply_accent_button_style(_project_banner_demo_btn, false, 6, 6, 2)
	if _project_banner_agents_btn != null:
		var upd_info: Dictionary = project_manager.needs_agents_md_update() if project_manager.has_method("needs_agents_md_update") else {"needs": false, "reason": ""}
		var needs_upd: bool = bool(upd_info.get("needs", false))
		_project_banner_agents_btn.visible = needs_upd
		if needs_upd:
			_project_banner_agents_btn.text = "⇄ AGENTS"
			_project_banner_agents_btn.tooltip_text = str(upd_info.get("reason", "Объединить AGENTS.md с актуальным шаблоном через ИИ"))

func _on_html_preview_mode_changed(enabled: bool) -> void:
	_refresh_project_agents_banner_state()
	show_toast("🌐 Режим HTML-макета (.mwai_preview) включён" if enabled else "🌐 Режим HTML-макета выключен")

func _on_project_demo_btn_pressed() -> void:
	if project_manager == null or not project_manager.is_active:
		return
	if project_manager.has_html_preview():
		if preview_server == null:
			preview_server = PreviewServer.new()
			add_child(preview_server)
		var srv_res: Dictionary = preview_server.start_for_project(project_manager.active_project_dir, ProjectModeManager.PREVIEW_DIR_NAME)
		if bool(srv_res.get("ok", false)):
			var demo_url: String = str(srv_res.get("url", ""))
			OS.shell_open(demo_url)
			_refresh_project_agents_banner_state()
			show_toast("🌐 HTML-демо открыто: %s (live-reload)" % demo_url)
		else:
			show_toast("❌ " + str(srv_res.get("error", "Не удалось запустить локальный сервер предпросмотра")))
		return
	if is_generating:
		show_toast("Дождитесь завершения текущего ответа")
		return
	if story.current_mode != "chat":
		set_mode("chat")
	project_manager.ensure_preview_in_gitignore()
	_launch_chat_request(project_manager.build_html_preview_create_prompt(), false, false, "", [])

func _rebuild_project_file_tree() -> void:
	if _project_tree == null:
		return
	if remote_manager != null and remote_manager.client_active:
		if _remote_project_active:
			_remote_tree_pending_items.clear()
			remote_manager.client_fetch_project_tree("")
		return
	if project_manager == null or not project_manager.is_active:
		return
	_project_tree.clear()
	var root_dir: String = project_manager.active_project_dir
	if root_dir == "" or not DirAccess.dir_exists_absolute(root_dir):
		return
	var root_item: TreeItem = _project_tree.create_item()
	_populate_project_tree_dir(root_item, root_dir, "")
	_update_project_tree_adaptive_height()

func _populate_project_tree_dir(parent_item: TreeItem, abs_dir: String, rel_dir: String) -> void:
	if _project_tree == null or parent_item == null:
		return
	var da: DirAccess = DirAccess.open(abs_dir)
	if da == null:
		return
	var dirs: Array[String] = []
	var files: Array[String] = []
	var skip_dirs: Array[String] = [".git", "node_modules", ".godot", "__pycache__", ".venv", "venv"]
	da.list_dir_begin()
	var nm: String = da.get_next()
	while nm != "":
		if nm != "." and nm != "..":
			if da.current_is_dir():
				if not (nm in skip_dirs):
					dirs.append(nm)
			else:
				files.append(nm)
		nm = da.get_next()
	da.list_dir_end()
	dirs.sort_custom(func(a: String, b: String) -> bool: return a.to_lower() < b.to_lower())
	files.sort_custom(func(a: String, b: String) -> bool: return a.to_lower() < b.to_lower())
	var added: int = 0
	for dname in dirs:
		if added >= 250:
			break
		var child_abs: String = abs_dir.path_join(dname)
		var child_rel: String = dname if rel_dir == "" else (rel_dir + "/" + dname)
		var it: TreeItem = _project_tree.create_item(parent_item)
		it.set_text(0, "📁 " + dname)
		it.set_metadata(0, {"abs": child_abs, "rel": child_rel, "is_dir": true, "loaded": false})
		it.collapsed = true
		var ph: TreeItem = _project_tree.create_item(it)
		ph.set_text(0, "...")
		ph.set_metadata(0, {"placeholder": true})
		added += 1
	for fname in files:
		if added >= 250:
			break
		var f_abs: String = abs_dir.path_join(fname)
		var f_rel: String = fname if rel_dir == "" else (rel_dir + "/" + fname)
		var fit: TreeItem = _project_tree.create_item(parent_item)
		fit.set_text(0, "📄 " + fname)
		fit.set_metadata(0, {"abs": f_abs, "rel": f_rel, "is_dir": false})
		added += 1
	if added == 0:
		var empty_it: TreeItem = _project_tree.create_item(parent_item)
		empty_it.set_text(0, "(папка пуста)")
		empty_it.set_selectable(0, false)
		empty_it.set_metadata(0, {"empty": true})

func _on_project_tree_item_collapsed(item: TreeItem) -> void:
	if item == null or not is_instance_valid(item):
		return
	# КРИТИЧНО для Godot 4: нельзя вызывать free() или перестраивать TreeItem синхронно
	# внутри сигнала item_collapsed (вызывается из C++ Tree::propagate_mouse_event) — это вызывает нативный крэш.
	call_deferred("_handle_project_tree_collapse_deferred", item)

func _handle_project_tree_collapse_deferred(item: TreeItem) -> void:
	if _project_tree == null or not is_instance_valid(_project_tree):
		return
	if item == null or not is_instance_valid(item):
		return
	if item.collapsed:
		_update_project_tree_adaptive_height()
		return
	var mv: Variant = item.get_metadata(0)
	if not (mv is Dictionary):
		_update_project_tree_adaptive_height()
		return
	var md: Dictionary = (mv as Dictionary).duplicate()
	if bool(md.get("is_dir", false)) and not bool(md.get("loaded", false)):
		md["loaded"] = true
		item.set_metadata(0, md)
		var old_children: Array[TreeItem] = []
		var ch: TreeItem = item.get_first_child()
		while ch != null and is_instance_valid(ch):
			old_children.append(ch)
			ch = ch.get_next()
		for old_ch in old_children:
			if is_instance_valid(old_ch):
				item.remove_child(old_ch)
				old_ch.call_deferred("free")
		if bool(md.get("remote", false)) and remote_manager != null and remote_manager.client_active:
			var r_rel: String = str(md.get("rel", ""))
			var load_it: TreeItem = _project_tree.create_item(item)
			load_it.set_text(0, "⏳ Загрузка...")
			load_it.set_selectable(0, false)
			load_it.set_metadata(0, {"placeholder": true})
			_remote_tree_pending_items[r_rel] = item
			remote_manager.client_fetch_project_tree(r_rel)
		else:
			_populate_project_tree_dir(item, str(md.get("abs", "")), str(md.get("rel", "")))
	_update_project_tree_adaptive_height()

func _on_project_tree_item_activated() -> void:
	if _project_tree == null or not is_instance_valid(_project_tree):
		return
	var sel: TreeItem = _project_tree.get_selected()
	if sel == null or not is_instance_valid(sel):
		return
	var mv: Variant = sel.get_metadata(0)
	if not (mv is Dictionary):
		return
	var md: Dictionary = mv as Dictionary
	if bool(md.get("placeholder", false)) or bool(md.get("empty", false)):
		return
	if bool(md.get("is_dir", false)):
		sel.collapsed = not sel.collapsed
		call_deferred("_handle_project_tree_collapse_deferred", sel)
	else:
		if bool(md.get("remote", false)) and remote_manager != null and remote_manager.client_active:
			var r_img_p: String = str(md.get("rel", ""))
			if bool(md.get("is_image", false)):
				show_toast("⏳ Загружаю изображение с хоста...")
				remote_manager.client_fetch_project_image(r_img_p)
			else:
				show_toast("📄 На клиенте доступен просмотр изображений: " + r_img_p.get_file())
			return
		var abs_p: String = str(md.get("abs", ""))
		if abs_p != "":
			OS.shell_open(abs_p)

func _popup_project_tree_menu(md: Dictionary) -> void:
	if _project_tree_menu == null:
		return
	_project_tree_menu_item = md
	_project_tree_menu.clear()
	var is_dir: bool = bool(md.get("is_dir", false))
	var reveal_lbl: String = "🗂 Показать в Проводнике" if OS.get_name() == "Windows" else "🗂 Показать в файловом менеджере"
	if is_dir:
		_project_tree_menu.add_item("📂 Открыть папку в системе", 0)
	else:
		_project_tree_menu.add_item("📄 Открыть файл", 0)
	_project_tree_menu.add_item(reveal_lbl, 1)
	_project_tree_menu.add_separator()
	_project_tree_menu.add_item("📋 Копировать относительный путь", 2)
	_project_tree_menu.add_item("📋 Копировать полный путь", 3)
	_project_tree_menu.add_separator()
	_project_tree_menu.add_item("🔄 Обновить дерево", 4)
	var pop_pos: Vector2i = Vector2i(get_viewport().get_mouse_position())
	if not get_viewport().is_embedding_subwindows() and get_window() != null:
		pop_pos += get_window().position
	_project_tree_menu.reset_size()
	_project_tree_menu.popup(Rect2i(pop_pos, Vector2i(1, 1)))

func _on_project_tree_item_mouse_selected(_pos: Vector2, mouse_button_index: int) -> void:
	if mouse_button_index != MOUSE_BUTTON_RIGHT or _project_tree == null:
		return
	var sel: TreeItem = _project_tree.get_selected()
	if sel == null:
		return
	var mv: Variant = sel.get_metadata(0)
	if not (mv is Dictionary):
		return
	var md: Dictionary = mv as Dictionary
	if bool(md.get("placeholder", false)) or bool(md.get("empty", false)):
		return
	_popup_project_tree_menu(md)

func _on_project_tree_empty_clicked(_pos: Vector2, mouse_button_index: int) -> void:
	if mouse_button_index != MOUSE_BUTTON_RIGHT or project_manager == null or not project_manager.is_active:
		return
	_popup_project_tree_menu({"abs": project_manager.active_project_dir, "rel": ".", "is_dir": true})

func _on_project_tree_menu_id_pressed(id: int) -> void:
	var abs_p: String = str(_project_tree_menu_item.get("abs", ""))
	var rel_p: String = str(_project_tree_menu_item.get("rel", ""))
	var is_rem_it: bool = bool(_project_tree_menu_item.get("remote", false))
	match id:
		0:
			if is_rem_it and remote_manager != null and remote_manager.client_active:
				if bool(_project_tree_menu_item.get("is_image", false)):
					show_toast("⏳ Загружаю изображение с хоста...")
					remote_manager.client_fetch_project_image(rel_p)
				else:
					show_toast("📄 На клиенте доступен просмотр изображений")
			elif abs_p != "":
				OS.shell_open(abs_p)
		1:
			if abs_p != "":
				FileAttachmentManager.open_containing_folder(abs_p)
		2:
			if rel_p != "":
				DisplayServer.clipboard_set(rel_p)
				show_toast("📋 Скопировано: " + rel_p)
		3:
			if abs_p != "":
				DisplayServer.clipboard_set(abs_p)
				show_toast("📋 Полный путь скопирован")
		4:
			_rebuild_project_file_tree()

func _is_project_image_ext(ext: String) -> bool:
	var low: String = ext.to_lower().strip_edges()
	return low in ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "ico"]

func _resolve_safe_project_path(rel_path: String) -> String:
	if project_manager == null or not project_manager.is_active:
		return ""
	var root_d: String = project_manager.active_project_dir.simplify_path()
	if root_d == "" or not DirAccess.dir_exists_absolute(root_d):
		return ""
	var clean: String = rel_path.replace("\\", "/").strip_edges().trim_prefix("/")
	if clean.contains(".."):
		return ""
	if clean == "":
		return root_d
	var full_p: String = root_d.path_join(clean).simplify_path()
	var norm_root: String = root_d.replace("\\", "/").trim_suffix("/")
	var norm_full: String = full_p.replace("\\", "/")
	if norm_full != norm_root and not norm_full.begins_with(norm_root + "/"):
		return ""
	return full_p

func _build_remote_project_tree_listing(rel_dir: String) -> Dictionary:
	var abs_d: String = _resolve_safe_project_path(rel_dir)
	if abs_d == "" or not DirAccess.dir_exists_absolute(abs_d):
		return {"ok": false, "error": "Папка проекта не найдена"}
	var da: DirAccess = DirAccess.open(abs_d)
	if da == null:
		return {"ok": false, "error": "Нет доступа к папке"}
	var skip_dirs: Array[String] = [".git", "node_modules", ".godot", "__pycache__", ".venv", "venv"]
	var dirs: Array[String] = []
	var files: Array[String] = []
	da.list_dir_begin()
	var nm: String = da.get_next()
	while nm != "":
		if nm != "." and nm != "..":
			if da.current_is_dir():
				if not (nm in skip_dirs):
					dirs.append(nm)
			else:
				files.append(nm)
		nm = da.get_next()
	da.list_dir_end()
	dirs.sort_custom(func(a: String, b: String) -> bool: return a.to_lower() < b.to_lower())
	files.sort_custom(func(a: String, b: String) -> bool: return a.to_lower() < b.to_lower())
	var clean_rel: String = rel_dir.replace("\\", "/").strip_edges().trim_prefix("/").trim_suffix("/")
	var entries: Array = []
	for dname in dirs:
		if entries.size() >= 250:
			break
		var c_rel: String = dname if clean_rel == "" else (clean_rel + "/" + dname)
		entries.append({"name": dname, "rel": c_rel, "is_dir": true, "is_image": false})
	for fname in files:
		if entries.size() >= 250:
			break
		var f_rel: String = fname if clean_rel == "" else (clean_rel + "/" + fname)
		entries.append({"name": fname, "rel": f_rel, "is_dir": false, "is_image": _is_project_image_ext(fname.get_extension())})
	return {"ok": true, "rel_dir": clean_rel, "entries": entries}

func _read_remote_project_image_b64(rel_path: String) -> Dictionary:
	var abs_p: String = _resolve_safe_project_path(rel_path)
	if abs_p == "" or not FileAccess.file_exists(abs_p):
		return {"ok": false, "error": "Файл изображения не найден на хосте"}
	var ext: String = abs_p.get_extension().to_lower()
	if not _is_project_image_ext(ext):
		return {"ok": false, "error": "Поддерживаются только изображения"}
	var f: FileAccess = FileAccess.open(abs_p, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Не удалось прочитать файл на хосте"}
	var f_len: int = f.get_length()
	if f_len > 8 * 1024 * 1024:
		f.close()
		return {"ok": false, "error": "Файл слишком большой для удалённого просмотра (> 8 МБ)"}
	var bytes: PackedByteArray = f.get_buffer(f_len)
	f.close()
	return {"ok": true, "name": abs_p.get_file(), "ext": ext, "bytes_len": bytes.size(), "data_b64": Marshalls.raw_to_base64(bytes)}

func _populate_remote_tree_entries(parent_item: TreeItem, entries: Array) -> void:
	if _project_tree == null or parent_item == null:
		return
	var old_ch_list: Array[TreeItem] = []
	var ch: TreeItem = parent_item.get_first_child()
	while ch != null and is_instance_valid(ch):
		old_ch_list.append(ch)
		ch = ch.get_next()
	for old_c in old_ch_list:
		if is_instance_valid(old_c):
			parent_item.remove_child(old_c)
			old_c.call_deferred("free")
	if entries.is_empty():
		var empty_it: TreeItem = _project_tree.create_item(parent_item)
		empty_it.set_text(0, "(папка пуста)")
		empty_it.set_selectable(0, false)
		empty_it.set_metadata(0, {"empty": true})
		return
	for ev in entries:
		if not (ev is Dictionary):
			continue
		var ed: Dictionary = ev as Dictionary
		var e_nm: String = str(ed.get("name", ""))
		var e_rel: String = str(ed.get("rel", ""))
		var e_dir: bool = bool(ed.get("is_dir", false))
		var e_img: bool = bool(ed.get("is_image", false))
		var it: TreeItem = _project_tree.create_item(parent_item)
		if e_dir:
			it.set_text(0, "📁 " + e_nm)
			it.set_metadata(0, {"abs": "", "rel": e_rel, "is_dir": true, "loaded": false, "remote": true})
			it.collapsed = true
			var ph: TreeItem = _project_tree.create_item(it)
			ph.set_text(0, "...")
			ph.set_metadata(0, {"placeholder": true})
		else:
			it.set_text(0, ("🖼️ " if e_img else "📄 ") + e_nm)
			it.set_metadata(0, {"abs": "", "rel": e_rel, "is_dir": false, "remote": true, "is_image": e_img})

func _on_remote_project_tree_received(rel_dir: String, entries: Array, err_msg: String) -> void:
	if _project_tree == null or not is_instance_valid(_project_tree):
		return
	if err_msg != "":
		show_toast("⚠️ " + err_msg)
		return
	var clean_r: String = rel_dir.replace("\\", "/").strip_edges().trim_prefix("/").trim_suffix("/")
	if clean_r == "":
		_project_tree.clear()
		var root_it: TreeItem = _project_tree.create_item()
		_populate_remote_tree_entries(root_it, entries)
		_update_project_tree_adaptive_height()
	else:
		var p_it_v: Variant = _remote_tree_pending_items.get(clean_r, null)
		_remote_tree_pending_items.erase(clean_r)
		if p_it_v is TreeItem and is_instance_valid(p_it_v):
			_populate_remote_tree_entries(p_it_v as TreeItem, entries)
			_update_project_tree_adaptive_height()

func _on_remote_project_image_received(rel_path: String, data_dict: Dictionary, err_msg: String) -> void:
	if err_msg != "":
		show_toast("⚠️ " + err_msg)
		return
	var b64: String = str(data_dict.get("data_b64", ""))
	if b64 == "":
		show_toast("⚠️ Пустой ответ изображения от хоста")
		return
	var bytes: PackedByteArray = Marshalls.base64_to_raw(b64)
	if bytes.is_empty():
		show_toast("⚠️ Не удалось декодировать изображение")
		return
	var img: Image = Image.new()
	var ext: String = str(data_dict.get("ext", rel_path.get_extension())).to_lower()
	var l_err: int = ERR_FILE_UNRECOGNIZED
	if ext == "png":
		l_err = img.load_png_from_buffer(bytes)
	elif ext in ["jpg", "jpeg"]:
		l_err = img.load_jpg_from_buffer(bytes)
	elif ext == "webp":
		l_err = img.load_webp_from_buffer(bytes)
	elif ext == "bmp":
		l_err = img.load_bmp_from_buffer(bytes)
	elif ext == "svg":
		l_err = img.load_svg_from_buffer(bytes, 2.0)
	var safe_nm: String = str(data_dict.get("name", rel_path.get_file())).replace("/", "_").replace("\\", "_")
	var tmp_p: String = "user://remote_img_cache_" + str(rel_path.sha256_text().substr(0, 8)) + "_" + safe_nm
	var wf: FileAccess = FileAccess.open(tmp_p, FileAccess.WRITE)
	if wf != null:
		wf.store_buffer(bytes)
		wf.close()
		if not (tmp_p in _remote_img_cache_paths):
			_remote_img_cache_paths.append(tmp_p)
	if l_err != OK and ext == "ico":
		l_err = img.load(tmp_p)
	if l_err != OK or img.is_empty():
		show_toast("⚠️ Формат ." + ext + " не поддерживается для предпросмотра на этом устройстве")
		return
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	if image_viewer_modal != null:
		image_viewer_modal.open_preview({
			"texture": tex,
			"path": ProjectSettings.globalize_path(tmp_p),
			"name": str(data_dict.get("name", rel_path.get_file())),
			"model_w": img.get_width(),
			"model_h": img.get_height(),
			"orig_w": img.get_width(),
			"orig_h": img.get_height(),
			"model_bytes": bytes.size(),
			"orig_bytes": bytes.size(),
			"mime": "image/" + ext,
			"resized": false,
			"compressed": false
		})

func _update_project_banner() -> void:
	if _project_banner == null:
		return
	var is_rem_prj: bool = (remote_manager != null and remote_manager.client_active and _remote_project_active)
	var is_loc_prj: bool = (not (remote_manager != null and remote_manager.client_active)) and project_manager != null and project_manager.is_active
	var show_b: bool = (is_rem_prj or is_loc_prj) and story != null and story.current_mode == "chat"
	_project_banner.visible = show_b
	if not show_b:
		_project_tree_pinned = false
		if _project_tree_wrap != null:
			_project_tree_wrap.visible = false
		call_deferred("_sync_feed_spacers")
		return
	var p_name: String = _remote_project_name if is_rem_prj else project_manager.get_active_project_name()
	var p_dir: String = ("Хост: " + remote_manager.client_device_name) if is_rem_prj else project_manager.active_project_dir
	var p_mode_s: String = project_manager.agent_mode if project_manager != null else "auto"
	if _project_banner_title_btn != null:
		var arr_s: String = "▼" if _project_tree_expanded else "▶"
		var pfx: String = "🌐 " if is_rem_prj else ""
		_project_banner_title_btn.text = "%s%s %s · %s" % [arr_s, pfx, p_name, ProjectModeManager.get_agent_mode_short_label(p_mode_s)]
		_project_banner_title_btn.tooltip_text = p_dir + "\nРежим агента: " + ProjectModeManager.get_agent_mode_label(p_mode_s) + "\nНажмите, чтобы раскрыть или скрыть дерево файлов проекта."
	if _project_banner_switch_btn != null:
		_project_banner_switch_btn.visible = not is_rem_prj
	if _project_banner_exit_btn != null:
		_project_banner_exit_btn.visible = not is_rem_prj
	if is_rem_prj:
		if _project_banner_demo_btn != null:
			_project_banner_demo_btn.visible = false
		if _project_banner_agents_btn != null:
			_project_banner_agents_btn.visible = false
	if _project_tree_wrap != null:
		_project_tree_wrap.visible = _project_tree_expanded
	_refresh_project_agents_banner_state()
	_style_project_banner()
	if _project_tree_expanded:
		_update_project_tree_adaptive_height()
	else:
		call_deferred("_sync_feed_spacers")

func _on_apply_generated_file_pressed(file_dict: Dictionary, btn: Button = null) -> void:
	var res: Dictionary = FileAttachmentManager.apply_generated_file_to_source(file_dict)
	if bool(res.get("ok", false)):
		file_dict["applied_to_source"] = true
		if btn != null and is_instance_valid(btn):
			btn.text = "✓ Исходный обновлён"
		_trigger_auto_save()
		show_toast("💾 Исходный файл обновлён: " + str(res.get("source_path", "")).get_file())
	else:
		show_toast("❌ " + str(res.get("error", "Не удалось перезаписать исходный файл")))

func save_live_recovery_checkpoint(force: bool = false) -> void:
	if not is_generating:
		return
	var origin_mode: String = _active_gen_mode if _active_gen_mode != "" else (story.current_mode if story != null else "chat")
	if origin_mode != "chat":
		return
	var now_ms: int = Time.get_ticks_msec()
	if not force and (now_ms - _live_checkpoint_last_ms) < 3500:
		return
	_live_checkpoint_last_ms = now_ms

	var agent_snap: Dictionary = {}
	if mcp_agent != null and mcp_agent.has_method("peek_live_snapshot"):
		agent_snap = mcp_agent.peek_live_snapshot()
	var u_txt: String = str(_pending_plain_chat.get("user_text", agent_snap.get("user_text", story.pending_user_action if story != null else ""))).strip_edges()
	var u_ts: String = str(_pending_plain_chat.get("user_timestamp", _pending_plain_chat.get("user_ts", agent_snap.get("user_timestamp", _pending_user_timestamp)))).strip_edges()
	var p_nar: String = _live_stream_text.strip_edges()
	if p_nar == "" and agent_snap.has("partial_narrative"):
		p_nar = str(agent_snap.get("partial_narrative", "")).strip_edges()
	var p_think: String = (ui["live_thinking_box"] as RichTextLabel).get_parsed_text().strip_edges() if (ui.has("live_thinking_box") and ui["live_thinking_box"] is RichTextLabel) else ""
	if _live_thinking_pending.strip_edges() != "":
		p_think = (p_think + _live_thinking_pending).strip_edges()
	if agent_snap.has("thinking") and str(agent_snap.get("thinking", "")).strip_edges() != "":
		var snap_th: String = str(agent_snap.get("thinking", "")).strip_edges()
		if p_think == "":
			p_think = snap_th
		elif not p_think.begins_with(snap_th) and not snap_th.ends_with(p_think):
			p_think = snap_th + "\n\n" + p_think
	var traces_v: Variant = agent_snap.get("mcp_calls", agent_snap.get("traces", []))
	var cp_traces: Array = (traces_v as Array).duplicate(true) if traces_v is Array else []
	if u_txt == "" and p_nar == "" and p_think == "" and cp_traces.is_empty():
		return

	var cp_atts_v: Variant = _pending_plain_chat.get("attachments", agent_snap.get("attachments", []))
	var cp_atts: Array = FileAttachmentManager.strip_heavy_fields_for_history(cp_atts_v as Array) if cp_atts_v is Array else []
	var is_proj: bool = project_manager != null and project_manager.is_active and project_manager.active_project_dir != ""
	var cp_data: Dictionary = {
		"scope": "project" if is_proj else "chat",
		"project_dir": project_manager.active_project_dir if is_proj else "",
		"user_text": u_txt,
		"user_timestamp": u_ts if u_ts != "" else _format_now_timestamp(),
		"attachments": cp_atts,
		"partial_narrative": p_nar,
		"thinking": p_think,
		"mcp_calls": cp_traces,
		"stats": {
			"content_tokens": int(agent_snap.get("acc_content_tokens", 0)),
			"thinking_tokens": int(agent_snap.get("acc_thinking_tokens", 0)),
			"total_tokens": maxi(int(agent_snap.get("acc_content_tokens", 0)) + int(agent_snap.get("acc_thinking_tokens", 0)), int(agent_snap.get("acc_total_tokens", 0))),
			"total_time": float(agent_snap.get("acc_total_time", 0.0)),
			"thinking_time": float(agent_snap.get("acc_thinking_time", 0.0)),
			"content_time": float(agent_snap.get("acc_content_time", 0.0)),
			"agent_steps": int(agent_snap.get("acc_steps", 1))
		},
		"model": api.model_name if api != null else "",
		"address": api.base_url if api != null else "",
		"no_context": bool(_pending_plain_chat.get("no_context", agent_snap.get("no_context", no_context_mode))),
		"temp_context": bool(_pending_plain_chat.get("temp_context", agent_snap.get("temp_context", temp_context_mode))),
		"saved_at": _format_now_timestamp()
	}
	var f: FileAccess = FileAccess.open(LIVE_RECOVERY_CHECKPOINT_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(cp_data))
		f.flush()
		f.close()

func clear_live_recovery_checkpoint() -> void:
	_live_checkpoint_last_ms = 0
	if FileAccess.file_exists(LIVE_RECOVERY_CHECKPOINT_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LIVE_RECOVERY_CHECKPOINT_PATH))

func _recover_crash_checkpoint_if_any() -> bool:
	_last_crash_recovered = false
	if story == null or not FileAccess.file_exists(LIVE_RECOVERY_CHECKPOINT_PATH):
		return false
	var f: FileAccess = FileAccess.open(LIVE_RECOVERY_CHECKPOINT_PATH, FileAccess.READ)
	if f == null:
		return false
	var raw_txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw_txt)
	if not (parsed is Dictionary):
		clear_live_recovery_checkpoint()
		return false
	var cp: Dictionary = parsed as Dictionary
	var cp_scope: String = str(cp.get("scope", "chat"))
	var is_proj: bool = project_manager != null and project_manager.is_active and project_manager.active_project_dir != ""
	if cp_scope == "project":
		if not is_proj:
			return false
		var cp_dir: String = ProjectModeManager.normalize_dir_path(str(cp.get("project_dir", "")))
		var cur_dir: String = ProjectModeManager.normalize_dir_path(project_manager.active_project_dir)
		var same_p: bool = (cp_dir.to_lower() == cur_dir.to_lower()) if OS.get_name() == "Windows" else (cp_dir == cur_dir)
		if not same_p:
			return false
	elif is_proj:
		return false

	var cp_action: String = str(cp.get("user_text", "")).strip_edges()
	var cp_nar: String = NarrativeManager.heal_partial_markdown(str(cp.get("partial_narrative", "")).strip_edges())
	var cp_think: String = str(cp.get("thinking", "")).strip_edges()
	var cp_calls_v: Variant = cp.get("mcp_calls", [])
	var cp_calls: Array = (cp_calls_v as Array).duplicate(true) if cp_calls_v is Array else []
	if cp_action == "" and cp_nar == "" and cp_think == "" and cp_calls.is_empty():
		clear_live_recovery_checkpoint()
		return false

	var banner_txt: String = "> ⚠️ **Сессия была аварийно завершена** — восстановлены выполненные шаги (%d) и частичный ответ из автосохранения. Нажмите «▶ Продолжить с места обрыва», чтобы модель продолжила без повторения сделанной работы." % cp_calls.size()
	var combined_nar: String = (cp_nar + "\n\n" + banner_txt) if cp_nar != "" else banner_txt
	var cp_no_ctx: bool = bool(cp.get("no_context", false))
	var cp_tmp_ctx: bool = bool(cp.get("temp_context", false))
	var cp_stats_v: Variant = cp.get("stats", {})
	var cp_stats: Dictionary = (cp_stats_v as Dictionary).duplicate(true) if cp_stats_v is Dictionary else {}
	var cp_atts_v: Variant = cp.get("attachments", [])
	var cp_atts: Array = (cp_atts_v as Array).duplicate(true) if cp_atts_v is Array else []
	var rec_entry: Dictionary = {
		"action": cp_action,
		"attachments": cp_atts,
		"user_timestamp": str(cp.get("user_timestamp", _format_now_timestamp())),
		"narrative": combined_nar,
		"thinking": cp_think,
		"thinking_expanded": false,
		"mcp_calls": cp_calls,
		"stats": cp_stats,
		"interrupted_error": true,
		"recovered_from_crash": true,
		"timestamp": str(cp.get("saved_at", _format_now_timestamp())),
		"model": str(cp.get("model", api.model_name if api != null else "")),
		"address": str(cp.get("address", api.base_url if api != null else "")),
		"user_in_context": (not cp_no_ctx) and (not cp_tmp_ctx),
		"assistant_in_context": false,
		"user_temp_context": cp_tmp_ctx,
		"assistant_temp_context": false
	}
	story.chat_story_log.append(rec_entry)
	var rec_tot: int = int(cp_stats.get("total_tokens", 0))
	if rec_tot > 0:
		story.chat_tokens += rec_tot
	clear_live_recovery_checkpoint()
	_ctx_stats_frame = -1
	if not cp_no_ctx and not cp_tmp_ctx:
		_recalculate_chat_context_tokens()
	rebuild_narrative()
	update_smartbar_ui()
	_trigger_auto_save()
	_last_crash_recovered = true
	show_toast("♻️ Восстановлен ответ после аварийного закрытия (шагов: %d)" % cp_calls.size())
	return true

func _strip_interruption_banners(raw_nar: String) -> String:
	var out: String = raw_nar
	for marker in [
		"\n\n> ⏹️ _Ответ остановлен пользователем_",
		"> ⏹️ _Генерация ответа остановлена пользователем_",
		"\n\n> ⚠️ **Ответ прерван:**",
		"> ⚠️ **Ответ прерван:**",
		"\n\n> ⚠️ **Сессия была аварийно завершена**",
		"> ⚠️ **Сессия была аварийно завершена**",
		"\n\n[color=#fbbf24]⚠️ Ответ прерван:[/color]",
		"\n\n[color=#fbbf24]⚠️ Сессия была аварийно завершена",
		"[color=#fbbf24]⚠️ Сессия была аварийно завершена"
	]:
		var idx: int = out.find(marker)
		if idx >= 0:
			out = out.substr(0, idx)
	for err_m in [
		"\n\n> ❌ **Ошибка обращения к модели:**",
		"> ❌ **Ошибка обращения к модели:**",
		"[color=#f87171]❌ Ошибка обращения к модели:"
	]:
		var err_idx: int = out.find(err_m)
		if err_idx >= 0:
			out = out.substr(0, err_idx)
	return out.strip_edges()

func resume_interrupted_entry(entry_idx: int) -> void:
	if is_generating:
		show_toast("Дождитесь завершения текущего ответа")
		return
	if story == null or story.current_mode != "chat":
		return
	if entry_idx < 0 or entry_idx >= story.chat_story_log.size():
		return
	var e_var: Variant = story.chat_story_log[entry_idx]
	if not (e_var is Dictionary):
		return
	var e: Dictionary = e_var as Dictionary
	var orig_action: String = str(e.get("action", "")).strip_edges()
	var part_nar: String = _strip_interruption_banners(str(e.get("narrative", "")))
	var part_think: String = str(e.get("thinking", "")).strip_edges()
	var mc_arr_v: Variant = e.get("mcp_calls", [])
	var mc_arr: Array = mc_arr_v as Array if mc_arr_v is Array else []
	var extra_user_input: String = ""
	if ui.has("input_text_edit") and ui["input_text_edit"] is TextEdit:
		var te_in: TextEdit = ui["input_text_edit"] as TextEdit
		extra_user_input = te_in.text.strip_edges()
		if extra_user_input != "":
			te_in.text = ""
			_on_input_text_changed()

	# Если ответ оборвался до генерации первого токена (например HTTP 400 / смена уровня размышлений),
	# повторяем исходный запрос напрямую, убрав дубль из контекста прерванной записи
	if part_nar == "" and part_think == "" and mc_arr.is_empty() and orig_action != "":
		e["user_in_context"] = false
		e["user_temp_context"] = false
		var retry_atts: Array = []
		var saved_atts_v: Variant = e.get("attachments", [])
		if saved_atts_v is Array and not (saved_atts_v as Array).is_empty():
			var proto_s: String = api.get_active_protocol() if (api != null and api.has_method("get_active_protocol")) else "openai"
			for sa_v in (saved_atts_v as Array):
				if sa_v is Dictionary:
					var sa_p: String = str((sa_v as Dictionary).get("path", "")).strip_edges()
					if sa_p != "" and FileAccess.file_exists(sa_p):
						var re_att: Dictionary = FileAttachmentManager.inspect_file(sa_p, proto_s, false)
						if bool(re_att.get("supported", false)):
							retry_atts.append(re_att)
		var retry_prompt: String = orig_action
		if extra_user_input != "":
			retry_prompt += "\n\nДополнение от пользователя:\n" + extra_user_input
		show_toast("▶ Повторяю запрос с дополнением..." if extra_user_input != "" else "▶ Повторяю запрос с обновлёнными параметрами...")
		_launch_chat_request(retry_prompt, false, false, "", retry_atts)
		return

	var blocks: Array[String] = []
	blocks.append("Предыдущий ответ был прерван (сетевой сбой или остановка). Продолжи решение задачи точно с места обрыва, НЕ начиная всё с нуля и НЕ повторяя уже успешно выполненные действия.")
	if orig_action != "":
		blocks.append("### Исходный запрос пользователя\n" + orig_action)
	if not mc_arr.is_empty():
		var step_lines: Array[String] = []
		var max_steps_show: int = mini(mc_arr.size(), 24)
		for si in range(max_steps_show):
			var mc_v: Variant = mc_arr[si]
			if not (mc_v is Dictionary):
				continue
			var mc: Dictionary = mc_v as Dictionary
			if str(mc.get("kind", "")) == "note":
				var nt: String = str(mc.get("text", "")).strip_edges()
				if nt.length() > 360:
					nt = nt.substr(0, 360) + "…"
				step_lines.append("- [Пояснение шага]: " + nt.replace("\n", " "))
				continue
			if str(mc.get("kind", "")) == "approval":
				var dec_s: String = str(mc.get("decision", "declined")).to_upper()
				step_lines.append("- [Решение пользователя: %s] %s — %s" % [dec_s, str(mc.get("tool_name", "")), str(mc.get("details", "")).replace("\n", " ").substr(0, 200)])
				continue
			var tn: String = str(mc.get("tool_name", "tool"))
			var st_s: String = "ОШИБКА" if bool(mc.get("is_error", false)) else "OK"
			var rp: String = str(mc.get("rel_path", "")).strip_edges()
			var out_s: String = str(mc.get("output", "")).strip_edges().replace("\n", " ")
			if out_s.length() > 200:
				out_s = out_s.substr(0, 200) + "…"
			step_lines.append("- %s%s [%s]: %s" % [tn, (" (" + rp + ")") if rp != "" else "", st_s, out_s])
		if not step_lines.is_empty():
			blocks.append("### Уже выполненные инструменты и промежуточные шаги\n" + "\n".join(step_lines))
	if part_think != "":
		var sliced_th: String = part_think
		if sliced_th.length() > 5600:
			sliced_th = sliced_th.substr(0, 1800) + "\n... [средняя часть размышлений пропущена] ...\n" + sliced_th.substr(sliced_th.length() - 3600)
		blocks.append("### Твои размышления перед обрывом (используй как план, не пересказывай)\n" + sliced_th)
	if part_nar != "":
		var sliced_nar: String = part_nar
		if sliced_nar.length() > 6000:
			sliced_nar = "...\n" + sliced_nar.substr(sliced_nar.length() - 6000)
		blocks.append("### Уже написанная часть ответа (продолжи после неё)\n" + sliced_nar)
	if extra_user_input != "":
		blocks.append("### Дополнение от пользователя к продолжению\n" + extra_user_input)
	blocks.append("Продолжай с места обрыва с учётом дополнения пользователя." if extra_user_input != "" else "Продолжай с места обрыва.")

	var resume_prompt: String = "\n\n".join(blocks)
	var est_resume_tok: int = ApiClient.estimate_tokens(resume_prompt)
	e["resume_dismissed"] = true
	_pending_user_collapsed_meta = {
		"title": "▶ Продолжить с места обрыва (~%d tok)%s" % [est_resume_tok, (" · + дополнение" if extra_user_input != "" else "")],
		"body": resume_prompt
	}
	show_toast("▶ Продолжаю с места обрыва с вашим дополнением..." if extra_user_input != "" else "▶ Продолжаю с места обрыва...")
	_launch_chat_request(resume_prompt, false, false, "", [])

func _on_toggle_project_mode_pressed() -> void:
	if is_generating:
		show_toast("Дождитесь завершения текущего ответа")
		return
	if project_manager != null and project_manager.is_active:
		_exit_project_mode()
	else:
		_enter_project_mode(project_manager.get_target_default_or_last_dir())

func _on_open_project_picker_pressed() -> void:
	if project_picker_modal != null:
		project_picker_modal.open_modal()

func _handle_project_agents_slash_command(args_str: String) -> void:
	if project_manager == null or not project_manager.is_active:
		show_toast("Команда /project_agents работает только в режиме «Ведение проекта» (/project)")
		return
	var arg_low: String = args_str.strip_edges().to_lower()
	if arg_low in ["reset", "overwrite", "default", "сброс", "перезаписать", "новый"]:
		var ov_res: Dictionary = project_manager.overwrite_agents_md_with_default()
		if not bool(ov_res.get("ok", false)):
			show_toast("❌ " + str(ov_res.get("error", "Не удалось перезаписать AGENTS.md")))
			return
		_append_system_notice_to_chat("📋 /project_agents reset", "Файл `AGENTS.md` перезаписан рекомендуемым шаблоном (с двумя скриптами: настройка окружения/Git и релиз/пуш).\n\nПуть: `" + str(ov_res.get("path", "")) + "`")
		show_toast("📋 AGENTS.md перезаписан стандартным шаблоном")
		return
	var agents_path: String = project_manager.active_project_dir.path_join("AGENTS.md")
	if not FileAccess.file_exists(agents_path):
		var ens_res: Dictionary = project_manager.ensure_default_agents_md()
		project_manager.refresh_agents_docs_index()
		if bool(ens_res.get("ok", false)):
			_append_system_notice_to_chat("📋 /project_agents", "В корне проекта не было `AGENTS.md` — создан рекомендуемый шаблон.\n\nПуть: `" + str(ens_res.get("path", agents_path)) + "`")
			show_toast("📋 Создан стандартный AGENTS.md")
		else:
			show_toast("❌ " + str(ens_res.get("error", "Не удалось создать AGENTS.md")))
		return
	if is_generating:
		show_toast("Дождитесь завершения текущего ответа")
		return
	if story.current_mode != "chat":
		set_mode("chat")
	var merge_prompt: String = project_manager.build_agents_merge_user_prompt()
	_launch_chat_request(merge_prompt, false, false, "", [])

func _set_project_agent_mode(mode_name: String) -> void:
	var norm: String = ProjectModeManager.normalize_agent_mode(mode_name)
	if remote_manager != null and remote_manager.client_active:
		remote_manager.client_send_action("set_project_agent_mode", {"mode": norm})
		return
	if project_manager == null:
		show_toast("Менеджер проектов недоступен")
		return
	project_manager.set_agent_mode(norm, true)
	_refresh_idle_status()
	_update_project_banner()
	var lbl_m: String = ProjectModeManager.get_agent_mode_label(norm)
	var ico_m: String = "📋" if norm == "plan" else ("🛠️" if norm == "build" else "🧭")
	var tail_m: String = "" if project_manager.is_active else " (применится в режиме проекта)"
	if norm == "plan":
		show_toast("%s Режим проекта: %s — запись файлов заблокирована%s" % [ico_m, lbl_m, tail_m])
	elif norm == "build":
		show_toast("%s Режим проекта: %s — прямая реализация%s" % [ico_m, lbl_m, tail_m])
	else:
		show_toast("%s Режим проекта: %s — выбор по контексту%s" % [ico_m, lbl_m, tail_m])

func _handle_project_slash_command(args_str: String) -> void:
	if is_generating:
		show_toast("Дождитесь завершения текущего ответа")
		return
	var arg_clean: String = args_str.strip_edges()
	var arg_low: String = arg_clean.to_lower()
	if arg_low in ["off", "exit", "close", "выкл", "выход"]:
		if project_manager != null and project_manager.is_active:
			_exit_project_mode()
		else:
			show_toast("Режим «Ведение проекта» уже выключен")
		return
	if arg_clean != "":
		_enter_project_mode(arg_clean)
		return
	if project_manager != null and project_manager.is_active:
		if story.current_mode != "chat":
			set_mode("chat")
		show_toast("📁 Активен проект: %s (сменить: /project_select, выйти: /project off)" % project_manager.get_active_project_name())
		return
	_enter_project_mode(project_manager.get_target_default_or_last_dir())

func _enter_project_mode(dir_path: String, silent: bool = false) -> void:
	if project_manager == null or story == null:
		return
	var target_norm: String = ProjectModeManager.normalize_dir_path(dir_path)
	if target_norm == "":
		target_norm = project_manager.get_target_default_or_last_dir()
	if project_manager.is_active:
		var same_dir: bool = (target_norm.to_lower() == project_manager.active_project_dir.to_lower()) if OS.get_name() == "Windows" else (target_norm == project_manager.active_project_dir)
		if same_dir:
			if story.current_mode != "chat":
				set_mode("chat")
			_update_project_banner()
			show_toast("📁 Проект уже открыт: " + project_manager.get_active_project_name())
			return
	if is_generating:
		_pending_post_project_dir = target_norm
		_pending_post_agent_action = "enter_project"
		show_toast("⏹️ Останавливаю ответ и открываю проект...")
		_request_stop_generation(true, false)
		return
	if project_manager.is_active:
		# Сохраняем контекст предыдущего проекта перед переключением
		project_manager.save_project_context(story.chat_story_log, story.chat_tokens, story.chat_context_tokens)
	else:
		# Сохраняем обычный чат в резервную копию и сбрасываем автосохранение
		_regular_chat_backup = {
			"chat_story_log": story.chat_story_log.duplicate(true),
			"chat_tokens": story.chat_tokens,
			"chat_context_tokens": story.chat_context_tokens
		}
		_flush_auto_save()

	if preview_server != null and preview_server.is_running():
		preview_server.stop_server()
	var act_res: Dictionary = project_manager.activate_project(target_norm)
	if bool(act_res.get("ok", false)) and project_manager.html_preview_mode:
		project_manager.ensure_preview_in_gitignore()
	if not bool(act_res.get("ok", false)):
		show_toast("❌ " + str(act_res.get("error", "Не удалось открыть папку проекта")))
		return

	if mcp_agent != null and (mcp_agent.is_paused() or mcp_agent.is_active()):
		mcp_agent.clear_paused_state()
	var p_ctx: Dictionary = project_manager.load_project_context_fast(project_manager.active_project_dir)
	if bool(p_ctx.get("_is_tail_only", false)):
		_start_bg_history_archive_load(str(p_ctx.get("_full_archive_path", "")), int(p_ctx.get("tail_offset", 0)), true)
	var p_log_v: Variant = p_ctx.get("chat_story_log", [])
	story.chat_story_log = (p_log_v as Array).duplicate(true) if p_log_v is Array else []
	story.chat_tokens = int(p_ctx.get("chat_tokens", 0))
	story.chat_context_tokens = int(p_ctx.get("chat_context_tokens", 0))
	no_context_mode = false
	temp_context_mode = false
	if story.current_mode != "chat":
		set_mode("chat")
	layout.apply_mode_visibility("chat", false, false, false)
	rebuild_narrative()
	_recover_crash_checkpoint_if_any()
	_update_project_banner()
	_update_no_context_btn_ui()
	_update_temp_context_btn_ui()
	_refresh_idle_status()
	update_smartbar_ui()
	_sync_status_controls_popup_state()
	if _project_tree_expanded:
		_rebuild_project_file_tree()
	if not silent:
		var docs_cnt: int = project_manager.loaded_agents_files.size()
		var agents_created: bool = bool(act_res.get("agents_created", false))
		var docs_note: String = " · создан AGENTS.md" if agents_created else ((" · AGENTS.md (%d)" % docs_cnt) if docs_cnt > 0 else "")
		var hist_note: String = (" · история: %d" % story.chat_story_log.size()) if not story.chat_story_log.is_empty() else " · новый чат"
		show_toast("📁 Проект «%s»%s%s" % [project_manager.get_active_project_name(), docs_note, hist_note])

func _exit_project_mode() -> void:
	if project_manager == null or not project_manager.is_active or story == null:
		return
	if is_generating:
		_pending_post_agent_action = "exit_project"
		show_toast("⏹️ Останавливаю ответ и выхожу в обычный чат...")
		_request_stop_generation(true, false)
		return
	if preview_server != null and preview_server.is_running():
		preview_server.stop_server()
	project_manager.save_project_context(story.chat_story_log, story.chat_tokens, story.chat_context_tokens)
	project_manager.deactivate_project()
	if mcp_agent != null and (mcp_agent.is_paused() or mcp_agent.is_active()):
		mcp_agent.clear_paused_state()
	var r_log_v: Variant = _regular_chat_backup.get("chat_story_log", [])
	story.chat_story_log = (r_log_v as Array).duplicate(true) if r_log_v is Array else []
	story.chat_tokens = int(_regular_chat_backup.get("chat_tokens", 0))
	story.chat_context_tokens = int(_regular_chat_backup.get("chat_context_tokens", 0))
	_regular_chat_backup.clear()
	_update_project_banner()
	if story.current_mode == "chat":
		layout.apply_mode_visibility("chat", false, false, false)
		rebuild_narrative()
	_refresh_idle_status()
	update_smartbar_ui()
	_sync_status_controls_popup_state()
	_flush_auto_save()
	show_toast("💬 Вы вернулись в обычный чат")


func _start_bg_history_archive_load(full_path: String, tail_offset: int, for_project: bool) -> void:
	if full_path == "" or tail_offset <= 0:
		return
	_bg_archive_gen += 1
	var my_gen: int = _bg_archive_gen
	if _bg_archive_thread != null and _bg_archive_thread.is_started():
		_bg_archive_thread.wait_to_finish()
	_bg_archive_loading = true
	_bg_archive_for_project = for_project
	_bg_archive_thread = Thread.new()
	var err: int = _bg_archive_thread.start(Callable(self, "_bg_archive_worker").bind(full_path, tail_offset, for_project, my_gen))
	if err != OK:
		_bg_archive_loading = false
		_bg_archive_thread = null

func _bg_archive_worker(full_path: String, tail_offset: int, for_project: bool, my_gen: int) -> void:
	var older: Array = SessionManager.load_older_entries_from_json_path(full_path, tail_offset, "chat_story_log")
	call_deferred("_on_bg_history_archive_loaded", older, for_project, my_gen)

func _on_bg_history_archive_loaded(older: Array, for_project: bool, my_gen: int) -> void:
	if _bg_archive_thread != null and _bg_archive_thread.is_started():
		_bg_archive_thread.wait_to_finish()
	_bg_archive_thread = null
	_bg_archive_loading = false
	if my_gen != _bg_archive_gen or story == null or older.is_empty():
		return
	var in_proj_now: bool = (project_manager != null and project_manager.is_active)
	if for_project != in_proj_now:
		if not for_project and _regular_chat_backup.has("chat_story_log"):
			var bk: Array = _regular_chat_backup["chat_story_log"] as Array
			var merged_bk: Array = older.duplicate()
			merged_bk.append_array(bk)
			_regular_chat_backup["chat_story_log"] = merged_bk
		return
	var shift_n: int = older.size()
	var merged: Array = older.duplicate()
	merged.append_array(story.chat_story_log)
	story.chat_story_log = merged
	if story.current_mode == "chat":
		var old_refs: Dictionary = ui.get("msg_card_refs", {}) as Dictionary
		var new_refs: Dictionary = {}
		for k in old_refs.keys():
			var rv: Variant = old_refs[k]
			var new_idx: int = int(k) + shift_n
			if rv is Dictionary and (rv as Dictionary).has("idx_box") and (rv as Dictionary)["idx_box"] is Dictionary:
				((rv as Dictionary)["idx_box"] as Dictionary)["i"] = new_idx
			new_refs[new_idx] = rv
		ui["msg_card_refs"] = new_refs
		if ui.has("_feed_render_job") and ui["_feed_render_job"] is Dictionary:
			var rj: Dictionary = ui["_feed_render_job"] as Dictionary
			rj["log"] = story.chat_story_log
			rj["next_idx"] = int(rj.get("next_idx", -1)) + shift_n
		else:
			ui["_feed_render_job"] = {
				"gen": int(ui.get("_feed_render_gen", 0)),
				"log": story.chat_story_log,
				"next_idx": shift_n - 1,
				"mode": "chat",
				"font_size": (layout.current_font_size if layout != null else 16),
				"on_toggle_think": _on_toggle_think_index,
				"on_copy_text": func(_txt: String): show_toast("📋 Сообщение скопировано"),
				"on_toggle_context": _on_toggle_context_index,
				"on_toggle_temp_context": _on_toggle_temp_context_index,
				"on_delete_message": _on_delete_message_index,
				"ready_at_ms": Time.get_ticks_msec() + 200,
				"cooldown_frames": 0
			}
		_refresh_idle_status()

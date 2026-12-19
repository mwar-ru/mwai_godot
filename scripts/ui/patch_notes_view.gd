class_name PatchNotesView
extends Control

signal closed

const RELEASES_API_URL: String = "https://api.github.com/repos/mwar-ru/mwai_godot/releases?per_page=100"
const CACHE_PATH: String = "user://patch_notes_cache.json"

var is_open: bool = false
var _releases: Array = []
var _highlight_from_ver: String = ""
var _status_text: String = ""
var _is_loading: bool = false
var _http: HTTPRequest = null

var _bg: ColorRect = null
var _header_panel: PanelContainer = null
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _status_lbl: Label = null
var _refresh_btn: Button = null
var _back_btn: Button = null
var _scroll: ScrollContainer = null
var _list_vbox: VBoxContainer = null
var _card_by_tag: Dictionary = {}

func _ready() -> void:
	visible = false
	top_level = true
	z_index = 115
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_cache()
	_build_ui()

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)

	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 10)
	root_margin.add_theme_constant_override("margin_right", 10)
	root_margin.add_theme_constant_override("margin_top", 10)
	root_margin.add_theme_constant_override("margin_bottom", 10)
	add_child(root_margin)

	var outer_v: VBoxContainer = VBoxContainer.new()
	outer_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_v.add_theme_constant_override("separation", 10)
	root_margin.add_child(outer_v)

	_header_panel = PanelContainer.new()
	_header_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_v.add_child(_header_panel)

	var hdr_h: HBoxContainer = HBoxContainer.new()
	hdr_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_h.add_theme_constant_override("separation", 8)
	_header_panel.add_child(hdr_h)

	_back_btn = Button.new()
	_back_btn.text = "← Назад"
	_back_btn.focus_mode = Control.FOCUS_NONE
	_back_btn.custom_minimum_size = Vector2(0, 34)
	_back_btn.pressed.connect(close_view)
	hdr_h.add_child(_back_btn)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 1)
	hdr_h.add_child(title_v)

	_title_lbl = Label.new()
	_title_lbl.text = "📜 История обновлений (Patch Notes)"
	_title_lbl.clip_text = true
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_v.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "Релизы GitHub · только чтение"
	_sub_lbl.clip_text = true
	_sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_v.add_child(_sub_lbl)

	_refresh_btn = Button.new()
	_refresh_btn.text = "🔄"
	_refresh_btn.tooltip_text = "Обновить список релизов с GitHub"
	_refresh_btn.focus_mode = Control.FOCUS_NONE
	_refresh_btn.custom_minimum_size = Vector2(36, 34)
	_refresh_btn.pressed.connect(func(): fetch_releases(true))
	hdr_h.add_child(_refresh_btn)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.visible = false
	outer_v.add_child(_status_lbl)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_v.add_child(_scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 10)
	_scroll.add_child(_list_vbox)

	apply_theme()

func apply_theme() -> void:
	if _bg == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	_bg.color = pal["bg_canvas"]
	if _header_panel != null:
		_header_panel.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(pal["bg_panel"], pal["border"], 1, 12, 12, 8))
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", CommonStyle.heading_font_size())
		_title_lbl.add_theme_color_override("font_color", pal["text"])
	if _sub_lbl != null:
		_sub_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		_sub_lbl.add_theme_color_override("font_color", pal["text_muted"])
	if _status_lbl != null:
		_status_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
		_status_lbl.add_theme_color_override("font_color", pal["text_muted"])
	if _back_btn != null:
		CommonStyle.apply_accent_button_style(_back_btn, false, 8, 10, 4)
	if _refresh_btn != null:
		CommonStyle.apply_accent_button_style(_refresh_btn, false, 8, 8, 4)
	if is_open:
		_rebuild_list()

func open_view(highlight_from_version: String = "") -> void:
	_highlight_from_ver = highlight_from_version.strip_edges().trim_prefix("v").trim_prefix("V")
	visible = true
	is_open = true
	var top_safe: int = CommonStyle.get_top_safe_inset_ui(self)
	var parent_m: MarginContainer = _header_panel.get_parent().get_parent() as MarginContainer if _header_panel != null else null
	if parent_m != null:
		parent_m.add_theme_constant_override("margin_top", maxi(10, top_safe + 6))
	apply_theme()
	_rebuild_list()
	if _releases.is_empty():
		fetch_releases(false)
	else:
		fetch_releases(false)
	call_deferred("_scroll_to_previous_version")

func close_view() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	closed.emit()

func _input(ev: InputEvent) -> void:
	if not is_open:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if (ev as InputEventKey).keycode == KEY_ESCAPE:
			close_view()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()

func _load_cache() -> void:
	if not FileAccess.file_exists(CACHE_PATH):
		return
	var f: FileAccess = FileAccess.open(CACHE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Array:
		_releases = (parsed as Array).duplicate(true)

func _save_cache() -> void:
	var f: FileAccess = FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_releases))
		f.close()

func fetch_releases(force: bool = false) -> void:
	if _is_loading:
		return
	if not force and not _releases.is_empty():
		_set_status("Показан локальный кэш (%d релизов), проверяю GitHub..." % _releases.size())
	else:
		_set_status("⏳ Загрузка списка обновлений с GitHub...")
	_is_loading = true
	if _refresh_btn != null:
		_refresh_btn.disabled = true
	if _http != null and is_instance_valid(_http):
		_http.cancel_request()
		remove_child(_http)
		_http.queue_free()
	_http = HTTPRequest.new()
	_http.use_threads = false
	_http.timeout = 20.0
	_http.max_redirects = 6
	_http.set_tls_options(TLSOptions.client())
	add_child(_http)
	_http.request_completed.connect(_on_releases_fetched)
	var cur_v: String = str(ProjectSettings.get_setting("application/config/version", "0.8.6"))
	var hdrs: PackedStringArray = PackedStringArray([
		"User-Agent: mwai-godot-patchnotes/" + cur_v,
		"Accept: application/vnd.github+json",
		"X-GitHub-Api-Version: 2022-11-28",
		"Connection: close"
	])
	var err: Error = _http.request(RELEASES_API_URL, hdrs, HTTPClient.METHOD_GET)
	if err != OK:
		_is_loading = false
		if _refresh_btn != null:
			_refresh_btn.disabled = false
		_set_status("⚠️ Не удалось запросить GitHub (код %d)" % err)

func _on_releases_fetched(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_is_loading = false
	if _refresh_btn != null:
		_refresh_btn.disabled = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		if _releases.is_empty():
			_set_status("⚠️ Не удалось загрузить релизы с GitHub (HTTP %d). Проверьте сеть." % response_code)
		else:
			_set_status("Показан сохранённый список (%d релизов · GitHub HTTP %d)" % [_releases.size(), response_code])
		var logger: Node = get_node_or_null("/root/AppLogger")
		if logger != null and logger.has_method("log_event"):
			logger.call("log_event", "background", "WARN", "Не удалось загрузить Patch Notes с GitHub", "result=%d HTTP=%d" % [result, response_code])
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Array):
		_set_status("⚠️ Некорректный ответ GitHub API")
		return
	var cleaned: Array = []
	for item_v in (parsed as Array):
		if not (item_v is Dictionary):
			continue
		var d: Dictionary = item_v as Dictionary
		if bool(d.get("draft", false)):
			continue
		cleaned.append({
			"tag": str(d.get("tag_name", "")).strip_edges(),
			"name": str(d.get("name", d.get("tag_name", ""))).strip_edges(),
			"published_at": str(d.get("published_at", "")).substr(0, 10),
			"body": str(d.get("body", "")).strip_edges(),
			"html_url": str(d.get("html_url", "")).strip_edges(),
			"prerelease": bool(d.get("prerelease", false))
		})
	if not cleaned.is_empty():
		_releases = cleaned
		_save_cache()
	_set_status("Загружено релизов с GitHub: %d" % _releases.size())
	if is_open:
		_rebuild_list()
		call_deferred("_scroll_to_previous_version")

func _set_status(msg: String) -> void:
	_status_text = msg
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.visible = msg != ""

func _compare_ver(a: String, b: String) -> int:
	var pa: Array[int] = _parse_ver(a)
	var pb: Array[int] = _parse_ver(b)
	for i in range(3):
		if pa[i] > pb[i]:
			return 1
		if pa[i] < pb[i]:
			return -1
	return 0

func _parse_ver(raw: String) -> Array[int]:
	var clean: String = raw.strip_edges().trim_prefix("v").trim_prefix("V")
	if clean.find("-") != -1:
		clean = clean.split("-")[0]
	var parts: PackedStringArray = clean.split(".")
	var out: Array[int] = [0, 0, 0]
	for i in range(mini(3, parts.size())):
		out[i] = maxi(0, int(parts[i]))
	return out

func _rebuild_list() -> void:
	if _list_vbox == null:
		return
	for ch in _list_vbox.get_children():
		_list_vbox.remove_child(ch)
		ch.queue_free()
	_card_by_tag.clear()

	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var cur_ver: String = str(ProjectSettings.get_setting("application/config/version", "0.8.6")).strip_edges().trim_prefix("v")
	var accent: Color = pal["accent"]
	var green_c: Color = Color("#22c55e") if dark else Color("#15803d")
	var amber_c: Color = Color("#f59e0b") if dark else Color("#b45309")
	var base_fs: int = maxi(13, ThemeManager.last_font_size - 1)

	if _sub_lbl != null:
		if _highlight_from_ver != "":
			_sub_lbl.text = "Обновлено с v%s → v%s · прокручено к прошлой версии" % [_highlight_from_ver, cur_ver]
		else:
			_sub_lbl.text = "Текущая версия: v%s · релизы GitHub (только чтение)" % cur_ver

	if _releases.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "Список релизов пока пуст. Нажмите 🔄, чтобы загрузить описания обновлений с GitHub."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", base_fs)
		empty_lbl.add_theme_color_override("font_color", pal["text_muted"])
		_list_vbox.add_child(empty_lbl)
		return

	# GitHub returns newest first; show older-to-newer when jumping from a previous version?
	# Keeping newest-first is standard, OR auto-scrolling directly to the previously installed release card!
	for rel_v in _releases:
		if not (rel_v is Dictionary):
			continue
		var rel: Dictionary = rel_v as Dictionary
		var tag: String = str(rel.get("tag", "")).strip_edges()
		var clean_tag: String = tag.trim_prefix("v").trim_prefix("V")
		var r_date: String = str(rel.get("published_at", "")).strip_edges()
		var r_body: String = str(rel.get("body", "")).strip_edges()
		var r_url: String = str(rel.get("html_url", "")).strip_edges()

		var is_cur: bool = (clean_tag != "" and _compare_ver(clean_tag, cur_ver) == 0)
		var is_prev_installed: bool = (_highlight_from_ver != "" and clean_tag != "" and _compare_ver(clean_tag, _highlight_from_ver) == 0)
		var is_new_since_prev: bool = (_highlight_from_ver != "" and clean_tag != "" and _compare_ver(clean_tag, _highlight_from_ver) > 0)

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bd_col: Color = pal["border"]
		var bg_col: Color = pal["bg_panel"]
		var bw: int = 1
		if is_cur:
			bd_col = accent
			bw = 2
		elif is_prev_installed:
			bd_col = amber_c
			bw = 2
		elif is_new_since_prev:
			bd_col = Color(green_c.r, green_c.g, green_c.b, 0.72)
		card.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(bg_col, bd_col, bw, 12, 14, 12))
		_list_vbox.add_child(card)
		_card_by_tag[clean_tag] = card

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var hdr_flow: HFlowContainer = HFlowContainer.new()
		hdr_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr_flow.add_theme_constant_override("h_separation", 8)
		hdr_flow.add_theme_constant_override("v_separation", 4)
		vb.add_child(hdr_flow)

		var ver_lbl: Label = Label.new()
		ver_lbl.text = tag if tag != "" else str(rel.get("name", "Release"))
		ver_lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(2, 15))
		ver_lbl.add_theme_color_override("font_color", accent if is_cur else pal["text"])
		hdr_flow.add_child(ver_lbl)

		if r_date != "":
			var dt_lbl: Label = Label.new()
			dt_lbl.text = r_date
			dt_lbl.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
			dt_lbl.add_theme_color_override("font_color", pal["text_muted"])
			hdr_flow.add_child(dt_lbl)

		if is_cur:
			var cur_badge: Label = Label.new()
			cur_badge.text = "● Текущая версия"
			cur_badge.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
			cur_badge.add_theme_color_override("font_color", accent)
			hdr_flow.add_child(cur_badge)
		elif is_prev_installed:
			var prev_badge: Label = Label.new()
			prev_badge.text = "← Была установлена ранее"
			prev_badge.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
			prev_badge.add_theme_color_override("font_color", amber_c)
			hdr_flow.add_child(prev_badge)
		elif is_new_since_prev:
			var new_badge: Label = Label.new()
			new_badge.text = "★ Новое"
			new_badge.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
			new_badge.add_theme_color_override("font_color", green_c)
			hdr_flow.add_child(new_badge)

		if r_url != "":
			var gh_btn: Button = Button.new()
			gh_btn.text = "GitHub ↗"
			gh_btn.flat = true
			gh_btn.focus_mode = Control.FOCUS_NONE
			gh_btn.add_theme_font_size_override("font_size", CommonStyle.caption_font_size())
			gh_btn.add_theme_color_override("font_color", accent)
			gh_btn.pressed.connect(func(): OS.shell_open(r_url))
			hdr_flow.add_child(gh_btn)

		var rtl: RichTextLabel = RichTextLabel.new()
		rtl.bbcode_enabled = true
		rtl.fit_content = true
		rtl.scroll_active = false
		rtl.selection_enabled = true
		rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rtl.add_theme_font_size_override("normal_font_size", base_fs)
		rtl.add_theme_font_size_override("bold_font_size", base_fs)
		rtl.add_theme_font_size_override("italics_font_size", base_fs)
		rtl.add_theme_font_size_override("mono_font_size", maxi(12, base_fs - 1))
		rtl.add_theme_color_override("default_color", pal["text"])
		rtl.meta_clicked.connect(func(meta: Variant):
			var u: String = str(meta).strip_edges()
			if u.begins_with("https://") or u.begins_with("http://"):
				OS.shell_open(u)
		)
		rtl.text = CommonStyle.markdown_to_bbcode(r_body if r_body != "" else "_Описание отсутствует._", base_fs)
		vb.add_child(rtl)

func _scroll_to_previous_version() -> void:
	if not is_open or _scroll == null or _highlight_from_ver == "":
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_open or _scroll == null or not is_instance_valid(_scroll):
		return
	var target_card: Control = _card_by_tag.get(_highlight_from_ver, null) as Control
	if target_card == null:
		# Find exact or closest older release card
		for k in _card_by_tag.keys():
			if _compare_ver(str(k), _highlight_from_ver) <= 0:
				target_card = _card_by_tag[k] as Control
				break
	if target_card != null and is_instance_valid(target_card):
		_scroll.scroll_vertical = maxi(0, int(roundf(target_card.position.y - 12.0)))

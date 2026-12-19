class_name NarrativeManager
extends RefCounted

static var _copy_icon_light: ImageTexture = null
static var _copy_icon_dark: ImageTexture = null
static var _check_icon: ImageTexture = null
static var _re_bbcode: RegEx = null
static var _re_entity: RegEx = null
static var _re_web_num: RegEx = null
static var _re_web_hdr: RegEx = null
static var _re_web_url: RegEx = null
static var _re_live_call: RegEx = null
static var _re_live_learn: RegEx = null
static var _re_live_think: RegEx = null
static var _re_live_fence_mcp: RegEx = null
static var _re_live_fence_mcp_open: RegEx = null
static var _on_open_attachment_cb: Callable = Callable()
static var _on_open_folder_cb: Callable = Callable()
static var _on_resume_entry_cb: Callable = Callable()
static var _on_apply_generated_file_cb: Callable = Callable()

static func set_attachment_callbacks(on_open_file: Callable, on_open_folder: Callable) -> void:
	_on_open_attachment_cb = on_open_file
	_on_open_folder_cb = on_open_folder

static func set_action_callbacks(on_resume_entry: Callable, on_apply_generated_file: Callable) -> void:
	_on_resume_entry_cb = on_resume_entry
	_on_apply_generated_file_cb = on_apply_generated_file

static func _create_attachments_flow(attachments: Array, font_size: int, is_generated_section: bool = false) -> Control:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 4)
	var chip_fs: int = maxi(12, int(roundf(float(font_size) * 0.85)))
	if is_generated_section:
		var hdr: Label = Label.new()
		hdr.text = "Сгенерированные файлы (сохранены в Загрузки/mwai_playground/generated_files):"
		hdr.add_theme_font_size_override("font_size", maxi(11, chip_fs - 1))
		hdr.add_theme_color_override("font_color", pal["text_muted"])
		hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wrap.add_child(hdr)
	var flow: HFlowContainer = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 5)
	for a_var in attachments:
		if not (a_var is Dictionary):
			continue
		var a: Dictionary = a_var as Dictionary
		var fname: String = str(a.get("name", "файл"))
		var fpath: String = str(a.get("path", ""))
		var fext: String = str(a.get("ext", ""))
		var fkind: String = str(a.get("kind", "unsupported"))
		var fsz: int = int(a.get("size_bytes", 0))
		var sup: bool = bool(a.get("supported", true))
		var reason: String = str(a.get("unsupported_reason", ""))
		var is_gen: bool = is_generated_section or bool(a.get("generated", false))
		var chip_panel: PanelContainer = PanelContainer.new()
		var accent_c: Color = pal["accent"]
		var warn_c: Color = Color("#f59e0b") if dark else Color("#b45309")
		var gen_c: Color = Color("#22c55e") if dark else Color("#15803d")
		var bd_col: Color = (Color(gen_c.r, gen_c.g, gen_c.b, 0.52) if is_gen else (Color(warn_c.r, warn_c.g, warn_c.b, 0.58) if not sup else pal["border"]))
		var bg_col: Color = (Color(gen_c.r, gen_c.g, gen_c.b, 0.12) if is_gen else (Color(warn_c.r, warn_c.g, warn_c.b, 0.12) if not sup else pal["bg_subtle"]))
		var sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(bg_col, bd_col, 1, 8, 6, 4)
		chip_panel.add_theme_stylebox_override("panel", sb)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var open_btn: Button = Button.new()
		open_btn.flat = true
		open_btn.focus_mode = Control.FOCUS_NONE
		open_btn.add_theme_font_size_override("font_size", chip_fs)
		var sz_s: String = FileAttachmentManager.format_size(fsz) if fsz > 0 else ""
		var label_txt: String = fname + ((" · " + sz_s) if sz_s != "" else "")
		if not sup:
			label_txt += " · вне контекста"
		open_btn.text = label_txt
		var fg_c: Color = gen_c if is_gen else (warn_c if not sup else pal["text"])
		open_btn.add_theme_color_override("font_color", fg_c)
		open_btn.add_theme_color_override("font_hover_color", accent_c)
		open_btn.add_theme_color_override("font_pressed_color", accent_c)
		var icon_k: String = "file_generated" if is_gen else IconManager.get_icon_for_file_kind(fkind, sup, fext)
		IconManager.apply_button_icon(open_btn, icon_k, 15, fg_c)
		var is_img_att: bool = FileAttachmentManager.is_image_attachment(a)
		var tip: String = ("Просмотр изображения (вид для модели): " if is_img_att else "Открыть файл: ") + (fpath if fpath != "" else fname)
		if not sup and reason != "":
			tip = reason + "\n" + tip
		open_btn.tooltip_text = tip
		var a_cap: Dictionary = a.duplicate(false)
		var p_cap: String = fpath
		open_btn.pressed.connect(func():
			if _on_open_attachment_cb.is_valid():
				_on_open_attachment_cb.call(a_cap)
			else:
				FileAttachmentManager.open_attachment_file(p_cap)
		)
		row.add_child(open_btn)
		var f_diff_stats: String = str(a.get("diff_stats", "")).strip_edges()
		var f_diff_txt: String = str(a.get("diff", "")).strip_edges()
		var f_src_path: String = str(a.get("source_path", "")).strip_edges()
		var f_src_name: String = str(a.get("source_name", fname)).strip_edges()
		if is_gen and f_diff_stats != "":
			var ds_lbl: Label = Label.new()
			ds_lbl.text = f_diff_stats
			ds_lbl.add_theme_font_size_override("font_size", maxi(11, chip_fs - 1))
			ds_lbl.add_theme_color_override("font_color", accent_c)
			ds_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(ds_lbl)
		if is_gen and f_diff_txt != "":
			var diff_btn: Button = Button.new()
			diff_btn.focus_mode = Control.FOCUS_NONE
			diff_btn.text = "± Diff"
			diff_btn.tooltip_text = "Показать / скрыть изменения файла"
			diff_btn.add_theme_font_size_override("font_size", maxi(11, chip_fs - 1))
			_apply_compact_action_btn_style(diff_btn, pal, 6, 2)
			var diff_holder: VBoxContainer = VBoxContainer.new()
			diff_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			diff_holder.visible = false
			var d_txt_cap: String = f_diff_txt
			var d_fs_cap: int = font_size
			diff_btn.pressed.connect(func():
				if not diff_holder.visible and diff_holder.get_child_count() == 0:
					diff_holder.add_child(_create_code_block_panel(d_txt_cap, "diff", maxi(12, d_fs_cap - 1), Callable()))
				diff_holder.visible = not diff_holder.visible
				diff_btn.text = "▲ Diff" if diff_holder.visible else "± Diff"
			)
			row.add_child(diff_btn)
			wrap.add_child(diff_holder)
		if is_gen and f_src_path != "":
			var apply_btn: Button = Button.new()
			apply_btn.focus_mode = Control.FOCUS_NONE
			var already_applied: bool = bool(a.get("applied_to_source", false))
			apply_btn.text = "✓ Исходный обновлён" if already_applied else "💾 Заменить исходный"
			apply_btn.tooltip_text = "Перезаписать исходный файл: " + f_src_path
			apply_btn.add_theme_font_size_override("font_size", maxi(11, chip_fs - 1))
			_apply_compact_action_btn_style(apply_btn, pal, 7, 2)
			var a_ref: Dictionary = a
			apply_btn.pressed.connect(func():
				if _on_apply_generated_file_cb.is_valid():
					_on_apply_generated_file_cb.call(a_ref, apply_btn)
				else:
					var res: Dictionary = FileAttachmentManager.apply_generated_file_to_source(a_ref)
					if bool(res.get("ok", false)) and is_instance_valid(apply_btn):
						a_ref["applied_to_source"] = true
						apply_btn.text = "✓ Исходный обновлён"
			)
			row.add_child(apply_btn)
		if is_gen and fpath != "":
			var fld_btn: Button = Button.new()
			fld_btn.flat = true
			fld_btn.focus_mode = Control.FOCUS_NONE
			fld_btn.text = ""
			fld_btn.tooltip_text = "Открыть папку с файлом (" + f_src_name + ")"
			fld_btn.custom_minimum_size = Vector2(24, 24)
			IconManager.apply_button_icon(fld_btn, "folder", 14, pal["text_muted"])
			fld_btn.pressed.connect(func():
				if _on_open_folder_cb.is_valid():
					_on_open_folder_cb.call(p_cap)
				else:
					FileAttachmentManager.open_containing_folder(p_cap)
			)
			row.add_child(fld_btn)
		chip_panel.add_child(row)
		flow.add_child(chip_panel)
	wrap.add_child(flow)
	wrap.move_child(flow, 1 if is_generated_section else 0)
	return wrap

static func _ensure_assets() -> void:
	if _re_bbcode == null:
		_re_bbcode = RegEx.create_from_string("\\[/?(?:b|i|u|s|code|color|font_size|url|center|left|right|fill|indent|table|cell|img)[^\\]]*\\]")
	if _re_entity == null:
		_re_entity = RegEx.create_from_string("(?i)(?:\\[|<)(?:предмет|item|вещь|находка|локация|место|place|персонаж|npc|перс|важно|опасность|danger|секрет|clue)\\s*:\\s*([^\\]>]+)(?:\\]|>)")
	if _copy_icon_light == null:
		_copy_icon_light = _build_copy_icon(Color("#475569"))
	if _copy_icon_dark == null:
		_copy_icon_dark = _build_copy_icon(Color("#94A3B8"))
	if _check_icon == null:
		_check_icon = _build_check_icon(Color("#10B981"))

static func _build_copy_icon(col: Color) -> ImageTexture:
	var img: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Задний лист (смещён влево-вверх)
	for x in range(2, 11):
		img.set_pixel(x, 2, col)
	for y in range(2, 11):
		img.set_pixel(2, y, col)
	img.set_pixel(10, 3, col)
	img.set_pixel(3, 10, col)
	# Передний лист (прямоугольник 5..13 x 5..13)
	for x in range(5, 14):
		img.set_pixel(x, 5, col)
		img.set_pixel(x, 13, col)
	for y in range(5, 14):
		img.set_pixel(5, y, col)
		img.set_pixel(13, y, col)
	return ImageTexture.create_from_image(img)

static func _build_check_icon(col: Color) -> ImageTexture:
	var img: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pts: Array[Vector2i] = [
		Vector2i(3, 8), Vector2i(4, 9), Vector2i(5, 10), Vector2i(6, 11),
		Vector2i(7, 10), Vector2i(8, 9), Vector2i(9, 8), Vector2i(10, 7),
		Vector2i(11, 6), Vector2i(12, 5), Vector2i(13, 4)
	]
	for pt in pts:
		img.set_pixel(pt.x, pt.y, col)
		if pt.y + 1 < 16:
			img.set_pixel(pt.x, pt.y + 1, col)
	return ImageTexture.create_from_image(img)

static func clean_text_for_copy(raw: String) -> String:
	_ensure_assets()
	var cleaned: String = _re_entity.sub(raw, "$1", true)
	cleaned = _re_bbcode.sub(cleaned, "", true)
	return cleaned.strip_edges()

static func _apply_compact_action_btn_style(btn: Button, pal: Dictionary, pad_x: int = 8, pad_y: int = 3) -> void:
	btn.clip_text = false
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP

	var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
	normal_sb.bg_color = Color(0, 0, 0, 0)
	normal_sb.border_color = pal["border"]
	normal_sb.set_border_width_all(1)
	normal_sb.set_corner_radius_all(6)
	normal_sb.content_margin_left = pad_x
	normal_sb.content_margin_right = pad_x
	normal_sb.content_margin_top = pad_y
	normal_sb.content_margin_bottom = pad_y

	var hover_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = pal["bg_subtle"]
	hover_sb.border_color = pal["accent"]

	var pressed_sb: StyleBoxFlat = hover_sb.duplicate() as StyleBoxFlat
	pressed_sb.bg_color = pal["bg_hover"]

	var focus_sb: StyleBoxFlat = hover_sb.duplicate() as StyleBoxFlat
	focus_sb.bg_color = Color(0, 0, 0, 0)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)
	btn.add_theme_color_override("font_color", pal["text_muted"])
	btn.add_theme_color_override("font_hover_color", pal["text"])
	btn.add_theme_color_override("font_pressed_color", pal["accent"])

static func build_entry_full_context(e: Dictionary, is_user_msg: bool) -> String:
	var parts: Array[String] = []
	if is_user_msg:
		var uts: String = str(e.get("user_timestamp", e.get("timestamp", ""))).strip_edges()
		var u_role_h: String = "⚙️ Система" if bool(e.get("is_system_trigger", false)) else "Пользователь"
		var hdr: String = "=== " + u_role_h + ((" · " + uts) if uts != "" else "") + " ==="
		parts.append(hdr)
		parts.append(clean_text_for_copy(str(e.get("action", ""))))
		return "\n".join(parts).strip_edges()

	var ats: String = str(e.get("timestamp", "")).strip_edges()
	parts.append("=== Ассистент" + ((" · " + ats) if ats != "" else "") + " ===")
	var issue_ctx_s: String = str(e.get("step_issue_label", "")).strip_edges()
	if issue_ctx_s != "":
		parts.append("Статус шага: " + issue_ctx_s)
	var saved_model: String = str(e.get("model", "")).strip_edges()
	var saved_addr: String = str(e.get("address", "")).strip_edges()
	var stats_var: Variant = e.get("stats", {})
	if saved_model != "" or (stats_var is Dictionary and (stats_var as Dictionary).size() > 0):
		var addr_p: String = (" (" + saved_addr + ")") if saved_addr != "" else ""
		var st: Dictionary = stats_var if stats_var is Dictionary else {}
		var st_cont: int = int(st.get("content_tokens", 0))
		var st_th: int = int(st.get("thinking_tokens", 0))
		var st_tot: int = int(st.get("total_tokens", st_cont + st_th))
		var st_tm: float = float(st.get("total_time", st.get("content_time", 0.0)))
		var tok_s: String = "%d tok (ответ %d + мысли %d)" % [st_tot, st_cont, st_th] if st_th > 0 else "%d tok" % st_tot
		var st_tps: float = float(st.get("tok_per_sec", 0.0))
		var st_gen_t: float = float(st.get("gen_time", 0.0))
		if st_tps <= 0.05 and st_gen_t > 0.05 and st_tot > 0:
			st_tps = float(st_tot) / st_gen_t
		var tps_p: String = (" · %.1f tok/s" % st_tps) if st_tps > 0.05 else ""
		parts.append("Модель: %s%s | %.1fs | %s%s" % [saved_model, addr_p, st_tm, tok_s, tps_p])

	var mcp_calls_var: Variant = e.get("mcp_calls", [])
	if mcp_calls_var is Array and (mcp_calls_var as Array).size() > 0:
		parts.append("\n--- Вызовы MCP / API ---")
		for mc_var in (mcp_calls_var as Array):
			if not (mc_var is Dictionary):
				continue
			var mc: Dictionary = mc_var
			var s_name: String = str(mc.get("server_name", "MCP"))
			var t_name: String = str(mc.get("tool_name", "tool"))
			var st_txt: String = "Ошибка" if bool(mc.get("is_error", false)) else "OK"
			var ms: int = int(mc.get("elapsed_ms", 0))
			var ms_p: String = (" · %d мс" % ms) if ms > 0 else ""
			parts.append("\n[%s → %s] · %s%s" % [s_name, t_name, st_txt, ms_p])
			var args_v: Variant = mc.get("arguments", {})
			var req_s: String = JSON.stringify(args_v, "  ") if (args_v is Dictionary or args_v is Array) else str(args_v)
			parts.append("Запрос (JSON):\n" + (req_s if req_s.strip_edges() != "" else "{}"))
			var out_s: String = str(mc.get("output", "")).strip_edges()
			parts.append("Ответ:\n" + (out_s if out_s != "" else "(пустой ответ)"))

	var thinking_str: String = str(e.get("thinking", "")).strip_edges()
	if thinking_str != "":
		parts.append("\n--- Размышления модели ---\n" + thinking_str)

	var raw_narr: String = str(e.get("narrative", "")).strip_edges()
	parts.append("\n--- Ответ ---\n" + clean_text_for_copy(raw_narr))
	return "\n".join(parts).strip_edges()

static func _create_copy_icon_button(text_to_copy: String, on_copy_text: Callable) -> Button:
	_ensure_assets()
	var pal: Dictionary = ThemeManager.get_palette()
	var btn: Button = Button.new()
	btn.text = ""
	btn.icon = _copy_icon_dark if ThemeManager.is_dark() else _copy_icon_light
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.custom_minimum_size = ChatStyle.ACTION_ICON_SIZE
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.tooltip_text = "Копировать текст сообщения"
	_apply_compact_action_btn_style(btn, pal, 4, 4)

	btn.pressed.connect(func():
		var plain: String = clean_text_for_copy(text_to_copy)
		DisplayServer.clipboard_set(plain)
		btn.icon = _check_icon
		if on_copy_text.is_valid():
			on_copy_text.call(plain)
		var tree: SceneTree = btn.get_tree()
		if tree != null:
			await tree.create_timer(1.4).timeout
			if is_instance_valid(btn):
				btn.icon = _copy_icon_dark if ThemeManager.is_dark() else _copy_icon_light
	)
	return btn

static func _style_context_status_button(btn: Button, in_ctx: bool) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var dark: bool = ThemeManager.is_dark()
	btn.text = "✓" if in_ctx else "✕"
	btn.tooltip_text = "Включено в контекст ИИ — нажмите, чтобы исключить из контекста" if in_ctx else "Исключено из контекста ИИ — нажмите, чтобы включить в контекст"
	var fg: Color = (Color("#22c55e") if dark else Color("#15803d")) if in_ctx else (Color("#f87171") if dark else Color("#dc2626"))
	var bg_a: float = (0.16 if dark else 0.13) if in_ctx else (0.16 if dark else 0.12)
	var bd_a: float = 0.52 if dark else 0.48
	var norm_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(fg.r, fg.g, fg.b, bg_a), Color(fg.r, fg.g, fg.b, bd_a), 1, 7, 6, 2)
	var hov_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(fg.r, fg.g, fg.b, bg_a + 0.10), fg, 1, 7, 6, 2)
	btn.add_theme_stylebox_override("normal", norm_sb)
	btn.add_theme_stylebox_override("hover", hov_sb)
	btn.add_theme_stylebox_override("pressed", hov_sb)
	btn.add_theme_stylebox_override("focus", norm_sb)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)

static func _create_context_status_button(in_ctx: bool, font_size: int, entry_idx_or_box: Variant, is_user_msg: bool, on_toggle_context: Callable) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(30, 28)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", maxi(14, int(roundf(float(font_size) * 0.92))))
	_style_context_status_button(btn, in_ctx)
	btn.pressed.connect(func():
		if on_toggle_context.is_valid():
			var cur_idx: int = int((entry_idx_or_box as Dictionary).get("i", -1)) if entry_idx_or_box is Dictionary else int(entry_idx_or_box)
			if cur_idx >= 0:
				on_toggle_context.call(cur_idx, is_user_msg)
	)
	return btn

static func _style_temp_context_button(btn: Button, in_temp: bool) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var dark: bool = ThemeManager.is_dark()
	var pal: Dictionary = ThemeManager.get_palette()
	btn.text = "⏳" if in_temp else "⏱️"
	btn.tooltip_text = "Во временном контексте — нажмите, чтобы убрать из временного контекста" if in_temp else "Добавить сообщение во временный контекст"
	var fg: Color = (Color("#f59e0b") if dark else Color("#b45309")) if in_temp else pal["text_muted"]
	var bg_c: Color = Color(fg.r, fg.g, fg.b, 0.18 if dark else 0.14) if in_temp else Color(pal["bg_subtle"].r, pal["bg_subtle"].g, pal["bg_subtle"].b, 0.55)
	var bd_c: Color = Color(fg.r, fg.g, fg.b, 0.56 if dark else 0.50) if in_temp else Color(pal["border"].r, pal["border"].g, pal["border"].b, 0.65)
	var norm_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(bg_c, bd_c, 1, 7, 5, 2)
	var hov_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(fg.r, fg.g, fg.b, 0.26 if dark else 0.20), fg, 1, 7, 5, 2)
	btn.add_theme_stylebox_override("normal", norm_sb)
	btn.add_theme_stylebox_override("hover", hov_sb)
	btn.add_theme_stylebox_override("pressed", hov_sb)
	btn.add_theme_stylebox_override("focus", norm_sb)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)

static func _create_temp_context_button(in_temp: bool, font_size: int, entry_idx_or_box: Variant, is_user_msg: bool, on_toggle_temp_context: Callable) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(30, 28)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(font_size) * 0.88))))
	_style_temp_context_button(btn, in_temp)
	btn.pressed.connect(func():
		if on_toggle_temp_context.is_valid():
			var cur_idx: int = int((entry_idx_or_box as Dictionary).get("i", -1)) if entry_idx_or_box is Dictionary else int(entry_idx_or_box)
			if cur_idx >= 0:
				on_toggle_temp_context.call(cur_idx, is_user_msg)
	)
	return btn

static func _apply_card_context_border(panel: PanelContainer, is_user: bool, in_ctx: bool, in_temp: bool, is_summary: bool) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var muted_col: Color = pal["text_muted"]
	var accent_col: Color = pal["accent"]
	var sb: StyleBoxFlat = _make_message_card_style(is_user)
	if is_summary and not is_user:
		sb.border_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.55)
	elif in_temp:
		var tmp_c: Color = Color("#f59e0b") if ThemeManager.is_dark() else Color("#d97706")
		sb.border_color = Color(tmp_c.r, tmp_c.g, tmp_c.b, 0.62)
	elif not in_ctx:
		sb.border_color = Color(muted_col.r, muted_col.g, muted_col.b, 0.35 if is_user else 0.30)
	panel.add_theme_stylebox_override("panel", sb)

static func update_message_context_visuals(ui: Dictionary, entry_idx: int, e: Dictionary) -> void:
	if not ui.has("msg_card_refs") or not (ui["msg_card_refs"] is Dictionary):
		return
	var refs_map: Dictionary = ui["msg_card_refs"]
	if not refs_map.has(entry_idx) or not (refs_map[entry_idx] is Dictionary):
		return
	var ref: Dictionary = refs_map[entry_idx]
	var u_in_ctx: bool = bool(e.get("user_in_context", true))
	var u_in_tmp: bool = bool(e.get("user_temp_context", false))
	var a_in_ctx: bool = bool(e.get("assistant_in_context", true))
	var a_in_tmp: bool = bool(e.get("assistant_temp_context", false))
	var is_summary: bool = bool(e.get("is_summary", false))
	if ref.has("user_panel") and ref["user_panel"] is PanelContainer:
		_apply_card_context_border(ref["user_panel"] as PanelContainer, true, u_in_ctx, u_in_tmp, false)
	if ref.has("user_ctx_btn") and ref["user_ctx_btn"] is Button:
		_style_context_status_button(ref["user_ctx_btn"] as Button, u_in_ctx)
	if ref.has("user_tmp_btn") and ref["user_tmp_btn"] is Button:
		_style_temp_context_button(ref["user_tmp_btn"] as Button, u_in_tmp)
	if ref.has("asst_panel") and ref["asst_panel"] is PanelContainer:
		_apply_card_context_border(ref["asst_panel"] as PanelContainer, false, a_in_ctx, a_in_tmp, is_summary)
	if ref.has("asst_ctx_btn") and ref["asst_ctx_btn"] is Button:
		_style_context_status_button(ref["asst_ctx_btn"] as Button, a_in_ctx)
	if ref.has("asst_tmp_btn") and ref["asst_tmp_btn"] is Button:
		_style_temp_context_button(ref["asst_tmp_btn"] as Button, a_in_tmp)

static func update_all_context_visuals(ui: Dictionary, log_arr: Array) -> void:
	if not ui.has("msg_card_refs") or not (ui["msg_card_refs"] is Dictionary):
		return
	for i in range(log_arr.size()):
		if log_arr[i] is Dictionary:
			update_message_context_visuals(ui, i, log_arr[i] as Dictionary)

static func _create_copy_context_button(context_or_entry: Variant, font_size: int, on_copy_text: Callable, is_user_msg: bool = false) -> Button:
	var pal: Dictionary = ThemeManager.get_palette()
	var btn: Button = Button.new()
	btn.text = "📑 Контекст"
	btn.custom_minimum_size = Vector2(0, 28)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.tooltip_text = "Копировать весь контекст сообщения (MCP/API, размышления, ответ и метаданные)"
	btn.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(font_size) * 0.84))))
	_apply_compact_action_btn_style(btn, pal, 8, 3)

	var src_capture: Variant = context_or_entry
	var user_flag: bool = is_user_msg
	btn.pressed.connect(func():
		var ctx_str: String = build_entry_full_context(src_capture as Dictionary, user_flag) if (src_capture is Dictionary) else str(src_capture)
		DisplayServer.clipboard_set(ctx_str)
		btn.text = "✓ Скопировано"
		if on_copy_text.is_valid():
			on_copy_text.call(ctx_str)
		var tree: SceneTree = btn.get_tree()
		if tree != null:
			await tree.create_timer(1.4).timeout
			if is_instance_valid(btn):
				btn.text = "📑 Контекст"
	)
	return btn

static func _on_rich_meta_clicked(meta: Variant) -> void:
	var url_s: String = str(meta).strip_edges()
	if url_s.begins_with("https://") or url_s.begins_with("http://"):
		OS.shell_open(url_s)
	elif url_s.to_lower().begins_with("www."):
		OS.shell_open("https://" + url_s)

static func _sanitize_chat_legacy_bbcode(raw_text: String) -> String:
	if raw_text == "" or raw_text.find("[color=") == -1:
		return raw_text
	var lines: PackedStringArray = raw_text.replace("\r\n", "\n").split("\n")
	var out: Array[String] = []
	var in_code: bool = false
	var re_legacy_open: RegEx = RegEx.create_from_string("(?i)\\[color=#[0-9a-f]{3,8}\\]")
	for ln in lines:
		var tr: String = ln.strip_edges()
		if not in_code and tr.begins_with("```"):
			in_code = true
			out.append(ln)
			continue
		if in_code and tr == "```":
			in_code = false
			out.append(ln)
			continue
		if in_code:
			out.append(ln)
		else:
			var cleaned_ln: String = re_legacy_open.sub(ln, "", true)
			if cleaned_ln != ln or cleaned_ln.find("[/color]") != -1:
				cleaned_ln = cleaned_ln.replace("[/color]", "")
			out.append(cleaned_ln)
	return "\n".join(out)

static func _parse_md_table_cells(line: String) -> PackedStringArray:
	var s: String = line.strip_edges()
	var has_trailing_esc: bool = s.ends_with("\\|")
	var safe: String = s.replace("\\|", "%%MWPIPE%%")
	if safe.begins_with("|"):
		safe = safe.substr(1)
	if not has_trailing_esc and safe.ends_with("|"):
		safe = safe.substr(0, safe.length() - 1)
	var raw_parts: PackedStringArray = safe.split("|")
	var out: PackedStringArray = PackedStringArray()
	for rp in raw_parts:
		out.append(rp.strip_edges().replace("%%MWPIPE%%", "|"))
	return out

static func _is_md_table_row_candidate(line: String) -> bool:
	var t: String = line.strip_edges()
	if t == "" or not t.contains("|"):
		return false
	if t.begins_with("```") or t.begins_with(">"):
		return false
	return true

static func _is_md_table_sep_line(line: String) -> bool:
	var t: String = line.strip_edges()
	if t == "" or not t.contains("|") or not t.contains("-"):
		return false
	var cells: PackedStringArray = _parse_md_table_cells(t)
	if cells.is_empty():
		return false
	if not t.begins_with("|") and cells.size() < 2:
		return false
	for c in cells:
		var cs: String = c.strip_edges()
		if cs.begins_with(":"):
			cs = cs.substr(1)
		if cs.ends_with(":"):
			cs = cs.substr(0, cs.length() - 1)
		if cs.length() < 2:
			return false
		for ci in range(cs.length()):
			if cs.substr(ci, 1) != "-":
				return false
	return true

static func _parse_md_table_aligns(sep_line: String, col_count: int) -> Array[int]:
	var aligns: Array[int] = []
	var cells: PackedStringArray = _parse_md_table_cells(sep_line)
	for i in range(col_count):
		var al: int = HORIZONTAL_ALIGNMENT_LEFT
		if i < cells.size():
			var cs: String = cells[i].strip_edges()
			var lc: bool = cs.begins_with(":")
			var rc: bool = cs.ends_with(":")
			if lc and rc:
				al = HORIZONTAL_ALIGNMENT_CENTER
			elif rc:
				al = HORIZONTAL_ALIGNMENT_RIGHT
		aligns.append(al)
	return aligns

static func _flush_prose_with_tables(lines_arr: Array[String], segments: Array[Dictionary]) -> void:
	if lines_arr.is_empty():
		return
	var prose_buf: Array[String] = []
	var i: int = 0
	var n: int = lines_arr.size()
	while i < n:
		if i + 1 < n and _is_md_table_row_candidate(lines_arr[i]) and _is_md_table_sep_line(lines_arr[i + 1]):
			if not prose_buf.is_empty():
				segments.append({"type": "prose", "content": "\n".join(prose_buf)})
				prose_buf.clear()
			var hdr_cells: PackedStringArray = _parse_md_table_cells(lines_arr[i])
			var sep_cells: PackedStringArray = _parse_md_table_cells(lines_arr[i + 1])
			var col_cnt: int = maxi(1, maxi(hdr_cells.size(), sep_cells.size()))
			while hdr_cells.size() < col_cnt:
				hdr_cells.append("")
			var aligns: Array[int] = _parse_md_table_aligns(lines_arr[i + 1], col_cnt)
			var raw_lines: Array[String] = [lines_arr[i], lines_arr[i + 1]]
			var rows: Array = []
			var rj: int = i + 2
			while rj < n:
				var rln: String = lines_arr[rj]
				if rln.strip_edges() == "" or not _is_md_table_row_candidate(rln):
					break
				if rj + 1 < n and _is_md_table_sep_line(lines_arr[rj + 1]):
					break
				var rcells: PackedStringArray = _parse_md_table_cells(rln)
				while rcells.size() < col_cnt:
					rcells.append("")
				if rcells.size() > col_cnt:
					rcells.resize(col_cnt)
				rows.append(rcells)
				raw_lines.append(rln)
				rj += 1
			segments.append({
				"type": "table",
				"headers": hdr_cells,
				"aligns": aligns,
				"rows": rows,
				"raw": "\n".join(raw_lines)
			})
			i = rj
			continue
		prose_buf.append(lines_arr[i])
		i += 1
	if not prose_buf.is_empty():
		segments.append({"type": "prose", "content": "\n".join(prose_buf)})

static func _split_markdown_segments(raw_text: String) -> Array[Dictionary]:
	var segments: Array[Dictionary] = []
	var lines: PackedStringArray = raw_text.replace("\r\n", "\n").split("\n")
	var in_code: bool = false
	var code_lang: String = ""
	var buf: Array[String] = []
	for ln in lines:
		var trimmed: String = ln.strip_edges()
		if not in_code and trimmed.begins_with("```"):
			_flush_prose_with_tables(buf, segments)
			buf.clear()
			in_code = true
			code_lang = trimmed.substr(3).strip_edges()
			continue
		if in_code and trimmed == "```":
			segments.append({"type": "code", "lang": code_lang, "content": "\n".join(buf)})
			buf.clear()
			in_code = false
			code_lang = ""
			continue
		buf.append(ln)
	if not buf.is_empty():
		if in_code:
			segments.append({"type": "code", "lang": code_lang, "content": "\n".join(buf)})
		else:
			_flush_prose_with_tables(buf, segments)
	return segments

static func _estimate_md_cell_visible_len(raw_cell: String) -> int:
	var s: String = raw_cell.strip_edges()
	var re_lnk: RegEx = RegEx.create_from_string("\\[([^\\]]+)\\]\\([^)]+\\)")
	s = re_lnk.sub(s, "$1", true)
	s = s.replace("`", "").replace("**", "").replace("~~", "")
	return s.length()

static func _create_table_block_panel(seg: Dictionary, font_size: int, on_copy_text: Callable = Callable()) -> PanelContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var headers: PackedStringArray = seg.get("headers", PackedStringArray())
	var aligns_v: Variant = seg.get("aligns", [])
	var aligns: Array = aligns_v if aligns_v is Array else []
	var rows_v: Variant = seg.get("rows", [])
	var rows: Array = rows_v if rows_v is Array else []
	var col_cnt: int = maxi(1, headers.size())
	var row_cnt: int = rows.size()
	var cell_fs: int = maxi(13, int(roundf(float(font_size) * 0.92)))
	var hdr_fs: int = maxi(12, int(roundf(float(font_size) * 0.80)))

	var outer: PanelContainer = PanelContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.custom_minimum_size = Vector2(0, 0)
	outer.clip_contents = true
	var outer_sb: StyleBoxFlat = StyleBoxFlat.new()
	outer_sb.bg_color = Color("#0b1121") if dark else Color("#f8fafc")
	outer_sb.border_color = pal["border"]
	outer_sb.set_border_width_all(1)
	outer_sb.set_corner_radius_all(8)
	outer_sb.content_margin_left = 8
	outer_sb.content_margin_right = 8
	outer_sb.content_margin_top = 6
	outer_sb.content_margin_bottom = 8
	outer.add_theme_stylebox_override("panel", outer_sb)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 5)
	outer.add_child(vbox)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_theme_constant_override("separation", 8)
	vbox.add_child(top_row)

	var tbl_lbl: Label = Label.new()
	tbl_lbl.text = "📊 Таблица · %d стлб. × %d стр." % [col_cnt, row_cnt]
	tbl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tbl_lbl.clip_text = true
	tbl_lbl.add_theme_color_override("font_color", pal["text_muted"])
	tbl_lbl.add_theme_font_size_override("font_size", hdr_fs)
	top_row.add_child(tbl_lbl)

	var copy_btn: Button = Button.new()
	copy_btn.text = "📋 Копировать"
	copy_btn.focus_mode = Control.FOCUS_NONE
	copy_btn.custom_minimum_size = Vector2(0, 24)
	copy_btn.add_theme_font_size_override("font_size", hdr_fs)
	_apply_compact_action_btn_style(copy_btn, pal, 8, 2)
	var raw_capture: String = str(seg.get("raw", ""))
	copy_btn.pressed.connect(func():
		DisplayServer.clipboard_set(raw_capture)
		if is_instance_valid(copy_btn):
			copy_btn.text = "✓ Скопировано"
		if on_copy_text.is_valid():
			on_copy_text.call(raw_capture)
	)
	top_row.add_child(copy_btn)

	var col_widths: Array[float] = []
	var char_w: float = maxf(6.5, float(cell_fs) * 0.56)
	for ci in range(col_cnt):
		var max_len: int = _estimate_md_cell_visible_len(headers[ci] if ci < headers.size() else "")
		for r_var in rows:
			var rc_arr: PackedStringArray = r_var
			if ci < rc_arr.size():
				max_len = maxi(max_len, _estimate_md_cell_visible_len(rc_arr[ci]))
		col_widths.append(clampf(float(max_len) * char_w + 22.0, 68.0, 220.0))

	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 0)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.clip_contents = true
	sc.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_child(sc)

	var grid_bg: PanelContainer = PanelContainer.new()
	grid_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gbg_sb: StyleBoxFlat = StyleBoxFlat.new()
	gbg_sb.bg_color = Color(pal["border"].r, pal["border"].g, pal["border"].b, 0.72)
	gbg_sb.set_border_width_all(0)
	gbg_sb.set_corner_radius_all(6)
	gbg_sb.set_content_margin_all(1)
	grid_bg.add_theme_stylebox_override("panel", gbg_sb)
	sc.add_child(grid_bg)

	var grid: GridContainer = GridContainer.new()
	grid.columns = col_cnt
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 1)
	grid.add_theme_constant_override("v_separation", 1)
	grid_bg.add_child(grid)

	var hdr_bg_c: Color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.16 if dark else 0.12)
	var even_bg_c: Color = Color("#111a31") if dark else Color("#ffffff")
	var odd_bg_c: Color = Color("#0e1529") if dark else Color("#f1f5f9")
	var c_head_col: String = "#f1f5f9" if dark else "#0f172a"

	for ci in range(col_cnt):
		var h_cell: PanelContainer = PanelContainer.new()
		h_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h_cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		h_cell.custom_minimum_size = Vector2(col_widths[ci], 0)
		var h_sb: StyleBoxFlat = StyleBoxFlat.new()
		h_sb.bg_color = hdr_bg_c
		h_sb.set_border_width_all(0)
		h_sb.content_margin_left = 8
		h_sb.content_margin_right = 8
		h_sb.content_margin_top = 6
		h_sb.content_margin_bottom = 6
		h_cell.add_theme_stylebox_override("panel", h_sb)
		var h_raw: String = headers[ci] if ci < headers.size() else ""
		var h_bb: String = "[color=%s][b]%s[/b][/color]" % [c_head_col, CommonStyle._format_md_inline(h_raw, dark)]
		var al_h: int = int(aligns[ci]) if ci < aligns.size() else HORIZONTAL_ALIGNMENT_LEFT
		if al_h == HORIZONTAL_ALIGNMENT_CENTER:
			h_bb = "[center]" + h_bb + "[/center]"
		elif al_h == HORIZONTAL_ALIGNMENT_RIGHT:
			h_bb = "[right]" + h_bb + "[/right]"
		var h_rtl: RichTextLabel = _make_rich_label(h_bb, cell_fs)
		h_rtl.custom_minimum_size = Vector2(maxf(44.0, col_widths[ci] - 16.0), 0)
		h_rtl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h_cell.add_child(h_rtl)
		grid.add_child(h_cell)

	for ri in range(rows.size()):
		var row_cells: PackedStringArray = rows[ri]
		var row_bg_c: Color = even_bg_c if (ri % 2 == 0) else odd_bg_c
		for ci in range(col_cnt):
			var d_cell: PanelContainer = PanelContainer.new()
			d_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			d_cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
			d_cell.custom_minimum_size = Vector2(col_widths[ci], 0)
			var d_sb: StyleBoxFlat = StyleBoxFlat.new()
			d_sb.bg_color = row_bg_c
			d_sb.set_border_width_all(0)
			d_sb.content_margin_left = 8
			d_sb.content_margin_right = 8
			d_sb.content_margin_top = 5
			d_sb.content_margin_bottom = 5
			d_cell.add_theme_stylebox_override("panel", d_sb)
			var d_raw: String = row_cells[ci] if ci < row_cells.size() else ""
			var d_bb: String = CommonStyle._format_md_inline(d_raw, dark)
			var al_d: int = int(aligns[ci]) if ci < aligns.size() else HORIZONTAL_ALIGNMENT_LEFT
			if al_d == HORIZONTAL_ALIGNMENT_CENTER:
				d_bb = "[center]" + d_bb + "[/center]"
			elif al_d == HORIZONTAL_ALIGNMENT_RIGHT:
				d_bb = "[right]" + d_bb + "[/right]"
			var d_rtl: RichTextLabel = _make_rich_label(d_bb, cell_fs)
			d_rtl.custom_minimum_size = Vector2(maxf(44.0, col_widths[ci] - 16.0), 0)
			d_rtl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			d_cell.add_child(d_rtl)
			grid.add_child(d_cell)
	return outer

static func _append_rendered_segments(container: VBoxContainer, raw_md: String, font_size: int, on_copy_text: Callable) -> void:
	var segments: Array[Dictionary] = _split_markdown_segments(raw_md)
	for seg in segments:
		var stype: String = str(seg.get("type", "prose"))
		if stype == "code":
			container.add_child(_create_code_block_panel(str(seg.get("content", "")), str(seg.get("lang", "")), font_size, on_copy_text))
		elif stype == "table":
			container.add_child(_create_table_block_panel(seg, font_size, on_copy_text))
		else:
			var prose_txt: String = str(seg.get("content", "")).strip_edges()
			if prose_txt != "":
				container.add_child(_make_rich_label(CommonStyle.markdown_to_bbcode(prose_txt, font_size), font_size))

static func _make_bottom_collapse_btn(label_txt: String, font_size: int, on_collapse: Callable) -> Button:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var btn: Button = Button.new()
	btn.text = label_txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.custom_minimum_size = Vector2(0, 26)
	btn.add_theme_font_size_override("font_size", maxi(12, int(roundf(float(font_size) * 0.80))))
	var bg_c: Color = Color(1.0, 1.0, 1.0, 0.04) if dark else Color(0.0, 0.0, 0.0, 0.04)
	var bg_h: Color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.14 if dark else 0.10)
	var sb_n: StyleBoxFlat = CommonStyle.make_flat_stylebox(bg_c, Color(pal["border"].r, pal["border"].g, pal["border"].b, 0.55), 1, 6, 8, 2)
	var sb_h: StyleBoxFlat = CommonStyle.make_flat_stylebox(bg_h, pal["accent"], 1, 6, 8, 2)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	btn.add_theme_stylebox_override("focus", sb_n)
	btn.add_theme_color_override("font_color", pal["text_muted"])
	btn.add_theme_color_override("font_hover_color", pal["accent"])
	btn.add_theme_color_override("font_pressed_color", pal["accent"])
	btn.pressed.connect(on_collapse)
	return btn

static func _find_enclosing_scroll_container(node: Node) -> ScrollContainer:
	var cur: Node = node
	var depth: int = 0
	while cur != null and depth < 24:
		cur = cur.get_parent()
		depth += 1
		if cur is ScrollContainer:
			return cur as ScrollContainer
	return null

static func _scroll_collapsed_anchor_into_view(sc: ScrollContainer, anchor: Control) -> void:
	if sc == null or not is_instance_valid(sc) or anchor == null or not is_instance_valid(anchor):
		return
	var sc_rect: Rect2 = sc.get_global_rect()
	var a_rect: Rect2 = anchor.get_global_rect()
	var rel_y: float = a_rect.position.y - sc_rect.position.y
	var desired_top: float = 64.0
	if rel_y < desired_top or rel_y > sc_rect.size.y - 80.0:
		var target_v: float = float(sc.scroll_vertical) + (rel_y - desired_top)
		var max_v: float = get_max_scroll(sc)
		sc.scroll_vertical = int(clampf(roundf(target_v), 0.0, max_v))

static func _collapse_block_from_bottom(anchor_hdr: Control, collapse_fn: Callable) -> void:
	var sc: ScrollContainer = _find_enclosing_scroll_container(anchor_hdr)
	if collapse_fn.is_valid():
		collapse_fn.call()
	if sc != null and is_instance_valid(anchor_hdr):
		var tr: SceneTree = anchor_hdr.get_tree()
		if tr != null:
			tr.process_frame.connect(func():
				_scroll_collapsed_anchor_into_view(sc, anchor_hdr)
			, CONNECT_ONE_SHOT)

static func _compute_diff_line_types(code_text: String, lang: String) -> PackedInt32Array:
	var low: String = lang.strip_edges().to_lower()
	var res: PackedInt32Array = PackedInt32Array()
	if low != "diff" and low != "patch":
		return res
	var lines: PackedStringArray = code_text.replace("\r\n", "\n").split("\n")
	res.resize(lines.size())
	for i in range(lines.size()):
		var ln: String = lines[i]
		if ln.begins_with("+++") or ln.begins_with("---"):
			res[i] = 3
		elif ln.begins_with("@@"):
			res[i] = 2
		elif ln.begins_with("+"):
			res[i] = 1
		elif ln.begins_with("-"):
			res[i] = -1
		else:
			res[i] = 0
	return res

static func _build_line_numbers_bbcode(line_cnt: int) -> String:
	var n: int = maxi(1, line_cnt)
	var arr: PackedStringArray = PackedStringArray()
	arr.resize(n)
	for i in range(n):
		arr[i] = str(i + 1)
	return "[right][code]" + "\n".join(arr) + "[/code][/right]"

static var _re_diff_hunk: RegEx = null

static func _compute_diff_line_labels(code_text: String, lang: String) -> PackedStringArray:
	var l_low: String = lang.strip_edges().to_lower()
	if l_low != "diff" and l_low != "patch":
		return PackedStringArray()
	var lines: PackedStringArray = code_text.split("\n")
	if _re_diff_hunk == null:
		_re_diff_hunk = RegEx.create_from_string("^@@\\s*-(\\d+)(?:,\\d+)?\\s*\\+(\\d+)(?:,\\d+)?\\s*@@")
	var has_hunk: bool = false
	for raw_ln in lines:
		if raw_ln.begins_with("@@") and _re_diff_hunk.search(raw_ln) != null:
			has_hunk = true
			break
	if not has_hunk:
		return PackedStringArray()
	var out: PackedStringArray = PackedStringArray()
	out.resize(lines.size())
	var old_ln: int = 0
	var new_ln: int = 0
	var in_hunk: bool = false
	for i in range(lines.size()):
		var ln: String = lines[i]
		if ln.begins_with("+++") or ln.begins_with("---") or ln.begins_with("diff --git") or ln.begins_with("index "):
			out[i] = ""
			in_hunk = false
		elif ln.begins_with("@@"):
			var hm: RegExMatch = _re_diff_hunk.search(ln)
			if hm != null:
				old_ln = int(hm.get_string(1))
				new_ln = int(hm.get_string(2))
				in_hunk = true
			out[i] = "⋯"
		elif ln.begins_with("... (diff"):
			out[i] = "…"
		elif ln.begins_with("\\ No newline"):
			out[i] = ""
		elif in_hunk:
			if ln.begins_with("+"):
				out[i] = str(new_ln)
				new_ln += 1
			elif ln.begins_with("-"):
				out[i] = str(old_ln)
				old_ln += 1
			else:
				out[i] = str(new_ln)
				old_ln += 1
				new_ln += 1
		else:
			out[i] = ""
	return out

static func _update_gutter_numbers(gutter: Control, line_cnt: int, code_fs: int, diff_labels: PackedStringArray = PackedStringArray()) -> void:
	if gutter == null or not is_instance_valid(gutter):
		return
	var n: int = maxi(1, line_cnt)
	var digits: int = maxi(2, str(n).length())
	if not diff_labels.is_empty():
		var max_lbl_len: int = 2
		for lbl in diff_labels:
			if lbl.length() > max_lbl_len:
				max_lbl_len = lbl.length()
		digits = maxi(digits, max_lbl_len)
	var min_w: float = float(digits) * float(code_fs) * 0.66 + 12.0
	gutter.custom_minimum_size = Vector2(min_w, gutter.custom_minimum_size.y)
	gutter.queue_redraw()

static func _style_code_hscrollbar(hbar: HScrollBar, pal: Dictionary, dark: bool) -> void:
	if hbar == null or not is_instance_valid(hbar):
		return
	var accent: Color = pal["accent"]
	var tr_sb: StyleBoxFlat = StyleBoxFlat.new()
	tr_sb.bg_color = Color(0.0, 0.0, 0.0, 0.28) if dark else Color(0.0, 0.0, 0.0, 0.08)
	tr_sb.set_corner_radius_all(5)
	tr_sb.content_margin_top = 4
	tr_sb.content_margin_bottom = 4
	var gr_sb: StyleBoxFlat = StyleBoxFlat.new()
	gr_sb.bg_color = Color(accent.r, accent.g, accent.b, 0.52)
	gr_sb.set_corner_radius_all(5)
	var gr_hl: StyleBoxFlat = StyleBoxFlat.new()
	gr_hl.bg_color = Color(accent.r, accent.g, accent.b, 0.85)
	gr_hl.set_corner_radius_all(5)
	hbar.add_theme_stylebox_override("scroll", tr_sb)
	hbar.add_theme_stylebox_override("grabber", gr_sb)
	hbar.add_theme_stylebox_override("grabber_highlight", gr_hl)
	hbar.add_theme_stylebox_override("grabber_pressed", gr_hl)

static func _build_numbered_code_view(code_bb: String, line_cnt: int, code_fs: int, dark: bool, pal: Dictionary, diff_line_types: PackedInt32Array = PackedInt32Array(), diff_line_labels: PackedStringArray = PackedStringArray()) -> Dictionary:
	var code_row: HBoxContainer = HBoxContainer.new()
	code_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_row.add_theme_constant_override("separation", 8)

	var mono_f: Font = ThemeManager.get_mono_font()
	var mono_b: Font = ThemeManager.get_mono_bold_font()
	var mono_i: Font = ThemeManager.get_mono_italic_font()
	var diff_types_box: Dictionary = {"types": diff_line_types, "labels": diff_line_labels}

	var gutter: Control = Control.new()
	gutter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	gutter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_gutter_numbers(gutter, line_cnt, code_fs, diff_line_labels)
	code_row.add_child(gutter)

	var sep: ColorRect = ColorRect.new()
	sep.custom_minimum_size = Vector2(1.0, 0.0)
	sep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b_col: Color = pal["border"]
	sep.color = Color(b_col.r, b_col.g, b_col.b, 0.55)
	code_row.add_child(sep)

	var code_clip: Control = Control.new()
	code_clip.clip_contents = true
	code_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_clip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	code_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	code_row.add_child(code_clip)

	var diff_bg: Control = Control.new()
	diff_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	diff_bg.position = Vector2.ZERO
	code_clip.add_child(diff_bg)

	var wrap_code: bool = ThemeManager.code_word_wrap
	var code_rtl: RichTextLabel = _make_rich_label(code_bb, code_fs)
	code_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap_code else TextServer.AUTOWRAP_OFF
	code_rtl.scroll_active = false
	code_rtl.fit_content = true
	code_rtl.mouse_filter = Control.MOUSE_FILTER_PASS
	if mono_f != null:
		code_rtl.add_theme_font_override("normal_font", mono_f)
		code_rtl.add_theme_font_override("mono_font", mono_f)
	if mono_b != null:
		code_rtl.add_theme_font_override("bold_font", mono_b)
		code_rtl.add_theme_font_override("bold_italics_font", mono_b)
	if mono_i != null:
		code_rtl.add_theme_font_override("italics_font", mono_i)
	code_rtl.add_theme_font_size_override("normal_font_size", code_fs)
	code_rtl.add_theme_font_size_override("bold_font_size", code_fs)
	code_rtl.add_theme_font_size_override("italics_font_size", code_fs)
	code_rtl.add_theme_font_size_override("bold_italics_font_size", code_fs)
	code_rtl.add_theme_font_size_override("mono_font_size", code_fs)
	code_rtl.add_theme_constant_override("line_separation", 2)
	code_clip.add_child(code_rtl)

	var add_bg: Color = Color(0.12, 0.54, 0.27, 0.24) if dark else Color(0.14, 0.68, 0.32, 0.15)
	var add_bar: Color = Color(0.24, 0.82, 0.44, 0.88) if dark else Color(0.12, 0.60, 0.28, 0.82)
	var add_num: Color = Color(0.55, 0.94, 0.68, 0.90) if dark else Color(0.08, 0.46, 0.20, 0.92)
	var del_bg: Color = Color(0.76, 0.18, 0.22, 0.25) if dark else Color(0.86, 0.18, 0.22, 0.14)
	var del_bar: Color = Color(0.95, 0.36, 0.38, 0.88) if dark else Color(0.84, 0.20, 0.24, 0.82)
	var del_num: Color = Color(0.98, 0.64, 0.64, 0.90) if dark else Color(0.68, 0.12, 0.16, 0.92)
	var hunk_bg: Color = Color(0.20, 0.44, 0.82, 0.22) if dark else Color(0.16, 0.44, 0.88, 0.12)
	var hunk_bar: Color = Color(0.42, 0.68, 0.98, 0.82) if dark else Color(0.20, 0.48, 0.90, 0.78)
	var hunk_num: Color = Color(0.64, 0.82, 0.99, 0.88) if dark else Color(0.14, 0.38, 0.78, 0.90)
	var hdr_bg: Color = Color(0.35, 0.42, 0.54, 0.18) if dark else Color(0.30, 0.38, 0.50, 0.09)

	diff_bg.draw.connect(func():
		if not is_instance_valid(code_rtl):
			return
		var d_types: PackedInt32Array = diff_types_box.get("types", PackedInt32Array()) as PackedInt32Array
		if d_types.is_empty():
			return
		var pc: int = maxi(1, code_rtl.get_paragraph_count())
		var lim: int = mini(pc, d_types.size())
		var df: Font = mono_f if mono_f != null else diff_bg.get_theme_default_font()
		var fh: float = df.get_height(code_fs) if df != null else float(code_fs) * 1.25
		var total_h: float = float(code_rtl.get_content_height())
		var bw: float = maxf(diff_bg.size.x, code_clip.size.x)
		for pi in range(lim):
			var dt: int = d_types[pi]
			if dt == 0:
				continue
			var py: float = code_rtl.get_paragraph_offset(pi)
			var next_y: float = code_rtl.get_paragraph_offset(pi + 1) if (pi + 1 < pc) else total_h
			var rh: float = maxf(fh + 1.0, next_y - py)
			var rc: Color = add_bg if dt == 1 else (del_bg if dt == -1 else (hunk_bg if dt == 2 else hdr_bg))
			diff_bg.draw_rect(Rect2(0.0, py, bw, rh), rc, true)
	)

	var muted_c: Color = pal["text_muted"]
	var gutter_col: Color = Color(muted_c.r, muted_c.g, muted_c.b, 0.70 if dark else 0.80)
	gutter.draw.connect(func():
		if not is_instance_valid(code_rtl):
			return
		var df: Font = mono_f if mono_f != null else gutter.get_theme_default_font()
		if df == null:
			return
		var pc: int = maxi(1, code_rtl.get_paragraph_count())
		var d_types: PackedInt32Array = diff_types_box.get("types", PackedInt32Array()) as PackedInt32Array
		var d_labels: PackedStringArray = diff_types_box.get("labels", PackedStringArray()) as PackedStringArray
		var asc: float = df.get_ascent(code_fs)
		var fh: float = df.get_height(code_fs)
		var total_h: float = float(code_rtl.get_content_height())
		var draw_w: float = maxf(10.0, gutter.size.x - 4.0)
		for pi in range(pc):
			var py: float = code_rtl.get_paragraph_offset(pi)
			var next_y: float = code_rtl.get_paragraph_offset(pi + 1) if (pi + 1 < pc) else total_h
			var rh: float = maxf(fh + 1.0, next_y - py)
			var first_row_h: float = minf(rh, fh + 2.0)
			var num_col: Color = gutter_col
			if pi < d_types.size():
				var dt: int = d_types[pi]
				if dt == 1:
					gutter.draw_rect(Rect2(0.0, py, gutter.size.x + 8.0, rh), add_bg, true)
					gutter.draw_rect(Rect2(0.0, py, 3.0, rh), add_bar, true)
					num_col = add_num
				elif dt == -1:
					gutter.draw_rect(Rect2(0.0, py, gutter.size.x + 8.0, rh), del_bg, true)
					gutter.draw_rect(Rect2(0.0, py, 3.0, rh), del_bar, true)
					num_col = del_num
				elif dt == 2:
					gutter.draw_rect(Rect2(0.0, py, gutter.size.x + 8.0, rh), hunk_bg, true)
					gutter.draw_rect(Rect2(0.0, py, 3.0, rh), hunk_bar, true)
					num_col = hunk_num
				elif dt == 3:
					gutter.draw_rect(Rect2(0.0, py, gutter.size.x + 8.0, rh), hdr_bg, true)
			var base_y: float = py + maxf(0.0, (first_row_h - fh) * 0.5) + asc
			var ln_lbl: String = d_labels[pi] if pi < d_labels.size() else str(pi + 1)
			if ln_lbl != "":
				gutter.draw_string(df, Vector2(0.0, base_y), ln_lbl, HORIZONTAL_ALIGNMENT_RIGHT, draw_w, code_fs, num_col)
	)

	var hdr_hscroll: HScrollBar = HScrollBar.new()
	hdr_hscroll.visible = false
	hdr_hscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_hscroll.custom_minimum_size = Vector2(0, 12)
	hdr_hscroll.step = 1.0
	hdr_hscroll.focus_mode = Control.FOCUS_NONE
	hdr_hscroll.mouse_filter = Control.MOUSE_FILTER_STOP
	hdr_hscroll.tooltip_text = "Горизонтальная прокрутка кода (также можно двигать зажатой средней кнопкой мыши по коду)"
	_style_code_hscrollbar(hdr_hscroll, pal, dark)

	var hstate: Dictionary = {
		"scroll_x": 0.0,
		"max_x": 0.0,
		"clip_w": 1.0,
		"content_w": 1.0,
		"syncing": false,
		"block_open": true
	}

	var set_scroll_x_fn: Callable = func(nx: float):
		if not is_instance_valid(code_rtl):
			return
		var mx: float = maxf(0.0, float(hstate.get("max_x", 0.0)))
		var clamped_x: float = clampf(nx, 0.0, mx)
		hstate["scroll_x"] = clamped_x
		code_rtl.position = Vector2(-roundf(clamped_x), 0.0)
		if is_instance_valid(hdr_hscroll):
			hstate["syncing"] = true
			hdr_hscroll.set_value_no_signal(clamped_x)
			hstate["syncing"] = false

	hdr_hscroll.value_changed.connect(func(v: float):
		if bool(hstate.get("syncing", false)):
			return
		set_scroll_x_fn.call(v)
	)

	var sync_layout_fn: Callable = func():
		if not is_instance_valid(code_clip) or not is_instance_valid(code_rtl):
			return
		var clip_w: float = maxf(1.0, code_clip.size.x)
		var cw: float = clip_w
		var ch: float = float(code_fs) + 8.0
		if wrap_code:
			if absf(code_rtl.size.x - clip_w) > 0.5:
				code_rtl.size = Vector2(clip_w, maxf(code_rtl.size.y, ch))
			ch = maxf(float(code_fs) + 8.0, float(code_rtl.get_content_height()) + 4.0)
			code_rtl.size = Vector2(clip_w, ch)
			cw = clip_w
		else:
			cw = maxf(clip_w, float(code_rtl.get_content_width()) + 16.0)
			ch = maxf(float(code_fs) + 8.0, float(code_rtl.get_content_height()) + 4.0)
			code_rtl.size = Vector2(cw, ch)
		if is_instance_valid(diff_bg):
			diff_bg.size = Vector2(clip_w, ch)
			diff_bg.queue_redraw()
		if absf(code_clip.custom_minimum_size.y - ch) > 0.5:
			code_clip.custom_minimum_size = Vector2(0.0, ch)
			if wrap_code:
				code_rtl.call_deferred("queue_redraw")
				if is_instance_valid(gutter):
					gutter.call_deferred("queue_redraw")
				if is_instance_valid(diff_bg):
					diff_bg.call_deferred("queue_redraw")
		if is_instance_valid(gutter):
			var pc_now: int = maxi(1, code_rtl.get_paragraph_count())
			var dig_now: int = maxi(2, str(pc_now).length())
			var d_lbls_w: PackedStringArray = diff_types_box.get("labels", PackedStringArray()) as PackedStringArray
			for dl_s in d_lbls_w:
				if dl_s.length() > dig_now:
					dig_now = dl_s.length()
			var gw: float = float(dig_now) * float(code_fs) * 0.66 + 12.0
			if absf(gutter.custom_minimum_size.x - gw) > 0.5 or absf(gutter.custom_minimum_size.y - ch) > 0.5:
				gutter.custom_minimum_size = Vector2(gw, ch)
			gutter.queue_redraw()
		var max_x: float = 0.0 if wrap_code else maxf(0.0, cw - clip_w)
		hstate["clip_w"] = clip_w
		hstate["content_w"] = cw
		hstate["max_x"] = max_x
		var cur_x: float = clampf(float(hstate.get("scroll_x", 0.0)), 0.0, max_x)
		hstate["scroll_x"] = cur_x
		code_rtl.position = Vector2(-roundf(cur_x), 0.0)
		if is_instance_valid(hdr_hscroll):
			var need_bar: bool = (max_x > 2.0) and bool(hstate.get("block_open", true))
			hdr_hscroll.visible = need_bar
			hstate["syncing"] = true
			hdr_hscroll.min_value = 0.0
			hdr_hscroll.max_value = maxf(1.0, cw)
			hdr_hscroll.page = clampf(clip_w, 1.0, maxf(1.0, cw))
			hdr_hscroll.set_value_no_signal(cur_x)
			hstate["syncing"] = false

	code_clip.resized.connect(sync_layout_fn)
	code_rtl.resized.connect(sync_layout_fn)
	code_rtl.finished.connect(func(): sync_layout_fn.call_deferred())
	sync_layout_fn.call_deferred()

	var hpan_meta: Dictionary = {
		"hscroll_state": hstate,
		"set_scroll_x_fn": set_scroll_x_fn
	}
	code_clip.set_meta("_mw_code_hpan", hpan_meta)
	code_rtl.set_meta("_mw_code_hpan", hpan_meta)

	return {
		"root": code_row,
		"gutter": gutter,
		"code_rtl": code_rtl,
		"code_clip": code_clip,
		"hdr_hscroll": hdr_hscroll,
		"hscroll_state": hstate,
		"set_scroll_x_fn": set_scroll_x_fn,
		"sync_layout_fn": sync_layout_fn,
		"code_fs": code_fs,
		"diff_types_box": diff_types_box,
		"diff_bg": diff_bg
	}

static func _create_code_block_panel(code_text: String, lang: String, font_size: int, on_copy_text: Callable, linkify_text: bool = false) -> PanelContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#0b1020") if dark else Color("#f1f5f9")
	sb.border_color = pal["border"]
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)

	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var lang_title: String = lang.to_upper() if lang != "" else "CODE"
	var line_cnt: int = maxi(1, code_text.split("\n").size())
	var hdr_fs: int = maxi(13, int(roundf(float(font_size) * 0.84)))

	var hdr_wrap: VBoxContainer = VBoxContainer.new()
	hdr_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_wrap.add_theme_constant_override("separation", 4)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", 8)

	var toggle_btn: Button = Button.new()
	toggle_btn.flat = true
	toggle_btn.focus_mode = Control.FOCUS_NONE
	toggle_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle_btn.clip_text = true
	toggle_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	toggle_btn.custom_minimum_size = Vector2(0, 26)
	toggle_btn.text = "▼ %s · %d стр." % [lang_title, line_cnt]
	toggle_btn.tooltip_text = "Свернуть или развернуть блок кода"
	toggle_btn.add_theme_color_override("font_color", pal["text_muted"])
	toggle_btn.add_theme_color_override("font_hover_color", pal["accent"])
	toggle_btn.add_theme_color_override("font_pressed_color", pal["accent"])
	toggle_btn.add_theme_font_size_override("font_size", hdr_fs)
	hdr.add_child(toggle_btn)

	var copy_btn: Button = Button.new()
	copy_btn.text = "📋 Копировать"
	copy_btn.focus_mode = Control.FOCUS_NONE
	copy_btn.custom_minimum_size = Vector2(0, 26)
	copy_btn.add_theme_font_size_override("font_size", hdr_fs)
	_apply_compact_action_btn_style(copy_btn, pal, 8, 3)
	var code_capture: String = code_text
	var do_copy: Callable = func():
		DisplayServer.clipboard_set(code_capture)
		if is_instance_valid(copy_btn):
			copy_btn.text = "✓ Скопировано"
		if on_copy_text.is_valid():
			on_copy_text.call(code_capture)
		if is_instance_valid(copy_btn):
			var tr: SceneTree = copy_btn.get_tree()
			if tr != null:
				await tr.create_timer(1.4).timeout
				if is_instance_valid(copy_btn):
					copy_btn.text = "📋 Копировать"
	copy_btn.pressed.connect(do_copy)
	hdr.add_child(copy_btn)
	hdr_wrap.add_child(hdr)
	box.add_child(hdr_wrap)

	var body_wrap: VBoxContainer = VBoxContainer.new()
	body_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_wrap.add_theme_constant_override("separation", 6)
	box.add_child(body_wrap)

	var cv_hstate: Variant = null
	var cv_set_x: Callable = Callable()
	var cv_sync_fn: Callable = Callable()
	if linkify_text:
		var body_bb: String = CommonStyle.linkify_user_bbcode(code_text)
		var code_rtl: RichTextLabel = _make_rich_label(body_bb, maxi(12, font_size - 1))
		code_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_wrap.add_child(code_rtl)
	else:
		var code_fs: int = ThemeManager.get_code_font_size(font_size)
		var code_bb: String = "[code]" + CommonStyle.highlight_code_bbcode(code_text, lang) + "[/code]"
		var diff_lt: PackedInt32Array = _compute_diff_line_types(code_text, lang)
		var diff_ll: PackedStringArray = _compute_diff_line_labels(code_text, lang)
		var cv: Dictionary = _build_numbered_code_view(code_bb, line_cnt, code_fs, dark, pal, diff_lt, diff_ll)
		body_wrap.add_child(cv["root"] as Control)
		var hdr_hscroll: HScrollBar = cv["hdr_hscroll"] as HScrollBar
		hdr_wrap.add_child(hdr_hscroll)
		cv_hstate = cv["hscroll_state"]
		cv_set_x = cv["set_scroll_x_fn"] as Callable
		cv_sync_fn = cv["sync_layout_fn"] as Callable

	var st_box: Dictionary = {"open": true}
	var do_toggle: Callable = func():
		var next_open: bool = not bool(st_box.get("open", true))
		st_box["open"] = next_open
		body_wrap.visible = next_open
		if cv_hstate is Dictionary:
			(cv_hstate as Dictionary)["block_open"] = next_open
		if cv_sync_fn.is_valid():
			cv_sync_fn.call_deferred()
		if is_instance_valid(toggle_btn):
			toggle_btn.text = ("▼ %s · %d стр." % [lang_title, line_cnt]) if next_open else ("▶ %s · %d стр. (свёрнуто)" % [lang_title, line_cnt])
	toggle_btn.pressed.connect(do_toggle)

	if line_cnt >= 8:
		var bot_btn: Button = _make_bottom_collapse_btn("▲ Свернуть %s" % lang_title, font_size, func():
			if bool(st_box.get("open", true)):
				_collapse_block_from_bottom(hdr_wrap, do_toggle)
		)
		body_wrap.add_child(bot_btn)

	var sticky_meta: Dictionary = {
		"title": "%s · %d стр." % [lang_title, line_cnt],
		"kind": "code",
		"is_expanded_fn": func() -> bool: return bool(st_box.get("open", true)),
		"toggle_fn": do_toggle,
		"copy_fn": do_copy,
		"header_node": hdr_wrap
	}
	if cv_hstate is Dictionary and cv_set_x.is_valid():
		sticky_meta["hscroll_state"] = cv_hstate
		sticky_meta["set_scroll_x_fn"] = cv_set_x
	panel.set_meta("_mw_sticky_block", sticky_meta)
	return panel

static func _make_rich_label(bbcode_text: String, font_size: int) -> RichTextLabel:
	var rtl: RichTextLabel = RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.meta_underlined = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.selection_enabled = not (OS.has_feature("android") or OS.has_feature("ios"))
	rtl.context_menu_enabled = true
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.custom_minimum_size = Vector2(0, 0)
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.mouse_filter = Control.MOUSE_FILTER_PASS
	rtl.add_theme_font_size_override("normal_font_size", font_size)
	rtl.add_theme_font_size_override("bold_font_size", font_size)
	rtl.add_theme_font_size_override("italics_font_size", font_size)
	rtl.add_theme_font_size_override("bold_italics_font_size", font_size)
	rtl.add_theme_font_size_override("mono_font_size", font_size)
	rtl.meta_clicked.connect(_on_rich_meta_clicked)
	rtl.text = bbcode_text
	return rtl

static func _make_message_card_style(is_user: bool) -> StyleBoxFlat:
	return ChatStyle.create_message_card_style(is_user)

static func _create_delete_icon_button(entry_idx_or_box: Variant, is_user_msg: bool, font_size: int, on_delete: Callable) -> Button:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var btn: Button = Button.new()
	btn.text = "🗑"
	btn.tooltip_text = "Удалить это сообщение из истории и контекста"
	btn.custom_minimum_size = Vector2(28, 28)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(font_size) * 0.86))))
	var err_col: Color = ChatStyle.DELETE_COLOR_DARK if dark else ChatStyle.DELETE_COLOR_LIGHT
	var rest_sb: StyleBoxFlat = StyleBoxFlat.new()
	rest_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	rest_sb.border_color = Color(pal["border"].r, pal["border"].g, pal["border"].b, 0.45)
	rest_sb.set_border_width_all(1)
	rest_sb.set_corner_radius_all(6)
	rest_sb.set_content_margin_all(2)
	var hov_sb: StyleBoxFlat = rest_sb.duplicate()
	hov_sb.bg_color = Color(err_col.r, err_col.g, err_col.b, 0.16 if dark else 0.12)
	hov_sb.border_color = Color(err_col.r, err_col.g, err_col.b, 0.72)
	btn.add_theme_stylebox_override("normal", rest_sb)
	btn.add_theme_stylebox_override("hover", hov_sb)
	btn.add_theme_stylebox_override("pressed", hov_sb)
	btn.add_theme_color_override("font_color", pal["text_muted"])
	btn.add_theme_color_override("font_hover_color", err_col)
	btn.add_theme_color_override("font_pressed_color", err_col)
	btn.pressed.connect(func():
		if on_delete.is_valid():
			var cur_idx: int = int((entry_idx_or_box as Dictionary).get("i", -1)) if entry_idx_or_box is Dictionary else int(entry_idx_or_box)
			if cur_idx >= 0:
				on_delete.call(cur_idx, is_user_msg)
	)
	return btn

const INITIAL_TAIL_COUNT: int = 5
const LAZY_AUTO_PRELOAD_CAP: int = 12

static func _get_or_create_mode_box(ui: Dictionary, mode: String) -> VBoxContainer:
	var list: VBoxContainer = ui.get("messages_list", null) as VBoxContainer
	if list == null or not is_instance_valid(list):
		return null
	if not ui.has("_mode_cards_boxes") or not (ui["_mode_cards_boxes"] is Dictionary):
		ui["_mode_cards_boxes"] = {}
	var boxes: Dictionary = ui["_mode_cards_boxes"] as Dictionary
	var existing: Variant = boxes.get(mode, null)
	if existing is VBoxContainer and is_instance_valid(existing) and (existing as VBoxContainer).get_parent() == list:
		return existing as VBoxContainer
	var box: VBoxContainer = VBoxContainer.new()
	box.name = "ModeCards_" + mode
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.clip_contents = true
	box.add_theme_constant_override("separation", list.get_theme_constant("separation"))
	list.add_child(box)
	boxes[mode] = box
	return box

static func _get_active_cards_box(ui: Dictionary, fallback_mode: String = "") -> VBoxContainer:
	var mode: String = fallback_mode if fallback_mode != "" else str(ui.get("_active_cards_mode", "chat"))
	if ui.has("_mode_cards_boxes") and ui["_mode_cards_boxes"] is Dictionary:
		var boxes: Dictionary = ui["_mode_cards_boxes"] as Dictionary
		var b: Variant = boxes.get(mode, null)
		if b is VBoxContainer and is_instance_valid(b):
			return b as VBoxContainer
	return ui.get("messages_list", null) as VBoxContainer

static func _card_list_y(card: Control, list: VBoxContainer) -> float:
	if card == null or not is_instance_valid(card):
		return 0.0
	var p: Node = card.get_parent()
	if p == list:
		return card.position.y
	if p is Control and p.get_parent() == list:
		return (p as Control).position.y + card.position.y
	return card.position.y

static func invalidate_mode_cache(ui: Dictionary, mode: String = "") -> void:
	if not ui.has("_mode_feed_cache") or not (ui["_mode_feed_cache"] is Dictionary):
		return
	var cache: Dictionary = ui["_mode_feed_cache"] as Dictionary
	if mode == "":
		cache.clear()
	else:
		cache.erase(mode)

static func save_active_mode_job(ui: Dictionary, mode: String) -> void:
	if not ui.has("_mode_feed_cache") or not (ui["_mode_feed_cache"] is Dictionary):
		return
	var cache: Dictionary = ui["_mode_feed_cache"] as Dictionary
	if cache.has(mode) and cache[mode] is Dictionary:
		var c: Dictionary = cache[mode] as Dictionary
		if ui.has("_feed_render_job") and ui["_feed_render_job"] is Dictionary:
			var job: Dictionary = ui["_feed_render_job"] as Dictionary
			if str(job.get("mode", "")) == mode:
				c["render_job"] = job
		else:
			c.erase("render_job")

static func can_reuse_mode_cache(ui: Dictionary, log_arr: Array, mode: String, font_size: int) -> bool:
	if not ui.has("messages_list") or not ui.has("_mode_feed_cache") or not (ui["_mode_feed_cache"] is Dictionary):
		return false
	var cache: Dictionary = ui["_mode_feed_cache"] as Dictionary
	if not cache.has(mode) or not (cache[mode] is Dictionary):
		return false
	var c: Dictionary = cache[mode] as Dictionary
	if int(c.get("font_size", -1)) != font_size or bool(c.get("is_dark", false)) != ThemeManager.is_dark():
		return false
	if int(c.get("log_size", -1)) != log_arr.size():
		return false
	if log_arr.size() > 0:
		if c.get("last_entry_ref", null) != log_arr[log_arr.size() - 1] or c.get("first_entry_ref", null) != log_arr[0]:
			return false
	var boxes: Variant = ui.get("_mode_cards_boxes", null)
	if not (boxes is Dictionary):
		return false
	var box: Variant = (boxes as Dictionary).get(mode, null)
	var list: VBoxContainer = ui["messages_list"] as VBoxContainer
	return box is VBoxContainer and is_instance_valid(box) and (box as VBoxContainer).get_parent() == list

static func activate_cached_mode(ui: Dictionary, mode: String) -> void:
	if not ui.has("messages_list"):
		return
	var list: VBoxContainer = ui["messages_list"] as VBoxContainer
	var top_sp: Control = ui.get("feed_top_spacer", null) as Control
	var stream_box: RichTextLabel = ui.get("narrative_box", null)
	var bot_sp: Control = ui.get("feed_bottom_spacer", null) as Control
	ui.erase("_prepend_lock")
	_ensure_sort_children_hook(ui)
	if ui.has("_mode_cards_boxes") and ui["_mode_cards_boxes"] is Dictionary:
		var boxes: Dictionary = ui["_mode_cards_boxes"] as Dictionary
		for m_key in boxes.keys():
			var b_var: Variant = boxes[m_key]
			if b_var is Control and is_instance_valid(b_var):
				(b_var as Control).visible = (str(m_key) == mode)
	ui["_active_cards_mode"] = mode
	var cache: Dictionary = ui.get("_mode_feed_cache", {}) as Dictionary
	var c: Dictionary = cache.get(mode, {}) as Dictionary
	ui["msg_card_refs"] = c.get("card_refs", {})
	var saved_gen: int = int(c.get("gen", int(ui.get("_feed_render_gen", 0)) + 1))
	ui["_feed_render_gen"] = saved_gen
	if c.has("render_job") and c["render_job"] is Dictionary:
		var rj: Dictionary = c["render_job"] as Dictionary
		rj["gen"] = saved_gen
		rj["ready_at_ms"] = Time.get_ticks_msec() + 180
		ui["_feed_render_job"] = rj
	else:
		ui.erase("_feed_render_job")
	_enforce_feed_tail_order(ui)
	ui["last_user_card"] = null
	ui["_initial_snap_until_ms"] = Time.get_ticks_msec() + 260
	smart_scroll(ui)

static func _find_first_visible_card(ui: Dictionary) -> Control:
	var sc: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
	var list: VBoxContainer = ui.get("messages_list", null) as VBoxContainer
	if sc == null or not is_instance_valid(sc) or list == null or not is_instance_valid(list):
		return null
	var top_sp: Control = ui.get("feed_top_spacer", null) as Control
	var bot_sp: Control = ui.get("feed_bottom_spacer", null) as Control
	var stream_box: Control = ui.get("narrative_box", null) as Control
	var top_pad: float = top_sp.custom_minimum_size.y if (top_sp != null and is_instance_valid(top_sp)) else 48.0
	var view_top_y: float = float(sc.scroll_vertical) + top_pad * 0.65
	var search_box: VBoxContainer = _get_active_cards_box(ui)
	if search_box == null or not is_instance_valid(search_box):
		search_box = list
	var fallback_card: Control = null
	for ch in search_box.get_children():
		if ch == top_sp or ch == bot_sp or ch == stream_box or not (ch is Control):
			continue
		var c: Control = ch as Control
		if not c.visible:
			continue
		fallback_card = c
		var cy: float = _card_list_y(c, list)
		if cy + c.size.y > view_top_y + 4.0:
			return c
	return fallback_card

static func notify_user_scroll(ui: Dictionary, scrolled_up: bool = false) -> void:
	# Мгновенно отменяем начальную автопрокрутку при ручном скролле вверх
	ui["_initial_snap_until_ms"] = 0
	var next_gen: int = int(ui.get("_smart_scroll_gen", 0)) + 1
	ui["_smart_scroll_gen"] = next_gen
	var sc: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
	if sc != null and is_instance_valid(sc):
		sc.set_meta("_mw_scroll_gen", next_gen)
	ui["_user_scrolling_until_ms"] = Time.get_ticks_msec() + (380 if scrolled_up else 140)
	if ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
		var lst: Dictionary = ui["_live_stream_state"] as Dictionary
		if scrolled_up:
			lst["auto_scroll"] = false
		elif sc != null and is_instance_valid(sc) and bool(ui.get("_is_generating_now", false)):
			var dist_b: float = maxf(0.0, get_max_scroll(sc) - float(sc.scroll_vertical))
			if dist_b <= 24.0:
				lst["auto_scroll"] = true

static func capture_visible_scroll_anchor(ui: Dictionary) -> Dictionary:
	var sc: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
	var list: VBoxContainer = ui.get("messages_list", null) as VBoxContainer
	if sc == null or not is_instance_valid(sc) or list == null or not is_instance_valid(list) or not sc.visible:
		return {}
	var vbar: VScrollBar = sc.get_v_scroll_bar()
	var max_s: float = maxf(0.0, list.size.y - sc.size.y)
	if vbar != null:
		max_s = maxf(max_s, maxf(0.0, vbar.max_value - vbar.page))
	var at_bottom: bool = (max_s - float(sc.scroll_vertical)) <= 32.0
	var card: Control = _find_first_visible_card(ui)
	var screen_offset: float = 0.0
	var prev_card_y: float = 0.0
	if card != null:
		prev_card_y = _card_list_y(card, list)
		screen_offset = prev_card_y - float(sc.scroll_vertical)
	return {
		"card": card,
		"prev_card_y": prev_card_y,
		"screen_offset": screen_offset,
		"at_bottom": at_bottom,
		"last_h": list.size.y
	}

static func apply_visible_scroll_anchor(ui: Dictionary, snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var sc: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
	var list: VBoxContainer = ui.get("messages_list", null) as VBoxContainer
	if sc == null or not is_instance_valid(sc) or list == null or not is_instance_valid(list):
		return
	var vbar: VScrollBar = sc.get_v_scroll_bar()
	var content_h: float = maxf(list.size.y, list.get_combined_minimum_size().y)
	if vbar != null and content_h > vbar.max_value:
		vbar.max_value = content_h
	var max_s: float = maxf(0.0, content_h - sc.size.y)
	if vbar != null:
		max_s = maxf(max_s, maxf(0.0, vbar.max_value - vbar.page))
	if bool(snap.get("at_bottom", false)) and not bool(snap.get("incremental", false)):
		sc.scroll_vertical = int(roundf(max_s))
	else:
		var card_var: Variant = snap.get("card", null)
		var card: Control = card_var as Control if (card_var is Control and is_instance_valid(card_var)) else null
		var card_in_list: bool = card != null and (card.get_parent() == list or (card.get_parent() != null and card.get_parent().get_parent() == list))
		if card_in_list:
			var cur_cy: float = _card_list_y(card, list)
			if bool(snap.get("incremental", false)) and snap.has("prev_card_y"):
				# Инкрементальная дельта-компенсация: сохраняет одновременный ручной скролл пользователя без перетягивания назад!
				var dy: float = cur_cy - float(snap["prev_card_y"])
				snap["prev_card_y"] = cur_cy
				if absf(dy) > 0.5:
					sc.scroll_vertical = clampi(sc.scroll_vertical + int(roundf(dy)), 0, int(roundf(max_s)))
			else:
				var target_s: float = cur_cy - float(snap.get("screen_offset", 0.0))
				snap["prev_card_y"] = cur_cy
				sc.scroll_vertical = clampi(int(roundf(target_s)), 0, int(roundf(max_s)))
		else:
			var delta_h: float = content_h - float(snap.get("last_h", content_h))
			snap["last_h"] = content_h
			if absf(delta_h) > 0.5:
				sc.scroll_vertical = clampi(int(roundf(float(sc.scroll_vertical) + delta_h)), 0, int(roundf(max_s)))
	if ui.has("_sync_feed_vbar_cb") and ui["_sync_feed_vbar_cb"] is Callable:
		(ui["_sync_feed_vbar_cb"] as Callable).call()

static func _ensure_sort_children_hook(ui: Dictionary) -> void:
	if bool(ui.get("_sort_children_hooked", false)):
		return
	var list: VBoxContainer = ui.get("messages_list", null) as VBoxContainer
	var sc: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
	if list == null or not is_instance_valid(list) or sc == null or not is_instance_valid(sc):
		return
	ui["_sort_children_hooked"] = true
	# Подписываемся ТОЛЬКО на list.sort_children (в этот момент позиции карточек уже рассчитаны, а vbar.max_value мы расширяем заранее)
	list.sort_children.connect(func(): NarrativeManager._on_messages_list_sorted(ui))
	sc.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if not mb.pressed:
				return
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				NarrativeManager.notify_user_scroll(ui, true)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				NarrativeManager.notify_user_scroll(ui, false)
		elif ev is InputEventScreenDrag:
			var sd: InputEventScreenDrag = ev as InputEventScreenDrag
			if (OS.has_feature("android") or OS.has_feature("ios")) or sd.device != -1:
				if sd.relative.y > 3.0:
					NarrativeManager.notify_user_scroll(ui, true)
				elif sd.relative.y < -3.0:
					NarrativeManager.notify_user_scroll(ui, false)
		elif ev is InputEventPanGesture:
			var pg: InputEventPanGesture = ev as InputEventPanGesture
			if pg.delta.y < -0.15:
				NarrativeManager.notify_user_scroll(ui, true)
			elif pg.delta.y > 0.15:
				NarrativeManager.notify_user_scroll(ui, false)
	)
	if ui.has("feed_vscrollbar") and ui["feed_vscrollbar"] is VScrollBar:
		var fvb: VScrollBar = ui["feed_vscrollbar"] as VScrollBar
		fvb.scrolling.connect(func():
			if bool(ui.get("_syncing_feed_vbar", false)):
				return
			var dist_f: float = maxf(0.0, NarrativeManager.get_max_scroll(sc) - float(sc.scroll_vertical))
			NarrativeManager.notify_user_scroll(ui, dist_f > 56.0)
		)
		fvb.gui_input.connect(func(ev: InputEvent):
			if bool(ui.get("_syncing_feed_vbar", false)):
				return
			if ev is InputEventMouseButton:
				var fmb: InputEventMouseButton = ev as InputEventMouseButton
				if not fmb.pressed:
					return
				var dist_fg: float = maxf(0.0, NarrativeManager.get_max_scroll(sc) - float(sc.scroll_vertical))
				NarrativeManager.notify_user_scroll(ui, dist_fg > 56.0)
			elif ev is InputEventScreenDrag:
				var dist_fd: float = maxf(0.0, NarrativeManager.get_max_scroll(sc) - float(sc.scroll_vertical))
				NarrativeManager.notify_user_scroll(ui, dist_fd > 56.0)
		)

static func _on_messages_list_sorted(ui: Dictionary) -> void:
	var sc: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
	var list: VBoxContainer = ui.get("messages_list", null) as VBoxContainer
	if sc == null or not is_instance_valid(sc) or list == null or not is_instance_valid(list):
		return
	var now_ms: int = Time.get_ticks_msec()
	if sc.size.x > 64.0 and now_ms >= int(ui.get("_next_width_refit_ms", 0)):
		var vb_wf: VScrollBar = sc.get_v_scroll_bar()
		var avail_wf: float = sc.size.x - (vb_wf.size.x if (vb_wf != null and vb_wf.visible) else 0.0)
		if list.size.x > avail_wf + 2.0:
			ui["_next_width_refit_ms"] = now_ms + 180
			list.custom_minimum_size.x = 0.0
			list.call_deferred("queue_sort")
			sc.call_deferred("queue_sort")
	# 1) Фиксация позиции чтения при повороте экрана / смене ориентации (0 скачков)
	if ui.has("_rotation_anchor") and ui["_rotation_anchor"] is Dictionary:
		var rot_lk: Dictionary = ui["_rotation_anchor"] as Dictionary
		apply_visible_scroll_anchor(ui, rot_lk)
		if now_ms >= int(rot_lk.get("until_ms", 0)):
			ui.erase("_rotation_anchor")
		return
	# 2) Синхронная компенсация позиции видимой карточки в том же кадре ДО отрисовки при фоновой подгрузке старых сообщений сверху
	if ui.has("_prepend_lock") and ui["_prepend_lock"] is Dictionary:
		var lk: Dictionary = ui["_prepend_lock"] as Dictionary
		apply_visible_scroll_anchor(ui, lk)
		lk["last_h"] = list.size.y
		if now_ms >= int(lk.get("until_ms", 0)):
			ui.erase("_prepend_lock")
		return
	# 3) Мгновенная привязка скролла на 0-м кадре при загрузке сцены или росте нижнего спейсера под варианты действий
	if now_ms < int(ui.get("_initial_snap_until_ms", 0)):
		var anchor_var: Variant = ui.get("last_user_card", null)
		var anchor: Control = anchor_var as Control if anchor_var is Control else null
		var rest_b: float = float(ui.get("_restore_scroll_from_bottom", 0.0))
		_apply_smart_scroll(sc, anchor, rest_b)
		if ui.has("_sync_feed_vbar_cb") and ui["_sync_feed_vbar_cb"] is Callable:
			(ui["_sync_feed_vbar_cb"] as Callable).call()

	# 3) При активном автоскролле во время стриминга прижимаем ленту к низу ТОЛЬКО если генерация активна и юзер не уходил вверх
	if bool(ui.get("_is_generating_now", false)) and now_ms >= int(ui.get("_user_scrolling_until_ms", 0)) and ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
		var lst_s: Dictionary = ui["_live_stream_state"] as Dictionary
		if bool(lst_s.get("auto_scroll", false)):
			var max_s_live: float = get_max_scroll(sc)
			var last_p: int = int(lst_s.get("last_pinned_v", -1))
			if last_p >= 0 and sc.scroll_vertical < last_p - 28:
				lst_s["auto_scroll"] = false
			elif max_s_live > float(sc.scroll_vertical) + 1.0:
				ui["_programmatic_scroll_until_ms"] = now_ms + 80
				sc.scroll_vertical = int(roundf(max_s_live))
				lst_s["last_pinned_v"] = sc.scroll_vertical

static func _build_entry_widgets(e: Dictionary, idx: int, current_mode: String, current_font_size: int, on_toggle_think: Callable, on_copy_text: Callable, on_toggle_context: Callable, on_toggle_temp_context: Callable, on_delete_message: Callable) -> Dictionary:
	var pal: Dictionary = ThemeManager.get_palette()
	var muted_col: Color = pal["text_muted"]
	var accent_col: Color = pal["accent"]
	var idx_box: Dictionary = {"i": idx}
	var entry_ref: Dictionary = {"idx_box": idx_box, "_entry_ref": e}
	var user_wrap: MarginContainer = null
	var asst_wrap: MarginContainer = null

	var action_text: String = str(e.get("action", "")).strip_edges()
	var user_atts: Array = e.get("attachments", []) if e.get("attachments", []) is Array else []
	if action_text != "" or not user_atts.is_empty():
		var u_in_ctx: bool = bool(e.get("user_in_context", true))
		var u_in_tmp: bool = bool(e.get("user_temp_context", false))
		var is_sys_trig: bool = (current_mode == "chat") and bool(e.get("is_system_trigger", false))
		var user_panel: PanelContainer = PanelContainer.new()
		user_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		user_panel.clip_contents = true
		var u_sb: StyleBoxFlat = _make_message_card_style(true)
		var sys_c_u: Color = Color("#f59e0b") if ThemeManager.is_dark() else Color("#b45309")
		if current_mode == "chat" and u_in_tmp:
			var tmp_c_u: Color = Color("#f59e0b") if ThemeManager.is_dark() else Color("#d97706")
			u_sb.border_color = Color(tmp_c_u.r, tmp_c_u.g, tmp_c_u.b, 0.62)
		elif is_sys_trig:
			u_sb.border_color = Color(sys_c_u.r, sys_c_u.g, sys_c_u.b, 0.65 if u_in_ctx else 0.40)
		elif current_mode == "chat" and not u_in_ctx:
			u_sb.border_color = Color(muted_col.r, muted_col.g, muted_col.b, 0.35)
		user_panel.add_theme_stylebox_override("panel", u_sb)

		var u_vbox: VBoxContainer = VBoxContainer.new()
		u_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u_vbox.add_theme_constant_override("separation", 4)
		var u_prefix_word: String = "⚙️ Система:" if is_sys_trig else "Вы:"
		var u_col_hex: String = ("#f59e0b" if ThemeManager.is_dark() else "#b45309") if is_sys_trig else ("#38bdf8" if ThemeManager.is_dark() else "#1d4ed8")
		var u_bbcode: String = ""
		if current_mode == "game":
			u_bbcode = GameStyle.format_player_action(action_text, current_font_size).strip_edges()
		else:
			u_bbcode = "[color=%s][b]%s[/b][/color] %s" % [u_col_hex, u_prefix_word, CommonStyle.linkify_user_bbcode(action_text)]
		var col_title: String = str(e.get("action_collapsed_title", "")).strip_edges()
		var col_body: String = str(e.get("action_collapsed_body", "")).strip_edges()
		if current_mode == "chat" and col_title != "" and col_body != "":
			var u_hdr_c: RichTextLabel = _make_rich_label("[color=%s][b]%s[/b][/color] %s" % [u_col_hex, u_prefix_word, CommonStyle.escape_bbcode(col_title)], current_font_size)
			u_vbox.add_child(u_hdr_c)
			var u_det_box: PanelContainer = PanelContainer.new()
			u_det_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			u_det_box.visible = false
			var det_acc: Color = sys_c_u if is_sys_trig else accent_col
			u_det_box.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(Color(det_acc.r, det_acc.g, det_acc.b, 0.08), Color(det_acc.r, det_acc.g, det_acc.b, 0.28), 1, 8, 10, 8))
			var u_det_rtl: RichTextLabel = _make_rich_label(CommonStyle.linkify_user_bbcode(col_body), maxi(13, current_font_size - 2))
			u_det_box.add_child(u_det_rtl)
			var show_lbl_s: String = "▶ Показать текст триггера" if is_sys_trig else "▶ Показать переданный контекст продолжения"
			var hide_lbl_s: String = "▼ Скрыть текст триггера" if is_sys_trig else "▼ Скрыть переданный контекст продолжения"
			var u_det_btn: Button = Button.new()
			u_det_btn.text = show_lbl_s
			u_det_btn.flat = true
			u_det_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			u_det_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			u_det_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			u_det_btn.clip_text = true
			u_det_btn.focus_mode = Control.FOCUS_NONE
			u_det_btn.add_theme_color_override("font_color", det_acc)
			u_det_btn.add_theme_font_size_override("font_size", maxi(12, current_font_size - 2))
			u_det_btn.pressed.connect(func():
				u_det_box.visible = not u_det_box.visible
				u_det_btn.text = hide_lbl_s if u_det_box.visible else show_lbl_s
			)
			u_vbox.add_child(u_det_btn)
			u_vbox.add_child(u_det_box)
		elif action_text != "":
			var u_rtl: RichTextLabel = _make_rich_label(u_bbcode, current_font_size)
			u_vbox.add_child(u_rtl)
		else:
			var u_hdr_only: RichTextLabel = _make_rich_label("[color=%s][b]%s[/b][/color]" % [u_col_hex, u_prefix_word], current_font_size)
			u_vbox.add_child(u_hdr_only)
		if not user_atts.is_empty():
			u_vbox.add_child(_create_attachments_flow(user_atts, current_font_size, false))

		var u_actions: HFlowContainer = HFlowContainer.new()
		u_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u_actions.add_theme_constant_override("h_separation", 6)
		u_actions.add_theme_constant_override("v_separation", 4)
		var u_stats_v: Variant = e.get("user_stats", {})
		if u_stats_v is Dictionary and int((u_stats_v as Dictionary).get("prompt_tokens", 0)) > 0:
			var us_d: Dictionary = u_stats_v as Dictionary
			var p_tot: int = int(us_d.get("prompt_tokens", 0))
			var p_prev: int = int(us_d.get("prev_context_tokens", 0))
			var p_msg: int = int(us_d.get("message_tokens", 0))
			var u_tok_lbl: Label = Label.new()
			u_tok_lbl.text = "📥 %d tok (%d + %d)" % [p_tot, p_prev, p_msg]
			u_tok_lbl.tooltip_text = "Ушло в ИИ: %d tok = %d (старый контекст) + %d (это сообщение)" % [p_tot, p_prev, p_msg]
			u_tok_lbl.add_theme_color_override("font_color", muted_col)
			u_tok_lbl.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(current_font_size) * 0.82))))
			u_tok_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			u_tok_lbl.clip_text = true
			u_tok_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			u_tok_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			u_actions.add_child(u_tok_lbl)
		else:
			var u_spacer: Control = Control.new()
			u_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			u_actions.add_child(u_spacer)
		var u_sdev: String = str(e.get("sender_device", "")).strip_edges()
		if u_sdev != "" and not is_sys_trig:
			var u_dev_lbl: Label = Label.new()
			u_dev_lbl.text = "📱 " + u_sdev
			u_dev_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			u_dev_lbl.tooltip_text = "Отправлено с устройства: " + u_sdev
			u_dev_lbl.add_theme_color_override("font_color", accent_col)
			u_dev_lbl.add_theme_font_size_override("font_size", maxi(12, int(roundf(float(current_font_size) * 0.80))))
			u_dev_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			u_actions.add_child(u_dev_lbl)
		var u_ts: String = str(e.get("user_timestamp", e.get("timestamp", ""))).strip_edges()
		if u_ts != "":
			var u_ts_lbl: Label = Label.new()
			u_ts_lbl.text = u_ts
			u_ts_lbl.add_theme_color_override("font_color", muted_col)
			u_ts_lbl.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(current_font_size) * 0.84))))
			u_ts_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			u_actions.add_child(u_ts_lbl)
		entry_ref["user_panel"] = user_panel
		if current_mode == "chat":
			var u_ctx_b: Button = _create_context_status_button(u_in_ctx, current_font_size, idx_box, true, on_toggle_context)
			var u_tmp_b: Button = _create_temp_context_button(u_in_tmp, current_font_size, idx_box, true, on_toggle_temp_context)
			entry_ref["user_ctx_btn"] = u_ctx_b
			entry_ref["user_tmp_btn"] = u_tmp_b
			u_actions.add_child(u_ctx_b)
			u_actions.add_child(u_tmp_b)
		u_actions.add_child(_create_copy_icon_button(action_text, on_copy_text))
		if current_mode == "chat" and on_delete_message.is_valid():
			u_actions.add_child(_create_delete_icon_button(idx_box, true, current_font_size, on_delete_message))
		u_vbox.add_child(u_actions)

		user_panel.add_child(u_vbox)
		user_wrap = MarginContainer.new()
		user_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		user_wrap.clip_contents = true
		user_wrap.add_theme_constant_override("margin_left", 18)
		user_wrap.add_theme_constant_override("margin_right", 0)
		user_wrap.add_child(user_panel)
		entry_ref["user_wrap"] = user_wrap

	var raw_narrative: String = str(e.get("narrative", "")).strip_edges()
	var mcp_calls_chk: Variant = e.get("mcp_calls", [])
	var has_mcp_calls_card: bool = (mcp_calls_chk is Array and (mcp_calls_chk as Array).size() > 0)
	var has_thinking_card: bool = (str(e.get("thinking", "")).strip_edges() != "")
	var gen_files_chk: Variant = e.get("generated_files", [])
	var has_gen_files_card: bool = (gen_files_chk is Array and (gen_files_chk as Array).size() > 0)
	var step_issue_lbl: String = str(e.get("step_issue_label", "")).strip_edges()
	if raw_narrative != "" or has_mcp_calls_card or has_thinking_card or has_gen_files_card or step_issue_lbl != "":
		var a_in_ctx: bool = bool(e.get("assistant_in_context", true))
		var a_in_tmp: bool = bool(e.get("assistant_temp_context", false))
		var is_summary_card: bool = bool(e.get("is_summary", false))
		var asst_panel: PanelContainer = PanelContainer.new()
		asst_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		asst_panel.clip_contents = true
		var a_sb: StyleBoxFlat = _make_message_card_style(false)
		var is_err_card: bool = bool(e.get("interrupted_error", false)) or ("❌ Ошибка обращения к модели:" in raw_narrative) or ("❌ **Ошибка" in raw_narrative)
		if is_summary_card:
			a_sb.border_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.55)
		elif current_mode == "chat" and is_err_card:
			var err_c_a: Color = Color("#f87171") if ThemeManager.is_dark() else Color("#dc2626")
			a_sb.border_color = Color(err_c_a.r, err_c_a.g, err_c_a.b, 0.68)
		elif current_mode == "chat" and step_issue_lbl != "":
			var warn_c_a: Color = Color("#f59e0b") if ThemeManager.is_dark() else Color("#d97706")
			a_sb.border_color = Color(warn_c_a.r, warn_c_a.g, warn_c_a.b, 0.60)
		elif current_mode == "chat" and a_in_tmp:
			var tmp_c_a: Color = Color("#f59e0b") if ThemeManager.is_dark() else Color("#d97706")
			a_sb.border_color = Color(tmp_c_a.r, tmp_c_a.g, tmp_c_a.b, 0.62)
		elif current_mode == "chat" and not a_in_ctx:
			a_sb.border_color = Color(muted_col.r, muted_col.g, muted_col.b, 0.30)
		asst_panel.add_theme_stylebox_override("panel", a_sb)

		var a_vbox: VBoxContainer = VBoxContainer.new()
		a_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a_vbox.add_theme_constant_override("separation", 6)

		var mcp_calls_var: Variant = e.get("mcp_calls", [])
		if mcp_calls_var is Array and (mcp_calls_var as Array).size() > 0:
			var mcp_vbox: VBoxContainer = VBoxContainer.new()
			mcp_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mcp_vbox.add_theme_constant_override("separation", 6)
			for mc_var in (mcp_calls_var as Array):
				if mc_var is Dictionary:
					mcp_vbox.add_child(_create_mcp_trace_card(mc_var as Dictionary, current_font_size, on_copy_text))
			if mcp_vbox.get_child_count() > 0:
				a_vbox.add_child(mcp_vbox)

		if current_mode == "chat":
			var hdr_row: HFlowContainer = HFlowContainer.new()
			hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hdr_row.add_theme_constant_override("h_separation", 6)
			hdr_row.add_theme_constant_override("v_separation", 4)
			var hdr_bb: String = "[color=#%s][b]🗜️ Сжатый контекст[/b][/color]" % accent_col.to_html(false) if is_summary_card else ChatStyle.format_assistant_header(current_font_size).strip_edges()
			if not is_summary_card and bool(e.get("is_agent_step_card", false)):
				var st_hdr_v: Variant = e.get("stats", {})
				var st_idx_h: int = int((st_hdr_v as Dictionary).get("agent_step_index", 0)) if st_hdr_v is Dictionary else 0
				if st_idx_h > 0:
					hdr_bb += " [color=#%s]· шаг %d[/color]" % [muted_col.to_html(false), st_idx_h]
			var hdr_rtl: RichTextLabel = _make_rich_label(hdr_bb, current_font_size)
			hdr_rtl.autowrap_mode = TextServer.AUTOWRAP_OFF
			hdr_rtl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			hdr_row.add_child(hdr_rtl)
			entry_ref["asst_panel"] = asst_panel
			var a_ctx_b: Button = _create_context_status_button(a_in_ctx, current_font_size, idx_box, false, on_toggle_context)
			var a_tmp_b: Button = _create_temp_context_button(a_in_tmp, current_font_size, idx_box, false, on_toggle_temp_context)
			entry_ref["asst_ctx_btn"] = a_ctx_b
			entry_ref["asst_tmp_btn"] = a_tmp_b
			hdr_row.add_child(a_ctx_b)
			hdr_row.add_child(a_tmp_b)
			hdr_row.add_child(_create_copy_context_button(e, current_font_size, on_copy_text, false))
			hdr_row.add_child(_create_copy_icon_button(raw_narrative if raw_narrative != "" else build_entry_full_context(e, false), on_copy_text))
			if on_delete_message.is_valid():
				hdr_row.add_child(_create_delete_icon_button(idx_box, false, current_font_size, on_delete_message))
			a_vbox.add_child(hdr_row)
			if step_issue_lbl != "":
				var iss_c: Color = Color("#f87171") if is_err_card else (Color("#f59e0b") if ThemeManager.is_dark() else Color("#b45309"))
				var iss_rtl: RichTextLabel = _make_rich_label("[color=#%s][b]%s[/b][/color]" % [iss_c.to_html(false), CommonStyle.escape_bbcode(step_issue_lbl)], maxi(12, current_font_size - 1))
				a_vbox.add_child(iss_rtl)
			if raw_narrative != "":
				var chat_nar_clean: String = _sanitize_chat_legacy_bbcode(raw_narrative)
				_append_rendered_segments(a_vbox, chat_nar_clean, current_font_size, on_copy_text)
		else:
			var g_hdr: HBoxContainer = HBoxContainer.new()
			g_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g_hdr.add_theme_constant_override("separation", 6)
			var g_sp: Control = Control.new()
			g_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g_hdr.add_child(g_sp)
			g_hdr.add_child(_create_copy_context_button(e, current_font_size, on_copy_text, false))
			g_hdr.add_child(_create_copy_icon_button(raw_narrative, on_copy_text))
			a_vbox.add_child(g_hdr)
			var formatted_narrative: String = CommonStyle.format_bbcode(raw_narrative)
			var a_rtl: RichTextLabel = _make_rich_label(formatted_narrative, current_font_size)
			a_vbox.add_child(a_rtl)

		# Источники веб-поиска отображаются прямо внутри карточки действия (web_search / web_fetch)

		var saved_model: String = str(e.get("model", "")).strip_edges()
		var saved_addr: String = str(e.get("address", "")).strip_edges()
		var short_host: String = saved_addr
		if short_host.begins_with("https://"):
			short_host = short_host.substr(8)
		elif short_host.begins_with("http://"):
			short_host = short_host.substr(7)
		var sl_i: int = short_host.find("/")
		if sl_i != -1:
			short_host = short_host.substr(0, sl_i)
		var stats_var: Variant = e.get("stats", {})
		var thinking_str: String = str(e.get("thinking", "")).strip_edges()
		var model_seg: String = ""
		var stats_seg: String = ""
		var stats_tip: String = ""
		var fallback_meta: String = ""

		if saved_model != "":
			model_seg = saved_model + ((" · " + short_host) if short_host != "" else "")
		if stats_var is Dictionary and (stats_var as Dictionary).size() > 0:
			var st: Dictionary = stats_var
			var st_cont: int = int(st.get("content_tokens", 0))
			var st_th: int = int(st.get("thinking_tokens", 0))
			var st_tot: int = int(st.get("total_tokens", st_cont + st_th))
			var st_time: float = float(st.get("total_time", st.get("content_time", 0.0)))
			var st_steps: int = int(st.get("agent_steps", 1))
			var tok_short: String = "%d tok (%d+%d)" % [st_tot, st_cont, st_th] if st_th > 0 else "%d tok" % st_tot
			var st_tps: float = float(st.get("tok_per_sec", 0.0))
			var st_gen_t: float = float(st.get("gen_time", 0.0))
			if st_tps <= 0.05 and st_gen_t > 0.05 and st_tot > 0:
				st_tps = float(st_tot) / st_gen_t
			var tps_part: String = (" · %.1f tok/s" % st_tps) if st_tps > 0.05 else ""
			var step_part: String = (" · %d ш." % st_steps) if st_steps > 1 else ""
			stats_seg = "%.1fs · %s%s%s" % [st_time, tok_short, tps_part, step_part]
			var tps_tip: String = (" | Скорость: %.1f tok/s" % st_tps) if st_tps > 0.05 else ""
			stats_tip = "Время: %.1fs | Токены: %d%s%s" % [st_time, st_tot, (" (ответ %d + мысли %d)" % [st_cont, st_th]) if st_th > 0 else "", tps_tip]
		elif model_seg == "" and str(e.get("meta", "")) != "":
			fallback_meta = str(e.get("meta", ""))

		var gen_files: Array = e.get("generated_files", []) if e.get("generated_files", []) is Array else []
		if not gen_files.is_empty():
			a_vbox.add_child(_create_attachments_flow(gen_files, current_font_size, true))

		var can_resume: bool = (current_mode == "chat") and not bool(e.get("resume_dismissed", false)) and (bool(e.get("stopped_by_user", false)) or bool(e.get("interrupted_error", false)))
		var msg_ts: String = str(e.get("timestamp", "")).strip_edges()
		if model_seg != "" or stats_seg != "" or fallback_meta != "" or thinking_str != "" or msg_ts != "" or can_resume:
			var footer_fs: int = maxi(12, int(roundf(float(current_font_size) * 0.84)))
			var footer_flow: HFlowContainer = HFlowContainer.new()
			footer_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			footer_flow.add_theme_constant_override("h_separation", 12)
			footer_flow.add_theme_constant_override("v_separation", 3)

			if model_seg != "":
				var m_lbl: Label = Label.new()
				m_lbl.text = model_seg if model_seg.length() <= 44 else (model_seg.substr(0, 41) + "...")
				m_lbl.tooltip_text = saved_model + ((" (" + saved_addr + ")") if saved_addr != "" else "")
				m_lbl.add_theme_color_override("font_color", muted_col)
				m_lbl.add_theme_font_size_override("font_size", footer_fs)
				m_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				footer_flow.add_child(m_lbl)
			if stats_seg != "":
				var s_lbl: Label = Label.new()
				s_lbl.text = stats_seg
				s_lbl.tooltip_text = stats_tip
				s_lbl.add_theme_color_override("font_color", muted_col)
				s_lbl.add_theme_font_size_override("font_size", footer_fs)
				s_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				footer_flow.add_child(s_lbl)
			if fallback_meta != "":
				var fb_lbl: Label = Label.new()
				fb_lbl.text = fallback_meta
				fb_lbl.add_theme_color_override("font_color", muted_col)
				fb_lbl.add_theme_font_size_override("font_size", footer_fs)
				fb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				footer_flow.add_child(fb_lbl)

			if thinking_str != "":
				var expanded: bool = bool(e.get("thinking_expanded", false))
				var th_btn: Button = Button.new()
				var th_tok: int = int((stats_var as Dictionary).get("thinking_tokens", 0)) if stats_var is Dictionary else 0
				var th_time: float = float((stats_var as Dictionary).get("thinking_time", 0.0)) if stats_var is Dictionary else 0.0
				th_btn.text = ("▲ Скрыть мысли" if expanded else "▼ Мысли (%.1fs · %d tok)" % [th_time, th_tok])
				th_btn.flat = true
				th_btn.focus_mode = Control.FOCUS_NONE
				th_btn.add_theme_color_override("font_color", accent_col)
				th_btn.add_theme_color_override("font_hover_color", accent_col)
				th_btn.add_theme_font_size_override("font_size", footer_fs)
				th_btn.pressed.connect(func():
					if on_toggle_think.is_valid():
						var cur_i: int = int(idx_box.get("i", -1))
						if cur_i >= 0:
							on_toggle_think.call(cur_i)
				)
				footer_flow.add_child(th_btn)

			if msg_ts != "":
				var ts_lbl: Label = Label.new()
				ts_lbl.text = msg_ts
				ts_lbl.add_theme_color_override("font_color", muted_col)
				ts_lbl.add_theme_font_size_override("font_size", footer_fs)
				ts_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				footer_flow.add_child(ts_lbl)

			if can_resume:
				var res_btn: Button = Button.new()
				res_btn.text = "▶ Продолжить с места обрыва"
				res_btn.tooltip_text = "Передать модели частичный ответ, размышления и список уже выполненных шагов, чтобы продолжить работу без повторения с нуля"
				res_btn.focus_mode = Control.FOCUS_NONE
				res_btn.add_theme_font_size_override("font_size", footer_fs)
				var dark_r: bool = ThemeManager.is_dark()
				var r_bg: Color = Color(accent_col.r, accent_col.g, accent_col.b, 0.18 if dark_r else 0.12)
				var r_hov: Color = Color(accent_col.r, accent_col.g, accent_col.b, 0.30 if dark_r else 0.22)
				res_btn.add_theme_stylebox_override("normal", CommonStyle.make_flat_stylebox(r_bg, Color(accent_col.r, accent_col.g, accent_col.b, 0.55), 1, 8, 10, 3))
				res_btn.add_theme_stylebox_override("hover", CommonStyle.make_flat_stylebox(r_hov, accent_col, 1, 8, 10, 3))
				res_btn.add_theme_stylebox_override("pressed", CommonStyle.make_flat_stylebox(r_hov, accent_col, 1, 8, 10, 3))
				res_btn.add_theme_color_override("font_color", accent_col)
				res_btn.add_theme_color_override("font_hover_color", accent_col)
				res_btn.add_theme_color_override("font_pressed_color", accent_col)
				res_btn.pressed.connect(func():
					if _on_resume_entry_cb.is_valid():
						var cur_i_res: int = int(idx_box.get("i", -1))
						if cur_i_res >= 0:
							_on_resume_entry_cb.call(cur_i_res)
				)
				footer_flow.add_child(res_btn)

			a_vbox.add_child(footer_flow)

		if thinking_str != "" and bool(e.get("thinking_expanded", false)):
			var th_panel: PanelContainer = PanelContainer.new()
			th_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			th_panel.clip_contents = true
			var th_sb: StyleBoxFlat = _make_message_card_style(true)
			th_panel.add_theme_stylebox_override("panel", th_sb)
			var th_vbox: VBoxContainer = VBoxContainer.new()
			th_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			th_vbox.add_theme_constant_override("separation", 6)
			th_panel.add_child(th_vbox)

			var th_tok_h: int = int((stats_var as Dictionary).get("thinking_tokens", 0)) if stats_var is Dictionary else 0
			var th_time_h: float = float((stats_var as Dictionary).get("thinking_time", 0.0)) if stats_var is Dictionary else 0.0
			var th_title_s: String = ("💭 Мысли (%.1fs · %d tok)" % [th_time_h, th_tok_h]) if (th_tok_h > 0 or th_time_h > 0.05) else "💭 Ход мыслей"
			var collapse_th_cb: Callable = func():
				if on_toggle_think.is_valid():
					var cur_i_th: int = int(idx_box.get("i", -1))
					if cur_i_th >= 0:
						on_toggle_think.call(cur_i_th)
			var th_copy_text: String = thinking_str
			var copy_th_cb: Callable = func():
				DisplayServer.clipboard_set(th_copy_text)
				if on_copy_text.is_valid():
					on_copy_text.call(th_copy_text)

			var th_hdr: HBoxContainer = HBoxContainer.new()
			th_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			th_hdr.add_theme_constant_override("separation", 8)
			var th_hdr_btn: Button = Button.new()
			th_hdr_btn.flat = true
			th_hdr_btn.focus_mode = Control.FOCUS_NONE
			th_hdr_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			th_hdr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			th_hdr_btn.clip_text = true
			th_hdr_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			th_hdr_btn.text = "▼ " + th_title_s
			th_hdr_btn.add_theme_font_size_override("font_size", maxi(12, int(roundf(float(current_font_size) * 0.84))))
			th_hdr_btn.add_theme_color_override("font_color", accent_col)
			th_hdr_btn.add_theme_color_override("font_hover_color", accent_col)
			th_hdr_btn.pressed.connect(collapse_th_cb)
			th_hdr.add_child(th_hdr_btn)

			var th_copy_btn: Button = Button.new()
			th_copy_btn.text = "📋"
			th_copy_btn.tooltip_text = "Копировать ход мыслей"
			th_copy_btn.focus_mode = Control.FOCUS_NONE
			th_copy_btn.custom_minimum_size = Vector2(28, 24)
			th_copy_btn.add_theme_font_size_override("font_size", maxi(12, int(roundf(float(current_font_size) * 0.82))))
			_apply_compact_action_btn_style(th_copy_btn, pal, 6, 2)
			th_copy_btn.pressed.connect(copy_th_cb)
			th_hdr.add_child(th_copy_btn)
			th_vbox.add_child(th_hdr)

			var th_col_hex: String = "#94a3b8" if ThemeManager.is_dark() else "#475569"
			var th_rtl: RichTextLabel = _make_rich_label(
				"[color=%s]%s[/color]" % [th_col_hex, CommonStyle.escape_bbcode(thinking_str)],
				maxi(13, int(roundf(float(current_font_size) * 0.90)))
			)
			th_vbox.add_child(th_rtl)

			var th_bot_btn: Button = _make_bottom_collapse_btn("▲ Свернуть мысли", current_font_size, func():
				_collapse_block_from_bottom(asst_panel, collapse_th_cb)
			)
			th_vbox.add_child(th_bot_btn)

			th_panel.set_meta("_mw_sticky_block", {
				"title": th_title_s,
				"kind": "thinking",
				"is_expanded_fn": func() -> bool: return true,
				"toggle_fn": collapse_th_cb,
				"copy_fn": copy_th_cb,
				"header_node": th_hdr
			})
			a_vbox.add_child(th_panel)

		asst_panel.add_child(a_vbox)
		asst_wrap = MarginContainer.new()
		asst_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		asst_wrap.clip_contents = true
		asst_wrap.add_theme_constant_override("margin_left", 0)
		asst_wrap.add_theme_constant_override("margin_right", 6)
		asst_wrap.add_child(asst_panel)
		entry_ref["asst_wrap"] = asst_wrap

	return {"user_wrap": user_wrap, "asst_wrap": asst_wrap, "ref": entry_ref}

static func render_messages(ui: Dictionary, log_arr: Array, current_mode: String, current_font_size: int, on_toggle_think: Callable, on_copy_text: Callable, on_toggle_context: Callable = Callable(), on_toggle_temp_context: Callable = Callable(), on_delete_message: Callable = Callable()) -> void:
	if not ui.has("messages_list"):
		if ui.has("narrative_box"):
			render_log(ui["narrative_box"], log_arr, current_mode, current_font_size)
		return

	var gen: int = int(ui.get("_feed_render_gen", 0)) + 1
	ui["_feed_render_gen"] = gen
	ui.erase("_feed_render_job")
	ui.erase("_prepend_lock")
	_ensure_sort_children_hook(ui)

	var list: VBoxContainer = ui["messages_list"]
	var stream_box: RichTextLabel = ui.get("narrative_box", null)
	var top_sp: Control = ui.get("feed_top_spacer", null) as Control
	var bot_sp: Control = ui.get("feed_bottom_spacer", null) as Control
	var live_u: Control = ui.get("live_stream_user_wrap", null) as Control
	var live_a: Control = ui.get("live_stream_wrap", null) as Control
	var queue_box: Control = ui.get("queue_cards_box", null) as Control

	var cards_box: VBoxContainer = _get_or_create_mode_box(ui, current_mode)
	ui["_active_cards_mode"] = current_mode
	var mode_boxes: Dictionary = ui.get("_mode_cards_boxes", {}) as Dictionary
	for m_key in mode_boxes.keys():
		var b_var: Variant = mode_boxes[m_key]
		if b_var is Control and is_instance_valid(b_var):
			(b_var as Control).visible = (str(m_key) == current_mode)

	# Чистим только посторонние осиротевшие узлы в корне list (не трогая кэш-контейнеры других режимов)
	for child in list.get_children():
		if child == stream_box or child == top_sp or child == bot_sp or child == live_u or child == live_a or child == queue_box:
			continue
		var is_mode_box: bool = false
		for b_val in mode_boxes.values():
			if child == b_val:
				is_mode_box = true
				break
		if not is_mode_box:
			list.remove_child(child)
			child.queue_free()

	# Защищаем скролл ДО удаления карточек, иначе Godot сбросит nat_vb.value в 0 и вызовет notify_user_scroll(true)
	var now_rm_ms: int = Time.get_ticks_msec()
	ui["_programmatic_scroll_until_ms"] = now_rm_ms + 320
	ui["_initial_snap_until_ms"] = now_rm_ms + 260
	# Перестраиваем только карточки текущего режима
	for old_card in cards_box.get_children():
		cards_box.remove_child(old_card)
		old_card.queue_free()

	if stream_box != null:
		stream_box.clear()
		stream_box.visible = false

	var card_refs: Dictionary = {}
	ui["msg_card_refs"] = card_refs

	# Мгновенный рендер видимого хвоста (учитываем _restore_tail_count при возврате в сцену с прокрученной лентой)
	var total: int = log_arr.size()
	var rest_b_lim: float = float(ui.get("_restore_scroll_from_bottom", 0.0))
	var max_init_tail: int = 6 if rest_b_lim <= 40.0 else 14
	var tail_count: int = clampi(int(ui.get("_restore_tail_count", INITIAL_TAIL_COUNT)), INITIAL_TAIL_COUNT, max_init_tail)
	var start_idx: int = maxi(0, total - tail_count)

	for i in range(start_idx, total):
		var entry_var: Variant = log_arr[i]
		if not (entry_var is Dictionary):
			continue
		var built: Dictionary = _build_entry_widgets(
			entry_var as Dictionary, i, current_mode, current_font_size,
			on_toggle_think, on_copy_text, on_toggle_context, on_toggle_temp_context, on_delete_message
		)
		card_refs[i] = built["ref"]
		var uw: Control = built.get("user_wrap", null) as Control
		var aw: Control = built.get("asst_wrap", null) as Control
		if uw != null:
			cards_box.add_child(uw)
		if aw != null:
			cards_box.add_child(aw)

	# При загрузке/смене сцены никогда не якоримся к верху карточки вопроса — всегда восстанавливаем позицию от низа или скроллим до самого конца последнего сообщения
	ui["last_user_card"] = null
	if top_sp != null and top_sp.get_parent() == list:
		list.move_child(top_sp, 0)
	_enforce_feed_tail_order(ui)

	ui["_initial_snap_until_ms"] = Time.get_ticks_msec() + 260
	smart_scroll(ui)

	var new_job: Variant = null
	if start_idx > 0:
		new_job = {
			"gen": gen,
			"log": log_arr,
			"next_idx": start_idx - 1,
			"mode": current_mode,
			"font_size": current_font_size,
			"on_toggle_think": on_toggle_think,
			"on_copy_text": on_copy_text,
			"on_toggle_context": on_toggle_context,
			"on_toggle_temp_context": on_toggle_temp_context,
			"on_delete_message": on_delete_message,
			"ready_at_ms": Time.get_ticks_msec() + 180,
			"cooldown_frames": 0,
			"auto_built": 0
		}
		ui["_feed_render_job"] = new_job

	if not ui.has("_mode_feed_cache") or not (ui["_mode_feed_cache"] is Dictionary):
		ui["_mode_feed_cache"] = {}
	var cache_entry: Dictionary = {
		"log_size": total,
		"first_entry_ref": log_arr[0] if total > 0 else null,
		"last_entry_ref": log_arr[total - 1] if total > 0 else null,
		"font_size": current_font_size,
		"is_dark": ThemeManager.is_dark(),
		"card_refs": card_refs,
		"gen": gen,
	}
	if new_job is Dictionary:
		cache_entry["render_job"] = new_job
	(ui["_mode_feed_cache"] as Dictionary)[current_mode] = cache_entry

static func step_background_render(ui: Dictionary) -> void:
	if not ui.has("_feed_render_job"):
		return
	var job_var: Variant = ui["_feed_render_job"]
	if not (job_var is Dictionary):
		ui.erase("_feed_render_job")
		return
	var job: Dictionary = job_var as Dictionary
	if int(job.get("gen", -1)) != int(ui.get("_feed_render_gen", -2)):
		ui.erase("_feed_render_job")
		return
	var now_ms: int = Time.get_ticks_msec()
	# Не вставляем карточки сверху пока идёт начальная привязка скролла, активный жест прокрутки пользователя или анимация клавиатуры Android
	if bool(ui.get("_is_generating_now", false)) or now_ms < int(job.get("ready_at_ms", 0)) or now_ms < int(ui.get("_kb_anim_lock_until_ms", 0)) or now_ms < int(ui.get("_user_scrolling_until_ms", 0)):
		return
	var list: VBoxContainer = ui.get("messages_list", null) as VBoxContainer
	var sc: ScrollContainer = ui.get("messages_scroll", null) as ScrollContainer
	if list == null or not is_instance_valid(list) or sc == null or not is_instance_valid(sc):
		ui.erase("_feed_render_job")
		return
	var cd: int = int(job.get("cooldown_frames", 0))
	if cd > 0:
		job["cooldown_frames"] = cd - 1
		return

	var log_arr: Array = job.get("log", [])
	var next_idx: int = mini(int(job.get("next_idx", -1)), log_arr.size() - 1)
	if next_idx < 0:
		ui.erase("_feed_render_job")
		return
	var auto_built: int = int(job.get("auto_built", 0))
	if auto_built >= LAZY_AUTO_PRELOAD_CAP:
		var mode_lm: String = str(job.get("mode", "chat"))
		var box_lm: VBoxContainer = _get_active_cards_box(ui, mode_lm)
		if box_lm != null and is_instance_valid(box_lm):
			_ensure_load_more_button(ui, box_lm, job, next_idx + 1)
		ui.erase("_feed_render_job")
		return

	_ensure_sort_children_hook(ui)
	var mode: String = str(job.get("mode", "chat"))
	var cards_box: VBoxContainer = _get_active_cards_box(ui, mode)
	if cards_box == null or not is_instance_valid(cards_box):
		ui.erase("_feed_render_job")
		return
	var card_refs: Dictionary = ui.get("msg_card_refs", {})
	if float(ui.get("_restore_scroll_from_bottom", 0.0)) <= 24.0 and card_refs.size() >= 6 and cards_box.size.y >= sc.size.y * 1.6:
		if sc.scroll_vertical > maxf(480.0, sc.size.y * 0.75):
			return

	# Фиксируем экранную координату первой видимой карточки до вставки; если пользователь в самом низу ленты — держим строгую привязку к max_scroll
	var snap_lk: Dictionary = capture_visible_scroll_anchor(ui)
	var pinned_bottom: bool = bool(snap_lk.get("at_bottom", false)) and float(ui.get("_restore_scroll_from_bottom", 0.0)) <= 2.0
	snap_lk["incremental"] = not pinned_bottom
	snap_lk["until_ms"] = now_ms + 90
	ui["_prepend_lock"] = snap_lk

	var t0_us: int = Time.get_ticks_usec()
	var built_count: int = 0
	var fsz: int = int(job.get("font_size", 16))
	var cb_th: Callable = job.get("on_toggle_think", Callable())
	var cb_cp: Callable = job.get("on_copy_text", Callable())
	var cb_ctx: Callable = job.get("on_toggle_context", Callable())
	var cb_tmp: Callable = job.get("on_toggle_temp_context", Callable())
	var cb_del: Callable = job.get("on_delete_message", Callable())

	while next_idx >= 0 and built_count < 2:
		var e_var: Variant = log_arr[next_idx]
		if e_var is Dictionary and not card_refs.has(next_idx):
			var built: Dictionary = _build_entry_widgets(
				e_var as Dictionary, next_idx, mode, fsz,
				cb_th, cb_cp, cb_ctx, cb_tmp, cb_del
			)
			card_refs[next_idx] = built["ref"]
			var aw: Control = built.get("asst_wrap", null) as Control
			var uw: Control = built.get("user_wrap", null) as Control
			if aw != null:
				cards_box.add_child(aw)
				cards_box.move_child(aw, 0)
			if uw != null:
				cards_box.add_child(uw)
				cards_box.move_child(uw, 0)
			built_count += 1
		next_idx -= 1
		if Time.get_ticks_usec() - t0_us >= 2200:
			break

	job["next_idx"] = next_idx
	job["auto_built"] = auto_built + built_count
	job["cooldown_frames"] = 0
	if next_idx < 0:
		_remove_load_more_button(cards_box)
		ui.erase("_feed_render_job")
	else:
		save_active_mode_job(ui, mode)

static func _remove_load_more_button(cards_box: VBoxContainer) -> void:
	if cards_box == null or not is_instance_valid(cards_box):
		return
	var old_b: Node = cards_box.get_node_or_null("__mwai_load_more_btn")
	if old_b != null and is_instance_valid(old_b):
		cards_box.remove_child(old_b)
		old_b.queue_free()

static func _ensure_load_more_button(ui: Dictionary, cards_box: VBoxContainer, job: Dictionary, remaining_cnt: int) -> void:
	_remove_load_more_button(cards_box)
	if remaining_cnt <= 0:
		return
	var btn: Button = Button.new()
	btn.name = "__mwai_load_more_btn"
	var batch_n: int = mini(12, remaining_cnt)
	btn.text = "⬆️ Показать ещё %d (осталось %d)" % [batch_n, remaining_cnt]
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 34)
	CommonStyle.apply_accent_button_style(btn, false, 8, 12, 4)
	var job_copy: Dictionary = job.duplicate(false)
	btn.pressed.connect(func():
		job_copy["auto_built"] = 0
		job_copy["ready_at_ms"] = 0
		job_copy["cooldown_frames"] = 0
		_remove_load_more_button(cards_box)
		ui["_feed_render_job"] = job_copy
		step_background_render(ui)
	)
	cards_box.add_child(btn)
	cards_box.move_child(btn, 0)

static func append_entry_cards(ui: Dictionary, log_arr: Array, entry_idx: int, current_mode: String, current_font_size: int, on_toggle_think: Callable, on_copy_text: Callable, on_toggle_context: Callable = Callable(), on_toggle_temp_context: Callable = Callable(), on_delete_message: Callable = Callable()) -> void:
	ui.erase("_prepend_lock")
	if not ui.has("messages_list"):
		if ui.has("narrative_box"):
			render_log(ui["narrative_box"], log_arr, current_mode, current_font_size)
		return
	if entry_idx < 0 or entry_idx >= log_arr.size():
		return
	var entry_var: Variant = log_arr[entry_idx]
	if not (entry_var is Dictionary):
		return
	var e: Dictionary = entry_var as Dictionary
	clear_live_stream_card(ui)
	var list: VBoxContainer = ui["messages_list"]
	var stream_box: RichTextLabel = ui.get("narrative_box", null)
	var top_sp: Control = ui.get("feed_top_spacer", null) as Control
	var bot_sp: Control = ui.get("feed_bottom_spacer", null) as Control
	if stream_box != null:
		stream_box.clear()
		stream_box.visible = false

	if not ui.has("msg_card_refs") or not (ui["msg_card_refs"] is Dictionary):
		ui["msg_card_refs"] = {}
	var card_refs: Dictionary = ui["msg_card_refs"]
	if card_refs.has(entry_idx) and card_refs[entry_idx] is Dictionary:
		var prev_ref: Dictionary = card_refs[entry_idx]
		if prev_ref.get("_entry_ref", null) == e:
			smart_scroll(ui)
			return
		var old_uw: Variant = prev_ref.get("user_wrap", null)
		if old_uw is Node and is_instance_valid(old_uw):
			(old_uw as Node).queue_free()
		var old_aw: Variant = prev_ref.get("asst_wrap", null)
		if old_aw is Node and is_instance_valid(old_aw):
			(old_aw as Node).queue_free()

	var cards_box: VBoxContainer = _get_or_create_mode_box(ui, current_mode)
	ui["_active_cards_mode"] = current_mode
	if ui.has("_mode_cards_boxes") and ui["_mode_cards_boxes"] is Dictionary:
		var m_boxes: Dictionary = ui["_mode_cards_boxes"] as Dictionary
		for mk in m_boxes.keys():
			var bv: Variant = m_boxes[mk]
			if bv is Control and is_instance_valid(bv):
				(bv as Control).visible = (str(mk) == current_mode)
	var built: Dictionary = _build_entry_widgets(
		e, entry_idx, current_mode, current_font_size,
		on_toggle_think, on_copy_text, on_toggle_context, on_toggle_temp_context, on_delete_message
	)
	card_refs[entry_idx] = built["ref"]
	var uw: Control = built.get("user_wrap", null) as Control
	var aw: Control = built.get("asst_wrap", null) as Control
	if uw != null:
		cards_box.add_child(uw)
	if aw != null:
		cards_box.add_child(aw)
	var preserve_sc: bool = bool(ui.get("_preserve_scroll_on_append", false))
	ui.erase("_preserve_scroll_on_append")
	ui["last_user_card"] = null
	if not preserve_sc:
		ui["_restore_scroll_from_bottom"] = 0.0
	if not ui.has("_mode_feed_cache") or not (ui["_mode_feed_cache"] is Dictionary):
		ui["_mode_feed_cache"] = {}
	var cur_cache: Dictionary = ui["_mode_feed_cache"] as Dictionary
	var ce: Dictionary = cur_cache.get(current_mode, {}) as Dictionary
	ce["log_size"] = log_arr.size()
	ce["first_entry_ref"] = log_arr[0] if log_arr.size() > 0 else null
	ce["last_entry_ref"] = log_arr[log_arr.size() - 1] if log_arr.size() > 0 else null
	ce["font_size"] = current_font_size
	ce["is_dark"] = ThemeManager.is_dark()
	ce["card_refs"] = card_refs
	ce["gen"] = int(ui.get("_feed_render_gen", 1))
	cur_cache[current_mode] = ce

	_enforce_feed_tail_order(ui)

	if not preserve_sc:
		smart_scroll(ui)

static func remove_entry_part_in_place(ui: Dictionary, idx: int, is_user_msg: bool, entry_removed: bool) -> void:
	if not ui.has("msg_card_refs") or not (ui["msg_card_refs"] is Dictionary):
		return
	var refs_map: Dictionary = ui["msg_card_refs"]
	if refs_map.has(idx) and refs_map[idx] is Dictionary:
		var ref: Dictionary = refs_map[idx]
		if is_user_msg:
			var uw: Variant = ref.get("user_wrap", null)
			if uw is Node and is_instance_valid(uw):
				(uw as Node).queue_free()
			ref.erase("user_wrap")
			ref.erase("user_panel")
			ref.erase("user_ctx_btn")
			ref.erase("user_tmp_btn")
		else:
			var aw: Variant = ref.get("asst_wrap", null)
			if aw is Node and is_instance_valid(aw):
				(aw as Node).queue_free()
			ref.erase("asst_wrap")
			ref.erase("asst_panel")
			ref.erase("asst_ctx_btn")
			ref.erase("asst_tmp_btn")

	if entry_removed:
		var new_refs: Dictionary = {}
		for k_var in refs_map.keys():
			var k: int = int(k_var)
			var r_val: Variant = refs_map[k_var]
			if k == idx:
				if r_val is Dictionary:
					for wk in ["user_wrap", "asst_wrap"]:
						var wn: Variant = (r_val as Dictionary).get(wk, null)
						if wn is Node and is_instance_valid(wn):
							(wn as Node).queue_free()
				continue
			var target_k: int = (k - 1) if k > idx else k
			if r_val is Dictionary:
				var ib: Variant = (r_val as Dictionary).get("idx_box", null)
				if ib is Dictionary:
					(ib as Dictionary)["i"] = target_k
			new_refs[target_k] = r_val
		ui["msg_card_refs"] = new_refs
		var act_m: String = str(ui.get("_active_cards_mode", ""))
		if act_m != "" and ui.has("_mode_feed_cache") and ui["_mode_feed_cache"] is Dictionary:
			var mc: Dictionary = ui["_mode_feed_cache"] as Dictionary
			if mc.has(act_m):
				mc.erase(act_m)
		if ui.has("_feed_render_job") and ui["_feed_render_job"] is Dictionary:
			var job: Dictionary = ui["_feed_render_job"]
			if idx <= int(job.get("next_idx", -1)):
				job["next_idx"] = int(job["next_idx"]) - 1

static func rebuild_single_entry_in_place(ui: Dictionary, log_arr: Array, idx: int, current_mode: String, current_font_size: int, on_toggle_think: Callable, on_copy_text: Callable, on_toggle_context: Callable = Callable(), on_toggle_temp_context: Callable = Callable(), on_delete_message: Callable = Callable()) -> bool:
	if not ui.has("messages_list") or not ui.has("msg_card_refs") or not (ui["msg_card_refs"] is Dictionary):
		return false
	if idx < 0 or idx >= log_arr.size() or not (log_arr[idx] is Dictionary):
		return false
	var refs_map: Dictionary = ui["msg_card_refs"]
	if not refs_map.has(idx) or not (refs_map[idx] is Dictionary):
		return false
	var old_ref: Dictionary = refs_map[idx]
	var old_uw: Control = old_ref.get("user_wrap", null) as Control
	var old_aw: Control = old_ref.get("asst_wrap", null) as Control
	var host_box: Container = null
	var anchor_pos: int = -1
	if old_uw != null and is_instance_valid(old_uw) and old_uw.get_parent() is Container:
		host_box = old_uw.get_parent() as Container
		anchor_pos = old_uw.get_index()
	elif old_aw != null and is_instance_valid(old_aw) and old_aw.get_parent() is Container:
		host_box = old_aw.get_parent() as Container
		anchor_pos = old_aw.get_index()
	if host_box == null or anchor_pos < 0:
		return false
	var built: Dictionary = _build_entry_widgets(
		log_arr[idx] as Dictionary, idx, current_mode, current_font_size,
		on_toggle_think, on_copy_text, on_toggle_context, on_toggle_temp_context, on_delete_message
	)
	refs_map[idx] = built["ref"]
	var new_uw: Control = built.get("user_wrap", null) as Control
	var new_aw: Control = built.get("asst_wrap", null) as Control
	var cur_pos: int = anchor_pos
	if new_uw != null:
		host_box.add_child(new_uw)
		host_box.move_child(new_uw, cur_pos)
		cur_pos += 1
	if new_aw != null:
		host_box.add_child(new_aw)
		host_box.move_child(new_aw, cur_pos)
	if old_uw != null and is_instance_valid(old_uw):
		old_uw.queue_free()
	if old_aw != null and is_instance_valid(old_aw):
		old_aw.queue_free()
	return true

static func _extract_web_sources(mcp_calls: Array) -> Array[Dictionary]:
	var seen: Dictionary = {}
	var out: Array[Dictionary] = []
	if _re_web_num == null:
		_re_web_num = RegEx.create_from_string("^\\d+\\.\\s+(.+)$")
	if _re_web_hdr == null:
		_re_web_hdr = RegEx.create_from_string("(?i)^Заголовок:\\s*(.+)$")
	if _re_web_url == null:
		_re_web_url = RegEx.create_from_string("(?i)^URL:\\s*(https?://\\S+)$")
	var re_num: RegEx = _re_web_num
	var re_hdr: RegEx = _re_web_hdr
	var re_url: RegEx = _re_web_url
	for mc_var in mcp_calls:
		if not (mc_var is Dictionary):
			continue
		var mc: Dictionary = mc_var
		if str(mc.get("kind", "")) == "note":
			continue
		var tn: String = str(mc.get("tool_name", "")).to_lower()
		var sn: String = str(mc.get("server_name", ""))
		if tn != "web_search" and tn != "web_fetch" and not ("Веб-поиск" in sn):
			continue
		var raw_out: String = str(mc.get("output", ""))
		var lines: PackedStringArray = raw_out.replace("\r\n", "\n").split("\n")
		var last_title: String = ""
		for ln in lines:
			var s: String = ln.strip_edges()
			if re_num != null:
				var mn: RegExMatch = re_num.search(s)
				if mn != null:
					last_title = mn.get_string(1).strip_edges()
					continue
			if re_hdr != null:
				var mh: RegExMatch = re_hdr.search(s)
				if mh != null:
					last_title = mh.get_string(1).strip_edges()
					continue
			if re_url != null:
				var mu: RegExMatch = re_url.search(s)
				if mu != null:
					var u: String = mu.get_string(1).strip_edges()
					while u.length() > 8 and (u.ends_with(".") or u.ends_with(",") or u.ends_with(")") or u.ends_with(";")):
						u = u.substr(0, u.length() - 1)
					if not seen.has(u):
						seen[u] = true
						var lbl: String = last_title if last_title != "" else u
						if lbl.length() > 78:
							lbl = lbl.substr(0, 75) + "…"
						out.append({"title": lbl, "url": u})
					last_title = ""
					if out.size() >= 8:
						return out
	return out

static func _create_web_sources_panel(sources: Array[Dictionary], font_size: int) -> PanelContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	var ac: Color = pal["accent"]
	sb.bg_color = Color(ac.r, ac.g, ac.b, 0.06 if dark else 0.05)
	sb.border_color = pal["border"]
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	var ac_hex: String = "#" + ac.to_html(false)
	var mut_hex: String = "#" + (pal["text_muted"] as Color).to_html(false)
	var bb_lines: Array[String] = ["[color=%s][b]🌐 Источники из поиска:[/b][/color]" % mut_hex]
	for idx in range(sources.size()):
		var src: Dictionary = sources[idx]
		var u: String = str(src.get("url", ""))
		var t: String = CommonStyle.escape_bbcode(str(src.get("title", u)))
		bb_lines.append("[color=%s][%d][/color] [url=%s][color=%s][u]%s[/u][/color][/url]" % [mut_hex, idx + 1, u, ac_hex, t])
	var rtl: RichTextLabel = _make_rich_label("\n".join(bb_lines), maxi(13, int(roundf(float(font_size) * 0.88))))
	panel.add_child(rtl)
	return panel

static func _populate_mcp_trace_details(details: VBoxContainer, mc: Dictionary, font_size: int, on_copy_text: Callable) -> void:
	if details.get_child_count() > 0:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var is_err: bool = bool(mc.get("is_error", false))
	var is_running: bool = bool(mc.get("running", false))
	var err_c: Color = Color("#f87171") if dark else Color("#dc2626")
	var diff_str: String = str(mc.get("diff", "")).strip_edges()
	if diff_str != "":
		var diff_hdr_row: HBoxContainer = HBoxContainer.new()
		diff_hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		diff_hdr_row.add_theme_constant_override("separation", 6)
		var rel_p: String = str(mc.get("rel_path", "")).strip_edges()
		var enc_p: String = str(mc.get("encoding", "")).strip_edges()
		var ds_p: String = str(mc.get("diff_stats", "")).strip_edges()
		var diff_lbl: Label = Label.new()
		var meta_parts: Array[String] = []
		if rel_p != "":
			meta_parts.append(rel_p)
		if ds_p != "":
			meta_parts.append(ds_p)
		if enc_p != "":
			meta_parts.append(enc_p)
		diff_lbl.text = "📝 Изменения в файле" + ((" · " + " · ".join(meta_parts)) if not meta_parts.is_empty() else "")
		diff_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		diff_lbl.clip_text = true
		diff_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		diff_lbl.add_theme_color_override("font_color", pal["accent"])
		diff_lbl.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(font_size) * 0.86))))
		diff_hdr_row.add_child(diff_lbl)
		var abs_fp: String = str(mc.get("file_path", "")).strip_edges()
		if abs_fp != "":
			var open_f_btn: Button = Button.new()
			open_f_btn.text = "📄 Открыть"
			open_f_btn.focus_mode = Control.FOCUS_NONE
			open_f_btn.add_theme_font_size_override("font_size", maxi(12, int(roundf(float(font_size) * 0.80))))
			_apply_compact_action_btn_style(open_f_btn, pal, 8, 2)
			open_f_btn.pressed.connect(func(): OS.shell_open(abs_fp))
			diff_hdr_row.add_child(open_f_btn)
			var open_dir_btn: Button = Button.new()
			open_dir_btn.text = "🗂 В папке"
			open_dir_btn.focus_mode = Control.FOCUS_NONE
			open_dir_btn.add_theme_font_size_override("font_size", maxi(12, int(roundf(float(font_size) * 0.80))))
			_apply_compact_action_btn_style(open_dir_btn, pal, 8, 2)
			open_dir_btn.pressed.connect(func(): FileAttachmentManager.open_containing_folder(abs_fp))
			diff_hdr_row.add_child(open_dir_btn)
		details.add_child(diff_hdr_row)
		details.add_child(_create_code_block_panel(diff_str, "diff", maxi(13, int(roundf(float(font_size) * 0.90))), on_copy_text))
	var args_var: Variant = mc.get("arguments", {})
	var req_str: String = JSON.stringify(args_var, "  ") if (args_var is Dictionary or args_var is Array) else str(args_var)
	if req_str.strip_edges() == "":
		req_str = "{}"
	var req_lbl: Label = Label.new()
	req_lbl.text = "📤 Запрос (arguments):"
	req_lbl.add_theme_color_override("font_color", pal["text_muted"])
	req_lbl.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(font_size) * 0.84))))
	details.add_child(req_lbl)
	details.add_child(_create_code_block_panel(req_str, "json", maxi(13, int(roundf(float(font_size) * 0.90))), on_copy_text))

	var raw_out: String = str(mc.get("output", "")).strip_edges()
	var out_display: String = "⏳ Ожидание ответа инструмента..." if (is_running and raw_out == "") else (raw_out if raw_out != "" else "(пустой ответ)")
	var out_lang: String = "text"
	if (raw_out.begins_with("{") or raw_out.begins_with("[")) and raw_out.length() <= 16000:
		var parsed_out: Variant = JSON.parse_string(raw_out)
		if parsed_out != null:
			out_display = JSON.stringify(parsed_out, "  ")
			out_lang = "json"
	var res_lbl: Label = Label.new()
	res_lbl.text = "⏳ Статус выполнения:" if is_running else ("📥 Ответ сервера:" if not is_err else "⚠️ Ответ с ошибкой:")
	res_lbl.add_theme_color_override("font_color", pal["accent"] if is_running else (err_c if is_err else pal["text_muted"]))
	res_lbl.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(font_size) * 0.84))))
	details.add_child(res_lbl)
	details.add_child(_create_code_block_panel(out_display, out_lang, maxi(13, int(roundf(float(font_size) * 0.90))), on_copy_text, out_lang == "text"))

static func _create_agent_note_block(mc: Dictionary, font_size: int, on_copy_text: Callable) -> PanelContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var note_txt: String = str(mc.get("text", "")).strip_edges()
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	var accent_c: Color = pal["accent"]
	sb.bg_color = Color(accent_c.r, accent_c.g, accent_c.b, 0.05 if dark else 0.04)
	sb.border_color = Color(accent_c.r, accent_c.g, accent_c.b, 0.45)
	sb.border_width_left = 3
	sb.border_width_right = 0
	sb.border_width_top = 0
	sb.border_width_bottom = 0
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 10
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", sb)
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 5)
	_append_rendered_segments(vbox, _sanitize_chat_legacy_bbcode(note_txt), font_size, on_copy_text)
	panel.add_child(vbox)
	return panel

static func _create_approval_trace_card(mc: Dictionary, font_size: int) -> PanelContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var decision: String = str(mc.get("decision", "declined")).to_lower()
	var is_ok: bool = (decision == "approved")
	var is_blk: bool = (decision == "blocked")
	var accent_c: Color = (Color("#34d399") if dark else Color("#15803d")) if is_ok else ((Color("#f87171") if dark else Color("#dc2626")) if is_blk else (Color("#fbbf24") if dark else Color("#b45309")))
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(accent_c.r, accent_c.g, accent_c.b, 0.12 if dark else 0.09)
	sb.border_color = Color(accent_c.r, accent_c.g, accent_c.b, 0.58)
	sb.border_width_left = 3
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)

	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_theme_constant_override("separation", 8)
	vb.add_child(hdr_row)

	var badge_txt: String = "✅ Подтверждено пользователем" if is_ok else ("🛑 Заблокировано пользователем" if is_blk else "❌ Отклонено пользователем")
	var title_raw: String = str(mc.get("title", "")).strip_edges()
	var tool_raw: String = str(mc.get("tool_name", "")).strip_edges()
	var hdr_lbl: Label = Label.new()
	hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr_lbl.text = badge_txt + ((" · " + tool_raw) if tool_raw != "" else "") + ((" — " + title_raw) if title_raw != "" else "")
	hdr_lbl.add_theme_font_size_override("font_size", maxi(12, int(roundf(float(font_size) * 0.85))))
	hdr_lbl.add_theme_color_override("font_color", accent_c)
	hdr_row.add_child(hdr_lbl)

	var ts_s: String = str(mc.get("timestamp", "")).strip_edges()
	if ts_s != "":
		var ts_lbl: Label = Label.new()
		ts_lbl.text = ts_s
		ts_lbl.add_theme_font_size_override("font_size", maxi(11, int(roundf(float(font_size) * 0.76))))
		ts_lbl.add_theme_color_override("font_color", pal["text_muted"])
		hdr_row.add_child(ts_lbl)

	var det_s: String = str(mc.get("details", "")).strip_edges()
	if det_s != "":
		var det_lbl: Label = Label.new()
		det_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		det_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		det_lbl.text = det_s
		det_lbl.add_theme_font_size_override("font_size", maxi(12, int(roundf(float(font_size) * 0.82))))
		det_lbl.add_theme_color_override("font_color", pal["text"])
		vb.add_child(det_lbl)
	return panel

static func _create_mcp_trace_card(mc: Dictionary, font_size: int, on_copy_text: Callable) -> PanelContainer:
	var mc_kind: String = str(mc.get("kind", ""))
	if mc_kind == "note":
		return _create_agent_note_block(mc, font_size, on_copy_text)
	if mc_kind == "approval":
		return _create_approval_trace_card(mc, font_size)
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var is_err: bool = bool(mc.get("is_error", false))
	var is_running: bool = bool(mc.get("running", false))
	var srv_name: String = str(mc.get("server_name", "MCP"))
	var tool_name: String = str(mc.get("tool_name", "tool"))
	var elapsed_ms: int = int(mc.get("elapsed_ms", 0))
	var is_open: bool = bool(mc.get("expanded", false))

	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	var err_c: Color = Color("#f87171") if dark else Color("#dc2626")
	var ok_c: Color = Color("#34d399") if dark else Color("#15803d")
	var run_c: Color = Color("#fbbf24") if dark else Color("#b45309")
	var accent_c: Color = run_c if is_running else (err_c if is_err else pal["accent"])
	sb.bg_color = Color(accent_c.r, accent_c.g, accent_c.b, 0.12 if (is_running and dark) else (0.09 if is_running else (0.08 if dark else 0.06)))
	sb.border_color = Color(accent_c.r, accent_c.g, accent_c.b, 0.62 if is_running else 0.38)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var called_at_s: String = str(mc.get("called_at", "")).strip_edges()
	var called_prefix: String = (called_at_s + " · ") if called_at_s != "" else ""
	var time_part: String = "" if is_running else ((" · %d мс" % elapsed_ms) if elapsed_ms > 0 else "")
	var status_part: String = "⏳ Выполняется..." if is_running else ("⚠️ Ошибка" if is_err else "✓ OK")
	var rel_p_hdr: String = str(mc.get("rel_path", "")).strip_edges()
	var diff_st_hdr: String = str(mc.get("diff_stats", "")).strip_edges()
	var extra_part: String = ""
	if rel_p_hdr != "":
		extra_part += " (" + rel_p_hdr + ")"
	if diff_st_hdr != "":
		extra_part += " · " + diff_st_hdr
	var hdr_btn: Button = Button.new()
	hdr_btn.flat = true
	hdr_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	hdr_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_btn.focus_mode = Control.FOCUS_NONE
	hdr_btn.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(font_size) * 0.86))))
	hdr_btn.add_theme_color_override("font_color", run_c if is_running else (err_c if is_err else ok_c))
	hdr_btn.add_theme_color_override("font_hover_color", accent_c)
	hdr_btn.text = "%s %s🧩 MCP · %s → %s%s · %s%s" % ["▼" if is_open else "▶", called_prefix, srv_name, tool_name, extra_part, status_part, time_part]
	vbox.add_child(hdr_btn)

	if not is_running:
		var mc_web_srcs: Array[Dictionary] = _extract_web_sources([mc])
		if not mc_web_srcs.is_empty():
			vbox.add_child(_create_web_sources_panel(mc_web_srcs, font_size))

	var details: VBoxContainer = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 6)
	details.visible = is_open
	vbox.add_child(details)

	var collapse_trace_direct: Callable = func():
		if not details.visible:
			return
		details.visible = false
		details.scale = Vector2.ONE
		details.modulate.a = 1.0
		mc["expanded"] = false
		hdr_btn.text = "▶ %s🧩 MCP · %s → %s%s · %s%s" % [called_prefix, srv_name, tool_name, extra_part, status_part, time_part]

	var toggle_trace_cb: Callable = func():
		var next_open: bool = not details.visible
		if next_open:
			if details.get_child_count() == 0:
				_populate_mcp_trace_details(details, mc, font_size, on_copy_text)
				var bot_t_btn: Button = _make_bottom_collapse_btn("▲ Свернуть инструмент", font_size, func():
					_collapse_block_from_bottom(hdr_btn, collapse_trace_direct)
				)
				details.add_child(bot_t_btn)
			details.visible = true
			details.scale = Vector2.ONE
			details.modulate.a = 1.0
			mc["expanded"] = true
			hdr_btn.text = "▼ %s🧩 MCP · %s → %s%s · %s%s" % [called_prefix, srv_name, tool_name, extra_part, status_part, time_part]
		else:
			collapse_trace_direct.call()

	if is_open:
		_populate_mcp_trace_details(details, mc, font_size, on_copy_text)
		var bot_t_btn0: Button = _make_bottom_collapse_btn("▲ Свернуть инструмент", font_size, func():
			_collapse_block_from_bottom(hdr_btn, collapse_trace_direct)
		)
		details.add_child(bot_t_btn0)

	hdr_btn.pressed.connect(toggle_trace_cb)
	panel.set_meta("_mw_sticky_block", {
		"title": "🧩 %s → %s" % [srv_name, tool_name],
		"kind": "tool",
		"is_expanded_fn": func() -> bool: return is_instance_valid(details) and details.visible,
		"toggle_fn": toggle_trace_cb,
		"copy_fn": Callable(),
		"header_node": hdr_btn
	})
	return panel

static func get_max_scroll(sc: ScrollContainer) -> float:
	if sc == null or not is_instance_valid(sc):
		return 0.0
	var vbar: VScrollBar = sc.get_v_scroll_bar()
	var content_h: float = 0.0
	if sc.get_child_count() > 0 and sc.get_child(0) is Control:
		var lc: Control = sc.get_child(0) as Control
		content_h = maxf(lc.size.y, lc.get_combined_minimum_size().y)
	var max_scroll: float = maxf(0.0, content_h - sc.size.y)
	if vbar != null:
		max_scroll = maxf(max_scroll, maxf(0.0, vbar.max_value - vbar.page))
	return max_scroll

static func _apply_smart_scroll(sc: ScrollContainer, anchor: Control, restore_from_bottom: float = 0.0) -> void:
	if not is_instance_valid(sc):
		return
	var vbar: VScrollBar = sc.get_v_scroll_bar()
	var content_h: float = 0.0
	if sc.get_child_count() > 0 and sc.get_child(0) is Control:
		var lc: Control = sc.get_child(0) as Control
		content_h = maxf(lc.size.y, lc.get_combined_minimum_size().y)
	if vbar != null and content_h > vbar.max_value:
		vbar.max_value = content_h
	var max_scroll: float = maxf(0.0, content_h - sc.size.y)
	if vbar != null:
		max_scroll = maxf(max_scroll, maxf(0.0, vbar.max_value - vbar.page))
	var prev_sv_s: int = sc.scroll_vertical
	if restore_from_bottom > 2.0:
		sc.scroll_vertical = int(roundf(clampf(max_scroll - restore_from_bottom, 0.0, max_scroll)))
	elif anchor != null and is_instance_valid(anchor) and anchor.is_inside_tree() and anchor.is_visible_in_tree() and anchor.size.y > 1.0:
		var top_pad: float = 8.0
		var m_list: Node = anchor.get_parent()
		if m_list != null and m_list.get_child_count() > 0 and m_list.get_child(0) is Control:
			var first_ch: Control = m_list.get_child(0) as Control
			if first_ch != anchor and first_ch.mouse_filter == Control.MOUSE_FILTER_IGNORE:
				top_pad = first_ch.custom_minimum_size.y + 6.0
		var anchor_top: float = anchor.global_position.y - sc.global_position.y + float(sc.scroll_vertical)
		var cap_top: float = maxf(0.0, anchor_top - top_pad)
		# Защита от скачка в самое начало ленты, если карточка ещё не разложена движком
		if cap_top <= 2.0 and prev_sv_s > 200 and max_scroll > 200.0:
			sc.scroll_vertical = int(roundf(max_scroll))
		else:
			sc.scroll_vertical = int(roundf(minf(max_scroll, cap_top)))
	else:
		sc.scroll_vertical = int(roundf(max_scroll))

static func _apply_smart_scroll_async(sc: ScrollContainer, anchor: Control, my_gen: int = 0, restore_from_bottom: float = 0.0) -> void:
	if not is_instance_valid(sc):
		return
	if my_gen > 0 and int(sc.get_meta("_mw_scroll_gen", 0)) != my_gen:
		return
	_apply_smart_scroll(sc, anchor, restore_from_bottom)
	var tree: SceneTree = sc.get_tree()
	if tree == null:
		return
	for _pass_i in range(3):
		await tree.process_frame
		if not is_instance_valid(sc) or (my_gen > 0 and int(sc.get_meta("_mw_scroll_gen", 0)) != my_gen):
			return
		_apply_smart_scroll(sc, anchor, restore_from_bottom)

static func smart_scroll_container(sc: ScrollContainer, anchor: Control) -> void:
	if not is_instance_valid(sc):
		return
	var next_gen: int = int(sc.get_meta("_mw_scroll_gen", 0)) + 1
	sc.set_meta("_mw_scroll_gen", next_gen)
	_apply_smart_scroll_async(sc, anchor, next_gen, 0.0)

static func smart_scroll(ui: Dictionary) -> void:
	if not ui.has("messages_scroll"):
		return
	var sc: ScrollContainer = ui["messages_scroll"]
	if not is_instance_valid(sc):
		return
	var next_gen: int = int(ui.get("_smart_scroll_gen", 0)) + 1
	ui["_smart_scroll_gen"] = next_gen
	sc.set_meta("_mw_scroll_gen", next_gen)
	var anchor_var: Variant = ui.get("last_user_card", null)
	var anchor: Control = anchor_var as Control if anchor_var is Control else null
	var rest_b: float = float(ui.get("_restore_scroll_from_bottom", 0.0))
	ui["_programmatic_scroll_until_ms"] = Time.get_ticks_msec() + 180
	_apply_smart_scroll_async(sc, anchor, next_gen, rest_b)

static func scroll_to_bottom(ui: Dictionary) -> void:
	smart_scroll(ui)

static func get_visible_feed_cards(ui: Dictionary) -> Array[Control]:
	var out: Array[Control] = []
	var cards_box: VBoxContainer = _get_active_cards_box(ui)
	if cards_box != null and is_instance_valid(cards_box) and cards_box.visible:
		for ch in cards_box.get_children():
			if ch is Control and (ch as Control).visible:
				out.append(ch as Control)
	var live_c: Variant = ui.get("live_stream_card", null)
	if live_c is Control and is_instance_valid(live_c) and (live_c as Control).visible:
		out.append(live_c as Control)
	return out

static func scroll_to_bottom_and_resume_autoscroll(ui: Dictionary) -> void:
	ui["_user_scrolling_until_ms"] = 0
	ui["_restore_scroll_from_bottom"] = 0.0
	ui["last_user_card"] = null
	if ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
		var lst: Dictionary = ui["_live_stream_state"] as Dictionary
		lst["auto_scroll"] = true
		lst["last_pinned_v"] = -1
	if not ui.has("messages_scroll"):
		return
	var sc: ScrollContainer = ui["messages_scroll"] as ScrollContainer
	if sc == null or not is_instance_valid(sc):
		return
	var max_sc: float = get_max_scroll(sc)
	sc.scroll_vertical = int(roundf(max_sc))
	if ui.has("_live_stream_state") and ui["_live_stream_state"] is Dictionary:
		(ui["_live_stream_state"] as Dictionary)["last_pinned_v"] = sc.scroll_vertical
	smart_scroll(ui)

static func clean_live_stream_preview(raw_text: String) -> String:
	if raw_text == "":
		return ""
	var cleaned: String = raw_text.replace("\r\n", "\n")
	if cleaned.find("<") != -1:
		if _re_live_call == null:
			_re_live_call = RegEx.create_from_string("(?si)<(mcp_call|tool_call|api_call)(?:\\s[^>]*)?>.*?</\\1>")
		if _re_live_learn == null:
			_re_live_learn = RegEx.create_from_string("(?si)<mcp_learn>.*?</mcp_learn>")
		if _re_live_think == null:
			_re_live_think = RegEx.create_from_string("(?si)<think>.*?</think>")
		cleaned = _re_live_call.sub(cleaned, "", true)
		cleaned = _re_live_learn.sub(cleaned, "", true)
		cleaned = _re_live_think.sub(cleaned, "", true)
		var re_live_fn: RegEx = RegEx.create_from_string("(?si)<(function|invoke)(?:\\s*=|\\s+(?:name|tool)\\s*=)[^>]*>.*?</\\1>")
		cleaned = re_live_fn.sub(cleaned, "", true)
		for open_xml in ["<mcp_call", "<mcp_learn", "<think", "<tool_call", "<api_call", "<function=", "<function ", "<invoke=", "<invoke "]:
			var ox: int = cleaned.to_lower().find(open_xml)
			if ox != -1:
				cleaned = cleaned.substr(0, ox)
		for orphan_tag in ["</tool_call>", "</mcp_call>", "</api_call>", "</function>", "</invoke>"]:
			if cleaned.to_lower().contains(orphan_tag):
				var re_orph: RegEx = RegEx.create_from_string("(?i)" + orphan_tag)
				cleaned = re_orph.sub(cleaned, "", true)
		var re_live_det: RegEx = RegEx.create_from_string("(?si)<details(?:\\s[^>]*)?>\\s*(?:<summary(?:\\s[^>]*)?>[\\s\\S]*?</summary>\\s*)?</details>")
		for _ld_i in range(3):
			var next_ld: String = re_live_det.sub(cleaned, "", true)
			if next_ld == cleaned:
				break
			cleaned = next_ld
		var re_live_det_open: RegEx = RegEx.create_from_string("(?si)<details(?:\\s[^>]*)?>\\s*(?:<summary(?:\\s[^>]*)?>[\\s\\S]*?</summary>)?\\s*$")
		cleaned = re_live_det_open.sub(cleaned, "", true)
	if cleaned.find("```") != -1:
		if _re_live_fence_mcp == null:
			_re_live_fence_mcp = RegEx.create_from_string("(?si)(?:^|\n)[ \t]*```[ \t]*(?:mcp_call|mcp_learn|tool_call|function_call)[^\n]*\n.*?\n[ \t]*```")
		if _re_live_fence_mcp_open == null:
			_re_live_fence_mcp_open = RegEx.create_from_string("(?si)(?:^|\n)[ \t]*```[ \t]*(?:mcp_call|mcp_learn|tool_call|function_call).*$")
		cleaned = _re_live_fence_mcp.sub(cleaned, "\n", true)
		cleaned = _re_live_fence_mcp_open.sub(cleaned, "", true)
	# Убираем на хвосте недописанный маркер кодового блока (`, ``, ```mcp...), чтобы не мелькали обрывки кавычек
	var last_nl_p: int = cleaned.rfind("\n")
	var tail_ln_p: String = (cleaned.substr(last_nl_p + 1) if last_nl_p != -1 else cleaned).strip_edges()
	if tail_ln_p == "`" or tail_ln_p == "``" or tail_ln_p == "```":
		cleaned = cleaned.substr(0, last_nl_p) if last_nl_p != -1 else ""
	elif tail_ln_p.begins_with("```"):
		var tag_low: String = tail_ln_p.substr(3).strip_edges().to_lower()
		if "mcp_call".begins_with(tag_low) or "mcp_learn".begins_with(tag_low) or "tool_call".begins_with(tag_low):
			cleaned = cleaned.substr(0, last_nl_p) if last_nl_p != -1 else ""
	return cleaned.strip_edges()

static func _clean_live_stream_preview(raw_text: String) -> String:
	return clean_live_stream_preview(raw_text)

static func heal_partial_markdown(raw_text: String) -> String:
	var txt: String = clean_live_stream_preview(raw_text)
	if txt == "":
		return ""
	# Убираем оборванные служебные теги на самом хвосте
	for open_tag in ["<tool_call", "<function_call", "[UPDATE_STATE", "[CHOICES"]:
		var t_idx: int = txt.find(open_tag)
		if t_idx != -1:
			var close_ch: String = ">" if open_tag.begins_with("<") else "]"
			if txt.find(close_ch, t_idx) == -1:
				txt = txt.substr(0, t_idx)
	txt = txt.strip_edges()
	if txt == "":
		return ""

	# 1. Закрываем незакрытые блоки кода (triple backticks / tildes)
	var lines: PackedStringArray = txt.split("\n")
	var in_fence: bool = false
	var fence_delim: String = "```"
	var fence_start_line: int = -1
	for li in range(lines.size()):
		var tr: String = lines[li].strip_edges()
		if not in_fence:
			if tr.begins_with("```") or tr.begins_with("~~~"):
				in_fence = true
				fence_delim = "```" if tr.begins_with("```") else "~~~"
				fence_start_line = li
		else:
			if tr.begins_with(fence_delim):
				in_fence = false
				fence_start_line = -1
	if in_fence:
		# Если открывающий блок кода оказался на самой последней строке без содержимого — убираем пустой огрызок
		if fence_start_line == lines.size() - 1:
			lines.remove_at(lines.size() - 1)
			return "\n".join(lines).strip_edges()
		return (txt + "\n" + fence_delim).strip_edges()

	# 2. Чиним незакрытый инлайн-код и базовое форматирование в последнем абзаце вне code fence
	var last_para_idx: int = txt.rfind("\n\n")
	var prefix_part: String = txt.substr(0, last_para_idx + 2) if last_para_idx != -1 else ""
	var tail_part: String = txt.substr(last_para_idx + 2) if last_para_idx != -1 else txt
	# Считаем одинарные обратные кавычки в последнем абзаце
	var inline_ticks: int = 0
	var bold_count: int = 0
	var strike_count: int = 0
	var i: int = 0
	var in_code_span: bool = false
	while i < tail_part.length():
		var ch: String = tail_part.substr(i, 1)
		if ch == "\\":
			i += 2
			continue
		if ch == "`":
			inline_ticks += 1
			in_code_span = not in_code_span
			i += 1
			continue
		if not in_code_span and i + 1 < tail_part.length():
			var pair: String = tail_part.substr(i, 2)
			if pair == "**":
				bold_count += 1
				i += 2
				continue
			if pair == "~~":
				strike_count += 1
				i += 2
				continue
		i += 1
	if inline_ticks % 2 == 1:
		tail_part += "`"
	else:
		if bold_count % 2 == 1:
			if tail_part.ends_with("*"):
				tail_part += "*"
			else:
				tail_part += "**"
		if strike_count % 2 == 1:
			if tail_part.ends_with("~"):
				tail_part += "~"
			else:
				tail_part += "~~"
	# Убираем оборванную незакрытую Markdown-ссылку вида [текст](https://...
	var open_link_idx: int = tail_part.rfind("](")
	if open_link_idx != -1 and tail_part.find(")", open_link_idx + 2) == -1:
		var open_br_idx: int = tail_part.rfind("[", open_link_idx)
		if open_br_idx != -1:
			var link_label: String = tail_part.substr(open_br_idx + 1, open_link_idx - open_br_idx - 1)
			tail_part = tail_part.substr(0, open_br_idx) + link_label
	return (prefix_part + tail_part).strip_edges()

static func _has_md_syntax_char(s: String) -> bool:
	for i in range(s.length()):
		var c: String = s.substr(i, 1)
		if c == "*" or c == "_" or c == "`" or c == "[" or c == "]" or c == "#" or c == "~" or c == "\n" or c == ">" or c == "<" or c == "|" or c == ":" or c == "/" or c == "\\":
			return true
	return false

static func _can_fast_append_prose(tail: String) -> bool:
	if tail == "":
		return false
	var last_nl: int = tail.rfind("\n")
	var last_ln: String = (tail.substr(last_nl + 1) if last_nl != -1 else tail).strip_edges(true, false)
	if last_ln.begins_with("#") or last_ln.begins_with(">"):
		return false
	if last_ln == "-" or last_ln == "--" or last_ln == "---" or last_ln == "*" or last_ln == "**" or last_ln == "***" or last_ln == "_" or last_ln == "__" or last_ln == "___":
		return false
	return true

static func _create_live_code_panel(lang: String, font_size: int) -> Dictionary:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#0b1020") if dark else Color("#f1f5f9")
	sb.border_color = pal["border"]
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)

	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var lang_title: String = lang.to_upper() if lang != "" else "CODE"
	var hdr_fs: int = maxi(13, int(roundf(float(font_size) * 0.84)))
	var hdr_wrap: VBoxContainer = VBoxContainer.new()
	hdr_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_wrap.add_theme_constant_override("separation", 4)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", 8)

	var toggle_btn: Button = Button.new()
	toggle_btn.flat = true
	toggle_btn.focus_mode = Control.FOCUS_NONE
	toggle_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle_btn.clip_text = true
	toggle_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	toggle_btn.custom_minimum_size = Vector2(0, 26)
	toggle_btn.text = "▼ " + lang_title
	toggle_btn.add_theme_color_override("font_color", pal["text_muted"])
	toggle_btn.add_theme_color_override("font_hover_color", pal["accent"])
	toggle_btn.add_theme_font_size_override("font_size", hdr_fs)
	hdr.add_child(toggle_btn)

	var copy_btn: Button = Button.new()
	copy_btn.text = "📋 Копировать"
	copy_btn.focus_mode = Control.FOCUS_NONE
	copy_btn.custom_minimum_size = Vector2(0, 26)
	copy_btn.add_theme_font_size_override("font_size", hdr_fs)
	_apply_compact_action_btn_style(copy_btn, pal, 8, 3)
	copy_btn.visible = false
	hdr.add_child(copy_btn)
	hdr_wrap.add_child(hdr)
	box.add_child(hdr_wrap)

	var body_wrap: VBoxContainer = VBoxContainer.new()
	body_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_wrap.add_theme_constant_override("separation", 6)
	box.add_child(body_wrap)

	var code_fs: int = ThemeManager.get_code_font_size(font_size)
	var cv: Dictionary = _build_numbered_code_view("", 1, code_fs, dark, pal)
	var code_rtl: RichTextLabel = cv["code_rtl"] as RichTextLabel
	var gutter: Control = cv["gutter"] as Control
	var hdr_hscroll: HScrollBar = cv["hdr_hscroll"] as HScrollBar
	var cv_hstate: Dictionary = cv["hscroll_state"] as Dictionary
	var cv_set_x: Callable = cv["set_scroll_x_fn"] as Callable
	var cv_sync_fn: Callable = cv["sync_layout_fn"] as Callable
	hdr_wrap.add_child(hdr_hscroll)
	body_wrap.add_child(cv["root"] as Control)

	var st_live: Dictionary = {"open": true, "lines": 1}
	var toggle_live: Callable = func():
		var next_o: bool = not bool(st_live.get("open", true))
		st_live["open"] = next_o
		body_wrap.visible = next_o
		cv_hstate["block_open"] = next_o
		cv_sync_fn.call_deferred()
		var lc: int = int(st_live.get("lines", 0))
		var sfx: String = (" · %d стр." % lc) if lc > 0 else ""
		if is_instance_valid(toggle_btn):
			toggle_btn.text = ("▼ " + lang_title + sfx) if next_o else ("▶ " + lang_title + sfx + " (свёрнуто)")
	toggle_btn.pressed.connect(toggle_live)

	panel.set_meta("_mw_sticky_block", {
		"title": lang_title,
		"kind": "code",
		"is_expanded_fn": func() -> bool: return bool(st_live.get("open", true)),
		"toggle_fn": toggle_live,
		"copy_fn": Callable(),
		"header_node": hdr_wrap,
		"hscroll_state": cv_hstate,
		"set_scroll_x_fn": cv_set_x
	})
	return {
		"panel": panel, "hdr": hdr_wrap, "toggle_btn": toggle_btn, "body_wrap": body_wrap,
		"code_rtl": code_rtl, "gutter": gutter, "code_fs": code_fs, "copy_btn": copy_btn, "lang": lang, "lang_title": lang_title,
		"font_size": font_size, "st_live": st_live, "toggle_live": toggle_live,
		"hscroll_state": cv_hstate, "set_scroll_x_fn": cv_set_x, "sync_layout_fn": cv_sync_fn,
		"diff_types_box": cv.get("diff_types_box", {}), "diff_bg": cv.get("diff_bg", null)
	}

static func _finalize_live_code_panel(code_info: Dictionary, code_text: String, on_copy_text: Callable) -> void:
	var code_rtl: RichTextLabel = code_info.get("code_rtl", null) as RichTextLabel
	var lang: String = str(code_info.get("lang", ""))
	var lang_title: String = str(code_info.get("lang_title", lang.to_upper() if lang != "" else "CODE"))
	var line_cnt: int = maxi(1, code_text.split("\n").size())
	var st_live: Dictionary = code_info.get("st_live", {}) as Dictionary
	st_live["lines"] = line_cnt
	if code_rtl != null and is_instance_valid(code_rtl):
		code_rtl.text = "[code]" + CommonStyle.highlight_code_bbcode(code_text, lang) + "[/code]"
	var fin_diff_labels: PackedStringArray = _compute_diff_line_labels(code_text, lang)
	var dt_box_v: Variant = code_info.get("diff_types_box", null)
	if dt_box_v is Dictionary:
		(dt_box_v as Dictionary)["types"] = _compute_diff_line_types(code_text, lang)
		(dt_box_v as Dictionary)["labels"] = fin_diff_labels
	var diff_bg_l: Variant = code_info.get("diff_bg", null)
	if diff_bg_l is Control and is_instance_valid(diff_bg_l):
		(diff_bg_l as Control).queue_redraw()
	var gutter: Control = code_info.get("gutter", null) as Control
	if gutter != null and is_instance_valid(gutter):
		_update_gutter_numbers(gutter, line_cnt, int(code_info.get("code_fs", ThemeManager.get_code_font_size(int(code_info.get("font_size", 16))))), fin_diff_labels)
	var sync_f: Variant = code_info.get("sync_layout_fn", Callable())
	if sync_f is Callable and (sync_f as Callable).is_valid():
		(sync_f as Callable).call_deferred()
	var toggle_btn: Button = code_info.get("toggle_btn", null) as Button
	if toggle_btn != null and is_instance_valid(toggle_btn):
		var is_o: bool = bool(st_live.get("open", true))
		toggle_btn.text = ("▼ %s · %d стр." % [lang_title, line_cnt]) if is_o else ("▶ %s · %d стр. (свёрнуто)" % [lang_title, line_cnt])
	var body_wrap: VBoxContainer = code_info.get("body_wrap", null) as VBoxContainer
	var toggle_live: Callable = code_info.get("toggle_live", Callable()) as Callable
	if line_cnt >= 8 and body_wrap != null and is_instance_valid(body_wrap) and body_wrap.get_child_count() == 1:
		var fs: int = int(code_info.get("font_size", 16))
		var live_hdr: Control = code_info.get("hdr", null) as Control
		var bot_btn: Button = _make_bottom_collapse_btn("▲ Свернуть %s" % lang_title, fs, func():
			if bool(st_live.get("open", true)) and toggle_live.is_valid():
				_collapse_block_from_bottom(live_hdr, toggle_live)
		)
		body_wrap.add_child(bot_btn)
	var copy_btn: Button = code_info.get("copy_btn", null) as Button
	var code_capture: String = code_text
	var do_copy: Callable = func():
		DisplayServer.clipboard_set(code_capture)
		if copy_btn != null and is_instance_valid(copy_btn):
			copy_btn.text = "✓ Скопировано"
		if on_copy_text.is_valid():
			on_copy_text.call(code_capture)
		if copy_btn != null and is_instance_valid(copy_btn):
			var tr: SceneTree = copy_btn.get_tree()
			if tr != null:
				await tr.create_timer(1.4).timeout
				if is_instance_valid(copy_btn):
					copy_btn.text = "📋 Копировать"
	if copy_btn != null and is_instance_valid(copy_btn):
		copy_btn.visible = true
		copy_btn.pressed.connect(do_copy)
	var panel: PanelContainer = code_info.get("panel", null) as PanelContainer
	if panel != null and is_instance_valid(panel):
		var final_sm: Dictionary = {
			"title": "%s · %d стр." % [lang_title, line_cnt],
			"kind": "code",
			"is_expanded_fn": func() -> bool: return bool(st_live.get("open", true)),
			"toggle_fn": toggle_live,
			"copy_fn": do_copy,
			"header_node": code_info.get("hdr", null)
		}
		if code_info.has("hscroll_state") and code_info.has("set_scroll_x_fn"):
			final_sm["hscroll_state"] = code_info["hscroll_state"]
			final_sm["set_scroll_x_fn"] = code_info["set_scroll_x_fn"]
		panel.set_meta("_mw_sticky_block", final_sm)

static func _reset_live_stream_body(body_box: VBoxContainer, state: Dictionary) -> void:
	for ch in body_box.get_children():
		body_box.remove_child(ch)
		ch.queue_free()
	state["committed_len"] = 0
	state["committed_prefix"] = ""
	state["active_type"] = ""
	state["active_lang"] = ""
	state["active_raw"] = ""
	state["active_node"] = null
	state["active_code_info"] = {}
	state["active_can_fast_append"] = false
	state["wait_lbl"] = null

static func _enforce_feed_tail_order(ui: Dictionary) -> void:
	if not ui.has("messages_list"):
		return
	var list: VBoxContainer = ui["messages_list"] as VBoxContainer
	if list == null or not is_instance_valid(list):
		return
	var top_sp: Control = ui.get("feed_top_spacer", null) as Control
	if top_sp != null and is_instance_valid(top_sp) and top_sp.get_parent() == list:
		list.move_child(top_sp, 0)
	for tail_key in ["narrative_box", "live_stream_user_wrap", "live_stream_wrap", "queue_cards_box", "feed_bottom_spacer"]:
		if ui.has(tail_key):
			var n_var: Variant = ui[tail_key]
			if n_var is Node and is_instance_valid(n_var) and (n_var as Node).get_parent() == list:
				list.move_child(n_var as Node, list.get_child_count() - 1)

static func set_live_stream_visible_for_mode(ui: Dictionary, visible_mode: String) -> void:
	var stream_mode: String = str(ui.get("live_stream_mode", ""))
	var should_show: bool = (stream_mode != "" and stream_mode == visible_mode)
	for k in ["live_stream_user_wrap", "live_stream_wrap"]:
		if ui.has(k):
			var n: Variant = ui[k]
			if n is Control and is_instance_valid(n):
				(n as Control).visible = should_show

static func clear_live_stream_card(ui: Dictionary) -> void:
	for k in ["live_stream_user_wrap", "live_stream_wrap"]:
		if ui.has(k):
			var n: Variant = ui[k]
			if n is Node and is_instance_valid(n):
				(n as Node).queue_free()
			ui.erase(k)
	ui.erase("live_stream_body")
	ui.erase("live_stream_traces_box")
	ui.erase("live_stream_status_lbl")
	ui.erase("live_stream_mode")
	ui.erase("live_stream_user_panel")
	ui.erase("live_stream_asst_panel")
	ui.erase("live_stream_hdr_rtl")
	ui.erase("_live_stream_user_text")
	ui.erase("_live_stream_user_attachments")
	ui.erase("_live_stream_is_system")
	ui.erase("_live_stream_system_title")
	ui.erase("_live_stream_sender_device")
	ui.erase("_live_stream_last_traces")
	ui.erase("_live_stream_last_raw")
	ui.erase("_live_stream_state")

static func begin_live_stream_card(ui: Dictionary, user_text: String, status_text: String, current_mode: String, current_font_size: int, visible_mode: String = "", user_attachments: Array = [], sender_device: String = "", system_title: String = "", is_system_trigger: bool = false) -> void:
	ui.erase("_prepend_lock")
	clear_live_stream_card(ui)
	if not ui.has("messages_list"):
		return
	var list: VBoxContainer = ui["messages_list"]
	if ui.has("narrative_box") and ui["narrative_box"] is RichTextLabel:
		ui["narrative_box"].clear()
		ui["narrative_box"].visible = false
	var pal: Dictionary = ThemeManager.get_palette()
	var show_now: bool = (visible_mode == "" or visible_mode == current_mode)
	ui["live_stream_mode"] = current_mode

	ui["_live_stream_is_system"] = is_system_trigger
	ui["_live_stream_system_title"] = system_title
	ui["_live_stream_sender_device"] = sender_device.strip_edges()
	var user_wrap: MarginContainer = null
	var eff_live_u_display: String = system_title.strip_edges() if (is_system_trigger and system_title.strip_edges() != "") else user_text
	if eff_live_u_display.strip_edges() != "" or not user_attachments.is_empty():
		var u_panel: PanelContainer = PanelContainer.new()
		u_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var u_live_sb: StyleBoxFlat = _make_message_card_style(true)
		if is_system_trigger:
			var sys_live_c: Color = Color("#f59e0b") if ThemeManager.is_dark() else Color("#b45309")
			u_live_sb.border_color = Color(sys_live_c.r, sys_live_c.g, sys_live_c.b, 0.55)
		u_panel.add_theme_stylebox_override("panel", u_live_sb)
		var u_box_live: VBoxContainer = VBoxContainer.new()
		u_box_live.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u_box_live.add_theme_constant_override("separation", 4)
		var live_u_prefix: String = "⚙️ Система:" if is_system_trigger else "Вы:"
		var live_u_col: String = ("#f59e0b" if ThemeManager.is_dark() else "#b45309") if is_system_trigger else ("#38bdf8" if ThemeManager.is_dark() else "#1d4ed8")
		if eff_live_u_display.strip_edges() != "":
			var u_bb: String = GameStyle.format_player_action(eff_live_u_display, current_font_size).strip_edges() if current_mode == "game" else ("[color=%s][b]%s[/b][/color] %s" % [live_u_col, live_u_prefix, CommonStyle.escape_bbcode(eff_live_u_display) if is_system_trigger else CommonStyle.linkify_user_bbcode(eff_live_u_display)])
			u_box_live.add_child(_make_rich_label(u_bb, current_font_size))
		else:
			u_box_live.add_child(_make_rich_label("[color=%s][b]%s[/b][/color]" % [live_u_col, live_u_prefix], current_font_size))
		if not user_attachments.is_empty():
			u_box_live.add_child(_create_attachments_flow(user_attachments, current_font_size, false))
		var s_dev_clean: String = sender_device.strip_edges()
		if s_dev_clean != "" and not is_system_trigger:
			var u_dev_live: Label = Label.new()
			u_dev_live.text = "📱 " + s_dev_clean
			u_dev_live.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			u_dev_live.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			u_dev_live.custom_minimum_size = Vector2(0, 0)
			u_dev_live.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			u_dev_live.add_theme_color_override("font_color", pal["accent"])
			u_dev_live.add_theme_font_size_override("font_size", maxi(12, int(roundf(float(current_font_size) * 0.80))))
			u_box_live.add_child(u_dev_live)
		u_panel.clip_contents = true
		u_panel.add_child(u_box_live)
		user_wrap = MarginContainer.new()
		user_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		user_wrap.clip_contents = true
		user_wrap.add_theme_constant_override("margin_left", 18)
		user_wrap.add_theme_constant_override("margin_right", 6)
		user_wrap.visible = show_now
		user_wrap.add_child(u_panel)
		list.add_child(user_wrap)
		ui["live_stream_user_wrap"] = user_wrap
		ui["live_stream_user_panel"] = u_panel

	var asst_panel: PanelContainer = PanelContainer.new()
	asst_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	asst_panel.clip_contents = true
	var a_sb: StyleBoxFlat = _make_message_card_style(false)
	a_sb.border_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.50)
	asst_panel.add_theme_stylebox_override("panel", a_sb)

	var a_vbox: VBoxContainer = VBoxContainer.new()
	a_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_vbox.add_theme_constant_override("separation", 6)

	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_theme_constant_override("separation", 8)
	var hdr_bb: String = ("[color=%s][b]🎭 Мастер[/b][/color]" % ("#c084fc" if ThemeManager.is_dark() else "#7c3aed")) if current_mode == "game" else ChatStyle.format_assistant_header(current_font_size).strip_edges()
	var hdr_rtl: RichTextLabel = _make_rich_label(hdr_bb, current_font_size)
	hdr_rtl.autowrap_mode = TextServer.AUTOWRAP_OFF
	hdr_rtl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hdr_row.add_child(hdr_rtl)

	var st_lbl: Label = Label.new()
	st_lbl.text = status_text
	st_lbl.visible = status_text.strip_edges() != ""
	st_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_lbl.custom_minimum_size = Vector2(0, 0)
	st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st_lbl.add_theme_color_override("font_color", pal["accent"])
	st_lbl.add_theme_font_size_override("font_size", maxi(12, int(roundf(float(current_font_size) * 0.84))))
	hdr_row.add_child(st_lbl)
	a_vbox.add_child(hdr_row)

	var traces_box: VBoxContainer = VBoxContainer.new()
	traces_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	traces_box.add_theme_constant_override("separation", 6)
	traces_box.visible = false
	a_vbox.add_child(traces_box)

	var body_box: VBoxContainer = VBoxContainer.new()
	body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_box.add_theme_constant_override("separation", 6)
	var wait_lbl: Label = Label.new()
	wait_lbl.text = "⏳ Мастер готовит сцену..." if current_mode == "game" else (status_text if status_text.strip_edges() != "" else "⏳ Формирую ответ...")
	wait_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wait_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wait_lbl.custom_minimum_size = Vector2(0, 0)
	wait_lbl.add_theme_color_override("font_color", pal["text_muted"])
	wait_lbl.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(current_font_size) * 0.90))))
	body_box.add_child(wait_lbl)
	a_vbox.add_child(body_box)
	asst_panel.add_child(a_vbox)

	var asst_wrap: MarginContainer = MarginContainer.new()
	asst_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	asst_wrap.clip_contents = true
	asst_wrap.add_theme_constant_override("margin_left", 0)
	asst_wrap.add_theme_constant_override("margin_right", 6)
	asst_wrap.visible = show_now
	asst_wrap.add_child(asst_panel)
	list.add_child(asst_wrap)

	ui["live_stream_wrap"] = asst_wrap
	ui["live_stream_asst_panel"] = asst_panel
	ui["live_stream_hdr_rtl"] = hdr_rtl
	ui["live_stream_traces_box"] = traces_box
	ui["live_stream_body"] = body_box
	ui["live_stream_status_lbl"] = st_lbl
	ui["_live_stream_user_text"] = user_text
	ui["_live_stream_user_attachments"] = user_attachments.duplicate(true)
	ui["_live_stream_last_traces"] = []
	ui["_live_stream_last_raw"] = ""
	var force_keep_sc: bool = bool(ui.get("_keep_scroll_for_next_live_card", false))
	ui.erase("_keep_scroll_for_next_live_card")
	var allow_auto_init: bool = not force_keep_sc
	if allow_auto_init and user_text == "" and ui.has("messages_scroll"):
		var sc_init: ScrollContainer = ui["messages_scroll"] as ScrollContainer
		if sc_init != null and is_instance_valid(sc_init) and sc_init.visible:
			var dist_init: float = maxf(0.0, get_max_scroll(sc_init) - float(sc_init.scroll_vertical))
			if dist_init > 72.0:
				allow_auto_init = false
	ui["_live_stream_state"] = {
		"committed_len": 0,
		"committed_prefix": "",
		"active_type": "",
		"active_lang": "",
		"active_raw": "",
		"active_node": null,
		"active_code_info": {},
		"active_can_fast_append": false,
		"wait_lbl": wait_lbl,
		"auto_scroll": allow_auto_init
	}
	_enforce_feed_tail_order(ui)
	if show_now and allow_auto_init:
		if user_wrap != null and user_text != "":
			ui["last_user_card"] = user_wrap
		else:
			ui["last_user_card"] = null
		smart_scroll(ui)

static func clear_queued_placeholders(ui: Dictionary) -> void:
	if ui.has("queue_cards_box"):
		var qb: Variant = ui["queue_cards_box"]
		if qb is Node and is_instance_valid(qb):
			(qb as Node).queue_free()
		ui.erase("queue_cards_box")

static func render_queued_placeholders(
	ui: Dictionary,
	queue_items: Array,
	current_mode: String,
	active_gen_mode: String,
	current_font_size: int,
	on_interrupt: Callable,
	on_remove: Callable,
	interrupting_id: String = ""
) -> void:
	if not ui.has("messages_list"):
		return
	var list: VBoxContainer = ui["messages_list"] as VBoxContainer
	if list == null or not is_instance_valid(list):
		return

	var matching: Array[Dictionary] = []
	for gi in range(queue_items.size()):
		var raw_it: Variant = queue_items[gi]
		if raw_it is Dictionary and str((raw_it as Dictionary).get("mode", "")) == current_mode:
			var copy_it: Dictionary = (raw_it as Dictionary).duplicate()
			copy_it["_global_pos"] = gi + 1
			matching.append(copy_it)

	if matching.is_empty():
		clear_queued_placeholders(ui)
		return

	var q_box: VBoxContainer = null
	if ui.has("queue_cards_box") and ui["queue_cards_box"] is VBoxContainer and is_instance_valid(ui["queue_cards_box"]):
		q_box = ui["queue_cards_box"] as VBoxContainer
		for ch in q_box.get_children():
			q_box.remove_child(ch)
			ch.queue_free()
	else:
		q_box = VBoxContainer.new()
		q_box.name = "QueueCardsBox"
		q_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q_box.add_theme_constant_override("separation", 8)
		list.add_child(q_box)
		ui["queue_cards_box"] = q_box

	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var badge_fs: int = maxi(12, int(roundf(float(current_font_size) * 0.82)))
	var btn_fs: int = maxi(12, int(roundf(float(current_font_size) * 0.84)))

	for item in matching:
		var item_id: String = str(item.get("id", ""))
		var g_pos: int = int(item.get("_global_pos", 1))
		var item_text: String = str(item.get("text", ""))
		var target_kind: String = str(item.get("target_kind", current_mode))
		var item_no_ctx: bool = bool(item.get("no_context", false))
		var item_tmp_ctx: bool = bool(item.get("temp_context", false))
		var is_steering_now: bool = (interrupting_id != "" and interrupting_id == item_id)

		# 1. Запланированный запрос пользователя
		var u_panel: PanelContainer = PanelContainer.new()
		u_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u_panel.clip_contents = true
		var u_sb: StyleBoxFlat = _make_message_card_style(true)
		u_sb.bg_color = Color(u_sb.bg_color.r, u_sb.bg_color.g, u_sb.bg_color.b, 0.78)
		u_sb.border_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.42)
		u_panel.add_theme_stylebox_override("panel", u_sb)

		var u_vbox: VBoxContainer = VBoxContainer.new()
		u_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u_vbox.add_theme_constant_override("separation", 4)

		var u_hdr: HBoxContainer = HBoxContainer.new()
		u_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var u_tag_parts: PackedStringArray = PackedStringArray(["⏳ В очереди #%d" % g_pos])
		var item_sdev: String = str(item.get("sender_device", "")).strip_edges()
		if item_sdev != "":
			u_tag_parts.append("📱 " + item_sdev)
		if item_no_ctx:
			u_tag_parts.append("🧹 без контекста")
		elif item_tmp_ctx:
			u_tag_parts.append("🧪 временный")
		var u_badge: Label = Label.new()
		u_badge.text = " · ".join(u_tag_parts)
		u_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u_badge.custom_minimum_size = Vector2(0, 0)
		u_badge.clip_text = true
		u_badge.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		u_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		u_badge.add_theme_color_override("font_color", pal["accent"])
		u_badge.add_theme_font_size_override("font_size", badge_fs)
		u_hdr.add_child(u_badge)
		u_vbox.add_child(u_hdr)

		var q_atts: Array = item.get("attachments", []) if item.get("attachments", []) is Array else []
		if item_text.strip_edges() != "":
			var u_bb: String = GameStyle.format_player_action(item_text, current_font_size).strip_edges() if current_mode == "game" else ("[color=%s][b]Вы:[/b][/color] %s" % ["#38bdf8" if dark else "#1d4ed8", CommonStyle.linkify_user_bbcode(item_text)])
			u_vbox.add_child(_make_rich_label(u_bb, current_font_size))
		else:
			u_vbox.add_child(_make_rich_label("[color=%s][b]Вы:[/b][/color]" % ("#38bdf8" if dark else "#1d4ed8"), current_font_size))
		if not q_atts.is_empty():
			u_vbox.add_child(_create_attachments_flow(q_atts, current_font_size, false))
		u_panel.add_child(u_vbox)

		var u_wrap: MarginContainer = MarginContainer.new()
		u_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u_wrap.clip_contents = true
		u_wrap.add_theme_constant_override("margin_left", 18)
		u_wrap.add_theme_constant_override("margin_right", 6)
		u_wrap.add_child(u_panel)
		q_box.add_child(u_wrap)

		# 2. Плейсхолдер ответа ИИ / Мастера с кнопками «⚡ Вклиниться» и «✕ Убрать»
		var a_panel: PanelContainer = PanelContainer.new()
		a_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a_panel.clip_contents = true
		var a_sb: StyleBoxFlat = _make_message_card_style(false)
		a_sb.bg_color = Color(pal["bg_subtle"].r, pal["bg_subtle"].g, pal["bg_subtle"].b, 0.72 if dark else 0.88)
		a_sb.border_color = Color(pal["border"].r, pal["border"].g, pal["border"].b, 0.85)
		a_panel.add_theme_stylebox_override("panel", a_sb)

		var a_vbox: VBoxContainer = VBoxContainer.new()
		a_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a_vbox.add_theme_constant_override("separation", 6)

		var a_hdr: HBoxContainer = HBoxContainer.new()
		a_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a_hdr.add_theme_constant_override("separation", 8)
		var role_bb: String = ChatStyle.format_assistant_header(current_font_size).strip_edges()
		if target_kind == "sandbox_new" or target_kind == "sandbox_edit":
			role_bb = "[color=%s][b]🎮 Песочница[/b][/color]" % ("#34d399" if dark else "#059669")
		elif current_mode == "game":
			role_bb = "[color=%s][b]🎭 Мастер[/b][/color]" % ("#c084fc" if dark else "#7c3aed")
		var r_rtl: RichTextLabel = _make_rich_label(role_bb, current_font_size)
		r_rtl.autowrap_mode = TextServer.AUTOWRAP_OFF
		r_rtl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		a_hdr.add_child(r_rtl)

		var q_st: Label = Label.new()
		q_st.text = "⚡ Перехватываю генерацию..." if is_steering_now else ("⏳ Ответ в очереди (#%d)" % g_pos)
		q_st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q_st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		q_st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q_st.add_theme_color_override("font_color", pal["accent"] if is_steering_now else pal["text_muted"])
		q_st.add_theme_font_size_override("font_size", badge_fs)
		a_hdr.add_child(q_st)
		a_vbox.add_child(a_hdr)

		var info_lbl: Label = Label.new()
		var cross_note: String = ""
		if active_gen_mode != "" and active_gen_mode != current_mode:
			var other_name: String = "Чате" if active_gen_mode == "chat" else "Игре"
			cross_note = " — сейчас выполняется запрос в %s" % other_name
		info_lbl.text = "⚡ Останавливаем текущий ответ и запускаем этот запрос..." if is_steering_now else ("⏳ Запрос запланирован (позиция #%d в общей очереди%s)." % [g_pos, cross_note])
		info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_lbl.add_theme_color_override("font_color", pal["text_muted"])
		info_lbl.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(current_font_size) * 0.88))))
		a_vbox.add_child(info_lbl)

		var act_row: HFlowContainer = HFlowContainer.new()
		act_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		act_row.add_theme_constant_override("h_separation", 8)
		act_row.add_theme_constant_override("v_separation", 6)

		var steer_btn: Button = Button.new()
		steer_btn.text = "⚡ Вклиниться"
		steer_btn.tooltip_text = "Остановить текущий ответ (сохранив написанное в контекст) и сразу выполнить этот запрос"
		steer_btn.disabled = is_steering_now
		steer_btn.custom_minimum_size = Vector2(0, 28)
		steer_btn.add_theme_font_size_override("font_size", btn_fs)
		_apply_compact_action_btn_style(steer_btn, pal, 10, 4)
		var st_sb: StyleBoxFlat = steer_btn.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
		st_sb.bg_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.16 if dark else 0.12)
		st_sb.border_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.55)
		steer_btn.add_theme_stylebox_override("normal", st_sb)
		steer_btn.add_theme_color_override("font_color", pal["accent"])
		var cap_id: String = item_id
		steer_btn.pressed.connect(func():
			if on_interrupt.is_valid():
				on_interrupt.call(cap_id)
		)
		act_row.add_child(steer_btn)

		var rem_btn: Button = Button.new()
		rem_btn.text = "✕ Убрать"
		rem_btn.tooltip_text = "Удалить этот запрос из очереди"
		rem_btn.disabled = is_steering_now
		rem_btn.custom_minimum_size = Vector2(0, 28)
		rem_btn.add_theme_font_size_override("font_size", btn_fs)
		_apply_compact_action_btn_style(rem_btn, pal, 10, 4)
		rem_btn.pressed.connect(func():
			if on_remove.is_valid():
				on_remove.call(cap_id)
		)
		act_row.add_child(rem_btn)

		a_vbox.add_child(act_row)
		a_panel.add_child(a_vbox)

		var a_wrap: MarginContainer = MarginContainer.new()
		a_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a_wrap.clip_contents = true
		a_wrap.add_theme_constant_override("margin_left", 0)
		a_wrap.add_theme_constant_override("margin_right", 6)
		a_wrap.add_child(a_panel)
		q_box.add_child(a_wrap)

	_enforce_feed_tail_order(ui)

static func sync_live_stream_traces(ui: Dictionary, traces: Array, current_font_size: int, on_copy_text: Callable = Callable()) -> void:
	ui["_live_stream_last_traces"] = traces
	if not ui.has("live_stream_traces_box"):
		return
	var tb_var: Variant = ui["live_stream_traces_box"]
	if not (tb_var is VBoxContainer) or not is_instance_valid(tb_var):
		return
	var traces_box: VBoxContainer = tb_var as VBoxContainer
	for ch in traces_box.get_children():
		traces_box.remove_child(ch)
		ch.queue_free()
	var has_running: bool = false
	for tr_var in traces:
		if tr_var is Dictionary:
			var tr_d: Dictionary = tr_var as Dictionary
			if bool(tr_d.get("running", false)):
				has_running = true
			traces_box.add_child(_create_mcp_trace_card(tr_d, current_font_size, on_copy_text))
	traces_box.visible = traces_box.get_child_count() > 0
	var st_var: Variant = ui.get("_live_stream_state", null)
	if st_var is Dictionary:
		var st: Dictionary = st_var as Dictionary
		var wl_var: Variant = st.get("wait_lbl", null)
		if wl_var is Label and is_instance_valid(wl_var) and (wl_var as Label).visible:
			if has_running:
				(wl_var as Label).text = "⏳ Выполняю инструмент..."
	pin_live_stream_bottom_if_needed(ui)

static func reset_live_stream_body_for_next_step(ui: Dictionary, status_text: String, current_font_size: int) -> void:
	if ui.has("live_stream_status_lbl") and ui["live_stream_status_lbl"] is Label and is_instance_valid(ui["live_stream_status_lbl"]):
		var st_l: Label = ui["live_stream_status_lbl"] as Label
		st_l.text = status_text
		st_l.visible = status_text.strip_edges() != ""
	if not ui.has("live_stream_body"):
		return
	var body_var: Variant = ui["live_stream_body"]
	if not (body_var is VBoxContainer) or not is_instance_valid(body_var):
		return
	var body_box: VBoxContainer = body_var as VBoxContainer
	var st: Dictionary = ui.get("_live_stream_state", {}) as Dictionary
	var keep_auto: bool = bool(st.get("auto_scroll", true))
	_reset_live_stream_body(body_box, st)
	st["auto_scroll"] = keep_auto
	var pal: Dictionary = ThemeManager.get_palette()
	var wait_lbl: Label = Label.new()
	wait_lbl.text = status_text if status_text.strip_edges() != "" else "⏳ Формирую ответ..."
	wait_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wait_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wait_lbl.custom_minimum_size = Vector2(0, 0)
	wait_lbl.add_theme_color_override("font_color", pal["text_muted"])
	wait_lbl.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(current_font_size) * 0.90))))
	body_box.add_child(wait_lbl)
	st["wait_lbl"] = wait_lbl
	ui["_live_stream_state"] = st

static func _heal_live_inline_md(s: String) -> String:
	if s == "":
		return ""
	var out: String = s
	var ticks: int = 0
	var bolds: int = 0
	var strikes: int = 0
	var in_code: bool = false
	var i: int = 0
	while i < out.length():
		var ch: String = out.substr(i, 1)
		if ch == "\\":
			i += 2
			continue
		if ch == "`":
			ticks += 1
			in_code = not in_code
			i += 1
			continue
		if not in_code and i + 1 < out.length():
			var p: String = out.substr(i, 2)
			if p == "**":
				bolds += 1
				i += 2
				continue
			if p == "~~":
				strikes += 1
				i += 2
				continue
		i += 1
	if ticks % 2 == 1:
		out += "`"
	else:
		if bolds % 2 == 1:
			out += "*" if out.ends_with("*") else "**"
		if strikes % 2 == 1:
			out += "~" if out.ends_with("~") else "~~"
	return out

static func pin_live_stream_bottom_if_needed(ui: Dictionary) -> void:
	if not bool(ui.get("_is_generating_now", false)) or not ui.has("_live_stream_state") or not ui.has("messages_scroll"):
		return
	if Time.get_ticks_msec() < int(ui.get("_user_scrolling_until_ms", 0)):
		return
	var st_var: Variant = ui["_live_stream_state"]
	if not (st_var is Dictionary):
		return
	var st: Dictionary = st_var as Dictionary
	if not bool(st.get("auto_scroll", false)):
		return
	var sc: ScrollContainer = ui["messages_scroll"] as ScrollContainer
	if sc == null or not is_instance_valid(sc) or not sc.visible:
		return
	var max_sc: float = get_max_scroll(sc)
	if max_sc > float(sc.scroll_vertical) + 1.0:
		var target_v: int = int(roundf(max_sc))
		var diff_v: float = max_sc - float(sc.scroll_vertical)
		ui["_programmatic_scroll_until_ms"] = Time.get_ticks_msec() + 90
		if diff_v <= 40.0 or diff_v >= 140.0:
			sc.scroll_vertical = target_v
		else:
			sc.scroll_vertical = int(roundf(lerpf(float(sc.scroll_vertical), max_sc, 0.72)))
	st["last_pinned_v"] = sc.scroll_vertical

static func refresh_live_stream_theme(ui: Dictionary, current_font_size: int, on_copy_text: Callable = Callable()) -> void:
	if not ui.has("live_stream_wrap") or not is_instance_valid(ui["live_stream_wrap"]):
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var cur_m: String = str(ui.get("live_stream_mode", "chat"))
	if ui.has("live_stream_user_panel") and ui["live_stream_user_panel"] is PanelContainer and is_instance_valid(ui["live_stream_user_panel"]):
		var up: PanelContainer = ui["live_stream_user_panel"] as PanelContainer
		var is_sys_rt: bool = bool(ui.get("_live_stream_is_system", false))
		var sys_tit_rt: String = str(ui.get("_live_stream_system_title", "")).strip_edges()
		var u_rt_sb: StyleBoxFlat = _make_message_card_style(true)
		if is_sys_rt:
			var sys_rc: Color = Color("#f59e0b") if dark else Color("#b45309")
			u_rt_sb.border_color = Color(sys_rc.r, sys_rc.g, sys_rc.b, 0.55)
		up.add_theme_stylebox_override("panel", u_rt_sb)
		for ch in up.get_children():
			up.remove_child(ch)
			ch.queue_free()
		var u_box_live: VBoxContainer = VBoxContainer.new()
		u_box_live.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u_box_live.add_theme_constant_override("separation", 4)
		var u_txt: String = sys_tit_rt if (is_sys_rt and sys_tit_rt != "") else str(ui.get("_live_stream_user_text", ""))
		var u_atts_v: Variant = ui.get("_live_stream_user_attachments", [])
		var u_atts: Array = u_atts_v as Array if u_atts_v is Array else []
		var u_rt_pfx: String = "⚙️ Система:" if is_sys_rt else "Вы:"
		var u_rt_col: String = ("#f59e0b" if dark else "#b45309") if is_sys_rt else ("#38bdf8" if dark else "#1d4ed8")
		if u_txt.strip_edges() != "":
			var u_bb: String = GameStyle.format_player_action(u_txt, current_font_size).strip_edges() if cur_m == "game" else ("[color=%s][b]%s[/b][/color] %s" % [u_rt_col, u_rt_pfx, CommonStyle.escape_bbcode(u_txt) if is_sys_rt else CommonStyle.linkify_user_bbcode(u_txt)])
			u_box_live.add_child(_make_rich_label(u_bb, current_font_size))
		else:
			u_box_live.add_child(_make_rich_label("[color=%s][b]%s[/b][/color]" % [u_rt_col, u_rt_pfx], current_font_size))
		if not u_atts.is_empty():
			u_box_live.add_child(_create_attachments_flow(u_atts, current_font_size, false))
		up.add_child(u_box_live)
	if ui.has("live_stream_asst_panel") and ui["live_stream_asst_panel"] is PanelContainer and is_instance_valid(ui["live_stream_asst_panel"]):
		var ap: PanelContainer = ui["live_stream_asst_panel"] as PanelContainer
		var a_sb: StyleBoxFlat = _make_message_card_style(false)
		a_sb.border_color = Color(pal["accent"].r, pal["accent"].g, pal["accent"].b, 0.50)
		ap.add_theme_stylebox_override("panel", a_sb)
	if ui.has("live_stream_hdr_rtl") and ui["live_stream_hdr_rtl"] is RichTextLabel and is_instance_valid(ui["live_stream_hdr_rtl"]):
		var h_rtl: RichTextLabel = ui["live_stream_hdr_rtl"] as RichTextLabel
		h_rtl.text = ("[color=%s][b]🎭 Мастер[/b][/color]" % ("#c084fc" if dark else "#7c3aed")) if cur_m == "game" else ChatStyle.format_assistant_header(current_font_size).strip_edges()
		h_rtl.add_theme_color_override("default_color", pal["text"])
	if ui.has("live_stream_status_lbl") and ui["live_stream_status_lbl"] is Label and is_instance_valid(ui["live_stream_status_lbl"]):
		(ui["live_stream_status_lbl"] as Label).add_theme_color_override("font_color", pal["accent"])
	var last_tr_v: Variant = ui.get("_live_stream_last_traces", [])
	if last_tr_v is Array and not (last_tr_v as Array).is_empty():
		sync_live_stream_traces(ui, last_tr_v as Array, current_font_size, on_copy_text)
	if ui.has("live_stream_body") and ui["live_stream_body"] is VBoxContainer and is_instance_valid(ui["live_stream_body"]):
		var body_box: VBoxContainer = ui["live_stream_body"] as VBoxContainer
		var st_v: Variant = ui.get("_live_stream_state", null)
		var st: Dictionary = st_v as Dictionary if st_v is Dictionary else {}
		var keep_auto: bool = bool(st.get("auto_scroll", true))
		var last_raw: String = str(ui.get("_live_stream_last_raw", ""))
		var st_txt: String = (ui["live_stream_status_lbl"] as Label).text if (ui.has("live_stream_status_lbl") and ui["live_stream_status_lbl"] is Label and is_instance_valid(ui["live_stream_status_lbl"])) else ""
		_reset_live_stream_body(body_box, st)
		st["auto_scroll"] = keep_auto
		ui["_live_stream_state"] = st
		if last_raw.strip_edges() != "":
			update_live_stream_card(ui, last_raw, st_txt, current_font_size, on_copy_text, true)
		else:
			var wait_lbl: Label = Label.new()
			wait_lbl.text = st_txt if st_txt.strip_edges() != "" else ("⏳ Мастер готовит сцену..." if cur_m == "game" else "⏳ Формирую ответ...")
			wait_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wait_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			wait_lbl.custom_minimum_size = Vector2(0, 0)
			wait_lbl.add_theme_color_override("font_color", pal["text_muted"])
			wait_lbl.add_theme_font_size_override("font_size", maxi(13, int(roundf(float(current_font_size) * 0.90))))
			body_box.add_child(wait_lbl)
			st["wait_lbl"] = wait_lbl
			ui["_live_stream_state"] = st

static func update_live_stream_card(ui: Dictionary, raw_text: String, status_text: String, current_font_size: int, on_copy_text: Callable = Callable(), pre_cleaned: bool = false) -> void:
	ui.erase("_prepend_lock")
	ui["_live_stream_last_raw"] = raw_text if pre_cleaned else clean_live_stream_preview(raw_text)
	if not ui.has("live_stream_body"):
		return
	var body_var: Variant = ui["live_stream_body"]
	if not (body_var is VBoxContainer) or not is_instance_valid(body_var):
		return
	var body_box: VBoxContainer = body_var as VBoxContainer
	if ui.has("live_stream_status_lbl") and ui["live_stream_status_lbl"] is Label and is_instance_valid(ui["live_stream_status_lbl"]):
		var st_lbl: Label = ui["live_stream_status_lbl"] as Label
		if st_lbl.text != status_text:
			st_lbl.text = status_text
			st_lbl.visible = status_text.strip_edges() != ""

	var preview: String = raw_text if pre_cleaned else clean_live_stream_preview(raw_text)
	if preview.find("\r") != -1:
		preview = preview.replace("\r\n", "\n")
	if preview == "":
		var st_empty: Dictionary = ui.get("_live_stream_state", {}) as Dictionary
		var w_empty_v: Variant = st_empty.get("wait_lbl", null)
		if w_empty_v is Label and is_instance_valid(w_empty_v) and status_text.strip_edges() != "":
			(w_empty_v as Label).text = status_text
		return

	var state: Dictionary = ui.get("_live_stream_state", {}) as Dictionary
	if state.is_empty():
		state = {
			"committed_len": 0,
			"committed_prefix": "",
			"active_type": "",
			"active_lang": "",
			"active_raw": "",
			"active_node": null,
			"active_code_info": {},
			"active_can_fast_append": false,
			"wait_lbl": null,
			"auto_scroll": true
		}
		ui["_live_stream_state"] = state

	# Если пользователь сам докрутил обратно до низа — возобновляем автопрокрутку (но НЕ сбрасываем её из-за роста контента!)
	if ui.has("messages_scroll"):
		var sc_chk: ScrollContainer = ui["messages_scroll"] as ScrollContainer
		if sc_chk != null and is_instance_valid(sc_chk) and sc_chk.visible:
			var dist_b: float = maxf(0.0, get_max_scroll(sc_chk) - float(sc_chk.scroll_vertical))
			var user_busy: bool = Time.get_ticks_msec() < int(ui.get("_user_scrolling_until_ms", 0))
			if not user_busy and dist_b <= 20.0:
				state["auto_scroll"] = true

	var w_lbl_v: Variant = state.get("wait_lbl", null)
	if w_lbl_v is Node and is_instance_valid(w_lbl_v):
		var w_node: Node = w_lbl_v as Node
		if w_node.get_parent() == body_box:
			body_box.remove_child(w_node)
		w_node.queue_free()
		state["wait_lbl"] = null

	# Если префикс сдвинулся (например, вырезался служебный тег <mcp_call>), безопасно сбрасываем инкрементальное состояние
	var pos: int = int(state.get("committed_len", 0))
	var comm_pref: String = str(state.get("committed_prefix", ""))
	if pos > preview.length() or (pos > 0 and not preview.begins_with(comm_pref)):
		_reset_live_stream_body(body_box, state)
		pos = 0

	var active_type: String = str(state.get("active_type", ""))
	var plen: int = preview.length()

	while pos < plen:
		if active_type != "code":
			while pos < plen and preview.substr(pos, 1) == "\n":
				pos += 1
			if pos >= plen:
				break

		if active_type == "code":
			var close_idx: int = -1
			var close_end: int = -1
			if preview.substr(pos, 3) == "```":
				var nl0: int = preview.find("\n", pos + 3)
				if nl0 != -1 and preview.substr(pos + 3, nl0 - (pos + 3)).strip_edges() == "":
					close_idx = pos
					close_end = nl0 + 1
			if close_idx == -1:
				var search_from: int = pos
				while true:
					var cf: int = preview.find("\n```", search_from)
					if cf == -1:
						break
					var nl_after: int = preview.find("\n", cf + 4)
					if nl_after == -1:
						var rest_after: String = preview.substr(cf + 4)
						if rest_after.strip_edges() != "":
							# Модель забыла перенос строки после закрывающих ``` (например ```Текст)
							close_idx = cf
							close_end = cf + 4
						break
					var after_seg: String = preview.substr(cf + 4, nl_after - (cf + 4)).strip_edges()
					if after_seg == "":
						close_idx = cf
						close_end = nl_after + 1
						break
					# Закрывающий ``` склеен с продолжением текста на той же строке
					close_idx = cf
					close_end = cf + 4
					break
			if close_idx != -1:
				var final_code: String = preview.substr(pos, close_idx - pos)
				var c_info: Dictionary = state.get("active_code_info", {}) as Dictionary
				_finalize_live_code_panel(c_info, final_code, on_copy_text)
				pos = close_end
				active_type = ""
				state["active_type"] = ""
				state["active_lang"] = ""
				state["active_raw"] = ""
				state["active_node"] = null
				state["active_code_info"] = {}
				state["active_can_fast_append"] = false
				continue
			break
		else:
			var para_break: int = preview.find("\n\n", pos)
			var fence_idx: int = -1
			if preview.substr(pos, 3) == "```":
				fence_idx = pos
			else:
				var nf: int = preview.find("\n```", pos)
				if nf != -1:
					fence_idx = nf + 1

			if fence_idx != -1 and (para_break == -1 or fence_idx <= para_break):
				var hdr_nl: int = preview.find("\n", fence_idx)
				if hdr_nl == -1:
					break
				if fence_idx > pos:
					var pre_prose: String = preview.substr(pos, fence_idx - pos).strip_edges()
					if pre_prose != "":
						var pre_segs: Array[Dictionary] = _split_markdown_segments(pre_prose)
						var p_node: Variant = state.get("active_node", null)
						if pre_segs.size() == 1 and str(pre_segs[0].get("type", "")) == "prose":
							if p_node is RichTextLabel and is_instance_valid(p_node):
								(p_node as RichTextLabel).text = CommonStyle.markdown_to_bbcode(pre_prose, current_font_size)
							else:
								body_box.add_child(_make_rich_label(CommonStyle.markdown_to_bbcode(pre_prose, current_font_size), current_font_size))
						else:
							if p_node is Node and is_instance_valid(p_node):
								var pn_c: Node = p_node as Node
								if pn_c.get_parent() == body_box:
									body_box.remove_child(pn_c)
								pn_c.queue_free()
							_append_rendered_segments(body_box, pre_prose, current_font_size, on_copy_text)
				var lang_s: String = preview.substr(fence_idx + 3, hdr_nl - (fence_idx + 3)).strip_edges()
				var cp: Dictionary = _create_live_code_panel(lang_s, current_font_size)
				body_box.add_child(cp["panel"] as PanelContainer)
				pos = hdr_nl + 1
				active_type = "code"
				state["active_type"] = "code"
				state["active_lang"] = lang_s
				state["active_raw"] = ""
				state["active_node"] = cp["panel"]
				state["active_code_info"] = cp
				state["active_can_fast_append"] = false
				continue
			elif para_break != -1:
				var para_txt: String = preview.substr(pos, para_break - pos).strip_edges()
				if para_txt != "":
					var p_segs: Array[Dictionary] = _split_markdown_segments(para_txt)
					var p_node2: Variant = state.get("active_node", null)
					if p_segs.size() == 1 and str(p_segs[0].get("type", "")) == "prose":
						if p_node2 is RichTextLabel and is_instance_valid(p_node2):
							(p_node2 as RichTextLabel).text = CommonStyle.markdown_to_bbcode(para_txt, current_font_size)
						else:
							body_box.add_child(_make_rich_label(CommonStyle.markdown_to_bbcode(para_txt, current_font_size), current_font_size))
					else:
						if p_node2 is Node and is_instance_valid(p_node2):
							var pn2_c: Node = p_node2 as Node
							if pn2_c.get_parent() == body_box:
								body_box.remove_child(pn2_c)
							pn2_c.queue_free()
						_append_rendered_segments(body_box, para_txt, current_font_size, on_copy_text)
				pos = para_break + 2
				active_type = ""
				state["active_type"] = ""
				state["active_raw"] = ""
				state["active_node"] = null
				state["active_can_fast_append"] = false
				continue
			else:
				break

	state["committed_len"] = pos
	state["committed_prefix"] = preview.substr(0, pos)

	var tail: String = preview.substr(pos) if pos < plen else ""
	if active_type == "code":
		var prev_code: String = str(state.get("active_raw", ""))
		if tail != prev_code:
			var c_info2: Dictionary = state.get("active_code_info", {}) as Dictionary
			var c_rtl: RichTextLabel = c_info2.get("code_rtl", null) as RichTextLabel
			if c_rtl != null and is_instance_valid(c_rtl):
				if prev_code != "" and tail.begins_with(prev_code):
					var d_code: String = tail.substr(prev_code.length())
					c_rtl.append_text("[code]" + CommonStyle.escape_bbcode(d_code) + "[/code]")
				else:
					c_rtl.text = "[code]" + CommonStyle.escape_bbcode(tail) + "[/code]"
			var live_lines: int = maxi(1, tail.count("\n") + 1)
			var st_lv: Dictionary = c_info2.get("st_live", {}) as Dictionary
			if live_lines != int(st_lv.get("lines", 1)):
				st_lv["lines"] = live_lines
				var lv_lang: String = str(c_info2.get("lang", ""))
				var lv_diff_labels: PackedStringArray = _compute_diff_line_labels(tail, lv_lang)
				var lv_dt_box: Variant = c_info2.get("diff_types_box", null)
				if lv_dt_box is Dictionary and not lv_diff_labels.is_empty():
					(lv_dt_box as Dictionary)["types"] = _compute_diff_line_types(tail, lv_lang)
					(lv_dt_box as Dictionary)["labels"] = lv_diff_labels
					var lv_dbg: Variant = c_info2.get("diff_bg", null)
					if lv_dbg is Control and is_instance_valid(lv_dbg):
						(lv_dbg as Control).queue_redraw()
				var g_ctrl: Control = c_info2.get("gutter", null) as Control
				if g_ctrl != null and is_instance_valid(g_ctrl):
					_update_gutter_numbers(g_ctrl, live_lines, int(c_info2.get("code_fs", ThemeManager.get_code_font_size(current_font_size))), lv_diff_labels)
			var sf_lv: Variant = c_info2.get("sync_layout_fn", Callable())
			if sf_lv is Callable and (sf_lv as Callable).is_valid():
				(sf_lv as Callable).call_deferred()
			state["active_raw"] = tail
	else:
		var pending_fence: int = -1
		if tail.begins_with("```") or tail == "`" or tail == "``":
			pending_fence = 0
		else:
			var pf: int = tail.find("\n```")
			if pf != -1:
				pending_fence = pf
			else:
				var last_nl_t: int = tail.rfind("\n")
				if last_nl_t != -1:
					var last_ln_t: String = tail.substr(last_nl_t + 1).strip_edges()
					if last_ln_t == "`" or last_ln_t == "``":
						pending_fence = last_nl_t
		var render_tail: String = (tail.substr(0, pending_fence) if pending_fence != -1 else tail).strip_edges(true, false)
		if render_tail != "":
			var prev_prose: String = str(state.get("active_raw", ""))
			if render_tail != prev_prose:
				var a_node: Variant = state.get("active_node", null)
				var a_rtl: RichTextLabel = a_node as RichTextLabel if (a_node is RichTextLabel and is_instance_valid(a_node)) else null
				if a_rtl == null:
					a_rtl = _make_rich_label("", current_font_size)
					body_box.add_child(a_rtl)
					state["active_node"] = a_rtl
					state["active_type"] = "prose"
					prev_prose = ""
				if prev_prose != "" and render_tail.begins_with(prev_prose) and bool(state.get("active_can_fast_append", false)):
					var d_txt: String = render_tail.substr(prev_prose.length())
					if not _has_md_syntax_char(d_txt):
						a_rtl.append_text(d_txt)
						state["active_raw"] = render_tail
					else:
						a_rtl.text = CommonStyle.markdown_to_bbcode(_heal_live_inline_md(render_tail), current_font_size)
						state["active_raw"] = render_tail
						state["active_can_fast_append"] = _can_fast_append_prose(render_tail)
				else:
					a_rtl.text = CommonStyle.markdown_to_bbcode(_heal_live_inline_md(render_tail), current_font_size)
					state["active_raw"] = render_tail
					state["active_can_fast_append"] = _can_fast_append_prose(render_tail)

static func build_plain_transcript(log_arr: Array, current_mode: String) -> String:
	var parts: Array[String] = []
	for entry_var in log_arr:
		if not (entry_var is Dictionary):
			continue
		var e: Dictionary = entry_var
		var act: String = str(e.get("action", "")).strip_edges()
		if act != "":
			var prefix: String = "➤ " if current_mode == "game" else ("⚙️ Система: " if bool(e.get("is_system_trigger", false)) else "Вы: ")
			parts.append(prefix + clean_text_for_copy(act))
		var narr: String = str(e.get("narrative", "")).strip_edges()
		if narr != "":
			parts.append(clean_text_for_copy(narr))
	return "\n\n".join(parts)

static func render_log(narrative_box: RichTextLabel, log_arr: Array, current_mode: String, current_font_size: int) -> void:
	narrative_box.clear()
	for i in range(log_arr.size()):
		var e: Dictionary = log_arr[i]
		if str(e.get("action", "")) != "":
			if current_mode == "game":
				narrative_box.append_text(GameStyle.format_player_action(str(e["action"]), current_font_size))
			else:
				narrative_box.append_text(ChatStyle.format_user_message(str(e["action"]), current_font_size))
		var formatted_narrative: String = CommonStyle.format_bbcode(str(e.get("narrative", "")))
		var asst_prefix: String = "" if current_mode == "game" else ChatStyle.format_assistant_header(current_font_size)
		narrative_box.append_text(asst_prefix + formatted_narrative + "\n\n")

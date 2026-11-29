class_name NarrativeManager
extends RefCounted

static var _copy_icon_light: ImageTexture = null
static var _copy_icon_dark: ImageTexture = null
static var _check_icon: ImageTexture = null
static var _re_bbcode: RegEx = null
static var _re_entity: RegEx = null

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

static func _create_copy_icon_button(text_to_copy: String, on_copy_text: Callable) -> Button:
	_ensure_assets()
	var pal: Dictionary = ThemeManager.get_palette()
	var btn: Button = Button.new()
	btn.text = ""
	btn.icon = _copy_icon_dark if ThemeManager.is_dark() else _copy_icon_light
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.custom_minimum_size = Vector2(28, 28)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	btn.tooltip_text = "Копировать сообщение"
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP

	var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
	normal_sb.bg_color = Color(0, 0, 0, 0)
	normal_sb.border_color = pal["border"]
	normal_sb.set_border_width_all(1)
	normal_sb.set_corner_radius_all(6)
	normal_sb.content_margin_left = 4
	normal_sb.content_margin_right = 4
	normal_sb.content_margin_top = 4
	normal_sb.content_margin_bottom = 4

	var hover_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = pal["bg_subtle"]
	hover_sb.border_color = pal["accent"]

	var pressed_sb: StyleBoxFlat = hover_sb.duplicate() as StyleBoxFlat
	pressed_sb.bg_color = pal["bg_hover"]

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)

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

static func _make_rich_label(bbcode_text: String, font_size: int) -> RichTextLabel:
	var rtl: RichTextLabel = RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.selection_enabled = true
	rtl.context_menu_enabled = true
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.mouse_filter = Control.MOUSE_FILTER_PASS
	rtl.add_theme_font_size_override("normal_font_size", font_size)
	rtl.add_theme_font_size_override("bold_font_size", font_size)
	rtl.add_theme_font_size_override("italics_font_size", font_size)
	rtl.add_theme_font_size_override("bold_italics_font_size", font_size)
	rtl.add_theme_font_size_override("mono_font_size", font_size)
	rtl.text = bbcode_text
	return rtl

static func _make_message_card_style(is_user: bool) -> StyleBoxFlat:
	var pal: Dictionary = ThemeManager.get_palette()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if is_user:
		sb.bg_color = pal["bg_subtle"]
		sb.border_color = pal["border"]
	else:
		sb.bg_color = pal["bg_panel"]
		sb.border_color = pal["border"]
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

static func render_messages(ui: Dictionary, log_arr: Array, current_mode: String, current_font_size: int, on_toggle_think: Callable, on_copy_text: Callable) -> void:
	if not ui.has("messages_list"):
		if ui.has("narrative_box"):
			render_log(ui["narrative_box"], log_arr, current_mode, current_font_size)
		return

	var list: VBoxContainer = ui["messages_list"]
	var stream_box: RichTextLabel = ui.get("narrative_box", null)

	for child in list.get_children():
		if child != stream_box:
			child.queue_free()

	if stream_box != null:
		stream_box.clear()
		stream_box.visible = false

	var pal: Dictionary = ThemeManager.get_palette()
	var muted_col: Color = pal["text_muted"]
	var accent_col: Color = pal["accent"]

	for i in range(log_arr.size()):
		var entry_var: Variant = log_arr[i]
		if not (entry_var is Dictionary):
			continue
		var e: Dictionary = entry_var

		var action_text: String = str(e.get("action", "")).strip_edges()
		if action_text != "":
			var user_panel: PanelContainer = PanelContainer.new()
			user_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			user_panel.add_theme_stylebox_override("panel", _make_message_card_style(true))

			var u_row: HBoxContainer = HBoxContainer.new()
			u_row.add_theme_constant_override("separation", 8)
			var u_bbcode: String = ""
			if current_mode == "game":
				u_bbcode = GameStyle.format_player_action(action_text, current_font_size).strip_edges()
			else:
				u_bbcode = ChatStyle.format_user_message(action_text, current_font_size).strip_edges()
			var u_rtl: RichTextLabel = _make_rich_label(u_bbcode, current_font_size)
			u_row.add_child(u_rtl)
			u_row.add_child(_create_copy_icon_button(action_text, on_copy_text))
			user_panel.add_child(u_row)
			list.add_child(user_panel)

		var raw_narrative: String = str(e.get("narrative", "")).strip_edges()
		if raw_narrative != "":
			var asst_panel: PanelContainer = PanelContainer.new()
			asst_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			asst_panel.add_theme_stylebox_override("panel", _make_message_card_style(false))

			var a_vbox: VBoxContainer = VBoxContainer.new()
			a_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			a_vbox.add_theme_constant_override("separation", 6)

			var a_row: HBoxContainer = HBoxContainer.new()
			a_row.add_theme_constant_override("separation", 8)

			var formatted_narrative: String = CommonStyle.format_bbcode(raw_narrative)
			var asst_prefix: String = "" if current_mode == "game" else ChatStyle.format_assistant_header(current_font_size)
			var a_rtl: RichTextLabel = _make_rich_label(asst_prefix + formatted_narrative, current_font_size)
			a_row.add_child(a_rtl)
			a_row.add_child(_create_copy_icon_button(raw_narrative, on_copy_text))
			a_vbox.add_child(a_row)

			var saved_model: String = str(e.get("model", ""))
			var saved_addr: String = str(e.get("address", ""))
			var addr_badge: String = (" (" + saved_addr + ")") if saved_addr != "" else ""
			var meta_line: String = ""
			var stats_var: Variant = e.get("stats", {})
			var thinking_str: String = str(e.get("thinking", "")).strip_edges()

			if stats_var is Dictionary and (stats_var as Dictionary).size() > 0:
				var st: Dictionary = stats_var
				meta_line = "🤖 %s%s | ⏱️ %.1fs | 🔢 %d tok" % [
					saved_model,
					addr_badge,
					float(st.get("content_time", 0.0)),
					int(st.get("content_tokens", 0))
				]
			elif str(e.get("meta", "")) != "":
				meta_line = str(e.get("meta", ""))

			if meta_line != "" or thinking_str != "":
				var footer_row: HBoxContainer = HBoxContainer.new()
				footer_row.add_theme_constant_override("separation", 8)
				if meta_line != "":
					var meta_lbl: Label = Label.new()
					meta_lbl.text = meta_line
					meta_lbl.modulate = muted_col
					meta_lbl.add_theme_font_size_override("font_size", max(11, current_font_size - 3))
					meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					footer_row.add_child(meta_lbl)

				if thinking_str != "":
					var expanded: bool = bool(e.get("thinking_expanded", false))
					var th_btn: Button = Button.new()
					var th_tok: int = int((stats_var as Dictionary).get("thinking_tokens", 0)) if stats_var is Dictionary else 0
					var th_time: float = float((stats_var as Dictionary).get("thinking_time", 0.0)) if stats_var is Dictionary else 0.0
					th_btn.text = ("▲ Скрыть мысли" if expanded else "▼ Мысли (%.1fs · %d tok)" % [th_time, th_tok])
					th_btn.flat = true
					th_btn.modulate = accent_col
					th_btn.add_theme_font_size_override("font_size", max(11, current_font_size - 3))
					var idx_capture: int = i
					th_btn.pressed.connect(func():
						if on_toggle_think.is_valid():
							on_toggle_think.call(idx_capture)
					)
					footer_row.add_child(th_btn)

				a_vbox.add_child(footer_row)

			if thinking_str != "" and bool(e.get("thinking_expanded", false)):
				var th_panel: PanelContainer = PanelContainer.new()
				var th_sb: StyleBoxFlat = _make_message_card_style(true)
				th_panel.add_theme_stylebox_override("panel", th_sb)
				var th_rtl: RichTextLabel = _make_rich_label(
					"[color=#8b96ac]💭 Ход мыслей:\n" + thinking_str + "[/color]",
					max(12, current_font_size - 2)
				)
				th_panel.add_child(th_rtl)
				a_vbox.add_child(th_panel)

			asst_panel.add_child(a_vbox)
			list.add_child(asst_panel)

	if stream_box != null and stream_box.get_parent() == list:
		list.move_child(stream_box, list.get_child_count() - 1)

	scroll_to_bottom(ui)

static func scroll_to_bottom(ui: Dictionary) -> void:
	if not ui.has("messages_scroll"):
		return
	var sc: ScrollContainer = ui["messages_scroll"]
	if not is_instance_valid(sc):
		return
	sc.call_deferred("set", "scroll_vertical", 9999999)

static func build_plain_transcript(log_arr: Array, current_mode: String) -> String:
	var parts: Array[String] = []
	for entry_var in log_arr:
		if not (entry_var is Dictionary):
			continue
		var e: Dictionary = entry_var
		var act: String = str(e.get("action", "")).strip_edges()
		if act != "":
			var prefix: String = "➤ " if current_mode == "game" else "Вы: "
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

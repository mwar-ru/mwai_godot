class_name ChoiceButtonManager
extends RefCounted

var choices_container: VBoxContainer
var quest: QuestEngine
var story: StoryController
var on_choice_selected: Callable
var on_save_quest_clicked: Callable
var on_reset_menu_clicked: Callable

func _init(container: VBoxContainer, p_quest: QuestEngine, p_story: StoryController, on_choice: Callable, on_save: Callable, on_reset: Callable) -> void:
	choices_container = container
	quest = p_quest
	story = p_story
	on_choice_selected = on_choice
	on_save_quest_clicked = on_save
	on_reset_menu_clicked = on_reset

static func _escape_bb(s: String) -> String:
	return s.replace("[", "[lb]")

func _create_choice_card(icon_prefix: String, title_text: String, preview_text: String, callback: Callable) -> PanelContainer:
	var pal: Dictionary = ThemeManager.get_palette()
	var norm_sb: StyleBoxFlat = GameStyle.create_choice_button_style()
	var hov_sb: StyleBoxFlat = GameStyle.create_choice_button_hover_style()

	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, GameStyle.CHOICE_MIN_H)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_theme_stylebox_override("panel", norm_sb)

	var title_sz: int = CommonStyle.ui_font_size(GameStyle.CHOICE_TITLE_FONT_DELTA, 12)
	var prev_sz: int = CommonStyle.ui_font_size(GameStyle.CHOICE_PREVIEW_FONT_DELTA, 11)
	var title_hex: String = (pal["text"] as Color).to_html(false)
	var muted_hex: String = (pal["text_muted"] as Color).to_html(false)

	var bb: String = "[font_size=%d][color=#%s]%s%s%s[/color][/font_size]" % [
		title_sz, title_hex, icon_prefix, CommonStyle.emoji_gap(), _escape_bb(title_text)
	]
	if preview_text.strip_edges() != "":
		bb += "\n[font_size=%d][i][color=#%s]   %s[/color][/i][/font_size]" % [
			prev_sz, muted_hex, _escape_bb(preview_text.strip_edges())
		]

	var rtl: RichTextLabel = RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.selection_enabled = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.add_theme_font_size_override("normal_font_size", title_sz)
	rtl.add_theme_font_size_override("bold_font_size", title_sz)
	rtl.add_theme_font_size_override("italics_font_size", prev_sz)
	rtl.text = bb
	card.add_child(rtl)

	var empty_sb: StyleBoxEmpty = StyleBoxEmpty.new()
	var hit_btn: Button = Button.new()
	hit_btn.flat = true
	hit_btn.text = ""
	hit_btn.focus_mode = Control.FOCUS_NONE
	hit_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hit_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hit_btn.custom_minimum_size = Vector2(0, 0)
	hit_btn.add_theme_stylebox_override("normal", empty_sb)
	hit_btn.add_theme_stylebox_override("hover", empty_sb)
	hit_btn.add_theme_stylebox_override("pressed", empty_sb)
	hit_btn.add_theme_stylebox_override("focus", empty_sb)
	hit_btn.add_theme_stylebox_override("disabled", empty_sb)
	card.add_child(hit_btn)

	var press_state: Dictionary = {"pos": Vector2.ZERO, "has_down": false, "fired_ms": 0}
	hit_btn.mouse_entered.connect(func():
		if is_instance_valid(card):
			card.add_theme_stylebox_override("panel", hov_sb)
	)
	hit_btn.mouse_exited.connect(func():
		if is_instance_valid(card):
			card.add_theme_stylebox_override("panel", norm_sb)
	)
	hit_btn.button_down.connect(func():
		press_state["has_down"] = true
		press_state["pos"] = hit_btn.get_global_mouse_position()
		if is_instance_valid(card):
			card.add_theme_stylebox_override("panel", hov_sb)
	)
	hit_btn.button_up.connect(func():
		if is_instance_valid(card):
			card.add_theme_stylebox_override("panel", norm_sb)
	)
	hit_btn.pressed.connect(func():
		if is_instance_valid(card):
			card.add_theme_stylebox_override("panel", norm_sb)
		var cur_pos: Vector2 = hit_btn.get_global_mouse_position()
		var p0: Vector2 = press_state.get("pos", cur_pos)
		var was_drag: bool = bool(press_state.get("has_down", false)) and p0.distance_to(cur_pos) > 18.0
		press_state["has_down"] = false
		if was_drag:
			return
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - int(press_state.get("fired_ms", 0)) >= 220:
			press_state["fired_ms"] = now_ms
			if callback.is_valid():
				callback.call()
	)
	return card

func refresh(is_generating: bool) -> void:
	choices_container.add_theme_constant_override("separation", 4)
	for child in choices_container.get_children():
		child.queue_free()

	if is_generating or story.current_mode == "chat" or not quest.is_game_active:
		choices_container.visible = false
		return

	choices_container.visible = true

	if quest.is_game_over:
		choices_container.add_child(_create_choice_card("💾", "Сохранить сценарий в Downloads", "", on_save_quest_clicked))
		choices_container.add_child(_create_choice_card("🔄", "В главное меню квестов", "", on_reset_menu_clicked))
		return

	var seen_labels: Array[String] = []

	if story.dynamic_game_choices.size() > 0:
		for c in story.dynamic_game_choices:
			var raw_txt: String = str(c.get("text", "")).strip_edges()
			var txt: String = CommonStyle.strip_entity_tags(raw_txt)
			if txt == "":
				continue
			var prev: String = CommonStyle.strip_entity_tags(str(c.get("preview", "")))
			if not seen_labels.has(txt.to_lower()):
				seen_labels.append(txt.to_lower())
				choices_container.add_child(_create_choice_card("➤", txt, prev, func(): on_choice_selected.call(txt)))

	for act in quest.get_scripted_actions():
		var raw_act_txt: String = str(act.get("text", "")).strip_edges()
		var act_txt: String = CommonStyle.strip_entity_tags(raw_act_txt)
		if act_txt == "" or seen_labels.has(act_txt.to_lower()):
			continue
		seen_labels.append(act_txt.to_lower())
		var prev: String = CommonStyle.strip_entity_tags(str(act.get("preview", "")))
		choices_container.add_child(_create_choice_card("🔍", act_txt, prev, func(): on_choice_selected.call(raw_act_txt)))

	for conn in quest.get_connections():
		var conn_name: String = CommonStyle.strip_entity_tags(str(conn))
		var move_txt: String = RuDeclension.format_move_label(conn_name)
		if seen_labels.has(move_txt.to_lower()):
			continue
		seen_labels.append(move_txt.to_lower())
		choices_container.add_child(_create_choice_card("🚪", move_txt, "", func(): on_choice_selected.call(move_txt)))

class_name NarrativeWelcomeBuilder
extends RefCounted

static func build(parent_vbox: VBoxContainer, r: Dictionary) -> void:
	var welcome_scroll: ScrollContainer = ScrollContainer.new()
	welcome_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	welcome_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	welcome_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	welcome_scroll.visible = false
	CommonStyle.enable_touch_scroll(welcome_scroll)

	var welcome_panel: VBoxContainer = VBoxContainer.new()
	welcome_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	welcome_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	welcome_panel.add_theme_constant_override("separation", 10)
	welcome_scroll.add_child(welcome_panel)
	parent_vbox.add_child(welcome_scroll)
	r["welcome_scroll"] = welcome_scroll
	r["welcome_panel"] = welcome_panel

	var title_lbl: Label = Label.new()
	title_lbl.text = "✨ Создание нового приключения (или мини-игры в Песочнице)"
	title_lbl.add_theme_font_size_override("font_size", CommonStyle.ui_font_size(2, 16))
	title_lbl.add_theme_color_override("font_color", ThemeManager.get_palette()["accent"])
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	welcome_panel.add_child(title_lbl)
	r["welcome_title_lbl"] = title_lbl

	var presets_grid: GridContainer = GridContainer.new()
	presets_grid.columns = 2
	presets_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	presets_grid.add_theme_constant_override("h_separation", 8)
	presets_grid.add_theme_constant_override("v_separation", 8)
	welcome_panel.add_child(presets_grid)
	r["quest_preset_buttons_box"] = presets_grid

	var setting_edit: TextEdit = TextEdit.new()
	setting_edit.placeholder_text = "Опишите сеттинг, главного героя и завязку квеста..."
	setting_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	setting_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	setting_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	setting_edit.custom_minimum_size = Vector2(0, 120)
	welcome_panel.add_child(setting_edit)
	r["setting_text_edit"] = setting_edit

	var params_panel: PanelContainer = PanelContainer.new()
	params_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	params_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var params_vbox: VBoxContainer = VBoxContainer.new()
	params_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	params_vbox.add_theme_constant_override("separation", 8)
	params_panel.add_child(params_vbox)
	welcome_panel.add_child(params_panel)

	var diff_row: HBoxContainer = HBoxContainer.new()
	diff_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diff_row.add_theme_constant_override("separation", 8)
	var diff_lbl: Label = Label.new()
	diff_lbl.text = "Сложность:"
	diff_lbl.add_theme_color_override("font_color", ThemeManager.get_palette()["text_muted"])
	diff_row.add_child(diff_lbl)
	r["welcome_diff_lbl"] = diff_lbl

	var diff_opt: OptionButton = OptionButton.new()
	diff_opt.add_item("Лёгкая")
	diff_opt.add_item("Средняя")
	diff_opt.add_item("Сложная")
	diff_opt.add_item("Кошмар")
	diff_opt.selected = 2
	diff_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diff_row.add_child(diff_opt)
	params_vbox.add_child(diff_row)
	r["param_diff_opt"] = diff_opt

	var acts_row: HBoxContainer = HBoxContainer.new()
	acts_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts_row.add_theme_constant_override("separation", 8)
	var acts_lbl: Label = Label.new()
	acts_lbl.text = "Актов сюжета:"
	acts_lbl.add_theme_color_override("font_color", ThemeManager.get_palette()["text_muted"])
	acts_row.add_child(acts_lbl)
	r["welcome_acts_lbl"] = acts_lbl

	var acts_slider: HSlider = HSlider.new()
	acts_slider.min_value = 1
	acts_slider.max_value = 5
	acts_slider.step = 1
	acts_slider.value = 3
	acts_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acts_row.add_child(acts_slider)
	r["param_acts_slider"] = acts_slider

	var acts_input: LineEdit = LineEdit.new()
	acts_input.text = "3"
	acts_input.custom_minimum_size = Vector2(52, 0)
	acts_row.add_child(acts_input)
	params_vbox.add_child(acts_row)
	r["param_acts_input"] = acts_input

	acts_slider.value_changed.connect(func(v: float):
		var iv: String = str(int(round(v)))
		if acts_input.text != iv:
			acts_input.text = iv
	)
	acts_input.text_changed.connect(func(t: String):
		if t.is_valid_int():
			acts_slider.value = clampi(int(t), 1, 5)
	)

	var loc_row: HBoxContainer = HBoxContainer.new()
	loc_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loc_row.add_theme_constant_override("separation", 8)
	var loc_lbl: Label = Label.new()
	loc_lbl.text = "Стартовых локаций:"
	loc_lbl.add_theme_color_override("font_color", ThemeManager.get_palette()["text_muted"])
	loc_row.add_child(loc_lbl)
	r["welcome_loc_lbl"] = loc_lbl

	var loc_slider: HSlider = HSlider.new()
	loc_slider.min_value = 3
	loc_slider.max_value = 8
	loc_slider.step = 1
	loc_slider.value = 5
	loc_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loc_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	loc_row.add_child(loc_slider)
	r["param_loc_slider"] = loc_slider

	var loc_input: LineEdit = LineEdit.new()
	loc_input.text = "5"
	loc_input.custom_minimum_size = Vector2(52, 0)
	loc_row.add_child(loc_input)
	params_vbox.add_child(loc_row)
	r["param_loc_input"] = loc_input

	loc_slider.value_changed.connect(func(v: float):
		var iv: String = str(int(round(v)))
		if loc_input.text != iv:
			loc_input.text = iv
	)
	loc_input.text_changed.connect(func(t: String):
		if t.is_valid_int():
			loc_slider.value = clampi(int(t), 3, 8)
	)

	var perm_cb: CheckBox = CheckBox.new()
	perm_cb.text = "Перманентная смерть (Permadeath)"
	perm_cb.button_pressed = true
	params_vbox.add_child(perm_cb)
	r["param_permadeath_check"] = perm_cb
	r["welcome_permadeath_lbl"] = perm_cb

	var actions_grid: GridContainer = GridContainer.new()
	actions_grid.columns = 3
	actions_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_grid.add_theme_constant_override("h_separation", 8)
	actions_grid.add_theme_constant_override("v_separation", 8)
	welcome_panel.add_child(actions_grid)
	r["welcome_actions_grid"] = actions_grid

	var start_btn: Button = Button.new()
	start_btn.text = "🚀 Сгенерировать квест"
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_btn.custom_minimum_size = Vector2(0, 38)
	actions_grid.add_child(start_btn)
	r["start_gen_btn"] = start_btn

	var demo_btn: Button = Button.new()
	demo_btn.text = "⛓️ Эталонный квест (Тюрьма)"
	demo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	demo_btn.custom_minimum_size = Vector2(0, 38)
	actions_grid.add_child(demo_btn)
	r["demo_prison_btn"] = demo_btn

	var load_btn: Button = Button.new()
	load_btn.text = "📂 Загрузить сценарий (.json)"
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_btn.custom_minimum_size = Vector2(0, 38)
	actions_grid.add_child(load_btn)
	r["load_file_btn"] = load_btn

	var messages_scroll: ScrollContainer = ScrollContainer.new()
	messages_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	messages_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	messages_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent_vbox.add_child(messages_scroll)
	r["messages_scroll"] = messages_scroll

	var messages_list: VBoxContainer = VBoxContainer.new()
	messages_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	messages_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	messages_list.add_theme_constant_override("separation", 10)
	messages_scroll.add_child(messages_list)
	r["messages_list"] = messages_list

	var narrative_box: RichTextLabel = RichTextLabel.new()
	narrative_box.bbcode_enabled = true
	narrative_box.fit_content = true
	narrative_box.scroll_active = false
	narrative_box.selection_enabled = true
	narrative_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	narrative_box.visible = false
	messages_list.add_child(narrative_box)
	r["narrative_box"] = narrative_box

	var choices_container: VBoxContainer = VBoxContainer.new()
	choices_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices_container.add_theme_constant_override("separation", 5)
	choices_container.visible = false
	parent_vbox.add_child(choices_container)
	r["choices_container"] = choices_container

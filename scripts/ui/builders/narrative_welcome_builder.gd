class_name NarrativeWelcomeBuilder
extends RefCounted

static func build(parent_vbox: VBoxContainer, r: Dictionary) -> void:
	var pal: Dictionary = ThemeManager.get_palette()

	# 1. Стартовый экран генерации квестов (адаптивный под светлую и тёмную тему)
	var welcome_scroll: ScrollContainer = ScrollContainer.new()
	welcome_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	welcome_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	welcome_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	welcome_scroll.clip_contents = true
	welcome_scroll.custom_minimum_size = Vector2(0, 0)
	welcome_scroll.visible = false
	parent_vbox.add_child(welcome_scroll)
	r["welcome_scroll"] = welcome_scroll
	CommonStyle.enable_touch_scroll(welcome_scroll)

	var welcome_panel: VBoxContainer = VBoxContainer.new()
	welcome_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	welcome_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	welcome_panel.custom_minimum_size = Vector2(0, 0)
	welcome_panel.add_theme_constant_override("separation", 10)
	welcome_scroll.add_child(welcome_panel)
	r["welcome_panel"] = welcome_panel

	var welcome_title_lbl: Label = Label.new()
	welcome_title_lbl.text = "⚔️ Генератор текстовых RPG-квестов"
	welcome_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	welcome_title_lbl.add_theme_font_size_override("font_size", 18)
	welcome_title_lbl.add_theme_color_override("font_color", pal["accent"])
	welcome_panel.add_child(welcome_title_lbl)
	r["welcome_title_lbl"] = welcome_title_lbl

	var quest_preset_buttons_box: GridContainer = GridContainer.new()
	quest_preset_buttons_box.columns = 1
	quest_preset_buttons_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_preset_buttons_box.add_theme_constant_override("h_separation", 8)
	quest_preset_buttons_box.add_theme_constant_override("v_separation", 8)
	welcome_panel.add_child(quest_preset_buttons_box)
	r["quest_preset_buttons_box"] = quest_preset_buttons_box

	var setting_text_edit: TextEdit = TextEdit.new()
	setting_text_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	setting_text_edit.custom_minimum_size = Vector2(0, 120)
	setting_text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	setting_text_edit.placeholder_text = "Опишите сеттинг, героя, атмосферу и цель квеста (или выберите пресет выше)..."
	welcome_panel.add_child(setting_text_edit)
	r["setting_text_edit"] = setting_text_edit

	# Панель параметров наследует адаптивный PanelContainer из ThemeManager (без жёсткого тёмного фона)
	var params_panel: PanelContainer = PanelContainer.new()
	params_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	params_panel.clip_contents = true
	var params_vbox: VBoxContainer = VBoxContainer.new()
	params_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	params_vbox.add_theme_constant_override("separation", 10)
	params_panel.add_child(params_vbox)

	# Строка сложности
	var diff_row: HBoxContainer = HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 10)
	var welcome_diff_lbl: Label = Label.new()
	welcome_diff_lbl.text = "Сложность:"
	welcome_diff_lbl.custom_minimum_size = Vector2(0, 0)
	welcome_diff_lbl.add_theme_color_override("font_color", pal["text_muted"])
	diff_row.add_child(welcome_diff_lbl)
	r["welcome_diff_lbl"] = welcome_diff_lbl

	var param_diff_opt: OptionButton = OptionButton.new()
	param_diff_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_diff_opt.fit_to_longest_item = false
	param_diff_opt.clip_text = true
	param_diff_opt.custom_minimum_size = Vector2(80, 32)
	param_diff_opt.add_item("Лёгкая")
	param_diff_opt.add_item("Средняя")
	param_diff_opt.add_item("Сложная")
	param_diff_opt.add_item("Кошмар")
	param_diff_opt.selected = 2
	diff_row.add_child(param_diff_opt)
	r["param_diff_opt"] = param_diff_opt
	params_vbox.add_child(diff_row)

	# Строка актов
	var acts_row: HBoxContainer = HBoxContainer.new()
	acts_row.add_theme_constant_override("separation", 10)
	var welcome_acts_lbl: Label = Label.new()
	welcome_acts_lbl.text = "Акты:"
	welcome_acts_lbl.tooltip_text = "Количество актов (1–5)"
	welcome_acts_lbl.custom_minimum_size = Vector2(0, 0)
	welcome_acts_lbl.add_theme_color_override("font_color", pal["text_muted"])
	acts_row.add_child(welcome_acts_lbl)
	r["welcome_acts_lbl"] = welcome_acts_lbl

	var param_acts_slider: HSlider = HSlider.new()
	param_acts_slider.min_value = 1
	param_acts_slider.max_value = 5
	param_acts_slider.step = 1
	param_acts_slider.value = 3
	param_acts_slider.custom_minimum_size = Vector2(40, 0)
	param_acts_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_acts_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acts_row.add_child(param_acts_slider)
	r["param_acts_slider"] = param_acts_slider

	var param_acts_input: LineEdit = LineEdit.new()
	param_acts_input.text = "3"
	param_acts_input.custom_minimum_size = Vector2(44, 32)
	param_acts_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	acts_row.add_child(param_acts_input)
	r["param_acts_input"] = param_acts_input

	param_acts_slider.value_changed.connect(func(v: float):
		var iv: int = int(round(v))
		if param_acts_input.text != str(iv):
			param_acts_input.text = str(iv)
	)
	param_acts_input.text_changed.connect(func(t: String):
		if t.is_valid_int():
			param_acts_slider.value = clampf(float(int(t)), 1.0, 5.0)
	)
	params_vbox.add_child(acts_row)

	# Строка локаций
	var loc_row: HBoxContainer = HBoxContainer.new()
	loc_row.add_theme_constant_override("separation", 10)
	var welcome_loc_lbl: Label = Label.new()
	welcome_loc_lbl.text = "Локации:"
	welcome_loc_lbl.tooltip_text = "Количество локаций (3–8)"
	welcome_loc_lbl.custom_minimum_size = Vector2(0, 0)
	welcome_loc_lbl.add_theme_color_override("font_color", pal["text_muted"])
	loc_row.add_child(welcome_loc_lbl)
	r["welcome_loc_lbl"] = welcome_loc_lbl

	var param_loc_slider: HSlider = HSlider.new()
	param_loc_slider.min_value = 3
	param_loc_slider.max_value = 8
	param_loc_slider.step = 1
	param_loc_slider.value = 5
	param_loc_slider.custom_minimum_size = Vector2(40, 0)
	param_loc_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_loc_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	loc_row.add_child(param_loc_slider)
	r["param_loc_slider"] = param_loc_slider

	var param_loc_input: LineEdit = LineEdit.new()
	param_loc_input.text = "5"
	param_loc_input.custom_minimum_size = Vector2(44, 32)
	param_loc_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	loc_row.add_child(param_loc_input)
	r["param_loc_input"] = param_loc_input

	param_loc_slider.value_changed.connect(func(v: float):
		var iv: int = int(round(v))
		if param_loc_input.text != str(iv):
			param_loc_input.text = str(iv)
	)
	param_loc_input.text_changed.connect(func(t: String):
		if t.is_valid_int():
			param_loc_slider.value = clampf(float(int(t)), 3.0, 8.0)
	)
	params_vbox.add_child(loc_row)

	# Перманентная смерть
	var perm_row: HBoxContainer = HBoxContainer.new()
	perm_row.add_theme_constant_override("separation", 10)
	var welcome_permadeath_lbl: Label = Label.new()
	welcome_permadeath_lbl.text = "Перманентная смерть (при HP = 0 игра заканчивается):"
	welcome_permadeath_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	welcome_permadeath_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	welcome_permadeath_lbl.add_theme_color_override("font_color", pal["text_muted"])
	perm_row.add_child(welcome_permadeath_lbl)
	r["welcome_permadeath_lbl"] = welcome_permadeath_lbl

	var param_permadeath_check: CheckBox = CheckBox.new()
	param_permadeath_check.button_pressed = true
	perm_row.add_child(param_permadeath_check)
	r["param_permadeath_check"] = param_permadeath_check
	params_vbox.add_child(perm_row)

	welcome_panel.add_child(params_panel)

	# Кнопки запуска квеста (адаптивная сетка: 1 колонка на мобильном, 3 на ПК — без переполнения)
	var actions_grid: GridContainer = GridContainer.new()
	actions_grid.columns = 1
	actions_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_grid.add_theme_constant_override("h_separation", 8)
	actions_grid.add_theme_constant_override("v_separation", 8)
	r["welcome_actions_grid"] = actions_grid

	var start_gen_btn: Button = Button.new()
	start_gen_btn.text = "✨ Сгенерировать квест"
	start_gen_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	start_gen_btn.clip_text = false
	start_gen_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_gen_btn.custom_minimum_size = Vector2(0, 42)
	actions_grid.add_child(start_gen_btn)
	r["start_gen_btn"] = start_gen_btn

	var demo_prison_btn: Button = Button.new()
	demo_prison_btn.text = "⛓️ Демо-квест: Тюрьма (офлайн)"
	demo_prison_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	demo_prison_btn.clip_text = false
	demo_prison_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	demo_prison_btn.custom_minimum_size = Vector2(0, 42)
	demo_prison_btn.tooltip_text = "Пройти эталонный квест «Тюрьма: Колония Мацион» без генерации ИИ"
	actions_grid.add_child(demo_prison_btn)
	r["demo_prison_btn"] = demo_prison_btn

	var load_file_btn: Button = Button.new()
	load_file_btn.text = "📂 Загрузить квест"
	load_file_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	load_file_btn.clip_text = false
	load_file_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_file_btn.custom_minimum_size = Vector2(0, 42)
	actions_grid.add_child(load_file_btn)
	r["load_file_btn"] = load_file_btn

	welcome_panel.add_child(actions_grid)

	# 2. Лента сообщений чата и нарратива квеста
	var messages_scroll: ScrollContainer = ScrollContainer.new()
	messages_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	messages_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	messages_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent_vbox.add_child(messages_scroll)
	r["messages_scroll"] = messages_scroll

	var messages_list: VBoxContainer = VBoxContainer.new()
	messages_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	messages_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	messages_list.add_theme_constant_override("separation", 12)
	messages_scroll.add_child(messages_list)
	r["messages_list"] = messages_list

	var narrative_box: RichTextLabel = RichTextLabel.new()
	narrative_box.bbcode_enabled = true
	narrative_box.fit_content = true
	narrative_box.selection_enabled = true
	narrative_box.scroll_active = false
	narrative_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	narrative_box.visible = false
	messages_list.add_child(narrative_box)
	r["narrative_box"] = narrative_box

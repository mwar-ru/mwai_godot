class_name NarrativeWelcomeBuilder
extends RefCounted

static func apply_theme(r: Dictionary) -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	if r.has("welcome_title_lbl") and is_instance_valid(r["welcome_title_lbl"]):
		(r["welcome_title_lbl"] as Label).add_theme_color_override("font_color", pal["accent"])
	if r.has("setting_text_edit") and is_instance_valid(r["setting_text_edit"]):
		var te: TextEdit = r["setting_text_edit"] as TextEdit
		var te_base: Color = pal["bg_panel"] if dark else Color("#ffffff")
		var te_bg: Color = Color(te_base.r, te_base.g, te_base.b, 0.68 if dark else 0.74)
		var te_focus_bg: Color = Color(te_base.r, te_base.g, te_base.b, 0.78 if dark else 0.82)
		var te_brd: Color = Color("#475569") if dark else Color("#94a3b8")
		var te_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(te_bg, te_brd, 1, 12, 12, 10, 0, 0.0)
		var te_focus_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(te_focus_bg, pal["accent"], 2, 12, 12, 10, 0, 0.0)
		te.add_theme_stylebox_override("normal", te_sb)
		te.add_theme_stylebox_override("focus", te_focus_sb)
		te.add_theme_stylebox_override("read_only", te_sb)
		te.add_theme_color_override("font_color", pal["text"])
		te.add_theme_color_override("font_placeholder_color", pal["text_muted"])
	if r.has("welcome_params_panel") and is_instance_valid(r["welcome_params_panel"]):
		var p_bg: Color = Color(pal["bg_panel"].r, pal["bg_panel"].g, pal["bg_panel"].b, 0.72 if dark else 0.76)
		var p_brd: Color = Color("#475569") if dark else Color("#94a3b8")
		var psb: StyleBoxFlat = CommonStyle.make_flat_stylebox(p_bg, p_brd, 1, 12, 14, 12, 0, 0.0)
		(r["welcome_params_panel"] as PanelContainer).add_theme_stylebox_override("panel", psb)
	for lbl_key in ["welcome_diff_lbl", "welcome_acts_lbl", "welcome_loc_lbl"]:
		if r.has(lbl_key) and is_instance_valid(r[lbl_key]):
			(r[lbl_key] as Label).add_theme_color_override("font_color", pal["text"])
	var track_col: Color = Color("#64748b") if dark else Color("#94a3b8")
	var track_brd: Color = Color("#94a3b8") if dark else Color("#64748b")
	for sl_key in ["param_acts_slider", "param_loc_slider"]:
		if r.has(sl_key) and is_instance_valid(r[sl_key]):
			var sl: HSlider = r[sl_key] as HSlider
			var track_sb: StyleBoxFlat = StyleBoxFlat.new()
			track_sb.bg_color = track_col
			track_sb.border_color = track_brd
			track_sb.set_border_width_all(1)
			track_sb.set_corner_radius_all(4)
			track_sb.content_margin_top = 4
			track_sb.content_margin_bottom = 4
			sl.add_theme_stylebox_override("slider", track_sb)
			var fill_sb: StyleBoxFlat = StyleBoxFlat.new()
			fill_sb.bg_color = pal["accent"]
			fill_sb.set_corner_radius_all(4)
			fill_sb.content_margin_top = 4
			fill_sb.content_margin_bottom = 4
			sl.add_theme_stylebox_override("grabber_area", fill_sb)
			var fill_hi: StyleBoxFlat = fill_sb.duplicate()
			fill_hi.bg_color = pal["accent"].lightened(0.12)
			sl.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
	var field_base: Color = pal["bg_canvas"] if dark else Color("#ffffff")
	var field_bg: Color = Color(field_base.r, field_base.g, field_base.b, 0.66 if dark else 0.72)
	var field_brd: Color = Color("#64748b") if dark else Color("#94a3b8")
	if r.has("param_diff_opt") and is_instance_valid(r["param_diff_opt"]):
		var opt: OptionButton = r["param_diff_opt"] as OptionButton
		var opt_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(field_bg, field_brd, 1, 8, 10, 6)
		opt.add_theme_stylebox_override("normal", opt_sb)
		var opt_hv: StyleBoxFlat = opt_sb.duplicate()
		opt_hv.border_color = pal["accent"]
		opt.add_theme_stylebox_override("hover", opt_hv)
		opt.add_theme_stylebox_override("pressed", opt_hv)
		opt.add_theme_color_override("font_color", pal["text"])
		opt.add_theme_color_override("font_hover_color", pal["text"])
		opt.add_theme_color_override("font_pressed_color", pal["text"])
	for inp_key in ["param_acts_input", "param_loc_input"]:
		if r.has(inp_key) and is_instance_valid(r[inp_key]):
			var le: LineEdit = r[inp_key] as LineEdit
			var le_sb: StyleBoxFlat = CommonStyle.make_flat_stylebox(field_bg, field_brd, 1, 8, 8, 5)
			le.add_theme_stylebox_override("normal", le_sb)
			var le_f: StyleBoxFlat = le_sb.duplicate()
			le_f.border_color = pal["accent"]
			le_f.set_border_width_all(2)
			le.add_theme_stylebox_override("focus", le_f)
			le.add_theme_color_override("font_color", pal["text"])
	if r.has("param_permadeath_check") and is_instance_valid(r["param_permadeath_check"]):
		var cb: CheckBox = r["param_permadeath_check"] as CheckBox
		cb.add_theme_color_override("font_color", pal["text"])
		cb.add_theme_color_override("font_hover_color", pal["text"])
		cb.add_theme_color_override("font_pressed_color", pal["text"])
		cb.add_theme_color_override("font_hover_pressed_color", pal["text"])
		cb.add_theme_color_override("font_focus_color", pal["text"])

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
	var params_vbox: VBoxContainer = VBoxContainer.new()
	params_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	params_vbox.add_theme_constant_override("separation", 10)
	params_panel.add_child(params_vbox)
	welcome_panel.add_child(params_panel)
	r["welcome_params_panel"] = params_panel

	var diff_row: HBoxContainer = HBoxContainer.new()
	diff_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diff_row.add_theme_constant_override("separation", 10)
	var diff_lbl: Label = Label.new()
	diff_lbl.text = "Сложность:"
	diff_lbl.custom_minimum_size = Vector2(148, 0)
	diff_row.add_child(diff_lbl)
	r["welcome_diff_lbl"] = diff_lbl

	var diff_opt: OptionButton = OptionButton.new()
	diff_opt.add_item("Лёгкая")
	diff_opt.add_item("Средняя")
	diff_opt.add_item("Сложная")
	diff_opt.add_item("Кошмар")
	diff_opt.selected = 2
	CommonStyle.bind_option_popup_width(diff_opt)
	diff_opt.custom_minimum_size = Vector2(0, 34)
	diff_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diff_row.add_child(diff_opt)
	params_vbox.add_child(diff_row)
	r["param_diff_opt"] = diff_opt

	var acts_row: HBoxContainer = HBoxContainer.new()
	acts_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts_row.add_theme_constant_override("separation", 10)
	var acts_lbl: Label = Label.new()
	acts_lbl.text = "Актов сюжета:"
	acts_lbl.custom_minimum_size = Vector2(148, 0)
	acts_row.add_child(acts_lbl)
	r["welcome_acts_lbl"] = acts_lbl

	var acts_slider: HSlider = HSlider.new()
	acts_slider.min_value = 1
	acts_slider.max_value = 5
	acts_slider.step = 1
	acts_slider.value = 3
	acts_slider.custom_minimum_size = Vector2(0, 28)
	acts_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acts_row.add_child(acts_slider)
	r["param_acts_slider"] = acts_slider

	var acts_input: LineEdit = LineEdit.new()
	acts_input.text = "3"
	acts_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	acts_input.custom_minimum_size = Vector2(56, 34)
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
	loc_row.add_theme_constant_override("separation", 10)
	var loc_lbl: Label = Label.new()
	loc_lbl.text = "Стартовых локаций:"
	loc_lbl.custom_minimum_size = Vector2(148, 0)
	loc_row.add_child(loc_lbl)
	r["welcome_loc_lbl"] = loc_lbl

	var loc_slider: HSlider = HSlider.new()
	loc_slider.min_value = 3
	loc_slider.max_value = 8
	loc_slider.step = 1
	loc_slider.value = 5
	loc_slider.custom_minimum_size = Vector2(0, 28)
	loc_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loc_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	loc_row.add_child(loc_slider)
	r["param_loc_slider"] = loc_slider

	var loc_input: LineEdit = LineEdit.new()
	loc_input.text = "5"
	loc_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	loc_input.custom_minimum_size = Vector2(56, 34)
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

	apply_theme(r)

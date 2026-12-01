class_name SmartBarBuilder
extends RefCounted

static func build(parent_vbox: VBoxContainer, r: Dictionary) -> void:
	var smart_bar_panel: PanelContainer = PanelContainer.new()
	smart_bar_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb_row: HFlowContainer = HFlowContainer.new()
	sb_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb_row.add_theme_constant_override("h_separation", 5)
	sb_row.add_theme_constant_override("v_separation", 4)

	var mode_chat_btn: Button = Button.new()
	mode_chat_btn.text = "💬 Чат"
	mode_chat_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	mode_chat_btn.custom_minimum_size = Vector2(0, 28)
	sb_row.add_child(mode_chat_btn)
	r["mode_chat_btn"] = mode_chat_btn

	var mode_game_btn: Button = Button.new()
	mode_game_btn.text = "🎮 Игра"
	mode_game_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	mode_game_btn.custom_minimum_size = Vector2(0, 28)
	sb_row.add_child(mode_game_btn)
	r["mode_game_btn"] = mode_game_btn

	var smart_bar_button: Button = Button.new()
	smart_bar_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	smart_bar_button.size_flags_stretch_ratio = 1.0
	smart_bar_button.custom_minimum_size = Vector2(96, 28)
	smart_bar_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	smart_bar_button.clip_text = false
	smart_bar_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	smart_bar_button.tooltip_text = "Быстрый выбор модели (избранные, последние и все подключённые провайдеры)"
	sb_row.add_child(smart_bar_button)
	r["smart_bar_button"] = smart_bar_button

	# Текстовое уведомление о доступном обновлении (переносится аккуратно без обрезки)
	var sb_update_status: Label = Label.new()
	sb_update_status.add_theme_color_override("font_color", ThemeManager.get_palette()["accent"])
	sb_update_status.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sb_update_status.custom_minimum_size = Vector2(0, 28)
	sb_update_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sb_update_status.clip_text = false
	sb_update_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sb_update_status.visible = false
	sb_row.add_child(sb_update_status)
	r["sb_update_status"] = sb_update_status

	# Скрытые кнопки для обратной совместимости (управление перенесено в Настройки)
	var vendors_btn: Button = Button.new()
	vendors_btn.text = "🔌 Провайдеры"
	vendors_btn.visible = false
	sb_row.add_child(vendors_btn)
	r["vendors_btn"] = vendors_btn

	var mcp_btn: Button = Button.new()
	mcp_btn.text = "🧩 MCP"
	mcp_btn.visible = false
	sb_row.add_child(mcp_btn)
	r["mcp_btn"] = mcp_btn

	var theme_btn: Button = Button.new()
	theme_btn.text = ThemeManager.get_mode_label()
	theme_btn.visible = false
	sb_row.add_child(theme_btn)
	r["theme_btn"] = theme_btn

	var settings_btn: Button = Button.new()
	settings_btn.text = "⚙️"
	settings_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	settings_btn.custom_minimum_size = Vector2(32, 28)
	settings_btn.tooltip_text = "Настройки: провайдеры, MCP, тема, обои, масштаб, отступ шторки и обновления"
	sb_row.add_child(settings_btn)
	r["settings_btn"] = settings_btn

	# Компактная точка статуса MCP/API на иконке настроек (зелёная = активны, красная = настроены, но отключены)
	var mcp_dot: Panel = Panel.new()
	mcp_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mcp_dot.custom_minimum_size = Vector2(9, 9)
	mcp_dot.size = Vector2(9, 9)
	mcp_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mcp_dot.offset_left = -10
	mcp_dot.offset_right = -1
	mcp_dot.offset_top = 1
	mcp_dot.offset_bottom = 10
	mcp_dot.visible = false
	settings_btn.add_child(mcp_dot)
	r["mcp_status_dot"] = mcp_dot

	var sb_tokens_label: Label = Label.new()
	sb_tokens_label.add_theme_color_override("font_color", ThemeManager.get_palette()["text_muted"])
	sb_tokens_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sb_tokens_label.custom_minimum_size = Vector2(0, 22)
	sb_tokens_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sb_tokens_label.clip_text = false
	sb_tokens_label.max_lines_visible = 2
	sb_tokens_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sb_tokens_label.visible = true
	sb_row.add_child(sb_tokens_label)
	r["sb_tokens_label"] = sb_tokens_label

	var sb_bg_status: Label = Label.new()
	sb_bg_status.add_theme_color_override("font_color", ThemeManager.get_palette()["accent"])
	sb_bg_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb_bg_status.size_flags_stretch_ratio = 1.0
	sb_bg_status.custom_minimum_size = Vector2(96, 24)
	sb_bg_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sb_bg_status.clip_text = false
	sb_bg_status.max_lines_visible = 3
	sb_bg_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sb_bg_status.visible = false
	sb_row.add_child(sb_bg_status)
	r["sb_bg_status"] = sb_bg_status

	smart_bar_panel.add_child(sb_row)
	parent_vbox.add_child(smart_bar_panel)
	r["smart_bar_panel"] = smart_bar_panel

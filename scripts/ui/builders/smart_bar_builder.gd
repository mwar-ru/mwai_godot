class_name SmartBarBuilder
extends RefCounted

static func build(parent_vbox: VBoxContainer, r: Dictionary) -> void:
	var smart_bar_panel: PanelContainer = PanelContainer.new()
	var sb_row: HBoxContainer = HBoxContainer.new()
	sb_row.add_theme_constant_override("separation", 8)

	var mode_chat_btn: Button = Button.new()
	mode_chat_btn.text = "💬 Чат"
	mode_chat_btn.custom_minimum_size = Vector2(92, 34)
	sb_row.add_child(mode_chat_btn)
	r["mode_chat_btn"] = mode_chat_btn

	var mode_game_btn: Button = Button.new()
	mode_game_btn.text = "🎮 Игра"
	mode_game_btn.custom_minimum_size = Vector2(92, 34)
	sb_row.add_child(mode_game_btn)
	r["mode_game_btn"] = mode_game_btn

	var smart_bar_button: Button = Button.new()
	smart_bar_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	smart_bar_button.size_flags_stretch_ratio = 1.0
	smart_bar_button.custom_minimum_size = Vector2(140, 36)
	smart_bar_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	smart_bar_button.clip_text = true
	smart_bar_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	smart_bar_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	smart_bar_button.tooltip_text = "Быстрый выбор модели (избранные, последние и все подключённые провайдеры)"
	sb_row.add_child(smart_bar_button)
	r["smart_bar_button"] = smart_bar_button

	var vendors_btn: Button = Button.new()
	vendors_btn.text = "🔌 Провайдеры"
	vendors_btn.custom_minimum_size = Vector2(126, 34)
	vendors_btn.tooltip_text = "Настройка провайдеров, API-ключей, таймаута, моделей и избранного"
	sb_row.add_child(vendors_btn)
	r["vendors_btn"] = vendors_btn

	var mcp_btn: Button = Button.new()
	mcp_btn.text = "🧩 MCP"
	mcp_btn.custom_minimum_size = Vector2(82, 34)
	mcp_btn.tooltip_text = "Подключение MCP-сервисов, инспектор действий и инструкции для ИИ"
	sb_row.add_child(mcp_btn)
	r["mcp_btn"] = mcp_btn

	var settings_btn: Button = Button.new()
	settings_btn.text = "⚙️"
	settings_btn.custom_minimum_size = Vector2(38, 34)
	settings_btn.tooltip_text = "Масштаб интерфейса (горизонталь / вертикаль), сессия, таймаут и обновления"
	sb_row.add_child(settings_btn)
	r["settings_btn"] = settings_btn

	var theme_btn: Button = Button.new()
	theme_btn.text = ThemeManager.get_mode_label()
	theme_btn.custom_minimum_size = Vector2(102, 34)
	theme_btn.tooltip_text = "Переключить тему: Авто (ОС) / Светлая / Тёмная"
	sb_row.add_child(theme_btn)
	r["theme_btn"] = theme_btn

	var sb_bg_status: Label = Label.new()
	sb_bg_status.add_theme_color_override("font_color", ThemeManager.get_palette()["accent"])
	sb_bg_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb_bg_status.size_flags_stretch_ratio = 1.0
	sb_bg_status.custom_minimum_size = Vector2(140, 36)
	sb_bg_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	sb_bg_status.clip_text = true
	sb_bg_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sb_bg_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sb_bg_status.visible = false
	sb_row.add_child(sb_bg_status)
	r["sb_bg_status"] = sb_bg_status

	smart_bar_panel.add_child(sb_row)
	parent_vbox.add_child(smart_bar_panel)
	r["smart_bar_panel"] = smart_bar_panel

	# Баннер доступного обновления (показывается по сигналу UpdateManager.update_available)
	var update_banner: PanelContainer = PanelContainer.new()
	update_banner.visible = false
	var upd_row: HBoxContainer = HBoxContainer.new()
	upd_row.add_theme_constant_override("separation", 8)

	var update_banner_label: Label = Label.new()
	update_banner_label.text = "Доступно обновление"
	update_banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	update_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	upd_row.add_child(update_banner_label)
	r["update_banner_label"] = update_banner_label

	var update_now_btn: Button = Button.new()
	update_now_btn.text = "⬇️ Обновить"
	update_now_btn.custom_minimum_size = Vector2(120, 36)
	upd_row.add_child(update_now_btn)
	r["update_now_btn"] = update_now_btn

	var update_skip_btn: Button = Button.new()
	update_skip_btn.text = "Пропустить"
	update_skip_btn.custom_minimum_size = Vector2(110, 36)
	upd_row.add_child(update_skip_btn)
	r["update_skip_btn"] = update_skip_btn

	var update_close_btn: Button = Button.new()
	update_close_btn.text = "✕"
	update_close_btn.custom_minimum_size = Vector2(36, 36)
	upd_row.add_child(update_close_btn)
	r["update_close_btn"] = update_close_btn

	update_banner.add_child(upd_row)
	parent_vbox.add_child(update_banner)
	r["update_banner"] = update_banner

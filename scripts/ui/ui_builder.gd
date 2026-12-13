class_name UIBuilder
extends RefCounted

static func build(target: Control) -> Dictionary:
	var r: Dictionary = {}

	# Сплошная фоновая подложка на весь экран (исключает любые белые полосы под клавиатурой/отступами в любой ориентации)
	var base_bg_rect: ColorRect = ColorRect.new()
	base_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_bg_rect.color = ThemeManager.get_palette()["bg_canvas"]
	target.add_child(base_bg_rect)
	r["base_bg_rect"] = base_bg_rect

	var relief_bg: ReliefBackground = ReliefBackground.new()
	relief_bg.visible = false
	target.add_child(relief_bg)
	r["relief_bg"] = relief_bg

	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 10)
	root_margin.add_theme_constant_override("margin_top", 10)
	root_margin.add_theme_constant_override("margin_right", 10)
	root_margin.add_theme_constant_override("margin_bottom", 10)
	target.add_child(root_margin)
	r["root_margin"] = root_margin

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 8)
	root_margin.add_child(root_vbox)
	r["root_vbox"] = root_vbox

	var desktop_split: HSplitContainer = HSplitContainer.new()
	desktop_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desktop_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desktop_split.clip_contents = true
	root_vbox.add_child(desktop_split)
	r["desktop_split"] = desktop_split

	# Сцена левой колонки: лента сообщений (messages_scroll) растянута на ВСЮ высоту окна
	# на уровне фона, а верхняя панель и нижний док ввода парят поверх неё — текст плавно уходит под элементы.
	var left_stage: Control = Control.new()
	left_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_stage.clip_contents = true
	desktop_split.add_child(left_stage)
	r["left_stage"] = left_stage

	var left_vbox: VBoxContainer = VBoxContainer.new()
	left_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_vbox.add_theme_constant_override("separation", 4)
	r["left_vbox"] = left_vbox
	left_stage.add_child(left_vbox)

	# Отступ сверху внутри left_vbox (под шторку/вырез), чтобы лента за ним уходила вплоть до верхнего края окна
	var top_safe_spacer: Control = Control.new()
	top_safe_spacer.custom_minimum_size = Vector2(0, 6)
	top_safe_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_vbox.add_child(top_safe_spacer)
	r["top_safe_spacer"] = top_safe_spacer

	SmartBarBuilder.build(left_vbox, r)

	# Миникарта и статус персонажа на мобильном располагаются строго НИЖЕ верхней строки «Чат Игра Модель Настройки»
	var mobile_top_row: HBoxContainer = HBoxContainer.new()
	mobile_top_row.add_theme_constant_override("separation", 6)
	mobile_top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mobile_top_row.clip_contents = true
	mobile_top_row.visible = false
	left_vbox.add_child(mobile_top_row)
	r["mobile_top_row"] = mobile_top_row

	NarrativeWelcomeBuilder.build(left_vbox, r)
	InputStatusBuilder.build(left_vbox, r)
	RightPanelBuilder.build(desktop_split, r)

	# На ПК/горизонтальной вёрстке правая панель (миникарта + персонаж) начинается сразу под статус-баром на одном уровне с верхней строкой
	if r.has("desktop_right_vbox") and r["desktop_right_vbox"] is VBoxContainer:
		var dr_vbox: VBoxContainer = r["desktop_right_vbox"] as VBoxContainer
		var dr_top_sp: Control = Control.new()
		dr_top_sp.custom_minimum_size = Vector2(0, 6)
		dr_top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dr_vbox.add_child(dr_top_sp)
		dr_vbox.move_child(dr_top_sp, 0)
		r["desktop_right_top_spacer"] = dr_top_sp

	# Защита правой игровой панели и карточки героя/карты от горизонтального распирания на мобильных
	for p_key in ["desktop_right_vbox", "map_panel", "char_panel"]:
		if r.has(p_key) and r[p_key] is Node:
			_make_panel_mobile_safe(r[p_key] as Node)

	# Оборачиваем choices_container в ScrollContainer с ограничением высоты <= 25% окна
	if r.has("choices_container") and r["choices_container"] is Control:
		var cc: Control = r["choices_container"]
		var cc_parent: Node = cc.get_parent()
		if cc_parent != null:
			var cc_idx: int = cc.get_index()
			var choices_scroll: ScrollContainer = ScrollContainer.new()
			choices_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			choices_scroll.size_flags_vertical = Control.SIZE_SHRINK_END
			choices_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			choices_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
			choices_scroll.clip_contents = true
			choices_scroll.scroll_deadzone = 12
			choices_scroll.visible = cc.visible
			cc_parent.remove_child(cc)
			choices_scroll.add_child(cc)
			cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			# Прижимаем варианты действий к нижней границе области (над полем ввода), оставляя свободное место сверху
			cc.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
			if cc is BoxContainer:
				(cc as BoxContainer).alignment = BoxContainer.ALIGNMENT_END
			cc_parent.add_child(choices_scroll)
			cc_parent.move_child(choices_scroll, cc_idx)
			r["choices_scroll"] = choices_scroll
			CommonStyle.enable_touch_scroll(choices_scroll)

	# 1) Переносим messages_scroll на задний слой left_stage (PRESET_FULL_RECT) и добавляем верхний/нижний спейсеры
	if r.has("messages_scroll") and r["messages_scroll"] is ScrollContainer:
		var m_sc: ScrollContainer = r["messages_scroll"]
		var old_idx: int = m_sc.get_index()
		if m_sc.get_parent() != null:
			m_sc.get_parent().remove_child(m_sc)
		m_sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		m_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		# Скрываем встроенный полноэкранный скроллбар — его заменяет feed_vscrollbar строго в свободной рабочей зоне
		m_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		left_stage.add_child(m_sc)
		left_stage.move_child(m_sc, 0)

		# Выделенный скроллбар ленты строго между верхней панелью и нижними блоками (без обрезки самой ленты!)
		var feed_vbar: VScrollBar = VScrollBar.new()
		feed_vbar.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		feed_vbar.offset_left = -10.0
		feed_vbar.offset_right = 0.0
		feed_vbar.offset_top = 56.0
		feed_vbar.offset_bottom = -120.0
		feed_vbar.mouse_filter = Control.MOUSE_FILTER_STOP
		feed_vbar.visible = false
		left_stage.add_child(feed_vbar)
		r["feed_vscrollbar"] = feed_vbar

		# Копируем кадр ленты в SCREEN_TEXTURE перед слоями блюра (обеспечивает настоящий frosted blur в OpenGL на ПК так же, как на Android)
		var blur_copy: BackBufferCopy = BackBufferCopy.new()
		blur_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		left_stage.add_child(blur_copy)
		left_stage.move_child(blur_copy, 1)
		r["feed_blur_copy"] = blur_copy

		# Плавный градиент + ослабевающий блюр в верхней зоне (от выреза до нижнего края панели статуса модели) поверх ленты, но под left_vbox
		var cutout_fade_bg: ColorRect = ColorRect.new()
		cutout_fade_bg.visible = false
		cutout_fade_bg.color = Color.WHITE
		cutout_fade_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cutout_fade_bg.set_anchors_preset(Control.PRESET_TOP_WIDE)
		cutout_fade_bg.offset_left = 0.0
		cutout_fade_bg.offset_right = 0.0
		cutout_fade_bg.offset_top = 0.0
		cutout_fade_bg.offset_bottom = 86.0
		left_stage.add_child(cutout_fade_bg)
		left_stage.move_child(cutout_fade_bg, 2)
		r["cutout_fade_bg"] = cutout_fade_bg

		# Плавный градиент + ослабевающий блюр в нижней зоне (под полем ввода и блоками над ним до нижней границы ленты) поверх ленты, но под left_vbox
		var bottom_fade_bg: ColorRect = ColorRect.new()
		bottom_fade_bg.visible = true
		bottom_fade_bg.color = Color.WHITE
		bottom_fade_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bottom_fade_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		bottom_fade_bg.offset_left = 0.0
		bottom_fade_bg.offset_right = 0.0
		bottom_fade_bg.offset_top = -140.0
		bottom_fade_bg.offset_bottom = 0.0
		left_stage.add_child(bottom_fade_bg)
		left_stage.move_child(bottom_fade_bg, 3)
		r["bottom_fade_bg"] = bottom_fade_bg

		# Прозрачная прослойка в left_vbox пропускает клики/скролл к ленте и хранит welcome_scroll + sandbox_panel
		var pass_box: VBoxContainer = VBoxContainer.new()
		pass_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pass_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pass_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pass_box.clip_contents = true
		pass_box.add_theme_constant_override("separation", 0)
		left_vbox.add_child(pass_box)
		left_vbox.move_child(pass_box, mini(old_idx, left_vbox.get_child_count() - 1))
		r["narrative_container"] = pass_box
		if r.has("welcome_scroll") and r["welcome_scroll"] is Control and r["welcome_scroll"].get_parent() == left_vbox:
			var ws: Control = r["welcome_scroll"]
			left_vbox.remove_child(ws)
			pass_box.add_child(ws)

		if r.has("messages_list") and r["messages_list"] is VBoxContainer:
			var m_list: VBoxContainer = r["messages_list"]
			var top_sp: Control = Control.new()
			top_sp.custom_minimum_size = Vector2(0, 74)
			top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			m_list.add_child(top_sp)
			m_list.move_child(top_sp, 0)
			r["feed_top_spacer"] = top_sp

			var bot_sp: Control = Control.new()
			bot_sp.custom_minimum_size = Vector2(0, 150)
			bot_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			m_list.add_child(bot_sp)
			r["feed_bottom_spacer"] = bot_sp

	# 2) Группируем нижние контролы (статус, рассуждения, поле ввода) в парящую карточку bottom_dock_panel поверх ленты
	var bottom_dock_panel: PanelContainer = PanelContainer.new()
	bottom_dock_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_dock_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	bottom_dock_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var bottom_dock_vbox: VBoxContainer = VBoxContainer.new()
	bottom_dock_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_dock_vbox.add_theme_constant_override("separation", 2)
	bottom_dock_panel.add_child(bottom_dock_vbox)

	var dock_children: Array[Node] = []
	var seen_pass: bool = false
	var pass_ref: Node = r.get("narrative_container", null)
	for ch in left_vbox.get_children():
		if ch == pass_ref:
			seen_pass = true
			continue
		if seen_pass and ch != r.get("choices_scroll", null):
			dock_children.append(ch)
	for dch in dock_children:
		left_vbox.remove_child(dch)
		bottom_dock_vbox.add_child(dch)
	left_vbox.add_child(bottom_dock_panel)
	r["bottom_dock_panel"] = bottom_dock_panel
	r["bottom_dock_vbox"] = bottom_dock_vbox

	# Минимальный нижний отступ под карточкой ввода (сама лента уходит под него до нижнего края)
	var bot_edge_spacer: Control = Control.new()
	bot_edge_spacer.custom_minimum_size = Vector2(0, 2)
	bot_edge_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_vbox.add_child(bot_edge_spacer)
	r["bottom_edge_spacer"] = bot_edge_spacer

	# 2.5) Оборачиваем строку статуса в кликабельный триггер раскрывающегося меню режимов (справа остаётся только кнопка копирования контекста)
	if r.has("live_status_label") and r["live_status_label"] is Label:
		var st_lbl: Label = r["live_status_label"] as Label
		var st_parent: Node = st_lbl.get_parent()
		if st_parent != null:
			var st_idx: int = st_lbl.get_index()
			st_parent.remove_child(st_lbl)
			var trigger_panel: PanelContainer = PanelContainer.new()
			trigger_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			trigger_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			trigger_panel.mouse_filter = Control.MOUSE_FILTER_PASS
			var tp_empty: StyleBoxEmpty = StyleBoxEmpty.new()
			trigger_panel.add_theme_stylebox_override("panel", tp_empty)
			var hit_btn: Button = Button.new()
			hit_btn.text = ""
			hit_btn.flat = true
			hit_btn.focus_mode = Control.FOCUS_NONE
			hit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hit_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
			hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			hit_btn.tooltip_text = "Нажмите, чтобы открыть панель режимов ответа, контекста и инструментов"
			var pal_t: Dictionary = ThemeManager.get_palette()
			var sb_t_norm: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 7, 4, 2)
			var sb_t_hov: StyleBoxFlat = CommonStyle.make_flat_stylebox(Color(pal_t["accent"].r, pal_t["accent"].g, pal_t["accent"].b, 0.12), Color(pal_t["accent"].r, pal_t["accent"].g, pal_t["accent"].b, 0.30), 1, 7, 4, 2)
			hit_btn.add_theme_stylebox_override("normal", sb_t_norm)
			hit_btn.add_theme_stylebox_override("hover", sb_t_hov)
			hit_btn.add_theme_stylebox_override("pressed", sb_t_hov)
			hit_btn.add_theme_stylebox_override("focus", sb_t_norm)
			trigger_panel.add_child(hit_btn)

			var trigger_margin: MarginContainer = MarginContainer.new()
			trigger_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			trigger_margin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			trigger_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
			trigger_margin.add_theme_constant_override("margin_left", 4)
			trigger_margin.add_theme_constant_override("margin_right", 4)
			trigger_margin.add_theme_constant_override("margin_top", 2)
			trigger_margin.add_theme_constant_override("margin_bottom", 2)
			var trigger_hbox: HBoxContainer = HBoxContainer.new()
			trigger_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			trigger_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
			trigger_hbox.add_theme_constant_override("separation", 6)
			st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			st_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			trigger_hbox.add_child(st_lbl)
			var chev_tr: TextureRect = TextureRect.new()
			chev_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chev_tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			chev_tr.size_flags_horizontal = Control.SIZE_SHRINK_END
			chev_tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			chev_tr.custom_minimum_size = Vector2(18, 18)
			chev_tr.texture = IconManager.get_icon("chevron_up", 14, pal_t["text_muted"])
			trigger_hbox.add_child(chev_tr)
			trigger_margin.add_child(trigger_hbox)
			trigger_panel.add_child(trigger_margin)
			st_parent.add_child(trigger_panel)
			st_parent.move_child(trigger_panel, st_idx)
			r["status_drawer_panel"] = trigger_panel
			r["status_drawer_trigger"] = hit_btn
			r["status_drawer_chevron"] = chev_tr

	if r.has("copy_all_button") and r["copy_all_button"] is Button:
		var cp_b: Button = r["copy_all_button"] as Button
		cp_b.text = ""
		cp_b.tooltip_text = "Копировать весь контекст / диалог"
		cp_b.focus_mode = Control.FOCUS_NONE
		cp_b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cp_b.custom_minimum_size = Vector2(32, 30)
		IconManager.apply_button_icon(cp_b, "copy", 15)

	# 2.8) Лента прикреплённых файлов к текущему сообщению (скрыта, пока файлов нет)
	var att_scroll: ScrollContainer = ScrollContainer.new()
	att_scroll.visible = false
	att_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	att_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	att_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	att_scroll.custom_minimum_size = Vector2(0, 44)
	var att_box: HBoxContainer = HBoxContainer.new()
	att_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	att_box.add_theme_constant_override("separation", 6)
	att_scroll.add_child(att_box)
	r["pending_attachments_scroll"] = att_scroll
	r["pending_attachments_box"] = att_box

	# 3) Перестраиваем строку ввода: [TextEdit во всю ширину] | [Адаптивная сетка 4 кнопок: Мысли, Сеть, Скрепка, Отправить/Стоп]
	# Компоновка сетки автоматически подстраивается под базовую высоту поля ввода: 1 столбец → 2×2 → 1 строка
	if r.has("input_text_edit") and r["input_text_edit"] is TextEdit:
		var te: TextEdit = r["input_text_edit"]
		te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		te.scroll_fit_content_height = false
		te.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		te.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var inp_row: Node = te.get_parent()
		if inp_row != null:
			if inp_row.get_parent() == bottom_dock_vbox:
				bottom_dock_vbox.add_child(att_scroll)
				bottom_dock_vbox.move_child(att_scroll, inp_row.get_index())
			else:
				bottom_dock_vbox.add_child(att_scroll)
			if inp_row is BoxContainer:
				(inp_row as BoxContainer).add_theme_constant_override("separation", 6)

			# Убираем старые контейнеры кнопок контекста из строки ввода (они в StatusControlsPopup)
			for ctx_legacy_k in ["no_context_btn", "temp_context_btn"]:
				var cb: Button = r.get(ctx_legacy_k, null) as Button
				if cb != null:
					if cb.get_parent() != null:
						cb.get_parent().remove_child(cb)
					cb.visible = false
					cb.queue_free()
					r.erase(ctx_legacy_k)

			var actions_grid: GridContainer = GridContainer.new()
			actions_grid.columns = 2
			actions_grid.size_flags_horizontal = Control.SIZE_SHRINK_END
			actions_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			actions_grid.add_theme_constant_override("h_separation", 4)
			actions_grid.add_theme_constant_override("v_separation", 4)
			r["input_actions_grid"] = actions_grid

			# Кнопка 1: Режим размышлений / Быстро
			var fast_btn: Button = r.get("fast_mode_btn", null) as Button
			if fast_btn == null:
				fast_btn = Button.new()
				r["fast_mode_btn"] = fast_btn
			elif fast_btn.get_parent() != null:
				fast_btn.get_parent().remove_child(fast_btn)
			fast_btn.visible = true
			fast_btn.text = ""
			fast_btn.focus_mode = Control.FOCUS_NONE
			fast_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			fast_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			fast_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			fast_btn.custom_minimum_size = Vector2(36, 36)
			IconManager.apply_button_icon(fast_btn, "brain", 17)
			actions_grid.add_child(fast_btn)

			# Кнопка 2: Поиск в сети
			var web_btn: Button = r.get("web_search_btn", null) as Button
			if web_btn == null:
				web_btn = Button.new()
				r["web_search_btn"] = web_btn
			elif web_btn.get_parent() != null:
				web_btn.get_parent().remove_child(web_btn)
			web_btn.visible = true
			web_btn.text = ""
			web_btn.focus_mode = Control.FOCUS_NONE
			web_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			web_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			web_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			web_btn.custom_minimum_size = Vector2(36, 36)
			IconManager.apply_button_icon(web_btn, "globe", 17)
			actions_grid.add_child(web_btn)

			# Кнопка 3: Скрепка (прикрепить файл)
			var attach_btn: Button = Button.new()
			attach_btn.visible = true
			attach_btn.text = ""
			attach_btn.focus_mode = Control.FOCUS_NONE
			attach_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			attach_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			attach_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			attach_btn.custom_minimum_size = Vector2(36, 36)
			attach_btn.tooltip_text = "Прикрепить файлы с устройства (также поддерживаются перетаскивание и Ctrl+V)"
			IconManager.apply_button_icon(attach_btn, "paperclip", 17)
			r["attach_file_btn"] = attach_btn
			actions_grid.add_child(attach_btn)

			# Кнопка 4: Отправить / Стоп
			var send_btn: Button = r.get("send_button", null) as Button
			if send_btn != null:
				if send_btn.get_parent() != null:
					send_btn.get_parent().remove_child(send_btn)
				send_btn.visible = true
				send_btn.focus_mode = Control.FOCUS_NONE
				send_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				send_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				send_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				send_btn.custom_minimum_size = Vector2(36, 36)
				actions_grid.add_child(send_btn)

			# Удаляем пустые промежуточные контейнеры, оставшиеся после переноса кнопок в actions_grid
			var leftover_nodes: Array[Node] = []
			for ch in inp_row.get_children():
				if ch != te and ch != actions_grid:
					leftover_nodes.append(ch)
			for ln in leftover_nodes:
				inp_row.remove_child(ln)
				ln.queue_free()

			inp_row.add_child(actions_grid)

	# Полноширинная полупрозрачная подложка с блюром + статус-бар поверх всего окна (вкл. правую колонку в горизонтальной вёрстке)
	var status_bar_blur_copy: BackBufferCopy = BackBufferCopy.new()
	status_bar_blur_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	status_bar_blur_copy.z_index = 43
	status_bar_blur_copy.visible = false
	target.add_child(status_bar_blur_copy)
	r["status_bar_blur_copy"] = status_bar_blur_copy

	var cutout_status_blur_bg: ColorRect = ColorRect.new()
	cutout_status_blur_bg.visible = false
	cutout_status_blur_bg.z_index = 44
	cutout_status_blur_bg.color = Color.WHITE
	cutout_status_blur_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutout_status_blur_bg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cutout_status_blur_bg.offset_left = 0.0
	cutout_status_blur_bg.offset_right = 0.0
	cutout_status_blur_bg.offset_top = 0.0
	cutout_status_blur_bg.offset_bottom = 30.0
	target.add_child(cutout_status_blur_bg)
	r["cutout_status_blur_bg"] = cutout_status_blur_bg

	var cutout_bar: PanelContainer = PanelContainer.new()
	cutout_bar.visible = false
	cutout_bar.z_index = 45
	cutout_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutout_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cutout_bar.offset_left = 0
	cutout_bar.offset_right = 0
	cutout_bar.offset_top = 0
	cutout_bar.offset_bottom = 30
	var cutout_margin: MarginContainer = MarginContainer.new()
	cutout_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutout_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cutout_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cutout_margin.add_theme_constant_override("margin_left", 14)
	cutout_margin.add_theme_constant_override("margin_right", 14)
	cutout_margin.add_theme_constant_override("margin_top", 2)
	cutout_margin.add_theme_constant_override("margin_bottom", 2)
	cutout_bar.add_child(cutout_margin)
	var cutout_row: HBoxContainer = HBoxContainer.new()
	cutout_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutout_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cutout_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cutout_row.add_theme_constant_override("separation", 8)
	var cutout_time_lbl: Label = Label.new()
	cutout_time_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutout_time_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cutout_time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cutout_time_lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cutout_row.add_child(cutout_time_lbl)
	var cutout_right_lbl: Label = Label.new()
	cutout_right_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutout_right_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cutout_right_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cutout_right_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cutout_right_lbl.clip_text = true
	cutout_right_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cutout_row.add_child(cutout_right_lbl)
	cutout_margin.add_child(cutout_row)
	target.add_child(cutout_bar)
	r["cutout_status_bar"] = cutout_bar
	r["cutout_bg_panel"] = cutout_bar
	r["cutout_margin"] = cutout_margin
	r["cutout_time_lbl"] = cutout_time_lbl
	r["cutout_right_lbl"] = cutout_right_lbl

	if r.has("messages_scroll"):
		CommonStyle.enable_touch_scroll(r["messages_scroll"])
	else:
		CommonStyle.enable_touch_scroll(r["narrative_box"])
	return r

static func _make_panel_mobile_safe(node: Node) -> void:
	if node == null:
		return
	if node is Control:
		var c: Control = node as Control
		if c is PanelContainer or c is ScrollContainer:
			c.clip_contents = true
			c.custom_minimum_size.x = 0.0
		if c is ScrollContainer:
			var sc: ScrollContainer = c as ScrollContainer
			sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			CommonStyle.enable_touch_scroll(sc)
		elif c is RichTextLabel:
			var rtl: RichTextLabel = c as RichTextLabel
			rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rtl.custom_minimum_size.x = 0.0
			rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		elif c is Label:
			var lbl: Label = c as Label
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.custom_minimum_size.x = 0.0
			lbl.clip_text = false
			if lbl.get_parent() is VBoxContainer or lbl.get_parent() is HBoxContainer:
				lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		elif c is Button:
			var btn: Button = c as Button
			if btn.icon != null or btn.text.length() <= 3:
				btn.custom_minimum_size.x = minf(maxf(btn.custom_minimum_size.x, 30.0), 36.0)
			else:
				btn.custom_minimum_size.x = 0.0
				btn.clip_text = true
		elif c is ProgressBar:
			c.custom_minimum_size.x = 0.0
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		elif c is BoxContainer:
			c.custom_minimum_size.x = 0.0
	for ch in node.get_children():
		_make_panel_mobile_safe(ch)

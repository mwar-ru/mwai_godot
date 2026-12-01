class_name UIBuilder
extends RefCounted

static func build(target: Control) -> Dictionary:
	var r: Dictionary = {}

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

	var mobile_top_row: HBoxContainer = HBoxContainer.new()
	mobile_top_row.add_theme_constant_override("separation", 8)
	mobile_top_row.visible = false
	root_vbox.add_child(mobile_top_row)
	r["mobile_top_row"] = mobile_top_row

	var desktop_split: HSplitContainer = HSplitContainer.new()
	desktop_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desktop_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(desktop_split)
	r["desktop_split"] = desktop_split

	var left_vbox: VBoxContainer = VBoxContainer.new()
	left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vbox.add_theme_constant_override("separation", 8)
	r["left_vbox"] = left_vbox
	desktop_split.add_child(left_vbox)

	SmartBarBuilder.build(left_vbox, r)
	NarrativeWelcomeBuilder.build(left_vbox, r)
	InputStatusBuilder.build(left_vbox, r)
	RightPanelBuilder.build(desktop_split, r)

	# Оборачиваем choices_container в ScrollContainer с ограничением высоты <= 40% окна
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
			cc_parent.add_child(choices_scroll)
			cc_parent.move_child(choices_scroll, cc_idx)
			r["choices_scroll"] = choices_scroll
			CommonStyle.enable_touch_scroll(choices_scroll)

	if r.has("messages_scroll"):
		CommonStyle.enable_touch_scroll(r["messages_scroll"])
	else:
		CommonStyle.enable_touch_scroll(r["narrative_box"])
	return r

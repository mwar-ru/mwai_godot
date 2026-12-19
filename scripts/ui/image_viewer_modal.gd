class_name ImageViewerModal
extends Control

signal open_external_requested(path: String)
signal closed

const MIN_REL_ZOOM: float = 0.25
const MAX_REL_ZOOM: float = 8.0

var is_open: bool = false
var _current_path: String = ""
var _texture: Texture2D = null
var _img_size: Vector2 = Vector2.ONE
var _fit_scale: float = 1.0
var _rel_zoom: float = 1.0
var _pan_offset: Vector2 = Vector2.ZERO

var _bg_rect: ColorRect = null
var _top_bar: PanelContainer = null
var _title_lbl: Label = null
var _meta_lbl: Label = null
var _btn_zoom_out: Button = null
var _btn_zoom_pct: Button = null
var _btn_zoom_in: Button = null
var _btn_fit: Button = null
var _btn_external: Button = null
var _btn_close: Button = null
var _canvas_wrap: Control = null
var _img_rect: TextureRect = null
var _hint_lbl: Label = null
var _anim_tween: Tween = null

var _dragging_mouse: bool = false
var _drag_last_pos: Vector2 = Vector2.ZERO
var _touches: Dictionary = {}
var _pinch_active: bool = false
var _pinch_last_dist: float = 0.0
var _pinch_last_mid: Vector2 = Vector2.ZERO
var _last_tap_ms: int = 0
var _last_tap_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	visible = false
	top_level = true
	z_index = 148
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	get_viewport().size_changed.connect(_on_viewport_resized)

func _build_ui() -> void:
	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.color = Color(0.03, 0.04, 0.07, 0.92)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg_rect)

	_canvas_wrap = Control.new()
	_canvas_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas_wrap.clip_contents = true
	_canvas_wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas_wrap.gui_input.connect(_on_canvas_gui_input)
	add_child(_canvas_wrap)

	_img_rect = TextureRect.new()
	_img_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_img_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_img_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_img_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_canvas_wrap.add_child(_img_rect)

	_top_bar = PanelContainer.new()
	_top_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_top_bar)

	var tb_row: HBoxContainer = HBoxContainer.new()
	tb_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb_row.add_theme_constant_override("separation", 6)
	_top_bar.add_child(tb_row)

	var info_vb: VBoxContainer = VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vb.add_theme_constant_override("separation", 1)
	tb_row.add_child(info_vb)

	_title_lbl = Label.new()
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_child(_title_lbl)

	_meta_lbl = Label.new()
	_meta_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_child(_meta_lbl)

	var tools_hb: HBoxContainer = HBoxContainer.new()
	tools_hb.size_flags_horizontal = Control.SIZE_SHRINK_END
	tools_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tools_hb.add_theme_constant_override("separation", 4)
	tb_row.add_child(tools_hb)

	_btn_zoom_out = _make_tool_btn("Уменьшить (Ctrl+-)", func(): zoom_by_factor(1.0 / 1.25))
	_btn_zoom_pct = _make_tool_btn("Сбросить масштаб (Ctrl+0) / 100%", func(): _toggle_fit_or_actual())
	_btn_zoom_pct.text = "100%"
	_btn_zoom_in = _make_tool_btn("Увеличить (Ctrl++)", func(): zoom_by_factor(1.25))
	_btn_fit = _make_tool_btn("Вписать в экран (Ctrl+0)", func(): reset_view())
	_btn_external = _make_tool_btn("Открыть исходный файл в системе", func():
		if _current_path != "":
			open_external_requested.emit(_current_path)
	)
	_btn_close = _make_tool_btn("Закрыть (Esc)", func(): close())

	tools_hb.add_child(_btn_zoom_out)
	tools_hb.add_child(_btn_zoom_pct)
	tools_hb.add_child(_btn_zoom_in)
	tools_hb.add_child(_btn_fit)
	tools_hb.add_child(_btn_external)
	tools_hb.add_child(_btn_close)

	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var is_touch: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("ios")
	_hint_lbl.text = "Щипок двумя пальцами — масштаб · Свайп — панорама · Двойной тап — 2×" if is_touch else "Колесо мыши / Ctrl + / − — масштаб · Перетаскивание — панорама · Двойной клик — 2× · Esc — закрыть"
	add_child(_hint_lbl)

	apply_theme()

func _make_tool_btn(tip: String, cb: Callable) -> Button:
	var b: Button = Button.new()
	b.text = ""
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(34, 34)
	b.pressed.connect(cb)
	return b

func apply_theme() -> void:
	if _top_bar == null:
		return
	var pal: Dictionary = ThemeManager.get_palette()
	var dark: bool = ThemeManager.is_dark()
	var base_fs: int = ThemeManager.last_font_size
	if _bg_rect != null:
		_bg_rect.color = Color(0.03, 0.04, 0.07, 0.93) if dark else Color(0.07, 0.09, 0.14, 0.88)
	var bar_bg: Color = Color(0.09, 0.12, 0.18, 0.94) if dark else Color(0.97, 0.98, 1.0, 0.96)
	var bar_bd: Color = pal["border"]
	_top_bar.add_theme_stylebox_override("panel", CommonStyle.make_flat_stylebox(bar_bg, bar_bd, 1, 12, 12, 8))
	_title_lbl.add_theme_font_size_override("font_size", maxi(13, base_fs - 1))
	_title_lbl.add_theme_color_override("font_color", pal["text"])
	_meta_lbl.add_theme_font_size_override("font_size", maxi(11, base_fs - 3))
	_meta_lbl.add_theme_color_override("font_color", pal["text_muted"])
	_hint_lbl.add_theme_font_size_override("font_size", maxi(11, base_fs - 3))
	_hint_lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96, 0.78))

	var btn_sb_n: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_subtle"], pal["border"], 1, 8, 8, 4)
	var btn_sb_h: StyleBoxFlat = CommonStyle.make_flat_stylebox(pal["bg_hover"], pal["accent"], 1, 8, 8, 4)
	var fg: Color = pal["text"]
	for b in [_btn_zoom_out, _btn_zoom_pct, _btn_zoom_in, _btn_fit, _btn_external, _btn_close]:
		if b != null:
			b.add_theme_stylebox_override("normal", btn_sb_n)
			b.add_theme_stylebox_override("hover", btn_sb_h)
			b.add_theme_stylebox_override("pressed", btn_sb_h)
			b.add_theme_stylebox_override("focus", btn_sb_n)
			b.add_theme_color_override("font_color", fg)
			b.add_theme_color_override("font_hover_color", pal["accent"])
			b.add_theme_font_size_override("font_size", maxi(12, base_fs - 2))
	IconManager.apply_button_icon(_btn_zoom_out, "zoom_out", 16, fg)
	IconManager.apply_button_icon(_btn_zoom_in, "zoom_in", 16, fg)
	IconManager.apply_button_icon(_btn_fit, "fit", 16, fg)
	IconManager.apply_button_icon(_btn_external, "external_link", 16, fg)
	IconManager.apply_button_icon(_btn_close, "close", 16, fg)

func open_preview(preview_data: Dictionary) -> void:
	var tex_var: Variant = preview_data.get("texture", null)
	if not (tex_var is Texture2D):
		return
	_texture = tex_var as Texture2D
	_img_rect.texture = _texture
	_current_path = str(preview_data.get("path", ""))
	var fname: String = str(preview_data.get("name", "Изображение"))
	var mw: int = int(preview_data.get("model_w", _texture.get_width()))
	var mh: int = int(preview_data.get("model_h", _texture.get_height()))
	var ow: int = int(preview_data.get("orig_w", 0))
	var oh: int = int(preview_data.get("orig_h", 0))
	var mbytes: int = int(preview_data.get("model_bytes", 0))
	var obytes: int = int(preview_data.get("orig_bytes", 0))
	var mime: String = str(preview_data.get("mime", "image/jpeg")).replace("image/", "").to_upper()
	var resized: bool = bool(preview_data.get("resized", false))
	var compressed: bool = bool(preview_data.get("compressed", false))

	_img_size = Vector2(maxf(1.0, float(mw)), maxf(1.0, float(mh)))
	_title_lbl.text = fname
	var meta_parts: PackedStringArray = PackedStringArray()
	meta_parts.append("Вид для модели: %d×%d · %s · %s" % [mw, mh, mime, FileAttachmentManager.format_size(mbytes)])
	if resized and ow > 0 and oh > 0:
		meta_parts.append("сжато с %d×%d (%s)" % [ow, oh, FileAttachmentManager.format_size(obytes)])
	elif compressed and obytes > 0 and obytes != mbytes:
		meta_parts.append("пережато с %s" % FileAttachmentManager.format_size(obytes))
	else:
		meta_parts.append("без сжатия")
	_meta_lbl.text = " · ".join(meta_parts)
	_btn_external.visible = (_current_path != "" and FileAccess.file_exists(_current_path))

	_touches.clear()
	_pinch_active = false
	_dragging_mouse = false
	apply_theme()
	visible = true
	is_open = true
	var vp_f: Viewport = get_viewport()
	if vp_f != null:
		vp_f.gui_release_focus()
	_rel_zoom = 1.0
	_pan_offset = Vector2.ZERO
	_layout_overlay()
	reset_view()
	call_deferred("_layout_and_reset")
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	modulate.a = 0.0
	_anim_tween = create_tween()
	_anim_tween.tween_property(self, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _layout_and_reset() -> void:
	if not is_open:
		return
	_layout_overlay()
	reset_view()

func _on_viewport_resized() -> void:
	if not is_open:
		return
	_layout_overlay()
	_recompute_fit_scale()
	_update_image_transform()

func _layout_overlay() -> void:
	var vp: Rect2 = get_viewport_rect()
	position = Vector2.ZERO
	size = vp.size
	if _bg_rect != null:
		_bg_rect.position = Vector2.ZERO
		_bg_rect.size = vp.size
	var top_inset: float = float(CommonStyle.get_top_safe_inset_ui(self))
	var pad_x: float = 12.0
	var bar_y: float = maxf(10.0, top_inset + 6.0)
	var bar_w: float = maxf(240.0, vp.size.x - pad_x * 2.0)
	_top_bar.position = Vector2(pad_x, bar_y)
	_top_bar.size = Vector2(bar_w, maxf(48.0, _top_bar.get_combined_minimum_size().y))
	var bar_bottom: float = _top_bar.position.y + _top_bar.size.y
	var hint_h: float = 24.0
	_hint_lbl.position = Vector2(pad_x, vp.size.y - hint_h - 8.0)
	_hint_lbl.size = Vector2(bar_w, hint_h)
	_canvas_wrap.position = Vector2(0.0, bar_bottom + 6.0)
	_canvas_wrap.size = Vector2(vp.size.x, maxf(120.0, vp.size.y - bar_bottom - hint_h - 16.0))

func _recompute_fit_scale() -> void:
	var area: Vector2 = _canvas_wrap.size - Vector2(24.0, 24.0)
	if area.x < 32.0 or area.y < 32.0 or _img_size.x <= 0.0 or _img_size.y <= 0.0:
		_fit_scale = 1.0
		return
	_fit_scale = minf(area.x / _img_size.x, area.y / _img_size.y)
	_fit_scale = clampf(_fit_scale, 0.05, 4.0)

func reset_view() -> void:
	_recompute_fit_scale()
	_rel_zoom = 1.0
	_pan_offset = Vector2.ZERO
	_update_image_transform()

func _toggle_fit_or_actual() -> void:
	var actual_rel: float = 1.0 / maxf(_fit_scale, 0.01)
	if absf(_rel_zoom - 1.0) > 0.08:
		reset_view()
	elif absf(actual_rel - 1.0) > 0.08:
		set_zoom_at(clampf(actual_rel, MIN_REL_ZOOM, MAX_REL_ZOOM), _canvas_wrap.size * 0.5)
	else:
		set_zoom_at(2.0, _canvas_wrap.size * 0.5)

func zoom_by_factor(factor: float, pivot_local: Vector2 = Vector2(-1.0, -1.0)) -> void:
	var pivot: Vector2 = pivot_local if pivot_local.x >= 0.0 else (_canvas_wrap.size * 0.5)
	set_zoom_at(_rel_zoom * factor, pivot)

func set_zoom_at(target_rel_zoom: float, pivot_local: Vector2) -> void:
	var next_z: float = clampf(target_rel_zoom, MIN_REL_ZOOM, MAX_REL_ZOOM)
	if absf(next_z - _rel_zoom) < 0.0001:
		return
	var center: Vector2 = _canvas_wrap.size * 0.5
	var ratio: float = next_z / maxf(_rel_zoom, 0.001)
	_pan_offset = (pivot_local - center) * (1.0 - ratio) + _pan_offset * ratio
	_rel_zoom = next_z
	_clamp_pan()
	_update_image_transform()

func _clamp_pan() -> void:
	var eff_scale: float = _fit_scale * _rel_zoom
	var drawn: Vector2 = _img_size * eff_scale
	var max_x: float = maxf(0.0, (drawn.x - _canvas_wrap.size.x) * 0.5 + 48.0)
	var max_y: float = maxf(0.0, (drawn.y - _canvas_wrap.size.y) * 0.5 + 48.0)
	if _rel_zoom <= 1.02:
		_pan_offset = Vector2.ZERO
	else:
		_pan_offset.x = clampf(_pan_offset.x, -max_x, max_x)
		_pan_offset.y = clampf(_pan_offset.y, -max_y, max_y)

func _update_image_transform() -> void:
	if _img_rect == null or _canvas_wrap == null:
		return
	_clamp_pan()
	var eff_scale: float = _fit_scale * _rel_zoom
	var drawn: Vector2 = _img_size * eff_scale
	var center: Vector2 = _canvas_wrap.size * 0.5 + _pan_offset
	_img_rect.size = drawn
	_img_rect.position = center - drawn * 0.5
	if _btn_zoom_pct != null:
		var pct: int = int(roundf(eff_scale * 100.0))
		_btn_zoom_pct.text = "%d%%" % pct

func handle_shortcut_key(ke: InputEventKey) -> bool:
	if (not is_open and not visible) or not ke.pressed:
		return false
	if ke.keycode == KEY_ESCAPE or ke.keycode == KEY_BACK or ke.physical_keycode == KEY_BACK or ke.is_action("ui_cancel"):
		close()
		return true
	if ke.ctrl_pressed or ke.meta_pressed:
		if ke.keycode == KEY_EQUAL or ke.keycode == KEY_PLUS or ke.keycode == KEY_KP_ADD or ke.unicode == 43 or ke.unicode == 61:
			zoom_by_factor(1.25)
			return true
		if ke.keycode == KEY_MINUS or ke.keycode == KEY_KP_SUBTRACT or ke.unicode == 45:
			zoom_by_factor(1.0 / 1.25)
			return true
		if ke.keycode == KEY_0 or ke.keycode == KEY_KP_0:
			reset_view()
			return true
	return false

func _on_canvas_gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by_factor(1.18, mb.position)
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by_factor(1.0 / 1.18, mb.position)
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.double_click:
				_toggle_double_tap_zoom(mb.position)
				accept_event()
				return
			_dragging_mouse = mb.pressed
			_drag_last_pos = mb.position
			accept_event()
			return
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _dragging_mouse and _touches.is_empty():
			_pan_offset += mm.position - _drag_last_pos
			_drag_last_pos = mm.position
			_update_image_transform()
			accept_event()
			return
	elif event is InputEventMagnifyGesture:
		var mg: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		if mg.factor > 0.0:
			zoom_by_factor(mg.factor, mg.position)
			accept_event()
			return
	elif event is InputEventPanGesture:
		var pg: InputEventPanGesture = event as InputEventPanGesture
		_pan_offset -= pg.delta * 18.0
		_update_image_transform()
		accept_event()
		return
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 1:
				var now_ms: int = Time.get_ticks_msec()
				if now_ms - _last_tap_ms <= 320 and st.position.distance_to(_last_tap_pos) <= 44.0:
					_last_tap_ms = 0
					_toggle_double_tap_zoom(st.position)
				else:
					_last_tap_ms = now_ms
					_last_tap_pos = st.position
			elif _touches.size() >= 2:
				_last_tap_ms = 0
				_begin_pinch_from_touches()
		else:
			_touches.erase(st.index)
			if _touches.size() < 2:
				_pinch_active = false
		accept_event()
		return
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			_update_pinch_from_touches()
		elif _touches.size() == 1:
			_pan_offset += sd.relative
			_update_image_transform()
		accept_event()
		return

func _toggle_double_tap_zoom(local_pos: Vector2) -> void:
	if _rel_zoom > 1.15:
		reset_view()
	else:
		set_zoom_at(2.2, local_pos)

func _begin_pinch_from_touches() -> void:
	var pts: Array = _touches.values()
	if pts.size() < 2:
		return
	var p0: Vector2 = pts[0] as Vector2
	var p1: Vector2 = pts[1] as Vector2
	_pinch_last_dist = maxf(4.0, p0.distance_to(p1))
	_pinch_last_mid = (p0 + p1) * 0.5
	_pinch_active = true

func _update_pinch_from_touches() -> void:
	var pts: Array = _touches.values()
	if pts.size() < 2:
		_pinch_active = false
		return
	var p0: Vector2 = pts[0] as Vector2
	var p1: Vector2 = pts[1] as Vector2
	var cur_dist: float = maxf(4.0, p0.distance_to(p1))
	var cur_mid: Vector2 = (p0 + p1) * 0.5
	if not _pinch_active:
		_pinch_last_dist = cur_dist
		_pinch_last_mid = cur_mid
		_pinch_active = true
		return
	var factor: float = cur_dist / maxf(4.0, _pinch_last_dist)
	_pan_offset += cur_mid - _pinch_last_mid
	_pinch_last_dist = cur_dist
	_pinch_last_mid = cur_mid
	set_zoom_at(_rel_zoom * factor, cur_mid)

func close() -> void:
	if not is_open and not visible:
		return
	is_open = false
	visible = false
	_touches.clear()
	_pinch_active = false
	_dragging_mouse = false
	closed.emit()

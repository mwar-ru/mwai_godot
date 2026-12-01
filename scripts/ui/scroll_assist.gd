class_name ScrollAssist
extends Node

var host: Control
var ui: Dictionary = {}

# Desktop MMB autoscroll state
var _mmb_scrolling: bool = false
var _mmb_origin: Vector2 = Vector2.ZERO
var _mmb_scroll_accum: float = 0.0
var _mmb_target: ScrollContainer = null
var _mmb_indicator: PanelContainer = null

# Mobile touch swipe + kinetic inertia state
var _touch_active: bool = false
var _touch_index: int = -1
var _touch_dragging: bool = false
var _touch_start_pos: Vector2 = Vector2.ZERO
var _touch_last_pos: Vector2 = Vector2.ZERO
var _touch_target: ScrollContainer = null
var _touch_velocity_y: float = 0.0
var _inertia_target: ScrollContainer = null

const TOUCH_DEADZONE_PX: float = 10.0
const INERTIA_FRICTION: float = 6.5

func setup(p_host: Control, p_ui: Dictionary) -> void:
	host = p_host
	ui = p_ui
	_setup_mmb_indicator()

func _setup_mmb_indicator() -> void:
	if host == null or _mmb_indicator != null:
		return
	_mmb_indicator = PanelContainer.new()
	_mmb_indicator.visible = false
	_mmb_indicator.top_level = true
	_mmb_indicator.z_index = 200
	_mmb_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.20, 0.88)
	sb.border_color = Color("#38BDF8")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	_mmb_indicator.add_theme_stylebox_override("panel", sb)
	var lbl: Label = Label.new()
	lbl.text = "⇅"
	lbl.add_theme_color_override("font_color", Color("#38BDF8"))
	lbl.add_theme_font_size_override("font_size", 14)
	_mmb_indicator.add_child(lbl)
	host.add_child(_mmb_indicator)

func stop_mmb_scroll() -> void:
	_mmb_scrolling = false
	_mmb_target = null
	_mmb_scroll_accum = 0.0
	if _mmb_indicator != null:
		_mmb_indicator.visible = false

func _is_scrollable(sc: ScrollContainer) -> bool:
	if sc == null or not is_instance_valid(sc) or not sc.is_visible_in_tree():
		return false
	var sb: VScrollBar = sc.get_v_scroll_bar()
	if sb == null:
		return false
	return sb.max_value > sb.page + 1.0

func _get_active_scroll_container() -> ScrollContainer:
	var candidates: Array[String] = ["messages_scroll", "choices_scroll", "welcome_scroll"]
	for k in candidates:
		if ui.has(k) and ui[k] is ScrollContainer:
			var sc: ScrollContainer = ui[k]
			if sc.is_visible_in_tree():
				return sc
	return null

func _find_scroll_under_pos(node: Node, pos: Vector2) -> ScrollContainer:
	if node == null or not is_instance_valid(node):
		return null
	if node is CanvasItem and not (node as CanvasItem).visible:
		return null
	var count: int = node.get_child_count()
	for i in range(count - 1, -1, -1):
		var found: ScrollContainer = _find_scroll_under_pos(node.get_child(i), pos)
		if found != null:
			return found
	if node is ScrollContainer:
		var sc: ScrollContainer = node as ScrollContainer
		if sc.is_visible_in_tree() and sc.get_global_rect().has_point(pos) and _is_scrollable(sc):
			return sc
	return null

func _is_point_in_scrollable_text_edit(node: Node, pos: Vector2) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if node is CanvasItem and not (node as CanvasItem).visible:
		return false
	for i in range(node.get_child_count() - 1, -1, -1):
		if _is_point_in_scrollable_text_edit(node.get_child(i), pos):
			return true
	if node is TextEdit:
		var te: TextEdit = node as TextEdit
		if te.is_visible_in_tree() and te.get_global_rect().has_point(pos):
			if te.has_focus() and te.get_line_count() > 2:
				return true
	return false

func _apply_scroll_delta(sc: ScrollContainer, dy: float) -> void:
	if sc == null or not is_instance_valid(sc):
		return
	var sb: VScrollBar = sc.get_v_scroll_bar()
	if sb == null:
		return
	var max_v: float = maxf(0.0, sb.max_value - sb.page)
	sc.scroll_vertical = int(clampf(float(sc.scroll_vertical) + dy, 0.0, max_v))

func _input(event: InputEvent) -> void:
	if host == null:
		return

	# 1. Мобильный свайп пальцем по любому ScrollContainer (Android / iOS)
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if te.pressed:
			if not _touch_active:
				_touch_velocity_y = 0.0
				_inertia_target = null
				if _is_point_in_scrollable_text_edit(host, te.position):
					return
				var sc_t: ScrollContainer = _find_scroll_under_pos(host, te.position)
				if sc_t != null:
					_touch_active = true
					_touch_index = te.index
					_touch_dragging = false
					_touch_start_pos = te.position
					_touch_last_pos = te.position
					_touch_target = sc_t
		elif te.index == _touch_index:
			var was_dragging: bool = _touch_dragging
			if _touch_dragging and _touch_target != null and absf(_touch_velocity_y) > 45.0:
				_inertia_target = _touch_target
			_touch_active = false
			_touch_index = -1
			_touch_dragging = false
			_touch_target = null
			if was_dragging:
				host.get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if _touch_active and sd.index == _touch_index and _touch_target != null and is_instance_valid(_touch_target):
			var total_delta: Vector2 = sd.position - _touch_start_pos
			if not _touch_dragging:
				if absf(total_delta.y) >= TOUCH_DEADZONE_PX and absf(total_delta.y) >= absf(total_delta.x) * 0.85:
					_touch_dragging = true
					_touch_last_pos = sd.position
				else:
					return
			var step_dy: float = sd.position.y - _touch_last_pos.y
			_touch_last_pos = sd.position
			_apply_scroll_delta(_touch_target, -step_dy)
			var vel_y: float = -sd.velocity.y
			if absf(vel_y) < 1.0:
				vel_y = -step_dy * 45.0
			_touch_velocity_y = lerpf(_touch_velocity_y, clampf(vel_y, -3200.0, 3200.0), 0.55)
			host.get_viewport().set_input_as_handled()
		return

	# 2. Десктопная прокрутка зажатием средней кнопки мыши (СКМ)
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				var target_sc: ScrollContainer = _find_scroll_under_pos(host, mb.position)
				if target_sc == null:
					target_sc = _get_active_scroll_container()
				if target_sc != null and _is_scrollable(target_sc):
					_mmb_scrolling = true
					_mmb_origin = mb.position
					_mmb_target = target_sc
					_mmb_scroll_accum = 0.0
					if _mmb_indicator != null:
						_mmb_indicator.position = mb.position - Vector2(14, 14)
						_mmb_indicator.visible = true
					host.get_viewport().set_input_as_handled()
			elif _mmb_scrolling:
				stop_mmb_scroll()
				host.get_viewport().set_input_as_handled()
			return
		if _mmb_scrolling and mb.pressed:
			stop_mmb_scroll()

	# 3. Клавиши PageUp / PageDown / Escape на ПК
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and ke.keycode == KEY_ESCAPE and _mmb_scrolling:
			stop_mmb_scroll()
			host.get_viewport().set_input_as_handled()
			return
		if ke.pressed and (ke.keycode == KEY_PAGEUP or ke.keycode == KEY_PAGEDOWN):
			var focus_owner: Control = host.get_viewport().gui_get_focus_owner()
			if focus_owner is TextEdit or focus_owner is CodeEdit:
				var te_f: TextEdit = focus_owner as TextEdit
				if te_f.get_line_count() > 2:
					return
			var mpos: Vector2 = host.get_viewport().get_mouse_position()
			var sc: ScrollContainer = _find_scroll_under_pos(host, mpos)
			if sc == null:
				sc = _get_active_scroll_container()
			if sc != null and _is_scrollable(sc):
				var step: float = maxf(180.0, sc.size.y * 0.82)
				var dir: float = -1.0 if ke.keycode == KEY_PAGEUP else 1.0
				_apply_scroll_delta(sc, dir * step)
				host.get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	# Инерция после отпускания свайпа на мобильных
	if _inertia_target != null:
		if not is_instance_valid(_inertia_target) or not _is_scrollable(_inertia_target) or absf(_touch_velocity_y) < 18.0:
			_inertia_target = null
			_touch_velocity_y = 0.0
		else:
			_apply_scroll_delta(_inertia_target, _touch_velocity_y * delta)
			_touch_velocity_y *= exp(-INERTIA_FRICTION * delta)

	# Автопрокрутка при удержании СКМ
	if _mmb_scrolling:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) or _mmb_target == null or not is_instance_valid(_mmb_target):
			stop_mmb_scroll()
		else:
			var cur_pos: Vector2 = host.get_viewport().get_mouse_position()
			var dy: float = cur_pos.y - _mmb_origin.y
			if absf(dy) > 8.0:
				var eff: float = dy - signf(dy) * 8.0
				var speed: float = signf(eff) * (absf(eff) * 5.8 + pow(absf(eff), 1.45) * 0.14)
				_mmb_scroll_accum += speed * delta
				var whole: int = int(_mmb_scroll_accum)
				if whole != 0:
					_mmb_scroll_accum -= float(whole)
					_apply_scroll_delta(_mmb_target, float(whole))

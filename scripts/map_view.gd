class_name MapView
extends Control

signal location_selected(loc_name: String)

var graph_data: Dictionary = {}
var current_loc: String = ""
var visited_locs: Array = []
var revealed_locs: Array = []
var root_loc: String = ""
var node_positions: Dictionary = {}

var map_pan: Vector2 = Vector2.ZERO
var map_zoom: float = 1.0
var is_dragging: bool = false
var drag_start: Vector2 = Vector2.ZERO
var drag_distance: float = 0.0
var last_pointer_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	clip_contents = true

func zoom_in() -> void:
	map_zoom = clampf(map_zoom + 0.15, 0.5, 2.5)
	queue_redraw()

func zoom_out() -> void:
	map_zoom = clampf(map_zoom - 0.15, 0.5, 2.5)
	queue_redraw()

func center_on_current() -> void:
	if current_loc != "" and node_positions.has(current_loc):
		var scale_f: float = clampf(minf(size.x, size.y) / 300.0, 0.7, 1.8) * map_zoom
		var curr_offset: Vector2 = (node_positions[current_loc] - Vector2(250, 70)) * scale_f
		map_pan = -curr_offset
	else:
		map_pan = Vector2.ZERO
	queue_redraw()

func reset_view() -> void:
	map_zoom = 1.0
	center_on_current()

func update_data(graph: Dictionary, curr: String, visited: Array, revealed: Array) -> void:
	var prev_loc: String = current_loc
	var graph_changed: bool = (graph.keys() != graph_data.keys())
	graph_data = graph
	current_loc = curr
	visited_locs = visited
	revealed_locs = revealed
	if graph_changed or node_positions.is_empty():
		if root_loc == "" or not graph_data.has(root_loc):
			root_loc = curr
		_compute_bfs_and_force_layout()
	if curr != "" and (curr != prev_loc or prev_loc == ""):
		center_on_current()
	else:
		queue_redraw()

func _compute_bfs_and_force_layout() -> void:
	node_positions.clear()
	var locations: Array = graph_data.keys()
	if locations.is_empty():
		return
	var base_loc: String = root_loc if graph_data.has(root_loc) else str(locations[0])
	var visited_bfs: Array = [base_loc]
	var queue: Array = [{"name": base_loc, "pos": Vector2(250, 70)}]
	node_positions[base_loc] = Vector2(250, 70)

	while queue.size() > 0:
		var item: Dictionary = queue.pop_front()
		var parent_name: String = str(item["name"])
		var parent_pos: Vector2 = item["pos"]
		var unvisited_nbrs: Array = []
		for nbr in graph_data.get(parent_name, {}).get("connections", []):
			if graph_data.has(nbr) and not visited_bfs.has(nbr):
				unvisited_nbrs.append(nbr)
				visited_bfs.append(nbr)
		var total: int = unvisited_nbrs.size()
		for i in range(total):
			var angle: float = (float(i) / float(maxi(1, total - 1)) - 0.5) * PI * 0.9 if total > 1 else 0.0
			var offset: Vector2 = Vector2(sin(angle) * 150.0, cos(angle) * 105.0)
			var nbr_pos: Vector2 = parent_pos + offset
			node_positions[unvisited_nbrs[i]] = nbr_pos
			queue.append({"name": unvisited_nbrs[i], "pos": nbr_pos})

	var unplaced_idx: int = 0
	for loc in locations:
		if not node_positions.has(loc):
			node_positions[loc] = Vector2(100 + unplaced_idx * 160.0, 380)
			unplaced_idx += 1

	for _iter in range(35):
		for a in locations:
			for b in locations:
				if a == b:
					continue
				var pa: Vector2 = node_positions.get(a, Vector2.ZERO)
				var pb: Vector2 = node_positions.get(b, Vector2.ZERO)
				var diff: Vector2 = pa - pb
				var dist: float = maxf(1.0, diff.length())
				if dist < 110.0:
					var push: Vector2 = diff.normalized() * ((110.0 - dist) * 0.18)
					if str(a) != base_loc:
						node_positions[a] = pa + push
					if str(b) != base_loc:
						node_positions[b] = pb - push

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMagnifyGesture:
		map_zoom = clampf(map_zoom * event.factor, 0.5, 2.5)
		queue_redraw()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				is_dragging = true
				drag_distance = 0.0
				last_pointer_pos = event.position
				drag_start = event.position - map_pan
			else:
				if is_dragging and drag_distance < 8.0:
					_handle_node_click(event.position)
				is_dragging = false
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_in()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_out()
	elif event is InputEventMouseMotion and is_dragging:
		drag_distance += event.position.distance_to(last_pointer_pos)
		last_pointer_pos = event.position
		map_pan = event.position - drag_start
		queue_redraw()

func _handle_node_click(click_pos: Vector2) -> void:
	var center: Vector2 = size / 2.0 + map_pan
	var scale_f: float = clampf(minf(size.x, size.y) / 300.0, 0.7, 1.8) * map_zoom
	for loc in graph_data:
		var loc_name: String = str(loc)
		var pt: Vector2 = (node_positions.get(loc, Vector2(250, 70)) - Vector2(250, 70)) * scale_f + center
		if click_pos.distance_to(pt) <= 26.0 * scale_f:
			if loc_name == current_loc:
				return
			if graph_data.get(current_loc, {}).get("connections", []).has(loc_name):
				location_selected.emit(loc_name)
			return

func _draw() -> void:
	var pal: Dictionary = ThemeManager.get_palette()
	var center: Vector2 = size / 2.0 + map_pan
	var scale_f: float = clampf(minf(size.x, size.y) / 300.0, 0.7, 1.8) * map_zoom

	for loc in graph_data:
		var start_pt: Vector2 = (node_positions.get(loc, Vector2(250, 70)) - Vector2(250, 70)) * scale_f + center
		for conn in graph_data.get(loc, {}).get("connections", []):
			if graph_data.has(conn):
				var end_pt: Vector2 = (node_positions.get(conn, Vector2(250, 70)) - Vector2(250, 70)) * scale_f + center
				var is_rev: bool = revealed_locs.has(loc) or visited_locs.has(loc)
				draw_line(start_pt, end_pt, pal["map_line"] if is_rev else Color(pal["border"], 0.4), 2.5 * scale_f, true)

	var font: Font = ThemeDB.fallback_font
	var f_size: int = int(clampf(14.0 * scale_f, 11.0, 20.0))
	for loc in graph_data:
		var loc_name: String = str(loc)
		var pt: Vector2 = (node_positions.get(loc, Vector2(250, 70)) - Vector2(250, 70)) * scale_f + center
		var is_curr: bool = (loc_name == current_loc)
		var is_rev: bool = revealed_locs.has(loc) or visited_locs.has(loc)
		var col: Color = pal["accent"] if is_curr else (pal["map_node"] if is_rev else pal["bg_subtle"])
		var border: Color = pal["text"] if is_curr else pal["border"]

		draw_circle(pt, 18.0 * scale_f, col)
		draw_arc(pt, 18.0 * scale_f, 0.0, TAU, 32, border, 2.2, true)

		var title: String = CommonStyle.strip_entity_tags(loc_name) if is_rev else "???"
		var text_sz: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, f_size)
		var text_pos: Vector2 = pt + Vector2(-text_sz.x / 2.0, 24.0 * scale_f + text_sz.y / 2.0)
		draw_rect(Rect2(text_pos.x - 4, text_pos.y - text_sz.y + 2, text_sz.x + 8, text_sz.y + 4), pal["map_label_bg"], true)
		draw_string(font, text_pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, f_size, pal["text"])

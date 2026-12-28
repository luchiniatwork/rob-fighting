class_name WorkshopDeck
extends Control
## A dedicated 3D view keeps projecting, picking and keyboard navigation in
## the same coordinate system, even with letterboxing or a resized window.

signal cell_changed(cell: Vector2i)
signal picked(cell: Vector2i, id: String, remove: bool)

const MINT := Color("62e8cf")
const AMBER := Color("ffbd67")
const BAD := Color("ff827a")
const GRID := PartCatalog.GRID
const CELL := PartCatalog.CELL
var cursor := Vector2i(2, 2)
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _overlay := Control.new()
var _spec: RobotSpec
var _model: RobotVisuals
var _selected := ""
var _brush_size := Vector2i.ZERO
var _allowed := true
var _angle := 0
var _show_balance := true


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	var container := SubViewportContainer.new()
	add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(_view)
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_2X
	_view.handle_input_locally = false
	_view.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("152131")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9dcf2")
	env.ambient_light_energy = 0.44
	_camera.environment = env
	_light(Vector3(-56, -40, 0), Color("fff0d6"), 1.06, true)
	_light(Vector3(-42, 148, 0), Color("a3d5ff"), 0.5, false)
	_bench()
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_marks)
	focus_entered.connect(_overlay.queue_redraw)
	focus_exited.connect(_overlay.queue_redraw)
	_view.size_changed.connect(_position_camera)
	_position_camera()


func show_robot(spec: RobotSpec) -> void:
	if _model != null:
		_model.queue_free()
	_spec = spec
	_model = RobotVisuals.build(spec)
	_view.add_child(_model)
	_position_camera()


func highlight(selected: String, footprint: Vector2i, allowed: bool) -> void:
	_selected = selected
	_brush_size = footprint
	_allowed = allowed
	_overlay.queue_redraw()


func change_angle() -> void:
	_angle = (_angle + 1) % 3
	_position_camera()


func toggle_balance() -> void:
	_show_balance = not _show_balance
	_overlay.queue_redraw()


func _position_camera() -> void:
	var bounds := AABB(-PartCatalog.HULL / 2.0, PartCatalog.HULL)
	if _spec != null:
		for part in _spec.parts:
			for box in JawMotion.parked_boxes(part):
				bounds = bounds.merge(box)
	var target := bounds.get_center()
	var offsets := [Vector3(0, 5, 3.25), Vector3(2.85, 3.6, 3.4), Vector3(0, 5, 0.01)]
	_camera.look_at_from_position(target + offsets[_angle], target)
	var aspect := float(_view.size.x) / maxi(_view.size.y, 1)
	var span := maxf(2.64, maxf(bounds.size.z, bounds.size.x) + 0.54)
	if _angle == 1:
		span += 0.32
	_camera.size = maxf(span, span / aspect)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_overlay.queue_redraw()


func _light(angles: Vector3, color: Color, strength: float, shadow: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = strength
	light.shadow_enabled = shadow
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 9.0
	_view.add_child(light)


func _bench() -> void:
	var stand := RobotVisuals.new()
	_view.add_child(stand)
	stand._box(stand, Vector3(0, -0.37, 0), Vector3(18, 0.10, 12), Color("16212e"))
	for i in range(-22, 23):
		var stripe := Color("223040") if i % 5 != 0 else Color("2f4050")
		stand._box(stand, Vector3(i * CELL, -0.32, 0), Vector3(0.005, 0.001, 8), stripe)
		stand._box(stand, Vector3(0, -0.32, i * CELL), Vector3(12, 0.001, 0.005), stripe)
	for side in [-1, 1]:
		stand._box(stand, Vector3(side * 0.93, -0.28, 0), Vector3(0.10, 0.075, 1.98), Color("101820"))
		for z in [-0.80, 0.80]:
			stand._box(stand, Vector3(side * 0.94, -0.23, z), Vector3(0.21, 0.075, 0.23), Color("455665"))
			stand._box(stand, Vector3(side * 0.94, -0.19, z), Vector3(0.045, 0.01, 0.18), Color("ffc076"))
	for x in GRID.x:
		for y in GRID.y:
			var pos := PartCatalog.center(Vector2i(x, y))
			stand._box(stand, pos, Vector3(CELL - 0.012, 0.008, CELL - 0.012), Color("233343"))
			stand._box(stand, pos + Vector3.UP * 0.005, Vector3(0.025, 0.003, 0.025), Color("587181"))


func screen_point(cell: Vector2i) -> Vector2:
	return _camera.unproject_position(PartCatalog.center(cell))


func _cell_at(point: Vector2) -> Vector2i:
	var ray := _camera.project_ray_normal(point)
	var hit: Vector3 = Plane(Vector3.UP, PartCatalog.DECK_Y).intersects_ray(_camera.project_ray_origin(point), ray)
	return Vector2i((Vector2(hit.x, hit.z) / CELL + Vector2(GRID) * 0.5).floor())


func _pick_part(pixel: Vector2) -> String:
	var start := _camera.project_ray_origin(pixel)
	var ray := _camera.project_ray_normal(pixel)
	var nearest := INF
	var id := ""
	for part in _spec.parts:
		var poses: Array[Transform3D] = [part.transform]
		var sizes: Array[Vector3] = [part.size]
		if part.has("link"):
			poses = JawMotion.poses(part, 0.0)
			sizes = JawMotion.sizes(part)
		for i in poses.size():
			var inverse := poses[i].affine_inverse()
			var bounds := AABB(-sizes[i] * 0.5, sizes[i])
			var point: Variant = bounds.intersects_ray(inverse * start, inverse.basis * ray)
			if point != null and (inverse * start).distance_to(point) < nearest:
				nearest = (inverse * start).distance_to(point)
				id = part.id
	return id


func _gui_input(event: InputEvent) -> void:
	if _spec == null:
		return
	if event is InputEventMouse:
		var cell := _cell_at(event.position)
		var valid := Rect2i(Vector2i.ZERO, GRID).has_point(cell)
		if valid and cell != cursor:
			move_cursor(cell)
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			grab_focus()
			var id := _pick_part(event.position)
			if valid or (id != "" and _brush_size == Vector2i.ZERO):
				picked.emit(cell, id, event.button_index == MOUSE_BUTTON_RIGHT)
			accept_event()
	elif event is InputEventJoypadButton and event.pressed:
		var step := Vector2i.ZERO
		match event.button_index:
			JOY_BUTTON_DPAD_UP: step = Vector2i.UP
			JOY_BUTTON_DPAD_DOWN: step = Vector2i.DOWN
			JOY_BUTTON_DPAD_LEFT: step = Vector2i.LEFT
			JOY_BUTTON_DPAD_RIGHT: step = Vector2i.RIGHT
			JOY_BUTTON_A: picked.emit(cursor, "", false)
			_: return
		# At the edge, let Godot move focus to the surrounding tools.
		if not Rect2i(Vector2i.ZERO, GRID).has_point(cursor + step):
			return
		if step != Vector2i.ZERO:
			move_cursor(cursor + step)
		accept_event()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_UP: move_cursor(cursor + Vector2i.UP)
			KEY_DOWN: move_cursor(cursor + Vector2i.DOWN)
			KEY_LEFT: move_cursor(cursor + Vector2i.LEFT)
			KEY_RIGHT: move_cursor(cursor + Vector2i.RIGHT)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: picked.emit(cursor, "", false)
			_: return
		accept_event()


func move_cursor(cell: Vector2i) -> void:
	cursor = cell.clamp(Vector2i.ZERO, GRID - Vector2i.ONE)
	cell_changed.emit(cursor)
	_overlay.queue_redraw()


func _outline(center: Vector3, width: float, depth: float, color: Color) -> void:
	var points := PackedVector2Array()
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2.ONE, Vector2(-1, 1)]:
		points.append(_camera.unproject_position(center + Vector3(corner.x * width, 0, corner.y * depth) / 2.0))
	_overlay.draw_colored_polygon(points, Color(color, 0.16))
	if color == BAD:
		_overlay.draw_line(points[0], points[2], color, 3.0, true)
		_overlay.draw_line(points[1], points[3], color, 3.0, true)
	points.append(points[0])
	_overlay.draw_polyline(points, color, 2.5, true)


func _draw_marks() -> void:
	if _spec == null:
		return
	var font := get_theme_default_font()
	var ink := Color("a6bfd3")
	# Painted registration corners and cross-hatched blocked placements.
	for x in [1, -1]:
		for y in [1, -1]:
			var corner := Vector2(9 if x == 1 else size.x - 9, 9 if y == 1 else size.y - 9)
			_overlay.draw_line(corner, corner + Vector2(x * 22, 0), ink, 2.0)
			_overlay.draw_line(corner, corner + Vector2(0, y * 22), ink, 2.0)
	if has_focus():
		_overlay.draw_rect(Rect2(Vector2.ONE, size - 2 * Vector2.ONE), Color(MINT, 0.7), false, 2.0)
	for x in GRID.x:
		var p := screen_point(Vector2i(x, GRID.y))
		_overlay.draw_string(font, p + Vector2(-6, 5), String.chr(65 + x), HORIZONTAL_ALIGNMENT_CENTER, 14, 14, ink)
	for y in GRID.y:
		var p := screen_point(Vector2i(-2, y))
		_overlay.draw_string(font, p + Vector2(-6, 5), str(y + 1), HORIZONTAL_ALIGNMENT_CENTER, 14, 14, ink)
	if _spec.outline != "open":
		for x in GRID.x:
			for y in GRID.y:
				var cell := Vector2i(x, y)
				if not PartCatalog.allowed(_spec.outline, cell):
					var p := screen_point(cell)
					_overlay.draw_line(p - Vector2(6, 6), p + Vector2(6, 6), ink, 2.0, true)
					_overlay.draw_line(p - Vector2(-6, 6), p + Vector2(-6, 6), ink, 2.0, true)
	if not _selected.is_empty():
		for part in _spec.parts:
			if part.id == _selected:
				for bounds in JawMotion.parked_boxes(part):
					var center := bounds.get_center() + Vector3.UP * (bounds.size.y / 2.0 + 0.01)
					_outline(center, bounds.size.x, bounds.size.z, AMBER)
	if _brush_size != Vector2i.ZERO:
		_outline(PartCatalog.center(cursor, _brush_size), _brush_size.x * CELL, _brush_size.y * CELL, MINT if _allowed else BAD)
	elif has_focus():
		_outline(PartCatalog.center(cursor), CELL, CELL, Color(MINT, 0.72))
	if _show_balance and _spec.mass > 0:
		var pos := _camera.unproject_position(_spec.center_of_mass)
		_overlay.draw_circle(pos, 10, Color("0c1a29"))
		_overlay.draw_circle(pos, 8, MINT, false, 2.0, true)
		_overlay.draw_line(pos - Vector2(13, 0), pos + Vector2(13, 0), MINT, 2.0)
		_overlay.draw_line(pos - Vector2(0, 13), pos + Vector2(0, 13), MINT, 2.0)

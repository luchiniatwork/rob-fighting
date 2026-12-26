class_name RobotShowcase
extends SubViewportContainer
## Render the actual assembly once per selection. No physics world or input
## is shared with the playable robot.
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _model: RobotVisuals
var _span := 3.6


func _ready() -> void:
	stretch = true
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_EXPAND_FILL
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_2X
	add_child(_view)
	_view.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.look_at_from_position(Vector3(-3.5, 2.65, -4.4), Vector3(0, -0.12, -0.06))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = WorkshopView.WELL
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d7e9fa")
	env.ambient_light_energy = 0.55
	_camera.environment = env
	for angle in [Vector3(-51, -127, 0), Vector3(-42, 47, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.shadow_enabled = angle.y < 0
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		light.directional_shadow_max_distance = 10.0
		light.light_color = Color("fff4e2") if light.shadow_enabled else Color("85d9ff")
		light.light_energy = 0.93 if light.shadow_enabled else 0.66
		_view.add_child(light)
	var stage := Node3D.new()
	_view.add_child(stage)
	var rim := ArenaMetal.paint(Color("394d60"), 0.4)
	var dark := ArenaMetal.paint(Color("182735"), 0.32)
	var brass := ArenaMetal.paint(WorkshopView.AMBER, 0.12, 0.3)
	# Recessed turntable with a warning band and matching datum marks.
	var ring := ArenaMetal.paint(WorkshopView.MINT, 0.1, 0.7)
	for band in [[1.68, 0.09, 0.50, rim], [1.64, 0.06, 0.43, dark], [1.65, 0.015, 0.42, ring],
			[1.72, 0.10, 0.35, rim], [1.66, 0.04, 0.28, dark]]:
		var strip := ArenaMetal.cylinder(stage, band[0], band[1], Vector3.DOWN * band[2], band[3])
		(strip.mesh as CylinderMesh).radial_segments = 60
	for i in 60:
		var at := Vector3(0, -0.256, 1.56).rotated(Vector3.UP, i * TAU / 60)
		ArenaMetal.box(stage, Vector3(0.055, 0.012, 0.14), at, brass if i % 10 < 3 else rim).rotation.y = i * TAU / 60 + 0.45
	_view.size_changed.connect(_frame)
	_frame()


func display(spec: RobotSpec, paint := RobotVisuals.DEFAULT_PAINT) -> void:
	if _model:
		_model.free()
	_model = RobotVisuals.build(spec, paint)
	_view.add_child(_model)
	_span = 3.65
	for part in spec.parts:
		var bounds: AABB = part.transform * AABB(-part.size * 0.5, part.size)
		for corner in 8:
			_span = maxf(_span, 2.0 * bounds.get_endpoint(corner).length() + 0.16)
	_frame()


func _frame() -> void:
	var aspect := float(_view.size.x) / maxi(1, _view.size.y)
	_camera.size = maxf(_span * 0.7, _span / maxf(aspect, 0.1))
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE

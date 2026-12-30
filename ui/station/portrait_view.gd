class_name PortraitView
extends SubViewportContainer
## A small room of its own with one HumanModel and a lamp: the man at the booking desk, in the interrogation room,
## the player in front of the mirror, or a still for a photo on the board (one render, then it stays).

const SCENE_MIRROR: StringName = &"mirror"
const SCENE_MUGSHOT: StringName = &"mugshot"
const SCENE_TABLE: StringName = &"table"
const SCENE_PHOTO: StringName = &"photo"
const SCENE_STAGE: StringName = &"stage"
const HEIGHT_LINES: int = 8
const TURN_SPEED: float = 0.5

var viewport: SubViewport = null
var model: HumanModel = null
var camera: Camera3D = null
var key_light: SpotLight3D = null
var kind: StringName = SCENE_MIRROR
## Radians per second the man turns (mirror).
var turn_speed: float = 0.0

var _stage: Node3D = null


## Builds the room of [param scene_kind] at [param pixel_size].
static func create(scene_kind: StringName, pixel_size: Vector2i) -> PortraitView:
	var view: PortraitView = PortraitView.new()
	view.kind = scene_kind
	view.stretch = false
	view.custom_minimum_size = Vector2(pixel_size)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.viewport = SubViewport.new()
	view.viewport.size = pixel_size
	view.viewport.own_world_3d = true
	view.viewport.transparent_bg = false
	view.viewport.msaa_3d = Viewport.MSAA_2X
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if scene_kind == SCENE_PHOTO else SubViewport.UPDATE_WHEN_VISIBLE
	view.add_child(view.viewport)
	view._build_stage()
	return view


## Shows a man with [param look] in [param pose].
func show_look(look: HumanLook, pose: HumanModel.Pose = HumanModel.Pose.LOCOMOTION) -> void:
	if model != null:
		_stage.remove_child(model)
		model.queue_free()
	model = HumanModel.new()
	model.look = look
	_stage.add_child(model)
	model.build(look)
	model.set_pose(pose)
	model.snap_pose()
	# The model looks along -Z, the camera stands there.
	if kind == SCENE_PHOTO:
		model.rotation.y = 0.25
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Stands another man in the room (the Mayor or Graves at a ceremony). Returns his model.
func add_man(look: HumanLook, at: Vector3, yaw: float, pose: HumanModel.Pose = HumanModel.Pose.LOCOMOTION) -> HumanModel:
	var man: HumanModel = HumanModel.new()
	man.look = look
	man.position = at
	man.rotation.y = yaw
	_stage.add_child(man)
	man.build(look)
	man.set_pose(pose)
	man.snap_pose()
	return man


func _process(delta: float) -> void:
	if model != null and not is_zero_approx(turn_speed):
		model.rotate_y(turn_speed * TabletContext.real_delta(delta))


func _build_stage() -> void:
	_stage = Node3D.new()
	viewport.add_child(_stage)
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	_stage.add_child(world_environment)
	camera = Camera3D.new()
	_stage.add_child(camera)
	key_light = SpotLight3D.new()
	key_light.spot_range = 7.0
	key_light.spot_angle = 38.0
	_stage.add_child(key_light)
	match kind:
		SCENE_MUGSHOT:
			environment.background_color = Color(0.55, 0.58, 0.6)
			environment.ambient_light_color = Color(0.75, 0.78, 0.82)
			environment.ambient_light_energy = 0.7
			_add_height_wall()
			_aim_camera(Vector3(0.0, 1.62, -1.45), Vector3(0.0, 1.6, 0.0), 32.0)
			_aim_light(Vector3(0.7, 2.5, -1.8), Vector3(0.0, 1.5, 0.0), 3.2, Color(1.0, 0.98, 0.94))
		SCENE_TABLE:
			environment.background_color = Color(0.015, 0.018, 0.024)
			environment.ambient_light_color = Color(0.32, 0.38, 0.5)
			environment.ambient_light_energy = 0.28
			_add_table_room()
			_aim_camera(Vector3(0.45, 1.36, -2.05), Vector3(0.0, 0.98, 0.0), 34.0)
			_aim_light(Vector3(0.0, 2.35, -0.55), Vector3(0.0, 0.7, -0.25), 7.5, Color(1.0, 0.9, 0.72))
			key_light.spot_angle = 52.0
		SCENE_PHOTO:
			environment.background_color = Color(0.36, 0.4, 0.44)
			environment.ambient_light_color = Color(0.8, 0.82, 0.86)
			environment.ambient_light_energy = 0.6
			_aim_camera(Vector3(0.0, 1.6, -1.15), Vector3(0.0, 1.57, 0.0), 30.0)
			_aim_light(Vector3(-0.8, 2.4, -1.5), Vector3(0.0, 1.5, 0.0), 2.6, Color(1.0, 0.95, 0.88))
		SCENE_STAGE:
			environment.background_color = Color(0.05, 0.07, 0.13)
			environment.ambient_light_color = Color(0.6, 0.68, 0.85)
			environment.ambient_light_energy = 0.5
			_add_ceremony_room()
			_aim_camera(Vector3(-0.35, 1.42, -3.0), Vector3(-0.35, 1.12, 0.2), 40.0)
			_aim_light(Vector3(0.6, 3.1, -2.6), Vector3(-0.3, 1.1, 0.0), 6.5, Color(1.0, 0.94, 0.84))
		_:
			environment.background_color = Color(0.09, 0.11, 0.15)
			environment.ambient_light_color = Color(0.6, 0.68, 0.82)
			environment.ambient_light_energy = 0.55
			_add_floor(Color(0.2, 0.21, 0.24))
			_aim_camera(Vector3(0.0, 1.2, -3.35), Vector3(0.0, 0.93, 0.0), 34.0)
			_aim_light(Vector3(1.3, 2.9, -2.4), Vector3(0.0, 1.1, 0.0), 5.5, Color(1.0, 0.95, 0.88))
			var rim: OmniLight3D = OmniLight3D.new()
			rim.position = Vector3(-1.2, 1.9, 1.3)
			rim.light_color = Color(0.45, 0.62, 1.0)
			rim.light_energy = 1.4
			rim.omni_range = 4.0
			_stage.add_child(rim)


func _aim_camera(from: Vector3, to: Vector3, fov: float) -> void:
	camera.fov = fov
	camera.near = 0.05
	camera.far = 12.0
	camera.look_at_from_position(from, to, Vector3.UP)


func _aim_light(from: Vector3, to: Vector3, energy: float, color: Color) -> void:
	key_light.look_at_from_position(from, to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.FORWARD)
	key_light.light_energy = energy
	key_light.light_color = color


func _add_floor(color: Color) -> void:
	_add_box(Vector3(6.0, 0.1, 6.0), Vector3(0.0, -0.05, 0.0), color)


## The wall with height lines every 10 cm.
func _add_height_wall() -> void:
	_add_box(Vector3(4.0, 3.0, 0.1), Vector3(0.0, 1.5, 0.45), Color(0.74, 0.76, 0.76))
	for index: int in HEIGHT_LINES:
		var y: float = 1.3 + float(index) * 0.1
		var strong: bool = index % 2 == 0
		_add_box(Vector3(4.0, 0.012 if strong else 0.005, 0.01), Vector3(0.0, y, 0.395), Color(0.16, 0.18, 0.22))
		if not strong:
			continue
		for side: float in [-1.0, 1.0]:
			var number: Label3D = Label3D.new()
			number.text = str(roundi(y * 100.0))
			number.font_size = 48
			number.pixel_size = 0.0011
			number.modulate = Color(0.12, 0.13, 0.17)
			number.outline_size = 0
			number.position = Vector3(side * 0.33, y + 0.032, 0.385)
			number.rotation.y = PI
			_stage.add_child(number)


## Interrogation room: table, lamp above it, dark wall with the mirror glass.
func _add_table_room() -> void:
	_add_floor(Color(0.1, 0.1, 0.11))
	_add_box(Vector3(5.0, 3.0, 0.1), Vector3(0.0, 1.5, 1.5), Color(0.17, 0.2, 0.22))
	_add_box(Vector3(1.9, 0.8, 0.04), Vector3(-0.35, 1.5, 1.43), Color(0.02, 0.03, 0.045), 0.05, 0.9)
	_add_box(Vector3(2.0, 0.05, 0.06), Vector3(-0.35, 1.92, 1.42), Color(0.3, 0.32, 0.35))
	_add_box(Vector3(2.0, 0.05, 0.06), Vector3(-0.35, 1.08, 1.42), Color(0.3, 0.32, 0.35))
	_add_box(Vector3(1.5, 0.05, 0.75), Vector3(0.0, 0.74, -0.62), Color(0.3, 0.31, 0.33), 0.35, 0.6)
	for x: float in [-0.68, 0.68]:
		_add_box(Vector3(0.05, 0.72, 0.05), Vector3(x, 0.36, -0.9), Color(0.12, 0.12, 0.13))
	_add_box(Vector3(0.45, 0.05, 0.45), Vector3(0.0, 0.43, 0.06), Color(0.14, 0.14, 0.15))
	_add_box(Vector3(0.45, 0.5, 0.04), Vector3(0.0, 0.75, 0.3), Color(0.14, 0.14, 0.15))
	# Paper cup and a folder.
	var cup: MeshInstance3D = MeshInstance3D.new()
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = 0.035
	cylinder.bottom_radius = 0.026
	cylinder.height = 0.1
	cup.mesh = cylinder
	cup.material_override = _material(Color(0.9, 0.89, 0.85))
	cup.position = Vector3(0.35, 0.815, -0.7)
	_stage.add_child(cup)
	_add_box(Vector3(0.26, 0.015, 0.34), Vector3(-0.3, 0.775, -0.72), Color(0.72, 0.6, 0.38))


## The lobby dressed for a ceremony: blue curtain with folds, wooden stage, two flags.
func _add_ceremony_room() -> void:
	_add_box(Vector3(7.0, 0.1, 5.0), Vector3(0.0, -0.05, 0.6), Color(0.33, 0.21, 0.12), 0.45)
	for index: int in 26:
		var x: float = -3.2 + float(index) * 0.26
		_add_box(Vector3(0.24, 3.4, 0.16), Vector3(x, 1.7, 1.5 + (0.05 if index % 2 == 0 else -0.03)), Color(0.07, 0.12, 0.3) if index % 2 == 0 else Color(0.055, 0.095, 0.24))
	for side: float in [-1.0, 1.0]:
		_add_box(Vector3(0.05, 2.5, 0.05), Vector3(side * 1.75 - 0.35, 1.25, 1.05), Color(0.7, 0.55, 0.22), 0.3, 0.7)
		for fold: int in 4:
			_add_box(Vector3(0.12, 1.25, 0.05), Vector3(side * 1.75 - 0.35 + (float(fold) + 0.7) * 0.11 * -side, 1.72 - float(fold) * 0.05, 1.03 + 0.02 * float(fold % 2)),
				[Color(0.12, 0.24, 0.6), Color(0.92, 0.93, 0.95), Color(0.12, 0.24, 0.6), Color(0.83, 0.65, 0.2)][fold] as Color)


func _add_box(size: Vector3, at: Vector3, color: Color, roughness: float = 0.85, metallic: float = 0.0) -> void:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = _material(color, roughness, metallic)
	mesh.position = at
	_stage.add_child(mesh)


static func _material(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

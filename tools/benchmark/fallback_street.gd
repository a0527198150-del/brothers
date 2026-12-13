class_name Stage0FallbackStreet
extends Node3D
## Stand-in for world/test/stage0_street.tscn (owned by the WORLD agent) so the tools scenes run before
## that scene exists: a flat street with box buildings, a sun, sky, fog and rain. Same public API as the
## real street: set_night, set_rain, set_fog, set_shadows, set_occlusion, get_spawn_transform,
## get_camera_path, get_security_camera_transform. Built in code, no assets.

const STREET_LENGTH_M: float = Constants.STAGE0_STREET_LENGTH_M
const STREET_WIDTH_M: float = 14.0
const SIDEWALK_WIDTH_M: float = 4.0
const CROSS_STREET_LENGTH_M: float = 120.0
const BUILDING_COUNT: int = Constants.STAGE0_BUILDING_COUNT
const BUILDING_MIN_HEIGHT_M: float = 8.0
const BUILDING_MAX_HEIGHT_M: float = 26.0
const BUILDING_DEPTH_M: float = 14.0
const BUILDING_GAP_M: float = 3.0
const BUILDING_SEED: int = 4
const CAMERA_PATH_HEIGHT_M: float = 7.0
const CAMERA_PATH_SWAY_M: float = 3.0
const CAMERA_PATH_POINTS: int = 12
const SECURITY_CAMERA_POSITION: Vector3 = Vector3(-11.0, 7.5, 14.0)
const SECURITY_CAMERA_TARGET: Vector3 = Vector3(0.0, 0.0, -6.0)
const SPAWN_Z_M: float = 110.0
const SPAWN_HEIGHT_M: float = 0.8
const SUN_DAY_ENERGY: float = 1.2
const SUN_NIGHT_ENERGY: float = 0.05
const AMBIENT_DAY_ENERGY: float = 0.6
const AMBIENT_NIGHT_ENERGY: float = 0.15
const FOG_DENSITY: float = 0.02
const RAIN_AMOUNT: int = 900
const RAIN_BOX_M: float = Constants.RAIN_BOX_SIZE_M
const RAIN_FOLLOW_INTERVAL_S: float = 0.2
const WINDOW_NIGHT_EMISSION: float = 1.6
const LAMP_SPACING_M: float = 30.0
const LAMP_HEIGHT_M: float = 6.0
const COLOR_ASPHALT: Color = Color(0.17, 0.17, 0.18)
const COLOR_ASPHALT_WET: Color = Color(0.07, 0.07, 0.08)
const COLOR_SIDEWALK: Color = Color(0.55, 0.54, 0.5)
const COLOR_LINE: Color = Color(0.92, 0.86, 0.45)
const COLOR_SKY_DAY: Color = Color(0.46, 0.62, 0.82)
const COLOR_SKY_NIGHT: Color = Color(0.02, 0.03, 0.07)
const BUILDING_COLORS: Array[Color] = [
	Color(0.62, 0.45, 0.36), Color(0.7, 0.66, 0.58), Color(0.47, 0.5, 0.55), Color(0.76, 0.7, 0.55),
	Color(0.55, 0.38, 0.3),
]

var is_night: bool = false
var is_raining: bool = false
var is_foggy: bool = false

var _environment: Environment = null
var _sun: DirectionalLight3D = null
var _road_material: StandardMaterial3D = null
var _window_material: StandardMaterial3D = null
var _rain: CPUParticles3D = null
var _rain_timer: float = 0.0


func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_buildings()
	_build_lamps()
	_build_rain()
	set_night(false)


func _process(delta: float) -> void:
	_rain_timer += delta
	if _rain_timer < RAIN_FOLLOW_INTERVAL_S or not is_raining:
		return
	_rain_timer = 0.0
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		_rain.global_position = camera.global_position


func set_night(enabled: bool) -> void:
	is_night = enabled
	_sun.light_energy = SUN_NIGHT_ENERGY if enabled else SUN_DAY_ENERGY
	_environment.background_color = COLOR_SKY_NIGHT if enabled else COLOR_SKY_DAY
	_environment.ambient_light_color = _environment.background_color.lightened(0.3)
	_environment.ambient_light_energy = AMBIENT_NIGHT_ENERGY if enabled else AMBIENT_DAY_ENERGY
	_window_material.emission_energy_multiplier = WINDOW_NIGHT_EMISSION if enabled else 0.0
	_environment.fog_light_color = _environment.background_color


func set_rain(enabled: bool) -> void:
	is_raining = enabled
	_rain.emitting = enabled
	_rain.visible = enabled
	_road_material.albedo_color = COLOR_ASPHALT_WET if enabled else COLOR_ASPHALT
	_road_material.roughness = 0.15 if enabled else 0.9


func set_fog(enabled: bool) -> void:
	is_foggy = enabled
	_environment.fog_enabled = enabled


func set_shadows(enabled: bool) -> void:
	_sun.shadow_enabled = enabled


func set_occlusion(enabled: bool) -> void:
	get_viewport().use_occlusion_culling = enabled


func get_spawn_transform() -> Transform3D:
	# VehicleBody3D drives along +Z: turn it half around so it faces down the street (toward -Z).
	return Transform3D(Basis(Vector3.UP, PI), Vector3(-STREET_WIDTH_M * 0.25, SPAWN_HEIGHT_M, SPAWN_Z_M))


func get_camera_path() -> Curve3D:
	var curve: Curve3D = Curve3D.new()
	var half: float = STREET_LENGTH_M * 0.5
	for i: int in CAMERA_PATH_POINTS:
		var t: float = float(i) / float(CAMERA_PATH_POINTS - 1)
		var z: float = lerpf(half, -half, t)
		var x: float = sin(t * TAU) * CAMERA_PATH_SWAY_M
		curve.add_point(Vector3(x, CAMERA_PATH_HEIGHT_M + sin(t * PI) * CAMERA_PATH_SWAY_M, z))
	return curve


func get_security_camera_transform() -> Transform3D:
	var t: Transform3D = Transform3D(Basis.IDENTITY, SECURITY_CAMERA_POSITION)
	return t.looking_at(SECURITY_CAMERA_TARGET, Vector3.UP)


func _build_environment() -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.fog_density = FOG_DENSITY
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = _environment
	add_child(world_environment)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = Constants.QUALITY_SHADOW_DISTANCE_M[Constants.QUALITY_DEFAULT]
	add_child(_sun)


func _build_ground() -> void:
	_road_material = _material(COLOR_ASPHALT)
	_add_box(Vector3(STREET_WIDTH_M, 0.2, STREET_LENGTH_M), Vector3(0.0, -0.1, 0.0), _road_material, true)
	_add_box(Vector3(CROSS_STREET_LENGTH_M, 0.2, STREET_WIDTH_M), Vector3(0.0, -0.09, 0.0), _road_material, true)
	var sidewalk: StandardMaterial3D = _material(COLOR_SIDEWALK)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (STREET_WIDTH_M + SIDEWALK_WIDTH_M) * 0.5
		_add_box(Vector3(SIDEWALK_WIDTH_M, 0.3, STREET_LENGTH_M), Vector3(x, 0.0, 0.0), sidewalk, true)
	var line: StandardMaterial3D = _material(COLOR_LINE)
	_add_box(Vector3(0.25, 0.02, STREET_LENGTH_M), Vector3(0.0, 0.01, 0.0), line, false)


func _build_buildings() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = BUILDING_SEED
	_window_material = _material(Color(0.12, 0.13, 0.16))
	_window_material.emission_enabled = true
	_window_material.emission = Color(1.0, 0.82, 0.5)
	var per_side: int = floori(BUILDING_COUNT * 0.5)
	var lot: float = STREET_LENGTH_M / float(per_side)
	for side: float in [-1.0, 1.0]:
		for i: int in per_side:
			var z: float = -STREET_LENGTH_M * 0.5 + lot * (float(i) + 0.5)
			if absf(z) < STREET_WIDTH_M:
				continue
			var height: float = rng.randf_range(BUILDING_MIN_HEIGHT_M, BUILDING_MAX_HEIGHT_M)
			var x: float = side * (STREET_WIDTH_M * 0.5 + SIDEWALK_WIDTH_M + BUILDING_DEPTH_M * 0.5)
			var color: Color = BUILDING_COLORS[rng.randi_range(0, BUILDING_COLORS.size() - 1)]
			var size: Vector3 = Vector3(BUILDING_DEPTH_M, height, lot - BUILDING_GAP_M)
			_add_box(size, Vector3(x, height * 0.5, z), _material(color), true)
			var window_x: float = x - side * (BUILDING_DEPTH_M * 0.5 + 0.02)
			_add_box(Vector3(0.05, height * 0.6, size.z * 0.7), Vector3(window_x, height * 0.55, z), _window_material, false)


func _build_lamps() -> void:
	var lamp: StandardMaterial3D = _material(Color(0.25, 0.27, 0.3))
	var count: int = floori(STREET_LENGTH_M / LAMP_SPACING_M)
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.25, LAMP_HEIGHT_M, 0.25)
	mesh.material = lamp
	multimesh.mesh = mesh
	multimesh.instance_count = count * 2
	var index: int = 0
	for side: float in [-1.0, 1.0]:
		for i: int in count:
			var z: float = -STREET_LENGTH_M * 0.5 + LAMP_SPACING_M * (float(i) + 0.5)
			var origin: Vector3 = Vector3(side * (STREET_WIDTH_M * 0.5 + 0.6), LAMP_HEIGHT_M * 0.5, z)
			multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, origin))
			index += 1
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	add_child(instance)


func _build_rain() -> void:
	_rain = CPUParticles3D.new()
	_rain.amount = RAIN_AMOUNT
	_rain.lifetime = 0.8
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(RAIN_BOX_M * 0.5, 1.0, RAIN_BOX_M * 0.5)
	_rain.direction = Vector3.DOWN
	_rain.spread = 2.0
	_rain.gravity = Vector3(0.0, -30.0, 0.0)
	_rain.initial_velocity_min = 12.0
	_rain.initial_velocity_max = 16.0
	var drop: BoxMesh = BoxMesh.new()
	drop.size = Vector3(0.02, 0.5, 0.02)
	var drop_material: StandardMaterial3D = _material(Color(0.7, 0.75, 0.85, 0.5))
	drop_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = drop_material
	_rain.mesh = drop
	_rain.position = Vector3(0.0, 12.0, 0.0)
	_rain.emitting = false
	_rain.visible = false
	add_child(_rain)


func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _add_box(size: Vector3, center: Vector3, material: Material, with_collision: bool) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = center
	add_child(instance)
	if not with_collision:
		return
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.position = center
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)

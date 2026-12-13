class_name Stage0FallbackCar
extends VehicleBody3D
## Stand-in for vehicles/police_car.tscn (owned by the VEHICLE agent): a drivable black-and-white box
## car with a flashing light bar. Same public API: set_controlled(bool), get_speed_kmh(), signal
## siren_changed(on). Built in code, no assets. Like every VehicleBody3D it drives along its +Z axis.

signal siren_changed(on: bool)

const BODY_SIZE: Vector3 = Vector3(1.9, 0.8, 4.6)
const CABIN_SIZE: Vector3 = Vector3(1.7, 0.6, 2.2)
const LIGHTBAR_SIZE: Vector3 = Vector3(0.5, 0.15, 0.3)
const WHEEL_RADIUS_M: float = 0.38
const WHEEL_WIDTH_M: float = 0.28
const WHEEL_X_M: float = 0.85
const WHEEL_Z_M: float = 1.45
const WHEEL_Y_M: float = -0.2
const CAR_MASS_KG: float = 1400.0
const ENGINE_FORCE_N: float = 3200.0
const BRAKE_FORCE: float = 30.0
const HANDBRAKE_FORCE: float = 60.0
const MAX_STEER_RAD: float = 0.55
const STEER_SPEED: float = 3.0
const REVERSE_SPEED_LIMIT_KMH: float = 2.0
const SUSPENSION_STIFFNESS: float = 40.0
const SUSPENSION_TRAVEL_M: float = 0.25
const MS_TO_KMH: float = 3.6
const SIREN_FLASH_HZ: float = 3.0
const COLOR_BLACK: Color = Color(0.04, 0.04, 0.05)
const COLOR_WHITE: Color = Color(0.92, 0.93, 0.95)
const COLOR_RED: Color = Color(0.9, 0.06, 0.1)
const COLOR_BLUE: Color = Color(0.1, 0.3, 1.0)
const EMISSION_ON: float = 4.0

var controlled: bool = false
var siren_on: bool = false

var _red_material: StandardMaterial3D = null
var _blue_material: StandardMaterial3D = null
var _flash_time: float = 0.0


func _ready() -> void:
	mass = CAR_MASS_KG
	collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	_build_body()
	for x: float in [-WHEEL_X_M, WHEEL_X_M]:
		for z: float in [-WHEEL_Z_M, WHEEL_Z_M]:
			_add_wheel(Vector3(x, WHEEL_Y_M, z), z < 0.0)


func _physics_process(delta: float) -> void:
	if not controlled:
		engine_force = 0.0
		brake = BRAKE_FORCE
		return
	var throttle: float = Input.get_action_strength(&"throttle")
	var reverse: float = Input.get_action_strength(&"brake")
	var forward_speed: float = linear_velocity.dot(global_basis.z)
	engine_force = ENGINE_FORCE_N * throttle
	brake = 0.0
	if reverse > 0.0:
		if forward_speed * MS_TO_KMH > REVERSE_SPEED_LIMIT_KMH:
			brake = BRAKE_FORCE * reverse
		else:
			engine_force = -ENGINE_FORCE_N * 0.5 * reverse
	if Input.is_action_pressed(&"handbrake"):
		brake = HANDBRAKE_FORCE
	var steer_input: float = Input.get_axis(&"steer_right", &"steer_left")
	steering = move_toward(steering, steer_input * MAX_STEER_RAD, STEER_SPEED * delta)


func _process(delta: float) -> void:
	if not siren_on:
		return
	_flash_time += delta
	var red_phase: bool = fmod(_flash_time * SIREN_FLASH_HZ, 1.0) < 0.5
	_red_material.emission_energy_multiplier = EMISSION_ON if red_phase else 0.0
	_blue_material.emission_energy_multiplier = 0.0 if red_phase else EMISSION_ON


func _unhandled_input(event: InputEvent) -> void:
	if controlled and event.is_action_pressed(&"siren_toggle"):
		set_siren(not siren_on)


func set_controlled(value: bool) -> void:
	controlled = value


func get_speed_kmh() -> float:
	return linear_velocity.length() * MS_TO_KMH


func set_siren(on: bool) -> void:
	siren_on = on
	if not on:
		_red_material.emission_energy_multiplier = 0.0
		_blue_material.emission_energy_multiplier = 0.0
	siren_changed.emit(on)


func _build_body() -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = BODY_SIZE
	shape.shape = box
	add_child(shape)
	_add_mesh(BODY_SIZE, Vector3.ZERO, _material(COLOR_BLACK))
	_add_mesh(Vector3(BODY_SIZE.x + 0.02, BODY_SIZE.y * 0.5, BODY_SIZE.z * 0.45), Vector3(0.0, 0.05, 0.0), _material(COLOR_WHITE))
	var cabin_y: float = (BODY_SIZE.y + CABIN_SIZE.y) * 0.5
	_add_mesh(CABIN_SIZE, Vector3(0.0, cabin_y, 0.2), _material(COLOR_WHITE))
	_red_material = _material(COLOR_RED)
	_red_material.emission_enabled = true
	_red_material.emission = COLOR_RED
	_red_material.emission_energy_multiplier = 0.0
	_blue_material = _material(COLOR_BLUE)
	_blue_material.emission_enabled = true
	_blue_material.emission = COLOR_BLUE
	_blue_material.emission_energy_multiplier = 0.0
	var bar_y: float = cabin_y + (CABIN_SIZE.y + LIGHTBAR_SIZE.y) * 0.5
	_add_mesh(LIGHTBAR_SIZE, Vector3(0.3, bar_y, 0.2), _red_material)
	_add_mesh(LIGHTBAR_SIZE, Vector3(-0.3, bar_y, 0.2), _blue_material)


func _add_wheel(offset: Vector3, front: bool) -> void:
	var wheel: VehicleWheel3D = VehicleWheel3D.new()
	wheel.position = offset
	wheel.wheel_radius = WHEEL_RADIUS_M
	wheel.suspension_stiffness = SUSPENSION_STIFFNESS
	wheel.suspension_travel = SUSPENSION_TRAVEL_M
	wheel.wheel_roll_influence = 0.2
	wheel.use_as_steering = front
	wheel.use_as_traction = not front
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = WHEEL_RADIUS_M
	mesh.bottom_radius = WHEEL_RADIUS_M
	mesh.height = WHEEL_WIDTH_M
	mesh.material = _material(Color(0.08, 0.08, 0.08))
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.mesh = mesh
	visual.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	wheel.add_child(visual)
	add_child(wheel)


func _add_mesh(size: Vector3, center: Vector3, material: Material) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = center
	add_child(instance)


func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.4
	return material

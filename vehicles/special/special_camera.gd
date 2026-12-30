class_name SpecialCamera
extends Node3D
## Chase camera of boats, helicopters and drones: follows behind on a spring arm, the mouse / right stick looks
## round (and aims the searchlight and T marks), swings back behind the vehicle after a while when it moves.
## Vertical motion is damped, so waves are felt but don't make anyone sick. Top-level; the owner calls follow().

const RECENTRE_AFTER_S: float = 2.5
const RECENTRE_RATE: float = 1.6
const PITCH_MIN: float = -1.2
const PITCH_MAX: float = 0.6
const MOUSE_SENSITIVITY: float = 0.0025
const PAD_LOOK_RAD_S: float = 2.4
const PROBE_RADIUS_M: float = 0.3
const FAR_M: float = 1600.0
const CLEAR_OF_WATER_M: float = 0.7
## A faint light of the camera's own at night, so that a dark boat or helicopter still has a shape against dark water.
const FILL_ENERGY: float = 1.1
const FILL_RANGE_M: float = 32.0
const FILL_COLOR: Color = Color(0.62, 0.72, 0.95)

var distance: float = 11.0
var height: float = 2.6
var pitch: float = -0.2
var base_fov: float = 70.0
var fast_fov: float = 82.0
var yaw_rate: float = 3.2
var vertical_rate: float = 4.0
var position_rate: float = 14.0
## Recentre behind the vehicle by itself (off for aircraft with free look).
var recentre: bool = true
## Keep the camera above the waves.
var over_water: bool = false
## More of the night light for dark paint.
var fill_strength: float = 1.0
## Roll with the vehicle a little (0 = never).
var roll_share: float = 0.15

var camera: Camera3D = null
var arm: SpringArm3D = null
var fill: OmniLight3D = null
var look_yaw: float = 0.0
var look_pitch: float = 0.0
var active: bool = false
var _yaw: float = 0.0
var _idle_s: float = 0.0
var _started: bool = false
var _shake: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	name = "SpecialCamera"
	arm = SpringArm3D.new()
	arm.name = "Arm"
	arm.collision_mask = Constants.PHYSICS_LAYER_WORLD
	arm.margin = 0.2
	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = PROBE_RADIUS_M
	arm.shape = probe
	add_child(arm)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.far = FAR_M
	camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	arm.add_child(camera)
	fill = OmniLight3D.new()
	fill.name = "Fill"
	fill.shadow_enabled = false
	fill.light_specular = 0.25
	fill.light_color = FILL_COLOR
	fill.omni_range = FILL_RANGE_M
	fill.omni_attenuation = 0.6
	fill.position = Vector3(3.5, 4.5, 0.0)
	fill.visible = false
	camera.add_child(fill)


func _ready() -> void:
	top_level = true


## Takes over the view (true) or gives it back.
func set_active(on: bool) -> void:
	active = on
	if on:
		_started = false
		camera.make_current()
	else:
		camera.current = false
		fill.visible = false


func exclude(body: CollisionObject3D) -> void:
	arm.add_excluded_object(body.get_rid())


func set_view(new_distance: float, new_height: float, new_pitch: float) -> void:
	distance = new_distance
	height = new_height
	pitch = new_pitch


func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _unhandled_input(event: InputEvent) -> void:
	if not active or not (event is InputEventMouseMotion) or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	look(-motion.relative.x * MOUSE_SENSITIVITY, -motion.relative.y * MOUSE_SENSITIVITY)


## Turns the view by hand.
func look(dyaw: float, dpitch: float) -> void:
	look_yaw = wrapf(look_yaw + dyaw, -PI, PI)
	look_pitch = clampf(look_pitch + dpitch, PITCH_MIN - pitch, PITCH_MAX - pitch)
	_idle_s = 0.0


## Follows a vehicle at [param at] with heading [param heading] (yaw of its forward = +Z axis).
func follow(at: Vector3, heading: float, roll: float, speed_ratio: float, look_back: bool, delta: float) -> void:
	if active and InputMap.has_action(&"look_left"):
		var pad: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		if pad.length() > 0.0:
			look(-pad.x * PAD_LOOK_RAD_S * delta, -pad.y * PAD_LOOK_RAD_S * delta)
	_idle_s += delta
	if recentre and _idle_s > RECENTRE_AFTER_S and speed_ratio > 0.08:
		var k: float = 1.0 - exp(-RECENTRE_RATE * delta)
		look_yaw = lerp_angle(look_yaw, 0.0, k)
		look_pitch = lerpf(look_pitch, 0.0, k)
	var behind: float = heading + PI + (PI if look_back else 0.0)
	var pivot: Vector3 = at + Vector3.UP * height
	if not _started:
		_started = true
		_yaw = behind
		global_position = pivot
	_yaw = lerp_angle(_yaw, behind, 1.0 if look_back else 1.0 - exp(-yaw_rate * delta))
	var flat: float = 1.0 - exp(-position_rate * delta)
	var next: Vector3 = global_position.lerp(pivot, flat)
	next.y = lerpf(global_position.y, pivot.y, 1.0 - exp(-vertical_rate * delta))
	global_position = next
	global_rotation = Vector3(0.0, _yaw + look_yaw, 0.0)
	arm.rotation = Vector3(pitch + look_pitch, 0.0, 0.0)
	arm.spring_length = distance
	camera.rotation.z = roll * roll_share
	camera.fov = lerpf(camera.fov, lerpf(base_fov, fast_fov, clampf(speed_ratio, 0.0, 1.0)), 1.0 - exp(-3.0 * delta))
	if over_water:
		var water: float = WaterProbe.get_height(camera.global_position.x, camera.global_position.z) + CLEAR_OF_WATER_M
		if WaterProbe.is_water(camera.global_position.x, camera.global_position.z) and camera.global_position.y < water:
			global_position.y += water - camera.global_position.y
	var night: float = SpecialWeather.night_factor() if active else 0.0
	fill.visible = night > 0.05
	fill.light_energy = FILL_ENERGY * night * fill_strength
	_shake = maxf(0.0, _shake - delta * 1.5)
	camera.h_offset = _rng.randf_range(-1.0, 1.0) * 0.06 * _shake
	camera.v_offset = _rng.randf_range(-1.0, 1.0) * 0.06 * _shake


## Where the middle of the screen points: [origin, direction].
func get_aim() -> Array[Vector3]:
	return [camera.global_position, -camera.global_basis.z]


func get_heading() -> float:
	return _yaw + look_yaw

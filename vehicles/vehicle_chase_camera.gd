class_name VehicleChaseCamera
extends Node3D
## Third-person chase camera for a car (partE §6.5): smooth spring arm behind the car, speed-based FOV,
## light shake when fast, look back. Top-level node; the car calls follow() every frame.

const PITCH_NEAR_DEG: float = 12.0
const PITCH_FAR_DEG: float = 15.0
const DISTANCE_NEAR_M: float = 6.2
const DISTANCE_FAR_M: float = 9.5
const HEIGHT_NEAR_M: float = 1.6
const HEIGHT_FAR_M: float = 2.2
const YAW_FOLLOW: float = 5.0
const POSITION_FOLLOW: float = 14.0
const FOV_FOLLOW: float = 3.0
const ARM_MARGIN_M: float = 0.2
const ARM_PROBE_RADIUS_M: float = 0.25
const SHAKE_AMPLITUDE_M: float = 0.02
const SHAKE_FULL_KMH: float = 70.0
const KICK_AMPLITUDE_M: float = 0.16
const KICK_DECAY: float = 5.0

var spring_arm: SpringArm3D = null
var camera: Camera3D = null
var far: bool = false
## 1 = an ordinary car; long and high vehicles are watched from farther and higher.
var size_factor: float = 1.0
var _kick: float = 0.0
var _yaw: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _initialized: bool = false


func _ready() -> void:
	top_level = true
	spring_arm = SpringArm3D.new()
	spring_arm.name = "SpringArm"
	spring_arm.collision_mask = Constants.PHYSICS_LAYER_WORLD
	spring_arm.margin = ARM_MARGIN_M
	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = ARM_PROBE_RADIUS_M
	spring_arm.shape = probe
	add_child(spring_arm)
	camera = Camera3D.new()
	camera.name = "ChaseCamera"
	camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	camera.far = 900.0
	spring_arm.add_child(camera)
	_apply_distance()


## Excludes [param body] (the car) from the spring-arm probe.
func exclude_body(body: CollisionObject3D) -> void:
	spring_arm.add_excluded_object(body.get_rid())


func set_far(enabled: bool) -> void:
	far = enabled
	_apply_distance()


## Follows [param target] (car forward = +Z). [param fov_deg] from the speed; [param shake] 0..1.
func follow(target: Node3D, delta: float, look_back: bool, fov_deg: float, shake: float) -> void:
	var fwd: Vector3 = target.global_basis.z
	var target_yaw: float = atan2(fwd.x, fwd.z) + PI
	if look_back:
		target_yaw += PI
	var height: float = (HEIGHT_FAR_M if far else HEIGHT_NEAR_M) * lerpf(1.0, size_factor, 0.75)
	var pivot: Vector3 = target.global_position + Vector3.UP * height
	if not _initialized:
		_yaw = target_yaw
		global_position = pivot
		_initialized = true
	var k_yaw: float = 1.0 - exp(-YAW_FOLLOW * delta)
	_yaw = lerp_angle(_yaw, target_yaw, 1.0 if look_back else k_yaw)
	global_position = global_position.lerp(pivot, 1.0 - exp(-POSITION_FOLLOW * delta))
	global_rotation = Vector3(0.0, _yaw, 0.0)
	camera.fov = lerpf(camera.fov, fov_deg, 1.0 - exp(-FOV_FOLLOW * delta))
	_kick = maxf(_kick - KICK_DECAY * delta * maxf(_kick, 0.1), 0.0)
	var amplitude: float = SHAKE_AMPLITUDE_M * shake + KICK_AMPLITUDE_M * _kick
	if amplitude > 0.0:
		camera.h_offset = _rng.randf_range(-1.0, 1.0) * amplitude
		camera.v_offset = _rng.randf_range(-1.0, 1.0) * amplitude
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


## A crash shakes the view for a moment; [param strength] 0..1.
func kick(strength: float) -> void:
	_kick = maxf(_kick, clampf(strength, 0.0, 1.0))


## Jumps to the target without smoothing (after a teleport).
func snap() -> void:
	_initialized = false


func _apply_distance() -> void:
	if spring_arm == null:
		return
	spring_arm.spring_length = (DISTANCE_FAR_M if far else DISTANCE_NEAR_M) * size_factor
	spring_arm.rotation = Vector3(-deg_to_rad(PITCH_FAR_DEG if far else PITCH_NEAR_DEG), 0.0, 0.0)

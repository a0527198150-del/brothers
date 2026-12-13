class_name Stage0ChaseCamera
extends Camera3D
## Simple chase camera for stage 0, used only when the car scene brings no Camera3D of its own.
## Follows [member target] from behind and above with smoothing (a VehicleBody3D faces its +Z axis).

const FOLLOW_DISTANCE_M: float = 8.5
const FOLLOW_HEIGHT_M: float = 3.2
const LOOK_HEIGHT_M: float = 1.2
const FOLLOW_SHARPNESS: float = 6.0
const FIELD_OF_VIEW_DEG: float = 70.0

var target: Node3D = null


func _ready() -> void:
	fov = FIELD_OF_VIEW_DEG
	cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	if target != null:
		global_position = _desired_position()


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var weight: float = 1.0 - exp(-FOLLOW_SHARPNESS * delta)
	global_position = global_position.lerp(_desired_position(), weight)
	look_at(target.global_position + Vector3.UP * LOOK_HEIGHT_M, Vector3.UP)


func _desired_position() -> Vector3:
	var back: Vector3 = -target.global_basis.z
	back.y = 0.0
	if back.length_squared() < 0.001:
		back = Vector3.BACK
	return target.global_position + back.normalized() * FOLLOW_DISTANCE_M + Vector3.UP * FOLLOW_HEIGHT_M

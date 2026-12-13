class_name FreeFlyCamera
extends Camera3D
## Debug camera for the world test scenes: WASD to fly, Q / E down / up, Shift faster,
## hold the right mouse button to look around. Reads physical keys directly (debug only).

const SPEED_MPS: float = 12.0
const FAST_FACTOR: float = 4.0
const MOUSE_SENSITIVITY: float = 0.0025
const PITCH_LIMIT_RAD: float = 1.45

var _yaw: float = 0.0
var _pitch: float = 0.0


func _ready() -> void:
	_yaw = rotation.y
	_pitch = rotation.x


func set_view(from: Vector3, target: Vector3) -> void:
	global_position = from
	look_at(target, Vector3.UP)
	_yaw = rotation.y
	_pitch = rotation.x


func _unhandled_input(event: InputEvent) -> void:
	if not current:
		return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_yaw -= motion.relative.x * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch - motion.relative.y * MOUSE_SENSITIVITY, -PITCH_LIMIT_RAD, PITCH_LIMIT_RAD)
		rotation = Vector3(_pitch, _yaw, 0.0)


func _process(delta: float) -> void:
	if not current:
		return
	var dir: Vector3 = Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		dir -= global_basis.z
	if Input.is_physical_key_pressed(KEY_S):
		dir += global_basis.z
	if Input.is_physical_key_pressed(KEY_A):
		dir -= global_basis.x
	if Input.is_physical_key_pressed(KEY_D):
		dir += global_basis.x
	if Input.is_physical_key_pressed(KEY_E):
		dir += Vector3.UP
	if Input.is_physical_key_pressed(KEY_Q):
		dir -= Vector3.UP
	if dir == Vector3.ZERO:
		return
	var speed: float = SPEED_MPS * (FAST_FACTOR if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	global_position += dir.normalized() * speed * delta

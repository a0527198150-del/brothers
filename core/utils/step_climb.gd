class_name StepClimb
extends RefCounted
## Door sills, kerbs and stairs for walking people: a capsule stops at an edge higher than about 10 cm. Call climb()
## right after move_and_slide(); it lifts the body onto the step in front of it.

const STEP_M: float = 0.36
const FORWARD_M: float = 0.14
const MIN_STEP_M: float = 0.02
const FLOOR_DOT: float = 0.7


## Goes up one step when [param body] ran into it on its way to [param wanted] (horizontal velocity). True = it went up.
static func climb(body: CharacterBody3D, wanted: Vector3) -> bool:
	if not body.is_on_wall() or not body.is_on_floor():
		return false
	var direction: Vector3 = Vector3(wanted.x, 0.0, wanted.z)
	if direction.length_squared() < 0.01 or body.get_wall_normal().dot(direction) > -0.1:
		return false
	direction = direction.normalized()
	var from: Transform3D = body.global_transform
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	var up: Vector3 = Vector3.UP * STEP_M
	if body.test_move(from, up, hit):
		up = hit.get_travel()
	var raised: Transform3D = from.translated(up)
	var forward: Vector3 = direction * FORWARD_M
	if body.test_move(raised, forward):
		return false
	raised = raised.translated(forward)
	if not body.test_move(raised, -up, hit) or hit.get_normal().dot(Vector3.UP) < FLOOR_DOT:
		return false
	var height: float = up.y + hit.get_travel().y
	if height < MIN_STEP_M:
		return false
	body.global_position = raised.origin + hit.get_travel()
	return true

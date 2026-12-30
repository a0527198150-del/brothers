class_name FollowBehaviour
extends StageBehaviour
## CastEntry.follows(lost_m) / in_group_of(leader): walks beside the player (an escort) or behind another cast member.
## The escorted one is lost when he is farther than lost_m for LOST_S seconds: event "escort_lost".
## Example: kid(&"noam", &"station_door").follows(25.0) with b.step(&"walk").escort(&"noam", &"home").

const BACK_M: float = 1.3
const SIDE_M: float = 0.9
const SLACK_M: float = 0.9
const RUN_FROM_M: float = 5.0
const LOST_S: float = 8.0
const REPLAN_S: float = 0.35

var _replan_s: float = 0.0
var _lost_s: float = 0.0
var _side: float = 1.0


func begin() -> void:
	_side = 1.0 if hash(entry.id) % 2 == 0 else -1.0


func tick(delta: float) -> void:
	var person: StagePerson = actor as StagePerson
	if person == null:
		return
	var leader: Node3D = _leader()
	if leader == null:
		person.stop()
		return
	var distance: float = distance_to(leader.global_position)
	if not entry.params.has("leader"):
		_lost_s = _lost_s + delta if distance > float(entry.params.get("lost_m", 30.0)) else 0.0
		if _lost_s >= LOST_S:
			_lost_s = 0.0
			stage.report(&"escort_lost", entry.id)
			return
	_replan_s -= delta
	if _replan_s > 0.0:
		return
	_replan_s = REPLAN_S
	var facing: Vector3 = leader.call(&"get_facing") as Vector3 if leader.has_method(&"get_facing") else -leader.global_basis.z
	var slot: Vector3 = leader.global_position - facing * BACK_M + facing.cross(Vector3.UP) * SIDE_M * _side
	if distance_to(slot) <= SLACK_M:
		person.stop()
		person.face_point(person.global_position + facing)
		return
	person.walk_to(slot, distance > RUN_FROM_M)


func _leader() -> Node3D:
	if entry.params.has("leader"):
		return stage.actor(entry.params["leader"] as StringName)
	return null if stage.world.driving else stage.world.player

class_name ApproachBehaviour
extends StageBehaviour
## CastEntry.walks_up(within_m): he waits at his place; when the player (on foot) is near and his talk step runs, he
## walks up to him, stops in front of him and the talk starts by itself.
## Example: person(&"resident_1", &"corner", &"resident").walks_up(12.0) with b.step(&"tip").talk(&"resident_1").

const STOP_M: float = 1.7
const REPLAN_S: float = 0.5

var _is_coming: bool = false
var _has_talked: bool = false
var _replan_s: float = 0.0


func tick(delta: float) -> void:
	var person: StagePerson = actor as StagePerson
	if person == null or _has_talked or stage.world.driving:
		return
	var wanted: bool = stage.is_talk_target(entry.id)
	var target: Vector3 = player_position()
	var distance: float = distance_to(target)
	if not _is_coming:
		_is_coming = wanted and distance <= float(entry.params.get("within", 14.0))
		return
	if not wanted:
		_is_coming = false
		person.stop()
		return
	if distance <= STOP_M:
		person.stop()
		person.face_point(target)
		_has_talked = true
		stage.begin_talk(entry.id)
		return
	_replan_s -= delta
	if _replan_s <= 0.0:
		_replan_s = REPLAN_S
		person.walk_to(target)

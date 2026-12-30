class_name StageFollowBehaviour
extends StageBehaviour
## CastEntry.follows(lost_m) / in_group_of(leader): walks beside the player (an escort) or behind another cast member.
## The escorted one is lost when he is farther than lost_m for LOST_S seconds: event "escort_lost".
## Example: kid(&"noam", &"station_door").follows(25.0) with b.step(&"walk").escort(&"noam", &"home").

const BACK_M: float = 1.3
const SIDE_M: float = 0.9
const SLACK_M: float = 0.9
const RUN_FROM_M: float = 4.5
const LOST_S: float = 8.0
const REPLAN_S: float = 0.3
## He goes where the leader went when something stands between them.
const CRUMB_M: float = 0.9
const MAX_CRUMBS: int = 90
## So far behind for so long and out of the picture: he comes up from behind.
const CATCH_UP_M: float = 13.0
const CATCH_UP_S: float = 2.5

var _replan_s: float = 0.0
var _lost_s: float = 0.0
var _behind_s: float = 0.0
var _side: float = 1.0
var _crumbs: PackedVector3Array = PackedVector3Array()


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
	_drop_crumb(leader.global_position)
	var distance: float = distance_to(leader.global_position)
	if not entry.params.has("leader"):
		_lost_s = _lost_s + delta if distance > float(entry.params.get("lost_m", 30.0)) else 0.0
		if _lost_s >= LOST_S:
			_lost_s = 0.0
			stage.report(&"escort_lost", entry.id)
			return
	_behind_s = _behind_s + delta if distance > CATCH_UP_M else 0.0
	if _behind_s >= CATCH_UP_S and not bool(entry.params.get("no_help", false)):
		_behind_s = 0.0
		if _come_up(person, leader):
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
	if distance > 2.0 and not stage.has_line_of_sight(person.global_position + Vector3.UP * 0.7, leader.global_position + Vector3.UP * 0.7):
		slot = _next_crumb(person.global_position)
	elif distance < 3.0 and not stage.has_line_of_sight(leader.global_position + Vector3.UP * 0.7, slot + Vector3.UP * 0.7):
		slot = leader.global_position
	person.walk_to(slot, distance > RUN_FROM_M)


func _drop_crumb(at: Vector3) -> void:
	if not _crumbs.is_empty() and _crumbs[-1].distance_to(at) < CRUMB_M:
		return
	if not _crumbs.is_empty() and _crumbs[-1].distance_to(at) > CATCH_UP_M:
		# A cut or a shortcut: the old trail leads nowhere.
		_crumbs.clear()
	_crumbs.append(at)
	if _crumbs.size() > MAX_CRUMBS:
		_crumbs.remove_at(0)


## The point of the leader's trail to go to next.
func _next_crumb(from: Vector3) -> Vector3:
	var nearest: int = 0
	var best: float = INF
	for i: int in _crumbs.size():
		var away: float = _crumbs[i].distance_to(from)
		if away <= best:
			best = away
			nearest = i
	return _crumbs[mini(nearest + (2 if best < 1.2 else 0), _crumbs.size() - 1)]


## Out of the picture he comes up from behind on the leader's trail. False when somebody would see it.
func _come_up(person: StagePerson, leader: Node3D) -> bool:
	if person.is_seen():
		return false
	var spot: Vector3 = leader.global_position
	for i: int in range(_crumbs.size() - 1, -1, -1):
		spot = _crumbs[i]
		if spot.distance_to(leader.global_position) > 5.0:
			break
	person.place_at(Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.1))
	return true


func _leader() -> Node3D:
	if entry.params.has("leader"):
		return stage.actor(entry.params["leader"] as StringName)
	return null if stage.world.driving else stage.world.player

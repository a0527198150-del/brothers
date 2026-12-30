class_name TailBehaviour
extends StageBehaviour
## CastEntry.tailed(route, stops, speed): the target of a tail step (partE 5.8). He walks (or drives, for a vehicle) the
## route, stops at places in stops and looks back. The suspicion meter (0-1, on the HUD) rises when the player is too
## near in his view or right behind him, falls when something hides the player, at a good distance, or when he stands
## still and looks elsewhere ("looks at a shop window"). The first time it fills he gets nervous and waits (a second
## chance); the second time: event "tail_noticed". Too far for LOST_S seconds: "tail_lost". End of the route:
## "tail_arrived". Example: person(&"courier", &"cafe", &"snake_man").tailed([&"corner", &"kiosk", &"cellar"], [&"kiosk"])
## with b.step(&"follow").tail(&"courier").

const FOOT_NEAR_M: float = 9.0
const FOOT_GOOD_M: float = 16.0
const FOOT_LOST_M: float = 48.0
const CAR_NEAR_M: float = 30.0
const CAR_GOOD_M: float = 50.0
const CAR_LOST_M: float = 200.0
const LOST_S: float = 20.0
const RISE_PER_S: float = 0.34
const FALL_PER_S: float = 0.16
const STILL_FALL_PER_S: float = 0.3
const NERVOUS_S: float = 6.0
const STOP_LOOK_S: float = 4.0
const NOTICE_CONE_DOT: float = 0.1

## 0-1, drawn by StageHud.
var suspicion: float = 0.0
## Seconds left of "too far" (LOST_S .. 0), drawn by StageHud.
var lost_left_s: float = LOST_S
## How often it filled.
var times_noticed: int = 0

var _route: Array[StringName] = []
var _index: int = 0
var _wait_s: float = 0.0
var _is_car: bool = false


func begin() -> void:
	_route.assign(entry.params.get("route", []) as Array)
	_is_car = entry.kind == CastEntry.VEHICLE or entry.kind == CastEntry.BOAT
	stage.set_meter(entry.id, self)


func end() -> void:
	stage.clear_meter(self)


func tick(delta: float) -> void:
	if stage.current_step_target() != entry.id:
		_stand()
		return
	_update_meter(delta)
	if is_done:
		return
	_update_walk(delta)


func _update_meter(delta: float) -> void:
	var near_m: float = CAR_NEAR_M if _is_car else FOOT_NEAR_M
	var good_m: float = CAR_GOOD_M if _is_car else FOOT_GOOD_M
	var target: Vector3 = player_position()
	var distance: float = distance_to(target)
	var hidden: bool = not stage.has_line_of_sight(actor.global_position + Vector3.UP * 1.5, target + Vector3.UP * 1.2)
	var to_player: Vector3 = (target - actor.global_position)
	to_player.y = 0.0
	var in_view: bool = to_player.normalized().dot(_facing()) > NOTICE_CONE_DOT
	var still: bool = stage.player_speed() < 0.4
	if distance < near_m and not hidden:
		var factor: float = 1.0 - distance / near_m
		suspicion += delta * RISE_PER_S * (0.5 + factor) * (1.6 if in_view else 1.0) * (0.35 if still and not in_view else 1.0)
	elif in_view and distance < good_m and not hidden and not still:
		suspicion += delta * RISE_PER_S * 0.6
	else:
		suspicion -= delta * (STILL_FALL_PER_S if still else FALL_PER_S)
	suspicion = clampf(suspicion, 0.0, 1.0)
	if suspicion >= 1.0:
		times_noticed += 1
		if times_noticed >= 2:
			is_done = true
			stage.report(&"tail_noticed", entry.id)
			return
		# The second chance: he stops and looks round.
		suspicion = 0.45
		_wait_s = NERVOUS_S
		stage.toast("STAGE_TAIL_NERVOUS")
		stage.report(&"tail_nervous", entry.id)
	var too_far: bool = distance > (CAR_LOST_M if _is_car else FOOT_LOST_M)
	lost_left_s = maxf(0.0, lost_left_s - delta) if too_far else LOST_S
	if lost_left_s <= 0.0:
		is_done = true
		stage.report(&"tail_lost", entry.id)


func _update_walk(delta: float) -> void:
	if _wait_s > 0.0:
		_wait_s -= delta
		_stand()
		var person: StagePerson = actor as StagePerson
		if person != null:
			# He looks over his shoulder, then on.
			var back: float = 1.0 if fmod(_wait_s, 2.4) > 1.2 else -1.0
			person.face_point(person.global_position + person.get_facing().rotated(Vector3.UP, back * PI * 0.6 * delta * 2.0) * 4.0)
		return
	if _index >= _route.size():
		is_done = true
		stage.report(&"tail_arrived", entry.id)
		return
	var goal: Vector3 = stage.place_position(_route[_index])
	if distance_to(goal) <= (6.0 if _is_car else 1.2):
		stage.report(&"tail_point", StringName("%s:%s" % [entry.id, _route[_index]]))
		if (entry.params.get("stops", []) as Array).has(_route[_index]):
			_wait_s = STOP_LOOK_S
		_index += 1
		return
	if _is_car:
		stage.vehicles.drive_towards(entry.id, goal, float(entry.params.get("kmh", 34.0)))
		return
	var walker: StagePerson = actor as StagePerson
	if walker != null and not walker.is_walking():
		walker.walk_to(goal, false, float(entry.params.get("speed", 1.5)))


func _stand() -> void:
	var person: StagePerson = actor as StagePerson
	if person != null and person.is_walking():
		person.stop()
	elif _is_car:
		stage.vehicles.stop(entry.id)


func _facing() -> Vector3:
	if actor.has_method(&"get_facing"):
		return actor.call(&"get_facing") as Vector3
	return actor.global_basis.z if _is_car else -actor.global_basis.z

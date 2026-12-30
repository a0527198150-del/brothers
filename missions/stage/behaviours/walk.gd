class_name WalkBehaviour
extends StageBehaviour
## CastEntry.walks(route, loop, pause_s, run): walks the places in order, waits at each, reports "walk_done" at the end.
## A route place "^name" is a climb / jump: he moves there in an arc (over a fence, up a ladder).
## Example: person(&"courier", &"door", &"driver").walks([&"corner", &"kiosk"], true, 4.0).

const CLIMB_S: float = 0.9
const CLIMB_ARC_M: float = 0.6

## At the end of the way he leaves the stage (MissionStage.leave).
var is_leaving: bool = false

var _points: Array[Vector3] = []
var _is_climb: Array[bool] = []
var _index: int = 0
var _pause_s: float = 0.0
var _climb_s: float = -1.0
var _climb_from: Vector3 = Vector3.ZERO


func begin() -> void:
	set_route(entry.params.get("route", []) as Array)


## Starts a (new) route from its first place.
func set_route(route: Array) -> void:
	_points.clear()
	_is_climb.clear()
	for item: Variant in route:
		var place: String = str(item)
		_is_climb.append(place.begins_with("^"))
		_points.append(stage.place_position(StringName(place.trim_prefix("^"))))
	_index = 0
	_climb_s = -1.0
	is_done = _points.is_empty()


func tick(delta: float) -> void:
	if _pause_s > 0.0:
		_pause_s -= delta
		return
	if _climb_s >= 0.0:
		_tick_climb(delta)
		return
	var person: StagePerson = actor as StagePerson
	if person == null:
		is_done = true
		return
	if _is_climb[_index]:
		_climb_s = 0.0
		_climb_from = actor.global_position
		person.stop()
		return
	if person.is_walking():
		return
	if distance_to(_points[_index]) <= StagePerson.ARRIVE_M + 0.35:
		_arrive()
		return
	person.walk_to(_points[_index], bool(entry.params.get("run", false)), float(entry.params.get("speed", 0.0)))


func _tick_climb(delta: float) -> void:
	_climb_s += delta
	var t: float = clampf(_climb_s / CLIMB_S, 0.0, 1.0)
	actor.global_position = _climb_from.lerp(_points[_index], t) + Vector3.UP * sin(t * PI) * CLIMB_ARC_M
	if t >= 1.0:
		_climb_s = -1.0
		_arrive()


func _arrive() -> void:
	stage.report(&"walk_point", StringName("%s:%d" % [entry.id, _index]))
	_index += 1
	_pause_s = float(entry.params.get("pause", 0.0))
	if _index < _points.size():
		return
	if bool(entry.params.get("loop", false)):
		_index = 0
		return
	is_done = true
	stage.report(&"walk_done", entry.id)
	if is_leaving:
		stage.retire(entry.id)

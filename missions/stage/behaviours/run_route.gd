class_name RunRouteBehaviour
extends StageBehaviour
## The scripted escape route of a suspect (CastEntry.runs / runs_now with a route): once he runs he goes from place to
## place (alleys, stairs, roofs). A place "^name" is a jump or a climb: he moves there in an arc and nobody can tackle
## him in the air. At the end he runs on by himself, or, with gets_away(), he is gone (event "escaped").
## Example: suspect(&"thief", &"door").runs([&"corner", &"^over_fence", &"court"]).speed(5.0)

const REACH_M: float = 1.8
const CLIMB_S: float = 0.85
const CLIMB_ARC_M: float = 0.7

var _places: Array[StringName] = []
var _points: Array[Vector3] = []
var _is_climb: Array[bool] = []
var _index: int = 0
var _climb_s: float = -1.0
var _climb_from: Vector3 = Vector3.ZERO


func begin() -> void:
	set_route(entry.params.get("route", []) as Array)
	if bool(entry.params.get("start_running", false)):
		start_running()


## Another way out, from its first place.
func set_route(route: Array) -> void:
	_places.clear()
	_points.clear()
	_is_climb.clear()
	_index = 0
	_climb_s = -1.0
	for item: Variant in route:
		var place: String = str(item)
		_is_climb.append(place.begins_with("^"))
		_places.append(StringName(place.trim_prefix("^")))
		_points.append(stage.place_position(_places[-1]))
	var suspect: Suspect = actor as Suspect
	if suspect != null and not _points.is_empty():
		suspect.flee_point_provider = _next_point
		suspect.knows_his_way = true


## He runs now (also when nobody shouted).
func start_running() -> void:
	var suspect: Suspect = actor as Suspect
	if suspect == null or not suspect.is_at_large():
		return
	stage.combat.set_mode(suspect, Suspect.Mode.FLEE_FOOT)


func end() -> void:
	var suspect: Suspect = actor as Suspect
	if suspect != null and is_instance_valid(suspect):
		suspect.flee_point_provider = Callable()
		suspect.knows_his_way = false


func tick(delta: float) -> void:
	var suspect: Suspect = actor as Suspect
	if suspect == null or suspect.mode != Suspect.Mode.FLEE_FOOT:
		return
	if _climb_s >= 0.0:
		_climb_s += delta
		var t: float = clampf(_climb_s / CLIMB_S, 0.0, 1.0)
		suspect.global_position = _climb_from.lerp(_points[_index], t) + Vector3.UP * sin(t * PI) * CLIMB_ARC_M
		suspect.velocity = Vector3.ZERO
		if t >= 1.0:
			_climb_s = -1.0
			suspect.set_physics_process(true)
			_advance(suspect)
		return
	if _index >= _points.size():
		return
	if _is_climb[_index]:
		_climb_s = 0.0
		_climb_from = suspect.global_position
		suspect.face(_points[_index] - suspect.global_position)
		suspect.set_physics_process(false)
		return
	if distance_to(_points[_index]) <= REACH_M:
		_advance(suspect)


func _advance(suspect: Suspect) -> void:
	suspect.knows_his_way = _index + 1 < _points.size()
	stage.report(&"route_point", StringName("%s:%s" % [entry.id, _places[_index]]))
	_index += 1
	suspect.steering.clear()
	if _index >= _points.size() and bool(entry.params.get("escape_at_end", false)):
		is_done = true
		suspect.escape_now()


func _next_point(from: Vector3, threat: Vector3) -> Vector3:
	if _index < _points.size():
		return _points[_index]
	# After the route: straight away from the police.
	var away: Vector3 = from - threat
	away.y = 0.0
	var direction: Vector3 = away.normalized() if away.length() > 0.1 else (actor as Suspect).get_facing()
	return stage.open_point(from, direction)

class_name CameraWatcher
extends RefCounted
## The officer who sits in the camera room instead of being on patrol (partD). He notices things before they become a
## crime and asks to send a unit (Y / N): yes - most times nothing happens and the street remembers it, no - it may
## become a real call a little later. A man who is good at investigation notices more.

signal watcher_changed
## Something he saw ended: &"prevented", &"nothing", &"happened".
signal case_closed(camera_id: StringName, result: StringName)

const UNIT: StringName = &"camera_watcher"
const FORCE_PATH: String = "res://core/officers/officer_force.gd"
const SKILL: StringName = &"investigation"
const DEFAULT_SKILL: int = 5
const BASE_CHANCE: float = 0.16
const CHANCE_PER_SKILL: float = 0.025
const NIGHT_FACTOR: float = 1.4
const ANSWER_S: float = 20.0
const TRIP_H: float = 0.25
const SUCCESS: float = 0.7
const HAPPENS: float = 0.5
const CRIME_DROP: float = -0.5
const XP: int = 25
const SIGHTS: int = 6
## What may come out of each sight when nobody goes there (text keys of a camera call).
const WHAT_KEYS: Array[String] = ["CAM_WHAT_CAR_BREAK_IN", "CAM_WHAT_SHOP_THEFT", "CAM_WHAT_FIGHT"]

## Id of the officer in the chair, 0 = nobody.
var officer_id: int = 0
var officer_name: String = ""
var skill: int = DEFAULT_SKILL
## {"camera_id", "sight", "done_h", "sent"}.
var case: Dictionary = {}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func set_seed(value: int) -> void:
	_rng.seed = value


## Men who may sit there: {"id", "name", "skill"}.
static func get_candidates() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if ResourceLoader.exists(FORCE_PATH):
		var force: Object = (load(FORCE_PATH) as GDScript).call(&"shared")
		for officer: Object in force.get(&"officers"):
			if bool(officer.call(&"is_available")):
				result.append({"id": int(officer.get(&"id")), "name": str(officer.call(&"get_full_name")), "skill": int(officer.call(&"get_skill", SKILL))})
		return result
	var roster: OfficerRoster = OfficerRoster.load_from_game_state()
	for entry: Dictionary in roster.officers:
		if OfficerRoster.get_status(entry, TimeWeather.day) == OfficerRoster.STATUS_ON_DUTY:
			var keys: Array[String] = OfficerRoster.get_name_keys(entry)
			result.append({"id": StationData.i(entry["id"]), "name": "%s %s" % [StationData.text(keys[0]), StationData.text(keys[1])], "skill": StationData.i(entry["id"]) % 5 + 3})
	return result


func assign(id: int) -> bool:
	for man: Dictionary in get_candidates():
		if man["id"] == id:
			officer_id = id
			officer_name = man["name"]
			skill = man["skill"]
			_leave_patrol(id)
			watcher_changed.emit()
			return true
	return false


## He goes back to the street.
func release() -> void:
	officer_id = 0
	officer_name = ""
	case = {}
	watcher_changed.emit()


func _leave_patrol(id: int) -> void:
	if not ResourceLoader.exists(FORCE_PATH):
		return
	var force: Object = (load(FORCE_PATH) as GDScript).call(&"shared")
	var officer: Object = force.call(&"get_officer", id)
	if officer != null and force.has_method(&"remove_from_unit"):
		force.call(&"remove_from_unit", officer)


func is_on_duty() -> bool:
	return officer_id != 0 and CameraSystem.has_camera_room()


## Chance that he notices something in this game hour.
func get_chance(night: bool) -> float:
	return (BASE_CHANCE + CHANCE_PER_SKILL * float(skill)) * (NIGHT_FACTOR if night else 1.0)


## Once per game hour.
func on_hour() -> void:
	if not is_on_duty() or not case.is_empty() or _rng.randf() >= get_chance(TimeWeather.is_night):
		return
	var camera_id: StringName = _pick_camera()
	if camera_id != &"":
		notice(camera_id, _rng.randi_range(1, SIGHTS))


## Only where there is crime, more often where there is a lot of it.
func _pick_camera() -> StringName:
	var total: float = 0.0
	var pool: Array[StringName] = []
	for camera_id: StringName in CameraSystem.installed:
		if CameraSystem.is_working(camera_id) and CrimeSystem.get_crime(CameraSystem.get_point(camera_id).district) > 0.0:
			pool.append(camera_id)
			total += CrimeSystem.get_crime(CameraSystem.get_point(camera_id).district)
	var pick: float = _rng.randf() * total
	for camera_id: StringName in pool:
		pick -= CrimeSystem.get_crime(CameraSystem.get_point(camera_id).district)
		if pick <= 0.0:
			return camera_id
	return pool[-1] if not pool.is_empty() else &""


## He saw something in [param camera_id] and asks.
func notice(camera_id: StringName, sight: int) -> int:
	case = {"camera_id": String(camera_id), "sight": sight, "done_h": 0.0, "sent": false}
	CameraSystem.recorder.add_mark(camera_id, StationData.now_hours(), "CAM_SIGHT_%d" % sight)
	CameraSystem.camera_alert.emit(camera_id, &"watcher")
	return RadioSystem.open_request(UNIT, "CAM_WATCHER_ASK", {"name": officer_name, "camera": CameraSystem.get_screen_name(camera_id), "what": StationData.text("CAM_SIGHT_%d" % sight)},
		ANSWER_S, _on_answer)


func _on_answer(_request_id: int, result: StringName) -> void:
	if case.is_empty():
		return
	case["sent"] = result == RadioSystem.RESULT_ACCEPTED
	case["done_h"] = StationData.now_hours() + TRIP_H


func tick(now_h: float) -> void:
	if case.is_empty() or StationData.f(case["done_h"]) <= 0.0 or now_h < StationData.f(case["done_h"]):
		return
	var camera_id: StringName = StringName(str(case["camera_id"]))
	var sent: bool = StationData.b(case["sent"])
	case = {}
	var point: CameraPoint = CameraSystem.get_point(camera_id)
	if point == null:
		return
	var result: StringName = &"nothing"
	if sent:
		if _rng.randf() < SUCCESS:
			result = &"prevented"
			CrimeSystem.change_crime(point.district, CRIME_DROP)
			RankSystem.add_xp(&"camera_watcher", XP)
			RadioSystem.say(&"dispatch", "CAM_WATCHER_PREVENTED", RadioSystem.PRIORITY_NORMAL, {"camera": CameraSystem.get_screen_name(camera_id)})
		else:
			RadioSystem.say(&"dispatch", "CAM_WATCHER_NOTHING", RadioSystem.PRIORITY_NORMAL, {"camera": CameraSystem.get_screen_name(camera_id)})
	elif _rng.randf() < HAPPENS:
		result = &"happened"
		CameraSystem.create_camera_call(camera_id, {"id": StringName("watcher_%d" % roundi(now_h * 100.0)), "district": point.district, "what_key": WHAT_KEYS[_rng.randi_range(0, WHAT_KEYS.size() - 1)]})
	case_closed.emit(camera_id, result)


func get_state() -> Dictionary:
	return {"officer_id": officer_id, "name": officer_name, "skill": skill, "case": case.duplicate()}


func apply_state(state: Dictionary) -> void:
	officer_id = StationData.i(state.get("officer_id", 0))
	officer_name = str(state.get("name", ""))
	skill = StationData.i(state.get("skill", DEFAULT_SKILL))
	case = StationData.dict(state.get("case", {})).duplicate()
	# A question that was open when the game was saved is asked again by nobody: it closes quietly.
	if not case.is_empty() and StationData.f(case.get("done_h", 0.0)) <= 0.0:
		case = {}

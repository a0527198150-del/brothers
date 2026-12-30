class_name SpyNetwork
extends RefCounted
## The boys who help (partB §3): they only look, listen and draw, by day, from safe places. Every task goes through
## the youth club, a boy who was seen too often rests, and in the morning a short report waits in the tablet.
## No boy is ever sent anywhere dangerous: tasks are refused at night, in rain outdoors and while he rests.

signal task_started(spy_id: StringName, task_id: StringName)
signal task_done(spy_id: StringName, task_id: StringName, success: bool)
signal cover_changed(spy_id: StringName, value: float)
signal trust_level_up(spy_id: StringName, level: int)
signal report_ready(lines: Array)

const DATA_PATH: String = "res://data/cases/spies.json"
const MAX_LEVEL: int = 5
const TASKS_PER_LEVEL: int = 3
const RESTED_COVER: float = 40.0
const BLOCK_NOT_RECRUITED: StringName = &"not_recruited"
const BLOCK_BUSY: StringName = &"busy"
const BLOCK_NIGHT: StringName = &"night"
const BLOCK_RESTING: StringName = &"resting"
const BLOCK_DONE_TODAY: StringName = &"done_today"
const BLOCK_ONCE: StringName = &"once"
const BLOCK_DISTRICT: StringName = &"district"
const BLOCK_WEATHER: StringName = &"weather"

## spy id (String) -> {"level" 1-5, "points", "cover" 0-100, "resting", "today", "task": {}, "mapped": Array[int]}.
var boys: Dictionary = {}
var club_points: int = 0
## Yesterday's lines, newest report first: {"day", "lines": Array}.
var reports: Array[Dictionary] = []
## Tonight's true rumour: {"district", "hour", "true", "day"}.
var rumour: Dictionary = {}
## Vans and cars the boys photographed: they are on the map until the hour given: {"plate", "until_h", "x", "z"}.
var marked_cars: Array[Dictionary] = []
var last_report_day: int = 0

var _data: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	_data = StationData.read(DATA_PATH)
	_rng.randomize()


func set_seed(value: int) -> void:
	_rng.seed = value


func get_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for row: Variant in StationData.list(_data["spies"]):
		ids.append(StringName(str((row as Dictionary)["id"])))
	return ids


func get_info(spy_id: StringName) -> Dictionary:
	for row: Variant in StationData.list(_data["spies"]):
		if str((row as Dictionary)["id"]) == String(spy_id):
			return row
	return {}


func get_tasks() -> Array:
	return _data["tasks"]


func get_task(task_id: StringName) -> Dictionary:
	for row: Variant in get_tasks():
		if str((row as Dictionary)["id"]) == String(task_id):
			return row
	return {}


func is_recruited(spy_id: StringName) -> bool:
	return boys.has(String(spy_id))


func get_boy(spy_id: StringName) -> Dictionary:
	return StationData.dict(boys.get(String(spy_id), {}))


## A boy joins, with his father's and the coach's consent (the mission showed it).
func recruit(spy_id: StringName) -> bool:
	if is_recruited(spy_id) or get_info(spy_id).is_empty():
		return false
	boys[String(spy_id)] = {"level": 1, "points": 0, "cover": 0.0, "resting": false, "today": 0, "task": {}, "mapped": [] as Array[int]}
	return true


## Recruits the boys whose missions are done.
func check_missions() -> void:
	for spy_id: StringName in get_ids():
		if not is_recruited(spy_id) and MissionManager.is_completed(StringName(str(get_info(spy_id)["mission"]))):
			recruit(spy_id)


## Tasks a boy may take in one day.
func get_daily_limit(spy_id: StringName) -> int:
	var per_level: Array = _data["tasks_per_day"]
	return StationData.i(per_level[clampi(StationData.i(get_boy(spy_id).get("level", 1)) - 1, 0, per_level.size() - 1)]) + 1


## Hours when the boys are outside: 08:00-19:00.
func is_work_time() -> bool:
	return TimeWeather.hour >= StationData.f(_data["work_from"]) and TimeWeather.hour < StationData.f(_data["work_to"])


## Why a task cannot be given now (&"" = it can).
func get_task_block(spy_id: StringName, task_id: StringName, district: int) -> StringName:
	if not is_recruited(spy_id):
		return BLOCK_NOT_RECRUITED
	var boy: Dictionary = get_boy(spy_id)
	var task: Dictionary = get_task(task_id)
	if not StationData.dict(boy["task"]).is_empty():
		return BLOCK_BUSY
	if StationData.b(boy["resting"]):
		return BLOCK_RESTING
	if not is_work_time():
		return BLOCK_NIGHT
	if StationData.i(boy["today"]) >= get_daily_limit(spy_id):
		return BLOCK_DONE_TODAY
	if StationData.b(task.get("once", false)) and StationData.list(boy["mapped"]).has(district):
		return BLOCK_ONCE
	if TimeWeather.rain_enabled and task_id in [&"find_place", &"map"]:
		return BLOCK_WEATHER
	if district != StationData.i(get_info(spy_id)["district"]) and StationData.i(boy["level"]) < 3:
		return BLOCK_DISTRICT
	return &""


## Sends a boy to look at [param district]. False when it is blocked.
func start_task(spy_id: StringName, task_id: StringName, district: int) -> bool:
	if get_task_block(spy_id, task_id, district) != &"":
		return false
	var task: Dictionary = get_task(task_id)
	var hours: Array = task["hours"]
	var duration: float = _rng.randf_range(StationData.f(hours[0]), StationData.f(hours[1]))
	if spy_id == &"barak":
		duration *= 0.5
	var ready: float = minf(StationData.now_hours() + duration, StationData.hours_at(TimeWeather.day, StationData.f(_data["work_to"])))
	var boy: Dictionary = get_boy(spy_id)
	boy["task"] = {"id": String(task_id), "district": district, "ready_h": ready}
	boy["today"] = StationData.i(boy["today"]) + 1
	task_started.emit(spy_id, task_id)
	return true


## Chance that a task brings something.
func get_success_chance(spy_id: StringName, task_id: StringName) -> float:
	var chances: Array = _data["success_chance"]
	var chance: float = StationData.f(chances[clampi(StationData.i(get_boy(spy_id).get("level", 1)) - 1, 0, chances.size() - 1)])
	if str(get_info(spy_id).get("best_task", "")) == String(task_id):
		chance += 0.15
	if TimeWeather.fog_enabled and spy_id != &"dudi":
		chance -= 0.15
	return clampf(chance, 0.1, 1.0)


## Finishes the tasks that are due.
func tick(now_h: float) -> void:
	for id: Variant in boys:
		var boy: Dictionary = boys[id]
		var task: Dictionary = StationData.dict(boy["task"])
		if not task.is_empty() and now_h >= StationData.f(task["ready_h"]):
			boy["task"] = {}
			_finish_task(StringName(str(id)), task)
	for car: Dictionary in marked_cars.duplicate():
		if now_h >= StationData.f(car["until_h"]):
			marked_cars.erase(car)


func _finish_task(spy_id: StringName, task: Dictionary) -> void:
	var task_id: StringName = StringName(str(task["id"]))
	var district: int = StationData.i(task["district"])
	var success: bool = _rng.randf() < get_success_chance(spy_id, task_id)
	var boy: Dictionary = get_boy(spy_id)
	boy["cover"] = minf(StationData.f(boy["cover"]) + StationData.f(get_task(task_id)["cover"]), StationData.f(_data["cover_max"]))
	if StationData.f(boy["cover"]) >= StationData.f(_data["cover_warning"]):
		boy["resting"] = true
	cover_changed.emit(spy_id, StationData.f(boy["cover"]))
	if success:
		club_points += StationData.i(_data["points_per_task"])
		boy["points"] = StationData.i(boy["points"]) + 1
		if task_id == &"map" and not StationData.list(boy["mapped"]).has(district):
			(boy["mapped"] as Array).append(district)
		if StationData.i(boy["points"]) >= TASKS_PER_LEVEL * StationData.i(boy["level"]) and StationData.i(boy["level"]) < MAX_LEVEL:
			boy["level"] = StationData.i(boy["level"]) + 1
			boy["points"] = 0
			trust_level_up.emit(spy_id, StationData.i(boy["level"]))
	task_done.emit(spy_id, task_id, success)


## Districts whose shortcuts somebody drew.
func get_mapped_districts() -> Array[int]:
	var result: Array[int] = []
	for id: Variant in boys:
		for d: Variant in StationData.list((boys[id] as Dictionary)["mapped"]):
			if not result.has(StationData.i(d)):
				result.append(StationData.i(d))
	return result


## Midnight: cover fades, resting boys come back, a new day starts.
func new_day() -> void:
	for id: Variant in boys:
		var boy: Dictionary = boys[id]
		boy["today"] = 0
		boy["cover"] = maxf(StationData.f(boy["cover"]) - StationData.f(_data["cover_rest_per_day"]), 0.0)
		if StationData.b(boy["resting"]) and StationData.f(boy["cover"]) <= RESTED_COVER:
			boy["resting"] = false


## Points a club upgrade asks for (0 = no points needed).
func get_club_points_needed(item_id: StringName) -> int:
	return StationData.i(StationData.dict(_data["club_points"]).get(String(item_id), 0))


## Hours (today) when the freight train passes, from Yoni.
func get_train_minutes(day: int) -> Array[int]:
	var result: Array[int] = []
	for base: Variant in StationData.list(_data["train_base_minutes"]):
		result.append(StationData.i(base) + (hash("train_%d_%d" % [day, StationData.i(base)]) % 41) - 20)
	return result


## Builds the morning report (partB: 1-3 lines, by who is recruited and by yesterday's weather). Returns the lines:
## {"key", "args", "kind", "spy", "district", "spot", "plate"}.
func make_report(day: int) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if day == last_report_day or boys.is_empty():
		return lines
	last_report_day = day
	var weather: String = "rain" if TimeWeather.rain_enabled else "fog" if TimeWeather.fog_enabled else "clear"
	var options: Array[Dictionary] = []
	for row: Variant in StationData.list(_data["reports"]):
		var report: Dictionary = row
		if str(report["id"]) == "quiet" or not (str(report["weather"]) in ["any", weather]):
			continue
		for spy: Variant in StationData.list(report["spies"]):
			if is_recruited(StringName(str(spy))) and not StationData.b(get_boy(StringName(str(spy)))["resting"]):
				options.append({"report": report, "spy": StringName(str(spy))})
	var count: int = clampi(ceili(float(boys.size()) / 2.0), 1, 3)
	var used_spies: Array[StringName] = []
	while lines.size() < count and not options.is_empty():
		var pick: Dictionary = options.pop_at(_rng.randi_range(0, options.size() - 1))
		var spy_id: StringName = pick["spy"]
		if used_spies.has(spy_id):
			continue
		var line: Dictionary = _write_line(pick["report"], spy_id, day)
		if line.is_empty():
			continue
		used_spies.append(spy_id)
		lines.append(line)
	if lines.is_empty():
		var quiet: StringName = StringName(str(boys.keys()[0]))
		lines.append({"key": "SPY_REPORT_QUIET", "args": {"spy_key": str(get_info(quiet)["name_key"])}, "kind": "none", "spy": String(quiet), "district": 0, "spot": "", "plate": ""})
	reports.push_front({"day": day, "lines": lines})
	if reports.size() > 7:
		reports.resize(7)
	report_ready.emit(lines)
	return lines


func _write_line(report: Dictionary, spy_id: StringName, day: int) -> Dictionary:
	var info: Dictionary = get_info(spy_id)
	var district: int = StationData.i(info["district"])
	var kind: String = str(report["kind"])
	var args: Dictionary = {"spy_key": str(info["name_key"])}
	var line: Dictionary = {"key": str(report["text_key"]), "args": args, "kind": kind, "spy": String(spy_id), "district": district, "spot": "", "plate": ""}
	var spots: Array[StringName] = StationOps.city.get_active_spots(district)
	if kind in ["hotspot", "boats"] and spots.is_empty():
		return {}
	if kind in ["hotspot", "boats", "car", "photo"] and not spots.is_empty():
		var spot_id: StringName = spots[_rng.randi_range(0, spots.size() - 1)]
		line["spot"] = String(spot_id)
		args["hotspot_key"] = str(StationOps.city.get_spot(spot_id)["name_key"])
		args["place_key"] = args["hotspot_key"]
	elif kind in ["car", "photo"]:
		args["place_key"] = str(info["where_key"])
	if kind in ["car", "photo"]:
		var plate: String = PlateRegistry.make_plate(_rng)
		line["plate"] = plate
		args["plate"] = TabletText.ltr(plate)
	if kind == "rumour":
		var open: Array[int] = []
		for d: int in Constants.DISTRICT_COUNT:
			if CrimeSystem.get_crime(d) > 0.0 and TabletModel.is_district_open(d):
				open.append(d)
		if open.is_empty():
			return {}
		var where: int = open[_rng.randi_range(0, open.size() - 1)]
		var chance: float = StationData.f(_data["rumour_true_chance_gold"] if StationData.i(get_boy(spy_id)["level"]) >= MAX_LEVEL else _data["rumour_true_chance"])
		rumour = {"district": where, "hour": _rng.randi_range(20, 23), "true": _rng.randf() < chance, "day": day}
		line["district"] = where
		args["district_key"] = CrimeSystem.get_district_name_key(where)
	if kind == "train":
		var minute: int = get_train_minutes(day)[0]
		args["time"] = TabletText.ltr("%02d:%02d" % [floori(minute / 60.0), minute % 60])
	return line


func get_state() -> Dictionary:
	return {"boys": boys.duplicate(true), "club_points": club_points, "reports": reports.duplicate(true), "rumour": rumour.duplicate(),
		"marked": marked_cars.duplicate(true), "last_report_day": last_report_day}


func apply_state(state: Dictionary) -> void:
	boys.clear()
	var saved: Dictionary = StationData.dict(state.get("boys", {}))
	for id: Variant in saved:
		var row: Dictionary = StationData.dict(saved[id])
		var mapped: Array[int] = []
		for d: Variant in StationData.list(row.get("mapped", [])):
			mapped.append(StationData.i(d))
		boys[str(id)] = {"level": StationData.i(row.get("level", 1)), "points": StationData.i(row.get("points", 0)), "cover": StationData.f(row.get("cover", 0.0)),
			"resting": StationData.b(row.get("resting", false)), "today": StationData.i(row.get("today", 0)), "task": StationData.dict(row.get("task", {})).duplicate(), "mapped": mapped}
	club_points = StationData.i(state.get("club_points", 0))
	reports.clear()
	for row: Variant in StationData.list(state.get("reports", [])):
		reports.append(StationData.dict(row).duplicate(true))
	rumour = StationData.dict(state.get("rumour", {})).duplicate()
	marked_cars.clear()
	for row: Variant in StationData.list(state.get("marked", [])):
		marked_cars.append(StationData.dict(row).duplicate())
	last_report_day = StationData.i(state.get("last_report_day", 0))

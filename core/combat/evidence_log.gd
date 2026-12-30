class_name EvidenceLog
extends RefCounted
## Everything the player collected: traces, photos, weapons, papers (partE §5.1-5.2). The list lives in the save
## (GameState flag "evidence_log", JSON-safe), so the evidence room and the evidence boards can read it at any
## time: EvidenceLog.get_entries(). Traces that need the laboratory wait there: one game day at the city
## laboratory, a few minutes with the station's own (item forensic_lab_room). The dispatcher announces results.
##
## Entry: {id, kind, name_key, day, time, x, z, finder, quality, photo, mission, lab: "", "waiting" or "done",
## ready_h (game hour count), secured}. Unsecured things (found since the last save / station visit) can be lost
## after a hospital stay on normal and hard.

const FLAG: StringName = &"evidence_log"
const LAB_NONE: String = ""
const LAB_WAITING: String = "waiting"
const LAB_DONE: String = "done"
const LAB_ROOM_ITEM: StringName = &"forensic_lab_room"
const PHOTO_DIR: String = "user://evidence"
const MAX_ENTRIES: int = 400
## Kinds that go to the laboratory: game hours at the city laboratory, real minutes with the own one.
const LAB_CITY_HOURS: Dictionary[StringName, float] = {&"fingerprint": 24.0, &"shell_case": 24.0, &"weapon": 24.0,
	&"counterfeit": 24.0, &"document": 48.0, &"tire_track": 24.0, &"footprint": 24.0, &"sample": 24.0}
const LAB_OWN_MINUTES: Dictionary[StringName, float] = {&"fingerprint": 4.0, &"shell_case": 6.0, &"weapon": 6.0,
	&"counterfeit": 5.0, &"document": 10.0, &"tire_track": 5.0, &"footprint": 5.0, &"sample": 5.0}


## The saved entries (oldest first). Change them only through this class.
static func get_entries() -> Array:
	if not is_instance_valid(GameState):
		return []
	var stored: Variant = GameState.flags.get(FLAG, null)
	if stored is Array:
		return stored as Array
	var fresh: Array = []
	GameState.flags[FLAG] = fresh
	return fresh


static func find(id: StringName) -> Dictionary:
	for entry: Variant in get_entries():
		if entry is Dictionary and str((entry as Dictionary).get("id", "")) == String(id):
			return entry as Dictionary
	return {}


static func has(id: StringName) -> bool:
	return not find(id).is_empty()


static func count_kind(kind: StringName) -> int:
	var count: int = 0
	for entry: Variant in get_entries():
		if entry is Dictionary and str((entry as Dictionary).get("kind", "")) == String(kind):
			count += 1
	return count


## Adds a piece of evidence once ([param id] is unique); sends it to the laboratory when its kind needs it and
## tells the mission ("collected") and CombatBus. Returns the entry.
static func add_item(id: StringName, kind: StringName, name_key: String, at: Vector3, extra: Dictionary = {}) -> Dictionary:
	var known: Dictionary = find(id)
	if not known.is_empty():
		return known
	var entry: Dictionary = {
		"id": String(id), "kind": String(kind), "name_key": name_key, "day": TimeWeather.day,
		"time": TimeWeather.get_time_string(), "x": at.x, "z": at.z, "finder": "player", "quality": 100, "photo": "",
		"mission": String(MissionManager.active_mission_id), "lab": LAB_NONE, "ready_h": 0.0, "secured": false,
	}
	for key: Variant in extra.keys():
		entry[str(key)] = extra[key]
	if LAB_CITY_HOURS.has(kind) and not bool(extra.get("no_lab", false)):
		entry["lab"] = LAB_WAITING
		entry["ready_h"] = now_hours() + lab_hours(kind)
	var entries: Array = get_entries()
	entries.append(entry)
	while entries.size() > MAX_ENTRIES:
		entries.remove_at(0)
	CombatBus.get_bus().trace_collected.emit(id, kind)
	MissionManager.report_event(&"collected", id)
	return entry


## Game hours since the start of the game.
static func now_hours() -> float:
	return float(TimeWeather.day) * Constants.HOURS_PER_DAY + TimeWeather.hour


## Processing time of [param kind] in game hours (own laboratory or the city's).
static func lab_hours(kind: StringName) -> float:
	if is_instance_valid(EconomySystem) and EconomySystem.owns(LAB_ROOM_ITEM):
		return LAB_OWN_MINUTES.get(kind, 5.0) * 60.0 / Constants.REAL_SECONDS_PER_GAME_HOUR
	return LAB_CITY_HOURS.get(kind, 24.0)


## Marks finished laboratory work; returns the entries that became ready just now (CombatDirector calls it).
static func update_lab() -> Array[Dictionary]:
	var ready: Array[Dictionary] = []
	var now: float = now_hours()
	for item: Variant in get_entries():
		if not item is Dictionary:
			continue
		var entry: Dictionary = item as Dictionary
		if str(entry.get("lab", "")) == LAB_WAITING and now >= float(entry.get("ready_h", 0.0)):
			entry["lab"] = LAB_DONE
			ready.append(entry)
			CombatBus.get_bus().lab_result_ready.emit(StringName(str(entry["id"])), StringName(str(entry["kind"])))
			MissionManager.report_event(&"lab_result", StringName(str(entry["id"])))
	return ready


## Everything found so far is safe (save, station, checkpoint).
static func secure_all() -> void:
	for entry: Variant in get_entries():
		if entry is Dictionary:
			(entry as Dictionary)["secured"] = true


## Loses what was not secured (hospital on normal / hard). Returns how many pieces were lost.
static func drop_unsecured() -> int:
	var kept: Array = []
	var lost: int = 0
	for entry: Variant in get_entries():
		if entry is Dictionary and not bool((entry as Dictionary).get("secured", true)):
			lost += 1
			continue
		kept.append(entry)
	GameState.flags[FLAG] = kept
	return lost


static func clear() -> void:
	if is_instance_valid(GameState):
		GameState.flags.erase(FLAG)

class_name CityChange
extends RefCounted
## The city's way back: hot spots that were cleaned (partA: 3-5 in every district, -4 crime once each), the morning
## event of a cleaned district, and a daily history of the crime meters for the statistics tab.

signal hot_spot_cleaned(spot_id: StringName, district: int)
## The first morning after a district became clean.
signal clean_morning(district: int)

const DATA_PATH: String = "res://data/cases/hotspots.json"
const HISTORY_DAYS: int = 28

var cleaned_spots: Array[StringName] = []
## Hot spots the player knows about (reports, leads, Jimmy, driving by): they show on the map.
var known_spots: Array[StringName] = []
## Districts whose clean morning was shown.
var mornings_shown: Array[int] = []
var mornings_waiting: Array[int] = []
## Newest last: {"day", "crime": Array[int]}.
var history: Array[Dictionary] = []

var _spots: Dictionary = {}


func _init() -> void:
	for row: Variant in StationData.list(StationData.read(DATA_PATH).get("spots", [])):
		_spots[StringName(str((row as Dictionary)["id"]))] = row


func get_spot(spot_id: StringName) -> Dictionary:
	return StationData.dict(_spots.get(spot_id, {}))


## Hot spot ids of [param district] (-1 = all).
func get_spot_ids(district: int = -1) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in _spots:
		if district < 0 or StationData.i((_spots[id] as Dictionary)["district"]) == district:
			ids.append(id)
	return ids


func is_spot_cleaned(spot_id: StringName) -> bool:
	return cleaned_spots.has(spot_id)


## Hot spots of a district that are still active.
func get_active_spots(district: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in get_spot_ids(district):
		if not is_spot_cleaned(id):
			ids.append(id)
	return ids


## Puts a hot spot on the player's map. False when it was already known or cleaned.
func reveal_spot(spot_id: StringName) -> bool:
	if not _spots.has(spot_id) or known_spots.has(spot_id) or is_spot_cleaned(spot_id):
		return false
	known_spots.append(spot_id)
	return true


## World position of a hot spot.
func get_spot_position(spot_id: StringName) -> Vector3:
	var at: Array = StationData.list(get_spot(spot_id).get("at", [0.0, 0.0]))
	return Vector3(StationData.f(at[0]), 0.0, StationData.f(at[1]))


## The gang of a hot spot is gone: crime -4 once.
func clean_spot(spot_id: StringName) -> bool:
	if not _spots.has(spot_id) or is_spot_cleaned(spot_id):
		return false
	cleaned_spots.append(spot_id)
	known_spots.erase(spot_id)
	var district: int = StationData.i(get_spot(spot_id)["district"])
	CrimeSystem.apply_event(district, &"hotspot_cleared")
	hot_spot_cleaned.emit(spot_id, district)
	return true


## A district reached 0: its event is due the next morning.
func queue_clean_morning(district: int) -> void:
	if not mornings_shown.has(district) and not mornings_waiting.has(district):
		mornings_waiting.append(district)


## Dawn: shows the waiting mornings, one a day.
func at_dawn() -> void:
	if mornings_waiting.is_empty():
		return
	var district: int = mornings_waiting.pop_front()
	mornings_shown.append(district)
	clean_morning.emit(district)


## Notes the crime meters of a finished day.
func note_day(day: int) -> void:
	var values: Array[int] = []
	for d: int in Constants.DISTRICT_COUNT:
		values.append(roundi(CrimeSystem.get_crime(d)))
	history.append({"day": day, "crime": values})
	if history.size() > HISTORY_DAYS:
		history.pop_front()


func get_state() -> Dictionary:
	return {"cleaned": StationData.texts(cleaned_spots), "known": StationData.texts(known_spots), "shown": mornings_shown.duplicate(),
		"waiting": mornings_waiting.duplicate(), "history": history.duplicate(true)}


func apply_state(state: Dictionary) -> void:
	cleaned_spots = StationData.names(state.get("cleaned", []))
	known_spots = StationData.names(state.get("known", []))
	mornings_shown.clear()
	for d: Variant in StationData.list(state.get("shown", [])):
		mornings_shown.append(StationData.i(d))
	mornings_waiting.clear()
	for d: Variant in StationData.list(state.get("waiting", [])):
		mornings_waiting.append(StationData.i(d))
	history.clear()
	for row: Variant in StationData.list(state.get("history", [])):
		history.append(StationData.dict(row).duplicate(true))

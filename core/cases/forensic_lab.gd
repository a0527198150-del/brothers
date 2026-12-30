class_name ForensicLab
extends RefCounted
## Tests of fingerprints, shells, bills and documents (partE §5.2). Without the station lab they go to the city
## lab (1-2 game days); with it they take minutes, one at a time, two with the detectives (rank 11).

signal test_started(evidence_id: String, ready_h: float)
signal test_done(evidence_id: String, matched: bool)

const RANK_DETECTIVES: int = 11

var store: EvidenceStore = null
## Running tests: {"id", "ready_h", "city"}.
var running: Array[Dictionary] = []
var _data: Dictionary = {}


func _init(evidence_store: EvidenceStore) -> void:
	store = evidence_store
	_data = StationData.read(EvidenceStore.DATA_PATH)


## True when the station's own lab is built.
func has_station_lab() -> bool:
	return StationOps.rooms.is_built(&"forensic_lab_room")


## Tests that can run at the same time.
func get_slots() -> int:
	if not has_station_lab():
		return StationData.i(_data["city_slots"])
	return StationData.i(_data["slots_detectives"] if RankSystem.rank >= RANK_DETECTIVES else _data["slots"])


## Game hours a test of [param item] takes now.
func get_test_hours(item: Dictionary) -> float:
	var kind: String = str(store.get_def(StringName(str(item["def"]))).get("lab", ""))
	var row: Dictionary = StationData.dict(StationData.dict(_data["lab"]).get(kind, {}))
	if row.is_empty():
		return 0.0
	if has_station_lab():
		var hours: float = StationData.f(row["station_hours"])
		if kind == "document" and CaseFiles.spies.is_recruited(&"itamar"):
			hours *= 0.6
		return hours
	return StationData.f(row["city_days"]) * StationData.HOURS_PER_DAY


## Why a test cannot start (&"" = it can): &"no_test", &"busy".
func get_block(evidence_id: String) -> StringName:
	var item: Dictionary = store.get_item(evidence_id)
	if item.is_empty() or str(item["lab"]) != String(EvidenceStore.LAB_WAITING):
		return &"no_test"
	return &"busy" if running.size() >= get_slots() else &""


func start_test(evidence_id: String) -> bool:
	if get_block(evidence_id) != &"":
		return false
	var ready: float = StationData.now_hours() + get_test_hours(store.get_item(evidence_id))
	running.append({"id": evidence_id, "ready_h": ready, "city": not has_station_lab()})
	store.set_lab_state(evidence_id, EvidenceStore.LAB_WORKING)
	test_started.emit(evidence_id, ready)
	return true


## Game hours until the result of an item (0 = it is not in the lab).
func get_hours_left(evidence_id: String) -> float:
	for test: Dictionary in running:
		if str(test["id"]) == evidence_id:
			return maxf(StationData.f(test["ready_h"]) - StationData.now_hours(), 0.0)
	return 0.0


## Finishes what is due. A sample of good quality finds a match; the city lab says the same, only later.
func tick(now_h: float) -> void:
	for test: Dictionary in running.duplicate():
		if now_h < StationData.f(test["ready_h"]):
			continue
		running.erase(test)
		var id: String = str(test["id"])
		var matched: bool = StationData.i(store.get_item(id).get("quality", 0)) >= StationData.i(_data["min_match_quality"])
		store.set_lab_state(id, EvidenceStore.LAB_MATCH if matched else EvidenceStore.LAB_NO_MATCH)
		test_done.emit(id, matched)


func get_state() -> Dictionary:
	return {"running": running.duplicate(true)}


func apply_state(state: Dictionary) -> void:
	running.clear()
	for row: Variant in StationData.list(state.get("running", [])):
		running.append(StationData.dict(row).duplicate())

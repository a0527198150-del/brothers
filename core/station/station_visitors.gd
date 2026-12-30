class_name StationVisitors
extends RefCounted
## People who come to the station and leave a note on the board (partD "התחנה חיה"): 2-4 a day, what they write
## depends on the trust of the South Quarter. The world link stands today's visitors in the lobby.

signal note_added(note: Dictionary)

const DATA_PATH: String = "res://data/station/visitors.json"

## Newest first: {"id", "text_key", "day", "look_seed", "read"}.
var notes: Array[Dictionary] = []
## Hours of today at which somebody still comes in.
var coming_h: Array[float] = []
var last_day: int = 0
var _data: Dictionary = {}


func _init() -> void:
	_data = StationData.read(DATA_PATH)


## Plans a new day's visitors (between 09:00 and 18:00).
func plan_day(day: int) -> void:
	if day == last_day:
		return
	last_day = day
	coming_h.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("visitors_%d" % day)
	var range_value: Array = _data["per_day"]
	for _n: int in rng.randi_range(StationData.i(range_value[0]), StationData.i(range_value[1])):
		coming_h.append(StationData.hours_at(day, rng.randf_range(9.0, 18.0)))
	coming_h.sort()


## Lets in whoever is due.
func tick(now_h: float) -> void:
	while not coming_h.is_empty() and now_h >= coming_h[0]:
		var at: float = coming_h.pop_front()
		_write_note(hash("note_%.3f" % at))


func get_unread_count() -> int:
	var count: int = 0
	for note: Dictionary in notes:
		if not StationData.b(note["read"]):
			count += 1
	return count


func mark_all_read() -> void:
	for note: Dictionary in notes:
		note["read"] = true


func _write_note(note_seed: int) -> void:
	var trust: float = CrimeSystem.get_trust(0)
	var fitting: Array[Dictionary] = []
	for row: Variant in StationData.list(_data["visitors"]):
		var visitor: Dictionary = row
		if trust < StationData.f(visitor["min_trust"]) or trust > StationData.f(visitor["max_trust"]) or _is_on_board(str(visitor["id"])):
			continue
		fitting.append(visitor)
	if fitting.is_empty():
		return
	var picked: Dictionary = fitting[absi(note_seed) % fitting.size()]
	var note: Dictionary = {"id": str(picked["id"]), "text_key": str(picked["text_key"]), "day": TimeWeather.day, "look_seed": absi(note_seed) % 100000, "read": false}
	notes.push_front(note)
	if notes.size() > StationData.i(_data["keep_notes"]):
		notes.resize(StationData.i(_data["keep_notes"]))
	note_added.emit(note)


func _is_on_board(id: String) -> bool:
	for note: Dictionary in notes:
		if str(note["id"]) == id:
			return true
	return false


func get_state() -> Dictionary:
	return {"notes": notes.duplicate(true), "coming": coming_h.duplicate(), "last_day": last_day}


func apply_state(state: Dictionary) -> void:
	notes.clear()
	for row: Variant in StationData.list(state.get("notes", [])):
		notes.append(StationData.dict(row).duplicate())
	coming_h.clear()
	for at: Variant in StationData.list(state.get("coming", [])):
		coming_h.append(StationData.f(at))
	last_day = StationData.i(state.get("last_day", 0))

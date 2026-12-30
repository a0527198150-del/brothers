class_name StationRooms
extends RefCounted
## Station rooms (partD): a bought room is ready after its build time, and only a ready room works.
## Bought = EconomySystem.owns(id); this model adds the building time and the effects of
## data/station/rooms.json.

signal build_started(room_id: StringName, ready_at_h: float)
signal room_built(room_id: StringName)

const DATA_PATH: String = "res://data/station/rooms.json"

## Rooms under construction: room id (String) -> game hour (since day 1) when it is ready.
var pending: Dictionary = {}
## District with two cars of its own (district_substation), -1 = not chosen.
var substation_district: int = -1
## True after the move to the city headquarters.
var headquarters_open: bool = false

var _rooms: Dictionary = {}
var _data: Dictionary = {}


func _init() -> void:
	_data = StationData.read(DATA_PATH)
	for row: Variant in StationData.list(_data.get("rooms", [])):
		var room: Dictionary = row
		_rooms[StringName(str(room["id"]))] = room


## Every room id in table order.
func get_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in _rooms:
		ids.append(id)
	return ids


func has_room(room_id: StringName) -> bool:
	return _rooms.has(room_id)


## Build time in game hours.
func get_build_hours(room_id: StringName) -> float:
	return StationData.f(StationData.dict(_rooms.get(room_id, {})).get("build_hours", 0.0))


func is_building(room_id: StringName) -> bool:
	return pending.has(String(room_id))


## True when the room was bought and its builders are done.
func is_built(room_id: StringName) -> bool:
	return EconomySystem.owns(room_id) and not is_building(room_id)


## Game hours left until a room under construction is ready (0 when it is not being built).
func get_hours_left(room_id: StringName) -> float:
	return maxf(StationData.f(pending.get(String(room_id), 0.0)) - StationData.now_hours(), 0.0) if is_building(room_id) else 0.0


## Starts the build of a bought room (a room with no build time is ready at once).
func start_build(room_id: StringName) -> void:
	if not _rooms.has(room_id):
		return
	var hours: float = get_build_hours(room_id)
	if hours <= 0.0:
		room_built.emit(room_id)
		return
	pending[String(room_id)] = StationData.now_hours() + hours
	build_started.emit(room_id, StationData.f(pending[String(room_id)]))


## Finishes what is due.
func tick(now_h: float) -> void:
	for id: Variant in pending.keys():
		if now_h >= StationData.f(pending[id]):
			pending.erase(id)
			room_built.emit(StringName(str(id)))


## Value of an effect over the ready rooms (the last ready room that has it wins), else [param fallback].
func get_effect(effect: String, fallback: Variant = 0) -> Variant:
	var value: Variant = fallback
	for id: StringName in _rooms:
		var effects: Dictionary = StationData.dict((_rooms[id] as Dictionary).get("effects", {}))
		if effects.has(effect) and is_built(id):
			value = effects[effect]
	return value


## Places in the cells: 4 / 8 / 16 plus the rank bonuses (5: +2, 9: +4, 19: +10); 40 in the headquarters.
func get_cell_capacity() -> int:
	if headquarters_open:
		return StationData.i(_data["hq_cells"])
	var places: int = StationData.i(get_effect("cells", _data["base_cells"]))
	var bonus: Dictionary = _data["rank_cell_bonus"]
	for rank_text: Variant in bonus:
		if RankSystem.rank >= int(str(rank_text)):
			places += StationData.i(bonus[rank_text])
	return places


## Parking places in the yard (4 / 10 / 20).
func get_parking_capacity() -> int:
	return StationData.i(get_effect("parking", _data["base_parking"]))


## Factor on the days an officer stays in hospital (0.7 with the clinic).
func get_injury_factor() -> float:
	return StationData.f(get_effect("injury_time", 1.0))


## How fast energy comes back (1.5 with the gym).
func get_energy_factor() -> float:
	return StationData.f(get_effect("energy", 1.0))


## Kinds of training that the ready rooms allow (&"shooting", &"driving", &"fitness", &"investigation", &"discipline").
func get_training_kinds() -> Array[StringName]:
	var kinds: Array[StringName] = []
	for id: StringName in _rooms:
		var effects: Dictionary = StationData.dict((_rooms[id] as Dictionary).get("effects", {}))
		if effects.has("training") and is_built(id):
			kinds.append(StringName(str(effects["training"])))
	return kinds


## Radio range in metres (INF = the whole map).
func get_radio_range_m() -> float:
	if RankSystem.rank >= StationData.i(_data["city_radio_rank"]):
		return INF
	var base: float = StationData.f(_data["upgraded_radio_range_m"] if EconomySystem.owns(&"radio_upgrade") else _data["base_radio_range_m"])
	return base + StationData.f(get_effect("radio_range_m", 0.0))


## Game-minutes-free helicopter arrival, in real minutes (3, or 1 with the helipad).
func get_helicopter_eta_min() -> float:
	return StationData.f(get_effect("helicopter_eta_min", _data["helicopter_eta_min"]))


## Factor on the arrival time of units in [param district] (0.5 with a substation there).
func get_response_factor(district: int) -> float:
	var factor: float = 1.0
	if is_built(&"district_substation") and substation_district == district:
		factor *= StationData.f(get_effect("response", 1.0))
	if is_built(&"harbor_substation") and district == 3:
		factor *= StationData.f(get_effect("response_harbor", 1.0))
	return factor


## Crime change per day from the substation in [param district] (-1 or 0).
func get_daily_crime_change(district: int) -> float:
	if is_built(&"district_substation") and substation_district == district:
		return StationData.f(get_effect("crime_day", 0.0))
	return 0.0


## Chooses the district of the substation (only once it is ready).
func choose_substation(district: int) -> bool:
	if not is_built(&"district_substation") or district < 0 or district >= Constants.DISTRICT_COUNT:
		return false
	substation_district = district
	return true


func get_state() -> Dictionary:
	return {"pending": pending.duplicate(), "substation": substation_district, "hq": headquarters_open}


func apply_state(state: Dictionary) -> void:
	pending.clear()
	var saved: Dictionary = StationData.dict(state.get("pending", {}))
	for id: Variant in saved:
		pending[str(id)] = StationData.f(saved[id])
	substation_district = StationData.i(state.get("substation", -1))
	headquarters_open = StationData.b(state.get("hq", false))

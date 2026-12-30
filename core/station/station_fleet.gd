class_name StationFleet
extends RefCounted
## The vehicles of the yard (partD "מוסך באדי", partE §7): bought cars arrive an hour later, get a side number,
## can be upgraded, painted, repaired and lent to a crew. Prices stay in EconomySystem.

signal vehicle_added(vehicle_id: int)
signal vehicle_changed(vehicle_id: int)
signal job_done(vehicle_id: int, kind: StringName)
signal active_changed(vehicle_id: int)

const DATA_PATH: String = "res://data/station/garage.json"
const OLD_CRUISER_ITEM: StringName = &"old_cruiser_repair"
const OLD_CRUISER: StringName = &"old_cruiser"
## The car the station had when the player came. It takes no parking place.
const STATION_CAR: StringName = &"station_car"
const STATION_CAR_SIDE_NUMBER: int = 10
const JOB_DELIVERY: StringName = &"delivery"
const JOB_REPAIR: StringName = &"repair"
const JOB_UPGRADE: StringName = &"upgrade"
const REASON_NO_PARKING: StringName = &"no_parking"
const REASON_IN_WORKSHOP: StringName = &"in_workshop"
const REASON_LEVEL_ORDER: StringName = &"level_order"
const REASON_INSTALLED: StringName = &"already_owned"
const REASON_NOT_DAMAGED: StringName = &"not_damaged"
const REASON_WRONG_VEHICLE: StringName = &"wrong_vehicle"
## Upgrade kinds where a higher level replaces the lower one and must follow it.
const LEVEL_KINDS: Array[StringName] = [&"engine", &"brakes", &"armor"]
## Upgrade kinds with one choice at a time.
const SINGLE_KINDS: Array[StringName] = [&"engine", &"brakes", &"armor", &"tires", &"paint"]

## Every vehicle: {"id", "type", "side", "upgrades": Array[String], "damage", "job": {}, "private", "crew"}.
var vehicles: Array[Dictionary] = []
## The vehicle the player drives.
var active_id: int = 0

var _next_id: int = 1
var _types: Dictionary = {}
var _upgrades: Dictionary = {}
var _data: Dictionary = {}


func _init() -> void:
	_data = StationData.read(DATA_PATH)
	_types = StationData.dict(_data.get("types", {}))
	for row: Variant in StationData.list(_data.get("upgrades", [])):
		_upgrades[StringName(str((row as Dictionary)["id"]))] = row
	reset()


## A new game: only the station's own car.
func reset() -> void:
	vehicles.clear()
	_next_id = 1
	active_id = add_vehicle(STATION_CAR, true)


## Upgrade ids in table order (optionally of one [param kind]).
func get_upgrade_ids(kind: StringName = &"") -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in _upgrades:
		if kind == &"" or StringName(str((_upgrades[id] as Dictionary)["kind"])) == kind:
			ids.append(id)
	return ids


func get_upgrade(upgrade_id: StringName) -> Dictionary:
	return StationData.dict(_upgrades.get(upgrade_id, {}))


func get_vehicle(vehicle_id: int) -> Dictionary:
	for vehicle: Dictionary in vehicles:
		if StationData.i(vehicle["id"]) == vehicle_id:
			return vehicle
	return {}


## Kind of a vehicle type: "car", "motorcycle", "boat", "air" or "private".
func get_type_kind(type_id: StringName) -> String:
	return str(StationData.dict(_types.get(String(type_id), {})).get("kind", "car"))


## Prisoner places of a vehicle type.
func get_cell_places(type_id: StringName) -> int:
	return StationData.i(StationData.dict(_types.get(String(type_id), {})).get("cell", 0))


## True for shop items that become a vehicle in the yard.
func is_vehicle_item(item_id: StringName) -> bool:
	return item_id == OLD_CRUISER_ITEM or _types.has(String(item_id))


## Vehicles that take a place in the yard (boats, the helicopter and private cars do not).
func count_parked() -> int:
	var count: int = 0
	for vehicle: Dictionary in vehicles:
		if _takes_place(StringName(str(vehicle["type"]))):
			count += 1
	return count


## Why another vehicle of [param item_id] has no place (&"" = there is one).
func get_place_block(item_id: StringName, parking: int, private_places: int) -> StringName:
	if get_type_kind(item_id) == "private":
		var privates: int = 0
		for vehicle: Dictionary in vehicles:
			if StationData.b(vehicle["private"]):
				privates += 1
		return REASON_NO_PARKING if privates >= maxi(private_places, 1) else &""
	if _takes_place(item_id) and count_parked() >= parking:
		return REASON_NO_PARKING
	return &""


## Adds a bought vehicle; it arrives after the delivery time (at once with [param now]).
func add_vehicle(item_id: StringName, now: bool = false) -> int:
	var type_id: StringName = OLD_CRUISER if item_id == OLD_CRUISER_ITEM else item_id
	var private_car: bool = get_type_kind(type_id) == "private"
	var vehicle: Dictionary = {"id": _next_id, "type": String(type_id), "side": 0 if private_car else _free_side_number(), "upgrades": [] as Array[String],
		"damage": 0, "job": {}, "private": private_car, "crew": ""}
	if type_id == STATION_CAR:
		vehicle["side"] = STATION_CAR_SIDE_NUMBER
	_next_id += 1
	if not now:
		vehicle["job"] = {"kind": String(JOB_DELIVERY), "ready_h": StationData.now_hours() + StationData.f(_data["delivery_hours"]), "what": ""}
	vehicles.append(vehicle)
	vehicle_added.emit(StationData.i(vehicle["id"]))
	return StationData.i(vehicle["id"])


func is_ready(vehicle_id: int) -> bool:
	var vehicle: Dictionary = get_vehicle(vehicle_id)
	return not vehicle.is_empty() and StationData.dict(vehicle["job"]).is_empty()


## Game hours until the job of a vehicle is done.
func get_job_hours_left(vehicle_id: int) -> float:
	var job: Dictionary = StationData.dict(get_vehicle(vehicle_id).get("job", {}))
	return maxf(StationData.f(job.get("ready_h", 0.0)) - StationData.now_hours(), 0.0)


## Why [param upgrade_id] cannot be fitted now (&"" = it can). Money and rank come from EconomySystem.
func get_upgrade_block(vehicle_id: int, upgrade_id: StringName) -> StringName:
	var vehicle: Dictionary = get_vehicle(vehicle_id)
	var upgrade: Dictionary = get_upgrade(upgrade_id)
	if vehicle.is_empty() or upgrade.is_empty():
		return &"unknown_item"
	if has_upgrade(vehicle_id, upgrade_id):
		return REASON_INSTALLED
	var kind: StringName = StringName(str(upgrade["kind"]))
	var type_kind: String = get_type_kind(StringName(str(vehicle["type"])))
	if type_kind in ["boat", "air"] or (type_kind == "motorcycle" and kind in [&"armor", &"bumper", &"spotlight"]):
		return REASON_WRONG_VEHICLE
	if StationData.b(vehicle["private"]) and kind in [&"siren", &"computer", &"spotlight", &"bumper", &"armor"]:
		return REASON_WRONG_VEHICLE
	if kind in LEVEL_KINDS and StationData.i(upgrade["level"]) > get_level(vehicle_id, kind) + 1:
		return REASON_LEVEL_ORDER
	if kind in LEVEL_KINDS and StationData.i(upgrade["level"]) <= get_level(vehicle_id, kind):
		return REASON_INSTALLED
	if not is_ready(vehicle_id):
		return REASON_IN_WORKSHOP
	if StationData.b(vehicle["private"]):
		if RankSystem.rank < EconomySystem.get_item(upgrade_id).rank_required:
			return &"rank_too_low"
		return &"not_enough_money" if EconomySystem.personal_funds < EconomySystem.get_price(upgrade_id) else &""
	return EconomySystem.get_purchase_block_reason(upgrade_id)


## Pays and starts fitting an upgrade. Private cars are paid from the personal wallet.
func buy_upgrade(vehicle_id: int, upgrade_id: StringName) -> StringName:
	var reason: StringName = get_upgrade_block(vehicle_id, upgrade_id)
	if reason != &"":
		return reason
	var vehicle: Dictionary = get_vehicle(vehicle_id)
	if StationData.b(vehicle["private"]):
		if EconomySystem.get_price(upgrade_id) > 0:
			EconomySystem.pay_expense(EconomySystem.WALLET_PERSONAL, EconomySystem.get_price(upgrade_id), &"buy_upgrade")
	elif not EconomySystem.purchase(upgrade_id):
		return &"not_enough_money"
	vehicle["job"] = {"kind": String(JOB_UPGRADE), "ready_h": StationData.now_hours() + StationData.f(get_upgrade(upgrade_id)["hours"]), "what": String(upgrade_id)}
	vehicle_changed.emit(vehicle_id)
	return &""


func has_upgrade(vehicle_id: int, upgrade_id: StringName) -> bool:
	return StationData.list(get_vehicle(vehicle_id).get("upgrades", [])).has(String(upgrade_id))


## Level of an upgrade kind on a vehicle (0 = as it came).
func get_level(vehicle_id: int, kind: StringName) -> int:
	var level: int = 0
	for id: Variant in StationData.list(get_vehicle(vehicle_id).get("upgrades", [])):
		var upgrade: Dictionary = get_upgrade(StringName(str(id)))
		if not upgrade.is_empty() and StringName(str(upgrade["kind"])) == kind:
			level = maxi(level, StationData.i(upgrade["level"]))
	return level


## Price of the vehicle that repairs are counted from.
func get_vehicle_price(type_id: StringName) -> int:
	return maxi(EconomySystem.get_price(OLD_CRUISER_ITEM if type_id in [OLD_CRUISER, STATION_CAR] else type_id), 0)


## Name of a vehicle type, translated.
static func get_type_name(type_id: StringName) -> String:
	if type_id in [OLD_CRUISER, STATION_CAR]:
		return StationData.text("VEHICLE_" + String(type_id).to_upper())
	return StationData.text("SHOP_" + String(type_id).to_upper())


## Repair cost now (10% of the price for every damage stage).
func get_repair_cost(vehicle_id: int) -> int:
	var vehicle: Dictionary = get_vehicle(vehicle_id)
	if vehicle.is_empty():
		return 0
	return EconomySystem.compute_vehicle_repair_cost(get_vehicle_price(StringName(str(vehicle["type"]))), StationData.i(vehicle["damage"]))


func get_repair_block(vehicle_id: int) -> StringName:
	var vehicle: Dictionary = get_vehicle(vehicle_id)
	if vehicle.is_empty():
		return &"unknown_item"
	if StationData.i(vehicle["damage"]) <= 0:
		return REASON_NOT_DAMAGED
	if not is_ready(vehicle_id):
		return REASON_IN_WORKSHOP
	var funds: int = EconomySystem.personal_funds if StationData.b(vehicle["private"]) else EconomySystem.station_funds
	return &"not_enough_money" if funds < get_repair_cost(vehicle_id) else &""


## Pays and starts a repair (one game hour for every damage stage).
func repair(vehicle_id: int) -> StringName:
	var reason: StringName = get_repair_block(vehicle_id)
	if reason != &"":
		return reason
	var vehicle: Dictionary = get_vehicle(vehicle_id)
	var wallet: StringName = EconomySystem.WALLET_PERSONAL if StationData.b(vehicle["private"]) else EconomySystem.WALLET_STATION
	EconomySystem.pay_expense(wallet, get_repair_cost(vehicle_id), &"vehicle_repair")
	vehicle["job"] = {"kind": String(JOB_REPAIR), "ready_h": StationData.now_hours() + StationData.f(_data["repair_hours_per_stage"]) * float(StationData.i(vehicle["damage"])), "what": ""}
	vehicle_changed.emit(vehicle_id)
	return &""


## Damage stage of a vehicle, 0 (whole) .. 4 (does not drive). It only grows here; repair() clears it.
func report_damage(vehicle_id: int, stage: int) -> void:
	var vehicle: Dictionary = get_vehicle(vehicle_id)
	if vehicle.is_empty() or stage <= StationData.i(vehicle["damage"]):
		return
	vehicle["damage"] = clampi(stage, 0, StationData.i(_data["damage_stages"]))
	vehicle_changed.emit(vehicle_id)


## Finishes the jobs that are due.
func tick(now_h: float) -> void:
	for vehicle: Dictionary in vehicles:
		var job: Dictionary = StationData.dict(vehicle["job"])
		if job.is_empty() or now_h < StationData.f(job["ready_h"]):
			continue
		var kind: StringName = StringName(str(job["kind"]))
		vehicle["job"] = {}
		match kind:
			JOB_REPAIR:
				vehicle["damage"] = 0
			JOB_UPGRADE:
				_fit(vehicle, StringName(str(job["what"])))
		vehicle_changed.emit(StationData.i(vehicle["id"]))
		job_done.emit(StationData.i(vehicle["id"]), kind)


## Chooses the vehicle the player takes. False when it is not ready.
func set_active(vehicle_id: int) -> bool:
	if not is_ready(vehicle_id):
		return false
	active_id = vehicle_id
	active_changed.emit(vehicle_id)
	return true


## The active vehicle (or the first ready police car).
func get_active() -> Dictionary:
	var vehicle: Dictionary = get_vehicle(active_id)
	if not vehicle.is_empty():
		return vehicle
	for candidate: Dictionary in vehicles:
		if StationData.dict(candidate["job"]).is_empty() and get_type_kind(StringName(str(candidate["type"]))) == "car":
			return candidate
	return {}


## The combined effect of a vehicle's upgrades: "accel", "top_speed", "brake_distance", "grip", "wet_grip", "damage",
## "mass" are factors (1.0 = as built); the rest are flags and values of data/station/garage.json.
func get_modifiers(vehicle_id: int) -> Dictionary:
	var result: Dictionary = {"accel": 1.0, "top_speed": 1.0, "brake_distance": 1.0, "grip": 1.0, "wet_grip": 1.0, "damage": 1.0, "mass": 1.0}
	var vehicle: Dictionary = get_vehicle(vehicle_id)
	if vehicle.is_empty():
		return result
	if str(vehicle["type"]) == String(OLD_CRUISER):
		result.merge(StationData.dict(_data["old_cruiser_modifiers"]), true)
	for id: Variant in StationData.list(vehicle["upgrades"]):
		var effects: Dictionary = StationData.dict(get_upgrade(StringName(str(id))).get("effects", {}))
		for effect: Variant in effects:
			var name: String = str(effect)
			if result.has(name) and result[name] is float and effects[effect] is float:
				result[name] = StationData.f(result[name]) * StationData.f(effects[effect])
			else:
				result[name] = effects[effect]
	return result


## Paint of a vehicle (&"paint_classic" when nothing was chosen).
func get_paint(vehicle_id: int) -> StringName:
	for id: Variant in StationData.list(get_vehicle(vehicle_id).get("upgrades", [])):
		if str(id).begins_with("paint_"):
			return StringName(str(id))
	return &"paint_classic"


## Siren tones of a vehicle (PoliceCar.SirenTone): lights only and the wail come with every police car.
func get_siren_tones(vehicle_id: int) -> Array[int]:
	var tones: Array[int] = [0, 1]
	for id: Variant in StationData.list(get_vehicle(vehicle_id).get("upgrades", [])):
		var effects: Dictionary = StationData.dict(get_upgrade(StringName(str(id))).get("effects", {}))
		if effects.has("tone"):
			tones.append(StationData.i(effects["tone"]))
	return tones


## Free prisoner places of the ready vans (6 each).
func get_van_places() -> int:
	var places: int = 0
	for vehicle: Dictionary in vehicles:
		if str(vehicle["type"]) == "prisoner_van" and StationData.dict(vehicle["job"]).is_empty():
			places += get_cell_places(&"prisoner_van")
	return places


func get_state() -> Dictionary:
	return {"vehicles": vehicles.duplicate(true), "active": active_id, "next_id": _next_id}


func apply_state(state: Dictionary) -> void:
	vehicles.clear()
	for row: Variant in StationData.list(state.get("vehicles", [])):
		var saved: Dictionary = StationData.dict(row)
		vehicles.append({"id": StationData.i(saved.get("id", 0)), "type": str(saved.get("type", "")), "side": StationData.i(saved.get("side", 0)),
			"upgrades": StationData.texts(StationData.list(saved.get("upgrades", []))), "damage": StationData.i(saved.get("damage", 0)),
			"job": StationData.dict(saved.get("job", {})).duplicate(), "private": StationData.b(saved.get("private", false)), "crew": str(saved.get("crew", ""))})
	active_id = StationData.i(state.get("active", 0))
	_next_id = StationData.i(state.get("next_id", vehicles.size() + 1))
	if vehicles.is_empty():
		reset()


func _fit(vehicle: Dictionary, upgrade_id: StringName) -> void:
	var fitted: Array = vehicle["upgrades"]
	var kind: StringName = StringName(str(get_upgrade(upgrade_id).get("kind", "")))
	if kind in SINGLE_KINDS:
		for id: Variant in fitted.duplicate():
			if StringName(str(get_upgrade(StringName(str(id))).get("kind", ""))) == kind:
				fitted.erase(id)
	fitted.append(String(upgrade_id))


func _takes_place(type_id: StringName) -> bool:
	return type_id != STATION_CAR and get_type_kind(type_id) in ["car", "motorcycle"]


## Two-digit side number that no vehicle has yet.
func _free_side_number() -> int:
	var number: int = StationData.i(_data["first_side_number"])
	var used: Array[int] = []
	for vehicle: Dictionary in vehicles:
		used.append(StationData.i(vehicle["side"]))
	while used.has(number):
		number += 1
	return number

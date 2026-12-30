class_name BookingOffice
extends RefCounted
## From handcuffs to the prosecutor (partE §4): every arrested man is a record that goes scene -> car or unit or
## van -> booking desk -> cell -> court. The desk's mini-tasks give the record a quality; Davies reads it the
## next morning and either charges the man or lets him out on bail.

signal record_added(record_id: int)
signal record_changed(record_id: int)
## A unit or van took the man; it reaches the station at [param arrives_h].
signal transport_started(record_id: int, mode: StringName, arrives_h: float)
signal arrived_at_station(record_ids: Array[int])
signal booked(record_id: int)
## The cells were full: the men went to the central jail with a car that is away for a while.
signal sent_to_jail(record_ids: Array[int])
## Davies decided: {"id", "charged", "score", "reason_key"}.
signal verdict_given(verdict: Dictionary)
## A man out on bail is back on the street.
signal suspect_returned(record_id: int)

const DATA_PATH: String = "res://data/cases/bookings.json"
const STAGE_SCENE: StringName = &"scene"
const STAGE_CAR: StringName = &"car"
const STAGE_TRANSIT: StringName = &"transit"
const STAGE_DESK: StringName = &"desk"
const STAGE_CELL: StringName = &"cell"
const STAGE_JAIL: StringName = &"jail"
const STAGE_COURT: StringName = &"court"
const STAGE_CHARGED: StringName = &"charged"
const STAGE_BAIL: StringName = &"bail"
const MODE_UNIT: StringName = &"unit"
const MODE_VAN: StringName = &"van"

## Points of a record for Davies (0-100).
const SCORE_BASE: int = 20
const SCORE_RIGHT_CHARGE: int = 20
const SCORE_WRONG_CHARGE: int = -20
const SCORE_ITEM: int = 12
const SCORE_ITEMS_MAX: int = 24
const SCORE_PHOTO: int = 6
const SCORE_PRINTS: int = 10
const SCORE_CLEAN: int = 10
const SCORE_EVIDENCE: int = 15
const SCORE_EVIDENCE_MAX: int = 30
const SCORE_CONFESSION: int = 40
const GOOD_QUALITY: float = 0.6
const KEEP_RECORDS: int = 200

## Newest first. See add_arrest() for the fields.
var records: Array[Dictionary] = []
## Cars away on a jail run: game hours when they are back.
var jail_runs: Array[float] = []
## Men on bail who may come back: {"id", "at_h"}.
var returning: Array[Dictionary] = []

var _data: Dictionary = {}
var _next_id: int = 1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	_data = StationData.read(DATA_PATH)
	_rng.randomize()


## Makes the next draws repeatable (tests).
func set_seed(value: int) -> void:
	_rng.seed = value


## Opens a record for an arrested man. [param info] may hold: "look_seed", "call" (dispatch type) or "charges",
## "items" (ids of the items he carries), "district", "clean", "armed", "name_key" (a named man), "interrogation"
## (id of data/cases/interrogations.json), "important". Returns the record id.
func add_arrest(info: Dictionary = {}) -> int:
	var seed_value: int = StationData.i(info.get("look_seed", _rng.randi_range(1, 999999)))
	var charges: Array[String] = StationData.texts(StationData.list(info.get("charges", [])))
	if charges.is_empty():
		charges = StationData.texts(StationData.list(StationData.dict(_data["call_charges"]).get(str(info.get("call", "street_crime")), ["theft"])))
	if StationData.b(info.get("armed", false)) and not charges.has("weapon"):
		charges.append("weapon")
	var items: Array[String] = StationData.texts(StationData.list(info.get("items", [])))
	if items.is_empty():
		items = _make_items(charges)
	var record: Dictionary = {
		"id": _next_id, "stage": String(STAGE_SCENE), "look_seed": seed_value,
		"name_key": str(info.get("name_key", "")), "first": seed_value % StationData.i(_data["first_names"]) + 1,
		"last": floori(float(seed_value) / 7.0) % StationData.i(_data["last_names"]) + 1, "age": 19 + seed_value % 34,
		"alibi": seed_value % StationData.i(_data["alibis"]) + 1, "true_charges": charges, "charge": "", "items": items, "tagged": [] as Array[String],
		"district": StationData.i(info.get("district", 0)), "clean": StationData.b(info.get("clean", true)), "important": StationData.b(info.get("important", false)),
		"interrogation": str(info.get("interrogation", "")), "call": str(info.get("call", "")), "photo": 0.0, "prints": 0.0, "print_match": false,
		"evidence": StationData.texts(StationData.list(info.get("evidence", []))), "confessed": false, "arrested_h": StationData.now_hours(), "arrives_h": 0.0,
		"booked_h": 0.0, "self": false, "score": 0, "repeat": StationData.b(info.get("repeat", false)),
		"suspect_id": str(info.get("suspect_id", "")),
	}
	_next_id += 1
	records.push_front(record)
	if records.size() > KEEP_RECORDS:
		records.resize(KEEP_RECORDS)
	record_added.emit(StationData.i(record["id"]))
	return StationData.i(record["id"])


func get_record(record_id: int) -> Dictionary:
	for record: Dictionary in records:
		if StationData.i(record["id"]) == record_id:
			return record
	return {}


## Records in [param stage], oldest first.
func get_in_stage(stage: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for record: Dictionary in records:
		if str(record["stage"]) == String(stage):
			found.push_front(record)
	return found


## Full name of a man.
func get_display_name(record: Dictionary) -> String:
	if str(record["name_key"]) != "":
		return StationData.text(str(record["name_key"]))
	return "%s %s" % [StationData.text("SUSPECT_FIRST_%d" % StationData.i(record["first"])), StationData.text("SUSPECT_LAST_%d" % StationData.i(record["last"]))]


## What the search found becomes what the desk tags.
func set_items(record_id: int, item_ids: Array) -> void:
	var record: Dictionary = get_record(record_id)
	if record.is_empty() or str(record["stage"]) in [String(STAGE_CELL), String(STAGE_JAIL), String(STAGE_COURT)]:
		return
	var known: Array[String] = []
	for id: Variant in item_ids:
		if StationData.dict(_data["items"]).has(str(id)):
			known.append(str(id))
	if not known.is_empty():
		record["items"] = known
		record_changed.emit(record_id)


func get_item(item_id: String) -> Dictionary:
	return StationData.dict(StationData.dict(_data["items"]).get(item_id, {}))


## Links a piece of evidence of the case files to the man.
func link_evidence(record_id: int, evidence_id: String) -> void:
	var record: Dictionary = get_record(record_id)
	if not record.is_empty() and not StationData.list(record["evidence"]).has(evidence_id):
		(record["evidence"] as Array).append(evidence_id)
		record_changed.emit(record_id)


# --- transport ----------------------------------------------------------------------------------

## The man sits in the player's own car.
func load_in_car(record_id: int) -> bool:
	var record: Dictionary = get_record(record_id)
	if record.is_empty() or not str(record["stage"]) in [String(STAGE_SCENE), String(STAGE_TRANSIT)]:
		return false
	record["stage"] = String(STAGE_CAR)
	record["self"] = true
	record_changed.emit(record_id)
	return true


## The player drove to the station: everybody in his car goes to the booking desk. Returns the ids.
func deliver_car() -> Array[int]:
	var ids: Array[int] = []
	for record: Dictionary in get_in_stage(STAGE_CAR):
		record["stage"] = String(STAGE_DESK)
		ids.append(StationData.i(record["id"]))
	if not ids.is_empty():
		arrived_at_station.emit(ids)
	return ids


## A unit takes the man (30-90 real seconds). Returns the real seconds it will take, 0 when it cannot.
func send_unit(record_id: int) -> float:
	return _send([record_id], MODE_UNIT, _data["unit_seconds"])


## The prisoner van takes up to 6 men (2-3 real minutes).
func send_van(record_ids: Array[int]) -> float:
	return _send(record_ids.slice(0, StationData.i(_data["van_capacity"])), MODE_VAN, _data["van_seconds"])


func _send(record_ids: Array[int], mode: StringName, range_s: Array) -> float:
	var seconds: float = _rng.randf_range(StationData.f(range_s[0]), StationData.f(range_s[1]))
	var arrives: float = StationData.now_hours() + seconds / Constants.REAL_SECONDS_PER_GAME_HOUR
	var sent: bool = false
	for id: int in record_ids:
		var record: Dictionary = get_record(id)
		if record.is_empty() or str(record["stage"]) != String(STAGE_SCENE):
			continue
		record["stage"] = String(STAGE_TRANSIT)
		record["arrives_h"] = arrives
		sent = true
		transport_started.emit(id, mode, arrives)
	return seconds if sent else 0.0


# --- booking desk -------------------------------------------------------------------------------

## Charges the desk offers for a man: the right ones and others, always in the same order.
func get_charge_options(record: Dictionary) -> Array[String]:
	var options: Array[String] = StationData.texts(StationData.list(record["true_charges"]))
	var all: Array = _data["charges"]
	var index: int = StationData.i(record["look_seed"])
	while options.size() < 5:
		var other: String = str(all[index % all.size()])
		if not options.has(other):
			options.append(other)
		index += 1
	options.sort()
	return options


## Books a man. [param result]: "photo" 0-1, "prints" 0-1, "tagged" (item ids kept as evidence), "charge" (id).
## Returns {"score", "refused" (Davies refuses a charge with nothing behind it), "place"}.
func book(record_id: int, result: Dictionary, capacity: int) -> Dictionary:
	var record: Dictionary = get_record(record_id)
	if record.is_empty() or str(record["stage"]) != String(STAGE_DESK):
		return {}
	record["photo"] = clampf(StationData.f(result.get("photo", 0.0)), 0.0, 1.0)
	record["prints"] = clampf(StationData.f(result.get("prints", 0.0)), 0.0, 1.0)
	record["tagged"] = StationData.texts(StationData.list(result.get("tagged", [])))
	record["charge"] = str(result.get("charge", ""))
	record["booked_h"] = StationData.now_hours()
	record["score"] = compute_score(record)
	var place: StringName = STAGE_CELL if get_in_stage(STAGE_CELL).size() < capacity else STAGE_JAIL
	record["stage"] = String(place)
	booked.emit(record_id)
	if place == STAGE_JAIL:
		_start_jail_run([record_id])
	return {"score": StationData.i(record["score"]), "refused": not is_charge_supported(record), "place": place}


## Rafi does the paperwork (middle quality) for the men still at the desk.
func auto_book(record_id: int, capacity: int) -> Dictionary:
	var record: Dictionary = get_record(record_id)
	if record.is_empty():
		return {}
	var quality: float = StationData.f(_data["auto_booking_quality"])
	var tagged: Array[String] = []
	for item: Variant in StationData.list(record["items"]):
		if StationData.b(get_item(str(item)).get("evidence", false)) and tagged.is_empty():
			tagged.append(str(item))
	return book(record_id, {"photo": quality, "prints": quality, "tagged": tagged, "charge": str(StationData.list(record["true_charges"])[0])}, capacity)


## True when something in the record supports the chosen charge.
func is_charge_supported(record: Dictionary) -> bool:
	var charge: String = str(record["charge"])
	if charge == "":
		return false
	if StationData.list(record["true_charges"]).has(charge):
		return true
	for item: Variant in StationData.list(record["tagged"]):
		if StationData.list(get_item(str(item)).get("charges", [])).has(charge):
			return true
	return false


## How strong the record is for Davies, 0-100.
func compute_score(record: Dictionary) -> int:
	var score: int = SCORE_BASE
	score += SCORE_RIGHT_CHARGE if is_charge_supported(record) else SCORE_WRONG_CHARGE
	var items: int = 0
	for item: Variant in StationData.list(record["tagged"]):
		if StationData.b(get_item(str(item)).get("evidence", false)):
			items += SCORE_ITEM
		else:
			items -= roundi(float(SCORE_ITEM) * 0.5)
	score += clampi(items, -SCORE_ITEM, SCORE_ITEMS_MAX)
	score += SCORE_PHOTO if StationData.f(record["photo"]) >= GOOD_QUALITY else 0
	score += SCORE_PRINTS if StationData.f(record["prints"]) >= GOOD_QUALITY else 0
	score += SCORE_PRINTS if StationData.b(record["print_match"]) else 0
	score += SCORE_CLEAN if StationData.b(record["clean"]) else 0
	score += mini(StationData.list(record["evidence"]).size() * SCORE_EVIDENCE, SCORE_EVIDENCE_MAX)
	score += SCORE_CONFESSION if StationData.b(record["confessed"]) else 0
	return clampi(score, 0, 100)


## The interrogation of a man in the cells ended with a confession.
func set_confessed(record_id: int) -> void:
	var record: Dictionary = get_record(record_id)
	if not record.is_empty():
		record["confessed"] = true
		record["score"] = compute_score(record)
		record_changed.emit(record_id)


# --- clock --------------------------------------------------------------------------------------

## Units arrive, cars come back from the jail, men on bail return.
func tick(now_h: float) -> void:
	var arrived: Array[int] = []
	for record: Dictionary in records:
		if str(record["stage"]) == String(STAGE_TRANSIT) and now_h >= StationData.f(record["arrives_h"]):
			record["stage"] = String(STAGE_DESK)
			arrived.append(StationData.i(record["id"]))
	if not arrived.is_empty():
		arrived_at_station.emit(arrived)
	while not jail_runs.is_empty() and now_h >= jail_runs[0]:
		jail_runs.pop_front()
	for entry: Dictionary in returning.duplicate():
		if now_h >= StationData.f(entry["at_h"]):
			returning.erase(entry)
			suspect_returned.emit(StationData.i(entry["id"]))


## Midnight: the cells empty into the court (men still at the desk are booked by Rafi first).
func empty_cells(capacity: int) -> int:
	for record: Dictionary in get_in_stage(STAGE_DESK):
		auto_book(StationData.i(record["id"]), capacity)
	var moved: int = 0
	for record: Dictionary in records:
		if str(record["stage"]) in [String(STAGE_CELL), String(STAGE_JAIL)]:
			record["stage"] = String(STAGE_COURT)
			moved += 1
	return moved


## 09:00: Davies decides about everybody in court. Returns the verdicts.
func hold_court() -> Array[Dictionary]:
	var verdicts: Array[Dictionary] = []
	for record: Dictionary in get_in_stage(STAGE_COURT):
		record["score"] = compute_score(record)
		var charged: bool = StationData.i(record["score"]) >= StationData.i(_data["hold_min_score"]) or StationData.b(record["important"])
		record["stage"] = String(STAGE_CHARGED if charged else STAGE_BAIL)
		var verdict: Dictionary = {"id": StationData.i(record["id"]), "charged": charged, "score": StationData.i(record["score"]), "reason_key": _verdict_reason(record, charged)}
		verdicts.append(verdict)
		if not charged and str(record["name_key"]) == "" and _rng.randf() < StationData.f(_data["bail_return_chance"]):
			var days: Array = _data["bail_return_days"]
			returning.append({"id": StationData.i(record["id"]), "at_h": StationData.now_hours() + float(_rng.randi_range(StationData.i(days[0]), StationData.i(days[1]))) * StationData.HOURS_PER_DAY})
		verdict_given.emit(verdict)
	return verdicts


## Cars away on the way to the central jail.
func get_cars_away() -> int:
	return jail_runs.size()


func get_state() -> Dictionary:
	return {"records": records.duplicate(true), "jail_runs": jail_runs.duplicate(), "returning": returning.duplicate(true), "next_id": _next_id}


func apply_state(state: Dictionary) -> void:
	records.clear()
	for row: Variant in StationData.list(state.get("records", [])):
		var record: Dictionary = StationData.dict(row).duplicate(true)
		for field: String in ["id", "look_seed", "first", "last", "age", "alibi", "district", "score"]:
			record[field] = StationData.i(record.get(field, 0))
		records.append(record)
	jail_runs.clear()
	for at: Variant in StationData.list(state.get("jail_runs", [])):
		jail_runs.append(StationData.f(at))
	returning.clear()
	for row: Variant in StationData.list(state.get("returning", [])):
		returning.append(StationData.dict(row).duplicate())
	_next_id = StationData.i(state.get("next_id", records.size() + 1))


func _start_jail_run(record_ids: Array[int]) -> void:
	jail_runs.append(StationData.now_hours() + StationData.f(_data["jail_run_hours"]))
	jail_runs.sort()
	sent_to_jail.emit(record_ids)


## What a man with these charges carries: things that prove them and ordinary things.
func _make_items(charges: Array[String]) -> Array[String]:
	var proof: Array[String] = []
	var plain: Array[String] = []
	var table: Dictionary = _data["items"]
	for id: Variant in table:
		var item: Dictionary = table[id]
		if not StationData.b(item["evidence"]):
			plain.append(str(id))
			continue
		for charge: String in charges:
			if StationData.list(item["charges"]).has(charge):
				proof.append(str(id))
				break
	var result: Array[String] = []
	for _n: int in mini(_rng.randi_range(1, 2), proof.size()):
		result.append(_take_random(proof))
	for _n: int in _rng.randi_range(2, 3):
		result.append(_take_random(plain))
	result.sort()
	return result


func _take_random(from: Array[String]) -> String:
	return from.pop_at(_rng.randi_range(0, from.size() - 1))


func _verdict_reason(record: Dictionary, charged: bool) -> String:
	if charged:
		if StationData.b(record["confessed"]):
			return "VERDICT_CONFESSED"
		return "VERDICT_STRONG" if StationData.i(record["score"]) >= 75 else "VERDICT_ENOUGH"
	if not is_charge_supported(record):
		return "VERDICT_WRONG_CHARGE"
	return "VERDICT_NO_ITEMS" if StationData.list(record["tagged"]).is_empty() else "VERDICT_WEAK"

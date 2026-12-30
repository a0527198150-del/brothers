class_name PlateChecker
extends Node
## Plate checks (partA): Z in a police car looks at the car ahead (25 m), driving right behind one for 2 s does it
## by itself, and "בדוק לוחית" by radio on a marked car asks Shalom. The answer comes after a second in the car, after
## three on the radio (two with the better radio).

signal check_started(contact: VehicleRadar.Contact)
## The answer is in: record = {plate, result, owner, family, vehicle, last_seen?}, by_radio.
signal checked(record: Dictionary, vehicle_id: StringName, by_radio: bool)
## Z with nothing in front.
signal nothing_ahead

const LOOK_ANGLE_DEG: float = 24.0
const AUTO_ANGLE_DEG: float = 9.0
const UPGRADED_RADIO: StringName = &"radio_upgrade"
const SCAN_S: float = 0.2

var tuning: ChaseTuning = null
var lead_getter: Callable = Callable()
var district_getter: Callable = Callable()
## True while the police car's keys work (not under the tablet).
var keys_enabled: bool = true
## Waiting answers: {contact, left, radio}.
var pending: Array[Dictionary] = []
## Plates already answered in this patrol (no automatic second check).
var done: Dictionary[String, bool] = {}
var last_record: Dictionary = {}
var _auto_plate: String = ""
var _auto_s: float = 0.0
var _scan_s: float = 0.0


func _ready() -> void:
	if tuning == null:
		tuning = ChaseTuning.get_default()
	RadioSystem.command_issued.connect(_on_command)


## The player's police car while he drives one, else null.
func get_car() -> DrivableVehicle:
	var lead: DrivableVehicle = lead_getter.call() as DrivableVehicle if lead_getter.is_valid() else null
	return lead if is_instance_valid(lead) and lead.spec.is_police() else null


func _process(delta: float) -> void:
	for i: int in range(pending.size() - 1, -1, -1):
		var entry: Dictionary = pending[i]
		entry["left"] = float(entry["left"]) - delta
		if float(entry["left"]) <= 0.0:
			pending.remove_at(i)
			_answer(entry)
	var car: DrivableVehicle = get_car()
	if car == null or not keys_enabled:
		_auto_s = 0.0
		return
	if Input.is_action_just_pressed(&"plate_check"):
		check_ahead()
	_scan_s -= delta
	if _scan_s <= 0.0:
		_scan_s = SCAN_S
		_auto_check(car, SCAN_S)


## Checks the car in front of the player's car (Z). False when there is none.
func check_ahead() -> bool:
	var car: DrivableVehicle = get_car()
	if car == null:
		return false
	var contact: VehicleRadar.Contact = VehicleRadar.ahead(get_tree(), car, tuning.plate_reach_m, LOOK_ANGLE_DEG)
	if contact == null:
		nothing_ahead.emit()
		return false
	ask(contact, tuning.plate_time_s, false)
	return true


## Driving close behind the same car for two seconds checks it by itself, once.
func _auto_check(car: DrivableVehicle, delta: float) -> void:
	var contact: VehicleRadar.Contact = VehicleRadar.ahead(get_tree(), car, tuning.plate_reach_m, AUTO_ANGLE_DEG)
	if contact == null or done.has(contact.plate) or contact.forward.dot(car.global_basis.z) < 0.8:
		_auto_plate = ""
		_auto_s = 0.0
		return
	if contact.plate != _auto_plate:
		_auto_plate = contact.plate
		_auto_s = 0.0
	_auto_s += delta
	if _auto_s >= tuning.plate_auto_s:
		_auto_s = 0.0
		ask(contact, tuning.plate_time_s, false)


## Starts a check of [param contact] that is answered after [param wait_s].
func ask(contact: VehicleRadar.Contact, wait_s: float, by_radio: bool) -> void:
	for entry: Dictionary in pending:
		if (entry["contact"] as VehicleRadar.Contact).plate == contact.plate:
			return
	done[contact.plate] = true
	pending.append({"contact": contact, "left": wait_s, "radio": by_radio})
	check_started.emit(contact)


## The record of a vehicle, at once (missions, traffic stops).
func look_up(contact: VehicleRadar.Contact) -> Dictionary:
	var district: int = int(district_getter.call()) if district_getter.is_valid() else 0
	return PlateRegistry.get_shared().check(contact.plate, contact.kind, contact.type, district, contact.wanted)


func _answer(entry: Dictionary) -> void:
	var contact: VehicleRadar.Contact = entry["contact"]
	var record: Dictionary = look_up(contact).duplicate()
	record["vehicle"] = contact.type
	var car: DrivableVehicle = get_car()
	if car != null and car.upgrades.has(&"car_computer"):
		record["last_seen"] = _last_seen(contact)
	last_record = record
	if bool(entry["radio"]):
		RadioSystem.say(&"dispatch", "PLATE_RADIO_" + String(record["result"]).to_upper(), RadioSystem.PRIORITY_URGENT, {
				"plate": contact.plate, "owner": record["owner"], "family": tr("PLATE_FAMILY_" + String(record["family"]).to_upper())
				if StringName(str(record["family"])) != &"" else ""})
	if PlateRegistry.is_offence(record):
		CameraSystem.add_wanted_plate(contact.plate)
	MissionManager.report_event(&"plate_checked", contact.id)
	checked.emit(record, contact.id, bool(entry["radio"]))


## Street where the car is or was seen last (the car computer).
func _last_seen(contact: VehicleRadar.Contact) -> String:
	var network: RoadNetwork = RoadNetwork.get_active()
	return network.street_name(network.street_at(contact.position)) if network != null else ""


func _on_command(_recipient: StringName, command: StringName, mark_index: int) -> void:
	if command != &"plate_check":
		return
	var mark: Dictionary = RadioSystem.get_mark(mark_index)
	var contact: VehicleRadar.Contact = VehicleRadar.find(get_tree(), StringName(str(mark.get("target_id", ""))))
	if contact == null:
		RadioSystem.say(&"dispatch", "PLATE_RADIO_GONE", RadioSystem.PRIORITY_NORMAL)
		return
	ask(contact, tuning.plate_radio_fast_s if EconomySystem.owns(UPGRADED_RADIO) else tuning.plate_radio_s, true)

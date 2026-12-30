class_name PlateRegistry
extends RefCounted
## What dispatch knows about a licence plate (partE §5.9): owner, colour and model, and whether it is stolen or
## wanted. The answer for a plate is always the same (drawn from the plate itself), unless the city says more.

const STATUS_CLEAN: StringName = &"clean"
const STATUS_STOLEN: StringName = &"stolen"
const STATUS_WANTED: StringName = &"wanted"
const RADIO_SECONDS: float = 3.0
const RADIO_SECONDS_UPGRADED: float = 2.0
const CAR_SECONDS: float = 1.0
const KEEP_CHECKS: int = 30
const OWNER_FIRST: int = 24
const OWNER_LAST: int = 24
const VEHICLE_KINDS: int = 5

## Plates known to be stolen (street crimes, spies, traffic): plate -> true.
var stolen: Array[String] = []
## Newest first: {"plate", "status", "owner_first", "owner_last", "vehicle_key", "case", "day", "hour", "camera"}.
var checks: Array[Dictionary] = []


## A plate in the city's format (the traffic system's, when it is loaded).
static func make_plate(rng: RandomNumberGenerator) -> String:
	return TrafficManager.make_plate(rng)


## Looks a plate up. [param criminal] = the traffic system knows this car belongs to a gang.
func look_up(plate: String, criminal: bool = false, camera_id: StringName = &"") -> Dictionary:
	var seed_value: int = absi(hash(plate))
	var status: StringName = STATUS_CLEAN
	if CameraSystem.wanted_plates.has(plate):
		status = STATUS_WANTED
	elif stolen.has(plate) or criminal:
		status = STATUS_STOLEN
	var result: Dictionary = {
		"plate": plate, "status": String(status), "owner_first": seed_value % OWNER_FIRST + 1, "owner_last": floori(seed_value / 31.0) % OWNER_LAST + 1,
		"vehicle_key": "WITNESS_VEHICLE_%d" % (floori(seed_value / 97.0) % VEHICLE_KINDS + 1), "day": TimeWeather.day, "hour": TimeWeather.hour, "camera": String(camera_id),
	}
	checks.push_front(result)
	if checks.size() > KEEP_CHECKS:
		checks.resize(KEEP_CHECKS)
	return result


## Translated answer of dispatch.
static func get_answer_text(result: Dictionary) -> String:
	return StationData.text("PLATE_ANSWER_" + str(result["status"]).to_upper()).format({
		"plate": TabletText.ltr(str(result["plate"])), "vehicle": StationData.text(str(result["vehicle_key"])),
		"owner": "%s %s" % [StationData.text("SUSPECT_FIRST_%d" % StationData.i(result["owner_first"])), StationData.text("SUSPECT_LAST_%d" % StationData.i(result["owner_last"]))]})


## Real seconds until dispatch answers on foot (3, 2 with the upgraded radio) or in the car (1).
static func get_answer_seconds(in_car: bool) -> float:
	if in_car:
		return CAR_SECONDS
	return RADIO_SECONDS_UPGRADED if EconomySystem.owns(&"radio_upgrade") else RADIO_SECONDS


func report_stolen(plate: String) -> void:
	if plate != "" and not stolen.has(plate):
		stolen.append(plate)


func get_state() -> Dictionary:
	return {"stolen": stolen.duplicate(), "checks": checks.duplicate(true)}


func apply_state(state: Dictionary) -> void:
	stolen = StationData.texts(StationData.list(state.get("stolen", [])))
	checks.clear()
	for row: Variant in StationData.list(state.get("checks", [])):
		checks.append(StationData.dict(row).duplicate())

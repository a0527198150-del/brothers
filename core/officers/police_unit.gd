class_name PoliceUnit
extends RefCounted
## A unit with a call sign (partD "unit types"): patrol car, motorcycle, K9, detectives, special unit, boat, helicopter
## or drone operator; its officers, vehicle, home district, state, position and task. Data only; UnitSim moves it.

signal state_changed(unit: PoliceUnit)

const STATE_STATION: StringName = &"station"
const STATE_PATROL: StringName = &"patrol"
const STATE_EN_ROUTE: StringName = &"en_route"
const STATE_ON_SCENE: StringName = &"on_scene"
const STATE_TRANSPORT: StringName = &"transport"
const STATE_RETURNING: StringName = &"returning"
const STATE_HOLD: StringName = &"hold"
const STATE_FOLLOW: StringName = &"follow"
const STATE_OUT: StringName = &"out"
const STATES: Array[StringName] = [STATE_STATION, STATE_PATROL, STATE_EN_ROUTE, STATE_ON_SCENE, STATE_TRANSPORT,
		STATE_RETURNING, STATE_HOLD, STATE_FOLLOW, STATE_OUT]
const NO_DISTRICT: int = -1

var id: StringName = &""
var kind: StringName = OfficerConfig.KIND_PATROL
var number: int = 11
var officer_ids: Array[int] = []
var vehicle: StringName = OfficerConfig.VEHICLE_LOANER
var home_district: int = NO_DISTRICT
var state: StringName = STATE_STATION
var position: Vector3 = Vector3.ZERO
var heading: float = 0.0
## Hours of the present shift, and whether the crew asked for a rest already.
var shift_hours: float = 0.0
var asked_rest: bool = false
## Rests until the energy is back, then goes out again by itself (home district).
var resting: bool = false
## Task now (null = nothing to do).
var task: UnitTask = null
var siren: bool = false
## Prisoners in the car (suspect ids or counts).
var prisoners: int = 0
var hold_fire: bool = false
## Repair stages of the car (0 fine). 10% of the price each.
var damage: int = 0
## Station equipment in the car (item ids of OfficerConfig.kit_effects).
var kit: Array[StringName] = []
var arrests: int = 0
## Set while the unit can't move (slid into a pole): real seconds.
var stuck_s: float = 0.0
## Units that belong to a mission squad are not sent anywhere else.
var squad: StringName = &""
## Lent by the district HQ for one operation (not saved).
var loaned: bool = false

## Runtime only: the route and the visible node of UnitSim.
var route: UnitRoute = null
var route_offset: float = 0.0
var speed: float = 0.0


## Text of the call sign, e.g. "patrol 12".
func get_call_sign() -> String:
	return String(TranslationServer.translate(get_sign_key())).format({"n": number})


func get_sign_key() -> String:
	return str(OfficerConfig.shared().kind_row(kind).get("sign_key", "OFF_SIGN_PATROL"))


func set_state(new_state: StringName) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(self)


## Free for a new order: has a crew that works, is not on a call / order / squad.
func is_free() -> bool:
	return state != STATE_OUT and squad == &"" and stuck_s <= 0.0 and (task == null or task.is_routine()) and not resting


## Free seats for prisoners.
func get_free_seats() -> int:
	var cfg: OfficerConfig = OfficerConfig.shared()
	var seats: int = int(cfg.vehicle_seats.get(vehicle, int(cfg.kind_row(kind).get("seats", 0))))
	return maxi(seats - prisoners, 0)


## Sum of [param effect] of what it carries (&"safety", &"arrest", &"evidence", &"search").
func get_kit_bonus(effect: StringName) -> float:
	var sum: float = 0.0
	for item: StringName in kit:
		sum += float((OfficerConfig.shared().kit_effects.get(item, {}) as Dictionary).get(effect, 0.0))
	return sum


func get_state() -> Dictionary:
	return {
		"kit": kit.map(func(item: StringName) -> String: return String(item)),
		"id": String(id), "kind": String(kind), "number": number, "officers": officer_ids.duplicate(), "vehicle": String(vehicle),
		"home": home_district, "state": String(state), "at": [position.x, position.y, position.z], "heading": heading,
		"shift": shift_hours, "asked": asked_rest, "resting": resting, "task": task.get_state() if task != null else {},
		"prisoners": prisoners, "damage": damage, "arrests": arrests,
	}


static func from_state(data: Dictionary) -> PoliceUnit:
	var unit: PoliceUnit = PoliceUnit.new()
	unit.id = StringName(str(data.get("id", "")))
	unit.kind = StringName(str(data.get("kind", "patrol")))
	unit.number = int(data.get("number", 11))
	for item: Variant in data.get("officers", []) as Array:
		unit.officer_ids.append(int(item))
	unit.vehicle = StringName(str(data.get("vehicle", OfficerConfig.VEHICLE_LOANER)))
	unit.home_district = int(data.get("home", NO_DISTRICT))
	for item: Variant in data.get("kit", []) as Array:
		if OfficerConfig.shared().kit_effects.has(StringName(str(item))):
			unit.kit.append(StringName(str(item)))
	unit.state = StringName(str(data.get("state", "station")))
	if not STATES.has(unit.state):
		unit.state = STATE_STATION
	var at: Array = data.get("at", [0.0, 0.0, 0.0]) as Array
	if at.size() == 3:
		unit.position = Vector3(float(at[0]), float(at[1]), float(at[2]))
	unit.heading = float(data.get("heading", 0.0))
	unit.shift_hours = float(data.get("shift", 0.0))
	unit.asked_rest = bool(data.get("asked", false))
	unit.resting = bool(data.get("resting", false))
	var task_state: Dictionary = data.get("task", {}) as Dictionary
	if not task_state.is_empty() and UnitTask.KEPT_KINDS.has(StringName(str(task_state.get("kind", "")))):
		unit.task = UnitTask.from_state(task_state)
	unit.prisoners = int(data.get("prisoners", 0))
	unit.damage = int(data.get("damage", 0))
	unit.arrests = int(data.get("arrests", 0))
	return unit

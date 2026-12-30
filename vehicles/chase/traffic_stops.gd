class_name TrafficStops
extends Node
## Stopping cars (partA): lights on right behind a car for a moment and its driver decides - an honest man pulls
## over, a criminal by the table of his kind: stops, flees or rams. At a stopped car the player walks to the
## driver's window (E) and chooses: let him go, a ticket, look into the car, or arrest.

signal stop_started(vehicle: DrivableVehicle)
## The car stands at the side; the player can walk up.
signal stopped(vehicle: DrivableVehicle)
signal fled(vehicle: DrivableVehicle, rams: bool)
## The player talks to the driver: the panel shows get_talk_info().
signal talk_opened(info: Dictionary)
signal talk_closed
## {choice, right, text_key, vehicle}
signal resolved(outcome: Dictionary)

enum Choice { RELEASE, TICKET, SEARCH, ARREST }

const GROUP: StringName = &"traffic_stops"
const VIOLATIONS: Array[StringName] = [&"lamp", &"license", &"belt", &"phone", &"speed"]
const FINDS: Dictionary[StringName, StringName] = {
	CriminalCars.STOLEN: &"tools", CriminalCars.GANG: &"weapon", CriminalCars.SMUGGLER: &"goods", CriminalCars.COUNTERFEIT: &"money",
	CriminalCars.GETAWAY: &"loot"}
const TICK_S: float = 0.1
const DOOR_RANGE_M: float = 1.9
const LOOK_ANGLE_DEG: float = 14.0


## The stop that is going on.
class Stop:
	var vehicle: DrivableVehicle = null
	var kind: StringName = &""
	var decision: StringName = CriminalCars.DECIDE_STOP
	var record: Dictionary = {}
	## What an honest driver did wrong (&"" = nothing), a criminal's find in the trunk.
	var violation: StringName = &""
	var find: StringName = &""
	var searched: bool = false
	var standing: bool = false
	var talking: bool = false
	var bails: bool = false
	var door: Interactable = null
	var behaviour: PullOverBehaviour = null


var tuning: ChaseTuning = null
var chase: ChaseDirector = null
var plates: PlateChecker = null
var lead_getter: Callable = Callable()
var district_getter: Callable = Callable()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var current: Stop = null
## Off in missions that do not want stops.
var enabled: bool = true
var _tick: float = 0.0
var _lock_id: StringName = &""
var _lock_s: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	if tuning == null:
		tuning = ChaseTuning.get_default()
	rng.randomize()


static func find(tree: SceneTree) -> TrafficStops:
	return tree.get_first_node_in_group(GROUP) as TrafficStops


func _lead() -> Node3D:
	var lead: Node3D = lead_getter.call() as Node3D if lead_getter.is_valid() else null
	return lead if is_instance_valid(lead) else null


func _physics_process(delta: float) -> void:
	_tick += delta
	if _tick < TICK_S:
		return
	step(_tick)
	_tick = 0.0


## One check (tests call it with their own time).
func step(delta: float) -> void:
	if current != null:
		_watch_stop()
		return
	if not enabled or (chase != null and chase.is_active()):
		return
	var car: DrivableVehicle = _lead() as DrivableVehicle
	if car == null or not car.spec.is_police() or not car.is_siren_on():
		_lock_s = 0.0
		return
	var contact: VehicleRadar.Contact = VehicleRadar.ahead(get_tree(), car, tuning.stop_reach_m, LOOK_ANGLE_DEG)
	if contact == null or contact.forward.dot(car.global_basis.z) < 0.75 or (contact.vehicle != null and contact.vehicle.spec.is_police()):
		_lock_s = 0.0
		return
	if contact.id != _lock_id:
		_lock_id = contact.id
		_lock_s = 0.0
	# A slow approach behind him means him; rushing past does not.
	if car.get_speed_mps() < contact.speed + 9.0:
		_lock_s += delta
	if _lock_s >= tuning.stop_lock_s:
		_lock_s = 0.0
		begin(contact)


## Stops the car of [param contact] (or it flees). [param forced] = the driver's decision (missions, tests).
func begin(contact: VehicleRadar.Contact, forced: StringName = &"") -> Stop:
	var vehicle: DrivableVehicle = contact.vehicle
	if vehicle == null:
		vehicle = contact.traffic.take_over(contact.car)
	if vehicle == null:
		return null
	var stop: Stop = Stop.new()
	stop.vehicle = vehicle
	stop.kind = contact.kind
	stop.record = plates.look_up(contact) if plates != null else PlateRegistry.get_shared().check(contact.plate, contact.kind)
	if stop.kind != &"":
		stop.decision = CriminalCars.decide(rng, stop.kind, CrimeSystem.get_crime(_district()))
		stop.find = FINDS.get(stop.kind, &"tools")
		stop.bails = rng.randf() < tuning.stop_bail_chance
	elif rng.randf() < tuning.violation_chance:
		stop.violation = VIOLATIONS[rng.randi_range(0, VIOLATIONS.size() - 1)]
	if forced != &"":
		stop.decision = forced
	stop_started.emit(vehicle)
	if stop.decision != CriminalCars.DECIDE_STOP:
		var rams: bool = stop.decision == CriminalCars.DECIDE_RAM
		fled.emit(vehicle, rams)
		MissionManager.report_event(&"car_fled", vehicle.get_vehicle_id())
		if chase != null:
			chase.start(vehicle, {"kind": stop.kind, "rams": rams})
		return stop
	current = stop
	var driver: RoadDriver = RoadDriver.of(vehicle)
	if driver == null:
		driver = RoadDriver.hire(vehicle, DriverProfile.make(DriverProfile.CAREFUL))
	stop.behaviour = driver.pull_over()
	return stop


func _district() -> int:
	return int(district_getter.call()) if district_getter.is_valid() else 0


func _watch_stop() -> void:
	if not is_instance_valid(current.vehicle):
		_close()
		return
	var lead: Node3D = _lead()
	var away: float = lead.global_position.distance_to(current.vehicle.global_position) if lead != null else 0.0
	if away > tuning.stop_leave_m:
		# The police drove on: so does he.
		_drive_on()
		return
	if not current.standing and current.behaviour != null and current.behaviour.in_place:
		current.standing = true
		_add_door()
		RadioSystem.say(&"nesher_1", "STOP_RADIO", RadioSystem.PRIORITY_NORMAL, {"plate": current.vehicle.plate})
		MissionManager.report_event(&"car_stopped", current.vehicle.get_vehicle_id())
		stopped.emit(current.vehicle)
	if current.standing and current.bails and not current.talking and not (lead is DrivableVehicle) and away < 7.0:
		# He waited until the officer was on foot, and runs.
		var vehicle: DrivableVehicle = current.vehicle
		var kind: StringName = current.kind
		_close()
		if chase != null:
			chase.empty_car(vehicle, {"kind": kind, "surrender": 0.0}, 0.9)


func _add_door() -> void:
	var seat: Vector3 = current.vehicle.spec.seats[0]
	var door: Interactable = Interactable.new()
	door.name = "StopDoor"
	door.kind = Interactable.KIND_TALK
	door.prompt_key = "STOP_PROMPT_TALK"
	door.range_m = DOOR_RANGE_M
	door.target = current.vehicle
	current.vehicle.add_child(door)
	door.position = Vector3(current.vehicle.spec.width * 0.5 + 0.35, 1.0, seat.z)
	door.interaction_completed.connect(func(_actor: Node) -> void: open_talk())
	current.door = door


## The driver rolls the window down: papers, and the player's choices.
func open_talk() -> void:
	if current == null or not current.standing or current.talking:
		return
	current.talking = true
	if plates != null:
		current.record = plates.look_up(VehicleRadar.of_vehicle(current.vehicle))
	RadioSystem.say(&"driver", "STOP_DRIVER_HELLO_%d" % rng.randi_range(1, 4) if current.kind == &"" else "STOP_DRIVER_NERVOUS_%d" % rng.randi_range(1, 3),
			RadioSystem.PRIORITY_NORMAL, {}, RadioSystem.CHANNEL_VOICE)
	talk_opened.emit(get_talk_info())


## Everything the panel shows.
func get_talk_info() -> Dictionary:
	if current == null:
		return {}
	return {"vehicle_key": current.vehicle.spec.name_key, "plate": current.vehicle.plate, "owner": current.record.get("owner", ""),
			"result": current.record.get("result", CriminalCars.PLATE_CLEAN), "family": current.record.get("family", &""),
			"violation": current.violation, "searched": current.searched, "find": current.find if current.searched else &"", "nervous": current.kind != &""}


## The player's decision. Returns the outcome (also resolved()).
func choose(choice: Choice) -> Dictionary:
	if current == null:
		return {}
	var outcome: Dictionary = judge(choice, current.kind, current.record, current.violation, current.find, current.searched)
	outcome["vehicle"] = current.vehicle
	outcome["choice"] = choice
	if choice == Choice.SEARCH:
		current.searched = true
		resolved.emit(outcome)
		talk_opened.emit(get_talk_info())
		return outcome
	if float(outcome["trust"]) != 0.0:
		CrimeSystem.change_trust(_district(), float(outcome["trust"]))
	var vehicle: DrivableVehicle = current.vehicle
	var kind: StringName = current.kind
	MissionManager.report_event(&"traffic_stop_done", vehicle.get_vehicle_id())
	if choice == Choice.ARREST and bool(outcome["right"]):
		_close()
		if chase != null:
			chase.empty_car(vehicle, {"kind": kind, "surrender": 1.0}, 0.0)
			CrimeSystem.apply_event(_district(), &"criminal_car_stopped", 0.0, true)
	else:
		_drive_on()
	RadioSystem.say(&"nesher_1" if choice == Choice.ARREST and bool(outcome["right"]) else &"driver", str(outcome["text_key"]),
			RadioSystem.PRIORITY_NORMAL, {}, RadioSystem.CHANNEL_VOICE)
	resolved.emit(outcome)
	return outcome


## The rules of a stop, without any world: was the choice right, trust, what is said.
func judge(choice: Choice, kind: StringName, record: Dictionary, violation: StringName, _find: StringName, searched: bool) -> Dictionary:
	var guilty: bool = kind != &""
	var known: bool = PlateRegistry.is_offence(record) or (searched and guilty)
	match choice:
		Choice.RELEASE:
			return {"right": not known, "trust": 0.0, "text_key": "STOP_SAY_THANKS" if not guilty else "STOP_SAY_RELIEF"}
		Choice.TICKET:
			var fair: bool = violation != &"" or guilty
			return {"right": fair, "trust": tuning.ticket_trust_right if fair else tuning.ticket_trust_wrong,
					"text_key": "STOP_SAY_TICKET_FAIR" if fair else "STOP_SAY_TICKET_UNFAIR"}
		Choice.SEARCH:
			return {"right": guilty, "trust": 0.0, "text_key": "STOP_FOUND" if guilty else "STOP_FOUND_NOTHING"}
	return {"right": known, "trust": 0.0 if known else tuning.arrest_trust_wrong,
			"text_key": "STOP_SAY_ARREST" if known else "STOP_SAY_NO_REASON"}


## Closes the panel without a decision (Esc): the driver keeps waiting.
func close_talk() -> void:
	if current != null and current.talking:
		current.talking = false
		talk_closed.emit()


func _drive_on() -> void:
	var stop: Stop = current
	_close()
	if stop != null and is_instance_valid(stop.vehicle):
		var driver: RoadDriver = RoadDriver.of(stop.vehicle)
		if stop.behaviour != null and driver != null:
			stop.behaviour.release(driver)


func _close() -> void:
	var stop: Stop = current
	current = null
	if stop == null:
		return
	if stop.talking:
		talk_closed.emit()
	if stop.door != null and is_instance_valid(stop.door):
		stop.door.queue_free()

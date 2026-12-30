class_name ArrestFlow
extends Node
## From the handcuffs on the street to the bench in the station (partE §4): every suspect who is arrested anywhere in
## the world opens a record in the booking office; the rear door of the player's car, a unit or time decide how he
## gets there. Works for every Suspect (calls, street crimes, hot spots, missions).
##
## A mission may say who he is in the spawn config: "arrest_info": {"name_key", "charges", "items", "interrogation",
## "important", "evidence"}.

const SCAN_S: float = 0.5
const META: StringName = &"station_arrest_flow"
## The car counts as "at the station" within this distance, below this speed.
const DELIVER_M: float = 34.0
const DELIVER_KMH: float = 18.0
## A cuffed man nobody takes is picked up by a unit after this time, or when the player is this far.
const PICKUP_AFTER_S: float = 150.0
const PICKUP_FAR_M: float = 70.0
const UNIT_NEAR_M: float = 60.0
const UNIT_LIMIT_S: float = 300.0
const DISTRICT_ANY: int = 0

var link: StationLink = null
## record id -> the man in the world (while he is there).
var men: Dictionary[int, Node3D] = {}

var _scan_left_s: float = 0.0
## record id -> seconds he has been waiting on the street.
var _waiting_s: Dictionary[int, float] = {}
## record id -> dispatch call id.
var _calls: Dictionary[int, int] = {}
var _mission_records: Array[int] = []
var _dispatch: Node = null


func setup(station_link: StationLink) -> void:
	link = station_link
	MissionManager.mission_started.connect(func(_id: StringName) -> void: _mission_records.clear())
	MissionManager.mission_result_ready.connect(_on_mission_result)
	StationOps.booking.arrived_at_station.connect(_on_arrived)
	# Men who were on the street or in the car when the game was saved: a unit brings them in.
	for record: Dictionary in StationOps.booking.get_in_stage(BookingOffice.STAGE_SCENE):
		StationOps.booking.send_unit(StationData.i(record["id"]))


func _process(delta: float) -> void:
	_scan_left_s -= delta
	if _scan_left_s > 0.0:
		return
	_scan_left_s = SCAN_S
	step(SCAN_S)


## Finds new suspects, watches the waiting ones and the arrival at the station.
func step(delta: float) -> void:
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		if node is Suspect and not node.has_meta(META):
			watch(node as Suspect)
	_find_dispatch()
	_check_waiting(delta)
	_check_delivery()


## Follows one suspect from now on.
func watch(suspect: Suspect) -> void:
	suspect.set_meta(META, 0)
	suspect.arrested.connect(_on_arrested)
	suspect.searched.connect(_on_searched)
	suspect.loaded_in_vehicle.connect(_on_loaded)


## Record id of a suspect (0 = he is not arrested).
static func get_record_of(suspect: Node) -> int:
	return int(suspect.get_meta(META, 0))


func _on_arrested(suspect: Suspect) -> void:
	if get_record_of(suspect) > 0:
		return
	var config: Dictionary = suspect.config
	var info: Dictionary = {}
	if config.get("arrest_info") is Dictionary:
		info = (config["arrest_info"] as Dictionary).duplicate(true)
	if not info.has("look_seed"):
		info["look_seed"] = StationData.i(config.get("look_seed", 0))
	info["suspect_id"] = String(suspect.suspect_id)
	info["armed"] = StationData.b(config.get("armed", false))
	if not info.has("district"):
		info["district"] = _district_of(suspect)
	var call_id: int = StationData.i(config.get("call_id", 0))
	if not info.has("call"):
		info["call"] = _call_type(call_id, config)
	var record_id: int = StationOps.booking.add_arrest(info)
	suspect.set_meta(META, record_id)
	men[record_id] = suspect
	_waiting_s[record_id] = 0.0
	if call_id > 0:
		_calls[record_id] = call_id
	if MissionManager.has_active_mission():
		_mission_records.append(record_id)
	suspect.tree_exiting.connect(_on_man_gone.bind(record_id))
	StationOps.notice.emit("NOTICE_ARREST", {"name": StationOps.booking.get_display_name(StationOps.booking.get_record(record_id))})


func _district_of(suspect: Node3D) -> int:
	var home: int = StationData.i(suspect.get(&"config").get("home_district", -1))
	var here: int = CityPlan.district_at(suspect.global_position)
	return here if here >= 0 else maxi(home, DISTRICT_ANY)


## The kind of call for the charge table of data/cases/bookings.json.
func _call_type(call_id: int, config: Dictionary) -> String:
	if call_id > 0 and is_instance_valid(_dispatch):
		var active: DispatchCall = _dispatch.get(&"active_call") as DispatchCall
		if active != null and active.id == call_id:
			return String(active.get_type_id())
	return str(config.get("call_type", "street_crime"))


func _on_searched(suspect: Suspect, items: Array) -> void:
	var record_id: int = get_record_of(suspect)
	if record_id > 0:
		StationOps.booking.set_items(record_id, items)
		var record: Dictionary = StationOps.booking.get_record(record_id)
		var names: PackedStringArray = PackedStringArray()
		for item: Variant in StationData.list(record["items"]):
			names.append(tr(str(StationOps.booking.get_item(str(item))["name_key"])))
		StationOps.notice.emit("NOTICE_SEARCHED", {"items": ", ".join(names)})


func _on_loaded(suspect: Suspect, vehicle: Node3D) -> void:
	var record_id: int = get_record_of(suspect)
	if record_id <= 0:
		return
	_waiting_s.erase(record_id)
	if is_player_vehicle(vehicle):
		StationOps.booking.load_in_car(record_id)
	else:
		StationOps.booking.send_unit(record_id)


## The car of the player (he sits in it, or it is the one he came with).
func is_player_vehicle(vehicle: Node3D) -> bool:
	if vehicle == null:
		return false
	return vehicle == link.get_vehicle() or (is_instance_valid(link.world) and vehicle == link.world.get(&"car"))


## A cuffed man left the world without a car (the call was closed, the street was unloaded): a unit has him.
func _on_man_gone(record_id: int) -> void:
	men.erase(record_id)
	_waiting_s.erase(record_id)
	if str(StationOps.booking.get_record(record_id).get("stage", "")) == String(BookingOffice.STAGE_SCENE):
		StationOps.booking.send_unit(record_id)


func _check_waiting(delta: float) -> void:
	for record_id: int in _waiting_s.keys():
		var man: Node3D = men.get(record_id, null)
		if not is_instance_valid(man):
			continue
		_waiting_s[record_id] += delta
		var far: bool = man.global_position.distance_to(link.get_player_position()) > PICKUP_FAR_M
		if not far and _waiting_s[record_id] < PICKUP_AFTER_S:
			continue
		if man is Suspect and (man as Suspect).mode == Suspect.Mode.ESCORTED:
			continue
		if _waiting_s[record_id] < UNIT_LIMIT_S and _is_unit_busy_with(man):
			continue
		if not far:
			# In front of the player's eyes nobody disappears: he waits until the player turns away.
			var eye: Camera3D = get_viewport().get_camera_3d()
			if eye != null and eye.is_position_in_frustum(man.global_position):
				continue
		send_unit(record_id)


## A real unit (officers area) works on this man or beside him: it takes him itself.
func _is_unit_busy_with(man: Node3D) -> bool:
	var office: OfficerWorld = OfficerWorld.find(get_tree())
	if office == null:
		return false
	for unit: PoliceUnit in office.sim.force.units:
		if unit.task != null and (unit.task.get_target() == man or unit.position.distance_to(man.global_position) < UNIT_NEAR_M):
			return true
	return false


## A unit takes a man from the street (radio command, or he waited too long).
func send_unit(record_id: int) -> void:
	_waiting_s.erase(record_id)
	if StationOps.booking.send_unit(record_id) > 0.0:
		RadioSystem.say(&"dispatch", "RADIO_UNIT_TAKES_HIM", RadioSystem.PRIORITY_CHATTER)
	var man: Node3D = men.get(record_id, null)
	if is_instance_valid(man):
		man.queue_free()


func _check_delivery() -> void:
	if StationOps.booking.get_in_stage(BookingOffice.STAGE_CAR).is_empty() or link.get_station() == null:
		return
	var vehicle: Node3D = link.get_vehicle()
	var at: Vector3 = link.get_player_position()
	var door: Vector3 = link.get_station().global_position
	if Vector2(at.x - door.x, at.z - door.z).length() > DELIVER_M:
		return
	if vehicle != null and vehicle.has_method(&"get_speed_kmh") and absf(float(vehicle.call(&"get_speed_kmh"))) > DELIVER_KMH:
		return
	deliver()


## The men in the player's car go in to the booking desk.
func deliver() -> Array[int]:
	var ids: Array[int] = StationOps.booking.deliver_car()
	for record_id: int in ids:
		var man: Suspect = men.get(record_id, null) as Suspect
		if is_instance_valid(man):
			if is_instance_valid(man.vehicle):
				RearDoorPoint.ensure(man.vehicle).remove_prisoner(man)
			man.queue_free()
	return ids


func _on_arrived(record_ids: Array[int]) -> void:
	StationOps.notice.emit("NOTICE_AT_DESK", {"count": record_ids.size()})


# --- how it was done ------------------------------------------------------------------------------

func _find_dispatch() -> void:
	if is_instance_valid(_dispatch) or not is_instance_valid(link.world):
		return
	for node: Variant in link.world.get(&"extension_nodes") if link.world.get(&"extension_nodes") is Array else []:
		if node is DispatchDirector:
			_dispatch = node
			(node as DispatchDirector).call_settled.connect(_on_call_settled)
			(node as DispatchDirector).call_closed.connect(_on_call_closed)


func get_dispatch() -> DispatchDirector:
	_find_dispatch()
	return _dispatch as DispatchDirector


func _on_call_settled(dispatch_call: DispatchCall) -> void:
	StationOps.stats.add(&"kids_returned", dispatch_call.talked_count)
	# With the combat system in the game its bus tells every one of them (CombatBridge).
	if not ResourceLoader.exists(CombatBridge.BUS_PATH):
		StationOps.stats.add(&"shootings_prevented", dispatch_call.surrendered_armed_count)
	if not dispatch_call.is_clean():
		for record_id: int in _calls:
			if _calls[record_id] == dispatch_call.id:
				StationOps.set_arrest_clean(record_id, false)


func _on_call_closed(dispatch_call: DispatchCall) -> void:
	match dispatch_call.outcome:
		DispatchCall.OUTCOME_RESOLVED:
			StationOps.stats.add(&"calls_done")
		DispatchCall.OUTCOME_EXPIRED, DispatchCall.OUTCOME_ESCAPED:
			StationOps.stats.add(&"calls_missed")


func _on_mission_result(result: Dictionary) -> void:
	if not StationData.b(result.get("clean", true)):
		for record_id: int in _mission_records:
			StationOps.set_arrest_clean(record_id, false)
	_mission_records.clear()

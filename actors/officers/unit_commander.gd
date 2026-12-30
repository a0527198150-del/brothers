class_name UnitCommander
extends Node
## Carries out the radio wheel for units and for the dispatcher (partD "list of commands", "special requests"): who is
## meant, is he free, does he obey at once or ask again, how long he needs, and the UnitTask he gets. Partners hear the
## same commands themselves (Partner); what only makes sense together (surround, spikes) is dealt out here to both.
## RadioSystem.command_handler points to handle().

const BUSY_KINDS: Array[StringName] = [UnitTask.CALL, UnitTask.TRANSPORT, UnitTask.SQUAD]
const INSIST_S: float = 25.0
const ALL_RADIUS_M: float = 900.0
const ALL_MAX: int = 4
const SURROUND_SIDE_M: float = 24.0
const SNAP_JUNCTION_M: float = 45.0
const PLATE_ANSWER_S: float = 3.0
const PLATE_LOOKUP: StringName = &"plate_check"

signal plate_answered(plate: String, wanted: bool)

var sim: UnitSim = null
var services: ServiceVehicles = null
var air: AirSupport = null
var world: Node = null
var squads: SquadController = null

var _insist: Dictionary = {}
var _clock_s: float = 0.0
var _group_id: int = 0


func setup(unit_sim: UnitSim, service_vehicles: ServiceVehicles, air_support: AirSupport) -> void:
	sim = unit_sim
	services = service_vehicles
	air = air_support
	world = sim.world
	RadioSystem.command_handler = handle


func _exit_tree() -> void:
	if RadioSystem.command_handler.is_valid() and RadioSystem.command_handler.get_object() == self:
		RadioSystem.command_handler = Callable()


func _process(delta: float) -> void:
	_clock_s += delta


## A wheel command. Returns true when the answer on the radio was given here (else RadioSystem says the usual one).
func handle(recipient: StringName, command_id: StringName, mark_index: int) -> bool:
	var mark: Dictionary = RadioSystem.get_mark(mark_index) if mark_index >= 0 else {}
	if recipient == RadioSystem.DISPATCH_UNIT:
		return _handle_dispatch(command_id, mark)
	if recipient == &"all":
		return _handle_all(command_id, mark)
	if squads != null and String(recipient).begins_with(SquadController.TEAM_PREFIX):
		var team: SquadController.Team = squads.get_team_by_radio(recipient)
		return team != null and squads.command(team, command_id, mark.get("position", sim.get_player_position()) as Vector3)
	var unit: PoliceUnit = sim.force.get_unit(recipient)
	if unit == null:
		return _handle_partners(recipient, command_id, mark)
	return give(unit, command_id, mark)


# --- one unit ------------------------------------------------------------------------------------------------

## Gives [param unit] a wheel command; it answers by itself. Always true (it spoke).
func give(unit: PoliceUnit, command_id: StringName, mark: Dictionary, polite: bool = true) -> bool:
	if command_id == &"well_done":
		sim.force.praise(unit)
		sim.say(unit, "OFF_THANKS")
		return true
	if command_id == &"hold_fire":
		unit.hold_fire = true
		_apply_hold_fire(unit)
		sim.say(unit, "OFF_HOLDING_FIRE")
		return true
	if not sim.force.has_crew(unit) or unit.state == PoliceUnit.STATE_OUT:
		sim.say(unit, "OFF_NO_CREW")
		return true
	if unit.stuck_s > 0.0:
		sim.say(unit, "OFF_STILL_STUCK")
		return true
	if polite and _is_busy(unit) and not _insists(unit, command_id):
		var left: float = get_busy_seconds(unit)
		sim.say(unit, "OFF_BUSY", {"what": sim.tr("OFF_TASK_%s" % String(unit.task.kind).to_upper()), "time": OfficerWords.minutes(left)})
		return true
	var discipline: int = sim.force.get_unit_skill(unit, OfficerConfig.DISCIPLINE)
	var mood: int = UnitOutcomes.crew_mood(sim.force.get_crew(unit))
	if polite and not _is_calm(command_id) and sim.rng.randf() < UnitOutcomes.hesitation_chance(discipline, mood):
		var kept: Dictionary = mark.duplicate()
		RadioSystem.open_request(unit.id, "OFF_REQ_SURE", {"unit": unit.get_call_sign(), "player": _player_sign(),
				"what": sim.tr("RADIO_CMD_%s" % String(command_id).to_upper())}, sim.cfg.request_timeout_s, func(_id: int, result: StringName) -> void:
			if result == RadioSystem.RESULT_ACCEPTED:
				give(unit, command_id, kept, false), false)
		return true
	if command_id == &"take_call":
		if sim.calls == null or not sim.calls.assign_unit(sim.calls.get_call_to_give(), unit):
			sim.say(unit, "OFF_CANT")
		return true
	var task: UnitTask = make_task(unit, command_id, mark)
	if task == null:
		sim.say(unit, "OFF_CANT")
		return true
	sim.order(unit, task)
	_answer(unit, task)
	return true


static func _is_calm(command_id: StringName) -> bool:
	return command_id in [&"return_station", &"return_patrol", &"hold", &"follow_me"]


func _is_busy(unit: PoliceUnit) -> bool:
	return unit.task != null and BUSY_KINDS.has(unit.task.kind) or unit.squad != &""


## The same command twice within a few seconds: he drops what he does and comes.
func _insists(unit: PoliceUnit, command_id: StringName) -> bool:
	var last: Dictionary = _insist.get(unit.id, {}) as Dictionary
	_insist[unit.id] = {"command": command_id, "at": _clock_s}
	return unit.squad == &"" and last.get("command", &"") == command_id and _clock_s - float(last.get("at", -99.0)) < INSIST_S


## Rough seconds until a busy unit is free again.
func get_busy_seconds(unit: PoliceUnit) -> float:
	if unit.task == null:
		return 0.0
	var left: float = 0.0
	if unit.route != null:
		left += maxf(unit.route.length - unit.route_offset, 0.0) / maxf(sim.get_travel_speed(unit), 1.0)
	left += maxf(unit.task.work_s - unit.task.elapsed_s, 0.0)
	return left + (45.0 if unit.task.kind == UnitTask.CALL else 20.0)


func _answer(unit: PoliceUnit, task: UnitTask) -> void:
	match task.kind:
		UnitTask.HOLD:
			sim.say(unit, "OFF_ACK_HOLD")
		UnitTask.RETURN_STATION:
			sim.say(unit, "OFF_ACK_STATION")
		UnitTask.RETURN_PATROL:
			sim.say(unit, "OFF_ACK_PATROL")
		_:
			var eta: float = sim.get_eta(unit, sim.get_destination(unit, task), task.siren)
			sim.say(unit, "OFF_ACK_ETA", {"time": OfficerWords.minutes(eta)})


## The task of a wheel command, or null when this unit can't do it.
func make_task(unit: PoliceUnit, command_id: StringName, mark: Dictionary) -> UnitTask:
	var at: Vector3 = mark.get("position", unit.position) as Vector3
	var target: Node3D = MarkTargets.find_node(sim.get_tree(), mark.get("target_id", &"") as StringName, sim.traffic)
	var person: Suspect = target as Suspect
	match command_id:
		&"move_to":
			return UnitTask.make(UnitTask.MOVE_TO, at)
		&"follow_me":
			return UnitTask.make(UnitTask.FOLLOW, sim.get_player_position())
		&"guard":
			return UnitTask.make(UnitTask.GUARD, at)
		&"hold":
			return UnitTask.make(UnitTask.HOLD, unit.position)
		&"arrest_marked":
			return UnitTask.make(UnitTask.ARREST, at, true).set_target(person) if person != null else null
		&"pursue":
			if target == null:
				return UnitTask.make(UnitTask.MOVE_TO, at, true)
			return UnitTask.make(UnitTask.PURSUE, at, true).set_target(target)
		&"roadblock", &"spikes":
			if command_id == &"spikes" and not EconomySystem.owns(&"spike_strip") and not has_mission_spikes():
				return null
			var block: UnitTask = UnitTask.make(UnitTask.ROADBLOCK if command_id == &"roadblock" else UnitTask.SPIKES, snap_block_point(at), true)
			return block
		&"transport":
			if unit.get_free_seats() <= 0:
				return null
			var transport: UnitTask = UnitTask.make(UnitTask.TRANSPORT, at)
			transport.set_target(person)
			return transport
		&"quiet_follow":
			return UnitTask.make(UnitTask.QUIET_FOLLOW, at).set_target(target) if target != null else null
		&"search_building":
			return UnitTask.make(UnitTask.SEARCH, at)
		&"breach_door":
			return UnitTask.make(UnitTask.BREACH, at, false)
		&"cover_me":
			unit.hold_fire = false
			return UnitTask.make(UnitTask.COVER, sim.get_player_position(), true)
		&"flank":
			return UnitTask.make(UnitTask.FLANK, at, true)
		&"install_camera", &"repair_camera":
			var camera: StringName = MarkTargets.find_camera(at, &"free" if command_id == &"install_camera" else &"broken")
			if camera == &"":
				return null
			var job: UnitTask = UnitTask.make(UnitTask.INSTALL_CAMERA if command_id == &"install_camera" else UnitTask.REPAIR_CAMERA,
					CameraSystem.get_point_position(camera) * Vector3(1.0, 0.0, 1.0))
			job.camera_id = camera
			return job
		&"return_patrol":
			return UnitTask.make(UnitTask.RETURN_PATROL)
		&"return_station":
			return UnitTask.make(UnitTask.RETURN_STATION, OfficerForce.get_station_position())
		&"backup":
			return UnitTask.make(UnitTask.BACKUP, at, true)
	return null


static func has_mission_spikes() -> bool:
	return bool(GameState.get_flag(&"mission_spikes", false))


## A roadblock goes to the junction next to the mark; in the middle of a street it stays at the mark.
func snap_block_point(at: Vector3) -> Vector3:
	var life: Object = world.get(&"life") as Object if world != null else null
	var graph: Object = life.get(&"traffic_graph") as Object if life != null else null
	if graph != null and graph.has_method(&"nearest_junction"):
		var index: int = int(graph.call(&"nearest_junction", at))
		if index >= 0:
			var center: Vector3 = ((graph.get(&"junctions") as Array)[index] as Dictionary)["center"] as Vector3
			if center.distance_to(at) < SNAP_JUNCTION_M:
				return center
	return sim.routes.snap_to_road(at).origin


func _apply_hold_fire(unit: PoliceUnit) -> void:
	var agent: UnitAgent = sim.get_agent(unit)
	if agent != null:
		for man: UnitOfficer in agent.officers:
			man.hold_fire = unit.hold_fire


# --- everybody ------------------------------------------------------------------------------------------------

func _handle_all(command_id: StringName, mark: Dictionary) -> bool:
	var player: Vector3 = sim.get_player_position()
	match command_id:
		&"hold_fire":
			for unit: PoliceUnit in sim.force.units:
				unit.hold_fire = true
				_apply_hold_fire(unit)
			return false
		&"surround":
			_surround(mark.get("position", player) as Vector3)
			return true
		&"take_call":
			# "Who takes it?": the nearest free unit answers.
			if sim.calls == null or not sim.calls.give_to_nearest(sim.calls.get_call_to_give()):
				RadioSystem.say(RadioSystem.DISPATCH_UNIT, "RADIO_NO_UNITS", RadioSystem.PRIORITY_NORMAL, {"player": _player_sign()})
			return true
		&"well_done":
			for unit: PoliceUnit in sim.force.units:
				sim.force.praise(unit)
			return false
	var sent: int = 0
	for unit: PoliceUnit in sim.force.get_free_units(mark.get("position", player) as Vector3):
		if unit.kind in [OfficerConfig.KIND_AIR, OfficerConfig.KIND_DRONE, OfficerConfig.KIND_SEA]:
			continue
		if command_id != &"return_station" and (sent >= ALL_MAX or unit.position.distance_to(player) > ALL_RADIUS_M):
			break
		var task: UnitTask = make_task(unit, command_id, mark)
		if task == null:
			continue
		sim.order(unit, task)
		if sent == 0:
			_answer(unit, task)
		sent += 1
	return false


## Every side of the building at [param at] gets somebody: partners the near sides, units the others.
func _surround(at: Vector3) -> void:
	_group_id += 1
	var player: Vector3 = sim.get_player_position()
	var towards: Vector3 = player - at
	towards.y = 0.0
	var first: Vector3 = Vector3(signf(towards.x), 0.0, 0.0) if absf(towards.x) > absf(towards.z) else Vector3(0.0, 0.0, signf(towards.z))
	if first == Vector3.ZERO:
		first = Vector3.BACK
	var sides: Array[Vector3] = [-first, first.cross(Vector3.UP), -first.cross(Vector3.UP), first]
	var side: int = 0
	var units: Array[PoliceUnit] = sim.force.get_free_units(at)
	for unit: PoliceUnit in units:
		if side >= sides.size() or unit.kind in [OfficerConfig.KIND_AIR, OfficerConfig.KIND_DRONE, OfficerConfig.KIND_SEA]:
			continue
		var task: UnitTask = UnitTask.make(UnitTask.SURROUND, at + sides[side] * SURROUND_SIDE_M, true)
		task.data["group"] = _group_id
		sim.order(unit, task)
		if side == 0:
			_answer(unit, task)
		side += 1
	for node: Node in sim.get_tree().get_nodes_in_group(Partner.PARTNERS_GROUP):
		var partner: Partner = node as Partner
		if partner != null and side < sides.size():
			partner.give_order(Partner.ORDER_GUARD, at + sides[side] * SURROUND_SIDE_M * 0.6)
			side += 1
	if units.is_empty():
		RadioSystem.say(&"rafi", "OFF_SURROUND_PARTNERS", RadioSystem.PRIORITY_NORMAL, {"player": _player_sign()})


func _handle_partners(recipient: StringName, command_id: StringName, _mark: Dictionary) -> bool:
	if command_id == &"well_done":
		for id: StringName in ([&"rafi", &"meir"] as Array[StringName] if recipient == &"partners" else [recipient] as Array[StringName]):
			PartnerBond.shared().praise(id)
	return false


# --- dispatcher --------------------------------------------------------------------------------------------------

func _handle_dispatch(command_id: StringName, mark: Dictionary) -> bool:
	var player: Vector3 = sim.get_player_position()
	var at: Vector3 = _request_point(mark)
	# The vehicles area answers for plates and the tow truck itself (PlateRegistry, fleet).
	if command_id in [&"plate_check", &"call_tow"] and sim.get_tree().get_first_node_in_group(OfficerWorld.VEHICLE_WORLD_GROUP) != null:
		return false
	match command_id:
		&"plate_check":
			check_plate(mark)
			return true
		&"call_backup":
			call_backup(at)
			return true
		&"call_k9":
			return not call_k9(at)
		&"call_ambulance":
			services.send_ambulance(_wounded_point(at), _wounded_near(at))
			return true
		&"officer_down":
			services.send_ambulance(player)
			for unit: PoliceUnit in sim.force.get_free_units(player).slice(0, 2):
				if unit.kind in [OfficerConfig.KIND_PATROL, OfficerConfig.KIND_K9, OfficerConfig.KIND_MOTORCYCLE]:
					sim.order(unit, UnitTask.make(UnitTask.BACKUP, player, true))
			return false
		&"call_tow":
			var car: Node3D = MarkTargets.find_node(sim.get_tree(), mark.get("target_id", &"") as StringName, sim.traffic)
			services.send_tow(car, mark.get("position", player) as Vector3)
			return true
		&"call_drone":
			return air.send_drone(at)
		&"call_helicopter":
			return air.send_helicopter(at)
	return false


## Requests go to the newest mark, or to the player when there is none.
func _request_point(mark: Dictionary) -> Vector3:
	if not mark.is_empty():
		return mark["position"] as Vector3
	return sim.get_player_position()


func _wounded_near(at: Vector3) -> Node3D:
	var best: Node3D = null
	var best_distance: float = 40.0
	for group: StringName in [Suspect.GROUP, &"wounded_people"]:
		for node: Node in sim.get_tree().get_nodes_in_group(group):
			var person: Node3D = node as Node3D
			if person == null or (person is Suspect and (person as Suspect).mode != Suspect.Mode.WOUNDED):
				continue
			var distance: float = person.global_position.distance_to(at)
			if distance < best_distance:
				best_distance = distance
				best = person
	return best


func _wounded_point(at: Vector3) -> Vector3:
	var person: Node3D = _wounded_near(at)
	return person.global_position if person != null else at


## Two nearest free units come to [param at]; without any Shalom says who gets free first.
func call_backup(at: Vector3, count: int = -1) -> Array[PoliceUnit]:
	var sent: Array[PoliceUnit] = []
	var wanted: int = count if count > 0 else sim.cfg.backup_units
	for unit: PoliceUnit in sim.force.get_free_units(at):
		if sent.size() >= wanted:
			break
		if unit.kind in [OfficerConfig.KIND_AIR, OfficerConfig.KIND_DRONE, OfficerConfig.KIND_SEA, OfficerConfig.KIND_DETECTIVE]:
			continue
		sim.order(unit, UnitTask.make(UnitTask.BACKUP, at, true))
		sent.append(unit)
	if sent.is_empty():
		_say_nobody()
		return sent
	var eta: float = sim.get_eta(sent[0], at)
	var names: PackedStringArray = PackedStringArray()
	for unit: PoliceUnit in sent:
		names.append(unit.get_call_sign())
	RadioSystem.say(RadioSystem.DISPATCH_UNIT, "OFF_BACKUP_SENT" if sent.size() == 1 else "OFF_BACKUP_SENT_TWO", RadioSystem.PRIORITY_URGENT,
			{"player": _player_sign(), "a": names[0], "b": names[names.size() - 1], "time": OfficerWords.minutes(eta)})
	return sent


func _say_nobody() -> void:
	var best: PoliceUnit = null
	var best_s: float = INF
	for unit: PoliceUnit in sim.force.units:
		if not sim.force.has_crew(unit) or unit.task == null or unit.squad != &"":
			continue
		var left: float = get_busy_seconds(unit) if unit.stuck_s <= 0.0 else unit.stuck_s
		if left < best_s:
			best_s = left
			best = unit
	if best == null:
		RadioSystem.say(RadioSystem.DISPATCH_UNIT, "RADIO_NO_UNITS", RadioSystem.PRIORITY_URGENT, {"player": _player_sign()})
	else:
		RadioSystem.say(RadioSystem.DISPATCH_UNIT, "OFF_NO_UNITS_NEXT", RadioSystem.PRIORITY_URGENT,
				{"player": _player_sign(), "unit": best.get_call_sign(), "time": OfficerWords.minutes(best_s)})


## A K9 unit when there is one free; else Meir with Raam (false: he can't either).
func call_k9(at: Vector3) -> bool:
	for unit: PoliceUnit in sim.force.get_free_units(at, [OfficerConfig.KIND_K9] as Array[StringName]):
		sim.order(unit, UnitTask.make(UnitTask.SEARCH, at, true))
		RadioSystem.say(RadioSystem.DISPATCH_UNIT, "OFF_BACKUP_SENT", RadioSystem.PRIORITY_URGENT,
				{"player": _player_sign(), "a": unit.get_call_sign(), "time": OfficerWords.minutes(sim.get_eta(unit, at))})
		return true
	for node: Node in sim.get_tree().get_nodes_in_group(Partner.PARTNERS_GROUP):
		var partner: Partner = node as Partner
		if partner != null and partner.partner_id == PartnerProfile.MEIR:
			partner.handle_command(&"dog_search", -1)
			return false
	_say_nobody()
	return true


## Shalom checks the plate of the marked car and answers within three seconds.
func check_plate(mark: Dictionary) -> void:
	var car: TrafficManager.Car = null
	if sim.traffic != null:
		for row: TrafficManager.Car in sim.traffic.cars:
			if row.id == mark.get("target_id", &""):
				car = row
	var plate: String = car.plate if car != null else ""
	var node: Node3D = car.node if car != null else MarkTargets.find_node(sim.get_tree(), mark.get("target_id", &"") as StringName, sim.traffic)
	if plate.is_empty() and node != null and node.has_meta(&"plate"):
		plate = str(node.get_meta(&"plate"))
	RadioSystem.say(RadioSystem.PLAYER_UNIT, "OFF_PLATE_ASK", RadioSystem.PRIORITY_NORMAL, {"plate": plate})
	await sim.get_tree().create_timer(PLATE_ANSWER_S, false).timeout
	if plate.is_empty():
		RadioSystem.say(RadioSystem.DISPATCH_UNIT, "OFF_PLATE_UNREADABLE", RadioSystem.PRIORITY_URGENT, {"player": _player_sign()})
		return
	var wanted: bool = CameraSystem.wanted_plates.has(plate) or (car != null and (car.criminal or car.wanted)) \
			or (node != null and is_instance_valid(node) and bool(node.get_meta(&"stolen", false)))
	if wanted:
		CameraSystem.add_wanted_plate(plate)
		if car != null:
			car.wanted = true
	var days: int = 1 + absi(hash(plate)) % 6
	RadioSystem.say(RadioSystem.DISPATCH_UNIT, "OFF_PLATE_STOLEN" if wanted else "OFF_PLATE_CLEAN", RadioSystem.PRIORITY_URGENT,
			{"player": _player_sign(), "plate": plate, "days": OfficerWords.days(days)})
	plate_answered.emit(plate, wanted)


func _player_sign() -> String:
	return RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT)

class_name UnitWork
extends RefCounted
## What a unit does at the place of its task (partD table of commands): guard, roadblock across the road with cones and
## barriers, spikes, transport to the cells, quiet tail, cover every side of a building, search it room by room, breach,
## cover and flank the player's fight, arrest, cameras, calls. Every task has a near version (UnitAgent with real
## people) and a far version (time and the crew's skills). Used by UnitSim only.

## A door the player marked was forced open; a building was searched (found: &"", &"clue" or what the mission hid).
signal door_breached(unit: PoliceUnit, world_position: Vector3)
signal building_searched(unit: PoliceUnit, world_position: Vector3, found: StringName)

const SEARCH_ROOMS: int = 3
const ROOM_S: float = 7.0
const CLOSE_ON_FOOT_M: float = 16.0
## A prisoner this near to the car is walked to it.
const LOAD_WALK_M: float = 38.0
const LOAD_LIMIT_S: float = 60.0
## The crew gets out when the car is slower than this.
const GET_OUT_MPS: float = 1.5
const FOLLOW_CAR_GAP_M: float = 9.0
const TAIL_GAP_M: float = 38.0
const TAIL_REPORT_S: float = 22.0
const TAIL_LOST_M: float = 220.0
const TAIL_STOPPED_S: float = 6.0
const STOP_SPEED: float = 1.2
const STOP_CAR_M: float = 11.0
const UNLOAD_S: float = 9.0
const FAR_ARREST_S: float = 18.0
const ROADBLOCK_TURN_S: float = 1.6
const SPIKES_S: float = 5.0
const CAMERA_REACH_M: float = 60.0
const BACKUP_STAY_S: float = 70.0
const HELP_RADIUS_M: float = 45.0
const LOSE_FAR_S: float = 90.0
const STREET_CHASE_PEOPLE_M: float = 40.0
const PIT_AFTER_S: float = 8.0
const PIT_RANGE_M: float = 11.0
const BLOCK_REACH_M: float = 14.0
const BLOCK_PRESS_S: float = 1.2
const PATROL_STOP_CHANCE: float = 0.35

var sim: UnitSim = null


func _init(of_sim: UnitSim) -> void:
	sim = of_sim


# --- arriving ----------------------------------------------------------------------------------------------

## The unit reached the place of [param task] ([param agent] is null far from the player).
func begin(unit: PoliceUnit, agent: UnitAgent, task: UnitTask) -> void:
	match task.kind:
		UnitTask.PATROL:
			task.work_s = sim.rng.randf_range(6.0, 16.0) if sim.rng.randf() < PATROL_STOP_CHANCE else 0.3
			if agent != null and task.work_s > 5.0:
				agent.crew_out()
				agent.stand_round(agent.vehicle.global_position, false, 2.0)
		UnitTask.RETURN_PATROL:
			if unit.home_district == PoliceUnit.NO_DISTRICT:
				unit.home_district = sim.force.get_default_district()
			sim.say(unit, "OFF_BACK_ON_PATROL", {"district": sim.tr(CrimeSystem.get_district_name_key(unit.home_district))})
			sim.finish(unit, true, UnitTask.make(UnitTask.PATROL, sim.get_patrol_point(unit)))
		UnitTask.RETURN_STATION:
			unit.set_state(PoliceUnit.STATE_STATION)
			_repair_at_station(unit)
			if agent != null:
				agent.crew_out()
				for man: UnitOfficer in agent.get_fit():
					man.stand_at(_station_door(agent.vehicle.global_position))
			sim.finish(unit, true)
			if unit.loaned and unit.squad == &"":
				sim.force.remove_loaned(unit)
			else:
				sim.force.rest_unit(unit)
		UnitTask.TRANSPORT:
			_begin_transport(unit, agent, task)
		UnitTask.ROADBLOCK, UnitTask.SPIKES:
			unit.set_state(PoliceUnit.STATE_HOLD)
			task.work_s = ROADBLOCK_TURN_S + (SPIKES_S if task.kind == UnitTask.SPIKES else 0.0)
			if agent != null:
				_set_roadblock(agent, task)
		UnitTask.GUARD, UnitTask.MOVE_TO, UnitTask.SURROUND, UnitTask.SQUAD, UnitTask.HOLD:
			_begin_stand(unit, agent, task)
		UnitTask.SEARCH:
			unit.set_state(PoliceUnit.STATE_ON_SCENE)
			task.data["room"] = 0
			task.work_s = _room_time(unit)
			sim.say(unit, "OFF_ON_SCENE")
			if agent != null:
				agent.crew_out()
		UnitTask.BREACH:
			unit.set_state(PoliceUnit.STATE_ON_SCENE)
			task.work_s = 5.0
			sim.say(unit, "OFF_AT_DOOR")
			if agent != null:
				agent.crew_out()
				var fit: Array[UnitOfficer] = agent.get_fit()
				for i: int in fit.size():
					if i == 0:
						fit[i].work_at(task.position, 3.5, HumanModel.Pose.LUNGE)
					else:
						fit[i].stand_at(task.position + Vector3(1.4 * float(i), 0.0, 1.8))
		UnitTask.INSTALL_CAMERA, UnitTask.REPAIR_CAMERA:
			unit.set_state(PoliceUnit.STATE_ON_SCENE)
			task.work_s = 10.0 if task.kind == UnitTask.INSTALL_CAMERA else 20.0
			if agent != null:
				agent.crew_out()
				var men: Array[UnitOfficer] = agent.get_fit()
				if not men.is_empty():
					men[0].work_at(_foot_of_camera(task), task.work_s, HumanModel.Pose.STAND_WORK)
		UnitTask.CALL:
			unit.set_state(PoliceUnit.STATE_ON_SCENE)
			sim.say(unit, "OFF_ON_SCENE")
			_begin_call(unit, agent, task)
		UnitTask.BACKUP, UnitTask.COVER, UnitTask.FLANK, UnitTask.ARREST, UnitTask.PURSUE:
			unit.set_state(PoliceUnit.STATE_ON_SCENE)
			if task.kind == UnitTask.BACKUP:
				sim.say(unit, "OFF_BACKUP_HERE")
			if agent != null:
				agent.crew_out()
		UnitTask.INVESTIGATE:
			unit.set_state(PoliceUnit.STATE_ON_SCENE)
			task.work_s = float(task.data.get("work_s", 14.0))
			if agent != null:
				agent.crew_out()
				agent.stand_round(task.position, false, 1.8)
		UnitTask.FOLLOW:
			unit.set_state(PoliceUnit.STATE_FOLLOW)


func _begin_stand(unit: PoliceUnit, agent: UnitAgent, task: UnitTask) -> void:
	task.phase = UnitTask.PHASE_HOLD
	unit.set_state(PoliceUnit.STATE_HOLD if task.kind != UnitTask.SQUAD else PoliceUnit.STATE_ON_SCENE)
	if agent != null:
		agent.crew_out()
		agent.stand_round(task.position if task.position.distance_to(agent.vehicle.global_position) < 40.0 else agent.vehicle.global_position,
				task.kind != UnitTask.MOVE_TO)
	if bool(task.data.get("silent", false)):
		return
	match task.kind:
		UnitTask.GUARD:
			sim.say(unit, "OFF_GUARDING")
		UnitTask.SURROUND:
			task.data["ready"] = true
			_check_surround(unit, task)
		UnitTask.SQUAD:
			pass
		_:
			sim.say(unit, "OFF_IN_PLACE")


## The last unit of a cordon says that every way out is covered.
func _check_surround(unit: PoliceUnit, task: UnitTask) -> void:
	for other: PoliceUnit in sim.force.units:
		if other.task != null and other.task.kind == UnitTask.SURROUND and other.task.data.get("group") == task.data.get("group") \
				and not bool(other.task.data.get("ready", false)):
			sim.say(unit, "OFF_IN_PLACE")
			return
	sim.say(unit, "OFF_ALL_COVERED")


# --- far: data only ------------------------------------------------------------------------------------------

func step_far(unit: PoliceUnit, task: UnitTask, delta: float) -> void:
	if task.phase == UnitTask.PHASE_HOLD:
		_hold_common(unit, null, task, delta)
		return
	match task.kind:
		UnitTask.FOLLOW:
			if sim.get_player_position() != Vector3.INF and sim.get_player_position().distance_to(unit.position) > CLOSE_ON_FOOT_M * 2.0:
				task.phase = UnitTask.PHASE_DRIVE
				unit.route = null
		UnitTask.TRANSPORT:
			_step_transport(unit, null, task, delta)
		UnitTask.PURSUE, UnitTask.ARREST, UnitTask.BACKUP, UnitTask.COVER, UnitTask.FLANK:
			_far_catch(unit, task, delta)
		UnitTask.QUIET_FOLLOW:
			_step_tail(unit, null, task, delta)
		UnitTask.CALL:
			_step_call_far(unit, task, delta)
		_:
			_step_timed(unit, null, task, delta)


## Chase and arrest far from the player: time and skill decide (the man is a node somewhere, or gone).
func _far_catch(unit: PoliceUnit, task: UnitTask, _delta: float) -> void:
	var suspect: Suspect = task.get_target() as Suspect
	if suspect != null and suspect.arrestable != null and suspect.arrestable.is_arrested():
		_after_arrest(unit, task, [suspect])
		return
	if task.elapsed_s < FAR_ARREST_S:
		return
	if suspect == null or not suspect.is_at_large():
		if task.kind == UnitTask.PURSUE or task.kind == UnitTask.ARREST:
			sim.say(unit, "OFF_LOST_TARGET", {"place": get_place(unit.position)})
		sim.finish(unit, false)
		return
	var skill: StringName = OfficerConfig.DRIVING if task.kind == UnitTask.PURSUE else OfficerConfig.FITNESS
	if sim.rng.randf() < _chance(unit, skill, 4.0):
		suspect.arrestable.force_state(ArrestableComponent.State.CUFFED)
		_after_arrest(unit, task, [suspect])
	else:
		sim.say(unit, "OFF_LOST_TARGET", {"place": get_place(unit.position)})
		sim.finish(unit, false)


# --- near: real people ------------------------------------------------------------------------------------------

func step_near(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, delta: float) -> void:
	if task.phase == UnitTask.PHASE_HOLD:
		_hold_near(unit, agent, task, delta)
		_hold_common(unit, agent, task, delta)
		return
	match task.kind:
		UnitTask.FOLLOW:
			_step_follow(unit, agent, task)
		UnitTask.TRANSPORT:
			_step_transport(unit, agent, task, delta)
		UnitTask.PURSUE, UnitTask.ARREST:
			_step_arrest(unit, agent, task, [task.get_target()] as Array[Node3D])
		UnitTask.BACKUP, UnitTask.COVER, UnitTask.FLANK:
			_step_support(unit, agent, task)
		UnitTask.QUIET_FOLLOW:
			_step_tail(unit, agent, task, delta)
		UnitTask.CALL:
			_step_call_near(unit, agent, task, delta)
		_:
			_step_timed(unit, agent, task, delta)


## Tasks that are "stand there and work for a while".
func _step_timed(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, _delta: float) -> void:
	if task.elapsed_s < task.work_s:
		return
	match task.kind:
		UnitTask.PATROL:
			sim.finish(unit, true)
		UnitTask.ROADBLOCK, UnitTask.SPIKES:
			task.phase = UnitTask.PHASE_HOLD
			sim.say(unit, "OFF_ROADBLOCK_SET" if task.kind == UnitTask.ROADBLOCK else "OFF_SPIKES_SET", {"place": get_place(task.position)})
			if agent != null and task.kind == UnitTask.SPIKES:
				_lay_spikes(unit, agent, task)
		UnitTask.SEARCH:
			_search_room(unit, agent, task)
		UnitTask.BREACH:
			door_breached.emit(unit, task.position)
			sim.say(unit, "OFF_DOOR_OPEN")
			task.phase = UnitTask.PHASE_HOLD
			if agent != null:
				agent.stand_round(task.position, false, 2.4)
		UnitTask.INSTALL_CAMERA:
			var installed: bool = CameraSystem.install_camera(task.camera_id, false)
			sim.say(unit, "OFF_CAMERA_ON" if installed else "OFF_CAMERA_NO_MONEY")
			sim.finish(unit, installed)
		UnitTask.REPAIR_CAMERA:
			var fixed: bool = CameraSystem.repair_camera(task.camera_id, false)
			sim.say(unit, "OFF_CAMERA_FIXED" if fixed else "OFF_CAMERA_NO_MONEY")
			sim.finish(unit, fixed)
		UnitTask.INVESTIGATE:
			_end_investigation(unit, task)
		_:
			sim.finish(unit, true)


func _room_time(unit: PoliceUnit) -> float:
	var skill: int = sim.force.get_unit_skill(unit, OfficerConfig.INVESTIGATION)
	return ROOM_S * (1.3 - 0.06 * float(skill)) * (0.6 if unit.kind == OfficerConfig.KIND_K9 else 1.0) * (1.0 - unit.get_kit_bonus(&"search"))


## "Room clear", room after room; a man who hides near the building is found, and a sharp crew finds evidence.
func _search_room(unit: PoliceUnit, agent: UnitAgent, task: UnitTask) -> void:
	if agent != null:
		var hiding: Array[Node3D] = agent.suspects_near(task.position, 16.0)
		if not hiding.is_empty() or task.data.has("caught"):
			var known: Array[Node3D] = []
			for item: Variant in task.data.get("caught", []) as Array:
				if is_instance_valid(item):
					known.append(item as Node3D)
			for found: Node3D in hiding:
				if not known.has(found):
					known.append(found)
					sim.say(unit, "OFF_FOUND_MAN")
			task.data["caught"] = known
			var state: StringName = agent.arrest(known)
			if state == &"busy":
				return
			_after_arrest(unit, task, known)
			return
	var room: int = int(task.data.get("room", 0)) + 1
	task.data["room"] = room
	if room <= SEARCH_ROOMS - 1:
		sim.say(unit, "OFF_ROOM_CLEAR")
		task.elapsed_s = 0.0
		if agent != null:
			var men: Array[UnitOfficer] = agent.get_fit()
			for i: int in men.size():
				var side: Vector3 = Vector3(5.0, 0.0, 0.0).rotated(Vector3.UP, TAU * (float(room) / float(SEARCH_ROOMS) + float(i) / float(maxi(men.size(), 1))))
				men[i].work_at(task.position + side, 3.0, HumanModel.Pose.STAND_WORK, task.position)
		return
	var skill: int = sim.force.get_unit_skill(unit, OfficerConfig.INVESTIGATION)
	var found_what: StringName = StringName(str(task.data.get("hidden", "")))
	if found_what == &"" and sim.rng.randf() < 0.04 * float(skill):
		found_what = &"clue"
	sim.say(unit, "OFF_BUILDING_CLEAR" if found_what == &"" else "OFF_BUILDING_CLUE")
	if found_what == &"clue":
		EconomySystem.award_fixed_station_income(100, &"officer_clue")
	building_searched.emit(unit, task.position, found_what)
	sim.finish(unit, true)


func _end_investigation(unit: PoliceUnit, task: UnitTask) -> void:
	var done_key: String = str(task.data.get("done_key", ""))
	if not done_key.is_empty():
		sim.say(unit, done_key, {"place": get_place(task.position)})
	var effect: Variant = task.data.get("effect", null)
	if effect is Callable and (effect as Callable).is_valid():
		(effect as Callable).call(unit, true)
	sim.finish(unit, true)


# --- follow ---------------------------------------------------------------------------------------------------

func _step_follow(unit: PoliceUnit, agent: UnitAgent, task: UnitTask) -> void:
	var player: Vector3 = sim.get_player_position()
	var riding: bool = _player_vehicle() != null
	if riding or player.distance_to(agent.vehicle.global_position) > 60.0:
		for man: UnitOfficer in agent.officers:
			man.follows_player = false
		task.phase = UnitTask.PHASE_DRIVE
		unit.route = null
		return
	if agent.is_crew_in():
		agent.crew_out()
		sim.say(unit, "OFF_WITH_YOU")
	for man: UnitOfficer in agent.get_fit():
		if not man.follows_player or man.order == UnitOfficer.ORDER_STAND:
			man.follows_player = true
			man.give_order(Partner.ORDER_FOLLOW)


# --- driving that is not "along a route" -----------------------------------------------------------------------

## Chases and tails steer the car themselves. True when this call drove.
func drives_itself(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, delta: float) -> bool:
	var car: UnitVehicle = agent.vehicle
	match task.kind:
		UnitTask.PURSUE:
			_step_chase(unit, agent, task, delta)
			return true
		UnitTask.QUIET_FOLLOW:
			_step_tail(unit, agent, task, delta)
			return true
		UnitTask.FOLLOW:
			var ride: Node3D = _player_vehicle()
			if ride != null and car.global_position.distance_to(ride.global_position) < 60.0:
				if car.chase_target != ride:
					car.chase(ride, sim.get_near_speed(unit) * 1.25, FOLLOW_CAR_GAP_M)
				return true
			if car.chase_target != null:
				car.stop()
				unit.route = null
	return false


func is_close_enough(unit: PoliceUnit, task: UnitTask, car: UnitVehicle) -> bool:
	var to: Vector3 = sim.get_destination(unit, task)
	var distance: float = car.global_position.distance_to(to)
	match task.kind:
		UnitTask.FOLLOW, UnitTask.BACKUP, UnitTask.COVER, UnitTask.FLANK:
			return distance < CLOSE_ON_FOOT_M
		UnitTask.ARREST:
			return distance < CLOSE_ON_FOOT_M
		UnitTask.TRANSPORT:
			return task.get_target() != null and distance < CLOSE_ON_FOOT_M
		UnitTask.CALL, UnitTask.GUARD, UnitTask.MOVE_TO, UnitTask.SEARCH:
			return distance < 9.0
	return false


## Tasks whose goal is a man beside the road: the car slows down towards him instead of the end of its route.
func get_approach_limit(unit: PoliceUnit, task: UnitTask, car: UnitVehicle) -> float:
	if task.kind not in [UnitTask.FOLLOW, UnitTask.BACKUP, UnitTask.COVER, UnitTask.FLANK, UnitTask.ARREST, UnitTask.TRANSPORT] \
			or (task.kind == UnitTask.TRANSPORT and task.get_target() == null):
		return INF
	return UnitVehicle.approach_speed(car.global_position.distance_to(sim.get_destination(unit, task)), CLOSE_ON_FOOT_M * 0.6)


func _step_chase(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, delta: float) -> void:
	var target: Node3D = task.get_target()
	var car: UnitVehicle = agent.vehicle
	if target == null:
		sim.say(unit, "OFF_LOST_TARGET", {"place": get_place(unit.position)}, RadioSystem.PRIORITY_URGENT)
		sim.finish(unit, false)
		return
	var man: Suspect = target as Suspect
	if man != null and man.mode == Suspect.Mode.DRIVING and man.vehicle != null:
		task.set_target(man.vehicle)
		task.data["driver"] = man
		target = man.vehicle
		man = null
	var distance: float = car.global_position.distance_to(target.global_position)
	if man != null:
		if not man.is_at_large():
			task.phase = UnitTask.PHASE_WORK
			return
		if bool(task.data.get("stopping", false)) and car.speed > GET_OUT_MPS:
			return
		if distance < sim.cfg.chase_catch_m and not bool(task.data.get("stopping", false)):
			# Brakes first, then the doors open.
			car.stop()
			task.data["stopping"] = true
			return
		if bool(task.data.get("stopping", false)) or (distance < 24.0 and not car.driving):
			task.data.erase("stopping")
			car.stop()
			task.phase = UnitTask.PHASE_WORK
			task.elapsed_s = 0.0
			unit.set_state(PoliceUnit.STATE_ON_SCENE)
			sim.say(unit, "OFF_ON_FOOT")
			agent.crew_out()
			return
		if car.chase_target != target:
			car.chase(target, sim.get_near_speed(unit), 7.0)
		return
	var driver: Suspect = task.data.get("driver") as Suspect if is_instance_valid(task.data.get("driver")) else null
	if driver != null and driver.mode != Suspect.Mode.DRIVING and driver.mode != Suspect.Mode.TO_CAR:
		task.data.erase("driver")
		task.set_target(driver)
		return
	if target is DrivableVehicle and _is_in_street_chase(unit, task, target as DrivableVehicle):
		if car.chase_target != target:
			car.chase(target, sim.get_near_speed(unit) * 1.05, 8.0)
		_report_chase(unit, task, target, delta)
		return
	if task.get_target() != target or unit.task != task:
		return
	if car.chase_target != target:
		car.chase(target, sim.get_near_speed(unit) * 1.05, 5.0)
	var target_speed: float = _speed_of(target, task, delta)
	if distance < STOP_CAR_M and target_speed < STOP_SPEED:
		_stop_car(unit, agent, task, target)
		return
	_try_pit(unit, agent, task, target, driver, distance, delta)
	if distance > TAIL_LOST_M:
		sim.say(unit, "OFF_LOST_TARGET", {"place": get_place(target.global_position)}, RadioSystem.PRIORITY_URGENT)
		sim.finish(unit, false)
		return
	_report_chase(unit, task, target, delta)


## A real car that the chase director (vehicles area) hunts: the unit only stays on it, the director decides how it ends.
## False when that chase is over: the unit goes for the nearest of its people who still runs, or it is done.
func _is_in_street_chase(unit: PoliceUnit, task: UnitTask, target: DrivableVehicle) -> bool:
	var chase: ChaseDirector = ChaseDirector.find(sim.get_tree())
	if chase == null:
		return false
	if chase.is_active() and chase.target == target:
		task.data["street_chase"] = true
		return true
	if not task.data.has("street_chase"):
		return false
	task.data.erase("street_chase")
	var best: Suspect = null
	for node: Node in sim.get_tree().get_nodes_in_group(Suspect.GROUP):
		var man: Suspect = node as Suspect
		if man != null and man.is_at_large() and man.global_position.distance_to(target.global_position) < STREET_CHASE_PEOPLE_M \
				and (best == null or man.global_position.distance_to(target.global_position) < best.global_position.distance_to(target.global_position)):
			best = man
	if best != null:
		task.set_target(best)
	else:
		sim.finish(unit, true)
	return false


## Somebody of the unit's call drives away: into the car, after him with the siren, ram him when it is safe, and out
## again when he stands. True while that goes on (the crew decides alone here, nobody is asked).
func chase_in_call(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, man: Suspect, delta: float) -> bool:
	var car: UnitVehicle = agent.vehicle
	if man != null and is_instance_valid(man) and man.mode == Suspect.Mode.DRIVING and man.vehicle != null:
		task.data["in_call"] = true
		task.data["pit"] = "yes"
		if not agent.crew_in(delta):
			return true
		car.set_siren(true)
		if car.chase_target != man.vehicle:
			car.chase(man.vehicle, sim.get_near_speed(unit) * 1.05, 5.0)
		var distance: float = car.global_position.distance_to(man.vehicle.global_position)
		if distance < STOP_CAR_M and _speed_of(man.vehicle, task, delta) < STOP_SPEED:
			man.get_out_of_car()
			return true
		_try_pit(unit, agent, task, man.vehicle, man, distance, delta)
		_report_chase(unit, task, man.vehicle, delta)
		return true
	if not task.data.has("in_call"):
		return false
	if man != null and is_instance_valid(man) and man.is_at_large() and car.global_position.distance_to(man.global_position) > CLOSE_ON_FOOT_M:
		if car.chase_target != man:
			car.chase(man, sim.get_near_speed(unit), 7.0)
		return true
	task.data.erase("in_call")
	car.stop()
	agent.crew_out()
	return false


## Ram at the rear corner: only on a clear road, after some seconds close behind, by a good driver; a disciplined crew
## asks first (partD "driving").
func _try_pit(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, target: Node3D, driver: Suspect, distance: float, delta: float) -> void:
	var getaway: GetawayDriver = target.get_node_or_null("GetawayDriver") as GetawayDriver
	if getaway == null or driver == null:
		return
	var close_s: float = float(task.data.get("close_s", 0.0))
	close_s = close_s + delta if distance < PIT_RANGE_M else maxf(0.0, close_s - delta)
	task.data["close_s"] = close_s
	if close_s < PIT_AFTER_S or _people_near(target.global_position, 12.0):
		return
	var driving: int = sim.force.get_unit_skill(unit, OfficerConfig.DRIVING)
	var answer: StringName = StringName(str(task.data.get("pit", "")))
	if answer == &"" and sim.force.get_unit_skill(unit, OfficerConfig.DISCIPLINE) >= 7:
		task.data["pit"] = "asked"
		RadioSystem.open_request(unit.id, "OFF_REQ_PIT", _names(unit), sim.cfg.request_timeout_s, func(_id: int, result: StringName) -> void:
			task.data["pit"] = "yes" if result == RadioSystem.RESULT_ACCEPTED else "no", false)
		return
	if answer == &"asked" or answer == &"no":
		return
	task.data["close_s"] = 0.0
	if sim.rng.randf() < 0.25 + 0.07 * float(driving):
		getaway.force_stop()
		agent.vehicle.speed *= 0.5
		sim.say(unit, "OFF_PIT_DONE", {}, RadioSystem.PRIORITY_URGENT)


func _report_chase(unit: PoliceUnit, task: UnitTask, target: Node3D, delta: float) -> void:
	var left: float = float(task.data.get("report_s", 5.0)) - delta
	task.data["report_s"] = left
	if left <= 0.0:
		task.data["report_s"] = 14.0
		var last: Vector3 = task.data.get("last_at", target.global_position) as Vector3
		task.data["last_at"] = target.global_position
		sim.say(unit, "OFF_CHASE_REPORT", {"place": get_place(target.global_position), "dir": sim.tr(direction_key(target.global_position - last))})


## Speed of a node from its movement between two calls.
func _speed_of(target: Node3D, task: UnitTask, delta: float) -> float:
	var getaway: GetawayDriver = target.get_node_or_null("GetawayDriver") as GetawayDriver
	if getaway != null and getaway.active:
		return maxf(getaway.speed, 2.0)
	var car: TrafficManager.Car = find_traffic_car(target)
	if car != null:
		return car.speed
	var last: Variant = task.data.get("speed_at", null)
	task.data["speed_at"] = target.global_position
	if last == null or delta <= 0.0:
		return 99.0
	return (last as Vector3).distance_to(target.global_position) / delta


func find_traffic_car(node: Node3D) -> TrafficManager.Car:
	if sim.traffic == null:
		return null
	for car: TrafficManager.Car in sim.traffic.cars:
		if car.node == node:
			return car
	return null


## The chased car stands: out, to its door, and the driver is taken (or let go when he did nothing).
func _stop_car(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, target: Node3D) -> void:
	agent.vehicle.stop()
	agent.crew_out()
	unit.set_state(PoliceUnit.STATE_ON_SCENE)
	var traffic_car: TrafficManager.Car = find_traffic_car(target)
	if traffic_car == null:
		var driver: Suspect = task.data.get("driver") as Suspect if is_instance_valid(task.data.get("driver")) else null
		if driver != null:
			driver.get_out_of_car()
			task.set_target(driver)
			task.phase = UnitTask.PHASE_WORK
			task.elapsed_s = 0.0
			return
		sim.say(unit, "OFF_CAR_EMPTY")
		sim.finish(unit, false)
		return
	traffic_car.pulling_over = true
	if traffic_car.criminal or traffic_car.wanted:
		sim.traffic.set_criminal(traffic_car, false)
		traffic_car.wanted = false
		sim.say(unit, "OFF_CAR_STOPPED")
		var out: Vector3 = target.global_transform * Vector3(1.6, 0.0, 0.3)
		var man: Node3D = spawn_suspect({"id": StringName("unit_stop_%d" % target.get_instance_id()), "archetype": &"thief", "position": out,
				"yaw": target.global_rotation.y, "may_shoot": false, "armed": false, "courage": 0.25, "report_to_mission": false,
				"escape_distance_m": 400.0, "home_district": PlaceNames.district_at(out)})
		task.set_target(man)
		task.data["criminal_car"] = true
		task.phase = UnitTask.PHASE_WORK
		task.elapsed_s = 0.0
	else:
		sim.say(unit, "OFF_CAR_CLEAN")
		var men: Array[UnitOfficer] = agent.get_fit()
		if not men.is_empty():
			men[0].work_at(target.global_transform * Vector3(1.7, 0.0, 0.2), 5.0, HumanModel.Pose.TALK, target.global_position)
		sim.finish(unit, true, UnitTask.make(UnitTask.PATROL, unit.position))


func spawn_suspect(config: Dictionary) -> Node3D:
	if sim.world != null and sim.world.has_method(&"spawn_suspect"):
		return sim.world.call(&"spawn_suspect", config) as Node3D
	return ActorFactory.spawn_suspect(config, sim.world_root)


# --- arrest, support -------------------------------------------------------------------------------------------

func _step_arrest(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, targets: Array[Node3D]) -> void:
	var target: Suspect = targets[0] as Suspect if not targets.is_empty() and is_instance_valid(targets[0]) else null
	if target == null:
		sim.say(unit, "OFF_LOST_TARGET", {"place": get_place(unit.position)})
		sim.finish(unit, false)
		return
	if target.is_at_large() and (target.mode == Suspect.Mode.DRIVING or target.global_position.distance_to(agent.vehicle.global_position) > 55.0):
		# He is far again: back into the car and after him.
		task.kind = UnitTask.PURSUE
		task.phase = UnitTask.PHASE_DRIVE
		task.siren = true
		unit.siren = true
		unit.set_state(PoliceUnit.STATE_EN_ROUTE)
		return
	match agent.arrest(targets):
		&"done":
			_after_arrest(unit, task, targets)
		&"lost":
			sim.say(unit, "OFF_LOST_TARGET", {"place": get_place(unit.position)})
			sim.finish(unit, false)


## Cuffed: XP for the crew, the report, and off to the station with him.
func _after_arrest(unit: PoliceUnit, task: UnitTask, suspects: Array) -> void:
	var count: int = 0
	var first: Node3D = null
	for item: Variant in suspects:
		var suspect: Suspect = item as Suspect if is_instance_valid(item) else null
		if suspect != null and suspect.arrestable.is_arrested():
			count += 1
			if first == null and suspect.mode != Suspect.Mode.IN_VEHICLE:
				first = suspect
			sim.suspect_caught.emit(unit, suspect)
	if count == 0:
		sim.finish(unit, false)
		return
	sim.force.record_arrest(unit, count, true, get_place(unit.position))
	if task.kind == UnitTask.PURSUE:
		sim.force.record_chase(unit)
	if bool(task.data.get("criminal_car", false)) and sim.calls != null and sim.calls.has_method(&"notify_criminal_car_stopped"):
		sim.calls.call(&"notify_criminal_car_stopped", PlaceNames.district_at(unit.position))
	if unit.get_free_seats() > 0 and first != null:
		sim.say(unit, "OFF_CUFFED_TRANSPORT")
		var transport: UnitTask = UnitTask.make(UnitTask.TRANSPORT, first.global_position)
		transport.set_target(first)
		transport.data["at_once"] = true
		transport.data["suspects"] = suspects.duplicate()
		sim.finish(unit, true, transport)
	else:
		sim.say(unit, "OFF_CUFFED_NO_SEAT")
		sim.finish(unit, true)


## Backup, cover, flank: arrest who is near, keep heads down, or stand by; leaves when it stays quiet.
func _step_support(unit: PoliceUnit, agent: UnitAgent, task: UnitTask) -> void:
	var near: Array[Node3D] = agent.suspects_near(task.position if task.kind == UnitTask.FLANK else agent.vehicle.global_position, HELP_RADIUS_M)
	if agent.is_crew_in():
		agent.crew_out()
	if not near.is_empty():
		task.elapsed_s = 0.0
		if task.kind == UnitTask.BACKUP:
			var caught: Array[Node3D] = []
			for item: Variant in task.data.get("caught", []) as Array:
				if is_instance_valid(item):
					caught.append(item as Node3D)
			for node: Node3D in near:
				if not caught.has(node):
					caught.append(node)
			task.data["caught"] = caught
			agent.arrest(near)
			return
		for man: UnitOfficer in agent.get_fit():
			var order_id: StringName = Partner.ORDER_FLANK if task.kind == UnitTask.FLANK else Partner.ORDER_COVER_ME
			if man.order != order_id:
				man.hold_fire = unit.hold_fire
				man.give_order(order_id, task.position if task.kind == UnitTask.FLANK else man.global_position, near[0])
		return
	var done: Array = task.data.get("caught", []) as Array
	if not done.is_empty():
		for item: Variant in done:
			if is_instance_valid(item) and (item as Suspect) != null and (item as Suspect).arrestable.is_arrested() \
					and (item as Suspect).mode == Suspect.Mode.CUFFED:
				_after_arrest(unit, task, done)
				return
	if task.elapsed_s > (BACKUP_STAY_S if task.kind == UnitTask.BACKUP else BACKUP_STAY_S * 0.5):
		sim.say(unit, "OFF_QUIET_LEAVING")
		sim.finish(unit, true)


# --- transport ---------------------------------------------------------------------------------------------------

func _begin_transport(unit: PoliceUnit, agent: UnitAgent, task: UnitTask) -> void:
	if bool(task.data.get("loaded", false)):
		task.work_s = UNLOAD_S
		if agent != null:
			agent.crew_out()
			var men: Array[UnitOfficer] = agent.get_fit()
			for man: UnitOfficer in men:
				man.stand_at(_station_door(agent.vehicle.global_position))
		return
	task.data["load_s"] = 0.0
	if agent != null:
		agent.crew_out()


## The car already stands near the prisoner (after an arrest): they walk him to it instead of driving round the block.
func can_load_from_here(_unit: PoliceUnit, agent: UnitAgent, task: UnitTask) -> bool:
	if agent == null or task.kind != UnitTask.TRANSPORT or bool(task.data.get("loaded", false)):
		return false
	var target: Node3D = task.get_target()
	return target != null and target.global_position.distance_to(agent.vehicle.global_position) < LOAD_WALK_M


func _step_transport(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, delta: float) -> void:
	if not bool(task.data.get("loaded", false)):
		var load_s: float = float(task.data.get("load_s", 0.0)) + delta
		task.data["load_s"] = load_s
		var suspects: Array[Node3D] = _transport_suspects(task)
		if agent != null:
			if not agent.load_prisoners(suspects):
				if load_s < LOAD_LIMIT_S:
					return
				# The way to the car is closed: nobody stays behind in cuffs.
				agent.seat_prisoners(suspects)
		else:
			if load_s < 12.0:
				return
			for node: Node3D in suspects:
				if unit.get_free_seats() > 0:
					unit.prisoners += 1
					node.queue_free()
		if unit.prisoners <= 0:
			sim.say(unit, "OFF_NO_PRISONER")
			sim.finish(unit, false)
			return
		task.data["loaded"] = true
		task.set_target(null)
		task.phase = UnitTask.PHASE_DRIVE
		unit.route = null
		unit.set_state(PoliceUnit.STATE_TRANSPORT)
		sim.say(unit, "OFF_TRANSPORTING", {"n": unit.prisoners})
		return
	if task.elapsed_s < task.work_s:
		return
	var count: int = unit.prisoners
	unit.prisoners = 0
	if agent != null:
		agent.deliver_prisoners()
	var central: bool = not StationCells.has_room(count)
	sim.say(unit, "OFF_DELIVERED" if not central else "OFF_DELIVERED_CENTRAL", {"n": count})
	MissionManager.report_event(&"unit_delivered", StringName(str(count)))
	sim.finish(unit, true)


func _transport_suspects(task: UnitTask) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for item: Variant in task.data.get("suspects", []) as Array:
		if is_instance_valid(item) and item is Suspect and (item as Suspect).arrestable.is_arrested() and not (item as Suspect).is_queued_for_deletion():
			out.append(item as Node3D)
	var target: Node3D = task.get_target()
	if target is Suspect and not out.has(target) and (target as Suspect).arrestable.is_arrested():
		out.append(target)
	return out


# --- quiet tail ----------------------------------------------------------------------------------------------------

func _step_tail(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, delta: float) -> void:
	var target: Node3D = task.get_target()
	if target == null:
		sim.say(unit, "OFF_LOST_TARGET", {"place": get_place(unit.position)})
		sim.finish(unit, false)
		return
	if agent != null and agent.vehicle.chase_target != target:
		agent.vehicle.chase(target, sim.get_near_speed(unit), TAIL_GAP_M)
	elif agent == null and task.phase == UnitTask.PHASE_WORK:
		task.phase = UnitTask.PHASE_DRIVE
		unit.route = null
	var at: Vector3 = target.global_position
	var last: Vector3 = task.data.get("tail_at", at) as Vector3
	var still: float = float(task.data.get("still_s", 0.0))
	still = still + delta if last.distance_to(at) < 0.25 * maxf(delta, 0.05) * 4.0 else 0.0
	task.data["still_s"] = still
	task.data["tail_at"] = at
	if unit.position.distance_to(at) > TAIL_LOST_M:
		sim.say(unit, "OFF_LOST_TARGET", {"place": get_place(at)})
		sim.finish(unit, false)
		return
	if still > TAIL_STOPPED_S and not bool(task.data.get("said_stop", false)):
		task.data["said_stop"] = true
		sim.say(unit, "OFF_TAIL_STOPPED", {"place": get_place(at)})
	elif still <= 0.0:
		task.data["said_stop"] = false
	var left: float = float(task.data.get("report_s", 6.0)) - delta
	if left <= 0.0:
		left = TAIL_REPORT_S
		var from: Vector3 = task.data.get("last_at", at) as Vector3
		task.data["last_at"] = at
		sim.say(unit, "OFF_TAIL_REPORT", {"place": get_place(at), "dir": sim.tr(direction_key(at - from))})
	task.data["report_s"] = left


# --- roadblock and spikes --------------------------------------------------------------------------------------------

func _set_roadblock(agent: UnitAgent, task: UnitTask) -> void:
	var road: Transform3D = sim.routes.snap_to_road(task.position)
	var road_yaw: float = road.basis.get_euler().y if task.yaw == 0.0 else task.yaw
	task.yaw = road_yaw
	var center: Vector3 = task.position
	var forward: Vector3 = Vector3(sin(road_yaw), 0.0, cos(road_yaw))
	# Off the lane to the middle of the road.
	var side: Vector3 = forward.cross(Vector3.UP)
	center += side * (road.origin - center).dot(side) - side * lane_offset()
	task.data["center"] = center
	agent.crew_out()
	var across: Transform3D = Transform3D(Basis(Vector3.UP, road_yaw + PI * 0.5), center)
	var car: UnitVehicle = agent.vehicle
	car.stop()
	var tween: Tween = car.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(func(t: float) -> void: car.place(car.global_transform.interpolate_with(across, t)), 0.0, 1.0, ROADBLOCK_TURN_S)
	car.set_scene_lights(true)
	agent.put_down(RoadProps.make_roadblock(center, road_yaw, half_road(center)))
	var men: Array[UnitOfficer] = agent.get_fit()
	for i: int in men.size():
		var behind: Vector3 = center + forward * -2.6 + side * (1.6 - 3.2 * float(i % 2)) + forward * -1.2 * float(i / 2)
		men[i].stand_at(behind, atan2(-forward.x, -forward.z))


func _lay_spikes(unit: PoliceUnit, agent: UnitAgent, task: UnitTask) -> void:
	var center: Vector3 = task.data.get("center", task.position) as Vector3
	var forward: Vector3 = Vector3(sin(task.yaw), 0.0, cos(task.yaw))
	for way: float in [1.0, -1.0]:
		var strip: UnitSpikeStrip = UnitSpikeStrip.make(center + forward * 14.0 * way, task.yaw, half_road(center) * 1.6)
		strip.hit.connect(func(car: Node3D) -> void: _on_spikes_hit(unit, car))
		agent.put_down(strip)


func _on_spikes_hit(unit: PoliceUnit, car: Node3D) -> void:
	sim.say(unit, "OFF_SPIKES_HIT", {}, RadioSystem.PRIORITY_URGENT)
	var task: UnitTask = UnitTask.make(UnitTask.PURSUE, car.global_position, true)
	task.set_target(car)
	task.data["driver"] = _driver_of(car)
	unit.task.data["after"] = task


func _driver_of(car: Node3D) -> Suspect:
	for node: Node in sim.get_tree().get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect != null and suspect.vehicle == car:
			return suspect
	return null


# --- holding ----------------------------------------------------------------------------------------------------------

func _hold_near(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, delta: float) -> void:
	if task.kind not in [UnitTask.ROADBLOCK, UnitTask.SPIKES, UnitTask.GUARD, UnitTask.SURROUND]:
		return
	var radius: float = 18.0 if task.kind != UnitTask.GUARD else 14.0
	var near: Array[Node3D] = agent.suspects_near(task.position, radius)
	var known: Array = task.data.get("caught", []) as Array
	for node: Node3D in near:
		var suspect: Suspect = node as Suspect
		if suspect.mode != Suspect.Mode.DRIVING and not known.has(node):
			known.append(node)
			sim.say(unit, "OFF_BLOCK_STOPPED", {}, RadioSystem.PRIORITY_URGENT)
	task.data["caught"] = known
	if not known.is_empty():
		var alive: Array[Node3D] = []
		for item: Variant in known:
			if is_instance_valid(item):
				alive.append(item as Node3D)
		match agent.arrest(alive):
			&"done":
				_after_arrest(unit, task, alive)
				return
			&"lost":
				task.data["caught"] = []
		return
	# A chased car that broke through or turned away: a crew with little discipline leaves the roadblock for it.
	for node: Node in sim.get_tree().get_nodes_in_group(UnitSpikeStrip.SUSPECT_GROUP):
		var car: Node3D = node as Node3D
		var getaway: GetawayDriver = car.get_node_or_null("GetawayDriver") as GetawayDriver if car != null else null
		if getaway == null or not getaway.active:
			continue
		var distance: float = car.global_position.distance_to(task.position)
		if distance < 30.0:
			task.data["seen_car"] = car.get_instance_id()
			# He stands before the barriers and looks for a gap: men on both sides, no way on.
			if distance < BLOCK_REACH_M and getaway.driven_m - float(task.data.get("driven_m", -99.0)) < 3.0 * delta + 0.2:
				task.data["pressed_s"] = float(task.data.get("pressed_s", 0.0)) + delta
				if float(task.data["pressed_s"]) > BLOCK_PRESS_S:
					getaway.force_stop()
			task.data["driven_m"] = getaway.driven_m
		elif distance > 34.0 and int(task.data.get("seen_car", 0)) == car.get_instance_id():
			task.data["seen_car"] = 0
			_car_passed(unit, task, car)
			return


func _car_passed(unit: PoliceUnit, _task: UnitTask, car: Node3D) -> void:
	var chase: UnitTask = UnitTask.make(UnitTask.PURSUE, car.global_position, true)
	chase.set_target(car)
	chase.data["driver"] = _driver_of(car)
	var how: StringName = UnitOutcomes.obedience(sim.force.get_unit_skill(unit, OfficerConfig.DISCIPLINE))
	if how == &"own_way":
		sim.say(unit, "OFF_LEAVES_BLOCK", {}, RadioSystem.PRIORITY_URGENT)
		sim.finish(unit, false, chase)
		return
	sim.say(unit, "OFF_BROKE_THROUGH", {"dir": sim.tr(direction_key(car.global_position - unit.position))}, RadioSystem.PRIORITY_URGENT)
	RadioSystem.open_request(unit.id, "OFF_REQ_CHASE_CAR", _names(unit), sim.cfg.request_timeout_s, func(_id: int, result: StringName) -> void:
		if result == RadioSystem.RESULT_ACCEPTED and is_instance_valid(car):
			sim.finish(unit, true, chase), false)


func _hold_common(unit: PoliceUnit, _agent: UnitAgent, task: UnitTask, _delta: float) -> void:
	var after: UnitTask = task.data.get("after") as UnitTask
	if after != null:
		sim.finish(unit, true, after)


# --- calls -------------------------------------------------------------------------------------------------------------

func _begin_call(unit: PoliceUnit, agent: UnitAgent, task: UnitTask) -> void:
	if agent != null:
		agent.crew_out()
	if sim.calls != null and sim.calls.has_method(&"unit_on_scene"):
		sim.calls.call(&"unit_on_scene", task.call_id, unit, agent)


func _step_call_far(unit: PoliceUnit, task: UnitTask, delta: float) -> void:
	if sim.calls != null and sim.calls.has_method(&"step_unit_call"):
		sim.calls.call(&"step_unit_call", task.call_id, unit, null, delta)
	elif task.elapsed_s > 40.0:
		sim.finish(unit, true)


func _step_call_near(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, delta: float) -> void:
	if sim.calls != null and sim.calls.has_method(&"step_unit_call"):
		sim.calls.call(&"step_unit_call", task.call_id, unit, agent, delta)
	elif task.elapsed_s > 40.0:
		sim.finish(unit, true)


## Chance of the crew to do a job of [param difficulty] (0..10) with [param skill].
func _chance(unit: PoliceUnit, skill: StringName, difficulty: float) -> float:
	var crew: Array[Officer] = sim.force.get_crew(unit)
	if crew.is_empty():
		return 0.0
	var kit: float = unit.get_kit_bonus(&"evidence" if skill == OfficerConfig.INVESTIGATION else &"arrest")
	return minf(kit + UnitOutcomes.success_chance(sim.force.get_unit_skill(unit, skill), sim.force.get_unit_skill(unit, OfficerConfig.DISCIPLINE),
			crew[0].rank, crew.size(), UnitOutcomes.crew_mood(crew), UnitOutcomes.crew_energy(crew),
			difficulty * UnitOutcomes.DIFFICULTY_STEP), UnitOutcomes.JOB_MAX)


func get_chance(unit: PoliceUnit, skill: StringName, difficulty: float) -> float:
	return _chance(unit, skill, difficulty)


# --- events ------------------------------------------------------------------------------------------------------------

## The unit's task was replaced by another one.
func on_cancel(unit: PoliceUnit, task: UnitTask) -> void:
	if task.kind == UnitTask.CALL and sim.calls != null and sim.calls.has_method(&"unit_left_call"):
		sim.calls.call(&"unit_left_call", task.call_id, unit)


## A unit that already works became visible: put its people where they belong.
func on_shown(unit: PoliceUnit, agent: UnitAgent, task: UnitTask) -> void:
	match task.kind:
		UnitTask.ROADBLOCK, UnitTask.SPIKES:
			_set_roadblock(agent, task)
			if task.phase == UnitTask.PHASE_HOLD and task.kind == UnitTask.SPIKES:
				_lay_spikes(unit, agent, task)
		UnitTask.GUARD, UnitTask.MOVE_TO, UnitTask.SURROUND, UnitTask.SQUAD, UnitTask.INVESTIGATE, UnitTask.SEARCH:
			agent.crew_out()
			agent.stand_round(task.position if task.position.distance_to(unit.position) < 40.0 else unit.position)
		UnitTask.CALL:
			_begin_call(unit, agent, task)
		_:
			agent.crew_out()


func on_hidden(unit: PoliceUnit, agent: UnitAgent) -> void:
	for man: UnitOfficer in agent.officers:
		if man.is_down:
			_send_to_hospital(unit, man.officer, UnitOutcomes.wound_level(sim.cfg, sim.rng.randf()))


## An officer of [param unit] was hit: light = sits for a minute; worse = the ambulance takes him (days off).
func on_officer_down(unit: PoliceUnit, who: UnitOfficer) -> void:
	var level: StringName = UnitOutcomes.wound_level(sim.cfg, sim.rng.randf())
	if level == &"light":
		sim.say(unit, "OFF_SAY_WOUND_LIGHT", {"officer": who.officer.get_last_name()}, RadioSystem.PRIORITY_URGENT)
		sim.force.wound_officer(who.officer, level)
		who.sit_for(UnitOfficer.LIGHT_SIT_S)
		return
	sim.say(unit, "OFF_SAY_WOUND_AMBULANCE", {"officer": who.officer.get_last_name(), "place": get_place(who.global_position)}, RadioSystem.PRIORITY_URGENT)
	if sim.has_meta(&"services"):
		var services: Object = sim.get_meta(&"services") as Object
		services.call(&"send_ambulance", who.global_position, who, func() -> void: _send_to_hospital(unit, who.officer, level))
	else:
		_send_to_hospital(unit, who.officer, level)


func _send_to_hospital(unit: PoliceUnit, officer: Officer, level: StringName) -> void:
	if officer.status == Officer.STATUS_HOSPITAL:
		return
	sim.force.wound_officer(officer, level)
	var agent: UnitAgent = sim.get_agent(unit)
	if agent == null:
		return
	for man: UnitOfficer in agent.officers.duplicate():
		if man.officer == officer:
			agent.officers.erase(man)
			man.queue_free()


# --- helpers -------------------------------------------------------------------------------------------------------------

func _names(unit: PoliceUnit) -> Dictionary:
	return {"unit": unit.get_call_sign(), "player": RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT)}


func _player_vehicle() -> Node3D:
	if sim.world != null and sim.world.has_method(&"get_player_vehicle"):
		return sim.world.call(&"get_player_vehicle") as Node3D
	return null


func _station_door(from: Vector3) -> Vector3:
	var door: Vector3 = OfficerForce.get_station_position()
	return door if door.distance_to(from) < 60.0 else from


func _repair_at_station(unit: PoliceUnit) -> void:
	if unit.damage <= 0:
		return
	var price: int = EconomySystem.get_price(unit.vehicle)
	var cost: int = roundi(float(maxi(price, 0)) * 0.1) * unit.damage
	if cost <= 0 or EconomySystem.pay_expense(EconomySystem.WALLET_STATION, cost, &"vehicle_repair", true):
		unit.damage = 0


func _foot_of_camera(task: UnitTask) -> Vector3:
	var at: Vector3 = CameraSystem.get_point_position(task.camera_id)
	return Vector3(at.x, task.position.y, at.z) if at != Vector3.ZERO else task.position


func _people_near(at: Vector3, radius: float) -> bool:
	for kid: Vector3 in KidSafety.get_kid_points(sim.get_tree()):
		if kid.distance_to(at) < radius:
			return true
	var life: Object = sim.world.get(&"life") as Object if sim.world != null else null
	var crowds: Array = life.get(&"crowds") as Array if life != null and life.get(&"crowds") is Array else []
	for crowd: Variant in crowds:
		if is_instance_valid(crowd) and crowd is PedestrianCrowd:
			for p: Vector3 in (crowd as PedestrianCrowd).get_road_positions():
				if p.distance_to(at) < radius:
					return true
	return false


## Half the width of the road at [param at] (the city's roads differ), or of the layout's first street.
func half_road(at: Vector3 = Vector3.INF) -> float:
	var city: Object = sim.world.get(&"city") as Object if sim.world != null else null
	if city != null and at.is_finite():
		var near: Dictionary = CityRoads.nearest_link(at, 1)
		if not near.is_empty():
			return CityRoads.get_network().links[int(near["link"])].road.half
	var layout: DistrictLayout = sim.world.get(&"layout") as DistrictLayout if sim.world != null else null
	return float(layout.streets[0].get("half_road", 7.0)) if layout != null and not layout.streets.is_empty() else 7.0


func lane_offset() -> float:
	var settings: Object = sim.world.get(&"settings") as Object if sim.world != null else null
	var value: Variant = settings.get(&"lane_offset_m") if settings != null else null
	return float(value) if value != null else 2.6


## "Street 6 corner of Liberty Avenue" for a world point.
func get_place(at: Vector3) -> String:
	return PlaceNames.describe(sim.world.get(&"layout") as DistrictLayout if sim.world != null else null, at)


## Text key of the compass direction of a movement (north = -Z).
static func direction_key(move: Vector3) -> String:
	if Vector2(move.x, move.z).length() < 1.0:
		return "OFF_DIR_HERE"
	if absf(move.x) > absf(move.z):
		return "OFF_DIR_EAST" if move.x > 0.0 else "OFF_DIR_WEST"
	return "OFF_DIR_SOUTH" if move.z > 0.0 else "OFF_DIR_NORTH"

extends Node
## Play tests of the officer force in the real game world (docs/handoff/officers.md):
##   godot --headless --fixed-fps 30 --path . -s res://tests/play/play_officers.gd -- [filter]
## Every play_*() scenario boots or reuses the world, orders units through the radio wheel (RadioSystem.send_command, the
## same path as the Q key) and waits for the result in simulated time. Exit code 0 = all passed.

const WORLD_SCENE: String = "res://world/game/game_world.tscn"
## Physics frames per simulated second (project setting; --fixed-fps 30 = two of them in every drawn frame).
const FPS: float = 60.0
## The 24 call types of partC (and the boy with the spray can): scenarios "call_<id>", played by the bot below.
const CALL_TYPES: Array[String] = ["shoplifting", "pickpocket", "burglary", "villa_burglary", "car_theft", "bag_snatch", "street_fight",
	"shots_heard", "alarm", "accident", "reckless_driver", "illegal_race", "unit_needs_help", "fire", "lost_child", "elderly_help",
	"elder_scam", "graffiti", "graffiti_kid", "night_noise", "suspicious_object", "broken_light", "suspicious_truck", "suspicious_boat",
	"animal_on_road"]
const NIGHT_CALLS: Array[String] = ["burglary", "villa_burglary", "shots_heard", "alarm", "illegal_race", "night_noise", "suspicious_truck",
	"suspicious_boat"]

var world: GameWorld = null
var office: OfficerWorld = null
var force: OfficerForce = null
var sim: UnitSim = null
var calls: DispatchDirector = null
var _fails: Array[String] = []
var _checks: int = 0
## "--seed=N" after the filter: other places and people.
var play_seed: int = 11
var _name: String = ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var filter: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			filter = arg
		elif arg.begins_with("--seed="):
			play_seed = int(arg.trim_prefix("--seed="))
	var names: Array[String] = []
	for method: Dictionary in get_method_list():
		var method_name: String = str(method["name"])
		if method_name.begins_with("play_") and (filter.is_empty() or method_name.contains(filter)):
			names.append(method_name)
	for type_id: String in CALL_TYPES:
		if filter.is_empty() or ("call_" + type_id).contains(filter):
			names.append("call_" + type_id)
		if filter.is_empty() or ("unit_" + type_id).contains(filter):
			names.append("unit_" + type_id)
	for method_name: String in names:
		_name = method_name
		var before: int = _fails.size()
		var started: int = Time.get_ticks_msec()
		await start_world()
		if method_name.begins_with("call_"):
			await _run_call(StringName(method_name.trim_prefix("call_")))
		elif method_name.begins_with("unit_"):
			await _run_unit_call(StringName(method_name.trim_prefix("unit_")))
		else:
			await call(method_name)
		await end_world()
		print("%s %s (%.1f s)" % ["PASS" if _fails.size() == before else "FAIL", method_name, float(Time.get_ticks_msec() - started) / 1000.0])
	print("== play_officers: %d scenarios, %d checks, %d failed ==" % [names.size(), _checks, _fails.size()])
	for fail: String in _fails:
		print("   FAILED: ", fail)
	await stop_sounds()
	get_tree().quit(1 if not _fails.is_empty() else 0)


## Music and radio still play when the last scenario ends: the sound thread needs a moment to let go of them.
func stop_sounds() -> void:
	AudioDirector.process_mode = Node.PROCESS_MODE_DISABLED
	for type: String in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for player: Node in get_tree().root.find_children("*", type, true, false):
			player.call(&"stop")
	for i: int in 6:
		await get_tree().process_frame
		OS.delay_msec(40)


# --- helpers ---------------------------------------------------------------------------------------------------

func ok(condition: bool, text: String) -> bool:
	_checks += 1
	if not condition:
		_fails.append("%s: %s" % [_name, text])
		print("   not ok: ", text)
		var last: Array[String] = []
		for entry: Dictionary in RadioSystem.log_entries.slice(-6):
			last.append(str(entry["text_key"]))
		print("      radio: ", ", ".join(last), " | request: ", RadioSystem.active_request.get("text_key", "-"))
	return condition


## Boots a fresh world after mission 0.1 with a rank-9 player.
func start_world(rank: int = 9) -> void:
	seed(12345)
	OfficerForce.shared().reset_state()
	PartnerBond.shared().reset_state()
	MissionManager.reset()
	RadioSystem.reset()
	EconomySystem.reset_state()
	CrimeSystem.reset_state()
	RankSystem.reset_state()
	GameState.flags.clear()
	GameState.quality_level = 0
	GameState.set_flag(&"unlock_monitor_corner", true)
	GameState.set_flag(&"unlock_dispatch_calls", true)
	TimeWeather.set_hour(11.0)
	RankSystem.rank = rank
	MissionManager.completed_missions.append(&"m_0_1")
	world = (load(WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	world.show_briefing = false
	world.enable_autosave = false
	world.capture_mouse = false
	world.restore_saved_state = false
	world.record_world_state = false
	add_child(world)
	await wait_frames(4)
	office = OfficerWorld.find(get_tree())
	force = OfficerForce.shared()
	sim = office.sim
	sim.rng.seed = 5
	office.reports.enabled = false
	calls = get_tree().get_first_node_in_group(&"dispatch_director") as DispatchDirector
	if calls != null:
		calls.next_call_s = 1.0e9
		calls.generator.rng.seed = play_seed
		calls.next_street_crime_s = 1.0e9


func end_world() -> void:
	remove_child(world)
	world.queue_free()
	world = null
	RadioSystem.reset()
	await wait_frames(3)


func wait_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


## Waits until [param condition] is true or [param seconds] of simulated time passed. Returns whether it came true.
func wait_for(condition: Callable, seconds: float) -> bool:
	for i: int in roundi(seconds * FPS):
		if bool(condition.call()):
			return true
		await get_tree().physics_frame
	return bool(condition.call())


## A patrol unit with two good officers at [param at] on patrol in the South Quarter.
func add_unit(at: Vector3, kind: StringName = OfficerConfig.KIND_PATROL, skill: int = 8) -> PoliceUnit:
	var unit: PoliceUnit = force.add_loaned_unit(kind, maxi(int(force.cfg.kind_row(kind).get("crew", 1)), 2 if kind == OfficerConfig.KIND_PATROL else 1), skill)
	unit.loaned = false
	unit.home_district = 0
	unit.vehicle = &"new_cruiser"
	unit.position = sim.routes.snap_to_road(at).origin
	unit.set_state(PoliceUnit.STATE_PATROL)
	force.units_changed.emit()
	return unit


func player_at(at: Vector3) -> void:
	world.player.global_position = at + Vector3.UP * 0.4
	world.player.velocity = Vector3.ZERO
	await wait_frames(4)


## Centre of the junction nearest to [param at].
func junction(at: Vector3) -> Vector3:
	return sim.routes.nearest_junction(at)


# --- scenarios ----------------------------------------------------------------------------------------------------

## A unit is ordered to a point by the wheel, drives there with its two men and gets out.
func play_unit_moves_to_mark() -> void:
	var j: Vector3 = junction(world.player.global_position)
	await player_at(j + Vector3(9.5, 0.0, 9.5))
	var unit: PoliceUnit = add_unit(j + Vector3(-90.0, 0.0, 0.0))
	ok(await wait_for(func() -> bool: return sim.get_agent(unit) != null, 3.0), "the unit near the player is real")
	RadioSystem.place_mark(j + Vector3(40.0, 0.0, 6.0))
	ok(RadioSystem.send_command(unit.id, &"move_to"), "wheel command accepted")
	var there: bool = await wait_for(func() -> bool: return unit.state == PoliceUnit.STATE_HOLD, 90.0)
	ok(there, "arrived, state %s at %s" % [unit.state, unit.position])
	var agent: UnitAgent = sim.get_agent(unit)
	if ok(agent != null, "still visible"):
		ok(agent.is_crew_out() and agent.officers.size() == 2, "two men out of the car")
		ok(agent.vehicle.global_position.distance_to(j + Vector3(40.0, 0.0, 6.0)) < 14.0, "car stands at the mark")
	# "Join me".
	ok(RadioSystem.send_command(unit.id, &"follow_me"), "follow me")
	var with_him: bool = await wait_for(func() -> bool:
		return agent != null and is_instance_valid(agent) and not agent.officers.is_empty() and agent.officers[0].follows_player \
				and agent.officers[0].global_position.distance_to(world.player.global_position) < 6.0, 90.0)
	ok(with_him, "the men walk with the player")


## A suspect flees in a car; the roadblock across the junction stops him and he ends in a cell.
func play_roadblock_stops_a_car() -> void:
	var j: Vector3 = junction(world.player.global_position)
	await player_at(j + Vector3(10.5, 0.0, 10.5))
	var unit: PoliceUnit = add_unit(j + Vector3(0.0, 0.0, 70.0))
	RadioSystem.place_mark(j)
	ok(RadioSystem.send_command(unit.id, &"roadblock"), "roadblock ordered")
	ok(await wait_for(func() -> bool: return unit.task != null and unit.task.phase == UnitTask.PHASE_HOLD, 90.0), "roadblock stands (state %s)" % unit.state)
	var agent: UnitAgent = sim.get_agent(unit)
	if not ok(agent != null and agent.props.size() == 1, "barriers and cones are on the road"):
		return
	ok(absf(agent.vehicle.global_basis.z.dot(Vector3(sin(unit.task.yaw), 0.0, cos(unit.task.yaw)))) < 0.2, "the car stands across")
	var road: Vector3 = Vector3(sin(unit.task.yaw), 0.0, cos(unit.task.yaw))
	var from: Vector3 = j - road * 95.0
	var car: UnitVehicle = UnitVehicle.create(UnitVehicleModel.UNMARKED, false)
	car.name = "GetawayCar"
	car.add_to_group(&"suspect_vehicles")
	world.world_root.add_child(car)
	car.place(Transform3D(Basis(Vector3.UP, atan2(road.x, road.z)), sim.routes.snap_to_road(from).origin))
	var thief: Suspect = world.spawn_suspect({"id": &"runner", "archetype": &"thief", "position": car.global_position + Vector3(1.5, 0.0, 0.0),
			"may_shoot": false, "courage": 0.3, "report_to_mission": false, "vehicle": car, "route": [j + road * 120.0],
			"escape_distance_m": 900.0}) as Suspect
	await wait_frames(3)
	thief.vehicle = car
	thief.call(&"_enter_getaway_car")
	ok(thief.mode == Suspect.Mode.DRIVING, "he drives")
	ok(await wait_for(func() -> bool: return thief.mode != Suspect.Mode.DRIVING, 30.0), "the roadblock stopped his car")
	ok(car.global_position.distance_to(j) < 22.0, "stopped at the roadblock (%.1f m)" % car.global_position.distance_to(j))
	ok(await wait_for(func() -> bool: return not is_instance_valid(thief) or thief.arrestable.is_arrested(), 60.0), "arrested by the unit")
	ok(await wait_for(func() -> bool: return StationCells.get_used() == 1, 240.0), "sits in the station's cell (unit %s)" % unit.state)


## "Transport suspect": a cuffed man on the street is walked to the car, driven to the station and booked.
func play_transport_to_the_cells() -> void:
	var j: Vector3 = junction(world.player.global_position)
	await player_at(j + Vector3(10.5, 0.0, 10.5))
	var unit: PoliceUnit = add_unit(j + Vector3(-80.0, 0.0, 0.0))
	var man: Suspect = world.spawn_suspect({"id": &"cuffed", "archetype": &"thief", "position": j + Vector3(14.0, 0.0, 9.5), "report_to_mission": false}) as Suspect
	await wait_frames(3)
	man.arrestable.force_state(ArrestableComponent.State.CUFFED)
	RadioSystem.place_mark(man.global_position, &"cuffed", &"person")
	ok(RadioSystem.send_command(unit.id, &"transport"), "transport ordered")
	ok(await wait_for(func() -> bool: return unit.prisoners == 1, 120.0), "he sits in the car (state %s)" % unit.state)
	ok(await wait_for(func() -> bool: return StationCells.get_used() == 1 and unit.prisoners == 0, 240.0), "booked (state %s)" % unit.state)
	ok(not is_instance_valid(man), "gone from the street")
	ok(await wait_for(func() -> bool: return unit.state == PoliceUnit.STATE_PATROL, 30.0), "back on patrol")


## Pursue a runner on foot, far away as data and near as real people.
## Where a unit is and what holds it (after a failure).
func _print_unit(unit: PoliceUnit, goal: Vector3) -> void:
	var agent: UnitAgent = sim.get_agent(unit)
	var text: String = "      unit at %s, %.0f m from its goal %s" % [unit.position.snappedf(0.1), unit.position.distance_to(goal), goal.snappedf(0.1)]
	if agent != null:
		var car: UnitVehicle = agent.vehicle
		text += ", car driving %s speed %.1f gap %.1f blocked %.1f direct %s target %s route %s offset %.0f" % [car.driving, car.speed, car._gap, car.blocked_s, car._direct,
				car.chase_target, car.route.length if car.route != null else -1.0, car.offset]
	if unit.task != null:
		text += ", task %s phase %s elapsed %.0f" % [unit.task.kind, unit.task.phase, unit.task.elapsed_s]
	print(text)


func play_pursue_runner() -> void:
	var j: Vector3 = junction(world.player.global_position)
	await player_at(j + Vector3(10.5, 0.0, 10.5))
	var unit: PoliceUnit = add_unit(j + Vector3(-70.0, 0.0, 0.0))
	var man: Suspect = world.spawn_suspect({"id": &"runner2", "archetype": &"thief", "position": j + Vector3(60.0, 0.0, 9.5), "may_shoot": false,
			"courage": 0.4, "report_to_mission": false, "escape_distance_m": 900.0}) as Suspect
	await wait_frames(3)
	RadioSystem.place_mark(man.global_position, &"runner2", &"person")
	ok(RadioSystem.send_command(unit.id, &"pursue"), "pursue ordered")
	ok(await wait_for(func() -> bool: return not is_instance_valid(man) or man.arrestable.is_arrested(), 150.0), "caught (mode %s, unit %s)" % [man.mode if is_instance_valid(man) else -1, unit.state])
	if is_instance_valid(man) and not man.arrestable.is_arrested():
		_print_unit(unit, man.global_position)
	ok(await wait_for(func() -> bool: return unit.arrests >= 1, 5.0), "counted for the unit")


# --- the bot that plays a call with the real keys --------------------------------------------------------------------------

var _jumps: int = 0
var _side_tries: int = 0
var _behind_s: float = 0.0
## False = only follow (the reckless driver has to stop by himself).
var blocks_road: bool = true


## Offers a call of [param type_id], says Y, drives there and does what the scene asks until it is closed.
func _run_call(type_id: StringName) -> void:
	TimeWeather.set_hour(22.0 if NIGHT_CALLS.has(String(type_id)) else 13.0)
	if type_id == &"suspicious_boat":
		_add_test_quay()
	var trust: float = CrimeSystem.get_trust(0)
	var xp: int = RankSystem.xp
	var funds: int = EconomySystem.station_funds
	var dispatch_call: DispatchCall = calls.force_call(type_id)
	if not ok(dispatch_call != null, "a call of the type is made"):
		return
	if type_id == &"unit_needs_help":
		add_unit(dispatch_call.position + Vector3(260.0, 0.0, 0.0))
	press(&"radio_yes")
	ok(await wait_for(func() -> bool: return calls.active_call == dispatch_call, 2.0), "Y takes it")
	# Drives there: the police car stands at the kerb 45 m away, he walks the rest.
	var road_dir: Vector3 = Vector3(sin(dispatch_call.road_yaw), 0.0, cos(dispatch_call.road_yaw)) if dispatch_call.road_yaw != 0.0 or dispatch_call.type.place_mode != &"lot" else Vector3(cos(dispatch_call.yaw), 0.0, -sin(dispatch_call.yaw))
	var side: Vector3 = dispatch_call.position - road_dir * 44.0
	world.car.global_transform = Transform3D(Basis(Vector3.UP, atan2(road_dir.x, road_dir.z)), sim.routes.snap_to_road(side - road_dir * 8.0).origin + Vector3.UP * 0.4)
	await player_at(side)
	_jumps = 0
	_behind_s = 0.0
	blocks_road = type_id != &"reckless_driver"
	for i: int in 15:
		if dispatch_call.state == DispatchCall.STATE_EN_ROUTE and dispatch_call.outcome == &"":
			await _walk(func() -> Vector3: return dispatch_call.position if dispatch_call.state == DispatchCall.STATE_EN_ROUTE else world.player.global_position, 4.0, true, 2.0)

	var time_s: float = 0.0
	while dispatch_call.outcome == &"" and time_s < 420.0:
		var before: int = Engine.get_physics_frames()
		if dispatch_call.state == DispatchCall.STATE_TRANSPORT:
			# "Another unit takes him": he walks away.
			_release_all()
			await player_at(side - road_dir * 420.0)
			await wait_frames(30)
		else:
			var scene: CallScene = calls.scene
			var action: Dictionary = scene.get_bot_action() if scene != null and not scene.is_done() else _plain_action(dispatch_call)
			if dispatch_call.state == DispatchCall.STATE_EN_ROUTE:
				action = {"do": &"go", "at": dispatch_call.position}
			if OS.get_cmdline_user_args().has("--verbose-bot"):
				var goal: Variant = action.get("target", action.get("at"))
				print("      %5.1f %s %s at %s d %.1f | player %s mode %d | %s" % [time_s, action["do"], (goal as Node).name if goal is Node and is_instance_valid(goal) else str(goal),
						(goal as Node3D).global_position if goal is Node3D and is_instance_valid(goal) else Vector3.ZERO,
						world.player.global_position.distance_to((goal as Node3D).global_position) if goal is Node3D and is_instance_valid(goal) else -1.0,
						world.player.global_position, world.player.mode, dispatch_call.hint_key])
			await _do(action)
		time_s += float(Engine.get_physics_frames() - before) / FPS
	_release_all()
	ok(dispatch_call.outcome == DispatchCall.OUTCOME_RESOLVED, "solved (outcome '%s', state %s, hint '%s', arrested %d of %d, %.0f s)" % [dispatch_call.outcome,
			dispatch_call.state, dispatch_call.hint_key, dispatch_call.arrested_count, dispatch_call.suspects_count, time_s])
	ok(RankSystem.xp > xp and EconomySystem.station_funds > funds, "paid: %d XP, $%d" % [RankSystem.xp - xp, EconomySystem.station_funds - funds])
	ok(_jumps <= 2, "walked by himself (%d rescues)" % _jumps)
	print("      trust events ", dispatch_call.result.get("trust_events", []))
	print("   %s: %.0f s, %d XP, $%d, trust %+.0f, crime %+.1f, arrested %d, rescues %d" % [type_id, time_s, RankSystem.xp - xp, EconomySystem.station_funds - funds,
			CrimeSystem.get_trust(0) - trust, float(dispatch_call.result.get("crime", 0.0)), dispatch_call.arrested_count, _jumps])
	if calls.scene != null:
		ok(false, "the scene is cleared")


## A patrol unit gets the call from the wheel ("take the call") and solves it before the player's eyes.
func _run_unit_call(type_id: StringName) -> void:
	TimeWeather.set_hour(22.0 if NIGHT_CALLS.has(String(type_id)) else 13.0)
	if type_id == &"suspicious_boat":
		_add_test_quay()
	var dispatch_call: DispatchCall = calls.generate_call(type_id)
	if not ok(dispatch_call != null, "a call of the type is made"):
		return
	await player_at(dispatch_call.position + Vector3(sin(dispatch_call.yaw), 0.0, cos(dispatch_call.yaw)) * 1.5 + Vector3(cos(dispatch_call.yaw), 0.0, -sin(dispatch_call.yaw)) * 38.0)
	ok(calls.queue_for_units(dispatch_call), "Shalom asks all units")
	var funds: int = EconomySystem.station_funds
	var xp: int = RankSystem.xp
	var unit: PoliceUnit = add_unit(dispatch_call.position + Vector3(170.0, 0.0, 0.0), OfficerConfig.KIND_SEA if type_id == &"suspicious_boat" else OfficerConfig.KIND_PATROL, 9)
	if type_id == &"unit_needs_help":
		add_unit(dispatch_call.position + Vector3(-190.0, 0.0, 0.0))
	await wait_frames(20)
	ok(RadioSystem.send_command(unit.id, &"take_call"), "\"take the call\" on the wheel")
	ok(dispatch_call.unit_id != &"" and calls.unit_jobs.has(dispatch_call.id), "the unit has it")
	var waited: float = 0.0
	while dispatch_call.outcome == &"" and waited < 400.0:
		await wait_frames(30)
		waited += 0.5
		if OS.get_cmdline_user_args().has("--verbose-bot") and int(waited * 2.0) % 10 == 0:
			var job: DispatchDirector.UnitJob = calls.unit_jobs.get(dispatch_call.id) as DispatchDirector.UnitJob
			var agent: UnitAgent = sim.get_agent(unit)
			var men: String = ""
			if agent != null:
				for man: UnitOfficer in agent.officers:
					men += " %s@%.0f,%.0f" % [man.order, man.global_position.x - dispatch_call.position.x, man.global_position.z - dispatch_call.position.z]
			if job != null:
				for node: Node3D in job.suspects:
					if is_instance_valid(node) and node is Suspect:
						var man: Suspect = node as Suspect
						var ride: Node3D = man.vehicle
						men += " | %s@%.0f,%.0f lod %d wish %.1f mode %d state %d car %.1f m speed %.1f close %s" % [man.name, man.global_position.x - dispatch_call.position.x, man.global_position.z - dispatch_call.position.z, man.lod.level, man._desired_velocity.length(), man.mode, man.arrestable.state, agent.vehicle.global_position.distance_to(ride.global_position) if ride != null and agent != null else -1.0,
								(ride.get_node("GetawayDriver") as GetawayDriver).speed if ride != null and ride.has_node("GetawayDriver") else -1.0, job.chase.data.get("close_s", "-")]
			print("      %5.1f unit %s at %.0f m visible %s men%s | scene %s time %.0f" % [waited, unit.state, unit.position.distance_to(dispatch_call.position), agent != null, men,
					job != null and job.scene != null, job.work_s if job != null else -1.0])
	if dispatch_call.outcome == DispatchCall.OUTCOME_ESCAPED and sim.get_agent(unit) == null:
		# Out of sight the crew's skill decides, and sometimes he gets away.
		print("   %s by a unit out of sight: %.0f s, he got away" % [type_id, waited])
		return
	ok(dispatch_call.outcome == DispatchCall.OUTCOME_RESOLVED, "solved by the unit ('%s' after %.0f s, unit %s)" % [dispatch_call.outcome, waited, unit.state])
	ok(EconomySystem.station_funds - funds == roundi(float(dispatch_call.money) * 0.5), "half the money: $%d of $%d" % [EconomySystem.station_funds - funds, dispatch_call.money])
	ok(RankSystem.xp == xp, "the XP is the officers', not the player's")
	print("   %s by a unit: %.0f s, arrested %d" % [type_id, waited, dispatch_call.arrested_count])
	var back: bool = false
	for i: int in 52:
		back = await wait_for(func() -> bool: return unit.state == PoliceUnit.STATE_PATROL, 5.0)
		if back:
			break
		if OS.get_cmdline_user_args().has("--verbose-bot"):
			print("      %s" % _describe_unit(unit))
	ok(back, "back on patrol (state %s)" % unit.state)


## One line for --verbose-bot: the task, the men and the prisoner.
func _describe_unit(unit: PoliceUnit) -> String:
	var agent: UnitAgent = sim.get_agent(unit)
	var task: UnitTask = unit.task
	var text: String = "%s at %.0f,%.0f prisoners %d" % [unit.state, unit.position.x, unit.position.z, unit.prisoners]
	if task != null:
		text += " | task %s phase %s %.0f s loaded %s" % [task.kind, task.phase, task.elapsed_s, task.data.get("loaded", "-")]
	if agent == null:
		return text + " | out of sight"
	text += " | car %.1f,%.1f yaw %.2f" % [agent.vehicle.global_position.x, agent.vehicle.global_position.z, agent.vehicle.global_rotation.y]
	var car: UnitVehicle = agent.vehicle
	text += " driving %s speed %.1f of %.1f offset %.1f of %.1f blocked %.0f s crew in %s rolling %s" % [car.driving, car.speed, car.max_speed, car.offset,
			car.route.length if car.route != null else -1.0, car.blocked_s, agent.crew_in(0.0), task.data.get("rolling", "-") if task != null else "-"]
	for man: UnitOfficer in agent.officers:
		text += " | %s@%.1f,%.1f %s" % [man.order, man.global_position.x, man.global_position.z, "in" if man.vehicle != null else "out"]
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		var man: Suspect = node as Suspect
		if man != null and man.arrestable.is_arrested():
			text += " | cuffed@%.1f,%.1f mode %d escort %s" % [man.global_position.x, man.global_position.z, man.mode, man.escort_officer != null]
	return text


## A call without a scene of its own: arrest who is there, or talk to the boy.
func _plain_action(_call: DispatchCall) -> Dictionary:
	for node: Node3D in calls.get_active_suspects():
		if node is KidBrain:
			var talk: Interactable = _find_interactable(node)
			if talk != null and talk.global_position.distance_to(world.player.global_position) < 6.0:
				return {"do": &"interact", "target": talk}
			if node.global_position.distance_to(world.player.global_position) < 14.0 and (node as KidBrain).mode == KidBrain.Mode.RUN:
				return {"do": &"shout"}
			return {"do": &"go", "at": node.global_position}
		elif node is Suspect and (node as Suspect).is_at_large():
			return {"do": &"arrest", "target": node}
	return CallScene.BOT_WAIT


func _find_interactable(node: Node) -> Interactable:
	for child: Node in node.find_children("*", "Interactable", true, false):
		if (child as Interactable).enabled:
			return child as Interactable
	return null


func _add_test_quay() -> void:
	var spot: Vector3 = calls.generator.lot_front(calls.layout.lots[3])["position"] as Vector3
	calls.layout.locations.append({"id": &"loc_quay_test", "position": spot, "yaw": calls.generator.lot_front(calls.layout.lots[3])["yaw"]})


func press(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	var up: InputEventAction = InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event.call_deferred(up)


func _release_all() -> void:
	for action: StringName in [&"move_forward", &"move_left", &"move_right", &"sprint", &"interact", &"takedown_cuff", &"shout"]:
		Input.action_release(action)


func _do(action: Dictionary) -> void:
	var player: PlayerController = world.player as PlayerController
	if action["do"] != &"drive_after" and world.driving:
		world.car.freeze = false
		if not world.exit_car():
			await wait_frames(5)
			return
	match action["do"] as StringName:
		&"interact":
			var point: Interactable = action["target"] as Interactable
			if not is_instance_valid(point):
				await wait_frames(5)
				return
			if not await _walk(func() -> Vector3: return point.global_position if is_instance_valid(point) else player.global_position, point.range_m * 0.6, not action.get("slow", false) or point.global_position.distance_to(player.global_position) > 9.0, 1.0 if action.get("slow", false) else 4.0):
				return
			_release_all()
			await wait_frames(3)
			if not is_instance_valid(point) or not point.enabled:
				return
			player.set_facing_yaw(_yaw_to(point.global_position))
			Input.action_press(&"interact")
			await wait_frames(4)
			if OS.get_cmdline_user_args().has("--verbose-bot"):
				var held: Interactable = player.get("_interactable") as Interactable
				print("        holds ", held.get_path() if held != null else NodePath(), " prompt ", held.prompt_key if held != null else "", " ", held.get_hold_seconds() if held != null else 0.0, " wanted ", point.get_hold_seconds() if is_instance_valid(point) else -1.0)
			await wait_for(func() -> bool: return not is_instance_valid(point) or not point.enabled or player.mode == PlayerController.Mode.NORMAL, point.get_hold_seconds() + 1.5)
			Input.action_release(&"interact")
			await wait_frames(4)
		&"go", &"walk":
			var goal: Vector3 = action["at"] as Vector3
			await _walk(func() -> Vector3: return goal, 1.2, action["do"] == &"go", 2.0)
			await wait_frames(4)
		&"shout":
			await _tap(&"shout")
		&"arrest":
			await _arrest(action["target"] as Suspect)
		&"drive_after":
			await _drive_after(action["target"] as Node3D)
		_:
			_release_all()
			await wait_frames(10)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await wait_frames(2)
	Input.action_release(action)
	await wait_frames(8)


func _yaw_to(at: Vector3) -> float:
	var to: Vector3 = at - world.player.global_position
	return atan2(-to.x, -to.z)


## Runs with the W key towards a moving goal, round corners when stuck. True = there.
func _walk(goal: Callable, stop_m: float, run: bool, limit_s: float) -> bool:
	var player: PlayerController = world.player as PlayerController
	var last: Vector3 = player.global_position
	var stuck: int = 0
	var round_yaw: float = 0.0
	var round_frames: int = 0
	for i: int in roundi(limit_s * FPS):
		var at: Vector3 = goal.call() as Vector3
		var left: float = Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()
		if left <= stop_m:
			_release_all()
			return true
		round_frames -= 1
		player.set_view(_yaw_to(at) + (round_yaw if round_frames > 0 else 0.0), 0.0)
		Input.action_press(&"move_forward")
		if run and left > 2.5:
			Input.action_press(&"sprint")
		else:
			Input.action_release(&"sprint")
		if i % 24 == 23:
			if player.global_position.distance_to(last) < 0.4:
				stuck += 1
				# Goes round it: first to one side, then to the other, wider every time.
				_side_tries += 1
				round_yaw = (1.35 if _side_tries % 2 == 1 else -1.35) + 0.25 * float(_side_tries % 3 - 1)
				round_frames = 40 + 24 * mini(_side_tries, 5)
				if _side_tries >= 9:
					_side_tries = 0
					# A rescue: round the obstacle in one step (counted).
					_jumps += 1
					stuck = 0
					await player_at(player.global_position.move_toward(at, 5.0))
			last = player.global_position
		await get_tree().physics_frame
	return false


func _arrest(man: Suspect) -> void:
	var player: PlayerController = world.player as PlayerController
	if not is_instance_valid(man):
		await wait_frames(5)
		return
	var where: Callable = func() -> Vector3: return man.global_position if is_instance_valid(man) else player.global_position
	var state: int = man.arrestable.state
	var distance: float = man.global_position.distance_to(player.global_position)
	if state in [ArrestableComponent.State.KNEELING, ArrestableComponent.State.DOWN]:
		if await _walk(where, 1.0, true, 4.0) and is_instance_valid(man):
			_release_all()
			await wait_frames(4)
			player.set_facing_yaw(_yaw_to(man.global_position))
			Input.action_press(&"takedown_cuff")
			await wait_for(func() -> bool: return not is_instance_valid(man) or man.arrestable.is_arrested(), 2.6)
			Input.action_release(&"takedown_cuff")
			await wait_frames(4)
		return
	if distance > 15.0:
		await _walk(where, 12.0, true, 3.0)
		return
	if state == ArrestableComponent.State.FLEEING and distance < 2.6:
		player.set_facing_yaw(_yaw_to(man.global_position))
		Input.action_press(&"takedown_cuff")
		await wait_frames(2)
		Input.action_release(&"takedown_cuff")
		await wait_frames(20)
		return
	if state == ArrestableComponent.State.FLEEING:
		await _walk(where, 2.2, true, 2.0)
		return
	await _tap(&"shout")
	await wait_frames(25)


## A good driver: the police car (siren on) stays right behind the car and beside it when it is slow.
func _drive_after(car: Node3D) -> void:
	if not is_instance_valid(car):
		await wait_frames(5)
		return
	_release_all()
	if not world.driving:
		world.car.global_transform = Transform3D(car.global_basis.orthonormalized(), car.global_position - car.global_basis.z.normalized() * 14.0 + Vector3.UP * 0.4)
		await player_at(world.car.global_position + world.car.global_basis.x * 1.8)
		if not world.enter_car():
			await wait_frames(10)
			return
		world.car.set_siren(true)
		world.car.freeze = true
	# Behind him for a while, then past him and across in front of him.
	_behind_s += 2.0
	var block: bool = blocks_road and _behind_s > 8.0
	for i: int in 120:
		if not is_instance_valid(car) or not world.driving:
			return
		var forward: Vector3 = car.global_basis.z.normalized()
		var spot: Vector3 = car.global_position + (forward * 7.5 if block else forward * -7.0) + Vector3.UP * 0.3
		if block and i > 50:
			spot = world.car.global_position
		elif block and world.car.global_position.distance_to(spot) > 7.0:
			spot += car.global_basis.x.normalized() * -3.2
		world.car.global_position = world.car.global_position.move_toward(spot, 34.0 / FPS)
		world.car.global_basis = car.global_basis.orthonormalized().rotated(Vector3.UP, PI * 0.5 if block and i > 30 else 0.0)
		await get_tree().physics_frame


# --- partners -------------------------------------------------------------------------------------------------------------------

func _hidden_man(id: StringName, at: Vector3, more: Dictionary = {}) -> Suspect:
	var config: Dictionary = {"id": id, "archetype": &"thief", "position": at, "report_to_mission": false, "may_shoot": false, "courage": 0.3}
	config.merge(more, true)
	return world.spawn_suspect(config) as Suspect


## Meir and Raam wait at the station until they are called (WorldPeople): now both men and the dog are with the player.
func call_partners() -> void:
	for id: StringName in [&"rafi", &"meir"]:
		office.get_partner(id).give_order(Partner.ORDER_FOLLOW)
	world.people.raam.follow(world.people.meir)
	world.people.gather(world.player.global_position)


## Rafi scans and finds a hidden man; Raam finds him by scent; Meir sends Raam after a runner; not at an armed one.
func play_partner_skills() -> void:
	var j: Vector3 = junction(world.player.global_position)
	await player_at(j + Vector3(12.0, 0.0, 12.0))
	ok(await wait_for(func() -> bool: return office.get_partner(&"rafi") != null and office.get_partner(&"meir") != null, 5.0), "Rafi and Meir are here")
	call_partners()
	var rafi: Partner = office.get_partner(&"rafi")
	var meir: Partner = office.get_partner(&"meir")
	await wait_frames(60)
	var raam: StageDog = meir.skills.get_dog()
	if not ok(raam != null and raam.visible, "Raam is with Meir"):
		return
	ok(await wait_for(func() -> bool: return raam.global_position.distance_to(meir.global_position) < 4.0, 10.0), "beside him (%.1f m)" % raam.global_position.distance_to(meir.global_position))
	var hidden: Suspect = _hidden_man(&"hidden", j + Vector3(24.0, 0.0, 9.5))
	await wait_frames(6)
	hidden.mode = Suspect.Mode.HIDE
	hidden.process_mode = Node.PROCESS_MODE_DISABLED
	# Rafi: scan the area.
	var scans: Array = []
	rafi.skills.scan_finished.connect(func(_p: Partner, found: Array) -> void: scans.append(found))
	ok(RadioSystem.send_command(&"rafi", &"scan_area"), "scan the area")
	ok(rafi.skills.job == &"", "at trust 50 he starts after a moment")
	ok(await wait_for(func() -> bool: return rafi.skills.job == &"scan_area", 2.0), "he scans")
	ok(await wait_for(func() -> bool: return not scans.is_empty(), 40.0), "done")
	ok(not scans.is_empty() and (scans[0] as Array).has(hidden), "found the hidden man")
	ok(RadioSystem.marks.size() >= 1, "marked him")
	RadioSystem.clear_all_marks()
	# Meir: Raam, search.
	var finds: Array = []
	raam.found.connect(func(who: Node3D) -> void: finds.append(who))
	ok(RadioSystem.send_command(&"meir", &"dog_search"), "Raam, search")
	ok(await wait_for(func() -> bool: return finds.has(hidden), 60.0), "Raam found him (mode %d, %.1f m)" % [raam.mode, raam.global_position.distance_to(hidden.global_position)])
	hidden.queue_free()
	# A runner: Raam brings him down, Meir cuffs him.
	raam.follow(meir)
	var runner: Suspect = _hidden_man(&"runner", j + Vector3(20.0, 0.0, 9.5), {"escape_distance_m": 900.0})
	await wait_frames(6)
	runner.arrestable.force_state(ArrestableComponent.State.FLEEING)
	await wait_frames(20)
	RadioSystem.place_mark(runner.global_position, &"runner", &"person")
	ok(RadioSystem.send_command(&"meir", &"send_dog"), "send Raam")
	ok(await wait_for(func() -> bool: return runner.arrestable.state == ArrestableComponent.State.DOWN or runner.arrestable.is_arrested(), 25.0), "Raam holds him (state %d)" % runner.arrestable.state)
	ok(await wait_for(func() -> bool: return runner.arrestable.is_arrested(), 30.0), "Meir cuffs him")
	# Never at a man with a gun.
	var armed: Suspect = _hidden_man(&"armed", j + Vector3(20.0, 0.0, 9.5), {"armed": true})
	await wait_frames(6)
	ok(not meir.skills.send_dog(armed), "not sent at an armed man")
	armed.queue_free()
	# A pat on the head with the E key.
	raam.follow(meir)
	await wait_frames(60)
	var pet: Interactable = raam.get_node("Pet") as Interactable
	await _do({"do": &"go", "at": raam.global_position})
	world.player.set_facing_yaw(_yaw_to(raam.global_position))
	ok(pet != null and pet.enabled, "he can be petted")


## Trust: cold = slow, close = covers by himself; the car talk; leaving a partner alone.
func play_partner_trust() -> void:
	var bond: PartnerBond = PartnerBond.shared()
	ok(await wait_for(func() -> bool: return office.get_partner(&"meir") != null, 5.0), "partners are here")
	call_partners()
	var rafi: Partner = office.get_partner(&"rafi")
	bond.change(&"rafi", -30)
	RadioSystem.send_command(&"rafi", &"hold")
	await wait_frames(60)
	ok(rafi.order == Partner.ORDER_FOLLOW, "cold: a second later he still stands")
	ok(await wait_for(func() -> bool: return rafi.order == Partner.ORDER_HOLD, 1.5), "then he does it")
	bond.change(&"rafi", 60)
	ok(rafi.skills.covers_by_himself(), "80: covers without a word")
	RadioSystem.send_command(&"rafi", &"follow_me")
	ok(await wait_for(func() -> bool: return rafi.order == Partner.ORDER_FOLLOW, 0.4), "quick now")
	# The talk on the road.
	var talks: Array[String] = []
	office.life.talk_started.connect(func(id: String) -> void: talks.append(id))
	office.life._pause_s = 0.0
	await player_at(world.car.global_position + world.car.global_basis.x * 1.9)
	ok(world.enter_car(), "into the car")
	RadioSystem.reset()
	ok(await wait_for(func() -> bool: return not talks.is_empty(), 90.0), "they talk on the road")
	print("      talk: ", talks)
	ok(await wait_for(func() -> bool: return RadioSystem.log_entries.any(func(e: Dictionary) -> bool: return str(e["text_key"]).begins_with("OFF_ROAD")), 20.0), "with subtitles and in the log")
	# He was hit yesterday: a bandage until the morning.
	bond.note_hit(&"meir")
	world.exit_car()
	await wait_frames(60)
	ok(office.get_partner(&"meir").model.skeleton.has_node("Bandage"), "a small bandage on his arm")


# --- roster, wounds, saves, squads ---------------------------------------------------------------------------------------------

## The whole life of recruits through the real clock: hired from the list, a unit on patrol, one is wounded in the street,
## three days in the hospital, back to work.
func play_wounded_officer_returns() -> void:
	GameState.difficulty = 1
	EconomySystem.station_funds = 50000
	force.refresh_list()
	var men: Array[Officer] = []
	for i: int in 2:
		var officer: Officer = force.hire(force.candidates[0].id, force.get_free_picks() > 0)
		if ok(officer != null, "hired %d" % i):
			men.append(officer)
	if men.size() < 2:
		return
	EconomySystem.owned_items["new_cruiser"] = 1
	for man: Officer in men:
		man.status = Officer.STATUS_READY
	var unit: PoliceUnit = force.create_unit(OfficerConfig.KIND_PATROL, men)
	if not ok(unit != null, "a patrol unit"):
		return
	force.assign_district(unit.id, 0)
	ok(unit.home_district == 0, "it patrols the South Quarter")
	unit.position = sim.routes.snap_to_road(world.player.global_position + Vector3(50.0, 0.0, 0.0)).origin
	unit.set_state(PoliceUnit.STATE_PATROL)
	ok(await wait_for(func() -> bool: return sim.get_agent(unit) != null, 20.0), "it drives in the street")
	var agent: UnitAgent = sim.get_agent(unit)
	if agent != null:
		var who: UnitOfficer = agent.officers[0]
		agent.vehicle.stop()
		agent.crew_out()
		await wait_frames(20)
		who.take_hit(500.0)
		ok(await wait_for(func() -> bool: return men[0].status == Officer.STATUS_HOSPITAL or men[1].status == Officer.STATUS_HOSPITAL or who.hit_left_s > 0.0, 3.0), "he is hit and kneels")
	if men[0].status != Officer.STATUS_HOSPITAL:
		force.wound_officer(men[0], &"hurt")
	ok(men[0].status == Officer.STATUS_HOSPITAL, "in the hospital")
	var until: int = men[0].until_day
	ok(until - TimeWeather.day >= 1 and until - TimeWeather.day <= 7, "for %d days" % (until - TimeWeather.day))
	ok(not force.is_on_street(unit) or force.get_crew(unit).any(func(o: Officer) -> bool: return o.is_available()), "the unit goes on without him")
	var guard: int = 0
	while TimeWeather.day < until and guard < 10:
		guard += 1
		TimeWeather.advance_time(24.0 * Constants.REAL_SECONDS_PER_GAME_HOUR)
		await wait_frames(3)
	TimeWeather.advance_time(1.5 * Constants.REAL_SECONDS_PER_GAME_HOUR)
	await wait_frames(6)
	ok(men[0].status != Officer.STATUS_HOSPITAL, "back after his days (status %s, day %d of %d)" % [men[0].status, TimeWeather.day, until])


## A call waits, a unit works on another, the roster has people: all of it is there again in a new world after loading.
func play_save_and_load() -> void:
	EconomySystem.station_funds = 50000
	force.refresh_list()
	var name_before: String = ""
	var officer: Officer = force.hire(force.candidates[0].id, force.get_free_picks() > 0)
	if ok(officer != null, "hired"):
		name_before = officer.get_full_name()
		force.add_xp(officer, 120)
	var waiting: DispatchCall = calls.generate_call(&"broken_light")
	calls.queue_for_units(waiting)
	var unit: PoliceUnit = add_unit(waiting.position + Vector3(300.0, 0.0, 0.0))
	var taken: DispatchCall = calls.generate_call(&"accident")
	calls.queue_for_units(taken)
	ok(calls.assign_unit(taken, unit), "a unit is on its way")
	PartnerBond.shared().change(&"meir", 17)
	await wait_frames(60)
	calls.store_open_calls()
	var state: Dictionary = JSON.parse_string(JSON.stringify(SaveSystem.collect_save_data(1))) as Dictionary
	var place: Vector3 = waiting.position
	await end_world()
	OfficerForce.shared().reset_state()
	PartnerBond.shared().reset_state()
	ok(OfficerForce.shared().officers.is_empty(), "empty before loading")
	GameState.flags.clear()
	SaveSystem.apply_save_data(state)
	world = (load(WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	world.show_briefing = false
	world.enable_autosave = false
	world.capture_mouse = false
	world.restore_saved_state = false
	add_child(world)
	await wait_frames(6)
	force = OfficerForce.shared()
	office = OfficerWorld.find(get_tree())
	calls = get_tree().get_first_node_in_group(&"dispatch_director") as DispatchDirector
	ok(force.officers.size() == 1, "the officer is back")
	if not force.officers.is_empty() and officer != null:
		var back: Officer = force.officers[0]
		ok(back.get_full_name() == name_before and back.xp == officer.xp, "with his name and XP")
	ok(PartnerBond.shared().get_trust(&"meir") == 67, "Meir's trust")
	var kinds: Array[StringName] = []
	for row: DispatchCall in calls.get_open_calls():
		kinds.append(row.get_type_id())
	ok(kinds.has(&"broken_light") and kinds.has(&"accident"), "both calls are open again: %s" % str(kinds))
	for row: DispatchCall in calls.get_open_calls():
		if row.get_type_id() == &"broken_light":
			ok(row.position.distance_to(place) < 0.5, "at the same crossing")


## An operation like 2.8: three teams, four buildings, one with armed guards (asks for help), one kept for the player.
func play_squads_take_the_warehouses() -> void:
	var squads: SquadController = office.squads
	var home: Vector3 = world.player.global_position
	var results: Dictionary = {}
	var help: Array[StringName] = []
	squads.site_resolved.connect(func(id: StringName, result: Dictionary) -> void: results[id] = result)
	squads.help_requested.connect(func(letter: StringName, _site: StringName) -> void: help.append(letter))
	squads.begin(&"play_test")
	var lots: Array[Dictionary] = calls.generator.find_lots([] as Array[StringName], home, 40.0, 160.0)
	var doors: Array[Vector3] = []
	for i: int in 4:
		doors.append(calls.generator.lot_front(lots[(i * 7) % lots.size()])["position"] as Vector3)
	squads.add_site(&"w1", doors[0], {"name_key": "OFF_SITE_TEST", "name_args": {"n": 1}})
	squads.add_site(&"w2", doors[1], {"name_key": "OFF_SITE_TEST", "name_args": {"n": 2}, "guards": 3})
	squads.add_site(&"w3", doors[2], {"name_key": "OFF_SITE_TEST", "name_args": {"n": 3}, "guards": 7, "armed": true})
	squads.add_site(&"w4", doors[3], {"name_key": "OFF_SITE_TEST", "name_args": {"n": 4}, "locked": true})
	for letter: StringName in [&"A", &"B", &"C"]:
		ok(squads.create_team(letter, 4) != null, "team %s" % letter)
	RadioSystem.place_mark(doors[0], &"", &"building")
	ok(RadioSystem.send_command(&"team_a", &"search_building"), "team A by the wheel")
	ok(squads.send(&"B", &"w2"), "team B by the mission")
	ok(squads.send(&"C", &"w3"), "team C by the mission")
	ok(await wait_for(func() -> bool: return results.has(&"w1") and results.has(&"w2"), 240.0), "two buildings done: %s" % str(results.keys()))
	if results.size() < 2:
		for letter: StringName in [&"A", &"B"]:
			var team: SquadController.Team = squads.get_team(letter)
			print("      team %s %s at site %s (%s), home %s" % [letter, team.state, team.site_id, squads.get_site(team.site_id).position.snappedf(0.1) if squads.get_site(team.site_id) != null else "-", home.snappedf(0.1)])
			for unit: PoliceUnit in team.units:
				_print_unit(unit, squads.get_site(team.site_id).position if squads.get_site(team.site_id) != null else unit.position)
	ok(str(results.get(&"w1", {}).get("state", "")) == "clear", "the empty one is clear")
	ok(int(results.get(&"w2", {}).get("arrested", 0)) >= 2, "the guards of the second one are arrested (%s)" % str(results.get(&"w2", {})))
	if not results.has(&"w3"):
		ok(await wait_for(func() -> bool: return not help.is_empty() or results.has(&"w3"), 240.0), "the third asks for help")
		if not results.has(&"w3"):
			# The question waits its turn on the radio, and they ask again: Y whenever it is on the air.
			for i: int in 130:
				if RadioSystem.active_request.get("text_key", "") == "OFF_SQ_HELP":
					press(&"radio_yes")
				if await wait_for(func() -> bool: return results.has(&"w3"), 2.0):
					break
			ok(results.has(&"w3"), "with help it falls")
	ok(not results.has(&"w4"), "the locked one waits for the player")
	print("      ", results)
	squads.end()
	ok(force.units.all(func(u: PoliceUnit) -> bool: return not u.loaned), "lent units are gone")


## Every order of the wheel that a unit, a partner or the dispatcher can get is understood: the unit takes a task of that
## name, the partner or the dispatcher answers. What each task does is checked in the other scenarios.
func play_every_wheel_command() -> void:
	RankSystem.rank = 18
	for item: String in ["spike_strip", "drone", "drone_room", "helipad", "helicopter", "armory", "k9_room"]:
		EconomySystem.owned_items[item] = 1
	EconomySystem.add_income(&"station", 50000, &"debug")
	var j: Vector3 = junction(world.player.global_position)
	await player_at(j + Vector3(12.0, 0.0, 12.0))
	ok(await wait_for(func() -> bool: return office.get_partner(&"meir") != null, 5.0), "the partners are here")
	var units: Dictionary = {}
	for kind: StringName in [OfficerConfig.KIND_PATROL, OfficerConfig.KIND_DETECTIVE, OfficerConfig.KIND_SPECIAL, OfficerConfig.KIND_K9]:
		units[kind] = add_unit(j + Vector3(-60.0 - 12.0 * units.size(), 0.0, 0.0), kind)
	var man: Suspect = _hidden_man(&"wheel_man", j + Vector3(30.0, 0.0, 9.5))
	man.process_mode = Node.PROCESS_MODE_DISABLED
	var car: Node3D = Node3D.new()
	car.name = "wheel_car"
	car.add_to_group(&"markable_vehicles")
	world.add_child(car)
	car.global_position = j + Vector3(26.0, 0.0, 3.0)
	var point: CameraPoint = CameraSystem.points.filter(func(p: CameraPoint) -> bool: return CameraSystem.is_district_open(p.district) and not CameraSystem.installed.has(p.id))[0] as CameraPoint
	await wait_frames(30)
	var checked: int = 0
	for command_id: StringName in RadioSystem.command_order:
		var command: Dictionary = RadioSystem.commands[command_id] as Dictionary
		if command_id == &"take_call":
			continue
		var contexts: Array = command["contexts"] as Array
		RadioSystem.set_context(StringName(str(contexts[0])) if not contexts.is_empty() else &"normal")
		var kinds: Array = command["mark_kinds"] as Array
		for who: String in command["recipients"] as Array:
			if who == "all" and (command["recipients"] as Array).size() > 1:
				continue
			RadioSystem.clear_all_marks()
			if bool(command["needs_mark"]):
				if kinds.has("vehicle"):
					RadioSystem.place_mark(car.global_position, &"wheel_car", &"vehicle")
				elif kinds.has("person"):
					RadioSystem.place_mark(man.global_position, &"wheel_man", &"person")
				elif command_id == &"install_camera":
					RadioSystem.place_mark(CameraSystem.get_point_position(point.id), &"", &"ground")
				elif command_id == &"repair_camera":
					CameraSystem.installed.append(point.id)
					CameraSystem.broken.append(point.id)
					RadioSystem.place_mark(CameraSystem.get_point_position(point.id), &"", &"ground")
				else:
					RadioSystem.place_mark(j + Vector3(22.0, 0.0, 12.0), &"", StringName(str(kinds[0])) if not kinds.is_empty() else &"ground")
			var unit: PoliceUnit = null
			var recipient: StringName = StringName(who)
			if who == "unit":
				unit = units[OfficerConfig.KIND_PATROL] as PoliceUnit
				var fits: Array = command.get("unit_kinds", ["patrol"]) as Array
				if not fits.has("patrol"):
					for kind: StringName in units:
						if fits.has(String(kind)):
							unit = units[kind] as PoliceUnit
				unit.asked_rest = false
				for officer: Officer in force.get_crew(unit):
					officer.energy = 100.0
					officer.mood = 80
				recipient = unit.id
			var lines: int = RadioSystem.log_entries.size()
			if not ok(RadioSystem.send_command(recipient, command_id), "%s takes '%s'" % [who, command_id]):
				continue
			checked += 1
			if unit != null and command_id != &"well_done":
				if unit.task != null and unit.task.kind != command_id:
					# Busy with the last order: the same order twice means "leave it and come".
					await wait_frames(20)
					RadioSystem.send_command(recipient, command_id)
				var got: bool = await wait_for(func() -> bool: return unit.task != null and (unit.task.kind == command_id or (command_id == &"return_patrol" and unit.task.kind == UnitTask.PATROL)), 6.0)
				ok(got, "unit: '%s' becomes its task (%s)" % [command_id, unit.task.kind if unit.task != null else &"none"])
			else:
				ok(await wait_for(func() -> bool: return RadioSystem.log_entries.size() > lines, 14.0), "%s answers '%s'" % [who, command_id])
	RadioSystem.set_context(&"normal")
	ok(checked >= 60, "%d orders went out" % checked)

extends Node
## Play tests of the officer force in the real game world (docs/handoff/officers.md):
##   godot --headless --fixed-fps 30 --path . -s res://tests/play/play_officers.gd -- [filter]
## Every play_*() scenario boots or reuses the world, orders units through the radio wheel (RadioSystem.send_command, the
## same path as the Q key) and waits for the result in simulated time. Exit code 0 = all passed.

const WORLD_SCENE: String = "res://world/game/game_world.tscn"
const FPS: float = 30.0

var world: GameWorld = null
var office: OfficerWorld = null
var force: OfficerForce = null
var sim: UnitSim = null
var calls: DispatchDirector = null
var _fails: Array[String] = []
var _checks: int = 0
var _name: String = ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var filter: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			filter = arg
	var names: Array[String] = []
	for method: Dictionary in get_method_list():
		var method_name: String = str(method["name"])
		if method_name.begins_with("play_") and (filter.is_empty() or method_name.contains(filter)):
			names.append(method_name)
	for method_name: String in names:
		_name = method_name
		var before: int = _fails.size()
		var started: int = Time.get_ticks_msec()
		await start_world()
		await call(method_name)
		await end_world()
		print("%s %s (%.1f s)" % ["PASS" if _fails.size() == before else "FAIL", method_name, float(Time.get_ticks_msec() - started) / 1000.0])
	print("== play_officers: %d scenarios, %d checks, %d failed ==" % [names.size(), _checks, _fails.size()])
	for fail: String in _fails:
		print("   FAILED: ", fail)
	get_tree().quit(1 if not _fails.is_empty() else 0)


# --- helpers ---------------------------------------------------------------------------------------------------

func ok(condition: bool, text: String) -> bool:
	_checks += 1
	if not condition:
		_fails.append("%s: %s" % [_name, text])
		print("   not ok: ", text)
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
	var unit: PoliceUnit = force.add_loaned_unit(kind, 2 if kind == OfficerConfig.KIND_PATROL else 1, skill)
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
	var graph: DistrictTrafficGraph = world.life.traffic_graph
	return graph.junctions[graph.nearest_junction(at)]["center"] as Vector3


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
	ok(await wait_for(func() -> bool: return unit.arrests >= 1, 5.0), "counted for the unit")

extends "res://tests/play/cars/test_cars_driver.gd"
## Car chases on the street grid: a fugitive gets away from a passive player and is stopped by spikes, a roadblock,
## a PIT and by being boxed in; the sight rule (20 s and 250 m) with its search circle; what happens to the people.

var chase: ChaseDirector = null
var _player: DrivableVehicle = null
var _people: Array[Dictionary] = []


func before_each() -> void:
	super.before_each()
	_people.clear()
	RankSystem.rank = 1
	chase = ChaseDirector.new()
	chase.world_root = _world
	chase.lead_getter = func() -> Node3D: return _player
	chase.district_getter = func() -> int: return 0
	chase.suspect_spawner = _fake_suspect
	_world.add_child(chase)
	chase.rng.seed = 5


func after_each() -> void:
	RadioSystem.reset()
	RankSystem.rank = 1
	await super.after_each()


func _fake_suspect(config: Dictionary) -> Node3D:
	_people.append(config)
	var man: Node3D = Node3D.new()
	_world.add_child(man)
	man.global_position = config["position"]
	return man


# The tests of the base file run once, there.
func test_network_knows_streets_and_ways() -> void: pass
func test_goes_to_a_place_over_the_streets() -> void: pass
func test_patrol_keeps_to_the_lanes() -> void: pass
func test_follows_another_car_and_stops_behind_it() -> void: pass
func test_pulls_over_and_drives_on() -> void: pass
func test_stops_for_a_man_on_the_road() -> void: pass
func test_blocks_a_street() -> void: pass
func test_on_rails_far_from_the_player_and_physical_near_him() -> void: pass


func _fugitive(type: StringName = &"muscle_car", at: Vector3 = Vector3(1330.0, 0.0, 1955.0), heading: Vector3 = Vector3.RIGHT) -> DrivableVehicle:
	var car: DrivableVehicle = _spawn(type, _on_lane(at, heading), heading)
	car.vehicle_id = &"fugitive"
	car.seat_figures(2, VehicleModel.Who.CRIMINAL)
	return car


func _log(car: DrivableVehicle, now: float) -> void:
	if OS.get_environment("CARS_PRINT") == "1" and roundi(now * 60.0) % 120 == 0:
		print("   t=%3.0f pos=(%.0f,%.0f) v=%.0f stress=%.2f dist=%.0f unseen=%.0f %s flats=%d dmg=%d" % [now, car.global_position.x, car.global_position.z,
				car.get_speed_kmh(), chase.flee.stress if chase.flee != null else -1.0, chase.distance, chase.unseen_s, ChaseDirector.State.keys()[chase.state],
				car.damage.flat_count(), car.damage.stage])


func test_escapes_from_a_passive_player() -> void:
	var car: DrivableVehicle = _fugitive()
	_player = _spawn(&"old_cruiser", _on_lane(Vector3(1310.0, 0.0, 1955.0), Vector3.RIGHT), Vector3.RIGHT)
	var results: Array[StringName] = []
	chase.chase_ended.connect(func(_t: DrivableVehicle, r: StringName) -> void: results.append(r))
	var searched: Array[Vector3] = []
	chase.search_started.connect(func(c: Vector3, _r: float) -> void: searched.append(c))
	chase.auto_backup = false
	assert_true(chase.start(car, {"kind": CriminalCars.GETAWAY, "units": false}), "starts")
	assert_eq(RadioSystem.context, &"chase", "radio context")
	# Flat open ground: walls between them are played by the seeing distance.
	chase.tuning = chase.tuning.duplicate() as ChaseTuning
	chase.tuning.see_range_m = 120.0
	chase.tuning.see_range_night_m = 120.0
	chase.tuning.search_time_s = 15.0
	var fastest: Array[float] = [0.0]
	var t: float = await _run(150.0, func(now: float) -> bool:
		_log(car, now)
		fastest[0] = maxf(fastest[0], car.get_speed_kmh())
		return not results.is_empty())
	print("        escaped after %.0f s, top %.0f km/h" % [t, fastest[0]])
	assert_eq(results, [ChaseDirector.ESCAPED] as Array[StringName], "gets away")
	assert_eq(searched.size(), 1, "a search circle in between")
	assert_true(fastest[0] > 70.0, "drives fast (%.0f)" % fastest[0])
	assert_true(car.damage.stage < 3, "without wrecking himself (stage %d)" % car.damage.stage)
	assert_true(_people.is_empty(), "nobody got out")


func test_spikes_stop_him() -> void:
	var car: DrivableVehicle = _fugitive(&"sedan")
	_player = _spawn(&"new_cruiser", _on_lane(Vector3(1316.0, 0.0, 1955.0), Vector3.RIGHT), Vector3.RIGHT)
	chase.start(car, {"kind": CriminalCars.STOLEN, "units": false, "hesitation": 0.1})
	var strip: SpikeStrip = chase.lay_strip(_on_lane(Vector3(1440.0, 0.0, 1955.0), Vector3.RIGHT) + Vector3(0.0, 0.0, -1.0), Vector3.RIGHT)
	strip.wait_for(car)
	var driver: RoadDriver = RoadDriver.hire(_player, DriverProfile.make_officer(8.0), VehicleModel.Who.POLICE)
	driver.hunt(car)
	var results: Array[StringName] = []
	chase.chase_ended.connect(func(_t: DrivableVehicle, r: StringName) -> void: results.append(r))
	var t: float = await _run(90.0, func(now: float) -> bool:
		_log(car, now)
		return not results.is_empty())
	print("        %d tyres, stopped after %.0f s" % [car.damage.flat_count(), t])
	assert_true(strip.hits >= 2, "the strip burst his tyres (%d)" % strip.hits)
	assert_eq(_player.damage.flat_count(), 0, "not those of the police car behind him")
	assert_eq(results, [ChaseDirector.STOPPED] as Array[StringName], "he gives up")
	assert_eq(_people.size(), 2, "two people get out")
	assert_eq(_people[0]["suspect_type"], &"petty", "a car thief")
	assert_false(car.is_seat_taken(0), "nobody is left at the wheel")


func test_a_roadblock_stops_him() -> void:
	RankSystem.rank = 4
	var car: DrivableVehicle = _fugitive()
	_player = _spawn(&"new_cruiser", _on_lane(Vector3(1310.0, 0.0, 1955.0), Vector3.RIGHT), Vector3.RIGHT)
	# The only way on is through the block: he may not turn off.
	chase.start(car, {"kind": CriminalCars.STOLEN, "units": false, "hesitation": 0.1})
	assert_true(chase.order_roadblock(Vector3(1470.0, 0.0, 1955.0), true), "units go")
	assert_eq(chase.units.size(), 2, "two cars from rank 4")
	RoadDriver.hire(_player, DriverProfile.make_officer(8.0), VehicleModel.Who.POLICE).hunt(car)
	var results: Array[StringName] = []
	chase.chase_ended.connect(func(_t: DrivableVehicle, r: StringName) -> void: results.append(r))
	var t: float = await _run(100.0, func(now: float) -> bool:
		_log(car, now)
		return not results.is_empty())
	print("        stopped after %.0f s, damage stage %d" % [t, car.damage.stage])
	assert_eq(results, [ChaseDirector.STOPPED] as Array[StringName], "stopped at the block")


func test_pit_spins_him() -> void:
	var car: DrivableVehicle = _fugitive(&"sedan")
	_player = _spawn(&"pursuit_cruiser", _on_lane(Vector3(1312.0, 0.0, 1955.0), Vector3.RIGHT), Vector3.RIGHT)
	chase.start(car, {"kind": CriminalCars.STOLEN, "units": false, "hesitation": 0.1})
	RoadDriver.hire(_player, DriverProfile.make_officer(9.0), VehicleModel.Who.POLICE).hunt(car, &"pit")
	var pits: Array[int] = [0]
	chase.pit_done.connect(func(_c: DrivableVehicle, _by: bool) -> void: pits[0] += 1)
	var results: Array[StringName] = []
	chase.chase_ended.connect(func(_t: DrivableVehicle, r: StringName) -> void: results.append(r))
	var t: float = await _run(120.0, func(now: float) -> bool:
		_log(car, now)
		return not results.is_empty())
	print("        %d PIT, stopped after %.0f s" % [pits[0], t])
	assert_true(pits[0] >= 1, "a PIT happened")
	assert_eq(results, [ChaseDirector.STOPPED] as Array[StringName], "and he gave up")
	assert_true(car.global_basis.y.y > 0.8, "no roll-over")


func test_boxed_in_he_gives_up() -> void:
	var car: DrivableVehicle = _fugitive(&"sedan")
	_player = _spawn(&"pursuit_cruiser", _on_lane(Vector3(1312.0, 0.0, 1955.0), Vector3.RIGHT), Vector3.RIGHT)
	chase.start(car, {"kind": CriminalCars.STOLEN, "units": false, "hesitation": 0.4})
	RoadDriver.hire(_player, DriverProfile.make_officer(9.0), VehicleModel.Who.POLICE).hunt(car, &"box_front")
	for i: int in 2:
		var unit: DrivableVehicle = _spawn(&"pursuit_cruiser", _on_lane(Vector3(1300.0 - 12.0 * float(i), 0.0, 1955.0), Vector3.RIGHT), Vector3.RIGHT)
		RoadDriver.hire(unit, DriverProfile.make_officer(9.0), VehicleModel.Who.POLICE).hunt(car, [&"box_side", &"pit"][i])
		chase.units.append(unit)
	chase._refresh_pursuers()
	var results: Array[StringName] = []
	chase.chase_ended.connect(func(_t: DrivableVehicle, r: StringName) -> void: results.append(r))
	var t: float = await _run(120.0, func(now: float) -> bool:
		_log(car, now)
		return not results.is_empty())
	print("        stopped after %.0f s" % t)
	assert_eq(results, [ChaseDirector.STOPPED] as Array[StringName], "three cars stop him")


func test_he_reaches_his_hideout() -> void:
	var car: DrivableVehicle = _fugitive()
	_player = _spawn(&"old_cruiser", _on_lane(Vector3(1310.0, 0.0, 1955.0), Vector3.RIGHT), Vector3.RIGHT)
	var yard: Vector3 = Vector3(1600.0, 0.0, 1960.0)
	chase.start(car, {"kind": CriminalCars.SMUGGLER, "units": false, "hideout": yard, "hesitation": 0.1, "mission": true})
	var results: Array[StringName] = []
	chase.chase_ended.connect(func(_t: DrivableVehicle, r: StringName) -> void: results.append(r))
	await _run(60.0, func(now: float) -> bool:
		_log(car, now)
		return not results.is_empty())
	assert_eq(results, [ChaseDirector.REACHED] as Array[StringName], "he gets there")
	assert_true(car.global_position.distance_to(yard) < 10.0, "%.0f m from the yard" % car.global_position.distance_to(yard))
	assert_true(_people.is_empty(), "the mission decides what happens now")

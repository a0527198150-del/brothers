extends "res://tests/unit/test_cars_world.gd"
## A traffic stop and a runaway in the real GameWorld, from the lights behind him to the end.


# The short tests of the base file run in the unit suite.
func test_in_and_out_of_every_type() -> void: pass
func test_partner_beside_him_prisoner_behind() -> void: pass
func test_the_station_fleet() -> void: pass
func test_tow_by_radio() -> void: pass
func test_the_players_own_spikes() -> void: pass


## The whole way with the real parts: lights on behind a car, he pulls over, papers, a ticket, he drives on; Z asks the
## computer about a stolen car, he flees, and the chase is on.
func test_a_stop_and_a_runaway() -> void:
	var vw: VehicleWorld = await _spawn_world()
	var east: Basis = Basis(Vector3.UP, PI * 0.5)
	var car: DrivableVehicle = _world.spawn_vehicle(&"new_cruiser", Transform3D(east, STREET), &"beat_car")
	_world.player.global_position = car.get_exit_position(0)
	assert_true(_enter(car), "on patrol")
	var other: DrivableVehicle = _world.spawn_vehicle(&"pickup", Transform3D(east, STREET + Vector3(14.0, 0.0, 0.0)), &"other", false)
	other.seat_figures(1, VehicleModel.Who.CIVILIAN)
	RoadDriver.hire(other, DriverProfile.make(DriverProfile.CAREFUL)).patrol()
	vw.stops.rng.seed = 3
	car.set_siren(true)
	var begun: Array[bool] = [false]
	vw.stops.stop_started.connect(func(_v: DrivableVehicle) -> void: begun[0] = true)
	RoadDriver.hire(car, DriverProfile.make_officer(8.0), VehicleModel.Who.POLICE).follow(other, 7.0)
	for i: int in 900:
		await _steps(1)
		if vw.stops.current != null and vw.stops.current.standing:
			break
	assert_true(begun[0], "the lights mean him")
	assert_true(vw.stops.current != null and vw.stops.current.standing, "he waits at the side")
	RoadDriver.of(car).leave(false)
	_leave()
	var door: Interactable = other.get_node_or_null(^"StopDoor") as Interactable
	assert_not_null(door, "his window")
	door.begin(_world.player)
	assert_true(vw.stops.current.talking and vw.stop_panel.visible, "papers, please")
	vw.stops.current.violation = &"lamp"
	var trust: float = CrimeSystem.get_trust(0)
	var outcome: Dictionary = vw.stops.choose(TrafficStops.Choice.TICKET)
	assert_true(bool(outcome["right"]) and CrimeSystem.get_trust(0) > trust, "a fair ticket")
	assert_true(vw.stops.current == null and not vw.stop_panel.visible, "finished")
	await _steps(240)
	assert_true(other.get_speed_mps() > 1.5, "he drives on")
	other.free()
	# A stolen car in front; Z.
	_world.player.global_position = car.get_exit_position(0)
	car.global_transform = Transform3D(east, STREET + Vector3.UP * 0.1)
	_enter(car)
	var stolen: DrivableVehicle = _world.spawn_vehicle(&"hatchback", Transform3D(east, STREET + Vector3(16.0, 0.0, 0.0)), &"stolen", false)
	stolen.set_meta(&"criminal_type", CriminalCars.STOLEN)
	stolen.seat_figures(1, VehicleModel.Who.CRIMINAL)
	var answers: Array[Dictionary] = []
	vw.plates.checked.connect(func(record: Dictionary, _id: StringName, _radio: bool) -> void: answers.append(record))
	await _press(&"plate_check")
	await _steps(80)
	assert_true(answers.size() >= 1 and PlateRegistry.is_offence(answers[0]), "the computer knows it")
	assert_true(vw.hud.card.left_s > 0.0, "and shows it")
	vw.stops.begin(VehicleRadar.of_vehicle(stolen), CriminalCars.DECIDE_FLEE)
	assert_true(vw.chase.is_active() and vw.chase.target == stolen, "he runs, the chase is on")
	await _steps(200)
	assert_eq(vw.hud.meter.mode, &"chase", "the meter shows it")
	assert_true(stolen.get_speed_mps() > 5.0, "he is fast")
	# Boxed in: he gives up and gets out.
	stolen.damage.apply_damage(stolen.damage.max_points * 2.0 / stolen.spec.damage_factor)
	var results: Array[StringName] = []
	vw.chase.chase_ended.connect(func(_t: DrivableVehicle, r: StringName) -> void: results.append(r))
	for i: int in 600:
		await _steps(1)
		if not results.is_empty():
			break
	assert_eq(results, [ChaseDirector.STOPPED] as Array[StringName], "a dead engine ends it")
	var suspects: int = 0
	for node: Node in get_tree().get_nodes_in_group(&"suspects"):
		if (node as Node3D).global_position.distance_to(stolen.global_position) < 40.0:
			suspects += 1
	assert_true(suspects >= 1, "and a man stands in the street")


func _press(action: StringName) -> void:
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame

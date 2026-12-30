extends TestCase
## The red line: timetable, doors, riding between two stations with the real officer, passengers who step aside.

var world: Node3D = null


func before_each() -> void:
	world = Node3D.new()
	add_child(world)


func after_each() -> void:
	Input.action_release(&"move_forward")
	if is_instance_valid(world):
		world.queue_free()


func _player() -> PlayerController:
	var p: PlayerController = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	p.capture_mouse = false
	p.make_camera_current = false
	p.input_enabled = true
	p.add_to_group(&"player")
	world.add_child(p)
	return p


func _line(structure: bool = false) -> MetroLine:
	var line: MetroLine = MetroLine.new()
	line.with_structure = structure
	line.force_service = true
	world.add_child(line)
	return line


func _wait(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().physics_frame


func test_way_and_stations_are_in_order() -> void:
	for d: int in [1, -1]:
		var last: float = 0.0
		for id: StringName in MetroPlan.order(d):
			var s: float = MetroPlan.station_s(id, d)
			assert_true(s > last, "%s follows (%d)" % [id, d])
			last = s
			var at: Vector3 = MetroPlan.STATIONS[id]["at"]
			var p: Transform3D = MetroPlan.get_platform(id, d)
			assert_true(Vector2(p.origin.x - at.x, p.origin.z - at.z).length() < 4.5, "%s in its place" % id)
			# The two platforms lie on different sides, floor above the rails.
			assert_near(p.origin.y, (MetroPlan.RAIL_Y_HIGH if bool(MetroPlan.STATIONS[id]["high"]) else MetroPlan.RAIL_Y_LOW) + 1.1, 0.06)
	var curve: float = 0.0
	var steep: float = 0.0
	var t: RailTrack = MetroPlan.track(1)
	for i: int in int(t.length) - 2:
		curve = maxf(curve, absf(t.curvature(float(i))))
		steep = maxf(steep, absf(t.tangent(float(i)).y))
	assert_true(curve < 1.0 / 17.0, "curves not sharper than 17 m: %.3f" % curve)
	assert_true(steep < 0.11, "not steeper than 11 %%: %.3f" % steep)


func test_timetable() -> void:
	var p: MetroProfile = MetroProfile.get_profile(1)
	assert_eq(p.stations[0], MetroPlan.MARKET)
	for k: int in p.stations.size():
		assert_near(p.depart_s[k] - p.arrive_s[k], RailNumbers.METRO_DWELL_S, 0.6, "20 s in every station")
	assert_true(p.total_s < 620.0, "end to end in %.0f s" % p.total_s)
	assert_near(p.doors(p.arrive_s[2] + 8.0), 1.0, 0.01, "doors open in the station")
	assert_near(p.doors(p.arrive_s[2] - 3.0), 0.0, 0.01, "shut while it runs")
	var line: MetroLine = _line()
	var starts: Array[float] = []
	var clock: Array[float] = [0.0]
	line.train_departed.connect(func(station: StringName, direction: int, _r: MetroRun) -> void:
		if station == MetroPlan.STREET_4 and direction == 1:
			starts.append(clock[0]))
	line.set_physics_process(false)
	while clock[0] < 720.0:
		line.step(0.25)
		clock[0] += 0.25
	assert_true(starts.size() >= 3, "trains keep coming: %s" % str(starts))
	for i: int in starts.size() - 1:
		assert_near(starts[i + 1] - starts[i], RailNumbers.METRO_INTERVAL_S, 1.0, "every three minutes")
	assert_true(line.get_next_arrival_s(MetroPlan.CITY_HALL, 1) < 400.0)


func test_call_and_stop_for_a_mission() -> void:
	var line: MetroLine = _line()
	line.set_physics_process(false)
	var run: MetroRun = line.call_train(MetroPlan.CENTRAL_SQUARE, 1, 6.0)
	for i: int in 28:
		line.step(0.25)
	assert_eq(run.get_station(), MetroPlan.CENTRAL_SQUARE, "the train is there")
	line.hold_at(run, MetroPlan.CITY_HALL)
	for i: int in 600:
		line.step(0.25)
	assert_eq(run.get_station(), MetroPlan.CITY_HALL, "waits at City Hall")
	assert_near(run.get_doors(), 1.0, 0.01, "with open doors")
	var other: MetroRun = line.call_train(MetroPlan.CITY_HALL, 1, 20.0)
	line.stop(other)
	var v0: float = other.get_speed()
	for i: int in 24:
		line.step(0.25)
	assert_true(v0 > 5.0 and other.get_speed() < 0.05, "brakes to a stand in the tunnel")


## Two stations as a passenger: gets in through the door, rides below the river road level in the closed car, walks
## from car to car while it drives, gets out on the platform.
func test_ride_between_two_stations() -> void:
	var line: MetroLine = _line()
	line.structure = null
	var run: MetroRun = line.call_train(MetroPlan.STREET_4, 1, 0.5)
	var train: MetroTrain = line.show_run(run)
	train.crowd = 0
	for id: StringName in [MetroPlan.STREET_4, MetroPlan.RIVER_GATE]:
		var floor_body: StaticBody3D = StaticBody3D.new()
		floor_body.collision_layer = Constants.PHYSICS_LAYER_WORLD
		world.add_child(floor_body)
		floor_body.global_transform = MetroPlan.get_platform(id, 1)
		BoatHull.add_box(floor_body, Vector3(-2.05, -0.15, 0.0), Vector3(4.1, 0.3, 49.0))
	var player: PlayerController = _player()
	player.global_position = train.get_door(2, 1, 1.2)
	await _wait(3.4)
	assert_true(train.cars[2].are_doors_open(), "doors are open")
	player.global_position = train.get_door(2, 1, 1.2)
	var into: Vector3 = train.cars[2].global_basis.x
	player.set_view(atan2(-into.x, -into.z), -0.15)
	Input.action_press(&"move_forward")
	await _wait(1.15)
	Input.action_release(&"move_forward")
	await _wait(0.4)
	assert_true(train.car_of(player) == train.cars[2], "he is in the last car")
	assert_eq(line.get_player_train(), train)
	# Wait until it is well under way.
	while run.get_station() == MetroPlan.STREET_4:
		await get_tree().physics_frame
	await _wait(5.0)
	assert_true(train.speed > 4.0, "rides")
	assert_true(RideFrame.frame_of(player).is_sealed(), "closed car: only the car touches him")
	var ahead: Vector3 = train.cars[2].global_basis.z
	player.global_position = train.get_inside(2, 5.0)
	player.set_view(atan2(-ahead.x, -ahead.z), -0.15)
	Input.action_press(&"move_forward")
	await _wait(4.2)
	Input.action_release(&"move_forward")
	assert_true(train.car_of(player) == train.cars[1], "walked through the gangway to the middle car")
	var local: Vector3 = train.cars[1].to_local(player.global_position)
	assert_near(local.y, MetroCarBuilder.FLOOR_Y, 0.12, "stands on the floor")
	while run.get_station() != MetroPlan.RIVER_GATE:
		await get_tree().physics_frame
	await _wait(3.0)
	player.global_position = train.get_inside(1, 0.0, -0.3)
	var out: Vector3 = -train.cars[1].global_basis.x
	player.set_view(atan2(-out.x, -out.z), -0.15)
	Input.action_press(&"move_forward")
	await _wait(1.6)
	Input.action_release(&"move_forward")
	await _wait(0.3)
	assert_true(train.car_of(player) == null, "he got off")
	var p: Transform3D = MetroPlan.get_platform(MetroPlan.RIVER_GATE, 1)
	assert_near(player.global_position.y, p.origin.y, 0.15, "on the platform of River Gate")


func test_passengers_step_aside() -> void:
	var line: MetroLine = _line()
	var run: MetroRun = line.call_train(MetroPlan.STREET_4, 1, 0.5)
	var train: MetroTrain = line.show_run(run)
	train.set_process(false)
	line.set_physics_process(false)
	var car: MetroCar = train.cars[1]
	car.set_passengers(12, true)
	await _wait(0.1)
	var who: Node3D = Node3D.new()
	world.add_child(who)
	who.global_position = car.to_global(Vector3(0.0, 1.1, 0.4))
	var blocker: MetroPassenger = null
	for p: MetroPassenger in car.passengers:
		if not p.seated:
			blocker = p
			break
	assert_true(blocker != null, "people stand in a full car")
	assert_true(car.is_blocked_near(car.to_global(blocker.home), 1.0) != null)
	assert_true(car.ask_way(who) >= 2, "they make room")
	await _wait(0.9)
	assert_true(blocker.is_aside and absf(blocker.position.x) > 0.55, "at the side: %s" % blocker.position)
	assert_true(blocker.shape.disabled, "one can pass")
	var pointer: MetroPassenger = car.point_the_way(who, car.to_global(Vector3(0.0, 1.0, 9.0)))
	assert_true(pointer != null and not pointer.is_boy, "a man points where he ran")


func test_structure_builds_and_frees() -> void:
	var line: MetroLine = _line(true)
	line.set_physics_process(false)
	var s: MetroStructure = line.structure
	s.set_process(false)
	var t0: int = Time.get_ticks_msec()
	s.update_view(Vector3(480.0, 2.0, 1900.0), true)
	var used: int = Time.get_ticks_msec() - t0
	assert_true(s._pieces.size() >= 4, "viaduct near the market")
	print("  market viaduct: %d pieces in %d ms" % [s._pieces.size(), used])
	s.update_view(MetroStructure.get_walkway(500.0), true)
	assert_true(s.stations.has(MetroPlan.CENTRAL_SQUARE) or s.stations.has(MetroPlan.CITY_HALL), "underground station near")
	assert_true(MetroPlan.is_underground(MetroStructure.get_walkway(500.0)))
	assert_false(MetroPlan.is_underground(Vector3(1300.0, 9.9, 1750.0)))
	var hall: Node3D = Node3D.new()
	world.add_child(hall)
	s.register_hall(MetroPlan.CITY_HALL, hall)
	assert_false(s.stations.has(MetroPlan.CITY_HALL), "a landmark's own hall replaces the default one")


## Down the stairs of a high station to the sidewalk, on foot.
func test_stairs_lead_to_the_street() -> void:
	var line: MetroLine = _line(true)
	line.set_physics_process(false)
	line.structure.set_process(false)
	line.structure.update_view(MetroPlan.get_platform(MetroPlan.STREET_4, 1).origin, true)
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = Constants.PHYSICS_LAYER_WORLD
	BoatHull.add_box(ground, Vector3(1300.0, -0.5, 1750.0), Vector3(80.0, 1.0, 120.0))
	world.add_child(ground)
	var p: Transform3D = MetroPlan.get_platform(MetroPlan.STREET_4, 1)
	var player: PlayerController = _player()
	player.global_position = p * Vector3(-MetroStationNode.WIDTH - 0.95, 0.1, 18.4)
	var down: Vector3 = p.basis * Vector3(0.0, 0.0, -1.0)
	player.set_view(atan2(-down.x, -down.z), -0.2)
	Input.action_press(&"move_forward")
	for i: int in 60 * 16:
		await get_tree().physics_frame
		if player.global_position.y < 0.12:
			break
	Input.action_release(&"move_forward")
	assert_true(player.global_position.y < 0.12, "reached the sidewalk: %s" % (p.affine_inverse() * player.global_position))


## Mission 4.7: along the tunnel wall and into the service room.
func test_walkway_and_service_room() -> void:
	var line: MetroLine = _line(true)
	line.set_physics_process(false)
	line.structure.set_process(false)
	var room: Dictionary = MetroStructure.get_service_room()
	line.structure.update_view(room["door"], true)
	var player: PlayerController = _player()
	player.global_position = MetroStructure.get_walkway(MetroPlan.SERVICE_ROOM_Z - 14.0) + Vector3.UP * 0.1
	player.set_view(PI, -0.1)
	Input.action_press(&"move_forward")
	for i: int in 60 * 14:
		await get_tree().physics_frame
		if player.global_position.z >= (room["door"] as Vector3).z:
			break
	assert_true(absf(player.global_position.z - (room["door"] as Vector3).z) < 0.5, "along the wall to the door: %s" % player.global_position)
	assert_near(player.global_position.y, (room["door"] as Vector3).y, 0.2)
	var into: Vector3 = (room["inside"] as Vector3) - (room["door"] as Vector3)
	player.set_view(atan2(-into.x, -into.z), -0.1)
	await _wait(2.2)
	Input.action_release(&"move_forward")
	assert_true(player.global_position.distance_to(room["inside"]) < 2.2, "inside the room: %s of %s" % [player.global_position, room["inside"]])

extends TestCase
## Freight railway: smooth track, timetable, walkable moving roofs, jumps between cars, low beam, ladder, crossings,
## cars pushed off the rails, the runaway wagon and its hand brake.

var world: Node3D = null


func before_each() -> void:
	world = Node3D.new()
	add_child(world)


func after_each() -> void:
	for a: StringName in [&"move_forward", &"sprint", &"jump", &"crouch", &"interact"]:
		Input.action_release(a)
	if is_instance_valid(world):
		world.queue_free()


func _wait(seconds: float) -> void:
	for i: int in int(seconds * float(Engine.physics_ticks_per_second)):
		await get_tree().physics_frame


## A long test track: straight, two curves, a slope.
func _track() -> RailTrack:
	return RailTrack.from_polyline([Vector3(0.0, 0.4, 0.0), Vector3(0.0, 0.4, 500.0), Vector3(-260.0, 5.0, 800.0), Vector3(-260.0, 5.0, 1700.0)] as Array[Vector3], 90.0)


func _line(preset: StringName = &"chase") -> FreightLine:
	var line: FreightLine = FreightLine.new()
	line.show_crossings = false
	line.track = _track()
	line.junction_s = -1.0
	world.add_child(line)
	line.take_control(preset)
	line.slow_zones = false
	return line


func _player(at: Vector3) -> PlayerController:
	var p: PlayerController = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	p.capture_mouse = false
	p.make_camera_current = false
	p.input_enabled = true
	p.add_to_group(&"player")
	world.add_child(p)
	p.global_position = at
	return p


func test_track_is_smooth_and_measured() -> void:
	var t: RailTrack = RailTrack.from_polyline(CityPlan.FREIGHT_LINE, RailNumbers.CURVE_RADIUS_M)
	assert_true(t.length > 2700.0 and t.length < 3200.0, "length %.0f" % t.length)
	var worst: float = 0.0
	var last: Vector3 = t.tangent(1.0)
	for i: int in range(1, int(t.length) - 2):
		var now: Vector3 = t.tangent(float(i))
		worst = maxf(worst, rad_to_deg(last.angle_to(now)))
		last = now
	assert_true(worst < 5.0, "no kinks (worst %.1f deg per metre)" % worst)
	assert_true(absf(t.sample(t.closest(CityPlan.WATER_JUNCTION)).distance_to(CityPlan.WATER_JUNCTION)) < 2.0, "passes the Water Junction")


func test_timetable_of_the_real_line() -> void:
	var line: FreightLine = FreightLine.new()
	world.add_child(line)
	line.set_physics_process(false)
	var junction_at: Array[float] = []
	var left_at: Array[float] = []
	var arrived_at: Array[float] = []
	var t: Array[float] = [0.0]
	line.junction_reached.connect(func() -> void: junction_at.append(t[0]))
	line.junction_left.connect(func() -> void: left_at.append(t[0]))
	line.train_arrived.connect(func(_d: float) -> void: arrived_at.append(t[0]))
	var directions: Array[float] = []
	line.train_departed.connect(func(d: float) -> void: directions.append(d))
	line.depart()
	var eta: float = line.get_junction_eta_s()
	var fastest: float = 0.0
	while t[0] < 990.0:
		line.step(0.1)
		t[0] += 0.1
		fastest = maxf(fastest, line.speed)
	assert_near(junction_at[0], 240.0, 25.0, "about four minutes to the Water Junction")
	assert_near(eta, junction_at[0], 6.0, "the timetable knows it before")
	assert_near(left_at[0] - junction_at[0], 60.0, 1.5, "stands a minute there")
	assert_true(arrived_at[0] < RailNumbers.FREIGHT_INTERVAL_S, "at the port before the next departure (%.0f s)" % arrived_at[0])
	assert_near(fastest * 3.6, 40.0, 0.5, "40 km/h")
	assert_eq(directions, [1.0, -1.0, 1.0] as Array[float], "every eight minutes, there and back")


func test_night_trains_are_closed_box_cars() -> void:
	for c: Array in RailCarBuilder.consist(&"night", 5):
		assert_eq(c[0], RailCarBuilder.BOX, "only box cars")
	assert_eq(RailCarBuilder.consist(&"mixed", 5).size(), 12, "twelve cars")


func test_riding_a_roof_for_a_minute() -> void:
	var line: FreightLine = _line()
	line.depart()
	line.speed_limit = 11.0
	await _wait(0.2)
	var car: RailCar = line.train.cars[4]
	var p: PlayerController = _player(car.roof_point(0.0))
	await _wait(0.3)
	assert_true(car.ride.is_riding(p), "he rides on car 4")
	var lowest: float = INF
	var drift: float = 0.0
	for i: int in 60 * 60:
		await get_tree().physics_frame
		var local: Vector3 = car.to_local(p.global_position)
		lowest = minf(lowest, local.y)
		drift = maxf(drift, Vector2(local.x, local.z).length())
	assert_true(line.speed > 10.0, "the train runs at %.1f m/s" % line.speed)
	assert_true(lowest > car.get_roof_height() - 0.15, "never sinks into the roof (%.2f)" % lowest)
	assert_true(drift < 0.6, "stands where he stood (%.2f m)" % drift)
	assert_true(p.is_on_floor(), "feet on the roof")


func test_running_and_jumping_between_cars() -> void:
	var line: FreightLine = _line()
	line.depart()
	line.speed_limit = 9.0
	await _wait(28.0)
	var from: RailCar = line.train.cars[2]
	var p: PlayerController = _player(from.roof_point(0.6))
	await _wait(0.4)
	var back: Vector3 = -from.global_basis.z
	p.set_view(atan2(-back.x, -back.z), -0.1)
	p.set_facing_yaw(atan2(-back.x, -back.z))
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	var visited: Dictionary[int, bool] = {}
	var fell: bool = false
	for i: int in 60 * 12:
		await get_tree().physics_frame
		var here: RailCar = null
		for car: RailCar in line.train.cars:
			var local: Vector3 = car.to_local(p.global_position)
			if absf(local.z) < car.get_length() * 0.5 and absf(local.x) < 1.6:
				here = car
				if p.is_on_floor():
					visited[car.index] = true
				if local.y < 3.0 and car.index < 7:
					fell = true
				# Jump just before the edge.
				if car.get_length() * 0.5 + local.z < 0.75 and p.is_on_floor():
					Input.action_press(&"jump")
				else:
					Input.action_release(&"jump")
		if here != null and here.index >= 6:
			break
	assert_true(visited.size() >= 4, "ran over %s" % str(visited.keys()))
	assert_false(fell, "never fell between the cars")
	assert_true(line.speed > 8.0, "at full travel (%.1f)" % line.speed)


func test_low_beam_knocks_down_only_who_stands() -> void:
	var line: FreightLine = _line()
	var beam: OverheadBeam = OverheadBeam.create(line.track, 330.0)
	line.beams.append(beam)
	line.add_child(beam)
	line.depart()
	line.speed_limit = 8.0
	await _wait(0.2)
	var hits: Array[Node3D] = []
	var ducks: Array[Node3D] = []
	line.train.rider_hit_beam.connect(func(r: Node3D, _c: RailCar) -> void: hits.append(r))
	line.train.rider_ducked_beam.connect(func(r: Node3D, _c: RailCar) -> void: ducks.append(r))
	var up: PlayerController = _player(line.train.cars[1].roof_point(0.0))
	var low: PlayerController = _player(line.train.cars[4].roof_point(0.0))
	up.input_enabled = false
	low.input_enabled = false
	low.set_crouching(true)
	await _wait(46.0)
	assert_eq(hits, [up] as Array[Node3D], "the standing one is knocked down")
	assert_eq(ducks, [low] as Array[Node3D], "the crouching one passes")
	assert_near(up.health.health, up.health.max_health, 0.1, "nobody is hurt")
	assert_true(RideFrame.frame_of(up) != null, "he still lies on the roof")


func test_ladder_onto_a_slow_train() -> void:
	var line: FreightLine = _line()
	line.speed_limit = 2.0
	line.depart()
	await _wait(8.0)
	var car: RailCar = line.train.cars[3]
	var ladder: RailLadder = car.ladders[0]
	var p: PlayerController = _player(car.to_global(ladder.foot))
	p.set_facing_yaw(car.global_rotation.y + ladder.face_yaw)
	await get_tree().physics_frame
	assert_eq(p.find_interactable(), ladder, "the ladder is offered")
	assert_true(p.press_interact(), "E")
	await _wait(4.0)
	assert_true(car.to_local(p.global_position).y > car.get_roof_height() - 0.2, "on the roof (%.2f)" % car.to_local(p.global_position).y)
	assert_true(car.ride.is_riding(p), "and riding along")


func test_suspect_runs_the_roofs_and_is_tackled() -> void:
	var line: FreightLine = _line()
	line.depart()
	line.speed_limit = 8.0
	await _wait(0.2)
	var thief: Suspect = ActorFactory.spawn_suspect({"id": &"driver", "position": line.train.cars[2].roof_point(0.0)}, world)
	var jumps: Array[int] = []
	var runner: RoofRunner = RoofRunner.start(thief, line.train, 2, 4.5, 6)
	runner.jumped.connect(func(_a: int, b: int) -> void: jumps.append(b))
	await _wait(8.0)
	assert_true(jumps.size() >= 2, "jumps from car to car: %s" % str(jumps))
	var on: RailCar = line.train.cars[runner.car_index]
	assert_true(on.to_local(thief.global_position).y > on.get_roof_height() - 0.3, "on a roof")
	thief.arrestable.force_state(ArrestableComponent.State.DOWN)
	await _wait(1.0)
	assert_false(is_instance_valid(runner), "the run is over")
	assert_true(RideFrame.frame_of(thief) != null, "he lies on the moving roof")


func test_crossing_closes_before_and_opens_after() -> void:
	var line: FreightLine = _line()
	var c: LevelCrossing = line.add_crossing(&"test", 360.0, true)
	line.speed_limit = 10.0
	line.depart()
	var closed_eta: float = -1.0
	var open_after: bool = false
	for i: int in 60 * 60:
		await get_tree().physics_frame
		if closed_eta < 0.0 and c.is_closed():
			closed_eta = (c.s - line.head_s) / maxf(line.speed, 0.1)
			assert_true(c.blocks(c.to_global(Vector3(2.0, 0.0, 12.0)), c.global_basis * Vector3.FORWARD), "a car coming up waits")
			assert_false(c.blocks(c.to_global(Vector3(2.0, 0.0, -12.0)), c.global_basis * Vector3.FORWARD), "one that has passed doesn't")
		if closed_eta >= 0.0 and line.head_s - line._train_length > c.s + 40.0:
			open_after = not c.is_closed()
			break
	assert_true(closed_eta > 7.0, "closed %.1f s before the train" % closed_eta)
	assert_true(open_after, "open again behind it")
	c.hold(true)
	assert_false(c.is_go(0), "held by hand")


func test_empty_car_is_pushed_off_the_rails() -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = Constants.PHYSICS_LAYER_WORLD
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 700.0)
	cs.shape = box
	ground.add_child(cs)
	world.add_child(ground)
	ground.global_position = Vector3(0.0, -0.5, 250.0)
	var line: FreightLine = _line()
	var car: RigidBody3D = RigidBody3D.new()
	car.mass = 1700.0
	car.collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	car.collision_mask = Constants.PHYSICS_LAYER_WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var body: BoxShape3D = BoxShape3D.new()
	body.size = Vector3(1.9, 1.2, 4.6)
	shape.shape = body
	car.add_child(shape)
	car.add_to_group(&"on_rails_risk")
	world.add_child(car)
	car.global_position = Vector3(0.3, 0.9, 230.0)
	line.speed_limit = 8.0
	line.depart()
	await _wait(0.1)
	var warned: Array[float] = []
	var pushed: Array[Node3D] = []
	line.train.vehicle_in_danger.connect(func(_v: Node3D, s: float) -> void: warned.append(s))
	line.train.vehicle_pushed.connect(func(v: Node3D) -> void: pushed.append(v))
	await _wait(22.0)
	assert_true(warned.size() > 0 and warned[0] > 3.0, "the driver has time to get out")
	assert_true(pushed.has(car), "pushed")
	assert_true(absf(car.global_position.x) > 1.7, "off the rails (x %.1f)" % car.global_position.x)
	assert_true(line.speed > 7.0, "the train goes on")


func test_runaway_wagon_and_hand_brake() -> void:
	var track: RailTrack = RailTrack.from_polyline([Vector3(0.0, 6.0, 0.0), Vector3(0.0, 0.4, 420.0), Vector3(0.0, 0.4, 900.0)] as Array[Vector3], 60.0)
	var w: RunawayWagon = RunawayWagon.create(track, 20.0)
	world.add_child(w)
	var c: LevelCrossing = LevelCrossing.new()
	c.s = 600.0
	world.add_child(c)
	w.crossings = [c]
	var stops: Array[float] = []
	w.wagon_stopped.connect(func(s: float) -> void: stops.append(s))
	w.let_go()
	await _wait(20.0)
	assert_true(w.speed > 2.5, "rolls faster and faster: %.1f m/s" % w.speed)
	assert_true(w.get_eta_s(c.s) < 200.0, "it will reach the crossing")
	var p: PlayerController = _player(w.car.roof_point(0.85))
	await _wait(0.4)
	var to: Vector3 = w.car.global_basis.z
	p.set_facing_yaw(atan2(-to.x, -to.z))
	assert_eq(p.find_interactable(), w.wheel, "the hand-brake wheel is in reach from the roof")
	Input.action_press(&"interact")
	await _wait(RailNumbers.HAND_BRAKE_HOLD_S + 0.2)
	Input.action_release(&"interact")
	assert_near(w.brake, 1.0, 0.01, "the wheel is turned tight")
	await _wait(9.0)
	assert_eq(stops.size(), 1, "stands still")
	assert_true(stops.size() == 1 and stops[0] < c.s, "before the crossing")

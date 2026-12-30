extends TestCase
## Boats: floating level, speed, slow stop, current, storm, docking, towing, boarding, rescue, AI, engine hits.

const BASIN: Rect2 = Rect2(-3000.0, -3000.0, 6000.0, 6000.0)

var world: Node3D = null


func before_each() -> void:
	SpecialWeather.force_state(SpecialWeather.CLEAR)
	# A game world of an earlier test may have plugged in the city's sea, which follows TimeWeather only.
	WaterProbe.use_surface(Callable())
	WaterProbe.use_basin(BASIN)
	WaterProbe.snap()
	world = Node3D.new()
	add_child(world)


func after_each() -> void:
	SpecialWeather.force_state(&"")
	WaterProbe.use_basin(Rect2())
	WaterProbe.clear_shallows()
	if is_instance_valid(world):
		world.queue_free()


func _boat(kind: StringName, at: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> Boat:
	var b: Boat = Boat.new()
	b.kind = kind
	b.auto_lod = false
	b.name = String(kind)
	world.add_child(b, true)
	b.place(Transform3D(Basis(Vector3.UP, yaw), at))
	return b


func _wait(seconds: float) -> void:
	for i: int in int(seconds * float(Engine.physics_ticks_per_second)):
		await get_tree().physics_frame


func test_every_kind_floats_level() -> void:
	var boats: Array[Boat] = []
	for i: int in BoatCatalog.KINDS.size():
		boats.append(_boat(BoatCatalog.KINDS[i], Vector3(float(i) * 60.0, 0.0, 0.0)))
	await _wait(4.0)
	for b: Boat in boats:
		var level: float = WaterProbe.get_height(b.global_position.x, b.global_position.z)
		assert_near(b.global_position.y, level, 0.35, "%s sits on the water" % b.kind)
		assert_true(b.global_basis.y.y > 0.97, "%s upright (%.3f)" % [b.kind, b.global_basis.y.y])


func test_police_boat_speed_turn_and_slow_stop() -> void:
	var b: Boat = _boat(BoatCatalog.POLICE)
	b.set_drive_input(1.0, 0.0, 0.0)
	await _wait(6.0)
	var six: float = b.get_speed_kmh()
	await _wait(12.0)
	var top: float = b.get_speed_kmh()
	assert_true(six > 38.0, "planes after 6 s: %.1f km/h" % six)
	assert_near(top, b.spec.max_speed_kmh * 0.97, 6.0, "top speed")
	b.set_drive_input(0.0, 0.0, 0.0)
	await _wait(3.0)
	var coast: float = b.get_speed_kmh()
	assert_true(coast > 18.0, "a boat does not stop like a car: %.1f km/h after 3 s" % coast)
	b.set_drive_input(0.0, 1.0, 0.0)
	await _wait(6.0)
	assert_true(b.get_speed_kmh() < 3.0, "reverse stops it: %.1f" % b.get_speed_kmh())
	b.set_speed_kmh(30.0)
	b.set_drive_input(0.7, 0.0, 1.0)
	var before: float = b.global_rotation.y
	await _wait(3.0)
	assert_true(wrapf(b.global_rotation.y - before, -PI, PI) > 0.35, "steer + turns left")
	assert_true(b.global_basis.y.y > 0.85, "stays upright in the turn")


func test_smuggler_is_faster_in_calm_and_slower_in_waves() -> void:
	var s: Boat = _boat(BoatCatalog.SMUGGLER)
	var p: Boat = _boat(BoatCatalog.POLICE, Vector3(80.0, 0.0, 0.0))
	assert_true(s.get_top_speed_kmh() > p.get_top_speed_kmh() + 8.0, "faster on a calm sea")
	SpecialWeather.force_state(SpecialWeather.STORM)
	WaterProbe.snap()
	assert_true(s.get_top_speed_kmh() < p.get_top_speed_kmh(), "slower in a storm")


func test_storm_keeps_it_afloat() -> void:
	SpecialWeather.force_state(SpecialWeather.STORM)
	WaterProbe.snap()
	var b: Boat = _boat(BoatCatalog.POLICE)
	b.set_drive_input(0.5, 0.0, 0.0)
	var lowest: float = 1.0
	var highest: float = -INF
	var deepest: float = 0.0
	for i: int in 20 * 60:
		await get_tree().physics_frame
		lowest = minf(lowest, b.global_basis.y.y)
		highest = maxf(highest, b.global_position.y)
		deepest = minf(deepest, b.global_position.y - WaterProbe.get_height(b.global_position.x, b.global_position.z))
	assert_true(lowest > 0.55, "never capsizes (%.2f)" % lowest)
	assert_true(highest > CityPlan.WATER_Y + 0.6, "climbs the waves (%.2f)" % highest)
	assert_true(deepest > -1.6, "never goes under (%.2f)" % deepest)


func test_current_carries_an_idle_boat() -> void:
	WaterProbe.use_basin(BASIN, 6.0, Vector3(-0.9, 0.0, 0.0))
	var b: Boat = _boat(BoatCatalog.HARBOR_POLICE)
	await _wait(8.0)
	assert_true(b.global_position.x < -3.0, "drifts west: %.1f m" % b.global_position.x)
	assert_near(b.get_speed_kmh(), 0.0, 1.0, "no speed through the water")


func test_river_current_and_waves_in_the_city() -> void:
	WaterProbe.use_basin(Rect2())
	assert_true(WaterProbe.get_flow(1500.0, 1440.0).x < -0.5, "the river flows west")
	assert_eq(WaterProbe.get_flow(-400.0, 700.0), Vector3.ZERO, "no current at sea")
	assert_true(WaterProbe.is_water(1500.0, 1440.0) and WaterProbe.is_water(-300.0, 600.0), "river and sea are water")
	assert_false(WaterProbe.is_water(1500.0, 1700.0), "Street 3 is not")
	assert_true(WaterProbe.wave_share(1500.0, 1440.0) < WaterProbe.wave_share(-700.0, 700.0), "quieter in the river")


func _quay() -> StaticBody3D:
	var quay: StaticBody3D = StaticBody3D.new()
	quay.collision_layer = Constants.PHYSICS_LAYER_WORLD
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(10.0, 8.0, 80.0)
	cs.shape = box
	quay.add_child(cs)
	world.add_child(quay)
	quay.global_position = Vector3(-5.0, -4.0, 0.0)
	return quay


func test_docking_perfect_and_not() -> void:
	_quay()
	var m: Mooring = Mooring.new()
	world.add_child(m)
	var results: Array[bool] = []
	var b: Boat = _boat(BoatCatalog.HARBOR_POLICE, Vector3(3.2, 0.0, -14.0))
	b.docked.connect(func(_m: Mooring, perfect: bool) -> void: results.append(perfect))
	assert_false(m.can_take(b), "too far along")
	b.set_speed_kmh(9.0)
	for i: int in 420:
		await get_tree().physics_frame
		# Off the throttle early, a touch of reverse at the end.
		b.set_drive_input(0.0, 1.0 if b.global_position.z > -3.0 and b.get_speed_kmh() > 1.0 else 0.0, 0.0)
		if m.can_take(b) and absf(b.global_position.z) < 2.0:
			break
	assert_true(b.moor(m), "ties up")
	assert_eq(results, [true] as Array[bool], "nothing touched: perfect")
	await _wait(5.0)
	assert_near(b.global_position.x, b.spec.beam_m * 0.5 + Mooring.FENDER_GAP_M, 0.3, "lies at the fenders")
	assert_true(b.mooring == m, "the last touch of the throttle does not cast it off")
	b.set_drive_input(0.0, 0.0, 0.0)
	await _wait(0.2)
	b.set_drive_input(0.6, 0.0, 0.0)
	await _wait(0.5)
	assert_true(b.mooring == null and m.is_free(), "casts off with the throttle")
	# Now touch the quay on the way in.
	b.place(Transform3D(Basis(Vector3.UP, -0.2), Vector3(2.4, 0.0, -6.0)))
	b.set_speed_kmh(9.0)
	b.start_docking_check()
	b.set_drive_input(0.0, 0.0, 0.0)
	await _wait(2.5)
	assert_true(b.touched_quay, "bumped the quay")
	b.place(Transform3D(Basis.IDENTITY, Vector3(1.8, 0.0, 0.0)))
	b.touched_quay = true
	assert_true(b.moor(m), "ties up all the same")
	assert_eq(results.back(), false, "not perfect")


func test_tow_gently_and_part_the_line() -> void:
	var tug: Boat = _boat(BoatCatalog.POLICE, Vector3(0.0, 0.0, 20.0))
	var fisher: Boat = _boat(BoatCatalog.FISHING)
	fisher.damage_engine(1000.0)
	assert_true(BoatActions.needs_tow(fisher), "dead engine")
	var rope: TowRope = TowRope.tie(tug, fisher, 12.0)
	tug.set_drive_input(0.35, 0.0, 0.0)
	await _wait(14.0)
	assert_true(is_instance_valid(rope), "a gentle pull holds")
	assert_true(fisher.global_position.z > 14.0, "the fishing boat follows: %.1f m" % fisher.global_position.z)
	assert_true(fisher.get_speed_kmh() > 3.0, "towed at %.1f km/h" % fisher.get_speed_kmh())
	# A jerk with slack in the line.
	tug.place(Transform3D(Basis.IDENTITY, fisher.global_position + Vector3(0.0, 0.0, 34.0)))
	tug.set_speed_kmh(70.0)
	tug.set_drive_input(1.0, 0.0, 0.0)
	await _wait(3.0)
	assert_false(is_instance_valid(rope), "a jerk parts it")


func test_boarding_waits_for_the_waves() -> void:
	var a: Boat = _boat(BoatCatalog.POLICE)
	var y: Boat = _boat(BoatCatalog.YACHT, Vector3((3.1 + 6.2) * 0.5 + 0.8, 0.0, 6.0))
	await _wait(1.0)
	assert_eq(BoatBoarding.find_target(a), y, "the yacht is alongside")
	assert_eq(BoatBoarding.check(a, y), BoatBoarding.Result.OK, "calm: jump any time")
	SpecialWeather.force_state(SpecialWeather.STORM)
	WaterProbe.snap()
	var ok: int = 0
	var wait: int = 0
	for i: int in 420:
		await get_tree().physics_frame
		a.global_position = Vector3(0.0, a.global_position.y, 0.0)
		y.global_position = Vector3(5.45, y.global_position.y, 6.0)
		match BoatBoarding.check(a, y):
			BoatBoarding.Result.OK:
				ok += 1
			BoatBoarding.Result.WAIT:
				wait += 1
	assert_true(ok > 20, "there are moments to jump (%d)" % ok)
	assert_true(wait > 60, "and moments to wait (%d)" % wait)
	a.set_speed_kmh(30.0)
	assert_eq(BoatBoarding.check(a, y), BoatBoarding.Result.TOO_FAST, "match the speed first")


func test_life_ring_rescue() -> void:
	var b: Boat = _boat(BoatCatalog.POLICE)
	var man: Swimmer = Swimmer.new()
	world.add_child(man)
	man.global_position = Vector3(9.0, 0.0, 2.0)
	var got: Array[Boat] = []
	man.rescued.connect(func(_s: Swimmer, by: Boat) -> void: got.append(by))
	await _wait(0.2)
	assert_eq(BoatActions.find(b)["id"], BoatActions.RING, "E throws the ring")
	LifeRing.throw_from(b, man.global_position)
	await _wait(11.0)
	assert_eq(got, [b] as Array[Boat], "he is on board")
	assert_eq(b.seated.size(), 1, "sitting on a seat")


func test_engine_hit_stops_the_boat() -> void:
	var s: Boat = _boat(BoatCatalog.SMUGGLER)
	var reasons: Array[StringName] = []
	s.engine_stopped.connect(func(r: StringName) -> void: reasons.append(r))
	s.set_speed_kmh(60.0)
	s.set_drive_input(1.0, 0.0, 0.0)
	assert_false(s.take_hit(60.0, null, s.to_global(Vector3(0.0, 0.6, 2.0))), "a hit in the bow leaves the engine alone")
	assert_near(s.engine_health, 100.0, 0.1, "engine untouched")
	s.take_hit(60.0, null, s.get_engine_point())
	assert_true(s.take_hit(60.0, null, s.get_engine_point()), "the second one stops it")
	await _wait(9.0)
	assert_eq(reasons, [&"shot"] as Array[StringName], "one signal")
	assert_true(s.get_speed_kmh() < 32.0, "it slows down: %.1f" % s.get_speed_kmh())


func test_chase_ai_flees_and_is_caught() -> void:
	SpecialWeather.force_state(SpecialWeather.RAIN)
	WaterProbe.snap()
	var s: Boat = _boat(BoatCatalog.SMUGGLER, Vector3(0.0, 0.0, 40.0))
	var p: Boat = _boat(BoatCatalog.POLICE)
	var runner: BoatDriver = BoatDriver.attach(s)
	runner.flee(p, [Vector3(0.0, 0.0, 200.0), Vector3(120.0, 0.0, 420.0), Vector3(60.0, 0.0, 700.0)] as Array[Vector3])
	var hunter: BoatDriver = BoatDriver.attach(p)
	hunter.chase(s)
	var stops: Array[StringName] = []
	runner.stopped.connect(func(r: StringName) -> void: stops.append(r))
	await _wait(9.0)
	assert_true(s.get_speed_kmh() > 40.0, "it runs: %.1f" % s.get_speed_kmh())
	assert_true(p.global_position.distance_to(s.global_position) < 170.0, "the police boat hangs on")
	# Shots at the engine end it.
	s.take_hit(200.0, p, s.get_engine_point())
	await _wait(16.0)
	assert_eq(stops, [&"engine"] as Array[StringName], "stopped")
	assert_true(p.global_position.distance_to(s.global_position) < 40.0, "caught up: %.1f m" % p.global_position.distance_to(s.global_position))


func test_driver_holds_alongside() -> void:
	var y: Boat = _boat(BoatCatalog.YACHT, Vector3(14.0, 0.0, 40.0))
	var p: Boat = _boat(BoatCatalog.POLICE)
	y.set_speed_kmh(24.0)
	var ahead: BoatDriver = BoatDriver.attach(y)
	ahead.patrol([Vector3(14.0, 0.0, 2000.0)] as Array[Vector3], 26.0, false)
	var meir: BoatDriver = BoatDriver.attach(p)
	meir.hold_alongside(y, -1.0)
	var held: int = 0
	for i: int in 30 * 60:
		await get_tree().physics_frame
		if BoatBoarding.find_target(p) == y and BoatBoarding.check(p, y) == BoatBoarding.Result.OK:
			held += 1
	assert_true(held > 240, "hull to hull at speed for %d steps" % held)


func test_fast_pass_rocks_the_tour_boat() -> void:
	var tour: Boat = _boat(BoatCatalog.TOUR, Vector3(8.5, 0.0, 60.0))
	var p: Boat = _boat(BoatCatalog.POLICE)
	var falls: Array[Boat] = []
	var back: Array[Node3D] = []
	tour.passenger_overboard.connect(func(_n: Node3D, by: Boat) -> void: falls.append(by))
	tour.passenger_recovered.connect(func(n: Node3D) -> void: back.append(n))
	p.set_speed_kmh(22.0)
	p.set_drive_input(0.25, 0.0, 0.0)
	await _wait(14.0)
	assert_eq(falls.size(), 0, "slow: nobody falls")
	p.place(Transform3D(Basis.IDENTITY, Vector3.ZERO))
	p.set_speed_kmh(74.0)
	p.set_drive_input(1.0, 0.0, 0.0)
	await _wait(5.0)
	assert_eq(falls, [p] as Array[Boat], "too fast: a passenger falls in, and we know who did it")
	await _wait(8.0)
	assert_eq(back.size(), 1, "the crew has him back on his seat")


func test_shallows_hold_a_boat() -> void:
	WaterProbe.add_shallow(Vector3(0.0, 0.0, 80.0), 26.0, 0.2)
	var s: Boat = _boat(BoatCatalog.SMUGGLER)
	s.set_speed_kmh(60.0)
	s.set_drive_input(1.0, 0.0, 0.0)
	await _wait(9.0)
	assert_true(s.aground, "stuck in the shallows")
	assert_true(absf(s.get_speed_kmh()) < 4.0, "stands: %.1f" % s.get_speed_kmh())
	s.set_drive_input(0.0, 1.0, 0.0)
	await _wait(12.0)
	assert_false(s.aground, "backs out")


func test_far_model_follows_the_same_course() -> void:
	var b: Boat = _boat(BoatCatalog.FISHING)
	b.set_simple(true)
	b.set_drive_input(1.0, 0.0, 0.0)
	await _wait(20.0)
	assert_near(b.get_speed_kmh(), b.spec.max_speed_kmh * 0.93, 4.0, "speed of the cheap model")
	b.set_simple(false)
	await _wait(1.0)
	assert_true(b.get_speed_kmh() > 15.0, "keeps its speed when it becomes real again")


func test_barrel_is_fished_out() -> void:
	var b: Boat = _boat(BoatCatalog.POLICE)
	var barrel: FloatingObject = FloatingObject.new()
	barrel.object_id = &"barrel_docs"
	world.add_child(barrel)
	barrel.global_position = Vector3(3.0, CityPlan.WATER_Y + 1.0, 0.0)
	await _wait(3.0)
	assert_near(barrel.global_position.y, WaterProbe.get_height(barrel.global_position.x, barrel.global_position.z), 0.35, "it floats")
	var found: Dictionary = BoatActions.find(b)
	assert_eq(found["id"], BoatActions.PICK_UP, "E fishes it out")
	assert_true((found["target"] as FloatingObject).pick_up(b), "taken")

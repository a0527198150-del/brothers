extends TestCase
## The rules round the vehicles without a street: decision table and plate answers by seed, judging a traffic stop,
## the tail meter, damage stages and repair, garage upgrades, places and laps of a race.

const SAMPLES: int = 4000


func _car(type: StringName, at: Vector3 = Vector3.ZERO) -> DrivableVehicle:
	var car: DrivableVehicle = DrivableVehicle.create(type)
	add_child(car)
	car.freeze = true
	car.global_position = at
	return car


func after_each() -> void:
	TimeWeather.set_night(false)


func test_decisions_follow_the_table() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for kind: StringName in CriminalCars.TABLE.keys():
		var row: Dictionary = CriminalCars.TABLE[kind]
		assert_eq(int(row["stop"]) + int(row["flee"]) + int(row["ram"]), 100, "%s adds up" % kind)
		var calm: Dictionary[StringName, int] = {&"stop": 0, &"flee": 0, &"ram": 0}
		var hot: Dictionary[StringName, int] = {&"stop": 0, &"flee": 0, &"ram": 0}
		for i: int in SAMPLES:
			calm[CriminalCars.decide(rng, kind, 40.0)] += 1
			hot[CriminalCars.decide(rng, kind, 90.0)] += 1
		assert_near(float(calm[&"stop"]) / SAMPLES, float(row["stop"]) / 100.0, 0.03, "%s stops" % kind)
		assert_near(float(calm[&"ram"]) / SAMPLES, float(row["ram"]) / 100.0, 0.03, "%s rams" % kind)
		assert_true(hot[&"flee"] >= calm[&"flee"] - SAMPLES / 50, "%s flees more where crime rules" % kind)
	# The same seed gives the same answer.
	rng.seed = 7
	var first: StringName = CriminalCars.decide(rng, CriminalCars.GANG, 50.0)
	rng.seed = 7
	assert_eq(CriminalCars.decide(rng, CriminalCars.GANG, 50.0), first, "by seed")


func test_plates_stay_the_same_and_missions_write_theirs() -> void:
	var registry: PlateRegistry = PlateRegistry.new()
	var honest: Dictionary = registry.check("24ה-166")
	assert_eq(honest["result"], CriminalCars.PLATE_CLEAN, "an honest car is clean")
	assert_false(PlateRegistry.is_offence(honest), "no offence")
	assert_false(str(honest["owner"]).is_empty() or str(honest["owner"]).contains("PLATE_"), "with an owner: %s" % honest["owner"])
	var stolen: Dictionary = registry.check("31ב-402", CriminalCars.STOLEN)
	assert_true([CriminalCars.PLATE_STOLEN, CriminalCars.PLATE_FAKE].has(stolen["result"]), "a stolen car: %s" % stolen["result"])
	assert_eq(registry.check("31ב-402")["result"], stolen["result"], "asked again: the same")
	registry.register("77ש-001", CriminalCars.PLATE_WANTED, "אדי", &"snake", &"flour_truck")
	assert_eq(registry.check("77ש-001")["owner"], "אדי", "a mission's own car")
	assert_true(PlateRegistry.is_offence(registry.check("77ש-001")), "wanted is a reason to arrest")
	registry.add_spied("77ש-001")
	registry.add_spied("77ש-001")
	assert_eq(registry.spied.size(), 1, "spied once")


func test_judging_a_stop() -> void:
	var stops: TrafficStops = TrafficStops.new()
	add_child(stops)
	var clean: Dictionary = {"result": CriminalCars.PLATE_CLEAN}
	var bad: Dictionary = {"result": CriminalCars.PLATE_STOLEN}
	var r: TrafficStops = stops
	assert_true(r.judge(TrafficStops.Choice.RELEASE, &"", clean, &"", &"", false)["right"], "an honest man may go")
	assert_false(r.judge(TrafficStops.Choice.RELEASE, CriminalCars.STOLEN, bad, &"", &"", false)["right"], "a stolen car may not")
	assert_true(float(r.judge(TrafficStops.Choice.TICKET, &"", clean, &"lamp", &"", false)["trust"]) > 0.0, "a fair ticket")
	assert_true(float(r.judge(TrafficStops.Choice.TICKET, &"", clean, &"", &"", false)["trust"]) < 0.0, "a ticket for nothing")
	assert_true(float(r.judge(TrafficStops.Choice.ARREST, &"", clean, &"", &"", false)["trust"]) < -1.0, "an arrest for nothing")
	assert_false(r.judge(TrafficStops.Choice.ARREST, CriminalCars.GANG, clean, &"", &"", false)["right"], "not yet: nothing known")
	assert_true(r.judge(TrafficStops.Choice.SEARCH, CriminalCars.GANG, clean, &"", &"weapon", false)["right"], "the search finds it")
	assert_true(r.judge(TrafficStops.Choice.ARREST, CriminalCars.GANG, clean, &"", &"weapon", true)["right"], "after the search he may be arrested")
	assert_true(r.judge(TrafficStops.Choice.ARREST, CriminalCars.STOLEN, bad, &"", &"", false)["right"], "or because of the plate")
	stops.free()


## A car driven by hand: the tail's meters without physics.
func _tail_run(tracker: TailTracker, seconds: float, dt: float = 0.1) -> void:
	for i: int in roundi(seconds / dt):
		if not tracker.active:
			return
		tracker.step(dt)


func test_tail_meter() -> void:
	var target: DrivableVehicle = _car(&"sedan")
	target.linear_velocity = Vector3(0.0, 0.0, 12.0)
	var me: DrivableVehicle = _car(&"unmarked_car", Vector3(0.0, 0.0, -80.0))
	var tracker: TailTracker = TailTracker.new()
	add_child(tracker)
	tracker.set_physics_process(false)
	var events: Array[String] = []
	tracker.warned.connect(func() -> void: events.append("warned"))
	tracker.blown.connect(func() -> void: events.append("blown"))
	tracker.lost.connect(func() -> void: events.append("lost"))
	tracker.start(target, func() -> Node3D: return me)
	tracker.add(0.5)
	_tail_run(tracker, 8.0)
	assert_eq(tracker.get_zone(), &"good", "80 m is good")
	assert_true(tracker.suspicion < 0.3, "calms down (%.2f)" % tracker.suspicion)
	# Too close behind him, in an unmarked car and in a marked one.
	me.global_position.z = -14.0
	var before: float = tracker.suspicion
	_tail_run(tracker, 2.0)
	var covert_rise: float = tracker.suspicion - before
	assert_true(covert_rise > 0.02, "close behind him he wonders")
	var marked: DrivableVehicle = _car(&"new_cruiser", me.global_position)
	me.global_position = Vector3(400.0, 0.0, 400.0)
	tracker.tail_getter = func() -> Node3D: return marked
	before = tracker.suspicion
	_tail_run(tracker, 2.0)
	assert_true(tracker.suspicion - before > covert_rise * 1.5, "a marked car is noticed sooner")
	# Another car between them hides him.
	var between: DrivableVehicle = _car(&"box_truck", Vector3(0.0, 0.0, -22.0))
	marked.global_position.z = -40.0
	before = tracker.suspicion
	_tail_run(tracker, 2.0)
	assert_true(tracker.suspicion < before, "a truck between them hides him")
	between.free()
	# Head-lights at night give him away; without them he drives in the dark.
	TimeWeather.set_night(true)
	marked.global_position.z = -60.0
	marked.set_headlights_forced(true)
	assert_true(tracker.rate(marked, Vector3(0.0, 0.0, -60.0)) > 0.0, "lights in the mirror")
	marked.lights_off = true
	assert_true(tracker.rate(marked, Vector3(0.0, 0.0, -60.0)) <= 0.0, "nothing to see without lights")
	TimeWeather.set_night(false)
	# Close for long: first a warning, then it is over.
	marked.global_position.z = -12.0
	_tail_run(tracker, 60.0)
	assert_eq(events, ["warned", "blown"] as Array[String], "warned first, then blown")
	# Far away for 20 s: lost.
	events.clear()
	marked.global_position.z = -260.0
	tracker.start(target, func() -> Node3D: return marked)
	_tail_run(tracker, 19.0)
	assert_eq(events.size(), 0, "19 s: not yet")
	assert_eq(tracker.get_zone(), &"far", "far")
	_tail_run(tracker, 2.0)
	assert_eq(events, ["lost"] as Array[String], "lost after 20 s")
	for node: Node in [target, me, marked, tracker]:
		node.free()


func test_damage_stages_and_repair() -> void:
	var car: DrivableVehicle = _car(&"new_cruiser")
	var d: VehicleDamage = car.damage
	var stages: Array[int] = []
	d.stage_changed.connect(func(s: int) -> void: stages.append(s))
	assert_eq(d.apply_impact(Vector3(0.0, 0.5, 2.0), 1.0), 0.0, "a parking bump does nothing")
	for i: int in 40:
		d.apply_damage(d.max_points * 0.03 / car.spec.damage_factor, VehicleDamage.Zone.FRONT)
	assert_eq(stages, [1, 2, 3, 4] as Array[int], "stage after stage")
	assert_true(d.is_engine_dead() and car.is_disabled(), "the engine stops at the last one")
	assert_true(d.dents[VehicleDamage.Zone.FRONT] > 0.9 and d.dents[VehicleDamage.Zone.REAR] == 0.0, "dents where it was hit")
	assert_true(d.is_smoking(), "smoke")
	assert_eq(d.get_repair_cost(), EconomySystem.compute_vehicle_repair_cost(car.spec.repair_value, 4), "10 % per stage")
	var armored: DrivableVehicle = _car(&"armored_cruiser", Vector3(20.0, 0.0, 0.0))
	assert_false(armored.damage.apply_bullet(armored.to_global(armored.damage.wheel_center(1))), "bullets do nothing to the armoured car")
	assert_true(car.damage.apply_bullet(car.to_global(d.wheel_center(2))), "but burst a tyre of the others")
	assert_true(d.is_tire_flat(2) and d.get_steer_pull() < 0.0, "it pulls to that side")
	d.step(VehicleDamage.RIM_AFTER_S + 0.5, 10.0)
	assert_eq(d.get_tire_grip(2), VehicleDamage.RIM_GRIP, "on the rim after ten seconds")
	var state: Dictionary = JSON.parse_string(JSON.stringify(d.get_state())) as Dictionary
	armored.damage.apply_state(state)
	assert_true(armored.damage.stage >= 3 and armored.damage.is_tire_flat(2), "the state goes through a save")
	d.repair()
	assert_eq(d.stage, 0, "as new")
	assert_eq(d.flat_count(), 0, "tyres too")
	assert_false(car.is_disabled() or d.is_smoking(), "and drives")
	car.free()
	armored.free()


func test_upgrades_change_the_car() -> void:
	var car: DrivableVehicle = _car(&"new_cruiser")
	assert_eq(car.upgrades.get_siren_tones().size(), 2, "lights and the wail")
	var top: float = car.tuning.max_speed_kmh
	for id: StringName in [&"engine_1", &"engine_2", &"brakes_1", &"tires_street", &"armor_1", &"push_bar", &"siren_yelp", &"siren_hilo", &"car_computer"]:
		car.upgrades.install(id)
	car.refresh_upgrades()
	assert_true(car.tuning.max_speed_kmh > top or car.tuning.torque_curve_nm[2] > car.spec.tuning.torque_curve_nm[2], "a stronger engine drives faster")
	assert_true(car.damage.armor_reduction > 0.0 and car.damage.push_bar, "armour and bar")
	assert_eq(car.upgrades.get_siren_tones().size(), 4, "two more tones")
	car.set_siren(true)
	car.set_siren_tone(DrivableVehicle.SirenTone.HI_LO)
	assert_eq(car.get_siren_tone(), DrivableVehicle.SirenTone.HI_LO, "hi-lo sounds")
	car.free()


func test_race_places_laps_and_end() -> void:
	var course: RaceCourse = RaceCourse.new()
	add_child(course)
	course.set_physics_process(false)
	course.setup(PackedVector3Array([Vector3.ZERO, Vector3(80.0, 0.0, 0.0), Vector3(80.0, 0.0, 80.0), Vector3(0.0, 0.0, 80.0)]), 2, true, false)
	var me: Node3D = Node3D.new()
	var other: Node3D = Node3D.new()
	add_child(me)
	add_child(other)
	course.add_racer(me, true)
	course.add_racer(other, false, "X")
	var laps: Array[int] = []
	course.lap_finished.connect(func(r: Node3D, lap: int, _s: float) -> void:
		if r == me:
			laps.append(lap))
	var results: Array = []
	course.finished.connect(func(list: Array[Dictionary]) -> void: results.append_array(list))
	var counts: Array[int] = []
	course.countdown_changed.connect(func(s: int) -> void: counts.append(s))
	course.start(2.0)
	for i: int in 25:
		course._physics_process(0.1)
	assert_true(course.running and counts.has(1) and counts.has(0), "three, two, one, go")
	assert_eq(course.gates_per_race(), 8, "two laps of four gates")
	for step: int in 8:
		var gate: Vector3 = course.checkpoints[(step + 1) % 4]
		me.global_position = gate
		course._physics_process(1.0)
		if step == 0:
			assert_eq(course.get_place(me), 1, "I lead")
			assert_eq(course.get_place(other), 2, "he follows")
			other.global_position = course.checkpoints[2]
			course._physics_process(0.1)
			assert_eq(course.find(other).passed, 0, "a gate he skipped does not count")
	assert_eq(laps, [1, 2] as Array[int], "two laps")
	assert_eq(results.size(), 2, "the end")
	assert_true(bool(results[0]["player"]) and int(results[0]["place"]) == 1, "I won")
	assert_true(float(results[1]["time"]) > float(results[0]["time"]), "he needs longer")
	for node: Node in [course, me, other]:
		node.free()


## A winding road outside the grid: the lanes carry their street's name.
func test_a_network_from_any_lane_graph() -> void:
	var graph: TrafficLaneGraph = TrafficLaneGraph.new()
	var a: int = graph.add_lane(PackedVector3Array([Vector3.ZERO, Vector3(40.0, 0.0, 30.0), Vector3(120.0, 0.0, 40.0)]), 0, -1.0, -1, false, 12.0)
	var b: int = graph.add_lane(PackedVector3Array([Vector3(120.0, 0.0, 40.0), Vector3(200.0, 0.0, 120.0)]), 0, -1.0, -1, false, 12.0)
	graph.connect_lanes(a, b)
	var streets: Array[Dictionary] = [{"id": &"hill_road", "name_key": "CAR_NAME_SEDAN", "half_road": 5.0}, {"id": &"quarry_road", "name_key": "CAR_NAME_TAXI", "half_road": 5.0}]
	var names: Array[StringName] = [&"hill_road", &"quarry_road"]
	var none: Array[Dictionary] = []
	var net: RoadNetwork = RoadNetwork.from_graph(graph, streets, none, names)
	assert_eq(net.street_at(Vector3(60.0, 0.0, 33.0)), &"hill_road", "on the first")
	assert_eq(net.street_at(Vector3(170.0, 0.0, 92.0)), &"quarry_road", "on the second")
	var route: RoadNetwork.Route = net.find_route(Vector3(5.0, 0.0, 3.0), Vector3.RIGHT, Vector3(190.0, 0.0, 111.0))
	assert_near(route.length, 220.0, 12.0, "a way over both")


func test_surfaces_change_the_grip() -> void:
	var dry: float = VehicleSurface.grip(VehicleSurface.ASPHALT, 0.0)
	assert_eq(dry, 1.0, "dry asphalt")
	assert_near(VehicleSurface.grip(VehicleSurface.ASPHALT, 1.0), 0.8, 0.001, "wet")
	assert_true(VehicleSurface.grip(VehicleSurface.GRAVEL, 0.0) < 0.75 and VehicleSurface.grip(VehicleSurface.DIRT, 1.0) < 0.5, "gravel, mud")
	assert_true(VehicleSurface.grip(VehicleSurface.DIRT, 0.0, 0.8, 1.3) > VehicleSurface.grip(VehicleSurface.DIRT, 0.0), "the jeep likes dirt")
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(VehicleSurface.META, VehicleSurface.COBBLE)
	assert_eq(VehicleSurface.at(Vector3.ZERO, body), VehicleSurface.COBBLE, "the ground says what it is")
	body.free()

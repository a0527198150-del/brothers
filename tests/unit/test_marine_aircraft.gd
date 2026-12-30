extends TestCase
## Helicopter (take-off, hover, landing, weather, block, track), drone (battery, range, thermal, seeing), small planes
## (landing, run-up stopped by cars, propeller, emergency).

var world: Node3D = null


func before_each() -> void:
	SpecialWeather.force_state(SpecialWeather.CLEAR)
	world = Node3D.new()
	add_child(world)
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = Constants.PHYSICS_LAYER_WORLD
	BoatHull.add_box(ground, Vector3(0.0, -0.5, 0.0), Vector3(3000.0, 1.0, 3000.0))
	world.add_child(ground)
	# Far inland: no water below.
	world.position = Vector3(1500.0, 0.0, 2000.0)


func after_each() -> void:
	SpecialWeather.force_state(&"")
	if is_instance_valid(world):
		world.queue_free()


func _wait(seconds: float) -> void:
	for i: int in int(seconds * float(Engine.physics_ticks_per_second)):
		await get_tree().physics_frame


func _heli(kind: StringName = Helicopter.KIND_POLICE, at: Vector3 = Vector3.ZERO) -> Helicopter:
	var h: Helicopter = Helicopter.create(kind)
	h.position = at
	world.add_child(h)
	return h


func _wall(at: Vector3, size: Vector3) -> void:
	var b: StaticBody3D = StaticBody3D.new()
	b.collision_layer = Constants.PHYSICS_LAYER_WORLD
	BoatHull.add_box(b, at, size)
	world.add_child(b)


func test_take_off_hover_and_land() -> void:
	var h: Helicopter = _heli()
	h.start_engine()
	h.set_flight_input(0.0, 0.0, 0.0, 1.0)
	await _wait(2.0)
	assert_true(h.on_ground, "no lift before the rotor is up to speed")
	await _wait(7.0)
	assert_true(h.global_position.y > 15.0, "climbs: %.1f m" % h.global_position.y)
	h.set_flight_input(1.0, 0.0, 0.0, 0.0)
	await _wait(6.0)
	assert_true(h.get_speed_kmh() > 90.0, "flies: %.0f km/h" % h.get_speed_kmh())
	h.set_flight_input(0.0, 0.0, 0.0, 0.0)
	await _wait(7.0)
	var y: float = h.global_position.y
	var at: Vector3 = h.global_position
	await _wait(3.0)
	assert_true(h.get_speed_kmh() < 6.0, "hands off: it stops in the air")
	assert_near(h.global_position.y, y, 0.6, "and keeps its height")
	assert_true(h.global_position.distance_to(at) < 3.5, "only the wind moves it")
	assert_true(h.can_land_here(), "free flat ground below")
	h.auto_landing = true
	var fall: float = 0.0
	for i: int in 60 * 16:
		await get_tree().physics_frame
		fall = -h.velocity.y if h.ground_clearance < 0.6 and not h.on_ground else fall
		if h.on_ground:
			break
	assert_true(h.on_ground, "landed by itself")
	assert_true(fall < 1.6, "softly: %.2f m/s" % fall)


func test_assistant_stops_before_a_tower() -> void:
	_wall(Vector3(0.0, 40.0, 140.0), Vector3(60.0, 80.0, 20.0))
	var h: Helicopter = _heli()
	h.set_flying(world.global_position + Vector3(0.0, 20.0, 0.0), 0.0)
	var hits: Array[float] = []
	h.bumped.connect(func(strength: float) -> void: hits.append(strength))
	h.set_flight_input(1.0, 0.0, 0.0, 0.0)
	await _wait(7.0)
	assert_true(h.global_position.z - world.global_position.z < 131.0, "it never goes through")
	for v: float in hits:
		assert_true(v < 9.0, "only a soft bump: %.1f" % v)


func test_storm_keeps_it_down() -> void:
	SpecialWeather.force_state(SpecialWeather.STORM)
	var h: Helicopter = _heli()
	var reasons: Array[StringName] = []
	h.takeoff_refused.connect(func(reason: StringName) -> void: reasons.append(reason))
	h.engine = 1.0
	h.start_engine()
	h.set_flight_input(0.0, 0.0, 0.0, 1.0)
	await _wait(0.5)
	assert_true(h.on_ground)
	assert_eq(reasons, [SpecialWeather.STORM] as Array[StringName])


## Mission 4.10: the Fox's helicopter warms up; ours comes, hangs in front of it, its pilot gives up.
func test_police_helicopter_blocks_the_private_one() -> void:
	var fox: Helicopter = _heli(Helicopter.KIND_PRIVATE)
	var fox_pilot: HelicopterPilot = HelicopterPilot.attach(fox)
	var log: Array[String] = []
	fox_pilot.gave_up.connect(func() -> void: log.append("gave_up"))
	fox.took_off.connect(func() -> void: log.append("took_off"))
	fox_pilot.start_and_take_off(16.0)
	var ours: Helicopter = _heli(Helicopter.KIND_POLICE, Vector3(150.0, 0.0, -60.0))
	ours.set_flying(world.global_position + Vector3(150.0, 40.0, -60.0), 0.0)
	var pilot: HelicopterPilot = HelicopterPilot.attach(ours)
	pilot.block(fox)
	await _wait(15.0)
	assert_true(pilot.is_blocking(fox), "in its place in time: %s" % str(ours.global_position - fox.global_position))
	await _wait(6.0)
	assert_eq(log, ["gave_up"] as Array[String])
	assert_true(fox.on_ground and not fox.engine_on, "engine off, still on the pad")
	# Rotor wash leans on whoever stands below.
	var push: Vector3 = ours.wash.get_push(fox.global_position + Vector3(4.0, 0.0, 6.0))
	assert_true(push.length() > 0.2, "hard to stand in the wind of the blades: %s" % push)
	# Without a blocker it would have gone.
	var free: Helicopter = _heli(Helicopter.KIND_PRIVATE, Vector3(-200.0, 0.0, 0.0))
	HelicopterPilot.attach(free).start_and_take_off(1.0)
	await _wait(3.5)
	assert_true(not free.on_ground, "a free one takes off")


func test_pilot_follows_and_lands_on_a_roof() -> void:
	_wall(Vector3(0.0, 9.0, 90.0), Vector3(24.0, 18.0, 24.0))
	var h: Helicopter = _heli()
	var pilot: HelicopterPilot = HelicopterPilot.attach(h)
	h.set_flying(world.global_position + Vector3(0.0, 20.0, 0.0), 0.0)
	var car: Node3D = Node3D.new()
	world.add_child(car)
	pilot.follow(car, Vector3(0.0, 26.0, 0.0))
	for i: int in 60 * 8:
		car.position.x += 14.0 / 60.0
		await get_tree().physics_frame
	var d: Vector3 = h.global_position - car.global_position
	assert_true(Vector2(d.x, d.z).length() < 16.0, "over a car at 50 km/h: %s" % d)
	pilot.land_at(world.global_position + Vector3(0.0, 18.0, 90.0))
	for i: int in 60 * 40:
		await get_tree().physics_frame
		if h.on_ground:
			break
	await _wait(0.2)
	assert_true(h.on_ground and h.global_position.y > 17.5, "on the roof: %s" % (h.global_position - world.global_position))
	assert_false(h.engine_on)


func test_drone_battery_range_and_landing() -> void:
	var owner: Node3D = Node3D.new()
	world.add_child(owner)
	var d: Drone = Drone.launch(world, world.global_position + Vector3(0.0, 1.5, 0.0), owner)
	d.wind_share = 0.0
	var log: Array[String] = []
	d.battery_low.connect(func() -> void: log.append("low"))
	d.battery_empty.connect(func() -> void: log.append("empty"))
	d.landed.connect(func(_at: Vector3) -> void: log.append("landed"))
	d.recalled.connect(func() -> void: log.append("back"))
	await _wait(1.0)
	assert_true(d.global_position.y > 2.5, "leaves the hand upward")
	assert_near(d.battery_s, AircraftNumbers.DRONE_BATTERY_S - 1.0, 0.1, "three minutes")
	d.range_m = 40.0
	d.set_flight_input(Vector3(0.0, 0.0, 1.0), 0.0)
	await _wait(4.5)
	assert_true(log.has("back"), "turns back at the end of its range")
	await _wait(9.0)
	assert_true(log.has("landed"), "and lands at its owner: %s" % (d.global_position - owner.global_position))
	assert_true(d.global_position.distance_to(owner.global_position) < 4.0)
	log.clear()
	d.range_m = 400.0
	d.is_flying = true
	d.mode = Drone.Mode.MANUAL
	d.set_flight_input(Vector3(0.0, 1.0, 0.0), 0.0)
	d.battery_s = AircraftNumbers.DRONE_BATTERY_S * 0.2 + 0.5
	await _wait(1.0)
	d.battery_s = 0.5
	await _wait(8.0)
	assert_eq(log, ["low", "empty", "landed"] as Array[String])


func test_drone_sees_people_and_marks() -> void:
	var d: Drone = Drone.launch(world, world.global_position + Vector3(0.0, 12.0, 0.0), null)
	d.wind_share = 0.0
	d.set_heading(0.0)
	d.set_gimbal(-0.6)
	var ahead: Array[CharacterBody3D] = []
	for i: int in 3:
		var p: CharacterBody3D = CharacterBody3D.new()
		p.collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
		BoatHull.add_box(p, Vector3(0.0, 0.9, 0.0), Vector3(0.6, 1.8, 0.6))
		p.add_child(HumanModel.new())
		p.add_to_group(&"drone_targets")
		p.position = Vector3(-6.0 + 6.0 * float(i), 0.0, 19.0 if i < 2 else -30.0)
		world.add_child(p)
		ahead.append(p)
	await _wait(1.0)
	assert_eq(d.get_seen(&"drone_targets").size(), 2, "the two in front are found, the one behind not")
	d.set_heading(PI)
	await _wait(1.0)
	assert_eq(d.get_seen(&"drone_targets").size(), 3)
	d.set_thermal(true)
	assert_true(d._warm.size() >= 3, "warm people glow")
	d.set_thermal(false)
	d.set_heading(0.0)
	d.global_position = world.global_position + Vector3(0.0, 13.0, 0.0)
	d._air = Vector3.ZERO
	var marks: Array = []
	d.target_marked.connect(func(t: Node3D, at: Vector3) -> void: marks.append([t, at]))
	await _wait(0.1)
	var at: Vector3 = d.mark()
	assert_true(at.is_finite() and marks.size() == 1, "T marks the middle of the picture")


const RUNWAY: float = 700.0


func _plane(kind: StringName = PlaneBuilder.LIGHT) -> LightPlane:
	var p: LightPlane = LightPlane.create(kind)
	world.add_child(p)
	return p


func test_plane_lands_and_stops() -> void:
	var p: LightPlane = _plane()
	var log: Array[String] = []
	p.touched_down.connect(func() -> void: log.append("touch"))
	p.stopped.connect(func() -> void: log.append("stop"))
	var from: Vector3 = world.global_position
	p.land(from, from + Vector3(0.0, 0.0, RUNWAY))
	assert_true(p.is_in_air())
	for i: int in 60 * 70:
		await get_tree().physics_frame
		if log.size() == 2:
			break
	assert_eq(log, ["touch", "stop"] as Array[String])
	var z: float = p.global_position.z - from.z
	assert_true(z > 100.0 and z < RUNWAY, "stands on the runway at %.0f m" % z)
	await _wait(0.1)
	assert_true(p.door.enabled, "now the pilot can be reached")
	var who: Array = []
	p.pilot_reached.connect(func(actor: Node) -> void: who.append(actor))
	p.door.interaction_completed.emit(world)
	assert_eq(who.size(), 1)


## Mission 5.10: the row of police cars on the runway.
func test_take_off_is_stopped_by_cars() -> void:
	var p: LightPlane = _plane(PlaneBuilder.DARK)
	p.park(world.global_position, 0.0)
	var car: StaticBody3D = StaticBody3D.new()
	car.collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	BoatHull.add_box(car, Vector3(0.0, 0.8, 0.0), Vector3(4.6, 1.6, 2.0))
	car.position = Vector3(0.0, 0.0, 160.0)
	world.add_child(car)
	var log: Array[String] = []
	p.way_blocked.connect(func(_by: Node3D) -> void: log.append("blocked"))
	p.pilot_gave_up.connect(func() -> void: log.append("gave_up"))
	p.airborne.connect(func() -> void: log.append("air"))
	p.take_off(world.global_position + Vector3(0.0, 0.0, 900.0))
	for i: int in 60 * 40:
		await get_tree().physics_frame
		if log.size() >= 2:
			break
	assert_eq(log, ["blocked", "gave_up"] as Array[String])
	var gap: float = 160.0 - (p.global_position.z - world.global_position.z)
	assert_true(gap > 5.0, "stands before them, %.0f m" % gap)
	# Without the cars it flies.
	car.queue_free()
	await _wait(0.1)
	log.clear()
	p.take_off(world.global_position + Vector3(0.0, 0.0, 900.0))
	await _wait(22.0)
	assert_true(log.has("air"), "free runway: it lifts off")


func test_propeller_pushes_back() -> void:
	var p: LightPlane = _plane(PlaneBuilder.DUSTER)
	p.park(world.global_position, 0.0)
	p.prop = 1.0
	p.start_engine()
	var man: CharacterBody3D = CharacterBody3D.new()
	man.collision_mask = Constants.PHYSICS_LAYER_WORLD
	var c: CollisionShape3D = CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	(c.shape as CapsuleShape3D).radius = 0.3
	(c.shape as CapsuleShape3D).height = 1.8
	c.position.y = 0.95
	man.add_child(c)
	man.add_to_group(&"suspects")
	man.position = Vector3(0.3, 0.05, 4.4)
	world.add_child(man)
	var warned: Array = []
	p.propeller_warning.connect(func(who: Node3D) -> void: warned.append(who))
	# He walks straight at it for two seconds.
	for i: int in 120:
		man.move_and_collide(Vector3(0.0, 0.0, -2.0 / 60.0))
		await get_tree().physics_frame
	var local: Vector3 = p.to_local(man.global_position)
	assert_true(not warned.is_empty(), "he was warned")
	assert_true(local.z > PlaneBuilder.NOSE_Z - 0.1 or Vector2(local.x, 0.0).length() > 1.2, "never in the propeller: %s" % local)


func test_emergency_landing() -> void:
	var p: LightPlane = _plane()
	var log: Array[String] = []
	p.landed_safely.connect(func() -> void: log.append("safe"))
	p.land_in_emergency(world.global_position, world.global_position + Vector3(0.0, 0.0, RUNWAY))
	await _wait(1.0)
	assert_true(p._smoke.emitting and not p.engine_on, "smoke, dead engine")
	for i: int in 60 * 70:
		await get_tree().physics_frame
		if not log.is_empty():
			break
	assert_eq(log, ["safe"] as Array[String])

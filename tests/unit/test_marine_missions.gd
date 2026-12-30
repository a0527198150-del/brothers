extends TestCase
## One short, working example for every mission, dispatch call and challenge that needs a boat, a train or an aircraft:
## docs/handoff/marine.md points here. Mission authors copy from these functions; each one runs and is checked.

const LinkTest: GDScript = preload("res://tests/unit/test_marine_link.gd")
## A free piece of sea in front of the harbour.
const SEA: Vector3 = Vector3(-300.0, CityPlan.WATER_Y, 700.0)

var world: Node3D = null
var link: SpecialVehiclesLink = null
var player: PlayerController = null
var events: Array[String] = []


func before_each() -> void:
	SpecialWeather.force_state(SpecialWeather.CLEAR)
	EconomySystem.reset_state()
	GameState.flags.erase(SpecialVehiclesLink.FLAG)
	events.clear()
	world = LinkTest.StubWorld.new()
	world.world_root = Node3D.new()
	world.hud_root = Node.new()
	world.streamer = LinkTest.StubStreamer.new()
	world.prompts = LinkTest.StubPrompts.new()
	for n: Node in [world.world_root, world.hud_root, world.streamer, world.prompts]:
		world.add_child(n)
	player = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.capture_mouse = false
	player.make_camera_current = false
	world.player = player
	world.add_child(player)
	add_child(world)
	player.global_position = SEA + Vector3(0.0, 4.0, -40.0)
	player.set_physics_process(false)
	link = SpecialVehiclesLink.new()
	world.add_child(link)
	link.bind_world(world)


func after_each() -> void:
	SpecialWeather.force_state(&"")
	WaterProbe.clear_shallows()
	if is_instance_valid(world):
		world.queue_free()
	EconomySystem.reset_state()


func _wait(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().physics_frame


func _until(done: Callable, seconds: float) -> bool:
	for i: int in int(seconds * 60.0):
		if done.call():
			return true
		await get_tree().physics_frame
	return done.call()


func _note(event: String) -> void:
	events.append(event)


func _suspect(id: StringName, at: Vector3) -> Suspect:
	return ActorFactory.spawn_suspect({"id": id, "position": at}, world)


func _ground(center: Vector3, size: Vector2) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	BoatHull.add_box(body, center + Vector3(0.0, -0.5, 0.0), Vector3(size.x, 1.0, size.y))
	world.add_child(body)


# ------------------------------------------------------------------------------------------------- chapter 2
## 2.5 The freight train: slow at first, a chase over the roofs, the bridge beam, the stop at the Water Junction.
func test_mission_2_5_freight_train() -> void:
	var line: FreightLine = link.freight
	var train_s: float = line.track.closest(Vector3(2620.0, 0.4, 2000.0))
	line.take_control(&"chase", train_s, 1.0)
	line.speed_limit = 2.2
	line.update_view(line.track.sample(train_s), true)
	assert_not_null(line.train)
	line.depart()
	await _wait(0.3)
	# The driver climbs on and runs forward; Rafi says "faster" when the player is on the roof too.
	var driver: Suspect = _suspect(&"m25_driver", line.train.cars[8].roof_point(0.0))
	var runner: RoofRunner = RoofRunner.start(driver, line.train, 8, 4.3, 2)
	line.train.rider_ducked_beam.connect(func(_who: Node3D, _car: RailCar) -> void: _note("ducked"))
	line.junction_reached.connect(_note.bind("junction"))
	line.speed_limit = 14.0
	await _wait(4.0)
	assert_true(is_instance_valid(runner) and line.train.get_riders().has(driver), "he rides and runs")
	assert_true(line.get_junction_eta_s() > 60.0, "the timer of the mission: %.0f s" % line.get_junction_eta_s())
	line.release_control()


# ------------------------------------------------------------------------------------------------- chapter 3
## 3.4 The first boat: a loan until the end of the chapter, a lesson, a suspicious fishing boat, docking.
func test_mission_3_4_first_boat() -> void:
	var loan: Boat = link.give_boat(BoatCatalog.HARBOR_POLICE, &"harbor_loan")
	assert_true(loan.mooring != null, "tied up in the marina")
	var fishers: Boat = link.spawn_boat(BoatCatalog.FISHING, SEA, 0.0, &"m34_fishers", false)
	BoatDriver.attach(fishers).stop_boat()
	loan.docked.connect(func(_m: Mooring, perfect: bool) -> void: _note("perfect" if perfect else "docked"))
	# The player's own keys do this; here the boat is put in front of the berth, slow and straight.
	var berth: Mooring = link.get_mooring(&"mooring_harbor_2")
	loan.unmoor()
	loan.place(berth.get_boat_pose(loan))
	loan.start_docking_check()
	await _wait(0.2)
	assert_true(loan.moor(berth))
	assert_eq(events, ["perfect"] as Array[String])


## 3.5 The river chase: out from behind the breakwater, up the river, the barrel, the shallows.
func test_mission_3_5_river_chase() -> void:
	link.ships.call_ship(true) # the Harbor Bridge rises for it: pass before it comes down again
	var fast: Boat = link.spawn_boat(BoatCatalog.SMUGGLER, Vector3(700.0, 0.0, 1440.0), PI * 0.5, &"m35_fast", false)
	var end: Vector3 = Vector3(860.0, 0.0, 1430.0)
	WaterProbe.add_shallow(end, 28.0, 0.2)
	var driver: BoatDriver = BoatDriver.attach(fast)
	driver.stopped.connect(func(reason: StringName) -> void: _note("stopped_%s" % reason))
	driver.flee(player, [Vector3(780.0, 0.0, 1440.0), end] as Array[Vector3])
	# Behind it: the tour boat on its slow line, and the barrel they throw overboard.
	var tour: Boat = link.spawn_boat(BoatCatalog.TOUR, Vector3(1540.0, 0.0, 1455.0), -PI * 0.5, &"m35_tour", false)
	BoatDriver.attach(tour).patrol([Vector3(1500.0, 0.0, 1455.0), Vector3(1700.0, 0.0, 1455.0)] as Array[Vector3], 9.0)
	var barrel: FloatingObject = FloatingObject.new()
	barrel.object_id = &"m35_barrel"
	link.root.add_child(barrel)
	barrel.global_position = Vector3(760.0, -1.5, 1440.0)
	assert_true(await _until(func() -> bool: return not events.is_empty(), 40.0), "stuck in the shallows")
	assert_true(fast.aground, "%s" % [events])
	assert_true(SpecialStage.get_give_up_point(fast).distance_to(fast.global_position) < 6.0, "here they stand up")


## 3.6 The lighthouse: a lamp that searches, a boat that drifts without engine and lights.
func test_mission_3_6_lighthouse() -> void:
	var lamp: Searchlight = Searchlight.new()
	lamp.range_m = 420.0
	lamp.angle_deg = 4.0
	world.add_child(lamp)
	lamp.global_position = SEA + Vector3(0.0, 26.0, -120.0)
	var dark: Boat = link.spawn_boat(BoatCatalog.SMUGGLER, SEA, 0.0, &"m36_silent", false)
	var driver: BoatDriver = BoatDriver.attach(dark)
	driver.drift_silently()
	lamp.set_on(true)
	lamp.aim_at(SEA + Vector3(120.0, 0.0, 0.0))
	await _wait(1.5)
	assert_false(lamp.is_lit(dark), "not there")
	lamp.aim_at(dark.global_position)
	await _wait(1.5)
	assert_true(lamp.is_lit(dark), "found")
	# "Boat 2, take it": a police boat with officers goes there by itself.
	var ours: Boat = link.spawn_boat(BoatCatalog.POLICE, SEA + Vector3(60.0, 0.0, 0.0), -PI * 0.5, &"m36_unit", false)
	BoatDriver.attach(ours).chase(dark)
	assert_true(await _until(func() -> bool: return ours.global_position.distance_to(dark.global_position) < 22.0, 25.0), "beside it")


## 3.8 The storm: the fishermen by the rocks, a rope, a tow through high waves.
func test_mission_3_8_storm_tow() -> void:
	SpecialWeather.force_state(SpecialWeather.STORM)
	WaterProbe.snap()
	var fishers: Boat = link.spawn_boat(BoatCatalog.FISHING, SEA, 0.0, &"m38_fishers", false)
	fishers.damage_engine(9999.0)
	var ours: Boat = link.spawn_boat(BoatCatalog.POLICE, SEA + Vector3(0.0, 0.0, 14.0), 0.0, &"m38_police")
	await _wait(1.0)
	var rope: TowRope = TowRope.tie(ours, fishers)
	rope.parted.connect(_note.bind("parted"))
	ours.set_drive_input(0.35, 0.0, 0.0)
	await _wait(9.0)
	assert_eq(events, [] as Array[String], "gentle throttle: the rope holds")
	assert_true(fishers.global_position.z > SEA.z + 3.0, "under way: %.1f m" % (fishers.global_position.z - SEA.z))
	assert_true(fishers.global_basis.y.y > 0.6 and ours.global_basis.y.y > 0.6, "both afloat")


## 3.10 The Captain falls: escorts stopped by their engines, Meir holds beside the yacht, the jump, the bag.
func test_mission_3_10_yacht() -> void:
	var yacht: Boat = link.spawn_boat(BoatCatalog.YACHT, SEA, 0.0, &"m310_black_wave", false)
	var skipper: BoatDriver = BoatDriver.attach(yacht)
	skipper.travel_to(SEA + Vector3(0.0, 0.0, 900.0), 22.0)
	var escort: Boat = link.spawn_boat(BoatCatalog.ESCORT, SEA + Vector3(-30.0, 0.0, 0.0), 0.0, &"m310_escort_1", false)
	BoatDriver.attach(escort).follow(yacht, 24.0)
	# Bullets into the engine (CombatBus reports them by itself in the game).
	for i: int in 9:
		escort.take_hit(34.0, player, escort.get_engine_point())
	assert_true(escort.engine_dead)
	var ours: Boat = link.spawn_boat(BoatCatalog.POLICE, SEA + Vector3(12.0, 0.0, -10.0), 0.0, &"m310_police")
	assert_true(link.enter(ours))
	ours.set_speed_kmh(20.0)
	# In the game E does this when the yacht is near and Meir is on board; true = also without a partner.
	assert_true(link.hand_over_wheel(yacht, true), "Meir holds the wheel")
	assert_true(await _until(func() -> bool: return link._helmsman.is_alongside(), 60.0), "hull to hull")
	# E jumps when both boats rise: BoatActions offers it, BoatBoarding.check() says when.
	assert_true(await _until(func() -> bool: return BoatBoarding.check(ours, yacht) == BoatBoarding.Result.OK, 20.0), "the wave that lifts both")
	link.jump_to(yacht)
	await _wait(1.2)
	assert_true(yacht.to_local(player.global_position).length() < yacht.spec.length_m * 0.6, "on the deck")
	var bag: FloatingObject = FloatingObject.new()
	bag.kind = FloatingObject.KIND_BAG
	bag.object_id = &"m310_ledger"
	bag.can_pick_up = false # only Raam
	link.root.add_child(bag)
	bag.global_position = SEA + Vector3(6.0, 0.5, -10.0)
	bag.picked_up.connect(func(_o: FloatingObject, _by: Node) -> void: _note("raam"))
	bag.can_pick_up = true
	bag.pick_up(player)
	assert_eq(events, ["raam"] as Array[String])


# ------------------------------------------------------------------------------------------------- chapter 4
## 4.7 The metro: Hale on "platform 2, third car", "excuse me, police", stop at the City Hall, the service room.
func test_mission_4_7_metro() -> void:
	var metro: MetroLine = link.metro
	var at: Transform3D = MetroPlan.get_platform(MetroPlan.CENTRAL_SQUARE, 1)
	var run: MetroRun = metro.call_train(MetroPlan.CENTRAL_SQUARE, 1, 0.5)
	var train: MetroTrain = metro.show_run(run)
	train.crowd = 12
	metro.set_physics_process(false) # (this test has no camera near; in the game leave it on)
	var hale: Suspect = _suspect(&"m47_hale", train.get_inside(2, 2.0))
	var car: MetroCar = train.cars[1]
	car.set_passengers(12)
	assert_true(car.passengers.size() > 6)
	var asked: int = car.ask_way(player, 100.0)
	assert_true(asked >= 0, "they step aside: %d" % asked)
	var pointing: MetroPassenger = car.point_the_way(player, hale.global_position)
	assert_not_null(pointing)
	metro.hold_at(run, MetroPlan.CITY_HALL) # Shalom asks the driver to wait there
	var room: Dictionary = MetroStructure.get_service_room()
	assert_true(MetroPlan.in_tube(room["door"]) and at.origin.distance_to(room["inside"]) > 100.0)
	assert_true(MetroStructure.get_walkway(500.0).distance_to(room["door"]) < 45.0, "along the wall")


## 4.10 The Fox falls: his helicopter starts slowly; if he gets that far, Adams blocks it.
func test_mission_4_10_roof() -> void:
	var roof: Vector3 = Vector3(1500.0, 90.0, 600.0)
	_ground(roof, Vector2(60.0, 60.0))
	var fox: Helicopter = link.spawn_helicopter(Helicopter.KIND_PRIVATE, roof + Vector3.UP * 0.1, 0.0, &"m410_fox", false)
	var pilot: HelicopterPilot = HelicopterPilot.attach(fox)
	pilot.gave_up.connect(_note.bind("gave_up"))
	fox.engine_started.connect(_note.bind("too_late_for_the_optional_goal"))
	pilot.start_and_take_off(40.0)
	assert_true(link.call_helicopter(roof, fox, true, 0.5), "borrowed, with Ron Adams")
	assert_true(await _until(func() -> bool: return events.has("gave_up"), 80.0), "%s" % [events])
	assert_true(fox.on_ground)
	link.send_helicopter_home()


# ------------------------------------------------------------------------------------------------- chapter 5
## 5.4 The radio tower: a borrowed drone finds three people.
func test_mission_5_4_drone() -> void:
	_ground(Vector3(3200.0, 0.0, 900.0), Vector2(200.0, 200.0))
	player.global_position = Vector3(3200.0, 0.1, 900.0)
	for i: int in 3:
		_suspect(StringName("m54_guard_%d" % i), Vector3(3192.0 + 8.0 * float(i), 0.1, 874.0)).add_to_group(&"drone_targets")
	assert_true(link.launch_drone(true), "borrowed")
	var d: Drone = link.drone
	d.battery_low.connect(_note.bind("low"))
	d.set_heading(PI)
	d.go_to(Vector3(3200.0, 22.0, 896.0))
	assert_true(await _until(func() -> bool:
		d.set_heading(PI)
		return d.get_seen(&"drone_targets").size() == 3, 20.0), "all three: %d" % d.get_seen(&"drone_targets").size())


## 5.6 The airfield: a plane without lights, a lorry, the pilot in his cockpit before it moves.
func test_mission_5_6_dark_plane() -> void:
	var a: Vector3 = Vector3(CityPlan.RUNWAY_X, 0.0, CityPlan.RUNWAY_Z0 + 40.0)
	_ground(Vector3(CityPlan.RUNWAY_X, 0.0, 2100.0), Vector2(120.0, 960.0))
	var plane: LightPlane = link.spawn_plane(PlaneBuilder.DARK, a)
	plane.stopped.connect(_note.bind("stopped"))
	plane.pilot_reached.connect(func(_who: Node) -> void: _note("pilot"))
	plane.land(a, Vector3(CityPlan.RUNWAY_X, 0.0, CityPlan.RUNWAY_Z1))
	assert_true(await _until(func() -> bool: return events.has("stopped"), 80.0))
	plane.door.interaction_completed.emit(player) # E at the door
	assert_eq(events, ["stopped", "pilot"] as Array[String])
	var out: Vector3 = plane.take_pilot_out()
	assert_true(out.distance_to(plane.get_door_point()) < 2.0, "the stage spawns him here")


## 5.9 The bunker: the helicopter goes where the player sends it, the light stays on what he marks.
func test_mission_5_9_helicopter_support() -> void:
	var quarry: Vector3 = Vector3(3300.0, 0.0, 500.0)
	_ground(quarry, Vector2(300.0, 300.0))
	var guard: Suspect = _suspect(&"m59_guard", quarry + Vector3(10.0, 0.1, 0.0))
	assert_true(link.call_helicopter(quarry, guard, true, 0.2))
	assert_true(await _until(func() -> bool: return link.called_heli != null, 2.0))
	var h: Helicopter = link.called_heli
	assert_true(await _until(func() -> bool: return Vector2(h.global_position.x - quarry.x, h.global_position.z - quarry.z).length() < 45.0, 40.0), "over the base")
	var pilot: HelicopterPilot = HelicopterPilot.attach(h)
	pilot.orbit(quarry, 40.0, 34.0)
	assert_true(link.call_helicopter(quarry + Vector3(60.0, 0.0, 0.0)), "a second call sends it on")
	link.send_helicopter_home()


## 5.10 The Commander: his plane starts, a row of patrol cars stands on the runway.
func test_mission_5_10_runway_block() -> void:
	var a: Vector3 = Vector3(CityPlan.RUNWAY_X, 0.0, CityPlan.RUNWAY_Z1 - 60.0)
	_ground(Vector3(CityPlan.RUNWAY_X, 0.0, 2100.0), Vector2(120.0, 960.0))
	var plane: LightPlane = link.spawn_plane(PlaneBuilder.LIGHT, a, PI)
	plane.way_blocked.connect(func(_by: Node3D) -> void: _note("blocked"))
	plane.pilot_gave_up.connect(_note.bind("graves_gets_out"))
	for i: int in 5:
		var car: StaticBody3D = StaticBody3D.new() # patrol cars in the game: anything on the vehicles layer
		car.collision_layer = Constants.PHYSICS_LAYER_VEHICLES
		BoatHull.add_box(car, Vector3(0.0, 0.8, 0.0), Vector3(4.6, 1.6, 2.0))
		car.position = a + Vector3(-11.0 + 5.4 * float(i), 0.0, -190.0)
		world.add_child(car)
	plane.take_off(Vector3(CityPlan.RUNWAY_X, 0.0, CityPlan.RUNWAY_Z0))
	assert_true(await _until(func() -> bool: return events.has("graves_gets_out"), 60.0), "%s" % [events])


# ------------------------------------------------------------------------------------------------- side missions
## Harbour 1 (man overboard), 5 (boat without a crew), 6 (lighthouse relief), 7 (tour boat in tow).
func test_harbor_side_missions() -> void:
	# Harbour 1: event "collected" with his id when he sits in the boat.
	var man: Swimmer = link.spawn_swimmer(SEA + Vector3(5.0, 0.0, 0.0), &"n1_sailor")
	var ours: Boat = link.spawn_boat(BoatCatalog.POLICE, SEA, 0.0, &"n1_boat")
	man.rescued.connect(func(_s: Swimmer, _b: Boat) -> void: _note("rescued"))
	await _wait(0.5)
	LifeRing.throw_from(ours, man.global_position)
	assert_true(await _until(func() -> bool: return events.has("rescued"), 25.0), "the ring, the ladder, a seat")
	# Harbour 5: a boat drifts with a dead engine and nobody on board: go beside it, jump over, look around.
	var ghost: Boat = link.spawn_boat(BoatCatalog.FISHING, SEA + Vector3(0.0, 0.0, 60.0), 1.0, &"n5_ghost", false)
	ghost.set_engine(false)
	assert_true(ghost.seated.is_empty(), "nobody")
	# Harbour 7: the tour boat's engine is dead; E at the helm offers the rope, "boat_in_tow" comes, then the marina.
	var tour: Boat = link.spawn_boat(BoatCatalog.TOUR, SEA + Vector3(0.0, 0.0, -60.0), 0.0, &"n7_tour", false)
	tour.damage_engine(9999.0)
	assert_true(BoatActions.needs_tow(tour) and tour.seated.size() >= 6, "men on the benches: %d" % tour.seated.size())
	# Harbour 6: supplies to the lighthouse: a mooring at its foot is all that is needed.
	var foot: Mooring = Mooring.new()
	foot.mooring_id = &"mooring_lighthouse"
	link.root.add_child(foot)
	foot.global_position = SEA + Vector3(40.0, 0.0, 0.0)
	assert_true(link.get_mooring(&"mooring_lighthouse") == foot)


## Old Market 2 (pickpockets on the red line) and call 20 (a lost bag in the train).
func test_red_line_side_mission_and_call_20() -> void:
	var run: MetroRun = link.metro.call_train(MetroPlan.MARKET, 1, 1.0)
	var train: MetroTrain = link.metro.show_run(run)
	link.metro.set_physics_process(false)
	for i: int in 3:
		var thief: Suspect = _suspect(StringName("m2_pickpocket_%d" % i), train.get_inside(i, 1.5))
		assert_true(thief.global_position.distance_to(train.cars[i].global_position) < 5.0, "one in each car")
	# Call 20: the train waits at the station until somebody has looked at the bag.
	link.metro.hold_at(run, MetroPlan.MARKET)
	var bag: Interactable = Interactable.new()
	bag.kind = Interactable.KIND_USE
	bag.prompt_key = "BOAT_PROMPT_PICK_UP"
	train.cars[1].add_child(bag)
	bag.position = Vector3(1.0, MetroCarBuilder.FLOOR_Y + 0.3, 0.0)
	link.metro.release(run)


## Industrial 6 (a wagon gets loose) with its hand brake.
func test_runaway_wagon() -> void:
	var track: RailTrack = link.freight.track
	var from: float = track.closest(Vector3(2330.0, 9.6, 1346.0))
	var wagon: RunawayWagon = RunawayWagon.create(track, from)
	link.root.add_child(wagon)
	wagon.wagon_stopped.connect(func(_s: float) -> void: _note("stopped"))
	wagon.let_go()
	await _wait(5.0)
	assert_true(wagon.get_s() > from + 1.0, "rolls down the bridge ramp")
	wagon.set_brake(1.0) # the player turns the wheel on the platform (E); missions can do it too
	assert_true(await _until(func() -> bool: return events.has("stopped"), 60.0))


## Outskirts 4: a small plane comes down with a dead engine; keep the road free.
func test_emergency_landing() -> void:
	_ground(Vector3(3200.0, 0.0, 2000.0), Vector2(120.0, 1400.0))
	var plane: LightPlane = link.spawn_plane(PlaneBuilder.DUSTER, Vector3(3200.0, 0.0, 1500.0))
	plane.landed_safely.connect(_note.bind("safe"))
	plane.land_in_emergency(Vector3(3200.0, 0.0, 1500.0), Vector3(3200.0, 0.0, 2400.0))
	assert_true(await _until(func() -> bool: return events.has("safe"), 90.0))


# ------------------------------------------------------------------------------------------------- challenges
## A10 five cars by drone, A11 the boat against the clock, A12 fifteen rings and three landings by helicopter.
func test_challenges() -> void:
	# A11: ask for the ship so that the bridge is moving when the player gets there.
	link.ships.call_ship(true)
	assert_true(link.ships.is_waiting(), "the bridge was asked")
	# A12: a landing pad reports "helicopter_landed" with its id; rings are Area3D the mission puts up.
	var pad: LandingPad = LandingPad.create(&"challenge_pad_1")
	link.root.add_child(pad)
	pad.global_position = Vector3(3150.0, 0.0, 2300.0)
	assert_true(LandingPad.nearest(get_tree(), pad.global_position) == pad)
	# A10: five parked cars in the group "drone_targets"; Drone.get_seen() counts, battery_empty ends it.
	assert_true(Drone.SEEN_GROUPS.has(&"drone_targets"))

extends TestCase
## SpecialVehiclesLink in a small stand-in world: getting in and out, E at the helm (ring, mooring, boarding, tow), the
## drone out of the hand, the helicopter by radio, own vehicles, falling into the water, saved state.

class StubStreamer:
	extends Node
	var target: Node3D = null


class StubPrompts:
	extends Node
	var action: StringName = &""
	var key: String = ""
	var said: Array[String] = []

	func show_prompt(new_action: StringName, new_key: String) -> void:
		action = new_action
		key = new_key

	func show_subtitle(new_key: String, _seconds: float = 3.0) -> void:
		said.append(new_key)


class StubSettings:
	extends Resource
	var water_depth_m: float = 0.55


class StubBridge:
	extends Node
	signal state_changed(state: int)
	var schedule_enabled: bool = true
	var hold_open: bool = false
	var is_open: bool = false
	var asked: int = 0

	func request_open() -> bool:
		asked += 1
		return true

	func set_open(open: bool) -> void:
		is_open = open
		state_changed.emit(3 if open else 0)


class StubFrame:
	extends Node
	var bridge: Node = null


class StubWorld:
	extends Node3D
	signal world_ready
	var settings: StubSettings = StubSettings.new()
	var frame: Node = null
	var restored_from_save: bool = true
	var record_world_state: bool = true
	var player: PlayerController = null
	var world_root: Node3D = null
	var hud_root: Node = null
	var streamer: StubStreamer = null
	var prompts: StubPrompts = null
	var life: Node = null
	var car: Node3D = null
	var station: Node3D = null
	var driving: bool = false
	var gameplay_input_enabled: bool = true


var world: StubWorld = null
var link: SpecialVehiclesLink = null
const BASIN: Vector3 = Vector3(-300.0, 0.0, 700.0)


func before_each() -> void:
	SpecialWeather.force_state(SpecialWeather.CLEAR)
	EconomySystem.reset_state()
	RankSystem.reset_state()
	GameState.flags.erase(SpecialVehiclesLink.FLAG)
	world = StubWorld.new()
	world.world_root = Node3D.new()
	world.hud_root = Node.new()
	world.streamer = StubStreamer.new()
	world.prompts = StubPrompts.new()
	for n: Node in [world.world_root, world.hud_root, world.streamer, world.prompts]:
		world.add_child(n)
	var p: PlayerController = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	p.capture_mouse = false
	p.make_camera_current = false
	p.input_enabled = true
	world.player = p
	world.add_child(p)
	add_child(world)
	p.global_position = BASIN + Vector3(0.0, 1.0, 0.0)
	p.set_physics_process(false)
	link = SpecialVehiclesLink.new()
	world.add_child(link)
	link.bind_world(world)


func after_each() -> void:
	SpecialWeather.force_state(&"")
	for a: StringName in [&"throttle", &"exit_vehicle", &"air_up", &"air_exit"]:
		Input.action_release(a)
	if is_instance_valid(world):
		world.queue_free()
	EconomySystem.reset_state()
	RankSystem.reset_state()


func _wait(seconds: float) -> void:
	for i: int in int(seconds * float(Engine.physics_ticks_per_second)):
		await get_tree().physics_frame


func test_takes_the_helm_and_leaves_it() -> void:
	var b: Boat = link.spawn_boat(BoatCatalog.POLICE, BASIN, 0.0, &"b1")
	assert_true(b.get_node(^"Enter") is Interactable)
	assert_true(link.enter(b), "gets in")
	assert_eq(world.streamer.target, b)
	Input.action_press(&"throttle")
	await _wait(4.0)
	Input.action_release(&"throttle")
	assert_true(b.get_speed_kmh() > 20.0, "drives with W: %.0f" % b.get_speed_kmh())
	assert_true(world.player.global_position.distance_to(b.to_global(b.spec.helm)) < 0.2, "he stands at the wheel")
	assert_true(link.hud.visible, "speed and compass are shown")
	b.linear_velocity = Vector3.ZERO
	await _wait(0.8)
	assert_eq(link.perform(BoatActions.find(b)), BoatActions.DECK, "E in the open: onto the deck")
	assert_true(link.vehicle == null and world.streamer.target == world.player)
	world.player.set_physics_process(true)
	await _wait(1.0)
	assert_true(b.ride.is_riding(world.player), "he walks on deck")
	assert_eq((b.get_node(^"Enter") as Interactable).prompt_key, "BOAT_PROMPT_HELM")
	await _wait(0.1)
	assert_true(link.enter(b), "and takes the wheel again")


func test_moors_and_steps_ashore() -> void:
	var m: Mooring = link.get_mooring(&"mooring_harbor_1")
	assert_not_null(m)
	var b: Boat = link.spawn_boat(BoatCatalog.POLICE, m.global_position + Vector3(-2.9, 0.0, 0.0), 0.0, &"b2")
	link.enter(b)
	await _wait(0.7)
	assert_eq(world.prompts.key, "BOAT_PROMPT_MOOR")
	assert_eq(link.perform(BoatActions.find(b)), BoatActions.MOOR)
	await _wait(0.2)
	assert_eq(link.perform(BoatActions.find(b)), BoatActions.ASHORE)
	assert_true(world.player.global_position.distance_to(m.get_shore_point()) < 0.6, "on the quay")


func test_jumps_to_the_boat_alongside() -> void:
	var a: Boat = link.spawn_boat(BoatCatalog.POLICE, BASIN, 0.0, &"b3")
	var other: Boat = link.spawn_boat(BoatCatalog.SMUGGLER, BASIN + Vector3(3.6, 0.0, 0.0), 0.0, &"runner", false)
	link.enter(a)
	await _wait(0.7)
	var action: Dictionary = BoatActions.find(a)
	assert_eq(action["id"], BoatActions.BOARD, "%s" % str(action))
	link.perform(action)
	await _wait(1.2)
	assert_true(link.vehicle == null)
	assert_true(other.to_local(world.player.global_position).length() < other.spec.length_m * 0.5, "on the other deck: %s" % other.to_local(world.player.global_position))
	assert_true(other.ride.is_riding(world.player))


func test_rescues_a_man_from_the_water() -> void:
	var b: Boat = link.spawn_boat(BoatCatalog.POLICE, BASIN, 0.0, &"b4")
	var log: Array[StringName] = []
	var s: Swimmer = link.spawn_swimmer(BASIN + Vector3(8.0, 0.0, 1.0), &"sailor_1")
	s.rescued.connect(func(_s: Swimmer, _b: Boat) -> void: log.append(&"rescued"))
	link.enter(b)
	await _wait(0.7)
	assert_eq(world.prompts.key, "BOAT_PROMPT_RING")
	assert_eq(link.perform(BoatActions.find(b)), BoatActions.RING)
	for i: int in 60 * 16:
		await get_tree().physics_frame
		if not log.is_empty():
			break
	assert_eq(log, [&"rescued"] as Array[StringName], "pulled on board")


func test_drone_out_of_the_hand() -> void:
	assert_false(link.launch_drone(), "he has none yet")
	world.player.global_position = Vector3(1500.0, 0.0, 2000.0)
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = Constants.PHYSICS_LAYER_WORLD
	BoatHull.add_box(ground, Vector3(1500.0, -0.5, 2000.0), Vector3(400.0, 1.0, 400.0))
	world.add_child(ground)
	assert_true(link.launch_drone(true), "a borrowed one (mission 5.4)")
	assert_false(world.player.input_enabled, "he looks at the tablet")
	Input.action_press(&"air_up")
	await _wait(2.0)
	Input.action_release(&"air_up")
	var d: Drone = link.drone
	assert_true(d.global_position.y > 6.0)
	assert_true(link.hud.visible and link.hud.panel.drone == d)
	Input.action_press(&"air_exit")
	await _wait(0.1)
	Input.action_release(&"air_exit")
	assert_eq(d.mode, Drone.Mode.RETURN, "E calls it back")
	for i: int in 60 * 15:
		await get_tree().physics_frame
		if link.drone == null:
			break
	assert_true(link.drone == null and world.player.input_enabled, "back in his hand")
	assert_true(link.drone_battery < 0.99, "the battery is not full")
	await _wait(6.0)
	assert_true(link.drone_battery > 0.99, "it charges")


func test_storm_keeps_everything_down() -> void:
	SpecialWeather.force_state(SpecialWeather.STORM)
	assert_false(link.launch_drone(true))
	assert_false(link.call_helicopter(Vector3(1500.0, 0.0, 1800.0), null, true, 0.0))
	assert_eq(world.prompts.said, ["AIR_SAY_STORM", "AIR_SAY_STORM"] as Array[String])


func test_helicopter_by_radio_blocks_the_foxs() -> void:
	var roof: Vector3 = Vector3(1500.0, 0.0, 600.0)
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = Constants.PHYSICS_LAYER_WORLD
	BoatHull.add_box(ground, roof + Vector3(0.0, -0.5, 0.0), Vector3(900.0, 1.0, 900.0))
	world.add_child(ground)
	var fox: Helicopter = link.spawn_helicopter(Helicopter.KIND_PRIVATE, roof, 0.0, &"fox_helicopter")
	assert_true(fox.get_node_or_null(^"Enter") == null, "nobody steals it")
	var pilot: HelicopterPilot = HelicopterPilot.attach(fox)
	var gave_up: Array[bool] = []
	pilot.gave_up.connect(func() -> void: gave_up.append(true))
	pilot.start_and_take_off(40.0)
	assert_true(link.call_helicopter(roof, fox, true, 1.0))
	for i: int in 60 * 60:
		await get_tree().physics_frame
		if not gave_up.is_empty():
			break
	assert_eq(gave_up.size(), 1, "the Fox's pilot gives up")
	assert_true(link.called_heli != null and link.called_heli.siren_like_strobes(), "blue and red strobes")
	link.send_helicopter_home()
	assert_true(link.called_heli == null)


func test_own_boat_and_helicopter_and_state() -> void:
	assert_true(link.get_vehicle_by_id(SpecialVehiclesLink.OWN_BOAT) == null)
	EconomySystem.owned_items[&"police_boat"] = 1
	EconomySystem.owned_items[&"helicopter"] = 1
	link.update_owned()
	var b: Boat = link.get_vehicle_by_id(SpecialVehiclesLink.OWN_BOAT) as Boat
	var h: Helicopter = link.get_vehicle_by_id(SpecialVehiclesLink.OWN_HELI) as Helicopter
	assert_not_null(b)
	assert_not_null(h)
	assert_true(b.mooring != null, "tied up at the marina")
	b.unmoor()
	b.place(Transform3D(Basis(Vector3.UP, 1.0), BASIN + Vector3(40.0, 0.0, 0.0)))
	h.global_position = Vector3(1500.0, 3.0, 1700.0)
	link.drone_battery = 0.5
	var state: Dictionary = link.capture_state()
	assert_true(JSON.stringify(state).length() > 50, "fits into JSON")
	var back: Dictionary = JSON.parse_string(JSON.stringify(state)) as Dictionary
	b.place(Transform3D(Basis.IDENTITY, link.get_mooring(&"mooring_police").global_position + Vector3(-3.0, 0.0, 0.0)))
	b.moor(link.get_mooring(&"mooring_police"))
	h.global_position = Vector3.ZERO
	link.drone_battery = 1.0
	link.apply_state(back)
	assert_true(b.global_position.distance_to(BASIN + Vector3(40.0, b.global_position.y, 0.0)) < 1.0, "the boat is where it was left: %s" % b.global_position)
	assert_true(h.global_position.distance_to(Vector3(1500.0, 3.0, 1700.0)) < 0.5)
	assert_near(link.drone_battery, 0.5, 0.001)


## Saved in the air: the game goes on in the air; saved in the metro: on the platform.
func test_goes_on_where_it_was_saved() -> void:
	var h: Helicopter = link.spawn_helicopter(Helicopter.KIND_POLICE, Vector3(1500.0, 40.0, 1900.0), 0.4, SpecialVehiclesLink.OWN_HELI)
	assert_true(link.enter(h))
	h.set_flying(Vector3(1500.0, 40.0, 1900.0), 0.4)
	await _wait(0.2)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(link.capture_state()))
	assert_eq(saved.get("aboard"), String(SpecialVehiclesLink.OWN_HELI))
	link.leave(BASIN + Vector3(0.0, 1.0, 0.0))
	await _wait(0.8)
	h.apply_state({"x": 0.0, "y": 0.0, "z": 0.0})
	link.apply_state(saved)
	link._put_aboard(saved)
	assert_true(link.vehicle == h and not h.on_ground, "flies on")
	assert_near(h.global_position.y, 40.0, 1.0)
	link.leave(BASIN + Vector3(0.0, 1.0, 0.0))
	world.player.global_position = Vector3(CityPlan.METRO_X, -10.9, 1000.0)
	saved = link.capture_state()
	assert_true(saved.has("place") and not saved.has("aboard"))
	link._put_aboard(saved)
	assert_true(world.player.global_position.distance_to(MetroPlan.get_platform(MetroPlan.CENTRAL_SQUARE, 1).origin) < 4.0, "on the platform")


## The world doesn't fish the officer out of a boat, a helicopter or the metro under the river.
func test_world_leaves_him_alone_on_deck_and_below() -> void:
	await _wait(0.1)
	assert_near(world.settings.water_depth_m, 0.55, 0.001, "on the quay the world watches")
	var b: Boat = link.spawn_boat(BoatCatalog.POLICE, BASIN, 0.0, &"b1")
	link.enter(b)
	await _wait(0.1)
	assert_true(world.settings.water_depth_m > 100.0, "at the helm")
	link.leave(Vector3(300.0, 1.0, 1900.0))
	world.player.global_position = Vector3(300.0, 1.0, 1900.0)
	link._dry_boat = null
	await _wait(0.1)
	assert_near(world.settings.water_depth_m, 0.55, 0.001)
	world.player.global_position = Vector3(CityPlan.METRO_X, -10.9, 1440.0)
	await _wait(0.1)
	assert_true(world.settings.water_depth_m > 100.0, "in the tube under the river")
	assert_false(MetroPlan.in_tube(Vector3(CityPlan.METRO_X, -3.0, 1440.0)), "in the river above it")


## The ship waits for the city's bridge, and the bridge for the ship.
func test_ship_and_bridge() -> void:
	var frame: StubFrame = StubFrame.new()
	var bridge: StubBridge = StubBridge.new()
	frame.add_child(bridge)
	frame.bridge = bridge
	world.frame = frame
	world.add_child(frame)
	link.ships.call_ship(true)
	assert_eq(bridge.asked, 1)
	assert_true(bridge.hold_open and not bridge.schedule_enabled)
	link.ships._wait_s = 0.0
	await _wait(0.2)
	assert_true(link.ships.is_waiting(), "waits as long as it takes")
	bridge.set_open(true)
	await _wait(0.2)
	assert_eq(link.ships.phase, ShipTraffic.Phase.PASSING)
	link.ships.ship.berth(ShipTraffic.QUAY, PI * 0.5)
	await _wait(0.1)
	assert_false(bridge.hold_open, "behind the ship it may come down")


## Three rounds into the engine stop the smugglers' boat; one into the hull doesn't.
func test_shots_stop_a_boat() -> void:
	var b: Boat = link.spawn_boat(BoatCatalog.SMUGGLER, BASIN, 0.0, &"fast")
	b.set_engine(true)
	await _wait(0.1)
	var engine: Vector3 = b.get_engine_point()
	var bow: Vector3 = b.to_global(Vector3(0.0, 0.4, b.spec.length_m * 0.4))
	link.city.on_shot(null, true, bow + Vector3(20.0, 2.0, 0.0), bow, true)
	assert_near(b.engine_health, b.spec.engine_health, 0.01, "a hole in the hull")
	for i: int in 12:
		if b.engine_dead:
			break
		link.city.on_shot(null, true, engine + Vector3(-20.0, 2.0, 0.0), engine, i != 0)
		if i == 0:
			assert_near(b.engine_health, b.spec.engine_health, 0.01, "rubber doesn't")
	assert_true(b.engine_dead, "stopped")


## A boat that sails: E gives the wheel to the partner on board, E again jumps, he stays and holds it; on land he comes back.
func test_partner_holds_the_wheel() -> void:
	var mate: CharacterBody3D = CharacterBody3D.new()
	var model: HumanModel = HumanModel.new()
	model.name = "Model"
	mate.add_child(model)
	mate.add_to_group(&"partners")
	world.add_child(mate)
	mate.global_position = BASIN + Vector3(2.0, 1.0, 0.0)
	var b: Boat = link.spawn_boat(BoatCatalog.POLICE, BASIN, 0.0, &"mine")
	var other: Boat = link.spawn_boat(BoatCatalog.FISHING, BASIN + Vector3(3.6, 0.0, 0.0), 0.0, &"theirs", false)
	BoatDriver.attach(other).travel_to(BASIN + Vector3(3.6, 0.0, 600.0), 14.0)
	for each: Boat in [b, other]:
		each.set_speed_kmh(14.0)
	assert_true(link.enter(b))
	assert_true(link._riders.has(mate), "he sits on board")
	await _wait(0.2)
	assert_eq(link.perform({"id": BoatActions.BOARD, "target": other}), &"hold")
	await _wait(2.5)
	assert_true(b.autopilot and link._helmsman.is_alongside(), "hull to hull")
	assert_true(b.to_local(mate.global_position).distance_to(b.spec.helm) < 0.2, "he stands at the wheel")
	Input.action_press(&"throttle")
	await _wait(0.1)
	Input.action_release(&"throttle")
	assert_false(b.autopilot, "the officer's hand on the wheel ends it")
	assert_true(link.hand_over_wheel(other))
	await _wait(1.5)
	link.jump_to(other)
	await _wait(2.5)
	assert_true(link.vehicle == null and link._helmsman != null and link._helmsman.is_alongside(), "Meir still holds it there")
	assert_true(b.to_local(mate.global_position).distance_to(b.spec.helm) < 0.2)
	link.recall_crew()
	assert_true(mate.process_mode == Node.PROCESS_MODE_INHERIT and mate.global_position.distance_to(world.player.global_position) < 3.0)


## The mission stage's calls: build, route, flee, stop.
func test_stage_drives_a_cast_boat() -> void:
	var events: Array[String] = []
	var report: Callable = func(event: StringName, subject: StringName) -> void: events.append("%s:%s" % [event, subject])
	assert_true(SpecialStage.has_model(BoatCatalog.SMUGGLER) and SpecialStage.has_model(&"dark_plane"))
	assert_true(SpecialStage.build(&"sedan", &"x", Transform3D.IDENTITY) == null, "cars aren't ours")
	var node: Node3D = SpecialStage.build(BoatCatalog.SMUGGLER, &"cast_boat", Transform3D(Basis(Vector3.UP, PI), BASIN), {"crew": 1})
	world.world_root.add_child(node)
	var b: Boat = node as Boat
	await _wait(0.3)
	assert_true(link.get_vehicle_by_id(&"cast_boat") == b)
	assert_true(b.global_basis.z.dot(Vector3(0.0, 0.0, 1.0)) > 0.95, "bow where the place looks: %s" % b.global_basis.z)
	var ahead: Array[Vector3] = [BASIN + Vector3(0.0, 0.0, 14.0), BASIN + Vector3(0.0, 0.0, 30.0)]
	SpecialStage.drive_route(b, ahead, 30.0, false, report)
	for i: int in 60 * 12:
		await get_tree().physics_frame
		if not events.is_empty():
			break
	assert_eq(events, ["drive_done:cast_boat"] as Array[String])
	var far: Array[Vector3] = [BASIN + Vector3(0.0, 0.0, 260.0)]
	SpecialStage.flee(b, world.player, far, report)
	await _wait(2.0)
	assert_true(b.get_speed_kmh() > 10.0, "runs")
	b.damage_engine(1000.0)
	await _wait(0.4)
	assert_true(events.has("car_broke_down:cast_boat"), "stopped: %s" % [events])
	assert_true(SpecialStage.get_give_up_point(b).distance_to(b.global_position) < b.spec.length_m * 0.5)


func test_falls_into_the_water_and_is_back() -> void:
	link._dry_at = Vector3(160.0, 0.1, 1000.0)
	world.player.set_physics_process(false)
	world.player.global_position = BASIN + Vector3(0.0, -3.4, 0.0)
	await _wait(1.2)
	assert_true(world.player.global_position.distance_to(Vector3(160.0, 0.2, 1000.0)) < 0.5, "back on the quay")
	assert_eq(world.prompts.said, ["BOAT_SAY_WET"] as Array[String])


func test_input_rows_are_known() -> void:
	for row: Dictionary in SpecialInput.get_rows():
		assert_true(InputMap.has_action(row["action"]), "%s is in the input map" % row["action"])
	for key: String in BoatActions.PROMPTS.values():
		assert_true(tr(key) != key, "%s has a text" % key)


func test_sounds_exist_and_are_not_silent() -> void:
	var dir: DirAccess = DirAccess.open("res://audio/special")
	assert_not_null(dir)
	var count: int = 0
	for file: String in dir.get_files():
		if not file.ends_with(".wav.import"):
			continue
		count += 1
		var wav: AudioStreamWAV = load("res://audio/special/" + file.trim_suffix(".import")) as AudioStreamWAV
		assert_not_null(wav, file)
		assert_true(wav.get_length() > 0.1 and wav.data.size() > 1000, "%s has sound" % file)
	assert_true(count >= 24)

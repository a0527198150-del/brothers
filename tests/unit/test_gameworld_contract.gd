extends TestCase
## The game world contract (docs/AGENT_BRIEF.md): group, typed API, locations (layout + station rooms, kept
## registered with MissionManager while chunks stream), spawn_suspect / spawn_partner, world_ready, and the
## extension list (a tiny test extension under tests/fixtures gets bind_world; a missing scene is skipped).

const GAME_WORLD_SCENE: String = "res://world/game/game_world.tscn"
const TEST_EXTENSION: String = "res://tests/fixtures/gameworld_test_extension.tscn"
const MISSING_EXTENSION: String = "res://tests/fixtures/no_such_extension.tscn"
const AI_LINK: String = "res://actors/officers/ai_world_link.tscn"
## The four cameras of the monitor corner (0.4); their chunks register the real poses with CameraSystem.
const CORNER_CAMERAS: Array[StringName] = [&"south_station_entrance", &"south_grocery_corner", &"south_basketball_court",
		&"south_street_9"]

var _world: GameWorld


func after_each() -> void:
	if _world != null:
		remove_child(_world)
		_world.queue_free()
		_world = null
	MissionManager.reset()
	RadioSystem.reset()
	GameState.flags.erase(GameWorld.WORLD_STATE_FLAG)


func _spawn(ext: GameWorldExtensions = null) -> GameWorld:
	MissionManager.reset()
	_world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	_world.show_briefing = false
	_world.enable_autosave = false
	_world.capture_mouse = false
	_world.with_life = false
	_world.restore_saved_state = false
	_world.record_world_state = false
	if ext != null:
		_world.extensions = ext
	add_child(_world)
	return _world


func test_group_and_api() -> void:
	var world: GameWorld = _spawn()
	await get_tree().process_frame
	assert_true(world.is_in_group(&"game_world"), "in group game_world")
	assert_eq(get_tree().get_first_node_in_group(&"game_world"), world, "found through the group")
	assert_true(world.player is Node3D, "player is a Node3D")
	assert_not_null(world.layout, "layout")
	assert_eq(world.layout.district_id, &"south_quarter", "South Quarter layout")
	assert_true(world.world_root is Node3D and world.world_root.get_parent() == world, "world_root")
	assert_true(world.hud_root != null and world.hud_root.get_parent() == world, "hud_root")
	assert_true(world.get_player_position().distance_to(world.player.global_position) < 0.01, "player position on foot")
	assert_eq(world.get_player_vehicle(), null, "no vehicle on foot")
	assert_true(world.is_ready, "ready after _ready")


func test_world_ready_is_emitted() -> void:
	var seen: Array[bool] = [false]
	MissionManager.reset()
	_world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	_world.show_briefing = false
	_world.enable_autosave = false
	_world.capture_mouse = false
	_world.with_life = false
	_world.restore_saved_state = false
	_world.record_world_state = false
	_world.world_ready.connect(func() -> void: seen[0] = true)
	add_child(_world)
	await get_tree().process_frame
	assert_true(seen[0], "world_ready emitted after building")


func test_locations_layout_and_station_rooms() -> void:
	var world: GameWorld = _spawn()
	await get_tree().physics_frame
	for loc: Dictionary in world.layout.locations:
		var id: StringName = loc["id"]
		assert_true(world.has_location(id), "knows %s" % id)
		assert_true(MissionManager.has_location(id), "registered %s" % id)
	var grocery: Transform3D = world.get_location(&"loc_grocery")
	assert_eq(grocery.origin, world.layout.get_location(&"loc_grocery")["position"], "district location from the layout")
	var staff: Vector3 = world.get_location(&"loc_station_staff_room").origin
	assert_true(staff.distance_to(world.station.get_room_point(StationBuilding.ROOM_STAFF)) < 0.01, "staff room = station room")
	var garage: Vector3 = MissionManager.get_location_position(&"loc_station_garage")
	assert_true(garage.distance_to(world.station.get_room_point(StationBuilding.ROOM_GARAGE)) < 0.01, "garage = station garage room")
	var foot: Rect2 = world.station.get_footprint_world()
	for id2: StringName in [&"loc_station_staff_room", &"loc_station_cells", &"loc_station_basement", &"loc_monitor_corner"]:
		var p: Vector3 = world.get_location(id2).origin
		assert_true(foot.has_point(Vector2(p.x, p.z)), "%s inside the station" % id2)
	assert_true(world.has_location(&"loc_station_room_armory"), "every station room has an id")
	assert_eq(world.get_location(&"no_such_place"), Transform3D.IDENTITY, "unknown id")


func test_locations_survive_chunk_streaming() -> void:
	var world: GameWorld = _spawn()
	await get_tree().physics_frame
	var garage_room: Vector3 = world.station.get_room_point(StationBuilding.ROOM_GARAGE)
	# Every place of every district is known from the start, also where no chunk is loaded.
	for lay: DistrictLayout in world.city.layouts:
		for loc: Dictionary in lay.locations:
			assert_true(MissionManager.has_location(loc["id"]), "%s of %s registered" % [loc["id"], lay.district_id])
	# The station's chunk goes away and comes back: the station places stay at the real rooms.
	var station_chunk: Vector2i = world.layout.chunk_of(world.station.global_position)
	world.player.global_position = Vector3(400.0, 1.0, 400.0)
	world.streamer.load_around_now(world.player.global_position)
	world.streamer.update_now()
	assert_false(world.streamer.get_loaded_coords().has(station_chunk), "the station's chunk is unloaded")
	assert_true(MissionManager.get_location_position(&"loc_station_garage").distance_to(garage_room) < 0.01, "garage known while far")
	world.streamer.load_around_now(world.station.global_position)
	assert_true(world.streamer.get_loaded_coords().has(station_chunk), "loaded again")
	assert_true(MissionManager.get_location_position(&"loc_station_garage").distance_to(garage_room) < 0.01, "garage = station room")
	assert_true(MissionManager.has_location(&"loc_station_staff_room"), "staff room still registered")


func test_spawn_suspect() -> void:
	var world: GameWorld = _spawn()
	await get_tree().physics_frame
	var at: Vector3 = world.get_location(&"loc_court").origin
	var suspect: Node3D = world.spawn_suspect({"position": at, "yaw": 1.0, "id": &"test_target", "archetype": &"thief",
			"name": "CourtSuspect"})
	assert_not_null(suspect, "spawned")
	assert_true(suspect is Suspect, "the AI suspect (ActorFactory)")
	assert_eq(suspect.get_parent(), world.world_root, "under world_root")
	assert_true(Vector2(suspect.global_position.x - at.x, suspect.global_position.z - at.z).length() < 0.01, "at the position")
	assert_eq((suspect as Suspect).suspect_id, &"test_target", "id from the config (reports to MissionManager)")
	assert_eq(StringName(str((suspect as Suspect).config["archetype"])), &"thief", "config applied")
	assert_eq(String(suspect.name), "CourtSuspect", "name")
	assert_true(world.player.is_in_group(&"player"), "the factory linked the world's player for the AI")
	var near: Node3D = world.spawn_suspect({})
	var d: Vector3 = near.global_position - (world.get_player_position() + world.settings.suspect_default_offset)
	assert_true(Vector2(d.x, d.z).length() < 0.01, "no position: in front of the player")
	# Keys of the older test suspect: the run stays round his spot, no run on approach.
	var calm: Suspect = world.spawn_suspect({"position": at, "flee_area_radius": 30.0, "may_flee_on_approach": false}) as Suspect
	assert_true((calm.config["flee_area_center"] as Vector3).distance_to(at) < 0.01, "flee area round his spot")
	assert_near(calm.arrestable.tuning.flee_on_approach_chance, 0.0, 0.0001, "no run on approach")
	assert_true(ArrestTuning.get_default().flee_on_approach_chance > 0.0, "the shared tuning is not changed")


func test_spawn_partner() -> void:
	var world: GameWorld = _spawn()
	await get_tree().physics_frame
	assert_eq(world.spawn_partner(&"rafi"), world.director.rafi, "Rafi is the station's Rafi")
	var officer: Node3D = world.spawn_partner(&"officer_dan")
	assert_not_null(officer, "new partner")
	assert_true(officer is Partner, "an AI partner (ActorFactory)")
	assert_eq((officer as Partner).order, Partner.ORDER_FOLLOW, "follows the officer")
	assert_eq(world.spawn_partner(&"officer_dan"), officer, "same node for the same id")
	assert_true(officer.global_position.distance_to(world.player.global_position) < 5.0, "next to the officer")
	# He gets into the car with the officer and out again.
	world.player.global_position = world.car.global_position + Vector3(3.0, 0.3, 0.0)
	officer.global_position = world.player.global_position + Vector3(1.0, 0.0, 0.0)
	assert_true(world.enter_car(), "in the car")
	var p: Partner = officer as Partner
	assert_true(p.vehicle == world.car or p.order == Partner.ORDER_BOARD, "the partner boards too")
	world._cooldown_s = 0.0
	assert_true(world.exit_car(), "out of the car")
	assert_true(p.vehicle == null and p.order == Partner.ORDER_FOLLOW, "the partner gets out and follows")


func test_extension_bound() -> void:
	var ext: GameWorldExtensions = GameWorldExtensions.new()
	ext.scenes = [MISSING_EXTENSION, TEST_EXTENSION]
	var world: GameWorld = _spawn(ext)
	assert_eq(world.extension_nodes.size(), 1, "the missing scene is skipped, the test one loaded")
	var node: Node = world.extension_nodes[0]
	assert_eq(node.get_parent(), world, "extension is a child of the world")
	assert_eq(node.get(&"bound_world"), world, "bind_world called with the world")
	assert_eq(int(node.get(&"bind_count")), 1, "bound once")
	assert_eq(node.get(&"player_seen"), world.player, "the player exists when bind_world runs")
	assert_not_null(world.world_root.get_node_or_null(^"TestExtensionMarker"), "extension added to world_root")
	await get_tree().process_frame
	assert_true(bool(node.get(&"ready_seen")), "world_ready reaches a listener connected in bind_world")


func test_default_extension_list_scenes_exist() -> void:
	var list: GameWorldExtensions = load(GameWorld.EXTENSIONS_PATH) as GameWorldExtensions
	assert_not_null(list, "data/world/game_world_extensions.tres")
	if list == null:
		return
	# Every listed scene must exist and have bind_world(world); the AI's world link is listed.
	assert_true(list.scenes.has(AI_LINK), "the AI world link is listed")
	for path: String in list.scenes:
		assert_true(ResourceLoader.exists(path), "%s exists" % path)
		var scene: PackedScene = load(path) as PackedScene
		assert_not_null(scene, "%s is a scene" % path)
		if scene != null:
			var node: Node = scene.instantiate()
			assert_true(node.has_method(&"bind_world"), "%s has bind_world" % path)
			node.free()


func test_spawn_suspect_dispatch_keys() -> void:
	var world: GameWorld = _spawn()
	await get_tree().physics_frame
	var at: Vector3 = world.get_location(&"loc_court").origin
	var petty: Suspect = world.spawn_suspect({"position": at, "suspect_type": &"petty"}) as Suspect
	assert_eq(StringName(str(petty.config["archetype"])), &"thief", "petty = thief")
	var soldier: Suspect = world.spawn_suspect({"position": at, "suspect_type": &"armed_soldier", "armed": true}) as Suspect
	assert_eq(StringName(str(soldier.config["archetype"])), &"boss_guard", "armed_soldier = boss guard")
	assert_true(bool(soldier.config["armed"]), "armed honoured")
	var unarmed: Suspect = world.spawn_suspect({"position": at, "suspect_type": &"armed_soldier", "armed": false}) as Suspect
	assert_false(bool(unarmed.config["armed"]), "armed = false wins over the archetype")
	var given: Suspect = world.spawn_suspect({"position": at, "suspect_type": &"petty", "archetype": &"smuggler"}) as Suspect
	assert_eq(StringName(str(given.config["archetype"])), &"smuggler", "an explicit archetype wins")
	assert_eq(world.settings.archetype_for_suspect_type(&"no_such_type"), &"", "unknown type: SuspectConfig default")
	var kid: Node3D = world.spawn_suspect({"position": at, "is_child": true, "name": "GraffitiKid"})
	assert_true(kid is KidBrain, "is_child = a gang kid")
	assert_eq(kid.get_parent(), world.world_root, "kid under world_root")
	assert_true((kid as KidBrain).arrestable.is_child, "never tackled or cuffed")
	assert_true(kid.is_in_group(&"kids"), "in group kids (no shot in his line)")
	assert_eq(String(kid.name), "GraffitiKid", "kid name")
	assert_true(Vector2(kid.global_position.x - at.x, kid.global_position.z - at.z).length() < 0.01, "kid at the position")


func test_ai_link_boards_partners_once() -> void:
	var world: GameWorld = _spawn()
	await get_tree().physics_frame
	assert_true(world.partners_boarded_by_extension, "the AI link boards the partners")
	assert_true(world.player.is_in_group(&"player"), "player in group player")
	assert_true(world.car.is_in_group(&"police_vehicle"), "car in group police_vehicle")
	var officer: Partner = world.spawn_partner(&"officer_gil") as Partner
	var boards: Array[int] = [0]
	officer.boarded.connect(func(_p: Partner, _c: Node3D) -> void: boards[0] += 1)
	var orders: Array[int] = [0]
	officer.order_changed.connect(func(_p: Partner, o: StringName) -> void:
		if o == Partner.ORDER_BOARD:
			orders[0] += 1)
	# Far from the car: he gets in at once, exactly once.
	world.player.global_position = world.car.global_position + Vector3(3.0, 0.3, 0.0)
	officer.global_position = world.car.global_position + Vector3(40.0, 0.3, 0.0)
	assert_true(world.enter_car(), "in the car")
	assert_eq(officer.vehicle, world.car, "riding")
	assert_eq(boards[0], 1, "boarded once")
	assert_eq(orders[0], 0, "not told to walk to the car while riding")
	world._cooldown_s = 0.0
	assert_true(world.exit_car(), "out of the car")
	assert_true(officer.vehicle == null and officer.order == Partner.ORDER_FOLLOW, "out and following")


func test_corner_camera_poses_registered() -> void:
	var world: GameWorld = _spawn()
	await get_tree().physics_frame
	await get_tree().process_frame
	for camera_id: StringName in CORNER_CAMERAS:
		assert_true(CameraSystem.has_world_pose(camera_id), "%s has its world pose" % camera_id)
		var pose: Transform3D = CameraSystem.point_transforms[camera_id]
		assert_true(world.layout.bounds.has_point(Vector2(pose.origin.x, pose.origin.z)), "%s inside the quarter" % camera_id)


func test_gameplay_input_hook_for_overlays() -> void:
	var world: GameWorld = _spawn()
	await get_tree().physics_frame
	world.player.global_position = world.car.global_position + Vector3(3.0, 0.3, 0.0)
	assert_true(world.enter_car(), "in the car")
	world._cooldown_s = 0.0
	world.set_gameplay_input_enabled(false)
	assert_false(world.gameplay_input_enabled, "locked")
	assert_true(world.car.is_controlled(), "the car keeps its camera (still controlled)")
	assert_true(world.car._external_input, "drive keys ignored")
	assert_near(world.car._brake_in, 1.0, 0.001, "braking")
	assert_true(world.car._handbrake_in, "handbrake on")
	world.car.exit_requested.emit()
	assert_true(world.driving, "E does not get him out while locked")
	world.set_gameplay_input_enabled(true)
	assert_false(world.car._external_input, "drive keys back")
	world.car.exit_requested.emit()
	assert_false(world.driving, "E gets him out again")

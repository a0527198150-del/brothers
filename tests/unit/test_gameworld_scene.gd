extends TestCase
## The playable world (GameWorld, was the first playable slice): the scene builds (district, station, player,
## car, HUDs, mission props), the new-game defaults, the menus load and open the game world, entering and
## leaving the police car moves control, camera and streaming, money formatting, and the old stage-0 slice
## scene still builds.

const GAME_WORLD_SCENE: String = "res://world/game/game_world.tscn"
const SLICE_SCENE: String = "res://world/slice/slice_main.tscn"
const NEW_GAME_SCENE: String = "res://ui/menus/new_game.tscn"
const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu.tscn"
const NEW_GAME_SCRIPT: String = "res://ui/menus/new_game.gd"
const MAIN_MENU_SCRIPT: String = "res://ui/menus/main_menu.gd"
const SLICE_STRINGS: String = "res://localization/parts/slice.csv"

var _world: GameWorld
var _slice: SliceMain


func before_each() -> void:
	_world = null
	_slice = null


func after_each() -> void:
	if _world != null:
		remove_child(_world)
		_world.queue_free()
		_world = null
	if _slice != null:
		remove_child(_slice)
		_slice.queue_free()
		_slice = null
	Engine.time_scale = 1.0
	MissionManager.reset()
	RadioSystem.reset()
	GameState.flags.erase(GameWorld.WORLD_STATE_FLAG)


func _spawn_world(life: bool = false) -> GameWorld:
	MissionManager.reset()
	_world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	_world.show_briefing = false
	_world.enable_autosave = false
	_world.capture_mouse = false
	_world.with_life = life
	_world.restore_saved_state = false
	_world.record_world_state = false
	add_child(_world)
	return _world


## Hebrew of a key as written in the slice strings file (the expected text, without Hebrew in code).
static func csv_value(key: String) -> String:
	var file: FileAccess = FileAccess.open(SLICE_STRINGS, FileAccess.READ)
	if file == null:
		return ""
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() >= 2 and row[0] == key:
			return row[1]
	return ""


func test_scenes_load() -> void:
	for path: String in [GAME_WORLD_SCENE, SLICE_SCENE, NEW_GAME_SCENE, MAIN_MENU_SCENE]:
		var scene: PackedScene = load(path) as PackedScene
		assert_not_null(scene, path)
		if scene != null:
			assert_true(scene.can_instantiate(), "can instantiate " + path)


func test_menus_open_the_game_world() -> void:
	var new_game: GDScript = load(NEW_GAME_SCRIPT) as GDScript
	var main_menu: GDScript = load(MAIN_MENU_SCRIPT) as GDScript
	assert_eq(new_game.get_script_constant_map().get("GAME_WORLD_SCENE_PATH"), GameWorld.SCENE_PATH, "new game opens the world")
	assert_eq(main_menu.get_script_constant_map().get("GAME_WORLD_SCENE_PATH"), GameWorld.SCENE_PATH, "continue opens the world")
	assert_eq(GameWorld.SCENE_PATH, GAME_WORLD_SCENE)


func test_world_builds_station_player_car_and_mission_props() -> void:
	var world: GameWorld = _spawn_world()
	await get_tree().physics_frame
	assert_eq(world.streamer.get_loaded_coords().size(), 9, "the 3x3 chunks round the station loaded at the start")
	for c: Vector2i in CityPlan.DISTRICT_CHUNKS[CityPlan.SOUTH_QUARTER]:
		assert_true(world.streamer.get_loaded_coords().has(c), "South Quarter chunk %s loaded" % c)
	assert_not_null(world.player, "player")
	assert_not_null(world.car, "car")
	assert_not_null(world.hud, "status HUD")
	assert_not_null(world.radio_hud, "radio HUD")
	assert_not_null(world.tracker, "mission tracker")
	assert_not_null(world.pause_menu, "pause menu")
	assert_not_null(world.people.rafi, "Rafi")
	assert_not_null(world.people.meir, "Meir")
	assert_not_null(world.people.raam, "Raam")
	assert_true(MissionManager.has_location(&"loc_grocery"), "grocery registered")
	assert_true(MissionManager.has_location(&"loc_station_staff_room"), "staff room registered")
	# A new game starts inside the station lobby, facing Rafi.
	var lobby: Vector3 = world.station.get_room_point(StationBuilding.ROOM_LOBBY)
	assert_true(world.player.global_position.distance_to(lobby) < 4.0, "player starts in the station lobby")
	assert_true(world.player.input_enabled, "player has input")
	assert_false(world.car.is_controlled(), "car parked")
	assert_true(world.car.is_in_group(GameWorld.POLICE_VEHICLE_GROUP), "car is a police vehicle (lookouts)")
	var stage: MissionStage = get_tree().get_first_node_in_group(MissionStage.GROUP) as MissionStage
	assert_not_null(stage, "the mission stage is an extension of the world")
	assert_eq(stage.get_actor_ids().size(), 0, "no thief in the street before the dispatcher's call")
	stage.offers.refresh()
	assert_true(MissionManager.offer_positions.has(&"m_0_1"), "Rafi offers 0.1")
	assert_false(world.restored_from_save, "lobby start without a saved world state")


func test_station_on_street_4_and_car_behind_it() -> void:
	var world: GameWorld = _spawn_world()
	await get_tree().physics_frame
	var lot: Rect2 = world.layout.get_lot(&"lot_station")["rect"]
	var foot: Rect2 = world.station.get_footprint_world()
	assert_true(lot.grow(0.1).encloses(foot), "station inside its lot: %s in %s" % [foot, lot])
	var street_4: Dictionary = world.layout.get_street(&"street_4")
	var front_z: float = foot.end.y
	var north_sidewalk: float = float(street_4["coord"]) - float(street_4["half_road"]) - world.layout.sidewalk_width
	assert_near(front_z, north_sidewalk, 0.5, "front on the Street 4 sidewalk")
	var to_street: Vector3 = world.station.global_basis.z
	assert_true(to_street.z > 0.9, "front faces south onto Street 4")
	var car_pos: Vector3 = world.car.global_position
	assert_true(car_pos.z < foot.position.y and car_pos.z > lot.position.y - 24.0, "car behind the station: %s" % car_pos)
	assert_true(car_pos.x > foot.position.x and car_pos.x < foot.end.x, "car behind the garage door")
	# The car's nose is its +Z: to the north (-Z), toward the yard and Street 3.
	assert_true(world.car.global_basis.z.z < -0.9, "car nose to the north (yard, Street 3)")


func test_talking_to_rafi_opens_the_briefing() -> void:
	var world: GameWorld = _spawn_world()
	await get_tree().physics_frame
	assert_false(world.briefing.visible, "no briefing at start in this test")
	world.player.interaction_completed.emit(world.people.get_talk_point(&"rafi"))
	assert_true(world.briefing.visible, "briefing open")
	await get_tree().process_frame  # the card focuses its start button deferred
	assert_false(world.player.input_enabled, "officer waits while the card is open")
	world.briefing.start_requested.emit(&"m_0_1")
	assert_true(MissionManager.has_active_mission(), "0.1 started from the card")
	assert_true(world.player.input_enabled, "officer moves again")


## Map and mini map: a gold star at the man who has the next mission, then the place of the running step.
func test_map_shows_the_next_mission_and_its_objective() -> void:
	var world: GameWorld = _spawn_world()
	await get_tree().physics_frame
	var city_map: CityMap = world.find_children("*", "CityMap", true, false)[0] as CityMap
	var stage: MissionStage = get_tree().get_first_node_in_group(MissionStage.GROUP) as MissionStage
	stage.offers.refresh()
	city_map.refresh_markers()
	var markers: MapMarkers = MapMarkers.shared()
	var star: Dictionary = markers.get_entry(StringName(CityMap.AVAILABLE_PREFIX + "m_0_1"))
	assert_eq(star.get("kind", &""), MapMarkers.KIND_STORY, "star of 0.1")
	assert_true((star.get("position", Vector3.INF) as Vector3).distance_to(world.people.rafi.global_position) < 1.0, "at Rafi")
	assert_true(MissionManager.start_mission(&"m_0_1"), "0.1 starts")
	for i: int in 240:
		await get_tree().process_frame
		if stage.scenes.is_playing():
			stage.scenes.skip_all()
		if MissionManager.get_objective_position() != null:
			break
	city_map.refresh_markers()
	assert_true(markers.has(CityMap.OBJECTIVE_MARKER_ID), "objective on the map")
	assert_false(markers.has(StringName(CityMap.AVAILABLE_PREFIX + "m_0_1")), "no star while it runs")


func test_new_game_defaults_and_apply() -> void:
	var script: GDScript = load(NEW_GAME_SCRIPT) as GDScript
	var first: String = script.call(&"default_first_name") as String
	var family: String = script.call(&"default_family_name") as String
	assert_eq(first, csv_value("SLICE_NEWGAME_DEFAULT_FIRST"), "default first name (Yosef Chaim)")
	assert_eq(family, csv_value("SLICE_NEWGAME_DEFAULT_FAMILY"), "default family name (Sagi)")
	assert_eq(first.length(), 9, "Yosef Chaim: 9 characters")
	assert_eq(family.length(), 4, "Sagi: 4 characters")
	RankSystem.add_xp(&"debug", 1200)
	GameState.flags[GameWorld.WORLD_STATE_FLAG] = {"player": [1.0, 2.0, 3.0]}
	script.call(&"apply_new_game", first, family)
	assert_eq(GameState.player_name, first)
	assert_eq(GameState.player_family_name, family)
	assert_eq(RankSystem.rank, 1, "rank back to 1")
	assert_eq(RankSystem.xp, 0, "xp back to 0")
	assert_true(MissionManager.is_available(&"m_0_1"), "0.1 available")
	assert_false(GameState.flags.has(GameWorld.WORLD_STATE_FLAG), "a new game has no saved world state (lobby start)")


func test_new_game_screen_fields() -> void:
	var screen: Control = (load(NEW_GAME_SCENE) as PackedScene).instantiate() as Control
	add_child(screen)
	await get_tree().process_frame
	var first_edit: LineEdit = screen.get(&"first_name_edit") as LineEdit
	var family_edit: LineEdit = screen.get(&"family_name_edit") as LineEdit
	var first_default: String = csv_value("SLICE_NEWGAME_DEFAULT_FIRST")
	assert_eq(first_edit.text, first_default, "first field default")
	assert_eq(family_edit.text, csv_value("SLICE_NEWGAME_DEFAULT_FAMILY"), "family field default")
	first_edit.text = "  "
	assert_eq(screen.call(&"get_first_name") as String, first_default, "empty field = default")
	first_edit.text = "Moshe"
	assert_eq(screen.call(&"get_first_name") as String, "Moshe", "typed name")
	remove_child(screen)
	screen.queue_free()


func test_enter_and_exit_car() -> void:
	var world: GameWorld = _spawn_world()
	await get_tree().physics_frame
	var entered: Array[Node3D] = []
	var exited: Array[Node3D] = []
	world.player_entered_vehicle.connect(func(v: Node3D) -> void: entered.append(v))
	world.player_exited_vehicle.connect(func(v: Node3D) -> void: exited.append(v))
	world.player.global_position = world.car.global_transform * Vector3(2.2, 0.3, 0.0)
	await get_tree().physics_frame
	assert_eq(world.get_player_vehicle(), null, "on foot: no vehicle")
	world.player.vehicle_enter_requested.emit(world.car)
	assert_true(world.driving, "driving after E")
	assert_true(world.car.is_controlled(), "car controlled")
	assert_false(world.player.visible, "officer hidden")
	assert_false(world.player.input_enabled, "officer input off")
	assert_eq(world.get_player_vehicle(), world.car, "vehicle while driving")
	assert_eq(world.streamer.target, world.car, "chunks stream around the car")
	assert_true(world.get_player_position().distance_to(world.car.global_position) < 0.01, "player position = car")
	assert_eq(entered.size(), 1, "player_entered_vehicle")
	assert_false(world.exit_car(), "same press does not get out at once")
	world.set(&"_cooldown_s", 0.0)
	assert_true(world.exit_car(), "gets out")
	assert_false(world.driving)
	assert_false(world.car.is_controlled(), "car released")
	assert_true(world.player.visible, "officer visible")
	assert_true(world.player.input_enabled, "officer input on")
	assert_true(world.player.camera.current, "officer camera current")
	assert_eq(world.streamer.target, world.player, "chunks stream around the officer again")
	assert_eq(exited.size(), 1, "player_exited_vehicle")
	var side: Vector3 = world.car.global_transform.affine_inverse() * world.player.global_position
	assert_true(side.x > 1.0, "steps out on the driver side")


func test_rafi_rides_along() -> void:
	var world: GameWorld = _spawn_world()
	await get_tree().physics_frame
	var rafi: Partner = world.people.rafi
	rafi.give_order(Partner.ORDER_FOLLOW)
	world.player.global_position = world.car.global_transform * Vector3(2.2, 0.3, 0.0)
	rafi.global_position = world.car.global_transform * Vector3(-2.2, 0.3, 0.0)
	world.enter_car()
	for k: int in 240:
		if rafi.vehicle != null:
			break
		await get_tree().physics_frame
	assert_not_null(rafi.vehicle, "Rafi got in with the officer")
	world.car.global_position += Vector3(0.0, 0.0, -30.0)
	world.set(&"_cooldown_s", 0.0)
	world.exit_car()
	assert_true(rafi.vehicle == null, "Rafi steps out")
	assert_true(rafi.global_position.distance_to(world.car.global_position) < 4.0, "next to the car, not left behind")


func test_money_and_number_format() -> void:
	assert_eq(SliceHud.format_number(0), "0")
	assert_eq(SliceHud.format_number(999), "999")
	assert_eq(SliceHud.format_number(1000), "1,000")
	assert_eq(SliceHud.format_number(1234567), "1,234,567")
	assert_eq(SliceHud.format_money(5000), "$5,000")
	assert_eq(SliceHud.format_money(-200), "-$200")


func test_old_slice_still_builds() -> void:
	MissionManager.reset()
	_slice = (load(SLICE_SCENE) as PackedScene).instantiate() as SliceMain
	_slice.show_briefing = false
	_slice.enable_autosave = false
	_slice.capture_mouse = false
	add_child(_slice)
	await get_tree().physics_frame
	assert_not_null(_slice.street, "stage-0 street")
	assert_not_null(_slice.director.thief, "thief")
	assert_eq(_slice.director.district_layout, null, "the slice runs 0.1 on the stage-0 street")
	var plot: Rect2 = _slice.station.get_footprint_world()
	for child: Node in _slice.street.get_node(^"Buildings").get_children():
		var b: Node3D = child as Node3D
		if b != null and b.name.begins_with("Building"):
			assert_false(plot.has_point(Vector2(b.position.x, b.position.z + 1.0)), "no street building on the plot: %s" % b.name)


func test_map_edges_and_fall_reset() -> void:
	var world: GameWorld = _spawn_world()
	await get_tree().physics_frame
	assert_eq(world.world_root.get_node_or_null(^"WorldEdges"), null, "no invisible walls round the South Quarter")
	await get_tree().physics_frame
	# Street 4 goes on into the Old Market: nothing stops a ray across the quarter's west edge.
	var street_4: Dictionary = world.layout.get_street(&"street_4")
	var z: float = float(street_4["coord"])
	var edge_x: float = world.layout.bounds.position.x
	var hit: Dictionary = _ray(world, Vector3(edge_x + 25.0, 1.0, z), Vector3(edge_x - 25.0, 1.0, z))
	assert_true(hit.is_empty(), "the west edge of the quarter is open: %s" % hit)
	# The real end of the map: a wall of hills behind the outer fields, in the south.
	assert_false(_ray(world, Vector3(1210.0, 4.0, 2940.0), Vector3(1210.0, 4.0, 3080.0)).is_empty(), "the south ridge closes the map")
	assert_false(MapEdge.is_inside(1210.0, 3080.0), "outside behind the ridge")
	assert_true(MapEdge.is_inside(1210.0, 2900.0), "inside in front of it")
	# Fallen on foot: back at the station door.
	world.player.global_position = Vector3(1500.0, world.settings.fall_reset_y - 5.0, 1800.0)
	assert_true(world.check_fall(), "fallen")
	assert_true(world.player.global_position.distance_to(world.get_location(&"loc_station_door").origin) < 1.0, "at the station door")
	assert_false(world.check_fall(), "standing again")
	# Fallen in the car: the car back at its parking place.
	world.player.global_position = world.car.global_position + Vector3(2.0, 0.3, 0.0)
	assert_true(world.enter_car(), "in the car")
	world.car.global_position = Vector3(1500.0, world.settings.fall_reset_y - 5.0, 1800.0)
	assert_true(world.check_fall(), "car fell")
	assert_true(world.car.global_position.distance_to(world.get_car_park_transform().origin) < 0.5, "car at its parking place")


func test_out_of_the_water_onto_the_quay() -> void:
	var world: GameWorld = _spawn_world()
	await get_tree().physics_frame
	var rescues: Array[int] = [0]
	world.rescued_from_water.connect(func() -> void: rescues[0] += 1)
	for at: Vector3 in [Vector3(1300.0, -4.0, 1440.0), Vector3(1300.0, -4.0, 1395.0), Vector3(40.0, -4.0, 2100.0)]:
		world.player.global_position = at
		assert_true(world.is_in_water(at), "%s is under water" % at)
		assert_true(world.check_fall(), "taken out of the water at %s" % at)
		var p: Vector3 = world.player.global_position
		assert_false(WaterSurface.is_water(p), "on land: %s" % p)
		assert_near(p.y, 0.0, 1.0, "at street level: %s" % p)
		assert_true(Vector2(p.x - at.x, p.z - at.z).length() < 260.0, "not far from where he fell in: %s" % p)
	assert_eq(rescues[0], 3, "rescued_from_water emitted every time")
	assert_false(world.is_in_water(Vector3(1300.0, 1.0, 1440.0)), "above the water (a bridge) is not in it")
	# In the car: the car goes back to the nearest lane.
	world.player.global_position = world.car.global_position + Vector3(2.0, 0.3, 0.0)
	assert_true(world.enter_car(), "in the car")
	world.car.global_position = Vector3(1300.0, -4.0, 1470.0)
	assert_true(world.check_fall(), "car taken out")
	var lane: Dictionary = CityRoads.nearest_lane(world.car.global_position)
	assert_true((lane["point"] as Vector3).distance_to(world.car.global_position) < 1.5, "the car stands in a lane")


func test_district_lookup_and_signal() -> void:
	var world: GameWorld = _spawn_world()
	await get_tree().physics_frame
	assert_eq(world.district, CityPlan.SOUTH_QUARTER, "starts in the South Quarter")
	assert_eq(world.city.layouts.size(), CityPlan.DISTRICT_COUNT, "all districts known")
	assert_eq(world.get_district_at(Vector3(500.0, 0.0, 700.0)), CityPlan.HARBOR)
	assert_eq(world.get_district_layout(CityPlan.HARBOR).district_id, &"harbor")
	assert_eq(world.get_district_layout().district_id, &"south_quarter", "no index = the player's district")
	var seen: Array[int] = []
	world.district_changed.connect(func(d: int) -> void: seen.append(d))
	world.player.global_position = Vector3(900.0, 0.3, 1791.0)
	world.call(&"_check_district")
	world.call(&"_check_district")
	assert_eq(seen, [CityPlan.OLD_MARKET] as Array[int], "district_changed once, with the new district")
	assert_eq(world.get_district_layout().district_id, &"old_market")


func _ray(world: GameWorld, from: Vector3, to: Vector3) -> Dictionary:
	return world.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, Constants.PHYSICS_LAYER_WORLD))


func test_the_crime_meter_follows_him_into_another_quarter() -> void:
	var world: GameWorld = _spawn_world()
	await get_tree().physics_frame
	assert_eq(world.hud.district_label.text, tr(CrimeSystem.get_district_name_key(CityPlan.SOUTH_QUARTER)))
	world.player.global_position = Vector3(500.0, 0.5, 2000.0)
	for i: int in 90:
		await get_tree().physics_frame
	assert_eq(world.hud.district_label.text, tr(CrimeSystem.get_district_name_key(CityPlan.OLD_MARKET)), "the old market")

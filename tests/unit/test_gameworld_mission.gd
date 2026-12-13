extends TestCase
## Mission 0.1 in the playable world (GameWorld, the full South Quarter), played start to finish by the
## scripted demo (like the missions demo with --fast): the tour through the real station on Street 4, the
## call to Shaul's grocery on Street 3, the real tackle and cuffing of the thief by PlayerController, the
## rewards through RankSystem / EconomySystem and the HUD values afterwards; the optional objective fails
## when the thief crosses Street 5. (Was the same test on the stage-0 slice.)

const GAME_WORLD_SCENE: String = "res://world/game/game_world.tscn"
const MAX_PHYSICS_FRAMES: int = 6000

var _world: GameWorld


func after_each() -> void:
	if _world != null:
		remove_child(_world)
		_world.queue_free()
		_world = null
	Engine.time_scale = 1.0
	MissionManager.reset()
	RadioSystem.reset()
	GameState.flags.erase(GameWorld.WORLD_STATE_FLAG)


func _make_world(demo: bool) -> GameWorld:
	_world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	_world.show_briefing = false
	_world.enable_autosave = false
	_world.capture_mouse = false
	_world.with_life = false
	_world.restore_saved_state = false
	_world.record_world_state = false
	_world.fast = demo
	_world.auto_demo = demo
	return _world


func test_mission_0_1_completes_by_script_in_the_district() -> void:
	var new_game: GDScript = load("res://ui/menus/new_game.gd") as GDScript
	new_game.call(&"apply_new_game", new_game.call(&"default_first_name"), new_game.call(&"default_family_name"))
	var station_before: int = EconomySystem.station_funds
	var world: GameWorld = _make_world(true)
	var tackled: Array[bool] = [false]
	var cuffed: Array[bool] = [false]
	var failed_objectives: Array[StringName] = []
	MissionManager.objective_failed.connect(func(_m: StringName, objective_id: StringName) -> void:
		failed_objectives.append(objective_id))
	add_child(world)
	# The grocery of 0.1 is Shaul's on Street 3 (layout), the thief waits in its doorway.
	var grocery: Vector3 = world.get_location(&"loc_grocery").origin
	var street_3: Dictionary = world.layout.get_street(&"street_3")
	assert_true(absf(grocery.z - float(street_3["coord"])) < 12.0, "grocery on Street 3: %s" % grocery)
	assert_true(world.director.thief.global_position.distance_to(grocery) < 2.5, "thief at the grocery door")
	assert_eq(world.director.grocery_point, grocery, "director uses the layout's grocery")
	world.player.tackle_attempted.connect(func(_target: Node3D, success: bool) -> void:
		if success:
			tackled[0] = true)
	world.player.suspect_cuffed.connect(func(_target: Node3D) -> void: cuffed[0] = true)
	var frames: int = 0
	while not MissionManager.is_completed(&"m_0_1") and frames < MAX_PHYSICS_FRAMES:
		await get_tree().physics_frame
		frames += 1
	assert_true(MissionManager.is_completed(&"m_0_1"), "0.1 completed (frames: %d)" % frames)
	assert_true(tackled[0], "thief tackled by the officer")
	assert_true(cuffed[0], "thief cuffed by the officer")
	assert_true(world.director.thief.arrestable.is_arrested(), "thief arrested")
	assert_false(failed_objectives.has(&"opt_street5"), "caught before Street 5")
	assert_eq(RankSystem.xp, 300, "0.1 gives 300 XP")
	assert_true(EconomySystem.station_funds > station_before, "station fund got the reward")
	assert_true(MissionManager.is_available(&"m_0_2"), "0.2 unlocked")
	world.hud.refresh()
	assert_true(world.hud.xp_label.text.contains("300"), "HUD shows the XP")


func test_thief_crossing_street_5_fails_the_optional_objective() -> void:
	var world: GameWorld = _make_world(false)
	add_child(world)
	await get_tree().physics_frame
	var failed: Array[StringName] = []
	MissionManager.objective_failed.connect(func(_m: StringName, objective_id: StringName) -> void:
		failed.append(objective_id))
	MissionManager.start_mission(Mission01Director.MISSION_ID, true)
	world.director.set_thief_present(true)
	world.director.start_chase()
	await get_tree().physics_frame
	assert_false(failed.has(&"opt_street5"), "still north of Street 5")
	var street_5: Dictionary = world.layout.get_street(&"street_5")
	var thief: TestSuspect = world.director.thief
	thief.global_position = Vector3(thief.global_position.x, thief.global_position.y, float(street_5["coord"]))
	for k: int in 3:
		await get_tree().physics_frame
	assert_true(failed.has(&"opt_street5"), "optional objective failed when the thief reached Street 5")

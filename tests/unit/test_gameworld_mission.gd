extends TestCase
## Mission 0.1 in the playable world (GameWorld, the full South Quarter), played start to finish by the bot
## (MissionBot: the real controls): the rewards through RankSystem / EconomySystem and the HUD values afterwards, and
## nothing of the mission stays in the world; the optional objective fails when the thief crosses Street 5.
## tests/play/run_play.gd plays every mission this way.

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


func _stage() -> MissionStage:
	return get_tree().get_first_node_in_group(MissionStage.GROUP) as MissionStage


func test_mission_0_1_is_played_in_the_district() -> void:
	var new_game: GDScript = load("res://ui/menus/new_game.gd") as GDScript
	new_game.call(&"apply_new_game", new_game.call(&"default_first_name"), new_game.call(&"default_family_name"))
	var station_before: int = EconomySystem.station_funds
	var world: GameWorld = _make_world(true)
	var tackled: Array[bool] = [false]
	var cuffed: Array[bool] = [false]
	var failed_objectives: Array[StringName] = []
	var on_failed: Callable = func(_m: StringName, objective_id: StringName) -> void: failed_objectives.append(objective_id)
	MissionManager.objective_failed.connect(on_failed)
	add_child(world)
	# The grocery of 0.1 is Shaul's on Street 3 (layout).
	var grocery: Vector3 = world.get_location(&"loc_grocery").origin
	var street_3: Dictionary = world.layout.get_street(&"street_3")
	assert_true(absf(grocery.z - float(street_3["coord"])) < 12.0, "grocery on Street 3: %s" % grocery)
	world.player.tackle_attempted.connect(func(_target: Node3D, success: bool) -> void:
		if success:
			tackled[0] = true)
	world.player.suspect_cuffed.connect(func(_target: Node3D) -> void: cuffed[0] = true)
	var frames: int = 0
	while not MissionManager.is_completed(&"m_0_1") and frames < MAX_PHYSICS_FRAMES:
		await get_tree().physics_frame
		frames += 1
	MissionManager.objective_failed.disconnect(on_failed)
	assert_true(MissionManager.is_completed(&"m_0_1"), "0.1 completed (frames: %d)" % frames)
	assert_true(tackled[0], "thief tackled by the officer")
	assert_true(cuffed[0], "thief cuffed by the officer")
	assert_false(failed_objectives.has(&"opt_street5"), "caught before Street 5")
	assert_eq(RankSystem.xp, 300, "0.1 gives 300 XP")
	assert_true(EconomySystem.station_funds > station_before, "station fund got the reward")
	assert_true(MissionManager.is_available(&"m_0_2"), "0.2 unlocked")
	world.hud.refresh()
	assert_true(world.hud.xp_label.text.contains("300"), "HUD shows the XP")
	_stage().clear_leftovers()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_stage().get_node(^"Cast").get_child_count(), 0, "nothing of the mission stays")


func test_thief_crossing_street_5_fails_the_optional_objective() -> void:
	var world: GameWorld = _make_world(false)
	add_child(world)
	await get_tree().physics_frame
	var failed: Array[StringName] = []
	var on_failed: Callable = func(_m: StringName, objective_id: StringName) -> void: failed.append(objective_id)
	MissionManager.objective_failed.connect(on_failed)
	MissionManager.start_mission(&"m_0_1", true)
	MissionManager.jump_to_step(&"chase")
	for k: int in 3:
		await get_tree().physics_frame
	var stage: MissionStage = _stage()
	var thief: Suspect = stage.actor(&"thief") as Suspect
	if assert_not_null(thief, "the thief is on stage"):
		assert_true(thief.global_position.distance_to(world.get_location(&"loc_grocery").origin) < 4.0, "thief at the grocery door")
		assert_false(failed.has(&"opt_street5"), "still north of Street 5")
		# Along his way, place by place, to the other side of Street 5.
		for place_id: StringName in [&"alley_in", &"alley_out", &"lane_end", &"liberty_4", &"liberty_5", &"street_5"]:
			thief.global_position = stage.place_position(place_id)
			for k: int in 3:
				await get_tree().physics_frame
	MissionManager.objective_failed.disconnect(on_failed)
	assert_true(failed.has(&"opt_street5"), "optional objective failed when the thief reached Street 5")

extends TestCase
## MissionStage in the built world, without the bot (tests/play/run_play.gd plays whole missions): the cast comes and goes
## with the steps, a save in the middle of 0.3 comes back exactly, leaving a mission leaves nothing behind, plain
## clothes, passages, the calm walk of a suspect, the search that finds the marked money.

const GAME_WORLD_SCENE: String = "res://world/game/game_world.tscn"

var _world: GameWorld = null
var _day_state: Dictionary = {}


func before_each() -> void:
	_day_state = TimeWeather.get_state()
	SaveSystem.autosave_enabled = false


func after_each() -> void:
	_free_world()
	MissionSetup.reset_all()
	TimeWeather.apply_state(_day_state)


func _free_world() -> void:
	if _world != null:
		remove_child(_world)
		_world.free()
		_world = null


func _spawn_world() -> MissionStage:
	_world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	_world.show_briefing = false
	_world.enable_autosave = false
	_world.capture_mouse = false
	_world.with_life = false
	add_child(_world)
	return get_tree().get_first_node_in_group(MissionStage.GROUP) as MissionStage


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _start(id: StringName, at_step: StringName) -> MissionStage:
	MissionSetup.prepare(id)
	var stage: MissionStage = _spawn_world()
	await _frames(2)
	MissionManager.start_mission(id, true)
	if at_step != &"":
		MissionManager.jump_to_step(at_step)
	await _frames(3)
	return stage


func test_every_place_of_every_mission_is_in_the_world() -> void:
	_spawn_world()
	await _frames(3)
	for kind: StringName in [MissionCatalog.KIND_STORY, MissionCatalog.KIND_SIDE, MissionCatalog.KIND_SPY, MissionCatalog.KIND_PARTNER]:
		for id: StringName in MissionManager.get_mission_ids_of(kind):
			# The buildings the mission plays in stand there, as when MissionStage runs it.
			var manager: LandmarkManager = _world.get_tree().get_first_node_in_group(&"landmark_manager") as LandmarkManager
			for landmark: StringName in MissionManager.load_mission(id).landmarks:
				manager.require(landmark, true)
			await _frames(3)
			var lines: Array[String] = MissionLint.check_world(id, _world)
			for landmark: StringName in MissionManager.load_mission(id).landmarks:
				manager.release(landmark)
			assert_eq(lines.size(), 0, "\n          ".join(lines))


func test_save_in_the_middle_of_0_3_comes_back_exactly() -> void:
	var stage: MissionStage = await _start(&"m_0_3", &"order_meir")
	stage.order(&"meir", Partner.ORDER_WAIT_SIGNAL)
	_world.player.global_position = stage.place_position(&"gate_front") + Vector3.UP * 0.2
	MissionManager.jump_to_step(&"lock")
	await _frames(2)
	# The end of a step is a checkpoint.
	MissionManager.complete_current_step()
	RadioSystem.skip_all()
	await _frames(3)
	assert_eq(MissionManager.get_current_step_id(), &"guards", "through the gate")
	var guard: Suspect = stage.actor(&"guard_in_1") as Suspect
	if not assert_not_null(guard, "the guards are on stage"):
		return
	# One of the three is found, then the family has to leave: quitting is safe.
	var hour: float = TimeWeather.hour
	var where: Vector3 = _world.get_player_position()
	var text: String = JSON.stringify(SaveSystem.collect_save_data(1))
	_free_world()
	MissionSetup.reset_all()
	assert_false(MissionManager.has_active_mission(), "everything is gone")
	SaveSystem.apply_save_data(JSON.parse_string(text) as Dictionary)
	stage = _spawn_world()
	await _frames(4)
	assert_true(MissionManager.has_active_mission(), "the mission runs again")
	assert_eq(MissionManager.active_mission_id, &"m_0_3")
	assert_eq(MissionManager.get_current_step_id(), &"guards", "at the step of the save")
	assert_not_null(stage.actor(&"guard_in_2"), "the cast is back")
	assert_near(TimeWeather.hour, hour, 0.2, "the night goes on")
	assert_true(_world.get_player_position().distance_to(where) < 3.0, "where he stood: %s" % _world.get_player_position())
	assert_eq(_world.people.meir.order, Partner.ORDER_WAIT_SIGNAL, "Meir still waits for the signal")


func test_leaving_a_mission_leaves_nothing() -> void:
	var stage: MissionStage = await _start(&"m_1_2", &"wait")
	assert_not_null(stage.actor(&"eddie"), "Eddie waits round the corner")
	assert_true(MissionManager.has_location(&"hide"), "the places are locations while it runs")
	stage.plain_clothes()
	assert_eq(_world.player.model.look.outfit, HumanLook.Outfit.CIVILIAN, "plain clothes")
	var state: Dictionary = stage.capture_state()
	assert_true(bool(state["plain_clothes"]), "a checkpoint keeps the clothes")
	MissionManager.abandon_mission()
	stage.clear_leftovers()
	await _frames(3)
	assert_eq(stage.get_node(^"Cast").get_child_count(), 0, "nobody of the mission stays")
	assert_eq(stage.get_actor_ids().size(), 0)
	assert_false(MissionManager.has_location(&"hide"), "its places are gone")
	assert_true(_world.player.model.look.outfit != HumanLook.Outfit.CIVILIAN, "the uniform is back")
	assert_true(_world.player.input_enabled, "the officer moves")
	assert_false(stage.is_input_locked())
	assert_eq(_world.people.rafi.order, Partner.ORDER_FOLLOW, "Rafi follows again")


func test_the_cast_follows_the_steps() -> void:
	var stage: MissionStage = await _start(&"m_1_2", &"shaul")
	assert_not_null(stage.actor(&"shaul"), "Shaul is there")
	assert_true(stage.actor(&"eddie") == null, "Eddie is not there yet")
	MissionManager.jump_to_step(&"wait")
	await _frames(3)
	assert_not_null(stage.actor(&"eddie"), "now he is")
	assert_true(stage.actor(&"marked_bills") == null, "on_call() waits for spawn()")
	stage.spawn(&"marked_bills")
	assert_not_null(stage.actor(&"marked_bills"))
	# A suspect who does not know that he is watched walks calmly along places.
	var eddie: Suspect = stage.actor(&"eddie") as Suspect
	var from: Vector3 = eddie.global_position
	stage.send(&"eddie", [&"walk_1"])
	await _frames(60)
	assert_true(eddie.global_position.distance_to(from) > 0.5, "he walks: %.2f m" % eddie.global_position.distance_to(from))
	assert_eq(eddie.mode, Suspect.Mode.IDLE, "and suspects nothing")
	# The search after the arrest finds what he carries.
	assert_eq(stage.carrier_of(&"marked_money"), &"eddie")
	eddie.complete_search()
	assert_true(MissionManager.was_event_seen(&"collected", &"marked_money"), "the marked money")
	assert_eq(stage.carrier_of(&"marked_money"), &"", "it is not on him any more")


func test_passages_open_with_the_mission_and_with_the_reward() -> void:
	var stage: MissionStage = await _start(&"m_1_3", &"door")
	var shortcuts: StageShortcuts = stage.shortcuts
	assert_false(shortcuts.is_open(&"noam_1"), "nobody knows them yet")
	MissionManager.jump_to_step(&"escort")
	await _frames(3)
	assert_true(shortcuts.is_open(&"noam_1"), "Noam shows the way")
	var noam: Node3D = stage.actor(&"noam")
	_world.player.global_position = shortcuts.get_end(&"noam_1", 0).origin + Vector3(0.0, 0.2, -1.0)
	noam.global_position = _world.player.global_position + Vector3(1.2, 0.0, -0.6)
	stage.move_group(shortcuts.get_end(&"noam_1", 1))
	assert_true(noam.global_position.distance_to(_world.get_player_position()) < 3.0, "he comes through with the officer")
	assert_true(_world.get_player_position().z > 1825.0, "on the other side of the block")
	MissionManager.abandon_mission()
	assert_false(shortcuts.is_open(&"noam_1"), "closed again")
	GameState.set_flag(&"unlock_noam_alley_map", true)
	assert_true(shortcuts.is_open(&"noam_1"), "his alley map is the reward")
	assert_eq(MapMarkers.shared().get_entries(MapMarkers.KIND_SHORTCUT).size(), 2 * shortcuts.get_ids().size(), "on the map too")


func test_noam_reports_later_when_he_was_seen() -> void:
	var stage: MissionStage = await _start(&"m_1_3", &"escort")
	var noam: Node3D = stage.actor(&"noam")
	# Down Liberty Avenue together.
	for i: int in 110:
		_world.player.global_position = Vector3(1551.5, 0.1, 1800.0 + float(i))
		noam.global_position = Vector3(1551.5, 0.1, 1799.0 + float(i))
		await get_tree().physics_frame
	assert_true(MissionManager.was_event_seen(&"seen_together", &""), "everybody saw them")
	stage.story.on_end(true)
	assert_false(bool(GameState.get_flag(&"unlock_spy_reports", false)), "not yet")
	assert_eq(MissionManager.get_later_day(&"unlock_spy_reports"), TimeWeather.day + 2, "in two days")

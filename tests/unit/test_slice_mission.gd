extends TestCase
## Mission 0.1 in the slice scene, played start to finish by the scripted demo (like the missions demo with
## --fast): every step, the real tackle and cuffing of the thief by PlayerController, the rewards through
## RankSystem / EconomySystem, and the HUD values afterwards.

const SLICE_SCENE: String = "res://world/slice/slice_main.tscn"
const MAX_PHYSICS_FRAMES: int = 6000

var _slice: SliceMain


func after_each() -> void:
	if _slice != null:
		remove_child(_slice)
		_slice.queue_free()
		_slice = null
	Engine.time_scale = 1.0
	MissionManager.reset()
	RadioSystem.reset()


func test_mission_0_1_completes_by_script() -> void:
	var new_game: GDScript = load("res://ui/menus/new_game.gd") as GDScript
	new_game.call(&"apply_new_game", new_game.call(&"default_first_name"), new_game.call(&"default_family_name"))
	var station_before: int = EconomySystem.station_funds
	_slice = (load(SLICE_SCENE) as PackedScene).instantiate() as SliceMain
	_slice.show_briefing = false
	_slice.enable_autosave = false
	_slice.capture_mouse = false
	_slice.fast = true
	_slice.auto_demo = true
	var tackled: Array[bool] = [false]
	var cuffed: Array[bool] = [false]
	add_child(_slice)
	_slice.player.tackle_attempted.connect(func(_target: Node3D, success: bool) -> void:
		if success:
			tackled[0] = true)
	_slice.player.suspect_cuffed.connect(func(_target: Node3D) -> void: cuffed[0] = true)
	var frames: int = 0
	while not MissionManager.is_completed(&"m_0_1") and frames < MAX_PHYSICS_FRAMES:
		await get_tree().physics_frame
		frames += 1
	assert_true(MissionManager.is_completed(&"m_0_1"), "0.1 completed (frames: %d)" % frames)
	assert_true(tackled[0], "thief tackled by the officer")
	assert_true(cuffed[0], "thief cuffed by the officer")
	assert_true(_slice.director.thief.arrestable.is_arrested(), "thief arrested")
	assert_eq(RankSystem.xp, 300, "0.1 gives 300 XP")
	assert_true(EconomySystem.station_funds > station_before, "station fund got the reward")
	assert_true(MissionManager.is_available(&"m_0_2"), "0.2 unlocked")
	_slice.hud.refresh()
	assert_true(_slice.hud.xp_label.text.contains("300"), "HUD shows the XP")

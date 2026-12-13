extends TestCase
## First playable slice: the scene builds (street, player, car, HUDs, mission props), the new-game defaults,
## the menus load, entering and leaving the police car moves control and camera, money formatting.

const SLICE_SCENE: String = "res://world/slice/slice_main.tscn"
const NEW_GAME_SCENE: String = "res://ui/menus/new_game.tscn"
const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu.tscn"
const NEW_GAME_SCRIPT: String = "res://ui/menus/new_game.gd"
const SLICE_STRINGS: String = "res://localization/parts/slice.csv"

var _slice: SliceMain


func before_each() -> void:
	_slice = null


func after_each() -> void:
	if _slice != null:
		remove_child(_slice)
		_slice.queue_free()
		_slice = null
	Engine.time_scale = 1.0
	MissionManager.reset()
	RadioSystem.reset()


func _spawn_slice() -> SliceMain:
	MissionManager.reset()
	_slice = (load(SLICE_SCENE) as PackedScene).instantiate() as SliceMain
	_slice.show_briefing = false
	_slice.enable_autosave = false
	_slice.capture_mouse = false
	add_child(_slice)
	return _slice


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
	for path: String in [SLICE_SCENE, NEW_GAME_SCENE, MAIN_MENU_SCENE]:
		var scene: PackedScene = load(path) as PackedScene
		assert_not_null(scene, path)
		if scene != null:
			assert_true(scene.can_instantiate(), "can instantiate " + path)


func test_slice_builds_world_and_mission_props() -> void:
	var slice: SliceMain = _spawn_slice()
	await get_tree().physics_frame
	assert_not_null(slice.street, "street")
	assert_not_null(slice.player, "player")
	assert_not_null(slice.car, "car")
	assert_not_null(slice.hud, "status HUD")
	assert_not_null(slice.radio_hud, "radio HUD")
	assert_not_null(slice.director.thief, "thief")
	assert_not_null(slice.director.rafi, "Rafi")
	assert_true(MissionManager.has_location(&"loc_grocery"), "grocery registered")
	assert_true(MissionManager.has_location(&"loc_station_staff_room"), "staff room registered")
	# Station agent: a new game starts inside the station lobby, facing Rafi (was: by the grocery).
	var lobby: Vector3 = slice.station.get_room_point(StationBuilding.ROOM_LOBBY)
	assert_true(slice.player.global_position.distance_to(lobby) < 4.0, "player starts in the station lobby")
	assert_true(slice.player.input_enabled, "player has input")
	assert_false(slice.car.is_controlled(), "car parked")
	assert_false(slice.director.thief.visible, "no thief in the street before the dispatcher's call")
	assert_true(slice.director.rafi.talk_point.enabled, "Rafi can be talked to (opens the briefing)")
	assert_false(slice.director.meir.talk_point.enabled, "Meir waits for his step")


func test_talking_to_rafi_opens_the_briefing() -> void:
	var slice: SliceMain = _spawn_slice()
	await get_tree().physics_frame
	assert_false(slice.briefing.visible, "no briefing at start in this test")
	slice.player.interaction_completed.emit(slice.director.rafi.talk_point)
	assert_true(slice.briefing.visible, "briefing open")
	await get_tree().process_frame  # the card focuses its start button deferred
	assert_false(slice.player.input_enabled, "officer waits while the card is open")
	slice.briefing.start_requested.emit(&"m_0_1")
	assert_true(MissionManager.has_active_mission(), "0.1 started from the card")
	assert_true(slice.player.input_enabled, "officer moves again")


func test_new_game_defaults_and_apply() -> void:
	var script: GDScript = load(NEW_GAME_SCRIPT) as GDScript
	var first: String = script.call(&"default_first_name") as String
	var family: String = script.call(&"default_family_name") as String
	assert_eq(first, csv_value("SLICE_NEWGAME_DEFAULT_FIRST"), "default first name (Yosef Chaim)")
	assert_eq(family, csv_value("SLICE_NEWGAME_DEFAULT_FAMILY"), "default family name (Sagi)")
	assert_eq(first.length(), 9, "Yosef Chaim: 9 characters")
	assert_eq(family.length(), 4, "Sagi: 4 characters")
	RankSystem.add_xp(&"debug", 1200)
	script.call(&"apply_new_game", first, family)
	assert_eq(GameState.player_name, first)
	assert_eq(GameState.player_family_name, family)
	assert_eq(RankSystem.rank, 1, "rank back to 1")
	assert_eq(RankSystem.xp, 0, "xp back to 0")
	assert_true(MissionManager.is_available(&"m_0_1"), "0.1 available")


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
	var slice: SliceMain = _spawn_slice()
	await get_tree().physics_frame
	slice.player.global_position = slice.car.global_transform * Vector3(2.2, 0.3, 0.0)
	await get_tree().physics_frame
	slice.player.vehicle_enter_requested.emit(slice.car)
	assert_true(slice.driving, "driving after E")
	assert_true(slice.car.is_controlled(), "car controlled")
	assert_false(slice.player.visible, "officer hidden")
	assert_false(slice.player.input_enabled, "officer input off")
	assert_false(slice.exit_car(), "same press does not get out at once")
	slice.set(&"_cooldown_s", 0.0)
	assert_true(slice.exit_car(), "gets out")
	assert_false(slice.driving)
	assert_false(slice.car.is_controlled(), "car released")
	assert_true(slice.player.visible, "officer visible")
	assert_true(slice.player.input_enabled, "officer input on")
	assert_true(slice.player.camera.current, "officer camera current")
	var side: Vector3 = slice.car.global_transform.affine_inverse() * slice.player.global_position
	assert_true(side.x > 1.0, "steps out on the driver side")


func test_money_and_number_format() -> void:
	assert_eq(SliceHud.format_number(0), "0")
	assert_eq(SliceHud.format_number(999), "999")
	assert_eq(SliceHud.format_number(1000), "1,000")
	assert_eq(SliceHud.format_number(1234567), "1,234,567")
	assert_eq(SliceHud.format_money(5000), "$5,000")
	assert_eq(SliceHud.format_money(-200), "-$200")

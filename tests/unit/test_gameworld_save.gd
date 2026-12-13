extends TestCase
## Save / load of the playable world: the officer's place and facing, the car and whether he sits in it are
## kept in GameState's "world_state" flag (JSON-safe) and written by SaveSystem with the rest; "continue" /
## loading a slot opens the world there (after 0.1), a new game starts in the lobby; the time of day comes
## back through TimeWeather's save section; walking into the station autosaves in free patrol.

const GAME_WORLD_SCENE: String = "res://world/game/game_world.tscn"
const TEST_SAVE_DIR: String = "user://test_tmp/saves_gameworld"

var _world: GameWorld
var _time_state: Dictionary = {}
var _flags: Dictionary = {}
var _missions: Array[StringName] = []


func before_each() -> void:
	_world = null
	_time_state = TimeWeather.get_state()
	_flags = GameState.flags.duplicate()
	_missions = MissionManager.completed_missions.duplicate()
	SaveSystem.save_dir = TEST_SAVE_DIR
	SaveSystem.autosave_enabled = false
	_clear_dir()


func after_each() -> void:
	_free_world()
	_clear_dir()
	SaveSystem.save_dir = Constants.SAVE_DIR
	SaveSystem.autosave_enabled = false
	TimeWeather.apply_state(_time_state)
	MissionManager.reset()
	RadioSystem.reset()
	GameState.flags = _flags
	MissionManager.completed_missions = _missions


func _clear_dir() -> void:
	var dir: DirAccess = DirAccess.open(TEST_SAVE_DIR)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		dir.remove(file_name)


func _free_world() -> void:
	if _world != null:
		remove_child(_world)
		_world.queue_free()
		_world = null


func _spawn(restore: bool) -> GameWorld:
	_world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	_world.show_briefing = false
	_world.enable_autosave = false
	_world.capture_mouse = false
	_world.with_life = false
	_world.restore_saved_state = restore
	add_child(_world)
	return _world


func _complete_0_1() -> void:
	if not MissionManager.completed_missions.has(Mission01Director.MISSION_ID):
		MissionManager.completed_missions.append(Mission01Director.MISSION_ID)


func test_state_is_json_safe_and_applies_back() -> void:
	var world: GameWorld = _spawn(false)
	await get_tree().physics_frame
	var spot: Vector3 = world.get_location(&"loc_court").origin + Vector3(0.0, 0.2, 0.0)
	world.player.global_position = spot
	world.player.set_facing_yaw(1.2)
	var state: Dictionary = world.capture_world_state()
	var parsed: Variant = JSON.parse_string(JSON.stringify(state))
	assert_true(parsed is Dictionary, "survives JSON")
	world.player.global_position = world.station.get_room_point(StationBuilding.ROOM_LOBBY)
	assert_true(world.apply_world_state(parsed), "applied")
	assert_true(world.player.global_position.distance_to(spot) < 0.5, "officer back at the court")
	var facing: Vector3 = world.player.get_facing()
	assert_near(atan2(-facing.x, -facing.z), 1.2, 0.01, "facing back")
	assert_false(world.driving, "on foot")


func test_in_car_state_puts_him_in_the_car() -> void:
	var world: GameWorld = _spawn(false)
	await get_tree().physics_frame
	var road: Vector3 = Vector3(1700.0, 0.0, 1789.25)
	var state: Dictionary = {"version": 1, "player": [road.x + 2.0, 0.2, road.z], "yaw": 0.0, "in_car": true,
			"car": [road.x, 0.0, road.z], "car_yaw": -PI * 0.5}
	assert_true(world.apply_world_state(state), "applied")
	assert_true(world.driving, "in the car")
	assert_true(world.car.is_controlled(), "car controlled")
	assert_true(Vector2(world.car.global_position.x - road.x, world.car.global_position.z - road.z).length() < 0.1, "car on Street 4")
	assert_near(world.car.global_rotation.y, -PI * 0.5, 0.01, "car heading west")
	assert_eq(world.streamer.target, world.car, "streaming around the car")


func test_positions_outside_the_district_are_refused() -> void:
	var world: GameWorld = _spawn(false)
	await get_tree().physics_frame
	var before: Vector3 = world.player.global_position
	assert_false(world.apply_world_state({"player": [0.0, 0.0, 0.0]}), "far outside the quarter")
	assert_false(world.apply_world_state({"player": "garbage"}), "not a position")
	assert_false(world.apply_world_state({}), "empty")
	assert_true(world.player.global_position.distance_to(before) < 0.01, "officer not moved")


func test_new_game_starts_in_the_lobby_even_with_an_old_state() -> void:
	GameState.flags[GameWorld.WORLD_STATE_FLAG] = {"player": [1420.0, 0.2, 1900.0], "yaw": 0.0, "in_car": false}
	MissionManager.reset()
	var world: GameWorld = _spawn(true)
	await get_tree().physics_frame
	assert_false(world.restored_from_save, "0.1 not done: the opening in the lobby")
	var lobby: Vector3 = world.station.get_room_point(StationBuilding.ROOM_LOBBY)
	assert_true(world.player.global_position.distance_to(lobby) < 4.0, "lobby")


func test_save_slot_round_trip_reopens_the_world_there() -> void:
	MissionManager.reset()
	_complete_0_1()
	var world: GameWorld = _spawn(true)
	await get_tree().physics_frame
	var road: Vector3 = Vector3(1500.0, 0.0, 1793.0)
	world.car.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), road + Vector3.UP * 0.6)
	world.player.global_position = world.car.global_transform * Vector3(2.2, 0.3, 0.0)
	world.enter_car()
	TimeWeather.set_hour(21.5)
	world.call(&"_store_world_state")
	assert_true(SaveSystem.save_to_slot(1), "saved to slot 1")
	_free_world()
	# Something else in between: other place, other time, no world state.
	GameState.flags.erase(GameWorld.WORLD_STATE_FLAG)
	TimeWeather.set_hour(8.0)
	MissionManager.completed_missions.clear()
	assert_true(SaveSystem.load_from_slot(1), "loaded slot 1")
	assert_true(MissionManager.is_completed(Mission01Director.MISSION_ID), "0.1 done again")
	assert_near(TimeWeather.hour, 21.5, 0.05, "time of day back")
	var again: GameWorld = _spawn(true)
	await get_tree().physics_frame
	assert_true(again.restored_from_save, "restored from the save")
	assert_true(again.driving, "back in the car")
	var car_pos: Vector3 = again.car.global_position
	assert_true(Vector2(car_pos.x - road.x, car_pos.z - road.z).length() < 1.0, "car where it was: %s" % car_pos)


func test_walking_into_the_station_autosaves_in_free_patrol() -> void:
	MissionManager.completed_missions = [Mission01Director.MISSION_ID]
	var world: GameWorld = _spawn(false)
	await get_tree().physics_frame
	SaveSystem.autosave_enabled = true
	var front: Vector3 = world.get_location(&"loc_station_door").origin
	world.player.global_position = front + Vector3(0.0, 0.3, 8.0)
	assert_false(world.check_station_entry(), "outside on Street 4")
	assert_false(SaveSystem.has_save(SaveSystem.AUTOSAVE_SLOT), "no autosave yet")
	world.player.global_position = world.station.get_room_point(StationBuilding.ROOM_LOBBY) + Vector3.UP * 0.3
	assert_true(world.is_player_in_station(), "in the lobby")
	assert_true(world.check_station_entry(), "came in")
	assert_true(SaveSystem.has_save(SaveSystem.AUTOSAVE_SLOT), "autosaved on entering the station")
	assert_false(world.check_station_entry(), "no second save while he stays inside")
	SaveSystem.autosave_enabled = false

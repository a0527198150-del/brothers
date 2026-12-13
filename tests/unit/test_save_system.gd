extends TestCase
## SaveSystem: round trip through every system, file layout, atomic write, backup on corruption,
## rotating autosaves, versions.

const TEST_SAVE_DIR: String = "user://test_tmp/saves_systems"

var _time_state: Dictionary = {}
var _flags: Dictionary = {}
var _chapter: int = 0
var _missions: Array[StringName] = []


func before_each() -> void:
	_time_state = TimeWeather.get_state()
	_flags = GameState.flags.duplicate()
	_chapter = GameState.chapter
	_missions = MissionManager.completed_missions.duplicate()
	SaveSystem.save_dir = TEST_SAVE_DIR
	SaveSystem.autosave_enabled = false
	_clear_dir()
	_reset_systems()


func after_each() -> void:
	_clear_dir()
	SaveSystem.save_dir = Constants.SAVE_DIR
	_reset_systems()
	TimeWeather.apply_state(_time_state)
	GameState.flags = _flags
	GameState.chapter = _chapter
	MissionManager.completed_missions = _missions


func test_round_trip_restores_every_system() -> void:
	RankSystem.add_xp(&"debug", 2750)
	EconomySystem.station_funds = 12500
	EconomySystem.personal_funds = 1900
	EconomySystem.owned_items["taser"] = 1
	CrimeSystem.set_crime(0, 62.0)
	CrimeSystem.change_trust(0, 21.0)
	CrimeSystem.arrest_boss(&"fox")
	TimeWeather.apply_state({"day": 6, "minute_of_day": 1310, "rain": true, "fog": false, "wetness": 0.5})
	GameState.set_flag(&"armory_restored", true)
	MissionManager.completed_missions.append(&"m_0_1")
	assert_true(SaveSystem.save_to_slot(1), "saved")
	_reset_systems()
	TimeWeather.apply_state({"day": 1, "minute_of_day": 720})
	GameState.flags.erase(&"armory_restored")
	MissionManager.completed_missions.clear()
	assert_true(SaveSystem.load_from_slot(1), "loaded")
	assert_eq(RankSystem.xp, 2750)
	assert_eq(RankSystem.rank, 3)
	assert_true(RankSystem.is_unlocked(&"taser"))
	assert_eq(EconomySystem.station_funds, 12500)
	assert_eq(EconomySystem.personal_funds, 1900)
	assert_true(EconomySystem.owns(&"taser"))
	assert_eq(CrimeSystem.get_crime(0), 62.0)
	assert_eq(CrimeSystem.get_trust(0), 46.0, "20 +5 (better tier) +21")
	assert_false(CrimeSystem.boss_free[4])
	assert_true(CrimeSystem.boss_free[0])
	assert_eq(TimeWeather.day, 6)
	assert_eq(TimeWeather.get_minute_of_day(), 1310)
	assert_true(TimeWeather.rain_enabled)
	assert_eq(GameState.get_flag(&"armory_restored", false), true)
	assert_true(MissionManager.completed_missions.has(&"m_0_1"))
	assert_eq(SaveSystem.slot, 1)


func test_file_layout_version_first() -> void:
	SaveSystem.save_to_slot(2)
	var path: String = SaveSystem.get_slot_path(2)
	assert_eq(path, TEST_SAVE_DIR + "/slot_2.json")
	var text: String = FileAccess.get_file_as_string(path)
	assert_true(text.begins_with("{\n\t\"version\": %d" % Constants.SAVE_FORMAT_VERSION), "version is the first field")
	var data: Dictionary = JSON.parse_string(text)
	for section: String in ["saved_at", "summary", "rank", "economy", "crime", "time", "game_state", "missions"]:
		assert_true(data.has(section), "has %s" % section)
	assert_eq((data["crime"]["districts"] as Array).size(), Constants.DISTRICT_COUNT)
	var info: Dictionary = SaveSystem.get_slot_info(2)
	assert_true(info["exists"])
	assert_eq(int(info["summary"]["rank"]), 1)
	assert_false(SaveSystem.get_slot_info(3)["exists"])


func test_atomic_write_keeps_a_backup_and_no_tmp() -> void:
	SaveSystem.save_to_slot(1)
	SaveSystem.save_to_slot(1)
	var path: String = SaveSystem.get_slot_path(1)
	assert_true(FileAccess.file_exists(path))
	assert_true(FileAccess.file_exists(path + ".bak"), "previous save kept")
	assert_false(FileAccess.file_exists(path + ".tmp"), "temp file renamed away")


func test_corrupted_save_falls_back_to_backup() -> void:
	RankSystem.add_xp(&"debug", 1000)
	SaveSystem.save_to_slot(1)
	RankSystem.add_xp(&"debug", 1000)
	SaveSystem.save_to_slot(1)
	_write(SaveSystem.get_slot_path(1), "{\"version\": 1, \"rank\": {\"xp\": 20")
	var used: Array[String] = []
	SaveSystem.backup_used.connect(func(_slot: int, path: String) -> void: used.append(path), CONNECT_ONE_SHOT)
	_reset_systems()
	assert_true(SaveSystem.load_from_slot(1), "loaded from the backup")
	assert_eq(RankSystem.xp, 1000, "the older, intact save")
	assert_eq(used.size(), 1)


func test_corrupted_save_without_backup_fails() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_SAVE_DIR)
	_write(SaveSystem.get_slot_path(2), "this is not json")
	var reasons: Array[StringName] = []
	SaveSystem.load_failed.connect(func(_slot: int, reason: StringName) -> void: reasons.append(reason), CONNECT_ONE_SHOT)
	RankSystem.add_xp(&"debug", 300)
	assert_false(SaveSystem.load_from_slot(2))
	assert_eq(reasons, [&"corrupt"] as Array[StringName])
	assert_eq(RankSystem.xp, 300, "nothing applied")


func test_missing_and_bad_slots() -> void:
	var reasons: Array[StringName] = []
	var callback: Callable = func(_slot: int, reason: StringName) -> void: reasons.append(reason)
	SaveSystem.load_failed.connect(callback)
	assert_false(SaveSystem.load_from_slot(3))
	assert_false(SaveSystem.load_from_slot(9))
	SaveSystem.load_failed.disconnect(callback)
	assert_eq(reasons, [&"missing", &"bad_slot"] as Array[StringName])
	assert_false(SaveSystem.save_to_slot(4), "only 3 manual slots")
	assert_false(SaveSystem.save_to_slot(-1))


func test_newer_version_is_refused() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_SAVE_DIR)
	_write(SaveSystem.get_slot_path(1), JSON.stringify({"version": Constants.SAVE_FORMAT_VERSION + 1, "rank": {"xp": 5}}))
	var reasons: Array[StringName] = []
	SaveSystem.load_failed.connect(func(_slot: int, reason: StringName) -> void: reasons.append(reason), CONNECT_ONE_SHOT)
	assert_false(SaveSystem.load_from_slot(1))
	assert_eq(reasons, [&"newer_version"] as Array[StringName])


func test_autosaves_take_turns_and_fall_back() -> void:
	for amount: int in [100, 100, 100]:
		RankSystem.add_xp(&"debug", amount)
		assert_true(SaveSystem.save_to_slot(SaveSystem.AUTOSAVE_SLOT))
	var paths: Array[String] = SaveSystem.get_autosave_paths()
	assert_true(FileAccess.file_exists(paths[0]))
	assert_true(FileAccess.file_exists(paths[1]))
	_reset_systems()
	assert_true(SaveSystem.load_from_slot(SaveSystem.AUTOSAVE_SLOT))
	assert_eq(RankSystem.xp, 300, "newest autosave")
	var newest: String = paths[0]
	var newest_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(paths[0]))
	var other_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(paths[1]))
	if int(other_data["sequence"]) > int(newest_data["sequence"]):
		newest = paths[1]
	_write(newest, "{broken")
	DirAccess.remove_absolute(newest + ".bak")
	_reset_systems()
	assert_true(SaveSystem.load_from_slot(SaveSystem.AUTOSAVE_SLOT), "the other autosave")
	assert_eq(RankSystem.xp, 200)


func test_autosave_rules() -> void:
	assert_false(SaveSystem.request_autosave(&"station"), "off until gameplay starts")
	SaveSystem.autosave_enabled = true
	SaveSystem.block_autosave(&"chase")
	assert_false(SaveSystem.request_autosave(&"station"), "blocked in a chase")
	assert_true(SaveSystem.request_autosave(&"mission_end"), "end of mission always saves")
	SaveSystem.unblock_autosave(&"chase")
	assert_true(SaveSystem.request_autosave(&"station"))
	SaveSystem.autosave_enabled = false
	assert_true(SaveSystem.has_save(SaveSystem.AUTOSAVE_SLOT))


func test_delete_slot() -> void:
	SaveSystem.save_to_slot(3)
	SaveSystem.save_to_slot(3)
	SaveSystem.delete_slot(3)
	assert_false(SaveSystem.has_save(3))
	assert_false(FileAccess.file_exists(SaveSystem.get_slot_path(3) + ".bak"))


func test_migrate_keeps_current_version() -> void:
	var data: Dictionary = {"version": Constants.SAVE_FORMAT_VERSION, "rank": {"xp": 1}}
	assert_eq(SaveSystem.migrate(data), data)
	assert_eq(SaveSystem.migrate({"version": 0}), {}, "no migration from version 0")


func _reset_systems() -> void:
	RankSystem.reset_state()
	EconomySystem.reset_state()
	CrimeSystem.reset_state()


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _clear_dir() -> void:
	if not DirAccess.dir_exists_absolute(TEST_SAVE_DIR):
		return
	for file_name: String in DirAccess.get_files_at(TEST_SAVE_DIR):
		DirAccess.remove_absolute(TEST_SAVE_DIR.path_join(file_name))

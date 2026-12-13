extends TestCase
## Menus: the save / load screen lists the slots from SaveSystem (saved, empty, broken), formats dates,
## and saves / loads through SaveSystem.

const TMP_SAVE_DIR: String = "user://test_tmp/menus_saves"

var _old_dir: String = ""


func before_each() -> void:
	_old_dir = SaveSystem.save_dir
	DirAccess.make_dir_recursive_absolute(TMP_SAVE_DIR)
	for file_name: String in DirAccess.get_files_at(TMP_SAVE_DIR):
		DirAccess.remove_absolute(TMP_SAVE_DIR.path_join(file_name))
	SaveSystem.save_dir = TMP_SAVE_DIR


func after_each() -> void:
	SaveSystem.save_dir = _old_dir


func _make_screen(mode: SaveLoadScreen.Mode) -> SaveLoadScreen:
	var screen: SaveLoadScreen = (load("res://ui/menus/save_load_screen.tscn") as PackedScene).instantiate() as SaveLoadScreen
	screen.mode = mode
	add_child(screen)
	return screen


func test_load_screen_lists_slots_from_save_system() -> void:
	assert_true(SaveSystem.save_to_slot(1), "slot 1 saved")
	var broken: FileAccess = FileAccess.open(SaveSystem.get_slot_path(2), FileAccess.WRITE)
	broken.store_string("{ not json")
	broken.close()
	var screen: SaveLoadScreen = _make_screen(SaveLoadScreen.Mode.LOAD)
	await get_tree().process_frame
	assert_eq(screen.get_listed_slots(), [0, 1, 2, 3] as Array[int], "autosave + 3 manual")
	assert_eq(screen.row_buttons.size(), 4, "four rows")
	var autosave: Dictionary = SaveLoadScreen.describe_slot(0)
	var saved: Dictionary = SaveLoadScreen.describe_slot(1)
	var corrupt: Dictionary = SaveLoadScreen.describe_slot(2)
	var empty: Dictionary = SaveLoadScreen.describe_slot(3)
	var autosave_exists: bool = autosave["exists"]
	var saved_exists: bool = saved["exists"]
	var corrupt_flag: bool = corrupt["corrupt"]
	var corrupt_exists: bool = corrupt["exists"]
	var empty_exists: bool = empty["exists"]
	var empty_corrupt: bool = empty["corrupt"]
	assert_false(autosave_exists, "no autosave")
	assert_true(saved_exists, "slot 1 exists")
	assert_eq(saved["rank"], RankSystem.rank, "rank from summary")
	assert_false(str(saved["saved_at"]).is_empty(), "date")
	assert_true(corrupt_flag, "slot 2 broken")
	assert_false(corrupt_exists, "slot 2 not loadable")
	assert_false(empty_exists or empty_corrupt, "slot 3 empty")
	assert_true(screen.row_buttons[0].disabled, "empty autosave cannot load")
	assert_false(screen.row_buttons[1].disabled, "slot 1 can load")
	assert_true(screen.row_buttons[2].disabled, "broken slot cannot load")
	screen.queue_free()
	await get_tree().process_frame


func test_save_screen_has_three_slots_and_asks_before_overwrite() -> void:
	assert_true(SaveSystem.save_to_slot(1), "slot 1 saved")
	var screen: SaveLoadScreen = _make_screen(SaveLoadScreen.Mode.SAVE)
	await get_tree().process_frame
	assert_eq(screen.get_listed_slots(), [1, 2, 3] as Array[int], "manual slots only")
	var saved_slots: Array[int] = []
	screen.slot_saved.connect(func(slot: int) -> void: saved_slots.append(slot))
	screen.choose_slot(1)
	assert_true(screen.confirm_panel.visible, "overwrite asks first")
	assert_eq(saved_slots.size(), 0, "nothing saved yet")
	screen.confirm_yes.pressed.emit()
	assert_eq(saved_slots, [1] as Array[int], "saved after yes")
	screen.choose_slot(3)
	assert_eq(saved_slots, [1, 3] as Array[int], "empty slot saves at once")
	assert_true(SaveSystem.has_save(3), "slot 3 on disk")
	screen.queue_free()
	await get_tree().process_frame


func test_load_now_loads_through_save_system() -> void:
	assert_true(SaveSystem.save_to_slot(2), "slot 2 saved")
	var screen: SaveLoadScreen = _make_screen(SaveLoadScreen.Mode.LOAD)
	await get_tree().process_frame
	var loaded: Array[int] = []
	screen.slot_loaded.connect(func(slot: int) -> void: loaded.append(slot))
	assert_true(screen.load_now(2), "loads")
	assert_eq(loaded, [2] as Array[int], "signal")
	assert_false(screen.load_now(3), "empty slot fails")
	screen.queue_free()
	await get_tree().process_frame


func test_date_and_play_time_format() -> void:
	assert_eq(SaveLoadScreen.format_saved_at("2026-12-13T01:20:45"), PackedStringArray(["13.12.2026", "01:20"]), "date")
	assert_eq(SaveLoadScreen.format_play_time(3 * 3600 + 7 * 60 + 5), "3:07", "play time")

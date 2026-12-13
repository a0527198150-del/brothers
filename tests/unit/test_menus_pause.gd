extends TestCase
## Menus: the pause menu pauses the tree and shows the mouse, closes back, blocks saving in a mission,
## and opens its settings / save sub-screens.


func _make_menu() -> PauseMenu:
	var menu: PauseMenu = (load("res://ui/menus/pause_menu.tscn") as PackedScene).instantiate() as PauseMenu
	add_child(menu)
	return menu


func test_open_pauses_tree_and_close_resumes() -> void:
	var menu: PauseMenu = _make_menu()
	await get_tree().process_frame
	assert_false(menu.is_open(), "starts closed")
	assert_false(menu.root_control.visible, "hidden")
	menu.open()
	assert_true(get_tree().paused, "tree paused")
	assert_true(menu.is_open(), "open")
	assert_true(menu.root_control.visible, "visible")
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "mouse visible")
	assert_eq(menu.process_mode, Node.PROCESS_MODE_ALWAYS, "runs while paused")
	menu.close()
	assert_false(get_tree().paused, "tree running")
	assert_false(menu.is_open(), "closed")
	menu.toggle()
	assert_true(get_tree().paused, "toggle opens")
	menu.toggle()
	assert_false(get_tree().paused, "toggle closes")
	menu.queue_free()
	await get_tree().process_frame


func test_save_button_follows_free_patrol_rule() -> void:
	var menu: PauseMenu = _make_menu()
	await get_tree().process_frame
	menu.open()
	assert_eq(menu.save_button.disabled, not SaveSystem.can_manual_save(), "follows SaveSystem")
	menu.save_allowed_by_scene = false
	menu.refresh_save_state()
	assert_true(menu.save_button.disabled, "scene can block saving")
	assert_true(menu.save_note.visible, "note shown")
	menu.close()
	assert_false(get_tree().paused, "closed")
	menu.queue_free()
	await get_tree().process_frame


func test_sub_screens_open_and_close_while_paused() -> void:
	var menu: PauseMenu = _make_menu()
	await get_tree().process_frame
	menu.open()
	menu.settings_button.pressed.emit()
	await get_tree().process_frame
	assert_false(menu.panel.visible, "main panel hidden under settings")
	var found: Array[Node] = menu.root_control.find_children("*", "SettingsMenu", true, false)
	var settings_screen: SettingsMenu = null
	if not found.is_empty():
		settings_screen = found[0] as SettingsMenu
	assert_not_null(settings_screen, "settings screen open")
	if settings_screen != null:
		settings_screen.close()
	await get_tree().process_frame
	assert_true(menu.panel.visible, "main panel back")
	menu.load_button.pressed.emit()
	await get_tree().process_frame
	assert_eq(menu.root_control.find_children("*", "SaveLoadScreen", true, false).size(), 1, "load screen open")
	assert_true(get_tree().paused, "still paused")
	menu.close()
	assert_false(get_tree().paused, "running again")
	assert_eq(menu.root_control.find_children("*", "SaveLoadScreen", true, false).size(), 0, "sub-screen gone")
	menu.queue_free()
	await get_tree().process_frame

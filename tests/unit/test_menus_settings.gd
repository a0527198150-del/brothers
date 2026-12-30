extends TestCase
## Menus: GameSettings round trip through settings.cfg, graphics-level choice (GraphicsLevel override),
## applying volumes / fps cap, and the settings screen building its six tabs.

const TMP_DIR: String = "user://test_tmp/menus"
const SETTINGS_FILE: String = "user://test_tmp/menus/settings.cfg"
const OVERRIDE_FILE: String = "user://test_tmp/menus/graphics_override.cfg"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	for path: String in [SETTINGS_FILE, OVERRIDE_FILE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func test_settings_round_trip_keeps_values_and_graphics_level() -> void:
	GraphicsLevel.save_requested_level(GraphicsLevel.Level.HIGH, SETTINGS_FILE)
	var first: GameSettings = GameSettings.new(SETTINGS_FILE)
	first.set_value(GameSettings.SECTION_GRAPHICS, "quality", Constants.QUALITY_LOW, false)
	first.set_value(GameSettings.SECTION_GRAPHICS, "render_scale", 0.6, false)
	first.set_value(GameSettings.SECTION_GRAPHICS, "fps_cap", 60, false)
	first.set_value(GameSettings.SECTION_GRAPHICS, "shadows", false, false)
	first.set_value(GameSettings.SECTION_AUDIO, "music", 0.35, false)
	first.set_value(GameSettings.SECTION_AUDIO, "speech_speed", GameSettings.SpeechSpeed.FAST, false)
	first.set_value(GameSettings.SECTION_SUBTITLES, "size", GameSettings.SubtitleSize.HUGE, false)
	first.set_value(GameSettings.SECTION_SUBTITLES, "reduced_flashing", true, false)
	first.set_value(GameSettings.SECTION_CONTROLS, "mouse_sensitivity", 17, false)
	first.set_value(GameSettings.SECTION_CONTROLS, "invert_y", true, false)
	first.set_value(GameSettings.SECTION_GAME, "difficulty", GameSettings.Difficulty.EASY, false)
	first.set_value(GameSettings.SECTION_CONTROLS, "bindings", {"shout": KEY_H}, false)
	assert_eq(first.save_file(), OK, "save")
	var second: GameSettings = GameSettings.new(SETTINGS_FILE)
	assert_eq(second.load_file(), OK, "load")
	assert_eq(second.get_int(GameSettings.SECTION_GRAPHICS, "quality"), Constants.QUALITY_LOW, "quality")
	assert_near(second.get_float(GameSettings.SECTION_GRAPHICS, "render_scale"), 0.6, 0.001, "scale")
	assert_eq(second.get_int(GameSettings.SECTION_GRAPHICS, "fps_cap"), 60, "fps cap")
	assert_false(second.get_bool(GameSettings.SECTION_GRAPHICS, "shadows"), "shadows")
	assert_near(second.get_float(GameSettings.SECTION_AUDIO, "music"), 0.35, 0.001, "music")
	assert_eq(second.get_int(GameSettings.SECTION_AUDIO, "speech_speed"), GameSettings.SpeechSpeed.FAST, "speech")
	assert_eq(second.get_subtitle_font_size(), GameSettings.SUBTITLE_FONT_SIZES[GameSettings.SubtitleSize.HUGE], "sub size")
	assert_true(second.get_bool(GameSettings.SECTION_SUBTITLES, "reduced_flashing"), "flashing")
	assert_eq(second.get_int(GameSettings.SECTION_CONTROLS, "mouse_sensitivity"), 17, "sensitivity")
	assert_true(second.get_bool(GameSettings.SECTION_CONTROLS, "invert_y"), "invert")
	assert_true(second.is_radio_full_pause(), "easy full pause")
	var bindings: Dictionary = second.get_value(GameSettings.SECTION_CONTROLS, "bindings")
	assert_eq(type_convert(bindings.get("shout", 0), TYPE_INT), int(KEY_H), "binding")
	assert_eq(GraphicsLevel.load_requested_level(SETTINGS_FILE), GraphicsLevel.Level.HIGH, "graphics level kept")


func test_the_hardware_check_sets_the_automatic_level() -> void:
	var settings: GameSettings = GameSettings.new(SETTINGS_FILE)
	assert_eq(settings.resolve_quality_level(), Constants.QUALITY_DEFAULT, "nothing checked yet")
	assert_eq(settings.save_auto_level(Constants.QUALITY_LOW), OK)
	assert_eq(settings.resolve_quality_level(), Constants.QUALITY_LOW, "automatic = what the check said")
	assert_eq(settings.save_file(), OK)
	assert_eq(settings.resolve_quality_level(), Constants.QUALITY_LOW, "stays in the file")
	settings.set_value(GameSettings.SECTION_GRAPHICS, "quality", Constants.QUALITY_HIGH, false)
	assert_eq(settings.resolve_quality_level(), Constants.QUALITY_HIGH, "his own choice wins")


func test_bad_values_are_clamped_and_missing_file_gives_defaults() -> void:
	var settings: GameSettings = GameSettings.new(SETTINGS_FILE)
	assert_eq(settings.load_file(), ERR_FILE_NOT_FOUND, "no file yet")
	assert_eq(settings.get_int(GameSettings.SECTION_GRAPHICS, "quality"), GameSettings.QUALITY_AUTO, "default auto")
	settings.set_value(GameSettings.SECTION_AUDIO, "master", 3.0, false)
	settings.set_value(GameSettings.SECTION_GRAPHICS, "fps_cap", 45, false)
	settings.set_value(GameSettings.SECTION_CONTROLS, "mouse_sensitivity", 99, false)
	settings.set_value(GameSettings.SECTION_GRAPHICS, "render_scale", 0.2, false)
	assert_near(settings.get_float(GameSettings.SECTION_AUDIO, "master"), 1.0, 0.001, "volume clamp")
	assert_eq(settings.get_int(GameSettings.SECTION_GRAPHICS, "fps_cap"), 30, "fps cap only 30 / 60")
	assert_eq(settings.get_int(GameSettings.SECTION_CONTROLS, "mouse_sensitivity"), GameSettings.MOUSE_SENSITIVITY_MAX, "sens clamp")
	assert_near(settings.get_float(GameSettings.SECTION_GRAPHICS, "render_scale"), Constants.RENDER_SCALE_MIN, 0.001, "scale clamp")


func test_graphics_choice_writes_override_through_graphics_level() -> void:
	var menu: SettingsMenu = (load("res://ui/menus/settings_menu.tscn") as PackedScene).instantiate() as SettingsMenu
	menu.graphics_settings_path = SETTINGS_FILE
	menu.graphics_override_path = OVERRIDE_FILE
	menu.settings = GameSettings.new(SETTINGS_FILE)
	add_child(menu)
	await get_tree().process_frame
	var result: Dictionary = menu.choose_graphics_level(GraphicsLevel.Level.HIGH)
	var saved: bool = result.get("saved", false)
	var written: bool = result.get("override_written", false)
	assert_true(saved, "saved")
	assert_true(written, "override written")
	assert_eq(GraphicsLevel.read_override_method(OVERRIDE_FILE), GraphicsLevel.METHOD_FORWARD_PLUS, "override forward+")
	assert_eq(GraphicsLevel.load_requested_level(SETTINGS_FILE), GraphicsLevel.Level.HIGH, "level saved")
	menu.choose_graphics_level(GraphicsLevel.Level.REGULAR)
	assert_eq(GraphicsLevel.read_override_method(OVERRIDE_FILE), GraphicsLevel.METHOD_COMPATIBILITY, "back to compatibility")
	menu.queue_free()
	await get_tree().process_frame


func test_apply_sets_volumes_fps_cap_and_quality() -> void:
	var old_fps: int = Engine.max_fps
	var old_quality: int = GameState.quality_level
	var old_scale: float = GameState.render_scale
	var old_music: float = AudioDirector.get_bus_volume_linear(Constants.BUS_MUSIC)
	var old_vehicles: float = AudioDirector.get_bus_volume_linear(Constants.BUS_VEHICLES)
	var settings: GameSettings = GameSettings.new(SETTINGS_FILE)
	settings.set_value(GameSettings.SECTION_AUDIO, "music", 0.25, false)
	settings.set_value(GameSettings.SECTION_AUDIO, "sfx", 0.5, false)
	settings.set_value(GameSettings.SECTION_GRAPHICS, "quality", Constants.QUALITY_HIGH, false)
	settings.set_value(GameSettings.SECTION_GRAPHICS, "render_scale", 0.6, false)
	settings.set_value(GameSettings.SECTION_GRAPHICS, "fps_cap", 60, false)
	settings.apply_all(get_tree())
	assert_near(AudioDirector.get_bus_volume_linear(Constants.BUS_MUSIC), 0.25, 0.01, "music bus")
	assert_near(AudioDirector.get_bus_volume_linear(Constants.BUS_VEHICLES), 0.5, 0.01, "effects drive vehicles")
	assert_eq(GameState.quality_level, Constants.QUALITY_HIGH, "quality applied")
	assert_near(GameState.render_scale, 0.6, 0.001, "own scale over the preset")
	assert_eq(Engine.max_fps, 60, "fps cap")
	AudioDirector.set_bus_volume_linear(Constants.BUS_MUSIC, old_music)
	AudioDirector.set_bus_volume_linear(Constants.BUS_VEHICLES, old_vehicles)
	GameState.apply_quality_level(old_quality)
	GameState.set_render_scale(old_scale)
	Engine.max_fps = old_fps


func test_rebinding_replaces_keyboard_event() -> void:
	var settings: GameSettings = GameSettings.new(SETTINGS_FILE)
	var before: Array[InputEvent] = InputMap.action_get_events(&"photo_mode")
	settings.bind_key(&"photo_mode", KEY_F9)
	var found: bool = false
	for event: InputEvent in InputMap.action_get_events(&"photo_mode"):
		var key: InputEventKey = event as InputEventKey
		if key != null:
			found = key.physical_keycode == KEY_F9
	assert_true(found, "F9 bound")
	InputMap.action_erase_events(&"photo_mode")
	for event: InputEvent in before:
		InputMap.action_add_event(&"photo_mode", event)


func test_settings_screen_builds_six_tabs_and_key_list() -> void:
	var menu: SettingsMenu = (load("res://ui/menus/settings_menu.tscn") as PackedScene).instantiate() as SettingsMenu
	menu.settings = GameSettings.new(SETTINGS_FILE)
	menu.graphics_settings_path = SETTINGS_FILE
	menu.graphics_override_path = OVERRIDE_FILE
	add_child(menu)
	await get_tree().process_frame
	assert_eq(menu.get_tab_count(), 6, "six tabs")
	for i: int in menu.get_tab_count():
		assert_false(menu.tabs.get_tab_title(i).begins_with("MENUS_"), "tab %d translated" % i)
	assert_eq(menu.get_keyboard_label(&"shout"), "G", "shout key")
	assert_eq(menu.get_pad_label(&"shout"), "Y", "shout pad")
	assert_eq(menu.get_keyboard_label(&"jump"), tr(&"INPUT_KEY_SPACE"), "space label")
	var closed_count: Array[int] = [0]
	menu.closed.connect(func() -> void: closed_count[0] += 1)
	menu.close()
	assert_eq(closed_count[0], 1, "closed emitted")
	menu.queue_free()
	await get_tree().process_frame

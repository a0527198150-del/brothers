extends TestCase
## GraphicsLevel: the two graphics levels (REGULAR = Compatibility, HIGH = Forward+), the settings file,
## the start-up override file and the fallback rule. Uses temporary files under user://test_tmp.

const TMP_DIR: String = "user://test_tmp"
const TMP_SETTINGS: String = "user://test_tmp/graphics_settings.cfg"
const TMP_OVERRIDE: String = "user://test_tmp/graphics_override.cfg"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	for path: String in [TMP_SETTINGS, TMP_OVERRIDE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func after_each() -> void:
	for path: String in [TMP_SETTINGS, TMP_OVERRIDE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func test_level_method_mapping() -> void:
	assert_eq(GraphicsLevel.level_to_method(GraphicsLevel.Level.REGULAR), "gl_compatibility")
	assert_eq(GraphicsLevel.level_to_method(GraphicsLevel.Level.HIGH), "forward_plus")
	assert_eq(GraphicsLevel.method_to_level("forward_plus"), GraphicsLevel.Level.HIGH)
	assert_eq(GraphicsLevel.method_to_level("gl_compatibility"), GraphicsLevel.Level.REGULAR)
	assert_eq(GraphicsLevel.method_to_level("mobile"), GraphicsLevel.Level.REGULAR, "mobile is not HIGH")
	assert_eq(GraphicsLevel.method_to_level("dummy"), GraphicsLevel.Level.REGULAR)


func test_default_is_regular_and_sanitize() -> void:
	assert_eq(GraphicsLevel.DEFAULT_LEVEL, GraphicsLevel.Level.REGULAR, "old Intel iGPU default")
	assert_eq(GraphicsLevel.sanitize(-1), GraphicsLevel.Level.REGULAR)
	assert_eq(GraphicsLevel.sanitize(7), GraphicsLevel.Level.REGULAR)
	assert_eq(GraphicsLevel.sanitize(1), GraphicsLevel.Level.HIGH)
	assert_eq(GraphicsLevel.LEVEL_NAME_KEYS.size(), GraphicsLevel.LEVEL_COUNT)
	assert_eq(GraphicsLevel.LEVEL_IDS.size(), GraphicsLevel.LEVEL_COUNT)


func test_missing_settings_gives_default() -> void:
	assert_eq(GraphicsLevel.load_requested_level(TMP_SETTINGS), GraphicsLevel.DEFAULT_LEVEL)


func test_save_and_load_keeps_other_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "music", 0.4)
	cfg.set_value("graphics", "render_scale", 0.6)
	assert_eq(cfg.save(TMP_SETTINGS), OK)
	assert_eq(GraphicsLevel.save_requested_level(GraphicsLevel.Level.HIGH, TMP_SETTINGS), OK)
	assert_eq(GraphicsLevel.load_requested_level(TMP_SETTINGS), GraphicsLevel.Level.HIGH)
	var back: ConfigFile = ConfigFile.new()
	assert_eq(back.load(TMP_SETTINGS), OK)
	var music: float = back.get_value("audio", "music", 0.0)
	var render_scale: float = back.get_value("graphics", "render_scale", 0.0)
	assert_near(music, 0.4, 0.0001, "other section kept")
	assert_near(render_scale, 0.6, 0.0001, "other key kept")
	assert_eq(GraphicsLevel.save_requested_level(GraphicsLevel.Level.REGULAR, TMP_SETTINGS), OK)
	assert_eq(GraphicsLevel.load_requested_level(TMP_SETTINGS), GraphicsLevel.Level.REGULAR)


func test_level_saved_as_id_string_is_read() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value(GraphicsLevel.SETTINGS_SECTION, GraphicsLevel.SETTINGS_KEY_LEVEL, "high")
	assert_eq(cfg.save(TMP_SETTINGS), OK)
	assert_eq(GraphicsLevel.load_requested_level(TMP_SETTINGS), GraphicsLevel.Level.HIGH)
	cfg.set_value(GraphicsLevel.SETTINGS_SECTION, GraphicsLevel.SETTINGS_KEY_LEVEL, "ultra")
	assert_eq(cfg.save(TMP_SETTINGS), OK)
	assert_eq(GraphicsLevel.load_requested_level(TMP_SETTINGS), GraphicsLevel.DEFAULT_LEVEL, "unknown id")


func test_override_file_round_trip() -> void:
	assert_eq(GraphicsLevel.read_override_method(TMP_OVERRIDE), "", "no file yet")
	assert_eq(GraphicsLevel.write_override(GraphicsLevel.Level.HIGH, TMP_OVERRIDE), OK)
	assert_eq(GraphicsLevel.read_override_method(TMP_OVERRIDE), "forward_plus")
	assert_eq(GraphicsLevel.write_override(GraphicsLevel.Level.REGULAR, TMP_OVERRIDE), OK)
	assert_eq(GraphicsLevel.read_override_method(TMP_OVERRIDE), "gl_compatibility")
	assert_false(FileAccess.file_exists(TMP_OVERRIDE + ".tmp"), "temp file renamed away")
	var text: String = FileAccess.get_file_as_string(TMP_OVERRIDE)
	assert_true(text.begins_with("[rendering]"), "engine override format")
	assert_true(text.contains("renderer/rendering_method=\"gl_compatibility\""))


func test_fallback_rule() -> void:
	var high: int = GraphicsLevel.Level.HIGH
	var regular: int = GraphicsLevel.Level.REGULAR
	assert_true(GraphicsLevel.is_fallen_back(high, "gl_compatibility"), "HIGH asked, OpenGL running")
	assert_false(GraphicsLevel.is_fallen_back(high, "forward_plus"))
	assert_false(GraphicsLevel.is_fallen_back(regular, "gl_compatibility"))
	assert_false(GraphicsLevel.is_fallen_back(high, "dummy"), "headless is never a fallback")


func test_restart_rule() -> void:
	assert_true(GraphicsLevel.needs_restart(GraphicsLevel.Level.HIGH, "gl_compatibility"))
	assert_true(GraphicsLevel.needs_restart(GraphicsLevel.Level.REGULAR, "forward_plus"))
	assert_false(GraphicsLevel.needs_restart(GraphicsLevel.Level.REGULAR, "gl_compatibility"))
	assert_false(GraphicsLevel.needs_restart(GraphicsLevel.Level.HIGH, "forward_plus"))
	assert_false(GraphicsLevel.needs_restart(GraphicsLevel.Level.HIGH, "dummy"))


func test_apply_choice_writes_both_files() -> void:
	var result: Dictionary = GraphicsLevel.apply_choice(GraphicsLevel.Level.HIGH, TMP_SETTINGS, TMP_OVERRIDE)
	var saved: bool = result.get("saved", false)
	var written: bool = result.get("override_written", false)
	assert_true(saved, "settings saved")
	assert_true(written, "override written")
	assert_eq(GraphicsLevel.load_requested_level(TMP_SETTINGS), GraphicsLevel.Level.HIGH)
	assert_eq(GraphicsLevel.read_override_method(TMP_OVERRIDE), "forward_plus")


func test_sync_at_startup_repairs_override() -> void:
	assert_eq(GraphicsLevel.save_requested_level(GraphicsLevel.Level.REGULAR, TMP_SETTINGS), OK)
	assert_eq(GraphicsLevel.write_override(GraphicsLevel.Level.HIGH, TMP_OVERRIDE), OK)
	var state: Dictionary = GraphicsLevel.sync_at_startup(TMP_SETTINGS, TMP_OVERRIDE)
	assert_eq(GraphicsLevel.read_override_method(TMP_OVERRIDE), "gl_compatibility", "stale override fixed")
	var requested: int = state.get("requested", -1)
	var fallen_back: bool = state.get("fallen_back", true)
	assert_eq(requested, GraphicsLevel.Level.REGULAR)
	assert_true(state.has("running_method"))
	assert_false(fallen_back, "REGULAR never falls back")


func test_running_method_is_known() -> void:
	var method: String = GraphicsLevel.get_running_method()
	assert_true(method in ["gl_compatibility", "forward_plus", "mobile", "dummy"], "method %s" % method)
	assert_eq(GraphicsLevel.is_forward_plus_running(), method == "forward_plus")
	assert_eq(GraphicsLevel.get_method_display_name("forward_plus"), "Forward+")
	assert_eq(GraphicsLevel.get_method_display_name("gl_compatibility"), "Compatibility")


func test_rig_never_enables_high_effects_without_forward_plus() -> void:
	var rig: WorldEnvironmentRig = WorldEnvironmentRig.new()
	add_child(rig)
	rig.apply_high_features(true)
	if not GraphicsLevel.is_forward_plus_running():
		assert_false(rig.high_features, "HIGH effects stay off under Compatibility / headless")
		assert_false(rig.environment.ssr_enabled, "no SSR")
		assert_false(rig.environment.sdfgi_enabled, "no SDFGI")
		assert_false(rig.environment.volumetric_fog_enabled, "no volumetric fog")
		assert_false(rig.environment.ssao_enabled, "no SSAO")
		assert_eq(WorldEnvironmentRig.get_pool_light_count(), WorldEnvironmentRig.POOL_LIGHTS_REGULAR)
	rig.queue_free()

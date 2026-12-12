extends TestCase
## Sanity of core/constants.gd (quality presets, time, layers, buses).


func test_quality_arrays_have_one_value_per_level() -> void:
	var arrays: Dictionary = {
		"QUALITY_IDS": Constants.QUALITY_IDS, "QUALITY_NAME_KEYS": Constants.QUALITY_NAME_KEYS,
		"QUALITY_SCALE_3D": Constants.QUALITY_SCALE_3D,
		"QUALITY_SHADOW_DISTANCE_M": Constants.QUALITY_SHADOW_DISTANCE_M,
		"QUALITY_SHADOW_ATLAS_SIZE": Constants.QUALITY_SHADOW_ATLAS_SIZE,
		"QUALITY_VIEW_DISTANCE_M": Constants.QUALITY_VIEW_DISTANCE_M,
		"QUALITY_SMALL_DETAIL_DISTANCE_M": Constants.QUALITY_SMALL_DETAIL_DISTANCE_M,
		"QUALITY_FPS_CAP": Constants.QUALITY_FPS_CAP, "QUALITY_MSAA_3D": Constants.QUALITY_MSAA_3D,
		"QUALITY_PEDESTRIAN_CAP": Constants.QUALITY_PEDESTRIAN_CAP,
		"QUALITY_TRAFFIC_CAP": Constants.QUALITY_TRAFFIC_CAP,
		"QUALITY_OFFICER_FULL_SIM_CAP": Constants.QUALITY_OFFICER_FULL_SIM_CAP,
		"QUALITY_DRAW_CALL_BUDGET": Constants.QUALITY_DRAW_CALL_BUDGET,
		"QUALITY_TRIANGLE_BUDGET": Constants.QUALITY_TRIANGLE_BUDGET,
		"QUALITY_RAM_BUDGET_MB": Constants.QUALITY_RAM_BUDGET_MB,
		"QUALITY_RAIN_DENSITY": Constants.QUALITY_RAIN_DENSITY,
	}
	for array_name: String in arrays:
		var values: Array = arrays[array_name]
		assert_eq(values.size(), Constants.QUALITY_LEVEL_COUNT, array_name)


func test_presets_grow_from_low_to_high() -> void:
	var increasing: Array[String] = ["scale_3d", "shadow_distance_m", "shadow_atlas_size", "view_distance_m",
			"small_detail_distance_m", "fps_cap", "msaa_3d", "pedestrian_cap", "traffic_cap",
			"officer_full_sim_cap", "draw_call_budget", "triangle_budget", "ram_budget_mb", "rain_density"]
	for level: int in range(Constants.QUALITY_LOW, Constants.QUALITY_HIGH):
		var lower: Dictionary = Constants.get_quality_preset(level)
		var higher: Dictionary = Constants.get_quality_preset(level + 1)
		for key: String in increasing:
			var low_value: float = lower[key]
			var high_value: float = higher[key]
			assert_true(high_value >= low_value, "%s must not drop above level %d" % [key, level])


func test_preset_values_are_in_range() -> void:
	for level: int in Constants.QUALITY_LEVEL_COUNT:
		var preset: Dictionary = Constants.get_quality_preset(level)
		var scale: float = preset["scale_3d"]
		assert_true(scale >= Constants.RENDER_SCALE_MIN and scale <= Constants.RENDER_SCALE_MAX, "scale %f" % scale)
		var fps_cap: int = preset["fps_cap"]
		var traffic_cap: int = preset["traffic_cap"]
		var pedestrian_cap: int = preset["pedestrian_cap"]
		assert_true(fps_cap > 0, "fps cap")
		assert_true(traffic_cap >= Constants.STAGE0_TRAFFIC_CAR_COUNT, "stage-0 traffic fits")
		assert_true(pedestrian_cap >= Constants.STAGE0_PEDESTRIAN_COUNT, "stage-0 crowd fits")
	assert_eq(Constants.get_quality_preset(Constants.QUALITY_HIGH)["msaa_3d"], Viewport.MSAA_2X, "high MSAA")
	assert_true(Constants.is_valid_quality_level(Constants.QUALITY_DEFAULT), "default level")
	assert_false(Constants.is_valid_quality_level(Constants.QUALITY_LEVEL_COUNT), "level past the end")
	assert_eq(Constants.QUALITY_SCALE_3D[Constants.QUALITY_LOW], 0.6, "low scale is 60%")
	assert_eq(Constants.QUALITY_SCALE_3D[Constants.QUALITY_MEDIUM], 0.8, "medium scale is 80%")


func test_time_scale_matches_plan() -> void:
	assert_near(Constants.REAL_SECONDS_PER_GAME_HOUR, 120.0, 0.001, "one game hour = two real minutes")
	assert_near(Constants.DAY_LENGTH_REAL_MINUTES * 60.0 / Constants.HOURS_PER_DAY,
			Constants.REAL_SECONDS_PER_GAME_HOUR, 0.001, "48-minute day")


func test_physics_layer_bits_match_project_names() -> void:
	var expected: Dictionary = {
		Constants.PHYSICS_LAYER_WORLD: "world", Constants.PHYSICS_LAYER_VEHICLES: "vehicles",
		Constants.PHYSICS_LAYER_CHARACTERS: "characters", Constants.PHYSICS_LAYER_TRIGGERS: "triggers",
		Constants.PHYSICS_LAYER_CAMERA_BUBBLE: "camera_bubble",
	}
	for bit: int in expected:
		var layer_number: int = _bit_to_layer(bit)
		var setting: String = "layer_names/3d_physics/layer_%d" % layer_number
		assert_eq(ProjectSettings.get_setting(setting, ""), expected[bit], setting)


func test_audio_bus_names_are_unique() -> void:
	var names: Dictionary = {}
	for bus: StringName in Constants.AUDIO_BUS_NAMES:
		assert_false(names.has(bus), "bus %s listed twice" % bus)
		names[bus] = true
	assert_eq(names.size(), 11, "bus count")
	assert_eq(Constants.AUDIO_BUS_NAMES[0], Constants.BUS_MASTER, "Master first")


func _bit_to_layer(bit: int) -> int:
	var layer: int = 1
	var value: int = bit
	while value > 1:
		value >>= 1
		layer += 1
	return layer

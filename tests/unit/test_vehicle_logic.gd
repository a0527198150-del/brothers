extends TestCase
## Pure vehicle logic: torque curve, automatic gearbox, governor, speed-sensitive steering,
## engine-band cross-fade, light-bar patterns.


func test_torque_curve_interpolates() -> void:
	var dt: VehicleDrivetrain = VehicleDrivetrain.new(VehicleTuning.new())
	assert_near(dt.torque_at(800.0), 300.0, 0.01, "idle torque")
	assert_near(dt.torque_at(3500.0), 400.0, 0.01, "peak torque")
	assert_near(dt.torque_at(2750.0), 387.5, 0.01, "between points")
	assert_near(dt.torque_at(9000.0), 320.0, 0.01, "past the curve")


func test_gearbox_shifts_up_and_down() -> void:
	var tuning: VehicleTuning = VehicleTuning.new()
	var dt: VehicleDrivetrain = VehicleDrivetrain.new(tuning)
	var gears: Array[int] = []
	dt.gear_changed.connect(func(g: int) -> void: gears.append(g))
	var fast_mps: float = 72.0 / 3.6
	for i: int in 60:
		dt.update(1.0 / 60.0, fast_mps, 1.0, true)
	assert_eq(dt.gear, 2, "upshift above the shift rpm at 72 km/h")
	assert_true(gears.has(2), "gear_changed(2)")
	for i: int in 60:
		dt.update(1.0 / 60.0, 15.0 / 3.6, 0.0, true)
	assert_eq(dt.gear, 1, "downshift when slow")
	assert_true(dt.get_drive_force(1.0) > 0.0, "forward force")
	dt.set_reverse(true)
	assert_true(dt.get_drive_force(1.0) < 0.0, "reverse force")


func test_shift_cuts_drive_force() -> void:
	var dt: VehicleDrivetrain = VehicleDrivetrain.new(VehicleTuning.new())
	var full: float = dt.get_drive_force(1.0)
	dt.shift_timer = 0.1
	assert_true(dt.get_drive_force(1.0) < full * 0.5, "torque cut during a shift")


func test_governor_and_steering() -> void:
	var tuning: VehicleTuning = VehicleTuning.new()
	assert_near(VehicleDrivetrain.governor_factor(tuning, 100.0, false), 1.0, 0.001, "full force at 100")
	assert_near(VehicleDrivetrain.governor_factor(tuning, tuning.max_speed_kmh, false), 0.0, 0.001, "none at max")
	assert_near(VehicleDrivetrain.governor_factor(tuning, tuning.max_reverse_kmh, true), 0.0, 0.001, "reverse limit")
	var slow: float = VehicleDrivetrain.max_steer_for_speed(tuning, 0.0)
	var fast: float = VehicleDrivetrain.max_steer_for_speed(tuning, 150.0)
	assert_near(slow, tuning.max_steer_low_speed_rad, 0.001, "full lock when slow")
	assert_true(fast < slow * 0.3, "speed-sensitive steering (%.3f vs %.3f)" % [fast, slow])


func test_engine_band_weights() -> void:
	assert_eq(VehicleAudio.band_weights(500.0), [1.0, 0.0, 0.0, 0.0] as Array[float], "below idle")
	assert_eq(VehicleAudio.band_weights(7000.0), [0.0, 0.0, 0.0, 1.0] as Array[float], "above the top band")
	for rpm: float in [1000.0, 2500.0, 4000.0]:
		var w: Array[float] = VehicleAudio.band_weights(rpm)
		var power: float = 0.0
		for v: float in w:
			power += v * v
		assert_near(power, 1.0, 0.001, "equal-power cross-fade at %d rpm" % int(rpm))


func test_light_bar_patterns() -> void:
	var red_on: Vector4 = SirenLightPattern.levels(SirenLightPattern.Pattern.ALTERNATE_TRIPLE, 0.05)
	assert_true(red_on.x > 0.5 and red_on.z < 0.5, "red half first")
	var blue_on: Vector4 = SirenLightPattern.levels(SirenLightPattern.Pattern.ALTERNATE_TRIPLE, 0.45)
	assert_true(blue_on.z > 0.5 and blue_on.x < 0.5, "then blue")
	var wig: Vector4 = SirenLightPattern.levels(SirenLightPattern.Pattern.WIG_WAG, 0.05)
	assert_true(wig.x > 0.5 and wig.w > 0.5, "wig-wag lights red A and blue B together")
	var reduced: Vector4 = SirenLightPattern.levels(SirenLightPattern.Pattern.ALTERNATE_TRIPLE, 0.05, true)
	assert_true(reduced.x <= SirenLightPattern.REDUCED_MAX_LEVEL, "reduced flashing is dimmer")
	assert_eq(SirenLightPattern.pattern_for_tone(2), SirenLightPattern.Pattern.WIG_WAG, "yelp pattern")
	var lit_frames: int = 0
	for i: int in 80:
		var l: Vector4 = SirenLightPattern.levels(SirenLightPattern.Pattern.ALTERNATE_TRIPLE, float(i) * 0.01)
		if l.x > 0.5 or l.z > 0.5:
			lit_frames += 1
	assert_true(lit_frames > 30 and lit_frames < 60, "flashes, not steady (%d of 80)" % lit_frames)

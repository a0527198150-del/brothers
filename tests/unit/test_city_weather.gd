extends TestCase
## Weather by partA: five states with the table every three game hours, fog only from 04:00 to 10:00, storms of at most six
## hours, 90-second blends, roads that dry in one game hour, grip per surface, fewer people and less sight in bad weather.

const TW: GDScript = preload("res://autoload/time_weather.gd")

var _saved: Dictionary = {}


func before_each() -> void:
	_saved = {"hour": TimeWeather.hour, "auto": TimeWeather.auto_weather}
	TimeWeather.auto_weather = false
	TimeWeather.release_weather()
	TimeWeather.set_weather(TW.Weather.CLEAR, 0.0)
	TimeWeather.set_wetness_immediate(0.0)


func after_each() -> void:
	TimeWeather.release_weather()
	TimeWeather.set_weather(TW.Weather.CLEAR, 0.0)
	TimeWeather.set_wetness_immediate(0.0)
	TimeWeather.hour = _saved["hour"]
	TimeWeather.auto_weather = _saved["auto"]


func test_transition_table() -> void:
	assert_eq(TW.TRANSITIONS.size(), 5, "five states")
	for row: Array in TW.TRANSITIONS:
		var sum: int = 0
		for v: int in row:
			sum += v
		assert_eq(sum, 100, "each row is 100 percent")
	for state: int in 5:
		var seen: Dictionary = {}
		for roll: int in 100:
			seen[TW.pick_next_weather(state, float(roll) + 0.5, 6.0)] = true
		for next: int in 5:
			assert_eq(seen.has(next), int(TW.TRANSITIONS[state][next]) > 0, "from %d to %d at six in the morning" % [state, next])


func test_fog_only_in_the_early_morning_and_storm_limit() -> void:
	for state: int in 5:
		for roll: int in 100:
			for hour: float in [0.0, 3.0, 9.5, 12.0, 18.0, 22.0]:
				if TW.pick_next_weather(state, float(roll) + 0.5, hour) == TW.Weather.FOG:
					fail("fog picked at %.1f" % hour)
					return
			if TW.pick_next_weather(state, float(roll) + 0.5, 15.0, TW.STORM_MAX_HOURS) == TW.Weather.STORM:
				fail("a storm longer than six hours")
				return
	assert_true(true)


func test_weather_changes_every_three_hours_and_fog_lifts_by_ten() -> void:
	TimeWeather.auto_weather = true
	TimeWeather.hour = 6.0
	TimeWeather.release_weather()
	TimeWeather.set_weather(TW.Weather.FOG, 0.0)
	var picks: Array[float] = []
	var on_change: Callable = func(_s: int) -> void: picks.append(TimeWeather.hour)
	TimeWeather.weather_state_changed.connect(on_change)
	while TimeWeather.hour < 10.2:
		TimeWeather.advance_time(6.0)
		TimeWeather.update_weather(6.0)
		if TimeWeather.hour >= 10.0:
			assert_true(TimeWeather.get_weather() != TW.Weather.FOG, "no fog at %.1f" % TimeWeather.hour)
			assert_near(TimeWeather.fog_amount, 0.0, 0.15, "it has lifted")
	TimeWeather.weather_state_changed.disconnect(on_change)
	assert_true(picks.size() > 0, "the weather changed")


func test_hold_weather_for_a_mission() -> void:
	TimeWeather.auto_weather = true
	TimeWeather.hold_weather(TW.Weather.STORM, 0.0)
	assert_eq(TimeWeather.get_weather(), TW.Weather.STORM)
	assert_true(TimeWeather.rain_enabled, "a storm is rain too")
	for k: int in 24:
		TimeWeather.advance_time(Constants.REAL_SECONDS_PER_GAME_HOUR)
	assert_eq(TimeWeather.get_weather(), TW.Weather.STORM, "held through a whole day")
	TimeWeather.release_weather()
	assert_false(TimeWeather.is_weather_held())


func test_blend_and_drying() -> void:
	TimeWeather.set_weather(TW.Weather.RAIN)
	TimeWeather.update_weather(TW.BLEND_SECONDS * 0.5)
	assert_near(TimeWeather.rain_intensity, 0.5, 0.05, "half way after 45 s")
	TimeWeather.update_weather(TW.BLEND_SECONDS * 0.55)
	assert_near(TimeWeather.rain_intensity, 1.0, 0.001, "full rain after 90 s")
	TimeWeather.set_wetness_immediate(1.0)
	TimeWeather.set_weather(TW.Weather.CLEAR, 0.0)
	TimeWeather.update_weather(Constants.REAL_SECONDS_PER_GAME_HOUR * 0.5)
	assert_near(TimeWeather.wetness, 0.5, 0.02, "half dry after half a game hour")
	TimeWeather.update_weather(Constants.REAL_SECONDS_PER_GAME_HOUR * 0.5)
	assert_near(TimeWeather.wetness, 0.0, 0.02, "dry after one game hour")


func test_grip_per_surface() -> void:
	var dry: float = TimeWeather.get_grip_factor(&"asphalt")
	assert_near(dry, 1.0, 0.001, "dry asphalt")
	assert_true(TimeWeather.get_grip_factor(&"old_asphalt") <= dry)
	assert_true(TimeWeather.get_grip_factor(&"cobble") < dry)
	assert_true(TimeWeather.get_grip_factor(&"gravel") < TimeWeather.get_grip_factor(&"cobble"))
	TimeWeather.set_wetness_immediate(1.0)
	for s: StringName in [&"asphalt", &"old_asphalt", &"cobble", &"gravel", &"dirt", &"rail"]:
		var wet: float = TimeWeather.get_grip_factor(s)
		assert_true(wet < 1.0 and wet > 0.2, "%s wet: %.2f" % [s, wet])
	assert_true(TimeWeather.get_grip_factor(&"asphalt", true) < TimeWeather.get_grip_factor(&"asphalt"), "puddles are slippery")
	assert_true(TimeWeather.get_grip_factor(&"rail") < TimeWeather.get_grip_factor(&"asphalt"), "wet rails too")
	var rain: float = TimeWeather.get_grip_factor(&"asphalt")
	TimeWeather.set_weather(TW.Weather.STORM, 0.0)
	assert_true(TimeWeather.get_grip_factor(&"asphalt") < rain, "a storm is worse than rain")


func test_sight_and_people() -> void:
	var clear: float = TimeWeather.get_visibility_m()
	TimeWeather.set_weather(TW.Weather.FOG, 0.0)
	var fog: float = TimeWeather.get_visibility_m()
	assert_true(fog < clear * 0.5, "fog: %.0f m" % fog)
	assert_true(TimeWeather.get_visibility_m(true) < fog, "thicker in the harbour")
	assert_true(TimeWeather.get_pedestrian_factor() < 1.0)
	TimeWeather.set_weather(TW.Weather.STORM, 0.0)
	assert_true(TimeWeather.get_pedestrian_factor() <= 0.25, "nearly nobody out in a storm")
	assert_near(TimeWeather.storm_amount, 1.0, 0.001)
	assert_near(TimeWeather.wind_strength, 1.0, 0.001)

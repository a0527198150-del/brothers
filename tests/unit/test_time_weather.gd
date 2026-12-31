extends TestCase
## TimeWeather: clock speed, pause, midnight, day/night toggle, weather easing, shader globals.

var _saved_state: Dictionary = {}
var _saved_paused: bool = false
var _hours_seen: Array[int] = []


func before_each() -> void:
	_saved_state = TimeWeather.get_state()
	_saved_paused = TimeWeather.clock_paused
	TimeWeather.set_clock_paused(true)
	_hours_seen.clear()


func after_each() -> void:
	TimeWeather.apply_state(_saved_state)
	TimeWeather.set_clock_paused(_saved_paused)


func test_one_game_hour_takes_two_real_minutes() -> void:
	TimeWeather.set_hour(10.0)
	TimeWeather.advance_time(Constants.REAL_SECONDS_PER_GAME_HOUR)
	assert_near(TimeWeather.hour, 11.0, 0.0001, "hour after 120 s")
	assert_eq(TimeWeather.get_time_string(), "11:00", "clock text")


func test_paused_clock_does_not_move_in_process() -> void:
	TimeWeather.set_hour(9.5)
	await TimeWeather.get_tree().process_frame
	await TimeWeather.get_tree().process_frame
	assert_near(TimeWeather.hour, 9.5, 0.0001, "paused clock")


func test_midnight_wraps_and_counts_a_day() -> void:
	var day_before: int = TimeWeather.day
	TimeWeather.set_hour(23.5)
	TimeWeather.advance_time(Constants.REAL_SECONDS_PER_GAME_HOUR)
	assert_near(TimeWeather.hour, 0.5, 0.0001, "hour after midnight")
	assert_eq(TimeWeather.day, day_before + 1, "day counter")


func test_hour_changed_signal() -> void:
	TimeWeather.set_hour(14.9)
	TimeWeather.hour_changed.connect(_on_hour_changed)
	TimeWeather.advance_time(Constants.REAL_SECONDS_PER_GAME_HOUR * 0.2)
	TimeWeather.hour_changed.disconnect(_on_hour_changed)
	assert_eq(_hours_seen, [15] as Array[int], "hour_changed when 15:00 starts")


func test_night_toggle() -> void:
	TimeWeather.set_night(true)
	assert_true(TimeWeather.is_night, "night after set_night(true)")
	assert_near(TimeWeather.hour, Constants.NIGHT_TOGGLE_HOUR, 0.0001, "night hour")
	assert_near(TimeWeather.night_factor, 1.0, 0.0001, "full night")
	assert_false(TimeWeather.toggle_night(), "toggle back to day")
	assert_near(TimeWeather.hour, Constants.DAY_TOGGLE_HOUR, 0.0001, "day hour")
	assert_near(TimeWeather.night_factor, 0.0, 0.0001, "full day")


func test_rain_wets_the_road_slowly() -> void:
	# A test before this one may have left clouds, and after rain the clouds come back.
	TimeWeather.set_weather(TimeWeather.Weather.CLEAR, 0.0)
	TimeWeather.set_wetness_immediate(0.0)
	TimeWeather.set_rain(true)
	assert_near(TimeWeather.wetness, 0.0, 0.0001, "not wet at once")
	TimeWeather.update_weather(Constants.WETNESS_WET_SECONDS * 0.5)
	assert_near(TimeWeather.wetness, 0.5, 0.0001, "half wet after half the time")
	TimeWeather.update_weather(Constants.WETNESS_WET_SECONDS)
	assert_near(TimeWeather.wetness, 1.0, 0.0001, "fully wet")
	TimeWeather.set_rain(false)
	TimeWeather.update_weather(Constants.WETNESS_DRY_SECONDS * 0.25)
	assert_near(TimeWeather.wetness, 0.75, 0.0001, "drying")
	assert_eq(TimeWeather.get_weather_id(), &"clear", "weather id")


func test_shader_globals_are_registered() -> void:
	var names: PackedStringArray = PackedStringArray()
	for param: StringName in RenderingServer.global_shader_parameter_get_list():
		names.append(String(param))
	for param: StringName in TimeWeather.SHADER_GLOBALS:
		assert_true(names.has(String(param)), "global shader parameter %s" % param)


func _on_hour_changed(new_hour: int) -> void:
	_hours_seen.append(new_hour)

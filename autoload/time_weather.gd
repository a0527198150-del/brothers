extends Node
## TimeWeather (autoload): the game clock (one game hour = 2 real minutes, one day = 48 real minutes),
## day/night, rain and fog, and the global shader parameters that shaders read.
## No world nodes here: the world (sun, sky, rain particles, fog in the Environment) reads hour,
## night_factor, rain_intensity, fog_amount and wetness from this node or from the shader globals.
##
## Shader globals (declared in project.godot [shader_globals], all float 0..1):
##   wetness        – road/sidewalk wetness; rises while raining, dries slowly afterwards.
##   night_factor   – 0 = full day, 1 = full night (smooth over dawn and dusk). Use for window/lamp emission.
##   rain_intensity – current rain amount (eased in/out).
##   wind_strength  – 0 now; storms come in stage 4.
## In a shader: `global uniform float wetness;`

signal hour_changed(hour: int)
## Emitted once per game minute while the clock runs, and after every jump (set_hour / set_night).
signal time_changed(hour: float)
signal day_changed(day: int)
signal night_started
signal day_started
signal weather_changed(rain_enabled: bool, fog_enabled: bool)
signal clock_paused_changed(paused: bool)

const GLOBAL_WETNESS: StringName = &"wetness"
const GLOBAL_NIGHT_FACTOR: StringName = &"night_factor"
const GLOBAL_RAIN_INTENSITY: StringName = &"rain_intensity"
const GLOBAL_WIND_STRENGTH: StringName = &"wind_strength"
const SHADER_GLOBALS: Array[StringName] = [
	GLOBAL_WETNESS, GLOBAL_NIGHT_FACTOR, GLOBAL_RAIN_INTENSITY, GLOBAL_WIND_STRENGTH,
]

## Current game hour, 0.0 <= hour < 24.0.
var hour: float = Constants.START_HOUR
var day: int = Constants.START_DAY
## Freezes the clock (weather easing keeps running). The tree pause also stops this node.
var clock_paused: bool = false
## Debug multiplier for the clock speed (1.0 = normal).
var time_scale: float = 1.0
var rain_enabled: bool = false
var fog_enabled: bool = false
## Eased 0..1 values the world and shaders read.
var rain_intensity: float = 0.0
var fog_amount: float = 0.0
var wetness: float = 0.0
var wind_strength: float = 0.0
var night_factor: float = 0.0
var is_night: bool = false

var _last_whole_hour: int = -1
var _last_minute: int = -1
var _shader_timer: float = 0.0
var _pushed_values: Dictionary = {}


func _ready() -> void:
	night_factor = compute_night_factor(hour)
	is_night = night_factor >= 0.5
	_last_whole_hour = int(hour)
	_last_minute = get_minute_of_day()
	push_shader_globals(true)


func _process(delta: float) -> void:
	if not clock_paused:
		advance_time(delta * time_scale)
	update_weather(delta)
	_shader_timer += delta
	if _shader_timer >= Constants.SHADER_GLOBALS_UPDATE_INTERVAL_S:
		_shader_timer = 0.0
		push_shader_globals(false)


## Moves the clock forward by [param real_seconds] of real time (120 real seconds = one game hour).
func advance_time(real_seconds: float) -> void:
	if real_seconds <= 0.0:
		return
	var new_hour: float = hour + real_seconds / Constants.REAL_SECONDS_PER_GAME_HOUR
	while new_hour >= Constants.HOURS_PER_DAY:
		new_hour -= Constants.HOURS_PER_DAY
		day += 1
		day_changed.emit(day)
	_set_hour_internal(new_hour, false)


## Jumps the clock to [param new_hour] (wrapped into 0..24). Emits time_changed and hour_changed.
func set_hour(new_hour: float) -> void:
	_set_hour_internal(fposmod(new_hour, Constants.HOURS_PER_DAY), true)
	push_shader_globals(true)


## Stage-0 toggle: night jumps to 22:00, day to 12:00 (Constants.NIGHT_TOGGLE_HOUR / DAY_TOGGLE_HOUR).
func set_night(enabled: bool) -> void:
	set_hour(Constants.NIGHT_TOGGLE_HOUR if enabled else Constants.DAY_TOGGLE_HOUR)


## Flips between day and night and returns true if it is night now.
func toggle_night() -> bool:
	set_night(not is_night)
	return is_night


## Freezes or resumes the game clock.
func set_clock_paused(paused: bool) -> void:
	if paused == clock_paused:
		return
	clock_paused = paused
	clock_paused_changed.emit(paused)


## Turns rain on or off. With [param immediate] the rain amount (not the road wetness) jumps at once.
func set_rain(enabled: bool, immediate: bool = false) -> void:
	var changed: bool = enabled != rain_enabled
	rain_enabled = enabled
	if immediate:
		rain_intensity = 1.0 if enabled else 0.0
	if changed:
		weather_changed.emit(rain_enabled, fog_enabled)


## Turns fog on or off. With [param immediate] fog_amount jumps at once.
func set_fog(enabled: bool, immediate: bool = false) -> void:
	var changed: bool = enabled != fog_enabled
	fog_enabled = enabled
	if immediate:
		fog_amount = 1.0 if enabled else 0.0
	if changed:
		weather_changed.emit(rain_enabled, fog_enabled)


## Sets road wetness directly (0..1), e.g. for a benchmark that starts on a wet road.
func set_wetness_immediate(value: float) -> void:
	wetness = clampf(value, 0.0, 1.0)
	push_shader_globals(true)


## Eases rain_intensity, fog_amount and wetness toward their targets. Called every frame by _process.
func update_weather(delta: float) -> void:
	var rain_target: float = 1.0 if rain_enabled else 0.0
	rain_intensity = move_toward(rain_intensity, rain_target, delta / Constants.RAIN_FADE_SECONDS)
	var fog_target: float = 1.0 if fog_enabled else 0.0
	fog_amount = move_toward(fog_amount, fog_target, delta / Constants.FOG_FADE_SECONDS)
	if rain_enabled:
		wetness = move_toward(wetness, 1.0, delta / Constants.WETNESS_WET_SECONDS)
	else:
		wetness = move_toward(wetness, 0.0, delta / Constants.WETNESS_DRY_SECONDS)


## Sends the shader globals to the RenderingServer. Without [param force] only values that changed.
func push_shader_globals(force: bool) -> void:
	var values: Dictionary = {
		GLOBAL_WETNESS: wetness,
		GLOBAL_NIGHT_FACTOR: night_factor,
		GLOBAL_RAIN_INTENSITY: rain_intensity,
		GLOBAL_WIND_STRENGTH: wind_strength,
	}
	for param: StringName in SHADER_GLOBALS:
		var value: float = values[param]
		var last: float = _pushed_values.get(param, -1.0)
		if force or absf(value - last) > Constants.SHADER_GLOBAL_EPSILON:
			RenderingServer.global_shader_parameter_set(param, value)
			_pushed_values[param] = value


## 0.0 = full day, 1.0 = full night for any [param at_hour], smooth over dawn and dusk.
static func compute_night_factor(at_hour: float) -> float:
	if at_hour < Constants.DAWN_START_HOUR or at_hour >= Constants.DUSK_END_HOUR:
		return 1.0
	if at_hour < Constants.DAWN_END_HOUR:
		return 1.0 - smoothstep(Constants.DAWN_START_HOUR, Constants.DAWN_END_HOUR, at_hour)
	if at_hour < Constants.DUSK_START_HOUR:
		return 0.0
	return smoothstep(Constants.DUSK_START_HOUR, Constants.DUSK_END_HOUR, at_hour)


## 1.0 = full daylight, 0.0 = night.
func get_daylight() -> float:
	return 1.0 - night_factor


## Sun elevation in degrees: 0 at sunrise/sunset (middle of dawn/dusk), max at midday, negative at night.
func get_sun_elevation_degrees() -> float:
	var sunrise: float = (Constants.DAWN_START_HOUR + Constants.DAWN_END_HOUR) * 0.5
	var sunset: float = (Constants.DUSK_START_HOUR + Constants.DUSK_END_HOUR) * 0.5
	var day_span: float = sunset - sunrise
	if hour >= sunrise and hour <= sunset:
		return Constants.SUN_MAX_ELEVATION_DEG * sin(PI * (hour - sunrise) / day_span)
	var night_span: float = Constants.HOURS_PER_DAY - day_span
	var since_sunset: float = fposmod(hour - sunset, Constants.HOURS_PER_DAY)
	return -Constants.SUN_MAX_ELEVATION_DEG * sin(PI * since_sunset / night_span)


## True while kids may be outside (between Constants.KIDS_FIRST_HOUR and KIDS_CURFEW_HOUR).
func are_kids_outside() -> bool:
	return hour >= Constants.KIDS_FIRST_HOUR and hour < Constants.KIDS_CURFEW_HOUR


## Minutes since midnight (0..1439), as stored in saves.
func get_minute_of_day() -> int:
	return int(hour * Constants.MINUTES_PER_HOUR)


## Clock text "HH:MM" with Latin digits (for camera overlays and reports).
func get_time_string() -> String:
	var minute_of_day: int = get_minute_of_day()
	var minutes_per_hour: int = int(Constants.MINUTES_PER_HOUR)
	var hours: int = floori(float(minute_of_day) / Constants.MINUTES_PER_HOUR)
	return "%02d:%02d" % [hours, minute_of_day % minutes_per_hour]


## &"clear", &"rain", &"fog" or &"rain_fog" (save files and reports).
func get_weather_id() -> StringName:
	if rain_enabled and fog_enabled:
		return &"rain_fog"
	if rain_enabled:
		return &"rain"
	if fog_enabled:
		return &"fog"
	return &"clear"


## Clock and weather state for SaveSystem.
func get_state() -> Dictionary:
	return {
		"day": day,
		"minute_of_day": get_minute_of_day(),
		"rain": rain_enabled,
		"fog": fog_enabled,
		"wetness": wetness,
	}


## Restores what get_state() returned.
func apply_state(state: Dictionary) -> void:
	var saved_day: int = state.get("day", Constants.START_DAY)
	var saved_rain: bool = state.get("rain", false)
	var saved_fog: bool = state.get("fog", false)
	var saved_wetness: float = state.get("wetness", 0.0)
	var saved_minute: int = state.get("minute_of_day", 0)
	day = saved_day
	set_rain(saved_rain, true)
	set_fog(saved_fog, true)
	wetness = clampf(saved_wetness, 0.0, 1.0)
	set_hour(float(saved_minute) / Constants.MINUTES_PER_HOUR)


func _set_hour_internal(new_hour: float, jumped: bool) -> void:
	hour = new_hour
	var new_factor: float = compute_night_factor(hour)
	night_factor = new_factor
	var night_now: bool = new_factor >= 0.5
	if night_now != is_night:
		is_night = night_now
		if is_night:
			night_started.emit()
		else:
			day_started.emit()
	var whole_hour: int = int(hour)
	var minute: int = get_minute_of_day()
	if jumped or minute != _last_minute:
		_last_minute = minute
		time_changed.emit(hour)
	if jumped or whole_hour != _last_whole_hour:
		_last_whole_hour = whole_hour
		hour_changed.emit(whole_hour)

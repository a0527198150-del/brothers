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
##   wind_strength  – 0.1 on a calm day .. 1 in a storm (trees, rain, waves).
## In a shader: `global uniform float wetness;`
##
## Weather (partA): five states. With auto_weather on (GameWorld) a new state is picked every three game hours from
## TRANSITIONS and blends in over 90 seconds; fog only comes with a pick between 04:00 and 09:00 and is gone by 10:00, a
## storm lasts six hours at most. Missions set the weather with hold_weather() / release_weather().
## Driving: get_grip_factor(surface). Seeing: get_visibility_m(harbour). People in the street: get_pedestrian_factor().

signal hour_changed(hour: int)
## Emitted once per game minute while the clock runs, and after every jump (set_hour / set_night).
signal time_changed(hour: float)
signal day_changed(day: int)
signal night_started
signal day_started
signal weather_changed(rain_enabled: bool, fog_enabled: bool)
signal clock_paused_changed(paused: bool)
## The weather state (Weather) changed; the look follows over the next 90 seconds.
signal weather_state_changed(state: int)

enum Weather { CLEAR, CLOUDY, RAIN, FOG, STORM }

const WEATHER_IDS: Array[StringName] = [&"clear", &"cloudy", &"rain", &"fog", &"storm"]
## Chance of the next state (columns) after the state now (rows), in percent.
const TRANSITIONS: Array[Array] = [
	[60, 30, 5, 5, 0],
	[30, 35, 25, 5, 5],
	[10, 40, 35, 0, 15],
	[40, 40, 0, 20, 0],
	[0, 15, 60, 0, 25],
]
const PICK_EVERY_HOURS: float = 3.0
const BLEND_SECONDS: float = 90.0
const FOG_FROM_HOUR: float = 4.0
const FOG_LAST_PICK_HOUR: float = 9.0
const FOG_GONE_HOUR: float = 10.0
const STORM_MAX_HOURS: float = 6.0
## Per state: how much of the sky is covered, wind, people in the street, how far one sees (m).
const CLOUDS: Array[float] = [0.0, 0.65, 1.0, 0.9, 1.0]
const WIND: Array[float] = [0.12, 0.25, 0.4, 0.05, 1.0]
const PEDESTRIANS: Array[float] = [1.0, 0.9, 0.5, 0.7, 0.2]
const VISIBILITY_M: Array[float] = [500.0, 500.0, 300.0, 150.0, 150.0]
const FOG_HARBOR_VISIBILITY_M: float = 70.0
## Tyre grip per surface (CityRoads.get_surface): dry, wet.
const GRIP: Dictionary[StringName, Vector2] = {
	&"asphalt": Vector2(1.0, 0.8), &"old_asphalt": Vector2(0.95, 0.76), &"cobble": Vector2(0.85, 0.68), &"gravel": Vector2(0.7, 0.6),
	&"dirt": Vector2(0.65, 0.45), &"rail": Vector2(0.9, 0.68), &"sidewalk": Vector2(1.0, 0.8), &"grass": Vector2(0.62, 0.45),
	&"concrete": Vector2(1.0, 0.8)}
const GRIP_FOG: float = 0.95
## In a storm wet grip drops from 0.8 to 0.7.
const GRIP_STORM: float = 0.875
const GRIP_PUDDLE: float = 0.6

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
var wind_strength: float = 0.12
var cloud_amount: float = 0.0
var storm_amount: float = 0.0
var night_factor: float = 0.0
var is_night: bool = false
## Picks new weather by itself every PICK_EVERY_HOURS (GameWorld turns it on).
var auto_weather: bool = false

var _cloudy: bool = false
var _storm: bool = false
var _held: bool = false
var _hours_to_pick: float = PICK_EVERY_HOURS
var _storm_hours: float = 0.0
## Seconds a full change of the look takes now (long for picked weather, short for the switches).
var _blend_s: float = 0.0
var _weather_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_whole_hour: int = -1
var _last_minute: int = -1
var _shader_timer: float = 0.0
var _pushed_values: Dictionary = {}


func _ready() -> void:
	_weather_rng.randomize()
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
	_weather_clock(real_seconds / Constants.REAL_SECONDS_PER_GAME_HOUR, false)


## Jumps the clock to [param new_hour] (wrapped into 0..24). Emits time_changed and hour_changed.
func set_hour(new_hour: float) -> void:
	var jumped_h: float = fposmod(new_hour - hour, Constants.HOURS_PER_DAY)
	_set_hour_internal(fposmod(new_hour, Constants.HOURS_PER_DAY), true)
	_weather_clock(jumped_h, true)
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
	var before: int = get_weather()
	var changed: bool = enabled != rain_enabled
	rain_enabled = enabled
	_blend_s = 0.0
	if not enabled:
		_storm = false
	if immediate:
		rain_intensity = 1.0 if enabled else 0.0
		_jump_look()
	_weather_done(before, changed)


## Turns fog on or off. With [param immediate] fog_amount jumps at once.
func set_fog(enabled: bool, immediate: bool = false) -> void:
	var before: int = get_weather()
	var changed: bool = enabled != fog_enabled
	fog_enabled = enabled
	_blend_s = 0.0
	if immediate:
		fog_amount = 1.0 if enabled else 0.0
		_jump_look()
	_weather_done(before, changed)


## The weather state (Weather).
func get_weather() -> int:
	if _storm:
		return Weather.STORM
	if rain_enabled:
		return Weather.RAIN
	if fog_enabled:
		return Weather.FOG
	return Weather.CLOUDY if _cloudy else Weather.CLEAR


## Changes the weather to [param state]; it blends in over [param blend_s] seconds (0 = at once).
func set_weather(state: int, blend_s: float = BLEND_SECONDS) -> void:
	var before: int = get_weather()
	var rain_before: bool = rain_enabled
	var fog_before: bool = fog_enabled
	_storm = state == Weather.STORM
	rain_enabled = state == Weather.RAIN or _storm
	fog_enabled = state == Weather.FOG
	_cloudy = state == Weather.CLOUDY
	if before != Weather.STORM:
		_storm_hours = 0.0
	_blend_s = maxf(blend_s, 0.0)
	if blend_s <= 0.0:
		rain_intensity = 1.0 if rain_enabled else 0.0
		fog_amount = 1.0 if fog_enabled else 0.0
		_jump_look()
	_weather_done(before, rain_before != rain_enabled or fog_before != fog_enabled)


## Missions: this weather stays until release_weather().
func hold_weather(state: int, blend_s: float = BLEND_SECONDS) -> void:
	_held = true
	set_weather(state, blend_s)


func release_weather() -> void:
	_held = false
	_hours_to_pick = PICK_EVERY_HOURS


func is_weather_held() -> bool:
	return _held


## The next state after [param state] when the pick [param roll] (0..100) falls at [param at_hour].
static func pick_next_weather(state: int, roll: float, at_hour: float, storm_hours: float = 0.0) -> int:
	var row: Array = TRANSITIONS[clampi(state, 0, TRANSITIONS.size() - 1)]
	var next: int = row.size() - 1
	var sum: float = 0.0
	for i: int in row.size():
		sum += float(int(row[i]))
		if roll < sum:
			next = i
			break
	if next == Weather.FOG and (at_hour < FOG_FROM_HOUR or at_hour >= FOG_LAST_PICK_HOUR):
		next = Weather.CLOUDY
	if next == Weather.STORM and storm_hours >= STORM_MAX_HOURS - 0.01:
		next = Weather.RAIN
	return next


func _weather_clock(hours: float, jumped: bool) -> void:
	if get_weather() == Weather.STORM:
		_storm_hours += hours
	if not auto_weather or _held or hours <= 0.0:
		return
	_hours_to_pick -= hours
	var blend: float = 0.0 if jumped and hours >= 1.0 else BLEND_SECONDS
	if _hours_to_pick <= 0.0:
		_hours_to_pick = fposmod(_hours_to_pick, PICK_EVERY_HOURS)
		if _hours_to_pick <= 0.0:
			_hours_to_pick = PICK_EVERY_HOURS
		set_weather(pick_next_weather(get_weather(), _weather_rng.randf() * 100.0, hour, _storm_hours), blend)
	elif get_weather() == Weather.FOG and hour + BLEND_SECONDS / Constants.REAL_SECONDS_PER_GAME_HOUR >= FOG_GONE_HOUR:
		set_weather(Weather.CLOUDY, blend)


func _jump_look() -> void:
	var state: int = get_weather()
	cloud_amount = CLOUDS[state]
	wind_strength = WIND[state]
	storm_amount = 1.0 if state == Weather.STORM else 0.0


func _weather_done(before: int, flags_changed: bool) -> void:
	if flags_changed:
		weather_changed.emit(rain_enabled, fog_enabled)
	if get_weather() != before:
		weather_state_changed.emit(get_weather())


## Tyre grip 0..1 on [param surface] (CityRoads.get_surface()) in the weather now: dry and wet values blend with the
## wetness of the road, so grip comes back slowly after the rain. [param puddle] = the wheel is in a puddle.
func get_grip_factor(surface: StringName = &"asphalt", puddle: bool = false) -> float:
	var g: Vector2 = GRIP.get(surface, GRIP[&"asphalt"])
	var out: float = lerpf(g.x, g.y, wetness)
	if puddle and wetness > 0.4:
		out = minf(out, GRIP_PUDDLE)
	out *= lerpf(1.0, GRIP_FOG, fog_amount)
	return out * lerpf(1.0, GRIP_STORM, storm_amount)


## How far one sees now (m); [param harbor]: in the harbour and over the river, where fog is thick.
func get_visibility_m(harbor: bool = false) -> float:
	var fog_m: float = FOG_HARBOR_VISIBILITY_M if harbor else VISIBILITY_M[Weather.FOG]
	var v: float = lerpf(VISIBILITY_M[Weather.CLEAR], VISIBILITY_M[Weather.RAIN], rain_intensity)
	v = lerpf(v, VISIBILITY_M[Weather.STORM], storm_amount)
	return lerpf(v, fog_m, fog_amount)


## Share of the usual people in the street.
func get_pedestrian_factor() -> float:
	return PEDESTRIANS[get_weather()]


## Sets road wetness directly (0..1), e.g. for a benchmark that starts on a wet road.
func set_wetness_immediate(value: float) -> void:
	wetness = clampf(value, 0.0, 1.0)
	push_shader_globals(true)


## Eases rain_intensity, fog_amount and wetness toward their targets. Called every frame by _process.
func update_weather(delta: float) -> void:
	var rain_target: float = 1.0 if rain_enabled else 0.0
	rain_intensity = move_toward(rain_intensity, rain_target, delta / maxf(_blend_s, Constants.RAIN_FADE_SECONDS))
	var fog_target: float = 1.0 if fog_enabled else 0.0
	fog_amount = move_toward(fog_amount, fog_target, delta / maxf(_blend_s, Constants.FOG_FADE_SECONDS))
	var state: int = get_weather()
	var look: float = delta / maxf(_blend_s, Constants.RAIN_FADE_SECONDS)
	cloud_amount = move_toward(cloud_amount, CLOUDS[state], look)
	wind_strength = move_toward(wind_strength, WIND[state], look)
	storm_amount = move_toward(storm_amount, 1.0 if state == Weather.STORM else 0.0, look)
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


## &"clear", &"cloudy", &"rain", &"fog", &"storm" or &"rain_fog" (save files and reports).
func get_weather_id() -> StringName:
	if rain_enabled and fog_enabled:
		return &"rain_fog"
	return WEATHER_IDS[get_weather()]


## Clock and weather state for SaveSystem.
func get_state() -> Dictionary:
	return {
		"day": day,
		"minute_of_day": get_minute_of_day(),
		"rain": rain_enabled,
		"fog": fog_enabled,
		"wetness": wetness,
		"weather": String(WEATHER_IDS[get_weather()]),
		"weather_hours_left": _hours_to_pick,
		"storm_hours": _storm_hours,
	}


## Restores what get_state() returned.
func apply_state(state: Dictionary) -> void:
	var saved_day: int = state.get("day", Constants.START_DAY)
	var saved_rain: bool = state.get("rain", false)
	var saved_fog: bool = state.get("fog", false)
	var saved_wetness: float = state.get("wetness", 0.0)
	var saved_minute: int = state.get("minute_of_day", 0)
	day = saved_day
	_held = false
	var auto: bool = auto_weather
	auto_weather = false
	set_weather(WEATHER_IDS.find(StringName(str(state.get("weather", "clear")))), 0.0)
	set_rain(saved_rain or _storm, true)
	set_fog(saved_fog, true)
	wetness = clampf(saved_wetness, 0.0, 1.0)
	set_hour(float(saved_minute) / Constants.MINUTES_PER_HOUR)
	auto_weather = auto
	_hours_to_pick = clampf(float(state.get("weather_hours_left", PICK_EVERY_HOURS)), 0.05, PICK_EVERY_HOURS)
	_storm_hours = float(state.get("storm_hours", 0.0))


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

class_name SpecialWeather
extends RefCounted
## What boats, helicopters and drones need to know about the weather (partA weather table, partE §6.6-6.7), read
## from TimeWeather: sea state (wave height), wind, visibility and who may fly. Works with today's rain / fog
## switches and with weather ids "cloudy" / "storm" and wind_strength when TimeWeather has them.
## Missions and tests can force a state with [method force_state] (&"" = follow TimeWeather again).

const CLEAR: StringName = &"clear"
const CLOUDY: StringName = &"cloudy"
const RAIN: StringName = &"rain"
const FOG: StringName = &"fog"
const STORM: StringName = &"storm"
const STATES: Array[StringName] = [CLEAR, CLOUDY, RAIN, FOG, STORM]

## Wave height (crest to trough, m) per state: partE §6.6 (fog = calm air, so calm water).
const WAVE_HEIGHT_M: Dictionary[StringName, float] = {CLEAR: 0.3, CLOUDY: 0.6, RAIN: 1.0, FOG: 0.3, STORM: 2.5}
## Mean wind (m/s) per state; at the harbour it is doubled in a storm (partA).
const WIND_MPS: Dictionary[StringName, float] = {CLEAR: 2.0, CLOUDY: 4.0, RAIN: 7.0, FOG: 0.5, STORM: 14.0}
## How far one sees over the water (m), partE §6.6 / partA table.
const SEA_VISIBILITY_M: Dictionary[StringName, float] = {CLEAR: 500.0, CLOUDY: 500.0, RAIN: 300.0, FOG: 70.0, STORM: 40.0}
const STORM_WIND_STRENGTH: float = 0.7
## Mean wind direction (toward +X = from the sea to the land).
const WIND_DIRECTION: Vector3 = Vector3(0.94, 0.0, 0.34)
const GUST_PERIOD_S: float = 7.0
const GUST_SHARE: float = 0.35

static var _forced: StringName = &""


## Forces the state seen by boats and aircraft (missions, tests). &"" = follow TimeWeather.
static func force_state(state: StringName) -> void:
	_forced = state


## The weather state now: clear, cloudy, rain, fog or storm.
static func get_state() -> StringName:
	if _forced != &"":
		return _forced
	var tw: Node = _time_weather()
	if tw == null:
		return CLEAR
	var id: String = str(tw.call(&"get_weather_id")) if tw.has_method(&"get_weather_id") else ""
	if id.contains("storm") or float(tw.get(&"wind_strength")) >= STORM_WIND_STRENGTH:
		return STORM
	if bool(tw.get(&"rain_enabled")):
		return RAIN
	if bool(tw.get(&"fog_enabled")):
		return FOG
	if id.contains("cloud") or id.contains("overcast"):
		return CLOUDY
	return CLEAR


static func is_storm() -> bool:
	return get_state() == STORM


static func get_wave_height_m() -> float:
	return WAVE_HEIGHT_M[get_state()]


static func get_sea_visibility_m() -> float:
	return SEA_VISIBILITY_M[get_state()]


## Wind velocity (m/s) at [param at] and time [param t] with slow gusts. Over the harbour and the sea a storm
## blows twice as hard as in the rest of the city.
static func get_wind(at: Vector3, t: float) -> Vector3:
	var state: StringName = get_state()
	var speed: float = WIND_MPS[state]
	if state == STORM and CityPlan.district_at(at) != CityPlan.HARBOR:
		speed *= 0.5
	var gust: float = sin(t * TAU / GUST_PERIOD_S + at.x * 0.01) * 0.6 + sin(t * TAU / (GUST_PERIOD_S * 0.37)) * 0.4
	var dir: Vector3 = WIND_DIRECTION.rotated(Vector3.UP, sin(t * 0.11) * 0.25)
	return dir * speed * (1.0 + gust * GUST_SHARE)


## Why a helicopter may not take off or fly here now (&"" = it may): &"storm" anywhere, &"fog" in the harbour.
static func helicopter_block_reason(at: Vector3) -> StringName:
	match get_state():
		STORM:
			return STORM
		FOG:
			if CityPlan.district_at(at) == CityPlan.HARBOR:
				return FOG
	return &""


## A drone flies in everything but a storm (partA).
static func drone_block_reason() -> StringName:
	return STORM if get_state() == STORM else &""


static func night_factor() -> float:
	var tw: Node = _time_weather()
	return float(tw.get(&"night_factor")) if tw != null else 0.0


static func _time_weather() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(^"TimeWeather")

class_name CitySignal
extends TrafficLight
## Traffic light of a city junction (partA): green 30 s for the main road and 20 s for the side street, yellow 3 s, all
## red 2 s. The state is worked out from one city clock and an offset per junction, so nothing runs per light, and the
## offsets along an avenue give a "green wave". Late at night (01:00-05:30) some side junctions only blink yellow.
## Drawn by SignalRenderer (nearby junctions only); the node itself has no meshes.

const MAIN_GREEN_S: float = 30.0
const SIDE_GREEN_S: float = 20.0
const CITY_YELLOW_S: float = 3.0
const CITY_ALL_RED_S: float = 2.0
const CYCLE_S: float = MAIN_GREEN_S + SIDE_GREEN_S + 2.0 * (CITY_YELLOW_S + CITY_ALL_RED_S)
const BLINK_FROM_HOUR: float = 1.0
const BLINK_TO_HOUR: float = 5.5
## People walk about this fast across the road (m/s).
const WALK_MPS: float = 1.45

## Seconds of the city's traffic-light clock (DistrictLife advances it).
static var clock_s: float = 0.0

var main_axis: int = StreetKit.AXIS_Z
var offset_s: float = 0.0
## Half widths of the street along local Z (x) and along local X (y).
var half: Vector2 = Vector2(6.0, 6.0)
## This junction blinks at night.
var blinks_at_night: bool = false
## Index in CityLaneGraph.light_nodes.
var index: int = -1


func _ready() -> void:
	set_process(false)


func _process(_delta: float) -> void:
	pass


func _apply() -> void:
	phase_changed.emit(get_state(StreetKit.AXIS_X), get_state(StreetKit.AXIS_Z))


## Seconds into the cycle: 0 = the main road turns green.
func cycle_time() -> float:
	return fposmod(clock_s + offset_s, CYCLE_S)


func is_flashing() -> bool:
	return blinks_at_night and not hold_phase and TimeWeather.hour >= BLINK_FROM_HOUR and TimeWeather.hour < BLINK_TO_HOUR


func get_main_axis() -> int:
	return main_axis


func get_state(axis: int) -> int:
	if hold_phase:
		return super.get_state(axis)
	if is_flashing():
		return LightState.GREEN if axis == main_axis else LightState.RED
	var t: float = cycle_time()
	var green: float = MAIN_GREEN_S
	if axis != main_axis:
		t -= MAIN_GREEN_S + CITY_YELLOW_S + CITY_ALL_RED_S
		green = SIDE_GREEN_S
	if t >= 0.0 and t < green:
		return LightState.GREEN
	if t >= green and t < green + CITY_YELLOW_S:
		return LightState.YELLOW
	return LightState.RED


func can_cross(street_axis: int) -> bool:
	if hold_phase:
		return super.can_cross(street_axis)
	var other: int = StreetKit.AXIS_Z if street_axis == StreetKit.AXIS_X else StreetKit.AXIS_X
	if is_flashing():
		return true
	if get_state(other) != LightState.GREEN:
		return false
	var left: float = MAIN_GREEN_S - cycle_time() if other == main_axis else CYCLE_S - CITY_YELLOW_S - CITY_ALL_RED_S - cycle_time()
	var green: float = MAIN_GREEN_S if other == main_axis else SIDE_GREEN_S
	var width: float = (half.y if street_axis == StreetKit.AXIS_X else half.x) * 2.0
	return left + CITY_YELLOW_S > minf(width / WALK_MPS, green - 2.0)

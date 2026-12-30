class_name TabletContext
extends RefCounted
## What every tablet tab may read: the world (through MapWorldProbe), the settings, the shared map
## painter and the officers (OfficerForce). Tabs get this object instead of a reference to the tablet itself.

## Lowest game speed used when turning a frame's game time back into real time (never divide by 0).
const MIN_TIME_SCALE: float = 0.01

var probe: MapWorldProbe = null
var settings: TabletSettings = null
var map_settings: MapSettings = null
var painter: CityMapPainter = null
var roster: OfficerForce = null


## Real seconds behind [param delta]: the tablet and the maps keep their own pace while the game
## runs slowed down under them.
static func real_delta(delta: float) -> float:
	return delta / maxf(Engine.time_scale, MIN_TIME_SCALE)


## Today's game day.
func current_day() -> int:
	return TimeWeather.day if is_instance_valid(TimeWeather) else 1


## True when the player drives.
func in_vehicle() -> bool:
	return probe != null and probe.is_in_vehicle()


## Speed of the driven vehicle in km/h (0 on foot).
func speed_kmh() -> float:
	return absf(probe.get_speed_kmh()) if probe != null else 0.0

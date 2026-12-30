class_name StationCells
extends RefCounted
## The cells of the station (partD "transport suspect": when they are full the unit drives on to the central prison). How
## many men sit there is a GameState flag; every morning a prison bus takes them away.

const FLAG: StringName = &"station_cells_used"
const FLAG_DAY: StringName = &"station_cells_day"
const CAPACITY: int = 6


static func get_used() -> int:
	if int(GameState.get_flag(FLAG_DAY, -1)) != TimeWeather.day:
		return 0
	return int(GameState.get_flag(FLAG, 0))


## Books [param count] prisoners. False when there was no room (they go to the central prison).
static func add(count: int) -> bool:
	var used: int = get_used()
	if used + count > CAPACITY:
		return false
	GameState.set_flag(FLAG_DAY, TimeWeather.day)
	GameState.set_flag(FLAG, used + count)
	return true

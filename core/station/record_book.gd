class_name RecordBook
extends RefCounted
## Numbers of the whole career (tablet "statistics", trophies, the case archive).

signal stat_changed(stat: StringName, value: int)

## Every counter, in the order the statistics tab shows them.
const STATS: Array[StringName] = [&"arrests", &"clean_arrests", &"clean_streak", &"best_clean_streak", &"booked", &"charged", &"bailed", &"calls_done", &"calls_missed",
	&"missions_done", &"evidence_found", &"lab_matches", &"confessions", &"cases_80", &"sealed_cases", &"lives_saved", &"shootings_prevented", &"kids_returned",
	&"cameras_repaired", &"plates_read", &"hot_spots", &"districts_clean", &"donated", &"distance_km"]

var values: Dictionary = {}
var _distance_rest_m: float = 0.0


func get_value(stat: StringName) -> int:
	return StationData.i(values.get(String(stat), 0))


func add(stat: StringName, amount: int = 1) -> void:
	set_value(stat, get_value(stat) + amount)


func set_value(stat: StringName, value: int) -> void:
	values[String(stat)] = value
	stat_changed.emit(stat, value)


## Counts one arrest; a run of clean arrests is kept as "streak".
func add_arrest(clean: bool) -> void:
	add(&"arrests")
	if clean:
		add(&"clean_arrests")
		add(&"clean_streak")
		if get_value(&"clean_streak") > get_value(&"best_clean_streak"):
			set_value(&"best_clean_streak", get_value(&"clean_streak"))
	else:
		set_value(&"clean_streak", 0)


## An arrest that was counted as clean turned out not to be (somebody was hurt, one got away).
func undo_clean_arrest() -> void:
	set_value(&"clean_arrests", maxi(get_value(&"clean_arrests") - 1, 0))
	set_value(&"clean_streak", 0)


## Share of clean arrests, 0..1.
func get_clean_share() -> float:
	return float(get_value(&"clean_arrests")) / float(maxi(get_value(&"arrests"), 1))


## Adds driven metres (whole kilometres are counted).
func add_distance(metres: float) -> void:
	_distance_rest_m += metres
	if _distance_rest_m >= 1000.0:
		var km: int = floori(_distance_rest_m / 1000.0)
		_distance_rest_m -= float(km) * 1000.0
		add(&"distance_km", km)


func get_state() -> Dictionary:
	return {"values": values.duplicate()}


func apply_state(state: Dictionary) -> void:
	values.clear()
	_distance_rest_m = 0.0
	var saved: Dictionary = StationData.dict(state.get("values", {}))
	for key: Variant in saved:
		values[str(key)] = StationData.i(saved[key])

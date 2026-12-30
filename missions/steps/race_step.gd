extends MissionStepRunner
## race: pass every place of params.route in order (time_limit_s is the clock). Reports "race_point" with the place id
## at each one, so the stage moves the marker.

var _next: int = 0


func _route() -> Array:
	return step.params.get("route", []) as Array


## Place id the player drives to now (&"" at the end).
func get_next_place() -> StringName:
	var route: Array = _route()
	return StringName(str(route[_next])) if _next < route.size() else &""


func get_progress() -> Vector2i:
	return Vector2i(_next, maxi(_route().size(), 1))


func _on_proximity() -> void:
	var place: StringName = get_next_place()
	if place == &"":
		complete()
		return
	if not MissionManager.is_player_near(place, step.radius_m):
		return
	_next += 1
	progress_changed.emit(_next, _route().size())
	MissionManager.report_event(&"race_point", place)
	if not done and _next >= _route().size():
		complete()

extends MissionStepRunner
## drive_to / boat_to: get to location_id. params.in_vehicle_only = only while driving (MissionManager.is_player_driving).


func _on_start() -> void:
	_on_proximity()


func _on_proximity() -> void:
	if bool(step.params.get("in_vehicle_only", false)) and not MissionManager.is_player_driving:
		return
	if MissionManager.is_player_near(step.location_id, step.radius_m):
		complete()


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == &"reached" and subject_id == step.location_id:
		complete()

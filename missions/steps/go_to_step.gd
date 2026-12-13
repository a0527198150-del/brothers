extends MissionStepRunner
## go_to: reach a registered location (partG). Ends when the player is within radius_m of location_id,
## or when the world reports the event "reached" with the location id (a trigger area).


func _on_start() -> void:
	_on_proximity()


func _on_proximity() -> void:
	if MissionManager.is_player_near(step.location_id, step.radius_m):
		complete()


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == &"reached" and subject_id == step.location_id:
		complete()

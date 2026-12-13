extends MissionStepRunner
## escort: walk someone to a location (partC 1.3: Noam home). Ends when the player reaches location_id
## (or the event "escort_arrived"). fail_event (for example "escort_lost") fails the mission. The world
## keeps the escorted boy next to the player and in safe daytime spots only.


func _on_start() -> void:
	_on_proximity()


func _on_proximity() -> void:
	if MissionManager.is_player_near(step.location_id, step.radius_m):
		complete()


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == &"escort_arrived" or (event_id == &"reached" and subject_id == step.location_id):
		complete()

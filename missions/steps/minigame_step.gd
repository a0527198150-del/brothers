extends MissionStepRunner
## minigame: ends when the small game target_id was solved (event "minigame_done", sent by MissionStage). Leaving the
## game is no failure: the point can be used again.


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == &"minigame_done" and subject_id == step.target_id:
		complete()

extends MissionStepRunner
## custom: fallback when a custom step has no script. Ends on the event "custom_done" with the step's
## target_id (or any subject when target_id is empty). Real custom steps put a script that extends
## MissionStepRunner in res://missions/special/ and name it in custom_script_path.


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == &"custom_done" and (step.target_id == &"" or subject_id == step.target_id):
		complete()

extends MissionStepRunner
## purchase: buy target_id from the station fund or the player's own money. Done at once when it is already owned.


func _on_start() -> void:
	if EconomySystem.owns(step.target_id):
		complete()


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == &"purchased" and subject_id == step.target_id:
		complete()

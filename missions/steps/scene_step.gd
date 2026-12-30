extends MissionStepRunner
## scene: a cut-scene played by MissionStage (event "scene_done"). Without a stage (tests of the data alone) only its
## dialogue plays.


func _on_start() -> void:
	if MissionManager.stage_state_provider.is_valid():
		return
	if step.dialogue_id == &"":
		complete()
		return
	RadioSystem.dialogue_finished.connect(_on_dialogue_finished)
	RadioSystem.play_dialogue(step.dialogue_id, step.dialogue_channel)


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == &"scene_done" and subject_id == step.target_id:
		complete()


func _on_dialogue_finished(dialogue_id: StringName) -> void:
	if dialogue_id == step.dialogue_id:
		complete()


func _on_cancel() -> void:
	if RadioSystem.dialogue_finished.is_connected(_on_dialogue_finished):
		RadioSystem.dialogue_finished.disconnect(_on_dialogue_finished)

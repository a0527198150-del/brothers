extends MissionStepRunner
## talk: a conversation (partG). Without target_id the dialogue starts at once; with target_id it starts
## when the world reports "interacted" (or "talked") with that person (E). Ends when the dialogue is over.

var _talking: bool = false


func _on_start() -> void:
	if step.target_id == &"":
		_begin()


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if _talking:
		return
	if (event_id == &"interacted" or event_id == &"talked") and subject_id == step.target_id:
		_begin()


func _begin() -> void:
	_talking = true
	if step.dialogue_id == &"":
		complete()
		return
	RadioSystem.dialogue_finished.connect(_on_dialogue_finished)
	RadioSystem.play_dialogue(step.dialogue_id, step.dialogue_channel)


func _on_dialogue_finished(dialogue_id: StringName) -> void:
	if dialogue_id == step.dialogue_id:
		complete()


func _on_cancel() -> void:
	if RadioSystem.dialogue_finished.is_connected(_on_dialogue_finished):
		RadioSystem.dialogue_finished.disconnect(_on_dialogue_finished)

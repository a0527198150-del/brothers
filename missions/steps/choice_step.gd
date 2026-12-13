extends MissionStepRunner
## choice: a yes / no decision on the radio request window (Y / N), for the "moment of truth" beats
## (partC 0.1: give the thief water?). Sets choice_flag, plays the dialogue of the answer, then ends.
## No answer in time counts as "no".

var _dialogue: StringName = &""


func _on_start() -> void:
	RadioSystem.open_request(step.target_id, step.choice_text_key, {}, -1.0, _on_answer, false, false)


func _on_answer(_request_id: int, result: StringName) -> void:
	if done:
		return
	var accepted: bool = result == RadioSystem.RESULT_ACCEPTED
	if step.choice_flag != &"":
		GameState.set_flag(step.choice_flag, accepted)
	MissionManager.report_event(&"choice_yes" if accepted else &"choice_no", step.choice_flag)
	_dialogue = step.choice_yes_dialogue if accepted else step.choice_no_dialogue
	if _dialogue == &"":
		complete()
		return
	RadioSystem.dialogue_finished.connect(_on_dialogue_finished)
	RadioSystem.play_dialogue(_dialogue, step.dialogue_channel)


func _on_dialogue_finished(dialogue_id: StringName) -> void:
	if dialogue_id == _dialogue:
		complete()


func _on_cancel() -> void:
	if RadioSystem.dialogue_finished.is_connected(_on_dialogue_finished):
		RadioSystem.dialogue_finished.disconnect(_on_dialogue_finished)

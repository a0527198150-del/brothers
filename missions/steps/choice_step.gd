extends MissionStepRunner
## choice: a decision. Without answers it is a yes / no on the radio request window (Y / N), for the "moment of truth"
## beats (partC 0.1: give the thief water?): sets choice_flag to true / false, plays the dialogue of the answer; no
## answer in time counts as "no". With answers it opens the choice panel (MissionManager.open_choice, keys 1-4): the
## flag gets the answer id, its points count, its dialogue plays and its step is the next one.

const SCORE_KEY: String = "STAGE_SCORE_CHOICE"

var _dialogue: StringName = &""
var _request_id: int = 0


func _on_start() -> void:
	if not step.answers.is_empty():
		MissionManager.open_choice(step.choice_text_key, step.answers, _on_picked, step.target_id, step.time_limit_s,
			step.params.get("default_answer", &"") as StringName)
		return
	_request_id = RadioSystem.open_request(step.target_id, step.choice_text_key, {}, -1.0, _on_answer, false, false)


## The time limit of a choice picks an answer (MissionManager ticks it); it never fails the mission.
func tick(delta: float) -> void:
	if not done:
		elapsed_s += delta
		_on_tick(delta)


func _on_answer(_answered_id: int, result: StringName) -> void:
	_request_id = 0
	if done:
		return
	var accepted: bool = result == RadioSystem.RESULT_ACCEPTED
	if step.choice_flag != &"":
		GameState.set_flag(step.choice_flag, accepted)
	MissionManager.report_event(&"choice_yes" if accepted else &"choice_no", step.choice_flag)
	_play(step.choice_yes_dialogue if accepted else step.choice_no_dialogue)


func _on_picked(answer_id: StringName) -> void:
	if done:
		return
	for answer: Dictionary in step.answers:
		if answer["id"] != answer_id:
			continue
		if step.choice_flag != &"":
			GameState.set_flag(step.choice_flag, String(answer_id))
		if int(answer.get("score", 0)) != 0:
			MissionManager.add_score(int(answer["score"]), SCORE_KEY)
		if StringName(str(answer.get("step", ""))) != &"":
			MissionManager.set_pending_next(StringName(str(answer["step"])))
		_play(answer.get("dialogue", &"") as StringName)
		return


func _play(dialogue_id: StringName) -> void:
	if done:
		return
	_dialogue = dialogue_id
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
	if _request_id != 0:
		var open_id: int = _request_id
		_request_id = 0
		RadioSystem.cancel_request(open_id)

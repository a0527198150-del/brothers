class_name EventCountStepRunner
extends MissionStepRunner
## Shared runner: ends when the event arrives for count distinct subjects (subjects must start with
## target_id when it is set). Subclasses only set the default event. What was seen, marked, photographed or picked up
## earlier in the mission counts at once (COUNTS_EARLIER): nobody has to find the same thing twice.

const COUNTS_EARLIER: Array[StringName] = [&"marked", &"spotted", &"photographed", &"collected", &"found", &"neutralized"]


func _default_event() -> StringName:
	return &""


func _wanted_event() -> StringName:
	return step.event_id if step.event_id != &"" else _default_event()


func _on_start() -> void:
	if not COUNTS_EARLIER.has(_wanted_event()):
		return
	for subject_id: StringName in MissionManager.get_seen_subjects(_wanted_event(), step.target_id):
		if _count_subject(subject_id):
			complete()
			return


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == _wanted_event() and _count_subject(subject_id):
		complete()

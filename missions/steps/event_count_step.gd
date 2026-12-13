class_name EventCountStepRunner
extends MissionStepRunner
## Shared runner: ends when the event arrives for count distinct subjects (subjects must start with
## target_id when it is set). Subclasses only set the default event.


func _default_event() -> StringName:
	return &""


func _wanted_event() -> StringName:
	return step.event_id if step.event_id != &"" else _default_event()


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == _wanted_event() and _count_subject(subject_id):
		complete()

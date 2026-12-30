extends EventCountStepRunner
## neutralize: silent takedowns (partC 0.3). Counts distinct "neutralized" guards whose ids start with target_id; a
## guard who was arrested loudly counts too (the story goes on, only the points are lost).


func _on_start() -> void:
	for event_id: StringName in [&"neutralized", &"arrested"]:
		for subject_id: StringName in MissionManager.get_seen_subjects(event_id, step.target_id):
			if _count_subject(subject_id):
				complete()
				return


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if (event_id == &"neutralized" or event_id == &"arrested") and _count_subject(subject_id):
		complete()

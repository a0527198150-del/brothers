extends EventCountStepRunner
## photo: photograph count targets with the evidence camera (Z). Photos of these targets taken earlier in the mission
## count.


func _default_event() -> StringName:
	return &"photographed"


func _on_start() -> void:
	for subject_id: StringName in MissionManager.get_seen_subjects(_wanted_event(), step.target_id):
		if _count_subject(subject_id):
			complete()
			return

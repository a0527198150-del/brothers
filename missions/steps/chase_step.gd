extends MissionStepRunner
## chase_foot / chase_vehicle / arrest: ends when the suspect target_id is arrested (event "arrested",
## sent by MissionManager.notify_arrest() or a connected ArrestableComponent). With count > 1, target_id is
## an id prefix and count distinct suspects must be arrested. event_id (optional) is an extra event that
## also ends the chase, for example "tackled" when the cuffing is a step of its own. The event "escaped"
## fails the mission when fail_on_escape is set (partC: out of the search area); else the man counts as dealt with and
## the story goes on. Arrests made earlier in the mission count.

const FAIL_ESCAPED_KEY: String = "MISSION_FAIL_SUSPECT_ESCAPED"


func _on_start() -> void:
	for event_id: StringName in ([&"arrested"] if step.fail_on_escape else [&"arrested", &"escaped"]) as Array:
		for subject_id: StringName in MissionManager.get_seen_subjects(event_id, step.target_id):
			if _count_subject(subject_id):
				complete()
				return


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if not String(subject_id).begins_with(String(step.target_id)):
		return
	if event_id == &"arrested" or (step.event_id != &"" and event_id == step.event_id):
		if _count_subject(subject_id):
			complete()
	elif event_id == &"escaped":
		if step.fail_on_escape:
			_fail(step.fail_reason_key if not step.fail_reason_key.is_empty() else FAIL_ESCAPED_KEY)
		elif _count_subject(subject_id):
			complete()

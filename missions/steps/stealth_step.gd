extends EventCountStepRunner
## stealth: move unseen (partC 0.3). Ends on event_id (count distinct subjects), or, without event_id,
## when the player reaches location_id. The event "detected" fails the mission only when fail_on_detected
## is set (partC: only where the briefing says "without being seen"); otherwise guards come to check and
## the optional "never seen" objective breaks.

const FAIL_DETECTED_KEY: String = "MISSION_FAIL_DETECTED"


func _on_start() -> void:
	_on_proximity()


func _on_proximity() -> void:
	if step.event_id == &"" and step.location_id != &"" and MissionManager.is_player_near(step.location_id, step.radius_m):
		complete()


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == &"detected" and step.fail_on_detected:
		_fail(step.fail_reason_key if not step.fail_reason_key.is_empty() else FAIL_DETECTED_KEY)
		return
	if step.event_id == &"" and event_id == &"reached" and subject_id == step.location_id:
		complete()
		return
	super._on_event(event_id, subject_id)

extends MissionStepRunner
## tail_foot / tail_vehicle: follow target_id without being noticed. The behaviour (TailTarget) reports "tail_arrived"
## at the end of the route, "tail_noticed" when the suspicion is full and "tail_lost" when he got away.

const FAIL_NOTICED_KEY: String = "STAGE_FAIL_TAIL_NOTICED"
const FAIL_LOST_KEY: String = "STAGE_FAIL_TAIL_LOST"


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if subject_id != step.target_id:
		return
	match event_id:
		&"tail_arrived":
			complete()
		&"tail_noticed":
			_fail(step.fail_reason_key if not step.fail_reason_key.is_empty() else FAIL_NOTICED_KEY)
		&"tail_lost":
			_fail(step.fail_reason_key if not step.fail_reason_key.is_empty() else FAIL_LOST_KEY)

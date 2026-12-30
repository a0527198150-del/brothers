extends MissionStepRunner
## defend: hold location_id for duration_s seconds (or until event_id). Being outside radius_m for OUTSIDE_LIMIT_S
## fails it.

const OUTSIDE_LIMIT_S: float = 20.0
const FAIL_LEFT_KEY: String = "STAGE_FAIL_LEFT_AREA"

var _outside_s: float = 0.0


func _on_tick(delta: float) -> void:
	if step.location_id != &"" and MissionManager.has_location(step.location_id) \
			and not MissionManager.is_player_near(step.location_id, step.radius_m):
		_outside_s += delta
		if _outside_s >= OUTSIDE_LIMIT_S:
			_fail(step.fail_reason_key if not step.fail_reason_key.is_empty() else FAIL_LEFT_KEY)
			return
	else:
		_outside_s = 0.0
	if step.event_id == &"" and elapsed_s >= step.duration_s:
		complete()


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if step.event_id != &"" and event_id == step.event_id and _count_subject(subject_id):
		complete()

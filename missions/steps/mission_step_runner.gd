class_name MissionStepRunner
extends RefCounted
## Base of every step runner (res://missions/steps/*.gd). MissionManager creates one runner per running
## step, feeds it events (report_event), time (tick) and proximity checks, and listens to finished.
## Runners hold no world Nodes; positions come from MissionManager.is_player_near().

## The step ended. success false = the mission fails with reason_key.
signal finished(success: bool, reason_key: String)
## Progress for the HUD (for example 3 of 6 guards marked).
signal progress_changed(done: int, total: int)

const FAIL_TIME_KEY: String = "MISSION_FAIL_TIME"
const FAIL_GENERIC_KEY: String = "MISSION_FAIL_GENERIC"

## The step data.
var step: MissionStep = null
## Real seconds since the step started.
var elapsed_s: float = 0.0
## Distinct subjects counted so far (subject id -> true).
var subjects: Dictionary = {}
## True once finished was emitted.
var done: bool = false


## Sets the step data. Called once before start().
func setup(new_step: MissionStep) -> void:
	step = new_step


## Starts the step.
func start() -> void:
	_on_start()


## Advances time. Fails on the step time limit.
func tick(delta: float) -> void:
	if done:
		return
	elapsed_s += delta
	if step.time_limit_s > 0.0 and elapsed_s >= step.time_limit_s:
		_fail(step.fail_reason_key if not step.fail_reason_key.is_empty() else FAIL_TIME_KEY)
		return
	_on_tick(delta)


## Called every MissionSettings.proximity_check_s.
func check_proximity() -> void:
	if not done:
		_on_proximity()


## An event from the world or a system (see MissionManager.report_event).
func handle_event(event_id: StringName, subject_id: StringName) -> void:
	if done:
		return
	if step.fail_event != &"" and event_id == step.fail_event:
		_fail(step.fail_reason_key if not step.fail_reason_key.is_empty() else FAIL_GENERIC_KEY)
		return
	_on_event(event_id, subject_id)


## Stops the runner without a result (mission abandoned or failed elsewhere).
func cancel() -> void:
	if done:
		return
	done = true
	_on_cancel()


## Distinct subjects counted / needed (for the HUD).
func get_progress() -> Vector2i:
	return Vector2i(subjects.size(), maxi(step.count, 1))


## Finishes the step successfully.
func complete() -> void:
	if done:
		return
	done = true
	_on_cancel()
	finished.emit(true, "")


func _fail(reason_key: String) -> void:
	if done:
		return
	done = true
	_on_cancel()
	finished.emit(false, reason_key)


## Counts a subject once; returns true when the needed count is reached.
func _count_subject(subject_id: StringName) -> bool:
	var prefix: String = String(step.target_id)
	if not prefix.is_empty() and not String(subject_id).begins_with(prefix):
		return false
	var key: StringName = subject_id if subject_id != &"" else StringName("n%d" % subjects.size())
	if not subjects.has(key):
		subjects[key] = true
		progress_changed.emit(subjects.size(), maxi(step.count, 1))
	return subjects.size() >= maxi(step.count, 1)


# Virtual hooks.
func _on_start() -> void:
	pass


func _on_tick(_delta: float) -> void:
	pass


func _on_proximity() -> void:
	pass


func _on_event(_event_id: StringName, _subject_id: StringName) -> void:
	pass


func _on_cancel() -> void:
	pass

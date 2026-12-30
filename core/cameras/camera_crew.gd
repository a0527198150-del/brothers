class_name CameraCrew
extends RefCounted
## Men with a ladder: a camera ordered from the tablet or from the counter is mounted (or repaired) by a crew an
## hour or so later. The money is taken when the work is done, exactly as when the player does it himself.

signal job_done(camera_id: StringName, repaired: bool)
signal job_failed(camera_id: StringName, reason: StringName)

const TRAVEL_H: float = 0.5
const EXTRA_H_PER_JOB: float = 0.25
const WORK_H: float = 0.25

## camera id -> game hour (absolute) when the work is done.
var jobs: Dictionary[StringName, float] = {}


## Sends a crew to [param camera_id]. False when nothing can be done there now.
static func send(camera_id: StringName) -> bool:
	return StationOps.camera_crew.start(camera_id)


## Hours (absolute) when the crew at [param camera_id] will be done, 0 = no crew.
static func get_job(camera_id: StringName) -> float:
	return StationOps.camera_crew.jobs.get(camera_id, 0.0)


func start(camera_id: StringName) -> bool:
	if jobs.has(camera_id) or get_block_reason(camera_id) != &"":
		return false
	jobs[camera_id] = StationData.now_hours() + TRAVEL_H + WORK_H + EXTRA_H_PER_JOB * float(jobs.size())
	return true


static func get_block_reason(camera_id: StringName) -> StringName:
	if CameraSystem.get_state(camera_id) == CameraSystem.STATE_BROKEN:
		return CameraSystem.get_repair_block_reason(camera_id)
	return CameraSystem.get_install_block_reason(camera_id)


func tick(now_h: float) -> void:
	for camera_id: StringName in jobs.keys():
		if now_h < jobs[camera_id]:
			continue
		jobs.erase(camera_id)
		var broken: bool = CameraSystem.get_state(camera_id) == CameraSystem.STATE_BROKEN
		var reason: StringName = get_block_reason(camera_id)
		if reason == CameraSystem.BLOCK_ALREADY_INSTALLED:
			continue
		if reason == &"" and (CameraSystem.repair_camera(camera_id, false) if broken else CameraSystem.install_camera(camera_id, false)):
			job_done.emit(camera_id, broken)
		else:
			job_failed.emit(camera_id, reason)


func get_state() -> Dictionary:
	var rows: Dictionary = {}
	for camera_id: StringName in jobs:
		rows[String(camera_id)] = jobs[camera_id]
	return rows


func apply_state(state: Dictionary) -> void:
	jobs.clear()
	for id: Variant in state:
		jobs[StringName(str(id))] = StationData.f(state[id])

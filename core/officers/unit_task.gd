class_name UnitTask
extends RefCounted
## What a unit is doing now: a wheel command, a dispatch call, a squad order or its own patrol. Data plus a weak
## reference to a target node; UnitSim runs it (as data far away, as real people near the player).

const MOVE_TO: StringName = &"move_to"
const GUARD: StringName = &"guard"
const HOLD: StringName = &"hold"
const FOLLOW: StringName = &"follow_me"
const PURSUE: StringName = &"pursue"
const ROADBLOCK: StringName = &"roadblock"
const SPIKES: StringName = &"spikes"
const TRANSPORT: StringName = &"transport"
const QUIET_FOLLOW: StringName = &"quiet_follow"
const SURROUND: StringName = &"surround"
const SEARCH: StringName = &"search_building"
const BREACH: StringName = &"breach_door"
const COVER: StringName = &"cover_me"
const FLANK: StringName = &"flank"
const ARREST: StringName = &"arrest_marked"
const INSTALL_CAMERA: StringName = &"install_camera"
const REPAIR_CAMERA: StringName = &"repair_camera"
const RETURN_PATROL: StringName = &"return_patrol"
const RETURN_STATION: StringName = &"return_station"
const PATROL: StringName = &"patrol"
const CALL: StringName = &"call"
const BACKUP: StringName = &"backup"
const SQUAD: StringName = &"squad"
const INVESTIGATE: StringName = &"investigate"

## Kinds a save keeps (the others need a man or a car that is not there after loading).
const KEPT_KINDS: Array[StringName] = [MOVE_TO, GUARD, HOLD, ROADBLOCK, SPIKES, PATROL, RETURN_PATROL, RETURN_STATION, INSTALL_CAMERA,
		REPAIR_CAMERA, SEARCH, CALL]

const PHASE_REACT: StringName = &"react"
const PHASE_DRIVE: StringName = &"drive"
const PHASE_WORK: StringName = &"work"
const PHASE_HOLD: StringName = &"hold"
const PHASE_DONE: StringName = &"done"

var kind: StringName = PATROL
var phase: StringName = PHASE_REACT
var position: Vector3 = Vector3.ZERO
## Heading of the thing at [member position] (a roadblock stands across it), radians.
var yaw: float = 0.0
var target_id: StringName = &""
var call_id: int = -1
var camera_id: StringName = &""
var siren: bool = false
## Seconds before he moves, then seconds of work at the place.
var wait_s: float = 0.0
var work_s: float = 0.0
var elapsed_s: float = 0.0
## Free data of whoever gave it (squad id, slot...).
var data: Dictionary = {}
## Called once with (unit: PoliceUnit, ok: bool) when the task ends.
var on_done: Callable = Callable()

var _target: WeakRef = null


static func make(task_kind: StringName, at: Vector3 = Vector3.ZERO, with_siren: bool = false) -> UnitTask:
	var task: UnitTask = UnitTask.new()
	task.kind = task_kind
	task.position = at
	task.siren = with_siren
	return task


func set_target(node: Node3D) -> UnitTask:
	_target = weakref(node) if node != null else null
	return self


## The target node, or null when it has none / it is gone.
func get_target() -> Node3D:
	if _target == null:
		return null
	var node: Object = _target.get_ref()
	return node as Node3D if node != null and is_instance_valid(node) else null


## True for the unit's own routine (anything else may interrupt it).
func is_routine() -> bool:
	return kind == PATROL or kind == RETURN_PATROL or kind == RETURN_STATION


## JSON-safe copy for the save (targets and callbacks are not kept).
func get_state() -> Dictionary:
	return {"kind": String(kind), "at": [position.x, position.y, position.z], "yaw": yaw, "siren": siren, "camera": String(camera_id),
		"call": call_id}


static func from_state(state: Dictionary) -> UnitTask:
	var task: UnitTask = UnitTask.new()
	task.kind = StringName(str(state.get("kind", "patrol")))
	var at: Array = state.get("at", [0.0, 0.0, 0.0]) as Array
	if at.size() == 3:
		task.position = Vector3(float(at[0]), float(at[1]), float(at[2]))
	task.yaw = float(state.get("yaw", 0.0))
	task.siren = bool(state.get("siren", false))
	task.camera_id = StringName(str(state.get("camera", "")))
	task.call_id = int(state.get("call", -1))
	return task

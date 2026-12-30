class_name CameraTracker
extends RefCounted
## Following one car or man from camera to camera (camera room): while he is in a picture the tracker knows where;
## when he leaves it the next camera that sees him lights up; when none does he is lost, with the last place and hour.

## The target showed up in another picture.
signal target_moved(camera_id: StringName)
signal target_lost(camera_id: StringName, at_h: float)

const SEE_M: float = 75.0
const LOST_AFTER_S: float = 4.0
const MAX_WAY: int = 60
const WAY_STEP_M: float = 12.0

var who: StringName = &""
var kind: StringName = CameraRecorder.KIND_CAR
var plate: String = ""
## Camera that sees him now or saw him last.
var camera_id: StringName = &""
var last_position: Vector3 = Vector3.ZERO
var last_h: float = 0.0
var is_lost: bool = false
## The way he went, for the line on the map.
var way: PackedVector3Array = PackedVector3Array()

var _unseen_s: float = 0.0


func is_following() -> bool:
	return who != &""


## Starts following [param target] (a vehicle or a person the camera system knows).
func follow(target: StringName, target_kind: StringName, from_camera: StringName) -> void:
	stop()
	who = target
	kind = target_kind
	camera_id = from_camera
	plate = str(CameraSystem.vehicles[target]["plate"]) if CameraSystem.vehicles.has(target) else ""
	last_h = StationData.now_hours()
	var at: Vector3 = _find()
	if at != Vector3.INF:
		last_position = at
		way.append(at)


func stop() -> void:
	who = &""
	camera_id = &""
	is_lost = false
	_unseen_s = 0.0
	way.clear()


func _find() -> Vector3:
	if CameraSystem.vehicles.has(who):
		return CameraSystem.vehicles[who]["position"]
	if CameraSystem.people.has(who):
		return CameraSystem.people[who]["position"]
	return Vector3.INF


## Called every second by CameraSystem.
func update(elapsed_s: float) -> void:
	if not is_following():
		return
	var at: Vector3 = _find()
	var seen_by: StringName = _pick_camera(at) if at != Vector3.INF else &""
	if seen_by == &"":
		_unseen_s += elapsed_s
		if _unseen_s >= LOST_AFTER_S and not is_lost:
			is_lost = true
			target_lost.emit(camera_id, last_h)
		return
	_unseen_s = 0.0
	last_position = at
	last_h = StationData.now_hours()
	if way.is_empty() or way[-1].distance_to(at) >= WAY_STEP_M:
		way.append(at)
		if way.size() > MAX_WAY:
			way.remove_at(0)
	if seen_by != camera_id or is_lost:
		is_lost = false
		camera_id = seen_by
		target_moved.emit(camera_id)


## Stays with the present camera as long as it sees him.
func _pick_camera(at: Vector3) -> StringName:
	if camera_id != &"" and CameraSystem.is_working(camera_id) and CameraSystem.get_point_position(camera_id).distance_to(at) <= SEE_M:
		return camera_id
	var seeing: Array[StringName] = CameraSystem.get_cameras_seeing(at, SEE_M)
	return seeing[0] if not seeing.is_empty() else &""


## Translated "lost, last seen at ..., 14:32".
func get_lost_text() -> String:
	return StationData.text("CAM_TRACK_LOST").format({"camera": CameraSystem.get_screen_name(camera_id), "time": TabletText.ltr(StationData.clock_text(last_h))})

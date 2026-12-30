class_name StationPerson
extends Node3D
## A man who stands, sits or walks somewhere for the station game: a prisoner, a visitor, a witness, Jimmy. Walks
## along simple points without physics; may carry an Interactable to talk to. His body only moves near the player.

signal arrived(person: StationPerson)

const WALK_MPS: float = 1.35
const LIVE_RANGE_M: float = 28.0
const TURN_RATE: float = 6.0
const CHECK_S: float = 0.4

var model: HumanModel = null
var talk: Interactable = null
## Points still to walk to (world positions).
var path: Array[Vector3] = []
## Pose when he is not walking.
var rest_pose: HumanModel.Pose = HumanModel.Pose.LOCOMOTION
## Yaw (world) he turns to when he stands; NAN = as he came.
var rest_yaw: float = NAN
## Seconds until he is told to leave (INF = stays).
var stay_s: float = INF
## Free data of whoever made him.
var info: Dictionary = {}

var _check_s: float = 0.0


## Makes a man with [param look]; [param prompt_key] "" = nobody to talk to.
static func create(look: HumanLook, prompt_key: String = "", talk_range: float = 2.2) -> StationPerson:
	var person: StationPerson = StationPerson.new()
	person.model = HumanModel.new()
	person.model.name = "Model"
	person.model.look = look
	person.add_child(person.model)
	if prompt_key != "":
		person.talk = Interactable.new()
		person.talk.name = "Talk"
		person.talk.kind = Interactable.KIND_TALK
		person.talk.prompt_key = prompt_key
		person.talk.range_m = talk_range
		person.talk.target = person
		person.talk.position = Vector3(0.0, 1.2, 0.0)
		person.add_child(person.talk)
	return person


## Puts him somewhere in a pose, at once.
func place(at: Vector3, yaw: float, pose: HumanModel.Pose = HumanModel.Pose.LOCOMOTION) -> void:
	global_position = at
	rotation.y = yaw
	rest_yaw = yaw
	rest_pose = pose
	path.clear()
	model.move_speed = 0.0
	model.set_pose(pose)
	model.snap_pose()


func walk(points: Array[Vector3], final_yaw: float = NAN, final_pose: HumanModel.Pose = HumanModel.Pose.LOCOMOTION) -> void:
	path = points.duplicate()
	rest_yaw = final_yaw
	rest_pose = final_pose
	model.set_pose(HumanModel.Pose.LOCOMOTION)


func is_walking() -> bool:
	return not path.is_empty()


func _process(delta: float) -> void:
	stay_s -= delta
	_check_s -= delta
	if _check_s <= 0.0:
		_check_s = CHECK_S
		var eye: Camera3D = get_viewport().get_camera_3d()
		model.set_process(eye == null or eye.global_position.distance_to(global_position) < LIVE_RANGE_M)
	if path.is_empty():
		if not is_nan(rest_yaw):
			rotation.y = lerp_angle(rotation.y, rest_yaw, 1.0 - exp(-TURN_RATE * delta))
		return
	var to_next: Vector3 = path[0] - global_position
	var flat: Vector3 = Vector3(to_next.x, 0.0, to_next.z)
	var step: float = WALK_MPS * delta
	if flat.length() <= step + 0.02:
		global_position = path.pop_front()
		if path.is_empty():
			model.move_speed = 0.0
			model.set_pose(rest_pose)
			arrived.emit(self)
		return
	model.move_speed = WALK_MPS
	global_position += to_next.normalized() * step
	rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), 1.0 - exp(-TURN_RATE * delta))


## Says a line: a subtitle in his voice (no radio).
func say(text: String) -> void:
	StationOps.notice.emit("PERSON_SAYS", {"text": text})

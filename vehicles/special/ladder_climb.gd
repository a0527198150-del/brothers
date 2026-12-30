class_name LadderClimb
extends Node
## Moves a person along a path in the frame of a moving vehicle (ladders of a train, a gangway, a cockpit step),
## with the climbing pose, while his own controller rests. Frees itself at the end.

signal finished(person: Node3D)

const META: StringName = &"ladder_climb"
const RUNGS_PER_M: float = 2.6

var person: Node3D = null
var frame: Node3D = null
var path: PackedVector3Array = PackedVector3Array()
var speed: float = 1.8
var yaw: float = 0.0
var _at: float = 0.0
var _length: float = 0.0


static func start(who: Node3D, on: Node3D, local_path: PackedVector3Array, face_yaw: float, climb_speed: float = 1.8) -> LadderClimb:
	if who == null or is_climbing(who):
		return null
	var c: LadderClimb = LadderClimb.new()
	c.name = "LadderClimb"
	c.person = who
	c.frame = on
	c.path = local_path
	c.yaw = face_yaw
	c.speed = climb_speed
	c.process_physics_priority = 10
	for i: int in local_path.size() - 1:
		c._length += local_path[i].distance_to(local_path[i + 1])
	who.set_meta(META, c)
	who.set_physics_process(false)
	var character: CharacterBody3D = who as CharacterBody3D
	if character != null:
		character.velocity = Vector3.ZERO
	on.add_child(c)
	return c


static func is_climbing(who: Node3D) -> bool:
	return who.has_meta(META) and is_instance_valid(who.get_meta(META))


func _physics_process(delta: float) -> void:
	if not is_instance_valid(person):
		queue_free()
		return
	_at += speed * delta
	var left: float = _at
	var p: Vector3 = path[path.size() - 1]
	for i: int in path.size() - 1:
		var seg: float = path[i].distance_to(path[i + 1])
		if left <= seg:
			p = path[i].lerp(path[i + 1], left / maxf(seg, 0.001))
			break
		left -= seg
	person.global_position = frame.to_global(p)
	var world_yaw: float = frame.global_rotation.y + yaw
	if person.has_method(&"set_facing_yaw"):
		person.call(&"set_facing_yaw", world_yaw)
	elif PersonPose.model_of(person) != null:
		PersonPose.model_of(person).rotation.y = world_yaw - person.global_rotation.y
	PersonPose.climb(person, _at * RUNGS_PER_M)
	if person.has_method(&"_update_camera"):
		person.call(&"_update_camera", delta)
	if _at >= _length:
		_finish()


func _finish() -> void:
	PersonPose.release(person)
	person.remove_meta(META)
	person.set_physics_process(true)
	finished.emit(person)
	queue_free()


func _exit_tree() -> void:
	if is_instance_valid(person) and person.has_meta(META) and person.get_meta(META) == self:
		person.remove_meta(META)
		person.set_physics_process(true)
		PersonPose.release(person)

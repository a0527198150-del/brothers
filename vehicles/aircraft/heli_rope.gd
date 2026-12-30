class_name HeliRope
extends Node3D
## A fast rope from a hovering helicopter: officers of the special unit slide down onto a roof one after the other, or
## the player follows it with E at its foot (missions 4.10 and 5.9: men on the roof). HeliRope.lower(heli), then
## slide(person); the helicopter must hover lower than 25 m.

signal person_down(person: Node3D)
signal all_down

const MAX_M: float = 25.0
const SLIDE_MPS: float = 4.2
const GAP_S: float = 1.3
const HANG: Vector3 = Vector3(0.95, 0.7, 0.2)

var heli: Helicopter = null
var _mesh: ImmediateMesh = null
var _length: float = 0.0
var _busy: int = 0
var _next_s: float = 0.0
var _queue: Array[Node3D] = []


static func lower(from: Helicopter) -> HeliRope:
	var r: HeliRope = HeliRope.new()
	r.name = "Rope"
	r.heli = from
	from.add_child(r)
	return r


func _ready() -> void:
	top_level = true
	_mesh = ImmediateMesh.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = SpecialMaterials.get_material(&"rope")
	add_child(mi)
	global_transform = Transform3D.IDENTITY


func is_down() -> bool:
	return heli.ground_clearance < MAX_M and _length >= heli.ground_clearance - 0.3


## Lets [param person] slide down (his own node; he is set on the ground under the helicopter).
func slide(person: Node3D) -> void:
	_queue.append(person)


func _process(delta: float) -> void:
	_length = move_toward(_length, minf(heli.ground_clearance + HANG.y, MAX_M), delta * 14.0)
	var top: Vector3 = heli.to_global(HANG)
	_mesh.clear_surfaces()
	RopeDrawing.draw(_mesh, top, top + Vector3.DOWN * maxf(_length, 0.2), 0.0, 0.022, 4)
	_next_s -= delta
	if _next_s <= 0.0 and not _queue.is_empty() and is_down():
		_next_s = GAP_S
		_slide_now(_queue.pop_front())


func _slide_now(person: Node3D) -> void:
	if not is_instance_valid(person):
		return
	_busy += 1
	var body: CharacterBody3D = person as CharacterBody3D
	if body != null:
		body.set_physics_process(false)
	PersonPose.climb(person, 0.0)
	var start: float = 0.0
	var way: float = heli.ground_clearance + HANG.y
	var t: Tween = create_tween()
	t.tween_method(func(d: float) -> void:
		if is_instance_valid(person):
			person.global_position = heli.to_global(HANG) + Vector3.DOWN * d, start, way, way / SLIDE_MPS)
	t.tween_callback(func() -> void:
		_busy -= 1
		if is_instance_valid(person):
			PersonPose.release(person)
			if body != null:
				body.velocity = Vector3.ZERO
				body.set_physics_process(true)
			person_down.emit(person)
		if _busy == 0 and _queue.is_empty():
			all_down.emit())


func pull_up() -> void:
	queue_free()

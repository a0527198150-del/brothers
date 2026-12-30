class_name FollowTrail
extends RefCounted
## Follows somebody the way he went: round the corner, through the alley, not against the wall that stands between them.
## Remembers where the leader walked and gives the way to him: straight when nothing stands between, else along his
## steps.
## [codeblock]
## steering.waypoints = trail.get_way(self, player.global_position, delta, [get_rid()])
## [/codeblock]

const STEP_M: float = 1.4
const MAX_STEPS: int = 90
const LOOK_EVERY_S: float = 0.3
const EYE_M: float = 0.9
## A jump of the leader (car, new place) starts a new trail.
const JUMP_M: float = 12.0

var steps: Array[Vector3] = []
var _open: bool = true
var _look_s: float = 0.0


func clear() -> void:
	steps.clear()
	_open = true
	_look_s = 0.0


## Waypoints from [param body] to the leader at [param leader]; call it every frame or thinking step.
func get_way(body: Node3D, leader: Vector3, delta: float, exclude: Array[RID] = []) -> Array[Vector3]:
	if steps.is_empty() or _flat(steps[-1], leader) > JUMP_M:
		steps = [leader]
	elif _flat(steps[-1], leader) > STEP_M:
		steps.append(leader)
		if steps.size() > MAX_STEPS:
			steps.remove_at(0)
	_look_s -= delta
	if _look_s <= 0.0:
		_look_s = LOOK_EVERY_S
		_open = _is_open(body, leader, exclude)
	if _open:
		return [leader]
	# The step nearest to him is where he joins the trail.
	var from: Vector3 = body.global_position
	var nearest: int = 0
	for i: int in steps.size():
		if _flat(steps[i], from) <= _flat(steps[nearest], from):
			nearest = i
	if nearest > 0:
		steps = steps.slice(nearest)
	var way: Array[Vector3] = steps.duplicate()
	if way.size() > 1 and _flat(way[0], from) < STEP_M:
		way.remove_at(0)
	way.append(leader)
	return way


func _is_open(body: Node3D, leader: Vector3, exclude: Array[RID]) -> bool:
	if not body.is_inside_tree():
		return true
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(body.global_position + Vector3.UP * EYE_M, leader + Vector3.UP * EYE_M,
			Constants.PHYSICS_LAYER_WORLD)
	query.exclude = exclude
	return body.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

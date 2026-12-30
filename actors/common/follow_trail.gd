class_name FollowTrail
extends RefCounted
## Follows somebody the way he went: round the corner, through the alley, not against the wall that stands between them.
## Remembers where the leader walked and gives the way to him: straight when nothing stands between, else along his
## steps.
## [codeblock]
## steering.waypoints = trail.get_way(self, player.global_position, delta, [get_rid()])
## [/codeblock]

const STEP_M: float = 1.4
const REACHED_M: float = 0.45
const MAX_STEPS: int = 90
const LOOK_EVERY_S: float = 0.3
const ON_TRAIL_M: float = 3.0
const HOP_AFTER_S: float = 4.0
const EYE_M: float = 0.9
## A jump of the leader (car, new place) starts a new trail.
const JUMP_M: float = 12.0

var steps: Array[Vector3] = []
var _open: bool = true
var _look_s: float = 0.0
var _hop_step: Vector3 = Vector3.INF
var _hop_best: float = INF
var _hop_s: float = 0.0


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
	# Between two steps: on to the next one.
	if steps.size() > 1 and _flat(steps[1], from) < _flat(steps[1], steps[0]):
		steps.remove_at(0)
	var way: Array[Vector3] = steps.duplicate()
	while way.size() > 1 and _flat(way[0], from) < REACHED_M:
		way.remove_at(0)
	way.append(leader)
	return way


## The leader jumped over a fence that a follower can't pass: after HOP_AFTER_S seconds without getting nearer he is put
## on the leader's next step (he climbed after him). Vector3.INF = keep walking.
func get_hop(from: Vector3, way: Array[Vector3], delta: float) -> Vector3:
	var left: float = _flat(way[0], from) if way.size() > 1 else 0.0
	if way.size() < 2 or way[0] != _hop_step or left < _hop_best - 0.2:
		_hop_step = way[0] if not way.is_empty() else Vector3.INF
		_hop_best = left
		_hop_s = 0.0
		return Vector3.INF
	_hop_s += delta
	if _hop_s < HOP_AFTER_S:
		return Vector3.INF
	_hop_s = 0.0
	return way[0]


## Velocity on the trail: his steps are a way that people can walk, so no feeling round obstacles (a narrow gate would
## look closed). ZERO when he is off the trail or it is open ground: then the usual steering leads.
static func get_velocity(from: Vector3, way: Array[Vector3], speed: float) -> Vector3:
	if way.size() < 2 or _flat(way[0], from) > ON_TRAIL_M:
		return Vector3.ZERO
	var to: Vector3 = way[0] - from
	to.y = 0.0
	return to.normalized() * speed if to.length() > 0.05 else Vector3.ZERO


func _is_open(body: Node3D, leader: Vector3, exclude: Array[RID]) -> bool:
	if not body.is_inside_tree():
		return true
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(body.global_position + Vector3.UP * EYE_M, leader + Vector3.UP * EYE_M,
			Constants.PHYSICS_LAYER_WORLD)
	query.exclude = exclude
	return body.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

class_name PerceptionComponent
extends Node
## Simple sight for NPCs: a view cone, a distance and (in the tree) a line-of-sight ray on the world layer.
## Checks its [member targets] every [member check_interval_s] (staggered, not every frame).

## Emitted when a target comes into sight.
signal target_seen(target: Node3D)
## Emitted when a target is no longer seen.
signal target_lost(target: Node3D)

@export var view_distance_m: float = 25.0
@export var fov_deg: float = 140.0
## Anything this close is noticed even behind the back (hearing steps).
@export var hearing_radius_m: float = 4.0
@export var eye_height_m: float = 1.6
@export var check_interval_s: float = 0.25
@export var use_line_of_sight: bool = true
## The body whose position / facing (-Z) is the eye. Defaults to the parent.
@export var body: Node3D

## Nodes to watch (the owner or a mission fills this, e.g. with the player).
var targets: Array[Node3D] = []
## Last position where each seen target was (instance id -> Vector3).
var last_known_positions: Dictionary = {}

var _seen: Dictionary = {}
var _timer_s: float = 0.0


func _ready() -> void:
	if body == null:
		body = get_parent() as Node3D
	_timer_s = randf() * check_interval_s


func _physics_process(delta: float) -> void:
	_timer_s -= delta
	if _timer_s > 0.0:
		return
	_timer_s = check_interval_s
	update_now()


## Checks every target now and emits target_seen / target_lost on changes.
func update_now() -> void:
	if body == null or not body.is_inside_tree():
		return
	for target: Node3D in targets:
		if not is_instance_valid(target) or not target.is_inside_tree():
			continue
		var id: int = target.get_instance_id()
		var seen: bool = can_see(target.global_position)
		if seen:
			last_known_positions[id] = target.global_position
		if seen and not _seen.has(id):
			_seen[id] = true
			target_seen.emit(target)
		elif not seen and _seen.has(id):
			_seen.erase(id)
			target_lost.emit(target)


## True if the point is seen now (cone + distance + line of sight), or heard (very close).
func can_see(point: Vector3) -> bool:
	if body == null:
		return false
	var eye: Vector3 = body.global_position + Vector3.UP * eye_height_m
	var forward: Vector3 = -body.global_basis.z
	if eye.distance_to(point) <= hearing_radius_m:
		return true
	if not is_in_cone(eye, forward, point, fov_deg, view_distance_m):
		return false
	if not use_line_of_sight:
		return true
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye,
			point + Vector3.UP * eye_height_m * 0.5, Constants.PHYSICS_LAYER_WORLD)
	return space.intersect_ray(query).is_empty()


## True if [param point] is inside the cone at [param eye] looking along [param forward].
static func is_in_cone(eye: Vector3, forward: Vector3, point: Vector3, cone_deg: float, max_distance: float) -> bool:
	var to_point: Vector3 = point - eye
	var flat: Vector3 = Vector3(to_point.x, 0.0, to_point.z)
	if to_point.length() > max_distance:
		return false
	if flat.length() < 0.001:
		return true
	var flat_forward: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	var angle: float = rad_to_deg(flat_forward.angle_to(flat.normalized()))
	return angle <= cone_deg * 0.5


## True if the target was seen at the last check.
func is_seeing(target: Node3D) -> bool:
	return _seen.has(target.get_instance_id())

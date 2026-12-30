class_name AISteering
extends RefCounted
## Cheap ground movement for AI people, chosen over a runtime navmesh (see docs/handoff/ai.md: baking a
## navmesh per 500 m chunk costs far more CPU than the old family PC can spare while streaming).
## Context steering: the direct way to the goal is tried first; when blocked, 12 ray probes around it
## pick the open direction closest to the goal. Optional waypoints (from a NavigationServer3D map that
## has regions, or a sidewalk graph given by the world) are followed when present. Detects being stuck
## and side-steps. One instance per actor; call desired_velocity() when the actor thinks.

## Optional way round walls (MissionStage sets it): func(steering: AISteering, from: Vector3, goal: Vector3) -> void.
## Asked in set_goal(); when the straight way is not free it hands over the way a moment later with take_way().
static var way_finder: Callable = Callable()
## Bodies nobody has to walk round: the leaves of unlocked doors, which open for whoever comes (MissionStage keeps it).
static var passable: Array[RID] = []

const PROBE_COUNT: int = 12
const PROBE_HEIGHT_M: float = 0.9
const WAYPOINT_REACHED_M: float = 1.0
## The same on a way round walls and through doors: no cutting of corners.
const TIGHT_REACHED_M: float = 0.4
const STUCK_CHECK_S: float = 1.2
const STUCK_MOVE_M: float = 0.25
const UNSTUCK_S: float = 0.9

## Ray length of the probes (m).
var probe_length_m: float = 2.6
## Physics layers that block walking.
var collision_mask: int = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
## Path to follow (world points); the first is the next one.
var waypoints: Array[Vector3] = []
## Direction chosen last time (smooths the choice).
var last_direction: Vector3 = Vector3.ZERO
## Side of the current detour round an obstacle: +1 / -1, 0 = going straight.
var detour_side: float = 0.0
## Half the body width: the shoulder lines are probed too (0 = centre ray only).
var body_radius_m: float = 0.32
## Use NavigationServer3D paths when the world's navigation map has regions.
var use_navigation_map: bool = true

var _reached_m: float = WAYPOINT_REACHED_M
var _stuck_timer: float = 0.0
var _stuck_from: Vector3 = Vector3.ZERO
var _unstuck_left: float = 0.0
var _unstuck_direction: Vector3 = Vector3.ZERO


## Sets a goal: asks the navigation map for a path when it has regions; otherwise the goal is the
## only waypoint. Returns the number of waypoints.
func set_goal(body: Node3D, goal: Vector3) -> int:
	waypoints.clear()
	_reached_m = WAYPOINT_REACHED_M
	_stuck_timer = 0.0
	if body != null and body.is_inside_tree():
		_stuck_from = body.global_position
	if use_navigation_map and body != null and body.is_inside_tree():
		var map: RID = body.get_world_3d().navigation_map
		if map.is_valid() and not NavigationServer3D.map_get_regions(map).is_empty():
			var path: PackedVector3Array = NavigationServer3D.map_get_path(map, body.global_position, goal, true)
			for i: int in range(1, path.size()):
				waypoints.append(path[i])
	if waypoints.is_empty() and way_finder.is_valid() and body != null and body.is_inside_tree():
		way_finder.call(self, body.global_position, goal)
	if waypoints.is_empty():
		waypoints.append(goal)
	return waypoints.size()


## A way that was looked for in the background ([param way] ends at the goal). Ignored when the goal changed meanwhile.
func take_way(goal: Vector3, way: PackedVector3Array) -> void:
	if way.is_empty() or waypoints.is_empty() or not waypoints[-1].is_equal_approx(goal):
		return
	waypoints.assign(way)
	waypoints[-1] = goal
	_reached_m = TIGHT_REACHED_M
	detour_side = 0.0


## The next point to walk to (the goal when there are no waypoints left).
func get_next_point(from: Vector3) -> Vector3:
	while waypoints.size() > 1 and _flat_distance(from, waypoints[0]) < _reached_m:
		waypoints.remove_at(0)
	return waypoints[0] if not waypoints.is_empty() else from


## True when the last waypoint is within [param tolerance_m].
func is_arrived(from: Vector3, tolerance_m: float = WAYPOINT_REACHED_M) -> bool:
	return waypoints.is_empty() or (waypoints.size() == 1 and _flat_distance(from, waypoints[0]) <= tolerance_m)


## Horizontal velocity towards the next waypoint at [param speed], around obstacles.
## [param think_delta] = time since the last call (for the stuck check). [param exclude] = own RIDs.
func desired_velocity(body: CharacterBody3D, speed: float, think_delta: float, exclude: Array[RID] = []) -> Vector3:
	if body == null or not body.is_inside_tree() or waypoints.is_empty():
		return Vector3.ZERO
	var from: Vector3 = body.global_position
	var target: Vector3 = get_next_point(from)
	var to_target: Vector3 = target - from
	to_target.y = 0.0
	if to_target.length() < 0.05:
		return Vector3.ZERO
	var goal_direction: Vector3 = to_target.normalized()
	if _update_stuck(from, think_delta):
		return _unstuck_direction * speed
	var direction: Vector3 = choose_direction(body.get_world_3d().direct_space_state, from, goal_direction,
			minf(probe_length_m, to_target.length() + 0.5), exclude)
	last_direction = direction
	return direction * speed


## Picks the open direction closest to [param goal_direction] (pure physics query, used by tests).
## When the straight way is blocked it keeps going round on the same side until the way is open again
## (no dithering in front of a car or a wall).
func choose_direction(space: PhysicsDirectSpaceState3D, from: Vector3, goal_direction: Vector3,
		probe_m: float, exclude: Array[RID] = []) -> Vector3:
	if _is_open(space, from, goal_direction, probe_m, exclude):
		detour_side = 0.0
		return goal_direction
	if detour_side != 0.0:
		for i: int in range(1, PROBE_COUNT):
			var turned: Vector3 = goal_direction.rotated(Vector3.UP, detour_side * TAU * float(i) / float(PROBE_COUNT))
			if _is_open(space, from, turned, probe_length_m, exclude):
				return turned
		detour_side = 0.0
	var best: Vector3 = Vector3.ZERO
	var best_score: float = -INF
	for i: int in PROBE_COUNT:
		var angle: float = TAU * float(i) / float(PROBE_COUNT)
		var direction: Vector3 = goal_direction.rotated(Vector3.UP, angle)
		if not _is_open(space, from, direction, probe_length_m, exclude):
			continue
		var score: float = direction.dot(goal_direction) + 0.35 * direction.dot(last_direction)
		if score > best_score:
			best_score = score
			best = direction
	if best != Vector3.ZERO:
		detour_side = 1.0 if goal_direction.cross(best).y >= 0.0 else -1.0
	return best


## Clears waypoints and the stuck state.
func clear() -> void:
	waypoints.clear()
	detour_side = 0.0
	_unstuck_left = 0.0
	_stuck_timer = 0.0


func _is_open(space: PhysicsDirectSpaceState3D, from: Vector3, direction: Vector3, length: float, exclude: Array[RID]) -> bool:
	var origin: Vector3 = from + Vector3.UP * PROBE_HEIGHT_M
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + direction * length, collision_mask)
	query.exclude = exclude if passable.is_empty() else exclude + passable
	if not space.intersect_ray(query).is_empty():
		return false
	if body_radius_m <= 0.0:
		return true
	# The body is wider than a ray: the two shoulder lines must be free too (no catching on corners).
	var side: Vector3 = direction.cross(Vector3.UP).normalized() * body_radius_m
	for offset: Vector3 in [side, -side]:
		query.from = origin + offset
		query.to = origin + offset + direction * length
		if not space.intersect_ray(query).is_empty():
			return false
	return true


func _update_stuck(from: Vector3, think_delta: float) -> bool:
	if _unstuck_left > 0.0:
		_unstuck_left -= think_delta
		return true
	_stuck_timer += think_delta
	if _stuck_timer < STUCK_CHECK_S:
		return false
	var moved: float = _flat_distance(from, _stuck_from)
	_stuck_timer = 0.0
	_stuck_from = from
	if moved >= STUCK_MOVE_M:
		return false
	var side: float = 1.0 if randf() < 0.5 else -1.0
	var base: Vector3 = last_direction if last_direction != Vector3.ZERO else Vector3.FORWARD
	_unstuck_direction = base.rotated(Vector3.UP, side * PI * 0.5)
	_unstuck_left = UNSTUCK_S
	return true


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

class_name KidSafety
extends RefCounted
## The "kids are never in the line of fire" rule (CLAUDE.md §2, partE §1.7) as one shared check.
## Every weapon, every AI shooter and every partner calls is_kid_in_line() before a shot; when it is
## true the trigger is blocked. A kid is any Node3D in the group "kids" (court boys, lookouts, crowd
## boys, gang kids) or the body of an ArrestableComponent with is_child. Hidden kids count too
## (fail-safe: when in doubt, do not shoot).

## Group every boy joins (LIFE and the AI agents use the same name).
const KIDS_GROUP: StringName = &"kids"
## Height of the chest point that is tested (m above the kid's origin).
const KID_CHEST_HEIGHT_M: float = 1.0
## Free space around the line (m) at the muzzle; it widens with distance (spread of a miss).
const LINE_RADIUS_M: float = 1.2
const SPREAD_PER_M: float = 0.03
## A bullet that misses goes on: the line is checked this far past the target too.
const EXTRA_PAST_TARGET_M: float = 15.0


## True when a kid is near the line of fire from [param from] to [param to] (and past it): the
## trigger is blocked. [param tree] defaults to the running SceneTree (Engine.get_main_loop()).
static func is_kid_in_line(from: Vector3, to: Vector3, radius_m: float = LINE_RADIUS_M,
		extra_m: float = EXTRA_PAST_TARGET_M, tree: SceneTree = null) -> bool:
	var scene_tree: SceneTree = tree if tree != null else Engine.get_main_loop() as SceneTree
	if scene_tree == null:
		return false
	for point: Vector3 in get_kid_points(scene_tree):
		if is_point_near_line(point, from, to, radius_m, extra_m):
			return true
	return false


## Chest points of every kid in the tree.
static func get_kid_points(tree: SceneTree) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for node: Node in tree.get_nodes_in_group(KIDS_GROUP):
		var kid: Node3D = node as Node3D
		if kid != null and kid.is_inside_tree():
			points.append(kid.global_position + Vector3.UP * KID_CHEST_HEIGHT_M)
	for node: Node in tree.get_nodes_in_group(ArrestableComponent.GROUP):
		var comp: ArrestableComponent = node as ArrestableComponent
		if comp != null and comp.is_child and comp.body != null and comp.body.is_inside_tree():
			points.append(comp.body.global_position + Vector3.UP * KID_CHEST_HEIGHT_M)
	return points


## Pure geometry (unit-tested): is [param point] within the widening tube around the shot line?
## Points behind the muzzle never count.
static func is_point_near_line(point: Vector3, from: Vector3, to: Vector3,
		radius_m: float = LINE_RADIUS_M, extra_m: float = EXTRA_PAST_TARGET_M) -> bool:
	var line: Vector3 = to - from
	var length: float = line.length()
	if length < 0.001:
		return point.distance_to(from) <= radius_m
	var direction: Vector3 = line / length
	var along: float = (point - from).dot(direction)
	if along < 0.0 or along > length + extra_m:
		return false
	var closest: Vector3 = from + direction * along
	var allowed: float = radius_m + along * SPREAD_PER_M
	return point.distance_to(closest) <= allowed

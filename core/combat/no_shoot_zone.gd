class_name NoShootZone
extends Node3D
## A place where nobody shoots (partE §1.7, CLAUDE.md §2): the basketball court, the youth club, the school,
## the quarry's explosives store. The player's trigger is blocked with a sign, partners hold their fire and
## suspects do not fire into it or out of it (they run, fight by hand or give up).
## Put one as a child of the place; a box ([member size], centred, on the ground) or a circle ([member radius_m]).

const GROUP: StringName = &"no_shoot_zones"
const REASON_KIDS: StringName = &"kids"
const REASON_DANGER: StringName = &"explosives"

@export var size: Vector3 = Vector3(20.0, 8.0, 20.0)
## > 0 = a circle instead of the box.
@export var radius_m: float = 0.0
## &"kids" (club, court, school) or &"explosives" (quarry store): picks the text of the sign.
@export var reason: StringName = REASON_KIDS
@export var enabled: bool = true


## Builds a zone in code: NoShootZone.make(parent, centre, size, reason).
static func make(parent: Node, center: Vector3, zone_size: Vector3, zone_reason: StringName = REASON_KIDS,
		yaw: float = 0.0) -> NoShootZone:
	var zone: NoShootZone = NoShootZone.new()
	zone.name = "NoShootZone"
	zone.size = zone_size
	zone.reason = zone_reason
	zone.position = center
	zone.rotation.y = yaw
	parent.add_child(zone)
	return zone


func _ready() -> void:
	add_to_group(GROUP)


## True when [param point] (world) lies inside.
func has_point(point: Vector3) -> bool:
	if not enabled or not is_inside_tree():
		return false
	var local: Vector3 = to_local(point)
	if local.y < -2.0 or local.y > size.y:
		return false
	if radius_m > 0.0:
		return Vector2(local.x, local.z).length() <= radius_m
	return absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.z * 0.5


## The zone that holds [param point], or null.
static func find_at(point: Vector3, tree: SceneTree = null) -> NoShootZone:
	var scene_tree: SceneTree = tree if tree != null else Engine.get_main_loop() as SceneTree
	if scene_tree == null:
		return null
	for node: Node in scene_tree.get_nodes_in_group(GROUP):
		var zone: NoShootZone = node as NoShootZone
		if zone != null and zone.has_point(point):
			return zone
	return null


## The zone a shot from [param from] to [param to] starts in, ends in or crosses, or null.
static func find_on_line(from: Vector3, to: Vector3, tree: SceneTree = null) -> NoShootZone:
	var scene_tree: SceneTree = tree if tree != null else Engine.get_main_loop() as SceneTree
	if scene_tree == null:
		return null
	var zones: Array[Node] = scene_tree.get_nodes_in_group(GROUP)
	if zones.is_empty():
		return null
	var steps: int = clampi(int(from.distance_to(to) / 2.0) + 1, 1, 60)
	for i: int in steps + 1:
		var point: Vector3 = from.lerp(to, float(i) / float(steps))
		for node: Node in zones:
			var zone: NoShootZone = node as NoShootZone
			if zone != null and zone.has_point(point):
				return zone
	return null

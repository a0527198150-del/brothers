class_name AirSight
extends RefCounted
## What a camera in the air really sees: nodes of some groups inside its picture, near enough, nothing in between.
## Used by the helicopter's camera, the drone and missions ("find all three people with the drone").


static func visible_targets(camera: Camera3D, groups: Array[StringName], max_m: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if camera == null or not camera.is_inside_tree():
		return out
	for group: StringName in groups:
		for node: Node in camera.get_tree().get_nodes_in_group(group):
			var t: Node3D = node as Node3D
			if t != null and not out.has(t) and sees(camera, t, max_m):
				out.append(t)
	return out


## Is the middle of [param target] in the picture and in plain sight?
static func sees(camera: Camera3D, target: Node3D, max_m: float) -> bool:
	var at: Vector3 = target.global_position + Vector3.UP * 1.0
	if not target.is_visible_in_tree() or camera.global_position.distance_to(at) > max_m or not camera.is_position_in_frustum(at):
		return false
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(camera.global_position, at, Constants.PHYSICS_LAYER_WORLD)
	var own: CollisionObject3D = target as CollisionObject3D
	if own != null:
		q.exclude = [own.get_rid()]
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(at) < 1.6

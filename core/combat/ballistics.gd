class_name Ballistics
extends RefCounted
## Where a round goes (partE §1.4, §2.1): one ray over world, vehicles and people. Cartons and glass let rounds
## through, wood stops the first ones, concrete, containers and the engine block stop them always; a car's doors
## stop only half (a car is safe cover only behind the engine and the front wheel).

const MASK: int = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES | Constants.PHYSICS_LAYER_CHARACTERS
const MASK_COVER: int = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
## Cars drive toward +Z: what lies in front of this local z is engine and front wheel.
const ENGINE_FROM_Z: float = 0.85
const DOOR_PASS_CHANCE: float = 0.5
const MAX_PASSES: int = 3
const META_SURFACE: StringName = &"surface"


## Follows a round. Returns {point, normal, collider, material, person (Node3D or null), distance, passed
## (things it went through), missed (true = it hit nothing)}.
static func trace(space: PhysicsDirectSpaceState3D, from: Vector3, direction: Vector3, max_range: float,
		exclude: Array[RID], rng: RandomNumberGenerator, damage: float = 40.0) -> Dictionary:
	var dir: Vector3 = direction.normalized()
	var start: Vector3 = from
	var skip: Array[RID] = exclude.duplicate()
	var passed: int = 0
	var end: Vector3 = from + dir * max_range
	while true:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start, end, MASK, skip)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return {"point": end, "normal": -dir, "collider": null, "material": &"", "person": null, "distance": max_range,
				"passed": passed, "missed": true}
		var collider: Object = hit["collider"] as Object
		var point: Vector3 = hit["position"] as Vector3
		var material: StringName = get_material(hit)
		# A real vehicle feels it: tyres burst, sheet metal and engine suffer (rounds that only aim carry no damage).
		if damage > 0.0 and collider is DrivableVehicle:
			(collider as DrivableVehicle).damage.apply_bullet(point)
		if passed < MAX_PASSES and _goes_through(collider, point, material, damage, rng):
			passed += 1
			skip.append(hit["rid"] as RID)
			start = point
			continue
		return {"point": point, "normal": hit["normal"], "collider": collider, "material": material,
			"person": get_person(collider), "distance": from.distance_to(point), "passed": passed, "missed": false}
	return {}


## The person a collider belongs to (a CharacterBody3D with a health component), or null.
static func get_person(collider: Object) -> Node3D:
	var body: CharacterBody3D = collider as CharacterBody3D
	if body != null and body.collision_layer & Constants.PHYSICS_LAYER_CHARACTERS != 0:
		return body
	return null


## concrete, metal, wood, glass, dirt or soft: meta "surface" on the collider, else a sensible guess.
static func get_material(hit: Dictionary) -> StringName:
	var node: Node = hit.get("collider") as Node
	if node == null:
		return &"concrete"
	if node.has_meta(META_SURFACE):
		return StringName(str(node.get_meta(META_SURFACE)))
	if node is CharacterBody3D:
		return &"soft"
	if node is CollisionObject3D and (node as CollisionObject3D).collision_layer & Constants.PHYSICS_LAYER_VEHICLES != 0:
		return &"metal"
	return &"concrete"


## True when nothing solid (world, cars) is between two points; smoke counts only with [param with_smoke].
static func has_line(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID] = [],
		with_smoke: bool = false) -> bool:
	if with_smoke and SmokeCloud.is_between(from, to):
		return false
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, MASK_COVER, exclude)
	return space.intersect_ray(query).is_empty()


static func _goes_through(collider: Object, point: Vector3, material: StringName, damage: float,
		rng: RandomNumberGenerator) -> bool:
	if collider is BreakableCover:
		return (collider as BreakableCover).take_bullet(damage, point)
	if material == &"glass":
		return true
	var node: Node3D = collider as Node3D
	if node is CollisionObject3D and (node as CollisionObject3D).collision_layer & Constants.PHYSICS_LAYER_VEHICLES != 0:
		if node.to_local(point).z >= ENGINE_FROM_Z:
			return false
		return rng.randf() < DOOR_PASS_CHANCE
	return false

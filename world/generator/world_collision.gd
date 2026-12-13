class_name WorldCollision
extends StaticBody3D
## One static body for the solid parts of a world scene (ground, raised sidewalks, buildings, poles),
## on the "world" physics layer. Only simple shapes (boxes, cylinders), no trimesh, so the player car
## and the characters get cheap, stable contacts.


func _init() -> void:
	name = "Collision"
	collision_layer = Constants.PHYSICS_LAYER_WORLD
	collision_mask = 0


## Adds a box with its centre at [param center] (turned by [param yaw] radians around Y).
func add_box(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	cs.position = center
	cs.rotation.y = yaw
	add_child(cs)


## Adds an axis-aligned box between two opposite corners.
func add_box_between(corner_a: Vector3, corner_b: Vector3) -> void:
	add_box((corner_a + corner_b) * 0.5, (corner_b - corner_a).abs())


## Adds an upright cylinder (lamp post, signal mast) standing on [param base].
func add_pole(base: Vector3, radius: float, height: float) -> void:
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	cs.position = base + Vector3(0.0, height * 0.5, 0.0)
	add_child(cs)

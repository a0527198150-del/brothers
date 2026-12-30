extends TestCase
## Walking people get over door sills and stairs, and not over walls.


func _make_box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.position = at
	return body


func _walk_against(step_m: float) -> float:
	var root: Node3D = Node3D.new()
	add_child(root)
	root.position = Vector3(0.0, 400.0, 0.0)
	root.add_child(_make_box(Vector3(20.0, 1.0, 20.0), Vector3(0.0, -0.5, 0.0)))
	root.add_child(_make_box(Vector3(6.0, step_m, 6.0), Vector3(0.0, step_m * 0.5, -5.0)))
	var body: CharacterBody3D = CharacterBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	body.collision_mask = Constants.PHYSICS_LAYER_WORLD
	root.add_child(body)
	for i: int in 3:
		await get_tree().physics_frame
	var wish: Vector3 = Vector3(0.0, 0.0, -4.0)
	for i: int in 40:
		body.velocity = Vector3(wish.x, 0.0 if body.is_on_floor() else body.velocity.y - 0.3, wish.z)
		body.move_and_slide()
		StepClimb.climb(body, wish)
		await get_tree().physics_frame
	var height: float = body.position.y
	root.free()
	return height


func test_sill_and_stair_are_climbed() -> void:
	assert_near(await _walk_against(0.16), 0.16, 0.04, "the sill of a shop")
	assert_near(await _walk_against(0.3), 0.3, 0.05, "a high step")


func test_wall_is_not_climbed() -> void:
	assert_near(await _walk_against(0.8), 0.0, 0.05, "a low wall stops them")

extends TestCase
## Procedural people: draw calls, heights, boys, every pose runs, meshes shared between equal looks.

const MAX_DRAW_CALLS: int = 12


func test_officer_draw_calls_and_parts() -> void:
	var model: HumanModel = HumanModel.new()
	model.look = HumanLook.police_officer()
	add_child(model)
	assert_true(model.get_draw_call_count() >= 1, "has a mesh")
	assert_true(model.get_draw_call_count() <= MAX_DRAW_CALLS, "at most 12 draw calls")
	assert_eq(model.get_draw_call_count(), 2, "matte + silver")
	assert_eq(model.skeleton.get_bone_count(), HumanMeshBuilder.BONE_COUNT, "17 bones")
	model.queue_free()


func test_every_pose_animates() -> void:
	var model: HumanModel = HumanModel.new()
	model.look = HumanLook.partner_meir()
	add_child(model)
	for pose: int in HumanModel.Pose.size():
		model.set_pose(pose as HumanModel.Pose)
		model.move_speed = 3.0
		model.animate(0.1)
		model.animate(0.1)
	model.set_pose(HumanModel.Pose.PRONE)
	model.snap_pose()
	var hips_y: float = model.skeleton.get_bone_pose_position(HumanMeshBuilder.Bone.HIPS).y
	assert_true(hips_y < 0.4, "prone hips near the ground: %f" % hips_y)
	model.queue_free()


func test_boy_is_smaller() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	for i: int in 10:
		var look: HumanLook = HumanLook.random_boy(rng)
		assert_eq(look.age, HumanLook.Age.BOY, "boy")
		assert_true(look.height_m >= HumanLook.BOY_HEIGHT_MIN_M and look.height_m <= HumanLook.BOY_HEIGHT_MAX_M,
				"boy height")
		assert_eq(look.beard, HumanLook.Beard.NONE, "no beard")
	var boy_joints: PackedVector3Array = HumanMeshBuilder.compute_joints(HumanLook.random_boy(rng))
	var man_joints: PackedVector3Array = HumanMeshBuilder.compute_joints(HumanLook.police_officer())
	assert_true(boy_joints[HumanMeshBuilder.Bone.HEAD].y < man_joints[HumanMeshBuilder.Bone.HEAD].y, "shorter")


func test_mesh_is_shared_for_same_look() -> void:
	var a: ArrayMesh = HumanMeshBuilder.build_mesh(HumanLook.police_officer())
	var b: ArrayMesh = HumanMeshBuilder.build_mesh(HumanLook.police_officer())
	assert_true(a == b, "cached mesh")
	var civilian_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	civilian_rng.seed = 11
	var civilian: HumanLook = HumanLook.random_civilian(civilian_rng)
	civilian.outfit = HumanLook.Outfit.CIVILIAN
	assert_true(HumanMeshBuilder.build_mesh(civilian).get_surface_count() <= MAX_DRAW_CALLS, "civilian budget")


func test_walk_emits_footsteps() -> void:
	var model: HumanModel = HumanModel.new()
	model.look = HumanLook.police_officer()
	add_child(model)
	var steps: Array[int] = [0]
	model.footstep.connect(func(_left: bool) -> void: steps[0] += 1)
	model.move_speed = 2.0
	for i: int in 120:
		model.animate(1.0 / 60.0)
	assert_true(steps[0] >= 2, "footsteps while walking: %d" % steps[0])
	model.queue_free()

extends TestCase
## VISUALS: procedural people (HumanMeshBuilder) and the police emblem atlas (HumanEmblemAtlas).

## Upper bound of vertices per person mesh (crowds share meshes; far people use the generated LODs).
const MAX_PERSON_VERTICES: int = 9000
const MIN_LOD_COUNT: int = 2
const OUTLINE_MIN_AREA: float = 0.3


func test_officer_two_draw_calls_with_lods() -> void:
	var mesh: ArrayMesh = HumanMeshBuilder.build_mesh(HumanLook.police_officer())
	assert_eq(mesh.get_surface_count(), 2, "officer = matte + detail (emblem / silver) surfaces")
	var vertices: int = 0
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		vertices += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	assert_true(vertices > 2000 and vertices <= MAX_PERSON_VERTICES, "officer vertices %d" % vertices)
	var surface: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), HumanMeshBuilder.SURFACE_MATTE)
	var lods: Array = surface.get("lods", [])
	assert_true(lods.size() >= MIN_LOD_COUNT, "matte surface has %d LODs (far people are cheap)" % lods.size())


func test_limbs_are_continuous_and_blend_at_the_joints() -> void:
	var mesh: ArrayMesh = HumanMeshBuilder.build_mesh(HumanLook.partner_rafi())
	var arrays: Array = mesh.surface_get_arrays(HumanMeshBuilder.SURFACE_MATTE)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var elbow_pairs: int = 0
	var knee_pairs: int = 0
	for i: int in range(0, bones.size(), 4):
		if weights[i + 1] < 0.4:
			continue
		var pair: Vector2i = Vector2i(mini(bones[i], bones[i + 1]), maxi(bones[i], bones[i + 1]))
		if pair == Vector2i(HumanMeshBuilder.Bone.UPPER_ARM_R, HumanMeshBuilder.Bone.FOREARM_R):
			elbow_pairs += 1
		if pair == Vector2i(HumanMeshBuilder.Bone.THIGH_L, HumanMeshBuilder.Bone.SHIN_L):
			knee_pairs += 1
	assert_true(elbow_pairs >= HumanMeshBuilder.LIMB_SEGMENTS, "elbow ring shared by both arm bones (%d)" % elbow_pairs)
	assert_true(knee_pairs >= HumanMeshBuilder.LIMB_SEGMENTS, "knee ring shared by thigh and shin (%d)" % knee_pairs)


func test_ring_positions_sorted_and_merged() -> void:
	var values: Array[float] = [0.0, 0.25, 0.21, 1.0, 0.5, 0.75, 0.74]
	var out: Array[float] = HumanMeshBuilder._descending_unique(values)
	for i: int in range(1, out.size()):
		assert_true(out[i - 1] - out[i] > HumanMeshBuilder.LIMB_RING_MIN_STEP, "descending with a gap")
	assert_eq(out[0], 1.0, "largest first")
	assert_eq(out[out.size() - 1], 0.0, "smallest last")


func test_mesh_cached_per_look() -> void:
	var a: ArrayMesh = HumanMeshBuilder.build_mesh(HumanLook.partner_rafi())
	var b: ArrayMesh = HumanMeshBuilder.build_mesh(HumanLook.partner_rafi())
	assert_true(a == b, "same look -> same shared mesh")


func test_boy_proportions() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var boy: HumanLook = HumanLook.random_boy(rng)
	var man: HumanLook = HumanLook.cadet()
	var boy_aabb: AABB = HumanMeshBuilder.build_mesh(boy).get_aabb()
	var man_aabb: AABB = HumanMeshBuilder.build_mesh(man).get_aabb()
	assert_true(boy_aabb.size.y < man_aabb.size.y, "boy is shorter")
	# Head joint to crown relative to the body height: a boy's head is bigger for his size.
	var boy_joints: PackedVector3Array = HumanMeshBuilder.compute_joints(boy)
	var man_joints: PackedVector3Array = HumanMeshBuilder.compute_joints(man)
	var boy_ratio: float = (boy_aabb.end.y - boy_joints[HumanMeshBuilder.Bone.HEAD].y) / boy_aabb.size.y
	var man_ratio: float = (man_aabb.end.y - man_joints[HumanMeshBuilder.Bone.HEAD].y) / man_aabb.size.y
	assert_true(boy_ratio > man_ratio, "boy head ratio %.3f > man %.3f" % [boy_ratio, man_ratio])


func test_police_uniform_carries_the_emblem() -> void:
	assert_true(_uses_region(HumanLook.police_officer(), HumanEmblemAtlas.UV_PATCH), "officer: shoulder patch")
	assert_true(_uses_region(HumanLook.police_officer(), HumanEmblemAtlas.UV_BADGE), "officer: chest / cap badge")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	assert_false(_uses_region(HumanLook.random_civilian(rng), HumanEmblemAtlas.UV_PATCH), "civilian: no patch")


func test_emblem_outline_and_atlas() -> void:
	for region: HumanEmblemAtlas.Region in [HumanEmblemAtlas.Region.PATCH, HumanEmblemAtlas.Region.BADGE]:
		var outline: PackedVector2Array = HumanEmblemAtlas.get_outline(region)
		assert_eq(outline.size(), HumanEmblemAtlas.OUTLINE_POINTS, "outline points")
		var area2: float = 0.0
		for i: int in outline.size():
			var p: Vector2 = outline[i]
			var q: Vector2 = outline[(i + 1) % outline.size()]
			area2 += p.x * q.y - q.x * p.y
			assert_true(absf(p.x) <= 0.5 and absf(p.y) <= 0.5, "outline point inside its card")
		assert_true(absf(area2) * 0.5 > OUTLINE_MIN_AREA, "outline area %.3f" % (absf(area2) * 0.5))
	var img: Image = HumanEmblemAtlas.get_texture().get_image()
	assert_eq(img.get_width(), HumanEmblemAtlas.SIZE_PX, "atlas size")
	# The patch field is navy (blue above red and green) and the plain lower half is silver metal.
	var field: Color = img.get_pixel(HumanEmblemAtlas.HALF_PX / 2, HumanEmblemAtlas.HALF_PX / 2 + 30)
	assert_true(field.b > field.r and field.b > field.g, "patch field is navy: %s" % field)
	var plain: Color = img.get_pixel(HumanEmblemAtlas.HALF_PX, HumanEmblemAtlas.SIZE_PX - 10)
	assert_true(plain.a > 0.5, "plain silver area is metallic")


func _uses_region(look: HumanLook, rect: Rect2) -> bool:
	var mesh: ArrayMesh = HumanMeshBuilder.build_mesh(look)
	if mesh.get_surface_count() <= HumanMeshBuilder.SURFACE_METAL:
		return false
	var arrays: Array = mesh.surface_get_arrays(HumanMeshBuilder.SURFACE_METAL)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var inner: Rect2 = rect.grow(-0.05)
	for uv: Vector2 in uvs:
		if inner.has_point(uv):
			return true
	return false

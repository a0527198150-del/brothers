extends TestCase
## VISUALS: building dressing (air conditioners, balconies, downpipes) and the street materials.

## Triangle budget of one big building (6 floors, 20 m front) with every option on.
const MAX_BUILDING_TRIANGLES: int = 9000


func test_hash_is_deterministic_and_in_range() -> void:
	for f: int in 6:
		for k: int in 8:
			var h: float = BuildingKit._hash01(0.37, f, k)
			assert_true(h >= 0.0 and h < 1.0, "hash in [0, 1)")
			assert_eq(h, BuildingKit._hash01(0.37, f, k), "same window -> same value")


func test_building_is_deterministic_and_within_budget() -> void:
	var spec: BuildingKit.Spec = BuildingKit.Spec.new()
	spec.width = 20.0
	spec.depth = 18.0
	spec.floors = 6
	spec.has_fire_escape = false
	spec.has_water_tank = true
	spec.random_value = 0.61
	var a: int = _triangles(BuildingKit.build(spec, "A"))
	var b: int = _triangles(BuildingKit.build(spec, "B"))
	assert_eq(a, b, "same spec -> same mesh")
	assert_true(a > 0 and a <= MAX_BUILDING_TRIANGLES, "building triangles %d" % a)
	spec.has_fire_escape = true
	var c: int = _triangles(BuildingKit.build(spec, "C"))
	assert_true(c > 0 and c <= MAX_BUILDING_TRIANGLES, "with fire escape %d" % c)


func test_street_materials() -> void:
	var asphalt: ShaderMaterial = WorldMaterials.get_material(&"asphalt") as ShaderMaterial
	assert_not_null(asphalt, "asphalt material")
	if asphalt != null:
		var details: float = asphalt.get_shader_parameter(&"street_details")
		assert_eq(details, 1.0, "asphalt gets manholes, patches and cracks")
	var sidewalk: ShaderMaterial = WorldMaterials.get_material(&"sidewalk") as ShaderMaterial
	if sidewalk != null:
		var none: Variant = sidewalk.get_shader_parameter(&"street_details")
		assert_true(none == null or float(none) == 0.0, "no manholes on the sidewalk")
	var shutter: StandardMaterial3D = WorldMaterials.get_material(&"shutter") as StandardMaterial3D
	assert_not_null(shutter, "shutter material")
	if shutter != null:
		assert_not_null(shutter.albedo_texture, "shutter ribs texture")
		assert_near(shutter.uv1_scale.y, WorldMaterials.SHUTTER_RIBS_PER_M, 0.001, "ribs per metre")


func _triangles(node: Node3D) -> int:
	var total: int = 0
	for child: Node in node.get_children():
		var mi: MeshInstance3D = child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s: int in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			else:
				total += indices.size() / 3
	node.free()
	return total

extends TestCase
## District generator: determinism, merged tiles, generated files.


func test_layout_is_deterministic() -> void:
	var a: DistrictLayout = DistrictLayoutSouth.build(7)
	var b: DistrictLayout = DistrictLayoutSouth.build(7)
	assert_eq(str(a.lots), str(b.lots), "same seed -> same lots")
	var c: DistrictLayout = DistrictLayoutSouth.build(8)
	assert_true(str(a.lots) != str(c.lots), "another seed -> other lots")


func test_plan_is_deterministic() -> void:
	var lay: DistrictLayout = DistrictLayoutSouth.build()
	for coord: Vector2i in lay.chunks:
		var p1: Array[Dictionary] = DistrictGenerator.plan_chunk(lay, coord)
		var p2: Array[Dictionary] = DistrictGenerator.plan_chunk(lay, coord)
		assert_true(p1.size() > 20, "chunk %s has buildings" % str(coord))
		assert_eq(str(p1), str(p2), "same seed -> same plan for %s" % str(coord))


func test_built_chunk_is_merged_and_stable() -> void:
	var lay: DistrictLayout = DistrictLayoutSouth.build()
	var coord: Vector2i = Vector2i(3, 3)
	var a: DistrictChunk = DistrictGenerator.build_chunk(lay, coord, false)
	var b: DistrictChunk = DistrictGenerator.build_chunk(lay, coord, false)
	var tiles: int = DistrictGenerator.TILES_PER_SIDE * DistrictGenerator.TILES_PER_SIDE
	assert_true(a.get_tile_mesh_count() <= tiles * 3, "at most 3 merged meshes per tile (flat, solid, detail)")
	assert_eq(a.get_tile_mesh_count(), b.get_tile_mesh_count(), "same tile count twice")
	assert_eq(_vertex_total(a), _vertex_total(b), "same vertex count twice")
	assert_not_null(a.get_node_or_null(^"StationLot"), "station lot placeholder in chunk (3, 3)")
	assert_true(a.camera_ids.has(&"south_station_entrance"), "station camera registered by its chunk")
	assert_true(a.sign_positions.size() > 0, "street signs at the corners")
	a.free()
	b.free()


func test_generated_files_exist() -> void:
	var lay: DistrictLayout = DistrictLayoutSouth.build()
	var tiles: int = DistrictGenerator.TILES_PER_SIDE * DistrictGenerator.TILES_PER_SIDE
	for coord: Vector2i in lay.chunks:
		assert_true(ResourceLoader.exists(DistrictGenerator.chunk_scene_path(coord)), "scene of %s" % str(coord))
		for t: int in tiles:
			assert_true(ResourceLoader.exists(DistrictGenerator.hlod_mesh_path(coord, t)), "HLOD %s t%d" % [str(coord), t])


func _vertex_total(chunk: DistrictChunk) -> int:
	var n: int = 0
	for child: Node in chunk.get_children():
		if child is MeshInstance3D and child.has_meta(&"tile"):
			var m: Mesh = (child as MeshInstance3D).mesh
			for s: int in m.get_surface_count():
				n += (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n

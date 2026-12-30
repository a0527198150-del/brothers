extends TestCase
## District generator: the same seed gives the same layout, plans and baked chunk; a chunk is a few merged meshes plus
## boxes; every chunk of the city has its two generated files in the current format.


func test_layout_is_deterministic() -> void:
	var a: DistrictLayout = LayoutSouthQuarter.build(7)
	var b: DistrictLayout = LayoutSouthQuarter.build(7)
	assert_eq(str(a.lots), str(b.lots), "same seed -> same lots")
	var c: DistrictLayout = LayoutSouthQuarter.build(8)
	assert_true(str(a.lots) != str(c.lots), "another seed -> other lots")


func test_plan_is_deterministic() -> void:
	var lay: DistrictLayout = LayoutSouthQuarter.build()
	for coord: Vector2i in lay.chunks:
		var p1: Array[Dictionary] = DistrictGenerator.plan_chunk(lay, coord)
		var p2: Array[Dictionary] = DistrictGenerator.plan_chunk(lay, coord)
		assert_true(p1.size() > 20, "chunk %s has buildings" % str(coord))
		assert_eq(str(p1), str(p2), "same seed -> same plan for %s" % str(coord))


func test_built_chunk_is_merged_and_stable() -> void:
	var city: CityLayout = CityLayout.get_city()
	var lay: DistrictLayout = city.get_layout(CityPlan.SOUTH_QUARTER)
	var coord: Vector2i = Vector2i(3, 3)
	var a: ChunkData = DistrictGenerator.build_context(lay, coord, city.get_network(), city.layouts).bake()
	var b: ChunkData = DistrictGenerator.build_context(lay, coord, city.get_network(), city.layouts).bake()
	var tiles: int = ChunkData.TILES_PER_SIDE * ChunkData.TILES_PER_SIDE
	assert_true(a.meshes.size() <= tiles * ChunkData.LAYER_COUNT, "at most 3 merged meshes per tile (ground, solid, detail)")
	assert_eq(a.mesh_ids, b.mesh_ids, "same meshes twice")
	assert_eq(_vertex_total(a), _vertex_total(b), "same vertex count twice")
	assert_eq(a.box_count(), b.box_count(), "same boxes twice")
	assert_eq(a.lamps, b.lamps, "same lamps twice")
	assert_eq(a.parked, b.parked, "same parked cars twice")
	assert_true(a.camera_ids.has(&"south_station_entrance"), "the station camera is registered by its chunk")
	assert_true(a.sign_positions.size() > 0, "street signs at the corners")
	assert_true(a.col_boxes.size() > 0 and a.col_faces.size() > 0, "collision")


func test_saved_chunk_is_what_the_generator_makes() -> void:
	# A changed layout or generator needs tools/build_city.sh: the files in the repository must not lag behind.
	var city: CityLayout = CityLayout.get_city()
	for coord: Vector2i in [Vector2i(3, 3), Vector2i(4, 1)]:
		var lay: DistrictLayout = city.layout_of_chunk(coord)
		var fresh: ChunkData = DistrictGenerator.build_context(lay, coord, city.get_network(), city.layouts).bake()
		var saved: ChunkData = load(ChunkData.path_of(coord)) as ChunkData
		assert_eq(saved.box_count(), fresh.box_count(), "boxes of chunk %s (run tools/build_city.sh)" % coord)
		assert_eq(_vertex_total(saved), _vertex_total(fresh), "vertices of chunk %s (run tools/build_city.sh)" % coord)


func test_every_chunk_has_its_files() -> void:
	var city: CityLayout = CityLayout.get_city()
	assert_eq(city.all_chunks().size(), CityPlan.all_chunks().size(), "every chunk of the plan has a layout")
	for coord: Vector2i in CityPlan.all_chunks():
		assert_true(ResourceLoader.exists(ChunkData.path_of(coord)), "chunk file of %s" % str(coord))
		assert_true(ResourceLoader.exists(ChunkData.far_path_of(coord)), "far mesh of %s" % str(coord))
		assert_eq(city.layout_of_chunk(coord).district_index, CityPlan.district_of_chunk(coord), "owner of %s" % str(coord))


func test_nothing_stands_in_the_way_of_the_cars() -> void:
	var net: CityRoadNet = CityRoads.get_network()
	var bad: PackedStringArray = PackedStringArray()
	for coord: Vector2i in CityPlan.all_chunks():
		var data: ChunkData = load(ChunkData.path_of(coord)) as ChunkData
		var origin: Vector3 = Vector3(float(coord.x) * CityPlan.CHUNK_SIZE, 0.0, float(coord.y) * CityPlan.CHUNK_SIZE)
		for kind: StringName in data.props.keys():
			# Closed roads at the end of the map are closed on purpose.
			if kind == &"barrier" or kind == &"road_work":
				continue
			var list: PackedFloat32Array = data.props[kind]
			for i: int in list.size() / 5:
				_check_clear(net, origin + Vector3(list[i * 5], list[i * 5 + 1], list[i * 5 + 2]), "%s in %s" % [kind, coord], bad)
		for k: int in data.lamps.size() / 6:
			_check_clear(net, origin + Vector3(data.lamps[k * 6], data.lamps[k * 6 + 1], data.lamps[k * 6 + 2]), "lamp in %s" % coord, bad)
	assert_eq(bad.size(), 0, "things on the roadway: %s" % ", ".join(bad.slice(0, 5)))


static func _check_clear(net: CityRoadNet, p: Vector3, what: String, bad: PackedStringArray) -> void:
	var n: Dictionary = CityRoads.nearest_link(p, 0)
	if n.is_empty():
		return
	var road: CityRoadNet.Road = net.links[int(n["link"])].road
	var at: Vector3 = n["point"]
	if absf(at.y - p.y) > 1.5 or not road.cars or road.no_mesh:
		return
	var off: float = Vector2(at.x - p.x, at.z - p.z).length()
	if off < road.half - 0.05 and off > road.median * 0.5 + 0.05:
		bad.append("%s at %s (%s)" % [what, p, road.id])


func test_layout_builders_follow_the_common_interface() -> void:
	for i: int in CityPlan.DISTRICT_COUNT:
		var id: StringName = CityPlan.DISTRICT_IDS[i]
		var saved: DistrictLayout = CityLayout.get_city().get_layout(i)
		var fresh: DistrictLayout = CityLayout.build_district(id)
		assert_eq(fresh.district_id, id, "%s: id" % id)
		assert_eq(fresh.district_index, i, "%s: index" % id)
		assert_eq(fresh.streets.size() + fresh.paths.size(), saved.streets.size() + saved.paths.size(), "%s: saved layout = builder" % id)
		assert_eq(fresh.lots.size(), saved.lots.size(), "%s: lots saved = builder" % id)
		assert_true(DistrictStyle.STYLES.has(fresh.style), "%s: known style %s" % [id, fresh.style])
		assert_eq(fresh.cameras.size(), 6, "%s: 6 camera points" % id)


static func _vertex_total(data: ChunkData) -> int:
	var n: int = 0
	for m: ArrayMesh in data.meshes:
		for s: int in m.get_surface_count():
			n += m.surface_get_array_len(s)
	return n

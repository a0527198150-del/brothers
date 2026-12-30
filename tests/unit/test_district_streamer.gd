extends TestCase
## ChunkStreamer over the whole city: 3x3 chunks + one ahead, across district borders, loads and unloads, the far mesh of
## every chunk always there, chunks without a file left out.


func _streamer(at: Vector3, threads: bool = false) -> ChunkStreamer:
	var target: Node3D = Node3D.new()
	add_child(target)
	target.position = at
	var s: ChunkStreamer = ChunkStreamer.new()
	s.use_threads = threads
	s.target = target
	s.lamp_lights = 0
	add_child(s)
	return s


func _free(s: ChunkStreamer) -> void:
	s.target.queue_free()
	remove_child(s)
	s.queue_free()


func test_wanted_is_3x3_plus_one_ahead() -> void:
	var still: Array[Vector2i] = ChunkStreamer.wanted_coords(Vector2i(5, 5), Vector2.ZERO)
	assert_eq(still.size(), 9, "standing: 3x3")
	var east: Array[Vector2i] = ChunkStreamer.wanted_coords(Vector2i(5, 5), Vector2(10.0, 0.0))
	assert_eq(east.size(), 10, "moving: 3x3 + 1")
	assert_true(east.has(Vector2i(7, 5)), "the chunk ahead (east)")
	var diag: Array[Vector2i] = ChunkStreamer.wanted_coords(Vector2i(5, 5), Vector2(-5.0, 5.0))
	assert_true(diag.has(Vector2i(3, 7)), "the chunk ahead (south-west)")


func test_loads_across_district_borders_and_unloads() -> void:
	var s: ChunkStreamer = _streamer(Vector3(9000.0, 0.0, 9000.0))
	s.update_now()
	assert_eq(s.get_loaded_coords().size(), 0, "nothing loaded outside the city")
	assert_eq(s.hlods.size(), CityPlan.all_chunks().size(), "far mesh of every chunk of the city")
	# Chunk (2, 3): the South Quarter's corner; its 3x3 holds chunks of three other districts.
	s.target.position = Vector3(1050.0, 0.0, 1550.0)
	s.update_now()
	assert_eq(s.get_loaded_coords().size(), 9, "3x3 round (2, 3)")
	var districts: Dictionary = {}
	for c: Vector2i in s.get_loaded_coords():
		districts[s.get_chunk(c).data.district] = true
		assert_true(s.get_chunk(c).has_collision(), "ground of %s is solid" % c)
		assert_false((s.hlods[c] as MeshInstance3D).visible, "far mesh of loaded %s hidden (its own far tiles take over)" % c)
	for d: int in [CityPlan.SOUTH_QUARTER, CityPlan.OLD_MARKET, CityPlan.HARBOR, CityPlan.DOWNTOWN]:
		assert_true(districts.has(d), "district %d is loaded at the corner" % d)
	# Lamps of the loaded chunks feed the light pool, at their real places.
	var unique: Dictionary = {}
	var area: Rect2 = Rect2(500.0, 1000.0, 1500.0, 1500.0)
	var lamps: PackedVector3Array = s.get_lamp_light_positions()
	assert_true(lamps.size() > 100, "lamp heads")
	for p: Vector3 in lamps:
		unique[p.snapped(Vector3.ONE * 0.1)] = true
		if not area.has_point(Vector2(p.x, p.z)):
			fail("lamp outside the loaded chunks: %s" % p)
			break
	assert_eq(unique.size(), lamps.size(), "every lamp has its own place")
	# One chunk further west: the chunks two columns away stay (no flicker at the border), then go.
	s.target.position = Vector3(950.0, 0.0, 1550.0)
	s.update_now()
	assert_true(s.get_loaded_coords().has(Vector2i(3, 3)), "two chunks away: kept")
	s.target.position = Vector3(250.0, 0.0, 1550.0)
	s.update_now()
	assert_false(s.get_loaded_coords().has(Vector2i(3, 3)), "three chunks away: freed")
	assert_true((s.hlods[Vector2i(3, 3)] as MeshInstance3D).visible, "its far mesh shows again")
	_free(s)


func test_threaded_load_finishes_and_builds_in_small_steps() -> void:
	var s: ChunkStreamer = _streamer(Vector3(1750.0, 0.0, 2250.0), true)
	s.update_now()
	assert_true(s.get_loaded_coords().has(Vector2i(3, 4)), "the target's own chunk is there at once")
	assert_true(s.get_chunk(Vector2i(3, 4)).has_collision(), "with collision")
	assert_true(s.pending.size() > 0, "the others load in the background")
	var until: int = Time.get_ticks_msec() + 20000
	while (not s.is_idle() or s.get_loaded_coords().size() < 9) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	assert_eq(s.get_loaded_coords().size(), 9, "background loads finished")
	assert_true(s.is_idle(), "everything built")
	_free(s)


func test_missing_chunk_files_are_left_out() -> void:
	# A layout that owns a chunk without files (a district whose bake is not there yet).
	var city: CityLayout = CityLayout.new()
	var lay: DistrictLayout = CityLayout.get_city().get_layout(CityPlan.OUTSKIRTS).duplicate() as DistrictLayout
	lay.chunks = [Vector2i(5, 5), Vector2i(7, 5)]
	city.set_layouts([lay] as Array[DistrictLayout])
	var target: Node3D = Node3D.new()
	add_child(target)
	target.position = Vector3(3250.0, 0.0, 2700.0)
	var s: ChunkStreamer = ChunkStreamer.new()
	s.city = city
	s.layout = lay
	s.use_threads = false
	s.lamp_lights = 0
	s.target = target
	add_child(s)
	s.update_now()
	assert_eq(s.get_loaded_coords(), [Vector2i(5, 5)] as Array[Vector2i], "only the chunk that has a file")
	assert_eq(s.hlods.size(), 1, "only its far mesh")
	_free(s)

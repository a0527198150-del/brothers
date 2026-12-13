extends TestCase
## ChunkStreamer: 3×3 + one ahead, loads and unloads, HLOD always there.


func test_wanted_is_3x3_plus_one_ahead() -> void:
	var still: Array[Vector2i] = ChunkStreamer.wanted_coords(Vector2i(5, 5), Vector2.ZERO)
	assert_eq(still.size(), 9, "standing: 3x3")
	var east: Array[Vector2i] = ChunkStreamer.wanted_coords(Vector2i(5, 5), Vector2(10.0, 0.0))
	assert_eq(east.size(), 10, "moving: 3x3 + 1")
	assert_true(east.has(Vector2i(7, 5)), "the chunk ahead (east)")
	var diag: Array[Vector2i] = ChunkStreamer.wanted_coords(Vector2i(5, 5), Vector2(-5.0, 5.0))
	assert_true(diag.has(Vector2i(3, 7)), "the chunk ahead (south-west)")


func test_streamer_loads_and_unloads() -> void:
	var target: Node3D = Node3D.new()
	add_child(target)
	var s: ChunkStreamer = ChunkStreamer.new()
	s.use_threads = false
	s.target = target
	add_child(s)
	var lay: DistrictLayout = s.layout
	if not assert_not_null(lay, "layout"):
		return
	# Far outside the quarter: nothing loaded, HLOD there.
	target.position = Vector3(5000.0, 0.0, 5000.0)
	s.update_now()
	assert_eq(s.get_loaded_coords().size(), 0, "nothing loaded far away")
	assert_eq(s.hlods.size(), lay.chunks.size(), "HLOD of every chunk")
	# In chunk (2, 3): its 3x3 holds all 4 quarter chunks.
	target.position = Vector3(1250.0, 0.0, 1750.0)
	s.update_now()
	assert_eq(s.get_loaded_coords().size(), 4, "all 4 chunks near (2, 3)")
	var lamp_pos: PackedVector3Array = s.get_lamp_light_positions()
	assert_true(lamp_pos.size() > 100, "lamp heads of the loaded chunks feed the light pool")
	var inside: int = 0
	var unique: Dictionary = {}
	for p: Vector3 in lamp_pos:
		unique[p.snapped(Vector3.ONE * 0.1)] = true
		if lay.bounds.grow(-1.0).has_point(Vector2(p.x, p.z)) and p.y > 5.0:
			inside += 1
	assert_eq(inside, lamp_pos.size(), "saved lamp transforms are real (inside the quarter, at head height)")
	assert_eq(unique.size(), lamp_pos.size(), "every saved lamp has its own place")
	var hl: Array = s.hlods[Vector2i(2, 3)]
	assert_true((hl[0] as MeshInstance3D).visibility_range_begin > 0.0, "HLOD of a loaded chunk shows only far")
	# Leave far to the west: everything unloads, HLOD shows again at all distances.
	target.position = Vector3(-2000.0, 0.0, 1750.0)
	s.update_now()
	assert_eq(s.get_loaded_coords().size(), 0, "all unloaded far away")
	assert_eq((hl[0] as MeshInstance3D).visibility_range_begin, 0.0, "HLOD back at all distances")
	s.queue_free()
	target.queue_free()


func test_threaded_load_finishes() -> void:
	var target: Node3D = Node3D.new()
	add_child(target)
	var s: ChunkStreamer = ChunkStreamer.new()
	s.target = target
	add_child(s)
	target.position = Vector3(1750.0, 0.0, 2250.0)
	s.update_now()
	assert_true(s.pending.size() > 0, "background requests started")
	var frames: int = 0
	while s.get_loaded_coords().size() < 4 and frames < 600:
		await get_tree().process_frame
		frames += 1
	assert_eq(s.get_loaded_coords().size(), 4, "threaded loads finished")
	s.queue_free()
	target.queue_free()

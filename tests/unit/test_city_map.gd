extends TestCase
## The whole-city map: tile meshes built from the layouts and roads, a minimap that costs a handful of draw calls, the way
## to the waypoint along the streets, one texture for all its signs, landmark names, line clipping.

var _city_map: CityMap = null
var _world: TabletFakeWorld = null


func before_each() -> void:
	MapMarkers.reset_shared()


func after_each() -> void:
	if _city_map != null:
		_city_map.queue_free()
		_city_map = null
	if _world != null:
		_world.queue_free()
		_world = null
	MapMarkers.reset_shared()


func _open_map() -> MiniMap:
	_world = TabletFakeWorld.new()
	add_child(_world)
	_city_map = CityMap.new()
	add_child(_city_map)
	_city_map.bind_world(_world)
	return _city_map.minimap


func test_tiles_cover_the_city() -> void:
	var tiles: Array[Dictionary] = CityMapMesh.get_tiles()
	assert_true(tiles.size() >= 12 and tiles.size() <= 24, "one mesh per 1000 m (%d)" % tiles.size())
	var area: float = 0.0
	for t: Dictionary in tiles:
		var mesh: ArrayMesh = t["mesh"]
		assert_eq(mesh.get_surface_count(), 1, "one draw call per tile")
		assert_true(mesh.surface_get_array_len(0) < 60000, "small enough for the weak card")
		var r: Rect2 = t["rect"]
		area += r.get_area()
	assert_true(area >= 10.0e6, "the whole city")
	assert_true(CityMapMesh.get_tiles()[0]["mesh"] == tiles[0]["mesh"], "built once")
	for d: int in CityPlan.DISTRICT_COUNT:
		var lay: DistrictLayout = CityLayout.get_city().get_layout(d)
		var c: Vector2 = Vector2(lay.chunks[0]) * 500.0 + Vector2(250.0, 250.0)
		assert_true(tiles.any(func(t2: Dictionary) -> bool: return (t2["rect"] as Rect2).has_point(c)), "%s on the map" % lay.district_id)


func test_minimap_costs_few_draw_calls() -> void:
	var mini_map: MiniMap = _open_map()
	await get_tree().process_frame
	mini_map.refresh_now()
	assert_true(mini_map.get_layer_count() <= 5, "city part: %d draw calls" % mini_map.get_layer_count())
	MapMarkers.set_waypoint(Vector3(620.0, 0.0, 800.0))
	mini_map.refresh_now()
	assert_true(mini_map.get_layer_count() <= 6, "with the way to the waypoint: %d" % mini_map.get_layer_count())
	# All signs share one texture.
	for kind: StringName in [MapMarkers.KIND_STORY, MapMarkers.KIND_DISPATCH, MapMarkers.KIND_UNIT, MapMarkers.KIND_CAMERA]:
		assert_true(mini_map._sheet.region(kind, "").has_area(), "sign of %s in the sheet" % kind)


func test_route_line_follows_the_streets() -> void:
	var mini_map: MiniMap = _open_map()
	await get_tree().process_frame
	MapMarkers.set_waypoint(Vector3(620.0, 0.0, 800.0))
	mini_map.refresh_now()
	assert_true(mini_map.route.size() > 40, "a way along the streets (%d points)" % mini_map.route.size())
	var start: Vector3 = _world.get_player_position()
	assert_true(mini_map.route[0].distance_to(Vector2(start.x, start.z)) < 40.0, "from the player")
	assert_true(mini_map.route[mini_map.route.size() - 1].distance_to(Vector2(620.0, 800.0)) < 0.1, "to the waypoint")
	var before: int = mini_map.route.size()
	# Some way along it the part behind him is gone.
	var ahead: Vector2 = mini_map.route[6]
	_world.player.position = Vector3(ahead.x, 0.0, ahead.y)
	mini_map.refresh_now()
	assert_true(mini_map.route.size() < before, "the line shortens as he drives")
	MapMarkers.clear_waypoint()
	mini_map.refresh_now()
	assert_true(mini_map.route.is_empty(), "no waypoint, no line")


func test_clip_segment() -> void:
	var r: Rect2 = Rect2(0.0, 0.0, 100.0, 100.0)
	var c: PackedVector2Array = CityMapPainter.clip_segment(Vector2(-50.0, 50.0), Vector2(150.0, 50.0), r)
	assert_eq(c.size(), 2)
	assert_near(c[0].x, 0.0, 0.01)
	assert_near(c[1].x, 100.0, 0.01)
	assert_true(CityMapPainter.clip_segment(Vector2(-50.0, -50.0), Vector2(150.0, -20.0), r).is_empty(), "outside")

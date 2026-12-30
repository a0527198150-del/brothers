extends TestCase
## Street life of the playable world: the district lane graph (48 junctions of the South Quarter grid, one
## lane each way between junctions on the right-hand side, stop lines at the lights, straight / right / left
## connectors, left turns giving way), DistrictLife (cars appear 140-380 m from the player, criminal cars by
## CrimeSystem's formula, the crowd at the nearest junction in world positions, court boys at the district
## hoop, lookouts; view ranges and crowd size per quality preset).

const LAYOUT_PATH: String = "res://data/districts/layout/south_quarter_layout.tres"
const LANE_OFFSET: float = 1.75
const STOP: float = 12.0
const SPEED: float = 11.0

var _life: DistrictLife
var _player: Node3D


func after_each() -> void:
	if _life != null:
		remove_child(_life)
		_life.queue_free()
		_life = null
	if _player != null:
		remove_child(_player)
		_player.queue_free()
		_player = null


func _layout() -> DistrictLayout:
	return load(LAYOUT_PATH) as DistrictLayout


func _spawn_life(at: Vector3) -> DistrictLife:
	_player = Node3D.new()
	_player.name = "FakePlayer"
	add_child(_player)
	_player.global_position = at
	_life = DistrictLife.new()
	add_child(_life)
	_life.setup(_layout(), GameWorldSettings.new(), 77)
	_life.set_player(_player)
	return _life


func test_graph_junctions_and_lane_count() -> void:
	var layout: DistrictLayout = _layout()
	var g: DistrictTrafficGraph = DistrictTrafficGraph.build(layout, LANE_OFFSET, STOP, SPEED)
	var x_streets: int = 0
	var z_streets: int = 0
	for s: Dictionary in layout.streets:
		if int(s.get("axis", DistrictLayout.AXIS_X)) == DistrictLayout.AXIS_X:
			x_streets += 1
		else:
			z_streets += 1
	assert_eq(g.junctions.size(), x_streets * z_streets, "every street crosses every avenue")
	assert_eq(g.junctions.size(), 48, "12 streets x 4 avenues")
	var lights: Dictionary = {}
	for j: Dictionary in g.junctions:
		lights[int(j["light"])] = true
	assert_eq(lights.size(), g.junctions.size(), "one light per junction")
	# Segments: each street split by its junctions, both ways; 12 connectors per 4-way junction.
	var segments: int = x_streets * (z_streets + 1) * 2 + z_streets * (x_streets + 1) * 2
	assert_eq(g.segment_lanes.size(), segments, "segment lanes")
	assert_eq(g.graph.get_lane_count(), segments + g.junctions.size() * 12, "segments + connectors")
	assert_eq(g.graph.get_entry_lanes().size(), (x_streets + z_streets) * 2, "entries at the district edges")


func test_lanes_keep_right_and_stop_at_lights() -> void:
	var layout: DistrictLayout = _layout()
	var g: DistrictTrafficGraph = DistrictTrafficGraph.build(layout, LANE_OFFSET, STOP, SPEED)
	var bounds: Rect2 = layout.bounds.grow(1.0)
	for li: int in g.segment_lanes:
		var pts: PackedVector3Array = g.graph.lane_points[li]
		var a: Vector3 = pts[0]
		var b: Vector3 = pts[pts.size() - 1]
		var f: Vector3 = (b - a).normalized()
		var right: Vector3 = f.cross(Vector3.UP)
		assert_true(bounds.has_point(Vector2(a.x, a.z)) and bounds.has_point(Vector2(b.x, b.z)), "lane %d inside the district" % li)
		# The street centre line is LANE_OFFSET to the left of the lane (right-hand traffic).
		var centre: Vector3 = a - right * LANE_OFFSET
		var on_x_street: bool = absf(f.x) > 0.5
		var found: bool = false
		for s: Dictionary in layout.streets:
			var axis: int = int(s.get("axis", DistrictLayout.AXIS_X))
			var coord: float = float(s["coord"])
			if on_x_street and axis == DistrictLayout.AXIS_X and absf(centre.z - coord) < 0.01:
				found = true
			elif not on_x_street and axis != DistrictLayout.AXIS_X and absf(centre.x - coord) < 0.01:
				found = true
		assert_true(found, "lane %d is %.2f m right of a street centre line" % [li, LANE_OFFSET])
		var light: int = g.graph.lane_light[li]
		if light >= 0:
			var c: Vector3 = g.junctions[light]["center"]
			assert_near(b.distance_to(c - f * STOP + right * LANE_OFFSET), 0.0, 0.01, "lane %d ends at its stop line" % li)
			assert_near(g.graph.lane_stop_offset[li], a.distance_to(b), 0.01, "stop at the lane end")


func test_junction_connectors_and_left_turn_yield() -> void:
	var g: DistrictTrafficGraph = DistrictTrafficGraph.build(_layout(), LANE_OFFSET, STOP, SPEED)
	var approaches: int = 0
	for li: int in g.segment_lanes:
		if g.graph.lane_light[li] < 0:
			continue
		approaches += 1
		var next: PackedInt32Array = g.graph.lane_next[li]
		assert_eq(next.size(), 3, "approach %d leads straight, right and left" % li)
		var lefts: int = 0
		for n: int in next:
			assert_true(g.graph.lane_junction[n], "connector inside the junction")
			assert_eq(g.graph.lane_next[n].size(), 1, "connector leads into one exit lane")
			if g.graph.lane_yield[n].size() > 0:
				lefts += 1
		assert_eq(lefts, 1, "only the left turn gives way")
	assert_eq(approaches, 48 * 4, "four approaches per junction")


func test_nearest_junction() -> void:
	var g: DistrictTrafficGraph = DistrictTrafficGraph.build(_layout(), LANE_OFFSET, STOP, SPEED)
	var j: int = g.nearest_junction(Vector3(1566.0, 0.0, 1785.0))
	var c: Vector3 = g.junctions[j]["center"]
	assert_near(c.x, 1560.0, 0.01, "Liberty Avenue")
	assert_near(c.z, 1791.0, 0.01, "Street 4")


func test_cars_appear_in_the_ring_and_criminals_follow_the_formula() -> void:
	var life: DistrictLife = _spawn_life(Vector3(1599.0, 0.0, 1795.0))
	var settings: GameWorldSettings = life.settings
	var spawned: int = 0
	for k: int in 40:
		var car: TrafficManager.Car = life.spawn_in_ring(_player.global_position, settings.spawn_min_distance_m,
				settings.spawn_max_distance_m)
		if car == null:
			continue
		spawned += 1
		var p: Vector3 = car.node.position
		var d: float = Vector2(p.x - _player.global_position.x, p.z - _player.global_position.z).length()
		assert_true(d >= settings.spawn_min_distance_m - 0.5 and d <= settings.spawn_max_distance_m + 0.5, "car %.0f m away" % d)
	assert_true(spawned > 0, "cars spawned")
	assert_true(life.traffic.get_car_count() <= life.traffic.get_target_count(), "never above the traffic cap")
	var expected: int = TrafficManager.compute_criminal_target(CrimeSystem.get_crime(0), TimeWeather.is_night,
			GameState.quality_level)
	assert_eq(life.traffic.get_criminal_target(), mini(expected, floori(float(life.traffic.get_target_count()) * 0.5)),
			"criminal target = CrimeSystem formula")
	assert_true(life.traffic.get_criminal_count() <= life.traffic.get_criminal_target(), "criminal cars within the target")


func test_crowd_at_nearest_junction_in_world_positions() -> void:
	var life: DistrictLife = _spawn_life(Vector3(1566.0, 0.0, 1785.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_not_null(life.crowd, "crowd placed")
	assert_eq(life.crowd.position, Vector3(1560.0, 0.0, 1791.0), "crowd at Street 4 x Liberty")
	assert_true(life.crowd.peds.size() > 0, "people")
	for p: Variant in life.crowd.peds:
		var world_pos: Vector3 = life.crowd.to_global(p.pos)
		assert_true(absf(world_pos.z - 1791.0) < 12.0 or absf(world_pos.x - 1560.0) < 12.0, "on Street 4 or Liberty sidewalks")
	# A person forced onto the road is reported in world positions (traffic brakes for him there).
	var ped: Variant = life.crowd.peds[0]
	ped.state = PedestrianCrowd.PedState.CROSS
	ped.pos = Vector3(3.0, 0.0, 0.0)
	var road: PackedVector3Array = life.crowd.get_road_positions()
	assert_true(road.has(Vector3(1563.0, 0.0, 1791.0)), "road position in world space: %s" % road)
	assert_eq(life.traffic.obstacle_provider, Callable(life.crowd, &"get_road_positions"), "traffic watches the crowd")


func test_crowd_moves_with_the_player_and_keeps_inside_the_street() -> void:
	var life: DistrictLife = _spawn_life(Vector3(1566.0, 0.0, 1785.0))
	await get_tree().physics_frame
	var first: Node = life.crowd
	_player.global_position = Vector3(1060.0, 0.0, 2365.0)
	life.call(&"_update_crowd", false)
	assert_true(life.crowd != first, "a new crowd at the new junction")
	assert_eq(life.crowd.position, Vector3(1060.0, 0.0, 2365.0), "Street 11 x Oaks")
	var street: Dictionary = life.layout.get_street(life.traffic_graph.junctions[life.crowd_junction]["x_street"])
	assert_true(1060.0 - life.crowd.street_half_length >= float(street["from"]), "crowd stays on the street (west end)")


func test_court_boys_at_the_district_hoop() -> void:
	var life: DistrictLife = _spawn_life(Vector3(1420.0, 0.0, 1900.0))
	var court: BasketballCourt = life.court
	assert_not_null(court, "court boys")
	assert_false(court.build_geometry, "court surface and hoops come from the chunk")
	var rim: Vector3 = court.to_global(court.get_rim_position())
	var lot: Rect2 = life.layout.get_lot(&"lot_court")["rect"]
	assert_near(rim.z, lot.get_center().y, 0.01, "rim on the court's long axis")
	assert_near(rim.x, lot.end.x - 1.0 - 0.95, 0.01, "rim of the east hoop")
	assert_near(rim.y, BasketballCourt.RIM_HEIGHT, 0.01, "rim height")
	assert_true(lot.has_point(Vector2(court.global_position.x, court.global_position.z)), "half court inside the lot")
	assert_eq(life.lookouts.size(), life.settings.lookout_posts.size(), "lookouts at their posts")
	for lookout: GangLookout in life.lookouts:
		assert_true(lookout.watch_targets.has(_player), "lookouts watch the officer")


func test_view_ranges_and_crowd_follow_the_quality_preset() -> void:
	var saved_quality: int = GameState.quality_level
	for quality: int in [Constants.QUALITY_LOW, Constants.QUALITY_MEDIUM]:
		GameState.quality_level = quality
		var life: DistrictLife = _spawn_life(Vector3(1599.0, 0.0, 1795.0))
		var settings: GameWorldSettings = life.settings
		assert_eq(life.pedestrian_count(), settings.pedestrian_count_by_quality[quality], "crowd size for the preset")
		life._update_crowd(true)
		assert_not_null(life.crowd, "the crowd is placed")
		if life.crowd != null:
			var people: Array[Node] = life.crowd.find_children("*", "GeometryInstance3D", true, false)
			assert_true(not people.is_empty(), "the crowd has meshes")
			var people_view: float = settings.pedestrian_view_by_quality[quality]
			for mesh: Node in people:
				assert_near((mesh as GeometryInstance3D).visibility_range_end, people_view, 0.01,
						"crowd drawn within %.0f m" % people_view)
		var light_view: float = settings.traffic_light_view_by_quality[quality]
		for mesh: Node in life.lights[0].find_children("*", "GeometryInstance3D", true, false):
			var gi: GeometryInstance3D = mesh as GeometryInstance3D
			assert_near(gi.visibility_range_end, light_view, 0.01, "traffic light drawn within %.0f m" % light_view)
			assert_eq(gi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "traffic light casts no shadow")
		var car: TrafficManager.Car = null
		for k: int in 40:
			car = life.spawn_in_ring(_player.global_position, settings.spawn_min_distance_m, settings.spawn_max_distance_m)
			if car != null:
				break
		assert_not_null(car, "a car spawned")
		if car != null:
			var meshes: Array[Node] = car.node.find_children("*", "GeometryInstance3D", true, false)
			assert_true(not meshes.is_empty(), "the car has meshes")
			var farthest: float = 0.0
			for mesh: Node in meshes:
				var end: float = (mesh as GeometryInstance3D).visibility_range_end
				assert_true(end > 0.0, "every mesh of the car has a range")
				farthest = maxf(farthest, end)
			assert_near(farthest, settings.car_view_by_quality[quality], 0.01, "traffic car drawn within its preset range")
		after_each()
	GameState.quality_level = saved_quality

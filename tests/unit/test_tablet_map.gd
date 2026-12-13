extends TestCase
## Map pieces: the marker registry (add / move / remove / waypoint / signals) and the projection math
## (north-up, round trip, minimap rotation, zoom around a point, speed zoom, circle clamp), city data,
## district names that fit their area.

const NAME_SIZE: int = 22
const NAME_MIN_SIZE: int = 12
## Room for a district name, as a share of its full width at NAME_SIZE (wide, a bit narrow, very narrow).
const ROOM_SHARES: Array[float] = [1.5, 0.8, 0.3, 0.05]
const FIT_TOLERANCE_PX: float = 1.0
const RING_ROAD_Z: float = 2500.0
const OUTSKIRTS: int = 6
const INDUSTRY: int = 2

var events: Array[String] = []


func before_each() -> void:
	events.clear()
	MapMarkers.reset_shared()


func after_each() -> void:
	MapMarkers.reset_shared()


func _on_added(marker_id: StringName, kind: StringName, _p: Vector3) -> void:
	events.append("add:%s:%s" % [marker_id, kind])


func _on_removed(marker_id: StringName) -> void:
	events.append("remove:%s" % marker_id)


func _on_moved(marker_id: StringName, _p: Vector3) -> void:
	events.append("move:%s" % marker_id)


func test_marker_registry_add_move_remove_with_signals() -> void:
	var registry: MapMarkers = MapMarkers.shared()
	registry.marker_added.connect(_on_added)
	registry.marker_removed.connect(_on_removed)
	registry.marker_moved.connect(_on_moved)
	MapMarkers.add_marker(&"call_1", MapMarkers.KIND_DISPATCH, Vector3(1530.0, 0.0, 1720.0))
	MapMarkers.add_marker(&"unit_rafi", MapMarkers.KIND_UNIT, Vector3(1600.0, 0.0, 1790.0), "2")
	assert_eq(registry.count(), 2)
	MapMarkers.move_marker(&"unit_rafi", Vector3(1610.0, 0.0, 1795.0))
	assert_eq(registry.get_entry(&"unit_rafi")["position"], Vector3(1610.0, 0.0, 1795.0))
	MapMarkers.move_marker(&"nobody", Vector3.ONE)
	MapMarkers.remove_marker(&"call_1")
	MapMarkers.remove_marker(&"call_1")
	assert_eq(registry.count(), 1)
	assert_eq(events, ["add:call_1:dispatch", "add:unit_rafi:unit", "move:unit_rafi", "remove:call_1"] as Array[String])


func test_marker_order_kind_filter_and_replace() -> void:
	MapMarkers.add_marker(&"a", MapMarkers.KIND_STORY, Vector3.ZERO)
	MapMarkers.add_marker(&"b", MapMarkers.KIND_DISPATCH, Vector3.ONE)
	MapMarkers.add_marker(&"c", MapMarkers.KIND_DISPATCH, Vector3.ONE)
	MapMarkers.add_marker(&"a", MapMarkers.KIND_SIDE, Vector3(5.0, 0.0, 5.0))
	var all: Array[Dictionary] = MapMarkers.shared().get_entries()
	assert_eq(all.size(), 3)
	assert_eq(all[0]["id"], &"a", "a replaced keeps its first place")
	assert_eq(all[0]["kind"], MapMarkers.KIND_SIDE)
	assert_eq(MapMarkers.shared().get_entries(MapMarkers.KIND_DISPATCH).size(), 2)
	MapMarkers.shared().clear()
	assert_eq(MapMarkers.shared().count(), 0)


func test_waypoint_set_and_clear() -> void:
	var changes: Array[bool] = []
	MapMarkers.shared().waypoint_changed.connect(func(has: bool, _p: Vector3) -> void: changes.append(has))
	assert_false(MapMarkers.has_waypoint())
	MapMarkers.set_waypoint(Vector3(1455.0, 0.0, 2213.0))
	assert_true(MapMarkers.has_waypoint())
	assert_eq(MapMarkers.get_waypoint(), Vector3(1455.0, 0.0, 2213.0))
	MapMarkers.set_waypoint(Vector3(1000.0, 0.0, 2000.0))
	assert_eq(MapMarkers.shared().get_entries(MapMarkers.KIND_WAYPOINT).size(), 1, "one waypoint at a time")
	MapMarkers.clear_waypoint()
	MapMarkers.clear_waypoint()
	assert_false(MapMarkers.has_waypoint())
	assert_eq(changes, [true, true, false] as Array[bool])


func test_projection_north_up_and_round_trip() -> void:
	var p: MapProjection = MapProjection.new()
	p.center = Vector2(1500.0, 2000.0)
	p.pixels_per_meter = 0.5
	p.view_size = Vector2(800.0, 600.0)
	assert_eq(p.world_to_map(Vector2(1500.0, 2000.0)), Vector2(400.0, 300.0), "centre in the middle")
	assert_eq(p.world_to_map(Vector2(1600.0, 2000.0)), Vector2(450.0, 300.0), "east is right")
	assert_eq(p.world_to_map(Vector2(1500.0, 1900.0)), Vector2(400.0, 250.0), "north (-Z) is up")
	assert_eq(p.world3_to_map(Vector3(1500.0, 99.0, 2100.0)), Vector2(400.0, 350.0), "height ignored")
	for point: Vector2 in [Vector2(0.0, 0.0), Vector2(1234.5, 2876.25), Vector2(3500.0, 10.0)]:
		var back: Vector2 = p.map_to_world(p.world_to_map(point))
		assert_near(back.distance_to(point), 0.0, 0.001, "round trip %s" % point)
	p.rotation = 0.7
	var turned: Vector2 = p.map_to_world(p.world_to_map(Vector2(1700.0, 2300.0)))
	assert_near(turned.distance_to(Vector2(1700.0, 2300.0)), 0.0, 0.001, "round trip with rotation")


func test_minimap_rotation_puts_heading_up() -> void:
	var p: MapProjection = MapProjection.new()
	p.center = Vector2.ZERO
	p.pixels_per_meter = 1.0
	p.view_size = Vector2(200.0, 200.0)
	for yaw_deg: float in [0.0, 45.0, 90.0, 180.0, -120.0]:
		var basis: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
		var forward: Vector3 = -basis.z
		var heading: float = MapProjection.heading_of_basis(basis)
		p.rotation = MapProjection.rotation_for_heading(heading)
		var ahead: Vector2 = p.world_to_map(Vector2(forward.x, forward.z) * 50.0)
		assert_near(ahead.x, 100.0, 0.01, "ahead is straight up (x) at yaw %s" % yaw_deg)
		assert_near(ahead.y, 50.0, 0.01, "ahead is straight up (y) at yaw %s" % yaw_deg)
	assert_near(MapProjection.heading_of(Vector3(0.0, 0.0, -1.0)), 0.0, 0.0001, "north = 0")
	assert_near(MapProjection.heading_of(Vector3(1.0, 0.0, 0.0)), PI * 0.5, 0.0001, "east = 90 degrees")


func test_zoom_at_keeps_point_and_clamps() -> void:
	var p: MapProjection = MapProjection.new()
	p.center = Vector2(1500.0, 2000.0)
	p.pixels_per_meter = 0.5
	p.view_size = Vector2(800.0, 600.0)
	var screen_point: Vector2 = Vector2(600.0, 150.0)
	var world_before: Vector2 = p.map_to_world(screen_point)
	p.zoom_at(screen_point, 2.0, 0.1, 3.0)
	assert_near(p.pixels_per_meter, 1.0, 0.0001)
	assert_near(p.map_to_world(screen_point).distance_to(world_before), 0.0, 0.001, "point under the cursor stays")
	p.zoom_at(screen_point, 100.0, 0.1, 3.0)
	assert_near(p.pixels_per_meter, 3.0, 0.0001, "max zoom")
	p.pan_pixels(Vector2(30.0, 0.0))
	assert_near(p.map_to_world(screen_point + Vector2(30.0, 0.0)).distance_to(world_before), 0.0, 0.01, "drag moves the world with the mouse")
	p.center = Vector2(-5000.0, 99999.0)
	p.clamp_center(Rect2(0.0, 0.0, 3500.0, 3000.0))
	assert_eq(p.center, Vector2(0.0, 3000.0))


func test_fit_speed_zoom_and_circle_clamp() -> void:
	var ppm: float = MapProjection.fit_pixels_per_meter(Rect2(0.0, 0.0, 3800.0, 3000.0), Vector2(1000.0, 600.0), 0.0)
	assert_near(ppm, 0.2, 0.0001, "height limits the fit")
	assert_near(MapProjection.zoom_for_speed(0.0, 1.1, 0.5, 90.0), 1.1, 0.0001)
	assert_near(MapProjection.zoom_for_speed(45.0, 1.1, 0.5, 90.0), 0.8, 0.0001)
	assert_near(MapProjection.zoom_for_speed(200.0, 1.1, 0.5, 90.0), 0.5, 0.0001)
	assert_eq(MapProjection.clamp_to_circle(Vector2(100.0, 100.0), Vector2(110.0, 100.0), 50.0), Vector2(110.0, 100.0))
	assert_eq(MapProjection.clamp_to_circle(Vector2(100.0, 100.0), Vector2(300.0, 100.0), 50.0), Vector2(150.0, 100.0))


func test_city_map_data_districts_and_layout() -> void:
	var data: CityMapData = load("res://ui/map/data/city_map_data.tres") as CityMapData
	assert_not_null(data)
	for d: int in Constants.DISTRICT_COUNT:
		assert_true(data.get_district_rects(d).size() > 0, "district %d has an area" % d)
	assert_eq(data.district_at(Vector2(1599.0, 1790.0)), 0, "the station is in the South Quarter")
	assert_eq(data.district_at(Vector2(500.0, 2000.0)), 1, "old market west of it")
	assert_eq(data.district_at(Vector2(1500.0, 700.0)), 4, "downtown north of the river")
	assert_eq(data.district_at(Vector2(1500.0, 1450.0)), -1, "the river belongs to nobody")
	assert_eq(data.district_at(Vector2(3000.0, 1000.0)), 6, "the east wing is the outskirts")
	var layouts: Array[DistrictLayout] = data.load_layouts()
	assert_eq(layouts.size(), 1)
	assert_true(data.get_district_rects(0)[0].encloses(Rect2(layouts[0].bounds.position + Vector2(0.0, 20.0), layouts[0].bounds.size - Vector2(0.0, 20.0))), "the street layout sits inside the South Quarter area")


func test_district_names_fit_their_area() -> void:
	var f: Font = UIManager.get_font(UIManager.FONT_KIND_UI_BOLD)
	if f == null:
		f = ThemeDB.fallback_font
	var name_text: String = TranslationServer.translate(CrimeSystem.get_district_name_key(INDUSTRY))
	var full: float = f.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
	var wide: Dictionary = CityMapPainter.fit_label(f, name_text, full * ROOM_SHARES[0], NAME_SIZE, NAME_MIN_SIZE)
	assert_eq(wide["lines"], PackedStringArray([name_text]), "one line when it fits")
	assert_eq(int(wide["size"]), NAME_SIZE, "full size when it fits")
	for share: float in ROOM_SHARES:
		var room: float = full * share
		var fit: Dictionary = CityMapPainter.fit_label(f, name_text, room, NAME_SIZE, NAME_MIN_SIZE)
		var lines: PackedStringArray = fit["lines"] as PackedStringArray
		var size: int = int(fit["size"])
		assert_true(size >= NAME_MIN_SIZE and size <= NAME_SIZE, "size in range at %.2f" % share)
		assert_eq(" ".join(lines), name_text, "no word lost at %.2f" % share)
		for line: String in lines:
			var width: float = f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			assert_true(width <= room + FIT_TOLERANCE_PX or size == NAME_MIN_SIZE,
				"line fits (or is at the smallest size) at %.2f" % share)
	var narrow: Dictionary = CityMapPainter.fit_label(f, name_text, full * ROOM_SHARES[2], NAME_SIZE, NAME_MIN_SIZE)
	assert_eq((narrow["lines"] as PackedStringArray).size(), name_text.split(" ", false).size(),
		"one word per line when even the smaller line is too wide")


func test_district_label_goes_on_its_main_area() -> void:
	var data: CityMapData = load("res://ui/map/data/city_map_data.tres") as CityMapData
	for d: int in Constants.DISTRICT_COUNT:
		var area: Rect2 = data.get_district_label_rect(d)
		assert_eq(area, data.get_district_rects(d)[0], "district %d: its first area" % d)
		assert_eq(data.get_district_label_point(d), area.get_center(), "district %d: name in the middle" % d)
	assert_true(data.get_district_label_rect(OUTSKIRTS).position.y >= RING_ROAD_Z,
		"the outskirts are named south of the ring road (CLAUDE.md 7.2)")

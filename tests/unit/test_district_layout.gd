extends TestCase
## South Quarter layout (data/districts/layout/south_quarter_layout.tres): streets, lots, cameras,
## mission locations.

const LAYOUT_PATH: String = "res://data/districts/layout/south_quarter_layout.tres"
const SOUTH_CAMERAS: Array[StringName] = [&"south_station_entrance", &"south_grocery_corner",
		&"south_basketball_court", &"south_street_9", &"south_rail_bridge", &"south_tunnel_entrance"]


func _layout() -> DistrictLayout:
	return load(LAYOUT_PATH) as DistrictLayout


func test_saved_layout_loads_and_equals_builder() -> void:
	var lay: DistrictLayout = _layout()
	if not assert_not_null(lay, "layout resource loads"):
		return
	var fresh: DistrictLayout = LayoutSouthQuarter.build()
	assert_eq(lay.lots.size(), fresh.lots.size(), "saved layout = builder output (lots)")
	for c: Dictionary in fresh.cameras:
		assert_eq(lay.get_camera_transform(c["id"]), fresh.get_camera_transform(c["id"]),
				"saved layout = builder output (camera %s)" % c["id"])
	assert_eq(lay.chunks.size(), 4, "South Quarter = 4 chunks of 500 m")


func test_streets_1_to_12_and_avenues() -> void:
	var lay: DistrictLayout = _layout()
	for n: int in range(1, 13):
		var s: Dictionary = lay.get_street(StringName("street_%d" % n))
		assert_false(s.is_empty(), "street %d exists" % n)
		assert_true(TranslationServer.translate(String(s.get("name_key", ""))) != String(s.get("name_key", "")),
				"street %d has a translated name" % n)
	for id: StringName in [&"ave_oaks", &"ave_cypress", &"ave_liberty", &"ave_cedars"]:
		assert_false(lay.get_street(id).is_empty(), "%s exists" % id)


func test_no_overlapping_lots() -> void:
	var lay: DistrictLayout = _layout()
	var rects: Array[Rect2] = []
	for l: Dictionary in lay.lots:
		rects.append(l["rect"])
	var bad: int = 0
	for i: int in rects.size():
		var a: Rect2 = rects[i].grow(-0.05)
		for j: int in range(i + 1, rects.size()):
			if a.intersects(rects[j].grow(-0.05)):
				bad += 1
				if bad < 4:
					fail("lots overlap: %s / %s" % [lay.lots[i]["id"], lay.lots[j]["id"]])
	assert_eq(bad, 0, "no overlapping lots")


func test_lots_stay_off_streets_and_inside_district() -> void:
	var lay: DistrictLayout = _layout()
	var bad: int = 0
	for l: Dictionary in lay.lots:
		var r: Rect2 = (l["rect"] as Rect2).grow(-0.05)
		if not lay.bounds.encloses(r):
			bad += 1
		for s: Dictionary in lay.streets:
			if r.intersects(lay.street_rect(s)):
				bad += 1
				if bad < 4:
					fail("lot %s on street %s" % [l["id"], s["id"]])
	assert_eq(bad, 0, "lots off the streets and inside the district")


func test_lots_of_every_district() -> void:
	for lay: DistrictLayout in CityLayout.get_city().layouts:
		var bad: PackedStringArray = PackedStringArray()
		var ids: Dictionary = {}
		var cells: Dictionary = {}
		for l: Dictionary in lay.lots:
			var r: Rect2 = (l["rect"] as Rect2).grow(-0.05)
			if ids.has(l["id"]):
				bad.append("%s twice" % l["id"])
			ids[l["id"]] = true
			if not lay.bounds.encloses(r):
				bad.append("%s outside" % l["id"])
			for s: Dictionary in lay.streets:
				if r.intersects(lay.street_rect(s)):
					bad.append("%s on %s" % [l["id"], s["id"]])
			for cx: int in range(floori(r.position.x / 100.0), floori(r.end.x / 100.0) + 1):
				for cy: int in range(floori(r.position.y / 100.0), floori(r.end.y / 100.0) + 1):
					var key: Vector2i = Vector2i(cx, cy)
					var list: Array = cells.get(key, [])
					for other: Variant in list:
						if ((other as Dictionary)["rect"] as Rect2).intersects(r) and not bool((other as Dictionary).get("overlap", false)):
							bad.append("%s overlaps %s" % [l["id"], (other as Dictionary)["id"]])
					list.append(l)
					cells[key] = list
		assert_eq(bad.size(), 0, "%s: %s" % [lay.district_id, ", ".join(bad.slice(0, 6))])


func test_landmarks_present() -> void:
	var lay: DistrictLayout = _layout()
	for id: StringName in [&"lot_station", &"lot_club", &"lot_grocery", &"lot_court", &"lot_tower_a", &"lot_tower_b",
			&"lot_tower_c", &"lot_warehouse_st9", &"lot_lookout_st9", &"lot_garage_st11", &"lot_tunnel"]:
		assert_false(lay.get_lot(id).is_empty(), "landmark lot %s" % id)
	assert_eq(lay.elevated.size(), 2, "elevated line over Cypress Avenue")
	# Station at the corner of Street 4 and Liberty Avenue.
	var st: Rect2 = lay.get_lot(&"lot_station")["rect"]
	var s4: float = float(lay.get_street(&"street_4")["coord"])
	var lib: float = float(lay.get_street(&"ave_liberty")["coord"])
	assert_true(absf(st.end.y - s4) < 15.0 and absf(st.position.x - lib) < 20.0, "station on Street 4 x Liberty")


func test_all_mission_locations_exist() -> void:
	var lay: DistrictLayout = _layout()
	var regex: RegEx = RegEx.create_from_string("loc_[a-z0-9_]+")
	var ids: Dictionary = {}
	var dir: DirAccess = DirAccess.open("res://data/missions/")
	if not assert_not_null(dir, "missions folder"):
		return
	for f: String in dir.get_files():
		if not f.ends_with(".tres"):
			continue
		var text: String = FileAccess.get_file_as_string("res://data/missions/" + f)
		for m: RegExMatch in regex.search_all(text):
			ids[m.get_string()] = true
	assert_true(ids.size() >= 10, "found the mission location ids")
	for id: Variant in ids.keys():
		assert_false(lay.get_location(StringName(id)).is_empty(), "mission location %s in the layout" % id)


func test_six_camera_points_match_catalog() -> void:
	var lay: DistrictLayout = _layout()
	assert_eq(lay.cameras.size(), 6, "6 camera points")
	for id: StringName in SOUTH_CAMERAS:
		var c: Dictionary = lay.get_camera(id)
		assert_false(c.is_empty(), "camera %s" % id)
		if c.is_empty():
			continue
		assert_true(lay.has_chunk(lay.chunk_of(c["position"])), "camera %s inside a chunk" % id)
		var xf: Transform3D = lay.get_camera_transform(id)
		var look: Vector3 = -xf.basis.z
		var to_target: Vector3 = ((c["target"] as Vector3) - (c["position"] as Vector3)).normalized()
		assert_true(look.dot(to_target) > 0.99, "camera %s looks at its target" % id)
	var cams: Node = get_node_or_null(^"/root/CameraSystem")
	if cams != null:
		var ids: Array = cams.call(&"get_district_point_ids", 0)
		for id2: Variant in ids:
			assert_false(lay.get_camera(StringName(id2)).is_empty(), "catalog point %s has a pose" % id2)

class_name LayoutSouthQuarter
extends RefCounted
## Builds the South Quarter layout (partA, section of the South Quarter): streets 1-12 east-west (Street 1 on the
## river bank, Street 12 near the ring road), the avenues Oaks / Cypress / Liberty / Cedars north-south,
## landmark lots, the 6 camera points and the mission locations. Pure data, deterministic for a seed. The even
## streets go on into the neighbours at the CityPlan coordinates; the odd ones end at the border streets of the
## Old Market (x 988) and the industrial district (x 2012). Liberty Avenue is the wide one (3 lanes each way and
## a planted median); north of Street 1 the Liberty Bridge takes over.
## The quarter covers chunks (2..3, 3..4) = x 1000..2000, z 1500..2500.

const SEED: int = 4242
const CHUNK_SIZE: float = 500.0
const X_MIN: float = 1000.0
const X_MAX: float = 2000.0
const Z_MIN: float = 1500.0
const Z_MAX: float = 2500.0
const STREET_COUNT: int = 12
const STREET_1_Z: float = 1545.0
const STREET_SPACING: float = 82.0
const STREET_HALF_ROAD: float = 7.0
const SIDEWALK: float = 4.0
const ROW_DEPTH: float = 26.0
const LOT_MIN_W: float = 16.0
const LOT_MAX_W: float = 28.0
const EDGE_MARGIN: float = 2.0

## Avenues (north-south): id, name key, centre x, half road width.
const AVENUES: Array[Dictionary] = [
	{"id": &"ave_oaks", "name_key": "DISTRICT_AVE_OAKS", "x": 1060.0, "half": 7.0},
	{"id": &"ave_cypress", "name_key": "DISTRICT_AVE_CYPRESS", "x": 1300.0, "half": 7.0},
	{"id": &"ave_liberty", "name_key": "DISTRICT_AVE_LIBERTY", "x": CityPlan.LIBERTY_X, "half": CityFrame.LIBERTY_HALF},
	{"id": &"ave_cedars", "name_key": "DISTRICT_AVE_CEDARS", "x": 1820.0, "half": 7.0},
]


## Centre line z of Street [param n] (1..12).
static func street_z(n: int) -> float:
	return STREET_1_Z + float(n - 1) * STREET_SPACING


## The whole South Quarter layout for [param seed].
static func build(seed: int = SEED) -> DistrictLayout:
	var lay: DistrictLayout = LayoutKit.start(CityPlan.SOUTH_QUARTER, seed, &"south_brick")
	lay.sidewalk_width = SIDEWALK
	for n: int in range(1, STREET_COUNT + 1):
		LayoutKit.street_x(lay, "street_%d" % n, "DISTRICT_STREET_%d" % n, street_z(n), X_MIN, X_MAX, STREET_HALF_ROAD,
				{"surface": "asphalt_old"})
	for a: Dictionary in AVENUES:
		var liberty: bool = a["id"] == &"ave_liberty"
		# Liberty Avenue runs on to the ring road; the others end at Street 12.
		LayoutKit.street_z(lay, String(a["id"]), str(a["name_key"]), float(a["x"]), STREET_1_Z, Z_MAX if liberty else street_z(STREET_COUNT),
				float(a["half"]), {"kind": "avenue", "lanes": 3, "median": CityFrame.LIBERTY_MEDIAN, "speed_kmh": 50.0, "surface": "asphalt",
				"furniture": {"lamp_step": 28.0}} if liberty else {"surface": "asphalt_old"})
	_add_landmarks(lay)
	LayoutKit.call_extra(lay, LayoutKit.landmark_list_path(lay), &"apply_lots")
	_add_generic_lots(lay, seed)
	_add_edges(lay)
	_add_life(lay)
	_add_cameras(lay)
	_add_locations(lay)
	LayoutKit.call_extra(lay, LayoutKit.landmark_list_path(lay), &"apply_locations")
	lay.elevated = [
		{"from": Vector3(1300.0, 0.0, Z_MIN), "to": Vector3(1300.0, 0.0, 2000.0)},
		{"from": Vector3(1300.0, 0.0, 2000.0), "to": Vector3(1300.0, 0.0, Z_MAX)},
	]
	return lay


static func _lot(id: String, kind: StringName, x0: float, z0: float, x1: float, z1: float, facing: float,
		floors_min: int, floors_max: int) -> Dictionary:
	return {"id": StringName(id), "kind": kind, "rect": Rect2(x0, z0, x1 - x0, z1 - z0), "facing": facing,
			"floors_min": floors_min, "floors_max": floors_max}


static func _add_landmarks(lay: DistrictLayout) -> void:
	var s1: float = street_z(1)
	var s2: float = street_z(2)
	var s3: float = street_z(3)
	var s4: float = street_z(4)
	var s5: float = street_z(5)
	var s6: float = street_z(6)
	var s9: float = street_z(9)
	var s11: float = street_z(11)
	var edge: float = STREET_HALF_ROAD + SIDEWALK
	# Station: corner of Street 4 and Liberty Avenue, front on Street 4 (lot only; the station agent builds it).
	lay.lots.append(_lot("lot_station", &"station", 1577.0, s4 - edge - 36.0, 1621.0, s4 - edge, 0.0, 3, 3))
	lay.lots.append(_lot("lot_station_yard", &"yard", 1577.0, s3 + edge, 1621.0, s4 - edge - 36.0, 0.0, 0, 0))
	# Boys' club next to the station.
	lay.lots.append(_lot("lot_club", &"club", 1625.0, s4 - edge - 26.0, 1651.0, s4 - edge, 0.0, 2, 2))
	# Shaul's grocery on Street 3, west of Liberty, front facing Street 3 (north).
	lay.lots.append(_lot("lot_grocery", &"grocery", 1522.0, s3 + edge, 1542.0, s3 + edge + 22.0, PI, 4, 4))
	# Basketball court on Street 5 (fenced).
	lay.lots.append(_lot("lot_court", &"court", 1400.0, s5 + edge + 2.0, 1440.0, s5 + edge + 30.0, PI, 0, 0))
	# Three housing towers on Street 6 with their courtyard.
	var tx: Array[float] = [1330.0, 1395.0, 1460.0]
	var names: Array[String] = ["lot_tower_a", "lot_tower_b", "lot_tower_c"]
	for k: int in 3:
		lay.lots.append(_lot(names[k], &"tower", tx[k], s6 + edge + 2.0, tx[k] + 24.0, s6 + edge + 26.0, PI, 9, 9))
	lay.lots.append(_lot("lot_tower_yard", &"yard", 1320.0, s6 + edge + 26.0, 1500.0, street_z(7) - edge - 2.0,
			0.0, 0, 0))
	# Gang warehouse on Street 9 (front on Street 9) with its back yard.
	lay.lots.append(_lot("lot_warehouse_st9", &"warehouse", 1430.0, s9 + edge + 2.0, 1480.0, s9 + edge + 34.0,
			PI, 2, 2))
	lay.lots.append(_lot("lot_warehouse_yard", &"yard", 1430.0, s9 + edge + 34.0, 1480.0, street_z(10) - edge - 2.0,
			0.0, 0, 0))
	# The building across Street 9 whose roof is the lookout (missions 0.2 / 0.3).
	lay.lots.append(_lot("lot_lookout_st9", &"lookout", 1440.0, s9 - edge - 26.0, 1462.0, s9 - edge, 0.0, 5, 5))
	# Abandoned garage on Street 11 under the elevated line (mission 1.1).
	lay.lots.append(_lot("lot_garage_st11", &"garage", 1313.0, s11 + edge + 2.0, 1337.0, s11 + edge + 22.0, PI, 1, 1))
	# South entrance of the river tunnel, Street 2, 200 m east of Liberty (built by the city frame).
	lay.lots.append(_lot("lot_tunnel", &"tunnel", 1745.0, s1 + edge + 2.0, 1775.0, s2 - edge, 0.0, 0, 0))


static func _add_generic_lots(lay: DistrictLayout, seed: int) -> void:
	var xs: Array[Vector2] = []
	var prev: float = X_MIN + EDGE_MARGIN
	for a: Dictionary in AVENUES:
		var e: float = float(a["half"]) + SIDEWALK
		xs.append(Vector2(prev, float(a["x"]) - e))
		prev = float(a["x"]) + e
	xs.append(Vector2(prev, X_MAX - EDGE_MARGIN))
	var edge: float = STREET_HALF_ROAD + SIDEWALK
	var block: int = 0
	for n: int in range(1, STREET_COUNT):
		var z0: float = street_z(n) + edge
		var z1: float = street_z(n + 1) - edge
		for xr: Vector2 in xs:
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = hash(Vector3i(seed, n, block))
			# North row faces street n (front to -Z), south row faces street n+1 (front to +Z).
			_fill_row(lay, rng, block, 0, xr.x, xr.y, z0, z0 + ROW_DEPTH, PI)
			_fill_row(lay, rng, block, 1, xr.x, xr.y, z1 - ROW_DEPTH, z1, 0.0)
			block += 1


static func _fill_row(lay: DistrictLayout, rng: RandomNumberGenerator, block: int, row: int, x0: float, x1: float,
		z0: float, z1: float, facing: float) -> void:
	var x: float = x0
	var k: int = 0
	while x1 - x >= LOT_MIN_W:
		var w: float = rng.randf_range(LOT_MIN_W, LOT_MAX_W)
		if x1 - (x + w) < LOT_MIN_W:
			w = x1 - x
		var depth: float = (z1 - z0) - rng.randf_range(0.0, 6.0)
		var rz0: float = z0 if facing > 0.0 else z1 - depth
		var rz1: float = rz0 + depth
		var r: Rect2 = Rect2(x + 0.3, rz0, w - 0.6, rz1 - rz0)
		if not _overlaps_any(lay, r):
			var d: Dictionary = {"id": StringName("b_%d_%d_%d" % [block, row, k]), "kind": &"building",
					"rect": r, "facing": facing, "floors_min": 3, "floors_max": 6, "block": block}
			lay.lots.append(d)
		x += w
		k += 1


## The strips outside the grid: a riverside green north of Street 1, houses south of Street 12.
static func _add_edges(lay: DistrictLayout) -> void:
	var z1: float = street_z(1) - STREET_HALF_ROAD - SIDEWALK
	var x: float = X_MIN + 4.0
	var k: int = 0
	while x < X_MAX - 20.0:
		var r: Rect2 = Rect2(x, 1511.5, minf(58.0, X_MAX - 2.0 - x), z1 - 1513.0)
		if not LayoutKit.is_taken(lay, r):
			LayoutKit.lot(lay, "river_green_%d" % k, &"park", r, 0.0, {"density": 0.7})
		x += 60.0
		k += 1
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = lay.seed + 12
	var front: float = street_z(STREET_COUNT) + STREET_HALF_ROAD + SIDEWALK
	LayoutKit.row(lay, rng, "b_south", X_MIN + EDGE_MARGIN, X_MAX - EDGE_MARGIN, front, ROW_DEPTH, PI, LOT_MIN_W, LOT_MAX_W,
			{"floors_min": 3, "floors_max": 5})


## Hot spots of partA, the boys' zones and the posts of the gang's lookouts.
static func _add_life(lay: DistrictLayout) -> void:
	LayoutKit.hot_spot(lay, "hot_south_gang_corner", "CITY_HOT_SOUTH_GANG_CORNER", Vector3(1832.0, 0.15, street_z(8) + 9.0))
	LayoutKit.hot_spot(lay, "hot_south_rail_bridge", "CITY_HOT_SOUTH_RAIL_BRIDGE", Vector3(1309.0, 0.15, street_z(7) - 14.0))
	lay.kid_zones = [
		{"id": &"kids_court", "kind": &"court", "rect": lay.get_lot(&"lot_court")["rect"]},
		{"id": &"kids_club", "kind": &"club", "rect": (lay.get_lot(&"lot_club")["rect"] as Rect2).grow(6.0)},
	]
	lay.lookout_posts = [Vector3(1487.0, 0.15, 2210.5), Vector3(1336.0, 0.15, 1964.0)]


static func _overlaps_any(lay: DistrictLayout, r: Rect2) -> bool:
	for l: Dictionary in lay.lots:
		var o: Rect2 = l["rect"]
		if o.grow(0.5).intersects(r):
			return true
	return false


static func _cam(id: StringName, pos: Vector3, target: Vector3) -> Dictionary:
	return {"id": id, "position": pos, "target": target, "fov_deg": 62.0}


static func _add_cameras(lay: DistrictLayout) -> void:
	var s2: float = street_z(2)
	var s3: float = street_z(3)
	var s4: float = street_z(4)
	var s5: float = street_z(5)
	var s7: float = street_z(7)
	var s9: float = street_z(9)
	lay.cameras.append(_cam(&"south_station_entrance", Vector3(1584.0, 6.5, s4 + 9.0), Vector3(1599.0, 1.5, s4 - 10.0)))
	lay.cameras.append(_cam(&"south_grocery_corner", Vector3(1518.0, 6.0, s3 - 9.0), Vector3(1532.0, 1.2, s3 + 11.0)))
	lay.cameras.append(_cam(&"south_basketball_court", Vector3(1420.0, 6.0, s5 - 9.0), Vector3(1420.0, 0.5, s5 + 26.0)))
	lay.cameras.append(_cam(&"south_street_9", Vector3(1490.0, 6.0, s9 - 9.0), Vector3(1455.0, 1.5, s9 + 12.0)))
	lay.cameras.append(_cam(&"south_rail_bridge", Vector3(1316.0, 5.5, s7 + 9.0), Vector3(1300.0, 1.0, s7 - 16.0)))
	lay.cameras.append(_cam(&"south_tunnel_entrance", Vector3(1790.0, 6.0, s2 + 9.0), Vector3(1760.0, 1.0, s2 - 12.0)))


static func _loc(id: StringName, pos: Vector3, provided_by: String = "district") -> Dictionary:
	return {"id": id, "position": pos, "provided_by": provided_by}


static func _add_locations(lay: DistrictLayout) -> void:
	var edge: float = STREET_HALF_ROAD + SIDEWALK
	var s3: float = street_z(3)
	var s4: float = street_z(4)
	var s6: float = street_z(6)
	var s9: float = street_z(9)
	var s11: float = street_z(11)
	lay.locations.append(_loc(&"loc_station_door", Vector3(1599.0, 0.0, s4 - edge + 1.5)))
	lay.locations.append(_loc(&"loc_station_garage", Vector3(1610.0, 0.0, s3 + edge + 12.0)))
	# Inside the station building: the station scene registers the exact spots; these are fallbacks.
	lay.locations.append(_loc(&"loc_station_staff_room", Vector3(1588.0, 0.0, s4 - edge - 14.0), "station"))
	lay.locations.append(_loc(&"loc_station_cells", Vector3(1612.0, 0.0, s4 - edge - 22.0), "station"))
	lay.locations.append(_loc(&"loc_station_basement", Vector3(1600.0, 0.0, s4 - edge - 28.0), "station"))
	lay.locations.append(_loc(&"loc_monitor_corner", Vector3(1596.0, 0.0, s4 - edge - 8.0), "station"))
	lay.locations.append(_loc(&"loc_grocery", Vector3(1532.0, 0.0, s3 + edge - 1.5)))
	lay.locations.append(_loc(&"loc_grocery_inside", Vector3(1532.0, 0.0, s3 + edge + 6.0)))
	lay.locations.append(_loc(&"loc_noam_home", Vector3(1407.0, 0.0, s6 + edge + 0.5)))
	lay.locations.append(_loc(&"loc_warehouse_st9_back", Vector3(1455.0, 0.0, s9 + edge + 44.0)))
	lay.locations.append(_loc(&"loc_fire_escape_st9", Vector3(1446.0, 0.0, s9 - edge + 1.5)))
	var roof_y: float = 4.3 + 4.0 * 3.2
	lay.locations.append(_loc(&"loc_roof_st9", Vector3(1451.0, roof_y, s9 - edge - 8.0)))
	lay.locations.append(_loc(&"loc_garage_st11", Vector3(1325.0, 0.0, s11 + edge + 0.5)))
	lay.locations.append(_loc(&"loc_garage_st11_inside", Vector3(1325.0, 0.0, s11 + edge + 12.0)))
	lay.locations.append(_loc(&"loc_court", Vector3(1420.0, 0.0, street_z(5) + edge + 16.0)))
	lay.locations.append(_loc(&"loc_club", Vector3(1638.0, 0.0, s4 - edge + 1.5)))
	lay.locations.append(_loc(&"loc_tunnel_entrance", Vector3(1760.0, 0.0, street_z(2) - edge - 2.0)))

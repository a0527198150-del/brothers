class_name LayoutOldMarket
extends RefCounted
## Old Market: narrow cobbled streets between the coast road and the South Quarter. Base layout by the city frame:
## the streets at the CityPlan coordinates, small old houses with shops, a few alleys and squares.

const SEED: int = 5101
const X_WEST: float = 230.0
const X_BORDER: float = 990.0
const NAMES: Array[String] = ["CITY_ST_COPPER", "CITY_ST_CLOTH", "CITY_ST_SPICE", "CITY_ST_BAKERS", "CITY_ST_STALLS", "CITY_ST_POTTERS"]


static func build(seed_value: int = SEED) -> DistrictLayout:
	var lay: DistrictLayout = LayoutKit.start(CityPlan.OLD_MARKET, seed_value, &"market_old")
	lay.sidewalk_width = 3.5
	var cob: Dictionary = {"surface": "cobble", "speed_kmh": 30.0}
	var zs: Array[StringName] = []
	for i: int in CityPlan.CONNECT_X1000_SOUTH.size():
		var id: String = "market_street_%d" % (i + 1)
		LayoutKit.street_x(lay, id, NAMES[i], CityPlan.CONNECT_X1000_SOUTH[i], X_WEST, 1000.0, 7.0, cob)
		zs.append(StringName(id))
	LayoutKit.street_z(lay, "market_ave_480", "CITY_ST_WEAVERS", 480.0, 1627.0, 2500.0, 7.0, {"surface": "asphalt_old"})
	LayoutKit.street_z(lay, "market_ave_760", "CITY_ST_BASKETS", 760.0, 1627.0, 2500.0, 7.0, {"surface": "asphalt_old"})
	# Border street with the South Quarter: its odd streets end here.
	LayoutKit.street_z(lay, "market_border", "CITY_ST_TAILORS", X_BORDER, 1545.0, 2447.0, 6.0, {"surface": "asphalt_old", "sidewalk": 3.0})
	LayoutKit.street_x(lay, "market_quay", "CITY_ST_RIVER_QUAY", 1545.0, 480.0, X_BORDER, 6.0, {"surface": "cobble", "speed_kmh": 30.0})
	LayoutKit.street_z(lay, "market_quay_link", "CITY_ST_WEAVERS", 480.0, 1545.0, 1627.0, 6.0, {"surface": "cobble", "speed_kmh": 30.0})
	LayoutKit.call_extra(lay, LayoutKit.landmark_list_path(lay), &"apply_lots")
	var xs: Array[StringName] = [&"market_ave_480", &"market_ave_760", &"market_border"]
	var o: Dictionary = {"depth": 18.0, "min_w": 9.0, "max_w": 17.0, "center": "yard", "center_options": {"clutter": true}}
	LayoutKit.fill_grid(lay, xs, zs, o)
	# West blocks behind the coast road.
	for j: int in zs.size() - 1:
		var z0: float = CityPlan.CONNECT_X1000_SOUTH[j] + 10.5
		var z1: float = CityPlan.CONNECT_X1000_SOUTH[j + 1] - 10.5
		LayoutKit.fill_block(lay, "ol_w_%d" % j, Rect2(245.0, z0, 480.0 - 10.5 - 245.0, z1 - z0), o)
	LayoutKit.fill_block(lay, "ol_q_a", Rect2(490.5, 1554.5, 259.0, 62.0), o)
	LayoutKit.fill_block(lay, "ol_q_b", Rect2(770.5, 1554.5, 208.0, 62.0), o)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	LayoutKit.row(lay, rng, "ol_south", 245.0, 978.0, 2457.5, 18.0, PI, 10.0, 18.0)
	_cameras(lay)
	return lay


static func _cameras(lay: DistrictLayout) -> void:
	LayoutKit.camera(lay, "market_hall_entrance", Vector3(770.0, 6.0, 1800.0), Vector3(752.0, 1.0, 1775.0))
	LayoutKit.camera(lay, "market_pawn_shop", Vector3(470.0, 6.0, 1964.0), Vector3(500.0, 1.0, 1955.0))
	LayoutKit.camera(lay, "market_copper_street", Vector3(640.0, 6.0, 1636.0), Vector3(670.0, 1.0, 1627.0))
	LayoutKit.camera(lay, "market_bakery", Vector3(850.0, 6.0, 2128.0), Vector3(880.0, 1.0, 2119.0))
	LayoutKit.camera(lay, "market_laundry_alley", Vector3(600.0, 6.0, 2292.0), Vector3(630.0, 1.0, 2283.0))
	LayoutKit.camera(lay, "market_red_line_station", Vector3(340.0, 6.0, 1800.0), Vector3(370.0, 1.0, 1791.0))

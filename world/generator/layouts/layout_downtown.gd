class_name LayoutDowntown
extends RefCounted
## Downtown: glass and stone towers, wide sidewalks with trees, the central square on Liberty Avenue. Base layout
## by the city frame.

const SEED: int = 5401
const X_AVES: Array[float] = [1060.0, 1300.0, CityPlan.LIBERTY_X, 1820.0]
const X_AVE_NAMES: Array[String] = ["CITY_ST_COMMERCE", "CITY_ST_CLOCK", "DISTRICT_AVE_LIBERTY", "CITY_ST_GLASS"]
const Z_STREETS: Array[float] = [270.0, 400.0, 530.0, 660.0, 790.0, 920.0, 1050.0, 1310.0]
const Z_NAMES: Array[String] = ["CITY_BLVD_NORTH", "CITY_ST_CITY_HALL", "CITY_ST_FOUNTAIN", "CITY_ST_SQUARE", "CITY_ST_BANKS", "CITY_ST_EXCHANGE",
		"CITY_ST_ARCHIVE", "CITY_BLVD_RIVER"]
const EDGE: float = 11.5


static func build(seed_value: int = SEED) -> DistrictLayout:
	var lay: DistrictLayout = LayoutKit.start(CityPlan.DOWNTOWN, seed_value, &"downtown_tower", &"concrete")
	lay.sidewalk_width = 4.5
	var fresh: Dictionary = {"surface": "asphalt_new"}
	for i: int in Z_STREETS.size():
		# The streets at the CityPlan coordinates cross the whole district; the middle ones end at the outer avenues.
		var whole: bool = CityPlan.CONNECT_X1000_NORTH.has(Z_STREETS[i])
		var east: float = 2000.0 if CityPlan.CONNECT_X2000_NORTH.has(Z_STREETS[i]) else 1820.0
		LayoutKit.street_x(lay, "dt_street_%d" % int(Z_STREETS[i]), Z_NAMES[i], Z_STREETS[i], 1000.0 if whole else 1060.0, east, 7.0, fresh)
	for k: int in X_AVES.size():
		var liberty: bool = is_equal_approx(X_AVES[k], CityPlan.LIBERTY_X)
		var top: float = 90.0 if CityPlan.RING_NORTH_JUNCTIONS_X.has(X_AVES[k]) else 270.0
		LayoutKit.street_z(lay, "dt_ave_%d" % int(X_AVES[k]), X_AVE_NAMES[k], X_AVES[k], top, 1310.0, CityFrame.LIBERTY_HALF if liberty else 7.0,
				{"kind": "avenue", "lanes": 3, "median": CityFrame.LIBERTY_MEDIAN, "speed_kmh": 50.0, "surface": "asphalt_new"} if liberty else fresh)
	# Open places first: the central square, the river front, a small park.
	LayoutKit.lot(lay, "dt_central_square", &"plaza", Rect2(1578.0, 672.5, 74.0, 106.0), 0.0)
	LayoutKit.lot(lay, "dt_river_park", &"park", Rect2(1590.0, 1068.0, 130.0, 100.0), 0.0, {"density": 0.7, "tree": &"tree_tall"})
	var xs: Array[StringName] = [&"dt_ave_1060", &"dt_ave_1300", &"dt_ave_1560", &"dt_ave_1820"]
	var core: Dictionary = {"depth": 44.0, "min_w": 28.0, "max_w": 46.0}
	LayoutKit.fill_grid(lay, xs, [&"dt_street_270", &"dt_street_400", &"dt_street_530", &"dt_street_660", &"dt_street_790", &"dt_street_920", &"dt_street_1050"], core)
	var mid: Dictionary = {"depth": 36.0, "min_w": 24.0, "max_w": 40.0, "lot": {"style": &"downtown_office"}, "center": "parking"}
	LayoutKit.fill_grid(lay, xs, [&"dt_street_1050", &"dt_street_1310"], mid)
	for j: int in 4:
		var z0: float = [270.0, 530.0, 790.0, 1050.0][j] + EDGE
		var z1: float = [530.0, 790.0, 1050.0, 1310.0][j] - EDGE
		LayoutKit.fill_block(lay, "dt_w_%d" % j, Rect2(1002.0, z0, 1060.0 - EDGE - 1002.0, z1 - z0), {"depth": 40.0, "min_w": 24.0, "max_w": 40.0, "sides": ["e"], "lot": {"style": &"downtown_office"}})
	LayoutKit.fill_block(lay, "dt_e_0", Rect2(1820.0 + EDGE, 281.5, 166.0, 497.0), mid)
	LayoutKit.fill_block(lay, "dt_e_1", Rect2(1820.0 + EDGE, 801.5, 166.0, 497.0), mid)
	for x0: float in [1002.0, 1311.5, 1578.0]:
		var x1: float = {1002.0: 1288.0, 1311.5: 1542.0, 1578.0: 1990.0}[x0]
		LayoutKit.fill_block(lay, "dt_n_%d" % int(x0), Rect2(x0, 96.0, x1 - x0, 162.0), {"depth": 38.0, "min_w": 26.0, "max_w": 44.0, "sides": ["s", "e", "w"],
				"lot": {"style": &"downtown_office"}, "center": "parking"})
	_cameras(lay)
	return lay


static func _cameras(lay: DistrictLayout) -> void:
	LayoutKit.camera(lay, "downtown_central_square", Vector3(1576.0, 7.0, 668.0), Vector3(1610.0, 1.0, 710.0))
	LayoutKit.camera(lay, "downtown_banks_street", Vector3(1420.0, 6.0, 800.0), Vector3(1450.0, 1.0, 790.0))
	LayoutKit.camera(lay, "downtown_glass_tower", Vector3(1809.0, 6.0, 541.0), Vector3(1790.0, 1.0, 570.0))
	LayoutKit.camera(lay, "downtown_parking", Vector3(1776.0, 6.0, 1040.0), Vector3(1760.0, 0.5, 1075.0))
	LayoutKit.camera(lay, "downtown_metro_square", Vector3(1544.0, 6.0, 671.0), Vector3(1530.0, 1.0, 650.0))
	LayoutKit.camera(lay, "downtown_metro_city_hall", Vector3(1544.0, 6.0, 340.0), Vector3(1530.0, 1.0, 320.0))

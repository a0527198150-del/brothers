class_name LayoutIndustrial
extends RefCounted
## Industrial district: wide streets for trucks, sheet-metal halls, yards, the freight rail yard. Base layout by
## the city frame.

const SEED: int = 5201
const X_BORDER: float = 2012.0
const X_MAIN: float = 2400.0
const X_RAIL_STREET: float = 2560.0
const X_EAST: float = 2820.0


static func build(seed_value: int = SEED) -> DistrictLayout:
	var lay: DistrictLayout = LayoutKit.start(CityPlan.INDUSTRIAL, seed_value, &"industrial_metal", &"asphalt_old")
	lay.sidewalk_width = 3.0
	var old: Dictionary = {"surface": "asphalt_old"}
	LayoutKit.street_x(lay, "ind_steel", "CITY_ST_STEEL", 1627.0, 2000.0, X_MAIN, 7.0, old)
	LayoutKit.street_x(lay, "ind_industry", "CITY_ST_INDUSTRY", 1791.0, 2000.0, 2940.0, 7.0, old)
	LayoutKit.street_x(lay, "ind_iron", "CITY_ST_IRON", 1955.0, 2000.0, X_RAIL_STREET, 7.0, old)
	LayoutKit.street_x(lay, "ind_chimneys", "CITY_ST_CHIMNEYS", 2119.0, 2000.0, X_RAIL_STREET, 7.0, old)
	LayoutKit.street_x(lay, "ind_coal", "CITY_ST_COAL", 2283.0, 2000.0, 2940.0, 7.0, old)
	LayoutKit.street_x(lay, "ind_warehouses", "CITY_ST_WAREHOUSES", 2447.0, 2000.0, X_EAST, 7.0, old)
	LayoutKit.street_z(lay, "ind_border", "CITY_ST_WORKSHOPS", X_BORDER, 1545.0, 2447.0, 7.0, old)
	LayoutKit.street_z(lay, "ind_main", "CITY_AVE_EAST", X_MAIN, 1627.0, 2500.0, 7.4, {"kind": "avenue", "lanes": 2, "median": 0.4, "surface": "asphalt_old", "parking": false})
	LayoutKit.street_z(lay, "ind_rail", "CITY_ST_RAILWAY", X_RAIL_STREET, 1791.0, 2447.0, 7.0, old)
	LayoutKit.street_z(lay, "ind_east", "CITY_ST_FOUNDRY", X_EAST, 1791.0, 2447.0, 7.0, old)
	var o: Dictionary = {"depth": 44.0, "min_w": 34.0, "max_w": 62.0, "center": "yard", "center_options": {"clutter": true, "ground": "gravel"}}
	LayoutKit.lot(lay, "ind_rail_yard", &"gravel", Rect2(2590.0, 1806.0, 150.0, 460.0), 0.0, {"clear": true})
	LayoutKit.lot(lay, "ind_containers", &"containers", Rect2(2575.0, 2296.0, 100.0, 60.0), 0.0, {"high": 2})
	LayoutKit.lot(lay, "ind_tanks", &"tanks", Rect2(2690.0, 2300.0, 100.0, 50.0), 0.0, {"radius": 8.0})
	LayoutKit.fill_grid(lay, [&"ind_border", &"ind_main"], [&"ind_steel", &"ind_industry", &"ind_iron", &"ind_chimneys", &"ind_coal", &"ind_warehouses"], o)
	LayoutKit.fill_grid(lay, [&"ind_main", &"ind_rail"], [&"ind_industry", &"ind_iron", &"ind_chimneys", &"ind_coal", &"ind_warehouses"],
			{"depth": 40.0, "min_w": 30.0, "max_w": 56.0})
	LayoutKit.fill_grid(lay, [&"ind_rail", &"ind_east"], [&"ind_coal", &"ind_warehouses"], {"depth": 40.0, "min_w": 34.0, "max_w": 60.0})
	LayoutKit.fill_block(lay, "in_e", Rect2(2754.0, 1801.0, 54.0, 470.0), {"depth": 40.0, "min_w": 34.0, "max_w": 60.0, "sides": ["e"]})
	LayoutKit.fill_block(lay, "in_river", Rect2(2024.0, 1514.0, 352.0, 102.0), {"depth": 40.0, "min_w": 34.0, "max_w": 60.0, "sides": ["s"]})
	LayoutKit.fill_block(lay, "in_east_strip", Rect2(2831.0, 1801.0, 100.0, 470.0), {"depth": 50.0, "min_w": 40.0, "max_w": 66.0, "sides": ["w"]})
	_cameras(lay)
	return lay


static func _cameras(lay: DistrictLayout) -> void:
	LayoutKit.camera(lay, "ind_steel_gate", Vector3(2120.0, 6.0, 1636.0), Vector3(2150.0, 1.0, 1627.0))
	LayoutKit.camera(lay, "ind_east_cartons", Vector3(2650.0, 6.0, 1800.0), Vector3(2680.0, 1.0, 1791.0))
	LayoutKit.camera(lay, "ind_scrapyard_gate", Vector3(2240.0, 6.0, 1964.0), Vector3(2270.0, 1.0, 1955.0))
	LayoutKit.camera(lay, "ind_warehouse_road", Vector3(2240.0, 6.0, 2456.0), Vector3(2270.0, 1.0, 2447.0))
	LayoutKit.camera(lay, "ind_coal_street", Vector3(2900.0, 6.0, 2292.0), Vector3(2930.0, 1.0, 2283.0))
	LayoutKit.camera(lay, "ind_mack_diner", Vector3(2412.0, 6.0, 2292.0), Vector3(2390.0, 1.0, 2310.0))

class_name LayoutHill
extends RefCounted
## The Hill: white villas with red roofs, pines and cypresses, the winding View Road up to 60 m. Base layout by the
## city frame.

const SEED: int = 5501
const X_MAIN: float = 2400.0


static func build(seed_value: int = SEED) -> DistrictLayout:
	var lay: DistrictLayout = LayoutKit.start(CityPlan.HILL, seed_value, &"hill_villa", &"grass")
	lay.sidewalk_width = 2.4
	var fresh: Dictionary = {"surface": "asphalt_new", "parking": false}
	LayoutKit.street_x(lay, "hill_gate_street", "CITY_AVE_HILL", 1310.0, 2000.0, X_MAIN, 7.0, fresh)
	LayoutKit.street_x(lay, "hill_pines", "CITY_ST_PINES", 790.0, 2000.0, 2940.0, 7.0, fresh)
	LayoutKit.street_x(lay, "hill_cliff", "CITY_ST_CLIFF", 270.0, 2000.0, X_MAIN, 7.0, fresh)
	LayoutKit.street_z(lay, "hill_main", "CITY_AVE_HILL", X_MAIN, 90.0, 1310.0, 7.0, fresh)
	# View Road: seven bends from Pine Street to the top and down to the main avenue.
	LayoutKit.path(lay, "hill_view_road", "CITY_ROAD_VIEW", PackedVector3Array([Vector3(2820.0, 0.0, 790.0), Vector3(2822.0, 0.0, 690.0),
			Vector3(2770.0, 0.0, 640.0), Vector3(2650.0, 0.0, 655.0), Vector3(2560.0, 0.0, 640.0), Vector3(2530.0, 0.0, 590.0), Vector3(2580.0, 0.0, 545.0),
			Vector3(2700.0, 0.0, 535.0), Vector3(2740.0, 0.0, 480.0), Vector3(2690.0, 0.0, 430.0), Vector3(2590.0, 0.0, 440.0), Vector3(2540.0, 0.0, 400.0),
			Vector3(2570.0, 0.0, 340.0), Vector3(2640.0, 0.0, 290.0), Vector3(2610.0, 0.0, 225.0), Vector3(2500.0, 0.0, 205.0), Vector3(X_MAIN, 0.0, 200.0)]),
			5.5, {"surface": "asphalt_new", "kind": "lane", "speed_kmh": 40.0, "guard_rail": "both", "shoulder": 1.2, "parking": false})
	LayoutKit.street_z(lay, "hill_estates", "CITY_ROAD_ESTATES", 2200.0, 270.0, 1310.0, 6.0, {"surface": "asphalt_new", "parking": false})
	var o: Dictionary = {"depth": 40.0, "min_w": 30.0, "max_w": 42.0}
	LayoutKit.fill_grid(lay, [&"hill_estates", &"hill_main"], [&"hill_cliff", &"hill_pines", &"hill_gate_street"], o)
	LayoutKit.fill_block(lay, "hi_w_0", Rect2(2010.0, 282.0, 178.0, 496.0), o)
	LayoutKit.fill_block(lay, "hi_w_1", Rect2(2010.0, 802.0, 178.0, 496.0), o)
	LayoutKit.fill_block(lay, "hi_e_1", Rect2(2412.0, 802.0, 500.0, 480.0), {"depth": 42.0, "min_w": 32.0, "max_w": 44.0, "sides": ["n", "w"]})
	LayoutKit.along_path(lay, &"hill_view_road", "villa_r", 1.0, 46.0, Vector2(34.0, 34.0), 3.0)
	LayoutKit.along_path(lay, &"hill_view_road", "villa_l", -1.0, 46.0, Vector2(34.0, 34.0), 3.0)
	var woods: Array[Rect2] = [Rect2(2470.0, 880.0, 420.0, 380.0), Rect2(2010.0, 100.0, 370.0, 150.0), Rect2(2650.0, 100.0, 240.0, 120.0), Rect2(2780.0, 260.0, 130.0, 330.0),
			Rect2(2420.0, 270.0, 90.0, 300.0)]
	for i: int in woods.size():
		LayoutKit.lot(lay, "hill_wood_%d" % i, &"forest", woods[i], 0.0, {"density": 0.5, "ground": "grass"})
	_cameras(lay)
	return lay


static func _on(x: float, up: float, z: float) -> Vector3:
	return Vector3(x, CityPlan.ground_height(x, z) + up, z)


static func _cameras(lay: DistrictLayout) -> void:
	LayoutKit.camera(lay, "hill_gate", _on(2390.0, 6.0, 1298.0), _on(2400.0, 1.0, 1270.0))
	LayoutKit.camera(lay, "hill_lookout", _on(2592.0, 6.0, 452.0), _on(2620.0, 1.0, 436.0))
	LayoutKit.camera(lay, "hill_view_road", _on(2812.0, 6.0, 780.0), _on(2822.0, 1.0, 745.0))
	LayoutKit.camera(lay, "hill_tennis_parking", _on(2210.0, 6.0, 1190.0), _on(2200.0, 1.0, 1160.0))
	LayoutKit.camera(lay, "hill_pine_street", _on(2300.0, 6.0, 800.0), _on(2330.0, 1.0, 790.0))
	LayoutKit.camera(lay, "hill_water_tower", _on(2410.0, 6.0, 290.0), _on(2385.0, 1.0, 270.0))

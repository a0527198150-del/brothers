class_name LayoutOutskirts
extends RefCounted
## Outskirts: fields and barns along Highway 9, the quarry pit, the old army base, the airfield strip and the radio
## hill in the east wing. Base layout by the city frame.

const SEED: int = 5601


static func build(seed_value: int = SEED) -> DistrictLayout:
	var lay: DistrictLayout = LayoutKit.start(CityPlan.OUTSKIRTS, seed_value, &"farm", &"dry_grass")
	lay.sidewalk_width = 0.0
	var gravel: Dictionary = {"surface": "gravel", "kind": "track", "lamps": false, "speed_kmh": 50.0, "shoulder": 1.2}
	var dirt: Dictionary = {"surface": "dirt", "kind": "track", "lamps": false, "speed_kmh": 30.0, "shoulder": 1.0}
	var hw: float = CityPlan.HIGHWAY_9_Z
	# Field road south of the highway.
	LayoutKit.path(lay, "out_fields_road", "CITY_ROAD_FIELDS", PackedVector3Array([Vector3(600.0, 0.0, hw), Vector3(602.0, 0.0, 2780.0), Vector3(660.0, 0.0, 2850.0),
			Vector3(900.0, 0.0, 2862.0), Vector3(1200.0, 0.0, 2850.0), Vector3(1430.0, 0.0, 2840.0), Vector3(1490.0, 0.0, 2780.0), Vector3(1492.0, 0.0, hw)]), 4.5, gravel)
	# Quarry road: along the pit's west rim to the old base; a haul road goes down into the pit.
	LayoutKit.path(lay, "out_quarry_road", "CITY_ROAD_QUARRY", PackedVector3Array([Vector3(1780.0, 0.0, hw), Vector3(1784.0, 0.0, 2760.0), Vector3(1800.0, 0.0, 2920.0),
			Vector3(1850.0, 0.0, 3020.0), Vector3(1960.0, 0.0, 3052.0), Vector3(1990.0, 0.0, 3085.0), Vector3(1990.0, 0.0, 3130.0)]), 5.0, gravel.merged({"dead_end": "open"}))
	LayoutKit.path(lay, "out_haul_road", "", _haul_road(), 5.0, {"surface": "gravel", "kind": "track", "lamps": false, "speed_kmh": 20.0, "shoulder": 1.0, "keep_y": true, "dead_end": "open", "furniture": {"power": false}})
	# Airport road: from the highway's end along the runway back to the ring road. Then the dirt track up the radio hill.
	LayoutKit.path(lay, "out_airport_road", "CITY_ROAD_AIRPORT", PackedVector3Array([Vector3(CityPlan.HIGHWAY_9_X1, 0.0, hw), Vector3(3388.0, 0.0, 2640.0), Vector3(3410.0, 0.0, 2540.0),
			Vector3(3410.0, 0.0, 2200.0), Vector3(3410.0, 0.0, 1800.0), Vector3(3404.0, 0.0, 1690.0), Vector3(3340.0, 0.0, 1624.0), Vector3(3240.0, 0.0, 1616.0), Vector3(3110.0, 0.0, 1650.0),
			Vector3(3040.0, 0.0, 1712.0), Vector3(2970.0, 0.0, 1722.0)]), 5.5, {"surface": "asphalt_old", "kind": "street", "lamps": false, "speed_kmh": 60.0, "shoulder": 1.4, "parking": false, "signals": false})
	LayoutKit.path(lay, "out_tower_road", "CITY_ROAD_TOWER", PackedVector3Array([Vector3(2970.0, 0.0, 1180.0), Vector3(3060.0, 0.0, 1178.0), Vector3(3180.0, 0.0, 1150.0), Vector3(3330.0, 0.0, 1120.0),
			Vector3(3440.0, 0.0, 1010.0), Vector3(3440.0, 0.0, 860.0), Vector3(3340.0, 0.0, 745.0), Vector3(3200.0, 0.0, 740.0), Vector3(3110.0, 0.0, 830.0), Vector3(3120.0, 0.0, 950.0),
			Vector3(3220.0, 0.0, 1020.0), Vector3(3320.0, 0.0, 975.0), Vector3(3325.0, 0.0, 890.0), Vector3(3262.0, 0.0, 868.0)]), 4.0, dirt.merged({"dead_end": "open"}))
	# Fields.
	var fields: Array[Array] = [["field_wheat", 440.0, 2700.0, 150.0, 130.0], ["field_corn", 620.0, 2700.0, 200.0, 130.0], ["field_wheat", 850.0, 2700.0, 300.0, 140.0],
			["field_corn", 1170.0, 2700.0, 300.0, 130.0], ["field_wheat", 200.0, 2700.0, 200.0, 240.0], ["field_wheat", 640.0, 2875.0, 260.0, 100.0], ["field_corn", 1000.0, 2875.0, 240.0, 100.0],
			["field_wheat", 1280.0, 2565.0, 260.0, 95.0], ["field_corn", 260.0, 2565.0, 180.0, 95.0], ["field_wheat", 1600.0, 2570.0, 280.0, 90.0],
			["field_wheat", 2440.0, 2700.0, 320.0, 260.0], ["field_corn", 2820.0, 2700.0, 260.0, 240.0], ["field_wheat", 3010.0, 1240.0, 220.0, 120.0]]
	for i: int in fields.size():
		var f: Array = fields[i]
		LayoutKit.lot(lay, "out_field_%d" % i, StringName(str(f[0])), Rect2(float(f[1]), float(f[2]), float(f[3]), float(f[4])))
	# Farms between the fields.
	LayoutKit.lot(lay, "out_barn_a", &"building", Rect2(912.0, 2884.0, 26.0, 16.0), PI, {"type": &"barn", "facade": &"facade_wood_red"})
	LayoutKit.lot(lay, "out_house_a", &"building", Rect2(950.0, 2882.0, 14.0, 11.0), PI, {"type": &"house", "facade": &"facade_wood_white"})
	LayoutKit.lot(lay, "out_barn_b", &"building", Rect2(1262.0, 2880.0, 26.0, 16.0), PI, {"type": &"barn", "facade": &"facade_wood_brown"})
	LayoutKit.lot(lay, "out_house_b", &"building", Rect2(1300.0, 2878.0, 14.0, 11.0), PI, {"type": &"house", "facade": &"facade_wood_white"})
	# Pine woods: the east edge, round the radio hill and the base.
	var woods: Array[Rect2] = [Rect2(3430.0, 1500.0, 62.0, 1180.0), Rect2(3010.0, 80.0, 470.0, 420.0), Rect2(3000.0, 2580.0, 180.0, 80.0), Rect2(1560.0, 2720.0, 180.0, 260.0),
			Rect2(2140.0, 2720.0, 260.0, 260.0), Rect2(1530.0, 3060.0, 240.0, 380.0), Rect2(2240.0, 3040.0, 240.0, 420.0), Rect2(3010.0, 1760.0, 150.0, 700.0)]
	for i2: int in woods.size():
		LayoutKit.lot(lay, "out_wood_%d" % i2, &"forest", woods[i2], 0.0, {"density": 0.35, "ground": "dry_grass"})
	LayoutKit.lot(lay, "out_runway", &"concrete", Rect2(CityPlan.RUNWAY_X - 15.0, CityPlan.RUNWAY_Z0, 30.0, CityPlan.RUNWAY_Z1 - CityPlan.RUNWAY_Z0), 0.0, {"ground": "asphalt_old"})
	LayoutKit.lot(lay, "out_base_yard", &"concrete", Rect2(1900.0, 3140.0, 180.0, 120.0), 0.0, {"fence": "chain", "fence_height": 3.0})
	lay.power_lines.append({"points": PackedVector3Array([Vector3(440.0, 0.0, 2662.0), Vector3(3290.0, 0.0, 2662.0)]), "spacing": 42.0})
	_cameras(lay)
	return lay


## The road from the quarry's rim down its terraces to the bottom, with a landing on every terrace.
static func _haul_road() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var c: Vector2 = CityPlan.QUARRY_CENTER
	var n: int = 120
	out.append(Vector3(1800.0, 0.0, 2920.0))
	for i: int in n + 1:
		var t: float = float(i) / float(n)
		var a: float = PI * 0.9 + t * TAU * 1.12
		var r: float = lerpf(CityPlan.QUARRY_RADIUS + 4.0, 20.0, t)
		out.append(Vector3(c.x + cos(a) * r, -CityPlan.QUARRY_DEPTH * smoothstep(0.02, 0.98, t), c.y + sin(a) * r))
	return out


static func _cameras(lay: DistrictLayout) -> void:
	LayoutKit.camera(lay, "out_interchange_9", Vector3(775.0, 7.0, 2662.0), Vector3(760.0, 1.0, 2640.0))
	LayoutKit.camera(lay, "out_motel_parking", Vector3(1060.0, 6.0, 2666.0), Vector3(1090.0, 1.0, 2680.0))
	LayoutKit.camera(lay, "out_quarry_gate", Vector3(1770.0, 6.0, 2700.0), Vector3(1784.0, 1.0, 2730.0))
	LayoutKit.camera(lay, "out_airfield_gate", Vector3(3420.0, 6.0, 2560.0), Vector3(3400.0, 1.0, 2590.0))
	LayoutKit.camera(lay, "out_tower_road", Vector3(2985.0, 6.0, 1192.0), Vector3(3020.0, 1.0, 1180.0))
	LayoutKit.camera(lay, "out_fields_junction", Vector3(612.0, 6.0, 2694.0), Vector3(600.0, 1.0, 2720.0))

class_name LandmarksSouthQuarter
extends RefCounted
## The enterable places of the South Quarter for LandmarkManager and the layout builder: entries (id, script, front
## centre, yaw), the lots they take, and the old location ids that point at their spots. A layout builder calls
## [method apply_lots] before it fills the rest of the blocks and [method apply_locations] at the end.

const DIR: String = "res://world/landmarks/south/"
const DISTRICT: int = 0

## Fields of a layout's landmark entry; "lot": false = stands over a street, has no lot of its own.
const ENTRIES: Array[Dictionary] = [
	{"id": &"grocery", "script": DIR + "shaul_grocery.gd", "position": Vector3(1532.0, 0.0, 1720.0), "yaw": PI, "district": DISTRICT},
	{"id": &"club", "script": DIR + "youth_club.gd", "position": Vector3(1638.0, 0.0, 1780.0), "yaw": 0.0, "district": DISTRICT},
	{"id": &"towers", "script": DIR + "towers_st6.gd", "position": Vector3(1410.0, 0.0, 1966.0), "yaw": PI, "district": DISTRICT},
	{"id": &"warehouse_st9", "script": DIR + "warehouse_st9.gd", "position": Vector3(1455.0, 0.0, 2212.0), "yaw": PI, "district": DISTRICT},
	{"id": &"lookout_st9", "script": DIR + "lookout_st9.gd", "position": Vector3(1451.0, 0.0, 2190.0), "yaw": 0.0, "district": DISTRICT},
	{"id": &"garage_st11", "script": DIR + "garage_st11.gd", "position": Vector3(1325.0, 0.0, 2376.0), "yaw": PI, "district": DISTRICT},
	{"id": &"bowling_st7", "script": DIR + "bowling_st7.gd", "position": Vector3(1618.0, 0.0, 2048.0), "yaw": PI, "district": DISTRICT},
	{"id": &"flat_st7", "script": DIR + "flat_st7.gd", "position": Vector3(1615.0, 0.0, 2026.0), "yaw": 0.0, "district": DISTRICT},
	{"id": &"house_st11", "script": DIR + "house_st11.gd", "position": Vector3(1600.0, 0.0, 2376.0), "yaw": PI, "district": DISTRICT},
	{"id": &"petrol_station", "script": DIR + "petrol_station.gd", "position": Vector3(1524.0, 0.0, 2294.0), "yaw": PI, "district": DISTRICT},
	{"id": &"attic_st2", "script": DIR + "attic_st2.gd", "position": Vector3(1024.0, 0.0, 1616.0), "yaw": 0.0, "district": DISTRICT},
	{"id": &"platform_st4", "script": DIR + "platform_st4.gd", "position": Vector3(1300.0, 0.0, 1784.0), "yaw": 0.0, "district": DISTRICT, "lot": false},
]
## The station's basement in its lot's frame (StationBuilding.get_ground_holes() gives the same).
const STATION_HOLES: Array[Rect2] = [Rect2(-12.7, -21.7, 25.4, 13.7)]
## Lots of the layout that a landmark stands on now (they keep id and kind for the map; nothing is generated there).
const LOTS: Dictionary = {
	&"lot_grocery": &"grocery", &"lot_club": &"club", &"lot_tower_a": &"towers", &"lot_tower_b": &"towers", &"lot_tower_c": &"towers",
	&"lot_tower_yard": &"towers", &"lot_warehouse_st9": &"warehouse_st9", &"lot_warehouse_yard": &"warehouse_st9",
	&"lot_lookout_st9": &"lookout_st9", &"lot_garage_st11": &"garage_st11",
}
## The towers' lawns between and beside the houses (x from / to at the front row).
const TOWER_LAWNS: Array[Vector2] = [Vector2(1320.0, 1330.0), Vector2(1354.0, 1395.0), Vector2(1419.0, 1460.0), Vector2(1484.0, 1500.0)]
## Location ids used by missions before the landmarks existed -> [landmark, spot].
const ALIASES: Dictionary = {
	&"loc_grocery": [&"grocery", &"door"], &"loc_grocery_inside": [&"grocery", &"inside"], &"loc_noam_home": [&"towers", &"door"],
	&"loc_warehouse_st9_back": [&"warehouse_st9", &"back"], &"loc_fire_escape_st9": [&"lookout_st9", &"fire_escape"],
	&"loc_roof_st9": [&"lookout_st9", &"roof"], &"loc_garage_st11": [&"garage_st11", &"door"],
	&"loc_garage_st11_inside": [&"garage_st11", &"inside"], &"loc_club": [&"club", &"door"],
}


## Entry by id (empty = none).
static func get_entry(id: StringName) -> Dictionary:
	for e: Dictionary in ENTRIES:
		if e["id"] == id:
			return e
	return {}


## World transform of an entry's frame.
static func entry_transform(e: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), e["position"])


## Ground rectangle (x, z) of the landmark's lot in the world.
static func world_rect(e: Dictionary) -> Rect2:
	var size: Vector2 = (load(str(e["script"])) as GDScript).call(&"get_size")
	return turn_rect(entry_transform(e), Rect2(-size.x * 0.5, -size.y, size.x, size.y))


## Where the ground must be open for cellars (world rectangles).
static func world_holes(e: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var holes: Array[Rect2] = (load(str(e["script"])) as GDScript).call(&"get_ground_holes")
	for h: Rect2 in holes:
		out.append(turn_rect(entry_transform(e), h))
	return out


## A local x / z rectangle in the world (yaw in quarter turns).
static func turn_rect(xf: Transform3D, r: Rect2) -> Rect2:
	var a: Vector3 = xf * Vector3(r.position.x, 0.0, r.position.y)
	var b: Vector3 = xf * Vector3(r.end.x, 0.0, r.end.y)
	return Rect2(Vector2(a.x, a.z), Vector2(b.x - a.x, b.z - a.z)).abs()


## Marks the lots landmarks stand on, adds lots for the new ones and, when the layout knows landmarks, the entries.
static func apply_lots(lay: DistrictLayout) -> void:
	for lot: Dictionary in lay.lots:
		if LOTS.has(lot["id"]):
			lot["landmark"] = LOTS[lot["id"]]
	for q: int in TOWER_LAWNS.size():
		var tower: Dictionary = lay.get_lot(&"lot_tower_b")
		var t: Rect2 = tower["rect"]
		lay.lots.append({"id": StringName("lot_tower_lawn_%d" % q), "kind": &"yard", "facing": PI, "floors_min": 0, "floors_max": 0, "landmark": &"towers",
				"rect": Rect2(TOWER_LAWNS[q].x, t.position.y, TOWER_LAWNS[q].y - TOWER_LAWNS[q].x, t.size.y)})
	var taken: Array = LOTS.values()
	for e: Dictionary in ENTRIES:
		if not taken.has(e["id"]) and bool(e.get("lot", true)):
			lay.lots.append({"id": StringName("lot_%s" % e["id"]), "kind": &"landmark", "rect": world_rect(e), "facing": e["yaw"],
					"floors_min": 0, "floors_max": 0, "landmark": e["id"]})
	if &"landmarks" in lay:
		var list: Array[Dictionary] = []
		for e2: Dictionary in ENTRIES:
			var d: Dictionary = e2.duplicate()
			d["slab"] = false
			var holes: Array[Rect2] = world_holes(e2)
			if not holes.is_empty():
				d["hole"] = holes[0]
				d["holes"] = holes
			list.append(d)
		(lay.get(&"landmarks") as Array).append_array(list)


## Moves the old location ids to the landmarks' spots.
static func apply_locations(lay: DistrictLayout) -> void:
	for loc: Dictionary in lay.locations:
		if ALIASES.has(loc["id"]):
			loc["position"] = spot_position(ALIASES[loc["id"]][0], ALIASES[loc["id"]][1])


## World position of a landmark's spot, from the data alone.
static func spot_position(id: StringName, spot: StringName) -> Vector3:
	var e: Dictionary = get_entry(id)
	var spots: Dictionary = (load(str(e["script"])) as GDScript).call(&"get_spots")
	return entry_transform(e) * (spots[spot] as Vector3)

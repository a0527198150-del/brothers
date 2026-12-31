class_name LandmarksOldMarket
extends RefCounted
## The enterable places of the Old Market for LandmarkManager and the layout builder (same idea as
## LandmarksSouthQuarter): entries (id, script, front centre, yaw). LayoutOldMarket calls [method apply_lots] before it
## fills the blocks, so the rows of houses leave their lots free.

const DIR: String = "res://world/landmarks/market/"
const DISTRICT: int = 1

const ENTRIES: Array[Dictionary] = [
	{"id": &"market_roofs", "script": DIR + "market_roofs.gd", "position": Vector3(928.5, 0.0, 1616.5), "yaw": 0.0, "district": DISTRICT},
	{"id": &"pawn_shop", "script": DIR + "pawn_shop.gd", "position": Vector3(506.0, 0.0, 1944.5), "yaw": 0.0, "district": DISTRICT},
]
## Location ids other systems know -> [landmark, spot] (the camera point over the pawn shop).
const ALIASES: Dictionary = {&"loc_pawn_shop": [&"pawn_shop", &"door"]}


## Entry by id (empty = none).
static func get_entry(id: StringName) -> Dictionary:
	for e: Dictionary in ENTRIES:
		if e["id"] == id:
			return e
	return {}


## Lots and entries of the landmarks (nothing else is generated on their ground).
static func apply_lots(lay: DistrictLayout) -> void:
	for e: Dictionary in ENTRIES:
		lay.lots.append({"id": StringName("lot_%s" % e["id"]), "kind": &"landmark", "rect": LandmarksSouthQuarter.world_rect(e), "facing": e["yaw"],
				"floors_min": 0, "floors_max": 0, "landmark": e["id"]})
		var d: Dictionary = e.duplicate()
		d["slab"] = false
		lay.landmarks.append(d)
	for alias: StringName in ALIASES:
		var e2: Dictionary = get_entry(ALIASES[alias][0] as StringName)
		var spots: Dictionary = (load(str(e2["script"])) as GDScript).call(&"get_spots")
		LayoutKit.location(lay, String(alias), LandmarksSouthQuarter.entry_transform(e2) * (spots[ALIASES[alias][1]] as Vector3), "landmarks")

class_name LandmarksOldMarket
extends RefCounted
## The enterable places of the Old Market for LandmarkManager and the layout builder (same idea as
## LandmarksSouthQuarter): entries (id, script, front centre, yaw). LayoutOldMarket calls [method apply_lots] before it
## fills the blocks, so the rows of houses leave their lots free.

const DIR: String = "res://world/landmarks/market/"
const DISTRICT: int = 1

const ENTRIES: Array[Dictionary] = [
	{"id": &"market_roofs", "script": DIR + "market_roofs.gd", "position": Vector3(928.5, 0.0, 1616.5), "yaw": 0.0, "district": DISTRICT},
]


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

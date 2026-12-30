class_name GarageCatalog
extends Resource
## Every upgrade Buddy sells.

const PATH: String = "res://data/vehicles/garage/garage_upgrades.tres"

@export var upgrades: Array[GarageUpgrade] = []


static func get_default() -> GarageCatalog:
	var cached: GarageCatalog = VehicleCache.get_value(&"garage_catalog") as GarageCatalog
	if cached == null:
		cached = load(PATH) as GarageCatalog
		VehicleCache.set_value(&"garage_catalog", cached)
	return cached


func find(id: StringName) -> GarageUpgrade:
	for u: GarageUpgrade in upgrades:
		if u.id == id:
			return u
	return null


func in_slot(slot: StringName) -> Array[GarageUpgrade]:
	var out: Array[GarageUpgrade] = []
	for u: GarageUpgrade in upgrades:
		if u.slot == slot:
			out.append(u)
	return out

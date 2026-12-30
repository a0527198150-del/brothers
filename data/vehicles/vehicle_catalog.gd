class_name VehicleCatalog
extends RefCounted
## Finds the vehicle types (res://data/vehicles/<id>.tres).

const DIR: String = "res://data/vehicles/"
const OLD_CRUISER: StringName = &"old_cruiser"
## Every type, in the order of the line-up.
const IDS: Array[StringName] = [
	&"old_cruiser", &"new_cruiser", &"prisoner_van", &"motorcycle", &"k9_vehicle", &"jeep", &"pursuit_cruiser",
	&"unmarked_car", &"armored_cruiser", &"command_vehicle", &"hq_car",
	&"sedan", &"old_sedan", &"hatchback", &"pickup", &"small_van", &"luxury_sedan", &"limousine", &"sports_car",
	&"taxi", &"city_bus", &"long_hood_truck", &"box_truck", &"tow_truck", &"refrigerated_truck", &"flour_truck",
	&"garbage_truck", &"money_transport", &"race_car", &"meir_race_car", &"muscle_car", &"baron_limousine",
	&"black_suv", &"tractor", &"ambulance", &"fire_engine", &"forklift", &"civil_motorcycle", &"dirt_bike",
	&"bicycle"]


## The spec of [param type]; an unknown type gives the ordinary sedan (with a warning).
static func get_spec(type: StringName) -> VehicleSpec:
	var key: StringName = StringName("spec_%s" % type)
	var cached: VehicleSpec = VehicleCache.get_value(key) as VehicleSpec
	if cached != null:
		return cached
	var path: String = DIR + String(type) + ".tres"
	if type == &"" or not ResourceLoader.exists(path):
		push_warning("VehicleCatalog: unknown vehicle type '%s'" % type)
		path = DIR + "sedan.tres"
	var spec: VehicleSpec = load(path) as VehicleSpec
	VehicleCache.set_value(key, spec)
	return spec


static func has(type: StringName) -> bool:
	return IDS.has(type)


## Types of one group (police, civil, service, criminal).
static func in_group(group: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in IDS:
		if get_spec(id).group == group:
			out.append(id)
	return out


## The type a shop item delivers (&"new_cruiser" ...; "" when the item is no land vehicle).
static func type_for_item(item_id: StringName) -> StringName:
	if item_id == &"old_cruiser_repair":
		return OLD_CRUISER
	return item_id if IDS.has(item_id) else &""


## A type for ordinary traffic in [param district] at [param hour], weighted by the specs' traffic shares.
static func pick_traffic_type(rng: RandomNumberGenerator, district: int, hour: float) -> StringName:
	var total: float = 0.0
	var weights: PackedFloat32Array = PackedFloat32Array()
	for id: StringName in IDS:
		var w: float = traffic_weight(get_spec(id), district, hour)
		weights.append(w)
		total += w
	var roll: float = rng.randf() * total
	for i: int in IDS.size():
		roll -= weights[i]
		if roll <= 0.0 and weights[i] > 0.0:
			return IDS[i]
	return &"sedan"


## Weight of all types together in [param district] at [param hour].
static func traffic_total(district: int, hour: float) -> float:
	var total: float = 0.0
	for id: StringName in IDS:
		total += traffic_weight(get_spec(id), district, hour)
	return total


static func traffic_weight(spec: VehicleSpec, district: int, hour: float) -> float:
	if spec.traffic_share.is_empty():
		return 0.0
	if hour < spec.traffic_hours.x or hour > spec.traffic_hours.y:
		return 0.0
	return spec.traffic_share[clampi(district, 0, spec.traffic_share.size() - 1)]

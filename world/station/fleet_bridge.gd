class_name FleetBridge
extends RefCounted
## The books of the yard (StationOps.fleet) and the real vehicles in the world (the vehicles area's fleet, group
## "vehicle_fleet") are one thing: a bought or private car stands in the yard, what Buddy fitted and painted is on it,
## a car in the workshop is away, dents go into the books, choosing a car brings it out. Does nothing without that fleet.
## The fleet is asked by names only, so this area also runs without the vehicles area.

const GROUP: StringName = &"vehicle_fleet"
const POLICE_GROUP: StringName = &"police_vehicle"
const WHERE_GARAGE: int = 2
const META_POINTS: StringName = &"station_whole_points"
## Types of the shop whose real vehicle has another id.
const TYPES: Dictionary[StringName, StringName] = {
	&"station_car": &"old_cruiser", &"work_pickup": &"pickup", &"sports_coupe": &"sports_car", &"big_suv": &"black_suv", &"classic_restored": &"muscle_car",
}
## Boats and the helicopter have their own places and areas.
const ON_WHEELS: Array[String] = ["car", "motorcycle", "private"]

var fleet: Node = null
## Vehicle id of the books -> id of the real one.
var ids: Dictionary[int, StringName] = {}

## What was put on every vehicle last time, so nothing is built twice.
var _signatures: Dictionary[StringName, String] = {}
var _in_shop: Dictionary[int, bool] = {}
var _was_repaired: Dictionary[int, bool] = {}


## Finds the fleet of [param tree]. True when there is one.
func connect_to(tree: SceneTree) -> bool:
	if is_instance_valid(fleet):
		return true
	fleet = tree.get_first_node_in_group(GROUP)
	return fleet != null


static func get_real_type(type_id: StringName) -> StringName:
	return TYPES.get(type_id, type_id)


## Brings both sides together. Cheap when nothing changed.
func sync() -> void:
	if not is_instance_valid(fleet):
		return
	var rows: Array = fleet.call(&"get_owned_vehicles")
	var taken: Dictionary[StringName, bool] = {}
	for vehicle: Dictionary in StationOps.fleet.vehicles:
		var id: int = StationData.i(vehicle["id"])
		var type_id: StringName = StringName(str(vehicle["type"]))
		if not ON_WHEELS.has(StationOps.fleet.get_type_kind(type_id)):
			continue
		var row: Dictionary = _find_row(rows, get_real_type(type_id), taken)
		if row.is_empty():
			# The fleet orders police vehicles by itself; what it does not know (private cars) comes when it is ready.
			if StationOps.fleet.is_ready(id):
				ids[id] = fleet.call(&"order", get_real_type(type_id))
				taken[ids[id]] = true
				_record(ids[id]).set(&"ready_h", 0.0)
			continue
		ids[id] = StringName(str(row["id"]))
		taken[ids[id]] = true
		_sync_one(vehicle, row)


func _find_row(rows: Array, real_type: StringName, taken: Dictionary[StringName, bool]) -> Dictionary:
	for row: Variant in rows:
		var entry: Dictionary = row
		if StringName(str(entry["type"])) == real_type and not taken.has(StringName(str(entry["id"]))):
			return entry
	return {}


func _record(real_id: StringName) -> Object:
	return fleet.call(&"find_record", real_id) as Object


func _sync_one(vehicle: Dictionary, row: Dictionary) -> void:
	var id: int = StationData.i(vehicle["id"])
	var job: Dictionary = StationData.dict(vehicle["job"])
	var in_shop: bool = not job.is_empty() and StringName(str(job["kind"])) != StationFleet.JOB_DELIVERY
	var node: Node3D = _record(ids[id]).get(&"node") as Node3D
	if in_shop:
		if not _in_shop.get(id, false):
			_in_shop[id] = bool(fleet.call(&"put_away", ids[id])) or StationData.i(row["where"]) == WHERE_GARAGE
		return
	if node == null:
		return
	if StationData.i(vehicle["damage"]) == 0 and _was_repaired.has(id):
		_was_repaired.erase(id)
		(node.get(&"damage") as Object).call(&"repair")
	elif StationData.i(row["stage"]) > StationData.i(vehicle["damage"]):
		StationOps.fleet.report_damage(id, StationData.i(row["stage"]))
	if _in_shop.get(id, false):
		_in_shop.erase(id)
		fleet.call(&"bring_out", ids[id])
	_dress(vehicle, node)


## A job of the books is done: a repaired car is whole again.
func note_job(vehicle_id: int, kind: StringName) -> void:
	if kind == StationFleet.JOB_REPAIR:
		_was_repaired[vehicle_id] = true


## Upgrades, paint and the number on the roof.
func _dress(vehicle: Dictionary, node: Node3D) -> void:
	var id: int = StationData.i(vehicle["id"])
	var toughness: float = RankPerks.get_factor(&"car_damage")
	var signature: String = "%s|%d|%d|%.2f" % [",".join(StationData.texts(vehicle["upgrades"])), StationData.i(vehicle["side"]), node.get_instance_id(), toughness]
	if _signatures.get(ids[id], "") != signature:
		_signatures[ids[id]] = signature
		var fitted: Array[String] = []
		for upgrade: Variant in StationData.list(vehicle["upgrades"]):
			if VehicleLink.VEHICLE_IDS.has(StringName(str(upgrade))):
				fitted.append(String(VehicleLink.VEHICLE_IDS[StringName(str(upgrade))]))
		(node.get(&"upgrades") as Object).call(&"apply_state", {"installed": fitted, "paint": String(VehicleLink.VEHICLE_IDS[StationOps.fleet.get_paint(id)])})
		node.call(&"refresh_upgrades")
		# Rank 6: his cars take a tenth less from a crash.
		var damage: Object = node.get(&"damage")
		if not node.has_meta(META_POINTS):
			node.set_meta(META_POINTS, float(damage.get(&"max_points")))
		damage.set(&"max_points", float(node.get_meta(META_POINTS)) / toughness)
		if StationData.i(vehicle["side"]) > 0:
			node.call(&"set_fleet_number", StationData.i(vehicle["side"]))
	if StationData.b(vehicle["private"]) and node.is_in_group(POLICE_GROUP):
		node.remove_from_group(POLICE_GROUP)


## The player chose this vehicle at the garage: it stands in the yard. False when the yard is full.
func bring_out(vehicle_id: int) -> bool:
	if not is_instance_valid(fleet) or not ids.has(vehicle_id):
		return false
	var record: Object = _record(ids[vehicle_id])
	if record == null or StationData.i(record.get(&"where")) != WHERE_GARAGE:
		return record != null
	return bool(fleet.call(&"bring_out", ids[vehicle_id]))


## Books id of the vehicle [param node] (0 = none of the station's).
func find_id(node: Node3D) -> int:
	for id: int in ids:
		if _record(ids[id]) != null and _record(ids[id]).get(&"node") == node:
			return id
	return 0

class_name MarkTargets
extends RefCounted
## Finds what a mark (T) stands on: a man, a car, a camera point, and gives nodes their mark ids. Shared by the mark tool,
## the unit commander and the map orders.

const KIND_PERSON: StringName = &"person"
const KIND_VEHICLE: StringName = &"vehicle"
const KIND_BUILDING: StringName = &"building"
const KIND_GROUND: StringName = &"ground"
const ID_PROPERTIES: Array[StringName] = [&"suspect_id", &"person_id", &"car_id"]
const VEHICLE_GROUPS: Array[StringName] = [&"suspect_vehicles", &"markable_vehicles"]


## The node of mark id [param target_id], or null (places have none).
static func find_node(tree: SceneTree, target_id: StringName, traffic: TrafficManager = null) -> Node3D:
	if target_id == &"" or tree == null:
		return null
	for node: Node in tree.get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect != null and suspect.suspect_id == target_id:
			return suspect
	for group: StringName in VEHICLE_GROUPS + [&"markable"] as Array[StringName]:
		for node: Node in tree.get_nodes_in_group(group):
			if node is Node3D and id_of(node) == target_id:
				return node as Node3D
	if traffic != null:
		for car: TrafficManager.Car in traffic.cars:
			if car.id == target_id and is_instance_valid(car.node):
				return car.node
	return null


## Mark id of a node: its own person_id / car_id when it has one (mission stage), else its name.
static func id_of(node: Node) -> StringName:
	for property: StringName in ID_PROPERTIES:
		var value: Variant = node.get(property)
		if value is StringName and (value as StringName) != &"":
			return value as StringName
	return StringName(String(node.name))


## What [param collider] is for a mark: {id, kind, node}; {} for walls and ground.
static func describe(collider: Object, traffic: TrafficManager = null) -> Dictionary:
	var node: Node = collider as Node
	while node != null:
		var suspect: Suspect = node as Suspect
		if suspect != null:
			return {"id": suspect.suspect_id, "kind": KIND_PERSON, "node": suspect}
		if node.is_in_group(&"markable") and node is Node3D:
			return {"id": id_of(node), "kind": KIND_PERSON, "node": node}
		for group: StringName in VEHICLE_GROUPS:
			if node.is_in_group(group) and node is Node3D:
				return {"id": id_of(node), "kind": KIND_VEHICLE, "node": node}
		if traffic != null and node is Node3D:
			for car: TrafficManager.Car in traffic.cars:
				if car.node == node or car.body == node:
					return {"id": car.id, "kind": KIND_VEHICLE, "node": car.node}
		node = node.get_parent()
	return {}


## Camera point nearest to [param at] within [param reach] metres that is [param state] (&"free": can be installed,
## &"broken"); &"" when none.
static func find_camera(at: Vector3, state: StringName, reach: float = 60.0) -> StringName:
	var best: StringName = &""
	var best_distance: float = reach
	for point: CameraPoint in CameraSystem.points:
		var has_state: bool = CameraSystem.broken.has(point.id) if state == &"broken" else \
				(not CameraSystem.installed.has(point.id) and CameraSystem.is_district_open(point.district))
		if not has_state:
			continue
		var p: Vector3 = CameraSystem.get_point_position(point.id)
		var distance: float = Vector2(p.x - at.x, p.z - at.z).length()
		if distance < best_distance:
			best_distance = distance
			best = point.id
	return best

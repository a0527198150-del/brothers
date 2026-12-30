class_name VehicleRadar
extends RefCounted
## One look at the vehicles around: street cars (TrafficManager) and real ones (DrivableVehicle) in the same form,
## for plate checks, traffic stops, marks and the tail meter.


class Contact:
	var node: Node3D = null
	var id: StringName = &""
	var plate: String = ""
	var type: StringName = &""
	## Kind of criminal car (&"" = honest) and the "wanted" flag of the street traffic.
	var kind: StringName = &""
	var wanted: bool = false
	var position: Vector3 = Vector3.ZERO
	var forward: Vector3 = Vector3.BACK
	var speed: float = 0.0
	var vehicle: DrivableVehicle = null
	var car: TrafficManager.Car = null
	var traffic: TrafficManager = null
	## Metres ahead of and to the right of the one who looks (ahead()).
	var ahead: float = 0.0
	var side: float = 0.0


## Every vehicle within [param radius] of [param center] except [param exclude].
static func around(tree: SceneTree, center: Vector3, radius: float, exclude: Array[Node] = []) -> Array[Contact]:
	var out: Array[Contact] = []
	var r2: float = radius * radius
	for node: Node in tree.get_nodes_in_group(TrafficManager.GROUP):
		var traffic: TrafficManager = node as TrafficManager
		for car: TrafficManager.Car in traffic.cars:
			if not is_instance_valid(car.node) or exclude.has(car.node) or car.node.global_position.distance_squared_to(center) > r2:
				continue
			var c: Contact = Contact.new()
			c.node = car.node
			c.id = car.id
			c.plate = car.plate
			c.type = car.type
			c.kind = car.criminal_type
			c.wanted = car.wanted
			c.position = car.node.global_position
			c.forward = traffic.get_car_forward(car)
			c.speed = car.speed
			c.car = car
			c.traffic = traffic
			out.append(c)
	for node: Node in tree.get_nodes_in_group(DrivableVehicle.GROUP):
		var vehicle: DrivableVehicle = node as DrivableVehicle
		if vehicle == null or exclude.has(vehicle) or vehicle.global_position.distance_squared_to(center) > r2:
			continue
		out.append(of_vehicle(vehicle))
	return out


static func of_vehicle(vehicle: DrivableVehicle) -> Contact:
	var c: Contact = Contact.new()
	c.node = vehicle
	c.id = vehicle.get_vehicle_id()
	c.plate = vehicle.plate
	c.type = vehicle.vehicle_type
	c.kind = StringName(str(vehicle.get_meta(&"criminal_type", "")))
	c.wanted = bool(vehicle.get_meta(&"wanted", false))
	c.position = vehicle.global_position
	c.forward = vehicle.global_basis.z
	c.speed = vehicle.get_speed_mps()
	c.vehicle = vehicle
	return c


## The nearest vehicle in front of [param viewer] (its +Z) within [param reach] metres and [param half_angle_deg].
static func ahead(tree: SceneTree, viewer: Node3D, reach: float, half_angle_deg: float, exclude: Array[Node] = []) -> Contact:
	var skip: Array[Node] = exclude.duplicate()
	skip.append(viewer)
	return best_in_cone(around(tree, viewer.global_position, reach, skip), viewer.global_position, viewer.global_basis.z, half_angle_deg)


static func best_in_cone(contacts: Array[Contact], from: Vector3, direction: Vector3, half_angle_deg: float) -> Contact:
	var best: Contact = null
	var best_score: float = INF
	var dir: Vector3 = direction
	dir.y = 0.0
	dir = dir.normalized()
	var right: Vector3 = dir.cross(Vector3.UP)
	for c: Contact in contacts:
		var rel: Vector3 = c.position - from
		rel.y = 0.0
		c.ahead = rel.dot(dir)
		c.side = rel.dot(right)
		if c.ahead <= 0.5:
			continue
		var angle: float = rad_to_deg(atan2(absf(c.side), c.ahead))
		if angle > half_angle_deg:
			continue
		var score: float = c.ahead + absf(c.side) * 3.0
		if score < best_score:
			best_score = score
			best = c
	return best


## The contact with [param id] (street car or real vehicle), or null.
static func find(tree: SceneTree, id: StringName) -> Contact:
	for node: Node in tree.get_nodes_in_group(TrafficManager.GROUP):
		var traffic: TrafficManager = node as TrafficManager
		var car: TrafficManager.Car = traffic.find_car(id)
		if car != null and is_instance_valid(car.node):
			for c: Contact in around(tree, car.node.global_position, 1.0):
				if c.car == car:
					return c
	for node: Node in tree.get_nodes_in_group(DrivableVehicle.GROUP):
		var vehicle: DrivableVehicle = node as DrivableVehicle
		if vehicle != null and vehicle.get_vehicle_id() == id:
			return of_vehicle(vehicle)
	return null

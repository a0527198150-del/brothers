class_name SpecialStage
extends RefCounted
## The mission stage's door to boats and aircraft: the same few calls that StageVehicles makes for cars (build a cast
## vehicle at a place, drive it along a route, tail, stop, flee), for the models of this folder. build() returns a node
## without a parent; the stage adds it. [param report] = func(event: StringName, subject: StringName): "drive_done",
## "car_broke_down" (a boat that was stopped for good) and "boat_escaped", as MissionStage.report().

const HELICOPTERS: Dictionary[StringName, StringName] = {
	&"police_helicopter": Helicopter.KIND_POLICE, &"private_helicopter": Helicopter.KIND_PRIVATE,
}
const PLANES: Array[StringName] = [PlaneBuilder.LIGHT, PlaneBuilder.DARK, PlaneBuilder.DUSTER]
const DEFAULT_KMH: float = 25.0
const ORBIT_M: float = 40.0


## True for a model name that build() knows: BoatCatalog.KINDS, "police_helicopter", "private_helicopter", planes.
static func has_model(model: StringName) -> bool:
	return BoatCatalog.KINDS.has(model) or HELICOPTERS.has(model) or PLANES.has(model)


static func is_special(node: Node) -> bool:
	return node is Boat or node is Helicopter or node is LightPlane


## Makes a cast vehicle. [param at] = its place (places look along -Z, vehicles go along +Z). Params: enterable (the
## officer may take it), crew (armed or not is the cast's business: number of men on the seats), silent (drifts with
## engine and lamps off), passengers (tour boat).
static func build(model: StringName, id: StringName, at: Transform3D, params: Dictionary = {}) -> Node3D:
	var yaw: float = at.basis.get_euler().y + PI
	var out: Node3D = null
	if BoatCatalog.KINDS.has(model):
		var b: Boat = Boat.new()
		b.kind = model
		b.boat_id = id
		out = b
		at.origin.y = CityPlan.WATER_Y
	elif HELICOPTERS.has(model):
		out = Helicopter.create(HELICOPTERS[model])
	elif PLANES.has(model):
		out = LightPlane.create(model, absi(hash(id)) % 997)
	else:
		return null
	out.name = String(id)
	out.set_meta(&"vehicle_id", id)
	out.transform = Transform3D(Basis(Vector3.UP, yaw), at.origin)
	out.ready.connect(_on_ready.bind(out, params), CONNECT_ONE_SHOT)
	return out


static func _on_ready(node: Node3D, params: Dictionary) -> void:
	var link: SpecialVehiclesLink = SpecialVehiclesLink.find(node.get_tree())
	var b: Boat = node as Boat
	if b != null:
		b.place(node.transform)
		BoatDriver.attach(b)
		if link != null:
			link.watch_boat(b)
		for i: int in int(params.get("crew", 0)):
			var seat: int = b.get_free_seat()
			if seat >= 0:
				b.seat_person(seat, BoatPeople.make_fisherman(hash([b.boat_id, i])), true)
		if bool(params.get("silent", false)):
			driver_of(b).drift_silently()
	elif node is Helicopter:
		HelicopterPilot.attach(node as Helicopter)
	if link != null and bool(params.get("enterable", false)) and not (node is LightPlane):
		link.make_enterable(node)


static func driver_of(b: Boat) -> BoatDriver:
	for child: Node in b.get_children():
		if child is BoatDriver:
			return child as BoatDriver
	return BoatDriver.attach(b)


static func _pilot_of(h: Helicopter) -> HelicopterPilot:
	for child: Node in h.get_children():
		if child is HelicopterPilot:
			return child as HelicopterPilot
	return HelicopterPilot.attach(h)


# ------------------------------------------------------------------------------------------------- driving
## Along [param points]; "drive_done" at the end of a route that isn't a loop.
static func drive_route(node: Node3D, points: Array[Vector3], kmh: float, loop: bool, report: Callable) -> void:
	if points.is_empty():
		return
	var id: StringName = SpecialVehiclesLink.get_id(node)
	var b: Boat = node as Boat
	if b != null:
		b.set_silent(false)
		var d: BoatDriver = driver_of(b)
		_once(d.route_finished, report.bind(&"drive_done", id))
		d.patrol(points, kmh if kmh > 0.0 else DEFAULT_KMH, loop)
	elif node is Helicopter:
		var pilot: HelicopterPilot = _pilot_of(node as Helicopter)
		_once(pilot.arrived, report.bind(&"drive_done", id))
		if loop:
			pilot.orbit(points[0], ORBIT_M)
		else:
			pilot.hover_at(points[points.size() - 1])


## One order of a tail or a lead: goes there, called again and again with the next point.
static func drive_towards(node: Node3D, point: Vector3, kmh: float) -> void:
	if node is Boat:
		var d: BoatDriver = driver_of(node as Boat)
		if d.mode != BoatDriver.Mode.GO_TO or d.go_to.distance_to(point) > 1.0:
			d.travel_to(point, kmh)
	elif node is Helicopter:
		_pilot_of(node as Helicopter).hover_at(point)


static func stop(node: Node3D) -> void:
	if node is Boat:
		driver_of(node as Boat).stop_boat()
	elif node is Helicopter:
		_pilot_of(node as Helicopter).hover_at(node.global_position)


## Runs from [param from] (the officer or his boat), first along [param points].
static func flee(node: Node3D, from: Node3D, points: Array[Vector3], report: Callable) -> void:
	var b: Boat = node as Boat
	if b == null:
		return
	var d: BoatDriver = driver_of(b)
	b.set_silent(false)
	_once(d.stopped, func(_reason: StringName) -> void: report.call(&"car_broke_down", b.boat_id))
	_once(d.escaped, report.bind(&"boat_escaped", b.boat_id))
	d.flee(from, points)


## Where a man who gives up on [param node] stands: on deck behind the wheel, or beside the door of an aircraft.
static func get_give_up_point(node: Node3D) -> Vector3:
	var b: Boat = node as Boat
	if b != null:
		return b.to_global(Vector3(0.0, b.spec.deck_y + 0.05, b.spec.helm.z - 1.4))
	if node is Helicopter:
		return (node as Helicopter).get_exit_point()
	if node is LightPlane:
		return (node as LightPlane).get_door_point()
	return node.global_position


static func _once(sig: Signal, call: Callable) -> void:
	for c: Dictionary in sig.get_connections():
		if (c["callable"] as Callable).get_object() == call.get_object() and int(c["flags"]) & CONNECT_ONE_SHOT:
			sig.disconnect(c["callable"])
	sig.connect(call, CONNECT_ONE_SHOT)

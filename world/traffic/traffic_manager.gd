class_name TrafficManager
extends Node3D
## Simple traffic for the test street: cars (no physics) follow lane curves, keep a gap to the car in
## front and stop at the stop line while their light is not green. A lane is a Curve3D; a car that
## reaches the end of its lane wraps to the start (the street ends are far away).

const MAX_SPEED_MPS: float = 11.0
const ACCEL_MPS2: float = 2.4
const BRAKE_MPS2: float = 5.5
const MIN_GAP_M: float = 7.5
const STOP_MARGIN_M: float = 1.0
const YELLOW_COMMIT_M: float = 9.0
## Brake lights go on when the wanted speed drops this much below the current speed, or near a stop.
const BRAKE_LIGHT_DROP_MPS: float = 0.3
const BRAKE_LIGHT_STOP_MPS: float = 0.5


## One lane: a curve, the axis it drives along, where its stop line is (offset on the curve).
class Lane:
	var curve: Curve3D
	var axis: int = 0
	var stop_offset: float = -1.0
	var length: float = 0.0


## One car on a lane.
class Car:
	var node: Node3D
	var lane: Lane
	var offset: float = 0.0
	var speed: float = 0.0
	var max_speed: float = 11.0
	## true for models that face +Z (VehicleBody3D convention, the VEHICLE agent's TrafficCar).
	var model_front_z: bool = false
	var braking: bool = false


var light: TrafficLight = null
var lanes: Array[Lane] = []
var cars: Array[Car] = []


## Adds a straight lane from [param from_pos] to [param to_pos]. stop_at_along: distance from the
## start where the stop line is (or < 0 for none).
func add_lane(from_pos: Vector3, to_pos: Vector3, axis: int, stop_at: float) -> Lane:
	var lane: Lane = Lane.new()
	lane.curve = Curve3D.new()
	lane.curve.add_point(from_pos)
	lane.curve.add_point(to_pos)
	lane.axis = axis
	lane.stop_offset = stop_at
	lane.length = lane.curve.get_baked_length()
	lanes.append(lane)
	return lane


## Adds a car drawn by one mesh (a CarKit mesh, front = -Z).
func add_car(lane: Lane, offset: float, mesh: Mesh, node_name: String, speed_factor: float) -> Car:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	return add_car_node(lane, offset, mi, speed_factor, false)


## Adds a car with its own node, for example an instance of res://vehicles/traffic_car.tscn (front = +Z,
## so [param model_front_z] = true). A node with set_brake_lights(bool) gets its brake lights switched.
func add_car_node(lane: Lane, offset: float, node: Node3D, speed_factor: float, model_front_z: bool) -> Car:
	var car: Car = Car.new()
	car.lane = lane
	car.offset = offset
	car.max_speed = MAX_SPEED_MPS * speed_factor
	car.speed = car.max_speed * 0.5
	car.model_front_z = model_front_z
	add_child(node)
	car.node = node
	cars.append(car)
	_place(car)
	return car


func _physics_process(delta: float) -> void:
	for car: Car in cars:
		var target_speed: float = car.max_speed
		var limit: float = _distance_limit(car)
		# Speed that still lets us stop within [limit] meters.
		var allowed: float = sqrt(maxf(0.0, 2.0 * BRAKE_MPS2 * maxf(limit, 0.0)))
		target_speed = minf(target_speed, allowed)
		var braking: bool = target_speed < car.speed - BRAKE_LIGHT_DROP_MPS or target_speed < BRAKE_LIGHT_STOP_MPS
		if braking != car.braking:
			car.braking = braking
			if car.node.has_method(&"set_brake_lights"):
				car.node.call(&"set_brake_lights", braking)
		if car.speed < target_speed:
			car.speed = minf(target_speed, car.speed + ACCEL_MPS2 * delta)
		else:
			car.speed = maxf(target_speed, car.speed - BRAKE_MPS2 * 1.5 * delta)
		car.offset += car.speed * delta
		if car.offset > car.lane.length:
			car.offset -= car.lane.length
		_place(car)


## Free distance in front of [param car]: to the car ahead and to a red stop line.
func _distance_limit(car: Car) -> float:
	var limit: float = INF
	for other: Car in cars:
		if other == car or other.lane != car.lane:
			continue
		var d: float = other.offset - car.offset
		if d < 0.0:
			d += car.lane.length
		limit = minf(limit, d - MIN_GAP_M)
	if light != null and car.lane.stop_offset >= 0.0:
		var to_stop: float = car.lane.stop_offset - STOP_MARGIN_M - car.offset
		if to_stop > -0.5:
			var state: int = light.get_state(car.lane.axis)
			var must_stop: bool = state == TrafficLight.LightState.RED
			if state == TrafficLight.LightState.YELLOW and to_stop > YELLOW_COMMIT_M * (car.speed / MAX_SPEED_MPS + 0.2):
				must_stop = true
			if must_stop:
				limit = minf(limit, maxf(to_stop, 0.0))
	return limit


func _place(car: Car) -> void:
	var c: Curve3D = car.lane.curve
	var p: Vector3 = c.sample_baked(car.offset)
	var ahead: Vector3 = c.sample_baked(minf(car.offset + 1.0, car.lane.length))
	if ahead.distance_squared_to(p) < 0.0001:
		ahead = p + (c.sample_baked(car.lane.length) - c.sample_baked(0.0)).normalized()
	car.node.position = p
	car.node.look_at(ahead, Vector3.UP, car.model_front_z)

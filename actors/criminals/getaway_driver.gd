class_name GetawayDriver
extends Node
## Drives a suspect's car away (partE: flee by car) without the traffic system: kinematic motion along
## the car's forward axis (+Z on our cars) or through [member route] points, turning away from
## obstacles seen by a ray ahead. A car that is blocked (police car in front, wall) for
## [member blocked_give_up_s] stops with reason &"blocked" – the driver then gets out (partE §5:
## "the driver gets out and chooses to surrender or run"). Works with any Node3D car; physics bodies
## are moved with move_and_collide (rigid ones are frozen kinematic first).

signal stopped(reason: StringName)

## Held so close at a crawl for so long, he gives up (partE §5: boxed in).
const PRESSED_M: float = 5.6
const PRESSED_MPS: float = 6.5
const PRESSED_GIVE_UP_S: float = 12.0

@export var max_speed: float = 13.0
@export var acceleration: float = 4.5
@export var turn_rate: float = 1.6
@export var look_ahead_m: float = 9.0
@export var blocked_speed: float = 1.0
@export var blocked_give_up_s: float = 2.5
## Stop after this many metres (a getaway is then "far away").
@export var max_distance_m: float = 400.0

var car: Node3D = null
var route: Array[Vector3] = []
var speed: float = 0.0
var driven_m: float = 0.0
var active: bool = false
## After a spike strip: metres he still crawls before the car stops for good (0 = tyres are fine).
var flat_tyres_m: float = 0.0
var _blocked_s: float = 0.0
var _pressed_s: float = 0.0
var _heading: Vector3 = Vector3.FORWARD


## Starts driving [param vehicle] (optionally along [param points]).
func start(vehicle: Node3D, points: Array[Vector3] = []) -> void:
	car = vehicle
	route = points.duplicate()
	speed = 0.0
	driven_m = 0.0
	_blocked_s = 0.0
	_pressed_s = 0.0
	_heading = _forward()
	var rigid: RigidBody3D = car as RigidBody3D
	if rigid != null:
		rigid.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		rigid.freeze = true
	active = true


func _physics_process(delta: float) -> void:
	if active:
		step(delta)


## One drive step (tests call it with simulated time).
func step(delta: float) -> void:
	if not active or car == null or not is_instance_valid(car) or not car.is_inside_tree():
		return
	var wanted: Vector3 = _heading
	if not route.is_empty():
		var to_point: Vector3 = route[0] - car.global_position
		to_point.y = 0.0
		if to_point.length() < 4.0:
			route.remove_at(0)
		elif to_point.length() > 0.01:
			wanted = to_point.normalized()
	wanted = _avoid(wanted)
	var angle: float = _heading.signed_angle_to(wanted, Vector3.UP)
	_heading = _heading.rotated(Vector3.UP, clampf(angle, -turn_rate * delta, turn_rate * delta)).normalized()
	speed = minf(speed + acceleration * delta, max_speed)
	var motion: Vector3 = _heading * speed * delta
	var moved: float = motion.length()
	var body: PhysicsBody3D = car as PhysicsBody3D
	if body != null:
		var hit: KinematicCollision3D = body.move_and_collide(motion)
		if hit != null:
			moved = (motion - hit.get_remainder()).length()
			speed *= 0.35
	else:
		car.global_position += motion
	car.look_at(car.global_position - _heading, Vector3.UP)
	driven_m += moved
	if flat_tyres_m > 0.0:
		flat_tyres_m -= moved
		if flat_tyres_m <= 0.0:
			_stop(&"blocked")
			return
	if moved / maxf(delta, 0.0001) < blocked_speed:
		_blocked_s += delta
		if _blocked_s >= blocked_give_up_s:
			_stop(&"blocked")
			return
	else:
		_blocked_s = 0.0
	if active and _is_pressed(moved / maxf(delta, 0.0001)):
		_pressed_s += delta
		if _pressed_s >= PRESSED_GIVE_UP_S:
			_stop(&"blocked")
			return
	else:
		_pressed_s = maxf(0.0, _pressed_s - delta * 0.5)
	if driven_m >= max_distance_m:
		_stop(&"far")


## He only crawls, with a police car at his bumper or door.
func _is_pressed(speed_now: float) -> bool:
	if speed_now > PRESSED_MPS or not car.is_inside_tree():
		return false
	for node: Node in car.get_tree().get_nodes_in_group(&"police_vehicle"):
		if node is Node3D and (node as Node3D).global_position.distance_to(car.global_position) < PRESSED_M:
			return true
	return false


func _forward() -> Vector3:
	var forward: Vector3 = car.global_transform.basis.z
	forward.y = 0.0
	return forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD


func _avoid(wanted: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = car.get_world_3d().direct_space_state
	var from: Vector3 = car.global_position + Vector3.UP * 0.8
	var exclude: Array[RID] = []
	var body: CollisionObject3D = car as CollisionObject3D
	if body != null:
		exclude.append(body.get_rid())
	var mask: int = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + wanted * look_ahead_m, mask)
	query.exclude = exclude
	if space.intersect_ray(query).is_empty():
		return wanted
	for angle_deg: float in [35.0, -35.0, 70.0, -70.0]:
		var direction: Vector3 = wanted.rotated(Vector3.UP, deg_to_rad(angle_deg))
		var side: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + direction * look_ahead_m, mask)
		side.exclude = exclude
		if space.intersect_ray(side).is_empty():
			return direction
	return wanted


## The car is stopped from outside (rammed at the rear corner, boxed in): the driver gives up driving.
func force_stop() -> void:
	if active:
		_stop(&"blocked")


func _stop(reason: StringName) -> void:
	active = false
	speed = 0.0
	stopped.emit(reason)

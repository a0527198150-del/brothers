class_name TailTracker
extends Node
## Following somebody without being noticed (partE §5.8; missions 2.1, 2.3, 4.x): a meter of suspicion and a meter
## of distance. The target's suspicion grows when the tail is closer than 30 m behind him, copies every turn, drives
## with its lights on at night on an empty road, or bumps into things; it falls with a car in between, in the
## good band (50-150 m) and after a change of lane or road. Full the first time: he grows careful and tests the tail
## (warned); full again: the tail is blown. Farther than 200 m a 20 s clock runs, then he is lost.
##   tracker.start(target, func() -> Node3D: return world.get_player_vehicle())

signal suspicion_changed(value: float)
## First time full: the target changes his way (the mission or the driver reacts).
signal warned
signal blown
signal lost
## Too far: seconds left before he is lost (-1 = close enough again).
signal losing(seconds_left: float)

const UPDATE_S: float = 0.1
const NEAR_M: float = 30.0
const GOOD_FROM_M: float = 50.0
const GOOD_TO_M: float = 150.0
const FAR_M: float = 200.0
const LOSE_S: float = 20.0
const RISE_NEAR: float = 0.11
const RISE_TURN: float = 0.13
const RISE_LIGHTS: float = 0.022
const RISE_STOP: float = 0.05
const FALL_GOOD: float = 0.035
const FALL_CAR_BETWEEN: float = 0.05
const TURN_DEG: float = 50.0
const TURN_COPY_M: float = 75.0
const AFTER_WARNING: float = 0.45
const BETWEEN_WIDTH_M: float = 3.5

var target: Node3D = null
## func() -> Node3D: who follows (the player's car, or the player).
var tail_getter: Callable = Callable()
var suspicion: float = 0.0
var distance: float = 0.0
var warnings: int = 0
var active: bool = false
var far_s: float = 0.0
## Difficulty of this tail (missions): multiplies everything that makes him suspicious.
var alertness: float = 1.0
var lose_distance_m: float = FAR_M
var lose_after_s: float = LOSE_S
var _timer: float = 0.0
var _heading: Vector3 = Vector3.ZERO
var _turns_copied: int = 0
var _turn_at: Vector3 = Vector3.INF


func start(who: Node3D, follower: Callable) -> void:
	target = who
	tail_getter = follower
	suspicion = 0.0
	warnings = 0
	far_s = 0.0
	_heading = Vector3.ZERO
	_turn_at = Vector3.INF
	active = true


func stop() -> void:
	active = false


func _physics_process(delta: float) -> void:
	if not active:
		return
	_timer += delta
	if _timer >= UPDATE_S:
		step(_timer)
		_timer = 0.0


## One update (tests call it with their own time).
func step(delta: float) -> void:
	if not is_instance_valid(target):
		stop()
		return
	var tail: Node3D = tail_getter.call() as Node3D if tail_getter.is_valid() else null
	if tail == null or not is_instance_valid(tail):
		return
	var to_tail: Vector3 = tail.global_position - target.global_position
	to_tail.y = 0.0
	distance = to_tail.length()
	_check_distance(delta)
	if not active:
		return
	var change: float = rate(tail, to_tail) * delta
	change += _copied_turn(tail)
	add(change)


## What the target feels per second.
func rate(tail: Node3D, to_tail: Vector3) -> float:
	var speed: float = FollowBehaviour.target_speed(target)
	var car: DrivableVehicle = tail as DrivableVehicle
	var factor: float = alertness * (car.get_tail_factor() if car != null else 0.6)
	var heading: Vector3 = target.global_basis.z
	var behind: bool = to_tail.normalized().dot(heading) < 0.3
	var between: bool = has_car_between(tail)
	var up: float = 0.0
	if distance < NEAR_M and behind:
		up += RISE_NEAR * (1.35 - distance / NEAR_M)
	if car != null and car.is_siren_on():
		up += 1.0
	if TimeWeather.night_factor > 0.5 and car != null and car.are_headlights_on() and distance < GOOD_TO_M and not between:
		up += RISE_LIGHTS
	if speed < 0.5 and distance < GOOD_FROM_M and car != null and absf(car.get_speed_mps()) < 0.5 and behind:
		up += RISE_STOP
	if up > 0.0 and not (between and distance > 15.0):
		return up * factor
	var down: float = 0.0
	if between:
		down += FALL_CAR_BETWEEN
	if distance >= GOOD_FROM_M and distance <= GOOD_TO_M:
		down += FALL_GOOD
	return -down


## Another car drives between the two.
func has_car_between(tail: Node3D) -> bool:
	var a: Vector3 = target.global_position
	var b: Vector3 = tail.global_position
	var line: Vector3 = b - a
	line.y = 0.0
	var length: float = line.length()
	if length < 12.0:
		return false
	var dir: Vector3 = line / length
	var points: Array[Vector3] = []
	for node: Node in get_tree().get_nodes_in_group(TrafficManager.GROUP):
		for c: TrafficManager.Car in (node as TrafficManager).cars:
			if is_instance_valid(c.node):
				points.append(c.node.global_position)
	for node: Node in get_tree().get_nodes_in_group(DrivableVehicle.GROUP):
		if node != tail and node != target:
			points.append((node as Node3D).global_position)
	for p: Vector3 in points:
		var rel: Vector3 = p - a
		rel.y = 0.0
		var along: float = rel.dot(dir)
		if along > 5.0 and along < length - 5.0 and (rel - dir * along).length() < BETWEEN_WIDTH_M:
			return true
	return false


## The target turned a corner; a tail that takes the same corner close behind him is noticed.
func _copied_turn(tail: Node3D) -> float:
	var now: Vector3 = target.global_basis.z
	now.y = 0.0
	now = now.normalized()
	if _heading == Vector3.ZERO:
		_heading = now
		return 0.0
	if rad_to_deg(_heading.angle_to(now)) > TURN_DEG:
		_heading = now
		_turn_at = target.global_position
	if _turn_at != Vector3.INF and tail.global_position.distance_to(_turn_at) < 14.0:
		var car: DrivableVehicle = tail as DrivableVehicle
		_turn_at = Vector3.INF
		if distance < TURN_COPY_M and not has_car_between(tail):
			_turns_copied += 1
			return RISE_TURN * alertness * (car.get_tail_factor() if car != null else 0.6)
	return 0.0


## Adds suspicion from outside (a horn, a scratch, he talked to somebody who saw the police).
func add(amount: float) -> void:
	var before: float = suspicion
	suspicion = clampf(suspicion + amount, 0.0, 1.0)
	if absf(suspicion - before) > 0.0005:
		suspicion_changed.emit(suspicion)
	if suspicion >= 1.0:
		warnings += 1
		if warnings == 1:
			suspicion = AFTER_WARNING
			warned.emit()
		else:
			active = false
			blown.emit()


func _check_distance(delta: float) -> void:
	if distance > lose_distance_m:
		far_s += delta
		losing.emit(maxf(lose_after_s - far_s, 0.0))
		if far_s >= lose_after_s:
			active = false
			lost.emit()
	elif far_s > 0.0:
		far_s = 0.0
		losing.emit(-1.0)


## &"near" (too close), &"good", &"far" (losing him), &"ok" otherwise: colours of the meter.
func get_zone() -> StringName:
	if distance < NEAR_M:
		return &"near"
	if distance > lose_distance_m:
		return &"far"
	if distance >= GOOD_FROM_M and distance <= GOOD_TO_M:
		return &"good"
	return &"ok"

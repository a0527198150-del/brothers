class_name HelicopterPilot
extends Node
## AI pilot: hovers, follows, circles, lands, comes and goes, and blocks another helicopter from lifting off
## (mission 4.10). It flies with the same controls as the player. Child of the helicopter: HelicopterPilot.attach(h).

signal arrived
signal landed_on_pad
signal target_lost
## The blocked pilot gives up and shuts his engine down (the private helicopter's pilot).
signal gave_up

enum Mode { IDLE, HOVER, FOLLOW, ORBIT, BLOCK, LAND, LEAVE, TRY_TAKEOFF }

const NEAR_M: float = 3.5
const SLOW_M: float = 55.0

var heli: Helicopter = null
var mode: Mode = Mode.IDLE
var goal: Vector3 = Vector3.ZERO
var target: Node3D = null
var offset: Vector3 = Vector3(0.0, 28.0, 0.0)
var radius: float = 40.0
var height: float = 30.0
## Height above the ground on long ways (over the roofs).
var cruise_m: float = AircraftNumbers.HELI_CRUISE_M
## Keep the searchlight on the target at night.
var use_light: bool = true
## Shuts down after this long under a blocking helicopter.
var give_up_after_s: float = 4.0
var _arrived: bool = false
var _yaw_goal: float = NAN
var _blocked_s: float = 0.0
var _angle: float = 0.0
var _lead: Vector3 = Vector3.ZERO
var _target_last: Vector3 = Vector3.INF
var _target_speed: Vector3 = Vector3.ZERO


static func attach(to: Helicopter) -> HelicopterPilot:
	for child: Node in to.get_children():
		if child is HelicopterPilot:
			return child as HelicopterPilot
	var p: HelicopterPilot = HelicopterPilot.new()
	p.name = "Pilot"
	p.heli = to
	to.add_child(p)
	return p


func _set_mode(new_mode: Mode) -> void:
	mode = new_mode
	_arrived = false
	_blocked_s = 0.0
	if new_mode != Mode.IDLE and new_mode != Mode.LAND:
		heli.start_engine()


## Flies to [param at] and stays there; [param face_yaw] = heading to keep.
func hover_at(at: Vector3, face_yaw: float = NAN) -> void:
	goal = at
	_yaw_goal = face_yaw
	_set_mode(Mode.HOVER)


## Stays over [param node] at [param new_offset] from it (its light on it at night).
func follow(node: Node3D, new_offset: Vector3 = Vector3(0.0, 28.0, 0.0)) -> void:
	target = node
	offset = new_offset
	_light_on(node)
	_set_mode(Mode.FOLLOW)


## Circles round a point or a node.
func orbit(around: Variant, new_radius: float = 40.0, new_height: float = 30.0) -> void:
	target = around as Node3D if around is Node3D else null
	goal = around if around is Vector3 else (target.global_position if target != null else goal)
	radius = new_radius
	height = new_height
	_light_on(target)
	_set_mode(Mode.ORBIT)


## Hangs in front of and a little above [param other], nose to nose: it can't lift off.
func block(other: Helicopter) -> void:
	target = other
	_light_on(other)
	_set_mode(Mode.BLOCK)


## Lands at [param pad] (a point on flat ground or a roof) and stops the engine.
func land_at(pad: Vector3, face_yaw: float = NAN) -> void:
	goal = pad
	_yaw_goal = face_yaw
	_set_mode(Mode.LAND)


## Flies away high and far; free the helicopter on [signal arrived].
func leave(toward: Vector3) -> void:
	goal = Vector3(toward.x, maxf(toward.y, 90.0), toward.z)
	_set_mode(Mode.LEAVE)


## The private helicopter: warms the engine up for [param seconds], then wants to go. When somebody blocks it, its pilot
## gives up after a moment and stops the engine.
func start_and_take_off(seconds: float = AircraftNumbers.FOX_START_S) -> void:
	heli.start_engine(seconds)
	_set_mode(Mode.TRY_TAKEOFF)


func idle() -> void:
	_set_mode(Mode.IDLE)
	heli.set_flight_input(0.0, 0.0, 0.0, 0.0)


func is_blocking(other: Helicopter) -> bool:
	return mode == Mode.BLOCK and other.get_blocker() == heli


func _light_on(node: Node3D) -> void:
	if heli.searchlight != null:
		heli.searchlight.lock(node if use_light else null)
		heli.searchlight.set_on(use_light and node != null and SpecialWeather.night_factor() > 0.3)


func _physics_process(delta: float) -> void:
	if heli == null or heli.is_controlled():
		return
	if (mode == Mode.FOLLOW or mode == Mode.BLOCK) and not is_instance_valid(target):
		target = null
		target_lost.emit()
		hover_at(heli.global_position)
	_measure_target(delta)
	match mode:
		Mode.IDLE:
			return
		Mode.HOVER:
			_go(goal, _yaw_goal, false)
		Mode.FOLLOW:
			_go(target.global_position + offset, _face(target.global_position), true)
		Mode.ORBIT:
			var center: Vector3 = target.global_position if is_instance_valid(target) else goal
			var rel: Vector3 = heli.global_position - center
			_angle = atan2(rel.x, rel.z) + 0.38
			_go(center + Vector3(sin(_angle) * radius, height, cos(_angle) * radius), _face(center), true)
		Mode.BLOCK:
			var other: Helicopter = target as Helicopter
			var ahead: Vector3 = other.global_basis.z
			_go(other.global_position + ahead * 10.5 + Vector3.UP * 5.0, _face(other.global_position), false)
		Mode.LAND:
			_land()
		Mode.LEAVE:
			_go(goal, NAN, true)
		Mode.TRY_TAKEOFF:
			_try_takeoff(delta)


## Speed of whom he follows, measured from his way (works for anything that moves).
func _measure_target(delta: float) -> void:
	_lead = Vector3.ZERO
	if mode != Mode.FOLLOW or not is_instance_valid(target) or delta <= 0.0:
		_target_last = Vector3.INF
		return
	var now: Vector3 = target.global_position
	if _target_last.is_finite() and now.distance_to(_target_last) < 5.0:
		_target_speed = _target_speed.lerp((now - _target_last) / delta, 1.0 - exp(-3.0 * delta))
	_target_last = now
	_lead = Vector3(_target_speed.x, 0.0, _target_speed.z)


func _face(at: Vector3) -> float:
	return atan2(at.x - heli.global_position.x, at.z - heli.global_position.z)


## Steers to [param at]; far away it first rises to cruising height, close by it comes down.
func _go(at: Vector3, face_yaw: float, moving: bool) -> void:
	var to: Vector3 = at - heli.global_position
	var flat: Vector3 = Vector3(to.x, 0.0, to.z)
	var d: float = flat.length()
	var high: float = maxf(at.y, heli.global_position.y - heli.ground_clearance + cruise_m)
	var y_goal: float = lerpf(at.y, high, smoothstep(SLOW_M * 0.4, SLOW_M * 2.2, d))
	var up: float = clampf((y_goal - heli.global_position.y) * 0.35, -1.0, 1.0)
	if heli.on_ground:
		# Lift off first.
		heli.set_flight_input(0.0, 0.0, 0.0, 1.0)
		return
	var travel_yaw: float = atan2(flat.x, flat.z) if d > SLOW_M * 0.6 else face_yaw
	var turn: float = 0.0
	if not is_nan(travel_yaw):
		turn = clampf(wrapf(travel_yaw - heli.get_heading(), -PI, PI) * 1.8, -1.0, 1.0)
	# Wanted speed falls to nothing at the goal; at low height it can't race, so it rises first.
	var speed: float = minf(AircraftNumbers.HELI_FORWARD_MPS * 0.9, sqrt(2.0 * AircraftNumbers.HELI_BRAKE * 0.55 * maxf(0.0, d - (0.0 if moving else 0.2))))
	if d < 6.0:
		speed = minf(speed, d * 0.9)
	if d > SLOW_M and heli.global_position.y < y_goal - 14.0 and heli.ground_clearance < cruise_m * 0.5:
		speed *= 0.25
	var want: Vector3 = flat.normalized() * speed if d > 0.05 else Vector3.ZERO
	want += _lead
	# The wind pushes: aim against it.
	want -= (heli.velocity - heli._air) * Vector3(1.0, 0.0, 1.0)
	var local: Vector3 = Basis(Vector3.UP, heli.get_heading()).inverse() * want
	heli.set_flight_input(local.z / (AircraftNumbers.HELI_FORWARD_MPS if local.z > 0.0 else AircraftNumbers.HELI_BACK_MPS), local.x / AircraftNumbers.HELI_SIDE_MPS, turn, up)
	if not _arrived and d < NEAR_M and absf(to.y) < NEAR_M:
		_arrived = true
		arrived.emit()


func _land() -> void:
	if heli.on_ground and Vector2(goal.x - heli.global_position.x, goal.z - heli.global_position.z).length() < 4.0:
		heli.set_flight_input(0.0, 0.0, 0.0, 0.0)
		heli.stop_engine()
		mode = Mode.IDLE
		landed_on_pad.emit()
		return
	heli.start_engine()
	var flat: float = Vector2(goal.x - heli.global_position.x, goal.z - heli.global_position.z).length()
	_go(goal + Vector3.UP * (9.0 if flat > 1.2 else -2.0), _yaw_goal, false)


func _try_takeoff(delta: float) -> void:
	if not heli.is_ready_to_fly():
		heli.set_flight_input(0.0, 0.0, 0.0, 0.0)
		return
	if heli.on_ground and heli.get_block_reason() != &"":
		_blocked_s += delta
		heli.set_flight_input(0.0, 0.0, 0.0, 1.0)
		if _blocked_s >= give_up_after_s:
			mode = Mode.IDLE
			heli.set_flight_input(0.0, 0.0, 0.0, 0.0)
			heli.stop_engine()
			gave_up.emit()
		return
	leave(heli.global_position + heli.global_basis.z * 900.0)

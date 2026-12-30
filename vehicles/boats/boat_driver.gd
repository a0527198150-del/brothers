class_name BoatDriver
extends Node
## Drives a Boat by itself: patrol a route, follow or escort, flee, chase, block another boat's way, hold beside a
## boat (so the officer can jump over), convoy, drift silently, stand by, or go somewhere and stop. Keeps clear of
## other boats, banks and shallows. Put it under the boat, or use [method attach].

signal arrived
signal route_finished
## A fleeing boat got away (beyond [member escape_distance_m] of everyone for [member escape_after_s]).
signal escaped
## The boat gave up: engine dead, aground, or boxed in.
signal stopped(reason: StringName)
signal alongside(target: Boat)

enum Mode { IDLE, GO_TO, PATROL, FOLLOW, FLEE, CHASE, BLOCK, HOLD_ALONGSIDE, SILENT_DRIFT, STOP }

const LOOK_AHEAD_S: float = 2.2
const AVOID_M: float = 11.0
const ARRIVE_M: float = 9.0
const BANK_PROBE_M: float = 26.0
const BOXED_SPEED_KMH: float = 6.0
const BOXED_AFTER_S: float = 5.0
const ALONGSIDE_GAP_M: float = 0.7

@export var mode: Mode = Mode.IDLE
## Throttle share of the top speed the driver uses (0..1).
@export var skill: float = 1.0
@export var escape_distance_m: float = 320.0
@export var escape_after_s: float = 12.0
@export var follow_distance_m: float = 16.0

var boat: Boat = null
var target: Node3D = null
var route: Array[Vector3] = []
var loop: bool = true
var go_to: Vector3 = Vector3.ZERO
var cruise_kmh: float = 0.0
## HOLD_ALONGSIDE: +1 = to port of the target (+X), -1 = to starboard.
var side: float = 1.0
var steer: float = 0.0
var throttle: float = 0.0
var brake: float = 0.0
var _index: int = 0
var _away_s: float = 0.0
var _boxed_s: float = 0.0
var _done: bool = false
var _alongside: bool = false
var _weave_t: float = 0.0


static func attach(to: Boat, new_mode: Mode = Mode.IDLE) -> BoatDriver:
	var d: BoatDriver = BoatDriver.new()
	d.name = "Driver"
	d.boat = to
	d.mode = new_mode
	to.add_child(d)
	return d


func _ready() -> void:
	if boat == null:
		boat = get_parent() as Boat
	process_physics_priority = -5
	_weave_t = float(get_instance_id() % 100)


# ------------------------------------------------------------------------------------------------- orders
func idle() -> void:
	mode = Mode.IDLE


func stop_boat() -> void:
	mode = Mode.STOP


## Goes to [param at] with [param kmh] (0 = full) and stops there.
func travel_to(at: Vector3, kmh: float = 0.0) -> void:
	go_to = at
	cruise_kmh = kmh
	_done = false
	mode = Mode.GO_TO


## Sails through [param points] (again and again when [param again]).
func patrol(points: Array[Vector3], kmh: float, again: bool = true) -> void:
	route = points.duplicate()
	cruise_kmh = kmh
	loop = again
	_index = 0
	_done = false
	mode = Mode.PATROL


## Keeps [param distance] behind [param leader] (convoys: each boat follows the one before it).
func follow(leader: Node3D, distance: float = 16.0) -> void:
	target = leader
	follow_distance_m = distance
	mode = Mode.FOLLOW


## Runs from [param from], along [param along] first (the river, the open sea) and then away.
func flee(from: Node3D, along: Array[Vector3] = [], again: bool = false) -> void:
	target = from
	route = along.duplicate()
	loop = again
	_index = 0
	_away_s = 0.0
	_boxed_s = 0.0
	_done = false
	mode = Mode.FLEE


func chase(prey: Node3D) -> void:
	target = prey
	mode = Mode.CHASE


## Gets in front of [param prey] and lies across its way.
func block(prey: Node3D) -> void:
	target = prey
	mode = Mode.BLOCK


## Comes beside [param other] and stays there, hull to hull (the helmsman holds the wheel while you jump).
func hold_alongside(other: Boat, on_side: float = 1.0) -> void:
	target = other
	side = signf(on_side) if on_side != 0.0 else 1.0
	_alongside = false
	mode = Mode.HOLD_ALONGSIDE


## Engine off, lights off: only the wave line and the lapping water give it away.
func drift_silently() -> void:
	mode = Mode.SILENT_DRIFT
	boat.set_silent(true)


func wake_up() -> void:
	boat.set_silent(false)


# -------------------------------------------------------------------------------------------------- driving
func _physics_process(delta: float) -> void:
	if boat == null or not is_instance_valid(boat) or (boat.controlled and not boat.autopilot):
		return
	_weave_t += delta
	steer = 0.0
	throttle = 0.0
	brake = 0.0
	match mode:
		Mode.GO_TO:
			_drive_go_to()
		Mode.PATROL:
			_drive_patrol()
		Mode.FOLLOW:
			_drive_follow()
		Mode.FLEE:
			_drive_flee(delta)
		Mode.CHASE:
			_drive_chase()
		Mode.BLOCK:
			_drive_block()
		Mode.HOLD_ALONGSIDE:
			_drive_alongside()
		Mode.STOP:
			_slow_to(0.0)
		_:
			pass
	boat.set_drive_input(throttle, brake, steer)


func get_speed() -> float:
	return boat.get_speed_kmh()


func _drive_go_to() -> void:
	var d: float = _flat_distance(go_to)
	if d < ARRIVE_M:
		_slow_to(0.0)
		if not _done and absf(get_speed()) < 6.0:
			_done = true
			arrived.emit()
		return
	# Boats stop slowly: ease off early.
	var limit: float = cruise_kmh if cruise_kmh > 0.0 else boat.spec.max_speed_kmh
	limit = minf(limit, 7.0 + d * 0.9)
	_steer_to(go_to)
	_slow_to(limit)


func _drive_patrol() -> void:
	if route.is_empty():
		return
	if _flat_distance(route[_index]) < maxf(ARRIVE_M, boat.spec.length_m):
		if _index + 1 < route.size():
			_index += 1
		elif loop:
			_index = 0
		else:
			if not _done:
				_done = true
				route_finished.emit()
			_slow_to(0.0)
			return
	_steer_to(route[_index])
	_slow_to(cruise_kmh if cruise_kmh > 0.0 else boat.spec.max_speed_kmh * 0.6)


func _drive_follow() -> void:
	if not is_instance_valid(target):
		return
	var back: Vector3 = target.global_position - _forward_of(target) * follow_distance_m
	var gap: float = _flat_distance(target.global_position)
	_steer_to(back if gap > follow_distance_m * 0.7 else target.global_position)
	var lead: float = _speed_of(target)
	_slow_to(clampf(lead + (gap - follow_distance_m) * 1.6, 0.0, boat.spec.max_speed_kmh * skill))


func _drive_flee(delta: float) -> void:
	if boat.engine_dead or boat.aground:
		_slow_to(0.0)
		if not _done:
			_done = true
			stopped.emit(&"aground" if boat.aground else &"engine")
		return
	var goal: Vector3 = boat.global_position
	if _index < route.size():
		goal = route[_index]
		if _flat_distance(goal) < 22.0 or _passed(goal):
			_index += 1
			if _index >= route.size() and loop:
				_index = 0
			if _index >= route.size():
				route_finished.emit()
	if _index >= route.size():
		var away: Vector3 = boat.global_position - (target.global_position if is_instance_valid(target) else boat.global_position - boat.global_basis.z)
		away.y = 0.0
		goal = boat.global_position + away.normalized().slerp(boat.global_basis.z, 0.4) * 80.0
	# A little weaving when the police are close behind.
	var close: float = _flat_distance(target.global_position) if is_instance_valid(target) else INF
	if close < 30.0:
		goal += boat.global_basis.x * sin(_weave_t * 1.3) * 9.0
	_steer_to(goal)
	_slow_to(boat.spec.max_speed_kmh * skill)
	_away_s = _away_s + delta if close > escape_distance_m else 0.0
	if _away_s > escape_after_s and not _done:
		_done = true
		escaped.emit()
	# Boxed in: hardly moving with somebody right beside.
	_boxed_s = _boxed_s + delta if get_speed() < BOXED_SPEED_KMH and close < 14.0 else maxf(0.0, _boxed_s - delta)
	if _boxed_s > BOXED_AFTER_S and not _done:
		_done = true
		mode = Mode.STOP
		stopped.emit(&"boxed")


func _drive_chase() -> void:
	if not is_instance_valid(target):
		return
	var lead: float = clampf(_flat_distance(target.global_position) / 20.0, 0.0, 3.0)
	_steer_to(target.global_position + _velocity_of(target) * lead)
	var gap: float = _flat_distance(target.global_position)
	_slow_to(minf(boat.spec.max_speed_kmh * skill, _speed_of(target) + maxf(0.0, gap - 7.0) * 2.2))


func _drive_block() -> void:
	if not is_instance_valid(target):
		return
	var ahead: Vector3 = target.global_position + _velocity_of(target) * 3.0 + _forward_of(target) * 16.0
	if _flat_distance(ahead) < 10.0:
		# Lie across.
		var across: Vector3 = _forward_of(target).cross(Vector3.UP)
		_steer_to(boat.global_position + across * 30.0)
		_slow_to(_speed_of(target) * 0.5)
	else:
		_steer_to(ahead)
		_slow_to(boat.spec.max_speed_kmh * skill)


func _drive_alongside() -> void:
	var other: Boat = target as Boat
	if other == null or not is_instance_valid(other):
		return
	var x: float = (other.spec.beam_m + boat.spec.beam_m) * 0.5 + ALONGSIDE_GAP_M
	var spot: Vector3 = other.to_global(Vector3(side * x, 0.0, -other.spec.length_m * 0.22))
	var local: Vector3 = other.to_local(boat.global_position)
	var along_gap: float = -other.spec.length_m * 0.22 - local.z
	var side_gap: float = side * x - local.x
	var near: bool = absf(along_gap) < 14.0 and absf(side_gap) < 12.0
	if near:
		# Parallel run: small angle toward the other hull, speed matched, plus a soft sideways hold (fenders).
		var fwd: Vector3 = _forward_of(other)
		var aim: Vector3 = boat.global_position + fwd * 24.0 + other.global_basis.x * clampf(side_gap * 1.3, -7.0, 7.0)
		_steer_to(aim, false)
		_slow_to(clampf(_speed_of(other) + along_gap * 1.8, -4.0, boat.spec.max_speed_kmh))
		if not boat.simple and absf(side_gap) < 4.0:
			var push: Vector3 = other.global_basis.x * clampf(side_gap * 1.4, -2.0, 2.0) \
					+ fwd * clampf(along_gap * 0.5, -1.2, 1.2)
			var relative: Vector3 = boat.get_velocity_now() - other.get_velocity_now()
			push -= other.global_basis.x * relative.dot(other.global_basis.x) * 1.4
			boat.apply_central_force(push * boat.mass)
	else:
		_steer_to(spot + _velocity_of(other) * 1.2)
		_slow_to(minf(boat.spec.max_speed_kmh, _speed_of(other) + maxf(4.0, _flat_distance(spot) * 1.2)))
	var ok: bool = absf(along_gap) < 3.0 and absf(side_gap) < 1.6
	if ok and not _alongside:
		alongside.emit(other)
	_alongside = ok


func is_alongside() -> bool:
	return _alongside


# --------------------------------------------------------------------------------------------------- helpers
func _steer_to(goal: Vector3, avoid: bool = true) -> void:
	var to: Vector3 = goal - boat.global_position
	to.y = 0.0
	if to.length() < 0.5:
		return
	var dir: Vector3 = to.normalized()
	if avoid:
		dir = _avoid(dir)
	var fwd: Vector3 = Vector3(boat.global_basis.z.x, 0.0, boat.global_basis.z.z).normalized()
	var angle: float = fwd.signed_angle_to(dir, Vector3.UP)
	steer = clampf(angle * 2.2 - _yaw_rate() * 0.5, -1.0, 1.0)


func _yaw_rate() -> float:
	return boat.angular_velocity.y if not boat.simple else boat._simple_yaw_rate


## Bends the way round other boats, away from banks and shallows.
func _avoid(dir: Vector3) -> Vector3:
	var me: Vector3 = boat.global_position
	var v: Vector3 = boat.get_velocity_now()
	var reach: float = AVOID_M + v.length() * LOOK_AHEAD_S
	var out: Vector3 = dir
	for node: Node in get_tree().get_nodes_in_group(Boat.GROUP):
		var other: Boat = node as Boat
		if other == null or other == boat or (other == target and mode in [Mode.CHASE, Mode.HOLD_ALONGSIDE]):
			continue
		var to: Vector3 = other.global_position - me
		to.y = 0.0
		var ahead: float = to.dot(dir)
		if ahead < 0.0 or to.length() > reach:
			continue
		var lateral: Vector3 = to - dir * ahead
		var need: float = (boat.spec.beam_m + other.spec.beam_m) * 0.5 + 3.5 + other.spec.length_m * 0.25
		if lateral.length() < need:
			var away: Vector3 = -lateral.normalized() if lateral.length() > 0.3 else dir.cross(Vector3.UP)
			out += away * (1.0 - lateral.length() / need) * 1.3
	# Banks: probe left, right and ahead for land or shallow water.
	for a: float in [0.0, 0.5, -0.5]:
		var probe: Vector3 = me + dir.rotated(Vector3.UP, a) * (BANK_PROBE_M + v.length() * 0.7)
		if WaterProbe.get_depth(probe.x, probe.z) < boat.spec.draft_m + 0.5:
			var turn: float = -signf(a) if a != 0.0 else _open_side(me, dir)
			out += dir.rotated(Vector3.UP, turn * PI * 0.5) * (0.8 if a != 0.0 else 1.0)
	out.y = 0.0
	return out.normalized() if out.length() > 0.05 else dir


func _open_side(me: Vector3, dir: Vector3) -> float:
	var left: Vector3 = me + dir.rotated(Vector3.UP, 0.9) * BANK_PROBE_M * 1.5
	return 1.0 if WaterProbe.get_depth(left.x, left.z) > boat.spec.draft_m + 0.5 else -1.0


## Throttle / reverse toward [param kmh].
func _slow_to(kmh: float) -> void:
	var v: float = get_speed()
	var error: float = kmh - v
	if kmh <= 0.5 and absf(v) < 1.2:
		return
	if error > 0.0:
		throttle = clampf(kmh / maxf(boat.spec.max_speed_kmh, 1.0) * 0.8 + error * 0.09, 0.0, 1.0)
	elif error < -3.0:
		brake = clampf(-error * 0.06, 0.0, 1.0)


func _flat_distance(p: Vector3) -> float:
	return Vector2(p.x - boat.global_position.x, p.z - boat.global_position.z).length()


func _passed(p: Vector3) -> bool:
	var to: Vector3 = p - boat.global_position
	return to.dot(boat.global_basis.z) < 0.0 and to.length() < 60.0


static func _velocity_of(node: Node3D) -> Vector3:
	if node is Boat:
		return (node as Boat).get_velocity_now()
	if node is RigidBody3D:
		return (node as RigidBody3D).linear_velocity
	if node is CharacterBody3D:
		return (node as CharacterBody3D).velocity
	return Vector3.ZERO


static func _speed_of(node: Node3D) -> float:
	return (node as Boat).get_speed_kmh() if node is Boat else _velocity_of(node).length() * 3.6


static func _forward_of(node: Node3D) -> Vector3:
	var f: Vector3 = node.global_basis.z if node is Boat or node is VehicleBody3D else _velocity_of(node)
	f.y = 0.0
	return f.normalized() if f.length() > 0.05 else Vector3.BACK

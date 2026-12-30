class_name UnitVehicle
extends AnimatableBody3D
## The visible vehicle of a patrol unit or a city service: follows a UnitRoute on the right-hand lanes, with traffic
## rules (red lights, a gap to the car ahead, people first) or with the siren (slow over a red light, round the cars that
## stand), chases a target off the route, parks across a junction for a roadblock. Kinematic on purpose: cheap, exact,
## and it never runs anyone over. An adapter: a physics driver (RoadDriver) can take its place behind the same methods.
## [codeblock]
## var car: UnitVehicle = UnitVehicle.create(UnitVehicleModel.CRUISER)
## world_root.add_child(car)
## car.place(routes.snap_to_road(at))
## car.drive(route, 11.0)
## car.arrived.connect(...)
## [/codeblock]

signal arrived(vehicle: UnitVehicle)
## The way is closed for a long time (seconds blocked).
signal blocked(vehicle: UnitVehicle, seconds: float)

const POLICE_GROUP: StringName = &"police_vehicle"
const GROUP: StringName = &"unit_vehicles"
## The street brakes for it and pulls over for its siren (TrafficManager).
const TRAFFIC_GROUPS: Array[StringName] = [&"traffic_hazards", &"siren_vehicle"]
const BOX_Y: float = 0.75
const ACCELERATION: float = 3.4
const SIREN_ACCELERATION: float = 5.0
const BRAKE: float = 6.0
const TURN_GRIP: float = 4.6
const RED_PASS_MPS: float = 4.5
const PERSON_STOP_M: float = 9.0
const LOOK_AHEAD_M: float = 26.0
const GAP_M: float = 3.2
const SENSE_INTERVAL_S: float = 0.12
const LANE_HALF_M: float = 1.55
const OVERTAKE_M: float = 3.3
const LATERAL_MPS: float = 2.6
const BLOCKED_OVERTAKE_S: float = 0.8
const BLOCKED_STEP_S: float = 9.0
const CHASE_TURN_RATE: float = 1.7
const REROUTE_MOVED_M: float = 7.0
const CHASE_REROUTE_S: float = 1.4
const DIRECT_CHASE_M: float = 38.0
const SIREN_PATH: String = "res://audio/sfx/siren_wail.wav"
const YELP_PATH: String = "res://audio/sfx/siren_yelp.wav"
const MASK: int = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES | Constants.PHYSICS_LAYER_CHARACTERS

## The unit's id (or service id).
var unit_id: StringName = &""
var model: UnitVehicleModel = null
var route: UnitRoute = null
var offset: float = 0.0
var speed: float = 0.0
var max_speed: float = 11.0
## Share of the safe limit the driver takes in turns (driving skill).
var turn_share: float = 0.85
var siren_on: bool = false
## Traffic lights and traffic of the world (optional: without them only physics sensing).
var routes: RouteProvider = null
var traffic: TrafficManager = null
var chase_target: Node3D = null
var chase_speed: float = 18.0
var chase_gap_m: float = 4.0
var _target_pace: float = 0.0
var driving: bool = false
var parked: bool = true
## Seconds without moving although it wants to.
var blocked_s: float = 0.0
var last_seen: Vector3 = Vector3.ZERO

var _heading: Vector3 = Vector3.BACK
var _lateral: float = 0.0
var _lateral_goal: float = 0.0
var _gap: float = INF
var _person_ahead: bool = false
var _sense_s: float = 0.0
var _reroute_s: float = 0.0
var _routed_to: Vector3 = Vector3.INF
var _direct: bool = false
var _siren_player: AudioStreamPlayer3D = null
var _braking: bool = false


static func create(model_kind: StringName, in_police_group: bool = true) -> UnitVehicle:
	var car: UnitVehicle = UnitVehicle.new()
	car.model = UnitVehicleModel.make(model_kind)
	car.name = "UnitVehicle"
	if in_police_group:
		car.add_to_group(POLICE_GROUP)
	if model_kind == UnitVehicleModel.VAN:
		car.add_to_group(RearDoorPoint.VAN_GROUP)
	return car


func _ready() -> void:
	add_to_group(GROUP)
	for group: StringName in TRAFFIC_GROUPS:
		add_to_group(group)
	sync_to_physics = false
	collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	if model == null:
		model = UnitVehicleModel.make(UnitVehicleModel.CRUISER)
	add_child(model)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Collision"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(model.half_width * 2.0, 1.15, model.half_length * 2.0)
	shape.shape = box
	shape.position = Vector3(0.0, BOX_Y, 0.0)
	add_child(shape)
	_siren_player = AudioStreamPlayer3D.new()
	_siren_player.name = "Siren"
	_siren_player.bus = Constants.BUS_SIRENS
	_siren_player.unit_size = 14.0
	_siren_player.max_distance = 260.0
	_siren_player.position = Vector3(0.0, 1.6, 0.0)
	add_child(_siren_player)
	_heading = global_basis.z


## Puts it at [param xform] (cars face +Z), standing.
func place(xform: Transform3D) -> void:
	global_transform = xform
	_heading = xform.basis.z.normalized()
	speed = 0.0
	_lateral = 0.0
	_lateral_goal = 0.0


## Drives along [param new_route] from [param from_offset] metres on.
func drive(new_route: UnitRoute, top_speed: float, from_offset: float = 0.0) -> void:
	route = new_route
	offset = from_offset
	max_speed = top_speed
	chase_target = null
	# The last chase may have ended in sight of the runner: from here on the car follows the road again.
	_direct = false
	driving = true
	parked = false
	blocked_s = 0.0


## Chases [param target] (a car or a man) at up to [param top_speed], staying [param gap_m] behind it.
func chase(target: Node3D, top_speed: float, gap_m: float = 4.0) -> void:
	chase_target = target
	chase_speed = top_speed
	chase_gap_m = gap_m
	driving = true
	parked = false
	_reroute_s = 0.0
	blocked_s = 0.0


## Stops where it is.
func stop() -> void:
	driving = false
	chase_target = null
	_direct = false
	route = null


func set_siren(on: bool, tone: int = PoliceCar.SirenTone.WAIL) -> void:
	if siren_on == on and model != null and model.tone == tone:
		return
	siren_on = on
	if model != null:
		model.set_siren(on, tone)
	if _siren_player == null:
		return
	if on and tone != PoliceCar.SirenTone.LIGHTS_ONLY:
		var path: String = YELP_PATH if tone == PoliceCar.SirenTone.YELP else SIREN_PATH
		if ResourceLoader.exists(path):
			_siren_player.stream = load(path) as AudioStream
			_siren_player.play()
	else:
		_siren_player.stop()


func is_siren_on() -> bool:
	return siren_on


## Lights without the sound (standing at a roadblock or a scene).
func set_scene_lights(on: bool) -> void:
	set_siren(on, PoliceCar.SirenTone.LIGHTS_ONLY)


func get_speed_kmh() -> float:
	return speed * 3.6


func get_facing() -> Vector3:
	return _heading


func _physics_process(delta: float) -> void:
	step(delta)


## One frame of driving (tests call it with simulated time).
func step(delta: float) -> void:
	if not driving:
		if speed > 0.0:
			speed = maxf(0.0, speed - BRAKE * delta)
			_move_free(_heading, delta)
		_set_brake(true)
		return
	_sense_s -= delta
	if _sense_s <= 0.0:
		_sense_s = SENSE_INTERVAL_S
		_sense()
	if chase_target != null:
		_step_chase(delta)
	if route != null and not _direct:
		_step_route(delta)
	elif chase_target == null:
		driving = false


# --- on the route ----------------------------------------------------------------------------------------

func _step_route(delta: float) -> void:
	var limit: float = max_speed if chase_target == null else minf(chase_speed, _person_limit(global_position.distance_to(last_seen)))
	var remaining: float = route.length - offset
	for turn: Dictionary in route.turns:
		var ahead: float = float(turn["offset"]) - offset
		var span: float = float(turn["radius"]) * float(turn["angle"])
		if ahead > LOOK_AHEAD_M * 1.6 or ahead < -span:
			continue
		var safe: float = sqrt(TURN_GRIP * float(turn["radius"])) * turn_share * (1.25 if siren_on else 1.0)
		limit = minf(limit, sqrt(safe * safe + 2.0 * BRAKE * 0.6 * maxf(ahead, 0.0)))
	for line: Dictionary in route.stops:
		var to_line: float = float(line["offset"]) - offset - model.half_length
		if to_line < -1.5 or to_line > LOOK_AHEAD_M * 1.5:
			continue
		if routes == null or routes.get_light_state(line) == TrafficLight.LightState.GREEN:
			continue
		if siren_on:
			limit = minf(limit, sqrt(RED_PASS_MPS * RED_PASS_MPS + 2.0 * BRAKE * 0.5 * maxf(to_line, 0.0)))
		elif to_line > -0.5:
			limit = minf(limit, sqrt(2.0 * BRAKE * 0.6 * maxf(to_line - 0.6, 0.0)))
	limit = minf(limit, sqrt(2.0 * BRAKE * 0.6 * maxf(_gap - GAP_M, 0.0)))
	if chase_target == null:
		limit = minf(limit, sqrt(2.0 * BRAKE * 0.5 * maxf(remaining, 0.0)) + 0.3)
	var rate: float = SIREN_ACCELERATION if siren_on else ACCELERATION
	speed = move_toward(speed, limit, (rate if limit > speed else BRAKE * 1.3) * delta)
	_note_blocked(delta, limit)
	var step_m: float = speed * delta
	offset += step_m
	_lateral = move_toward(_lateral, _lateral_goal, LATERAL_MPS * delta * clampf(speed / 3.0, 0.15, 1.0))
	var dir: Vector3 = route.direction(offset, 2.4)
	var right: Vector3 = dir.cross(Vector3.UP)
	var at: Vector3 = route.sample(offset) + right * _lateral
	var steer: float = _heading.signed_angle_to(dir, Vector3.UP)
	var turn: float = clampf(steer, -4.2 * delta, 4.2 * delta) if absf(steer) > 0.6 else steer * minf(1.0, delta * 7.0)
	_heading = _heading.rotated(Vector3.UP, turn).normalized()
	_apply(at, step_m, clampf(steer * 1.6, -0.5, 0.5))
	if offset >= route.length - 0.35:
		if chase_target != null:
			_reroute_s = minf(_reroute_s, 0.1)
			return
		speed = 0.0
		driving = false
		parked = true
		_set_brake(true)
		arrived.emit(self)


## Waits behind what stands in the way; with the siren it goes round, and nobody waits for ever.
func _note_blocked(delta: float, limit: float) -> void:
	var held: bool = _gap < GAP_M + 1.5 and speed < 1.2
	if held:
		blocked_s += delta
		if (siren_on or blocked_s > BLOCKED_STEP_S * 0.6) and blocked_s > BLOCKED_OVERTAKE_S:
			_lateral_goal = -OVERTAKE_M
			speed = maxf(speed, clampf(_gap - 1.3, 0.0, 1.6))
		if blocked_s > BLOCKED_STEP_S:
			blocked.emit(self, blocked_s)
			blocked_s = 0.0
			# A thing that never moves: roll past it. People: wait and let them go.
			if not _person_ahead:
				offset += 1.0
	else:
		blocked_s = maxf(0.0, blocked_s - delta * 2.0)
		if _gap > LOOK_AHEAD_M * 0.7 and blocked_s <= 0.0:
			_lateral_goal = 0.0
	_set_brake(limit < speed - 0.2 or speed < 0.4)


# --- chase -----------------------------------------------------------------------------------------------

func _step_chase(delta: float) -> void:
	if not is_instance_valid(chase_target):
		chase_target = null
		_direct = false
		if route == null:
			driving = false
		return
	if delta > 0.0:
		var moved: Vector3 = chase_target.global_position - last_seen
		_target_pace = lerpf(_target_pace, minf(Vector2(moved.x, moved.z).length() / delta, 45.0), minf(1.0, delta * 6.0))
	last_seen = chase_target.global_position
	var to: Vector3 = last_seen - global_position
	to.y = 0.0
	var distance: float = to.length()
	_reroute_s -= delta
	var clear: bool = distance < DIRECT_CHASE_M and _line_clear(last_seen)
	if clear:
		_direct = true
		route = null
		var wanted: float = chase_speed if distance > chase_gap_m + 10.0 else clampf(_target_pace + (distance - chase_gap_m) * 1.4, 0.0, chase_speed)
		wanted = minf(wanted, sqrt(2.0 * BRAKE * 0.6 * maxf(_gap - GAP_M * 0.6, 0.0)) if _gap < distance - 3.0 else chase_speed)
		wanted = minf(wanted, _person_limit(distance))
		speed = move_toward(speed, wanted, (SIREN_ACCELERATION if wanted > speed else BRAKE * 1.4) * delta)
		var dir: Vector3 = to.normalized() if distance > 0.1 else _heading
		var angle: float = _heading.signed_angle_to(dir, Vector3.UP)
		var turn: float = clampf(angle, -CHASE_TURN_RATE * delta, CHASE_TURN_RATE * delta)
		_heading = _heading.rotated(Vector3.UP, turn).normalized()
		_move_free(_heading, delta, clampf(angle, -0.5, 0.5))
		_set_brake(wanted < speed - 0.5)
		return
	_direct = false
	if (_reroute_s <= 0.0 or route == null) and routes != null:
		_reroute_s = CHASE_REROUTE_S
		var goal: Vector3 = _guess_target()
		# A way that still leads to him is kept: planned anew every second the car turned to and fro where both ways round
		# are about as long.
		if route != null and offset < route.length - 2.0 and _routed_to.distance_to(goal) < maxf(REROUTE_MOVED_M, distance * 0.12):
			return
		_routed_to = goal
		route = routes.find_route(global_position, goal, _heading)
		offset = 0.0
		_lateral = 0.0


## Nobody races up to a man on foot: slow enough at [param distance] metres to stop beside him.
func _person_limit(distance: float) -> float:
	if not chase_target is CharacterBody3D:
		return INF
	return approach_speed(distance, PERSON_STOP_M) + _target_pace


## Speed from which the car stops within [param distance] - [param short_m] metres, never less than a walk.
static func approach_speed(distance: float, short_m: float) -> float:
	return sqrt(2.0 * BRAKE * 0.8 * maxf(distance - short_m, 0.0)) + 2.0


## Where the runner will be in a moment (a good driver aims ahead of him).
func _guess_target() -> Vector3:
	var ahead: Vector3 = Vector3.ZERO
	if chase_target is CharacterBody3D:
		ahead = (chase_target as CharacterBody3D).velocity * 1.5
	elif chase_target.has_method(&"get_facing"):
		ahead = (chase_target.call(&"get_facing") as Vector3) * 12.0 * turn_share
	return last_seen + ahead


func _line_clear(to: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9, to + Vector3.UP * 0.9,
			Constants.PHYSICS_LAYER_WORLD)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# --- moving and sensing -----------------------------------------------------------------------------------

func _move_free(dir: Vector3, delta: float, steer: float = 0.0) -> void:
	var step_m: float = speed * delta
	var motion: Vector3 = dir * step_m
	if is_inside_tree() and step_m > 0.0:
		var hit: KinematicCollision3D = KinematicCollision3D.new()
		if test_move(global_transform.translated(Vector3.UP * 0.15), motion, hit) and hit.get_normal().y < 0.6:
			motion = motion.slide(hit.get_normal())
			motion.y = 0.0
			speed *= 0.6
	_apply(global_position + motion, step_m, steer)


func _apply(at: Vector3, rolled_m: float, steer: float) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, atan2(_heading.x, _heading.z)), at)
	model.roll(rolled_m, steer)


func _set_brake(on: bool) -> void:
	if on == _braking:
		return
	_braking = on
	model.set_brake(on)


## Free metres ahead: rays (walls, cars, people) and the traffic cars that have no body yet.
func _sense() -> void:
	_gap = INF
	_person_ahead = false
	if not is_inside_tree():
		return
	var forward: Vector3 = _heading
	if route != null and not _direct:
		forward = (route.sample(offset + 9.0) - global_position)
		forward.y = 0.0
		forward = forward.normalized() if forward.length() > 0.5 else _heading
	var right: Vector3 = forward.cross(Vector3.UP)
	var nose: float = model.half_length
	var reach: float = clampf(speed * 1.6 + 7.0, 8.0, LOOK_AHEAD_M)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for side: float in [-0.85, 0.0, 0.85]:
		var from: Vector3 = global_position + Vector3.UP * 0.7 + right * side * model.half_width
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + forward * (nose + reach), MASK)
		query.exclude = [get_rid()]
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty() and hit["collider"] != chase_target:
			_gap = minf(_gap, from.distance_to(hit["position"] as Vector3) - nose)
			_person_ahead = _person_ahead or hit["collider"] is CharacterBody3D
	if traffic == null:
		return
	for car: TrafficManager.Car in traffic.cars:
		if not is_instance_valid(car.node) or car.node == chase_target:
			continue
		var rel: Vector3 = car.node.position - global_position
		if absf(rel.x) > LOOK_AHEAD_M + 4.0 or absf(rel.z) > LOOK_AHEAD_M + 4.0:
			continue
		var along: float = rel.dot(forward)
		if along <= 0.0 or absf(rel.dot(right)) > LANE_HALF_M:
			continue
		_gap = minf(_gap, along - nose - 2.4)
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: UnitVehicle = node as UnitVehicle
		if other == null or other == self or other == chase_target:
			continue
		var rel2: Vector3 = other.global_position - global_position
		var along2: float = rel2.dot(forward)
		if along2 > 0.0 and along2 < LOOK_AHEAD_M and absf(rel2.dot(right)) < LANE_HALF_M + 0.4:
			_gap = minf(_gap, along2 - nose - other.model.half_length)

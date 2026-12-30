class_name RoadDriver
extends Node
## A man at the wheel: drives one DrivableVehicle along a path with real physics - steers by looking ahead, brakes
## for corners by the grip of the ground and his skill, keeps his distance, goes round obstacles, stops for people
## always, waits at red lights, backs out when he is stuck. What he wants comes from a DriveBehaviour.
## Far from the player (or where no ground is loaded) the car runs on rails along the same path and costs nothing.
##   var driver := RoadDriver.hire(vehicle, DriverProfile.make(DriverProfile.OFFICER))
##   driver.go_to(point, true)      # siren on; signal behaviour_done(&"arrived")
## The driver is a child of the vehicle and leaves with it.

signal behaviour_done(id: StringName, result: StringName)
## Could not get free by himself (boxed in, on a pole): the behaviour decides what that means.
signal stuck(times: int)
signal mistake_made(kind: StringName)

const NODE_NAME: StringName = &"RoadDriver"
const GROUP: StringName = &"road_drivers"
const FOCUS_KEY: StringName = &"vehicle_focus"
const PLAN_INTERVAL_S: float = 0.1
const LOD_INTERVAL_S: float = 0.5
## Physics within this distance of the player, rails beyond the second number (hysteresis).
const PHYSICS_ON_M: float = 75.0
const PHYSICS_OFF_M: float = 110.0
const LOOK_AHEAD_MIN_M: float = 4.5
const LOOK_AHEAD_MAX_M: float = 24.0
const LOOK_AHEAD_S: float = 0.62
const SCAN_M: float = 95.0
const OBSTACLE_SCAN_M: float = 55.0
const PERSON_SCAN_M: float = 70.0
const COMFORT_BRAKE: float = 3.8
const HARD_BRAKE: float = 6.8
const MIN_CORNER_MPS: float = 3.4
const GRAVITY: float = 9.8
const SIDE_CLEARANCE_M: float = 0.55
## Left of this the oncoming lanes begin (from the middle of his lane).
const ONCOMING_FROM_M: float = 1.4
## "Beside him" (not in front): bumper gap and speed difference.
const BESIDE_AHEAD_M: float = 1.0
const BESIDE_SPEED_MPS: float = 9.0
const PERSON_CLEARANCE_M: float = 1.6
const GAP_STILL_M: float = 2.2
const GAP_S: float = 0.9
const GAP_HURRY_S: float = 0.25
const LEFT_LIMIT_M: float = -5.2
const RIGHT_LIMIT_M: float = 2.6
const LATERAL_RATE: float = 2.4
const LATERAL_RATE_HURRY: float = 4.6
const STUCK_SPEED: float = 0.6
const STUCK_AFTER_S: float = 1.6
const REVERSE_S: float = 1.5
const OVERTAKE_AFTER_S: float = 2.5
const KMH: float = 3.6
const RAIL_ACCEL: float = 3.2
const RAIL_BRAKE: float = 5.5


## Something in front of him, in path coordinates.
class Obstacle:
	var node: Node3D = null
	## Metres ahead along the path (bumper to bumper) and to the right of it.
	var ahead: float = 0.0
	var side: float = 0.0
	## Its speed along the path.
	var speed: float = 0.0
	var half_width: float = 1.0
	var behind: bool = false
	var person: bool = false


var vehicle: DrivableVehicle = null
var profile: DriverProfile = null
var network: RoadNetwork = null
var behaviour: DriveBehaviour = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The way ahead (world points, a few metres apart) and how fast each point can be taken (m/s, at full skill).
var path: PackedVector3Array = PackedVector3Array()
var path_corner: PackedFloat32Array = PackedFloat32Array()
## Lane id whose stop line is at this point (-1 = none).
var path_stop: PackedInt32Array = PackedInt32Array()
## Lane the path ends on (-1 = not on a lane) and speed limit per point.
var path_lane: int = -1
var path_limit: PackedFloat32Array = PackedFloat32Array()
var path_index: int = 0

# Wishes of the behaviour.
var speed_cap: float = INF
var want_lateral: float = 0.0
var stop_distance: float = INF
## In a hurry: overtakes, uses the other lane, brakes late.
var hurry: bool = false
var obey_lights: bool = true
## Ignores the lane's speed limit (he still brakes for corners).
var ignore_limits: bool = false
## Not treated as obstacles (the target he hunts, his convoy).
var ignored: Array[Node] = []
## Drive straight at this point instead of along the path (Vector3.INF = off): hunting, parking, box-in.
var direct_point: Vector3 = Vector3.INF
var direct_speed: float = 0.0
## Shortest look ahead (m), 0 = by the length of the car: small for tight manoeuvres.
var tight_look_m: float = 0.0
## Corners are taken this much faster than wise (mistakes, panic).
var corner_boost: float = 1.0
## Force the physics or the rails (tests, cut scenes); false = by distance.
var always_physics: bool = false
var enabled: bool = true

var lateral: float = 0.0
var obstacles: Array[Obstacle] = []
var target_speed: float = 0.0
var stuck_count: int = 0
var _plan_s: float = 0.0
var _lod_s: float = 0.0
var _stuck_s: float = 0.0
var _reverse_s: float = 0.0
var _reverse_steer: float = 0.0
var _blocked_s: float = 0.0
var _drift_phase: float = 0.0
var _time: float = 0.0
var _swerve_s: float = 0.0
var _swerve_side: float = 0.0
var _late_brake_s: float = 0.0
var _segment_t: float = 0.0
var _steer_cmd: float = 0.0


## Puts a driver into [param target] (replacing an old one). [param who] = how he looks (VehicleModel.Who).
static func hire(target: DrivableVehicle, driver_profile: DriverProfile = null, who: int = VehicleModel.Who.CIVILIAN) -> RoadDriver:
	var old: RoadDriver = of(target)
	if old != null:
		old.leave()
	var driver: RoadDriver = RoadDriver.new()
	driver.name = String(NODE_NAME)
	driver.profile = driver_profile if driver_profile != null else DriverProfile.make(DriverProfile.CIVILIAN)
	driver.vehicle = target
	target.add_child(driver)
	if not target.is_seat_taken(0):
		target.seat_person(null, who, false, 0)
	return driver


## The driver of [param target] or null.
static func of(target: Node) -> RoadDriver:
	return target.get_node_or_null(NodePath(String(NODE_NAME))) as RoadDriver if target != null else null


## The node around which cars are physical (the player or his car).
static func set_focus(node: Node3D) -> void:
	VehicleCache.set_value(FOCUS_KEY, node)


static func get_focus() -> Node3D:
	var node: Variant = VehicleCache.get_value(FOCUS_KEY)
	return node as Node3D if is_instance_valid(node) else null


func _ready() -> void:
	add_to_group(GROUP)
	if network == null:
		network = RoadNetwork.get_active()
	if vehicle == null:
		vehicle = get_parent() as DrivableVehicle
	rng.seed = String(vehicle.name).hash() ^ 77
	_plan_s = rng.randf() * PLAN_INTERVAL_S
	_drift_phase = rng.randf() * TAU
	vehicle.set_drive_input(0.0, 1.0, 0.0, false)


## The driver gets out of the job: the car stands; his seat is emptied when [param empty_seat].
func leave(empty_seat: bool = true) -> void:
	if behaviour != null:
		behaviour.end(self)
		behaviour = null
	enabled = false
	if is_instance_valid(vehicle):
		vehicle.set_drive_input(0.0, 1.0, 0.0, true)
		if not vehicle.simulated and vehicle.carried_by == null and _has_ground():
			vehicle.rail_speed = 0.0
			vehicle.set_simulated(true)
		if empty_seat:
			vehicle.release_person(null, 0)
	name = "RoadDriverGone"
	queue_free()


## Starts [param next]; the old behaviour ends.
func set_behaviour(next: DriveBehaviour) -> void:
	if behaviour != null:
		behaviour.end(self)
	behaviour = next
	reset_wishes()
	_blocked_s = 0.0
	stuck_count = 0
	if next != null:
		next.begin(self)
	_plan_s = 0.0


func reset_wishes() -> void:
	speed_cap = INF
	want_lateral = 0.0
	stop_distance = INF
	hurry = false
	obey_lights = profile.obeys_lights
	ignore_limits = false
	direct_point = Vector3.INF
	corner_boost = 1.0
	tight_look_m = 0.0
	ignored.clear()


# ------------------------------------------------------------------------------------------ short orders
## Drives around the streets. [param area] (when it has a size) keeps him inside it.
func patrol(area: Rect2 = Rect2()) -> PatrolBehaviour:
	var b: PatrolBehaviour = PatrolBehaviour.new()
	b.area = area
	set_behaviour(b)
	return b


## Drives to [param point]; [param siren] = lights and siren, fast, through red lights.
func go_to(point: Vector3, siren: bool = false, arrive_radius: float = 6.0) -> GoToBehaviour:
	var b: GoToBehaviour = GoToBehaviour.new()
	b.goal = point
	b.siren = siren
	b.arrive_radius = arrive_radius
	set_behaviour(b)
	return b


## Follows [param target] at [param gap_m] metres.
func follow(target: Node3D, gap_m: float = 10.0) -> FollowBehaviour:
	var b: FollowBehaviour = FollowBehaviour.new()
	b.target = target
	b.gap_m = gap_m
	set_behaviour(b)
	return b


## Tails [param target] from a distance like a detective (or a gang car after the player).
func tail(target: Node3D, gap_m: float = 55.0) -> FollowBehaviour:
	var b: FollowBehaviour = follow(target, gap_m)
	b.tailing = true
	return b


## Flees from [param pursuers].
func flee(pursuers: Array[Node3D]) -> FleeBehaviour:
	var b: FleeBehaviour = FleeBehaviour.new()
	b.pursuers = pursuers
	set_behaviour(b)
	return b


## Chases [param target]: style &"follow", &"pit", &"box_front", &"box_side", &"ram".
func hunt(target: DrivableVehicle, style: StringName = &"follow") -> HuntBehaviour:
	var b: HuntBehaviour = HuntBehaviour.new()
	b.target = target
	b.style = style
	set_behaviour(b)
	return b


## Parks across the street at [param point] (a roadblock); [param heading] = direction of the street.
func block(point: Vector3, heading: Vector3) -> BlockBehaviour:
	var b: BlockBehaviour = BlockBehaviour.new()
	b.point = point
	b.street_heading = heading
	set_behaviour(b)
	return b


## Stays with [param target] and puts himself between it and [param threats].
func escort(target: Node3D, threats: Array[Node3D] = [], side: float = 0.0) -> EscortBehaviour:
	var b: EscortBehaviour = EscortBehaviour.new()
	b.target = target
	b.threats = threats
	b.side = side
	set_behaviour(b)
	return b


## Obedient: pulls over to the right, stops, switches the hazard lights on and waits, hands on the wheel.
func pull_over() -> PullOverBehaviour:
	var b: PullOverBehaviour = PullOverBehaviour.new()
	set_behaviour(b)
	return b


## Races on [param course].
func race(course: RaceCourse, slot: int) -> RaceBehaviour:
	var b: RaceBehaviour = RaceBehaviour.new()
	b.course = course
	b.slot = slot
	set_behaviour(b)
	return b


# -------------------------------------------------------------------------------------------------- path
func clear_path() -> void:
	path.clear()
	path_corner.clear()
	path_stop.clear()
	path_limit.clear()
	path_index = 0
	path_lane = -1


## Replaces the path by plain points (off the lanes).
func set_path_points(points: PackedVector3Array, limit: float = 30.0) -> void:
	clear_path()
	for p: Vector3 in points:
		_append_point(p, limit)
	_rate_corners(0)


## Replaces the path by a route of the network.
func set_route(route: RoadNetwork.Route) -> void:
	clear_path()
	if route.is_empty():
		return
	var count: int = route.lanes.size()
	for k: int in count:
		var lane: RoadNetwork.Lane = network.lanes[route.lanes[k]]
		append_lane(lane, route.spans[k].x, route.spans[k].y)


## Appends a lane (or a part of it) to the path.
func append_lane(lane: RoadNetwork.Lane, from_offset: float = 0.0, to_offset: float = -1.0) -> void:
	var end: float = lane.length if to_offset < 0.0 else to_offset
	var points: PackedVector3Array = PackedVector3Array()
	network.append_lane_points(points, lane, from_offset, end)
	var first: int = path.size()
	for p: Vector3 in points:
		_append_point(p, lane.speed)
	if end >= lane.length - 0.5 and lane.light >= 0 and not path_stop.is_empty():
		path_stop[path_stop.size() - 1] = lane.id
	path_lane = lane.id
	_rate_corners(maxi(first - 2, 0))


func _append_point(p: Vector3, limit: float) -> void:
	if not path.is_empty() and path[path.size() - 1].distance_to(p) < 0.4:
		return
	path.append(p)
	path_corner.append(INF)
	path_stop.append(-1)
	path_limit.append(limit)


## Radius of the curve at every point -> sqrt(radius) (times sqrt(grip g) = corner speed).
func _rate_corners(from: int) -> void:
	for i: int in range(maxi(from, 1), path.size() - 1):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		var c: Vector3 = path[i + 1]
		var u: Vector2 = Vector2(b.x - a.x, b.z - a.z)
		var v: Vector2 = Vector2(c.x - b.x, c.z - b.z)
		var turn: float = absf(u.angle_to(v))
		if turn < 0.03:
			path_corner[i] = INF
			continue
		var reach: float = maxf(minf(u.length(), v.length()), 1.6)
		path_corner[i] = sqrt(reach / turn)


## Metres left on the path from where he is.
func path_left() -> float:
	if path.size() < 2:
		return 0.0
	if path_index >= path.size() - 2:
		var end: Vector3 = path[path.size() - 1]
		if (end - vehicle.global_position).dot(_path_direction(path.size() - 1)) <= 0.0:
			return 0.0
	var total: float = vehicle.global_position.distance_to(path[mini(path_index + 1, path.size() - 1)])
	for i: int in range(path_index + 2, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


## The point [param ahead] metres farther on the path, moved [param side] metres to the right.
func path_point(ahead: float, side: float = 0.0) -> Vector3:
	if path.is_empty():
		return vehicle.global_position + vehicle.global_basis.z * ahead
	var left: float = ahead
	var from: Vector3 = _foot()
	for i: int in range(mini(path_index + 1, path.size() - 1), path.size()):
		var seg: float = from.distance_to(path[i])
		if left <= seg or i == path.size() - 1:
			var dir: Vector3 = (path[i] - from).normalized() if seg > 0.01 else _path_direction(i)
			return from + dir * minf(left, seg if i < path.size() - 1 else left) + dir.cross(Vector3.UP) * side
		left -= seg
		from = path[i]
	return path[path.size() - 1]


func _path_direction(i: int) -> Vector3:
	if path.size() < 2:
		return vehicle.global_basis.z
	var k: int = clampi(i, 1, path.size() - 1)
	return (path[k] - path[k - 1]).normalized()


## Direction of the path where he is.
func path_heading() -> Vector3:
	return _path_direction(path_index + 1)


## His own place projected on the path.
func _foot() -> Vector3:
	if path.size() < 2:
		return vehicle.global_position
	var a: Vector3 = path[path_index]
	var b: Vector3 = path[mini(path_index + 1, path.size() - 1)]
	return a.lerp(b, _segment_t)


## Metres he really is to the right of the path now.
func actual_lateral() -> float:
	return (vehicle.global_position - _foot()).dot(path_heading().cross(Vector3.UP))


## Moves path_index to the segment he is on.
func _track_path() -> void:
	if path.size() < 2:
		return
	var p: Vector3 = vehicle.global_position
	var best: float = INF
	var best_i: int = path_index
	var walked: float = 0.0
	for i: int in range(path_index, path.size() - 1):
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var ab: Vector2 = Vector2(b.x - a.x, b.z - a.z)
		var t: float = clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var q: Vector3 = a.lerp(b, t)
		var d: float = Vector2(q.x - p.x, q.z - p.z).length_squared()
		if d < best:
			best = d
			best_i = i
			_segment_t = t
		walked += ab.length()
		if walked > 30.0:
			break
	path_index = best_i
	# Forget what lies far behind (long patrols).
	if path_index > 40:
		var cut: int = path_index - 4
		path = path.slice(cut)
		path_corner = path_corner.slice(cut)
		path_stop = path_stop.slice(cut)
		path_limit = path_limit.slice(cut)
		path_index -= cut


## True when the path is used up.
func at_path_end(margin: float = 1.5) -> bool:
	return path.size() < 2 or path_left() < margin


## Goes on from the end of the path: [param chooser] = func(lane: RoadNetwork.Lane) -> RoadNetwork.Lane picks the
## next lane (null = a dead end). Keeps at least [param metres] of path ahead. Returns false at a dead end.
func extend_path(metres: float, chooser: Callable) -> bool:
	if network == null:
		return false
	if path_lane < 0 or path.size() < 2:
		var spot: RoadNetwork.Spot = network.nearest_lane(vehicle.global_position, vehicle.global_basis.z)
		if spot == null:
			return false
		clear_path()
		append_lane(spot.lane, spot.offset)
	var left: float = path_left()
	var guard: int = 0
	while left < metres and guard < 12:
		guard += 1
		var next: RoadNetwork.Lane = chooser.call(network.lanes[path_lane])
		if next == null:
			return false
		append_lane(next)
		left += next.length
	return true


# ------------------------------------------------------------------------------------------------- frame
func _physics_process(delta: float) -> void:
	if not enabled or vehicle == null or vehicle.carried_by != null:
		return
	_time += delta
	_plan_s -= delta
	_lod_s -= delta
	if _lod_s <= 0.0:
		_lod_s = LOD_INTERVAL_S
		_update_lod()
	if _plan_s <= 0.0:
		_plan_s += PLAN_INTERVAL_S
		_plan_s = maxf(_plan_s, 0.0)
		_track_path()
		_sense()
		if behaviour != null:
			# The wish of this moment only: last time's way round something is over.
			want_lateral = 0.0
			behaviour.plan(self, PLAN_INTERVAL_S)
			if behaviour.done:
				var finished: DriveBehaviour = behaviour
				behaviour_done.emit(finished.get_id(), finished.result)
				if behaviour == finished:
					behaviour = null
					reset_wishes()
					stop_distance = 0.0
		_choose_side()
		_choose_speed()
		_make_mistakes()
	if not is_inside_tree() or not enabled:
		return
	lateral = move_toward(lateral, want_lateral + _swerve(), (LATERAL_RATE_HURRY if hurry else LATERAL_RATE) * delta)
	if vehicle.simulated:
		_drive(delta)
	else:
		_run_on_rails(delta)


func _update_lod() -> void:
	if vehicle.is_controlled():
		return
	var focus: Node3D = get_focus()
	if always_physics or focus == null or focus == vehicle:
		if not vehicle.simulated and _has_ground():
			vehicle.set_simulated(true)
		return
	var d: float = focus.global_position.distance_to(vehicle.global_position)
	if vehicle.simulated and d > PHYSICS_OFF_M:
		vehicle.rail_speed = maxf(vehicle.get_speed_mps(), 0.0)
		vehicle.set_simulated(false)
		vehicle.drop_audio()
		_track_path()
	elif not vehicle.simulated and d < PHYSICS_ON_M and _has_ground():
		vehicle.set_simulated(true)


## True when there is loaded ground under the car.
func _has_ground() -> bool:
	var p: Vector3 = vehicle.global_position
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 2.5, Constants.PHYSICS_LAYER_WORLD)
	return not vehicle.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# ------------------------------------------------------------------------------------------------ senses
## Collects what is in front of him: vehicles, the street traffic, people.
func _sense() -> void:
	obstacles.clear()
	var reach: float = clampf(vehicle.get_speed_mps() * 3.0 + 14.0, 18.0, OBSTACLE_SCAN_M)
	for node: Node in get_tree().get_nodes_in_group(DrivableVehicle.GROUP):
		var other: DrivableVehicle = node as DrivableVehicle
		if other == null or other == vehicle or other.carried_by != null or ignored.has(other):
			continue
		_add_obstacle(other, other.global_position, other.get_velocity(), other.spec.length * 0.5, other.spec.width * 0.5, false, reach,
				other.global_basis.z)
	for node: Node in get_tree().get_nodes_in_group(TrafficManager.GROUP):
		var traffic: TrafficManager = node as TrafficManager
		for car: TrafficManager.Car in traffic.cars:
			if ignored.has(car.node) or not is_instance_valid(car.node):
				continue
			var fwd: Vector3 = traffic.get_car_forward(car)
			_add_obstacle(car.node, car.node.global_position, fwd * car.speed, car.half_length, car.half_width, false, reach, fwd)
		if traffic.obstacle_provider.is_valid():
			for p: Vector3 in traffic.obstacle_provider.call() as PackedVector3Array:
				_add_obstacle(null, p, Vector3.ZERO, 0.3, 0.35, true, reach, Vector3.FORWARD)
	if vehicle.simulated:
		var v: float = maxf(vehicle.get_speed_mps(), 0.0)
		_sense_people(clampf(v * v / (2.0 * HARD_BRAKE * 0.7) + v * 0.6 + 8.0, 12.0, PERSON_SCAN_M))


func _sense_people(reach: float) -> void:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(7.0, 2.0, reach)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = Constants.PHYSICS_LAYER_CHARACTERS
	var ahead: Vector3 = path_point(reach) - vehicle.global_position
	ahead.y = 0.0
	if ahead.length_squared() < 1.0:
		ahead = vehicle.global_basis.z
	query.transform = Transform3D(Basis.looking_at(ahead.normalized(), Vector3.UP, true), vehicle.global_position + ahead.normalized() * reach * 0.5
			+ Vector3.UP * 1.2)
	for hit: Dictionary in vehicle.get_world_3d().direct_space_state.intersect_shape(query, 8):
		var body: Node3D = hit["collider"] as Node3D
		if body == null or ignored.has(body):
			continue
		var velocity: Vector3 = (body as CharacterBody3D).velocity if body is CharacterBody3D else Vector3.ZERO
		_add_obstacle(body, body.global_position, velocity, 0.3, 0.35, true, reach, Vector3.FORWARD)


func _add_obstacle(node: Node3D, at: Vector3, velocity: Vector3, half_length: float, half_width: float, person: bool, reach: float,
		facing: Vector3) -> void:
	var rel: Vector3 = at - vehicle.global_position
	if absf(rel.y) > 4.0 or rel.length_squared() > (reach + 12.0) * (reach + 12.0):
		return
	# Project on the path ahead.
	var from: Vector3 = _foot()
	var walked: float = 0.0
	var best_d: float = INF
	var best_s: float = 0.0
	var side: float = 0.0
	var dir: Vector3 = vehicle.global_basis.z
	if path.size() >= 2:
		for i: int in range(path_index + 1, path.size()):
			var b: Vector3 = path[i]
			var ab: Vector2 = Vector2(b.x - from.x, b.z - from.z)
			var l: float = ab.length()
			if l > 0.05:
				var t: float = clampf(Vector2(at.x - from.x, at.z - from.z).dot(ab) / (l * l), 0.0, 1.0)
				var q: Vector2 = Vector2(from.x, from.z) + ab * t
				var d: float = q.distance_to(Vector2(at.x, at.z))
				if d < best_d:
					best_d = d
					best_s = walked + l * t
					dir = Vector3(ab.x / l, 0.0, ab.y / l)
					side = (at - Vector3(q.x, at.y, q.y)).dot(dir.cross(Vector3.UP))
			walked += l
			from = b
			if walked > reach:
				break
	else:
		best_s = rel.dot(dir)
		side = rel.dot(dir.cross(Vector3.UP))
	var behind: bool = best_s <= 0.05 and rel.dot(vehicle.global_basis.z) < 0.0
	if behind:
		best_s = rel.dot(vehicle.global_basis.z)
		if person or best_s < -vehicle.spec.length:
			return
	# A car standing across takes its length as width.
	var across: float = absf(facing.dot(dir.cross(Vector3.UP)))
	var o: Obstacle = Obstacle.new()
	o.node = node
	o.person = person
	o.behind = behind
	o.side = side
	o.half_width = lerpf(half_width, half_length, across)
	o.ahead = best_s - lerpf(half_length, half_width, across) - vehicle.spec.length * 0.5
	o.speed = velocity.dot(dir)
	if person:
		# Where he will be in a second.
		o.side += velocity.dot(dir.cross(Vector3.UP)) * 0.8
		o.half_width += absf(velocity.dot(dir.cross(Vector3.UP))) * 0.5
	if o.ahead < -vehicle.spec.length * 2.0:
		return
	obstacles.append(o)


## Half the width he needs.
func _need(o: Obstacle, clearance: float) -> float:
	return o.half_width + vehicle.spec.width * 0.5 + clearance


## Picks the side to pass on: hurried drivers go round everything, others only round what stands still for a while.
func _choose_side() -> void:
	want_lateral = _beside(want_lateral)
	var wish: float = want_lateral
	var slowest: Obstacle = null
	for o: Obstacle in obstacles:
		if not o.behind and absf(o.side - wish) < _need(o, SIDE_CLEARANCE_M) and (slowest == null or o.ahead < slowest.ahead):
			slowest = o
	if slowest == null:
		_blocked_s = 0.0
		return
	var standing: bool = slowest.speed < 0.8 and slowest.ahead < 16.0 and not slowest.person and not _at_red_light(slowest.ahead + 14.0)
	_blocked_s = _blocked_s + PLAN_INTERVAL_S if standing and vehicle.get_speed_mps() < 2.0 else maxf(_blocked_s - PLAN_INTERVAL_S * 0.5, 0.0)
	if not hurry and _blocked_s < OVERTAKE_AFTER_S:
		return
	if slowest.speed > maxf(vehicle.get_speed_mps(), 4.0) + 2.0:
		return
	var best: float = wish
	var best_cost: float = _side_cost(wish, wish)
	var candidate: float = LEFT_LIMIT_M
	while candidate <= RIGHT_LIMIT_M + 0.01:
		var cost: float = _side_cost(candidate, wish)
		if cost < best_cost - 0.05:
			best_cost = cost
			best = candidate
		candidate += 0.65
	want_lateral = _beside(best)


## Somebody drives right beside him: he keeps to his own side of him instead of leaning on him.
func _beside(wish: float) -> float:
	var me: float = actual_lateral() if path.size() >= 2 else lateral
	var out: float = wish
	for o: Obstacle in obstacles:
		if o.person or o.ahead > BESIDE_AHEAD_M or o.ahead < -vehicle.spec.length * 2.0 or absf(o.speed - vehicle.get_speed_mps()) > BESIDE_SPEED_MPS:
			continue
		var need: float = _need(o, SIDE_CLEARANCE_M)
		if absf(o.side - me) < 0.8:
			continue
		out = minf(out, o.side - need) if o.side > me else maxf(out, o.side + need)
	return clampf(out, LEFT_LIMIT_M, RIGHT_LIMIT_M)


func _side_cost(candidate: float, wish: float) -> float:
	var cost: float = absf(candidate - wish) * 0.35 + absf(candidate - lateral) * 0.3
	# The other half of the road only when it has to be.
	cost += maxf(-candidate - ONCOMING_FROM_M, 0.0) * 0.4
	var mine: float = maxf(vehicle.get_speed_mps(), 3.0)
	for o: Obstacle in obstacles:
		var need: float = _need(o, PERSON_CLEARANCE_M if o.person else SIDE_CLEARANCE_M)
		var overlap: float = need - absf(o.side - candidate)
		if o.behind:
			continue
		if o.speed < -3.0 and candidate < o.side:
			# Somebody comes towards him: never pass him on his own outer side.
			cost += 8.0
		if overlap <= 0.0:
			continue
		var closing: float = mine - o.speed
		if closing <= 0.2:
			continue
		var time: float = maxf(o.ahead, 0.0) / closing
		if time < 4.5:
			cost += (30.0 if o.person else 12.0) * clampf(overlap / 0.8, 0.2, 1.0) / (0.35 + time)
	return cost


func _at_red_light(within: float) -> bool:
	return _red_light_distance() < within


## Distance to the next stop line with a red (or late yellow) light.
func _red_light_distance() -> float:
	if network == null or path.size() < 2:
		return INF
	var walked: float = 0.0
	var from: Vector3 = _foot()
	for i: int in range(path_index + 1, path.size()):
		walked += from.distance_to(path[i])
		from = path[i]
		if walked > 60.0:
			return INF
		if path_stop[i] >= 0:
			var state: int = network.light_state(network.lanes[path_stop[i]])
			var stop: float = walked - vehicle.spec.length * 0.5 - 0.6
			if stop < -0.5:
				continue
			if state == TrafficLight.LightState.RED:
				return stop
			if state == TrafficLight.LightState.YELLOW:
				var v: float = vehicle.get_speed_mps()
				if stop > v * v / (2.0 * COMFORT_BRAKE):
					return stop
	return INF


## Corner acceleration he uses here (m/s2).
func corner_grip() -> float:
	var ground: float = VehicleSurface.grip(vehicle.surface, TimeWeather.wetness, vehicle.tuning.wet_grip_factor, vehicle.tuning.offroad_factor)
	var share: float = profile.get_corner_share() * corner_boost
	return minf(vehicle.tuning.rear_grip, vehicle.tuning.front_grip) * 0.62 * ground * GRAVITY * share * share


func _choose_speed() -> void:
	var v: float = maxf(vehicle.get_speed_mps(), 0.0)
	var brake: float = (HARD_BRAKE if hurry else COMFORT_BRAKE) * profile.brake_share
	if vehicle.spec.kind == VehicleSpec.KIND_HEAVY or vehicle.spec.kind == VehicleSpec.KIND_BUS:
		brake = minf(brake, 4.0)
	if _late_brake_s > 0.0:
		brake *= 1.7
	var top: float = minf(profile.top_kmh / KMH, vehicle.tuning.max_speed_kmh / KMH * 0.97)
	var limit: float = INF
	var grip: float = corner_grip()
	var walked: float = 0.0
	var from: Vector3 = _foot()
	var from_here: Vector3 = from
	if path.size() >= 2:
		if not ignore_limits:
			limit = path_limit[mini(path_index + 1, path.size() - 1)] * profile.speed_factor
		for i: int in range(path_index + 1, path.size()):
			walked += from.distance_to(path[i])
			from = path[i]
			if walked > SCAN_M:
				break
			if path_corner[i] < INF:
				var corner: float = maxf(path_corner[i] * sqrt(grip), MIN_CORNER_MPS)
				limit = minf(limit, sqrt(corner * corner + 2.0 * brake * maxf(walked - 3.0, 0.0)))
	var speed: float = minf(minf(top, limit), speed_cap)
	var stop: float = stop_distance
	if obey_lights:
		stop = minf(stop, _red_light_distance())
	if network != null and not network.shut_gates.is_empty():
		# An open bridge or a train on the crossing stops everybody.
		stop = minf(stop, network.gate_distance(from_here, path, path_index + 1, SCAN_M))
	if stop < INF:
		speed = minf(speed, sqrt(2.0 * brake * 0.85 * maxf(stop, 0.0)))
	for o: Obstacle in obstacles:
		if o.behind:
			continue
		var clear: float = absf(o.side - lateral) - _need(o, 0.0)
		if o.person:
			if clear > PERSON_CLEARANCE_M:
				continue
			# Never through people: stop, or creep by when there is a little room.
			if clear > 0.7:
				speed = minf(speed, 4.0)
				continue
			speed = minf(speed, sqrt(2.0 * HARD_BRAKE * 0.8 * maxf(o.ahead - 2.5, 0.0)))
			continue
		if clear > 0.3:
			continue
		var gap: float = GAP_STILL_M + maxf(o.speed, 0.0) * (GAP_HURRY_S if hurry else GAP_S)
		var other: float = maxf(o.speed, 0.0)
		speed = minf(speed, sqrt(other * other + 2.0 * brake * maxf(o.ahead - gap, 0.0)))
		if o.ahead < gap * 0.6:
			speed = minf(speed, other * 0.8)
	if direct_point != Vector3.INF:
		speed = direct_speed
		for o: Obstacle in obstacles:
			if o.person and absf(o.side - lateral) - _need(o, 0.0) < 0.9:
				speed = minf(speed, sqrt(2.0 * HARD_BRAKE * 0.8 * maxf(o.ahead - 2.5, 0.0)))
	target_speed = speed


# ----------------------------------------------------------------------------------------------- driving
func _drive(delta: float) -> void:
	var v: float = vehicle.get_speed_mps()
	if _reverse_s > 0.0:
		_reverse_s -= delta
		vehicle.set_drive_input(0.0, 0.65 if v > -5.0 else 0.0, _reverse_steer, false)
		return
	var ahead: float = clampf(LOOK_AHEAD_MIN_M + absf(v) * LOOK_AHEAD_S, maxf(LOOK_AHEAD_MIN_M, vehicle.spec.length * 0.9), LOOK_AHEAD_MAX_M)
	if tight_look_m > 0.0:
		ahead = minf(ahead, tight_look_m)
	var aim: Vector3 = direct_point if direct_point != Vector3.INF else path_point(ahead, lateral + _drift())
	# Aimed from the rear axle: a car turns around it.
	var rear: Vector3 = vehicle.global_position + vehicle.global_basis.z * vehicle.spec.axle_z[vehicle.spec.axle_z.size() - 1]
	var to: Vector3 = aim - rear
	to.y = 0.0
	var angle: float = vehicle.global_basis.z.signed_angle_to(to, Vector3.UP) if to.length_squared() > 0.25 else 0.0
	if direct_point == Vector3.INF and v > 3.0 and path_left() <= 0.0:
		# Past the end of the path at speed: straight on until he stands, not round to the last point.
		angle = 0.0
	var wanted: float = atan2(2.0 * vehicle.spec.wheelbase() * sin(angle), maxf(to.length(), 2.0))
	if absf(angle) > 1.7:
		wanted = signf(angle) * 0.6
	var lock: float = VehicleDrivetrain.max_steer_for_speed(vehicle.tuning, v * KMH)
	var steer: float = clampf(wanted / maxf(lock, 0.01), -1.0, 1.0)
	if profile.wobble_deg > 0.0:
		steer += sin(_time * 7.5) * deg_to_rad(profile.wobble_deg) / maxf(lock, 0.01)
	# Damp: do not swing the tail out.
	var slide: float = vehicle.linear_velocity.dot(vehicle.global_basis.x)
	if absf(v) > 8.0 and absf(slide) > 1.2:
		steer += clampf(slide * 0.12, -0.5, 0.5) * (profile.skill / 10.0)
	_steer_cmd = lerpf(_steer_cmd, clampf(steer, -1.0, 1.0), 1.0 - exp(-delta * (6.0 + profile.skill)))
	var throttle: float = 0.0
	var brake: float = 0.0
	var error: float = target_speed - v
	if target_speed < 0.3 and v < 1.2:
		brake = 0.0 if v < 0.25 else 0.5
		vehicle.set_drive_input(0.0, brake, _steer_cmd, v < 0.4)
		_stuck_s = 0.0
		return
	if error > 0.0:
		throttle = clampf(0.18 + error * 0.35, 0.0, 1.0)
		# Off the gas in hard corners.
		throttle *= clampf(1.25 - absf(_steer_cmd) * clampf(v / 14.0, 0.0, 1.0), 0.35, 1.0)
	elif error < -0.6:
		brake = clampf(-error * 0.22, 0.05, 1.0) * profile.brake_share
	vehicle.set_drive_input(throttle, brake, _steer_cmd, false)
	_check_stuck(delta, v, throttle)


func _check_stuck(delta: float, v: float, throttle: float) -> void:
	if absf(v) > STUCK_SPEED * 3.0:
		_stuck_s = maxf(_stuck_s - delta, 0.0)
		if absf(v) > 6.0:
			stuck_count = 0
	if throttle > 0.25 and absf(v) < STUCK_SPEED and not vehicle.is_disabled():
		_stuck_s += delta
		if _stuck_s > STUCK_AFTER_S:
			_stuck_s = 0.0
			stuck_count += 1
			_reverse_s = REVERSE_S * (1.0 + 0.4 * float(mini(stuck_count, 3)))
			_reverse_steer = -signf(_steer_cmd) if absf(_steer_cmd) > 0.05 else (1.0 if stuck_count % 2 == 0 else -1.0)
			stuck.emit(stuck_count)


## True while he backs out.
func is_reversing() -> bool:
	return _reverse_s > 0.0


func _run_on_rails(delta: float) -> void:
	var v: float = vehicle.rail_speed
	var speed: float = target_speed
	if direct_point != Vector3.INF and path.size() < 2:
		speed = minf(direct_speed, maxf(vehicle.global_position.distance_to(direct_point) - 3.0, 0.0) * 1.5)
	v = move_toward(v, speed, (RAIL_ACCEL if speed > v else RAIL_BRAKE) * delta)
	if path.size() < 2:
		vehicle.rail_to(vehicle.global_transform, 0.0, delta)
		return
	var step: float = v * delta
	var at: Vector3 = _foot()
	var i: int = path_index
	while step > 0.0 and i < path.size() - 1:
		var seg: float = at.distance_to(path[i + 1])
		if step < seg:
			at = at.lerp(path[i + 1], step / seg)
			step = 0.0
		else:
			step -= seg
			at = path[i + 1]
			i += 1
	if i >= path.size() - 1:
		i = path.size() - 2
		v = 0.0
	path_index = i
	var a: Vector3 = path[i]
	var b: Vector3 = path[i + 1]
	_segment_t = clampf(a.distance_to(at) / maxf(a.distance_to(b), 0.01), 0.0, 1.0)
	var dir: Vector3 = _path_direction(i + 1)
	var back: Vector3 = vehicle.global_basis.z
	var heading: Vector3 = back.slerp(dir, minf(delta * maxf(v, 2.0) * 0.35, 1.0)) if back.dot(dir) > -0.9 else dir
	heading.y = dir.y
	var side: Vector3 = dir.cross(Vector3.UP).normalized() * lateral
	vehicle.rail_to(Transform3D(Basis.looking_at(heading.normalized(), Vector3.UP, true), at + side), v, delta)


# ---------------------------------------------------------------------------------------- human weaknesses
func _drift() -> float:
	if profile.drift_m <= 0.0:
		return 0.0
	return (sin(_time * 0.45 + _drift_phase) + 0.5 * sin(_time * 0.21)) * profile.drift_m


func _swerve() -> float:
	return _swerve_side if _swerve_s > 0.0 else 0.0


func _make_mistakes() -> void:
	_swerve_s = maxf(_swerve_s - PLAN_INTERVAL_S, 0.0)
	_late_brake_s = maxf(_late_brake_s - PLAN_INTERVAL_S, 0.0)
	if profile.mistakes_per_min <= 0.0 or vehicle.get_speed_mps() < 9.0:
		return
	if rng.randf() < profile.mistakes_per_min / 60.0 * PLAN_INTERVAL_S:
		make_mistake(&"late_brake" if rng.randf() < 0.6 else &"swerve")


## Makes a driving mistake now: &"late_brake" (runs wide in the next corner) or &"swerve".
func make_mistake(kind: StringName) -> void:
	if kind == &"swerve":
		_swerve_s = 0.8
		_swerve_side = 1.6 if rng.randf() < 0.5 else -1.6
	else:
		_late_brake_s = 2.2
	mistake_made.emit(kind)

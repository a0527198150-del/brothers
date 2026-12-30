class_name TrafficManager
extends Node3D
## Street traffic on a lane graph (TrafficLaneGraph): cars follow lane curves, choose a turn at every
## junction, stop at red (TrafficLight per lane), keep their distance to the car ahead, give way before a
## left turn, brake for the player car and for pedestrians on the road, honk when the player blocks them,
## pull over to the right for a police siren, and spawn / despawn in a ring around the player
## (CLAUDE.md §7.2: 400 m, caps per quality preset). Cars are kinematic on their curves; cars within
## 60 m of the player get a kinematic collision body (AnimatableBody3D). Some cars are criminal cars
## (count from CrimeSystem for the current district, at most half the cap): dark paint, some with wanted
## plates, faster, closer, and sometimes they run a red light. A traffic crime the player can see emits
## traffic_crime_witnessed (for a future dispatch system). Positions and plates go to CameraSystem.
##
## Two ways to use it:
## - Lane graph (new): load_graph(graph, lights) + player + start_auto(); cars come and go by themselves.
## - Legacy (stage-0 street): add_lane() / add_car() / add_car_node(); lanes wrap at their end.

signal traffic_crime_witnessed(car_id: StringName, plate: String, crime: StringName, world_position: Vector3)
signal car_spawned(car_id: StringName)
signal car_despawned(car_id: StringName)
signal honked(car_id: StringName)

const CAR_SCENE_PATH: String = "res://vehicles/traffic_car.tscn"
const HORN_PATH: String = "res://audio/sfx/horn.wav"
const CAR_BOX_SIZE: Vector3 = Vector3(1.9, 1.4, 4.6)
const CAR_BOX_Y: float = 0.75
## Legacy constant (stage-0 street API).
const MAX_SPEED_MPS: float = 11.0
const PLATE_LETTERS: String = "ABCDEFGHJKLMNPRSTUVWXYZ"
const CRIME_RED_LIGHT: StringName = &"red_light"
const CRIME_SPEEDING: StringName = &"speeding"


## One runtime lane.
class Lane:
	var id: int = 0
	var curve: Curve3D
	var axis: int = 0
	var stop_offset: float = -1.0
	var stop_margin: float = 1.0
	var length: float = 0.0
	var next: Array[Lane] = []
	var yield_to: Array[Lane] = []
	var light: TrafficLight = null
	var wrap: bool = false
	var is_junction: bool = false
	var speed_limit: float = 11.0


## One car on a lane.
class Car:
	var id: StringName = &""
	var node: Node3D
	var lane: Lane
	var next_lane: Lane = null
	var offset: float = 0.0
	var speed: float = 0.0
	var max_speed: float = 11.0
	## true for models that face +Z (VehicleBody3D convention, the VEHICLE agent's TrafficCar).
	var model_front_z: bool = false
	var braking: bool = false
	var plate: String = ""
	var criminal: bool = false
	var wanted: bool = false
	var gap_m: float = 7.5
	var run_red: bool = false
	var lateral: float = 0.0
	var pulling_over: bool = false
	var blocked_s: float = 0.0
	var honk_cooldown: float = 0.0
	var crime_cooldown: float = 0.0
	var body: AnimatableBody3D = null
	var base_color: Color = Color.WHITE
	var past_stop: bool = false


@export var tuning: LifeTuning
## District index for the criminal-car count (0 = the South Quarter).
@export var district: int = 0
## When true, the car count follows the quality cap and cars spawn / despawn around the player.
@export var auto_spawn: bool = false
## Report positions and plates to CameraSystem (graph traffic with auto spawn only).
@export var feed_cameras: bool = true
## Wanted plates of criminal cars are also added to CameraSystem's wanted list.
@export var report_wanted_plates: bool = false
## Overrides the quality cap when >= 0 (tests, small scenes).
@export var max_cars_override: int = -1

## Legacy: the light used by lanes added with add_lane().
var light: TrafficLight = null
var lanes: Array[Lane] = []
var cars: Array[Car] = []
## The player (police car or officer on foot). A node with is_siren_on() makes cars pull over.
var player: Node3D = null
## Extra obstacles cars brake for: a Callable returning PackedVector3Array (e.g. people on the road).
var obstacle_provider: Callable = Callable()
## Things on the road that traffic stops behind (units, ambulances, crashed cars): Node3D in this group.
const GROUP_HAZARD: StringName = &"traffic_hazards"
## Vehicles with is_siren_on(): traffic pulls over for their siren like for the player's.
const GROUP_SIREN: StringName = &"siren_vehicle"
var _sirens: PackedVector3Array = PackedVector3Array()

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _car_scene: PackedScene = null
var _entry_lanes: Array[Lane] = []
var _next_id: int = 1
var _spawn_timer: float = 0.0
var _criminal_timer: float = 0.0
var _feed_timer: float = 0.0
var _horn: AudioStreamPlayer3D = null
var _horn_left_s: float = 0.0
var _obstacles: PackedVector3Array = PackedVector3Array()
var _seeded: bool = false


func _ready() -> void:
	if tuning == null:
		tuning = LifeTuning.get_default()
	if not _seeded:
		_rng.randomize()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Lanes refer to each other (next / yield_to); break the cycles so they are freed.
		for lane: Lane in lanes:
			lane.next.clear()
			lane.yield_to.clear()
		lanes.clear()
		_entry_lanes.clear()
		cars.clear()


func _t() -> LifeTuning:
	if tuning == null:
		tuning = LifeTuning.get_default()
	return tuning


## Seeds the random choices (turns, plates, colours).
func set_seed(value: int) -> void:
	_rng.seed = value
	_seeded = true


# --- legacy API (stage-0 street) -------------------------------------------------------------------

## Adds a straight lane from [param from_pos] to [param to_pos] that wraps at its end. stop_at: distance
## from the start where the car centre stops on red (or < 0 for none); uses [member light].
func add_lane(from_pos: Vector3, to_pos: Vector3, axis: int, stop_at: float) -> Lane:
	var lane: Lane = Lane.new()
	lane.id = lanes.size()
	lane.curve = Curve3D.new()
	lane.curve.add_point(from_pos)
	lane.curve.add_point(to_pos)
	lane.axis = axis
	lane.stop_offset = stop_at
	lane.stop_margin = 1.0
	lane.length = lane.curve.get_baked_length()
	lane.wrap = true
	lane.speed_limit = _t().car_max_speed_mps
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
	car.id = StringName("traffic_%d" % _next_id)
	_next_id += 1
	car.lane = lane
	car.offset = offset
	car.max_speed = lane.speed_limit * speed_factor
	car.speed = car.max_speed * 0.5
	car.model_front_z = model_front_z
	car.gap_m = _t().car_min_gap_m
	car.plate = make_plate(_rng)
	add_child(node)
	car.node = node
	car.next_lane = _pick_next(lane)
	cars.append(car)
	_place(car)
	car_spawned.emit(car.id)
	return car


# --- lane graph --------------------------------------------------------------------------------------

## Builds the runtime lanes from [param graph]; [param lights][i] is the light of light index i.
func load_graph(graph: TrafficLaneGraph, lights: Array[TrafficLight]) -> void:
	var first: int = lanes.size()
	for i: int in graph.get_lane_count():
		var lane: Lane = Lane.new()
		lane.id = first + i
		lane.curve = Curve3D.new()
		lane.curve.bake_interval = 0.5
		for p: Vector3 in graph.lane_points[i]:
			lane.curve.add_point(p)
		lane.axis = graph.lane_axis[i]
		lane.stop_offset = graph.lane_stop_offset[i]
		lane.stop_margin = _t().stop_margin_m
		lane.length = lane.curve.get_baked_length()
		var li: int = graph.lane_light[i]
		lane.light = lights[li] if li >= 0 and li < lights.size() else null
		lane.is_junction = graph.lane_junction[i]
		lane.speed_limit = graph.lane_speed_mps[i]
		lanes.append(lane)
	for i: int in graph.get_lane_count():
		var lane: Lane = lanes[first + i]
		for n: int in graph.lane_next[i]:
			lane.next.append(lanes[first + n])
		for y: int in graph.lane_yield[i]:
			lane.yield_to.append(lanes[first + y])
	for e: int in graph.get_entry_lanes():
		_entry_lanes.append(lanes[first + e])


## Fills the graph with cars at random places (up to the cap) and turns on spawning around the player.
func start_auto(fill: bool = true) -> void:
	auto_spawn = true
	if fill:
		var candidates: Array[Lane] = []
		for l: Lane in lanes:
			if not l.is_junction and not l.wrap:
				candidates.append(l)
		if candidates.is_empty():
			return
		var target: int = get_target_count()
		var tries: int = 0
		while cars.size() < target and tries < target * 10:
			tries += 1
			var lane: Lane = candidates[_rng.randi_range(0, candidates.size() - 1)]
			var off: float = _rng.randf_range(0.0, maxf(lane.length - _t().stop_margin_m - 1.0, 0.0))
			if _is_clear(lane, off, _t().spawn_clear_m):
				var car: Car = spawn_car(lane, off)
				car.speed = 0.0
	refresh_criminals(true)


## Number of cars wanted now: the quality cap (Constants.QUALITY_TRAFFIC_CAP) or the override.
func get_target_count() -> int:
	if max_cars_override >= 0:
		return max_cars_override
	return Constants.QUALITY_TRAFFIC_CAP[clampi(_quality(), Constants.QUALITY_LOW, Constants.QUALITY_HIGH)]


## Spawns a traffic car (res://vehicles/traffic_car.tscn) on [param lane] at [param offset].
func spawn_car(lane: Lane, offset: float, criminal: bool = false) -> Car:
	if _car_scene == null:
		_car_scene = load(CAR_SCENE_PATH) as PackedScene
	var node: Node3D = _car_scene.instantiate() as Node3D
	node.name = "Car%03d" % _next_id
	var car: Car = add_car_node(lane, offset, node, _rng.randf_range(0.85, 1.05), true)
	if _rng.randf() < _t().taxi_chance and node.has_method(&"set_variant"):
		node.call(&"set_variant", 1)
		car.base_color = Color(0.95, 0.75, 0.1)
	else:
		var palette: Array[Color] = TrafficCar.SEDAN_COLORS
		car.base_color = palette[_rng.randi_range(0, palette.size() - 1)]
		if node.has_method(&"set_paint_color"):
			node.call(&"set_paint_color", car.base_color)
	if criminal:
		set_criminal(car, true)
	return car


## Removes [param car] from the street (and from CameraSystem).
func despawn_car(car: Car) -> void:
	cars.erase(car)
	if feed_cameras and _has_camera_system():
		CameraSystem.remove_vehicle(car.id)
	if is_instance_valid(car.node):
		car.node.queue_free()
	car_despawned.emit(car.id)


## Makes [param car] a criminal car (dark paint, faster, closer, maybe a wanted plate) or a normal one.
func set_criminal(car: Car, value: bool) -> void:
	if car.criminal == value:
		return
	car.criminal = value
	var t: LifeTuning = _t()
	if value:
		car.max_speed = car.lane.speed_limit * t.criminal_speed_factor
		car.gap_m = t.car_min_gap_m * t.criminal_gap_factor
		car.wanted = _rng.randf() < t.criminal_wanted_plate_chance
		var paint: Color = t.criminal_paints[_rng.randi_range(0, t.criminal_paints.size() - 1)]
		if car.node.has_method(&"set_variant"):
			car.node.call(&"set_variant", 0)
		if car.node.has_method(&"set_paint_color"):
			car.node.call(&"set_paint_color", paint)
		if car.wanted and report_wanted_plates and _has_camera_system():
			CameraSystem.add_wanted_plate(car.plate)
	else:
		car.max_speed = car.lane.speed_limit * _rng.randf_range(0.85, 1.05)
		car.gap_m = t.car_min_gap_m
		car.wanted = false
		car.run_red = false
		if car.node.has_method(&"set_paint_color"):
			car.node.call(&"set_paint_color", car.base_color)


## Criminal cars wanted for [param crime] (CLAUDE.md §7.3: ceil(crime x 0.08) by day, x 0.12 by night,
## never more than half the traffic cap, none at 0). Same formula as CrimeSystem.
static func compute_criminal_target(crime: float, is_night: bool, quality_level: int) -> int:
	if crime <= 0.0:
		return 0
	var factor: float = 0.12 if is_night else 0.08
	var cap: int = Constants.QUALITY_TRAFFIC_CAP[clampi(quality_level, Constants.QUALITY_LOW, Constants.QUALITY_HIGH)]
	var half: int = floori(float(cap) * Constants.CRIMINAL_CARS_MAX_FRACTION)
	return mini(ceili(crime * factor), half)


## Criminal cars wanted now (CrimeSystem for [member district], day / night, quality), at most half the
## current car target.
func get_criminal_target() -> int:
	var n: int = CrimeSystem.get_criminal_car_count(district, TimeWeather.is_night, _quality())
	return mini(n, floori(float(get_target_count()) * Constants.CRIMINAL_CARS_MAX_FRACTION))


## Flags or unflags cars until the criminal count matches the target. Only cars out of the player's
## physics radius change (no paint change in front of him) unless [param force].
func refresh_criminals(force: bool = false) -> void:
	apply_criminal_target(get_criminal_target(), force)


## Sets the number of criminal cars to [param target] (see refresh_criminals).
func apply_criminal_target(target: int, force: bool = false) -> void:
	var current: int = get_criminal_count()
	if current == target:
		return
	var sorted: Array[Car] = cars.duplicate()
	var ppos: Vector3 = _player_pos()
	sorted.sort_custom(func(a: Car, b: Car) -> bool:
		return a.node.position.distance_squared_to(ppos) > b.node.position.distance_squared_to(ppos))
	for car: Car in sorted:
		if current == target:
			break
		if not force and player != null and car.node.position.distance_to(ppos) < _t().physics_radius_m:
			continue
		if current < target and not car.criminal:
			set_criminal(car, true)
			current += 1
		elif current > target and car.criminal:
			set_criminal(car, false)
			current -= 1


func get_criminal_count() -> int:
	var n: int = 0
	for car: Car in cars:
		if car.criminal:
			n += 1
	return n


func get_car_count() -> int:
	return cars.size()


## US-style plate: digit, three letters, three digits (no I, O, Q).
static func make_plate(rng: RandomNumberGenerator) -> String:
	var s: String = str(rng.randi_range(1, 9))
	for i: int in 3:
		s += PLATE_LETTERS[rng.randi_range(0, PLATE_LETTERS.length() - 1)]
	for i: int in 3:
		s += str(rng.randi_range(0, 9))
	return s


# --- simulation --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	step(delta)


## Advances traffic by [param delta] seconds (called every physics frame; tests call it directly).
func step(delta: float) -> void:
	var t: LifeTuning = _t()
	_obstacles = PackedVector3Array()
	if obstacle_provider.is_valid():
		_obstacles = obstacle_provider.call()
	_read_emergency_vehicles()
	var ppos: Vector3 = _player_pos()
	var siren: bool = _player_siren_on()
	for car: Car in cars.duplicate():
		_step_car(car, delta, ppos, siren)
	if _horn_left_s > 0.0:
		_horn_left_s -= delta
		if _horn_left_s <= 0.0 and _horn != null:
			_horn.stop()
	if auto_spawn:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = t.spawn_interval_s
			_maintain_population(ppos)
		_criminal_timer -= delta
		if _criminal_timer <= 0.0:
			_criminal_timer = t.criminal_refresh_s
			refresh_criminals(false)
	_feed_timer -= delta
	if _feed_timer <= 0.0:
		_feed_timer = t.camera_feed_interval_s
		_feed_camera_system()


func _read_emergency_vehicles() -> void:
	_sirens.clear()
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(GROUP_HAZARD):
		if node != player and node is Node3D:
			_obstacles.append((node as Node3D).global_position)
	for node: Node in get_tree().get_nodes_in_group(GROUP_SIREN):
		if node != player and node is Node3D and node.has_method(&"is_siren_on") and node.call(&"is_siren_on") == true:
			_sirens.append((node as Node3D).global_position)


func _step_car(car: Car, delta: float, ppos: Vector3, siren: bool) -> void:
	var t: LifeTuning = _t()
	car.honk_cooldown = maxf(0.0, car.honk_cooldown - delta)
	car.crime_cooldown = maxf(0.0, car.crime_cooldown - delta)
	var pos: Vector3 = car.node.position
	var dist_player: float = pos.distance_to(ppos) if player != null else INF
	# Siren: pull over to the right and stop.
	var siren_m: float = dist_player if siren else INF
	for at: Vector3 in _sirens:
		siren_m = minf(siren_m, pos.distance_to(at))
	if siren_m < t.siren_react_range_m and not car.lane.is_junction:
		car.pulling_over = true
	elif car.pulling_over and siren_m > t.siren_release_range_m:
		car.pulling_over = false
	var lateral_target: float = t.pull_over_offset_m if car.pulling_over else 0.0
	car.lateral = move_toward(car.lateral, lateral_target, t.pull_over_rate_mps * delta)
	var limit: float = _distance_limit(car)
	var player_limit: float = INF
	if player != null and dist_player < t.obstacle_look_ahead_m + 5.0 and not siren:
		player_limit = _obstacle_distance(car, ppos) - t.obstacle_gap_m
	for o: Vector3 in _obstacles:
		limit = minf(limit, _obstacle_distance(car, o) - t.pedestrian_gap_m)
	limit = minf(limit, player_limit)
	var target_speed: float = car.max_speed
	if car.pulling_over:
		target_speed = 0.0 if absf(car.lateral - t.pull_over_offset_m) < 0.05 else minf(target_speed, 3.0)
	var allowed: float = sqrt(maxf(0.0, 2.0 * t.car_brake_mps2 * maxf(limit, 0.0)))
	target_speed = minf(target_speed, allowed)
	var braking: bool = target_speed < car.speed - 0.3 or target_speed < 0.5
	if braking != car.braking:
		car.braking = braking
		if car.node.has_method(&"set_brake_lights"):
			car.node.call(&"set_brake_lights", braking)
	if car.speed < target_speed:
		car.speed = minf(target_speed, car.speed + t.car_accel_mps2 * delta)
	else:
		car.speed = maxf(target_speed, car.speed - t.car_brake_mps2 * 1.5 * delta)
	# Honk when the player car blocks the way.
	if player_limit < t.honk_block_distance_m and car.speed < 0.5:
		car.blocked_s += delta
		if car.blocked_s > t.honk_after_blocked_s and car.honk_cooldown <= 0.0:
			_honk(car)
	else:
		car.blocked_s = 0.0
	var old_offset: float = car.offset
	car.offset += car.speed * delta
	_check_crimes(car, old_offset, ppos)
	if car.offset > car.lane.length:
		if car.lane.wrap:
			car.offset -= car.lane.length
			car.past_stop = false
		elif car.next_lane != null:
			car.offset -= car.lane.length
			car.lane = car.next_lane
			car.next_lane = _pick_next(car.lane)
			car.past_stop = false
			if car.criminal:
				car.max_speed = car.lane.speed_limit * t.criminal_speed_factor
				var chance: float = t.criminal_red_run_chance_night if TimeWeather.is_night else t.criminal_red_run_chance_day
				car.run_red = _rng.randf() < chance
			else:
				car.max_speed = car.lane.speed_limit * _rng.randf_range(0.85, 1.05)
		else:
			despawn_car(car)
			return
	_place(car)
	_update_body(car, dist_player)


## Free distance in front of [param car]: to the car ahead (this lane and the next two), to a red stop
## line, and to a junction it must give way at.
func _distance_limit(car: Car) -> float:
	var t: LifeTuning = _t()
	var limit: float = INF
	var after_next: Lane = null
	if car.next_lane != null and car.next_lane.next.size() == 1:
		after_next = car.next_lane.next[0]
	for other: Car in cars:
		if other == car:
			continue
		var d: float = INF
		if other.lane == car.lane:
			d = other.offset - car.offset
			if d < 0.0:
				if car.lane.wrap:
					d += car.lane.length
				else:
					continue
		elif car.next_lane != null and other.lane == car.next_lane:
			d = car.lane.length - car.offset + other.offset
		elif after_next != null and other.lane == after_next:
			d = car.lane.length - car.offset + car.next_lane.length + other.offset
		if d < INF:
			limit = minf(limit, d - car.gap_m)
	var lane_light: TrafficLight = car.lane.light
	if lane_light == null and car.lane.wrap:
		lane_light = light
	if lane_light != null and car.lane.stop_offset >= 0.0:
		var to_stop: float = car.lane.stop_offset - car.lane.stop_margin - car.offset
		if to_stop > -0.5 and not car.past_stop:
			var state: int = lane_light.get_state(car.lane.axis)
			var must_stop: bool = state == TrafficLight.LightState.RED
			if state == TrafficLight.LightState.YELLOW and not car.criminal:
				must_stop = to_stop > t.yellow_commit_m * (car.speed / maxf(car.lane.speed_limit, 1.0) + 0.2)
			if must_stop and car.run_red and car.criminal:
				must_stop = false
			if must_stop:
				limit = minf(limit, maxf(to_stop, 0.0))
	# Give way before entering a lane that yields.
	if car.next_lane != null and not car.next_lane.yield_to.is_empty():
		var remaining: float = car.lane.length - car.offset
		if remaining < t.yield_check_m and _must_yield(car.next_lane, car):
			limit = minf(limit, maxf(remaining - 1.0, 0.0))
	return limit


func _must_yield(lane: Lane, me: Car) -> bool:
	var t: LifeTuning = _t()
	for other: Car in cars:
		if other == me or not lane.yield_to.has(other.lane):
			continue
		if other.lane.is_junction:
			return true
		var remaining: float = other.lane.length - other.offset
		if other.speed > 1.0 and remaining < t.yield_window_m:
			return true
	return false


## Distance along [param car]'s heading to [param point] when it is inside the cone in front.
func _obstacle_distance(car: Car, point: Vector3) -> float:
	var t: LifeTuning = _t()
	var fwd: Vector3 = _forward(car)
	var rel: Vector3 = point - car.node.position
	rel.y = 0.0
	var along: float = rel.dot(fwd)
	if along <= 0.0 or along > t.obstacle_look_ahead_m:
		return INF
	var side: float = (rel - fwd * along).length()
	if side > t.obstacle_half_width_m:
		return INF
	return along


func _forward(car: Car) -> Vector3:
	var c: Curve3D = car.lane.curve
	var a: Vector3 = c.sample_baked(car.offset)
	var b: Vector3 = c.sample_baked(minf(car.offset + 1.0, car.lane.length))
	var f: Vector3 = b - a
	f.y = 0.0
	if f.length_squared() < 0.0001:
		f = c.sample_baked(car.lane.length) - c.sample_baked(0.0)
		f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0 else Vector3.FORWARD


func _pick_next(lane: Lane) -> Lane:
	if lane.next.is_empty():
		return null
	return lane.next[_rng.randi_range(0, lane.next.size() - 1)]


func _check_crimes(car: Car, old_offset: float, ppos: Vector3) -> void:
	if not car.criminal:
		return
	var t: LifeTuning = _t()
	var crime: StringName = &""
	var lane_light: TrafficLight = car.lane.light
	if lane_light != null and car.lane.stop_offset >= 0.0 and not car.past_stop:
		var line: float = car.lane.stop_offset - car.lane.stop_margin + 0.5
		if old_offset < line and car.offset >= line:
			car.past_stop = true
			if lane_light.get_state(car.lane.axis) == TrafficLight.LightState.RED:
				crime = CRIME_RED_LIGHT
	if crime == &"" and car.speed > car.lane.speed_limit * t.speeding_factor * t.criminal_speed_factor:
		crime = CRIME_SPEEDING
	if crime == &"" or car.crime_cooldown > 0.0:
		return
	if not player_can_see(car.node.position, ppos):
		return
	car.crime_cooldown = t.crime_report_cooldown_s
	traffic_crime_witnessed.emit(car.id, car.plate, crime, car.node.global_position)


## True when the player is close enough and the point is inside the active camera's view.
func player_can_see(point: Vector3, ppos: Vector3) -> bool:
	if player == null or point.distance_to(ppos) > _t().crime_witness_range_m:
		return false
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return true
	return cam.is_position_in_frustum(point)


func _honk(car: Car) -> void:
	car.honk_cooldown = _t().honk_cooldown_s
	car.blocked_s = 0.0
	honked.emit(car.id)
	if not is_inside_tree():
		return
	if _horn == null:
		_horn = AudioStreamPlayer3D.new()
		_horn.name = "Horn"
		_horn.stream = load(HORN_PATH) as AudioStream
		_horn.bus = &"Vehicles"
		_horn.unit_size = 8.0
		add_child(_horn)
	_horn.position = car.node.position
	_horn.play()
	_horn_left_s = _t().honk_length_s


func _place(car: Car) -> void:
	var c: Curve3D = car.lane.curve
	var p: Vector3 = c.sample_baked(car.offset)
	var ahead: Vector3 = c.sample_baked(minf(car.offset + 1.0, car.lane.length))
	if ahead.distance_squared_to(p) < 0.0001:
		ahead = p + (c.sample_baked(car.lane.length) - c.sample_baked(0.0)).normalized()
	if car.lateral != 0.0:
		var f: Vector3 = (ahead - p).normalized()
		var right: Vector3 = f.cross(Vector3.UP).normalized()
		p += right * car.lateral
		ahead += right * car.lateral
	car.node.position = p
	car.node.basis = Basis.looking_at(ahead - p, Vector3.UP, car.model_front_z)


## Near cars get a kinematic box body so the player car bumps into them; far cars have none.
func _update_body(car: Car, dist_player: float) -> void:
	var near: bool = dist_player < _t().physics_radius_m
	if near and car.body == null:
		var body: AnimatableBody3D = AnimatableBody3D.new()
		body.name = "Body"
		body.collision_layer = Constants.PHYSICS_LAYER_VEHICLES
		body.collision_mask = 0
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = CAR_BOX_SIZE
		shape.shape = box
		shape.position = Vector3(0.0, CAR_BOX_Y, 0.0)
		body.add_child(shape)
		car.node.add_child(body)
		car.body = body
	elif car.body != null:
		car.body.collision_layer = Constants.PHYSICS_LAYER_VEHICLES if near else 0


func _maintain_population(ppos: Vector3) -> void:
	var t: LifeTuning = _t()
	for car: Car in cars.duplicate():
		if player != null and car.node.position.distance_to(ppos) > Constants.TRAFFIC_RADIUS_M:
			despawn_car(car)
	if cars.size() >= get_target_count() or _entry_lanes.is_empty():
		return
	var options: Array[Lane] = []
	for lane: Lane in _entry_lanes:
		var start: Vector3 = lane.curve.sample_baked(0.0)
		var d: float = start.distance_to(ppos) if player != null else t.spawn_min_distance_m
		if d <= Constants.TRAFFIC_RADIUS_M and d >= t.spawn_min_distance_m and _is_clear(lane, 0.0, t.spawn_clear_m):
			options.append(lane)
	if options.is_empty():
		return
	var lane_pick: Lane = options[_rng.randi_range(0, options.size() - 1)]
	var want_criminal: bool = get_criminal_count() < get_criminal_target()
	spawn_car(lane_pick, 0.0, want_criminal)


func _is_clear(lane: Lane, offset: float, clear_m: float) -> bool:
	for car: Car in cars:
		if car.lane == lane and absf(car.offset - offset) < clear_m:
			return false
	return true


func _feed_camera_system() -> void:
	# Legacy streets (add_lane) are fed by their owner (e.g. the monitor wall test); only graph traffic
	# feeds itself, so no car is reported twice.
	if not feed_cameras or not auto_spawn or not _has_camera_system():
		return
	for car: Car in cars:
		CameraSystem.update_vehicle(car.id, car.plate, car.node.global_position)


func _has_camera_system() -> bool:
	return is_inside_tree() and get_tree().root.has_node(^"CameraSystem")


func _player_pos() -> Vector3:
	if player != null and is_instance_valid(player) and player.is_inside_tree():
		return player.global_position
	return Vector3.ZERO


func _player_siren_on() -> bool:
	if player == null or not is_instance_valid(player) or not player.has_method(&"is_siren_on"):
		return false
	return player.call(&"is_siren_on") == true


func _quality() -> int:
	return GameState.quality_level

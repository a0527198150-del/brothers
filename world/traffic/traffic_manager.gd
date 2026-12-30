class_name TrafficManager
extends Node3D
## Street traffic on a lane graph (TrafficLaneGraph / CityLaneGraph): cars follow their lane, choose a turn at every
## junction, stop at red, at stop signs and at closed gates (open bridge, level crossing), give way, keep their
## distance, slow down for bends, brake for the police car, people and other vehicles on the road, honk when the player
## blocks them, and pull over for a siren. Cars are kinematic; within 60 m of the player they get a collision body.
## Which vehicles drive is the VehicleCatalog's (district and hour). Some are criminal cars (count from CrimeSystem for the
## player's district), one of CriminalCars' kinds with its people and outer signs, some with wanted plates; sometimes they
## run a red light. A traffic crime the player can see emits traffic_crime_witnessed. Positions and plates go to CameraSystem.
## take_over(car) turns a street car into a physical DrivableVehicle with a driver (the chase director's traffic stops, and
## by itself just before a real vehicle hits it).
##
## With a TrafficMix (the city: DistrictLife sets it) there are also buses on their lines, taxis that stop for
## passengers, lorries, garbage, delivery, tow and emergency vehicles, a few nervous drivers who change lanes, and the
## number of cars follows the hour, the district and the weather.
##
## For other systems:
## - group "traffic_obstacle" (Node3D): cars brake for these nodes; "traffic_hazards" (spike strips...) likewise; real
##   vehicles (DrivableVehicle: officers' cars, a chased car, a roadblock) are seen by their real size and passed when they
##   stand at the side;
## - group "siren_vehicle" (Node3D with is_siren_on()): cars pull over for them as for the player's car.
##
## Two ways to use it:
## - Lane graph: load_graph(graph, lights) + player + start_auto(); cars come and go by themselves.
## - Legacy (stage-0 street): add_lane() / add_car() / add_car_node(); lanes wrap at their end.

signal traffic_crime_witnessed(car_id: StringName, plate: String, crime: StringName, world_position: Vector3)
signal car_spawned(car_id: StringName)
signal car_despawned(car_id: StringName)
signal honked(car_id: StringName)
## A bus of line [param line] opened its doors at a stop.
signal bus_stopped(car_id: StringName, line: int, world_position: Vector3)
## A street car became a physical vehicle (it is no longer in [member cars]).
signal car_taken_over(car: Car, vehicle: DrivableVehicle)

const CAR_SCENE_PATH: String = "res://vehicles/traffic_car.tscn"
const HORN_PATH: String = "res://audio/sfx/horn.wav"
const CAR_LENGTH_M: float = 4.6
const CAR_BOX_CLEARANCE_M: float = 0.05
## Legacy constant (stage-0 street API).
const MAX_SPEED_MPS: float = 11.0
const CRIME_RED_LIGHT: StringName = &"red_light"
const CRIME_SPEEDING: StringName = &"speeding"
## Every manager is in this group.
const GROUP: StringName = &"traffic_managers"
const GROUP_OBSTACLE: StringName = &"traffic_obstacle"
## All groups whose nodes stand or drive on the road as real things.
const OBSTACLE_GROUPS: Array[StringName] = [GROUP_OBSTACLE, &"vehicles"]
const GROUP_HAZARDS: StringName = &"traffic_hazards"
const GROUP_SIREN: StringName = &"siren_vehicle"
## Length of road behind a closed gate where no car may appear.
const SHUT_OFF_M: float = 100.0
## The air horn reaches this share of the siren's range.
const AIR_HORN_SHARE: float = 0.6
const FLAG_BRAKE: int = 1
const FLAG_HAZARD: int = 2
const FLAG_BEACON: int = 4
## A real vehicle that would hit a street car within this time turns it into a real one first.
const TAKE_OVER_S: float = 0.3
const TAKE_OVER_RANGE_M: float = 22.0
const TAKE_OVER_MIN_CLOSING: float = 2.0
const LOOSE_KEEP_M: float = 170.0
const REAL_REFRESH_S: float = 0.5
## Half as long as a lorry: it does not squeeze to the curb for a siren, it slows down.
const LONG_HALF_M: float = 3.4
const HAZARD_HALF_WIDTH_M: float = 3.4
## The vehicle types (VehicleCatalog) of every kind of the TrafficMix; which one is a matter of the district and the hour.
const TYPES_OF_MODEL: Dictionary[StringName, Array] = {
	&"sedan": [&"sedan", &"old_sedan", &"luxury_sedan", &"limousine", &"sports_car", &"black_suv"], &"hatchback": [&"hatchback"],
	&"van": [&"small_van"], &"pickup": [&"pickup"], &"taxi": [&"taxi"], &"bus": [&"city_bus"], &"truck": [&"long_hood_truck", &"box_truck"],
	&"delivery": [&"box_truck", &"refrigerated_truck"], &"garbage": [&"garbage_truck"], &"tow": [&"tow_truck"],
	&"ambulance": [&"ambulance"], &"fire": [&"fire_engine"],
}
## Types the mix does not know as a kind of its own (motorcycles, tractors) and their simple shape, if any, from far.
const EXTRA_TYPES: Array[StringName] = [&"civil_motorcycle", &"tractor"]
const FAR_MODELS: Dictionary[StringName, StringName] = {
	&"muscle_car": &"sedan", &"flour_truck": &"delivery", &"money_transport": &"delivery", &"box_truck": &"delivery",
	&"refrigerated_truck": &"delivery", &"black_suv": &"van",
}


## One runtime lane.
class Lane:
	var id: int = 0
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
	## CityLaneGraph.Rule (NONE for graphs without signs) and neighbours in the same direction.
	var rule: int = 0
	var left: Lane = null
	var right: Lane = null
	## CityRoadNet node of a connector (-1), district, gates on the lane ([id, offset to wait at]).
	var node: int = -1
	var district: int = -1
	var gates: Array[Array] = []
	## Cars on this lane now.
	var cars: Array[Car] = []
	var pts: PackedVector3Array = PackedVector3Array()
	var cum: PackedFloat32Array = PackedFloat32Array()
	## Highest speed at every point of a bent lane (empty = straight).
	var bend_speed: PackedFloat32Array = PackedFloat32Array()
	## The lane as a curve (built when somebody asks; driving uses sample()).
	var curve: Curve3D:
		get:
			if _curve == null:
				_curve = Curve3D.new()
				_curve.bake_interval = 0.5
				for p: Vector3 in pts:
					_curve.add_point(p)
			return _curve
	var _curve: Curve3D = null

	func set_points(points: PackedVector3Array, side_accel: float) -> void:
		pts = points
		cum = PackedFloat32Array([0.0])
		for i: int in range(1, pts.size()):
			cum.append(cum[i - 1] + pts[i - 1].distance_to(pts[i]))
		length = cum[cum.size() - 1]
		if pts.size() < 3 or side_accel <= 0.0:
			return
		var bent: bool = false
		for k: int in pts.size():
			var v: float = INF
			if k > 0 and k < pts.size() - 1:
				var a: Vector3 = pts[k] - pts[k - 1]
				var b: Vector3 = pts[k + 1] - pts[k]
				var ang: float = absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)))
				if ang > 0.03:
					v = sqrt(side_accel * maxf((a.length() + b.length()) * 0.5 / ang, 3.0))
					bent = true
			bend_speed.append(v)
		if not bent:
			bend_speed = PackedFloat32Array()

	func segment_of(off: float) -> int:
		var n: int = pts.size() - 2
		if n <= 0:
			return 0
		return clampi(cum.bsearch(off, false) - 1, 0, n)

	## Point at [param off] metres; beyond the ends the lane goes straight on.
	func sample(off: float) -> Vector3:
		var i: int = segment_of(off)
		var d: float = cum[i + 1] - cum[i]
		return pts[i].lerp(pts[i + 1], (off - cum[i]) / d) if d > 0.0001 else pts[i]

	## Distance along the lane of its point nearest to [param p].
	func offset_of(p: Vector3) -> float:
		return CityLaneGraph.offset_on(pts, p)

	## Travel direction at [param off].
	func tangent(off: float) -> Vector3:
		var i: int = segment_of(off)
		return (pts[i + 1] - pts[i]).normalized()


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
	## Sideways from the lane centre (+ = right).
	var lateral: float = 0.0
	var pulling_over: bool = false
	var blocked_s: float = 0.0
	var honk_cooldown: float = 0.0
	var crime_cooldown: float = 0.0
	var body: AnimatableBody3D = null
	var base_color: Color = Color.WHITE
	var past_stop: bool = false
	## Vehicle type (VehicleCatalog) and, for a criminal car, its kind (CriminalCars).
	var type: StringName = &"sedan"
	var criminal_type: StringName = &""
	## Kind of the TrafficMix = TrafficVehicleKit model from far ("" = always its own node), paint now, the real vehicle's
	## half length, half width and height, distance between the axles.
	var model: StringName = &""
	var paint: Color = Color.WHITE
	var half_length: float = 2.3
	var half_width: float = 0.95
	var height: float = 1.45
	var wheelbase: float = 2.7
	## Rear axle (it follows the front one, so long vehicles swing round corners).
	var rear: Vector3 = Vector3.INF
	var speed_factor: float = 1.0
	var nervous: bool = false
	var panics: bool = false
	## Does not notice a siren until it is right behind him; how long he has heard one.
	var sleepy: bool = false
	var siren_notice_s: float = 0.0
	## Keeps this far to the side to get past a real vehicle, and how long it already waits behind one.
	var dodge: float = 0.0
	var behind_real_s: float = 0.0
	var did_stop: bool = false
	var wait_s: float = 0.0
	var stuck_s: float = 0.0
	var change_cooldown: float = 0.0
	var siren_passed: bool = false
	var last_siren_m: float = INF
	## Taxi, garbage and delivery stops; bus stops use the same clock.
	var halt_in_s: float = INF
	var halt_left_s: float = 0.0
	var halting: bool = false
	var route: BusRoutes.Route = null
	var route_i: int = 0
	var stops_done: int = 0
	var skipped_s: float = 0.0


@export var tuning: LifeTuning
## District index for the criminal-car count (0 = the South Quarter); DistrictLife keeps it on the player's district.
@export var district: int = 0
## When true, the car count follows the quality cap and cars spawn / despawn around the player.
@export var auto_spawn: bool = false
## Report positions and plates to CameraSystem (graph traffic with auto spawn only).
@export var feed_cameras: bool = true
## Wanted plates of criminal cars are also added to CameraSystem's wanted list.
@export var report_wanted_plates: bool = false
## Overrides the quality cap when >= 0 (tests, small scenes).
@export var max_cars_override: int = -1

## What drives when (null = plain cars and taxis up to the cap).
var mix: TrafficMix = null
## Bus lines on this graph (with a mix only).
var bus_routes: Array[BusRoutes.Route] = []
## Legacy: the light used by lanes added with add_lane().
var light: TrafficLight = null
var lanes: Array[Lane] = []
var cars: Array[Car] = []
## The player (police car or officer on foot). A node with is_siren_on() makes cars pull over.
var player: Node3D = null
## Extra obstacles cars brake for: a Callable returning PackedVector3Array (e.g. people on the road).
var obstacle_provider: Callable = Callable()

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
## Real vehicles that came from the street and are not the player's: freed when he is far away.
var loose: Array[DrivableVehicle] = []
var _real: Array[DrivableVehicle] = []
var _real_timer: float = 0.0
var _hazards: PackedVector3Array = PackedVector3Array()
var _sirens: PackedVector3Array = PackedVector3Array()
var _seeded: bool = false
var _renderer: TrafficRenderer = null
var _eye: Vector3 = Vector3.INF


func _ready() -> void:
	add_to_group(GROUP)
	if tuning == null:
		tuning = LifeTuning.get_default()
	if not _seeded:
		_rng.randomize()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Lanes and cars refer to each other; break the cycles so they are freed.
		for car: Car in cars:
			car.lane = null
			car.next_lane = null
		for lane: Lane in lanes:
			lane.next.clear()
			lane.yield_to.clear()
			lane.cars.clear()
			lane.left = null
			lane.right = null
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
	lane.set_points(PackedVector3Array([from_pos, to_pos]), 0.0)
	lane.axis = axis
	lane.stop_offset = stop_at
	lane.stop_margin = 1.0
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
	car.speed_factor = speed_factor
	car.max_speed = lane.speed_limit * speed_factor
	car.speed = car.max_speed * 0.5
	car.model_front_z = model_front_z
	car.gap_m = _t().car_min_gap_m
	car.plate = make_plate(_rng)
	add_child(node)
	car.node = node
	car.next_lane = _pick_next(lane, car)
	cars.append(car)
	lane.cars.append(car)
	_place(car)
	car_spawned.emit(car.id)
	return car


# --- lane graph --------------------------------------------------------------------------------------

## Builds the runtime lanes from [param graph]; [param lights][i] is the light of light index i.
func load_graph(graph: TrafficLaneGraph, lights: Array[TrafficLight]) -> void:
	var first: int = lanes.size()
	var city: CityLaneGraph = graph as CityLaneGraph
	var t: LifeTuning = _t()
	for i: int in graph.get_lane_count():
		var lane: Lane = Lane.new()
		lane.id = first + i
		lane.is_junction = graph.lane_junction[i]
		# Connectors carry one speed for the whole turn.
		lane.set_points(graph.lane_points[i], 0.0 if lane.is_junction else t.bend_side_accel_mps2)
		lane.axis = graph.lane_axis[i]
		lane.stop_offset = graph.lane_stop_offset[i]
		lane.stop_margin = t.stop_margin_m
		var li: int = graph.lane_light[i]
		lane.light = lights[li] if li >= 0 and li < lights.size() else null
		lane.speed_limit = graph.lane_speed_mps[i]
		if city != null:
			lane.rule = city.lane_rule[i]
			lane.node = city.lane_node[i]
			lane.district = city.lane_district[i]
			if not lane.is_junction:
				lane.gates = CityRoads.gates_on_lane(i)
		lanes.append(lane)
	for i: int in graph.get_lane_count():
		var lane: Lane = lanes[first + i]
		for n: int in graph.lane_next[i]:
			lane.next.append(lanes[first + n])
		for y: int in graph.lane_yield[i]:
			lane.yield_to.append(lanes[first + y])
		if city != null:
			lane.left = lanes[first + city.lane_left[i]] if city.lane_left[i] >= 0 else null
			lane.right = lanes[first + city.lane_right[i]] if city.lane_right[i] >= 0 else null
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
			if is_clear(lane, off, _t().spawn_clear_m):
				var car: Car = spawn_car(lane, off)
				car.speed = 0.0
	refresh_criminals(true)


## The preset's cap on cars around the player (Constants.QUALITY_TRAFFIC_CAP) or the override.
func get_cap() -> int:
	if max_cars_override >= 0:
		return max_cars_override
	return Constants.QUALITY_TRAFFIC_CAP[clampi(_quality(), Constants.QUALITY_LOW, Constants.QUALITY_HIGH)]


## Cars live inside this radius round the player (m).
func get_radius() -> float:
	if mix == null:
		return Constants.TRAFFIC_RADIUS_M
	return minf(_t().city_radius_by_quality[clampi(_quality(), 0, 2)], Constants.TRAFFIC_RADIUS_M)


## Number of cars wanted now: the cap, or with a mix the share of it that suits the hour, the district and the weather
## (never fewer than the criminal cars and a few honest ones).
func get_target_count() -> int:
	var cap: int = get_cap()
	if max_cars_override >= 0:
		return cap
	if mix == null:
		return mini(maxi(roundi(float(cap) * hour_factor(TimeWeather.hour)), get_criminal_target() + _t().night_civil_cars), cap)
	var n: int = roundi(float(cap) * mix.density(TimeWeather.hour, district, TimeWeather.get_weather()))
	return clampi(maxi(n, get_criminal_target() + mix.min_honest), 0, cap)


## Share of the cap at [param hour]: 1 in the rush hours (07:30-09:00, 16:30-18:30), two thirds by day.
static func hour_factor(hour: float) -> float:
	if (hour >= 7.5 and hour <= 9.0) or (hour >= 16.5 and hour <= 18.5):
		return 1.0
	if hour >= 23.0 or hour < 5.0:
		return 0.16
	if hour >= 20.5 or hour < 6.5:
		return 0.45
	return 0.67


## Spawns a traffic car on [param lane] at [param offset]: [param type] (VehicleCatalog), else with a mix a vehicle that
## suits the district and hour, else one of the catalog's.
func spawn_car(lane: Lane, offset: float, criminal: bool = false, type: StringName = &"") -> Car:
	var chosen: StringName = type
	if chosen == &"":
		chosen = _pick_type()
	var car: Car = _spawn_type(lane, offset, chosen)
	car.sleepy = _rng.randf() < _t().siren_unaware_chance
	if mix != null and not criminal:
		car.nervous = _rng.randf() < mix.nervous_chance and car.half_length < LONG_HALF_M
		car.panics = _rng.randf() < mix.panic_chance
		if car.nervous:
			car.speed_factor *= _t().nervous_speed_factor
			car.gap_m *= _t().nervous_gap_factor
	if criminal:
		set_criminal(car, true)
	return car


## A vehicle for the district and the hour. The mix says what kind; its types share it as the catalog has them there.
func _pick_type() -> StringName:
	if mix == null:
		return VehicleCatalog.pick_traffic_type(_rng, district, TimeWeather.hour)
	var extra: float = 0.0
	for id: StringName in EXTRA_TYPES:
		extra += VehicleCatalog.traffic_weight(VehicleCatalog.get_spec(id), district, TimeWeather.hour)
	if extra > 0.0 and _rng.randf() * VehicleCatalog.traffic_total(district, TimeWeather.hour) < extra:
		return _weighted(EXTRA_TYPES)
	return _type_of(mix.pick(_rng, district, TimeWeather.hour))


## The vehicle type for a kind of the mix here and now.
func _type_of(model: StringName) -> StringName:
	return _weighted(TYPES_OF_MODEL.get(model, [&"sedan"]))


func _weighted(types: Array) -> StringName:
	var total: float = 0.0
	for id: StringName in types:
		total += VehicleCatalog.traffic_weight(VehicleCatalog.get_spec(id), district, TimeWeather.hour)
	var roll: float = _rng.randf() * total
	for id: StringName in types:
		var w: float = VehicleCatalog.traffic_weight(VehicleCatalog.get_spec(id), district, TimeWeather.hour)
		roll -= w
		if w > 0.0 and roll <= 0.0:
			return id
	return types[0]


## The mix's kind of a vehicle type ("" = none: the vehicle is drawn by its own node at every distance).
static func model_of(type: StringName) -> StringName:
	if FAR_MODELS.has(type):
		return FAR_MODELS[type]
	for model: StringName in TYPES_OF_MODEL.keys():
		if (TYPES_OF_MODEL[model] as Array).has(type):
			return model
	return &""


## Spawns a vehicle of the kind [param model] (a key of TYPES_OF_MODEL).
func spawn_model(lane: Lane, offset: float, model: StringName) -> Car:
	return _spawn_type(lane, offset, _type_of(model))


func _spawn_type(lane: Lane, offset: float, type: StringName) -> Car:
	if _car_scene == null:
		_car_scene = load(CAR_SCENE_PATH) as PackedScene
	var node: TrafficCar = _car_scene.instantiate() as TrafficCar
	node.name = "Car%03d" % _next_id
	node.vehicle_type = type
	var factor: float = _rng.randf_range(0.85, 1.05)
	var model: StringName = model_of(type)
	if mix != null:
		factor *= mix.speed.get(model, 1.0)
		node.set_view_distance(_t().car_view_by_quality[clampi(_quality(), 0, 2)])
	var car: Car = add_car_node(lane, offset, node, factor, true)
	_fit(car, type)
	if mix != null and mix.halts.has(model):
		car.halt_in_s = mix.halts[model].x * _rng.randf_range(0.3, 1.2)
	return car


## Gives [param car] the vehicle [param type] with a paint of its palette, its size, people and plate.
func _fit(car: Car, type: StringName) -> void:
	var node: TrafficCar = car.node as TrafficCar
	if node == null:
		return
	var spec: VehicleSpec = VehicleCatalog.get_spec(type)
	car.type = type
	car.half_length = spec.length * 0.5
	car.half_width = spec.width * 0.5
	car.height = spec.height
	car.model = model_of(type)
	car.wheelbase = absf(spec.axle_z[0] - spec.axle_z[spec.axle_z.size() - 1]) if spec.axle_z.size() > 1 else 2.7
	car.rear = Vector3.INF
	car.base_color = spec.paint_a if spec.palette.is_empty() else spec.palette[_rng.randi_range(0, spec.palette.size() - 1)]
	car.paint = car.base_color
	node.set_vehicle_type(type, car.base_color)
	node.model.set_plate(car.plate)
	node.model.set_grime(_rng.randf_range(0.05, 0.5))
	var most: int = mini(spec.seat_count(), 4 if spec.kind == VehicleSpec.KIND_CAR else 2)
	if spec.kind == VehicleSpec.KIND_BUS:
		most = spec.seat_count()
	var people: int = 1
	for i: int in most - 1:
		if _rng.randf() < (0.55 if spec.kind == VehicleSpec.KIND_BUS else 0.3):
			people += 1
	node.set_people(people)
	_place(car)


## Puts a bus of [param route] on its lane number [param index] at [param offset].
func spawn_bus(route: BusRoutes.Route, index: int, offset: float) -> Car:
	var car: Car = spawn_model(lanes[route.lanes[index]], offset, &"bus")
	car.route = route
	car.route_i = index
	(car.node as TrafficCar).model.set_fleet_number(route.line)
	car.next_lane = _pick_next(car.lane, car)
	var offs: PackedFloat32Array = route.stops.get(route.lanes[index], PackedFloat32Array())
	for o: float in offs:
		if o < offset:
			car.stops_done += 1
	return car


## Buses in traffic now.
func get_bus_count() -> int:
	var n: int = 0
	for car: Car in cars:
		if car.route != null:
			n += 1
	return n


## Removes [param car] from the street (and from CameraSystem).
func despawn_car(car: Car) -> void:
	cars.erase(car)
	if car.lane != null:
		car.lane.cars.erase(car)
	if feed_cameras and _has_camera_system():
		CameraSystem.remove_vehicle(car.id)
	if is_instance_valid(car.node):
		car.node.queue_free()
	car_despawned.emit(car.id)


## The car with [param car_id] (null = gone).
func get_car(car_id: StringName) -> Car:
	for car: Car in cars:
		if car.id == car_id:
			return car
	return null


## The same by the name the chase code uses.
func find_car(car_id: StringName) -> Car:
	return get_car(car_id)


## The street car whose node (or collision body) is [param node], or null.
func find_car_of(node: Node) -> Car:
	for car: Car in cars:
		if car.node == node or (car.body != null and car.body == node):
			return car
	return null


## Unit direction [param car] drives in.
func get_car_forward(car: Car) -> Vector3:
	return _forward(car)


## The air horn: every car near [param at] moves over at once (also one that has frozen in the middle of the road).
func notify_air_horn(at: Vector3) -> void:
	for car: Car in cars:
		if car.node.position.distance_to(at) < _t().siren_react_range_m * AIR_HORN_SHARE:
			car.panics = false
			car.sleepy = false
			if not car.lane.is_junction and _player_siren_on():
				car.pulling_over = true


## Makes [param car] a criminal car of [param kind] (&"" = one that fits the district and the hour): its vehicle and
## people, faster or slower, closer, maybe a wanted plate and signs a good policeman sees - or a normal one again.
func set_criminal(car: Car, value: bool, kind: StringName = &"") -> void:
	if car.criminal == value:
		return
	car.criminal = value
	var t: LifeTuning = _t()
	var node: TrafficCar = car.node as TrafficCar
	if value:
		car.criminal_type = kind if kind != &"" else CriminalCars.pick(_rng, district, TimeWeather.is_night)
		var row: Dictionary = CriminalCars.get_type(car.criminal_type)
		car.speed_factor = float(row["speed"])
		car.max_speed = car.lane.speed_limit * car.speed_factor
		car.gap_m = t.car_min_gap_m * (t.criminal_gap_factor if car.speed_factor > 1.0 else 1.0)
		car.halt_in_s = INF
		car.nervous = false
		car.wanted = _rng.randf() < t.criminal_wanted_plate_chance
		if node != null:
			_fit(car, CriminalCars.pick_vehicle(_rng, car.criminal_type))
			if car.criminal_type != CriminalCars.COUNTERFEIT and _rng.randf() < 0.7:
				_paint(car, t.criminal_paints[_rng.randi_range(0, t.criminal_paints.size() - 1)])
			var span: Array = row["people"]
			node.set_people(_rng.randi_range(int(span[0]), int(span[1])), VehicleModel.Who.CRIMINAL)
			_put_signs(node.model)
		if car.wanted and report_wanted_plates and _has_camera_system():
			CameraSystem.add_wanted_plate(car.plate)
	else:
		car.speed_factor = _rng.randf_range(0.85, 1.05)
		car.max_speed = car.lane.speed_limit * car.speed_factor
		car.gap_m = t.car_min_gap_m
		car.wanted = false
		car.run_red = false
		car.criminal_type = &""
		if node != null:
			_fit(car, _type_of(&"sedan") if mix != null else VehicleCatalog.pick_traffic_type(_rng, district, TimeWeather.hour))
			node.model.set_window_tint(0.0)
			node.model.set_plate_dirt(0.0)
			node.model.set_broken_lamps(0)


func _put_signs(model: VehicleModel) -> void:
	var chances: Dictionary[StringName, float] = CriminalCars.SIGN_CHANCES
	model.set_window_tint(0.85 if _rng.randf() < chances[&"tint"] else 0.25)
	model.set_plate_dirt(0.8 if _rng.randf() < chances[&"dirty_plate"] else 0.0)
	if _rng.randf() < chances[&"broken_lamp"]:
		model.set_broken_lamps([VehicleModel.HEAD_LEFT, VehicleModel.HEAD_RIGHT, VehicleModel.TAIL_LEFT, VehicleModel.TAIL_RIGHT][_rng.randi_range(0, 3)])


static func _paint(car: Car, color: Color) -> void:
	car.paint = color
	if car.node.has_method(&"set_paint_color"):
		car.node.call(&"set_paint_color", color)


## Criminal cars wanted for [param crime] (CLAUDE.md §7.3: ceil(crime x 0.08) by day, x 0.12 by night,
## never more than half the traffic cap, none at 0). Same formula as CrimeSystem.
static func compute_criminal_target(crime: float, is_night: bool, quality_level: int) -> int:
	if crime <= 0.0:
		return 0
	var factor: float = 0.12 if is_night else 0.08
	var cap: int = Constants.QUALITY_TRAFFIC_CAP[clampi(quality_level, Constants.QUALITY_LOW, Constants.QUALITY_HIGH)]
	var half: int = floori(float(cap) * Constants.CRIMINAL_CARS_MAX_FRACTION)
	return mini(ceili(crime * factor), half)


## Criminal cars wanted now (CrimeSystem for [member district], day / night, quality), at most half the traffic cap.
func get_criminal_target() -> int:
	var n: int = CrimeSystem.get_criminal_car_count(district, TimeWeather.is_night, _quality())
	return mini(n, floori(float(get_cap()) * Constants.CRIMINAL_CARS_MAX_FRACTION))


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
		if not force and player != null and (car.node.position.distance_to(ppos) < _t().physics_radius_m \
				or player_can_see(car.node.position, ppos, _t().recolour_view_m)):
			continue
		if current < target and not car.criminal and car.route == null:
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


## A plate of the city, "482-ק17" (VehicleDecals draws it).
static func make_plate(rng: RandomNumberGenerator) -> String:
	return VehicleDecals.make_plate(rng)


## Turns [param car] into a physical vehicle with its driver at the wheel: same type, paint, plate, people and
## speed. It drives on like before until it gets another order. The caller may keep it; others are freed when the
## player is far away (loose).
func take_over(car: Car, profile: DriverProfile = null) -> DrivableVehicle:
	if not is_instance_valid(car.node):
		return null
	var node: TrafficCar = car.node as TrafficCar
	var vehicle: DrivableVehicle = DrivableVehicle.create(car.type, true)
	vehicle.name = String(car.id).to_pascal_case()
	vehicle.vehicle_id = car.id
	vehicle.plate = car.plate
	var holder: Node = get_parent() if get_parent() != null else self
	holder.add_child(vehicle)
	vehicle.global_transform = car.node.global_transform.translated(Vector3.UP * 0.03)
	vehicle.linear_velocity = _forward(car) * car.speed
	vehicle.rail_speed = car.speed
	if node != null:
		var old: VehicleModel = node.model
		vehicle.model.set_paint(old.paint_a, old.paint_b)
		vehicle.model.set_people_seed(int(old.people.w))
		vehicle.model.set_window_tint(old.extra.x)
		vehicle.model.set_plate_dirt(old.extra.y)
		vehicle.damage.broken_lamps = old.get_broken_lamps()
		vehicle.model.set_broken_lamps(old.get_broken_lamps())
		vehicle.model.set_grime(old.wheels.z)
		for i: int in vehicle.spec.seat_count():
			if old.is_seat_shown(i):
				vehicle.seat_person(null, old.get_seat_who(i), vehicle.spec.prisoner_seats.has(i), i)
	vehicle.set_meta(&"criminal_type", car.criminal_type)
	vehicle.set_meta(&"wanted", car.wanted)
	var style: StringName = DriverProfile.CIVILIAN
	if car.criminal_type != &"":
		style = CriminalCars.get_type(car.criminal_type)["driver"]
	elif vehicle.spec.kind == VehicleSpec.KIND_HEAVY or vehicle.spec.kind == VehicleSpec.KIND_BUS:
		style = DriverProfile.HEAVY
	var driver: RoadDriver = RoadDriver.hire(vehicle, profile if profile != null else DriverProfile.make(style))
	driver.lateral = car.lateral
	driver.patrol()
	cars.erase(car)
	car.lane.cars.erase(car)
	loose.append(vehicle)
	_real.append(vehicle)
	if feed_cameras and _has_camera_system():
		CameraSystem.remove_vehicle(car.id)
	car.node.queue_free()
	car_taken_over.emit(car, vehicle)
	return vehicle


## Puts a real vehicle that drives normally again back under this manager's care (freed when far).
func let_go(vehicle: DrivableVehicle) -> void:
	if not loose.has(vehicle):
		loose.append(vehicle)


## Keeps a real vehicle for a mission or the garage: the manager forgets it.
func keep(vehicle: DrivableVehicle) -> void:
	loose.erase(vehicle)


## Frees the loose real vehicles the player left behind.
func _sweep_loose(ppos: Vector3) -> void:
	for vehicle: DrivableVehicle in loose.duplicate():
		if not is_instance_valid(vehicle):
			loose.erase(vehicle)
			continue
		if player == vehicle or vehicle.is_controlled():
			continue
		if vehicle.global_position.distance_to(ppos) > LOOSE_KEEP_M:
			loose.erase(vehicle)
			vehicle.queue_free()


## A real vehicle about to hit a street car: the street car becomes real, so the crash is one.
func _meet_real_vehicles(car: Car, pos: Vector3) -> bool:
	for vehicle: DrivableVehicle in _real:
		if not is_instance_valid(vehicle) or not vehicle.simulated or not vehicle.is_inside_tree():
			continue
		var rel: Vector3 = vehicle.global_position - pos
		if rel.length_squared() > TAKE_OVER_RANGE_M * TAKE_OVER_RANGE_M:
			continue
		var fwd: Vector3 = _forward(car)
		var right: Vector3 = fwd.cross(Vector3.UP)
		var closing: Vector3 = vehicle.linear_velocity - fwd * car.speed
		if closing.length() < TAKE_OVER_MIN_CLOSING:
			continue
		var soon: Vector3 = rel + closing * TAKE_OVER_S
		var reach: float = vehicle.spec.length * 0.5
		var turned: float = absf(vehicle.global_basis.z.dot(right))
		var along: float = car.half_length + lerpf(reach, vehicle.spec.width * 0.5, turned)
		var across: float = car.half_width + lerpf(vehicle.spec.width * 0.5, reach, turned)
		# The path between now and then crosses the box.
		for k: int in 4:
			var at: Vector3 = rel.lerp(soon, float(k) / 3.0)
			if absf(at.dot(fwd)) < along and absf(at.dot(right)) < across:
				take_over(car)
				return true
	return false


# --- simulation --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	step(delta)
	if mix != null:
		draw_cars()


## Advances traffic by [param delta] seconds (called every physics frame; tests call it directly).
func step(delta: float) -> void:
	var t: LifeTuning = _t()
	_obstacles = PackedVector3Array()
	if obstacle_provider.is_valid():
		_obstacles = obstacle_provider.call()
	_sirens = PackedVector3Array()
	if _player_siren_on():
		_sirens.append(_player_pos())
	if is_inside_tree():
		for group: StringName in OBSTACLE_GROUPS:
			for n: Node in get_tree().get_nodes_in_group(group):
				if n != player and n is Node3D and not n is DrivableVehicle and not _obstacles.has((n as Node3D).global_position):
					_obstacles.append((n as Node3D).global_position)
		for n2: Node in get_tree().get_nodes_in_group(GROUP_SIREN):
			if n2 != player and n2 is Node3D and n2.has_method(&"is_siren_on") and n2.call(&"is_siren_on") == true:
				_sirens.append((n2 as Node3D).global_position)
	var ppos: Vector3 = _player_pos()
	_look_for_real_vehicles(delta, ppos)
	for car: Car in cars.duplicate():
		# Far away in the city a car thinks every third step.
		var d: float = delta
		if mix != null and player != null and car.node.position.distance_squared_to(ppos) > t.far_think_m * t.far_think_m:
			car.skipped_s += delta
			if car.skipped_s < t.far_think_s:
				continue
			d = car.skipped_s
			car.skipped_s = 0.0
		_step_car(car, d, ppos)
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


## Real vehicles, hazards on the road and sirens that are not the player's.
func _look_for_real_vehicles(delta: float, ppos: Vector3) -> void:
	_real_timer -= delta
	if _real_timer <= 0.0 and is_inside_tree():
		_real_timer = REAL_REFRESH_S
		_real.clear()
		for node: Node in get_tree().get_nodes_in_group(DrivableVehicle.GROUP):
			if node is DrivableVehicle:
				_real.append(node as DrivableVehicle)
		_hazards.clear()
		for node: Node in get_tree().get_nodes_in_group(GROUP_HAZARDS):
			if node is Node3D:
				_hazards.append((node as Node3D).global_position)
		_sweep_loose(ppos)
	for vehicle: DrivableVehicle in _real:
		if is_instance_valid(vehicle) and vehicle != player and vehicle.is_inside_tree() and vehicle.is_siren_on():
			_sirens.append(vehicle.global_position)


func _step_car(car: Car, delta: float, ppos: Vector3) -> void:
	var t: LifeTuning = _t()
	car.honk_cooldown = maxf(0.0, car.honk_cooldown - delta)
	car.crime_cooldown = maxf(0.0, car.crime_cooldown - delta)
	car.change_cooldown = maxf(0.0, car.change_cooldown - delta)
	var pos: Vector3 = car.node.position
	var dist_player: float = pos.distance_to(ppos) if player != null else INF
	if dist_player < t.physics_radius_m and _meet_real_vehicles(car, pos):
		return
	_hear_siren(car, delta, pos)
	var limit: float = _distance_limit(car, delta)
	var player_limit: float = INF
	if player != null and dist_player < t.obstacle_look_ahead_m + 5.0 and not _player_siren_on():
		player_limit = _obstacle_distance(car, ppos) - t.obstacle_gap_m - (car.half_length - CAR_LENGTH_M * 0.5)
	for o: Vector3 in _obstacles:
		limit = minf(limit, _obstacle_distance(car, o) - t.pedestrian_gap_m - (car.half_length - CAR_LENGTH_M * 0.5))
	limit = minf(limit, player_limit)
	var real_limit: float = _real_limit(car, pos, _player_siren_on())
	limit = minf(limit, real_limit)
	limit = minf(limit, _halts(car, delta))
	# Sideways: to the right for a siren or a stop at the curb, back to the lane centre otherwise.
	var lateral_target: float = 0.0
	if car.pulling_over and not car.panics:
		# In a queue he only moves over half a metre; heavy vehicles just slow down.
		lateral_target = t.pull_over_offset_m if car.speed > 0.6 or car.lateral > 0.55 else 0.5
		if car.half_length > LONG_HALF_M:
			lateral_target = 0.5
	elif car.dodge != 0.0:
		lateral_target = car.dodge
	elif car.halting:
		lateral_target = t.halt_offset_m
	elif not _sirens.is_empty() and car.speed < 0.5 and car.wait_s > 0.0:
		lateral_target = t.red_gap_shift_m
	if car.speed > 0.3 or absf(lateral_target) > 0.0:
		car.lateral = move_toward(car.lateral, lateral_target, t.pull_over_rate_mps * (_siren_haste() if car.pulling_over else 1.0) * delta)
	var target_speed: float = car.max_speed
	if car.dodge != 0.0:
		target_speed = minf(target_speed, t.pass_speed_mps)
	if car.pulling_over:
		if car.half_length > LONG_HALF_M and not car.panics:
			target_speed = minf(target_speed, 2.5)
		else:
			target_speed = 0.0 if car.panics or absf(car.lateral - t.pull_over_offset_m) < 0.05 else minf(target_speed, 3.0)
	target_speed = minf(target_speed, _bend_limit(car))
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
	_signal_turn(car)
	car.behind_real_s = car.behind_real_s + delta if real_limit < 2.0 and car.speed < 0.3 else 0.0
	if car.behind_real_s > t.stuck_gone_s and auto_spawn and not player_can_see(pos, ppos, dist_player + 1.0):
		despawn_car(car)
		return
	# Honk when the player car (or a car somebody left on the road) blocks the way.
	if (player_limit < t.honk_block_distance_m or real_limit < 1.0) and car.speed < 0.5:
		car.blocked_s += delta
		if car.blocked_s > t.honk_after_blocked_s * (0.5 if car.model == &"taxi" else 1.0) and car.honk_cooldown <= 0.0:
			_honk(car)
	else:
		car.blocked_s = 0.0
	car.stuck_s = car.stuck_s + delta if car.speed < 0.2 else 0.0
	var old_offset: float = car.offset
	car.offset += car.speed * delta
	_check_crimes(car, old_offset, ppos)
	if car.offset > car.lane.length:
		if car.lane.wrap:
			car.offset -= car.lane.length
			car.past_stop = false
			car.rear = Vector3.INF
		elif car.next_lane != null:
			car.offset -= car.lane.length
			_enter(car, car.next_lane)
		else:
			despawn_car(car)
			return
	_place(car)
	if car.node.visible and dist_player < t.physics_radius_m * 1.5 and car.node is TrafficCar:
		var road_turn: float = 0.0
		if car.lane.is_junction:
			road_turn = clampf(_forward(car).signed_angle_to(_flat(car.lane.tangent(car.lane.length)), Vector3.UP), -0.55, 0.55)
		(car.node as TrafficCar).roll(car.speed * delta, road_turn)
	_update_body(car, dist_player)


## Moves [param car] on to [param lane] (the next one in its way).
func _enter(car: Car, lane: Lane) -> void:
	var t: LifeTuning = _t()
	car.lane.cars.erase(car)
	car.lane = lane
	lane.cars.append(car)
	if car.route != null:
		car.route_i = (car.route_i + 1) % car.route.lanes.size()
		car.stops_done = 0
	car.next_lane = _pick_next(lane, car)
	car.past_stop = false
	car.did_stop = false
	car.wait_s = 0.0
	car.max_speed = lane.speed_limit * car.speed_factor
	if car.criminal:
		var chance: float = float(CriminalCars.get_type(car.criminal_type)["red"]) * (1.0 if TimeWeather.is_night else 0.5)
		car.run_red = _rng.randf() < chance
		# Criminals only slow down at a stop sign.
		car.did_stop = _rng.randf() < t.criminal_rolling_stop_chance
	elif mix == null:
		car.max_speed = lane.speed_limit * _rng.randf_range(0.85, 1.05)


## The nearest siren (partE 6.3): heard 80 m away (the hi-lo 96 m), drivers in front of it pull over to the right within a
## second or two and go on once it has passed; one in ten does not notice until the air horn or until it is right behind him.
func _hear_siren(car: Car, delta: float, pos: Vector3) -> void:
	var t: LifeTuning = _t()
	if player == null and _sirens.is_empty():
		return
	var near: float = INF
	var at: Vector3 = Vector3.ZERO
	for s: Vector3 in _sirens:
		var d: float = s.distance_to(pos)
		if d < near:
			near = d
			at = s
	var hearing: float = t.siren_react_range_m * (t.siren_hilo_range_factor if _siren_tone() == DrivableVehicle.SirenTone.HI_LO else 1.0)
	if near == INF or near > hearing + t.siren_release_margin_m:
		car.pulling_over = false
		car.siren_passed = false
		car.siren_notice_s = 0.0
		car.last_siren_m = INF
		return
	# Once it has driven past and moves away, everybody goes on.
	if near > car.last_siren_m + 0.02 and (at - pos).dot(_forward(car)) > t.siren_passed_m:
		car.siren_passed = true
	car.last_siren_m = near
	if car.siren_passed:
		car.pulling_over = false
	elif near < hearing and not car.lane.is_junction:
		var behind: bool = (at - pos).dot(_forward(car)) < 12.0
		if not behind and near > hearing * 0.6:
			return
		car.siren_notice_s += delta * _siren_haste()
		if car.siren_notice_s >= t.siren_notice_s and (not car.sleepy or near < t.siren_unaware_range_m):
			car.pulling_over = true


## The yelp clears the road faster (partD).
func _siren_haste() -> float:
	return _t().siren_yelp_factor if _siren_tone() == DrivableVehicle.SirenTone.YELP else 1.0


func _siren_tone() -> int:
	return int(player.call(&"get_siren_tone")) if player != null and player.has_method(&"get_siren_tone") else 0


## Highest speed now so that the bends ahead (and the turn at the end of the lane) are taken slowly enough.
func _bend_limit(car: Car) -> float:
	var t: LifeTuning = _t()
	var out: float = INF
	var look: float = car.speed * car.speed / t.car_brake_mps2 + 6.0
	if not car.lane.bend_speed.is_empty():
		var i: int = car.lane.segment_of(car.offset)
		while i < car.lane.cum.size():
			var ahead: float = car.lane.cum[i] - car.offset
			if ahead > look:
				break
			var v: float = car.lane.bend_speed[i]
			if v < INF:
				out = minf(out, sqrt(v * v + t.car_brake_mps2 * maxf(ahead, 0.0)))
			i += 1
	if car.next_lane != null and not car.lane.wrap:
		var left: float = car.lane.length - car.offset
		if left < look:
			var v2: float = car.next_lane.speed_limit * minf(car.speed_factor, 1.2)
			out = minf(out, sqrt(v2 * v2 + t.car_brake_mps2 * maxf(left, 0.0)))
	return out


## Taxi, garbage, delivery and bus stops: free distance to the place to stand at (INF = none now).
func _halts(car: Car, delta: float) -> float:
	var t: LifeTuning = _t()
	if car.halt_left_s > 0.0:
		car.halt_left_s -= delta
		if car.halt_left_s <= 0.0:
			car.halting = false
			if car.route != null:
				car.stops_done += 1
			elif mix != null and mix.halts.has(car.model):
				car.halt_in_s = mix.halts[car.model].x * _rng.randf_range(0.7, 1.3)
		return 0.0
	if car.route != null:
		var offs: PackedFloat32Array = car.route.stops.get(car.lane.id, PackedFloat32Array())
		if car.stops_done >= offs.size():
			return INF
		var d: float = offs[car.stops_done] - car.offset
		if d < -3.0:
			car.stops_done += 1
			return INF
		car.halting = d < 22.0
		if d < 1.0 and car.speed < 0.4:
			car.halt_left_s = BusLines.STOP_SECONDS
			bus_stopped.emit(car.id, car.route.line, car.node.position)
			return 0.0
		return maxf(d, 0.0)
	if car.halt_in_s == INF:
		return INF
	car.halt_in_s -= delta
	if car.halt_in_s > 0.0 or car.lane.is_junction or car.lane.right != null:
		return INF
	var room: float = car.lane.length - car.offset
	if not car.halting and room < t.halt_room_m:
		return INF
	car.halting = true
	if absf(car.lateral - t.halt_offset_m) < 0.1 and car.speed < 0.4:
		car.halt_left_s = mix.halts[car.model].y * _rng.randf_range(0.8, 1.2)
		return 0.0
	return 3.0 if absf(car.lateral - t.halt_offset_m) > 0.1 else 0.0


## Free distance in front of [param car]: to the car ahead (this lane and the next two), to a red stop
## line, a stop sign, a closed gate, and to a junction it must give way at.
func _distance_limit(car: Car, delta: float) -> float:
	var t: LifeTuning = _t()
	var limit: float = INF
	var lane: Lane = car.lane
	var next: Lane = car.next_lane
	var after_next: Lane = next.next[0] if next != null and next.next.size() == 1 else null
	var gap: float = car.gap_m + car.half_length - CAR_LENGTH_M
	var ahead: Car = null
	for other: Car in lane.cars:
		if other == car:
			continue
		var d: float = other.offset - car.offset
		if d < 0.0 or (d == 0.0 and other.id < car.id):
			if not lane.wrap:
				continue
			d += lane.length
		d -= gap + other.half_length
		if d < limit:
			limit = d
			ahead = other
	var remaining: float = lane.length - car.offset
	if next != null:
		for other2: Car in next.cars:
			if other2 != car:
				limit = minf(limit, remaining + other2.offset - gap - other2.half_length)
	if after_next != null:
		for other3: Car in after_next.cars:
			if other3 == car:
				continue
			var d3: float = remaining + next.length + other3.offset - gap - other3.half_length
			limit = minf(limit, d3)
	if ahead != null and car.change_cooldown <= 0.0:
		_consider_lane_change(car, ahead, limit)
	if car.route != null:
		_follow_route_lane(car, remaining)
	for g: Array in lane.gates:
		var wait_at: float = float(g[1]) - (car.half_length - CAR_LENGTH_M * 0.5) - car.offset
		if wait_at > -2.0 and CityRoads.is_gate_closed(g[0]):
			limit = minf(limit, maxf(wait_at, 0.0))
	var lane_light: TrafficLight = lane.light
	if lane_light == null and lane.wrap:
		lane_light = light
	var margin: float = lane.stop_margin + car.half_length - CAR_LENGTH_M * 0.5 if not lane.wrap else lane.stop_margin
	var held: bool = false
	if lane.stop_offset >= 0.0 and not car.past_stop:
		var to_stop: float = lane.stop_offset - margin - car.offset
		if to_stop > -0.5:
			if lane_light != null and lane_light.is_flashing():
				# The side street stops, looks and goes; the main road drives on.
				if lane.axis != lane_light.get_main_axis():
					held = not _stopped_at(car, to_stop) or (to_stop < 1.5 and _junction_busy(car, lane_light))
			elif lane_light != null:
				var state: int = lane_light.get_state(lane.axis)
				held = state == TrafficLight.LightState.RED
				if state == TrafficLight.LightState.YELLOW and not car.criminal:
					held = to_stop > t.yellow_commit_m * (car.speed / maxf(lane.speed_limit, 1.0) + 0.2)
				if held and car.run_red and car.criminal:
					held = false
			elif lane.rule == CityLaneGraph.Rule.STOP:
				held = not _stopped_at(car, to_stop)
			if held:
				limit = minf(limit, maxf(to_stop, 0.0))
	# Give way before entering a lane that yields, and do not drive into a junction that is full behind.
	if next != null and not held:
		var edge: float = margin if lane.stop_offset >= 0.0 else 1.0
		var check: float = maxf(t.yield_check_m, car.speed * car.speed / (2.0 * t.car_brake_mps2) + 6.0)
		if remaining < check:
			if not next.yield_to.is_empty() and _must_yield(next, car):
				held = true
				limit = minf(limit, maxf(remaining - edge, 0.0))
			elif next.is_junction and after_next != null and remaining > edge - 0.5 and _exit_full(car, after_next):
				limit = minf(limit, maxf(remaining - edge, 0.0))
	car.wait_s = car.wait_s + delta if held and car.speed < 0.6 else (0.0 if not held else car.wait_s)
	return limit


## A stop sign: true once the car has stood still at the line.
func _stopped_at(car: Car, to_stop: float) -> bool:
	if not car.did_stop and to_stop < 1.2 and car.speed < 0.35:
		car.did_stop = true
	return car.did_stop


## Whether the lane behind the junction has no room for [param car].
func _exit_full(car: Car, exit: Lane) -> bool:
	if exit.length < car.half_length * 2.0 + 8.0:
		return false
	for other: Car in exit.cars:
		if other.speed < 1.5 and other.offset - other.half_length < car.half_length * 2.0 + 2.0:
			return true
	return false


## At a blinking light: somebody on the main road is close to or inside the junction.
func _junction_busy(car: Car, at: TrafficLight) -> bool:
	for other: Car in cars:
		if other == car:
			continue
		if other.lane.is_junction:
			if car.next_lane != null and other.lane.node == car.next_lane.node:
				return true
		elif other.lane.light == at and other.lane.axis != car.lane.axis and other.speed > 1.0 \
				and other.lane.length - other.offset < other.speed * _t().yield_time_s:
			return true
	return false


func _must_yield(lane: Lane, me: Car) -> bool:
	var t: LifeTuning = _t()
	# The longer somebody has waited, the smaller the gap that is good enough.
	var gap_s: float = t.yield_time_s
	if me.wait_s > t.yield_patience_s * 2.0:
		gap_s *= 0.3
	elif me.wait_s > t.yield_patience_s:
		gap_s *= 0.5
	for from: Lane in lane.yield_to:
		for other: Car in from.cars:
			if other == me:
				continue
			if from.is_junction:
				return true
			var remaining: float = from.length - other.offset
			# Another way than across ours, or held by its own sign.
			if other.next_lane != null and other.next_lane.is_junction and not lane.yield_to.has(other.next_lane):
				continue
			if other.speed > 1.0 and remaining < maxf(other.speed * gap_s, 6.0):
				return true
			if other.speed > 0.2 and remaining < 5.0:
				return true
	return false


# --- lanes side by side --------------------------------------------------------------------------------

## Overtakes a slow, halted or pulled-over car when there is a free lane beside it.
func _consider_lane_change(car: Car, ahead: Car, gap: float) -> void:
	if car.lane.left == null and car.lane.right == null or car.route != null or car.pulling_over or car.halting:
		return
	var t: LifeTuning = _t()
	var slow: bool = ahead.halt_left_s > 0.0 or ahead.halting or ahead.pulling_over
	if not slow and car.nervous:
		slow = gap < t.nervous_overtake_gap_m and ahead.max_speed < car.max_speed * 0.97 and ahead.speed > 2.0
	if slow and gap < t.overtake_gap_m:
		if not change_lane(car, car.lane.left):
			change_lane(car, car.lane.right)


## Moves [param car] into the lane [param to] beside its own when there is room; it slides over while driving.
func change_lane(car: Car, to: Lane, force: bool = false) -> bool:
	var t: LifeTuning = _t()
	if to == null:
		return false
	# The place beside the car on the other lane (it may start later or end earlier).
	var here: Vector3 = car.lane.sample(car.offset)
	var off: float = to.offset_of(here)
	if not force:
		if absf((to.sample(off) - here).dot(car.lane.tangent(car.offset))) > 1.5:
			return false
		if car.offset < 5.0 or car.lane.length - car.offset < t.lane_change_room_m:
			return false
		for other: Car in to.cars:
			var d: float = other.offset - off
			var room: float = car.half_length + other.half_length + 3.0
			if d > -room - maxf(other.speed - car.speed, 0.0) * 1.5 and d < room + 2.0:
				return false
	var side: float = (here - to.sample(off)).dot(to.tangent(off).cross(Vector3.UP).normalized())
	car.lane.cars.erase(car)
	car.lane = to
	to.cars.append(car)
	car.offset = off
	car.lateral += side
	car.next_lane = _pick_next(to, car)
	car.change_cooldown = t.lane_change_cooldown_s
	return true


## A bus whose line goes on from the lane beside this one changes over in time.
func _follow_route_lane(car: Car, remaining: float) -> void:
	var r: BusRoutes.Route = car.route
	var next_id: int = r.lanes[(car.route_i + 1) % r.lanes.size()]
	var to: Lane = null
	if car.lane.left != null and car.lane.left.id == next_id:
		to = car.lane.left
	elif car.lane.right != null and car.lane.right.id == next_id:
		to = car.lane.right
	if to == null:
		return
	var due: int = (r.stops.get(car.lane.id, PackedFloat32Array()) as PackedFloat32Array).size()
	if car.stops_done < due and remaining > 30.0:
		return
	if change_lane(car, to, remaining < 18.0):
		car.route_i = (car.route_i + 1) % r.lanes.size()
		car.stops_done = 0
		for o: float in (r.stops.get(to.id, PackedFloat32Array()) as PackedFloat32Array):
			if o < car.offset:
				car.stops_done += 1
		car.next_lane = _pick_next(to, car)


func _pick_next(lane: Lane, car: Car = null) -> Lane:
	if lane.next.is_empty():
		return null
	if car != null and car.route != null:
		var want: int = car.route.lanes[(car.route_i + 1) % car.route.lanes.size()]
		for n: Lane in lane.next:
			if n.id == want:
				return n
	# No U-turns while there is another way.
	return lane.next[_rng.randi_range(0, lane.next.size() - 1)]


# --- what is in the way --------------------------------------------------------------------------------

## Distance along [param car]'s heading to [param point] when it is inside the cone in front.
func _obstacle_distance(car: Car, point: Vector3) -> float:
	var t: LifeTuning = _t()
	var rel: Vector3 = point - car.node.position
	if absf(rel.y) > t.obstacle_height_m or rel.length_squared() > t.obstacle_look_ahead_m * t.obstacle_look_ahead_m * 1.2:
		return INF
	var fwd: Vector3 = _forward(car)
	rel.y = 0.0
	var along: float = rel.dot(fwd)
	if along <= 0.0 or along > t.obstacle_look_ahead_m:
		return INF
	var side: float = (rel - fwd * along).length()
	if side > t.obstacle_half_width_m:
		return INF
	return along


## Free road up to the next real vehicle (a roadblock, a stopped car, somebody driving in front) or hazard on the
## lane. One that stands at the side is passed slowly on its left when there is room without leaving the lane much.
func _real_limit(car: Car, pos: Vector3, siren: bool) -> float:
	var t: LifeTuning = _t()
	var limit: float = INF
	car.dodge = 0.0
	if _real.is_empty() and _hazards.is_empty():
		return limit
	var fwd: Vector3 = _forward(car)
	var right: Vector3 = fwd.cross(Vector3.UP)
	var sight: float = t.obstacle_look_ahead_m + car.half_length
	for vehicle: DrivableVehicle in _real:
		if not is_instance_valid(vehicle) or not vehicle.is_inside_tree():
			continue
		var rel: Vector3 = vehicle.global_position - pos
		if rel.length_squared() > sight * sight * 1.4 or absf(rel.y) > t.obstacle_height_m:
			continue
		if vehicle == player and siren and vehicle.linear_velocity.length_squared() > 1.0:
			continue
		var along: float = rel.dot(fwd)
		var turned: float = absf(vehicle.global_basis.z.dot(right))
		var reach: float = lerpf(vehicle.spec.length, vehicle.spec.width, turned) * 0.5
		var across: float = lerpf(vehicle.spec.width, vehicle.spec.length, turned) * 0.5
		var gap: float = along - reach - car.half_length
		if along <= 0.0 and gap < -(car.half_length * 2.0 + reach * 2.0) or gap > sight:
			continue
		# Its place across the lane, measured from the lane's middle.
		var side: float = rel.dot(right) + car.lateral
		var need: float = across + car.half_width + t.pass_clearance_m
		if absf(side) >= need:
			continue
		var ahead_speed: float = vehicle.get_velocity().dot(fwd)
		var pass_at: float = side - need
		if side > 0.0 and pass_at > -t.pass_left_m and absf(ahead_speed) < 1.5:
			car.dodge = minf(car.dodge, pass_at)
			# Beside it already, or far enough over: go on.
			if along < reach or car.lateral <= pass_at + 0.12:
				continue
		if along <= 0.0:
			continue
		var room: float = gap - t.real_gap_m
		if ahead_speed > 0.0:
			room += ahead_speed * ahead_speed / (2.0 * t.car_brake_mps2)
		limit = minf(limit, room)
	for point: Vector3 in _hazards:
		var rel: Vector3 = point - pos
		var along: float = rel.dot(fwd)
		if along > 0.0 and along < sight and absf(rel.dot(right)) < HAZARD_HALF_WIDTH_M and absf(rel.y) < t.obstacle_height_m:
			limit = minf(limit, along - car.half_length - t.real_gap_m)
	return limit


## Indicators before a turn, hazard lights while he stands at the side.
func _signal_turn(car: Car) -> void:
	var node: TrafficCar = car.node as TrafficCar
	if node == null:
		return
	var state: int = 0
	if car.halting or car.halt_left_s > 0.0:
		state = 3
	elif car.pulling_over:
		state = 2
	elif car.next_lane != null and car.next_lane.is_junction and car.lane.length - car.offset < 28.0:
		var turn: float = _forward(car).signed_angle_to(_flat(car.next_lane.tangent(car.next_lane.length)), Vector3.UP)
		if absf(turn) > 0.6:
			state = 1 if turn > 0.0 else 2
	elif car.lane.is_junction:
		var turn: float = _flat(car.lane.tangent(0.0)).signed_angle_to(_flat(car.lane.tangent(car.lane.length)), Vector3.UP)
		if absf(turn) > 0.6:
			state = 1 if turn > 0.0 else 2
	node.set_indicator(state)


func _forward(car: Car) -> Vector3:
	return _flat(car.lane.tangent(car.offset))


## [param v] on the ground plane, length 1.
static func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.FORWARD


func _check_crimes(car: Car, old_offset: float, ppos: Vector3) -> void:
	if not car.criminal:
		return
	var t: LifeTuning = _t()
	var crime: StringName = &""
	var lane_light: TrafficLight = car.lane.light
	if lane_light != null and car.lane.stop_offset >= 0.0 and not car.past_stop:
		var line: float = car.lane.stop_offset - car.lane.stop_margin - (car.half_length - CAR_LENGTH_M * 0.5) + 0.5
		if old_offset < line and car.offset >= line:
			car.past_stop = true
			if lane_light.get_state(car.lane.axis) == TrafficLight.LightState.RED and not lane_light.is_flashing():
				crime = CRIME_RED_LIGHT
	if crime == &"" and car.speed > car.lane.speed_limit * t.speeding_factor:
		crime = CRIME_SPEEDING
	if crime == &"" or (car.crime_cooldown > 0.0 and crime == CRIME_SPEEDING):
		return
	if not player_can_see(car.node.position, ppos):
		return
	car.crime_cooldown = t.crime_report_cooldown_s
	traffic_crime_witnessed.emit(car.id, car.plate, crime, car.node.global_position)


## True when the player is close enough and the point is inside the active camera's view.
func player_can_see(point: Vector3, ppos: Vector3, range_m: float = -1.0) -> bool:
	var reach: float = range_m if range_m > 0.0 else _t().crime_witness_range_m
	if player == null or point.distance_to(ppos) > reach:
		return false
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return range_m <= 0.0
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


## Puts the car's node on its lane: the front axle runs on the lane, the rear axle follows it.
func _place(car: Car) -> void:
	var half_base: float = car.wheelbase * 0.5
	var at: Lane = car.lane
	var off: float = car.offset + half_base
	if off > at.length and car.next_lane != null and not at.wrap:
		off -= at.length
		at = car.next_lane
	var front: Vector3 = at.sample(off)
	var dir: Vector3 = at.tangent(off)
	if car.lateral != 0.0:
		front += dir.cross(Vector3.UP).normalized() * car.lateral
	var axle: Vector3 = front - car.rear if car.rear != Vector3.INF else Vector3.ZERO
	var l2: float = axle.length_squared()
	if l2 < 0.25 or l2 > car.wheelbase * car.wheelbase * 4.0:
		axle = dir
	axle = axle.normalized()
	car.rear = front - axle * car.wheelbase
	car.node.position = front - axle * half_base
	car.node.basis = Basis.looking_at(axle, Vector3.UP, car.model_front_z)


## Near cars get a kinematic box body so the player car bumps into them; far cars have none.
func _update_body(car: Car, dist_player: float) -> void:
	var near: bool = dist_player < _t().physics_radius_m
	if near and car.body == null:
		var body: AnimatableBody3D = AnimatableBody3D.new()
		body.name = "Body"
		body.collision_layer = Constants.PHYSICS_LAYER_VEHICLES
		body.collision_mask = 0
		# With sync_to_physics the body stays behind when only its parent moves (an invisible car on the road).
		body.sync_to_physics = false
		body.set_meta(&"traffic_car_id", car.id)
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		var real: bool = car.node is TrafficCar
		box.size = Vector3(car.half_width * 2.0, car.height - 0.25, car.half_length * 2.0) if real else TrafficVehicleKit.size_of(car.model)
		shape.shape = box
		shape.position = Vector3(0.0, car.height * 0.5 + 0.1 if real else box.size.y * 0.5 + CAR_BOX_CLEARANCE_M, 0.0)
		body.add_child(shape)
		car.node.add_child(body)
		car.body = body
	elif car.body != null:
		car.body.collision_layer = Constants.PHYSICS_LAYER_VEHICLES if near else 0


func _maintain_population(ppos: Vector3) -> void:
	var t: LifeTuning = _t()
	for car: Car in cars.duplicate():
		if player == null:
			continue
		var d: float = car.node.position.distance_to(ppos)
		if d > get_radius() or (car.stuck_s > t.stuck_despawn_s and not player_can_see(car.node.position, ppos, d + 1.0) \
				and d > t.physics_radius_m):
			despawn_car(car)
	# The rush hour is over: cars that turn off far away do not come back.
	if cars.size() > get_target_count() + 1:
		for car: Car in cars.duplicate():
			var away: float = car.node.position.distance_to(ppos)
			if not car.criminal and car.route == null and away > t.thin_out_distance_m and not player_can_see(car.node.position, ppos, away + 1.0):
				despawn_car(car)
				break
	if cars.size() >= get_target_count() or _entry_lanes.is_empty():
		return
	var options: Array[Lane] = []
	for lane: Lane in _entry_lanes:
		var d2: float = lane.pts[0].distance_to(ppos) if player != null else t.spawn_min_distance_m
		if d2 <= Constants.TRAFFIC_RADIUS_M and d2 >= t.spawn_min_distance_m and is_clear(lane, 0.0, t.spawn_clear_m):
			options.append(lane)
	if options.is_empty():
		return
	var lane_pick: Lane = options[_rng.randi_range(0, options.size() - 1)]
	var want_criminal: bool = get_criminal_count() < get_criminal_target()
	spawn_car(lane_pick, 0.0, want_criminal)


## [param offset] is behind a closed gate (on an open bridge, on the rails): nobody may appear there.
func is_shut_off(lane: Lane, offset: float) -> bool:
	for g: Array in lane.gates:
		if offset > float(g[1]) - 1.0 and offset < float(g[1]) + SHUT_OFF_M and CityRoads.is_gate_closed(g[0]):
			return true
	return false


## No car on [param lane] within [param clear_m] of [param offset].
func is_clear(lane: Lane, offset: float, clear_m: float) -> bool:
	for car: Car in lane.cars:
		if absf(car.offset - offset) < clear_m + car.half_length - CAR_LENGTH_M * 0.5:
			return false
	return true


# --- drawing (city traffic) ----------------------------------------------------------------------------

## Near cars show their own vehicle model, all others come from the MultiMeshes (one draw call per kind).
func draw_cars() -> void:
	if _renderer == null:
		_renderer = TrafficRenderer.new()
		_renderer.name = "Renderer"
		add_child(_renderer)
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	_eye = cam.global_position if cam != null else _player_pos()
	var t: LifeTuning = _t()
	var q: int = clampi(_quality(), 0, 2)
	var near_m: float = t.detail_view_by_quality[q]
	var view_m: float = t.car_view_by_quality[q]
	_renderer.begin()
	for car: Car in cars:
		if car.model == &"":
			continue
		var d: float = car.node.position.distance_to(_eye)
		var near: bool = d < near_m + (3.0 if car.node.visible else 0.0)
		car.node.visible = near
		var flags: int = FLAG_BRAKE if car.braking else 0
		if car.halt_left_s > 0.0 or car.pulling_over:
			flags |= FLAG_HAZARD
		if car.model == &"garbage" or car.model == &"tow":
			flags |= FLAG_BEACON
		if not near and d < view_m:
			_renderer.add(car.model, car.node.transform, car.paint, flags)
		if d < view_m:
			_renderer.add_beam(car.node.transform, car.half_length)
	_renderer.finish()


func _feed_camera_system() -> void:
	# Legacy streets (add_lane) are fed by their owner (e.g. the monitor wall test); only graph traffic
	# feeds itself, so no car is reported twice.
	if not feed_cameras or not auto_spawn or not _has_camera_system():
		return
	for car: Car in cars:
		CameraSystem.update_vehicle(car.id, car.plate, car.node.global_position)
	for vehicle: DrivableVehicle in loose:
		if is_instance_valid(vehicle):
			CameraSystem.update_vehicle(vehicle.get_vehicle_id(), vehicle.plate, vehicle.global_position)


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

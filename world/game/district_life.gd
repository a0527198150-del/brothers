class_name DistrictLife
extends Node3D
## Street life of the whole city, wherever the player is (CLAUDE.md §7.2, §9, partA): traffic on the city's lanes
## (CityRoads / CityLaneGraph) with traffic lights, buses and the criminal cars of CrimeSystem's formula for the
## player's district; new cars appear on lanes 140-380 m away, out of his sight; people of that district walk both streets
## of the junctions near him (their number follows the hour, the district, the crime level and the weather); boys only at
## the hours of the plan; boys at the basketball court and gang lookouts where the district's layout has them
## (kid_zones, lookout_posts). Sits at the world origin.

signal district_changed(district: int)

const CLOCK_WRAP_S: float = 36000.0
const COURT_RANGE_M: float = 260.0
const LOOKOUT_RANGE_M: float = 450.0
const LOOKOUT_MIN_CRIME: float = 25.0
const CROWD_MIN_SIDEWALK_M: float = 1.5
const CROWD_SPOT_RANGE_M: float = 130.0
const CROWD_KEEP_M: float = 185.0
const CROWDS_MAX: int = 4
## Share of the people on the player's own street; the rest walks the crossing one.
const OWN_STREET_SHARE: float = 0.58
const GREEN_WAVE_MPS: float = 12.5
const FAST_LANES_M: float = 200.0
const LOOKS_EVERY_S: float = 0.1

var settings: GameWorldSettings
var city: CityLayout
## Layout and index of the district the player is in.
var layout: DistrictLayout
var district: int = -1
var graph: CityLaneGraph
var traffic: TrafficManager
var lights: Array[TrafficLight] = []
var signals: SignalRenderer
var crowds: Array[PedestrianCrowd] = []
## The crowd on the player's street (null = nobody there).
var crowd: PedestrianCrowd = null
var court: BasketballCourt
var lookouts: Array[GangLookout] = []
var people: PeopleMix
## The player (police car or officer) street life reacts to.
var player: Node3D = null

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _spawn_timer: float = 0.0
var _looks_timer: float = 0.0
var _looks_ready: Dictionary[int, bool] = {}
var _filled: bool = false
var _crowd_seed: int = 0
var _spots: Dictionary[PedestrianCrowd, Vector2i] = {}
var _court_id: StringName = &""
var _lookout_at: Dictionary[Vector3, GangLookout] = {}


## Builds everything. Call once, after the node is in the tree. [param start_layout] = the district the game starts in.
func setup(start_layout: DistrictLayout, world_settings: GameWorldSettings, seed_value: int) -> void:
	city = CityLayout.get_city()
	settings = world_settings
	_rng.seed = seed_value
	_crowd_seed = seed_value + 17
	graph = CityRoads.get_graph()
	people = PeopleMix.load_default()
	_build_lights()
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	traffic.tuning = LifeTuning.for_city()
	traffic.mix = TrafficMix.load_default()
	traffic.set_seed(seed_value + 3)
	add_child(traffic)
	traffic.load_graph(graph, lights)
	traffic.bus_routes = BusRoutes.build_all()
	traffic.obstacle_provider = get_road_positions
	traffic.start_auto(false)
	_set_district(start_layout.district_index if start_layout != null else CityPlan.SOUTH_QUARTER)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		StreetLooks.finish()


## The player (police car or officer): traffic brakes / pulls over for him, people step aside, life follows him from
## street to street, lookouts watch him. A PlayerController's shout reaches the crowds.
func set_player(node: Node3D) -> void:
	player = node
	if traffic != null:
		traffic.player = node
	for c: PedestrianCrowd in crowds:
		c.player = node
	if node != null and node.has_signal(&"shouted") and not node.is_connected(&"shouted", _on_shouted):
		node.connect(&"shouted", _on_shouted)
	for lookout: GangLookout in lookouts:
		_watch(lookout)


## Lookouts also watch the police car through its group; the officer on foot is watched directly.
func _watch(lookout: GangLookout) -> void:
	lookout.watch_targets.clear()
	if player != null:
		lookout.watch_targets.append(player)


func _physics_process(delta: float) -> void:
	CitySignal.clock_s = fmod(CitySignal.clock_s + delta, CLOCK_WRAP_S)
	if traffic == null or player == null or not is_instance_valid(player):
		return
	var at: Vector3 = player.global_position
	_looks_timer -= delta
	if _looks_timer <= 0.0 and not _looks_ready.get(district, false):
		_looks_timer = LOOKS_EVERY_S
		_looks_ready[district] = StreetLooks.prepare(district)
	if not _filled:
		_filled = true
		_set_district(city.district_at(at))
		fill_around(at)
		_update_crowds(true)
		_update_kids(at)
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = settings.spawn_interval_s
		_set_district(city.district_at(at))
		spawn_in_ring(at, settings.spawn_min_distance_m, settings.spawn_max_distance_m)
		_update_crowds(false)
		_update_kids(at)


func _set_district(index: int) -> void:
	if index == district or index < 0:
		return
	district = index
	layout = city.get_layout(index)
	traffic.district = index
	district_changed.emit(index)


## Builds the people's meshes for a district now, on this thread's time (loading screen).
func prepare_people(index: int) -> void:
	while not StreetLooks.prepare(index):
		OS.delay_msec(1)
	_looks_ready[index] = true


# --- traffic ------------------------------------------------------------------------------------------------------------

## Puts cars on the lanes around [param at] up to the wanted number (start of the game: they may be in view).
func fill_around(at: Vector3) -> int:
	var added: int = 0
	var tries: int = 0
	while traffic.get_car_count() < traffic.get_target_count() and tries < 120:
		tries += 1
		if spawn_in_ring(at, 25.0, settings.fill_max_distance_m, true) != null:
			added += 1
	return added


## Spawns one car (criminal while the count is below CrimeSystem's target, now and then a bus on its line) on a lane at a
## point [param min_m]..[param max_m] from [param at], when there are fewer cars than wanted. Not where the player would
## see it appear, unless [param anywhere]. Returns the car or null.
func spawn_in_ring(at: Vector3, min_m: float, max_m: float, anywhere: bool = false) -> TrafficManager.Car:
	if traffic.get_car_count() >= traffic.get_target_count():
		return null
	max_m = minf(max_m, traffic.get_radius() - 15.0)
	var mix: TrafficMix = traffic.mix
	if mix != null and mix.buses_run(TimeWeather.hour) and traffic.get_bus_count() < mix.bus_max and _rng.randf() < mix.bus_chance:
		var bus: TrafficManager.Car = _spawn_bus(at, min_m, max_m, anywhere)
		if bus != null:
			return bus
	var lanes: PackedInt32Array = CityRoads.lanes_near(at, max_m)
	if lanes.is_empty():
		return null
	for attempt: int in 14:
		var li: int = lanes[_rng.randi_range(0, lanes.size() - 1)]
		var lane: TrafficManager.Lane = traffic.lanes[li]
		# Long lanes carry more cars than short ones.
		if _rng.randf() > lane.length / FAST_LANES_M:
			continue
		var off: float = _rng.randf_range(4.0, maxf(lane.length - 12.0, 4.5))
		if off > lane.length or not _good_spot(lane.sample(off), at, min_m, max_m, anywhere) or not traffic.is_clear(lane, off, traffic.tuning.spawn_clear_m) \
				or traffic.is_shut_off(lane, off):
			continue
		var want_criminal: bool = traffic.get_criminal_count() < traffic.get_criminal_target()
		return traffic.spawn_car(lane, off, want_criminal)
	return null


func _good_spot(p: Vector3, at: Vector3, min_m: float, max_m: float, anywhere: bool) -> bool:
	var d: float = Vector2(p.x - at.x, p.z - at.z).length()
	if d < min_m or d > max_m:
		return false
	return anywhere or d > minf(settings.spawn_in_view_m, traffic.get_radius() * 0.8) or not traffic.player_can_see(p, at, max_m + 1.0)


func _spawn_bus(at: Vector3, min_m: float, max_m: float, anywhere: bool) -> TrafficManager.Car:
	if traffic.bus_routes.is_empty():
		return null
	var r: BusRoutes.Route = traffic.bus_routes[_rng.randi_range(0, traffic.bus_routes.size() - 1)]
	var options: PackedInt32Array = PackedInt32Array()
	for i: int in r.lanes.size():
		var lane: TrafficManager.Lane = traffic.lanes[r.lanes[i]]
		if not lane.is_junction and lane.length > 24.0 and _good_spot(lane.sample(lane.length * 0.5), at, min_m, max_m, anywhere) \
				and traffic.is_clear(lane, lane.length * 0.5, traffic.tuning.spawn_clear_m) and not traffic.is_shut_off(lane, lane.length * 0.5):
			options.append(i)
	if options.is_empty():
		return null
	var pick: int = options[_rng.randi_range(0, options.size() - 1)]
	return traffic.spawn_bus(r, pick, traffic.lanes[r.lanes[pick]].length * 0.5)


## One light per signal junction, drawn by SignalRenderer near the camera only.
func _build_lights() -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "TrafficLights"
	add_child(holder)
	signals = SignalRenderer.new()
	signals.name = "SignalRenderer"
	signals.view_m = _for_quality(settings.traffic_light_view_by_quality)
	add_child(signals)
	for j: int in graph.light_nodes.size():
		var node: CityRoadNet.RoadNode = graph.net.nodes[graph.light_nodes[j]]
		var light: CitySignal = CitySignal.new()
		light.name = "Light_%d" % j
		light.index = j
		light.half = graph.light_half[j]
		light.main_axis = graph.light_main_axis[j]
		light.position = node.pos
		light.rotation.y = graph.light_yaw[j]
		var along: float = node.pos.x if light.main_axis == StreetKit.AXIS_X else node.pos.z
		light.offset_s = fposmod(-along / GREEN_WAVE_MPS + float(node.index % 3) * 4.0, CitySignal.CYCLE_S)
		light.blinks_at_night = node.rank <= CityRoadNet.RANKS[CityRoadNet.KIND_STREET] and node.index % 5 != 0
		holder.add_child(light)
		lights.append(light)
		signals.lights.append(light)


## The value of [param values] for the current quality preset; 0 (no limit) when the list is empty.
static func _for_quality(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	return values[clampi(GameState.quality_level, 0, values.size() - 1)]


## Positions of everybody on a roadway (cars brake for them).
func get_road_positions() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for c: PedestrianCrowd in crowds:
		out.append_array(c.get_road_positions())
	return out


# --- people ---------------------------------------------------------------------------------------------------------------

## People wanted around the player now.
func pedestrian_count() -> int:
	return people.count(GameState.quality_level, TimeWeather.hour, district, CrimeSystem.get_crime(district), TimeWeather.get_pedestrian_factor())


## Distance (m) within which people are drawn, for the current quality preset.
func pedestrian_view() -> float:
	return _for_quality(settings.pedestrian_view_by_quality)


## Keeps crowds on both streets of the junction nearest to the player (and on the next one he comes to), and lets those
## he has left go.
func _update_crowds(first: bool) -> void:
	var at: Vector3 = player.global_position
	var wanted: Array[Vector3i] = _crowd_spots(at)
	var total: int = pedestrian_count()
	crowd = null
	for c: PedestrianCrowd in crowds.duplicate():
		var spot: Vector2i = _spots[c]
		var keep: bool = false
		for w: Vector3i in wanted:
			keep = keep or (w.x == spot.x and w.y == spot.y)
		if not keep and _spot_distance(spot, at) > CROWD_KEEP_M:
			_drop_crowd(c)
	for k: int in wanted.size():
		var w2: Vector3i = wanted[k]
		var share: float = float(w2.z) / 100.0
		var n: int = roundi(float(total) * share)
		var there: PedestrianCrowd = null
		for c2: PedestrianCrowd in crowds:
			if _spots[c2] == Vector2i(w2.x, w2.y):
				there = c2
		if there == null and (crowds.size() < CROWDS_MAX) and n > 0:
			there = _place_crowd(Vector2i(w2.x, w2.y), n, first)
		elif there != null:
			there.set_target_count(n)
		if k == 0:
			crowd = there
	# Crowds behind him thin out.
	for c3: PedestrianCrowd in crowds:
		var spot3: Vector2i = _spots[c3]
		if not wanted.any(func(w3: Vector3i) -> bool: return w3.x == spot3.x and w3.y == spot3.y):
			c3.set_target_count(0)


## (road index, node index, share in percent) of the crowds wanted around [param at]: the player's street first.
func _crowd_spots(at: Vector3) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var near: Dictionary = CityRoads.nearest_link(at, 2)
	if near.is_empty():
		return out
	var net: CityRoadNet = graph.net
	var link: CityRoadNet.Link = net.links[int(near["link"])]
	if float(near["distance"]) > CROWD_SPOT_RANGE_M:
		return out
	var station: float = float(near["station"])
	var first: int = link.a if station < link.length * 0.5 else link.b
	var node: CityRoadNet.RoadNode = net.nodes[first]
	var own: CityRoadNet.Road = link.road
	var cross: CityRoadNet.Road = null
	for a: CityRoadNet.Arm in node.arms:
		if a.link.road != own and _walkable(a.link.road):
			cross = a.link.road
	if _walkable(own):
		out.append(Vector3i(net.roads.find(own), first, roundi(OWN_STREET_SHARE * 100.0) if cross != null else 85))
	if cross != null:
		out.append(Vector3i(net.roads.find(cross), first, roundi((1.0 - OWN_STREET_SHARE) * 100.0) if not out.is_empty() else 85))
	return out


static func _walkable(r: CityRoadNet.Road) -> bool:
	return r.sidewalk >= CROWD_MIN_SIDEWALK_M and not r.tunnel


func _spot_distance(spot: Vector2i, at: Vector3) -> float:
	return graph.net.nodes[spot.y].pos.distance_to(at)


func _drop_crowd(c: PedestrianCrowd) -> void:
	crowds.erase(c)
	_spots.erase(c)
	c.queue_free()


func _place_crowd(spot: Vector2i, count: int, first: bool) -> PedestrianCrowd:
	var road: CityRoadNet.Road = graph.net.roads[spot.x]
	var node: CityRoadNet.RoadNode = graph.net.nodes[spot.y]
	var c: PedestrianCrowd = PedestrianCrowd.new()
	c.name = "People_%d_%d" % [spot.x, spot.y]
	c.tuning = traffic.tuning
	c.half_road = road.half
	c.sidewalk_width = road.sidewalk
	# The street in both directions from the junction.
	var total: float = 0.0
	var zero: float = 0.0
	var best: float = INF
	for i: int in road.pts.size() - 1:
		var a: Vector3 = Vector3(road.pts[i].x, 0.0, road.pts[i].z)
		var b: Vector3 = Vector3(road.pts[i + 1].x, 0.0, road.pts[i + 1].z)
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(Vector3(node.pos.x, 0.0, node.pos.z), a, b)
		var d: float = q.distance_to(Vector3(node.pos.x, 0.0, node.pos.z))
		if d < best:
			best = d
			zero = total + a.distance_to(q)
		total += a.distance_to(b)
	var room: float = minf(zero, total - zero) - road.sidewalk
	var cross: float = 0.0
	for arm: CityRoadNet.Arm in node.car_arms():
		if arm.link.road != road:
			cross = maxf(cross, arm.link.road.half)
	c.has_cross_street = cross > 0.0
	c.cross_half_road = cross if cross > 0.0 else -1.0
	# At the end of a street (a T junction) the crowd stands a little way in, without a crossing.
	if room < cross + 12.0:
		var half_len: float = minf(settings.crowd_half_length_m, (total - cross - 6.0) * 0.5)
		if half_len < 8.0:
			c.free()
			return null
		zero = clampf(zero, half_len + cross + 3.0, total - half_len - cross - 3.0)
		room = half_len
		c.has_cross_street = false
	c.street_half_length = minf(room, settings.crowd_half_length_m)
	var straight: bool = road.pts.size() == 2 and absf(road.pts[0].y - road.pts[1].y) < 0.01
	if straight:
		var dir: Vector3 = (road.pts[1] - road.pts[0]).normalized()
		c.position = road.pts[0] + dir * zero
		c.rotation.y = atan2(-dir.z, dir.x)
	else:
		c.follow_path(road.pts, zero)
	var li: int = graph.light_of_node.get(node.index, -1)
	if li >= 0 and c.has_cross_street:
		c.light = lights[li]
		var d2: Vector3 = road.pts[1] - road.pts[0]
		c.light_swapped = graph._light_axis(li, Vector2(d2.x, d2.z).normalized()) == StreetKit.AXIS_Z
	c.look_pool = _ready_looks(StreetLooks.men(district))
	c.boy_pool = _ready_looks(StreetLooks.boys())
	c.hide_spawns = not first
	c.player = player
	c.model_view_m = pedestrian_view()
	add_child(c)
	_crowd_seed += 1
	c.spawn(count, _crowd_seed)
	crowds.append(c)
	_spots[c] = spot
	return c


## Only looks whose meshes are built (making one takes some milliseconds); all of them when none is.
static func _ready_looks(all: Array[HumanLook]) -> Array[HumanLook]:
	var out: Array[HumanLook] = []
	for l: HumanLook in all:
		if HumanMeshBuilder._mesh_cache.has(l.get_signature()):
			out.append(l)
	return out if not out.is_empty() else all


func _on_shouted(origin: Vector3, radius_m: float, _line_key: String, _kneel: bool) -> void:
	for c: PedestrianCrowd in crowds:
		c.notify_shout(origin, radius_m)


# --- boys -----------------------------------------------------------------------------------------------------------------

## The court nearest to the player and the lookouts around him.
func _update_kids(at: Vector3) -> void:
	var court_zone: Dictionary = {}
	for lay: DistrictLayout in city.layouts:
		if not lay.bounds.grow(LOOKOUT_RANGE_M).has_point(Vector2(at.x, at.z)):
			continue
		for zone: Dictionary in lay.kid_zones:
			var r: Rect2 = zone["rect"]
			if zone.get("kind", &"") == &"court" and r.get_center().distance_to(Vector2(at.x, at.z)) < COURT_RANGE_M:
				court_zone = zone
		# The gang keeps lookouts only while the neighbourhood is still in trouble.
		var gang: bool = CrimeSystem.get_crime(lay.district_index) >= LOOKOUT_MIN_CRIME
		for post: Vector3 in lay.lookout_posts:
			var near: bool = gang and post.distance_to(at) < LOOKOUT_RANGE_M
			if near and not _lookout_at.has(post):
				_add_lookout(post)
			elif not near and _lookout_at.has(post) and (not gang or post.distance_to(at) > LOOKOUT_RANGE_M * 1.2):
				lookouts.erase(_lookout_at[post])
				_lookout_at[post].queue_free()
				_lookout_at.erase(post)
	var id: StringName = court_zone.get("id", &"")
	if id == _court_id:
		return
	_court_id = id
	if court != null:
		court.queue_free()
		court = null
	if not court_zone.is_empty():
		_build_court(court_zone["rect"])


## Boys at a basketball court (its surface, fence and hoops are part of the chunk; a court lot is longer in x): a half
## court is played toward the east hoop.
func _build_court(r: Rect2) -> void:
	court = BasketballCourt.new()
	court.name = "CourtBoys"
	court.build_geometry = false
	court.tuning = traffic.tuning
	court.look_pool = StreetLooks.boys()
	# The hoop of the east half stands 0.95 m inside its post at (r.size.x / 2 - 1) from the centre; the court's rim is at
	# local -Z, so the court turns -90 degrees (its -Z = world +X).
	var rim_x: float = r.get_center().x + r.size.x * 0.5 - 1.0 - 0.95
	var rim_local: float = -court.get_rim_position().z
	court.position = Vector3(rim_x - rim_local, 0.0, r.get_center().y)
	court.rotation.y = -PI * 0.5
	add_child(court)


func _add_lookout(post: Vector3) -> void:
	var lookout: GangLookout = GangLookout.new()
	lookout.name = "Lookout_%d_%d" % [roundi(post.x), roundi(post.z)]
	lookout.look_seed = 900 + lookouts.size()
	lookout.tuning = traffic.tuning
	lookout.look_pool = StreetLooks.boys()
	lookout.position = post
	add_child(lookout)
	lookouts.append(lookout)
	_lookout_at[post] = lookout
	_watch(lookout)

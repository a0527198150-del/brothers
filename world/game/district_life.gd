class_name DistrictLife
extends Node3D
## Street life of a whole district around the player (CLAUDE.md §7.2, §9): a traffic light at every
## junction of the street grid, traffic on the district lane graph (DistrictTrafficGraph) with the
## criminal cars of CrimeSystem's formula (TrafficManager), new cars appearing on lanes 140-380 m from the
## player (a ring, so the streets near him never empty), pedestrians (men, and by day boys with a man) on
## the street nearest to the player, the basketball-court boys until 19:30 and the gang lookouts.
## Sits at the world origin (lane points and people positions are world positions).

var settings: GameWorldSettings
var layout: DistrictLayout
var traffic_graph: DistrictTrafficGraph
var traffic: TrafficManager
var lights: Array[TrafficLight] = []
var crowd: PedestrianCrowd
var court: BasketballCourt
var lookouts: Array[GangLookout] = []
## Junction index the crowd stands at (-1 = none yet).
var crowd_junction: int = -1
## The player (police car or officer) street life reacts to.
var player: Node3D = null
## More people walk where it is quiet (partA): set by the neighbourhood of the district, used by the next crowd.
var people_factor: float = 1.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _spawn_timer: float = 0.0
var _filled: bool = false
var _crowd_seed: int = 0


## Builds everything for [param district_layout]. Call once, after the node is in the tree.
func setup(district_layout: DistrictLayout, world_settings: GameWorldSettings, seed_value: int) -> void:
	layout = district_layout
	settings = world_settings
	_rng.seed = seed_value
	_crowd_seed = seed_value + 17
	var street_layout: StreetKit.Layout = StreetKit.Layout.new()
	street_layout.half_road = _half_road()
	street_layout.sidewalk_width = layout.sidewalk_width
	var stop: float = StreetKit.stop_line_distance(street_layout)
	traffic_graph = DistrictTrafficGraph.build(layout, settings.lane_offset_m, stop, settings.lane_speed_mps)
	_build_lights(street_layout.half_road)
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	traffic.tuning = LifeTuning.get_default()
	traffic.district = settings.district_index
	traffic.set_seed(seed_value + 3)
	add_child(traffic)
	traffic.car_spawned.connect(_on_car_spawned)
	traffic.load_graph(traffic_graph.graph, lights)
	traffic.start_auto(false)
	_build_court()
	_build_lookouts()


## The player (police car or officer): traffic brakes / pulls over for him, people step aside, the crowd
## follows him from street to street, lookouts watch him. A PlayerController's shout reaches the crowd.
func set_player(node: Node3D) -> void:
	player = node
	if traffic != null:
		traffic.player = node
	if crowd != null:
		crowd.player = node
	if node != null and node.has_signal(&"shouted") and not node.is_connected(&"shouted", _on_shouted):
		node.connect(&"shouted", _on_shouted)
	# Lookouts also watch the police car through its group; the officer on foot is watched directly.
	for lookout: GangLookout in lookouts:
		lookout.watch_targets.clear()
		if node != null:
			lookout.watch_targets.append(node)


func _physics_process(delta: float) -> void:
	if traffic == null or player == null or not is_instance_valid(player):
		return
	if not _filled:
		_filled = true
		fill_around(player.global_position)
		_update_crowd(true)
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = settings.spawn_interval_s
		spawn_in_ring(player.global_position, settings.spawn_min_distance_m, settings.spawn_max_distance_m)
		_update_crowd(false)


## Puts cars on the lanes around [param at] up to the traffic cap (start of the game: they may be in view).
func fill_around(at: Vector3) -> int:
	var added: int = 0
	var tries: int = 0
	while traffic.get_car_count() < traffic.get_target_count() and tries < 200:
		tries += 1
		if spawn_in_ring(at, 25.0, settings.fill_max_distance_m) != null:
			added += 1
	return added


## Spawns one car (criminal while the count is below CrimeSystem's target) on a straight lane at a point
## [param min_m]..[param max_m] from [param at], when traffic is below its cap. Returns the car or null.
func spawn_in_ring(at: Vector3, min_m: float, max_m: float) -> TrafficManager.Car:
	if traffic.get_car_count() >= traffic.get_target_count():
		return null
	var lanes: PackedInt32Array = traffic_graph.segment_lanes
	for attempt: int in 12:
		var li: int = lanes[_rng.randi_range(0, lanes.size() - 1)]
		var lane: TrafficManager.Lane = traffic.lanes[li]
		var off: float = _rng.randf_range(2.0, maxf(lane.length - 12.0, 2.5))
		var p: Vector3 = lane.curve.sample_baked(off)
		var d: float = Vector2(p.x - at.x, p.z - at.z).length()
		if d < min_m or d > max_m or not _lane_clear(lane, off):
			continue
		var want_criminal: bool = traffic.get_criminal_count() < traffic.get_criminal_target()
		var car: TrafficManager.Car = traffic.spawn_car(lane, off, want_criminal)
		return car
	return null


func _lane_clear(lane: TrafficManager.Lane, off: float) -> bool:
	var clear_m: float = traffic.tuning.spawn_clear_m if traffic.tuning != null else 12.0
	for car: TrafficManager.Car in traffic.cars:
		if car.lane == lane and absf(car.offset - off) < clear_m:
			return false
	return true


## The crowd walks the east-west street of the junction nearest to the player; it moves (a new crowd) when
## he is farther than crowd_recentre_m from its junction.
func _update_crowd(force: bool) -> void:
	var p: Vector3 = player.global_position
	var j: int = traffic_graph.nearest_junction(p)
	if j < 0:
		return
	if crowd != null and not force and crowd_junction >= 0:
		var c: Vector3 = traffic_graph.junctions[crowd_junction]["center"]
		if Vector2(c.x - p.x, c.z - p.z).length() < settings.crowd_recentre_m or j == crowd_junction:
			return
	if crowd != null and j == crowd_junction:
		return
	_place_crowd(j)


func _place_crowd(j: int) -> void:
	if crowd != null:
		remove_child(crowd)
		crowd.queue_free()
		crowd = null
	crowd_junction = j
	crowd = PedestrianCrowd.new()
	crowd.name = "Pedestrians"
	crowd.tuning = traffic.tuning
	crowd.light = lights[int(traffic_graph.junctions[j]["light"])]
	crowd.half_road = _half_road()
	var center: Vector3 = traffic_graph.junctions[j]["center"]
	crowd.street_half_length = crowd_half_length(layout.get_street(traffic_graph.junctions[j]["x_street"]), center.x)
	crowd.position = center
	add_child(crowd)
	_crowd_seed += 1
	crowd.spawn(pedestrian_count(), _crowd_seed)
	_limit_view(crowd, pedestrian_view(), false)
	crowd.player = player
	traffic.obstacle_provider = crowd.get_road_positions


## Men in the crowd for the current quality preset (GameWorldSettings.pedestrian_count_by_quality).
func pedestrian_count() -> int:
	var counts: Array[int] = settings.pedestrian_count_by_quality
	if counts.is_empty():
		return 0
	var level: int = clampi(GameState.quality_level, 0, counts.size() - 1)
	return mini(roundi(float(counts[level]) * people_factor), Constants.QUALITY_PEDESTRIAN_CAP[clampi(level, 0, Constants.QUALITY_PEDESTRIAN_CAP.size() - 1)])


## Distance (m) within which the people of the crowd are drawn, for the current quality preset.
func pedestrian_view() -> float:
	return _for_quality(settings.pedestrian_view_by_quality)


## Distance (m) within which traffic lights are drawn, for the current quality preset.
func traffic_light_view() -> float:
	return _for_quality(settings.traffic_light_view_by_quality)


## Distance (m) within which traffic cars are drawn, for the current quality preset.
func car_view() -> float:
	return _for_quality(settings.car_view_by_quality)


## The value of [param values] for the current quality preset; 0 (no limit) when the list is empty.
static func _for_quality(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	return values[clampi(GameState.quality_level, 0, values.size() - 1)]


func _on_car_spawned(car_id: StringName) -> void:
	for k: int in range(traffic.cars.size() - 1, -1, -1):
		var car: TrafficManager.Car = traffic.cars[k]
		if car.id != car_id:
			continue
		if is_instance_valid(car.node):
			_limit_view(car.node, car_view(), false)
		return


## Half length of the crowd's street around a junction at [param center_x]: crowd_half_length_m, but never
## past the street's ends (the crowd is symmetric around its junction).
func crowd_half_length(street: Dictionary, center_x: float) -> float:
	var half_len: float = settings.crowd_half_length_m
	if street.is_empty():
		return half_len
	var room: float = minf(center_x - float(street["from"]), float(street["to"]) - center_x) - layout.sidewalk_width
	return clampf(room, _half_road() + 8.0, half_len)


func _on_shouted(origin: Vector3, radius_m: float, _line_key: String, _kneel: bool) -> void:
	if crowd != null:
		crowd.notify_shout(origin, radius_m)


func _half_road() -> float:
	if layout.streets.is_empty():
		return 7.0
	return float(layout.streets[0].get("half_road", 7.0))


## One hanging traffic light per junction, phases spread so the city does not switch all at once; each light
## is drawn only near the camera (visibility range).
func _build_lights(half_road: float) -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "TrafficLights"
	add_child(holder)
	for j: int in traffic_graph.junctions.size():
		var light: TrafficLight = TrafficLight.new()
		light.name = "Light_%d" % j
		light.half_road = half_road
		light.position = traffic_graph.junctions[j]["center"]
		holder.add_child(light)
		light.force_phase(_rng.randi_range(0, 5), false)
		_limit_view(light, traffic_light_view(), true)
		lights.append(light)


## Draws every mesh under [param node] only within [param distance] of the camera (and, when
## [param no_shadow], without a shadow).
static func _limit_view(node: Node, distance: float, no_shadow: bool) -> void:
	for child: Node in node.get_children():
		if child is GeometryInstance3D:
			var gi: GeometryInstance3D = child
			gi.visibility_range_end = distance
			if no_shadow:
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_limit_view(child, distance, no_shadow)


## Boys at the district's basketball court (its surface, fence and hoops are part of the chunk): a half
## court is played toward the east hoop.
func _build_court() -> void:
	var lot: Dictionary = layout.get_lot(settings.court_lot_id)
	if lot.is_empty():
		return
	var r: Rect2 = lot["rect"]
	court = BasketballCourt.new()
	court.name = "CourtBoys"
	court.build_geometry = false
	court.tuning = traffic.tuning
	# The district hoop of the east half stands 0.95 m inside its post at (r.size.x / 2 - 1) from the centre;
	# the court's rim is at local -Z, so the court turns -90 degrees (its -Z = world +X).
	var rim_x: float = r.get_center().x + r.size.x * 0.5 - 1.0 - 0.95
	var rim_local: float = -court.get_rim_position().z
	court.position = Vector3(rim_x - rim_local, 0.0, r.get_center().y)
	court.rotation.y = -PI * 0.5
	add_child(court)


func _build_lookouts() -> void:
	for k: int in settings.lookout_posts.size():
		var lookout: GangLookout = GangLookout.new()
		lookout.name = "Lookout_%d" % k
		lookout.look_seed = 900 + k
		lookout.tuning = traffic.tuning
		lookout.position = settings.lookout_posts[k]
		add_child(lookout)
		lookouts.append(lookout)

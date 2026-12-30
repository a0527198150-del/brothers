extends TestCase
## Street life of the playable world (DistrictLife), anywhere in the city: cars appear in the ring round the player on the
## city's lanes, criminal cars by CrimeSystem's formula for the district he is in, the crowd on the two streets of the
## nearest junction, court boys at the court he is near, lookouts at their posts; view ranges and the crowd's size per
## quality preset.

const STATION: Vector3 = Vector3(1599.0, 0.0, 1795.0)

var _life: DistrictLife
var _player: Node3D
var _hour: float = 12.0


func before_each() -> void:
	_hour = TimeWeather.hour
	TimeWeather.hour = 16.0


func after_each() -> void:
	TimeWeather.hour = _hour
	_drop()


func _drop() -> void:
	if _life != null:
		remove_child(_life)
		_life.queue_free()
		_life = null
	if _player != null:
		remove_child(_player)
		_player.queue_free()
		_player = null


func _spawn_life(at: Vector3) -> DistrictLife:
	_player = Node3D.new()
	_player.name = "FakePlayer"
	add_child(_player)
	_player.global_position = at
	_life = DistrictLife.new()
	add_child(_life)
	_life.setup(CityLayout.get_city().get_layout(CityPlan.SOUTH_QUARTER), GameWorldSettings.new(), 77)
	_life.set_player(_player)
	return _life


func test_cars_appear_in_the_ring_and_criminals_follow_the_formula() -> void:
	var life: DistrictLife = _spawn_life(STATION)
	var settings: GameWorldSettings = life.settings
	var spawned: int = 0
	for k: int in 40:
		var car: TrafficManager.Car = life.spawn_in_ring(STATION, settings.spawn_min_distance_m, settings.spawn_max_distance_m)
		if car == null:
			continue
		spawned += 1
		var p: Vector3 = car.node.position
		var d: float = Vector2(p.x - STATION.x, p.z - STATION.z).length()
		assert_true(d >= settings.spawn_min_distance_m - 6.0 and d <= settings.spawn_max_distance_m + 6.0, "car %.0f m away" % d)
		assert_true(float(CityRoads.nearest_lane(p)["distance"]) < 0.8, "car in a lane at %s" % p)
	assert_true(spawned > 4, "cars spawned")
	assert_true(life.traffic.get_car_count() <= life.traffic.get_target_count(), "never above the traffic cap")
	var expected: int = TrafficManager.compute_criminal_target(CrimeSystem.get_crime(0), TimeWeather.is_night, GameState.quality_level)
	assert_true(life.traffic.get_criminal_target() <= expected, "criminal target within CrimeSystem's formula")
	assert_true(life.traffic.get_criminal_target() > 0, "crime 85: criminal cars are about")
	assert_true(life.traffic.get_criminal_count() <= life.traffic.get_criminal_target(), "criminal cars within the target")


func test_traffic_and_district_follow_the_player() -> void:
	var life: DistrictLife = _spawn_life(STATION)
	life._physics_process(0.02)
	assert_eq(life.district, CityPlan.SOUTH_QUARTER)
	var seen: Array[int] = []
	life.district_changed.connect(func(d: int) -> void: seen.append(d))
	for at: Vector3 in [Vector3(500.0, 0.0, 530.0), Vector3(1560.0, 0.0, 790.0), Vector3(2400.0, 0.0, 1955.0)]:
		_player.global_position = at
		life._spawn_timer = 0.0
		life._physics_process(0.02)
		assert_eq(life.district, CityPlan.district_at(at), "district at %s" % at)
		assert_eq(life.traffic.district, life.district, "criminal cars by the crime level of that district")
		assert_eq(life.layout.district_index, life.district)
		for c: TrafficManager.Car in life.traffic.cars.duplicate():
			life.traffic.despawn_car(c)
		assert_true(life.fill_around(at) > 5, "traffic round %s" % at)
	assert_eq(seen.size(), 3, "district_changed for every border")


func test_crowd_on_the_streets_of_the_nearest_junction() -> void:
	var life: DistrictLife = _spawn_life(Vector3(1566.0, 0.0, 1785.0))
	life._physics_process(0.02)
	if not assert_not_null(life.crowd, "crowd placed"):
		return
	assert_eq(life.crowds.size(), 2, "people on both streets of the junction")
	var people: int = 0
	for c: PedestrianCrowd in life.crowds:
		people += c.peds.size()
		for p: PedestrianCrowd.Ped in c.peds:
			var near: Dictionary = CityRoads.nearest_link(c.to_global(c._map(p.pos)))
			var road: RoadNetwork.Road = CityRoads.get_network().links[int(near["link"])].road
			assert_true(float(near["distance"]) < road.half + road.sidewalk + 0.6, "a person on the pavement")
	assert_true(people > 10, "people")
	# A person on the roadway is reported in world positions (traffic brakes for him there).
	var c0: PedestrianCrowd = life.crowds[0]
	c0.peds[0].state = PedestrianCrowd.PedState.CROSS
	c0.peds[0].pos = Vector3(3.0, 0.0, 0.0)
	var want: Vector3 = c0.to_global(c0._map(Vector3(3.0, 0.0, 0.0)))
	var found: bool = false
	for q: Vector3 in life.get_road_positions():
		found = found or q.distance_to(want) < 0.5
	assert_true(found, "road position in world space")
	assert_eq(life.traffic.obstacle_provider, Callable(life, &"get_road_positions"), "traffic watches the crowds")


func test_crowd_moves_with_the_player_through_the_city() -> void:
	var life: DistrictLife = _spawn_life(Vector3(1566.0, 0.0, 1785.0))
	life._update_crowds(true)
	var first: PedestrianCrowd = life.crowd
	for at: Vector3 in [Vector3(560.0, 0.0, 1791.0), Vector3(1560.0, 0.0, 790.0)]:
		_player.global_position = at
		life._set_district(CityPlan.district_at(at))
		life._update_crowds(false)
		assert_true(life.crowd != null and life.crowd != first, "a new crowd at %s" % at)
		if life.crowd != null:
			assert_true(life.crowd.global_position.distance_to(at) < 200.0, "near the player")
			first = life.crowd
	assert_true(life.crowds.size() <= DistrictLife.CROWDS_MAX, "old crowds went away")


func test_court_boys_at_the_district_hoop() -> void:
	var life: DistrictLife = _spawn_life(Vector3(1420.0, 0.0, 1900.0))
	life._update_kids(_player.global_position)
	var court: BasketballCourt = life.court
	if not assert_not_null(court, "court boys"):
		return
	assert_false(court.build_geometry, "court surface and hoops come from the chunk")
	var rim: Vector3 = court.to_global(court.get_rim_position())
	var lot: Rect2 = life.layout.get_lot(&"lot_court")["rect"]
	assert_near(rim.z, lot.get_center().y, 0.01, "rim on the court's long axis")
	assert_near(rim.x, lot.end.x - 1.0 - 0.95, 0.01, "rim of the east hoop")
	assert_near(rim.y, BasketballCourt.RIM_HEIGHT, 0.01, "rim height")
	assert_true(lot.has_point(Vector2(court.global_position.x, court.global_position.z)), "half court inside the lot")
	assert_eq(life.lookouts.size(), life.layout.lookout_posts.size(), "lookouts at their posts")
	for lookout: GangLookout in life.lookouts:
		assert_true(lookout.watch_targets.has(_player), "lookouts watch the officer")
	# Far away nobody plays, and a neighbourhood whose gang is gone has no lookouts.
	CrimeSystem.arrest_boss(CrimeSystem.get_district_data(0).boss_id)
	CrimeSystem.set_crime(0, 10.0)
	life._update_kids(_player.global_position)
	assert_eq(life.lookouts.size(), 0, "no gang lookouts once the gang is gone")
	CrimeSystem.reset_state()
	life._update_kids(Vector3(600.0, 0.0, 600.0))
	assert_true(life.court == null or life.court != court, "the court boys are only there when he is near")


func test_view_ranges_and_crowd_follow_the_quality_preset() -> void:
	var saved_quality: int = GameState.quality_level
	for quality: int in [Constants.QUALITY_LOW, Constants.QUALITY_MEDIUM]:
		GameState.quality_level = quality
		var life: DistrictLife = _spawn_life(STATION)
		life._update_crowds(true)
		var count: int = life.pedestrian_count()
		assert_true(count > 8 and count <= Constants.QUALITY_PEDESTRIAN_CAP[quality], "crowd size %d for preset %d" % [count, quality])
		var there: int = 0
		var view: float = life.settings.pedestrian_view_by_quality[quality]
		for c: PedestrianCrowd in life.crowds:
			there += c.get_man_count()
			var meshes: Array[Node] = c.find_children("*", "MeshInstance3D", true, false)
			assert_true(not meshes.is_empty(), "the crowd has meshes")
			for mesh: Node in meshes:
				assert_near((mesh as GeometryInstance3D).visibility_range_end, view, 0.01, "people drawn within %.0f m" % view)
		assert_true(there <= count and there > count / 2, "%d of %d people" % [there, count])
		assert_near(life.signals.view_m, life.settings.traffic_light_view_by_quality[quality], 0.01, "signals drawn near the camera only")
		assert_eq(life.traffic.get_cap(), Constants.QUALITY_TRAFFIC_CAP[quality], "traffic cap of the preset")
		_drop()
	GameState.quality_level = saved_quality


func test_people_by_hour_district_crime_and_weather() -> void:
	var mix: PeopleMix = PeopleMix.load_default()
	var noon: int = mix.count(1, 12.0, CityPlan.DOWNTOWN, 40.0, 1.0)
	assert_true(noon > mix.count(1, 3.0, CityPlan.DOWNTOWN, 40.0, 1.0) * 2, "few people at night")
	assert_true(mix.count(1, 12.0, CityPlan.OUTSKIRTS, 40.0, 1.0) < noon / 3, "hardly anybody in the outskirts")
	assert_true(mix.count(1, 12.0, CityPlan.DOWNTOWN, 90.0, 1.0) < noon, "fewer people where crime rules")
	assert_true(mix.count(1, 12.0, CityPlan.DOWNTOWN, 0.0, 1.0) > noon, "more people in a clean district")
	assert_true(mix.count(1, 12.0, CityPlan.DOWNTOWN, 40.0, 0.3) < noon, "fewer people in a storm")
	assert_true(mix.count(1, 11.0, CityPlan.OLD_MARKET, 40.0, 1.0) > mix.count(1, 14.0, CityPlan.OLD_MARKET, 40.0, 1.0), "the market is busiest before noon")
	assert_true(mix.count(1, 15.1, CityPlan.INDUSTRIAL, 40.0, 1.0) > mix.count(1, 14.0, CityPlan.INDUSTRIAL, 40.0, 1.0), "the shift changes at three")


func test_traffic_mix_by_hour_and_district() -> void:
	var mix: TrafficMix = TrafficMix.load_default()
	assert_true(mix.density(8.0, CityPlan.DOWNTOWN) > mix.density(11.0, CityPlan.DOWNTOWN), "morning rush")
	assert_true(mix.density(17.0, CityPlan.DOWNTOWN) > mix.density(20.5, CityPlan.DOWNTOWN), "evening rush")
	assert_true(mix.density(3.0, CityPlan.DOWNTOWN) < 0.4, "empty streets at night")
	assert_true(mix.density(12.0, CityPlan.DOWNTOWN, TimeWeather.Weather.STORM) < mix.density(12.0, CityPlan.DOWNTOWN), "less traffic in a storm")
	assert_true(mix.weight(&"truck", CityPlan.INDUSTRIAL, 12.0) > mix.weight(&"truck", CityPlan.HILL, 12.0), "trucks in the industrial zone")
	assert_true(mix.weight(&"taxi", CityPlan.DOWNTOWN, 12.0) > mix.weight(&"taxi", CityPlan.OUTSKIRTS, 12.0), "taxis downtown")
	assert_true(mix.buses_run(12.0) and mix.buses_run(0.5), "buses by day and until one at night")
	assert_false(mix.buses_run(3.0), "no buses at three in the morning")


func test_bus_lines_drive_and_stop() -> void:
	var routes: Array[BusRoutes.Route] = BusRoutes.build_all()
	assert_eq(routes.size(), 3, "lines 1-3")
	var g: CityLaneGraph = CityRoads.get_graph()
	for r: BusRoutes.Route in routes:
		assert_true(r.stops.size() >= 6, "line %d has stops" % r.line)
		for i: int in r.lanes.size():
			var next: int = r.lanes[(i + 1) % r.lanes.size()]
			var here: int = r.lanes[i]
			assert_true(g.lane_next[here].has(next) or g.lane_left[here] == next or g.lane_right[here] == next,
					"line %d: lane %d leads on to %d" % [r.line, here, next])


func test_city_signal_times() -> void:
	var s: CitySignal = CitySignal.new()
	s.main_axis = StreetKit.AXIS_Z
	add_child(s)
	var saved: float = CitySignal.clock_s
	var green: Array[int] = [0, 0]
	for t: int in roundi(CitySignal.CYCLE_S):
		CitySignal.clock_s = float(t) + 0.5
		s._apply()
		var a: int = s.get_state(StreetKit.AXIS_Z)
		var b: int = s.get_state(StreetKit.AXIS_X)
		green[0] += 1 if a == TrafficLight.LightState.GREEN else 0
		green[1] += 1 if b == TrafficLight.LightState.GREEN else 0
		assert_true(a == TrafficLight.LightState.RED or b == TrafficLight.LightState.RED, "never both roads at second %d" % t)
	assert_eq(green, [30, 20] as Array[int], "30 s green for the main road, 20 s for the side street")
	TimeWeather.hour = 2.0
	s.blinks_at_night = true
	assert_true(s.is_flashing(), "small junctions blink at night")
	TimeWeather.hour = 9.0
	assert_false(s.is_flashing(), "not by day")
	CitySignal.clock_s = saved
	remove_child(s)
	s.queue_free()

extends TestCase
## LIFE traffic: red light stop, following distance, left turn yields, siren pull-over, honk, criminal car
## count (formula and cap), plates, camera feed ids.

const DT: float = 1.0 / 30.0
const HALF_X: float = 120.0
const HALF_Z: float = 90.0
const LANE_OFFSET: float = 1.75
const STOP_DISTANCE: float = 10.0


func _make(light: TrafficLight) -> TrafficManager:
	var tm: TrafficManager = TrafficManager.new()
	tm.set_seed(5)
	tm.feed_cameras = false
	add_child(tm)
	tm.set_physics_process(false)
	var graph: TrafficLaneGraph = TrafficLaneGraph.build_cross(Vector3.ZERO, HALF_X, HALF_Z, LANE_OFFSET, STOP_DISTANCE, 0, 11.0)
	var lights: Array[TrafficLight] = [light]
	tm.load_graph(graph, lights)
	return tm


func _make_light(phase: int) -> TrafficLight:
	var light: TrafficLight = TrafficLight.new()
	add_child(light)
	light.force_phase(phase, true)
	return light


## The approach lane of travel direction +X (first lane built by build_cross).
func _east_approach(tm: TrafficManager) -> TrafficManager.Lane:
	return tm.lanes[0]


func _run(tm: TrafficManager, seconds: float) -> void:
	var steps: int = roundi(seconds / DT)
	for i: int in steps:
		tm.step(DT)


func _cleanup(nodes: Array[Node]) -> void:
	for n: Node in nodes:
		if is_instance_valid(n):
			n.free()


func test_graph_shape() -> void:
	var g: TrafficLaneGraph = TrafficLaneGraph.build_cross(Vector3.ZERO, HALF_X, HALF_Z, LANE_OFFSET, STOP_DISTANCE, 0, 11.0)
	# 4 approach + 4 exit + 12 connectors.
	assert_eq(g.get_lane_count(), 20, "lane count")
	assert_eq(g.get_entry_lanes().size(), 4, "entry lanes")
	assert_eq(g.lane_next[0].size(), 3, "approach leads straight, right and left")
	var yields: int = 0
	for arr: PackedInt32Array in g.lane_yield:
		yields += arr.size()
	assert_eq(yields, 12, "every left turn yields to three lanes")
	# Right-hand traffic: eastbound lane is on the +Z side.
	assert_true(g.lane_points[0][0].z > 0.0, "eastbound lane on the right (+Z)")


func test_red_light_stop() -> void:
	var light: TrafficLight = _make_light(2)  # all red
	var tm: TrafficManager = _make(light)
	var lane: TrafficManager.Lane = _east_approach(tm)
	var car: TrafficManager.Car = tm.spawn_car(lane, 20.0, false, &"sedan")
	car.speed = 10.0
	_run(tm, 25.0)
	var stop_at: float = lane.stop_offset - lane.stop_margin
	assert_eq(car.lane, lane, "car is still on the approach lane at red")
	assert_true(car.offset <= stop_at + 0.05, "car stopped before the stop line (%.2f <= %.2f)" % [car.offset, stop_at])
	assert_true(car.offset > stop_at - 1.5, "car stopped close to the line (%.2f)" % car.offset)
	assert_near(car.speed, 0.0, 0.05, "car standing at red")
	assert_true(car.braking, "brake lights on while waiting")
	light.force_phase(0, true)  # X green
	_run(tm, 6.0)
	assert_true(car.lane != lane or car.offset > stop_at + 1.0, "car drives on at green")
	_cleanup([tm, light])


func test_following_distance() -> void:
	var light: TrafficLight = _make_light(2)
	var tm: TrafficManager = _make(light)
	var lane: TrafficManager.Lane = _east_approach(tm)
	var leader: TrafficManager.Car = tm.spawn_car(lane, 60.0, false, &"sedan")
	leader.max_speed = 0.0
	leader.speed = 0.0
	var follower: TrafficManager.Car = tm.spawn_car(lane, 5.0, false, &"taxi")
	follower.speed = 10.0
	var min_gap: float = INF
	for i: int in roundi(20.0 / DT):
		tm.step(DT)
		min_gap = minf(min_gap, leader.offset - follower.offset)
	assert_true(min_gap >= follower.gap_m - 0.3, "never closer than the gap (%.2f >= %.2f)" % [min_gap, follower.gap_m])
	assert_near(follower.speed, 0.0, 0.05, "follower stops behind the leader")
	assert_true(leader.offset - follower.offset < follower.gap_m + 1.5, "follower closes up (%.2f)" % (leader.offset - follower.offset))
	_cleanup([tm, light])


func test_left_turn_yields_to_oncoming() -> void:
	var light: TrafficLight = _make_light(0)  # X green
	var tm: TrafficManager = _make(light)
	var east: TrafficManager.Lane = tm.lanes[0]
	var west: TrafficManager.Lane = tm.lanes[2]
	# The eastbound left turn is the third connector of lane 0.
	var left: TrafficManager.Lane = east.next[2]
	assert_true(left.yield_to.has(west), "left turn yields to the oncoming approach")
	var turner: TrafficManager.Car = tm.spawn_car(east, east.length - 6.0, false, &"sedan")
	turner.next_lane = left
	turner.speed = 0.0
	var oncoming: TrafficManager.Car = tm.spawn_car(west, west.length - 25.0, false, &"sedan")
	oncoming.speed = 10.0
	oncoming.max_speed = 10.0
	tm.step(DT)
	_run(tm, 0.5)
	assert_eq(turner.lane, east, "turner waits while the oncoming car comes")
	_cleanup([tm, light])


func test_siren_pull_over_and_player_block() -> void:
	var light: TrafficLight = _make_light(0)
	var tm: TrafficManager = _make(light)
	var lane: TrafficManager.Lane = _east_approach(tm)
	var police: FakePolice = FakePolice.new()
	add_child(police)
	tm.player = police
	var car: TrafficManager.Car = tm.spawn_car(lane, 30.0, false, &"sedan")
	car.sleepy = false
	car.speed = 8.0
	police.global_position = car.node.position + Vector3(-20.0, 0.0, 0.0)
	police.siren = true
	_run(tm, 6.0)
	assert_true(car.pulling_over, "car pulls over for the siren")
	assert_near(car.lateral, tm.tuning.pull_over_offset_m, 0.06, "car moved to the right")
	assert_near(car.speed, 0.0, 0.1, "car stopped at the side")
	police.siren = false
	police.global_position = Vector3(500.0, 0.0, 500.0)
	_run(tm, 3.0)
	assert_false(car.pulling_over, "car returns to its lane after the siren")
	# The player car standing in front blocks the way: brake, then honk.
	var car2: TrafficManager.Car = tm.spawn_car(tm.lanes[4], 10.0, false, &"sedan")
	car2.speed = 6.0
	var honks: Array[StringName] = []
	tm.honked.connect(func(id: StringName) -> void: honks.append(id))
	police.global_position = car2.node.position + _dir(car2) * 14.0
	_run(tm, 6.0)
	assert_near(car2.speed, 0.0, 0.1, "car stops behind the player car")
	assert_true(honks.has(car2.id), "car honks when blocked")
	_cleanup([tm, light, police])


func _dir(car: TrafficManager.Car) -> Vector3:
	var c: Curve3D = car.lane.curve
	return (c.sample_baked(car.lane.length) - c.sample_baked(0.0)).normalized()


func test_criminal_count_formula_and_cap() -> void:
	for level: int in [Constants.QUALITY_LOW, Constants.QUALITY_MEDIUM, Constants.QUALITY_HIGH]:
		var half: int = floori(float(Constants.QUALITY_TRAFFIC_CAP[level]) * Constants.CRIMINAL_CARS_MAX_FRACTION)
		for crime: float in [0.0, 1.0, 10.0, 35.0, 50.0, 60.0, 85.0, 90.0, 100.0]:
			for night: bool in [false, true]:
				var expected: int = 0 if crime <= 0.0 else mini(ceili(crime * (0.12 if night else 0.08)), half)
				var got: int = TrafficManager.compute_criminal_target(crime, night, level)
				assert_eq(got, expected, "criminal cars crime %.0f night %s level %d" % [crime, night, level])
				assert_eq(got, CrimeSystem.compute_criminal_car_count(crime, night, level), "same as CrimeSystem")
				assert_true(got <= half, "never more than half the cap")
	# South Quarter by day at 85: ceil(6.8) = 7 (partA table); at night 11 -> capped at 7 on Low.
	assert_eq(TrafficManager.compute_criminal_target(85.0, false, Constants.QUALITY_MEDIUM), 7, "85 by day")
	assert_eq(TrafficManager.compute_criminal_target(85.0, true, Constants.QUALITY_MEDIUM), 11, "85 at night")
	assert_eq(TrafficManager.compute_criminal_target(85.0, true, Constants.QUALITY_LOW), 7, "85 at night, low cap")


func test_criminal_cars_follow_target() -> void:
	var light: TrafficLight = _make_light(0)
	var tm: TrafficManager = _make(light)
	tm.max_cars_override = 20
	tm.start_auto(true)
	assert_eq(tm.get_car_count(), 20, "filled to the target")
	tm.apply_criminal_target(6, true)
	assert_eq(tm.get_criminal_count(), 6, "six criminal cars")
	tm.apply_criminal_target(2, true)
	assert_eq(tm.get_criminal_count(), 2, "down to two")
	var crime: float = CrimeSystem.get_crime(tm.district)
	var expected: int = mini(CrimeSystem.get_criminal_car_count(tm.district, TimeWeather.is_night, GameState.quality_level), 10)
	tm.refresh_criminals(true)
	assert_eq(tm.get_criminal_count(), expected, "follows CrimeSystem (crime %.0f)" % crime)
	for car: TrafficManager.Car in tm.cars:
		if car.criminal:
			var row: Dictionary = CriminalCars.get_type(car.criminal_type)
			assert_near(car.max_speed, car.lane.speed_limit * float(row["speed"]), 0.01, "%s drives at its own speed" % car.criminal_type)
			assert_true((row["vehicles"] as Array).has(car.type), "%s is a %s" % [car.criminal_type, car.type])
			assert_true((car.node as TrafficCar).model.is_seat_shown(0), "somebody drives it")
	_cleanup([tm, light])


func test_red_light_crime_signal() -> void:
	var light: TrafficLight = _make_light(2)
	var tm: TrafficManager = _make(light)
	var police: FakePolice = FakePolice.new()
	add_child(police)
	tm.player = police
	var lane: TrafficManager.Lane = _east_approach(tm)
	var car: TrafficManager.Car = tm.spawn_car(lane, lane.length - 30.0)
	tm.set_criminal(car, true, CriminalCars.STOLEN)
	car.run_red = true
	car.speed = 9.0
	police.global_position = car.node.position + Vector3(0.0, 0.0, 12.0)
	var seen: Array[StringName] = []
	tm.traffic_crime_witnessed.connect(func(_id: StringName, _plate: String, crime: StringName, _p: Vector3) -> void: seen.append(crime))
	_run(tm, 4.0)
	assert_true(seen.has(TrafficManager.CRIME_RED_LIGHT), "running the red light is reported")
	_cleanup([tm, light, police])


func test_plates_and_ids() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	var regex: RegEx = RegEx.create_from_string("^[1-9][0-9]{2}-[\u05d0-\u05ea][0-9]{2}$")
	for i: int in 50:
		var plate: String = TrafficManager.make_plate(rng)
		assert_true(regex.search(plate) != null, "plate format %s" % plate)
	var light: TrafficLight = _make_light(0)
	var tm: TrafficManager = _make(light)
	var a: TrafficManager.Car = tm.spawn_car(tm.lanes[0], 10.0)
	var b: TrafficManager.Car = tm.spawn_car(tm.lanes[0], 40.0)
	assert_true(a.id != b.id, "unique car ids")
	tm.despawn_car(a)
	assert_eq(tm.get_car_count(), 1, "despawned")
	_cleanup([tm, light])


## Stand-in for the police car: position + is_siren_on().
class FakePolice:
	extends Node3D
	var siren: bool = false

	func is_siren_on() -> bool:
		return siren


func _real_vehicle(type: StringName, at: Vector3, heading: Vector3) -> DrivableVehicle:
	var vehicle: DrivableVehicle = DrivableVehicle.create(type, true)
	add_child(vehicle)
	vehicle.freeze = true
	vehicle.global_transform = Transform3D(Basis.looking_at(heading, Vector3.UP, true), at)
	return vehicle


## A roadblock across the lane stops the traffic; a car that stands at the side is passed; nobody drives over spikes.
func test_brakes_for_real_vehicles_and_hazards() -> void:
	var light: TrafficLight = _make_light(0)
	var tm: TrafficManager = _make(light)
	var car: TrafficManager.Car = tm.spawn_car(_east_approach(tm), 8.0, false, &"sedan")
	car.speed = 9.0
	var dir: Vector3 = _dir(car)
	var start: Vector3 = car.node.position
	var block: DrivableVehicle = _real_vehicle(&"new_cruiser", start + dir * 34.0, dir.cross(Vector3.UP))
	var honks: Array[StringName] = []
	tm.honked.connect(func(id: StringName) -> void: honks.append(id))
	_run(tm, 9.0)
	var gap: float = (block.global_position - car.node.position).dot(dir) - car.half_length - block.spec.width * 0.5
	assert_near(car.speed, 0.0, 0.1, "stops at the roadblock")
	assert_true(gap > 2.0 and gap < 5.0, "in front of it (%.1f m)" % gap)
	assert_true(honks.has(car.id), "and honks")
	# The police car moves to the side of the road: he passes it on the left, slowly.
	block.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP, true), start + dir * 34.0 + dir.cross(Vector3.UP) * 1.75)
	var widest: Array[float] = [0.0]
	for i: int in 240:
		tm.step(DT)
		widest[0] = minf(widest[0], car.lateral)
	assert_true((car.node.position - block.global_position).dot(dir) > 6.0, "passes it")
	assert_true(widest[0] < -0.3 and widest[0] > -tm.tuning.pass_left_m - 0.1, "to the left (%.2f)" % widest[0])
	assert_near(car.lateral, 0.0, 0.1, "and comes back into the lane")
	block.free()
	var strip: SpikeStrip = SpikeStrip.new()
	add_child(strip)
	var second: TrafficManager.Car = tm.spawn_car(_east_approach(tm), 5.0, false, &"sedan")
	second.speed = 9.0
	strip.global_position = second.node.position + dir * 40.0
	strip.deploy()
	tm._real_timer = 0.0
	_run(tm, 8.0)
	assert_near(second.speed, 0.0, 0.1, "stops at the spikes")
	assert_true((strip.global_position - second.node.position).dot(dir) > second.half_length + 1.5, "before the strip")
	_cleanup([tm, light, strip])

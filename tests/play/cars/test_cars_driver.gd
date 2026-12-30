extends TestCase
## The driver AI on the South Quarter's street grid (flat ground, no buildings, no traffic): drives to a place,
## patrols on the lanes, follows, blocks a street, pulls over, flees from a passive player and is stopped.

const LAYOUT_PATH: String = "res://data/districts/layout/south_quarter_layout.tres"
const TICKS: int = 60

var _world: Node3D = null
var _net: RoadNetwork = null


func before_each() -> void:
	_world = Node3D.new()
	add_child(_world)
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = Constants.PHYSICS_LAYER_WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1400.0, 1.0, 1400.0)
	shape.shape = box
	shape.position = Vector3(1500.0, -0.5, 2000.0)
	ground.add_child(shape)
	_world.add_child(ground)
	var layout: DistrictLayout = load(LAYOUT_PATH) as DistrictLayout
	var graph: DistrictTrafficGraph = DistrictTrafficGraph.build(layout, 1.75, 11.0, 11.0)
	_net = RoadNetwork.from_graph(graph.graph, layout.streets, graph.junctions)
	RoadNetwork.set_active(_net)
	RoadDriver.set_focus(null)
	TimeWeather.set_wetness_immediate(0.0)


func after_each() -> void:
	RoadNetwork.set_active(null)
	_world.queue_free()
	_world = null
	await get_tree().process_frame


func _spawn(type: StringName, at: Vector3, heading: Vector3, ai: bool = true) -> DrivableVehicle:
	var car: DrivableVehicle = DrivableVehicle.create(type, ai)
	car.name = String(type).to_pascal_case() + str(_world.get_child_count())
	_world.add_child(car)
	car.global_transform = Transform3D(Basis.looking_at(heading, Vector3.UP, true), at + Vector3.UP * 0.05)
	return car


## A place on the lane nearest to [param at] running along [param heading].
func _on_lane(at: Vector3, heading: Vector3) -> Vector3:
	return _net.nearest_lane(at, heading, true).position


func _run(seconds: float, each: Callable = Callable()) -> float:
	var t: float = 0.0
	while t < seconds:
		await get_tree().physics_frame
		t += 1.0 / float(TICKS)
		if each.is_valid() and each.call(t) == true:
			break
	return t


func test_network_knows_streets_and_ways() -> void:
	var a: Vector3 = Vector3(1200.0, 0.0, 1793.0)
	var spot: RoadNetwork.Spot = _net.nearest_lane(a, Vector3.RIGHT)
	assert_true(spot.direction.dot(Vector3.RIGHT) > 0.99, "lane runs my way")
	assert_eq(spot.lane.street, &"street_4", "street 4")
	var route: RoadNetwork.Route = _net.find_route(a, Vector3.RIGHT, Vector3(1560.0, 0.0, 2150.0))
	assert_false(route.is_empty(), "a way exists")
	assert_true(route.length > 600.0 and route.length < 1100.0, "sensible length %.0f" % route.length)
	assert_true(route.points[route.points.size() - 1].distance_to(Vector3(1560.0, 0.0, 2150.0)) < 6.0, "ends at the goal")
	var around: RoadNetwork.Route = _net.find_route(a, Vector3.RIGHT, Vector3(1150.0, 0.0, 1791.0))
	assert_true(around.length > 100.0, "to a place behind him he goes round the block (%.0f m)" % around.length)
	assert_true(has_hebrew_letter(_net.street_name(&"street_4")), "street name in Hebrew")


func test_goes_to_a_place_over_the_streets() -> void:
	var car: DrivableVehicle = _spawn(&"new_cruiser", _on_lane(Vector3(1200.0, 0.0, 1791.0), Vector3.RIGHT), Vector3.RIGHT)
	var driver: RoadDriver = RoadDriver.hire(car, DriverProfile.make_officer(9.0), VehicleModel.Who.POLICE)
	var goal: Vector3 = Vector3(1562.0, 0.0, 2080.0)
	var done: Array[StringName] = []
	driver.behaviour_done.connect(func(_id: StringName, result: StringName) -> void: done.append(result))
	driver.go_to(goal, true)
	var worst: Array[float] = [0.0]
	var t: float = await _run(60.0, func(now: float) -> bool:
		var off: float = _net.nearest_lane(car.global_position).distance
		worst[0] = maxf(worst[0], off)
		if OS.get_environment("CARS_PRINT") == "1" and roundi(now * 60.0) % 60 == 0:
			print("   t=%4.1f pos=(%.0f,%.0f) v=%.0f target=%.0f off=%.1f lat=%.1f left=%.0f" % [now, car.global_position.x, car.global_position.z,
					car.get_speed_kmh(), driver.target_speed * 3.6, off, driver.lateral, driver.path_left()])
		return not done.is_empty())
	print("        %.0f m in %.1f s, farthest from a lane %.1f m" % [650.0, t, worst[0]])
	assert_eq(done, [DriveBehaviour.RESULT_ARRIVED] as Array[StringName], "arrived")
	assert_true(car.global_position.distance_to(goal) < 9.0, "stands at the goal (%.1f m)" % car.global_position.distance_to(goal))
	assert_true(worst[0] < 5.0, "stays on the road (%.1f m)" % worst[0])
	assert_true(car.is_siren_on(), "with the siren")
	assert_eq(car.damage.points_lost, 0.0, "no scratch")


func test_patrol_keeps_to_the_lanes() -> void:
	var car: DrivableVehicle = _spawn(&"sedan", _on_lane(Vector3(1400.0, 0.0, 1955.0), Vector3.LEFT), Vector3.LEFT)
	var driver: RoadDriver = RoadDriver.hire(car)
	driver.patrol()
	var worst: Array[float] = [0.0, 0.0]
	var driven: Array[float] = [0.0]
	await _run(45.0, func(_now: float) -> bool:
		worst[0] = maxf(worst[0], _net.nearest_lane(car.global_position, car.global_basis.z).distance)
		worst[1] = maxf(worst[1], car.get_speed_kmh())
		driven[0] += car.get_speed_mps() / float(TICKS)
		return false)
	print("        %.0f m, off the lane at most %.1f m, top %.0f km/h" % [driven[0], worst[0], worst[1]])
	assert_true(driven[0] > 250.0, "drives on (%.0f m)" % driven[0])
	assert_true(worst[0] < 2.2, "in his lane (%.1f m)" % worst[0])
	assert_true(worst[1] < 50.0, "at the speed limit (%.0f km/h)" % worst[1])


func test_follows_another_car_and_stops_behind_it() -> void:
	var at: Vector3 = _on_lane(Vector3(1200.0, 0.0, 1791.0), Vector3.RIGHT)
	var lead: DrivableVehicle = _spawn(&"sedan", at, Vector3.RIGHT)
	var tail: DrivableVehicle = _spawn(&"unmarked_car", at - Vector3.RIGHT * 14.0, Vector3.RIGHT)
	var leader: RoadDriver = RoadDriver.hire(lead)
	leader.go_to(Vector3(1562.0, 0.0, 1850.0))
	RoadDriver.hire(tail, DriverProfile.make(DriverProfile.CONVOY)).follow(lead, 7.0)
	var gaps: Array[float] = [INF, 0.0]
	await _run(60.0, func(now: float) -> bool:
		var d: float = lead.global_position.distance_to(tail.global_position)
		if now > 6.0:
			gaps[0] = minf(gaps[0], d)
			gaps[1] = maxf(gaps[1], d)
		return leader.behaviour == null and tail.get_speed_mps() < 0.2)
	print("        gap %.1f .. %.1f m" % gaps)
	assert_true(gaps[0] > 5.5, "never touches (%.1f)" % gaps[0])
	assert_true(gaps[1] < 45.0, "stays close (%.1f)" % gaps[1])
	assert_true(lead.global_position.distance_to(tail.global_position) < 18.0, "stops behind")
	assert_eq(lead.damage.points_lost + tail.damage.points_lost, 0.0, "no scratch")


func test_pulls_over_and_drives_on() -> void:
	var car: DrivableVehicle = _spawn(&"pickup", _on_lane(Vector3(1330.0, 0.0, 1955.0), Vector3.RIGHT), Vector3.RIGHT)
	var driver: RoadDriver = RoadDriver.hire(car)
	driver.patrol()
	await _run(4.0)
	var stop: PullOverBehaviour = driver.pull_over()
	await _run(20.0, func(_t: float) -> bool: return stop.in_place)
	assert_true(stop.in_place, "stands")
	var spot: RoadNetwork.Spot = _net.nearest_lane(car.global_position, car.global_basis.z, true)
	var right: float = (car.global_position - spot.position).dot(spot.direction.cross(Vector3.UP))
	assert_true(right > 1.8, "at the right curb (%.1f m)" % right)
	assert_eq(car.get_indicator(), 3, "hazard lights")
	stop.release(driver)
	await _run(6.0)
	assert_true(car.get_speed_kmh() > 12.0, "drives on (%.0f km/h)" % car.get_speed_kmh())


func test_stops_for_a_man_on_the_road() -> void:
	var car: DrivableVehicle = _spawn(&"new_cruiser", _on_lane(Vector3(1330.0, 0.0, 1955.0), Vector3.RIGHT), Vector3.RIGHT)
	var driver: RoadDriver = RoadDriver.hire(car, DriverProfile.make(DriverProfile.GETAWAY))
	var man: CharacterBody3D = CharacterBody3D.new()
	man.collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	man.add_child(shape)
	_world.add_child(man)
	# A row of people right across the road.
	man.global_position = _on_lane(Vector3(1430.0, 0.0, 1955.0), Vector3.RIGHT)
	for i: int in range(-4, 5):
		var other: CharacterBody3D = man.duplicate() as CharacterBody3D
		_world.add_child(other)
		other.global_position = man.global_position + Vector3(0.0, 0.0, float(i) * 1.6)
	driver.flee([])
	var nearest: Array[float] = [INF]
	await _run(12.0, func(_t: float) -> bool:
		nearest[0] = minf(nearest[0], man.global_position.x - car.global_position.x - car.spec.length * 0.5)
		return false)
	assert_true(nearest[0] > 0.8, "even a fugitive does not drive into people (%.1f m)" % nearest[0])


func test_blocks_a_street() -> void:
	var car: DrivableVehicle = _spawn(&"new_cruiser", _on_lane(Vector3(1330.0, 0.0, 1955.0), Vector3.RIGHT), Vector3.RIGHT)
	var driver: RoadDriver = RoadDriver.hire(car, DriverProfile.make_officer(8.0))
	var b: BlockBehaviour = driver.block(Vector3(1560.0, 0.0, 2000.0), Vector3.BACK)
	b.deadline_s = 0.0
	var t: float = await _run(60.0, func(_t: float) -> bool: return b.in_place)
	assert_true(b.in_place, "in place after %.0f s" % t)
	assert_true(car.global_position.distance_to(Vector3(1560.0, 0.0, 2000.0)) < 4.5, "at the place (%.1f m)" % car.global_position.distance_to(
			Vector3(1560.0, 0.0, 2000.0)))
	assert_true(absf(car.global_basis.z.dot(Vector3.BACK)) < 0.5, "across the street (%.2f)" % absf(car.global_basis.z.dot(Vector3.BACK)))


func test_on_rails_far_from_the_player_and_physical_near_him() -> void:
	var focus: Node3D = Node3D.new()
	_world.add_child(focus)
	focus.global_position = Vector3(1100.0, 0.0, 2280.0)
	RoadDriver.set_focus(focus)
	var car: DrivableVehicle = _spawn(&"sedan", _on_lane(Vector3(1330.0, 0.0, 1791.0), Vector3.RIGHT), Vector3.RIGHT)
	var driver: RoadDriver = RoadDriver.hire(car)
	driver.patrol()
	await _run(8.0)
	assert_false(car.simulated, "on rails")
	assert_true(car.get_speed_mps() > 5.0, "still drives (%.1f)" % car.get_speed_mps())
	assert_true(_net.nearest_lane(car.global_position).distance < 1.0, "on its lane")
	var before: Vector3 = car.global_position
	focus.global_position = car.global_position + Vector3(10.0, 0.0, 10.0)
	await _run(1.0)
	assert_true(car.simulated, "real again near the player")
	assert_true(car.global_position.distance_to(before) > 4.0 and car.get_speed_mps() > 4.0, "without a stop")
	RoadDriver.set_focus(null)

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

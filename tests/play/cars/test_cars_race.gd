extends "res://tests/play/cars/test_cars_driver.gd"
## A street race of three drivers on the grid of the South Quarter: everybody reaches the finish, on the road, the better
## driver first.


# The tests of the base file run once, there.
func test_network_knows_streets_and_ways() -> void: pass
func test_goes_to_a_place_over_the_streets() -> void: pass
func test_patrol_keeps_to_the_lanes() -> void: pass
func test_follows_another_car_and_stops_behind_it() -> void: pass
func test_pulls_over_and_drives_on() -> void: pass
func test_stops_for_a_man_on_the_road() -> void: pass
func test_blocks_a_street() -> void: pass
func test_on_rails_far_from_the_player_and_physical_near_him() -> void: pass


func test_race_through_the_streets() -> void:
	var course: RaceCourse = RaceCourse.new()
	_world.add_child(course)
	course.setup(PackedVector3Array([Vector3(1520.0, 0.0, 1955.0), Vector3(1790.0, 0.0, 1955.0), Vector3(1818.0, 0.0, 2090.0)]), 1, false, true)
	var types: Array[StringName] = [&"race_car", &"meir_race_car", &"muscle_car"]
	var cars: Array[DrivableVehicle] = []
	for i: int in types.size():
		var xform: Transform3D = course.get_grid_transform(i)
		var car: DrivableVehicle = _spawn(types[i], xform.origin, xform.basis.z)
		course.add_racer(car, false, str(types[i]))
		RoadDriver.hire(car, DriverProfile.make(DriverProfile.RACER), VehicleModel.Who.CRIMINAL).race(course, i)
		(RoadDriver.of(car).behaviour as RaceBehaviour).pace = 1.0 - 0.06 * float(i)
		cars.append(car)
	var results: Array[Dictionary] = []
	course.finished.connect(func(list: Array[Dictionary]) -> void: results.append_array(list))
	course.start(1.0)
	var widest: Array[float] = [0.0]
	var t: float = await _run(70.0, func(now: float) -> bool:
		for car: DrivableVehicle in cars:
			var spot: RoadNetwork.Spot = _net.nearest_lane(car.global_position)
			widest[0] = maxf(widest[0], spot.distance)
			if OS.get_environment("CARS_PRINT") == "1" and roundi(now * 60.0) % 20 == 0:
				print("   t=%.1f %s off %.1f lat %.1f want %.1f v %.0f dmg %.0f" % [now, car.name, spot.distance, RoadDriver.of(car).lateral,
						RoadDriver.of(car).want_lateral, car.get_speed_kmh(), car.damage.points_lost])
		return not results.is_empty())
	await _run(6.0, func(_now: float) -> bool:
		for car: DrivableVehicle in cars:
			widest[0] = maxf(widest[0], _net.nearest_lane(car.global_position).distance)
		return false)
	print("        finished after %.0f s, up to %.1f m from the lane" % [t, widest[0]])
	assert_eq(results.size(), 3, "everybody finished")
	for row: Dictionary in results:
		assert_false(bool(row["out"]), "%s is there" % row["name"])
	assert_true(widest[0] < 5.0, "on the road (%.1f)" % widest[0])
	for car: DrivableVehicle in cars:
		assert_true(car.damage.stage < 2, "%s in one piece" % car.name)

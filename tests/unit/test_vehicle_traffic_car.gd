extends TestCase
## Traffic car: the shared vehicle model without physics - types, draw calls, paint, people, lamps, wheels.

const TRAFFIC_SCENE_PATH: String = "res://vehicles/traffic_car.tscn"
const MAX_DRAW_CALLS: int = 2


func _make(node_name: String = "Car001") -> TrafficCar:
	var car: TrafficCar = (load(TRAFFIC_SCENE_PATH) as PackedScene).instantiate() as TrafficCar
	car.name = node_name
	add_child(car)
	return car


func test_types_draw_calls_and_lamps() -> void:
	var car: TrafficCar = _make()
	assert_true(TrafficCar.PLAIN_TYPES.has(car.spec.id), "a plain node is an ordinary car: %s" % car.spec.id)
	assert_true(car.get_draw_call_count() > 0 and car.get_draw_call_count() <= MAX_DRAW_CALLS, "draw calls %d" % car.get_draw_call_count())
	car.set_variant(TrafficCar.Variant.TAXI)
	assert_eq(car.spec.id, &"taxi", "taxi")
	var yellow: Color = car.model.paint_a
	car.set_paint_color(Color(0.1, 0.5, 0.1))
	assert_eq(car.model.paint_a, yellow, "a taxi stays yellow")
	car.set_vehicle_type(&"city_bus")
	assert_eq(car.spec.id, &"city_bus", "bus")
	assert_true(car.get_draw_call_count() <= MAX_DRAW_CALLS, "bus draw calls")
	car.set_brake_lights(true)
	assert_eq(car.model.lamps.y, 1.0, "brake lights on")
	car.set_brake_lights(false)
	assert_eq(car.model.lamps.y, 0.0, "brake lights off")
	car.set_indicator(2)
	assert_eq(car.model.lamps.w, 2.0, "right indicator")
	car.free()


func test_people_and_wheels() -> void:
	var car: TrafficCar = _make("Car002")
	car.set_vehicle_type(&"sedan", Color(0.3, 0.1, 0.1))
	assert_eq(car.model.paint_a, Color(0.3, 0.1, 0.1), "paint")
	car.set_people(3)
	assert_true(car.model.is_seat_shown(0) and car.model.is_seat_shown(2) and not car.model.is_seat_shown(3), "three people")
	car.roll(1.0, 0.2)
	assert_near(car.model.wheels.x, 1.0 / car.spec.wheel_radius, 0.001, "wheels turn with the road")
	assert_near(car.model.wheels.y, 0.2, 0.001, "front wheels steer")
	var other: TrafficCar = _make("Car003")
	other.set_vehicle_type(&"sedan")
	assert_true(other.model.near.mesh == car.model.near.mesh, "meshes are shared per type")
	car.free()
	other.free()


func test_a_street_of_plain_nodes_shows_a_mix() -> void:
	var seen: Dictionary = {}
	for i: int in 60:
		seen[TrafficCar.PLAIN_TYPES[absi(("Car%03d" % i).hash()) % TrafficCar.PLAIN_TYPES.size()]] = true
	assert_true(seen.size() >= 4, "%d kinds" % seen.size())

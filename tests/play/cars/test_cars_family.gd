extends TestCase
## Every type of the vehicle family: builds, stands, drives 100 m, brakes and turns with real physics - all of them
## at once, side by side.

const LANE_M: float = 14.0
const GROUND_M: float = 3000.0

var _world: Node3D = null
var _cars: Array[DrivableVehicle] = []


func before_each() -> void:
	_cars.clear()
	_world = Node3D.new()
	add_child(_world)
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = Constants.PHYSICS_LAYER_WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(GROUND_M, 1.0, GROUND_M)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	_world.add_child(ground)


func after_each() -> void:
	_world.queue_free()
	_world = null


func _spawn_all() -> void:
	for i: int in VehicleCatalog.IDS.size():
		var car: DrivableVehicle = DrivableVehicle.create(VehicleCatalog.IDS[i], true)
		car.position = Vector3(LANE_M * (float(i) - 20.0), 0.05, 0.0)
		_world.add_child(car)
		_cars.append(car)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func test_every_type_drives_100_m_brakes_and_turns() -> void:
	_spawn_all()
	assert_eq(_cars.size(), 40, "types")
	await _ticks(60)
	for car: DrivableVehicle in _cars:
		var touching: int = 0
		for wheel: VehicleWheel3D in car.wheels:
			touching += 1 if wheel.is_in_contact() else 0
		assert_eq(touching, car.wheels.size(), "%s stands on all wheels" % car.vehicle_type)
		assert_true(absf(car.global_position.y) < 0.08, "%s stands at ground level (%.3f)" % [car.vehicle_type, car.global_position.y])
		assert_true(car.global_basis.y.y > 0.999, "%s stands upright" % car.vehicle_type)
	# 100 m straight.
	var time_100: Dictionary[StringName, float] = {}
	var speed_100: Dictionary[StringName, float] = {}
	for car: DrivableVehicle in _cars:
		car.set_drive_input(1.0, 0.0, 0.0, false)
	var t: int = 0
	while time_100.size() < _cars.size() and t < 60 * 40:
		t += 1
		await get_tree().physics_frame
		for car: DrivableVehicle in _cars:
			if not time_100.has(car.vehicle_type) and car.global_position.z >= 100.0:
				time_100[car.vehicle_type] = float(t) / 60.0
				speed_100[car.vehicle_type] = car.get_speed_kmh()
	for car: DrivableVehicle in _cars:
		assert_true(time_100.has(car.vehicle_type), "%s drives 100 m (got %.0f m)" % [car.vehicle_type, car.global_position.z])
		assert_true(absf(car.global_position.x - LANE_M * (float(_cars.find(car)) - 20.0)) < 3.0, "%s keeps straight" % car.vehicle_type)
	# Brake to a stop.
	var from: Dictionary[StringName, Vector2] = {}
	for car: DrivableVehicle in _cars:
		from[car.vehicle_type] = Vector2(car.global_position.z, car.get_speed_kmh())
		car.set_drive_input(0.0, 1.0, 0.0, false)
	var stopped: Dictionary[StringName, float] = {}
	t = 0
	while stopped.size() < _cars.size() and t < 60 * 12:
		t += 1
		await get_tree().physics_frame
		for car: DrivableVehicle in _cars:
			if not stopped.has(car.vehicle_type) and car.get_speed_kmh() < 2.0:
				stopped[car.vehicle_type] = car.global_position.z - from[car.vehicle_type].x
				car.set_drive_input(0.0, 0.0, 0.0, true)
	for car: DrivableVehicle in _cars:
		assert_true(stopped.has(car.vehicle_type), "%s brakes to a stop" % car.vehicle_type)
		assert_true(car.global_basis.y.y > 0.98, "%s is upright after braking" % car.vehicle_type)
		if "--print" in OS.get_cmdline_user_args() or OS.get_environment("CARS_PRINT") == "1":
			print("  %-20s 100 m %5.1f s at %4.0f km/h, stop from %4.0f km/h in %5.1f m" % [car.vehicle_type, time_100.get(car.vehicle_type, 0.0),
					speed_100.get(car.vehicle_type, 0.0), from[car.vehicle_type].y, stopped.get(car.vehicle_type, 0.0)])


func test_every_type_turns_at_town_speed_without_rolling_over() -> void:
	_spawn_all()
	# Room for the circles: one row each 60 m.
	for i: int in _cars.size():
		_cars[i].global_position = Vector3(80.0 * float(i % 8), 0.05, 80.0 * float(i / 8))
	await _ticks(20)
	var turned: Dictionary[StringName, float] = {}
	var last: Dictionary[StringName, float] = {}
	for car: DrivableVehicle in _cars:
		turned[car.vehicle_type] = 0.0
		last[car.vehicle_type] = car.global_rotation.y
	for step: int in 60 * 7:
		for car: DrivableVehicle in _cars:
			var slow: bool = car.get_speed_kmh() > minf(35.0, car.tuning.max_speed_kmh * 0.8)
			car.set_drive_input(0.0 if slow else 0.6, 0.0, 1.0, false)
		await get_tree().physics_frame
		for car: DrivableVehicle in _cars:
			turned[car.vehicle_type] += angle_difference(last[car.vehicle_type], car.global_rotation.y)
			last[car.vehicle_type] = car.global_rotation.y
	for car: DrivableVehicle in _cars:
		assert_true(turned[car.vehicle_type] > 0.9, "%s turns left (%.2f rad)" % [car.vehicle_type, turned[car.vehicle_type]])
		assert_true(car.global_basis.y.y > 0.95, "%s does not roll over" % car.vehicle_type)
		if OS.get_environment("CARS_PRINT") == "1":
			print("  %-20s turned %5.1f rad in 7 s at %4.0f km/h, lean %5.1f deg" % [car.vehicle_type, turned[car.vehicle_type], car.get_speed_kmh(),
					rad_to_deg(car.get_lean())])

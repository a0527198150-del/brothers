extends TestCase
## Police car (vehicles/police_car.tscn): builds, settles on its wheels, drives with simulated input,
## steers the right way, reverses, siren toggles / tones, exit signal, wet grip, night headlights.

const CAR_SCENE_PATH: String = "res://vehicles/police_car.tscn"
const SETTLE_TICKS: int = 30
const DRIVE_SECONDS: float = 3.0
const MIN_SPEED_KMH: float = 30.0
const STEER_SECONDS: float = 2.0
const MIN_TURN_RAD: float = 0.2
const REVERSE_SECONDS: float = 2.0
const GROUND_SIZE_M: float = 600.0
const RELEASED_ACTIONS: Array[StringName] = [
	&"throttle", &"brake", &"steer_left", &"steer_right", &"handbrake", &"siren_toggle", &"siren_tone",
	&"horn", &"exit_vehicle", &"vehicle_camera"]

var _world: Node3D = null
var _car: PoliceCar = null
var _events: Array = []


func before_each() -> void:
	_events.clear()
	_world = Node3D.new()
	add_child(_world)
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = Constants.PHYSICS_LAYER_WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(GROUND_SIZE_M, 1.0, GROUND_SIZE_M)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(shape)
	_world.add_child(ground)
	_car = (load(CAR_SCENE_PATH) as PackedScene).instantiate() as PoliceCar
	_car.position = Vector3(0.0, 0.05, 0.0)
	_world.add_child(_car)


func after_each() -> void:
	for action: StringName in RELEASED_ACTIONS:
		Input.action_release(action)
	if _world != null:
		_world.queue_free()
	_world = null
	_car = null


func test_builds_body_wheels_lights_and_text() -> void:
	assert_eq(_car.wheels.size(), 4, "wheel count")
	assert_eq(_car.front_wheels.size(), 2, "steering wheels")
	assert_eq(_car.rear_wheels.size(), 2, "driven wheels")
	for wheel: VehicleWheel3D in _car.front_wheels:
		assert_true(wheel.use_as_steering and not wheel.use_as_traction, "front wheel steers")
	for wheel: VehicleWheel3D in _car.rear_wheels:
		assert_true(wheel.use_as_traction and not wheel.use_as_steering, "rear wheel drives (RWD)")
	assert_eq(_car.collision_layer, Constants.PHYSICS_LAYER_VEHICLES, "vehicle physics layer")
	assert_not_null(_car.model, "model")
	assert_true(_car.model.near.mesh.get_surface_count() <= 2, "body and glass: at most two draw calls")
	assert_eq(_car.model.far.mesh.get_surface_count(), 1, "one draw call from afar")
	assert_eq(_car.spec.seat_count(), 4, "driver, partner and two in the back")
	assert_true(_car.spec.prisoner_seats.size() >= 1, "a prisoner seat")
	assert_true(_car.damage.push_bar, "the old cruiser has its push bar")


func test_settles_on_its_wheels() -> void:
	await _ticks(SETTLE_TICKS * 2)
	var touching: int = 0
	for wheel: VehicleWheel3D in _car.wheels:
		if wheel.is_in_contact():
			touching += 1
	assert_eq(touching, 4, "wheels on the ground")
	assert_true(absf(_car.get_speed_kmh()) < 2.0, "parked car stays still (%.2f km/h)" % _car.get_speed_kmh())
	assert_true(_car.global_position.y > -0.2 and _car.global_position.y < 0.4, "body height %.2f" % _car.global_position.y)


func test_throttle_three_seconds_passes_30_kmh() -> void:
	_car.set_controlled(true)
	await _ticks(SETTLE_TICKS)
	Input.action_press(&"throttle")
	await _ticks(roundi(DRIVE_SECONDS * Engine.physics_ticks_per_second))
	var speed: float = _car.get_speed_kmh()
	print("        throttle %.1f s -> %.1f km/h, gear %d, %.0f rpm" % [DRIVE_SECONDS, speed, _car.get_gear(), _car.get_rpm()])
	assert_true(speed > MIN_SPEED_KMH, "speed after %.1f s: %.1f km/h" % [DRIVE_SECONDS, speed])
	assert_true(_car.get_rpm() > _car.tuning.idle_rpm, "engine revs")
	Input.action_release(&"throttle")
	Input.action_press(&"brake")
	await _ticks(roundi(2.0 * Engine.physics_ticks_per_second))
	assert_true(_car.get_speed_kmh() < speed * 0.35, "brakes slow the car (%.1f km/h)" % _car.get_speed_kmh())


func test_steer_left_turns_left() -> void:
	_car.set_controlled(true)
	await _ticks(SETTLE_TICKS)
	Input.action_press(&"throttle")
	Input.action_press(&"steer_left")
	await _ticks(roundi(STEER_SECONDS * Engine.physics_ticks_per_second))
	var fwd: Vector3 = _car.global_basis.z
	var yaw: float = atan2(fwd.x, fwd.z)
	assert_true(yaw > MIN_TURN_RAD, "heading turned left (yaw %.2f rad)" % yaw)


func test_brake_from_standstill_reverses() -> void:
	_car.set_controlled(true)
	await _ticks(SETTLE_TICKS)
	Input.action_press(&"brake")
	await _ticks(roundi(REVERSE_SECONDS * Engine.physics_ticks_per_second))
	assert_eq(_car.get_gear(), -1, "reverse gear")
	assert_true(_car.get_speed_kmh() < -3.0, "moving backwards (%.1f km/h)" % _car.get_speed_kmh())


func test_siren_toggle_and_tone_cycle() -> void:
	_car.siren_changed.connect(func(on: bool, tone: int) -> void: _events.append([on, tone]))
	_car.set_controlled(true)
	await get_tree().process_frame
	await _tap(&"siren_toggle")
	assert_true(_car.is_siren_on(), "F turns the siren on")
	assert_eq(_car.get_siren_tone(), PoliceCar.SirenTone.WAIL, "first tone is wail")
	assert_true(_car.audio.is_siren_playing(), "siren sound plays")
	await _tap(&"siren_tone")
	assert_eq(_car.get_siren_tone(), PoliceCar.SirenTone.YELP, "R -> yelp")
	var stream: AudioStream = _car.audio.get_siren_stream()
	assert_true(stream != null and stream.resource_path.ends_with("siren_yelp.wav"), "yelp loop plays")
	await _tap(&"siren_tone")
	await _tap(&"siren_tone")
	await _tap(&"siren_tone")
	assert_eq(_car.get_siren_tone(), PoliceCar.SirenTone.LIGHTS_ONLY, "wraps to lights only")
	assert_false(_car.audio.is_siren_playing(), "lights only is silent")
	await _tap(&"siren_toggle")
	assert_false(_car.is_siren_on(), "F turns it off")
	assert_eq(_events.size(), 6, "siren_changed emitted for every change")
	if _events.size() == 6:
		assert_eq(_events[0], [true, 1], "first event")
		assert_eq(_events[5], [false, 0], "last event")


func test_siren_tones_follow_owned_list() -> void:
	_car.available_tones = [0, 1]
	_car.set_siren(true)
	_car.cycle_siren_tone()
	assert_eq(_car.get_siren_tone(), 0, "only owned tones")
	_car.set_siren_tone(PoliceCar.SirenTone.RUMBLER)
	assert_eq(_car.get_siren_tone(), 0, "a tone that is not owned is ignored")


func test_exit_and_camera_inputs() -> void:
	_car.exit_requested.connect(func() -> void: _events.append(&"exit"))
	_car.set_controlled(true)
	await get_tree().process_frame
	assert_true(_car.get_camera().current, "car camera is current while driving")
	await _tap(&"exit_vehicle")
	assert_true(_events.has(&"exit"), "E emits exit_requested")
	await _tap(&"vehicle_camera")
	assert_eq(_car.camera_mode, PoliceCar.CameraMode.CHASE_FAR, "C -> far camera")
	await _tap(&"vehicle_camera")
	assert_eq(_car.camera_mode, PoliceCar.CameraMode.HOOD, "C -> hood camera")
	assert_true(_car.hood_camera.current, "hood camera current")
	_car.set_controlled(false)
	assert_false(_car.hood_camera.current, "camera released when not controlled")


func test_wet_road_lowers_grip_and_night_turns_on_headlights() -> void:
	TimeWeather.set_wetness_immediate(1.0)
	TimeWeather.set_night(true)
	_car.set_controlled(true)
	_car._poll_environment()
	await _ticks(2)
	var front: VehicleWheel3D = _car.front_wheels[0]
	await _ticks(20)
	# Without rain the road dries a little while he stands there.
	assert_true(TimeWeather.wetness > 0.95, "still wet")
	assert_near(front.wheel_friction_slip, _car.tuning.front_grip * lerpf(1.0, _car.tuning.wet_grip_factor, TimeWeather.wetness), 0.002, "wet grip")
	var spot: SpotLight3D = _car.get_node(^"HeadlightSpotL") as SpotLight3D
	assert_true(spot.visible, "headlight spots at night")
	TimeWeather.set_wetness_immediate(0.0)
	TimeWeather.set_night(false)
	_car._poll_environment()
	await _ticks(20)
	assert_near(front.wheel_friction_slip, _car.tuning.front_grip, 0.001, "dry grip")
	assert_false(spot.visible, "no headlight spots by day")


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame

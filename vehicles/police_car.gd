class_name PoliceCar
extends VehicleBody3D
## Drivable black-and-white police sedan (partE §6, partF §1). The whole car is built in code from a
## one-node scene: procedural body and wheels, roof light bar with flash patterns, head/tail/brake/reverse
## lights, siren tones (lights only, wail, yelp, hi-lo, rumbler), horn / air horn (hold H), V8 engine
## sound by rpm bands, automatic gearbox, speed-sensitive steering, handbrake slides, anti-roll,
## downforce, wet-road grip (global wetness) and a chase / far / hood camera.
## Car forward = +Z. Use set_controlled(true) to drive it with the "vehicle" input actions.

signal siren_changed(on: bool, tone: int)
## The driver pressed exit_vehicle (E). Stage 0: only the signal; the foot controller handles the rest.
signal exit_requested
signal gear_changed(gear: int)
signal horn_used(air_horn: bool)
signal camera_mode_changed(mode: int)

enum SirenTone { LIGHTS_ONLY, WAIL, YELP, HI_LO, RUMBLER }
enum CameraMode { CHASE_NEAR, CHASE_FAR, HOOD }

const TONE_NAME_KEYS: Array[String] = [
	"CAR_SIREN_LIGHTS", "CAR_SIREN_WAIL", "CAR_SIREN_YELP", "CAR_SIREN_HILO", "CAR_SIREN_RUMBLER"]
const CAMERA_MODE_COUNT: int = 3
const DOOR_TEXT_KEY: String = "CAR_DOOR_TEXT"
const KMH_PER_MPS: float = 3.6
const WHEEL_ATTACH_Y: float = 0.5
const BODY_BOX_SIZE: Vector3 = Vector3(1.92, 0.66, 5.3)
const BODY_BOX_Y: float = 0.7
const CABIN_BOX_SIZE: Vector3 = Vector3(1.6, 0.44, 2.5)
const CABIN_BOX_POS: Vector3 = Vector3(0.0, 1.2, -0.25)
const HOOD_CAMERA_POS: Vector3 = Vector3(0.0, 1.13, 1.2)
const HEADLIGHT_SPOT_RANGE_M: float = 42.0
const HEADLIGHT_SPOT_ANGLE_DEG: float = 30.0
const HEADLIGHT_SPOT_ENERGY: float = 3.5
const HEADLIGHT_SPOT_TILT_DEG: float = 5.0
const BAR_LIGHT_RANGE_M: float = 12.0
const BAR_LIGHT_ENERGY_DAY: float = 0.12
const BAR_LIGHT_ENERGY_NIGHT: float = 1.3
const BAR_LIGHT_HEIGHT: float = 1.85
const BAR_LIGHT_X: float = 0.5
const BAR_EMISSION_ON: float = 6.0
## Blue reads darker than red to the eye: blue lamps get this much more emission.
const BAR_BLUE_BOOST: float = 1.6
const HEAD_EMISSION_DAY: float = 0.5
const HEAD_EMISSION_NIGHT: float = 4.0
const TAIL_EMISSION_DAY: float = 0.35
const TAIL_EMISSION_NIGHT: float = 1.6
const BRAKE_EMISSION: float = 4.5
const REVERSE_EMISSION: float = 3.0
## night_factor above which the headlight spots switch on.
const HEADLIGHT_NIGHT_THRESHOLD: float = 0.3
const ENVIRONMENT_POLL_S: float = 0.25
const BRAKE_LIGHT_THRESHOLD: float = 0.1
const PEDAL_THRESHOLD: float = 0.05
const HOLD_BRAKE_KMH: float = 3.0
const SKID_START: float = 0.12
const SKID_FULL: float = 0.55
const SKID_MIN_KMH: float = 12.0
const SLIDE_LATERAL_MPS: float = 2.5

@export var tuning: VehicleTuning = null
## Drive with the player's input right away (the test scene sets it).
@export var start_controlled: bool = false
## Siren tones the player owns (rank / garage unlocks, partD). R cycles through these.
@export var available_tones: Array[int] = [0, 1, 2, 3, 4]

var controlled: bool = false
var siren_on: bool = false
var siren_tone: int = SirenTone.WAIL
var headlights_forced: bool = false
## Accessibility: slower, dimmer light-bar flashes (partF §12).
var reduced_flashing: bool = false
## Freezes the light-bar pattern at this time (screenshots, tests); < 0 = run normally.
var light_time_override: float = -1.0
var camera_mode: int = CameraMode.CHASE_NEAR
var drivetrain: VehicleDrivetrain = null
var audio: VehicleAudio = null
var chase_camera: VehicleChaseCamera = null
var hood_camera: Camera3D = null
var wheels: Array[VehicleWheel3D] = []
var front_wheels: Array[VehicleWheel3D] = []
var rear_wheels: Array[VehicleWheel3D] = []
var body_mesh: MeshInstance3D = null
var materials: Dictionary[StringName, StandardMaterial3D] = {}

var _throttle_in: float = 0.0
var _brake_in: float = 0.0
var _steer_in: float = 0.0
var _handbrake_in: bool = false
var _external_input: bool = false
var _light_time: float = 0.0
var _env_timer: float = 0.0
var _night: float = 0.0
var _wetness: float = 0.0
var _horn_held_s: float = 0.0
var _air_horn_done: bool = false
var _skid_amount: float = 0.0
var _braking_visual: bool = false
var _spots: Array[SpotLight3D] = []
var _bar_red: OmniLight3D = null
var _bar_blue: OmniLight3D = null


func _ready() -> void:
	if tuning == null:
		tuning = VehicleTuning.new()
	drivetrain = VehicleDrivetrain.new(tuning)
	drivetrain.gear_changed.connect(_on_gear_changed)
	mass = tuning.mass_kg
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = tuning.center_of_mass
	collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES | Constants.PHYSICS_LAYER_CHARACTERS
	can_sleep = false
	_build_collision()
	_build_visuals()
	_build_wheels()
	_build_lights()
	audio = VehicleAudio.new()
	audio.name = "Audio"
	add_child(audio)
	chase_camera = VehicleChaseCamera.new()
	chase_camera.name = "ChaseRig"
	add_child(chase_camera)
	chase_camera.exclude_body(self)
	hood_camera = Camera3D.new()
	hood_camera.name = "HoodCamera"
	hood_camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	hood_camera.position = HOOD_CAMERA_POS
	hood_camera.rotation = Vector3(0.0, PI, 0.0)
	hood_camera.fov = tuning.camera_fov_still_deg
	add_child(hood_camera)
	_poll_environment()
	_update_lights(0.0)
	set_controlled(start_controlled)


# ------------------------------------------------------------------------------------------ public API
## Gives the player's input to this car (true) or takes it away (false: idle, handbrake on).
func set_controlled(value: bool) -> void:
	controlled = value
	_external_input = false
	if not value:
		_clear_input()
		audio.set_horn(false)
	_apply_camera()


func is_controlled() -> bool:
	return controlled


## Drive input for AI drivers (used while not controlled): throttle/brake 0..1, steer -1..1 (+ = left).
func set_drive_input(throttle: float, brake_amount: float, steer: float, handbrake: bool) -> void:
	_external_input = true
	_throttle_in = clampf(throttle, 0.0, 1.0)
	_brake_in = clampf(brake_amount, 0.0, 1.0)
	_steer_in = clampf(steer, -1.0, 1.0)
	_handbrake_in = handbrake


## Signed forward speed in km/h (negative when reversing).
func get_speed_kmh() -> float:
	return linear_velocity.dot(global_basis.z) * KMH_PER_MPS


func get_rpm() -> float:
	return drivetrain.rpm


## Current gear: -1 = reverse, 1..4 forward.
func get_gear() -> int:
	return drivetrain.gear


func is_siren_on() -> bool:
	return siren_on


func get_siren_tone() -> int:
	return siren_tone


## Translation key of the current siren tone name (for the HUD).
func get_siren_tone_key() -> String:
	return TONE_NAME_KEYS[clampi(siren_tone, 0, TONE_NAME_KEYS.size() - 1)]


## Lights + siren on/off (F).
func set_siren(on: bool) -> void:
	if siren_on == on:
		return
	siren_on = on
	_light_time = 0.0
	audio.set_siren(siren_on, siren_tone)
	siren_changed.emit(siren_on, siren_tone)


## Selects a siren tone the player owns (ignored otherwise).
func set_siren_tone(tone: int) -> void:
	if not available_tones.has(tone) or tone == siren_tone:
		return
	siren_tone = tone
	audio.set_siren(siren_on, siren_tone)
	siren_changed.emit(siren_on, siren_tone)


## Next owned siren tone (R).
func cycle_siren_tone() -> void:
	if available_tones.is_empty():
		return
	var index: int = available_tones.find(siren_tone)
	var next: int = available_tones[(index + 1) % available_tones.size()]
	if next == siren_tone:
		return
	siren_tone = next
	audio.set_siren(siren_on, siren_tone)
	siren_changed.emit(siren_on, siren_tone)


func set_headlights_forced(on: bool) -> void:
	headlights_forced = on
	_update_headlights()


## Active camera of the car (chase or hood).
func get_camera() -> Camera3D:
	return hood_camera if camera_mode == CameraMode.HOOD else chase_camera.camera


func set_camera_mode(mode: int) -> void:
	camera_mode = posmod(mode, CAMERA_MODE_COUNT)
	chase_camera.set_far(camera_mode == CameraMode.CHASE_FAR)
	_apply_camera()
	camera_mode_changed.emit(camera_mode)


## Door sound for the on-foot controller (enter / exit).
func play_door_sound(opening: bool) -> void:
	audio.play_door(opening)


## Skid amount 0..1 of the last physics step (for tests and the HUD).
func get_skid_amount() -> float:
	return _skid_amount


# ------------------------------------------------------------------------------------------- frame loop
func _process(delta: float) -> void:
	if controlled:
		_read_toggles(delta)
	_env_timer -= delta
	if _env_timer <= 0.0:
		_env_timer = ENVIRONMENT_POLL_S
		_poll_environment()
	_update_lights(delta)
	var speed_kmh: float = get_speed_kmh()
	audio.update_engine(drivetrain.rpm, drivetrain.on_load, delta)
	audio.set_skid(_skid_level(speed_kmh), absf(speed_kmh), delta)
	if controlled and camera_mode != CameraMode.HOOD:
		var fov_t: float = clampf(absf(speed_kmh) / tuning.camera_fov_full_kmh, 0.0, 1.0)
		var fov: float = lerpf(tuning.camera_fov_still_deg, tuning.camera_fov_fast_deg, fov_t)
		var shake: float = clampf((absf(speed_kmh) - tuning.camera_shake_from_kmh) / VehicleChaseCamera.SHAKE_FULL_KMH, 0.0, 1.0)
		chase_camera.follow(self, delta, Input.is_action_pressed(&"look_back"), fov, shake)


func _physics_process(delta: float) -> void:
	if controlled and not _external_input:
		_throttle_in = Input.get_action_strength(&"throttle")
		_brake_in = Input.get_action_strength(&"brake")
		_steer_in = Input.get_action_strength(&"steer_left") - Input.get_action_strength(&"steer_right")
		_handbrake_in = Input.is_action_pressed(&"handbrake")
	elif not controlled and not _external_input:
		_clear_input()
	_drive(delta)


func _drive(delta: float) -> void:
	var fwd: Vector3 = global_basis.z
	var speed_mps: float = linear_velocity.dot(fwd)
	var speed_kmh: float = speed_mps * KMH_PER_MPS
	if drivetrain.gear > 0:
		if _brake_in > PEDAL_THRESHOLD and _throttle_in < PEDAL_THRESHOLD and speed_kmh < tuning.reverse_select_kmh:
			drivetrain.set_reverse(true)
	elif _throttle_in > PEDAL_THRESHOLD and speed_kmh > -tuning.reverse_select_kmh:
		drivetrain.set_reverse(false)
	var reversing: bool = drivetrain.gear < 0
	var drive_pedal: float = _brake_in if reversing else _throttle_in
	var brake_pedal: float = _throttle_in if reversing else _brake_in
	var rear_grounded: bool = false
	var wheel_speed: float = 0.0
	for wheel: VehicleWheel3D in rear_wheels:
		if wheel.is_in_contact():
			rear_grounded = true
		wheel_speed += absf(wheel.get_rpm()) * TAU * tuning.wheel_radius_m / VehicleDrivetrain.SECONDS_PER_MINUTE
	wheel_speed /= maxf(1.0, float(rear_wheels.size()))
	drivetrain.update(delta, wheel_speed, drive_pedal, rear_grounded)
	var force: float = drivetrain.get_drive_force(drive_pedal) * VehicleDrivetrain.governor_factor(tuning, speed_kmh, reversing)
	for wheel: VehicleWheel3D in rear_wheels:
		wheel.engine_force = force / float(rear_wheels.size())
	# Brakes: VehicleWheel3D.brake is an impulse per physics step.
	var ticks: float = float(Engine.physics_ticks_per_second)
	var front_brake: float = brake_pedal * tuning.brake_force_n * tuning.brake_front_share * 0.5 / ticks
	var rear_brake: float = brake_pedal * tuning.brake_force_n * (1.0 - tuning.brake_front_share) * 0.5 / ticks
	if drive_pedal < PEDAL_THRESHOLD and brake_pedal < PEDAL_THRESHOLD and absf(speed_kmh) < HOLD_BRAKE_KMH:
		front_brake = maxf(front_brake, tuning.hold_brake_force_n * 0.25 / ticks)
		rear_brake = maxf(rear_brake, tuning.hold_brake_force_n * 0.25 / ticks)
	if _handbrake_in:
		rear_brake = maxf(rear_brake, tuning.handbrake_force_n * 0.5 / ticks)
	for wheel: VehicleWheel3D in front_wheels:
		wheel.brake = front_brake
	for wheel: VehicleWheel3D in rear_wheels:
		wheel.brake = rear_brake
	_braking_visual = brake_pedal > BRAKE_LIGHT_THRESHOLD and absf(speed_kmh) > 1.0
	# Grip: wet road and handbrake.
	var grip: float = lerpf(1.0, tuning.wet_grip_factor, _wetness)
	for wheel: VehicleWheel3D in front_wheels:
		wheel.wheel_friction_slip = tuning.front_grip * grip
	var rear_factor: float = tuning.handbrake_rear_grip if _handbrake_in else 1.0
	for wheel: VehicleWheel3D in rear_wheels:
		wheel.wheel_friction_slip = tuning.rear_grip * grip * rear_factor
	# Speed-sensitive steering with a steering speed.
	var target_steer: float = _steer_in * VehicleDrivetrain.max_steer_for_speed(tuning, speed_kmh)
	var rate: float = tuning.steer_speed_rad_s
	if absf(target_steer) < absf(steering) or signf(target_steer) != signf(steering):
		rate = tuning.steer_return_rad_s
	steering = move_toward(steering, target_steer, rate * delta)
	_apply_body_forces(speed_mps)
	_skid_amount = _measure_skid(speed_mps)


func _apply_body_forces(speed_mps: float) -> void:
	var velocity: Vector3 = linear_velocity
	var speed: float = velocity.length()
	var grounded: int = 0
	for wheel: VehicleWheel3D in wheels:
		if wheel.is_in_contact():
			grounded += 1
	if speed > 0.1:
		var resist: float = tuning.drag_coefficient * speed * speed + tuning.rolling_resistance * speed
		apply_central_force(-velocity / speed * resist)
	if grounded > 0:
		apply_central_force(-global_basis.y * tuning.downforce_coefficient * speed_mps * speed_mps)
	var tilt: float = global_basis.x.y
	var roll_rate: float = angular_velocity.dot(global_basis.z)
	var roll_torque: float = (tilt * tuning.anti_roll_angle_nm_per_kg + roll_rate * tuning.anti_roll_rate_nm_per_kg) * mass
	apply_torque(-global_basis.z * roll_torque)
	if grounded >= 3 and not _handbrake_in and tuning.stability_yaw_nm_per_kg > 0.0:
		var lateral: float = absf(velocity.dot(global_basis.x))
		if lateral > SLIDE_LATERAL_MPS:
			var yaw_rate: float = angular_velocity.dot(global_basis.y)
			apply_torque(-global_basis.y * yaw_rate * tuning.stability_yaw_nm_per_kg * mass)


func _measure_skid(speed_mps: float) -> float:
	var worst: float = 0.0
	for wheel: VehicleWheel3D in wheels:
		if wheel.is_in_contact():
			worst = maxf(worst, 1.0 - wheel.get_skidinfo())
	var lateral: float = absf(linear_velocity.dot(global_basis.x))
	var slide: float = clampf((lateral - SLIDE_LATERAL_MPS) / (SLIDE_LATERAL_MPS * 2.0), 0.0, 1.0)
	if absf(speed_mps) * KMH_PER_MPS < SKID_MIN_KMH:
		return 0.0
	return maxf(worst, slide)


func _skid_level(speed_kmh: float) -> float:
	if absf(speed_kmh) < SKID_MIN_KMH:
		return 0.0
	return clampf((_skid_amount - SKID_START) / (SKID_FULL - SKID_START), 0.0, 1.0)


func _read_toggles(delta: float) -> void:
	if Input.is_action_just_pressed(&"siren_toggle"):
		set_siren(not siren_on)
	if Input.is_action_just_pressed(&"siren_tone"):
		cycle_siren_tone()
	if Input.is_action_just_pressed(&"vehicle_camera"):
		set_camera_mode(camera_mode + 1)
	if Input.is_action_just_pressed(&"exit_vehicle"):
		exit_requested.emit()
	# Horn: tap = horn while held; hold past the threshold = one air-horn blast.
	if Input.is_action_pressed(&"horn"):
		if _horn_held_s == 0.0:
			horn_used.emit(false)
		_horn_held_s += delta
		if _horn_held_s >= Constants.INPUT_HOLD_THRESHOLD_S and not _air_horn_done:
			_air_horn_done = true
			audio.set_horn(false)
			audio.play_air_horn()
			horn_used.emit(true)
		elif not _air_horn_done:
			audio.set_horn(true)
	else:
		_horn_held_s = 0.0
		_air_horn_done = false
		audio.set_horn(false)


func _clear_input() -> void:
	_throttle_in = 0.0
	_brake_in = 0.0
	_steer_in = 0.0
	_handbrake_in = true


func _apply_camera() -> void:
	if chase_camera == null or hood_camera == null:
		return
	if not controlled:
		chase_camera.camera.current = false
		hood_camera.current = false
		return
	if camera_mode == CameraMode.HOOD:
		hood_camera.make_current()
	else:
		chase_camera.snap()
		chase_camera.camera.make_current()


func _on_gear_changed(gear: int) -> void:
	gear_changed.emit(gear)


# ---------------------------------------------------------------------------------------------- lights
func _poll_environment() -> void:
	_night = TimeWeather.night_factor
	_wetness = TimeWeather.wetness
	_update_headlights()


func _update_headlights() -> void:
	var on: bool = headlights_forced or _night > HEADLIGHT_NIGHT_THRESHOLD
	for spot: SpotLight3D in _spots:
		spot.visible = on


func _update_lights(delta: float) -> void:
	if materials.is_empty():
		return
	var head: float = lerpf(HEAD_EMISSION_DAY, HEAD_EMISSION_NIGHT, _night)
	if headlights_forced:
		head = HEAD_EMISSION_NIGHT
	materials[&"head"].emission_energy_multiplier = head
	var tail: float = lerpf(TAIL_EMISSION_DAY, TAIL_EMISSION_NIGHT, _night)
	if _braking_visual:
		tail = BRAKE_EMISSION
	materials[&"tail"].emission_energy_multiplier = tail
	var reversing: bool = drivetrain != null and drivetrain.gear < 0
	materials[&"reverse"].emission_energy_multiplier = REVERSE_EMISSION if reversing else 0.0
	var levels: Vector4 = Vector4.ZERO
	if siren_on:
		_light_time = light_time_override if light_time_override >= 0.0 else _light_time + delta
		levels = SirenLightPattern.levels(SirenLightPattern.pattern_for_tone(siren_tone), _light_time, reduced_flashing)
	materials[&"bar_red_a"].emission_energy_multiplier = levels.x * BAR_EMISSION_ON
	materials[&"bar_red_b"].emission_energy_multiplier = levels.y * BAR_EMISSION_ON
	materials[&"bar_blue_a"].emission_energy_multiplier = levels.z * BAR_EMISSION_ON * BAR_BLUE_BOOST
	materials[&"bar_blue_b"].emission_energy_multiplier = levels.w * BAR_EMISSION_ON * BAR_BLUE_BOOST
	var bar_energy: float = lerpf(BAR_LIGHT_ENERGY_DAY, BAR_LIGHT_ENERGY_NIGHT, _night)
	_bar_red.visible = siren_on
	_bar_blue.visible = siren_on
	_bar_red.light_energy = maxf(levels.x, levels.y) * bar_energy
	_bar_blue.light_energy = maxf(levels.z, levels.w) * bar_energy * BAR_BLUE_BOOST


# ----------------------------------------------------------------------------------------------- build
func _build_collision() -> void:
	var body_shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = BODY_BOX_SIZE
	body_shape.shape = box
	body_shape.position = Vector3(0.0, BODY_BOX_Y, 0.0)
	body_shape.name = "BodyShape"
	add_child(body_shape)
	var cabin_shape: CollisionShape3D = CollisionShape3D.new()
	var cabin: BoxShape3D = BoxShape3D.new()
	cabin.size = CABIN_BOX_SIZE
	cabin_shape.shape = cabin
	cabin_shape.position = CABIN_BOX_POS
	cabin_shape.name = "CabinShape"
	add_child(cabin_shape)


func _build_visuals() -> void:
	materials = PoliceCarBuilder.make_materials()
	var ids: Array[StringName] = []
	body_mesh = MeshInstance3D.new()
	body_mesh.name = "Body"
	body_mesh.mesh = PoliceCarBuilder.get_body_mesh(ids)
	add_child(body_mesh)
	PoliceCarBuilder.apply_materials(body_mesh, ids, materials)
	var font: Font = UIManager.get_font(&"ui_black")
	for label: Label3D in PoliceCarBuilder.make_door_labels(tr(DOOR_TEXT_KEY), font):
		add_child(label)


func _build_wheels() -> void:
	var wheel_mesh: ArrayMesh = PoliceCarBuilder.get_wheel_mesh()
	var wheel_mats: Array[StandardMaterial3D] = [materials[&"trim"], materials[&"chrome"], materials[&"trim"]]
	var names: Array[String] = ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]
	var x: float = PoliceCarBuilder.WHEEL_X
	var positions: Array[Vector3] = [
		Vector3(x, WHEEL_ATTACH_Y, PoliceCarBuilder.WHEEL_FRONT_Z), Vector3(-x, WHEEL_ATTACH_Y, PoliceCarBuilder.WHEEL_FRONT_Z),
		Vector3(x, WHEEL_ATTACH_Y, PoliceCarBuilder.WHEEL_REAR_Z), Vector3(-x, WHEEL_ATTACH_Y, PoliceCarBuilder.WHEEL_REAR_Z)]
	for i: int in names.size():
		var wheel: VehicleWheel3D = VehicleWheel3D.new()
		wheel.name = names[i]
		wheel.position = positions[i]
		var front: bool = i < 2
		wheel.use_as_steering = front
		wheel.use_as_traction = not front
		wheel.wheel_radius = tuning.wheel_radius_m
		wheel.wheel_rest_length = tuning.suspension_rest_m
		wheel.suspension_travel = tuning.suspension_travel_m
		wheel.suspension_stiffness = tuning.suspension_stiffness
		wheel.suspension_max_force = tuning.max_suspension_force_n
		wheel.damping_compression = tuning.damping_compression
		wheel.damping_relaxation = tuning.damping_relaxation
		wheel.wheel_roll_influence = tuning.roll_influence
		wheel.wheel_friction_slip = tuning.front_grip if front else tuning.rear_grip
		var visual: MeshInstance3D = MeshInstance3D.new()
		visual.name = "Visual"
		visual.mesh = wheel_mesh
		for surface: int in wheel_mesh.get_surface_count():
			visual.set_surface_override_material(surface, wheel_mats[surface] if surface < wheel_mats.size() else materials[&"trim"])
		wheel.add_child(visual)
		add_child(wheel)
		wheels.append(wheel)
		if front:
			front_wheels.append(wheel)
		else:
			rear_wheels.append(wheel)


func _build_lights() -> void:
	for side: float in [1.0, -1.0]:
		var spot: SpotLight3D = SpotLight3D.new()
		spot.name = "HeadlightSpot%s" % ("L" if side > 0.0 else "R")
		spot.position = Vector3(PoliceCarBuilder.HEADLIGHT_POS.x * side, PoliceCarBuilder.HEADLIGHT_POS.y, PoliceCarBuilder.HEADLIGHT_POS.z + 0.05)
		spot.rotation = Vector3(-deg_to_rad(HEADLIGHT_SPOT_TILT_DEG), PI, 0.0)
		spot.spot_range = HEADLIGHT_SPOT_RANGE_M
		spot.spot_angle = HEADLIGHT_SPOT_ANGLE_DEG
		spot.light_energy = HEADLIGHT_SPOT_ENERGY
		spot.light_color = PoliceCarBuilder.COLOR_HEAD
		spot.shadow_enabled = false
		spot.visible = false
		add_child(spot)
		_spots.append(spot)
	_bar_red = _make_bar_light("BarLightRed", PoliceCarBuilder.COLOR_BAR_RED, BAR_LIGHT_X)
	_bar_blue = _make_bar_light("BarLightBlue", PoliceCarBuilder.COLOR_BAR_BLUE, -BAR_LIGHT_X)


func _make_bar_light(node_name: String, color: Color, x: float) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.name = node_name
	light.position = Vector3(x, BAR_LIGHT_HEIGHT, PoliceCarBuilder.LIGHT_BAR_Z)
	light.omni_range = BAR_LIGHT_RANGE_M
	light.light_color = color
	light.shadow_enabled = false
	light.visible = false
	add_child(light)
	return light

class_name DrivableVehicle
extends VehicleBody3D
## Any land vehicle that drives with physics: the player's, a chased car, a police unit, a truck of a mission. What
## it is comes from its VehicleSpec (data/vehicles/<vehicle_type>.tres): body, seats, engine, brakes, damage.
## It is driven by the "vehicle" input actions (set_controlled(true)), by an AI driver (set_drive_input()) or
## moved on rails far from the player (set_simulated(false)). PoliceCar is this with the old cruiser as default.
## Car forward = +Z, +X = the driver's (left) side, origin on the ground under the middle.

signal siren_changed(on: bool, tone: int)
## The driver pressed exit_vehicle (E). The world gets him out.
signal exit_requested
signal gear_changed(gear: int)
signal horn_used(air_horn: bool)
signal camera_mode_changed(mode: int)
## A crash: speed change (m/s), the other body (null = the ground / nothing known), hit point in car space.
signal crashed(speed_change: float, other: Node, local_point: Vector3)
signal damage_stage_changed(stage: int)
signal tire_burst(wheel_number: int)
## The seats changed (somebody got in or out).
signal occupants_changed

enum SirenTone { LIGHTS_ONLY, WAIL, YELP, HI_LO, RUMBLER }
enum CameraMode { CHASE_NEAR, CHASE_FAR, HOOD, COCKPIT }

const GROUP: StringName = &"vehicles"
const TONE_NAME_KEYS: Array[String] = [
	"CAR_SIREN_LIGHTS", "CAR_SIREN_WAIL", "CAR_SIREN_YELP", "CAR_SIREN_HILO", "CAR_SIREN_RUMBLER"]
const CAMERA_MODE_COUNT: int = 4
const KMH_PER_MPS: float = 3.6
const GRAVITY: float = 9.8
const HEADLIGHT_SPOT_RANGE_M: float = 42.0
const HEADLIGHT_SPOT_ANGLE_DEG: float = 33.0
const HEADLIGHT_SPOT_ENERGY: float = 15.0
const HEADLIGHT_SPOT_TILT_DEG: float = 9.0
## The light source stands a little above the lamp: at the lamp's own height the beam only grazes the road and
## nothing of it is seen.
const HEADLIGHT_SPOT_LIFT_M: float = 0.8
const HEADLIGHT_SPOT_FADE: float = 0.7
const HEADLIGHT_COLOR: Color = Color(1.0, 0.96, 0.86)
const BAR_LIGHT_RANGE_M: float = 12.0
const BAR_LIGHT_ENERGY_DAY: float = 0.12
const BAR_LIGHT_ENERGY_NIGHT: float = 1.3
const BAR_LIGHT_X: float = 0.5
const BAR_RED: Color = Color(1.0, 0.04, 0.03)
const BAR_BLUE: Color = Color(0.12, 0.34, 1.0)
## Blue reads darker than red to the eye: blue lamps get this much more.
const BAR_BLUE_BOOST: float = 1.6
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
const LOCK_PEDAL: float = 0.85
const LOCK_MIN_KMH: float = 25.0
const LOCK_FRONT_GRIP: float = 0.62
## One full stop from 100 km/h heats the brakes by about 0.4 (joules per kilogram of car).
const BRAKE_HEAT_PER_J_KG: float = 1.0 / 1000.0
const BRAKE_COOL_PER_S: float = 0.035
const LEAN_RATE: float = 5.0
const CRASH_MIN_DV: float = 1.6
const CRASH_COOLDOWN_S: float = 0.25
const EXIT_CLEAR_RADIUS_M: float = 0.38
const EXIT_SIDE_GAP_M: float = 0.95
const STABILITY_BY_DIFFICULTY: Array[float] = [2.6, 1.0, 0.0]
const RUMBLE_CRASH_S: float = 0.35
const UPRIGHT_AFTER_S: float = 2.0
const SPIN_OUT_GRIP: float = 0.35
const SPIN_OUT_RATE: float = 3.2
const SPIN_OUT_TORQUE: float = 9.0

## Type of vehicle (VehicleCatalog id). Set it before the node enters the tree.
@export var vehicle_type: StringName = &"sedan"
@export var tuning: VehicleTuning = null
## Drive with the player's input right away (test scenes set it).
@export var start_controlled: bool = false
## Siren tones it has (rank / garage unlocks, partD). R cycles through these.
@export var available_tones: Array[int] = [0, 1, 2, 3, 4]
## Sounds, cameras and head-light spots from the start; false = only when they are needed (AI cars).
@export var full_fittings: bool = true

var spec: VehicleSpec = null
var model: VehicleModel = null
var damage: VehicleDamage = null
var upgrades: VehicleUpgrades = VehicleUpgrades.new()
## Id in the fleet / missions / CameraSystem (&"" = the node's name).
var vehicle_id: StringName = &""
var plate: String = ""
var controlled: bool = false
var siren_on: bool = false
var siren_tone: int = SirenTone.WAIL
var headlights_forced: bool = false
## Head lamps off, also at night (tailing in the dark, L).
var lights_off: bool = false
## Accessibility: slower, dimmer light-bar flashes (partF §12).
var reduced_flashing: bool = false
## Freezes the light-bar pattern at this time (screenshots, tests); < 0 = run normally.
var light_time_override: float = -1.0
var camera_mode: int = CameraMode.CHASE_NEAR
var drivetrain: VehicleDrivetrain = null
var audio: VehicleAudio = null
var chase_camera: VehicleChaseCamera = null
var hood_camera: Camera3D = null
var cockpit: VehicleCockpit = null
var wheels: Array[VehicleWheel3D] = []
var front_wheels: Array[VehicleWheel3D] = []
var rear_wheels: Array[VehicleWheel3D] = []
var driven_wheels: Array[VehicleWheel3D] = []
## False while it is moved on rails (far away): no wheels, no forces.
var simulated: bool = true
## Speed on rails (m/s), set by the driver.
var rail_speed: float = 0.0
## Surface under the wheels now (VehicleSurface id).
var surface: StringName = VehicleSurface.ASPHALT
## The vehicle this one stands on (tow truck) or null.
var carried_by: DrivableVehicle = null
## The vehicle standing on this one's bed.
var cargo: DrivableVehicle = null
## The keys do nothing (the tablet is open); the pedals come from set_drive_input().
var toggles_locked: bool = false
## The player is only a passenger: his keys change the camera and let him out, the driver drives.
var passenger: bool = false

var _pivot: Node3D = null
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
var _brake_heat: float = 0.0
var _spots: Array[SpotLight3D] = []
var _bar_red: OmniLight3D = null
var _bar_blue: OmniLight3D = null
var _seats: Array[Node] = []
var _spin: float = 0.0
var _lean: float = 0.0
var _last_velocity: Vector3 = Vector3.ZERO
var _crash_cooldown_s: float = 0.0
var _indicator: int = 0
var _dust: CPUParticles3D = null
var _surface_timer: float = 0.0
var _wheel_offsets: Vector4 = Vector4.ZERO
var _spin_out_s: float = 0.0
var _flipped_s: float = 0.0
var _spin_out_side: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	spec = VehicleCatalog.get_spec(vehicle_type)
	if tuning == null:
		tuning = spec.tuning
	# Own copy: upgrades and damage change it.
	tuning = tuning.duplicate() as VehicleTuning
	drivetrain = VehicleDrivetrain.new(tuning)
	drivetrain.gear_changed.connect(_on_gear_changed)
	mass = tuning.mass_kg
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = tuning.center_of_mass
	collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES | Constants.PHYSICS_LAYER_CHARACTERS
	can_sleep = false
	# The air and the wheels slow it (drag, rolling resistance), not the engine's general damping.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	contact_monitor = true
	max_contacts_reported = 3
	_seats.resize(maxi(spec.seat_count(), 1))
	_build_collision()
	_build_visuals()
	_build_wheels()
	if full_fittings:
		_ensure_audio()
		_ensure_cameras()
		_ensure_spots()
	_poll_environment()
	_update_lights(0.0)
	set_controlled(start_controlled)


# ------------------------------------------------------------------------------------------ public API
## A new vehicle of [param type], ready to be added to the tree.
static func create(type: StringName, ai_driven: bool = false) -> DrivableVehicle:
	var v: DrivableVehicle = DrivableVehicle.new()
	v.vehicle_type = type
	v.full_fittings = not ai_driven
	v.name = String(type).to_pascal_case()
	return v


## Id used by missions, marks and the camera system.
func get_vehicle_id() -> StringName:
	return vehicle_id if vehicle_id != &"" else StringName(String(name))


## Gives the player's input to this vehicle (true) or takes it away (false: idle, handbrake on).
func set_controlled(value: bool) -> void:
	controlled = value
	_external_input = false
	if value:
		set_simulated(true)
		_ensure_audio()
		_ensure_cameras()
		_ensure_spots()
		model.force_near(true)
		# The first picture is already behind the car.
		if is_inside_tree() and chase_camera != null:
			chase_camera.snap()
			chase_camera.follow(self, 0.0, false, tuning.camera_fov_still_deg, 0.0)
	else:
		_clear_input()
		model.force_near(false)
		if audio != null:
			audio.set_horn(false)
	_apply_camera()
	_update_headlights()


func is_controlled() -> bool:
	return controlled


## Drive input for AI drivers (and overlays): throttle / brake 0..1, steer -1..1 (+ = left).
func set_drive_input(throttle: float, brake_amount: float, steer: float, handbrake: bool) -> void:
	_external_input = true
	_throttle_in = clampf(throttle, 0.0, 1.0)
	_brake_in = clampf(brake_amount, 0.0, 1.0)
	_steer_in = clampf(steer, -1.0, 1.0)
	_handbrake_in = handbrake


## Full physics (true) or moved on rails by its driver (false): the body is frozen and costs almost nothing.
func set_simulated(value: bool) -> void:
	if value == simulated:
		return
	simulated = value
	if value:
		freeze = false
		linear_velocity = global_basis.z * rail_speed
		angular_velocity = Vector3.ZERO
		_last_velocity = linear_velocity
	else:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		model.set_suspension(Vector4.ZERO)


## Moves the vehicle on rails (only while not simulated).
func rail_to(xform: Transform3D, speed_mps: float, delta: float, steer_angle: float = 0.0) -> void:
	global_transform = xform
	rail_speed = speed_mps
	_spin += speed_mps * delta / spec.wheel_radius
	model.set_wheels(_spin, steer_angle)


## Signed forward speed in km/h (negative when reversing).
func get_speed_kmh() -> float:
	return get_speed_mps() * KMH_PER_MPS


func get_speed_mps() -> float:
	return linear_velocity.dot(global_basis.z) if simulated else rail_speed


## Velocity in the world, also on rails.
func get_velocity() -> Vector3:
	return linear_velocity if simulated else global_basis.z * rail_speed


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


## Lights + siren on / off (F).
func set_siren(on: bool) -> void:
	if siren_on == on or (on and not spec.has_siren):
		return
	siren_on = on
	_light_time = 0.0
	if siren_on:
		_ensure_audio()
	if audio != null:
		audio.set_siren(siren_on, siren_tone)
	if not siren_on:
		model.set_bar(Vector4.ZERO)
	siren_changed.emit(siren_on, siren_tone)


## Selects a siren tone it has (ignored otherwise).
func set_siren_tone(tone: int) -> void:
	if not available_tones.has(tone) or tone == siren_tone:
		return
	_change_tone(tone)


## Next siren tone it has (R).
func cycle_siren_tone() -> void:
	if available_tones.is_empty():
		return
	var index: int = available_tones.find(siren_tone)
	var next: int = available_tones[(index + 1) % available_tones.size()]
	if next != siren_tone:
		_change_tone(next)


func _change_tone(tone: int) -> void:
	siren_tone = tone
	if audio != null:
		audio.set_siren(siren_on, siren_tone)
	siren_changed.emit(siren_on, siren_tone)


func set_headlights_forced(on: bool) -> void:
	headlights_forced = on
	_update_headlights()


## Head lamps off even at night (true) or as usual (false).
func set_lights_off(on: bool) -> void:
	lights_off = on
	_update_headlights()


## True when its head lamps shine now.
func are_headlights_on() -> bool:
	return not lights_off and (headlights_forced or _night > HEADLIGHT_NIGHT_THRESHOLD)


## Indicators: 0 none, 1 left, 2 right, 3 hazard lights.
func set_indicator(state: int) -> void:
	_indicator = state
	model.set_indicator(state)


func get_indicator() -> int:
	return _indicator


## Short horn from an AI driver.
func honk() -> void:
	_ensure_audio()
	audio.play_short_horn()
	horn_used.emit(false)


## Active camera of the vehicle.
func get_camera() -> Camera3D:
	if camera_mode == CameraMode.HOOD:
		return hood_camera
	if camera_mode == CameraMode.COCKPIT and cockpit != null:
		return cockpit.camera
	return chase_camera.camera if chase_camera != null else null


func set_camera_mode(mode: int) -> void:
	camera_mode = posmod(mode, CAMERA_MODE_COUNT)
	if camera_mode == CameraMode.COCKPIT and spec.open:
		camera_mode = CameraMode.CHASE_NEAR
	if chase_camera != null:
		chase_camera.set_far(camera_mode == CameraMode.CHASE_FAR)
	_apply_camera()
	camera_mode_changed.emit(camera_mode)


## Door sound for getting in and out.
func play_door_sound(opening: bool) -> void:
	_ensure_audio()
	audio.play_door(opening)


## Skid amount 0..1 of the last physics step (for tests and the HUD).
func get_skid_amount() -> float:
	return _skid_amount


## Damage stage 0..4 (partE §6.2).
func get_damage_stage() -> int:
	return damage.stage


## True when it cannot drive on: engine dead.
func is_disabled() -> bool:
	return damage.is_engine_dead()


func set_plate(text: String) -> void:
	plate = text
	if model != null:
		model.set_plate(text)


## The number painted on it (police cars, racers); 0 = none.
func set_fleet_number(number: int) -> void:
	model.set_fleet_number(number)


func set_paint(a: Color, b: Color) -> void:
	model.set_paint(a, b)


## Applies the fitted upgrades to the driving, the sirens and the look (call after a change of `upgrades`).
func refresh_upgrades() -> void:
	var base: VehicleTuning = spec.tuning
	var accel: float = 1.0 + upgrades.effect(&"accel")
	tuning.torque_curve_nm = PackedFloat32Array(Array(base.torque_curve_nm).map(func(nm: float) -> float: return nm * accel))
	tuning.max_speed_kmh = base.max_speed_kmh * (1.0 + upgrades.effect(&"top_speed"))
	# "Braking distance -10 %" = force / (1 - 0.1).
	tuning.brake_force_n = base.brake_force_n / (1.0 - upgrades.effect(&"brake"))
	tuning.brake_fade = 0.0 if upgrades.effect(&"no_fade") > 0.0 else base.brake_fade
	var grip: float = 1.0 + upgrades.effect(&"grip")
	tuning.front_grip = base.front_grip * grip
	tuning.rear_grip = base.rear_grip * grip
	tuning.wet_grip_factor = minf(base.wet_grip_factor + upgrades.effect(&"wet"), 0.97)
	tuning.mass_kg = base.mass_kg * (1.0 + upgrades.effect(&"mass"))
	mass = tuning.mass_kg
	damage.armor_reduction = upgrades.effect(&"armor")
	damage.push_bar = upgrades.has(&"push_bar") or spec.id == &"old_cruiser"
	damage.puncture_proof = upgrades.effect(&"run_flat_m") > 0.0
	damage.run_flat_m = upgrades.effect(&"run_flat_m")
	model.set_accessory(&"push_bar", upgrades.has(&"push_bar") and spec.id != &"old_cruiser")
	model.set_accessory(&"side_spotlight", upgrades.has(&"side_spotlight") and spec.id != &"old_cruiser")
	model.position.y = -0.025 * float(upgrades.level(&"armor"))
	if spec.has_siren:
		available_tones = upgrades.get_siren_tones()
		if not available_tones.has(siren_tone):
			siren_tone = SirenTone.WAIL
	var paint: GarageUpgrade = GarageCatalog.get_default().find(upgrades.paint)
	if paint != null and spec.is_police() and upgrades.has(upgrades.paint) and upgrades.paint != &"paint_classic":
		model.set_paint(paint.paint_a, paint.paint_b)
	elif spec.is_police():
		model.set_paint(spec.paint_a, spec.paint_b)


## How fast suspicion grows when this car tails somebody (1 = marked car, 0.5 = unmarked or covert paint).
func get_tail_factor() -> float:
	var covert: float = upgrades.effect(&"tail")
	return minf(spec.tail_factor, covert) if covert > 0.0 else spec.tail_factor


## True when criminals recognise it as police from outside.
func is_recognised_as_police() -> bool:
	return siren_on or (spec.marked_police and upgrades.effect(&"tail") <= 0.0)


# ---------------------------------------------------------------------------------------------- seats
## Puts [param person] (any Node; null = just a figure) on a seat and shows him there, dressed as [param who]
## (VehicleModel.Who). [param prisoner] picks a prisoner seat. Returns the seat, -1 when there is none.
## Ordinary people sit in it: nobody shoots at it.
func carries_civilians() -> bool:
	for i: int in spec.seat_count():
		if model != null and model.is_seat_shown(i) and model.get_seat_who(i) == VehicleModel.Who.CIVILIAN:
			return true
	return false


func seat_person(person: Node, who: int = VehicleModel.Who.CIVILIAN, prisoner: bool = false, wanted: int = -1) -> int:
	var seat: int = wanted
	if seat < 0 or seat >= spec.seat_count() or is_seat_taken(seat):
		seat = find_free_seat(prisoner)
	if seat < 0:
		return -1
	_seats[seat] = person if person != null else self
	model.set_seat(seat, true, who)
	occupants_changed.emit()
	return seat


## Takes [param person] (or whoever sits on [param seat]) out.
func release_person(person: Node, seat: int = -1) -> void:
	for i: int in _seats.size():
		if (person != null and _seats[i] == person) or i == seat:
			_seats[i] = null
			model.set_seat(i, false)
			occupants_changed.emit()


func is_seat_taken(seat: int) -> bool:
	return _seats[seat] != null and is_instance_valid(_seats[seat])


## First free passenger seat (never the driver's), or prisoner seat.
func find_free_seat(prisoner: bool = false) -> int:
	for i: int in range(1, spec.seat_count()):
		if spec.prisoner_seats.has(i) == prisoner and not is_seat_taken(i):
			return i
	return -1


func get_person(seat: int) -> Node:
	return _seats[seat] if seat < _seats.size() and is_seat_taken(seat) and _seats[seat] != self else null


## Everybody in the vehicle except nameless figures.
func get_people() -> Array[Node]:
	var out: Array[Node] = []
	for i: int in _seats.size():
		var p: Node = get_person(i)
		if p != null:
			out.append(p)
	return out


func has_people() -> bool:
	for i: int in _seats.size():
		if is_seat_taken(i):
			return true
	return false


func get_prisoner_capacity() -> int:
	return spec.prisoner_seats.size()


## Where prisoners are put in (car space): the rear door on the right of a cruiser, the back doors of a van.
func get_prisoner_door() -> Vector3:
	if spec.prisoner_seats.size() > 2:
		return Vector3(0.0, 1.0, -spec.length * 0.5 - 0.35)
	var z: float = spec.seats[spec.prisoner_seats[0]].z if not spec.prisoner_seats.is_empty() else -0.6
	return Vector3(-spec.width * 0.5 - 0.2, 1.0, z)


## Fills it with nameless figures (traffic, a gang car): [param count] people from the driver on.
func seat_figures(count: int, who: int = VehicleModel.Who.CIVILIAN) -> void:
	for i: int in mini(count, spec.seat_count()):
		if not is_seat_taken(i):
			_seats[i] = self
			model.set_seat(i, true, who)
	occupants_changed.emit()


## Clears every seat.
func clear_seats() -> void:
	for i: int in _seats.size():
		_seats[i] = null
		model.set_seat(i, false)
	occupants_changed.emit()


## Where somebody on [param seat] steps out: beside his own door when there is room, else the other side, behind or
## in front (never into a wall or another car).
func get_exit_position(seat: int = 0) -> Vector3:
	var head: Vector3 = spec.seats[clampi(seat, 0, spec.seat_count() - 1)]
	var side: float = 1.0 if head.x >= 0.0 else -1.0
	var z: float = clampf(head.z, -spec.length * 0.4, spec.length * 0.4)
	var x: float = spec.width * 0.5 + EXIT_SIDE_GAP_M
	var options: Array[Vector3] = [Vector3(x * side, 0.0, z), Vector3(x * side, 0.0, z - 1.2), Vector3(-x * side, 0.0, z), Vector3(-x * side, 0.0,
			z - 1.2), Vector3(0.0, 0.0, -spec.length * 0.5 - 1.0), Vector3(0.0, 0.0, spec.length * 0.5 + 1.0)]
	for option: Vector3 in options:
		var at: Vector3 = global_transform * option
		if is_exit_clear(at):
			return at + Vector3.UP * 0.2
	return global_transform * options[0] + Vector3.UP * 0.2


## True when a man can stand at [param at] and the way from the seat to it is not through a wall.
func is_exit_clear(at: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = EXIT_CLEAR_RADIUS_M
	shape.height = 1.5
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.05)
	query.collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	query.exclude = [get_rid()]
	if not space.intersect_shape(query, 1).is_empty():
		return false
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, at + Vector3.UP,
			Constants.PHYSICS_LAYER_WORLD)
	ray.exclude = [get_rid()]
	return space.intersect_ray(ray).is_empty()


# ------------------------------------------------------------------------------------------ carrying a car
## Puts this vehicle on the bed of [param truck] (tow truck): it hangs on it until unload().
func load_onto(truck: DrivableVehicle) -> void:
	carried_by = truck
	truck.cargo = self
	set_simulated(false)
	rail_speed = 0.0
	collision_layer = 0
	collision_mask = 0
	truck.add_collision_exception_with(self)
	_follow_truck()


## Sets it down at [param at].
func unload(at: Transform3D) -> void:
	if carried_by != null and is_instance_valid(carried_by):
		carried_by.cargo = null
		carried_by.remove_collision_exception_with(self)
	carried_by = null
	collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES | Constants.PHYSICS_LAYER_CHARACTERS
	global_transform = at
	rail_speed = 0.0
	set_simulated(true)


func _follow_truck() -> void:
	if not is_instance_valid(carried_by):
		unload(global_transform)
		return
	var sway: float = clampf(carried_by.angular_velocity.y * 0.06, -0.09, 0.09)
	var bed_z: float = -carried_by.spec.length * 0.5 + spec.length * 0.5 + 0.15
	global_transform = carried_by.global_transform * Transform3D(Basis(Vector3.BACK, sway), Vector3(0.0, 1.1, bed_z))
	rail_speed = 0.0


# ------------------------------------------------------------------------------------------- frame loop
func _process(delta: float) -> void:
	if controlled and not toggles_locked:
		if passenger:
			_read_passenger_keys()
		else:
			_read_toggles(delta)
	_env_timer -= delta
	if _env_timer <= 0.0:
		_env_timer = ENVIRONMENT_POLL_S
		_poll_environment()
	_update_lights(delta)
	var speed_kmh: float = get_speed_kmh()
	if simulated:
		_spin += speed_kmh / KMH_PER_MPS * delta / spec.wheel_radius
		model.set_wheels(_spin, steering)
		model.set_suspension(_wheel_offsets)
		_update_lean(delta)
	if audio != null:
		audio.set_engine_running(not damage.is_engine_dead())
		audio.update_engine(drivetrain.rpm * spec.engine_pitch * (1.0 + 0.03 * float(upgrades.level(&"engine"))), drivetrain.on_load, delta)
		audio.set_skid(_skid_level(speed_kmh), absf(speed_kmh), delta)
	if controlled and chase_camera != null:
		_update_cameras(delta, speed_kmh)


func _update_cameras(delta: float, speed_kmh: float) -> void:
	var fov_t: float = clampf(absf(speed_kmh) / tuning.camera_fov_full_kmh, 0.0, 1.0)
	var fov: float = lerpf(tuning.camera_fov_still_deg, tuning.camera_fov_fast_deg, fov_t)
	var rough: float = VehicleSurface.roughness(surface) * clampf(absf(speed_kmh) / 60.0, 0.0, 1.0)
	var shake: float = clampf((absf(speed_kmh) - tuning.camera_shake_from_kmh) / VehicleChaseCamera.SHAKE_FULL_KMH, 0.0, 1.0)
	match camera_mode:
		CameraMode.HOOD:
			hood_camera.fov = fov
		CameraMode.COCKPIT:
			if cockpit != null:
				cockpit.update(self, delta, fov)
		_:
			chase_camera.follow(self, delta, Input.is_action_pressed(&"look_back"), fov, maxf(shake, rough * 0.7))


func _physics_process(delta: float) -> void:
	if carried_by != null:
		_follow_truck()
		return
	if not simulated:
		return
	if controlled:
		_keep_upright(delta)
	if controlled and not _external_input and not passenger:
		_throttle_in = Input.get_action_strength(&"throttle")
		_brake_in = Input.get_action_strength(&"brake")
		_steer_in = Input.get_action_strength(&"steer_left") - Input.get_action_strength(&"steer_right")
		_handbrake_in = Input.is_action_pressed(&"handbrake")
	elif not controlled and not _external_input:
		_clear_input()
	_crash_cooldown_s = maxf(_crash_cooldown_s - delta, 0.0)
	if _spin_out_s > 0.0:
		_spin_out_s -= delta
		if absf(angular_velocity.y) < SPIN_OUT_RATE and absf(get_velocity().length()) > 2.0:
			apply_torque(Vector3.UP * _spin_out_side * mass * SPIN_OUT_TORQUE)
	_drive(delta)
	damage.step(delta, absf(get_speed_mps()))


func _drive(delta: float) -> void:
	var fwd: Vector3 = global_basis.z
	var speed_mps: float = linear_velocity.dot(fwd)
	var speed_kmh: float = speed_mps * KMH_PER_MPS
	var dead: bool = damage.is_engine_dead()
	if drivetrain.gear > 0:
		if _brake_in > PEDAL_THRESHOLD and _throttle_in < PEDAL_THRESHOLD and speed_kmh < tuning.reverse_select_kmh:
			drivetrain.set_reverse(true)
	elif _throttle_in > PEDAL_THRESHOLD and speed_kmh > -tuning.reverse_select_kmh:
		drivetrain.set_reverse(false)
	var reversing: bool = drivetrain.gear < 0
	var drive_pedal: float = 0.0 if dead else (_brake_in if reversing else _throttle_in)
	var brake_pedal: float = _throttle_in if reversing else _brake_in
	var grounded: bool = false
	var wheel_speed: float = 0.0
	for wheel: VehicleWheel3D in driven_wheels:
		if wheel.is_in_contact():
			grounded = true
		wheel_speed += absf(wheel.get_rpm()) * TAU * tuning.wheel_radius_m / VehicleDrivetrain.SECONDS_PER_MINUTE
	wheel_speed /= maxf(1.0, float(driven_wheels.size()))
	drivetrain.update(delta, wheel_speed, drive_pedal, grounded)
	# Damage and flat tyres lower the top speed.
	var health: float = damage.get_speed_factor()
	var governor: float = VehicleDrivetrain.governor_factor(tuning, speed_kmh / maxf(health, 0.05), reversing)
	var force: float = drivetrain.get_drive_force(drive_pedal) * governor * clampf(health * 1.2, 0.0, 1.0)
	for wheel: VehicleWheel3D in driven_wheels:
		wheel.engine_force = force / float(driven_wheels.size())
	_apply_brakes(delta, speed_kmh, drive_pedal, brake_pedal)
	_apply_grip(delta, speed_kmh, brake_pedal)
	# Speed-sensitive steering with a steering speed; a damaged car pulls to a side.
	var lock: float = VehicleDrivetrain.max_steer_for_speed(tuning, speed_kmh)
	var pull: float = damage.get_steer_pull() * clampf(absf(speed_kmh) / 40.0, 0.0, 1.0) * lock
	var target_steer: float = clampf(_steer_in * lock + pull, -lock, lock)
	var rate: float = tuning.steer_speed_rad_s
	if absf(target_steer) < absf(steering) or signf(target_steer) != signf(steering):
		rate = tuning.steer_return_rad_s
	steering = move_toward(steering, target_steer, rate * delta)
	_apply_body_forces(speed_mps)
	_skid_amount = _measure_skid(speed_mps)
	_read_wheel_offsets()


## Brakes as real forces (VehicleWheel3D.brake is an impulse per physics step), with fade on heavy trucks.
func _apply_brakes(delta: float, speed_kmh: float, drive_pedal: float, brake_pedal: float) -> void:
	var ticks: float = float(Engine.physics_ticks_per_second)
	var power: float = tuning.brake_force_n
	if tuning.brake_fade > 0.0:
		_brake_heat = clampf(_brake_heat + brake_pedal * power * absf(speed_kmh) / KMH_PER_MPS * delta * BRAKE_HEAT_PER_J_KG / mass - BRAKE_COOL_PER_S
				* delta, 0.0, 1.0)
		power *= 1.0 - tuning.brake_fade * _brake_heat
	var front_share: float = tuning.brake_front_share / float(maxi(front_wheels.size(), 1))
	var rear_share: float = (1.0 - tuning.brake_front_share) / float(maxi(rear_wheels.size(), 1))
	var front_brake: float = brake_pedal * power * front_share / ticks
	var rear_brake: float = brake_pedal * power * rear_share / ticks
	if drive_pedal < PEDAL_THRESHOLD and brake_pedal < PEDAL_THRESHOLD and absf(speed_kmh) < HOLD_BRAKE_KMH:
		var hold: float = tuning.hold_brake_force_n / float(wheels.size()) / ticks
		front_brake = maxf(front_brake, hold)
		rear_brake = maxf(rear_brake, hold)
	if _handbrake_in:
		rear_brake = maxf(rear_brake, tuning.handbrake_force_n / float(maxi(rear_wheels.size(), 1)) / ticks)
	for wheel: VehicleWheel3D in front_wheels:
		wheel.brake = front_brake
	for wheel: VehicleWheel3D in rear_wheels:
		wheel.brake = rear_brake
	_braking_visual = brake_pedal > BRAKE_LIGHT_THRESHOLD and (absf(speed_kmh) > 1.0 or _external_input)


## On its roof or side and not moving: after a moment it is put back on its wheels.
func _keep_upright(delta: float) -> void:
	if global_basis.y.y > 0.35 or linear_velocity.length() > 3.0:
		_flipped_s = 0.0
		return
	_flipped_s += delta
	if _flipped_s > UPRIGHT_AFTER_S:
		_flipped_s = 0.0
		var ahead: Vector3 = global_basis.z
		ahead.y = 0.0
		if ahead.length_squared() < 0.01:
			ahead = Vector3.BACK
		global_transform = Transform3D(Basis.looking_at(ahead.normalized(), Vector3.UP, true), global_position + Vector3.UP * 0.5)
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO


## 0..1 how hot the brakes are (heavy trucks lose force).
func get_brake_heat() -> float:
	return _brake_heat


func _apply_grip(delta: float, speed_kmh: float, brake_pedal: float) -> void:
	_surface_timer -= delta
	if _surface_timer <= 0.0:
		_surface_timer = ENVIRONMENT_POLL_S
		surface = VehicleSurface.at(global_position, rear_wheels[0].get_contact_body() if not rear_wheels.is_empty() else null)
		_update_dust(speed_kmh)
	var grip: float = VehicleSurface.grip(surface, _wetness, tuning.wet_grip_factor, tuning.offroad_factor)
	var front_factor: float = grip
	if not tuning.has_abs and brake_pedal > LOCK_PEDAL and absf(speed_kmh) > LOCK_MIN_KMH:
		front_factor *= LOCK_FRONT_GRIP
	var rear_factor: float = grip * (tuning.handbrake_rear_grip if _handbrake_in else 1.0) * (SPIN_OUT_GRIP if _spin_out_s > 0.0 else 1.0)
	for i: int in wheels.size():
		var number: int = i + 1 if i < 4 else 3 + i % 2
		var is_front: bool = i < 2
		wheels[i].wheel_friction_slip = (tuning.front_grip * front_factor if is_front else tuning.rear_grip * rear_factor) \
				* damage.get_tire_grip(number)


func _apply_body_forces(speed_mps: float) -> void:
	var velocity: Vector3 = linear_velocity
	var speed: float = velocity.length()
	var grounded: int = 0
	for wheel: VehicleWheel3D in wheels:
		if wheel.is_in_contact():
			grounded += 1
	if speed > 0.1:
		var resist: float = tuning.drag_coefficient * speed * speed + tuning.rolling_resistance * speed
		resist += float(damage.flat_count()) * mass * 0.35
		apply_central_force(-velocity / speed * resist)
	if grounded > 0:
		apply_central_force(-global_basis.y * tuning.downforce_coefficient * speed_mps * speed_mps)
	var tilt: float = global_basis.x.y
	var roll_rate: float = angular_velocity.dot(global_basis.z)
	var roll_torque: float = (tilt * tuning.anti_roll_angle_nm_per_kg + roll_rate * tuning.anti_roll_rate_nm_per_kg) * mass
	apply_torque(-global_basis.z * roll_torque)
	var help: float = tuning.stability_yaw_nm_per_kg
	if controlled:
		help *= STABILITY_BY_DIFFICULTY[clampi(GameState.difficulty, 0, STABILITY_BY_DIFFICULTY.size() - 1)]
	if grounded >= 3 and not _handbrake_in and help > 0.0 and _spin_out_s <= 0.0:
		var lateral: float = absf(velocity.dot(global_basis.x))
		if lateral > SLIDE_LATERAL_MPS:
			var yaw_rate: float = angular_velocity.dot(global_basis.y)
			apply_torque(-global_basis.y * yaw_rate * help * mass)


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


func _read_wheel_offsets() -> void:
	var values: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for i: int in mini(wheels.size(), 4):
		values[i] = clampf(wheels[i].position.y - spec.wheel_radius, -0.12, 0.12)
	_wheel_offsets = Vector4(values[0], values[1], values[2], values[3])


## Two-wheelers lean into the corner: atan(lateral acceleration / g).
func _update_lean(delta: float) -> void:
	if tuning.lean_max_deg <= 0.0:
		return
	var yaw_rate: float = angular_velocity.dot(global_basis.y)
	var lateral: float = yaw_rate * linear_velocity.dot(global_basis.z)
	var limit: float = deg_to_rad(tuning.lean_max_deg)
	var target: float = clampf(-atan(lateral / GRAVITY), -limit, limit)
	if absf(get_speed_kmh()) < 2.0:
		target = 0.05
	_lean = lerpf(_lean, target, 1.0 - exp(-LEAN_RATE * delta))
	_pivot.rotation.z = _lean
	_pivot.position.x = 0.0


## Lean angle of a two-wheeler (radians, + = to the right).
func get_lean() -> float:
	return _lean


func _update_dust(speed_kmh: float) -> void:
	var on: bool = VehicleSurface.LOOSE.has(surface) and absf(speed_kmh) > 15.0 and _wetness < 0.4
	if not on:
		if _dust != null:
			_dust.emitting = false
		return
	if _dust == null:
		_dust = VehicleDamage.make_puffs(18, 1.5, 1.1)
		_dust.name = "Dust"
		_dust.color = Color(0.62, 0.53, 0.4, 0.4)
		_dust.position = Vector3(0.0, 0.3, spec.axle_z[spec.axle_z.size() - 1] - 0.4)
		add_child(_dust)
	_dust.emitting = true


# -------------------------------------------------------------------------------------------- crashes
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var velocity: Vector3 = state.linear_velocity
	var change: Vector3 = velocity - _last_velocity
	_last_velocity = velocity
	if not simulated or _crash_cooldown_s > 0.0 or state.get_contact_count() == 0:
		return
	change.y *= 0.35
	var dv: float = change.length()
	if dv < CRASH_MIN_DV:
		return
	# The hit point: the contact farthest from the ground side.
	var local: Vector3 = Vector3.ZERO
	var other: Object = null
	var best: float = -INF
	for i: int in state.get_contact_count():
		var normal: Vector3 = state.get_contact_local_normal(i)
		var weight: float = 1.0 - absf(normal.y)
		if weight > best:
			best = weight
			local = global_transform.affine_inverse() * state.get_contact_local_position(i)
			other = state.get_contact_collider_object(i)
	if best < 0.35:
		return
	_crash_cooldown_s = CRASH_COOLDOWN_S
	_on_crash.call_deferred(dv, other as Node, local)


func _on_crash(dv: float, other: Node, local: Vector3) -> void:
	if other != null and not is_instance_valid(other):
		other = null
	damage.apply_impact(local, dv)
	if audio != null:
		audio.play_crash(clampf(dv / 12.0, 0.1, 1.0))
	if controlled:
		if chase_camera != null:
			chase_camera.kick(clampf(dv / 10.0, 0.15, 1.0))
		_rumble(clampf(dv / 14.0, 0.2, 1.0), RUMBLE_CRASH_S)
	crashed.emit(dv, other, local)


## The tail breaks away (a PIT, oil): the car spins for [param seconds]; [param side] +1 = the nose turns left.
func spin_out(side: float, seconds: float) -> void:
	_spin_out_side = signf(side)
	_spin_out_s = seconds


func _rumble(strength: float, seconds: float) -> void:
	if GameState.get_flag(&"rumble_off", false) == true:
		return
	for pad: int in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, strength * 0.6, strength, seconds)


# --------------------------------------------------------------------------------------------- toggles
func _read_toggles(delta: float) -> void:
	if spec.has_siren:
		if Input.is_action_just_pressed(&"siren_toggle"):
			set_siren(not siren_on)
		if Input.is_action_just_pressed(&"siren_tone"):
			cycle_siren_tone()
	if Input.is_action_just_pressed(&"vehicle_camera"):
		set_camera_mode(camera_mode + 1)
	if Input.is_action_just_pressed(&"exit_vehicle"):
		exit_requested.emit()
	if Input.is_action_just_pressed(&"flashlight"):
		set_lights_off(not lights_off)
	# Horn: tap = horn while held; hold past the threshold = one air-horn blast.
	if Input.is_action_pressed(&"horn"):
		if _horn_held_s == 0.0:
			horn_used.emit(false)
		_horn_held_s += delta
		if _horn_held_s >= Constants.INPUT_HOLD_THRESHOLD_S and not _air_horn_done and spec.has_siren:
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
	var rough: float = VehicleSurface.roughness(surface)
	if rough > 0.3 and absf(get_speed_kmh()) > 25.0 and not Input.get_connected_joypads().is_empty():
		_rumble(rough * 0.25, 0.1)


func _read_passenger_keys() -> void:
	if Input.is_action_just_pressed(&"vehicle_camera"):
		set_camera_mode(camera_mode + 1)
	if Input.is_action_just_pressed(&"exit_vehicle"):
		exit_requested.emit()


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
		if cockpit != null:
			cockpit.set_active(self, false)
		return
	if camera_mode == CameraMode.COCKPIT and cockpit == null and not spec.open:
		cockpit = VehicleCockpit.new()
		cockpit.name = "Cockpit"
		add_child(cockpit)
		cockpit.setup(self)
	if cockpit != null:
		cockpit.set_active(self, camera_mode == CameraMode.COCKPIT)
	match camera_mode:
		CameraMode.HOOD:
			hood_camera.make_current()
		CameraMode.COCKPIT:
			pass
		_:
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
	var on: bool = are_headlights_on() and controlled
	for i: int in _spots.size():
		var broken: bool = (damage.broken_lamps & (VehicleModel.HEAD_LEFT if i == 0 else VehicleModel.HEAD_RIGHT)) != 0
		_spots[i].visible = on and not broken
	model.set_head_lamps(-1.0 if lights_off else (1.0 if headlights_forced else 0.0))


func _update_lights(delta: float) -> void:
	model.set_brake(_braking_visual)
	model.set_reverse(drivetrain.gear < 0 and simulated and not damage.is_engine_dead())
	if not siren_on:
		if _bar_red != null and _bar_red.visible:
			_bar_red.visible = false
			_bar_blue.visible = false
		return
	_light_time = light_time_override if light_time_override >= 0.0 else _light_time + delta
	var levels: Vector4 = SirenLightPattern.levels(SirenLightPattern.pattern_for_tone(siren_tone), _light_time, reduced_flashing)
	model.set_bar(Vector4(levels.x, levels.y, levels.z * BAR_BLUE_BOOST, levels.w * BAR_BLUE_BOOST))
	if _bar_red == null:
		if not controlled and not full_fittings:
			return
		_bar_red = _make_bar_light("BarLightRed", BAR_RED, BAR_LIGHT_X)
		_bar_blue = _make_bar_light("BarLightBlue", BAR_BLUE, -BAR_LIGHT_X)
	var bar_energy: float = lerpf(BAR_LIGHT_ENERGY_DAY, BAR_LIGHT_ENERGY_NIGHT, _night)
	_bar_red.visible = true
	_bar_blue.visible = true
	_bar_red.light_energy = maxf(levels.x, levels.y) * bar_energy
	_bar_blue.light_energy = maxf(levels.z, levels.w) * bar_energy * BAR_BLUE_BOOST


# ----------------------------------------------------------------------------------------------- build
func _build_collision() -> void:
	for i: int in spec.boxes.size():
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = spec.boxes[i].size
		shape.shape = box
		shape.position = spec.boxes[i].get_center()
		shape.name = "BodyShape" if i == 0 else "BodyShape%d" % (i + 1)
		add_child(shape)


func _build_visuals() -> void:
	_pivot = Node3D.new()
	_pivot.name = "LeanPivot"
	add_child(_pivot)
	model = VehicleModel.new()
	model.name = "Model"
	_pivot.add_child(model)
	model.setup(spec)
	model.set_people_seed(absi(String(name).hash()))
	if not spec.palette.is_empty():
		model.set_paint(spec.palette[absi(String(name).hash()) % spec.palette.size()], spec.paint_b)
	if plate.is_empty():
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = String(name).hash() ^ get_instance_id()
		plate = VehicleDecals.make_plate(rng)
	model.set_plate(plate)
	damage = VehicleDamage.new()
	damage.name = "Damage"
	add_child(damage)
	damage.setup(self, spec, model)
	damage.push_bar = spec.id == &"old_cruiser"
	damage.stage_changed.connect(func(stage: int) -> void: damage_stage_changed.emit(stage))
	damage.tire_burst.connect(_on_tire_burst)


func _on_tire_burst(number: int) -> void:
	if audio != null:
		audio.play_tire_burst()
	if controlled:
		_rumble(0.8, 0.5)
	tire_burst.emit(number)


func _build_wheels() -> void:
	var count: int = spec.axle_z.size() * 2
	var rest_drop: float = GRAVITY / (float(count) * tuning.suspension_stiffness)
	var attach_y: float = spec.wheel_radius + tuning.suspension_rest_m - rest_drop
	var x: float = tuning.physics_track_m if tuning.physics_track_m > 0.0 else spec.track
	var names: Array[String] = ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]
	for a: int in spec.axle_z.size():
		for side: int in 2:
			var i: int = a * 2 + side
			var wheel: VehicleWheel3D = VehicleWheel3D.new()
			wheel.name = names[i] if i < names.size() else "Wheel%d" % (i + 1)
			wheel.position = Vector3(x if side == 0 else -x, attach_y, spec.axle_z[a])
			var front: bool = a == 0
			var drives: bool = tuning.driven == 2 or (tuning.driven == 1) == front
			wheel.use_as_steering = front
			wheel.use_as_traction = drives
			wheel.wheel_radius = spec.wheel_radius
			wheel.wheel_rest_length = tuning.suspension_rest_m
			wheel.suspension_travel = tuning.suspension_travel_m
			wheel.suspension_stiffness = tuning.suspension_stiffness
			wheel.suspension_max_force = tuning.max_suspension_force_n
			wheel.damping_compression = tuning.damping_compression
			wheel.damping_relaxation = tuning.damping_relaxation
			wheel.wheel_roll_influence = tuning.roll_influence
			wheel.wheel_friction_slip = tuning.front_grip if front else tuning.rear_grip
			add_child(wheel)
			wheels.append(wheel)
			if front:
				front_wheels.append(wheel)
			else:
				rear_wheels.append(wheel)
			if drives:
				driven_wheels.append(wheel)


func _ensure_audio() -> void:
	if audio != null:
		return
	audio = VehicleAudio.new()
	audio.name = "Audio"
	add_child(audio)


## Frees the sound players of a far AI car.
func drop_audio() -> void:
	if audio != null and not controlled and not full_fittings and not siren_on:
		audio.queue_free()
		audio = null


func _ensure_cameras() -> void:
	if chase_camera != null:
		return
	chase_camera = VehicleChaseCamera.new()
	chase_camera.name = "ChaseRig"
	chase_camera.size_factor = clampf(maxf(spec.length / 5.2, spec.height / 1.7), 0.72, 2.4)
	add_child(chase_camera)
	chase_camera.exclude_body(self)
	hood_camera = Camera3D.new()
	hood_camera.name = "HoodCamera"
	hood_camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	hood_camera.position = Vector3(0.0, spec.seats[0].y - 0.02 if spec.seat_count() > 0 else 1.2, minf(spec.seats[0].z + 1.35, spec.length * 0.5 - 0.2))
	hood_camera.rotation = Vector3(0.0, PI, 0.0)
	hood_camera.fov = tuning.camera_fov_still_deg
	add_child(hood_camera)


func _ensure_spots() -> void:
	if not _spots.is_empty():
		return
	var half: float = spec.width * 0.33 if tuning.lean_max_deg <= 0.0 else 0.02
	for side: float in [1.0, -1.0]:
		var spot: SpotLight3D = SpotLight3D.new()
		spot.name = "HeadlightSpot%s" % ("L" if side > 0.0 else "R")
		spot.position = Vector3(half * side, spec.wheel_radius * 2.1 + HEADLIGHT_SPOT_LIFT_M, spec.length * 0.5 + 0.05)
		spot.rotation = Vector3(-deg_to_rad(HEADLIGHT_SPOT_TILT_DEG), PI, 0.0)
		spot.spot_range = HEADLIGHT_SPOT_RANGE_M
		spot.spot_angle = HEADLIGHT_SPOT_ANGLE_DEG
		spot.spot_attenuation = HEADLIGHT_SPOT_FADE
		spot.light_energy = HEADLIGHT_SPOT_ENERGY
		spot.light_color = HEADLIGHT_COLOR
		spot.shadow_enabled = false
		spot.visible = false
		add_child(spot)
		_spots.append(spot)


func _make_bar_light(node_name: String, color: Color, x: float) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.name = node_name
	light.position = Vector3(x, spec.height + 0.25, 0.1)
	light.omni_range = BAR_LIGHT_RANGE_M
	light.light_color = color
	light.shadow_enabled = false
	light.visible = false
	add_child(light)
	return light


# --------------------------------------------------------------------------------------------- saving
## JSON-safe state (type, place, damage, upgrades, plate).
func get_state() -> Dictionary:
	var p: Vector3 = global_position
	return {"type": String(vehicle_type), "id": String(vehicle_id), "pos": [p.x, p.y, p.z], "yaw": global_rotation.y, "plate": plate,
			"damage": damage.get_state(), "upgrades": upgrades.get_state(), "number": int(model.plate.w)}


## Applies what get_state() wrote (not the type). The place is set by the caller (it may check it first).
func apply_state(state: Dictionary) -> void:
	vehicle_id = StringName(str(state.get("id", String(vehicle_id))))
	if state.has("plate"):
		set_plate(str(state["plate"]))
	set_fleet_number(int(state.get("number", 0)))
	upgrades.apply_state(state.get("upgrades", {}))
	refresh_upgrades()
	damage.apply_state(state.get("damage", {}))

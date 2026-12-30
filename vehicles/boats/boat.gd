class_name Boat
extends RigidBody3D
## A boat (partE §6.6): floats on four points that feel the waves one by one, planes, drifts in turns, brakes
## slowly, is pushed by the river current and the storm wind, has a siren, searchlight, horn, deck people walk on
## (RideFrame), moorings, tow rope, life ring, and an engine that stops when it is hit. Nobody is ever hurt by it:
## boats never sink, a full boat only stalls until it is pumped out.
## Forward = +Z. Driven by the player (set_controlled), by BoatDriver (AI) or by set_drive_input().
## Same duck-typed API as PoliceCar: set_controlled, is_controlled, set_drive_input, get_speed_kmh, set_siren,
## get_camera, play_door_sound, signal exit_requested.

signal siren_changed(on: bool, tone: int)
## E at the helm: the link decides (board the boat alongside, step on the quay, walk on deck).
signal exit_requested
signal horn_used(air_horn: bool)
signal camera_mode_changed(mode: int)
## The hull hit something solid (quay, boat, rock) with [param speed_kmh].
signal bumped(body: Node, speed_kmh: float)
signal engine_hit(health_ratio: float)
## reason: &"shot", &"damage", &"flooded", &"off", &"fuel"
signal engine_stopped(reason: StringName)
signal engine_started
signal grounded_changed(aground: bool)
signal flooded
## Moored at [param mooring]; perfect = came in without touching the quay (missions 3.4, optional goal).
signal docked(mooring: Mooring, perfect: bool)
signal undocked(mooring: Mooring)
## A passenger went over the side because of the wash of a fast boat; the crew pulls him out at once.
signal passenger_overboard(passenger: Node3D, culprit: Boat)
signal passenger_recovered(passenger: Node3D)

enum SirenTone { LIGHTS_ONLY, WAIL, YELP, HI_LO, RUMBLER }
enum CameraMode { NEAR, FAR, HELM }

const GROUP: StringName = &"boats"
const KMH: float = 3.6
const POINT_X: float = 0.36
const POINT_Z: float = 0.36
const MAX_SUBMERSION: float = 3.2
const FLOAT_DAMPING: float = 0.55
const TURN_RATE_GAIN: float = 2.2
const HEEL_MAX_DEG: float = 13.0
const GROUND_CLEARANCE_M: float = 0.12
const GROUND_DRAG: float = 3.5
const BUMP_MIN_KMH: float = 3.0
const DAMAGE_PER_KMH: float = 2.2
const DAMAGED_SPEED: float = 0.4
const FLOOD_ROLL_DEG: float = 13.0
const FLOOD_WAVE_M: float = 1.5
const FLOOD_RATE: float = 0.075
const PUMP_RATE: float = 0.03
const FLOOD_STALL_S: float = 6.0
const WASH_PERIOD_S: float = 1.7
const WASH_DECAY: float = 0.35
const WASH_OVERBOARD: float = 0.62
const WAKE_RADIUS_M: float = 26.0
const WAKE_CHECK_S: float = 0.25
const FAR_LOD_M: float = 170.0
const NEAR_LOD_M: float = 140.0
const WATER_DENSITY_AIR: float = 0.61
const ENV_POLL_S: float = 0.3
const TONE_NAME_KEYS: Array[String] = [
	"CAR_SIREN_LIGHTS", "CAR_SIREN_WAIL", "CAR_SIREN_YELP", "CAR_SIREN_HILO", "CAR_SIREN_RUMBLER"]
## Blue reads darker than red to the eye.
const BAR_BLUE_BOOST: float = 1.6
const BAR_EMISSION: float = 6.0
const HELM_CAMERA_UP: float = 1.62
const HOLD_BRAKE: float = 0.35

@export var kind: StringName = BoatCatalog.POLICE
## Unique id (radio unit, mark target, save). Empty = the node name.
@export var boat_id: StringName = &""
## May one jump on board from another boat (yacht, stopped fishing boat, smugglers)?
@export var boardable: bool = true
@export var available_tones: Array[int] = [0, 1, 2, 3, 4]
## Full physics only near the viewer; far boats follow a cheap model.
@export var auto_lod: bool = true

var spec: BoatSpec = null
var controlled: bool = false
var siren_on: bool = false
var siren_tone: int = SirenTone.WAIL
var reduced_flashing: bool = false
var camera_mode: int = CameraMode.NEAR
var engine_on: bool = true
## Quiet drift: engine off, no lamps, no wake (mission 3.6).
var silent: bool = false
var hull_health: float = 100.0
var engine_health: float = 100.0
var engine_dead: bool = false
var flood: float = 0.0
var aground: bool = false
var mooring: Mooring = null
var touched_quay: bool = false
var ride: RideFrame = null
var searchlight: Searchlight = null
var audio: SpecialAudio = null
var camera_rig: SpecialCamera = null
var helm_camera: Camera3D = null
var deck_lamp: OmniLight3D = null
var wake: BoatWake = null
var labels: Array[Label3D] = []
## Input ignored (tablet open): the boat idles.
var input_locked: bool = false
## The officer is on board but somebody else steers (SpecialVehiclesLink.hand_over_wheel).
var autopilot: bool = false
var tow_rope: TowRope = null
## Extra drag / limit while someone or something is towed (set by TowRope).
var simple: bool = false
## Seat index -> Node3D of who sits there (passengers, partners, rescued, arrested).
var seated: Dictionary[int, Node3D] = {}
## Smoothed throttle -1..1 after the engine's lag.
var power: float = 0.0
## Rocking from other boats' wakes, 0..1.
var wash: float = 0.0

var _throttle_in: float = 0.0
var _steer_in: float = 0.0
var _external_input: bool = false
var _rudder: float = 0.0
var _points: Array[Vector3] = []
var _point_k: float = 0.0
var _point_c: float = 0.0
var _wet: float = 1.0
var _lamps: Dictionary[StringName, StandardMaterial3D] = {}
var _light_time: float = 0.0
var _horn_held_s: float = 0.0
var _wash_time: float = 0.0
var _wash_culprit: Boat = null
var _wake_timer_s: float = 0.0
var _env_timer_s: float = 0.0
var _stall_s: float = 0.0
var _speed_before: Vector3 = Vector3.ZERO
var _bump_quiet_s: float = 0.0
var _simple_yaw: float = 0.0
var _simple_velocity: Vector3 = Vector3.ZERO
var _simple_yaw_rate: float = 0.0
var _lod_timer_s: float = 0.0
var _overboard: Node3D = null
var _moor_armed: bool = true


func _ready() -> void:
	if spec == null:
		spec = BoatCatalog.get_spec(kind)
	if boat_id == &"":
		boat_id = StringName(name)
	add_to_group(GROUP)
	collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	# Not the characters: a person on deck stands on the boat but never pushes it.
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	mass = spec.mass_kg
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -spec.draft_m * 0.4, 0.0)
	var h: float = spec.draft_m + spec.freeboard_m
	inertia = Vector3(spec.length_m * spec.length_m + h * h, spec.length_m * spec.length_m + spec.beam_m * spec.beam_m,
			spec.beam_m * spec.beam_m * 1.6 + h * h) * (mass / 12.0)
	var material: PhysicsMaterial = PhysicsMaterial.new()
	material.friction = 0.15
	material.bounce = 0.12
	physics_material_override = material
	body_entered.connect(_on_body_entered)
	engine_health = spec.engine_health
	_make_points()
	BoatBuilder.add_collision(self, spec)
	var visuals: Dictionary = BoatBuilder.build(self, spec)
	_lamps = visuals["lamps"]
	labels = visuals["labels"]
	_build_parts()
	set_controlled(false)


func _make_points() -> void:
	var x: float = spec.beam_m * POINT_X
	var z: float = spec.length_m * POINT_Z
	_points = [Vector3(x, -spec.draft_m, z), Vector3(-x, -spec.draft_m, z), Vector3(x, -spec.draft_m, -z), Vector3(-x, -spec.draft_m, -z)]
	if spec.length_m > 20.0:
		_points.append(Vector3(x, -spec.draft_m, 0.0))
		_points.append(Vector3(-x, -spec.draft_m, 0.0))
	_point_k = mass * 9.8 / (float(_points.size()) * spec.draft_m)
	_point_c = 2.0 * FLOAT_DAMPING * sqrt(_point_k * mass / float(_points.size()))


func _build_parts() -> void:
	ride = RideFrame.new()
	ride.name = "Ride"
	ride.bounds = AABB(Vector3(-spec.beam_m * 0.5 - 0.1, spec.deck_y - 0.6, -spec.length_m * 0.5 - 0.6),
			Vector3(spec.beam_m + 0.2, 6.0, spec.length_m + 1.0))
	add_child(ride)
	audio = SpecialAudio.new()
	add_child(audio)
	audio.add_sound(&"low", spec.engine_low, Constants.BUS_VEHICLES, 9.0, 220.0, -3.0)
	audio.add_sound(&"high", spec.engine_high, Constants.BUS_VEHICLES, 12.0, 320.0, -3.0)
	audio.add_sound(&"rush", "hull_rush", Constants.BUS_VEHICLES, 7.0, 120.0, -4.0)
	audio.add_sound(&"lap", "water_lap", Constants.BUS_AMBIENCE, 4.0, 45.0, -4.0)
	audio.add_sound(&"splash", "splash_big", Constants.BUS_SFX, 9.0, 140.0, -4.0)
	audio.add_sound(&"small_splash", "splash_small", Constants.BUS_SFX, 6.0, 90.0, -4.0)
	audio.add_sound(&"creak", "rope_creak", Constants.BUS_SFX, 5.0, 60.0, -4.0)
	audio.add_sound(&"clank", "coupling_clank", Constants.BUS_SFX, 8.0, 120.0, -3.0)
	audio.add_sound(&"horn", spec.horn, Constants.BUS_SIRENS, 30.0, 700.0, 0.0)
	for i: int in range(1, VehicleAudio.SIREN_PATHS.size()):
		if spec.has_siren:
			audio.add_sound(StringName("siren_%d" % i), VehicleAudio.SIREN_PATHS[i], Constants.BUS_SIRENS, 30.0, 500.0, -3.0)
	audio.set_position_of(&"low", spec.engine_position)
	audio.set_position_of(&"high", spec.engine_position)
	if spec.has_searchlight:
		searchlight = Searchlight.new()
		searchlight.name = "Searchlight"
		searchlight.position = spec.searchlight_position
		searchlight.rotation = Vector3(-0.08, PI, 0.0)
		add_child(searchlight)
	if spec.has_siren:
		deck_lamp = OmniLight3D.new()
		deck_lamp.name = "BarLight"
		deck_lamp.position = Vector3(0.0, 2.9, 0.4)
		deck_lamp.omni_range = 13.0
		deck_lamp.shadow_enabled = false
		deck_lamp.visible = false
		add_child(deck_lamp)
	wake = BoatWake.new()
	wake.name = "Wake"
	add_child(wake)
	wake.setup(self)
	for i: int in spec.passengers:
		var person: HumanModel = BoatPeople.make_passenger(hash([boat_id, i]), i)
		seat_person(i * 2 % spec.seats.size() if spec.seats.size() > 1 else 0, person, true)


# ------------------------------------------------------------------------------------------------ public API
## Gives the player's input to this boat (true) or takes it away.
func set_controlled(value: bool) -> void:
	controlled = value
	_external_input = false
	_throttle_in = 0.0
	_steer_in = 0.0
	if value and camera_rig == null:
		camera_rig = SpecialCamera.new()
		camera_rig.over_water = true
		add_child(camera_rig)
		camera_rig.exclude(self)
		helm_camera = Camera3D.new()
		helm_camera.name = "HelmCamera"
		helm_camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
		helm_camera.position = spec.helm + Vector3(0.0, HELM_CAMERA_UP, 0.1)
		helm_camera.rotation = Vector3(-0.06, PI, 0.0)
		helm_camera.fov = 75.0
		helm_camera.near = 0.08
		add_child(helm_camera)
	_apply_camera()


func is_controlled() -> bool:
	return controlled


## Input of an AI driver: throttle 0..1, brake 0..1 (= reverse), steer -1..1 (+ = left). [param _handbrake] unused.
func set_drive_input(throttle: float, brake: float, steer: float, _handbrake: bool = false) -> void:
	_external_input = true
	_throttle_in = clampf(throttle - brake, -1.0, 1.0)
	_steer_in = clampf(steer, -1.0, 1.0)


## Speed through the water along the boat's axis (km/h, negative astern).
func get_speed_kmh() -> float:
	return (get_velocity_now() - WaterProbe.get_flow(global_position.x, global_position.z)).dot(global_basis.z) * KMH


## World velocity (also in the cheap far model).
func get_velocity_now() -> Vector3:
	return _simple_velocity if simple else linear_velocity


## Compass heading in degrees: 0 = north (-Z), 90 = east (+X).
func get_heading_deg() -> float:
	var f: Vector3 = global_basis.z
	return fposmod(rad_to_deg(atan2(f.x, -f.z)), 360.0)


func get_top_speed_kmh() -> float:
	return spec.max_speed_kmh * _speed_factor()


## 0..1 (HUD: damage bar of the hull).
func get_damage_ratio() -> float:
	return 1.0 - clampf(hull_health / 100.0, 0.0, 1.0)


func set_siren(on: bool) -> void:
	if not spec.has_siren or siren_on == on:
		return
	siren_on = on
	_light_time = 0.0
	siren_changed.emit(siren_on, siren_tone)


func is_siren_on() -> bool:
	return siren_on


func get_siren_tone() -> int:
	return siren_tone


func get_siren_tone_key() -> String:
	return TONE_NAME_KEYS[clampi(siren_tone, 0, TONE_NAME_KEYS.size() - 1)]


func set_siren_tone(tone: int) -> void:
	if available_tones.has(tone) and tone != siren_tone:
		siren_tone = tone
		siren_changed.emit(siren_on, siren_tone)


func cycle_siren_tone() -> void:
	if available_tones.is_empty():
		return
	siren_tone = available_tones[(available_tones.find(siren_tone) + 1) % available_tones.size()]
	siren_changed.emit(siren_on, siren_tone)


func toggle_searchlight() -> bool:
	return searchlight.toggle() if searchlight != null else false


func sound_horn() -> void:
	audio.play(&"horn")
	horn_used.emit(false)


func get_camera() -> Camera3D:
	if camera_mode == CameraMode.HELM:
		return helm_camera
	return camera_rig.camera if camera_rig != null else null


func set_camera_mode(mode: int) -> void:
	camera_mode = posmod(mode, 3)
	_apply_camera()
	camera_mode_changed.emit(camera_mode)


## Boats have no door; kept so the enter / leave code of cars works: a step on the deck.
func play_door_sound(_opening: bool) -> void:
	audio.play(&"small_splash", 1.4, 0.4)


## Engine on / off (off = silent drift; dead engines stay off).
func set_engine(on: bool, reason: StringName = &"off") -> void:
	if on and engine_dead:
		return
	if engine_on == on:
		return
	engine_on = on
	if on:
		engine_started.emit()
	else:
		engine_stopped.emit(reason)


## Drifts dark and quiet: no engine, no lamps, almost no wake (mission 3.6). false = as before.
func set_silent(on: bool) -> void:
	silent = on
	set_engine(not on)


## A shot or a blow. [param at] = world point: near the engine it damages the engine (never people), elsewhere
## the hull. Returns true when the engine died of it. Weapons call it on whatever collider they hit.
func take_hit(amount: float, _source: Node = null, at: Vector3 = Vector3.INF) -> bool:
	var local: Vector3 = to_local(at) if at.is_finite() else spec.engine_position
	var box: AABB = AABB(spec.engine_position - spec.engine_size * 0.5, spec.engine_size).grow(0.35)
	if not box.has_point(local):
		hull_health = maxf(5.0, hull_health - amount * 0.1 / maxf(spec.durability / 6.0, 0.2))
		return false
	return damage_engine(amount)


func damage_engine(amount: float) -> bool:
	if engine_dead:
		return false
	engine_health = maxf(0.0, engine_health - amount)
	engine_hit.emit(engine_health / spec.engine_health)
	if engine_health <= 0.0:
		engine_dead = true
		set_engine(false, &"shot")
		wake.set_smoke(true)
		return true
	return false


## World point to aim at to stop this boat.
func get_engine_point() -> Vector3:
	return to_global(spec.engine_position)


func repair() -> void:
	hull_health = 100.0
	engine_health = spec.engine_health
	engine_dead = false
	flood = 0.0
	_stall_s = 0.0
	wake.set_smoke(false)
	set_engine(true)


## Puts [param person] on seat [param index] (he rides along, sitting). HumanModel passengers get the sitting
## pose. [param own] = the boat owns him (frees him with itself).
func seat_person(index: int, person: Node3D, own: bool = false) -> bool:
	if index < 0 or index >= spec.seats.size() or (seated.has(index) and is_instance_valid(seated[index])):
		return false
	seated[index] = person
	if own or person.get_parent() == null:
		add_child(person)
	elif person.get_parent() != self:
		person.reparent(self, false)
	person.position = spec.seats[index]
	person.rotation = Vector3(0.0, PI, 0.0)
	BoatPeople.sit(person)
	return true


func get_free_seat(arrested: bool = false) -> int:
	var order: Array[int] = []
	for i: int in spec.seats.size():
		order.append(i)
	if arrested:
		order.reverse()
	for i: int in order:
		if not seated.has(i) or not is_instance_valid(seated[i]):
			return i
	return -1


## Takes whoever sits on [param index] off the boat; returns him (still a child until reparented).
func unseat(index: int) -> Node3D:
	if not seated.has(index):
		return null
	var person: Node3D = seated[index]
	seated.erase(index)
	return person if is_instance_valid(person) else null


## Lands or launches the boat at [param xform] without a splash.
func place(xform: Transform3D) -> void:
	var x: Transform3D = xform
	x.origin.y = WaterProbe.get_height(xform.origin.x, xform.origin.z)
	global_transform = x
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_simple_velocity = Vector3.ZERO
	_simple_yaw = x.basis.get_euler().y
	power = 0.0
	if is_inside_tree():
		reset_physics_interpolation()


## Speed at once (missions that start in the middle of a chase, tests).
func set_speed_kmh(kmh: float) -> void:
	linear_velocity = global_basis.z * (kmh / KMH)
	_simple_velocity = linear_velocity
	power = clampf(kmh / spec.max_speed_kmh, -1.0, 1.0)


# ----------------------------------------------------------------------------------------------- moorings
## The free mooring the boat may use now (near, slow, lined up), or null.
func find_mooring() -> Mooring:
	if not is_inside_tree() or mooring != null:
		return null
	for node: Node in get_tree().get_nodes_in_group(Mooring.GROUP):
		var m: Mooring = node as Mooring
		if m != null and m.can_take(self):
			return m
	return null


## Ties up at [param m] (E at the quay). Ropes pull the boat gently into place.
func moor(m: Mooring) -> bool:
	if m == null or not m.take(self):
		return false
	mooring = m
	_moor_armed = false
	var perfect: bool = not touched_quay
	audio.play(&"creak")
	docked.emit(m, perfect)
	touched_quay = false
	return true


func unmoor() -> void:
	if mooring == null:
		return
	var m: Mooring = mooring
	mooring = null
	m.release(self)
	touched_quay = false
	undocked.emit(m)


## Starts a "perfect docking" attempt (mission 3.4): forgets earlier touches.
func start_docking_check() -> void:
	touched_quay = false


# ------------------------------------------------------------------------------------------------- physics
func _physics_process(delta: float) -> void:
	WaterProbe.update()
	if controlled and autopilot:
		pass # A partner has the wheel (BoatDriver gives the input) while the officer stands by the rail.
	elif controlled and not input_locked:
		_throttle_in = Input.get_action_strength(&"throttle") - Input.get_action_strength(&"brake")
		_steer_in = Input.get_action_strength(&"steer_left") - Input.get_action_strength(&"steer_right")
	elif controlled:
		_throttle_in = 0.0
		_steer_in = 0.0
	elif not _external_input:
		_throttle_in = 0.0
		_steer_in = 0.0
	_update_lod(delta)
	_update_engine(delta)
	_bump_quiet_s = maxf(0.0, _bump_quiet_s - delta)
	if mooring != null:
		# Casts off with the throttle, once it was let go after tying up.
		if absf(_throttle_in) < 0.05:
			_moor_armed = true
		elif absf(_throttle_in) > 0.2 and _moor_armed:
			unmoor()
	if simple:
		_simple_step(delta)
	else:
		_float(delta)
		_drive(delta)
		_update_flooding(delta)
	_update_wash(delta)
	_make_wake_waves(delta)
	_speed_before = linear_velocity


func _update_engine(delta: float) -> void:
	if _stall_s > 0.0:
		_stall_s -= delta
		if _stall_s <= 0.0 and not engine_dead and not silent:
			set_engine(true)
	var wanted: float = _throttle_in if engine_on and not aground and mooring == null else 0.0
	if aground and engine_on:
		# Only backing out helps.
		wanted = minf(_throttle_in, 0.0)
	power = move_toward(power, wanted, delta / maxf(spec.throttle_lag_s, 0.05))
	_rudder = move_toward(_rudder, _steer_in, delta * 3.0)


## Top speed share after waves, hull damage and water in the boat.
func _speed_factor() -> float:
	var waves: float = clampf(WaterProbe.get_wave_height() * WaterProbe.wave_share(global_position.x, global_position.z) / 2.5, 0.0, 1.0)
	var f: float = 1.0 - spec.wave_loss * waves
	if hull_health <= 5.0:
		f *= DAMAGED_SPEED
	elif hull_health < 40.0:
		f *= lerpf(0.65, 1.0, hull_health / 40.0)
	return f * (1.0 - 0.35 * flood)


## Buoyancy: every point is pushed up by the water above it and damped against the moving surface.
func _float(_delta: float) -> void:
	var t: float = WaterProbe.now()
	var wet_points: int = 0
	for i: int in _points.size():
		var offset: Vector3 = global_basis * _points[i]
		var p: Vector3 = global_position + offset
		var level: float = WaterProbe.get_height_at(p.x, p.z, t)
		if wash > 0.01:
			level += signf(_points[i].x) * wash * 0.42 * sin(_wash_time * TAU / WASH_PERIOD_S) * minf(1.0, spec.beam_m / 3.0)
		var depth: float = level - p.y
		if depth <= 0.0:
			continue
		wet_points += 1
		var rise: float = (WaterProbe.get_height_at(p.x, p.z, t + 0.04) - WaterProbe.get_height_at(p.x, p.z, t - 0.04)) / 0.08
		var velocity: Vector3 = linear_velocity + angular_velocity.cross(offset - global_basis * center_of_mass)
		var force: float = _point_k * minf(depth, spec.draft_m * MAX_SUBMERSION) + _point_c * (rise - velocity.y)
		if force > 0.0:
			apply_force(Vector3.UP * force, offset)
	_wet = float(wet_points) / float(_points.size())


func _drive(delta: float) -> void:
	var up_ok: float = clampf(global_basis.y.y, 0.0, 1.0)
	var fwd: Vector3 = Vector3(global_basis.z.x, 0.0, global_basis.z.z).normalized()
	var side: Vector3 = Vector3(global_basis.x.x, 0.0, global_basis.x.z).normalized()
	var flow: Vector3 = WaterProbe.get_flow(global_position.x, global_position.z)
	var rel: Vector3 = linear_velocity - flow
	var v: float = rel.dot(fwd)
	var vmax: float = spec.get_max_speed_mps() * _speed_factor()
	if power < 0.0:
		vmax = spec.reverse_kmh / KMH
	var full: float = mass * spec.accel
	var thrust: float = full * power * _wet * up_ok
	# Drag that just balances full power at the top speed; the linear part stops the boat slowly at the end.
	var r: float = v / maxf(spec.get_max_speed_mps() * _speed_factor() if v >= 0.0 else spec.reverse_kmh / KMH, 0.5)
	var drag: float = full * (0.24 * r + 0.76 * r * absf(r)) * maxf(_wet, 0.15)
	apply_central_force(fwd * (thrust - drag))
	# Sideways: the hull resists, but slides.
	var slip: float = rel.dot(side)
	apply_central_force(-side * slip * mass * spec.lateral_drag * maxf(_wet, 0.1) * (1.0 + 0.5 * absf(r)))
	# Turning needs water at the rudder: speed, or the propeller's stream.
	var bite: float = clampf(absf(v) / maxf(vmax * 0.28, 1.0), 0.0, 1.0) * signf(v) if absf(v) > 0.4 else 0.0
	bite = clampf(bite + 0.42 * power * float(engine_on), -1.0, 1.0)
	var yaw_wanted: float = _rudder * deg_to_rad(spec.turn_deg_s) * bite * lerpf(1.0, 0.72, clampf(r, 0.0, 1.0))
	var yaw_rate: float = angular_velocity.y
	apply_torque(Vector3.UP * (yaw_wanted - yaw_rate) * inertia.y * TURN_RATE_GAIN * maxf(_wet, 0.1))
	# Trim: the bow lifts on the hump, settles when planing; heel into the turn.
	var kmh: float = v * KMH
	var trim: float = 0.0
	if spec.plane_kmh > 0.0 and kmh > 0.0:
		var x: float = kmh / spec.plane_kmh
		trim = spec.plane_pitch_deg * (x * exp(1.0 - x) * 0.85 + 0.35 * smoothstep(1.2, 2.2, x)) * lerpf(0.6, 1.0, maxf(power, 0.0))
	else:
		trim = 1.2 * clampf(r, 0.0, 1.0)
	var k_pitch: float = _point_k * float(_points.size()) * pow(spec.length_m * POINT_Z, 2.0)
	var k_roll: float = _point_k * float(_points.size()) * pow(spec.beam_m * POINT_X, 2.0)
	apply_torque(-global_basis.x * k_pitch * deg_to_rad(trim) * _wet)
	var heel: float = deg_to_rad(HEEL_MAX_DEG) * clampf(_rudder * r * 1.4, -1.0, 1.0) * (1.0 if spec.plane_kmh > 0.0 else -0.4)
	apply_torque(-global_basis.z * k_roll * heel * _wet)
	if spec.plane_kmh > 0.0:
		apply_central_force(Vector3.UP * mass * 9.8 * 0.35 * smoothstep(0.8, 2.4, kmh / spec.plane_kmh) * _wet)
	# Roll and pitch damping by the water.
	apply_torque(-global_basis.z * angular_velocity.dot(global_basis.z) * inertia.z * 1.6 * _wet)
	apply_torque(-global_basis.x * angular_velocity.dot(global_basis.x) * inertia.x * 1.1 * _wet)
	# Wind on the side of the boat (felt from rain on, strong in a storm).
	var wind: Vector3 = SpecialWeather.get_wind(global_position, WaterProbe.now()) - linear_velocity
	wind.y = 0.0
	var pressure: float = WATER_DENSITY_AIR * spec.wind_area_m2 * wind.length()
	apply_central_force(side * wind.dot(side) * pressure + fwd * wind.dot(fwd) * pressure * 0.12)
	if mooring != null:
		_hold_at_mooring()
	_check_ground(fwd, v, delta)


func _hold_at_mooring() -> void:
	var pose: Transform3D = mooring.get_boat_pose(self)
	var to: Vector3 = pose.origin - global_position
	to.y = 0.0
	var flat: Vector3 = Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	apply_central_force((to * 2.2 - flat * 2.4).limit_length(4.0) * mass)
	var angle: float = wrapf(pose.basis.get_euler().y - global_rotation.y, -PI, PI)
	apply_torque(Vector3.UP * (angle * 2.0 - angular_velocity.y * 2.4) * inertia.y)


func _check_ground(fwd: Vector3, v: float, _delta: float) -> void:
	var bow: Vector3 = global_position + fwd * spec.length_m * 0.3 * (1.0 if v >= -0.2 else -1.0)
	var depth: float = WaterProbe.get_depth(bow.x, bow.z)
	var now_aground: bool = depth < spec.draft_m + GROUND_CLEARANCE_M
	if now_aground:
		linear_velocity.x *= exp(-GROUND_DRAG * _delta) if power >= 0.0 else 1.0
		linear_velocity.z *= exp(-GROUND_DRAG * _delta) if power >= 0.0 else 1.0
	if now_aground != aground:
		aground = now_aground
		grounded_changed.emit(aground)
		if aground:
			audio.play(&"clank", 0.6)


## A storm sea from the side fills the boat: cut the waves at an angle (partE §6.6). Full = the engine stalls for
## a few seconds, then the pumps win; no boat ever sinks.
func _update_flooding(delta: float) -> void:
	var waves: float = WaterProbe.get_wave_height() * WaterProbe.wave_share(global_position.x, global_position.z)
	var roll: float = absf(rad_to_deg(asin(clampf(global_basis.x.y, -1.0, 1.0))))
	if waves > FLOOD_WAVE_M and roll > FLOOD_ROLL_DEG and spec.length_m < 20.0:
		flood = minf(1.0, flood + FLOOD_RATE * delta * (roll / FLOOD_ROLL_DEG) * waves)
		if flood >= 1.0 and _stall_s <= 0.0 and not engine_dead:
			_stall_s = FLOOD_STALL_S
			set_engine(false, &"flooded")
			flooded.emit()
			flood = 0.75
	else:
		flood = maxf(0.0, flood - PUMP_RATE * delta)


# ------------------------------------------------------------------------------------------- wakes of others
func _update_wash(delta: float) -> void:
	if wash <= 0.0:
		return
	_wash_time += delta
	wash = maxf(0.0, wash - WASH_DECAY * delta * wash - 0.02 * delta)
	if spec.passengers > 0 and wash > WASH_OVERBOARD and _overboard == null:
		_drop_passenger()


## Another boat's wash reaches this one. [param strength] 0..1.
func apply_wash(strength: float, culprit: Boat = null) -> void:
	if strength <= wash:
		return
	if wash < 0.05:
		_wash_time = 0.0
	wash = clampf(strength, 0.0, 1.0)
	_wash_culprit = culprit


func _make_wake_waves(delta: float) -> void:
	_wake_timer_s -= delta
	if _wake_timer_s > 0.0:
		return
	_wake_timer_s = WAKE_CHECK_S
	var energy: float = get_wash_strength()
	if energy < 0.12 or not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: Boat = node as Boat
		if other == null or other == self:
			continue
		var gap: float = global_position.distance_to(other.global_position) - (spec.beam_m + other.spec.beam_m) * 0.5
		if gap < WAKE_RADIUS_M:
			other.apply_wash(energy * clampf(1.0 - maxf(gap, 0.0) / WAKE_RADIUS_M, 0.0, 1.0) * clampf(6.0 / other.spec.beam_m, 0.4, 1.3), self)


## How much of a wave this boat makes now (0..1+): grows with the square of the speed.
func get_wash_strength() -> float:
	var v: float = absf(get_speed_kmh()) / 60.0
	return clampf(v * v, 0.0, 1.4) * spec.wake_size


func _drop_passenger() -> void:
	for index: int in seated.keys():
		var person: Node3D = seated[index]
		if not is_instance_valid(person) or index >= spec.passengers * 2:
			continue
		_overboard = person
		seated.erase(index)
		audio.play(&"splash")
		passenger_overboard.emit(person, _wash_culprit)
		BoatPeople.go_overboard(self, person, index, _on_passenger_back)
		return


func _on_passenger_back(person: Node3D, index: int) -> void:
	_overboard = null
	if is_instance_valid(person):
		seat_person(index, person)
		passenger_recovered.emit(person)


# ------------------------------------------------------------------------------------------------- contacts
func _on_body_entered(other: Node) -> void:
	var speed_kmh: float = (_speed_before - linear_velocity).length() * KMH
	var other_boat: Boat = other as Boat
	if not (other is CharacterBody3D) and other_boat == null:
		touched_quay = true
	if speed_kmh < BUMP_MIN_KMH or _bump_quiet_s > 0.0:
		return
	_bump_quiet_s = 0.4
	hull_health = maxf(5.0, hull_health - maxf(0.0, speed_kmh - 6.0) * DAMAGE_PER_KMH / maxf(spec.durability, 1.0))
	audio.play(&"clank", 0.75, clampf(speed_kmh / 30.0, 0.2, 1.0))
	if camera_rig != null and controlled:
		camera_rig.add_shake(clampf(speed_kmh / 25.0, 0.2, 1.0))
	bumped.emit(other, speed_kmh)


# ---------------------------------------------------------------------------------------------- far model
func _update_lod(delta: float) -> void:
	if not auto_lod:
		return
	_lod_timer_s -= delta
	if _lod_timer_s > 0.0:
		return
	_lod_timer_s = 0.5
	var viewer: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if controlled or tow_rope != null or not ride.get_riders().is_empty() or viewer == null:
		set_simple(false)
		return
	var d: float = viewer.global_position.distance_to(global_position)
	if simple and d < NEAR_LOD_M:
		set_simple(false)
	elif not simple and d > FAR_LOD_M:
		set_simple(true)


## Cheap far model: no forces, the boat follows its throttle and rudder and lies on the water.
func set_simple(on: bool) -> void:
	if simple == on:
		return
	simple = on
	if on:
		_simple_velocity = linear_velocity
		_simple_yaw = global_rotation.y
		_simple_yaw_rate = angular_velocity.y
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
	else:
		freeze = false
		linear_velocity = _simple_velocity
		angular_velocity = Vector3(0.0, _simple_yaw_rate, 0.0)


func _simple_step(delta: float) -> void:
	var fwd: Vector3 = Vector3(sin(_simple_yaw), 0.0, cos(_simple_yaw))
	var flow: Vector3 = WaterProbe.get_flow(global_position.x, global_position.z)
	var rel: Vector3 = _simple_velocity - flow
	var vmax: float = spec.get_max_speed_mps() * _speed_factor()
	var v: float = rel.dot(fwd)
	var r: float = v / maxf(vmax if v >= 0.0 else spec.reverse_kmh / KMH, 0.5)
	v += spec.accel * (power - (0.24 * r + 0.76 * r * absf(r))) * delta
	var bite: float = clampf(clampf(absf(v) / maxf(vmax * 0.28, 1.0), 0.0, 1.0) * signf(v) + 0.42 * power, -1.0, 1.0)
	_simple_yaw_rate = lerpf(_simple_yaw_rate, _rudder * deg_to_rad(spec.turn_deg_s) * bite, 1.0 - exp(-TURN_RATE_GAIN * delta))
	_simple_yaw += _simple_yaw_rate * delta
	var slip: Vector3 = (rel - fwd * rel.dot(fwd)) * exp(-spec.lateral_drag * delta)
	_simple_velocity = Vector3(sin(_simple_yaw), 0.0, cos(_simple_yaw)) * v + slip + flow
	_simple_velocity.y = 0.0
	if mooring != null:
		_simple_velocity = Vector3.ZERO
	var at: Vector3 = global_position + _simple_velocity * delta
	at.y = WaterProbe.get_height(at.x, at.z)
	var ahead: float = WaterProbe.get_height(at.x + fwd.x * spec.length_m * 0.35, at.z + fwd.z * spec.length_m * 0.35)
	var astern: float = WaterProbe.get_height(at.x - fwd.x * spec.length_m * 0.35, at.z - fwd.z * spec.length_m * 0.35)
	at.y = (at.y + ahead + astern) / 3.0
	var pitch: float = atan2(ahead - astern, spec.length_m * 0.7)
	global_transform = Transform3D(Basis.from_euler(Vector3(-pitch, _simple_yaw, 0.0)), at)


# ------------------------------------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if controlled and not input_locked:
		_read_toggles(delta)
	_env_timer_s -= delta
	if _env_timer_s <= 0.0:
		_env_timer_s = ENV_POLL_S
	_update_lamps(delta)
	_update_sounds()
	if controlled and camera_rig != null:
		var ratio: float = absf(get_speed_kmh()) / spec.max_speed_kmh
		if camera_mode != CameraMode.HELM:
			camera_rig.follow(global_position, global_rotation.y, global_basis.x.y, ratio, Input.is_action_pressed(&"look_back"), delta)
		if searchlight != null and searchlight.on and searchlight.target == null:
			var aim: Array[Vector3] = camera_rig.get_aim() if camera_mode != CameraMode.HELM else [helm_camera.global_position, -helm_camera.global_basis.z] as Array[Vector3]
			searchlight.aim_at(aim[0] + aim[1] * 90.0)


func _read_toggles(delta: float) -> void:
	if spec.has_siren and Input.is_action_just_pressed(&"siren_toggle"):
		set_siren(not siren_on)
	if spec.has_siren and Input.is_action_just_pressed(&"siren_tone"):
		cycle_siren_tone()
	if Input.is_action_just_pressed(&"flashlight"):
		toggle_searchlight()
	if Input.is_action_just_pressed(&"vehicle_camera"):
		set_camera_mode(camera_mode + 1)
	if Input.is_action_just_pressed(&"exit_vehicle"):
		exit_requested.emit()
	if Input.is_action_pressed(&"horn"):
		if _horn_held_s == 0.0:
			sound_horn()
		_horn_held_s += delta
		if _horn_held_s > 1.3:
			_horn_held_s = 0.0
	else:
		_horn_held_s = 0.0


func _update_lamps(delta: float) -> void:
	if _lamps.is_empty():
		return
	var levels: Vector4 = Vector4.ZERO
	if siren_on:
		_light_time += delta
		levels = SirenLightPattern.levels(SirenLightPattern.pattern_for_tone(siren_tone), _light_time, reduced_flashing)
	_lamps[&"bar_red_a"].emission_energy_multiplier = levels.x * BAR_EMISSION
	_lamps[&"bar_red_b"].emission_energy_multiplier = levels.y * BAR_EMISSION
	_lamps[&"bar_blue_a"].emission_energy_multiplier = levels.z * BAR_EMISSION * BAR_BLUE_BOOST
	_lamps[&"bar_blue_b"].emission_energy_multiplier = levels.w * BAR_EMISSION * BAR_BLUE_BOOST
	if deck_lamp != null:
		deck_lamp.visible = siren_on
		var red: float = maxf(levels.x, levels.y)
		var blue: float = maxf(levels.z, levels.w)
		deck_lamp.light_color = Color(1.0, 0.08, 0.05) if red > blue else Color(0.1, 0.25, 1.0)
		deck_lamp.light_energy = maxf(red, blue) * lerpf(0.15, 1.5, SpecialWeather.night_factor())


func _update_sounds() -> void:
	var speed: float = absf(get_speed_kmh())
	var r: float = clampf(speed / spec.max_speed_kmh, 0.0, 1.0)
	var load: float = absf(power)
	var running: float = 1.0 if engine_on else 0.0
	audio.set_loop(&"low", running * clampf(0.75 - load * 0.55, 0.12, 0.75), 0.9 + load * 0.5)
	audio.set_loop(&"high", running * clampf(load * 0.9 + r * 0.2 - 0.08, 0.0, 1.0), 0.62 + 0.5 * maxf(load * 0.7, r))
	audio.set_loop(&"rush", clampf(r * 1.2 - 0.05, 0.0, 1.0), 0.8 + 0.4 * r)
	audio.set_loop(&"lap", clampf(0.5 - r * 2.0, 0.0, 0.5))
	for i: int in range(1, VehicleAudio.SIREN_PATHS.size()):
		if spec.has_siren:
			audio.set_loop(StringName("siren_%d" % i), 1.0 if siren_on and siren_tone == i else 0.0)


func _apply_camera() -> void:
	if camera_rig == null:
		return
	if not controlled:
		camera_rig.set_active(false)
		helm_camera.current = false
		return
	if camera_mode == CameraMode.HELM:
		camera_rig.active = false
		helm_camera.make_current()
		return
	var far: float = 1.55 if camera_mode == CameraMode.FAR else 1.0
	camera_rig.set_view(spec.camera_distance * far, spec.camera_height * lerpf(1.0, far, 0.6), spec.camera_pitch)
	camera_rig.set_active(true)

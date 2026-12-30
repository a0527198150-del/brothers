class_name Helicopter
extends CharacterBody3D
## Helicopter with an assisted, forgiving flight (partE 6.7): let go and it hovers and levels itself, height is held,
## near walls and on the way down the assistant slows it, it never crashes. Forward = +Z, origin between the skids.
## The player flies it with the air_* actions, a HelicopterPilot (AI) with [method set_flight_input].
## Same calls as the police car: set_controlled, set_siren (strobes), get_speed_kmh, get_camera, exit_requested.

signal exit_requested
signal took_off
signal landed(on: Node3D)
signal bumped(strength: float)
signal engine_started
signal engine_stopped
## Weather or a helicopter overhead keeps it on the ground: &"storm", &"fog", &"blocked".
signal takeoff_refused(reason: StringName)
signal target_marked(target: Node3D)
signal photo_taken(targets: Array[Node3D])

enum View { FAR, NEAR, BELLY }

const GROUP: StringName = &"helicopters"
const VEHICLE_GROUP: StringName = &"special_vehicles"
const KIND_POLICE: StringName = &"police_helicopter"
const KIND_PRIVATE: StringName = &"private_helicopter"
const GROUND_PROBE_M: float = 300.0
const LIFT_AT: float = 0.92
const BLUR_FROM_RPM: float = 0.35
const ROTOR_RAD_S: float = 34.0
const ASSIST_INTERVAL_S: float = 0.12
const MOUSE_AIM_M: float = 160.0
## The rotor keeps this far from walls.
const AVOID_M: float = 8.5

@export var kind: StringName = KIND_POLICE

var body_node: Node3D = null
var rotor: MeshInstance3D = null
var tail_rotor: MeshInstance3D = null
var searchlight: Searchlight = null
var camera_rig: SpecialCamera = null
var belly_camera: Camera3D = null
var audio: SpecialAudio = null
var wash: RotorWash = null
var pilot_model: Node3D = null
var labels: Array[Label3D] = []
## 0 = standing rotor .. 1 = flying speed.
var engine: float = 0.0
var engine_on: bool = false
## Seconds from cold to flying speed (the Fox's machine takes long on purpose).
var start_time_s: float = AircraftNumbers.HELI_START_S
var on_ground: bool = true
## Height of the skids above whatever is under them.
var ground_clearance: float = 0.0
var input_locked: bool = false
var strobes_on: bool = false
var view: View = View.FAR
var zoom: float = 0.0
## What the light and the belly camera follow (T), and circles around by itself when the pilot lets go.
var tracked: Node3D = null
var hold_circle: bool = true
## The assistant is taking it down by itself (E over a free flat place).
var auto_landing: bool = false
var seated: Dictionary[int, Node3D] = {}
## AI may switch wind off (cut scenes).
var wind_share: float = AircraftNumbers.HELI_WIND_SHARE

var _forward_in: float = 0.0
var _side_in: float = 0.0
var _yaw_in: float = 0.0
var _up_in: float = 0.0
var _controlled: bool = false
var _yaw: float = 0.0
var _yaw_rate: float = 0.0
var _air: Vector3 = Vector3.ZERO
var _last_air: Vector3 = Vector3.ZERO
var _pitch: float = 0.0
var _roll: float = 0.0
var _turn: float = 0.0
var _assist_s: float = 0.0
## Speed the assistant allows toward the wall ahead.
var _limit: float = INF
var _climb_help: float = 0.0
var _strobe: Array[OmniLight3D] = []
var _strobe_meshes: Array[MeshInstance3D] = []
var _t: float = 0.0
var _aim: Vector3 = Vector3.FORWARD * 60.0
var _ground: Node3D = null
var _refused_s: float = 0.0
var _heading_before: float = 0.0


static func create(new_kind: StringName) -> Helicopter:
	var h: Helicopter = Helicopter.new()
	h.kind = new_kind
	h.name = "PoliceHelicopter" if new_kind == KIND_POLICE else "PrivateHelicopter"
	return h


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(VEHICLE_GROUP)
	collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	HelicopterBuilder.add_collision(self)
	body_node = Node3D.new()
	body_node.name = "Body"
	add_child(body_node)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Hull"
	mi.mesh = HelicopterBuilder.body_mesh(kind == KIND_POLICE)
	body_node.add_child(mi)
	rotor = _spinner(HelicopterBuilder.rotor_mesh(false), HelicopterBuilder.blur_mesh(HelicopterBuilder.ROTOR_R), Vector3(0.0, HelicopterBuilder.ROTOR_Y, HelicopterBuilder.ROTOR_Z), "Rotor")
	tail_rotor = _spinner(HelicopterBuilder.rotor_mesh(true), HelicopterBuilder.blur_mesh(0.86), HelicopterBuilder.TAIL_ROTOR, "TailRotor")
	(tail_rotor.get_node(^"Blur") as Node3D).rotation.z = PI * 0.5
	if kind == KIND_POLICE:
		_police_parts()
	_add_audio()
	wash = RotorWash.new()
	add_child(wash)
	camera_rig = SpecialCamera.new()
	camera_rig.fill_strength = 2.4
	camera_rig.recentre = true
	camera_rig.roll_share = 0.35
	camera_rig.vertical_rate = 7.0
	camera_rig.fast_fov = 80.0
	add_child(camera_rig)
	camera_rig.exclude(self)
	_apply_view()
	belly_camera = Camera3D.new()
	belly_camera.name = "BellyCamera"
	belly_camera.top_level = true
	belly_camera.far = 1600.0
	belly_camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	add_child(belly_camera)
	_yaw = rotation.y
	_probe_ground()


func _spinner(mesh: ArrayMesh, blur: ArrayMesh, at: Vector3, node_name: String) -> MeshInstance3D:
	var s: MeshInstance3D = MeshInstance3D.new()
	s.name = node_name
	s.mesh = mesh
	s.position = at
	body_node.add_child(s)
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.name = "Blur"
	disc.mesh = blur
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.visible = false
	s.add_child(disc)
	return s


func _police_parts() -> void:
	searchlight = Searchlight.new()
	searchlight.show_head = true
	searchlight.range_m = 190.0
	searchlight.angle_deg = 6.0
	searchlight.energy = 14.0
	searchlight.position = HelicopterBuilder.LAMP
	body_node.add_child(searchlight)
	for side: float in [1.0, -1.0]:
		var s: Vector3 = HelicopterBuilder.section(-0.2)
		var label: Label3D = Label3D.new()
		label.text = tr("AIR_TEXT_POLICE")
		label.font = UIManager.get_font(&"ui_black")
		label.font_size = 96
		label.pixel_size = 0.0046
		label.outline_size = 0
		label.modulate = Color(0.9, 0.92, 0.95)
		label.shaded = true
		label.double_sided = false
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		label.position = Vector3(side * 0.44, 1.98, -2.62)
		label.rotation = Vector3(0.0, side * (PI * 0.5 + 0.28), 0.0)
		label.position.x = side * (HelicopterBuilder.section(-2.62).y + 0.06)
		body_node.add_child(label)
		labels.append(label)
		var badge: MeshInstance3D = MeshInstance3D.new()
		badge.name = "Badge"
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE * 0.5
		badge.mesh = quad
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_texture = PoliceBadge.get_texture()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		badge.material_override = mat
		badge.position = Vector3(side * (s.y * 0.95 + 0.03), 1.06, 1.05)
		badge.rotation = Vector3(0.36, side * PI * 0.5, 0.0)
		badge.rotation_order = EULER_ORDER_YXZ
		body_node.add_child(badge)
	for i: int in 2:
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.name = "Strobe%d" % i
		lamp.light_color = Color(0.25, 0.45, 1.0) if i == 0 else Color(1.0, 0.18, 0.12)
		lamp.omni_range = 13.0
		lamp.light_energy = 0.0
		lamp.shadow_enabled = false
		lamp.position = Vector3(0.0, 0.42, 0.4 - 0.9 * float(i))
		body_node.add_child(lamp)
		_strobe.append(lamp)
		var bulb: MeshInstance3D = MeshInstance3D.new()
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 0.09
		ball.height = 0.14
		ball.radial_segments = 10
		ball.rings = 5
		bulb.mesh = ball
		bulb.position = lamp.position + Vector3.UP * 0.12
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = lamp.light_color * 0.3
		m.emission_enabled = true
		m.emission = lamp.light_color
		m.emission_energy_multiplier = 0.0
		bulb.material_override = m
		body_node.add_child(bulb)
		_strobe_meshes.append(bulb)


func _add_audio() -> void:
	audio = SpecialAudio.new()
	audio.position = Vector3(0.0, 2.4, 0.0)
	add_child(audio)
	audio.add_sound(&"rotor", "heli_rotor", Constants.BUS_VEHICLES, 30.0, 650.0, 0.0)
	audio.add_sound(&"turbine", "heli_turbine", Constants.BUS_VEHICLES, 14.0, 260.0, -7.0)


# ------------------------------------------------------------------------------------------------- engine
## Starts the engine; flying speed after [member start_time_s] (or [param seconds]).
func start_engine(seconds: float = -1.0) -> void:
	if seconds > 0.0:
		start_time_s = seconds
	if not engine_on:
		engine_on = true
		engine_started.emit()


## Runs down; only on the ground.
func stop_engine() -> void:
	if on_ground and engine_on:
		engine_on = false
		engine_stopped.emit()


func is_ready_to_fly() -> bool:
	return engine >= LIFT_AT


## Full speed at once (missions that begin in the air, tests).
func set_flying(at: Vector3, yaw: float) -> void:
	engine_on = true
	engine = 1.0
	on_ground = false
	_air = Vector3.ZERO
	velocity = Vector3.ZERO
	_yaw = yaw
	global_position = at
	rotation = Vector3(0.0, yaw, 0.0)
	_probe_ground()


# ------------------------------------------------------------------------------------------------- control
func set_controlled(value: bool) -> void:
	_controlled = value
	if value:
		_heading_before = _yaw
		start_engine()
		camera_rig.set_active(true)
		_set_view(View.FAR)
	else:
		camera_rig.set_active(false)
		belly_camera.current = false
		set_flight_input(0.0, 0.0, 0.0, 0.0)
		if on_ground:
			stop_engine()


func is_controlled() -> bool:
	return _controlled


## The four controls, each -1..1: forward / back, side (+ = left), turn (+ = left), up / down.
func set_flight_input(forward: float, side: float, turn: float, up: float) -> void:
	_forward_in = clampf(forward, -1.0, 1.0)
	_side_in = clampf(side, -1.0, 1.0)
	_yaw_in = clampf(turn, -1.0, 1.0)
	_up_in = clampf(up, -1.0, 1.0)


## Same order as the cars: throttle = up, brake = down, steer = turn.
func set_drive_input(throttle: float, brake: float, steer: float, _handbrake: bool = false) -> void:
	set_flight_input(_forward_in, _side_in, steer, throttle - brake)


func get_speed_kmh() -> float:
	return Vector2(velocity.x, velocity.z).length() * 3.6


func get_altitude_m() -> float:
	return ground_clearance


## Pitch and roll as drawn (HUD horizon).
func get_attitude() -> Vector2:
	return Vector2(_pitch, _roll)


func get_heading() -> float:
	return _yaw


func get_camera() -> Camera3D:
	return belly_camera if view == View.BELLY else camera_rig.camera


func set_siren(on: bool) -> void:
	strobes_on = on


func siren_like_strobes() -> bool:
	return strobes_on


func play_door_sound(_opening: bool = true) -> void:
	pass


## Why it may not lift off now (&"" = it may).
func get_block_reason() -> StringName:
	var reason: StringName = SpecialWeather.helicopter_block_reason(global_position)
	if reason != &"":
		return reason
	return &"blocked" if get_blocker() != null else &""


## Another helicopter that hovers in front of / over this one (mission 4.10), or null.
func get_blocker() -> Helicopter:
	if not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: Helicopter = node as Helicopter
		if other == null or other == self or other.on_ground:
			continue
		var d: Vector3 = other.global_position - global_position
		if Vector2(d.x, d.z).length() < AircraftNumbers.BLOCK_RADIUS_M and d.y > AircraftNumbers.BLOCK_HEIGHT_M.x and d.y < AircraftNumbers.BLOCK_HEIGHT_M.y:
			return other
	return null


func _physics_process(delta: float) -> void:
	_t += delta
	if _controlled and not input_locked:
		_read_player_input()
	elif _controlled:
		set_flight_input(0.0, 0.0, 0.0, 0.0)
	engine = move_toward(engine, 1.0 if engine_on else 0.0, delta / (start_time_s if engine_on else AircraftNumbers.HELI_STOP_S))
	_probe_ground()
	_refused_s = maxf(0.0, _refused_s - delta)
	if on_ground:
		_on_ground(delta)
	else:
		_fly(delta)
	_tilt(delta)
	_animate(delta)
	if _controlled or camera_rig.active:
		_cameras(delta)


func _on_ground(delta: float) -> void:
	velocity = Vector3.ZERO
	_air = Vector3.ZERO
	_yaw_rate = 0.0
	auto_landing = false
	if _up_in > 0.15 and is_ready_to_fly():
		var reason: StringName = get_block_reason()
		if reason != &"":
			if _refused_s <= 0.0:
				_refused_s = 2.5
				takeoff_refused.emit(reason)
			return
		on_ground = false
		_air.y = 0.6
		took_off.emit()
	elif ground_clearance > 0.05:
		# Settles onto whatever is there.
		move_and_collide(Vector3.DOWN * minf(ground_clearance, 2.0 * delta))


func _fly(delta: float) -> void:
	var turn: float = _yaw_in
	var forward: float = _forward_in
	var side: float = _side_in
	var up: float = _up_in
	if auto_landing:
		forward = 0.0
		side = 0.0
		turn = 0.0
		up = -0.75
	elif _controlled and tracked != null and is_instance_valid(tracked) and hold_circle and absf(forward) + absf(side) + absf(turn) < 0.05:
		var auto: Vector3 = _circle_input()
		forward = auto.x
		side = auto.y
		turn = auto.z
	_yaw_rate = lerpf(_yaw_rate, turn * AircraftNumbers.HELI_YAW_RATE * lerpf(1.0, 0.62, clampf(get_speed_kmh() / 180.0, 0.0, 1.0)), 1.0 - exp(-4.0 * delta))
	_yaw = wrapf(_yaw + _yaw_rate * delta, -PI, PI)
	var basis_yaw: Basis = Basis(Vector3.UP, _yaw)
	_assist_s -= delta
	if _assist_s <= 0.0:
		_assist_s = ASSIST_INTERVAL_S
		_look_ahead()
	var local: Vector3 = basis_yaw.inverse() * Vector3(_air.x, 0.0, _air.z)
	var want: Vector3 = Vector3(side * AircraftNumbers.HELI_SIDE_MPS, 0.0, forward * (AircraftNumbers.HELI_FORWARD_MPS if forward > 0.0 else AircraftNumbers.HELI_BACK_MPS))
	want = want.limit_length(_limit)
	# Near the ground it can't race.
	want = want.limit_length(lerpf(4.0, 60.0, clampf(ground_clearance / 12.0, 0.0, 1.0)))
	var rate: float = AircraftNumbers.HELI_ACCEL if want.length() > local.length() else AircraftNumbers.HELI_BRAKE
	local = local.move_toward(want, rate * delta)
	var flat: Vector3 = basis_yaw * local
	var climb: float = up * (AircraftNumbers.HELI_UP_MPS if up > 0.0 else AircraftNumbers.HELI_DOWN_MPS) + _climb_help
	if climb < 0.0:
		climb = -minf(-climb, lerpf(AircraftNumbers.HELI_TOUCH_MPS, AircraftNumbers.HELI_DOWN_MPS, clampf((ground_clearance - 0.6) / AircraftNumbers.HELI_FLARE_M, 0.0, 1.0)))
	if global_position.y > AircraftNumbers.HELI_CEILING_M:
		climb = minf(climb, 0.0)
	_air = Vector3(flat.x, move_toward(_air.y, climb, AircraftNumbers.HELI_LIFT_ACCEL * delta), flat.z)
	velocity = _air
	if ground_clearance > 1.0 and wind_share > 0.0:
		var wind: Vector3 = SpecialWeather.get_wind(global_position, _t) * wind_share
		velocity += Vector3(wind.x, 0.0, wind.z)
	# A soft breath up and down in the hover.
	velocity.y += sin(_t * 1.3) * 0.12 * clampf(ground_clearance - 1.0, 0.0, 1.0)
	rotation = Vector3(0.0, _yaw, 0.0)
	var before: Vector3 = velocity
	move_and_slide()
	if get_slide_collision_count() > 0:
		var n: Vector3 = get_slide_collision(0).get_normal()
		var hit: float = maxf(0.0, -before.dot(n))
		if n.y > 0.7 and ground_clearance < 0.35:
			_touch_down()
			return
		if hit > 0.8:
			# The assistant swings away from the wall: nothing breaks.
			_air += n * (hit + 2.5)
			bumped.emit(hit)
			camera_rig.add_shake(clampf(hit * 0.15, 0.2, 1.0))
	elif ground_clearance < 0.12 and _air.y <= 0.0:
		_touch_down()


func _touch_down() -> void:
	on_ground = true
	auto_landing = false
	_air = Vector3.ZERO
	velocity = Vector3.ZERO
	camera_rig.add_shake(0.35)
	landed.emit(_ground)


## Slows down in time before walls and lifts over low roofs.
func _look_ahead() -> void:
	_limit = INF
	_climb_help = 0.0
	var flat: Vector3 = Vector3(_air.x, 0.0, _air.z)
	if flat.length() < 2.0 or not is_inside_tree():
		return
	var brake: float = AircraftNumbers.HELI_BRAKE * 0.7
	var reach: float = AVOID_M + flat.length_squared() / (2.0 * brake) + flat.length() * AircraftNumbers.HELI_AVOID_S * 0.3
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var near: float = reach
	for h: float in [0.8, 3.0]:
		var from: Vector3 = global_position + Vector3.UP * h
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + flat.normalized() * reach, Constants.PHYSICS_LAYER_WORLD, [get_rid()])
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty() and (hit["normal"] as Vector3).y < 0.7:
			near = minf(near, from.distance_to(hit["position"]))
	if near < reach:
		_limit = sqrt(2.0 * brake * maxf(0.0, near - AVOID_M))
		_climb_help = 3.5 * (1.0 - near / reach)


func _probe_ground() -> void:
	if not is_inside_tree():
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var best: float = GROUND_PROBE_M
	_ground = null
	for p: Vector2 in [Vector2(0.0, 0.0), Vector2(1.1, 1.5), Vector2(-1.1, 1.5), Vector2(1.1, -1.5), Vector2(-1.1, -1.5)]:
		if best < 0.4 and p == Vector2(0.0, 0.0):
			continue
		var from: Vector3 = global_transform * Vector3(p.x, 0.6, p.y)
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * GROUND_PROBE_M, Constants.PHYSICS_LAYER_WORLD, [get_rid()])
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			var d: float = from.y - (hit["position"] as Vector3).y - 0.6
			if d < best:
				best = d
				_ground = hit["collider"] as Node3D
		if on_ground:
			break
		if ground_clearance > 25.0:
			break
	if WaterProbe.is_water(global_position.x, global_position.z):
		best = minf(best, global_position.y - WaterProbe.get_height(global_position.x, global_position.z))
	ground_clearance = maxf(0.0, best)


## Is there a free, flat, dry place for the skids right below? (E = land by itself)
func can_land_here() -> bool:
	if ground_clearance > 60.0 or WaterProbe.is_water(global_position.x, global_position.z):
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var low: float = INF
	var high: float = -INF
	for x: float in [-2.2, 0.0, 2.2]:
		for z: float in [-2.6, 0.0, 2.6]:
			var from: Vector3 = global_transform * Vector3(x, 0.4, z)
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 70.0, Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES, [get_rid()])
			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty():
				return false
			low = minf(low, (hit["position"] as Vector3).y)
			high = maxf(high, (hit["position"] as Vector3).y)
	return high - low < 0.6


func _tilt(delta: float) -> void:
	var accel: Vector3 = (_air - _last_air) / maxf(delta, 0.001)
	_last_air = _air
	var back: Basis = Basis(Vector3.UP, _yaw).inverse()
	var a: Vector3 = back * accel
	var v: Vector3 = back * _air
	var pitch: float = clampf(v.z * 0.0052 + a.z * 0.028, -0.32, 0.36)
	var roll: float = clampf(-v.x * 0.012 - a.x * 0.02 - _yaw_rate * absf(v.z) * 0.012, -0.5, 0.5)
	if on_ground:
		pitch = 0.0
		roll = 0.0
	var k: float = 1.0 - exp(-3.2 * delta)
	_pitch = lerpf(_pitch, pitch, k)
	_roll = lerpf(_roll, roll, k)
	body_node.rotation = Vector3(_pitch, 0.0, _roll)


func _animate(delta: float) -> void:
	_turn = fposmod(_turn + engine * ROTOR_RAD_S * delta, TAU)
	rotor.rotation.y = -_turn
	tail_rotor.rotation.x = _turn * 1.6
	var blur: bool = engine > BLUR_FROM_RPM
	(rotor.get_node(^"Blur") as Node3D).visible = blur
	(tail_rotor.get_node(^"Blur") as Node3D).visible = blur
	var load: float = clampf(absf(_up_in) * 0.3 + _air.length() / 60.0, 0.0, 1.0)
	audio.set_loop(&"rotor", clampf(engine * 1.2 - 0.2, 0.0, 1.0) * (0.8 + 0.2 * load), 0.45 + 0.55 * engine + 0.06 * load)
	audio.set_loop(&"turbine", clampf(engine * 1.6, 0.0, 1.0), 0.4 + 0.6 * engine)
	wash.strength = engine
	wash.clearance = ground_clearance
	var flash: float = fposmod(_t * 1.6, 1.0)
	for i: int in _strobe.size():
		var lit: bool = strobes_on and engine > 0.05 and (flash < 0.12 or (flash > 0.2 and flash < 0.3)) == (i == 0) and flash < 0.62
		_strobe[i].light_energy = 5.0 if lit else 0.0
		(_strobe_meshes[i].material_override as StandardMaterial3D).emission_energy_multiplier = 7.0 if lit else 0.0


# ------------------------------------------------------------------------------------------------- player
func _read_player_input() -> void:
	var slide: bool = Input.is_action_pressed(&"air_slide")
	var lateral: float = Input.get_axis(&"air_yaw_right", &"air_yaw_left")
	set_flight_input(Input.get_axis(&"air_back", &"air_forward"), lateral if slide else 0.0, 0.0 if slide else lateral, Input.get_axis(&"air_down", &"air_up"))
	if auto_landing and (absf(_forward_in) > 0.2 or absf(_up_in) > 0.2 or absf(lateral) > 0.2):
		auto_landing = false
	if Input.is_action_just_pressed(&"air_exit") and on_ground:
		exit_requested.emit()
	elif Input.is_action_just_pressed(&"air_land") and not on_ground and can_land_here():
		auto_landing = true
	if Input.is_action_just_pressed(&"air_view"):
		_set_view(View.NEAR if view == View.FAR else View.FAR)
	if Input.is_action_just_pressed(&"air_camera"):
		if view == View.BELLY:
			take_photo()
		else:
			_set_view(View.BELLY)
	if Input.is_action_just_pressed(&"flashlight") and searchlight != null:
		searchlight.toggle()
	if Input.is_action_just_pressed(&"siren_toggle"):
		strobes_on = not strobes_on


func _unhandled_input(event: InputEvent) -> void:
	if not _controlled or input_locked or view != View.BELLY:
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom + 0.12, 0.0, 1.0)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom - 0.12, 0.0, 1.0)
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			_set_view(View.FAR)


func _set_view(new_view: View) -> void:
	view = new_view
	_apply_view()
	if view == View.BELLY:
		belly_camera.make_current()
	elif _controlled:
		camera_rig.camera.make_current()


func _apply_view() -> void:
	if view == View.NEAR:
		camera_rig.set_view(9.0, 3.0, -0.14)
	else:
		camera_rig.set_view(16.0, 4.2, -0.24)


## Where the light, the belly camera and T point: the middle of the screen.
func get_aim_ray() -> Array[Vector3]:
	if view == View.BELLY:
		return [belly_camera.global_position, -belly_camera.global_basis.z]
	return camera_rig.get_aim()


func _cameras(delta: float) -> void:
	camera_rig.follow(global_position, _yaw, _roll, get_speed_kmh() / 190.0, Input.is_action_pressed(&"look_back") if InputMap.has_action(&"look_back") else false, delta)
	var ray: Array[Vector3] = camera_rig.get_aim()
	if tracked != null and is_instance_valid(tracked):
		_aim = tracked.global_position + Vector3.UP
	else:
		tracked = null
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray[0] + ray[1] * 8.0, ray[0] + ray[1] * 420.0, Constants.PHYSICS_LAYER_WORLD, [get_rid()])
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		_aim = hit["position"] if not hit.is_empty() else ray[0] + ray[1] * MOUSE_AIM_M
	if searchlight != null:
		searchlight.aim_at(_aim)
	var eye: Vector3 = body_node.to_global(HelicopterBuilder.CAMERA_BALL + Vector3(0.0, -0.25, 0.2))
	var to: Vector3 = (_aim - eye).normalized()
	if to.length() > 0.5:
		var wanted: Basis = Basis.looking_at(to, Vector3.UP if absf(to.y) < 0.98 else Vector3.FORWARD)
		belly_camera.global_transform = Transform3D(belly_camera.global_basis.orthonormalized().slerp(wanted, 1.0 - exp(-9.0 * delta)), eye)
	belly_camera.fov = lerpf(AircraftNumbers.HELI_ZOOM.x, AircraftNumbers.HELI_ZOOM.y, zoom)


## Locks light and camera on [param target] (null = free again). Same as T on it.
func track(target: Node3D) -> void:
	tracked = target
	if searchlight != null:
		searchlight.lock(target)
	if target != null:
		target_marked.emit(target)


## Circles round the tracked target when the hands are off: [forward, side, turn].
func _circle_input() -> Vector3:
	var to: Vector3 = tracked.global_position - global_position
	to.y = 0.0
	var local: Vector3 = Basis(Vector3.UP, _yaw).inverse() * to
	var radius: float = 38.0
	var bearing: float = atan2(local.x, local.z)
	var side_push: float = -0.55
	var forward: float = clampf((to.length() - radius) / 40.0, -0.8, 0.9)
	return Vector3(forward, side_push if to.length() < radius * 1.6 else 0.0, clampf(bearing * 1.6, -1.0, 1.0))


## Evidence photo of what the belly camera sees now.
func take_photo() -> Array[Node3D]:
	var seen: Array[Node3D] = AirSight.visible_targets(belly_camera, [&"suspects", &"traffic_vehicles", &"special_vehicles", &"evidence"], 420.0)
	seen.erase(self)
	photo_taken.emit(seen)
	return seen


# ------------------------------------------------------------------------------------------------- people
## Puts [param person] on seat [param index] (0 = pilot, right front; 1 left front; 2, 3 back). He is only drawn there.
func seat_person(person: Node3D, index: int) -> void:
	seated[index] = person
	var seats: Array[Vector3] = [HelicopterBuilder.SEAT_PILOT, HelicopterBuilder.SEAT_LEFT]
	seats.append_array(HelicopterBuilder.SEATS_BACK)
	if person.get_parent() != null:
		person.reparent(body_node, false)
	else:
		body_node.add_child(person)
	person.position = seats[clampi(index, 0, 3)]
	person.rotation = Vector3(0.0, PI, 0.0)
	if index == 0:
		PersonPose.hold_wheel(person, true, HelicopterBuilder.SEAT_TOP)
	else:
		PersonPose.sit(person, HelicopterBuilder.SEAT_TOP, index)


## Where somebody gets out: [param side] +1 = left, -1 = right.
func get_exit_point(side: float = -1.0) -> Vector3:
	return global_transform * Vector3(side * 1.9, 0.1, 1.0)


## A crew of two (pilot Adams of the neighbouring district in mission 4.10, or the station's air team).
func add_crew(count: int = 2, look_seed: int = 71) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = look_seed
	for i: int in mini(count, 2):
		var m: HumanModel = HumanModel.new()
		m.look = HumanLook.police_officer(rng) if kind == KIND_POLICE else HumanLook.random_suspect(rng)
		m.name = "Crew%d" % i
		seat_person(m, i)


# ------------------------------------------------------------------------------------------------- save
func get_state() -> Dictionary:
	return {"kind": String(kind), "x": global_position.x, "y": global_position.y, "z": global_position.z, "yaw": _yaw}


func apply_state(state: Dictionary) -> void:
	global_position = Vector3(float(state.get("x", 0.0)), float(state.get("y", 0.0)), float(state.get("z", 0.0)))
	_yaw = float(state.get("yaw", 0.0))
	rotation = Vector3(0.0, _yaw, 0.0)

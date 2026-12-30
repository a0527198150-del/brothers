class_name LightPlane
extends Node3D
## A small plane flown by its own pilot (AI): lands on a runway, taxies, turns round, takes off, stops when the way is
## blocked, lands in an emergency with a dead engine and smoke. Turning propeller = danger zone: whoever comes near
## it from the front is pushed back, nobody is ever hurt. When it stands, the pilot is reached at the left door (E),
## from the side or from behind. A moved static body, like the trains. Forward = +Z.

signal touched_down
signal stopped
signal taxi_done
signal airborne
## Out of the area (free it).
signal gone
## Cars or people stand on its way; it brakes and stands. After [member give_up_after_s] the pilot gives up.
signal way_blocked(by: Node3D)
signal pilot_gave_up
signal went_around
signal landed_safely
## Somebody opened the pilot's door while the plane stood.
signal pilot_reached(actor: Node)
signal propeller_warning(person: Node3D)

enum State { PARKED, TAXI, RUN_UP, CLIMB, APPROACH, ROLLOUT, HELD }

const GROUP: StringName = &"planes"
const ROLL_LEVEL_M: float = 0.0
const FLARE_FROM_M: float = 4.0
const APPROACH_M: float = 950.0
const TOUCH_AFTER_M: float = 70.0
const CLEAR_WIDTH_M: float = 6.5
const AROUND_S: float = 42.0
const BLOCK_CHECK_S: float = 0.2
const PEOPLE_GROUPS: Array[StringName] = [&"player", &"police_officers", &"suspects", &"civilians", &"pedestrians", &"kids"]

@export var kind: StringName = PlaneBuilder.LIGHT

var state: State = State.PARKED
var speed: float = 0.0
var prop: float = 0.0
var engine_on: bool = false
## Engine failed: it glides, smokes, and can't go round again.
var emergency: bool = false
## Lamps off (mission 5.6: lands in the dark).
var lights_on: bool = true
var give_up_after_s: float = 3.0
var pilot: Node3D = null
var body: StaticBody3D = null
var door: Interactable = null
var audio: SpecialAudio = null
var runway_from: Vector3 = Vector3.ZERO
var runway_to: Vector3 = Vector3.ZERO
var _along: float = 0.0
var _height: float = 0.0
var _side: float = 0.0
var _yaw: float = 0.0
var _pitch: float = 0.0
var _roll: float = 0.0
var _path: PackedVector3Array = PackedVector3Array()
var _path_i: int = 0
var _prop_node: MeshInstance3D = null
var _blur: MeshInstance3D = null
var _smoke: CPUParticles3D = null
var _dust: CPUParticles3D = null
var _beam: SpotLight3D = null
var _block_s: float = 0.0
var _blocker: Node3D = null
var _held_s: float = 0.0
var _before_hold: State = State.PARKED
var _gave_up: bool = false
var _around_s: float = 0.0
var _t: float = 0.0
var _warned: Dictionary[int, float] = {}


static func create(new_kind: StringName, look_seed: int = 5) -> LightPlane:
	var p: LightPlane = LightPlane.new()
	p.kind = new_kind
	p.name = "Plane_%s" % new_kind
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = look_seed
	var m: HumanModel = HumanModel.new()
	m.look = HumanLook.random_civilian(rng)
	p.pilot = m
	return p


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(&"special_vehicles")
	process_physics_priority = -58
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Hull"
	mi.mesh = PlaneBuilder.body_mesh(kind)
	add_child(mi)
	_prop_node = MeshInstance3D.new()
	_prop_node.name = "Propeller"
	_prop_node.mesh = PlaneBuilder.prop_mesh()
	_prop_node.position = Vector3(0.0, PlaneBuilder.PROP_Y, PlaneBuilder.NOSE_Z)
	add_child(_prop_node)
	_blur = MeshInstance3D.new()
	_blur.mesh = HelicopterBuilder.blur_mesh(PlaneBuilder.PROP_R)
	_blur.rotation.x = PI * 0.5
	_blur.position = _prop_node.position + Vector3(0.0, 0.0, 0.03)
	_blur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blur)
	body = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	body.collision_mask = 0
	PlaneBuilder.add_collision(body, kind)
	add_child(body)
	if pilot != null:
		add_child(pilot)
		pilot.position = PlaneBuilder.get_seat(kind)
		pilot.rotation.y = PI
		PersonPose.hold_wheel(pilot, true, PlaneBuilder.SEAT_TOP)
	door = Interactable.new()
	door.name = "PilotDoor"
	door.kind = Interactable.KIND_USE
	door.prompt_key = "AIR_PROMPT_PILOT_DOOR"
	door.range_m = 2.0
	door.position = Vector3(1.15, 1.1, -0.1)
	door.enabled = false
	door.interaction_completed.connect(func(actor: Node) -> void: _on_door(actor))
	add_child(door)
	_beam = SpotLight3D.new()
	_beam.position = Vector3(0.0, 1.2, PlaneBuilder.NOSE_Z + 0.2)
	_beam.rotation = Vector3(-0.12, PI, 0.0)
	_beam.spot_range = 70.0
	_beam.spot_angle = 18.0
	_beam.light_energy = 7.0
	_beam.shadow_enabled = false
	add_child(_beam)
	_smoke = _puffs(Color(0.12, 0.12, 0.12, 0.55), Vector3(0.0, 1.6, 2.2), Vector3(0.0, 0.25, -1.0), 4.0)
	_dust = _puffs(Color(0.55, 0.49, 0.4, 0.3), Vector3(0.0, 0.3, -2.4), Vector3(0.0, 0.2, -1.0), 6.0)
	audio = SpecialAudio.new()
	audio.position = Vector3(0.0, 1.5, 2.0)
	add_child(audio)
	audio.add_sound(&"engine", "plane_engine", Constants.BUS_VEHICLES, 20.0, 520.0, 0.0)
	_yaw = rotation.y
	_place(global_position, 0.0, 0.0)


func _puffs(tint: Color, at: Vector3, way: Vector3, fast: float) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.amount = 34
	p.lifetime = 1.6
	p.emitting = false
	p.local_coords = false
	p.position = at
	p.direction = way
	p.spread = 14.0
	p.initial_velocity_min = fast * 0.6
	p.initial_velocity_max = fast
	p.gravity = Vector3(0.0, 0.7, 0.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 1.3
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = RotorWash._puff()
	quad.material = m
	p.mesh = quad
	p.color = tint
	add_child(p)
	return p


# ------------------------------------------------------------------------------------------------- orders
func start_engine() -> void:
	engine_on = true


func stop_engine() -> void:
	engine_on = false


func park(at: Vector3, yaw: float) -> void:
	state = State.PARKED
	speed = 0.0
	_yaw = yaw
	_place(at, 0.0, 0.0)


## Comes in over [param from] (the near end of the runway) and stops before [param to]. Begins 950 m out.
func land(from: Vector3, to: Vector3) -> void:
	runway_from = from
	runway_to = to
	state = State.APPROACH
	engine_on = not emergency
	prop = 1.0
	speed = AircraftNumbers.PLANE_APPROACH_MPS
	_along = -APPROACH_M
	_side = 0.0
	_yaw = _runway_yaw()
	_fly_approach(0.0)


## The same with a dead engine and smoke (dispatch "emergency landing"): needs a clear runway.
func land_in_emergency(from: Vector3, to: Vector3) -> void:
	emergency = true
	land(from, to)
	engine_on = false


## Rolls along [param points] on the ground (out of the runway, to the hangar).
func taxi(points: PackedVector3Array) -> void:
	_path = points
	_path_i = 0
	start_engine()
	state = State.TAXI
	_gave_up = false


## Runs along the runway from where it stands toward [param to] and lifts off, unless somebody blocks the way.
func take_off(to: Vector3) -> void:
	runway_from = global_position
	runway_to = Vector3(to.x, global_position.y, to.z)
	_along = 0.0
	_side = 0.0
	_gave_up = false
	start_engine()
	state = State.RUN_UP


func is_moving() -> bool:
	return speed > 0.3


func is_in_air() -> bool:
	return _height > 0.3


func get_speed_kmh() -> float:
	return speed * 3.6


func _runway_dir() -> Vector3:
	var d: Vector3 = runway_to - runway_from
	d.y = 0.0
	return d.normalized()


func _runway_yaw() -> float:
	var d: Vector3 = _runway_dir()
	return atan2(d.x, d.z)


func _runway_m() -> float:
	return Vector2(runway_to.x - runway_from.x, runway_to.z - runway_from.z).length()


# ------------------------------------------------------------------------------------------------- motion
func _physics_process(delta: float) -> void:
	_t += delta
	prop = move_toward(prop, 1.0 if engine_on else (0.25 if emergency and speed > 12.0 else 0.0), delta / AircraftNumbers.PROP_START_S)
	_block_s -= delta
	if _block_s <= 0.0:
		_block_s = BLOCK_CHECK_S
		_blocker = _find_blocker() if state in [State.TAXI, State.RUN_UP, State.ROLLOUT, State.HELD, State.APPROACH] else null
	match state:
		State.TAXI:
			_taxi(delta)
		State.RUN_UP:
			_run_up(delta)
		State.CLIMB:
			_climb(delta)
		State.APPROACH:
			_fly_approach(delta)
		State.ROLLOUT:
			_roll_out(delta)
		State.HELD:
			_hold(delta)
	_keep_people_away(delta)
	_show(delta)


func _place(at: Vector3, pitch: float, roll: float) -> void:
	_pitch = pitch
	_roll = roll
	var sit: float = 0.0
	if kind == PlaneBuilder.DUSTER and _height < 1.0:
		sit = PlaneBuilder.DUSTER_SIT * (1.0 - clampf((speed - 6.0) / 12.0, 0.0, 1.0))
	var turn: Basis = Basis(Vector3.UP, _yaw)
	var tilt: Basis = Basis(Vector3.RIGHT, -pitch - sit) * Basis(Vector3.BACK, roll)
	var axle: Vector3 = Vector3(0.0, 0.0, PlaneBuilder.DUSTER_AXLE_Z if sit > 0.0 else 0.0)
	global_transform = Transform3D(turn * tilt, at + turn * (axle - tilt * axle))


func _on_runway(along: float) -> Vector3:
	var d: Vector3 = _runway_dir()
	var u: float = clampf(along / maxf(_runway_m(), 1.0), 0.0, 1.0)
	var y: float = lerpf(runway_from.y, runway_to.y, u)
	return Vector3(runway_from.x, y, runway_from.z) + d * along + Vector3.UP.cross(d) * _side


func _fly_approach(delta: float) -> void:
	if _around_s > 0.0:
		_around_s -= delta
		if _around_s <= 0.0:
			_along = -APPROACH_M
			visible = true
		return
	_along += speed * delta
	var to_touch: float = TOUCH_AFTER_M - _along
	_height = maxf(0.0, to_touch * AircraftNumbers.PLANE_GLIDE)
	if _height < FLARE_FROM_M:
		# Rounds out softly.
		_height = FLARE_FROM_M * pow(_height / FLARE_FROM_M, 1.6)
		speed = move_toward(speed, AircraftNumbers.PLANE_APPROACH_MPS * 0.85, delta * 1.5)
	var wobble: float = 1.0 if emergency else 0.35
	var bank: float = sin(_t * 0.9) * 0.07 * wobble * clampf(_height / 10.0, 0.0, 1.0)
	_side = sin(_t * 0.9 + 1.0) * 1.6 * wobble * clampf(_height / 25.0, 0.0, 1.0)
	_yaw = _runway_yaw() + bank * 0.25
	_place(_on_runway(_along) + Vector3.UP * _height, lerpf(0.09, -0.045, clampf(_height / 8.0, 0.0, 1.0)), bank)
	if to_touch < 300.0 and to_touch > 90.0 and _blocker != null and not emergency:
		# Somebody on the runway: full power, once round, and again.
		went_around.emit()
		_around_s = AROUND_S
		visible = false
		return
	if _along >= TOUCH_AFTER_M:
		_height = 0.0
		state = State.ROLLOUT
		touched_down.emit()


func _roll_out(delta: float) -> void:
	var left: float = _runway_m() - 30.0 - _along
	var brake: float = clampf(speed * speed / (2.0 * maxf(left, 5.0)), 1.6, AircraftNumbers.PLANE_BRAKE)
	if _blocker != null:
		brake = AircraftNumbers.PLANE_BRAKE * 1.6
	speed = maxf(0.0, speed - brake * delta)
	_along += speed * delta
	_yaw = _runway_yaw()
	_place(_on_runway(_along), 0.05 * clampf(speed / 25.0, 0.0, 1.0), sin(_t * 7.0) * 0.004 * speed / 20.0)
	if speed <= 0.05:
		speed = 0.0
		state = State.PARKED
		if emergency:
			landed_safely.emit()
		stopped.emit()


func _taxi(delta: float) -> void:
	if _path_i >= _path.size():
		speed = move_toward(speed, 0.0, AircraftNumbers.PLANE_BRAKE * delta)
		if speed <= 0.0:
			state = State.PARKED
			taxi_done.emit()
		return
	if _blocker != null:
		_start_hold(State.TAXI)
		return
	if prop < 0.8:
		return
	var goal: Vector3 = _path[_path_i]
	var to: Vector3 = goal - global_position
	to.y = 0.0
	var turn: float = wrapf(atan2(to.x, to.z) - _yaw, -PI, PI)
	var want: float = AircraftNumbers.PLANE_TAXI_MPS * clampf(1.15 - absf(turn), 0.35, 1.0)
	speed = move_toward(speed, want, 1.6 * delta)
	_yaw += clampf(turn, -1.0, 1.0) * AircraftNumbers.PLANE_TURN_RATE * delta * 2.0
	var at: Vector3 = global_position + Vector3(sin(_yaw), 0.0, cos(_yaw)) * speed * delta
	at.y = move_toward(global_position.y, goal.y, delta)
	_place(at, 0.0, sin(_t * 5.0) * 0.004)
	if to.length() < maxf(2.0, speed * 0.5):
		_path_i += 1


func _run_up(delta: float) -> void:
	# Lines up first.
	var turn: float = wrapf(_runway_yaw() - _yaw, -PI, PI)
	if absf(turn) > 0.01:
		_yaw += clampf(turn, -1.0, 1.0) * AircraftNumbers.PLANE_TURN_RATE * delta * 2.0
		_place(global_position, 0.0, 0.0)
		if absf(turn) > 0.1:
			return
	if prop < 0.95:
		return
	if _blocker != null and speed < AircraftNumbers.PLANE_LIFT_OFF_MPS * 0.9:
		_start_hold(State.RUN_UP)
		return
	speed += AircraftNumbers.PLANE_RUN_ACCEL * delta
	_along += speed * delta
	_place(_on_runway(_along), 0.02 * speed / 28.0, 0.0)
	if speed >= AircraftNumbers.PLANE_LIFT_OFF_MPS:
		state = State.CLIMB
		airborne.emit()


func _climb(delta: float) -> void:
	speed = move_toward(speed, AircraftNumbers.PLANE_CRUISE_MPS, 1.2 * delta)
	_along += speed * delta
	_height += speed * AircraftNumbers.PLANE_CLIMB * delta
	_place(_on_runway(_along) + Vector3.UP * _height, minf(0.16, _height * 0.02 + 0.03), 0.0)
	if _along > _runway_m() + 1500.0:
		gone.emit()
		set_physics_process(false)


func _start_hold(from: State) -> void:
	_before_hold = from
	_held_s = 0.0
	state = State.HELD
	way_blocked.emit(_blocker)


## Brakes and stands before whoever blocks the way; goes on when it is free again (unless the pilot has given up).
func _hold(delta: float) -> void:
	speed = maxf(0.0, speed - AircraftNumbers.PLANE_BRAKE * 1.3 * delta)
	if speed > 0.0:
		var at: Vector3 = global_position + Vector3(sin(_yaw), 0.0, cos(_yaw)) * speed * delta
		_along += speed * delta
		_place(at, -0.03 * minf(1.0, speed / 6.0), 0.0)
		return
	_held_s += delta
	if _blocker == null and not _gave_up:
		state = _before_hold
	elif _held_s > give_up_after_s and not _gave_up:
		_gave_up = true
		stop_engine()
		state = State.PARKED
		pilot_gave_up.emit()
		stopped.emit()


# ------------------------------------------------------------------------------------------------- the way ahead
## The nearest vehicle or person on the strip it will roll over, or null.
func _find_blocker() -> Node3D:
	var reach: float = 14.0 + speed * speed / (2.0 * AircraftNumbers.PLANE_BRAKE)
	var forward: Vector3 = Vector3(sin(_yaw), 0.0, cos(_yaw))
	var from: Vector3 = global_position
	if state == State.APPROACH:
		from = _on_runway(TOUCH_AFTER_M)
		reach = _runway_m() * 0.7
	elif state == State.RUN_UP or (state == State.HELD and _before_hold == State.RUN_UP):
		reach = AircraftNumbers.PLANE_LOOK_AHEAD_M
	var best: Node3D = null
	var best_d: float = reach
	for node: Node3D in _things_on_the_way():
		var to: Vector3 = node.global_position - from
		var ahead: float = to.dot(forward)
		var side: float = absf(to.dot(Vector3.UP.cross(forward)))
		if ahead > 1.5 and ahead < best_d and side < CLEAR_WIDTH_M and absf(to.y) < 4.0:
			best = node
			best_d = ahead
	return best


func _things_on_the_way() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var shape: BoxShape3D = BoxShape3D.new()
	var forward: Vector3 = Vector3(sin(_yaw), 0.0, cos(_yaw))
	var reach: float = maxf(AircraftNumbers.PLANE_LOOK_AHEAD_M, 14.0 + speed * speed / (2.0 * AircraftNumbers.PLANE_BRAKE))
	var from: Vector3 = global_position
	if state == State.APPROACH:
		from = _on_runway(TOUCH_AFTER_M)
		reach = _runway_m() * 0.7
	shape.size = Vector3(CLEAR_WIDTH_M * 2.0, 3.0, reach)
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(Vector3.UP, _yaw), Vector3(from.x, from.y + 1.9, from.z) + forward * (reach * 0.5 + 1.0))
	q.collision_mask = Constants.PHYSICS_LAYER_VEHICLES | Constants.PHYSICS_LAYER_CHARACTERS
	q.exclude = [body.get_rid()]
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 24):
		var n: Node3D = hit["collider"] as Node3D
		if n != null and n != body and not out.has(n):
			out.append(n)
	return out


## Nobody comes near the turning propeller from the front.
func _keep_people_away(delta: float) -> void:
	if prop < 0.12 or _height > 3.0:
		return
	var hub: Vector3 = global_transform * Vector3(0.0, 0.0, PlaneBuilder.NOSE_Z)
	var forward: Vector3 = global_basis.z
	for group: StringName in PEOPLE_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			var person: Node3D = node as Node3D
			if person == null or person == pilot:
				continue
			var to: Vector3 = person.global_position - hub
			var ahead: float = to.dot(forward)
			var side: Vector3 = to - forward * ahead
			side.y = 0.0
			if ahead < -0.4 or ahead > AircraftNumbers.PROP_AHEAD_M + speed * 0.4 or side.length() > AircraftNumbers.PROP_RADIUS_M or absf(to.y) > 2.5:
				continue
			var away: Vector3 = side.normalized() if side.length() > 0.05 else global_basis.x
			var push: Vector3 = (away * 5.0 + forward * (2.0 + speed)) * delta
			var walker: CharacterBody3D = person as CharacterBody3D
			if walker != null:
				walker.move_and_collide(push)
			else:
				person.global_position += push
			var id: int = person.get_instance_id()
			if _t - float(_warned.get(id, -10.0)) > 3.0:
				_warned[id] = _t
				propeller_warning.emit(person)


func _on_door(actor: Node) -> void:
	if is_moving():
		return
	stop_engine()
	door.enabled = false
	pilot_reached.emit(actor)


## Takes the pilot out beside the door (the mission puts its suspect there instead of the model). World position.
func take_pilot_out() -> Vector3:
	if is_instance_valid(pilot):
		pilot.queue_free()
		pilot = null
	return get_door_point()


func get_door_point() -> Vector3:
	return global_transform * Vector3(1.9, 0.1, -0.3)


func _show(delta: float) -> void:
	door.enabled = not is_moving() and not is_in_air() and pilot != null
	var fast: bool = prop > 0.4
	_blur.visible = fast
	_prop_node.rotation.z += prop * 46.0 * delta
	audio.set_loop(&"engine", (clampf(prop * 1.3, 0.0, 1.0) if engine_on or prop > 0.3 else prop) * (0.35 if emergency else 1.0), 0.55 + 0.35 * prop + 0.25 * clampf(speed / 40.0, 0.0, 1.0))
	_smoke.emitting = emergency and (speed > 1.0 or _t < 40.0)
	_dust.emitting = prop > 0.6 and engine_on and _height < 1.0 and speed < 30.0
	_beam.visible = lights_on and SpecialWeather.night_factor() > 0.25 and prop > 0.1

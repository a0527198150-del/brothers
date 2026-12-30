class_name KidBrain
extends CharacterBody3D
## A gang kid (a boy of 12-14, green bandana or cap, never armed; partA / partB / CLAUDE.md §7.7.7):
## hangs around his spot, runs when police come near, and stops when an officer is within 3 m
## (out of breath). He is never tackled and never cuffed (ArrestableComponent.is_child), and nobody
## shoots with him in the line (group "kids", KidSafety). E = talk: he listens, the partner says on the
## radio that he is taking him back, then he walks home (or to the club) and leaves the street.
## Trust in his district goes up (CrimeSystem trust event "youth_club_activity").
## Only outside 07:00-19:30 like every boy (TimeWeather); after that he goes home.

signal ran_from_police(kid: KidBrain)
signal stopped_near_officer(kid: KidBrain)
signal talked(kid: KidBrain)
signal returned_home(kid: KidBrain)

enum Mode { HANG_AROUND, RUN, STOPPED, TALKING, GOING_HOME, HOME }

const GROUP: StringName = KidSafety.KIDS_GROUP
const GANG_KIDS_GROUP: StringName = &"gang_kids"
const PLAYER_GROUP: StringName = &"player"
const OFFICERS_GROUP: StringName = &"police_officers"
const POLICE_VEHICLES_GROUP: StringName = &"police_vehicle"
const TRUST_EVENT: StringName = &"youth_club_activity"

const GRAVITY: float = 9.8
const TURN_RATE: float = 8.0
const CAPSULE_RADIUS: float = 0.24
## partE §3: "come within 3 m and he stops".
const STOP_NEAR_OFFICER_M: float = 3.0
const NOTICE_OFFICER_M: float = 14.0
const NOTICE_CAR_M: float = 25.0
## Slower than the player's sprint (6.2 m/s) and than a walking-pace jog, so he can be caught up with.
const RUN_SPEED: float = 4.4
const WALK_SPEED: float = 1.3
const RUN_LEG_M: float = 10.0
const RUN_GIVE_UP_M: float = 40.0
const STOPPED_FORGET_M: float = 9.0
const TALK_S: float = 3.0
const HOME_ARRIVE_M: float = 1.5
const HOME_GIVE_UP_S: float = 40.0
const WANDER_M: float = 3.0
const WANDER_PAUSE_S: float = 4.0
const KIDS_FROM_HOUR: float = 7.0
const KIDS_UNTIL_HOUR: float = 19.5

## Look seed (cap or bandana colour comes from the look).
@export var look_seed: int = 7
## District index for the trust gain (-1 = none).
@export var home_district: int = -1
## Where he goes after the talk (parents' building or the youth club). ZERO = away from the police.
@export var home_position: Vector3 = Vector3.ZERO
## Game hour for the kids rule; < 0 = TimeWeather.hour.
@export var hour_override: float = -1.0

var mode: Mode = Mode.HANG_AROUND
var model: HumanModel
var arrestable: ArrestableComponent
var talk_point: Interactable
var lod: AILod
var steering: AISteering = AISteering.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Tests: when true, _physics_process does nothing and the test calls step().
var manual_step: bool = false

var _desired_velocity: Vector3 = Vector3.ZERO
var _facing_yaw: float = 0.0
var _post: Vector3 = Vector3.ZERO
var _runs_home: bool = false
var _talked: bool = false
var _timer_s: float = 0.0
var _run_target: Vector3 = Vector3.ZERO
var _player_cache: Node3D = null


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(GANG_KIDS_GROUP)
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	_facing_yaw = rotation.y
	rotation = Vector3.ZERO
	_post = global_position
	rng.seed = look_seed
	lod = AILod.new(rng.randf() * Constants.AI_NEAR_TICK_S)
	var look: HumanLook = HumanLook.random_boy(rng)
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = CAPSULE_RADIUS
	shape.height = look.height_m
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, look.height_m * 0.5, 0.0)
	add_child(collision)
	KerbWalk.allow(self, CAPSULE_RADIUS)
	model = HumanModel.new()
	model.name = "Model"
	model.look = look
	add_child(model)
	model.rotation.y = _facing_yaw
	arrestable = ArrestableComponent.new()
	arrestable.name = "Arrestable"
	arrestable.is_child = true
	arrestable.body = self
	add_child(arrestable)
	arrestable.stepped_back.connect(_on_shouted_at)
	talk_point = Interactable.new()
	talk_point.name = "Talk"
	talk_point.kind = Interactable.KIND_TALK
	talk_point.prompt_key = "AI_PROMPT_TALK_KID"
	talk_point.range_m = STOP_NEAR_OFFICER_M
	talk_point.target = self
	talk_point.position = Vector3(0.0, 1.0, 0.0)
	add_child(talk_point)
	talk_point.interaction_completed.connect(_on_talk_used)


func _physics_process(delta: float) -> void:
	if not manual_step:
		step(delta)


## Switches simulated stepping on or off (tests).
func set_manual_step(on: bool) -> void:
	manual_step = on


## One frame: LOD think, movement.
func step(delta: float) -> void:
	if mode == Mode.HOME:
		return
	if lod.update(delta, AILod.with_scene(global_position.distance_to(_focus_position()), global_position)):
		think(lod.take_think_delta())
	_move(delta)


## True while kids may be outside (07:00-19:30, CLAUDE.md §7.2).
func kids_allowed() -> bool:
	var hour: float = hour_override if hour_override >= 0.0 else TimeWeather.hour
	return hour >= KIDS_FROM_HOUR and hour < KIDS_UNTIL_HOUR


## Same rule as Partner / Suspect: kids are never in the line of fire.
func is_kid_in_line(from: Vector3, to: Vector3) -> bool:
	return KidSafety.is_kid_in_line(from, to)


## One think (tests call it with simulated time).
func think(delta: float) -> void:
	_timer_s += delta
	var officer: Node3D = _nearest_officer()
	var officer_distance: float = _flat_distance(officer.global_position, global_position) if officer != null else INF
	if (mode == Mode.HANG_AROUND or mode == Mode.RUN or mode == Mode.STOPPED) and CombatState.is_combat_near(global_position):
		# Shots near by: he runs home at once and is not seen here again (partE §1.7).
		_go_home()
		_runs_home = true
	match mode:
		Mode.HANG_AROUND:
			talk_point.enabled = false
			if not kids_allowed():
				_go_home()
				return
			if officer_distance <= NOTICE_OFFICER_M or _police_car_near():
				_start_run(officer)
				return
			_wander(delta)
		Mode.RUN:
			talk_point.enabled = false
			if officer_distance <= STOP_NEAR_OFFICER_M:
				mode = Mode.STOPPED
				_timer_s = 0.0
				_stop()
				stopped_near_officer.emit(self)
				return
			if officer_distance > RUN_GIVE_UP_M:
				_go_home()
				return
			if _flat_distance(_run_target, global_position) < 2.0 or steering.is_arrived(global_position, 2.0):
				_start_run(officer)
				return
			_desired_velocity = steering.desired_velocity(self, RUN_SPEED, delta, [get_rid()])
			_face(_desired_velocity)
		Mode.STOPPED:
			_stop()
			talk_point.enabled = true
			model.set_pose(HumanModel.Pose.LOCOMOTION)
			if officer != null:
				_face(officer.global_position - global_position)
			if officer_distance > STOPPED_FORGET_M:
				mode = Mode.RUN
				_start_run(officer)
		Mode.TALKING:
			_stop()
			talk_point.enabled = false
			if officer != null:
				_face(officer.global_position - global_position)
			if _timer_s >= TALK_S:
				_go_home()
		Mode.GOING_HOME:
			talk_point.enabled = false
			# He ran, gave up and walks home: an officer who catches up can still have the talk.
			if not _talked and officer_distance <= STOP_NEAR_OFFICER_M and kids_allowed():
				mode = Mode.STOPPED
				_timer_s = 0.0
				_stop()
				stopped_near_officer.emit(self)
				return
			if _flat_distance(home_position, global_position) <= HOME_ARRIVE_M or _timer_s > HOME_GIVE_UP_S:
				_arrive_home()
				return
			_desired_velocity = steering.desired_velocity(self, RUN_SPEED if _runs_home else WALK_SPEED, delta, [get_rid()])
			_face(_desired_velocity)


## Talk (E): he stops running, listens, and goes back to his parents or the club. Trust goes up.
func talk(actor: Node = null) -> bool:
	if mode == Mode.TALKING or mode == Mode.GOING_HOME or mode == Mode.HOME:
		return false
	mode = Mode.TALKING
	_talked = true
	_timer_s = 0.0
	_stop()
	talk_point.enabled = false
	if home_district >= 0 and is_instance_valid(CrimeSystem):
		CrimeSystem.apply_trust_event(home_district, TRUST_EVENT)
	var speaker: StringName = &"rafi"
	var officer: Node3D = actor as Node3D
	if officer is Partner:
		speaker = (officer as Partner).partner_id
	if is_instance_valid(RadioSystem):
		RadioSystem.say(speaker, "AI_KID_TAKEN_TO_CLUB", RadioSystem.PRIORITY_NORMAL,
				{"player": RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT), "unit": RadioSystem.get_call_sign(speaker)})
	talked.emit(self)
	return true


func _on_talk_used(actor: Node) -> void:
	talk(actor)


func _on_shouted_at(_origin: Vector3) -> void:
	# A shout makes a kid stop where he is (he is never chased down).
	if mode == Mode.RUN or mode == Mode.HANG_AROUND:
		mode = Mode.STOPPED
		_timer_s = 0.0
		_stop()
		stopped_near_officer.emit(self)


func _start_run(officer: Node3D) -> void:
	var was_running: bool = mode == Mode.RUN
	mode = Mode.RUN
	var away: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
	if officer != null:
		away = global_position - officer.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	var best: Vector3 = global_position + away * RUN_LEG_M
	var best_open: float = -1.0
	if is_inside_tree():
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		for angle: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
			var dir: Vector3 = away.rotated(Vector3.UP, angle)
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8,
					global_position + Vector3.UP * 0.8 + dir * RUN_LEG_M, Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES, [get_rid()])
			var hit: Dictionary = space.intersect_ray(query)
			var open: float = RUN_LEG_M if hit.is_empty() else global_position.distance_to(hit["position"] as Vector3)
			open -= absf(angle) * 2.0
			if open > best_open:
				best_open = open
				best = global_position + dir * maxf(2.5, open - 0.8 + absf(angle) * 2.0)
	_run_target = best
	steering.set_goal(self, best)
	if not was_running:
		ran_from_police.emit(self)


func _go_home() -> void:
	mode = Mode.GOING_HOME
	_timer_s = 0.0
	if home_position == Vector3.ZERO:
		var officer: Node3D = _nearest_officer()
		var away: Vector3 = (global_position - officer.global_position) if officer != null else Vector3.FORWARD
		away.y = 0.0
		home_position = global_position + (away.normalized() if away.length() > 0.01 else Vector3.FORWARD) * 20.0
	steering.set_goal(self, home_position)


func _arrive_home() -> void:
	mode = Mode.HOME
	_stop()
	visible = false
	collision_layer = 0
	collision_mask = 0
	talk_point.enabled = false
	returned_home.emit(self)


func _wander(_delta: float) -> void:
	if _timer_s < WANDER_PAUSE_S and steering.waypoints.is_empty():
		_stop()
		return
	if steering.waypoints.is_empty() or steering.is_arrived(global_position, 0.8):
		steering.clear()
		_timer_s = 0.0
		var spot: Vector3 = _post + Vector3(rng.randf_range(-WANDER_M, WANDER_M), 0.0, rng.randf_range(-WANDER_M, WANDER_M))
		steering.set_goal(self, spot)
		_stop()
		return
	_desired_velocity = steering.desired_velocity(self, WALK_SPEED, _delta, [get_rid()])
	_face(_desired_velocity)


func _nearest_officer() -> Node3D:
	if not is_inside_tree():
		return null
	var best: Node3D = null
	var best_distance: float = INF
	var candidates: Array[Node] = get_tree().get_nodes_in_group(OFFICERS_GROUP)
	var player: Node3D = _get_player()
	if player != null:
		candidates.append(player)
	for node: Node in candidates:
		var officer: Node3D = node as Node3D
		if officer == null or not officer.visible:
			continue
		var distance: float = officer.global_position.distance_to(global_position)
		if distance < best_distance:
			best_distance = distance
			best = officer
	return best


func _police_car_near() -> bool:
	for node: Node in get_tree().get_nodes_in_group(POLICE_VEHICLES_GROUP):
		var car: Node3D = node as Node3D
		if car != null and car.global_position.distance_to(global_position) <= NOTICE_CAR_M:
			return true
	return false


func _get_player() -> Node3D:
	if _player_cache != null and is_instance_valid(_player_cache) and _player_cache.is_inside_tree():
		return _player_cache
	_player_cache = get_tree().get_first_node_in_group(PLAYER_GROUP) as Node3D if is_inside_tree() else null
	return _player_cache


func _focus_position() -> Vector3:
	var player: Node3D = _get_player()
	if player != null:
		return player.global_position
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return camera.global_position if camera != null else global_position


func _stop() -> void:
	_desired_velocity = Vector3.ZERO


func _face(direction: Vector3) -> void:
	if direction.length() > 0.01:
		_facing_yaw = atan2(-direction.x, -direction.z)


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _move(delta: float) -> void:
	match lod.level:
		AILod.Level.NEAR:
			model.anim_interval_s = 0.0
			model.visible = true
		AILod.Level.MID:
			model.anim_interval_s = 0.1
			model.visible = true
		AILod.Level.FAR:
			model.visible = false
			global_position += Vector3(_desired_velocity.x, 0.0, _desired_velocity.z) * delta
			return
	var moving: bool = _desired_velocity.length_squared() > 0.0001
	if moving or not is_on_floor():
		velocity.x = _desired_velocity.x
		velocity.z = _desired_velocity.z
		velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
		move_and_slide()
		StepClimb.climb(self, _desired_velocity)
	else:
		velocity = Vector3.ZERO
	model.move_speed = Vector2(velocity.x, velocity.z).length() if moving else 0.0
	model.rotation.y = lerp_angle(model.rotation.y, _facing_yaw, 1.0 - exp(-TURN_RATE * delta))

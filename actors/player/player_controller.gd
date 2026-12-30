class_name PlayerController
extends CharacterBody3D
## The player on foot (stage 1): third-person over-the-shoulder camera (V swaps shoulder), walk / sprint
## (Shift) / jump and small climbs (Space) / crouch (Ctrl) / basic cover (C), and the police actions:
## G shout, F tackle (tap, up to 2.5 m) or cuff (hold 1.5 s on a kneeling or downed suspect),
## E use (tap or hold: search 2 s, first aid 4 s, camera 10 s, repair 20 s).
## Builds its child nodes in code. Finds people and things through the groups ArrestableComponent.GROUP and
## Interactable.GROUP and reports everything with signals. No vehicle code: entering a car is a signal.
## Origin at the feet. Kids are never targeted by F (their ArrestableComponent refuses it).

## G was pressed: every ArrestableComponent within [param radius_m] already got receive_shout().
signal shouted(origin: Vector3, radius_m: float, line_key: String, kneel_command: bool)
## F tackle finished (success = the suspect is down).
signal tackle_attempted(target: Node3D, success: bool)
signal cuff_started(target: Node3D)
signal cuff_progressed(target: Node3D, ratio: float)
signal cuff_cancelled(target: Node3D)
## The cuffs closed (the suspect's ArrestableComponent also emitted arrested).
signal suspect_cuffed(target: Node3D)
## A silent takedown from behind started / the guard is down (then suspect_cuffed comes too).
signal silent_takedown_started(target: Node3D)
signal silent_takedown_done(target: Node3D)
signal interaction_started(interactable: Interactable)
signal interaction_progressed(interactable: Interactable, ratio: float)
signal interaction_completed(interactable: Interactable)
signal interaction_cancelled(interactable: Interactable)
## E on an Interactable of kind enter_vehicle: the vehicle system takes over.
signal vehicle_enter_requested(vehicle: Node)
## The on-screen prompt changed; [param action] is an Input Map action, &"" = hide the prompt.
signal prompt_changed(action: StringName, text_key: String)
## Hold progress of cuffing / using (0..1); a negative value hides the ring.
signal hold_progressed(ratio: float)
## A foot landed (hook for the audio agent).
signal footstep(position: Vector3, running: bool)
signal cover_changed(in_cover: bool)
signal crouch_changed(crouching: bool)
signal shoulder_changed(right_shoulder: bool)
## Health reached 0 (wounded, crawls, waits for a partner); revived after revive().
signal wounded
signal revived

enum Mode { NORMAL, LUNGE, TACKLE_RECOVER, FALLEN, CUFFING, INTERACTING, CLIMBING, WOUNDED }

const SHOUT_LINE_KEY: String = "PLAYER_SHOUT_POLICE"
const KNEEL_LINE_KEY: String = "PLAYER_SHOUT_KNEEL"
const PROMPT_CUFF_KEY: String = "PLAYER_ACTION_CUFF"
const PROMPT_SILENT_KEY: String = "PLAYER_ACTION_SILENT_TAKEDOWN"
const PROMPT_TACKLE_KEY: String = "PLAYER_ACTION_TACKLE"
const PROMPT_SHOUT_KEY: String = "PLAYER_ACTION_SHOUT"
const PROMPT_KNEEL_KEY: String = "PLAYER_ACTION_KNEEL"
const PROMPT_USE_KEY: String = "PLAYER_ACTION_USE"
const ACTION_SHOUT: StringName = &"shout"
const ACTION_TAKEDOWN: StringName = &"takedown_cuff"
const ACTION_INTERACT: StringName = &"interact"
const NO_ACTION: StringName = &""
const HIDE_RING: float = -1.0
## Things more than this above or below the officer (another floor, a roof) are out of reach.
const INTERACT_HEIGHT_M: float = 2.4
const SPRINT_FORWARD_DOT: float = 0.2

## Numbers; the shared defaults when empty.
@export var tuning: PlayerTuning
@export var arrest_tuning: ArrestTuning
## Look of the officer; a patrol officer (dark blue, cap, silver badge) when empty.
@export var look: HumanLook
## Read the keyboard / mouse / pad (off for tests and cut-scenes).
@export var input_enabled: bool = true
## Capture the mouse for looking around.
@export var capture_mouse: bool = true
## Make the over-the-shoulder camera the current camera.
@export var make_camera_current: bool = true

var mode: Mode = Mode.NORMAL
var crouching: bool = false
var in_cover: bool = false
var right_shoulder: bool = true
var sprinting: bool = false
## Random source for tackle rolls (tests may seed it).
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var model: HumanModel
var health: HealthComponent
var radio_identity: RadioIdentity
var camera: Camera3D
var collision: CollisionShape3D

var _rig: Node3D
var _pitch_node: Node3D
var _arm: SpringArm3D
var _capsule: CapsuleShape3D
var _yaw: float = 0.0
var _pitch: float = -0.12
var _shoulder_x: float = 0.0
var _mode_left_s: float = 0.0
var _target: ArrestableComponent = null
var _silent_target: ArrestableComponent = null
var _interactable: Interactable = null
var _tackle_from: Vector3 = Vector3.ZERO
var _tackle_to: Vector3 = Vector3.ZERO
var _tackle_distance: float = 0.0
var _climb_from: Vector3 = Vector3.ZERO
var _climb_top: Vector3 = Vector3.ZERO
var _climb_to: Vector3 = Vector3.ZERO
var _climb_total_s: float = 0.0
var _climb_first_leg: float = 0.55
var _cover_normal: Vector3 = Vector3.ZERO
var _cover_point: Vector3 = Vector3.ZERO
var _cover_low: bool = false
var _shout_cooldown_s: float = 0.0
var _shout_pose_s: float = 0.0
var _scan_s: float = 0.0
var _prompt_action: StringName = NO_ACTION
var _prompt_key: String = ""
var _facing_yaw: float = 0.0


func _ready() -> void:
	if tuning == null:
		tuning = PlayerTuning.get_default()
	if arrest_tuning == null:
		arrest_tuning = ArrestTuning.get_default()
	if look == null:
		look = HumanLook.police_officer()
	rng.randomize()
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	_build_body()
	_build_camera()
	_shoulder_x = tuning.shoulder_offset
	_facing_yaw = rotation.y
	_yaw = rotation.y
	rotation = Vector3.ZERO
	model.rotation.y = _facing_yaw
	if capture_mouse and input_enabled and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_body() -> void:
	_capsule = CapsuleShape3D.new()
	_capsule.radius = tuning.capsule_radius
	_capsule.height = tuning.stand_height
	collision = CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = _capsule
	collision.position = Vector3(0.0, tuning.stand_height * 0.5, 0.0)
	add_child(collision)
	model = HumanModel.new()
	model.name = "Model"
	model.look = look
	add_child(model)
	model.footstep.connect(_on_model_footstep)
	health = HealthComponent.new()
	health.name = "Health"
	add_child(health)
	health.wounded.connect(_on_wounded)
	health.revived.connect(_on_revived)
	radio_identity = RadioIdentity.new()
	radio_identity.name = "RadioIdentity"
	radio_identity.unit_id = &"player"
	radio_identity.callsign_key = "PLAYER_CALLSIGN"
	radio_identity.name_key = "PLAYER_NAME"
	radio_identity.role = &"officer"
	add_child(radio_identity)


func _build_camera() -> void:
	_rig = Node3D.new()
	_rig.name = "CameraRig"
	_rig.top_level = true
	add_child(_rig)
	_pitch_node = Node3D.new()
	_pitch_node.name = "Pitch"
	_rig.add_child(_pitch_node)
	_arm = SpringArm3D.new()
	_arm.name = "SpringArm"
	_arm.spring_length = tuning.camera_distance
	_arm.collision_mask = Constants.PHYSICS_LAYER_WORLD
	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = 0.15
	_arm.shape = probe
	_arm.add_excluded_object(get_rid())
	_pitch_node.add_child(_arm)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = tuning.fov_deg
	camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	_arm.add_child(camera)
	camera.current = make_camera_current
	_rig.global_position = global_position + Vector3.UP * tuning.camera_height


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_yaw -= motion.relative.x * tuning.mouse_sensitivity
		_pitch = clampf(_pitch - motion.relative.y * tuning.mouse_sensitivity, deg_to_rad(tuning.pitch_min_deg),
				deg_to_rad(tuning.pitch_max_deg))
	elif event is InputEventMouseButton and capture_mouse and (event as InputEventMouseButton).pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif _is_action_event(event, &"pause") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	_shout_cooldown_s = maxf(0.0, _shout_cooldown_s - delta)
	_shout_pose_s = maxf(0.0, _shout_pose_s - delta)
	if input_enabled:
		_read_input(delta)
	if not can_process():
		# The key put him into a car: this body is switched off now.
		return
	_update_mode(delta)
	_scan_s -= delta
	if _scan_s <= 0.0:
		_scan_s = tuning.target_scan_interval_s
		_scan_targets()
	_update_camera(delta)


# --- public actions (also used by tests, missions and cut-scenes) -----------------------------

## G: shouts at every arrestable person within the shout radius. Returns how many heard it.
func try_shout() -> int:
	if mode == Mode.WOUNDED or _shout_cooldown_s > 0.0:
		return 0
	_shout_cooldown_s = arrest_tuning.shout_cooldown_s
	var origin: Vector3 = global_position
	var heard: Array[ArrestableComponent] = get_arrestables_in_radius(arrest_tuning.shout_radius_m)
	var kneel: bool = false
	for comp: ArrestableComponent in heard:
		if not comp.is_child and comp.state == ArrestableComponent.State.SURRENDERED:
			kneel = true
	for comp: ArrestableComponent in heard:
		comp.receive_shout(origin, kneel)
	_shout_pose_s = tuning.shout_pose_s
	shouted.emit(origin, arrest_tuning.shout_radius_m, KNEEL_LINE_KEY if kneel else SHOUT_LINE_KEY, kneel)
	return heard.size()


## F pressed: starts cuffing a kneeling / downed suspect in reach, else tackles a suspect in front.
## Returns true if something started.
func press_takedown() -> bool:
	if mode != Mode.NORMAL and mode != Mode.TACKLE_RECOVER:
		return false
	var cuff_target: ArrestableComponent = find_cuff_target()
	if cuff_target != null and cuff_target.begin_cuff():
		_leave_cover()
		_target = cuff_target
		_set_mode(Mode.CUFFING)
		_face_point(cuff_target.get_body_position(), true)
		cuff_started.emit(_target.body)
		hold_progressed.emit(0.0)
		return true
	if mode != Mode.NORMAL:
		return false
	var silent_target: ArrestableComponent = find_silent_target()
	if silent_target != null and silent_target.begin_cuff(true):
		_leave_cover()
		_target = silent_target
		_silent_target = silent_target
		_set_mode(Mode.CUFFING)
		_face_point(silent_target.get_body_position(), true)
		silent_takedown_started.emit(_target.body)
		hold_progressed.emit(0.0)
		return true
	var tackle_target: ArrestableComponent = find_tackle_target()
	if tackle_target == null:
		return false
	_leave_cover()
	_target = tackle_target
	_tackle_from = global_position
	var to_target: Vector3 = tackle_target.get_body_position() - global_position
	to_target.y = 0.0
	_tackle_distance = to_target.length()
	_tackle_to = global_position + to_target.normalized() * maxf(0.0, _tackle_distance - 0.6)
	_face_point(tackle_target.get_body_position(), true)
	_set_mode(Mode.LUNGE, arrest_tuning.tackle_lunge_s)
	return true


## F held for [param delta] seconds while cuffing. Returns true when the cuffs close.
func hold_takedown(delta: float) -> bool:
	if mode != Mode.CUFFING or _target == null:
		return false
	var reach: float = arrest_tuning.cuff_range_m * 1.35
	if _target.get_body_position().distance_to(global_position) > reach or not _target.is_being_cuffed():
		release_takedown()
		return false
	var done: bool = _target.advance_cuff(delta)
	var target_body: Node3D = _target.body
	cuff_progressed.emit(target_body, _target.get_cuff_ratio())
	hold_progressed.emit(_target.get_cuff_ratio())
	if done:
		_target = null
		_set_mode(Mode.NORMAL)
		hold_progressed.emit(HIDE_RING)
		if _silent_target != null:
			_silent_target = null
			silent_takedown_done.emit(target_body)
		suspect_cuffed.emit(target_body)
		_scan_s = 0.0
	return done


## F released (or the player moved): cuffing starts over next time.
func release_takedown() -> void:
	if mode != Mode.CUFFING:
		return
	var target_body: Node3D = null
	if _target != null:
		target_body = _target.body
		_target.cancel_cuff()
	_target = null
	_silent_target = null
	_set_mode(Mode.NORMAL)
	hold_progressed.emit(HIDE_RING)
	cuff_cancelled.emit(target_body)


## E pressed: uses the Interactable in reach (tap finishes at once). Returns true if something started.
func press_interact() -> bool:
	if mode != Mode.NORMAL:
		return false
	var item: Interactable = find_interactable()
	if item == null:
		return false
	_leave_cover()
	_face_point(item.global_position, true)
	interaction_started.emit(item)
	if item.begin(self):
		_complete_interaction(item)
		return true
	_interactable = item
	_set_mode(Mode.INTERACTING)
	hold_progressed.emit(0.0)
	return true


## E held for [param delta] seconds. Returns true when the hold completes.
func hold_interact(delta: float) -> bool:
	if mode != Mode.INTERACTING or _interactable == null:
		return false
	if _interactable.global_position.distance_to(global_position) > _interactable.range_m * 1.5:
		release_interact()
		return false
	var item: Interactable = _interactable
	var done: bool = item.advance(delta)
	interaction_progressed.emit(item, item.get_progress())
	hold_progressed.emit(item.get_progress())
	if done:
		_interactable = null
		_set_mode(Mode.NORMAL)
		hold_progressed.emit(HIDE_RING)
		_complete_interaction(item)
	return done


## E released early.
func release_interact() -> void:
	if mode != Mode.INTERACTING:
		return
	var item: Interactable = _interactable
	if item != null:
		item.cancel()
	_interactable = null
	_set_mode(Mode.NORMAL)
	hold_progressed.emit(HIDE_RING)
	interaction_cancelled.emit(item)


## Partner (or mission) helps the wounded player up.
func revive(new_health: float = -1.0) -> void:
	health.revive(tuning.revive_health if new_health < 0.0 else new_health)


## Toggles crouching (Ctrl).
func toggle_crouch() -> void:
	set_crouching(not crouching)


func set_crouching(value: bool) -> void:
	if value == crouching:
		return
	crouching = value
	var height: float = tuning.crouch_height if crouching else tuning.stand_height
	_capsule.height = height
	collision.position = Vector3(0.0, height * 0.5, 0.0)
	model.crouching = crouching
	crouch_changed.emit(crouching)


## V: over-the-shoulder camera swaps sides.
func swap_shoulder() -> void:
	right_shoulder = not right_shoulder
	shoulder_changed.emit(right_shoulder)


## C: snaps to a wall / box in front, or leaves cover. Returns true if now in cover.
func toggle_cover() -> bool:
	if in_cover:
		_leave_cover()
		return false
	if mode != Mode.NORMAL or not is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var directions: Array[Vector3] = [get_facing(), _camera_forward_flat()]
	for direction: Vector3 in directions:
		var from: Vector3 = global_position + Vector3.UP * 0.8
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from,
				from + direction * tuning.cover_probe_distance, Constants.PHYSICS_LAYER_WORLD)
		query.exclude = [get_rid()]
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if absf(normal.y) > 0.4:
			continue
		normal.y = 0.0
		_cover_normal = normal.normalized()
		var hit_point: Vector3 = hit["position"]
		_cover_point = Vector3(hit_point.x, global_position.y, hit_point.z) \
				+ _cover_normal * (tuning.capsule_radius + 0.05)
		var high_from: Vector3 = global_position + Vector3.UP * tuning.cover_low_height
		var high_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(high_from,
				high_from + direction * tuning.cover_probe_distance, Constants.PHYSICS_LAYER_WORLD)
		high_query.exclude = [get_rid()]
		_cover_low = space.intersect_ray(high_query).is_empty()
		in_cover = true
		set_crouching(_cover_low)
		_facing_yaw = atan2(_cover_normal.x, _cover_normal.z)
		cover_changed.emit(true)
		return true
	return false


# --- queries -------------------------------------------------------------------------------------

## Horizontal facing direction of the officer's body.
func get_facing() -> Vector3:
	return Vector3(-sin(_facing_yaw), 0.0, -cos(_facing_yaw))


## Every ArrestableComponent whose body is within [param radius] (kids included).
func get_arrestables_in_radius(radius: float) -> Array[ArrestableComponent]:
	var found: Array[ArrestableComponent] = []
	if not is_inside_tree():
		return found
	for node: Node in get_tree().get_nodes_in_group(ArrestableComponent.GROUP):
		var comp: ArrestableComponent = node as ArrestableComponent
		if comp == null or comp.body == null:
			continue
		if comp.get_body_position().distance_to(global_position) <= radius:
			found.append(comp)
	return found


## The best suspect to tackle now (in front, within tackle range; never a kid), or null.
func find_tackle_target() -> ArrestableComponent:
	var best: ArrestableComponent = null
	var best_distance: float = INF
	var facing: Vector3 = get_facing()
	for comp: ArrestableComponent in get_arrestables_in_radius(arrest_tuning.tackle_range_m):
		if not comp.can_be_tackled():
			continue
		var to_target: Vector3 = comp.get_body_position() - global_position
		to_target.y = 0.0
		var distance: float = to_target.length()
		if distance > 0.05 and rad_to_deg(facing.angle_to(to_target / distance)) > arrest_tuning.tackle_cone_deg * 0.5:
			continue
		if distance < best_distance:
			best_distance = distance
			best = comp
	return best


## The nearest kneeling / downed suspect within cuff range, or null (never a kid).
func find_cuff_target() -> ArrestableComponent:
	var best: ArrestableComponent = null
	var best_distance: float = INF
	for comp: ArrestableComponent in get_arrestables_in_radius(arrest_tuning.cuff_range_m):
		if not comp.can_be_cuffed():
			continue
		var distance: float = comp.get_body_position().distance_to(global_position)
		if distance < best_distance:
			best_distance = distance
			best = comp
	return best


## The guard that can be taken down silently now (behind him, in cuff range, he has not noticed), or null.
func find_silent_target() -> ArrestableComponent:
	for comp: ArrestableComponent in get_arrestables_in_radius(arrest_tuning.cuff_range_m):
		if comp.can_be_taken_silently(global_position):
			return comp
	return null


## The nearest enabled Interactable in reach and roughly in front, or null.
func find_interactable() -> Interactable:
	if not is_inside_tree():
		return null
	var best: Interactable = null
	var best_score: float = INF
	var facing: Vector3 = get_facing()
	for node: Node in get_tree().get_nodes_in_group(Interactable.GROUP):
		var item: Interactable = node as Interactable
		if item == null or not item.enabled or not item.is_inside_tree():
			continue
		var to_item: Vector3 = item.global_position - global_position
		if absf(to_item.y) > INTERACT_HEIGHT_M:
			continue
		to_item.y = 0.0
		var distance: float = to_item.length()
		if distance > item.range_m or not item.is_height_reachable(global_position.y):
			continue
		var dot: float = facing.dot(to_item / distance) if distance > 0.05 else 1.0
		if dot < tuning.interact_cone_dot and distance > tuning.capsule_radius * 3.0:
			continue
		var score: float = distance - dot
		if score < best_score:
			best_score = score
			best = item
	return best


## The prompt now shown: [action, text key] (action &"" = none).
func get_prompt() -> Array:
	return [_prompt_action, _prompt_key]


# --- per frame -----------------------------------------------------------------------------------

func _read_input(_delta: float) -> void:
	if _just_pressed(&"shoulder_swap"):
		swap_shoulder()
	if mode == Mode.WOUNDED:
		return
	if _just_pressed(&"crouch") and mode == Mode.NORMAL:
		toggle_crouch()
	if _just_pressed(&"cover"):
		toggle_cover()
	if _just_pressed(ACTION_SHOUT):
		try_shout()
	if _just_pressed(ACTION_TAKEDOWN):
		press_takedown()
	elif mode == Mode.CUFFING and not _pressed(ACTION_TAKEDOWN):
		release_takedown()
	if _just_pressed(ACTION_INTERACT):
		press_interact()
	elif mode == Mode.INTERACTING and not _pressed(ACTION_INTERACT):
		release_interact()
	if _just_pressed(&"jump") and mode == Mode.NORMAL and is_on_floor():
		if not _try_climb():
			velocity.y = tuning.jump_velocity
			if crouching and not in_cover:
				set_crouching(false)


func _update_mode(delta: float) -> void:
	match mode:
		Mode.NORMAL:
			_move_normal(delta)
		Mode.LUNGE:
			_update_lunge(delta)
		Mode.TACKLE_RECOVER, Mode.FALLEN:
			_mode_left_s -= delta
			_stop_horizontal(delta)
			if _mode_left_s <= 0.0:
				_set_mode(Mode.NORMAL)
		Mode.CUFFING:
			_stop_horizontal(delta)
			if input_enabled and _pressed(ACTION_TAKEDOWN):
				if _move_input().length() > 0.5:
					release_takedown()
				else:
					hold_takedown(delta)
		Mode.INTERACTING:
			_stop_horizontal(delta)
			if input_enabled and _pressed(ACTION_INTERACT):
				if _move_input().length() > 0.5:
					release_interact()
				else:
					hold_interact(delta)
		Mode.CLIMBING:
			_update_climb(delta)
		Mode.WOUNDED:
			_move_wounded(delta)
	model.rotation.y = lerp_angle(model.rotation.y, _facing_yaw, 1.0 - exp(-tuning.turn_rate * delta))
	_update_pose()


func _move_normal(delta: float) -> void:
	var input: Vector2 = _move_input() if input_enabled else Vector2.ZERO
	var wish: Vector3 = Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	sprinting = input_enabled and _pressed(&"sprint") and wish.length() > 0.1 and not in_cover \
			and wish.normalized().dot(_camera_forward_flat()) > SPRINT_FORWARD_DOT
	if sprinting and crouching:
		set_crouching(false)
	var speed: float = tuning.walk_speed
	if sprinting:
		speed = tuning.sprint_speed
	elif in_cover:
		speed = tuning.cover_speed
	elif crouching:
		speed = tuning.crouch_speed
	if in_cover:
		if wish.length() > 0.1 and wish.normalized().dot(_cover_normal) > 0.7:
			_leave_cover()
		else:
			var tangent: Vector3 = _cover_normal.cross(Vector3.UP)
			wish = tangent * wish.dot(tangent)
			if absf(wish.dot(tangent)) > 0.2:
				var want_right: bool = wish.dot(-tangent) < 0.0
				if want_right != right_shoulder:
					swap_shoulder()
	var target_velocity: Vector3 = wish * speed
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var rate: float = tuning.acceleration if wish.length() > 0.01 else tuning.deceleration
	if not is_on_floor():
		rate *= tuning.air_control
	horizontal = horizontal.move_toward(target_velocity, rate * delta)
	if in_cover:
		var to_wall: Vector3 = _cover_point - global_position
		to_wall.y = 0.0
		var along: Vector3 = _cover_normal * to_wall.dot(_cover_normal)
		horizontal += along * tuning.cover_snap_rate
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= tuning.gravity * delta
	move_and_slide()
	StepClimb.climb(self, target_velocity)
	if in_cover:
		_cover_point = global_position + (_cover_point - global_position).project(_cover_normal)
	var flat_speed: float = Vector2(velocity.x, velocity.z).length()
	if not in_cover and flat_speed > 0.3:
		_facing_yaw = atan2(-velocity.x, -velocity.z)
	model.move_speed = flat_speed * (0.6 if in_cover else 1.0)


func _move_wounded(delta: float) -> void:
	var input: Vector2 = _move_input() if input_enabled else Vector2.ZERO
	var wish: Vector3 = Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	velocity.x = wish.x * tuning.crawl_speed
	velocity.z = wish.z * tuning.crawl_speed
	if not is_on_floor():
		velocity.y -= tuning.gravity * delta
	move_and_slide()
	var flat_speed: float = Vector2(velocity.x, velocity.z).length()
	if flat_speed > 0.1:
		_facing_yaw = atan2(-velocity.x, -velocity.z)
	model.move_speed = flat_speed


func _stop_horizontal(delta: float) -> void:
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO,
			tuning.deceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= tuning.gravity * delta
	move_and_slide()
	model.move_speed = horizontal.length()


func _update_lunge(delta: float) -> void:
	_mode_left_s -= delta
	var t: float = 1.0 - clampf(_mode_left_s / maxf(arrest_tuning.tackle_lunge_s, 0.01), 0.0, 1.0)
	var wanted: Vector3 = _tackle_from.lerp(_tackle_to, t)
	velocity = (wanted - global_position) / maxf(delta, 0.001)
	velocity.y = 0.0
	move_and_slide()
	model.move_speed = 0.0
	if _mode_left_s > 0.0:
		return
	velocity = Vector3.ZERO
	var target: ArrestableComponent = _target
	_target = null
	if target == null or not is_instance_valid(target) or not target.can_be_tackled():
		_set_mode(Mode.NORMAL)
		return
	var success: bool = not target.slips_tackles and rng.randf() < arrest_tuning.get_tackle_chance(_tackle_distance)
	target.apply_tackle(success)
	tackle_attempted.emit(target.body, success)
	if success:
		_set_mode(Mode.TACKLE_RECOVER, arrest_tuning.tackle_success_recover_s)
	else:
		_set_mode(Mode.FALLEN, arrest_tuning.tackle_fail_recover_s)
	_scan_s = 0.0


func _try_climb() -> bool:
	if not is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var facing: Vector3 = get_facing()
	var wish_input: Vector2 = _move_input()
	if wish_input.length() > 0.2:
		facing = (Basis(Vector3.UP, _yaw) * Vector3(wish_input.x, 0.0, wish_input.y)).normalized()
	var from: Vector3 = global_position + Vector3.UP * (tuning.climb_min_height * 0.8)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from,
			from + facing * tuning.climb_probe_distance, Constants.PHYSICS_LAYER_WORLD)
	query.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return false
	var hit_point: Vector3 = hit["position"]
	var probe_xz: Vector3 = hit_point + facing * 0.12
	var down_from: Vector3 = Vector3(probe_xz.x, global_position.y + tuning.climb_max_height + 0.3, probe_xz.z)
	var down_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(down_from,
			Vector3(probe_xz.x, global_position.y + 0.05, probe_xz.z), Constants.PHYSICS_LAYER_WORLD)
	down_query.exclude = [get_rid()]
	var top_hit: Dictionary = space.intersect_ray(down_query)
	if top_hit.is_empty():
		return false
	var top: Vector3 = top_hit["position"]
	var height: float = top.y - global_position.y
	if height < tuning.climb_min_height or height > tuning.climb_max_height:
		return false
	_climb_total_s = tuning.climb_time_s
	_climb_first_leg = 0.55
	_climb_from = global_position
	_climb_top = Vector3(global_position.x, top.y + 0.05, global_position.z)
	_climb_to = Vector3(hit_point.x, top.y + 0.05, hit_point.z) + facing * (tuning.capsule_radius + 0.35)
	_facing_yaw = atan2(-facing.x, -facing.z)
	_leave_cover()
	_set_mode(Mode.CLIMBING, tuning.climb_time_s)
	return true


## Climbs a ladder (landmarks): from here straight to [param via] (the first [param first_leg] of the time), then to
## [param to]. Refused while he is busy. The camera follows; input waits until he is there.
func start_ladder_climb(via: Vector3, to: Vector3, duration_s: float, first_leg: float) -> bool:
	if mode != Mode.NORMAL:
		return false
	_leave_cover()
	_climb_from = global_position
	_climb_top = via
	_climb_to = to
	_climb_total_s = duration_s
	_climb_first_leg = clampf(first_leg, 0.01, 0.99)
	_set_mode(Mode.CLIMBING, duration_s)
	return true


func _update_climb(delta: float) -> void:
	_mode_left_s -= delta
	var t: float = 1.0 - clampf(_mode_left_s / maxf(_climb_total_s, 0.01), 0.0, 1.0)
	if t < _climb_first_leg:
		global_position = _climb_from.lerp(_climb_top, t / _climb_first_leg)
	else:
		global_position = _climb_top.lerp(_climb_to, (t - _climb_first_leg) / (1.0 - _climb_first_leg))
	velocity = Vector3.ZERO
	model.move_speed = 0.0
	if _mode_left_s <= 0.0:
		_set_mode(Mode.NORMAL)


func _update_pose() -> void:
	match mode:
		Mode.NORMAL:
			if _shout_pose_s > 0.0 and model.move_speed < 0.5 and not crouching:
				model.set_pose(HumanModel.Pose.SHOUT)
			else:
				model.set_pose(HumanModel.Pose.LOCOMOTION)
		Mode.LUNGE:
			model.set_pose(HumanModel.Pose.LUNGE)
		Mode.TACKLE_RECOVER, Mode.FALLEN:
			model.set_pose(HumanModel.Pose.PRONE)
		Mode.CUFFING:
			model.set_pose(HumanModel.Pose.KNEEL_WORK)
		Mode.INTERACTING:
			var kind: StringName = _interactable.kind if _interactable != null else Interactable.KIND_USE
			if kind == Interactable.KIND_SEARCH or kind == Interactable.KIND_FIRST_AID:
				model.set_pose(HumanModel.Pose.KNEEL_WORK)
			else:
				model.set_pose(HumanModel.Pose.STAND_WORK)
		Mode.CLIMBING:
			model.set_pose(HumanModel.Pose.STAND_WORK)
		Mode.WOUNDED:
			model.set_pose(HumanModel.Pose.CRAWL if model.move_speed > 0.05 else HumanModel.Pose.SIT_WOUNDED)


func _update_camera(delta: float) -> void:
	if input_enabled:
		var look_input: Vector2 = Vector2.ZERO
		if InputMap.has_action(&"look_left"):
			look_input = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		if look_input.length() > 0.0:
			var speed: float = deg_to_rad(tuning.pad_look_speed_deg) * delta
			_yaw -= look_input.x * speed
			_pitch = clampf(_pitch - look_input.y * speed, deg_to_rad(tuning.pitch_min_deg),
					deg_to_rad(tuning.pitch_max_deg))
	var height: float = tuning.crouch_camera_height if crouching or mode == Mode.WOUNDED else tuning.camera_height
	var wanted: Vector3 = global_position + Vector3.UP * height
	var follow: float = 1.0 - exp(-tuning.camera_follow_rate * delta)
	_rig.global_position = _rig.global_position.lerp(wanted, follow)
	_rig.rotation = Vector3(0.0, _yaw, 0.0)
	_pitch_node.rotation = Vector3(_pitch, 0.0, 0.0)
	var shoulder_target: float = tuning.shoulder_offset * (1.0 if right_shoulder else -1.0)
	_shoulder_x = lerpf(_shoulder_x, shoulder_target, 1.0 - exp(-tuning.shoulder_swap_rate * delta))
	_arm.position = Vector3(_shoulder_x, 0.0, 0.0)


## Turns the officer's body to [param yaw] radians at once (spawning, cut-scenes, screenshots).
func set_facing_yaw(yaw: float) -> void:
	_facing_yaw = yaw
	if model != null:
		model.rotation.y = yaw


## Points the camera (yaw / pitch in radians) – for cut-scenes, tests and screenshots.
func set_view(yaw: float, pitch: float) -> void:
	_yaw = yaw
	_pitch = pitch
	if _rig != null:
		_rig.global_position = global_position + Vector3.UP * tuning.camera_height
		_update_camera(0.0)


## Yaw / pitch of the camera (radians).
func get_view_yaw() -> float:
	return _yaw


func get_view_pitch() -> float:
	return _pitch


func _scan_targets() -> void:
	# Surrendered suspects who were not told to kneel may run when the officer comes close (partE §3.3).
	for comp: ArrestableComponent in get_arrestables_in_radius(arrest_tuning.flee_on_approach_m):
		if comp.state == ArrestableComponent.State.SURRENDERED:
			comp.notify_officer_approach(comp.get_body_position().distance_to(global_position))
	var action: StringName = NO_ACTION
	var key: String = ""
	match mode:
		Mode.CUFFING:
			action = ACTION_TAKEDOWN
			key = PROMPT_CUFF_KEY
		Mode.INTERACTING:
			action = ACTION_INTERACT
			key = _interaction_prompt_key(_interactable)
		Mode.NORMAL, Mode.TACKLE_RECOVER:
			if find_cuff_target() != null:
				action = ACTION_TAKEDOWN
				key = PROMPT_CUFF_KEY
			elif mode == Mode.NORMAL and find_silent_target() != null:
				action = ACTION_TAKEDOWN
				key = PROMPT_SILENT_KEY
			elif mode == Mode.NORMAL and find_tackle_target() != null:
				action = ACTION_TAKEDOWN
				key = PROMPT_TACKLE_KEY
			else:
				var item: Interactable = find_interactable() if mode == Mode.NORMAL else null
				if item != null:
					action = ACTION_INTERACT
					key = _interaction_prompt_key(item)
				else:
					var shout_key: String = _shout_prompt_key()
					if not shout_key.is_empty():
						action = ACTION_SHOUT
						key = shout_key
	if action != _prompt_action or key != _prompt_key:
		_prompt_action = action
		_prompt_key = key
		prompt_changed.emit(action, key)


func _shout_prompt_key() -> String:
	var facing: Vector3 = get_facing()
	var camera_forward: Vector3 = _camera_forward_flat()
	for comp: ArrestableComponent in get_arrestables_in_radius(tuning.shout_prompt_range_m):
		if comp.is_child:
			continue
		var to_target: Vector3 = comp.get_body_position() - global_position
		to_target.y = 0.0
		if to_target.length() < 0.05:
			continue
		var direction: Vector3 = to_target.normalized()
		if direction.dot(facing) < 0.3 and direction.dot(camera_forward) < 0.5:
			continue
		if comp.state == ArrestableComponent.State.FREE:
			return PROMPT_SHOUT_KEY
		if comp.state == ArrestableComponent.State.SURRENDERED:
			return PROMPT_KNEEL_KEY
	return ""


func _interaction_prompt_key(item: Interactable) -> String:
	if item == null or item.prompt_key.is_empty():
		return PROMPT_USE_KEY
	return item.prompt_key


func _complete_interaction(item: Interactable) -> void:
	interaction_completed.emit(item)
	if item.kind == Interactable.KIND_ENTER_VEHICLE:
		vehicle_enter_requested.emit(item.target if item.target != null else item)
	_scan_s = 0.0


func _set_mode(new_mode: Mode, duration_s: float = 0.0) -> void:
	mode = new_mode
	_mode_left_s = duration_s


func _leave_cover() -> void:
	if not in_cover:
		return
	in_cover = false
	if _cover_low:
		set_crouching(false)
	cover_changed.emit(false)


func _face_point(point: Vector3, immediate: bool) -> void:
	var to_point: Vector3 = point - global_position
	to_point.y = 0.0
	if to_point.length() < 0.01:
		return
	_facing_yaw = atan2(-to_point.x, -to_point.z)
	if immediate and model != null:
		model.rotation.y = _facing_yaw


func _camera_forward_flat() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


func _move_input() -> Vector2:
	if not InputMap.has_action(&"move_forward"):
		return Vector2.ZERO
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")


func _pressed(action: StringName) -> bool:
	return InputMap.has_action(action) and Input.is_action_pressed(action)


func _just_pressed(action: StringName) -> bool:
	return InputMap.has_action(action) and Input.is_action_just_pressed(action)


func _is_action_event(event: InputEvent, action: StringName) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action)


func _on_model_footstep(_left_foot: bool) -> void:
	footstep.emit(global_position, sprinting)


func _on_wounded() -> void:
	release_takedown()
	release_interact()
	_leave_cover()
	set_crouching(false)
	_set_mode(Mode.WOUNDED)
	prompt_changed.emit(NO_ACTION, "")
	_prompt_action = NO_ACTION
	_prompt_key = ""
	wounded.emit()


func _on_revived(_new_health: float) -> void:
	_set_mode(Mode.NORMAL)
	revived.emit()

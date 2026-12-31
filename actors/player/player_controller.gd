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
## He fell deep, got up again and limps for a few seconds (nobody gets hurt by a fall).
signal stumbled(fall_m: float)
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

enum Mode { NORMAL, LUNGE, TACKLE_RECOVER, FALLEN, CUFFING, INTERACTING, CLIMBING, WOUNDED, SILENT, COVER_RUN }

const SHOUT_LINE_KEY: String = "PLAYER_SHOUT_POLICE"
const KNEEL_LINE_KEY: String = "PLAYER_SHOUT_KNEEL"
const PROMPT_CUFF_KEY: String = "PLAYER_ACTION_CUFF"
const PROMPT_SILENT_KEY: String = "PLAYER_ACTION_SILENT_TAKEDOWN"
const PROMPT_TACKLE_KEY: String = "PLAYER_ACTION_TACKLE"
const PROMPT_SHOUT_KEY: String = "PLAYER_ACTION_SHOUT"
const PROMPT_KNEEL_KEY: String = "PLAYER_ACTION_KNEEL"
const PROMPT_USE_KEY: String = "PLAYER_ACTION_USE"
const PROMPT_NEXT_COVER_KEY: String = "COMBAT_PROMPT_NEXT_COVER"
const PROMPT_HEAL_KEY: String = "COMBAT_PROMPT_HEAL"
const ACTION_COVER: StringName = &"cover"
const ACTION_SHOUT: StringName = &"shout"
const ACTION_TAKEDOWN: StringName = &"takedown_cuff"
const ACTION_INTERACT: StringName = &"interact"
const NO_ACTION: StringName = &""
const HIDE_RING: float = -1.0
## Things more than this above or below the officer (another floor, a roof) are out of reach.
const INTERACT_HEIGHT_M: float = 2.4
const COVER_MASK: int = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
const SPRINT_FORWARD_DOT: float = 0.2

## Numbers; the shared defaults when empty.
@export var tuning: PlayerTuning
@export var arrest_tuning: ArrestTuning
## Look of the officer; a patrol officer (dark blue, cap, silver badge) when empty.
@export var look: HumanLook
## Read the keyboard / mouse / pad (off for tests and cut-scenes).
@export var input_enabled: bool = true
## No "[E] ..." on the screen (a small game lies on it).
var prompts_hidden: bool = false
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
## Weapons, tools and their keys (actors/player/gear/), what he carries, and his injuries.
var gear: PlayerGear
var loadout: PlayerLoadout
## Out of the cover to aim (partE §1.4); goes back when the aim ends.
var peeking: bool = false
## The next cover in the direction he looks (C runs to it), empty = none.
var next_cover: Array[Vector3] = []
## Walks a prisoner by the arm: no running (partE §3.3).
var escorting: bool = false
## Seconds he still limps after a deep fall.
var limp_left_s: float = 0.0

var _rig: Node3D
var _pitch_node: Node3D
var _arm: SpringArm3D
var _capsule: CapsuleShape3D
var _yaw: float = 0.0
var _pitch: float = -0.12
var _shoulder_x: float = 0.0
var _mode_left_s: float = 0.0
var _target: ArrestableComponent = null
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
var _peek_point: Vector3 = Vector3.ZERO
var _peek_base: Vector3 = Vector3.ZERO
var _peek_back: bool = false
var _silent_target: Node3D = null
var _silent_s: float = 0.0
var _cover_path: Array[Vector3] = []
var _cover_run_s: float = 0.0
var _arm_length: float = 0.0
## Highest point since he last stood on the ground (INF = he stands).
var _fall_from_y: float = INF


func _ready() -> void:
	if tuning == null:
		tuning = PlayerTuning.get_default()
	if arrest_tuning == null:
		arrest_tuning = ArrestTuning.get_default()
	if look == null:
		look = HumanLook.police_officer()
	rng.randomize()
	add_to_group(&"player")
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	_build_body()
	_build_camera()
	_build_gear()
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
	KerbWalk.allow(self, tuning.capsule_radius)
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


func _build_gear() -> void:
	gear = PlayerGear.new()
	gear.name = "Gear"
	gear.setup(self)
	loadout = gear.loadout
	add_child(gear)
	gear.attach_children()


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
	_arm_length = tuning.camera_distance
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
	if gear.handle_event(event):
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		var sensitivity: float = tuning.mouse_sensitivity * gear.get_look_factor()
		if gear.wheel_open:
			return
		_yaw -= motion.relative.x * sensitivity
		_pitch = clampf(_pitch - motion.relative.y * sensitivity, deg_to_rad(tuning.pitch_min_deg),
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
		gear.read_input(delta)
	elif gear.aiming:
		gear.set_aiming(false)
	if not can_process():
		# The key put him into a car: this body is switched off now.
		return
	_update_mode(delta)
	gear.tick(delta)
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
	if cuff_target != null:
		_prepare_restraint(cuff_target)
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
	var guard: Node3D = find_silent_target()
	if guard != null:
		_start_silent(guard)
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
	if mode == Mode.SILENT:
		return _hold_silent(delta)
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
		loadout.use_restraint()
		CombatAudio.play_ui(self, &"cuffs" if loadout.has_item(GearCatalog.HANDCUFFS) else &"zip_tie")
		suspect_cuffed.emit(target_body)
		_scan_s = 0.0
	return done


## F released (or the player moved): cuffing starts over next time.
func release_takedown() -> void:
	if mode == Mode.SILENT:
		_break_silent()
		return
	if mode != Mode.CUFFING:
		return
	var target_body: Node3D = null
	if _target != null:
		target_body = _target.body
		_target.cancel_cuff()
	_target = null
	_set_mode(Mode.NORMAL)
	hold_progressed.emit(HIDE_RING)
	cuff_cancelled.emit(target_body)


## E pressed: uses the Interactable in reach (tap finishes at once). Returns true if something started.
func press_interact() -> bool:
	if mode != Mode.NORMAL:
		return false
	var item: Interactable = find_interactable()
	if item == null:
		return loadout.current == GearCatalog.FIRST_AID and gear.start_healing()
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
	if gear != null and gear.state == PlayerGear.State.HEALING:
		gear.cancel_action()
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
	health.revive(DifficultyRules.rescue_health() if new_health < 0.0 else new_health)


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


## C: snaps to a wall, car or box in front; in cover it runs crouched to the next cover he looks at (up to 8 m),
## else he leaves the cover. Returns true if now in cover (or on his way to the next one).
func toggle_cover() -> bool:
	if in_cover:
		next_cover = find_next_cover()
		if not next_cover.is_empty():
			_start_cover_run()
			return true
		_leave_cover()
		return false
	if mode != Mode.NORMAL or not is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var directions: Array[Vector3] = [get_facing(), _camera_forward_flat()]
	for direction: Vector3 in directions:
		var from: Vector3 = global_position + Vector3.UP * 0.8
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from,
				from + direction * tuning.cover_probe_distance, COVER_MASK)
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
				high_from + direction * tuning.cover_probe_distance, COVER_MASK)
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
		var score: float = distance - dot - item.priority
		if score < best_score:
			best_score = score
			best = item
	return best


## The prompt now shown: [action, text key] (action &"" = none).
func get_prompt() -> Array:
	return [_prompt_action, _prompt_key]


# --- per frame -----------------------------------------------------------------------------------

func _read_input(_delta: float) -> void:
	# On the pad the right stick click is one button: shoulder while aiming, crouch otherwise (partF §5).
	var pad: bool = GameState.last_input_device == Constants.INPUT_DEVICE_PAD
	if _just_pressed(&"shoulder_swap") and (not pad or gear.aiming):
		swap_shoulder()
	if mode == Mode.WOUNDED:
		return
	if _just_pressed(&"crouch") and mode == Mode.NORMAL and not (pad and gear.aiming):
		toggle_crouch()
	if _just_pressed(&"cover"):
		toggle_cover()
	if _just_pressed(ACTION_SHOUT):
		try_shout()
	if _just_pressed(ACTION_TAKEDOWN):
		press_takedown()
	elif (mode == Mode.CUFFING or mode == Mode.SILENT) and not _pressed(ACTION_TAKEDOWN):
		release_takedown()
	if _just_pressed(ACTION_INTERACT):
		press_interact()
	elif (mode == Mode.INTERACTING or gear.state == PlayerGear.State.HEALING) and not _pressed(ACTION_INTERACT) \
			and not _pressed(PlayerGear.ACTION_FIRE):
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
		Mode.SILENT:
			_stop_horizontal(delta)
			if input_enabled and _pressed(ACTION_TAKEDOWN):
				hold_takedown(delta)
		Mode.COVER_RUN:
			_update_cover_run(delta)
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
			and not gear.aiming and gear.view_mode == PlayerGear.View.NONE and not escorting and not gear.shield_up \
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
	speed *= gear.get_speed_factor()
	if limp_left_s > 0.0:
		limp_left_s -= delta
		speed *= tuning.limp_speed_factor
	if gear.view_mode != PlayerGear.View.NONE:
		speed *= 0.5
	if in_cover and (peeking or _peek_back):
		wish = _peek_wish()
		speed = tuning.cover_speed * 1.6
	elif in_cover:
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
	if in_cover and not peeking:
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
	_watch_fall()
	if in_cover:
		_cover_point = global_position + (_cover_point - global_position).project(_cover_normal)
	var flat_speed: float = Vector2(velocity.x, velocity.z).length()
	var turned_to_view: bool = gear.aiming or gear.view_mode != PlayerGear.View.NONE or gear.state == PlayerGear.State.THROW_AIM
	if turned_to_view:
		_facing_yaw = _yaw
	elif not in_cover and flat_speed > 0.3:
		_facing_yaw = atan2(-velocity.x, -velocity.z)
	elif in_cover and not turned_to_view:
		_facing_yaw = atan2(_cover_normal.x, _cover_normal.z)
	model.move_speed = flat_speed * (0.6 if in_cover else 1.0)
	if turned_to_view and flat_speed > 0.2 and Vector3(velocity.x, 0.0, velocity.z).dot(get_facing()) < -0.3:
		model.move_speed = -model.move_speed


## A deep fall ends on the ground: down for a moment, then he limps.
func _watch_fall() -> void:
	if not is_on_floor():
		_fall_from_y = global_position.y if _fall_from_y == INF else maxf(_fall_from_y, global_position.y)
		return
	var fall_m: float = 0.0 if _fall_from_y == INF else _fall_from_y - global_position.y
	_fall_from_y = INF
	if fall_m < tuning.stumble_fall_m or mode != Mode.NORMAL:
		return
	limp_left_s = tuning.limp_s
	_set_mode(Mode.FALLEN, tuning.stumble_s)
	stumbled.emit(fall_m)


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
	var lands_at: Vector3 = Vector3(hit_point.x, top.y + 0.05, hit_point.z) + facing * (tuning.capsule_radius + 0.35)
	if _is_way_barred(Vector3(global_position.x, top.y + 0.9, global_position.z), lands_at + Vector3.UP * 0.85):
		return false
	_climb_total_s = tuning.climb_time_s
	_climb_first_leg = 0.55
	_climb_from = global_position
	_climb_top = Vector3(global_position.x, top.y + 0.05, global_position.z)
	_climb_to = lands_at
	_facing_yaw = atan2(-facing.x, -facing.z)
	_leave_cover()
	_set_mode(Mode.CLIMBING, tuning.climb_time_s)
	return true


## Bars, glass or the guard of a roof's edge behind the obstacle: he would climb into nothing.
func _is_way_barred(from: Vector3, to: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES)
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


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
		Mode.SILENT:
			model.set_pose(HumanModel.Pose.STAND_WORK)
		Mode.COVER_RUN:
			model.set_pose(HumanModel.Pose.LOCOMOTION)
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
			var speed: float = deg_to_rad(tuning.pad_look_speed_deg) * delta * gear.get_look_factor()
			_yaw -= look_input.x * speed
			_pitch = clampf(_pitch - look_input.y * speed, deg_to_rad(tuning.pitch_min_deg),
					deg_to_rad(tuning.pitch_max_deg))
		var assist: Vector2 = gear.get_assist_turn(delta)
		_yaw += assist.x
		_pitch = clampf(_pitch + assist.y, deg_to_rad(tuning.pitch_min_deg), deg_to_rad(tuning.pitch_max_deg))
	var down: bool = mode == Mode.WOUNDED
	var height: float = tuning.camera_height
	if down:
		height = tuning.wounded_camera_height
	elif crouching:
		height = tuning.crouch_camera_height
	var wanted: Vector3 = global_position + Vector3.UP * height
	var follow: float = 1.0 - exp(-tuning.camera_follow_rate * delta)
	_rig.global_position = _rig.global_position.lerp(wanted, follow)
	_rig.rotation = Vector3(0.0, _yaw + gear.view_offset.x, 0.0)
	var tilt: float = deg_to_rad(tuning.wounded_camera_tilt_deg) if down else 0.0
	_pitch_node.rotation = Vector3(_pitch + gear.view_offset.y + tilt, 0.0, 0.0)
	var in_view: bool = gear.view_mode != PlayerGear.View.NONE
	var wanted_arm: float = 0.0 if in_view else (tuning.aim_camera_distance if gear.aiming else tuning.camera_distance)
	if down:
		wanted_arm = tuning.wounded_camera_distance
	_arm_length = lerpf(_arm_length, wanted_arm, 1.0 - exp(-tuning.aim_zoom_rate * delta))
	_arm.spring_length = _arm_length
	camera.fov = lerpf(camera.fov, gear.get_wanted_fov(tuning.fov_deg), 1.0 - exp(-tuning.aim_zoom_rate * delta))
	if gear.shake > 0.001:
		var shake: float = gear.shake * _shake_factor() * 0.02
		camera.rotation = Vector3(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake), rng.randf_range(-shake, shake) * 0.5)
	elif camera.rotation != Vector3.ZERO:
		camera.rotation = Vector3.ZERO
	var shoulder_target: float = 0.0 if in_view or down else tuning.shoulder_offset * (1.0 if right_shoulder else -1.0)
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
	next_cover.clear()
	if in_cover and not peeking:
		next_cover = find_next_cover()
	_scan_escort_and_doors()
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
				elif mode == Mode.NORMAL and in_cover and not next_cover.is_empty():
					action = ACTION_COVER
					key = PROMPT_NEXT_COVER_KEY
				elif loadout.current == GearCatalog.FIRST_AID and health.get_ratio() < 0.999:
					action = ACTION_INTERACT
					key = PROMPT_HEAL_KEY
				else:
					var shout_key: String = _shout_prompt_key()
					if not shout_key.is_empty():
						action = ACTION_SHOUT
						key = shout_key
	if prompts_hidden:
		action = NO_ACTION
		key = ""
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
	peeking = false
	_peek_back = false
	next_cover = []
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


# --- cover: peeking and running to the next one (partE §1.4) -------------------------------------------------

## True while he leans out of (or stands up behind) his cover to aim.
func is_peeking() -> bool:
	return peeking


## Aim pressed (PlayerGear): out of the cover, over it when it is low, round the nearer edge when it is high.
func on_aim_started() -> void:
	if not in_cover or _camera_forward_flat().dot(_cover_normal) > 0.35:
		return
	_peek_base = global_position
	_peek_back = false
	if _cover_low:
		peeking = true
		_peek_point = global_position
		set_crouching(false)
		return
	var tangent: Vector3 = _cover_normal.cross(Vector3.UP).normalized()
	var look_side: float = signf(_camera_forward_flat().dot(tangent))
	if look_side == 0.0:
		look_side = 1.0 if right_shoulder else -1.0
	for side: float in [look_side, -look_side]:
		var edge: float = _find_cover_edge(tangent * side)
		if edge < 0.0:
			continue
		peeking = true
		_peek_point = global_position + tangent * side * (edge + tuning.capsule_radius * 0.6)
		var to_right: bool = tangent.dot(_camera_forward_flat().cross(Vector3.UP)) * side > 0.0
		if to_right != right_shoulder:
			swap_shoulder()
		return


## Aim released: back behind the cover.
func on_aim_ended() -> void:
	if not peeking:
		return
	peeking = false
	if not in_cover:
		return
	if _cover_low:
		set_crouching(true)
	else:
		_peek_back = true


func on_view_changed(in_view: bool) -> void:
	model.visible = not in_view
	if in_view and in_cover and _cover_low:
		set_crouching(false)
	elif not in_view and in_cover and _cover_low:
		set_crouching(true)


func _peek_wish() -> Vector3:
	var goal: Vector3 = _peek_point if peeking else _peek_base
	var to_goal: Vector3 = goal - global_position
	to_goal.y = 0.0
	if to_goal.length() < 0.06:
		_peek_back = false
		return Vector3.ZERO
	return to_goal.normalized() * clampf(to_goal.length() * 6.0, 0.2, 1.0)


# Distance along [param along] to the end of the wall he stands at, or -1 when it is farther than 1.4 m.
func _find_cover_edge(along: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var step: float = 0.15
	while step <= tuning.cover_edge_reach:
		var from: Vector3 = global_position + along * step + Vector3.UP * 1.25
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from - _cover_normal * 0.9, COVER_MASK)
		query.exclude = [get_rid()]
		if space.intersect_ray(query).is_empty():
			return step
		step += 0.15
	return -1.0


## Way to another cover in the direction he looks, up to 8 m away (waypoints; empty = none).
func find_next_cover() -> Array[Vector3]:
	var none: Array[Vector3] = []
	if not is_inside_tree():
		return none
	var direction: Vector3 = _camera_forward_flat()
	var tangent: Vector3 = _cover_normal.cross(Vector3.UP).normalized()
	var starts: Array[Vector3] = [global_position]
	for side: float in [1.0, -1.0]:
		var edge: float = _find_cover_edge(tangent * side)
		if edge >= 0.0:
			starts.append(global_position + tangent * side * (edge + tuning.capsule_radius + 0.15))
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for start: Vector3 in starts:
		var from: Vector3 = start + Vector3.UP * 0.7
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + direction * tuning.next_cover_max_m, COVER_MASK)
		query.exclude = [get_rid()]
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"] as Vector3
		var point: Vector3 = hit["position"] as Vector3
		if absf(normal.y) > 0.4 or Vector2(point.x - global_position.x, point.z - global_position.z).length() < 1.6:
			continue
		normal.y = 0.0
		var goal: Vector3 = Vector3(point.x, global_position.y, point.z) + normal.normalized() * (tuning.capsule_radius + 0.08)
		var path: Array[Vector3] = []
		if start != global_position:
			path.append(start)
		path.append(goal)
		return path
	return none


func _start_cover_run() -> void:
	_cover_path = next_cover.duplicate()
	_leave_cover()
	set_crouching(true)
	_cover_run_s = 0.0
	_set_mode(Mode.COVER_RUN)


func _update_cover_run(delta: float) -> void:
	_cover_run_s += delta
	if _cover_path.is_empty() or _cover_run_s > 4.0:
		set_crouching(false)
		_set_mode(Mode.NORMAL)
		return
	var to_goal: Vector3 = _cover_path[0] - global_position
	to_goal.y = 0.0
	if to_goal.length() < 0.2:
		_cover_path.remove_at(0)
		if _cover_path.is_empty():
			set_crouching(false)
			_set_mode(Mode.NORMAL)
			toggle_cover()
		return
	var speed: float = tuning.cover_run_speed
	velocity.x = to_goal.normalized().x * speed
	velocity.z = to_goal.normalized().z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - tuning.gravity * delta
	_facing_yaw = atan2(-to_goal.x, -to_goal.z)
	move_and_slide()
	model.move_speed = speed


# --- silent takedown (partE §1.9) ------------------------------------------------------------------------------

## A guard who has not noticed him, within 1.5 m and seen from behind, or null.
func find_silent_target() -> Node3D:
	if not is_inside_tree():
		return null
	var numbers: CombatTuning = CombatTuning.get_default()
	for node: Node in get_tree().get_nodes_in_group(&"suspects"):
		var guard: Node3D = node as Node3D
		if guard == null:
			continue
		var to_me: Vector3 = global_position - guard.global_position
		to_me.y = 0.0
		if to_me.length() > numbers.silent_range_m:
			continue
		# A guard of a mission (GuardBehaviour) says himself whether he can be taken from there.
		var comp: ArrestableComponent = guard.get(&"arrestable") as ArrestableComponent
		if comp != null and comp.silent_takedown_check.is_valid():
			if comp.can_be_taken_silently(global_position):
				return guard
			continue
		if to_me.length() < 0.05 or not guard.has_method("is_unaware") or not bool(guard.call("is_unaware")):
			continue
		var facing: Vector3 = guard.call("get_facing") as Vector3
		if facing.dot(to_me.normalized()) < -numbers.silent_behind_dot and get_facing().dot(-to_me.normalized()) > 0.2:
			return guard
	return null


func _start_silent(guard: Node3D) -> void:
	_leave_cover()
	_silent_target = guard
	_silent_s = 0.0
	_face_point(guard.global_position, true)
	guard.call("hold_silently", true)
	_set_mode(Mode.SILENT)
	cuff_started.emit(guard)
	silent_takedown_started.emit(guard)
	hold_progressed.emit(0.0)


func _hold_silent(delta: float) -> bool:
	if _silent_target == null or not is_instance_valid(_silent_target):
		_set_mode(Mode.NORMAL)
		return false
	_silent_s += delta
	var ratio: float = clampf(_silent_s / CombatTuning.get_default().silent_hold_s, 0.0, 1.0)
	hold_progressed.emit(ratio)
	cuff_progressed.emit(_silent_target, ratio)
	if ratio < 1.0:
		return false
	var guard: Node3D = _silent_target
	_silent_target = null
	_set_mode(Mode.NORMAL)
	hold_progressed.emit(HIDE_RING)
	loadout.use_restraint()
	CombatAudio.play_ui(self, &"zip_tie", -6.0)
	guard.call("finish_silent_takedown", self)
	CombatBus.get_bus().silent_takedown.emit(guard, self)
	silent_takedown_done.emit(guard)
	suspect_cuffed.emit(guard)
	_scan_s = 0.0
	return true


func _break_silent() -> void:
	var guard: Node3D = _silent_target
	_silent_target = null
	_set_mode(Mode.NORMAL)
	hold_progressed.emit(HIDE_RING)
	if guard != null and is_instance_valid(guard):
		guard.call("hold_silently", false)
	cuff_cancelled.emit(guard)


# --- cuffs, damage, view ---------------------------------------------------------------------------------------

## Steel cuffs, a plastic tie, or one from the partner; with none of them it takes twice as long (his belt).
func _prepare_restraint(comp: ArrestableComponent) -> void:
	if loadout.has_restraint():
		comp.cuff_time_factor = 1.0
	else:
		comp.cuff_time_factor = 2.0
		loadout.notify("COMBAT_NOTE_NO_TIES")


## A blow (fists, a club): the vest does not help.
func take_hit(amount: float, source: Node = null) -> void:
	gear.injury.take(amount, _source_position(source), false)


## A round that hit him: vest, shield and difficulty count.
func take_shot(amount: float, source: Node = null) -> void:
	gear.injury.take(amount, _source_position(source), true)
	gear.add_shake(0.5)


## A round that passed close (enemy fire).
func on_near_miss(from: Vector3) -> void:
	gear.injury.add_near_miss(from)


## Stun grenade close by.
func on_flash(strength: float) -> void:
	gear.injury.on_flash(strength)


func _source_position(source: Node) -> Vector3:
	var node: Node3D = source as Node3D
	return node.global_position if node != null and node.is_inside_tree() else global_position + get_facing()


## Direction of the crosshair (sway and recoil included).
func get_aim_direction() -> Vector3:
	var turn: Basis = Basis(Vector3.UP, _yaw + gear.view_offset.x) * Basis(Vector3.RIGHT, _pitch + gear.view_offset.y)
	return turn * Vector3.FORWARD


func get_aim_direction_flat() -> Vector3:
	var yaw: float = _yaw + gear.view_offset.x
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## Where the torch points while he does not aim: ahead of him, along the view.
func get_torch_direction() -> Vector3:
	return (get_aim_direction() + get_facing() * 0.15).normalized()


## Yaw and pitch of the view (radians, without sway).
func get_view_angles() -> Vector2:
	return Vector2(_yaw, _pitch)


func _shake_factor() -> float:
	var choice: int = GameSettings.get_current().get_int(GameSettings.SECTION_SUBTITLES, "camera_shake")
	return GameSettings.CAMERA_SHAKE_FACTORS[clampi(choice, 0, GameSettings.CAMERA_SHAKE_FACTORS.size() - 1)]


# A prisoner on his arm keeps him at walking pace; locks near him learn whether he has the pick set.
func _scan_escort_and_doors() -> void:
	escorting = false
	for node: Node in get_tree().get_nodes_in_group(&"suspects"):
		if node.get("escort_officer") == self:
			escorting = true
	for node: Node in get_tree().get_nodes_in_group(LockableDoor.GROUP):
		var door: LockableDoor = node as LockableDoor
		if door != null and door.locked and door.global_position.distance_to(global_position) < 4.0:
			door.refresh_for(loadout)


func _on_wounded() -> void:
	gear.cancel_action()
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

class_name StageDog
extends CharacterBody3D
## Raam, Meir's dog: follows his leader, waits, tracks somebody hidden (sniffs his way there, sits and barks), stands
## guard beside a suspect, and brings down a runner gently: he takes the sleeve and holds until the officer cuffs
## (partE 1.10). He never goes for boys (they are no Suspects), nor for somebody with a weapon in his hand (Meir says
## so). When Meir chases a runner, Raam goes with him by himself. Never hurt, never dies.

## He found the hidden one (sits and barks beside him).
signal found(target: Node3D)
## He holds a suspect.
signal holding(target: Node3D)
## A bark (sound, subtitles).
signal barked()

enum Mode { FOLLOW, STAY, TRACK, SHOW, CHASE, HOLD, GUARD }

const GROUP: StringName = &"police_dogs"
const GRAVITY: float = 9.8
const TURN_RATE: float = 10.0
const RADIUS: float = 0.24
const HEIGHT: float = 0.72
const WALK_SPEED: float = 1.8
const TROT_SPEED: float = 3.4
const RUN_SPEED: float = 7.2
const TRACK_SPEED: float = 1.7
const THINK_S: float = 0.1
const FOLLOW_SIDE_M: float = 0.95
const FOLLOW_BACK_M: float = 0.2
const SLACK_M: float = 0.7
const FAR_M: float = 5.0
const LEFT_BEHIND_M: float = 22.0
const SHOW_M: float = 1.5
const GRIP_M: float = 1.25
const HOLD_S: float = 9.0
const CHASE_RADIUS_M: float = 30.0
const BARK_EVERY_S: float = 1.4
const BARK_MIX_RATE: int = 16000

var leader: Node3D = null
var mode: Mode = Mode.FOLLOW
var target: Node3D = null
var model: DogModel
var steering: AISteering = AISteering.new()

var _yaw: float = 0.0
var _wish: Vector3 = Vector3.ZERO
var _think_s: float = 0.0
var _hold_s: float = 0.0
var _bark_s: float = 0.0
var _refused_id: int = 0
var _voice: AudioStreamPlayer3D = null

static var _bark_sound: AudioStreamWAV = null


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = HEIGHT * 0.5
	add_child(collision)
	KerbWalk.allow(self, RADIUS)
	model = DogModel.new()
	model.name = "Model"
	add_child(model)
	steering.body_radius_m = 0.2
	_voice = AudioStreamPlayer3D.new()
	_voice.name = "Voice"
	_voice.bus = Constants.BUS_SFX
	_voice.max_distance = 45.0
	_voice.position.y = 0.7
	add_child(_voice)


# --- Commands ---------------------------------------------------------------------------------------------------------

## Walks beside somebody.
func follow(who: Node3D) -> void:
	leader = who
	_set_mode(Mode.FOLLOW, null)


## Sits and waits where he is.
func stay() -> void:
	_set_mode(Mode.STAY, null)


## Follows the smell to somebody (or something) hidden, then sits there and barks: found.
func track(who: Node3D) -> void:
	_set_mode(Mode.TRACK, who)


## Runs after a suspect and holds him by the sleeve. False when he may not: not a suspect at large, or he is armed.
func take_down(suspect: Suspect) -> bool:
	if suspect == null or not suspect.is_at_large() or bool(suspect.config.get("armed", false)):
		return false
	_set_mode(Mode.CHASE, suspect)
	bark()
	return true


## Sits beside somebody and watches him.
func guard(who: Node3D) -> void:
	_set_mode(Mode.GUARD, who)


func is_following() -> bool:
	return mode == Mode.FOLLOW


func place_at(where: Transform3D) -> void:
	global_position = where.origin + Vector3.UP * 0.1
	velocity = Vector3.ZERO
	_yaw = where.basis.get_euler().y
	model.rotation.y = _yaw
	steering.clear()


func get_facing() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


func bark() -> void:
	_bark_s = BARK_EVERY_S
	_voice.stream = _get_bark()
	_voice.pitch_scale = randf_range(0.94, 1.06)
	_voice.play()
	barked.emit()


func _set_mode(new_mode: Mode, new_target: Node3D) -> void:
	mode = new_mode
	target = new_target
	_hold_s = 0.0
	steering.clear()
	if model != null:
		model.pose = DogModel.Pose.STAND


# --- Per frame -----------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_bark_s = maxf(0.0, _bark_s - delta)
	_think_s -= delta
	if _think_s <= 0.0:
		_think_s = THINK_S
		_think(THINK_S)
	if _wish.length_squared() < 0.001 and is_on_floor():
		velocity = Vector3.ZERO
	else:
		velocity.x = _wish.x
		velocity.z = _wish.z
		velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
		move_and_slide()
		StepClimb.climb(self, _wish)
	model.move_speed = Vector2(velocity.x, velocity.z).length()
	model.rotation.y = lerp_angle(model.rotation.y, _yaw, 1.0 - exp(-TURN_RATE * delta))


func _think(delta: float) -> void:
	_wish = Vector3.ZERO
	if target != null and not is_instance_valid(target):
		target = null
	match mode:
		Mode.FOLLOW:
			_help_leader()
			if mode == Mode.FOLLOW:
				_think_follow(delta)
		Mode.STAY:
			model.pose = DogModel.Pose.SIT
		Mode.TRACK:
			if target == null:
				_set_mode(Mode.FOLLOW, null)
				return
			if _go(target.global_position, TRACK_SPEED, delta, SHOW_M):
				_set_mode(Mode.SHOW, target)
				bark()
				found.emit(target)
			else:
				model.pose = DogModel.Pose.SNIFF
		Mode.SHOW, Mode.GUARD:
			if target == null:
				_set_mode(Mode.FOLLOW, null)
				return
			if _go(target.global_position, TROT_SPEED, delta, SHOW_M):
				model.pose = DogModel.Pose.SIT
				_look(target.global_position)
				if mode == Mode.SHOW and _bark_s <= 0.0:
					bark()
		Mode.CHASE:
			_think_chase(delta)
		Mode.HOLD:
			_think_hold(delta)


func _think_follow(delta: float) -> void:
	if leader == null or not is_instance_valid(leader):
		model.pose = DogModel.Pose.SIT
		return
	visible = leader.visible
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS if visible else 0
	if not leader.visible:
		# Riding along.
		global_position = leader.global_position
		return
	var facing: Vector3 = leader.call(&"get_facing") as Vector3 if leader.has_method(&"get_facing") else -leader.global_basis.z
	var slot: Vector3 = leader.global_position + facing.cross(Vector3.UP) * FOLLOW_SIDE_M - facing * FOLLOW_BACK_M
	var distance: float = _flat(slot)
	if distance > LEFT_BEHIND_M and not _is_seen():
		place_at(Transform3D(Basis(Vector3.UP, _yaw), slot))
		return
	if distance <= SLACK_M:
		_yaw = atan2(-facing.x, -facing.z)
		return
	_go(slot, RUN_SPEED if distance > FAR_M else TROT_SPEED if distance > 2.0 else WALK_SPEED, delta, SLACK_M * 0.6)


## Meir runs after somebody: Raam goes ahead.
func _help_leader() -> void:
	var partner: Partner = leader as Partner
	if partner == null or not (partner.order == Partner.ORDER_PURSUE or partner.order == Partner.ORDER_ARREST):
		return
	var suspect: Suspect = partner.order_target as Suspect
	if suspect == null or suspect.mode != Suspect.Mode.FLEE_FOOT or suspect.get_instance_id() == _refused_id \
			or _flat(suspect.global_position) > CHASE_RADIUS_M:
		return
	if not take_down(suspect):
		_refused_id = suspect.get_instance_id()
		partner.report("STAGE_MEIR_NOT_SENDING_RAAM")


func _think_chase(delta: float) -> void:
	var suspect: Suspect = target as Suspect
	if suspect == null or not suspect.is_at_large() or not suspect.visible:
		_set_mode(Mode.FOLLOW, null)
		return
	if suspect.arrestable.state != ArrestableComponent.State.FLEEING and suspect.mode != Suspect.Mode.FIGHT:
		_set_mode(Mode.GUARD, suspect)
		return
	if _flat(suspect.global_position) <= GRIP_M:
		_set_mode(Mode.HOLD, suspect)
		model.pose = DogModel.Pose.HOLD
		suspect.arrestable.force_state(ArrestableComponent.State.DOWN)
		holding.emit(suspect)
		return
	_go(suspect.global_position, RUN_SPEED, delta, GRIP_M * 0.8)


## Holds the sleeve: the suspect stays down until he is cuffed or HOLD_S passed (then he kneels, tired).
func _think_hold(delta: float) -> void:
	var suspect: Suspect = target as Suspect
	_hold_s += delta
	if suspect == null or suspect.arrestable.is_arrested():
		_set_mode(Mode.FOLLOW, null)
		return
	_look(suspect.global_position)
	if _hold_s >= HOLD_S or suspect.arrestable.state == ArrestableComponent.State.KNEELING:
		_set_mode(Mode.GUARD, suspect)


## One think of walking; true when he is there.
func _go(point: Vector3, speed: float, delta: float, reach: float) -> bool:
	if _flat(point) <= reach:
		steering.clear()
		return true
	if model.pose != DogModel.Pose.SNIFF:
		model.pose = DogModel.Pose.STAND
	if steering.waypoints.is_empty() or steering.waypoints[-1].distance_to(point) > 0.5:
		steering.set_goal(self, point)
	_wish = steering.desired_velocity(self, speed, delta, [get_rid()])
	if _wish.length() > 0.05:
		_yaw = atan2(-_wish.x, -_wish.z)
	return false


func _look(point: Vector3) -> void:
	var to_point: Vector3 = point - global_position
	if Vector2(to_point.x, to_point.z).length() > 0.05:
		_yaw = atan2(-to_point.x, -to_point.z)


func _flat(point: Vector3) -> float:
	return Vector2(global_position.x - point.x, global_position.z - point.z).length()


func _is_seen() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera != null and camera.is_position_in_frustum(global_position + Vector3.UP * 0.4) \
			and camera.global_position.distance_to(global_position) < 40.0


## A short synthesized bark: a falling tone with a rough edge.
static func _get_bark() -> AudioStreamWAV:
	if _bark_sound != null:
		return _bark_sound
	var seconds: float = 0.24
	var count: int = int(seconds * BARK_MIX_RATE)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var phase: float = 0.0
	for i: int in count:
		var t: float = float(i) / float(count)
		phase += TAU * lerpf(430.0, 190.0, t) / float(BARK_MIX_RATE)
		var tone: float = sin(phase) + 0.55 * sin(phase * 2.03) + 0.3 * sin(phase * 3.1)
		var rough: float = rng.randf_range(-1.0, 1.0) * 0.5
		var envelope: float = minf(t * 24.0, 1.0) * pow(1.0 - t, 1.4)
		bytes.encode_s16(i * 2, int(clampf((tone * 0.42 + rough * 0.5) * envelope, -1.0, 1.0) * 24000.0))
	_bark_sound = AudioStreamWAV.new()
	_bark_sound.format = AudioStreamWAV.FORMAT_16_BITS
	_bark_sound.mix_rate = BARK_MIX_RATE
	_bark_sound.data = bytes
	return _bark_sound

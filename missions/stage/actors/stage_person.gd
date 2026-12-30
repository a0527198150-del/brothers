class_name StagePerson
extends CharacterBody3D
## A person of a mission or of the station who is no suspect and no partner: residents, Shaul, Buddy, the little spies,
## people of a crowd. Built from CharacterCatalog; can stand, sit, walk along points (AISteering), turn, be talked to (E)
## and shows his name when the player is near. Behaviours (missions/stage/behaviours/) drive him.

## He reached the end of the way given with walk_to / walk_path.
signal arrived

const GRAVITY: float = 9.8
const TURN_RATE: float = 7.0
const CAPSULE_RADIUS: float = 0.3
const KID_CAPSULE_RADIUS: float = 0.24
const WALK_SPEED: float = 1.45
const RUN_SPEED: float = 4.4
const ARRIVE_M: float = 0.5
const THINK_S: float = 0.1
const FAR_THINK_S: float = 0.4
const FAR_M: float = 45.0
const HIDE_MODEL_M: float = 140.0
const NAME_TAG_M: float = 9.0
const TALK_RANGE_M: float = 2.6
const NAME_FONT_SIZE: int = 44
const NAME_PIXEL_SIZE: float = 0.00062
const NAME_OUTLINE: int = 12
## Stuck this long on the way: he is put a little further (never where the player looks).
const STUCK_HELP_S: float = 6.0
const POSES: Dictionary = {
	&"stand": HumanModel.Pose.LOCOMOTION, &"hands_up": HumanModel.Pose.HANDS_UP, &"work": HumanModel.Pose.STAND_WORK,
	&"kneel_work": HumanModel.Pose.KNEEL_WORK, &"cuffed": HumanModel.Pose.STAND_CUFFED, &"sit": HumanModel.Pose.SIT_CHAIR,
	&"sit_ground": HumanModel.Pose.SIT_WOUNDED, &"lie": HumanModel.Pose.PRONE, &"point": HumanModel.Pose.SHOUT,
}

var person_id: StringName = &""
var character_id: StringName = &""
var name_key: String = ""
var look: HumanLook = null
var is_boy: bool = false
var model: HumanModel
var talk_point: Interactable
var name_tag: Label3D
var steering: AISteering = AISteering.new()
## Points left to walk to; empty = he stands.
var path: Array[Vector3] = []
var running: bool = false
## Speed of the current walk (m/s).
var speed: float = WALK_SPEED
## Turn to this node while he stands (null = keeps his direction).
var look_target: Node3D = null
## No talk point and no name (people of a crowd).
var is_extra: bool = false

var _facing_yaw: float = 0.0
var _velocity_wish: Vector3 = Vector3.ZERO
var _think_s: float = 0.0
var _stuck_s: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _player: Node3D = null


## Who he is. Call before add_child.
func setup(new_id: StringName, new_character: StringName) -> void:
	person_id = new_id
	# The T key of the combat area reads the id from here.
	set_meta(&"target_id", new_id)
	character_id = new_character if new_character != &"" else new_id
	name_key = CharacterCatalog.get_name_key(character_id)
	is_boy = CharacterCatalog.is_boy(character_id)
	look = CharacterCatalog.make_look(character_id, String(new_id))
	name = String(new_id)


func _ready() -> void:
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	if is_boy:
		add_to_group(KidSafety.KIDS_GROUP)
	add_to_group(&"markable")
	_facing_yaw = rotation.y
	rotation = Vector3.ZERO
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = KID_CAPSULE_RADIUS if is_boy else CAPSULE_RADIUS
	shape.height = look.height_m
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position.y = look.height_m * 0.5
	add_child(collision)
	model = HumanModel.new()
	model.name = "Model"
	model.look = look
	add_child(model)
	model.rotation.y = _facing_yaw
	_last_pos = global_position
	if is_extra:
		return
	talk_point = Interactable.new()
	talk_point.name = "Talk"
	talk_point.kind = Interactable.KIND_TALK
	talk_point.prompt_key = "STAGE_PROMPT_TALK"
	talk_point.range_m = TALK_RANGE_M
	talk_point.position = Vector3(0.0, 1.0, 0.0)
	talk_point.enabled = false
	talk_point.target = self
	add_child(talk_point)
	name_tag = make_name_tag(name_key, look.height_m + 0.32)
	add_child(name_tag)


## A small name over a head (also used for partners).
static func make_name_tag(key: String, height_m: float) -> Label3D:
	var label: Label3D = Label3D.new()
	label.name = "NameTag"
	label.text = "" if key.is_empty() else TranslationServer.translate(key)
	label.font = UIManager.get_font(&"ui_bold")
	label.font_size = NAME_FONT_SIZE
	label.pixel_size = NAME_PIXEL_SIZE
	label.outline_size = NAME_OUTLINE
	label.modulate = Color(0.93, 0.95, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# The same small size on the screen near and far.
	label.fixed_size = true
	label.layers = Constants.RENDER_LAYER_NAMES
	label.position.y = height_m
	label.visibility_range_end = NAME_TAG_M
	label.visibility_range_end_margin = 1.0
	return label


# --- What he can do ------------------------------------------------------------------------------------------------------

## Walks (or runs) to a point.
func walk_to(point: Vector3, run: bool = false, new_speed: float = 0.0) -> void:
	var points: Array[Vector3] = [point]
	walk_path(points, run, new_speed)


## Walks along points in order; arrived at the last.
func walk_path(points: Array[Vector3], run: bool = false, new_speed: float = 0.0) -> void:
	path = points.duplicate()
	running = run
	speed = new_speed if new_speed > 0.0 else (RUN_SPEED if run else WALK_SPEED)
	_stuck_s = 0.0
	if not path.is_empty():
		steering.set_goal(self, path[0])
		if model.pose != HumanModel.Pose.LOCOMOTION:
			model.set_pose(HumanModel.Pose.LOCOMOTION)
	_think_s = 0.0


## Stops where he is.
func stop() -> void:
	path.clear()
	steering.clear()
	_velocity_wish = Vector3.ZERO


func is_walking() -> bool:
	return not path.is_empty()


## Turns to a point.
func face_point(point: Vector3) -> void:
	var to_point: Vector3 = point - global_position
	if Vector2(to_point.x, to_point.z).length() > 0.05:
		_facing_yaw = atan2(-to_point.x, -to_point.z)


## Turns to a yaw (radians) at once.
func set_facing_yaw(yaw: float) -> void:
	_facing_yaw = yaw
	if model != null:
		model.rotation.y = yaw


func get_facing() -> Vector3:
	return Vector3(-sin(_facing_yaw), 0.0, -cos(_facing_yaw))


## Poses by name (POSES), &"crouch" bends the knees.
func set_stage_pose(pose_id: StringName) -> void:
	model.crouching = pose_id == &"crouch"
	model.set_pose(POSES.get(pose_id, HumanModel.Pose.LOCOMOTION) as HumanModel.Pose)


## Puts him somewhere at once.
func place_at(where: Transform3D) -> void:
	global_position = where.origin
	velocity = Vector3.ZERO
	set_facing_yaw(where.basis.get_euler().y)
	_last_pos = global_position
	stop()


# --- Per frame ----------------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_think_s -= delta
	if _think_s <= 0.0:
		var distance: float = AILod.with_scene(_distance_to_player(), global_position)
		var step_s: float = THINK_S if distance < FAR_M else FAR_THINK_S
		_think(step_s)
		_think_s = step_s
		model.anim_interval_s = 0.0 if distance < FAR_M * 0.5 else 0.1
		model.visible = distance < HIDE_MODEL_M
	_move(delta)


func _think(delta: float) -> void:
	if path.is_empty():
		_velocity_wish = Vector3.ZERO
		if look_target != null and is_instance_valid(look_target):
			face_point(look_target.global_position)
		return
	var goal: Vector3 = path[0]
	var flat: float = Vector2(goal.x - global_position.x, goal.z - global_position.z).length()
	if flat <= ARRIVE_M:
		path.remove_at(0)
		_stuck_s = 0.0
		if path.is_empty():
			stop()
			arrived.emit()
			return
		steering.set_goal(self, path[0])
	_velocity_wish = steering.desired_velocity(self, speed, delta, [get_rid()])
	if _velocity_wish.length() > 0.05:
		_facing_yaw = atan2(-_velocity_wish.x, -_velocity_wish.z)
	if global_position.distance_to(_last_pos) < speed * delta * 0.25:
		_stuck_s += delta
		if _stuck_s > STUCK_HELP_S and not is_seen():
			# A corner he can't get round while nobody looks: go on from the next point.
			global_position = goal + Vector3.UP * 0.1
			_stuck_s = 0.0
	else:
		_stuck_s = maxf(0.0, _stuck_s - delta)
	_last_pos = global_position


func _move(delta: float) -> void:
	if _velocity_wish.length_squared() < 0.0001 and is_on_floor():
		velocity = Vector3.ZERO
		model.move_speed = 0.0
	else:
		velocity.x = _velocity_wish.x
		velocity.z = _velocity_wish.z
		velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
		move_and_slide()
		StepClimb.climb(self, _velocity_wish)
		model.move_speed = Vector2(velocity.x, velocity.z).length()
	model.rotation.y = lerp_angle(model.rotation.y, _facing_yaw, 1.0 - exp(-TURN_RATE * delta))


func _get_player() -> Node3D:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	return _player


func _distance_to_player() -> float:
	var player: Node3D = _get_player()
	return global_position.distance_to(player.global_position) if player != null else 0.0


## True when the camera may see him now.
func is_seen() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera != null and camera.global_position.distance_to(global_position) < FAR_M \
			and camera.is_position_in_frustum(global_position + Vector3.UP)

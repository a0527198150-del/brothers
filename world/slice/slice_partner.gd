class_name SlicePartner
extends CharacterBody3D
## A simple person of the slice: a HumanModel body that either stands still (Meir, Buddy) or follows the
## player on foot (partner Rafi). Has a talk Interactable whose id the scene reports to the mission.
## No AI tree: stage-1 partner behaviour comes later (CLAUDE.md §8.2 item 11).

const GRAVITY: float = 9.8
const CAPSULE_RADIUS: float = 0.32
const TURN_RATE: float = 8.0
const NAME_FONT_SIZE: int = 56
const NAME_PIXEL_SIZE: float = 0.0065
const NAME_OUTLINE: int = 0
const NAME_COLOR: Color = Color(1.0, 0.93, 0.7)
const NAME_HIDE_CLOSER_THAN_M: float = 3.5

## Mission id of this person (&"rafi", &"meir", &"buddy").
@export var person_id: StringName = &""
## Follow this node (the player) when set and following is on.
@export var follow_target: Node3D
@export var following: bool = false
@export var look: HumanLook
## Shows the name above the head (from RadioSystem.get_speaker_name).
@export var show_name: bool = true
## Translation key of the name over the head; empty = the radio speaker name of person_id.
@export var name_key: String = ""
@export var settings: SliceSettings

var model: HumanModel
var talk_point: Interactable
var name_label: Label3D

var _facing_yaw: float = 0.0


func _ready() -> void:
	if settings == null:
		settings = SliceSettings.new()
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	if look == null:
		look = HumanLook.police_officer(RandomNumberGenerator.new())
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = CAPSULE_RADIUS
	shape.height = look.height_m
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, look.height_m * 0.5, 0.0)
	add_child(collision)
	model = HumanModel.new()
	model.name = "Model"
	model.look = look
	add_child(model)
	_facing_yaw = rotation.y
	rotation = Vector3.ZERO
	model.rotation.y = _facing_yaw
	talk_point = Interactable.new()
	talk_point.name = "Talk"
	talk_point.kind = Interactable.KIND_TALK
	talk_point.prompt_key = "SLICE_PROMPT_TALK"
	talk_point.position = Vector3(0.0, 1.0, 0.0)
	talk_point.target = self
	add_child(talk_point)
	if show_name and person_id != &"":
		name_label = Label3D.new()
		name_label.name = "Name"
		name_label.text = tr(name_key) if not name_key.is_empty() else RadioSystem.get_speaker_name(person_id)
		name_label.font = UIManager.get_font(&"ui_bold")
		name_label.font_size = NAME_FONT_SIZE
		name_label.pixel_size = NAME_PIXEL_SIZE
		name_label.outline_size = NAME_OUTLINE
		name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_label.modulate = NAME_COLOR
		name_label.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)
		# Depth-tested (station agent): names no longer show through the station walls.
		name_label.no_depth_test = false
		# Hidden when the camera is right next to the person (no giant name across the screen indoors).
		name_label.visibility_range_begin = NAME_HIDE_CLOSER_THAN_M
		name_label.render_priority = 1
		name_label.position = Vector3(0.0, look.height_m + 0.35, 0.0)
		add_child(name_label)


## Turns the person to look at [param point] (ground plane).
func face_point(point: Vector3) -> void:
	var direction: Vector3 = point - global_position
	direction.y = 0.0
	if direction.length() > 0.01:
		_facing_yaw = atan2(-direction.x, -direction.z)


func _physics_process(delta: float) -> void:
	var horizontal: Vector3 = Vector3.ZERO
	if following and follow_target != null and follow_target.is_inside_tree() and follow_target.visible:
		var offset: Vector3 = follow_target.global_position - global_position
		offset.y = 0.0
		var distance: float = offset.length()
		if distance > settings.partner_follow_distance_m:
			var speed: float = settings.partner_run_speed if distance > settings.partner_run_distance_m \
					else settings.partner_walk_speed
			horizontal = offset.normalized() * speed
			face_point(follow_target.global_position)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	model.move_speed = Vector2(velocity.x, velocity.z).length()
	model.rotation.y = lerp_angle(model.rotation.y, _facing_yaw, 1.0 - exp(-TURN_RATE * delta))

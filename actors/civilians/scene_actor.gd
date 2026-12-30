class_name SceneActor
extends CharacterBody3D
## A man or a boy with a small part in a scene (dispatch calls, ambulance and city crews): walks, follows someone, takes a
## pose, can be spoken to (E). No brain of his own: the scene tells him what to do. Boys go into the group "kids", so
## nobody ever shoots with one of them in the line.
## [codeblock]
## var father: SceneActor = SceneActor.create(HumanLook.random_civilian(rng), at)
## add_child(father)
## father.walk_to(boy.global_position)
## var talk: Interactable = father.add_talk("CALL_PROMPT_TALK")
## [/codeblock]

signal arrived(actor: SceneActor)
signal talked(actor: SceneActor, by: Node)

const KIDS_GROUP: StringName = &"kids"
const GROUP: StringName = &"scene_actors"
const GRAVITY: float = 9.8
const RADIUS: float = 0.3
const ARRIVE_M: float = 0.7
const TURN_RATE: float = 7.0

var look: HumanLook = null
var is_kid: bool = false
var walk_speed: float = 1.5
var model: HumanModel = null
var steering: AISteering = AISteering.new()
var talk: Interactable = null
var follow_target: Node3D = null
var follow_gap_m: float = 1.6

var _trail: FollowTrail = FollowTrail.new()
var _goal: Vector3 = Vector3.INF
var _speed: float = 1.5
var _yaw: float = 0.0
var _rest_pose: int = HumanModel.Pose.LOCOMOTION
var _panic_from: Vector3 = Vector3.INF


## A person with [param person_look] at [param at], facing [param yaw]. [param kid]: a boy (group "kids").
static func create(person_look: HumanLook, at: Vector3, yaw: float = 0.0, kid: bool = false) -> SceneActor:
	var actor: SceneActor = SceneActor.new()
	actor.look = person_look
	actor.is_kid = kid
	actor.position = at
	actor._yaw = yaw
	return actor


func _ready() -> void:
	add_to_group(GROUP)
	if is_kid:
		add_to_group(KIDS_GROUP)
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	if look == null:
		look = HumanLook.random_civilian(RandomNumberGenerator.new())
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = look.height_m
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, look.height_m * 0.5, 0.0)
	add_child(collision)
	KerbWalk.allow(self, RADIUS)
	model = HumanModel.new()
	model.name = "Model"
	model.look = look
	add_child(model)
	model.rotation.y = _yaw
	model.set_pose(_rest_pose as HumanModel.Pose)
	model.snap_pose()


func walk_to(point: Vector3, speed: float = -1.0) -> void:
	follow_target = null
	_goal = point
	_speed = speed if speed > 0.0 else walk_speed
	steering.set_goal(self, point)


## Walks behind [param target] at [param gap] metres until told otherwise (a lost boy with the officer).
func follow(target: Node3D, gap: float = 1.6, speed: float = 2.4) -> void:
	follow_target = target
	_trail.clear()
	follow_gap_m = gap
	_speed = speed
	_goal = Vector3.INF


func stop() -> void:
	follow_target = null
	_goal = Vector3.INF


func is_walking() -> bool:
	return _goal != Vector3.INF


## Pose while standing (HumanModel.Pose).
func set_rest_pose(pose: int) -> void:
	_rest_pose = pose
	if model != null and _goal == Vector3.INF:
		model.set_pose(pose as HumanModel.Pose)


func face(point: Vector3) -> void:
	var to: Vector3 = point - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		_yaw = atan2(-to.x, -to.z)


func get_facing() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


## He can be spoken to with E (hold [param hold_s] seconds; 0 = a tap).
func add_talk(prompt_key: String, hold_s: float = 0.0, range_m: float = 2.6) -> Interactable:
	if talk == null:
		talk = Interactable.new()
		talk.name = "Talk"
		talk.position = Vector3(0.0, 1.1, 0.0)
		talk.kind = Interactable.KIND_TALK
		talk.target = self
		add_child(talk)
		talk.interaction_completed.connect(func(by: Node) -> void: talked.emit(self, by))
	talk.prompt_key = prompt_key
	talk.hold_seconds = hold_s
	talk.range_m = range_m
	talk.enabled = true
	return talk


func end_talk() -> void:
	if talk != null:
		talk.enabled = false


func _physics_process(delta: float) -> void:
	step(delta)


## One frame (tests call it with simulated time).
func step(delta: float) -> void:
	var goal: Vector3 = _goal
	if follow_target != null:
		if not is_instance_valid(follow_target):
			follow_target = null
		elif _flat(follow_target.global_position) > follow_gap_m:
			goal = follow_target.global_position
			steering.waypoints = _trail.get_way(self, goal, delta, [get_rid()])
			var hop: Vector3 = _trail.get_hop(global_position, steering.waypoints, delta)
			if hop != Vector3.INF:
				global_position = hop + Vector3.UP * 0.1
		elif follow_target.visible:
			face(follow_target.global_position)
	var wanted: Vector3 = Vector3.ZERO
	if goal != Vector3.INF:
		if _goal != Vector3.INF and _flat(_goal) <= ARRIVE_M:
			_goal = Vector3.INF
			steering.clear()
			model.set_pose(_rest_pose as HumanModel.Pose)
			arrived.emit(self)
		else:
			if follow_target != null:
				wanted = FollowTrail.get_velocity(global_position, steering.waypoints, _speed)
			if wanted == Vector3.ZERO:
				wanted = steering.desired_velocity(self, _speed, delta, [get_rid()])
			if wanted.length() < 0.05:
				var direct: Vector3 = goal - global_position
				direct.y = 0.0
				wanted = direct.normalized() * _speed
	if wanted.length() > 0.05:
		_yaw = atan2(-wanted.x, -wanted.z)
		if model.pose != HumanModel.Pose.LOCOMOTION:
			model.set_pose(HumanModel.Pose.LOCOMOTION)
	if wanted != Vector3.ZERO or not is_on_floor():
		velocity.x = wanted.x
		velocity.z = wanted.z
		velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
		move_and_slide()
	else:
		velocity = Vector3.ZERO
	model.move_speed = Vector2(velocity.x, velocity.z).length()
	model.rotation.y = lerp_angle(model.rotation.y, _yaw, 1.0 - exp(-TURN_RATE * delta))


func _flat(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()

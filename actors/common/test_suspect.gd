class_name TestSuspect
extends CharacterBody3D
## A simple person for tests and early missions, built from the shared components:
## idle -> on a shout either surrender (hands up, kneel on the second shout) or flee across open ground,
## by [member surrender_chance]. Can be tackled; when cuffed he emits [signal arrested], kneels with hands
## behind the back, and a 2 s search (E) becomes available.
## With [member is_child] he is a boy: never tackled or cuffed; a shout only makes him step back; E = talk.

## Re-emitted from the ArrestableComponent when the cuffs close.
signal arrested(suspect: TestSuspect)
## A 2-second search (E) on the cuffed suspect finished.
signal searched(suspect: TestSuspect)
## Boy only: the officer talked to him (E).
signal talked(boy: TestSuspect)

const FLEE_REPLAN_S: float = 0.3
const FLEE_PROBE_M: float = 3.0
const FLEE_DIRECTIONS: int = 12
const STEP_BACK_SPEED: float = 1.1
const GRAVITY: float = 9.8
const TURN_RATE: float = 8.0
const CAPSULE_RADIUS: float = 0.3

@export var is_child: bool = false
## Chance (0..1) to surrender at the first shout; otherwise he runs.
@export_range(0.0, 1.0) var surrender_chance: float = 0.5
## A surrendered suspect who was not told to kneel may still run when approached (partE §3.3).
@export var may_flee_on_approach: bool = true
@export var flee_speed: float = 4.8
## He stays within this distance of his spawn point while running (test arenas).
@export var flee_area_radius: float = 30.0
## Seed for the look; 0 = random.
@export var look_seed: int = 0
@export var look: HumanLook

var model: HumanModel
var arrestable: ArrestableComponent
var health: HealthComponent
var threat: ThreatComponent
var perception: PerceptionComponent
var radio_identity: RadioIdentity
var search_point: Interactable
var talk_point: Interactable

var _home: Vector3 = Vector3.ZERO
var _threat_origin: Vector3 = Vector3.ZERO
var _flee_direction: Vector3 = Vector3.ZERO
var _replan_s: float = 0.0
var _step_back_left_m: float = 0.0
var _facing_yaw: float = 0.0


func _ready() -> void:
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	_home = global_position
	_facing_yaw = rotation.y
	rotation = Vector3.ZERO
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	if look_seed != 0:
		rng.seed = look_seed
	else:
		rng.randomize()
	if look == null:
		look = HumanLook.random_boy(rng) if is_child else HumanLook.random_suspect(rng)
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = CAPSULE_RADIUS * (0.8 if is_child else 1.0)
	shape.height = look.height_m
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, look.height_m * 0.5, 0.0)
	add_child(collision)
	model = HumanModel.new()
	model.name = "Model"
	model.look = look
	add_child(model)
	model.rotation.y = _facing_yaw
	_build_components()


func _build_components() -> void:
	health = HealthComponent.new()
	health.name = "Health"
	health.can_regen = false
	add_child(health)
	threat = ThreatComponent.new()
	threat.name = "Threat"
	add_child(threat)
	perception = PerceptionComponent.new()
	perception.name = "Perception"
	add_child(perception)
	radio_identity = RadioIdentity.new()
	radio_identity.name = "RadioIdentity"
	radio_identity.role = &"civilian" if is_child else &"suspect"
	add_child(radio_identity)
	arrestable = ArrestableComponent.new()
	arrestable.name = "Arrestable"
	arrestable.is_child = is_child
	arrestable.surrender_chance = surrender_chance
	arrestable.body = self
	if not may_flee_on_approach:
		var tuning: ArrestTuning = ArrestTuning.get_default().duplicate() as ArrestTuning
		tuning.flee_on_approach_chance = 0.0
		arrestable.tuning = tuning
	add_child(arrestable)
	arrestable.state_changed.connect(_on_state_changed)
	arrestable.shouted_at.connect(_on_shouted_at)
	arrestable.stepped_back.connect(_on_stepped_back)
	arrestable.arrested.connect(_on_arrested)
	if is_child:
		talk_point = _make_interactable(Interactable.KIND_TALK, "PLAYER_ACTION_TALK", true)
		talk_point.interaction_completed.connect(_on_talked)
	else:
		search_point = _make_interactable(Interactable.KIND_SEARCH, "PLAYER_ACTION_SEARCH", false)
		search_point.interaction_completed.connect(_on_searched)


func _make_interactable(kind: StringName, prompt_key: String, enabled: bool) -> Interactable:
	var item: Interactable = Interactable.new()
	item.name = "Interact_%s" % kind
	item.kind = kind
	item.prompt_key = prompt_key
	item.enabled = enabled
	item.position = Vector3(0.0, 1.0, 0.0)
	add_child(item)
	return item


func _physics_process(delta: float) -> void:
	var horizontal: Vector3 = Vector3.ZERO
	match arrestable.state:
		ArrestableComponent.State.FLEEING:
			horizontal = _flee_velocity(delta)
		ArrestableComponent.State.FREE:
			if _step_back_left_m > 0.0:
				var away: Vector3 = global_position - _threat_origin
				away.y = 0.0
				if away.length() < 0.01:
					away = Vector3.BACK
				horizontal = away.normalized() * STEP_BACK_SPEED
				_step_back_left_m -= STEP_BACK_SPEED * delta
				_face(-away)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	var flat_speed: float = Vector2(velocity.x, velocity.z).length()
	var backwards: bool = _step_back_left_m > 0.0 and arrestable.state == ArrestableComponent.State.FREE
	model.move_speed = -flat_speed if backwards else flat_speed
	model.rotation.y = lerp_angle(model.rotation.y, _facing_yaw, 1.0 - exp(-TURN_RATE * delta))


func _flee_velocity(delta: float) -> Vector3:
	_replan_s -= delta
	if _replan_s <= 0.0 or _flee_direction == Vector3.ZERO:
		_replan_s = FLEE_REPLAN_S
		_flee_direction = _choose_flee_direction()
	_face(_flee_direction)
	return _flee_direction * flee_speed


## Picks the open direction that leads most away from the officer and stays inside the area.
func _choose_flee_direction() -> Vector3:
	var away: Vector3 = global_position - _threat_origin
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	var best: Vector3 = away
	var best_score: float = -INF
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for i: int in FLEE_DIRECTIONS:
		var angle: float = TAU * float(i) / float(FLEE_DIRECTIONS)
		var direction: Vector3 = away.rotated(Vector3.UP, angle)
		var from: Vector3 = global_position + Vector3.UP * 0.9
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from,
				from + direction * FLEE_PROBE_M, Constants.PHYSICS_LAYER_WORLD)
		query.exclude = [get_rid()]
		var open: bool = space.intersect_ray(query).is_empty()
		var score: float = direction.dot(away) * 2.0 + (0.0 if open else -10.0)
		var next: Vector3 = global_position + direction * FLEE_PROBE_M
		if next.distance_to(_home) > flee_area_radius:
			score -= 6.0
		if score > best_score:
			best_score = score
			best = direction
	return best


func _face(direction: Vector3) -> void:
	if direction.length() > 0.01:
		_facing_yaw = atan2(-direction.x, -direction.z)


func _on_shouted_at(origin: Vector3, _kneel: bool) -> void:
	_threat_origin = origin
	if arrestable.state != ArrestableComponent.State.FLEEING:
		_face(origin - global_position)


func _on_stepped_back(away_from: Vector3) -> void:
	_threat_origin = away_from
	_step_back_left_m = arrestable.tuning.kid_step_back_m if arrestable.tuning != null \
			else ArrestTuning.get_default().kid_step_back_m


func _on_state_changed(new_state: int, _old_state: int) -> void:
	match new_state:
		ArrestableComponent.State.FREE, ArrestableComponent.State.FLEEING:
			model.set_pose(HumanModel.Pose.LOCOMOTION)
			_flee_direction = Vector3.ZERO
		ArrestableComponent.State.SURRENDERED:
			model.set_pose(HumanModel.Pose.HANDS_UP)
		ArrestableComponent.State.KNEELING:
			model.set_pose(HumanModel.Pose.KNEEL_HANDS_ON_HEAD)
		ArrestableComponent.State.DOWN:
			model.set_pose(HumanModel.Pose.PRONE)
		ArrestableComponent.State.CUFFED:
			model.set_pose(HumanModel.Pose.KNEEL_CUFFED)


func _on_arrested() -> void:
	if search_point != null:
		search_point.enabled = true
	arrested.emit(self)


func _on_searched(_actor: Node) -> void:
	if search_point != null:
		search_point.enabled = false
	searched.emit(self)


func _on_talked(_actor: Node) -> void:
	talked.emit(self)

class_name Suspect
extends CharacterBody3D
## An AI suspect (stage 1): men only, built from the shared components (HealthComponent,
## ArrestableComponent, ThreatComponent, PerceptionComponent, RadioIdentity, Interactable) and our own
## behaviour tree (core/bt/). On the shout (G) he makes a scored choice (BTUtilitySelector over the
## partE §3.2 surrender score + his config): surrender (hands up, kneel on the second G) / flee on foot /
## flee by car / fight (melee; shoots only when armed and allowed, never with a kid in the line) / hide.
## The player tackles (F), cuffs (hold F), searches (hold E 2 s), escorts (tap E) and puts him in the
## car (E at the rear door). Health 0 = "wounded and out of action": sits, white bandage icon, nothing graphic.
## Thinks on a distance-staggered timer (AILod); far away (abstract) he does no node work.

## The officer who held him from behind let go before he was cuffed (missions decide what a guard does then).
signal let_go_silently(officer: Node3D)
signal decided(suspect: Suspect, choice: StringName)
signal arrested(suspect: Suspect)
signal searched(suspect: Suspect, items: Array)
signal escaped(suspect: Suspect)
signal became_wounded(suspect: Suspect)
signal escort_changed(suspect: Suspect, officer: Node3D)
signal loaded_in_vehicle(suspect: Suspect, vehicle: Node3D)
signal attacked(suspect: Suspect, target: Node3D, damage: float)
signal shot_fired(suspect: Suspect, from: Vector3, to: Vector3, hit: bool)
signal shot_blocked(suspect: Suspect, reason: StringName)
signal entered_getaway_car(suspect: Suspect, vehicle: Node3D)

const GROUP: StringName = &"suspects"
const OFFICERS_GROUP: StringName = &"police_officers"
const PLAYER_GROUP: StringName = &"player"
const SUSPECT_VEHICLES_GROUP: StringName = &"suspect_vehicles"
const POLICE_VEHICLES_GROUP: StringName = &"police_vehicle"
const DOGS_GROUP: StringName = &"police_dogs"

const CHOICE_SURRENDER: StringName = &"surrender"
const CHOICE_FLEE_FOOT: StringName = &"flee_foot"
const CHOICE_FLEE_CAR: StringName = &"flee_car"
const CHOICE_FIGHT: StringName = &"fight"
const CHOICE_HIDE: StringName = &"hide"
const CHOICES: Array[StringName] = [CHOICE_SURRENDER, CHOICE_FLEE_FOOT, CHOICE_FLEE_CAR, CHOICE_FIGHT, CHOICE_HIDE]

const GRAVITY: float = 9.8
const TURN_RATE: float = 8.0
const CAPSULE_RADIUS: float = 0.3
const EXTRA_OFFICER_RADIUS_M: float = 15.0
const DOG_RADIUS_M: float = 10.0
const CORNER_PROBE_M: float = 6.0
const CORNER_OPEN_NEEDED: int = 2
const FLEE_LEG_M: float = 12.0
const FLEE_REPLAN_S: float = 1.2
const ESCORT_SIDE_M: float = 0.75
const ESCORT_BACK_M: float = 0.9
const ESCORT_BREAK_M: float = 6.0
const DOOR_SEARCH_M: float = 9.0
const BANDAGE_HEIGHT_M: float = 2.15
const HAND_UP_FACE_RATE: float = 4.0
const SUPPRESS_COURAGE_LOSS: float = 0.15
## A fighter gives up when suppressing fire has worn his courage below this.
const SUPPRESS_GIVE_UP_COURAGE: float = 0.3
const SUPPRESS_SURRENDER_M: float = 20.0
const SUPPRESS_PRESSURE: float = 45.0
const SEE_M: float = 55.0
const CLOSE_WALK_M: float = 2.6

enum Mode { IDLE, SURRENDERED, KNEELING, DOWN, CUFFED, ESCORTED, IN_VEHICLE, WOUNDED, FLEE_FOOT, TO_CAR,
		DRIVING, FIGHT, HIDE, ESCAPED }

## Complete config (SuspectConfig.build()).
var config: Dictionary = {}
## Mission / radio id.
var suspect_id: StringName = &"suspect"
var mode: Mode = Mode.IDLE
## The utility choice made at the first shout (&"" before).
var choice: StringName = &""
var model: HumanModel
var arrestable: ArrestableComponent
var health: HealthComponent
var threat: ThreatComponent
var perception: PerceptionComponent
var radio_identity: RadioIdentity
var handle: SuspectHandle
var bandage: Sprite3D
## Weapon, cover, morale, hits (actors/criminals/combat/), and - for guards - what he sees and hears.
var combat: SuspectCombat
var awareness: SuspectAwareness = null
var stamina: float = 120.0
var was_searched: bool = false
var escort_officer: Node3D = null
var vehicle: Node3D = null
## Optional world hook: func(from: Vector3, threat: Vector3) -> Vector3 (a sidewalk / street point to run to).
var flee_point_provider: Callable = Callable()
## He knows his way out (a mission's route): a narrow door on it is no dead end, he does not feel cornered.
var knows_his_way: bool = false
## Optional: what he does while nobody bothers him (a guard's round, MissionStage): func(think_delta: float) -> void;
## it moves him with set_desired_velocity() and face().
var idle_behaviour: Callable = Callable()
## Brain.
var runner: BTRunner
var decision: BTUtilitySelector
var lod: AILod
var steering: AISteering = AISteering.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Shots that were not fired because a kid was in the line (tests and the hand-off read it).
var shots_blocked_by_kid: int = 0
## Times the police kept his head down (suppress()).
var suppressed_count: int = 0
## Tests: when true, _physics_process does nothing and the test calls step(delta) itself
## (the components' own physics processing is switched off too).
var manual_step: bool = false
## Held from behind by an officer (silent takedown): does nothing meanwhile.
var held_silently: bool = false

var _desired_velocity: Vector3 = Vector3.ZERO
var _facing_yaw: float = 0.0
var _threat_origin: Vector3 = Vector3.ZERO
var _flee_replan_s: float = 0.0
var _escape_timer_s: float = 0.0
var _alone_timer_s: float = 0.0
var _alone_checked: bool = false
var _attack_cooldown_s: float = 0.0
var _hide_spot: Vector3 = Vector3.ZERO
var _has_hide_spot: bool = false
var _hide_timer_s: float = 0.0
var _driver: GetawayDriver = null
var _door: RearDoorPoint = null
var _shouts_heard: int = 0
var _player_cache: Node3D = null
var _strike_pose_s: float = 0.0
var _home: Vector3 = Vector3.ZERO


## Applies a config before _ready (ActorFactory does this). See SuspectConfig for the keys.
func setup(new_config: Dictionary) -> void:
	config = SuspectConfig.build(new_config)
	suspect_id = config["id"] as StringName
	if config.get("position") is Vector3:
		position = config["position"] as Vector3
	rotation.y = float(config.get("yaw", 0.0))


func _ready() -> void:
	if config.is_empty():
		setup({})
	add_to_group(GROUP)
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	_facing_yaw = rotation.y
	rotation = Vector3.ZERO
	_home = global_position
	stamina = float(config["stamina"])
	var seed_value: int = int(config["look_seed"])
	if seed_value == 0:
		# Keep the drawn seed: the booking photo, the cell and the interrogation show the same man.
		rng.randomize()
		seed_value = rng.randi_range(1, 999999)
		config["look_seed"] = seed_value
	rng.seed = seed_value
	lod = AILod.new(rng.randf() * Constants.AI_NEAR_TICK_S)
	_build_body()
	_build_components()
	_build_brain()
	_build_combat()


func _build_combat() -> void:
	combat = SuspectCombat.new()
	combat.name = "Combat"
	combat.setup(self)
	add_child(combat)
	if bool(config["guard"]):
		awareness = SuspectAwareness.new()
		awareness.name = "Awareness"
		awareness.setup(self)
		add_child(awareness)


func _build_body() -> void:
	var look: HumanLook = config["look"] as HumanLook if config.get("look") is HumanLook else HumanLook.random_suspect(rng)
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = CAPSULE_RADIUS
	shape.height = look.height_m
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, look.height_m * 0.5, 0.0)
	add_child(collision)
	KerbWalk.allow(self, CAPSULE_RADIUS)
	model = HumanModel.new()
	model.name = "Model"
	model.look = look
	add_child(model)
	model.rotation.y = _facing_yaw
	bandage = Sprite3D.new()
	bandage.name = "Bandage"
	bandage.texture = BandageIcon.get_texture()
	bandage.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bandage.pixel_size = 0.012
	bandage.no_depth_test = false
	bandage.shaded = false
	bandage.position = Vector3(0.0, BANDAGE_HEIGHT_M, 0.0)
	bandage.visible = false
	add_child(bandage)


func _build_components() -> void:
	health = HealthComponent.new()
	health.name = "Health"
	health.can_regen = false
	add_child(health)
	health.wounded.connect(_on_wounded)
	threat = ThreatComponent.new()
	threat.name = "Threat"
	threat.has_weapon = bool(config["armed"])
	threat.severe_crime = bool(config["severe_crime"])
	threat.professional = bool(config["professional"])
	add_child(threat)
	perception = PerceptionComponent.new()
	perception.name = "Perception"
	perception.body = self
	add_child(perception)
	radio_identity = RadioIdentity.new()
	radio_identity.name = "RadioIdentity"
	radio_identity.unit_id = suspect_id
	radio_identity.name_key = "RADIO_NAME_SUSPECT"
	radio_identity.role = &"suspect"
	add_child(radio_identity)
	arrestable = ArrestableComponent.new()
	arrestable.name = "Arrestable"
	arrestable.body = self
	# Optional hook in ArrestableComponent: the utility choice decides the first shout. Set by name, so the
	# suspect still compiles with a component that lacks the hook (it then decides by itself).
	if arrestable.get(&"surrender_decider") is Callable:
		arrestable.set(&"surrender_decider", _decide_on_shout)
	else:
		push_warning("Suspect: ArrestableComponent has no surrender_decider; the component decides the shout")
	add_child(arrestable)
	arrestable.state_changed.connect(_on_state_changed)
	arrestable.shouted_at.connect(_on_shouted_at)
	arrestable.arrested.connect(_on_arrested)
	handle = SuspectHandle.new()
	handle.name = "Handle"
	handle.kind = Interactable.KIND_SEARCH
	handle.prompt_key = "AI_PROMPT_SEARCH_ESCORT"
	handle.enabled = false
	handle.position = Vector3(0.0, 1.0, 0.0)
	add_child(handle)
	handle.tapped.connect(_on_handle_tapped)
	handle.interaction_completed.connect(_on_handle_completed)


# --- brain ----------------------------------------------------------------------------------------

func _build_brain() -> void:
	var root: BTSelector = BTSelector.new("suspect")
	root.add(_state_branch("escaped", func(_bb: BTBlackboard) -> bool: return mode == Mode.ESCAPED, _act_stand_still))
	root.add(_state_branch("in_vehicle", func(_bb: BTBlackboard) -> bool: return mode == Mode.IN_VEHICLE or mode == Mode.DRIVING, _act_ride))
	root.add(_state_branch("cuffed", func(_bb: BTBlackboard) -> bool: return arrestable.state == ArrestableComponent.State.CUFFED, _act_cuffed))
	root.add(_state_branch("wounded", func(_bb: BTBlackboard) -> bool: return health.is_wounded, _act_wounded))
	root.add(_state_branch("down", func(_bb: BTBlackboard) -> bool: return arrestable.state == ArrestableComponent.State.DOWN, _act_stand_still))
	root.add(_state_branch("kneeling", func(_bb: BTBlackboard) -> bool: return arrestable.state == ArrestableComponent.State.KNEELING, _act_kneeling))
	root.add(_state_branch("hands_up", func(_bb: BTBlackboard) -> bool: return arrestable.state == ArrestableComponent.State.SURRENDERED, _act_hands_up))
	var respond: BTSelector = BTSelector.new("respond")
	respond.add(_state_branch("car", func(_bb: BTBlackboard) -> bool: return mode == Mode.TO_CAR, _act_to_car))
	respond.add(_state_branch("hide", func(_bb: BTBlackboard) -> bool: return mode == Mode.HIDE, _act_hide))
	respond.add(_state_branch("fight", func(_bb: BTBlackboard) -> bool: return mode == Mode.FIGHT, _act_fight))
	respond.add(BTAction.new(_act_flee_foot, "flee_foot"))
	root.add(_state_branch("respond", func(_bb: BTBlackboard) -> bool: return arrestable.state == ArrestableComponent.State.FLEEING, respond))
	root.add(BTAction.new(_act_idle, "idle"))
	runner = BTRunner.new(root)
	decision = BTUtilitySelector.new("decide")
	decision.add_scored(_choose(CHOICE_SURRENDER), _score_surrender)
	decision.add_scored(_choose(CHOICE_FLEE_FOOT), _score_flee_foot)
	decision.add_scored(_choose(CHOICE_FLEE_CAR), _score_flee_car)
	decision.add_scored(_choose(CHOICE_FIGHT), _score_fight)
	decision.add_scored(_choose(CHOICE_HIDE), _score_hide)


func _state_branch(branch_name: String, check: Callable, work: Variant) -> BTSequence:
	var seq: BTSequence = BTSequence.new(branch_name, true)
	seq.add(BTCondition.new(check, branch_name + "?"))
	if work is BTNode:
		seq.add(work as BTNode)
	else:
		seq.add(BTAction.new(work as Callable, branch_name))
	return seq


func _choose(choice_id: StringName) -> BTAction:
	return BTAction.new(func(bb: BTBlackboard, _d: float) -> int:
		bb.set_value(&"choice", choice_id)
		return BTNode.Status.SUCCESS, String(choice_id))


func _physics_process(delta: float) -> void:
	if not manual_step:
		step(delta)


## Switches simulated stepping on or off (tests).
func set_manual_step(on: bool) -> void:
	manual_step = on
	arrestable.set_physics_process(not on)
	health.set_physics_process(not on)
	perception.set_physics_process(not on)


## One frame of the suspect: LOD think, escape check, visuals, movement (and, in manual mode, the
## components' timers).
func step(delta: float) -> void:
	if manual_step:
		arrestable.tick(delta)
		health.tick(delta)
	if mode == Mode.ESCAPED:
		return
	combat.update_pose()
	_strike_pose_s = maxf(0.0, _strike_pose_s - delta)
	var distance: float = global_position.distance_to(_focus_position())
	if lod.update(delta, AILod.with_scene(distance, global_position)):
		think(lod.take_think_delta())
	_update_escape(delta, distance)
	_apply_visual_lod()
	_move(delta)


## One think of the brain (the LOD timer calls it; tests call it with simulated time).
func think(think_delta: float) -> void:
	_attack_cooldown_s = maxf(0.0, _attack_cooldown_s - think_delta)
	runner.blackboard.set_value(&"think_delta", think_delta)
	if held_silently:
		_desired_velocity = Vector3.ZERO
		return
	if mode != Mode.FIGHT and mode != Mode.IDLE:
		combat.think_other(think_delta)
	runner.tick(think_delta)


# --- decision at the shout (utility) ----------------------------------------------------------------

## Gathers the facts of this moment into the blackboard and returns the partE §3.2 score.
func gather_facts(origin: Vector3) -> int:
	var bb: BTBlackboard = runner.blackboard
	_threat_origin = origin
	var extra: int = _count_officers_near(EXTRA_OFFICER_RADIUS_M)
	var dog: bool = _any_in_group_near(DOGS_GROUP, DOG_RADIUS_M)
	var cornered: bool = is_cornered(origin)
	var dark: bool = bool(config.get("dark_alley", false)) and _is_night()
	vehicle = _find_getaway_car()
	threat.vehicle_nearby = vehicle != null
	threat.is_hurt = health.health < health.max_health
	var aimed: bool = bool(config.get("aimed_at", false)) or _player_aims_at_me()
	var score: int = threat.compute_surrender_score(aimed, extra, dog, cornered, dark) + 5 * mini(_shouts_heard, 3)
	_has_hide_spot = find_hide_spot(origin)
	bb.set_value(&"score", score)
	bb.set_value(&"can_flee", not cornered)
	bb.set_value(&"has_car", vehicle != null)
	bb.set_value(&"has_hide", _has_hide_spot)
	return score


## Runs the utility choice for a shout from [param origin]; returns the chosen id.
func decide(origin: Vector3) -> StringName:
	gather_facts(origin)
	var forced: StringName = StringName(str(config.get("choice", "")))
	if CHOICES.has(forced) and not (forced == CHOICE_FLEE_CAR and vehicle == null) and not (forced == CHOICE_HIDE and not _has_hide_spot):
		# A mission decided what he does (SuspectConfig key "choice").
		choice = forced
	else:
		var sub: BTRunner = BTRunner.new(decision, runner.blackboard)
		sub.tick(0.0)
		choice = runner.blackboard.get_string_name(&"choice", CHOICE_FLEE_FOOT)
	decided.emit(self, choice)
	return choice


func _decide_on_shout() -> bool:
	var picked: StringName = decide(_threat_origin)
	if picked == CHOICE_SURRENDER:
		return true
	match picked:
		CHOICE_FLEE_CAR:
			mode = Mode.TO_CAR
		CHOICE_FIGHT:
			mode = Mode.FIGHT
			combat.on_fight_started()
		CHOICE_HIDE:
			mode = Mode.HIDE
			_hide_timer_s = 0.0
		_:
			mode = Mode.FLEE_FOOT
	return false


func _score_surrender(bb: BTBlackboard) -> float:
	var score: int = bb.get_int(&"score")
	if config["archetype"] == &"boss" and not bool(bb.get_bool(&"tried_flee")) and bb.get_bool(&"can_flee"):
		return -INF
	if score >= threat.surrender_threshold:
		return 1.0 + float(score - threat.surrender_threshold) / 100.0
	if score >= threat.flee_threshold and not bb.get_bool(&"can_flee"):
		return 0.95
	if not bb.get_bool(&"can_flee") and not bool(config["armed"]):
		return 0.9
	return 0.1


func _score_flee_foot(bb: BTBlackboard) -> float:
	if not bb.get_bool(&"can_flee") or bb.get_int(&"score") >= threat.surrender_threshold:
		return -INF
	var courage: float = float(config["courage"])
	return 0.6 + (1.0 - courage) * 0.1 + (0.2 if config["preferred_flight"] == &"foot" else 0.0)


func _score_flee_car(bb: BTBlackboard) -> float:
	if not bb.get_bool(&"has_car") or bb.get_int(&"score") >= threat.surrender_threshold:
		return -INF
	return 0.72 + (0.3 if config["preferred_flight"] == &"car" else 0.0)


func _score_hide(bb: BTBlackboard) -> float:
	if not bb.get_bool(&"has_hide") or bb.get_int(&"score") >= threat.surrender_threshold:
		return -INF
	var courage: float = float(config["courage"])
	return 0.45 + (0.35 if config["preferred_flight"] == &"hide" else 0.0) + (1.0 - courage) * 0.1


func _score_fight(bb: BTBlackboard) -> float:
	var armed: bool = bool(config["armed"])
	var courage: float = float(config["courage"])
	if bb.get_int(&"score") >= threat.flee_threshold or not (armed or courage >= 0.75):
		return -INF
	return 0.5 + courage * 0.5 + (0.2 if armed and bool(config["may_shoot"]) else 0.0)


# --- behaviours (BT actions) -----------------------------------------------------------------------

func _act_idle(_bb: BTBlackboard, delta: float) -> int:
	if idle_behaviour.is_valid():
		idle_behaviour.call(delta)
		return BTNode.Status.RUNNING
	_desired_velocity = Vector3.ZERO
	model.crouching = false
	combat.think_idle(delta)
	if mode == Mode.IDLE and awareness != null:
		awareness.think(delta)
	return BTNode.Status.RUNNING


func _act_stand_still(_bb: BTBlackboard, _delta: float) -> int:
	_desired_velocity = Vector3.ZERO
	return BTNode.Status.RUNNING


func _act_hands_up(_bb: BTBlackboard, delta: float) -> int:
	_desired_velocity = Vector3.ZERO
	var officer: Node3D = _nearest_officer()
	if officer != null:
		_face(officer.global_position - global_position)
		arrestable.notify_officer_approach(_flat_distance(officer.global_position, global_position))
	_update_left_alone(delta)
	return BTNode.Status.RUNNING


func _act_kneeling(_bb: BTBlackboard, delta: float) -> int:
	_desired_velocity = Vector3.ZERO
	_update_left_alone(delta)
	return BTNode.Status.RUNNING


func _act_wounded(_bb: BTBlackboard, _delta: float) -> int:
	_desired_velocity = Vector3.ZERO
	return BTNode.Status.RUNNING


func _act_ride(_bb: BTBlackboard, _delta: float) -> int:
	_desired_velocity = Vector3.ZERO
	if vehicle != null and is_instance_valid(vehicle):
		global_position = vehicle.global_position
	return BTNode.Status.RUNNING


func _act_cuffed(_bb: BTBlackboard, _delta: float) -> int:
	if escort_officer == null or not is_instance_valid(escort_officer):
		_desired_velocity = Vector3.ZERO
		return BTNode.Status.RUNNING
	var officer_pos: Vector3 = escort_officer.global_position
	if _flat_distance(officer_pos, global_position) > ESCORT_BREAK_M:
		stop_escort()
		return BTNode.Status.RUNNING
	var facing: Vector3 = _officer_facing(escort_officer)
	var right: Vector3 = facing.cross(Vector3.UP).normalized()
	var spot: Vector3 = officer_pos + right * ESCORT_SIDE_M - facing * ESCORT_BACK_M
	var to_spot: Vector3 = spot - global_position
	to_spot.y = 0.0
	if to_spot.length() > 0.3:
		var speed: float = minf(float(config["escort_speed"]) * (1.0 + to_spot.length() * 0.4), 3.2)
		_desired_velocity = to_spot.normalized() * speed
	else:
		_desired_velocity = Vector3.ZERO
	_face(facing)
	_update_door_hint(officer_pos)
	return BTNode.Status.RUNNING


func _act_flee_foot(bb: BTBlackboard, delta: float) -> int:
	if mode != Mode.FLEE_FOOT:
		mode = Mode.FLEE_FOOT
	bb.set_value(&"tried_flee", true)
	_flee_replan_s -= delta
	if _flee_replan_s <= 0.0 or steering.is_arrived(global_position, 1.5):
		_flee_replan_s = FLEE_REPLAN_S
		steering.set_goal(self, choose_flee_point())
	var speed: float = float(config["flee_speed"]) * combat.speed_factor() * DifficultyRules.runner_speed()
	combat.tried_escape = true
	_drain_stamina(delta)
	if stamina < float(config["tired_stamina"]):
		speed *= float(config["tired_speed_factor"])
	_desired_velocity = steering.desired_velocity(self, speed, delta, [get_rid()])
	if _desired_velocity.length() > 0.1:
		_face(_desired_velocity)
	return BTNode.Status.RUNNING


func _act_to_car(bb: BTBlackboard, delta: float) -> int:
	bb.set_value(&"tried_flee", true)
	if vehicle == null or not is_instance_valid(vehicle):
		mode = Mode.FLEE_FOOT
		return BTNode.Status.FAILURE
	var door: Vector3 = get_car_door_point(vehicle)
	if _flat_distance(door, global_position) < 1.3:
		_enter_getaway_car()
		return BTNode.Status.RUNNING
	if steering.waypoints.is_empty() or _flat_distance(steering.waypoints[steering.waypoints.size() - 1], door) > 1.0:
		steering.set_goal(self, door)
	_drain_stamina(delta)
	combat.tried_escape = true
	_desired_velocity = steering.desired_velocity(self, float(config["flee_speed"]) * combat.speed_factor(), delta, [get_rid()])
	if _desired_velocity.length() > 0.1:
		_face(_desired_velocity)
	return BTNode.Status.RUNNING


func _act_hide(bb: BTBlackboard, delta: float) -> int:
	bb.set_value(&"tried_flee", true)
	if not _has_hide_spot:
		mode = Mode.FLEE_FOOT
		return BTNode.Status.FAILURE
	var officer: Node3D = _nearest_officer()
	if officer != null:
		var close: bool = _flat_distance(officer.global_position, global_position) <= float(config["hide_found_m"])
		if close or (_flat_distance(_hide_spot, global_position) < 1.0 and _officer_sees_me(officer)):
			model.crouching = false
			mode = Mode.FLEE_FOOT
			_threat_origin = officer.global_position
			return BTNode.Status.FAILURE
	if _flat_distance(_hide_spot, global_position) > 0.8:
		if steering.waypoints.is_empty():
			steering.set_goal(self, _hide_spot)
		_desired_velocity = steering.desired_velocity(self, float(config["flee_speed"]) * 0.85 * combat.speed_factor(), delta, [get_rid()])
		if _desired_velocity.length() > 0.1:
			_face(_desired_velocity)
		return BTNode.Status.RUNNING
	_desired_velocity = Vector3.ZERO
	model.crouching = true
	_face(_threat_origin - global_position)
	_hide_timer_s += delta
	if _hide_timer_s >= float(config["hide_wait_s"]):
		model.crouching = false
		mode = Mode.FLEE_FOOT
		return BTNode.Status.FAILURE
	return BTNode.Status.RUNNING


func _act_fight(bb: BTBlackboard, delta: float) -> int:
	if combat.can_shoot():
		combat.think_fight(delta)
		return BTNode.Status.RUNNING
	combat.think_other(delta)
	if combat.speed_factor() <= 0.0:
		_desired_velocity = Vector3.ZERO
		return BTNode.Status.RUNNING
	bb.set_value(&"tried_flee", true)
	if health.get_ratio() < float(config["fight_give_up_health"]):
		mode = Mode.FLEE_FOOT
		return BTNode.Status.FAILURE
	var target: Node3D = _nearest_officer()
	if target == null:
		_desired_velocity = Vector3.ZERO
		return BTNode.Status.RUNNING
	var to_target: Vector3 = target.global_position - global_position
	to_target.y = 0.0
	var distance: float = to_target.length()
	_face(to_target)
	if distance > float(config["melee_range_m"]):
		steering.set_goal(self, target.global_position)
		_desired_velocity = steering.desired_velocity(self, float(config["flee_speed"]) * 0.8, delta, [get_rid()])
		return BTNode.Status.RUNNING
	_desired_velocity = Vector3.ZERO
	if _attack_cooldown_s <= 0.0:
		_attack_cooldown_s = float(config["melee_interval_s"])
		_strike(target)
	return BTNode.Status.RUNNING


# --- actions on others --------------------------------------------------------------------------

## Fires one shot at [param target] if allowed: armed, may_shoot, on his feet, and nobody who is not part of it in
## the line of fire: no kid ever (KidSafety), no passer-by, no no-shooting zone (LineOfFire). Returns true when a
## shot was fired.
func try_shoot(target: Node3D) -> bool:
	if not combat.can_shoot() or target == null or health.is_wounded or PlayerGear.has_given_up(self):
		return false
	var result: Dictionary = combat.fire_round(target)
	if not bool(result["fired"]):
		var reason: StringName = result["reason"] as StringName
		if reason == &"kid_in_line":
			shots_blocked_by_kid += 1
		shot_blocked.emit(self, reason)
		return false
	shot_fired.emit(self, result["from"] as Vector3, result["to"] as Vector3, bool(result["hit"]))
	return true


func _strike(target: Node3D) -> void:
	_strike_pose_s = 0.35
	var damage: float = float(config["melee_damage"])
	_damage(target, damage)
	attacked.emit(self, target, damage)


func _damage(target: Node3D, amount: float) -> void:
	if target.has_method("take_hit"):
		target.call("take_hit", amount, self)
		return
	var target_health: HealthComponent = target.get("health") as HealthComponent
	if target_health != null:
		target_health.take_damage(amount)


## Suppressing fire from the police (no damage): every time his courage drops; after enough of it a
## fighter gives up – surrenders when officers are close, otherwise runs.
func suppress() -> void:
	suppressed_count += 1
	combat.add_suppression(SUPPRESS_PRESSURE)
	config["courage"] = maxf(0.0, float(config["courage"]) - SUPPRESS_COURAGE_LOSS)
	if mode != Mode.FIGHT or float(config["courage"]) >= SUPPRESS_GIVE_UP_COURAGE or config["archetype"] == &"boss":
		return
	var officer: Node3D = _nearest_officer()
	if officer != null and _flat_distance(officer.global_position, global_position) <= SUPPRESS_SURRENDER_M:
		mode = Mode.SURRENDERED
		arrestable.force_state(ArrestableComponent.State.SURRENDERED)
	else:
		mode = Mode.FLEE_FOOT


## Damage from a fight (at 0 he is "wounded and out of action", nothing graphic).
func take_hit(amount: float, _source: Node = null) -> void:
	health.take_damage(amount)


# --- fighting: what the combat component and the officers' gear call -------------------------------------------

## A round reached him (HitInfo: zone, damage, rubber or not).
func take_weapon_hit(info: HitInfo) -> void:
	combat.take_weapon_hit(info)


## Taser, spray, rubber round, stun, dog: down for [param seconds] without a wound.
func incapacitate(seconds: float, cause: StringName, by: Node3D = null) -> void:
	combat.incapacitate(seconds, cause, by)


func take_baton_hit(by: Node3D, hits_to_stop: int, stun_s: float) -> void:
	combat.take_baton_hit(by, hits_to_stop, stun_s)


## Rounds that pass close keep his head down (0..100).
func add_suppression(amount: float) -> void:
	combat.add_suppression(amount)


func on_grenade(kind: StringName, stun_s: float, morale: int) -> void:
	combat.on_grenade(kind, stun_s, morale)


func on_breach() -> void:
	combat.on_breach()


func blind(seconds: float) -> void:
	combat.blind(seconds)


## True while he stands against the police with a gun in his hand.
func is_armed_threat() -> bool:
	return combat.is_armed_threat()


## True for a guard (or an armed man) who has not noticed the police: the silent takedown works on him.
func is_unaware() -> bool:
	if mode != Mode.IDLE or arrestable.state != ArrestableComponent.State.FREE or health.is_wounded:
		return false
	if awareness != null:
		return not awareness.is_alarmed()
	return bool(config["armed"])


## The officer holds him from behind (F held); false = let go before he was cuffed: he noticed.
func hold_silently(on: bool) -> void:
	held_silently = on
	_desired_velocity = Vector3.ZERO
	if not on and arrestable.state == ArrestableComponent.State.FREE:
		if idle_behaviour.is_valid():
			# A mission's guard has a head of his own (GuardBehaviour): he turns round to look, no fight by itself.
			let_go_silently.emit(_nearest_officer())
		elif awareness != null:
			awareness.raise_alarm(_nearest_officer())
		else:
			combat.begin(_nearest_officer())


## The silent takedown is done: on the ground, tied, out of it until the end (partE §1.9). No blow, no wound.
func finish_silent_takedown(by: Node3D) -> void:
	held_silently = false
	combat.last_cause = &"silent"
	arrestable.force_state(ArrestableComponent.State.CUFFED)
	arrestable.arrested.emit()
	CombatBus.get_bus().suspect_neutralized.emit(self, &"silent", true)
	_report(&"neutralized")
	if by != null:
		_face(by.global_position - global_position)


## Fights again / runs / ... from the combat component: sets the mode with the arrest state that goes with it.
func enter_mode(new_mode: Mode) -> void:
	if health.is_wounded or arrestable.is_arrested():
		return
	mode = new_mode
	arrestable.force_state(ArrestableComponent.State.FLEEING)
	mode = new_mode
	model.set_pose(_pose_for_state())
	if new_mode == Mode.FIGHT:
		combat.on_fight_started()


## Hands up now (morale, suppression, the player's "don't shoot").
func enter_surrender() -> void:
	mode = Mode.SURRENDERED
	arrestable.force_state(ArrestableComponent.State.SURRENDERED)


## Leaves the fight: to his car when it is near, else on foot.
func start_escape() -> void:
	vehicle = _find_getaway_car() if not combat.limps else null
	enter_mode(Mode.TO_CAR if vehicle != null else Mode.FLEE_FOOT)


func has_tried_to_flee() -> bool:
	return runner.blackboard.get_bool(&"tried_flee") if runner != null else false


func set_threat_origin(origin: Vector3) -> void:
	_threat_origin = origin


func get_threat_origin() -> Vector3:
	return _threat_origin


func face_point(point: Vector3) -> void:
	_face(point - global_position)


func stop_walking() -> void:
	_desired_velocity = Vector3.ZERO


## Walks toward [param point] for this think (the last steps straight, close to the things he hides behind).
func walk_to(point: Vector3, speed: float, delta: float) -> void:
	var to_point: Vector3 = point - global_position
	to_point.y = 0.0
	if to_point.length() < CLOSE_WALK_M and CoverFinder.is_straight_way(get_world_3d().direct_space_state, global_position, point, [get_rid()]):
		_desired_velocity = to_point.normalized() * minf(speed, to_point.length() / maxf(delta, 0.03))
		_face(to_point)
		return
	if steering.waypoints.is_empty() or _flat_distance(steering.waypoints[steering.waypoints.size() - 1], point) > 0.5:
		steering.set_goal(self, point)
	_desired_velocity = steering.desired_velocity(self, speed, delta, [get_rid()])
	if _desired_velocity.length() > 0.1:
		_face(_desired_velocity)


## Clear view (walls, cars, smoke) from his eyes to [param point].
func can_see_point(point: Vector3) -> bool:
	if not is_inside_tree() or global_position.distance_to(point) > SEE_M:
		return false
	return Ballistics.has_line(get_world_3d().direct_space_state, global_position + Vector3.UP * 1.5, point, [get_rid()], true)


func is_dog_near() -> bool:
	return _any_in_group_near(DOGS_GROUP, DOG_RADIUS_M * 1.5)


func _player_aims_at_me() -> bool:
	var officer: PlayerController = _get_player() as PlayerController
	return officer != null and officer.gear != null and officer.gear.aiming and officer.gear.aim_target == self


# --- escort, search, car ----------------------------------------------------------------------------

## The officer takes the cuffed suspect by the arm (tap E). Returns true when escorting.
func start_escort(officer: Node3D) -> bool:
	if arrestable.state != ArrestableComponent.State.CUFFED or mode == Mode.IN_VEHICLE or officer == null:
		return false
	escort_officer = officer
	mode = Mode.ESCORTED
	handle.enabled = false
	model.set_pose(HumanModel.Pose.STAND_CUFFED)
	escort_changed.emit(self, officer)
	return true


## Lets go of the arm (the suspect stands cuffed where he is).
func stop_escort() -> void:
	if escort_officer == null:
		return
	escort_officer = null
	if _door != null and is_instance_valid(_door):
		_door.set_escort_active(false)
		if _door.interaction_completed.is_connected(_on_door_used):
			_door.interaction_completed.disconnect(_on_door_used)
	_door = null
	if mode == Mode.ESCORTED:
		mode = Mode.CUFFED
		handle.enabled = true
	escort_changed.emit(self, null)


## Puts the cuffed suspect into [param car] (rear door). False when the car is full.
func load_into(car: Node3D) -> bool:
	if arrestable.state != ArrestableComponent.State.CUFFED or car == null:
		return false
	var door: RearDoorPoint = RearDoorPoint.ensure(car)
	if not door.add_prisoner(self):
		return false
	stop_escort()
	vehicle = car
	mode = Mode.IN_VEHICLE
	handle.enabled = false
	visible = false
	collision_layer = 0
	collision_mask = 0
	global_position = car.global_position
	loaded_in_vehicle.emit(self, car)
	_report(&"loaded")
	return true


## Takes him out of the car at [param at] (booking at the station).
func unload_from_vehicle(at: Vector3) -> void:
	if mode != Mode.IN_VEHICLE:
		return
	if vehicle != null and is_instance_valid(vehicle):
		RearDoorPoint.ensure(vehicle).remove_prisoner(self)
	vehicle = null
	mode = Mode.CUFFED
	visible = true
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	global_position = at
	model.set_pose(HumanModel.Pose.STAND_CUFFED)


## The search (hold E 2 s) finished: emits [signal searched] with the config items.
func complete_search() -> Array:
	was_searched = true
	handle.hold_seconds = 0.0
	handle.prompt_key = "AI_PROMPT_ESCORT"
	var items: Array = (config["items"] as Array).duplicate()
	for item: Variant in items:
		_report(&"collected", StringName(str(item)))
	searched.emit(self, items)
	return items


## Where a getaway car is entered (driver door, left side of a +Z-forward car).
static func get_car_door_point(car: Node3D) -> Vector3:
	return car.global_transform * Vector3(1.4, 0.0, 0.4)


## Gets into [param car] at once and drives off (a scene that starts with the car already running).
func enter_getaway_car(car: Node3D) -> void:
	if car == null or mode == Mode.DRIVING or arrestable.is_arrested():
		return
	vehicle = car
	_enter_getaway_car()


func _enter_getaway_car() -> void:
	mode = Mode.DRIVING
	visible = false
	collision_layer = 0
	collision_mask = 0
	_desired_velocity = Vector3.ZERO
	if vehicle is DrivableVehicle and _start_car_chase(vehicle as DrivableVehicle):
		entered_getaway_car.emit(self, vehicle)
		return
	# He got out and in again: the driver of the first ride goes, everybody finds the new one by its name.
	var before: Node = vehicle.get_node_or_null("GetawayDriver")
	if before != null:
		vehicle.remove_child(before)
		before.queue_free()
	_driver = GetawayDriver.new()
	_driver.name = "GetawayDriver"
	vehicle.add_child(_driver)
	var route: Array[Vector3] = []
	if config.get("route") is Array:
		for point: Variant in config["route"] as Array:
			if point is Vector3:
				route.append(point as Vector3)
	_driver.start(vehicle, route)
	_driver.stopped.connect(_on_car_stopped)
	entered_getaway_car.emit(self, vehicle)


## A real car: he drives it himself and the chase director runs the chase. False when there is none.
func _start_car_chase(car: DrivableVehicle) -> bool:
	var chase: ChaseDirector = ChaseDirector.find(get_tree())
	if chase == null or chase.is_active():
		return false
	car.seat_person(self, VehicleModel.Who.CRIMINAL, false, 0)
	return chase.start(car, {"kind": StringName(str(config.get("car_kind", CriminalCars.STOLEN))),
			"mission": bool(config.get("report_to_mission", true))})


## The car stopped (chase over): he gets out at [param at], hands up when he [param gives_up], else he runs.
func leave_car(at: Vector3, gives_up: bool) -> void:
	if vehicle is DrivableVehicle:
		(vehicle as DrivableVehicle).release_person(self)
	visible = true
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	global_position = at
	if gives_up:
		mode = Mode.SURRENDERED
		arrestable.force_state(ArrestableComponent.State.SURRENDERED)
		return
	mode = Mode.FLEE_FOOT
	arrestable.force_state(ArrestableComponent.State.FLEEING)
	var officer: Node3D = _nearest_officer()
	if officer != null:
		_threat_origin = officer.global_position


## Police stand at his car after it stopped (end of the road, out of fuel, rammed): he gets out, hands up or running.
func get_out_of_car() -> void:
	var driver: GetawayDriver = vehicle.get_node_or_null("GetawayDriver") as GetawayDriver if vehicle != null and is_instance_valid(vehicle) else null
	if driver != null and driver.active:
		driver.force_stop()
	if mode == Mode.DRIVING:
		_on_car_stopped(&"blocked")


## He sits at the wheel of [param car] already and drives off now (missions).
func drive_off_in(car: Node3D) -> void:
	if car == null or not is_at_large() or mode == Mode.DRIVING:
		return
	vehicle = car
	choice = CHOICE_FLEE_CAR
	mode = Mode.TO_CAR
	arrestable.force_state(ArrestableComponent.State.FLEEING)
	_enter_getaway_car()


## The driver of his getaway car (null when he does not drive).
func get_driver() -> GetawayDriver:
	return _driver if _driver != null and is_instance_valid(_driver) else null


func _on_car_stopped(reason: StringName) -> void:
	if reason != &"blocked" or mode != Mode.DRIVING:
		return
	visible = true
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	global_position = get_car_door_point(vehicle)
	var officer: Node3D = _nearest_officer()
	var near: bool = officer != null and _flat_distance(officer.global_position, global_position) < 6.0
	var after_car: StringName = StringName(str(config.get("choice_after_car", "")))
	if (near and float(config["courage"]) < 0.6 and after_car != CHOICE_FLEE_FOOT) or after_car == CHOICE_SURRENDER:
		mode = Mode.SURRENDERED
		arrestable.force_state(ArrestableComponent.State.SURRENDERED)
	else:
		mode = Mode.FLEE_FOOT
		if officer != null:
			_threat_origin = officer.global_position


# --- queries ----------------------------------------------------------------------------------------

## True when fewer than two directions away from the officer are open for CORNER_PROBE_M.
func is_cornered(from_origin: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var away: Vector3 = global_position - from_origin
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	var open: int = 0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for i: int in 8:
		var direction: Vector3 = away.rotated(Vector3.UP, TAU * float(i) / 8.0)
		if direction.dot(away) < -0.2:
			continue
		var from: Vector3 = global_position + Vector3.UP * 0.9
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + direction * CORNER_PROBE_M,
				Constants.PHYSICS_LAYER_WORLD)
		query.exclude = [get_rid()]
		if space.intersect_ray(query).is_empty():
			open += 1
	return open < CORNER_OPEN_NEEDED


## Looks for a spot hidden from [param from_origin] (world geometry between) within 13 m.
## Stores it and returns true when found.
func find_hide_spot(from_origin: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var eye: Vector3 = from_origin + Vector3.UP * 1.6
	var best_score: float = -INF
	var found: bool = false
	for radius: float in [4.0, 7.0, 10.0, 13.0]:
		for i: int in 12:
			var direction: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 12.0)
			var candidate: Vector3 = global_position + direction * radius
			candidate.y = global_position.y
			var hidden: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, candidate + Vector3.UP * 0.7,
					Constants.PHYSICS_LAYER_WORLD)
			if space.intersect_ray(hidden).is_empty():
				continue
			var inside: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
			inside.position = candidate + Vector3.UP * 0.5
			inside.collision_mask = Constants.PHYSICS_LAYER_WORLD
			if not space.intersect_point(inside, 1).is_empty():
				continue
			var score: float = candidate.distance_to(from_origin) * 0.4 - radius * 0.5
			if score > best_score:
				best_score = score
				_hide_spot = candidate
				found = true
	return found


## The next point to run to: the world's provider (sidewalks) or the most open direction away.
func choose_flee_point() -> Vector3:
	var officer: Node3D = _nearest_officer()
	if officer != null:
		_threat_origin = officer.global_position
	if flee_point_provider.is_valid():
		return flee_point_provider.call(global_position, _threat_origin) as Vector3
	var away: Vector3 = global_position - _threat_origin
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else get_facing()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var best: Vector3 = away
	var best_score: float = -INF
	var center: Vector3 = config["flee_area_center"] as Vector3
	var area: float = float(config["flee_area_radius"])
	for i: int in 12:
		var direction: Vector3 = away.rotated(Vector3.UP, TAU * float(i) / 12.0)
		var from: Vector3 = global_position + Vector3.UP * 0.9
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + direction * 5.0,
				Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES)
		query.exclude = [get_rid()]
		var open: bool = space.intersect_ray(query).is_empty()
		var score: float = direction.dot(away) * 2.0 + (0.0 if open else -10.0) + 0.3 * direction.dot(steering.last_direction)
		if area > 0.0 and (global_position + direction * FLEE_LEG_M).distance_to(center) > area:
			score -= 6.0
		if score > best_score:
			best_score = score
			best = direction
	return global_position + best * FLEE_LEG_M


## Horizontal facing of the body.
func get_facing() -> Vector3:
	return Vector3(-sin(_facing_yaw), 0.0, -cos(_facing_yaw))


## Walking velocity for idle_behaviour (horizontal, m/s).
func set_desired_velocity(new_velocity: Vector3) -> void:
	_desired_velocity = new_velocity


## Turns him towards a direction (idle_behaviour, cut-scenes).
func face(direction: Vector3) -> void:
	_face(direction)


## He is gone now (the end of a scripted escape route, the search area was left).
func escape_now() -> void:
	if is_at_large():
		_escape()


## True while he can still be arrested (not escaped, not cuffed).
func is_at_large() -> bool:
	return mode != Mode.ESCAPED and not arrestable.is_arrested()


func _find_getaway_car() -> Node3D:
	var radius: float = float(config["car_search_radius_m"])
	var given: Variant = config.get("vehicle", null)
	if given is Node3D and is_instance_valid(given):
		var car: Node3D = given as Node3D
		return car if car.global_position.distance_to(global_position) <= radius else null
	if not is_inside_tree():
		return null
	var best: Node3D = null
	var best_distance: float = radius
	for node: Node in get_tree().get_nodes_in_group(SUSPECT_VEHICLES_GROUP):
		var car: Node3D = node as Node3D
		if car == null or car.get_node_or_null("GetawayDriver") != null:
			continue
		var distance: float = car.global_position.distance_to(global_position)
		if distance <= best_distance:
			best_distance = distance
			best = car
	return best


func _get_player() -> Node3D:
	if _player_cache != null and is_instance_valid(_player_cache) and _player_cache.is_inside_tree():
		return _player_cache
	_player_cache = null
	if is_inside_tree():
		_player_cache = get_tree().get_first_node_in_group(PLAYER_GROUP) as Node3D
	return _player_cache


func _focus_position() -> Vector3:
	var player: Node3D = _get_player()
	if player != null:
		return player.global_position
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		return camera.global_position
	return global_position


## Nearest police officer (player or partner) that is not wounded, or null.
func _nearest_officer() -> Node3D:
	var best: Node3D = null
	var best_distance: float = INF
	var candidates: Array[Node3D] = []
	var player: Node3D = _get_player()
	if player != null:
		candidates.append(player)
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(OFFICERS_GROUP):
			var officer: Node3D = node as Node3D
			if officer != null and officer != player and officer.visible:
				candidates.append(officer)
	for officer: Node3D in candidates:
		var distance: float = officer.global_position.distance_to(global_position)
		if distance < best_distance:
			best_distance = distance
			best = officer
	return best


func _count_officers_near(radius: float) -> int:
	if not is_inside_tree():
		return 0
	var count: int = 0
	var player: Node3D = _get_player()
	for node: Node in get_tree().get_nodes_in_group(OFFICERS_GROUP):
		var officer: Node3D = node as Node3D
		if officer != null and officer != player and officer.visible and officer.global_position.distance_to(global_position) <= radius:
			count += 1
	return count


func _any_in_group_near(group: StringName, radius: float) -> bool:
	if not is_inside_tree():
		return false
	for node: Node in get_tree().get_nodes_in_group(group):
		var other: Node3D = node as Node3D
		if other != null and other.global_position.distance_to(global_position) <= radius:
			return true
	return false


func _officer_sees_me(officer: Node3D) -> bool:
	var eye: Vector3 = officer.global_position + Vector3.UP * 1.6
	if eye.distance_to(global_position) > perception.view_distance_m:
		return false
	return _has_line_of_sight(eye, global_position + Vector3.UP * 0.8)


func _has_line_of_sight(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Constants.PHYSICS_LAYER_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _officer_facing(officer: Node3D) -> Vector3:
	if officer.has_method("get_facing"):
		var facing: Vector3 = officer.call("get_facing") as Vector3
		if facing.length() > 0.01:
			return facing.normalized()
	var forward: Vector3 = -officer.global_transform.basis.z
	forward.y = 0.0
	return forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD


func _is_night() -> bool:
	return bool(TimeWeather.get("is_night")) if is_instance_valid(TimeWeather) else false


# --- per frame ---------------------------------------------------------------------------------------

func _move(delta: float) -> void:
	if mode == Mode.IN_VEHICLE or mode == Mode.DRIVING:
		if vehicle != null and is_instance_valid(vehicle):
			global_position = vehicle.global_position
		return
	if lod.level == AILod.Level.FAR:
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
	var flat_speed: float = Vector2(velocity.x, velocity.z).length() if moving else 0.0
	model.move_speed = flat_speed
	model.rotation.y = lerp_angle(model.rotation.y, _facing_yaw, 1.0 - exp(-TURN_RATE * delta))
	if _strike_pose_s > 0.0:
		model.set_pose(HumanModel.Pose.SHOUT)
	elif model.pose == HumanModel.Pose.SHOUT:
		model.set_pose(_pose_for_state())


func _apply_visual_lod() -> void:
	if mode == Mode.IN_VEHICLE or mode == Mode.DRIVING or mode == Mode.ESCAPED:
		return
	match lod.level:
		AILod.Level.NEAR:
			model.anim_interval_s = 0.0
			model.visible = true
		AILod.Level.MID:
			model.anim_interval_s = 0.1
			model.visible = true
		AILod.Level.FAR:
			model.visible = false


func _update_escape(delta: float, distance_to_focus: float) -> void:
	var running_away: bool = mode == Mode.FLEE_FOOT or mode == Mode.DRIVING or mode == Mode.TO_CAR
	if not running_away or arrestable.state == ArrestableComponent.State.CUFFED:
		_escape_timer_s = 0.0
		return
	if distance_to_focus > float(config["escape_distance_m"]):
		_escape_timer_s += delta
		if _escape_timer_s >= float(config["escape_after_s"]):
			_escape()
	else:
		_escape_timer_s = 0.0


func _escape() -> void:
	mode = Mode.ESCAPED
	visible = false
	collision_layer = 0
	collision_mask = 0
	handle.enabled = false
	_desired_velocity = Vector3.ZERO
	if bool(config.get("report_to_mission", true)) and is_instance_valid(MissionManager) and MissionManager.has_method("notify_escape"):
		MissionManager.notify_escape(suspect_id)
	escaped.emit(self)


func _drain_stamina(delta: float) -> void:
	stamina = maxf(0.0, stamina - float(config["stamina_drain_per_s"]) * delta)


func _update_left_alone(delta: float) -> void:
	if _alone_checked:
		return
	var officer: Node3D = _nearest_officer()
	var alone: bool = officer == null or _flat_distance(officer.global_position, global_position) > float(config["left_alone_radius_m"])
	if not alone:
		_alone_timer_s = 0.0
		return
	_alone_timer_s += delta
	if _alone_timer_s >= float(config["left_alone_s"]):
		_alone_checked = true
		if rng.randf() < float(config["left_alone_flee_chance"]):
			mode = Mode.FLEE_FOOT
			arrestable.force_state(ArrestableComponent.State.FLEEING)


func _update_door_hint(officer_pos: Vector3) -> void:
	if _door != null and is_instance_valid(_door):
		return
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(POLICE_VEHICLES_GROUP):
		var car: Node3D = node as Node3D
		if car == null or car.global_position.distance_to(officer_pos) > DOOR_SEARCH_M:
			continue
		_door = RearDoorPoint.ensure(car)
		_door.set_escort_active(true)
		_door.interaction_completed.connect(_on_door_used)
		return


func _face(direction: Vector3) -> void:
	if direction.length() > 0.01:
		_facing_yaw = atan2(-direction.x, -direction.z)


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _pose_for_state() -> HumanModel.Pose:
	if health.is_wounded and arrestable.state != ArrestableComponent.State.CUFFED:
		return HumanModel.Pose.PRONE if combat != null and combat.severe != null else HumanModel.Pose.SIT_WOUNDED
	match arrestable.state:
		ArrestableComponent.State.SURRENDERED:
			return HumanModel.Pose.HANDS_UP
		ArrestableComponent.State.KNEELING:
			return HumanModel.Pose.KNEEL_HANDS_ON_HEAD
		ArrestableComponent.State.DOWN:
			return HumanModel.Pose.KNEEL_WORK if combat != null and combat.covers_eyes else HumanModel.Pose.PRONE
		ArrestableComponent.State.CUFFED:
			return HumanModel.Pose.STAND_CUFFED if mode == Mode.ESCORTED else HumanModel.Pose.KNEEL_CUFFED
	return HumanModel.Pose.LOCOMOTION


func _report(event_id: StringName, subject: StringName = &"") -> void:
	if bool(config.get("report_to_mission", true)) and is_instance_valid(MissionManager) and MissionManager.has_method("report_event"):
		MissionManager.report_event(event_id, subject if subject != &"" else suspect_id)


# --- signal handlers -----------------------------------------------------------------------------------

func _on_shouted_at(origin: Vector3, _kneel: bool) -> void:
	_shouts_heard += 1
	_threat_origin = origin
	if mode == Mode.FIGHT and combat.can_shoot():
		combat.on_shout(_is_from_partner(origin))
	if arrestable.state == ArrestableComponent.State.FLEEING:
		if mode == Mode.HIDE and _flat_distance(origin, global_position) <= float(config["hide_found_m"]) * 2.0:
			model.crouching = false
			mode = Mode.FLEE_FOOT
		elif stamina < float(config["tired_stamina"]) and mode == Mode.FLEE_FOOT:
			mode = Mode.SURRENDERED
			arrestable.force_state(ArrestableComponent.State.SURRENDERED)
	elif arrestable.state == ArrestableComponent.State.FREE:
		_face(origin - global_position)


func _is_from_partner(origin: Vector3) -> bool:
	var officer: Node3D = _get_player()
	return officer == null or _flat_distance(officer.global_position, origin) > 1.5


func _on_state_changed(new_state: int, old_state: int) -> void:
	runner.reset()
	steering.clear()
	match new_state:
		ArrestableComponent.State.SURRENDERED:
			mode = Mode.SURRENDERED
			_alone_timer_s = 0.0
		ArrestableComponent.State.KNEELING:
			mode = Mode.KNEELING if not health.is_wounded else Mode.WOUNDED
			_alone_timer_s = 0.0
		ArrestableComponent.State.DOWN:
			mode = Mode.DOWN
			_desired_velocity = Vector3.ZERO
			model.crouching = false
		ArrestableComponent.State.CUFFED:
			mode = Mode.CUFFED
		ArrestableComponent.State.FLEEING:
			if mode == Mode.IDLE or mode == Mode.SURRENDERED or mode == Mode.KNEELING:
				mode = Mode.FLEE_FOOT
		ArrestableComponent.State.FREE:
			mode = Mode.IDLE
	if new_state != ArrestableComponent.State.FLEEING:
		model.crouching = false
	if combat != null:
		combat.on_state_changed(new_state, old_state)
	model.set_pose(_pose_for_state())


func _on_arrested() -> void:
	mode = Mode.CUFFED
	handle.enabled = true
	model.set_pose(_pose_for_state())
	if bool(config.get("report_to_mission", true)) and is_instance_valid(MissionManager) and MissionManager.has_method("notify_arrest"):
		MissionManager.notify_arrest(suspect_id)
	arrested.emit(self)
	CombatBus.get_bus().suspect_arrested.emit(self)


func _on_wounded() -> void:
	mode = Mode.WOUNDED
	_desired_velocity = Vector3.ZERO
	model.crouching = false
	bandage.visible = true
	combat.on_wounded()
	if combat.roll_severe():
		make_severe()
	if _driver != null and is_instance_valid(_driver):
		_driver.active = false
	if arrestable.state != ArrestableComponent.State.CUFFED:
		arrestable.force_state(ArrestableComponent.State.KNEELING)
	model.set_pose(_pose_for_state())
	became_wounded.emit(self)


## "Badly hurt" (partE §2.3): he needs first aid and an ambulance. Called by the rare roll, or by a mission.
func make_severe() -> SevereInjury:
	if combat.severe == null:
		combat.severe = SevereInjury.new()
		combat.severe.name = "SevereInjury"
		combat.severe.setup(self)
		add_child(combat.severe)
		model.set_pose(_pose_for_state())
	return combat.severe


## The medics take him along: arrested in Dr. Levi's hospital (partE §2.2). Counts as an arrest when he was still
## free of cuffs.
func go_to_hospital() -> void:
	if not arrestable.is_arrested():
		arrestable.needs_aid = false
		arrestable.force_state(ArrestableComponent.State.CUFFED)
		arrestable.arrested.emit()
	stop_escort()
	remove_from_group(PartnerCombat.WAITING_GROUP)
	mode = Mode.IN_VEHICLE
	vehicle = null
	handle.enabled = false
	bandage.visible = false
	visible = false
	collision_layer = 0
	collision_mask = 0
	_report(&"loaded")


func _on_handle_tapped(actor: Node) -> void:
	if arrestable.state == ArrestableComponent.State.CUFFED and escort_officer == null:
		start_escort(actor as Node3D)


func _on_handle_completed(actor: Node) -> void:
	if not was_searched:
		complete_search()
		return
	if escort_officer == null:
		start_escort(actor as Node3D)


func _on_door_used(actor: Node) -> void:
	if escort_officer == null or actor != escort_officer or _door == null:
		return
	var car: Node3D = _door.target as Node3D
	load_into(car)

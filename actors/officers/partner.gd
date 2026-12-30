class_name Partner
extends CharacterBody3D
## A police partner on foot: Rafi (Nesher 2), Meir (Nesher 3) or a recruited officer (partD "how they
## carry out orders"). Follows the player, takes cover when someone fights, obeys the radio wheel
## (RadioSystem.command_issued), reports on the radio (subtitles + voice), asks Y / N before chasing a
## runner when the plan says so (discipline), runs to help the wounded player up within the
## difficulty time, never dies (at 0 health he kneels 20 s and comes back), never shoots with a kid
## or a bystander in the line (KidSafety), and rides in the police car as a passenger.
## Thinks on the distance-staggered timer (AILod) like every AI here.

signal order_changed(partner: Partner, order: StringName)
signal reported(partner: Partner, text_key: String)
signal player_revived(partner: Partner)
signal hit_kneeling(partner: Partner)
signal recovered(partner: Partner)
signal boarded(partner: Partner, vehicle: Node3D)
signal left_vehicle(partner: Partner, vehicle: Node3D)
signal suspect_cuffed(partner: Partner, suspect: Node3D)
signal noise_made(partner: Partner, world_position: Vector3)
signal door_opened(partner: Partner, world_position: Vector3, breached: bool)
signal suppressing(partner: Partner, target: Node3D)
signal fire_blocked(partner: Partner, reason: StringName)

const GROUP: StringName = &"police_officers"
const PARTNERS_GROUP: StringName = &"partners"
const PLAYER_GROUP: StringName = &"player"

## Orders (the radio command ids of data/radio/commands.json, plus follow / board).
const ORDER_FOLLOW: StringName = &"follow_me"
const ORDER_MOVE_TO: StringName = &"move_to"
const ORDER_HOLD: StringName = &"hold"
const ORDER_GUARD: StringName = &"guard"
const ORDER_WAIT_SIGNAL: StringName = &"wait_signal"
const ORDER_ARREST: StringName = &"arrest_marked"
const ORDER_PURSUE: StringName = &"pursue"
const ORDER_ROADBLOCK: StringName = &"roadblock"
const ORDER_TRANSPORT: StringName = &"transport"
const ORDER_SEARCH_BUILDING: StringName = &"search_building"
const ORDER_COVER_ME: StringName = &"cover_me"
const ORDER_FLANK: StringName = &"flank"
const ORDER_NEUTRALIZE: StringName = &"neutralize_marked"
const ORDER_DISTRACT: StringName = &"distract"
const ORDER_QUIET_FOLLOW: StringName = &"quiet_follow"
const ORDER_BREACH: StringName = &"breach_door"
const ORDER_PICK_LOCK: StringName = &"pick_lock"
const ORDER_RETURN_PATROL: StringName = &"return_patrol"
const ORDER_RETURN_STATION: StringName = &"return_station"
const ORDER_BOARD: StringName = &"board_vehicle"
## Commands that change nothing but a flag or a line.
const COMMAND_HOLD_FIRE: StringName = &"hold_fire"
const COMMAND_WELL_DONE: StringName = &"well_done"
const COMMAND_OFFICER_DOWN: StringName = &"officer_down"

const GRAVITY: float = 9.8
const TURN_RATE: float = 8.0
const CAPSULE_RADIUS: float = 0.32
const TRAIL_FROM_M: float = 4.0
const FOLLOW_BACK_M: float = 2.2
const FOLLOW_SIDE_M: float = 1.6
const FOLLOW_SLACK_M: float = 1.2
const FOLLOW_RUN_M: float = 7.0
const ARRIVE_M: float = 1.2
const HIT_KNEEL_S: float = 20.0
const REVIVE_REACH_M: float = 1.5
const REVIVE_WORK_S: float = 2.0
const OFFICER_DOWN_SPEED_BONUS: float = 1.2
const SHOUT_RANGE_M: float = 12.0
const TACKLE_REACH_M: float = 1.8
const CUFF_WALK_MPS: float = 1.2
const CUFF_REACH_M: float = 1.3
const REACH_OVER_M: float = 1.1
const REACH_AFTER_S: float = 2.5
const RUNNER_NOTICE_M: float = 25.0
const COMBAT_NOTICE_M: float = 25.0
const COVER_SEARCH_M: float = 8.0
const COVER_HUG_M: float = 2.6
const SUPPRESS_INTERVAL_S: float = 3.0
const SUPPRESS_RANGE_M: float = 25.0
const NO_LINE_REPORT_S: float = 10.0
const BOARD_REACH_M: float = 1.6
const BOARD_TELEPORT_M: float = 14.0
const QUIET_FOLLOW_MIN_M: float = 15.0
const QUIET_FOLLOW_MAX_M: float = 25.0
const SEARCH_RING_M: float = 7.0
const PICK_LOCK_S: float = 6.0
const BREACH_S: float = 1.5
const DISTRACT_SIDE_M: float = 6.0
const FLANK_SIDE_M: float = 7.0
const WELL_DONE_MOOD: int = 5
const MOOD_MAX: int = 100
const STATION_LOCATION: StringName = &"loc_station_door"

var partner_id: StringName = PartnerProfile.RAFI
var profile: PartnerProfile
## False for officers of a unit (UnitOfficer): not in the partners' group, the unit commander gives him orders.
var is_partner: bool = true
var model: HumanModel
var health: HealthComponent
var radio_identity: RadioIdentity
var perception: PerceptionComponent
## Cover, shooting at arms and legs, first aid, injuries (actors/officers/combat/).
var combat: PartnerCombat
## Trust effects and the special abilities of Rafi and Meir (null for other officers).
var skills: PartnerSkills = null
var runner: BTRunner
var lod: AILod
var steering: AISteering = AISteering.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Current order and its data.
var order: StringName = ORDER_FOLLOW
var _trail: FollowTrail = FollowTrail.new()
var order_position: Vector3 = Vector3.ZERO
var order_target: Node3D = null
var order_done: bool = false
## "Don't shoot" from the wheel: no suppressing fire until "cover me".
var hold_fire: bool = false
## Mood 0..100 (partD): "well done" +5.
var mood: int = 70
## Riding in this vehicle (null on foot).
var vehicle: Node3D = null
var _seat: int = -1
## Kneeling after a hit: seconds left (0 = fine).
var hit_left_s: float = 0.0
## Tests: when true, _physics_process does nothing and the test calls step().
var manual_step: bool = false
## Where "return to station / patrol" walks to when the mission manager does not know the station.
var station_position: Vector3 = Vector3.ZERO
## Requests asked and answers (tests and the hand-off read them).
var last_request_id: int = -1
var shots_blocked: int = 0

var _desired_velocity: Vector3 = Vector3.ZERO
var _facing_yaw: float = 0.0
var _player_cache: Node3D = null
var _work_left_s: float = 0.0
var _reported_arrival: bool = false
## Runners some partner already asked about (instance id -> true), shared: only one asks per runner.
static var asked_runners: Dictionary = {}
var _player_down_s: float = 0.0
var _officer_down_called: bool = false
var _suppress_cooldown_s: float = 0.0
var _no_line_cooldown_s: float = 0.0
var _search_points: Array[Vector3] = []
var _cover_spot: Vector3 = Vector3.ZERO
var _has_cover_spot: bool = false
var _cover_replan_s: float = 0.0
var _crouch: bool = false
var _flank_shouted: bool = false
var _cuff_target: ArrestableComponent = null
var _reach_s: float = 0.0
var _well_done_hour: int = -999


## Chooses who this is before _ready (ActorFactory does it).
func setup(id: StringName) -> void:
	partner_id = id


func _ready() -> void:
	if profile == null:
		profile = PartnerProfile.for_id(partner_id)
	add_to_group(GROUP)
	if is_partner:
		add_to_group(PARTNERS_GROUP)
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	_facing_yaw = rotation.y
	rotation = Vector3.ZERO
	rng.seed = hash(String(partner_id))
	lod = AILod.new(rng.randf() * Constants.AI_NEAR_TICK_S)
	_build_body()
	_build_brain()
	if is_partner and is_instance_valid(RadioSystem) and not RadioSystem.command_issued.is_connected(_on_command_issued):
		RadioSystem.command_issued.connect(_on_command_issued)
		if not RadioSystem.unit_info.has(partner_id):
			RadioSystem.register_unit(partner_id, profile.call_sign_key, profile.name_key, &"partner", profile.pitch)


func _exit_tree() -> void:
	if is_instance_valid(RadioSystem) and RadioSystem.command_issued.is_connected(_on_command_issued):
		RadioSystem.command_issued.disconnect(_on_command_issued)


func _build_body() -> void:
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = CAPSULE_RADIUS
	shape.height = profile.look.height_m
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	collision.position = Vector3(0.0, profile.look.height_m * 0.5, 0.0)
	add_child(collision)
	KerbWalk.allow(self, CAPSULE_RADIUS)
	model = HumanModel.new()
	model.name = "Model"
	model.look = profile.look
	add_child(model)
	model.rotation.y = _facing_yaw
	health = HealthComponent.new()
	health.name = "Health"
	add_child(health)
	health.wounded.connect(_on_hit_down)
	radio_identity = RadioIdentity.new()
	radio_identity.name = "RadioIdentity"
	radio_identity.unit_id = partner_id
	radio_identity.callsign_key = profile.call_sign_key
	radio_identity.name_key = profile.name_key
	radio_identity.role = &"officer"
	add_child(radio_identity)
	perception = PerceptionComponent.new()
	perception.name = "Perception"
	perception.body = self
	add_child(perception)
	combat = PartnerCombat.new()
	combat.name = "Combat"
	combat.setup(self)
	add_child(combat)
	if is_partner and (partner_id == PartnerProfile.RAFI or partner_id == PartnerProfile.MEIR):
		skills = PartnerSkills.new()
		skills.name = "Skills"
		add_child(skills)
		skills.setup(self)


# --- brain ----------------------------------------------------------------------------------------------

func _build_brain() -> void:
	var root: BTSelector = BTSelector.new("partner")
	root.add(_branch("hit", func(_bb: BTBlackboard) -> bool: return hit_left_s > 0.0, _act_hit_kneel))
	root.add(_branch("riding", func(_bb: BTBlackboard) -> bool: return vehicle != null and order != ORDER_BOARD, _act_ride))
	root.add(_branch("revive", func(_bb: BTBlackboard) -> bool: return _player_is_down(), _act_revive))
	root.add(_branch("board", func(_bb: BTBlackboard) -> bool: return order == ORDER_BOARD, _act_board))
	root.add(_branch("aid", func(_bb: BTBlackboard) -> bool: return _should_give_aid(), _act_aid))
	root.add(_branch("cover", func(_bb: BTBlackboard) -> bool: return _should_take_cover(), _act_cover))
	root.add(_branch("skill", func(_bb: BTBlackboard) -> bool: return skills != null and skills.job != &"", _act_skill))
	var orders: BTSelector = BTSelector.new("orders")
	orders.add(_branch("arrest", func(_bb: BTBlackboard) -> bool: return order == ORDER_ARREST or order == ORDER_PURSUE, _act_arrest))
	orders.add(_branch("transport", func(_bb: BTBlackboard) -> bool: return order == ORDER_TRANSPORT, _act_transport))
	orders.add(_branch("neutralize", func(_bb: BTBlackboard) -> bool: return order == ORDER_NEUTRALIZE, _act_neutralize))
	orders.add(_branch("distract", func(_bb: BTBlackboard) -> bool: return order == ORDER_DISTRACT, _act_distract))
	orders.add(_branch("quiet_follow", func(_bb: BTBlackboard) -> bool: return order == ORDER_QUIET_FOLLOW, _act_quiet_follow))
	orders.add(_branch("search", func(_bb: BTBlackboard) -> bool: return order == ORDER_SEARCH_BUILDING, _act_search_building))
	orders.add(_branch("door", func(_bb: BTBlackboard) -> bool: return order == ORDER_BREACH or order == ORDER_PICK_LOCK, _act_door))
	orders.add(_branch("flank", func(_bb: BTBlackboard) -> bool: return order == ORDER_FLANK, _act_flank))
	orders.add(_branch("go_to", func(_bb: BTBlackboard) -> bool: return order in [ORDER_MOVE_TO, ORDER_GUARD, ORDER_ROADBLOCK,
			ORDER_RETURN_PATROL, ORDER_RETURN_STATION], _act_go_to))
	orders.add(_branch("hold", func(_bb: BTBlackboard) -> bool: return order == ORDER_HOLD or order == ORDER_WAIT_SIGNAL, _act_hold))
	orders.add(BTAction.new(_act_follow, "follow"))
	root.add(orders)
	runner = BTRunner.new(root)


func _branch(branch_name: String, check: Callable, work: Callable) -> BTSequence:
	var seq: BTSequence = BTSequence.new(branch_name, true)
	seq.add(BTCondition.new(check, branch_name + "?"))
	seq.add(BTAction.new(work, branch_name))
	return seq


func _physics_process(delta: float) -> void:
	if not manual_step:
		step(delta)


## Switches simulated stepping on or off (tests).
func set_manual_step(on: bool) -> void:
	manual_step = on
	health.set_physics_process(not on)
	perception.set_physics_process(not on)


## One frame: LOD think, movement, visuals.
func step(delta: float) -> void:
	if manual_step:
		health.tick(delta)
	var distance: float = global_position.distance_to(_focus_position())
	if lod.update(delta, AILod.with_scene(distance, global_position)):
		think(lod.take_think_delta())
	combat.update_pose()
	_move(delta)


## One think of the brain (tests call it with simulated time).
func think(think_delta: float) -> void:
	_suppress_cooldown_s = maxf(0.0, _suppress_cooldown_s - think_delta)
	_no_line_cooldown_s = maxf(0.0, _no_line_cooldown_s - think_delta)
	_watch_runners()
	_help_after_fight(think_delta)
	runner.tick(think_delta)


# --- orders -------------------------------------------------------------------------------------------

## Gives an order directly (missions, tests, the radio handler). [param target] for person orders.
func give_order(order_id: StringName, at: Vector3 = Vector3.ZERO, target: Node3D = null) -> void:
	order = order_id
	order_position = at
	order_target = target
	order_done = false
	if skills != null:
		skills.stop()
	_reported_arrival = false
	_work_left_s = 0.0
	_search_points.clear()
	_flank_shouted = false
	_cuff_target = null
	_reach_s = 0.0
	_crouch = order_id == ORDER_WAIT_SIGNAL or order_id == ORDER_NEUTRALIZE
	steering.clear()
	runner.reset()
	if order_id in [ORDER_MOVE_TO, ORDER_GUARD, ORDER_ROADBLOCK, ORDER_FLANK, ORDER_BREACH, ORDER_PICK_LOCK, ORDER_DISTRACT]:
		steering.set_goal(self, at)
	if order_id == ORDER_RETURN_STATION or order_id == ORDER_RETURN_PATROL:
		order_position = _station_point()
		steering.set_goal(self, order_position)
	order_changed.emit(self, order_id)


## True when the radio command went to this partner: "all", his own id, or "partners" (the wheel's
## group of the two partners – Rafi and Meir only, not recruited officers).
func is_addressed(recipient_id: StringName) -> bool:
	match recipient_id:
		&"all":
			return true
		&"partners":
			return partner_id == PartnerProfile.RAFI or partner_id == PartnerProfile.MEIR
	return recipient_id == partner_id


func _on_command_issued(recipient_id: StringName, command_id: StringName, mark_index: int) -> void:
	if command_id == COMMAND_OFFICER_DOWN:
		_officer_down_called = true
		return
	if not is_addressed(recipient_id):
		return
	if skills != null:
		skills.receive(command_id, mark_index)
	else:
		handle_command(command_id, mark_index)


## Carries out a wheel command (the ack line was already said by RadioSystem).
func handle_command(command_id: StringName, mark_index: int) -> void:
	var mark: Dictionary = RadioSystem.get_mark(mark_index) if mark_index >= 0 else {}
	var at: Vector3 = mark.get("position", global_position) as Vector3
	var target: Node3D = find_target(mark.get("target_id", &"") as StringName) if not mark.is_empty() else null
	match command_id:
		COMMAND_HOLD_FIRE:
			hold_fire = true
		COMMAND_WELL_DONE:
			_receive_praise()
		ORDER_COVER_ME:
			hold_fire = false
			give_order(ORDER_COVER_ME, at, target)
		ORDER_ARREST, ORDER_PURSUE, ORDER_NEUTRALIZE, ORDER_DISTRACT, ORDER_QUIET_FOLLOW, ORDER_TRANSPORT:
			if target == null and command_id != ORDER_TRANSPORT:
				give_order(ORDER_MOVE_TO, at)
			else:
				give_order(command_id, at, target)
		ORDER_FOLLOW, ORDER_MOVE_TO, ORDER_HOLD, ORDER_GUARD, ORDER_WAIT_SIGNAL, ORDER_ROADBLOCK, ORDER_SEARCH_BUILDING, \
				ORDER_FLANK, ORDER_BREACH, ORDER_PICK_LOCK, ORDER_RETURN_PATROL, ORDER_RETURN_STATION:
			give_order(command_id, at, target)
		_:
			if skills != null and skills.knows(command_id):
				if command_id == PartnerSkills.SCAN or command_id == PartnerSkills.WITNESS:
					give_order(ORDER_FOLLOW)
				skills.start(command_id, at, target)


## The node of a marked target id: a suspect (suspect_id), a kid, or any node in group "markable".
func find_target(target_id: StringName) -> Node3D:
	if target_id == &"" or not is_inside_tree():
		return null
	for group: StringName in [Suspect.GROUP, &"markable"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var suspect: Suspect = node as Suspect
			if suspect != null and suspect.suspect_id == target_id:
				return suspect
			if node is Node3D and node.name == String(target_id):
				return node as Node3D
	return null


# --- behaviours -----------------------------------------------------------------------------------------

func _act_follow(_bb: BTBlackboard, delta: float) -> int:
	var player: Node3D = _get_player()
	if player == null or not player.visible:
		_stop()
		return BTNode.Status.RUNNING
	var facing: Vector3 = _facing_of(player)
	var right: Vector3 = facing.cross(Vector3.UP).normalized()
	var slot: Vector3 = player.global_position - facing * FOLLOW_BACK_M + right * FOLLOW_SIDE_M * profile.follow_side
	var distance: float = _flat_distance(slot, global_position)
	if distance <= FOLLOW_SLACK_M:
		_stop()
		_face(facing)
		return BTNode.Status.RUNNING
	var behind: float = _flat_distance(player.global_position, global_position)
	var speed: float = profile.run_speed if behind > FOLLOW_RUN_M else profile.walk_speed * 1.4
	var way: Array[Vector3] = _trail.get_way(self, player.global_position, delta, [get_rid()])
	if way.size() > 1 and behind > TRAIL_FROM_M:
		# A wall between them: after him the way he went.
		var hop: Vector3 = _trail.get_hop(global_position, way, delta)
		if hop != Vector3.INF:
			global_position = hop + Vector3.UP * 0.1
		_desired_velocity = FollowTrail.get_velocity(global_position, way, speed)
		if _desired_velocity == Vector3.ZERO:
			steering.waypoints = way
			_desired_velocity = steering.desired_velocity(self, speed, delta, [get_rid()])
		_face(_desired_velocity)
		return BTNode.Status.RUNNING
	_walk_to(slot, speed, delta, true)
	return BTNode.Status.RUNNING


## Scanning, talking to a witness (PartnerSkills).
func _act_skill(_bb: BTBlackboard, delta: float) -> int:
	return BTNode.Status.RUNNING if skills.work(delta) else BTNode.Status.FAILURE


func _act_go_to(_bb: BTBlackboard, delta: float) -> int:
	if _flat_distance(order_position, global_position) <= ARRIVE_M:
		_stop()
		if not _reported_arrival:
			_reported_arrival = true
			order_done = true
			if order == ORDER_RETURN_STATION or order == ORDER_RETURN_PATROL:
				report("AI_PARTNER_AT_STATION" if order == ORDER_RETURN_STATION else "AI_PARTNER_ON_PATROL")
			else:
				report("AI_PARTNER_IN_POSITION")
		return BTNode.Status.RUNNING
	_walk_to(order_position, profile.run_speed, delta, false)
	return BTNode.Status.RUNNING


func _act_hold(_bb: BTBlackboard, _delta: float) -> int:
	_stop()
	model.crouching = _crouch
	return BTNode.Status.RUNNING


func _act_arrest(_bb: BTBlackboard, delta: float) -> int:
	var suspect: Suspect = order_target as Suspect
	if suspect == null or not is_instance_valid(suspect) or not suspect.is_at_large():
		if suspect != null and is_instance_valid(suspect) and suspect.arrestable.is_arrested() and not order_done:
			order_done = true
		give_order(ORDER_FOLLOW)
		return BTNode.Status.FAILURE
	var comp: ArrestableComponent = suspect.arrestable
	var distance: float = _flat_distance(suspect.global_position, global_position)
	match comp.state:
		ArrestableComponent.State.FREE:
			if distance <= SHOUT_RANGE_M:
				comp.receive_shout(global_position, false)
				return BTNode.Status.RUNNING
		ArrestableComponent.State.SURRENDERED:
			if distance <= SHOUT_RANGE_M:
				comp.receive_shout(global_position, true)
				return BTNode.Status.RUNNING
		ArrestableComponent.State.KNEELING, ArrestableComponent.State.DOWN:
			# Something low between them (a bumper, a kerb stone): after a moment he reaches over it.
			_reach_s = _reach_s + delta if distance <= CUFF_REACH_M + REACH_OVER_M else 0.0
			if distance <= CUFF_REACH_M or _reach_s > REACH_AFTER_S:
				_stop()
				_cuff(comp, delta, suspect)
				return BTNode.Status.RUNNING
		ArrestableComponent.State.FLEEING:
			if distance <= TACKLE_REACH_M and comp.can_be_tackled():
				_stop()
				comp.apply_tackle(rng.randf() < tackle_chance())
				return BTNode.Status.RUNNING
	var speed: float = profile.run_speed
	if comp.state != ArrestableComponent.State.FLEEING:
		# He waits for the cuffs: the officer slows down, or far from the player (long steps of thought) he runs past him.
		speed = minf(speed, maxf(CUFF_WALK_MPS, (distance - CUFF_REACH_M * 0.5) / maxf(delta, 0.1)))
	_walk_to(suspect.global_position, speed, delta, false)
	return BTNode.Status.RUNNING


func _cuff(comp: ArrestableComponent, delta: float, suspect: Node3D) -> void:
	_face(suspect.global_position - global_position)
	model.set_pose(HumanModel.Pose.KNEEL_WORK)
	if _cuff_target != comp:
		if not comp.begin_cuff():
			return
		_cuff_target = comp
	if comp.advance_cuff(delta):
		_cuff_target = null
		order_done = true
		model.set_pose(HumanModel.Pose.LOCOMOTION)
		report("AI_PARTNER_CUFFED")
		suspect_cuffed.emit(self, suspect)


## Chance (0..1) that this partner's tackle works (fitness 1–10 -> 55 %..95 %).
func tackle_chance() -> float:
	return clampf(0.5 + 0.045 * float(profile.fitness), 0.5, 0.95)


func _act_transport(_bb: BTBlackboard, delta: float) -> int:
	var suspect: Suspect = order_target as Suspect
	if suspect == null:
		suspect = _nearest_cuffed_suspect()
		order_target = suspect
	if suspect == null or not is_instance_valid(suspect) or suspect.mode == Suspect.Mode.IN_VEHICLE:
		give_order(ORDER_FOLLOW)
		return BTNode.Status.FAILURE
	if suspect.escort_officer != self:
		if _flat_distance(suspect.global_position, global_position) > CUFF_REACH_M + 0.4:
			_walk_to(suspect.global_position, profile.run_speed, delta, false)
			return BTNode.Status.RUNNING
		if not suspect.start_escort(self):
			give_order(ORDER_FOLLOW)
			return BTNode.Status.FAILURE
	var car: Node3D = _nearest_police_car()
	if car == null:
		_stop()
		return BTNode.Status.RUNNING
	var door: Vector3 = car.global_transform * RearDoorPoint.DOOR_OFFSET
	if _flat_distance(door, global_position) <= BOARD_REACH_M:
		_stop()
		if suspect.load_into(car):
			report("AI_PARTNER_SUSPECT_LOADED")
			give_order(ORDER_FOLLOW)
		return BTNode.Status.RUNNING
	_walk_to(door, profile.walk_speed * 1.3, delta, false)
	return BTNode.Status.RUNNING


func _act_neutralize(_bb: BTBlackboard, delta: float) -> int:
	var suspect: Suspect = order_target as Suspect
	if suspect == null or not is_instance_valid(suspect) or suspect.arrestable.is_arrested():
		if not order_done and suspect != null and is_instance_valid(suspect):
			order_done = true
			report("AI_PARTNER_GUARD_DOWN")
		give_order(ORDER_WAIT_SIGNAL)
		return BTNode.Status.FAILURE
	model.crouching = true
	var comp: ArrestableComponent = suspect.arrestable
	if _flat_distance(suspect.global_position, global_position) <= CUFF_REACH_M:
		_stop()
		if comp.state == ArrestableComponent.State.FREE or comp.state == ArrestableComponent.State.SURRENDERED:
			comp.force_state(ArrestableComponent.State.KNEELING)
		_cuff(comp, delta, suspect)
		return BTNode.Status.RUNNING
	var behind: Vector3 = suspect.global_position - suspect.get_facing() * 1.0
	_walk_to(behind, profile.walk_speed, delta, false)
	return BTNode.Status.RUNNING


func _act_distract(_bb: BTBlackboard, delta: float) -> int:
	var spot: Vector3 = order_position
	if order_target != null and is_instance_valid(order_target):
		var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, order_target.global_rotation.y)
		spot = order_target.global_position + side * DISTRACT_SIDE_M
	if _flat_distance(spot, global_position) > ARRIVE_M * 2.0 and not order_done:
		model.crouching = true
		_walk_to(spot, profile.walk_speed, delta, false)
		return BTNode.Status.RUNNING
	_stop()
	if not order_done:
		order_done = true
		noise_made.emit(self, global_position)
		report("AI_PARTNER_NOISE_MADE")
	return BTNode.Status.RUNNING


func _act_quiet_follow(_bb: BTBlackboard, delta: float) -> int:
	if order_target == null or not is_instance_valid(order_target):
		give_order(ORDER_FOLLOW)
		return BTNode.Status.FAILURE
	var distance: float = _flat_distance(order_target.global_position, global_position)
	if not _reported_arrival:
		_reported_arrival = true
		report("AI_PARTNER_TAILING")
	if distance > QUIET_FOLLOW_MAX_M:
		_walk_to(order_target.global_position, profile.walk_speed * 1.6, delta, false)
	elif distance < QUIET_FOLLOW_MIN_M:
		_stop()
	else:
		_walk_to(order_target.global_position, profile.walk_speed, delta, false)
	return BTNode.Status.RUNNING


func _act_search_building(_bb: BTBlackboard, delta: float) -> int:
	if order_done:
		_stop()
		return BTNode.Status.RUNNING
	if _search_points.is_empty():
		for i: int in 4:
			_search_points.append(order_position + Vector3(SEARCH_RING_M, 0.0, 0.0).rotated(Vector3.UP, TAU * float(i) / 4.0 + PI * 0.25))
	if _flat_distance(_search_points[0], global_position) <= ARRIVE_M * 1.5:
		_search_points.remove_at(0)
		if _search_points.is_empty():
			order_done = true
			report("AI_PARTNER_BUILDING_CLEAR")
			return BTNode.Status.RUNNING
	_walk_to(_search_points[0], profile.walk_speed * 1.5, delta, false)
	return BTNode.Status.RUNNING


func _act_door(_bb: BTBlackboard, delta: float) -> int:
	if order_done:
		_stop()
		return BTNode.Status.RUNNING
	if _flat_distance(order_position, global_position) > ARRIVE_M:
		_walk_to(order_position, profile.walk_speed * (1.0 if order == ORDER_PICK_LOCK else 2.0), delta, false)
		return BTNode.Status.RUNNING
	_stop()
	model.set_pose(HumanModel.Pose.KNEEL_WORK if order == ORDER_PICK_LOCK else HumanModel.Pose.STAND_WORK)
	_work_left_s += delta
	if _work_left_s >= (PICK_LOCK_S if order == ORDER_PICK_LOCK else BREACH_S):
		order_done = true
		model.set_pose(HumanModel.Pose.LOCOMOTION)
		door_opened.emit(self, order_position, order == ORDER_BREACH)
		report("AI_PARTNER_DOOR_BREACHED" if order == ORDER_BREACH else "AI_PARTNER_LOCK_OPEN")
	return BTNode.Status.RUNNING


func _act_flank(_bb: BTBlackboard, delta: float) -> int:
	if _flat_distance(order_position, global_position) > ARRIVE_M * 1.5:
		_walk_to(order_position, profile.run_speed * 0.8, delta, false)
		return BTNode.Status.RUNNING
	_stop()
	if not _flank_shouted:
		_flank_shouted = true
		report("AI_PARTNER_IN_POSITION")
		var fighter: Suspect = _nearest_suspect_in_modes([Suspect.Mode.FIGHT, Suspect.Mode.HIDE, Suspect.Mode.IDLE], SHOUT_RANGE_M * 1.5)
		if fighter != null:
			fighter.arrestable.receive_shout(global_position, false)
	return BTNode.Status.RUNNING


func _act_cover(_bb: BTBlackboard, delta: float) -> int:
	var fighter: Suspect = _nearest_suspect_in_modes([Suspect.Mode.FIGHT], COMBAT_NOTICE_M)
	if fighter == null:
		_has_cover_spot = false
		model.crouching = false
		combat.stand_down()
		return BTNode.Status.FAILURE
	if combat.is_armed():
		combat.think(fighter, delta)
		if order == ORDER_COVER_ME and combat.phase != PartnerCombat.Phase.RELOAD:
			try_suppress(fighter)
		return BTNode.Status.RUNNING
	_cover_replan_s -= delta
	if not _has_cover_spot or _cover_replan_s <= 0.0:
		_cover_replan_s = 3.0
		_has_cover_spot = find_cover_spot(fighter.global_position)
	if _has_cover_spot and _flat_distance(_cover_spot, global_position) > 0.8:
		model.crouching = false
		_walk_to(_cover_spot, profile.run_speed, delta, false)
		return BTNode.Status.RUNNING
	_stop()
	model.crouching = true
	_face(fighter.global_position - global_position)
	if (order == ORDER_COVER_ME or (skills != null and skills.covers_by_himself())) and not hold_fire:
		try_suppress(fighter)
	return BTNode.Status.RUNNING


## Suppressing fire at [param target] (partE §1.5): never with a kid in the line (KidSafety), never with
## a bystander in the line, never at someone with hands up, never on "don't shoot". No damage: it keeps
## the fighter's head down and wears his courage (see Suspect.suppress()). Returns true when it fired.
func try_suppress(target: Suspect) -> bool:
	if hold_fire or _suppress_cooldown_s > 0.0 or target == null or target.mode != Suspect.Mode.FIGHT:
		return false
	if _flat_distance(target.global_position, global_position) > SUPPRESS_RANGE_M:
		return false
	var muzzle: Vector3 = global_position + Vector3.UP * 1.4
	var aim: Vector3 = target.global_position + Vector3.UP * 1.0
	_suppress_cooldown_s = SUPPRESS_INTERVAL_S
	if KidSafety.is_kid_in_line(muzzle, aim):
		shots_blocked += 1
		fire_blocked.emit(self, &"kid_in_line")
		if _no_line_cooldown_s <= 0.0:
			_no_line_cooldown_s = NO_LINE_REPORT_S
			report("AI_PARTNER_NO_LINE_KIDS")
		return false
	if _bystander_in_line(muzzle, aim):
		shots_blocked += 1
		fire_blocked.emit(self, &"bystander_in_line")
		if _no_line_cooldown_s <= 0.0:
			_no_line_cooldown_s = NO_LINE_REPORT_S
			report("AI_PARTNER_NO_LINE_PEOPLE")
		return false
	target.suppress()
	suppressing.emit(self, target)
	return true


## A point near this partner hidden from [param threat_position] (world geometry between), or false.
func find_cover_spot(threat_position: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var eye: Vector3 = threat_position + Vector3.UP * 1.4
	var best_score: float = -INF
	var found: bool = false
	for radius: float in [1.5, 3.0, 4.5, 6.0, COVER_SEARCH_M]:
		for i: int in 16:
			var candidate: Vector3 = global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 16.0) * radius
			candidate.y = global_position.y
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, candidate + Vector3.UP * 0.9,
					Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES)
			var hit: Dictionary = space.intersect_ray(query)
			if hit.is_empty():
				continue
			# Hug the cover: the thing that blocks the line must be close to the spot.
			var hug: float = _flat_distance(hit["position"] as Vector3, candidate)
			if hug > COVER_HUG_M:
				continue
			var inside: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
			inside.position = candidate + Vector3.UP * 0.5
			inside.collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
			if not space.intersect_point(inside, 1).is_empty():
				continue
			var player: Node3D = _get_player()
			var near_player: float = _flat_distance(candidate, player.global_position) if player != null else 0.0
			var score: float = -radius * 0.5 - hug * 1.5 - near_player * 0.2
			if score > best_score:
				best_score = score
				_cover_spot = candidate
				found = true
		if found:
			break
	return found


## The line is not clear: he says so (at most every few seconds), and a step to the side is taken by his cover.
func on_line_blocked(reason: StringName) -> void:
	shots_blocked += 1
	fire_blocked.emit(self, &"kid_in_line" if reason == LineOfFire.KID else &"bystander_in_line")
	if _no_line_cooldown_s <= 0.0:
		_no_line_cooldown_s = NO_LINE_REPORT_S
		report("AI_PARTNER_NO_LINE_KIDS" if reason == LineOfFire.KID else "AI_PARTNER_NO_LINE_PEOPLE")


func _should_give_aid() -> bool:
	if vehicle != null or order == ORDER_HOLD or order == ORDER_WAIT_SIGNAL:
		return false
	return _nearest_armed_fighter() == null and combat.find_aid_target() != null


func _act_aid(_bb: BTBlackboard, delta: float) -> int:
	return BTNode.Status.RUNNING if combat.give_aid(delta) else BTNode.Status.FAILURE


# A man with bare hands who fights the player: go and take him down. After a fight: cuff who is left on the ground.
func _help_after_fight(delta: float) -> void:
	if order != ORDER_FOLLOW or vehicle != null or hit_left_s > 0.0 or _nearest_armed_fighter() != null:
		return
	var brawler: Suspect = _nearest_suspect_in_modes([Suspect.Mode.FIGHT], SHOUT_RANGE_M)
	if brawler != null and not brawler.combat.holds_weapon:
		give_order(ORDER_ARREST, brawler.global_position, brawler)
		return
	var left: Suspect = combat.find_tidy_target(delta)
	if left != null:
		give_order(ORDER_ARREST, left.global_position, left)


func _nearest_armed_fighter() -> Suspect:
	if not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect != null and suspect.is_armed_threat() and suspect.global_position.distance_to(global_position) <= COMBAT_NOTICE_M * 1.6:
			return suspect
	return null


func walk_to(point: Vector3, speed: float, delta: float) -> void:
	var to_point: Vector3 = point - global_position
	to_point.y = 0.0
	if to_point.length() < 2.6 and CoverFinder.is_straight_way(get_world_3d().direct_space_state, global_position, point, [get_rid()]):
		_desired_velocity = to_point.normalized() * minf(speed, to_point.length() / maxf(delta, 0.03))
		_face(to_point)
		return
	_walk_to(point, speed, delta, false)


func stop_walking() -> void:
	_stop()


func face_point(point: Vector3) -> void:
	_face(point - global_position)


func _act_revive(_bb: BTBlackboard, delta: float) -> int:
	var player: Node3D = _get_player()
	_player_down_s += delta
	if player == null or _player_down_s > revive_time_limit():
		_stop()
		return BTNode.Status.RUNNING
	if _flat_distance(player.global_position, global_position) > REVIVE_REACH_M:
		_work_left_s = 0.0
		var speed: float = profile.run_speed * (OFFICER_DOWN_SPEED_BONUS if _officer_down_called else 1.0)
		_walk_to(player.global_position, speed, delta, false)
		return BTNode.Status.RUNNING
	_stop()
	_face(player.global_position - global_position)
	model.set_pose(HumanModel.Pose.KNEEL_WORK)
	if _work_left_s <= 0.0:
		report("AI_PARTNER_REVIVING")
	_work_left_s += delta
	if _work_left_s >= REVIVE_WORK_S:
		_work_left_s = 0.0
		if player.has_method("revive"):
			player.call("revive", revive_health())
		model.set_pose(HumanModel.Pose.LOCOMOTION)
		_player_down_s = 0.0
		_officer_down_called = false
		player_revived.emit(self)
	return BTNode.Status.RUNNING


## Seconds a partner has to reach the wounded player (partE §2.4: 60 / 30 / 15 by difficulty).
static func revive_time_limit() -> float:
	return DifficultyRules.rescue_time_s()


## Health the player gets back (partE §2.4: 60 / 40 / 25 by difficulty).
static func revive_health() -> float:
	return DifficultyRules.rescue_health()


func _act_hit_kneel(_bb: BTBlackboard, delta: float) -> int:
	_stop()
	model.set_pose(HumanModel.Pose.KNEEL_WORK)
	if combat.out_of_action:
		return BTNode.Status.RUNNING
	hit_left_s = maxf(0.0, hit_left_s - delta)
	if hit_left_s <= 0.0:
		health.revive(health.max_health)
		model.set_pose(HumanModel.Pose.LOCOMOTION)
		report("AI_PARTNER_BACK")
		recovered.emit(self)
	return BTNode.Status.RUNNING


func _act_ride(_bb: BTBlackboard, _delta: float) -> int:
	_stop()
	if vehicle != null and is_instance_valid(vehicle):
		global_position = vehicle.global_position
	return BTNode.Status.RUNNING


func _act_board(_bb: BTBlackboard, delta: float) -> int:
	var car: Node3D = order_target
	if car == null or not is_instance_valid(car):
		give_order(ORDER_FOLLOW)
		return BTNode.Status.FAILURE
	var door: Vector3 = get_seat_door_point(car)
	var distance: float = _flat_distance(door, global_position)
	if distance <= BOARD_REACH_M or distance > BOARD_TELEPORT_M + 30.0:
		_enter_vehicle(car)
		return BTNode.Status.RUNNING
	_walk_to(door, profile.run_speed, delta, false)
	return BTNode.Status.RUNNING


# --- vehicle --------------------------------------------------------------------------------------------

## The player got into [param car]: following partners walk to their door and get in.
func board_vehicle(car: Node3D) -> void:
	if car == null or hit_left_s > 0.0:
		return
	if order != ORDER_FOLLOW and order != ORDER_BOARD:
		return
	# A motorcycle or a full car: he stays behind.
	if car is DrivableVehicle and (car as DrivableVehicle).find_free_seat() < 0:
		return
	if _flat_distance(car.global_position, global_position) > BOARD_TELEPORT_M:
		_enter_vehicle(car)
		return
	give_order(ORDER_BOARD, car.global_position, car)


## The player got out: riding partners get out at their door and follow again.
func leave_vehicle() -> void:
	if vehicle == null:
		if order == ORDER_BOARD:
			give_order(ORDER_FOLLOW)
		return
	var car: Node3D = vehicle
	vehicle = null
	visible = true
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	if is_instance_valid(car):
		global_position = get_seat_door_point(car)
		if car is DrivableVehicle:
			var seat: int = _seat
			(car as DrivableVehicle).release_person(self)
			global_position = (car as DrivableVehicle).get_exit_position(maxi(seat, 1))
	give_order(ORDER_FOLLOW)
	left_vehicle.emit(self, car)


## Door point of this partner's seat: Rafi the front passenger door, others the rear doors (+Z = front).
func get_seat_door_point(car: Node3D) -> Vector3:
	var side: float = maxf((car as DrivableVehicle).spec.width * 0.5 + 0.45, 1.4) if car is DrivableVehicle else 1.4
	var local: Vector3 = Vector3(-side, 0.0, 0.6) if partner_id == PartnerProfile.RAFI else Vector3(side * profile.follow_side, 0.0, -0.7)
	return car.global_transform * local


func _enter_vehicle(car: Node3D) -> void:
	vehicle = car
	order = ORDER_FOLLOW
	visible = false
	collision_layer = 0
	collision_mask = 0
	_stop()
	global_position = car.global_position
	if car is DrivableVehicle:
		var who: int = VehicleModel.Who.POLICE
		if partner_id == PartnerProfile.RAFI:
			who = VehicleModel.Who.RAFI
		elif partner_id == PartnerProfile.MEIR:
			who = VehicleModel.Who.MEIR
		_seat = (car as DrivableVehicle).seat_person(self, who, false, 1 if partner_id == PartnerProfile.RAFI else -1)
	boarded.emit(self, car)


# --- damage and reports -------------------------------------------------------------------------------

## Damage from a fight or a shot. At 0 the partner kneels for 20 s and comes back (never dies).
func take_hit(amount: float, _source: Node = null) -> void:
	if hit_left_s > 0.0:
		return
	health.take_damage(amount)


func _on_hit_down() -> void:
	hit_left_s = HIT_KNEEL_S
	model.crouching = false
	runner.reset()
	report("AI_PARTNER_HIT")
	combat.on_hit_down()
	hit_kneeling.emit(self)


## Says a line on the radio (subtitle always; a voice line when the VoiceBank has one).
func report(text_key: String, args: Dictionary = {}) -> void:
	var full: Dictionary = args.duplicate()
	if is_instance_valid(RadioSystem):
		full["player"] = RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT)
		full["unit"] = RadioSystem.get_call_sign(partner_id)
		RadioSystem.say(partner_id, text_key, RadioSystem.PRIORITY_NORMAL, full)
	reported.emit(self, text_key)


func _receive_praise() -> void:
	var hour: int = int(Time.get_ticks_msec() / 1000.0 / Constants.REAL_SECONDS_PER_GAME_HOUR)
	if hour != _well_done_hour:
		_well_done_hour = hour
		mood = mini(mood + WELL_DONE_MOOD, MOOD_MAX)


## A runner nearby: ask the player first (Y / N) when discipline says so, or chase at once.
func _watch_runners() -> void:
	if order != ORDER_FOLLOW or vehicle != null or hit_left_s > 0.0 or not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect == null or suspect.mode != Suspect.Mode.FLEE_FOOT or asked_runners.has(suspect.get_instance_id()):
			continue
		if _flat_distance(suspect.global_position, global_position) > RUNNER_NOTICE_M:
			continue
		_remember_runner(suspect.get_instance_id())
		if profile.discipline <= 3:
			report("AI_PARTNER_CHASING_ALONE")
			give_order(ORDER_PURSUE, suspect.global_position, suspect)
			return
		ask_to_chase(suspect)
		return


static func _remember_runner(instance_id: int) -> void:
	if asked_runners.size() > 64:
		for key: Variant in asked_runners.keys():
			if not is_instance_id_valid(int(key)):
				asked_runners.erase(key)
	asked_runners[instance_id] = true


## Opens the Y / N request "he's running – go after him?" (partD: own reports and requests).
func ask_to_chase(suspect: Suspect) -> int:
	var weak: WeakRef = weakref(suspect)
	var ask_again: bool = profile.discipline >= 6
	var timeout_acts: bool = profile.discipline <= 3
	last_request_id = RadioSystem.open_request(partner_id, "AI_REQ_CHASE", {"player": RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT)},
			-1.0, func(_id: int, result: StringName) -> void:
				var target: Suspect = weak.get_ref() as Suspect
				if not is_instance_valid(self) or target == null or not target.is_at_large():
					return
				if result == RadioSystem.RESULT_ACCEPTED or (result == RadioSystem.RESULT_TIMEOUT and timeout_acts):
					give_order(ORDER_PURSUE, target.global_position, target), ask_again)
	return last_request_id


# --- mission stage ------------------------------------------------------------------------------------

## Turns him to a point (a talk, a cut-scene).
func look_at_point(point: Vector3) -> void:
	_face(point - global_position)


## Puts him somewhere at once, looking along the transform's -Z.
func place_at(where: Transform3D) -> void:
	if vehicle != null:
		leave_vehicle()
	global_position = where.origin + Vector3.UP * 0.1
	velocity = Vector3.ZERO
	_desired_velocity = Vector3.ZERO
	_facing_yaw = where.basis.get_euler().y
	model.rotation.y = _facing_yaw
	steering.clear()


# --- helpers -------------------------------------------------------------------------------------------

func _should_take_cover() -> bool:
	if vehicle != null or order == ORDER_ARREST or order == ORDER_PURSUE or order == ORDER_TRANSPORT:
		return false
	var fighter: Suspect = _nearest_suspect_in_modes([Suspect.Mode.FIGHT], COMBAT_NOTICE_M)
	return fighter != null and fighter.combat.holds_weapon


func _nearest_suspect_in_modes(modes: Array, radius: float) -> Suspect:
	if not is_inside_tree():
		return null
	var best: Suspect = null
	var best_distance: float = radius
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect == null or not modes.has(suspect.mode) or not suspect.is_at_large():
			continue
		var distance: float = suspect.global_position.distance_to(global_position)
		if distance <= best_distance:
			best_distance = distance
			best = suspect
	return best


func _nearest_cuffed_suspect() -> Suspect:
	if not is_inside_tree():
		return null
	var best: Suspect = null
	var best_distance: float = INF
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect == null or not suspect.arrestable.is_arrested() or suspect.mode == Suspect.Mode.IN_VEHICLE:
			continue
		var distance: float = suspect.global_position.distance_to(global_position)
		if distance < best_distance:
			best_distance = distance
			best = suspect
	return best


func _nearest_police_car() -> Node3D:
	if not is_inside_tree():
		return null
	var best: Node3D = null
	var best_distance: float = 80.0
	for node: Node in get_tree().get_nodes_in_group(Suspect.POLICE_VEHICLES_GROUP):
		var car: Node3D = node as Node3D
		if car == null:
			continue
		var distance: float = car.global_position.distance_to(global_position)
		if distance < best_distance and RearDoorPoint.ensure(car).get_free_seats() > 0:
			best_distance = distance
			best = car
	return best


func _bystander_in_line(from: Vector3, to: Vector3) -> bool:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: Node3D = node as Node3D
		if other == null or other == self or not other.visible:
			continue
		if KidSafety.is_point_near_line(other.global_position + Vector3.UP, from, to, 0.8, 0.0):
			return true
	var player: Node3D = _get_player()
	if player != null and KidSafety.is_point_near_line(player.global_position + Vector3.UP, from, to, 0.8, 0.0):
		return true
	return false


func _player_is_down() -> bool:
	var player: Node3D = _get_player()
	if player == null:
		_player_down_s = 0.0
		return false
	var player_health: HealthComponent = player.get("health") as HealthComponent
	var down: bool = player_health != null and player_health.is_wounded
	if not down:
		_player_down_s = 0.0
	return down


func _station_point() -> Vector3:
	if is_instance_valid(MissionManager) and MissionManager.has_method("has_location") and MissionManager.has_location(STATION_LOCATION):
		return MissionManager.get_location_position(STATION_LOCATION)
	return station_position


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
	return camera.global_position if camera != null else global_position


func _facing_of(node: Node3D) -> Vector3:
	if node.has_method("get_facing"):
		var facing: Vector3 = node.call("get_facing") as Vector3
		if facing.length() > 0.01:
			return facing.normalized()
	var forward: Vector3 = -node.global_transform.basis.z
	forward.y = 0.0
	return forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD


## Horizontal facing of the body.
func get_facing() -> Vector3:
	return Vector3(-sin(_facing_yaw), 0.0, -cos(_facing_yaw))


func _walk_to(point: Vector3, speed: float, delta: float, replan: bool) -> void:
	if replan or steering.waypoints.is_empty() or _flat_distance(steering.waypoints[steering.waypoints.size() - 1], point) > 1.0:
		steering.set_goal(self, point)
	_desired_velocity = steering.desired_velocity(self, speed, delta, [get_rid()])
	if _desired_velocity.length() > 0.1:
		_face(_desired_velocity)


func _stop() -> void:
	_desired_velocity = Vector3.ZERO


func _face(direction: Vector3) -> void:
	if direction.length() > 0.01:
		_facing_yaw = atan2(-direction.x, -direction.z)


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _move(delta: float) -> void:
	if vehicle != null:
		if is_instance_valid(vehicle):
			global_position = vehicle.global_position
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
	if moving and model.pose != HumanModel.Pose.LOCOMOTION and hit_left_s <= 0.0:
		model.set_pose(HumanModel.Pose.LOCOMOTION)
	model.rotation.y = lerp_angle(model.rotation.y, _facing_yaw, 1.0 - exp(-TURN_RATE * delta))

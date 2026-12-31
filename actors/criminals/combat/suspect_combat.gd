class_name SuspectCombat
extends Node
## The fighting part of a Suspect (partE §1.5-§1.8, §2.1), child "Combat": his weapon and ammunition, cover, peeking
## and short bursts, being kept down by fire, going round the side, falling back behind smoke, morale - and what
## hits, tasers, spray, the baton and grenades do to him. Suspect calls think_fight() from its behaviour tree while
## he fights, frame() every frame (cheap) and forwards take_weapon_hit() / incapacitate() / ... here.
## Kids stop everything: he never fires with a boy, a passer-by or a no-shooting zone in the line (LineOfFire), and
## he does not start a fight inside such a zone. Nobody dies of a hit: health 0 = "wounded and out of action".

signal weapon_drawn
signal weapon_lost
signal phase_changed(phase: int)
signal gave_up

enum Phase { NONE, DRAW, TO_COVER, HIDE, PEEK, RELOAD, FLANK, OPEN }

const THINK_DECIDE_S: float = 1.0
const COVER_AGAIN_S: float = 3.0
const RETREAT_AGAIN_S: float = 9.0
const DRAW_S: float = 0.55
const RUN_FACTOR: float = 0.85
const BLIND_PEEKS_TO_MOVE: int = 3
const TARGET_LOST_S: float = 12.0
const MAX_TARGET_M: float = 60.0
const FLANK_DISTANCE_M: float = 8.5
const FLANK_DEG: float = 75.0
const COVER_FIRE_MISS_M: float = 0.9
## Share of bursts fired at a cover when nobody shows himself.
const COVER_FIRE_SHARE: float = 0.3
const RETREAT_MORALE: int = 55
const BATON_STAGGER_S: float = 0.6
const BATON_MORALE: int = -10
const BATON_FORGET_S: float = 6.0
const HIT_PAUSE_S: float = 0.8
const HOLD_FIRE_MORALE: int = 35
const SMOKE_THROW_M: float = 6.0
const RUNNER_DECIDE_S: float = 1.5
const RUNNER_CATCH_M: float = 15.0

var suspect: Suspect = null
var group: CombatGroup = null
var rig: GearRig = null
## EnemyWeapon id, and whether he still has it.
var weapon: StringName = EnemyWeapon.NONE
var holds_weapon: bool = false
var drawn: bool = false
var has_vest: bool = false
var rounds: int = 0
var magazines: int = 0
var smokes: int = 0
var base_morale: int = 40
var morale_events: int = 0
var suppression: float = 0.0
var phase: Phase = Phase.NONE
var target: Node3D = null
var has_cover: bool = false
var cover_low: bool = true
var cover_spot: Vector3 = Vector3.ZERO
var peek_point: Vector3 = Vector3.ZERO
var flank_side: float = 1.0
## Cannot do anything (flash, breach, spray wearing off).
var stunned_s: float = 0.0
## Reels from a hit: no shooting, no running.
var stagger_s: float = 0.0
var limps: bool = false
var arm_hurt: bool = false
var on_one_knee_s: float = 0.0
## He falls and gets up again (body hit) instead of staying down.
var gets_up: bool = false
var covers_eyes: bool = false
var shouts: int = 0
var tried_escape: bool = false
var severe: SevereInjury = null
## Why he was put down last (GearItemData id, &"tackle", &"dog" ...).
var last_cause: StringName = &""
var shots_fired: int = 0

var _tuning: CombatTuning = null
var _phase_s: float = 0.0
var _aim_s: float = 0.0
var _burst_left: int = 0
var _shot_s: float = 0.0
var _decide_s: float = 0.0
var _cover_s: float = 0.0
var _retreat_s: float = 0.0
var _seen_s: float = 0.0
var _blind_peeks: int = 0
var _join_s: float = -1.0
var _join_target: Node3D = null
var _baton_hits: int = 0
var _baton_s: float = 0.0
var _dog_counted: bool = false
var _reload_total_s: float = 1.0
var _nonlethal_down: bool = false
var _lost_told: bool = false
var _shots_at_peek: int = 0
var _burst_checked: bool = false
var _flank_goal: Vector3 = Vector3.ZERO
var _roll_severe: bool = false


func setup(for_suspect: Suspect) -> void:
	suspect = for_suspect
	_tuning = CombatTuning.get_default()
	var config: Dictionary = suspect.config
	base_morale = int(config["morale"]) + suspect.rng.randi_range(0, maxi(int(config["morale_spread"]), 0))
	has_vest = bool(config["vest"])
	smokes = int(config["smoke_grenades"])
	weapon = StringName(str(config["weapon"]))
	holds_weapon = bool(config["armed"]) and EnemyWeapon.has_gun(weapon)
	rounds = int(EnemyWeapon.get_number(weapon, "magazine"))
	magazines = int(config["magazines"]) if int(config["magazines"]) >= 0 else int(EnemyWeapon.get_number(weapon, "spare"))
	flank_side = 1.0 if suspect.rng.randf() < 0.5 else -1.0


func _ready() -> void:
	rig = GearRig.new()
	rig.name = "Rig"
	add_child(rig)
	rig.setup(suspect.model)
	if holds_weapon and EnemyWeapon.is_long(weapon):
		rig.set_back(EnemyWeapon.get_name_of(weapon, "model"))
	# A named group knows all its people from the start, so an alarm reaches the ones who still stand around.
	if not str(suspect.config.get("group", "")).is_empty():
		group = CombatGroup.for_suspect(suspect)
	CombatBus.get_bus().noise_made.connect(_on_noise)


func _exit_tree() -> void:
	if group != null:
		group.remove(suspect)
	if CombatBus.get_bus().noise_made.is_connected(_on_noise):
		CombatBus.get_bus().noise_made.disconnect(_on_noise)


# --- what he is -----------------------------------------------------------------------------------------------

## True when he can shoot at all: armed, allowed to, still has his weapon.
func can_shoot() -> bool:
	return holds_weapon and bool(suspect.config["armed"]) and bool(suspect.config["may_shoot"])


## True while he stands against the police with a weapon in his hand (shots at him are justified).
func is_armed_threat() -> bool:
	if not holds_weapon or suspect.health.is_wounded or not suspect.is_at_large() or PlayerGear.has_given_up(suspect):
		return false
	return drawn or suspect.mode == Suspect.Mode.FIGHT


func is_fighting() -> bool:
	return suspect.mode == Suspect.Mode.FIGHT and not suspect.health.is_wounded


func is_stunned() -> bool:
	return stunned_s > 0.0


## Running speed left (limping after a hit in the leg).
func speed_factor() -> float:
	if on_one_knee_s > 0.0 or stagger_s > 0.0 or stunned_s > 0.0:
		return 0.0
	return _tuning.leg_speed_factor if limps else 1.0


## Everybody's courage now (partE §1.6): his kind, what happened, and how things stand.
func get_morale() -> int:
	var morale: int = base_morale + morale_events
	if suspect.health.health < suspect.health.max_health:
		morale += _tuning.morale_self_hurt
	if bool(suspect.config["armed"]) and (not holds_weapon or (rounds <= 0 and magazines <= 0)):
		morale += _tuning.morale_no_ammo
	var officers: int = _count_officers(_tuning.morale_officer_radius_m)
	var friends: int = _count_friends(_tuning.morale_officer_radius_m)
	morale += _tuning.morale_per_extra_officer * maxi(officers - friends, 0)
	if group != null and group.is_boss_near(suspect):
		morale += _tuning.morale_boss_near
	if suspect.is_dog_near():
		morale += _tuning.morale_dog
	if _is_helicopter_near():
		morale += _tuning.morale_helicopter
	return morale


func change_morale(amount: int) -> void:
	morale_events += amount
	_decide_s = minf(_decide_s, 0.2)


func add_suppression(amount: float) -> void:
	suppression = clampf(suppression + amount, 0.0, 100.0)
	if suspect.mode == Suspect.Mode.IDLE and amount > 0.0:
		_react_to_attack(_nearest_officer())


# --- starting ------------------------------------------------------------------------------------------------

## Starts to fight [param against] (an ambush, an alarm, somebody shot at him). Unarmed men with little courage run
## instead. False when he is out of it already.
func begin(against: Node3D) -> bool:
	if suspect.health.is_wounded or PlayerGear.has_given_up(suspect) or not suspect.is_at_large() or suspect.mode in [Suspect.Mode.DRIVING, Suspect.Mode.IN_VEHICLE]:
		return false
	if suspect.mode == Suspect.Mode.FIGHT:
		return true
	target = against
	suspect.set_threat_origin(against.global_position if against != null else suspect.global_position - suspect.get_facing())
	suspect.enter_mode(Suspect.Mode.FIGHT if can_shoot() or float(suspect.config["courage"]) >= 0.75 else Suspect.Mode.FLEE_FOOT)
	return true


## A comrade called: joins after [param delay] seconds.
func join_fight(against: Node3D, delay: float) -> void:
	if _join_s < 0.0:
		_join_target = against
		_join_s = maxf(delay, 0.05)


## Called by Suspect when his mode turns to FIGHT, from whatever reason.
func on_fight_started() -> void:
	if group == null:
		group = CombatGroup.for_suspect(suspect)
	if target == null or not is_instance_valid(target):
		target = _nearest_officer()
	_seen_s = 0.0
	_decide_s = 0.4
	_cover_s = 0.0
	if can_shoot():
		CombatState.note_fight(suspect.global_position)
		if not drawn:
			_set_phase(Phase.DRAW, DRAW_S * DifficultyRules.enemy_reaction())
		else:
			_set_phase(Phase.NONE, 0.0)
	group.call_others(suspect, target)


## Suspect calls it while he stands around (IDLE): joining, ambushes ("hostile" men fire on sight).
func think_idle(delta: float) -> void:
	_tick(delta)
	if _join_s >= 0.0:
		_join_s -= delta
		if _join_s < 0.0:
			begin(_join_target if is_instance_valid(_join_target) else _nearest_officer())
			return
	if not bool(suspect.config["hostile"]):
		return
	_decide_s -= delta
	if _decide_s > 0.0:
		return
	_decide_s = 0.4
	var officer: Node3D = _nearest_officer()
	if officer != null and suspect.global_position.distance_to(officer.global_position) <= float(suspect.config["hostile_range_m"]) \
			and suspect.can_see_point(officer.global_position + Vector3.UP * 1.3):
		begin(officer)


# --- the fight -------------------------------------------------------------------------------------------------

## One think while he fights with a gun. Suspect falls back to fists when can_shoot() is false.
func think_fight(delta: float) -> void:
	_tick(delta)
	suspect.stop_walking()
	if stunned_s > 0.0 or stagger_s > 0.0 or on_one_knee_s > 0.0:
		group.give_token_back(suspect)
		return
	_pick_target(delta)
	if target == null:
		return
	CombatState.note_fight(suspect.global_position)
	_decide_s -= delta
	if _decide_s <= 0.0:
		_decide_s = THINK_DECIDE_S
		if _decide():
			return
	_phase_s -= delta
	_aim_s -= delta
	_shot_s -= delta
	_cover_s -= delta
	_retreat_s -= delta
	match phase:
		Phase.DRAW:
			_look_at_target()
			if _phase_s <= 0.0:
				_draw_weapon()
				_choose_place()
		Phase.TO_COVER:
			_walk_to_cover(delta)
		Phase.HIDE:
			_think_hide()
		Phase.PEEK:
			_think_peek(delta)
		Phase.RELOAD:
			_look_at_target()
			if _phase_s <= 0.0:
				magazines -= 1
				rounds = int(EnemyWeapon.get_number(weapon, "magazine"))
				_set_phase(Phase.HIDE, 0.4)
		Phase.FLANK:
			_think_flank(delta)
		Phase.OPEN:
			_think_open(delta)
		_:
			_choose_place()


# Morale: gives up, runs, falls back or goes on. True when he left the fight.
func _decide() -> bool:
	var morale: int = get_morale()
	var free_way: bool = not bool(suspect.config["stands_ground"]) and not limps and not suspect.is_cornered(target.global_position)
	var boss: bool = suspect.config["archetype"] == &"boss"
	match CombatMath.morale_decision(_tuning, morale, free_way, boss, tried_escape or suspect.has_tried_to_flee()):
		CombatMath.DECIDE_SURRENDER:
			give_up()
			return true
		CombatMath.DECIDE_FLEE:
			tried_escape = true
			_leave_fight()
			return true
	if morale < RETREAT_MORALE and _retreat_s <= 0.0 and phase != Phase.TO_COVER:
		_retreat_s = RETREAT_AGAIN_S
		_fall_back()
	return false


## Throws the weapon away, hands up (never by mistake: a clear movement). Counts as "a shooting prevented" when
## nobody fired in this encounter.
func give_up() -> void:
	if PlayerGear.has_given_up(suspect) or suspect.health.is_wounded:
		return
	suspect.enter_surrender()
	gave_up.emit()
	CombatBus.get_bus().fighter_surrendered.emit(suspect)


func _leave_fight() -> void:
	group.give_token_back(suspect)
	group.end_flank(suspect)
	if smokes > 0 and target != null and suspect.global_position.distance_to(target.global_position) < 30.0:
		throw_smoke()
	suspect.start_escape()


func _fall_back() -> void:
	if smokes > 0 and suspect.rng.randf() < _tuning.enemy_smoke_chance:
		throw_smoke()
	if _find_cover(1.0):
		_set_phase(Phase.TO_COVER, 6.0)


func _choose_place() -> void:
	if group.wants_flank(suspect) and _start_flank():
		return
	if _cover_s <= 0.0:
		_cover_s = COVER_AGAIN_S
		if not _find_cover(-0.4 if _blind_peeks >= BLIND_PEEKS_TO_MOVE else 0.0):
			has_cover = false
		_blind_peeks = 0
	if has_cover:
		_set_phase(Phase.TO_COVER, 6.0)
	else:
		_set_phase(Phase.OPEN, suspect.rng.randf_range(1.5, 3.0))


func _find_cover(away: float) -> bool:
	var space: PhysicsDirectSpaceState3D = suspect.get_world_3d().direct_space_state
	var found: Dictionary = CoverFinder.find(space, suspect.global_position, target.global_position, _tuning.enemy_cover_search_m,
			away, group.get_taken_spots(suspect), [suspect.get_rid()])
	if not bool(found["found"]):
		return false
	has_cover = true
	cover_spot = found["spot"] as Vector3
	cover_low = bool(found["low"])
	peek_point = found["peek"] as Vector3
	return true


func _walk_to_cover(delta: float) -> void:
	suspect.model.crouching = false
	if _flat(cover_spot, suspect.global_position) <= 0.45 or _phase_s <= 0.0:
		_go_down()
		return
	suspect.walk_to(cover_spot, float(suspect.config["flee_speed"]) * RUN_FACTOR * speed_factor(), delta)


# Behind the cover: waits a moment, reloads, or stays down while bullets keep coming.
func _go_down() -> void:
	group.give_token_back(suspect)
	suspect.model.crouching = cover_low
	_set_phase(Phase.HIDE, suspect.rng.randf_range(_tuning.enemy_hide_min_s, _tuning.enemy_hide_max_s) * DifficultyRules.enemy_reaction())


func _think_hide() -> void:
	_look_at_target()
	suspect.model.crouching = cover_low
	if not cover_low and _flat(cover_spot, suspect.global_position) > 0.35:
		suspect.walk_to(cover_spot, float(suspect.config["walk_speed"]) * 1.6, Constants.AI_NEAR_TICK_S)
		_look_at_target()
	if suppression >= _tuning.suppression_pinned:
		# Nobody leaves cover under such fire for three seconds: the moment for a partner to go round.
		_phase_s = maxf(_phase_s, _tuning.pinned_s)
		suppression = _tuning.suppression_pinned - 1.0
	if rounds <= 0:
		if magazines > 0:
			_start_reload()
			return
		if _phase_s <= 0.0:
			change_morale(0)
			_phase_s = 1.0
		return
	if _phase_s > 0.0:
		return
	var space: PhysicsDirectSpaceState3D = suspect.get_world_3d().direct_space_state
	if not CoverFinder.is_covered(space, cover_spot, target.global_position, [suspect.get_rid()]):
		_cover_s = 0.0
		_choose_place()
		return
	if group.wants_flank(suspect) and _start_flank():
		return
	if not group.take_token(suspect):
		_phase_s = suspect.rng.randf_range(0.4, 1.0)
		return
	_aim_s = _tuning.enemy_aim_delay_s * DifficultyRules.enemy_reaction()
	_burst_left = int(EnemyWeapon.get_number(weapon, "burst", 1.0))
	_set_phase(Phase.PEEK, _tuning.enemy_peek_s + _aim_s)


func _think_peek(delta: float) -> void:
	suspect.model.crouching = false
	if not cover_low and _flat(peek_point, suspect.global_position) > 0.3:
		suspect.walk_to(peek_point, float(suspect.config["walk_speed"]) * 1.8, delta)
	_look_at_target()
	if suppression >= _tuning.suppression_duck or _phase_s <= 0.0 or rounds <= 0:
		if shots_fired == _shots_at_peek:
			_blind_peeks += 1
		if _blind_peeks >= BLIND_PEEKS_TO_MOVE:
			_cover_s = 0.0
			_choose_place()
			return
		_go_down()
		return
	_shoot_bursts()


func _shoot_bursts() -> void:
	if _aim_s > 0.0 or _shot_s > 0.0:
		return
	if _burst_left <= 0:
		_burst_left = int(EnemyWeapon.get_number(weapon, "burst", 1.0))
		_shot_s = suspect.rng.randf_range(0.6, 1.1)
		_burst_checked = false
		return
	if not _burst_checked:
		_burst_checked = true
		var exposed: Node3D = find_exposed_target()
		if exposed != null:
			target = exposed
		elif suspect.rng.randf() > COVER_FIRE_SHARE:
			# Everybody is behind something: he waits for a head instead of emptying the magazine into a crate.
			_burst_left = 0
			_shot_s = 0.35
			return
	_shot_s = EnemyWeapon.get_number(weapon, "interval_s", 0.5) * suspect.rng.randf_range(0.9, 1.35)
	_burst_left -= 1
	if not suspect.try_shoot(target):
		# No clear line: waits and looks again, never "tries anyway".
		_burst_left = 0
		_shot_s = 0.5


# No cover anywhere near: goes down on one knee and shoots from there, then looks for a place again.
func _think_open(delta: float) -> void:
	_look_at_target()
	suspect.model.crouching = true
	if rounds <= 0:
		if magazines > 0:
			_start_reload()
		else:
			change_morale(0)
		return
	if _phase_s <= 0.0:
		_choose_place()
		return
	if suppression >= _tuning.suppression_duck or not group.take_token(suspect):
		# Moves sideways while others shoot.
		var side: Vector3 = (target.global_position - suspect.global_position).cross(Vector3.UP).normalized() * flank_side
		suspect.model.crouching = false
		suspect.walk_to(suspect.global_position + side * 3.0, float(suspect.config["walk_speed"]) * 1.7, delta)
		_look_at_target()
		return
	_shoot_bursts()


func _start_flank() -> bool:
	var from_target: Vector3 = suspect.global_position - target.global_position
	from_target.y = 0.0
	var goal: Vector3 = target.global_position + from_target.normalized().rotated(Vector3.UP, deg_to_rad(FLANK_DEG) * flank_side) * FLANK_DISTANCE_M
	if NoShootZone.find_at(goal, suspect.get_tree()) != null:
		group.end_flank(suspect)
		return false
	suspect.steering.set_goal(suspect, goal)
	_flank_goal = goal
	_set_phase(Phase.FLANK, 9.0)
	return true


func _think_flank(delta: float) -> void:
	suspect.model.crouching = false
	if _phase_s <= 0.0 or suppression >= _tuning.suppression_duck or _flat(_flank_goal, suspect.global_position) < 2.0:
		group.end_flank(suspect)
		_cover_s = 0.0
		_choose_place()
		return
	suspect.walk_to(_flank_goal, float(suspect.config["flee_speed"]) * RUN_FACTOR * speed_factor(), delta)


func _start_reload() -> void:
	group.give_token_back(suspect)
	suspect.model.crouching = cover_low or not has_cover
	_reload_total_s = EnemyWeapon.get_number(weapon, "reload_s", 2.5) * DifficultyRules.enemy_reaction()
	CombatAudio.play_at(suspect, EnemyWeapon.get_name_of(weapon, "reload_sound"), suspect.global_position + Vector3.UP, -3.0)
	_set_phase(Phase.RELOAD, _reload_total_s)


## Smoke between him and the police, to get away behind it.
func throw_smoke() -> void:
	if smokes <= 0 or target == null:
		return
	smokes -= 1
	var from: Vector3 = suspect.global_position + Vector3.UP * 1.6
	var to: Vector3 = suspect.global_position + (target.global_position - suspect.global_position).normalized() * SMOKE_THROW_M
	ThrownItem.launch(suspect.get_parent(), GearCatalog.get_item(GearCatalog.SMOKE), from, CombatMath.throw_velocity(from, to), suspect)
	CombatAudio.play_at(suspect, &"throw", from)


func _pick_target(delta: float) -> void:
	_seen_s += delta
	if target != null and (not is_instance_valid(target) or not _is_valid_target(target)):
		target = null
	var best: Node3D = target
	var best_score: float = INF
	for officer: Node3D in _get_officers():
		if not _is_valid_target(officer):
			continue
		var distance: float = officer.global_position.distance_to(suspect.global_position)
		var score: float = distance - (4.0 if officer == target else 0.0)
		if score < best_score:
			best_score = score
			best = officer
	target = best
	if target != null and suspect.can_see_point(target.global_position + Vector3.UP * 1.3):
		_seen_s = 0.0
	if target == null or _seen_s > TARGET_LOST_S:
		# Everybody is down or gone: no shot at a man on the ground, he uses the moment to get away.
		target = null
		suspect.start_escape()


## The nearest officer he could really hit now (not behind a crate or a car), or null.
func find_exposed_target() -> Node3D:
	var space: PhysicsDirectSpaceState3D = suspect.get_world_3d().direct_space_state
	var muzzle: Vector3 = suspect.global_position + Vector3.UP * 1.4
	var best: Node3D = null
	var best_score: float = INF
	for officer: Node3D in _get_officers():
		if not _is_valid_target(officer):
			continue
		var distance: float = officer.global_position.distance_to(suspect.global_position)
		var score: float = distance - (5.0 if officer == target else 0.0)
		if score < best_score and Ballistics.has_line(space, muzzle, officer.global_position + Vector3.UP * (0.75 if _is_low(officer) else 1.2),
				[suspect.get_rid()], true):
			best_score = score
			best = officer
	return best


func _is_valid_target(node: Node3D) -> bool:
	if node == null or not node.is_inside_tree() or node.global_position.distance_to(suspect.global_position) > MAX_TARGET_M:
		return false
	var node_health: HealthComponent = node.get("health") as HealthComponent
	if node_health != null and node_health.is_wounded:
		return false
	if node is Partner and (node as Partner).hit_left_s > 0.0:
		return false
	return node.is_visible_in_tree()


func _get_officers() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for group_name: StringName in [Suspect.PLAYER_GROUP, Suspect.OFFICERS_GROUP]:
		for node: Node in suspect.get_tree().get_nodes_in_group(group_name):
			var officer: Node3D = node as Node3D
			if officer != null and officer.process_mode != Node.PROCESS_MODE_DISABLED and not out.has(officer):
				out.append(officer)
	return out


func _nearest_officer() -> Node3D:
	var best: Node3D = null
	var best_distance: float = MAX_TARGET_M * 1.5
	for officer: Node3D in _get_officers():
		var distance: float = officer.global_position.distance_to(suspect.global_position)
		if officer.visible and distance < best_distance:
			best_distance = distance
			best = officer
	return best


func _count_officers(radius: float) -> int:
	var count: int = 0
	for officer: Node3D in _get_officers():
		if officer.visible and officer.global_position.distance_to(suspect.global_position) <= radius:
			count += 1
	return count


# Everybody on his side who can still fight (also men who have not joined yet).
func _count_friends(radius: float) -> int:
	var count: int = 0
	for node: Node in suspect.get_tree().get_nodes_in_group(Suspect.GROUP):
		var other: Suspect = node as Suspect
		if other != null and other.is_at_large() and not other.health.is_wounded and not PlayerGear.has_given_up(other) \
				and other.global_position.distance_to(suspect.global_position) <= radius:
			count += 1
	return maxi(count, 1)


func _is_helicopter_near() -> bool:
	for node: Node in suspect.get_tree().get_nodes_in_group(&"police_helicopters"):
		var machine: Node3D = node as Node3D
		if machine != null and _flat(machine.global_position, suspect.global_position) <= 45.0:
			return true
	return false


func _look_at_target() -> void:
	if target != null:
		suspect.face_point(target.global_position)


func _draw_weapon() -> void:
	drawn = true
	rig.set_back(&"")
	rig.set_hand(EnemyWeapon.get_name_of(weapon, "model"))
	CombatAudio.play_at(suspect, &"click", suspect.global_position + Vector3.UP)
	weapon_drawn.emit()


func _set_phase(next: Phase, seconds: float) -> void:
	phase = next
	_phase_s = seconds
	if next == Phase.PEEK:
		_shots_at_peek = shots_fired
	phase_changed.emit(next)


# --- shooting ---------------------------------------------------------------------------------------------------

## Fires one round at [param at_target] (Suspect.try_shoot checks who may shoot). Returns a dictionary {fired, hit,
## reason}. The line is checked with the same rules as the player's; a miss goes past him or into his cover.
func fire_round(at_target: Node3D) -> Dictionary:
	var crouched: bool = suspect.model.crouching
	var muzzle: Vector3 = suspect.global_position + Vector3.UP * (0.95 if crouched else 1.4) + suspect.get_facing() * 0.4
	var target_low: bool = _is_low(at_target)
	var aim: Vector3 = at_target.global_position + Vector3.UP * (0.75 if target_low else 1.2)
	var blocker: StringName = LineOfFire.get_enemy_blocker(muzzle, aim, suspect, at_target)
	if blocker != LineOfFire.CLEAR:
		return {"fired": false, "hit": false, "reason": &"kid_in_line" if blocker == LineOfFire.KID else blocker}
	var space: PhysicsDirectSpaceState3D = suspect.get_world_3d().direct_space_state
	var distance: float = muzzle.distance_to(aim)
	var speed: float = 0.0
	if at_target is CharacterBody3D:
		speed = Vector2((at_target as CharacterBody3D).velocity.x, (at_target as CharacterBody3D).velocity.z).length()
	var chance: float = CombatMath.enemy_hit_chance(_tuning, float(suspect.config["shoot_hit_chance"]), distance, speed, target_low,
			suppression, SmokeCloud.is_between(muzzle, aim), DifficultyRules.enemy_accuracy())
	var wants_hit: bool = suspect.rng.randf() < chance
	var direction: Vector3 = (aim - muzzle).normalized()
	if not wants_hit:
		var side: Vector3 = direction.cross(Vector3.UP).normalized() * (1.0 if suspect.rng.randf() < 0.5 else -1.0)
		var past: Vector3 = aim + side * suspect.rng.randf_range(0.55, COVER_FIRE_MISS_M) + Vector3.UP * suspect.rng.randf_range(0.0, 0.7)
		direction = (past - muzzle).normalized()
	var trace: Dictionary = Ballistics.trace(space, muzzle, direction, 90.0, [suspect.get_rid()], suspect.rng, _tuning.damage_body_vest * 1.5)
	var person: Node3D = trace["person"] as Node3D
	if person != null and person != at_target and float(trace["distance"]) < distance and LineOfFire.is_near_line(person.global_position, muzzle, aim):
		return {"fired": false, "hit": false, "reason": &"friend_in_line"}
	rounds = maxi(rounds - 1, 0)
	shots_fired += 1
	var hit: bool = wants_hit and person == at_target
	var end: Vector3 = trace["point"] as Vector3
	_show_shot(muzzle, end, trace)
	CombatState.note_enemy_shot(suspect.global_position)
	CombatBus.get_bus().noise_made.emit(muzzle, 60.0, suspect)
	CombatBus.get_bus().shot_fired.emit(suspect, true, muzzle, end, true)
	if hit:
		var damage: float = float(suspect.config["shoot_damage"])
		if damage <= 0.0:
			damage = EnemyWeapon.get_number(weapon, "damage", 12.0)
		_deal(at_target, damage)
	elif at_target.has_method("on_near_miss") and Geometry3D.get_closest_point_to_segment(aim, muzzle, end).distance_to(aim) <= _tuning.near_miss_m:
		at_target.call("on_near_miss", muzzle)
	return {"fired": true, "hit": hit, "reason": &"", "from": muzzle, "to": end}


func _deal(victim: Node3D, damage: float) -> void:
	if victim.has_method("take_shot"):
		victim.call("take_shot", damage, suspect)
	elif victim.has_method("take_hit"):
		victim.call("take_hit", damage, suspect)
	elif victim.has_method("on_bullet"):
		victim.call("on_bullet", damage, suspect.global_position)


func _show_shot(muzzle: Vector3, end: Vector3, trace: Dictionary) -> void:
	CombatAudio.play_at(suspect, EnemyWeapon.get_name_of(weapon, "sound"), muzzle)
	CombatFx.show_shot(suspect, rig, end, trace, EnemyWeapon.get_number(weapon, "flash", 1.0))


static func _is_low(person: Node3D) -> bool:
	if person is PlayerController:
		return (person as PlayerController).crouching and not (person as PlayerController).is_peeking()
	var body_model: HumanModel = person.get("model") as HumanModel
	return body_model != null and body_model.crouching


# --- hits and non-lethal tools (partE §2.1, §1.8) ---------------------------------------------------------------

## A round reached him. Arm: he drops the weapon. Leg: down on one knee, then he limps. Vest: he reels. Body: he
## falls. Health 0 = wounded and out of action (rarely badly: SevereInjury).
func take_weapon_hit(info: HitInfo) -> void:
	if suspect.health.is_wounded or suspect.arrestable.is_arrested() or suspect.arrestable.state == ArrestableComponent.State.SURRENDERED \
			or suspect.arrestable.state == ArrestableComponent.State.KNEELING:
		return
	if info.non_lethal:
		change_morale(_tuning.morale_grenade)
		incapacitate(maxf(info.stun_s, 2.0), info.item_id, info.source)
		return
	last_cause = info.item_id
	_nonlethal_down = false
	var damage: float = CombatMath.zone_damage(_tuning, info.zone, has_vest) * info.damage_factor
	var will_fall: bool = suspect.health.health - damage <= 0.0
	_roll_severe = will_fall and not has_vest and not info.never_severe
	suspect.health.take_damage(damage)
	CombatBus.get_bus().suspect_hit.emit(suspect, info.zone, info.item_id)
	if suspect.health.is_wounded:
		return
	match info.zone:
		CombatMath.ZONE_ARM:
			arm_hurt = true
			drop_weapon(suspect.get_facing().rotated(Vector3.UP, suspect.rng.randf_range(-1.0, 1.0)))
			stagger_s = HIT_PAUSE_S
		CombatMath.ZONE_LEG:
			limps = true
			on_one_knee_s = _tuning.leg_kneel_s
		_:
			if has_vest:
				stagger_s = _tuning.vest_stagger_s
			else:
				gets_up = true
				suspect.arrestable.force_down(_tuning.body_down_s, true)
				CombatAudio.play_at(suspect, &"body_drop", suspect.global_position)
	_decide_s = 0.3
	if suspect.mode == Suspect.Mode.IDLE:
		_react_to_attack(info.source)
	elif not holds_weapon and suspect.mode == Suspect.Mode.FIGHT:
		_give_up_or_run()


## True when the fall that just happened makes him "badly hurt" (8 %, partE §2.3).
func roll_severe() -> bool:
	if not _roll_severe:
		return false
	_roll_severe = false
	return suspect.rng.randf() < _tuning.severe_chance


## Taser, rubber round, spray, dog, stun: on the ground for [param seconds], no wound, never badly hurt.
func incapacitate(seconds: float, cause: StringName, by: Node3D) -> void:
	if suspect.health.is_wounded or suspect.arrestable.is_arrested() or suspect.arrestable.is_child or suspect.mode == Suspect.Mode.IN_VEHICLE:
		return
	if suspect.mode == Suspect.Mode.IDLE and by != null:
		target = by
	last_cause = cause
	gets_up = false
	_nonlethal_down = true
	covers_eyes = cause == GearCatalog.SPRAY
	drop_weapon(suspect.get_facing())
	if suspect.arrestable.force_down(seconds, true):
		CombatAudio.play_at(suspect, &"body_drop", suspect.global_position, -4.0)
		CombatBus.get_bus().suspect_neutralized.emit(suspect, cause, true)
		if group != null:
			group.on_member_lost(suspect)


## One blow of the baton; the third puts him down. Someone with a gun pointed at you is a bad idea to go to.
func take_baton_hit(by: Node3D, hits_to_stop: int, stun_s: float) -> void:
	if suspect.health.is_wounded or suspect.arrestable.is_arrested() or suspect.arrestable.is_child:
		return
	_baton_hits += 1
	_baton_s = BATON_FORGET_S
	stagger_s = BATON_STAGGER_S
	change_morale(BATON_MORALE)
	if _baton_hits >= hits_to_stop:
		_baton_hits = 0
		incapacitate(stun_s, GearCatalog.BATON, by)
	elif suspect.mode == Suspect.Mode.IDLE:
		_react_to_attack(by)


## A light in the eyes, a flash: hands before the face, no shooting.
func blind(seconds: float) -> void:
	if suspect.health.is_wounded or PlayerGear.has_given_up(suspect):
		return
	stunned_s = maxf(stunned_s, seconds)
	covers_eyes = true
	if group != null:
		group.give_token_back(suspect)


## A grenade went off near him.
func on_grenade(kind: StringName, stun_s: float, morale: int) -> void:
	change_morale(morale if morale != 0 else _tuning.morale_grenade)
	if kind == &"stun":
		blind(stun_s)
	else:
		add_suppression(60.0)


## The door flew open (battering ram): a second of surprise.
func on_breach() -> void:
	change_morale(_tuning.morale_breach)
	blind(1.0)
	covers_eyes = false


## A police dog barks at him or stands before him (once per man).
func on_dog_bark() -> void:
	if not _dog_counted:
		_dog_counted = true
		change_morale(_tuning.morale_dog / 2)


## The dog got hold of his sleeve: down for [param seconds].
func dog_takedown(seconds: float, by: Node3D) -> void:
	incapacitate(seconds, &"dog", by)


## "Police! Don't move!" while he fights: three times, each time less (partE §1.6). A partner's shout from another
## side takes a little more.
func on_shout(from_partner: bool) -> void:
	if from_partner:
		change_morale(_tuning.morale_partner_shout)
	elif shouts < _tuning.morale_shouts.size():
		change_morale(_tuning.morale_shouts[shouts])
		shouts += 1
	_decide_s = 0.15


## The player ordered "don't shoot": the pressure drops and whoever has had enough puts his hands up.
func on_hold_fire() -> void:
	if not is_fighting():
		return
	suppression = 0.0
	if get_morale() < HOLD_FIRE_MORALE and suspect.config["archetype"] != &"boss":
		give_up()


## The weapon leaves his hand and lies on the ground as evidence.
func drop_weapon(direction: Vector3 = Vector3.ZERO) -> void:
	if not holds_weapon:
		return
	holds_weapon = false
	drawn = false
	suspect.threat.has_weapon = false
	rig.set_hand(&"")
	rig.set_back(&"")
	if suspect.is_inside_tree() and suspect.get_parent() != null:
		var from: Vector3 = suspect.global_position + Vector3.UP * 1.0 + suspect.get_facing() * 0.35
		DroppedWeapon.drop(suspect.get_parent(), EnemyWeapon.get_name_of(weapon, "model"), from,
				direction if direction != Vector3.ZERO else suspect.get_facing(), suspect.suspect_id)
	weapon_lost.emit()


## Suspect reports every change of his arrest state here.
func on_state_changed(new_state: int, old_state: int) -> void:
	match new_state:
		ArrestableComponent.State.SURRENDERED:
			var was_armed: bool = holds_weapon
			drop_weapon()
			if group != null:
				group.on_member_lost(suspect)
			if was_armed and CombatState.encounter_shots == 0:
				CombatBus.get_bus().shot_prevented.emit(suspect)
		ArrestableComponent.State.DOWN:
			if old_state != ArrestableComponent.State.DOWN and not gets_up and not _nonlethal_down:
				# A tackle: whatever he held slides away.
				drop_weapon()
				CombatBus.get_bus().suspect_neutralized.emit(suspect, &"tackle", true)
			if group != null:
				group.give_token_back(suspect)
		ArrestableComponent.State.KNEELING:
			covers_eyes = false
			if gets_up and not suspect.health.is_wounded:
				gets_up = false
				_after_fall()
		ArrestableComponent.State.CUFFED:
			stunned_s = 0.0
			covers_eyes = false
			drop_weapon()
			if group != null and not _lost_told:
				group.on_member_lost(suspect)
			_lost_told = true


## Suspect tells when his health reached 0.
func on_wounded() -> void:
	drop_weapon(suspect.get_facing())
	stagger_s = 0.0
	on_one_knee_s = 0.0
	stunned_s = 0.0
	if group != null and not _lost_told:
		_lost_told = true
		group.on_member_lost(suspect)
	CombatBus.get_bus().suspect_neutralized.emit(suspect, last_cause, false)


# He fell and has had three seconds on the ground: up again if he still has the heart and the weapon.
func _after_fall() -> void:
	if can_shoot() and get_morale() >= _tuning.morale_flee:
		suspect.enter_mode.call_deferred(Suspect.Mode.FIGHT)


func _give_up_or_run() -> void:
	if get_morale() < _tuning.morale_flee and suspect.is_cornered(suspect.get_threat_origin()) or limps:
		give_up()
	else:
		suspect.start_escape()


func _react_to_attack(source: Node3D) -> void:
	if suspect.mode != Suspect.Mode.IDLE or suspect.arrestable.state != ArrestableComponent.State.FREE:
		return
	begin(source if source != null else _nearest_officer())


# Gunfire nearby: armed men look for the police, the others run.
func _on_noise(at: Vector3, radius: float, source: Node3D) -> void:
	if radius < 40.0 or suspect.mode != Suspect.Mode.IDLE or not suspect.is_inside_tree() or source == suspect:
		return
	if suspect.global_position.distance_to(at) > minf(radius, 50.0) or not bool(suspect.config["reacts_to_shots"]):
		return
	var officer: Node3D = _nearest_officer()
	if officer != null and _join_s < 0.0:
		join_fight(officer, suspect.rng.randf_range(0.2, 0.9))


# --- per frame -----------------------------------------------------------------------------------------------------

func _tick(delta: float) -> void:
	suppression = maxf(0.0, suppression - _tuning.suppression_decay_per_s * delta)
	stunned_s = maxf(0.0, stunned_s - delta)
	stagger_s = maxf(0.0, stagger_s - delta)
	on_one_knee_s = maxf(0.0, on_one_knee_s - delta)
	_baton_s = maxf(0.0, _baton_s - delta)
	if _baton_s <= 0.0:
		_baton_hits = 0
	if stunned_s <= 0.0 and covers_eyes and suspect.arrestable.state != ArrestableComponent.State.DOWN:
		covers_eyes = false


## Timers for the other behaviours (running, hiding): Suspect calls it when he thinks and is not fighting.
func think_other(delta: float) -> void:
	_tick(delta)
	if suspect.mode != Suspect.Mode.FLEE_FOOT or not tried_escape:
		return
	_decide_s -= delta
	if _decide_s <= 0.0:
		_decide_s = RUNNER_DECIDE_S
		_decide_running()


# On the run: with no way out he gives up when he has had enough, or turns round and fights if he still can.
func _decide_running() -> void:
	var officer: Node3D = _nearest_officer()
	if officer == null:
		return
	var distance: float = _flat(officer.global_position, suspect.global_position)
	var morale: int = get_morale()
	if suspect.knows_his_way and not limps:
		return
	if distance > RUNNER_CATCH_M or not (limps or suspect.is_cornered(officer.global_position)):
		return
	if morale < _tuning.morale_flee:
		give_up()
	elif can_shoot() and drawn:
		target = officer
		suspect.enter_mode(Suspect.Mode.FIGHT)


## Arms and head for what he does now (every frame, only numbers).
func update_pose() -> void:
	var model: HumanModel = suspect.model
	var overlay: int = HumanOverlay.Kind.NONE
	if covers_eyes:
		overlay = HumanOverlay.Kind.COVER_EYES
		model.overlay_t = fmod(CombatState.now() * 0.6, 1.0)
	elif suspect.arrestable.state == ArrestableComponent.State.FREE or suspect.arrestable.state == ArrestableComponent.State.FLEEING:
		if arm_hurt:
			overlay = HumanOverlay.Kind.HOLD_ARM
		elif drawn and suspect.mode == Suspect.Mode.FIGHT:
			var long: bool = EnemyWeapon.is_long(weapon)
			overlay = HumanOverlay.Kind.READY_LONG if long else HumanOverlay.Kind.READY_PISTOL
			if phase == Phase.PEEK or phase == Phase.OPEN:
				overlay = HumanOverlay.Kind.AIM_LONG if long else HumanOverlay.Kind.AIM_PISTOL
				model.aim_pitch_deg = _aim_pitch()
			elif phase == Phase.RELOAD:
				overlay = HumanOverlay.Kind.RELOAD_LONG if long else HumanOverlay.Kind.RELOAD_PISTOL
				model.overlay_t = 1.0 - clampf(_phase_s / maxf(_reload_total_s, 0.1), 0.0, 1.0)
	model.overlay = overlay


func _aim_pitch() -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	var to_target: Vector3 = target.global_position - suspect.global_position
	return rad_to_deg(atan2(to_target.y, Vector2(to_target.x, to_target.z).length()))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

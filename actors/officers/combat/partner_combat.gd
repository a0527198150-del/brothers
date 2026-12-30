class_name PartnerCombat
extends Node
## How partners and recruited officers fight (partE §1.7, §1.10, §2.5), child "Combat" of a Partner: from behind
## cover, at arms and legs only, never with a kid, a passer-by or a comrade in the line, never at a man without a
## weapon; a man of little courage stays down while the other side shoots. "Don't shoot" stops it, "cover me" makes
## it denser. After a fight the nearest one gives first aid (Rafi first) and they cuff whoever the player does not.
## Rafi, Meir and Raam never die or leave: 20 seconds on one knee. A recruited officer who is hit down goes to the
## hospital: CombatBus.officer_injured(id, level).

signal fired(target: Node3D, hit: bool)

enum Phase { HIDE, PEEK, RELOAD }

## Partners get their pistols back with the station's equipment (mission 0.3, canon §3).
const ARMED_FROM_MISSION: StringName = &"m_0_3"
const MAGAZINE: int = 15
const RELOAD_S: float = 2.4
const HIDE_MIN_S: float = 1.6
const HIDE_MAX_S: float = 3.4
const PEEK_S: float = 1.7
const AIM_S: float = 0.6
const SHOT_GAP_S: float = 0.55
const RANGE_M: float = 34.0
const FIGHT_MEMORY_S: float = 120.0
const TIDY_RADIUS_M: float = 18.0
const TIDY_AFTER_S: float = 5.0
const AID_RADIUS_M: float = 40.0
const AID_REACH_M: float = 1.5
const LEVEL_LIGHT: StringName = &"light"
const LEVEL_WOUNDED: StringName = &"wounded"
const LEVEL_SEVERE: StringName = &"severe"
const LEVEL_LIGHT_SHARE: float = 0.6
const LEVEL_WOUNDED_SHARE: float = 0.3
const WAITING_GROUP: StringName = &"waiting_for_medics"

## Suspects a partner is on the way to cuff (instance id -> partner id), so two do not run to one.
static var _claimed: Dictionary = {}

var partner: Partner = null
var rig: GearRig = null
## null = by mission progress; set by tests and missions.
var armed_override: Variant = null
var rounds: int = MAGAZINE
var phase: Phase = Phase.HIDE
var has_cover: bool = false
var cover_low: bool = true
var cover_spot: Vector3 = Vector3.ZERO
var peek_point: Vector3 = Vector3.ZERO
## A recruited officer on his way to the hospital.
var out_of_action: bool = false
var injury_level: StringName = &""
var shots_fired: int = 0

var _tuning: CombatTuning = null
var _phase_s: float = 0.0
var _aim_s: float = 0.0
var _shot_s: float = 0.0
var _cover_s: float = 0.0
var _last_fight_s: float = -1000.0
var _aid_s: float = 0.0
var _injury: SevereInjury = null
var _tidy_s: float = 0.0


func setup(for_partner: Partner) -> void:
	partner = for_partner
	_tuning = CombatTuning.get_default()


func _ready() -> void:
	rig = GearRig.new()
	rig.name = "Rig"
	add_child(rig)
	rig.setup(partner.model)
	rig.set_holster(is_armed())
	if is_instance_valid(MissionManager):
		MissionManager.mission_completed.connect(func(_id: StringName) -> void: rig.set_holster(is_armed()))


## True once he carries his service pistol.
func is_armed() -> bool:
	if armed_override != null:
		return bool(armed_override)
	return is_instance_valid(MissionManager) and MissionManager.is_completed(ARMED_FROM_MISSION)


## Skill 0..1 up close, from the officer card (partD: marksmanship 1-10).
func get_skill() -> float:
	return clampf(0.14 + 0.05 * float(partner.profile.marksmanship), 0.1, 0.7)


## One think behind his cover while [param fighter] fights with a gun.
func think(fighter: Suspect, delta: float) -> void:
	_last_fight_s = CombatState.now()
	CombatState.note_fight(fighter.global_position)
	_phase_s -= delta
	_aim_s -= delta
	_shot_s -= delta
	_cover_s -= delta
	var space: PhysicsDirectSpaceState3D = partner.get_world_3d().direct_space_state
	if _cover_s <= 0.0 or (has_cover and phase == Phase.HIDE and not CoverFinder.is_covered(space, cover_spot, fighter.global_position, [partner.get_rid()])):
		_cover_s = 4.0
		_find_cover(space, fighter)
	if has_cover and phase != Phase.PEEK and _flat(cover_spot, partner.global_position) > 0.6:
		partner.model.crouching = false
		partner.walk_to(cover_spot, partner.profile.run_speed, delta)
		_phase_s = maxf(_phase_s, 0.5)
		return
	partner.stop_walking()
	partner.face_point(fighter.global_position)
	match phase:
		Phase.HIDE:
			partner.model.crouching = cover_low or not has_cover
			if rounds <= 0:
				phase = Phase.RELOAD
				_phase_s = RELOAD_S
				CombatAudio.play_at(partner, &"reload_pistol", partner.global_position + Vector3.UP, -4.0)
			elif _phase_s <= 0.0 and _may_fire() and _dares(fighter):
				phase = Phase.PEEK
				_phase_s = PEEK_S
				_aim_s = AIM_S
		Phase.RELOAD:
			partner.model.crouching = true
			if _phase_s <= 0.0:
				rounds = MAGAZINE
				_hide()
		Phase.PEEK:
			partner.model.crouching = not has_cover
			if has_cover and not cover_low and _flat(peek_point, partner.global_position) > 0.3:
				partner.walk_to(peek_point, partner.profile.walk_speed * 1.8, delta)
				partner.face_point(fighter.global_position)
			if _phase_s <= 0.0 or not _may_fire():
				_hide()
			elif _aim_s <= 0.0 and _shot_s <= 0.0:
				_shot_s = SHOT_GAP_S
				shoot_at(fighter)


## The fight is over: weapon away.
func stand_down() -> void:
	if phase != Phase.HIDE or has_cover:
		phase = Phase.HIDE
		has_cover = false
		_cover_s = 0.0


func _hide() -> void:
	phase = Phase.HIDE
	var wait: float = partner.rng.randf_range(HIDE_MIN_S, HIDE_MAX_S)
	if partner.order == Partner.ORDER_COVER_ME:
		wait *= 0.5
	_phase_s = wait


func _may_fire() -> bool:
	return is_armed() and not partner.hold_fire


# Little courage: stays down until the other side has to keep its head down too.
func _dares(fighter: Suspect) -> bool:
	if partner.profile.courage >= 5:
		return true
	return fighter.combat.suppression >= 25.0 or CombatState.now() - CombatState.last_enemy_shot_s > 3.0


func _find_cover(space: PhysicsDirectSpaceState3D, fighter: Suspect) -> void:
	var taken: Array[Vector3] = []
	for node: Node in partner.get_tree().get_nodes_in_group(Partner.PARTNERS_GROUP):
		var other: Partner = node as Partner
		if other != null and other != partner and other.combat != null and other.combat.has_cover:
			taken.append(other.combat.cover_spot)
	var found: Dictionary = CoverFinder.find(space, partner.global_position, fighter.global_position, 9.0, 0.0, taken, [partner.get_rid()])
	has_cover = bool(found["found"])
	if has_cover:
		cover_spot = found["spot"] as Vector3
		cover_low = bool(found["low"])
		peek_point = found["peek"] as Vector3


## One shot at an arm or a leg of [param fighter]. False = nobody to shoot at or the line is not clear (he says so
## and takes a step to the side).
func shoot_at(fighter: Suspect) -> bool:
	if fighter == null or rounds <= 0 or not fighter.is_armed_threat() or not _may_fire():
		return false
	var muzzle: Vector3 = partner.global_position + Vector3.UP * (0.95 if partner.model.crouching else 1.42) + partner.get_facing() * 0.4
	var aim: Vector3 = fighter.global_position + Vector3.UP * (0.7 if fighter.model.crouching else 1.15)
	var distance: float = muzzle.distance_to(aim)
	if distance > RANGE_M:
		return false
	var blocker: StringName = LineOfFire.get_blocker(muzzle, aim, partner, fighter)
	if blocker != LineOfFire.CLEAR:
		partner.on_line_blocked(blocker)
		_hide()
		return false
	var space: PhysicsDirectSpaceState3D = partner.get_world_3d().direct_space_state
	var speed: float = Vector2(fighter.velocity.x, fighter.velocity.z).length()
	var chance: float = CombatMath.enemy_hit_chance(_tuning, get_skill(), distance, speed, fighter.model.crouching, 0.0,
			SmokeCloud.is_between(muzzle, aim), 1.0)
	var wants_hit: bool = partner.rng.randf() < chance
	var direction: Vector3 = (aim - muzzle).normalized()
	if not wants_hit:
		var side: Vector3 = direction.cross(Vector3.UP).normalized() * (1.0 if partner.rng.randf() < 0.5 else -1.0)
		direction = (aim + side * partner.rng.randf_range(0.5, 1.0) + Vector3.UP * partner.rng.randf_range(-0.1, 0.5) - muzzle).normalized()
	var trace: Dictionary = Ballistics.trace(space, muzzle, direction, 80.0, [partner.get_rid()], partner.rng, _tuning.damage_arm)
	rounds -= 1
	shots_fired += 1
	var end: Vector3 = trace["point"] as Vector3
	var hit: bool = wants_hit and trace["person"] == fighter
	CombatAudio.play_at(partner, &"pistol", muzzle, -1.0)
	CombatFx.show_shot(partner, rig, end, trace, 1.0)
	CombatState.note_shot(partner.global_position)
	CombatBus.get_bus().noise_made.emit(muzzle, 60.0, partner)
	CombatBus.get_bus().shot_fired.emit(partner, true, muzzle, end, true)
	if hit:
		var info: HitInfo = HitInfo.new()
		info.item_id = GearCatalog.PISTOL
		info.source = partner
		info.point = end
		info.direction = direction
		info.never_severe = true
		info.zone = CombatMath.ZONE_ARM if partner.rng.randf() < 0.6 else CombatMath.ZONE_LEG
		fighter.take_weapon_hit(info)
	elif Geometry3D.get_closest_point_to_segment(aim, muzzle, end).distance_to(aim) <= _tuning.near_miss_m:
		fighter.add_suppression(GearCatalog.get_item(GearCatalog.PISTOL).suppression)
	fired.emit(fighter, hit)
	return true


# --- after the fight ------------------------------------------------------------------------------------------------

## Somebody badly hurt near him who has had no help yet (after a few seconds; not while a gun is still out). Rafi is
## the first to go; the others only when he is not there.
func find_aid_target() -> SevereInjury:
	for node: Node in partner.get_tree().get_nodes_in_group(SevereInjury.GROUP):
		var injury: SevereInjury = node as SevereInjury
		if injury == null or injury.over or injury.is_stable or injury.total_s - injury.time_left_s < _tuning.partner_first_aid_after_s:
			continue
		if injury.suspect.global_position.distance_to(partner.global_position) > AID_RADIUS_M:
			continue
		if injury.handle.is_holding() or _someone_better_goes(injury):
			continue
		return injury
	return null


func _someone_better_goes(injury: SevereInjury) -> bool:
	if partner.partner_id == PartnerProfile.RAFI:
		return false
	for node: Node in partner.get_tree().get_nodes_in_group(Partner.PARTNERS_GROUP):
		var other: Partner = node as Partner
		if other == null or other == partner or other.hit_left_s > 0.0 or other.vehicle != null:
			continue
		if other.partner_id == PartnerProfile.RAFI and other.global_position.distance_to(injury.suspect.global_position) <= AID_RADIUS_M:
			return true
	return false


## Walks to him and gives first aid (four seconds). Returns true while he is busy with it.
func give_aid(delta: float) -> bool:
	if _injury == null or not is_instance_valid(_injury) or _injury.over or _injury.is_stable:
		_injury = find_aid_target()
		_aid_s = 0.0
		if _injury == null:
			return false
	if _flat(_injury.suspect.global_position, partner.global_position) > AID_REACH_M:
		partner.walk_to(_injury.suspect.global_position, partner.profile.run_speed, delta)
		return true
	partner.stop_walking()
	partner.model.crouching = false
	partner.face_point(_injury.suspect.global_position)
	partner.model.set_pose(HumanModel.Pose.KNEEL_WORK)
	_aid_s += delta
	if _aid_s >= Constants.HOLD_FIRST_AID_S:
		_injury.stabilize(partner)
		partner.report("COMBAT_PARTNER_AID_DONE")
		partner.model.set_pose(HumanModel.Pose.LOCOMOTION)
		_injury = null
	return true


## Whoever gave up or was put down in this fight and is not looked after: he goes and cuffs him (not the one the
## player stands at).
func find_tidy_target(delta: float) -> Suspect:
	if CombatState.now() - _last_fight_s > FIGHT_MEMORY_S or partner.order != Partner.ORDER_FOLLOW:
		return null
	_tidy_s += delta
	if _tidy_s < TIDY_AFTER_S:
		return null
	var player: Node3D = partner.get_tree().get_first_node_in_group(Partner.PLAYER_GROUP) as Node3D
	var best: Suspect = null
	var best_distance: float = TIDY_RADIUS_M
	for node: Node in partner.get_tree().get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect == null or not suspect.is_at_large() or not PlayerGear.has_given_up(suspect) or suspect.arrestable.needs_aid:
			continue
		if suspect.arrestable.is_being_cuffed() or _is_claimed_by_other(suspect):
			continue
		if player != null and player.visible and player.global_position.distance_to(suspect.global_position) < 4.0:
			continue
		var distance: float = suspect.global_position.distance_to(partner.global_position)
		if distance < best_distance:
			best_distance = distance
			best = suspect
	if best != null:
		_claimed[best.get_instance_id()] = partner.partner_id
	return best


func _is_claimed_by_other(suspect: Suspect) -> bool:
	var owner_id: Variant = _claimed.get(suspect.get_instance_id(), &"")
	if owner_id == &"" or owner_id == partner.partner_id:
		return false
	for node: Node in partner.get_tree().get_nodes_in_group(Partner.PARTNERS_GROUP):
		var other: Partner = node as Partner
		if other != null and other.partner_id == owner_id and other.order == Partner.ORDER_ARREST and other.order_target == suspect:
			return true
	return false


# --- hurt ------------------------------------------------------------------------------------------------------------

## His health reached 0. Rafi and Meir come back after 20 s; a recruited officer goes to the hospital.
func on_hit_down() -> void:
	phase = Phase.HIDE
	rig.set_hand(&"")
	if partner.partner_id == PartnerProfile.RAFI or partner.partner_id == PartnerProfile.MEIR:
		return
	out_of_action = true
	injury_level = level_for_roll(partner.rng.randf())
	add_to_group(WAITING_GROUP)
	CombatBus.get_bus().officer_injured.emit(partner.partner_id, injury_level)
	CombatBus.get_bus().ambulance_called.emit(partner.global_position)


## Light / wounded / severe by a roll 0..1 (partD: 1, 3 or 7 days in the hospital).
static func level_for_roll(roll: float) -> StringName:
	if roll < LEVEL_LIGHT_SHARE:
		return LEVEL_LIGHT
	return LEVEL_WOUNDED if roll < LEVEL_LIGHT_SHARE + LEVEL_WOUNDED_SHARE else LEVEL_SEVERE


## The medics took him along.
func on_medics_took() -> void:
	remove_from_group(WAITING_GROUP)
	partner.visible = false
	partner.queue_free()


func get_patient_position() -> Vector3:
	return partner.global_position


## Arms and head for what he does now (every frame).
func update_pose() -> void:
	var overlay: int = HumanOverlay.Kind.NONE
	var hand: StringName = &""
	if partner.hit_left_s > 0.0:
		overlay = HumanOverlay.Kind.HOLD_ARM
	elif is_armed() and CombatState.now() - _last_fight_s < 2.5 and partner.vehicle == null:
		hand = &"pistol"
		overlay = HumanOverlay.Kind.READY_PISTOL
		if phase == Phase.PEEK:
			overlay = HumanOverlay.Kind.AIM_PISTOL
		elif phase == Phase.RELOAD:
			overlay = HumanOverlay.Kind.RELOAD_PISTOL
			partner.model.overlay_t = 1.0 - clampf(_phase_s / RELOAD_S, 0.0, 1.0)
	if partner.model.pose == HumanModel.Pose.KNEEL_WORK and partner.hit_left_s <= 0.0:
		overlay = HumanOverlay.Kind.NONE
	partner.model.overlay = overlay
	if rig.hand_id != hand:
		rig.set_hand(hand)
		rig.set_holster(hand == &"" and is_armed())


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

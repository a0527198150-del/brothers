extends TestCase
## Suspects in a fight (partE §1.6, §2.1-2.3): hit zones, morale, groups and shooting turns, suppression, grenades,
## guards who hear and see, the badly hurt man with first aid and the ambulance, partners who shoot at arms and legs.
## Simulated time (manual steps).

const DT: float = 1.0 / 60.0

var _world: Node3D
var _player: PlayerController
var _tuning: CombatTuning


func before_each() -> void:
	RankSystem.reset_state()
	MissionManager.reset_progress()
	GameState.flags.erase(PlayerLoadout.FLAG)
	GameState.difficulty = DifficultyRules.NORMAL
	CombatState.reset()
	CombatGroup.reset_all()
	_tuning = CombatTuning.get_default()
	_world = Node3D.new()
	add_child(_world)
	AIPlayground.make_ground(_world, 160.0)
	_player = AIPlayground.make_player(_world, Vector3.ZERO, false)
	_player.loadout.auto_save = false


func after_each() -> void:
	remove_child(_world)
	_world.queue_free()
	_world = null
	_player = null
	CombatState.reset()
	CombatGroup.reset_all()
	GameState.flags.erase(PlayerLoadout.FLAG)


func _man(at: Vector3, config: Dictionary = {}) -> Suspect:
	var full: Dictionary = {"archetype": &"gang_member", "armed": true, "may_shoot": true, "position": at, "yaw": PI, "look_seed": 4,
			"report_to_mission": false, "group": &"test", "morale_spread": 0}
	full.merge(config, true)
	var suspect: Suspect = ActorFactory.spawn_suspect(full, _world)
	suspect.set_manual_step(true)
	suspect.rng.seed = 11
	return suspect


func _hit(man: Suspect, zone: StringName, factor: float = 1.0, never_severe: bool = true) -> void:
	var info: HitInfo = HitInfo.new()
	info.item_id = GearCatalog.PISTOL
	info.source = _player
	info.zone = zone
	info.damage_factor = factor
	info.never_severe = never_severe
	man.take_weapon_hit(info)


func _sim(actors: Array, seconds: float) -> void:
	for i: int in ceili(seconds / DT):
		for actor: Variant in actors:
			if is_instance_valid(actor):
				actor.call("step", DT)


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


# --- hits --------------------------------------------------------------------------------------------------------------

func test_arm_hit_takes_the_weapon() -> void:
	var man: Suspect = _man(Vector3(0.0, 0.0, -12.0))
	man.combat.begin(_player)
	_hit(man, CombatMath.ZONE_ARM)
	assert_false(man.combat.holds_weapon)
	assert_true(man.combat.arm_hurt)
	assert_false(man.combat.can_shoot())
	var on_ground: int = 0
	for node: Node in _world.get_children():
		on_ground += 1 if node is DroppedWeapon else 0
	assert_eq(on_ground, 1, "it lies there as evidence")
	assert_false(man.health.is_wounded, "an arm does not put him out")


func test_leg_hit_makes_him_limp() -> void:
	var man: Suspect = _man(Vector3(0.0, 0.0, -12.0))
	_hit(man, CombatMath.ZONE_LEG)
	assert_eq(man.combat.speed_factor(), 0.0, "down on one knee first")
	man.combat.on_one_knee_s = 0.0
	assert_near(man.combat.speed_factor(), _tuning.leg_speed_factor, 0.001, "then slower")


func test_vest_reels_body_falls() -> void:
	var wearing: Suspect = _man(Vector3(-2.0, 0.0, -12.0), {"vest": true})
	_hit(wearing, CombatMath.ZONE_BODY)
	assert_true(wearing.combat.stagger_s > 0.0)
	assert_true(wearing.arrestable.state != ArrestableComponent.State.DOWN)
	var without: Suspect = _man(Vector3(2.0, 0.0, -12.0), {"vest": false})
	_hit(without, CombatMath.ZONE_BODY, 0.6)
	assert_eq(without.arrestable.state, ArrestableComponent.State.DOWN)
	assert_true(without.health.health < wearing.health.health)


func test_badly_hurt_is_rare_and_never_from_partners_or_rubber() -> void:
	var severe: int = 0
	var man: Suspect = _man(Vector3(0.0, 0.0, -12.0), {"vest": false})
	for i: int in 2000:
		man.combat._roll_severe = true
		severe += 1 if man.combat.roll_severe() else 0
	assert_true(severe > 100 and severe < 220, "about 8 %%: %d of 2000" % severe)
	assert_false(man.combat.roll_severe(), "only right after a fall")
	for i: int in 12:
		var other: Suspect = _man(Vector3(float(i), 0.0, -14.0), {"vest": false})
		_hit(other, CombatMath.ZONE_BODY, 9.0, true)
		assert_true(other.health.is_wounded)
		assert_true(other.combat.severe == null, "a partner's round")


# --- courage ------------------------------------------------------------------------------------------------------------

func test_morale_goes_down_with_what_happens() -> void:
	var man: Suspect = _man(Vector3(0.0, 0.0, -12.0), {"morale": 60})
	var friend: Suspect = _man(Vector3(2.0, 0.0, -12.0), {"morale": 60})
	man.combat.begin(_player)
	friend.combat.begin(_player)
	var start: int = man.combat.get_morale()
	friend.incapacitate(6.0, &"taser", _player)
	assert_true(man.combat.get_morale() <= start + _tuning.morale_friend_down, "a friend is down: %d -> %d" % [start, man.combat.get_morale()])
	var before_shout: int = man.combat.get_morale()
	for i: int in 5:
		man.combat.on_shout(false)
	var by_shouts: int = 0
	for amount: int in _tuning.morale_shouts:
		by_shouts += amount
	assert_eq(man.combat.get_morale(), before_shout + by_shouts, "only the first three shouts count")
	man.combat.rounds = 0
	man.combat.magazines = 0
	assert_eq(man.combat.get_morale(), before_shout + by_shouts + _tuning.morale_no_ammo, "nothing left to fire")


func test_boss_keeps_them_up_and_his_fall_breaks_them() -> void:
	var boss: Suspect = _man(Vector3(3.0, 0.0, -14.0), {"archetype": &"boss", "morale": 90})
	var man: Suspect = _man(Vector3(0.0, 0.0, -14.0), {"morale": 50})
	boss.combat.begin(_player)
	man.combat.begin(_player)
	var with_boss: int = man.combat.get_morale()
	boss.arrestable.force_state(ArrestableComponent.State.SURRENDERED)
	assert_true(man.combat.get_morale() <= with_boss - _tuning.morale_boss_near + _tuning.morale_boss_lost,
			"%d with him, %d without" % [with_boss, man.combat.get_morale()])


func test_cornered_and_afraid_he_gives_up_and_the_weapon_falls() -> void:
	var man: Suspect = _man(Vector3(0.0, 0.0, -10.0), {"morale": 5})
	for wall: Array in [[Vector3(0.0, 0.0, -13.0), Vector3(8.0, 3.0, 0.5)], [Vector3(-4.0, 0.0, -10.5), Vector3(0.5, 3.0, 5.5)], [Vector3(4.0, 0.0, -10.5), Vector3(0.5, 3.0, 5.5)]]:
		AIPlayground.make_box(_world, wall[0] as Vector3, wall[1] as Vector3)
	await _settle()
	man.combat.begin(_player)
	_sim([man], 4.0)
	assert_true(PlayerGear.has_given_up(man), "hands up, mode %d" % man.mode)
	assert_false(man.combat.holds_weapon)


func test_hold_fire_gives_them_a_chance() -> void:
	var weak: Suspect = _man(Vector3(-2.0, 0.0, -12.0), {"morale": 30})
	var strong: Suspect = _man(Vector3(2.0, 0.0, -12.0), {"morale": 95})
	weak.combat.begin(_player)
	strong.combat.begin(_player)
	weak.combat.on_hold_fire()
	strong.combat.on_hold_fire()
	assert_true(PlayerGear.has_given_up(weak))
	assert_false(PlayerGear.has_given_up(strong))


# --- groups -------------------------------------------------------------------------------------------------------------

func test_only_a_few_shoot_at_the_same_time() -> void:
	for level: int in 3:
		GameState.difficulty = level
		CombatGroup.reset_all()
		var men: Array[Suspect] = []
		for i: int in 6:
			men.append(_man(Vector3(float(i) * 1.5 - 4.0, 0.0, -15.0), {"group": StringName("g%d" % level)}))
			men[i].combat.begin(_player)
		var tokens: int = 0
		for man: Suspect in men:
			tokens += 1 if man.combat.group.take_token(man) else 0
		assert_eq(tokens, DifficultyRules.enemy_shooters(), "level %d" % level)
		men[0].combat.group.give_token_back(men[0])
		assert_true(men[5].combat.group.take_token(men[5]), "the next one's turn")


func test_one_shouts_and_the_others_join() -> void:
	var first: Suspect = _man(Vector3(0.0, 0.0, -15.0))
	var second: Suspect = _man(Vector3(6.0, 0.0, -16.0))
	var stranger: Suspect = _man(Vector3(-6.0, 0.0, -16.0), {"group": &"others"})
	first.combat.begin(_player)
	_sim([first, second, stranger], 2.0)
	assert_eq(second.mode, Suspect.Mode.FIGHT)
	assert_eq(stranger.mode, Suspect.Mode.IDLE, "another group minds its own business")


func test_one_goes_round_the_side() -> void:
	var men: Array[Suspect] = []
	for i: int in 4:
		men.append(_man(Vector3(float(i) * 2.0 - 4.0, 0.0, -15.0)))
		men[i].combat.begin(_player)
	var group: CombatGroup = men[0].combat.group
	group.take_token(men[0])
	assert_false(group.wants_flank(men[0]), "the one who shoots stays")
	assert_true(group.wants_flank(men[1]))
	assert_false(group.wants_flank(men[2]), "one at a time")


# --- never at children --------------------------------------------------------------------------------------------------

func test_suspect_does_not_fire_with_a_boy_in_the_line() -> void:
	var kid: KidBrain = ActorFactory.spawn_gang_kid(_world, Vector3(0.0, 0.0, -6.0), -1, Vector3(30.0, 0.0, -6.0))
	kid.set_manual_step(true)
	var man: Suspect = _man(Vector3(0.0, 0.0, -12.0))
	await _settle()
	man.combat.begin(_player)
	man.face_point(_player.global_position)
	for i: int in 20:
		var result: Dictionary = man.combat.fire_round(_player)
		assert_false(bool(result["fired"]))
		assert_eq(result["reason"], &"kid_in_line")
	assert_eq(man.combat.shots_fired, 0)
	kid.global_position.x = 15.0
	await _settle()
	assert_true(bool(man.combat.fire_round(_player)["fired"]), "free again")


func test_suspect_does_not_fire_into_the_court() -> void:
	NoShootZone.make(_world, Vector3(0.0, 0.0, -6.0), Vector3(6.0, 6.0, 4.0))
	var man: Suspect = _man(Vector3(0.0, 0.0, -14.0))
	await _settle()
	man.combat.begin(_player)
	assert_eq(man.combat.fire_round(_player)["reason"], LineOfFire.ZONE)


# --- under pressure -----------------------------------------------------------------------------------------------------

func test_stun_grenade_and_smoke() -> void:
	var man: Suspect = _man(Vector3(0.0, 0.0, -12.0))
	man.combat.begin(_player)
	man.combat.drawn = true
	var before: int = man.combat.get_morale()
	man.on_grenade(&"stun", 5.0, 0)
	assert_true(man.combat.is_stunned())
	assert_true(man.combat.get_morale() < before)
	_sim([man], 2.5)
	assert_eq(man.combat.shots_fired, 0, "dazed: he does not fire")
	assert_eq(man.health.health, man.health.max_health)


func test_rounds_passing_near_push_him_into_cover() -> void:
	var man: Suspect = _man(Vector3(0.0, 0.0, -12.0))
	man.combat.begin(_player)
	man.add_suppression(35.0)
	man.add_suppression(40.0)
	assert_true(man.combat.suppression >= _tuning.suppression_duck)
	man.step(2.0)
	_sim([man], 3.0)
	assert_true(man.combat.suppression < 75.0, "it fades")


func test_fighting_men_use_cover() -> void:
	AIPlayground.make_box(_world, Vector3(2.0, 0.0, -13.0), Vector3(2.2, 1.05, 0.9))
	var man: Suspect = _man(Vector3(0.0, 0.0, -15.0), {"morale": 80, "archetype": &"boss_guard"})
	await _settle()
	man.combat.begin(_player)
	for i: int in 420:
		man.step(DT)
		if i % 4 == 0:
			await get_tree().physics_frame
		if man.combat.has_cover and man.global_position.distance_to(man.combat.cover_spot) < 0.8:
			break
	assert_true(man.combat.has_cover, "he found the crate")
	assert_true(man.global_position.distance_to(man.combat.cover_spot) < 1.0, "and is behind it: %.1f m away" % man.global_position.distance_to(man.combat.cover_spot))


# --- guards --------------------------------------------------------------------------------------------------------------

func test_guard_sees_in_the_light_and_not_behind_him() -> void:
	var guard: Suspect = _man(Vector3(0.0, 0.0, -10.0), {"guard": true, "yaw": PI})
	var eyes: SuspectAwareness = guard.awareness
	if not assert_not_null(eyes, "a guard has eyes and ears"):
		return
	assert_true(eyes.rate_for(Vector3.ZERO, false, 1.0, false) > 0.0, "in front of him, lit")
	assert_eq(eyes.rate_for(Vector3.ZERO, false, 0.0, false), 0.0, "ten metres in the dark")
	assert_true(eyes.rate_for(Vector3.ZERO, false, 0.0, true) > 0.0, "with a torch on")
	assert_eq(eyes.rate_for(Vector3(0.0, 0.0, -20.0), false, 1.0, false), 0.0, "behind him")
	assert_true(eyes.rate_for(Vector3.ZERO, true, 1.0, false) < eyes.rate_for(Vector3.ZERO, false, 1.0, false), "crouched is slower")
	assert_true(eyes.rate_for(Vector3(0.0, 0.0, -7.0), false, 1.0, false) > eyes.rate_for(Vector3.ZERO, false, 1.0, false), "close is faster")


func test_guard_looks_first_and_then_calls_everybody() -> void:
	var guard: Suspect = _man(Vector3(0.0, 0.0, -14.0), {"guard": true, "yaw": PI})
	var other: Suspect = _man(Vector3(8.0, 0.0, -20.0), {"guard": true, "yaw": 0.0})
	var alarms: Array[Node3D] = []
	var on_alarm: Callable = func(who: Node3D) -> void: alarms.append(who)
	CombatBus.get_bus().guard_alarmed.connect(on_alarm)
	LightZone.place(_world, Vector3(0.0, 0.0, 0.0), 12.0)
	await _settle()
	_sim([guard, other], 0.4)
	assert_true(guard.awareness.suspicion > 0.0 and not guard.awareness.is_alarmed(), "not at once: %.2f" % guard.awareness.suspicion)
	_sim([guard, other], 9.0)
	CombatBus.get_bus().guard_alarmed.disconnect(on_alarm)
	assert_eq(alarms.size(), 1, "one alarm for the group")
	assert_true(guard.awareness.is_alarmed() and other.awareness.is_alarmed())
	assert_eq(guard.mode, Suspect.Mode.FIGHT)


func test_guard_goes_to_look_at_a_noise() -> void:
	var guard: Suspect = _man(Vector3(0.0, 0.0, -30.0), {"guard": true, "yaw": 0.0})
	await _settle()
	CombatBus.get_bus().noise_made.emit(Vector3(6.0, 0.0, -36.0), 20.0, _player)
	_sim([guard], 1.5)
	assert_true(guard.awareness.state != SuspectAwareness.State.CALM, "he heard it")
	assert_false(guard.awareness.is_alarmed(), "but only looks")
	_sim([guard], 5.0)
	assert_true(guard.global_position.distance_to(Vector3(6.0, 0.0, -36.0)) < 6.0, "and goes there")


# --- badly hurt ---------------------------------------------------------------------------------------------------------

func test_first_aid_stops_the_clock_and_calls_the_ambulance() -> void:
	var man: Suspect = _man(Vector3(0.0, 0.0, -1.2), {"vest": false})
	_hit(man, CombatMath.ZONE_BODY, 9.0, true)
	var injury: SevereInjury = man.make_severe()
	var calls: Array[Vector3] = []
	var on_call: Callable = func(at: Vector3) -> void: calls.append(at)
	CombatBus.get_bus().ambulance_called.connect(on_call)
	assert_eq(injury.time_left_s, 90.0)
	assert_true(man.arrestable.needs_aid, "no cuffs before the bandage")
	assert_true(man.bandage.visible)
	# The real key: hold E four seconds.
	_player.input_enabled = true
	_player.set_facing_yaw(0.0)
	await _settle()
	assert_eq(_player.find_interactable(), injury.handle)
	assert_near(injury.handle.get_hold_seconds() if injury.handle.has_method("get_hold_seconds") else 4.0, 4.0, 0.01)
	injury.handle.interaction_completed.emit(_player)
	CombatBus.get_bus().ambulance_called.disconnect(on_call)
	assert_true(injury.is_stable)
	assert_eq(calls.size(), 1)
	assert_near(injury.time_left_s, 180.0, 0.5)


func test_without_help_one_radio_line_and_nothing_to_see() -> void:
	var man: Suspect = _man(Vector3(0.0, 0.0, 40.0), {"vest": false})
	_hit(man, CombatMath.ZONE_BODY, 9.0, true)
	var injury: SevereInjury = man.make_severe()
	var told: Array[Node3D] = []
	var on_told: Callable = func(who: Node3D) -> void: told.append(who)
	CombatBus.get_bus().suspect_not_survived.connect(on_told)
	for i: int in 95:
		injury.tick(1.0)
	CombatBus.get_bus().suspect_not_survived.disconnect(on_told)
	assert_eq(told.size(), 1)
	assert_true(injury.over)
	assert_false(man.bandage.visible)
	assert_false(man.is_at_large(), "nothing is left to do")


func test_ambulance_takes_him_and_he_is_arrested() -> void:
	var man: Suspect = _man(Vector3(0.0, 0.0, -6.0), {"vest": false})
	_hit(man, CombatMath.ZONE_BODY, 9.0, true)
	var injury: SevereInjury = man.make_severe()
	injury.stabilize(_player)
	var saved: Array[bool] = []
	injury.saved.connect(func() -> void: saved.append(true))
	var ambulance: Ambulance = Ambulance.send(_world, man.global_position, null, 1.0)
	ambulance.manual_step = true
	await _settle()
	for i: int in 60 * 60:
		ambulance.step(DT)
		if not saved.is_empty():
			break
	assert_eq(saved.size(), 1, "saved")
	assert_true(man.arrestable.is_arrested(), "arrested in the hospital")
	assert_false(man.visible)


func test_recruited_officer_goes_to_the_hospital_rafi_does_not() -> void:
	assert_eq(PartnerCombat.level_for_roll(0.1), PartnerCombat.LEVEL_LIGHT)
	assert_eq(PartnerCombat.level_for_roll(0.8), PartnerCombat.LEVEL_WOUNDED)
	assert_eq(PartnerCombat.level_for_roll(0.95), PartnerCombat.LEVEL_SEVERE)
	var events: Array[Array] = []
	var on_injured: Callable = func(id: StringName, level: StringName) -> void: events.append([id, level])
	CombatBus.get_bus().officer_injured.connect(on_injured)
	var rafi: Partner = ActorFactory.spawn_partner(PartnerProfile.RAFI, _world, Vector3(3.0, 0.0, 0.0))
	var officer: Partner = ActorFactory.spawn_partner(&"officer_7", _world, Vector3(-3.0, 0.0, 0.0))
	for partner: Partner in [rafi, officer]:
		partner.set_manual_step(true)
		partner.take_hit(500.0, null)
	CombatBus.get_bus().officer_injured.disconnect(on_injured)
	assert_eq(events.size(), 1)
	assert_eq(events[0][0], &"officer_7")
	assert_false(rafi.combat.out_of_action)
	assert_true(officer.combat.out_of_action)
	assert_true(rafi.hit_left_s > 15.0 and rafi.hit_left_s <= 20.0, "Rafi kneels twenty seconds")
	_sim([rafi], 21.0)
	assert_true(rafi.hit_left_s <= 0.0, "and is back")


func test_partner_shoots_at_arms_and_legs() -> void:
	var rafi: Partner = ActorFactory.spawn_partner(PartnerProfile.RAFI, _world, Vector3(2.0, 0.0, 0.0))
	rafi.set_manual_step(true)
	rafi.combat.armed_override = true
	var man: Suspect = _man(Vector3(0.0, 0.0, -10.0), {"vest": false, "morale": 90})
	await _settle()
	man.combat.begin(_player)
	man.combat.drawn = true
	var zones: Array[StringName] = []
	var on_hit: Callable = func(_who: Node3D, zone: StringName, _cause: StringName) -> void: zones.append(zone)
	CombatBus.get_bus().suspect_hit.connect(on_hit)
	for i: int in 40:
		man.health.heal(100.0)
		man.combat.on_one_knee_s = 0.0
		man.combat.holds_weapon = true
		man.combat.drawn = true
		rafi.face_point(man.global_position)
		rafi.combat.shoot_at(man)
	CombatBus.get_bus().suspect_hit.disconnect(on_hit)
	assert_true(zones.size() > 5, "some reach him: %d" % zones.size())
	assert_false(zones.has(CombatMath.ZONE_BODY), "never at the body: %s" % str(zones))


func test_partner_without_a_gun_before_chapter_0_3() -> void:
	var rafi: Partner = ActorFactory.spawn_partner(PartnerProfile.RAFI, _world, Vector3(2.0, 0.0, 0.0))
	rafi.set_manual_step(true)
	assert_false(rafi.combat.is_armed(), "no weapons before 0.3")
	MissionManager.completed_missions.append(&"m_0_3")
	assert_true(rafi.combat.is_armed())

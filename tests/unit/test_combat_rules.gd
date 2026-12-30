extends TestCase
## Combat formulas and data (partE §1-2, §7, partF §8, CLAUDE.md §7.5): sway, spread, falloff, hit zones, vest,
## shield, morale, enemy accuracy, photo score, difficulty table, gear data against the price list.

const DATA_DIR: String = "res://data/weapons"

var _tuning: CombatTuning
var _difficulty: int = 1


func before_each() -> void:
	_tuning = CombatTuning.get_default()
	_difficulty = GameState.difficulty
	GameState.difficulty = DifficultyRules.NORMAL


func after_each() -> void:
	GameState.difficulty = _difficulty
	for node: Node in get_children():
		node.free()


func test_sway_by_stance_run_and_breath() -> void:
	var standing: float = CombatMath.sway_deg(_tuning, false, false, 99.0, 0.0, 1.0, 1.0)
	var crouched: float = CombatMath.sway_deg(_tuning, true, false, 99.0, 0.0, 1.0, 1.0)
	var moving: float = CombatMath.sway_deg(_tuning, false, true, 99.0, 0.0, 1.0, 1.0)
	var after_run: float = CombatMath.sway_deg(_tuning, false, false, 0.0, 0.0, 1.0, 1.0)
	assert_true(crouched < standing and standing < moving, "crouched is the steadiest, walking the worst")
	assert_true(after_run > standing, "out of breath after a run")
	assert_near(CombatMath.sway_deg(_tuning, false, false, _tuning.after_run_s, 0.0, 1.0, 1.0), standing, 0.001, "calm again")
	assert_near(CombatMath.sway_deg(_tuning, false, false, 99.0, 0.0, 0.2, 1.0), standing * 0.2, 0.001, "held breath")
	assert_true(CombatMath.sway_deg(_tuning, false, false, 99.0, 1.0, 1.0, 1.0) > standing, "under fire")


func test_spread_grows_with_quick_shots_and_blind_fire_is_wild() -> void:
	var first: float = CombatMath.spread_deg(_tuning, 0.5, 0, false, true, false)
	assert_near(first, 0.5, 0.001, "the first aimed shot is exact")
	assert_near(CombatMath.spread_deg(_tuning, 0.5, 1, false, true, false), 0.5 * 1.15, 0.001, "+15 % for a quick one")
	assert_true(CombatMath.spread_deg(_tuning, 0.5, 30, false, true, false) <= 0.5 * _tuning.spread_max_factor + 0.001, "has a limit")
	assert_true(CombatMath.spread_deg(_tuning, 0.5, 0, false, false, false) > first, "from the hip")
	assert_true(CombatMath.spread_deg(_tuning, 0.5, 0, false, false, true) > 4.0, "blind over the cover")


func test_damage_falls_with_distance() -> void:
	var shotgun: GearItemData = GearCatalog.get_item(GearCatalog.SHOTGUN)
	assert_near(CombatMath.falloff(shotgun, 0.0), shotgun.near_mult, 0.001)
	assert_near(CombatMath.falloff(shotgun, shotgun.range_m), 1.0, 0.001)
	assert_near(CombatMath.falloff(shotgun, shotgun.max_range_m + 5.0), shotgun.far_mult, 0.001)
	assert_true(CombatMath.falloff(shotgun, 25.0) < 1.0)


func test_hit_zones_have_no_head() -> void:
	assert_eq(CombatMath.hit_zone(_tuning, 0.2, 0.0), CombatMath.ZONE_LEG)
	assert_eq(CombatMath.hit_zone(_tuning, 0.7, 0.0), CombatMath.ZONE_BODY)
	assert_eq(CombatMath.hit_zone(_tuning, 0.7, 0.3), CombatMath.ZONE_ARM)
	assert_eq(CombatMath.hit_zone(_tuning, 0.95, 0.0), CombatMath.ZONE_BODY, "the head counts as the body")
	assert_true(CombatMath.zone_damage(_tuning, CombatMath.ZONE_BODY, true) < CombatMath.zone_damage(_tuning, CombatMath.ZONE_BODY, false))
	assert_true(CombatMath.zone_damage(_tuning, CombatMath.ZONE_LEG, false) < CombatMath.zone_damage(_tuning, CombatMath.ZONE_BODY, false))


func test_vest_and_shield() -> void:
	var split: Vector2 = CombatMath.vest_split(20.0, 0.45, 90.0)
	assert_near(split.x, 11.0, 0.001, "passes")
	assert_near(split.y, 9.0, 0.001, "worn off the vest")
	assert_near(CombatMath.vest_split(20.0, 0.45, 2.0).x, 18.0, 0.001, "a worn vest soaks only what is left")
	assert_near(CombatMath.vest_split(20.0, 0.0, 90.0).x, 20.0, 0.001)
	assert_true(CombatMath.shield_blocks(Vector3.FORWARD, Vector3(0.5, 0.0, -1.0).normalized()))
	assert_false(CombatMath.shield_blocks(Vector3.FORWARD, Vector3.BACK), "not from behind")


func test_morale_decisions() -> void:
	assert_eq(CombatMath.morale_decision(_tuning, 70, true, false, false), CombatMath.DECIDE_FIGHT)
	assert_eq(CombatMath.morale_decision(_tuning, 35, true, false, false), CombatMath.DECIDE_FLEE, "below 40 with a way out")
	assert_eq(CombatMath.morale_decision(_tuning, 35, false, false, false), CombatMath.DECIDE_FIGHT, "cornered at 35 he still fights")
	assert_eq(CombatMath.morale_decision(_tuning, 20, false, false, false), CombatMath.DECIDE_SURRENDER, "below 25 with no way out")
	assert_eq(CombatMath.morale_decision(_tuning, 20, false, true, false), CombatMath.DECIDE_FLEE, "a boss tries to get away first")
	assert_eq(CombatMath.morale_decision(_tuning, 20, false, true, true), CombatMath.DECIDE_SURRENDER)


func test_enemy_accuracy_depends_on_the_officer() -> void:
	var base: float = CombatMath.enemy_hit_chance(_tuning, 0.5, 6.0, 0.0, false, 0.0, false, 1.0)
	assert_near(base, 0.5, 0.001)
	assert_true(CombatMath.enemy_hit_chance(_tuning, 0.5, 40.0, 0.0, false, 0.0, false, 1.0) < base * 0.6, "far away")
	assert_true(CombatMath.enemy_hit_chance(_tuning, 0.5, 6.0, 5.0, false, 0.0, false, 1.0) < base * 0.7, "running officer")
	assert_true(CombatMath.enemy_hit_chance(_tuning, 0.5, 6.0, 0.0, true, 0.0, false, 1.0) < base, "crouched officer")
	assert_true(CombatMath.enemy_hit_chance(_tuning, 0.5, 6.0, 0.0, false, 90.0, false, 1.0) < base, "a man under fire")
	assert_true(CombatMath.enemy_hit_chance(_tuning, 0.5, 6.0, 0.0, false, 0.0, true, 1.0) < base * 0.5, "through smoke")
	assert_true(CombatMath.enemy_hit_chance(_tuning, 1.0, 1.0, 0.0, false, 0.0, false, 3.0) <= 0.85, "never a sure hit")


func test_noise_and_view_range() -> void:
	assert_eq(CombatMath.noise_radius(_tuning, 0.0, false, false), 0.0)
	assert_true(CombatMath.noise_radius(_tuning, 1.4, true, false) < CombatMath.noise_radius(_tuning, 2.6, false, false))
	assert_true(CombatMath.noise_radius(_tuning, 6.0, false, false) > CombatMath.noise_radius(_tuning, 2.6, false, false))
	assert_near(CombatMath.view_range(_tuning, 0.0, false), 8.0, 0.001)
	assert_near(CombatMath.view_range(_tuning, 1.0, false), 25.0, 0.001)
	assert_near(CombatMath.view_range(_tuning, 0.0, true), 40.0, 0.001, "a lit torch is seen from far")


func test_throw_lands_where_aimed() -> void:
	for target: Vector3 in [Vector3(0.0, 0.0, -6.0), Vector3(5.0, 0.0, -14.0), Vector3(-3.0, 2.0, -20.0)]:
		var from: Vector3 = Vector3(0.0, 1.6, 0.0)
		var speed: Vector3 = CombatMath.throw_velocity(from, target)
		var flat: float = Vector2(target.x, target.z).length()
		var time: float = flat / Vector2(speed.x, speed.z).length()
		var landing: Vector3 = from + speed * time + Vector3.DOWN * 0.5 * 9.8 * time * time
		assert_true(landing.distance_to(target) < 0.4, "lands at %s, not %s" % [target, landing])


func test_photo_quality() -> void:
	assert_eq(CombatMath.photo_quality(0.5, 0.0, 0.0, 0.0, 1.0), 0, "hidden")
	var good: int = CombatMath.photo_quality(0.5, 0.0, 1.0, 0.0, 1.0)
	assert_true(good >= 90, "big, central, sharp, lit: %d" % good)
	assert_true(CombatMath.photo_quality(0.05, 0.0, 1.0, 0.0, 1.0) < good, "far away")
	assert_true(CombatMath.photo_quality(0.5, 0.0, 1.0, 1.0, 1.0) < 45, "shaken is not good enough")
	assert_true(CombatMath.photo_quality(0.5, 0.9, 1.0, 0.0, 1.0) < good, "at the edge")


func test_difficulty_table() -> void:
	var by_level: Dictionary = {}
	for level: int in [DifficultyRules.EASY, DifficultyRules.NORMAL, DifficultyRules.HARD]:
		GameState.difficulty = level
		by_level[level] = {"damage": DifficultyRules.player_damage(), "rescue": DifficultyRules.rescue_time_s(),
				"health": DifficultyRules.rescue_health(), "shooters": DifficultyRules.enemy_shooters(), "assist": DifficultyRules.aim_assist(),
				"fee": EconomySystem.get_hospital_fee(DifficultyRules.hospital_fee_id())}
	# CLAUDE.md §7.8: 60 / 30 / 15 seconds, 60 / 40 / 25 health, $0 / $300 / $800.
	assert_eq([by_level[0]["rescue"], by_level[1]["rescue"], by_level[2]["rescue"]], [60.0, 30.0, 15.0])
	assert_eq([by_level[0]["health"], by_level[1]["health"], by_level[2]["health"]], [60.0, 40.0, 25.0])
	assert_eq([maxi(int(by_level[0]["fee"]), 0), by_level[1]["fee"], by_level[2]["fee"]], [0, 300, 800])
	assert_true(float(by_level[0]["damage"]) < float(by_level[1]["damage"]) and float(by_level[1]["damage"]) < float(by_level[2]["damage"]))
	assert_true(int(by_level[0]["shooters"]) <= int(by_level[1]["shooters"]) and int(by_level[1]["shooters"]) <= int(by_level[2]["shooters"]))
	assert_true(float(by_level[0]["assist"]) > float(by_level[2]["assist"]), "aim help for the gamepad")
	assert_near(by_level[1]["damage"] as float, 1.0, 0.001, "normal is the base")


func test_guard_count_never_empties_a_raid() -> void:
	for level: int in 3:
		GameState.difficulty = level
		assert_eq(DifficultyRules.guard_count(0), 0)
		assert_true(DifficultyRules.guard_count(1) >= 1)
	GameState.difficulty = DifficultyRules.HARD
	assert_true(DifficultyRules.guard_count(10) >= 10)


func test_every_item_of_the_plan_has_data_and_a_hebrew_name() -> void:
	for id: StringName in GearCatalog.IDS:
		var item: GearItemData = GearCatalog.get_item(id)
		if not assert_not_null(item, "data for %s" % id):
			continue
		assert_eq(item.item_id, id)
		assert_true(TestCase.has_hebrew_letter(tr(item.name_key)), "%s: name %s" % [id, item.name_key])
		if item.model_id != &"":
			assert_not_null(GearModelBuilder.get_mesh(item.model_id), "model of %s" % id)
		if item.kind == GearItemData.KIND_FIREARM:
			assert_true(item.magazine_size > 0 and item.range_m > 0.0 and item.fire_interval_s > 0.0, "%s can fire" % id)
			assert_true(EconomySystem.get_price(item.ammo_item) > 0, "%s: ammunition has a price" % id)


func test_ranks_and_prices_of_the_plan() -> void:
	# CLAUDE.md §7.5: [rank, price] (0 = handed out).
	var plan: Dictionary = {&"flashlight": [2, 0], &"handcuffs": [2, 0], &"pepper_spray": [2, 150], &"taser": [3, 600], &"vest_1": [3, 0],
		&"service_pistol": [3, 0], &"battering_ram": [4, 400], &"lockpick_kit": [5, 350], &"rubber_rifle": [5, 1200],
		&"spike_strip": [6, 800], &"binoculars": [6, 500], &"vest_2": [8, 2000], &"riot_shield": [9, 1500], &"shotgun": [9, 2500],
		&"forensic_kit_advanced": [11, 2500], &"smoke_grenade": [11, 100], &"stun_grenade": [13, 150], &"vest_3_helmet": [15, 5000],
		&"special_rifle": [16, 6000]}
	for id: StringName in plan.keys():
		var row: ShopItemData = EconomySystem.get_item(id)
		if not assert_not_null(row, "price row of %s" % id):
			continue
		assert_eq(row.rank_required, (plan[id] as Array)[0], "rank of %s" % id)
		if int((plan[id] as Array)[1]) == 0:
			assert_true(row.given, "%s is handed out" % id)
		else:
			assert_eq(EconomySystem.get_price(id), (plan[id] as Array)[1], "price of %s" % id)
	# partE §1.3: ammunition from the station fund.
	assert_eq([EconomySystem.get_price(&"pistol_magazine"), EconomySystem.get_price(&"shotgun_shells"),
			EconomySystem.get_price(&"rubber_rounds"), EconomySystem.get_price(&"rifle_magazine")], [20, 30, 25, 40])


func test_every_sign_note_and_prompt_has_text() -> void:
	for reason: StringName in [LineOfFire.KID, LineOfFire.CIVILIAN, LineOfFire.OFFICER, LineOfFire.SURRENDERED, LineOfFire.ZONE, &"allowed", &"stun_people"]:
		var key: String = LineOfFire.get_reason_key(reason)
		assert_true(TestCase.has_hebrew_letter(tr(key)), "sign for %s" % reason)
	for kind: StringName in EvidenceTrace.NAME_KEYS.keys():
		assert_true(TestCase.has_hebrew_letter(tr(EvidenceTrace.NAME_KEYS[kind])), "name of %s" % kind)


func test_line_of_fire_people_and_zones() -> void:
	var me: Node3D = _dummy(Vector3.ZERO, &"player")
	var from: Vector3 = Vector3(0.0, 1.4, 0.0)
	var to: Vector3 = Vector3(0.0, 1.2, -20.0)
	assert_eq(LineOfFire.get_blocker(from, to, me), LineOfFire.CLEAR)
	var man: Node3D = _dummy(Vector3(0.2, 0.0, -10.0), LineOfFire.CIVILIANS_GROUP)
	assert_eq(LineOfFire.get_blocker(from, to, me), LineOfFire.CIVILIAN)
	assert_eq(LineOfFire.get_enemy_blocker(from, to, me, null), LineOfFire.CIVILIAN, "suspects do not fire through him either")
	man.position.x = 3.0
	assert_eq(LineOfFire.get_blocker(from, to, me), LineOfFire.CLEAR, "three metres beside the line")
	man.position = Vector3(0.0, 0.0, -23.0)
	assert_eq(LineOfFire.get_blocker(from, to, me), LineOfFire.CIVILIAN, "right behind the target")
	man.position = Vector3(0.0, 0.0, 4.0)
	assert_eq(LineOfFire.get_blocker(from, to, me), LineOfFire.CLEAR, "behind the officer")
	var officer: Node3D = _dummy(Vector3(0.0, 0.0, -6.0), LineOfFire.OFFICERS_GROUP)
	assert_eq(LineOfFire.get_blocker(from, to, me), LineOfFire.OFFICER)
	officer.free()
	var zone: NoShootZone = NoShootZone.make(self, Vector3(0.0, 0.0, -40.0), Vector3(10.0, 6.0, 10.0))
	assert_eq(LineOfFire.get_blocker(from, to, me), LineOfFire.CLEAR, "the zone is further away")
	zone.position.z = -18.0
	assert_eq(LineOfFire.get_blocker(from, to, me), LineOfFire.ZONE)
	zone.enabled = false
	assert_eq(LineOfFire.get_blocker(from, to, me), LineOfFire.CLEAR)


func test_grenades_stay_away_from_people() -> void:
	var landing: Vector3 = Vector3(0.0, 0.0, -12.0)
	assert_eq(GrenadeRules.why_not(GearCatalog.STUN, landing, 6.0), LineOfFire.CLEAR)
	var man: Node3D = _dummy(landing + Vector3(4.0, 0.0, 0.0), LineOfFire.CIVILIANS_GROUP)
	assert_eq(GrenadeRules.why_not(GearCatalog.STUN, landing, 6.0), &"stun_people")
	assert_eq(GrenadeRules.why_not(GearCatalog.SMOKE, landing, 5.0), LineOfFire.CLEAR, "smoke hurts nobody")
	man.position = landing + Vector3(20.0, 0.0, 0.0)
	assert_eq(GrenadeRules.why_not(GearCatalog.STUN, landing, 6.0), LineOfFire.CLEAR)
	NoShootZone.make(self, landing, Vector3(8.0, 5.0, 8.0))
	assert_eq(GrenadeRules.why_not(GearCatalog.STUN, landing, 6.0), LineOfFire.ZONE)


func test_danger_is_what_makes_a_shot_justified() -> void:
	CombatState.reset()
	assert_false(CombatState.is_in_danger(Vector3.ZERO), "a quiet street")
	CombatState.begin_crime(&"robbery")
	assert_true(CombatState.is_in_danger(Vector3.ZERO), "a crime of the mission is going on")
	CombatState.end_crime(&"robbery")
	assert_false(CombatState.is_in_danger(Vector3.ZERO))
	CombatState.note_enemy_shot(Vector3(10.0, 0.0, 0.0))
	assert_true(CombatState.is_in_danger(Vector3.ZERO), "somebody fired at the police")
	assert_false(CombatState.is_in_danger(Vector3(900.0, 0.0, 0.0)), "not at the other end of the city")
	CombatState.clock_offset_s += _tuning.danger_after_shot_s + 1.0
	assert_false(CombatState.is_in_danger(Vector3.ZERO), "it is over")
	CombatState.reset()


func test_a_fight_opens_and_closes() -> void:
	CombatState.reset()
	var events: Array[String] = []
	var on_start: Callable = func(_at: Vector3) -> void: events.append("start")
	var on_end: Callable = func(_at: Vector3) -> void: events.append("end")
	CombatBus.get_bus().combat_started.connect(on_start)
	CombatBus.get_bus().combat_ended.connect(on_end)
	CombatState.note_fight(Vector3(5.0, 0.0, 0.0))
	CombatState.note_fight(Vector3(5.0, 0.0, 0.0))
	assert_true(CombatState.is_combat_near(Vector3.ZERO))
	assert_false(CombatState.is_combat_near(Vector3(500.0, 0.0, 0.0)))
	assert_false(CombatState.update(), "still going on")
	CombatState.clock_offset_s += _tuning.combat_over_s + 1.0
	assert_true(CombatState.update())
	assert_false(CombatState.is_combat_near(Vector3.ZERO))
	assert_eq(events, ["start", "end"])
	CombatBus.get_bus().combat_started.disconnect(on_start)
	CombatBus.get_bus().combat_ended.disconnect(on_end)
	CombatState.reset()


func _dummy(at: Vector3, group: StringName) -> Node3D:
	var node: Node3D = Node3D.new()
	node.position = at
	node.add_to_group(group)
	add_child(node)
	return node

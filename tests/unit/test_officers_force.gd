extends TestCase
## OfficerForce, Officer, PoliceUnit, UnitOutcomes and PartnerBond: tables and formulas of partD, hiring, training, wounds,
## units, the clock and the save.

var force: OfficerForce = null
var _states: Dictionary = {}
var _flags: Dictionary = {}
var _difficulty: int = 1


func before_each() -> void:
	_states = {"rank": RankSystem.get_save_state(), "economy": EconomySystem.get_save_state(), "crime": CrimeSystem.get_save_state(),
			"time": TimeWeather.get_state()}
	_flags = GameState.flags.duplicate(true)
	_difficulty = GameState.difficulty
	RankSystem.reset_state()
	EconomySystem.reset_state()
	CrimeSystem.reset_state()
	force = OfficerForce.shared()
	force.rng.seed = 77
	force.reset_state()
	force.academy_seed = 4242
	EconomySystem.add_income(&"station", 200000, &"debug")
	_set_rank(5)


func after_each() -> void:
	force.reset_state()
	PartnerBond.shared().reset_state()
	RankSystem.apply_save_state(_states["rank"])
	EconomySystem.apply_save_state(_states["economy"])
	CrimeSystem.apply_save_state(_states["crime"])
	TimeWeather.apply_state(_states["time"])
	GameState.flags = _flags
	GameState.difficulty = _difficulty


func _set_rank(rank: int) -> void:
	RankSystem.xp = RankSystem.get_xp_required(rank)
	RankSystem.rank = rank


func _own(item: StringName, count: int = 1) -> void:
	EconomySystem.owned_items[String(item)] = count


## An officer on the roster and ready, without the academy.
func _officer(skill: int = 5) -> Officer:
	var o: Officer = Officer.new()
	o.id = force.next_id
	force.next_id += 1
	o.last = o.id % Officer.LAST_NAMES + 1
	o.look_seed = o.id * 11
	for s: StringName in OfficerConfig.SKILLS:
		o.skills[s] = skill
	force.officers.append(o)
	return o


func test_academy_list_sizes_skills_and_star() -> void:
	for row: Vector2i in [Vector2i(4, 6), Vector2i(12, 8), Vector2i(16, 10)]:
		_set_rank(row.x)
		force.list_week = -1
		force.refresh_list(1)
		assert_eq(force.candidates.size(), row.y, "list size at rank %d" % row.x)
	var stars: int = 0
	var names: Dictionary = {}
	for week: int in 12:
		force.refresh_list(week * 7 + 1)
		for c: Officer in force.candidates:
			names[c.get_full_name()] = true
			assert_true(c.age >= 22 and c.age <= 55, "age")
			for s: StringName in OfficerConfig.SKILLS:
				assert_true(c.get_skill(s) >= 1 and c.get_skill(s) <= 10, "skill range")
			if c.star:
				stars += 1
				assert_eq(c.leaves_list_day, week * 7 + 2, "a star stays two days")
			else:
				assert_true(c.get_skill_sum() >= 18 and c.get_skill_sum() <= 28, "sum %d" % c.get_skill_sum())
	assert_true(stars > 0, "stars show up sometimes")
	assert_true(names.size() > 60, "many different men")
	assert_true(has_hebrew_letter(force.candidates[0].get_full_name()), "Hebrew name")
	var first: String = force.candidates[0].get_full_name()
	force.list_week = -1
	force.refresh_list(11 * 7 + 1)
	assert_eq(force.candidates.size(), 10, "same week size")
	assert_true(not first.is_empty())


func test_star_leaves_the_list_and_clean_districts_raise_quality() -> void:
	var cfg: OfficerConfig = force.cfg
	_set_rank(4)
	var a: RandomNumberGenerator = RandomNumberGenerator.new()
	var b: RandomNumberGenerator = RandomNumberGenerator.new()
	var plain: int = 0
	var clean: int = 0
	for i: int in 40:
		a.seed = i
		b.seed = i
		plain += force._make_candidate(a, 1, 0).get_skill_sum()
		clean += force._make_candidate(b, 1, 3).get_skill_sum()
	assert_near(float(clean - plain) / 40.0, float(3 * cfg.skill_sum_per_clean_district), 0.7, "+2 per clean district")
	force.refresh_list(1)
	force.candidates[0].leaves_list_day = 2
	var gone: int = force.candidates[0].id
	force.refresh_list(2)
	assert_not_null(force.get_candidate(gone), "still there on day 2")
	force.refresh_list(3)
	assert_true(force.get_candidate(gone) == null, "gone on day 3")


func test_free_picks_quota_and_paid_hire() -> void:
	_set_rank(3)
	force.refresh_list(1)
	assert_eq(force.get_hire_block_reason(force.candidates[0].id), OfficerForce.BLOCK_NO_QUOTA)
	_set_rank(5)
	assert_eq(force.get_free_picks(), 3, "1 at rank 4 and 2 at rank 5")
	assert_eq(force.get_hire_block_reason(force.candidates[0].id), OfficerForce.BLOCK_QUOTA_FULL, "the rank's places are free, not for money")
	var funds: int = EconomySystem.station_funds
	for i: int in 3:
		assert_not_null(force.hire(force.candidates[0].id, true, 1), "free pick %d" % i)
	assert_eq(EconomySystem.station_funds, funds, "free officers cost nothing")
	assert_eq(force.get_free_picks(), 0)
	_set_rank(16)
	force.free_taken = 17
	for i: int in 14:
		_officer()
	assert_eq(force.officers.size(), 17)
	for i: int in 3:
		var man: Officer = force.hire(force.candidates[0].id, false, 1) if not force.candidates.is_empty() else null
		if man == null:
			force.list_week = -1
			force.refresh_list(1)
			man = force.hire(force.candidates[0].id, false, 1)
		assert_not_null(man, "paid hire")
		assert_eq(man.status, Officer.STATUS_ARRIVING)
	assert_eq(EconomySystem.station_funds, funds - 6000, "$2,000 each")
	assert_eq(force.get_hire_block_reason(-1), OfficerForce.BLOCK_QUOTA_FULL, "20 at rank 16")


func test_arrival_forms_units_pays_wages_and_patrols() -> void:
	_set_rank(5)
	force.refresh_list(1)
	for i: int in 3:
		force.hire(force.candidates[0].id, true, 1)
	assert_eq(EconomySystem.paid_officers, 0, "no wage before they arrive")
	force.process_morning(2)
	assert_eq(EconomySystem.paid_officers, 3)
	assert_eq(force.units.size(), 2, "a pair and one alone")
	var unit: PoliceUnit = force.units[0]
	assert_eq(unit.officer_ids.size(), 2, "pairs")
	assert_eq(unit.number, 11)
	assert_eq(unit.get_call_sign(), tr("OFF_SIGN_PATROL").format({"n": 11}))
	assert_true(unit.home_district >= 0, "posted by default")
	assert_eq(CrimeSystem.patrol_units[unit.home_district].size(), 2)
	assert_near(CrimeSystem.compute_patrol_delta(unit.home_district), -6.0, 0.001, "-3 a day each")
	force.assign_district(unit.id, 1)
	assert_eq(CrimeSystem.patrol_units[1].size(), 1)
	force.assign_district(unit.id, -1)
	assert_eq(CrimeSystem.patrol_units[1].size(), 0, "reserve at the station")


func test_nobody_picked_the_academy_sends_after_days() -> void:
	_set_rank(4)
	force.sync_rank(3)
	assert_eq(force.get_free_picks(), 1)
	force.process_morning(4)
	assert_eq(force.officers.size(), 0, "still waiting for the player")
	force.process_morning(6)
	assert_eq(force.officers.size(), 1, "sent by the academy")


func test_officer_ranks_and_skill_points() -> void:
	var o: Officer = _officer()
	var expected: Dictionary = {0: 1, 299: 1, 300: 2, 800: 3, 1500: 4, 2500: 5, 4000: 6, 6000: 7, 8500: 8, 20000: 8}
	for xp: int in expected:
		assert_eq(force.cfg.officer_rank_for_xp(xp), expected[xp], "rank at %d" % xp)
	o.mood = 50
	force.add_xp(o, 800)
	assert_eq(o.rank, 3)
	assert_eq(o.skill_points, 2)
	assert_eq(o.mood, 70, "+10 for each promotion")
	assert_true(force.spend_point(o, &"driving"))
	assert_eq(o.get_skill(&"driving"), 6)
	force.add_xp(o, 8000)
	assert_eq(o.skill_points, 1 + 6, "2 at the top rank")


func test_training_steps_rooms_and_course() -> void:
	var o: Officer = _officer(5)
	assert_eq(force.get_training_block_reason(o, &"shooting"), OfficerForce.BLOCK_NO_ROOM)
	_own(&"shooting_range")
	assert_true(force.start_training(o, &"shooting"))
	o.energy = 100.0
	for shift: int in 4:
		for hour: int in 6:
			o.energy = 100.0
			force.process_hour(2, 10)
	assert_eq(o.get_skill(&"shooting"), 6, "four shifts = one point")
	assert_eq(o.xp, 80, "20 a shift")
	assert_eq(o.status, Officer.STATUS_READY, "done")
	assert_near(UnitOutcomes.training_step(force.cfg, 5, false), 0.25, 0.001)
	assert_near(UnitOutcomes.training_step(force.cfg, 7, false), 0.125, 0.001, "eight shifts above 7")
	assert_near(UnitOutcomes.training_step(force.cfg, 5, true), 0.3125, 0.001, "25% faster with the upgrade")
	var funds: int = EconomySystem.station_funds
	assert_true(force.send_to_course(o, &"driving", 5))
	assert_eq(EconomySystem.station_funds, funds - 1500)
	force.process_morning(7)
	assert_eq(o.status, Officer.STATUS_COURSE)
	force.process_morning(8)
	assert_eq(o.status, Officer.STATUS_READY)
	assert_eq(o.get_skill(&"driving"), 7, "+2")
	assert_eq(force.get_course_block_reason(o, &"driving"), OfficerForce.BLOCK_DONE, "once per skill")


func test_specialty_units_need_rank_room_vehicle_and_course() -> void:
	var o: Officer = _officer(6)
	assert_eq(force.get_specialty_block_reason(o, OfficerConfig.KIND_K9), OfficerForce.BLOCK_RANK)
	_set_rank(8)
	assert_true(force.learn_specialty(o, OfficerConfig.KIND_K9, 1))
	force.process_morning(3)
	assert_eq(o.specialty, OfficerConfig.KIND_K9)
	var crew: Array[Officer] = [o]
	assert_eq(force.get_unit_block_reason(OfficerConfig.KIND_K9, crew), OfficerForce.BLOCK_NO_ROOM)
	_own(&"kennel")
	assert_eq(force.get_unit_block_reason(OfficerConfig.KIND_K9, crew), OfficerForce.BLOCK_NO_VEHICLE)
	_own(&"k9_vehicle")
	var unit: PoliceUnit = force.create_unit(OfficerConfig.KIND_K9, crew)
	assert_not_null(unit, "K9 unit")
	assert_eq(unit.number, 31)
	assert_eq(unit.vehicle, &"k9_vehicle")
	var weak: Officer = _officer(3)
	assert_eq(force.get_specialty_block_reason(weak, OfficerConfig.KIND_MOTORCYCLE), OfficerForce.BLOCK_SKILL)


func test_helicopter_crew_comes_with_rank_17_outside_the_quota() -> void:
	_set_rank(17)
	_own(&"helicopter")
	force.auto_form_units()
	assert_eq(force.units.size(), 1)
	assert_eq(force.units[0].kind, OfficerConfig.KIND_AIR)
	assert_true(force.has_crew(force.units[0]))
	assert_eq(force.officers.size(), 0)


func test_wound_days_table() -> void:
	var cfg: OfficerConfig = force.cfg
	assert_eq(UnitOutcomes.wound_days(cfg, &"light", 1, false), 1)
	assert_eq(UnitOutcomes.wound_days(cfg, &"hurt", 1, false), 3)
	assert_eq(UnitOutcomes.wound_days(cfg, &"bad", 1, false), 7)
	assert_eq(UnitOutcomes.wound_days(cfg, &"light", 1, true), 0, "same day with the clinic")
	assert_eq(UnitOutcomes.wound_days(cfg, &"bad", 1, true), 5, "30% less with the clinic")
	assert_eq(UnitOutcomes.wound_days(cfg, &"hurt", 0, false), 2, "easy")
	assert_eq(UnitOutcomes.wound_days(cfg, &"bad", 2, false), 9, "hard")


func test_wounded_officer_leaves_and_returns_after_days() -> void:
	var a: Officer = _officer()
	var b: Officer = _officer()
	force.auto_form_units()
	var unit: PoliceUnit = force.units[0]
	b.mood = 60
	var returned: Array[int] = []
	var on_return: Callable = func(o: Officer) -> void: returned.append(o.id)
	force.officer_returned.connect(on_return)
	assert_eq(force.wound_officer(a, &"hurt", 5), 3)
	assert_eq(a.status, Officer.STATUS_HOSPITAL)
	assert_eq(b.mood, 50, "his partner takes it hard")
	assert_true(force.has_crew(unit), "one man goes on alone")
	force.wound_officer(b, &"hurt", 5)
	assert_eq(unit.state, PoliceUnit.STATE_OUT, "nobody left in the car")
	assert_true(force.visit_hospital(a, false, 6))
	assert_false(force.visit_hospital(a, false, 6), "once a day")
	force.process_morning(7)
	assert_eq(a.get_days_left(7), 1)
	force.process_morning(8)
	force.officer_returned.disconnect(on_return)
	assert_eq(a.status, Officer.STATUS_READY, "back on day 8")
	assert_eq(returned.size(), 2)
	assert_eq(unit.state, PoliceUnit.STATE_STATION)


func test_energy_shift_and_rest() -> void:
	var a: Officer = _officer()
	force.auto_form_units()
	var unit: PoliceUnit = force.units[0]
	unit.set_state(PoliceUnit.STATE_PATROL)
	var asked: Array[StringName] = []
	var on_ask: Callable = func(u: PoliceUnit) -> void: asked.append(u.id)
	force.rest_requested.connect(on_ask)
	for hour: int in 10:
		force.process_hour(2, 10)
	force.rest_requested.disconnect(on_ask)
	assert_near(a.energy, 20.0, 0.01, "8 an hour")
	assert_eq(asked.size(), 1, "asks once below 25")
	force.rest_unit(unit)
	assert_true(unit.resting)
	assert_false(unit.is_free())
	unit.set_state(PoliceUnit.STATE_STATION)
	for hour: int in 7:
		force.process_hour(3, 10)
	assert_false(unit.resting, "rested and out again")
	assert_true(a.energy >= 85.0)


func test_moods_praise_debt_and_transfer() -> void:
	var a: Officer = _officer()
	force.auto_form_units()
	a.mood = 50
	assert_eq(force.praise(force.units[0]), 1)
	assert_eq(a.mood, 55)
	assert_eq(force.praise(force.units[0]), 0, "once an hour")
	EconomySystem.station_funds = -10
	a.mood = 55
	force.process_day_end(3)
	assert_eq(a.mood, 54, "debt")
	a.mood = 0
	for day: int in 3:
		a.mood = 0
		force.process_day_end(day)
	assert_true(a.zero_mood_days >= 3)
	CrimeSystem.district_cleaned.emit(0)
	assert_eq(a.mood, 10, "+10 when a district is clean")


func test_rough_and_disciplined_patrols_change_trust() -> void:
	var a: Officer = _officer(2)
	force.auto_form_units()
	force.assign_district(force.units[0].id, 0)
	a.mood = 10
	var before: float = CrimeSystem.get_trust(0)
	force.process_day_end(1)
	assert_near(CrimeSystem.get_trust(0), before - 1.0, 0.01, "rude men cost trust")
	for s: StringName in OfficerConfig.SKILLS:
		a.skills[s] = 6
	force.process_day_end(2)
	assert_near(CrimeSystem.get_trust(0), before, 0.01, "+1 with discipline 5 and up")


func test_outcome_formulas() -> void:
	var cfg: OfficerConfig = force.cfg
	assert_near(UnitOutcomes.reaction_time(cfg, 10, 60), 1.0, 0.01)
	assert_near(UnitOutcomes.reaction_time(cfg, 1, 60), 4.0, 0.01)
	assert_true(UnitOutcomes.reaction_time(cfg, 5, 80) < UnitOutcomes.reaction_time(cfg, 5, 60), "15% faster in a good mood")
	assert_near(UnitOutcomes.turn_share(cfg, 3), 0.70, 0.001)
	assert_near(UnitOutcomes.turn_share(cfg, 9), 0.95, 0.001)
	assert_true(UnitOutcomes.slip_chance(cfg, 0.5, 3, true) > UnitOutcomes.slip_chance(cfg, 0.5, 3, false), "rain")
	assert_true(UnitOutcomes.slip_chance(cfg, 0.5, 3, false) > UnitOutcomes.slip_chance(cfg, 0.5, 8, false), "skill")
	assert_near(UnitOutcomes.slip_chance(cfg, 0.0, 1, true), 0.0, 0.0)
	assert_eq(UnitOutcomes.obedience(8), UnitOutcomes.OBEY_EXACT)
	assert_eq(UnitOutcomes.obedience(5), UnitOutcomes.OBEY_ADAPT)
	assert_eq(UnitOutcomes.obedience(2), UnitOutcomes.OBEY_OWN_WAY)
	var weak: float = UnitOutcomes.success_chance(3, 3, 1, 1, 50, 100.0, 0.1)
	var strong: float = UnitOutcomes.success_chance(8, 8, 5, 2, 80, 100.0, 0.1)
	assert_true(weak > 0.3 and weak < 0.6 and strong > 0.85, "weak %f strong %f" % [weak, strong])
	assert_true(UnitOutcomes.travel_speed(cfg, 5, true, 1.0, false) > UnitOutcomes.travel_speed(cfg, 5, false, 1.0, false))


func test_save_round_trip_through_json() -> void:
	_set_rank(5)
	force.refresh_list(1)
	for i: int in 3:
		force.hire(force.candidates[0].id, true, 1)
	force.process_morning(2)
	force.wound_officer(force.officers[0], &"hurt", 2)
	force.record_arrest(force.units[0], 1, true, "x")
	force.units[1].task = UnitTask.make(UnitTask.ROADBLOCK, Vector3(10, 0, 20), true)
	PartnerBond.shared().change(&"rafi", 15)
	PartnerBond.shared().set_companions(&"meir")
	var data: Dictionary = SaveSystem.collect_save_data(1)
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(data)) as Dictionary
	var before: String = JSON.stringify(force.get_save_state())
	force.reset_state()
	PartnerBond.shared().reset_state()
	assert_eq(force.officers.size(), 0)
	SaveSystem.apply_save_data(parsed)
	assert_eq(JSON.stringify(JSON.parse_string(JSON.stringify(force.get_save_state()))), JSON.stringify(JSON.parse_string(before)), "same roster")
	assert_eq(force.units[1].task.kind, UnitTask.ROADBLOCK, "the running order too")
	assert_eq(PartnerBond.shared().get_trust(&"rafi"), 65)
	assert_eq(PartnerBond.shared().get_companion_choice(), &"meir")


func test_partner_trust_events_and_tiers() -> void:
	var bond: PartnerBond = PartnerBond.shared()
	bond.reset_state()
	assert_eq(bond.get_trust(&"rafi"), 50)
	assert_eq(bond.get_tier(&"rafi"), PartnerBond.TIER_NORMAL)
	bond.add_event(&"rafi", &"personal_mission")
	assert_eq(bond.get_trust(&"rafi"), 60)
	assert_true(bond.covers_by_himself(&"rafi"), "covers without a command from 60")
	assert_false(bond.covers_by_himself(&"meir"))
	bond.add_event(&"partners", &"hurt_surrendered")
	assert_eq(bond.get_trust(&"meir"), 42)
	for i: int in 5:
		bond.add_event(&"meir", &"left_alone")
	assert_eq(bond.get_tier(&"meir"), PartnerBond.TIER_COLD)
	assert_near(bond.reaction_time(&"meir"), 1.5, 0.001)
	bond.change(&"rafi", 80)
	assert_true(bond.gives_golden_hints(&"rafi"))
	assert_eq(bond.get_trust(&"rafi"), 100)

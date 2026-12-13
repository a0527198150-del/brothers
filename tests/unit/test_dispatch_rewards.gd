extends TestCase
## Dispatch rewards and crime progress: XP share and bonuses (+50% clean, +25% self transport, flat
## +100 / +150 / -200 / -100), trust events, never a rank down; crime progress per mission and per call
## (once per mission, not on replay, x1.5 clean), the floor 35, the clean-district grant and 500 XP
## once; the salary period setting (weekly / daily).

const CRIME_SCRIPT: GDScript = preload("res://autoload/crime_system.gd")
const ECONOMY_SCRIPT: GDScript = preload("res://autoload/economy_system.gd")
const SOUTH: int = 0

var _saved_states: Dictionary = {}
var _saved_replay: bool = false


func before_each() -> void:
	_saved_states.clear()
	for system: Node in [RankSystem, EconomySystem, CrimeSystem]:
		_saved_states[system.name] = system.call("get_save_state")
	_saved_replay = MissionManager.is_replay
	RankSystem.reset_state()


func after_each() -> void:
	for system: Node in [RankSystem, EconomySystem, CrimeSystem]:
		system.call("apply_save_state", _saved_states[system.name])
	MissionManager.is_replay = _saved_replay


func _call(xp: int, suspects: int, arrested: int, escaped: int = 0) -> DispatchCall:
	var dispatch_call: DispatchCall = DispatchCall.new()
	dispatch_call.xp = xp
	dispatch_call.money = 200
	dispatch_call.suspects_count = suspects
	dispatch_call.arrested_count = arrested
	dispatch_call.escaped_count = escaped
	return dispatch_call


func _flat() -> Dictionary:
	return RankSystem.table.flat_bonuses


func test_base_xp_share() -> void:
	assert_eq(DispatchRewards.compute_base_xp(100, 2, 2), 100, "everyone arrested")
	assert_eq(DispatchRewards.compute_base_xp(100, 1, 2), 50, "half of them")
	assert_eq(DispatchRewards.compute_base_xp(150, 1, 3), 50)
	assert_eq(DispatchRewards.compute_base_xp(100, 0, 2), 0, "nobody arrested")
	assert_eq(DispatchRewards.compute_base_xp(50, 0, 0), 50, "a call with no suspects pays all")


func test_clean_and_self_transport_bonuses() -> void:
	var clean_call: DispatchCall = _call(120, 2, 2)
	var plan: Dictionary = DispatchRewards.plan(clean_call, 120.0)
	assert_true(bool(plan["clean"]), "all arrested, nothing happened")
	assert_eq(int(plan["base_xp"]), 120)
	assert_eq(int(plan["money"]), 200, "fixed money")
	assert_eq(DispatchRewards.compute_total_xp(plan, 0.5, 0.25, _flat()), 180, "+50% clean")
	clean_call.self_transport = true
	plan = DispatchRewards.plan(clean_call, 120.0)
	assert_eq(DispatchRewards.compute_total_xp(plan, 0.5, 0.25, _flat()), 210, "+50% clean +25% transport")
	assert_eq(RankSystem.compute_xp(&"dispatch", 120, true, true), 210, "RankSystem agrees")
	var partial: DispatchCall = _call(120, 2, 1, 1)
	plan = DispatchRewards.plan(partial, 120.0)
	assert_false(bool(plan["clean"]), "one got away")
	assert_eq(int(plan["base_xp"]), 60)
	assert_true(bool(plan["crime_drop"]))
	var escaped: DispatchCall = _call(120, 2, 0, 2)
	plan = DispatchRewards.plan(escaped, 120.0)
	assert_eq(int(plan["base_xp"]), 0)
	assert_eq(int(plan["money"]), 0, "nobody caught, no money")
	assert_false(bool(plan["crime_drop"]))


func test_flat_bonuses_and_penalties() -> void:
	var armed: DispatchCall = _call(200, 1, 1)
	armed.armed = true
	armed.surrendered_armed_count = 1
	var plan: Dictionary = DispatchRewards.plan(armed, 120.0)
	assert_eq(plan["bonus_ids"], [&"shot_prevented"] as Array[StringName], "an armed man gave up without a shot")
	assert_eq(DispatchRewards.compute_total_xp(plan, 0.5, 0.25, _flat()), 300 + 100)
	assert_true((plan["trust_events"] as Array).has(&"harm_prevented"))
	armed.add_incident(&"shot_fired")
	plan = DispatchRewards.plan(armed, 120.0)
	assert_true((plan["bonus_ids"] as Array).is_empty(), "a shot was fired: no shot prevented")
	var hurt: DispatchCall = _call(100, 1, 1)
	hurt.add_incident(&"civilian_hurt")
	hurt.add_incident(&"unjustified_shot")
	hurt.add_incident(&"life_saved")
	plan = DispatchRewards.plan(hurt, 120.0)
	assert_false(bool(plan["clean"]), "a civilian was hurt")
	assert_eq(DispatchRewards.compute_total_xp(plan, 0.5, 0.25, _flat()), 100 + 150 - 200 - 100)
	var events: Array = plan["trust_events"] as Array
	assert_true(events.has(&"pedestrian_hit") and events.has(&"unjustified_shot") and not events.has(&"clean_arrest"))


func test_kid_talk_is_not_an_arrest() -> void:
	var kid: DispatchCall = _call(60, 1, 0)
	kid.talked_count = 1
	var plan: Dictionary = DispatchRewards.plan(kid, 120.0)
	assert_eq(int(plan["base_xp"]), 60, "the call is handled")
	assert_false(bool(plan["clean"]), "no clean-arrest bonus for a talk")
	assert_true((plan["trust_events"] as Array).has(&"youth_club_activity"), "trust up in the district")
	kid.response_s = 90.0
	assert_true((DispatchRewards.plan(kid, 120.0)["trust_events"] as Array).has(&"fast_response"), "came within 2 minutes")
	kid.response_s = 130.0
	assert_false((DispatchRewards.plan(kid, 120.0)["trust_events"] as Array).has(&"fast_response"))


func test_penalty_never_drops_rank_or_below_zero() -> void:
	assert_eq(RankSystem.xp, 0)
	RankSystem.add_bonus_xp(&"civilian_hurt")
	assert_eq(RankSystem.xp, 0, "XP never below 0")
	RankSystem.add_xp(&"debug", 1000)
	assert_eq(RankSystem.rank, 2)
	RankSystem.add_bonus_xp(&"civilian_hurt")
	assert_eq(RankSystem.xp, 800)
	assert_eq(RankSystem.rank, 2, "never a rank down (CLAUDE.md 7.4)")


func test_call_progress_and_floor() -> void:
	var start: float = CrimeSystem.get_crime(SOUTH)
	assert_near(CrimeSystem.apply_call_progress(SOUTH, &"shoplifting", false), -1.0, 0.001)
	assert_near(CrimeSystem.apply_call_progress(SOUTH, &"shoplifting", true), -1.5, 0.001, "x1.5 when clean")
	assert_near(CrimeSystem.apply_call_progress(SOUTH, &"store_robbery", true), -4.5, 0.001, "3 x 1.5")
	assert_near(CrimeSystem.apply_call_progress(SOUTH, &"no_such_call", false), -2.0, 0.001, "the default number")
	assert_near(CrimeSystem.get_crime(SOUTH), start - 9.0, 0.001)
	CrimeSystem.set_crime(SOUTH, 36.0)
	CrimeSystem.apply_call_progress(SOUTH, &"store_robbery", true)
	assert_near(CrimeSystem.get_crime(SOUTH), 35.0, 0.001, "floor 35 while the head is free")


func test_mission_progress_once_and_not_on_replay() -> void:
	var cs: Node = CRIME_SCRIPT.new()
	add_child(cs)
	var start: float = cs.get_crime(SOUTH)
	assert_near(cs.apply_mission_progress(&"m_0_1", SOUTH), -5.0, 0.001, "m_0_1 removes 5")
	assert_near(cs.apply_mission_progress(&"m_0_1", SOUTH), 0.0, 0.001, "only once")
	assert_near(cs.apply_mission_progress(&"m_1_10", SOUTH), -12.0, 0.001, "a fall mission removes 12")
	assert_near(cs.apply_mission_progress(&"m_9_9", SOUTH), -8.0, 0.001, "story default")
	assert_near(cs.apply_mission_progress(&"side_1", SOUTH, &"side_mission", &"side"), -4.0, 0.001, "side default")
	assert_near(cs.get_crime(SOUTH), start - 29.0, 0.001)
	MissionManager.is_replay = true
	cs.call("_on_mission_completed", &"m_1_1")
	assert_near(cs.get_crime(SOUTH), start - 29.0, 0.001, "a replay changes nothing")
	MissionManager.is_replay = false
	cs.call("_on_mission_completed", &"m_1_1")
	assert_near(cs.get_crime(SOUTH), start - 35.0, 0.001, "mission 1.1 removes 6 when it completes")
	var saved: Dictionary = cs.get_save_state()
	assert_true((saved["progress_missions"] as Array).has("m_1_1"), "saved")
	var other: Node = CRIME_SCRIPT.new()
	add_child(other)
	other.apply_save_state(saved)
	assert_near(other.apply_mission_progress(&"m_1_1", SOUTH), 0.0, 0.001, "still once after loading")
	other.free()
	cs.free()


func test_clean_district_grant_and_xp_once() -> void:
	CrimeSystem.reset_state()
	EconomySystem.reset_state()
	var funds: int = EconomySystem.station_funds
	CrimeSystem.arrest_boss(&"snake")
	var cleaned: Array[int] = CrimeSystem.complete_pending_cleanups()
	assert_true(cleaned.has(SOUTH), "the Snake's districts are cleaned, the South Quarter among them")
	var count: int = cleaned.size()
	assert_eq(CrimeSystem.get_crime(SOUTH), 0.0)
	assert_eq(EconomySystem.station_funds, funds + 20000 * count, "$20,000 city grant per district")
	assert_eq(RankSystem.xp, 500 * count, "+500 XP per district")
	CrimeSystem.pending_clean[SOUTH] = true
	CrimeSystem.complete_pending_cleanups()
	assert_eq(EconomySystem.station_funds, funds + 20000 * count, "the grant is paid once")
	assert_eq(RankSystem.xp, 500 * count, "the XP once")
	CrimeSystem.apply_event(SOUTH, &"crime_succeeded")
	CrimeSystem.apply_event(SOUTH, &"crime_succeeded")
	CrimeSystem.apply_event(SOUTH, &"crime_succeeded")
	CrimeSystem.apply_event(SOUTH, &"crime_succeeded")
	assert_true(CrimeSystem.get_crime(SOUTH) <= 10.0, "a clean district never goes above 10")


func test_salary_weekly_and_daily() -> void:
	var weekly: Node = ECONOMY_SCRIPT.new()
	add_child(weekly)
	assert_eq(weekly.config.salary_mode, &"weekly", "weekly is the default")
	assert_false(weekly.is_salary_daily())
	weekly.process_clock(6, 12.0)
	assert_eq(weekly.personal_funds, 0, "nothing before day 7")
	weekly.process_clock(7, 8.0)
	assert_eq(weekly.personal_funds, 650, "500 + 150 x rank 1 on day 7")
	weekly.free()
	var daily: Node = ECONOMY_SCRIPT.new()
	daily.config = (load("res://data/economy/economy_config.tres") as Resource).duplicate()
	daily.config.set(&"salary_mode", &"daily")
	add_child(daily)
	daily.reset_state()
	assert_true(daily.is_salary_daily())
	assert_eq(daily.compute_salary_payment(1), 93, "650 / 7, rounded")
	daily.process_clock(1, 7.0)
	assert_eq(daily.personal_funds, 0, "before the pay hour")
	daily.process_clock(1, 8.0)
	assert_eq(daily.personal_funds, 93, "day 1")
	daily.process_clock(1, 20.0)
	assert_eq(daily.personal_funds, 93, "once a day")
	daily.process_clock(7, 8.0)
	assert_eq(daily.personal_funds, 93 * 7, "a week of daily pay is about one weekly salary")
	var missions_before: Array[StringName] = MissionManager.completed_missions.duplicate()
	MissionManager.completed_missions.append(&"m_0_4")
	var station_before: int = daily.station_funds
	daily.process_clock(13, 8.0)
	assert_eq(daily.station_funds, station_before, "no city budget between the weeks")
	daily.process_clock(14, 8.0)
	assert_eq(daily.station_funds, station_before + 500, "the city budget stays weekly (500 x rank 1)")
	assert_eq(daily.personal_funds, 93 * 14, "and the salary keeps coming every day")
	MissionManager.completed_missions = missions_before
	daily.free()

extends TestCase
## CrimeSystem: districts, tiers, floor 35, cleaning after the head's arrest, events, patrols,
## criminal-car counts, trust.

const CRIME_SCRIPT: GDScript = preload("res://autoload/crime_system.gd")
const START_CRIME: Array[float] = [85.0, 80.0, 85.0, 80.0, 60.0, 50.0, 90.0]
const START_TRUST: Array[float] = [20.0, 25.0, 15.0, 20.0, 40.0, 35.0, 10.0]

var cs: Node = null


func before_each() -> void:
	cs = CRIME_SCRIPT.new()
	add_child(cs)


func after_each() -> void:
	cs.free()
	cs = null


func test_seven_districts_with_start_values() -> void:
	assert_eq(cs.districts.size(), Constants.DISTRICT_COUNT)
	for i: int in Constants.DISTRICT_COUNT:
		assert_eq(cs.get_crime(i), START_CRIME[i], "crime of %d" % i)
		assert_eq(cs.get_trust(i), START_TRUST[i], "trust of %d" % i)
		assert_true(cs.boss_free[i])
		var key: String = cs.get_district_name_key(i)
		assert_true(TestCase.has_hebrew_letter(_text_of(key)), "%s translated" % key)
	assert_eq(cs.get_district_index(&"south_quarter"), 0)
	assert_eq(cs.get_district_index(&"outskirts"), 6)


func test_tiers_are_exact() -> void:
	var cases: Dictionary = {100.0: 0, 75.0: 0, 74.9: 1, 74.0: 1, 50.0: 1, 49.9: 2, 25.0: 2, 24.9: 3, 1.0: 3, 0.5: 3, 0.0: 4}
	for value: float in cases:
		assert_eq(cs.get_tier_for_value(value), int(cases[value]), "tier of %s" % value)
	assert_eq(cs.get_tier_id(0), &"controlled")
	assert_eq(cs.get_tier_id(4), &"clean")
	for tier: int in 5:
		assert_true(TestCase.has_hebrew_letter(_text_of(cs.get_tier_name_key(tier))), "tier %d name" % tier)


func test_floor_35_while_head_is_free() -> void:
	assert_eq(cs.change_crime(0, -100.0), 35.0, "floor")
	assert_eq(cs.get_tier(0), cs.TIER_RECOVERING, "best tier before the arrest")
	cs.apply_event(0, &"hotspot_cleared")
	assert_eq(cs.get_crime(0), 35.0)


func test_head_arrest_cleans_districts_next_morning() -> void:
	var cleaned_seen: Array[int] = []
	cs.district_cleaned.connect(func(district: int) -> void: cleaned_seen.append(district))
	cs.change_crime(0, -100.0)
	var affected: Array[int] = cs.arrest_boss(&"snake")
	assert_eq(affected, [0, 1] as Array[int], "south quarter and old market")
	assert_false(cs.boss_free[0])
	assert_eq(cs.change_crime(0, -10.0), 25.0, "no floor any more")
	assert_eq(cleaned_seen.size(), 0, "not before the morning")
	cs._on_hour_changed(cs.config.morning_hour)
	assert_eq(cleaned_seen, [0, 1] as Array[int])
	assert_eq(cs.get_crime(0), 0.0)
	assert_eq(cs.get_crime(1), 0.0)
	assert_eq(cs.get_tier(1), cs.TIER_CLEAN)
	assert_eq(cs.change_crime(0, 50.0), 10.0, "a clean district stays at 10 or less")
	assert_eq(cs.complete_pending_cleanups().size(), 0, "only once")
	assert_eq(cleaned_seen.size(), 2)
	assert_eq(cs.arrest_boss(&"snake").size(), 0, "already arrested")


func test_crime_never_above_start_value() -> void:
	cs.apply_event(0, &"crime_succeeded")
	assert_eq(cs.get_crime(0), 85.0)
	cs.change_crime(0, -5.0)
	cs.apply_event(0, &"crime_succeeded")
	assert_eq(cs.get_crime(0), 83.0)
	cs.apply_event(0, &"call_unanswered")
	assert_eq(cs.get_crime(0), 85.0, "capped at the start value")


func test_event_values() -> void:
	assert_near(cs.apply_event(1, &"hotspot_cleared"), -4.0, 0.0001)
	assert_near(cs.apply_event(1, &"criminal_car_stopped", 0.0, true), -3.0, 0.0001, "clean x1.5")
	assert_near(cs.apply_event(1, &"dispatch_arrest", -2.0, true), -3.0, 0.0001, "-2 x1.5")
	assert_near(cs.apply_event(1, &"dispatch_arrest"), -1.0, 0.0001, "mildest")
	assert_near(cs.apply_event(1, &"story_mission", -20.0), -12.0, 0.0001, "clamped to -12")
	assert_near(cs.apply_event(1, &"side_mission"), -3.0, 0.0001)
	assert_near(cs.apply_event(1, &"story_mission", -12.0, true), -12.0, 0.0001, "missions: no clean bonus")
	assert_near(cs.get_crime(1), 80.0 - 4.0 - 3.0 - 3.0 - 1.0 - 12.0 - 3.0 - 12.0, 0.0001)
	assert_near(cs.apply_event(1, &"criminal_car_escaped"), 1.0, 0.0001)


func test_player_patrol_daily_cap() -> void:
	for i: int in 5:
		cs.apply_event(4, &"player_patrol_hour")
	assert_eq(cs.get_crime(4), 57.0, "at most -3 a day")
	cs.process_day_end()
	cs.apply_event(4, &"player_patrol_hour")
	assert_eq(cs.get_crime(4), 56.0, "new day")


func test_idle_day_rises_only_without_activity() -> void:
	cs.change_crime(4, -10.0)
	cs.process_day_end()
	assert_eq(cs.get_crime(4), 50.0, "activity today: no rise")
	cs.process_day_end()
	assert_eq(cs.get_crime(4), 52.0, "a day without police: +2")
	cs.arrest_boss(&"fox")
	cs.process_day_end()
	assert_eq(cs.get_crime(4), 52.0, "head arrested: no idle rise")


func test_patrol_units_half_from_the_fourth() -> void:
	for i: int in 4:
		assert_true(cs.add_patrol_unit(6, &"cruiser"))
	assert_near(cs.compute_patrol_delta(6), -10.5, 0.0001)
	assert_false(cs.add_patrol_unit(6, &"submarine"))
	cs.remove_patrol_unit(6, &"cruiser")
	cs.add_patrol_unit(6, &"detectives")
	assert_near(cs.compute_patrol_delta(6), -9.5, 0.0001, "three cruisers full, detectives half")
	cs.record_activity(6)
	cs.process_day_end()
	assert_eq(cs.get_crime(6), 80.5)


func test_criminal_car_formula_matches_part_a_table() -> void:
	var table: Array[Array] = [[100.0, 8, 12], [85.0, 7, 11], [70.0, 6, 9], [60.0, 5, 8], [50.0, 4, 6], [35.0, 3, 5], [20.0, 2, 3], [10.0, 1, 2], [5.0, 1, 1], [0.0, 0, 0]]
	for row: Array in table:
		assert_eq(cs.compute_criminal_car_count(row[0], false, Constants.QUALITY_HIGH), row[1], "day at %s" % row[0])
		assert_eq(cs.compute_criminal_car_count(row[0], true, Constants.QUALITY_HIGH), row[2], "night at %s" % row[0])
	assert_eq(cs.compute_criminal_car_count(100.0, false, Constants.QUALITY_LOW), 7, "low: half of 15")
	assert_eq(cs.compute_criminal_car_count(100.0, true, Constants.QUALITY_MEDIUM), 12, "medium: half of 25")
	assert_eq(cs.get_criminal_car_count(6, true, Constants.QUALITY_MEDIUM), 11, "outskirts 90 at night")


func test_arrest_clean_multiplier_by_context() -> void:
	assert_near(cs.apply_arrest(0, &"gang_member", &"dispatch", true), -1.5, 0.0001)
	assert_near(cs.apply_arrest(0, &"gang_member", &"open_world", false), -1.0, 0.0001)
	assert_near(cs.apply_arrest(0, &"gang_member", &"mission", true), -1.0, 0.0001, "missions: no x1.5")
	assert_near(cs.apply_arrest(0, &"petty", &"open_world", true), -0.75, 0.0001)
	assert_near(cs.apply_arrest(0, &"armed_soldier", &"open_world", true), -3.0, 0.0001)
	assert_eq(cs.get_trust(0), 24.0, "+1 trust for each of the 4 clean arrests")


func test_trust_events_and_tiers() -> void:
	var cases: Dictionary = {0.0: 0, 24.9: 0, 25.0: 1, 49.0: 1, 50.0: 2, 74.9: 2, 75.0: 3, 100.0: 3}
	for value: float in cases:
		assert_eq(cs.get_trust_tier_for_value(value), int(cases[value]), "trust tier of %s" % value)
	assert_eq(cs.apply_trust_event(6, &"pedestrian_hit"), 5.0)
	assert_eq(cs.apply_trust_event(6, &"innocent_arrested"), 1.0)
	assert_eq(cs.apply_trust_event(6, &"unjustified_shot"), 0.0, "never below 0")
	assert_eq(cs.apply_trust_event(6, &"resident_side_mission"), 3.0, "mildest of +3..+5")
	assert_eq(cs.apply_trust_event(6, &"resident_side_mission", 9.0), 8.0, "clamped to +5")
	for tier: int in 4:
		assert_true(TestCase.has_hebrew_letter(_text_of(cs.get_trust_tier_name_key(tier))))


func test_tier_improvement_signals_and_trust_bonus() -> void:
	var tiers: Array[int] = []
	var values: Array[float] = []
	cs.tier_changed.connect(func(_d: int, _old: int, new_tier: int) -> void: tiers.append(new_tier))
	cs.crime_changed.connect(func(_d: int, value: float) -> void: values.append(value))
	cs.set_crime(5, 49.0)
	assert_eq(tiers, [cs.TIER_RECOVERING] as Array[int])
	assert_eq(values, [49.0] as Array[float])
	assert_eq(cs.get_trust(5), 40.0, "+5 trust for a better tier")
	cs.set_crime(5, 49.0)
	assert_eq(values.size(), 1, "no signal without a change")


func test_save_state_round_trip() -> void:
	cs.change_crime(2, -20.0)
	cs.apply_trust_event(2, &"property_returned")
	cs.add_patrol_unit(2, &"k9")
	cs.arrest_boss(&"baron")
	var text: String = JSON.stringify(cs.get_save_state())
	var other: Node = CRIME_SCRIPT.new()
	add_child(other)
	other.apply_save_state(JSON.parse_string(text))
	assert_eq(other.get_crime(2), 65.0)
	assert_eq(other.get_trust(2), 23.0, "15 +5 (better tier) +3")
	assert_false(other.boss_free[2])
	assert_true(other.pending_clean[2])
	assert_eq(other.patrol_units[2], [&"k9"])
	assert_eq(other.get_crime(0), 85.0, "other districts unchanged")
	other.free()


func test_cleaned_districts_pay_grant_and_xp_through_signals() -> void:
	CrimeSystem.reset_state()
	EconomySystem.reset_state()
	RankSystem.reset_state()
	CrimeSystem.arrest_boss(&"snake")
	assert_eq(EconomySystem.station_funds, 5000, "nothing before the morning")
	CrimeSystem.complete_pending_cleanups()
	assert_eq(EconomySystem.station_funds, 5000 + 40000, "two districts x $20,000")
	assert_eq(RankSystem.xp, 1000, "two districts x 500 XP")
	CrimeSystem.complete_pending_cleanups()
	assert_eq(EconomySystem.station_funds, 45000, "once")
	CrimeSystem.reset_state()
	EconomySystem.reset_state()
	RankSystem.reset_state()

## Hebrew text of [param key] from strings.csv or, before the lead merged it, localization/parts/systems.csv.
static func _text_of(key: String) -> String:
	for path: String in ["res://localization/strings.csv", "res://localization/parts/systems.csv"]:
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		while not file.eof_reached():
			var row: PackedStringArray = file.get_csv_line()
			if row.size() >= 2 and row[0] == key:
				return row[1]
	return ""

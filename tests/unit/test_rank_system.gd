extends TestCase
## RankSystem: the ladder from plan 00 (exact thresholds), XP rules, rank 20 flag, unlocks, caps.

const RANK_SCRIPT: GDScript = preload("res://autoload/rank_system.gd")
const EXPECTED_XP: Array[int] = [0, 1000, 2500, 4500, 7000, 10000, 14000, 18500, 23500, 29000, 35000, 41500, 48500, 56000, 64000, 72500, 81000, 89000, 95000, 100000]
const EXPECTED_CAPS: Array[int] = [0, 0, 0, 1, 3, 3, 3, 3, 7, 7, 7, 7, 7, 13, 13, 20, 20, 20, 20, 30]
const SHADOW_FLAG: StringName = &"shadow_arrested"

var rs: Node = null


func before_each() -> void:
	rs = RANK_SCRIPT.new()
	add_child(rs)
	GameState.flags.erase(SHADOW_FLAG)


func after_each() -> void:
	rs.free()
	rs = null
	GameState.flags.erase(SHADOW_FLAG)


func test_table_has_twenty_ranks_with_exact_thresholds() -> void:
	assert_eq(rs.get_max_rank(), 20, "rank count")
	for i: int in EXPECTED_XP.size():
		assert_eq(rs.get_xp_required(i + 1), EXPECTED_XP[i], "xp of rank %d" % (i + 1))
	var top: RankData = rs.get_rank_data(20)
	assert_eq(top.required_flag, SHADOW_FLAG, "rank 20 needs the Shadow arrested")


func test_rank_names_are_hebrew_keys() -> void:
	for rank_number: int in range(1, 21):
		var key: String = rs.get_rank_name_key(rank_number)
		assert_eq(key, "RANK_NAME_%d" % rank_number)
		assert_true(TestCase.has_hebrew_letter(_text_of(key)), "%s translated" % key)
	for rank_number: int in range(1, 21):
		for unlock_id: StringName in rs.get_unlocks_for_rank(rank_number):
			var unlock_key: String = rs.get_unlock_name_key(unlock_id)
			assert_true(TestCase.has_hebrew_letter(_text_of(unlock_key)), "%s translated" % unlock_key)


func test_thresholds_are_exact() -> void:
	rs.add_xp(&"mission", 999)
	assert_eq(rs.rank, 1, "999 xp")
	rs.add_xp(&"mission", 1)
	assert_eq(rs.rank, 2, "1000 xp")
	rs.add_xp(&"mission", 1499)
	assert_eq(rs.rank, 2, "2499 xp")
	rs.add_xp(&"mission", 1)
	assert_eq(rs.rank, 3, "2500 xp")
	for i: int in range(1, EXPECTED_XP.size() - 1):
		assert_eq(rs.compute_rank_for_xp(EXPECTED_XP[i], false), i + 1, "exact %d" % EXPECTED_XP[i])
		assert_eq(rs.compute_rank_for_xp(EXPECTED_XP[i] - 1, false), i, "below %d" % EXPECTED_XP[i])


func test_mission_xp_is_fixed() -> void:
	assert_eq(rs.add_xp(&"mission", 400, true, true), 400, "mission ignores clean and transport")
	assert_eq(rs.add_xp(&"story", 1000, true), 1000, "story fixed")
	assert_eq(rs.add_xp(&"side", 500, true), 500, "side fixed")
	assert_eq(rs.xp, 1900)


func test_clean_bonus_only_for_dispatch_and_open_world() -> void:
	assert_eq(rs.compute_xp(&"dispatch", 100, true), 150, "dispatch clean +50%")
	assert_eq(rs.compute_xp(&"dispatch", 100, false), 100, "dispatch not clean")
	assert_eq(rs.compute_xp(&"open_world", 40, true), 60, "open world clean")
	assert_eq(rs.compute_xp(&"open_world", 40, true, true), 70, "clean + self transport on the base")
	assert_eq(rs.compute_xp(&"open_world", 80, false, true), 100, "self transport +25%")
	assert_eq(rs.compute_xp(&"challenge", 100, true), 100, "challenge fixed")
	assert_eq(rs.award_open_world_arrest(&"armed_soldier", true), 225, "armed soldier 150 x1.5")
	assert_eq(rs.award_open_world_arrest(&"petty", false), 40, "petty 40")


func test_flat_bonuses_and_penalties() -> void:
	assert_eq(rs.add_bonus_xp(&"shot_prevented"), 100)
	assert_eq(rs.add_bonus_xp(&"life_saved"), 150)
	assert_eq(rs.xp, 250)
	assert_eq(rs.add_bonus_xp(&"civilian_hurt"), -200)
	assert_eq(rs.add_bonus_xp(&"unjustified_shot"), -50, "xp never below 0")
	assert_eq(rs.xp, 0)


func test_rank_never_goes_down() -> void:
	rs.add_xp(&"mission", 2600)
	assert_eq(rs.rank, 3)
	for i: int in 20:
		rs.add_bonus_xp(&"civilian_hurt")
	assert_eq(rs.xp, 0, "xp clamped")
	assert_eq(rs.rank, 3, "rank kept")


func test_rank_up_signals_unlocks_and_ceremonies() -> void:
	var ranks_seen: Array[int] = []
	var unlocks_seen: Array[StringName] = []
	rs.rank_up.connect(func(new_rank: int) -> void: ranks_seen.append(new_rank))
	rs.unlock_granted.connect(func(unlock_id: StringName) -> void: unlocks_seen.append(unlock_id))
	assert_true(rs.is_unlocked(&"partners"), "rank 1 unlock at start")
	rs.add_xp(&"mission", 2500)
	assert_eq(ranks_seen, [2, 3] as Array[int], "both ranks emitted")
	for unlock_id: StringName in [&"handcuffs", &"flashlight", &"old_cruiser", &"vest_1", &"service_pistol", &"taser"]:
		assert_true(unlocks_seen.has(unlock_id), "granted %s" % unlock_id)
		assert_true(rs.is_unlocked(unlock_id), "unlocked %s" % unlock_id)
	assert_true(rs.has_pending_ceremony())
	assert_eq(rs.pop_pending_ceremony(), 2)
	assert_eq(rs.pop_pending_ceremony(), 3)
	assert_eq(rs.pop_pending_ceremony(), 0)
	assert_eq(rs.get_ceremony_size(5), &"large")
	assert_eq(rs.get_ceremony_size(20), &"huge")
	assert_eq(rs.get_ceremony_size(2), &"small")


func test_rank_twenty_needs_shadow_flag() -> void:
	rs.add_xp(&"mission", 100000)
	assert_eq(rs.rank, 19, "100,000 xp without the flag")
	GameState.set_flag(SHADOW_FLAG, true)
	assert_eq(rs.rank, 20, "flag set -> rank 20")
	assert_true(rs.is_unlocked(&"headquarters"))


func test_flag_alone_is_not_enough() -> void:
	GameState.set_flag(SHADOW_FLAG, true)
	rs.add_xp(&"mission", 99999)
	assert_eq(rs.rank, 19, "99,999 xp")
	rs.add_xp(&"mission", 1)
	assert_eq(rs.rank, 20, "100,000 xp with the flag")


func test_officer_caps_and_free_officers() -> void:
	for i: int in EXPECTED_CAPS.size():
		assert_eq(rs.get_officer_cap(i + 1), EXPECTED_CAPS[i], "cap at rank %d" % (i + 1))
	var free_expected: Dictionary = {4: 1, 5: 2, 9: 4, 14: 6, 16: 4}
	for rank_number: int in range(1, 21):
		assert_eq(rs.get_free_officers_at(rank_number), int(free_expected.get(rank_number, 0)), "free at %d" % rank_number)


func test_mission_gates() -> void:
	rs.add_xp(&"mission", 7000)
	assert_eq(rs.rank, 5)
	assert_false(rs.can_start_mission(&"m_1_10"), "1.10 needs rank 6")
	assert_true(rs.can_start_mission(&"m_1_3"), "no gate")
	rs.add_xp(&"mission", 3000)
	assert_true(rs.can_start_mission(&"m_1_10"), "rank 6")
	rs.add_xp(&"mission", 85000)
	assert_eq(rs.rank, 19)
	assert_false(rs.can_start_mission(&"m_5_10"), "95,000 < 97,000")
	rs.add_xp(&"mission", 2000)
	assert_true(rs.can_start_mission(&"m_5_10"), "97,000 and rank 19")


func test_district_cleaned_gives_500_once() -> void:
	rs._on_district_cleaned(2)
	rs._on_district_cleaned(2)
	assert_eq(rs.xp, 500)


func test_progress_values() -> void:
	rs.add_xp(&"mission", 1750)
	assert_eq(rs.get_xp_to_next_rank(), 750)
	assert_near(rs.get_progress_to_next_rank(), 0.5, 0.0001)


func test_save_state_round_trip() -> void:
	rs.add_xp(&"mission", 4600)
	rs._on_district_cleaned(1)
	var text: String = JSON.stringify(rs.get_save_state())
	var other: Node = RANK_SCRIPT.new()
	add_child(other)
	other.apply_save_state(JSON.parse_string(text))
	assert_eq(other.xp, rs.xp)
	assert_eq(other.rank, 4)
	assert_true(other.is_unlocked(&"radio_upgrade"))
	assert_eq(other.pending_ceremonies, rs.pending_ceremonies)
	assert_eq(other.cleaned_districts_rewarded, [1] as Array[int])
	other.free()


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

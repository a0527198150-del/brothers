extends TestCase
## MissionManager: the 7 data-driven missions (partC), the step flow of 0.1, grades and money (partE 8.1),
## rewards through RankSystem / EconomySystem / CrimeSystem, unlocks, checkpoints, failure and replay.
## Both autoloads are driven by tick() here, with their _process switched off.

const M01: StringName = &"m_0_1"
const MISSION_IDS: Array[StringName] = [&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4", &"m_1_1", &"m_1_2", &"m_1_3"]
const PARTS_DIR: String = "res://localization/parts"

var _saved_xp: int = 0
var _saved_station: int = 0
var _saved_personal: int = 0
var _saved_trust: Array[float] = []
var _saved_flags: Dictionary = {}
var _saved_states: Dictionary = {}
var _started: Array[StringName] = []
var _completed_steps: Array[int] = []


func before_each() -> void:
	RadioSystem.set_process(false)
	MissionManager.set_process(false)
	_saved_xp = RankSystem.xp
	_saved_station = EconomySystem.station_funds
	_saved_personal = EconomySystem.personal_funds
	_saved_trust = CrimeSystem.trust.duplicate()
	_saved_flags = GameState.flags.duplicate(true)
	_saved_states.clear()
	for system: Node in [RankSystem, EconomySystem, CrimeSystem]:
		if system.has_method("get_save_state"):
			_saved_states[system.name] = system.call("get_save_state")
	RadioSystem.reset()
	MissionManager.reset()
	_started.clear()
	_completed_steps.clear()


func after_each() -> void:
	MissionManager.reset()
	RadioSystem.reset()
	RankSystem.xp = _saved_xp
	EconomySystem.station_funds = _saved_station
	EconomySystem.personal_funds = _saved_personal
	for i: int in _saved_trust.size():
		CrimeSystem.trust[i] = _saved_trust[i]
	for system: Node in [RankSystem, EconomySystem, CrimeSystem]:
		if _saved_states.has(system.name):
			system.call("apply_save_state", _saved_states[system.name])
	GameState.flags = _saved_flags
	RadioSystem.set_process(true)
	MissionManager.set_process(true)


## Runs the radio queue to its end and lets the mission react.
func _settle() -> void:
	for i: int in 4:
		RadioSystem.skip_all()
		MissionManager.tick(MissionManager.settings.proximity_check_s + 0.01)


func _go(location_id: StringName) -> void:
	MissionManager.set_player_position(MissionManager.get_location_position(location_id))
	_settle()


func _register_m01_locations() -> void:
	var x: float = 0.0
	for location_id: StringName in [&"lobby", &"loc_station_staff_room", &"loc_station_cells", &"loc_station_garage", &"loc_grocery"]:
		MissionManager.register_location_position(location_id, Vector3(x, 0.0, 0.0))
		x += 50.0
	MissionManager.set_player_position(Vector3(0.0, 0.0, 500.0))


## Plays mission 0.1 from the briefing to the water choice.
func _play_m01(cross_street_5: bool, escape_first: bool) -> void:
	_register_m01_locations()
	assert_true(MissionManager.start_mission(M01), "0.1 starts")
	MissionManager.report_event(&"scene_done", &"opening")
	_settle()
	_go(&"lobby")
	MissionManager.report_event(&"interacted", &"meir")
	_settle()
	_go(&"loc_station_staff_room")
	_go(&"loc_station_cells")
	MissionManager.report_event(&"interacted", &"buddy")
	_settle()
	MissionManager.report_event(&"interacted", &"rafi")
	_settle()
	MissionManager.report_event(&"interacted", &"weapons_locker")
	_settle()
	_go(&"loc_grocery")
	if cross_street_5:
		MissionManager.report_event(&"crossed_street_5")
	if escape_first:
		MissionManager.report_event(&"escaped", &"other_suspect")
	MissionManager.report_event(&"tackled", &"thief")
	_settle()
	MissionManager.notify_arrest(&"thief")
	_settle()
	assert_eq(MissionManager.get_current_step().step_type, &"choice", "last step is the water choice")
	assert_true(RadioSystem.has_active_request(), "the choice waits for Y / N")
	RadioSystem.answer_request(true)
	_settle()


func test_every_mission_loads_and_is_valid() -> void:
	var ids: Array[StringName] = MissionManager.get_mission_ids()
	assert_eq(ids.slice(0, MISSION_IDS.size()), MISSION_IDS, "mission order")
	for mission_id: StringName in MISSION_IDS:
		var data: MissionData = MissionManager.load_mission(mission_id)
		if not assert_not_null(data, "load %s" % mission_id):
			continue
		assert_eq(data.id, mission_id, "id of %s" % mission_id)
		assert_true(data.steps.size() >= 4, "%s has steps" % mission_id)
		assert_true(data.xp_reward > 0 and data.station_reward > 0, "%s rewards" % mission_id)
		assert_true(data.get_mandatory_objectives().size() >= 1, "%s mandatory objectives" % mission_id)
		for step: MissionStep in data.steps:
			assert_true(MissionManager.STEP_SCRIPTS.has(step.step_type), "%s step type %s" % [mission_id, step.step_type])
			if step.objective_id != &"":
				assert_not_null(data.get_objective(step.objective_id), "%s objective %s" % [mission_id, step.objective_id])
			for dialogue_id: StringName in [step.dialogue_start, step.dialogue_end, step.dialogue_id, step.choice_yes_dialogue, step.choice_no_dialogue]:
				if dialogue_id != &"":
					assert_true(RadioSystem.dialogue_db.has_dialogue(dialogue_id), "%s dialogue %s" % [mission_id, dialogue_id])
		for unlocked: StringName in data.unlock_missions:
			assert_true(String(unlocked).begins_with("m_"), "%s unlocks %s" % [mission_id, unlocked])


func test_partc_rewards() -> void:
	var expected: Dictionary = {
		&"m_0_1": [300, 500], &"m_0_2": [400, 500], &"m_0_3": [400, 500], &"m_0_4": [500, 500],
		&"m_1_1": [800, 700], &"m_1_2": [850, 800], &"m_1_3": [850, 900],
	}
	for mission_id: StringName in MISSION_IDS:
		var data: MissionData = MissionManager.load_mission(mission_id)
		var pair: Array = expected[mission_id] as Array
		assert_eq(data.xp_reward, int(pair[0]), "%s XP" % mission_id)
		assert_eq(data.station_reward, int(pair[1]), "%s money" % mission_id)
	assert_eq(MissionManager.load_mission(&"m_1_2").trust_reward, 10, "1.2 trust +10")
	assert_eq(MissionManager.load_mission(&"m_0_3").time_window, &"night", "0.3 at night")


func test_every_text_key_has_a_hebrew_string() -> void:
	var keys: Dictionary = {}
	for part: String in DirAccess.get_files_at(PARTS_DIR):
		if part.get_extension() != "csv":
			continue
		var file: FileAccess = FileAccess.open(PARTS_DIR.path_join(part), FileAccess.READ)
		file.get_csv_line()
		while not file.eof_reached():
			var row: PackedStringArray = file.get_csv_line()
			if row.size() >= 2 and not row[0].is_empty():
				if part in ["missions.csv", "stage.csv"] and not row[0] in ["STAGE_METERS"]:
					assert_true(has_hebrew_letter(row[1]), "%s is Hebrew" % row[0])
				keys[row[0]] = true
	for mission_id: StringName in MISSION_IDS:
		var data: MissionData = MissionManager.load_mission(mission_id)
		for key: String in [data.title_key, data.place_key, data.time_key, data.weather_key, data.source_key,
				data.suspects_key, data.gear_key, data.team_key, data.dispatcher_note_key, data.unlock_text_key]:
			if not key.is_empty():
				assert_true(keys.has(key), "%s key %s" % [mission_id, key])
		for objective: MissionObjective in data.objectives:
			assert_true(keys.has(objective.text_key), "%s key %s" % [mission_id, objective.text_key])
		for step: MissionStep in data.steps:
			if not step.hint_key.is_empty():
				assert_true(keys.has(step.hint_key), "%s key %s" % [mission_id, step.hint_key])
			if not step.choice_text_key.is_empty():
				assert_true(keys.has(step.choice_text_key), "%s key %s" % [mission_id, step.choice_text_key])
	for rows: Variant in RadioSystem.dialogue_db.dialogues.values():
		for row: Variant in rows as Array:
			var key: String = str((row as Dictionary)["text_key"])
			assert_true(keys.has(key), "dialogue key %s" % key)


func test_m01_full_flow_with_rewards() -> void:
	MissionManager.mission_started.connect(_on_started)
	MissionManager.step_completed.connect(_on_step_completed)
	var xp_before: int = RankSystem.xp
	var money_before: int = EconomySystem.station_funds
	_play_m01(false, false)
	MissionManager.mission_started.disconnect(_on_started)
	MissionManager.step_completed.disconnect(_on_step_completed)
	assert_eq(_started, [M01] as Array[StringName], "started once")
	var data: MissionData = MissionManager.load_mission(M01)
	var expected_steps: Array[int] = []
	for i: int in data.steps.size():
		expected_steps.append(i)
	assert_eq(_completed_steps, expected_steps, "every step in order")
	assert_true(MissionManager.is_completed(M01), "0.1 completed")
	assert_false(MissionManager.has_active_mission(), "no mission running")
	var result: Dictionary = MissionManager.last_result
	assert_eq(int(result["score"]), 1100, "base 1000 + 100 for not crossing street 5")
	assert_eq(result["grade"], &"good", "1100 is good")
	assert_eq(int(result["money"]), 1000, "$500 × 1.0 × 2 for the clean arrest")
	assert_eq(RankSystem.xp, xp_before + 300, "300 XP")
	assert_eq(EconomySystem.station_funds, money_before + 1000, "money to the station fund")
	assert_true(MissionManager.is_available(&"m_0_2"), "0.2 unlocked")
	assert_true(bool(GameState.get_flag(&"m01_water_given", false)), "water choice kept")


func _on_started(mission_id: StringName) -> void:
	_started.append(mission_id)


func _on_step_completed(_mission_id: StringName, index: int) -> void:
	_completed_steps.append(index)


func test_optional_failed_and_escape_lower_the_grade() -> void:
	_play_m01(true, true)
	var result: Dictionary = MissionManager.last_result
	assert_eq(int(result["score"]), 900, "1000 - 100 escape, optional failed")
	assert_eq(result["grade"], &"good", "900 is still good")
	assert_false(bool(result["clean"]), "an escape is not clean")
	assert_eq(int(result["money"]), 500, "no clean bonus")
	assert_eq(int(result["optional_done"]), 0, "optional failed")


func test_grades_and_money() -> void:
	assert_eq(MissionManager.get_grade_index(1400), 0, "1400 excellent")
	assert_eq(MissionManager.get_grade_index(1399), 1, "1399 very good")
	assert_eq(MissionManager.get_grade_index(1150), 1, "1150 very good")
	assert_eq(MissionManager.get_grade_index(1149), 2, "1149 good")
	assert_eq(MissionManager.get_grade_index(900), 2, "900 good")
	assert_eq(MissionManager.get_grade_index(899), 3, "899 pass")
	assert_eq(MissionManager.calculate_money(500, 0, false, true, 2.0), 625, "excellent ×1.25")
	assert_eq(MissionManager.calculate_money(500, 1, true, true, 2.0), 1100, "very good ×1.1 ×2 clean")
	assert_eq(MissionManager.calculate_money(500, 3, false, true, 2.0), 450, "pass ×0.9")
	assert_eq(MissionManager.calculate_money(500, 2, true, false, 2.0), 500, "no arrest, no clean bonus")


func test_replay_gives_no_rewards() -> void:
	_play_m01(false, false)
	var xp_after_first: int = RankSystem.xp
	var money_after_first: int = EconomySystem.station_funds
	_play_m01(false, false)
	assert_true(bool(MissionManager.last_result["replay"]), "second run is a replay")
	assert_eq(RankSystem.xp, xp_after_first, "no XP on replay")
	assert_eq(EconomySystem.station_funds, money_after_first, "no money on replay")


func test_locked_and_night_missions_are_blocked() -> void:
	var reasons: Array[String] = []
	var on_blocked: Callable = func(_id: StringName, reason: String) -> void: reasons.append(reason)
	MissionManager.mission_blocked.connect(on_blocked)
	assert_false(MissionManager.start_mission(&"m_0_2"), "0.2 locked at the start")
	assert_false(MissionManager.start_mission(&"m_9_9"), "missing mission")
	MissionManager.mission_blocked.disconnect(on_blocked)
	assert_eq(reasons, ["MISSION_BLOCKED_LOCKED", "MISSION_BLOCKED_MISSING"] as Array[String], "reasons")
	assert_true(MissionManager.is_available(M01), "0.1 open at the start")


func test_failure_and_checkpoint_retry() -> void:
	MissionManager.register_location_position(&"loc_grocery", Vector3.ZERO)
	MissionManager.start_mission(&"m_1_1", true)
	_settle()
	var reasons: Array[String] = []
	var on_failed: Callable = func(_id: StringName, reason: String) -> void: reasons.append(reason)
	MissionManager.mission_failed.connect(on_failed)
	var data: MissionData = MissionManager.active_data
	var chase_index: int = -1
	for i: int in data.steps.size():
		if data.steps[i].step_type == &"chase_vehicle":
			chase_index = i
	assert_true(chase_index > 0, "1.1 has a car chase")
	while MissionManager.step_index < chase_index and MissionManager.has_active_mission():
		MissionManager.complete_current_step()
		_settle()
	assert_eq(MissionManager.step_index, chase_index, "at the chase")
	MissionManager.report_event(&"escaped", data.steps[chase_index].target_id)
	assert_eq(reasons, ["MISSION_FAIL_SUSPECT_ESCAPED"] as Array[String], "failed: suspect escaped")
	assert_eq(MissionManager.state, MissionManager.STATE_FAILED, "failed state")
	assert_true(MissionManager.retry_from_checkpoint(), "retry")
	assert_eq(MissionManager.step_index, chase_index, "back at the chase checkpoint")
	MissionManager.report_event(&"arrested", data.steps[chase_index].target_id)
	_settle()
	assert_true(MissionManager.step_index > chase_index, "chase done after the arrest")
	MissionManager.mission_failed.disconnect(on_failed)
	MissionManager.abandon_mission()
	assert_false(MissionManager.has_active_mission(), "abandoned")
	assert_eq(RadioSystem.context, &"normal", "radio context back to normal")


func test_arrestable_component_hook() -> void:
	var component: Node = Node.new()
	component.add_user_signal(&"arrested")
	assert_true(MissionManager.connect_arrestable(component, &"thief"), "connected")
	_register_m01_locations()
	MissionManager.start_mission(M01)
	component.emit_signal(&"arrested")
	assert_true(MissionManager.was_event_seen(&"arrested", &"thief"), "arrest reported")
	component.free()


func test_locations_and_player() -> void:
	var marker: Node3D = Node3D.new()
	add_child(marker)
	marker.position = Vector3(10.0, 0.0, 5.0)
	MissionManager.register_location(&"loc_test", marker)
	assert_true(MissionManager.has_location(&"loc_test"), "registered")
	assert_eq(MissionManager.get_location_position(&"loc_test"), Vector3(10.0, 0.0, 5.0), "position")
	MissionManager.set_player_position(Vector3(12.0, 3.0, 5.0))
	assert_true(MissionManager.is_player_near(&"loc_test", 4.0), "near on the ground plane")
	assert_false(MissionManager.is_player_near(&"loc_test", 1.0), "not that near")
	MissionManager.unregister_location(&"loc_test")
	assert_false(MissionManager.has_location(&"loc_test"), "unregistered")
	marker.queue_free()


func test_save_contract_is_json_safe() -> void:
	_play_m01(false, false)
	var saved: Dictionary = MissionManager.get_save_state()
	var parsed: Variant = JSON.parse_string(JSON.stringify(saved))
	assert_true(parsed is Dictionary, "save section survives JSON")
	MissionManager.reset()
	MissionManager.apply_save_state(parsed as Dictionary)
	assert_true(MissionManager.is_completed(M01), "completed after load")
	assert_true(MissionManager.is_available(&"m_0_2"), "0.2 open after load")
	assert_eq(int(MissionManager.best_scores.get(M01, 0)), 1100, "best score after load")


func test_state_round_trip() -> void:
	_play_m01(false, false)
	var saved: Dictionary = MissionManager.get_state()
	MissionManager.reset()
	assert_false(MissionManager.is_completed(M01), "reset clears progress")
	MissionManager.apply_state(saved)
	assert_true(MissionManager.is_completed(M01), "progress restored")
	assert_true(MissionManager.is_available(&"m_0_2"), "unlock restored")

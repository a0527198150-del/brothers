extends SceneTree
## One-time builder of the mission files res://data/missions/m_*.tres (partC chapter 0 and 1.1–1.3).
## Run: godot --headless --path . -s res://missions/tools/build_mission_data.gd
## After the first run the .tres files are the truth (edit them in the inspector); running this again
## overwrites them.

const OUT_DIR: String = "res://data/missions/"
const SOUTH: int = 0


func _initialize() -> void:
	var missions: Array[MissionData] = [_m_0_1(), _m_0_2(), _m_0_3(), _m_0_4(), _m_1_1(), _m_1_2(), _m_1_3()]
	var failed: int = 0
	for data: MissionData in missions:
		var path: String = OUT_DIR + String(data.id) + ".tres"
		var error: Error = ResourceSaver.save(data, path)
		if error != OK:
			push_error("cannot save %s (%d)" % [path, error])
			failed += 1
		else:
			print("saved ", path, " steps=", data.steps.size(), " objectives=", data.objectives.size())
	quit(1 if failed > 0 else 0)


func _obj(id: StringName, key: String, mandatory: bool = true, complete_event: StringName = &"", fail_event: StringName = &"", count: int = 1, prefix: String = "", hidden: bool = false) -> MissionObjective:
	var objective: MissionObjective = MissionObjective.new()
	objective.id = id
	objective.text_key = key
	objective.mandatory = mandatory
	objective.complete_event = complete_event
	objective.fail_event = fail_event
	objective.count = count
	objective.subject_prefix = prefix
	objective.hidden = hidden
	return objective


func _step(step_type: StringName, objective_id: StringName, hint_key: String, values: Dictionary = {}) -> MissionStep:
	var step: MissionStep = MissionStep.new()
	step.step_type = step_type
	step.objective_id = objective_id
	step.hint_key = hint_key
	for key: Variant in values.keys():
		step.set(StringName(str(key)), values[key])
	return step


func _base(id: StringName, number: String, chapter: int, order: int, key: String) -> MissionData:
	var data: MissionData = MissionData.new()
	data.id = id
	data.number_text = number
	data.chapter = chapter
	data.order_in_chapter = order
	data.district = SOUTH
	data.district_key = "MISSION_DISTRICT_SOUTH"
	data.title_key = key + "_TITLE"
	data.place_key = key + "_PLACE"
	data.time_key = key + "_TIME"
	data.weather_key = key + "_WEATHER"
	data.source_key = key + "_SOURCE"
	data.suspects_key = key + "_SUSPECTS"
	data.gear_key = key + "_GEAR"
	data.team_key = key + "_TEAM"
	data.dispatcher_note_key = key + "_NOTE"
	data.unlock_text_key = key + "_UNLOCK"
	return data


func _m_0_1() -> MissionData:
	var k: String = "MISSION_0_1"
	var data: MissionData = _base(&"m_0_1", "0.1", 0, 1, k)
	data.objectives = [
		_obj(&"obj_tour", k + "_OBJ_TOUR"),
		_obj(&"obj_team", k + "_OBJ_TEAM"),
		_obj(&"obj_locker", k + "_OBJ_LOCKER"),
		_obj(&"obj_catch", k + "_OBJ_CATCH"),
		_obj(&"obj_cuff", k + "_OBJ_CUFF"),
		_obj(&"opt_street5", k + "_OPT_STREET5", false, &"", &"crossed_street_5"),
	]
	data.steps = [
		_step(&"go_to", &"obj_tour", k + "_HINT_STAFF", {"location_id": &"loc_station_staff_room", "radius_m": 3.0, "dialogue_end": &"m01_staff_room"}),
		_step(&"go_to", &"obj_tour", k + "_HINT_CELLS", {"location_id": &"loc_station_cells", "radius_m": 3.0, "dialogue_end": &"m01_cells"}),
		_step(&"go_to", &"obj_tour", k + "_HINT_GARAGE", {"location_id": &"loc_station_garage", "radius_m": 4.0, "dialogue_end": &"m01_buddy"}),
		_step(&"talk", &"obj_team", k + "_HINT_RAFI", {"target_id": &"rafi", "dialogue_id": &"m01_rafi"}),
		_step(&"talk", &"obj_team", k + "_HINT_MEIR", {"target_id": &"meir", "dialogue_id": &"m01_meir"}),
		_step(&"interact", &"obj_locker", k + "_HINT_LOCKER", {"target_id": &"weapons_locker", "dialogue_end": &"m01_locker"}),
		_step(&"talk", &"obj_catch", k + "_HINT_RADIO", {"dialogue_id": &"m01_call", "dialogue_channel": &"radio", "checkpoint": false}),
		_step(&"go_to", &"obj_catch", k + "_HINT_GROCERY", {"location_id": &"loc_grocery", "radius_m": 8.0, "dialogue_end": &"m01_chase", "dialogue_channel": &"radio"}),
		_step(&"chase_foot", &"obj_catch", k + "_HINT_CHASE", {"target_id": &"thief", "event_id": &"tackled", "fail_reason_key": "MISSION_FAIL_SUSPECT_ESCAPED"}),
		_step(&"talk", &"obj_cuff", k + "_HINT_MEIR_CUFFS", {"dialogue_id": &"m01_cuffs", "checkpoint": false}),
		_step(&"arrest", &"obj_cuff", k + "_HINT_CUFF", {"target_id": &"thief"}),
		_step(&"choice", &"", "", {"target_id": &"thief", "choice_text_key": k + "_CHOICE_WATER", "choice_yes_dialogue": &"m01_water_yes", "choice_no_dialogue": &"m01_water_no", "choice_flag": &"m01_water_given"}),
	]
	data.xp_reward = 300
	data.station_reward = 500
	data.has_arrest = true
	data.unlock_missions = [&"m_0_2"]
	data.outro_dialogue = &"m01_outro"
	return data


func _m_0_2() -> MissionData:
	var k: String = "MISSION_0_2"
	var data: MissionData = _base(&"m_0_2", "0.2", 0, 2, k)
	data.requires = [&"m_0_1"]
	data.objectives = [
		_obj(&"obj_roof", k + "_OBJ_ROOF"),
		_obj(&"obj_guards", k + "_OBJ_GUARDS"),
		_obj(&"obj_door", k + "_OBJ_DOOR"),
		_obj(&"obj_report", k + "_OBJ_REPORT"),
		_obj(&"opt_all7", k + "_OPT_ALL7", false, &"marked", &"", 7, "guard_"),
		_obj(&"opt_shift", k + "_OPT_SHIFT", false, &"guard_shift_seen", &"", 1, "", true),
	]
	data.steps = [
		_step(&"go_to", &"obj_roof", k + "_HINT_STAIRS", {"location_id": &"loc_fire_escape_st9", "radius_m": 4.0}),
		_step(&"go_to", &"obj_roof", k + "_HINT_ROOF", {"location_id": &"loc_roof_st9", "radius_m": 6.0}),
		_step(&"talk", &"", k + "_HINT_BINOCULARS", {"target_id": &"rafi", "dialogue_id": &"m02_binoculars"}),
		_step(&"observe", &"obj_guards", k + "_HINT_GUARDS", {"target_id": &"guard_", "count": 6}),
		_step(&"observe", &"obj_door", k + "_HINT_DOOR", {"target_id": &"back_door", "event_id": &"spotted", "dialogue_end": &"m02_back_door"}),
		_step(&"wait", &"obj_report", k + "_HINT_REPORT", {"target_id": &"rafi:", "event_id": &"radio_command", "dialogue_end": &"m02_report", "dialogue_channel": &"radio"}),
	]
	data.xp_reward = 400
	data.station_reward = 500
	data.unlock_missions = [&"m_0_3"]
	data.intro_dialogue = &"m02_intro"
	data.outro_dialogue = &"m02_outro"
	return data


func _m_0_3() -> MissionData:
	var k: String = "MISSION_0_3"
	var data: MissionData = _base(&"m_0_3", "0.3", 0, 3, k)
	data.requires = [&"m_0_2"]
	data.time_window = &"night"
	data.objectives = [
		_obj(&"obj_arrive", k + "_OBJ_ARRIVE"),
		_obj(&"obj_orders", k + "_OBJ_ORDERS"),
		_obj(&"obj_enter", k + "_OBJ_ENTER"),
		_obj(&"obj_guards", k + "_OBJ_GUARDS"),
		_obj(&"obj_gear", k + "_OBJ_GEAR"),
		_obj(&"obj_load", k + "_OBJ_LOAD"),
		_obj(&"opt_unseen", k + "_OPT_UNSEEN", false, &"", &"detected"),
		_obj(&"opt_list", k + "_OPT_LIST", false, &"collected", &"", 1, "shipping_list"),
	]
	var stealth: Dictionary = {"radio_context": "stealth"}
	data.steps = [
		_step(&"stealth", &"obj_arrive", k + "_HINT_ARRIVE", {"location_id": &"loc_warehouse_st9_back", "radius_m": 4.0, "params": stealth}),
		_step(&"wait", &"obj_orders", k + "_HINT_ORDER_MEIR", {"target_id": &"meir:wait_signal", "event_id": &"radio_command", "params": stealth}),
		_step(&"wait", &"obj_orders", k + "_HINT_ORDER_RAFI", {"target_id": &"rafi:pick_lock", "event_id": &"radio_command", "params": stealth}),
		_step(&"wait", &"obj_enter", k + "_HINT_LOCK", {"event_id": &"lock_opened", "dialogue_end": &"m03_lock"}),
		_step(&"stealth", &"obj_guards", k + "_HINT_GUARDS", {"target_id": &"guard_", "event_id": &"neutralized", "count": 3, "dialogue_end": &"m03_raam"}),
		_step(&"stealth", &"obj_guards", k + "_HINT_HIDDEN", {"target_id": &"guard_hidden", "event_id": &"neutralized"}),
		_step(&"collect", &"obj_gear", k + "_HINT_GEAR", {"target_id": &"gear_", "count": 5, "dialogue_end": &"m03_gear"}),
		_step(&"wait", &"obj_load", k + "_HINT_LOAD", {"event_id": &"loaded", "dialogue_start": &"m03_load", "dialogue_end": &"m03_eddie"}),
	]
	data.xp_reward = 400
	data.station_reward = 500
	data.has_arrest = true
	data.unlock_missions = [&"m_0_4"]
	data.unlock_flags = [&"unlock_station_gear"]
	data.intro_dialogue = &"m03_intro"
	data.outro_dialogue = &"m03_outro"
	return data


func _m_0_4() -> MissionData:
	var k: String = "MISSION_0_4"
	var data: MissionData = _base(&"m_0_4", "0.4", 0, 4, k)
	data.requires = [&"m_0_3"]
	data.objectives = [
		_obj(&"obj_power", k + "_OBJ_POWER"),
		_obj(&"obj_armory", k + "_OBJ_ARMORY"),
		_obj(&"obj_dispatch", k + "_OBJ_DISPATCH"),
		_obj(&"obj_locker", k + "_OBJ_LOCKER"),
		_obj(&"obj_monitors", k + "_OBJ_MONITORS"),
		_obj(&"obj_cruiser", k + "_OBJ_CRUISER"),
		_obj(&"opt_fast", k + "_OPT_FAST", false),
	]
	data.steps = [
		_step(&"go_to", &"obj_power", k + "_HINT_BASEMENT", {"location_id": &"loc_station_basement", "radius_m": 3.0, "dialogue_start": &"m04_intro"}),
		_step(&"interact", &"obj_power", k + "_HINT_PANEL", {"target_id": &"power_panel", "dialogue_end": &"m04_lights"}),
		_step(&"wait", &"obj_armory", k + "_HINT_ARMORY", {"target_id": &"armory", "event_id": &"purchased"}),
		_step(&"talk", &"obj_dispatch", k + "_HINT_DISPATCH", {"dialogue_id": &"m04_dispatch", "dialogue_channel": &"radio"}),
		_step(&"interact", &"obj_locker", k + "_HINT_LOCKER", {"target_id": &"gear_locker", "dialogue_end": &"m04_locker"}),
		_step(&"interact", &"obj_monitors", k + "_HINT_MONITORS", {"target_id": &"monitor_chair", "dialogue_end": &"m04_monitors", "dialogue_channel": &"radio"}),
		_step(&"interact", &"obj_cruiser", k + "_HINT_CRUISER", {"target_id": &"old_cruiser", "event_id": &"vehicle_entered", "dialogue_end": &"m04_cruiser"}),
		_step(&"wait", &"obj_cruiser", k + "_HINT_CALL", {"event_id": &"call_accepted", "dialogue_start": &"m04_first_call", "dialogue_channel": &"radio", "fast_bonus_s": 60.0, "fast_objective_id": &"opt_fast"}),
	]
	data.xp_reward = 500
	data.station_reward = 500
	data.unlock_missions = [&"m_1_1"]
	data.unlock_flags = [&"unlock_chapter_1", &"unlock_open_world", &"unlock_dispatch_calls", &"unlock_monitor_corner"]
	data.cameras_granted = [&"south_station_entrance", &"south_grocery_corner", &"south_basketball_court", &"south_street_9"]
	data.outro_dialogue = &"m04_outro"
	return data


func _m_1_1() -> MissionData:
	var k: String = "MISSION_1_1"
	var data: MissionData = _base(&"m_1_1", "1.1", 1, 1, k)
	data.requires = [&"m_0_4"]
	data.objectives = [
		_obj(&"obj_arrive", k + "_OBJ_ARRIVE"),
		_obj(&"obj_scene", k + "_OBJ_SCENE"),
		_obj(&"obj_arrest", k + "_OBJ_ARREST"),
		_obj(&"obj_chase", k + "_OBJ_CHASE"),
		_obj(&"obj_notebook", k + "_OBJ_NOTEBOOK"),
		_obj(&"opt_chassis", k + "_OPT_CHASSIS", false, &"photographed", &"chassis_scratched", 1, "chassis"),
	]
	data.steps = [
		_step(&"go_to", &"obj_arrive", k + "_HINT_ARRIVE", {"location_id": &"loc_garage_st11", "radius_m": 12.0, "dialogue_end": &"m11_kids"}),
		_step(&"go_to", &"obj_scene", k + "_HINT_INSIDE", {"location_id": &"loc_garage_st11_inside", "radius_m": 4.0, "dialogue_end": &"m11_inside"}),
		_step(&"arrest", &"obj_arrest", k + "_HINT_ARREST", {"target_id": &"garage_suspect_", "count": 2, "fail_on_escape": false}),
		_step(&"chase_vehicle", &"obj_chase", k + "_HINT_CHASE", {"target_id": &"garage_driver", "dialogue_start": &"m11_chase", "dialogue_channel": &"radio"}),
		_step(&"collect", &"obj_notebook", k + "_HINT_NOTEBOOK", {"target_id": &"black_notebook", "dialogue_end": &"m11_notebook"}),
	]
	data.xp_reward = 800
	data.station_reward = 700
	data.has_arrest = true
	data.unlock_missions = [&"m_1_2"]
	data.unlock_flags = [&"evidence_black_notebook"]
	data.intro_dialogue = &"m11_intro"
	data.outro_dialogue = &"m11_outro"
	return data


func _m_1_2() -> MissionData:
	var k: String = "MISSION_1_2"
	var data: MissionData = _base(&"m_1_2", "1.2", 1, 2, k)
	data.requires = [&"m_1_1"]
	data.time_window = &"day"
	data.objectives = [
		_obj(&"obj_enter", k + "_OBJ_ENTER"),
		_obj(&"obj_wait", k + "_OBJ_WAIT"),
		_obj(&"obj_arrest", k + "_OBJ_ARREST"),
		_obj(&"obj_money", k + "_OBJ_MONEY"),
		_obj(&"opt_photo", k + "_OPT_PHOTO", false, &"photographed", &"", 1, "money_handover"),
	]
	data.steps = [
		_step(&"go_to", &"", k + "_HINT_MONITORS", {"location_id": &"loc_monitor_corner", "radius_m": 3.0}),
		_step(&"interact", &"", k + "_HINT_CHAIR", {"target_id": &"monitor_chair", "dialogue_end": &"m12_monitor", "dialogue_channel": &"radio"}),
		_step(&"go_to", &"", k + "_HINT_GROCERY", {"location_id": &"loc_grocery", "radius_m": 8.0}),
		_step(&"talk", &"", k + "_HINT_SHAUL", {"target_id": &"shaul", "dialogue_id": &"m12_shaul"}),
		_step(&"talk", &"", k + "_HINT_PLAN", {"dialogue_id": &"m12_plan"}),
		_step(&"go_to", &"obj_enter", k + "_HINT_INSIDE", {"location_id": &"loc_grocery_inside", "radius_m": 3.0}),
		_step(&"wait", &"obj_wait", k + "_HINT_WAIT", {"event_id": &"collectors_arrived", "dialogue_end": &"m12_coming", "dialogue_channel": &"radio"}),
		_step(&"wait", &"obj_wait", k + "_HINT_MONEY", {"event_id": &"money_handed_over", "checkpoint": false}),
		_step(&"arrest", &"obj_arrest", k + "_HINT_ARREST", {"target_id": &"eddie_walsh", "dialogue_end": &"m12_alley", "dialogue_channel": &"radio"}),
		_step(&"interact", &"obj_money", k + "_HINT_RAFI", {"target_id": &"rafi", "dialogue_end": &"m12_money"}),
	]
	data.xp_reward = 850
	data.station_reward = 800
	data.has_arrest = true
	data.trust_reward = 10
	data.unlock_missions = [&"m_1_3"]
	data.unlock_flags = [&"shaul_tip_source", &"unlock_partner_rafi_1"]
	data.intro_dialogue = &"m12_intro"
	data.outro_dialogue = &"m12_outro"
	return data


func _m_1_3() -> MissionData:
	var k: String = "MISSION_1_3"
	var data: MissionData = _base(&"m_1_3", "1.3", 1, 3, k)
	data.requires = [&"m_1_2"]
	data.time_window = &"day"
	data.objectives = [
		_obj(&"obj_meet", k + "_OBJ_MEET"),
		_obj(&"obj_escort", k + "_OBJ_ESCORT"),
		_obj(&"obj_father", k + "_OBJ_FATHER"),
		_obj(&"opt_unseen", k + "_OPT_UNSEEN", false, &"", &"seen_together"),
	]
	data.steps = [
		_step(&"go_to", &"obj_meet", k + "_HINT_DOOR", {"location_id": &"loc_station_door", "radius_m": 4.0}),
		_step(&"talk", &"obj_meet", k + "_HINT_NOAM", {"target_id": &"noam", "dialogue_id": &"m13_noam"}),
		_step(&"talk", &"obj_meet", k + "_HINT_GAVRIEL", {"dialogue_id": &"m13_gavriel"}),
		_step(&"escort", &"obj_escort", k + "_HINT_ESCORT", {"location_id": &"loc_noam_home", "radius_m": 4.0, "target_id": &"noam", "dialogue_start": &"m13_route"}),
		_step(&"talk", &"obj_father", k + "_HINT_FATHER", {"target_id": &"noam_father", "dialogue_id": &"m13_father"}),
	]
	data.xp_reward = 850
	data.station_reward = 900
	data.unlock_missions = [&"m_1_4"]
	data.unlock_flags = [&"unlock_spy_reports", &"unlock_noam_alley_map", &"unlock_spy_missions"]
	data.intro_dialogue = &"m13_intro"
	data.outro_dialogue = &"m13_outro"
	return data

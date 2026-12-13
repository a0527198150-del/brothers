extends Node
## MissionManager (autoload): runs data-driven missions (res://data/missions/<id>.tres, partG data-driven missions,
## partC): ordered steps with runner scripts in res://missions/steps/,
## mandatory / optional objectives, checkpoints, score and grade, rewards (fixed XP, money × grade × clean
## arrest), unlock chain. Holds ids, data resources and positions; world locations are kept as weak
## references only (never owned), so freed nodes are simply forgotten.
##
## The world talks to it with: register_location(), register_player() / set_player_position(),
## report_event(), notify_arrest(), notify_escape(), connect_arrestable(), add_score(), mark_not_clean().

@warning_ignore_start("unused_signal")
signal mission_started(mission_id: StringName)
signal step_completed(mission_id: StringName, step_index: int)
signal mission_completed(mission_id: StringName)
signal mission_failed(mission_id: StringName, reason_key: String)
@warning_ignore_restore("unused_signal")

## A step began; hint_text is the translated HUD objective line.
signal step_started(mission_id: StringName, step_index: int, hint_text: String)
## The HUD objective line changed (progress like 3 / 6).
signal hint_changed(hint_text: String)
signal objective_completed(mission_id: StringName, objective_id: StringName)
signal objective_failed(mission_id: StringName, objective_id: StringName)
signal objective_revealed(mission_id: StringName, objective_id: StringName)
signal objective_progress(mission_id: StringName, objective_id: StringName, done: int, total: int)
signal checkpoint_saved(mission_id: StringName, step_index: int)
## The action report: see build_result().
signal mission_result_ready(result: Dictionary)
## A mission became available (unlock chain).
signal mission_unlocked(mission_id: StringName)
## Someone asked to show the briefing card of a mission (the UI listens).
signal briefing_requested(mission_id: StringName)
## start_mission() refused (for example a night-only mission in daytime). reason_key in strings.csv.
signal mission_blocked(mission_id: StringName, reason_key: String)
signal score_changed(score: int)

const SETTINGS_PATH: String = "res://data/missions/mission_settings.tres"
const MISSION_DIR: String = "res://data/missions/"
const MISSION_EXT: String = ".tres"

const STATE_IDLE: StringName = &"idle"
const STATE_RUNNING: StringName = &"running"
const STATE_FAILED: StringName = &"failed"
const SAVE_STATE_VERSION: int = 1

const STEP_SCRIPTS: Dictionary = {
	&"go_to": preload("res://missions/steps/go_to_step.gd"),
	&"talk": preload("res://missions/steps/talk_step.gd"),
	&"choice": preload("res://missions/steps/choice_step.gd"),
	&"chase_foot": preload("res://missions/steps/chase_step.gd"),
	&"chase_vehicle": preload("res://missions/steps/chase_step.gd"),
	&"arrest": preload("res://missions/steps/chase_step.gd"),
	&"observe": preload("res://missions/steps/observe_step.gd"),
	&"stealth": preload("res://missions/steps/stealth_step.gd"),
	&"collect": preload("res://missions/steps/collect_step.gd"),
	&"escort": preload("res://missions/steps/escort_step.gd"),
	&"wait": preload("res://missions/steps/wait_step.gd"),
	&"interact": preload("res://missions/steps/interact_step.gd"),
	&"custom": preload("res://missions/steps/custom_step.gd"),
}

## Id of the running mission, or &"" when none is running.
var active_mission_id: StringName = &""
## Index of the current step inside the running mission.
var step_index: int = 0
## Ids of the missions the player has finished.
var completed_missions: Array[StringName] = []

## Missions that can be started (open on the map / mission board).
var available_missions: Array[StringName] = []
## Best score per mission id (replays only improve this).
var best_scores: Dictionary = {}
## Best grade id per mission id.
var best_grades: Dictionary = {}
## &"idle", &"running" or &"failed" (failed keeps the checkpoint for a retry).
var state: StringName = STATE_IDLE
## Data of the running (or failed) mission.
var active_data: MissionData = null
## objective id -> { done: bool, failed: bool, revealed: bool, subjects: Dictionary }.
var objective_state: Dictionary = {}
## Points added or removed during the mission (on top of base + optional objectives).
var score_adjust: int = 0
## Clean arrest still possible (partE 8.1).
var clean_arrest: bool = true
## Last checkpoint: { step_index, objective_state, score_adjust, clean_arrest }.
var checkpoint: Dictionary = {}
## True while a finished mission is replayed (no XP / money again).
var is_replay: bool = false
## Settings resource.
var settings: MissionSettings = null
## Last action report (build_result()).
var last_result: Dictionary = {}

var _runner: MissionStepRunner = null
var _mission_cache: Dictionary = {}
var _locations: Dictionary = {}
var _player_ref: WeakRef = null
var _player_position: Vector3 = Vector3.ZERO
var _has_player_position: bool = false
var _proximity_left_s: float = 0.0
var _last_fail_reason: String = ""
var _events_seen: Dictionary = {}


func _ready() -> void:
	_load_settings()
	if available_missions.is_empty() and completed_missions.is_empty():
		for mission_id: StringName in settings.start_missions:
			available_missions.append(mission_id)
	if is_instance_valid(RadioSystem) and RadioSystem.has_signal("target_marked"):
		RadioSystem.target_marked.connect(_on_target_marked)
	if is_instance_valid(EconomySystem) and EconomySystem.has_signal("purchase_made"):
		EconomySystem.purchase_made.connect(_on_purchase_made)
	if is_instance_valid(RadioSystem) and RadioSystem.has_signal("command_issued"):
		RadioSystem.command_issued.connect(_on_radio_command)


func _load_settings() -> void:
	settings = load(SETTINGS_PATH) as MissionSettings
	if settings == null:
		settings = MissionSettings.new()


## Back to a new game: no progress, start missions open, no locations kept.
func reset() -> void:
	if settings == null:
		_load_settings()
	_stop_runner()
	active_mission_id = &""
	step_index = 0
	completed_missions.clear()
	available_missions.clear()
	for mission_id: StringName in settings.start_missions:
		available_missions.append(mission_id)
	best_scores.clear()
	best_grades.clear()
	state = STATE_IDLE
	active_data = null
	objective_state.clear()
	score_adjust = 0
	clean_arrest = true
	checkpoint = {}
	is_replay = false
	last_result = {}
	_locations.clear()
	_player_ref = null
	_has_player_position = false


## True while a mission is running.
func has_active_mission() -> bool:
	return active_mission_id != &""


func _process(delta: float) -> void:
	tick(delta)


## Advances the running step by delta seconds and runs the staggered proximity check.
func tick(delta: float) -> void:
	if state != STATE_RUNNING or _runner == null:
		return
	_runner.tick(delta)
	if _runner == null:
		return
	_proximity_left_s -= delta
	if _proximity_left_s <= 0.0:
		_proximity_left_s = settings.proximity_check_s
		_runner.check_proximity()


# --- Mission data ----------------------------------------------------------------------------------------

## Loads (and caches) a mission resource, null if it does not exist.
func load_mission(mission_id: StringName) -> MissionData:
	if _mission_cache.has(mission_id):
		return _mission_cache[mission_id] as MissionData
	var path: String = MISSION_DIR + String(mission_id) + MISSION_EXT
	if not ResourceLoader.exists(path):
		push_warning("MissionManager: no mission file %s" % path)
		return null
	var data: MissionData = load(path) as MissionData
	if data != null:
		_mission_cache[mission_id] = data
	return data


## Story missions in order.
func get_mission_ids() -> Array[StringName]:
	return settings.mission_order.duplicate()


## True if the mission can be started now (open and its requirements finished).
func is_available(mission_id: StringName) -> bool:
	if not available_missions.has(mission_id):
		return false
	var data: MissionData = load_mission(mission_id)
	if data == null:
		return false
	for required: StringName in data.requires:
		if not completed_missions.has(required):
			return false
	return true


## True if the mission was finished at least once.
func is_completed(mission_id: StringName) -> bool:
	return completed_missions.has(mission_id)


## True if the clock fits the mission time window (partC: night 20:00–05:00).
func is_time_window_open(data: MissionData) -> bool:
	if data == null or data.time_window == &"any":
		return true
	var hour: float = float(TimeWeather.get("hour")) if is_instance_valid(TimeWeather) else 12.0
	var is_night: bool = hour >= 20.0 or hour < 5.0
	return is_night if data.time_window == &"night" else not is_night


## Asks the UI to show the briefing card. Returns false if the mission is not open.
func request_briefing(mission_id: StringName) -> bool:
	if not is_available(mission_id) and not is_completed(mission_id):
		return false
	briefing_requested.emit(mission_id)
	return true


# --- Start, steps, end ------------------------------------------------------------------------------------

## Starts a mission (after the briefing card). force skips the availability and time-window checks
## (replays from the archive, tests). Returns false when refused (mission_blocked tells why).
func start_mission(mission_id: StringName, force: bool = false) -> bool:
	var data: MissionData = load_mission(mission_id)
	if data == null:
		mission_blocked.emit(mission_id, "MISSION_BLOCKED_MISSING")
		return false
	if state == STATE_RUNNING:
		mission_blocked.emit(mission_id, "MISSION_BLOCKED_BUSY")
		return false
	if not force:
		if not is_available(mission_id) and not is_completed(mission_id):
			mission_blocked.emit(mission_id, "MISSION_BLOCKED_LOCKED")
			return false
		if not is_time_window_open(data):
			mission_blocked.emit(mission_id, "MISSION_BLOCKED_NIGHT_ONLY" if data.time_window == &"night" else "MISSION_BLOCKED_DAY_ONLY")
			return false
	_stop_runner()
	active_data = data
	active_mission_id = mission_id
	is_replay = completed_missions.has(mission_id)
	state = STATE_RUNNING
	_init_objectives()
	_events_seen.clear()
	score_adjust = 0
	clean_arrest = true
	last_result = {}
	checkpoint = {}
	step_index = 0
	_save_checkpoint(0)
	mission_started.emit(mission_id)
	if data.intro_dialogue != &"":
		RadioSystem.play_dialogue(data.intro_dialogue, RadioSystem.CHANNEL_RADIO)
	_start_step(0)
	return true


## Starts the running mission again from its last checkpoint (after a failure).
func retry_from_checkpoint() -> bool:
	if active_data == null or checkpoint.is_empty():
		return false
	_stop_runner()
	objective_state = (checkpoint["objective_state"] as Dictionary).duplicate(true)
	score_adjust = int(checkpoint["score_adjust"])
	clean_arrest = bool(checkpoint["clean_arrest"])
	state = STATE_RUNNING
	active_mission_id = active_data.id
	_start_step(int(checkpoint["step_index"]))
	return true


## Starts the running (or failed) mission from the beginning.
func restart_mission() -> bool:
	if active_data == null:
		return false
	var mission_id: StringName = active_data.id
	_stop_runner()
	state = STATE_IDLE
	return start_mission(mission_id, true)


## Leaves the mission; it stays available (partC).
func abandon_mission() -> void:
	_stop_runner()
	state = STATE_IDLE
	active_mission_id = &""
	active_data = null
	objective_state.clear()
	checkpoint = {}
	step_index = 0
	if is_instance_valid(RadioSystem):
		RadioSystem.set_context(&"normal")
	hint_changed.emit("")


## Fails the running mission (also used by systems: player down without help, key evidence lost).
func fail_mission(reason_key: String) -> void:
	if state != STATE_RUNNING:
		return
	_stop_runner()
	state = STATE_FAILED
	_last_fail_reason = reason_key
	mission_failed.emit(active_mission_id, reason_key)


## Debug / test helper: finishes the current step as if its goal was met.
func complete_current_step() -> void:
	if _runner != null:
		_runner.complete()


## The step data of the running step, null if none.
func get_current_step() -> MissionStep:
	if active_data == null or step_index < 0 or step_index >= active_data.steps.size():
		return null
	return active_data.steps[step_index]


## Translated HUD objective line of the running step, with its progress.
func get_hint_text() -> String:
	var step: MissionStep = get_current_step()
	if step == null or step.hint_key.is_empty() or state != STATE_RUNNING:
		return ""
	var progress: Vector2i = _runner.get_progress() if _runner != null else Vector2i.ZERO
	return tr(step.hint_key).format({"done": progress.x, "total": progress.y})


func _start_step(index: int) -> void:
	step_index = index
	if index >= active_data.steps.size():
		_finish_mission()
		return
	var step: MissionStep = active_data.steps[index]
	_runner = _make_runner(step)
	_runner.finished.connect(_on_runner_finished.bind(index))
	_runner.progress_changed.connect(_on_runner_progress)
	_proximity_left_s = 0.0
	if step.dialogue_start != &"":
		RadioSystem.play_dialogue(step.dialogue_start, step.dialogue_channel)
	var hint: String = ""
	if not step.hint_key.is_empty():
		hint = tr(step.hint_key).format({"done": 0, "total": maxi(step.count, 1)})
	if step.params.has("radio_context"):
		RadioSystem.set_context(StringName(str(step.params["radio_context"])))
	step_started.emit(active_mission_id, index, hint)
	hint_changed.emit(hint)
	_runner.start()


func _make_runner(step: MissionStep) -> MissionStepRunner:
	var script: GDScript = null
	if step.step_type == &"custom" and not step.custom_script_path.is_empty() and ResourceLoader.exists(step.custom_script_path):
		script = load(step.custom_script_path) as GDScript
	if script == null:
		script = STEP_SCRIPTS.get(step.step_type, STEP_SCRIPTS[&"custom"]) as GDScript
	var runner: MissionStepRunner = script.new() as MissionStepRunner
	runner.setup(step)
	return runner


func _on_runner_finished(success: bool, reason_key: String, index: int) -> void:
	if state != STATE_RUNNING or index != step_index:
		return
	var step: MissionStep = active_data.steps[index]
	var elapsed: float = _runner.elapsed_s if _runner != null else 0.0
	_runner = null
	if not success:
		fail_mission(reason_key)
		return
	if step.fast_bonus_s > 0.0 and step.fast_objective_id != &"" and elapsed <= step.fast_bonus_s:
		_complete_optional(step.fast_objective_id)
	if step.complete_objective_on_end != &"":
		_complete_optional(step.complete_objective_on_end)
	_complete_mandatory_for_step(index)
	step_completed.emit(active_mission_id, index)
	if step.dialogue_end != &"":
		RadioSystem.play_dialogue(step.dialogue_end, step.dialogue_channel)
	if step.checkpoint:
		_save_checkpoint(index + 1)
	_start_step(index + 1)


func _on_runner_progress(done_count: int, total: int) -> void:
	var step: MissionStep = get_current_step()
	if step == null:
		return
	if step.objective_id != &"":
		objective_progress.emit(active_mission_id, step.objective_id, done_count, total)
	hint_changed.emit(get_hint_text())


func _complete_mandatory_for_step(index: int) -> void:
	var step: MissionStep = active_data.steps[index]
	if step.objective_id == &"":
		return
	for later: int in range(index + 1, active_data.steps.size()):
		if active_data.steps[later].objective_id == step.objective_id:
			return
	var entry: Dictionary = objective_state.get(step.objective_id, {}) as Dictionary
	if entry.is_empty() or bool(entry["done"]):
		return
	entry["done"] = true
	objective_completed.emit(active_mission_id, step.objective_id)


func _finish_mission() -> void:
	_stop_runner()
	for objective: MissionObjective in active_data.get_optional_objectives():
		var entry: Dictionary = objective_state[objective.id] as Dictionary
		if objective.complete_event == &"" and objective.fail_event != &"" and not bool(entry["failed"]) and not bool(entry["done"]):
			_complete_optional(objective.id)
	var result: Dictionary = build_result()
	last_result = result
	var mission_id: StringName = active_mission_id
	if not is_replay:
		_grant_rewards(active_data, result)
		completed_missions.append(mission_id)
	if int(result["score"]) > int(best_scores.get(mission_id, -1)):
		best_scores[mission_id] = int(result["score"])
		best_grades[mission_id] = result["grade"]
	available_missions.erase(mission_id)
	for unlocked: StringName in active_data.unlock_missions:
		if not available_missions.has(unlocked) and not completed_missions.has(unlocked):
			available_missions.append(unlocked)
			mission_unlocked.emit(unlocked)
	if active_data.outro_dialogue != &"":
		RadioSystem.play_dialogue(active_data.outro_dialogue, RadioSystem.CHANNEL_RADIO)
	state = STATE_IDLE
	active_mission_id = &""
	checkpoint = {}
	RadioSystem.set_context(&"normal")
	hint_changed.emit("")
	mission_result_ready.emit(result)
	mission_completed.emit(mission_id)


# --- Objectives and score ---------------------------------------------------------------------------------

func _init_objectives() -> void:
	objective_state.clear()
	for objective: MissionObjective in active_data.objectives:
		objective_state[objective.id] = {"done": false, "failed": false, "revealed": not objective.hidden, "subjects": {}}


## Completes an optional objective now (systems that know better than events, debug).
func complete_optional(objective_id: StringName) -> void:
	_complete_optional(objective_id)


func _complete_optional(objective_id: StringName) -> void:
	if not objective_state.has(objective_id):
		return
	var entry: Dictionary = objective_state[objective_id] as Dictionary
	if bool(entry["done"]) or bool(entry["failed"]):
		return
	_reveal(objective_id)
	entry["done"] = true
	objective_completed.emit(active_mission_id, objective_id)
	score_changed.emit(get_current_score())


func _fail_optional(objective_id: StringName) -> void:
	var entry: Dictionary = objective_state[objective_id] as Dictionary
	if bool(entry["done"]) or bool(entry["failed"]):
		return
	entry["failed"] = true
	objective_failed.emit(active_mission_id, objective_id)


func _reveal(objective_id: StringName) -> void:
	var entry: Dictionary = objective_state[objective_id] as Dictionary
	if not bool(entry["revealed"]):
		entry["revealed"] = true
		objective_revealed.emit(active_mission_id, objective_id)


func _update_optional_objectives(event_id: StringName, subject_id: StringName) -> void:
	for objective: MissionObjective in active_data.get_optional_objectives():
		var entry: Dictionary = objective_state[objective.id] as Dictionary
		if bool(entry["done"]) or bool(entry["failed"]):
			continue
		if objective.fail_event != &"" and event_id == objective.fail_event:
			_fail_optional(objective.id)
			continue
		if objective.complete_event == &"" or event_id != objective.complete_event:
			continue
		if not objective.subject_prefix.is_empty() and not String(subject_id).begins_with(objective.subject_prefix):
			continue
		var counted: Dictionary = entry["subjects"] as Dictionary
		var key: StringName = subject_id if subject_id != &"" else StringName("n%d" % counted.size())
		counted[key] = true
		_reveal(objective.id)
		objective_progress.emit(active_mission_id, objective.id, counted.size(), maxi(objective.count, 1))
		if counted.size() >= maxi(objective.count, 1):
			_complete_optional(objective.id)


## Adds (or removes, with a negative value) score points: partE 8.1 (suspect surrendered +80, civilian
## kept safe +50, property damage...). reason_key is kept for the action report.
func add_score(points: int, _reason_key: String = "") -> void:
	if state != STATE_RUNNING:
		return
	score_adjust += points
	score_changed.emit(get_current_score())


## Clean arrest is lost (a shot without danger, a civilian hurt, a suspect who escaped).
func mark_not_clean(_reason_key: String = "") -> void:
	clean_arrest = false


## Score so far: base + done optional objectives + adjustments.
func get_current_score() -> int:
	if active_data == null:
		return 0
	var score: int = settings.base_score + score_adjust
	for objective: MissionObjective in active_data.get_optional_objectives():
		var entry: Dictionary = objective_state.get(objective.id, {}) as Dictionary
		if not entry.is_empty() and bool(entry["done"]):
			score += objective.score_points
	return score


## Grade index for a score: 0 excellent, 1 very good, 2 good, 3 pass.
func get_grade_index(score: int) -> int:
	for i: int in settings.grade_thresholds.size():
		if score >= settings.grade_thresholds[i]:
			return i
	return settings.grade_thresholds.size()


## Money for the station fund: base × grade multiplier × clean multiplier (only with a clean arrest).
func calculate_money(base_money: int, grade_index: int, clean: bool, has_arrest: bool, clean_mult: float) -> int:
	var money: float = float(base_money) * settings.grade_money_mult[grade_index]
	if clean and has_arrest:
		money *= clean_mult
	return int(round(money))


## The action report of the running mission: { mission_id, score, grade, grade_index, grade_key, xp,
## money, clean, optional_done, optional_total, trust, replay }.
func build_result() -> Dictionary:
	var score: int = get_current_score()
	var grade_index: int = get_grade_index(score)
	var optional_done: int = 0
	var optional_total: int = 0
	for objective: MissionObjective in active_data.get_optional_objectives():
		optional_total += 1
		if bool((objective_state[objective.id] as Dictionary)["done"]):
			optional_done += 1
	var clean: bool = clean_arrest and active_data.has_arrest
	return {
		"mission_id": active_data.id,
		"score": score,
		"grade": settings.grade_ids[grade_index],
		"grade_index": grade_index,
		"grade_key": "MISSION_GRADE_" + String(settings.grade_ids[grade_index]).to_upper(),
		"xp": 0 if is_replay else active_data.xp_reward,
		"money": 0 if is_replay else calculate_money(active_data.station_reward, grade_index, clean_arrest, active_data.has_arrest, active_data.clean_money_mult),
		"clean": clean,
		"optional_done": optional_done,
		"optional_total": optional_total,
		"trust": 0 if is_replay else active_data.trust_reward + settings.grade_trust_bonus[grade_index],
		"replay": is_replay,
	}


## Pays the mission: XP through RankSystem.add_xp(source, amount) (fixed, systems hand-off), money through
## EconomySystem.award_mission_reward (base × grade × 2 when clean; its amount goes into the result),
## trust through CrimeSystem.change_trust, the optional crime change through CrimeSystem.apply_event, and
## the unlock flags into GameState. Each call falls back to the plain variables of the stage-0 stubs.
func _grant_rewards(data: MissionData, result: Dictionary) -> void:
	_add_xp(data.xp_source, int(result["xp"]))
	result["money"] = _add_station_money(data, result)
	_add_trust(data.district, int(result["trust"]))
	if not is_zero_approx(data.crime_change) and is_instance_valid(CrimeSystem) and CrimeSystem.has_method("apply_event"):
		CrimeSystem.call("apply_event", data.district, data.crime_event_id, data.crime_change)
	for flag: StringName in data.unlock_flags:
		if is_instance_valid(GameState):
			GameState.set_flag(flag, true)


func _add_xp(source: StringName, amount: int) -> void:
	if amount <= 0 or not is_instance_valid(RankSystem):
		return
	if RankSystem.has_method("add_xp"):
		RankSystem.call("add_xp", source, amount)
		return
	var total: int = int(RankSystem.get("xp")) + amount
	RankSystem.set("xp", total)
	RankSystem.emit_signal("xp_gained", amount, total)


func _add_station_money(data: MissionData, result: Dictionary) -> int:
	var amount: int = int(result["money"])
	if amount == 0 or not is_instance_valid(EconomySystem):
		return amount
	if EconomySystem.has_method("award_mission_reward"):
		return int(EconomySystem.call("award_mission_reward", data.id, data.station_reward, int(result["score"]), bool(result["clean"])))
	var station: int = int(EconomySystem.get("station_funds")) + amount
	EconomySystem.set("station_funds", station)
	EconomySystem.emit_signal("funds_changed", station, int(EconomySystem.get("personal_funds")))
	return amount


func _add_trust(district: int, amount: int) -> void:
	if amount == 0 or not is_instance_valid(CrimeSystem):
		return
	if CrimeSystem.has_method("change_trust"):
		CrimeSystem.call("change_trust", district, float(amount))
		return
	var trust: Array = CrimeSystem.get("trust") as Array
	if district < 0 or district >= trust.size():
		return
	var value: float = clampf(float(trust[district]) + float(amount), 0.0, 100.0)
	trust[district] = value
	CrimeSystem.emit_signal("trust_changed", district, value)


func _save_checkpoint(next_step: int) -> void:
	checkpoint = {
		"step_index": next_step,
		"objective_state": objective_state.duplicate(true),
		"score_adjust": score_adjust,
		"clean_arrest": clean_arrest,
	}
	if next_step > 0:
		checkpoint_saved.emit(active_mission_id, next_step)


func _stop_runner() -> void:
	if _runner != null:
		_runner.cancel()
		_runner = null


# --- Events from the world ----------------------------------------------------------------------------------

## The world / systems report what happened: event ids such as &"reached", &"interacted", &"talked",
## &"marked", &"collected", &"arrested", &"escaped", &"detected", &"money_handed_over"... subject_id names
## the person, item or place. Goes to the running step and to the optional objectives.
func report_event(event_id: StringName, subject_id: StringName = &"") -> void:
	if state != STATE_RUNNING or active_data == null:
		return
	_events_seen["%s|%s" % [event_id, subject_id]] = true
	if event_id == &"escaped":
		add_score(settings.escape_penalty, "MISSION_SCORE_ESCAPE")
		mark_not_clean("MISSION_SCORE_ESCAPE")
	_update_optional_objectives(event_id, subject_id)
	if _runner != null:
		_runner.handle_event(event_id, subject_id)


## True if the event with this subject was reported during the running mission (a suspect cuffed early).
func was_event_seen(event_id: StringName, subject_id: StringName) -> bool:
	return _events_seen.has("%s|%s" % [event_id, subject_id])


## A suspect was cuffed (ArrestableComponent, arrest system).
func notify_arrest(suspect_id: StringName) -> void:
	report_event(&"arrested", suspect_id)


## A suspect got away (left the search area for 30 s, partC).
func notify_escape(suspect_id: StringName) -> void:
	report_event(&"escaped", suspect_id)


## Connects the "arrested" signal of an ArrestableComponent (any arity up to 2) to notify_arrest with the
## given suspect id, and its "tackled(success)" signal to the event &"tackled". Returns false if the node
## has no "arrested" signal.
func connect_arrestable(component: Object, suspect_id: StringName) -> bool:
	if component == null or not component.has_signal("arrested"):
		return false
	var arg_count: int = 0
	for info: Dictionary in component.get_signal_list():
		if str(info["name"]) == "arrested":
			arg_count = (info["args"] as Array).size()
			break
	var callable: Callable
	match arg_count:
		0:
			callable = _on_arrested_0.bind(suspect_id)
		1:
			callable = _on_arrested_1.bind(suspect_id)
		_:
			callable = _on_arrested_2.bind(suspect_id)
	if not component.is_connected("arrested", callable):
		component.connect("arrested", callable)
	if component.has_signal("tackled"):
		var tackle_args: int = 0
		for info: Dictionary in component.get_signal_list():
			if str(info["name"]) == "tackled":
				tackle_args = (info["args"] as Array).size()
				break
		var tackle_callable: Callable = (_on_tackled_1 if tackle_args >= 1 else _on_tackled_0).bind(suspect_id)
		if not component.is_connected("tackled", tackle_callable):
			component.connect("tackled", tackle_callable)
	return true


func _on_tackled_0(suspect_id: StringName) -> void:
	report_event(&"tackled", suspect_id)


## ArrestableComponent.tackled(success): only a tackle that worked counts.
func _on_tackled_1(success: Variant, suspect_id: StringName) -> void:
	if bool(success):
		report_event(&"tackled", suspect_id)


func _on_arrested_0(suspect_id: StringName) -> void:
	notify_arrest(suspect_id)


func _on_arrested_1(_a: Variant, suspect_id: StringName) -> void:
	notify_arrest(suspect_id)


func _on_arrested_2(_a: Variant, _b: Variant, suspect_id: StringName) -> void:
	notify_arrest(suspect_id)


func _on_target_marked(target_id: StringName, _kind: StringName, _mark_index: int) -> void:
	report_event(&"marked", target_id)


func _on_purchase_made(item_id: StringName, _cost: int) -> void:
	report_event(&"purchased", item_id)


func _on_radio_command(recipient_id: StringName, command_id: StringName, _mark_index: int) -> void:
	report_event(&"radio_command", StringName("%s:%s" % [recipient_id, command_id]))


# --- Locations and the player ---------------------------------------------------------------------------------

## The world registers a place a mission refers to by id ("loc_grocery"). Only a weak reference is kept;
## the last known position is used when the node is gone.
func register_location(location_id: StringName, node: Node3D) -> void:
	if node == null:
		return
	_locations[location_id] = {"ref": weakref(node), "position": node.global_position if node.is_inside_tree() else node.position}


## Registers a place by position only (no node).
func register_location_position(location_id: StringName, world_position: Vector3) -> void:
	_locations[location_id] = {"ref": null, "position": world_position}


## Forgets a place.
func unregister_location(location_id: StringName) -> void:
	_locations.erase(location_id)


## True if the place is registered.
func has_location(location_id: StringName) -> bool:
	return _locations.has(location_id)


## Current position of a place (follows its node while it exists). Vector3.ZERO if unknown.
func get_location_position(location_id: StringName) -> Vector3:
	if not _locations.has(location_id):
		return Vector3.ZERO
	var entry: Dictionary = _locations[location_id] as Dictionary
	var ref: WeakRef = entry["ref"] as WeakRef
	if ref != null:
		var node: Node3D = ref.get_ref() as Node3D
		if node != null and node.is_inside_tree():
			entry["position"] = node.global_position
	return entry["position"] as Vector3


## The player character (weak reference; its position is read on the proximity checks).
func register_player(node: Node3D) -> void:
	_player_ref = weakref(node) if node != null else null


## Sets the player position directly (vehicle, camera wall, tests).
func set_player_position(world_position: Vector3) -> void:
	_player_position = world_position
	_has_player_position = true


## Player position: the registered node if alive, else the last set position.
func get_player_position() -> Vector3:
	if _player_ref != null:
		var node: Node3D = _player_ref.get_ref() as Node3D
		if node != null and node.is_inside_tree():
			_player_position = node.global_position
			_has_player_position = true
	return _player_position


## True if the player is within radius_m of the place (flat distance, ignores height).
func is_player_near(location_id: StringName, radius_m: float) -> bool:
	if not _locations.has(location_id):
		return false
	var player_position: Vector3 = get_player_position()
	if _player_ref == null and not _has_player_position:
		return false
	var target: Vector3 = get_location_position(location_id)
	var flat: Vector2 = Vector2(player_position.x - target.x, player_position.z - target.z)
	return flat.length() <= radius_m


# --- Save -------------------------------------------------------------------------------------------------

## Progress for SaveSystem.
## Save contract (SaveSystem section "missions"): JSON-safe values only (String keys and ids).
func get_save_state() -> Dictionary:
	var completed: Array[String] = []
	for mission_id: StringName in completed_missions:
		completed.append(String(mission_id))
	var available: Array[String] = []
	for mission_id: StringName in available_missions:
		available.append(String(mission_id))
	var scores: Dictionary = {}
	for mission_id: Variant in best_scores.keys():
		scores[String(mission_id)] = int(best_scores[mission_id])
	var grades: Dictionary = {}
	for mission_id: Variant in best_grades.keys():
		grades[String(mission_id)] = String(best_grades[mission_id])
	return {"state_version": SAVE_STATE_VERSION, "completed": completed, "available": available,
		"best_scores": scores, "best_grades": grades}


## Save contract: restores what get_save_state() returned (numbers may come back as floats from JSON).
func apply_save_state(saved: Dictionary) -> void:
	reset_progress()
	for mission_id: Variant in saved.get("completed", []) as Array:
		completed_missions.append(StringName(str(mission_id)))
	var available: Array = saved.get("available", []) as Array
	if not available.is_empty() or saved.has("available"):
		available_missions.clear()
		for mission_id: Variant in available:
			available_missions.append(StringName(str(mission_id)))
	var scores: Dictionary = saved.get("best_scores", {}) as Dictionary
	for mission_id: Variant in scores.keys():
		best_scores[StringName(str(mission_id))] = int(scores[mission_id])
	var grades: Dictionary = saved.get("best_grades", {}) as Dictionary
	for mission_id: Variant in grades.keys():
		best_grades[StringName(str(mission_id))] = StringName(str(grades[mission_id]))


## Back to a new game's progress (keeps registered locations and the player).
func reset_progress() -> void:
	abandon_mission()
	completed_missions.clear()
	available_missions.clear()
	for mission_id: StringName in settings.start_missions:
		available_missions.append(mission_id)
	best_scores.clear()
	best_grades.clear()


func get_state() -> Dictionary:
	return {
		"completed": completed_missions.duplicate(),
		"available": available_missions.duplicate(),
		"best_scores": best_scores.duplicate(),
		"best_grades": best_grades.duplicate(),
	}


## Restores what get_state() returned. A running mission is left (missions restart from their start).
func apply_state(saved: Dictionary) -> void:
	abandon_mission()
	completed_missions.clear()
	for mission_id: Variant in saved.get("completed", []) as Array:
		completed_missions.append(StringName(str(mission_id)))
	available_missions.clear()
	for mission_id: Variant in saved.get("available", []) as Array:
		available_missions.append(StringName(str(mission_id)))
	best_scores = (saved.get("best_scores", {}) as Dictionary).duplicate()
	best_grades = (saved.get("best_grades", {}) as Dictionary).duplicate()

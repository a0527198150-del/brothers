extends Node
## MissionManager (autoload): runs data-driven missions (partG, partC). A mission comes from its script
## res://missions/story/<id>.gd (MissionScript.define; found by MissionCatalog) or, as a fallback, from
## res://data/missions/<id>.tres: steps with runner scripts in res://missions/steps/ (in order, with jumps for
## branches), mandatory / optional / hidden objectives, checkpoints (saved with the game, so a load inside a
## mission goes on from the last one), score and grade, rewards (fixed XP, money × grade × clean arrest), unlock
## chain and rules (trust, chapter, "after mission X"), start conditions (hours, weekday, rest, rank gate) and
## replays from the case archive that leave the real world as it was. Holds ids, data resources and positions;
## world locations are weak references only. What stands in the world is MissionStage's work.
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
## Every event of report_event(), before the running step gets it (MissionStage, mission scripts).
signal event_reported(event_id: StringName, subject_id: StringName)
## One line of the action report was added (partE 8.1). Lines with the same key are summed in the report.
signal score_added(points: int, reason_key: String)
## A choice with several answers is open: { "prompt_key", "who", "answers", "left_s", "default" } (ChoicePanel shows it).
signal choice_opened(choice: Dictionary)
## The choice left the screen with this answer id.
signal choice_closed(answer_id: StringName)
## The mission goes back to its last checkpoint (retry, hospital, load): the stage puts the world back first.
signal checkpoint_restoring(mission_id: StringName, stage_state: Dictionary)
## The last step is done, the report is about to be made (last moment for score lines).
signal mission_finishing(mission_id: StringName)
## The player left the mission (it stays open).
signal mission_abandoned(mission_id: StringName)
## The place the player should go to changed (map star, GPS); null = none.
signal objective_position_changed(position: Variant)
## A piece of evidence went into a boss's case file.
signal evidence_added(evidence_id: StringName, boss_id: StringName, points: int)

const SETTINGS_PATH: String = "res://data/missions/mission_settings.tres"
const MISSION_DIR: String = "res://data/missions/"
const MISSION_EXT: String = ".tres"

const STATE_IDLE: StringName = &"idle"
const STATE_RUNNING: StringName = &"running"
const STATE_FAILED: StringName = &"failed"
const SAVE_STATE_VERSION: int = 2
## Jump target of a step that ends the mission.
const STEP_END: StringName = &"end"
## GameState flags of evidence and case strength: evidence_<id> = true, case_<boss> = points.
const WEATHER_IDS: Array[StringName] = [&"clear", &"cloudy", &"rain", &"fog", &"storm"]
const EVIDENCE_FLAG_PREFIX: String = "evidence_"
const CASE_FLAG_PREFIX: String = "case_"
## GameState flag with the flags that come true on a later day: { flag: day }.
const LATER_FLAGS: StringName = &"later_flags"
## Side missions of a district open by trust (partC 7): the first three with the chapter, two more at 40 and at 60.
const SIDE_FREE_COUNT: int = 3
const SIDE_TRUST_40_COUNT: int = 5
const SIDE_TRUST_LOW: float = 40.0
const SIDE_TRUST_HIGH: float = 60.0
## Places higher than this are reached only within FLOOR_CHECK_HEIGHT metres of their height.
const FLOOR_CHECK_FROM_Y: float = 2.5
const FLOOR_CHECK_HEIGHT: float = 3.0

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
	&"neutralize": preload("res://missions/steps/neutralize_step.gd"),
	&"command": preload("res://missions/steps/command_step.gd"),
	&"purchase": preload("res://missions/steps/purchase_step.gd"),
	&"photo": preload("res://missions/steps/photo_step.gd"),
	&"listen": preload("res://missions/steps/listen_step.gd"),
	&"scene": preload("res://missions/steps/scene_step.gd"),
	&"minigame": preload("res://missions/steps/minigame_step.gd"),
	&"evacuate": preload("res://missions/steps/evacuate_step.gd"),
	&"tail_foot": preload("res://missions/steps/tail_step.gd"),
	&"tail_vehicle": preload("res://missions/steps/tail_step.gd"),
	&"drive_to": preload("res://missions/steps/drive_to_step.gd"),
	&"race": preload("res://missions/steps/race_step.gd"),
	&"raid": preload("res://missions/steps/chase_step.gd"),
	&"defend": preload("res://missions/steps/defend_step.gd"),
	&"boat_to": preload("res://missions/steps/drive_to_step.gd"),
	&"boat_chase": preload("res://missions/steps/chase_step.gd"),
	&"boat_rescue": preload("res://missions/steps/collect_step.gd"),
	&"train_ride": preload("res://missions/steps/ride_step.gd"),
	&"drone": preload("res://missions/steps/observe_step.gd"),
	&"helicopter": preload("res://missions/steps/ride_step.gd"),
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
## The mission scripts on disk.
var catalog: MissionCatalog = MissionCatalog.new()
## Report lines so far: [{ "key": String, "points": int, "count": int }].
var score_log: Array[Dictionary] = []
## Real seconds played in the running mission (saved with the checkpoint).
var mission_time_s: float = 0.0
## mission id -> first game day it may start on ("let's rest until tomorrow").
var rest_until: Dictionary = {}
## The open choice with several answers, {} when none.
var current_choice: Dictionary = {}
## A mission that was running when the game was saved; MissionStage resumes it when the world stands.
var pending_resume: Dictionary = {}
## Set by MissionStage: func() -> Dictionary, the JSON-safe world part of a checkpoint.
var stage_state_provider: Callable = Callable()
## Open mission id -> world position where the player gets it (MissionOffers; the maps draw it).
var offer_positions: Dictionary = {}
## The player drives now (GameWorld / MissionStage keep it up to date).
var is_player_driving: bool = false
## Last action report (build_result()).
var last_result: Dictionary = {}

var _runner: MissionStepRunner = null
var _mission_cache: Dictionary = {}
## MissionStage: func(who: StringName) -> bool, true = the escorted one is near the player.
var escort_check: Callable = Callable()
var _locations: Dictionary = {}
var _player_ref: WeakRef = null
var _player_position: Vector3 = Vector3.ZERO
var _has_player_position: bool = false
var _proximity_left_s: float = 0.0
var _last_fail_reason: String = ""
var _events_seen: Dictionary = {}
var _objective_position: Variant = null
var _choice_callback: Callable = Callable()
var _replay_snapshot: Dictionary = {}
var _is_restoring: bool = false
var _holds_weather: bool = false
## Next step chosen by the answer of a choice step.
var _pending_next: StringName = &""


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
	if is_instance_valid(CrimeSystem) and CrimeSystem.has_signal("trust_changed"):
		CrimeSystem.trust_changed.connect(_on_trust_changed)
	if is_instance_valid(TimeWeather) and TimeWeather.has_signal("day_changed"):
		TimeWeather.day_changed.connect(_on_day_changed_flags)


func _load_settings() -> void:
	settings = load(SETTINGS_PATH) as MissionSettings
	if settings == null:
		settings = MissionSettings.new()


## Back to a new game: no progress, start missions open, no locations kept.
func reset() -> void:
	if settings == null:
		_load_settings()
	_stop_runner()
	_release_weather()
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
	score_log.clear()
	mission_time_s = 0.0
	rest_until.clear()
	pending_resume = {}
	_replay_snapshot = {}
	_clear_choice()
	set_objective_position(null)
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
	mission_time_s += delta
	_tick_choice(delta)
	if _runner == null:
		return
	_runner.tick(delta)
	if _runner == null:
		return
	_proximity_left_s -= delta
	if _proximity_left_s <= 0.0:
		_proximity_left_s = settings.proximity_check_s
		_runner.check_proximity()


# --- Mission data ----------------------------------------------------------------------------------------

## Loads (and caches) a mission, null if it does not exist: from its script, else from a .tres file.
func load_mission(mission_id: StringName) -> MissionData:
	if _mission_cache.has(mission_id):
		return _mission_cache[mission_id] as MissionData
	var script: MissionScript = create_script_for(mission_id)
	if script != null:
		var built: MissionData = script.define(MissionBuilder.new(mission_id, script))
		if built != null:
			_mission_cache[mission_id] = built
			return built
		push_error("MissionManager: %s.define() returned no data (end it with return b.done())" % mission_id)
		return null
	if not catalog.get_script_path(mission_id).is_empty():
		# A script that does not compile: said above. An old .tres must not hide it.
		return null
	var path: String = MISSION_DIR + String(mission_id) + MISSION_EXT
	if not ResourceLoader.exists(path):
		push_warning("MissionManager: no mission file %s" % path)
		return null
	var data: MissionData = load(path) as MissionData
	if data != null:
		_mission_cache[mission_id] = data
	return data


## A new instance of a mission's script (one per run, MissionStage plays it), null for .tres missions.
func create_script_for(mission_id: StringName) -> MissionScript:
	var path: String = catalog.get_script_path(mission_id)
	if path.is_empty():
		return null
	var script_file: GDScript = load(path) as GDScript
	if script_file == null or not script_file.can_instantiate():
		push_error("MissionManager: %s does not compile" % path)
		return null
	var script: MissionScript = script_file.new() as MissionScript
	if script == null:
		push_error("MissionManager: %s does not extend MissionScript" % path)
		return null
	script.id = mission_id
	return script


## Puts a mission in by hand (tests of the rules without a file).
func put_mission(data: MissionData) -> void:
	_mission_cache[data.id] = data


## Forgets loaded missions and lists the script folder again (tests, tools).
func reload_missions() -> void:
	_mission_cache.clear()
	catalog.refresh()


## Story missions in order (scripts on disk plus settings.mission_order).
func get_mission_ids() -> Array[StringName]:
	var ids: Array[StringName] = catalog.get_ids(MissionCatalog.KIND_STORY)
	for id: StringName in settings.mission_order:
		if not ids.has(id):
			ids.append(id)
	ids.sort_custom(MissionCatalog.is_before)
	return ids


## Missions of one kind in order (MissionCatalog.KIND_*).
func get_mission_ids_of(kind: StringName) -> Array[StringName]:
	return get_mission_ids() if kind == MissionCatalog.KIND_STORY else catalog.get_ids(kind)


## Finished missions of every kind for the case archive (story first).
func get_archive_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for kind: StringName in [MissionCatalog.KIND_STORY, MissionCatalog.KIND_SIDE, MissionCatalog.KIND_SPY, MissionCatalog.KIND_PARTNER]:
		for id: StringName in get_mission_ids_of(kind):
			if completed_missions.has(id):
				result.append(id)
	return result


## Open missions of every kind that have a file (story first).
func get_open_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for kind: StringName in [MissionCatalog.KIND_STORY, MissionCatalog.KIND_SIDE, MissionCatalog.KIND_SPY, MissionCatalog.KIND_PARTNER]:
		for id: StringName in get_mission_ids_of(kind):
			if is_available(id):
				result.append(id)
	return result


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
	return MissionSchedule.is_hour_open(data, TimeWeather.hour)


## Why the mission can't start now ("" = it can): a strings.csv key. Order: missing, busy, locked, rest, rank gate
## (Rafi's line), weekday, hours. A finished mission can always be replayed.
func get_block_reason(mission_id: StringName) -> String:
	var data: MissionData = load_mission(mission_id)
	if data == null:
		return "MISSION_BLOCKED_MISSING"
	if state == STATE_RUNNING:
		return "MISSION_BLOCKED_BUSY"
	if is_completed(mission_id):
		return ""
	if not is_available(mission_id):
		return "MISSION_BLOCKED_LOCKED"
	if is_resting(mission_id):
		return "MISSION_BLOCKED_REST"
	if not is_gate_open(mission_id):
		return "MISSION_BLOCKED_RANK"
	if not MissionSchedule.is_day_open(data, TimeWeather.day, TimeWeather.hour):
		return "MISSION_BLOCKED_WEEKDAY"
	if not is_time_window_open(data):
		match data.time_window:
			&"night":
				return "MISSION_BLOCKED_NIGHT_ONLY"
			&"day":
				return "MISSION_BLOCKED_DAY_ONLY"
		return "MISSION_BLOCKED_HOURS"
	return ""


## get_block_reason() as a sentence with its rank, day and hours filled in ("" = it can start).
func get_block_text(mission_id: StringName) -> String:
	var key: String = get_block_reason(mission_id)
	if key.is_empty():
		return ""
	var data: MissionData = load_mission(mission_id)
	if data == null:
		return tr(key)
	var window: Array[float] = MissionSchedule.window_hours(data)
	return tr(key).format({
		"rank": tr(RankSystem.get_rank_name_key(get_required_rank(mission_id))),
		"day": tr(MissionSchedule.WEEKDAY_KEYS[maxi(data.weekday, 0)]),
		"from": MissionSchedule.format_hour(window[0]) if not window.is_empty() else "",
		"to": MissionSchedule.format_hour(window[1]) if not window.is_empty() else "",
	})


## The rank a mission asks for: the RankSystem table and the mission itself, whichever is higher.
func get_required_rank(mission_id: StringName) -> int:
	var data: MissionData = load_mission(mission_id)
	var wanted: int = data.min_rank if data != null else 1
	if RankSystem.table != null and RankSystem.table.mission_rank_gates.has(mission_id):
		wanted = maxi(wanted, int(RankSystem.table.mission_rank_gates[mission_id]))
	return maxi(wanted, 1)


## Rank and XP gate (partD: 1.10, 2.10, 3.10, 4.10, 5.9 / 5.10) from the RankSystem table and the mission itself.
func is_gate_open(mission_id: StringName) -> bool:
	var data: MissionData = load_mission(mission_id)
	if data != null and (RankSystem.rank < data.min_rank or RankSystem.xp < data.min_xp):
		return false
	return RankSystem.can_start_mission(mission_id)


## True while "let's rest until tomorrow" holds this mission back.
func is_resting(mission_id: StringName) -> bool:
	if not rest_until.has(mission_id):
		return false
	var day: int = int(rest_until[mission_id])
	return TimeWeather.day < day or (TimeWeather.day == day and TimeWeather.hour < MissionSchedule.MORNING_HOUR)


## Game hours until the hours, the weekday and the rest allow the mission (0 = now).
func get_hours_until_open(mission_id: StringName) -> float:
	var data: MissionData = load_mission(mission_id)
	if data == null:
		return 0.0
	return MissionSchedule.hours_until_open(data, TimeWeather.day, TimeWeather.hour, int(rest_until.get(mission_id, 0)))


## "Wait at the station": runs the clock (hour by hour, so salaries and the crime day happen) until the mission may
## start. Returns the hours that passed.
func wait_until_open(mission_id: StringName) -> float:
	var hours: float = get_hours_until_open(mission_id)
	var left: float = hours
	while left > 0.0:
		var part: float = minf(left, 1.0)
		TimeWeather.advance_time(part * Constants.REAL_SECONDS_PER_GAME_HOUR)
		left -= part
	# Rounding must not leave the clock a second before the window.
	if hours > 0.0 and get_hours_until_open(mission_id) > 0.0:
		TimeWeather.advance_time(1.0)
	return hours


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
		var reason_key: String = get_block_reason(mission_id)
		if not reason_key.is_empty():
			mission_blocked.emit(mission_id, reason_key)
			return false
	_stop_runner()
	_clear_choice()
	active_data = data
	active_mission_id = mission_id
	is_replay = completed_missions.has(mission_id)
	if is_replay and _replay_snapshot.is_empty():
		_replay_snapshot = _take_replay_snapshot()
	state = STATE_RUNNING
	_init_objectives()
	_events_seen.clear()
	score_adjust = 0
	score_log.clear()
	mission_time_s = 0.0
	clean_arrest = true
	last_result = {}
	checkpoint = {}
	step_index = 0
	_apply_start_clock(data)
	_save_checkpoint(0)
	mission_started.emit(mission_id)
	if state != STATE_RUNNING or active_mission_id != mission_id:
		return true
	if data.intro_dialogue != &"":
		RadioSystem.play_dialogue(data.intro_dialogue, RadioSystem.CHANNEL_RADIO)
	_start_step(0)
	return true


## Plays a finished mission again (case archive). The world goes back to how it was when it ends.
func replay_mission(mission_id: StringName) -> bool:
	return is_completed(mission_id) and start_mission(mission_id, true)


## Starts the running mission again from its last checkpoint (after a failure, the hospital or a load).
func retry_from_checkpoint() -> bool:
	if active_data == null or checkpoint.is_empty():
		return false
	_stop_runner()
	_clear_choice()
	RadioSystem.drop_dialogues()
	objective_state = (checkpoint["objective_state"] as Dictionary).duplicate(true)
	score_adjust = int(checkpoint["score_adjust"])
	clean_arrest = bool(checkpoint["clean_arrest"])
	score_log.assign((checkpoint.get("score_log", []) as Array).duplicate(true))
	_events_seen = (checkpoint.get("events", {}) as Dictionary).duplicate()
	mission_time_s = float(checkpoint.get("time_s", mission_time_s))
	state = STATE_RUNNING
	active_mission_id = active_data.id
	_is_restoring = true
	checkpoint_restoring.emit(active_mission_id, (checkpoint.get("stage", {}) as Dictionary).duplicate(true))
	_is_restoring = false
	_start_step(int(checkpoint["step_index"]))
	return true


## Resumes the mission that was running when the loaded game was saved. MissionStage calls it once the world stands.
## Returns false when there is none (or its file is gone: then the mission is simply open again).
func resume_pending() -> bool:
	if pending_resume.is_empty() or state == STATE_RUNNING:
		return false
	var saved: Dictionary = pending_resume
	pending_resume = {}
	var mission_id: StringName = StringName(str(saved.get("mission_id", "")))
	var data: MissionData = load_mission(mission_id)
	if data == null:
		return false
	var restored: Dictionary = _decode_checkpoint(saved.get("checkpoint", {}) as Dictionary, data)
	if restored.is_empty():
		return false
	active_data = data
	active_mission_id = mission_id
	is_replay = bool(saved.get("replay", false))
	if is_replay:
		_replay_snapshot = (saved.get("replay_snapshot", {}) as Dictionary).duplicate(true)
	last_result = {}
	checkpoint = restored
	state = STATE_FAILED
	_init_objectives()
	# Nobody may take a first checkpoint of the fresh world now: the saved one is about to come back.
	_is_restoring = true
	mission_started.emit(mission_id)
	_is_restoring = false
	return retry_from_checkpoint()


## True while a checkpoint is being put back (mission_started was not a fresh start).
func is_restoring() -> bool:
	return _is_restoring


func _apply_start_clock(data: MissionData) -> void:
	if data.start_hour >= 0.0:
		var hours: float = fposmod(data.start_hour - TimeWeather.hour, MissionSchedule.HOURS_PER_DAY)
		TimeWeather.advance_time(hours * Constants.REAL_SECONDS_PER_GAME_HOUR)
	elif is_replay and not is_time_window_open(data):
		# A night mission from the archive runs at night (the clock goes back when it ends).
		TimeWeather.advance_time(fposmod(MissionSchedule.window_hours(data)[0] - TimeWeather.hour, MissionSchedule.HOURS_PER_DAY) * Constants.REAL_SECONDS_PER_GAME_HOUR + 1.0)
	if data.weather != &"":
		apply_weather(data.weather)


## Sets the weather by id: clear, rain, fog or storm (rain, fog and wind).
func apply_weather(weather_id: StringName) -> void:
	TimeWeather.set_fog(weather_id == &"fog" or weather_id == &"storm")
	TimeWeather.set_rain(weather_id == &"rain" or weather_id == &"storm")
	# The weather states of the whole city (clouds, storm) when that build has them: held until the mission is over.
	if TimeWeather.has_method(&"hold_weather"):
		TimeWeather.call(&"hold_weather", maxi(WEATHER_IDS.find(weather_id), 0))
		_holds_weather = true


func _release_weather() -> void:
	if _holds_weather and TimeWeather.has_method(&"release_weather"):
		TimeWeather.call(&"release_weather")
	_holds_weather = false


## Starts the running (or failed) mission from the beginning.
func restart_mission() -> bool:
	if active_data == null:
		return false
	var mission_id: StringName = active_data.id
	_stop_runner()
	_clear_choice()
	state = STATE_IDLE
	mission_abandoned.emit(mission_id)
	return start_mission(mission_id, true)


## Leaves the mission; it stays available (partC).
func abandon_mission() -> void:
	var left_id: StringName = active_mission_id
	_stop_runner()
	_clear_choice()
	_release_weather()
	state = STATE_IDLE
	active_mission_id = &""
	active_data = null
	objective_state.clear()
	checkpoint = {}
	step_index = 0
	set_objective_position(null)
	if is_instance_valid(RadioSystem):
		RadioSystem.set_context(&"normal")
	hint_changed.emit("")
	if left_id != &"":
		mission_abandoned.emit(left_id)
	_restore_replay_snapshot()


## Fails the running mission (also used by systems: player down without help, key evidence lost).
func fail_mission(reason_key: String) -> void:
	if state != STATE_RUNNING:
		return
	_stop_runner()
	_clear_choice()
	state = STATE_FAILED
	_last_fail_reason = reason_key
	mission_failed.emit(active_mission_id, reason_key)


## Text key of why the mission failed last ("" when it did not).
func get_last_fail_reason() -> String:
	return _last_fail_reason


## Debug / test helper: finishes the current step as if its goal was met.
func complete_current_step() -> void:
	if _runner != null:
		_runner.complete()


## Jumps to a step of the running mission without finishing the one that runs (branches, scripts). &"end" finishes
## the mission. Returns false when there is no such step.
func jump_to_step(step_id: StringName) -> bool:
	if state != STATE_RUNNING or active_data == null:
		return false
	var index: int = active_data.steps.size() if step_id == STEP_END else active_data.find_step(step_id)
	if index < 0:
		push_error("MissionManager: %s has no step %s" % [active_mission_id, step_id])
		return false
	_stop_runner()
	_start_step(index)
	return true


## Id of the running step (&"" when none).
func get_current_step_id() -> StringName:
	var step: MissionStep = get_current_step()
	return step.id if step != null and has_active_mission() else &""


## The step data of the running step, null if none.
func get_current_step() -> MissionStep:
	if active_data == null or step_index < 0 or step_index >= active_data.steps.size():
		return null
	return active_data.steps[step_index]


## Translated HUD objective line of the running step, with its progress ("" when its key has no text).
func get_hint_text() -> String:
	var step: MissionStep = get_current_step()
	if step == null or step.hint_key.is_empty() or state != STATE_RUNNING:
		return ""
	var text: String = tr(step.hint_key)
	if text == step.hint_key:
		return ""
	var progress: Vector2i = _runner.get_progress() if _runner != null else Vector2i(0, maxi(step.count, 1))
	return text.format({"done": progress.x, "total": progress.y})


## The runner of the running step (HUD timers, the stage), null when none.
func get_runner() -> MissionStepRunner:
	return _runner


func _start_step(index: int) -> void:
	while index < active_data.steps.size() and not active_data.steps[index].is_wanted():
		_complete_mandatory_for_step(index)
		index += 1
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
	var hint: String = get_hint_text()
	RadioSystem.set_context(StringName(str(step.params.get("radio_context", "normal"))))
	var runner: MissionStepRunner = _runner
	step_started.emit(active_mission_id, index, hint)
	hint_changed.emit(hint)
	# The stage or the script may have moved on in step_started.
	if _runner == runner:
		runner.start()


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
		if step.fail_step != &"":
			# A failure becomes a harder continuation (partC).
			_save_checkpoint(active_data.find_step(step.fail_step))
			jump_to_step(step.fail_step)
			return
		fail_mission(reason_key)
		return
	if step.score_points != 0:
		add_score(step.score_points, step.score_key)
	if step.fast_bonus_s > 0.0 and step.fast_objective_id != &"" and elapsed <= step.fast_bonus_s:
		_complete_optional(step.fast_objective_id)
	if step.complete_objective_on_end != &"":
		_complete_optional(step.complete_objective_on_end)
	_complete_mandatory_for_step(index)
	var mission_id: StringName = active_mission_id
	step_completed.emit(active_mission_id, index)
	# A script may have jumped or ended the mission in step_completed.
	if state != STATE_RUNNING or active_mission_id != mission_id or _runner != null:
		return
	if step.dialogue_end != &"":
		RadioSystem.play_dialogue(step.dialogue_end, step.dialogue_channel)
	var next: int = index + 1
	if step.next_step == STEP_END:
		next = active_data.steps.size()
	elif step.next_step != &"":
		next = active_data.find_step(step.next_step)
	if _pending_next != &"":
		next = active_data.steps.size() if _pending_next == STEP_END else active_data.find_step(_pending_next)
		_pending_next = &""
	if next < 0:
		push_error("MissionManager: %s step %s jumps to an unknown step" % [mission_id, step.id])
		next = index + 1
	if step.checkpoint and next < active_data.steps.size():
		_save_checkpoint(next)
	_start_step(next)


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
	_release_weather()
	mission_finishing.emit(active_mission_id)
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
		if active_data.rest_after and not is_replay and not completed_missions.has(unlocked):
			# "Let's rest until tomorrow": the day after this one (after midnight, the same morning).
			rest_until[unlocked] = TimeWeather.day + (0 if TimeWeather.hour < MissionSchedule.MORNING_HOUR else 1)
		if not available_missions.has(unlocked) and not completed_missions.has(unlocked):
			available_missions.append(unlocked)
			mission_unlocked.emit(unlocked)
	rest_until.erase(mission_id)
	if active_data.outro_dialogue != &"":
		RadioSystem.play_dialogue(active_data.outro_dialogue, RadioSystem.CHANNEL_RADIO)
	state = STATE_IDLE
	active_mission_id = &""
	checkpoint = {}
	set_objective_position(null)
	RadioSystem.set_context(&"normal")
	hint_changed.emit("")
	mission_result_ready.emit(result)
	mission_completed.emit(mission_id)
	_restore_replay_snapshot()
	refresh_unlocks()


# --- Unlock rules of side, spy and partner missions (partC 7) ---------------------------------------------------

## Opens every side / spy / partner mission whose rules are met now. Called after missions, trust changes and loads.
func refresh_unlocks() -> void:
	for kind: StringName in [MissionCatalog.KIND_SIDE, MissionCatalog.KIND_SPY, MissionCatalog.KIND_PARTNER]:
		for mission_id: StringName in catalog.get_ids(kind):
			if available_missions.has(mission_id) or completed_missions.has(mission_id):
				continue
			# Cheap test first: a closed chapter needs no script to be loaded.
			if completed_missions.is_empty():
				continue
			var data: MissionData = load_mission(mission_id)
			if data != null and is_unlock_rule_met(data):
				available_missions.append(mission_id)
				mission_unlocked.emit(mission_id)


## True when the opens_when rule of a mission holds.
func is_unlock_rule_met(data: MissionData) -> bool:
	var rule: Dictionary = data.opens_when
	for mission_id: Variant in rule.get("after", []) as Array:
		if not completed_missions.has(StringName(str(mission_id))):
			return false
	var chapter: int = int(rule.get("chapter", 0))
	if chapter > 0 and not is_chapter_open(chapter):
		return false
	if float(rule.get("trust", 0.0)) > 0.0 and CrimeSystem.get_trust(data.district) < float(rule["trust"]):
		return false
	var flag: StringName = StringName(str(rule.get("flag", "")))
	return flag == &"" or bool(GameState.get_flag(flag, false))


## True when the last mission of the chapter before is done (partC 6.1).
func is_chapter_open(chapter: int) -> bool:
	return chapter <= 0 or completed_missions.has(MissionCatalog.chapter_opener(chapter))


func _on_trust_changed(_district: int, _value: float) -> void:
	if not completed_missions.is_empty():
		refresh_unlocks()


# --- Flags that come true on a later morning ------------------------------------------------------------------------

## Sets a GameState flag only after [param days] nights ("he starts to report in two days"). Saved with the flags.
func set_flag_later(flag: StringName, days: int) -> void:
	var waiting: Dictionary = (GameState.get_flag(LATER_FLAGS, {}) as Dictionary).duplicate()
	waiting[String(flag)] = TimeWeather.day + maxi(days, 1)
	GameState.set_flag(LATER_FLAGS, waiting)


## The day a waiting flag comes true, or 0 when it does not wait.
func get_later_day(flag: StringName) -> int:
	return int((GameState.get_flag(LATER_FLAGS, {}) as Dictionary).get(String(flag), 0))


func _on_day_changed_flags(day: int) -> void:
	var waiting: Dictionary = (GameState.get_flag(LATER_FLAGS, {}) as Dictionary).duplicate()
	for flag: String in waiting.keys():
		if day >= int(waiting[flag]):
			waiting.erase(flag)
			GameState.set_flag(LATER_FLAGS, waiting)
			GameState.set_flag(StringName(flag), true)


# --- Replays leave the world as it was (partC 8) ------------------------------------------------------------------

## Everything a replay may touch, taken before it starts and put back when it ends.
func _take_replay_snapshot() -> Dictionary:
	var flags: Dictionary = {}
	for key: Variant in GameState.flags.keys():
		flags[String(key)] = GameState.flags[key]
	return {
		"flags": flags.duplicate(true),
		"time": TimeWeather.get_state(),
		"crime": CrimeSystem.get_save_state(),
		"economy": EconomySystem.get_save_state(),
		"rank": RankSystem.get_save_state(),
	}


func _restore_replay_snapshot() -> void:
	if _replay_snapshot.is_empty():
		return
	var snapshot: Dictionary = _replay_snapshot
	_replay_snapshot = {}
	is_replay = false
	var flags: Dictionary = {}
	for key: Variant in (snapshot["flags"] as Dictionary).keys():
		flags[StringName(str(key))] = (snapshot["flags"] as Dictionary)[key]
	GameState.flags = flags
	TimeWeather.apply_state(snapshot["time"] as Dictionary)
	CrimeSystem.apply_save_state(snapshot["crime"] as Dictionary)
	EconomySystem.apply_save_state(snapshot["economy"] as Dictionary)
	RankSystem.apply_save_state(snapshot["rank"] as Dictionary)


# --- Choices with several answers ----------------------------------------------------------------------------------

## Opens a choice on the screen (ChoicePanel, keys 1-4). answers: [{ "id": StringName, "text_key": String }].
## callback(answer_id) is called once. timeout_s > 0 picks default_id when the time runs out. who = speaker id.
func open_choice(prompt_key: String, answers: Array[Dictionary], callback: Callable, who: StringName = &"", timeout_s: float = 0.0, default_id: StringName = &"") -> void:
	_clear_choice()
	if answers.is_empty():
		return
	current_choice = {"prompt_key": prompt_key, "answers": answers, "who": who, "left_s": timeout_s,
		"timeout_s": timeout_s, "default": default_id if default_id != &"" else answers[0]["id"]}
	_choice_callback = callback
	choice_opened.emit(current_choice)


func has_open_choice() -> bool:
	return not current_choice.is_empty()


## Picks an answer of the open choice. False when there is none or the id is unknown.
func answer_choice(answer_id: StringName) -> bool:
	if current_choice.is_empty():
		return false
	var known: bool = false
	for answer: Dictionary in current_choice["answers"] as Array:
		if answer["id"] == answer_id:
			known = true
	if not known:
		return false
	var callback: Callable = _choice_callback
	_clear_choice(answer_id)
	report_event(&"choice", answer_id)
	if callback.is_valid():
		callback.call(answer_id)
	return true


func _clear_choice(answer_id: StringName = &"") -> void:
	if current_choice.is_empty():
		return
	current_choice = {}
	_choice_callback = Callable()
	choice_closed.emit(answer_id)


func _tick_choice(delta: float) -> void:
	if current_choice.is_empty() or float(current_choice["timeout_s"]) <= 0.0:
		return
	current_choice["left_s"] = float(current_choice["left_s"]) - delta
	if float(current_choice["left_s"]) <= 0.0:
		answer_choice(current_choice["default"] as StringName)


## Next step after the running choice step (the answer decides).
func set_pending_next(step_id: StringName) -> void:
	_pending_next = step_id


# --- Where to go now -------------------------------------------------------------------------------------------------

## MissionStage says where the running step happens (map star, GPS); null = nowhere (search yourself).
func set_objective_position(position: Variant) -> void:
	if typeof(position) == typeof(_objective_position) and position == _objective_position:
		return
	_objective_position = position
	objective_position_changed.emit(position)


## Position of the running step for the map, null when there is none.
func get_objective_position() -> Variant:
	return _objective_position


# --- Evidence ------------------------------------------------------------------------------------------------------------

## Puts a piece of evidence into the case file of a boss (partE 5.5): flags evidence_<id> and case_<boss>. Once.
func add_evidence(evidence_id: StringName, boss_id: StringName = &"", points: int = 0) -> bool:
	var flag: StringName = StringName(EVIDENCE_FLAG_PREFIX + String(evidence_id))
	if bool(GameState.get_flag(flag, false)):
		return false
	GameState.set_flag(flag, true)
	if boss_id != &"" and points != 0:
		var case_flag: StringName = StringName(CASE_FLAG_PREFIX + String(boss_id))
		GameState.set_flag(case_flag, mini(int(GameState.get_flag(case_flag, 0)) + points, 100))
	evidence_added.emit(evidence_id, boss_id, points)
	return true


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
func add_score(points: int, reason_key: String = "") -> void:
	if state != STATE_RUNNING or points == 0:
		return
	score_adjust += points
	if not reason_key.is_empty():
		var found: bool = false
		for line: Dictionary in score_log:
			if line["key"] == reason_key:
				line["points"] = int(line["points"]) + points
				line["count"] = int(line["count"]) + 1
				found = true
				break
		if not found:
			score_log.append({"key": reason_key, "points": points, "count": 1})
	score_added.emit(points, reason_key)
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
		"has_arrest": active_data.has_arrest,
		"time_s": mission_time_s,
		"lines": score_log.duplicate(true),
		"objectives": _report_objectives(),
		"best_before": int(best_scores.get(active_data.id, 0)),
		"bounty": 0,
	}


## [{ "text_key", "mandatory", "done", "points" }] of the objectives the player saw.
func _report_objectives() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for objective: MissionObjective in active_data.objectives:
		var entry: Dictionary = objective_state.get(objective.id, {}) as Dictionary
		if entry.is_empty() or (objective.hidden and not bool(entry["revealed"])):
			continue
		if objective.mandatory and not bool(entry["done"]):
			continue
		rows.append({"text_key": objective.text_key, "mandatory": objective.mandatory, "done": bool(entry["done"]),
			"points": 0 if objective.mandatory else objective.score_points})
	return rows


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
	for item: Dictionary in data.evidence:
		var needed: StringName = item.get("objective", &"") as StringName
		if needed == &"" or bool((objective_state.get(needed, {"done": false}) as Dictionary)["done"]):
			add_evidence(item["id"] as StringName, item.get("boss", &"") as StringName, int(item.get("points", 0)))
	if data.boss_id != &"":
		result["bounty"] = EconomySystem.award_bounty(data.boss_id)
		CrimeSystem.arrest_boss(data.boss_id)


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
		"score_log": score_log.duplicate(true),
		"events": _events_seen.duplicate(),
		"time_s": mission_time_s,
		"stage": stage_state_provider.call() as Dictionary if stage_state_provider.is_valid() else {},
	}
	if next_step > 0:
		checkpoint_saved.emit(active_mission_id, next_step)


func _stop_runner() -> void:
	_pending_next = &""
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
	var runner_before: MissionStepRunner = _runner
	event_reported.emit(event_id, subject_id)
	if state != STATE_RUNNING or _runner != runner_before:
		# The mission script answered the event itself (jump, end).
		return
	var step: MissionStep = get_current_step()
	if step != null:
		for jump: Dictionary in step.jumps:
			if jump["event"] == event_id and String(subject_id).begins_with(str(jump.get("subject", ""))):
				if step.checkpoint:
					_save_checkpoint(active_data.find_step(jump["step"] as StringName))
				jump_to_step(jump["step"] as StringName)
				return
	if _runner != null:
		_runner.handle_event(event_id, subject_id)


## Subjects of this event so far in the running mission whose ids start with prefix.
func get_seen_subjects(event_id: StringName, prefix: StringName = &"") -> Array[StringName]:
	var result: Array[StringName] = []
	var wanted: String = "%s|%s" % [event_id, prefix]
	for key: Variant in _events_seen.keys():
		if str(key).begins_with(wanted):
			result.append(StringName(str(key).get_slice("|", 1)))
	return result


## True if the event was reported during the running mission: with this subject, or without one for any subject.
func was_event_seen(event_id: StringName, subject_id: StringName = &"") -> bool:
	if _events_seen.has("%s|%s" % [event_id, subject_id]):
		return true
	return subject_id == &"" and not get_seen_subjects(event_id, "").is_empty()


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
	if flat.length() > radius_m:
		return false
	# A roof or a floor above is not reached from the street below it.
	return target.y < FLOOR_CHECK_FROM_Y or absf(player_position.y - target.y) <= FLOOR_CHECK_HEIGHT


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
	var rests: Dictionary = {}
	for mission_id: Variant in rest_until.keys():
		rests[String(mission_id)] = int(rest_until[mission_id])
	var saved: Dictionary = {"state_version": SAVE_STATE_VERSION, "completed": completed, "available": available,
		"best_scores": scores, "best_grades": grades, "rest_until": rests}
	if active_data != null and not checkpoint.is_empty() and state != STATE_IDLE:
		saved["active"] = {"mission_id": String(active_data.id), "replay": is_replay,
			"replay_snapshot": _replay_snapshot.duplicate(true), "checkpoint": _encode_checkpoint()}
	elif not pending_resume.is_empty():
		saved["active"] = pending_resume.duplicate(true)
	return saved


## The checkpoint with String keys and ids only (JSON), the step by its id.
func _encode_checkpoint() -> Dictionary:
	var index: int = int(checkpoint["step_index"])
	var objectives: Dictionary = {}
	for objective_id: Variant in (checkpoint["objective_state"] as Dictionary).keys():
		var entry: Dictionary = (checkpoint["objective_state"] as Dictionary)[objective_id] as Dictionary
		var counted: Array[String] = []
		for subject: Variant in (entry["subjects"] as Dictionary).keys():
			counted.append(String(subject))
		objectives[String(objective_id)] = {"done": entry["done"], "failed": entry["failed"], "revealed": entry["revealed"],
			"subjects": counted}
	var events: Array[String] = []
	for key: Variant in (checkpoint.get("events", {}) as Dictionary).keys():
		events.append(str(key))
	return {
		"step_index": index,
		"step_id": String(active_data.steps[index].id) if index < active_data.steps.size() else "",
		"objective_state": objectives,
		"score_adjust": checkpoint["score_adjust"],
		"clean_arrest": checkpoint["clean_arrest"],
		"score_log": (checkpoint.get("score_log", []) as Array).duplicate(true),
		"events": events,
		"time_s": checkpoint.get("time_s", 0.0),
		"stage": (checkpoint.get("stage", {}) as Dictionary).duplicate(true),
	}


## Back from JSON (numbers may be floats). {} when it does not fit the mission.
func _decode_checkpoint(saved: Dictionary, data: MissionData) -> Dictionary:
	if saved.is_empty():
		return {}
	var index: int = int(saved.get("step_index", 0))
	var by_id: int = data.find_step(StringName(str(saved.get("step_id", ""))))
	if by_id >= 0:
		index = by_id
	if index < 0 or index >= data.steps.size():
		index = 0
	var objectives: Dictionary = {}
	var saved_objectives: Dictionary = saved.get("objective_state", {}) as Dictionary
	for objective: MissionObjective in data.objectives:
		var entry: Dictionary = saved_objectives.get(String(objective.id), {}) as Dictionary
		var counted: Dictionary = {}
		for subject: Variant in entry.get("subjects", []) as Array:
			counted[StringName(str(subject))] = true
		objectives[objective.id] = {"done": bool(entry.get("done", false)), "failed": bool(entry.get("failed", false)),
			"revealed": bool(entry.get("revealed", not objective.hidden)), "subjects": counted}
	var events: Dictionary = {}
	for key: Variant in saved.get("events", []) as Array:
		events[str(key)] = true
	var lines: Array[Dictionary] = []
	for line: Variant in saved.get("score_log", []) as Array:
		var row: Dictionary = line as Dictionary
		lines.append({"key": str(row["key"]), "points": int(row["points"]), "count": int(row.get("count", 1))})
	return {
		"step_index": index,
		"objective_state": objectives,
		"score_adjust": int(saved.get("score_adjust", 0)),
		"clean_arrest": bool(saved.get("clean_arrest", true)),
		"score_log": lines,
		"events": events,
		"time_s": float(saved.get("time_s", 0.0)),
		"stage": (saved.get("stage", {}) as Dictionary).duplicate(true),
	}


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
	var rests: Dictionary = saved.get("rest_until", {}) as Dictionary
	for mission_id: Variant in rests.keys():
		rest_until[StringName(str(mission_id))] = int(rests[mission_id])
	pending_resume = (saved.get("active", {}) as Dictionary).duplicate(true)


## Back to a new game's progress (keeps registered locations and the player).
func reset_progress() -> void:
	abandon_mission()
	completed_missions.clear()
	available_missions.clear()
	for mission_id: StringName in settings.start_missions:
		available_missions.append(mission_id)
	best_scores.clear()
	best_grades.clear()
	rest_until.clear()
	pending_resume = {}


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

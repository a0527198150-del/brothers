extends Node
## CaseFiles (autoload): the investigation side of the game - evidence, the lab, the case boards of the five mafia
## heads, the boys' reports, Jimmy, licence plates and the talks (interrogations, witnesses). Data only; the
## models are in core/cases/. Mission authors: see docs/handoff/station_mgmt.md.

## An interrogation or a witness talk was asked for: the world link opens the screen.
signal interrogation_requested(talk: Interrogation, record_id: int)
signal witness_requested(talk: WitnessTalk)
## An interrogation ended and its result was applied.
signal interrogation_finished(suspect_id: StringName, outcome: StringName)
## A lead opened (from a thread on the board or a talk): a hot spot is on the map.
signal lead_opened(spot_id: StringName, text_key: String)
signal state_loaded

const STATE_VERSION: int = 1
const TICK_S: float = 0.5
const REPORT_HOUR: int = 8

var evidence: EvidenceStore = EvidenceStore.new()
var lab: ForensicLab = ForensicLab.new(evidence)
var board: CaseBoard = CaseBoard.new(evidence)
var spies: SpyNetwork = SpyNetwork.new()
var informant: Informant = Informant.new()
var plates: PlateLookup = PlateLookup.new()
## Named suspects already interrogated: id -> {"outcome", "day"}.
var interrogated: Dictionary = {}
## Men who will talk at a quiet place: {"place", "location", "at_h", "until_h", "district", "seed", "facts"}.
var meetings: Array[Dictionary] = []
var processing_enabled: bool = true

var _tick_left_s: float = 0.0
## No lines on the screen while an old save is brought up to date.
var _quiet: bool = false


func _ready() -> void:
	MissionManager.mission_completed.connect(_on_mission_completed)
	TimeWeather.hour_changed.connect(_on_hour_changed)
	TimeWeather.day_changed.connect(func(_day: int) -> void: spies.new_day())
	CameraSystem.clip_saved.connect(_on_clip_saved)
	evidence.evidence_added.connect(_on_evidence_added)
	evidence.evidence_changed.connect(func(id: String) -> void: _refresh_case_of(id))
	lab.test_done.connect(_on_test_done)
	board.warrant_granted.connect(_on_warrant_granted)
	spies.task_done.connect(_on_spy_task_done)
	spies.report_ready.connect(_on_spy_report)
	informant.lie_found.connect(func(_tip: Dictionary) -> void: StationOps.inbox.post(&"jimmy", "MSG_JIMMY_LIE", "JIMMY_LIE_CAUGHT"))


func _process(delta: float) -> void:
	if not processing_enabled:
		return
	_tick_left_s -= delta
	if _tick_left_s <= 0.0:
		_tick_left_s = TICK_S
		tick()


## Looks at everything that waits for a time.
func tick() -> void:
	var now: float = StationData.now_hours()
	lab.tick(now)
	spies.tick(now)
	for meeting: Dictionary in meetings.duplicate():
		if now > StationData.f(meeting["until_h"]):
			meetings.erase(meeting)


func reset_state() -> void:
	apply_save_state({})


# --- evidence --------------------------------------------------------------------------------------

## Adds evidence (see EvidenceStore.add). Without a case it goes to the case of its district, or of the story now.
func add_evidence(def_id: StringName, info: Dictionary = {}) -> String:
	var full: Dictionary = info.duplicate()
	if not full.has("case") and str(evidence.get_def(def_id).get("case", "")) == "":
		var case_id: StringName = board.get_case_of_district(StationData.i(full["district"])) if full.has("district") else &""
		full["case"] = String(case_id if case_id != &"" else board.get_current_case())
	return evidence.add(def_id, full)


## Strength of a case, 0-100 (80 = arrest warrant).
func get_case_strength(case_id: StringName) -> int:
	return board.get_strength(case_id)


func _on_evidence_added(id: String) -> void:
	StationOps.stats.add(&"evidence_found")
	if not _quiet:
		StationOps.notice.emit("NOTICE_EVIDENCE", {"name_key": str(evidence.get_item(id)["name_key"])})
	_refresh_case_of(id)


func _refresh_case_of(id: String) -> void:
	var case_id: StringName = StringName(str(evidence.get_item(id).get("case", "")))
	if case_id != &"":
		board.refresh_strength(case_id)
	board.check_new_cards()


func _on_clip_saved(clip: Dictionary) -> void:
	var camera_id: StringName = StringName(str(clip.get("camera_id", "")))
	var point: CameraPoint = CameraSystem.get_point(camera_id)
	add_evidence(&"clip", {"camera": String(camera_id), "clip": str(clip.get("id", "")), "place": CameraSystem.get_screen_name(camera_id),
		"district": point.district if point != null else 0, "quality": 80})


func _on_test_done(id: String, matched: bool) -> void:
	var item: Dictionary = evidence.get_item(id)
	RadioSystem.say(&"dispatch", "RADIO_LAB_MATCH" if matched else "RADIO_LAB_NO_MATCH")
	StationOps.inbox.post(&"lab", "MSG_LAB", "MSG_LAB_MATCH" if matched else "MSG_LAB_NO_MATCH", {"item_key": str(item.get("name_key", ""))})
	if matched:
		StationOps.stats.add(&"lab_matches")
	var record_id: int = StationData.i(item.get("record", 0))
	if matched and record_id > 0:
		StationOps.booking.link_evidence(record_id, id)


func _on_warrant_granted(case_id: StringName, warrant: StringName) -> void:
	StationOps.inbox.post(&"davies", "MSG_WARRANT_" + String(warrant).to_upper(), "MSG_WARRANT_%s_BODY" % String(warrant).to_upper(), {"boss_key": "BOSS_NICK_" + String(case_id).to_upper()})
	if warrant == &"arrest":
		StationOps.stats.add(&"cases_80")
	elif warrant == &"sealed":
		var data: Dictionary = StationData.read(CaseBoard.DATA_PATH)
		EconomySystem.add_income(EconomySystem.WALLET_STATION, StationData.i(data["sealed_money"]), &"sealed_case")
		RankSystem.add_xp(&"challenge", StationData.i(data["sealed_xp"]))
		StationOps.stats.add(&"sealed_cases")


# --- the board --------------------------------------------------------------------------------------

## Pulls a red thread (see CaseBoard.try_link); a right one may open a lead on the map.
func link_cards(case_id: StringName, card_a: StringName, card_b: StringName, relation: StringName) -> Dictionary:
	var result: Dictionary = board.try_link(case_id, card_a, card_b, relation)
	if result["result"] == CaseBoard.RESULT_LINKED and result["spot"] != &"":
		open_lead(result["spot"], str(result["lead_key"]))
	return result


## Puts a hot spot on the map because of [param text_key].
func open_lead(spot_id: StringName, text_key: String) -> void:
	if StationOps.city.reveal_spot(spot_id):
		lead_opened.emit(spot_id, text_key)


# --- interrogations --------------------------------------------------------------------------------

## Opens the interrogation of a named suspect of data/cases/interrogations.json, or of [param data] a mission
## brings (same fields). The result comes with interrogation_finished.
func request_interrogation(suspect_id: StringName, data: Dictionary = {}, record_id: int = 0) -> Interrogation:
	var talk: Interrogation = Interrogation.from_data(suspect_id, data) if not data.is_empty() else Interrogation.create(suspect_id, StationOps.booking.get_record(record_id))
	if talk == null:
		return null
	var case_id: StringName = StringName(str(talk.suspect.get("case", "")))
	talk.deal_allowed = StationData.b(talk.suspect.get("deal", false)) and (case_id == &"" or board.get_strength(case_id) >= StationData.i(talk.rules["deal_min_strength"]) or StationData.b(talk.suspect.get("deal_now", false)))
	talk.finished.connect(_on_interrogation_finished.bind(talk, record_id))
	interrogation_requested.emit(talk, record_id)
	return talk


## A man from the cells: the generic suspect that fits him.
func request_cell_interrogation(record_id: int) -> Interrogation:
	var record: Dictionary = StationOps.booking.get_record(record_id)
	if record.is_empty():
		return null
	var id: StringName = StringName(str(record["interrogation"]))
	if id == &"":
		id = &"street_nervous" if StationData.i(record["look_seed"]) % 2 == 0 else &"street_tough"
	return request_interrogation(id, {}, record_id)


## Why a suspect cannot be interrogated now (&"" = he can): &"done", &"tomorrow".
func get_interrogation_block(suspect_id: StringName, record_id: int = 0) -> StringName:
	var entry: Dictionary = StationData.dict(interrogated.get(_talk_key(suspect_id, record_id), {}))
	if entry.is_empty():
		return &""
	if str(entry["outcome"]) != String(Interrogation.OUTCOME_LAWYER):
		return &"done"
	return &"tomorrow" if StationData.i(entry["day"]) >= TimeWeather.day else &""


## Named suspects who are waiting for a talk: ids whose mission is done and who did not talk yet.
func get_waiting_suspects() -> Array[StringName]:
	var result: Array[StringName] = []
	var suspects: Dictionary = StationData.read(Interrogation.DATA_PATH)["suspects"]
	for id: Variant in suspects:
		var row: Dictionary = suspects[id]
		if MissionManager.is_completed(StringName(str(row["mission"]))) and get_interrogation_block(StringName(str(id))) != &"done":
			result.append(StringName(str(id)))
	return result


func _talk_key(suspect_id: StringName, record_id: int) -> String:
	return String(suspect_id) if record_id <= 0 else "%s_%d" % [suspect_id, record_id]


func _on_interrogation_finished(outcome: StringName, talk: Interrogation, record_id: int) -> void:
	interrogated[_talk_key(talk.suspect_id, record_id)] = {"outcome": String(outcome), "day": TimeWeather.day}
	var case_id: StringName = StringName(str(talk.suspect.get("case", "")))
	match outcome:
		Interrogation.OUTCOME_CONFESSION:
			StationOps.stats.add(&"confessions")
			if case_id != &"":
				board.add_points(case_id, StationData.i(talk.rules["confession_points"]) if StationData.b(talk.suspect.get("right_hand", false)) else StationData.i(talk.rules["coop_points"]))
			if record_id > 0:
				StationOps.booking.set_confessed(record_id)
		Interrogation.OUTCOME_COOPERATION, Interrogation.OUTCOME_DEAL:
			if case_id != &"":
				board.add_points(case_id, StationData.i(talk.rules["coop_points"]))
			_open_talk_lead(talk, record_id)
	if outcome != Interrogation.OUTCOME_LAWYER and str(talk.suspect.get("lead_spot", "")) != "":
		open_lead(StringName(str(talk.suspect["lead_spot"])), str(talk.suspect["lead_key"]))
	interrogation_finished.emit(talk.suspect_id, outcome)


## A man from the street gives a hot spot of his district.
func _open_talk_lead(talk: Interrogation, record_id: int) -> void:
	if str(talk.suspect.get("lead_spot", "")) != "" or record_id <= 0:
		return
	for spot_id: StringName in StationOps.city.get_active_spots(StationData.i(StationOps.booking.get_record(record_id)["district"])):
		if not StationOps.city.known_spots.has(spot_id):
			open_lead(spot_id, str(talk.suspect.get("lead_key", "")))
			return


# --- witnesses ------------------------------------------------------------------------------------

## Opens a talk with a passer-by (see WitnessTalk.create for [param scene]).
func request_witness_talk(district: int, seed_value: int, scene: Dictionary = {}, gang_near: bool = false, force_talk: bool = false) -> WitnessTalk:
	var talk: WitnessTalk = WitnessTalk.create(district, seed_value, scene, gang_near, force_talk)
	witness_requested.emit(talk)
	return talk


## The talk is over: a useful one becomes a testimony, a frightened man a meeting.
func finish_witness_talk(talk: WitnessTalk) -> String:
	if talk.scared and not talk.asked.is_empty():
		meetings.append({"place": str(talk.meet_place["name_key"]), "location": str(talk.meet_place["location"]), "at_h": talk.meet_h, "until_h": talk.meet_h + 3.0,
			"district": talk.district, "seed": talk.look_seed, "facts": talk.facts.duplicate()})
		return ""
	if talk.get_points() <= 0:
		return ""
	return add_evidence(&"testimony", {"district": talk.district, "points": talk.get_points(), "quality": talk.get_quality(), "place_key": CrimeSystem.get_district_name_key(talk.district),
		"text_key": str(talk.facts.get("color", ""))})


# --- spies ----------------------------------------------------------------------------------------

func _on_spy_task_done(spy_id: StringName, task_id: StringName, success: bool) -> void:
	var name_key: String = str(spies.get_info(spy_id)["name_key"])
	var district: int = StationData.i(spies.get_info(spy_id)["district"])
	if not success:
		StationOps.inbox.post(&"gavriel", "MSG_SPY_TASK", "MSG_SPY_TASK_NOTHING", {"spy_key": name_key})
		return
	match task_id:
		&"photo_cars":
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.randomize()
			var plate: String = PlateLookup.make_plate(rng)
			CameraSystem.add_wanted_plate(plate)
			add_evidence(&"spy_photo", {"district": district, "plate": plate, "finder_key": name_key, "place_key": str(spies.get_info(spy_id)["where_key"])})
		&"observe", &"rumours", &"find_place":
			for spot_id: StringName in StationOps.city.get_active_spots(district):
				if not StationOps.city.known_spots.has(spot_id):
					open_lead(spot_id, "LEAD_FROM_SPY")
					break
	StationOps.inbox.post(&"gavriel", "MSG_SPY_TASK", "MSG_SPY_TASK_" + String(task_id).to_upper(), {"spy_key": name_key})


func _on_spy_report(lines: Array) -> void:
	for row: Variant in lines:
		var line: Dictionary = row
		if str(line["spot"]) != "":
			StationOps.city.reveal_spot(StringName(str(line["spot"])))
		match str(line["kind"]):
			"car":
				CameraSystem.add_wanted_plate(str(line["plate"]))
				_mark_car(line)
			"photo":
				CameraSystem.add_wanted_plate(str(line["plate"]))
				_mark_car(line)
				add_evidence(&"spy_photo", {"district": StationData.i(line["district"]), "plate": str(line["plate"]), "finder_key": str((line["args"] as Dictionary)["spy_key"])})
			"evidence":
				add_evidence(&"document", {"district": StationData.i(line["district"]), "finder_key": str((line["args"] as Dictionary)["spy_key"])})
	StationOps.inbox.post(&"gavriel", "MSG_SPY_REPORT", "MSG_SPY_REPORT_BODY", {}, lines)


func _mark_car(line: Dictionary) -> void:
	var at: Vector3 = StationOps.city.get_spot_position(StringName(str(line["spot"]))) if str(line["spot"]) != "" else Vector3.ZERO
	var hours: float = StationData.f(StationData.read(SpyNetwork.DATA_PATH)["plate_mark_minutes"]) * 60.0 / Constants.REAL_SECONDS_PER_GAME_HOUR
	spies.marked_cars.append({"plate": str(line["plate"]), "until_h": StationData.now_hours() + hours, "x": at.x, "z": at.z})


# --- clock and missions ---------------------------------------------------------------------------

func _on_hour_changed(hour: int) -> void:
	tick()
	if hour == REPORT_HOUR:
		spies.make_report(TimeWeather.day)


func _on_mission_completed(mission_id: StringName) -> void:
	var def_id: StringName = evidence.get_story_evidence(mission_id)
	if def_id != &"":
		evidence.add(def_id)
	spies.check_missions()
	board.check_new_cards()
	for case_id: StringName in CaseBoard.CASES:
		board.refresh_strength(case_id)


## Brings the story evidence of missions that were completed before this system existed (old saves).
func sync_with_missions() -> void:
	_quiet = true
	for mission_id: StringName in MissionManager.completed_missions:
		var def_id: StringName = evidence.get_story_evidence(mission_id)
		if def_id != &"" and not evidence.has(String(def_id)):
			evidence.add(def_id)
	_quiet = false
	spies.check_missions()
	board.check_new_cards()


# --- save ------------------------------------------------------------------------------------------

func get_save_state() -> Dictionary:
	return {
		"state_version": STATE_VERSION, "evidence": evidence.get_state(), "lab": lab.get_state(), "board": board.get_state(), "spies": spies.get_state(),
		"informant": informant.get_state(), "plates": plates.get_state(), "interrogated": interrogated.duplicate(true), "meetings": meetings.duplicate(true),
	}


func apply_save_state(state: Dictionary) -> void:
	evidence.apply_state(StationData.dict(state.get("evidence", {})))
	lab.apply_state(StationData.dict(state.get("lab", {})))
	board.apply_state(StationData.dict(state.get("board", {})))
	spies.apply_state(StationData.dict(state.get("spies", {})))
	informant.apply_state(StationData.dict(state.get("informant", {})))
	plates.apply_state(StationData.dict(state.get("plates", {})))
	interrogated = StationData.dict(state.get("interrogated", {})).duplicate(true)
	meetings.clear()
	for row: Variant in StationData.list(state.get("meetings", [])):
		meetings.append(StationData.dict(row).duplicate(true))
	state_loaded.emit()

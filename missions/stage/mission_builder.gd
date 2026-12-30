class_name MissionBuilder
extends RefCounted
## Fluent builder of a mission's data (MissionScript.define). Texts come from keys by convention, so a mission file
## holds no Hebrew: PREFIX = MISSION_1_4 / MISSION_S_SOUTH_2 / MISSION_SPY_3 / MISSION_P_RAFI_1, then _TITLE, _PLACE,
## _TIME, _WEATHER, _SOURCE, _SUSPECTS, _GEAR, _TEAM, _NOTE, _UNLOCK, _OBJ_<ID>, _OPT_<ID>, _HINT_<STEP>,
## _CHOICE_<STEP> and _CHOICE_<STEP>_<ANSWER>. See docs/build/MISSIONS.md.

const NUMBER_FORMAT: String = "%d.%d"
## Default clear time used for the time bonus when par() is not called: seconds per step.
const PAR_PER_STEP_S: float = 75.0

var data: MissionData = MissionData.new()
## Text key prefix, for example MISSION_1_2.
var prefix: String = ""
## Dialogue id prefix, for example m12 (dialogue m12_shaul).
var short_id: String = ""
var _has_intro: bool = true
var _has_outro: bool = true

var _drafts: Array[StepDraft] = []
var _script: MissionScript = null
var _unlock_next: bool = true
var _has_window: bool = false


func _init(mission_id: StringName, script: MissionScript) -> void:
	_script = script
	data.id = mission_id
	prefix = prefix_of(mission_id)
	short_id = short_of(mission_id)
	data.script_path = MissionCatalog.SCRIPT_DIR + String(mission_id) + MissionCatalog.SCRIPT_EXT
	data.title_key = prefix + "_TITLE"
	data.place_key = prefix + "_PLACE"
	data.time_key = prefix + "_TIME"
	data.weather_key = prefix + "_WEATHER"
	data.source_key = prefix + "_SOURCE"
	data.suspects_key = prefix + "_SUSPECTS"
	data.gear_key = prefix + "_GEAR"
	data.team_key = prefix + "_TEAM"
	data.dispatcher_note_key = prefix + "_NOTE"
	data.unlock_text_key = prefix + "_UNLOCK"
	_apply_id_defaults()


## MISSION_1_2 for m_1_2, MISSION_S_SOUTH_1 for s_south_1.
static func prefix_of(mission_id: StringName) -> String:
	var text: String = String(mission_id)
	return "MISSION_" + (text.trim_prefix("m_") if text.begins_with("m_") else text).to_upper()


## m12 for m_1_2, m110 for m_1_10, ssouth1 for s_south_1, spy1 for spy_1.
static func short_of(mission_id: StringName) -> String:
	return String(mission_id).replace("_", "")


func _apply_id_defaults() -> void:
	var info: Dictionary = MissionCatalog.parse_id(data.id)
	if info.is_empty():
		return
	data.order_in_chapter = info["order"]
	match info["kind"] as StringName:
		MissionCatalog.KIND_STORY:
			data.chapter = info["chapter"]
			data.number_text = NUMBER_FORMAT % [data.chapter, data.order_in_chapter]
			data.xp_source = &"story"
			data.offer = {"kind": MissionData.OFFER_PARTNER}
		MissionCatalog.KIND_SIDE:
			var district: int = MissionCatalog.DISTRICT_SLUGS.find(info["group"])
			data.xp_source = &"side"
			data.number_text = str(data.order_in_chapter)
			data.chapter = CHAPTER_OF_DISTRICT[district]
			data.offer = {"kind": MissionData.OFFER_RESIDENT}
			in_district(district)
			var rule: Dictionary = {"chapter": data.chapter}
			if data.order_in_chapter > MissionManager.SIDE_TRUST_40_COUNT:
				rule["trust"] = MissionManager.SIDE_TRUST_HIGH
			elif data.order_in_chapter > MissionManager.SIDE_FREE_COUNT:
				rule["trust"] = MissionManager.SIDE_TRUST_LOW
			data.opens_when = rule
		MissionCatalog.KIND_SPY:
			data.xp_source = &"spy"
			data.number_text = str(data.order_in_chapter)
			data.offer = {"kind": MissionData.OFFER_SPY}
			data.counts_civilians = false
			hours(8.0, 19.0)
		MissionCatalog.KIND_PARTNER:
			data.xp_source = &"partner"
			data.number_text = str(data.order_in_chapter)
			data.offer = {"kind": MissionData.OFFER_BADGE, "who": StringName(str(info["group"]))}


## Chapter in which the side missions of each district open (partC 7).
const CHAPTER_OF_DISTRICT: Array[int] = [1, 1, 2, 3, 4, 4, 5]


# --- The file ----------------------------------------------------------------------------------------------------

## District index (MissionScript.SOUTH, MARKET, INDUSTRIAL, HARBOR, DOWNTOWN, HILL, OUTSKIRTS).
func in_district(district: int) -> MissionBuilder:
	data.district = district
	data.district_key = CrimeSystem.get_district_name_key(district)
	return self


## Fixed XP and the base money of the station fund (partC table of the mission).
func reward(xp: int, station_money: int) -> MissionBuilder:
	data.xp_reward = xp
	data.station_reward = station_money
	return self


## Trust added in the district.
func trust(points: int) -> MissionBuilder:
	data.trust_reward = points
	return self


## Crime change of the district when it ends (negative = less crime). Leave it out for story missions: CrimeSystem
## already spreads the chapter's fall over them.
func crime(change: float, event_id: StringName = &"story_mission") -> MissionBuilder:
	data.crime_change = change
	data.crime_event_id = event_id
	return self


## The mission has an arrest: a clean one doubles the money.
func arrest() -> MissionBuilder:
	data.has_arrest = true
	return self


## Any hour.
func any_time() -> MissionBuilder:
	data.time_window = &"any"
	_has_window = true
	return self


## Only 05:00-20:00.
func day() -> MissionBuilder:
	data.time_window = &"day"
	_has_window = true
	return self


## Only 20:00-05:00.
func night() -> MissionBuilder:
	data.time_window = &"night"
	_has_window = true
	return self


## Only between two hours (may pass midnight: hours(22, 4)).
func hours(from_hour: float, to_hour: float) -> MissionBuilder:
	data.time_window = &"hours"
	data.hour_from = from_hour
	data.hour_to = to_hour
	_has_window = true
	return self


## Only on one weekday (MissionSchedule.SUNDAY .. SATURDAY).
func on_weekday(weekday: int) -> MissionBuilder:
	data.weekday = weekday
	return self


## Runs the clock to this hour when the mission starts (a story mission that must open at dusk).
func starts_at(hour: float) -> MissionBuilder:
	data.start_hour = hour
	return self


## Weather when it starts: &"clear", &"rain", &"fog" or &"storm".
func weather(weather_id: StringName) -> MissionBuilder:
	data.weather = weather_id
	return self


## Rank (and XP) gate; while it is closed Rafi says the line. The five boss missions are gated by the rank table.
func needs_rank(rank: int, xp: int = 0) -> MissionBuilder:
	data.min_rank = rank
	data.min_xp = xp
	return self


## "Let's rest until tomorrow": the next mission waits for the morning.
func rest_after() -> MissionBuilder:
	data.rest_after = true
	return self


## Time for the full time bonus, in seconds of play.
func par(seconds: float) -> MissionBuilder:
	data.par_time_s = seconds
	return self


## The boss who falls here (&"snake", &"baron", &"captain", &"fox", &"shadow"): bounty, and the crime floor of his districts is gone.
func boss(boss_id: StringName) -> MissionBuilder:
	data.boss_id = boss_id
	return self


## A piece of evidence for a boss's case (partE 5.5), given at the end; with a bonus id only when it was done.
func evidence(evidence_id: StringName, boss_id: StringName, points: int, bonus_id: StringName = &"") -> MissionBuilder:
	data.evidence.append({"id": evidence_id, "boss": boss_id, "points": points,
		"objective": StringName("opt_" + String(bonus_id)) if bonus_id != &"" else &""})
	return self


## GameState flags set to true at the end.
func gives(flags: Array[StringName]) -> MissionBuilder:
	data.unlock_flags.append_array(flags)
	return self


## Missions that must be done before this one (story missions need the one before by themselves).
func needs(missions: Array[StringName]) -> MissionBuilder:
	data.requires.append_array(missions)
	return self


## Missions opened at the end, on top of the next story mission.
func opens(missions: Array[StringName]) -> MissionBuilder:
	for id: StringName in missions:
		if not data.unlock_missions.has(id):
			data.unlock_missions.append(id)
	return self


## Does not open the next story mission (very rare).
func opens_nothing() -> MissionBuilder:
	_unlock_next = false
	return self


## Cameras the mission gives for free.
func cameras(ids: Array[StringName]) -> MissionBuilder:
	data.cameras_granted.append_array(ids)
	return self


## Landmarks (enterable buildings) the mission plays in: they are built when it starts and stay until it ends.
func landmarks(ids: Array[StringName]) -> MissionBuilder:
	data.landmarks = ids
	return self


## Side / spy / partner missions: opens once this mission is done (instead of the chapter rule).
func opens_after(mission_id: StringName) -> MissionBuilder:
	data.opens_when = {"after": [mission_id]}
	return self


## Side / spy / partner missions: needs this much trust in the district.
func opens_with_trust(trust_points: float) -> MissionBuilder:
	data.opens_when["trust"] = trust_points
	return self


## Side / spy / partner missions: needs a story flag.
func opens_with_flag(flag: StringName) -> MissionBuilder:
	data.opens_when["flag"] = flag
	return self


## No traffic, no suspects: the score has no "no civilian was hurt" line.
func peaceful() -> MissionBuilder:
	data.counts_civilians = false
	return self


## Dispatcher's dialogue when it starts / when it is over (default: <short>_intro and <short>_outro when they exist).
func intro(dialogue_id: StringName) -> MissionBuilder:
	data.intro_dialogue = dialogue_id
	return self


## No automatic <short>_intro on the radio (the mission opens with a cut-scene that plays the lines itself).
func no_intro() -> MissionBuilder:
	_has_intro = false
	return self


## The closing line on the radio, when it is not <short>_outro.
func outro(dialogue_id: StringName) -> MissionBuilder:
	data.outro_dialogue = dialogue_id
	return self


## No closing line although <short>_outro exists (a step says it, or one of two versions).
func no_outro() -> MissionBuilder:
	_has_outro = false
	return self


# --- How the player gets it ----------------------------------------------------------------------------------------

## Rafi (or Meir) tells about it; the gold star stands at the station (default of story missions).
func offered_by_partner(who: StringName = &"rafi") -> MissionBuilder:
	data.offer = {"kind": MissionData.OFFER_PARTNER, "who": who}
	return self


## A resident with a white exclamation mark. who = character id, place = a name of places() or a location id,
## dialogue = what he says before the file opens (default <short>_offer when it exists).
func offered_by_resident(who: StringName, place: StringName, dialogue_id: StringName = &"") -> MissionBuilder:
	data.offer = {"kind": MissionData.OFFER_RESIDENT, "who": who, "place": place, "dialogue": dialogue_id}
	return self


## A note on the station board.
func offered_by_note(dialogue_id: StringName = &"") -> MissionBuilder:
	data.offer = {"kind": MissionData.OFFER_NOTE, "dialogue": dialogue_id}
	return self


## The phone rings (who = the caller).
func offered_by_phone(who: StringName, dialogue_id: StringName = &"") -> MissionBuilder:
	data.offer = {"kind": MissionData.OFFER_PHONE, "who": who, "dialogue": dialogue_id}
	return self


## Shalom saw it on a camera.
func offered_by_camera(camera_id: StringName, dialogue_id: StringName = &"") -> MissionBuilder:
	data.offer = {"kind": MissionData.OFFER_CAMERA, "camera": camera_id, "who": &"dispatch", "dialogue": dialogue_id}
	return self


## One of the little spies waits there (orange basketball, only by day).
func offered_by_spy(who: StringName, place: StringName, dialogue_id: StringName = &"") -> MissionBuilder:
	data.offer = {"kind": MissionData.OFFER_SPY, "who": who, "place": place, "dialogue": dialogue_id}
	return self


## A partner's own mission (his badge on the map).
func offered_by_badge(who: StringName, dialogue_id: StringName = &"") -> MissionBuilder:
	data.offer = {"kind": MissionData.OFFER_BADGE, "who": who, "dialogue": dialogue_id}
	return self


# --- Objectives ----------------------------------------------------------------------------------------------------

## A mandatory objective (square). Text key PREFIX_OBJ_<ID>.
func goal(goal_id: StringName) -> MissionBuilder:
	var objective: MissionObjective = MissionObjective.new()
	objective.id = StringName("obj_" + String(goal_id))
	objective.text_key = "%s_OBJ_%s" % [prefix, String(goal_id).to_upper()]
	data.objectives.append(objective)
	return self


## An optional objective (circle, +100). Text key PREFIX_OPT_<ID>. Follow it with done_when() or kept_unless().
## Without either, a step finishes it with completes() / fast().
func bonus(bonus_id: StringName, points: int = 100) -> MissionBuilder:
	var objective: MissionObjective = MissionObjective.new()
	objective.id = StringName("opt_" + String(bonus_id))
	objective.text_key = "%s_OPT_%s" % [prefix, String(bonus_id).to_upper()]
	objective.mandatory = false
	objective.score_points = points
	data.objectives.append(objective)
	return self


## The last bonus is done when this event came for count different subjects (ids that start with subject_prefix).
func done_when(event_id: StringName, subject_prefix: String = "", count: int = 1) -> MissionBuilder:
	var objective: MissionObjective = data.objectives[-1]
	objective.complete_event = event_id
	objective.subject_prefix = subject_prefix
	objective.count = count
	return self


## The last bonus is kept unless this event comes (with done_when(): the event ends the chance).
func kept_unless(event_id: StringName) -> MissionBuilder:
	data.objectives[-1].fail_event = event_id
	return self


## The last bonus shows only once it makes progress.
func hidden() -> MissionBuilder:
	data.objectives[-1].hidden = true
	return self


# --- Steps -----------------------------------------------------------------------------------------------------------

## Starts the next step. Choose its type on the returned draft: b.step(&"roof").go_to(&"roof").goal(&"roof").
func step(step_id: StringName) -> StepDraft:
	var draft: StepDraft = StepDraft.new(step_id, prefix, short_id)
	for other: StepDraft in _drafts:
		if other.step.id == step_id:
			push_error("%s: step %s exists twice" % [data.id, step_id])
	_drafts.append(draft)
	return draft


## Ends define(): returns the finished data.
func done() -> MissionData:
	for draft: StepDraft in _drafts:
		data.steps.append(draft.finish())
	for entry: MissionPlace in _collect_places():
		data.places[entry.id] = entry
	var db: DialogueDB = RadioSystem.dialogue_db
	if db != null:
		if _has_intro and data.intro_dialogue == &"" and db.has_dialogue(StringName(short_id + "_intro")):
			data.intro_dialogue = StringName(short_id + "_intro")
		if _has_outro and data.outro_dialogue == &"" and db.has_dialogue(StringName(short_id + "_outro")):
			data.outro_dialogue = StringName(short_id + "_outro")
		if StringName(str(data.offer.get("dialogue", ""))) == &"" and db.has_dialogue(StringName(short_id + "_offer")):
			data.offer["dialogue"] = StringName(short_id + "_offer")
	if data.xp_source == &"story":
		if data.requires.is_empty() and data.id != &"m_0_1":
			var before: StringName = previous_story_id(data.id)
			if before != &"":
				data.requires.append(before)
		var next: StringName = MissionCatalog.next_story_id(data.id)
		if _unlock_next and next != &"" and not data.unlock_missions.has(next):
			data.unlock_missions.push_front(next)
	if data.par_time_s <= 0.0:
		data.par_time_s = PAR_PER_STEP_S * float(data.steps.size())
	return data


func _collect_places() -> Array[MissionPlace]:
	var result: Array[MissionPlace] = []
	var table: Dictionary = _script.places()
	for place_id: Variant in table.keys():
		var place: MissionPlace = table[place_id] as MissionPlace
		if place == null:
			push_error("%s: places()[%s] is not at(...) or pos(...)" % [data.id, place_id])
			continue
		place.id = StringName(str(place_id))
		result.append(place)
	return result


## The story mission before this one (&"" for 0.1).
static func previous_story_id(mission_id: StringName) -> StringName:
	var info: Dictionary = MissionCatalog.parse_id(mission_id)
	if info.is_empty():
		return &""
	var order: int = int(info["order"]) - 1
	var chapter: int = info["chapter"]
	if order >= 1:
		return StringName("m_%d_%d" % [chapter, order])
	return MissionCatalog.chapter_opener(chapter)

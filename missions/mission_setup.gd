class_name MissionSetup
extends RefCounted
## Brings the game to the point where a mission may start (play tests, tools, the debug menu): a fresh game, everything
## before it done with its flags, cameras, bosses and evidence, enough rank and money, the day and hour that fit.

const STATION_MONEY: int = 60000
const START_DAY: int = 1
const START_HOUR: float = 10.0


## Every system back to a new game.
static func reset_all() -> void:
	MissionManager.reset()
	RadioSystem.reset()
	GameState.flags.clear()
	CrimeSystem.reset_state()
	EconomySystem.reset_state()
	RankSystem.reset_state()
	CameraSystem.reset_state()
	TimeWeather.apply_state({"minute_of_day": int(START_HOUR * 60.0), "day": START_DAY})
	TimeWeather.set_rain(false)
	TimeWeather.set_fog(false)


## Everything before mission_id is done and it can start now. False when there is no such mission.
static func prepare(mission_id: StringName) -> bool:
	reset_all()
	var data: MissionData = MissionManager.load_mission(mission_id)
	if data == null:
		return false
	var info: Dictionary = MissionCatalog.parse_id(mission_id)
	var last: StringName = MissionBuilder.previous_story_id(mission_id)
	if not info.is_empty() and info["kind"] != MissionCatalog.KIND_STORY:
		last = MissionCatalog.chapter_opener(maxi(int(data.opens_when.get("chapter", data.chapter)), 1))
	for story_id: StringName in MissionManager.get_mission_ids():
		if last == &"" or story_id == mission_id or MissionCatalog.is_before(last, story_id):
			break
		complete(story_id)
	var needed: Array[StringName] = data.requires.duplicate()
	for item: Variant in data.opens_when.get("after", []):
		needed.append(StringName(str(item)))
	for other_id: StringName in needed:
		complete(other_id)
	var flag: StringName = StringName(str(data.opens_when.get("flag", "")))
	if flag != &"":
		GameState.set_flag(flag, true)
	if float(data.opens_when.get("trust", 0.0)) > CrimeSystem.get_trust(data.district):
		CrimeSystem.change_trust(data.district, float(data.opens_when["trust"]) - CrimeSystem.get_trust(data.district))
	_raise_rank(maxi(MissionManager.get_required_rank(mission_id), _rank_of_xp()), data.min_xp)
	EconomySystem.station_funds = maxi(EconomySystem.station_funds, STATION_MONEY if data.chapter > 0 else 5000)
	if not MissionManager.available_missions.has(mission_id):
		MissionManager.available_missions.append(mission_id)
	if data.start_hour < 0.0:
		MissionManager.wait_until_open(mission_id)
	return true


## Marks one mission as done, with what it gives.
static func complete(mission_id: StringName) -> void:
	if MissionManager.is_completed(mission_id):
		return
	var data: MissionData = MissionManager.load_mission(mission_id)
	MissionManager.completed_missions.append(mission_id)
	MissionManager.available_missions.erase(mission_id)
	if data == null:
		return
	for flag: StringName in data.unlock_flags:
		GameState.set_flag(flag, true)
	for item: Dictionary in data.evidence:
		MissionManager.add_evidence(item["id"] as StringName, item.get("boss", &"") as StringName, int(item.get("points", 0)))
	if not data.cameras_granted.is_empty():
		CameraSystem.grant_cameras(data.cameras_granted)
	if data.boss_id != &"":
		CrimeSystem.arrest_boss(data.boss_id)
	RankSystem.xp += data.xp_reward


static func _rank_of_xp() -> int:
	return RankSystem.compute_rank_for_xp(RankSystem.xp, true)


static func _raise_rank(rank: int, xp: int) -> void:
	var state: Dictionary = RankSystem.get_save_state()
	state["rank"] = clampi(rank, 1, RankSystem.get_max_rank())
	state["xp"] = maxi(maxi(RankSystem.xp, xp), RankSystem.get_xp_required(rank))
	RankSystem.apply_save_state(state)

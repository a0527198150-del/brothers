class_name MissionData
extends Resource
## A story / side / spy / partner mission as data (partG, partC). Built by the mission's script
## (res://missions/story/<id>.gd, MissionScript.define) or, as a fallback, loaded from res://data/missions/<id>.tres.

@export var id: StringName = &""
## Number as shown on the file ("0.1"), Latin digits.
@export var number_text: String = ""
@export var title_key: String = ""
@export var chapter: int = 0
## Order inside the chapter (1-based).
@export var order_in_chapter: int = 1
## Missions that must be finished first.
@export var requires: Array[StringName] = []
## District index (0 = the southern quarter).
@export var district: int = 0
## Briefing card texts (strings.csv keys): district, place, time / weather, source, suspects, gear, team,
## dispatcher note, unlock line.
@export var district_key: String = ""
@export var place_key: String = ""
@export var time_key: String = ""
@export var weather_key: String = ""
@export var source_key: String = ""
@export var suspects_key: String = ""
@export var gear_key: String = ""
@export var team_key: String = ""
@export var dispatcher_note_key: String = ""
@export var unlock_text_key: String = ""
## &"any", &"day" (05:00-20:00), &"night" (20:00-05:00) or &"hours" (hour_from .. hour_to, may pass midnight).
@export var time_window: StringName = &"any"
@export var hour_from: float = 0.0
@export var hour_to: float = 24.0
## Weekday the mission can start on (0 = Sunday .. 6 = Saturday, MissionSchedule); -1 = any day.
@export var weekday: int = -1
## Clock and weather set when the mission starts (-1 / &"" = leave them): hour 0-24; clear, rain, fog, storm.
@export var start_hour: float = -1.0
@export var weather: StringName = &""
@export var objectives: Array[MissionObjective] = []
@export var steps: Array[MissionStep] = []
## Fixed XP (partD table; the grade never changes it).
## RankSystem.add_xp source: &"story", &"side", &"spy", &"partner" (mission XP is never multiplied).
@export var xp_source: StringName = &"story"
## Script that made this data ("" = a .tres mission without a stage script).
@export var script_path: String = ""
## Crime change of the district when the mission ends (partA: story mission -5..-12; 0 = none). [proposal]
@export var crime_change: float = 0.0
## CrimeSystem.apply_event id used with crime_change.
@export var crime_event_id: StringName = &"story_mission"
@export var xp_reward: int = 0
## Base money for the station fund (× grade multiplier, × clean_money_mult on a clean arrest).
@export var station_reward: int = 0
@export var clean_money_mult: float = 2.0
## True if the mission has an arrest (the clean-arrest multiplier only applies then).
@export var has_arrest: bool = false
## Trust added in the district on completion (partC 1.2: +10).
@export var trust_reward: int = 0
## Missions opened on completion.
@export var unlock_missions: Array[StringName] = []
## GameState flags set to true on completion (open world, dispatch calls, monitor corner, spy reports...).
@export var unlock_flags: Array[StringName] = []
## Cameras the mission gives for free (canon §1).
@export var cameras_granted: Array[StringName] = []
## Landmarks that must stand while the mission runs, however far the player is.
@export var landmarks: Array[StringName] = []
## Dialogues before the first step (dispatcher briefing) and after the last.
@export var intro_dialogue: StringName = &""
@export var outro_dialogue: StringName = &""

## Rank / XP gate before the mission (partD "soft gate"); 0 = the RankSystem table decides.
@export var min_rank: int = 0
@export var min_xp: int = 0
## "Let's rest until tomorrow" (partC 6.4): the missions this one opens wait for the next morning.
@export var rest_after: bool = false
## When a side / spy / partner mission opens: { "after": Array[StringName], "chapter": int, "trust": float,
## "flag": StringName } (missing keys = no condition).
@export var opens_when: Dictionary = {}
## How the player gets the mission: { "kind": MissionData.OFFER_*, "place": StringName, "who": StringName,
## "dialogue": StringName }.
@export var offer: Dictionary = {}
## Places of the mission: name -> { "locations": Array[StringName], "offset": Vector3, "yaw": float }.
@export var places: Dictionary = {}
## Finishing at or under this time gives the whole time bonus (partE 8.1: up to +150); 0 = no time bonus.
@export var par_time_s: float = 0.0
## Boss arrested by this mission (bounty, crime floor), &"" = none.
@export var boss_id: StringName = &""
## Evidence for the case files: [{ "id": StringName, "boss": StringName, "points": int, "objective": StringName }].
@export var evidence: Array[Dictionary] = []
## Danger in this mission (suspects, traffic): "no civilian was hurt" counts in the score (+150).
@export var counts_civilians: bool = true

const OFFER_NONE: StringName = &"none"
## Rafi tells about it (story missions) and the gold star shows its briefing place.
const OFFER_PARTNER: StringName = &"partner"
## A resident with a white exclamation mark over his head.
const OFFER_RESIDENT: StringName = &"resident"
## A note on the board in the station.
const OFFER_NOTE: StringName = &"note"
## A phone call.
const OFFER_PHONE: StringName = &"phone"
## Shalom saw something on a camera (falls back to a dispatch tip when the camera is not installed).
const OFFER_CAMERA: StringName = &"camera"
## One of the little spies: an orange basketball.
const OFFER_SPY: StringName = &"spy"
## A partner's own mission: his badge on the map.
const OFFER_BADGE: StringName = &"badge"
## Starts by itself (right after another mission).
const OFFER_AUTO: StringName = &"auto"


## Mandatory objectives in order.
func get_mandatory_objectives() -> Array[MissionObjective]:
	var result: Array[MissionObjective] = []
	for objective: MissionObjective in objectives:
		if objective.mandatory:
			result.append(objective)
	return result


## Optional objectives in order.
func get_optional_objectives() -> Array[MissionObjective]:
	var result: Array[MissionObjective] = []
	for objective: MissionObjective in objectives:
		if not objective.mandatory:
			result.append(objective)
	return result


## Objective by id, null if missing.
func get_objective(objective_id: StringName) -> MissionObjective:
	for objective: MissionObjective in objectives:
		if objective.id == objective_id:
			return objective
	return null


## Index of a step by id, -1 when there is none.
func find_step(step_id: StringName) -> int:
	for i: int in steps.size():
		if steps[i].id == step_id:
			return i
	return -1

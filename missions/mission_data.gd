class_name MissionData
extends Resource
## A story / side mission as data (partG, partC).
## Files: res://data/missions/<id>.tres, built by res://missions/tools/build_mission_data.gd.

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
## &"any", &"day" or &"night" (partC).
@export var time_window: StringName = &"any"
@export var objectives: Array[MissionObjective] = []
@export var steps: Array[MissionStep] = []
## Fixed XP (partD table; the grade never changes it).
## RankSystem.add_xp source: &"story", &"side", &"spy", &"partner" (mission XP is never multiplied).
@export var xp_source: StringName = &"story"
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
## Dialogues before the first step (dispatcher briefing) and after the last.
@export var intro_dialogue: StringName = &""
@export var outro_dialogue: StringName = &""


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

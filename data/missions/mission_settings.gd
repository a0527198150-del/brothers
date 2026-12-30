class_name MissionSettings
extends Resource
## Mission numbers (partE 8.1, partC, canon §3). Edit mission_settings.tres, not code.

## Base score of a finished mission.
@export var base_score: int = 1000
## Grade thresholds, high to low: excellent, very good, good (below the last = pass).
@export var grade_thresholds: Array[int] = [1400, 1150, 900]
## Grade ids, same order plus the last one for "pass".
@export var grade_ids: Array[StringName] = [&"excellent", &"very_good", &"good", &"pass"]
## Money multiplier of each grade (×1.25, ×1.1, ×1, ×0.9).
@export var grade_money_mult: Array[float] = [1.25, 1.1, 1.0, 0.9]
## Trust bonus of each grade in the mission district (partC: excellent +5, very good +3).
@export var grade_trust_bonus: Array[int] = [5, 3, 0, 0]
## Points lost when a suspect escapes (partE 8.1: −100).
@export var escape_penalty: int = -100
## Seconds between two proximity checks (go_to, escort).
@export var proximity_check_s: float = 0.2
## Missions open at a new game.
@export var start_missions: Array[StringName] = [&"m_0_1"]
## Story missions in order (the missions are res://missions/story/<id>.gd; ids of scripts are added by themselves).
@export var mission_order: Array[StringName] = [&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4", &"m_1_1", &"m_1_2", &"m_1_3"]

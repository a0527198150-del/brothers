class_name CrimeProgress
extends Resource
## How much crime a finished mission and a dispatch call remove (CLAUDE.md §7.3, partA: what lowers
## crime). One easy number per mission and per call type, plus a default for everything not listed.
## The numbers live in res://data/economy/crime_progress.tres. Positive = crime points removed.
## CrimeSystem clamps them to the partA ranges (story mission 5-12, side mission 3-6, dispatch call
## 1-3) and multiplies a clean dispatch call by 1.5. [proposal: the plan gives only the ranges]

## Crime removed by a story mission that is not listed in mission_drops.
@export var default_story_drop: float = 8.0
## Crime removed by a side / spy / partner mission that is not listed in mission_drops.
@export var default_side_drop: float = 4.0
## XP sources (MissionData.xp_source) that count as side missions.
@export var side_sources: Array[StringName] = [&"side", &"spy", &"partner"]
## Mission id -> crime removed by that mission (overrides the defaults).
@export var mission_drops: Dictionary = {}
## Crime removed by a dispatch call with at least one arrest, when its type is not in call_drops.
@export var default_call_drop: float = 2.0
## Call type id -> crime removed by that call (before the x1.5 of a clean call).
@export var call_drops: Dictionary = {}


## Crime removed by mission [param mission_id] whose XP source is [param xp_source] (positive).
func get_mission_drop(mission_id: StringName, xp_source: StringName) -> float:
	if mission_drops.has(mission_id):
		return absf(type_convert(mission_drops[mission_id], TYPE_FLOAT))
	if side_sources.has(xp_source):
		return absf(default_side_drop)
	return absf(default_story_drop)


## Crime removed by a dispatch call of type [param call_type_id] (positive, before the clean bonus).
func get_call_drop(call_type_id: StringName) -> float:
	if call_drops.has(call_type_id):
		return absf(type_convert(call_drops[call_type_id], TYPE_FLOAT))
	return absf(default_call_drop)

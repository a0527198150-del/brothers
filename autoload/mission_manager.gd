extends Node
## MissionManager (autoload, stub for stage 0): loads a mission, advances its steps, checks conditions
## and hands out rewards. Holds ids and indexes only, never world Nodes.
## Mission data will live in res://data/missions/ (one .tres per mission).

@warning_ignore_start("unused_signal")
signal mission_started(mission_id: StringName)
signal step_completed(mission_id: StringName, step_index: int)
signal mission_completed(mission_id: StringName)
signal mission_failed(mission_id: StringName, reason_key: String)
@warning_ignore_restore("unused_signal")

## Id of the running mission, or &"" when none is running.
var active_mission_id: StringName = &""
## Index of the current step inside the running mission.
var step_index: int = 0
## Ids of the missions the player has finished.
var completed_missions: Array[StringName] = []


## True while a mission is running.
func has_active_mission() -> bool:
	return active_mission_id != &""

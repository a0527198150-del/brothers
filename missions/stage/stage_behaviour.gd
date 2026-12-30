class_name StageBehaviour
extends RefCounted
## What somebody on stage does (missions/stage/behaviours/<name>.gd; picked by the methods of CastEntry). MissionStage
## makes one per actor and calls begin(), tick() every physics frame, on_event() for every mission event and end().
## Keep numbers in entry.params so a mission can change them.

var stage: MissionStage = null
var entry: CastEntry = null
## The actor (StagePerson, Suspect, Partner, StageDog, vehicle ...).
var actor: Node3D = null
## Set it when there is nothing more to do; tick() then stops.
var is_done: bool = false


## Once, when he stands on stage.
func begin() -> void:
	pass


func tick(_delta: float) -> void:
	pass


## Every event of MissionManager.report_event.
func on_event(_event_id: StringName, _subject_id: StringName) -> void:
	pass


## He leaves the stage.
func end() -> void:
	pass


## A new step started while he stays on stage.
func on_step(_step_id: StringName) -> void:
	pass


## Horizontal distance from the actor to a point.
func distance_to(point: Vector3) -> float:
	return Vector2(actor.global_position.x - point.x, actor.global_position.z - point.z).length()


## Position of the player (or of his car).
func player_position() -> Vector3:
	return stage.world.get_player_position()

class_name StageBehaviour
extends RefCounted
## What somebody on stage does (missions/stage/behaviours/<name>.gd; picked by the methods of CastEntry). MissionStage
## makes one per actor and calls begin(), tick() every physics frame, on_event() for every mission event and end().
## Keep numbers in entry.params so a mission can change them.

## A way is looked for again after so long (somebody parked in it).
const STEER_AGAIN_S: float = 4.0

var stage: MissionStage = null
var entry: CastEntry = null
## The actor (StagePerson, Suspect, Partner, StageDog, vehicle ...).
var actor: Node3D = null
## Set it when there is nothing more to do; tick() then stops.
var is_done: bool = false

var _steer_to: Vector3 = Vector3.INF
var _steer_s: float = 0.0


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


## Walks a suspect or a guard to a point (round walls and through doors: StageWays). Call it every think.
func steer(suspect: Suspect, point: Vector3, speed: float, delta: float) -> void:
	_steer_s -= delta
	if _steer_s <= 0.0 or not _steer_to.is_equal_approx(point) or suspect.steering.waypoints.is_empty():
		_steer_to = point
		_steer_s = STEER_AGAIN_S
		suspect.steering.set_goal(suspect, point)
	var velocity: Vector3 = suspect.steering.desired_velocity(suspect, speed, delta, [suspect.get_rid()])
	suspect.set_desired_velocity(velocity)
	if velocity.length() > 0.05:
		suspect.face(velocity)


## Horizontal distance from the actor to a point.
func distance_to(point: Vector3) -> float:
	return Vector2(actor.global_position.x - point.x, actor.global_position.z - point.z).length()


## Position of the player (or of his car).
func player_position() -> Vector3:
	return stage.world.get_player_position()

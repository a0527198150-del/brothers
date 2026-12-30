class_name ClimbBehaviour
extends StageBehaviour
## A climb (MissionScript.climb): E at the first place takes the player along the places to the last one (a fire escape,
## a ladder, a hole in a fence), E at the last one takes him back. Partners who follow come after him.
## Event "climbed" with its id at the top, "climbed_down" at the bottom.
## Example: climb(&"escape", [&"street", &"landing_1", &"landing_2", &"roof"])

const SPEED: float = 2.6
const SPEED_FAST: float = 4.2
const POINT_M: float = 0.06
const TOP_NEAR_M: float = 2.6
const TOP_AREA_M: float = 45.0

var _points: Array[Vector3] = []
var _bottom: Interactable = null
var _top: Interactable = null
## Way left while climbing.
var _way: Array[Vector3] = []
var _is_going_up: bool = true


func begin() -> void:
	for item: Variant in entry.params["path"] as Array:
		_points.append(stage.place_position(StringName(str(item))))
	_bottom = _make_point("Up", _points[0], "STAGE_PROMPT_CLIMB_UP")
	_top = _make_point("Down", _points[-1], "STAGE_PROMPT_CLIMB_DOWN")
	_bottom.interaction_completed.connect(func(_who: Node) -> void: _start(true))
	_top.interaction_completed.connect(func(_who: Node) -> void: _start(false))


func _make_point(point_name: String, at: Vector3, key: String) -> Interactable:
	var point: Interactable = Interactable.new()
	point.name = point_name
	point.kind = Interactable.KIND_DOOR
	point.prompt_key = str(entry.params.get("prompt", key)) if point_name == "Up" else key
	point.range_m = 2.0
	actor.add_child(point)
	point.global_position = at + Vector3.UP
	return point


func end() -> void:
	if not _way.is_empty():
		_finish()
	# The mission is over while he is still up there: nobody stays on a roof without a way down.
	if stage.is_ending() and _is_player_on_top():
		stage.world.player.global_position = _points[0] + Vector3.UP * 0.2
		stage.world.player.velocity = Vector3.ZERO
		stage.bring_partners(_points[0])


func _is_player_on_top() -> bool:
	var at: Vector3 = stage.world.player.global_position
	return _points[-1].y - _points[0].y > TOP_NEAR_M and absf(at.y - _points[-1].y) < TOP_NEAR_M and distance_to_player(_points[-1]) < TOP_AREA_M


func distance_to_player(point: Vector3) -> float:
	return Vector2(stage.world.player.global_position.x - point.x, stage.world.player.global_position.z - point.z).length()


## True while he climbs.
func is_climbing() -> bool:
	return not _way.is_empty()


## [bottom, top].
func get_ends() -> Array[Vector3]:
	return [_points[0], _points[-1]]


func _start(up: bool) -> void:
	if is_climbing():
		return
	_is_going_up = up
	_way = _points.duplicate()
	if not up:
		_way.reverse()
	var player: PlayerController = stage.world.player
	player.input_enabled = false
	player.set_crouching(false)
	player.set_physics_process(false)
	player.model.set_pose(HumanModel.Pose.STAND_WORK)
	_bottom.enabled = false
	_top.enabled = false


func tick(delta: float) -> void:
	if _way.is_empty():
		return
	var player: PlayerController = stage.world.player
	var to_point: Vector3 = _way[0] - player.global_position
	var step: float = (SPEED_FAST if Input.is_action_pressed(&"sprint") else SPEED) * delta
	var flat: Vector3 = Vector3(to_point.x, 0.0, to_point.z)
	if flat.length() > 0.1:
		player.set_facing_yaw(atan2(-flat.x, -flat.z))
	if to_point.length() <= maxf(step, POINT_M):
		player.global_position = _way[0]
		_way.remove_at(0)
		if _way.is_empty():
			_finish()
		return
	player.global_position += to_point.normalized() * step
	player.set_view(player.get_view_yaw(), player.get_view_pitch())


func _finish() -> void:
	_way.clear()
	var player: PlayerController = stage.world.player
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	player.input_enabled = not stage.is_input_locked()
	player.model.set_pose(HumanModel.Pose.LOCOMOTION)
	_bottom.enabled = true
	_top.enabled = true
	stage.bring_partners(player.global_position)
	stage.report(&"climbed" if _is_going_up else &"climbed_down", entry.id)

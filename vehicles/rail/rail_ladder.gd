class_name RailLadder
extends Interactable
## Ladder of a freight car: E at its foot climbs up, E at its top climbs down. The climb happens in the car's own
## frame, so it works while the train moves (catch it while it is slow).

const CLIMB_SPEED: float = 1.9
const TOP_RANGE_M: float = 1.3

var car: RailCar = null
var foot: Vector3 = Vector3.ZERO
var top: Vector3 = Vector3.ZERO
var face_yaw: float = 0.0
var _top_point: Interactable = null


func _ready() -> void:
	super._ready()
	kind = Interactable.KIND_USE
	prompt_key = "RAIL_PROMPT_LADDER_UP"
	range_m = RailCar.LADDER_RANGE_M
	position = foot + Vector3.UP * 0.4
	interaction_completed.connect(_on_used.bind(true))
	_top_point = Interactable.new()
	_top_point.name = "LadderTop"
	_top_point.kind = Interactable.KIND_USE
	_top_point.prompt_key = "RAIL_PROMPT_LADDER_DOWN"
	_top_point.range_m = TOP_RANGE_M
	_top_point.position = top - position
	_top_point.interaction_completed.connect(_on_used.bind(false))
	add_child(_top_point)


func _on_used(actor: Node, _up: bool) -> void:
	var person: Node3D = actor as Node3D
	if person == null:
		return
	# By where he stands, not by which point he pressed (both are close on low cars).
	var y: float = car.to_local(person.global_position).y
	climb(person, y < (foot.y + top.y) * 0.5)


## Sends [param person] up (or down) this ladder.
func climb(person: Node3D, up: bool) -> LadderClimb:
	var side: Vector3 = Vector3(foot.x - signf(foot.x) * 0.12, 0.0, foot.z)
	var path: PackedVector3Array = PackedVector3Array([foot, side + Vector3.UP * foot.y, Vector3(side.x, top.y, side.z), top])
	if not up:
		path.reverse()
	return LadderClimb.start(person, car, path, face_yaw, CLIMB_SPEED)

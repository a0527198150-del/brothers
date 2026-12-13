class_name BTCooldown
extends BTNode
## Decorator: after the child finishes (SUCCESS or FAILURE, see [member only_after_success]) it is
## not ticked again for [member cooldown_s] of blackboard time; meanwhile this node returns FAILURE.

var child: BTNode = null
## Seconds to wait after the child finished.
var cooldown_s: float = 1.0
## When true, only a SUCCESS starts the cooldown (a FAILURE may retry next tick).
var only_after_success: bool = false
var _ready_at: float = -INF


func _init(inner: BTNode = null, seconds: float = 1.0, node_name: String = "cooldown") -> void:
	super(node_name)
	child = inner
	cooldown_s = seconds


func get_children() -> Array[BTNode]:
	var list: Array[BTNode] = []
	if child != null:
		list.append(child)
	return list


## True while the cooldown blocks the child at blackboard time [param now].
func is_cooling(now: float) -> bool:
	return now < _ready_at


func _tick(bb: BTBlackboard, delta: float) -> Status:
	if child == null or is_cooling(bb.time):
		return Status.FAILURE
	var status: Status = child.tick(bb, delta)
	if status == Status.SUCCESS or (status == Status.FAILURE and not only_after_success):
		_ready_at = bb.time + cooldown_s
	return status

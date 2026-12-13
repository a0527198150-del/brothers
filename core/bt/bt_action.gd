class_name BTAction
extends BTNode
## Leaf: runs [member action] = func(bb: BTBlackboard, delta: float) -> int (a BTNode.Status).
## [member on_abort] (optional, func(bb) -> void) runs when a RUNNING action is aborted.

var action: Callable
var on_abort: Callable
var _bb: BTBlackboard = null


func _init(work: Callable = Callable(), node_name: String = "action", abort: Callable = Callable()) -> void:
	super(node_name)
	action = work
	on_abort = abort


func _tick(bb: BTBlackboard, delta: float) -> Status:
	_bb = bb
	if not action.is_valid():
		return Status.FAILURE
	var result: int = int(action.call(bb, delta))
	if result < Status.SUCCESS or result > Status.RUNNING:
		return Status.FAILURE
	return result as Status


func _on_reset() -> void:
	if on_abort.is_valid() and _bb != null:
		on_abort.call(_bb)

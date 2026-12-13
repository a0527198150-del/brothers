class_name BTCondition
extends BTNode
## Leaf: SUCCESS when [member predicate] returns true, else FAILURE.
## The predicate takes the blackboard: func(bb: BTBlackboard) -> bool.

var predicate: Callable


func _init(check: Callable = Callable(), node_name: String = "condition") -> void:
	super(node_name)
	predicate = check


func _tick(bb: BTBlackboard, _delta: float) -> Status:
	if not predicate.is_valid():
		return Status.FAILURE
	return Status.SUCCESS if bool(predicate.call(bb)) else Status.FAILURE

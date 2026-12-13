class_name BTInverter
extends BTNode
## Decorator: SUCCESS becomes FAILURE and the other way round; RUNNING stays RUNNING.

var child: BTNode = null


func _init(inner: BTNode = null, node_name: String = "not") -> void:
	super(node_name)
	child = inner


func get_children() -> Array[BTNode]:
	var list: Array[BTNode] = []
	if child != null:
		list.append(child)
	return list


func _tick(bb: BTBlackboard, delta: float) -> Status:
	if child == null:
		return Status.FAILURE
	match child.tick(bb, delta):
		Status.SUCCESS:
			return Status.FAILURE
		Status.FAILURE:
			return Status.SUCCESS
	return Status.RUNNING

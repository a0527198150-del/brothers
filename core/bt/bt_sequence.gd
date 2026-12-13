class_name BTSequence
extends BTComposite
## Runs children in order: fails on the first FAILURE, succeeds when all succeed.
## Memory sequence (default): remembers a RUNNING child and continues there on the next tick.
## Reactive ([member reactive] = true): starts from the first child every tick, so the conditions in
## front of a running action are checked again; when one of them fails the running action is aborted.

## True = re-check the earlier children (conditions) every tick.
var reactive: bool = false

var _index: int = 0


func _init(node_name: String = "", is_reactive: bool = false) -> void:
	super(node_name)
	reactive = is_reactive


func _tick(bb: BTBlackboard, delta: float) -> Status:
	var i: int = 0 if reactive else _index
	while i < children.size():
		var status: Status = children[i].tick(bb, delta)
		if status == Status.RUNNING:
			_abort_after(i)
			_index = i
			return Status.RUNNING
		if status == Status.FAILURE:
			_abort_after(i)
			_index = 0
			return Status.FAILURE
		i += 1
	_index = 0
	return Status.SUCCESS


func _abort_after(i: int) -> void:
	# A reactive sequence that stopped before the child that was running aborts that child.
	if reactive and _index > i and _index < children.size():
		children[_index].reset()


func _on_reset() -> void:
	_index = 0

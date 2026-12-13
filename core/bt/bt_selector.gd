class_name BTSelector
extends BTComposite
## Priority selector: tries children in order every tick and returns the first that does not fail.
## Reactive: a higher child that starts to succeed or run aborts (resets) the child that was running.

var _running_index: int = -1


func _tick(bb: BTBlackboard, delta: float) -> Status:
	for i: int in children.size():
		var status: Status = children[i].tick(bb, delta)
		if status == Status.FAILURE:
			continue
		if _running_index >= 0 and _running_index != i:
			children[_running_index].reset()
		_running_index = i if status == Status.RUNNING else -1
		return status
	if _running_index >= 0:
		children[_running_index].reset()
	_running_index = -1
	return Status.FAILURE


func _on_reset() -> void:
	_running_index = -1

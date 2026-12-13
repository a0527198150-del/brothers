class_name BTNode
extends RefCounted
## Base node of our small behaviour-tree library (Beehave could not be downloaded, so this replaces it).
## A tree is built in code from BTNode subclasses and ticked by a BTRunner with a BTBlackboard.
## Composites (BTSequence, BTSelector, BTUtilitySelector) hold children; decorators (BTInverter,
## BTCooldown) hold one child; leaves are BTCondition and BTAction (both wrap a Callable).

enum Status { SUCCESS, FAILURE, RUNNING }

## Name for debugging and tests (shown by BTRunner.get_running_path()).
var name: String = ""
## Status returned by the last tick.
var last_status: Status = Status.FAILURE
## True while this node returned RUNNING last time and was not reset since.
var running: bool = false


func _init(node_name: String = "") -> void:
	name = node_name


## Ticks this node: runs the node's own logic and keeps [member last_status] / [member running].
func tick(bb: BTBlackboard, delta: float) -> Status:
	var status: Status = _tick(bb, delta)
	last_status = status
	running = status == Status.RUNNING
	return status


## Aborts a running node (a higher-priority branch took over). Resets children too.
func reset() -> void:
	if running:
		running = false
		_on_reset()
	for child: BTNode in get_children():
		child.reset()


## Children of this node (empty for leaves).
func get_children() -> Array[BTNode]:
	return []


## Name of the deepest running node below (and including) this one, as "a/b/c".
func get_running_path() -> String:
	if not running:
		return ""
	for child: BTNode in get_children():
		var sub: String = child.get_running_path()
		if not sub.is_empty():
			return name + "/" + sub
	return name


## Override: the node's logic.
func _tick(_bb: BTBlackboard, _delta: float) -> Status:
	return Status.FAILURE


## Override: called once when a running node is aborted.
func _on_reset() -> void:
	pass

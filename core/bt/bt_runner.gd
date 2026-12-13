class_name BTRunner
extends RefCounted
## Owns a tree root and its blackboard. tick(delta) advances the blackboard clock and ticks the root.

var root: BTNode = null
var blackboard: BTBlackboard = BTBlackboard.new()
## Ticks done so far.
var tick_count: int = 0


func _init(tree_root: BTNode = null, bb: BTBlackboard = null) -> void:
	root = tree_root
	if bb != null:
		blackboard = bb


## Advances the clock by [param delta] and ticks the tree once. FAILURE when there is no root.
func tick(delta: float) -> BTNode.Status:
	blackboard.time += maxf(delta, 0.0)
	tick_count += 1
	if root == null:
		return BTNode.Status.FAILURE
	return root.tick(blackboard, delta)


## Aborts whatever runs (for example when the actor is despawned or forced into a new state).
func reset() -> void:
	if root != null:
		root.reset()


## Path of names of the running branch ("root/flee/run"), empty when nothing runs.
func get_running_path() -> String:
	return root.get_running_path() if root != null else ""

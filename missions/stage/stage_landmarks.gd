class_name StageLandmarks
extends RefCounted
## The enterable buildings as a mission sees them: keeps them built while the mission runs, flips their switches (doors,
## lights, sets) and takes that back when the mission fails, is left or goes back to a checkpoint. Works without them too
## (every call is then without effect). The manager is found by its group, so this file needs no landmark classes.

const GROUP: StringName = &"landmark_manager"
const DOOR: String = "door:"
const SET: String = "set:"

## Switches this mission flipped: "<landmark>|<key>" -> value now.
var _now: Dictionary = {}
## The same -> value before the mission.
var _before: Dictionary = {}
var _held: Array[StringName] = []
var _tree: SceneTree = null


func _init(tree: SceneTree) -> void:
	_tree = tree


func has(id: StringName) -> bool:
	var manager: Node = _manager()
	return manager != null and bool(manager.call(&"has_landmark", id))


## The built Landmark, null when it is unknown or still only a block in the distance.
func get_landmark(id: StringName) -> Node3D:
	return _manager().call(&"get_landmark", id) as Node3D if has(id) else null


## Builds them now and keeps them, however far the player goes.
func hold(ids: Array[StringName]) -> void:
	for id: StringName in ids:
		if has(id) and not _held.has(id):
			_manager().call(&"require", id, true)
			_held.append(id)


## The mission is over. A success keeps what was changed, anything else puts it back.
func release(success: bool) -> void:
	if not success:
		for slot: String in _before.keys():
			_apply(slot, _before[slot])
	_now.clear()
	_before.clear()
	for id: StringName in _held:
		if has(id):
			_manager().call(&"release", id)
	_held.clear()


## Flips a switch (Landmark.set_state).
func set_state(id: StringName, key: StringName, value: Variant) -> void:
	if not has(id):
		return
	var slot: String = "%s|%s" % [id, key]
	if not _before.has(slot):
		_before[slot] = _read(id, key, value)
	_now[slot] = value
	_apply(slot, value)


## For the checkpoint (JSON-safe).
func capture() -> Dictionary:
	return {"now": _now.duplicate(), "before": _before.duplicate()}


## Back to a checkpoint: what was flipped later goes back, what was flipped before is set again.
func restore(state: Dictionary) -> void:
	var before: Dictionary = state.get("before", {}) as Dictionary
	for slot: String in _before.keys():
		if not before.has(slot):
			_apply(slot, _before[slot])
	_before = before.duplicate()
	_now = (state.get("now", {}) as Dictionary).duplicate()
	for slot: String in _now.keys():
		_apply(slot, _now[slot])


func _manager() -> Node:
	return _tree.get_first_node_in_group(GROUP)


func _apply(slot: String, value: Variant) -> void:
	var parts: PackedStringArray = slot.split("|")
	if value != null and has(StringName(parts[0])):
		_manager().call(&"set_state", StringName(parts[0]), StringName(parts[1]), value)


## The value of a switch now; when nobody ever touched it: what the building stands like.
func _read(id: StringName, key: StringName, new_value: Variant) -> Variant:
	var known: Variant = _manager().call(&"get_state", id, key)
	if known != null:
		return known
	var text: String = String(key)
	if text.begins_with(DOOR):
		var house: Node3D = get_landmark(id)
		var door: Node = house.call(&"get_door", StringName(text.trim_prefix(DOOR))) as Node if house != null else null
		return door.call(&"get_state") if door != null else "closed"
	if text.begins_with(SET):
		return not bool(new_value)
	return "on" if text.begins_with("lights") else null

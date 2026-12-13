class_name BTBlackboard
extends RefCounted
## Shared memory of one AI brain: key -> value, plus the brain's clock [member time] (seconds of
## ticked time, advanced by BTRunner). Typed getters return a default when the key is missing.

var data: Dictionary = {}
## Seconds of brain time (sum of the deltas the runner ticked with).
var time: float = 0.0


## Stores [param value] under [param key].
func set_value(key: StringName, value: Variant) -> void:
	data[key] = value


## The value of [param key], or [param default] when missing.
func get_value(key: StringName, default: Variant = null) -> Variant:
	return data.get(key, default)


## True if [param key] is set.
func has(key: StringName) -> bool:
	return data.has(key)


## Removes [param key].
func erase(key: StringName) -> void:
	data.erase(key)


func get_float(key: StringName, default: float = 0.0) -> float:
	var value: Variant = data.get(key, default)
	return float(value) if (value is float or value is int) else default


func get_int(key: StringName, default: int = 0) -> int:
	var value: Variant = data.get(key, default)
	return int(value) if (value is float or value is int) else default


func get_bool(key: StringName, default: bool = false) -> bool:
	var value: Variant = data.get(key, default)
	return bool(value) if value is bool else default


func get_vector3(key: StringName, default: Vector3 = Vector3.ZERO) -> Vector3:
	var value: Variant = data.get(key, default)
	return value as Vector3 if value is Vector3 else default


func get_string_name(key: StringName, default: StringName = &"") -> StringName:
	var value: Variant = data.get(key, default)
	if value is StringName:
		return value as StringName
	if value is String:
		return StringName(value as String)
	return default


## A Node3D stored under [param key], or null when missing or freed.
func get_node3d(key: StringName) -> Node3D:
	var value: Variant = data.get(key, null)
	if value == null or not is_instance_valid(value):
		return null
	return value as Node3D

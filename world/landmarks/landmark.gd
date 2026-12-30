class_name Landmark
extends Node3D
## Base of every landmark building / place with an interior or special parts (bank, warehouse, lighthouse...).
## Local frame like a lot: the front (street side) centre at the origin, front facing +Z, building toward -Z, ground at
## y 0 (basements below). A landmark is built in code, only while the player is near (LandmarkManager), and freed
## when he is far. Everything a mission needs is declared up front (get_spots / get_size), without building it.
##
## Rules: collision on Constants.PHYSICS_LAYER_WORLD in simple boxes; doors at least 1.1 m wide and 2.1 m high; the
## officer (capsule r 0.35, h 1.8) must be able to WALK from the street to every spot (stairs = ramps / steps up to
## 0.3 m); few draw calls (merge static geometry per material; interior meshes with a visibility range), no
## shadow lights, at most 4 OmniLights lit near the player.

## Emitted when build() is done (spots can be used, doors exist).
signal built()

## Set by LandmarkManager from the layout's landmark entry.
var landmark_id: StringName = &""
var district: int = 0
var is_built: bool = false


## Footprint of the lot in metres: (width along the street, depth). Used for the paved slab, the map and the HLOD.
static func get_size() -> Vector2:
	return Vector2(30.0, 30.0)


## Height of the far-away box (HLOD) in metres.
static func get_height() -> float:
	return 8.0


## Named local spots: id -> Vector3 (local). Each becomes the world location "loc_<landmark_id>_<spot>". Give every
## place where a mission step, a person, an item or a camera can be. "door" (outside, in front) is required.
static func get_spots() -> Dictionary[StringName, Vector3]:
	return {&"door": Vector3(0.0, 0.0, 1.5)}


## Optional: yaw (radians, local) a person at the spot faces.
static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {}


## Builds everything once. Override _build_landmark(), not this.
func build() -> void:
	if is_built:
		return
	is_built = true
	_build_landmark()
	built.emit()


func _ready() -> void:
	build()


## Virtual: create meshes, collision, doors, lights, interactables.
func _build_landmark() -> void:
	pass


## World transform of a spot (its yaw from get_spot_yaws()).
func get_spot_transform(spot: StringName) -> Transform3D:
	var spots: Dictionary = get_script().call(&"get_spots")
	var yaws: Dictionary = get_script().call(&"get_spot_yaws")
	var at: Vector3 = spots.get(spot, Vector3.ZERO)
	return global_transform * Transform3D(Basis(Vector3.UP, float(yaws.get(spot, 0.0))), at)


## Virtual: named switches a mission may flip (lights off, door locked, alarm, vault open...). Unknown = ignored.
func set_state(_key: StringName, _value: Variant) -> void:
	pass

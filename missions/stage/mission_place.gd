class_name MissionPlace
extends Resource
## One place of a mission (MissionScript.places): a world location (the first id of the list that exists, so a spot
## of a landmark that is not built yet can be named with a fallback after it) plus an offset in the location's own
## axes and a yaw; or a fixed world position.

## Name inside the mission.
@export var id: StringName = &""
## Location ids by preference (GameWorld.get_location). Empty = fixed position.
@export var locations: Array[StringName] = []
## Offset from the location (x = its right, z = its back), or the world position when locations is empty.
@export var offset: Vector3 = Vector3.ZERO
## Yaw in degrees: where a person standing here looks (0 = towards -z), on top of the location's own yaw.
@export var yaw_degrees: float = 0.0
## True = offset and yaw are in world axes even with a location.
@export var world_axes: bool = false
## Used when none of the locations exists (a landmark that is not in this build).
@export var fallback: MissionPlace = null


## This place, or another one when its location does not exist: at(&"loc_bank_vault").or_at(pos(...)).
func or_at(other: MissionPlace) -> MissionPlace:
	fallback = other
	return self


## The place in the world. locate: func(location_id: StringName) -> Variant (Transform3D, or null when unknown).
func resolve(locate: Callable) -> Variant:
	var yaw: Basis = Basis(Vector3.UP, deg_to_rad(yaw_degrees))
	if locations.is_empty():
		return Transform3D(yaw, offset)
	for location_id: StringName in locations:
		var found: Variant = locate.call(location_id)
		if found == null:
			continue
		var at: Transform3D = found
		if world_axes:
			return Transform3D(yaw, at.origin + offset)
		var flat: Basis = Basis(Vector3.UP, at.basis.get_euler().y)
		return Transform3D(flat * yaw, at.origin + flat * offset)
	return fallback.resolve(locate) if fallback != null else null

class_name TabletSpeedLock
extends RefCounted
## The rule "in a vehicle the tablet works only when it stands still or drives at most 20 km/h"
## (partD / partE: the cameras tab; the tablet task: the whole tablet). Which one is a setting:
## TabletSettings.speed_lock_scope = SCOPE_ALL or SCOPE_CAMERAS. Pure functions, tested.

const SCOPE_ALL: StringName = &"all"
const SCOPE_CAMERAS: StringName = &"cameras"
## The tab the cameras rule is about.
const CAMERAS_TAB: StringName = &"cameras"
const KMH_PER_MPS: float = 3.6
## Speeds within this of the limit count as at the limit (float noise).
const LIMIT_EPSILON_KMH: float = 0.001


## Speed of [param vehicle] in km/h (always positive): its get_speed_kmh() when it has one (PoliceCar),
## else the length of its body velocity. 0 for null.
static func vehicle_speed_kmh(vehicle: Node) -> float:
	if vehicle == null or not is_instance_valid(vehicle):
		return 0.0
	if vehicle.has_method(&"get_speed_kmh"):
		return absf(type_convert(vehicle.call(&"get_speed_kmh"), TYPE_FLOAT))
	if vehicle is RigidBody3D:
		return (vehicle as RigidBody3D).linear_velocity.length() * KMH_PER_MPS
	if vehicle is CharacterBody3D:
		return (vehicle as CharacterBody3D).velocity.length() * KMH_PER_MPS
	return 0.0


## True when the player is in a vehicle that is faster than [param limit_kmh].
static func is_too_fast(in_vehicle: bool, speed_kmh: float, limit_kmh: float) -> bool:
	return in_vehicle and absf(speed_kmh) > limit_kmh + LIMIT_EPSILON_KMH


## True when tab [param tab_id] must show the "slow down" screen now.
static func is_tab_locked(tab_id: StringName, scope: StringName, in_vehicle: bool, speed_kmh: float, limit_kmh: float) -> bool:
	if not is_too_fast(in_vehicle, speed_kmh, limit_kmh):
		return false
	return scope == SCOPE_ALL or tab_id == CAMERAS_TAB


## True when the tablet may not open at all now (whole-tablet scope and too fast).
static func blocks_opening(scope: StringName, in_vehicle: bool, speed_kmh: float, limit_kmh: float) -> bool:
	return scope == SCOPE_ALL and is_too_fast(in_vehicle, speed_kmh, limit_kmh)

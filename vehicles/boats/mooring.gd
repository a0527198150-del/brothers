class_name Mooring
extends Node3D
## A berth at a quay or pier: local +Z = along the quay (the boat may lie either way), the water is on the local
## [member water_side] side. Place the node on the quay's edge at deck height (y is only used for stepping ashore).
## A boat that comes slowly alongside within reach can tie up with E; [method Boat.moor] tells whether it was
## perfect (nothing touched).

signal boat_moored(boat: Boat, perfect: bool)
signal boat_left(boat: Boat)

const GROUP: StringName = &"moorings"
const FENDER_GAP_M: float = 0.28

@export var mooring_id: StringName = &""
## +1 = water on local +X, -1 = on local -X.
@export var water_side: float = 1.0
@export var max_length_m: float = 14.0
@export var max_speed_kmh: float = 7.0
@export var reach_m: float = 2.6
@export var max_angle_deg: float = 28.0
## Only for these kinds (empty = everybody), or reserved for one boat id.
@export var reserved_for: StringName = &""

var boat: Boat = null
## The boat lies against local +Z (true) or -Z.
var _forward: bool = true


func _ready() -> void:
	add_to_group(GROUP)


func is_free() -> bool:
	return boat == null or not is_instance_valid(boat)


## True when [param b] could tie up here right now.
func can_take(b: Boat) -> bool:
	if not is_free() or b == null or b.spec.length_m > max_length_m:
		return false
	if reserved_for != &"" and reserved_for != b.boat_id and reserved_for != b.kind:
		return false
	if absf(b.get_speed_kmh()) > max_speed_kmh:
		return false
	var local: Vector3 = to_local(b.global_position)
	var gap: float = local.x * water_side - b.spec.beam_m * 0.5
	if gap < -0.8 or gap > reach_m or absf(local.z) > max_length_m * 0.55:
		return false
	return get_angle_deg(b) <= max_angle_deg


## Angle (deg) between the boat and the quay line.
func get_angle_deg(b: Boat) -> float:
	var a: float = absf(wrapf(b.global_rotation.y - global_rotation.y, -PI, PI))
	return rad_to_deg(minf(a, PI - a))


func take(b: Boat) -> bool:
	if not can_take(b):
		return false
	boat = b
	_forward = absf(wrapf(b.global_rotation.y - global_rotation.y, -PI, PI)) < PI * 0.5
	boat_moored.emit(b, not b.touched_quay)
	return true


## Puts [param b] here at once (start of the game, missions).
func place_boat(b: Boat, forward: bool = true) -> void:
	_forward = forward
	boat = b
	b.mooring = self
	b.place(get_boat_pose(b))


func release(b: Boat) -> void:
	if boat == b:
		boat = null
		boat_left.emit(b)


## Where the moored boat lies.
func get_boat_pose(b: Boat) -> Transform3D:
	var at: Vector3 = to_global(Vector3(water_side * (b.spec.beam_m * 0.5 + FENDER_GAP_M), 0.0, clampf(to_local(b.global_position).z, -1.0, 1.0)))
	return Transform3D(Basis(Vector3.UP, global_rotation.y + (0.0 if _forward else PI)), at)


## Where one steps ashore.
func get_shore_point() -> Vector3:
	return to_global(Vector3(-water_side * 1.1, 0.1, 0.0))

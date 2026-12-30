class_name RideFrame
extends Node3D
## Carries the people who stand on a moving vehicle (boat deck, freight roof, metro car): every physics step each
## person inside [member bounds] is moved with the vehicle, before he moves himself, so he walks, runs, jumps and
## fights on a moving deck exactly as on the street. In the air above the deck he keeps riding along (as in
## reality), and whoever leaves keeps the vehicle's speed. Put it under the moving body, set the bounds.
##
## [member interior] = closed vehicle that drives through places where the world has collision (metro in the
## tunnel): while the doors are shut the riders only collide with the vehicle's own interior layer.

signal rider_entered(rider: Node3D)
signal rider_left(rider: Node3D)

## Interior collision of closed vehicles (floors, walls, benches of a metro car); not named in project.godot.
const LAYER_INTERIOR: int = 1 << 9
## Whoever is in one of these groups can ride.
const RIDER_GROUPS: Array[StringName] = [&"player", &"suspects", &"police_officers", &"ride_people", &"police_dogs"]
const GROUP: StringName = &"ride_frames"
const META_FRAME: StringName = &"ride_frame"
## World-space points some characters keep during a move (tackle, climb, cover): carried with them.
const CARRIED_POINTS: Array[StringName] = [&"_tackle_from", &"_tackle_to", &"_climb_from", &"_climb_top",
		&"_climb_to", &"_cover_point", &"_hide_spot"]
const YAW_FIELDS: Array[StringName] = [&"_yaw", &"_facing_yaw"]
const SCAN_INTERVAL: int = 3
## A person leaves only when he is this far outside, so nobody flickers at the edge.
const LEAVE_MARGIN_M: float = 0.35
const PRIORITY: int = -50
const TELEPORT_M: float = 15.0

## Space that rides along, in the vehicle's frame (from just under the deck to above a jumping man's head).
@export var bounds: AABB = AABB(Vector3(-1.5, -0.3, -4.0), Vector3(3.0, 3.2, 8.0))
## The moving body (parent when empty).
@export var body: Node3D
@export var interior: bool = false
## Off = nobody rides (vehicle parked far away).
@export var active: bool = true

var riders: Array[Node3D] = []
## World velocity of the vehicle at its origin, measured per step.
var frame_velocity: Vector3 = Vector3.ZERO
var _last: Transform3D = Transform3D.IDENTITY
var _has_last: bool = false
var _tick: int = 0
var _sealed: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	if body == null:
		body = get_parent() as Node3D
	process_physics_priority = PRIORITY
	_tick = int(get_instance_id()) % SCAN_INTERVAL


func _exit_tree() -> void:
	for rider: Node3D in get_riders():
		_leave(rider)


func _physics_process(delta: float) -> void:
	step(delta)


## One physics step: carries the riders by the vehicle's motion since the last call, then checks who is on board.
func step(delta: float) -> void:
	if body == null or not body.is_inside_tree():
		return
	var now: Transform3D = body.global_transform
	if not _has_last:
		_last = now
		_has_last = true
	var moved: Vector3 = now.origin - _last.origin
	if moved.length() > TELEPORT_M:
		# The vehicle was put somewhere else: nobody is dragged along.
		_last = now
		moved = Vector3.ZERO
	if delta > 0.0:
		frame_velocity = moved / delta
	if not riders.is_empty() and not now.is_equal_approx(_last):
		var change: Transform3D = now * _last.affine_inverse()
		for rider: Node3D in get_riders():
			carry(rider, change)
	_last = now
	_tick += 1
	if _tick >= SCAN_INTERVAL:
		_tick = 0
		scan()


## Moves [param rider] (a character) by [param change] (world transform change), facing and camera included.
static func carry(rider: Node3D, change: Transform3D) -> void:
	rider.global_position = change * rider.global_position
	for field: StringName in CARRIED_POINTS:
		var value: Variant = rider.get(field)
		if value is Vector3:
			rider.set(field, change * (value as Vector3))
	var turn: float = change.basis.get_euler().y
	if absf(turn) > 0.000001:
		for field2: StringName in YAW_FIELDS:
			var angle: Variant = rider.get(field2)
			if angle is float:
				rider.set(field2, float(angle) + turn)
	var rig: Node3D = rider.get_node_or_null(^"CameraRig") as Node3D
	if rig != null:
		rig.global_position = change * rig.global_position


## Checks who is inside the bounds now.
func scan() -> void:
	var inverse: Transform3D = body.global_transform.affine_inverse()
	for rider: Node3D in get_riders():
		if not active \
				or not bounds.grow(LEAVE_MARGIN_M).has_point(inverse * rider.global_position) \
				or rider.process_mode == Node.PROCESS_MODE_DISABLED:
			_leave(rider)
	if not active or not is_inside_tree():
		return
	for group: StringName in RIDER_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			var person: Node3D = node as Node3D
			if person == null or riders.has(person) or person.process_mode == Node.PROCESS_MODE_DISABLED:
				continue
			if bounds.has_point(inverse * person.global_position):
				_enter(person)


## Who rides now (freed people are dropped from the list).
func get_riders() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for i: int in range(riders.size() - 1, -1, -1):
		var rider: Variant = riders[i]
		if is_instance_valid(rider) and (rider as Node3D).is_inside_tree():
			out.append(rider)
		else:
			riders.remove_at(i)
	return out


func is_riding(person: Node3D) -> bool:
	return riders.has(person)


## Who carries [param person] now (null = he stands on the ground).
static func frame_of(person: Node3D) -> RideFrame:
	if person == null or not person.has_meta(META_FRAME):
		return null
	var frame: Variant = person.get_meta(META_FRAME)
	return frame as RideFrame if is_instance_valid(frame) else null


## Closed vehicles: true while the doors are shut (riders collide with the interior only), false at a stop.
func set_sealed(sealed: bool) -> void:
	if _sealed == sealed:
		return
	_sealed = sealed
	for rider: Node3D in get_riders():
		_apply_mask(rider, true)


func is_sealed() -> bool:
	return _sealed


## Takes [param person] on board at once (boarding a boat, a mission placing people).
func add_rider(person: Node3D) -> void:
	if not riders.has(person):
		_enter(person)


func _enter(person: Node3D) -> void:
	var other: RideFrame = frame_of(person)
	if other != null and other != self:
		# He steps from one vehicle to the next: no speed is added, both move together (or he jumped over).
		other._leave(person, false)
		_change_velocity(person, other.frame_velocity - frame_velocity)
	elif other == null:
		_change_velocity(person, -Vector3(frame_velocity.x, 0.0, frame_velocity.z))
	riders.append(person)
	person.set_meta(META_FRAME, self)
	var character: CharacterBody3D = person as CharacterBody3D
	if character != null:
		# The frame moves him; Godot's own platform motion would do it twice.
		person.set_meta(&"ride_floor_layers", character.platform_floor_layers)
		character.platform_floor_layers = 0
		character.platform_wall_layers = 0
		person.set_meta(&"ride_mask", character.collision_mask)
		_apply_mask(person, true)
	rider_entered.emit(person)


func _leave(person: Node3D, keep_speed: bool = true) -> void:
	riders.erase(person)
	if not is_instance_valid(person):
		return
	if person.has_meta(META_FRAME) and person.get_meta(META_FRAME) == self:
		person.remove_meta(META_FRAME)
	var character: CharacterBody3D = person as CharacterBody3D
	if character != null:
		if person.has_meta(&"ride_floor_layers"):
			character.platform_floor_layers = int(person.get_meta(&"ride_floor_layers"))
			person.remove_meta(&"ride_floor_layers")
		_apply_mask(person, false)
		person.remove_meta(&"ride_mask")
		if keep_speed and person.process_mode != Node.PROCESS_MODE_DISABLED:
			_change_velocity(person, Vector3(frame_velocity.x, 0.0, frame_velocity.z))
	rider_left.emit(person)


func _apply_mask(person: Node3D, riding: bool) -> void:
	var character: CharacterBody3D = person as CharacterBody3D
	if character == null or not person.has_meta(&"ride_mask"):
		return
	var normal: int = int(person.get_meta(&"ride_mask"))
	var arm: SpringArm3D = person.get_node_or_null(^"CameraRig/Pitch/SpringArm") as SpringArm3D
	if arm != null and not person.has_meta(&"ride_arm_mask"):
		person.set_meta(&"ride_arm_mask", arm.collision_mask)
	if riding and interior and _sealed:
		character.collision_mask = LAYER_INTERIOR
	elif riding and interior:
		character.collision_mask = normal | LAYER_INTERIOR
	else:
		character.collision_mask = normal
	if arm != null:
		if riding and interior:
			arm.collision_mask = LAYER_INTERIOR
		else:
			arm.collision_mask = int(person.get_meta(&"ride_arm_mask"))
			person.remove_meta(&"ride_arm_mask")


static func _change_velocity(person: Node3D, change: Vector3) -> void:
	var character: CharacterBody3D = person as CharacterBody3D
	if character != null:
		character.velocity += change

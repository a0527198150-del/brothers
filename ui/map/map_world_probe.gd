class_name MapWorldProbe
extends RefCounted
## Reads what the map and the tablet need from the GameWorld (session 2 contract) without depending on
## its class: player position and heading, the vehicle the player drives and its speed, the police car,
## and mission locations. Every read is duck-typed, so a world that lacks a getter just gives a default.

## The police car's front is +Z (vehicles/police_car.gd); people face -Z.
const VEHICLE_FORWARD_IS_PLUS_Z: bool = true

## World properties that may hold the police car (GameWorld names it "car").
const CAR_PROPERTIES: Array[StringName] = [&"car", &"police_car"]

var world: Node = null


func _init(game_world: Node = null) -> void:
	world = game_world


## True when there is a world to read.
func has_world() -> bool:
	return is_instance_valid(world)


## The player node (GameWorld.player), or null.
func get_player() -> Node3D:
	if not has_world():
		return null
	var player: Variant = world.get("player")
	return player as Node3D if player is Node3D else null


## Player position (GameWorld.get_player_position(), else the player node), or Vector3.ZERO.
func get_player_position() -> Vector3:
	if not has_world():
		return Vector3.ZERO
	if world.has_method("get_player_position"):
		return world.call("get_player_position") as Vector3
	var player: Node3D = get_player()
	return player.global_position if player != null else Vector3.ZERO


## The vehicle the player drives (GameWorld.get_player_vehicle()), or null on foot.
func get_vehicle() -> Node3D:
	if not has_world() or not world.has_method("get_player_vehicle"):
		return null
	var vehicle: Variant = world.call("get_player_vehicle")
	return vehicle as Node3D if vehicle is Node3D else null


## True when the player drives.
func is_in_vehicle() -> bool:
	return get_vehicle() != null


## Speed of the driven vehicle in km/h (0 on foot).
func get_speed_kmh() -> float:
	return TabletSpeedLock.vehicle_speed_kmh(get_vehicle())


## The police car when the world names one (GameWorld.car, or "police_car"), else the driven vehicle,
## else null. Shown on the maps also while the officer is on foot.
func get_police_car() -> Node3D:
	if has_world():
		for property: StringName in CAR_PROPERTIES:
			var car: Variant = world.get(property)
			if car is Node3D and is_instance_valid(car):
				return car as Node3D
	return get_vehicle()


## Heading of the player in radians (0 = north, clockwise): the vehicle's front when driving, else the
## body (model) facing.
func get_player_heading() -> float:
	var vehicle: Node3D = get_vehicle()
	if vehicle != null:
		return vehicle_heading(vehicle)
	var player: Node3D = get_player()
	if player == null:
		return 0.0
	var model: Variant = player.get("model")
	if model is Node3D and is_instance_valid(model):
		return MapProjection.heading_of_basis((model as Node3D).global_basis)
	return MapProjection.heading_of_basis(player.global_basis)


## Heading of a vehicle (its +Z front).
static func vehicle_heading(vehicle: Node3D) -> float:
	if vehicle == null:
		return 0.0
	if VEHICLE_FORWARD_IS_PLUS_Z:
		return MapProjection.heading_of(vehicle.global_basis.z)
	return MapProjection.heading_of_basis(vehicle.global_basis)


## Heading of the view (the active camera), for the minimap that turns with what the player sees.
func get_view_heading(viewport: Viewport) -> float:
	var camera: Camera3D = viewport.get_camera_3d() if viewport != null else null
	if camera == null:
		return get_player_heading()
	return MapProjection.heading_of_basis(camera.global_basis)


## True while the world shows something the tablet and the map must not open over: the world's own
## is_tablet_blocked() when it has one, else the monitor wall seat (GameWorld.monitor_seat.blocks_pause())
## or a mission briefing card on screen (GameWorld.briefing).
func is_ui_blocked() -> bool:
	if not has_world():
		return false
	if world.has_method(&"is_tablet_blocked"):
		return bool(world.call(&"is_tablet_blocked"))
	var seat: Variant = world.get(&"monitor_seat")
	if is_instance_valid(seat) and (seat as Object).has_method(&"blocks_pause") \
			and bool((seat as Object).call(&"blocks_pause")):
		return true
	var briefing: Variant = world.get(&"briefing")
	return is_instance_valid(briefing) and briefing is CanvasItem and (briefing as CanvasItem).is_visible_in_tree()


## World position of mission location [param location_id] (GameWorld.get_location, else the
## MissionManager registry). Returns null when nobody knows it.
func get_location_position(location_id: StringName) -> Variant:
	if location_id == &"":
		return null
	if has_world() and world.has_method("get_location"):
		var value: Variant = world.call("get_location", location_id)
		if value is Transform3D and value != Transform3D():
			return (value as Transform3D).origin
		if value is Vector3:
			return value
	if MissionManager.has_location(location_id):
		return MissionManager.get_location_position(location_id)
	return null

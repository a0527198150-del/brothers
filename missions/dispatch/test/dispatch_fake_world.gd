class_name DispatchFakeWorld
extends Node3D
## A stand-in for GameWorld (AGENT_BRIEF "The game world contract") for the dispatch tests and demo:
## the same public API (player, layout, world_root, hud_root, get_player_position(), get_player_vehicle(),
## get_location(), spawn_suspect(), spawn_partner(), the vehicle signals), with the South Quarter layout,
## a movable player point and the AI area's suspects (ActorFactory.spawn_suspect, as the AI hand-off asks
## GameWorld to do), or the older TestSuspect people. No streaming, traffic or physics world beyond that.

signal player_entered_vehicle(vehicle: Node3D)
signal player_exited_vehicle(vehicle: Node3D)
signal world_ready

const LAYOUT_PATH: String = "res://data/districts/layout/south_quarter_layout.tres"
const SUSPECT_SCENE_PATH: String = "res://actors/common/test_suspect.tscn"

var player: Node3D = null
var layout: DistrictLayout = null
var world_root: Node3D = null
var hud_root: Node = null
var player_vehicle: Node3D = null
## Every suspect spawned so far (also freed ones; check is_instance_valid).
var spawned: Array[Node3D] = []
## The configs passed to spawn_suspect(), in order.
var spawn_configs: Array[Dictionary] = []
## On: spawn_suspect() makes the AI suspect (ActorFactory). Off: the older TestSuspect stand-in.
var use_ai_actors: bool = true


func _init() -> void:
	name = "DispatchFakeWorld"
	layout = load(LAYOUT_PATH) as DistrictLayout
	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	add_child(world_root)
	hud_root = Node.new()
	hud_root.name = "HudRoot"
	add_child(hud_root)
	player = Node3D.new()
	player.name = "Player"
	world_root.add_child(player)


## Puts the player at [param world_position] (and his vehicle with him, if he is in one).
func set_player_position(world_position: Vector3) -> void:
	player.position = world_position
	if player_vehicle != null:
		player_vehicle.position = world_position


## Player position (ground).
func get_player_position() -> Vector3:
	return player.position


## The vehicle the player is in, or null on foot.
func get_player_vehicle() -> Node3D:
	return player_vehicle


## Gets into a (fake) car at the player's position.
func enter_vehicle() -> Node3D:
	if player_vehicle == null:
		player_vehicle = Node3D.new()
		player_vehicle.name = "FakeCar"
		world_root.add_child(player_vehicle)
		player_vehicle.position = player.position
		player_entered_vehicle.emit(player_vehicle)
	return player_vehicle


## Gets out of the (fake) car.
func exit_vehicle() -> void:
	if player_vehicle == null:
		return
	var vehicle: Node3D = player_vehicle
	player_vehicle = null
	player_exited_vehicle.emit(vehicle)
	vehicle.queue_free()


## Transform of a layout location (IDENTITY when unknown).
func get_location(location_id: StringName) -> Transform3D:
	var location: Dictionary = layout.get_location(location_id) if layout != null else {}
	if location.is_empty():
		return Transform3D.IDENTITY
	return Transform3D(Basis.IDENTITY, location.get("position", Vector3.ZERO) as Vector3)


## Makes the AI suspect from the config (SuspectConfig keys), or with use_ai_actors off a TestSuspect
## from the older keys (name, position, yaw, surrender_chance, may_flee_on_approach, flee_area_radius,
## is_child, look_seed).
func spawn_suspect(config: Dictionary) -> Node3D:
	spawn_configs.append(config.duplicate())
	if use_ai_actors:
		var ai: Suspect = ActorFactory.spawn_suspect(config, world_root)
		ai.name = str(config.get("name", "Suspect"))
		spawned.append(ai)
		return ai
	var scene: PackedScene = load(SUSPECT_SCENE_PATH) as PackedScene
	var suspect: TestSuspect = scene.instantiate() as TestSuspect
	suspect.name = str(config.get("name", "Suspect"))
	suspect.is_child = bool(config.get("is_child", false))
	if config.has("flee_area_radius"):
		suspect.flee_area_radius = float(config["flee_area_radius"])
	suspect.surrender_chance = float(config.get("surrender_chance", 0.5))
	suspect.may_flee_on_approach = bool(config.get("may_flee_on_approach", true))
	suspect.look_seed = int(config.get("look_seed", 0))
	suspect.position = config.get("position", Vector3.ZERO) as Vector3
	suspect.rotation.y = float(config.get("yaw", 0.0))
	world_root.add_child(suspect)
	spawned.append(suspect)
	return suspect


## No partners in the fake world.
func spawn_partner(_partner_id: StringName) -> Node3D:
	return null

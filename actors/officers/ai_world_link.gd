class_name AIWorldLink
extends Node
## GameWorld extension (data/world/game_world_extensions.tres): links the world to the AI actors.
## bind_world(world) puts the player and the police cars in the groups the AI reads ("player",
## "police_vehicle"), and makes the partners get in and out of the car with the player (world signals
## player_entered_vehicle / player_exited_vehicle).

var world: Node = null


## Called by GameWorld after it instanced this extension.
func bind_world(game_world: Node) -> void:
	world = game_world
	_register_world_actors()
	if game_world.has_signal(&"world_ready") and not game_world.is_connected(&"world_ready", _register_world_actors):
		game_world.connect(&"world_ready", _register_world_actors)
	if game_world.has_signal(&"player_entered_vehicle"):
		game_world.connect(&"player_entered_vehicle", _on_player_entered_vehicle)
	if game_world.has_signal(&"player_exited_vehicle"):
		game_world.connect(&"player_exited_vehicle", _on_player_exited_vehicle)


func _register_world_actors() -> void:
	ActorFactory.link_world(world)


func _on_player_entered_vehicle(vehicle: Node3D) -> void:
	if vehicle is DrivableVehicle and (vehicle as DrivableVehicle).spec.is_police():
		ActorFactory.register_police_car(vehicle)
	ActorFactory.partners_board(get_tree(), vehicle)


func _on_player_exited_vehicle(_vehicle: Node3D) -> void:
	ActorFactory.partners_leave(get_tree())

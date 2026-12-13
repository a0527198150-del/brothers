extends Node3D
## Tiny GameWorld extension for tests (tests/unit/test_gameworld_contract.gd): remembers the world it was
## bound to, adds a marker under the world's world_root and listens for world_ready.

var bound_world: GameWorld = null
var bind_count: int = 0
var ready_seen: bool = false
var player_seen: Node3D = null


## Called by GameWorld after it added this scene as its child.
func bind_world(world: GameWorld) -> void:
	bound_world = world
	bind_count += 1
	player_seen = world.player
	var marker: Marker3D = Marker3D.new()
	marker.name = "TestExtensionMarker"
	world.world_root.add_child(marker)
	marker.global_transform = world.get_location(&"loc_grocery")
	world.world_ready.connect(_on_world_ready)


func _on_world_ready() -> void:
	ready_seen = true

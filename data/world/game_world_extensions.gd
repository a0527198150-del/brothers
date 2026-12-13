class_name GameWorldExtensions
extends Resource
## Scenes that plug into the playable world (docs/AGENT_BRIEF.md, "The game world contract"). GameWorld
## instances every listed scene that exists (a missing one is skipped with a warning), adds it as its
## child and then calls bind_world(world: GameWorld) on the scene's root when it has that method.
## The list lives in data/world/game_world_extensions.tres; order = instancing order.

## res:// paths of the extension scenes (.tscn).
@export var scenes: Array[String] = []

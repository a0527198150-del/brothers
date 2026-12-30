class_name CombatStreet
extends CombatArena
## The same as CombatArena, in the real game world (res://world/game/game_world.tscn): a crossing of the South
## Quarter with its traffic, passers-by, streets for the ambulance, HUD and CombatDirector.

const SPOT: Vector3 = Vector3(1560.0, 0.3, 1893.0)

var world: GameWorld = null
var with_life: bool = false


func build_place() -> void:
	MissionManager.reset_progress()
	MissionManager.completed_missions.assign([&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4"])
	world = (load("res://world/game/game_world.tscn") as PackedScene).instantiate() as GameWorld
	world.show_briefing = false
	world.enable_autosave = false
	world.capture_mouse = false
	world.restore_saved_state = false
	world.record_world_state = false
	world.stream_with_threads = false
	world.with_life = with_life
	add_child(world)
	actors_root = world.world_root
	sends_ambulances = false
	player = world.player
	player.loadout.auto_save = false
	player.global_position = SPOT
	player.set_facing_yaw(0.0)
	player.set_view(0.0, -0.05)


func get_director() -> CombatDirector:
	for node: Node in world.extension_nodes:
		if node is CombatDirector:
			return node as CombatDirector
	return null

class_name StationWorldCase
extends StationTestCase
## The real game world with the station link, driven through the player's own API and real input events.

const GAME_WORLD_SCENE: String = "res://world/game/game_world.tscn"

var world: GameWorld = null
var link: StationLink = null


func after_each() -> void:
	if world != null:
		if link != null and is_instance_valid(link.screen):
			link.screen.close()
		remove_child(world)
		world.queue_free()
		world = null
		link = null
	MissionManager.reset()
	super()


## Loads the game world as after mission 0.4 (or with only [param done] completed).
func spawn_world(done: Array[StringName] = [&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4"]) -> void:
	for id: StringName in done:
		MissionManager.completed_missions.append(id)
	world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	world.show_briefing = false
	world.enable_autosave = false
	world.capture_mouse = false
	world.with_life = false
	world.restore_saved_state = false
	world.record_world_state = false
	world.stream_with_threads = false
	add_child(world)
	await frames(2)
	link = get_tree().get_first_node_in_group(StationLink.GROUP) as StationLink


func frames(count: int) -> void:
	for _n: int in count:
		await get_tree().physics_frame


## Puts the player in front of [param item] (away from walls when it can) and looks at it.
func stand_before(item: Node3D, distance: float = 1.0) -> void:
	var at: Vector3 = item.global_position
	var best: Vector3 = Vector3(at.x, world.player.global_position.y, at.z + distance)
	for step: int in 16:
		var angle: float = TAU * float(step) / 16.0
		var place: Vector3 = Vector3(at.x + cos(angle) * distance, at.y, at.z + sin(angle) * distance)
		var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var shape: CapsuleShape3D = CapsuleShape3D.new()
		shape.radius = 0.32
		shape.height = 1.5
		query.shape = shape
		query.collision_mask = Constants.PHYSICS_LAYER_WORLD
		query.exclude = [world.player.get_rid()]
		var ground: float = link.ground_at(place, 0.6)
		if is_nan(ground):
			continue
		query.transform = Transform3D(Basis.IDENTITY, Vector3(place.x, ground + 1.0, place.z))
		if world.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			best = Vector3(place.x, ground + 0.02, place.z)
			break
	world.player.global_position = best
	world.player.velocity = Vector3.ZERO
	face(at)
	await frames(2)
	face(at)


func face(at: Vector3) -> void:
	var to: Vector3 = at - world.player.global_position
	world.player.set_facing_yaw(atan2(-to.x, -to.z))
	world.player.set_view(atan2(-to.x, -to.z), -0.1)


## Uses an Interactable with the player's own keys API (E, held as long as it needs).
func use(item: Interactable) -> bool:
	await stand_before(item, minf(item.range_m * 0.75, 1.1))
	if world.player.find_interactable() != item:
		return false
	if not world.player.press_interact():
		return false
	if not is_instance_valid(item) or not item.is_holding():
		return true
	for _n: int in 400:
		if world.player.hold_interact(0.1):
			return true
	return false


## A key press and release that goes through the whole input chain.
func press_key(key: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame

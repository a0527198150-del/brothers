extends TestCase
## Cost of the AI: 20 actors (10 suspects, 6 partners and officers, 4 gang kids) all in the NEAR band
## (thinking every 0.1 s), and the cost of baking a navigation mesh at run time for comparison
## (why steering on probes was chosen; see docs/handoff/ai.md). Prints the numbers.

const DT: float = 1.0 / 60.0
const THINK_ROUNDS: int = 60
const STEP_FRAMES: int = 240

var _world: Node3D
var _player: PlayerController


func before_each() -> void:
	_world = Node3D.new()
	add_child(_world)
	AIPlayground.make_ground(_world, 200.0)
	_player = AIPlayground.make_player(_world, Vector3.ZERO, false)
	RadioSystem.reset()


func after_each() -> void:
	RadioSystem.reset()
	remove_child(_world)
	_world.queue_free()
	_world = null
	_player = null


func _spawn_cast() -> Array[Node]:
	var actors: Array[Node] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	for i: int in 24:
		var spot: Vector3 = Vector3(rng.randf_range(-35.0, 35.0), 0.0, rng.randf_range(-35.0, 35.0))
		if spot.length() > 6.0:
			AIPlayground.make_box(_world, spot, Vector3(rng.randf_range(1.0, 4.0), 1.5, rng.randf_range(1.0, 4.0)))
	var archetypes: Array[StringName] = [&"thief", &"gang_member", &"smuggler", &"boss_guard", &"gang_member"]
	for i: int in 10:
		var angle: float = TAU * float(i) / 10.0
		var suspect: Suspect = ActorFactory.spawn_suspect({"archetype": archetypes[i % archetypes.size()], "armed": i % 5 == 3,
				"position": Vector3(cos(angle), 0.0, sin(angle)) * 14.0, "look_seed": 100 + i}, _world)
		actors.append(suspect)
	var ids: Array[StringName] = [PartnerProfile.RAFI, PartnerProfile.MEIR, &"officer_1", &"officer_2", &"officer_3", &"officer_4"]
	for i: int in ids.size():
		actors.append(ActorFactory.spawn_partner(ids[i], _world, Vector3(-6.0 + 2.4 * float(i), 0.0, 4.0)))
	for i: int in 4:
		var kid: KidBrain = ActorFactory.spawn_gang_kid(_world, Vector3(25.0, 0.0, -20.0 + 6.0 * float(i)), -1, Vector3.ZERO, 7 + i)
		kid.hour_override = 12.0
		actors.append(kid)
	for actor: Node in actors:
		actor.call("set_manual_step", true)
	return actors


func test_twenty_actors_think_and_move_budget() -> void:
	var actors: Array[Node] = _spawn_cast()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_player.try_shout()
	for i: int in 30:
		for actor: Node in actors:
			actor.call("step", DT)
	var start: int = Time.get_ticks_usec()
	for round_index: int in THINK_ROUNDS:
		for actor: Node in actors:
			actor.call("think", Constants.AI_NEAR_TICK_S)
	var think_ms: float = float(Time.get_ticks_usec() - start) / 1000.0 / float(THINK_ROUNDS)
	start = Time.get_ticks_usec()
	for frame: int in STEP_FRAMES:
		for actor: Node in actors:
			actor.call("step", DT)
	var frame_ms: float = float(Time.get_ticks_usec() - start) / 1000.0 / float(STEP_FRAMES)
	print("AI perf: one think of all 20 actors = %.3f ms (%.3f ms per actor); one frame of all 20 (LOD think + move + pose) = %.3f ms" % [think_ms, think_ms / 20.0, frame_ms])
	assert_true(think_ms < 10.0, "20 thinks under 10 ms (got %.2f)" % think_ms)
	assert_true(frame_ms < 10.0, "20 actors per frame under 10 ms (got %.2f)" % frame_ms)


func test_far_actors_cost_almost_nothing() -> void:
	var actors: Array[Node] = _spawn_cast()
	await get_tree().physics_frame
	_player.global_position = Vector3(0.0, 0.0, 400.0)
	for i: int in 10:
		for actor: Node in actors:
			actor.call("step", DT)
	var start: int = Time.get_ticks_usec()
	for frame: int in STEP_FRAMES:
		for actor: Node in actors:
			actor.call("step", DT)
	var frame_ms: float = float(Time.get_ticks_usec() - start) / 1000.0 / float(STEP_FRAMES)
	print("AI perf: 20 actors beyond 120 m (abstract) = %.3f ms per frame" % frame_ms)
	for actor: Node in actors:
		var model: HumanModel = actor.get("model") as HumanModel
		assert_false(model.visible, "far: model hidden, no animation")
	assert_true(frame_ms < 2.0, "far actors are cheap (got %.3f)" % frame_ms)


func test_measure_runtime_navmesh_bake() -> void:
	var area: Node3D = Node3D.new()
	_world.add_child(area)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 60:
		AIPlayground.make_box(area, Vector3(rng.randf_range(-45.0, 45.0), 0.0, rng.randf_range(-45.0, 45.0)),
				Vector3(rng.randf_range(4.0, 14.0), 8.0, rng.randf_range(4.0, 14.0)))
	AIPlayground.make_ground(area, 100.0)
	var nav_mesh: NavigationMesh = NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = Constants.PHYSICS_LAYER_WORLD
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 1.75
	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	var start: int = Time.get_ticks_usec()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source, area)
	var parse_ms: float = float(Time.get_ticks_usec() - start) / 1000.0
	start = Time.get_ticks_usec()
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	var bake_ms: float = float(Time.get_ticks_usec() - start) / 1000.0
	print("AI perf: navmesh 100 x 100 m, 60 buildings, cell 0.25 m: parse %.1f ms, bake %.1f ms, %d polygons (a 500 x 500 m chunk is 25 x the area)" %
			[parse_ms, bake_ms, nav_mesh.get_polygon_count()])
	assert_true(nav_mesh.get_polygon_count() > 0, "the bake produced a mesh")

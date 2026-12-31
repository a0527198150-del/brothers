extends TestCase
## The roofs of the Old Market (mission 1.4): every jump can be made at a run, every edge has a guard, the beams carry and
## the glass does not, broken glass comes back, and a deep fall makes the officer limp but never hurts him.

var _roof: MarketRoofs = null


func before_each() -> void:
	_roof = MarketRoofs.new()
	_roof.landmark_id = &"market_roofs"
	get_tree().root.add_child(_roof)
	_roof.build()


func after_each() -> void:
	_roof.free()


func test_jumps_are_short_enough() -> void:
	var tuning: PlayerTuning = PlayerTuning.get_default()
	var range_m: float = tuning.sprint_speed * 2.0 * tuning.jump_velocity / tuning.gravity
	for alley: Rect2 in [MarketRoofs.ALLEY_1, MarketRoofs.ALLEY_2]:
		assert_true(alley.size.x <= 3.0, "partC: at most 3 m")
		assert_true(range_m > alley.size.x + 1.5, "a running jump reaches the other side easily")
	assert_true(tuning.walk_speed * 2.0 * tuning.jump_velocity / tuning.gravity < MarketRoofs.ALLEY_1.size.x, "without a run one lands on the awning")


func test_steps_between_roofs_can_be_climbed() -> void:
	var tuning: PlayerTuning = PlayerTuning.get_default()
	var y: Dictionary = {}
	for h: Dictionary in MarketRoofs.HOUSES:
		y[h["id"]] = float(h["y"])
	for pair: Array in [[&"s1", &"s2"], [&"s4", &"s5"], [&"n4", &"n3"]]:
		assert_true(float(y[pair[1]]) - float(y[pair[0]]) <= tuning.climb_max_height, "%s -> %s" % pair)
	assert_true(float(y[&"s3"]) - float(y[&"s4"]) + tuning.jump_velocity * tuning.jump_velocity / (2.0 * tuning.gravity) < tuning.stumble_fall_m, "the drain pipe is no fall")


func test_every_spot_of_the_roofs_has_a_floor() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = _roof.get_world_3d().direct_space_state
	for spot: StringName in MarketRoofs.get_spots():
		var at: Vector3 = _roof.to_global(MarketRoofs.get_spots()[spot])
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.4, Constants.PHYSICS_LAYER_WORLD))
		if spot == &"door" or spot == &"escape_foot" or spot == &"quay":
			continue
		assert_false(hit.is_empty(), "floor under %s" % spot)


func test_nobody_falls_off_a_closed_edge() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = _roof.get_world_3d().direct_space_state
	# Out over the street, the yard and the river, and a look goes through the guard.
	for line: Array in [[Vector3(42.0, 10.2, -2.0), Vector3(42.0, 10.2, 3.0)], [Vector3(24.0, 11.3, -16.0), Vector3(24.0, 11.3, -21.0)], [Vector3(25.0, 9.4, -60.0), Vector3(25.0, 9.4, -65.0)],
			[Vector3(47.0, 9.4, -50.0), Vector3(53.0, 9.4, -50.0)], [Vector3(-46.0, 9.6, -30.0), Vector3(-53.0, 9.6, -30.0)]]:
		var body: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(line[0], line[1], Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES))
		assert_false(body.is_empty(), "guard at %s" % line[0])
		assert_true(space.intersect_ray(PhysicsRayQueryParameters3D.create(line[0], line[1], Constants.PHYSICS_LAYER_WORLD)).is_empty(), "one sees through it")
	# The jump itself is open.
	assert_true(space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(19.5, 11.3, -9.0), Vector3(13.0, 11.3, -9.0), Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES)).is_empty(), "the jump is open")


func test_beams_carry_and_glass_breaks() -> void:
	var beam: Vector3 = Vector3(MarketRoofs.beam_x(4), MarketRoofs.GLASS_Y, -25.0)
	var glass: Vector3 = Vector3(MarketRoofs.beam_x(3) + 2.8, MarketRoofs.GLASS_Y, -25.0)
	assert_true(MarketRoofs.is_on_beam(beam), "on the beam")
	assert_false(MarketRoofs.is_on_beam(glass), "between the beams")
	assert_eq(MarketRoofs.pane_at(glass), Vector2i(3, 1), "which field")
	assert_eq(MarketRoofs.pane_at(Vector3(0.0, 8.0, -9.0)), Vector2i(-1, -1), "a roof is no glass")
	for i: int in 100:
		_roof.glass.step(beam, true, 0.1)
	assert_true(_roof.glass.broken.is_empty(), "ten seconds on the beam")
	_roof.glass.step(glass, true, GlassRoof.HOLD_S * 0.6)
	_roof.glass.step(beam, true, 3.0)
	_roof.glass.step(glass, true, GlassRoof.HOLD_S * 0.6)
	assert_true(_roof.glass.broken.is_empty(), "back on the beam in time")
	_roof.glass.step(glass, true, GlassRoof.HOLD_S)
	assert_eq(_roof.glass.broken, [&"pane_3_1"] as Array[StringName], "it gives way")
	assert_eq(_roof.get_state(&"set:pane_3_1"), false, "and is gone for the world")
	_roof.glass.repair()
	assert_true(bool(_roof.get_state(&"set:pane_3_1")), "new glass")


func test_deep_fall_makes_him_limp() -> void:
	var player: PlayerController = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.capture_mouse = false
	get_tree().root.add_child(player)
	player.global_position = Vector3(16.6, 11.0, -9.0)
	var falls: Array[float] = []
	player.stumbled.connect(func(fall_m: float) -> void: falls.append(fall_m))
	for i: int in 180:
		await get_tree().physics_frame
		if not falls.is_empty():
			break
	assert_eq(falls.size(), 1, "one fall onto the awning")
	assert_true(player.global_position.y > MarketRoofs.AWNING_Y - 0.3, "the awning holds him: %s" % player.global_position)
	assert_true(player.limp_left_s > 3.0, "he limps for a few seconds")
	assert_eq(player.health.health, player.health.max_health, "nobody is hurt")
	player.queue_free()
	await get_tree().process_frame


func test_everything_can_be_reached_from_the_street() -> void:
	var ground: Node3D = ReachFlood.make_ground(MarketRoofs, MarketRoofs.get_size())
	get_tree().root.add_child(ground)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var result: Dictionary = ReachFlood.check_landmark(_roof)
	# The east end of the gate house lies outside the lot, where the checker does not look: the attic's plank ends there.
	assert_eq(str(result["missing"]), str([&"gate_east"]), "all roofs, by ladder, jump and climb")
	ground.free()

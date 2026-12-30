extends TestCase
## PlayerController with real suspects in a small physics scene: shout radius, tackle range and cone,
## cuffing by holding F, kids never targeted, interact holds, wounded state.

const FRAME_S: float = 1.0 / 60.0

var _world: Node3D
var _player: PlayerController


func before_each() -> void:
	_world = Node3D.new()
	add_child(_world)
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(80.0, 1.0, 80.0)
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	floor_body.add_child(collision)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)
	_player = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	_player.input_enabled = false
	_player.capture_mouse = false
	_player.make_camera_current = false
	_world.add_child(_player)
	_player.rng.seed = 99
	_player.set_facing_yaw(0.0)


func after_each() -> void:
	remove_child(_world)
	_world.queue_free()
	_world = null
	_player = null


func _spawn(pos: Vector3, surrender: float, child: bool = false) -> TestSuspect:
	var suspect: TestSuspect = (load("res://actors/common/test_suspect.tscn") as PackedScene).instantiate() \
			as TestSuspect
	suspect.surrender_chance = surrender
	suspect.is_child = child
	suspect.may_flee_on_approach = false
	suspect.look_seed = 3
	suspect.position = pos
	_world.add_child(suspect)
	return suspect


func test_shout_reaches_only_within_radius() -> void:
	var near: TestSuspect = _spawn(Vector3(0.0, 0.0, -10.0), 1.0)
	var far: TestSuspect = _spawn(Vector3(0.0, 0.0, -25.0), 1.0)
	var lines: Array[String] = []
	_player.shouted.connect(func(_o: Vector3, _r: float, key: String, _k: bool) -> void: lines.append(key))
	var heard: int = _player.try_shout()
	assert_eq(heard, 1, "only the suspect within 20 m hears")
	assert_eq(near.arrestable.state, ArrestableComponent.State.SURRENDERED, "near suspect surrenders")
	assert_eq(far.arrestable.state, ArrestableComponent.State.FREE, "far suspect did not hear")
	assert_eq(lines, ["PLAYER_SHOUT_POLICE"] as Array[String], "police line")
	assert_eq(_player.try_shout(), 0, "cooldown blocks an instant second shout")
	# The cooldown counts physics time. A timer on real time runs out in one frame after a slow test, so wait in physics time.
	await get_tree().create_timer(_player.arrest_tuning.shout_cooldown_s + 0.1, true, true).timeout
	_player.try_shout()
	assert_eq(near.arrestable.state, ArrestableComponent.State.KNEELING, "second shout: on the knees")
	assert_eq(lines[lines.size() - 1], "PLAYER_SHOUT_KNEEL", "kneel line")


func test_tackle_range_and_cone() -> void:
	var runner: TestSuspect = _spawn(Vector3(0.0, 0.0, -2.4), 0.0)
	runner.arrestable.force_state(ArrestableComponent.State.FLEEING)
	runner.set_physics_process(false)
	assert_true(_player.find_tackle_target() == runner.arrestable, "2.4 m in front: in range")
	runner.position = Vector3(0.0, 0.0, -2.6)
	assert_true(_player.find_tackle_target() == null, "2.6 m: out of range")
	runner.position = Vector3(0.0, 0.0, 2.0)
	assert_true(_player.find_tackle_target() == null, "behind the officer: not targeted")


func test_tackle_knocks_down_then_cuff() -> void:
	var runner: TestSuspect = _spawn(Vector3(0.0, 0.0, -1.0), 0.0)
	runner.arrestable.force_state(ArrestableComponent.State.FLEEING)
	runner.set_physics_process(false)
	var results: Array[bool] = []
	_player.tackle_attempted.connect(func(_t: Node3D, ok: bool) -> void: results.append(ok))
	assert_true(_player.press_takedown(), "tackle starts")
	assert_eq(_player.mode, PlayerController.Mode.LUNGE, "lunging")
	for i: int in 60:
		await get_tree().physics_frame
		if not results.is_empty():
			break
	assert_eq(results.size(), 1, "one tackle result")
	if results.is_empty() or not results[0]:
		return
	assert_eq(runner.arrestable.state, ArrestableComponent.State.DOWN, "suspect down")
	for i: int in 60:
		await get_tree().physics_frame
		if _player.mode == PlayerController.Mode.NORMAL:
			break
	var cuffed: Array[int] = [0]
	_player.suspect_cuffed.connect(func(_t: Node3D) -> void: cuffed[0] += 1)
	assert_true(_player.press_takedown(), "cuffing starts on the downed suspect")
	assert_eq(_player.mode, PlayerController.Mode.CUFFING, "cuffing mode")
	var held: float = 0.0
	while held < 3.0 and cuffed[0] == 0:
		held += FRAME_S
		_player.hold_takedown(FRAME_S)
	assert_eq(cuffed[0], 1, "cuffed")
	assert_near(held, 1.0, FRAME_S + 0.001, "one second after a tackle")
	assert_true(runner.arrestable.is_arrested(), "arrested")
	assert_true(runner.search_point.enabled, "search becomes available")


func test_cuff_kneeling_takes_one_and_a_half_seconds_and_release_cancels() -> void:
	var suspect: TestSuspect = _spawn(Vector3(0.0, 0.0, -1.0), 1.0)
	suspect.arrestable.force_state(ArrestableComponent.State.KNEELING)
	assert_true(_player.press_takedown(), "cuffing starts")
	for i: int in 45:
		_player.hold_takedown(FRAME_S)
	_player.release_takedown()
	assert_eq(_player.mode, PlayerController.Mode.NORMAL, "released")
	assert_eq(suspect.arrestable.state, ArrestableComponent.State.KNEELING, "not cuffed after half a hold")
	assert_true(_player.press_takedown(), "again")
	var held: float = 0.0
	while held < 3.0 and not suspect.arrestable.is_arrested():
		held += FRAME_S
		_player.hold_takedown(FRAME_S)
	assert_near(held, Constants.HOLD_CUFF_S, FRAME_S + 0.001, "full 1.5 s after letting go")


func test_kids_are_never_targeted() -> void:
	var boy: TestSuspect = _spawn(Vector3(0.0, 0.0, -1.0), 1.0, true)
	assert_true(_player.find_tackle_target() == null, "no tackle target")
	assert_true(_player.find_cuff_target() == null, "no cuff target")
	assert_false(_player.press_takedown(), "F does nothing near a kid")
	_player.try_shout()
	assert_eq(boy.arrestable.state, ArrestableComponent.State.FREE, "kid stays free after a shout")
	assert_true(_player.find_interactable() == boy.talk_point, "E = talk")
	var talked: Array[int] = [0]
	boy.talked.connect(func(_b: TestSuspect) -> void: talked[0] += 1)
	assert_true(_player.press_interact(), "talk is a tap")
	assert_eq(talked[0], 1, "talked")


func test_interact_hold_search() -> void:
	var suspect: TestSuspect = _spawn(Vector3(0.0, 0.0, -1.0), 1.0)
	suspect.arrestable.force_state(ArrestableComponent.State.CUFFED)
	suspect.search_point.enabled = true
	var searched: Array[int] = [0]
	suspect.searched.connect(func(_s: TestSuspect) -> void: searched[0] += 1)
	assert_true(_player.press_interact(), "search starts")
	assert_eq(_player.mode, PlayerController.Mode.INTERACTING, "holding")
	var held: float = 0.0
	while held < 5.0 and searched[0] == 0:
		held += FRAME_S
		_player.hold_interact(FRAME_S)
	assert_near(held, Constants.HOLD_SEARCH_S, FRAME_S + 0.001, "2 s search")
	assert_eq(searched[0], 1, "searched once")
	assert_false(suspect.search_point.enabled, "search used up")


func test_enter_vehicle_is_a_signal() -> void:
	var car: Node3D = Node3D.new()
	_world.add_child(car)
	var door: Interactable = Interactable.new()
	door.kind = Interactable.KIND_ENTER_VEHICLE
	door.target = car
	door.position = Vector3(0.0, 1.0, -1.0)
	car.add_child(door)
	var requested: Array[Node] = []
	_player.vehicle_enter_requested.connect(func(vehicle: Node) -> void: requested.append(vehicle))
	assert_true(_player.press_interact(), "E on the car door")
	assert_eq(requested.size(), 1, "vehicle_enter_requested")
	assert_true(requested[0] == car, "with the vehicle node")


func test_wounded_and_revived() -> void:
	var wounded_count: Array[int] = [0]
	_player.wounded.connect(func() -> void: wounded_count[0] += 1)
	_player.health.take_damage(1000.0)
	assert_eq(wounded_count[0], 1, "wounded signal")
	assert_eq(_player.mode, PlayerController.Mode.WOUNDED, "wounded mode")
	assert_eq(_player.try_shout(), 0, "no shouting while wounded")
	_player.revive()
	assert_eq(_player.mode, PlayerController.Mode.NORMAL, "back on his feet")
	assert_near(_player.health.health, _player.tuning.revive_health, 0.001, "revive health")


func test_prompt_shows_cuff_for_kneeling_suspect() -> void:
	var suspect: TestSuspect = _spawn(Vector3(0.0, 0.0, -1.2), 1.0)
	suspect.arrestable.force_state(ArrestableComponent.State.KNEELING)
	var prompts: Array[String] = []
	_player.prompt_changed.connect(func(_a: StringName, key: String) -> void: prompts.append(key))
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(prompts.has("PLAYER_ACTION_CUFF"), "cuff prompt")
	var text: String = PromptsHud.format_prompt(&"takedown_cuff", "PLAYER_ACTION_CUFF")
	assert_true(text.contains("F") or text.contains("B"), "key label in the prompt: " + text)

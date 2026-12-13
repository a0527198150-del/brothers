extends TestCase
## Behaviour-tree library (core/bt/): sequence, selector, inverter, condition, action, cooldown,
## utility selector, blackboard, runner, distance LOD.


func _const_action(status: BTNode.Status, counter: Array[int] = []) -> BTAction:
	return BTAction.new(func(_bb: BTBlackboard, _d: float) -> int:
		if not counter.is_empty():
			counter[0] += 1
		return status)


func test_sequence_runs_in_order_and_remembers_running_child() -> void:
	var log: Array[String] = []
	var running_left: Array[int] = [2]
	var seq: BTSequence = BTSequence.new("seq")
	seq.add(BTAction.new(func(_bb: BTBlackboard, _d: float) -> int:
		log.append("a")
		return BTNode.Status.SUCCESS))
	seq.add(BTAction.new(func(_bb: BTBlackboard, _d: float) -> int:
		log.append("b")
		running_left[0] -= 1
		return BTNode.Status.RUNNING if running_left[0] > 0 else BTNode.Status.SUCCESS))
	var runner: BTRunner = BTRunner.new(seq)
	assert_eq(runner.tick(0.1), BTNode.Status.RUNNING, "first tick runs")
	assert_eq(runner.tick(0.1), BTNode.Status.SUCCESS, "second tick finishes")
	assert_eq(log, ["a", "b", "b"] as Array[String], "a once, b continued (memory)")


func test_reactive_sequence_rechecks_condition_and_aborts_action() -> void:
	var allowed: Array[bool] = [true]
	var aborted: Array[int] = [0]
	var ticks: Array[int] = [0]
	var seq: BTSequence = BTSequence.new("guarded", true)
	seq.add(BTCondition.new(func(_bb: BTBlackboard) -> bool: return allowed[0], "allowed?"))
	seq.add(BTAction.new(func(_bb: BTBlackboard, _d: float) -> int:
		ticks[0] += 1
		return BTNode.Status.RUNNING, "work", func(_bb: BTBlackboard) -> void: aborted[0] += 1))
	var runner: BTRunner = BTRunner.new(seq)
	assert_eq(runner.tick(0.1), BTNode.Status.RUNNING, "condition true: the action runs")
	assert_eq(runner.tick(0.1), BTNode.Status.RUNNING, "still running")
	allowed[0] = false
	assert_eq(runner.tick(0.1), BTNode.Status.FAILURE, "condition checked again: fails")
	assert_eq(ticks[0], 2, "the action did not run once the condition failed")
	assert_eq(aborted[0], 1, "the running action was aborted")
	var memory: BTSequence = BTSequence.new("memory")
	var gate: Array[bool] = [true]
	memory.add(BTCondition.new(func(_bb: BTBlackboard) -> bool: return gate[0]))
	memory.add(_const_action(BTNode.Status.RUNNING))
	var memory_runner: BTRunner = BTRunner.new(memory)
	memory_runner.tick(0.1)
	gate[0] = false
	assert_eq(memory_runner.tick(0.1), BTNode.Status.RUNNING, "a memory sequence does not re-check")


func test_sequence_fails_on_first_failure() -> void:
	var calls: Array[int] = [0]
	var seq: BTSequence = BTSequence.new()
	seq.add(_const_action(BTNode.Status.FAILURE)).add(_const_action(BTNode.Status.SUCCESS, calls))
	assert_eq(BTRunner.new(seq).tick(0.1), BTNode.Status.FAILURE)
	assert_eq(calls[0], 0, "second child never ticked")


func test_selector_priority_and_abort() -> void:
	var gate: Array[bool] = [false]
	var aborted: Array[int] = [0]
	var high: BTSequence = BTSequence.new("high")
	high.add(BTCondition.new(func(_bb: BTBlackboard) -> bool: return gate[0]))
	high.add(_const_action(BTNode.Status.SUCCESS))
	var low: BTAction = BTAction.new(func(_bb: BTBlackboard, _d: float) -> int: return BTNode.Status.RUNNING,
			"low", func(_bb: BTBlackboard) -> void: aborted[0] += 1)
	var sel: BTSelector = BTSelector.new("root")
	sel.add(high).add(low)
	var runner: BTRunner = BTRunner.new(sel)
	assert_eq(runner.tick(0.1), BTNode.Status.RUNNING, "low runs while the gate is closed")
	assert_eq(runner.get_running_path(), "root/low", "running path")
	gate[0] = true
	assert_eq(runner.tick(0.1), BTNode.Status.SUCCESS, "high wins")
	assert_eq(aborted[0], 1, "the running low branch was aborted once")
	assert_false(low.running, "low no longer running")


func test_selector_fails_when_all_fail() -> void:
	var sel: BTSelector = BTSelector.new()
	sel.add(_const_action(BTNode.Status.FAILURE)).add(_const_action(BTNode.Status.FAILURE))
	assert_eq(BTRunner.new(sel).tick(0.1), BTNode.Status.FAILURE)


func test_inverter_and_condition() -> void:
	var yes: BTCondition = BTCondition.new(func(_bb: BTBlackboard) -> bool: return true)
	assert_eq(BTRunner.new(BTInverter.new(yes)).tick(0.1), BTNode.Status.FAILURE)
	var no: BTCondition = BTCondition.new(func(_bb: BTBlackboard) -> bool: return false)
	assert_eq(BTRunner.new(BTInverter.new(no)).tick(0.1), BTNode.Status.SUCCESS)
	assert_eq(BTRunner.new(BTInverter.new(_const_action(BTNode.Status.RUNNING))).tick(0.1), BTNode.Status.RUNNING)
	assert_eq(BTRunner.new(BTCondition.new()).tick(0.1), BTNode.Status.FAILURE, "no predicate = failure")


func test_cooldown_uses_blackboard_time() -> void:
	var calls: Array[int] = [0]
	var cooldown: BTCooldown = BTCooldown.new(_const_action(BTNode.Status.SUCCESS, calls), 1.0)
	var runner: BTRunner = BTRunner.new(cooldown)
	assert_eq(runner.tick(0.1), BTNode.Status.SUCCESS)
	for i: int in 9:
		assert_eq(runner.tick(0.1), BTNode.Status.FAILURE, "cooling at tick %d" % i)
	assert_eq(calls[0], 1, "child ran once during the cooldown")
	assert_eq(runner.tick(0.2), BTNode.Status.SUCCESS, "ready again after 1 s")
	assert_eq(calls[0], 2)


func test_cooldown_only_after_success_retries_failures() -> void:
	var calls: Array[int] = [0]
	var cooldown: BTCooldown = BTCooldown.new(_const_action(BTNode.Status.FAILURE, calls), 5.0)
	cooldown.only_after_success = true
	var runner: BTRunner = BTRunner.new(cooldown)
	runner.tick(0.1)
	runner.tick(0.1)
	assert_eq(calls[0], 2, "failures do not start the cooldown")


func test_utility_selector_picks_highest_and_switches() -> void:
	var weights: Array[float] = [0.2, 0.9, 0.5]
	var aborted: Array[int] = [0, 0, 0]
	var util: BTUtilitySelector = BTUtilitySelector.new("choose")
	for i: int in 3:
		var index: int = i
		util.add_scored(BTAction.new(func(_bb: BTBlackboard, _d: float) -> int: return BTNode.Status.RUNNING,
				"c%d" % i, func(_bb: BTBlackboard) -> void: aborted[index] += 1),
				func(_bb: BTBlackboard) -> float: return weights[index])
	var runner: BTRunner = BTRunner.new(util)
	runner.tick(0.1)
	assert_eq(util.last_choice, 1, "highest score wins")
	assert_eq(util.last_scores.size(), 3, "scores kept")
	weights[2] = 1.5
	runner.tick(0.1)
	assert_eq(util.last_choice, 2, "new best")
	assert_eq(aborted[1], 1, "old choice aborted")
	util.commit_while_running = true
	weights[0] = 9.0
	runner.tick(0.1)
	assert_eq(util.last_choice, 2, "committed while running")


func test_utility_pick_best_ties_and_floor() -> void:
	var scores: Array[float] = [0.5, 0.5, 0.1]
	assert_eq(BTUtilitySelector.pick_best(scores), 0, "tie goes to the first")
	assert_eq(BTUtilitySelector.pick_best(scores, 0.6), -1, "nothing above the floor")
	var empty: Array[float] = []
	assert_eq(BTUtilitySelector.pick_best(empty), -1)


func test_blackboard_typed_getters() -> void:
	var bb: BTBlackboard = BTBlackboard.new()
	bb.set_value(&"f", 2.5)
	bb.set_value(&"i", 3)
	bb.set_value(&"b", true)
	bb.set_value(&"v", Vector3(1, 2, 3))
	bb.set_value(&"s", "flee")
	assert_near(bb.get_float(&"f"), 2.5, 0.0001)
	assert_near(bb.get_float(&"i"), 3.0, 0.0001, "int as float")
	assert_eq(bb.get_int(&"i"), 3)
	assert_true(bb.get_bool(&"b"))
	assert_eq(bb.get_vector3(&"v"), Vector3(1, 2, 3))
	assert_eq(bb.get_string_name(&"s"), &"flee")
	assert_eq(bb.get_float(&"missing", 7.0), 7.0, "default")
	assert_false(bb.get_bool(&"f"), "wrong type -> default")
	var node: Node3D = Node3D.new()
	bb.set_value(&"n", node)
	assert_eq(bb.get_node3d(&"n"), node)
	node.free()
	assert_eq(bb.get_node3d(&"n"), null, "freed node -> null")
	bb.erase(&"f")
	assert_false(bb.has(&"f"))


func test_lod_levels_and_intervals() -> void:
	assert_eq(AILod.level_for_distance(10.0), AILod.Level.NEAR)
	assert_eq(AILod.level_for_distance(40.0), AILod.Level.NEAR, "40 m is still near")
	assert_eq(AILod.level_for_distance(80.0), AILod.Level.MID)
	assert_eq(AILod.level_for_distance(121.0), AILod.Level.FAR)
	assert_near(AILod.interval_for_level(AILod.Level.NEAR), 0.1, 0.0001)
	assert_near(AILod.interval_for_level(AILod.Level.MID), 0.5, 0.0001)
	assert_true(AILod.interval_for_level(AILod.Level.FAR) < 0.0, "far = abstract")


func test_lod_tick_counts_over_one_second() -> void:
	var counts: Array[int] = []
	for distance: float in [5.0, 60.0, 300.0]:
		var lod: AILod = AILod.new()
		var thinks: int = 0
		for frame: int in 60:
			if lod.update(1.0 / 60.0, distance):
				lod.take_think_delta()
				thinks += 1
		counts.append(thinks)
	assert_true(counts[0] >= 9 and counts[0] <= 10, "near ~10 thinks per second, got %d" % counts[0])
	assert_eq(counts[1], 2, "mid 2 thinks per second")
	assert_eq(counts[2], 0, "far: no thinking")


func test_lod_think_delta_is_capped() -> void:
	var lod: AILod = AILod.new()
	for frame: int in 600:
		lod.update(1.0 / 60.0, 500.0)
	assert_true(lod.update(1.0 / 60.0, 5.0), "thinks when it comes back near")
	assert_near(lod.take_think_delta(), AILod.MAX_THINK_DELTA_S, 0.0001, "capped delta")

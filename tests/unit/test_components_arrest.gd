extends TestCase
## ArrestableComponent, ArrestTuning and HoldTimer: cuff hold timing, tackle range, kids, shout responses.

const FRAME_S: float = 1.0 / 60.0


func _make(is_child: bool = false, surrender: float = 1.0) -> ArrestableComponent:
	var comp: ArrestableComponent = ArrestableComponent.new()
	comp.is_child = is_child
	comp.surrender_chance = surrender
	comp.tuning = ArrestTuning.new()
	comp.rng.seed = 1234
	return comp


func _hold_until_done(comp: ArrestableComponent, max_s: float) -> float:
	var held: float = 0.0
	while held < max_s:
		held += FRAME_S
		if comp.advance_cuff(FRAME_S):
			return held
	return -1.0


func test_hold_timer_completes_on_time() -> void:
	var timer: HoldTimer = HoldTimer.new(1.5)
	timer.start()
	var frames: int = 0
	var done: bool = false
	while not done and frames < 200:
		frames += 1
		done = timer.advance(FRAME_S)
	assert_eq(frames, 90, "1.5 s at 60 fps")
	assert_false(timer.active, "inactive after completion")
	timer.start()
	timer.advance(0.5)
	timer.cancel()
	assert_near(timer.get_ratio(), 0.0, 0.0001, "cancel resets")


func test_cuff_needs_kneeling_or_down() -> void:
	var comp: ArrestableComponent = _make()
	assert_false(comp.can_be_cuffed(), "free suspect cannot be cuffed")
	assert_false(comp.begin_cuff(), "begin refused while free")
	comp.receive_shout(Vector3.ZERO, false)
	assert_eq(comp.state, ArrestableComponent.State.SURRENDERED, "surrenders at chance 1")
	assert_false(comp.can_be_cuffed(), "hands up is not enough (on the knees or on the ground)")
	comp.receive_shout(Vector3.ZERO, true)
	assert_eq(comp.state, ArrestableComponent.State.KNEELING, "second shout: on the knees")
	assert_true(comp.can_be_cuffed(), "kneeling can be cuffed")
	comp.free()


func test_cuff_hold_takes_one_and_a_half_seconds() -> void:
	var comp: ArrestableComponent = _make()
	comp.force_state(ArrestableComponent.State.KNEELING)
	var arrested_count: Array[int] = [0]
	comp.arrested.connect(func() -> void: arrested_count[0] += 1)
	assert_true(comp.begin_cuff(), "cuffing starts")
	assert_near(comp.get_cuff_duration(), Constants.HOLD_CUFF_S, 0.0001, "1.5 s from Constants")
	var held: float = _hold_until_done(comp, 3.0)
	assert_near(held, Constants.HOLD_CUFF_S, FRAME_S + 0.001, "done after 1.5 s")
	assert_eq(comp.state, ArrestableComponent.State.CUFFED, "cuffed")
	assert_eq(arrested_count[0], 1, "arrested emitted once")
	assert_true(comp.is_arrested(), "is_arrested")
	comp.free()


func test_release_restarts_cuffing() -> void:
	var comp: ArrestableComponent = _make()
	comp.force_state(ArrestableComponent.State.KNEELING)
	comp.begin_cuff()
	for i: int in 60:
		comp.advance_cuff(FRAME_S)
	comp.cancel_cuff()
	assert_false(comp.is_being_cuffed(), "cancelled")
	assert_eq(comp.state, ArrestableComponent.State.KNEELING, "still kneeling")
	comp.begin_cuff()
	var held: float = _hold_until_done(comp, 3.0)
	assert_near(held, Constants.HOLD_CUFF_S, FRAME_S + 0.001, "full time again after letting go")
	comp.free()


func test_tackle_then_quick_cuff() -> void:
	var comp: ArrestableComponent = _make(false, 0.0)
	comp.receive_shout(Vector3.ZERO, false)
	assert_eq(comp.state, ArrestableComponent.State.FLEEING, "runs at chance 0")
	assert_true(comp.can_be_tackled(), "a runner can be tackled")
	comp.apply_tackle(true)
	assert_eq(comp.state, ArrestableComponent.State.DOWN, "down after a good tackle")
	assert_near(comp.get_cuff_duration(), comp.tuning.cuff_hold_after_tackle_s, 0.0001, "one second after tackle")
	comp.begin_cuff()
	var held: float = _hold_until_done(comp, 3.0)
	assert_near(held, 1.0, FRAME_S + 0.001, "quick cuff")
	comp.free()


func test_down_time_then_kneels() -> void:
	var comp: ArrestableComponent = _make(false, 0.0)
	comp.force_state(ArrestableComponent.State.FLEEING)
	comp.apply_tackle(true)
	comp.tick(comp.tuning.tackle_down_s - 0.1)
	assert_eq(comp.state, ArrestableComponent.State.DOWN, "still down before 4 s")
	comp.tick(0.2)
	assert_eq(comp.state, ArrestableComponent.State.KNEELING, "gets up to the knees after 4 s")
	comp.free()


func test_failed_tackle_keeps_running() -> void:
	var comp: ArrestableComponent = _make(false, 0.0)
	comp.force_state(ArrestableComponent.State.FLEEING)
	comp.apply_tackle(false)
	assert_eq(comp.state, ArrestableComponent.State.FLEEING, "missed tackle: still running")
	comp.free()


func test_tackle_chance_by_distance() -> void:
	var tuning: ArrestTuning = ArrestTuning.new()
	assert_near(tuning.get_tackle_chance(1.0), 0.95, 0.0001, "up to 1.5 m")
	assert_near(tuning.get_tackle_chance(1.8), 0.75, 0.0001, "up to 2 m")
	assert_near(tuning.get_tackle_chance(2.4), 0.5, 0.0001, "up to 2.5 m")
	assert_near(tuning.get_tackle_chance(2.6), 0.0, 0.0001, "out of range")
	assert_near(tuning.tackle_range_m, 2.5, 0.0001, "range 2.5 m")


func test_kids_never_tackled_or_cuffed() -> void:
	var kid: ArrestableComponent = _make(true, 1.0)
	var stepped: Array[int] = [0]
	kid.stepped_back.connect(func(_from: Vector3) -> void: stepped[0] += 1)
	assert_false(kid.can_be_tackled(), "no tackle on a kid")
	assert_false(kid.can_be_cuffed(), "no cuffs on a kid")
	var response: ArrestableComponent.ShoutResponse = kid.receive_shout(Vector3.ZERO, false)
	assert_eq(response, ArrestableComponent.ShoutResponse.STEP_BACK, "a shout only makes him step back")
	assert_eq(stepped[0], 1, "stepped_back emitted")
	assert_eq(kid.state, ArrestableComponent.State.FREE, "kid stays free")
	kid.apply_tackle(true)
	assert_eq(kid.state, ArrestableComponent.State.FREE, "tackle ignored")
	kid.force_state(ArrestableComponent.State.KNEELING)
	assert_eq(kid.state, ArrestableComponent.State.FREE, "cannot be forced to kneel")
	assert_false(kid.begin_cuff(), "begin_cuff refused")
	kid.free()


func test_surrendered_may_flee_on_approach() -> void:
	var comp: ArrestableComponent = _make()
	comp.tuning.flee_on_approach_chance = 1.0
	comp.receive_shout(Vector3.ZERO, false)
	assert_false(comp.notify_officer_approach(10.0), "too far: nothing")
	assert_true(comp.notify_officer_approach(3.0), "close: runs at chance 1")
	assert_eq(comp.state, ArrestableComponent.State.FLEEING, "fleeing")
	var calm: ArrestableComponent = _make()
	calm.tuning.flee_on_approach_chance = 0.0
	calm.receive_shout(Vector3.ZERO, false)
	assert_false(calm.notify_officer_approach(2.0), "chance 0: stays")
	comp.free()
	calm.free()

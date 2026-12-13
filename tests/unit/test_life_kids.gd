extends TestCase
## LIFE kids and pedestrians: court hours (no boys after 19:30), kids never arrestable, the lookout
## whistles and runs from a police car, boys walking with men go home at curfew, men and boys only.


func test_court_hours_no_boys_after_curfew() -> void:
	var court: BasketballCourt = BasketballCourt.new()
	court.hour_override = 16.0
	add_child(court)
	court.set_process(false)
	assert_eq(court.get_boy_count(), LifeTuning.get_default().court_boy_count, "boys play at 16:00")
	assert_false(court.is_open_hour(19.5), "closed at 19:30")
	assert_false(court.is_open_hour(7.5), "closed before 08:00")
	assert_true(court.is_open_hour(8.0), "open at 08:00")
	court.hour_override = 19.6
	for i: int in 30 * 30:
		court.update_court(1.0 / 30.0)
	assert_eq(court.get_boy_count(), 0, "no boys after 19:30")
	court.hour_override = 23.0
	court.update_court(0.5)
	assert_eq(court.get_boy_count(), 0, "still none at night")
	court.hour_override = 6.0
	court.update_court(0.5)
	assert_eq(court.get_boy_count(), 0, "none early in the morning")
	court.hour_override = 9.0
	court.update_court(0.5)
	assert_true(court.get_boy_count() > 0, "they come back in the morning")
	court.free()


func test_court_ball_moves() -> void:
	var court: BasketballCourt = BasketballCourt.new()
	court.hour_override = 12.0
	add_child(court)
	court.set_process(false)
	var start: Vector3 = court.ball.position
	var moved: float = 0.0
	for i: int in 30 * 12:
		court.update_court(1.0 / 30.0)
		moved = maxf(moved, court.ball.position.distance_to(start))
		assert_true(court.ball.position.y >= BasketballCourt.SLAB_HEIGHT, "ball never under the court")
	assert_true(moved > 1.0, "the ball is played (%.1f m)" % moved)
	court.free()


func test_kids_never_arrestable() -> void:
	var court: BasketballCourt = BasketballCourt.new()
	court.hour_override = 12.0
	add_child(court)
	var lookout: GangLookout = GangLookout.new()
	lookout.hour_override = 12.0
	add_child(lookout)
	var comps: Array[ArrestableComponent] = [lookout.arrest]
	for b: BasketballCourt.Boy in court.boys:
		comps.append(b.arrest)
	assert_true(comps.size() > 1, "boys found")
	for comp: ArrestableComponent in comps:
		assert_true(comp.is_child, "is a child")
		assert_false(comp.can_be_tackled(), "never tackled")
		assert_false(comp.can_be_cuffed(), "never cuffed")
		comp.force_state(ArrestableComponent.State.CUFFED)
		assert_eq(comp.state, ArrestableComponent.State.FREE, "stays free")
		assert_true(comp.body.is_in_group(&"kids"), "in the kids group")
		assert_eq((comp.body as HumanModel).look.age, HumanLook.Age.BOY, "a boy")
	court.free()
	lookout.free()


func test_lookout_whistles_and_runs() -> void:
	var lookout: GangLookout = GangLookout.new()
	lookout.hour_override = 14.0
	add_child(lookout)
	lookout.set_process(false)
	var police: Node3D = Node3D.new()
	add_child(police)
	police.global_position = Vector3(80.0, 0.0, 0.0)
	lookout.watch_targets = [police]
	var whistles: Array[Vector3] = []
	lookout.whistled.connect(func(p: Vector3) -> void: whistles.append(p))
	for i: int in 10:
		lookout.update_lookout(0.1)
	assert_eq(lookout.state, GangLookout.State.WATCH, "watching while the police is far")
	police.global_position = Vector3(20.0, 0.0, 0.0)
	for i: int in 5:
		lookout.update_lookout(0.1)
	assert_eq(whistles.size(), 1, "whistled once")
	for i: int in 10:
		lookout.update_lookout(0.1)
	assert_eq(lookout.state, GangLookout.State.RUN, "running")
	assert_true(lookout.model.position.x < 0.0, "runs away from the police car")
	for i: int in 200:
		lookout.update_lookout(0.1)
	assert_eq(lookout.state, GangLookout.State.AWAY, "gone")
	assert_false(lookout.is_on_street(), "not on the street")
	lookout.free()
	police.free()


func test_lookout_not_out_after_curfew() -> void:
	var lookout: GangLookout = GangLookout.new()
	lookout.hour_override = 20.0
	add_child(lookout)
	lookout.update_lookout(0.1)
	assert_false(lookout.is_on_street(), "no lookout boy after 19:30")
	lookout.hour_override = 10.0
	lookout.update_lookout(0.1)
	assert_true(lookout.is_on_street(), "back by day")
	lookout.free()


func test_crowd_men_and_boys_and_curfew() -> void:
	var crowd: PedestrianCrowd = PedestrianCrowd.new()
	crowd.hour_override = 11.0
	add_child(crowd)
	crowd.set_physics_process(false)
	crowd.spawn(15, 3)
	assert_eq(crowd.get_man_count(), 15, "15 men")
	assert_true(crowd.get_boy_count() > 0, "some boys walk with a man by day")
	for p: PedestrianCrowd.Ped in crowd.peds:
		var look: HumanLook = p.model.look
		assert_eq(look.outfit, HumanLook.Outfit.CIVILIAN, "civilian clothes")
		if p.is_boy:
			assert_eq(look.age, HumanLook.Age.BOY, "boy look")
			assert_not_null(p.leader, "a boy walks with a man")
			assert_true(p.arrest != null and p.arrest.is_child, "boy is a child for the arrest rules")
		else:
			assert_eq(look.age, HumanLook.Age.ADULT, "man look")
	crowd.hour_override = 19.75
	for i: int in 30 * 12:
		crowd.step(1.0 / 30.0)
	assert_eq(crowd.get_boy_count(), 0, "no boys on the street after 19:30")
	assert_eq(crowd.get_man_count(), 15, "the men stay")
	crowd.free()


func test_crowd_steps_aside_for_shout_and_lod() -> void:
	var crowd: PedestrianCrowd = PedestrianCrowd.new()
	crowd.hour_override = 21.0
	add_child(crowd)
	crowd.set_physics_process(false)
	crowd.spawn(10, 4)
	var p: PedestrianCrowd.Ped = crowd.peds[0]
	p.state = PedestrianCrowd.PedState.WALK
	var asides: Array[Vector3] = []
	crowd.person_stepped_aside.connect(func(pos: Vector3) -> void: asides.append(pos))
	crowd.notify_shout(p.pos + Vector3(3.0, 0.0, 0.0), 10.0)
	assert_eq(p.state, PedestrianCrowd.PedState.STEP_ASIDE, "steps aside at a shout")
	assert_true(asides.size() >= 1, "signal sent")
	var eye: Node3D = Node3D.new()
	add_child(eye)
	crowd.player = eye
	var far: PedestrianCrowd.Ped = crowd.peds[1]
	far.pos = Vector3(5000.0, 0.0, 0.0)
	var mid: PedestrianCrowd.Ped = crowd.peds[2]
	mid.pos = Vector3(80.0, 0.15, 8.0)
	crowd.step(0.3)
	assert_eq(far.lod, PedestrianCrowd.Lod.FAR, "far person is abstract")
	assert_false(far.model.visible, "far person not drawn")
	assert_eq(mid.lod, PedestrianCrowd.Lod.MID, "person at 80 m thinks every 0.5 s")
	assert_near(mid.model.anim_interval_s, LifeTuning.get_default().mid_anim_interval_s, 0.001, "and animates at 10 fps")
	crowd.free()
	eye.free()

extends StationWorldCase
## The player's body: energy from sleep and work, an hour in the gym, stamina in a chase on foot, toughness of high ranks.


func test_energy_goes_down_outside_and_sleep_brings_it_back() -> void:
	var form: PlayerForm = StationOps.form
	assert_near(form.energy, 100.0, 0.01)
	form.at_station = false
	form.tick(StationData.now_hours())
	form.tick(StationData.now_hours() + 12.0)
	assert_near(form.energy, 70.0, 0.1, "a day of work")
	form.energy = 20.0
	StationOps.rest_until(7.0)
	assert_near(form.energy, 70.0, 0.1, "the camp bed fills to 70")
	EconomySystem.owned_items[&"studio_apartment"] = 1
	StationOps.rest_until(7.0)
	assert_near(form.energy, 100.0, 0.1, "his own room fills it all")


func test_rank_training_and_tiredness_change_the_stamina() -> void:
	var form: PlayerForm = StationOps.form
	set_rank(1)
	assert_near(form.get_max_stamina(), 100.0, 0.01)
	set_rank(2)
	assert_near(form.get_max_stamina(), 110.0, 0.01, "rank 2: a tenth more")
	assert_false(StationOps.train_in_gym(), "no gym yet")
	complete(&"m_0_4")
	set_rank(5)
	give_money(50000)
	assert_eq(StationOps.buy(&"gym"), &"")
	pass_hours(30.0)
	form.energy = 100.0
	assert_true(StationOps.train_in_gym(), "an hour of training")
	assert_false(StationOps.train_in_gym(), "once a day")
	assert_true(form.get_max_stamina() > 119.0, "stronger today: %.1f" % form.get_max_stamina())
	var kept: Dictionary = through_json(form.get_state())
	form.trained_day = 0
	form.energy = 12.0
	var weak: float = form.get_max_stamina()
	assert_true(weak < 80.0, "a tired man runs less: %.1f" % weak)
	form.apply_state(kept)
	assert_true(form.has_trained_today() and form.energy > 90.0, "saved")


func test_a_sprint_ends_and_comes_back() -> void:
	await spawn_world()
	var body: PlayerCondition = link.get_node(^"PlayerCondition")
	body.set_physics_process(false)
	body.step(0.01)
	var player: PlayerController = world.player
	player.set_physics_process(false)
	var fast: float = player.tuning.sprint_speed
	player.sprinting = true
	player.velocity = Vector3(0.0, 0.0, fast)
	var seconds: float = 0.0
	while not body.tired and seconds < 60.0:
		body.step(0.1)
		seconds += 0.1
	assert_true(seconds > 7.0 and seconds < 14.0, "he sprints for %.1f s" % seconds)
	assert_true(player.tuning.sprint_speed < fast * 0.7, "then he only jogs")
	assert_true(body.bar.alpha > 0.9 and body.bar.low, "the line at the bottom is gold")
	player.sprinting = false
	player.velocity = Vector3.ZERO
	for _n: int in 25:
		body.step(0.1)
	assert_false(body.tired, "two breaths and he runs again")
	assert_near(player.tuning.sprint_speed, fast, 0.001)
	RankSystem.rank = 15
	body._apply_toughness()
	assert_near(player.health.max_health, 115.0, 0.01, "a hard man at rank 15")

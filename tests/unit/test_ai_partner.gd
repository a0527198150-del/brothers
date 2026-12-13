extends TestCase
## Partners (Rafi, Meir, recruited officers) with the real PlayerController: follow, radio orders with
## marks and reports, Y / N before a chase, cover and suppressing fire that a kid in the line blocks,
## "don't shoot", hit -> kneel 20 s -> back (never dies), reviving the wounded player in time by
## difficulty, arresting a marked suspect, taking a prisoner to the car, riding in the car.

const DT: float = 1.0 / 60.0

var _world: Node3D
var _player: PlayerController
var _old_difficulty: int = 1


func before_each() -> void:
	_world = Node3D.new()
	add_child(_world)
	AIPlayground.make_ground(_world, 140.0)
	_player = AIPlayground.make_player(_world, Vector3.ZERO, false)
	_old_difficulty = GameState.difficulty
	RadioSystem.reset()


func after_each() -> void:
	GameState.difficulty = _old_difficulty
	RadioSystem.reset()
	remove_child(_world)
	_world.queue_free()
	_world = null
	_player = null


func _partner(id: StringName, at: Vector3) -> Partner:
	var partner: Partner = ActorFactory.spawn_partner(id, _world, at)
	partner.set_manual_step(true)
	return partner


func _suspect(config: Dictionary) -> Suspect:
	var suspect: Suspect = ActorFactory.spawn_suspect(config, _world)
	suspect.set_manual_step(true)
	return suspect


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _sim(actors: Array, seconds: float) -> void:
	for i: int in int(ceil(seconds / DT)):
		for actor: Variant in actors:
			if is_instance_valid(actor):
				actor.call("step", DT)


func _reports(partner: Partner) -> Array[String]:
	var keys: Array[String] = []
	partner.reported.connect(func(_p: Partner, key: String) -> void: keys.append(key))
	return keys


func test_follows_the_player() -> void:
	var rafi: Partner = _partner(PartnerProfile.RAFI, Vector3(12.0, 0.0, 10.0))
	await _settle()
	_sim([rafi], 6.0)
	var distance: float = rafi.global_position.distance_to(_player.global_position)
	assert_true(distance < 4.5, "Rafi caught up with the player (%.1f m)" % distance)
	assert_eq(rafi.order, Partner.ORDER_FOLLOW, "default order: follow")


func test_move_to_mark_by_radio_and_reports_in_position() -> void:
	var rafi: Partner = _partner(PartnerProfile.RAFI, Vector3(-1.5, 0.0, 2.0))
	await _settle()
	var keys: Array[String] = _reports(rafi)
	RadioSystem.place_mark(Vector3(10.0, 0.0, -10.0))
	assert_true(RadioSystem.send_command(&"rafi", Partner.ORDER_MOVE_TO), "the wheel command goes out")
	assert_eq(rafi.order, Partner.ORDER_MOVE_TO, "Rafi took the order")
	_sim([rafi], 8.0)
	assert_true(rafi.global_position.distance_to(Vector3(10.0, 0.0, -10.0)) < 1.6, "at the mark")
	assert_true(keys.has("AI_PARTNER_IN_POSITION"), "reported in position")
	RadioSystem.send_command(&"partners", Partner.ORDER_FOLLOW)
	assert_eq(rafi.order, Partner.ORDER_FOLLOW, "follow me again")


func test_wheel_partners_group_is_rafi_and_meir_only() -> void:
	var rafi: Partner = _partner(PartnerProfile.RAFI, Vector3(-1.5, 0.0, 2.0))
	var officer: Partner = _partner(&"officer_4", Vector3(1.5, 0.0, 2.0))
	await _settle()
	assert_true(rafi.is_addressed(&"partners") and rafi.is_addressed(&"all") and rafi.is_addressed(&"rafi"),
			"Rafi hears partners, all and his own id")
	assert_false(rafi.is_addressed(&"meir"), "not Meir's orders")
	assert_true(officer.is_addressed(&"all") and officer.is_addressed(&"officer_4"), "a recruit hears all and his own id")
	assert_false(officer.is_addressed(&"partners"), "a recruit is not one of the two partners")
	RadioSystem.place_mark(Vector3(10.0, 0.0, -10.0))
	RadioSystem.send_command(&"partners", Partner.ORDER_MOVE_TO)
	assert_eq(rafi.order, Partner.ORDER_MOVE_TO, "Rafi goes")
	assert_eq(officer.order, Partner.ORDER_FOLLOW, "the recruit keeps his order")


func test_hit_kneels_20_s_then_comes_back() -> void:
	var meir: Partner = _partner(PartnerProfile.MEIR, Vector3(2.0, 0.0, 2.0))
	await _settle()
	var keys: Array[String] = _reports(meir)
	meir.take_hit(500.0)
	assert_true(meir.health.is_wounded, "down at 0")
	assert_near(meir.hit_left_s, Partner.HIT_KNEEL_S, 0.01, "kneels 20 s")
	_sim([meir], 10.0)
	assert_eq(meir.model.pose, HumanModel.Pose.KNEEL_WORK, "still kneeling after 10 s")
	_sim([meir], 10.5)
	assert_false(meir.health.is_wounded, "back up after 20 s")
	assert_near(meir.health.health, meir.health.max_health, 0.01, "full health")
	assert_true(keys.has("AI_PARTNER_HIT") and keys.has("AI_PARTNER_BACK"), "said both lines")
	assert_true(is_instance_valid(meir) and meir.is_inside_tree(), "never dies")


func test_revive_time_and_health_follow_difficulty() -> void:
	var expected: Array[Vector2] = [Vector2(60.0, 60.0), Vector2(30.0, 40.0), Vector2(15.0, 25.0)]
	for level: int in 3:
		GameState.difficulty = level
		assert_near(Partner.revive_time_limit(), expected[level].x, 0.01, "time limit, difficulty %d" % level)
		assert_near(Partner.revive_health(), expected[level].y, 0.01, "health after help, difficulty %d" % level)


func test_runs_to_help_the_wounded_player_up() -> void:
	GameState.difficulty = 1
	var rafi: Partner = _partner(PartnerProfile.RAFI, Vector3(-12.0, 0.0, 8.0))
	await _settle()
	var revived: Array[bool] = []
	rafi.player_revived.connect(func(_p: Partner) -> void: revived.append(true))
	_player.health.take_damage(500.0)
	assert_true(_player.health.is_wounded, "player wounded")
	_sim([rafi], 8.0)
	assert_eq(revived.size(), 1, "Rafi got there and helped him up")
	assert_false(_player.health.is_wounded, "player up again")
	assert_near(_player.health.health, 40.0, 0.5, "40 health on normal")


func test_too_far_to_help_in_time_on_hard() -> void:
	GameState.difficulty = 2
	var rafi: Partner = _partner(PartnerProfile.RAFI, Vector3(-120.0, 0.0, 0.0))
	await _settle()
	_player.health.take_damage(500.0)
	_sim([rafi], 16.0)
	assert_true(_player.health.is_wounded, "120 m away: no help within 15 s (the hospital takes over)")


func test_arrests_a_marked_suspect() -> void:
	var meir: Partner = _partner(PartnerProfile.MEIR, Vector3(2.0, 0.0, 0.0))
	var thief: Suspect = _suspect({"archetype": &"thief", "position": Vector3(2.0, 0.0, -7.0), "id": &"thief_a"})
	await _settle()
	RadioSystem.place_mark(thief.global_position, thief.suspect_id, &"person")
	assert_true(RadioSystem.send_command(&"meir", Partner.ORDER_ARREST), "arrest the marked one")
	assert_eq(meir.order_target, thief, "Meir found the marked man")
	var cuffed: Array[Node3D] = []
	meir.suspect_cuffed.connect(func(_p: Partner, who: Node3D) -> void: cuffed.append(who))
	for i: int in 40:
		_sim([meir, thief], 1.0)
		if thief.arrestable.state == ArrestableComponent.State.CUFFED:
			break
	assert_eq(thief.arrestable.state, ArrestableComponent.State.CUFFED, "the thief is cuffed")
	assert_eq(cuffed.size(), 1, "reported the arrest")


func test_asks_before_chasing_a_runner_and_goes_on_yes() -> void:
	var rafi: Partner = _partner(PartnerProfile.RAFI, Vector3(-1.5, 0.0, 2.0))
	var meir: Partner = _partner(PartnerProfile.MEIR, Vector3(1.5, 0.0, 2.0))
	var runner: Suspect = _suspect({"archetype": &"gang_member", "courage": 0.1, "severe_crime": true, "position": Vector3(0.0, 0.0, -9.0)})
	await _settle()
	_player.try_shout()
	assert_eq(runner.mode, Suspect.Mode.FLEE_FOOT, "he runs")
	_sim([rafi, meir, runner], 0.3)
	assert_true(rafi.last_request_id > 0 or meir.last_request_id > 0, "a partner asks first")
	assert_true(RadioSystem.has_active_request(), "Y / N is open")
	assert_eq(RadioSystem.pending_requests.size(), 0, "only one question for one runner")
	if meir.last_request_id > 0:
		var swap: Partner = rafi
		rafi = meir
		meir = swap
	assert_eq(rafi.order, Partner.ORDER_FOLLOW, "no chase before the answer")
	RadioSystem.answer_request(true)
	assert_eq(rafi.order, Partner.ORDER_PURSUE, "Y: he goes after him")
	assert_eq(rafi.order_target, runner, "after the runner")


func test_low_discipline_officer_goes_alone() -> void:
	var officer: Partner = null
	for n: int in 60:
		var profile: PartnerProfile = PartnerProfile.for_id(StringName("officer_%d" % n))
		if profile.discipline <= 3:
			officer = _partner(profile.id, Vector3(1.5, 0.0, 2.0))
			break
	assert_not_null(officer, "some recruit has discipline 3 or less")
	if officer == null:
		return
	var runner: Suspect = _suspect({"archetype": &"gang_member", "courage": 0.1, "severe_crime": true, "position": Vector3(0.0, 0.0, -9.0)})
	await _settle()
	_player.try_shout()
	_sim([officer, runner], 0.3)
	assert_eq(officer.order, Partner.ORDER_PURSUE, "low discipline: chases without asking")


func test_takes_cover_and_never_fires_with_a_kid_in_line() -> void:
	AIPlayground.make_box(_world, Vector3(-3.0, 0.0, -3.0), Vector3(1.6, 1.2, 1.0))
	var rafi: Partner = _partner(PartnerProfile.RAFI, Vector3(-2.0, 0.0, -1.0))
	var guard: Suspect = _suspect({"archetype": &"boss_guard", "armed": true, "position": Vector3(-3.0, 0.0, -16.0)})
	guard.config["courage"] = 1.0
	await _settle()
	_player.try_shout()
	assert_eq(guard.mode, Suspect.Mode.FIGHT, "the guard fights")
	rafi.handle_command(Partner.ORDER_COVER_ME, -1)
	_sim([rafi], 2.5)
	assert_true(rafi.model.crouching, "Rafi is down behind cover")
	var kid: KidBrain = ActorFactory.spawn_gang_kid(_world, Vector3(-2.8, 0.0, -9.0))
	kid.set_manual_step(true)
	var blocked: Array[StringName] = []
	rafi.fire_blocked.connect(func(_p: Partner, reason: StringName) -> void: blocked.append(reason))
	rafi.global_position = Vector3(-3.0, 0.0, -2.0)
	rafi._suppress_cooldown_s = 0.0
	var before: int = guard.suppressed_count
	assert_true(before >= 1, "covering fire while in cover")
	assert_false(rafi.try_suppress(guard), "a boy in the line: no shot")
	assert_eq(blocked, [&"kid_in_line"] as Array[StringName], "blocked by the kid rule")
	kid.global_position = Vector3(20.0, 0.0, -9.0)
	await get_tree().physics_frame
	rafi._suppress_cooldown_s = 0.0
	assert_true(rafi.try_suppress(guard), "line clear: suppressing fire")
	assert_eq(guard.suppressed_count, before + 1, "it keeps his head down")
	rafi.handle_command(Partner.COMMAND_HOLD_FIRE, -1)
	rafi._suppress_cooldown_s = 0.0
	assert_false(rafi.try_suppress(guard), "don't shoot: no fire at all")


func test_rides_in_the_car_and_gets_out() -> void:
	var car: StaticBody3D = AIPlayground.make_police_car_stub(_world, Vector3(-5.0, 0.0, -3.0))
	var rafi: Partner = _partner(PartnerProfile.RAFI, Vector3(-2.0, 0.0, 2.0))
	var meir: Partner = _partner(PartnerProfile.MEIR, Vector3(2.0, 0.0, 2.0))
	await _settle()
	ActorFactory.partners_board(get_tree(), car)
	_sim([rafi, meir], 6.0)
	assert_eq(rafi.vehicle, car, "Rafi is in the car")
	assert_eq(meir.vehicle, car, "Meir is in the car")
	assert_false(rafi.visible, "riding (hidden inside)")
	car.global_position = Vector3(30.0, 0.0, -40.0)
	_sim([rafi, meir], 0.2)
	assert_true(rafi.global_position.distance_to(car.global_position) < 0.1, "rides along")
	ActorFactory.partners_leave(get_tree())
	assert_true(rafi.visible and meir.visible, "out of the car")
	assert_true(rafi.global_position.distance_to(car.global_position) < 2.5, "next to his door")
	assert_eq(meir.order, Partner.ORDER_FOLLOW, "follows again")


func test_takes_a_cuffed_suspect_to_the_car() -> void:
	var car: StaticBody3D = AIPlayground.make_police_car_stub(_world, Vector3(-8.0, 0.0, 0.0))
	var meir: Partner = _partner(PartnerProfile.MEIR, Vector3(2.0, 0.0, -4.0))
	var thief: Suspect = _suspect({"archetype": &"thief", "position": Vector3(3.0, 0.0, -6.0)})
	await _settle()
	thief.arrestable.force_state(ArrestableComponent.State.KNEELING)
	thief.arrestable.begin_cuff()
	for i: int in 200:
		if thief.arrestable.advance_cuff(DT):
			break
	_sim([thief], 0.2)
	meir.handle_command(Partner.ORDER_TRANSPORT, -1)
	_sim([meir, thief], 15.0)
	assert_eq(thief.mode, Suspect.Mode.IN_VEHICLE, "Meir put him in the car")
	assert_eq(RearDoorPoint.ensure(car).get_free_seats(), 0, "the seat is taken")


func test_search_building_and_pick_lock() -> void:
	var rafi: Partner = _partner(PartnerProfile.RAFI, Vector3(-2.0, 0.0, 2.0))
	await _settle()
	var keys: Array[String] = _reports(rafi)
	rafi.give_order(Partner.ORDER_SEARCH_BUILDING, Vector3(0.0, 0.0, -20.0))
	_sim([rafi], 40.0)
	assert_true(keys.has("AI_PARTNER_BUILDING_CLEAR"), "walked round the building and reported clean")
	var opened: Array[bool] = []
	rafi.door_opened.connect(func(_p: Partner, _at: Vector3, breached: bool) -> void: opened.append(breached))
	rafi.give_order(Partner.ORDER_PICK_LOCK, rafi.global_position + Vector3(1.0, 0.0, 0.0))
	_sim([rafi], 4.0)
	assert_eq(opened.size(), 0, "a lock takes 6 s")
	_sim([rafi], 4.0)
	assert_eq(opened, [false], "lock open, quietly")


func test_world_link_boards_partners_with_the_player() -> void:
	var fake_world: Node3D = Node3D.new()
	fake_world.add_user_signal("player_entered_vehicle", [{"name": "vehicle", "type": TYPE_OBJECT}])
	fake_world.add_user_signal("player_exited_vehicle", [{"name": "vehicle", "type": TYPE_OBJECT}])
	fake_world.set_meta(&"note", "stand-in for GameWorld")
	_world.add_child(fake_world)
	var link: AIWorldLink = (load("res://actors/officers/ai_world_link.tscn") as PackedScene).instantiate() as AIWorldLink
	fake_world.add_child(link)
	var car: StaticBody3D = AIPlayground.make_police_car_stub(_world, Vector3(-3.0, 0.0, -2.0))
	var rafi: Partner = _partner(PartnerProfile.RAFI, Vector3(-1.5, 0.0, 1.5))
	await _settle()
	link.bind_world(fake_world)
	fake_world.emit_signal("player_entered_vehicle", car)
	_sim([rafi], 4.0)
	assert_eq(rafi.vehicle, car, "Rafi got in with the player")
	fake_world.emit_signal("player_exited_vehicle", car)
	assert_eq(rafi.vehicle, null, "and out again")
	assert_true(rafi.visible, "standing by the car")


func test_spawning_under_a_world_links_its_player_and_police_car() -> void:
	_player.remove_from_group(ActorFactory.PLAYER_GROUP)
	var script: GDScript = GDScript.new()
	script.source_code = "extends Node3D\nvar player: Node3D = null\nvar world_root: Node3D = null\n"
	assert_eq(script.reload(), OK, "stand-in GameWorld script")
	var fake_world: Node3D = Node3D.new()
	fake_world.set_script(script)
	_world.add_child(fake_world)
	var root: Node3D = Node3D.new()
	fake_world.add_child(root)
	fake_world.set(&"player", _player)
	fake_world.set(&"world_root", root)
	var car: PoliceCar = (load("res://vehicles/police_car.tscn") as PackedScene).instantiate() as PoliceCar
	car.position = Vector3(-6.0, 0.6, 4.0)
	root.add_child(car)
	assert_false(car.is_in_group(ActorFactory.POLICE_VEHICLES_GROUP), "the car starts unlinked")
	var meir: Partner = ActorFactory.spawn_partner(PartnerProfile.MEIR, root, Vector3(3.0, 0.0, 3.0))
	meir.set_manual_step(true)
	assert_true(_player.is_in_group(ActorFactory.PLAYER_GROUP), "the world's player was linked")
	assert_true(car.is_in_group(ActorFactory.POLICE_VEHICLES_GROUP), "and its police car")
	await _settle()
	_sim([meir], 3.0)
	assert_true(meir.global_position.distance_to(_player.global_position) < 4.5, "Meir follows him")

extends TestCase
## AI suspects in a small physics world with the real PlayerController: the surrender score decides
## (partE §3.2), flee on foot / by car / hide / fight, tackle and cuff, search (hold E 2 s), escort and
## the rear door, the wounded state, the escape, and the kid trigger block. Simulated time (manual step).

const DT: float = 1.0 / 60.0

var _world: Node3D
var _player: PlayerController


func before_each() -> void:
	_world = Node3D.new()
	add_child(_world)
	AIPlayground.make_ground(_world, 120.0)
	_player = AIPlayground.make_player(_world, Vector3.ZERO, false)
	_player.rng.seed = 5
	if is_instance_valid(RadioSystem):
		RadioSystem.reset()


func after_each() -> void:
	remove_child(_world)
	_world.queue_free()
	_world = null
	_player = null


func _spawn(config: Dictionary) -> Suspect:
	var suspect: Suspect = ActorFactory.spawn_suspect(config, _world)
	suspect.set_manual_step(true)
	return suspect


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _sim(actors: Array, seconds: float) -> void:
	var steps: int = int(ceil(seconds / DT))
	for i: int in steps:
		for actor: Variant in actors:
			if is_instance_valid(actor):
				actor.call("step", DT)


## Moves the player at walking pace (1.6 m/s) while the AI runs (escort follows him).
func _walk_player(to: Vector3, actors: Array) -> void:
	for i: int in 600:
		var offset: Vector3 = to - _player.global_position
		offset.y = 0.0
		if offset.length() < 0.1:
			return
		_player.set_facing_yaw(atan2(-offset.x, -offset.z))
		_player.global_position += offset.normalized() * minf(offset.length(), 1.6 * DT)
		_sim(actors, DT)


func test_thief_with_officers_around_surrenders_then_kneels() -> void:
	var rafi: Partner = ActorFactory.spawn_partner(PartnerProfile.RAFI, _world, Vector3(-1.5, 0.0, 1.0))
	var meir: Partner = ActorFactory.spawn_partner(PartnerProfile.MEIR, _world, Vector3(1.5, 0.0, 1.0))
	rafi.set_manual_step(true)
	meir.set_manual_step(true)
	var thief: Suspect = _spawn({"archetype": &"thief", "position": Vector3(0.0, 0.0, -8.0), "look_seed": 3})
	await _settle()
	assert_eq(_player.try_shout(), 1, "the thief hears the shout")
	assert_eq(thief.choice, Suspect.CHOICE_SURRENDER, "50 + 2 officers (20) + shout (5) = 75 -> surrender")
	assert_eq(thief.arrestable.state, ArrestableComponent.State.SURRENDERED, "hands up")
	_sim([thief], 0.5)
	assert_eq(thief.model.pose, HumanModel.Pose.HANDS_UP, "hands-up pose")
	thief.arrestable.receive_shout(_player.global_position, true)
	_sim([thief], 0.3)
	assert_eq(thief.arrestable.state, ArrestableComponent.State.KNEELING, "second shout: on his knees")
	assert_eq(thief.model.pose, HumanModel.Pose.KNEEL_HANDS_ON_HEAD, "kneeling pose")


func test_armed_professional_fights_unarmed_runner_runs() -> void:
	var guard: Suspect = _spawn({"archetype": &"boss_guard", "armed": true, "position": Vector3(4.0, 0.0, -10.0)})
	var runner: Suspect = _spawn({"archetype": &"gang_member", "courage": 0.2, "severe_crime": true, "position": Vector3(-4.0, 0.0, -10.0)})
	await _settle()
	assert_true(guard.gather_facts(Vector3.ZERO) < 40, "professional + severe + weapon: score under 40")
	assert_eq(guard.decide(Vector3.ZERO), Suspect.CHOICE_FIGHT, "armed and under 40: fights")
	assert_eq(runner.decide(Vector3.ZERO), Suspect.CHOICE_FLEE_FOOT, "unarmed and scared: runs on foot")


func test_flee_on_foot_gets_away_from_the_officer() -> void:
	var runner: Suspect = _spawn({"archetype": &"gang_member", "courage": 0.2, "severe_crime": true, "position": Vector3(0.0, 0.0, -6.0)})
	AIPlayground.make_box(_world, Vector3(0.0, 0.0, -12.0), Vector3(4.0, 2.0, 1.0))
	await _settle()
	_player.try_shout()
	assert_eq(runner.mode, Suspect.Mode.FLEE_FOOT, "runs")
	var start: float = runner.global_position.distance_to(_player.global_position)
	var start_position: Vector3 = runner.global_position
	_sim([runner], 4.0)
	var after: float = runner.global_position.distance_to(_player.global_position)
	assert_true(after > start + 6.0, "further away from the officer (%.1f -> %.1f)" % [start, after])
	assert_true(runner.global_position.distance_to(start_position) > 7.5, "ran on around the crate (%.1f m)" % runner.global_position.distance_to(start_position))
	assert_true(runner.global_position.z < -12.6 or absf(runner.global_position.x) > 2.3, "not stuck in front of the crate")
	assert_true(runner.stamina < float(runner.config["stamina"]), "running uses stamina")


func test_flees_by_car_when_one_is_close() -> void:
	var car: AnimatableBody3D = AnimatableBody3D.new()
	car.sync_to_physics = false
	car.collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.8, 1.4, 4.2)
	shape.shape = box
	shape.position = Vector3(0.0, 0.7, 0.0)
	car.add_child(shape)
	car.position = Vector3(-6.0, 0.0, -12.0)
	car.add_to_group(Suspect.SUSPECT_VEHICLES_GROUP)
	_world.add_child(car)
	var smuggler: Suspect = _spawn({"archetype": &"smuggler", "position": Vector3(-3.0, 0.0, -10.0)})
	await _settle()
	_player.try_shout()
	assert_eq(smuggler.choice, Suspect.CHOICE_FLEE_CAR, "a smuggler near his car runs to it")
	var car_start: Vector3 = car.global_position
	_sim([smuggler], 8.0)
	assert_eq(smuggler.mode, Suspect.Mode.DRIVING, "got in and drives")
	assert_false(smuggler.visible, "inside the car")
	for i: int in 120:
		var driver: GetawayDriver = car.get_node_or_null("GetawayDriver") as GetawayDriver
		if driver != null:
			driver.step(DT)
	assert_true(car.global_position.distance_to(car_start) > 5.0, "the car drives away")


func test_hides_when_a_hiding_spot_is_near() -> void:
	AIPlayground.make_box(_world, Vector3(0.0, 0.0, -14.0), Vector3(3.0, 1.6, 1.0))
	var hider: Suspect = _spawn({"archetype": &"thief", "preferred_flight": &"hide", "severe_crime": true, "courage": 0.3,
			"position": Vector3(0.0, 0.0, -12.0)})
	await _settle()
	_player.try_shout()
	assert_eq(hider.choice, Suspect.CHOICE_HIDE, "prefers hiding and a crate is near")
	_sim([hider], 6.0)
	assert_eq(hider.mode, Suspect.Mode.HIDE, "hiding")
	assert_true(hider.model.crouching, "crouches behind cover")
	_player.global_position = hider.global_position + Vector3(0.0, 0.0, 2.5)
	_sim([hider], 0.5)
	assert_eq(hider.mode, Suspect.Mode.FLEE_FOOT, "found from 2.5 m: he runs")


func test_tackle_cuff_search_escort_and_rear_door() -> void:
	var car: StaticBody3D = AIPlayground.make_police_car_stub(_world, Vector3(-6.0, 0.0, -2.0))
	var runner: Suspect = _spawn({"archetype": &"gang_member", "courage": 0.2, "severe_crime": true, "position": Vector3(0.0, 0.0, -2.0),
			"items": [&"evidence_counterfeit"]})
	await _settle()
	_player.try_shout()
	assert_eq(runner.arrestable.state, ArrestableComponent.State.FLEEING, "runs")
	_player.rng.seed = 1
	assert_true(_player.press_takedown(), "F starts a tackle within 2.5 m")
	for i: int in 40:
		await get_tree().physics_frame
		if runner.arrestable.state == ArrestableComponent.State.DOWN:
			break
	assert_eq(runner.arrestable.state, ArrestableComponent.State.DOWN, "tackled to the ground")
	_sim([runner], 0.1)
	assert_eq(runner.model.pose, HumanModel.Pose.PRONE, "lies on the ground")
	_player.global_position = runner.global_position + Vector3(0.0, 0.0, 0.9)
	assert_true(runner.arrestable.begin_cuff(), "cuffing starts")
	var cuffed: bool = false
	for i: int in 200:
		if runner.arrestable.advance_cuff(DT):
			cuffed = true
			break
	assert_true(cuffed, "cuffed after holding")
	_sim([runner], 0.2)
	assert_eq(runner.mode, Suspect.Mode.CUFFED, "suspect mode cuffed")
	assert_true(runner.handle.enabled, "search / escort prompt is on")
	var found: Array = []
	runner.searched.connect(func(_s: Suspect, items: Array) -> void: found.append_array(items))
	assert_false(runner.handle.begin(_player), "search is a hold")
	var searched_done: bool = false
	for i: int in 200:
		if runner.handle.advance(DT):
			searched_done = true
			break
	assert_true(searched_done, "hold E 2 s finishes the search")
	assert_eq(found, [&"evidence_counterfeit"], "the items were found")
	assert_true(runner.handle.begin(_player), "tap E now: escort")
	assert_eq(runner.mode, Suspect.Mode.ESCORTED, "escorted by the arm")
	var door_spot: Vector3 = car.global_transform * RearDoorPoint.DOOR_OFFSET + Vector3(-0.6, 0.0, 0.0)
	door_spot.y = 0.0
	_walk_player(door_spot, [runner])
	_sim([runner], 1.0)
	var door: RearDoorPoint = car.get_node_or_null("AIRearDoor") as RearDoorPoint
	assert_not_null(door, "the car got a rear-door point")
	assert_true(door != null and door.enabled, "door prompt shows while escorting")
	if door != null:
		door.begin(_player)
	assert_eq(runner.mode, Suspect.Mode.IN_VEHICLE, "put in the car")
	assert_eq(door.get_free_seats() if door != null else -1, 0, "one prisoner per patrol car")


func test_wounded_and_out_of_action() -> void:
	var guard: Suspect = _spawn({"archetype": &"boss_guard", "armed": true, "position": Vector3(0.0, 0.0, -6.0)})
	await _settle()
	guard.take_hit(500.0)
	_sim([guard], 0.3)
	assert_eq(guard.mode, Suspect.Mode.WOUNDED, "wounded, not dead")
	assert_true(guard.bandage.visible, "white bandage icon")
	assert_eq(guard.model.pose, HumanModel.Pose.SIT_WOUNDED, "sits holding his arm")
	assert_true(guard.arrestable.can_be_cuffed(), "cuffed as usual")
	assert_false(guard.try_shoot(_player), "a wounded man does not attack")


func test_kid_in_line_blocks_the_shot() -> void:
	var shooter: Suspect = _spawn({"archetype": &"boss_guard", "armed": true, "may_shoot": true, "position": Vector3(0.0, 0.0, -12.0)})
	var kid: KidBrain = ActorFactory.spawn_gang_kid(_world, Vector3(0.2, 0.0, -6.0))
	kid.set_manual_step(true)
	await _settle()
	var blocked: Array[StringName] = []
	shooter.shot_blocked.connect(func(_s: Suspect, reason: StringName) -> void: blocked.append(reason))
	assert_false(shooter.try_shoot(_player), "no shot with a boy in the line")
	assert_eq(blocked, [&"kid_in_line"] as Array[StringName], "blocked because of the kid")
	assert_eq(shooter.shots_blocked_by_kid, 1, "counted")
	kid.global_position = Vector3(15.0, 0.0, -6.0)
	var fired: Array[bool] = []
	shooter.shot_fired.connect(func(_s: Suspect, _f: Vector3, _t: Vector3, hit: bool) -> void: fired.append(hit))
	shooter.try_shoot(_player)
	assert_eq(fired.size(), 1, "line clear: the shot goes")


func test_escapes_when_far_long_enough() -> void:
	var runner: Suspect = _spawn({"archetype": &"thief", "courage": 0.1, "severe_crime": true, "position": Vector3(0.0, 0.0, -5.0),
			"escape_distance_m": 12.0, "escape_after_s": 1.0})
	await _settle()
	var escaped: Array[bool] = []
	runner.escaped.connect(func(_s: Suspect) -> void: escaped.append(true))
	_player.try_shout()
	_sim([runner], 6.0)
	assert_eq(escaped.size(), 1, "out of reach long enough: escaped")
	assert_eq(runner.mode, Suspect.Mode.ESCAPED, "mode escaped")


func test_player_e_hold_searches_and_tap_escorts() -> void:
	var thief: Suspect = _spawn({"archetype": &"thief", "position": Vector3(0.0, 0.0, -1.2), "items": [&"evidence_fake_bills"]})
	await _settle()
	thief.arrestable.force_state(ArrestableComponent.State.KNEELING)
	thief.arrestable.begin_cuff()
	for i: int in 200:
		if thief.arrestable.advance_cuff(DT):
			break
	_sim([thief], 0.1)
	var found: Array = []
	thief.searched.connect(func(_s: Suspect, items: Array) -> void: found.append_array(items))
	assert_true(_player.press_interact(), "E on the cuffed suspect")
	for i: int in 150:
		if _player.hold_interact(DT):
			break
	assert_eq(found, [&"evidence_fake_bills"], "holding E 2 s searched him")
	assert_true(_player.press_interact(), "E again")
	_player.release_interact()
	assert_eq(thief.mode, Suspect.Mode.ESCORTED, "a short tap: by the arm")
	assert_eq(thief.escort_officer, _player, "the player escorts him")

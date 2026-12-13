extends TestCase
## Gang kids and the "never in the line of fire" rule: the KidSafety geometry, kids are never tackled
## or cuffed, a kid runs from the police and stops within 3 m, talking (E) sends him home or to the
## club and raises trust, and kids are off the street after 19:30.

const DT: float = 1.0 / 60.0

var _world: Node3D
var _player: PlayerController


func before_each() -> void:
	_world = Node3D.new()
	add_child(_world)
	AIPlayground.make_ground(_world, 120.0)
	_player = AIPlayground.make_player(_world, Vector3.ZERO, false)
	RadioSystem.reset()


func after_each() -> void:
	remove_child(_world)
	_world.queue_free()
	_world = null
	_player = null


func _kid(at: Vector3, home: Vector3 = Vector3.ZERO, district: int = -1) -> KidBrain:
	var kid: KidBrain = ActorFactory.spawn_gang_kid(_world, at, district, home)
	kid.hour_override = 12.0
	kid.set_manual_step(true)
	return kid


func _sim(actors: Array, seconds: float) -> void:
	for i: int in int(ceil(seconds / DT)):
		for actor: Variant in actors:
			if is_instance_valid(actor):
				actor.call("step", DT)


func test_line_geometry() -> void:
	var from: Vector3 = Vector3(0.0, 1.4, 0.0)
	var to: Vector3 = Vector3(0.0, 1.0, -20.0)
	assert_true(KidSafety.is_point_near_line(Vector3(0.5, 1.0, -10.0), from, to), "beside the middle of the line")
	assert_true(KidSafety.is_point_near_line(Vector3(0.0, 1.0, -30.0), from, to), "behind the target, where a miss goes")
	assert_false(KidSafety.is_point_near_line(Vector3(0.0, 1.0, -40.0), from, to), "far past the target")
	assert_false(KidSafety.is_point_near_line(Vector3(0.0, 1.0, 3.0), from, to), "behind the shooter")
	assert_false(KidSafety.is_point_near_line(Vector3(4.0, 1.0, -10.0), from, to), "well to the side")
	assert_true(KidSafety.is_point_near_line(Vector3(1.6, 1.0, -18.0), from, to), "the tube widens with distance")


func test_is_kid_in_line_sees_every_boy() -> void:
	var kid: KidBrain = _kid(Vector3(0.3, 0.0, -8.0))
	var court_boy: Node3D = Node3D.new()
	court_boy.add_to_group(KidSafety.KIDS_GROUP)
	court_boy.position = Vector3(10.0, 0.0, -8.0)
	_world.add_child(court_boy)
	assert_true(KidSafety.is_kid_in_line(Vector3(0.0, 1.4, 0.0), Vector3(0.0, 1.0, -16.0)), "the gang kid is in the line")
	assert_true(kid.is_kid_in_line(Vector3(10.0, 1.4, 0.0), Vector3(10.0, 1.0, -16.0)), "a boy from LIFE (group kids) too")
	assert_false(KidSafety.is_kid_in_line(Vector3(-10.0, 1.4, 0.0), Vector3(-10.0, 1.0, -16.0)), "clear line")


func test_kid_is_never_tackled_or_cuffed() -> void:
	var kid: KidBrain = _kid(Vector3(0.0, 0.0, -1.8))
	await get_tree().physics_frame
	assert_false(kid.arrestable.can_be_tackled(), "never tackled")
	assert_false(kid.arrestable.can_be_cuffed(), "never cuffed")
	kid.arrestable.force_state(ArrestableComponent.State.KNEELING)
	assert_false(kid.arrestable.begin_cuff(), "no cuffs even on his knees")
	assert_false(_player.press_takedown(), "F does nothing to a boy")
	assert_eq(kid.arrestable.receive_shout(Vector3.ZERO, false), ArrestableComponent.ShoutResponse.STEP_BACK, "a shout only makes him step back")


func test_runs_from_police_and_stops_within_3_m() -> void:
	var kid: KidBrain = _kid(Vector3(0.0, 0.0, -8.0))
	await get_tree().physics_frame
	var ran: Array[bool] = []
	kid.ran_from_police.connect(func(_k: KidBrain) -> void: ran.append(true))
	_sim([kid], 1.5)
	assert_eq(ran.size(), 1, "an officer within 14 m: he runs")
	assert_true(kid.global_position.distance_to(_player.global_position) > 10.0, "got further away")
	_player.global_position = kid.global_position + Vector3(0.0, 0.0, 2.5)
	_sim([kid], 0.3)
	assert_eq(kid.mode, KidBrain.Mode.STOPPED, "within 3 m he stops")
	assert_true(kid.talk_point.enabled, "E = talk")
	assert_eq(kid.talk_point.kind, Interactable.KIND_TALK, "a talk, not an arrest")


func test_talk_sends_him_home_and_raises_trust() -> void:
	var district: int = 0
	var trust_before: float = CrimeSystem.get_trust(district)
	var kid: KidBrain = _kid(Vector3(0.0, 0.0, -2.0), Vector3(12.0, 0.0, -2.0), district)
	await get_tree().physics_frame
	_sim([kid], 0.3)
	var home: Array[bool] = []
	kid.returned_home.connect(func(_k: KidBrain) -> void: home.append(true))
	assert_true(kid.talk_point.begin(_player), "E: talk")
	assert_eq(kid.mode, KidBrain.Mode.TALKING, "he listens")
	assert_true(CrimeSystem.get_trust(district) > trust_before, "trust in the district goes up")
	_sim([kid], 15.0)
	assert_eq(home.size(), 1, "walked home / to the club")
	assert_false(kid.visible, "off the street")
	CrimeSystem.change_trust(district, trust_before - CrimeSystem.get_trust(district))


func test_kids_go_home_after_1930() -> void:
	var kid: KidBrain = _kid(Vector3(30.0, 0.0, -30.0))
	kid.hour_override = 20.0
	await get_tree().physics_frame
	_sim([kid], 1.0)
	assert_eq(kid.mode, KidBrain.Mode.GOING_HOME, "after 19:30 no boys on the street")

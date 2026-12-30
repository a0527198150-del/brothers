extends TestCase
## Dispatch director flow with DispatchFakeWorld (no real GameWorld): the feature flag, the first call
## delay, Y / N through RadioSystem, spawn configs, arrival, arrest, transport to the station and the
## rewards, an expired call, escaped suspects, the gang kid (talk, never arrest), calls through a
## security camera (generated and reported by CameraSystem), mission 0.4's first call, an open-world
## street crime, a mission cancelling the call, and the HUD card with the calls list.

const DIRECTOR_SCENE: PackedScene = preload("res://missions/dispatch/dispatch_director.tscn")
const SETTINGS_PATH: String = "res://data/dispatch/dispatch_settings.tres"
const SOUTH: int = 0
const STATION_DOOR: Vector3 = Vector3(1599.0, 0.0, 1781.5)
const POSED_CAMERAS: Array[StringName] = [&"south_grocery_corner", &"south_basketball_court"]
const STEP_S: float = 0.5

var world: DispatchFakeWorld = null
var director: DispatchDirector = null
var _states: Dictionary = {}
var _flags: Dictionary = {}
var _chapter: int = 0
var _hour: float = 0.0
var _day: int = 0
var _night: bool = false
var _completed: Array[StringName] = []
var _available: Array[StringName] = []


func before_each() -> void:
	_states.clear()
	for system: Node in [RankSystem, EconomySystem, CrimeSystem, CameraSystem]:
		_states[system.name] = system.call(&"get_save_state")
	_flags = GameState.flags.duplicate(true)
	_chapter = GameState.chapter
	_hour = TimeWeather.hour
	_day = TimeWeather.day
	_night = TimeWeather.is_night
	_completed = MissionManager.completed_missions.duplicate()
	_available = MissionManager.available_missions.duplicate()
	RadioSystem.set_process(false)
	MissionManager.set_process(false)
	CameraSystem.set_process(false)
	TimeWeather.set_process(false)
	MissionManager.reset()
	RadioSystem.reset()
	RankSystem.reset_state()
	EconomySystem.reset_state()
	CrimeSystem.reset_state()
	CameraSystem.reset_state()
	TimeWeather.hour = 12.0
	TimeWeather.is_night = false
	GameState.set_flag(&"unlock_dispatch_calls", true)


func after_each() -> void:
	if director != null:
		director.free()
		director = null
	if world != null:
		world.free()
		world = null
	MissionManager.reset()
	MissionManager.completed_missions = _completed
	MissionManager.available_missions = _available
	RadioSystem.reset()
	for camera_id: StringName in POSED_CAMERAS:
		CameraSystem.clear_point_transform(camera_id)
	for system: Node in [RankSystem, EconomySystem, CrimeSystem, CameraSystem]:
		system.call(&"apply_save_state", _states[system.name])
	GameState.flags = _flags
	GameState.chapter = _chapter
	TimeWeather.hour = _hour
	TimeWeather.day = _day
	TimeWeather.is_night = _night
	RadioSystem.set_process(true)
	MissionManager.set_process(true)
	CameraSystem.set_process(true)
	TimeWeather.set_process(true)


## Makes the fake world and a director (no auto tick, no street crimes, HUD only when asked).
func _make(with_hud: bool = false) -> void:
	world = DispatchFakeWorld.new()
	add_child(world)
	world.set_player_position(STATION_DOOR)
	var settings: DispatchSettings = (load(SETTINGS_PATH) as DispatchSettings).duplicate() as DispatchSettings
	settings.street_crime_enabled = false
	director = DIRECTOR_SCENE.instantiate() as DispatchDirector
	director.settings = settings
	director.seed_value = 4242
	director.auto_tick = false
	director.build_hud = with_hud
	add_child(director)
	director.bind_world(world)


func _tick(seconds: float, step: float = STEP_S) -> void:
	var left: float = seconds
	while left > 0.0:
		var delta: float = minf(step, left)
		director.tick(delta)
		left -= delta


## Every text key RadioSystem has queued or started since the last reset.
func _said_keys() -> Array[String]:
	var keys: Array[String] = []
	for entry: Dictionary in RadioSystem.log_entries:
		keys.append(str(entry["text_key"]))
	if not RadioSystem.current_message.is_empty():
		keys.append(str(RadioSystem.current_message["text_key"]))
	for entry: Dictionary in RadioSystem.message_queue:
		keys.append(str(entry["text_key"]))
	return keys


## A call of [param type_id] at the front of the lot [param lot_id] (not offered yet).
func _call_at_lot(type_id: StringName, lot_id: StringName) -> DispatchCall:
	var generator: DispatchGenerator = director.generator
	var lot: Dictionary = {}
	for entry: Dictionary in director.layout.lots:
		if entry.get("id", &"") == lot_id:
			lot = entry
			break
	assert_false(lot.is_empty(), "lot %s exists" % lot_id)
	var front: Dictionary = generator.lot_front(lot)
	var place: Dictionary = {"place_id": lot_id, "position": front["position"], "yaw": front["yaw"]}
	place.merge(generator.describe_place(place["position"] as Vector3))
	return generator.make_call(generator.get_type(type_id), place, RankSystem.rank, SOUTH)


## Accepts the offered call and walks the player to [param offset] from its place.
func _accept_and_arrive(offset: Vector3 = Vector3(20.0, 0.0, 0.0)) -> DispatchCall:
	var dispatch_call: DispatchCall = director.offered_call
	assert_true(RadioSystem.answer_request(true), "a Y / N was open")
	assert_eq(director.active_call, dispatch_call, "accepted")
	world.set_player_position(dispatch_call.position + offset)
	_tick(STEP_S)
	return dispatch_call


func _cuff(suspect: Node3D) -> void:
	var arrestable: ArrestableComponent = suspect.get("arrestable") as ArrestableComponent
	arrestable.force_state(ArrestableComponent.State.KNEELING)
	assert_true(arrestable.begin_cuff(), "can cuff a kneeling suspect")
	arrestable.advance_cuff(10.0)


func test_no_call_before_the_feature_flag() -> void:
	GameState.set_flag(&"unlock_dispatch_calls", false)
	_make()
	_tick(200.0, 1.0)
	assert_eq(director.offered_call, null, "no call before mission 0.4 opens dispatch")
	assert_false(RadioSystem.has_active_request(), "no Y / N")
	GameState.set_flag(&"unlock_dispatch_calls", true)
	_tick(director.settings.retry_s + 1.0, 1.0)
	assert_not_null(director.offered_call, "a call once the flag is set")


func test_call_after_first_delay_and_no_costs_nothing() -> void:
	_make()
	_tick(director.settings.first_call_delay_s - 1.0, 1.0)
	assert_eq(director.offered_call, null, "not before the first delay")
	_tick(2.0, 1.0)
	var dispatch_call: DispatchCall = director.offered_call
	if not assert_not_null(dispatch_call, "a call after the first delay"):
		return
	assert_eq(dispatch_call.state, DispatchCall.STATE_OFFERED)
	assert_true(RadioSystem.has_active_request(), "Y / N open")
	assert_eq(int(RadioSystem.active_request["id"]), dispatch_call.request_id, "its own request")
	assert_eq(str(RadioSystem.active_request["text_key"]), "DISPATCH_REQUEST")
	assert_true(_said_keys().has(dispatch_call.type.announce_key), "Shalom announces it")
	var distance: float = director.distance_to_player(dispatch_call.position)
	assert_true(distance >= director.settings.min_distance_m - 1.0 and distance <= director.settings.max_distance_m + 1.0, "fair distance %f" % distance)
	var xp: int = RankSystem.xp
	var funds: int = EconomySystem.station_funds
	var crime: float = CrimeSystem.crime[SOUTH]
	var trust: float = CrimeSystem.trust[SOUTH]
	RadioSystem.answer_request(false)
	assert_eq(director.offered_call, null, "gone after N")
	assert_eq(director.active_call, null)
	assert_eq(dispatch_call.state, DispatchCall.STATE_WAITING, "it waits for another unit (partC)")
	assert_true(director.waiting_calls.has(dispatch_call), "in the open calls")
	assert_eq(director.count_open_calls(), 1)
	assert_eq(RankSystem.xp, xp, "no XP change")
	assert_eq(EconomySystem.station_funds, funds, "no money change")
	assert_near(CrimeSystem.crime[SOUTH], crime, 0.001, "no crime change")
	assert_near(CrimeSystem.trust[SOUTH], trust, 0.001, "no trust change")
	assert_true(_said_keys().has("DISPATCH_DECLINE_ACK"), "Shalom answers the no")
	assert_true(director.next_call_s > 0.0, "the next call is scheduled")


func test_accept_arrest_and_drive_him_to_the_station() -> void:
	_make()
	var waypoints: Array[bool] = []
	director.waypoint_changed.connect(func(_where: Vector3, active: bool) -> void: waypoints.append(active))
	var dispatch_call: DispatchCall = director.force_call(&"shoplifting")
	if not assert_not_null(dispatch_call, "forced call"):
		return
	assert_true(RadioSystem.answer_request(true), "Y")
	assert_eq(director.active_call, dispatch_call)
	assert_eq(dispatch_call.state, DispatchCall.STATE_EN_ROUTE)
	assert_true(waypoints.has(true), "waypoint on")
	assert_true(director.marker.visible, "beam at the place")
	assert_true(_said_keys().has("DISPATCH_PLAYER_ACCEPT"), "the player answers")
	world.set_player_position(dispatch_call.position + Vector3(20.0, 0.0, 0.0))
	_tick(STEP_S)
	assert_eq(dispatch_call.state, DispatchCall.STATE_ON_SCENE, "on scene")
	assert_eq(world.spawned.size(), 1, "one shoplifter")
	var config: Dictionary = world.spawn_configs[0]
	for key: String in ["name", "position", "yaw", "archetype", "armed", "may_shoot", "home_district", "escape_distance_m", "escape_after_s", "flee_area_center", "flee_area_radius", "report_to_mission", "suspect_type", "surrender_chance", "is_child", "look_seed", "context", "call_id"]:
		assert_true(config.has(key), "config has %s" % key)
	assert_eq(config["suspect_type"], &"petty")
	assert_eq(config["archetype"], &"thief", "AI archetype of a petty suspect")
	assert_eq(config["context"], &"dispatch")
	assert_eq(int(config["call_id"]), dispatch_call.id)
	assert_eq(int(config["home_district"]), SOUTH)
	assert_false(bool(config["is_child"]))
	assert_false(bool(config["report_to_mission"]), "a call suspect never reports to MissionManager")
	assert_false(config.has("id"), "no mission target id")
	assert_true(float(config["flee_area_radius"]) > director.settings.escape_distance_m, "he can get away")
	var suspect: Suspect = world.spawned[0] as Suspect
	if not assert_not_null(suspect, "the AI suspect"):
		return
	assert_near(float(suspect.config["escape_distance_m"]), director.settings.escape_distance_m, 0.001, "the call's escape rule")
	assert_false(director.marker.visible, "beam off on scene")
	var xp: int = RankSystem.xp
	var funds: int = EconomySystem.station_funds
	var crime: float = CrimeSystem.crime[SOUTH]
	var trust: float = CrimeSystem.trust[SOUTH]
	_cuff(suspect)
	assert_eq(dispatch_call.arrested_count, 1, "counted")
	suspect.arrested.emit(suspect)
	assert_eq(dispatch_call.arrested_count, 1, "counted once")
	_tick(STEP_S)
	assert_eq(dispatch_call.state, DispatchCall.STATE_TRANSPORT, "waits for transport")
	assert_true(_said_keys().has("DISPATCH_TRANSPORT_OFFER"))
	var car: Node3D = world.enter_vehicle()
	_tick(STEP_S)
	assert_false(dispatch_call.loaded, "the AI suspect goes in through the rear door, not by the stand-in rule")
	assert_true(suspect.load_into(car), "E at the rear door")
	assert_true(dispatch_call.loaded, "loaded into the car")
	assert_false(suspect.visible, "he is in the car")
	var garage: Vector3 = world.get_location(&"loc_station_garage").origin
	world.set_player_position(garage)
	_tick(STEP_S)
	assert_eq(director.active_call, null, "closed at the station")
	assert_eq(dispatch_call.outcome, DispatchCall.OUTCOME_RESOLVED)
	assert_true(dispatch_call.self_transport, "self transport")
	var result: Dictionary = dispatch_call.result
	assert_true(bool(result["clean"]), "clean")
	var expected_xp: int = RankSystem.compute_xp(&"dispatch", dispatch_call.xp, true, true)
	assert_eq(int(result["xp"]), expected_xp, "+50% clean +25% transport")
	assert_eq(RankSystem.xp - xp, expected_xp, "XP added")
	assert_eq(int(result["money"]), dispatch_call.money, "fixed money")
	assert_eq(EconomySystem.station_funds - funds, dispatch_call.money, "to the station fund")
	assert_true(dispatch_call.money >= 100 and dispatch_call.money <= 400, "money in the $100-$400 range")
	assert_near(CrimeSystem.crime[SOUTH] - crime, -1.5, 0.001, "shoplifting drop 1 x1.5 clean")
	assert_near(CrimeSystem.trust[SOUTH] - trust, 2.0, 0.001, "clean arrest +1, fast response +1")
	assert_eq(director.history[0], dispatch_call)
	assert_true(_said_keys().has("DISPATCH_RESULT_CLEAN"), "result line")


func test_accepted_call_that_runs_out_raises_crime() -> void:
	_make()
	CrimeSystem.set_crime(SOUTH, 60.0)
	var dispatch_call: DispatchCall = director.force_call(&"burglary")
	if not assert_not_null(dispatch_call):
		return
	RadioSystem.answer_request(true)
	var trust: float = CrimeSystem.trust[SOUTH]
	_tick(dispatch_call.time_limit_s + 2.0, 2.0)
	assert_eq(director.active_call, null, "closed")
	assert_eq(dispatch_call.outcome, DispatchCall.OUTCOME_EXPIRED)
	assert_near(CrimeSystem.crime[SOUTH], 62.0, 0.001, "unanswered call +2")
	assert_near(CrimeSystem.trust[SOUTH] - trust, -3.0, 0.001, "a burglary nobody came to: trust -3 (partC table)")
	assert_eq(int(dispatch_call.result["xp"]), 0)
	assert_true(_said_keys().has("DISPATCH_RESULT_EXPIRED"))


func test_suspects_who_get_away() -> void:
	_make()
	CrimeSystem.set_crime(SOUTH, 60.0)
	var dispatch_call: DispatchCall = director.force_call(&"shoplifting")
	if not assert_not_null(dispatch_call):
		return
	_accept_and_arrive()
	assert_eq(world.spawned.size(), 1)
	var thief: Suspect = world.spawned[0] as Suspect
	if not assert_not_null(thief):
		return
	thief.set_manual_step(true)
	assert_eq(thief.arrestable.state, ArrestableComponent.State.FLEEING, "a shoplifter runs when the police arrive")
	thief.global_position = world.get_player_position() + Vector3(0.0, 0.0, director.settings.escape_distance_m + 10.0)
	var xp: int = RankSystem.xp
	_tick(director.settings.escape_grace_s + 1.0)
	assert_eq(dispatch_call.escaped_count, 0, "the director leaves the escape rule to the AI suspect")
	var left: float = director.settings.escape_grace_s + 1.0
	while left > 0.0 and dispatch_call.escaped_count == 0:
		thief.step(0.1)
		left -= 0.1
	assert_eq(dispatch_call.escaped_count, 1, "he got away (his own escaped signal)")
	_tick(STEP_S)
	assert_eq(director.active_call, null, "closed")
	assert_eq(dispatch_call.outcome, DispatchCall.OUTCOME_ESCAPED)
	assert_eq(RankSystem.xp, xp, "no XP")
	assert_near(CrimeSystem.crime[SOUTH], 63.0, 0.001, "the crime succeeded +3")
	assert_true(_said_keys().has("DISPATCH_RESULT_ESCAPED"))


func test_gang_kid_is_talked_to_never_arrested() -> void:
	_make()
	var dispatch_call: DispatchCall = director.force_call(&"graffiti_kid")
	if not assert_not_null(dispatch_call):
		return
	_accept_and_arrive()
	assert_eq(world.spawned.size(), 0, "no grown-up from spawn_suspect")
	var suspects: Array[Node3D] = director.get_active_suspects()
	assert_eq(suspects.size(), 1, "one boy")
	var boy: KidBrain = suspects[0] as KidBrain
	if not assert_not_null(boy, "the AI gang kid"):
		return
	boy.set_manual_step(true)
	assert_true(boy.is_in_group(&"kids"), "a boy (group kids)")
	assert_true(boy.arrestable.is_child)
	assert_false(boy.arrestable.can_be_tackled(), "no tackle")
	boy.arrestable.force_state(ArrestableComponent.State.KNEELING)
	assert_false(boy.arrestable.can_be_cuffed(), "no cuffs")
	var xp: int = RankSystem.xp
	var trust: float = CrimeSystem.trust[SOUTH]
	assert_true(boy.talk(null), "E = talk")
	_tick(STEP_S)
	assert_eq(director.active_call, null, "done after the talk")
	assert_eq(dispatch_call.outcome, DispatchCall.OUTCOME_RESOLVED)
	assert_eq(dispatch_call.arrested_count, 0, "not an arrest")
	assert_eq(dispatch_call.talked_count, 1)
	assert_false(bool(dispatch_call.result["clean"]), "a talk is not a clean arrest")
	assert_eq(RankSystem.xp - xp, dispatch_call.xp, "base XP, no arrest bonus")
	assert_near(CrimeSystem.trust[SOUTH] - trust, 3.0, 0.001, "youth club +2 (by the kid, once), fast response +1")
	assert_eq(dispatch_call.talk_trust_given, 1, "the kid gave the youth-club trust")
	assert_true(_said_keys().has("DISPATCH_RESULT_KID"))


func test_gang_kid_call_closes_at_curfew() -> void:
	_make()
	var dispatch_call: DispatchCall = director.force_call(&"graffiti_kid")
	if not assert_not_null(dispatch_call):
		return
	_accept_and_arrive()
	var suspects: Array[Node3D] = director.get_active_suspects()
	assert_eq(suspects.size(), 1, "one boy on the scene")
	var xp: int = RankSystem.xp
	var crime: float = CrimeSystem.crime[SOUTH]
	var trust: float = CrimeSystem.trust[SOUTH]
	TimeWeather.hour = Constants.KIDS_CURFEW_HOUR + 0.1
	_tick(STEP_S)
	assert_eq(director.active_call, null, "closed at curfew")
	assert_eq(dispatch_call.outcome, DispatchCall.OUTCOME_CANCELLED)
	assert_eq(RankSystem.xp, xp, "no XP")
	assert_near(CrimeSystem.crime[SOUTH], crime, 0.001, "no crime change")
	assert_near(CrimeSystem.trust[SOUTH], trust, 0.001, "no trust change")
	assert_true(_said_keys().has("DISPATCH_RESULT_KID_HOME"), "Shalom says the boy went home")
	for boy: Node3D in suspects:
		assert_true(not is_instance_valid(boy) or boy.is_queued_for_deletion(), "no boy on the street after curfew")


func test_gang_kid_call_spawns_the_ai_kid() -> void:
	_make()
	var dispatch_call: DispatchCall = director.force_call(&"graffiti_kid")
	if not assert_not_null(dispatch_call):
		return
	_accept_and_arrive()
	assert_eq(world.spawn_configs.size(), 0, "never through spawn_suspect (grown-ups)")
	var suspects: Array[Node3D] = director.get_active_suspects()
	assert_eq(suspects.size(), 1, "one boy")
	var boy: KidBrain = suspects[0] as KidBrain
	if not assert_not_null(boy):
		return
	assert_eq(boy.home_district, SOUTH, "his district")
	var club: Vector3 = world.get_location(&"loc_club").origin
	assert_true(boy.home_position.distance_to(club) < 0.01, "he walks to the youth club after the talk")
	assert_true(_same_parent(boy, world.world_root), "in the world")
	assert_false(dispatch_call.armed, "a kid call is never armed")


## A talk that a stand-in boy reports (no KidBrain trust of his own): the call gives the youth-club trust.
func test_stand_in_boy_talk_gives_the_youth_club_trust() -> void:
	_make()
	var dispatch_call: DispatchCall = _call_at_lot(&"graffiti_kid", director.layout.lots[0].get("id", &"") as StringName)
	dispatch_call.talked_count = 1
	dispatch_call.response_s = 9999.0
	var events: Array[StringName] = DispatchRewards.get_trust_events(dispatch_call, director.settings.fast_response_s)
	assert_true(events.has(&"youth_club_activity"), "youth club when the boy didn't give it")
	dispatch_call.talk_trust_given = 1
	events = DispatchRewards.get_trust_events(dispatch_call, director.settings.fast_response_s)
	assert_false(events.has(&"youth_club_activity"), "never twice")


## The older stand-in suspects (no escaped signal of their own) still get away by the director's rule.
func test_stand_in_suspect_escape_rule() -> void:
	_make()
	world.use_ai_actors = false
	var dispatch_call: DispatchCall = director.force_call(&"shoplifting")
	if not assert_not_null(dispatch_call):
		return
	_accept_and_arrive()
	var thief: TestSuspect = world.spawned[0] as TestSuspect
	if not assert_not_null(thief):
		return
	thief.arrestable.force_state(ArrestableComponent.State.FLEEING)
	thief.process_mode = Node.PROCESS_MODE_DISABLED
	thief.global_position = world.get_player_position() + Vector3(0.0, 0.0, director.settings.escape_distance_m + 10.0)
	_tick(director.settings.escape_grace_s + 1.0)
	assert_eq(dispatch_call.escaped_count, 1, "he got away")
	assert_eq(dispatch_call.outcome, DispatchCall.OUTCOME_ESCAPED)


func _same_parent(node: Node, parent: Node) -> bool:
	return node.get_parent() == parent


func test_call_at_a_camera_goes_through_camera_system() -> void:
	_make()
	CameraSystem.grant_cameras([&"south_grocery_corner"])
	var dispatch_call: DispatchCall = _call_at_lot(&"shoplifting", &"lot_grocery")
	assert_eq(director.find_camera_seeing(dispatch_call.position), &"south_grocery_corner", "the grocery camera sees the place")
	assert_true(director.offer_call(dispatch_call), "offered")
	assert_eq(dispatch_call.source, DispatchCall.SOURCE_CAMERA, "a camera call")
	assert_eq(dispatch_call.camera_id, &"south_grocery_corner")
	assert_true(dispatch_call.thumbnail_id.begins_with("thumb_south_grocery_corner"), "the camera's still id")
	assert_eq(CameraSystem.calls.size(), 1, "one call in CameraSystem")
	assert_eq(int(RadioSystem.active_request["id"]), dispatch_call.request_id, "the camera call's Y / N")
	assert_eq(str(RadioSystem.active_request["text_key"]), "CAM_CALL_CRIME")
	assert_true(_said_keys().has(dispatch_call.type.announce_key), "Shalom announces it")
	RadioSystem.answer_request(true)
	assert_eq(director.active_call, dispatch_call, "accepted through the camera's request")
	assert_eq(director.offered_call, null)


func test_crime_a_camera_reports_becomes_a_call() -> void:
	_make()
	CameraSystem.grant_cameras([&"south_basketball_court"])
	CameraSystem.set_point_transform(&"south_basketball_court", Transform3D(Basis.IDENTITY, Vector3(1420.0, 6.0, 1864.0)))
	CameraSystem.report_crime(&"test_fight", Vector3(1420.0, 0.0, 1880.0), SOUTH, "CAM_WHAT_FIGHT")
	CameraSystem.run_data_checks(1.0)
	var dispatch_call: DispatchCall = director.offered_call
	if not assert_not_null(dispatch_call, "adopted"):
		return
	assert_eq(dispatch_call.get_type_id(), &"street_fight", "fight -> street fight")
	assert_eq(dispatch_call.source, DispatchCall.SOURCE_CAMERA)
	assert_eq(dispatch_call.camera_id, &"south_basketball_court")
	assert_true(dispatch_call.position.distance_to(Vector3(1420.0, 0.0, 1864.0)) <= 41.0, "in the camera's view")
	assert_eq(int(RadioSystem.active_request["id"]), dispatch_call.request_id)
	assert_true(_said_keys().has(dispatch_call.type.announce_key), "Shalom announces it")
	RadioSystem.answer_request(false)
	assert_eq(director.offered_call, null, "declined")
	assert_eq(dispatch_call.state, DispatchCall.STATE_WAITING, "waits for a unit")
	assert_false(_said_keys().has("DISPATCH_DECLINE_ACK"), "the camera request answers for itself")


func test_camera_crime_while_busy_goes_to_another_unit() -> void:
	_make()
	var running: DispatchCall = director.force_call(&"street_fight")
	if not assert_not_null(running):
		return
	_accept_and_arrive()
	CameraSystem.grant_cameras([&"south_basketball_court"])
	CameraSystem.set_point_transform(&"south_basketball_court", Transform3D(Basis.IDENTITY, Vector3(1420.0, 6.0, 1864.0)))
	CameraSystem.report_crime(&"test_busy_fight", Vector3(1420.0, 0.0, 1880.0), SOUTH, "CAM_WHAT_FIGHT")
	CameraSystem.run_data_checks(1.0)
	assert_eq(director.offered_call, null, "not offered while a call runs")
	assert_eq(director.active_call, running, "the running call stays")
	if not assert_true(RadioSystem.has_active_request(), "the camera's own Y / N is open"):
		return
	RadioSystem.answer_request(true)
	assert_true(_said_keys().has("DISPATCH_CALL_GONE"), "a late yes gets a short answer")
	assert_eq(director.active_call, running, "still the same call")


func test_camera_still_drops_a_closed_wall_picture() -> void:
	var still: DispatchCameraStill = DispatchCameraStill.new()
	add_child(still)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(16, 9)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	still.show_texture(viewport.get_texture(), viewport)
	assert_not_null(still.texture, "shows the wall's picture")
	viewport.free()
	assert_eq(still.texture, null, "back to the placeholder when the wall closes")
	still.show_texture(null, null)
	assert_eq(still.texture, null, "no picture = placeholder")
	still.free()


func test_mission_0_4_gets_the_first_call() -> void:
	GameState.set_flag(&"unlock_dispatch_calls", false)
	_make()
	assert_true(MissionManager.start_mission(&"m_0_4", true), "0.4 starts")
	var guard: int = 0
	while guard < 20:
		var step: MissionStep = MissionManager.get_current_step()
		if step == null or step.event_id == &"call_accepted":
			break
		MissionManager.complete_current_step()
		guard += 1
	var wait_step: MissionStep = MissionManager.get_current_step()
	if not assert_not_null(wait_step, "the last step runs"):
		return
	assert_eq(wait_step.event_id, &"call_accepted")
	RadioSystem.reset()
	_tick(1.5)
	var first: DispatchCall = director.offered_call
	if not assert_not_null(first, "the first call is offered"):
		return
	assert_eq(first.source, DispatchCall.SOURCE_TUTORIAL)
	assert_eq(first.get_type_id(), &"blocked_driveway")
	assert_eq(first.street_id, &"street_6", "on Street 6 as Shalom says")
	assert_eq(first.suspects_count, 0, "nobody to arrest")
	RadioSystem.answer_request(false)
	assert_eq(director.offered_call, null, "said no")
	assert_true(MissionManager.has_active_mission(), "the mission still waits")
	_tick(director.settings.tutorial_retry_s + 1.0)
	var again: DispatchCall = director.offered_call
	if not assert_not_null(again, "asked again"):
		return
	assert_true(_said_keys().has("DISPATCH_TUTORIAL_AGAIN"), "Shalom asks again")
	RadioSystem.answer_request(true)
	assert_true(MissionManager.is_completed(&"m_0_4"), "0.4 done on the yes")
	assert_true(bool(GameState.get_flag(&"unlock_dispatch_calls", false)), "dispatch is open")
	assert_eq(director.active_call, again, "the call runs")
	var xp: int = RankSystem.xp
	var funds: int = EconomySystem.station_funds
	world.set_player_position(again.position)
	_tick(STEP_S)
	assert_eq(director.active_call, null, "done on arrival")
	assert_eq(again.outcome, DispatchCall.OUTCOME_RESOLVED)
	assert_eq(RankSystem.xp - xp, 50, "50 XP")
	assert_eq(EconomySystem.station_funds - funds, 100, "$100")


func test_street_crime_arrest_pays_open_world_rewards() -> void:
	_make()
	var rewards: Array[Dictionary] = []
	director.open_world_arrest_rewarded.connect(func(result: Dictionary) -> void: rewards.append(result))
	var thief: Suspect = director.start_street_crime() as Suspect
	if not assert_not_null(thief, "an AI thief on the street"):
		return
	var config: Dictionary = world.spawn_configs[0]
	assert_eq(config["context"], &"open_world")
	assert_false(bool(config["report_to_mission"]), "not a mission target")
	var distance: float = director.distance_to_player(thief.position)
	assert_true(distance <= 80.0, "close enough to see %f" % distance)
	var xp: int = RankSystem.xp
	var funds: int = EconomySystem.station_funds
	_cuff(thief)
	assert_eq(rewards.size(), 1, "paid once")
	var row: ArrestRewardData = (load(EconomyTables.ARREST_REWARDS_PATH) as ArrestRewardTable).find(&"petty")
	assert_eq(RankSystem.xp - xp, RankSystem.compute_xp(&"open_world", row.xp, true, false), "open-world XP +50% clean")
	assert_true(RankSystem.xp - xp >= 40 and RankSystem.xp - xp <= 150 * 2, "open-world XP range")
	assert_eq(EconomySystem.station_funds - funds, row.money, "open-world money")
	assert_true(row.money >= 100 and row.money <= 500, "$100-$500")
	thief.arrested.emit(thief)
	assert_eq(rewards.size(), 1, "never paid twice")


func test_criminal_car_stopped() -> void:
	_make()
	CrimeSystem.set_crime(SOUTH, 60.0)
	var result: Dictionary = director.notify_criminal_car_stopped(SOUTH)
	assert_true(int(result["xp"]) > 0, "XP")
	assert_true(int(result["money"]) > 0, "money")
	assert_true(CrimeSystem.crime[SOUTH] < 60.0, "crime went down")


func test_a_story_mission_cancels_the_call() -> void:
	_make()
	var dispatch_call: DispatchCall = director.force_call(&"protection_money")
	if not assert_not_null(dispatch_call):
		return
	_accept_and_arrive()
	assert_eq(world.spawned.size(), 2, "two thugs")
	var thug: Suspect = world.spawned[0] as Suspect
	if thug != null:
		thug.shot_fired.emit(thug, thug.global_position, world.get_player_position(), false)
		assert_eq(dispatch_call.get_incident_count(&"shot_fired"), 1, "his shot is an incident of the call")
	var xp: int = RankSystem.xp
	MissionManager.mission_started.emit(&"m_1_1")
	assert_eq(director.active_call, null, "cancelled")
	assert_eq(dispatch_call.outcome, DispatchCall.OUTCOME_CANCELLED)
	assert_eq(RankSystem.xp, xp, "no reward")
	assert_true(_said_keys().has("DISPATCH_RESULT_CANCELLED"), "Shalom takes the call back")


## partC: an ignored call costs what its row in the table says, nothing on the easy level.
func test_ignored_calls_cost_by_the_table() -> void:
	_make()
	var difficulty: int = GameState.difficulty
	director.next_call_s = 9999.0
	CrimeSystem.set_crime(SOUTH, 60.0)
	var fire: DispatchCall = _call_at_lot(&"fire", director.layout.lots[0].get("id", &"") as StringName)
	assert_true(director.queue_for_units(fire))
	GameState.difficulty = 1
	var trust: float = CrimeSystem.trust[SOUTH]
	_tick(fire.time_limit_s + 2.0, 2.0)
	assert_eq(fire.outcome, DispatchCall.OUTCOME_EXPIRED, "nobody came")
	assert_near(CrimeSystem.trust[SOUTH] - trust, -5.0, 0.001, "a fire nobody came to: trust -5")
	assert_near(CrimeSystem.crime[SOUTH], 60.0, 0.001, "a fire is not a crime")
	assert_true(_said_keys().has("OFF_CALL_NOBODY_CAME"))
	GameState.difficulty = 0
	trust = CrimeSystem.trust[SOUTH]
	var other: DispatchCall = _call_at_lot(&"fire", director.layout.lots[0].get("id", &"") as StringName)
	assert_near(director.apply_ignored(other), 0.0, 0.001)
	assert_near(CrimeSystem.trust[SOUTH], trust, 0.001, "nothing on the easy level")
	GameState.difficulty = 1
	var driver: DispatchCall = _call_at_lot(&"reckless_driver", director.layout.lots[0].get("id", &"") as StringName)
	director.settings.follow_up_chance = 1.0
	director.apply_ignored(driver)
	director.next_call_s = 9999.0
	assert_eq(director._follow_ups.size(), 1, "an accident follows the driver nobody stopped")
	_tick(director.settings.follow_up_delay_s + 2.0, 2.0)
	if assert_not_null(director.offered_call, "the accident is called in"):
		assert_eq(director.offered_call.get_type_id(), &"accident")
	GameState.difficulty = difficulty


func test_three_open_calls_at_most() -> void:
	_make()
	var lot: StringName = director.layout.lots[0].get("id", &"") as StringName
	for i: int in 3:
		assert_true(director.queue_for_units(_call_at_lot(&"broken_light", lot)), "call %d fits" % i)
	assert_false(director.queue_for_units(_call_at_lot(&"broken_light", lot)), "a fourth quiet call doesn't")
	assert_true(director.queue_for_units(_call_at_lot(&"fire", lot)), "an urgent one pushes a quiet one out")
	assert_eq(director.count_open_calls(), 3)
	assert_false(director.can_generate(), "no new call while three are open")


func test_open_calls_survive_a_save() -> void:
	_make()
	var lot: StringName = director.layout.lots[0].get("id", &"") as StringName
	var waiting: DispatchCall = _call_at_lot(&"lost_child", lot)
	director.queue_for_units(waiting)
	_tick(20.0, 1.0)
	director.store_open_calls()
	var saved: Variant = JSON.parse_string(JSON.stringify(GameState.get_flag(&"dispatch_open_calls", [])))
	GameState.set_flag(&"dispatch_open_calls", saved)
	var left: float = waiting.wait_left_s
	director.waiting_calls.clear()
	director.restore_open_calls()
	if assert_eq(director.waiting_calls.size(), 1, "the call is back"):
		var back: DispatchCall = director.waiting_calls[0]
		assert_eq(back.get_type_id(), &"lost_child")
		assert_near(back.wait_left_s, left, 0.1, "with its time left")
		assert_near(back.position.distance_to(waiting.position), 0.0, 0.1, "at its place")


func test_incidents_and_armed_surrender() -> void:
	RankSystem.add_xp(&"story", 2600)
	assert_true(RankSystem.rank >= 3, "rank 3 for armed calls")
	_make()
	var dispatch_call: DispatchCall = director.force_call(&"illegal_weapon")
	if not assert_not_null(dispatch_call):
		return
	assert_true(dispatch_call.armed, "armed from rank 3")
	_accept_and_arrive()
	var suspect: Suspect = world.spawned[0] as Suspect
	if not assert_not_null(suspect):
		return
	assert_true(bool(world.spawn_configs[0]["armed"]), "the first suspect has the weapon")
	assert_true(bool(suspect.config["armed"]), "the AI suspect is armed")
	assert_false(bool(suspect.config["may_shoot"]), "but doesn't shoot until the weapons are in")
	suspect.arrestable.force_state(ArrestableComponent.State.SURRENDERED)
	assert_eq(dispatch_call.surrendered_armed_count, 1, "an armed man gave up without a shot")
	assert_true(director.report_incident(&"civilian_hurt"), "incident recorded")
	var xp: int = RankSystem.xp
	_cuff(suspect)
	_tick(STEP_S)
	assert_eq(dispatch_call.state, DispatchCall.STATE_TRANSPORT)
	world.set_player_position(dispatch_call.position + Vector3(400.0, 0.0, 0.0))
	_tick(STEP_S)
	assert_eq(director.active_call, null, "another unit takes him")
	assert_false(bool(dispatch_call.result["clean"]), "a hurt civilian spoils the clean arrest")
	var flat: Dictionary = RankSystem.table.flat_bonuses
	var expected: int = maxi(dispatch_call.xp + int(flat[&"shot_prevented"]) + int(flat[&"civilian_hurt"]), 0)
	assert_eq(RankSystem.xp - xp, expected, "base + shot prevented + civilian hurt")
	assert_true((dispatch_call.result["bonuses"] as Array).has(&"shot_prevented"))


func test_hud_card_and_calls_list() -> void:
	_make(true)
	var hud: DispatchHud = director.hud as DispatchHud
	if not assert_not_null(hud, "HUD made"):
		return
	assert_eq(hud.mode, DispatchHud.Mode.HIDDEN)
	var dispatch_call: DispatchCall = director.force_call(&"counterfeit_sale")
	if not assert_not_null(dispatch_call):
		return
	assert_eq(hud.mode, DispatchHud.Mode.OFFER, "card offered")
	assert_true(hud.card.visible)
	assert_eq(hud.title_label.text, tr(dispatch_call.type.name_key), "type on the card")
	assert_eq(hud.place_label.text, director.get_place_text(dispatch_call), "street on the card")
	assert_true(TestCase.has_hebrew_letter(hud.place_label.text), "Hebrew place")
	assert_false(hud.hint_label.text.is_empty(), "Y / N hint")
	assert_false(hud.still.visible, "no camera still for a dispatch call")
	assert_eq(hud.calls_panel.get_rows().size(), 1, "the calls list shows it")
	RadioSystem.answer_request(true)
	assert_eq(hud.mode, DispatchHud.Mode.ACTIVE, "card active")
	director.close_call(DispatchCall.OUTCOME_RESOLVED)
	assert_eq(hud.mode, DispatchHud.Mode.RESULT, "result card")
	assert_eq(hud.calls_panel.get_rows()[0], dispatch_call, "closed call in the list")


func test_map_marker_and_route_when_the_map_is_in_the_project() -> void:
	if not ResourceLoader.exists(DispatchDirector.MAP_MARKERS_PATH):
		return
	var markers: Script = load(DispatchDirector.MAP_MARKERS_PATH) as Script
	var registry: Object = markers.call(&"reset_shared") as Object
	_make()
	var dispatch_call: DispatchCall = director.force_call(&"shoplifting")
	if not assert_not_null(dispatch_call):
		return
	var marker_id: StringName = DispatchDirector.get_map_marker_id(dispatch_call)
	assert_true(bool(registry.call(&"has", marker_id)), "a dispatch icon on the map")
	assert_eq((registry.call(&"get_entry", marker_id) as Dictionary).get("kind", &""), DispatchDirector.MAP_KIND_DISPATCH)
	RadioSystem.answer_request(true)
	assert_true(bool(markers.call(&"has_waypoint")), "a route to the call")
	assert_true((markers.call(&"get_waypoint") as Vector3).is_equal_approx(dispatch_call.position), "to its place")
	world.set_player_position(dispatch_call.position + Vector3(20.0, 0.0, 0.0))
	_tick(STEP_S)
	assert_false(bool(markers.call(&"has_waypoint")), "no route on scene")
	markers.call(&"set_waypoint", Vector3(1300.0, 0.0, 2000.0))
	director.close_call(DispatchCall.OUTCOME_RESOLVED)
	assert_false(bool(registry.call(&"has", marker_id)), "icon gone with the call")
	assert_true(bool(markers.call(&"has_waypoint")), "the player's own waypoint stays")
	markers.call(&"reset_shared")

class_name DispatchDirector
extends Node
## Dispatch calls in the open world (CLAUDE.md §7.3, §7.6, §7.7, §7.11; partA, partD, partE §8.2).
## A GameWorld extension (data/world/game_world_extensions.tres): GameWorld adds dispatch_director.tscn
## and calls bind_world(). After mission 0.4 (GameState flag "unlock_dispatch_calls") it makes calls by
## the district's crime and the hour near the player, Shalom announces them, the player answers Y / N
## through RadioSystem's request, a beam marks the place, the suspects come from world.spawn_suspect(),
## and the result pays XP (RankSystem, source &"dispatch"), fixed station money (EconomySystem), the
## call's crime drop (CrimeSystem.apply_call_progress, x1.5 when clean) and trust.
## Calls a security camera sees go through CameraSystem (same pool, with its thumbnail); crimes the
## cameras report on their own become calls too. Open-world arrests pay the smaller partE §4.3 rewards.
## Mission 0.4's last step ("call_accepted") gets the scripted first call (a car blocking Street 6).

## A call was offered (Y / N).
signal call_offered(dispatch_call: DispatchCall)
## The player took the call.
signal call_accepted(dispatch_call: DispatchCall)
## The player said no, or did not answer.
signal call_declined(dispatch_call: DispatchCall)
## The player reached the place.
signal call_on_scene(dispatch_call: DispatchCall)
## Every suspect is arrested, gone or talked to.
signal call_settled(dispatch_call: DispatchCall)
## The call is over; dispatch_call.outcome and dispatch_call.result say how.
signal call_closed(dispatch_call: DispatchCall)
## The offered / active call or the history changed (HUD refresh).
signal calls_changed
## The place to drive to changed ([param active] false = no waypoint).
signal waypoint_changed(world_position: Vector3, active: bool)
## An open-world arrest was paid: {suspect_type, xp, money, crime, clean, district}.
signal open_world_arrest_rewarded(result: Dictionary)
## A street crime started that the player can see: {position, street_id, suspect}.
signal street_crime_started(info: Dictionary)

const GROUP: StringName = &"dispatch_director"
const SETTINGS_PATH: String = "res://data/dispatch/dispatch_settings.tres"
const HUD_SCENE_PATH: String = "res://ui/dispatch/dispatch_hud.tscn"
## Closed calls kept for the calls list.
const HISTORY_SIZE: int = 12
## Group of every suspect node this director spawned.
const SUSPECT_GROUP: StringName = &"dispatch_suspects"
const STREET_CRIME_WHAT_KEY: String = "CAM_WHAT_CAR_BREAK_IN"
const SPEAKER_DISPATCH: StringName = &"dispatch"
const SPEAKER_PLAYER: StringName = &"nesher_1"
## Group of the boys (AI area): kids are never in a line of fire and go home at curfew by themselves.
const KIDS_GROUP: StringName = &"kids"
## The shared map / minimap marker registry (static calls; optional: used only when the file exists).
const MAP_MARKERS_PATH: String = "res://ui/map/map_markers.gd"
const MAP_KIND_DISPATCH: StringName = &"dispatch"
const MAP_MARKER_PREFIX: String = "dispatch_call_"

@export var settings: DispatchSettings = null
## Seed of the call generator (0 = random).
@export var seed_value: int = 0
## Off: tick() runs only when called (tests).
@export var auto_tick: bool = true
## Off: no HUD is made (tests).
@export var build_hud: bool = true

var world: Node = null
var layout: DistrictLayout = null
var generator: DispatchGenerator = null
## The call waiting for Y / N (null when none).
var offered_call: DispatchCall = null
## The accepted call that is running (null when none).
var active_call: DispatchCall = null
## Closed calls, newest first.
var history: Array[DispatchCall] = []
var hud: CanvasLayer = null
var marker: DispatchMarker = null
## Master switch (debug / cut-scenes). The feature flag still decides whether calls come.
var enabled: bool = true
## Seconds until the next generated call.
var next_call_s: float = 0.0
## Seconds until the next street crime.
var next_street_crime_s: float = 0.0

var _suspects: Array[Node3D] = []
## Per suspect node (instance id): {call_id, armed, settled (&"", &"arrested", &"escaped", &"talked"),
## flee_s, counted_surrender, tackled}.
var _suspect_info: Dictionary = {}
## Nodes of closed calls / old street crimes that vanish once the player is far.
var _leftovers: Array[Node3D] = []
## Calls that wait for CameraSystem's call ({call, wait_s}), by crime id.
var _camera_waits: Dictionary = {}
## Request ids of calls that are gone (a "yes" to them gets a short answer).
var _stale_requests: Array[int] = []
## Crime ids this director reported to CameraSystem (their camera calls are never adopted twice).
var _own_crime_ids: Array[StringName] = []
## How many times the first call of mission 0.4 was offered.
var _tutorial_offers: int = 0
## Open-world suspects: instance id -> {node, suspect_type, district, paid}.
var _open_world: Dictionary = {}
var _street_crime: Dictionary = {}
var _tutorial_retry_s: float = -1.0
var _next_crime_number: int = 1
var _map_markers: Script = null
var _map_methods: Array[StringName] = []
var _map_checked: bool = false
## Where this director put the map waypoint (it clears only its own).
var _map_waypoint: Vector3 = Vector3.ZERO
var _map_waypoint_set: bool = false


func _ready() -> void:
	if settings == null:
		settings = load(SETTINGS_PATH) as DispatchSettings
	if settings == null:
		push_warning("DispatchDirector: no settings at %s, using defaults" % SETTINGS_PATH)
		settings = DispatchSettings.new()
	generator = DispatchGenerator.new(settings, layout, seed_value)
	next_call_s = settings.first_call_delay_s
	next_street_crime_s = settings.street_crime_first_delay_s
	RadioSystem.request_closed.connect(_on_request_closed)
	CameraSystem.camera_call_created.connect(_on_camera_call_created)
	MissionManager.step_started.connect(_on_step_started)
	MissionManager.mission_started.connect(_on_mission_started)


func _process(delta: float) -> void:
	if auto_tick:
		tick(delta)


## GameWorld calls this after adding the extension: keeps the world, its layout, makes the marker and
## the HUD, and offers the first call if mission 0.4 already waits for it.
func bind_world(game_world: Node) -> void:
	world = game_world
	add_to_group(GROUP)
	layout = game_world.get("layout") as DistrictLayout
	generator.layout = layout
	var root_3d: Node3D = game_world.get("world_root") as Node3D
	marker = DispatchMarker.new()
	marker.name = "DispatchMarker"
	marker.height_m = settings.marker_height_m
	if root_3d != null:
		root_3d.add_child(marker)
	else:
		add_child(marker)
	marker.hide_marker()
	if build_hud and ResourceLoader.exists(HUD_SCENE_PATH):
		var hud_scene: PackedScene = load(HUD_SCENE_PATH) as PackedScene
		hud = hud_scene.instantiate() as CanvasLayer
		var hud_parent: Node = game_world.get("hud_root") as Node
		if hud_parent != null:
			hud_parent.add_child(hud)
		else:
			add_child(hud)
		if hud.has_method(&"bind_director"):
			hud.call(&"bind_director", self)
	_check_tutorial_step()


## One update of everything (the real game calls it from _process; tests call it with a step).
func tick(delta: float) -> void:
	if world == null:
		return
	_update_tutorial(delta)
	_update_camera_waits(delta)
	if active_call != null:
		_update_active(delta)
	elif offered_call == null:
		_update_generation(delta)
	_update_open_world()
	_update_street_crime(delta)
	_update_leftovers()


# --- Where the player is ------------------------------------------------------------------------------------

## Player position from the world (Vector3.ZERO without a world).
func get_player_position() -> Vector3:
	if world == null or not world.has_method(&"get_player_position"):
		return Vector3.ZERO
	return world.call(&"get_player_position") as Vector3


## The player's vehicle, or null on foot.
func get_player_vehicle() -> Node3D:
	if world == null or not world.has_method(&"get_player_vehicle"):
		return null
	return world.call(&"get_player_vehicle") as Node3D


## CrimeSystem index of the district the player is in (-1 outside the layout).
func get_player_district() -> int:
	if layout == null:
		return -1
	var position: Vector3 = get_player_position()
	if not layout.bounds.has_point(Vector2(position.x, position.z)):
		return -1
	return CrimeSystem.get_district_index(layout.district_id)


## Ground distance from the player to [param point].
func distance_to_player(point: Vector3) -> float:
	var position: Vector3 = get_player_position()
	return Vector2(position.x - point.x, position.z - point.z).length()


# --- Making and offering calls ------------------------------------------------------------------------------

## True when a random call may come now: the feature is open, no story mission runs, no call is
## offered or running, no other Y / N waits and the player is in the district.
func can_generate() -> bool:
	if not enabled or world == null:
		return false
	if not bool(GameState.get_flag(settings.feature_flag, false)):
		return false
	if MissionManager.has_active_mission() or active_call != null or offered_call != null:
		return false
	if RadioSystem.has_active_request():
		return false
	return get_player_district() >= 0


## Makes a call near the player now (by the crime tier, the hour and the rank), or of [param type_id].
## Returns null when nothing fits. Does not offer it.
func generate_call(type_id: StringName = &"") -> DispatchCall:
	var district: int = get_player_district()
	if district < 0:
		district = CrimeSystem.get_district_index(layout.district_id) if layout != null else 0
	var origin: Vector3 = get_player_position()
	if type_id != &"":
		var call_type: DispatchCallType = generator.get_type(type_id)
		if call_type == null:
			return null
		return generator.make_call(call_type, generator.pick_place(call_type, origin), RankSystem.rank, district)
	return generator.generate(origin, CrimeSystem.get_tier(district), TimeWeather.hour, RankSystem.rank, district)


## Offers [param dispatch_call]: Shalom announces it and a Y / N request opens. A place that a working
## security camera sees goes through CameraSystem first (its call carries the thumbnail).
## Returns false when another call is offered or running.
func offer_call(dispatch_call: DispatchCall) -> bool:
	if dispatch_call == null or offered_call != null or active_call != null:
		return false
	offered_call = dispatch_call
	dispatch_call.state = DispatchCall.STATE_OFFERED
	dispatch_call.day = TimeWeather.day
	dispatch_call.minute = TimeWeather.get_minute_of_day()
	var camera_id: StringName = &""
	if dispatch_call.source == DispatchCall.SOURCE_DISPATCH:
		camera_id = find_camera_seeing(dispatch_call.position)
	if camera_id != &"":
		dispatch_call.crime_id = StringName("dispatch_crime_%d" % _next_crime_number)
		_next_crime_number += 1
		_own_crime_ids.append(dispatch_call.crime_id)
		_camera_waits[dispatch_call.crime_id] = {"call": dispatch_call, "wait_s": settings.camera_adopt_wait_s}
		var crime: Dictionary = {"id": dispatch_call.crime_id, "position": dispatch_call.position, "district": dispatch_call.district, "what_key": dispatch_call.what_key}
		CameraSystem.create_camera_call(camera_id, crime)
	else:
		_open_request(dispatch_call)
	if dispatch_call.source != DispatchCall.SOURCE_TUTORIAL:
		_announce(dispatch_call)
	elif _tutorial_offers > 0:
		RadioSystem.say(SPEAKER_DISPATCH, "DISPATCH_TUTORIAL_AGAIN", RadioSystem.PRIORITY_URGENT)
	_map_add_call(dispatch_call)
	call_offered.emit(dispatch_call)
	calls_changed.emit()
	return true


## Makes and offers a call now (debug key / tests). Returns the call or null.
func force_call(type_id: StringName = &"") -> DispatchCall:
	var dispatch_call: DispatchCall = generate_call(type_id)
	if dispatch_call != null and offer_call(dispatch_call):
		return dispatch_call
	return null


## Text of the place for the HUD: "Street 6 corner of Liberty Avenue" or "Street 6".
func get_place_text(dispatch_call: DispatchCall) -> String:
	if dispatch_call == null or dispatch_call.street_id == &"":
		return tr("DISPATCH_PLACE_UNKNOWN")
	var street_name: String = _street_name(dispatch_call.street_id)
	if dispatch_call.cross_street_id == &"":
		return tr("DISPATCH_CARD_STREET").format({"street": street_name})
	return tr("DISPATCH_CARD_CORNER").format({"street": street_name, "cross": _street_name(dispatch_call.cross_street_id)})


func _street_name(street_id: StringName) -> String:
	if layout == null:
		return String(street_id)
	return tr(str(layout.get_street(street_id).get("name_key", String(street_id))))


func _open_request(dispatch_call: DispatchCall) -> void:
	var args: Dictionary = {
		"type": tr(dispatch_call.get_name_key()),
		"place": get_place_text(dispatch_call),
		"dispatch_call": dispatch_call.id,
	}
	dispatch_call.request_id = RadioSystem.open_request(SPEAKER_DISPATCH, "DISPATCH_REQUEST", args, settings.offer_timeout_s, Callable(), false, false)


func _announce(dispatch_call: DispatchCall) -> void:
	if dispatch_call.type == null:
		return
	RadioSystem.say(SPEAKER_DISPATCH, dispatch_call.type.announce_key, RadioSystem.PRIORITY_URGENT)
	var place_key: String = generator.get_place_key(dispatch_call.street_id, dispatch_call.cross_street_id)
	if not place_key.is_empty() and tr(place_key) != place_key:
		RadioSystem.say(SPEAKER_DISPATCH, place_key, RadioSystem.PRIORITY_URGENT)


func _update_generation(delta: float) -> void:
	next_call_s -= delta
	if next_call_s > 0.0:
		return
	if not can_generate():
		next_call_s = settings.retry_s
		return
	var dispatch_call: DispatchCall = generate_call()
	if dispatch_call == null or not offer_call(dispatch_call):
		next_call_s = settings.retry_s


func _schedule_next_call() -> void:
	var district: int = get_player_district()
	var crime_value: float = CrimeSystem.get_crime(district) if district >= 0 else 50.0
	next_call_s = generator.next_interval(crime_value, TimeWeather.is_night)


# --- Y / N ---------------------------------------------------------------------------------------------------

func _on_request_closed(request_id: int, result: StringName) -> void:
	if offered_call != null and offered_call.request_id == request_id:
		if result == RadioSystem.RESULT_ACCEPTED:
			accept_offered()
		else:
			decline_offered(result)
	elif _stale_requests.has(request_id):
		_stale_requests.erase(request_id)
		if result == RadioSystem.RESULT_ACCEPTED:
			RadioSystem.say(SPEAKER_DISPATCH, "DISPATCH_CALL_GONE", RadioSystem.PRIORITY_NORMAL)


## The player took the offered call: waypoint, marker, partner line. Returns false when none is offered.
func accept_offered() -> bool:
	var dispatch_call: DispatchCall = offered_call
	if dispatch_call == null:
		return false
	offered_call = null
	active_call = dispatch_call
	dispatch_call.state = DispatchCall.STATE_EN_ROUTE
	dispatch_call.elapsed_s = 0.0
	dispatch_call.time_left_s = dispatch_call.time_limit_s
	if dispatch_call.source != DispatchCall.SOURCE_CAMERA:
		RadioSystem.say(SPEAKER_PLAYER, "DISPATCH_PLAYER_ACCEPT", RadioSystem.PRIORITY_URGENT)
	_say_partner_line(dispatch_call, 0)
	if dispatch_call.source == DispatchCall.SOURCE_TUTORIAL:
		_tutorial_retry_s = -1.0
		MissionManager.report_event(settings.tutorial_event_id)
	if marker != null:
		marker.show_at(dispatch_call.position)
	_set_waypoint(dispatch_call.position, true)
	call_accepted.emit(dispatch_call)
	calls_changed.emit()
	return true


## The player said no (or did not answer): no penalty in free patrol (partF). Returns false when no
## call is offered.
func decline_offered(result: StringName = RadioSystem.RESULT_DECLINED) -> bool:
	var dispatch_call: DispatchCall = offered_call
	if dispatch_call == null:
		return false
	offered_call = null
	dispatch_call.state = DispatchCall.STATE_CLOSED
	dispatch_call.outcome = DispatchCall.OUTCOME_DECLINED
	dispatch_call.result = {"declined_by": result}
	_map_remove_call(dispatch_call)
	if dispatch_call.source != DispatchCall.SOURCE_CAMERA:
		RadioSystem.say(SPEAKER_DISPATCH, "DISPATCH_DECLINE_ACK", RadioSystem.PRIORITY_NORMAL)
	_push_history(dispatch_call)
	if dispatch_call.source == DispatchCall.SOURCE_TUTORIAL:
		_tutorial_retry_s = settings.tutorial_retry_s
	else:
		_schedule_next_call()
	call_declined.emit(dispatch_call)
	calls_changed.emit()
	return true


func _say_partner_line(dispatch_call: DispatchCall, index: int) -> void:
	if dispatch_call.type == null or index >= dispatch_call.type.partner_line_keys.size():
		return
	var speaker: StringName = &"rafi"
	if index < dispatch_call.type.partner_speakers.size():
		speaker = dispatch_call.type.partner_speakers[index]
	RadioSystem.say(speaker, dispatch_call.type.partner_line_keys[index], RadioSystem.PRIORITY_CHATTER, {}, RadioSystem.CHANNEL_VOICE)


# --- Security cameras ----------------------------------------------------------------------------------------

## World position of a security camera: the pose the world registered, else the layout's camera point,
## else CameraSystem's data pose.
func camera_world_position(camera_id: StringName) -> Vector3:
	if CameraSystem.has_world_pose(camera_id):
		return CameraSystem.get_point_position(camera_id)
	if layout != null:
		var point: Dictionary = layout.get_camera(camera_id)
		if not point.is_empty():
			return point.get("position", Vector3.ZERO) as Vector3
	return CameraSystem.get_point_position(camera_id)


## The nearest working (installed, not broken) camera within the crime range of [param point], or &"".
func find_camera_seeing(point: Vector3) -> StringName:
	var best: StringName = &""
	var best_distance: float = INF
	for camera_id: StringName in CameraSystem.installed:
		if not CameraSystem.is_working(camera_id):
			continue
		var distance: float = camera_world_position(camera_id).distance_to(point)
		if distance <= Constants.CAMERA_CRIME_RANGE_M and distance < best_distance:
			best_distance = distance
			best = camera_id
	return best


func _update_camera_waits(delta: float) -> void:
	if _camera_waits.is_empty():
		return
	for crime_id: Variant in _camera_waits.keys():
		var wait: Dictionary = _camera_waits[crime_id] as Dictionary
		wait["wait_s"] = float(wait["wait_s"]) - delta
		if float(wait["wait_s"]) > 0.0:
			continue
		_camera_waits.erase(crime_id)
		var dispatch_call: DispatchCall = wait["call"] as DispatchCall
		if dispatch_call == offered_call and dispatch_call.request_id < 0:
			_open_request(dispatch_call)


func _on_camera_call_created(camera_call: Dictionary) -> void:
	var crime_id: StringName = camera_call.get("crime_id", &"") as StringName
	if _camera_waits.has(crime_id):
		var dispatch_call: DispatchCall = (_camera_waits[crime_id] as Dictionary)["call"] as DispatchCall
		_camera_waits.erase(crime_id)
		if dispatch_call != offered_call or dispatch_call.request_id >= 0:
			_stale_requests.append(int(camera_call.get("request_id", -1)))
			return
		_adopt_camera_data(dispatch_call, camera_call)
		calls_changed.emit()
		return
	if _own_crime_ids.has(crime_id):
		_stale_requests.append(int(camera_call.get("request_id", -1)))
		return
	if adopt_camera_call(camera_call) == null:
		# Busy with another call: another unit takes this one; a late "yes" gets a short answer.
		_stale_requests.append(int(camera_call.get("request_id", -1)))


## A crime that a security camera saw on its own (CameraSystem opened the Y / N): it becomes a call
## of the type its "what" maps to, at the camera's place. Ignored while another call is offered or
## running (another unit takes it). Returns the call or null.
func adopt_camera_call(camera_call: Dictionary) -> DispatchCall:
	if world == null or offered_call != null or active_call != null:
		return null
	var what_key: String = str(camera_call.get("what_key", ""))
	var type_id: StringName = settings.camera_what_to_type.get(what_key, settings.camera_default_type_id) as StringName
	var call_type: DispatchCallType = generator.get_type(type_id)
	if call_type == null:
		return null
	var camera_id: StringName = camera_call.get("camera_id", &"") as StringName
	var place: Dictionary = _place_near(call_type, camera_world_position(camera_id))
	var district: int = int(camera_call.get("district", 0))
	var dispatch_call: DispatchCall = generator.make_call(call_type, place, RankSystem.rank, district, DispatchCall.SOURCE_CAMERA)
	_adopt_camera_data(dispatch_call, camera_call)
	offered_call = dispatch_call
	dispatch_call.day = TimeWeather.day
	dispatch_call.minute = TimeWeather.get_minute_of_day()
	next_call_s = maxf(next_call_s, settings.retry_s)
	_announce(dispatch_call)
	_map_add_call(dispatch_call)
	call_offered.emit(dispatch_call)
	calls_changed.emit()
	return dispatch_call


func _adopt_camera_data(dispatch_call: DispatchCall, camera_call: Dictionary) -> void:
	dispatch_call.source = DispatchCall.SOURCE_CAMERA
	dispatch_call.camera_id = camera_call.get("camera_id", &"") as StringName
	dispatch_call.thumbnail_id = str(camera_call.get("thumbnail_id", ""))
	dispatch_call.crime_id = camera_call.get("crime_id", &"") as StringName
	dispatch_call.request_id = int(camera_call.get("request_id", -1))
	var what_key: String = str(camera_call.get("what_key", ""))
	if not what_key.is_empty():
		dispatch_call.what_key = what_key


func _place_near(call_type: DispatchCallType, point: Vector3) -> Dictionary:
	var lots: Array[Dictionary] = generator.find_lots(call_type.place_kinds, point, 0.0, Constants.CAMERA_CRIME_RANGE_M)
	var best: Dictionary = {}
	var best_distance: float = INF
	for lot: Dictionary in lots:
		var front: Vector3 = generator.lot_front(lot)["position"] as Vector3
		var distance: float = front.distance_to(Vector3(point.x, 0.0, point.z))
		if distance < best_distance:
			best_distance = distance
			best = lot
	var place: Dictionary = {}
	if best.is_empty():
		place = {"place_id": &"", "position": Vector3(point.x, 0.0, point.z), "yaw": 0.0}
	else:
		var front_data: Dictionary = generator.lot_front(best)
		place = {"place_id": best.get("id", &"") as StringName, "position": front_data["position"], "yaw": front_data["yaw"]}
	place.merge(generator.describe_place(place["position"] as Vector3))
	return place


# --- The running call ----------------------------------------------------------------------------------------

func _update_active(delta: float) -> void:
	var dispatch_call: DispatchCall = active_call
	dispatch_call.elapsed_s += delta
	if dispatch_call.type != null and dispatch_call.type.kid_call and not TimeWeather.are_kids_outside():
		# No boys on the street after curfew (CLAUDE.md 7.2): the boy went home, the call closes for free.
		dispatch_call.result_line_key = "DISPATCH_RESULT_KID_HOME"
		close_call(DispatchCall.OUTCOME_CANCELLED)
		return
	var distance: float = distance_to_player(dispatch_call.position)
	match dispatch_call.state:
		DispatchCall.STATE_EN_ROUTE:
			dispatch_call.time_left_s -= delta
			if _suspects.is_empty() and dispatch_call.suspects_count > 0 and distance <= settings.spawn_radius_m:
				_spawn_suspects(dispatch_call)
			if distance <= settings.arrive_radius_m:
				_arrive(dispatch_call)
			elif dispatch_call.time_left_s <= 0.0:
				close_call(DispatchCall.OUTCOME_EXPIRED)
		DispatchCall.STATE_ON_SCENE:
			_update_suspects(dispatch_call, delta)
			if dispatch_call.is_settled():
				_settle(dispatch_call)
			elif distance > settings.leave_radius_m:
				for instance_id: Variant in _suspect_info.keys():
					_mark_suspect_id(int(instance_id), &"escaped")
				_settle(dispatch_call)
		DispatchCall.STATE_TRANSPORT:
			_update_transport(dispatch_call, delta, distance)


func _arrive(dispatch_call: DispatchCall) -> void:
	dispatch_call.state = DispatchCall.STATE_ON_SCENE
	dispatch_call.response_s = dispatch_call.elapsed_s
	if dispatch_call.suspects_count > 0 and _suspects.is_empty():
		_spawn_suspects(dispatch_call)
	if dispatch_call.type != null and dispatch_call.type.flee_on_arrival:
		_run_on_arrival()
	RadioSystem.say(SPEAKER_PLAYER, "DISPATCH_PLAYER_ON_SCENE", RadioSystem.PRIORITY_NORMAL)
	_say_partner_line(dispatch_call, 1)
	if marker != null:
		marker.hide_marker()
	_set_waypoint(dispatch_call.position, false)
	call_on_scene.emit(dispatch_call)
	calls_changed.emit()
	if dispatch_call.is_settled():
		_settle(dispatch_call)


## Thieves and car thieves run when the police arrive (partE §8.2): the AI suspects start running away
## from the player (the older stand-in suspects do it themselves through may_flee_on_approach).
func _run_on_arrival() -> void:
	var from: Vector3 = get_player_position()
	for suspect: Node3D in _suspects:
		var ai: Suspect = suspect as Suspect
		if ai == null or not is_instance_valid(ai) or ai.arrestable == null:
			continue
		if ai.arrestable.state == ArrestableComponent.State.FREE:
			ai.gather_facts(from)
			ai.arrestable.force_state(ArrestableComponent.State.FLEEING)


func _spawn_suspects(dispatch_call: DispatchCall) -> void:
	if dispatch_call.type == null:
		dispatch_call.suspects_count = 0
		return
	var side: Vector3 = Vector3(cos(dispatch_call.yaw), 0.0, -sin(dispatch_call.yaw))
	for i: int in dispatch_call.suspects_count:
		var lateral: float = (float(i) - float(dispatch_call.suspects_count - 1) * 0.5) * settings.suspect_spread_m
		var at: Vector3 = dispatch_call.position + side * lateral
		var suspect: Node3D = null
		var armed: bool = dispatch_call.armed and i == 0
		if dispatch_call.type.kid_call:
			# CLAUDE.md §7.7: a gang kid is a boy who is talked to, never tackled or cuffed. He comes from
			# the AI area's gang kid (KidBrain), never from spawn_suspect (which makes grown-ups).
			suspect = _spawn_kid(dispatch_call, at, dispatch_call.id * 97 + i + 1)
			armed = false
		elif world != null and world.has_method(&"spawn_suspect"):
			suspect = world.call(&"spawn_suspect", _suspect_config(dispatch_call, i, at, armed)) as Node3D
		if suspect == null:
			continue
		_track_suspect(dispatch_call, suspect, armed)
	if _suspects.is_empty():
		dispatch_call.suspects_count = 0
	else:
		dispatch_call.suspects_count = _suspects.size()


## The spawn_suspect() config of suspect [param index] of a call: the AI suspect's keys (SuspectConfig:
## archetype, armed, may_shoot, home_district, escape rule, flee area; report_to_mission off, so a call
## suspect never counts for a story mission, and no "id") plus the older stand-in keys (suspect_type,
## surrender_chance, may_flee_on_approach, is_child), which the AI suspect ignores.
func _suspect_config(dispatch_call: DispatchCall, index: int, at: Vector3, armed: bool) -> Dictionary:
	var suspect_type: StringName = dispatch_call.type.suspect_type
	return {
		"name": "DispatchSuspect_%d_%d" % [dispatch_call.id, index],
		"position": at,
		"yaw": dispatch_call.yaw,
		"archetype": settings.archetype_by_suspect_type.get(suspect_type, &"thief") as StringName,
		"armed": armed,
		"may_shoot": armed and settings.armed_may_shoot,
		"severe_crime": suspect_type == &"armed_soldier",
		"preferred_flight": &"foot" if dispatch_call.type.flee_on_arrival else &"any",
		"home_district": dispatch_call.district,
		"escape_distance_m": settings.escape_distance_m,
		"escape_after_s": settings.escape_grace_s,
		"flee_area_center": dispatch_call.position,
		"flee_area_radius": settings.suspect_flee_area_m,
		"report_to_mission": false,
		"suspect_type": suspect_type,
		"surrender_chance": dispatch_call.type.surrender_chance,
		"may_flee_on_approach": dispatch_call.type.flee_on_arrival,
		"is_child": false,
		"look_seed": dispatch_call.id * 97 + index + 1,
		"context": &"dispatch",
		"call_id": dispatch_call.id,
	}


## The boy of a gang-kid call (ActorFactory's gang kid: runs from the police, stops within 3 m, E = talk,
## then walks to the youth club), under the world's 3D root.
func _spawn_kid(dispatch_call: DispatchCall, at: Vector3, look_seed: int) -> Node3D:
	var parent: Node = world.get("world_root") as Node if world != null else null
	if parent == null:
		parent = world if world != null else self
	return ActorFactory.spawn_gang_kid(parent, at, dispatch_call.district, _location_position(settings.kid_home_location_id), look_seed)


func _track_suspect(dispatch_call: DispatchCall, suspect: Node3D, armed: bool) -> void:
	_suspects.append(suspect)
	suspect.add_to_group(SUSPECT_GROUP)
	_suspect_info[suspect.get_instance_id()] = {"node": suspect, "call_id": dispatch_call.id, "armed": armed, "settled": &"", "flee_s": 0.0, "counted_surrender": false, "tackled": false, "loaded": false}
	_connect_arrest(suspect, _on_suspect_arrested)
	_connect_signal(suspect, &"talked", _on_suspect_talked)
	# The AI suspect reports these himself (AI hand-off): his own escape rule (given the call's numbers in
	# the config), the rear door of a police car, and his shots.
	_connect_signal(suspect, &"escaped", _on_suspect_escaped)
	_connect_signal(suspect, &"loaded_in_vehicle", _on_suspect_loaded)
	_connect_signal(suspect, &"shot_fired", _on_suspect_shot)
	var arrestable: ArrestableComponent = _arrestable_of(suspect)
	if arrestable != null:
		arrestable.state_changed.connect(_on_suspect_state_changed.bind(suspect))


func _arrestable_of(suspect: Node) -> ArrestableComponent:
	if suspect == null:
		return null
	return suspect.get("arrestable") as ArrestableComponent


## Calls [param handler](suspect) when the suspect is cuffed: through his own "arrested" signal when he
## has one (the AI suspect emits it after the cuffs; whatever its arguments), else through his
## ArrestableComponent. One connection only, never MissionManager.connect_arrestable (the AI suspect
## reports to MissionManager himself, and call suspects have that switched off).
func _connect_arrest(suspect: Node3D, handler: Callable) -> void:
	if suspect.has_signal(&"arrested"):
		_connect_signal(suspect, &"arrested", handler)
		return
	var component: ArrestableComponent = _arrestable_of(suspect)
	if component != null:
		component.arrested.connect(handler.bind(suspect))


## Connects [param signal_name] of [param node] (if it has it) to [param handler](node), dropping the
## signal's own arguments.
func _connect_signal(node: Node, signal_name: StringName, handler: Callable) -> void:
	if not node.has_signal(signal_name):
		return
	var argument_count: int = 0
	for entry: Dictionary in node.get_signal_list():
		if entry["name"] == String(signal_name):
			argument_count = (entry["args"] as Array).size()
			break
	node.connect(signal_name, handler.bind(node).unbind(argument_count))


func _on_suspect_arrested(suspect: Node3D) -> void:
	_mark_suspect(suspect, &"arrested")


func _on_suspect_talked(suspect: Node3D) -> void:
	if _mark_suspect(suspect, &"talked") and suspect is KidBrain and (suspect as KidBrain).home_district >= 0:
		# KidBrain.talk() already raised trust in his district (youth club +2): the call doesn't add it again.
		active_call.talk_trust_given += 1


func _on_suspect_escaped(suspect: Node3D) -> void:
	_mark_suspect(suspect, &"escaped")


## The AI put an arrested suspect of the running call into a police car (E at the rear door).
func _on_suspect_loaded(suspect: Node3D) -> void:
	var info: Dictionary = _suspect_info.get(suspect.get_instance_id(), {}) as Dictionary
	if info.is_empty() or active_call == null or int(info["call_id"]) != active_call.id:
		return
	info["loaded"] = true
	if active_call.state == DispatchCall.STATE_TRANSPORT:
		_set_loaded(false)


func _on_suspect_shot(suspect: Node3D) -> void:
	var info: Dictionary = _suspect_info.get(suspect.get_instance_id(), {}) as Dictionary
	if not info.is_empty():
		report_incident(&"shot_fired", int(info["call_id"]))


func _on_suspect_state_changed(new_state: int, old_state: int, suspect: Node3D) -> void:
	var info: Dictionary = _suspect_info.get(suspect.get_instance_id(), {}) as Dictionary
	if info.is_empty() or active_call == null or int(info["call_id"]) != active_call.id:
		return
	if new_state == ArrestableComponent.State.DOWN:
		info["tackled"] = true
	var gave_up: bool = new_state == ArrestableComponent.State.SURRENDERED or (new_state == ArrestableComponent.State.KNEELING and old_state != ArrestableComponent.State.DOWN)
	if gave_up and bool(info["armed"]) and not bool(info["counted_surrender"]) and not bool(info["tackled"]):
		info["counted_surrender"] = true
		active_call.surrendered_armed_count += 1


## Records how a suspect of the running call ended: &"arrested", &"escaped" or &"talked" (the boy).
## Counts once per suspect. Returns false when the node is not a suspect of the running call.
func _mark_suspect(suspect: Node3D, how: StringName) -> bool:
	if suspect == null or not is_instance_valid(suspect):
		return false
	return _mark_suspect_id(suspect.get_instance_id(), how)


func _mark_suspect_id(instance_id: int, how: StringName) -> bool:
	if active_call == null:
		return false
	var info: Dictionary = _suspect_info.get(instance_id, {}) as Dictionary
	if info.is_empty() or int(info["call_id"]) != active_call.id or info["settled"] != &"":
		return false
	info["settled"] = how
	match how:
		&"arrested":
			active_call.arrested_count += 1
		&"talked":
			active_call.talked_count += 1
		_:
			active_call.escaped_count += 1
	calls_changed.emit()
	return true


## Marks [param suspect] of the running call as arrested (for arrest paths that do not emit a
## signal, e.g. a future taser or vehicle block). Returns false when it is not one.
func notify_suspect_arrested(suspect: Node3D) -> bool:
	return _mark_suspect(suspect, &"arrested")


## Marks [param suspect] of the running call as gone (e.g. the AI reached an exit). Returns false when
## it is not one.
func notify_suspect_escaped(suspect: Node3D) -> bool:
	return _mark_suspect(suspect, &"escaped")


func _update_suspects(dispatch_call: DispatchCall, delta: float) -> void:
	for instance_id: Variant in _suspect_info.keys():
		var info: Dictionary = _suspect_info[instance_id] as Dictionary
		if info["settled"] != &"":
			continue
		if not is_instance_valid(info["node"]):
			_mark_suspect_id(int(instance_id), &"escaped")
			continue
		var suspect: Node3D = info["node"] as Node3D
		if suspect.has_signal(&"escaped"):
			continue
		var away: float = distance_to_player(suspect.global_position)
		var arrestable: ArrestableComponent = _arrestable_of(suspect)
		var fleeing: bool = arrestable == null or arrestable.state == ArrestableComponent.State.FLEEING
		if away > settings.escape_distance_m and fleeing:
			info["flee_s"] = float(info["flee_s"]) + delta
			if float(info["flee_s"]) >= settings.escape_grace_s:
				_mark_suspect(suspect, &"escaped")
		else:
			info["flee_s"] = 0.0


func _settle(dispatch_call: DispatchCall) -> void:
	call_settled.emit(dispatch_call)
	if dispatch_call.arrested_count > 0:
		dispatch_call.state = DispatchCall.STATE_TRANSPORT
		dispatch_call.transport_left_s = settings.transport_window_s
		RadioSystem.say(SPEAKER_DISPATCH, "DISPATCH_TRANSPORT_OFFER", RadioSystem.PRIORITY_NORMAL)
		calls_changed.emit()
		if _any_arrested_loaded():
			_set_loaded(false)
		return
	close_call(DispatchCall.OUTCOME_RESOLVED if dispatch_call.talked_count > 0 or dispatch_call.suspects_count == 0 else DispatchCall.OUTCOME_ESCAPED)


func _update_transport(dispatch_call: DispatchCall, delta: float, distance: float) -> void:
	dispatch_call.transport_left_s -= delta
	var vehicle: Node3D = get_player_vehicle()
	if not dispatch_call.loaded:
		if vehicle != null and not _arrested_use_rear_door() and _near_arrested(vehicle.global_position):
			notify_suspects_loaded()
		elif dispatch_call.transport_left_s <= 0.0 or distance > settings.leave_radius_m:
			RadioSystem.say(SPEAKER_DISPATCH, "DISPATCH_TRANSPORT_OTHER_UNIT", RadioSystem.PRIORITY_NORMAL)
			close_call(DispatchCall.OUTCOME_RESOLVED)
		return
	var station: Vector3 = _station_position()
	if vehicle != null and Vector2(vehicle.global_position.x - station.x, vehicle.global_position.z - station.z).length() <= settings.station_radius_m:
		dispatch_call.self_transport = true
		close_call(DispatchCall.OUTCOME_RESOLVED)


func _near_arrested(point: Vector3) -> bool:
	for suspect: Node3D in _suspects:
		if not is_instance_valid(suspect):
			continue
		var info: Dictionary = _suspect_info.get(suspect.get_instance_id(), {}) as Dictionary
		if info.get("settled", &"") != &"arrested":
			continue
		if Vector2(suspect.global_position.x - point.x, suspect.global_position.z - point.z).length() <= settings.load_radius_m:
			return true
	return false


## True when an arrested suspect of the running call goes into the car through the AI's rear door
## (he has the "loaded_in_vehicle" signal): the stand-in "get into a car next to him" rule is then off.
func _arrested_use_rear_door() -> bool:
	for suspect: Node3D in _suspects:
		if is_instance_valid(suspect) and suspect.has_signal(&"loaded_in_vehicle"):
			var info: Dictionary = _suspect_info.get(suspect.get_instance_id(), {}) as Dictionary
			if info.get("settled", &"") == &"arrested":
				return true
	return false


func _any_arrested_loaded() -> bool:
	for info: Variant in _suspect_info.values():
		var entry: Dictionary = info as Dictionary
		if active_call != null and int(entry["call_id"]) == active_call.id and entry["settled"] == &"arrested" and bool(entry.get("loaded", false)):
			return true
	return false


## The arrested suspects of the running call are in the player's car (the stand-in rule: the player
## got into a vehicle next to them; the AI suspect's rear door does it by itself). Driving to the
## station then pays the +25% self-transport bonus. Returns false when nothing waits for transport.
func notify_suspects_loaded() -> bool:
	return _set_loaded(true)


func _set_loaded(hide_arrested: bool) -> bool:
	if active_call == null or active_call.state != DispatchCall.STATE_TRANSPORT or active_call.loaded:
		return false
	active_call.loaded = true
	for suspect: Node3D in _suspects:
		if not hide_arrested or not is_instance_valid(suspect):
			continue
		var info: Dictionary = _suspect_info.get(suspect.get_instance_id(), {}) as Dictionary
		if info.get("settled", &"") == &"arrested":
			suspect.visible = false
			suspect.process_mode = Node.PROCESS_MODE_DISABLED
	RadioSystem.say(SPEAKER_PLAYER, "DISPATCH_PLAYER_TRANSPORT", RadioSystem.PRIORITY_NORMAL)
	if marker != null:
		marker.show_at(_station_position())
	_set_waypoint(_station_position(), true)
	calls_changed.emit()
	return true


func _station_position() -> Vector3:
	return _location_position(settings.station_location_id)


## World position of a location: the world's get_location(), else the layout's, else ZERO.
func _location_position(location_id: StringName) -> Vector3:
	if world != null and world.has_method(&"get_location"):
		var where: Transform3D = world.call(&"get_location", location_id) as Transform3D
		if where != Transform3D.IDENTITY:
			return where.origin
	if layout != null:
		var location: Dictionary = layout.get_location(location_id)
		if not location.is_empty():
			return location.get("position", Vector3.ZERO) as Vector3
	return Vector3.ZERO


## Something happened in the running call (or in [param call_id]): &"civilian_hurt", &"unjustified_shot",
## &"shot_fired", &"shot_prevented", &"life_saved" or &"suspect_not_survived". The weapon / AI systems
## call this. Returns false when no such call runs.
func report_incident(kind: StringName, call_id: int = -1) -> bool:
	if active_call == null or (call_id >= 0 and call_id != active_call.id):
		return false
	active_call.add_incident(kind)
	calls_changed.emit()
	return true


## Ends the running call with [param outcome] and pays it (DispatchRewards). Returns the result.
func close_call(outcome: StringName) -> Dictionary:
	var dispatch_call: DispatchCall = active_call
	if dispatch_call == null:
		return {}
	dispatch_call.state = DispatchCall.STATE_CLOSED
	dispatch_call.outcome = outcome
	match outcome:
		DispatchCall.OUTCOME_RESOLVED, DispatchCall.OUTCOME_ESCAPED:
			dispatch_call.result = apply_rewards(dispatch_call)
			if outcome == DispatchCall.OUTCOME_ESCAPED:
				dispatch_call.result["crime"] = float(dispatch_call.result.get("crime", 0.0)) + CrimeSystem.apply_event(dispatch_call.district, &"crime_succeeded")
		DispatchCall.OUTCOME_EXPIRED:
			var crime_change: float = CrimeSystem.apply_event(dispatch_call.district, &"call_unanswered")
			CrimeSystem.apply_trust_event(dispatch_call.district, &"call_unanswered")
			dispatch_call.result = {"xp": 0, "money": 0, "crime": crime_change, "clean": false}
		_:
			dispatch_call.result = {"xp": 0, "money": 0, "crime": 0.0, "clean": false}
	_say_result(dispatch_call)
	active_call = null
	for suspect: Node3D in _suspects:
		if is_instance_valid(suspect):
			_leftovers.append(suspect)
	_suspects.clear()
	_suspect_info.clear()
	if marker != null:
		marker.hide_marker()
	_set_waypoint(dispatch_call.position, false)
	_map_remove_call(dispatch_call)
	_push_history(dispatch_call)
	_schedule_next_call()
	call_closed.emit(dispatch_call)
	calls_changed.emit()
	return dispatch_call.result


## Pays a finished call (see DispatchRewards.plan): XP with the bonuses, fixed money, crime drop and
## trust. Returns {xp, money, crime, clean, self_transport, bonuses, trust_events}.
func apply_rewards(dispatch_call: DispatchCall) -> Dictionary:
	var plan: Dictionary = DispatchRewards.plan(dispatch_call, settings.fast_response_s)
	var xp_total: int = 0
	if int(plan["base_xp"]) > 0:
		xp_total += RankSystem.add_xp(DispatchRewards.XP_SOURCE, int(plan["base_xp"]), bool(plan["clean"]), bool(plan["self_transport"]))
	for bonus_id: StringName in plan["bonus_ids"] as Array[StringName]:
		xp_total += RankSystem.add_bonus_xp(bonus_id)
	var money: int = 0
	if int(plan["money"]) > 0:
		money = EconomySystem.award_fixed_station_income(int(plan["money"]), DispatchRewards.MONEY_SOURCE)
	var crime_change: float = 0.0
	if bool(plan["crime_drop"]):
		crime_change = CrimeSystem.apply_call_progress(dispatch_call.district, dispatch_call.get_type_id(), bool(plan["clean"]))
	for event_id: StringName in plan["trust_events"] as Array[StringName]:
		CrimeSystem.apply_trust_event(dispatch_call.district, event_id)
	CrimeSystem.record_activity(dispatch_call.district)
	return {
		"xp": xp_total, "money": money, "crime": crime_change, "clean": bool(plan["clean"]),
		"self_transport": bool(plan["self_transport"]), "bonuses": plan["bonus_ids"], "trust_events": plan["trust_events"],
	}


func _say_result(dispatch_call: DispatchCall) -> void:
	var key: String = dispatch_call.result_line_key
	if not key.is_empty():
		RadioSystem.say(SPEAKER_DISPATCH, key, RadioSystem.PRIORITY_NORMAL)
		return
	match dispatch_call.outcome:
		DispatchCall.OUTCOME_EXPIRED:
			key = "DISPATCH_RESULT_EXPIRED"
		DispatchCall.OUTCOME_ESCAPED:
			key = "DISPATCH_RESULT_ESCAPED"
		DispatchCall.OUTCOME_RESOLVED:
			if dispatch_call.talked_count > 0 and dispatch_call.arrested_count == 0:
				key = "DISPATCH_RESULT_KID"
			elif dispatch_call.suspects_count == 0:
				key = "DISPATCH_RESULT_NO_SUSPECTS"
			elif bool(dispatch_call.result.get("clean", false)):
				key = "DISPATCH_RESULT_CLEAN"
			elif dispatch_call.escaped_count > 0:
				key = "DISPATCH_RESULT_PARTIAL"
			else:
				key = "DISPATCH_RESULT_ARRESTED"
		DispatchCall.OUTCOME_CANCELLED:
			key = "DISPATCH_RESULT_CANCELLED"
	if not key.is_empty():
		RadioSystem.say(SPEAKER_DISPATCH, key, RadioSystem.PRIORITY_NORMAL)


func _push_history(dispatch_call: DispatchCall) -> void:
	history.push_front(dispatch_call)
	while history.size() > HISTORY_SIZE:
		history.pop_back()


## Stops the offered and the running call without a result (a story mission starts, new game).
func cancel_all() -> void:
	if offered_call != null:
		if offered_call.request_id >= 0:
			_stale_requests.append(offered_call.request_id)
		offered_call.state = DispatchCall.STATE_CLOSED
		offered_call.outcome = DispatchCall.OUTCOME_CANCELLED
		_map_remove_call(offered_call)
		offered_call = null
	if active_call != null:
		close_call(DispatchCall.OUTCOME_CANCELLED)
	_camera_waits.clear()
	calls_changed.emit()


func _on_mission_started(_mission_id: StringName) -> void:
	cancel_all()


# --- Waypoint and map ----------------------------------------------------------------------------------------

## Emits waypoint_changed and mirrors it on the map / minimap (the player's route): on sets it, off clears
## it only if it is still the one this director set.
func _set_waypoint(world_position: Vector3, active: bool) -> void:
	waypoint_changed.emit(world_position, active)
	if active:
		if _map_call(&"set_waypoint", [world_position]):
			_map_waypoint = world_position
			_map_waypoint_set = true
		return
	if not _map_waypoint_set:
		return
	_map_waypoint_set = false
	var current: Variant = _map_get(&"get_waypoint", [])
	if current is Vector3 and (current as Vector3).is_equal_approx(_map_waypoint):
		_map_call(&"clear_waypoint", [])


## Map marker id of [param dispatch_call].
static func get_map_marker_id(dispatch_call: DispatchCall) -> StringName:
	return StringName(MAP_MARKER_PREFIX + str(dispatch_call.id))


func _map_add_call(dispatch_call: DispatchCall) -> void:
	_map_call(&"add_marker", [get_map_marker_id(dispatch_call), MAP_KIND_DISPATCH, dispatch_call.position, ""])


func _map_remove_call(dispatch_call: DispatchCall) -> void:
	_map_call(&"remove_marker", [get_map_marker_id(dispatch_call)])


## Calls a static function of the map marker registry. Returns false when the registry (or the
## function) is not in the project.
func _map_call(method: StringName, arguments: Array) -> bool:
	if not _map_ready(method):
		return false
	_map_markers.callv(method, arguments)
	return true


func _map_get(method: StringName, arguments: Array) -> Variant:
	if not _map_ready(method):
		return null
	return _map_markers.callv(method, arguments)


func _map_ready(method: StringName) -> bool:
	if not _map_checked:
		_map_checked = true
		if ResourceLoader.exists(MAP_MARKERS_PATH):
			_map_markers = load(MAP_MARKERS_PATH) as Script
		if _map_markers != null:
			for entry: Dictionary in _map_markers.get_script_method_list():
				_map_methods.append(StringName(str(entry.get("name", ""))))
	return _map_markers != null and _map_methods.has(method)


# --- Mission 0.4: the first call --------------------------------------------------------------------------------

func _on_step_started(_mission_id: StringName, _step_index: int, _hint_text: String) -> void:
	_check_tutorial_step()


func _check_tutorial_step() -> void:
	var step: MissionStep = MissionManager.get_current_step()
	if step != null and step.event_id == settings.tutorial_event_id and step.step_type == &"wait":
		_tutorial_retry_s = 1.0


func _update_tutorial(delta: float) -> void:
	if _tutorial_retry_s < 0.0:
		return
	var step: MissionStep = MissionManager.get_current_step()
	if step == null or step.event_id != settings.tutorial_event_id:
		_tutorial_retry_s = -1.0
		return
	if offered_call != null or active_call != null or RadioSystem.has_active_request():
		return
	_tutorial_retry_s -= delta
	if _tutorial_retry_s > 0.0:
		return
	_tutorial_retry_s = -1.0
	offer_tutorial_call()


## Offers the scripted first call of mission 0.4 (a car blocking a driveway on Street 6). Returns it.
func offer_tutorial_call() -> DispatchCall:
	var district: int = CrimeSystem.get_district_index(layout.district_id) if layout != null else 0
	var dispatch_call: DispatchCall = generator.make_tutorial_call(district, get_player_position())
	if dispatch_call == null or not offer_call(dispatch_call):
		return null
	_tutorial_offers += 1
	return dispatch_call


# --- Open-world arrests (partE §4.3) -----------------------------------------------------------------------------

## Pays an open-world arrest of [param suspect_type] (&"petty", &"gang_member", &"armed_soldier") in
## [param district]: XP 40 / 80 / 150 (+50% clean, +25% self transport), $100 / $250 / $500 and the
## crime drop (x1.5 clean). Returns {suspect_type, xp, money, crime, clean, district}.
func award_open_world_arrest(suspect_type: StringName, district: int, clean: bool = true, self_transport: bool = false) -> Dictionary:
	var xp_added: int = RankSystem.award_open_world_arrest(suspect_type, clean, self_transport)
	var money: int = EconomySystem.award_open_world_arrest(suspect_type)
	var crime_change: float = CrimeSystem.apply_arrest(district, suspect_type, &"open_world", clean)
	CrimeSystem.record_activity(district)
	var result: Dictionary = {"suspect_type": suspect_type, "xp": xp_added, "money": money, "crime": crime_change, "clean": clean, "district": district}
	open_world_arrest_rewarded.emit(result)
	return result


## Watches [param suspect] (a criminal the player meets in the open world, not in a call): when he is
## cuffed, award_open_world_arrest() pays. [param district] -1 = the district the player is in.
func register_open_world_suspect(suspect: Node3D, suspect_type: StringName, district: int = -1) -> void:
	if suspect == null or _open_world.has(suspect.get_instance_id()):
		return
	_open_world[suspect.get_instance_id()] = {"node": suspect, "suspect_type": suspect_type, "district": district, "paid": false}
	_connect_arrest(suspect, _on_open_world_arrested)


func _on_open_world_arrested(suspect: Node3D) -> void:
	if suspect == null or not is_instance_valid(suspect):
		return
	var entry: Dictionary = _open_world.get(suspect.get_instance_id(), {}) as Dictionary
	if entry.is_empty() or bool(entry["paid"]):
		return
	entry["paid"] = true
	var district: int = int(entry["district"])
	if district < 0:
		district = maxi(get_player_district(), 0)
	award_open_world_arrest(entry["suspect_type"] as StringName, district, true)


## A criminal car was stopped (the traffic / chase systems call this): partA -2 crime (x1.5 clean) and
## the open-world arrest of its driver. Returns the arrest result.
func notify_criminal_car_stopped(district: int, suspect_type: StringName = &"gang_member", clean: bool = true) -> Dictionary:
	CrimeSystem.apply_event(district, &"criminal_car_stopped", 0.0, clean)
	return award_open_world_arrest(suspect_type, district, clean)


func _update_open_world() -> void:
	if _open_world.is_empty():
		return
	for key: Variant in _open_world.keys():
		var entry: Dictionary = _open_world[key] as Dictionary
		if not is_instance_valid(entry["node"]):
			_open_world.erase(key)


## Starts a street crime the player can see (a thief at a car, on the sidewalk 25-45 m away).
## Returns the thief or null.
func start_street_crime() -> Node3D:
	if world == null or not world.has_method(&"spawn_suspect") or layout == null:
		return null
	var origin: Vector3 = get_player_position()
	var angle: float = generator.rng.randf() * TAU
	var distance: float = generator.rng.randf_range(settings.street_crime_min_m, settings.street_crime_max_m)
	var point: Vector3 = Vector3(origin.x + cos(angle) * distance, 0.0, origin.z + sin(angle) * distance)
	var street: Dictionary = generator.nearest_street(point)
	if street.is_empty():
		return null
	var offset: float = float(street.get("half_road", 6.0)) + layout.sidewalk_width * 0.5
	var coord: float = float(street.get("coord", 0.0))
	var side: float = 1.0 if (point.z if int(street.get("axis", 0)) == DistrictLayout.AXIS_X else point.x) >= coord else -1.0
	if int(street.get("axis", 0)) == DistrictLayout.AXIS_X:
		point = Vector3(clampf(point.x, float(street.get("from", 0.0)), float(street.get("to", 0.0))), 0.0, coord + side * offset)
	else:
		point = Vector3(coord + side * offset, 0.0, clampf(point.z, float(street.get("from", 0.0)), float(street.get("to", 0.0))))
	var config: Dictionary = {
		"name": "StreetThief_%d" % _next_crime_number,
		"position": point,
		"yaw": 0.0,
		"archetype": settings.archetype_by_suspect_type.get(settings.street_crime_suspect_type, &"thief") as StringName,
		"armed": false,
		"preferred_flight": &"foot",
		"escape_distance_m": settings.escape_distance_m,
		"escape_after_s": settings.escape_grace_s,
		"flee_area_center": point,
		"flee_area_radius": settings.suspect_flee_area_m,
		"report_to_mission": false,
		"suspect_type": settings.street_crime_suspect_type,
		"surrender_chance": settings.street_crime_surrender_chance,
		"may_flee_on_approach": true,
		"is_child": false,
		"look_seed": _next_crime_number * 131 + 7,
		"context": &"open_world",
	}
	_next_crime_number += 1
	var thief: Node3D = world.call(&"spawn_suspect", config) as Node3D
	if thief == null:
		return null
	var district: int = get_player_district()
	register_open_world_suspect(thief, settings.street_crime_suspect_type, district)
	_street_crime = {"node": thief, "age_s": 0.0}
	var info: Dictionary = {"position": point, "street_id": street.get("id", &"") as StringName, "suspect": thief}
	street_crime_started.emit(info)
	return thief


func _update_street_crime(delta: float) -> void:
	if not _street_crime.is_empty():
		var thief: Node3D = _street_crime["node"] as Node3D
		_street_crime["age_s"] = float(_street_crime["age_s"]) + delta
		if not is_instance_valid(thief):
			_street_crime = {}
		elif float(_street_crime["age_s"]) > settings.street_crime_lifetime_s:
			_leftovers.append(thief)
			_street_crime = {}
		return
	if not settings.street_crime_enabled or not enabled:
		return
	next_street_crime_s -= delta
	if next_street_crime_s > 0.0:
		return
	next_street_crime_s = settings.street_crime_interval_s
	var open: bool = bool(GameState.get_flag(settings.feature_flag, false))
	if not open or MissionManager.has_active_mission() or active_call != null or get_player_vehicle() != null:
		return
	if get_player_district() < 0 or generator.rng.randf() >= settings.street_crime_chance:
		return
	start_street_crime()


func _update_leftovers() -> void:
	for i: int in range(_leftovers.size() - 1, -1, -1):
		var node: Node3D = _leftovers[i]
		if not is_instance_valid(node):
			_leftovers.remove_at(i)
			continue
		var boy: bool = node.get(&"is_child") == true or node.is_in_group(KIDS_GROUP)
		var boy_after_curfew: bool = boy and not TimeWeather.are_kids_outside()
		if boy_after_curfew or not node.visible or distance_to_player(node.global_position) > settings.despawn_radius_m:
			_open_world.erase(node.get_instance_id())
			node.queue_free()
			_leftovers.remove_at(i)


## Every suspect node of the running call (valid ones only).
func get_active_suspects() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for suspect: Node3D in _suspects:
		if is_instance_valid(suspect):
			result.append(suspect)
	return result

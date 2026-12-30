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
## Nobody took the call yet (a unit goes after settings.auto_send_s, or its time runs out).
signal call_waiting(dispatch_call: DispatchCall)
## A patrol unit handles the call.
signal call_given_to_unit(dispatch_call: DispatchCall, unit_id: StringName)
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
const GIVE_FLAG: StringName = &"dispatch_call_to_give"
const HUD_SCENE_PATH: String = "res://ui/dispatch/dispatch_hud.tscn"
## Closed calls kept for the calls list.
const HISTORY_SIZE: int = 12
const OPEN_CALLS_FLAG: StringName = &"dispatch_open_calls"
const SAVE_TICK_S: float = 2.0
const OLD_SCENE_S: float = 90.0
## A unit gives up on a call after this many seconds at the place.
const UNIT_CALL_LIMIT_S: float = 260.0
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
## Calls nobody took yet, and the calls of units (call id -> UnitJob).
var waiting_calls: Array[DispatchCall] = []
var unit_jobs: Dictionary = {}
## Scene of the player's call (null = suspects alone).
var scene: CallScene = null
## The officers' extension (null: nobody but the player answers calls).
var office: OfficerWorld = null
var hud: CanvasLayer = null
var marker: DispatchMarker = null
## Master switch (debug / cut-scenes). The feature flag still decides whether calls come.
var enabled: bool = true
## Seconds until the next generated call.
var next_call_s: float = 0.0
## Seconds until the next street crime.
var next_street_crime_s: float = 0.0

var _suspects: Array[Node3D] = []
## Scenes that are over but may still be in view: [{scene, age_s}].
var _old_scenes: Array[Dictionary] = []
## Calls that follow an ignored one: [{type, position, left_s}].
var _follow_ups: Array[Dictionary] = []
var _save_s: float = 0.0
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


## A call in the hands of a patrol unit.
class UnitJob:
	var dispatch_call: DispatchCall = null
	var unit_id: StringName = &""
	var scene: CallScene = null
	var suspects: Array[Node3D] = []
	var staged: bool = false
	var arrived: bool = false
	var work_s: float = 0.0
	## Arrested before the player went away and the unit became data.
	var caught: int = 0
	## The unit's own chase inside the call (UnitWork.chase_in_call keeps its data here).
	var chase: UnitTask = UnitTask.make(UnitTask.PURSUE)


func _ready() -> void:
	if settings == null:
		settings = load(SETTINGS_PATH) as DispatchSettings
	if settings == null:
		push_warning("DispatchDirector: no settings at %s, using defaults" % SETTINGS_PATH)
		settings = DispatchSettings.new()
	generator = DispatchGenerator.new(settings, layout, seed_value)
	next_call_s = settings.first_call_delay_s
	next_street_crime_s = settings.street_crime_first_delay_s
	calls_changed.connect(_update_give_flag)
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
	_update_generation(delta)
	_update_waiting(delta)
	_update_follow_ups(delta)
	_update_old_scenes(delta)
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


## CrimeSystem index of the district the player is in; its layout is the one new calls are made from. -1 outside the
## city, and in a district whose chapter has not come yet (no calls there).
func get_player_district() -> int:
	var position: Vector3 = get_player_position()
	var city: CityLayout = _get_city()
	if city != null:
		var index: int = city.district_at(position)
		var here: DistrictLayout = city.get_layout(index)
		if here == null or not is_district_open(index):
			return -1
		_use_layout(here)
		return index
	if layout == null:
		return -1
	if not layout.bounds.has_point(Vector2(position.x, position.z)):
		return -1
	return CrimeSystem.get_district_index(layout.district_id)


func _get_city() -> CityLayout:
	return world.get(&"city") as CityLayout if world != null else null


func _use_layout(next: DistrictLayout) -> void:
	layout = next
	generator.layout = next


## Calls come only where the story has already brought him.
static func is_district_open(district: int) -> bool:
	var data: DistrictData = CrimeSystem.get_district_data(district)
	return data != null and GameState.chapter >= data.opens_in_chapter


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
	if RadioSystem.has_active_request() or count_open_calls() >= settings.max_open_calls:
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
	if dispatch_call == null:
		return tr("DISPATCH_PLACE_UNKNOWN")
	if dispatch_call.street_id == &"":
		return PlaceNames.describe(layout, dispatch_call.position) if _get_city() != null else tr("DISPATCH_PLACE_UNKNOWN")
	var street_name: String = get_street_name(dispatch_call.street_id)
	if dispatch_call.cross_street_id == &"":
		return tr("DISPATCH_CARD_STREET").format({"street": street_name})
	return tr("DISPATCH_CARD_CORNER").format({"street": street_name, "cross": get_street_name(dispatch_call.cross_street_id)})


## Name of a street of any district.
func get_street_name(street_id: StringName) -> String:
	var row: Dictionary = layout.get_street(street_id) if layout != null else {}
	var city: CityLayout = _get_city()
	if row.is_empty() and city != null:
		for other: DistrictLayout in city.layouts:
			row = other.get_street(street_id)
			if not row.is_empty():
				break
	return tr(str(row.get("name_key", String(street_id))))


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
	RadioSystem.play_priority_beeps(dispatch_call.type.priority)
	RadioSystem.say(SPEAKER_DISPATCH, dispatch_call.type.announce_key, RadioSystem.PRIORITY_URGENT)
	var place_key: String = generator.get_place_key(dispatch_call.street_id, dispatch_call.cross_street_id)
	if not place_key.is_empty() and tr(place_key) != place_key:
		RadioSystem.say(SPEAKER_DISPATCH, place_key, RadioSystem.PRIORITY_URGENT)
	elif _get_city() != null:
		RadioSystem.say(SPEAKER_DISPATCH, "DISPATCH_AT_PLACE", RadioSystem.PRIORITY_URGENT, {"place": get_place_text(dispatch_call)})


func _update_generation(delta: float) -> void:
	next_call_s -= delta
	if next_call_s > 0.0:
		return
	next_call_s = settings.retry_s
	if can_generate():
		var dispatch_call: DispatchCall = generate_call()
		if dispatch_call != null and offer_call(dispatch_call):
			_schedule_next_call()
	elif can_generate_for_units():
		var other: DispatchCall = generate_call()
		if other != null and queue_for_units(other):
			_schedule_next_call()


## True when the player is busy (a call, a mission) but units on patrol can take a new call.
func can_generate_for_units() -> bool:
	if not enabled or world == null or office == null or not bool(GameState.get_flag(settings.feature_flag, false)):
		return false
	if active_call == null and not MissionManager.has_active_mission():
		return false
	return get_player_district() >= 0 and not _free_units(get_player_position()).is_empty()


## Every open call: offered, the player's, waiting and the units'.
func get_open_calls() -> Array[DispatchCall]:
	var out: Array[DispatchCall] = []
	if offered_call != null:
		out.append(offered_call)
	if active_call != null:
		out.append(active_call)
	out.append_array(waiting_calls)
	for id: Variant in unit_jobs.keys():
		out.append((unit_jobs[id] as UnitJob).dispatch_call)
	return out


func count_open_calls() -> int:
	return get_open_calls().size()


func find_call(call_id: int) -> DispatchCall:
	for dispatch_call: DispatchCall in get_open_calls():
		if dispatch_call.id == call_id:
			return dispatch_call
	return null


## Puts a call straight to the units ("all units, who is free?"). An urgent call pushes the least urgent waiting one out
## when three are open. False when there is no room.
func queue_for_units(dispatch_call: DispatchCall) -> bool:
	if count_open_calls() >= settings.max_open_calls:
		var least: DispatchCall = null
		for waiting: DispatchCall in waiting_calls:
			if least == null or waiting.get_priority() > least.get_priority():
				least = waiting
		if least == null or dispatch_call.get_priority() >= least.get_priority():
			return false
		_drop_waiting(least, DispatchCall.OUTCOME_CANCELLED)
	dispatch_call.day = TimeWeather.day
	dispatch_call.minute = TimeWeather.get_minute_of_day()
	_wait_for_unit(dispatch_call, settings.auto_send_s * 0.3)
	RadioSystem.say(SPEAKER_DISPATCH, "OFF_CALL_ALL_UNITS", RadioSystem.PRIORITY_CHATTER,
			{"type": tr(dispatch_call.get_name_key()), "place": get_place_text(dispatch_call)})
	return true


func _wait_for_unit(dispatch_call: DispatchCall, send_after_s: float) -> void:
	dispatch_call.state = DispatchCall.STATE_WAITING
	dispatch_call.auto_send_s = send_after_s
	dispatch_call.wait_left_s = dispatch_call.time_limit_s
	waiting_calls.append(dispatch_call)
	_map_add_call(dispatch_call)
	call_waiting.emit(dispatch_call)
	calls_changed.emit()


## Free units that can take [param dispatch_call] (or any call), nearest first.
func _free_units(at: Vector3, dispatch_call: DispatchCall = null) -> Array[PoliceUnit]:
	var out: Array[PoliceUnit] = []
	if office == null:
		return out
	var by_boat: bool = dispatch_call != null and dispatch_call.type != null and dispatch_call.type.place_mode == DispatchGenerator.PLACE_WATER
	for unit: PoliceUnit in office.force.get_free_units(at):
		if unit.kind in [OfficerConfig.KIND_AIR, OfficerConfig.KIND_DRONE, OfficerConfig.KIND_SPECIAL]:
			continue
		if by_boat != (unit.kind == OfficerConfig.KIND_SEA):
			continue
		out.append(unit)
	return out


func _update_waiting(delta: float) -> void:
	for dispatch_call: DispatchCall in waiting_calls.duplicate():
		dispatch_call.wait_left_s -= delta
		dispatch_call.auto_send_s -= delta
		if dispatch_call.auto_send_s <= 0.0:
			dispatch_call.auto_send_s = 5.0
			var free: Array[PoliceUnit] = _free_units(dispatch_call.position, dispatch_call)
			if not free.is_empty():
				assign_unit(dispatch_call, free[0])
				continue
		if dispatch_call.wait_left_s <= 0.0:
			_drop_waiting(dispatch_call, DispatchCall.OUTCOME_EXPIRED)
	_save_s -= delta
	if _save_s <= 0.0:
		_save_s = SAVE_TICK_S
		store_open_calls()


## A waiting call ends without anybody.
func _drop_waiting(dispatch_call: DispatchCall, outcome: StringName) -> void:
	waiting_calls.erase(dispatch_call)
	dispatch_call.state = DispatchCall.STATE_CLOSED
	dispatch_call.outcome = outcome
	dispatch_call.result = {"xp": 0, "money": 0, "crime": 0.0, "clean": false}
	if outcome == DispatchCall.OUTCOME_EXPIRED:
		dispatch_call.result["crime"] = apply_ignored(dispatch_call)
		RadioSystem.say(SPEAKER_DISPATCH, "OFF_CALL_NOBODY_CAME", RadioSystem.PRIORITY_NORMAL, {"type": tr(dispatch_call.get_name_key())})
	_map_remove_call(dispatch_call)
	_push_history(dispatch_call)
	call_closed.emit(dispatch_call)
	calls_changed.emit()


## What an ignored call costs (the table's last column): crime, trust, an accident that follows, a hurt officer. Nothing on
## the easy level. Returns the crime change.
func apply_ignored(dispatch_call: DispatchCall) -> float:
	if dispatch_call.type == null or GameState.difficulty <= 0:
		return 0.0
	var ignored: Dictionary = dispatch_call.type.ignored
	var crime_change: float = 0.0
	if ignored.has(&"crime"):
		crime_change = CrimeSystem.change_crime(dispatch_call.district, float(ignored[&"crime"]))
	if ignored.has(&"trust"):
		CrimeSystem.change_trust(dispatch_call.district, float(ignored[&"trust"]))
	if ignored.has(&"spawn") and generator.rng.randf() < settings.follow_up_chance:
		_follow_ups.append({"type": StringName(str(ignored[&"spawn"])), "position": dispatch_call.position, "left_s": settings.follow_up_delay_s})
	if ignored.has(&"wound") and office != null:
		for unit: PoliceUnit in office.force.get_free_units(dispatch_call.position):
			var crew: Array[Officer] = office.force.get_crew(unit)
			if not crew.is_empty():
				office.force.wound_officer(crew[0], &"light")
				break
	return crime_change


## The accident after the reckless driver nobody stopped.
func _update_follow_ups(delta: float) -> void:
	for row: Dictionary in _follow_ups.duplicate():
		row["left_s"] = float(row["left_s"]) - delta
		if float(row["left_s"]) > 0.0 or active_call != null or offered_call != null or RadioSystem.has_active_request() \
				or MissionManager.has_active_mission():
			continue
		_follow_ups.erase(row)
		var call_type: DispatchCallType = generator.get_type(row["type"] as StringName)
		if call_type == null:
			continue
		var place: Dictionary = generator.pick_place(call_type, row["position"] as Vector3)
		offer_call(generator.make_call(call_type, place, RankSystem.rank, maxi(get_player_district(), 0)))


# --- Units take calls ----------------------------------------------------------------------------------------------

## Called by OfficerWorld: units can answer calls from now on.
func link_officers(officer_world: OfficerWorld) -> void:
	office = officer_world
	office.sim.calls = self
	_block_types()
	restore_open_calls()


## A unit's chase needs units.
func _block_types() -> void:
	generator.blocked_types.clear()
	if office == null:
		generator.blocked_types.append(&"unit_needs_help")


func get_traffic() -> TrafficManager:
	var life: Object = world.get(&"life") as Object if world != null else null
	return life.get(&"traffic") as TrafficManager if life != null else null


## Gives [param dispatch_call] (offered, waiting, or the player's before he is there) to [param unit]: it drives there and
## solves it, near the player with real people. The station gets half of the money, the officers the XP.
func assign_unit(dispatch_call: DispatchCall, unit: PoliceUnit) -> bool:
	if office == null or dispatch_call == null or unit == null or unit_jobs.has(dispatch_call.id):
		return false
	if dispatch_call == active_call:
		if dispatch_call.state != DispatchCall.STATE_EN_ROUTE:
			return false
		_leave_active()
	elif dispatch_call == offered_call:
		offered_call = null
		if dispatch_call.request_id >= 0:
			_stale_requests.append(dispatch_call.request_id)
			RadioSystem.withdraw_request(dispatch_call.request_id)
	waiting_calls.erase(dispatch_call)
	var job: UnitJob = UnitJob.new()
	job.dispatch_call = dispatch_call
	job.unit_id = unit.id
	unit_jobs[dispatch_call.id] = job
	dispatch_call.state = DispatchCall.STATE_UNIT
	dispatch_call.unit_id = unit.id
	dispatch_call.elapsed_s = 0.0
	var task: UnitTask = UnitTask.make(UnitTask.CALL, dispatch_call.position, dispatch_call.get_priority() <= 2)
	task.call_id = dispatch_call.id
	office.sim.order(unit, task)
	office.sim.say(unit, "OFF_CALL_TAKEN", {"time": OfficerWords.minutes(office.sim.get_eta(unit, dispatch_call.position, task.siren))})
	_map_add_call(dispatch_call)
	call_given_to_unit.emit(dispatch_call, unit.id)
	calls_changed.emit()
	return true


## The call the radio's "take the call" means: the offered one, the player's own (before he is there), or the most
## urgent waiting one. Null when no call is open.
func get_call_to_give() -> DispatchCall:
	if offered_call != null:
		return offered_call
	if active_call != null and active_call.state == DispatchCall.STATE_EN_ROUTE:
		return active_call
	var best: DispatchCall = null
	for dispatch_call: DispatchCall in waiting_calls:
		if best == null or dispatch_call.get_priority() < best.get_priority():
			best = dispatch_call
	return best


## Units that can take [param dispatch_call] now, the nearest first (tablet).
func get_units_for(dispatch_call: DispatchCall) -> Array[PoliceUnit]:
	return _free_units(dispatch_call.position, dispatch_call)


## The nearest free unit takes [param dispatch_call] ("who takes it?"). False when nobody is free.
func give_to_nearest(dispatch_call: DispatchCall) -> bool:
	if dispatch_call == null:
		return false
	var free: Array[PoliceUnit] = _free_units(dispatch_call.position, dispatch_call)
	return not free.is_empty() and assign_unit(dispatch_call, free[0])


## The wheel offers "take the call" only while there is one to give (GameState flag, commands.json "requires_flag").
func _update_give_flag() -> void:
	var open: bool = office != null and get_call_to_give() != null
	if bool(GameState.get_flag(GIVE_FLAG, false)) != open:
		GameState.set_flag(GIVE_FLAG, open)


## The player takes a waiting call after all (tablet, calls tab).
func take_waiting(dispatch_call: DispatchCall) -> bool:
	if active_call != null or not waiting_calls.has(dispatch_call) or MissionManager.has_active_mission():
		return false
	waiting_calls.erase(dispatch_call)
	offered_call = dispatch_call
	return accept_offered()


## The player's call goes to somebody else: his markers and what was made for it disappear.
func _leave_active() -> void:
	var dispatch_call: DispatchCall = active_call
	active_call = null
	_clear_stage()
	if marker != null:
		marker.hide_marker()
	_set_waypoint(dispatch_call.position, false)


func _clear_stage() -> void:
	for suspect: Node3D in _suspects:
		if is_instance_valid(suspect) and not (scene != null and scene.is_ancestor_of(suspect)):
			_leftovers.append(suspect)
	_suspects.clear()
	_suspect_info.clear()
	if scene != null:
		_old_scenes.append({"scene": scene, "age_s": 0.0})
		scene = null


## UnitSim: the unit reached the place of its call.
func unit_on_scene(call_id: int, unit: PoliceUnit, agent: UnitAgent) -> void:
	var job: UnitJob = unit_jobs.get(call_id) as UnitJob
	if job == null:
		office.sim.finish(unit, false)
		return
	if not job.arrived:
		job.arrived = true
		job.dispatch_call.response_s = job.dispatch_call.elapsed_s
	if agent != null and not job.staged:
		_stage_unit_job(job)


## UnitSim: the unit works on its call ([param agent] is null while it is only data).
func step_unit_call(call_id: int, unit: PoliceUnit, agent: UnitAgent, delta: float) -> void:
	var job: UnitJob = unit_jobs.get(call_id) as UnitJob
	if job == null:
		office.sim.finish(unit, false)
		return
	job.work_s += delta
	var call_type: DispatchCallType = job.dispatch_call.type
	if agent == null:
		if job.staged:
			_unstage_unit_job(job)
		var skill: int = office.force.get_unit_skill(unit, call_type.unit_skill)
		if job.work_s < call_type.unit_work_s * (1.35 - 0.07 * float(skill)):
			return
		var ok: bool = job.caught > 0 or office.sim.rng.randf() < get_unit_chance(unit, call_type)
		_maybe_wound(job, unit)
		_finish_unit_job(job, unit, null, ok, (maxi(job.dispatch_call.suspects_count, 1) if call_type.is_crime and not call_type.kid_call else 0) if ok else 0)
		return
	if not job.staged:
		_stage_unit_job(job)
	var how: StringName = &"busy"
	if office.sim.work.chase_in_call(unit, agent, job.chase, _driver_of_job(job), delta):
		if job.scene != null:
			job.scene.step(delta)
			if job.scene.is_done():
				how = &"done" if job.scene.ok else &"lost"
	elif job.scene != null:
		how = job.scene.unit_step(agent, delta)
	elif call_type.kid_call:
		how = _unit_talks_to_boy(job, agent)
	elif job.suspects.is_empty():
		how = &"done" if job.work_s > 12.0 else &"busy"
	else:
		how = agent.arrest(job.suspects)
	if how == &"busy" and job.work_s < UNIT_CALL_LIMIT_S:
		return
	var arrested: int = 0
	for node: Node3D in job.suspects:
		if is_instance_valid(node) and node is Suspect and (node as Suspect).arrestable.is_arrested():
			arrested += 1
	_finish_unit_job(job, unit, agent, how == &"done" or arrested > 0, arrested)


## Chance (0..1) that [param unit] solves a call of [param call_type] out of the player's sight.
func get_unit_chance(unit: PoliceUnit, call_type: DispatchCallType) -> float:
	return office.sim.work.get_chance(unit, call_type.unit_skill, call_type.unit_difficulty)


## The first suspect of a unit's call who drives (or drove and is still free).
func _driver_of_job(job: UnitJob) -> Suspect:
	var free: Suspect = null
	for node: Node3D in job.suspects:
		var man: Suspect = node as Suspect if is_instance_valid(node) else null
		if man == null or not (man.is_at_large() or man.mode == Suspect.Mode.DRIVING):
			continue
		if man.mode == Suspect.Mode.DRIVING:
			free = man
		elif man.arrestable.state in [ArrestableComponent.State.SURRENDERED, ArrestableComponent.State.KNEELING, ArrestableComponent.State.DOWN] \
				and not job.chase.data.has("in_call") and man.global_position.distance_to(office.force.get_unit(job.unit_id).position) < 25.0:
			# First the one who gave up gets his cuffs, then the crew drives after the other.
			return null
		elif free == null:
			free = man
	return free


## An officer walks to the boy, talks, and brings him back to the club: never a hand on him.
func _unit_talks_to_boy(job: UnitJob, agent: UnitAgent) -> StringName:
	var fit: Array[UnitOfficer] = agent.get_fit()
	if fit.is_empty() or job.suspects.is_empty() or not is_instance_valid(job.suspects[0]):
		return &"done"
	var boy: Node3D = job.suspects[0]
	if fit[0].global_position.distance_to(boy.global_position) > 3.4:
		if job.work_s < 40.0:
			fit[0].stand_at(boy.global_position)
			return &"busy"
	if boy is KidBrain:
		(boy as KidBrain).talk()
	return &"done"


func _stage_unit_job(job: UnitJob) -> void:
	job.staged = true
	var dispatch_call: DispatchCall = job.dispatch_call
	job.scene = CallScenes.make(dispatch_call.type.scene)
	if job.scene != null:
		job.scene.setup(self, dispatch_call, true)
		_scene_parent().add_child(job.scene)
		job.scene.build()
		job.scene.begin()
		job.suspects = job.scene.suspects
		return
	for i: int in dispatch_call.suspects_count:
		var at: Vector3 = dispatch_call.position + Vector3(cos(dispatch_call.yaw), 0.0, -sin(dispatch_call.yaw)) * settings.suspect_spread_m * float(i)
		var suspect: Node3D = _spawn_kid(dispatch_call, at, dispatch_call.id * 97 + i + 1) if dispatch_call.type.kid_call else _make_suspect(dispatch_call, i, at, dispatch_call.armed and i == 0, {})
		if suspect != null:
			job.suspects.append(suspect)


## The unit is data again (the player went away): its people of the scene go too.
func _unstage_unit_job(job: UnitJob) -> void:
	job.staged = false
	for node: Node3D in job.suspects:
		if is_instance_valid(node):
			job.caught += 1 if node is Suspect and (node as Suspect).arrestable.is_arrested() else 0
			node.queue_free()
	job.suspects = []
	if job.scene != null:
		job.scene.queue_free()
		job.scene = null


## An armed or violent call may cost an officer some days, more often a weak or careless one.
func _maybe_wound(job: UnitJob, unit: PoliceUnit) -> void:
	var danger: float = 0.5 if job.dispatch_call.armed else (0.15 if job.dispatch_call.type.is_crime else 0.0)
	danger *= 1.0 - minf(unit.get_kit_bonus(&"safety"), 0.6)
	for officer: Officer in office.force.get_crew(unit):
		var chance: float = UnitOutcomes.wound_chance(danger, officer.get_skill(OfficerConfig.FITNESS), officer.get_skill(OfficerConfig.DISCIPLINE))
		if office.sim.rng.randf() < chance:
			office.sim.say(unit, "OFF_SAY_WOUND_AMBULANCE", {"officer": officer.get_last_name(), "place": get_place_text(job.dispatch_call)}, RadioSystem.PRIORITY_URGENT)
			office.force.wound_officer(officer, UnitOutcomes.wound_level(office.sim.cfg, office.sim.rng.randf()))
			return


## Pays and closes a unit's call, and sends the unit on (to the station with the arrested).
func _finish_unit_job(job: UnitJob, unit: PoliceUnit, agent: UnitAgent, ok: bool, arrested: int) -> void:
	var dispatch_call: DispatchCall = job.dispatch_call
	unit_jobs.erase(dispatch_call.id)
	dispatch_call.state = DispatchCall.STATE_CLOSED
	dispatch_call.outcome = DispatchCall.OUTCOME_RESOLVED if ok else DispatchCall.OUTCOME_ESCAPED
	dispatch_call.arrested_count = arrested
	var money: int = 0
	var crime_change: float = 0.0
	if ok:
		money = EconomySystem.award_fixed_station_income(roundi(float(dispatch_call.money) * settings.unit_money_share), DispatchRewards.MONEY_SOURCE)
		if dispatch_call.type.is_crime:
			crime_change = CrimeSystem.apply_call_progress(dispatch_call.district, dispatch_call.get_type_id(), true)
	CrimeSystem.record_activity(dispatch_call.district)
	dispatch_call.result = {"xp": 0, "money": money, "crime": crime_change, "clean": ok and arrested > 0, "unit": String(unit.id)}
	office.force.record_call(unit, dispatch_call.xp if ok else 0, ok, dispatch_call.get_name_key(), get_place_text(dispatch_call))
	if arrested > 0:
		office.force.record_arrest(unit, arrested, true, get_place_text(dispatch_call))
	_map_remove_call(dispatch_call)
	_push_history(dispatch_call)
	var next: UnitTask = null
	if arrested > 0 and unit.get_free_seats() > 0:
		next = UnitTask.make(UnitTask.TRANSPORT, dispatch_call.position)
		next.data["at_once"] = true
		if agent == null:
			unit.prisoners += mini(arrested, unit.get_free_seats())
			next.data["loaded"] = true
			next.position = OfficerForce.get_station_position()
		else:
			next.data["suspects"] = job.suspects.duplicate()
			# To the man himself: after a chase he sits far from where the call began.
			for node: Node3D in job.suspects:
				var man: Suspect = node as Suspect if is_instance_valid(node) else null
				if man != null and man.arrestable.is_arrested() and man.mode != Suspect.Mode.IN_VEHICLE:
					next.set_target(man)
					next.position = man.global_position
					break
		office.sim.say(unit, "OFF_CUFFED_TRANSPORT")
	else:
		office.sim.say(unit, "OFF_CALL_DONE" if ok else "OFF_CALL_NOT_DONE", {"type": tr(dispatch_call.get_name_key())})
	if job.scene != null:
		_old_scenes.append({"scene": job.scene, "age_s": 0.0})
	for node: Node3D in job.suspects:
		if is_instance_valid(node) and next == null:
			_leftovers.append(node)
	call_closed.emit(dispatch_call)
	calls_changed.emit()
	office.sim.finish(unit, ok, next)


## UnitSim: the unit was ordered away from its call: the call waits for somebody else.
func unit_left_call(call_id: int, _unit: PoliceUnit) -> void:
	var job: UnitJob = unit_jobs.get(call_id) as UnitJob
	if job == null:
		return
	unit_jobs.erase(call_id)
	if job.staged:
		_unstage_unit_job(job)
	job.dispatch_call.unit_id = &""
	_wait_for_unit(job.dispatch_call, settings.auto_send_s)


# --- Scenes --------------------------------------------------------------------------------------------------------------

func _scene_parent() -> Node:
	var parent: Node = world.get("world_root") as Node if world != null else null
	return parent if parent != null else self


## Scenes that are over go when the player does not see them any more (or after a minute and a half).
func _update_old_scenes(delta: float) -> void:
	for row: Dictionary in _old_scenes.duplicate():
		var old: CallScene = row["scene"] as CallScene
		if old == null or not is_instance_valid(old):
			_old_scenes.erase(row)
			continue
		row["age_s"] = float(row["age_s"]) + delta
		var far: bool = distance_to_player(old.origin()) > settings.despawn_radius_m
		if (far and float(row["age_s"]) > 4.0) or float(row["age_s"]) > OLD_SCENE_S:
			_old_scenes.erase(row)
			old.queue_free()


## A suspect of a scene (CallScene.add_suspect): counted for the player's call, or left to the unit.
func spawn_scene_suspect(dispatch_call: DispatchCall, index: int, at: Vector3, armed: bool, more: Dictionary, for_unit: bool) -> Node3D:
	var suspect: Node3D = _make_suspect(dispatch_call, index, at, armed, more)
	if suspect == null:
		return null
	if not for_unit:
		_track_suspect(dispatch_call, suspect, armed)
		dispatch_call.suspects_count = _suspects.size()
		calls_changed.emit()
	return suspect


## A car a suspect can drive off with (group "suspect_vehicles"), under [param parent], facing [param yaw].
func make_suspect_car(parent: Node, car_name: String, at: Vector3, yaw: float, paint: Color, kind: StringName = UnitVehicleModel.UNMARKED) -> UnitVehicle:
	var car: UnitVehicle = UnitVehicle.create(kind, false)
	car.name = car_name
	car.model.plain_paint = paint
	car.add_to_group(Suspect.SUSPECT_VEHICLES_GROUP)
	parent.add_child(car)
	car.place(Transform3D(Basis(Vector3.UP, yaw), at))
	return car


## The traffic light of the crossing nearest to [param at] (null when there is none within 25 m).
func find_light(at: Vector3) -> TrafficLight:
	var life: Object = world.get(&"life") as Object if world != null else null
	var best: TrafficLight = null
	var best_distance: float = 25.0
	for light: TrafficLight in (life.get(&"lights") as Array[TrafficLight] if life != null else [] as Array[TrafficLight]):
		var distance: float = Vector2(light.global_position.x - at.x, light.global_position.z - at.z).length()
		if distance < best_distance:
			best_distance = distance
			best = light
	return best


## A place on a pavement [param min_m]..[param max_m] from [param from] (in front of a building), for people to walk to.
func find_walk_point(from: Vector3, min_m: float, max_m: float, rng: RandomNumberGenerator) -> Vector3:
	var none: Array[StringName] = []
	var lots: Array[Dictionary] = generator.find_lots(none, from, min_m, max_m)
	if lots.is_empty():
		return from + Vector3(cos(rng.randf() * TAU), 0.0, sin(rng.randf() * TAU)) * min_m * 0.6
	return generator.lot_front(lots[rng.randi_range(0, lots.size() - 1)])["position"] as Vector3


## Road points for a getaway from [param from] in driving direction [param yaw], about [param length_m] long.
func make_escape_route(from: Vector3, yaw: float, length_m: float = 420.0) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var forward: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	if office == null or office.sim.routes.graph == null:
		points.append(from + forward * length_m * 0.5)
		return points
	var at: Vector3 = from + forward * 6.0
	var total: float = 0.0
	for leg: int in 6:
		var goal: Vector3 = office.sim.routes.random_point(generator.rng, at, 90.0, 260.0)
		var route: UnitRoute = office.sim.routes.find_route(at, goal, forward)
		var offset: float = 14.0
		while offset < route.length:
			points.append(route.sample(offset))
			offset += 14.0
		total += route.length
		if route.points.size() >= 2:
			forward = route.direction(route.length)
		at = route.get_end()
		if total > length_m:
			break
	return points


func _make_suspect(dispatch_call: DispatchCall, index: int, at: Vector3, armed: bool, more: Dictionary) -> Node3D:
	if world == null or not world.has_method(&"spawn_suspect"):
		return null
	var config: Dictionary = _suspect_config(dispatch_call, index, at, armed)
	config.merge(more, true)
	return world.call(&"spawn_suspect", config) as Node3D


# --- Saving the open calls -------------------------------------------------------------------------------------------------

## Keeps the open calls in a GameState flag, so a save has them (JSON-safe).
func store_open_calls() -> void:
	var rows: Array = []
	for dispatch_call: DispatchCall in get_open_calls():
		if dispatch_call.source != DispatchCall.SOURCE_TUTORIAL and dispatch_call.state != DispatchCall.STATE_CLOSED:
			rows.append(dispatch_call.get_save_state())
	if rows.is_empty() and not GameState.flags.has(OPEN_CALLS_FLAG):
		return
	GameState.set_flag(OPEN_CALLS_FLAG, rows)


## After loading: the player's call goes on, units go back to theirs, the rest waits.
func restore_open_calls() -> int:
	var rows: Variant = GameState.get_flag(OPEN_CALLS_FLAG, [])
	if not (rows is Array) or (rows as Array).is_empty() or not get_open_calls().is_empty():
		return 0
	var count: int = 0
	for row: Variant in rows as Array:
		var dispatch_call: DispatchCall = DispatchCall.from_save_state(row as Dictionary, generator)
		if dispatch_call == null:
			continue
		generator.keep_id_above(dispatch_call.id)
		count += 1
		var state: StringName = dispatch_call.state
		if state in [DispatchCall.STATE_EN_ROUTE, DispatchCall.STATE_ON_SCENE] and active_call == null and dispatch_call.unit_id == &"":
			var left: float = maxf(dispatch_call.time_left_s, 60.0)
			offered_call = dispatch_call
			_map_add_call(dispatch_call)
			accept_offered()
			dispatch_call.time_left_s = left
			continue
		var unit: PoliceUnit = office.force.get_unit(dispatch_call.unit_id) if office != null and dispatch_call.unit_id != &"" else null
		if unit != null and office.force.has_crew(unit) and assign_unit(dispatch_call, unit):
			continue
		dispatch_call.unit_id = &""
		var wait: float = dispatch_call.wait_left_s
		_wait_for_unit(dispatch_call, 4.0)
		if wait > 0.0:
			dispatch_call.wait_left_s = wait
	return count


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
	dispatch_call.by_player = true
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


## The player said no (or did not answer): no penalty in free patrol (partF); the call waits for a unit. Returns false
## when no call is offered.
func decline_offered(result: StringName = RadioSystem.RESULT_DECLINED) -> bool:
	var dispatch_call: DispatchCall = offered_call
	if dispatch_call == null:
		return false
	offered_call = null
	if dispatch_call.source != DispatchCall.SOURCE_CAMERA:
		RadioSystem.say(SPEAKER_DISPATCH, "DISPATCH_DECLINE_ACK", RadioSystem.PRIORITY_NORMAL)
	if dispatch_call.source == DispatchCall.SOURCE_TUTORIAL:
		dispatch_call.state = DispatchCall.STATE_CLOSED
		dispatch_call.outcome = DispatchCall.OUTCOME_DECLINED
		dispatch_call.result = {"declined_by": result}
		_map_remove_call(dispatch_call)
		_push_history(dispatch_call)
		_tutorial_retry_s = settings.tutorial_retry_s
	else:
		# No penalty for the "no" itself: the call waits, a free unit goes in 20 seconds (partC).
		_wait_for_unit(dispatch_call, settings.auto_send_s)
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
	if dispatch_call.state != DispatchCall.STATE_EN_ROUTE:
		distance = minf(distance, _action_distance())
	match dispatch_call.state:
		DispatchCall.STATE_EN_ROUTE:
			dispatch_call.time_left_s -= delta
			if distance <= settings.spawn_radius_m:
				if scene == null and dispatch_call.type != null and dispatch_call.type.scene != &"":
					_build_scene(dispatch_call)
				if scene == null and _suspects.is_empty() and dispatch_call.suspects_count > 0:
					_spawn_suspects(dispatch_call)
			if distance <= settings.arrive_radius_m:
				_arrive(dispatch_call)
			elif dispatch_call.time_left_s <= 0.0:
				close_call(DispatchCall.OUTCOME_EXPIRED)
		DispatchCall.STATE_ON_SCENE:
			if scene != null and not scene.is_done():
				scene.step(delta)
				_update_suspects(dispatch_call, delta)
				if not scene.is_done():
					if distance > settings.leave_radius_m:
						# He drove away: nobody helped here.
						scene.finish(false)
						close_call(DispatchCall.OUTCOME_FAILED if dispatch_call.suspects_count == 0 else DispatchCall.OUTCOME_ESCAPED)
					return
			_update_suspects(dispatch_call, delta)
			if scene != null and not scene.ok and dispatch_call.arrested_count == 0:
				close_call(DispatchCall.OUTCOME_FAILED if dispatch_call.suspects_count == 0 else DispatchCall.OUTCOME_ESCAPED)
			elif dispatch_call.is_settled():
				_settle(dispatch_call)
			elif distance > settings.leave_radius_m:
				for instance_id: Variant in _suspect_info.keys():
					_mark_suspect_id(int(instance_id), &"escaped")
				_settle(dispatch_call)
		DispatchCall.STATE_TRANSPORT:
			_update_transport(dispatch_call, delta, distance)


## How far the player is from where the call happens now: a chase may lead far away from its place.
func _action_distance() -> float:
	var best: float = INF
	for suspect: Node3D in _suspects:
		if is_instance_valid(suspect) and suspect.visible:
			best = minf(best, distance_to_player(suspect.global_position))
	if scene != null:
		for thing: Node3D in scene.get_moving_things():
			if is_instance_valid(thing):
				best = minf(best, distance_to_player(thing.global_position))
	return best


## Builds the call's scene near the place (people, cars, things).
func _build_scene(dispatch_call: DispatchCall) -> void:
	scene = CallScenes.make(dispatch_call.type.scene)
	if scene == null:
		return
	scene.setup(self, dispatch_call, false)
	_scene_parent().add_child(scene)
	scene.build()


func _arrive(dispatch_call: DispatchCall) -> void:
	dispatch_call.state = DispatchCall.STATE_ON_SCENE
	dispatch_call.response_s = dispatch_call.elapsed_s
	if scene == null and dispatch_call.type != null and dispatch_call.type.scene != &"":
		_build_scene(dispatch_call)
	if scene != null:
		scene.begin()
	elif dispatch_call.suspects_count > 0 and _suspects.is_empty():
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
	if dispatch_call.is_settled() and scene == null:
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
		else:
			suspect = _make_suspect(dispatch_call, i, at, armed, {})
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
		DispatchCall.OUTCOME_EXPIRED, DispatchCall.OUTCOME_FAILED:
			dispatch_call.result = {"xp": 0, "money": 0, "crime": apply_ignored(dispatch_call), "clean": false}
		_:
			dispatch_call.result = {"xp": 0, "money": 0, "crime": 0.0, "clean": false}
	_say_result(dispatch_call)
	active_call = null
	_clear_stage()
	if marker != null:
		marker.hide_marker()
	_set_waypoint(dispatch_call.position, false)
	_map_remove_call(dispatch_call)
	_push_history(dispatch_call)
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
		DispatchCall.OUTCOME_FAILED:
			key = "OFF_CALL_FAILED"
		DispatchCall.OUTCOME_RESOLVED:
			if dispatch_call.talked_count > 0 and dispatch_call.arrested_count == 0:
				key = "DISPATCH_RESULT_KID"
			elif dispatch_call.suspects_count == 0:
				key = "DISPATCH_RESULT_NO_SUSPECTS" if dispatch_call.type == null or dispatch_call.type.scene == &"" else "OFF_CALL_HELPED"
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
	# What a camera saw of an arrest is kept as evidence (partD, sending units from the camera).
	if dispatch_call.camera_id != &"" and dispatch_call.arrested_count > 0 and not CameraSystem.save_clip(dispatch_call.camera_id).is_empty():
		RadioSystem.say(SPEAKER_DISPATCH, "OFF_CLIP_SAVED", RadioSystem.PRIORITY_NORMAL)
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
	_follow_ups.clear()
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
	if world != null and world.get(&"layout") is DistrictLayout:
		_use_layout(world.get(&"layout") as DistrictLayout)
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
	get_player_district()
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
	point.y = maxf(point.y, CityPlan.ground_height(point.x, point.z))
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

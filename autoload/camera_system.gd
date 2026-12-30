extends Node
## CameraSystem (autoload): the city's security cameras (CLAUDE.md §7.11, partA "the city's security cameras",
## partD/partE/partF §13). Holds data and ids only, never world Nodes:
## - 42 fixed points (data/cameras/camera_points.tres), each not installed / installed / broken, plus pinned;
## - install ($1,000, money taken only when the 10 s hold ends) and repair ($200, 20 s) through EconomySystem;
## - breakage: in a district with crime above 50, on average one camera per two game days, never one that
##   was installed or repaired during the last game day (rolled once per game hour);
## - cameras_granted from missions (0.4 at its end, the others at their start);
## - data checks every second: a reported crime within 40 m of a working camera makes a dispatch call
##   (RadioSystem request, Y / N) with a thumbnail id; with the camera room, wanted plates within 25 m alert;
## - the event log: vehicle positions 5 times a second in a ring buffer (20 s, a game day with the room),
##   clips (Z) as data, manual plate reading from the data of one sample;
## - the one-render-per-frame guard shared by every security-camera SubViewport;
## - save / load (SaveSystem section "cameras").
## The world pushes data in: set_point_transform(), update_vehicle(), report_crime(), set_unit_position().

signal camera_alert(camera_id: StringName, event_id: StringName)
signal camera_broken(camera_id: StringName)
signal plate_spotted(camera_id: StringName, plate: String)
signal live_camera_changed(camera_id: StringName)
## A camera was installed ([param paid] = 0 when it was granted for free).
signal camera_installed(camera_id: StringName, paid: int)
## A broken camera works again.
signal camera_repaired(camera_id: StringName, paid: int)
## Any change of a camera's state (&"not_installed", &"installed", &"broken").
signal camera_state_changed(camera_id: StringName, state: StringName)
## A hold (install / repair) moved on: [param progress] 0..1.
signal hold_progress(camera_id: StringName, action: StringName, progress: float)
## A hold ended before it was done (the key was released).
signal hold_cancelled(camera_id: StringName, action: StringName)
## A hold reached its end but the purchase was refused ([param reason] from EconomySystem's reasons).
signal hold_failed(camera_id: StringName, action: StringName, reason: StringName)
## The pinned list changed.
signal pinned_changed(pinned_ids: Array[StringName])
## A clip was saved as evidence.
signal clip_saved(clip: Dictionary)
## A plate was read by hand from a still picture.
signal plate_read(camera_id: StringName, plate: String, sharp: bool)
## A camera saw a crime and the dispatcher opened a call (Y / N).
signal camera_call_created(call: Dictionary)
## A plate was added to the wanted list.
signal wanted_plate_added(plate: String)

const STATE_NOT_INSTALLED: StringName = &"not_installed"
const STATE_INSTALLED: StringName = &"installed"
const STATE_BROKEN: StringName = &"broken"
const ACTION_INSTALL: StringName = &"install"
const ACTION_REPAIR: StringName = &"repair"
## Format of this system's section in the save file.
const STATE_VERSION: int = 1
const CATALOG_PATH: String = "res://data/cameras/camera_points.tres"
const SETTINGS_PATH: String = "res://data/cameras/camera_settings.tres"
const DISPATCH_UNIT: StringName = &"dispatch"
const CLIP_DIR: String = Constants.SAVE_DIR + "/clips"
## Reasons returned by get_install_block_reason / get_repair_block_reason (besides EconomySystem's).
const BLOCK_UNKNOWN_CAMERA: StringName = &"unknown_camera"
const BLOCK_ALREADY_INSTALLED: StringName = &"already_installed"
const BLOCK_NOT_INSTALLED: StringName = &"not_installed"
const BLOCK_NOT_BROKEN: StringName = &"not_broken"
const BLOCK_DISTRICT_CLOSED: StringName = &"district_closed"
const BLOCK_PURCHASE_REFUSED: StringName = &"purchase_refused"
const OWN_BLOCK_REASONS: Array[StringName] = [BLOCK_UNKNOWN_CAMERA, BLOCK_ALREADY_INSTALLED, BLOCK_NOT_INSTALLED, BLOCK_NOT_BROKEN, BLOCK_DISTRICT_CLOSED, BLOCK_PURCHASE_REFUSED]

## Ids of installed cameras (broken ones included).
var installed: Array[StringName] = []
## Ids of broken cameras.
var broken: Array[StringName] = []
## Id of the camera shown live, or &"" for none.
var live_camera: StringName = &""
## Recorded events, each { "camera_id": StringName, "event_id": StringName, "time": float, "day": int, "minute": int }.
var event_log: Array[Dictionary] = []
## Cameras pinned to the free places of every wall page (max CameraSettings.max_pinned).
var pinned: Array[StringName] = []
## Game time (days, see get_game_days) when each camera was installed or last repaired: id String -> float.
var serviced_at: Dictionary = {}
## Game time when each broken camera broke: id String -> float.
var broken_at: Dictionary = {}
## Plates on the "wanted vehicles" list.
var wanted_plates: Array[String] = []
## Saved evidence clips (metadata, plus samples while the game runs).
var clips: Array[Dictionary] = []
## Dispatch calls made by cameras.
var calls: Array[Dictionary] = []
## Every point, in catalog order.
var points: Array[CameraPoint] = []
var settings: CameraSettings = null
## Poses the loaded world registered: id -> Transform3D (runtime only, not saved).
var point_transforms: Dictionary = {}
## Tracked vehicles: id -> {"plate": String, "position": Vector3}. Pushed by traffic / the world.
var vehicles: Dictionary = {}
## Field unit positions: unit id -> Vector3 (officer system), used to preselect the nearest unit.
var unit_positions: Dictionary = {}
## Crimes reported by the world that the cameras may see: {"id", "position", "district", "what_key", "age"}.
var crimes: Array[Dictionary] = []
## Ring buffer of position samples: {"t": float (real s), "vehicles": {id: [x, y, z, plate]}}.
var samples: Array[Dictionary] = []
## Tracked people the cameras may show (suspects, officers, passers-by): id -> {"look": int, "position": Vector3}.
var people: Dictionary = {}
## Where the player is: only cameras near him are really recorded (elsewhere there is no traffic to record).
var viewer_position: Vector3 = Vector3.INF
## The camera room (rank 12): the recording of a game day, following from camera to camera, the watching officer.
var recorder: CameraRecorder = CameraRecorder.new()
var tracker: CameraTracker = CameraTracker.new()
var watcher: CameraWatcher = CameraWatcher.new()
## Real seconds counter of the samples (advances in tick()).
var clock_s: float = 0.0
## Economy, crime and clock systems (the autoloads; tests may put fresh instances here).
var economy: Node = null
var crime_system: Node = null
var time_weather: Node = null
## When false, _process does nothing (tests drive tick() themselves).
var processing_enabled: bool = true

var _by_id: Dictionary = {}
var _hold: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _check_left_s: float = 0.0
var _sample_left_s: float = 0.0
var _next_call_id: int = 1
var _next_clip_id: int = 1
var _seen_crimes: Dictionary = {}
var _plate_alert_at: Dictionary = {}
var _last_render_frame: int = -1


func _ready() -> void:
	if points.is_empty():
		load_data()
	if economy == null:
		economy = get_node_or_null(^"/root/EconomySystem")
	if crime_system == null:
		crime_system = get_node_or_null(^"/root/CrimeSystem")
	if time_weather == null:
		time_weather = get_node_or_null(^"/root/TimeWeather")
	_rng.randomize()
	if time_weather != null and time_weather.has_signal(&"hour_changed"):
		time_weather.connect(&"hour_changed", _on_hour_changed)
	var missions: Node = get_node_or_null(^"/root/MissionManager")
	if missions != null and missions.has_signal(&"mission_completed"):
		missions.connect(&"mission_started", _on_mission_started)
		missions.connect(&"mission_completed", _on_mission_completed)


func _process(delta: float) -> void:
	if processing_enabled:
		tick(delta)


## Moves the camera clock by [param real_delta] seconds: the hold, the samples (5 per second) and the data
## checks (every Constants.CAMERA_DATA_CHECK_INTERVAL_S). Called by _process; tests call it directly.
func tick(real_delta: float) -> void:
	clock_s += real_delta
	update_hold(real_delta)
	_sample_left_s -= real_delta
	if _sample_left_s <= 0.0:
		_sample_left_s += 1.0 / maxf(settings.sample_hz, 0.1)
		record_sample()
	_check_left_s -= real_delta
	if _check_left_s <= 0.0:
		_check_left_s += Constants.CAMERA_DATA_CHECK_INTERVAL_S
		run_data_checks(Constants.CAMERA_DATA_CHECK_INTERVAL_S)


## Loads the 42 points and the settings (once at startup).
func load_data() -> void:
	settings = load(SETTINGS_PATH) as CameraSettings
	if settings == null:
		push_warning("CameraSystem: settings missing, using defaults")
		settings = CameraSettings.new()
	var catalog: CameraCatalog = load(CATALOG_PATH) as CameraCatalog
	points.clear()
	_by_id.clear()
	if catalog == null:
		push_warning("CameraSystem: camera catalog missing")
		return
	for point: CameraPoint in catalog.points:
		points.append(point)
		_by_id[point.id] = point


## Back to a new game: no camera, nothing pinned, broken, wanted, logged or saved as a clip. No signals.
func reset_state() -> void:
	installed.clear()
	broken.clear()
	pinned.clear()
	serviced_at.clear()
	broken_at.clear()
	wanted_plates.clear()
	clips.clear()
	calls.clear()
	event_log.clear()
	samples.clear()
	crimes.clear()
	_seen_crimes.clear()
	_plate_alert_at.clear()
	_hold.clear()
	recorder.clear()
	tracker.stop()
	watcher.apply_state({})
	live_camera = &""
	_next_call_id = 1
	_next_clip_id = 1


# --- Points ---------------------------------------------------------------------------------------------

## The point with [param camera_id], or null.
func get_point(camera_id: StringName) -> CameraPoint:
	return _by_id.get(camera_id, null) as CameraPoint


## Ids of the points of [param district], by number (6 per district).
func get_district_point_ids(district: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for point: CameraPoint in points:
		if point.district == district:
			result.append(point.id)
	return result


## State of a camera: STATE_NOT_INSTALLED, STATE_INSTALLED or STATE_BROKEN.
func get_state(camera_id: StringName) -> StringName:
	if broken.has(camera_id):
		return STATE_BROKEN
	if installed.has(camera_id):
		return STATE_INSTALLED
	return STATE_NOT_INSTALLED


## True when the camera is installed and not broken (it sees and records).
func is_working(camera_id: StringName) -> bool:
	return installed.has(camera_id) and not broken.has(camera_id)


## Translation key of a district's short wall name (CAM_DISTRICT_SHORT_<n>: "South", "Market" ...).
func get_district_short_key(district: int) -> String:
	return "CAM_DISTRICT_SHORT_%d" % district


## Screen name of a camera, e.g. "Market 3 – Copper Street" (translated, CAM_SCREEN_NAME_FORMAT).
func get_screen_name(camera_id: StringName) -> String:
	var point: CameraPoint = get_point(camera_id)
	if point == null:
		return ""
	return tr("CAM_SCREEN_NAME_FORMAT").format({
		"district": tr(get_district_short_key(point.district)),
		"number": point.number,
		"place": tr(point.name_key),
	})


## The world registers the real pose of a point when its chunk loads (Camera3D convention, -Z looks).
func set_point_transform(camera_id: StringName, world_transform: Transform3D) -> void:
	point_transforms[camera_id] = world_transform


## Forgets a registered pose (its chunk was unloaded).
func clear_point_transform(camera_id: StringName) -> void:
	point_transforms.erase(camera_id)


## True when the loaded world registered this point (no bubble is needed to show it).
func has_world_pose(camera_id: StringName) -> bool:
	return point_transforms.has(camera_id)


## Pose of a camera: the registered one, or the data pose (position, yaw, pitch) for a far "bubble" camera.
func get_point_transform(camera_id: StringName) -> Transform3D:
	if point_transforms.has(camera_id):
		return point_transforms[camera_id] as Transform3D
	var known: Dictionary = CameraSites.find_pose(camera_id)
	if not known.is_empty():
		return known["transform"]
	var point: CameraPoint = get_point(camera_id)
	if point == null:
		return Transform3D.IDENTITY
	var rotation_basis: Basis = Basis.from_euler(Vector3(deg_to_rad(point.pitch_deg), deg_to_rad(point.yaw_deg), 0.0), EULER_ORDER_YXZ)
	return Transform3D(rotation_basis, point.position)


## World position of a camera (registered pose first).
func get_point_position(camera_id: StringName) -> Vector3:
	return get_point_transform(camera_id).origin


## Sets which camera the wall shows live (one at a time).
func set_live_camera(camera_id: StringName) -> void:
	if camera_id == live_camera:
		return
	live_camera = camera_id
	live_camera_changed.emit(camera_id)


# --- Install, repair, holds -------------------------------------------------------------------------------

## Game time in days (day 1 at 12:00 = 1.5) from TimeWeather.
func get_game_days() -> float:
	if time_weather == null:
		return 0.0
	return float(time_weather.get(&"day")) + float(time_weather.get(&"hour")) / settings.hours_per_day


## True when cameras may be bought in [param district] (its chapter is open).
func is_district_open(district: int) -> bool:
	var chapter_needed: int = 0
	for point: CameraPoint in points:
		if point.district == district:
			chapter_needed = point.opens_in_chapter
			break
	var game_state: Node = get_node_or_null(^"/root/GameState")
	var chapter: int = int(game_state.get(&"chapter")) if game_state != null else 0
	return chapter >= chapter_needed


## Why [param camera_id] cannot be installed now (&"" when it can): an id of this system or an
## EconomySystem purchase reason (&"not_enough_money", &"item_required" for a missing monitor corner...).
func get_install_block_reason(camera_id: StringName) -> StringName:
	var point: CameraPoint = get_point(camera_id)
	if point == null:
		return BLOCK_UNKNOWN_CAMERA
	if installed.has(camera_id):
		return BLOCK_ALREADY_INSTALLED
	if not is_district_open(point.district):
		return BLOCK_DISTRICT_CLOSED
	if economy == null:
		return &""
	return economy.call(&"get_purchase_block_reason", settings.install_item_id) as StringName


## Why [param camera_id] cannot be repaired now (&"" when it can).
func get_repair_block_reason(camera_id: StringName) -> StringName:
	if get_point(camera_id) == null:
		return BLOCK_UNKNOWN_CAMERA
	if not installed.has(camera_id):
		return BLOCK_NOT_INSTALLED
	if not broken.has(camera_id):
		return BLOCK_NOT_BROKEN
	if economy == null:
		return &""
	return economy.call(&"get_purchase_block_reason", settings.repair_item_id) as StringName


## Translation key of a block / failure reason (CAM_BLOCK_<REASON> for this system's ids, else
## EconomySystem's PURCHASE_FAIL_<REASON>).
func get_block_reason_key(reason: StringName) -> String:
	if OWN_BLOCK_REASONS.has(reason):
		return "CAM_BLOCK_" + String(reason).to_upper()
	return "PURCHASE_FAIL_" + String(reason).to_upper()


## Price of installing (from EconomySystem; 0 without one).
func get_install_price() -> int:
	return int(economy.call(&"get_price", settings.install_item_id)) if economy != null else 0


## Price of a repair (from EconomySystem; 0 without one).
func get_repair_price() -> int:
	return int(economy.call(&"get_price", settings.repair_item_id)) if economy != null else 0


## Starts holding E at a camera point: [param action] ACTION_INSTALL (10 s) or ACTION_REPAIR (20 s).
## Nothing is paid now. Returns false (and changes nothing) when the action is not possible.
func begin_hold(camera_id: StringName, action: StringName) -> bool:
	var reason: StringName = get_install_block_reason(camera_id) if action == ACTION_INSTALL else get_repair_block_reason(camera_id)
	if reason != &"":
		return false
	var duration: float = Constants.HOLD_CAMERA_INSTALL_S if action == ACTION_INSTALL else Constants.HOLD_CAMERA_REPAIR_S
	_hold = {"camera_id": camera_id, "action": action, "elapsed": 0.0, "duration": duration}
	hold_progress.emit(camera_id, action, 0.0)
	return true


## True while a hold runs.
func is_holding() -> bool:
	return not _hold.is_empty()


## Progress 0..1 of the running hold (0 when none).
func get_hold_progress() -> float:
	if _hold.is_empty():
		return 0.0
	return clampf(float(_hold["elapsed"]) / float(_hold["duration"]), 0.0, 1.0)


## Moves the running hold on by [param delta] seconds; at the end the money is taken and the camera works.
func update_hold(delta: float) -> void:
	if _hold.is_empty():
		return
	_hold["elapsed"] = float(_hold["elapsed"]) + delta
	var camera_id: StringName = _hold["camera_id"] as StringName
	var action: StringName = _hold["action"] as StringName
	var progress: float = get_hold_progress()
	hold_progress.emit(camera_id, action, progress)
	if progress < 1.0:
		return
	_hold.clear()
	if action == ACTION_INSTALL:
		install_camera(camera_id, false)
	else:
		repair_camera(camera_id, false)


## The key was released: the hold stops, nothing is paid.
func cancel_hold() -> void:
	if _hold.is_empty():
		return
	var camera_id: StringName = _hold["camera_id"] as StringName
	var action: StringName = _hold["action"] as StringName
	_hold.clear()
	hold_cancelled.emit(camera_id, action)


## Installs a camera now (the end of a hold, or "install camera" by a unit when it arrives).
## [param free] = granted by a mission (no money, no shop checks). Returns true when it was installed.
func install_camera(camera_id: StringName, free: bool) -> bool:
	if get_point(camera_id) == null or installed.has(camera_id):
		return false
	var paid: int = 0
	if not free:
		var reason: StringName = get_install_block_reason(camera_id)
		var price: int = get_install_price()
		if reason == &"" and economy != null and not bool(economy.call(&"purchase", settings.install_item_id)):
			reason = BLOCK_PURCHASE_REFUSED
		if reason != &"":
			hold_failed.emit(camera_id, ACTION_INSTALL, reason)
			return false
		paid = price
	installed.append(camera_id)
	serviced_at[String(camera_id)] = get_game_days()
	camera_installed.emit(camera_id, paid)
	camera_state_changed.emit(camera_id, STATE_INSTALLED)
	return true


## Repairs a broken camera now (end of the 20 s hold, or "repair camera" by a unit). Returns true when repaired.
func repair_camera(camera_id: StringName, free: bool) -> bool:
	if not broken.has(camera_id):
		return false
	var paid: int = 0
	if not free:
		var reason: StringName = get_repair_block_reason(camera_id)
		var price: int = get_repair_price()
		if reason == &"" and economy != null and not bool(economy.call(&"purchase", settings.repair_item_id)):
			reason = BLOCK_PURCHASE_REFUSED
		if reason != &"":
			hold_failed.emit(camera_id, ACTION_REPAIR, reason)
			return false
		paid = price
	broken.erase(camera_id)
	broken_at.erase(String(camera_id))
	serviced_at[String(camera_id)] = get_game_days()
	camera_repaired.emit(camera_id, paid)
	camera_state_changed.emit(camera_id, STATE_INSTALLED)
	return true


## Breaks a camera (gangs sprayed it): the wall shows "no signal" over the last picture. True if it broke.
func break_camera(camera_id: StringName) -> bool:
	if not is_working(camera_id):
		return false
	broken.append(camera_id)
	broken_at[String(camera_id)] = get_game_days()
	_log_event(camera_id, &"broken")
	camera_broken.emit(camera_id)
	camera_state_changed.emit(camera_id, STATE_BROKEN)
	return true


## Pins a camera to the 3 free places of every wall page. Returns false when the list is full.
func pin_camera(camera_id: StringName) -> bool:
	if pinned.has(camera_id) or not installed.has(camera_id) or pinned.size() >= settings.max_pinned:
		return false
	pinned.append(camera_id)
	pinned_changed.emit(pinned)
	return true


## Takes a camera off the pinned places.
func unpin_camera(camera_id: StringName) -> void:
	if pinned.has(camera_id):
		pinned.erase(camera_id)
		pinned_changed.emit(pinned)


## Installs every camera of [param camera_ids] that is missing, for free (missions' cameras_granted).
## Returns the ids that were installed now.
func grant_cameras(camera_ids: Array[StringName]) -> Array[StringName]:
	var result: Array[StringName] = []
	for camera_id: StringName in camera_ids:
		if install_camera(camera_id, true):
			result.append(camera_id)
	return result


## Installs (and mends) every camera [param mission_id] needs, for free: a mission is never locked by a camera that was
## not bought or that somebody broke. Returns the mission's cameras.
func grant_mission_cameras(mission_id: StringName) -> Array[StringName]:
	var cameras: Array[StringName] = get_mission_cameras(mission_id)
	grant_cameras(cameras)
	for camera_id: StringName in cameras:
		repair_camera(camera_id, true)
	return cameras


func _on_mission_started(mission_id: StringName) -> void:
	if not settings.grant_at_end_missions.has(mission_id):
		grant_mission_cameras(mission_id)


func _on_mission_completed(mission_id: StringName) -> void:
	grant_cameras(get_mission_cameras(mission_id))
	if settings.grant_at_end_missions.has(mission_id):
		claim_monitor_corner()


## Hands out the monitor corner (EconomySystem item, $0, after mission 0.4) when it is free and not owned
## yet: camera purchases need it. Returns true when it was taken now.
func claim_monitor_corner() -> bool:
	if economy == null or bool(economy.call(&"owns", settings.monitor_corner_item_id)):
		return false
	if int(economy.call(&"get_price", settings.monitor_corner_item_id)) != 0:
		return false
	if economy.call(&"get_purchase_block_reason", settings.monitor_corner_item_id) as StringName != &"":
		return false
	return bool(economy.call(&"purchase", settings.monitor_corner_item_id))


## Cameras a mission grants: its MissionData.cameras_granted plus the points that list it in used_by_missions.
func get_mission_cameras(mission_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	var missions: Node = get_node_or_null(^"/root/MissionManager")
	var known: bool = missions != null and missions.has_method(&"get_mission_ids") and (missions.call(&"get_mission_ids") as Array).has(mission_id)
	if known and missions.has_method(&"load_mission"):
		var data: Resource = missions.call(&"load_mission", mission_id) as Resource
		if data != null:
			var granted: Variant = data.get(&"cameras_granted")
			if granted is Array:
				for camera_id: Variant in granted as Array:
					result.append(StringName(str(camera_id)))
	for point: CameraPoint in points:
		if point.used_by_missions.has(mission_id) and not result.has(point.id):
			result.append(point.id)
	return result


# --- Breakage -------------------------------------------------------------------------------------------

## Chance per game hour that one camera of [param district] breaks: 0 at crime 50 or less, else
## 1 / (break_mean_interval_days × 24), i.e. on average one per two game days.
func get_break_chance_per_hour(district: int) -> float:
	if crime_system == null:
		return 0.0
	var crime: float = float(crime_system.call(&"get_crime", district))
	if crime <= settings.break_crime_threshold:
		return 0.0
	return 1.0 / maxf(settings.break_mean_interval_days * settings.hours_per_day, 1.0)


## Cameras of [param district] that may break now: working, and installed / repaired at least
## break_grace_days before [param now_days].
func get_breakable_cameras(district: int, now_days: float) -> Array[StringName]:
	var result: Array[StringName] = []
	for camera_id: StringName in installed:
		var point: CameraPoint = get_point(camera_id)
		if point == null or point.district != district or broken.has(camera_id):
			continue
		var since: float = float(serviced_at.get(String(camera_id), -1000000.0))
		if now_days - since < settings.break_grace_days:
			continue
		result.append(camera_id)
	return result


## One breakage roll for [param district] at [param now_days]: breaks one eligible camera when [param roll]
## (0..1) is below the hourly chance; [param pick] (0..1) chooses which. Returns the broken id or &"".
func roll_breakage(district: int, now_days: float, roll: float, pick: float) -> StringName:
	if roll >= get_break_chance_per_hour(district):
		return &""
	var candidates: Array[StringName] = get_breakable_cameras(district, now_days)
	if candidates.is_empty():
		return &""
	var index: int = clampi(int(pick * candidates.size()), 0, candidates.size() - 1)
	var camera_id: StringName = candidates[index]
	break_camera(camera_id)
	return camera_id


func _on_hour_changed(_hour: int) -> void:
	var now_days: float = get_game_days()
	for district: int in Constants.DISTRICT_COUNT:
		roll_breakage(district, now_days, _rng.randf(), _rng.randf())
	watcher.on_hour()


# --- Data checks: crimes and plates ---------------------------------------------------------------------

## The world reports a crime that cameras may see (data only). Seen within Constants.CAMERA_CRIME_RANGE_M
## of a working camera, it becomes a dispatch call at the next check.
func report_crime(crime_id: StringName, world_position: Vector3, district: int, what_key: String) -> void:
	crimes.append({"id": crime_id, "position": world_position, "district": district, "what_key": what_key, "age": 0.0})


## Traffic / the world pushes a vehicle's data (several times a second is fine; only data is kept).
func update_vehicle(vehicle_id: StringName, plate: String, world_position: Vector3) -> void:
	vehicles[vehicle_id] = {"plate": plate, "position": world_position}


## A vehicle left the simulation.
func remove_vehicle(vehicle_id: StringName) -> void:
	vehicles.erase(vehicle_id)


## The world pushes a person a camera may show: [param look] is the seed of his looks.
func update_person(person_id: StringName, look: int, world_position: Vector3) -> void:
	people[person_id] = {"look": look, "position": world_position}


func remove_person(person_id: StringName) -> void:
	people.erase(person_id)


## The officer system pushes where a field unit is (to preselect the nearest unit in the radio wheel).
func set_unit_position(unit_id: StringName, world_position: Vector3) -> void:
	unit_positions[unit_id] = world_position


## Nearest field unit to [param world_position] among [param candidates] (all known units when empty).
## Returns &"" when no position is known.
func find_nearest_unit(world_position: Vector3, candidates: Array[StringName] = []) -> StringName:
	var best: StringName = &""
	var best_distance: float = INF
	for unit_id: Variant in unit_positions.keys():
		var id: StringName = unit_id as StringName
		if not candidates.is_empty() and not candidates.has(id):
			continue
		var distance: float = (unit_positions[unit_id] as Vector3).distance_to(world_position)
		if distance < best_distance:
			best_distance = distance
			best = id
	return best


## Working cameras within [param range_m] of [param world_position], nearest first.
func get_cameras_seeing(world_position: Vector3, range_m: float) -> Array[StringName]:
	var found: Array[Dictionary] = []
	for camera_id: StringName in installed:
		if broken.has(camera_id):
			continue
		var distance: float = get_point_position(camera_id).distance_to(world_position)
		if distance <= range_m:
			found.append({"id": camera_id, "d": distance})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
	var result: Array[StringName] = []
	for entry: Dictionary in found:
		result.append(entry["id"] as StringName)
	return result


## One data check (every Constants.CAMERA_DATA_CHECK_INTERVAL_S): crimes near working cameras become
## dispatch calls; with the camera room, wanted plates near working cameras alert. No rendering.
func run_data_checks(elapsed_s: float) -> void:
	var keep: Array[Dictionary] = []
	for crime: Dictionary in crimes:
		var crime_id: StringName = crime["id"] as StringName
		if not _seen_crimes.has(crime_id):
			var seeing: Array[StringName] = get_cameras_seeing(crime["position"] as Vector3, Constants.CAMERA_CRIME_RANGE_M)
			if not seeing.is_empty():
				_seen_crimes[crime_id] = true
				create_camera_call(seeing[0], crime)
		crime["age"] = float(crime["age"]) + elapsed_s
		if float(crime["age"]) < settings.crime_keep_seconds and not _seen_crimes.has(crime_id):
			keep.append(crime)
	crimes = keep
	if has_camera_room():
		_check_plates()
		tracker.update(elapsed_s)
		watcher.tick(StationData.now_hours())


## Makes the dispatch call of a camera that saw [param crime]: event log, camera_alert, and a RadioSystem
## request from the dispatcher (Y / N) with the camera's thumbnail id. Returns the call.
func create_camera_call(camera_id: StringName, crime: Dictionary) -> Dictionary:
	var event_id: StringName = crime.get("id", &"crime") as StringName
	var dispatch_call: Dictionary = {
		"id": _next_call_id,
		"camera_id": camera_id,
		"crime_id": event_id,
		"district": int(crime.get("district", 0)),
		"what_key": str(crime.get("what_key", "")),
		"thumbnail_id": "thumb_%s_%d_%04d" % [String(camera_id), _game_day(), _game_minute()],
		"day": _game_day(),
		"minute": _game_minute(),
		"request_id": -1,
	}
	_next_call_id += 1
	_log_event(camera_id, event_id)
	camera_alert.emit(camera_id, event_id)
	var radio: Node = get_node_or_null(^"/root/RadioSystem")
	if radio != null and radio.has_method(&"open_request"):
		var args: Dictionary = {"camera": get_screen_name(camera_id), "what": tr(str(dispatch_call["what_key"]))}
		dispatch_call["request_id"] = int(radio.call(&"open_request", DISPATCH_UNIT, "CAM_CALL_CRIME", args))
	calls.append(dispatch_call)
	camera_call_created.emit(dispatch_call)
	return dispatch_call


## Camera room: every car that passes a camera is looked up; a stolen or a wanted one makes an alert with the way it
## drives (partF §13), and stays as a mark on the time line of that camera.
func _check_plates() -> void:
	var stolen: Array[String] = _get_stolen_plates()
	for vehicle_id: Variant in vehicles.keys():
		var data: Dictionary = vehicles[vehicle_id] as Dictionary
		var plate: String = str(data["plate"])
		var is_wanted: bool = wanted_plates.has(plate)
		if not is_wanted and not stolen.has(plate):
			continue
		var seeing: Array[StringName] = get_cameras_seeing(data["position"] as Vector3, Constants.CAMERA_PLATE_RANGE_M)
		if seeing.is_empty():
			continue
		var key: String = String(seeing[0]) + "|" + plate
		if clock_s - float(_plate_alert_at.get(key, -1000000.0)) < settings.plate_alert_cooldown_s:
			continue
		_plate_alert_at[key] = clock_s
		_log_event(seeing[0], &"wanted_plate" if is_wanted else &"stolen_plate")
		recorder.add_mark(seeing[0], StationData.now_hours(), "CAM_MARK_WANTED" if is_wanted else "CAM_MARK_STOLEN")
		add_wanted_plate(plate)
		plate_spotted.emit(seeing[0], plate)
		var radio: Node = get_node_or_null(^"/root/RadioSystem")
		if radio != null and radio.has_method(&"say"):
			radio.call(&"say", DISPATCH_UNIT, "CAM_RADIO_PLATE_SPOTTED" if is_wanted else "CAM_RADIO_PLATE_STOLEN", 1, {"camera": get_screen_name(seeing[0]), "plate": plate,
				"way": tr(CameraSites.get_direction_key(_get_way_of(vehicle_id as StringName)))})


func _get_stolen_plates() -> Array[String]:
	var files: Node = get_node_or_null(^"/root/CaseFiles")
	return (files.get(&"plates") as PlateLookup).stolen if files != null else ([] as Array[String])


## Direction a vehicle drove during the last samples.
func _get_way_of(vehicle_id: StringName) -> Vector3:
	var first: Vector3 = Vector3.INF
	var last: Vector3 = Vector3.INF
	for sample: Dictionary in samples.slice(maxi(samples.size() - int(settings.sample_hz * 2.0), 0)):
		var row: Array = (sample["vehicles"] as Dictionary).get(vehicle_id, []) as Array
		if row.is_empty():
			continue
		last = Vector3(float(row[0]), 0.0, float(row[2]))
		if first == Vector3.INF:
			first = last
	return last - first if first != Vector3.INF else Vector3.ZERO


## True when the camera room was built (recording, automatic plates, REC).
func has_camera_room() -> bool:
	if economy == null or not bool(economy.call(&"owns", settings.camera_room_item_id)):
		return false
	var ops: Node = get_node_or_null(^"/root/StationOps")
	return ops == null or economy.name != &"EconomySystem" or not (ops.get(&"rooms") as StationRooms).is_building(settings.camera_room_item_id)


## Adds a plate to the "wanted vehicles" list. Returns false when it was already there.
func add_wanted_plate(plate: String) -> bool:
	if plate.is_empty() or wanted_plates.has(plate):
		return false
	wanted_plates.append(plate)
	wanted_plate_added.emit(plate)
	return true


func _game_day() -> int:
	return int(time_weather.get(&"day")) if time_weather != null else 0


func _game_minute() -> int:
	return int(time_weather.call(&"get_minute_of_day")) if time_weather != null else 0


func _log_event(camera_id: StringName, event_id: StringName) -> void:
	event_log.append({"camera_id": camera_id, "event_id": event_id, "time": clock_s, "day": _game_day(), "minute": _game_minute()})
	var max_events: int = int(settings.buffer_seconds_with_room * settings.sample_hz)
	while event_log.size() > max_events:
		event_log.pop_front()


# --- Recording: samples, clips, plate reading -------------------------------------------------------------

## Seconds the ring buffer keeps now (20 s, or a game day with the camera room).
func get_buffer_seconds() -> float:
	return settings.buffer_seconds_with_room if has_camera_room() else settings.buffer_seconds_without_room


## Adds one position sample of every tracked vehicle (5 times a second from tick()). Old samples drop out.
func record_sample() -> void:
	var cars: Dictionary = {}
	var count: int = 0
	for vehicle_id: Variant in vehicles.keys():
		if count >= settings.max_vehicles_per_sample:
			break
		var data: Dictionary = vehicles[vehicle_id] as Dictionary
		var p: Vector3 = data["position"] as Vector3
		cars[vehicle_id] = [p.x, p.y, p.z, str(data["plate"])]
		count += 1
	samples.append({"t": clock_s, "vehicles": cars})
	_record_day()
	# The raw samples only serve the last seconds; the long recording lives in the recorder, a lot smaller.
	var max_samples: int = maxi(int(ceilf(settings.buffer_seconds_without_room * settings.sample_hz)), 1)
	while samples.size() > max_samples:
		samples.pop_front()


## Hands this moment to the recorder: everything near the working cameras around the player.
func _record_day() -> void:
	recorder.keep_h = CameraRecorder.HOURS_KEPT if has_camera_room() else maxf(settings.buffer_seconds_without_room, Constants.CAMERA_CLIP_SECONDS + 1.0) / CameraRecorder.REAL_S_PER_HOUR
	var near: Array[StringName] = []
	for camera_id: StringName in installed:
		if is_working(camera_id) and has_world_pose(camera_id) and viewer_position != Vector3.INF and get_point_position(camera_id).distance_to(viewer_position) < settings.record_range_m:
			near.append(camera_id)
	if near.is_empty():
		return
	var things: Array[Dictionary] = []
	for vehicle_id: Variant in vehicles.keys():
		things.append({"kind": CameraRecorder.KIND_CAR, "who": vehicle_id, "look": hash(vehicle_id), "plate": vehicles[vehicle_id]["plate"], "pos": vehicles[vehicle_id]["position"]})
	for person_id: Variant in people.keys():
		things.append({"kind": CameraRecorder.KIND_PERSON, "who": person_id, "look": people[person_id]["look"], "plate": "", "pos": people[person_id]["position"]})
	recorder.record(StationData.now_hours(), things, near)


## Number of samples in the buffer.
func get_sample_count() -> int:
	return samples.size()


## Saves a clip of [param camera_id] as evidence (Z): the last Constants.CAMERA_CLIP_SECONDS, or with the camera room
## and [param middle_h] (a moment of the recording) settings.clip_seconds_with_room around it. Data, no video: "frames"
## hold what the picture showed five times a second; it is also written to user://saves/clips/. {} when the camera does
## not work.
func save_clip(camera_id: StringName, middle_h: float = -1.0) -> Dictionary:
	if not is_working(camera_id) and middle_h < 0.0:
		return {}
	var seconds: float = Constants.CAMERA_CLIP_SECONDS
	var from_h: float = StationData.now_hours() - seconds / CameraRecorder.REAL_S_PER_HOUR
	if middle_h >= 0.0 and has_camera_room():
		seconds = settings.clip_seconds_with_room
		from_h = minf(middle_h + seconds * 0.5 / CameraRecorder.REAL_S_PER_HOUR, StationData.now_hours()) - seconds / CameraRecorder.REAL_S_PER_HOUR
	var frames: Array[Array] = recorder.make_frames(camera_id, from_h, seconds)
	var middle: float = from_h + seconds * 0.5 / CameraRecorder.REAL_S_PER_HOUR
	var clip: Dictionary = {
		"id": _next_clip_id,
		"camera_id": String(camera_id),
		"day": StationData.day_of(middle),
		"minute": roundi((middle - floorf(middle / settings.hours_per_day) * settings.hours_per_day) * Constants.MINUTES_PER_HOUR) % int(settings.hours_per_day * Constants.MINUTES_PER_HOUR),
		"from_h": from_h,
		"seconds": seconds,
		"sample_count": frames.size(),
		"scene": _find_scene_in(camera_id, from_h, seconds),
		"file": "%s/clip_%d.json" % [CLIP_DIR, _next_clip_id],
	}
	_next_clip_id += 1
	_write_clip_file(str(clip["file"]), clip, frames)
	var kept: Dictionary = clip.duplicate()
	kept["frames"] = frames
	clips.append(kept)
	while clips.size() > settings.max_clips:
		clips.pop_front()
	_log_event(camera_id, &"clip_saved")
	clip_saved.emit(kept)
	return kept


## Planted scene that this piece of the recording shows ("" when none).
func _find_scene_in(camera_id: StringName, from_h: float, seconds: float) -> String:
	for id: StringName in recorder.scenes:
		var scene: Dictionary = recorder.scenes[id]
		if scene["camera_id"] == camera_id and float(scene["h"]) >= from_h - 0.1 and float(scene["h"]) <= from_h + seconds / CameraRecorder.REAL_S_PER_HOUR:
			return String(id)
	return ""


## A saved clip by its number, with its frames read from the file when they are not in memory. {} when unknown.
func get_clip(clip_id: int) -> Dictionary:
	for clip: Dictionary in clips:
		if int(clip["id"]) != clip_id:
			continue
		if not clip.has("frames") and FileAccess.file_exists(str(clip["file"])):
			clip["frames"] = StationData.list(StationData.read(str(clip["file"])).get("frames", []))
		return clip
	return {}


func _write_clip_file(path: String, clip: Dictionary, frames: Array) -> void:
	DirAccess.make_dir_recursive_absolute(CLIP_DIR)
	var data: Dictionary = clip.duplicate()
	data["frames"] = frames
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("CameraSystem: could not write clip " + path)
		return
	file.store_string(JSON.stringify(data))
	file.close()


## Projects a world point into a camera picture of [param screen_size] pixels (Camera3D convention:
## -Z looks, [param fov_deg] vertical). Returns Vector2(-1, -1) when it is behind the camera.
static func project_point(camera_transform: Transform3D, fov_deg: float, screen_size: Vector2, world_point: Vector3) -> Vector2:
	var local: Vector3 = camera_transform.affine_inverse() * world_point
	if local.z >= -0.05:
		return Vector2(-1.0, -1.0)
	var f: float = 1.0 / tan(deg_to_rad(fov_deg) * 0.5)
	var aspect: float = screen_size.x / maxf(screen_size.y, 1.0)
	var ndc_x: float = (local.x * f / aspect) / -local.z
	var ndc_y: float = (local.y * f) / -local.z
	return Vector2((ndc_x * 0.5 + 0.5) * screen_size.x, (0.5 - ndc_y * 0.5) * screen_size.y)


## Manual plate reading (Space, then drag a rectangle): finds the vehicle whose centre in sample
## [param sample_index] (-1 = newest) projects inside [param rect] of a [param screen_size] picture seen
## through [param camera_transform] with [param fov_deg] (zoom already applied). Sharp when the car is
## near enough for the zoom (night and rain make it harder) and slow between two samples.
## Returns {} when no car is inside, else {"vehicle_id", "plate", "sharp", "distance_m", "speed_mps"}.
## A sharp plate goes on the wanted list; plate_read is emitted.
func read_plate_in_rect(camera_id: StringName, camera_transform: Transform3D, fov_deg: float, zoom: float, screen_size: Vector2, rect: Rect2, sample_index: int = -1) -> Dictionary:
	if samples.is_empty():
		return {}
	var index: int = samples.size() - 1 if sample_index < 0 else clampi(sample_index, 0, samples.size() - 1)
	var cars: Dictionary = samples[index]["vehicles"] as Dictionary
	var previous: Dictionary = (samples[index - 1]["vehicles"] as Dictionary) if index > 0 else {}
	var dt: float = (float(samples[index]["t"]) - float(samples[index - 1]["t"])) if index > 0 else 0.0
	var margin: float = settings.plate_rect_margin_px * screen_size.x / float(Constants.CAMERA_LIVE_SIZE.x)
	var grown: Rect2 = rect.abs().grow(margin)
	var best: Dictionary = {}
	var best_distance_px: float = INF
	for vehicle_id: Variant in cars.keys():
		var row: Array = cars[vehicle_id] as Array
		var world_point: Vector3 = Vector3(float(row[0]), float(row[1]), float(row[2]))
		var screen_point: Vector2 = project_point(camera_transform, fov_deg, screen_size, world_point)
		if screen_point.x < 0.0 or not grown.has_point(screen_point):
			continue
		var distance_px: float = screen_point.distance_to(grown.get_center())
		if distance_px >= best_distance_px:
			continue
		best_distance_px = distance_px
		var speed: float = 0.0
		if previous.has(vehicle_id) and dt > 0.0:
			var old: Array = previous[vehicle_id] as Array
			speed = Vector3(float(old[0]), float(old[1]), float(old[2])).distance_to(world_point) / dt
		var distance_m: float = camera_transform.origin.distance_to(world_point)
		best = {"vehicle_id": StringName(str(vehicle_id)), "plate": str(row[3]), "distance_m": distance_m, "speed_mps": speed}
	if best.is_empty():
		return {}
	best["sharp"] = is_plate_sharp(float(best["distance_m"]), float(best["speed_mps"]), zoom)
	if bool(best["sharp"]):
		add_wanted_plate(str(best["plate"]))
	plate_read.emit(camera_id, str(best["plate"]), bool(best["sharp"]))
	return best


## The same reading on a moment of the recording: [param entities] from CameraRecorder.get_entities().
func read_plate_in_picture(camera_id: StringName, camera_transform: Transform3D, fov_deg: float, zoom: float, screen_size: Vector2, rect: Rect2, entities: Array[Dictionary]) -> Dictionary:
	var grown: Rect2 = rect.abs().grow(settings.plate_rect_margin_px * screen_size.x / float(Constants.CAMERA_LIVE_SIZE.x))
	var best: Dictionary = {}
	var best_px: float = INF
	for entity: Dictionary in entities:
		if entity["kind"] != CameraRecorder.KIND_CAR:
			continue
		var at: Vector3 = (entity["pos"] as Vector3) + Vector3(0.0, 0.6, 0.0)
		var px: Vector2 = project_point(camera_transform, fov_deg, screen_size, at)
		if px.x < 0.0 or not grown.has_point(px) or px.distance_to(grown.get_center()) >= best_px:
			continue
		best_px = px.distance_to(grown.get_center())
		best = {"vehicle_id": entity["who"], "plate": str(entity["plate"]), "distance_m": camera_transform.origin.distance_to(at), "speed_mps": float(entity["speed"])}
	if best.is_empty():
		return {}
	best["sharp"] = is_plate_sharp(float(best["distance_m"]), float(best["speed_mps"]), zoom)
	if bool(best["sharp"]):
		add_wanted_plate(str(best["plate"]))
	plate_read.emit(camera_id, str(best["plate"]), bool(best["sharp"]))
	return best


## True when a plate at [param distance_m] moving at [param speed_mps] can be read at [param zoom]
## (night and rain shrink the sharp distance).
func is_plate_sharp(distance_m: float, speed_mps: float, zoom: float) -> bool:
	var limit: float = settings.plate_sharp_distance_m * maxf(zoom, 1.0)
	if time_weather != null:
		if bool(time_weather.get(&"is_night")):
			limit *= settings.plate_night_factor
		if bool(time_weather.get(&"rain_enabled")):
			limit *= settings.plate_rain_factor
	return distance_m <= limit and speed_mps <= settings.plate_sharp_max_speed_mps


## A plate with every second character hidden, for a blurry reading ("1?-3?5-?7").
static func blur_plate(plate: String) -> String:
	var result: String = ""
	for i: int in plate.length():
		var character: String = plate[i]
		result += "?" if (character != "-" and i % 2 == 1) else character
	return result


# --- One render per frame ---------------------------------------------------------------------------------

## The one-render-per-frame guard shared by every security-camera SubViewport (the wall's live screen,
## its stills and the stage-0 SecurityCameraScreen): true when no camera render was requested in
## [param frame] yet (then the frame is taken). [param frame] -1 = the current process frame.
func claim_render_frame(frame: int = -1) -> bool:
	var current: int = Engine.get_process_frames() if frame < 0 else frame
	if current == _last_render_frame or current == SecurityCameraScreen.last_render_request_frame:
		return false
	_last_render_frame = current
	SecurityCameraScreen.last_render_request_frame = current
	return true


# --- Save contract ----------------------------------------------------------------------------------------

## Save contract: this system's section of the save file (JSON-safe values only). Clips are listed by
## metadata; their samples are in their own files under user://saves/clips/.
func get_save_state() -> Dictionary:
	var clip_list: Array = []
	for clip: Dictionary in clips:
		var meta: Dictionary = clip.duplicate()
		meta.erase("frames")
		clip_list.append(meta)
	return {
		"state_version": STATE_VERSION,
		"installed": _ids_to_strings(installed),
		"broken": _ids_to_strings(broken),
		"pinned": _ids_to_strings(pinned),
		"serviced_at": serviced_at.duplicate(),
		"broken_at": broken_at.duplicate(),
		"wanted_plates": wanted_plates.duplicate(),
		"clips": clip_list,
		"next_clip_id": _next_clip_id,
		"next_call_id": _next_call_id,
		"live_camera": String(live_camera),
		"recorder": recorder.get_state(),
		"watcher": watcher.get_state(),
	}


## Save contract: restores what get_save_state() returned (numbers may come back as floats from JSON).
func apply_save_state(state: Dictionary) -> void:
	reset_state()
	for camera_id: StringName in _strings_to_ids(state.get("installed", []) as Array):
		if get_point(camera_id) != null and not installed.has(camera_id):
			installed.append(camera_id)
	for camera_id: StringName in _strings_to_ids(state.get("broken", []) as Array):
		if installed.has(camera_id) and not broken.has(camera_id):
			broken.append(camera_id)
	for camera_id: StringName in _strings_to_ids(state.get("pinned", []) as Array):
		if installed.has(camera_id) and pinned.size() < settings.max_pinned:
			pinned.append(camera_id)
	var serviced: Dictionary = state.get("serviced_at", {}) as Dictionary
	for key: Variant in serviced.keys():
		serviced_at[str(key)] = float(serviced[key])
	var broke: Dictionary = state.get("broken_at", {}) as Dictionary
	for key: Variant in broke.keys():
		broken_at[str(key)] = float(broke[key])
	for plate: Variant in state.get("wanted_plates", []) as Array:
		wanted_plates.append(str(plate))
	for meta: Variant in state.get("clips", []) as Array:
		var clip: Dictionary = (meta as Dictionary).duplicate()
		clip["id"] = int(clip.get("id", 0))
		clip["day"] = int(clip.get("day", 0))
		clip["minute"] = int(clip.get("minute", 0))
		clip["sample_count"] = int(clip.get("sample_count", 0))
		clips.append(clip)
	_next_clip_id = maxi(int(state.get("next_clip_id", 1)), 1)
	_next_call_id = maxi(int(state.get("next_call_id", 1)), 1)
	live_camera = StringName(str(state.get("live_camera", "")))
	recorder.apply_state(state.get("recorder", {}) as Dictionary)
	watcher.apply_state(state.get("watcher", {}) as Dictionary)


func _ids_to_strings(ids: Array[StringName]) -> Array:
	var result: Array = []
	for camera_id: StringName in ids:
		result.append(String(camera_id))
	return result


func _strings_to_ids(values: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	for value: Variant in values:
		result.append(StringName(str(value)))
	return result

class_name GameWorld
extends Node3D
## The playable world (docs/AGENT_BRIEF.md, "The game world contract"): the whole city (CityLayout: seven districts)
## streamed in chunks around the player (ChunkStreamer + HLOD), what connects the districts (CityFrameRuntime: water,
## the opening bridge, the tunnel, the edges of the map), the police station on its lot at Street 4 × Liberty
## Avenue (front on Street 4, the police car parked behind its garage door), the officer, traffic, people,
## the basketball-court boys and the lookouts (DistrictLife), the day / weather rig driven by TimeWeather,
## the HUD layers (status, prompts, radio, mission tracker, briefing card), the pause menu, the monitor
## seat, the people who are always there (WorldPeople: Rafi, Meir and Raam, Buddy, Shalom) and the extension scenes
## listed in data/world/game_world_extensions.tres (each gets bind_world(self); MissionStage runs the missions). New
## game starts in the lobby facing Rafi; "continue" / loading a slot puts the officer and the car back where the save says (GameState flag
## "world_state", see capture_world_state).
## Command line after `--`: --demo (plays 0.1 by itself), --fast (skips radio lines, 3x time), --quit (quit
## when the demo ends: exit 0 = completed), --world_shot=<name> with --world_out=<png> (stages one honest
## in-game picture, saves it and quits; names in _stage_shot), --measure (prints draw calls / fps of a few
## frames at the start view and quits), --world_life=0 (no traffic / people, to measure their cost).

signal player_entered_vehicle(vehicle: Node3D)
signal player_exited_vehicle(vehicle: Node3D)
signal world_ready()
## The player came into another district (CityPlan index).
signal district_changed(district: int)
## The officer (or his car) fell into the water and stands on the quay again.
signal rescued_from_water()

const GROUP: StringName = &"game_world"
const SCENE_PATH: String = "res://world/game/game_world.tscn"
const SETTINGS_PATH: String = "res://data/world/game_world_settings.tres"
const EXTENSIONS_PATH: String = "res://data/world/game_world_extensions.tres"
const PLAYER_SCENE_PATH: String = "res://actors/player/player.tscn"
const POLICE_CAR_SCENE_PATH: String = "res://vehicles/police_car.tscn"
const PROMPTS_SCENE_PATH: String = "res://ui/hud/prompts_hud.tscn"
const PAUSE_MENU_SCENE: String = "res://ui/menus/pause_menu.tscn"
const MAIN_MENU_SCENE_PATH: String = "res://ui/menus/main_menu.tscn"
const CAR_ID: StringName = &"police_car"
const FIRST_MISSION_ID: StringName = &"m_0_1"
const POLICE_VEHICLE_GROUP: StringName = &"police_vehicle"
## GameState flag that keeps the officer / car state between saves (JSON-safe dictionary).
const WORLD_STATE_FLAG: StringName = &"world_state"
## SaveSystem.request_autosave reason when the officer walks into the station (CLAUDE.md §7.9).
const AUTOSAVE_REASON_STATION: StringName = &"station"
const WORLD_STATE_VERSION: int = 1
const FAST_TIME_SCALE: float = 3.0
const PROMPTS_LAYER: int = 21
const BRIEFING_LAYER: int = 30
const START_VIEW_YAW: float = 0.05
const START_VIEW_PITCH: float = -0.02
const RESTORE_VIEW_PITCH: float = -0.12
const SPAWN_LIFT_M: float = 0.3
const CAR_SPAWN_LIFT_M: float = 0.55
const SHOT_SETTLE_FRAMES: int = 45
const SHOT_WAIT_FRAMES_MAX: int = 3000
const MEASURE_FRAMES: int = 60
## Station-provided layout locations and the station room / spot they are (the layout's fallback positions
## are only used without a station).
const STATION_LOCATIONS: Dictionary[StringName, StringName] = {
	&"loc_station_staff_room": StationBuilding.ROOM_STAFF,
	&"loc_station_cells": StationBuilding.ROOM_CELLS,
	&"loc_station_basement": StationBuilding.ROOM_POWER,
	&"loc_station_garage": StationBuilding.ROOM_GARAGE,
}
const LOC_MONITOR_CORNER: StringName = &"loc_monitor_corner"
const LOC_STATION_DOOR: StringName = &"loc_station_door"
## Where a kid from a kid call goes home to (the youth club).
const LOC_CLUB: StringName = &"loc_club"
const LOC_STATION_PREFIX: String = "loc_station_room_"

@export var settings: GameWorldSettings
## Numbers of mission 0.1, the partners and the car door (shared with the old slice).
@export var slice_settings: SliceSettings
## Extension scenes (null = data/world/game_world_extensions.tres).
@export var extensions: GameWorldExtensions
## Show the briefing of 0.1 at start (off for tests that drive the mission themselves).
@export var show_briefing: bool = true
## Start the scripted demo of 0.1 at once (tests).
@export var auto_demo: bool = false
## Skip radio lines and run the clock faster (tests, demo).
@export var fast: bool = false
## Let SaveSystem autosave (off in tests, so they write no save files).
@export var enable_autosave: bool = true
## Capture the mouse for mouse look (off in tests and headless).
@export var capture_mouse: bool = true
## Traffic, people, court boys and lookouts (tests that only need the station may turn it off).
@export var with_life: bool = true
## Put the officer back where GameState's world_state says (after 0.1); off = always the lobby start.
@export var restore_saved_state: bool = true
## Keep GameState's world_state up to date (for saves).
@export var record_world_state: bool = true
## Load chunks on a thread while playing (the first chunks always load at once).
@export var stream_with_threads: bool = true

## The officer (PlayerController).
var player: PlayerController
## The South Quarter's layout (the station's district; use city / get_district_layout() for the others).
var layout: DistrictLayout
## All districts, the roads and every location.
var city: CityLayout
## District the player is in (CityPlan index).
var district: int = CityPlan.SOUTH_QUARTER
## Parent of the 3D world objects (chunks, station, car, life, mission props); extensions may add here.
var world_root: Node3D
## Parent of the HUD layers (CanvasLayers); extensions may add their own layers here.
var hud_root: Node
var streamer: ChunkStreamer
var environment_rig: WorldEnvironmentRig
var station: StationBuilding
## The vehicle he drives, or drove last (at first the station's police car); every other one: [member fleet].
var car: DrivableVehicle
var car_door: Interactable
## Every enterable vehicle, the station's own ones, towing, Buddy's garage (set by the VehicleWorld extension).
var fleet: VehicleFleet
var life: DistrictLife
var frame: CityFrameRuntime
## Rafi, Meir, Raam, Buddy and Shalom.
var people: WorldPeople
## The bot that plays by itself (--demo, tests), null when nobody asked for it.
var bot: MissionBot = null
var monitor_seat: StationMonitorSeat
var pause_menu: PauseMenu
var prompts: PromptsHud
var radio_hud: RadioHud
var tracker: MissionTracker
var briefing: BriefingCard
var hud: SliceHud
var driving: bool = false
## Extension root nodes, in the order of the list.
var extension_nodes: Array[Node] = []
## True once the world is built and the extensions are bound (world_ready was or is about to be emitted).
var is_ready: bool = false
## True when an extension (the AI's AIWorldLink) boards / unboards the partners on the vehicle signals itself;
## then enter_car / exit_car leave that to it, so nobody is told to board twice.
var partners_boarded_by_extension: bool = false
## False while an overlay (the tablet) has the keys: no pause from Esc, no getting out with E, and the police
## car, when he drives, stands braked (its camera stays). See set_gameplay_input_enabled().
var gameplay_input_enabled: bool = true
## Whether the start put the officer back from a saved world_state.
var restored_from_save: bool = false

var _locations: Dictionary[StringName, Transform3D] = {}
## Places extensions add (landmark spots); they stay when the layout's locations are registered again.
var _extra_locations: Dictionary[StringName, Transform3D] = {}
var _partners: Dictionary[StringName, Node3D] = {}
## Seat he sits on while he is in a vehicle (0 = he drives).
var _seat: int = 0
var _cooldown_s: float = 0.0
var _state_timer_s: float = 0.0
var _fade: ColorRect = null
var _in_station: bool = false
var _quit_when_done: bool = false
var _shot: String = ""
var _shot_out: String = ""
var _shot_frames: int = 0
var _shot_staged: bool = false
var _measure: bool = false
var _measure_frames: int = 0


func _ready() -> void:
	add_to_group(GROUP)
	if settings == null:
		settings = load(SETTINGS_PATH) as GameWorldSettings
	if settings == null:
		settings = GameWorldSettings.new()
	if slice_settings == null:
		slice_settings = SliceSettings.new()
	_read_args()
	if DisplayServer.get_name() == "headless":
		capture_mouse = false
	# New-game resets are done by the new-game screen; "continue" keeps the loaded progress.
	if MissionManager.has_active_mission():
		MissionManager.abandon_mission()
	RadioSystem.reset()
	TimeWeather.set_clock_paused(false)
	city = CityLayout.get_city()
	layout = city.get_layout(settings.district_index)
	_build_roots()
	_build_station()
	_build_player()
	_build_car()
	_build_streamer()
	_build_ui()
	_build_pause_menu()
	_build_people()
	_build_monitor_seat()
	_register_locations()
	_build_frame()
	if with_life:
		_build_life()
	_place_at_start()
	TimeWeather.auto_weather = record_world_state and not _measure and _shot.is_empty()
	SaveSystem.autosave_enabled = enable_autosave and not auto_demo and _shot.is_empty() and not _measure
	if fast:
		Engine.time_scale = FAST_TIME_SCALE
	_load_extensions()
	is_ready = true
	world_ready.emit.call_deferred()
	if auto_demo:
		run_demo.call_deferred()
	elif show_briefing and _shot.is_empty() and not _measure and not restored_from_save \
			and not MissionManager.is_completed(FIRST_MISSION_ID) and MissionManager.pending_resume.is_empty():
		open_briefing()
	_set_mouse_captured(not briefing.visible)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	TimeWeather.auto_weather = false
	SaveSystem.autosave_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _read_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--demo":
			auto_demo = true
		elif arg == "--fast":
			fast = true
		elif arg == "--quit":
			_quit_when_done = true
		elif arg == "--measure":
			_measure = true
		elif arg == "--world_life=0":
			with_life = false
		elif arg.begins_with("--world_shot="):
			_shot = arg.get_slice("=", 1)
		elif arg.begins_with("--world_out="):
			_shot_out = arg.get_slice("=", 1)


# --- Building ----------------------------------------------------------------------------------------------

func _build_roots() -> void:
	world_root = Node3D.new()
	world_root.name = "World"
	add_child(world_root)
	hud_root = Node.new()
	hud_root.name = "Hud"
	add_child(hud_root)
	environment_rig = WorldEnvironmentRig.new()
	environment_rig.name = "EnvironmentRig"
	world_root.add_child(environment_rig)


## The station on its layout lot (lot_station: front centre on Street 4, facing south onto the street).
func _build_station() -> void:
	station = StationBuilding.new()
	station.name = "Station"
	var lot: Dictionary = layout.get_lot(settings.station_lot_id)
	var xf: Transform3D = DistrictGenerator.lot_transform(lot, Vector3.ZERO) if not lot.is_empty() else Transform3D.IDENTITY
	station.transform = xf
	world_root.add_child(station)


func _build_player() -> void:
	player = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as PlayerController
	player.name = "Player"
	player.look = HumanLook.cadet()
	player.capture_mouse = capture_mouse
	world_root.add_child(player)
	player.global_transform = station.get_player_start()
	player.vehicle_enter_requested.connect(_on_vehicle_enter_requested)


## The police car behind the station's garage door, nose toward the yard and Street 3.
func _build_car() -> void:
	car = (load(POLICE_CAR_SCENE_PATH) as PackedScene).instantiate() as PoliceCar
	car.name = "PoliceCar"
	car.add_to_group(POLICE_VEHICLE_GROUP)
	world_root.add_child(car)
	car.global_transform = get_car_park_transform()
	car.set_controlled(false)
	car_door = Interactable.new()
	car_door.name = "Door"
	car_door.kind = Interactable.KIND_ENTER_VEHICLE
	car_door.prompt_key = "SLICE_PROMPT_ENTER_CAR"
	car_door.range_m = settings.car_interact_range_m
	car_door.target = car
	car_door.position = Vector3(0.0, 1.0, 0.0)
	car.add_child(car_door)


## Where the police car stands at a new game (behind the station's garage door).
func get_car_park_transform() -> Transform3D:
	var basis: Basis = station.global_basis * Basis(Vector3.UP, settings.car_park_yaw)
	var origin: Vector3 = station.to_global(settings.car_park_local) + Vector3.UP * CAR_SPAWN_LIFT_M
	return Transform3D(basis, origin)


func _build_streamer() -> void:
	streamer = ChunkStreamer.new()
	streamer.name = "ChunkStreamer"
	streamer.city = city
	streamer.layout = layout
	streamer.target = player
	streamer.use_threads = false
	world_root.add_child(streamer)
	# The chunks around the start load at once (ground, buildings, collision before the first physics step).
	streamer.load_around_now(player.global_position)
	streamer.use_threads = stream_with_threads


func _build_ui() -> void:
	hud = SliceHud.new()
	hud_root.add_child(hud)
	var prompt_layer: CanvasLayer = CanvasLayer.new()
	prompt_layer.name = "Prompts"
	prompt_layer.layer = PROMPTS_LAYER
	hud_root.add_child(prompt_layer)
	prompts = (load(PROMPTS_SCENE_PATH) as PackedScene).instantiate() as PromptsHud
	prompt_layer.add_child(prompts)
	prompts.attach_player(player)
	radio_hud = RadioHud.new()
	hud_root.add_child(radio_hud)
	tracker = MissionTracker.new()
	hud_root.add_child(tracker)
	var card_layer: CanvasLayer = CanvasLayer.new()
	card_layer.name = "BriefingLayer"
	card_layer.layer = BRIEFING_LAYER
	hud_root.add_child(card_layer)
	briefing = BriefingCard.new()
	card_layer.add_child(briefing)
	briefing.visible = false
	briefing.start_requested.connect(_on_briefing_start)
	briefing.closed.connect(_on_briefing_closed)
	briefing.wait_requested.connect(wait_for_mission)
	MissionManager.briefing_requested.connect(_on_briefing_requested)


func _build_pause_menu() -> void:
	pause_menu = (load(PAUSE_MENU_SCENE) as PackedScene).instantiate() as PauseMenu
	pause_menu.handle_pause_action = false
	hud_root.add_child(pause_menu)
	pause_menu.quit_to_menu_requested.connect(leave_to_menu)


func _build_people() -> void:
	# The AI finds the player through his group, before the partners are built.
	ActorFactory.register_player(player)
	people = WorldPeople.new()
	people.name = "People"
	world_root.add_child(people)
	people.setup(self)
	for id: StringName in [WorldPeople.RAFI, WorldPeople.MEIR, WorldPeople.BUDDY, WorldPeople.SHALOM, WorldPeople.RAAM]:
		_partners[id] = people.get_person(id)


func _build_monitor_seat() -> void:
	monitor_seat = StationMonitorSeat.new()
	monitor_seat.name = "MonitorSeat"
	monitor_seat.recapture_mouse = capture_mouse
	add_child(monitor_seat)
	monitor_seat.setup(station, player, hud_root)
	monitor_seat.sat_down.connect(_on_monitor_sat_down)
	monitor_seat.stood_up.connect(_on_monitor_stood_up)


## Water, the opening bridge, the edges of the map, storms; follows the player.
func _build_frame() -> void:
	frame = CityFrameRuntime.new()
	frame.name = "CityFrame"
	frame.rig = environment_rig
	frame.lamp_pool = streamer.lamp_pool
	world_root.add_child(frame)
	frame.set_player(player)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "Fade"
	layer.layer = settings.fade_layer
	hud_root.add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.visible = false
	layer.add_child(_fade)


## Puts the officer back when he (or the car he drives) is in the water - on the quay or the nearest street, after a
## short fade, with nothing shown - or has fallen below settings.fall_reset_y (on foot at the station door, in the car at
## its parking place). Returns true when it moved him.
func check_fall() -> bool:
	var at: Vector3 = get_player_position()
	if is_in_water(at):
		_rescue_from_water(at)
		return true
	if at.y > settings.fall_reset_y:
		return false
	if driving:
		_move_car(get_car_park_transform())
	else:
		var door: Vector3 = get_location(LOC_STATION_DOOR).origin if has_location(LOC_STATION_DOOR) \
				else station.get_player_start().origin
		player.global_position = door + Vector3.UP * SPAWN_LIFT_M
		player.velocity = Vector3.ZERO
	return true


## True when [param p] (a man's feet, a car's middle) is under the surface of the sea or the river.
func is_in_water(p: Vector3) -> bool:
	return WaterSurface.is_water(p) and p.y < CityPlan.WATER_Y - settings.water_depth_m and CityFrameRuntime.tunnel_depth(p) <= 0.0 \
			and p.y > CityPlan.WATER_Y - settings.water_search_m


func _rescue_from_water(at: Vector3) -> void:
	var back: Transform3D = get_dry_place(at, driving)
	if driving:
		_move_car(back)
	else:
		player.global_position = back.origin
		player.velocity = Vector3.ZERO
		player.set_facing_yaw(back.basis.get_euler().y)
	streamer.update_now()
	RadioSystem.say(&"dispatch", "CITY_RADIO_WATER_CAR" if driving else "CITY_RADIO_WATER_MAN")
	rescued_from_water.emit()
	if _fade != null and is_inside_tree():
		_fade.visible = true
		_fade.modulate.a = 1.0
		var tween: Tween = create_tween()
		tween.tween_interval(settings.fade_hold_s)
		tween.tween_property(_fade, "modulate:a", 0.0, settings.fade_out_s)
		tween.tween_callback(func() -> void: _fade.visible = false)


## The nearest place on dry land: for a car the nearest traffic lane, on foot the sidewalk of the nearest street.
func get_dry_place(at: Vector3, for_car: bool) -> Transform3D:
	# From the open water look towards the land first (the nearest road could be the bridge overhead).
	var from: Vector3 = Vector3(maxf(at.x, CityPlan.SHORE_X + 20.0), 0.0, at.z)
	if from.z > CityPlan.RIVER_Z0 and from.z < CityPlan.RIVER_Z1:
		from.z = CityPlan.RIVER_Z0 - 30.0 if from.z < (CityPlan.RIVER_Z0 + CityPlan.RIVER_Z1) * 0.5 else CityPlan.RIVER_Z1 + 30.0
	var lane: Dictionary = CityRoads.nearest_lane(from)
	if lane.is_empty():
		return get_car_park_transform()
	var dir: Vector3 = lane["direction"]
	var spot: Vector3 = lane["point"]
	if for_car:
		return Transform3D(Basis.looking_at(-dir, Vector3.UP), spot + Vector3.UP * CAR_SPAWN_LIFT_M)
	var net: CityRoadNet = CityRoads.get_network()
	var near: Dictionary = CityRoads.nearest_link(spot)
	var road: CityRoadNet.Road = net.links[int(near["link"])].road
	var right: Vector3 = dir.cross(Vector3.UP).normalized()
	var center: Vector3 = near["point"]
	var side: Vector3 = center + right * (road.half + maxf(road.sidewalk * 0.5, 1.0))
	return Transform3D(Basis.looking_at(dir, Vector3.UP), side + Vector3.UP * (SPAWN_LIFT_M + 0.15))


func _move_car(to: Transform3D) -> void:
	car.global_transform = to
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO


func _build_life() -> void:
	life = DistrictLife.new()
	life.name = "Life"
	world_root.add_child(life)
	life.setup(layout, settings, layout.seed + settings.life_seed_offset)
	life.prepare_people(settings.district_index)
	life.set_player(player)
	frame.bridge.traffic = life.traffic


## Lobby start (new game) or the saved place (continue / load after 0.1).
func _place_at_start() -> void:
	restored_from_save = false
	if restore_saved_state and (MissionManager.is_completed(FIRST_MISSION_ID) or not MissionManager.pending_resume.is_empty()):
		var saved: Variant = GameState.get_flag(WORLD_STATE_FLAG, null)
		if saved is Dictionary:
			restored_from_save = apply_world_state(saved)
	if not restored_from_save:
		var start: Transform3D = station.get_player_start()
		player.global_transform = start
		player.set_facing_yaw(start.basis.get_euler().y)
		# First look: Rafi in the lobby, the counter and the dispatch desk behind him.
		player.set_view(start.basis.get_euler().y + START_VIEW_YAW, START_VIEW_PITCH)
		MissionManager.register_player(player)
	_in_station = is_player_in_station()
	district = get_district_at(get_player_position())
	_store_world_state()


# --- Contract API ------------------------------------------------------------------------------------------

## True while the officer, on foot, stands inside the station's footprint.
func is_player_in_station() -> bool:
	if driving or station == null or player == null:
		return false
	var p: Vector3 = player.global_position
	return station.get_footprint_world().has_point(Vector2(p.x, p.z))


## Autosaves when the officer has just walked into the station (SaveSystem allows it in free patrol only).
## Runs with the world-state tick; returns true when he came in since the last check.
func check_station_entry() -> bool:
	var inside: bool = is_player_in_station()
	var entered: bool = inside and not _in_station
	_in_station = inside
	if entered:
		SaveSystem.request_autosave(AUTOSAVE_REASON_STATION)
	return entered


## World position of the officer, or of the car while he drives.
func get_player_position() -> Vector3:
	if driving and car != null:
		return car.global_position
	return player.global_position


## District (CityPlan index) at [param pos]; every point has one (the open parts belong to the Outskirts).
func get_district_at(pos: Vector3) -> int:
	return city.district_at(pos)


## Layout of district [param index] (default: the one the player is in).
func get_district_layout(index: int = -1) -> DistrictLayout:
	return city.get_layout(district if index < 0 else index)


## The vehicle the officer sits in (null on foot).
func get_player_vehicle() -> Node3D:
	return car if driving else null


## Puts a vehicle of [param type] (VehicleCatalog id) into the world; he may get in when [param enterable].
func spawn_vehicle(type: StringName, xform: Transform3D, id: StringName = &"", enterable: bool = true) -> DrivableVehicle:
	return fleet.spawn_vehicle(type, xform, id, enterable) if fleet != null else null


## Lets him get into a vehicle somebody else built (a mission's).
func register_vehicle(vehicle: DrivableVehicle, enterable: bool = true) -> void:
	if fleet != null:
		fleet.register_vehicle(vehicle, enterable)


## He gets into any vehicle: at the wheel, or as a passenger on [param seat] while its driver drives (a RoadDriver).
func enter_vehicle(vehicle: DrivableVehicle, seat: int = 0) -> bool:
	if vehicle == null or driving or _cooldown_s > 0.0:
		return false
	if seat == 0 and (RoadDriver.of(vehicle) != null or not vehicle.spec.player_may_drive):
		return false
	car = vehicle
	_seat = clampi(seat, 0, vehicle.spec.seat_count() - 1)
	var door: Interactable = vehicle.get_node_or_null(^"Door") as Interactable
	if door != null:
		car_door = door
	return enter_car()


## Out of this vehicle and into another at once (loading a save).
func switch_vehicle(vehicle: DrivableVehicle) -> bool:
	_cooldown_s = 0.0
	if driving:
		exit_car()
		_cooldown_s = 0.0
	return enter_vehicle(vehicle)


## A mission location: the layout's (district ids) or the station's rooms; Transform3D.IDENTITY when unknown.
## Station rooms are also reachable as loc_station_room_<room id> (lobby, armory, corridor, ...).
func get_location(id: StringName) -> Transform3D:
	return _locations.get(id, Transform3D.IDENTITY)


## Whether [method get_location] knows [param id].
func has_location(id: StringName) -> bool:
	return _locations.has(id)


## Every location id this world knows (layout + station rooms).
func get_location_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _locations.keys():
		out.append(id)
	out.sort()
	return out


## Spawns an AI suspect (ActorFactory.spawn_suspect: actors/criminals/suspect.tscn) under world_root. Config:
## the SuspectConfig keys (archetype, armed, may_shoot, courage, preferred_flight, home_district, position, yaw,
## items, id ...) and name (node name). Without "position" he stands settings.suspect_default_offset from the
## player. Dispatch's keys: suspect_type (petty / gang_member / armed_soldier) picks the archetype when no
## archetype is given (settings.suspect_type_archetypes); is_child = true spawns a gang kid instead
## (ActorFactory.spawn_gang_kid: a boy, never tackled or cuffed, E = talk). Two keys of the older test suspect
## still work: flee_area_radius without flee_area_center keeps his run round the spot he was put on, and
## may_flee_on_approach = false stops the run when the officer comes close. The suspect reports his arrest,
## escape and search finds to MissionManager himself, by his id (nobody calls connect_arrestable on him).
func spawn_suspect(config: Dictionary) -> Node3D:
	var cfg: Dictionary = config.duplicate()
	var at: Vector3 = get_player_position() + settings.suspect_default_offset
	if cfg.get("position") is Vector3:
		at = cfg["position"]
	if bool(cfg.get("is_child", false)):
		return _spawn_kid(cfg, at)
	cfg["position"] = at + Vector3.UP * SPAWN_LIFT_M
	if not cfg.has("archetype") and cfg.has("suspect_type"):
		var archetype: StringName = settings.archetype_for_suspect_type(StringName(str(cfg["suspect_type"])))
		if archetype != &"":
			cfg["archetype"] = archetype
	if cfg.has("flee_area_radius") and not cfg.has("flee_area_center"):
		cfg["flee_area_center"] = at
	var suspect: Suspect = ActorFactory.spawn_suspect(cfg, world_root)
	if cfg.has("name"):
		suspect.name = str(cfg["name"])
	if cfg.get("may_flee_on_approach", true) == false and suspect.arrestable != null:
		var base: ArrestTuning = suspect.arrestable.tuning if suspect.arrestable.tuning != null else ArrestTuning.get_default()
		var tuning: ArrestTuning = base.duplicate() as ArrestTuning
		tuning.flee_on_approach_chance = 0.0
		suspect.arrestable.tuning = tuning
	return suspect


## A boy for a kid call (is_child): the AI's gang kid, at the config's place, home district = this quarter's.
func _spawn_kid(cfg: Dictionary, at: Vector3) -> Node3D:
	var district: int = int(cfg.get("home_district", settings.district_index))
	var seed_value: int = int(cfg.get("look_seed", 0))
	if seed_value == 0:
		seed_value = settings.kid_default_look_seed
	var kid: KidBrain = ActorFactory.spawn_gang_kid(world_root, at + Vector3.UP * SPAWN_LIFT_M, district,
			get_location(LOC_CLUB).origin if has_location(LOC_CLUB) else at, seed_value)
	if cfg.has("name"):
		kid.name = str(cfg["name"])
	return kid


## A partner by id: rafi, meir, raam, buddy and shalom are the people of WorldPeople; any
## other id (a recruited officer, e.g. officer_3) is an AI partner (ActorFactory.spawn_partner) who appears
## beside the player and follows him. Returns the same node for the same id.
func spawn_partner(id: StringName) -> Node3D:
	if _partners.has(id) and is_instance_valid(_partners[id]):
		return _partners[id]
	var base: Transform3D = car.global_transform if driving else player.global_transform
	var at: Vector3 = base * settings.partner_ride_offset + Vector3.UP * SPAWN_LIFT_M
	var partner: Partner = ActorFactory.spawn_partner(id, world_root, at, base.basis.get_euler().y)
	_partners[id] = partner
	return partner


# --- Locations ---------------------------------------------------------------------------------------------

## Registers every location of all districts (landmark spots included), the station's at the real rooms, with
## MissionManager: a mission can point anywhere in the city, also where no chunk is loaded.
func _register_locations() -> void:
	_locations.clear()
	for id: StringName in city.get_location_ids():
		var loc: Dictionary = city.get_location(id)
		_locations[id] = Transform3D(Basis(Vector3.UP, float(loc.get("yaw", 0.0))), loc.get("position", Vector3.ZERO))
	for id2: StringName in STATION_LOCATIONS.keys():
		_locations[id2] = Transform3D(station.global_basis, station.get_room_point(STATION_LOCATIONS[id2]))
	_locations[LOC_MONITOR_CORNER] = Transform3D(station.global_basis, station.to_global(StationBuilding.MONITOR_CHAIR_POS))
	for room: StringName in StationBuilding.get_room_ids():
		_locations[StringName(LOC_STATION_PREFIX + String(room))] = Transform3D(station.global_basis, station.get_room_point(room))
	_locations.merge(_extra_locations)
	for id3: StringName in _locations.keys():
		MissionManager.register_location_position(id3, _locations[id3].origin)


## A place of an extension (LandmarkManager: every spot of every landmark), known to missions like the layout's.
func add_location(id: StringName, xform: Transform3D) -> void:
	_extra_locations[id] = xform
	_locations[id] = xform
	MissionManager.register_location_position(id, xform.origin)


# --- Extensions --------------------------------------------------------------------------------------------

func _load_extensions() -> void:
	var list: GameWorldExtensions = extensions
	if list == null:
		list = load(EXTENSIONS_PATH) as GameWorldExtensions
	if list == null:
		return
	for path: String in list.scenes:
		if path.is_empty() or not ResourceLoader.exists(path):
			push_warning("GameWorld: extension scene %s not found, skipped" % path)
			continue
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			push_warning("GameWorld: extension %s is not a scene, skipped" % path)
			continue
		var node: Node = packed.instantiate()
		add_child(node)
		extension_nodes.append(node)
		if node is AIWorldLink:
			partners_boarded_by_extension = true
		if node.has_method(&"bind_world"):
			node.call(&"bind_world", self)


# --- Briefing / UI -----------------------------------------------------------------------------------------

func _on_briefing_requested(mission_id: StringName) -> void:
	if not MissionManager.has_active_mission():
		open_briefing(mission_id)


## Shows the briefing card of a mission (the officer waits while it is open).
func open_briefing(mission_id: StringName = FIRST_MISSION_ID) -> void:
	briefing.show_mission(MissionManager.load_mission(mission_id))
	player.input_enabled = false
	_set_mouse_captured(false)


## "Start": the briefing card starts only what may start now (hours, rank, rest: it shows the reason itself).
func _on_briefing_start(mission_id: StringName) -> void:
	_after_briefing()
	MissionManager.start_mission(mission_id)


## "Wait at the station until ...": a dark moment, the clock runs, the officer is in the station and it starts.
func wait_for_mission(mission_id: StringName) -> void:
	var stage: MissionStage = get_tree().get_first_node_in_group(MissionStage.GROUP) as MissionStage
	var pass_time: Callable = func() -> void:
		force_exit_car()
		if not is_player_in_station():
			player.global_transform = station.get_player_start()
			streamer.update_now()
			people.gather(player.global_position)
		MissionManager.wait_until_open(mission_id)
		_after_briefing()
		MissionManager.start_mission(mission_id)
	if stage != null:
		stage.hud.fade(pass_time)
	else:
		pass_time.call()


func _on_briefing_closed(_mission_id: StringName) -> void:
	_after_briefing()


func _after_briefing() -> void:
	if not driving:
		player.input_enabled = true
	_set_mouse_captured(true)


func _set_mouse_captured(captured: bool) -> void:
	if not capture_mouse:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _on_monitor_sat_down() -> void:
	radio_hud.set_process_unhandled_input(false)


func _on_monitor_stood_up() -> void:
	radio_hud.set_process_unhandled_input(true)


# --- Car: enter / exit ---------------------------------------------------------------------------------------

## The officer gets into the police car: he is hidden, the car takes the input, its camera and the streaming;
## the partners who follow him get in too.
func enter_car() -> bool:
	if driving or _cooldown_s > 0.0:
		return false
	driving = true
	if not car.exit_requested.is_connected(_on_car_exit_requested):
		car.exit_requested.connect(_on_car_exit_requested)
	_cooldown_s = settings.enter_exit_cooldown_s
	player.release_takedown()
	player.release_interact()
	player.input_enabled = false
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.collision_layer = 0
	car_door.enabled = false
	car.play_door_sound(true)
	car.passenger = _seat > 0
	car.set_controlled(true)
	car.seat_person(player, VehicleModel.Who.POLICE, false, _seat)
	if not gameplay_input_enabled:
		_apply_car_input_lock()
	if not partners_boarded_by_extension:
		ActorFactory.partners_board(get_tree(), car)
	streamer.target = car
	frame.set_player(car)
	if life != null:
		life.set_player(car)
	MissionManager.register_player(car)
	MissionManager.report_event(&"vehicle_entered", car.get_vehicle_id() if car.vehicle_id != &"" else CAR_ID)
	prompts.show_prompt(&"exit_vehicle", "SLICE_PROMPT_EXIT_CAR")
	_store_world_state()
	player_entered_vehicle.emit(car)
	return true


## The officer steps out on the driver's side and gets his own camera back.
func exit_car() -> bool:
	if not driving or _cooldown_s > 0.0:
		return false
	driving = false
	_cooldown_s = settings.enter_exit_cooldown_s
	car.set_controlled(false)
	car.passenger = false
	car.release_person(player)
	car.play_door_sound(false)
	var out: Vector3 = car.get_exit_position(_seat)
	_seat = 0
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	player.global_position = out
	player.velocity = Vector3.ZERO
	var car_forward: Vector3 = car.global_basis.z
	player.set_facing_yaw(atan2(-car_forward.x, -car_forward.z))
	player.visible = true
	player.input_enabled = not briefing.visible
	player.camera.current = true
	car_door.enabled = true
	if not partners_boarded_by_extension:
		ActorFactory.partners_leave(get_tree())
	streamer.target = player
	frame.set_player(player)
	if life != null:
		life.set_player(player)
	MissionManager.register_player(player)
	prompts.show_prompt(&"", "")
	_store_world_state()
	player_exited_vehicle.emit(car)
	return true


## Out of the car at once, also right after getting in (a checkpoint is put back).
func force_exit_car() -> void:
	_cooldown_s = 0.0
	exit_car()
	_cooldown_s = 0.0


func _on_vehicle_enter_requested(vehicle: Node) -> void:
	if vehicle is DrivableVehicle:
		enter_vehicle(vehicle as DrivableVehicle)


func _on_car_exit_requested() -> void:
	if gameplay_input_enabled:
		exit_car()


## Hook for overlays that take the keys (the tablet calls it on open / close): false = Esc does not pause, E
## does not get him out, and in the car the drive keys are ignored and the car brakes (handbrake on; the car
## keeps its camera). On foot the overlay switches the officer's own input. true = everything back.
func set_gameplay_input_enabled(enabled: bool) -> void:
	gameplay_input_enabled = enabled
	_apply_car_input_lock()


func _apply_car_input_lock() -> void:
	if not driving:
		return
	car.toggles_locked = not gameplay_input_enabled
	if _seat > 0:
		return
	if gameplay_input_enabled:
		# set_controlled(true) gives the keys back to the car (and keeps its camera current).
		car.set_controlled(true)
	else:
		car.set_drive_input(0.0, 1.0, 0.0, true)


# --- Save state ----------------------------------------------------------------------------------------------

## The officer's and the car's state for the save (JSON-safe: numbers, bools, arrays).
func capture_world_state() -> Dictionary:
	var p: Vector3 = car.global_transform * settings.car_exit_offset if driving else player.global_position
	var facing: Vector3 = player.get_facing()
	var c: Vector3 = car.global_position
	return {
		"version": WORLD_STATE_VERSION,
		"player": [p.x, p.y, p.z],
		"yaw": atan2(-facing.x, -facing.z),
		"in_car": driving,
		"car": [c.x, c.y, c.z],
		"car_yaw": car.global_rotation.y,
	}


## Puts the officer and the car where [param state] says (see capture_world_state). Positions outside the
## district are refused. Returns true when the officer was placed.
func apply_world_state(state: Dictionary) -> bool:
	var player_pos: Variant = _vec3_from(state.get("player", null))
	if player_pos == null or not _inside_world(player_pos):
		return false
	var car_pos: Variant = _vec3_from(state.get("car", null))
	if car_pos != null and _inside_world(car_pos):
		var yaw: float = float(state.get("car_yaw", 0.0))
		car.global_transform = Transform3D(Basis(Vector3.UP, yaw), (car_pos as Vector3) + Vector3.UP * CAR_SPAWN_LIFT_M)
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
	var facing_yaw: float = float(state.get("yaw", 0.0))
	player.global_position = (player_pos as Vector3) + Vector3.UP * SPAWN_LIFT_M
	player.velocity = Vector3.ZERO
	player.set_facing_yaw(facing_yaw)
	player.set_view(facing_yaw, RESTORE_VIEW_PITCH)
	MissionManager.register_player(player)
	streamer.target = player
	streamer.load_around_now(player.global_position)
	if bool(state.get("in_car", false)):
		_cooldown_s = 0.0
		enter_car()
		_cooldown_s = 0.0
	else:
		people.gather(player.global_position)
	return true


func _store_world_state() -> void:
	if not record_world_state or player == null or car == null:
		return
	# Written straight into the flags (no flag_changed for a position that changes all the time).
	GameState.flags[WORLD_STATE_FLAG] = capture_world_state()


func _inside_world(p: Vector3) -> bool:
	# Inside the map's real edges, not in the water, at a height that exists there (hills, viaduct, quarry, tunnel).
	if not MapEdge.is_inside(p.x, p.z) or p.x < CityPlan.SHORE_X - settings.world_margin_m or is_in_water(p):
		return false
	var ground: float = CityPlan.ground_height(p.x, p.z)
	return p.y > ground - settings.world_margin_m and p.y < ground + settings.world_margin_m


static func _vec3_from(value: Variant) -> Variant:
	if not (value is Array):
		return null
	var a: Array = value
	if a.size() != 3:
		return null
	for item: Variant in a:
		if not (item is float or item is int):
			return null
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


# --- Frame -------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _cooldown_s > 0.0:
		_cooldown_s -= delta
	if fast and RadioSystem.is_busy():
		RadioSystem.skip_all()
	_state_timer_s -= delta
	if _state_timer_s <= 0.0:
		_state_timer_s = settings.world_state_interval_s
		check_fall()
		_check_district()
		_store_world_state()
		check_station_entry()
	if not _shot.is_empty():
		_shot_tick()
	elif _measure:
		_measure_tick()


func _check_district() -> void:
	var now: int = get_district_at(get_player_position())
	if now != district:
		district = now
		hud.show_district(district)
		district_changed.emit(district)


## Esc / Menu: the first press frees a captured mouse (PlayerController does that), the next one opens the
## pause menu (resume / save / load / settings / back to the main menu). While driving, or with a free mouse,
## one press opens it at once. Not while sitting at the monitor wall (Esc stands up there).
func _input(event: InputEvent) -> void:
	if not gameplay_input_enabled:
		return
	if not event.is_action_pressed(&"pause") or briefing.visible or radio_hud.wheel.is_open:
		return
	if monitor_seat != null and monitor_seat.blocks_pause():
		return
	if pause_menu != null and pause_menu.is_open():
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not driving:
		return
	get_viewport().set_input_as_handled()
	if pause_menu != null:
		pause_menu.open()
	else:
		leave_to_menu()


## Back to the main menu. Inside a mission the game is saved first (the file holds the mission's last checkpoint, so
## "continue" goes on from there); then the mission is left and the radio goes quiet.
func leave_to_menu() -> void:
	_store_world_state()
	if MissionManager.has_active_mission():
		SaveSystem.request_autosave(&"quit_mission")
		MissionManager.abandon_mission()
	RadioSystem.reset()
	get_tree().change_scene_to_file.call_deferred(MAIN_MENU_SCENE_PATH)


## Plays mission 0.1 by itself with the MissionBot (--demo).
func run_demo(mission_id: StringName = FIRST_MISSION_ID) -> void:
	if briefing.visible:
		briefing.visible = false
		_after_briefing()
	bot = MissionBot.new()
	bot.name = "MissionBot"
	add_child(bot)
	bot.finished.connect(func(report: Dictionary) -> void: _on_demo_finished(bool(report["ok"])))
	bot.play(mission_id)


func is_demo_running() -> bool:
	return bot != null and bot.is_playing


func _on_demo_finished(completed: bool) -> void:
	print("GAMEWORLD_DEMO %s %s" % ["COMPLETED" if completed else "FAILED", MissionManager.last_result])
	if _quit_when_done:
		Engine.time_scale = 1.0
		get_tree().quit(0 if completed else 1)


# --- Capture shots (world/test/world_capture.gd) -----------------------------------------------------------

## Eye-level shots for world_capture.gd (draw calls at street level, day and night with rain).
func get_capture_shots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for shot: Dictionary in settings.capture_shots:
		out.append(shot.duplicate())
	return out


## Called by world_capture.gd before a shot: the briefing card is closed so the frame is the street with the HUD.
func apply_capture_shot(_shot_info: Dictionary) -> void:
	if briefing.visible:
		briefing.visible = false
	player.input_enabled = false


# --- Screenshots (--world_shot) ------------------------------------------------------------------------------

func _measure_tick() -> void:
	_measure_frames += 1
	if _measure_frames == MEASURE_FRAMES:
		_print_render_info("start")
		get_tree().quit(0)


func _print_render_info(label: String) -> void:
	var draws: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var objs: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	print("GAMEWORLD_RENDER %s draw_calls=%d primitives=%d objects=%d fps=%.1f cars=%d hour=%.2f rain=%s chunks=%s" % [
		label, draws, prims, objs, Engine.get_frames_per_second(),
		life.traffic.get_car_count() if life != null else 0, TimeWeather.hour, str(TimeWeather.rain_enabled),
		str(streamer.get_loaded_coords())])


func _shot_tick() -> void:
	_shot_frames += 1
	if not _shot_staged:
		_shot_staged = _stage_shot()
		_shot_frames = 0
		return
	if _shot_frames == SHOT_SETTLE_FRAMES:
		_save_shot()
	elif _shot_frames > SHOT_WAIT_FRAMES_MAX:
		get_tree().quit(1)


## Puts the world in the state of a picture: lobby (new-game start), station_front (eye level on the Street 4
## sidewalk), chase (the 0.1 demo, the running thief just ahead), cuff (the 0.1 demo until the cuffing is half
## done), night_rain (22:00, rain, wet street), driving
## (the car on Street 4, the chase camera), hud (on Street 4 during 0.1, tracker and status HUD). Returns true
## when it is ready to settle and capture.
func _stage_shot() -> bool:
	match _shot:
		"lobby":
			_name_for_shots()
			return true
		"station_front":
			_name_for_shots()
			_place_player_for_shot(settings.shot_station_front_pos, settings.shot_station_front_yaw, 0.08)
			return true
		"chase":
			if not is_demo_running():
				_name_for_shots()
				fast = true
				run_demo()
				bot.hold_tackle_m = settings.shot_chase_from_door_m + settings.shot_chase_tackle_margin_m
				return false
			var chase_step: MissionStep = MissionManager.get_current_step()
			var runner: Suspect = bot.get_actor(&"thief") as Suspect
			if chase_step == null or chase_step.step_type != &"chase_foot" or runner == null:
				return false
			if runner.arrestable.state != ArrestableComponent.State.FLEEING:
				return false
			if runner.global_position.distance_to(get_location(&"loc_grocery").origin) < settings.shot_chase_from_door_m:
				return false
			var ahead: Vector3 = runner.global_position - player.global_position
			ahead.y = 0.0
			if ahead.length() > settings.shot_chase_distance_m:
				return false
			fast = false
			# Freeze the moment (frames still render while the picture settles).
			Engine.time_scale = 0.0
			player.set_view(atan2(-ahead.x, -ahead.z), settings.shot_chase_pitch)
			return true
		"cuff":
			if not is_demo_running():
				_name_for_shots()
				fast = true
				run_demo()
				return false
			var step: MissionStep = MissionManager.get_current_step()
			var held: Suspect = bot.get_actor(&"thief") as Suspect
			if step == null or step.step_type != &"arrest" or held == null or player.mode != PlayerController.Mode.CUFFING:
				return false
			if held.arrestable.get_cuff_ratio() < 0.5:
				return false
			bot.stop()
			Engine.time_scale = 0.0
			fast = false
			var to_thief: Vector3 = held.global_position - player.global_position
			player.set_view(atan2(-to_thief.x, -to_thief.z) + 0.9, -0.28)
			player.hold_progressed.emit(held.arrestable.get_cuff_ratio())
			return true
		"night_rain":
			_name_for_shots()
			TimeWeather.set_clock_paused(true)
			TimeWeather.set_night(true)
			TimeWeather.set_rain(true, true)
			TimeWeather.set_wetness_immediate(1.0)
			TimeWeather.push_shader_globals(true)
			_place_player_for_shot(settings.shot_night_pos, settings.shot_night_yaw, 0.02)
			return true
		"driving":
			if not driving:
				_name_for_shots()
				car.global_transform = Transform3D(Basis(Vector3.UP, settings.shot_drive_yaw), settings.shot_drive_pos)
				car.linear_velocity = Vector3.ZERO
				_cooldown_s = 0.0
				enter_car()
				return false
			car.set_drive_input(0.5, 0.0, 0.0, false)
			return car.get_speed_kmh() > settings.shot_drive_kmh
		"hud":
			_name_for_shots()
			if not MissionManager.has_active_mission():
				MissionManager.start_mission(FIRST_MISSION_ID, true)
			_place_player_for_shot(settings.shot_hud_pos, settings.shot_hud_yaw, 0.0)
			return true
	return true


func _place_player_for_shot(pos: Vector3, yaw: float, pitch: float) -> void:
	player.input_enabled = false
	player.global_position = pos + Vector3.UP * SPAWN_LIFT_M
	player.velocity = Vector3.ZERO
	player.set_facing_yaw(yaw)
	player.set_view(yaw, pitch)
	streamer.load_around_now(pos)


func _name_for_shots() -> void:
	if briefing.visible:
		briefing.visible = false
	if GameState.player_name.is_empty():
		var new_game: GDScript = load("res://ui/menus/new_game.gd") as GDScript
		GameState.player_name = str(new_game.call(&"default_first_name"))
		GameState.player_family_name = str(new_game.call(&"default_family_name"))
		hud.refresh()


func _save_shot() -> void:
	_print_render_info(_shot)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(_shot_out)
	print("GAMEWORLD_SHOT %s %d" % [_shot_out, error])
	Engine.time_scale = 1.0
	get_tree().quit(0)

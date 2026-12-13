extends Node3D
## Demo and screenshot scene for the tablet and the map, over the real South Quarter streets (chunks
## loaded by the ChunkStreamer, the default "normal" graphics level, a street-level camera behind the
## player at the station door, looking west along Street 4). The world is TabletFakeWorld (the GameWorld contract), the game state is a
## plausible stage-1 save: chapter 1, rank 4, missions 0.1-0.4 done, four cameras of the monitor corner.
## User args (after --): --tab=<id> opens the tablet on that tab, --active starts mission 1.1,
## --drive=<kmh> puts the player in the car at that speed, --open-tablet=0 shows only the HUD minimap,
## --late is a later save (rank 12, camera room bought) for the open cameras tab, --zoom=<factor> zooms the
## map tab out (or in) around the middle of the city,
## --out=<png> saves a screenshot after --frames=<n> frames and quits (the tablet opens on frame 8).

const DEFAULT_FRAMES: int = 45
const CAMERA_BACK: Vector3 = Vector3(7.0, 2.4, 4.0)
const CAMERA_LOOK: Vector3 = Vector3(-40.0, 1.2, 6.0)
const PLAYER_YAW: float = PI * 0.5
const DEMO_XP: int = 5350
const DEMO_STATION_FUNDS: int = 12400
const DEMO_PERSONAL_FUNDS: int = 3150
const DEMO_CRIME: float = 62.0
const DEMO_TRUST_GAIN: float = 14.0
const DEMO_HOUR: float = 16.5
const DEMO_ROOM: StringName = &"armory"
const DEMO_CAMERAS: Array[StringName] = [&"south_station_entrance", &"south_grocery_corner", &"south_basketball_court",
	&"south_street_9"]
const DEMO_BROKEN_CAMERA: StringName = &"south_street_9"
const DEMO_DISPATCH_AT: Vector3 = Vector3(1702.0, 0.0, 1955.0)
const DEMO_UNIT_AT: Vector3 = Vector3(1450.0, 0.0, 1873.0)
const DEMO_WAYPOINT_LOT: StringName = &"lot_warehouse_st9"
const RADIO_TICK_S: float = 6.0
const LATE_RANK: int = 12
const LATE_FUNDS: int = 40000
const RADIO_TICKS: int = 24
## The tablet opens this many frames in, after the long first frame that loads the chunks.
const OPEN_AFTER_FRAMES: int = 8
## After the screenshot, wait at most this many frames for chunk loads in flight before quitting.
const QUIT_WAIT_FRAMES: int = 600
## --zoom waits this many frames after opening, until the map tab has its size.
const ZOOM_AFTER_OPEN_FRAMES: int = 2

var world: TabletFakeWorld = null
var tablet: Tablet = null
var city_map: CityMap = null
var cam: Camera3D = null
var streamer: ChunkStreamer = null

var _args: Dictionary = {}
var _frames_left: int = DEFAULT_FRAMES
var _frames_done: int = 0


func _ready() -> void:
	_args = _parse_args()
	_frames_left = int(_args.get("frames", str(DEFAULT_FRAMES)))
	_setup_game_state()
	var env_rig: WorldEnvironmentRig = WorldEnvironmentRig.new()
	add_child(env_rig)
	world = TabletFakeWorld.new()
	add_child(world)
	(world.player as TabletFakeWorld.FakePlayer).model.rotation.y = PLAYER_YAW
	cam = Camera3D.new()
	cam.far = 600.0
	cam.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	add_child(cam)
	var p: Vector3 = world.get_player_position()
	cam.position = p + CAMERA_BACK
	cam.look_at(p + CAMERA_LOOK, Vector3.UP)
	cam.current = true
	streamer = ChunkStreamer.new()
	streamer.target = cam
	streamer.use_threads = false
	add_child(streamer)
	streamer.load_all_now()
	tablet = (load("res://ui/tablet/tablet.tscn") as PackedScene).instantiate() as Tablet
	add_child(tablet)
	tablet.bind_world(world)
	city_map = (load("res://ui/map/city_map.tscn") as PackedScene).instantiate() as CityMap
	add_child(city_map)
	city_map.bind_world(world)
	if _args.has("drive"):
		world.set_driving(true, float(_args["drive"]))
	_setup_markers()
	if _args.has("late"):
		# A later save for the open cameras tab: rank 12 and the camera room bought.
		RankSystem.add_xp(&"debug", RankSystem.get_xp_required(LATE_RANK) - RankSystem.xp)
		EconomySystem.station_funds += LATE_FUNDS
		EconomySystem.purchase(TabletModel.CAMERA_ROOM_ITEM)
	if _args.has("active"):
		MissionManager.start_mission(&"m_1_1", true)
	_fill_radio_log()


func _process(_delta: float) -> void:
	_frames_done += 1
	if _frames_done == OPEN_AFTER_FRAMES and str(_args.get("open-tablet", "1")) != "0":
		tablet.open(StringName(str(_args.get("tab", "map"))))
	if _frames_done == OPEN_AFTER_FRAMES + ZOOM_AFTER_OPEN_FRAMES and _args.has("zoom"):
		_zoom_map(float(_args["zoom"]))
	if not _args.has("out"):
		return
	_frames_left -= 1
	if _frames_left == 0:
		var image: Image = get_viewport().get_texture().get_image()
		var path: String = str(_args["out"])
		var error: Error = image.save_png(path)
		print("tablet_demo: saved %s (%s)" % [path, error_string(error)])
	# Quit once the streamer has no chunk load in flight (a load cut off at exit leaks its resources).
	if _frames_left <= 0 and (streamer == null or streamer.pending.is_empty() or _frames_left < -QUIT_WAIT_FRAMES):
		get_tree().quit()


func _setup_game_state() -> void:
	GameState.chapter = 1
	TimeWeather.set_hour(DEMO_HOUR)
	RankSystem.add_xp(&"debug", DEMO_XP)
	EconomySystem.station_funds = DEMO_STATION_FUNDS
	EconomySystem.personal_funds = DEMO_PERSONAL_FUNDS
	MissionManager.apply_save_state({
		"completed": ["m_0_1", "m_0_2", "m_0_3", "m_0_4"],
		"available": ["m_1_1", "m_1_2", "m_1_3"],
		"best_grades": {"m_0_1": "very_good", "m_0_2": "excellent", "m_0_3": "good", "m_0_4": "very_good"},
	})
	# Items handed out for free (zip ties in 0.1, the baton after 0.3...) are taken, as in a real save.
	for price_table: PriceTable in EconomySystem.price_tables:
		for item: ShopItemData in price_table.items:
			if item.given and EconomySystem.can_purchase(item.item_id):
				EconomySystem.purchase(item.item_id)
	# The armory is the first room a station buys (equipment needs it); the funds above are what is left.
	EconomySystem.station_funds += EconomySystem.get_price(DEMO_ROOM)
	EconomySystem.purchase(DEMO_ROOM)
	CrimeSystem.set_crime(0, DEMO_CRIME)
	CrimeSystem.change_trust(0, DEMO_TRUST_GAIN)
	for camera_id: StringName in DEMO_CAMERAS:
		CameraSystem.install_camera(camera_id, true)
	CameraSystem.break_camera(DEMO_BROKEN_CAMERA)


func _setup_markers() -> void:
	MapMarkers.add_marker(&"demo_dispatch", MapMarkers.KIND_DISPATCH, DEMO_DISPATCH_AT)
	MapMarkers.add_marker(&"demo_unit_11", MapMarkers.KIND_UNIT, DEMO_UNIT_AT, "11")
	var lot: Dictionary = world.layout.get_lot(DEMO_WAYPOINT_LOT)
	if not lot.is_empty():
		var center: Vector2 = (lot["rect"] as Rect2).get_center()
		MapMarkers.set_waypoint(Vector3(center.x, 0.0, center.y))


func _fill_radio_log() -> void:
	var player_sign: String = tr("RADIO_CALLSIGN_NESHER_1")
	RadioSystem.say(&"dispatch", "RADIO_ACK_PLATE_CHECK", RadioSystem.PRIORITY_NORMAL, {"player": player_sign})
	RadioSystem.say(&"rafi", "RADIO_ACK_ONWAY", RadioSystem.PRIORITY_NORMAL, {"player": player_sign})
	RadioSystem.say(&"meir", "RADIO_ACK_GUARDING")
	RadioSystem.say(&"dispatch", "RADIO_ACK_BACKUP_SENT")
	RadioSystem.say(&"rafi", "RADIO_ACK_THANKS")
	for i: int in RADIO_TICKS:
		RadioSystem.tick(RADIO_TICK_S)


## Map tab zoomed by [param factor] around the middle of the city (--zoom=0.1 shows the whole city).
func _zoom_map(factor: float) -> void:
	var map_tab: TabMap = tablet.get_tab(&"map") as TabMap
	if map_tab == null or map_tab.view == null or map_tab.view.painter == null:
		return
	map_tab.view.projection.center = map_tab.view.painter.data.city_bounds.get_center()
	map_tab.view.zoom_by(factor)


func _parse_args() -> Dictionary:
	var result: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var parts: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		result[parts[0]] = parts[1] if parts.size() > 1 else "1"
	return result

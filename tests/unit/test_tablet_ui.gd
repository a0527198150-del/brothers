extends TestCase
## Tablet and maps as scenes on a fake GameWorld: opening slows the game and takes the officer's input,
## closing gives everything back; a fast car and another open screen refuse opening; every tab builds with
## translated Hebrew text; the cameras tab stays locked until the camera room; map markers follow the game
## state; the waypoint clears on arrival; M opens the tablet on its map tab (or the full map when there is
## no tablet); the minimap follows the officer and zooms out with speed; the map zooms out only until the
## whole city fills it; camera markers only where the map knows the point.

const TABLET_SCENE: String = "res://ui/tablet/tablet.tscn"
const MAP_SCENE: String = "res://ui/map/city_map.tscn"
const FAST_KMH: float = 45.0
const SLOW_KMH: float = 12.0
const SLOW_GAME_SCALE: float = 0.1
const NEAR_M: float = 5.0
const FAR_M: float = 400.0
const REFRESH_WAIT_S: float = 0.7
const EPSILON: float = 0.001
const BUSY_SCREEN: StringName = &"pause_menu"
const CAMERA_ROOM_RANK: int = 12
const CAMERA_ROOM_FUNDS: int = 40000
const TABS_RANK: int = 4
const FIRST_STORY_MISSION: StringName = &"m_1_1"
const FIRST_STORY_START: StringName = &"loc_garage_st11"
const CHAPTER_0_MISSIONS: Array[StringName] = [&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4"]
const SOUTH_QUARTER: int = 0
const OLD_MARKET: int = 1
const MAP_VIEW_SIZE: Vector2 = Vector2(960.0, 445.0)
const ZOOM_OUT_STEPS: int = 40
## Raw keys of this area that must never reach the screen untranslated.
const RAW_KEY_PREFIXES: Array[String] = ["TABLET_", "MAP_"]

var _missions_were_processing: bool = true


func before_each() -> void:
	_reset_state()
	_missions_were_processing = MissionManager.is_processing()
	MissionManager.set_process(false)


func after_each() -> void:
	_reset_state()
	MissionManager.set_process(_missions_were_processing)
	Engine.time_scale = 1.0
	while UIManager.get_top_screen() == Tablet.SCREEN_NAME or UIManager.get_top_screen() == BUSY_SCREEN:
		UIManager.pop_screen()


func _reset_state() -> void:
	RankSystem.reset_state()
	EconomySystem.reset_state()
	CrimeSystem.reset_state()
	CameraSystem.reset_state()
	MissionManager.reset()
	RadioSystem.reset()
	GameState.chapter = 0
	OfficerForce.shared().reset_state()
	MapMarkers.reset_shared()


func _set_rank(rank_number: int) -> void:
	RankSystem.add_xp(&"debug", RankSystem.get_xp_required(rank_number) - RankSystem.xp)


func _make_world() -> TabletFakeWorld:
	var world: TabletFakeWorld = TabletFakeWorld.new()
	add_child(world)
	return world


func _make_tablet(world: TabletFakeWorld) -> Tablet:
	var tablet: Tablet = (load(TABLET_SCENE) as PackedScene).instantiate() as Tablet
	add_child(tablet)
	tablet.bind_world(world)
	return tablet


func _make_map(world: TabletFakeWorld) -> CityMap:
	var city_map: CityMap = (load(MAP_SCENE) as PackedScene).instantiate() as CityMap
	add_child(city_map)
	city_map.bind_world(world)
	return city_map


func _free_all(nodes: Array[Node]) -> void:
	for node: Node in nodes:
		node.queue_free()
	await get_tree().process_frame


func _player_input(world: TabletFakeWorld) -> bool:
	return bool(world.player.get("input_enabled"))


## Texts of every Label and Button under [param root].
func _texts_under(root: Node) -> Array[String]:
	var texts: Array[String] = []
	for node: Node in root.find_children("*", "Label", true, false):
		texts.append((node as Label).text)
	for node: Node in root.find_children("*", "Button", true, false):
		texts.append((node as Button).text)
	return texts


func _has_text(texts: Array[String], wanted: String) -> bool:
	for text: String in texts:
		if text.contains(wanted):
			return true
	return false


func _first_district(open: bool) -> int:
	for d: int in Constants.DISTRICT_COUNT:
		if TabletModel.is_district_open(d) == open:
			return d
	return -1


func test_open_slows_game_and_close_gives_everything_back() -> void:
	var world: TabletFakeWorld = _make_world()
	var tablet: Tablet = _make_tablet(world)
	await get_tree().process_frame
	var mouse_before: Input.MouseMode = Input.mouse_mode
	assert_false(tablet.is_open, "starts closed")
	assert_true(tablet.open(TabletModel.TAB_RANK), "opens on foot")
	assert_true(tablet.is_open, "open")
	assert_eq(tablet.current_tab, TabletModel.TAB_RANK, "on the asked tab")
	assert_near(Engine.time_scale, tablet.settings.open_time_scale, EPSILON, "game slowed")
	assert_false(_player_input(world), "officer input off")
	assert_false(world.gameplay_input_enabled, "world hook told")
	assert_eq(UIManager.get_top_screen(), Tablet.SCREEN_NAME, "screen pushed")
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "mouse free")
	tablet.close()
	assert_false(tablet.is_open, "closed")
	assert_near(Engine.time_scale, 1.0, EPSILON, "speed back")
	assert_true(_player_input(world), "officer input back")
	assert_true(world.gameplay_input_enabled, "world hook back")
	assert_true(UIManager.get_top_screen() != Tablet.SCREEN_NAME, "screen popped")
	assert_eq(Input.mouse_mode, mouse_before, "mouse mode back")
	# A game that already runs slower keeps its own speed and gets it back.
	Engine.time_scale = SLOW_GAME_SCALE
	assert_true(tablet.open(), "opens again")
	assert_near(Engine.time_scale, SLOW_GAME_SCALE, EPSILON, "never faster than before")
	tablet.close()
	assert_near(Engine.time_scale, SLOW_GAME_SCALE, EPSILON, "slow speed restored")
	Engine.time_scale = 1.0
	# Input that was already off (a cut scene) stays off after closing.
	world.player.set("input_enabled", false)
	tablet.toggle()
	assert_true(tablet.is_open, "toggle opens")
	tablet.toggle()
	assert_false(tablet.is_open, "toggle closes")
	assert_false(_player_input(world), "input left as it was")
	await _free_all([tablet, world])


func test_fast_car_refuses_opening() -> void:
	var world: TabletFakeWorld = _make_world()
	var tablet: Tablet = _make_tablet(world)
	await get_tree().process_frame
	var reasons: Array[StringName] = []
	tablet.opening_refused.connect(func(reason: StringName) -> void: reasons.append(reason))
	world.set_driving(true, FAST_KMH)
	assert_false(tablet.open(), "too fast")
	assert_false(tablet.is_open, "stays closed")
	assert_eq(reasons.size(), 1, "one refusal")
	if reasons.size() == 1:
		assert_eq(reasons[0], Tablet.REFUSED_SPEED, "refused for speed")
	assert_near(Engine.time_scale, 1.0, EPSILON, "game speed untouched")
	assert_true(_player_input(world), "input untouched")
	world.set_driving(true, -FAST_KMH)
	assert_false(tablet.open(), "reversing fast counts too")
	world.set_driving(true, tablet.settings.speed_lock_kmh)
	assert_true(tablet.open(), "at the limit it opens")
	tablet.close()
	world.set_driving(true, SLOW_KMH)
	assert_true(tablet.open(), "slow car opens")
	tablet.close()
	world.set_driving(false)
	assert_true(tablet.open(), "on foot opens")
	tablet.close()
	# The plan's narrower rule (only the cameras tab locks) is one setting away.
	var cameras_only: TabletSettings = tablet.settings.duplicate() as TabletSettings
	cameras_only.speed_lock_scope = TabletSpeedLock.SCOPE_CAMERAS
	tablet.settings = cameras_only
	tablet.context.settings = cameras_only
	world.set_driving(true, FAST_KMH)
	assert_true(tablet.open(), "cameras-only scope opens at speed")
	tablet.close()
	await _free_all([tablet, world])


func test_open_refused_while_another_screen_is_up() -> void:
	var world: TabletFakeWorld = _make_world()
	var tablet: Tablet = _make_tablet(world)
	await get_tree().process_frame
	var reasons: Array[StringName] = []
	tablet.opening_refused.connect(func(reason: StringName) -> void: reasons.append(reason))
	UIManager.push_screen(BUSY_SCREEN)
	assert_false(tablet.open(), "another screen is open")
	assert_eq(reasons.size(), 1, "one refusal")
	if reasons.size() == 1:
		assert_eq(reasons[0], Tablet.REFUSED_BUSY, "refused as busy")
	UIManager.pop_screen()
	assert_true(tablet.open(), "opens once the screen closed")
	tablet.close()
	# The world can block it too (sitting at the monitor wall).
	world.ui_blocked = true
	assert_false(tablet.open(), "world says no")
	assert_eq(reasons.size(), 2, "second refusal")
	if reasons.size() == 2:
		assert_eq(reasons[1], Tablet.REFUSED_BUSY, "refused as busy")
	world.ui_blocked = false
	assert_true(tablet.open(), "opens when the world allows")
	tablet.close()
	await _free_all([tablet, world])


func test_every_tab_builds_with_translated_text() -> void:
	_set_rank(TABS_RANK)
	var world: TabletFakeWorld = _make_world()
	var tablet: Tablet = _make_tablet(world)
	await get_tree().process_frame
	assert_true(tablet.open(TabletModel.TAB_MAP), "opens")
	for tab_id: StringName in TabletModel.TAB_IDS:
		tablet.show_tab(tab_id)
		await get_tree().process_frame
		var tab: TabletTab = tablet.get_tab(tab_id)
		if not assert_not_null(tab, "tab %s built" % tab_id):
			continue
		assert_true(tab.visible, "tab %s shown" % tab_id)
		assert_eq(tablet.current_tab, tab_id, "current tab %s" % tab_id)
		var texts: Array[String] = _texts_under(tab)
		assert_true(texts.size() > 0, "tab %s has text" % tab_id)
		var hebrew: bool = false
		for text: String in texts:
			hebrew = hebrew or TestCase.has_hebrew_letter(text)
			for prefix: String in RAW_KEY_PREFIXES:
				assert_false(text.contains(prefix), "tab %s shows a raw key: %s" % [tab_id, text])
		assert_true(hebrew, "tab %s speaks Hebrew" % tab_id)
	var shown: int = 0
	for tab_id: StringName in TabletModel.TAB_IDS:
		if tablet.get_tab(tab_id) != null and tablet.get_tab(tab_id).visible:
			shown += 1
	assert_eq(shown, 1, "one tab at a time")
	var last: StringName = TabletModel.TAB_IDS[TabletModel.TAB_IDS.size() - 1]
	tablet.show_tab(last)
	tablet.cycle_tab(1)
	assert_eq(tablet.current_tab, TabletModel.TAB_IDS[0], "next after the last wraps to the first")
	tablet.cycle_tab(-1)
	assert_eq(tablet.current_tab, last, "previous before the first wraps to the last")
	tablet.close()
	await _free_all([tablet, world])


func test_cameras_tab_stays_locked_until_the_camera_room() -> void:
	var world: TabletFakeWorld = _make_world()
	var tablet: Tablet = _make_tablet(world)
	await get_tree().process_frame
	assert_true(tablet.open(TabletModel.TAB_CAMERAS), "opens")
	await get_tree().process_frame
	var texts: Array[String] = _texts_under(tablet.get_tab(TabletModel.TAB_CAMERAS))
	assert_true(_has_text(texts, tr("TABLET_CAMERAS_LOCKED_TITLE")), "locked explanation")
	assert_false(_has_text(texts, tr("TABLET_CAMERAS_STATE_FREE")), "no camera list yet")
	tablet.close()
	_set_rank(CAMERA_ROOM_RANK)
	EconomySystem.station_funds += CAMERA_ROOM_FUNDS
	assert_true(EconomySystem.purchase(TabletModel.CAMERA_ROOM_ITEM), "camera room bought")
	assert_false(CameraSystem.has_camera_room(), "the builders need a day")
	StationOps.rooms.tick(INF)
	assert_true(CameraSystem.has_camera_room(), "room built")
	assert_true(tablet.open(TabletModel.TAB_CAMERAS), "opens again")
	await get_tree().process_frame
	texts = _texts_under(tablet.get_tab(TabletModel.TAB_CAMERAS))
	assert_false(_has_text(texts, tr("TABLET_CAMERAS_LOCKED_TITLE")), "unlocked")
	assert_true(_has_text(texts, tr("TABLET_CAMERAS_STATE_FREE")), "camera points listed")
	tablet.close()
	await _free_all([tablet, world])


func test_map_markers_follow_the_game_state() -> void:
	var world: TabletFakeWorld = _make_world()
	var city_map: CityMap = _make_map(world)
	await get_tree().process_frame
	var markers: MapMarkers = MapMarkers.shared()
	var station: Dictionary = markers.get_entry(CityMap.STATION_MARKER_ID)
	assert_false(station.is_empty(), "station marked")
	assert_eq(station.get("kind", &""), MapMarkers.KIND_STATION, "station icon")
	# Cameras of the open district: a free point, then working, then broken.
	var open_district: int = _first_district(true)
	var camera_id: StringName = CameraSystem.get_district_point_ids(open_district)[0]
	var camera_marker: StringName = StringName(CityMap.CAMERA_PREFIX + String(camera_id))
	assert_eq(markers.get_entry(camera_marker).get("kind", &""), MapMarkers.KIND_CAMERA_FREE, "free point")
	assert_true(CameraSystem.install_camera(camera_id, true), "installed")
	city_map.refresh_markers()
	assert_eq(markers.get_entry(camera_marker).get("kind", &""), MapMarkers.KIND_CAMERA, "working camera")
	assert_true(CameraSystem.break_camera(camera_id), "broken")
	city_map.refresh_markers()
	assert_eq(markers.get_entry(camera_marker).get("kind", &""), MapMarkers.KIND_CAMERA_BROKEN, "broken camera")
	var closed_district: int = _first_district(false)
	if closed_district >= 0:
		var closed_camera: StringName = CameraSystem.get_district_point_ids(closed_district)[0]
		assert_false(markers.has(StringName(CityMap.CAMERA_PREFIX + String(closed_camera))), "closed district: none")
	# An open story mission shows a star where the player gets it (MissionOffers writes these points: Rafi, the board, a
	# resident); a running one shows only its objective (MissionStage writes that point). The same with the real world:
	# test_gameworld_scene::test_map_shows_the_next_mission_and_its_objective.
	MissionManager.apply_save_state({"completed": CHAPTER_0_MISSIONS, "available": [FIRST_STORY_MISSION],
		"best_grades": {}})
	var start: Vector3 = world.get_location(FIRST_STORY_START).origin
	MissionManager.offer_positions[FIRST_STORY_MISSION] = start
	city_map.refresh_markers()
	var star_id: StringName = StringName(CityMap.AVAILABLE_PREFIX + String(FIRST_STORY_MISSION))
	var star: Dictionary = markers.get_entry(star_id)
	assert_false(star.is_empty(), "start star")
	assert_eq(star.get("kind", &""), MapMarkers.KIND_STORY, "story icon")
	assert_near((star.get("position", Vector3.ZERO) as Vector3).distance_to(start), 0.0, EPSILON, "where it is offered")
	assert_true(MissionManager.start_mission(FIRST_STORY_MISSION, true), "mission started")
	MissionManager.set_objective_position(start)
	city_map.refresh_markers()
	assert_true(markers.has(CityMap.OBJECTIVE_MARKER_ID), "objective marked")
	assert_false(markers.has(star_id), "start star gone while a mission runs")
	MissionManager.abandon_mission()
	city_map.refresh_markers()
	assert_false(markers.has(CityMap.OBJECTIVE_MARKER_ID), "objective cleared")
	MissionManager.offer_positions.clear()
	await _free_all([city_map, world])


func test_waypoint_clears_on_arrival() -> void:
	var world: TabletFakeWorld = _make_world()
	var here: Vector3 = world.get_player_position()
	MapMarkers.set_waypoint(here + Vector3(NEAR_M, 0.0, 0.0))
	var city_map: CityMap = _make_map(world)
	var reached: Array[Vector3] = []
	city_map.waypoint_reached.connect(func(at: Vector3) -> void: reached.append(at))
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(MapMarkers.has_waypoint(), "cleared on arrival")
	assert_eq(reached.size(), 1, "signalled once")
	MapMarkers.set_waypoint(here + Vector3(FAR_M, 0.0, 0.0))
	await get_tree().create_timer(REFRESH_WAIT_S).timeout
	assert_true(MapMarkers.has_waypoint(), "a far waypoint stays")
	assert_eq(reached.size(), 1, "no second signal")
	await _free_all([city_map, world])


func test_m_opens_the_tablet_map_or_the_full_map() -> void:
	var world: TabletFakeWorld = _make_world()
	var city_map: CityMap = _make_map(world)
	await get_tree().process_frame
	city_map.open_map()
	assert_true(city_map.full_map_open, "no tablet: the full map")
	assert_false(_player_input(world), "officer input off on the full map")
	city_map.open_map()
	assert_false(city_map.full_map_open, "second press closes")
	assert_true(_player_input(world), "officer input back")
	world.ui_blocked = true
	city_map.open_map()
	assert_false(city_map.full_map_open, "not over the monitor wall")
	world.ui_blocked = false
	var tablet: Tablet = _make_tablet(world)
	await get_tree().process_frame
	city_map.open_map()
	assert_true(tablet.is_open, "with a tablet: the tablet")
	assert_eq(tablet.current_tab, TabletModel.TAB_MAP, "on the map tab")
	assert_false(city_map.full_map_open, "no second map")
	tablet.close()
	await _free_all([tablet, city_map, world])


func test_minimap_follows_the_officer_and_zooms_out_with_speed() -> void:
	var world: TabletFakeWorld = _make_world()
	var city_map: CityMap = _make_map(world)
	await get_tree().process_frame
	assert_not_null(city_map.minimap, "minimap built")
	city_map.minimap.refresh_now()
	var projection: MapProjection = city_map.minimap.projection
	assert_near(projection.pixels_per_meter, city_map.settings.minimap_near_ppm, EPSILON, "on foot: close up")
	var here: Vector3 = world.get_player_position()
	assert_near(projection.center.distance_to(Vector2(here.x, here.z)), 0.0, EPSILON, "centred on the officer")
	world.set_driving(true, city_map.settings.minimap_full_speed_kmh)
	city_map.minimap.refresh_now()
	assert_near(projection.pixels_per_meter, city_map.settings.minimap_far_ppm, EPSILON, "full speed: far out")
	await _free_all([city_map, world])


func test_map_zoom_stops_at_the_whole_city() -> void:
	var settings: MapSettings = load("res://ui/map/data/map_settings.tres") as MapSettings
	var data: CityMapData = CityMapData.from_city()
	var view: CityMapView = CityMapView.new()
	add_child(view)
	view.size = MAP_VIEW_SIZE
	view.setup(CityMapPainter.new(data, settings), settings, MapWorldProbe.new(null))
	var fit: float = MapProjection.fit_pixels_per_meter(data.map_bounds, MAP_VIEW_SIZE)
	assert_near(view.get_min_zoom(), maxf(fit, settings.min_pixels_per_meter), EPSILON * 0.01,
		"farthest zoom = the whole map in the view")
	for i: int in ZOOM_OUT_STEPS:
		view.zoom_by(0.5)
	assert_near(view.projection.pixels_per_meter, view.get_min_zoom(), EPSILON * 0.01, "zooming out stops there")
	assert_true(view.projection.pixels_per_meter >= settings.min_pixels_per_meter, "never below the floor")
	view.zoom_by(1000.0)
	assert_near(view.projection.pixels_per_meter, settings.max_pixels_per_meter, EPSILON, "closest zoom")
	await _free_all([view])


func test_camera_markers_only_where_the_map_knows_the_point() -> void:
	GameState.chapter = maxi(CrimeSystem.get_district_data(SOUTH_QUARTER).opens_in_chapter,
		CrimeSystem.get_district_data(OLD_MARKET).opens_in_chapter)
	var world: TabletFakeWorld = _make_world()
	var city_map: CityMap = _make_map(world)
	await get_tree().process_frame
	var data: CityMapData = city_map.map_data
	# South Quarter, no chunk loaded: the point comes from the street layout, inside the district.
	var south_camera: StringName = CameraSystem.get_district_point_ids(SOUTH_QUARTER)[0]
	CameraSystem.clear_point_transform(south_camera)
	city_map.refresh_markers()
	var south_marker: Dictionary = MapMarkers.shared().get_entry(StringName(CityMap.CAMERA_PREFIX + String(south_camera)))
	assert_false(south_marker.is_empty(), "south camera marked without a loaded chunk")
	var at: Vector3 = south_marker.get("position", Vector3.ZERO) as Vector3
	assert_eq(data.district_at(Vector2(at.x, at.z)), SOUTH_QUARTER, "at its layout point in the South Quarter")
	# A loaded chunk registers the real pose: the marker follows it.
	var registered: Vector3 = at + Vector3(4.0, 0.0, 3.0)
	CameraSystem.set_point_transform(south_camera, Transform3D(Basis.IDENTITY, registered))
	city_map.refresh_markers()
	var moved: Dictionary = MapMarkers.shared().get_entry(StringName(CityMap.CAMERA_PREFIX + String(south_camera)))
	assert_near((moved.get("position", Vector3.ZERO) as Vector3).distance_to(registered), 0.0, EPSILON,
		"marker moves to the registered pose")
	CameraSystem.clear_point_transform(south_camera)
	# Old Market (open, no chunk loaded): its cameras come from its own street layout.
	for camera_id: StringName in CameraSystem.get_district_point_ids(OLD_MARKET):
		var marker: StringName = StringName(CityMap.CAMERA_PREFIX + String(camera_id))
		if not assert_true(MapMarkers.shared().has(marker), "old market camera %s marked" % camera_id):
			continue
		var market_at: Vector3 = MapMarkers.shared().get_entry(marker)["position"] as Vector3
		assert_eq(data.district_at(Vector2(market_at.x, market_at.z)), OLD_MARKET, "camera %s inside its area" % camera_id)
	await _free_all([city_map, world])

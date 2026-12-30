class_name CityMap
extends CanvasLayer
## GameWorld extension for the map: the round HUD minimap (bottom right), the M key (partF: the tablet
## straight on its map tab; with no tablet in the world, a full-screen map of its own), and the feeds of
## the MapMarkers registry: the mission objective (gold star), the station, the camera points (blue,
## red when broken, grey when free) and the waypoint "reached" check. GameWorld calls bind_world(world).

signal waypoint_reached(world_position: Vector3)
signal full_map_opened
signal full_map_closed

const SETTINGS_PATH: String = "res://ui/map/data/map_settings.tres"
const MAP_DATA_PATH: String = "res://ui/map/data/city_map_data.tres"
const LAYER: int = 12
const OBJECTIVE_MARKER_ID: StringName = &"mission_objective"
const STATION_MARKER_ID: StringName = &"station"
const STATION_LOCATION_ID: StringName = &"loc_station_door"
const AVAILABLE_PREFIX: String = "mission_"
## Marker of each mission kind.
const MISSION_KIND_MARKERS: Dictionary = {
	MissionCatalog.KIND_STORY: MapMarkers.KIND_STORY, MissionCatalog.KIND_SIDE: MapMarkers.KIND_SIDE,
	MissionCatalog.KIND_SPY: MapMarkers.KIND_SPY, MissionCatalog.KIND_PARTNER: MapMarkers.KIND_PARTNER,
}
const CAMERA_PREFIX: String = "camera_"
## A camera marker follows its point when the known position changes by more than this (m).
const CAMERA_MOVED_M: float = 0.5
const TABLET_GROUP: StringName = &"police_tablet"
const FULL_MAP_MARGIN: float = 30.0
const REACHED_NOTICE_S: float = 3.0

@export var settings: MapSettings = null
@export var map_data: CityMapData = null

var probe: MapWorldProbe = MapWorldProbe.new(null)
var painter: CityMapPainter = null
var minimap: MiniMap = null
var full_map_open: bool = false

var _full_root: Control = null
var _full_view: CityMapView = null
var _full_hint: Label = null
var _reached_label: Label = null
var _refresh_left_s: float = 0.0
var _reached_left_s: float = 0.0
var _saved_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _player_input_saved: bool = true
var _available_ids: Array[StringName] = []


func _init() -> void:
	layer = LAYER


func _ready() -> void:
	if settings == null:
		settings = load(SETTINGS_PATH) as MapSettings
	if map_data == null:
		map_data = load(MAP_DATA_PATH) as CityMapData
	painter = CityMapPainter.new(map_data, settings)
	var holder: Control = Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	minimap = MiniMap.new()
	holder.add_child(minimap)
	minimap.setup(painter, settings, probe)
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	minimap.offset_left = -settings.minimap_size_px - settings.minimap_margin_px
	minimap.offset_right = -settings.minimap_margin_px
	minimap.offset_top = -settings.minimap_size_px - settings.minimap_margin_px
	minimap.offset_bottom = -settings.minimap_margin_px
	_reached_label = TabletKit.add_text(holder, "", TabletKit.SMALL_SIZE, MapIcons.GOLD, &"ui_bold")
	_reached_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_reached_label.offset_left = minimap.offset_left
	_reached_label.offset_right = minimap.offset_right
	_reached_label.offset_top = minimap.offset_top - 30.0
	_reached_label.offset_bottom = minimap.offset_top
	_reached_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reached_label.visible = false
	_build_full_map()
	refresh_markers()


## GameWorld extension hook (the minimap and the full map share the same world reader).
func bind_world(world: Node) -> void:
	probe.world = world
	if minimap != null:
		refresh_markers()
		minimap.refresh_now()


## M: the tablet on its map tab when there is one, else the full-screen map.
func open_map() -> void:
	var tablet: Node = get_tree().get_first_node_in_group(TABLET_GROUP)
	if tablet != null and tablet.has_method("open"):
		tablet.call("open", TabletModel.TAB_MAP)
		return
	if not full_map_open and probe.is_ui_blocked():
		return
	set_full_map_open(not full_map_open)


## Opens or closes the full-screen map (used only when the world has no tablet).
func set_full_map_open(open: bool) -> void:
	if open == full_map_open:
		return
	full_map_open = open
	_full_root.visible = open
	var player: Node3D = probe.get_player()
	if open:
		_saved_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if player != null and "input_enabled" in player:
			_player_input_saved = bool(player.get("input_enabled"))
			player.set("input_enabled", false)
		_full_view.center_on_player()
		_full_view.grab_focus()
		_full_hint.text = "%s   ·   %s" % [tr("MAP_HINT_CLOSE").format({"key": TabletText.ltr(GameState.get_action_prompt(&"map"))}),
			tr("MAP_HINT_PAD") if GameState.last_input_device == "pad" else tr("MAP_HINT_MOUSE")]
		full_map_opened.emit()
	else:
		Input.mouse_mode = _saved_mouse_mode
		if player != null and "input_enabled" in player:
			player.set("input_enabled", _player_input_saved)
		full_map_closed.emit()


## Updates the registry from the game state: objective, available story missions, station, cameras.
func refresh_markers() -> void:
	_update_station_marker()
	_update_mission_markers()
	_update_camera_markers()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"map"):
		get_viewport().set_input_as_handled()
		open_map()
	elif full_map_open and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		set_full_map_open(false)


func _process(delta: float) -> void:
	var real_delta: float = TabletContext.real_delta(delta)
	if _reached_left_s > 0.0:
		_reached_left_s -= real_delta
		_reached_label.visible = _reached_left_s > 0.0
	_refresh_left_s -= real_delta
	if _refresh_left_s > 0.0:
		return
	_refresh_left_s = settings.objective_refresh_s
	refresh_markers()
	_check_waypoint()


func _check_waypoint() -> void:
	if not MapMarkers.has_waypoint() or not probe.has_world():
		return
	var target: Vector3 = MapMarkers.get_waypoint()
	var p: Vector3 = probe.get_player_position()
	if Vector2(target.x - p.x, target.z - p.z).length() <= settings.waypoint_reached_m:
		MapMarkers.clear_waypoint()
		_reached_label.text = tr("MAP_WAYPOINT_REACHED")
		_reached_label.visible = true
		_reached_left_s = REACHED_NOTICE_S
		waypoint_reached.emit(target)


func _update_station_marker() -> void:
	if MapMarkers.shared().has(STATION_MARKER_ID):
		return
	var station: Variant = probe.get_location_position(STATION_LOCATION_ID)
	if station == null:
		station = _layout_location(STATION_LOCATION_ID)
	if station != null:
		MapMarkers.add_marker(STATION_MARKER_ID, MapMarkers.KIND_STATION, station as Vector3)


func _update_mission_markers() -> void:
	var objective: Variant = null
	if MissionManager.has_active_mission():
		var step: MissionStep = MissionManager.get_current_step()
		objective = MissionManager.get_objective_position()
		if objective == null and step != null and step.id == &"":
			# Missions without a stage (old .tres files): the location of the step.
			objective = _find_location(step.location_id)
	if objective != null:
		MapMarkers.add_marker(OBJECTIVE_MARKER_ID, MapMarkers.KIND_STORY, objective as Vector3)
	else:
		MapMarkers.remove_marker(OBJECTIVE_MARKER_ID)
	# Missions open now, where the player gets them (only while no mission runs): a gold star for the story, a white
	# exclamation mark for residents, an orange basketball for the little spies, a badge for the partners.
	var wanted: Array[StringName] = []
	if not MissionManager.has_active_mission():
		for mission_id: StringName in MissionManager.get_open_ids():
			var start: Variant = MissionManager.offer_positions.get(mission_id, null)
			if start == null and MissionManager.offer_positions.is_empty():
				var data: MissionData = MissionManager.load_mission(mission_id)
				start = _find_location(data.steps[0].location_id) if data != null and not data.steps.is_empty() else null
			if start == null:
				continue
			var marker_id: StringName = StringName(AVAILABLE_PREFIX + String(mission_id))
			MapMarkers.add_marker(marker_id, MISSION_KIND_MARKERS.get(MissionCatalog.parse_id(mission_id).get("kind", &""),
				MapMarkers.KIND_STORY) as StringName, start as Vector3)
			wanted.append(marker_id)
	for old_id: StringName in _available_ids:
		if not wanted.has(old_id):
			MapMarkers.remove_marker(old_id)
	_available_ids = wanted


func _update_camera_markers() -> void:
	for d: int in Constants.DISTRICT_COUNT:
		var open: bool = TabletModel.is_district_open(d)
		for camera_id: StringName in CameraSystem.get_district_point_ids(d):
			var marker_id: StringName = StringName(CAMERA_PREFIX + String(camera_id))
			if not open:
				MapMarkers.remove_marker(marker_id)
				continue
			var found: Variant = get_camera_map_position(d, camera_id)
			if found == null:
				MapMarkers.remove_marker(marker_id)
				continue
			var at: Vector3 = found as Vector3
			var state: StringName = CameraSystem.get_state(camera_id)
			var kind: StringName = MapMarkers.KIND_CAMERA_FREE
			if state == CameraSystem.STATE_INSTALLED:
				kind = MapMarkers.KIND_CAMERA
			elif state == CameraSystem.STATE_BROKEN:
				kind = MapMarkers.KIND_CAMERA_BROKEN
			var entry: Dictionary = MapMarkers.shared().get_entry(marker_id)
			if entry.is_empty() or entry["kind"] != kind:
				MapMarkers.add_marker(marker_id, kind, at)
			elif (entry.get("position", at) as Vector3).distance_to(at) > CAMERA_MOVED_M:
				MapMarkers.move_marker(marker_id, at)


## Where camera point [param camera_id] of [param district] goes on the map: the pose the loaded world
## registered, else the point in the district's street layout, else the catalog position when it lies in the
## district's map area. null when none is known: a district whose streets are not built yet has only
## placeholder positions in the catalog (elsewhere on the grid), so its cameras get no marker yet.
func get_camera_map_position(district: int, camera_id: StringName) -> Variant:
	if CameraSystem.has_world_pose(camera_id):
		return CameraSystem.get_point_position(camera_id)
	if painter != null:
		for layout: DistrictLayout in painter.layouts:
			for camera: Dictionary in layout.cameras:
				if StringName(str(camera.get("id", ""))) == camera_id:
					return camera.get("position", Vector3.ZERO) as Vector3
	var at: Vector3 = CameraSystem.get_point_position(camera_id)
	if map_data == null or map_data.district_at(Vector2(at.x, at.z)) == district:
		return at
	return null


func _find_location(location_id: StringName) -> Variant:
	var found: Variant = probe.get_location_position(location_id)
	if found == null:
		found = _layout_location(location_id)
	return found


func _layout_location(location_id: StringName) -> Variant:
	for layout: DistrictLayout in painter.layouts:
		var entry: Dictionary = layout.get_location(location_id)
		if not entry.is_empty():
			return entry.get("position", Vector3.ZERO) as Vector3
	return null


func _build_full_map() -> void:
	_full_root = Control.new()
	_full_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_full_root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_full_root.visible = false
	if is_instance_valid(UIManager) and UIManager.game_theme != null:
		_full_root.theme = UIManager.game_theme
	add_child(_full_root)
	var frame: PanelContainer = PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", TabletKit.frame_box())
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = FULL_MAP_MARGIN
	frame.offset_right = -FULL_MAP_MARGIN
	frame.offset_top = FULL_MAP_MARGIN
	frame.offset_bottom = -FULL_MAP_MARGIN
	_full_root.add_child(frame)
	var column: VBoxContainer = TabletKit.add_column(frame, 8)
	TabletKit.add_header(column, tr("MAP_TITLE"))
	_full_view = CityMapView.new()
	_full_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_full_view)
	_full_view.setup(painter, settings, probe)
	_full_hint = TabletKit.add_text(column, "", TabletKit.TINY_SIZE, TabletKit.DIM)

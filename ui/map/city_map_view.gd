class_name CityMapView
extends Control
## The big city map (tablet map tab and the M map): north up, zoom with the wheel or the right stick,
## pan by dragging or with the left stick, right click (or A on the pad, at the centre cross) sets or
## clears the waypoint. Draws the city (CityMapPainter), the MapMarkers registry, the police car and the
## player arrow.

signal waypoint_set(world_position: Vector3)
signal waypoint_cleared
## T on the map (up on the pad): a mark for the next order stands there.
signal marked(world_position: Vector3, mark_index: int)
## A left click without dragging (or A on the pad while pick_mode is on).
signal point_clicked(world_position: Vector3)

const MARKER_RADIUS: float = 10.0
const PLAYER_RADIUS: float = 9.0
const CAR_RADIUS: float = 9.0
const WAYPOINT_RADIUS: float = 11.0
const PICK_RADIUS_PX: float = 18.0
const STICK_DEADZONE: float = 0.2
const CROSS_PX: float = 12.0
const COMPASS_MARGIN: float = 34.0
const COMPASS_RADIUS: float = 20.0
const REDRAW_INTERVAL_S: float = 0.2
const KEY_PAN_PX: float = 60.0
const DRAG_THRESHOLD_PX: float = 4.0
const ROUTE_WIDTH_PX: float = 4.0
## The way to the waypoint is worked out again after the player moved this far (m).
const ROUTE_AGAIN_M: float = 40.0

var painter: CityMapPainter = null
var settings: MapSettings = null
var probe: MapWorldProbe = null
var projection: MapProjection = MapProjection.new()
## Shows the centre cross (pad mode: A sets the waypoint there).
const OPEN_LOTS: Array[String] = ["court", "yard", "park", "plaza", "parking", "quay", "pier", "dock", "lot"]

var show_cross: bool = false
## Someone waits for a point (an order to a unit): A gives the point of the cross instead of a waypoint.
var pick_mode: bool = false

var _dragging: bool = false
var _drag_moved: float = 0.0
var _redraw_left_s: float = 0.0
var _registry: MapMarkers = null
var _route: PackedVector3Array = PackedVector3Array()
var _route_to: Vector3 = Vector3.INF
var _route_from: Vector3 = Vector3.INF


func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	resized.connect(_on_resized)
	_on_resized()


## Gives the view its painter, settings and world reader, and centres it on the player.
func setup(map_painter: CityMapPainter, map_settings: MapSettings, world_probe: MapWorldProbe) -> void:
	painter = map_painter
	settings = map_settings
	probe = world_probe
	projection.pixels_per_meter = settings.open_pixels_per_meter
	_connect_registry()
	center_on_player()


## Centres the map on the player (or the station when there is no player yet).
func center_on_player() -> void:
	var position_3d: Vector3 = probe.get_player_position() if probe != null and probe.has_world() else Vector3.ZERO
	if position_3d == Vector3.ZERO and painter != null and painter.data != null:
		projection.center = painter.data.city_bounds.get_center()
	else:
		projection.center = Vector2(position_3d.x, position_3d.z)
	_clamp()
	queue_redraw()


## Centres the map on a world point (e.g. "mark on map" of a mission).
func center_on(world_position: Vector3) -> void:
	projection.center = Vector2(world_position.x, world_position.z)
	_clamp()
	queue_redraw()


## Zooms by [param factor] around the view centre.
func zoom_by(factor: float) -> void:
	projection.zoom_at(size * 0.5, factor, get_min_zoom(), settings.max_pixels_per_meter)
	_clamp()
	queue_redraw()


## Farthest zoom (pixels per metre): the whole map fills the view; zooming out further would only add
## empty space around a smaller city. Never below the settings' floor.
func get_min_zoom() -> float:
	var fit: float = 0.0
	if painter != null and painter.data != null and size.x > 0.0 and size.y > 0.0:
		fit = MapProjection.fit_pixels_per_meter(painter.data.map_bounds, size)
	return clampf(fit, settings.min_pixels_per_meter, settings.max_pixels_per_meter)


## Sets the waypoint at the world point under [param map_point] (pixels), or clears it when the click is
## on the existing waypoint.
func toggle_waypoint_at(map_point: Vector2) -> void:
	if MapMarkers.has_waypoint():
		var current: Vector3 = MapMarkers.get_waypoint()
		var on_screen: Vector2 = projection.world_to_map(Vector2(current.x, current.z))
		if on_screen.distance_to(map_point) <= PICK_RADIUS_PX:
			MapMarkers.clear_waypoint()
			waypoint_cleared.emit()
			queue_redraw()
			return
	var world_xz: Vector2 = projection.map_to_world(map_point)
	var target: Vector3 = Vector3(world_xz.x, 0.0, world_xz.y)
	MapMarkers.set_waypoint(target)
	waypoint_set.emit(target)
	queue_redraw()


## Ground point of the world under [param map_point] (pixels of this view).
func get_world_point(map_point: Vector2) -> Vector3:
	var at: Vector2 = projection.map_to_world(map_point)
	return Vector3(at.x, 0.0, at.y)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or settings == null:
		return
	var real_delta: float = TabletContext.real_delta(delta)
	_poll_pad(real_delta)
	_redraw_left_s -= real_delta
	if _redraw_left_s <= 0.0:
		_redraw_left_s = REDRAW_INTERVAL_S
		queue_redraw()


## Puts a mark (A, B, C) at [param map_point]: a house when a building stands there, else the ground (T on the map).
func mark_at(map_point: Vector2) -> int:
	var at: Vector3 = get_world_point(map_point)
	var kind: StringName = &"ground"
	for layout: DistrictLayout in painter.layouts:
		for lot: Dictionary in layout.lots:
			if not OPEN_LOTS.has(str(lot.get("kind", ""))) and (lot.get("rect", Rect2()) as Rect2).has_point(Vector2(at.x, at.z)):
				kind = &"building"
	var index: int = RadioSystem.place_mark(at, &"", kind)
	marked.emit(at, index)
	return index


func _gui_input(event: InputEvent) -> void:
	if settings == null:
		return
	if event.is_action_pressed(&"mark"):
		var from_mouse: bool = event is InputEventKey and Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
		mark_at(get_local_mouse_position() if from_mouse else size * 0.5)
		accept_event()
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(button.position, settings.zoom_step)
			accept_event()
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(button.position, 1.0 / settings.zoom_step)
			accept_event()
		elif button.button_index == MOUSE_BUTTON_LEFT:
			if not button.pressed and _dragging and _drag_moved < DRAG_THRESHOLD_PX:
				point_clicked.emit(get_world_point(button.position))
			_dragging = button.pressed
			_drag_moved = 0.0
			if button.pressed:
				grab_focus()
			accept_event()
		elif button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
			toggle_waypoint_at(button.position)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_drag_moved += motion.relative.length()
		if _drag_moved >= DRAG_THRESHOLD_PX:
			projection.pan_pixels(motion.relative)
			_clamp()
			queue_redraw()
		accept_event()
	elif event is InputEventKey and event.is_pressed():
		var key: InputEventKey = event as InputEventKey
		match key.keycode:
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				zoom_by(settings.zoom_step)
				accept_event()
			KEY_ENTER, KEY_KP_ENTER:
				if pick_mode:
					point_clicked.emit(get_world_point(size * 0.5))
					accept_event()
			KEY_MINUS, KEY_KP_SUBTRACT:
				zoom_by(1.0 / settings.zoom_step)
				accept_event()
	elif event is InputEventJoypadButton and event.is_pressed():
		var pad: InputEventJoypadButton = event as InputEventJoypadButton
		if pad.button_index == JOY_BUTTON_A and pick_mode:
			point_clicked.emit(get_world_point(size * 0.5))
			accept_event()
		elif pad.button_index == JOY_BUTTON_A:
			toggle_waypoint_at(size * 0.5)
			accept_event()


func _draw() -> void:
	if painter == null:
		return
	painter.draw_city(self, projection, true, false)
	MapLayers.draw_lines(self, projection, painter)
	_draw_route()
	_draw_markers()
	painter.draw_names(self, projection)
	_draw_player()
	_draw_compass()
	if show_cross:
		var c: Vector2 = size * 0.5
		draw_line(c - Vector2(CROSS_PX, 0.0), c + Vector2(CROSS_PX, 0.0), MapIcons.OFF_WHITE, 2.0)
		draw_line(c - Vector2(0.0, CROSS_PX), c + Vector2(0.0, CROSS_PX), MapIcons.OFF_WHITE, 2.0)
	if has_focus():
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2.0, 2.0)), MapIcons.GOLD, false, 2.0)


## The way from the player to the waypoint along the streets.
func _draw_route() -> void:
	if not MapMarkers.has_waypoint() or probe == null or not probe.has_world():
		return
	var w: Vector3 = MapMarkers.get_waypoint()
	var p: Vector3 = probe.get_player_position()
	if w != _route_to or p.distance_to(_route_from) > ROUTE_AGAIN_M:
		_route_to = w
		_route_from = p
		_route = CityRoads.find_route(p, w)
	if _route.size() < 2:
		return
	var points: PackedVector2Array = PackedVector2Array()
	for q: Vector3 in _route:
		points.append(projection.world_to_map(Vector2(q.x, q.z)))
	points.append(projection.world_to_map(Vector2(w.x, w.z)))
	draw_polyline(points, MapIcons.SIREN_BLUE.lightened(0.15), ROUTE_WIDTH_PX)


func _draw_markers() -> void:
	var font: Font = painter.bold_font
	for circle: Dictionary in MapMarkers.shared().circles.values():
		var c: Vector3 = circle["center"] as Vector3
		var color: Color = circle["color"] as Color
		var center: Vector2 = projection.world_to_map(Vector2(c.x, c.z))
		var radius_px: float = float(circle["radius"]) * projection.pixels_per_meter
		draw_circle(center, radius_px, Color(color, 0.18))
		draw_arc(center, radius_px, 0.0, TAU, 48, Color(color, 0.9), 2.0, true)
	for entry: Dictionary in MapMarkers.shared().get_entries():
		if not MapLayers.shows_kind(entry["kind"] as StringName):
			continue
		var p: Vector3 = entry["position"] as Vector3
		var at: Vector2 = projection.world_to_map(Vector2(p.x, p.z))
		if not Rect2(Vector2.ZERO, size).grow(MARKER_RADIUS).has_point(at):
			continue
		MapIcons.draw_marker(self, entry["kind"] as StringName, at, MARKER_RADIUS, str(entry["label"]), font)
	if MapMarkers.has_waypoint():
		var w: Vector3 = MapMarkers.get_waypoint()
		MapIcons.draw_waypoint(self, projection.world_to_map(Vector2(w.x, w.z)), WAYPOINT_RADIUS)


func _draw_player() -> void:
	if probe == null or not probe.has_world():
		return
	var car: Node3D = probe.get_police_car()
	if car != null and car != probe.get_vehicle():
		var car_at: Vector2 = projection.world_to_map(Vector2(car.global_position.x, car.global_position.z))
		MapIcons.draw_police_car(self, car_at, CAR_RADIUS, MapWorldProbe.vehicle_heading(car))
	var p: Vector3 = probe.get_player_position()
	var at: Vector2 = projection.world_to_map(Vector2(p.x, p.z))
	var heading: float = probe.get_player_heading()
	if probe.is_in_vehicle():
		MapIcons.draw_police_car(self, at, CAR_RADIUS, heading)
	MapIcons.draw_player(self, at, PLAYER_RADIUS, MapProjection.arrow_angle(heading, projection.rotation))


func _draw_compass() -> void:
	var at: Vector2 = Vector2(size.x - COMPASS_MARGIN, COMPASS_MARGIN)
	draw_circle(at, COMPASS_RADIUS, Color(0.0, 0.0, 0.0, 0.55))
	draw_arc(at, COMPASS_RADIUS, 0.0, TAU, 24, MapIcons.SILVER, 1.5)
	var tip: PackedVector2Array = PackedVector2Array([at + Vector2(0.0, -COMPASS_RADIUS + 3.0),
		at + Vector2(5.0, -4.0), at + Vector2(-5.0, -4.0)])
	draw_colored_polygon(tip, MapIcons.SIREN_RED)
	painter.draw_label(self, tr("MAP_NORTH"), at + Vector2(0.0, 6.0), 15)


func _zoom_at(point: Vector2, factor: float) -> void:
	projection.zoom_at(point, factor, get_min_zoom(), settings.max_pixels_per_meter)
	_clamp()
	queue_redraw()


func _poll_pad(real_delta: float) -> void:
	var pads: Array[int] = Input.get_connected_joypads()
	if pads.is_empty() or not has_focus():
		return
	var device: int = pads[0]
	var pan: Vector2 = Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
	if pan.length() > STICK_DEADZONE:
		projection.pan_pixels(-pan * settings.pad_pan_speed_px * real_delta)
		_clamp()
		queue_redraw()
	var zoom_axis: float = Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y)
	if absf(zoom_axis) > STICK_DEADZONE:
		zoom_by(pow(settings.pad_zoom_speed, -zoom_axis * real_delta))


func _clamp() -> void:
	if painter != null and painter.data != null:
		projection.clamp_center(painter.data.map_bounds)


func _on_resized() -> void:
	projection.view_size = size
	if settings != null:
		projection.pixels_per_meter = clampf(projection.pixels_per_meter, get_min_zoom(), settings.max_pixels_per_meter)
	queue_redraw()


func _connect_registry() -> void:
	_registry = MapMarkers.shared()
	if not _registry.marker_added.is_connected(_on_registry_changed_added):
		_registry.marker_added.connect(_on_registry_changed_added)
		_registry.marker_removed.connect(_on_registry_changed_removed)
		_registry.waypoint_changed.connect(_on_registry_waypoint)


func _on_registry_changed_added(_id: StringName, _kind: StringName, _pos: Vector3) -> void:
	queue_redraw()


func _on_registry_changed_removed(_id: StringName) -> void:
	queue_redraw()


func _on_registry_waypoint(_has: bool, _pos: Vector3) -> void:
	queue_redraw()

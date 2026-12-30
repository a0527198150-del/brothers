class_name MiniMap
extends Control
## The round HUD minimap (partF: bottom right, turns with the player, zooms out with speed, waypoint as a
## blue line). Cheap 2D drawing redrawn a few times a second, masked to a circle by a canvas shader;
## no extra 3D render.

const MASK_SHADER: Shader = preload("res://ui/map/mini_map_mask.gdshader")
const RING_WIDTH: float = 5.0
const RING_COLOR: Color = Color(0.03, 0.03, 0.04, 0.95)
const BACKDROP: Color = Color(0.05, 0.07, 0.1, 0.9)
const PLAYER_RADIUS: float = 8.0
const MARKER_RADIUS: float = 8.0
const EDGE_INSET: float = 12.0
const NORTH_SIZE: int = 16
const NORTH_RADIUS: float = 11.0
const ROUTE_WIDTH: float = 4.0
const DISTANCE_SIZE: int = 15
const DISTANCE_INSET: float = 16.0
const DISTANCE_PAD: float = 6.0
## Markers that stay on the rim when they are farther than the minimap shows (you see where to go).
const RIM_KINDS: Array[StringName] = [MapMarkers.KIND_STORY, MapMarkers.KIND_DISPATCH, MapMarkers.KIND_MARK]

var painter: CityMapPainter = null
var settings: MapSettings = null
var probe: MapWorldProbe = null
var projection: MapProjection = MapProjection.new()

var _canvas: MiniMapCanvas = null
var _overlay: MiniMapOverlay = null
## The waypoint distance shown on the rim ("" when there is no waypoint).
var distance_text: String = ""
var _redraw_left_s: float = 0.0


## Builds the minimap; call once with the shared painter, settings and world reader.
func setup(map_painter: CityMapPainter, map_settings: MapSettings, world_probe: MapWorldProbe) -> void:
	painter = map_painter
	settings = map_settings
	probe = world_probe
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	custom_minimum_size = Vector2(settings.minimap_size_px, settings.minimap_size_px)
	size = custom_minimum_size
	_canvas = MiniMapCanvas.new()
	_canvas.minimap = self
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	var material_mask: ShaderMaterial = ShaderMaterial.new()
	material_mask.shader = MASK_SHADER
	_canvas.material = material_mask
	add_child(_canvas)
	_overlay = MiniMapOverlay.new()
	_overlay.minimap = self
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	refresh_now()


## Radius of the visible circle in pixels.
func get_radius() -> float:
	return size.x * 0.5 - RING_WIDTH


## Recomputes centre, turn and zoom from the world and redraws.
func refresh_now() -> void:
	if settings == null:
		return
	projection.view_size = size
	var p: Vector3 = probe.get_player_position() if probe != null else Vector3.ZERO
	projection.center = Vector2(p.x, p.z)
	var view_heading: float = probe.get_view_heading(get_viewport()) if probe != null else 0.0
	projection.rotation = MapProjection.rotation_for_heading(view_heading)
	var speed: float = absf(probe.get_speed_kmh()) if probe != null else 0.0
	projection.pixels_per_meter = MapProjection.zoom_for_speed(speed, settings.minimap_near_ppm,
		settings.minimap_far_ppm, settings.minimap_full_speed_kmh)
	var material_mask: ShaderMaterial = _canvas.material as ShaderMaterial
	material_mask.set_shader_parameter(&"center", size * 0.5)
	material_mask.set_shader_parameter(&"radius", get_radius())
	_update_distance(p)
	_canvas.queue_redraw()
	_overlay.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or settings == null:
		return
	_redraw_left_s -= TabletContext.real_delta(delta)
	if _redraw_left_s <= 0.0:
		_redraw_left_s = settings.minimap_redraw_s
		refresh_now()


func _update_distance(player_position: Vector3) -> void:
	if not MapMarkers.has_waypoint():
		distance_text = ""
		return
	var w: Vector3 = MapMarkers.get_waypoint()
	var meters: int = roundi(Vector2(w.x - player_position.x, w.z - player_position.z).length())
	distance_text = tr("MAP_DISTANCE_M").format({"meters": TabletText.number_ltr(meters)})


## Where a world point lands on the minimap, pulled in to the rim when [param to_rim] and outside.
func place(world_position: Vector3, to_rim: bool) -> Variant:
	var at: Vector2 = projection.world_to_map(Vector2(world_position.x, world_position.z))
	var center: Vector2 = size * 0.5
	var limit: float = get_radius() - EDGE_INSET
	if at.distance_to(center) <= limit:
		return at
	if not to_rim:
		return null
	return MapProjection.clamp_to_circle(center, at, limit)


## The masked map layer of the minimap (city, markers, route).
class MiniMapCanvas:
	extends Control

	var minimap: MiniMap = null

	func _draw() -> void:
		if minimap == null or minimap.painter == null:
			return
		var center: Vector2 = size * 0.5
		draw_circle(center, minimap.get_radius(), MiniMap.BACKDROP)
		minimap.painter.draw_city(self, minimap.projection, false, true)
		for circle: Dictionary in MapMarkers.shared().circles.values():
			var c: Vector3 = circle["center"] as Vector3
			var color: Color = circle["color"] as Color
			var circle_at: Vector2 = minimap.projection.world_to_map(Vector2(c.x, c.z))
			var radius_px: float = float(circle["radius"]) * minimap.projection.pixels_per_meter
			draw_circle(circle_at, radius_px, Color(color, 0.2))
			draw_arc(circle_at, radius_px, 0.0, TAU, 48, Color(color, 0.9), 2.0, true)
		if MapMarkers.has_waypoint():
			var target: Variant = minimap.place(MapMarkers.get_waypoint(), true)
			if target != null:
				draw_line(center, target as Vector2, MapIcons.SIREN_BLUE, MiniMap.ROUTE_WIDTH)


## The unmasked top layer: rim, north, markers, waypoint and the player arrow.
class MiniMapOverlay:
	extends Control

	var minimap: MiniMap = null

	func _draw() -> void:
		if minimap == null or minimap.painter == null:
			return
		var center: Vector2 = size * 0.5
		var radius: float = minimap.get_radius()
		draw_arc(center, radius + MiniMap.RING_WIDTH * 0.5, 0.0, TAU, 64, MiniMap.RING_COLOR, MiniMap.RING_WIDTH, true)
		draw_arc(center, radius + MiniMap.RING_WIDTH, 0.0, TAU, 64, MapIcons.SILVER, 1.5, true)
		var font: Font = minimap.painter.bold_font
		for entry: Dictionary in MapMarkers.shared().get_entries():
			var kind: StringName = entry["kind"] as StringName
			var at: Variant = minimap.place(entry["position"] as Vector3, MiniMap.RIM_KINDS.has(kind))
			if at != null:
				MapIcons.draw_marker(self, kind, at as Vector2, MiniMap.MARKER_RADIUS, str(entry["label"]), font)
		if MapMarkers.has_waypoint():
			var w: Variant = minimap.place(MapMarkers.get_waypoint(), true)
			if w != null:
				MapIcons.draw_waypoint(self, w as Vector2, MiniMap.MARKER_RADIUS)
		var north: Vector2 = center + Vector2(0.0, -radius).rotated(minimap.projection.rotation)
		draw_circle(north, MiniMap.NORTH_RADIUS, MiniMap.RING_COLOR)
		minimap.painter.draw_label(self, tr("MAP_NORTH"), north, MiniMap.NORTH_SIZE, MapIcons.OFF_WHITE)
		if minimap.distance_text != "":
			var pill: Vector2 = center + Vector2(0.0, radius - MiniMap.DISTANCE_INSET)
			var font_bold: Font = minimap.painter.bold_font
			var width: float = font_bold.get_string_size(minimap.distance_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				MiniMap.DISTANCE_SIZE).x + MiniMap.DISTANCE_PAD * 2.0
			draw_rect(Rect2(pill - Vector2(width * 0.5, MiniMap.DISTANCE_SIZE * 0.75), Vector2(width, MiniMap.DISTANCE_SIZE * 1.5)),
				MiniMap.RING_COLOR)
			minimap.painter.draw_label(self, minimap.distance_text, pill, MiniMap.DISTANCE_SIZE, MapIcons.OFF_WHITE)
		var heading: float = minimap.probe.get_player_heading() if minimap.probe != null else 0.0
		MapIcons.draw_player(self, center, MiniMap.PLAYER_RADIUS,
			MapProjection.arrow_angle(heading, minimap.projection.rotation))

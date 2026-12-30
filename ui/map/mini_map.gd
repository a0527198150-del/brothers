class_name MiniMap
extends Control
## The round HUD minimap (partF: bottom right, turns with the player, zooms out with speed, the way to the waypoint as a
## blue line along the streets). The city comes from CityMapMesh (one mesh per 1000 m tile, moved by a node transform and
## cut round by a canvas shader), everything on top from one texture (MapIconSheet): about five draw calls in all, no
## extra 3D render.

const AREA_POINTS: int = 48
const MASK_SHADER: Shader = preload("res://ui/map/mini_map_mask.gdshader")
const RING_WIDTH: float = 5.0
const RING_COLOR: Color = Color(0.03, 0.03, 0.04, 0.95)
const PLAYER_RADIUS: float = 8.0
const MARKER_RADIUS: float = 8.0
const EDGE_INSET: float = 12.0
const NORTH_SIZE: int = 16
const NORTH_RADIUS: float = 11.0
const ROUTE_WIDTH_PX: float = 5.0
const ROUTE_REFRESH_S: float = 2.0
## The route is worked out again when the player is this far from it (m).
const ROUTE_LOST_M: float = 30.0
const DISTANCE_SIZE: int = 15
const DISTANCE_INSET: float = 16.0
const DISTANCE_PAD: float = 6.0
const OUTSIDE_M: float = 6000.0
## Markers that stay on the rim when they are farther than the minimap shows (you see where to go).
const RIM_KINDS: Array[StringName] = [MapMarkers.KIND_STORY, MapMarkers.KIND_DISPATCH, MapMarkers.KIND_MARK]

var painter: CityMapPainter = null
var settings: MapSettings = null
var probe: MapWorldProbe = null
var projection: MapProjection = MapProjection.new()
## The way to the waypoint along the streets (world x, z); empty = no waypoint.
var route: PackedVector2Array = PackedVector2Array()

var _world: Node2D = null
var _tiles: Array[MeshInstance2D] = []
var _tile_rects: Array[Rect2] = []
var _mask: ShaderMaterial = null
var _route_node: MeshInstance2D = null
var _overlay: MiniMapOverlay = null
var _sheet: MapIconSheet = null
## The waypoint distance shown on the rim ("" when there is no waypoint).
var distance_text: String = ""
var _redraw_left_s: float = 0.0
var _route_left_s: float = 0.0
var _route_to: Vector3 = Vector3.INF
var _route_ppm: float = 0.0


## Builds the minimap; call once with the shared painter, settings and world reader.
func setup(map_painter: CityMapPainter, map_settings: MapSettings, world_probe: MapWorldProbe) -> void:
	painter = map_painter
	settings = map_settings
	probe = world_probe
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	custom_minimum_size = Vector2(settings.minimap_size_px, settings.minimap_size_px)
	size = custom_minimum_size
	_mask = ShaderMaterial.new()
	_mask.shader = MASK_SHADER
	_world = Node2D.new()
	_world.name = "City"
	add_child(_world)
	_add_mesh("Outside", _outside_mesh())
	for tile: Dictionary in CityMapMesh.get_tiles():
		var node: MeshInstance2D = _add_mesh("Tile_%d" % _tiles.size(), tile["mesh"])
		_tiles.append(node)
		_tile_rects.append(tile["rect"])
	_route_node = _add_mesh("Route", null)
	_route_node.modulate = MapIcons.SIREN_BLUE.lightened(0.15)
	_sheet = MapIconSheet.new()
	_sheet.name = "IconSheet"
	_sheet.marker_radius = MARKER_RADIUS
	_sheet.player_radius = PLAYER_RADIUS
	_sheet.north_radius = NORTH_RADIUS
	_sheet.ring_width = RING_WIDTH
	_sheet.ring_radius = get_radius()
	_sheet.north_text = tr("MAP_NORTH")
	_sheet.bold_font = painter.bold_font
	_sheet.painter = painter
	add_child(_sheet)
	_overlay = MiniMapOverlay.new()
	_overlay.minimap = self
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	refresh_now()


func _add_mesh(node_name: String, mesh: Mesh) -> MeshInstance2D:
	var node: MeshInstance2D = MeshInstance2D.new()
	node.name = node_name
	node.mesh = mesh
	node.material = _mask
	_world.add_child(node)
	return node


static func _outside_mesh() -> ArrayMesh:
	var s: CityMapMesh.Sink = CityMapMesh.Sink.new()
	s.rect(Rect2(-OUTSIDE_M, -OUTSIDE_M, OUTSIDE_M * 3.0, OUTSIDE_M * 3.0), CityMapMesh.OUTSIDE)
	return _mesh_of(s)


static func _mesh_of(s: CityMapMesh.Sink) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = s.v
	arrays[Mesh.ARRAY_COLOR] = s.c
	arrays[Mesh.ARRAY_INDEX] = s.i
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh


## Radius of the visible circle in pixels.
func get_radius() -> float:
	return size.x * 0.5 - RING_WIDTH


## Recomputes centre, turn and zoom from the world and moves the picture.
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
	_world.transform = projection.world_transform()
	_mask.set_shader_parameter(&"center", projection.center)
	_mask.set_shader_parameter(&"radius", get_radius() / projection.pixels_per_meter)
	_mask.set_shader_parameter(&"edge", 1.0 / projection.pixels_per_meter)
	var reach: Rect2 = Rect2(projection.center, Vector2.ZERO).grow(get_radius() / projection.pixels_per_meter)
	for k: int in _tiles.size():
		_tiles[k].visible = _tile_rects[k].intersects(reach)
	_update_distance(p)
	_update_route(p)
	_overlay.queue_redraw()


## Draw calls of the city part now (tiles, route, the ground outside).
func get_layer_count() -> int:
	var n: int = 1
	for t: MeshInstance2D in _tiles:
		n += 1 if t.visible else 0
	return n + (1 if _route_node.mesh != null else 0)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or settings == null:
		return
	var real_delta: float = TabletContext.real_delta(delta)
	_route_left_s -= real_delta
	_redraw_left_s -= real_delta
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


## Keeps the blue line: a new way when the waypoint moved or the player left the old one, else only the part ahead.
func _update_route(player_position: Vector3) -> void:
	if not MapMarkers.has_waypoint() or probe == null or not probe.has_world():
		if not route.is_empty() or _route_node.mesh != null:
			route = PackedVector2Array()
			_route_node.mesh = null
			_route_to = Vector3.INF
		return
	var w: Vector3 = MapMarkers.get_waypoint()
	var here: Vector2 = Vector2(player_position.x, player_position.z)
	var passed: int = -1
	var nearest: float = ROUTE_LOST_M
	for i: int in mini(route.size() - 1, 12):
		var d: float = Geometry2D.get_closest_point_to_segment(here, route[i], route[i + 1]).distance_to(here)
		if d < nearest:
			nearest = d
			passed = i
	var lost: bool = passed < 0
	if w != _route_to or (lost and _route_left_s <= 0.0):
		_route_to = w
		_route_left_s = ROUTE_REFRESH_S
		route = PackedVector2Array()
		for p: Vector3 in CityRoads.find_route(player_position, w):
			route.append(Vector2(p.x, p.z))
		route.append(Vector2(w.x, w.z))
		_route_ppm = 0.0
	elif passed > 0:
		route = route.slice(passed)
		_route_ppm = 0.0
	if not is_equal_approx(_route_ppm, projection.pixels_per_meter):
		_route_ppm = projection.pixels_per_meter
		_route_node.mesh = _route_mesh(ROUTE_WIDTH_PX / _route_ppm)


## Only the next kilometre or two is ever in sight.
func _route_mesh(width: float) -> ArrayMesh:
	var s: CityMapMesh.Sink = CityMapMesh.Sink.new()
	for i: int in mini(route.size() - 1, 160):
		s.line(route[i], route[i + 1], width, Color.WHITE)
		s.disc(route[i], width * 0.5, Color.WHITE)
	return _mesh_of(s) if not s.v.is_empty() else null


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


## The unmasked top layer: rim, north, mission areas, markers, waypoint and the player arrow, all from the icon sheet.
class MiniMapOverlay:
	extends Control

	var minimap: MiniMap = null

	func _draw() -> void:
		if minimap == null or minimap.painter == null:
			return
		var center: Vector2 = size * 0.5
		var radius: float = minimap.get_radius()
		var sheet: MapIconSheet = minimap._sheet
		var tex: Texture2D = sheet.get_texture()
		_draw_areas(center, radius)
		_put(tex, sheet.region_of(MapIconSheet.KEY_RIM), center)
		for entry: Dictionary in MapMarkers.shared().get_entries():
			var kind: StringName = entry["kind"] as StringName
			if kind == MapMarkers.KIND_WAYPOINT:
				continue
			var at: Variant = minimap.place(entry["position"] as Vector3, MiniMap.RIM_KINDS.has(kind))
			if at != null:
				_put(tex, sheet.region(kind, str(entry["label"])), at as Vector2)
		if MapMarkers.has_waypoint():
			var w: Variant = minimap.place(MapMarkers.get_waypoint(), true)
			if w != null:
				_put(tex, sheet.region_of(MapIconSheet.KEY_WAYPOINT), w as Vector2)
		_put(tex, sheet.region_of(MapIconSheet.KEY_NORTH), center + Vector2(0.0, -radius).rotated(minimap.projection.rotation))
		var pill: Vector2 = center + Vector2(0.0, radius - MiniMap.DISTANCE_INSET)
		if minimap.distance_text != "":
			var width: float = minimap.painter.bold_font.get_string_size(minimap.distance_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				MiniMap.DISTANCE_SIZE).x + MiniMap.DISTANCE_PAD * 2.0
			var cell: Rect2 = sheet.region_of(MapIconSheet.KEY_PILL)
			draw_texture_rect_region(tex, Rect2(pill - Vector2(width * 0.5, MiniMap.DISTANCE_SIZE * 0.75), Vector2(width, MiniMap.DISTANCE_SIZE * 1.5)),
				Rect2(cell.get_center() - Vector2.ONE * 8.0, Vector2.ONE * 16.0))
		var heading: float = minimap.probe.get_player_heading() if minimap.probe != null else 0.0
		draw_set_transform(center, MapProjection.arrow_angle(heading, minimap.projection.rotation), Vector2.ONE)
		_put(tex, sheet.region_of(MapIconSheet.KEY_PLAYER), Vector2.ZERO)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if minimap.distance_text != "":
			minimap.painter.draw_label(self, minimap.distance_text, pill, MiniMap.DISTANCE_SIZE, MapIcons.OFF_WHITE)

	## Mission areas and search circles, cut off at the rim.
	func _draw_areas(center: Vector2, radius: float) -> void:
		for circle: Dictionary in MapMarkers.shared().circles.values():
			var at: Vector3 = circle["center"] as Vector3
			var color: Color = circle["color"] as Color
			var middle: Vector2 = minimap.projection.world_to_map(Vector2(at.x, at.z))
			var reach: float = float(circle["radius"]) * minimap.projection.pixels_per_meter
			if middle.distance_to(center) + reach < radius:
				draw_circle(middle, reach, Color(color, 0.2))
			var last: Vector2 = middle + Vector2(reach, 0.0)
			for i: int in range(1, MiniMap.AREA_POINTS + 1):
				var next: Vector2 = middle + Vector2.from_angle(TAU * float(i) / float(MiniMap.AREA_POINTS)) * reach
				if last.distance_to(center) < radius and next.distance_to(center) < radius:
					draw_line(last, next, Color(color, 0.9), 2.0, true)
				last = next

	func _put(tex: Texture2D, region: Rect2, at: Vector2) -> void:
		var s: Vector2 = region.size / MapIconSheet.SCALE
		draw_texture_rect_region(tex, Rect2(at - s * 0.5, s), region)

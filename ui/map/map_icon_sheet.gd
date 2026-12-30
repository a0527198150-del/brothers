class_name MapIconSheet
extends SubViewport
## All small pictures of the minimap in one texture: marker icons (MapIcons), the player arrow, the north disc, the rim
## and the dark pill of the distance. They are drawn here once (and again only when a new label is needed), so the whole
## overlay of the minimap is one batch of textured rectangles.

const CELL: int = 64
const COLUMNS: int = 14
const SHEET: Vector2i = Vector2i(CELL * COLUMNS, 1024)
## Pictures are drawn at twice their size on screen, so they stay sharp on bigger screens.
const SCALE: float = 2.0
const RIM_CELLS: int = 6
const KEY_PLAYER: StringName = &"_player"
const KEY_NORTH: StringName = &"_north"
const KEY_PILL: StringName = &"_pill"
const KEY_WAYPOINT: StringName = &"_waypoint"
const KEY_RIM: StringName = &"_rim"

var marker_radius: float = 8.0
var player_radius: float = 8.0
var north_radius: float = 11.0
var ring_width: float = 5.0
var ring_radius: float = 79.0
var north_text: String = ""
var bold_font: Font = null
var painter: CityMapPainter = null

## key -> cell index
var _cells: Dictionary[StringName, int] = {}
var _keys: Array[Array] = []    # [key, kind, label]
var _canvas: SheetCanvas = null


func _init() -> void:
	size = SHEET
	transparent_bg = true
	disable_3d = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _ready() -> void:
	_canvas = SheetCanvas.new()
	_canvas.sheet = self
	add_child(_canvas)
	for key: StringName in [KEY_PLAYER, KEY_NORTH, KEY_PILL, KEY_WAYPOINT]:
		_cell(key, key, "")
	for kind: StringName in [MapMarkers.KIND_STORY, MapMarkers.KIND_SIDE, MapMarkers.KIND_DISPATCH, MapMarkers.KIND_STATION, MapMarkers.KIND_CAMERA,
			MapMarkers.KIND_CAMERA_BROKEN, MapMarkers.KIND_CAMERA_FREE, MapMarkers.KIND_SPY, MapMarkers.KIND_HOSPITAL]:
		region(kind, "")


## Place of a marker icon in the texture.
func region(kind: StringName, label: String) -> Rect2:
	return _rect(_cell(StringName("%s|%s" % [kind, label]), kind, label))


func region_of(key: StringName) -> Rect2:
	if key == KEY_RIM:
		return Rect2(0.0, 0.0, float(RIM_CELLS * CELL), float(RIM_CELLS * CELL))
	return _rect(_cells.get(key, 0))


func _cell(key: StringName, kind: StringName, label: String) -> int:
	if _cells.has(key):
		return _cells[key]
	var i: int = _keys.size()
	_cells[key] = i
	_keys.append([key, kind, label])
	redraw()
	return i


## Draws the sheet again (a new label, another language).
func redraw() -> void:
	if _canvas != null:
		_canvas.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE


## The rim takes the top left corner; the cells fill the rest.
func _rect(index: int) -> Rect2:
	var side: int = COLUMNS - RIM_CELLS
	var at: Vector2i
	if index < side * RIM_CELLS:
		at = Vector2i(RIM_CELLS + index % side, index / side)
	else:
		var k: int = index - side * RIM_CELLS
		at = Vector2i(k % COLUMNS, RIM_CELLS + k / COLUMNS)
	return Rect2(Vector2(at) * float(CELL), Vector2.ONE * float(CELL))


## The node inside the sheet that draws every picture (a Node2D: controls take the interface's layout).
class SheetCanvas:
	extends Node2D

	var sheet: MapIconSheet = null

	func _draw() -> void:
		if sheet == null:
			return
		var s: float = MapIconSheet.SCALE
		var c: Vector2 = Vector2.ONE * float(MapIconSheet.RIM_CELLS * MapIconSheet.CELL) * 0.5
		draw_arc(c, (sheet.ring_radius + sheet.ring_width * 0.5) * s, 0.0, TAU, 96, MiniMap.RING_COLOR, sheet.ring_width * s, true)
		draw_arc(c, (sheet.ring_radius + sheet.ring_width) * s, 0.0, TAU, 96, MapIcons.SILVER, 1.5 * s, true)
		for k: int in sheet._keys.size():
			var e: Array = sheet._keys[k]
			var at: Vector2 = sheet._rect(k).get_center()
			match e[0]:
				MapIconSheet.KEY_PLAYER:
					MapIcons.draw_player(self, at, sheet.player_radius * s, 0.0)
				MapIconSheet.KEY_NORTH:
					draw_circle(at, sheet.north_radius * s, MiniMap.RING_COLOR)
					if sheet.painter != null:
						sheet.painter.draw_label(self, sheet.north_text, at, roundi(MiniMap.NORTH_SIZE * s), MapIcons.OFF_WHITE)
				MapIconSheet.KEY_PILL:
					draw_rect(Rect2(at - Vector2.ONE * 20.0, Vector2.ONE * 40.0), MiniMap.RING_COLOR)
				MapIconSheet.KEY_WAYPOINT:
					MapIcons.draw_waypoint(self, at, sheet.marker_radius * s)
				_:
					# Labels are written in the icon's own size, then the whole picture is doubled.
					draw_set_transform(at, 0.0, Vector2.ONE * s)
					MapIcons.draw_marker(self, StringName(str(e[1])), Vector2.ZERO, sheet.marker_radius, str(e[2]), sheet.bold_font)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

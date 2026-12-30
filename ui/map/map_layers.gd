class_name MapLayers
extends RefCounted
## Layers of the big map that can be switched (partF "tablet: map"): shortcuts the boys drew, hot spots, security
## cameras, quiet meetings and marked cars. Also draws their icons. Shared by the tablet map and the mini map.

const SHORTCUTS: StringName = &"shortcuts"
const HOT_SPOTS: StringName = &"hot_spots"
const CAMERAS: StringName = &"cameras"
const CONTACTS: StringName = &"contacts"
const LAYERS: Array[StringName] = [HOT_SPOTS, SHORTCUTS, CONTACTS, CAMERAS]

const KIND_HOT_SPOT: StringName = &"hot_spot"
const KIND_MEETING: StringName = &"meeting"
const KIND_MARKED_CAR: StringName = &"marked_car"
const KIND_CONTACT: StringName = &"contact"
## Marker kind -> its layer.
const KIND_LAYERS: Dictionary[StringName, StringName] = {
	KIND_HOT_SPOT: HOT_SPOTS, KIND_MEETING: CONTACTS, KIND_MARKED_CAR: CONTACTS, KIND_CONTACT: CONTACTS,
	MapMarkers.KIND_CAMERA: CAMERAS, MapMarkers.KIND_CAMERA_BROKEN: CAMERAS, MapMarkers.KIND_CAMERA_FREE: CAMERAS,
}
const SHORTCUT_COLOR: Color = Color(0.42, 0.86, 0.5)
const HOT_COLOR: Color = Color(0.93, 0.33, 0.16)
const TALK_COLOR: Color = Color(0.55, 0.78, 0.98)
const OUTLINE: Color = Color(0.02, 0.03, 0.05)
const DASH_PX: float = 6.0
const GAP_WIDTH_M: float = 1.3
const FROM_AVENUE_M: float = 14.0
const NEXT_M: float = 55.0
const SCAN_M: float = 2.0
const BLOCK_MIN_M: float = 20.0
const BLOCK_MAX_M: float = 220.0

static var _hidden: Dictionary[StringName, bool] = {}
static var _shortcuts: Dictionary[StringName, Array] = {}


static func is_on(layer: StringName) -> bool:
	return not _hidden.get(layer, false)


static func set_on(layer: StringName, on: bool) -> void:
	_hidden[layer] = not on


## False for a marker whose layer is switched off.
static func shows_kind(kind: StringName) -> bool:
	return not KIND_LAYERS.has(kind) or is_on(KIND_LAYERS[kind])


## Draws the shortcuts of the districts that a boy mapped.
static func draw_lines(canvas: CanvasItem, projection: MapProjection, painter: CityMapPainter) -> void:
	if not is_on(SHORTCUTS) or painter == null:
		return
	var mapped: Array[int] = CaseFiles.spies.get_mapped_districts()
	if mapped.is_empty():
		return
	for layout: DistrictLayout in painter.layouts:
		if not mapped.has(CityPlan.DISTRICT_IDS.find(layout.district_id)):
			continue
		for line: PackedVector2Array in find_shortcuts(layout):
			_dashed(canvas, projection.world_to_map(line[0]), projection.world_to_map(line[1]))


static func _dashed(canvas: CanvasItem, a: Vector2, b: Vector2) -> void:
	canvas.draw_line(a, b, Color(OUTLINE, 0.6), 5.0)
	canvas.draw_dashed_line(a, b, SHORTCUT_COLOR, 3.0, DASH_PX)
	for end: Vector2 in [a, b]:
		canvas.draw_circle(end, 3.5, SHORTCUT_COLOR)


## Gaps between the buildings of a block that a man can run through: pairs of world points (x, z), street to street.
static func find_shortcuts(layout: DistrictLayout) -> Array:
	if _shortcuts.has(layout.district_id):
		return _shortcuts[layout.district_id]
	var rows: Array[Dictionary] = []
	var avenues: Array[Dictionary] = []
	for street: Dictionary in layout.streets:
		if int(street["axis"]) == 0:
			rows.append(street)
		else:
			avenues.append(street)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["coord"]) < float(b["coord"]))
	var found: Array = []
	for index: int in rows.size() - 1:
		var top: float = float(rows[index]["coord"]) + float(rows[index]["half_road"])
		var bottom: float = float(rows[index + 1]["coord"]) - float(rows[index + 1]["half_road"])
		if bottom - top < BLOCK_MIN_M or bottom - top > BLOCK_MAX_M:
			continue
		var x: float = maxf(float(rows[index]["from"]), float(rows[index + 1]["from"])) + FROM_AVENUE_M
		var end: float = minf(float(rows[index]["to"]), float(rows[index + 1]["to"])) - FROM_AVENUE_M
		while x < end:
			if _is_open(layout, avenues, x, top, bottom):
				found.append(PackedVector2Array([Vector2(x, top + 2.0), Vector2(x, bottom - 2.0)]))
				x += NEXT_M
			else:
				x += SCAN_M
	_shortcuts[layout.district_id] = found
	return found


static func _is_open(layout: DistrictLayout, avenues: Array[Dictionary], x: float, top: float, bottom: float) -> bool:
	for avenue: Dictionary in avenues:
		if absf(x - float(avenue["coord"])) < float(avenue["half_road"]) + FROM_AVENUE_M:
			return false
	var gap: Rect2 = Rect2(x - GAP_WIDTH_M * 0.5, top, GAP_WIDTH_M, bottom - top)
	for lot: Dictionary in layout.lots:
		if StringName(str(lot["kind"])) != &"yard" and (lot["rect"] as Rect2).intersects(gap):
			return false
	return true


## Draws a marker of this file's kinds. False = it is not one of them.
static func draw_marker(canvas: CanvasItem, kind: StringName, at: Vector2, r: float) -> bool:
	match kind:
		KIND_HOT_SPOT:
			canvas.draw_circle(at, r + 2.0, OUTLINE)
			canvas.draw_circle(at, r, HOT_COLOR)
			canvas.draw_arc(at, r * 0.55, 0.0, TAU, 20, Color.WHITE, 1.6, true)
			canvas.draw_circle(at, r * 0.22, Color.WHITE)
		KIND_MEETING, KIND_CONTACT:
			var color: Color = TALK_COLOR if kind == KIND_MEETING else Color(0.86, 0.76, 0.5)
			var bubble: Rect2 = Rect2(at + Vector2(-r, -r * 0.9), Vector2(r * 2.0, r * 1.3))
			canvas.draw_rect(bubble.grow(2.0), OUTLINE)
			canvas.draw_rect(bubble, color)
			canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.4, r * 0.35), at + Vector2(r * 0.3, r * 0.35), at + Vector2(-r * 0.3, r)]), color)
			for dot: int in 3:
				canvas.draw_circle(at + Vector2((float(dot) - 1.0) * r * 0.55, -r * 0.25), r * 0.15, OUTLINE)
		KIND_MARKED_CAR:
			canvas.draw_circle(at, r + 2.0, OUTLINE)
			canvas.draw_circle(at, r, Color(0.85, 0.16, 0.2))
			canvas.draw_rect(Rect2(at + Vector2(-r * 0.62, -r * 0.1), Vector2(r * 1.24, r * 0.42)), Color.WHITE)
			canvas.draw_rect(Rect2(at + Vector2(-r * 0.36, -r * 0.42), Vector2(r * 0.72, r * 0.34)), Color.WHITE)
		_:
			return false
	return true

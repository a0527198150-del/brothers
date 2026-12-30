class_name CityMapPainter
extends RefCounted
## Draws the big city map on a CanvasItem through a MapProjection: the city itself (CityMapMesh: land, water, blocks,
## roads, rails), districts coloured by their crime meter (with a pattern per tier, partF colour-blind rule) or grey while
## closed, landmarks, street names and district names. Shared by the tablet map tab and the M map; the minimap takes only
## the fonts and labels from here. Pure 2D drawing, no 3D render.

const WATER_EDGE: Color = Color(0.2, 0.35, 0.52)
const CLOSED_FILL: Color = Color(0.3, 0.31, 0.33, 0.58)
const LABEL: Color = Color(0.96, 0.96, 0.93)
const LABEL_DIM: Color = Color(0.75, 0.78, 0.82)
const LABEL_SHADOW: Color = Color(0.0, 0.0, 0.0, 0.8)
## Map labels are Hebrew: laid out right to left even when they start with a number ("471 m").
const LABEL_DIRECTION: TextServer.Direction = TextServer.DIRECTION_RTL
const LABEL_JUSTIFY: int = TextServer.JUSTIFICATION_KASHIDA | TextServer.JUSTIFICATION_WORD_BOUND
const DISTRICT_ALPHA: float = 0.2
const DISTRICT_ALPHA_CLOSE: float = 0.1
const PATTERN_ALPHA: float = 0.28
## A street is named when its visible part is this much longer than its name.
const STREET_NAME_ROOM: float = 1.5
const HATCH_THIN_SPACING: float = 14.0
const HATCH_THICK_SPACING: float = 22.0
const HATCH_THIN_WIDTH: float = 1.5
const HATCH_THICK_WIDTH: float = 6.0
const DOT_SPACING: float = 16.0
const DOT_RADIUS: float = 2.2
const DISTRICT_NAME_SIZE: int = 22
const DISTRICT_NUMBER_SIZE: int = 30
## District names shrink (and break into one word per line) to fit their area when zoomed out.
const DISTRICT_NAME_MIN_SIZE: int = 12
const CLOSED_NOTE_MIN_SIZE: int = 10
## Share of a district's width its name may use.
const DISTRICT_LABEL_FILL: float = 0.9
## Line height of stacked labels, as a multiple of the font size.
const LABEL_LINE_SPACING: float = 1.15
const STREET_NAME_SIZE: int = 14
const PLACE_NAME_SIZE: int = 15
const LANDMARK_ICON_PX: float = 9.0
## Crime tier indexes (CrimeSystem: controlled, dangerous, recovering, almost clean, clean).
const TIER_CONTROLLED: int = 0
const TIER_DANGEROUS: int = 1
const TIER_RECOVERING: int = 2

## Lots of the South Quarter with a name on the map (one label per kind; the three towers share one). Landmarks of all
## districts are named by their layout entry's `name_key`.
const LANDMARK_KEYS: Dictionary = {
	&"station": "MAP_PLACE_STATION",
	&"court": "MAP_PLACE_COURT",
	&"tower": "MAP_PLACE_TOWERS",
	&"warehouse": "MAP_PLACE_WAREHOUSE",
	&"garage": "MAP_PLACE_GARAGE",
	&"club": "MAP_PLACE_CLUB",
	&"tunnel": "MAP_PLACE_TUNNEL",
	&"grocery": "DISTRICT_SIGN_GROCERY",
}

## Landmarks whose name goes under the icon (neighbours of a landmark named above it).
## Landmarks whose name goes under the icon (above it would hit a neighbour).
const LABEL_BELOW: Array[StringName] = [&"club", &"court", &"tower", &"garage"]
const LANDMARK_LABEL_GAP_PX: float = 10.0

var data: CityMapData = null
var settings: MapSettings = null
var layouts: Array[DistrictLayout] = []
var font: Font = null
var bold_font: Font = null
## Landmark label points per kind (world x, z), built once from the layouts.
var _landmarks: Array[Dictionary] = []


func _init(map_data: CityMapData = null, map_settings: MapSettings = null) -> void:
	data = map_data
	settings = map_settings
	if data != null:
		layouts = data.load_layouts()
	_build_landmarks()
	if is_instance_valid(UIManager):
		font = UIManager.get_font(UIManager.FONT_KIND_UI)
		bold_font = UIManager.get_font(UIManager.FONT_KIND_UI_BOLD)
	if font == null:
		font = ThemeDB.fallback_font
	if bold_font == null:
		bold_font = font


## Draws the city below the markers. [param detail] adds the district tint and landmark icons and (with
## [param with_names]) every name; a caller that draws markers can pass [param with_names] false and call
## [method draw_names] after its markers, so names stay readable on top.
func draw_city(ci: CanvasItem, proj: MapProjection, detail: bool, with_names: bool = true) -> void:
	if data == null:
		return
	var view_world: Rect2 = proj.visible_world_rect()
	_fill_rect(ci, proj, view_world.grow(10.0), CityMapMesh.OUTSIDE)
	var xf: Transform2D = proj.world_transform()
	for tile: Dictionary in CityMapMesh.get_tiles():
		if (tile["rect"] as Rect2).intersects(view_world):
			ci.draw_mesh(tile["mesh"], null, xf)
	if not detail:
		return
	_draw_districts(ci, proj, view_world, detail)
	if proj.pixels_per_meter >= settings.street_label_min_ppm:
		_draw_landmark_icons(ci, proj)
	if with_names:
		draw_names(ci, proj)


## Street, landmark, water and district names (the detailed maps), each at the zoom where it fits.
func draw_names(ci: CanvasItem, proj: MapProjection) -> void:
	if data == null:
		return
	if proj.pixels_per_meter >= settings.street_label_min_ppm:
		_draw_street_names(ci, proj, proj.visible_world_rect())
		_draw_landmark_names(ci, proj)
	_draw_water_names(ci, proj)
	if proj.pixels_per_meter < settings.district_label_max_ppm:
		_draw_district_names(ci, proj)


## Text with a dark outline, centred on [param at]. [param angle] rotates it (avenues).
func draw_label(ci: CanvasItem, text: String, at: Vector2, size: int, color: Color = LABEL,
		angle: float = 0.0, use_bold: bool = true) -> void:
	var f: Font = bold_font if use_bold else font
	var width: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var ascent: float = f.get_ascent(size)
	var descent: float = f.get_descent(size)
	var offset: Vector2 = Vector2(-width * 0.5, (ascent - descent) * 0.5)
	ci.draw_set_transform(at, angle, Vector2.ONE)
	ci.draw_string_outline(f, offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, LABEL_SHADOW,
		LABEL_JUSTIFY, LABEL_DIRECTION)
	ci.draw_string(f, offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color, LABEL_JUSTIFY, LABEL_DIRECTION)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- parts --------------------------------------------------------------------------------------------

func _draw_districts(ci: CanvasItem, proj: MapProjection, view_world: Rect2, detail: bool) -> void:
	for i: int in data.district_rects.size():
		var rect: Rect2 = data.district_rects[i]
		if not rect.intersects(view_world):
			continue
		var d: int = data.district_rect_index[i]
		if not TabletModel.is_district_open(d):
			_fill_rect(ci, proj, rect, CLOSED_FILL)
			continue
		var tier: int = CrimeSystem.get_tier(d)
		var color: Color = CrimeSystem.get_tier_color(tier)
		var zoomed_in: bool = proj.pixels_per_meter >= settings.lot_min_ppm
		_fill_rect(ci, proj, rect, Color(color, DISTRICT_ALPHA_CLOSE if zoomed_in else DISTRICT_ALPHA))
		# The pattern (colour-blind help) shows while the map is zoomed out; close up the blocks would
		# turn it into noise, and the number stays on the district anyway.
		if detail and is_zero_approx(proj.rotation) and proj.pixels_per_meter < settings.lot_min_ppm:
			_draw_tier_pattern(ci, _screen_rect(proj, rect), tier, Color(color, PATTERN_ALPHA))


## partF: green plain, yellow thin stripes, orange dots, red thick stripes (never colour alone).
func _draw_tier_pattern(ci: CanvasItem, screen: Rect2, tier: int, color: Color) -> void:
	var visible: Rect2 = screen.intersection(Rect2(Vector2.ZERO, (ci as Control).size)) if ci is Control else screen
	if visible.size.x <= 0.0 or visible.size.y <= 0.0:
		return
	match tier:
		TIER_CONTROLLED:
			_hatch(ci, visible, HATCH_THICK_SPACING, HATCH_THICK_WIDTH, color)
		TIER_RECOVERING:
			_hatch(ci, visible, HATCH_THIN_SPACING, HATCH_THIN_WIDTH, color)
		TIER_DANGEROUS:
			var y: float = visible.position.y + DOT_SPACING * 0.5
			while y < visible.end.y:
				var x: float = visible.position.x + DOT_SPACING * 0.5
				while x < visible.end.x:
					ci.draw_circle(Vector2(x, y), DOT_RADIUS, color)
					x += DOT_SPACING
				y += DOT_SPACING


## 45-degree lines clipped to an axis-aligned screen rect.
func _hatch(ci: CanvasItem, rect: Rect2, spacing: float, width: float, color: Color) -> void:
	var start: float = rect.position.x - rect.size.y
	var x: float = start
	while x < rect.end.x:
		# Line from (x, bottom) going up-right: points (x + t, bottom - t).
		var t0: float = maxf(0.0, rect.position.x - x)
		var t1: float = minf(rect.size.y, rect.end.x - x)
		if t1 > t0:
			var a: Vector2 = Vector2(x + t0, rect.end.y - t0)
			var b: Vector2 = Vector2(x + t1, rect.end.y - t1)
			ci.draw_line(a, b, color, width)
		x += spacing


## Names of streets, roads and bridges on their visible part, once per street.
func _draw_street_names(ci: CanvasItem, proj: MapProjection, view_world: Rect2) -> void:
	var view: Rect2 = view_world.grow(-20.0 / maxf(proj.pixels_per_meter, 0.001))
	var done: Dictionary[String, bool] = {}
	for road: CityRoadNet.Road in CityRoads.get_network().roads:
		if road.name_key == "":
			continue
		# The piece with the most room in view.
		var best: float = 0.0
		var mid: Vector2 = Vector2.ZERO
		var dir: Vector2 = Vector2.RIGHT
		for i: int in road.pts.size() - 1:
			var a: Vector2 = Vector2(road.pts[i].x, road.pts[i].z)
			var b: Vector2 = Vector2(road.pts[i + 1].x, road.pts[i + 1].z)
			var part: PackedVector2Array = clip_segment(a, b, view)
			if part.size() == 2 and part[0].distance_to(part[1]) > best:
				best = part[0].distance_to(part[1])
				mid = (part[0] + part[1]) * 0.5
				dir = (b - a).normalized()
		var length: float = maxf(best, minf(road.length(), view.size.x) * 0.5 if road.pts.size() > 2 and best > 0.0 else 0.0)
		var text: String = TranslationServer.translate(road.name_key)
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, STREET_NAME_SIZE).x
		if proj.meters_to_pixels(length) < width * STREET_NAME_ROOM:
			continue
		var key: String = "%s|%d" % [road.name_key, road.district]
		if done.has(key):
			continue
		done[key] = true
		# Never upside down.
		var angle: float = wrapf(dir.angle() + proj.rotation, -PI * 0.5, PI * 0.5)
		if absf(absf(angle) - PI * 0.5) < 0.02:
			angle = -PI * 0.5
		draw_label(ci, text, proj.world_to_map(mid), STREET_NAME_SIZE, LABEL_DIM, angle, false)


## The part of a segment inside [param r] (two points, or none).
static func clip_segment(a: Vector2, b: Vector2, r: Rect2) -> PackedVector2Array:
	var t0: float = 0.0
	var t1: float = 1.0
	var d: Vector2 = b - a
	for axis: int in 2:
		if absf(d[axis]) < 0.0001:
			if a[axis] < r.position[axis] or a[axis] > r.end[axis]:
				return PackedVector2Array()
			continue
		var u: float = (r.position[axis] - a[axis]) / d[axis]
		var w: float = (r.end[axis] - a[axis]) / d[axis]
		t0 = maxf(t0, minf(u, w))
		t1 = minf(t1, maxf(u, w))
	if t0 >= t1:
		return PackedVector2Array()
	return PackedVector2Array([a + d * t0, a + d * t1])


func _draw_landmark_icons(ci: CanvasItem, proj: MapProjection) -> void:
	for landmark: Dictionary in _landmarks:
		_draw_landmark_icon(ci, proj.world_to_map(landmark["point"] as Vector2), landmark["kind"] as StringName)


func _draw_landmark_names(ci: CanvasItem, proj: MapProjection) -> void:
	for landmark: Dictionary in _landmarks:
		var at: Vector2 = proj.world_to_map(landmark["point"] as Vector2)
		var below: bool = LABEL_BELOW.has(landmark["kind"] as StringName)
		var offset: float = LANDMARK_ICON_PX + LANDMARK_LABEL_GAP_PX
		draw_label(ci, TranslationServer.translate(str(landmark["key"])), at + Vector2(0.0, offset if below else -offset),
			PLACE_NAME_SIZE, LABEL)


func _draw_landmark_icon(ci: CanvasItem, at: Vector2, kind: StringName) -> void:
	var color: Color = CityMapMesh.LOT_COLORS.get(kind, CityMapMesh.LANDMARK)
	if kind == &"station":
		MapIcons.draw_station(ci, at, LANDMARK_ICON_PX * 1.3)
		return
	ci.draw_circle(at, LANDMARK_ICON_PX, LABEL_SHADOW)
	ci.draw_circle(at, LANDMARK_ICON_PX - 2.0, color.lightened(0.25))


func _draw_water_names(ci: CanvasItem, proj: MapProjection) -> void:
	if not data.river_rects.is_empty():
		var river: Rect2 = data.river_rects[0]
		var at: Vector2 = proj.world_to_map(Vector2(river.position.x + river.size.x * 0.12, river.get_center().y))
		draw_label(ci, TranslationServer.translate("MAP_PLACE_RIVER"), at, PLACE_NAME_SIZE, WATER_EDGE.lightened(0.4))
	if not data.sea_rects.is_empty():
		var sea: Rect2 = data.sea_rects[0]
		var at_sea: Vector2 = proj.world_to_map(Vector2(sea.get_center().x, sea.position.y + sea.size.y * 0.3))
		draw_label(ci, TranslationServer.translate("MAP_PLACE_SEA"), at_sea, PLACE_NAME_SIZE, WATER_EDGE.lightened(0.4),
			-PI * 0.5)


func _draw_district_names(ci: CanvasItem, proj: MapProjection) -> void:
	for d: int in Constants.DISTRICT_COUNT:
		var area: Rect2 = data.get_district_label_rect(d)
		var at: Vector2 = proj.world_to_map(area.get_center())
		var room: float = proj.meters_to_pixels(area.size.x) * DISTRICT_LABEL_FILL
		var name_text: String = TranslationServer.translate(CrimeSystem.get_district_name_key(d))
		var open: bool = TabletModel.is_district_open(d)
		var name_fit: Dictionary = fit_label(bold_font, name_text, room, DISTRICT_NAME_SIZE, DISTRICT_NAME_MIN_SIZE)
		var name_lines: PackedStringArray = name_fit["lines"] as PackedStringArray
		var name_size: int = int(name_fit["size"])
		var line_px: float = float(name_size) * LABEL_LINE_SPACING
		# The second line: the crime number (open) or "not open yet" (closed), scaled like the name.
		var second_text: String = TranslationServer.translate("MAP_DISTRICT_CLOSED")
		var second_size: int = STREET_NAME_SIZE
		var second_color: Color = LABEL_DIM
		if open:
			var tier: int = CrimeSystem.get_tier(d)
			second_text = str(TabletModel.crime_display_value(CrimeSystem.get_crime(d)))
			second_size = maxi(roundi(float(DISTRICT_NUMBER_SIZE) * float(name_size) / float(DISTRICT_NAME_SIZE)),
				DISTRICT_NAME_MIN_SIZE)
			second_color = CrimeSystem.get_tier_color(tier).lightened(0.2)
		else:
			second_size = int(fit_label(font, second_text, room, STREET_NAME_SIZE, CLOSED_NOTE_MIN_SIZE)["size"])
		var second_px: float = float(second_size) * LABEL_LINE_SPACING
		var top: float = at.y - (line_px * float(name_lines.size()) + second_px) * 0.5
		for i: int in name_lines.size():
			draw_label(ci, name_lines[i], Vector2(at.x, top + line_px * (float(i) + 0.5)), name_size,
				LABEL if open else LABEL_DIM)
		draw_label(ci, second_text, Vector2(at.x, top + line_px * float(name_lines.size()) + second_px * 0.5),
			second_size, second_color, 0.0, open)


## Lines and font size for [param text] in [param max_width] pixels: one line at [param max_size] when it
## fits; else one line at the size that fits, not below [param min_size]; else (still too wide) one word per
## line at the size the longest word needs (not below [param min_size]). Returns {"lines", "size"}.
static func fit_label(f: Font, text: String, max_width: float, max_size: int, min_size: int) -> Dictionary:
	var width: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, max_size).x
	if width <= max_width:
		return {"lines": PackedStringArray([text]), "size": max_size}
	var size: int = clampi(floori(float(max_size) * max_width / maxf(width, 1.0)), min_size, max_size)
	var words: PackedStringArray = text.split(" ", false)
	if words.size() < 2 or f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= max_width:
		return {"lines": PackedStringArray([text]), "size": size}
	var widest: float = 0.0
	for word: String in words:
		widest = maxf(widest, f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, max_size).x)
	size = clampi(floori(float(max_size) * max_width / maxf(widest, 1.0)), min_size, max_size)
	return {"lines": words, "size": size}


# --- helpers ------------------------------------------------------------------------------------------

func _build_landmarks() -> void:
	_landmarks.clear()
	var sums: Dictionary = {}
	var counts: Dictionary = {}
	for layout: DistrictLayout in layouts:
		for m: Dictionary in layout.landmarks:
			if str(m.get("name_key", "")) != "":
				_landmarks.append({"kind": &"landmark", "key": str(m["name_key"]), "point": LayoutKit.landmark_rect(m).get_center()})
		if layout.district_index != CityPlan.SOUTH_QUARTER:
			continue
		for lot: Dictionary in layout.lots:
			var kind: StringName = StringName(str(lot.get("kind", "building")))
			if not LANDMARK_KEYS.has(kind):
				continue
			var rect: Rect2 = lot.get("rect", Rect2()) as Rect2
			sums[kind] = (sums.get(kind, Vector2.ZERO) as Vector2) + rect.get_center()
			counts[kind] = int(counts.get(kind, 0)) + 1
	for kind: StringName in sums:
		_landmarks.append({"kind": kind, "key": LANDMARK_KEYS[kind],
			"point": (sums[kind] as Vector2) / float(counts[kind])})


func _screen_rect(proj: MapProjection, rect: Rect2) -> Rect2:
	var a: Vector2 = proj.world_to_map(rect.position)
	var b: Vector2 = proj.world_to_map(rect.end)
	return Rect2(a, Vector2.ZERO).expand(b)


func _fill_rect(ci: CanvasItem, proj: MapProjection, rect: Rect2, color: Color) -> void:
	if is_zero_approx(proj.rotation):
		ci.draw_rect(_screen_rect(proj, rect), color)
		return
	var points: PackedVector2Array = PackedVector2Array([
		proj.world_to_map(rect.position),
		proj.world_to_map(Vector2(rect.end.x, rect.position.y)),
		proj.world_to_map(rect.end),
		proj.world_to_map(Vector2(rect.position.x, rect.end.y)),
	])
	ci.draw_colored_polygon(points, color)

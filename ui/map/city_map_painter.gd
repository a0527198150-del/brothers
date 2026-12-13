class_name CityMapPainter
extends RefCounted
## Draws the city on a CanvasItem through a MapProjection: sea, river and bridges, districts coloured by
## their crime meter (with a pattern per tier, partF colour-blind rule) or grey while closed, the ring
## and coast roads, streets and lots from the DistrictLayout data, landmarks, street names and district
## names. Shared by the tablet map tab, the M map and the HUD minimap. Pure 2D drawing, no 3D render.

const WATER: Color = Color(0.09, 0.19, 0.32)
const WATER_EDGE: Color = Color(0.2, 0.35, 0.52)
const LAND: Color = Color(0.15, 0.165, 0.19)
const ROAD: Color = Color(0.42, 0.44, 0.48)
const MAIN_ROAD: Color = Color(0.83, 0.67, 0.25)
const BRIDGE: Color = Color(0.5, 0.52, 0.56)
const BUILDING: Color = Color(0.25, 0.27, 0.31)
const CLOSED_FILL: Color = Color(0.32, 0.33, 0.35, 0.75)
const ELEVATED: Color = Color(0.62, 0.64, 0.68)
const LABEL: Color = Color(0.96, 0.96, 0.93)
const LABEL_DIM: Color = Color(0.75, 0.78, 0.82)
const LABEL_SHADOW: Color = Color(0.0, 0.0, 0.0, 0.8)
## Map labels are Hebrew: laid out right to left even when they start with a number ("471 m").
const LABEL_DIRECTION: TextServer.Direction = TextServer.DIRECTION_RTL
const LABEL_JUSTIFY: int = TextServer.JUSTIFICATION_KASHIDA | TextServer.JUSTIFICATION_WORD_BOUND
const DISTRICT_ALPHA: float = 0.2
const DISTRICT_ALPHA_CLOSE: float = 0.1
const PATTERN_ALPHA: float = 0.28
const MIN_ROAD_PX: float = 1.5
const MIN_LOT_PX: float = 1.0
const DASH_PX: float = 8.0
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

const LOT_COLORS: Dictionary = {
	&"station": Color(0.2, 0.37, 0.75),
	&"yard": Color(0.3, 0.31, 0.33),
	&"court": Color(0.27, 0.48, 0.33),
	&"tower": Color(0.36, 0.33, 0.4),
	&"warehouse": Color(0.45, 0.35, 0.24),
	&"garage": Color(0.43, 0.38, 0.3),
	&"tunnel": Color(0.08, 0.08, 0.1),
	&"club": Color(0.4, 0.33, 0.52),
	&"grocery": Color(0.24, 0.47, 0.5),
	&"lookout": Color(0.3, 0.3, 0.36),
}
## Landmarks with a name on the map (one label per kind; the three towers share one).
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


## Draws everything below the markers. [param detail]: true for the big maps (lots, names, patterns),
## false for the minimap (shapes only). [param with_lots] draws the building blocks without the names.
## Draws the city. [param detail] adds landmark icons and (with [param with_names]) every name; a caller
## that draws markers can pass [param with_names] false and call [method draw_names] after its markers, so
## names stay readable on top.
func draw_city(ci: CanvasItem, proj: MapProjection, detail: bool, with_lots: bool = false,
		with_names: bool = true) -> void:
	if data == null:
		return
	var view_world: Rect2 = proj.visible_world_rect()
	_fill_rect(ci, proj, data.map_bounds, WATER)
	_fill_rect(ci, proj, data.city_bounds, LAND)
	_draw_districts(ci, proj, view_world, detail)
	for sea: Rect2 in data.sea_rects:
		_fill_rect(ci, proj, sea, WATER)
	for river: Rect2 in data.river_rects:
		_fill_rect(ci, proj, river, WATER)
	_draw_layout_streets(ci, proj, view_world)
	_draw_polyline(ci, proj, data.coast_road, MAIN_ROAD, data.main_road_width_m)
	_draw_polyline(ci, proj, data.ring_road, MAIN_ROAD, data.main_road_width_m)
	for bridge: Rect2 in data.bridge_rects:
		_fill_rect(ci, proj, bridge, BRIDGE)
	_draw_dashed(ci, proj, data.tunnel_line, MAIN_ROAD.darkened(0.35), maxf(proj.meters_to_pixels(10.0), 2.0))
	if (detail or with_lots) and proj.pixels_per_meter >= settings.lot_min_ppm:
		_draw_lots(ci, proj, view_world)
	_draw_elevated(ci, proj)
	if detail and proj.pixels_per_meter >= settings.street_label_min_ppm:
		_draw_landmark_icons(ci, proj)
	if detail and with_names:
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


func _draw_layout_streets(ci: CanvasItem, proj: MapProjection, view_world: Rect2) -> void:
	for layout: DistrictLayout in layouts:
		for street: Dictionary in layout.streets:
			var rect: Rect2 = layout.street_rect(street)
			if not rect.intersects(view_world):
				continue
			var ends: PackedVector2Array = _street_ends(street)
			var width: float = maxf(proj.meters_to_pixels(float(street.get("half_road", 6.0)) * 2.0), MIN_ROAD_PX)
			ci.draw_line(proj.world_to_map(ends[0]), proj.world_to_map(ends[1]), ROAD, width)


func _draw_lots(ci: CanvasItem, proj: MapProjection, view_world: Rect2) -> void:
	for layout: DistrictLayout in layouts:
		for lot: Dictionary in layout.lots:
			var rect: Rect2 = lot.get("rect", Rect2()) as Rect2
			if not rect.intersects(view_world):
				continue
			var kind: StringName = StringName(str(lot.get("kind", "building")))
			var color: Color = LOT_COLORS.get(kind, BUILDING) as Color
			if proj.meters_to_pixels(minf(rect.size.x, rect.size.y)) < MIN_LOT_PX:
				continue
			_fill_rect(ci, proj, rect, color)


func _draw_elevated(ci: CanvasItem, proj: MapProjection) -> void:
	for layout: DistrictLayout in layouts:
		for segment: Dictionary in layout.elevated:
			var a: Vector3 = segment.get("from", Vector3.ZERO) as Vector3
			var b: Vector3 = segment.get("to", Vector3.ZERO) as Vector3
			var line: PackedVector2Array = PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z)])
			_draw_dashed(ci, proj, line, ELEVATED, maxf(proj.meters_to_pixels(4.0), 1.5))


func _draw_street_names(ci: CanvasItem, proj: MapProjection, view_world: Rect2) -> void:
	for layout: DistrictLayout in layouts:
		for street: Dictionary in layout.streets:
			var key: String = str(street.get("name_key", ""))
			if key == "":
				continue
			var ends: PackedVector2Array = _street_ends(street)
			var a: Vector2 = ends[0]
			var b: Vector2 = ends[1]
			# Middle of the part that is on screen, so a long street keeps its name in view.
			var seg_rect: Rect2 = Rect2(a, Vector2.ZERO).expand(b).grow(1.0)
			var part: Rect2 = seg_rect.intersection(view_world)
			if part.size.x <= 0.0 or part.size.y <= 0.0:
				continue
			var mid_world: Vector2 = part.get_center()
			var is_avenue: bool = int(street.get("axis", DistrictLayout.AXIS_X)) == DistrictLayout.AXIS_Z
			if is_avenue:
				mid_world.x = a.x
			else:
				mid_world.y = a.y
			var angle: float = (-PI * 0.5 if is_avenue else 0.0) + proj.rotation
			draw_label(ci, TranslationServer.translate(key), proj.world_to_map(mid_world), STREET_NAME_SIZE,
				LABEL_DIM, angle, false)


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
	var color: Color = LOT_COLORS.get(kind, BUILDING) as Color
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


static func _street_ends(street: Dictionary) -> PackedVector2Array:
	var c: float = float(street.get("coord", 0.0))
	var a: float = float(street.get("from", 0.0))
	var b: float = float(street.get("to", 0.0))
	if int(street.get("axis", DistrictLayout.AXIS_X)) == DistrictLayout.AXIS_X:
		return PackedVector2Array([Vector2(a, c), Vector2(b, c)])
	return PackedVector2Array([Vector2(c, a), Vector2(c, b)])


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


func _draw_polyline(ci: CanvasItem, proj: MapProjection, line: PackedVector2Array, color: Color, width_m: float) -> void:
	if line.size() < 2:
		return
	var points: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in line:
		points.append(proj.world_to_map(p))
	ci.draw_polyline(points, color, maxf(proj.meters_to_pixels(width_m), MIN_ROAD_PX * 1.5))


func _draw_dashed(ci: CanvasItem, proj: MapProjection, line: PackedVector2Array, color: Color, width: float) -> void:
	for i: int in line.size() - 1:
		ci.draw_dashed_line(proj.world_to_map(line[i]), proj.world_to_map(line[i + 1]), color, width, DASH_PX)

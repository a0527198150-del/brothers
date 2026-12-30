class_name MapIcons
extends RefCounted
## Small vector icons for the maps (partF: story = gold star, side = blue triangle, dispatch = megaphone,
## spy = small eye, station, hospital, garage, units with their number, marks A / B / C as a blue diamond,
## cameras blue / red / grey), plus the player arrow, the police car and the waypoint.

const GOLD: Color = Color("#D4A72C")
const SIREN_BLUE: Color = Color("#1F5FD6")
const SIREN_RED: Color = Color("#C8102E")
const OFF_WHITE: Color = Color("#F2F2EE")
const SILVER: Color = Color("#C0C6CE")
const OUTLINE: Color = Color(0.0, 0.0, 0.0, 0.85)
const DISPATCH_COLOR: Color = Color("#E07B2A")
const SPY_COLOR: Color = Color(0.55, 0.78, 0.55)
const CAMERA_FREE: Color = Color(0.55, 0.57, 0.6)
const HOSPITAL_COLOR: Color = Color(0.22, 0.6, 0.45)
const GARAGE_COLOR: Color = Color(0.5, 0.45, 0.38)
const STAR_POINTS: int = 5
const STAR_INNER: float = 0.45
const LABEL_SIZE: int = 13
const SHORTCUT_COLOR: Color = Color(0.16, 0.5, 0.3)
const BALL_COLOR: Color = Color(0.93, 0.47, 0.13)


## A passage: a green disc with an arrow up and an arrow down.
static func draw_shortcut(ci: CanvasItem, at: Vector2, r: float) -> void:
	ci.draw_circle(at, r * 0.86, OUTLINE)
	ci.draw_circle(at, r * 0.86 - 1.5, SHORTCUT_COLOR)
	for side: float in [-1.0, 1.0]:
		var x: float = side * r * 0.3
		var tip: Vector2 = at + Vector2(x, -side * r * 0.55)
		ci.draw_line(at + Vector2(x, side * r * 0.45), tip, Color.WHITE, maxf(1.5, r * 0.16))
		ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-r * 0.24, side * r * 0.32), tip + Vector2(r * 0.24, side * r * 0.32)]), Color.WHITE)


## Draws the icon of a MapMarkers [param kind] at [param at] with radius [param r]; [param label] is the
## unit number or mark letter.
static func draw_marker(ci: CanvasItem, kind: StringName, at: Vector2, r: float, label: String, font: Font) -> void:
	match kind:
		MapMarkers.KIND_STORY:
			draw_star(ci, at, r, GOLD)
		MapMarkers.KIND_SIDE:
			draw_triangle(ci, at, r, SIREN_BLUE)
			draw_exclamation(ci, at + Vector2(0.0, r * 0.12), r * 0.62)
		MapMarkers.KIND_DISPATCH:
			draw_megaphone(ci, at, r)
		MapMarkers.KIND_SPY:
			draw_basketball(ci, at, r)
		MapMarkers.KIND_PARTNER:
			draw_star(ci, at, r, SILVER)
			ci.draw_circle(at, r * 0.42, SIREN_BLUE)
		MapMarkers.KIND_UNIT:
			draw_badge(ci, at, r, SIREN_BLUE, label, font)
		MapMarkers.KIND_MARK:
			draw_diamond(ci, at, r, SIREN_BLUE, label, font)
		MapMarkers.KIND_CAMERA:
			draw_camera(ci, at, r, SIREN_BLUE)
		MapMarkers.KIND_CAMERA_BROKEN:
			draw_camera(ci, at, r, SIREN_RED)
		MapMarkers.KIND_CAMERA_FREE:
			draw_camera(ci, at, r, CAMERA_FREE)
		MapMarkers.KIND_STATION:
			draw_station(ci, at, r)
		MapMarkers.KIND_HOSPITAL:
			draw_plus_square(ci, at, r, HOSPITAL_COLOR)
		MapMarkers.KIND_GARAGE:
			draw_badge(ci, at, r, GARAGE_COLOR, label, font)
		MapMarkers.KIND_WAYPOINT:
			draw_waypoint(ci, at, r)
		MapMarkers.KIND_SHORTCUT:
			draw_shortcut(ci, at, r)
		_:
			if MapLayers.draw_marker(ci, kind, at, r):
				return
			ci.draw_circle(at, r, OUTLINE)
			ci.draw_circle(at, r - 2.0, SILVER)


static func draw_star(ci: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	var outline: PackedVector2Array = PackedVector2Array()
	for i: int in STAR_POINTS * 2:
		var radius: float = r if i % 2 == 0 else r * STAR_INNER
		var angle: float = -PI * 0.5 + PI * float(i) / float(STAR_POINTS)
		points.append(at + Vector2(cos(angle), sin(angle)) * radius)
		outline.append(at + Vector2(cos(angle), sin(angle)) * (radius + 2.0))
	ci.draw_colored_polygon(outline, OUTLINE)
	ci.draw_colored_polygon(points, color)


static func draw_triangle(ci: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	var outer: PackedVector2Array = _triangle(at, r + 2.5)
	ci.draw_colored_polygon(outer, OUTLINE)
	ci.draw_colored_polygon(_triangle(at, r), color)


static func draw_megaphone(ci: CanvasItem, at: Vector2, r: float) -> void:
	ci.draw_circle(at, r + 2.0, OUTLINE)
	ci.draw_circle(at, r, DISPATCH_COLOR)
	var s: float = r * 0.55
	var horn: PackedVector2Array = PackedVector2Array([
		at + Vector2(-s, -s * 0.35), at + Vector2(s * 0.7, -s), at + Vector2(s * 0.7, s), at + Vector2(-s, s * 0.35)])
	ci.draw_colored_polygon(horn, OFF_WHITE)
	ci.draw_rect(Rect2(at + Vector2(-s * 1.25, -s * 0.35), Vector2(s * 0.3, s * 0.7)), OFF_WHITE)


## A white exclamation mark (a resident with a request).
static func draw_exclamation(ci: CanvasItem, at: Vector2, r: float) -> void:
	ci.draw_line(at + Vector2(0.0, -r), at + Vector2(0.0, r * 0.25), OFF_WHITE, r * 0.42)
	ci.draw_circle(at + Vector2(0.0, r * 0.78), r * 0.24, OFF_WHITE)


## An orange basketball (the little spies).
static func draw_basketball(ci: CanvasItem, at: Vector2, r: float) -> void:
	ci.draw_circle(at, r + 2.0, OUTLINE)
	ci.draw_circle(at, r, BALL_COLOR)
	ci.draw_line(at + Vector2(-r, 0.0), at + Vector2(r, 0.0), OUTLINE, 1.5)
	ci.draw_line(at + Vector2(0.0, -r), at + Vector2(0.0, r), OUTLINE, 1.5)
	ci.draw_arc(at + Vector2(-r * 1.25, 0.0), r * 0.95, -0.72, 0.72, 10, OUTLINE, 1.5)
	ci.draw_arc(at + Vector2(r * 1.25, 0.0), r * 0.95, PI - 0.72, PI + 0.72, 10, OUTLINE, 1.5)


static func draw_eye(ci: CanvasItem, at: Vector2, r: float) -> void:
	ci.draw_circle(at, r + 2.0, OUTLINE)
	ci.draw_circle(at, r, Color(0.16, 0.2, 0.18))
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in 16:
		var angle: float = TAU * float(i) / 16.0
		points.append(at + Vector2(cos(angle) * r * 0.8, sin(angle) * r * 0.42))
	ci.draw_colored_polygon(points, SPY_COLOR)
	ci.draw_circle(at, r * 0.3, OUTLINE)


static func draw_badge(ci: CanvasItem, at: Vector2, r: float, color: Color, label: String, font: Font) -> void:
	var rect: Rect2 = Rect2(at - Vector2(r, r * 0.8), Vector2(r * 2.0, r * 1.6))
	ci.draw_rect(rect.grow(2.0), OUTLINE)
	ci.draw_rect(rect, color)
	_draw_center_text(ci, at, label, font, OFF_WHITE)


static func draw_diamond(ci: CanvasItem, at: Vector2, r: float, color: Color, label: String, font: Font) -> void:
	ci.draw_colored_polygon(_diamond(at, r + 2.5), OUTLINE)
	ci.draw_colored_polygon(_diamond(at, r), color)
	_draw_center_text(ci, at, label, font, OFF_WHITE)


static func draw_camera(ci: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	var body: Rect2 = Rect2(at - Vector2(r * 0.9, r * 0.55), Vector2(r * 1.3, r * 1.1))
	ci.draw_rect(body.grow(2.0), OUTLINE)
	ci.draw_rect(body, color)
	var lens: PackedVector2Array = PackedVector2Array([
		Vector2(body.end.x, at.y - r * 0.2), Vector2(at.x + r, at.y - r * 0.55), Vector2(at.x + r, at.y + r * 0.55),
		Vector2(body.end.x, at.y + r * 0.2)])
	ci.draw_colored_polygon(lens, color.lightened(0.2))


## Police station: silver shield with a blue centre.
static func draw_station(ci: CanvasItem, at: Vector2, r: float) -> void:
	var shield: PackedVector2Array = PackedVector2Array([
		at + Vector2(-r, -r), at + Vector2(r, -r), at + Vector2(r, r * 0.2), at + Vector2(0.0, r * 1.2),
		at + Vector2(-r, r * 0.2)])
	var outline: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in shield:
		outline.append(at + (p - at) * ((r + 2.5) / r))
	ci.draw_colored_polygon(outline, OUTLINE)
	ci.draw_colored_polygon(shield, SILVER)
	draw_star(ci, at + Vector2(0.0, -r * 0.05), r * 0.55, SIREN_BLUE)


static func draw_plus_square(ci: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	var rect: Rect2 = Rect2(at - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
	ci.draw_rect(rect.grow(2.0), OUTLINE)
	ci.draw_rect(rect, color)
	ci.draw_rect(Rect2(at - Vector2(r * 0.2, r * 0.65), Vector2(r * 0.4, r * 1.3)), OFF_WHITE)
	ci.draw_rect(Rect2(at - Vector2(r * 0.65, r * 0.2), Vector2(r * 1.3, r * 0.4)), OFF_WHITE)


## Waypoint: blue diamond with a white centre (partF: route in siren blue).
static func draw_waypoint(ci: CanvasItem, at: Vector2, r: float) -> void:
	ci.draw_colored_polygon(_diamond(at, r + 3.0), OUTLINE)
	ci.draw_colored_polygon(_diamond(at, r), SIREN_BLUE)
	ci.draw_colored_polygon(_diamond(at, r * 0.4), OFF_WHITE)


## Player arrow pointing at [param angle] (0 = up on screen, clockwise).
static func draw_player(ci: CanvasItem, at: Vector2, r: float, angle: float) -> void:
	var tip: Vector2 = Vector2(0.0, -r * 1.25)
	var left: Vector2 = Vector2(-r * 0.85, r * 0.85)
	var notch: Vector2 = Vector2(0.0, r * 0.4)
	var right: Vector2 = Vector2(r * 0.85, r * 0.85)
	var shape: PackedVector2Array = PackedVector2Array()
	var outline: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in [tip, right, notch, left]:
		shape.append(at + p.rotated(angle))
		outline.append(at + (p * 1.3).rotated(angle))
	ci.draw_colored_polygon(outline, OUTLINE)
	ci.draw_colored_polygon(shape, GOLD)


## Police car seen from above: black and white body with a red / blue light bar.
static func draw_police_car(ci: CanvasItem, at: Vector2, r: float, angle: float) -> void:
	ci.draw_set_transform(at, angle, Vector2.ONE)
	var body: Rect2 = Rect2(Vector2(-r * 0.6, -r * 1.1), Vector2(r * 1.2, r * 2.2))
	ci.draw_rect(body.grow(2.0), OUTLINE)
	ci.draw_rect(body, Color(0.08, 0.08, 0.09))
	ci.draw_rect(Rect2(Vector2(-r * 0.6, -r * 0.35), Vector2(r * 1.2, r * 0.7)), OFF_WHITE)
	ci.draw_rect(Rect2(Vector2(-r * 0.5, -r * 0.12), Vector2(r * 0.5, r * 0.24)), SIREN_RED)
	ci.draw_rect(Rect2(Vector2(0.0, -r * 0.12), Vector2(r * 0.5, r * 0.24)), SIREN_BLUE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _triangle(at: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0.0, -r), at + Vector2(r * 0.95, r * 0.75), at + Vector2(-r * 0.95, r * 0.75)])


static func _diamond(at: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0.0, -r), at + Vector2(r, 0.0), at + Vector2(0.0, r), at + Vector2(-r, 0.0)])


static func _draw_center_text(ci: CanvasItem, at: Vector2, label: String, font: Font, color: Color) -> void:
	if label == "" or font == null:
		return
	var size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE)
	var pos: Vector2 = at + Vector2(-size.x * 0.5, (font.get_ascent(LABEL_SIZE) - font.get_descent(LABEL_SIZE)) * 0.5)
	ci.draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, color)

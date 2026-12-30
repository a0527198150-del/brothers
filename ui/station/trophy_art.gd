class_name TrophyArt
extends RefCounted
## Drawn pictures of the trophies (display case, tablet). Every shape is drawn in an 80 x 80 box.

const BRASS: Color = Color(0.82, 0.62, 0.24)
const STEEL: Color = Color(0.7, 0.73, 0.78)
const DARK: Color = Color(0.1, 0.11, 0.13)


static func draw(canvas: CanvasItem, rect: Rect2, trophy_id: StringName) -> void:
	var s: float = rect.size.x / 80.0
	var o: Vector2 = rect.position
	var p: Callable = func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match trophy_id:
		&"snake_chain":
			for index: int in 11:
				var a: float = PI * 0.1 + float(index) / 10.0 * PI * 0.8
				canvas.draw_arc(p.call(40.0 + cos(a) * 28.0, 12.0 + sin(a) * 34.0), 5.0 * s, 0.0, TAU, 12, STEEL, 2.2 * s, true)
			_medal(canvas, p.call(40.0, 58.0), s, WardrobeMedals.COLORS[trophy_id])
		&"baron_cane":
			canvas.draw_line(p.call(24.0, 74.0), p.call(50.0, 14.0), Color(0.25, 0.14, 0.08), 5.0 * s)
			canvas.draw_circle(p.call(52.0, 11.0), 8.0 * s, BRASS)
			_medal(canvas, p.call(62.0, 52.0), s * 0.8, WardrobeMedals.COLORS[trophy_id])
		&"captain_cap":
			canvas.draw_colored_polygon(PackedVector2Array([p.call(12.0, 34.0), p.call(24.0, 14.0), p.call(56.0, 14.0), p.call(68.0, 34.0)]), Color(0.93, 0.94, 0.95))
			canvas.draw_rect(Rect2(p.call(16.0, 34.0), Vector2(48.0, 9.0) * s), Color(0.08, 0.12, 0.25))
			canvas.draw_colored_polygon(PackedVector2Array([p.call(18.0, 43.0), p.call(62.0, 43.0), p.call(54.0, 52.0), p.call(26.0, 52.0)]), DARK)
			canvas.draw_circle(p.call(40.0, 30.0), 6.0 * s, BRASS)
			_medal(canvas, p.call(64.0, 62.0), s * 0.7, WardrobeMedals.COLORS[trophy_id])
		&"fox_pin":
			canvas.draw_colored_polygon(PackedVector2Array([p.call(14.0, 16.0), p.call(30.0, 28.0), p.call(50.0, 28.0), p.call(66.0, 16.0), p.call(58.0, 46.0), p.call(40.0, 66.0), p.call(22.0, 46.0)]), STEEL)
			canvas.draw_circle(p.call(32.0, 40.0), 3.0 * s, DARK)
			canvas.draw_circle(p.call(48.0, 40.0), 3.0 * s, DARK)
			canvas.draw_circle(p.call(40.0, 60.0), 3.5 * s, DARK)
		&"black_rook":
			canvas.draw_rect(Rect2(p.call(22.0, 64.0), Vector2(36.0, 10.0) * s), DARK.lightened(0.1))
			canvas.draw_colored_polygon(PackedVector2Array([p.call(28.0, 64.0), p.call(31.0, 30.0), p.call(49.0, 30.0), p.call(52.0, 64.0)]), DARK)
			canvas.draw_rect(Rect2(p.call(25.0, 20.0), Vector2(30.0, 11.0) * s), DARK)
			for x: float in [25.0, 36.0, 47.0]:
				canvas.draw_rect(Rect2(p.call(x, 12.0), Vector2(8.0, 9.0) * s), DARK)
			canvas.draw_line(p.call(33.0, 34.0), p.call(31.0, 62.0), Color(0.45, 0.48, 0.55), 1.6 * s)
			_star(canvas, p.call(62.0, 20.0), 9.0 * s, BRASS)
		&"first_cuffs":
			canvas.draw_arc(p.call(26.0, 42.0), 16.0 * s, 0.0, TAU, 24, Color(0.92, 0.92, 0.88), 5.0 * s, true)
			canvas.draw_arc(p.call(54.0, 42.0), 16.0 * s, 0.0, TAU, 24, Color(0.92, 0.92, 0.88), 5.0 * s, true)
			canvas.draw_rect(Rect2(p.call(35.0, 36.0), Vector2(10.0, 11.0) * s), Color(0.92, 0.92, 0.88))
		&"warehouse_sign", &"hundred_arrests":
			canvas.draw_rect(Rect2(p.call(8.0, 22.0), Vector2(64.0, 36.0) * s), Color(0.55, 0.16, 0.12) if trophy_id == &"warehouse_sign" else BRASS)
			canvas.draw_rect(Rect2(p.call(8.0, 22.0), Vector2(64.0, 36.0) * s), Color(0.95, 0.92, 0.85), false, 2.0 * s)
			canvas.draw_string(UIManager.get_font(&"title_black"), p.call(8.0, 49.0), "9" if trophy_id == &"warehouse_sign" else "100", HORIZONTAL_ALIGNMENT_CENTER, 64.0 * s, roundi(28.0 * s), Color(0.95, 0.92, 0.85))
		&"father_photo", &"kids_home":
			canvas.draw_rect(Rect2(p.call(18.0, 8.0), Vector2(44.0, 60.0) * s), Color(0.45, 0.31, 0.16))
			canvas.draw_rect(Rect2(p.call(23.0, 13.0), Vector2(34.0, 50.0) * s), Color(0.8, 0.72, 0.56) if trophy_id == &"father_photo" else Color(0.75, 0.88, 0.96))
			if trophy_id == &"father_photo":
				canvas.draw_circle(p.call(40.0, 31.0), 6.0 * s, Color(0.4, 0.31, 0.22))
				canvas.draw_rect(Rect2(p.call(31.0, 38.0), Vector2(18.0, 24.0) * s), Color(0.22, 0.19, 0.18))
			else:
				canvas.draw_rect(Rect2(p.call(29.0, 38.0), Vector2(22.0, 18.0) * s), Color(0.82, 0.35, 0.25))
				canvas.draw_colored_polygon(PackedVector2Array([p.call(26.0, 38.0), p.call(40.0, 26.0), p.call(54.0, 38.0)]), Color(0.3, 0.42, 0.75))
				canvas.draw_circle(p.call(50.0, 20.0), 4.5 * s, Color(0.98, 0.82, 0.25))
		&"clean_hands":
			for x: float in [16.0, 44.0]:
				canvas.draw_rect(Rect2(p.call(x, 32.0), Vector2(20.0, 32.0) * s), Color(0.95, 0.95, 0.93))
				for finger: int in 4:
					canvas.draw_rect(Rect2(p.call(x + float(finger) * 5.0, 14.0), Vector2(4.2, 20.0) * s), Color(0.95, 0.95, 0.93))
				canvas.draw_line(p.call(x, 58.0), p.call(x + 20.0, 58.0), Color(0.7, 0.72, 0.75), 1.5 * s)
		&"life_keeper":
			_medal(canvas, p.call(40.0, 40.0), s * 1.35, WardrobeMedals.COLORS[trophy_id])
		&"sealed_case":
			canvas.draw_rect(Rect2(p.call(12.0, 16.0), Vector2(56.0, 46.0) * s), Color(0.78, 0.64, 0.38))
			canvas.draw_rect(Rect2(p.call(12.0, 10.0), Vector2(24.0, 8.0) * s), Color(0.78, 0.64, 0.38))
			canvas.draw_line(p.call(12.0, 39.0), p.call(68.0, 39.0), Color(0.6, 0.1, 0.1), 3.0 * s)
			canvas.draw_circle(p.call(40.0, 39.0), 9.0 * s, Color(0.62, 0.08, 0.1))
			_star(canvas, p.call(40.0, 39.0), 5.5 * s, Color(0.9, 0.6, 0.55))
		_:
			_place_trophy(canvas, p, s, trophy_id)


## What the cleaned districts gave.
static func _place_trophy(canvas: CanvasItem, p: Callable, s: float, trophy_id: StringName) -> void:
	match trophy_id:
		&"clean_south":
			canvas.draw_arc(p.call(24.0, 26.0), 12.0 * s, 0.0, TAU, 22, BRASS, 6.0 * s, true)
			canvas.draw_line(p.call(33.0, 34.0), p.call(64.0, 62.0), BRASS, 6.0 * s)
			canvas.draw_line(p.call(54.0, 54.0), p.call(48.0, 62.0), BRASS, 5.0 * s)
			canvas.draw_line(p.call(62.0, 61.0), p.call(56.0, 68.0), BRASS, 5.0 * s)
		&"clean_market":
			canvas.draw_line(p.call(40.0, 12.0), p.call(40.0, 66.0), BRASS, 4.0 * s)
			canvas.draw_line(p.call(14.0, 22.0), p.call(66.0, 22.0), BRASS, 4.0 * s)
			for x: float in [14.0, 66.0]:
				canvas.draw_line(p.call(x, 22.0), p.call(x - 8.0, 44.0), BRASS, 1.5 * s)
				canvas.draw_line(p.call(x, 22.0), p.call(x + 8.0, 44.0), BRASS, 1.5 * s)
				canvas.draw_colored_polygon(PackedVector2Array([p.call(x - 11.0, 44.0), p.call(x + 11.0, 44.0), p.call(x + 6.0, 51.0), p.call(x - 6.0, 51.0)]), BRASS)
			canvas.draw_rect(Rect2(p.call(26.0, 66.0), Vector2(28.0, 6.0) * s), BRASS.darkened(0.2))
		&"clean_industrial":
			var hexagon: PackedVector2Array = PackedVector2Array()
			for index: int in 6:
				hexagon.append(p.call(40.0 + cos(TAU * float(index) / 6.0) * 21.0, 24.0 + sin(TAU * float(index) / 6.0) * 15.0) as Vector2)
			canvas.draw_rect(Rect2(p.call(31.0, 30.0), Vector2(18.0, 42.0) * s), BRASS.darkened(0.15))
			for line: int in 6:
				canvas.draw_line(p.call(31.0, 42.0 + float(line) * 5.0), p.call(49.0, 39.0 + float(line) * 5.0), BRASS.darkened(0.5), 1.6 * s)
			canvas.draw_colored_polygon(hexagon, BRASS)
		&"clean_harbor":
			canvas.draw_colored_polygon(PackedVector2Array([p.call(30.0, 72.0), p.call(34.0, 24.0), p.call(46.0, 24.0), p.call(50.0, 72.0)]), Color(0.92, 0.93, 0.94))
			for band: int in 3:
				canvas.draw_rect(Rect2(p.call(32.0, 32.0 + float(band) * 14.0), Vector2(16.0, 6.0) * s), Color(0.78, 0.14, 0.14))
			canvas.draw_rect(Rect2(p.call(34.0, 13.0), Vector2(12.0, 11.0) * s), Color(1.0, 0.88, 0.45))
			canvas.draw_colored_polygon(PackedVector2Array([p.call(31.0, 13.0), p.call(40.0, 5.0), p.call(49.0, 13.0)]), Color(0.78, 0.14, 0.14))
		&"clean_downtown":
			canvas.draw_rect(Rect2(p.call(28.0, 20.0), Vector2(24.0, 52.0) * s), Color(0.8, 0.76, 0.66))
			canvas.draw_colored_polygon(PackedVector2Array([p.call(25.0, 20.0), p.call(40.0, 4.0), p.call(55.0, 20.0)]), Color(0.3, 0.45, 0.42))
			canvas.draw_circle(p.call(40.0, 32.0), 9.0 * s, Color(0.97, 0.96, 0.9))
			canvas.draw_line(p.call(40.0, 32.0), p.call(40.0, 26.0), DARK, 1.6 * s)
			canvas.draw_line(p.call(40.0, 32.0), p.call(45.0, 34.0), DARK, 1.6 * s)
		&"clean_hill":
			canvas.draw_rect(Rect2(p.call(10.0, 14.0), Vector2(60.0, 46.0) * s), Color(0.5, 0.36, 0.16))
			canvas.draw_rect(Rect2(p.call(15.0, 19.0), Vector2(50.0, 36.0) * s), Color(0.95, 0.68, 0.4))
			canvas.draw_circle(p.call(40.0, 36.0), 7.0 * s, Color(1.0, 0.9, 0.55))
			canvas.draw_colored_polygon(PackedVector2Array([p.call(15.0, 55.0), p.call(28.0, 34.0), p.call(42.0, 46.0), p.call(54.0, 32.0), p.call(65.0, 48.0), p.call(65.0, 55.0)]), Color(0.24, 0.32, 0.25))
		_:
			canvas.draw_line(p.call(18.0, 10.0), p.call(18.0, 72.0), STEEL, 3.0 * s)
			for row: int in 4:
				for column: int in 5:
					canvas.draw_rect(Rect2(p.call(20.0 + float(column) * 10.0, 12.0 + float(row) * 9.0), Vector2(10.0, 9.0) * s), DARK if (row + column) % 2 == 0 else Color(0.95, 0.95, 0.93))


static func _medal(canvas: CanvasItem, at: Vector2, s: float, ribbon: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-9.0, -26.0) * s, at + Vector2(9.0, -26.0) * s, at + Vector2(5.0, -6.0) * s, at + Vector2(-5.0, -6.0) * s]), ribbon)
	canvas.draw_circle(at + Vector2(0.0, 4.0) * s, 12.0 * s, BRASS)
	canvas.draw_circle(at + Vector2(0.0, 4.0) * s, 9.0 * s, BRASS.darkened(0.25))
	_star(canvas, at + Vector2(0.0, 4.0) * s, 7.0 * s, BRASS.lightened(0.4))


static func _star(canvas: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in 10:
		var r: float = radius if index % 2 == 0 else radius * 0.45
		var a: float = -PI * 0.5 + TAU * float(index) / 10.0
		points.append(at + Vector2(cos(a), sin(a)) * r)
	canvas.draw_colored_polygon(points, color)

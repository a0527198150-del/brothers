class_name WorldEmblemDrawing
extends Control
## Draws the police emblem: silver shield badge, dark police cap on top, crossed pistol and rifle
## (each in its own colour). Used inside a SubViewport to make a texture.

const BG_COLOR: Color = Color(0.08, 0.1, 0.16)
const SILVER: Color = Color(0.8, 0.82, 0.86)
const SILVER_DARK: Color = Color(0.55, 0.57, 0.62)
const CAP_COLOR: Color = Color(0.08, 0.12, 0.26)
const CAP_BAND: Color = Color(0.03, 0.03, 0.05)
const GOLD: Color = Color(0.85, 0.68, 0.25)
const PISTOL_COLOR: Color = Color(0.42, 0.44, 0.48)
const PISTOL_DARK: Color = Color(0.2, 0.21, 0.24)
const RIFLE_METAL: Color = Color(0.3, 0.31, 0.34)
const RIFLE_WOOD: Color = Color(0.45, 0.27, 0.12)


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	draw_rect(Rect2(Vector2.ZERO, size), BG_COLOR)
	var c: Vector2 = size * 0.5 + Vector2(0.0, s * 0.04)
	# Crossed weapons behind the badge (pistol and rifle, each in its own colours).
	_draw_rifle(c + Vector2(0.0, s * 0.06), s, deg_to_rad(-48.0))
	_draw_pistol(c + Vector2(0.0, s * 0.06), s, deg_to_rad(48.0))
	s *= 0.82
	# Shield badge.
	var shield: PackedVector2Array = PackedVector2Array([
		c + Vector2(-0.3, -0.18) * s, c + Vector2(-0.12, -0.24) * s, c + Vector2(0.0, -0.3) * s,
		c + Vector2(0.12, -0.24) * s, c + Vector2(0.3, -0.18) * s, c + Vector2(0.28, 0.08) * s,
		c + Vector2(0.16, 0.26) * s, c + Vector2(0.0, 0.36) * s, c + Vector2(-0.16, 0.26) * s,
		c + Vector2(-0.28, 0.08) * s])
	draw_colored_polygon(shield, SILVER)
	var outline: PackedVector2Array = shield.duplicate()
	outline.append(shield[0])
	draw_polyline(outline, SILVER_DARK, s * 0.018, true)
	var inner: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in shield:
		inner.append(c + (p - c) * 0.72 + Vector2(0.0, s * 0.02))
	inner.append(inner[0])
	draw_polyline(inner, SILVER_DARK, s * 0.01, true)
	# Star in the middle of the badge.
	var star: PackedVector2Array = PackedVector2Array()
	for k: int in 10:
		var r: float = (0.11 if k % 2 == 0 else 0.045) * s
		var a: float = -PI * 0.5 + TAU * float(k) / 10.0
		star.append(c + Vector2(0.0, 0.05 * s) + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(star, GOLD)
	# Police cap on top of the badge.
	var cap_top: PackedVector2Array = PackedVector2Array([
		c + Vector2(-0.24, -0.33) * s, c + Vector2(-0.2, -0.43) * s, c + Vector2(0.0, -0.47) * s,
		c + Vector2(0.2, -0.43) * s, c + Vector2(0.24, -0.33) * s])
	draw_colored_polygon(cap_top, CAP_COLOR)
	draw_rect(Rect2(c + Vector2(-0.2, -0.34) * s, Vector2(0.4, 0.05) * s), CAP_BAND)
	var visor: PackedVector2Array = PackedVector2Array([
		c + Vector2(-0.2, -0.29) * s, c + Vector2(0.2, -0.29) * s, c + Vector2(0.14, -0.25) * s,
		c + Vector2(-0.14, -0.25) * s])
	draw_colored_polygon(visor, CAP_BAND)
	draw_circle(c + Vector2(0.0, -0.36) * s, s * 0.025, GOLD)


func _draw_pistol(c: Vector2, s: float, angle: float) -> void:
	var xf: Transform2D = Transform2D(angle, c)
	# Long barrel pointing "up" along the rotated axis, slide, trigger guard and a grip at the far end.
	draw_colored_polygon(xf * _rect_pts(Vector2(-0.04, -0.47), Vector2(0.04, 0.18), s), PISTOL_COLOR)
	draw_colored_polygon(xf * _rect_pts(Vector2(-0.015, -0.47), Vector2(0.015, 0.18), s), PISTOL_DARK)
	draw_colored_polygon(xf * _rect_pts(Vector2(0.0, 0.18), Vector2(0.16, 0.27), s), PISTOL_COLOR)
	draw_colored_polygon(xf * _rect_pts(Vector2(0.04, 0.25), Vector2(0.15, 0.43), s), PISTOL_DARK)


func _draw_rifle(c: Vector2, s: float, angle: float) -> void:
	var xf: Transform2D = Transform2D(angle, c)
	draw_colored_polygon(xf * _rect_pts(Vector2(-0.022, -0.52), Vector2(0.022, 0.05), s), RIFLE_METAL)
	draw_colored_polygon(xf * _rect_pts(Vector2(-0.04, -0.3), Vector2(0.04, 0.02), s), RIFLE_WOOD)
	draw_colored_polygon(xf * _rect_pts(Vector2(-0.05, 0.02), Vector2(0.05, 0.12), s), RIFLE_METAL)
	draw_colored_polygon(xf * _rect_pts(Vector2(-0.055, 0.12), Vector2(0.06, 0.5), s), RIFLE_WOOD)


func _rect_pts(a: Vector2, b: Vector2, s: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(a.x, a.y) * s, Vector2(b.x, a.y) * s, Vector2(b.x, b.y) * s,
			Vector2(a.x, b.y) * s])

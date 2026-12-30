class_name KitLeisure
extends RefCounted
## Sports, club and radio pieces for InteriorKit.put() (same rules as KitFurniture).

const LINE: Color = Color(0.9, 0.9, 0.86)
const BLACK: Color = Color(0.05, 0.05, 0.055)


## Painted lines of a basketball court on the floor, centred, long side along X. Options: w, d, color.
static func court_lines(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.SHELL
	var w: float = float(o.get("w", 18.0)) * 0.5
	var d: float = float(o.get("d", 11.0)) * 0.5
	var c: Color = o.get("color", LINE)
	_line(k, Vector2(-w, -d), Vector2(w, -d), c)
	_line(k, Vector2(-w, d), Vector2(w, d), c)
	_line(k, Vector2(-w, -d), Vector2(-w, d), c)
	_line(k, Vector2(w, -d), Vector2(w, d), c)
	_line(k, Vector2(0.0, -d), Vector2(0.0, d), c)
	_arc(k, Vector2.ZERO, 1.5, 0.0, TAU, 20, c)
	for s: float in [-1.0, 1.0]:
		var key_len: float = minf(4.6, w * 0.5)
		k.quad(&"in_solid", Vector3(s * (w - key_len * 0.5) - key_len * 0.5, 0.004, -1.6), Vector3(s * (w - key_len * 0.5) + key_len * 0.5, 0.004, -1.6),
				Vector3(s * (w - key_len * 0.5) + key_len * 0.5, 0.004, 1.6), Vector3(s * (w - key_len * 0.5) - key_len * 0.5, 0.004, 1.6), Vector3.UP, Color(0.5, 0.17, 0.11))
		for z: float in [-1.6, 1.6]:
			_line(k, Vector2(s * w, z), Vector2(s * (w - key_len), z), c)
		_line(k, Vector2(s * (w - key_len), -1.6), Vector2(s * (w - key_len), 1.6), c)
		_arc(k, Vector2(s * (w - key_len), 0.0), 1.6, PI * 0.5 if s > 0.0 else -PI * 0.5, PI * 1.5 if s > 0.0 else PI * 0.5, 12, c)


static func _line(k: InteriorKit, a: Vector2, b: Vector2, c: Color, t: float = 0.08) -> void:
	var d: Vector2 = (b - a).normalized() * t * 0.5
	var s: Vector2 = Vector2(-d.y, d.x)
	k.quad(&"in_solid", Vector3(a.x - s.x - d.x, 0.007, a.y - s.y - d.y), Vector3(b.x - s.x + d.x, 0.007, b.y - s.y + d.y),
			Vector3(b.x + s.x + d.x, 0.007, b.y + s.y + d.y), Vector3(a.x + s.x - d.x, 0.007, a.y + s.y - d.y), Vector3.UP, c)


static func _arc(k: InteriorKit, at: Vector2, r: float, a0: float, a1: float, n: int, c: Color) -> void:
	for q: int in n:
		var p: float = lerpf(a0, a1, float(q) / float(n))
		var p2: float = lerpf(a0, a1, float(q + 1) / float(n))
		_line(k, at + Vector2(cos(p), sin(p)) * r, at + Vector2(cos(p2), sin(p2)) * r, c)


## Radio base on a table (back edge at the origin): set with dials, microphone, headphones, log book. Options: w, on.
static func radio_base(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.6))
	KitFurniture.desk(k, {"w": w, "d": 0.7, "papers": true, "lamp": true, "color": Color(0.4, 0.28, 0.17)})
	k.group = InteriorKit.Group.FURNITURE
	k.soft_box(&"in_metal", Vector3(-0.25, 0.92, 0.22), Vector3(0.62, 0.3, 0.32), 0.015, Color(0.22, 0.27, 0.24))
	k.box(&"in_glow", Vector3(-0.38, 0.98, 0.383), Vector3(0.24, 0.09, 0.004), Color(0.75, 0.5, 0.15), false, false)
	for q: int in 4:
		k.cyl(&"in_solid", Vector3(-0.46 + 0.13 * float(q), 0.86, 0.38), 0.026, 0.02, BLACK, 8, -1.0, Basis(Vector3.RIGHT, PI * 0.5))
	for q2: int in 5:
		k.box(&"in_solid", Vector3(-0.1, 0.95 + 0.018 * float(q2), 0.383), Vector3(0.14, 0.008, 0.004), BLACK, false, false)
	k.cyl(&"in_solid", Vector3(0.22, 0.755, 0.42), 0.06, 0.02, BLACK, 10)
	k.rod(&"in_metal", Vector3(0.22, 0.77, 0.42), Vector3(0.22, 0.98, 0.46), 0.008, Color(0.5, 0.5, 0.5), 5)
	k.ball(&"in_solid", Vector3(0.22, 1.0, 0.47), Vector3(0.03, 0.045, 0.03), BLACK, 5, 8)
	k.rod(&"in_solid", Vector3(-0.5, 1.07, 0.1), Vector3(-0.5, 2.4, 0.04), 0.006, BLACK, 4)


## One bowling lane along -Z from the foul line at the origin. Options: l (length), w, pins (standing), ball.
static func bowling_lane(k: InteriorKit, o: Dictionary) -> void:
	var l: float = float(o.get("l", 18.0))
	var w: float = float(o.get("w", 1.06))
	k.group = InteriorKit.Group.SHELL
	k.box(&"in_floor_sport", Vector3(0.0, 0.03, -l * 0.5), Vector3(w, 0.06, l), Color(1.05, 1.0, 0.9))
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_solid", Vector3(sx * (w * 0.5 + 0.12), 0.012, -l * 0.5), Vector3(0.24, 0.02, l), Color(0.12, 0.12, 0.13))
		k.box(&"in_gloss", Vector3(sx * (w * 0.5 + 0.28), 0.05, -l * 0.5), Vector3(0.09, 0.1, l), Color(0.34, 0.2, 0.12))
	for q: int in 7:
		var x: float = (float(q) - 3.0) * 0.14
		k.box(&"in_solid", Vector3(x, 0.062, -4.2 - 0.14 * (3.0 - absf(float(q) - 3.0))), Vector3(0.03, 0.002, 0.16), Color(0.25, 0.12, 0.06), false, false)
	k.group = InteriorKit.Group.SMALL
	var n: int = 0
	var pins: int = int(o.get("pins", 10))
	for row: int in 4:
		for c: int in row + 1:
			n += 1
			if n > pins:
				continue
			var p: Vector3 = Vector3((float(c) - float(row) * 0.5) * 0.3, 0.06, -l + 1.2 - 0.26 * float(row))
			k.cyl(&"in_gloss", p, 0.03, 0.2, Color(0.88, 0.87, 0.82), 7, 0.055)
			k.cyl(&"in_gloss", p + Vector3(0.0, 0.2, 0.0), 0.055, 0.1, Color(0.88, 0.87, 0.82), 7, 0.022)
			k.ball(&"in_gloss", p + Vector3(0.0, 0.34, 0.0), Vector3(0.032, 0.05, 0.032), Color(0.88, 0.87, 0.82), 4, 7)
			k.cyl(&"in_gloss", p + Vector3(0.0, 0.28, 0.0), 0.027, 0.02, Color(0.6, 0.08, 0.06), 7)


## Ball return with bowling balls, centred, along Z.
static func ball_return(k: InteriorKit, _o: Dictionary) -> void:
	k.soft_box(&"in_gloss", Vector3(0.0, 0.32, 0.0), Vector3(0.5, 0.64, 1.7), 0.06, Color(0.3, 0.08, 0.07), true)
	k.box(&"in_metal", Vector3(0.0, 0.66, 0.0), Vector3(0.4, 0.04, 1.5), Color(0.5, 0.5, 0.52))
	var tones: Array[Color] = [Color(0.06, 0.07, 0.09), Color(0.05, 0.12, 0.32), Color(0.35, 0.05, 0.05), Color(0.07, 0.25, 0.14), Color(0.28, 0.14, 0.32)]
	for q: int in 5:
		k.ball(&"in_gloss", Vector3(0.0, 0.79, -0.55 + 0.27 * float(q)), Vector3(0.11, 0.11, 0.11), tones[q], 6, 10)


## Hanging board over a lane with a lit score table. Options: w.
static func score_board(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.4))
	k.box(&"in_solid", Vector3(0.0, 0.0, 0.0), Vector3(w, 0.6, 0.12), Color(0.1, 0.1, 0.11), false, false)
	k.box(&"in_glow", Vector3(0.0, 0.0, 0.062), Vector3(w - 0.1, 0.5, 0.004), Color(0.07, 0.12, 0.22), false, false)
	for q: int in 4:
		for r: int in 7:
			if k.rng.randf() < 0.7:
				k.box(&"in_glow", Vector3(-w * 0.5 + 0.16 + (w - 0.3) * float(r) / 6.0, 0.16 - 0.11 * float(q), 0.066), Vector3(0.09, 0.03, 0.002), Color(0.75, 0.6, 0.2), false, false)
	for sx: float in [-w * 0.4, w * 0.4]:
		k.rod(&"in_metal", Vector3(sx, 0.3, 0.0), Vector3(sx, 1.2, 0.0), 0.012, Color(0.3, 0.3, 0.3), 5)


## Paper chains and balloons across a room along X. Options: w.
static func garland(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.SMALL
	var w: float = float(o.get("w", 4.0))
	var tones: Array[Color] = [Color(0.7, 0.15, 0.1), Color(0.85, 0.65, 0.12), Color(0.12, 0.35, 0.6), Color(0.15, 0.5, 0.25)]
	var n: int = int(w / 0.3)
	for q: int in n:
		var t: float = float(q) / float(n)
		var y: float = -0.5 * (1.0 - pow(2.0 * t - 1.0, 2.0))
		k.box_xf(&"in_fabric", Transform3D(Basis(Vector3.BACK, (t - 0.5) * 0.8), Vector3(-w * 0.5 + w * t, y - 0.09, 0.0)), Vector3(0.2, 0.18, 0.01), tones[q % 4])

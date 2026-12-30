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


# --- Police rooms ------------------------------------------------------------------------------------------------

## Shooting booths side by side along X, the shooter stands at +Z and shoots toward -Z. Options: n, w (total).
static func range_booths(k: InteriorKit, o: Dictionary) -> void:
	var n: int = int(o.get("n", 4))
	var w: float = float(o.get("w", 5.0))
	var cell: float = w / float(n)
	for q: int in n + 1:
		k.box(&"in_board", Vector3(-w * 0.5 + cell * float(q), 1.1, 0.0), Vector3(0.07, 2.2, 1.0), Color(0.7, 0.72, 0.7), true)
	for q2: int in n:
		var x: float = -w * 0.5 + cell * (float(q2) + 0.5)
		k.box(&"in_wood", Vector3(x, 1.02, -0.25), Vector3(cell - 0.08, 0.05, 0.5), Color(0.4, 0.3, 0.2), true)
		k.box(&"in_solid", Vector3(x + cell * 0.25, 1.1, -0.3), Vector3(0.18, 0.1, 0.14), Color(0.7, 0.55, 0.1))
		k.rod(&"in_solid", Vector3(x - cell * 0.28, 1.08, -0.2), Vector3(x - cell * 0.28, 1.28, -0.2), 0.02, BLACK, 6)
	k.box(&"in_metal", Vector3(0.0, 2.25, 0.0), Vector3(w + 0.1, 0.08, 1.05), Color(0.4, 0.42, 0.43))


## Paper target with rings (no figure) on a stand, facing +Z.
static func range_target(k: InteriorKit, _o: Dictionary) -> void:
	k.box(&"in_metal", Vector3(0.0, 0.03, 0.0), Vector3(0.6, 0.06, 0.4), Color(0.3, 0.3, 0.3))
	for sx: float in [-0.25, 0.25]:
		k.rod(&"in_metal", Vector3(sx, 0.05, 0.0), Vector3(sx, 1.9, 0.0), 0.014, Color(0.4, 0.4, 0.4), 5)
	k.box(&"in_solid", Vector3(0.0, 1.45, 0.01), Vector3(0.56, 0.84, 0.01), Color(0.88, 0.86, 0.78))
	for q: int in 4:
		k.cyl(&"in_solid", Vector3(0.0, 1.45, 0.016 + 0.002 * float(q)), 0.24 - 0.06 * float(q), 0.002, Color(0.12, 0.12, 0.13) if q % 2 == 0 else Color(0.88, 0.86, 0.78), 18, -1.0, Basis(Vector3.RIGHT, PI * 0.5))


## Laboratory bench with microscope, tubes, lamp and evidence bags, centred, along X. Options: w.
static func lab_bench(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 3.0))
	k.box(&"in_gloss", Vector3(0.0, 0.42, 0.0), Vector3(w - 0.1, 0.84, 0.8), Color(0.72, 0.74, 0.74))
	k.box(&"in_gloss", Vector3(0.0, 0.88, 0.0), Vector3(w, 0.06, 0.95), Color(0.16, 0.18, 0.2), false)
	k.collide(Vector3(0.0, 0.45, 0.0), Vector3(w, 0.91, 0.95))
	for q: int in int(w / 0.6):
		k.box(&"in_metal", Vector3(-w * 0.5 + 0.3 + 0.6 * float(q), 0.6, 0.41), Vector3(0.2, 0.025, 0.02), Color(0.4, 0.42, 0.43), false, false)
	k.group = InteriorKit.Group.SMALL
	var m: Vector3 = Vector3(-w * 0.28, 0.91, 0.05)
	k.box(&"in_solid", m + Vector3(0.0, 0.02, 0.0), Vector3(0.2, 0.04, 0.24), BLACK)
	k.rod(&"in_metal", m + Vector3(0.0, 0.03, -0.08), m + Vector3(0.0, 0.3, -0.06), 0.022, Color(0.75, 0.75, 0.72), 7)
	k.rod(&"in_metal", m + Vector3(0.0, 0.18, 0.02), m + Vector3(0.0, 0.42, 0.1), 0.026, Color(0.8, 0.8, 0.78), 8)
	k.box(&"in_metal", m + Vector3(0.0, 0.14, 0.03), Vector3(0.14, 0.012, 0.12), BLACK)
	for t: int in 7:
		k.cyl(&"in_gloss", Vector3(0.05 + 0.05 * float(t), 0.93, -0.2), 0.013, 0.13, [Color(0.4, 0.6, 0.7), Color(0.7, 0.6, 0.3), Color(0.5, 0.7, 0.5)][t % 3], 6)
	k.box(&"in_wood", Vector3(0.2, 0.96, -0.2), Vector3(0.4, 0.03, 0.06), Color(0.6, 0.45, 0.28))
	for b: int in 3:
		k.box(&"in_solid", Vector3(w * 0.22 + 0.22 * float(b), 0.915, 0.12), Vector3(0.18, 0.012, 0.24), Color(0.8, 0.82, 0.85), false, false)
		k.box(&"in_solid", Vector3(w * 0.22 + 0.22 * float(b), 0.922, 0.05), Vector3(0.16, 0.004, 0.05), Color(0.7, 0.12, 0.1), false, false)
	k.group = InteriorKit.Group.FURNITURE
	KitFurniture.stool(k, {})


## Police drone on a charging stand, centred.
static func drone_stand(k: InteriorKit, _o: Dictionary) -> void:
	k.soft_box(&"in_metal", Vector3(0.0, 0.42, 0.0), Vector3(1.3, 0.84, 0.9), 0.02, Color(0.3, 0.33, 0.35), true)
	k.box(&"in_glow", Vector3(0.0, 0.86, 0.38), Vector3(0.5, 0.02, 0.05), Color(0.1, 0.55, 0.2), false, false)
	var c: Vector3 = Vector3(0.0, 1.02, -0.05)
	k.soft_box(&"in_gloss", c, Vector3(0.34, 0.11, 0.42), 0.03, Color(0.1, 0.13, 0.2))
	k.ball(&"in_gloss", c + Vector3(0.0, -0.08, 0.16), Vector3(0.06, 0.06, 0.06), BLACK, 5, 8)
	for sx: float in [-1.0, 1.0]:
		k.rod(&"in_solid", c + Vector3(sx * 0.12, -0.05, -0.12), c + Vector3(sx * 0.16, -0.17, -0.12), 0.01, BLACK, 5)
		k.rod(&"in_solid", c + Vector3(sx * 0.12, -0.05, 0.12), c + Vector3(sx * 0.16, -0.17, 0.12), 0.01, BLACK, 5)
		for sz: float in [-1.0, 1.0]:
			var tip: Vector3 = c + Vector3(sx * 0.42, 0.04, sz * 0.36)
			k.rod(&"in_solid", c, tip, 0.016, BLACK, 5)
			k.cyl(&"in_metal", tip, 0.03, 0.06, Color(0.4, 0.4, 0.42), 7)
			k.box_xf(&"in_solid", Transform3D(Basis(Vector3.UP, sx * 0.7 + sz), tip + Vector3(0.0, 0.07, 0.0)), Vector3(0.36, 0.006, 0.03), Color(0.2, 0.2, 0.21))

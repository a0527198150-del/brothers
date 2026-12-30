class_name KitIndustrial
extends RefCounted
## Warehouse, garage, cellar and technical props for InteriorKit.put() (same rules as KitFurniture: wall pieces have
## their back edge at the origin and face +Z, free-standing ones are centred).

const STEEL: Color = Color(0.55, 0.57, 0.58)
const STEEL_DARK: Color = Color(0.17, 0.18, 0.19)
const BLACK: Color = Color(0.05, 0.05, 0.055)
const PAPER: Color = Color(0.86, 0.85, 0.79)
const RUST: Color = Color(0.42, 0.25, 0.16)
const SAFETY_YELLOW: Color = Color(0.78, 0.6, 0.08)


# --- Crates, barrels, racks ---------------------------------------------------------------------------------------

## Wooden crate, centred. Options: s (Vector3 size), tone, police (a depot sticker), open.
static func crate(k: InteriorKit, o: Dictionary) -> void:
	var s: Vector3 = o.get("s", Vector3(0.9, 0.8, 0.8))
	var tone: float = float(o.get("tone", k.rng.randf_range(0.8, 1.1)))
	var c: Color = Color(tone, tone, tone)
	k.contact(Vector3.ZERO, Vector2(s.x, s.z))
	_crate_body(k, Vector3(0.0, s.y * 0.5, 0.0), s, c, bool(o.get("open", false)))
	k.collide(Vector3(0.0, s.y * 0.5, 0.0), s)
	if bool(o.get("police", false)):
		_sticker(k, Vector3(0.0, s.y * 0.55, s.z * 0.5 + 0.022))
	if bool(o.get("cover", s.y > 0.7)):
		k.cover(Vector3(0.0, 0.0, s.z * 0.5 + 0.4), Vector3.FORWARD, s.y < 1.5)
		k.cover(Vector3(0.0, 0.0, -s.z * 0.5 - 0.4), Vector3.BACK, s.y < 1.5)


static func _crate_body(k: InteriorKit, p: Vector3, s: Vector3, c: Color, open: bool = false) -> void:
	k.box(&"in_crate", p, s, c)
	var e: float = 0.07
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(&"in_crate", p + Vector3(sx * (s.x * 0.5 - e * 0.5), 0.0, sz * s.z * 0.5), Vector3(e, s.y, 0.04), c * 0.85)
			k.box(&"in_crate", p + Vector3(sx * s.x * 0.5, 0.0, sz * (s.z * 0.5 - e * 0.5)), Vector3(0.04, s.y, e), c * 0.85)
		for sy: float in [-1.0, 1.0]:
			k.box(&"in_crate", p + Vector3(0.0, sy * (s.y * 0.5 - e * 0.5), sx * s.z * 0.5), Vector3(s.x, e, 0.044), c * 0.88)
			k.box(&"in_crate", p + Vector3(sx * s.x * 0.5, sy * (s.y * 0.5 - e * 0.5), 0.0), Vector3(0.044, e, s.z), c * 0.88)
	if open:
		k.box(&"in_solid", p + Vector3(0.0, s.y * 0.5 + 0.002, 0.0), Vector3(s.x - 0.12, 0.004, s.z - 0.12), Color(0.12, 0.09, 0.06))
		k.box_xf(&"in_crate", Transform3D(Basis(Vector3.BACK, 1.2), p + Vector3(s.x * 0.5 + 0.12, 0.0, 0.0)), Vector3(s.x, 0.03, s.z), c)
	else:
		k.box(&"in_crate", p + Vector3(0.0, s.y * 0.5 + 0.012, 0.0), Vector3(s.x + 0.03, 0.025, s.z + 0.03), c * 1.05)


static func _sticker(k: InteriorKit, p: Vector3) -> void:
	k.box(&"in_solid", p, Vector3(0.3, 0.2, 0.003), PAPER, false, false)
	k.box(&"in_solid", p + Vector3(0.0, 0.06, 0.002), Vector3(0.28, 0.05, 0.003), Color(0.1, 0.18, 0.4), false, false)
	for q: int in 3:
		k.box(&"in_solid", p + Vector3(-0.03, 0.01 - 0.035 * float(q), 0.002), Vector3(0.2, 0.012, 0.003), Color(0.25, 0.25, 0.26), false, false)


## Stack of crates, centred. Options: nx, nz, ny (columns, rows, height), s, gaps (leave some out on top).
static func crates(k: InteriorKit, o: Dictionary) -> void:
	var s: Vector3 = o.get("s", Vector3(1.0, 0.9, 0.9))
	var nx: int = int(o.get("nx", 2))
	var nz: int = int(o.get("nz", 1))
	var ny: int = int(o.get("ny", 2))
	k.contact(Vector3.ZERO, Vector2(s.x * float(nx), s.z * float(nz)))
	var highest: float = 0.0
	for ix: int in nx:
		for iz: int in nz:
			var rows: int = ny
			if ny > 1 and bool(o.get("gaps", true)) and k.rng.randf() < 0.3:
				rows -= 1
			for iy: int in rows:
				var p: Vector3 = Vector3((float(ix) - float(nx - 1) * 0.5) * (s.x + 0.04), s.y * (float(iy) + 0.5) + 0.03 * float(iy), (float(iz) - float(nz - 1) * 0.5) * (s.z + 0.04))
				var tone: float = k.rng.randf_range(0.78, 1.1)
				_crate_body(k, p, s, Color(tone, tone, tone))
			var h: float = (s.y + 0.03) * float(rows)
			highest = maxf(highest, h)
			k.collide(Vector3((float(ix) - float(nx - 1) * 0.5) * (s.x + 0.04), h * 0.5, (float(iz) - float(nz - 1) * 0.5) * (s.z + 0.04)), Vector3(s.x + 0.04, h, s.z + 0.04))
	var hx: float = (s.x + 0.04) * float(nx) * 0.5
	var hz: float = (s.z + 0.04) * float(nz) * 0.5
	var low: bool = highest < 1.5
	k.cover(Vector3(hx * 0.5, 0.0, hz + 0.4), Vector3.FORWARD, low)
	k.cover(Vector3(-hx * 0.5, 0.0, -hz - 0.4), Vector3.BACK, low)
	k.cover(Vector3(hx + 0.4, 0.0, 0.0), Vector3.LEFT, low)
	k.cover(Vector3(-hx - 0.4, 0.0, 0.0), Vector3.RIGHT, low)


## Wooden pallet, centred, with goods: none, sacks, boxes, bricks, drums. Options: goods, h.
static func pallet(k: InteriorKit, o: Dictionary) -> void:
	k.contact(Vector3.ZERO, Vector2(1.2, 1.0))
	for z: float in [-0.42, -0.21, 0.0, 0.21, 0.42]:
		k.box(&"in_crate", Vector3(0.0, 0.13, z), Vector3(1.2, 0.022, 0.13), Color(0.95, 0.95, 0.95), false, false)
	for x: float in [-0.52, 0.0, 0.52]:
		k.box(&"in_crate", Vector3(x, 0.06, 0.0), Vector3(0.1, 0.12, 1.0), Color(0.8, 0.8, 0.8))
	var goods: StringName = StringName(str(o.get("goods", "boxes")))
	var h: float = float(o.get("h", 0.9))
	var y: float = 0.142
	match goods:
		&"sacks":
			var rows: int = maxi(1, int(h / 0.16))
			for r: int in rows:
				for q: int in 4:
					var turned: bool = r % 2 == 1
					var p: Vector3 = Vector3(-0.3 if q % 2 == 0 else 0.3, y + 0.08 + 0.16 * float(r), -0.24 if q < 2 else 0.24)
					k.soft_box(&"in_fabric", p, Vector3(0.6, 0.17, 0.46) if not turned else Vector3(0.58, 0.17, 0.48), 0.07, Color(0.66, 0.58, 0.44).darkened(k.rng.randf_range(0.0, 0.12)))
			h = 0.16 * float(rows)
		&"boxes":
			var rows2: int = maxi(1, int(h / 0.32))
			for r2: int in rows2:
				for q2: int in 6:
					var tone: float = k.rng.randf_range(0.85, 1.08)
					k.box(&"in_solid", Vector3((float(q2 % 3) - 1.0) * 0.38, y + 0.16 + 0.32 * float(r2), -0.24 if q2 < 3 else 0.24), Vector3(0.37, 0.31, 0.46), Color(0.55 * tone, 0.41 * tone, 0.26 * tone))
			h = 0.32 * float(rows2)
		&"bricks":
			k.box(&"in_brick", Vector3(0.0, y + h * 0.5, 0.0), Vector3(1.05, h, 0.85), Color(1.1, 1.0, 0.95))
		&"drums":
			for q3: int in 4:
				_drum(k, Vector3(-0.29 if q3 % 2 == 0 else 0.29, y, -0.24 if q3 < 2 else 0.24), 0.27, 0.86, Color(0.12, 0.25, 0.42))
			h = 0.86
		_:
			h = 0.0
	k.collide(Vector3(0.0, (h + y) * 0.5, 0.0), Vector3(1.2, h + y, 1.0))
	if h > 0.6:
		k.cover(Vector3(0.0, 0.0, 0.9), Vector3.FORWARD, h < 1.3)
		k.cover(Vector3(0.0, 0.0, -0.9), Vector3.BACK, h < 1.3)


static func _drum(k: InteriorKit, p: Vector3, r: float, h: float, c: Color) -> void:
	k.cyl(&"in_metal", p, r, h, c, 14)
	for y: float in [0.02, h * 0.34, h * 0.66, h - 0.05]:
		k.cyl(&"in_metal", p + Vector3(0.0, y, 0.0), r + 0.012, 0.03, c.darkened(0.15), 14)
	k.cyl(&"in_metal", p + Vector3(r * 0.5, h, 0.0), 0.035, 0.015, STEEL, 8)


## Steel drums, centred. Options: n (1..5), color, h.
static func barrels(k: InteriorKit, o: Dictionary) -> void:
	var spots: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.62, 0.08), Vector2(0.28, 0.56), Vector2(-0.34, 0.5), Vector2(0.9, 0.62)]
	var c: Color = o.get("color", Color(0.12, 0.26, 0.42))
	var h: float = float(o.get("h", 0.88))
	for q: int in clampi(int(o.get("n", 3)), 1, 5):
		var p: Vector3 = Vector3(spots[q].x, 0.0, spots[q].y)
		k.contact(p, Vector2(0.6, 0.6), 0.8)
		_drum(k, p, 0.29, h, c if q % 2 == 0 else c.lerp(RUST, 0.6))
		k.collide(p + Vector3(0.0, h * 0.5, 0.0), Vector3(0.54, h, 0.54))
	k.cover(Vector3(0.2, 0.0, -0.75), Vector3.BACK, true)


## Pallet rack: uprights, orange beams, loads. Along X, centred. Options: w, h, levels, d, fill.
static func rack(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 5.4))
	var h: float = float(o.get("h", 3.6))
	var d: float = float(o.get("d", 1.0))
	var levels: int = int(o.get("levels", 3))
	var bays: int = maxi(1, roundi(w / 2.7))
	var bw: float = w / float(bays)
	k.contact(Vector3.ZERO, Vector2(w, d))
	for b: int in bays + 1:
		var x: float = -w * 0.5 + bw * float(b)
		for z: float in [-d * 0.5 + 0.04, d * 0.5 - 0.04]:
			k.box(&"in_metal", Vector3(x, h * 0.5, z), Vector3(0.08, h, 0.07), Color(0.12, 0.2, 0.36))
		for q: int in int(h / 0.7):
			k.rod(&"in_metal", Vector3(x, 0.2 + 0.7 * float(q), -d * 0.5 + 0.04), Vector3(x, 0.75 + 0.7 * float(q), d * 0.5 - 0.04), 0.015, Color(0.12, 0.2, 0.36), 4)
	var step: float = (h - 0.5) / float(maxi(levels - 1, 1))
	for l: int in levels:
		var y: float = 0.12 if l == 0 else step * float(l)
		if l > 0:
			for z2: float in [-d * 0.5 + 0.04, d * 0.5 - 0.04]:
				k.box(&"in_metal", Vector3(0.0, y, z2), Vector3(w, 0.11, 0.05), Color(0.76, 0.33, 0.06), false, false)
			k.box(&"in_board", Vector3(0.0, y + 0.065, 0.0), Vector3(w, 0.02, d - 0.08), Color.WHITE, false, false)
		else:
			k.box(&"in_board", Vector3(0.0, 0.1, 0.0), Vector3(w - 0.1, 0.06, d - 0.08), Color(0.7, 0.7, 0.7))
		for b2: int in bays:
			for s: int in 2:
				if k.rng.randf() > float(o.get("fill", 0.8)):
					continue
				var cx: float = -w * 0.5 + bw * float(b2) + bw * (0.27 + 0.46 * float(s))
				var base: float = y + 0.08
				var room_h: float = minf(step - 0.2, 1.15)
				match k.rng.randi() % 4:
					0:
						_crate_body(k, Vector3(cx, base + 0.4, 0.0), Vector3(1.0, 0.8, d - 0.2), Color.WHITE * k.rng.randf_range(0.8, 1.05))
					1:
						for q2: int in 4:
							if 0.36 * float(q2 / 2 + 1) < room_h:
								k.box(&"in_solid", Vector3(cx + (-0.25 if q2 % 2 == 0 else 0.25), base + 0.18 + 0.36 * float(q2 / 2), 0.0), Vector3(0.48, 0.35, d - 0.3), Color(0.55, 0.41, 0.26) * k.rng.randf_range(0.85, 1.05))
					2:
						k.soft_box(&"in_fabric", Vector3(cx, base + 0.36, 0.0), Vector3(1.0, 0.72, d - 0.2), 0.08, Color(0.2, 0.27, 0.22))
					_:
						for q3: int in 2:
							_drum(k, Vector3(cx + (-0.28 if q3 == 0 else 0.28), base, 0.0), 0.25, minf(0.8, room_h), Color(0.35, 0.12, 0.1) if q3 == 0 else Color(0.12, 0.26, 0.42))
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d))
	k.cover(Vector3(w * 0.5 + 0.4, 0.0, 0.0), Vector3.LEFT, false)
	k.cover(Vector3(-w * 0.5 - 0.4, 0.0, 0.0), Vector3.RIGHT, false)


## Shipping container, centred, long side along X. Options: color, l (6 / 12), open (doors at +X open), number (key).
static func container(k: InteriorKit, o: Dictionary) -> void:
	var l: float = float(o.get("l", 6.06))
	var w: float = 2.44
	var h: float = 2.59
	var c: Color = o.get("color", Color(0.16, 0.3, 0.42))
	k.contact(Vector3.ZERO, Vector2(l, w))
	var open: bool = bool(o.get("open", false))
	for sz: float in [-1.0, 1.0]:
		k.box(&"in_corrugated", Vector3(0.0, h * 0.5, sz * (w * 0.5 - 0.02)), Vector3(l - 0.1, h - 0.2, 0.05), c * 1.9)
		k.collide(Vector3(0.0, h * 0.5, sz * (w * 0.5 - 0.03)), Vector3(l, h, 0.08))
		for y: float in [0.08, h - 0.07]:
			k.box(&"in_metal", Vector3(0.0, y, sz * (w * 0.5 - 0.05)), Vector3(l, 0.15, 0.1), c.darkened(0.2), false, false)
	k.box(&"in_corrugated", Vector3(-l * 0.5 + 0.03, h * 0.5, 0.0), Vector3(0.05, h - 0.2, w - 0.1), c * 1.9)
	k.collide(Vector3(-l * 0.5 + 0.03, h * 0.5, 0.0), Vector3(0.08, h, w))
	k.box(&"in_corrugated", Vector3(0.0, h - 0.03, 0.0), Vector3(l, 0.05, w), c * 1.6, true, false)
	k.box(&"in_board", Vector3(0.0, 0.1, 0.0), Vector3(l, 0.06, w - 0.1), Color(0.6, 0.6, 0.6))
	k.collide(Vector3(0.0, 0.065, 0.0), Vector3(l, 0.13, w))
	for sx: float in [-1.0, 1.0]:
		for sz2: float in [-1.0, 1.0]:
			k.box(&"in_metal", Vector3(sx * (l * 0.5 - 0.07), h * 0.5, sz2 * (w * 0.5 - 0.07)), Vector3(0.15, h, 0.15), c.darkened(0.25))
	for sz3: float in [-1.0, 1.0]:
		var b: Basis = Basis(Vector3.UP, (1.9 * sz3) if open else 0.0)
		var hinge: Vector3 = Vector3(l * 0.5, h * 0.5, sz3 * (w * 0.5 - 0.06))
		k.box_xf(&"in_metal", Transform3D(b, hinge + b * Vector3(0.02, 0.0, -sz3 * (w * 0.25 - 0.03))), Vector3(0.06, h - 0.2, w * 0.5 - 0.08), c, true)
		for r: float in [0.3, 0.75]:
			k.box_xf(&"in_metal", Transform3D(b, hinge + b * Vector3(0.07, 0.0, -sz3 * w * 0.5 * r)), Vector3(0.035, h - 0.3, 0.035), STEEL)


# --- Garage ----------------------------------------------------------------------------------------------------

## Work bench against a wall. Options: w, vise, tools (board above it).
static func workbench(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 2.4))
	k.contact(Vector3(0.0, 0.0, 0.35), Vector2(w, 0.7))
	k.box(&"in_wood", Vector3(0.0, 0.88, 0.36), Vector3(w, 0.07, 0.72), Color(0.42, 0.3, 0.19), false, false)
	k.box(&"in_wood", Vector3(0.0, 0.25, 0.34), Vector3(w - 0.1, 0.04, 0.6), Color(0.34, 0.25, 0.16), false, false)
	for x: float in [-w * 0.5 + 0.06, w * 0.5 - 0.06]:
		for z: float in [0.06, 0.64]:
			k.box(&"in_wood", Vector3(x, 0.43, z), Vector3(0.09, 0.86, 0.09), Color(0.36, 0.26, 0.17))
	KitFurniture._goods(k, &"tools", Vector3(0.0, 0.27, 0.34), w - 0.3, 0.4, 0.4, 0.8)
	KitFurniture._goods(k, &"tools", Vector3(0.0, 0.915, 0.24), w - 0.4, 0.3, 0.3, 0.45)
	if bool(o.get("vise", true)):
		k.soft_box(&"in_metal", Vector3(w * 0.36, 0.99, 0.58), Vector3(0.16, 0.14, 0.2), 0.02, Color(0.16, 0.27, 0.36))
		k.rod(&"in_metal", Vector3(w * 0.36 - 0.13, 0.96, 0.74), Vector3(w * 0.36 + 0.13, 0.96, 0.74), 0.012, STEEL)
	k.collide(Vector3(0.0, 0.46, 0.36), Vector3(w, 0.92, 0.72))
	if bool(o.get("tools", true)):
		tool_board(k, {"w": w * 0.9})


## Peg board with hanging tools. Options: w, h, y.
static func tool_board(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 2.0))
	var h: float = float(o.get("h", 0.9))
	var y: float = float(o.get("y", 1.62))
	k.box(&"in_board", Vector3(0.0, y, 0.012), Vector3(w, h, 0.02), Color(0.75, 0.75, 0.72), false, false)
	var x: float = -w * 0.5 + 0.12
	while x < w * 0.5 - 0.1:
		var ln: float = k.rng.randf_range(0.16, 0.34)
		var top: float = y + h * 0.36 if k.rng.randf() < 0.6 else y
		k.box(&"in_metal", Vector3(x, top - ln * 0.5, 0.035), Vector3(0.025, ln, 0.015), STEEL)
		match k.rng.randi() % 3:
			0:
				k.box(&"in_metal", Vector3(x, top - ln, 0.035), Vector3(0.1, 0.045, 0.035), STEEL_DARK)
			1:
				k.box(&"in_solid", Vector3(x, top - ln * 0.22, 0.036), Vector3(0.035, ln * 0.45, 0.025), Color(0.62, 0.12, 0.08))
			_:
				k.box(&"in_metal", Vector3(x, top, 0.035), Vector3(0.06, 0.04, 0.016), STEEL)
		x += k.rng.randf_range(0.11, 0.2)


static func tyres(k: InteriorKit, o: Dictionary) -> void:
	var n: int = int(o.get("n", 4))
	k.contact(Vector3.ZERO, Vector2(0.7, 0.7))
	for q: int in n:
		var j: Vector3 = Vector3(k.rng.randf_range(-0.03, 0.03), 0.22 * float(q), k.rng.randf_range(-0.03, 0.03))
		k.cyl(&"in_solid", j + Vector3(0.0, 0.03, 0.0), 0.34, 0.15, BLACK, 16)
		k.cyl(&"in_solid", j, 0.31, 0.03, BLACK, 16, 0.34)
		k.cyl(&"in_solid", j + Vector3(0.0, 0.18, 0.0), 0.34, 0.03, BLACK, 16, 0.3)
		k.cyl(&"in_solid", j + Vector3(0.0, 0.211, 0.0), 0.19, 0.002, Color(0.015, 0.015, 0.015), 12)
	k.collide(Vector3(0.0, 0.11 * float(n), 0.0), Vector3(0.62, 0.22 * float(n), 0.62))


## A car being taken apart: bare painted shell on stands, no wheels, hood off, doors missing. Centred, nose at +Z.
## Options: color, lift (height of the sills), wheels (n still on), hood, doors.
static func car_shell(k: InteriorKit, o: Dictionary) -> void:
	var c: Color = o.get("color", Color(0.4, 0.1, 0.09))
	var lift: float = float(o.get("lift", 0.42))
	var hw: float = 0.86
	k.contact(Vector3.ZERO, Vector2(1.8, 4.3), 0.8)
	var y: float = lift
	# Floor pan, sills, side panels front and rear, trunk, nose.
	k.box(&"in_rust", Vector3(0.0, y, -0.1), Vector3(1.6, 0.08, 3.9), Color(0.2, 0.17, 0.15), false, false)
	for sx: float in [-1.0, 1.0]:
		k.soft_box(&"in_gloss", Vector3(sx * hw, y + 0.1, 0.1), Vector3(0.12, 0.2, 2.0), 0.03, c.darkened(0.1))
		k.soft_box(&"in_gloss", Vector3(sx * hw, y + 0.5, -1.62), Vector3(0.13, 0.42, 1.05), 0.05, c)
		k.soft_box(&"in_gloss", Vector3(sx * hw, y + 0.46, 1.5), Vector3(0.13, 0.38, 1.1), 0.05, c)
		k.box(&"in_gloss", Vector3(sx * hw, y + 0.16, -2.0), Vector3(0.12, 0.34, 0.32), c.darkened(0.05))
		k.box(&"in_gloss", Vector3(sx * hw, y + 0.16, 1.98), Vector3(0.12, 0.34, 0.2), c.darkened(0.05))
		# Pillars and roof rails.
		k.rod(&"in_gloss", Vector3(sx * 0.82, y + 0.66, 0.95), Vector3(sx * 0.62, y + 1.12, 0.35), 0.035, c)
		k.rod(&"in_gloss", Vector3(sx * 0.84, y + 0.2, -0.15), Vector3(sx * 0.62, y + 1.12, -0.2), 0.035, c)
		k.rod(&"in_gloss", Vector3(sx * 0.82, y + 0.7, -1.5), Vector3(sx * 0.62, y + 1.12, -0.95), 0.045, c)
		k.box(&"in_metal", Vector3(sx * 0.45, y * 0.5, 1.2), Vector3(0.16, y, 0.16), SAFETY_YELLOW)
		k.box(&"in_metal", Vector3(sx * 0.45, y * 0.5, -1.3), Vector3(0.16, y, 0.16), SAFETY_YELLOW)
		if bool(o.get("doors", false)):
			k.soft_box(&"in_gloss", Vector3(sx * (hw + 0.01), y + 0.42, 0.42), Vector3(0.1, 0.56, 1.05), 0.04, c)
	k.soft_box(&"in_gloss", Vector3(0.0, y + 1.14, -0.3), Vector3(1.3, 0.06, 1.35), 0.025, c)
	k.soft_box(&"in_gloss", Vector3(0.0, y + 0.66, -1.75), Vector3(1.66, 0.1, 0.75), 0.04, c)
	k.soft_box(&"in_gloss", Vector3(0.0, y + 0.42, -2.12), Vector3(1.72, 0.44, 0.1), 0.04, c)
	k.soft_box(&"in_gloss", Vector3(0.0, y + 0.26, 2.08), Vector3(1.72, 0.3, 0.12), 0.04, STEEL_DARK)
	# Engine bay: block, pipes, battery; hood standing against the car or on it.
	k.box(&"in_rust", Vector3(0.0, y + 0.3, 1.3), Vector3(0.62, 0.4, 0.62), Color(0.3, 0.29, 0.28))
	k.cyl(&"in_metal", Vector3(0.0, y + 0.5, 1.25), 0.16, 0.1, Color(0.35, 0.36, 0.38), 12)
	k.box(&"in_solid", Vector3(0.5, y + 0.3, 1.65), Vector3(0.24, 0.2, 0.18), BLACK)
	k.rod(&"in_solid", Vector3(0.3, y + 0.52, 1.1), Vector3(-0.5, y + 0.4, 1.75), 0.025, BLACK)
	if bool(o.get("hood", false)):
		k.soft_box(&"in_gloss", Vector3(0.0, y + 0.66, 1.4), Vector3(1.62, 0.06, 1.2), 0.025, c)
	# Seats and wheel inside.
	for sx2: float in [-0.4, 0.4]:
		k.soft_box(&"in_fabric", Vector3(sx2, y + 0.24, 0.05), Vector3(0.5, 0.16, 0.5), 0.05, Color(0.16, 0.15, 0.14))
		k.soft_box(&"in_fabric", Vector3(sx2, y + 0.52, -0.24), Vector3(0.48, 0.56, 0.13), 0.05, Color(0.16, 0.15, 0.14))
	k.box(&"in_solid", Vector3(0.0, y + 0.58, 0.72), Vector3(1.5, 0.2, 0.25), Color(0.1, 0.1, 0.1))
	var wheels: int = int(o.get("wheels", 0))
	for q: int in mini(wheels, 4):
		var wx: float = 0.86 if q % 2 == 0 else -0.86
		k.cyl(&"in_solid", Vector3(wx - 0.1, 0.33, 1.32 if q < 2 else -1.32), 0.33, 0.2, BLACK, 16, -1.0, Basis(Vector3.BACK, -PI * 0.5))
	k.collide(Vector3(0.0, (y + 0.7) * 0.5, 0.0), Vector3(1.8, y + 0.7, 4.3))
	k.collide(Vector3(0.0, y + 0.9, -0.4), Vector3(1.4, 0.55, 1.6))
	k.cover(Vector3(1.35, 0.0, 0.6), Vector3.LEFT, true)
	k.cover(Vector3(-1.35, 0.0, -0.6), Vector3.RIGHT, true)


## Two-post car lift, centred. Options: y (height of the arms).
static func car_lift(k: InteriorKit, o: Dictionary) -> void:
	var y: float = float(o.get("y", 0.35))
	var c: Color = o.get("color", Color(0.12, 0.25, 0.45))
	for sx: float in [-1.0, 1.0]:
		k.contact(Vector3(sx * 1.5, 0.0, 0.0), Vector2(0.6, 0.7))
		k.box(&"in_metal", Vector3(sx * 1.55, 1.4, 0.0), Vector3(0.28, 2.8, 0.4), c)
		k.box(&"in_metal", Vector3(sx * 1.5, 0.02, 0.0), Vector3(0.6, 0.04, 0.8), STEEL_DARK)
		k.box(&"in_metal", Vector3(sx * 1.38, y + 0.1, 0.0), Vector3(0.14, 0.5, 0.36), SAFETY_YELLOW)
		for sz: float in [-1.0, 1.0]:
			k.rod(&"in_metal", Vector3(sx * 1.35, y, sz * 0.1), Vector3(sx * 0.6, y, sz * 0.95), 0.05, SAFETY_YELLOW, 4)
		k.collide(Vector3(sx * 1.5, 1.4, 0.0), Vector3(0.45, 2.8, 0.5))
	k.box(&"in_metal", Vector3(0.0, 2.75, 0.0), Vector3(3.2, 0.1, 0.12), c)


## Engine hanging from a hoist, centred.
static func engine_hoist(k: InteriorKit, _o: Dictionary) -> void:
	k.contact(Vector3.ZERO, Vector2(1.0, 1.5))
	for sx: float in [-0.4, 0.4]:
		k.box(&"in_metal", Vector3(sx, 0.1, 0.1), Vector3(0.08, 0.08, 1.5), Color(0.65, 0.12, 0.08))
	k.rod(&"in_metal", Vector3(0.0, 0.1, -0.55), Vector3(0.0, 1.7, -0.45), 0.05, Color(0.65, 0.12, 0.08), 6)
	k.rod(&"in_metal", Vector3(0.0, 1.65, -0.55), Vector3(0.0, 1.95, 0.7), 0.05, Color(0.65, 0.12, 0.08), 6)
	k.rod(&"in_metal", Vector3(0.0, 0.8, -0.5), Vector3(0.0, 1.75, 0.0), 0.035, STEEL, 6)
	k.rod(&"in_metal", Vector3(0.0, 1.92, 0.68), Vector3(0.0, 1.25, 0.68), 0.01, STEEL, 4)
	k.box(&"in_rust", Vector3(0.0, 0.98, 0.68), Vector3(0.5, 0.5, 0.62), Color(0.32, 0.31, 0.3), false, false)
	k.cyl(&"in_metal", Vector3(0.0, 1.22, 0.68), 0.15, 0.08, STEEL_DARK, 10)
	k.collide(Vector3(0.0, 0.9, 0.1), Vector3(0.9, 1.8, 1.5))


## Fork-lift truck, centred, forks at +Z. Options: color.
static func forklift(k: InteriorKit, o: Dictionary) -> void:
	var c: Color = o.get("color", SAFETY_YELLOW)
	k.contact(Vector3(0.0, 0.0, 0.0), Vector2(1.15, 2.3))
	k.soft_box(&"in_metal", Vector3(0.0, 0.62, -0.35), Vector3(1.05, 0.7, 1.5), 0.06, c)
	k.soft_box(&"in_metal", Vector3(0.0, 0.75, -1.05), Vector3(1.0, 0.85, 0.35), 0.1, STEEL_DARK)
	k.soft_box(&"in_solid", Vector3(0.0, 1.04, -0.4), Vector3(0.48, 0.12, 0.48), 0.04, BLACK)
	k.soft_box(&"in_solid", Vector3(0.0, 1.3, -0.64), Vector3(0.46, 0.46, 0.1), 0.04, BLACK)
	k.rod(&"in_metal", Vector3(0.0, 0.95, 0.35), Vector3(0.0, 1.25, 0.12), 0.02, STEEL_DARK)
	k.cyl(&"in_solid", Vector3(0.0, 1.25, 0.1), 0.15, 0.025, BLACK, 12, -1.0, Basis(Vector3.RIGHT, -0.8))
	for sx: float in [-0.48, 0.48]:
		k.rod(&"in_metal", Vector3(sx, 0.95, 0.35), Vector3(sx * 0.95, 2.1, 0.15), 0.028, STEEL_DARK)
		k.rod(&"in_metal", Vector3(sx, 0.95, -0.95), Vector3(sx * 0.95, 2.1, -0.75), 0.028, STEEL_DARK)
		k.box(&"in_metal", Vector3(sx * 0.6, 1.1, 0.62), Vector3(0.1, 2.1, 0.1), STEEL_DARK)
		k.box(&"in_metal", Vector3(sx * 0.5, 0.09, 1.2), Vector3(0.12, 0.04, 1.05), STEEL_DARK)
		for z: float in [0.35, -0.85]:
			k.cyl(&"in_solid", Vector3(sx * 1.05 - 0.1, 0.27, z), 0.27, 0.2, BLACK, 14, -1.0, Basis(Vector3.BACK, -PI * 0.5))
	for q: int in 5:
		k.box(&"in_metal", Vector3(0.0, 2.1, 0.12 - 0.21 * float(q)), Vector3(0.95, 0.03, 0.05), STEEL_DARK)
	k.box(&"in_metal", Vector3(0.0, 0.4, 0.7), Vector3(0.9, 0.6, 0.05), STEEL_DARK)
	k.collide(Vector3(0.0, 1.05, -0.25), Vector3(1.15, 2.1, 1.95))
	k.collide(Vector3(0.0, 0.1, 1.2), Vector3(0.8, 0.2, 1.05))
	k.cover(Vector3(1.0, 0.0, -0.3), Vector3.LEFT, true)
	k.cover(Vector3(-1.0, 0.0, -0.3), Vector3.RIGHT, true)


## Hand pallet truck, centred.
static func pallet_truck(k: InteriorKit, _o: Dictionary) -> void:
	k.contact(Vector3.ZERO, Vector2(0.55, 1.5), 0.6)
	for sx: float in [-0.2, 0.2]:
		k.box(&"in_metal", Vector3(sx, 0.09, 0.2), Vector3(0.16, 0.05, 1.15), Color(0.65, 0.14, 0.09))
	k.box(&"in_metal", Vector3(0.0, 0.25, -0.45), Vector3(0.5, 0.4, 0.2), Color(0.65, 0.14, 0.09))
	k.rod(&"in_metal", Vector3(0.0, 0.3, -0.5), Vector3(0.0, 1.2, -0.8), 0.022, STEEL_DARK)
	k.rod(&"in_metal", Vector3(-0.14, 1.2, -0.8), Vector3(0.14, 1.2, -0.8), 0.02, STEEL_DARK)
	k.collide(Vector3(0.0, 0.2, 0.0), Vector3(0.55, 0.4, 1.4))


# --- Machines, pipes, electricity ------------------------------------------------------------------------------

## Generic machine tool / press, centred. Options: s (Vector3), color.
static func machine(k: InteriorKit, o: Dictionary) -> void:
	var s: Vector3 = o.get("s", Vector3(1.8, 1.7, 1.0))
	var c: Color = o.get("color", Color(0.2, 0.33, 0.28))
	k.contact(Vector3.ZERO, Vector2(s.x, s.z))
	k.soft_box(&"in_metal", Vector3(0.0, s.y * 0.26, 0.0), Vector3(s.x, s.y * 0.52, s.z), 0.05, c)
	k.soft_box(&"in_metal", Vector3(-s.x * 0.28, s.y * 0.74, -s.z * 0.1), Vector3(s.x * 0.36, s.y * 0.5, s.z * 0.7), 0.06, c.lightened(0.05))
	k.box(&"in_metal", Vector3(s.x * 0.14, s.y * 0.54, 0.0), Vector3(s.x * 0.6, 0.06, s.z * 0.7), STEEL)
	k.cyl(&"in_metal", Vector3(-s.x * 0.1, s.y * 0.72, 0.0), 0.13, 0.22, STEEL, 14, -1.0, Basis(Vector3.BACK, -PI * 0.5))
	k.cyl(&"in_metal", Vector3(s.x * 0.34, s.y * 0.52, s.z * 0.42), 0.12, 0.03, STEEL, 14, -1.0, Basis(Vector3.RIGHT, PI * 0.5))
	k.box(&"in_solid", Vector3(-s.x * 0.28, s.y * 0.8, s.z * 0.26), Vector3(0.3, 0.24, 0.03), STEEL_DARK)
	for q: int in 4:
		k.cyl(&"in_gloss", Vector3(-s.x * 0.28 - 0.09 + 0.06 * float(q), s.y * 0.8, s.z * 0.27), 0.018, 0.02, [Color(0.1, 0.5, 0.2), Color(0.7, 0.1, 0.08), SAFETY_YELLOW, PAPER][q], 8, -1.0, Basis(Vector3.RIGHT, PI * 0.5))
	k.box(&"in_solid", Vector3(0.0, 0.05, s.z * 0.5 - 0.02), Vector3(s.x, 0.1, 0.05), SAFETY_YELLOW)
	k.collide(Vector3(0.0, s.y * 0.3, 0.0), Vector3(s.x, s.y * 0.6, s.z))
	k.collide(Vector3(-s.x * 0.28, s.y * 0.75, -s.z * 0.1), Vector3(s.x * 0.36, s.y * 0.5, s.z * 0.7))
	k.cover(Vector3(0.0, 0.0, s.z * 0.5 + 0.4), Vector3.FORWARD, false)
	k.cover(Vector3(0.0, 0.0, -s.z * 0.5 - 0.4), Vector3.BACK, false)


## Pipe run through points. Options: points (PackedVector3Array, piece frame), r, color, flanges.
static func pipe(k: InteriorKit, o: Dictionary) -> void:
	var pts: PackedVector3Array = o.get("points", PackedVector3Array())
	var r: float = float(o.get("r", 0.06))
	var c: Color = o.get("color", Color(0.45, 0.42, 0.38))
	for q: int in range(1, pts.size()):
		k.rod(&"in_metal", pts[q - 1], pts[q], r, c, 9)
		k.ball(&"in_metal", pts[q], Vector3(r, r, r) * 1.12, c, 4, 8)
		if bool(o.get("flanges", true)):
			var n: int = int(pts[q - 1].distance_to(pts[q]) / 2.0)
			for f: int in n:
				var p: Vector3 = pts[q - 1].lerp(pts[q], (float(f) + 0.5) / float(n))
				var dir: Vector3 = (pts[q] - pts[q - 1]).normalized()
				k.rod(&"in_metal", p - dir * 0.025, p + dir * 0.025, r * 1.45, c.darkened(0.2), 9)


## Square air duct along X, centred on its axis. Options: w (length), s (side), y.
static func duct(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 6.0))
	var s: float = float(o.get("s", 0.45))
	var y: float = float(o.get("y", k.clear_h - 0.35))
	k.box(&"in_metal", Vector3(0.0, y, 0.0), Vector3(w, s, s), Color(0.6, 0.62, 0.63), false, false)
	for q: int in int(w / 1.2) + 1:
		k.box(&"in_metal", Vector3(-w * 0.5 + 1.2 * float(q), y, 0.0), Vector3(0.05, s + 0.05, s + 0.05), Color(0.5, 0.52, 0.53), false, false)
	for q2: int in int(w / 2.4):
		k.box(&"in_solid", Vector3(-w * 0.5 + 1.4 + 2.4 * float(q2), y - s * 0.5 - 0.004, 0.0), Vector3(0.4, 0.01, 0.22), BLACK, false, false)


## Boiler with pipes, centred. Options: h, color.
static func boiler(k: InteriorKit, o: Dictionary) -> void:
	var h: float = float(o.get("h", 1.9))
	var c: Color = o.get("color", Color(0.36, 0.2, 0.14))
	k.contact(Vector3.ZERO, Vector2(1.1, 1.1))
	k.cyl(&"in_rust", Vector3(0.0, 0.15, 0.0), 0.5, h - 0.35, c, 18)
	k.cyl(&"in_rust", Vector3(0.0, h - 0.2, 0.0), 0.5, 0.2, c, 18, 0.2)
	for a: int in 3:
		var ang: float = TAU * float(a) / 3.0
		k.rod(&"in_metal", Vector3(cos(ang) * 0.38, 0.0, sin(ang) * 0.38), Vector3(cos(ang) * 0.38, 0.2, sin(ang) * 0.38), 0.03, STEEL_DARK)
	for y: float in [0.5, 1.1]:
		k.cyl(&"in_metal", Vector3(0.0, y, 0.0), 0.512, 0.04, c.darkened(0.3), 18)
	k.box(&"in_metal", Vector3(0.0, 0.45, 0.5), Vector3(0.36, 0.3, 0.06), STEEL_DARK)
	k.cyl(&"in_gloss", Vector3(0.0, 1.35, 0.5), 0.07, 0.03, PAPER, 14, -1.0, Basis(Vector3.RIGHT, PI * 0.5))
	k.rod(&"in_metal", Vector3(0.0, h - 0.05, 0.0), Vector3(0.0, k.clear_h, 0.0), 0.09, STEEL, 9)
	k.rod(&"in_metal", Vector3(0.45, 1.3, 0.0), Vector3(0.9, 1.3, 0.0), 0.04, Color(0.5, 0.3, 0.18), 8)
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(0.95, h, 0.95))


## Electric generator on skids, centred. Options: color.
static func generator(k: InteriorKit, o: Dictionary) -> void:
	k.contact(Vector3.ZERO, Vector2(1.9, 0.9))
	k.soft_box(&"in_metal", Vector3(0.0, 0.65, 0.0), Vector3(1.8, 0.95, 0.85), 0.04, o.get("color", Color(0.28, 0.36, 0.2)))
	for sz: float in [-0.35, 0.35]:
		k.box(&"in_metal", Vector3(0.0, 0.08, sz), Vector3(1.95, 0.16, 0.12), STEEL_DARK)
	for q: int in 6:
		k.box(&"in_solid", Vector3(-0.6 + 0.07 * float(q), 0.7, 0.428), Vector3(0.035, 0.5, 0.006), BLACK)
	k.box(&"in_solid", Vector3(0.45, 0.78, 0.43), Vector3(0.5, 0.36, 0.01), STEEL_DARK)
	k.box(&"in_glow", Vector3(0.35, 0.86, 0.437), Vector3(0.1, 0.05, 0.004), Color(0.2, 0.6, 0.25), false, false)
	k.rod(&"in_metal", Vector3(0.7, 1.12, 0.0), Vector3(0.7, 1.5, 0.0), 0.05, STEEL_DARK)
	k.collide(Vector3(0.0, 0.57, 0.0), Vector3(1.9, 1.14, 0.88))


## Main fuse board on a wall: cabinet with rows of breakers and a big switch. Options: w, open, live (lamps lit).
static func breaker_panel(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.1))
	k.box(&"in_metal", Vector3(0.0, 1.35, 0.1), Vector3(w, 1.5, 0.2), Color(0.42, 0.45, 0.44))
	k.box(&"in_solid", Vector3(0.0, 1.35, 0.202), Vector3(w - 0.1, 1.38, 0.006), STEEL_DARK)
	for r: int in 4:
		for q: int in int((w - 0.25) / 0.075):
			var p: Vector3 = Vector3(-w * 0.5 + 0.16 + 0.075 * float(q), 1.86 - 0.24 * float(r), 0.212)
			k.box(&"in_solid", p, Vector3(0.06, 0.15, 0.03), Color(0.12, 0.12, 0.13))
			k.box(&"in_solid", p + Vector3(0.0, 0.02 if (q * 7 + r * 3) % 5 != 0 else -0.03, 0.022), Vector3(0.026, 0.05, 0.024), PAPER)
	k.box(&"in_gloss", Vector3(w * 0.28, 0.82, 0.25), Vector3(0.16, 0.22, 0.09), Color(0.62, 0.1, 0.07))
	k.rod(&"in_metal", Vector3(w * 0.28, 0.82, 0.3), Vector3(w * 0.28 + 0.13, 0.95, 0.32), 0.016, BLACK)
	for q2: int in 3:
		k.ball(&"in_glow" if bool(o.get("live", false)) else &"in_gloss", Vector3(-w * 0.32 + 0.09 * float(q2), 0.84, 0.21), Vector3(0.022, 0.022, 0.015),
				[Color(0.7, 0.1, 0.06), Color(0.75, 0.55, 0.1), Color(0.1, 0.6, 0.2)][q2], 4, 8)
	if bool(o.get("open", false)):
		k.box_xf(&"in_metal", Transform3D(Basis(Vector3.UP, 1.9), Vector3(-w * 0.5, 1.35, 0.2) + Basis(Vector3.UP, 1.9) * Vector3(w * 0.5, 0.0, 0.0)), Vector3(w, 1.5, 0.02), Color(0.42, 0.45, 0.44))
	for x: float in [-0.25, 0.0, 0.2]:
		k.rod(&"in_metal", Vector3(x, 2.1, 0.08), Vector3(x, k.clear_h, 0.08), 0.022, STEEL)
	k.collide(Vector3(0.0, 1.2, 0.1), Vector3(w, 1.9, 0.22))


## Conveyor belt along X, centred. Options: w, h.
static func conveyor(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 5.0))
	var h: float = float(o.get("h", 0.85))
	k.contact(Vector3.ZERO, Vector2(w, 0.8), 0.7)
	k.box(&"in_solid", Vector3(0.0, h, 0.0), Vector3(w, 0.05, 0.62), Color(0.09, 0.09, 0.095), false, false)
	for sz: float in [-0.36, 0.36]:
		k.box(&"in_metal", Vector3(0.0, h, sz), Vector3(w, 0.16, 0.06), Color(0.35, 0.42, 0.45), false, false)
	for q: int in int(w / 1.4) + 1:
		for sz2: float in [-0.34, 0.34]:
			k.box(&"in_metal", Vector3(-w * 0.5 + 0.15 + (w - 0.3) * float(q) / float(int(w / 1.4)), h * 0.5, sz2), Vector3(0.06, h, 0.06), STEEL_DARK)
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(w, h + 0.08, 0.8))
	k.cover(Vector3(0.0, 0.0, 0.85), Vector3.FORWARD, true)
	k.cover(Vector3(0.0, 0.0, -0.85), Vector3.BACK, true)


## Safe, back at the wall. Options: h, open.
static func safe(k: InteriorKit, o: Dictionary) -> void:
	var h: float = float(o.get("h", 1.0))
	var c: Color = Color(0.2, 0.24, 0.24)
	k.contact(Vector3(0.0, 0.0, 0.35), Vector2(0.7, 0.7))
	k.soft_box(&"in_metal", Vector3(0.0, h * 0.5, 0.33), Vector3(0.7, h, 0.62), 0.02, c)
	if bool(o.get("open", false)):
		k.box(&"in_solid", Vector3(0.0, h * 0.5, 0.645), Vector3(0.56, h - 0.14, 0.006), BLACK)
		k.box_xf(&"in_metal", Transform3D(Basis(Vector3.UP, -1.8), Vector3(0.33, h * 0.5, 0.66) + Basis(Vector3.UP, -1.8) * Vector3(-0.3, 0.0, 0.0)), Vector3(0.6, h - 0.1, 0.07), c)
	else:
		k.box(&"in_metal", Vector3(0.0, h * 0.5, 0.65), Vector3(0.6, h - 0.12, 0.05), c.lightened(0.07))
		k.cyl(&"in_metal", Vector3(0.0, h * 0.58, 0.675), 0.06, 0.03, STEEL, 14, -1.0, Basis(Vector3.RIGHT, PI * 0.5))
		k.rod(&"in_metal", Vector3(0.15, h * 0.58, 0.7), Vector3(0.27, h * 0.58, 0.7), 0.016, STEEL)
	k.collide(Vector3(0.0, h * 0.5, 0.34), Vector3(0.7, h, 0.66))


## Computer server cabinets, backs at the wall. Options: n, on.
static func servers(k: InteriorKit, o: Dictionary) -> void:
	var n: int = int(o.get("n", 2))
	var w: float = 0.62 * float(n)
	k.contact(Vector3(0.0, 0.0, 0.42), Vector2(w, 0.84))
	for q: int in n:
		var x: float = -w * 0.5 + 0.31 + 0.62 * float(q)
		k.box(&"in_metal", Vector3(x, 1.0, 0.4), Vector3(0.6, 2.0, 0.8), STEEL_DARK)
		for u: int in 11:
			k.box(&"in_solid", Vector3(x, 0.2 + 0.165 * float(u), 0.803), Vector3(0.52, 0.13, 0.012), Color(0.08, 0.085, 0.09))
			if bool(o.get("on", true)):
				for l: int in 3:
					if k.rng.randf() < 0.7:
						k.box(&"in_glow", Vector3(x - 0.2 + 0.05 * float(l), 0.2 + 0.165 * float(u), 0.812), Vector3(0.018, 0.018, 0.004),
								[Color(0.1, 0.9, 0.3), Color(0.9, 0.6, 0.1), Color(0.2, 0.5, 1.0)][l], false, false)
	k.collide(Vector3(0.0, 1.0, 0.41), Vector3(w, 2.0, 0.82))


## Fire extinguisher on a wall.
static func extinguisher(k: InteriorKit, _o: Dictionary) -> void:
	k.cyl(&"in_gloss", Vector3(0.0, 0.75, 0.1), 0.075, 0.42, Color(0.65, 0.07, 0.05), 12)
	k.cyl(&"in_gloss", Vector3(0.0, 1.17, 0.1), 0.075, 0.06, Color(0.65, 0.07, 0.05), 12, 0.03)
	k.box(&"in_metal", Vector3(0.0, 1.25, 0.12), Vector3(0.04, 0.05, 0.12), BLACK)
	k.rod(&"in_solid", Vector3(0.03, 1.22, 0.12), Vector3(0.1, 0.9, 0.12), 0.012, BLACK, 5)


## Rubbish container for the yard, back at the wall. Options: color.
static func dumpster(k: InteriorKit, o: Dictionary) -> void:
	var c: Color = o.get("color", Color(0.12, 0.27, 0.18))
	k.contact(Vector3(0.0, 0.0, 0.6), Vector2(1.9, 1.2))
	k.soft_box(&"in_rust", Vector3(0.0, 0.68, 0.58), Vector3(1.8, 1.05, 1.1), 0.04, c * 1.5)
	for x: float in [-0.6, 0.0, 0.6]:
		k.box(&"in_metal", Vector3(x, 0.68, 1.14), Vector3(0.07, 0.95, 0.05), c)
	k.box_xf(&"in_solid", Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 1.26, 0.58)), Vector3(1.84, 0.05, 1.16), Color(0.07, 0.08, 0.08))
	for sx: float in [-0.75, 0.75]:
		for z: float in [0.15, 1.0]:
			k.cyl(&"in_solid", Vector3(sx - 0.03, 0.08, z), 0.08, 0.06, BLACK, 8, -1.0, Basis(Vector3.BACK, -PI * 0.5))
	k.collide(Vector3(0.0, 0.64, 0.58), Vector3(1.84, 1.28, 1.14))
	k.cover(Vector3(0.0, 0.0, 1.6), Vector3.FORWARD, true)


## Chain-link fence along X from 0 to w. Options: w, h, barbed.
static func fence(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 6.0))
	var h: float = float(o.get("h", 2.2))
	var c: Color = Color(0.5, 0.52, 0.53)
	var n: int = maxi(1, roundi(w / 2.5))
	for q: int in n + 1:
		k.cyl(&"metal_grey", Vector3(w * float(q) / float(n), 0.0, 0.0), 0.035, h + 0.05, Color.WHITE, 7)
	for y: float in [0.06, h]:
		k.rod(&"metal_grey", Vector3(0.0, y, 0.0), Vector3(w, y, 0.0), 0.02, Color.WHITE, 6)
	for q2: int in n:
		var before: Transform3D = k.frame
		k.frame = before * Transform3D(Basis.IDENTITY, Vector3(w * float(q2) / float(n), 0.0, 0.0))
		_wires(k, w / float(n), h, c)
		k.frame = before
	if bool(o.get("barbed", false)):
		for y2: float in [0.12, 0.24]:
			k.rod(&"metal_dark", Vector3(0.0, h + y2, 0.05 + y2 * 0.4), Vector3(w, h + y2, 0.05 + y2 * 0.4), 0.008, Color.WHITE, 3)
	k.collide(Vector3(w * 0.5, h * 0.5, 0.0), Vector3(w, h, 0.08), true)


static func _wires(k: InteriorKit, w: float, h: float, _c: Color) -> void:
	var step: float = 0.28
	var t: float = -h
	while t < w:
		for dir: float in [1.0, -1.0]:
			var a: float = maxf(0.0, -t)
			var b: float = minf(h, w - t)
			if b - a > 0.05:
				var p: Vector3 = Vector3(t + a, a, 0.0)
				var q: Vector3 = Vector3(t + b, b, 0.0)
				if dir < 0.0:
					p.x = w - p.x
					q.x = w - q.x
				var mid: Vector3 = (p + q) * 0.5
				k.box_xf(&"metal_grey", Transform3D(Basis(Vector3.BACK, atan2(q.y - p.y, q.x - p.x)), mid), Vector3(p.distance_to(q), 0.012, 0.012))
		t += step


## Street sign, camera tripod, cones: small stuff. Traffic cone, centred.
static func cone(k: InteriorKit, _o: Dictionary) -> void:
	k.box(&"in_solid", Vector3(0.0, 0.015, 0.0), Vector3(0.36, 0.03, 0.36), BLACK)
	k.cyl(&"in_solid", Vector3(0.0, 0.03, 0.0), 0.13, 0.6, Color(0.85, 0.28, 0.06), 12, 0.025)
	k.cyl(&"in_solid", Vector3(0.0, 0.28, 0.0), 0.085, 0.14, PAPER, 12, 0.06)
	k.collide(Vector3(0.0, 0.3, 0.0), Vector3(0.28, 0.6, 0.28))


## Tarpaulin over something, centred. Options: w, d, h, color.
static func tarp(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 2.0))
	var d: float = float(o.get("d", 1.2))
	var h: float = float(o.get("h", 1.0))
	var c: Color = o.get("color", Color(0.16, 0.26, 0.2))
	k.contact(Vector3.ZERO, Vector2(w, d))
	k.soft_box(&"in_fabric", Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d), minf(h * 0.3, 0.25), c)
	for q: int in 3:
		k.rod(&"in_solid", Vector3(-w * 0.3 + w * 0.3 * float(q), 0.05, d * 0.5 + 0.01), Vector3(-w * 0.3 + w * 0.3 * float(q), h, 0.0), 0.012, Color(0.6, 0.52, 0.36), 4)
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d))
	k.cover(Vector3(0.0, 0.0, d * 0.5 + 0.4), Vector3.FORWARD, h < 1.4)
	k.cover(Vector3(0.0, 0.0, -d * 0.5 - 0.4), Vector3.BACK, h < 1.4)


## Metal rack with radio sets, vests and helmets (police gear). Options: w, goods (radio, vests, weapons, empty).
static func gear_rack(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.4))
	var goods: StringName = StringName(str(o.get("goods", "vests")))
	KitFurniture.shelf(k, {"w": w, "d": 0.45, "h": 2.0, "levels": 4, "metal": true, "color": Color(0.36, 0.38, 0.4)})
	for l: int in 3:
		var y: float = 0.085 + 0.64 * float(l)
		var x: float = -w * 0.5 + 0.22
		while x < w * 0.5 - 0.15 and goods != &"empty":
			match goods:
				&"vests":
					k.soft_box(&"in_fabric", Vector3(x, y + 0.24, 0.22), Vector3(0.34, 0.46, 0.14), 0.04, Color(0.08, 0.1, 0.15))
					k.box(&"in_solid", Vector3(x, y + 0.32, 0.292), Vector3(0.2, 0.05, 0.004), PAPER)
				&"radio":
					k.soft_box(&"in_solid", Vector3(x, y + 0.09, 0.22), Vector3(0.2, 0.18, 0.24), 0.02, Color(0.14, 0.15, 0.16))
					k.rod(&"in_solid", Vector3(x + 0.07, y + 0.18, 0.2), Vector3(x + 0.07, y + 0.36, 0.2), 0.008, BLACK, 4)
				&"helmets":
					k.ball(&"in_gloss", Vector3(x, y + 0.12, 0.22), Vector3(0.14, 0.13, 0.16), Color(0.08, 0.09, 0.12), 6, 12)
				&"weapons":
					k.box(&"in_solid", Vector3(x, y + 0.03, 0.22), Vector3(0.3, 0.06, 0.34), Color(0.1, 0.1, 0.1))
					k.box(&"in_metal", Vector3(x, y + 0.075, 0.24), Vector3(0.04, 0.03, 0.2), STEEL_DARK)
					k.box(&"in_metal", Vector3(x + 0.03, y + 0.07, 0.15), Vector3(0.09, 0.03, 0.035), STEEL_DARK)
			x += 0.38


## Long guns standing in a rack on a wall. Options: w.
static func gun_rack(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.6))
	k.box(&"in_wood", Vector3(0.0, 1.0, 0.02), Vector3(w, 1.5, 0.04), KitFurniture.WOOD_DARK)
	k.box(&"in_wood", Vector3(0.0, 0.32, 0.12), Vector3(w, 0.1, 0.22), KitFurniture.WOOD)
	k.box(&"in_wood", Vector3(0.0, 1.35, 0.08), Vector3(w, 0.06, 0.14), KitFurniture.WOOD)
	var n: int = int(w / 0.2)
	for q: int in n:
		var x: float = -w * 0.5 + (float(q) + 0.5) * w / float(n)
		k.box(&"in_wood", Vector3(x, 0.6, 0.14), Vector3(0.05, 0.44, 0.09), Color(0.36, 0.2, 0.1))
		k.box(&"in_metal", Vector3(x, 0.95, 0.13), Vector3(0.045, 0.3, 0.06), STEEL_DARK)
		k.rod(&"in_metal", Vector3(x, 1.0, 0.13), Vector3(x, 1.62, 0.12), 0.014, STEEL_DARK)
	k.collide(Vector3(0.0, 0.9, 0.12), Vector3(w, 1.8, 0.24))

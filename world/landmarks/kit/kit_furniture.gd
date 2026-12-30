class_name KitFurniture
extends RefCounted
## Furniture and room props for InteriorKit.put(name, position, yaw, options). Every function draws into the kit's
## current frame: wall pieces have the middle of their BACK edge at the origin and stick out toward local +Z (their
## front), free-standing ones are centred. Sizes are real (desk 0.75 m, seat 0.45 m, counter 1.05 m). Colours are
## options, so the same piece looks different from room to room. Boys and men only on every picture (abstract
## landscapes and shapes here, no people at all).

const WOOD: Color = Color(0.45, 0.3, 0.17)
const WOOD_DARK: Color = Color(0.26, 0.15, 0.085)
const WOOD_LIGHT: Color = Color(0.66, 0.5, 0.32)
const STEEL: Color = Color(0.55, 0.57, 0.58)
const STEEL_DARK: Color = Color(0.17, 0.18, 0.19)
const BLACK: Color = Color(0.05, 0.05, 0.055)
const PAPER: Color = Color(0.86, 0.85, 0.79)
const GOODS: Array[Color] = [Color(0.66, 0.16, 0.12), Color(0.85, 0.66, 0.16), Color(0.2, 0.44, 0.22), Color(0.15, 0.28, 0.55),
		Color(0.84, 0.82, 0.76), Color(0.8, 0.42, 0.13), Color(0.42, 0.25, 0.14), Color(0.55, 0.6, 0.62)]
const BOOKS: Array[Color] = [Color(0.4, 0.12, 0.1), Color(0.13, 0.22, 0.34), Color(0.16, 0.3, 0.2), Color(0.5, 0.42, 0.27),
		Color(0.24, 0.17, 0.13), Color(0.55, 0.52, 0.45)]


# --- Desks, tables, seats --------------------------------------------------------------------------------

## Office desk (back edge at the origin, the user sits at +Z). Options: w, d, color, computer, old_computer, papers,
## lamp, phone, chair (false = none).
static func desk(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.5))
	var d: float = float(o.get("d", 0.75))
	var c: Color = o.get("color", WOOD)
	k.contact(Vector3(0.0, 0.0, d * 0.5), Vector2(w, d))
	k.box(&"in_wood", Vector3(0.0, 0.735, d * 0.5), Vector3(w, 0.035, d), c.lightened(0.08), false, false)
	k.box(&"in_wood", Vector3(0.0, 0.42, 0.03), Vector3(w - 0.08, 0.55, 0.03), c, false, false)
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_wood", Vector3(sx * (w * 0.5 - 0.23), 0.36, d * 0.5), Vector3(0.42, 0.72, d - 0.06), c)
		for y: int in 3:
			k.box(&"in_wood", Vector3(sx * (w * 0.5 - 0.23), 0.14 + 0.22 * float(y), d - 0.02), Vector3(0.38, 0.2, 0.02), c.lightened(0.05))
			k.box(&"in_metal", Vector3(sx * (w * 0.5 - 0.23), 0.16 + 0.22 * float(y), d - 0.002), Vector3(0.12, 0.018, 0.02), STEEL)
	k.collide(Vector3(0.0, 0.375, d * 0.5), Vector3(w, 0.75, d))
	var top: float = 0.755
	if bool(o.get("computer", false)) or bool(o.get("old_computer", false)):
		_computer(k, Vector3(0.12, top, d * 0.36), bool(o.get("old_computer", false)))
	if bool(o.get("papers", true)):
		k.group = InteriorKit.Group.SMALL
		for q: int in 3:
			k.box_xf(&"in_solid", Transform3D(Basis(Vector3.UP, k.rng.randf_range(-0.4, 0.4)), Vector3(-w * 0.3 + 0.05 * float(q), top + 0.006 + 0.004 * float(q), d * 0.55)),
					Vector3(0.21, 0.004, 0.297), PAPER.darkened(0.05 * float(q)))
		k.cyl(&"in_solid", Vector3(-w * 0.42, top, d * 0.25), 0.035, 0.1, Color(0.18, 0.25, 0.4), 8)
		k.rod(&"in_solid", Vector3(-w * 0.42, top + 0.05, d * 0.25), Vector3(-w * 0.41, top + 0.17, d * 0.27), 0.005, Color(0.7, 0.5, 0.1), 4)
		k.group = InteriorKit.Group.FURNITURE
	if bool(o.get("phone", false)):
		_phone(k, Vector3(w * 0.36, top, d * 0.4))
	if bool(o.get("lamp", false)):
		_desk_lamp(k, Vector3(w * 0.4, top, d * 0.2))
	if bool(o.get("chair", true)):
		var f: Transform3D = k.frame
		k.frame = f * Transform3D(Basis(Vector3.UP, PI + k.rng.randf_range(-0.35, 0.35)), Vector3(k.rng.randf_range(-0.12, 0.12), 0.0, d + 0.38))
		office_chair(k, {"color": o.get("chair_color", Color(0.14, 0.17, 0.22))})
		k.frame = f


static func _computer(k: InteriorKit, p: Vector3, old: bool) -> void:
	if old:
		k.soft_box(&"in_solid", p + Vector3(0.0, 0.05, -0.02), Vector3(0.42, 0.1, 0.4), 0.01, Color(0.7, 0.67, 0.57))
		k.soft_box(&"in_solid", p + Vector3(0.0, 0.29, -0.04), Vector3(0.38, 0.36, 0.36), 0.03, Color(0.72, 0.69, 0.6))
		k.box(&"in_glow", p + Vector3(0.0, 0.3, 0.142), Vector3(0.28, 0.22, 0.006), Color(0.05, 0.16, 0.12), false, false)
	else:
		k.box(&"in_solid", p + Vector3(0.0, 0.01, -0.05), Vector3(0.24, 0.02, 0.18), BLACK)
		k.box(&"in_solid", p + Vector3(0.0, 0.1, -0.08), Vector3(0.05, 0.2, 0.03), BLACK)
		k.box(&"in_solid", p + Vector3(0.0, 0.31, -0.06), Vector3(0.54, 0.33, 0.035), BLACK, false, false)
		k.box(&"in_glow", p + Vector3(0.0, 0.31, -0.04), Vector3(0.51, 0.3, 0.004), Color(0.09, 0.16, 0.25), false, false)
	k.box(&"in_solid", p + Vector3(0.0, 0.012, 0.22), Vector3(0.44, 0.022, 0.15), BLACK if not old else Color(0.66, 0.63, 0.54))
	k.box(&"in_solid", p + Vector3(0.3, 0.012, 0.22), Vector3(0.06, 0.024, 0.1), BLACK if not old else Color(0.66, 0.63, 0.54))


static func _phone(k: InteriorKit, p: Vector3) -> void:
	k.soft_box(&"in_solid", p + Vector3(0.0, 0.03, 0.0), Vector3(0.18, 0.06, 0.21), 0.015, Color(0.12, 0.12, 0.13))
	k.soft_box(&"in_solid", p + Vector3(-0.06, 0.08, 0.0), Vector3(0.05, 0.045, 0.22), 0.015, Color(0.09, 0.09, 0.1))


static func _desk_lamp(k: InteriorKit, p: Vector3) -> void:
	k.cyl(&"in_metal", p, 0.075, 0.02, Color(0.1, 0.22, 0.16), 10)
	k.rod(&"in_metal", p + Vector3(0.0, 0.02, 0.0), p + Vector3(0.0, 0.3, -0.04), 0.01, Color(0.55, 0.48, 0.25), 5)
	k.rod(&"in_metal", p + Vector3(0.0, 0.3, -0.04), p + Vector3(-0.12, 0.42, 0.06), 0.01, Color(0.55, 0.48, 0.25), 5)
	k.cyl(&"in_metal", p + Vector3(-0.12, 0.36, 0.08), 0.085, 0.09, Color(0.1, 0.22, 0.16), 10, 0.035)
	k.cyl(&"in_lamp", p + Vector3(-0.12, 0.352, 0.08), 0.07, 0.006, InteriorKit.LAMP_WARM, 10)


## Swivel chair, centred, looks to +Z.
static func office_chair(k: InteriorKit, o: Dictionary) -> void:
	var c: Color = o.get("color", Color(0.14, 0.17, 0.22))
	k.contact(Vector3.ZERO, Vector2(0.55, 0.55), 0.7)
	for a: int in 5:
		var ang: float = TAU * float(a) / 5.0
		k.rod(&"in_solid", Vector3(0.0, 0.09, 0.0), Vector3(cos(ang) * 0.29, 0.06, sin(ang) * 0.29), 0.018, BLACK, 5)
		k.ball(&"in_solid", Vector3(cos(ang) * 0.29, 0.03, sin(ang) * 0.29), Vector3(0.03, 0.03, 0.03), BLACK, 3, 6)
	k.cyl(&"in_metal", Vector3(0.0, 0.08, 0.0), 0.03, 0.32, STEEL_DARK, 8)
	k.soft_box(&"in_fabric", Vector3(0.0, 0.46, 0.0), Vector3(0.48, 0.09, 0.46), 0.03, c)
	k.box_xf(&"in_solid", Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 0.58, -0.24)), Vector3(0.05, 0.3, 0.02), BLACK)
	var back: Transform3D = k.frame
	k.frame = back * Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(0.0, 0.8, -0.25))
	k.soft_box(&"in_fabric", Vector3.ZERO, Vector3(0.44, 0.48, 0.07), 0.03, c)
	k.frame = back
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_solid", Vector3(sx * 0.27, 0.64, -0.02), Vector3(0.05, 0.03, 0.26), BLACK)
		k.box(&"in_solid", Vector3(sx * 0.27, 0.55, -0.1), Vector3(0.03, 0.17, 0.03), BLACK)
	k.collide(Vector3(0.0, 0.45, -0.04), Vector3(0.46, 0.9, 0.46))


## Plain chair, centred, looks to +Z. Options: color, metal (steel legs, plastic shell).
static func chair(k: InteriorKit, o: Dictionary) -> void:
	var metal: bool = bool(o.get("metal", false))
	var c: Color = o.get("color", Color(0.2, 0.3, 0.42) if metal else WOOD)
	var key: StringName = &"in_solid" if metal else &"in_wood"
	var leg: Color = STEEL if metal else c.darkened(0.15)
	k.contact(Vector3.ZERO, Vector2(0.42, 0.42), 0.6)
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_metal" if metal else key, Vector3(sx * 0.19, 0.22, 0.18), Vector3(0.03, 0.44, 0.03), leg)
		k.box(&"in_metal" if metal else key, Vector3(sx * 0.19, 0.44, -0.19), Vector3(0.03, 0.88, 0.03), leg)
	k.soft_box(key, Vector3(0.0, 0.45, 0.0), Vector3(0.43, 0.035, 0.42), 0.012, c)
	if metal:
		k.soft_box(key, Vector3(0.0, 0.72, -0.19), Vector3(0.41, 0.3, 0.03), 0.012, c)
	else:
		for y: float in [0.6, 0.72, 0.84]:
			k.box(key, Vector3(0.0, y, -0.19), Vector3(0.36, 0.06, 0.018), c)
	if bool(o.get("solid", true)):
		k.collide(Vector3(0.0, 0.44, -0.02), Vector3(0.42, 0.88, 0.42))


static func stool(k: InteriorKit, o: Dictionary) -> void:
	var h: float = float(o.get("h", 0.45))
	var c: Color = o.get("color", WOOD)
	k.contact(Vector3.ZERO, Vector2(0.32, 0.32), 0.6)
	k.cyl(&"in_solid", Vector3(0.0, h - 0.05, 0.0), 0.17, 0.05, c, 12)
	for a: int in 4:
		var ang: float = TAU * (float(a) + 0.5) / 4.0
		k.rod(&"in_metal", Vector3(cos(ang) * 0.11, h - 0.05, sin(ang) * 0.11), Vector3(cos(ang) * 0.18, 0.0, sin(ang) * 0.18), 0.013, STEEL_DARK, 5)
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(0.32, h, 0.32))


## Bench without a back, centred along X. Options: w, color.
static func bench(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.8))
	var c: Color = o.get("color", WOOD_LIGHT)
	k.contact(Vector3.ZERO, Vector2(w, 0.36), 0.7)
	for z: float in [-0.12, 0.0, 0.12]:
		k.box(&"in_wood", Vector3(0.0, 0.44, z), Vector3(w, 0.035, 0.1), c, false, false)
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_metal", Vector3(sx * (w * 0.5 - 0.2), 0.21, 0.0), Vector3(0.05, 0.42, 0.3), STEEL_DARK)
	k.collide(Vector3(0.0, 0.23, 0.0), Vector3(w, 0.46, 0.38))


## Table, centred. Options: w (x), d (z), h, color, metal, cloth (Color), chairs (0..8 round it), chair_metal.
static func table(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.4))
	var d: float = float(o.get("d", 0.8))
	var h: float = float(o.get("h", 0.75))
	var metal: bool = bool(o.get("metal", false))
	var c: Color = o.get("color", STEEL if metal else WOOD)
	k.contact(Vector3.ZERO, Vector2(w, d), 0.8)
	k.box(&"in_metal" if metal else &"in_wood", Vector3(0.0, h - 0.02, 0.0), Vector3(w, 0.04, d), c, false, false)
	k.box(&"in_metal" if metal else &"in_wood", Vector3(0.0, h - 0.08, 0.0), Vector3(w - 0.14, 0.08, d - 0.14), c.darkened(0.2), false, false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(&"in_metal" if metal else &"in_wood", Vector3(sx * (w * 0.5 - 0.07), h * 0.5 - 0.02, sz * (d * 0.5 - 0.07)), Vector3(0.06, h - 0.04, 0.06), c.darkened(0.12))
	if o.has("cloth"):
		k.box(&"in_fabric", Vector3(0.0, h - 0.07, 0.0), Vector3(w + 0.06, 0.16, d + 0.06), o["cloth"])
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d))
	var n: int = int(o.get("chairs", 0))
	var f: Transform3D = k.frame
	for q: int in n:
		var side: float = 1.0 if q % 2 == 0 else -1.0
		var per: int = ceili(float(n) * 0.5)
		var x: float = (float(q / 2) + 0.5) / float(per) * w - w * 0.5
		k.frame = f * Transform3D(Basis(Vector3.UP, (PI if side > 0.0 else 0.0) + k.rng.randf_range(-0.2, 0.2)), Vector3(x, 0.0, side * (d * 0.5 + 0.22)))
		chair(k, {"metal": o.get("chair_metal", metal), "color": o.get("chair_color", Color(0.2, 0.3, 0.42) if metal else c), "solid": false})
	k.frame = f


## Round table on one foot, centred. Options: r, h, color, cloth.
static func round_table(k: InteriorKit, o: Dictionary) -> void:
	var r: float = float(o.get("r", 0.45))
	var h: float = float(o.get("h", 0.75))
	var c: Color = o.get("color", WOOD)
	k.contact(Vector3.ZERO, Vector2(r * 2.0, r * 2.0), 0.7)
	k.cyl(&"in_wood", Vector3(0.0, h - 0.035, 0.0), r, 0.035, c, 18)
	k.cyl(&"in_metal", Vector3(0.0, 0.0, 0.0), 0.04, h - 0.03, STEEL_DARK, 8)
	k.cyl(&"in_metal", Vector3.ZERO, 0.25, 0.03, STEEL_DARK, 12)
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(r * 1.7, h, r * 1.7))


## Sofa (back edge at the origin). Options: w (1.0 = armchair, 2.0), color, worn.
static func sofa(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 2.0))
	var c: Color = o.get("color", Color(0.32, 0.22, 0.16))
	var seats: int = maxi(1, roundi((w - 0.4) / 0.65))
	k.contact(Vector3(0.0, 0.0, 0.44), Vector2(w, 0.88))
	k.soft_box(&"in_fabric", Vector3(0.0, 0.24, 0.46), Vector3(w - 0.1, 0.3, 0.82), 0.04, c.darkened(0.12))
	var sw: float = (w - 0.4) / float(seats)
	for s: int in seats:
		var x: float = -w * 0.5 + 0.2 + (float(s) + 0.5) * sw
		k.soft_box(&"in_fabric", Vector3(x, 0.42, 0.52), Vector3(sw - 0.02, 0.15, 0.68), 0.05, c.lightened(0.04))
		var f: Transform3D = k.frame
		k.frame = f * Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(x, 0.66, 0.2))
		k.soft_box(&"in_fabric", Vector3.ZERO, Vector3(sw - 0.03, 0.46, 0.18), 0.06, c)
		k.frame = f
	k.soft_box(&"in_fabric", Vector3(0.0, 0.5, 0.1), Vector3(w, 0.72, 0.18), 0.05, c.darkened(0.06))
	for sx: float in [-1.0, 1.0]:
		k.soft_box(&"in_fabric", Vector3(sx * (w * 0.5 - 0.1), 0.38, 0.46), Vector3(0.2, 0.52, 0.86), 0.06, c)
		k.box(&"in_wood", Vector3(sx * (w * 0.5 - 0.12), 0.05, 0.8), Vector3(0.06, 0.1, 0.06), WOOD_DARK)
	k.collide(Vector3(0.0, 0.25, 0.46), Vector3(w, 0.5, 0.86))
	k.collide(Vector3(0.0, 0.45, 0.1), Vector3(w, 0.9, 0.2))


# --- Storage ---------------------------------------------------------------------------------------------

## Shelf unit against a wall (back edge at the origin). Options: w, d, h, levels, color, metal, back, goods (none,
## grocery, books, files, boxes, tools, evidence, bottles, cups), fill (0..1).
static func shelf(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.2))
	var d: float = float(o.get("d", 0.4))
	var h: float = float(o.get("h", 1.9))
	var levels: int = int(o.get("levels", 5))
	var metal: bool = bool(o.get("metal", false))
	var c: Color = o.get("color", STEEL if metal else WOOD)
	var key: StringName = &"in_metal" if metal else &"in_wood"
	k.contact(Vector3(0.0, 0.0, d * 0.5), Vector2(w, d))
	if metal:
		for sx: float in [-1.0, 1.0]:
			for z: float in [0.02, d - 0.02]:
				k.box(key, Vector3(sx * (w * 0.5 - 0.02), h * 0.5, z), Vector3(0.035, h, 0.035), c.darkened(0.2))
	else:
		for sx2: float in [-1.0, 1.0]:
			k.box(key, Vector3(sx2 * (w * 0.5 - 0.012), h * 0.5, d * 0.5), Vector3(0.025, h, d), c)
	if bool(o.get("back", not metal)):
		k.box(key, Vector3(0.0, h * 0.5, 0.008), Vector3(w, h, 0.012), c.darkened(0.25))
	var step: float = (h - 0.08) / float(levels - 1) if levels > 1 else h
	for q: int in levels:
		var y: float = 0.06 + step * float(q)
		k.box(key, Vector3(0.0, y, d * 0.5), Vector3(w - 0.03, 0.025, d), c.lightened(0.04), false, false)
		if q < levels - 1:
			_goods(k, StringName(str(o.get("goods", "none"))), Vector3(0.0, y + 0.0125, d * 0.5), w - 0.08, d - 0.04, step - 0.05, float(o.get("fill", 0.85)))
	k.collide(Vector3(0.0, h * 0.5, d * 0.5), Vector3(w, h, d))


## Things on one shelf board: a row along X centred at [param p].
static func _goods(k: InteriorKit, kind: StringName, p: Vector3, w: float, d: float, h: float, fill: float) -> void:
	if kind == &"none" or h < 0.1:
		return
	var x: float = -w * 0.5
	var rng: RandomNumberGenerator = k.rng
	while x < w * 0.5 - 0.05:
		if rng.randf() > fill:
			x += rng.randf_range(0.1, 0.3)
			continue
		match kind:
			&"books", &"files":
				var run: int = rng.randi_range(4, 9)
				var file: bool = kind == &"files"
				for q: int in run:
					var bw: float = 0.07 if file else rng.randf_range(0.025, 0.055)
					if x + bw > w * 0.5:
						break
					var bh: float = minf(h * 0.92, 0.31 if file else rng.randf_range(0.19, 0.27))
					var col: Color = [Color(0.2, 0.25, 0.33), Color(0.36, 0.13, 0.12), Color(0.75, 0.72, 0.64), Color(0.16, 0.16, 0.17)][rng.randi() % 4] if file \
							else BOOKS[rng.randi() % BOOKS.size()]
					k.box(&"in_solid", p + Vector3(x + bw * 0.5, bh * 0.5, 0.0), Vector3(bw * 0.94, bh, minf(d * 0.85, 0.28 if file else 0.2)), col)
					if file:
						k.box(&"in_solid", p + Vector3(x + bw * 0.5, bh * 0.62, minf(d * 0.85, 0.28) * 0.5 + 0.001), Vector3(bw * 0.7, 0.09, 0.002), PAPER)
					x += bw
				x += rng.randf_range(0.0, 0.12)
			&"grocery":
				var form: int = rng.randi() % 4
				var col2: Color = GOODS[rng.randi() % GOODS.size()]
				var n: int = rng.randi_range(2, 5)
				var iw: float = [0.075, 0.12, 0.085, 0.16][form]
				var ih: float = minf([0.11, 0.24, 0.27, 0.13][form], h * 0.92)
				for q2: int in n:
					if x + iw > w * 0.5:
						break
					for row: int in (2 if d > 0.34 else 1):
						var z: float = d * 0.5 - iw * 0.55 - float(row) * iw * 1.05
						if form == 0 or form == 2:
							k.cyl(&"in_solid", p + Vector3(x + iw * 0.5, 0.0, z), iw * 0.46, ih, col2, 7, iw * (0.46 if form == 0 else 0.3))
							if row == 0:
								k.cyl(&"in_solid", p + Vector3(x + iw * 0.5, ih * 0.3, z), iw * 0.475, ih * 0.35, PAPER, 7, iw * 0.475, Basis.IDENTITY)
						else:
							k.box(&"in_solid", p + Vector3(x + iw * 0.5, ih * 0.5, z), Vector3(iw * 0.95, ih, iw * 0.5), col2)
							if row == 0:
								k.box(&"in_solid", p + Vector3(x + iw * 0.5, ih * 0.6, z + iw * 0.255), Vector3(iw * 0.6, ih * 0.3, 0.003), PAPER)
					x += iw
				x += 0.03
			&"boxes", &"evidence":
				var bw2: float = rng.randf_range(0.26, 0.42)
				if x + bw2 > w * 0.5 + 0.03:
					break
				var bh2: float = minf(h * 0.9, rng.randf_range(0.18, 0.32))
				var tone: float = rng.randf_range(0.85, 1.1)
				k.box(&"in_solid", p + Vector3(x + bw2 * 0.5, bh2 * 0.5, 0.0), Vector3(bw2 * 0.96, bh2, d * 0.88), Color(0.56 * tone, 0.42 * tone, 0.27 * tone))
				k.box(&"in_solid", p + Vector3(x + bw2 * 0.5, bh2 * 0.55, d * 0.44 + 0.002), Vector3(0.14, 0.09, 0.003), PAPER)
				if kind == &"evidence":
					k.box(&"in_solid", p + Vector3(x + bw2 * 0.5, bh2 * 0.9, 0.0), Vector3(bw2 * 0.97, 0.03, d * 0.89), Color(0.62, 0.12, 0.1))
				x += bw2
			&"tools":
				var tw: float = rng.randf_range(0.12, 0.3)
				var th: float = minf(h * 0.8, rng.randf_range(0.08, 0.22))
				k.box(&"in_metal", p + Vector3(x + tw * 0.5, th * 0.5, 0.0), Vector3(tw * 0.9, th, d * 0.6), [Color(0.5, 0.12, 0.09), STEEL, Color(0.14, 0.24, 0.4), Color(0.6, 0.5, 0.12), STEEL_DARK][rng.randi() % 5])
				x += tw + 0.04
			&"bottles", &"cups":
				var cup: bool = kind == &"cups"
				var r: float = 0.05 if cup else 0.035
				k.cyl(&"in_gloss", p + Vector3(x + r, 0.0, rng.randf_range(-0.05, 0.05)), r * (0.6 if cup else 1.0), minf(h * 0.8, 0.12 if cup else 0.22),
						Color(0.8, 0.64, 0.2) if cup else GOODS[rng.randi() % GOODS.size()], 9, r * (1.0 if cup else 0.45))
				x += r * 2.0 + 0.05
			_:
				x += 0.3


## Double-sided shop shelf in the middle of the floor (centred, long side along X). Options: w, h, goods.
static func gondola(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 3.0))
	var h: float = float(o.get("h", 1.45))
	var c: Color = o.get("color", Color(0.72, 0.71, 0.66))
	k.contact(Vector3.ZERO, Vector2(w, 0.8))
	k.box(&"in_metal", Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, 0.04), c)
	k.box(&"in_metal", Vector3(0.0, 0.08, 0.0), Vector3(w, 0.16, 0.8), c.darkened(0.35))
	var f: Transform3D = k.frame
	for side: int in 2:
		k.frame = f * Transform3D(Basis(Vector3.UP, PI * float(side)), Vector3.ZERO)
		for q: int in 4:
			var y: float = 0.16 + 0.36 * float(q)
			var d: float = 0.38 if q == 0 else 0.32
			if y > h - 0.1:
				break
			if q > 0:
				k.box(&"in_metal", Vector3(0.0, y, 0.02 + d * 0.5), Vector3(w, 0.02, d), c, false, false)
			k.box(&"in_solid", Vector3(0.0, y + 0.012, 0.025 + d), Vector3(w, 0.035, 0.008), Color(0.8, 0.72, 0.2))
			_goods(k, StringName(str(o.get("goods", "grocery"))), Vector3(0.0, y + 0.01, 0.02 + d * 0.5), w - 0.04, d, 0.33, 0.94)
	k.frame = f
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, 0.76))
	k.cover(Vector3(0.0, 0.0, 0.75), Vector3.FORWARD, true)
	k.cover(Vector3(0.0, 0.0, -0.75), Vector3.BACK, true)


## Glass-door drinks cooler against a wall. Options: w, h, on.
static func cooler(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.3))
	var h: float = float(o.get("h", 2.0))
	k.contact(Vector3(0.0, 0.0, 0.36), Vector2(w, 0.72))
	var c: Color = Color(0.82, 0.83, 0.82)
	k.box(&"in_gloss", Vector3(0.0, h * 0.5, 0.03), Vector3(w, h, 0.06), c)
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_gloss", Vector3(sx * (w * 0.5 - 0.03), h * 0.5, 0.36), Vector3(0.06, h, 0.7), c)
	k.box(&"in_gloss", Vector3(0.0, 0.12, 0.36), Vector3(w, 0.24, 0.7), STEEL_DARK)
	k.box(&"in_glow", Vector3(0.0, h - 0.12, 0.38), Vector3(w, 0.24, 0.7), Color(0.14, 0.3, 0.42))
	k.box(&"in_lamp", Vector3(0.0, h - 0.26, 0.62), Vector3(w - 0.2, 0.03, 0.03), InteriorKit.LAMP_COLD, false, false)
	for q: int in 4:
		var y: float = 0.27 + 0.38 * float(q)
		if q > 0:
			k.box(&"in_metal", Vector3(0.0, y, 0.33), Vector3(w - 0.12, 0.012, 0.5), STEEL)
		_goods(k, &"bottles", Vector3(0.0, y + 0.01, 0.48), w - 0.16, 0.2, 0.34, 0.97)
	var doors: int = maxi(1, roundi(w / 0.65))
	for q2: int in doors:
		var x: float = -w * 0.5 + (float(q2) + 0.5) * w / float(doors)
		k.quad(&"in_glass_clear", Vector3(x - w / float(doors) * 0.45, 0.28, 0.71), Vector3(x + w / float(doors) * 0.45, 0.28, 0.71),
				Vector3(x + w / float(doors) * 0.45, h - 0.28, 0.71), Vector3(x - w / float(doors) * 0.45, h - 0.28, 0.71), Vector3.BACK)
		k.box(&"in_metal", Vector3(x + w / float(doors) * 0.42, h * 0.5, 0.735), Vector3(0.025, 0.5, 0.03), STEEL)
		k.box(&"in_metal", Vector3(x - w / float(doors) * 0.5, h * 0.5, 0.71), Vector3(0.04, h - 0.5, 0.03), STEEL_DARK)
	k.collide(Vector3(0.0, h * 0.5, 0.36), Vector3(w, h, 0.72))


## Shop / reception counter, centred along X, front (customers) at +Z. Options: w, d, h, color, top, glass (display
## case), register, bell, panel (front boards).
static func counter(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 2.4))
	var d: float = float(o.get("d", 0.65))
	var h: float = float(o.get("h", 1.05))
	var c: Color = o.get("color", WOOD)
	k.contact(Vector3.ZERO, Vector2(w, d))
	if bool(o.get("glass", false)):
		k.box(&"in_wood", Vector3(0.0, 0.2, 0.0), Vector3(w, 0.4, d), c)
		for q: int in 2:
			k.box(&"in_metal", Vector3(0.0, 0.42 + 0.27 * float(q), 0.0), Vector3(w - 0.06, 0.012, d - 0.06), STEEL)
			_goods(k, StringName(str(o.get("goods", "grocery"))), Vector3(0.0, 0.43 + 0.27 * float(q), 0.0), w - 0.12, d - 0.14, 0.2, 0.8)
		k.quad(&"in_glass_clear", Vector3(-w * 0.5, 0.4, d * 0.5), Vector3(w * 0.5, 0.4, d * 0.5), Vector3(w * 0.5, h - 0.03, d * 0.5), Vector3(-w * 0.5, h - 0.03, d * 0.5), Vector3.BACK)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.box(&"in_metal", Vector3(sx * (w * 0.5 - 0.015), 0.7, sz * (d * 0.5 - 0.015)), Vector3(0.03, h - 0.42, 0.03), STEEL)
	else:
		k.box(&"in_wood", Vector3(0.0, h * 0.5, 0.0), Vector3(w, h - 0.02, d), c)
		var n: int = maxi(1, roundi(w / 0.7))
		for q2: int in n:
			k.box(&"in_wood", Vector3(-w * 0.5 + (float(q2) + 0.5) * w / float(n), h * 0.5, d * 0.5 + 0.008), Vector3(w / float(n) - 0.12, h - 0.3, 0.016), c.lightened(0.06))
		k.box(&"in_solid", Vector3(0.0, 0.05, d * 0.5 - 0.02), Vector3(w, 0.1, 0.06), BLACK)
	k.box(&"in_gloss", Vector3(0.0, h, 0.0), Vector3(w + 0.06, 0.04, d + 0.08), o.get("top", c.lightened(0.15)), false, false)
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d))
	k.cover(Vector3(0.0, 0.0, -d * 0.5 - 0.4), Vector3.BACK, true)
	if bool(o.get("register", false)):
		var p: Vector3 = Vector3(w * 0.25, h + 0.02, -0.02)
		k.soft_box(&"in_metal", p + Vector3(0.0, 0.06, 0.0), Vector3(0.42, 0.12, 0.42), 0.015, Color(0.3, 0.25, 0.2))
		k.soft_box(&"in_metal", p + Vector3(0.0, 0.21, 0.08), Vector3(0.38, 0.2, 0.22), 0.03, Color(0.36, 0.3, 0.23))
		k.box(&"in_glow", p + Vector3(0.0, 0.36, 0.1), Vector3(0.26, 0.08, 0.05), Color(0.06, 0.2, 0.1), false, false)
		for q3: int in 12:
			k.cyl(&"in_solid", p + Vector3(-0.12 + 0.08 * float(q3 % 4), 0.12, -0.17 + 0.05 * float(q3 / 4)), 0.02, 0.02, PAPER, 6)
	if bool(o.get("bell", false)):
		k.ball(&"in_metal", Vector3(-w * 0.2, h + 0.03, 0.12), Vector3(0.05, 0.04, 0.05), Color(0.75, 0.62, 0.25), 4, 10)


## Row of steel lockers (back edge at the origin). Options: n, color, h, open (index of an open one, -1).
static func lockers(k: InteriorKit, o: Dictionary) -> void:
	var n: int = int(o.get("n", 4))
	var h: float = float(o.get("h", 1.85))
	var cw: float = float(o.get("cell", 0.38))
	var c: Color = o.get("color", Color(0.3, 0.38, 0.42))
	var w: float = cw * float(n)
	k.contact(Vector3(0.0, 0.0, 0.25), Vector2(w, 0.5))
	k.box(&"in_metal", Vector3(0.0, h * 0.5, 0.24), Vector3(w, h, 0.47), c.darkened(0.3))
	for q: int in n:
		var x: float = -w * 0.5 + (float(q) + 0.5) * cw
		var tone: Color = c.lightened(0.05 * float(q % 3))
		k.box(&"in_metal", Vector3(x, h * 0.5 + 0.03, 0.485), Vector3(cw - 0.018, h - 0.1, 0.02), tone)
		for v: int in 4:
			k.box(&"in_solid", Vector3(x, h - 0.18 - 0.045 * float(v), 0.497), Vector3(cw * 0.55, 0.012, 0.004), BLACK)
		k.box(&"in_metal", Vector3(x + cw * 0.32, h * 0.52, 0.505), Vector3(0.025, 0.1, 0.025), STEEL)
		k.box(&"in_solid", Vector3(x, h - 0.4, 0.497), Vector3(0.1, 0.045, 0.004), PAPER)
	k.collide(Vector3(0.0, h * 0.5, 0.25), Vector3(w, h, 0.5))


## Filing cabinets side by side. Options: n, color.
static func filing(k: InteriorKit, o: Dictionary) -> void:
	var n: int = int(o.get("n", 2))
	var c: Color = o.get("color", Color(0.42, 0.44, 0.4))
	var w: float = 0.47 * float(n)
	k.contact(Vector3(0.0, 0.0, 0.31), Vector2(w, 0.62))
	for q: int in n:
		var x: float = -w * 0.5 + (float(q) + 0.5) * 0.47
		k.box(&"in_metal", Vector3(x, 0.66, 0.3), Vector3(0.46, 1.32, 0.6), c.darkened(0.12 * float(q % 2)))
		for v: int in 4:
			var y: float = 0.18 + 0.32 * float(v)
			var out: float = 0.18 if q == int(o.get("open", -1)) and v == 2 else 0.0
			k.box(&"in_metal", Vector3(x, y, 0.61 + out), Vector3(0.42, 0.29, 0.02), c.lightened(0.06))
			k.box(&"in_metal", Vector3(x, y + 0.05, 0.625 + out), Vector3(0.12, 0.02, 0.02), STEEL)
			k.box(&"in_solid", Vector3(x, y - 0.02, 0.622 + out), Vector3(0.09, 0.05, 0.004), PAPER)
	k.collide(Vector3(0.0, 0.66, 0.31), Vector3(w, 1.32, 0.62))


## Wardrobe / cupboard. Options: w, h, d, color, hide (people can hide in front of it).
static func wardrobe(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.2))
	var h: float = float(o.get("h", 2.0))
	var d: float = float(o.get("d", 0.6))
	var c: Color = o.get("color", WOOD_DARK)
	k.contact(Vector3(0.0, 0.0, d * 0.5), Vector2(w, d))
	k.box(&"in_wood", Vector3(0.0, h * 0.5, d * 0.5), Vector3(w, h, d), c)
	k.box(&"in_wood", Vector3(0.0, h + 0.02, d * 0.5 + 0.02), Vector3(w + 0.06, 0.05, d + 0.06), c.lightened(0.05), false, false)
	var n: int = maxi(1, roundi(w / 0.55))
	for q: int in n:
		var x: float = -w * 0.5 + (float(q) + 0.5) * w / float(n)
		k.box(&"in_wood", Vector3(x, h * 0.5 + 0.03, d + 0.01), Vector3(w / float(n) - 0.03, h - 0.16, 0.02), c.lightened(0.08))
		k.box(&"in_metal", Vector3(x + (0.17 if q % 2 == 0 else -0.17) * w / float(n) / 0.55, h * 0.5, d + 0.03), Vector3(0.015, 0.12, 0.02), Color(0.65, 0.55, 0.3))
	k.collide(Vector3(0.0, h * 0.5, d * 0.5), Vector3(w, h, d))


# --- Kitchen, bath, bed ------------------------------------------------------------------------------------

## Kitchen row against a wall. Options: w, color, upper, sink, stove, fridge.
static func kitchen(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 2.4))
	var c: Color = o.get("color", Color(0.6, 0.62, 0.54))
	k.contact(Vector3(0.0, 0.0, 0.3), Vector2(w, 0.6))
	k.box(&"in_solid", Vector3(0.0, 0.45, 0.3), Vector3(w, 0.9, 0.58), c.darkened(0.1))
	k.box(&"in_solid", Vector3(0.0, 0.05, 0.56), Vector3(w, 0.1, 0.05), BLACK)
	k.box(&"in_gloss", Vector3(0.0, 0.91, 0.31), Vector3(w + 0.02, 0.035, 0.64), Color(0.33, 0.31, 0.29), false, false)
	var n: int = maxi(1, roundi(w / 0.6))
	var cw: float = w / float(n)
	for q: int in n:
		var x: float = -w * 0.5 + (float(q) + 0.5) * cw
		if bool(o.get("stove", true)) and q == n - 1:
			k.box(&"in_gloss", Vector3(x, 0.47, 0.595), Vector3(cw - 0.02, 0.8, 0.02), Color(0.78, 0.78, 0.76))
			k.box(&"in_solid", Vector3(x, 0.42, 0.61), Vector3(cw * 0.7, 0.3, 0.01), BLACK)
			k.box(&"in_metal", Vector3(x, 0.66, 0.63), Vector3(cw * 0.7, 0.025, 0.025), STEEL)
			for ring: Vector2 in [Vector2(-0.13, 0.2), Vector2(0.13, 0.2), Vector2(-0.13, 0.42), Vector2(0.13, 0.42)]:
				k.cyl(&"in_solid", Vector3(x + ring.x, 0.93, ring.y), 0.085, 0.012, BLACK, 12)
			continue
		k.box(&"in_solid", Vector3(x, 0.42, 0.595), Vector3(cw - 0.02, 0.62, 0.02), c)
		k.box(&"in_solid", Vector3(x, 0.81, 0.595), Vector3(cw - 0.02, 0.13, 0.02), c)
		k.box(&"in_metal", Vector3(x, 0.7, 0.612), Vector3(0.12, 0.015, 0.02), STEEL)
		if bool(o.get("sink", true)) and q == 0:
			k.box(&"in_metal", Vector3(x, 0.93, 0.3), Vector3(0.48, 0.012, 0.4), STEEL)
			k.box(&"in_solid", Vector3(x, 0.932, 0.3), Vector3(0.38, 0.012, 0.3), Color(0.2, 0.21, 0.22))
			k.rod(&"in_metal", Vector3(x, 0.93, 0.08), Vector3(x, 1.14, 0.08), 0.012, STEEL)
			k.rod(&"in_metal", Vector3(x, 1.14, 0.08), Vector3(x, 1.12, 0.24), 0.012, STEEL)
	if bool(o.get("upper", true)):
		for q2: int in n:
			var x2: float = -w * 0.5 + (float(q2) + 0.5) * cw
			k.box(&"in_solid", Vector3(x2, 1.82, 0.17), Vector3(cw - 0.01, 0.62, 0.32), c)
			k.box(&"in_solid", Vector3(x2, 1.82, 0.335), Vector3(cw - 0.03, 0.58, 0.015), c.lightened(0.06))
			k.box(&"in_metal", Vector3(x2 + cw * 0.36, 1.62, 0.35), Vector3(0.015, 0.1, 0.02), STEEL)
	k.collide(Vector3(0.0, 0.46, 0.3), Vector3(w, 0.92, 0.6))
	if bool(o.get("fridge", false)):
		var f: Transform3D = k.frame
		k.frame = f * Transform3D(Basis.IDENTITY, Vector3(w * 0.5 + 0.38, 0.0, 0.0))
		fridge(k, {})
		k.frame = f


static func fridge(k: InteriorKit, o: Dictionary) -> void:
	var c: Color = o.get("color", Color(0.8, 0.8, 0.76))
	k.contact(Vector3(0.0, 0.0, 0.34), Vector2(0.7, 0.68))
	k.soft_box(&"in_gloss", Vector3(0.0, 0.88, 0.32), Vector3(0.7, 1.74, 0.62), 0.02, c)
	k.box(&"in_solid", Vector3(0.0, 1.22, 0.636), Vector3(0.69, 0.012, 0.012), BLACK)
	for y: float in [0.95, 1.4]:
		k.box(&"in_metal", Vector3(-0.27, y, 0.66), Vector3(0.025, 0.3, 0.03), STEEL)
	k.collide(Vector3(0.0, 0.88, 0.33), Vector3(0.7, 1.76, 0.66))


static func toilet(k: InteriorKit, _o: Dictionary) -> void:
	var c: Color = Color(0.85, 0.85, 0.82)
	k.contact(Vector3(0.0, 0.0, 0.35), Vector2(0.4, 0.65))
	k.soft_box(&"in_gloss", Vector3(0.0, 0.6, 0.11), Vector3(0.4, 0.36, 0.18), 0.03, c)
	k.cyl(&"in_gloss", Vector3(0.0, 0.0, 0.42), 0.12, 0.38, c, 12, 0.2)
	k.cyl(&"in_gloss", Vector3(0.0, 0.38, 0.42), 0.21, 0.04, c.darkened(0.06), 14)
	k.collide(Vector3(0.0, 0.4, 0.33), Vector3(0.4, 0.8, 0.64))


static func washbasin(k: InteriorKit, o: Dictionary) -> void:
	var c: Color = Color(0.85, 0.85, 0.82)
	k.soft_box(&"in_gloss", Vector3(0.0, 0.79, 0.23), Vector3(0.55, 0.16, 0.44), 0.05, c)
	k.box(&"in_solid", Vector3(0.0, 0.873, 0.25), Vector3(0.38, 0.004, 0.27), Color(0.55, 0.57, 0.57))
	k.cyl(&"in_gloss", Vector3(0.0, 0.0, 0.16), 0.08, 0.72, c, 10)
	k.rod(&"in_metal", Vector3(0.0, 0.87, 0.06), Vector3(0.0, 0.98, 0.1), 0.012, STEEL)
	k.rod(&"in_metal", Vector3(0.0, 0.98, 0.1), Vector3(0.0, 0.96, 0.2), 0.012, STEEL)
	if bool(o.get("mirror", true)):
		k.box(&"in_metal", Vector3(0.0, 1.5, 0.01), Vector3(0.5, 0.65, 0.02), STEEL)
		k.box(&"in_gloss", Vector3(0.0, 1.5, 0.022), Vector3(0.46, 0.61, 0.004), Color(0.6, 0.68, 0.72), false, false)
	k.collide(Vector3(0.0, 0.43, 0.23), Vector3(0.55, 0.88, 0.46))


## Bed, head at the wall (origin), feet toward +Z. Options: w (0.95 / 1.5), color (blanket), frame (Color), unmade.
static func bed(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 0.95))
	var c: Color = o.get("color", Color(0.2, 0.28, 0.4))
	var fc: Color = o.get("frame", WOOD)
	k.contact(Vector3(0.0, 0.0, 1.03), Vector2(w, 2.06))
	k.box(&"in_wood", Vector3(0.0, 0.48, 0.03), Vector3(w + 0.06, 0.96, 0.05), fc)
	k.box(&"in_wood", Vector3(0.0, 0.3, 2.04), Vector3(w + 0.06, 0.6, 0.05), fc)
	k.box(&"in_wood", Vector3(0.0, 0.26, 1.03), Vector3(w + 0.02, 0.16, 1.98), fc.darkened(0.1), false, false)
	k.soft_box(&"in_fabric", Vector3(0.0, 0.42, 1.03), Vector3(w, 0.2, 1.94), 0.05, Color(0.78, 0.77, 0.72))
	k.soft_box(&"in_fabric", Vector3(0.0, 0.47, 1.28), Vector3(w + 0.05, 0.17, 1.44), 0.05, c)
	k.soft_box(&"in_fabric", Vector3(0.0, 0.56, 0.32), Vector3(minf(w * 0.72, 0.62), 0.12, 0.38), 0.05, Color(0.84, 0.83, 0.79))
	k.box(&"in_fabric", Vector3(0.0, 0.562, 0.62), Vector3(w + 0.055, 0.012, 0.16), Color(0.82, 0.81, 0.77))
	k.collide(Vector3(0.0, 0.29, 1.03), Vector3(w + 0.06, 0.58, 2.06))


static func bunk_bed(k: InteriorKit, o: Dictionary) -> void:
	bed(k, {"color": o.get("color", Color(0.3, 0.33, 0.24)), "frame": STEEL_DARK})
	var c: Color = o.get("color", Color(0.3, 0.33, 0.24))
	for sx: float in [-1.0, 1.0]:
		for z: float in [0.04, 2.02]:
			k.box(&"in_metal", Vector3(sx * 0.49, 0.9, z), Vector3(0.05, 1.8, 0.05), STEEL_DARK)
	k.box(&"in_metal", Vector3(0.0, 1.35, 1.03), Vector3(0.98, 0.06, 2.0), STEEL_DARK, false, false)
	k.soft_box(&"in_fabric", Vector3(0.0, 1.45, 1.03), Vector3(0.94, 0.16, 1.92), 0.04, c)
	k.soft_box(&"in_fabric", Vector3(0.0, 1.56, 0.32), Vector3(0.6, 0.11, 0.36), 0.05, Color(0.84, 0.83, 0.79))
	k.box(&"in_metal", Vector3(0.49, 1.65, 1.25), Vector3(0.03, 0.03, 1.4), STEEL_DARK)
	k.collide(Vector3(0.0, 1.45, 1.03), Vector3(1.0, 0.3, 2.06))


static func nightstand(k: InteriorKit, o: Dictionary) -> void:
	var c: Color = o.get("color", WOOD)
	k.contact(Vector3(0.0, 0.0, 0.2), Vector2(0.45, 0.4))
	k.box(&"in_wood", Vector3(0.0, 0.27, 0.2), Vector3(0.45, 0.54, 0.4), c)
	for y: float in [0.17, 0.4]:
		k.box(&"in_wood", Vector3(0.0, y, 0.405), Vector3(0.4, 0.2, 0.015), c.lightened(0.08))
		k.ball(&"in_metal", Vector3(0.0, y, 0.42), Vector3(0.015, 0.015, 0.015), Color(0.7, 0.6, 0.35), 3, 6)
	if bool(o.get("lamp", true)):
		k.cyl(&"in_gloss", Vector3(0.0, 0.54, 0.18), 0.06, 0.2, Color(0.36, 0.25, 0.18), 10, 0.03)
		k.cyl(&"in_lamp", Vector3(0.0, 0.72, 0.18), 0.13, 0.17, Color(0.9, 0.78, 0.55), 12, 0.09)
	k.collide(Vector3(0.0, 0.27, 0.2), Vector3(0.45, 0.54, 0.4))


# --- Walls: pictures, boards, windows --------------------------------------------------------------------------

## Picture on a wall at eye level (abstract landscape in bands). Options: w, h, y (centre), frame (Color), tone.
static func painting(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 0.9))
	var h: float = float(o.get("h", 0.6))
	var y: float = float(o.get("y", 1.65))
	var fc: Color = o.get("frame", Color(0.42, 0.3, 0.13))
	k.box(&"in_wood", Vector3(0.0, y, 0.015), Vector3(w, h, 0.03), fc, false, false)
	var sky: Color = Color.from_hsv(k.rng.randf_range(0.52, 0.62), k.rng.randf_range(0.2, 0.4), 0.7)
	if k.rng.randf() < 0.4:
		sky = Color.from_hsv(k.rng.randf_range(0.05, 0.11), 0.45, 0.75)
	var land: Color = Color.from_hsv(k.rng.randf_range(0.18, 0.34), 0.4, 0.35)
	var iw: float = w - 0.1
	var ih: float = h - 0.1
	var hz: float = k.rng.randf_range(0.35, 0.55)
	k.box(&"in_solid", Vector3(0.0, y + ih * hz * 0.5, 0.032), Vector3(iw, ih * (1.0 - hz), 0.004), sky, false, false)
	k.box(&"in_solid", Vector3(0.0, y - ih * (1.0 - hz) * 0.5, 0.032), Vector3(iw, ih * hz, 0.004), land, false, false)
	for q: int in 3:
		var bx: float = k.rng.randf_range(-0.35, 0.35) * iw
		k.box(&"in_solid", Vector3(bx, y - ih * 0.5 + ih * hz * k.rng.randf_range(0.6, 1.1), 0.034), Vector3(iw * k.rng.randf_range(0.1, 0.3), ih * k.rng.randf_range(0.08, 0.25), 0.003), land.darkened(0.25 * float(q)), false, false)


## Framed photo of a police officer seen as a silhouette (cap and shoulders), for walls of honour. Options: y, w, tone.
static func portrait(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 0.42))
	var h: float = w * 1.3
	var y: float = float(o.get("y", 1.7))
	k.box(&"in_wood", Vector3(0.0, y, 0.015), Vector3(w, h, 0.03), o.get("frame", WOOD_DARK), false, false)
	k.box(&"in_solid", Vector3(0.0, y, 0.031), Vector3(w - 0.08, h - 0.08, 0.004), o.get("tone", Color(0.6, 0.55, 0.44)), false, false)
	var dark: Color = Color(0.12, 0.13, 0.17)
	k.ball(&"in_solid", Vector3(0.0, y + 0.02, 0.04), Vector3(w * 0.15, w * 0.19, 0.012), Color(0.62, 0.47, 0.36), 6, 12)
	k.box(&"in_solid", Vector3(0.0, y - h * 0.27, 0.042), Vector3(w * 0.62, h * 0.24, 0.004), dark, false, false)
	k.box(&"in_solid", Vector3(0.0, y + w * 0.2, 0.052), Vector3(w * 0.36, w * 0.1, 0.008), dark, false, false)
	k.box(&"in_solid", Vector3(0.0, y + w * 0.14, 0.057), Vector3(w * 0.4, w * 0.03, 0.01), BLACK, false, false)
	k.box(&"in_metal", Vector3(0.0, y - h * 0.5 - 0.05, 0.02), Vector3(w * 0.6, 0.05, 0.01), Color(0.72, 0.6, 0.3), false, false)


## Cork board with papers. Options: w, h, y, papers, strings (red threads: evidence board).
static func notice_board(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.4))
	var h: float = float(o.get("h", 0.9))
	var y: float = float(o.get("y", 1.55))
	k.box(&"in_wood", Vector3(0.0, y, 0.015), Vector3(w, h, 0.03), WOOD, false, false)
	k.box(&"in_solid", Vector3(0.0, y, 0.031), Vector3(w - 0.08, h - 0.08, 0.006), Color(0.52, 0.38, 0.23), false, false)
	k.group = InteriorKit.Group.SMALL
	var pins: Array[Vector3] = []
	for q: int in int(o.get("papers", 7)):
		var p: Vector3 = Vector3(k.rng.randf_range(-0.42, 0.42) * w, y + k.rng.randf_range(-0.34, 0.34) * h, 0.037 + 0.001 * float(q))
		k.box_xf(&"in_solid", Transform3D(Basis(Vector3.BACK, k.rng.randf_range(-0.12, 0.12)), p), Vector3(k.rng.randf_range(0.12, 0.22), k.rng.randf_range(0.14, 0.28), 0.002),
				[PAPER, Color(0.8, 0.76, 0.5), Color(0.62, 0.7, 0.74), PAPER][k.rng.randi() % 4])
		pins.append(p + Vector3(0.0, 0.06, 0.006))
		k.ball(&"in_gloss", pins[-1], Vector3(0.008, 0.008, 0.008), Color(0.7, 0.1, 0.08), 3, 5)
	if bool(o.get("strings", false)):
		for q2: int in range(1, pins.size()):
			k.rod(&"in_solid", pins[q2 - 1], pins[q2], 0.003, Color(0.6, 0.06, 0.05), 3)
	k.group = InteriorKit.Group.FURNITURE


## White board on a wall. Options: w, h, y, scribble.
static func whiteboard(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 2.0))
	var h: float = float(o.get("h", 1.1))
	var y: float = float(o.get("y", 1.55))
	k.box(&"in_metal", Vector3(0.0, y, 0.015), Vector3(w, h, 0.03), STEEL, false, false)
	k.box(&"in_gloss", Vector3(0.0, y, 0.031), Vector3(w - 0.06, h - 0.06, 0.004), Color(0.86, 0.87, 0.86), false, false)
	k.box(&"in_metal", Vector3(0.0, y - h * 0.5 - 0.02, 0.06), Vector3(w * 0.6, 0.02, 0.08), STEEL)
	if bool(o.get("scribble", true)):
		for q: int in 9:
			k.box(&"in_solid", Vector3((float(q % 3) - 1.0) * w * 0.28, y + h * 0.28 - float(q / 3) * h * 0.24, 0.034), Vector3(w * k.rng.randf_range(0.1, 0.24), 0.018, 0.002),
					[Color(0.1, 0.16, 0.5), Color(0.55, 0.1, 0.08), Color(0.08, 0.35, 0.15)][q % 3], false, false)


## Street map of the city on a wall. Options: w, h, y, lit (a glowing one).
static func map_board(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.8))
	var h: float = float(o.get("h", 1.3))
	var y: float = float(o.get("y", 1.6))
	var key: StringName = &"in_glow" if bool(o.get("lit", false)) else &"in_solid"
	var ground: Color = Color(0.05, 0.1, 0.16) if key == &"in_glow" else Color(0.74, 0.7, 0.58)
	var road: Color = Color(0.2, 0.34, 0.42) if key == &"in_glow" else Color(0.9, 0.88, 0.82)
	k.box(&"in_metal", Vector3(0.0, y, 0.012), Vector3(w + 0.06, h + 0.06, 0.024), STEEL_DARK, false, false)
	k.box(key, Vector3(0.0, y, 0.026), Vector3(w, h, 0.004), ground, false, false)
	k.box(key, Vector3(-w * 0.46, y, 0.029), Vector3(w * 0.08, h, 0.003), Color(0.06, 0.22, 0.36) if key == &"in_glow" else Color(0.42, 0.58, 0.68), false, false)
	k.box(key, Vector3(0.0, y + h * 0.05, 0.029), Vector3(w, h * 0.05, 0.003), Color(0.06, 0.22, 0.36) if key == &"in_glow" else Color(0.42, 0.58, 0.68), false, false)
	for q: int in 9:
		k.box(key, Vector3(0.0, y - h * 0.46 + h * 0.115 * float(q), 0.031), Vector3(w * 0.98, 0.008, 0.002), road, false, false)
	for q2: int in 7:
		k.box(key, Vector3(-w * 0.36 + w * 0.135 * float(q2), y, 0.032), Vector3(0.01 if q2 != 3 else 0.02, h * 0.98, 0.002), road, false, false)
	for q3: int in 7:
		k.ball(&"in_glow" if key == &"in_glow" else &"in_gloss", Vector3(k.rng.randf_range(-0.38, 0.42) * w, y + k.rng.randf_range(-0.42, 0.42) * h, 0.036), Vector3(0.014, 0.014, 0.008),
				Color(0.8, 0.12, 0.08) if q3 % 2 == 0 else Color(0.1, 0.3, 0.8), 3, 6)


static func wall_clock(k: InteriorKit, o: Dictionary) -> void:
	var y: float = float(o.get("y", 2.3))
	var tilt: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	k.cyl(&"in_solid", Vector3(0.0, y, 0.0), 0.17, 0.04, BLACK, 18, -1.0, tilt)
	k.cyl(&"in_solid", Vector3(0.0, y, 0.0), 0.15, 0.043, PAPER, 18, -1.0, tilt)
	k.box_xf(&"in_solid", Transform3D(Basis(Vector3.BACK, 0.7), Vector3(-0.025, y + 0.03, 0.046)), Vector3(0.012, 0.09, 0.004), BLACK)
	k.box_xf(&"in_solid", Transform3D(Basis(Vector3.BACK, -1.1), Vector3(0.05, y + 0.025, 0.047)), Vector3(0.009, 0.13, 0.004), BLACK)


## A window that is only a picture (upper floors behind the shader facade): frame, glowing daylight pane, sill.
## Options: w, h, y (sill height), blind (0..1), curtains (Color).
static func fake_window(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.3))
	var h: float = float(o.get("h", 1.7))
	var y: float = float(o.get("y", 0.75))
	var fc: Color = o.get("frame", Color(0.7, 0.67, 0.58))
	k.quad(&"in_glass", Vector3(-w * 0.5, y, 0.012), Vector3(w * 0.5, y, 0.012), Vector3(w * 0.5, y + h, 0.012), Vector3(-w * 0.5, y + h, 0.012), Vector3.BACK)
	k.quad(&"in_sky", Vector3(-w * 0.5, y, 0.006), Vector3(w * 0.5, y, 0.006), Vector3(w * 0.5, y + h, 0.006), Vector3(-w * 0.5, y + h, 0.006), Vector3.BACK)
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_solid", Vector3(sx * w * 0.5, y + h * 0.5, 0.03), Vector3(0.09, h + 0.1, 0.06), fc)
	for yy: float in [y, y + h * 0.52, y + h]:
		k.box(&"in_solid", Vector3(0.0, yy, 0.03), Vector3(w + 0.09, 0.07, 0.06), fc, false, false)
	k.box(&"in_solid", Vector3(0.0, y + h * 0.5, 0.025), Vector3(0.04, h, 0.04), fc)
	k.box(&"in_solid", Vector3(0.0, y - 0.04, 0.09), Vector3(w + 0.2, 0.04, 0.2), fc, false, false)
	var blind: float = float(o.get("blind", 0.0))
	if blind > 0.0:
		var n: int = int(h * blind / 0.06)
		for q: int in n:
			k.box_xf(&"in_solid", Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.0, y + h - 0.05 - 0.06 * float(q), 0.07)), Vector3(w - 0.02, 0.05, 0.004), Color(0.76, 0.74, 0.67))
	if o.has("curtains"):
		curtains(k, {"w": w + 0.5, "h": h + 0.45, "y": y - 0.25, "color": o["curtains"]})


## Curtains of [w] m on a rod with the lower edge at y. Options: color, closed.
static func curtains(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.8))
	var h: float = float(o.get("h", 2.0))
	var y: float = float(o.get("y", 0.4))
	var c: Color = o.get("color", Color(0.45, 0.2, 0.15))
	k.rod(&"in_metal", Vector3(-w * 0.5 - 0.08, y + h, 0.12), Vector3(w * 0.5 + 0.08, y + h, 0.12), 0.014, Color(0.5, 0.42, 0.25))
	var half: float = w * (0.5 if bool(o.get("closed", false)) else 0.2)
	for sx: float in [-1.0, 1.0]:
		var folds: int = maxi(3, int(half / 0.09))
		for q: int in folds:
			var x: float = sx * (w * 0.5 - (float(q) + 0.5) * half / float(folds))
			k.box(&"in_fabric", Vector3(x, y + h * 0.5, 0.12 + (0.018 if q % 2 == 0 else -0.018)), Vector3(half / float(folds) * 1.05, h, 0.03), c if q % 2 == 0 else c.darkened(0.18))


static func radiator(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 0.9))
	var c: Color = o.get("color", Color(0.66, 0.65, 0.6))
	var n: int = int(w / 0.075)
	for q: int in n:
		k.box(&"in_metal", Vector3(-w * 0.5 + (float(q) + 0.5) * w / float(n), 0.4, 0.09), Vector3(0.05, 0.56, 0.11), c)
	k.rod(&"in_metal", Vector3(-w * 0.5 - 0.1, 0.15, 0.09), Vector3(w * 0.5, 0.15, 0.09), 0.015, c.darkened(0.2))
	k.collide(Vector3(0.0, 0.4, 0.09), Vector3(w, 0.6, 0.14))


# --- Small room things ------------------------------------------------------------------------------------------

static func rug(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 2.4))
	var d: float = float(o.get("d", 1.6))
	var c: Color = o.get("color", Color(0.4, 0.13, 0.1))
	k.box(&"in_fabric", Vector3(0.0, 0.006, 0.0), Vector3(w, 0.012, d), c)
	k.box(&"in_fabric", Vector3(0.0, 0.008, 0.0), Vector3(w - 0.24, 0.012, d - 0.24), o.get("color2", Color(0.6, 0.5, 0.34)))
	k.box(&"in_fabric", Vector3(0.0, 0.01, 0.0), Vector3(w - 0.36, 0.012, d - 0.36), c.lightened(0.05))


## Potted plant, centred. Options: h, pot (Color), dead.
static func plant(k: InteriorKit, o: Dictionary) -> void:
	var h: float = float(o.get("h", 1.2))
	var pot: float = clampf(h * 0.28, 0.14, 0.42)
	k.contact(Vector3.ZERO, Vector2(pot * 1.2, pot * 1.2), 0.7)
	k.cyl(&"in_solid", Vector3.ZERO, pot * 0.38, pot, o.get("pot", Color(0.5, 0.26, 0.16)), 12, pot * 0.55)
	k.cyl(&"in_solid", Vector3(0.0, pot - 0.02, 0.0), pot * 0.5, 0.02, Color(0.12, 0.08, 0.05), 12)
	var dead: bool = bool(o.get("dead", false))
	var leaf: Color = Color(0.4, 0.32, 0.16) if dead else Color(0.13, 0.32, 0.12)
	for q: int in (9 if dead else 16):
		var a: float = k.rng.randf() * TAU
		var y: float = pot + (h - pot) * k.rng.randf_range(0.25, 1.0)
		var r: float = (h - pot) * k.rng.randf_range(0.12, 0.34)
		var tip: Vector3 = Vector3(cos(a) * r, y - (0.15 if dead else 0.0), sin(a) * r)
		k.rod(&"in_solid", Vector3(0.0, pot + (y - pot) * 0.35, 0.0), tip, 0.006, leaf.darkened(0.2), 3)
		var b: Basis = Basis(Vector3.UP, -a) * Basis(Vector3.BACK, k.rng.randf_range(-0.7, 0.3))
		k.box_xf(&"in_solid", Transform3D(b, tip), Vector3(h * 0.17, 0.004, h * 0.075), leaf.lightened(k.rng.randf_range(0.0, 0.14)))
	k.collide(Vector3(0.0, pot * 0.5, 0.0), Vector3(pot, pot, pot))


static func floor_lamp(k: InteriorKit, o: Dictionary) -> void:
	k.cyl(&"in_metal", Vector3.ZERO, 0.14, 0.03, STEEL_DARK, 12)
	k.rod(&"in_metal", Vector3.ZERO, Vector3(0.0, 1.5, 0.0), 0.014, Color(0.5, 0.42, 0.24))
	k.cyl(&"in_lamp", Vector3(0.0, 1.42, 0.0), 0.21, 0.26, o.get("color", Color(0.9, 0.75, 0.5)), 14, 0.14)
	k.collide(Vector3(0.0, 0.8, 0.0), Vector3(0.2, 1.6, 0.2))


static func trash_bin(k: InteriorKit, o: Dictionary) -> void:
	k.contact(Vector3.ZERO, Vector2(0.28, 0.28), 0.6)
	k.cyl(&"in_metal", Vector3.ZERO, 0.11, 0.32, o.get("color", STEEL_DARK), 12, 0.15)
	k.group = InteriorKit.Group.SMALL
	for q: int in 3:
		k.ball(&"in_solid", Vector3(k.rng.randf_range(-0.07, 0.07), 0.31, k.rng.randf_range(-0.07, 0.07)), Vector3(0.05, 0.04, 0.05), PAPER, 3, 5)
	k.group = InteriorKit.Group.FURNITURE


## Pile of cardboard boxes, centred. Options: n, size.
static func boxes(k: InteriorKit, o: Dictionary) -> void:
	var n: int = int(o.get("n", 3))
	var s: float = float(o.get("size", 0.5))
	var y: float = 0.0
	var x: float = 0.0
	for q: int in n:
		var sz: Vector3 = Vector3(s * k.rng.randf_range(0.8, 1.15), s * k.rng.randf_range(0.6, 0.9), s * k.rng.randf_range(0.7, 1.0))
		if q == 2 or q == 5:
			y = 0.0
			x += s * 1.12
		var tone: float = k.rng.randf_range(0.82, 1.08)
		var c: Color = Color(0.55 * tone, 0.41 * tone, 0.26 * tone)
		var b: Basis = Basis(Vector3.UP, k.rng.randf_range(-0.3, 0.3))
		if y == 0.0:
			k.contact(Vector3(x, 0.0, 0.0), Vector2(sz.x, sz.z), 0.8)
		k.box_xf(&"in_solid", Transform3D(b, Vector3(x, y + sz.y * 0.5, 0.0)), sz, c, true)
		k.box_xf(&"in_solid", Transform3D(b, Vector3(x, y + sz.y + 0.002, 0.0)), Vector3(sz.x * 1.002, 0.003, 0.06), Color(0.68, 0.58, 0.4))
		k.box_xf(&"in_solid", Transform3D(b, Vector3(x, y + sz.y * 0.5, 0.0) + b * Vector3(0.0, 0.0, sz.z * 0.5 + 0.001)), Vector3(0.12, 0.08, 0.002), PAPER)
		y += sz.y


## Furniture under a dust sheet, centred. Options: w, d, h.
static func dust_sheet(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.6))
	var d: float = float(o.get("d", 0.9))
	var h: float = float(o.get("h", 0.85))
	var c: Color = Color(0.66, 0.64, 0.58)
	k.contact(Vector3.ZERO, Vector2(w, d))
	var im: InteriorMesh = k.mesh_of(InteriorKit.Group.FURNITURE)
	var nx: int = maxi(5, int(w / 0.22))
	# Sheet: flat top, sides falling in folds that spread on the floor.
	k.soft_box(&"in_fabric", Vector3(0.0, h - 0.05, 0.0), Vector3(w * 0.96, 0.14, d * 0.96), 0.06, c.lightened(0.05))
	for side: int in 4:
		var ln: float = w if side % 2 == 0 else d
		var out: float = d * 0.5 if side % 2 == 0 else w * 0.5
		var b: Basis = Basis(Vector3.UP, PI * 0.5 * float(side))
		var n: int = nx if side % 2 == 0 else maxi(4, int(d / 0.22))
		for q: int in n:
			var x0: float = -ln * 0.5 + ln * float(q) / float(n)
			var x1: float = -ln * 0.5 + ln * float(q + 1) / float(n)
			var f0: float = 0.05 if q % 2 == 0 else 0.13
			var f1: float = 0.13 if q % 2 == 0 else 0.05
			var p: Array[Vector3] = [b * Vector3(x0, 0.0, out + f0), b * Vector3(x1, 0.0, out + f1), b * Vector3(x1 * 0.96, h, out - 0.02), b * Vector3(x0 * 0.96, h, out - 0.02)]
			var nn: Vector3 = (k.frame.basis * (p[1] - p[0]).cross(p[3] - p[0])).normalized()
			im.add_quad_auto(&"in_fabric", k.frame * p[0], k.frame * p[1], k.frame * p[2], k.frame * p[3], nn, c if q % 2 == 0 else c.darkened(0.07))
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d))


## Television on a stand (back edge at the origin). Options: on, old.
static func tv(k: InteriorKit, o: Dictionary) -> void:
	k.contact(Vector3(0.0, 0.0, 0.22), Vector2(1.1, 0.44))
	k.box(&"in_wood", Vector3(0.0, 0.25, 0.22), Vector3(1.1, 0.5, 0.42), o.get("color", WOOD_DARK), true)
	k.soft_box(&"in_solid", Vector3(0.0, 0.79, 0.24), Vector3(0.72, 0.54, 0.4), 0.03, Color(0.12, 0.12, 0.12))
	k.box(&"in_glow" if bool(o.get("on", false)) else &"in_gloss", Vector3(-0.05, 0.8, 0.443), Vector3(0.52, 0.4, 0.006),
			Color(0.16, 0.22, 0.3) if bool(o.get("on", false)) else Color(0.06, 0.07, 0.08), false, false)
	k.rod(&"in_metal", Vector3(0.0, 1.05, 0.2), Vector3(-0.22, 1.38, 0.16), 0.005, STEEL, 3)
	k.rod(&"in_metal", Vector3(0.0, 1.05, 0.2), Vector3(0.22, 1.38, 0.16), 0.005, STEEL, 3)


## Wall of screens. Options: cols, rows, y (centre), on, size (one screen), color.
static func screens(k: InteriorKit, o: Dictionary) -> void:
	var cols: int = int(o.get("cols", 3))
	var rows: int = int(o.get("rows", 3))
	var s: Vector2 = o.get("size", Vector2(0.72, 0.43))
	var y: float = float(o.get("y", 1.75))
	var on: bool = bool(o.get("on", true))
	k.box(&"in_metal", Vector3(0.0, y, 0.02), Vector3((s.x + 0.05) * float(cols) + 0.1, (s.y + 0.05) * float(rows) + 0.1, 0.04), STEEL_DARK, false, false)
	for r: int in rows:
		for c: int in cols:
			var p: Vector3 = Vector3((float(c) - float(cols - 1) * 0.5) * (s.x + 0.05), y + (float(rows - 1) * 0.5 - float(r)) * (s.y + 0.05), 0.07)
			k.box(&"in_solid", p, Vector3(s.x, s.y, 0.08), BLACK, false, false)
			var tone: Color = Color(0.1, 0.17, 0.2).lerp(Color(0.2, 0.26, 0.26), k.rng.randf())
			k.box(&"in_glow" if on else &"in_gloss", p + Vector3(0.0, 0.0, 0.042), Vector3(s.x - 0.05, s.y - 0.05, 0.004), tone if on else Color(0.03, 0.035, 0.04), false, false)
			if on:
				# A street seen from above: a dark road, a lighter pavement, a car.
				k.box(&"in_glow", p + Vector3(0.0, -s.y * 0.14, 0.0445), Vector3(s.x - 0.06, s.y * 0.26, 0.002), tone.darkened(0.45), false, false)
				k.box(&"in_glow", p + Vector3(k.rng.randf_range(-0.25, 0.25) * s.x, -s.y * 0.12, 0.046), Vector3(s.x * 0.14, s.y * 0.1, 0.002), tone.lightened(0.35), false, false)


static func flag(k: InteriorKit, o: Dictionary) -> void:
	var c: Color = o.get("color", Color(0.1, 0.18, 0.4))
	k.cyl(&"in_metal", Vector3.ZERO, 0.16, 0.04, Color(0.6, 0.5, 0.25), 12)
	k.rod(&"in_metal", Vector3.ZERO, Vector3(0.0, 2.3, 0.0), 0.016, Color(0.6, 0.5, 0.25))
	k.ball(&"in_metal", Vector3(0.0, 2.33, 0.0), Vector3(0.04, 0.04, 0.04), Color(0.75, 0.62, 0.3), 4, 8)
	for q: int in 5:
		k.box(&"in_fabric", Vector3(0.06 + 0.07 * float(q), 1.68 - 0.04 * float(q), 0.025 if q % 2 == 0 else -0.025), Vector3(0.075, 1.0, 0.02), c if q % 2 == 0 else c.darkened(0.2))
	k.box(&"in_metal", Vector3(0.2, 1.72, 0.045), Vector3(0.12, 0.14, 0.01), Color(0.7, 0.72, 0.75), false, false)


## Glass cabinet for cups and medals (back edge at the origin). Options: w, h, goods (cups / medals), empty.
static func trophy_case(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.6))
	var h: float = float(o.get("h", 1.9))
	var c: Color = o.get("color", WOOD_DARK)
	k.contact(Vector3(0.0, 0.0, 0.2), Vector2(w, 0.4))
	k.box(&"in_wood", Vector3(0.0, 0.3, 0.2), Vector3(w, 0.6, 0.4), c)
	k.box(&"in_wood", Vector3(0.0, h - 0.04, 0.2), Vector3(w, 0.08, 0.42), c, false, false)
	k.box(&"in_fabric", Vector3(0.0, (h + 0.6) * 0.5, 0.012), Vector3(w, h - 0.6, 0.02), Color(0.1, 0.14, 0.28))
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_wood", Vector3(sx * (w * 0.5 - 0.02), (h + 0.6) * 0.5, 0.2), Vector3(0.04, h - 0.6, 0.4), c)
	for y: float in [0.61, 1.02, 1.42]:
		k.box(&"in_glass_clear", Vector3(0.0, y, 0.2), Vector3(w - 0.08, 0.01, 0.34), WHITE_GLASS, false, false)
		if not bool(o.get("empty", false)):
			if o.get("goods", &"cups") == &"medals":
				for q: int in int(w / 0.2):
					var x: float = -w * 0.5 + 0.18 + 0.2 * float(q)
					k.box(&"in_fabric", Vector3(x, y + 0.2, 0.03), Vector3(0.04, 0.12, 0.006), [Color(0.12, 0.2, 0.5), Color(0.6, 0.12, 0.1), Color(0.75, 0.75, 0.7)][q % 3])
					k.cyl(&"in_metal", Vector3(x, y + 0.11, 0.03), 0.032, 0.008, Color(0.78, 0.62, 0.22) if q % 2 == 0 else Color(0.72, 0.73, 0.75), 10, -1.0, Basis(Vector3.RIGHT, PI * 0.5))
			else:
				_goods(k, &"cups", Vector3(0.0, y + 0.006, 0.2), w - 0.16, 0.2, 0.34, 0.8)
	k.quad(&"in_glass_clear", Vector3(-w * 0.5 + 0.04, 0.6, 0.4), Vector3(w * 0.5 - 0.04, 0.6, 0.4), Vector3(w * 0.5 - 0.04, h - 0.08, 0.4), Vector3(-w * 0.5 + 0.04, h - 0.08, 0.4), Vector3.BACK)
	k.box(&"in_lamp", Vector3(0.0, h - 0.1, 0.33), Vector3(w - 0.2, 0.02, 0.03), InteriorKit.LAMP_WARM, false, false)
	k.collide(Vector3(0.0, h * 0.5, 0.2), Vector3(w, h, 0.4))


const WHITE_GLASS: Color = Color(1.0, 1.0, 1.0)


# --- Sport, club, clinic -----------------------------------------------------------------------------------------

static func table_tennis(k: InteriorKit, o: Dictionary) -> void:
	var c: Color = o.get("color", Color(0.08, 0.28, 0.2))
	k.contact(Vector3.ZERO, Vector2(2.74, 1.52), 0.7)
	k.box(&"in_solid", Vector3(0.0, 0.745, 0.0), Vector3(2.74, 0.03, 1.525), c, false, false)
	for z: float in [-0.75, 0.0, 0.75]:
		k.box(&"in_solid", Vector3(0.0, 0.7615, z), Vector3(2.74, 0.003, 0.02 if z != 0.0 else 0.008), PAPER)
	for x: float in [-1.36, 1.36]:
		k.box(&"in_solid", Vector3(x, 0.7615, 0.0), Vector3(0.02, 0.003, 1.525), PAPER)
	k.box(&"in_fabric", Vector3(0.0, 0.835, 0.0), Vector3(0.012, 0.15, 1.7), Color(0.12, 0.13, 0.14))
	k.box(&"in_solid", Vector3(0.0, 0.91, 0.0), Vector3(0.016, 0.014, 1.7), PAPER)
	for sx: float in [-0.95, 0.95]:
		for sz: float in [-0.5, 0.5]:
			k.box(&"in_metal", Vector3(sx, 0.36, sz), Vector3(0.05, 0.72, 0.05), STEEL_DARK)
	k.collide(Vector3(0.0, 0.38, 0.0), Vector3(2.74, 0.76, 1.52))
	for sx2: float in [-1.0, 1.0]:
		k.cyl(&"in_solid", Vector3(sx2 * 0.9, 0.762, sx2 * 0.3), 0.08, 0.012, Color(0.6, 0.1, 0.08), 12)
		k.box(&"in_wood", Vector3(sx2 * 0.9 + 0.11, 0.768, sx2 * 0.3), Vector3(0.1, 0.014, 0.025), WOOD_LIGHT)
	k.ball(&"in_solid", Vector3(0.3, 0.78, -0.2), Vector3(0.02, 0.02, 0.02), PAPER, 4, 6)


## Basketball board on a wall. Options: y (ring height).
static func wall_hoop(k: InteriorKit, o: Dictionary) -> void:
	var y: float = float(o.get("y", 3.05))
	k.box(&"in_solid", Vector3(0.0, y + 0.45, 0.32), Vector3(1.8, 1.05, 0.04), Color(0.84, 0.84, 0.8), false, false)
	for e: Array in [[Vector3(0.0, y + 0.12, 0.343), Vector3(0.6, 0.05, 0.004)], [Vector3(0.0, y + 0.57, 0.343), Vector3(0.6, 0.05, 0.004)],
			[Vector3(-0.3, y + 0.345, 0.343), Vector3(0.05, 0.5, 0.004)], [Vector3(0.3, y + 0.345, 0.343), Vector3(0.05, 0.5, 0.004)]]:
		k.box(&"in_solid", e[0] as Vector3, e[1] as Vector3, Color(0.65, 0.14, 0.1), false, false)
	for sx: float in [-0.5, 0.5]:
		k.rod(&"in_metal", Vector3(sx, y + 0.8, 0.0), Vector3(sx, y + 0.7, 0.3), 0.025, STEEL_DARK)
		k.rod(&"in_metal", Vector3(sx, y + 0.1, 0.0), Vector3(sx, y + 0.2, 0.3), 0.025, STEEL_DARK)
	for q: int in 14:
		var a0: float = TAU * float(q) / 14.0
		var a1: float = TAU * float(q + 1) / 14.0
		var c: Vector3 = Vector3(0.0, y, 0.6)
		k.rod(&"in_metal", c + Vector3(cos(a0) * 0.23, 0.0, sin(a0) * 0.23), c + Vector3(cos(a1) * 0.23, 0.0, sin(a1) * 0.23), 0.01, Color(0.75, 0.25, 0.08), 4)
		k.rod(&"in_solid", c + Vector3(cos(a0) * 0.23, 0.0, sin(a0) * 0.23), c + Vector3(cos(a1) * 0.13, -0.4, sin(a1) * 0.13), 0.004, PAPER, 3)


## Wooden wall bars. Options: w, h.
static func wall_bars(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.8))
	var h: float = float(o.get("h", 2.5))
	for x: float in [-w * 0.5, 0.0, w * 0.5]:
		k.box(&"in_wood", Vector3(x, h * 0.5, 0.07), Vector3(0.05, h, 0.12), WOOD_LIGHT)
	for q: int in int(h / 0.17):
		k.rod(&"in_wood", Vector3(-w * 0.5, 0.2 + 0.17 * float(q), 0.11), Vector3(w * 0.5, 0.2 + 0.17 * float(q), 0.11), 0.018, WOOD_LIGHT, 6)
	k.collide(Vector3(0.0, h * 0.5, 0.07), Vector3(w, h, 0.14))


static func punching_bag(k: InteriorKit, o: Dictionary) -> void:
	var top: float = float(o.get("h", k.clear_h))
	k.rod(&"in_metal", Vector3(0.0, top, 0.0), Vector3(0.0, 1.75, 0.0), 0.012, STEEL)
	k.cyl(&"in_solid", Vector3(0.0, 0.75, 0.0), 0.17, 1.0, o.get("color", Color(0.38, 0.09, 0.07)), 14)
	k.cyl(&"in_solid", Vector3(0.0, 1.15, 0.0), 0.174, 0.12, BLACK, 14)
	k.collide(Vector3(0.0, 1.25, 0.0), Vector3(0.32, 1.0, 0.32))


## Weight bench with a barbell, centred.
static func weight_bench(k: InteriorKit, _o: Dictionary) -> void:
	k.contact(Vector3.ZERO, Vector2(0.6, 1.3), 0.7)
	k.soft_box(&"in_solid", Vector3(0.0, 0.45, 0.1), Vector3(0.3, 0.08, 1.15), 0.02, Color(0.12, 0.12, 0.13))
	for z: float in [-0.35, 0.55]:
		k.box(&"in_metal", Vector3(0.0, 0.2, z), Vector3(0.45, 0.4, 0.06), STEEL_DARK)
	for sx: float in [-0.5, 0.5]:
		k.box(&"in_metal", Vector3(sx, 0.5, -0.45), Vector3(0.05, 1.0, 0.05), STEEL_DARK)
	var tilt: Basis = Basis(Vector3.BACK, -PI * 0.5)
	k.cyl(&"in_metal", Vector3(-1.05, 1.03, -0.43), 0.014, 2.1, STEEL, 6, -1.0, tilt)
	for x: float in [-0.95, -0.88, 0.83, 0.9]:
		k.cyl(&"in_metal", Vector3(x, 1.03, -0.43), 0.21, 0.05, STEEL_DARK, 14, -1.0, tilt)
	k.collide(Vector3(0.0, 0.5, 0.0), Vector3(1.0, 1.0, 1.3))


static func dumbbell_rack(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.8))
	k.contact(Vector3(0.0, 0.0, 0.25), Vector2(w, 0.5))
	for y: float in [0.35, 0.75]:
		k.box(&"in_metal", Vector3(0.0, y, 0.25), Vector3(w, 0.04, 0.34), STEEL_DARK, false, false)
		for q: int in int(w / 0.3):
			var x: float = -w * 0.5 + 0.18 + 0.3 * float(q)
			var r: float = 0.045 + 0.008 * float(q)
			for sz: float in [-0.1, 0.1]:
				k.cyl(&"in_solid", Vector3(x, y + 0.02 + r, 0.25 + sz - 0.03), r, 0.07, BLACK, 8, -1.0, Basis(Vector3.RIGHT, PI * 0.5))
			k.rod(&"in_metal", Vector3(x, y + 0.02 + r, 0.12), Vector3(x, y + 0.02 + r, 0.38), 0.014, STEEL)
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_metal", Vector3(sx * (w * 0.5 - 0.03), 0.45, 0.25), Vector3(0.05, 0.9, 0.36), STEEL_DARK)
	k.collide(Vector3(0.0, 0.45, 0.25), Vector3(w, 0.9, 0.42))


static func treadmill(k: InteriorKit, _o: Dictionary) -> void:
	k.contact(Vector3.ZERO, Vector2(0.75, 1.7))
	k.soft_box(&"in_solid", Vector3(0.0, 0.1, 0.0), Vector3(0.75, 0.2, 1.7), 0.03, Color(0.2, 0.21, 0.22))
	k.box(&"in_solid", Vector3(0.0, 0.203, 0.05), Vector3(0.48, 0.008, 1.45), BLACK)
	for sx: float in [-1.0, 1.0]:
		k.rod(&"in_metal", Vector3(sx * 0.33, 0.15, -0.7), Vector3(sx * 0.33, 1.2, -0.55), 0.025, STEEL)
		k.rod(&"in_metal", Vector3(sx * 0.33, 1.0, -0.6), Vector3(sx * 0.33, 1.0, -0.1), 0.02, STEEL)
	k.soft_box(&"in_solid", Vector3(0.0, 1.25, -0.55), Vector3(0.7, 0.25, 0.08), 0.02, BLACK)
	k.box(&"in_glow", Vector3(0.0, 1.28, -0.506), Vector3(0.24, 0.12, 0.004), Color(0.1, 0.3, 0.2), false, false)
	k.collide(Vector3(0.0, 0.1, 0.0), Vector3(0.75, 0.2, 1.7))
	k.collide(Vector3(0.0, 0.7, -0.6), Vector3(0.75, 1.4, 0.2))


static func gym_mat(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 2.0))
	var d: float = float(o.get("d", 1.2))
	k.contact(Vector3.ZERO, Vector2(w, d), 0.5)
	k.soft_box(&"in_solid", Vector3(0.0, 0.03, 0.0), Vector3(w, 0.06, d), 0.015, o.get("color", Color(0.13, 0.25, 0.45)))


## Hospital bed, head at the wall.
static func clinic_bed(k: InteriorKit, _o: Dictionary) -> void:
	k.contact(Vector3(0.0, 0.0, 1.0), Vector2(0.9, 2.0), 0.7)
	for sx: float in [-1.0, 1.0]:
		for z: float in [0.12, 1.9]:
			k.rod(&"in_metal", Vector3(sx * 0.38, 0.0, z), Vector3(sx * 0.38, 0.55, z), 0.02, Color(0.76, 0.77, 0.77))
	k.box(&"in_metal", Vector3(0.0, 0.55, 1.0), Vector3(0.86, 0.05, 1.96), Color(0.76, 0.77, 0.77), false, false)
	k.soft_box(&"in_fabric", Vector3(0.0, 0.65, 1.0), Vector3(0.84, 0.15, 1.92), 0.04, Color(0.85, 0.86, 0.85))
	k.soft_box(&"in_fabric", Vector3(0.0, 0.69, 1.35), Vector3(0.88, 0.12, 1.15), 0.04, Color(0.42, 0.56, 0.6))
	k.soft_box(&"in_fabric", Vector3(0.0, 0.76, 0.3), Vector3(0.56, 0.1, 0.36), 0.04, Color(0.88, 0.88, 0.86))
	k.box(&"in_metal", Vector3(0.0, 0.8, 0.04), Vector3(0.86, 0.5, 0.03), Color(0.7, 0.72, 0.72))
	k.collide(Vector3(0.0, 0.38, 1.0), Vector3(0.88, 0.76, 2.0))


static func medicine_cabinet(k: InteriorKit, _o: Dictionary) -> void:
	k.contact(Vector3(0.0, 0.0, 0.2), Vector2(0.9, 0.4))
	k.box(&"in_gloss", Vector3(0.0, 0.45, 0.2), Vector3(0.9, 0.9, 0.4), Color(0.8, 0.82, 0.81))
	k.box(&"in_gloss", Vector3(0.0, 1.4, 0.03), Vector3(0.9, 1.0, 0.04), Color(0.8, 0.82, 0.81))
	for y: float in [0.93, 1.25, 1.57]:
		k.box(&"in_metal", Vector3(0.0, y, 0.19), Vector3(0.86, 0.015, 0.3), STEEL)
		_goods(k, &"bottles", Vector3(0.0, y + 0.01, 0.2), 0.8, 0.16, 0.2, 0.7)
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_gloss", Vector3(sx * 0.44, 1.4, 0.19), Vector3(0.03, 1.0, 0.34), Color(0.8, 0.82, 0.81))
	k.box(&"in_gloss", Vector3(0.0, 1.9, 0.2), Vector3(0.92, 0.04, 0.4), Color(0.8, 0.82, 0.81), false, false)
	k.quad(&"in_glass_clear", Vector3(-0.44, 0.92, 0.36), Vector3(0.44, 0.92, 0.36), Vector3(0.44, 1.88, 0.36), Vector3(-0.44, 1.88, 0.36), Vector3.BACK)
	k.box(&"in_solid", Vector3(0.0, 0.55, 0.402), Vector3(0.05, 0.2, 0.004), Color(0.16, 0.45, 0.3), false, false)
	k.box(&"in_solid", Vector3(0.0, 0.55, 0.402), Vector3(0.2, 0.05, 0.004), Color(0.16, 0.45, 0.3), false, false)
	k.collide(Vector3(0.0, 0.95, 0.2), Vector3(0.9, 1.9, 0.4))


## Folding screen between beds, along X. Options: w.
static func folding_screen(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.8))
	var n: int = 3
	for q: int in n:
		var x: float = -w * 0.5 + (float(q) + 0.5) * w / float(n)
		var b: Basis = Basis(Vector3.UP, 0.25 if q % 2 == 0 else -0.25)
		k.box_xf(&"in_fabric", Transform3D(b, Vector3(x, 1.0, 0.0)), Vector3(w / float(n), 1.5, 0.02), Color(0.62, 0.7, 0.68))
		k.box_xf(&"in_metal", Transform3D(b, Vector3(x, 1.76, 0.0)), Vector3(w / float(n), 0.03, 0.03), STEEL)
	k.collide(Vector3(0.0, 0.9, 0.0), Vector3(w, 1.8, 0.2))


## Speaker's stand. The speaker is at -Z.
static func lectern(k: InteriorKit, o: Dictionary) -> void:
	k.contact(Vector3.ZERO, Vector2(0.6, 0.45))
	k.box(&"in_wood", Vector3(0.0, 0.55, 0.0), Vector3(0.6, 1.1, 0.42), o.get("color", WOOD_DARK), true)
	k.box_xf(&"in_wood", Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0.0, 1.14, -0.02)), Vector3(0.66, 0.04, 0.5), WOOD)
	k.box(&"in_metal", Vector3(0.0, 0.7, 0.215), Vector3(0.26, 0.3, 0.012), Color(0.7, 0.72, 0.75))
	k.rod(&"in_metal", Vector3(0.1, 1.15, -0.05), Vector3(0.06, 1.42, -0.12), 0.008, BLACK, 4)


## A door that leads nowhere we can go (flats, cupboards): frame, leaf, handle. Options: w, h, color, steel, text (tr
## key on a plate), number (0 = none).
static func closed_door(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.SHELL
	var w: float = float(o.get("w", 0.92))
	var h: float = float(o.get("h", 2.08))
	var steel: bool = bool(o.get("steel", false))
	var c: Color = o.get("color", Color(0.5, 0.52, 0.53) if steel else Color(0.36, 0.22, 0.13))
	var key: StringName = &"in_metal" if steel else &"in_wood"
	for sx: float in [-1.0, 1.0]:
		k.box(key, Vector3(sx * (w * 0.5 + 0.05), h * 0.5, 0.035), Vector3(0.1, h + 0.1, 0.07), c * 0.75)
	k.box(key, Vector3(0.0, h + 0.05, 0.035), Vector3(w + 0.2, 0.1, 0.07), c * 0.75)
	k.box(key, Vector3(0.0, h * 0.5, 0.02), Vector3(w, h, 0.03), c)
	if steel:
		k.box(&"in_solid", Vector3(0.0, h * 0.5, 0.037), Vector3(0.012, h, 0.004), Color(0.08, 0.08, 0.08), false, false)
	else:
		for sy: float in [0.3, 0.72]:
			for sx2: float in [-0.23, 0.23]:
				k.box(key, Vector3(sx2 * w, h * sy, 0.04), Vector3(w * 0.34, h * 0.3, 0.016), c * 1.12)
		k.ball(&"in_metal", Vector3(w * 0.4, 1.02, 0.07), Vector3(0.03, 0.03, 0.03), Color(0.65, 0.52, 0.25), 4, 7)
	if o.has("text"):
		k.box(&"in_solid", Vector3(0.0, 1.52, 0.045), Vector3(0.5, 0.17, 0.01), Color(0.86, 0.84, 0.76))
		k.label(str(o["text"]), Vector3(0.0, 1.52, 0.053), 0.0, {"size": 0.06, "color": Color(0.12, 0.12, 0.13)})


## Block of letter boxes on a wall. Options: nx, ny, y (lower edge).
static func mail_boxes(k: InteriorKit, o: Dictionary) -> void:
	var nx: int = int(o.get("nx", 5))
	var ny: int = int(o.get("ny", 3))
	var y0: float = float(o.get("y", 0.95))
	var c: Color = Color(0.55, 0.5, 0.4)
	k.box(&"in_metal", Vector3(0.0, y0 + 0.11 * float(ny), 0.07), Vector3(0.24 * float(nx) + 0.05, 0.22 * float(ny) + 0.05, 0.14), c * 0.7)
	for x: int in nx:
		for y: int in ny:
			var p: Vector3 = Vector3((float(x) - float(nx - 1) * 0.5) * 0.24, y0 + 0.11 + 0.22 * float(y), 0.145)
			k.box(&"in_metal", p, Vector3(0.22, 0.2, 0.012), c)
			k.box(&"in_solid", p + Vector3(0.0, 0.05, 0.008), Vector3(0.13, 0.014, 0.003), Color(0.06, 0.06, 0.06), false, false)
			k.box(&"in_solid", p + Vector3(0.0, -0.03, 0.008), Vector3(0.09, 0.03, 0.003), Color(0.85, 0.83, 0.75), false, false)
	if k.rng.randf() < 0.8:
		k.box(&"in_solid", Vector3(0.12, y0 + 0.24 + 0.05, 0.17), Vector3(0.12, 0.012, 0.08), Color(0.88, 0.87, 0.8))


## Old globe on a wooden stand, centred.
static func globe(k: InteriorKit, _o: Dictionary) -> void:
	k.contact(Vector3.ZERO, Vector2(0.5, 0.5))
	for q: int in 3:
		var a: float = TAU * float(q) / 3.0
		k.rod(&"in_wood", Vector3(cos(a) * 0.28, 0.0, sin(a) * 0.28), Vector3(cos(a) * 0.1, 0.62, sin(a) * 0.1), 0.022, WOOD_DARK, 6)
	k.cyl(&"in_wood", Vector3(0.0, 0.6, 0.0), 0.14, 0.05, WOOD_DARK, 12)
	k.ball(&"in_gloss", Vector3(0.0, 0.92, 0.0), Vector3(0.25, 0.25, 0.25), Color(0.36, 0.47, 0.5), 8, 14)
	k.cyl(&"in_metal", Vector3(0.0, 0.915, 0.0), 0.285, 0.02, Color(0.68, 0.55, 0.28), 18)
	k.collide(Vector3(0.0, 0.55, 0.0), Vector3(0.5, 1.1, 0.5))

class_name KitOutdoor
extends RefCounted
## Pieces for the outside of buildings, yards and roofs for InteriorKit.put(). Wall pieces have their back edge at
## the origin and face +Z; free-standing ones are centred. Call kit.enter_outside(y) first.

const STEEL: Color = Color(0.5, 0.52, 0.53)
const DARK: Color = Color(0.15, 0.16, 0.17)
const BLACK: Color = Color(0.05, 0.05, 0.055)
const LEAVES: Color = Color(0.17, 0.27, 0.12)
static var ZERO_UV: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
const BARK: Color = Color(0.24, 0.18, 0.13)


# --- On the facade -----------------------------------------------------------------------------------------------

## A brick pier on a facade. Options: h, w, d, key (material; default: the kit's facade).
static func pilaster(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.OUTER
	var h: float = float(o.get("h", 5.0))
	var w: float = float(o.get("w", 0.6))
	var d: float = float(o.get("d", 0.16))
	var key: StringName = o.get("key", k.facade)
	k.box(key, Vector3(0.0, h * 0.5, d * 0.5), Vector3(w, h, d), Color(0.0, 0.0, 0.0, 0.0) if String(key).begins_with("facade") else Color.WHITE)
	k.group = InteriorKit.Group.DETAIL
	k.box(k.trim, Vector3(0.0, 0.25, d * 0.5 + 0.02), Vector3(w + 0.1, 0.5, d + 0.06))
	k.box(k.trim, Vector3(0.0, h - 0.12, d * 0.5 + 0.02), Vector3(w + 0.1, 0.2, d + 0.06))


## Rain pipe down a wall. Options: h, color.
static func downpipe(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.DETAIL
	var h: float = float(o.get("h", 5.0))
	var c: Color = o.get("color", Color(0.3, 0.31, 0.3))
	k.cyl(&"in_metal", Vector3(0.0, 0.25, 0.1), 0.055, h - 0.25, c, 7)
	k.rod(&"in_metal", Vector3(0.0, 0.27, 0.1), Vector3(0.0, 0.1, 0.3), 0.055, c, 7)
	k.box(&"in_metal", Vector3(0.0, h, 0.12), Vector3(0.24, 0.2, 0.2), c)
	for q: int in maxi(2, int(h / 1.8)):
		k.box(&"in_metal", Vector3(0.0, 0.8 + 1.8 * float(q), 0.06), Vector3(0.17, 0.05, 0.12), c * 0.8)


## Lamp on an arm over a door; glows at night. Options: up (height).
static func yard_lamp(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.DETAIL
	var y: float = float(o.get("h", 2.9))
	k.box(&"metal_dark", Vector3(0.0, y, 0.03), Vector3(0.14, 0.2, 0.06))
	k.rod(&"metal_dark", Vector3(0.0, y + 0.04, 0.04), Vector3(0.0, y + 0.18, 0.42), 0.018)
	k.cyl(&"metal_dark", Vector3(0.0, y + 0.04, 0.44), 0.2, 0.13, Color.WHITE, 12, 0.05)
	k.ball(&"lamp_glow", Vector3(0.0, y + 0.04, 0.44), Vector3(0.1, 0.08, 0.1), Color.WHITE, 4, 8)


## Old air conditioner on brackets. Options: up is given to put_wall().
static func ac_unit(k: InteriorKit, _o: Dictionary) -> void:
	k.group = InteriorKit.Group.DETAIL
	k.box(&"in_metal", Vector3(0.0, 0.3, 0.26), Vector3(0.82, 0.56, 0.36), Color(0.66, 0.65, 0.6))
	k.box(&"in_metal", Vector3(0.0, -0.02, 0.22), Vector3(0.7, 0.04, 0.44), Color(0.25, 0.22, 0.2))
	k.cyl(&"in_solid", Vector3(-0.14, 0.3, 0.441), 0.22, 0.006, Color(0.12, 0.12, 0.12), 14, 0.22, Basis(Vector3.RIGHT, PI * 0.5))
	for q: int in 5:
		k.box(&"in_metal", Vector3(-0.14, 0.12 + 0.09 * float(q), 0.452), Vector3(0.42, 0.012, 0.01), Color(0.5, 0.5, 0.47), false, false)
	k.rod(&"in_metal", Vector3(0.3, 0.0, 0.1), Vector3(0.3, -0.8, 0.05), 0.02, Color(0.6, 0.6, 0.58))


## Electricity box and conduit on an outside wall.
static func meter_box(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.DETAIL
	k.box(&"in_metal", Vector3(0.0, 1.35, 0.09), Vector3(0.5, 0.7, 0.18), o.get("color", Color(0.42, 0.45, 0.43)))
	k.box(&"in_metal", Vector3(0.0, 1.35, 0.185), Vector3(0.44, 0.64, 0.012), Color(0.48, 0.51, 0.49))
	k.box(&"in_solid", Vector3(0.0, 1.5, 0.194), Vector3(0.12, 0.12, 0.004), Color(0.75, 0.62, 0.12), false, false)
	k.rod(&"in_metal", Vector3(0.12, 1.7, 0.05), Vector3(0.12, 3.6, 0.05), 0.022, STEEL)
	k.rod(&"in_metal", Vector3(-0.12, 0.0, 0.05), Vector3(-0.12, 1.0, 0.05), 0.022, STEEL)


## Spray paint without letters: bubbles, arrows and drips. Options: w, h, seed, color.
static func graffiti(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.SMALL
	var w: float = float(o.get("w", 2.4))
	var h: float = float(o.get("h", 1.2))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(o.get("seed", 7))
	var tones: Array[Color] = [Color(0.6, 0.16, 0.12), Color(0.14, 0.32, 0.5), Color(0.72, 0.55, 0.12), Color(0.16, 0.42, 0.24), Color(0.4, 0.2, 0.46)]
	var c: Color = o.get("color", tones[rng.randi_range(0, tones.size() - 1)])
	var n: int = maxi(3, int(w / 0.7))
	var s: float = w / float(n)
	for q: int in n:
		var px: float = -w * 0.5 + s * (float(q) + 0.5)
		var hh: float = h * rng.randf_range(0.78, 1.0)
		var cy: float = 0.6 + hh * 0.5 + rng.randf_range(-0.05, 0.1)
		var z: float = 0.012 + 0.004 * float(q)
		var stroke: PackedVector2Array = PackedVector2Array()
		match rng.randi_range(0, 4):
			0:
				for e: int in 9:
					var a: float = -0.4 + 5.4 * float(e) / 8.0
					stroke.append(Vector2(px + cos(a) * s * 0.5, cy + sin(a) * hh * 0.5))
			1:
				for e: int in 11:
					var t: float = float(e) / 10.0
					stroke.append(Vector2(px + sin(t * 7.0) * s * 0.42, cy + hh * (0.5 - t)))
			2:
				stroke = PackedVector2Array([Vector2(px - s * 0.5, cy - hh * 0.35), Vector2(px + s * 0.4, cy + hh * 0.35), Vector2(px + s * 0.05, cy + hh * 0.42), Vector2(px + s * 0.4, cy + hh * 0.35), Vector2(px + s * 0.42, cy - hh * 0.02)])
			3:
				for e: int in 6:
					var a2: float = PI * 0.5 + TAU * 2.0 * float(e) / 5.0
					stroke.append(Vector2(px + cos(a2) * s * 0.55, cy + sin(a2) * hh * 0.5))
			_:
				for e: int in 12:
					var a3: float = float(e) * 0.95
					var r: float = 0.08 + 0.038 * float(e)
					stroke.append(Vector2(px + cos(a3) * r * s, cy + sin(a3) * r * hh))
		for e2: int in stroke.size() - 1:
			_stroke(k, stroke[e2], stroke[e2 + 1], 0.17, z, BLACK)
		for e3: int in stroke.size() - 1:
			_stroke(k, stroke[e3], stroke[e3 + 1], 0.1, z + 0.002, c.lightened(0.14 * float(q % 2)))
		if q % 2 == 0:
			_stroke(k, Vector2(px, cy - hh * 0.4), Vector2(px, cy - hh * 0.4 - rng.randf_range(0.15, 0.4)), 0.025, z, c)


static func _stroke(k: InteriorKit, a: Vector2, b: Vector2, t: float, z: float, c: Color) -> void:
	var d: Vector2 = (b - a).normalized() * t * 0.5
	var s: Vector2 = Vector2(-d.y, d.x)
	var p: Vector2 = a - d
	var q: Vector2 = b + d
	k.quad(&"in_solid", Vector3(p.x - s.x, p.y - s.y, z), Vector3(q.x - s.x, q.y - s.y, z), Vector3(q.x + s.x, q.y + s.y, z), Vector3(p.x + s.x, p.y + s.y, z), Vector3.BACK, c)


## Striped awning over a shop front. Options: w, d, y (height of its back edge), key (awning_red/green/blue/brown).
static func awning(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.OUTER
	var w: float = float(o.get("w", 4.0))
	var d: float = float(o.get("d", 1.3))
	var y: float = float(o.get("y", 3.1))
	var key: StringName = o.get("key", &"awning_green")
	var x: float = w * 0.5
	var im: InteriorMesh = k.mesh_of(k.group)
	var f: Transform3D = k.frame
	var a: Array[Vector3] = [Vector3(-x, y - 0.55, d), Vector3(x, y - 0.55, d), Vector3(x, y, 0.02), Vector3(-x, y, 0.02)]
	im.add_quad(key, f * a[0], f * a[1], f * a[2], f * a[3], f.basis * Vector3(0.0, 0.9, 0.42).normalized(),
			PackedVector2Array([Vector2(0.0, 1.0), Vector2(w, 1.0), Vector2(w, 0.0), Vector2.ZERO]), ZERO_UV, Color.WHITE)
	im.add_quad(key, f * (a[0] - Vector3(0.0, 0.22, 0.0)), f * (a[1] - Vector3(0.0, 0.22, 0.0)), f * a[1], f * a[0], f.basis * Vector3.BACK,
			PackedVector2Array([Vector2(0.0, 1.0), Vector2(w, 1.0), Vector2(w, 0.8), Vector2(0.0, 0.8)]), ZERO_UV, Color.WHITE)
	im.add_quad(&"metal_dark", f * a[3], f * a[2], f * a[1], f * a[0], f.basis * Vector3(0.0, -0.9, -0.42).normalized(),
			ZERO_UV, ZERO_UV, Color.WHITE)
	k.group = InteriorKit.Group.DETAIL
	for sx: float in [-x, x]:
		k.rod(&"metal_dark", Vector3(sx, y - 0.6, 0.0), Vector3(sx, y - 0.55, d), 0.018)


## Flat canopy over an entrance on two rods or posts. Options: w, d, y, posts, key.
static func canopy(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.OUTER
	var w: float = float(o.get("w", 3.0))
	var d: float = float(o.get("d", 1.6))
	var y: float = float(o.get("y", 3.0))
	var key: StringName = o.get("key", k.trim)
	k.box(key, Vector3(0.0, y, d * 0.5), Vector3(w, 0.18, d))
	k.box(&"metal_dark", Vector3(0.0, y + 0.02, d + 0.02), Vector3(w + 0.06, 0.26, 0.05))
	k.box(&"lamp_glow", Vector3(0.0, y - 0.1, d * 0.5), Vector3(0.5, 0.03, 0.16), Color.WHITE, false, false)
	k.group = InteriorKit.Group.DETAIL
	for sx: float in [-w * 0.5 + 0.15, w * 0.5 - 0.15]:
		if bool(o.get("posts", false)):
			k.cyl(&"metal_dark", Vector3(sx, 0.0, d - 0.15), 0.05, y - 0.08, Color.WHITE, 8)
			k.collide(Vector3(sx, y * 0.5, d - 0.15), Vector3(0.12, y, 0.12))
		else:
			k.rod(&"metal_dark", Vector3(sx, y + 0.1, d - 0.2), Vector3(sx, y + 0.95, 0.02), 0.02)


# --- Yard and street ---------------------------------------------------------------------------------------------

## Street tree, centred. Options: h, r (crown radius), bed (a square of earth with a grate).
static func tree(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.OUTER
	var h: float = float(o.get("h", 6.0)) * k.rng.randf_range(0.92, 1.08)
	var r: float = float(o.get("r", 1.7))
	k.cyl(&"in_solid", Vector3.ZERO, 0.17, h * 0.55, BARK, 7, 0.1)
	for q: int in 4:
		var a: float = TAU * float(q) / 4.0 + k.rng.randf() * 0.8
		k.rod(&"in_solid", Vector3(0.0, h * (0.4 + 0.04 * float(q)), 0.0), Vector3(cos(a) * r * 0.55, h * (0.64 + 0.04 * float(q)), sin(a) * r * 0.55), 0.05, BARK, 5)
	for q2: int in 9:
		var a2: float = TAU * float(q2) / 8.0
		var rr: float = r * (0.62 if q2 < 8 else 0.0)
		var y: float = h * (0.72 + 0.1 * sin(float(q2) * 2.3)) if q2 < 8 else h * 0.88
		var s: float = r * k.rng.randf_range(0.5, 0.66)
		k.ball(&"in_fabric", Vector3(cos(a2) * rr, y, sin(a2) * rr), Vector3(s, s * 0.8, s), LEAVES * k.rng.randf_range(0.82, 1.2), 4, 7)
	k.collide(Vector3(0.0, 1.5, 0.0), Vector3(0.34, 3.0, 0.34))
	if bool(o.get("bed", true)):
		k.box(&"in_earth", Vector3(0.0, 0.005, 0.0), Vector3(1.3, 0.012, 1.3))
		for sx: float in [-0.68, 0.68]:
			k.box(&"curb", Vector3(sx, 0.05, 0.0), Vector3(0.08, 0.12, 1.44))
			k.box(&"curb", Vector3(0.0, 0.05, sx), Vector3(1.44, 0.12, 0.08))


## Low hedge or bushes in a bed. Options: w, d, h.
static func hedge(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.FURNITURE
	var w: float = float(o.get("w", 2.0))
	var d: float = float(o.get("d", 0.7))
	var h: float = float(o.get("h", 0.8))
	var n: int = maxi(2, int(w / 0.45))
	for q: int in n:
		var x: float = -w * 0.5 + w * (float(q) + 0.5) / float(n)
		k.ball(&"in_fabric", Vector3(x, h * 0.45, k.rng.randf_range(-0.06, 0.06)), Vector3(0.36, h * 0.55 * k.rng.randf_range(0.85, 1.1), d * 0.5), LEAVES * k.rng.randf_range(0.8, 1.15), 4, 7)
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d * 0.8))


## White lines of parking places side by side along x, noses toward -Z. Options: n, w, d, numbers no.
static func parking(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.DETAIL
	var n: int = int(o.get("n", 3))
	var w: float = float(o.get("w", 2.7))
	var d: float = float(o.get("d", 5.2))
	var x0: float = -w * float(n) * 0.5
	for q: int in n + 1:
		k.box(&"paint_white", Vector3(x0 + w * float(q), 0.012, 0.0), Vector3(0.1, 0.012, d), Color.WHITE, false, false)
	if bool(o.get("stops", true)):
		for q2: int in n:
			k.box(&"in_concrete", Vector3(x0 + w * (float(q2) + 0.5), 0.07, -d * 0.5 + 0.35), Vector3(1.7, 0.13, 0.16), Color.WHITE, false)


## Washing line with men's shirts and trousers between two posts. Options: w, posts.
static func clothes_line(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 4.0))
	if bool(o.get("posts", true)):
		for sx: float in [-w * 0.5, w * 0.5]:
			k.cyl(&"in_metal", Vector3(sx, 0.0, 0.0), 0.04, 2.1, STEEL, 7)
			k.box(&"in_metal", Vector3(sx, 2.05, 0.0), Vector3(0.05, 0.05, 0.9), STEEL)
	k.rod(&"in_solid", Vector3(-w * 0.5, 2.04, 0.0), Vector3(w * 0.5, 2.0, 0.0), 0.008, Color(0.8, 0.8, 0.78), 4)
	var tones: Array[Color] = [Color(0.82, 0.83, 0.82), Color(0.3, 0.4, 0.55), Color(0.86, 0.86, 0.84), Color(0.16, 0.17, 0.2), Color(0.5, 0.56, 0.62)]
	var n: int = int(w / 0.75)
	for q: int in n:
		var x: float = -w * 0.5 + 0.5 + 0.72 * float(q)
		var c: Color = tones[q % tones.size()]
		if q % 5 == 3:
			for sx2: float in [-0.1, 0.1]:
				k.box(&"in_fabric", Vector3(x + sx2, 1.5, 0.0), Vector3(0.17, 0.95, 0.03), c)
			k.box(&"in_fabric", Vector3(x, 1.95, 0.0), Vector3(0.38, 0.14, 0.035), c)
		else:
			k.box(&"in_fabric", Vector3(x, 1.68, 0.0), Vector3(0.42, 0.64, 0.03), c)
			for sx3: float in [-1.0, 1.0]:
				k.box_xf(&"in_fabric", Transform3D(Basis(Vector3.BACK, sx3 * 0.35), Vector3(x + sx3 * 0.27, 1.72, 0.0)), Vector3(0.14, 0.5, 0.028), c * 0.95)


## Bicycle leaning on its stand, centred, front toward +X. Options: color.
static func bicycle(k: InteriorKit, o: Dictionary) -> void:
	var c: Color = o.get("color", Color(0.5, 0.13, 0.1))
	for sx: float in [-0.52, 0.52]:
		for q: int in 14:
			var a: float = TAU * float(q) / 14.0
			var b: float = TAU * float(q + 1) / 14.0
			k.rod(&"in_solid", Vector3(sx + cos(a) * 0.32, 0.34 + sin(a) * 0.32, 0.0), Vector3(sx + cos(b) * 0.32, 0.34 + sin(b) * 0.32, 0.0), 0.02, BLACK, 4)
		for q2: int in 4:
			var a2: float = PI * float(q2) / 4.0
			k.rod(&"in_metal", Vector3(sx + cos(a2) * 0.3, 0.34 + sin(a2) * 0.3, 0.0), Vector3(sx - cos(a2) * 0.3, 0.34 - sin(a2) * 0.3, 0.0), 0.004, STEEL, 3)
	var seat: Vector3 = Vector3(-0.2, 0.82, 0.0)
	var crank: Vector3 = Vector3(-0.08, 0.32, 0.0)
	var head: Vector3 = Vector3(0.36, 0.84, 0.0)
	for l: Array in [[seat, crank], [crank, head], [seat, head], [Vector3(-0.52, 0.34, 0.0), seat], [Vector3(-0.52, 0.34, 0.0), crank], [head, Vector3(0.52, 0.34, 0.0)]]:
		k.rod(&"in_metal", l[0], l[1], 0.017, c, 5)
	k.box(&"in_solid", seat + Vector3(-0.02, 0.09, 0.0), Vector3(0.26, 0.05, 0.14), BLACK)
	k.rod(&"in_metal", head + Vector3(0.0, 0.12, -0.27), head + Vector3(0.0, 0.12, 0.27), 0.015, STEEL, 5)
	k.rod(&"in_metal", head, head + Vector3(0.0, 0.12, 0.0), 0.017, STEEL, 5)


## Brick or block garden wall along +X from its origin. Options: w, h, key, coping, gap from / to is up to you.
static func yard_wall(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.OUTER
	var w: float = float(o.get("w", 4.0))
	var h: float = float(o.get("h", 2.0))
	k.box(o.get("key", &"in_brick"), Vector3(w * 0.5, h * 0.5, 0.0), Vector3(w, h, 0.24), Color.WHITE, true)
	k.box(o.get("coping", &"trim_stone"), Vector3(w * 0.5, h + 0.05, 0.0), Vector3(w + 0.06, 0.1, 0.34))


## Fuel pump, centred, faces +Z and -Z. Options: color.
static func fuel_pump(k: InteriorKit, o: Dictionary) -> void:
	var c: Color = o.get("color", Color(0.6, 0.12, 0.08))
	k.box(&"in_concrete", Vector3(0.0, 0.08, 0.0), Vector3(1.2, 0.16, 0.8), Color.WHITE, true)
	k.box(&"in_gloss", Vector3(0.0, 0.96, 0.0), Vector3(0.82, 1.6, 0.46), c, true)
	k.box(&"in_metal", Vector3(0.0, 1.8, 0.0), Vector3(0.9, 0.12, 0.54), Color(0.8, 0.79, 0.74))
	for sz: float in [-1.0, 1.0]:
		var z: float = sz * 0.232
		k.box(&"in_solid", Vector3(0.0, 1.42, z), Vector3(0.66, 0.42, 0.012), Color(0.07, 0.08, 0.08), false, false)
		for q: int in 2:
			k.box(&"in_glow", Vector3(-0.02, 1.52 - 0.17 * float(q), z + sz * 0.008), Vector3(0.4, 0.1, 0.006), Color(0.25, 0.42, 0.22), false, false)
		k.box(&"in_metal", Vector3(0.0, 0.8, z), Vector3(0.66, 0.5, 0.012), Color(0.78, 0.77, 0.72), false, false)
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_solid", Vector3(sx * 0.45, 1.15, 0.0), Vector3(0.08, 0.26, 0.12), BLACK)
		k.rod(&"in_solid", Vector3(sx * 0.47, 1.0, 0.0), Vector3(sx * 0.56, 0.35, 0.14), 0.02, BLACK, 5)
		k.rod(&"in_solid", Vector3(sx * 0.56, 0.35, 0.14), Vector3(sx * 0.44, 0.3, 0.22), 0.02, BLACK, 5)
	k.cover(Vector3(0.0, 0.0, 0.75), Vector3.FORWARD, false)
	k.cover(Vector3(0.0, 0.0, -0.75), Vector3.BACK, false)


# --- Roofs -------------------------------------------------------------------------------------------------------

## Wooden water tank on steel legs, centred (solid legs).
static func water_tank(k: InteriorKit, _o: Dictionary) -> void:
	k.group = InteriorKit.Group.OUTER
	BuildingKit._water_tank(k.outer_mesh(), k.frame.origin)
	k.collide(Vector3(0.0, 1.0, 0.0), Vector3(2.6, 2.0, 2.6))


## Roof hut over a stair or hatch (solid), centred. Options: w, d, h, key.
static func roof_hut(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.OUTER
	var s: Vector3 = Vector3(float(o.get("w", 2.6)), float(o.get("h", 2.5)), float(o.get("d", 3.0)))
	k.box(o.get("key", &"bulkhead"), Vector3(0.0, s.y * 0.5, 0.0), s, Color.WHITE, true)
	k.box(&"roof", Vector3(0.0, s.y + 0.06, 0.0), Vector3(s.x + 0.24, 0.12, s.z + 0.24))
	k.box(&"metal_dark", Vector3(0.0, 1.0, s.z * 0.5 + 0.02), Vector3(0.95, 2.0, 0.05))


## Ventilator, duct elbow or chimney pot for flat roofs, centred. Options: kind (&"fan", &"box", &"chimney").
static func roof_vent(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.DETAIL
	match StringName(str(o.get("kind", "fan"))):
		&"box":
			k.box(&"metal_grey", Vector3(0.0, 0.5, 0.0), Vector3(1.6, 1.0, 1.1), Color.WHITE, true)
			k.box(&"metal_dark", Vector3(0.0, 0.55, 0.56), Vector3(1.3, 0.6, 0.03))
			k.box(&"metal_grey", Vector3(1.2, 0.25, 0.0), Vector3(1.2, 0.4, 0.5))
			k.cover(Vector3(0.0, 0.0, 1.0), Vector3.FORWARD, true)
			k.cover(Vector3(0.0, 0.0, -1.0), Vector3.BACK, true)
		&"chimney":
			k.box(k.facade, Vector3(0.0, 0.8, 0.0), Vector3(1.1, 1.6, 0.7), Color(0.0, 0.0, 0.0, 0.0), true)
			k.box(k.trim, Vector3(0.0, 1.64, 0.0), Vector3(1.24, 0.12, 0.84))
			for sx: float in [-0.28, 0.28]:
				k.cyl(&"in_solid", Vector3(sx, 1.7, 0.0), 0.13, 0.4, Color(0.42, 0.2, 0.13), 8)
		_:
			k.cyl(&"metal_grey", Vector3.ZERO, 0.2, 0.55, Color.WHITE, 8)
			k.ball(&"metal_grey", Vector3(0.0, 0.68, 0.0), Vector3(0.33, 0.26, 0.33), Color.WHITE, 4, 9)
			k.collide(Vector3(0.0, 0.4, 0.0), Vector3(0.5, 0.8, 0.5))


## Radio mast with stays and a red lamp, centred. Options: h.
static func antenna(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.DETAIL
	var h: float = float(o.get("h", 7.0))
	k.box(&"in_concrete", Vector3(0.0, 0.12, 0.0), Vector3(0.7, 0.24, 0.7), Color.WHITE, true)
	var legs: Array[Vector3] = [Vector3(0.16, 0.0, 0.1), Vector3(-0.16, 0.0, 0.1), Vector3(0.0, 0.0, -0.18)]
	var red: Color = Color(0.62, 0.16, 0.1)
	var steps: int = int(h / 0.7)
	for q: int in steps:
		var y0: float = 0.2 + h * float(q) / float(steps)
		var y1: float = 0.2 + h * float(q + 1) / float(steps)
		var c: Color = red if (q / 2) % 2 == 0 else Color(0.82, 0.82, 0.8)
		for e: int in 3:
			k.rod(&"in_metal", legs[e] + Vector3(0.0, y0, 0.0), legs[e] + Vector3(0.0, y1, 0.0), 0.02, c, 4)
			k.rod(&"in_metal", legs[e] + Vector3(0.0, y0, 0.0), legs[(e + 1) % 3] + Vector3(0.0, y1, 0.0), 0.01, c, 3)
	k.rod(&"in_metal", Vector3(0.0, h, 0.0), Vector3(0.0, h + 1.8, 0.0), 0.012, STEEL, 4)
	for q2: int in 3:
		k.rod(&"in_metal", Vector3(-0.5, h - 0.5 - 0.5 * float(q2), 0.0), Vector3(0.5, h - 0.5 - 0.5 * float(q2), 0.0), 0.01, STEEL, 4)
	k.ball(&"in_glow", Vector3(0.0, h + 0.3, 0.0), Vector3(0.08, 0.1, 0.08), Color(0.8, 0.08, 0.05), 4, 6)
	for a: float in [0.4, 2.5, 4.6]:
		k.rod(&"wire", Vector3(0.0, h * 0.75, 0.0), Vector3(cos(a) * h * 0.32, 0.0, sin(a) * h * 0.32), 0.008, Color.WHITE, 3)


## Dish aerial on a pole (on a wall or roof), turned toward +Z.
static func dish(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.DETAIL
	var r: float = float(o.get("r", 0.4))
	k.rod(&"in_metal", Vector3.ZERO, Vector3(0.0, 0.9, 0.0), 0.025, STEEL, 6)
	k.ball(&"in_metal", Vector3(0.0, 1.05, 0.12), Vector3(r, r, 0.12), Color(0.72, 0.72, 0.7), 4, 12)
	k.rod(&"in_metal", Vector3(0.0, 0.8, 0.15), Vector3(0.0, 1.0, 0.55), 0.012, STEEL, 4)
	k.box(&"in_solid", Vector3(0.0, 1.02, 0.57), Vector3(0.08, 0.08, 0.1), DARK)


## A shop on the ground floor nobody enters: pillars, a lowered or lit front, sign band. Options: w, h, sign (tr
## key), open (true = lit glass, false = shutter down), bg (sign colour), awning (key, &"" = none).
static func shop_front(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 6.0))
	var h: float = float(o.get("h", 4.0))
	k.group = InteriorKit.Group.DETAIL
	for sx: float in [-w * 0.5 + 0.16, w * 0.5 - 0.16]:
		k.box(k.trim, Vector3(sx, h * 0.5, 0.06), Vector3(0.32, h, 0.12))
	k.box(k.trim, Vector3(0.0, 0.22, 0.05), Vector3(w - 0.6, 0.44, 0.1))
	k.box(&"sign_board", Vector3(0.0, h - 0.42, 0.09), Vector3(w - 0.1, 0.74, 0.18), Color.WHITE, false, false)
	var gw: float = w - 0.7
	var top: float = h - 0.85
	if bool(o.get("open", false)):
		k.box(&"shop_glass_lit", Vector3(-0.55, (0.44 + top) * 0.5, 0.03), Vector3(gw - 1.1, top - 0.44, 0.04))
		k.box(&"shop_glass_dark", Vector3(gw * 0.5 - 0.5, 1.2, 0.02), Vector3(0.96, 2.3, 0.03))
		k.box(&"metal_dark", Vector3(gw * 0.5 - 1.05, top * 0.5, 0.05), Vector3(0.08, top, 0.08))
	else:
		k.box(&"shutter", Vector3(0.0, (0.1 + top) * 0.5, 0.03), Vector3(gw, top - 0.1, 0.05))
		k.box(&"metal_dark", Vector3(0.0, top + 0.05, 0.12), Vector3(gw + 0.1, 0.24, 0.2))
	if o.has("sign"):
		k.sign_board(str(o["sign"]), Vector2(minf(w - 0.8, 5.0), 0.56), Vector3(0.0, h - 0.42, 0.19), 0.0, {"bg": o.get("bg", Color(0.1, 0.16, 0.28)), "night": 0.9 if bool(o.get("open", false)) else 0.15})
	if StringName(str(o.get("awning", ""))) != &"":
		awning(k, {"w": w - 0.4, "d": 1.2, "y": h - 0.82, "key": StringName(str(o["awning"]))})


## Dark tyre marks along points on the ground. Options: points (PackedVector3Array, piece frame), track (m).
static func tyre_tracks(k: InteriorKit, o: Dictionary) -> void:
	k.group = InteriorKit.Group.FURNITURE
	var pts: PackedVector3Array = o.get("points", PackedVector3Array())
	var half: float = float(o.get("track", 1.5)) * 0.5
	if pts.size() < 2:
		return
	var curve: Curve3D = Curve3D.new()
	for q: int in pts.size():
		var tangent: Vector3 = (pts[mini(q + 1, pts.size() - 1)] - pts[maxi(q - 1, 0)]) * 0.18
		curve.add_point(pts[q], -tangent, tangent)
	var length: float = curve.get_baked_length()
	var steps: int = maxi(1, int(length / 0.7))
	var im: InteriorMesh = k.mesh_of(k.group)
	var uvs: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.5), Vector2(0.0, 0.5), Vector2(1.0, 0.5), Vector2(1.0, 0.5)])
	for q2: int in steps:
		var a: Vector3 = curve.sample_baked(length * float(q2) / float(steps), true)
		var b: Vector3 = curve.sample_baked(length * float(q2 + 1) / float(steps), true)
		var before: Vector3 = curve.sample_baked(maxf(0.0, length * (float(q2) - 0.5) / float(steps)), true)
		var after: Vector3 = curve.sample_baked(minf(length, length * (float(q2) + 1.5) / float(steps)), true)
		var s0: Vector3 = Vector3.UP.cross((b - before).normalized())
		var s1: Vector3 = Vector3.UP.cross((after - a).normalized())
		for sx: float in [-half, half]:
			var up: Vector3 = Vector3(0.0, 0.014, 0.0)
			im.add_quad(&"in_contact", k.frame * (a + s0 * (sx - 0.12) + up), k.frame * (b + s1 * (sx - 0.12) + up), k.frame * (b + s1 * (sx + 0.12) + up),
					k.frame * (a + s0 * (sx + 0.12) + up), Vector3.UP, uvs, uvs, Color(1.0, 1.0, 1.0, 1.4))


## Flag pole with the police flag of the city (blue, silver band). Options: h.
static func flag_pole(k: InteriorKit, o: Dictionary) -> void:
	var h: float = float(o.get("h", 8.0))
	k.group = InteriorKit.Group.DETAIL
	k.cyl(&"trim_stone", Vector3.ZERO, 0.4, 0.3, Color.WHITE, 12, 0.34)
	k.cyl(&"metal_grey", Vector3(0.0, 0.3, 0.0), 0.06, h - 0.3, Color.WHITE, 8, 0.035)
	k.ball(&"metal_grey", Vector3(0.0, h + 0.05, 0.0), Vector3(0.09, 0.09, 0.09), Color.WHITE, 5, 8)
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(0.16, h, 0.16))
	for q: int in 8:
		var x: float = 0.12 + 0.26 * float(q)
		var z: float = sin(float(q) * 0.9) * 0.09
		var dip: float = 0.02 * float(q)
		k.box(&"in_fabric", Vector3(x, h - 0.75 - dip, z), Vector3(0.27, 1.2, 0.02), Color(0.1, 0.17, 0.38) if q % 2 == 0 else Color(0.085, 0.15, 0.34), false, false)
		k.box(&"in_fabric", Vector3(x, h - 0.75 - dip, z), Vector3(0.272, 0.26, 0.024), Color(0.75, 0.77, 0.8), false, false)

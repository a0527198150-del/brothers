class_name KitPolice
extends RefCounted
## Catalog of police rooms for InteriorKit.put() (KitFurniture explains the conventions): shooting range, laboratory,
## drones, cells, the wall of commanders, glass cases and the big map table of the war room.

const BLACK: Color = Color(0.05, 0.05, 0.055)
## The map table shows this part of the world (x, z in metres) on a table of TABLE_SIZE metres.
const MAP_WORLD: Rect2 = Rect2(-100.0, 0.0, 3600.0, 2960.0)
const TABLE_SIZE: Vector2 = Vector2(4.5, 3.7)
const TABLE_H: float = 0.86
## Tint of the districts on the table, CityPlan order.
const DISTRICT_COLORS: Array[Color] = [Color(0.55, 0.3, 0.24), Color(0.6, 0.47, 0.26), Color(0.42, 0.42, 0.45), Color(0.3, 0.42, 0.5),
		Color(0.52, 0.54, 0.58), Color(0.36, 0.5, 0.3), Color(0.46, 0.43, 0.32)]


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
	k.put(&"stool", Vector3(-w * 0.28, 0.0, 0.85))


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


## Cells side by side along X behind bars at z = 0, the cells toward -Z. Options: n, w (one cell), d, h, beds (bunks
## per cell: 1, 2 or 4).
static func cell_row(k: InteriorKit, o: Dictionary) -> void:
	var n: int = int(o.get("n", 3))
	var w: float = float(o.get("w", 2.6))
	var d: float = float(o.get("d", 3.6))
	var h: float = float(o.get("h", 2.6))
	var len_x: float = w * float(n)
	var dark: Color = Color(0.2, 0.21, 0.22)
	for q: int in int(len_x / 0.15):
		k.box(&"in_metal", Vector3(-len_x * 0.5 + 0.08 + 0.15 * float(q), h * 0.5, 0.0), Vector3(0.035, h, 0.035), dark, false, false)
	for y: float in [0.1, 1.1, h]:
		k.box(&"in_metal", Vector3(0.0, y, 0.0), Vector3(len_x, 0.05, 0.06), dark, false, false)
	k.collide(Vector3(0.0, h * 0.5, 0.0), Vector3(len_x, h, 0.1), true)
	for c: int in n:
		var x: float = -len_x * 0.5 + w * (float(c) + 0.5)
		if c > 0:
			k.box(&"in_plaster_grey", Vector3(x - w * 0.5, h * 0.5, -d * 0.5), Vector3(0.14, h, d), Color.WHITE, true)
		var beds: int = int(o.get("beds", 1))
		for b: int in beds:
			var bx: float = x + (w * 0.5 - 0.5) * (-1.0 if b < 2 else 1.0)
			var y2: float = 0.45 if b % 2 == 0 else 1.5
			k.box(&"in_metal", Vector3(bx, y2, -d + 1.05), Vector3(0.78, 0.07, 2.0), Color(0.42, 0.44, 0.46), true)
			k.box(&"in_fabric", Vector3(bx, y2 + 0.08, -d + 1.05), Vector3(0.7, 0.09, 1.9), Color(0.3, 0.36, 0.44))
		k.box(&"in_metal", Vector3(x + w * 0.25, 1.05, 0.05), Vector3(0.12, 0.2, 0.07), Color(0.5, 0.5, 0.51))
		k.cyl(&"in_gloss", Vector3(x, 0.0, -d + 0.3), 0.2, 0.42, Color(0.72, 0.73, 0.72), 10)


## A wall of framed portraits with a brass band under them. Options: n, rows, w (whole width), y (middle).
static func photo_wall(k: InteriorKit, o: Dictionary) -> void:
	var n: int = int(o.get("n", 6))
	var rows: int = int(o.get("rows", 1))
	var w: float = float(o.get("w", 6.0))
	var y: float = float(o.get("y", 1.85))
	var skip: int = int(o.get("skip", -1))
	for r: int in rows:
		for c: int in n:
			if r * n + c == skip:
				continue
			var before: Transform3D = k.frame
			k.frame = before * Transform3D(Basis.IDENTITY, Vector3(-w * 0.5 + w * (float(c) + 0.5) / float(n), 0.0, 0.0))
			KitFurniture.portrait(k, {"w": 0.5, "y": y + (float(rows - 1) * 0.5 - float(r)) * 0.95, "tone": [Color(0.6, 0.55, 0.44), Color(0.5, 0.5, 0.46), Color(0.42, 0.46, 0.5)][(c + r) % 3]})
			k.frame = before
	k.box(&"in_metal", Vector3(0.0, y - float(rows) * 0.48 - 0.2, 0.02), Vector3(w, 0.05, 0.02), Color(0.72, 0.6, 0.3), false, false)


## Glass case on a plinth with things of a solved case inside. Options: w, d, h, item (&"mask", &"files", &"key",
## &"chess", &"money").
static func glass_case(k: InteriorKit, o: Dictionary) -> void:
	var w: float = float(o.get("w", 1.1))
	var d: float = float(o.get("d", 1.1))
	k.contact(Vector3.ZERO, Vector2(w, d))
	k.box(&"in_wood", Vector3(0.0, 0.45, 0.0), Vector3(w, 0.9, d), Color(0.24, 0.13, 0.07))
	k.box(&"in_fabric", Vector3(0.0, 0.905, 0.0), Vector3(w - 0.1, 0.02, d - 0.1), Color(0.1, 0.13, 0.24), false, false)
	k.collide(Vector3(0.0, 0.85, 0.0), Vector3(w, 1.7, d))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(&"in_metal", Vector3(sx * (w * 0.5 - 0.015), 1.3, sz * (d * 0.5 - 0.015)), Vector3(0.03, 0.8, 0.03), Color(0.7, 0.58, 0.3))
	k.box(&"in_metal", Vector3(0.0, 1.71, 0.0), Vector3(w, 0.03, d), Color(0.7, 0.58, 0.3), false, false)
	for side: int in 4:
		var b: Basis = Basis(Vector3.UP, PI * 0.5 * float(side))
		var half: float = (d if side % 2 == 0 else w) * 0.5 - 0.01
		var wide: float = (w if side % 2 == 0 else d) * 0.5
		k.quad(&"in_glass_clear", b * Vector3(-wide, 0.92, half), b * Vector3(wide, 0.92, half), b * Vector3(wide, 1.7, half), b * Vector3(-wide, 1.7, half), b * Vector3.BACK)
	k.group = InteriorKit.Group.SMALL
	match o.get("item", &"files") as StringName:
		&"money":
			for q: int in 12:
				k.box(&"in_solid", Vector3(-0.24 + 0.16 * float(q % 4), 0.94 + 0.05 * float(q / 4), 0.0), Vector3(0.14, 0.045, 0.3), Color(0.35, 0.5, 0.36))
		&"key":
			k.cyl(&"in_metal", Vector3(0.0, 0.92, 0.0), 0.2, 0.06, Color(0.5, 0.42, 0.2), 14)
			k.ball(&"in_metal", Vector3(0.0, 1.12, 0.0), Vector3(0.12, 0.14, 0.12), Color(0.75, 0.62, 0.3), 6, 10)
		&"chess":
			for q2: int in 64:
				k.box(&"in_solid", Vector3(-0.28 + 0.08 * float(q2 % 8), 0.925, -0.28 + 0.08 * float(q2 / 8)), Vector3(0.08, 0.02, 0.08), Color(0.85, 0.8, 0.7) if (q2 + q2 / 8) % 2 == 0 else Color(0.18, 0.1, 0.06), false)
			for q3: int in 9:
				k.cyl(&"in_gloss", Vector3(-0.2 + 0.08 * float(q3 % 5), 0.935, -0.2 + 0.24 * float(q3 % 3)), 0.022, 0.09 + 0.03 * float(q3 % 3), BLACK if q3 % 2 == 0 else Color(0.85, 0.82, 0.74), 8, 0.012)
		&"mask":
			k.ball(&"in_fabric", Vector3(0.0, 1.12, 0.0), Vector3(0.15, 0.2, 0.17), Color(0.09, 0.1, 0.09), 7, 10)
			k.box(&"in_solid", Vector3(0.0, 1.15, 0.16), Vector3(0.18, 0.045, 0.03), Color(0.6, 0.5, 0.4))
		_:
			for q4: int in 5:
				k.box_xf(&"in_solid", Transform3D(Basis(Vector3.UP, 0.3 * float(q4) - 0.5), Vector3(-0.1 + 0.05 * float(q4), 0.93 + 0.012 * float(q4), 0.0)), Vector3(0.22, 0.01, 0.3), Color(0.84, 0.8, 0.66))


## Local point on the map table of a world position (y = height over the board).
static func table_point(world: Vector3) -> Vector3:
	var u: Vector2 = (Vector2(world.x, world.z) - MAP_WORLD.position) / MAP_WORLD.size
	return Vector3((u.x - 0.5) * TABLE_SIZE.x, TABLE_H, (u.y - 0.5) * TABLE_SIZE.y)


## The city in relief on a big table: sea, river, bridges, roads, blocks of houses, hills; north is -Z. Options:
## blank (true = only a paper map: the half empty war room).
static func city_table(k: InteriorKit, o: Dictionary) -> void:
	var s: Vector2 = TABLE_SIZE
	k.contact(Vector3.ZERO, s + Vector2(0.3, 0.3))
	k.box(&"in_wood", Vector3(0.0, 0.36, 0.0), Vector3(s.x - 0.5, 0.72, s.y - 0.5), Color(0.2, 0.12, 0.07))
	k.box(&"in_wood", Vector3(0.0, TABLE_H - 0.09, 0.0), Vector3(s.x + 0.3, 0.12, s.y + 0.3), Color(0.33, 0.2, 0.11), false, false)
	for side: Array in [[Vector3(0.0, TABLE_H - 0.01, s.y * 0.5 + 0.1), Vector3(s.x + 0.3, 0.08, 0.1)], [Vector3(0.0, TABLE_H - 0.01, -s.y * 0.5 - 0.1), Vector3(s.x + 0.3, 0.08, 0.1)],
			[Vector3(s.x * 0.5 + 0.1, TABLE_H - 0.01, 0.0), Vector3(0.1, 0.08, s.y + 0.1)], [Vector3(-s.x * 0.5 - 0.1, TABLE_H - 0.01, 0.0), Vector3(0.1, 0.08, s.y + 0.1)]]:
		k.box(&"in_metal", side[0] as Vector3, side[1] as Vector3, Color(0.3, 0.31, 0.33), false)
	k.collide(Vector3(0.0, 0.44, 0.0), Vector3(s.x + 0.3, 0.88, s.y + 0.3))
	if bool(o.get("blank", false)):
		k.box(&"in_solid", Vector3(0.0, TABLE_H - 0.02, 0.0), Vector3(s.x, 0.02, s.y), Color(0.5, 0.47, 0.4), false, false)
		k.box(&"in_solid", Vector3(0.1, TABLE_H - 0.007, 0.0), Vector3(2.6, 0.006, 1.9), Color(0.78, 0.73, 0.58), false, false)
		_plan(k, 0.55, TABLE_H - 0.002)
		for q: int in 5:
			k.box_xf(&"in_solid", Transform3D(Basis(Vector3.UP, 0.7 * float(q)), Vector3(-1.7 + 0.8 * float(q), TABLE_H, 1.35)), Vector3(0.22, 0.008, 0.3), Color(0.85, 0.83, 0.76))
		return
	# Sea and river level, then the land on top.
	k.box(&"in_gloss", Vector3(0.0, TABLE_H - 0.045, 0.0), Vector3(s.x, 0.03, s.y), Color(0.08, 0.2, 0.32), false, false)
	for land: Rect2 in [Rect2(CityPlan.SHORE_X, 0.0, 3350.0, CityPlan.RIVER_Z0), Rect2(CityPlan.SHORE_X, CityPlan.RIVER_Z1, 3350.0, 2960.0 - CityPlan.RIVER_Z1)]:
		_slab(k, land, TABLE_H - 0.03, 0.03, Color(0.31, 0.32, 0.24))
	for d: int in CityPlan.DISTRICT_RECTS.keys():
		_slab(k, (CityPlan.DISTRICT_RECTS[d] as Rect2).grow(-18.0), TABLE_H, 0.006, DISTRICT_COLORS[d].darkened(0.25))
		_blocks(k, CityPlan.DISTRICT_RECTS[d], d)
	_plan(k, 1.0, TABLE_H + 0.008)
	for x: float in [CityPlan.HARBOR_BRIDGE_X, CityPlan.LIBERTY_BRIDGE_X, CityPlan.EAST_BRIDGE_X]:
		_slab(k, Rect2(x - 14.0, CityPlan.RIVER_Z0 - 20.0, 28.0, CityPlan.RIVER_Z1 - CityPlan.RIVER_Z0 + 40.0), TABLE_H + 0.012, 0.012, Color(0.6, 0.6, 0.58))
	for hill: Array in [[CityPlan.HILL_PEAK, 0.42, 0.075], [CityPlan.RADIO_HILL_PEAK, 0.26, 0.1]]:
		var p: Vector3 = table_point(Vector3((hill[0] as Vector2).x, 0.0, (hill[0] as Vector2).y))
		k.ball(&"in_solid", p, Vector3(float(hill[1]), float(hill[2]), float(hill[1])), Color(0.3, 0.38, 0.22), 6, 14)


static func _slab(k: InteriorKit, world: Rect2, y: float, t: float, color: Color) -> void:
	var a: Vector3 = table_point(Vector3(world.position.x, 0.0, world.position.y))
	var b: Vector3 = table_point(Vector3(world.end.x, 0.0, world.end.y))
	k.box(&"in_solid", Vector3((a.x + b.x) * 0.5, y + t * 0.5, (a.z + b.z) * 0.5), Vector3(b.x - a.x, t, b.z - a.z), color)


## Main roads as thin lines.
static func _plan(k: InteriorKit, scale: float, y: float) -> void:
	var c: Color = Color(0.72, 0.66, 0.5) if scale > 0.9 else Color(0.45, 0.24, 0.18)
	var lines: Array[Array] = [[Vector2(CityPlan.LIBERTY_X, 60.0), Vector2(CityPlan.LIBERTY_X, 2540.0)], [Vector2(230.0, 60.0), Vector2(230.0, 2540.0)],
			[Vector2(230.0, CityPlan.RING_NORTH_Z), Vector2(CityPlan.RING_EAST_X, CityPlan.RING_NORTH_Z)], [Vector2(CityPlan.RING_EAST_X, 60.0), Vector2(CityPlan.RING_EAST_X, 2540.0)],
			[Vector2(230.0, CityPlan.RING_SOUTH_Z), Vector2(CityPlan.RING_EAST_X, CityPlan.RING_SOUTH_Z)], [Vector2(420.0, CityPlan.HIGHWAY_9_Z), Vector2(3320.0, CityPlan.HIGHWAY_9_Z)],
			[Vector2(1000.0, 790.0), Vector2(2940.0, 790.0)], [Vector2(150.0, 1791.0), Vector2(2940.0, 1791.0)], [Vector2(150.0, 2283.0), Vector2(2940.0, 2283.0)]]
	for l: Array in lines:
		var a: Vector3 = table_point(Vector3((l[0] as Vector2).x, 0.0, (l[0] as Vector2).y)) * scale
		var b: Vector3 = table_point(Vector3((l[1] as Vector2).x, 0.0, (l[1] as Vector2).y)) * scale
		k.box(&"in_solid", Vector3((a.x + b.x) * 0.5, y, (a.z + b.z) * 0.5), Vector3(maxf(absf(b.x - a.x), 0.018), 0.004, maxf(absf(b.z - a.z), 0.018)), c, false)


## Little blocks of houses, higher downtown.
static func _blocks(k: InteriorKit, r: Rect2, d: int) -> void:
	var step: float = 118.0
	var nx: int = int(r.size.x / step)
	var nz: int = int(r.size.y / step)
	for i: int in nx:
		for j: int in nz:
			var v: float = fposmod(sin(float(i * 17 + j * 31 + d * 7)) * 437.5, 1.0)
			if v < 0.2:
				continue
			var x: float = r.position.x + (float(i) + 0.5) * r.size.x / float(nx)
			var z: float = r.position.y + (float(j) + 0.5) * r.size.y / float(nz)
			if absf(x - CityPlan.LIBERTY_X) < 60.0:
				continue
			var tall: float = [0.02, 0.018, 0.022, 0.016, 0.06, 0.014, 0.01][d] * (0.6 + v * 1.2)
			_slab(k, Rect2(x - 38.0, z - 38.0, 76.0, 76.0 if v > 0.5 else 50.0), TABLE_H + 0.006, tall, DISTRICT_COLORS[d].lightened(v * 0.25))

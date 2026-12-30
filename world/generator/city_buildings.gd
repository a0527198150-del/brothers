class_name CityBuildings
extends RefCounted
## Ordinary buildings of the city, by type: walkup (BuildingKit's brick and stone houses), office, tower,
## industrial hall, villa, house, barn, shed. Every builder works in the lot's local frame (front facade at z = 0
## facing +Z, back at -depth, ground y 0) and returns the height of its solid part. The plan dictionary holds the
## lot's rect, facing and every style value resolved (DistrictGenerator.plan_lot).

const PLAIN: Color = Color(0.5, 0.5, 0.0, 0.5)
const DOOR_H: float = 2.3


## Builds the lot in [param ctx]: geometry, collision and the far box. [param xf] = world transform of the front centre.
static func build(ctx: ChunkContext, p: Dictionary, xf: Transform3D) -> void:
	var w: float = (p["size"] as Vector2).x
	var d: float = (p["size"] as Vector2).y
	var rnd: float = float(p["random"])
	var before: bool = WorldMeshBuilder.capture
	WorldMeshBuilder.capture = true
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var top: float = 0.0
	var far_col: Color = MaterialPalette.facade_far_color(p["facade"])
	var facing: float = float(p["facing"])
	var type: StringName = p["type"]
	match type:
		&"tower":
			top = _tower(ctx, mb, p, w, d, rnd, xf, far_col)
		&"office":
			top = _office(mb, p, w, d, rnd)
		&"industrial":
			top = _industrial(mb, p, w, d, rnd)
		&"villa":
			top = _villa(ctx, mb, p, w, d, rnd, xf)
		&"house":
			top = _house(mb, p, w, d, rnd, false)
		&"barn":
			top = _house(mb, p, w, d, rnd, true)
		&"shed":
			top = _shed(mb, p, w, d)
		_:
			top = _walkup(ctx, p, xf)
	WorldMeshBuilder.capture = before
	if not mb.is_empty():
		ctx.add_builder(mb, xf, ChunkData.LAYER_SOLID, false)
	# Towers and villas place their own collision and far boxes.
	if type != &"tower" and type != &"villa":
		var center: Vector3 = xf * Vector3(0.0, top * 0.5, -d * 0.5)
		var down: float = float(p.get("plinth", 0.0))
		ctx.col.add_box(center - Vector3(0.0, down * 0.5, 0.0), Vector3(w, top + down, d), facing)
		var far_h: float = top + 0.9 if type == &"walkup" else top
		ctx.far_box(xf * Vector3(0.0, far_h * 0.5 - down * 0.5, -d * 0.5), Vector3(w, far_h + down, d), far_col, facing)
	if float(p.get("plinth", 0.0)) > 0.05:
		var ph: float = float(p["plinth"]) + 0.3
		ctx.solid.add_box(&"stone_wall", xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -ph * 0.5 + 0.02, -d * 0.5)), Vector3(w + 0.3, ph, d + 0.3))


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## A wall with a window grid from a to b (bottom edge, seen from outside: left to right does not matter).
static func wall(mb: WorldMeshBuilder, key: StringName, a: Vector3, b: Vector3, height: float, normal: Vector3,
		cols: int, rows: int, color: Color) -> void:
	BuildingKit._wall(mb, key, a, b, height, normal, float(cols), float(rows), color)


## Four walls of a box (x0..x1, z0..z1, y0..y1) with windows on the chosen sides.
static func shell(mb: WorldMeshBuilder, key: StringName, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float,
		cell: float, rows: int, color: Color, windows: Array[bool] = [true, true, true, true]) -> void:
	var h: float = y1 - y0
	var plain: Color = Color(color.r, color.g, 0.0, color.a)
	var cx: int = maxi(1, roundi((x1 - x0) / cell))
	var cz: int = maxi(1, roundi((z1 - z0) / cell))
	wall(mb, key, Vector3(x0, y0, z1), Vector3(x1, y0, z1), h, Vector3.BACK, cx, rows, color if windows[0] else plain)
	wall(mb, key, Vector3(x1, y0, z1), Vector3(x1, y0, z0), h, Vector3.RIGHT, cz, rows, color if windows[1] else plain)
	wall(mb, key, Vector3(x1, y0, z0), Vector3(x0, y0, z0), h, Vector3.FORWARD, cx, rows, color if windows[2] else plain)
	wall(mb, key, Vector3(x0, y0, z0), Vector3(x0, y0, z1), h, Vector3.LEFT, cz, rows, color if windows[3] else plain)


static func flat_roof(mb: WorldMeshBuilder, x0: float, x1: float, z0: float, z1: float, y: float, key: StringName = &"roof") -> void:
	mb.add_quad_auto(key, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.UP)


static func parapet(mb: WorldMeshBuilder, key: StringName, x0: float, x1: float, z0: float, z1: float, y: float, h: float,
		t: float, color: Color) -> void:
	for z: float in [z0 + t * 0.5, z1 - t * 0.5]:
		mb.add_box(key, _at((x0 + x1) * 0.5, y + h * 0.5, z), Vector3(x1 - x0, h, t), color)
	for x: float in [x0 + t * 0.5, x1 - t * 0.5]:
		mb.add_box(key, _at(x, y + h * 0.5, (z0 + z1) * 0.5), Vector3(t, h, z1 - z0), color)
	for z2: float in [z0 + t * 0.5, z1 - t * 0.5]:
		mb.add_box(&"concrete_light", _at((x0 + x1) * 0.5, y + h + 0.04, z2), Vector3(x1 - x0 + 0.1, 0.08, t + 0.1))


## Gable roof with the ridge along x (over x0..x1, z0..z1 with overhang), wall top at y, ridge height h.
static func gable_roof(mb: WorldMeshBuilder, key: StringName, wall_key: StringName, x0: float, x1: float, z0: float, z1: float,
		y: float, h: float, over: float, color: Color) -> void:
	var zc: float = (z0 + z1) * 0.5
	var half: float = (z1 - z0) * 0.5
	var drop: float = h * over / half
	var xa: float = x0 - over * 0.6
	var xb: float = x1 + over * 0.6
	var front_n: Vector3 = Vector3(0.0, half, h).normalized()
	mb.add_quad_auto(key, Vector3(xa, y - drop, z1 + over), Vector3(xb, y - drop, z1 + over), Vector3(xb, y + h, zc),
			Vector3(xa, y + h, zc), front_n)
	var back_n: Vector3 = Vector3(0.0, half, -h).normalized()
	mb.add_quad_auto(key, Vector3(xa, y - drop, z0 - over), Vector3(xb, y - drop, z0 - over), Vector3(xb, y + h, zc),
			Vector3(xa, y + h, zc), back_n)
	# Undersides of the overhang and the two gable triangles.
	mb.add_quad_auto(&"trim_dark", Vector3(xa, y - drop - 0.06, z1 + over), Vector3(xb, y - drop - 0.06, z1 + over),
			Vector3(xb, y + h - 0.06, zc), Vector3(xa, y + h - 0.06, zc), -front_n)
	mb.add_quad_auto(&"trim_dark", Vector3(xa, y - drop - 0.06, z0 - over), Vector3(xb, y - drop - 0.06, z0 - over),
			Vector3(xb, y + h - 0.06, zc), Vector3(xa, y + h - 0.06, zc), -back_n)
	var plain: Color = Color(color.r, color.g, 0.0, color.a)
	for side: float in [-1.0, 1.0]:
		var x: float = x0 if side < 0.0 else x1
		var uvs: PackedVector2Array = PackedVector2Array([Vector2(z0, 0.0), Vector2(z1, 0.0), Vector2(zc, h), Vector2(zc, h)])
		mb.add_quad(wall_key, Vector3(x, y, z0), Vector3(x, y, z1), Vector3(x, y + h, zc), Vector3(x, y + h, zc),
				Vector3(side, 0.0, 0.0), uvs, uvs, plain)
	for sz: float in [z0 - over, z1 + over]:
		mb.add_box(&"trim_stone", _at((xa + xb) * 0.5, y - drop - 0.05, sz), Vector3(xb - xa, 0.18, 0.06))


## Hip roof (four slopes) over a rectangle.
static func hip_roof(mb: WorldMeshBuilder, key: StringName, x0: float, x1: float, z0: float, z1: float, y: float, h: float,
		over: float) -> void:
	var xa: float = x0 - over
	var xb: float = x1 + over
	var za: float = z0 - over
	var zb: float = z1 + over
	var w: float = xb - xa
	var d: float = zb - za
	var r: float = minf(w, d) * 0.5
	var a0: Vector3 = Vector3(xa + r, y + h, za + r)
	var a1: Vector3 = Vector3(xb - r, y + h, zb - r)
	var n: float = Vector2(r, h).length()
	mb.add_quad_auto(key, Vector3(xa, y, zb), Vector3(xb, y, zb), Vector3(a1.x, a1.y, a1.z), Vector3(a0.x, a0.y, a1.z), Vector3(0.0, r / n, h / n))
	mb.add_quad_auto(key, Vector3(xa, y, za), Vector3(xb, y, za), Vector3(a1.x, a1.y, a0.z), Vector3(a0.x, a0.y, a0.z), Vector3(0.0, r / n, -h / n))
	mb.add_quad_auto(key, Vector3(xb, y, za), Vector3(xb, y, zb), Vector3(a1.x, a1.y, a1.z), Vector3(a1.x, a1.y, a0.z), Vector3(h / n, r / n, 0.0))
	mb.add_quad_auto(key, Vector3(xa, y, za), Vector3(xa, y, zb), Vector3(a0.x, a0.y, a1.z), Vector3(a0.x, a0.y, a0.z), Vector3(-h / n, r / n, 0.0))
	mb.add_box(&"trim_stone", _at((xa + xb) * 0.5, y - 0.08, (za + zb) * 0.5), Vector3(w, 0.16, d), Color.WHITE, false)


# --- Types -----------------------------------------------------------------------------------------------------------

static func _walkup(ctx: ChunkContext, p: Dictionary, xf: Transform3D) -> float:
	var spec: BuildingKit.Spec = DistrictGenerator.spec_for(p)
	ctx.add_kit(func() -> Node3D: return BuildingKit.build(spec, "b"), xf)
	return spec.ground_floor_height + float(maxi(spec.floors - 1, 0)) * spec.floor_height


## Shop windows along the front between x0 and x1 (or plain wall with doors when the lot has no shops).
static func _street_floor(mb: WorldMeshBuilder, p: Dictionary, x0: float, x1: float, z: float, h: float, stone: StringName,
		rnd: float) -> void:
	var w: float = x1 - x0
	var units: int = maxi(1, roundi(w / 7.5))
	var uw: float = w / float(units)
	var glass_h: float = minf(h - 1.5, 3.4)
	wall(mb, stone, Vector3(x0, glass_h + 0.35, z), Vector3(x1, glass_h + 0.35, z), h - glass_h - 0.35, Vector3.BACK, 1, 1, PLAIN)
	for u: int in units + 1:
		mb.add_box(&"concrete_light", _at(x0 + uw * float(u), (glass_h + 0.4) * 0.5, z + 0.05), Vector3(0.7, glass_h + 0.4, 0.4))
	mb.add_box(&"concrete_light", _at((x0 + x1) * 0.5, glass_h + 0.55, z + 0.1), Vector3(w, 0.4, 0.5))
	mb.add_box(&"trim_dark", _at((x0 + x1) * 0.5, 0.2, z + 0.02), Vector3(w, 0.4, 0.16))
	var shop: bool = bool(p.get("shop", true))
	for u2: int in units:
		var a: float = x0 + uw * float(u2) + 0.35
		var b: float = a + uw - 0.7
		var r: float = fposmod(rnd * 13.7 + float(u2) * 0.618, 1.0)
		if shop:
			mb.add_quad_auto(&"shop_glass_lit", Vector3(a, 0.4, z - 0.15), Vector3(b, 0.4, z - 0.15), Vector3(b, glass_h + 0.35, z - 0.15),
					Vector3(a, glass_h + 0.35, z - 0.15), Vector3.BACK, Color(r, fposmod(r * 5.1, 1.0), 0.0))
		else:
			mb.add_box(&"window_dark", _at((a + b) * 0.5, (glass_h + 0.35) * 0.5 + 0.2, z - 0.15), Vector3(b - a, glass_h - 0.05, 0.06))
		mb.add_box(&"iron_black", _at((a + b) * 0.5, DOOR_H * 0.5, z - 0.1), Vector3(1.9, DOOR_H, 0.08))
		mb.add_box(&"window_dark", _at((a + b) * 0.5 - 0.46, DOOR_H * 0.5 + 0.06, z - 0.05), Vector3(0.82, DOOR_H - 0.3, 0.04))
		mb.add_box(&"window_dark", _at((a + b) * 0.5 + 0.46, DOOR_H * 0.5 + 0.06, z - 0.05), Vector3(0.82, DOOR_H - 0.3, 0.04))


static func _office(mb: WorldMeshBuilder, p: Dictionary, w: float, d: float, rnd: float) -> float:
	var gf: float = float(p["ground_h"])
	var fh: float = float(p["floor_h"])
	var floors: int = maxi(int(p["floors"]), 2)
	var key: StringName = p["facade"]
	var top: float = gf + fh * float(floors - 1)
	var hw: float = w * 0.5
	var glass: bool = String(key).contains("glass")
	var c: Color = Color(0.62 if rnd > 0.5 else 0.5, 0.56, 1.0, rnd)
	var stone: StringName = &"facade_stone_light" if glass else key
	shell(mb, stone, -hw, hw, -d, 0.0, 0.0, gf, 3.4, 1, PLAIN, [false, false, false, false])
	_street_floor(mb, p, -hw, hw, 0.06, gf, stone, rnd)
	shell(mb, key, -hw, hw, -d, 0.0, gf, top, 1.7 if glass else 3.4, floors - 1, c)
	flat_roof(mb, -hw, hw, -d, 0.0, top)
	parapet(mb, stone, -hw, hw, -d, 0.0, top, 1.0, 0.35, PLAIN)
	mb.add_box(&"concrete_light", _at(0.0, gf, 0.1), Vector3(w + 0.2, 0.35, 0.5))
	if not glass:
		# Piers between the window bays on the front give depth.
		var bays: int = maxi(2, roundi(w / 6.8))
		for k: int in bays + 1:
			mb.add_box(&"concrete_light" if rnd > 0.4 else &"trim_stone", _at(-hw + w * float(k) / float(bays), (gf + top) * 0.5, 0.12), Vector3(0.5, top - gf, 0.36))
		mb.add_box(&"trim_stone", _at(0.0, top - 0.2, 0.25), Vector3(w + 0.5, 0.5, 0.7))
	_roof_plant(mb, w, d, top, rnd)
	return top + 1.0


static func _roof_plant(mb: WorldMeshBuilder, w: float, d: float, top: float, rnd: float) -> void:
	mb.add_box(&"concrete_dark", _at(-w * 0.15, top + 1.5, -d * 0.5), Vector3(minf(w * 0.35, 9.0), 3.0, minf(d * 0.4, 8.0)))
	for k: int in 3:
		var x: float = w * (0.12 + 0.12 * float(k))
		mb.add_box(&"metal_grey", _at(x, top + 0.8, -d * (0.35 + 0.2 * fposmod(rnd * 7.0 + float(k) * 0.4, 1.0))), Vector3(1.8, 1.5, 1.6))


static func _tower(ctx: ChunkContext, mb: WorldMeshBuilder, p: Dictionary, w: float, d: float, rnd: float, xf: Transform3D,
		far_col: Color) -> float:
	var gf: float = float(p["ground_h"])
	var fh: float = float(p["floor_h"])
	var floors: int = maxi(int(p["floors"]), 6)
	var key: StringName = p["facade"]
	var glass: bool = String(key).contains("glass")
	var stone: StringName = &"facade_stone_light" if glass else key
	var hw: float = w * 0.5
	var facing: float = float(p["facing"])
	# Podium: the whole lot, two or three floors, shops on the street.
	var pod_floors: int = 2 if floors < 20 else 3
	var pod: float = gf + fh * float(pod_floors - 1)
	shell(mb, stone, -hw, hw, -d, 0.0, 0.0, gf, 3.4, 1, PLAIN, [false, false, false, false])
	_street_floor(mb, p, -hw, hw, 0.06, gf, stone, rnd)
	shell(mb, stone, -hw, hw, -d, 0.0, gf, pod, 3.4, pod_floors - 1, Color(0.6, 0.6, 1.0, rnd))
	flat_roof(mb, -hw, hw, -d, 0.0, pod)
	parapet(mb, stone, -hw, hw, -d, 0.0, pod, 0.9, 0.3, PLAIN)
	mb.add_box(&"concrete_light", _at(0.0, gf + 0.05, 0.2), Vector3(w + 0.3, 0.4, 0.7))
	mb.add_box(&"steel_grey", _at(0.0, gf - 1.3, 1.1), Vector3(minf(w * 0.4, 9.0), 0.22, 2.2), Color.WHITE, false)
	# Shaft with up to two setbacks.
	var inset: float = 2.0 if w > 20.0 else 1.0
	var tiers: Array[Array] = []
	var left: int = floors - pod_floors
	var style: int = int(rnd * 100.0) % 3
	if floors >= 18 and style != 0:
		var lower: int = int(float(left) * (0.55 if style == 1 else 0.7))
		tiers.append([lower, inset])
		tiers.append([left - lower, inset + 2.6])
	else:
		tiers.append([left, inset])
	var y: float = pod
	var cell: float = 1.6 if glass else 3.2
	var win: Color = Color(0.56, 0.58, 1.0, rnd)
	ctx.col.add_box(xf * Vector3(0.0, pod * 0.5, -d * 0.5), Vector3(w, pod, d), facing)
	ctx.far_box(xf * Vector3(0.0, pod * 0.5, -d * 0.5), Vector3(w, pod, d), MaterialPalette.facade_far_color(stone), facing)
	for t: Array in tiers:
		var rows: int = int(t[0])
		var i: float = float(t[1])
		var h: float = fh * float(rows)
		var x0: float = -hw + i
		var x1: float = hw - i
		var z0: float = -d + i
		var z1: float = -i
		shell(mb, key, x0, x1, z0, z1, y, y + h, cell, rows, win)
		flat_roof(mb, x0, x1, z0, z1, y + h)
		parapet(mb, stone if not glass else &"facade_glass_dark", x0, x1, z0, z1, y + h, 1.4, 0.3, PLAIN)
		if not glass:
			# Vertical piers on all four sides.
			var bays: int = maxi(3, roundi((x1 - x0) / 5.4))
			for k: int in bays + 1:
				var x: float = lerpf(x0, x1, float(k) / float(bays))
				for z: float in [z1 + 0.12, z0 - 0.12]:
					mb.add_box(&"concrete_light", _at(x, y + h * 0.5, z), Vector3(0.55, h, 0.35))
			var bz: int = maxi(2, roundi((z1 - z0) / 5.4))
			for k2: int in bz + 1:
				var zz: float = lerpf(z0, z1, float(k2) / float(bz))
				for xx: float in [x0 - 0.12, x1 + 0.12]:
					mb.add_box(&"concrete_light", _at(xx, y + h * 0.5, zz), Vector3(0.35, h, 0.55))
		else:
			for cxs: float in [x0, x1]:
				for czs: float in [z0, z1]:
					mb.add_box(&"steel_grey", _at(cxs, y + h * 0.5, czs), Vector3(0.35, h, 0.35))
		var mid: Vector3 = xf * Vector3(0.0, y + h * 0.5, (z0 + z1) * 0.5)
		ctx.col.add_box(mid, Vector3(x1 - x0, h, z1 - z0), facing)
		ctx.far_box(mid, Vector3(x1 - x0, h, z1 - z0), far_col, facing)
		y += h
	_roof_plant(mb, w - 8.0, d, y, rnd)
	if floors >= 24:
		mb.add_cylinder(&"steel_grey", Vector3(0.0, y, -d * 0.5), 0.3, 0.08, 16.0, 6)
		mb.add_sphere(&"light_red", Vector3(0.0, y + 16.2, -d * 0.5), Vector3(0.35, 0.35, 0.35), 4, 6)
	return y


static func _industrial(mb: WorldMeshBuilder, p: Dictionary, w: float, d: float, rnd: float) -> float:
	var key: StringName = p["facade"]
	var h: float = maxf(float(p["ground_h"]) + float(p["floor_h"]) * float(maxi(int(p["floors"]) - 1, 0)), 5.5)
	var hw: float = w * 0.5
	var c: Color = Color(0.7, 0.36, 1.0, rnd)
	var metal: bool = String(key).contains("metal")
	var low: float = minf(h * 0.62, 5.6)
	# Solid base wall, a ribbon of windows above it.
	shell(mb, key, -hw, hw, -d, 0.0, 0.0, low, 4.0, 1, Color(0.5, 0.5, 0.0, rnd), [false, false, false, false])
	shell(mb, key, -hw, hw, -d, 0.0, low, h, 3.2, maxi(1, roundi((h - low) / 3.2)), c)
	mb.add_box(&"concrete_dark", _at(0.0, 0.45, -d * 0.5), Vector3(w + 0.12, 0.9, d + 0.12))
	var roof_kind: int = int(rnd * 90.0) % 3
	var roof_key: StringName = &"roof_metal" if rnd > 0.35 else &"roof_rust"
	if roof_kind == 0 and d > 14.0:
		# Sawtooth roof: steep glass to the north, metal slopes.
		var teeth: int = maxi(2, roundi(w / 9.0))
		var tw: float = w / float(teeth)
		for k: int in teeth:
			var x0: float = -hw + tw * float(k)
			var x1: float = x0 + tw
			mb.add_quad_auto(roof_key, Vector3(x0, h, 0.0), Vector3(x0, h, -d), Vector3(x1, h + 2.6, -d), Vector3(x1, h + 2.6, 0.0), Vector3(-2.6, tw, 0.0).normalized())
			mb.add_box(&"window_dark", _at(x1 - 0.05, h + 1.3, -d * 0.5), Vector3(0.1, 2.4, d - 0.8))
			for z: float in [0.0, -d]:
				var uv: PackedVector2Array = PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, 2.6), Vector2(x1, 2.6)])
				mb.add_quad(key, Vector3(x0, h, z), Vector3(x1, h, z), Vector3(x1, h + 2.6, z), Vector3(x1, h + 2.6, z),
						Vector3(0.0, 0.0, 1.0 if z == 0.0 else -1.0), uv, uv, Color(0.5, 0.5, 0.0, rnd))
	elif roof_kind == 1:
		gable_roof(mb, roof_key, key, -hw, hw, -d, 0.0, h, clampf(d * 0.13, 1.4, 3.6), 0.5, c)
	else:
		flat_roof(mb, -hw, hw, -d, 0.0, h)
		parapet(mb, key, -hw, hw, -d, 0.0, h, 0.7, 0.25, Color(0.5, 0.5, 0.0, rnd))
		for k2: int in maxi(1, floori(w / 12.0)):
			mb.add_cylinder(&"metal_grey", Vector3(-hw + 5.0 + 11.0 * float(k2), h, -d * 0.35), 0.5, 0.5, 1.4, 8)
			mb.add_cylinder(&"metal_grey", Vector3(-hw + 5.0 + 11.0 * float(k2), h + 1.4, -d * 0.35), 0.75, 0.2, 0.5, 8)
	# Roll-up gates with bumpers and lamps, a small door, pipes.
	var gates: int = clampi(roundi(w / 13.0), 1, 4)
	for g: int in gates:
		var gx: float = -hw + w * (float(g) + 0.5) / float(gates)
		var gh: float = minf(4.4, low - 0.4)
		mb.add_box(&"shutter", _at(gx, gh * 0.5, 0.05), Vector3(4.2, gh, 0.12), Color(1.0, 0.98, 0.92) if g % 2 == 0 else Color(0.62, 0.8, 1.0))
		for sx: float in [-2.25, 2.25]:
			mb.add_box(&"hazard_yellow", _at(gx + sx, gh * 0.5, 0.08), Vector3(0.22, gh + 0.2, 0.2))
			mb.add_box(&"steel_yellow", _at(gx + sx, 0.5, 0.6), Vector3(0.2, 1.0, 0.2))
		mb.add_box(&"hazard_yellow", _at(gx, gh + 0.12, 0.08), Vector3(4.7, 0.24, 0.2))
		mb.add_box(&"light_white", _at(gx, gh + 0.75, 0.32), Vector3(0.8, 0.12, 0.3))
	if gates > 1 or w > 16.0:
		var dx: float = -hw + 1.6
		mb.add_box(&"steel_blue", _at(dx, 1.1, 0.06), Vector3(1.1, 2.2, 0.1))
		mb.add_box(&"metal_grey", _at(dx, 2.5, 0.5), Vector3(1.6, 0.08, 1.0), Color.WHITE, false)
	if metal:
		for px: float in [-hw + 0.3, hw - 0.3]:
			mb.add_box(&"metal_grey", _at(px, h * 0.5, 0.12), Vector3(0.18, h, 0.18))
	mb.add_box(&"metal_grey", _at(hw * 0.4, low + 0.2, -d - 0.25), Vector3(w * 0.5, 0.3, 0.3))
	return h


static func _shed(mb: WorldMeshBuilder, p: Dictionary, w: float, d: float) -> float:
	var key: StringName = p["facade"]
	var h: float = 2.8
	var hw: float = w * 0.5
	shell(mb, key, -hw, hw, -d, 0.0, 0.0, h, 3.0, 1, Color(0.4, 0.4, 1.0, float(p["random"])), [true, false, false, true])
	mb.add_quad_auto(&"roof_metal", Vector3(-hw - 0.3, h + 0.6, 0.4), Vector3(hw + 0.3, h + 0.6, 0.4), Vector3(hw + 0.3, h, -d - 0.3),
			Vector3(-hw - 0.3, h, -d - 0.3), Vector3(0.0, d, -0.6).normalized())
	mb.add_box(key, _at(0.0, h + 0.28, -0.1), Vector3(w, 0.6, 0.2), PLAIN)
	mb.add_box(&"door_wood", _at(hw * 0.4, 1.05, 0.05), Vector3(0.95, 2.1, 0.08))
	return h


## House or barn with a gable roof (ridge along the front).
static func _house(mb: WorldMeshBuilder, p: Dictionary, w: float, d: float, rnd: float, barn: bool) -> float:
	var key: StringName = p["facade"]
	var floors: int = maxi(int(p["floors"]), 1)
	var h: float = float(p["ground_h"]) + float(p["floor_h"]) * float(floors - 1)
	if barn:
		h = maxf(h * 0.8, 4.4)
	var hw: float = w * 0.5
	var c: Color = Color(0.3, 0.42, 0.0 if barn else 1.0, rnd)
	shell(mb, key, -hw, hw, -d, 0.0, 0.0, h, 3.4, 1 if barn else floors, c)
	gable_roof(mb, &"roof_metal" if barn else (&"roof_tiles_red" if rnd > 0.5 else &"roof"), key, -hw, hw, -d, 0.0, h,
			d * (0.42 if barn else 0.32), 0.6, c)
	if barn:
		mb.add_box(&"container_red", _at(0.0, 2.0, 0.06), Vector3(4.4, 4.0, 0.1), Color(0.75, 0.75, 0.75))
		for sx: float in [-1.0, 1.0]:
			mb.add_box(&"barrier_white", _at(sx * 2.2, 2.0, 0.12), Vector3(0.16, 4.0, 0.06))
			mb.add_box(&"barrier_white", Transform3D(Basis(Vector3.BACK, sx * 0.93), Vector3(sx * 1.1, 2.0, 0.12)), Vector3(4.4, 0.16, 0.06))
		mb.add_box(&"barrier_white", _at(0.0, 4.05, 0.12), Vector3(4.6, 0.16, 0.06))
		mb.add_box(&"barrier_white", _at(0.0, 2.0, 0.12), Vector3(0.16, 4.0, 0.06))
	else:
		# Porch with posts, a door and steps.
		mb.add_box(&"wood_light", _at(0.0, 0.15, 1.1), Vector3(w * 0.7, 0.3, 2.2))
		mb.add_box(&"roof", _at(0.0, 2.75, 1.15), Vector3(w * 0.72, 0.14, 2.5), Color.WHITE, false)
		for k: int in 4:
			mb.add_box(&"barrier_white", _at(lerpf(-w * 0.33, w * 0.33, float(k) / 3.0), 1.5, 2.1), Vector3(0.14, 2.5, 0.14))
		mb.add_box(&"door_wood", _at(0.0, 1.35, 0.06), Vector3(1.05, 2.1, 0.1))
	return h


## White villa on its garden plot: two wings, tiled hip roofs, porch, garage, garden wall with a gate, lawn.
static func _villa(ctx: ChunkContext, mb: WorldMeshBuilder, p: Dictionary, w: float, d: float, rnd: float, xf: Transform3D) -> float:
	var key: StringName = p["facade"]
	var facing: float = float(p["facing"])
	var mirror: float = 1.0 if rnd > 0.5 else -1.0
	var gf: float = float(p["ground_h"])
	var fh: float = float(p["floor_h"])
	var h: float = gf + fh
	var win: Color = Color(0.4, 0.5, 1.0, rnd)
	var plinth: float = float(p.get("plinth", 0.0))
	var set_back: float = clampf(d * 0.32, 6.0, 12.0)
	var mw: float = clampf(w * 0.46, 9.0, 15.0)
	var md: float = clampf(d * 0.4, 8.0, 12.0)
	# Main block and the lower side wing.
	var mx: float = -mirror * w * 0.08
	var parts: Array[Array] = [[mx, mw, set_back, md, h, 2]]
	var ww: float = clampf(w * 0.28, 5.5, 8.0)
	parts.append([mx + mirror * (mw + ww) * 0.5, ww, set_back + 1.6, md * 0.8, gf, 1])
	for part: Array in parts:
		var cx: float = part[0]
		var pw: float = part[1]
		var z1: float = -float(part[2])
		var z0: float = z1 - float(part[3])
		var ph: float = part[4]
		shell(mb, key, cx - pw * 0.5, cx + pw * 0.5, z0, z1, 0.0, ph, 3.2, int(part[5]), win)
		hip_roof(mb, &"roof_tiles_red", cx - pw * 0.5, cx + pw * 0.5, z0, z1, ph, minf(pw, float(part[3])) * 0.26, 0.6)
		var mid: Vector3 = xf * Vector3(cx, (ph - plinth) * 0.5, (z0 + z1) * 0.5)
		ctx.col.add_box(mid, Vector3(pw, ph + plinth, z1 - z0), facing)
		var white: Color = Color(0.8, 0.78, 0.72, 1.0)
		ctx.far_box(mid, Vector3(pw, ph + plinth, z1 - z0), white, facing)
		ctx.far_box(xf * Vector3(cx, ph + 0.7, (z0 + z1) * 0.5), Vector3(pw + 1.0, 1.4, z1 - z0 + 1.0), Color(0.62, 0.26, 0.16, 0.0), facing)
	var fz: float = -set_back
	# Porch with columns, door, balcony.
	mb.add_box(&"concrete_light", _at(mx, 0.12, fz + 1.4), Vector3(mw * 0.55, 0.24, 2.8))
	mb.add_box(&"concrete_light", _at(mx, gf - 0.1, fz + 1.4), Vector3(mw * 0.55, 0.3, 2.8), Color.WHITE, false)
	for sx: float in [-1.0, -0.34, 0.34, 1.0]:
		mb.add_cylinder(&"barrier_white", Vector3(mx + sx * mw * 0.25, 0.24, fz + 2.6), 0.2, 0.17, gf - 0.45, 8)
	mb.add_box(&"iron_black", _at(mx, gf + 0.55, fz + 2.7), Vector3(mw * 0.55, 0.06, 0.06))
	for k: int in 9:
		mb.add_box(&"iron_black", _at(mx + mw * 0.27 * (float(k) / 4.0 - 1.0), gf + 0.3, fz + 2.7), Vector3(0.04, 0.55, 0.04))
	mb.add_box(&"door_wood", _at(mx, 1.4, fz + 0.06), Vector3(1.5, 2.4, 0.12))
	mb.add_box(&"light_warm", _at(mx + 1.2, 2.2, fz + 0.12), Vector3(0.16, 0.3, 0.16))
	# Garage door in the wing.
	var gx: float = mx + mirror * (mw + ww) * 0.5
	mb.add_box(&"steel_white", _at(gx, 1.15, fz - 1.6 + 0.05), Vector3(minf(ww - 1.4, 4.6), 2.3, 0.1))
	# Chimney.
	mb.add_box(&"stone_wall", _at(mx - mirror * mw * 0.3, h + 1.6, fz - md * 0.4), Vector3(0.9, 3.0, 0.7))
	# Garden: lawn, drive, path, wall with gate posts, hedge, trees.
	var lay: Callable = func(x: float, z: float) -> Vector3:
		var q: Vector3 = xf * Vector3(x, 0.0, z)
		return q
	if plinth < 0.4:
		_garden_quad(ctx, &"grass", lay, -w * 0.5 + 0.3, w * 0.5 - 0.3, -d + 0.3, -0.3, 0.035)
		_garden_quad(ctx, &"concrete", lay, gx - 1.7, gx + 1.7, fz - 1.6, 0.0, 0.05)
		_garden_quad(ctx, &"plaza", lay, mx - 0.8, mx + 0.8, fz + 2.8, 0.0, 0.05)
	var gate0: float = minf(gx - 2.2, gx + 2.2)
	var gate1: float = maxf(gx - 2.2, gx + 2.2)
	var y_of: Callable = func(q: Vector3) -> float: return CityPlan.ground_height(q.x, q.z)
	for seg: Array in [[-w * 0.5, 0.0, gate0, 0.0], [gate1, 0.0, w * 0.5, 0.0], [-w * 0.5, 0.0, -w * 0.5, -d], [w * 0.5, 0.0, w * 0.5, -d],
			[-w * 0.5, -d, w * 0.5, -d]]:
		garden_wall(ctx, lay.call(seg[0], seg[1]), lay.call(seg[2], seg[3]), 1.5, y_of)
	for gpx: float in [gate0, gate1]:
		var gp: Vector3 = lay.call(gpx, 0.0)
		gp.y = float(y_of.call(gp))
		ctx.add_prop(&"gate_post", gp, facing)
	var tree: StringName = &"cypress" if rnd > 0.4 else &"pine"
	for spot: Array in [[-w * 0.5 + 2.0, -d + 2.5], [w * 0.5 - 2.0, -d + 2.5], [-mirror * (w * 0.5 - 2.5), -3.0], [-mirror * (w * 0.5 - 2.5), -d * 0.45]]:
		var tp: Vector3 = lay.call(spot[0], spot[1])
		tp.y = float(y_of.call(tp)) - 0.05
		ctx.add_prop(tree if ctx.rng.randf() > 0.3 else &"tree_round", tp, ctx.rng.randf() * TAU, ctx.rng.randf_range(0.7, 1.05))
	for b: int in 5:
		var bp: Vector3 = lay.call(mx + (float(b) - 2.0) * mw * 0.24, fz + (3.6 if b != 2 else -md - 1.6))
		bp.y = float(y_of.call(bp)) - 0.05
		ctx.add_prop(&"bush", bp, ctx.rng.randf() * TAU, ctx.rng.randf_range(0.7, 1.1))
	return h


static func _garden_quad(ctx: ChunkContext, key: StringName, lay: Callable, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var a: Vector3 = lay.call(x0, z0)
	var b: Vector3 = lay.call(x1, z0)
	var c: Vector3 = lay.call(x1, z1)
	var d: Vector3 = lay.call(x0, z1)
	for q: Array in [[a, b, c, d]]:
		ctx.flat.add_quad_auto(key, _lift(q[0], y), _lift(q[1], y), _lift(q[2], y), _lift(q[3], y), Vector3.UP)


static func _lift(p: Vector3, y: float) -> Vector3:
	return Vector3(p.x, CityPlan.ground_height(p.x, p.z) + y, p.z)


## A plastered garden wall that steps with the ground.
static func garden_wall(ctx: ChunkContext, from: Vector3, to: Vector3, height: float, y_of: Callable, key: StringName = &"stone_wall") -> void:
	var run: Vector2 = Vector2(to.x - from.x, to.z - from.z)
	var len: float = run.length()
	if len < 0.3:
		return
	var steps: int = maxi(1, ceili(len / 7.0))
	var yaw: float = atan2(run.x, run.y)
	var b: Basis = Basis(Vector3.UP, yaw)
	for k: int in steps:
		var p0: Vector3 = from.lerp(to, float(k) / float(steps))
		var p1: Vector3 = from.lerp(to, float(k + 1) / float(steps))
		var g0: float = float(y_of.call(p0))
		var g1: float = float(y_of.call(p1))
		var top: float = maxf(g0, g1) + height
		var low: float = minf(g0, g1) - 0.3
		var mid: Vector3 = Vector3((p0.x + p1.x) * 0.5, (top + low) * 0.5, (p0.z + p1.z) * 0.5)
		var l: float = Vector2(p1.x - p0.x, p1.z - p0.z).length()
		ctx.solid.add_box(key, Transform3D(b, mid), Vector3(0.25, top - low, l))
		ctx.solid.add_box(&"concrete_light", Transform3D(b, Vector3(mid.x, top + 0.04, mid.z)), Vector3(0.36, 0.08, l + 0.05))
		ctx.col.add_box(mid, Vector3(0.3, top - low, l), yaw)

class_name BridgeBuilder
extends RefCounted
## The three river bridges. Their road profiles come from CityFrame (roads "harbor_bridge", "liberty_bridge",
## "east_bridge"); this class adds decks, ramps with retaining walls, piers, railings, lanterns and the truss. The
## two leaves of the Harbor Bridge between the hinges are left out: HarborBridge (runtime) moves them.

const PIECE_M: float = 6.0
const DECK_T: float = 0.9
const RAIL_H: float = 1.1
const ABUTMENT_SOUTH_Z: float = 1512.0
const ABUTMENT_NORTH_Z: float = 1376.0
const PIER_FOOT_Y: float = -5.0
const TRUSS_X0: float = 2389.6
const TRUSS_X1: float = 2418.6
const TRUSS_Z0: float = 1376.0
const TRUSS_Z1: float = 1500.0
const TRUSS_PANELS: int = 10
const TRUSS_TOP_Y: float = 12.2


static func build(ctx: ChunkContext, net: RoadNetwork) -> void:
	for l: RoadNetwork.Link in net.links:
		if not l.road.no_mesh or l.road.tunnel or not ctx.touches(RoadMesher._link_rect(l).grow(10.0)):
			continue
		match l.road.id:
			&"harbor_bridge":
				_deck(ctx, l, &"facade_concrete", &"rail", Vector2(CityFrame.BASCULE_NORTH_Z, CityFrame.BASCULE_SOUTH_Z))
			&"liberty_bridge":
				_deck(ctx, l, &"facade_stone_beige", &"iron", Vector2.ZERO)
			&"east_bridge":
				_deck(ctx, l, &"facade_concrete", &"rail", Vector2.ZERO)
	_harbor(ctx)
	_liberty(ctx)
	_east(ctx)


## Stations of a bridge link between its junctions, cut at the z values of [param marks].
static func _stations(l: RoadNetwork.Link, marks: Array[float]) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var a: float = l.cut_a
	var b: float = l.length - l.cut_b
	var n: int = maxi(1, ceili((b - a) / PIECE_M))
	for k: int in n + 1:
		out.append(lerpf(a, b, float(k) / float(n)))
	for z: float in marks:
		for i: int in l.pts.size() - 1:
			var z0: float = l.pts[i].z
			var z1: float = l.pts[i + 1].z
			if (z - z0) * (z - z1) < 0.0:
				out.append(l.cum[i] + (l.cum[i + 1] - l.cum[i]) * (z - z0) / (z1 - z0))
	out.sort()
	return out


static func _deck(ctx: ChunkContext, l: RoadNetwork.Link, wall_key: StringName, rail: StringName, gap: Vector2) -> void:
	var road: RoadNetwork.Road = l.road
	var st: PackedFloat32Array = _stations(l, [gap.x, gap.y, ABUTMENT_SOUTH_Z, ABUTMENT_NORTH_Z, CityPlan.RIVER_Z0, CityPlan.RIVER_Z1])
	var e: float = road.half + road.sidewalk
	for k: int in st.size() - 1:
		if st[k + 1] - st[k] < 0.05:
			continue
		var a: RoadMesher.Frame = RoadMesher.frame_at(l, st[k])
		var b: RoadMesher.Frame = RoadMesher.frame_at(l, st[k + 1])
		var mid: Vector3 = (a.p + b.p) * 0.5
		if not ctx.owns(mid) or (mid.z > gap.x and mid.z < gap.y):
			continue
		_road_piece(ctx, l, a, b)
		var land: bool = mid.z > ABUTMENT_SOUTH_Z or mid.z < ABUTMENT_NORTH_Z
		for side: float in [-1.0, 1.0]:
			var low_a: float = -a.p.y - 0.4 if land else -DECK_T
			var low_b: float = -b.p.y - 0.4 if land else -DECK_T
			_side_wall(ctx, wall_key, a, b, side * e, low_a, low_b, side)
			if mid.y > 0.25:
				var pa: Vector3 = a.p + a.r * side * (e - 0.2) + Vector3(0.0, RoadMesher.CURB_H, 0.0)
				var pb: Vector3 = b.p + b.r * side * (e - 0.2) + Vector3(0.0, RoadMesher.CURB_H, 0.0)
				LandKit._fence_piece(ctx, rail, pa, pb, RAIL_H)
		if not land:
			var under: Vector3 = Vector3(0.0, -DECK_T, 0.0)
			ctx.solid.add_quad_auto(&"concrete_dark", a.p - a.r * e + under, b.p - b.r * e + under, b.p + b.r * e + under, a.p + a.r * e + under, Vector3.DOWN)
		elif absf(mid.z - ABUTMENT_SOUTH_Z) < PIECE_M or absf(mid.z - ABUTMENT_NORTH_Z) < PIECE_M:
			_abutment_face(ctx, wall_key, a, b, e)
		ctx.far_quad(a.p - a.r * e, b.p - b.r * e, b.p + b.r * e, a.p + a.r * e, Color(0.34, 0.34, 0.34, 0.0))
		for side2: float in [-1.0, 1.0]:
			var low: float = 0.0 if land else -DECK_T
			var y0a: Vector3 = a.p + a.r * side2 * e + Vector3(0.0, -a.p.y if land else low, 0.0)
			var y0b: Vector3 = b.p + b.r * side2 * e + Vector3(0.0, -b.p.y if land else low, 0.0)
			ctx.far_quad(y0a, y0b, b.p + b.r * side2 * e, a.p + a.r * side2 * e, Color(0.5, 0.48, 0.44, 0.0))


## Asphalt, median, markings, sidewalks and their collision between two frames.
static func _road_piece(ctx: ChunkContext, l: RoadNetwork.Link, a: RoadMesher.Frame, b: RoadMesher.Frame) -> void:
	var road: RoadNetwork.Road = l.road
	RoadMesher._surface_piece(ctx, road, a, b)
	if absf(a.p.y) <= 0.01 and absf(b.p.y) <= 0.01:
		ctx.col.add_quad(a.p - a.r * road.half, b.p - b.r * road.half, b.p + b.r * road.half, a.p + a.r * road.half)
	RoadMesher._markings(ctx, l, a, b)
	var h: float = road.half
	var e: float = h + road.sidewalk
	var up: Vector3 = Vector3(0.0, RoadMesher.CURB_H, 0.0)
	for side: float in [-1.0, 1.0]:
		if road.sidewalk < 0.05:
			continue
		RoadMesher._strip(ctx.flat, &"curb", a, b, side * h, side * (h + RoadMesher.CURB_W), RoadMesher.CURB_H, RoadMesher.CURB_H)
		RoadMesher._wall(ctx.flat, &"curb", a, b, side * h, 0.0, RoadMesher.CURB_H, -side)
		RoadMesher._strip(ctx.flat, &"sidewalk", a, b, side * (h + RoadMesher.CURB_W), side * e, RoadMesher.CURB_H, RoadMesher.CURB_H)
		ctx.col.add_quad(a.p + a.r * side * h + up, b.p + b.r * side * h + up, b.p + b.r * side * e + up, a.p + a.r * side * e + up)
		ctx.col.add_quad(a.p + a.r * side * h, b.p + b.r * side * h, b.p + b.r * side * h + up, a.p + a.r * side * h + up)


static func _side_wall(ctx: ChunkContext, key: StringName, a: RoadMesher.Frame, b: RoadMesher.Frame, o: float, low_a: float, low_b: float, face: float) -> void:
	var up: float = RoadMesher.CURB_H
	var p0: Vector3 = a.p + a.r * o + Vector3(0.0, low_a, 0.0)
	var p1: Vector3 = b.p + b.r * o + Vector3(0.0, low_b, 0.0)
	var p2: Vector3 = b.p + b.r * o + Vector3(0.0, up, 0.0)
	var p3: Vector3 = a.p + a.r * o + Vector3(0.0, up, 0.0)
	var uv: PackedVector2Array = PackedVector2Array([Vector2(p0.z, p0.y), Vector2(p1.z, p1.y), Vector2(p2.z, p2.y), Vector2(p3.z, p3.y)])
	ctx.solid.add_quad(key, p0, p1, p2, p3, a.r * face, uv, uv, Color(0.5, 0.5, 0.0, 0.3))
	ctx.col.add_quad(p0, p1, p2, p3)
	# A string course under the railing.
	var m: Vector3 = (p2 + p3) * 0.5
	var d: Vector3 = p2 - p3
	ctx.solid.add_box(&"concrete_light", Transform3D(Basis.looking_at(-d.normalized(), Vector3.UP), m + a.r * face * 0.06 + Vector3(0.0, -0.12, 0.0)), Vector3(0.22, 0.34, d.length() + 0.02))


static func _abutment_face(ctx: ChunkContext, key: StringName, a: RoadMesher.Frame, b: RoadMesher.Frame, e: float) -> void:
	for f: RoadMesher.Frame in [a, b]:
		var on_south: bool = absf(f.p.z - ABUTMENT_SOUTH_Z) < 0.2
		if not on_south and absf(f.p.z - ABUTMENT_NORTH_Z) > 0.2:
			continue
		var n: Vector3 = Vector3(0.0, 0.0, -1.0 if on_south else 1.0)
		var p0: Vector3 = Vector3(f.p.x - e, -0.3, f.p.z)
		var p1: Vector3 = Vector3(f.p.x + e, -0.3, f.p.z)
		var uv: PackedVector2Array = PackedVector2Array([Vector2(-e, 0), Vector2(e, 0), Vector2(e, f.p.y), Vector2(-e, f.p.y)])
		ctx.solid.add_quad(key, p0, p1, Vector3(p1.x, f.p.y, p1.z), Vector3(p0.x, f.p.y, p0.z), n, uv, uv, Color(0.5, 0.5, 0.0, 0.3))
		ctx.col.add_quad(p0, p1, Vector3(p1.x, f.p.y, p1.z), Vector3(p0.x, f.p.y, p0.z))


static func _pier(ctx: ChunkContext, key: StringName, c: Vector3, size: Vector2, top: float) -> void:
	if not ctx.owns(c):
		return
	var h: float = top - PIER_FOOT_Y
	var box: Vector3 = Vector3(size.x, h, size.y)
	var at: Vector3 = Vector3(c.x, PIER_FOOT_Y + h * 0.5, c.z)
	if MaterialPalette.facade_index(key) >= 0:
		CityBuildings.shell(ctx.solid, key, c.x - size.x * 0.5, c.x + size.x * 0.5, c.z - size.y * 0.5, c.z + size.y * 0.5, PIER_FOOT_Y, top, 6.0, 1,
				Color(0.5, 0.5, 0.0, 0.3), [false, false, false, false])
	else:
		ctx.solid.add_box(key, Transform3D(Basis.IDENTITY, at), box)
	ctx.solid.add_box(&"concrete_light", Transform3D(Basis.IDENTITY, Vector3(c.x, top - 0.2, c.z)), Vector3(size.x + 0.5, 0.5, size.y + 0.5))
	ctx.col.add_box(at, box)
	ctx.far_box(at, box, Color(0.48, 0.46, 0.42, 0.0))


# --- Harbor Bridge: concrete, two bascule piers with an operator's house ---------------------------------------------------

static func _harbor(ctx: ChunkContext) -> void:
	var x: float = CityPlan.HARBOR_BRIDGE_X
	if not ctx.touches(Rect2(x - 30.0, 1370.0, 60.0, 140.0)):
		return
	var y: float = CityPlan.BRIDGE_DECK_Y
	var w: float = (CityFrame.COAST_HALF + 2.4) * 2.0
	for z: float in [CityFrame.BASCULE_SOUTH_Z + 4.5, CityFrame.BASCULE_NORTH_Z - 4.5]:
		_pier(ctx, &"facade_concrete", Vector3(x, 0.0, z), Vector2(w + 3.0, 9.0), y - DECK_T)
	_pier(ctx, &"facade_concrete", Vector3(x, 0.0, 1494.0), Vector2(w - 3.0, 2.4), CityFrame.bridge_y(1494.0, CityFrame.FIRST_STREET_SOUTH_Z, false) - DECK_T)
	_pier(ctx, &"facade_concrete", Vector3(x, 0.0, 1386.0), Vector2(w - 3.0, 2.4), CityFrame.bridge_y(1386.0, CityFrame.FIRST_STREET_SOUTH_Z, false) - DECK_T)
	# Operator's houses beside the south-east and north-west corners of the opening.
	for spot: Array in [[x + w * 0.5 + 2.6, CityFrame.BASCULE_SOUTH_Z + 4.5], [x - w * 0.5 - 2.6, CityFrame.BASCULE_NORTH_Z - 4.5]]:
		var c: Vector3 = Vector3(spot[0], 0.0, spot[1])
		if not ctx.owns(c):
			continue
		ctx.solid.add_box(&"concrete_light", Transform3D(Basis.IDENTITY, Vector3(c.x, (y + PIER_FOOT_Y) * 0.5, c.z)), Vector3(5.2, y - PIER_FOOT_Y, 6.0))
		CityBuildings.shell(ctx.solid, &"facade_brick_dark", c.x - 2.3, c.x + 2.3, c.z - 2.6, c.z + 2.6, y, y + 4.2, 1.6, 1, Color(0.7, 0.45, 1.0, 0.31))
		CityBuildings.hip_roof(ctx.solid, &"copper_green", c.x - 2.3, c.x + 2.3, c.z - 2.6, c.z + 2.6, y + 4.2, 1.7, 0.5)
		ctx.col.add_box(Vector3(c.x, (y + 4.2 + PIER_FOOT_Y) * 0.5, c.z), Vector3(5.2, y + 4.2 - PIER_FOOT_Y, 6.0))
		ctx.far_box(Vector3(c.x, y * 0.5 + 2.6, c.z), Vector3(5.0, y + 5.0, 6.0), Color(0.3, 0.2, 0.17, 0.0))


# --- Liberty Bridge: stone arches, iron railing, old lanterns ------------------------------------------------------------

static func _liberty(ctx: ChunkContext) -> void:
	var x: float = CityPlan.LIBERTY_BRIDGE_X
	if not ctx.touches(Rect2(x - 20.0, 1340.0, 40.0, 220.0)):
		return
	var e: float = CityFrame.BRIDGE_LIBERTY_HALF + CityFrame.BRIDGE_WALK
	var piers: Array[float] = [1500.0, 1474.0, 1446.0, 1418.0, 1394.0, 1380.0]
	for i: int in piers.size():
		var z: float = piers[i]
		var top: float = _liberty_y(z) - DECK_T
		if i > 0 and i < piers.size() - 1:
			_pier(ctx, &"facade_stone_beige", Vector3(x, 0.0, z), Vector2(e * 2.0 + 2.4, 3.6), minf(top, 0.6))
		if i < piers.size() - 1:
			_arch(ctx, x, e, piers[i + 1], z)
	# Lanterns on stone posts along both railings.
	var lz: float = 1524.0
	while lz > 1366.0:
		for side: float in [-1.0, 1.0]:
			var at: Vector3 = Vector3(x + side * (e - 0.35), _liberty_y(lz) + RoadMesher.CURB_H, lz)
			if ctx.owns(at):
				ctx.solid.add_box(&"trim_stone", Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.7, 0.0)), Vector3(0.6, 1.4, 0.6))
				ctx.add_lamp(at + Vector3(0.0, 1.35, 0.0), 0.0, 1)
		lz -= 14.0


static func _liberty_y(z: float) -> float:
	return CityFrame.bridge_y(z, CityFrame.FIRST_STREET_SQ_Z, true)


## Side faces and vault of one arch between z0 and z1 (z0 < z1).
static func _arch(ctx: ChunkContext, x: float, e: float, z0: float, z1: float) -> void:
	var n: int = 8
	var spring: float = CityPlan.WATER_Y + 0.3
	for k: int in n:
		var ta: float = float(k) / float(n)
		var tb: float = float(k + 1) / float(n)
		var za: float = lerpf(z0 + 1.6, z1 - 1.6, ta)
		var zb: float = lerpf(z0 + 1.6, z1 - 1.6, tb)
		if not ctx.owns(Vector3(x, 0.0, (za + zb) * 0.5)):
			continue
		var top_a: float = _liberty_y(za) - DECK_T + 0.05
		var top_b: float = _liberty_y(zb) - DECK_T + 0.05
		var crown: float = maxf(_liberty_y((z0 + z1) * 0.5) - DECK_T - 0.7 - spring, 0.4)
		var ya: float = minf(spring + crown * sin(PI * ta), top_a)
		var yb: float = minf(spring + crown * sin(PI * tb), top_b)
		for side: float in [-1.0, 1.0]:
			var sx: float = x + side * (e - 0.05)
			var uv: PackedVector2Array = PackedVector2Array([Vector2(za, ya), Vector2(zb, yb), Vector2(zb, top_b), Vector2(za, top_a)])
			ctx.solid.add_quad(&"facade_stone_beige", Vector3(sx, ya, za), Vector3(sx, yb, zb), Vector3(sx, top_b, zb), Vector3(sx, top_a, za), Vector3(side, 0.0, 0.0), uv, uv, Color(0.5, 0.5, 0.0, 0.3))
			var rim: Vector3 = Vector3(0.0, yb - ya, zb - za)
			ctx.solid.add_box(&"trim_stone", Transform3D(Basis.looking_at(-rim.normalized(), Vector3.UP), Vector3(sx + side * 0.08, (ya + yb) * 0.5 + 0.15, (za + zb) * 0.5)), Vector3(0.25, 0.5, rim.length() + 0.05))
		ctx.solid.add_quad_auto(&"concrete_dark", Vector3(x - e, ya, za), Vector3(x + e, ya, za), Vector3(x + e, yb, zb), Vector3(x - e, yb, zb), Vector3.DOWN)


# --- East Bridge: riveted steel truss, the freight line on the upper deck -------------------------------------------------

static func _beam(ctx: ChunkContext, key: StringName, a: Vector3, b: Vector3, w: float, h: float) -> void:
	var m: Vector3 = (a + b) * 0.5
	if not ctx.owns(m):
		return
	var d: Vector3 = b - a
	var up: Vector3 = Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT
	ctx.solid.add_box(key, Transform3D(Basis.looking_at(-d.normalized(), up), m), Vector3(w, h, d.length()), Color.WHITE, false)


static func _east(ctx: ChunkContext) -> void:
	if not ctx.touches(Rect2(TRUSS_X0 - 4.0, TRUSS_Z0 - 10.0, TRUSS_X1 - TRUSS_X0 + 8.0, TRUSS_Z1 - TRUSS_Z0 + 20.0)):
		return
	var key: StringName = &"steel_rust"
	var bottom: float = 1.6
	var step: float = (TRUSS_Z1 - TRUSS_Z0) / float(TRUSS_PANELS)
	for x: float in [TRUSS_X0, TRUSS_X1]:
		for k: int in TRUSS_PANELS + 1:
			var z: float = TRUSS_Z0 + step * float(k)
			var low: float = maxf(_east_y(z) - 1.6, bottom)
			_beam(ctx, key, Vector3(x, low, z), Vector3(x, TRUSS_TOP_Y, z), 0.5, 0.42)
			if k == TRUSS_PANELS:
				continue
			var z1: float = z + step
			var low1: float = maxf(_east_y(z1) - 1.6, bottom)
			_beam(ctx, key, Vector3(x, low, z), Vector3(x, low1, z1), 0.6, 0.6)
			_beam(ctx, key, Vector3(x, TRUSS_TOP_Y, z), Vector3(x, TRUSS_TOP_Y, z1), 0.6, 0.7)
			var up_first: bool = k < TRUSS_PANELS / 2
			_beam(ctx, key, Vector3(x, low if up_first else TRUSS_TOP_Y, z), Vector3(x, TRUSS_TOP_Y if up_first else low1, z1), 0.34, 0.34)
			# Rivet plates at the joints.
			if ctx.owns(Vector3(x, 0.0, z)):
				for py: float in [low, TRUSS_TOP_Y]:
					ctx.solid.add_box(&"steel_grey", Transform3D(Basis.IDENTITY, Vector3(x, py, z)), Vector3(0.7, 1.3, 1.6))
			if ctx.owns(Vector3(x, 0.0, (z + z1) * 0.5)):
				ctx.far_box(Vector3(x, (low + TRUSS_TOP_Y) * 0.5, (z + z1) * 0.5), Vector3(0.6, TRUSS_TOP_Y - low, 0.5), Color(0.36, 0.22, 0.15, 0.0))
				ctx.col.add_box(Vector3(x, (low + TRUSS_TOP_Y) * 0.5, z), Vector3(0.6, TRUSS_TOP_Y - low, 0.6))
	for k2: int in TRUSS_PANELS + 1:
		var z2: float = TRUSS_Z0 + step * float(k2)
		_beam(ctx, key, Vector3(TRUSS_X0, TRUSS_TOP_Y - 0.1, z2), Vector3(TRUSS_X1, TRUSS_TOP_Y - 0.1, z2), 0.5, 0.7)
		_beam(ctx, key, Vector3(TRUSS_X0, _east_y(z2) - 1.3, z2), Vector3(TRUSS_X1, _east_y(z2) - 1.3, z2), 0.5, 0.8)
	# Upper deck under the track: planks on stringers.
	for sx: float in [-1.6, 1.6]:
		_long_beam(ctx, key, 2412.0 + sx, TRUSS_TOP_Y + 0.35, 0.5, 0.6)
	_long_beam(ctx, &"wood_dark", 2412.0, TRUSS_TOP_Y + 0.55, 4.6, 0.14)
	for z3: float in [1500.0, 1470.0, 1440.0, 1410.0, 1380.0]:
		_pier(ctx, &"facade_stone_grey", Vector3((TRUSS_X0 + TRUSS_X1) * 0.5, 0.0, z3), Vector2(TRUSS_X1 - TRUSS_X0 + 1.0, 3.0), maxf(_east_y(z3) - 1.7, bottom))
	if ctx.owns(Vector3(2412.0, 0.0, 1440.0)):
		for z4: float in [TRUSS_Z0 + 2.0, (TRUSS_Z0 + TRUSS_Z1) * 0.5, TRUSS_Z1 - 2.0]:
			ctx.solid.add_sphere(&"light_red", Vector3(TRUSS_X0, TRUSS_TOP_Y + 0.7, z4), Vector3(0.22, 0.22, 0.22), 4, 6)


static func _long_beam(ctx: ChunkContext, key: StringName, x: float, y: float, w: float, h: float) -> void:
	var z: float = TRUSS_Z0
	while z < TRUSS_Z1 - 0.1:
		_beam(ctx, key, Vector3(x, y, z), Vector3(x, y, minf(z + 31.0, TRUSS_Z1)), w, h)
		z += 31.0


static func _east_y(z: float) -> float:
	return CityFrame.bridge_y(z, CityFrame.FIRST_STREET_SOUTH_Z, false)

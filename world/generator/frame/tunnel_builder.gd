class_name TunnelBuilder
extends RefCounted
## The river tunnel: open ramps with retaining walls, two portals, a tiled tube with orange lights under the river.

const WALL: float = 0.6
const CLEAR_M: float = 5.2
const ROOF_MAX_Y: float = -0.35
const PORTAL_SOUTH_Z: float = 1556.0
const PORTAL_NORTH_Z: float = 1170.0
const PARAPET_H: float = 1.05
const LIGHT_STEP_M: float = 9.0


static func build(ctx: ChunkContext, net: RoadNetwork) -> void:
	for l: RoadNetwork.Link in net.links:
		if l.road.tunnel and ctx.touches(RoadMesher._link_rect(l).grow(3.0)):
			_link(ctx, l)


static func _covered(z: float) -> bool:
	return z < PORTAL_SOUTH_Z and z > PORTAL_NORTH_Z


## Ceiling height at z.
static func ceiling_y(z: float) -> float:
	return minf(CityFrame.tunnel_y(z) + CLEAR_M, ROOF_MAX_Y)


static func _link(ctx: ChunkContext, l: RoadNetwork.Link) -> void:
	var road: RoadNetwork.Road = l.road
	var st: PackedFloat32Array = BridgeBuilder._stations(l, [PORTAL_SOUTH_Z, PORTAL_NORTH_Z, CityFrame.TUNNEL_RAMP_SOUTH_Z, CityFrame.TUNNEL_RAMP_NORTH_Z])
	var h: float = road.half
	for k: int in st.size() - 1:
		if st[k + 1] - st[k] < 0.05:
			continue
		var a: RoadMesher.Frame = RoadMesher.frame_at(l, st[k])
		var b: RoadMesher.Frame = RoadMesher.frame_at(l, st[k + 1])
		var mid: Vector3 = (a.p + b.p) * 0.5
		if not ctx.owns(mid):
			continue
		RoadMesher._surface_piece(ctx, road, a, b)
		if absf(a.p.y) <= 0.01 and absf(b.p.y) <= 0.01:
			ctx.col.add_quad(a.p - a.r * h, b.p - b.r * h, b.p + b.r * h, a.p + a.r * h)
		RoadMesher._markings(ctx, l, a, b)
		var under: bool = _covered(mid.z)
		var level: bool = mid.z > CityFrame.TUNNEL_RAMP_SOUTH_Z or mid.z < CityFrame.TUNNEL_RAMP_NORTH_Z
		for side: float in [-1.0, 1.0]:
			# A narrow raised curb, then the wall.
			RoadMesher._strip(ctx.flat, &"concrete", a, b, side * h, side * (h + WALL), 0.12, 0.12)
			RoadMesher._wall(ctx.flat, &"curb", a, b, side * h, 0.0, 0.12, -side)
			if level:
				continue
			var top_a: float = (ceiling_y(a.p.z) - a.p.y) if under else (PARAPET_H - a.p.y)
			var top_b: float = (ceiling_y(b.p.z) - b.p.y) if under else (PARAPET_H - b.p.y)
			_wall(ctx, a, b, side, h + WALL, top_a, top_b, under)
		if under:
			_roof(ctx, a, b, h + WALL)
	for z: float in [PORTAL_SOUTH_Z, PORTAL_NORTH_Z]:
		if ctx.owns(Vector3(CityPlan.TUNNEL_X, 0.0, z + (0.5 if z > 1400.0 else -0.5))) and l.index >= 0:
			_portal(ctx, z, 1.0 if z > 1400.0 else -1.0, h + WALL)
	_lights(ctx, h)


static func _wall(ctx: ChunkContext, a: RoadMesher.Frame, b: RoadMesher.Frame, side: float, o: float, top_a: float, top_b: float, under: bool) -> void:
	var up: Vector3 = Vector3.UP
	var p0: Vector3 = a.p + a.r * side * o
	var p1: Vector3 = b.p + b.r * side * o
	var p2: Vector3 = p1 + up * top_b
	var p3: Vector3 = p0 + up * top_a
	var n: Vector3 = -a.r * side
	# Pale tiles inside, concrete outside.
	var key: StringName = &"facade_plaster_white" if under else &"facade_concrete"
	var uv: PackedVector2Array = PackedVector2Array([Vector2(p0.z, p0.y), Vector2(p1.z, p1.y), Vector2(p2.z, p2.y), Vector2(p3.z, p3.y)])
	ctx.solid.add_quad(key, p0, p1, p2, p3, n, uv, uv, Color(0.5, 0.5, 0.0, 0.3))
	ctx.col.add_quad(p0, p1, p2, p3)
	if under:
		var m: Vector3 = (p0 + p1) * 0.5 + up * 1.1 + n * 0.03
		ctx.solid.add_box(&"steel_yellow", Transform3D(Basis.looking_at(-(p1 - p0).normalized(), up), m), Vector3(0.05, 0.22, p0.distance_to(p1)))
		return
	# Parapet above the street: outer face and cap.
	var g0: Vector3 = Vector3(p0.x, 0.0, p0.z)
	var g1: Vector3 = Vector3(p1.x, 0.0, p1.z)
	var off: Vector3 = a.r * side * 0.35
	var uv2: PackedVector2Array = PackedVector2Array([Vector2(g0.z, 0.0), Vector2(g1.z, 0.0), Vector2(g1.z, PARAPET_H), Vector2(g0.z, PARAPET_H)])
	ctx.solid.add_quad(&"facade_concrete", g0 + off, g1 + off, g1 + off + up * PARAPET_H, g0 + off + up * PARAPET_H, -n, uv2, uv2, Color(0.5, 0.5, 0.0, 0.3))
	var cap: Vector3 = (g0 + g1) * 0.5 + off * 0.5 + up * (PARAPET_H + 0.05)
	ctx.solid.add_box(&"concrete_light", Transform3D(Basis.IDENTITY, cap), Vector3(0.6, 0.12, absf(p1.z - p0.z)))
	ctx.col.add_box(cap - up * (PARAPET_H * 0.5), Vector3(0.36, PARAPET_H + 0.1, absf(p1.z - p0.z)))


static func _roof(ctx: ChunkContext, a: RoadMesher.Frame, b: RoadMesher.Frame, o: float) -> void:
	var ya: float = ceiling_y(a.p.z)
	var yb: float = ceiling_y(b.p.z)
	var x: float = a.p.x
	ctx.solid.add_quad_auto(&"concrete_dark", Vector3(x - o, ya, a.p.z), Vector3(x + o, ya, a.p.z), Vector3(x + o, yb, b.p.z), Vector3(x - o, yb, b.p.z), Vector3.DOWN)
	# The upper side, never seen: it keeps the sun out (shadow caster).
	ctx.solid.add_quad_auto(&"concrete_dark", Vector3(x - o - 0.3, ya + 0.12, a.p.z), Vector3(x + o + 0.3, ya + 0.12, a.p.z), Vector3(x + o + 0.3, yb + 0.12, b.p.z), Vector3(x - o - 0.3, yb + 0.12, b.p.z), Vector3.UP)
	# Ribs of the tube.
	if int(absf(a.p.z) / 12.0) != int(absf(b.p.z) / 12.0):
		ctx.solid.add_box(&"concrete_light", Transform3D(Basis.IDENTITY, Vector3(x, ya - 0.12, a.p.z)), Vector3(o * 2.0, 0.24, 0.5), Color.WHITE, false)


static func _lights(ctx: ChunkContext, h: float) -> void:
	var z: float = PORTAL_NORTH_Z + 4.0
	while z < PORTAL_SOUTH_Z - 2.0:
		var at: Vector3 = Vector3(CityPlan.TUNNEL_X, ceiling_y(z) - 0.35, z)
		if ctx.owns(at):
			for sx: float in [-1.0, 1.0]:
				ctx.solid.add_box(&"light_orange", Transform3D(Basis.IDENTITY, at + Vector3(sx * (h * 0.55), 0.0, 0.0)), Vector3(0.35, 0.12, 2.2), Color.WHITE, false)
			if int(z / LIGHT_STEP_M) % 2 == 0:
				ctx.add_light(at)
		z += LIGHT_STEP_M


## Head wall over the opening, with a stone frame and the tunnel's name. out = +1 when the ramp lies toward +z.
static func _portal(ctx: ChunkContext, z: float, out: float, o: float) -> void:
	var x: float = CityPlan.TUNNEL_X
	var y: float = ceiling_y(z)
	var top: float = PARAPET_H + 0.35
	var mid: Vector3 = Vector3(x, (y + top) * 0.5, z + out * 0.2)
	ctx.solid.add_box(&"trim_stone", Transform3D(Basis.IDENTITY, mid), Vector3(o * 2.0 + 1.4, top - y, 0.6), Color.WHITE, false)
	ctx.col.add_box(mid, Vector3(o * 2.0 + 1.4, top - y, 0.7))
	for sx: float in [-1.0, 1.0]:
		var low: float = CityFrame.tunnel_y(z)
		ctx.solid.add_box(&"trim_stone", Transform3D(Basis.IDENTITY, Vector3(x + sx * (o - 0.05), (low + top) * 0.5, z + out * 0.25)), Vector3(0.7, top - low, 0.8))
	ctx.solid.add_box(&"light_orange", Transform3D(Basis.IDENTITY, Vector3(x, y - 0.1, z + out * 0.55)), Vector3(4.0, 0.12, 0.12))
	ctx.add_board("CITY_ROAD_TUNNEL", Vector3(x, top - 0.55, z + out * 0.52), 0.0 if out > 0.0 else PI, Vector2(6.4, 0.8), &"highway")
	ctx.far_box(Vector3(x, 0.8, z), Vector3(o * 2.0 + 1.4, 1.6, 1.0), Color(0.6, 0.56, 0.48, 0.0))

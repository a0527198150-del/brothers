class_name RoadMesher
extends RefCounted
## Builds the roads of one chunk from the CityRoadNet: road strips with lane markings, medians, curbs, sidewalks,
## shoulders, guard rails and viaducts, and the junctions (asphalt pad, rounded curb corners, corner sidewalks,
## crosswalks, stop lines). A piece belongs to the chunk of its middle.

const CURB_H: float = 0.15
const CURB_W: float = 0.25
const LIFT: float = 0.012
const LINE_W: float = 0.12
const DASH_M: float = 3.0
const DASH_GAP_M: float = 6.0
const STRIPE_W: float = 0.55
const STRIPE_GAP: float = 0.55
const PARKING_LINE: float = 3.6
const TILE: float = 125.0
const PATH_PIECE_M: float = 12.0
const EMBANK_M: float = 0.3
const PILLAR_FROM_M: float = 3.0
const PILLAR_STEP_M: float = 24.0
const PARAPET_H: float = 0.95
const DECK_THICK: float = 0.9
const SKIRT_W: float = 4.0
const CORNER_STEPS: int = 5
const DISC_STEPS: int = 20
## Surfaces with painted lines.
const PAINTED: Array[StringName] = [&"asphalt", &"asphalt_new", &"asphalt_old", &"concrete"]


## Cross-section frame of a road at one station.
class Frame:
	var p: Vector3 = Vector3.ZERO
	var r: Vector3 = Vector3.RIGHT
	var s: float = 0.0
	var ground: float = 0.0


static func build(ctx: ChunkContext, net: CityRoadNet) -> void:
	for l: CityRoadNet.Link in net.links:
		if l.road.no_mesh:
			continue
		if ctx.touches(_link_rect(l)):
			_link(ctx, l)
	for n: CityRoadNet.RoadNode in net.nodes:
		if ctx.owns(n.pos) and n.arms.size() > 0:
			_node(ctx, net, n)


## Tracks and lanes lie on earthworks: the terrain is raised or cut to meet them instead of walls and pillars.
static func is_earth(road: CityRoadNet.Road) -> bool:
	return road.kind == CityRoadNet.KIND_TRACK or road.kind == CityRoadNet.KIND_LANE


static func _raised(road: CityRoadNet.Road, a: Frame, b: Frame) -> float:
	return 0.0 if is_earth(road) else maxf(a.p.y - a.ground, b.p.y - b.ground)


static func _link_rect(l: CityRoadNet.Link) -> Rect2:
	var b: Rect2 = Rect2(l.pts[0].x, l.pts[0].z, 0.0, 0.0)
	for p: Vector3 in l.pts:
		b = b.expand(Vector2(p.x, p.z))
	return b.grow(l.road.half + l.road.sidewalk + 2.0)


# --- Links -----------------------------------------------------------------------------------------------------------

## Stations where a link is cut: tile borders for straight streets, every few metres on curves and slopes.
static func stations(l: CityRoadNet.Link) -> PackedFloat32Array:
	var a: float = l.cut_a
	var b: float = l.length - l.cut_b
	var out: PackedFloat32Array = PackedFloat32Array([a])
	if b - a < 0.2:
		return PackedFloat32Array()
	if l.pts.size() == 2 and absf(l.pts[0].y) < 0.01 and absf(l.pts[1].y) < 0.01:
		var along_x: bool = absf(l.pts[1].x - l.pts[0].x) > absf(l.pts[1].z - l.pts[0].z)
		var w0: float = l.pts[0].x if along_x else l.pts[0].z
		var w1: float = l.pts[1].x if along_x else l.pts[1].z
		var step: float = signf(w1 - w0)
		var k: float = floorf(w0 / TILE) + (1.0 if step > 0.0 else 0.0)
		while true:
			var s: float = (k * TILE - w0) * step
			if s > b - 0.05:
				break
			if s > a + 0.05:
				out.append(s)
			k += step
	else:
		for s2: float in l.cum:
			if s2 > a + 0.3 and s2 < b - 0.3:
				var last: float = out[out.size() - 1]
				while s2 - last > PATH_PIECE_M:
					last += PATH_PIECE_M
					out.append(last)
				if s2 - out[out.size() - 1] > 0.3:
					out.append(s2)
		while b - out[out.size() - 1] > PATH_PIECE_M:
			out.append(out[out.size() - 1] + PATH_PIECE_M)
	out.append(b)
	return out


static func frame_at(l: CityRoadNet.Link, s: float) -> Frame:
	var f: Frame = Frame.new()
	f.s = s
	f.p = l.point_at(s)
	var d0: Vector3 = l.dir_at(maxf(s - 0.05, 0.0))
	var d1: Vector3 = l.dir_at(minf(s + 0.05, l.length))
	var d: Vector3 = d0 + d1
	d.y = 0.0
	d = d.normalized()
	# Right of the direction of travel (x east, z south: right of +X is +Z).
	f.r = Vector3(-d.z, 0.0, d.x)
	f.ground = CityPlan.ground_height(f.p.x, f.p.z)
	return f


## A quad between two frames from side offset o0 to o1 (right positive), at heights y0 / y1 above the road.
static func _strip(mb: WorldMeshBuilder, key: StringName, a: Frame, b: Frame, o0: float, o1: float, y0: float = 0.0,
		y1: float = 0.0, color: Color = Color.WHITE) -> void:
	var p0: Vector3 = a.p + a.r * o0 + Vector3(0.0, y0, 0.0)
	var p1: Vector3 = b.p + b.r * o0 + Vector3(0.0, y0, 0.0)
	var p2: Vector3 = b.p + b.r * o1 + Vector3(0.0, y1, 0.0)
	var p3: Vector3 = a.p + a.r * o1 + Vector3(0.0, y1, 0.0)
	var n: Vector3 = (p1 - p0).cross(p3 - p0)
	if n.y < 0.0:
		n = -n
	mb.add_quad_auto(key, p0, p1, p2, p3, n.normalized() if n.length_squared() > 0.0 else Vector3.UP, color)


## Upright quad (curb faces, walls) at side offset [param o] between two frames, facing side [param face].
static func _wall(mb: WorldMeshBuilder, key: StringName, a: Frame, b: Frame, o: float, y0: float, y1: float,
		face: float, y0b: float = INF) -> void:
	var low_b: float = y0 if y0b == INF else y0b
	var up: Vector3 = Vector3.UP
	mb.add_quad_auto(key, a.p + a.r * o + up * y0, b.p + b.r * o + up * low_b, b.p + b.r * o + up * y1,
			a.p + a.r * o + up * y1, ((a.r + b.r) * 0.5 * face).normalized())


static func _link(ctx: ChunkContext, l: CityRoadNet.Link) -> void:
	var road: CityRoadNet.Road = l.road
	var st: PackedFloat32Array = stations(l)
	var straight: bool = l.pts.size() == 2 and road.axis >= 0
	for k: int in st.size() - 1:
		var a: Frame = frame_at(l, st[k])
		var b: Frame = frame_at(l, st[k + 1])
		if not ctx.owns((a.p + b.p) * 0.5):
			continue
		_surface_piece(ctx, road, a, b)
		_markings(ctx, l, a, b)
		for side: float in [-1.0, 1.0]:
			if road.sidewalk > 0.05:
				_sidewalk(ctx, road, a, b, side, straight)
			elif road.shoulder > 0.0:
				_shoulder(ctx, road, a, b, side)
			_guard(ctx, road, a, b, side)
		_far(ctx, road, a, b)
	if not straight and not is_earth(road):
		_pillars(ctx, l)


## The piece reaches into the neighbour chunk, whose ground may be a terrain mesh that dips under roads.
static func _leaves(ctx: ChunkContext, a: Frame, b: Frame, e: float) -> bool:
	var r: Rect2 = ctx.rect.grow(-0.01)
	for f: Frame in [a, b]:
		for side: float in [-1.0, 1.0]:
			var p: Vector3 = f.p + f.r * side * e
			if not r.has_point(Vector2(p.x, p.z)):
				return true
	return false


static func _surface_piece(ctx: ChunkContext, road: CityRoadNet.Road, a: Frame, b: Frame) -> void:
	var h: float = road.half
	if road.median > 0.45:
		_strip(ctx.flat, road.surface, a, b, -h, -road.median)
		_strip(ctx.flat, road.surface, a, b, road.median, h)
		_median(ctx, road, a, b)
	else:
		_strip(ctx.flat, road.surface, a, b, -h, h)
	if ctx.terrain or _leaves(ctx, a, b, h) or (road.axis < 0 and (absf(a.p.y) > 0.01 or absf(b.p.y) > 0.01)):
		ctx.col.add_quad(a.p - a.r * h, b.p - b.r * h, b.p + b.r * h, a.p + a.r * h)


static func _median(ctx: ChunkContext, road: CityRoadNet.Road, a: Frame, b: Frame) -> void:
	var m: float = road.median
	var top: StringName = &"grass" if road.trees else &"curb"
	_strip(ctx.flat, &"curb", a, b, -m, -m + CURB_W, CURB_H, CURB_H)
	_strip(ctx.flat, &"curb", a, b, m - CURB_W, m, CURB_H, CURB_H)
	if m > CURB_W + 0.05:
		_strip(ctx.flat, top, a, b, -m + CURB_W, m - CURB_W, CURB_H, CURB_H)
	_wall(ctx.flat, &"curb", a, b, -m, 0.0, CURB_H, -1.0)
	_wall(ctx.flat, &"curb", a, b, m, 0.0, CURB_H, 1.0)
	if road.axis >= 0:
		ctx.col.add_box_between(a.p - a.r * m, b.p + b.r * m + Vector3(0.0, CURB_H, 0.0))
	else:
		var up: Vector3 = Vector3(0.0, CURB_H, 0.0)
		ctx.col.add_quad(a.p - a.r * m + up, b.p - b.r * m + up, b.p + b.r * m + up, a.p + a.r * m + up)


static func _dashes(ctx: ChunkContext, l: CityRoadNet.Link, s0: float, s1: float, o: float, key: StringName) -> void:
	var period: float = DASH_M + DASH_GAP_M
	var t: float = floorf(s0 / period) * period
	while t < s1:
		var x0: float = maxf(t, s0)
		var x1: float = minf(t + DASH_M, s1)
		if x1 - x0 > 0.3:
			_strip(ctx.flat, key, frame_at(l, x0), frame_at(l, x1), o - LINE_W * 0.5, o + LINE_W * 0.5, LIFT, LIFT)
		t += period


static func _markings(ctx: ChunkContext, l: CityRoadNet.Link, a: Frame, b: Frame) -> void:
	var road: CityRoadNet.Road = l.road
	if not PAINTED.has(road.surface) or not road.cars or road.kind == CityRoadNet.KIND_LANE:
		return
	var m: float = road.median
	if m > 0.45:
		for sg: float in [-1.0, 1.0]:
			_strip(ctx.flat, &"paint_yellow", a, b, sg * (m + 0.22) - LINE_W * 0.5, sg * (m + 0.22) + LINE_W * 0.5, LIFT, LIFT)
	else:
		var gap: float = maxf(m, 0.12)
		for off: float in [-gap, gap]:
			_strip(ctx.flat, &"paint_yellow", a, b, off - LINE_W * 0.5, off + LINE_W * 0.5, LIFT, LIFT)
	for sg2: float in [-1.0, 1.0]:
		for k: int in range(1, road.lanes):
			var o: float = (road.lane_offset(k - 1) + road.lane_offset(k)) * 0.5
			_dashes(ctx, l, a.s, b.s, sg2 * o, &"paint_white")
		if road.parking:
			_dashes(ctx, l, a.s, b.s, sg2 * PARKING_LINE, &"paint_white")
		elif road.sidewalk < 0.1:
			var e: float = sg2 * (road.half - 0.35)
			_strip(ctx.flat, &"paint_white", a, b, e - LINE_W * 0.6, e + LINE_W * 0.6, LIFT, LIFT)


static func _sidewalk(ctx: ChunkContext, road: CityRoadNet.Road, a: Frame, b: Frame, side: float, straight: bool) -> void:
	var h: float = road.half
	var e: float = h + road.sidewalk
	var alley: bool = not road.cars
	var top: StringName = &"sidewalk"
	if road.surface == &"cobble":
		top = &"plaza"
	if alley:
		return
	_strip(ctx.flat, &"curb", a, b, side * h, side * (h + CURB_W), CURB_H, CURB_H)
	_wall(ctx.flat, &"curb", a, b, side * h, 0.0, CURB_H, -side)
	_strip(ctx.flat, top, a, b, side * (h + CURB_W), side * e, CURB_H, CURB_H)
	if straight:
		ctx.col.add_box_between(a.p + a.r * side * h, b.p + b.r * side * e + Vector3(0.0, CURB_H, 0.0))
		return
	var up: Vector3 = Vector3(0.0, CURB_H, 0.0)
	ctx.col.add_quad(a.p + a.r * side * h + up, b.p + b.r * side * h + up, b.p + b.r * side * e + up, a.p + a.r * side * e + up)
	ctx.col.add_quad(a.p + a.r * side * h, b.p + b.r * side * h, b.p + b.r * side * h + up, a.p + a.r * side * h + up)
	_skirt(ctx, road, a, b, side, e, CURB_H, &"concrete")


## Gravel shoulder; on uneven ground a skirt runs from its edge into the terrain, on viaducts a deck edge.
static func _shoulder(ctx: ChunkContext, road: CityRoadNet.Road, a: Frame, b: Frame, side: float) -> void:
	var h: float = road.half
	var e: float = h + road.shoulder
	var high: float = _raised(road, a, b)
	var key: StringName = &"gravel" if high < EMBANK_M and road.kind != CityRoadNet.KIND_HIGHWAY else &"concrete"
	if road.surface == &"dirt" or road.surface == &"gravel":
		key = _bank_key(a.p)
	if road.axis >= 0 or (absf(a.p.y) < 0.02 and absf(b.p.y) < 0.02):
		_strip(ctx.flat, key, a, b, side * h, side * e, -0.004, -0.004)
		if ctx.terrain or _leaves(ctx, a, b, e):
			ctx.col.add_quad(a.p + a.r * side * h, b.p + b.r * side * h, b.p + b.r * side * e, a.p + a.r * side * e)
		return
	_strip(ctx.flat, key, a, b, side * h, side * e, 0.0, 0.0)
	ctx.col.add_quad(a.p + a.r * side * h, b.p + b.r * side * h, b.p + b.r * side * e, a.p + a.r * side * e)
	_skirt(ctx, road, a, b, side, e, 0.0, _bank_key(a.p))


## Ground beside a country road: dry grass, bare gravel in the quarry.
static func _bank_key(p: Vector3) -> StringName:
	return &"gravel" if Vector2(p.x, p.z).distance_to(CityPlan.QUARRY_CENTER) < CityPlan.QUARRY_RADIUS else &"dry_grass"


static func _skirt(ctx: ChunkContext, road: CityRoadNet.Road, a: Frame, b: Frame, side: float, e: float, top_y: float,
		key: StringName) -> void:
	var ga: float = a.p.y - CityPlan.ground_height((a.p + a.r * side * e).x, (a.p + a.r * side * e).z)
	var gb: float = b.p.y - CityPlan.ground_height((b.p + b.r * side * e).x, (b.p + b.r * side * e).z)
	var high: float = _raised(road, a, b)
	if high < EMBANK_M:
		# Follows the ground: a grass bank down (or up) to the terrain mesh.
		var p0: Vector3 = a.p + a.r * side * e + Vector3(0.0, top_y, 0.0)
		var p1: Vector3 = b.p + b.r * side * e + Vector3(0.0, top_y, 0.0)
		var q0: Vector3 = a.p + a.r * side * (e + SKIRT_W)
		var q1: Vector3 = b.p + b.r * side * (e + SKIRT_W)
		q0.y = (a.p.y if is_earth(road) else minf(CityPlan.ground_height(q0.x, q0.z), a.p.y + 2.5)) - 0.5
		q1.y = (b.p.y if is_earth(road) else minf(CityPlan.ground_height(q1.x, q1.z), b.p.y + 2.5)) - 0.5
		var n: Vector3 = (p1 - p0).cross(q0 - p0)
		n = -n if n.y < 0.0 else n
		ctx.flat.add_quad_auto(key, p0, p1, q1, q0, n.normalized())
		return
	# A raised road: concrete side, closed down to the ground on low ramps, a deck edge higher up.
	var closed: bool = high < PILLAR_FROM_M
	var bottom_a: float = -ga - 0.3 if closed else -DECK_THICK
	var bottom_b: float = -gb - 0.3 if closed else -DECK_THICK
	_wall(ctx.solid, &"concrete_light", a, b, side * e, bottom_a, top_y, side, bottom_b)
	if not closed and side > 0.0:
		var under0: Vector3 = Vector3(0.0, -DECK_THICK, 0.0)
		ctx.solid.add_quad_auto(&"concrete_dark", a.p - a.r * e + under0, b.p - b.r * e + under0, b.p + b.r * e + under0,
				a.p + a.r * e + under0, Vector3.DOWN)


static func _guard(ctx: ChunkContext, road: CityRoadNet.Road, a: Frame, b: Frame, side: float) -> void:
	var high: float = _raised(road, a, b)
	var e: float = road.half + maxf(road.shoulder - 0.35, 0.3) if road.sidewalk < 0.1 else road.half + road.sidewalk - 0.2
	var want: bool = road.guard_rail == &"both" or (road.guard_rail == &"right" and side > 0.0) \
			or (road.guard_rail == &"left" and side < 0.0)
	var length: float = a.p.distance_to(b.p)
	if length < 0.5:
		return
	var mid: Vector3 = (a.p + b.p) * 0.5 + (a.r + b.r) * 0.5 * side * e
	var dir: Vector3 = ((b.p + b.r * side * e) - (a.p + a.r * side * e))
	var run: float = dir.length()
	var basis: Basis = Basis.looking_at(-dir.normalized(), Vector3.UP)
	if high >= EMBANK_M:
		# Concrete parapet on ramps and viaducts.
		var e2: float = road.half + road.shoulder + road.sidewalk - 0.14
		var mid2: Vector3 = (a.p + b.p) * 0.5 + (a.r + b.r) * 0.5 * side * e2
		ctx.solid.add_box(&"concrete_light", Transform3D(basis, mid2 + Vector3(0.0, PARAPET_H * 0.5, 0.0)), Vector3(0.28, PARAPET_H, run + 0.05))
		ctx.col.add_box(mid2 + Vector3(0.0, 0.6, 0.0), Vector3(0.3, 1.6, run + 0.1), atan2(dir.x, dir.z))
		return
	if not want:
		return
	ctx.solid.add_box(&"metal_grey", Transform3D(basis, mid + Vector3(0.0, 0.62, 0.0)), Vector3(0.07, 0.3, run + 0.05))
	var posts: int = maxi(1, roundi(run / 4.0))
	for k: int in posts:
		var t: float = (float(k) + 0.5) / float(posts)
		var at: Vector3 = (a.p + a.r * side * (e + 0.08)).lerp(b.p + b.r * side * (e + 0.08), t)
		ctx.solid.add_box(&"metal_grey", Transform3D(basis, at + Vector3(0.0, 0.38, 0.0)), Vector3(0.09, 0.76, 0.12))
	ctx.col.add_box(mid + Vector3(0.0, 0.45, 0.0), Vector3(0.22, 0.95, run), atan2(dir.x, dir.z))


static func _pillars(ctx: ChunkContext, l: CityRoadNet.Link) -> void:
	var s: float = PILLAR_STEP_M * 0.5
	while s < l.length:
		var f: Frame = frame_at(l, s)
		s += PILLAR_STEP_M
		var foot: float = f.ground
		if CityFrame.is_water(f.p.x, f.p.z):
			foot = BridgeBuilder.PIER_FOOT_Y
		var high: float = f.p.y - foot
		if f.p.y - f.ground < PILLAR_FROM_M or not ctx.owns(f.p):
			continue
		var top: float = f.p.y - DECK_THICK
		var yaw: float = atan2(f.r.x, f.r.z) - PI * 0.5
		var b: Basis = Basis(Vector3.UP, yaw)
		var w: float = (l.road.half + l.road.shoulder) * 2.0
		ctx.solid.add_box(&"concrete_light", Transform3D(b, Vector3(f.p.x, top - 0.55, f.p.z)), Vector3(w - 0.6, 1.1, 1.5))
		for sg: float in [-1.0, 1.0]:
			var at: Vector3 = Vector3(f.p.x, foot, f.p.z) + f.r * sg * w * 0.27
			var h: float = top - 1.0 - foot
			ctx.solid.add_cylinder(&"concrete_light", at, 0.75, 0.75, h, 10)
			ctx.solid.add_box(&"concrete_dark", Transform3D(b, at + Vector3(0.0, 0.25, 0.0)), Vector3(2.0, 0.5, 2.0))
			ctx.col.add_pole(at, 0.8, h)


static func _far(ctx: ChunkContext, road: CityRoadNet.Road, a: Frame, b: Frame) -> void:
	var e: float = road.half + road.sidewalk
	var c: Color = Color(0.17, 0.17, 0.17, 0.0) if road.surface != &"dirt" else Color(0.38, 0.3, 0.2, 0.0)
	var up: Vector3 = Vector3(0.0, 0.05 if road.axis < 0 else 0.0, 0.0)
	ctx.far_quad(a.p - a.r * e + up, b.p - b.r * e + up, b.p + b.r * e + up, a.p + a.r * e + up, c)


# --- Nodes -----------------------------------------------------------------------------------------------------------

static func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


static func _node(ctx: ChunkContext, net: CityRoadNet, n: CityRoadNet.RoadNode) -> void:
	if n.arms.size() == 1:
		_dead_end(ctx, n)
		return
	if n.control == CityRoadNet.Rule.JOINT:
		return
	for arm: CityRoadNet.Arm in n.arms:
		if arm.link.road.no_mesh and n.arms.size() == 2:
			return
	var surface: StringName = _pad_surface(n)
	var o: Vector2 = Vector2(n.pos.x, n.pos.z)
	var count: int = n.arms.size()
	# The outline of the asphalt, arm by arm (growing angle), and the corner sidewalks.
	var outline: PackedVector2Array = PackedVector2Array()
	for i: int in count:
		var a: CityRoadNet.Arm = n.arms[i]
		var b: CityRoadNet.Arm = n.arms[(i + 1) % count]
		var pa: Vector2 = Vector2(-a.dir.y, a.dir.x)
		var pb: Vector2 = Vector2(-b.dir.y, b.dir.x)
		var start: Vector2 = o + a.dir * a.cut - pa * a.link.road.half
		var side_a: Vector2 = o + a.dir * a.cut + pa * a.link.road.half
		var side_b: Vector2 = o + b.dir * b.cut - pb * b.link.road.half
		_push(outline, start)
		_push(outline, side_a)
		var edge: PackedVector2Array = PackedVector2Array([side_a])
		if a.next_kind == 1 and a.next_radius > 0.0:
			var ang: float = absf(a.dir.angle_to(b.dir))
			var t: float = a.next_radius / maxf(tan(ang * 0.5), 0.2)
			var p0: Vector2 = a.next_corner + a.dir * t
			var p1: Vector2 = a.next_corner + b.dir * t
			for k: int in CORNER_STEPS + 1:
				var u: float = float(k) / float(CORNER_STEPS)
				var q: Vector2 = p0.lerp(a.next_corner, u).lerp(a.next_corner.lerp(p1, u), u)
				_push(edge, q)
		elif a.next_kind == 2:
			_push(edge, a.next_corner)
		_push(edge, side_b)
		for q2: Vector2 in edge:
			_push(outline, q2)
		_corner_walk(ctx, n, a, b, edge)
	var y: float = n.pos.y
	# Fan from the centre.
	var m: int = outline.size()
	for i2: int in m:
		var q0: Vector2 = outline[i2]
		var q1: Vector2 = outline[(i2 + 1) % m]
		if absf((q0 - o).cross(q1 - o)) < 0.02:
			continue
		ctx.flat.add_quad_auto(surface, _v3(o, y), _v3(q0, y), _v3(q1, y), _v3(o, y), Vector3.UP)
		if ctx.terrain or absf(y) > 0.01 or not ctx.rect.has_point(q0) or not ctx.rect.has_point(q1):
			ctx.col.add_quad(_v3(o, y), _v3(q0, y), _v3(q1, y), _v3(o, y))
	_crossings(ctx, n)
	_control_props(ctx, n)
	_name_sign(ctx, net, n)
	var g: float = 0.0
	for arm2: CityRoadNet.Arm in n.arms:
		g = maxf(g, arm2.link.road.half + 3.0)
	ctx.far_rect(Rect2(o - Vector2.ONE * g, Vector2.ONE * g * 2.0), y + 0.01, Color(0.17, 0.17, 0.17, 0.0))


static func _push(list: PackedVector2Array, p: Vector2) -> void:
	if list.is_empty() or list[list.size() - 1].distance_to(p) > 0.02:
		list.append(p)


static func _pad_surface(n: CityRoadNet.RoadNode) -> StringName:
	var best: CityRoadNet.Road = n.arms[0].link.road
	for a: CityRoadNet.Arm in n.arms:
		if a.link.road.rank > best.rank:
			best = a.link.road
	return best.surface


## The sidewalk (or shoulder) that runs round the corner between two neighbouring arms along [param edge].
static func _corner_walk(ctx: ChunkContext, n: CityRoadNet.RoadNode, a: CityRoadNet.Arm, b: CityRoadNet.Arm,
		edge: PackedVector2Array) -> void:
	var sa: float = a.link.road.sidewalk if a.link.road.cars else 0.0
	var sb: float = b.link.road.sidewalk if b.link.road.cars else 0.0
	var y: float = n.pos.y
	if sa < 0.05 and sb < 0.05:
		return
	sa = maxf(sa, 0.4)
	sb = maxf(sb, 0.4)
	var pa: Vector2 = Vector2(-a.dir.y, a.dir.x)
	var pb: Vector2 = Vector2(-b.dir.y, b.dir.x)
	var out_a: Vector2 = edge[0] + pa * sa
	var out_b: Vector2 = edge[edge.size() - 1] - pb * sb
	# Outer corner: where the outer sidewalk edges meet.
	var outer: PackedVector2Array = PackedVector2Array([out_a])
	var den: float = a.dir.cross(b.dir)
	if absf(den) > 0.12:
		var q: Vector2 = out_b - out_a
		outer.append(out_a + a.dir * (q.cross(b.dir) / den))
	outer.append(out_b)
	var top: StringName = &"plaza" if _pad_surface(n) == &"cobble" else &"sidewalk"
	# Fan: every edge piece to the nearest outer point, then the outer pieces.
	var hub: Vector2 = outer[1] if outer.size() == 3 else outer[0]
	var yt: float = y + CURB_H
	for i: int in edge.size() - 1:
		var e0: Vector2 = edge[i]
		var e1: Vector2 = edge[i + 1]
		var nrm: Vector2 = Vector2(-(e1 - e0).y, (e1 - e0).x).normalized()
		if nrm.dot(hub - e0) > 0.0:
			nrm = -nrm
		ctx.flat.add_quad_auto(&"curb", _v3(e0, y), _v3(e1, y), _v3(e1, yt), _v3(e0, yt), Vector3(nrm.x, 0.0, nrm.y))
		ctx.flat.add_quad_auto(top, _v3(hub, yt), _v3(e0, yt), _v3(e1, yt), _v3(hub, yt), Vector3.UP)
		if absf(y) > 0.01:
			ctx.col.add_quad(_v3(hub, yt), _v3(e0, yt), _v3(e1, yt), _v3(hub, yt))
	ctx.flat.add_quad_auto(top, _v3(hub, yt), _v3(edge[0], yt), _v3(out_a, yt), _v3(hub, yt), Vector3.UP)
	ctx.flat.add_quad_auto(top, _v3(hub, yt), _v3(edge[edge.size() - 1], yt), _v3(out_b, yt), _v3(hub, yt), Vector3.UP)
	if absf(y) > 0.01:
		ctx.col.add_quad(_v3(edge[0], yt), _v3(out_a, yt), _v3(hub, yt), _v3(edge[edge.size() - 1], yt))
		ctx.col.add_quad(_v3(hub, yt), _v3(out_b, yt), _v3(edge[edge.size() - 1], yt), _v3(edge[edge.size() - 1], yt))
		return
	# Flat city: two boxes along the arms (the rounded tip itself is only drawn).
	var c: Vector2 = a.next_corner if a.next_kind != 0 else edge[0]
	if a.next_kind == 1:
		_walk_box(ctx, c + a.dir * a.next_radius * 0.6, edge[0] + a.dir * 0.02, pa, sa)
		_walk_box(ctx, edge[edge.size() - 1] + b.dir * 0.02, c + b.dir * a.next_radius * 0.6, -pb, sb)
		var mid: Vector2 = (c + hub) * 0.5 + (hub - c) * 0.12
		ctx.col.add_box(_v3(mid, CURB_H * 0.5), Vector3(sa, CURB_H, sb).abs() * 0.75)
	else:
		_walk_box(ctx, edge[0], edge[edge.size() - 1] if a.next_kind == 0 else c, pa, sa)
		if a.next_kind == 2:
			_walk_box(ctx, c, edge[edge.size() - 1], -pb, sb)


static func _walk_box(ctx: ChunkContext, from: Vector2, to: Vector2, out: Vector2, width: float) -> void:
	var d: Vector2 = to - from
	if d.length() < 0.05:
		return
	var mid: Vector2 = (from + to) * 0.5 + out * width * 0.5
	ctx.col.add_box(_v3(mid, CURB_H * 0.5), Vector3(width, CURB_H, d.length()), atan2(d.x, d.y))


static func _crossings(ctx: ChunkContext, n: CityRoadNet.RoadNode) -> void:
	if n.control != CityRoadNet.Rule.LIGHT and n.control != CityRoadNet.Rule.STOP:
		return
	for a: CityRoadNet.Arm in n.arms:
		var road: CityRoadNet.Road = a.link.road
		if not road.cars or a.corner < 0.5 or not PAINTED.has(road.surface) and road.surface != &"cobble":
			continue
		var walk: float = a.link.walk_a if a.at_start else a.link.walk_b
		var o: Vector3 = n.pos + Vector3(0.0, LIFT, 0.0)
		var d: Vector3 = _v3(a.dir, 0.0)
		# Right-hand side of the traffic that drives TOWARD the node on this arm.
		var side: Vector3 = Vector3(d.z, 0.0, -d.x)
		if walk > 0.0:
			var w0: float = walk
			var w1: float = walk + CityRoadNet.CROSSWALK_LENGTH_M
			var s: float = -road.half + 0.4
			while s + STRIPE_W < road.half - 0.3:
				if absf(s + STRIPE_W * 0.5) > road.median + 0.2 or road.median < 0.5:
					ctx.flat.add_quad_auto(&"paint_white", o + d * w0 + side * s, o + d * w1 + side * s,
							o + d * w1 + side * (s + STRIPE_W), o + d * w0 + side * (s + STRIPE_W), Vector3.UP)
				s += STRIPE_W + STRIPE_GAP
		if n.control == CityRoadNet.Rule.LIGHT or _must_stop(n, a):
			var at: float = a.stop
			var e: float = road.half - 0.3 if not road.parking else road.half - 0.3
			ctx.flat.add_quad_auto(&"paint_white", o + d * at + side * (road.median + 0.25), o + d * (at + 0.45) + side * (road.median + 0.25),
					o + d * (at + 0.45) + side * e, o + d * at + side * e, Vector3.UP)


## True when cars on [param a] must stop at the node's stop sign.
static func _must_stop(n: CityRoadNet.RoadNode, a: CityRoadNet.Arm) -> bool:
	if n.control != CityRoadNet.Rule.STOP and n.control != CityRoadNet.Rule.YIELD:
		return false
	var top: int = 0
	for b: CityRoadNet.Arm in n.car_arms():
		top = maxi(top, b.link.road.rank)
	if a.link.road.rank < top:
		return true
	# All roads equal: the arm that ends here (T junction) stops; at a crossroads everybody does.
	var same: int = 0
	var straight: bool = false
	for b2: CityRoadNet.Arm in n.car_arms():
		if b2.link.road.rank == top:
			same += 1
			if b2 != a and b2.dir.dot(a.dir) < -0.9:
				straight = true
	if same == n.car_arms().size() and same >= 4:
		return true
	return not straight


static func _control_props(ctx: ChunkContext, n: CityRoadNet.RoadNode) -> void:
	if n.control != CityRoadNet.Rule.STOP and n.control != CityRoadNet.Rule.YIELD:
		return
	for a: CityRoadNet.Arm in n.arms:
		if not a.link.road.cars or not _must_stop(n, a):
			continue
		var d: Vector3 = _v3(a.dir, 0.0)
		var side: Vector3 = Vector3(d.z, 0.0, -d.x)
		var lift: float = CURB_H if a.link.road.sidewalk > 0.1 else 0.0
		var at: Vector3 = n.pos + d * (a.stop + 0.8) + side * (a.link.road.half + 0.7) + Vector3(0.0, lift, 0.0)
		ctx.add_prop(&"stop_sign", at, atan2(d.x, d.z))


static func _name_sign(ctx: ChunkContext, _net: CityRoadNet, n: CityRoadNet.RoadNode) -> void:
	var keys: PackedStringArray = PackedStringArray()
	var yaws: Array[float] = []
	var tall: float = 0.0
	var best: CityRoadNet.Arm = null
	for a: CityRoadNet.Arm in n.arms:
		var key: String = a.link.road.name_key
		if key.is_empty() or keys.has(key) or not a.link.road.cars or a.link.road.no_mesh:
			continue
		if keys.size() < 2:
			keys.append(key)
			yaws.append(atan2(-a.dir.y, a.dir.x))
	for a2: CityRoadNet.Arm in n.arms:
		if a2.next_kind == 1 and (best == null or (a2.next_corner.x > best.next_corner.x - 0.1 and a2.next_corner.y > best.next_corner.y - 0.1)):
			best = a2
		if a2.link.road.sidewalk > 0.1:
			tall = CURB_H
	if keys.size() < 2 or best == null:
		return
	var out: Vector2 = (best.next_corner - Vector2(n.pos.x, n.pos.z)).normalized()
	var at: Vector2 = best.next_corner + out * 1.7
	ctx.data.sign_positions.append(Vector3(at.x, n.pos.y + tall, at.y) - ctx.origin)
	ctx.data.sign_keys.append(keys)
	ctx.data.sign_yaws.append(Vector2(yaws[0], yaws[1]))


static func _dead_end(ctx: ChunkContext, n: CityRoadNet.RoadNode) -> void:
	var a: CityRoadNet.Arm = n.arms[0]
	var road: CityRoadNet.Road = a.link.road
	if road.no_mesh or not road.cars:
		return
	var d: Vector3 = _v3(a.dir, 0.0)
	var side: Vector3 = Vector3(-d.z, 0.0, d.x)
	var yaw: float = atan2(d.x, d.z)
	var e: float = road.half + road.shoulder
	if n.turn_radius > 0.0:
		_turning_disc(ctx, n, road)
	if road.dead_end == &"open":
		return
	# A closed end: concrete barriers and a "road works" board.
	var count: int = maxi(1, floori(e * 2.0 / 3.2))
	for k: int in count:
		var o: float = (float(k) - float(count - 1) * 0.5) * 3.2
		ctx.add_prop(&"barrier", n.pos + d * 1.6 + side * o, yaw)
	for sg: float in [-1.0, 1.0]:
		ctx.add_prop(&"road_work", n.pos + d * 3.6 + side * sg * road.half * 0.45, yaw)
	ctx.add_board("CITY_SIGN_ROAD_WORKS", n.pos + d * 3.7 + Vector3(0.0, 2.5, 0.0), yaw, Vector2(3.2, 0.8), &"works")
	for sg2: float in [-1.0, 1.0]:
		ctx.solid.add_box(&"steel_grey", Transform3D(Basis.IDENTITY, n.pos + d * 3.62 + side * sg2 * 1.4 + Vector3(0.0, 1.4, 0.0)), Vector3(0.08, 2.8, 0.08))


## The round turning place at the end of a country road, with a grass bank down to the ground around it.
static func _turning_disc(ctx: ChunkContext, n: CityRoadNet.RoadNode, road: CityRoadNet.Road) -> void:
	var c: Vector3 = n.turn_center + Vector3(0.0, -0.006, 0.0)
	for i: int in DISC_STEPS:
		var a0: float = TAU * float(i) / float(DISC_STEPS)
		var a1: float = TAU * float(i + 1) / float(DISC_STEPS)
		var u0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var u1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var p0: Vector3 = c + u0 * n.turn_radius
		var p1: Vector3 = c + u1 * n.turn_radius
		var q0: Vector3 = c + u0 * (n.turn_radius + SKIRT_W) + Vector3(0.0, -0.5, 0.0)
		var q1: Vector3 = c + u1 * (n.turn_radius + SKIRT_W) + Vector3(0.0, -0.5, 0.0)
		ctx.flat.add_quad_auto(road.surface, c, p0, p1, c, Vector3.UP)
		ctx.flat.add_quad_auto(_bank_key(c), p0, p1, q1, q0, ((u0 + u1) * 0.3 + Vector3.UP).normalized())
		ctx.col.add_quad(c, p0, p1, c)
		ctx.far_quad(c, p0, p1, c, Color(0.17, 0.17, 0.17, 0.0) if road.surface != &"dirt" else Color(0.38, 0.3, 0.2, 0.0))

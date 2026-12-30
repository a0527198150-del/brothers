class_name StreetFurniture
extends RefCounted
## Everything that stands along the streets of one chunk: lamps, trees, hydrants, trash cans, benches, mailboxes,
## newspaper boxes, parking meters, bus shelters, parked cars, power poles with their wires, steam vents. How much
## of each comes from the district's style (DistrictStyle "street" table) or the street's own `furniture`
## dictionary. A link is always walked as a whole with its own random numbers, so two chunks agree on it.

const CURB_SIDE_M: float = 0.75
const WALL_SIDE_M: float = 0.7
const END_FREE_M: float = 2.5
const PARK_SLOT_M: float = 6.3
const PARK_JUNCTION_M: float = 9.0
const PARK_FROM_CURB_M: float = 1.05
const BUS_FREE_M: float = 13.0
const POWER_STEP_M: float = 34.0
const MEDIAN_TREE_M: float = 13.0
## Lots that need a free curb in front of them.
const CLEAR_KINDS: Array[StringName] = [&"station", &"yard", &"grocery", &"warehouse", &"garage", &"parking", &"tunnel", &"club"]


## Places already taken along one side of a link.
class CurbSide:
	var used: Array[Vector2] = []

	func take(s: float, r: float) -> bool:
		for u: Vector2 in used:
			if absf(u.x - s) < u.y + r:
				return false
		used.append(Vector2(s, r))
		return true


static func build(ctx: ChunkContext, net: RoadNetwork, layouts: Array[DistrictLayout]) -> void:
	for l: RoadNetwork.Link in net.links:
		if l.road.no_mesh or not l.road.cars or not ctx.touches(RoadMesher._link_rect(l).grow(4.0)):
			continue
		var lay: DistrictLayout = layouts[l.road.district] if l.road.district < layouts.size() else null
		var style: Dictionary = DistrictStyle.get_style(lay.style if lay != null else &"south_brick")
		var st: Dictionary = (style["street"] as Dictionary).duplicate()
		st.merge(l.road.furniture, true)
		_link(ctx, l, st, _clear_spans(l, lay))
	for n: RoadNetwork.RoadNode in net.nodes:
		if not ctx.owns(n.pos) or n.control != RoadNetwork.Rule.LIGHT:
			continue
		var lay2: DistrictLayout = layouts[n.district] if n.district < layouts.size() else null
		var share: float = float((DistrictStyle.get_style(lay2.style)["street"] as Dictionary)["steam"]) if lay2 != null else 0.0
		var rng: RandomNumberGenerator = _rng("%d/%d" % [int(n.pos.x), int(n.pos.z)])
		if rng.randf() < share:
			ctx.add_steam(n.pos + Vector3(rng.randf_range(-3.0, 3.0), 0.02, rng.randf_range(-3.0, 3.0)))


static func _rng(text: String) -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = hash(text)
	return r


## Spans (from, to, side) of a link where the curb must stay free of cars, from the lots of the district.
static func _clear_spans(l: RoadNetwork.Link, lay: DistrictLayout) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if lay == null or not l.road.parking:
		return out
	var a: Vector3 = l.pts[0]
	var d: Vector3 = (l.pts[l.pts.size() - 1] - a)
	d.y = 0.0
	d = d.normalized()
	var right: Vector3 = Vector3(-d.z, 0.0, d.x)
	for lot: Dictionary in lay.lots:
		if not (bool(lot.get("clear", false)) or CLEAR_KINDS.has(StringName(str(lot.get("kind", ""))))) or not lot.has("rect"):
			continue
		var r: Rect2 = lot["rect"]
		var c: Vector3 = Vector3(r.get_center().x, 0.0, r.get_center().y) - Vector3(a.x, 0.0, a.z)
		var off: float = c.dot(right)
		var reach: float = absf(right.x) * r.size.x * 0.5 + absf(right.z) * r.size.y * 0.5
		if absf(off) - reach > l.road.half + l.road.sidewalk + 2.0:
			continue
		var half: float = absf(d.x) * r.size.x * 0.5 + absf(d.z) * r.size.y * 0.5
		var s: float = c.dot(d)
		if s + half < 0.0 or s - half > l.length:
			continue
		out.append(Vector3(s - half - 2.0, s + half + 2.0, signf(off)))
	return out


static func _link(ctx: ChunkContext, l: RoadNetwork.Link, st: Dictionary, clear: Array[Vector3]) -> void:
	var road: RoadNetwork.Road = l.road
	var rng: RandomNumberGenerator = _rng("%s/%d/%d" % [road.id, int(l.pts[0].x), int(l.pts[0].z)])
	var s0: float = maxf(l.stop_a, l.cut_a) + END_FREE_M
	var s1: float = l.length - maxf(l.stop_b, l.cut_b) - END_FREE_M
	if s1 - s0 < 6.0:
		return
	var walk: bool = road.sidewalk > 1.4
	var bus: PackedFloat32Array = _bus_stops(l)
	for side: float in [-1.0, 1.0]:
		var free: CurbSide = CurbSide.new()
		var near: float = side * (road.half + CURB_SIDE_M)
		var far: float = side * (road.half + road.sidewalk - WALL_SIDE_M)
		var lift: float = RoadMesher.CURB_H if walk else 0.0
		if not walk:
			near = side * (road.half + maxf(road.shoulder - 0.4, 0.5))
		if walk:
			for bs: float in bus:
				free.take(bs, 3.4)
				_prop(ctx, l, &"bus_stop", bs, side * (road.half + road.sidewalk - 1.05), lift, side, 0.0)
		if road.lamps:
			var step: float = float(st["lamp_step"]) if walk else 42.0
			var n: int = maxi(1, roundi((s1 - s0) / step))
			for k: int in n + 1:
				# The two sides are staggered; next to a junction both corners get light.
				var s: float = s0 + (s1 - s0) * float(k) / float(n) + (0.0 if side < 0.0 or k == 0 or k == n else step * 0.5)
				if s > s1 + 0.1 or (not walk and side > 0.0):
					continue
				if free.take(s, 0.5):
					_lamp(ctx, l, s, near, lift, side, int(st["lamp"]) if walk else 0)
		if walk:
			_every(l, float(st["hydrants"]), s0, s1, rng, free, 0.6, func(s: float) -> void: _prop(ctx, l, &"hydrant", s, near, lift, side, 0.0))
			if float(st["trees"]) > 0.0 and road.sidewalk >= 3.0:
				_every(l, float(st["trees"]), s0, s1, rng, free, 1.2, func(s: float) -> void:
						_prop(ctx, l, StringName(str(st["tree"])), s, near + side * 0.25, lift - 0.05, side, rng.randf() * TAU, rng.randf_range(0.82, 1.15)))
			_every(l, float(st["trash"]), s0, s1, rng, free, 0.6, func(s: float) -> void: _prop(ctx, l, &"trash_can", s, near, lift, side, 0.0))
			_every(l, float(st["mail"]), s0, s1, rng, free, 0.7, func(s: float) -> void: _prop(ctx, l, &"mailbox", s, near, lift, side, 0.0))
			_every(l, float(st["news"]), s0, s1, rng, free, 1.4, func(s: float) -> void:
					_prop(ctx, l, &"news_box", s - 0.35, near, lift, side, 0.0)
					_prop(ctx, l, &"news_box", s + 0.35, near, lift, side, 0.0))
			_every(l, float(st["benches"]), s0, s1, rng, CurbSide.new(), 1.2, func(s: float) -> void: _prop(ctx, l, &"bench", s, near + side * 0.55, lift, side, 0.0))
		if road.parking:
			_park(ctx, l, st, s0, s1, side, rng, clear, bus, free, near, lift)
	if bool(st["power"]) and road.kind != RoadNetwork.KIND_AVENUE and road.kind != RoadNetwork.KIND_HIGHWAY:
		_poles(ctx, l, s0, s1)
	if road.median > 0.9 and road.trees:
		var s2: float = maxf(l.cut_a, l.stop_a) + 5.0
		while s2 < l.length - maxf(l.cut_b, l.stop_b) - 5.0:
			_prop(ctx, l, &"tree_street", s2, 0.0, RoadMesher.CURB_H - 0.05, 1.0, rng.randf() * TAU, rng.randf_range(0.85, 1.15))
			_prop(ctx, l, &"bush", s2 + MEDIAN_TREE_M * 0.5, 0.0, RoadMesher.CURB_H - 0.05, 1.0, rng.randf() * TAU, 0.75)
			s2 += MEDIAN_TREE_M


static func _bus_stops(l: RoadNetwork.Link) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for b: Dictionary in BusLines.all_stops():
		var p: Vector3 = b["position"]
		var a: Vector3 = l.pts[0]
		var d: Vector3 = l.pts[l.pts.size() - 1] - a
		var t: float = Vector2(p.x - a.x, p.z - a.z).dot(Vector2(d.x, d.z)) / maxf(Vector2(d.x, d.z).length_squared(), 0.01)
		if t < 0.0 or t > 1.0:
			continue
		var q: Vector3 = l.point_at(t * l.length)
		if Vector2(q.x - p.x, q.z - p.z).length() < 1.5:
			out.append(t * l.length)
	return out


static func _every(_l: RoadNetwork.Link, step: float, s0: float, s1: float, rng: RandomNumberGenerator, free: CurbSide, r: float,
		put: Callable) -> void:
	if step <= 0.0:
		return
	var s: float = s0 + rng.randf_range(0.2, 0.9) * minf(step, s1 - s0)
	while s < s1:
		if free.take(s, r):
			put.call(s)
		s += step * rng.randf_range(0.85, 1.15)


static func _place(l: RoadNetwork.Link, s: float, off: float, lift: float) -> Vector3:
	var f: RoadMesher.Frame = RoadMesher.frame_at(l, s)
	return f.p + f.r * off + Vector3(0.0, lift, 0.0)


## Yaw that makes a prop's front (+Z) look at the road from [param side].
static func _yaw_to_road(l: RoadNetwork.Link, s: float, side: float) -> float:
	var f: RoadMesher.Frame = RoadMesher.frame_at(l, s)
	var d: Vector3 = -f.r * side
	return atan2(d.x, d.z)


static func _prop(ctx: ChunkContext, l: RoadNetwork.Link, kind: StringName, s: float, off: float, lift: float, side: float,
		turn: float, scale: float = 1.0) -> void:
	var at: Vector3 = _place(l, s, off, lift)
	if ctx.owns(at):
		ctx.add_prop(kind, at, _yaw_to_road(l, s, side) + turn, scale)


static func _lamp(ctx: ChunkContext, l: RoadNetwork.Link, s: float, off: float, lift: float, side: float, kind: int) -> void:
	var at: Vector3 = _place(l, s, off, lift)
	if not ctx.owns(at):
		return
	# The arm is local +X and must reach over the road.
	var f: RoadMesher.Frame = RoadMesher.frame_at(l, s)
	var d: Vector3 = -f.r * side
	ctx.add_lamp(at, atan2(-d.z, d.x), kind)


static func _park(ctx: ChunkContext, l: RoadNetwork.Link, st: Dictionary, s0: float, s1: float, side: float,
		rng: RandomNumberGenerator, clear: Array[Vector3], bus: PackedFloat32Array, free: CurbSide, near: float, lift: float) -> void:
	var road: RoadNetwork.Road = l.road
	var share: float = float(st["parked"])
	var meters: float = float(st["meters"])
	var s: float = maxf(s0 - END_FREE_M, 0.0) + PARK_JUNCTION_M
	var end: float = minf(s1 + END_FREE_M, l.length) - PARK_JUNCTION_M
	while s < end:
		var here: float = s
		s += PARK_SLOT_M
		var blocked: bool = false
		for c: Vector3 in clear:
			if here > c.x - 2.5 and here < c.y + 2.5 and signf(c.z) == side:
				blocked = true
		for b: float in bus:
			if absf(b - here) < BUS_FREE_M:
				blocked = true
		if blocked:
			continue
		if meters > 0.0 and free.take(here + PARK_SLOT_M * 0.45, 0.4):
			_prop(ctx, l, &"meter", here + PARK_SLOT_M * 0.45, near, lift, side, PI)
		var roll: float = rng.randf()
		var wob: float = rng.randf_range(-0.12, 0.12)
		var body: int = [0, 0, 0, 1, 1, 2, 3][rng.randi() % 7]
		var paint: int = rng.randi() % 12
		if roll > share:
			continue
		var at: Vector3 = _place(l, here, side * (road.half - PARK_FROM_CURB_M + wob * 0.4), 0.0)
		if ctx.owns(at):
			var f: RoadMesher.Frame = RoadMesher.frame_at(l, here)
			var dir: Vector3 = Vector3(f.r.z, 0.0, -f.r.x) * side
			ctx.add_parked_car(at, atan2(dir.x, dir.z) + wob * 0.12, body, paint)


static func _poles(ctx: ChunkContext, l: RoadNetwork.Link, s0: float, s1: float) -> void:
	var road: RoadNetwork.Road = l.road
	var off: float = road.half + road.sidewalk - 0.35
	var n: int = maxi(1, roundi((s1 - s0) / POWER_STEP_M))
	var pts: PackedVector3Array = PackedVector3Array()
	for k: int in n + 1:
		pts.append(_place(l, lerpf(s0, s1, float(k) / float(n)), off, RoadMesher.CURB_H if road.sidewalk > 0.1 else 0.0))
	LandKit.pole_row(ctx, pts)

class_name BoatHull
extends RefCounted
## Shape of a boat's hull from its BoatSpec: smooth lofted sides and bottom, rim, inner bulwark and deck, plus the
## collision (one convex hull below the deck, thin boxes for the bulwarks so people can stand inside).

const STATIONS: int = 14
const RIM_WIDTH_M: float = 0.12
const CHINE_SHARE: float = 0.84
const STRIPE_TOP: float = 0.9
const STRIPE_BOTTOM: float = 0.68
const BULWARK_STEPS: int = 7
const COLLISION_STATIONS: int = 7


## Share of the full beam at [param t] (0 = stern, 1 = bow).
static func width_share(s: BoatSpec, t: float) -> float:
	if s.box_hull:
		return 1.0
	var stern: float = lerpf(s.stern_share, 1.0, smoothstep(0.0, 0.3, t))
	if t <= s.bow_start:
		return stern
	var u: float = (t - s.bow_start) / (1.0 - s.bow_start)
	return maxf(0.03, stern * (1.0 - pow(u, s.bow_power)))


static func rim_y(s: BoatSpec, t: float) -> float:
	return s.freeboard_m + s.sheer_m * pow(clampf((t - 0.25) / 0.75, 0.0, 1.0), 1.7)


static func keel_y(s: BoatSpec, t: float) -> float:
	if s.box_hull:
		# Raked ends of a barge.
		return -s.draft_m + (s.draft_m + 0.15) * maxf(smoothstep(0.9, 1.0, t), 1.0 - smoothstep(0.0, 0.07, t))
	return lerpf(-s.draft_m, s.freeboard_m * 0.35, pow(clampf((t - 0.6) / 0.4, 0.0, 1.0), 2.4))


static func chine_y(s: BoatSpec, t: float) -> float:
	if s.box_hull:
		return keel_y(s, t)
	return lerpf(-s.draft_m * 0.35, rim_y(s, 1.0) * 0.55, pow(clampf((t - 0.45) / 0.55, 0.0, 1.0), 2.0))


static func chine_half(s: BoatSpec, t: float) -> float:
	var half: float = s.beam_m * 0.5 * width_share(s, t)
	if s.box_hull:
		return half
	return half * lerpf(CHINE_SHARE, 0.35, pow(clampf((t - 0.5) / 0.5, 0.0, 1.0), 1.5))


## Paint of the inner sides of the cockpit.
static func inner_paint(s: BoatSpec) -> StringName:
	return &"rubber_black" if s.deck_paint == &"rubber_black" else &"cabin_white"


## Half width of the hull at height [param y] (between the chine and the rim), just inside the skin.
static func half_at(s: BoatSpec, t: float, y: float) -> float:
	var half: float = s.beam_m * 0.5 * width_share(s, t)
	if s.box_hull:
		return half
	var ch: float = chine_half(s, t)
	var cy: float = chine_y(s, t)
	var k: float = clampf((y - cy) / maxf(rim_y(s, t) - cy, 0.01), 0.0, 1.0)
	return lerpf(ch, half, 0.72 * clampf(k / 0.45, 0.0, 1.0) + 0.28 * clampf((k - 0.45) / 0.55, 0.0, 1.0))


## z of a point of the hull at [param t], at height [param y] (the stem leans forward).
static func station_z(s: BoatSpec, t: float, y: float) -> float:
	var z: float = (t - 0.5) * s.length_m
	var top: float = rim_y(s, t)
	var share: float = clampf((top - y) / maxf(top + s.draft_m, 0.1), 0.0, 1.0)
	return z - s.stem_rake_m * share * pow(clampf((t - 0.55) / 0.45, 0.0, 1.0), 2.0)


static func _p(s: BoatSpec, t: float, x: float, y: float) -> Vector3:
	return Vector3(x, y, station_z(s, t, y))


## Adds the hull (paints from the spec) to [param kit]. [param cockpit_from] / [param cockpit_to] (0..1 along the
## boat): the open part with an inner bulwark and floor at deck_y; the rest gets a flat top at the rim (foredeck).
static func add_hull(kit: SpecialMeshKit, s: BoatSpec, cockpit_from: float, cockpit_to: float) -> void:
	var ts: Array[float] = []
	for i: int in STATIONS + 1:
		ts.append(float(i) / float(STATIONS))
	for extra: float in [cockpit_from, cockpit_to]:
		if extra > 0.0 and extra < 1.0:
			ts.append(extra)
	ts.sort()
	var bottom: Array[PackedVector3Array] = []
	var sides: Dictionary[float, Array] = {1.0: [], -1.0: []}
	for t: float in ts:
		var half: float = s.beam_m * 0.5 * width_share(s, t)
		var ch: float = chine_half(s, t)
		var cy: float = chine_y(s, t)
		var ky: float = keel_y(s, t)
		var top: float = rim_y(s, t)
		if s.box_hull:
			bottom.append(PackedVector3Array([_p(s, t, half, cy), _p(s, t, 0.0, ky), _p(s, t, -half, cy)]))
		else:
			bottom.append(PackedVector3Array([_p(s, t, ch, cy), _p(s, t, 0.0, ky), _p(s, t, -ch, cy)]))
		for side: float in [1.0, -1.0]:
			(sides[side] as Array).append([_p(s, t, side * (half if s.box_hull else ch), cy),
					_p(s, t, side * lerpf(ch, half, 0.72), lerpf(cy, top, 0.45)), _p(s, t, side * half, top)])
	kit.add_loft(s.bottom_paint, bottom, false, false, false, [1])
	for side: float in [1.0, -1.0]:
		var rows: Array = sides[side]
		var lower: Array[PackedVector3Array] = []
		var stripe: Array[PackedVector3Array] = []
		var upper: Array[PackedVector3Array] = []
		for r: Array in rows:
			var low: Vector3 = r[0]
			var mid: Vector3 = r[1]
			var high: Vector3 = r[2]
			var a: Vector3 = mid.lerp(high, STRIPE_BOTTOM * 0.6)
			var b: Vector3 = mid.lerp(high, STRIPE_TOP * 0.8)
			lower.append(PackedVector3Array([low, mid, a]))
			stripe.append(PackedVector3Array([a, b]))
			upper.append(PackedVector3Array([b, high]))
		var flip: bool = side < 0.0
		kit.add_loft(s.hull_paint, lower, false, false, false, [], not flip)
		kit.add_loft(s.stripe_paint, stripe, false, false, false, [], not flip)
		kit.add_loft(s.hull_paint, upper, false, false, false, [], not flip)
	_add_transom(kit, s)
	_add_top(kit, s, ts, cockpit_from, cockpit_to)


static func _add_transom(kit: SpecialMeshKit, s: BoatSpec) -> void:
	for t: float in [0.0, 1.0]:
		if t == 1.0 and not s.box_hull:
			continue
		var half: float = s.beam_m * 0.5 * width_share(s, t)
		var ch: float = half if s.box_hull else chine_half(s, t)
		var top: float = rim_y(s, t)
		var cy: float = chine_y(s, t)
		var facing: Vector3 = Vector3.BACK if t > 0.5 else Vector3.FORWARD
		kit.add_panel(s.hull_paint, _p(s, t, half, top), _p(s, t, -half, top), _p(s, t, -ch, cy), _p(s, t, ch, cy), facing)
		if not s.box_hull:
			kit.add_panel(s.bottom_paint, _p(s, t, ch, cy), _p(s, t, 0.0, keel_y(s, t)), _p(s, t, -ch, cy), _p(s, t, 0.0, cy), facing)


## Foredeck / side decks at the rim, the rim itself, and the open cockpit with its inner sides.
static func _add_top(kit: SpecialMeshKit, s: BoatSpec, ts: Array[float], from: float, to: float) -> void:
	for i: int in ts.size() - 1:
		var t0: float = ts[i]
		var t1: float = ts[i + 1]
		if t1 - t0 < 0.0001:
			continue
		var h0: float = s.beam_m * 0.5 * width_share(s, t0)
		var h1: float = s.beam_m * 0.5 * width_share(s, t1)
		var y0: float = rim_y(s, t0)
		var y1: float = rim_y(s, t1)
		var middle: float = (t0 + t1) * 0.5
		var open: bool = middle > from and middle < to
		if not open:
			kit.add_panel(s.deck_paint, _p(s, t0, h0, y0), _p(s, t0, -h0, y0), _p(s, t1, -h1, y1), _p(s, t1, h1, y1), Vector3.UP)
			continue
		var i0: float = maxf(h0 - RIM_WIDTH_M, 0.01)
		var i1: float = maxf(h1 - RIM_WIDTH_M, 0.01)
		var f0: float = clampf(half_at(s, t0, s.deck_y) - 0.05, 0.01, i0)
		var f1: float = clampf(half_at(s, t1, s.deck_y) - 0.05, 0.01, i1)
		var fz0: float = minf(station_z(s, t0, y0), station_z(s, t0, s.deck_y) + 0.02)
		var fz1: float = minf(station_z(s, t1, y1), station_z(s, t1, s.deck_y) + 0.02)
		for side: float in [1.0, -1.0]:
			kit.add_panel(s.hull_paint, _p(s, t0, side * h0, y0), _p(s, t0, side * i0, y0), _p(s, t1, side * i1, y1), _p(s, t1, side * h1, y1), Vector3.UP)
			kit.add_panel(inner_paint(s),
					_p(s, t0, side * i0, y0), Vector3(side * f0, s.deck_y, fz0),
					Vector3(side * f1, s.deck_y, fz1), _p(s, t1, side * i1, y1), Vector3(-side, 0.0, 0.0))
		kit.add_panel(s.deck_paint, Vector3(f0, s.deck_y, fz0), Vector3(-f0, s.deck_y, fz0),
				Vector3(-f1, s.deck_y, fz1), Vector3(f1, s.deck_y, fz1), Vector3.UP)
	# Cross walls at both ends of the cockpit.
	for edge: float in [from, to]:
		if edge <= 0.0:
			# Inner side of the transom.
			var half: float = s.beam_m * 0.5 * width_share(s, 0.0) - RIM_WIDTH_M
			var top: float = rim_y(s, 0.0)
			var z: float = station_z(s, 0.0, top) + RIM_WIDTH_M
			kit.add_panel(inner_paint(s), Vector3(half, top, z), Vector3(-half, top, z),
					Vector3(-half, s.deck_y, z), Vector3(half, s.deck_y, z), Vector3.BACK)
			kit.add_panel(s.hull_paint, Vector3(half, top, z), Vector3(-half, top, z), Vector3(-half, top, z - RIM_WIDTH_M),
					Vector3(half, top, z - RIM_WIDTH_M), Vector3.UP)
		elif edge < 1.0:
			var half2: float = s.beam_m * 0.5 * width_share(s, edge)
			var top2: float = rim_y(s, edge)
			var z2: float = station_z(s, edge, top2)
			var facing: Vector3 = Vector3.BACK if edge == from else Vector3.FORWARD
			kit.add_panel(inner_paint(s), Vector3(half2, top2, z2), Vector3(-half2, top2, z2),
					Vector3(-half_at(s, edge, s.deck_y) + 0.05, s.deck_y, minf(z2, station_z(s, edge, s.deck_y) + 0.02)),
					Vector3(half_at(s, edge, s.deck_y) - 0.05, s.deck_y, minf(z2, station_z(s, edge, s.deck_y) + 0.02)), facing)


## Collision shapes of the hull for [param body]: the solid part up to the deck, the bulwarks and the foredeck.
static func add_collision(body: CollisionObject3D, s: BoatSpec, cockpit_from: float, cockpit_to: float) -> void:
	var points: PackedVector3Array = PackedVector3Array()
	for i: int in COLLISION_STATIONS + 1:
		var t: float = float(i) / float(COLLISION_STATIONS)
		var ch: float = chine_half(s, t)
		for side: float in [1.0, -1.0]:
			points.append(Vector3(side * half_at(s, t, s.deck_y), s.deck_y, station_z(s, t, s.deck_y)))
			points.append(_p(s, t, side * ch, chine_y(s, t)))
		points.append(_p(s, t, 0.0, keel_y(s, t)))
	var convex: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	convex.points = points
	_shape(body, convex, Transform3D.IDENTITY, "Hull")
	# Bulwarks along the open part and solid blocks where the deck is closed (foredeck).
	for k: int in BULWARK_STEPS:
		var t0: float = float(k) / float(BULWARK_STEPS)
		var t1: float = float(k + 1) / float(BULWARK_STEPS)
		var top: float = rim_y(s, (t0 + t1) * 0.5) + s.rail_m
		for side: float in [1.0, -1.0]:
			var a: Vector3 = Vector3(side * (s.beam_m * 0.5 * width_share(s, t0) - 0.06), 0.0, station_z(s, t0, rim_y(s, t0)))
			var b: Vector3 = Vector3(side * (s.beam_m * 0.5 * width_share(s, t1) - 0.06), 0.0, station_z(s, t1, rim_y(s, t1)))
			_wall(body, a, b, s.deck_y, top, 0.12)
	var end_half: float = s.beam_m * 0.5 * width_share(s, 0.0)
	var stern_z: float = station_z(s, 0.0, s.freeboard_m) + 0.06
	_wall(body, Vector3(end_half, 0.0, stern_z), Vector3(-end_half, 0.0, stern_z), s.deck_y, rim_y(s, 0.0) + s.rail_m, 0.12)
	if cockpit_to < 0.999:
		var fore: PackedVector3Array = PackedVector3Array()
		for i: int in 4:
			var t2: float = lerpf(cockpit_to, 1.0, float(i) / 3.0)
			var half2: float = s.beam_m * 0.5 * width_share(s, t2)
			for side: float in [1.0, -1.0]:
				fore.append(_p(s, t2, side * half2, rim_y(s, t2)))
				fore.append(Vector3(side * half2 * 0.95, s.deck_y - 0.05, station_z(s, t2, rim_y(s, t2)) - 0.05))
		var fore_shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		fore_shape.points = fore
		_shape(body, fore_shape, Transform3D.IDENTITY, "Foredeck")
	if cockpit_from > 0.001:
		var half3: float = s.beam_m * 0.5 * width_share(s, cockpit_from)
		var z0: float = station_z(s, 0.0, s.freeboard_m)
		var z1: float = station_z(s, cockpit_from, s.freeboard_m)
		add_box(body, Vector3(0.0, (s.deck_y + s.freeboard_m) * 0.5, (z0 + z1) * 0.5), Vector3(half3 * 2.0, s.freeboard_m - s.deck_y, z1 - z0), "Aftdeck")


static func add_box(body: CollisionObject3D, center: Vector3, size: Vector3, node_name: String = "Box", yaw: float = 0.0) -> CollisionShape3D:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size.abs().max(Vector3.ONE * 0.05)
	return _shape(body, box, Transform3D(Basis(Vector3.UP, yaw), center), node_name)


static func _wall(body: CollisionObject3D, a: Vector3, b: Vector3, y0: float, y1: float, thickness: float) -> void:
	var d: Vector3 = b - a
	var center: Vector3 = (a + b) * 0.5 + Vector3.UP * (y0 + y1) * 0.5
	add_box(body, center, Vector3(thickness, y1 - y0, d.length() + thickness), "Bulwark", atan2(d.x, d.z))


static func _shape(body: CollisionObject3D, shape: Shape3D, xform: Transform3D, node_name: String) -> CollisionShape3D:
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = node_name
	cs.shape = shape
	cs.transform = xform
	body.add_child(cs, true)
	return cs

class_name TrackBuilder
extends RefCounted
## Track bed, sleepers and rails along a polyline (y = top of the rails). On the ground: a ballast bank; higher up:
## a concrete viaduct with pillars; over the East Bridge the bridge itself carries it. At level crossings the track
## lies in planks, flush with the road. Also usable by the rail agent for sidings.

const GAUGE_HALF: float = 0.72
const RAIL: Vector2 = Vector2(0.08, 0.14)
const SLEEPER: Vector3 = Vector3(2.5, 0.14, 0.24)
const SLEEPER_STEP_M: float = 0.7
const BED_TOP_W: float = 1.7
const BED_FOOT_W: float = 2.6
const VIADUCT_FROM_M: float = 1.1
const DECK_W: float = 2.5
const PILLAR_STEP_M: float = 18.0
const CROSSING_HALF_M: float = 9.0


## Builds the pieces of [param pts] that lie in the chunk. [param crossings] = CityFrame.rail_crossings().
static func build(ctx: ChunkContext, pts: PackedVector3Array, crossings: Array[Dictionary] = []) -> void:
	var run: float = 0.0
	for i: int in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var len: float = a.distance_to(b)
		var mid: Vector3 = (a + b) * 0.5
		if ctx.owns(mid) and len > 0.05:
			_piece(ctx, a, b, len, run, _at_crossing(mid, crossings))
		run += len


static func _at_crossing(p: Vector3, crossings: Array[Dictionary]) -> bool:
	for c: Dictionary in crossings:
		var q: Vector3 = c["position"]
		if Vector2(q.x - p.x, q.z - p.z).length() < float(c.get("half", CROSSING_HALF_M)):
			return true
	return false


static func _on_bridge(p: Vector3) -> bool:
	return p.y > 10.0 and p.z > BridgeBuilder.TRUSS_Z0 - 1.0 and p.z < BridgeBuilder.TRUSS_Z1 + 1.0


static func _piece(ctx: ChunkContext, a: Vector3, b: Vector3, len: float, run: float, crossing: bool) -> void:
	var d: Vector3 = (b - a) / len
	var side: Vector3 = Vector3(d.z, 0.0, -d.x).normalized()
	var basis: Basis = Basis.looking_at(-d, Vector3.UP)
	var mid: Vector3 = (a + b) * 0.5
	for s: float in [-1.0, 1.0]:
		ctx.solid.add_box(&"rail", Transform3D(basis, mid + side * s * GAUGE_HALF - Vector3(0.0, RAIL.y * 0.5, 0.0)), Vector3(RAIL.x, RAIL.y, len + 0.03))
	var ground: float = CityPlan.ground_height(mid.x, mid.z)
	var high: float = mid.y - ground
	if crossing:
		for o: float in [-1.35, 0.0, 1.35]:
			var w: float = 0.95 if o != 0.0 else 1.2
			ctx.solid.add_box(&"wood_dark", Transform3D(basis, mid + side * o - Vector3(0.0, 0.08, 0.0)), Vector3(w, 0.15, len + 0.02))
		return
	var k: float = ceilf(run / SLEEPER_STEP_M) * SLEEPER_STEP_M
	while k < run + len:
		ctx.solid.add_box(&"wood_dark", Transform3D(basis, a + d * (k - run) - Vector3(0.0, RAIL.y + SLEEPER.y * 0.5 - 0.02, 0.0)), SLEEPER)
		k += SLEEPER_STEP_M
	if _on_bridge(mid):
		return
	var top: float = -RAIL.y - SLEEPER.y * 0.6
	if high < VIADUCT_FROM_M:
		var ua: Vector3 = Vector3(0.0, top, 0.0)
		ctx.flat.add_quad_auto(&"ballast", a - side * BED_TOP_W + ua, b - side * BED_TOP_W + ua, b + side * BED_TOP_W + ua, a + side * BED_TOP_W + ua, Vector3.UP)
		for s2: float in [-1.0, 1.0]:
			var fa: Vector3 = a + side * s2 * BED_FOOT_W
			var fb: Vector3 = b + side * s2 * BED_FOOT_W
			fa.y = CityPlan.ground_height(fa.x, fa.z) - 0.05
			fb.y = CityPlan.ground_height(fb.x, fb.z) - 0.05
			ctx.flat.add_quad_auto(&"ballast", a + side * s2 * BED_TOP_W + ua, b + side * s2 * BED_TOP_W + ua, fb, fa, (Vector3.UP * 0.8 + side * s2).normalized())
			# A car crosses it slowly, a person walks over it.
			ctx.col.add_quad(a + side * s2 * BED_TOP_W + ua, b + side * s2 * BED_TOP_W + ua, fb, fa)
		ctx.col.add_quad(a - side * BED_TOP_W + ua, b - side * BED_TOP_W + ua, b + side * BED_TOP_W + ua, a + side * BED_TOP_W + ua)
		ctx.far_quad(a - side * 2.0, b - side * 2.0, b + side * 2.0, a + side * 2.0, Color(0.27, 0.25, 0.24, 0.0))
		return
	# Viaduct.
	var c: Vector3 = mid + Vector3(0.0, top - 0.45, 0.0)
	ctx.solid.add_box(&"concrete_light", Transform3D(basis, c), Vector3(DECK_W * 2.0, 0.9, len + 0.05), Color.WHITE, false)
	ctx.col.add_quad(a - side * DECK_W + Vector3(0, top, 0), b - side * DECK_W + Vector3(0, top, 0), b + side * DECK_W + Vector3(0, top, 0), a + side * DECK_W + Vector3(0, top, 0))
	for s3: float in [-1.0, 1.0]:
		ctx.solid.add_box(&"steel_grey", Transform3D(basis, mid + side * s3 * (DECK_W - 0.1) + Vector3(0.0, 0.75, 0.0)), Vector3(0.05, 0.05, len + 0.05))
		ctx.solid.add_box(&"steel_grey", Transform3D(Basis.IDENTITY, a + side * s3 * (DECK_W - 0.1) + Vector3(0.0, 0.3, 0.0)), Vector3(0.06, 0.95, 0.06))
	ctx.far_box(c, Vector3(maxf(absf(b.x - a.x), 5.0), 0.9, maxf(absf(b.z - a.z), 5.0)), Color(0.5, 0.49, 0.46, 0.0))
	if floori(run / PILLAR_STEP_M) != floori((run + len) / PILLAR_STEP_M) or high < 3.0:
		var h: float = high + top - 0.8
		if h > 0.2:
			var size: Vector3 = Vector3(3.6, h, 1.4) if high >= 3.0 else Vector3(DECK_W * 2.0, h, len + 0.05)
			ctx.solid.add_box(&"concrete_light" if high >= 3.0 else &"stone_wall", Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), Vector3(mid.x, ground + h * 0.5, mid.z)), size)
			ctx.col.add_box(Vector3(mid.x, ground + h * 0.5, mid.z), size, atan2(d.x, d.z))

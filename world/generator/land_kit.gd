class_name LandKit
extends RefCounted
## Open land for the chunk generator: terrain that follows CityPlan.ground_height and dips under the roads, open
## lots (parks, fields, forests, plazas, parking lots, yards), fences and walls, power lines, container stacks and
## tanks. Every function takes world coordinates and builds only what its chunk owns.

const ROAD_DIP_M: float = 0.45
const ROAD_BLEND_M: float = 5.0
const FINE_CELLS: int = 4
const WIRE_SAG: float = 0.9
const POLE_TOP: float = 8.95
const CONTAINER: Vector3 = Vector3(12.2, 2.6, 2.44)
const CONTAINER_KEYS: Array[StringName] = [&"container_red", &"container_blue", &"container_green", &"container_orange", &"container_grey"]
## Ground steeper than this (normal's y) shows bare rock; inside the quarry already at gentler slopes.
const STEEP_GROUND: float = 0.82
const QUARRY_STEEP: float = 0.9
const NO_LINK: int = -1
const LOT_LIFT: Dictionary[StringName, float] = {&"grass": 0.03, &"wheat": 0.55, &"corn": 0.05, &"dry_grass": 0.03, &"gravel": 0.03,
		&"dirt": 0.03, &"concrete": 0.05, &"sidewalk": 0.1, &"plaza": 0.1, &"asphalt_old": 0.03, &"sand": 0.04, &"planks": 0.12}


# --- Terrain -----------------------------------------------------------------------------------------------------------

## Pieces of road that pull the terrain down (centre line a-b, half width with sidewalk).
class Dip:
	var a: Vector3
	var b: Vector3
	var r: float
	var box: Rect2
	## true = also raise the terrain to the road (tracks and lanes).
	var fill: bool = false
	var link: int = 0


static func _dips(ctx: ChunkContext, net: CityRoadNet) -> Array[Dip]:
	var out: Array[Dip] = []
	var area: Rect2 = ctx.rect.grow(20.0)
	for l: CityRoadNet.Link in net.links:
		if not area.intersects(RoadMesher._link_rect(l)):
			continue
		for i: int in l.pts.size() - 1:
			var d: Dip = Dip.new()
			d.a = l.pts[i]
			d.b = l.pts[i + 1]
			d.fill = RoadMesher.is_earth(l.road)
			d.link = l.index
			d.r = l.road.half + maxf(l.road.sidewalk, l.road.shoulder) + 1.5
			d.box = Rect2(d.a.x, d.a.z, 0.0, 0.0).expand(Vector2(d.b.x, d.b.z)).grow(d.r + ROAD_BLEND_M)
			if d.box.intersects(area):
				out.append(d)
	for n: CityRoadNet.RoadNode in net.nodes:
		if n.turn_radius <= 0.0:
			continue
		var t: Dip = Dip.new()
		t.a = n.turn_center
		t.b = n.turn_center
		t.fill = true
		t.link = -2 - n.index
		t.r = n.turn_radius + 1.5
		t.box = Rect2(t.a.x, t.a.z, 0.0, 0.0).grow(t.r + ROAD_BLEND_M)
		if t.box.intersects(area):
			out.append(t)
	return out


## Terrain height at (x, z) with the roads cut in: the nearest road (its nearest piece) shapes the ground, and nowhere may
## the ground come up through another one.
static func _dipped(x: float, z: float, dips: Array[Dip]) -> float:
	var h: float = CityPlan.ground_height(x, z)
	var p: Vector2 = Vector2(x, z)
	# Nearest piece per link: link -> Vector3(distance, road height, reach).
	var near: Dictionary[int, Vector3] = {}
	var best: int = NO_LINK
	for d: Dip in dips:
		if not d.box.has_point(p):
			continue
		var a: Vector2 = Vector2(d.a.x, d.a.z)
		var ab: Vector2 = Vector2(d.b.x, d.b.z) - a
		var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var dist: float = p.distance_to(a + ab * t)
		var road_y: float = lerpf(d.a.y, d.b.y, t) - ROAD_DIP_M
		if (road_y > h and not d.fill) or dist > d.r + ROAD_BLEND_M:
			continue
		if not near.has(d.link) or dist < near[d.link].x:
			near[d.link] = Vector3(dist, road_y, d.r)
			if best == NO_LINK or dist < near[best].x:
				best = d.link
	if best == NO_LINK:
		return h
	var n: Vector3 = near[best]
	h = lerpf(n.y, h, smoothstep(n.z, n.z + ROAD_BLEND_M, n.x))
	for link: int in near.keys():
		if near[link].x < near[link].z:
			h = minf(h, near[link].y)
	return h


static func _near_dip(r: Rect2, dips: Array[Dip]) -> bool:
	for d: Dip in dips:
		if not d.box.intersects(r):
			continue
		var c: Vector2 = r.get_center()
		var a: Vector2 = Vector2(d.a.x, d.a.z)
		var ab: Vector2 = Vector2(d.b.x, d.b.z) - a
		var t: float = clampf((c - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		if c.distance_to(a + ab * t) < d.r + ROAD_BLEND_M + r.size.x * 0.75:
			return true
	return false


static func _normal_at(x: float, z: float) -> Vector3:
	var e: float = 1.5
	return Vector3(CityPlan.ground_height(x - e, z) - CityPlan.ground_height(x + e, z), e * 2.0,
			CityPlan.ground_height(x, z - e) - CityPlan.ground_height(x, z + e)).normalized()


static func _terrain_key(key: StringName, n: Vector3, x: float, z: float) -> StringName:
	if Vector2(x, z).distance_to(CityPlan.QUARRY_CENTER) < CityPlan.QUARRY_RADIUS:
		return &"rock" if n.y < QUARRY_STEEP else &"gravel"
	return &"rock" if n.y < STEEP_GROUND else key


static func _ground_quad(mb: WorldMeshBuilder, key: StringName, p: Array[Vector3], n: Array[Vector3], shade: float) -> void:
	var s: WorldMeshBuilder.SurfaceData = mb._surface(key)
	var base: int = s.v.size()
	for k: int in 4:
		s.v.append(p[k])
		s.n.append(n[k])
		s.uv.append(Vector2(p[k].x, p[k].z))
		s.uv2.append(Vector2.ZERO)
		s.c.append(Color(shade, shade, shade))
	# Clockwise seen from above.
	if (p[1] - p[0]).cross(p[2] - p[0]).y < 0.0:
		s.i.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	else:
		s.i.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))


## Ground of a sloped chunk: a grid of [param cell] metres, finer beside roads, with holes cut out; trimesh collision.
static func terrain(ctx: ChunkContext, net: CityRoadNet, holes: Array[Rect2], key: StringName, cell: float) -> void:
	var dips: Array[Dip] = _dips(ctx, net)
	var n: int = roundi(ctx.rect.size.x / cell)
	var fine: Array[bool] = []
	fine.resize(n * n)
	for iz: int in n:
		for ix: int in n:
			fine[iz * n + ix] = _near_dip(_cell(ctx, ix, iz, cell), dips)
	for iz: int in n:
		for ix: int in n:
			var r: Rect2 = _cell(ctx, ix, iz, cell)
			var cut: bool = false
			for h: Rect2 in holes:
				if h.intersects(r):
					cut = true
			if cut:
				for q: Rect2 in DistrictGenerator.cut_rects(r, holes):
					_patch(ctx, q, 1, key, dips, [true, true, true, true])
				continue
			if not fine[iz * n + ix]:
				_patch(ctx, r, 1, key, dips, [true, true, true, true])
				continue
			# Edges that touch a coarse cell keep its straight edge (no cracks): west, east, north, south.
			var coarse: Array[bool] = [ix > 0 and not fine[iz * n + ix - 1], ix < n - 1 and not fine[iz * n + ix + 1],
					iz > 0 and not fine[(iz - 1) * n + ix], iz < n - 1 and not fine[(iz + 1) * n + ix]]
			_patch(ctx, r, FINE_CELLS, key, dips, coarse)
	var m: int = 12
	for iz2: int in m:
		for ix2: int in m:
			var r2: Rect2 = Rect2(ctx.rect.position + Vector2(ix2, iz2) * DistrictGenerator.FAR_CELL_M, Vector2.ONE * DistrictGenerator.FAR_CELL_M)
			for q2: Rect2 in DistrictGenerator.cut_rects(r2, holes):
				if q2.size.x < 0.5 or q2.size.y < 0.5:
					continue
				var c: Vector2 = q2.get_center()
				var nn: Vector3 = _normal_at(c.x, c.y)
				var col: Color = DistrictGenerator.FAR_COLORS.get(_terrain_key(key, nn, c.x, c.y), DistrictGenerator.FAR_GROUND)
				ctx.far_quad(_far_point(q2.position.x, q2.position.y), _far_point(q2.end.x, q2.position.y),
						_far_point(q2.end.x, q2.end.y), _far_point(q2.position.x, q2.end.y), col)


static func _far_point(x: float, z: float) -> Vector3:
	return Vector3(x, CityPlan.ground_height(x, z) - 0.6, z)


static func _cell(ctx: ChunkContext, ix: int, iz: int, cell: float) -> Rect2:
	return Rect2(ctx.rect.position + Vector2(ix, iz) * cell, Vector2(cell, cell))


static func _patch(ctx: ChunkContext, r: Rect2, div: int, key: StringName, dips: Array[Dip], straight: Array[bool]) -> void:
	var y: PackedFloat32Array = PackedFloat32Array()
	var w: int = div + 1
	for j: int in w:
		for i: int in w:
			y.append(_dipped(r.position.x + r.size.x * float(i) / float(div), r.position.y + r.size.y * float(j) / float(div), dips))
	if div > 1:
		for k: int in range(1, div):
			var t: float = float(k) / float(div)
			if straight[0]:
				y[k * w] = lerpf(y[0], y[div * w], t)
			if straight[1]:
				y[k * w + div] = lerpf(y[div], y[div * w + div], t)
			if straight[2]:
				y[k] = lerpf(y[0], y[div], t)
			if straight[3]:
				y[div * w + k] = lerpf(y[div * w], y[div * w + div], t)
	var step: Vector2 = r.size / float(div)
	for j2: int in div:
		for i2: int in div:
			var x0: float = r.position.x + step.x * float(i2)
			var z0: float = r.position.y + step.y * float(j2)
			var p: Array[Vector3] = [Vector3(x0, y[j2 * w + i2], z0), Vector3(x0 + step.x, y[j2 * w + i2 + 1], z0),
					Vector3(x0 + step.x, y[(j2 + 1) * w + i2 + 1], z0 + step.y), Vector3(x0, y[(j2 + 1) * w + i2], z0 + step.y)]
			var nn: Array[Vector3] = []
			for q: Vector3 in p:
				nn.append(_normal_at(q.x, q.z))
			var mid: Vector3 = (p[0] + p[2]) * 0.5
			var shade: float = 0.9 + 0.2 * fposmod(sin(floorf(mid.x / 30.0) * 12.99 + floorf(mid.z / 30.0) * 78.2) * 43758.5, 1.0)
			var face: Vector3 = _normal_at(mid.x, mid.z)
			_ground_quad(ctx.flat, _terrain_key(key, face, mid.x, mid.z), p, nn, shade)
			ctx.col.add_quad(p[0], p[1], p[2], p[3])


# --- Open lots -----------------------------------------------------------------------------------------------------------

## A rectangle of ground [param lift] above the terrain, cut into cells on slopes.
static func ground_rect(ctx: ChunkContext, r: Rect2, key: StringName, lift: float) -> void:
	var flat: bool = CityFrame.is_flat(r)
	var step: float = ChunkData.TILE_M if flat else 8.0
	var nx: int = maxi(1, ceili(r.size.x / step))
	var nz: int = maxi(1, ceili(r.size.y / step))
	for j: int in nz:
		for i: int in nx:
			var a: Vector2 = r.position + Vector2(r.size.x * float(i) / float(nx), r.size.y * float(j) / float(nz))
			var b: Vector2 = r.position + Vector2(r.size.x * float(i + 1) / float(nx), r.size.y * float(j + 1) / float(nz))
			var p: Array[Vector3] = [Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), Vector3(a.x, 0.0, b.y)]
			var n: Array[Vector3] = []
			for k: int in 4:
				p[k].y = CityPlan.ground_height(p[k].x, p[k].z) + lift
				n.append(Vector3.UP if flat else _normal_at(p[k].x, p[k].z))
			_ground_quad(ctx.flat, key, p, n, 1.0)
	if flat and lift > 0.08:
		for e: Array in [[r.position.x, r.position.y, r.end.x, r.position.y, Vector3.FORWARD], [r.position.x, r.end.y, r.end.x, r.end.y, Vector3.BACK],
				[r.position.x, r.position.y, r.position.x, r.end.y, Vector3.LEFT], [r.end.x, r.position.y, r.end.x, r.end.y, Vector3.RIGHT]]:
			ctx.flat.add_quad_auto(key, Vector3(e[0], 0.0, e[1]), Vector3(e[2], 0.0, e[3]), Vector3(e[2], lift, e[3]), Vector3(e[0], lift, e[1]), e[4])


static func _at(x: float, z: float, lift: float = 0.0) -> Vector3:
	return Vector3(x, CityPlan.ground_height(x, z) + lift, z)


## An open lot of plan [param p] with ground [param key]. The chunk of its centre builds all of it.
static func open_lot(ctx: ChunkContext, p: Dictionary, key: StringName) -> void:
	var r: Rect2 = p["rect"]
	var kind: StringName = p["kind"]
	if p.has("ground"):
		key = StringName(str(p["ground"]))
	var lift: float = float(p.get("lift", LOT_LIFT.get(key, 0.03)))
	ground_rect(ctx, r, key, lift)
	ctx.far_rect(r, 0.02 + (CityPlan.ground_height(r.get_center().x, r.get_center().y) if CityFrame.is_flat(r) else 0.0), DistrictGenerator.FAR_COLORS.get(key, DistrictGenerator.FAR_GROUND)) \
			if CityFrame.is_flat(r) else null
	if lift > 0.08 and key != &"wheat" and CityFrame.is_flat(r):
		ctx.col.add_box_between(Vector3(r.position.x, 0.0, r.position.y), Vector3(r.end.x, lift, r.end.y))
	var density: float = float(p.get("density", 1.0))
	match kind:
		&"park":
			_park(ctx, r, density, StringName(str(p.get("tree", "tree_round"))))
		&"forest":
			scatter(ctx, r, StringName(str(p.get("tree", "pine"))), 7.0 / sqrt(maxf(density, 0.05)), 0.75, 1.3)
		&"field_corn":
			_rows(ctx, r, &"hedge", 1.7, Vector2(0.55, 1.95), Color(1.5, 1.6, 0.9))
		&"plaza":
			_plaza(ctx, r)
		&"parking":
			_parking(ctx, r, density)
		&"yard":
			if bool(p.get("clutter", false)):
				_clutter(ctx, r)
	if p.has("fence"):
		var h: float = float(p.get("fence_height", 2.4))
		fence(ctx, {"kind": StringName(str(p["fence"])), "height": h, "points": PackedVector3Array([Vector3(r.position.x, 0, r.position.y),
				Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y), Vector3(r.position.x, 0, r.position.y)])})


## Scatters a prop over a rectangle on a shaken grid of [param step] metres.
static func scatter(ctx: ChunkContext, r: Rect2, kind: StringName, step: float, smin: float, smax: float) -> void:
	var nx: int = maxi(1, floori(r.size.x / step))
	var nz: int = maxi(1, floori(r.size.y / step))
	for j: int in nz:
		for i: int in nx:
			var x: float = r.position.x + (float(i) + ctx.rng.randf_range(0.15, 0.85)) * r.size.x / float(nx)
			var z: float = r.position.y + (float(j) + ctx.rng.randf_range(0.15, 0.85)) * r.size.y / float(nz)
			ctx.add_prop(kind, _at(x, z, -0.08), ctx.rng.randf() * TAU, ctx.rng.randf_range(smin, smax))


static func _park(ctx: ChunkContext, r: Rect2, density: float, tree: StringName) -> void:
	var c: Vector2 = r.get_center()
	var w: float = 2.4
	if r.size.x > 24.0 and r.size.y > 24.0:
		# Two crossing paths with benches, a small fountain in the middle.
		ground_rect(ctx, Rect2(c.x - w * 0.5, r.position.y, w, r.size.y), &"plaza", 0.05)
		ground_rect(ctx, Rect2(r.position.x, c.y - w * 0.5, r.size.x, w), &"plaza", 0.045)
		ground_rect(ctx, Rect2(c.x - 4.5, c.y - 4.5, 9.0, 9.0), &"plaza", 0.055)
		ctx.add_prop(&"fountain_small", _at(c.x, c.y, 0.05))
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				ctx.add_prop(&"bench", _at(c.x + sx * 3.4, c.y + sz * 3.4, 0.05), atan2(-sx, -sz))
				ctx.add_lamp(_at(c.x + sx * 5.6, c.y + sz * 5.6), 0.0 if sx < 0.0 else PI, 1)
	var step: float = 9.0 / sqrt(maxf(density, 0.05))
	var nx: int = maxi(1, floori(r.size.x / step))
	var nz: int = maxi(1, floori(r.size.y / step))
	for j: int in nz:
		for i: int in nx:
			var x: float = r.position.x + (float(i) + ctx.rng.randf_range(0.25, 0.75)) * r.size.x / float(nx)
			var z: float = r.position.y + (float(j) + ctx.rng.randf_range(0.25, 0.75)) * r.size.y / float(nz)
			if absf(x - c.x) < 2.4 or absf(z - c.y) < 2.4 or Vector2(x, z).distance_to(c) < 7.0:
				continue
			var roll: float = ctx.rng.randf()
			ctx.add_prop(tree if roll < 0.7 else (&"bush" if roll < 0.9 else &"tree_tall"), _at(x, z, -0.05), ctx.rng.randf() * TAU, ctx.rng.randf_range(0.8, 1.2))


static func _rows(ctx: ChunkContext, r: Rect2, key: StringName, step: float, size: Vector2, color: Color) -> void:
	var n: int = maxi(1, floori(r.size.x / step))
	for k: int in n:
		var x: float = r.position.x + (float(k) + 0.5) * r.size.x / float(n)
		var parts: int = maxi(1, ceili(r.size.y / 55.0))
		for m: int in parts:
			var len: float = r.size.y / float(parts)
			var h: float = size.y * ctx.rng.randf_range(0.88, 1.1)
			ctx.solid.add_box(key, Transform3D(Basis.IDENTITY, _at(x, r.position.y + (float(m) + 0.5) * len, h * 0.5)), Vector3(size.x, h, len), color)


static func _plaza(ctx: ChunkContext, r: Rect2) -> void:
	var n: int = maxi(1, floori(r.size.x / 14.0))
	for k: int in n:
		var x: float = r.position.x + (float(k) + 0.5) * r.size.x / float(n)
		for z: float in [r.position.y + 2.0, r.end.y - 2.0]:
			ctx.add_prop(&"planter" if k % 2 == 0 else &"bench", _at(x, z, 0.1), 0.0 if z < r.get_center().y else PI)
	if r.size.x > 20.0 and r.size.y > 20.0:
		ctx.add_prop(&"fountain_small", _at(r.get_center().x, r.get_center().y, 0.1), 0.0, 1.4)


static func _parking(ctx: ChunkContext, r: Rect2, density: float) -> void:
	# Rows of 5 m bays along x, a 6.5 m lane between two rows.
	var z: float = r.position.y + 1.0
	var row: int = 0
	while z + 5.0 < r.end.y:
		var n: int = floori((r.size.x - 4.0) / 2.7)
		for k: int in n + 1:
			var x: float = r.position.x + 2.0 + float(k) * 2.7
			ctx.flat.add_quad_auto(&"paint_white", _at(x - 0.06, z, 0.045), _at(x + 0.06, z, 0.045), _at(x + 0.06, z + 5.0, 0.045), _at(x - 0.06, z + 5.0, 0.045), Vector3.UP)
			if k < n and ctx.rng.randf() < 0.45 * density:
				ctx.add_parked_car(_at(x + 1.35, z + 2.5, 0.03), (0.0 if ctx.rng.randf() < 0.5 else PI) + ctx.rng.randf_range(-0.03, 0.03))
		z += 5.0 if row % 2 == 1 else 11.5
		row += 1


static func _clutter(ctx: ChunkContext, r: Rect2) -> void:
	var kinds: Array[StringName] = [&"crates", &"pallets", &"barrel", &"tires", &"dumpster", &"cable_drum"]
	var n: int = clampi(roundi(r.get_area() / 90.0), 2, 14)
	for k: int in n:
		var edge: float = ctx.rng.randf_range(0.05, 0.95)
		var x: float = r.position.x + r.size.x * edge
		var z: float = (r.position.y + 1.6) if ctx.rng.randf() < 0.5 else (r.end.y - 1.6)
		ctx.add_prop(kinds[ctx.rng.randi() % kinds.size()], _at(x, z, 0.03), ctx.rng.randf_range(-0.4, 0.4))


# --- Fences and walls ----------------------------------------------------------------------------------------------------

## A fence along points: {kind, points, height}. Kinds: chain, iron, wood, wall (garden wall), concrete, hedge, rail
## (promenade railing), barbed (chain link with barbed wire).
static func fence(ctx: ChunkContext, f: Dictionary) -> void:
	var pts: PackedVector3Array = f["points"]
	var kind: StringName = StringName(str(f.get("kind", "chain")))
	var h: float = float(f.get("height", 2.0))
	var lift: float = float(f.get("lift", 0.0))
	for i: int in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var len: float = Vector2(b.x - a.x, b.z - a.z).length()
		var n: int = maxi(1, ceili(len / 12.0))
		for k: int in n:
			var p0: Vector3 = a.lerp(b, float(k) / float(n))
			var p1: Vector3 = a.lerp(b, float(k + 1) / float(n))
			if ctx.owns((p0 + p1) * 0.5):
				p0.y = maxf(p0.y, CityPlan.ground_height(p0.x, p0.z)) + lift
				p1.y = maxf(p1.y, CityPlan.ground_height(p1.x, p1.z)) + lift
				_fence_piece(ctx, kind, p0, p1, h)


static func _fence_piece(ctx: ChunkContext, kind: StringName, a: Vector3, b: Vector3, h: float) -> void:
	var d: Vector3 = b - a
	var run: float = d.length()
	if run < 0.2:
		return
	var yaw: float = atan2(d.x, d.z)
	var basis: Basis = Basis.looking_at(-d.normalized(), Vector3.UP)
	var mid: Vector3 = (a + b) * 0.5
	var up: Vector3 = Vector3.UP
	var side: Vector3 = Vector3(d.z, 0.0, -d.x).normalized()
	var thick: float = 0.12
	match kind:
		&"chain", &"barbed":
			ctx.solid.add_quad(&"chain_link~", a, b, b + up * h, a + up * h, side, PackedVector2Array([Vector2(0, 0), Vector2(run, 0), Vector2(run, h), Vector2(0, h)]),
					PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), Color.WHITE)
			var n: int = maxi(1, roundi(run / 3.0))
			for k: int in n:
				ctx.solid.add_box(&"steel_grey", Transform3D(Basis.IDENTITY, a.lerp(b, float(k) / float(n)) + up * (h * 0.5)), Vector3(0.07, h, 0.07))
			ctx.solid.add_box(&"steel_grey", Transform3D(basis, mid + up * h), Vector3(0.05, 0.05, run))
			if kind == &"barbed":
				for y: float in [0.15, 0.3]:
					ctx.solid.add_box(&"wire", Transform3D(basis, mid + up * (h + y) + side * y * 0.6), Vector3(0.025, 0.025, run))
		&"iron", &"rail":
			var step: float = 0.16 if kind == &"iron" else 1.6
			var n2: int = maxi(1, roundi(run / step))
			var key: StringName = &"iron_black"
			for k2: int in n2:
				ctx.solid.add_box(key, Transform3D(Basis.IDENTITY, a.lerp(b, (float(k2) + 0.5) / float(n2)) + up * (h * 0.5)),
						Vector3(0.03, h, 0.03) if kind == &"iron" else Vector3(0.09, h, 0.09))
			for y2: float in ([0.15, h - 0.12] if kind == &"iron" else [h * 0.35, h * 0.65, h]):
				ctx.solid.add_box(key, Transform3D(basis, mid + up * y2), Vector3(0.05, 0.06, run))
		&"wood":
			var n3: int = maxi(1, roundi(run / 2.4))
			for k3: int in n3:
				ctx.solid.add_box(&"wood_dark", Transform3D(Basis.IDENTITY, a.lerp(b, float(k3) / float(n3)) + up * (h * 0.5)), Vector3(0.12, h, 0.12))
			for y3: float in [h * 0.4, h * 0.85]:
				ctx.solid.add_box(&"wood_light", Transform3D(basis, mid + up * y3), Vector3(0.05, 0.16, run))
		&"planks":
			ctx.solid.add_box(&"wood_light", Transform3D(basis, mid + up * (h * 0.5)), Vector3(0.06, h, run))
		&"hedge":
			ctx.solid.add_box(&"hedge", Transform3D(basis, mid + up * (h * 0.5)), Vector3(0.8, h, run))
			thick = 0.8
		&"concrete":
			ctx.solid.add_box(&"concrete_light", Transform3D(basis, mid + up * (h * 0.5 - 0.15)), Vector3(0.25, h + 0.3, run + 0.02))
			thick = 0.25
		_:
			CityBuildings.garden_wall(ctx, a, b, h, func(q: Vector3) -> float: return CityPlan.ground_height(q.x, q.z))
			return
	ctx.col.add_box(mid + up * (h * 0.5), Vector3(thick, h + absf(d.y), run), yaw)


# --- Power lines -----------------------------------------------------------------------------------------------------------

## Poles every [param spacing] m along the polyline [param points], with wires.
static func power_line(ctx: ChunkContext, points: PackedVector3Array, spacing: float) -> void:
	var row: PackedVector3Array = PackedVector3Array()
	for i: int in points.size() - 1:
		var n: int = maxi(1, roundi(points[i].distance_to(points[i + 1]) / spacing))
		for k: int in n:
			row.append(points[i].lerp(points[i + 1], float(k) / float(n)))
	row.append(points[points.size() - 1])
	for i2: int in row.size():
		row[i2].y = CityPlan.ground_height(row[i2].x, row[i2].z)
	pole_row(ctx, row)


## Poles exactly at [param pts], wires between neighbours.
static func pole_row(ctx: ChunkContext, pts: PackedVector3Array) -> void:
	for i: int in pts.size():
		var d: Vector3 = pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var yaw: float = atan2(d.x, d.z)
		if ctx.owns(pts[i]):
			ctx.add_prop(&"power_pole", pts[i], yaw)
		if i == pts.size() - 1:
			continue
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		if not ctx.owns((a + b) * 0.5):
			continue
		var e: Vector3 = b - a
		var side: Vector3 = Vector3(e.z, 0.0, -e.x).normalized()
		for o: float in [-1.1, 0.45, 1.1]:
			var last: Vector3 = a + side * o + Vector3(0.0, POLE_TOP, 0.0)
			for k: int in range(1, 5):
				var t: float = float(k) / 4.0
				var q: Vector3 = a.lerp(b, t) + side * o + Vector3(0.0, POLE_TOP - WIRE_SAG * 4.0 * t * (1.0 - t), 0.0)
				var w: Vector3 = q - last
				ctx.solid.add_box(&"wire", Transform3D(Basis.looking_at(-w.normalized(), Vector3.UP), (q + last) * 0.5), Vector3(0.035, 0.035, w.length()))
				last = q


# --- Industry ------------------------------------------------------------------------------------------------------------

## Stacked shipping containers in a lot: rows along the lot's width, aisles between them. p: rows, high, density.
static func containers(ctx: ChunkContext, p: Dictionary) -> void:
	var r: Rect2 = p["rect"]
	ground_rect(ctx, r, StringName(str(p.get("ground", "concrete"))), 0.04)
	ctx.far_rect(r, 0.02, DistrictGenerator.FAR_COLORS[&"concrete"])
	var high: int = int(p.get("high", 3))
	var density: float = float(p.get("density", 0.85))
	var aisle: float = float(p.get("aisle", 7.0))
	var z: float = r.position.y + 1.6
	while z + CONTAINER.z * 2.0 + 0.3 < r.end.y:
		var x: float = r.position.x + 1.0
		while x + CONTAINER.x < r.end.x:
			for k: int in 2:
				if ctx.rng.randf() > density:
					continue
				var n: int = ctx.rng.randi_range(1, high)
				var zc: float = z + CONTAINER.z * (float(k) + 0.5) + 0.15 * float(k)
				for level: int in n:
					container(ctx, Vector3(x + CONTAINER.x * 0.5, 0.04 + CONTAINER.y * float(level), zc), PI * 0.5, CONTAINER_KEYS[ctx.rng.randi() % CONTAINER_KEYS.size()])
				var h: float = CONTAINER.y * float(n)
				var c: Vector3 = Vector3(x + CONTAINER.x * 0.5, h * 0.5 + 0.04, zc)
				ctx.col.add_box(c, Vector3(CONTAINER.x, h, CONTAINER.z))
				ctx.far_box(c, Vector3(CONTAINER.x, h, CONTAINER.z), MaterialPalette.kit_color(MaterialPalette.kit_index(CONTAINER_KEYS[(n + k) % CONTAINER_KEYS.size()])) * Color(1, 1, 1, 0))
			x += CONTAINER.x + 0.5
		z += CONTAINER.z * 2.0 + 0.3 + aisle


## One container (long side along local Z after [param yaw]), base centre at [param at]. No collision.
static func container(ctx: ChunkContext, at: Vector3, yaw: float, key: StringName) -> void:
	var b: Basis = Basis(Vector3.UP, yaw)
	var c: Vector3 = at + Vector3(0.0, CONTAINER.y * 0.5, 0.0)
	ctx.solid.add_box(key, Transform3D(b, c), Vector3(CONTAINER.z - 0.1, CONTAINER.y - 0.1, CONTAINER.x - 0.1), Color.WHITE, false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			ctx.solid.add_box(key, Transform3D(b, c + b * Vector3(sx * (CONTAINER.z * 0.5 - 0.06), 0.0, sz * (CONTAINER.x * 0.5 - 0.06))), Vector3(0.14, CONTAINER.y, 0.14), Color(0.75, 0.75, 0.75))
		for k: int in 7:
			ctx.solid.add_box(key, Transform3D(b, c + b * Vector3(sx * (CONTAINER.z * 0.5 - 0.035), 0.0, (float(k) - 3.0) * 1.6)), Vector3(0.05, CONTAINER.y - 0.3, 0.5), Color(0.82, 0.82, 0.82))
		ctx.solid.add_box(&"steel_grey", Transform3D(b, c + b * Vector3(sx * 0.35, 0.0, CONTAINER.x * 0.5 - 0.02)), Vector3(0.05, CONTAINER.y - 0.3, 0.05))


## Storage tanks in a lot. p: count, radius, height, key.
static func tanks(ctx: ChunkContext, p: Dictionary) -> void:
	var r: Rect2 = p["rect"]
	ground_rect(ctx, r, StringName(str(p.get("ground", "gravel"))), 0.03)
	var radius: float = float(p.get("radius", 7.0))
	var h: float = float(p.get("height", 11.0))
	var step: float = radius * 2.0 + 4.0
	var nx: int = maxi(1, floori(r.size.x / step))
	var nz: int = maxi(1, floori(r.size.y / step))
	var key: StringName = StringName(str(p.get("key", "steel_white")))
	for j: int in nz:
		for i: int in nx:
			var at: Vector3 = Vector3(r.position.x + r.size.x * (float(i) + 0.5) / float(nx), 0.0, r.position.y + r.size.y * (float(j) + 0.5) / float(nz))
			ctx.solid.add_cylinder(&"concrete_dark", at, radius + 0.6, radius + 0.6, 0.5, 18)
			ctx.solid.add_cylinder(key, at + Vector3(0.0, 0.5, 0.0), radius, radius, h, 20)
			ctx.solid.add_cylinder(key, at + Vector3(0.0, 0.5 + h, 0.0), radius, radius * 0.2, radius * 0.22, 20)
			for y: float in [0.35, 0.68, 1.0]:
				ctx.solid.add_cylinder(&"steel_grey", at + Vector3(0.0, 0.4 + h * y, 0.0), radius + 0.1, radius + 0.1, 0.16, 20)
			# A stair that winds a quarter round the tank.
			for k: int in 16:
				var a: float = float(k) / 15.0 * PI * 0.75
				var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
				ctx.solid.add_box(&"steel_yellow", Transform3D(Basis(Vector3.UP, -a), at + d * (radius + 0.45) + Vector3(0.0, 0.7 + (h - 0.4) * float(k) / 15.0, 0.0)), Vector3(0.9, 0.06, 1.3))
			ctx.col.add_pole(at, radius + 0.3, h + 1.0)
			ctx.far_box(at + Vector3(0.0, h * 0.5 + 0.5, 0.0), Vector3(radius * 1.75, h + 1.0, radius * 1.75), Color(0.72, 0.72, 0.7, 0.0))

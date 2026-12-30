class_name FrameBuilder
extends RefCounted
## The connecting world of one chunk: river walls with promenades and the lower walk, the sea front, the three
## bridges, the river tunnel and the freight track. All places come from CityFrame / CityPlan.

const WALL_BOTTOM_Y: float = -4.5
const STEP_M: float = 25.0
const RAIL_H: float = 1.05
const NATURAL_EAST_X: float = 2940.0
const LOWER_X0: float = 470.0
const LOWER_X1: float = 2370.0
const LOWER_STEP_M: float = 240.0
const STAIR_W: float = 2.2
const STAIR_STEPS: int = 5
const SHORE_CITY_Z1: float = 2500.0
const SHORE_CITY_Z0: float = 90.0
const DOCK_Z1: float = 1180.0
const LAMP_STEP_M: float = 32.0


static func build_chunk(ctx: ChunkContext, net: RoadNetwork) -> void:
	_river_bank(ctx, CityPlan.RIVER_Z1, 1.0)
	_river_bank(ctx, CityPlan.RIVER_Z0, -1.0)
	_sea_front(ctx)
	BridgeBuilder.build(ctx, net)
	TunnelBuilder.build(ctx, net)
	TrackBuilder.build(ctx, CityFrame.freight_track(net), CityFrame.rail_crossings(net))


## X ranges on the bank at z where the Liberty Bridge's ramp stands on the promenade.
static func _bank_blocked(x: float) -> bool:
	return absf(x - CityPlan.LIBERTY_BRIDGE_X) < CityFrame.BRIDGE_LIBERTY_HALF + CityFrame.BRIDGE_WALK + 0.6


## One river bank (side +1 = south bank, land toward +z).
static func _river_bank(ctx: ChunkContext, z: float, side: float) -> void:
	if ctx.rect.end.y < z - 30.0 or ctx.rect.position.y > z + 30.0:
		return
	var x: float = maxf(ctx.rect.position.x, CityPlan.RIVER_X0)
	var end: float = ctx.rect.end.x
	while x < end - 0.1:
		var x1: float = minf(x + STEP_M, end)
		var mid: Vector3 = Vector3((x + x1) * 0.5, 0.0, z + side * 0.5)
		if ctx.owns(mid):
			if mid.x > NATURAL_EAST_X:
				_natural_bank(ctx, Vector3(x, 0.0, z), Vector3(x1, 0.0, z), Vector3(0.0, 0.0, -side))
			else:
				_wall_piece(ctx, Vector3(x, 0.0, z), Vector3(x1, 0.0, z), Vector3(0.0, 0.0, -side), not _bank_blocked(mid.x))
				_promenade_piece(ctx, x, x1, z, side)
		x = x1
	_lower_walk(ctx, z, side)


## Quay wall from a to b; [param out] points to the water.
static func _wall_piece(ctx: ChunkContext, a: Vector3, b: Vector3, out: Vector3, railing: bool) -> void:
	var len: float = a.distance_to(b)
	var up: Vector3 = Vector3.UP
	var uv: PackedVector2Array = PackedVector2Array([Vector2(0.0, WALL_BOTTOM_Y), Vector2(len, WALL_BOTTOM_Y), Vector2(len, 0.0), Vector2.ZERO])
	ctx.flat.add_quad(&"facade_stone_grey", a + up * WALL_BOTTOM_Y, b + up * WALL_BOTTOM_Y, b, a, out, uv, uv, Color(0.5, 0.5, 0.0, 0.4))
	var mid: Vector3 = (a + b) * 0.5
	var along_x: bool = absf(b.x - a.x) > absf(b.z - a.z)
	ctx.solid.add_box(&"concrete_light", Transform3D(Basis.IDENTITY, mid - out * 0.3 + up * 0.1), Vector3(len, 0.2, 0.8) if along_x else Vector3(0.8, 0.2, len))
	ctx.col.add_box(mid - out * 0.5 + up * (WALL_BOTTOM_Y * 0.5), Vector3(len, -WALL_BOTTOM_Y, 1.0) if along_x else Vector3(1.0, -WALL_BOTTOM_Y, len))
	ctx.far_quad(a + up * -2.5, b + up * -2.5, b, a, Color(0.42, 0.41, 0.4, 0.0))
	if railing:
		LandKit._fence_piece(ctx, &"rail", a - out * 0.3 + up * 0.2, b - out * 0.3 + up * 0.2, RAIL_H)


static func _natural_bank(ctx: ChunkContext, a: Vector3, b: Vector3, out: Vector3) -> void:
	var w: Vector3 = out * 11.0
	var drop: Vector3 = Vector3(0.0, -3.6, 0.0)
	var p: Array[Vector3] = [a, b, b + w + drop, a + w + drop]
	for q: Vector3 in [a, b]:
		if CityPlan.ground_height(q.x, q.z) > 0.05:
			pass
	var n: Vector3 = (Vector3.UP * 11.0 + out * 3.6).normalized()
	ctx.flat.add_quad_auto(&"rock", p[0], p[1], p[2], p[3], n)
	ctx.col.add_quad(p[0], p[1], p[2], p[3])
	ctx.far_quad(p[0], p[1], p[2], p[3], DistrictGenerator.FAR_COLORS[&"rock"])
	for k: int in 3:
		var t: float = ctx.rng.randf()
		var d: float = ctx.rng.randf_range(0.2, 0.7)
		var at: Vector3 = a.lerp(b, t) + w * d + drop * d
		ctx.solid.add_sphere(&"stone_wall", at, Vector3(ctx.rng.randf_range(0.8, 2.0), ctx.rng.randf_range(0.5, 1.1), ctx.rng.randf_range(0.8, 1.8)), 4, 6)


static func _promenade_piece(ctx: ChunkContext, x0: float, x1: float, z: float, side: float) -> void:
	var deep: float = CityFrame.PROMENADE_SOUTH_M if side > 0.0 else CityPlan.RIVER_Z0 - CityFrame.PROMENADE_NORTH_Z
	var mid: float = (x0 + x1) * 0.5
	if x0 < CityPlan.SHORE_X + 0.1:
		return
	var r: Rect2 = Rect2(x0, z if side > 0.0 else z - deep, x1 - x0, deep)
	if side < 0.0:
		# North bank: a paved strip at the edge, grass up to the freight track.
		LandKit.ground_rect(ctx, Rect2(x0, z - 7.0, x1 - x0, 7.0), &"plaza", 0.02)
		LandKit.ground_rect(ctx, Rect2(x0, z - deep, x1 - x0, deep - 7.0), &"grass", 0.015)
	else:
		LandKit.ground_rect(ctx, r, &"plaza", 0.02)
	if _bank_blocked(mid) or absf(mid - CityPlan.HARBOR_BRIDGE_X) < 20.0 or absf(mid - CityPlan.EAST_BRIDGE_X) < 24.0:
		return
	var k: int = roundi(x0 / STEP_M)
	var yaw: float = PI if side > 0.0 else 0.0
	match k % 4:
		0:
			ctx.add_lamp(Vector3(mid, 0.02, z + side * 1.6), PI * 0.5, 1)
			ctx.add_prop(&"bench", Vector3(mid + 6.0, 0.02, z + side * 2.2), yaw)
		1:
			ctx.add_prop(&"tree_round", Vector3(mid, 0.0, z + side * (deep - 2.2)), float(k), 0.9)
			ctx.add_prop(&"trash_can", Vector3(mid + 5.0, 0.02, z + side * 1.4))
		2:
			ctx.add_prop(&"bench", Vector3(mid, 0.02, z + side * 2.2), yaw)
			ctx.add_prop(&"planter", Vector3(mid + 8.0, 0.02, z + side * 6.0))
		_:
			ctx.add_prop(&"tree_street", Vector3(mid, 0.0, z + side * (deep - 2.0)), float(k), 1.0)


## The narrow walk below the quay wall, with stairs from the promenade and gaps for boats.
static func _lower_walk(ctx: ChunkContext, z: float, side: float) -> void:
	var y: float = CityFrame.LOWER_WALK_Y
	var w: float = CityFrame.LOWER_WALK_W
	var x: float = maxf(ctx.rect.position.x, LOWER_X0)
	var end: float = minf(ctx.rect.end.x, LOWER_X1)
	var zc: float = z - side * w * 0.5
	if not ctx.owns(Vector3(clampf(x + 1.0, ctx.rect.position.x, ctx.rect.end.x - 1.0), 0.0, z - side * 0.5)) or x >= end:
		return
	while x < end - 0.1:
		var x1: float = minf(minf(x + STEP_M, end), end)
		var mid: float = (x + x1) * 0.5
		var c: Vector3 = Vector3(mid, y - 0.4, zc)
		ctx.solid.add_box(&"concrete_light", Transform3D(Basis.IDENTITY, c), Vector3(x1 - x, 0.8, w), Color.WHITE, false)
		ctx.col.add_box(c, Vector3(x1 - x, 0.8, w))
		for px: float in [x + 2.0, x1 - 2.0]:
			ctx.solid.add_box(&"concrete_dark", Transform3D(Basis.IDENTITY, Vector3(px, (y + WALL_BOTTOM_Y) * 0.5 - 0.3, z - side * (w - 0.6))), Vector3(0.5, y - WALL_BOTTOM_Y, 0.5))
		var k: int = roundi(x / STEP_M)
		if k % 10 != 4:
			LandKit._fence_piece(ctx, &"rail", Vector3(x, y, z - side * (w - 0.12)), Vector3(x1, y, z - side * (w - 0.12)), 0.95)
		x = x1
	# Stairs: five steps straight down from a gap in the railing (the gap is a gate post pair over the rail).
	var s: float = ceilf(maxf(ctx.rect.position.x, LOWER_X0 + 20.0) / LOWER_STEP_M) * LOWER_STEP_M
	while s < end - 20.0:
		if not _bank_blocked(s) and absf(s - CityPlan.HARBOR_BRIDGE_X) > 24.0 and absf(s - CityPlan.EAST_BRIDGE_X) > 24.0:
			_stairs(ctx, s, z, side)
		s += LOWER_STEP_M


static func _stairs(ctx: ChunkContext, x: float, z: float, side: float) -> void:
	var drop: float = -CityFrame.LOWER_WALK_Y + 0.2
	var step_h: float = drop / float(STAIR_STEPS)
	for k: int in STAIR_STEPS:
		var h: float = drop - step_h * float(k)
		ctx.solid.add_box(&"concrete_light", Transform3D(Basis.IDENTITY, Vector3(x, CityFrame.LOWER_WALK_Y + h * 0.5, z - side * (0.18 + 0.36 * float(k)))),
				Vector3(STAIR_W, h, 0.36))
	var top: Vector3 = Vector3(x, 0.2, z)
	var low: Vector3 = Vector3(x, CityFrame.LOWER_WALK_Y, z - side * 0.36 * float(STAIR_STEPS))
	var half: Vector3 = Vector3(STAIR_W * 0.5, 0.0, 0.0)
	ctx.col.add_quad(top - half, top + half, low + half, low - half)
	for sx: float in [-1.0, 1.0]:
		var post: Vector3 = Vector3(x + sx * (STAIR_W * 0.5 + 0.15), 0.0, z + side * 0.3)
		ctx.solid.add_box(&"stone_wall", Transform3D(Basis.IDENTITY, post + Vector3(0.0, 0.75, 0.0)), Vector3(0.4, 1.5, 0.5))
		ctx.solid.add_box(&"iron_black", Transform3D(Basis.looking_at((low - top).normalized(), Vector3.UP), (top + low) * 0.5 + Vector3(sx * STAIR_W * 0.5, 0.95, 0.0)),
				Vector3(0.05, 0.05, top.distance_to(low)))


# --- Sea front -----------------------------------------------------------------------------------------------------------

static func _sea_front(ctx: ChunkContext) -> void:
	var x: float = CityPlan.SHORE_X
	if ctx.coord.x != 0:
		return
	var z: float = ctx.rect.position.y
	while z < ctx.rect.end.y - 0.1:
		var z1: float = z + STEP_M
		var mid: float = (z + z1) * 0.5
		var a: Vector3 = Vector3(x, 0.0, z)
		var b: Vector3 = Vector3(x, 0.0, z1)
		var out: Vector3 = Vector3.LEFT
		if mid > CityPlan.RIVER_Z0 and mid < CityPlan.RIVER_Z1:
			z = z1
			continue
		if mid < SHORE_CITY_Z0 or mid > SHORE_CITY_Z1:
			_natural_bank(ctx, a, b, out)
		elif mid < DOCK_Z1:
			_wall_piece(ctx, a, b, out, false)
			ctx.add_prop(&"bollard", Vector3(x + 1.2, 0.2, mid), 0.0, 1.3)
			for tz: float in [z + 6.0, z1 - 6.0]:
				ctx.solid.add_cylinder(&"car_tire", Vector3(x - 0.18, -1.2, tz), 0.45, 0.45, 0.3, 10, Basis(Vector3.BACK, PI * 0.5))
		else:
			_wall_piece(ctx, a, b, out, true)
			_boardwalk(ctx, z, z1, mid)
		z = z1


## Wooden boardwalk, palms and grass between the sea and the coast road.
static func _boardwalk(ctx: ChunkContext, z0: float, z1: float, mid: float) -> void:
	var x: float = CityPlan.SHORE_X
	var road_edge: float = CityPlan.COAST_ROAD_X - CityFrame.COAST_HALF - CityFrame.COAST_SIDEWALK
	LandKit.ground_rect(ctx, Rect2(x + 0.7, z0, 9.0, z1 - z0), &"planks", 0.06)
	LandKit.ground_rect(ctx, Rect2(x + 9.7, z0, 4.0, z1 - z0), &"sand", 0.03)
	LandKit.ground_rect(ctx, Rect2(x + 13.7, z0, road_edge - x - 13.7, z1 - z0), &"grass", 0.03)
	var k: int = roundi(z0 / STEP_M)
	if absf(mid - CityPlan.RIVER_Z1) < 26.0:
		return
	ctx.add_prop(&"palm", Vector3(x + 12.0, 0.0, mid), float(k) * 1.7, 0.9 + 0.2 * float(k % 3))
	ctx.add_prop(&"palm", Vector3(road_edge - 4.0, 0.0, mid + 9.0), float(k) * 2.3, 1.0)
	ctx.add_prop(&"bush" if k % 2 == 0 else &"tree_round", Vector3(x + 32.0 + 7.0 * float(k % 3), 0.0, mid - 6.0), float(k), 1.0)
	if k % 2 == 0:
		ctx.add_prop(&"bench", Vector3(x + 7.6, 0.06, mid), -PI * 0.5)
		ctx.add_lamp(Vector3(x + 9.4, 0.06, mid + 6.0), PI, 1)
	elif k % 4 == 1:
		ctx.add_prop(&"trash_can", Vector3(x + 8.6, 0.06, mid))
		ctx.add_prop(&"picnic_table", Vector3(x + 26.0, 0.03, mid), 0.4)

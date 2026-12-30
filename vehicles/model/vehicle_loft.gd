class_name VehicleLoft
extends RefCounted
## Builds car bodies from a VehicleShape: a lofted lower body (crowned hood and trunk, rounded shoulders, curved
## sides, real wheel arches), the glasshouse (curved windshield, side windows, posts, roof), the interior that is
## seen through the glass (dash, seats, steering wheel), wheels, lamps, bumpers, door seams and people.
## Everything goes into a VehicleKit (one surface + glass). Far meshes use the same functions with fewer steps.

const SECTION_COLUMNS: int = 11
const SEAM_WIDTH: float = 0.012
const LIFT: float = 0.004


## Section of the body at z: 11 points from the roof line's middle over the shoulder down to the rocker (x >= 0).
static func section(shape: VehicleShape, z: float) -> PackedVector3Array:
	var w: float = shape.half_at(z)
	var top: float = shape.deck_at(z)
	var low: float = shape.bottom_at(z)
	var arch: float = shape.arch_at(z)
	var c: float = shape.crown
	var h: float = top - low
	var pts: PackedVector3Array = PackedVector3Array()
	var xs: PackedFloat32Array = PackedFloat32Array([0.0, 0.38, 0.7, 0.88, 0.955, 0.988, 1.0, 1.0, 0.992,
			1.0 - shape.tuck * 0.45, 1.0 - shape.tuck])
	var ys: PackedFloat32Array = PackedFloat32Array([top + c, top + c * 0.86, top + c * 0.5, top,
			top - shape.shoulder * 0.35, top - shape.shoulder, low + h * 0.62, low + h * 0.42, low + h * 0.2, low + h * 0.05,
			low])
	var flare: float = 0.0
	if arch > low + 0.001:
		flare = 0.022
	for k: int in SECTION_COLUMNS:
		var x: float = xs[k] * w
		var y: float = ys[k]
		if k >= 5 and y < arch:
			y = arch
			x = w * lerpf(0.99, 1.0, 0.5) + flare
		elif k >= 6 and flare > 0.0:
			x += flare * clampf(1.0 - (y - arch) / 0.16, 0.0, 1.0)
		pts.append(Vector3(x, y, z))
	return pts


## Point on the body's side at (z, y), pushed out by [param lift]. side = +1 left (+X), -1 right.
static func side_point(shape: VehicleShape, z: float, y: float, side: float, lift: float = LIFT) -> Vector3:
	var pts: PackedVector3Array = section(shape, z)
	for k: int in range(4, SECTION_COLUMNS):
		if y >= pts[k].y:
			var a: Vector3 = pts[k - 1]
			var b: Vector3 = pts[k]
			var t: float = clampf((a.y - y) / maxf(a.y - b.y, 0.0001), 0.0, 1.0)
			return Vector3((lerpf(a.x, b.x, t) + lift) * side, y, z)
	return Vector3((pts[SECTION_COLUMNS - 1].x + lift) * side, y, z)


## Stations (z) of the loft from the front to the back: even steps, dense over the wheel arches, and the paint cuts.
static func stations(shape: VehicleShape, far: bool) -> PackedFloat32Array:
	var zs: Array[float] = []
	var nose: float = shape.nose()
	var tail: float = shape.tail()
	var step: float = 0.5 if far else 0.2
	var z: float = nose
	while z > tail:
		if not shape.in_arch(z):
			zs.append(z)
		z -= step
	for p: Vector2 in shape.half + shape.deck:
		if not far or p.x > nose - 0.3 or p.x < tail + 0.3:
			zs.append(clampf(p.x, tail, nose))
	zs.append(tail)
	var arch_steps: int = 4 if far else 9
	for a: float in shape.axles:
		for k: int in arch_steps + 1:
			zs.append(a + shape.arch_radius * cos(PI * float(k) / float(arch_steps)))
		zs.append(a + shape.arch_radius + 0.002)
		zs.append(a - shape.arch_radius - 0.002)
	for r: Vector2 in shape.second_paint:
		zs.append(r.x)
		zs.append(r.y)
	zs.sort()
	zs.reverse()
	var out: PackedFloat32Array = PackedFloat32Array()
	for v: float in zs:
		if v > nose + 0.0001 or v < tail - 0.0001:
			continue
		if out.is_empty() or out[out.size() - 1] - v > 0.0015:
			out.append(v)
	return out


## The lower body with its closed nose and tail.
static func body(kit: VehicleKit, shape: VehicleShape, paint: int = VehicleKit.Part.PAINT_A) -> void:
	var zs: PackedFloat32Array = stations(shape, kit.far)
	var rows: Array[PackedVector3Array] = []
	for z: float in zs:
		var half_pts: PackedVector3Array = section(shape, z)
		var row: PackedVector3Array = PackedVector3Array()
		for k: int in range(SECTION_COLUMNS - 1, 0, -1):
			row.append(Vector3(half_pts[k].x, half_pts[k].y, z))
		for k: int in SECTION_COLUMNS:
			row.append(Vector3(-half_pts[k].x, half_pts[k].y, z))
		rows.append(row)
	var columns: int = SECTION_COLUMNS * 2 - 1
	kit.use(paint)
	kit.grid_surface(rows, Vector3(0.0, shape.bottom_at(0.0), 0.0), func(r: int, c: int) -> Vector2i:
		var mid: float = (zs[r] + zs[r + 1]) * 0.5
		var k: int = SECTION_COLUMNS - 1 - c if c < SECTION_COLUMNS - 1 else c - SECTION_COLUMNS + 2
		# k = the lower point of the cell on its side (1 .. 10).
		# The deck under the windows is the inside of the car: dark, not paint.
		if mid < shape.glass_z.x - 0.12 and mid > shape.glass_z.w + 0.12 and k <= SECTION_COLUMNS / 2 \
				and rows[r][SECTION_COLUMNS - 1 - k].x < shape.glass_half_base * 1.01:
			return Vector2i(VehicleKit.Part.TINT_DECAL, 2)
		if shape.cladding > 0.0 and k >= 9:
			return Vector2i(VehicleKit.Part.FIXED, VehicleKit.Finish.MATTE)
		if k > shape.second_paint_rows.x and k <= shape.second_paint_rows.y:
			for range_z: Vector2 in shape.second_paint:
				if mid < range_z.x and mid > range_z.y:
					return Vector2i(VehicleKit.Part.PAINT_B, 0)
		return Vector2i(paint, 0))
	# Nose and tail caps.
	for end: int in 2:
		var row2: PackedVector3Array = rows[0] if end == 0 else rows[rows.size() - 1]
		var cap: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
		for k: int in SECTION_COLUMNS:
			cap[0].append(row2[k])
			cap[1].append(row2[columns - 1 - k])
		kit.use(paint)
		kit.grid_facing(cap, Vector3.BACK if end == 0 else Vector3.FORWARD)
	_underside(kit, shape)


## Dark floor, wheel wells and the lip of every arch.
static func _underside(kit: VehicleKit, shape: VehicleShape) -> void:
	kit.use(VehicleKit.Part.FIXED, Color(0.02, 0.02, 0.022), VehicleKit.Finish.MATTE)
	var low: float = shape.bottom_at(0.0) + 0.03
	var length: float = shape.nose() - shape.tail()
	kit.box(Vector3(shape.half_at(0.0) * 1.7, 0.05, length * 0.94), Transform3D(Basis.IDENTITY,
			Vector3(0.0, low, (shape.nose() + shape.tail()) * 0.5)))
	for a: float in shape.axles:
		var steps: int = 5 if kit.far else 9
		for side: float in [1.0, -1.0]:
			var rows: Array[PackedVector3Array] = []
			for k: int in steps + 1:
				var ang: float = lerpf(-0.35, PI + 0.35, float(k) / float(steps))
				var r: float = shape.arch_radius - 0.004
				var z: float = a + cos(ang) * r
				var y: float = maxf(shape.wheel_radius + sin(ang) * r, shape.bottom_at(z))
				var outer: float = shape.half_at(z) + 0.012
				rows.append(PackedVector3Array([Vector3(outer * side, y, z), Vector3(maxf(shape.track - shape.wheel_width * 0.8,
						0.2) * side, y, z)]))
			kit.grid_facing(rows, Vector3.DOWN)
			# Back wall of the wheel well.
			var wall_x: float = maxf(shape.track - shape.wheel_width * 0.8, 0.2)
			kit.box(Vector3(0.02, shape.arch_radius + 0.1, shape.arch_radius * 1.9), Transform3D(Basis.IDENTITY,
					Vector3(wall_x * side, shape.wheel_radius + shape.arch_radius * 0.4, a)))


## Point of the glasshouse side at u (0 = A post .. 1 = C post) and v (0 = belt .. 1 = roof).
static func glass_point(shape: VehicleShape, u: float, v: float, side: float, lift: float = 0.0) -> Vector3:
	var g: Vector4 = shape.glass_z
	var z0: float = lerpf(g.x, g.w, u)
	var z1: float = lerpf(g.y, g.z, u)
	var base: Vector3 = Vector3(minf(shape.glass_half_base, shape.half_at(z0) * 0.965), shape.deck_at(z0) - 0.01, z0)
	var top: Vector3 = Vector3(shape.glass_half_top, roof_edge_y(shape, z1), z1)
	var p: Vector3 = base.lerp(top, v)
	p.x += sin(PI * v) * 0.018 + lift
	p.x *= side
	return p


## Height of the roof's side edge at z (a little lower at the front and back ends).
static func roof_edge_y(shape: VehicleShape, z: float) -> float:
	var g: Vector4 = shape.glass_z
	var t: float = clampf((g.y - z) / maxf(g.y - g.z, 0.01), 0.0, 1.0)
	return shape.roof_y - 0.03 - 0.02 * pow(absf(t * 2.0 - 1.0), 3.0)


static func glasshouse(kit: VehicleKit, shape: VehicleShape) -> void:
	if not shape.has_glasshouse:
		return
	var g: Vector4 = shape.glass_z
	var post_parts: Array[Vector2i] = [Vector2i(shape.roof_part, 0), Vector2i(VehicleKit.Part.PAINT_B, 0),
			Vector2i(VehicleKit.Part.FIXED, VehicleKit.Finish.MATTE), Vector2i(VehicleKit.Part.PAINT_A, 0)]
	# Sides: posts on the surface, windows a little inside it.
	var cuts: Array[float] = [0.0]
	for post: Vector3 in shape.posts:
		cuts.append(post.x)
		cuts.append(post.y)
	cuts.append(1.0)
	cuts.sort()
	var v_steps: int = 2 if kit.far else 4
	for side: float in [1.0, -1.0]:
		for k: int in cuts.size() - 1:
			var u0: float = cuts[k]
			var u1: float = cuts[k + 1]
			if u1 - u0 < 0.001:
				continue
			var kind: int = -1
			for post: Vector3 in shape.posts:
				if (u0 + u1) * 0.5 > post.x and (u0 + u1) * 0.5 < post.y:
					kind = int(post.z)
			var steps: int = maxi(1, ceili((u1 - u0) * (3.0 if kit.far else 8.0)))
			var rows: Array[PackedVector3Array] = []
			for i: int in steps + 1:
				var row: PackedVector3Array = PackedVector3Array()
				for j: int in v_steps + 1:
					row.append(glass_point(shape, lerpf(u0, u1, float(i) / float(steps)), float(j) / float(v_steps), side,
							0.0 if kind >= 0 else -0.012))
				rows.append(row)
			if kind >= 0:
				kit.use(post_parts[kind].x, Color(0.03, 0.03, 0.033) if kind == 2 else VehicleKit.WHITE,
						float(post_parts[kind].y))
			else:
				kit.use(VehicleKit.Part.GLASS)
			kit.grid_facing(rows, Vector3(side, 0.15, 0.0))
			if kind < 0 and not kit.far:
				_window_frame(kit, shape, u0, u1, side)
	# Windshield and rear glass.
	for end: int in 2:
		if end == 1 and shape.closed_rear:
			_screen(kit, shape, end, shape.roof_part, 0.0)
			continue
		_screen(kit, shape, end, VehicleKit.Part.GLASS, -0.006)
		if not kit.far:
			_screen_frame(kit, shape, end)
	_roof(kit, shape)
	if not kit.far:
		_inner_shell(kit, shape)
	# Under the glass: a dark parcel level, so the painted body never shows through the windows.
	if not kit.far:
		var rows2: Array[PackedVector3Array] = []
		for i: int in 7:
			var u: float = float(i) / 6.0
			var z: float = lerpf(g.x + shape.windshield_bulge * 0.5, g.w, u)
			var w: float = minf(shape.glass_half_base, shape.half_at(z) * 0.96) - 0.004
			var y: float = shape.deck_at(z) + 0.004
			rows2.append(PackedVector3Array([Vector3(w, y, z), Vector3(w * 0.75, y + shape.crown * 0.5, z), Vector3(0.0, y
					+ shape.crown, z), Vector3(-w * 0.75, y + shape.crown * 0.5, z), Vector3(-w, y, z)]))
		kit.use(VehicleKit.Part.FIXED, shape.interior_color * 0.55, VehicleKit.Finish.INSIDE)
		kit.grid_facing(rows2, Vector3.UP)


## The inside of the roof, of closed panels and of a closed back, so nobody looks through the car at the sky.
static func _inner_shell(kit: VehicleKit, shape: VehicleShape) -> void:
	kit.use(VehicleKit.Part.FIXED, shape.interior_color * 1.5, VehicleKit.Finish.CLOTH)
	var g: Vector4 = shape.glass_z
	var roof: Array[PackedVector3Array] = []
	for i: int in 4:
		var z: float = lerpf(g.y, g.z, float(i) / 3.0)
		var y: float = roof_edge_y(shape, z) - 0.012
		roof.append(PackedVector3Array([Vector3(shape.glass_half_top, y, z), Vector3(0.0, y + 0.02, z), Vector3(-shape.glass_half_top, y, z)]))
	kit.grid_facing(roof, Vector3.DOWN)
	for post: Vector3 in shape.posts:
		if post.y - post.x < 0.1:
			continue
		for side: float in [1.0, -1.0]:
			var rows: Array[PackedVector3Array] = []
			for i: int in 5:
				var u: float = lerpf(post.x, post.y, float(i) / 4.0)
				rows.append(PackedVector3Array([glass_point(shape, u, 0.0, side, -0.02), glass_point(shape, u, 1.0, side, -0.02)]))
			kit.grid_facing(rows, Vector3(-side, 0.0, 0.0))
	if shape.closed_rear:
		kit.grid_facing([PackedVector3Array([screen_point(shape, 1, -1.0, 0.0, -0.03), screen_point(shape, 1, -1.0, 1.0, -0.03)]), PackedVector3Array([
				screen_point(shape, 1, 1.0, 0.0, -0.03), screen_point(shape, 1, 1.0, 1.0, -0.03)])], Vector3(0.0, 0.0, 1.0))


## A wall behind the front seats of a van (at z), up to the roof.
static func bulkhead(kit: VehicleKit, shape: VehicleShape, z: float) -> void:
	if kit.far:
		return
	kit.use(VehicleKit.Part.FIXED, Color(0.13, 0.13, 0.135), VehicleKit.Finish.CLOTH)
	var y0: float = shape.deck_at(z) - 0.02
	kit.slab(Vector3(0.0, (y0 + shape.roof_y) * 0.5, z), Vector3(shape.glass_half_top * 2.0 + 0.1, shape.roof_y - y0 - 0.03, 0.03))


static func _window_frame(kit: VehicleKit, shape: VehicleShape, u0: float, u1: float, side: float) -> void:
	kit.use(VehicleKit.Part.FIXED, Color(0.025, 0.025, 0.028), VehicleKit.Finish.SATIN)
	var d: float = 0.016 / maxf(shape.glass_z.x - shape.glass_z.w, 0.5)
	for strip: int in 2:
		var v0: float = 0.0 if strip == 0 else 0.955
		var v1: float = 0.05 if strip == 0 else 1.0
		var rows: Array[PackedVector3Array] = []
		for i: int in 5:
			var u: float = lerpf(u0, u1, float(i) / 4.0)
			rows.append(PackedVector3Array([glass_point(shape, u, v0, side, 0.003), glass_point(shape, u, v1, side, 0.003)]))
		kit.grid_facing(rows, Vector3(side, 0.1, 0.0))
	for edge: int in 2:
		var ua: float = u0 if edge == 0 else u1 - d
		var rows2: Array[PackedVector3Array] = []
		for j: int in 4:
			var v: float = float(j) / 3.0
			rows2.append(PackedVector3Array([glass_point(shape, ua, v, side, 0.003), glass_point(shape, ua + d, v, side,
					0.003)]))
		kit.grid_facing(rows2, Vector3(side, 0.1, 0.0))


## Point of the windshield (end 0) or rear glass (end 1): s = -1..1 across, t = 0 (base) .. 1 (roof).
static func screen_point(shape: VehicleShape, end: int, s: float, t: float, lift: float = 0.0) -> Vector3:
	var edge: Vector3 = glass_point(shape, float(end), t, 1.0)
	var bulge: float = shape.windshield_bulge * (1.0 - s * s) * (1.0 - 0.35 * t)
	var y_center: float = lerpf(shape.crown * 0.9, shape.roof_crown + 0.028, t) * (1.0 - s * s)
	var sign_z: float = 1.0 if end == 0 else -1.0
	return Vector3(edge.x * s, edge.y + y_center, edge.z + (bulge * (1.0 if end == 0 else 0.55) + lift) * sign_z)


static func _screen(kit: VehicleKit, shape: VehicleShape, end: int, part: int, lift: float) -> void:
	var across: int = 4 if kit.far else 10
	var up: int = 2 if kit.far else 4
	var rows: Array[PackedVector3Array] = []
	for i: int in across + 1:
		var row: PackedVector3Array = PackedVector3Array()
		for j: int in up + 1:
			row.append(screen_point(shape, end, lerpf(-1.0, 1.0, float(i) / float(across)), float(j) / float(up), lift))
		rows.append(row)
	kit.use(part)
	kit.grid_facing(rows, Vector3(0.0, 0.4, 1.0 if end == 0 else -1.0))


static func _screen_frame(kit: VehicleKit, shape: VehicleShape, end: int) -> void:
	kit.use(VehicleKit.Part.FIXED, Color(0.02, 0.02, 0.022), VehicleKit.Finish.SATIN)
	for strip: int in 4:
		var rows: Array[PackedVector3Array] = []
		for i: int in 9:
			var t: float = float(i) / 8.0
			var a: Vector2
			var b: Vector2
			match strip:
				0:
					a = Vector2(lerpf(-1, 1, t), 0.0)
					b = Vector2(lerpf(-1, 1, t), 0.045)
				1:
					a = Vector2(lerpf(-1, 1, t), 0.94)
					b = Vector2(lerpf(-1, 1, t), 1.0)
				2:
					a = Vector2(-1.0, t)
					b = Vector2(-0.955, t)
				_:
					a = Vector2(0.955, t)
					b = Vector2(1.0, t)
			rows.append(PackedVector3Array([screen_point(shape, end, a.x, a.y, 0.004), screen_point(shape, end, b.x, b.y,
					0.004)]))
		kit.grid_facing(rows, Vector3(0.0, 0.4, 1.0 if end == 0 else -1.0))


static func _roof(kit: VehicleKit, shape: VehicleShape) -> void:
	var g: Vector4 = shape.glass_z
	var along: int = 4 if kit.far else 8
	var across: int = 6 if kit.far else 12
	var rows: Array[PackedVector3Array] = []
	for i: int in along + 1:
		var u: float = float(i) / float(along)
		var z: float = lerpf(g.y, g.z, u)
		var row: PackedVector3Array = PackedVector3Array()
		for j: int in across + 1:
			var s: float = lerpf(-1.0, 1.0, float(j) / float(across))
			var edge_y: float = roof_edge_y(shape, z)
			var full: float = shape.roof_y + shape.roof_crown * (1.0 - s * s)
			var round_t: float = clampf((absf(s) - 0.86) / 0.14, 0.0, 1.0)
			var y: float = lerpf(full, edge_y, round_t * round_t)
			var end_pull: float = 0.0
			if i == 0:
				end_pull = shape.windshield_bulge * (1.0 - s * s) * 0.65 + 0.01
				y = minf(y, edge_y + (shape.roof_crown + 0.028) * (1.0 - s * s) + 0.004)
			elif i == along:
				end_pull = -(shape.windshield_bulge * 0.55 * (1.0 - s * s) * 0.65 + 0.01)
				y = minf(y, edge_y + (shape.roof_crown + 0.028) * (1.0 - s * s) + 0.004)
			row.append(Vector3(shape.glass_half_top * s, y, z + end_pull))
		rows.append(row)
	kit.use(shape.roof_part)
	kit.grid_facing(rows, Vector3.UP)


# --- details ------------------------------------------------------------------------------------------------

## Upright door seams at [param zs] between the rocker and the belt, on both sides; windows' posts carry on.
static func seams(kit: VehicleKit, shape: VehicleShape, zs: Array[float]) -> void:
	if kit.far:
		return
	kit.use(VehicleKit.Part.FIXED, Color(0.012, 0.012, 0.014), VehicleKit.Finish.MATTE)
	for side: float in [1.0, -1.0]:
		for z: float in zs:
			side_strip(kit, shape, Vector2(z, shape.arch_at(z) + 0.05), Vector2(z, shape.deck_at(z) - 0.04), SEAM_WIDTH, side, 6)


## A thin strip on the body side from (z, y) to (z, y), [param width] wide.
static func side_strip(kit: VehicleKit, shape: VehicleShape, from: Vector2, to: Vector2, width: float, side: float,
		steps: int = 6, lift: float = LIFT) -> void:
	var dir: Vector2 = (to - from).normalized()
	var off: Vector2 = Vector2(-dir.y, dir.x) * width * 0.5
	var rows: Array[PackedVector3Array] = []
	for i: int in steps + 1:
		var p: Vector2 = from.lerp(to, float(i) / float(steps))
		rows.append(PackedVector3Array([side_point(shape, p.x + off.x, p.y + off.y, side, lift), side_point(shape,
				p.x - off.x, p.y - off.y, side, lift)]))
	kit.grid_facing(rows, Vector3(side, 0.0, 0.0))


## Door handles.
static func handles(kit: VehicleKit, shape: VehicleShape, zs: Array[float], y: float, chrome: bool) -> void:
	if kit.far:
		return
	if chrome:
		kit.use(VehicleKit.Part.CHROME)
	else:
		kit.use(VehicleKit.Part.PAINT_A)
	for side: float in [1.0, -1.0]:
		for z: float in zs:
			kit.slab(side_point(shape, z, y, side, 0.014), Vector3(0.028, 0.026, 0.15), 0.01)


## A decal lying on the body side, centred at (z, y); [param size] = width and height in metres. Reads correctly
## from outside on both sides.
static func side_decal(kit: VehicleKit, shape: VehicleShape, uv_rect: Rect2, z: float, y: float, size: Vector2,
		lift: float = 0.007) -> void:
	for side: float in [1.0, -1.0]:
		var low: Vector3 = side_point(shape, z, y - size.y * 0.4, side, lift)
		var high: Vector3 = side_point(shape, z, y + size.y * 0.4, side, lift)
		var up: Vector3 = (high - low).normalized()
		var front: Vector3 = side_point(shape, z + size.x * 0.4, y, side, lift)
		var back: Vector3 = side_point(shape, z - size.x * 0.4, y, side, lift)
		var along: Vector3 = (front - back).normalized() * (-1.0 if side > 0.0 else 1.0)
		var center: Vector3 = (low + high + front + back) * 0.25
		center.x = maxf(maxf(absf(center.x), absf(side_point(shape, z, y, side, lift).x)), 0.0) * side
		kit.decal(center, along * size.x * 0.5, up * size.y * 0.5, uv_rect)


static func plate(kit: VehicleKit, center: Vector3, facing_front: bool) -> void:
	kit.use(VehicleKit.Part.PLATE)
	var right: Vector3 = Vector3.RIGHT if facing_front else Vector3.LEFT
	kit.decal(center, right * 0.26, Vector3.UP * 0.075, Rect2(0.0, 0.0, 1.0, 1.0))
	if not kit.far:
		kit.use(VehicleKit.Part.FIXED, VehicleKit.PLASTIC, VehicleKit.Finish.MATTE)
		kit.box(Vector3(0.55, 0.18, 0.02), Transform3D(Basis.IDENTITY, center + Vector3(0.0, 0.0, -0.013 if facing_front
				else 0.013)))


## A wheel: number 1..8 (odd = left). [param style] 0 hubcap, 1 five-spoke alloy, 2 steel truck wheel, 3 wire.
static func wheel(kit: VehicleKit, number: int, center: Vector3, radius: float, width: float, style: int,
		dual: bool = false) -> void:
	var side: float = 1.0 if number % 2 == 1 else -1.0
	kit.begin_wheel(number, center)
	var segments: int = 10 if kit.far else 16
	var outer: float = width * 0.5
	var rows: Array[PackedVector3Array] = []
	var rim: float = radius * (0.64 if style != 2 else 0.58)
	var profile: Array[Vector2] = [Vector2(outer, rim), Vector2(outer * 1.05, lerpf(rim, radius, 0.55)), Vector2(outer * 0.8,
			radius), Vector2(-outer * 0.8, radius), Vector2(-outer, rim)]
	if kit.far:
		profile = [Vector2(outer, 0.0), Vector2(outer, radius), Vector2(-outer, radius)]
	if dual:
		for i: int in range(3 if not kit.far else 2, profile.size()):
			profile[i].x -= width * 1.15
	kit.use(VehicleKit.Part.FIXED, VehicleKit.RUBBER, VehicleKit.Finish.MATTE)
	for i: int in segments + 1:
		var a: float = TAU * float(i) / float(segments)
		var row: PackedVector3Array = PackedVector3Array()
		for p: Vector2 in profile:
			row.append(center + Vector3(p.x * side, cos(a) * p.y, sin(a) * p.y))
		rows.append(row)
	kit.grid_surface(rows, center)
	if kit.far:
		kit.use(VehicleKit.Part.FIXED, Color(0.42, 0.43, 0.45), VehicleKit.Finish.METAL)
		kit.rod(center + Vector3(outer * side, 0, 0), center + Vector3((outer + 0.01) * side, 0, 0), rim, rim * 0.96, 10)
		kit.end_wheel()
		return
	# Rim: lip, dish and the style's face; a dark disc behind the spokes.
	var rim_color: Color = Color(0.66, 0.67, 0.69) if style != 2 else Color(0.75, 0.76, 0.77)
	kit.use(VehicleKit.Part.FIXED, rim_color, VehicleKit.Finish.METAL)
	var face: Array[Vector2] = []
	match style:
		0:
			face = [Vector2(outer, rim), Vector2(outer - 0.02, rim * 0.93), Vector2(outer - 0.012, rim * 0.72), Vector2(outer
					+ 0.004, rim * 0.5), Vector2(outer + 0.01, rim * 0.2), Vector2(outer + 0.01, 0.0)]
		2:
			face = [Vector2(outer, rim), Vector2(outer - 0.03, rim * 0.9), Vector2(outer - 0.1, rim * 0.78), Vector2(outer
					- 0.1, rim * 0.52), Vector2(outer + 0.02, rim * 0.42), Vector2(outer + 0.05, rim * 0.2), Vector2(outer + 0.05,
					0.0)]
		_:
			face = [Vector2(outer, rim), Vector2(outer - 0.012, rim * 0.93), Vector2(outer - 0.05, rim * 0.9)]
	var face_rows: Array[PackedVector3Array] = []
	for i: int in segments + 1:
		var a: float = TAU * float(i) / float(segments)
		var row: PackedVector3Array = PackedVector3Array()
		for p: Vector2 in face:
			row.append(center + Vector3(p.x * side, cos(a) * p.y, sin(a) * p.y))
		face_rows.append(row)
	kit.grid_facing(face_rows, Vector3(side, 0.0, 0.0))
	if style == 1 or style == 3:
		kit.use(VehicleKit.Part.FIXED, Color(0.03, 0.03, 0.032), VehicleKit.Finish.MATTE)
		kit.rod(center + Vector3((outer - 0.075) * side, 0, 0), center + Vector3((outer - 0.07) * side, 0, 0), rim * 0.92,
				rim * 0.92, segments)
		kit.use(VehicleKit.Part.FIXED, rim_color, VehicleKit.Finish.METAL)
		var spokes: int = 5 if style == 1 else 9
		for i: int in spokes:
			var a: float = TAU * float(i) / float(spokes)
			var dir: Vector3 = Vector3(0.0, cos(a), sin(a))
			kit.bar(center + dir * rim * 0.12 + Vector3((outer - 0.022) * side, 0, 0), center + dir * rim * 0.95
					+ Vector3((outer - 0.03) * side, 0, 0), 0.05 if style == 1 else 0.018, 0.03)
		kit.rod(center + Vector3((outer - 0.05) * side, 0, 0), center + Vector3((outer - 0.004) * side, 0, 0), rim * 0.22,
				rim * 0.16, 8)
	elif style == 2:
		kit.use(VehicleKit.Part.FIXED, Color(0.08, 0.08, 0.085), VehicleKit.Finish.MATTE)
		for i: int in 5:
			var a: float = TAU * float(i) / 5.0
			kit.box(Vector3(0.012, rim * 0.16, rim * 0.16), Transform3D(Basis(Vector3.RIGHT, -a), center + Vector3((outer
					- 0.094) * side, cos(a) * rim * 0.65, sin(a) * rim * 0.65)))
	kit.end_wheel()


# --- people and interior ----------------------------------------------------------------------------------------

## A seated man (upper body; whole body for open vehicles) with his head's centre at [param head]. Hidden or
## shown and dressed by the vehicle's instance uniforms (VehicleModel.set_seat).
static func person(kit: VehicleKit, seat: int, head: Vector3, hands: Array[Vector3], open_vehicle: bool = false,
		helmet: bool = false, feet: Array[Vector3] = [], hip: Vector3 = Vector3.INF) -> void:
	if kit.far and not open_vehicle:
		return
	var white: Color = VehicleKit.WHITE
	var hips: Vector3 = hip if hip != Vector3.INF else head + Vector3(0.0, -0.72, -0.04)
	var chest: Vector3 = head + (hips - head) * 0.42 + Vector3(0.0, 0.0, -0.01)
	var neck: Vector3 = head + (hips - head) * 0.17
	# Head, ears hidden by hair / cap.
	kit.use(VehicleKit.Part.PERSON, white, float(seat * 8))
	kit.ball(head, Vector3(0.078, 0.112, 0.094), 8)
	kit.rod(neck + Vector3(0, -0.05, 0), head + Vector3(0, -0.05, 0), 0.055, 0.05, 5, false)
	if helmet:
		kit.use(VehicleKit.Part.PERSON, white, float(seat * 8 + 4))
		kit.ball(head + Vector3(0.0, 0.02, -0.012), Vector3(0.135, 0.15, 0.155), 10, -0.35)
		kit.use(VehicleKit.Part.FIXED, Color(0.02, 0.02, 0.025), VehicleKit.Finish.GLOSS)
	else:
		kit.use(VehicleKit.Part.PERSON, white, float(seat * 8 + 2))
		kit.ball(head + Vector3(0.0, 0.022, -0.014), Vector3(0.086, 0.108, 0.1), 8, 0.12)
	# Torso.
	kit.use(VehicleKit.Part.PERSON, white, float(seat * 8 + 1))
	var rows: Array[PackedVector3Array] = []
	var rings: Array[Vector3] = [Vector3(0.07, 0.07, 0.0), Vector3(0.2, 0.1, 0.16), Vector3(0.215, 0.125, 0.4), Vector3(0.18,
			0.12, 0.8), Vector3(0.17, 0.125, 1.0)]
	for r: Vector3 in rings:
		var c: Vector3 = neck.lerp(hips, r.z)
		var row: PackedVector3Array = PackedVector3Array()
		for k: int in 9:
			var a: float = TAU * float(k) / 8.0
			row.append(c + Vector3(cos(a) * r.x, 0.0, sin(a) * r.y))
		rows.append(row)
	kit.grid_surface(rows, chest)
	# Arms to the hands.
	for i: int in mini(hands.size(), 2):
		var side: float = 1.0 if i == 0 else -1.0
		var shoulder: Vector3 = neck.lerp(hips, 0.2) + Vector3(0.19 * side, 0.0, 0.0)
		var hand: Vector3 = hands[i]
		var elbow: Vector3 = shoulder.lerp(hand, 0.5) + Vector3(0.05 * side, -0.11, -0.02)
		kit.use(VehicleKit.Part.PERSON, white, float(seat * 8 + 1))
		kit.rod(shoulder, elbow, 0.052, 0.045, 5, false)
		kit.rod(elbow, hand, 0.045, 0.034, 5, false)
		kit.use(VehicleKit.Part.PERSON, white, float(seat * 8))
		kit.box(Vector3(0.06, 0.055, 0.085), Transform3D(Basis.IDENTITY, hand))
	# Legs of a rider.
	for i: int in mini(feet.size(), 2):
		var side2: float = 1.0 if i == 0 else -1.0
		var hip_side: Vector3 = hips + Vector3(0.09 * side2, 0.02, 0.02)
		var foot: Vector3 = feet[i]
		var knee: Vector3 = hip_side.lerp(foot, 0.5) + Vector3(0.05 * side2, 0.13, 0.17)
		kit.use(VehicleKit.Part.PERSON, white, float(seat * 8 + 3))
		kit.rod(hip_side, knee, 0.075, 0.055, 6, false)
		kit.rod(knee, foot, 0.055, 0.042, 6, false)
		kit.use(VehicleKit.Part.PERSON, Color(0.2, 0.2, 0.22), float(seat * 8 + 3))
		kit.slab(foot + Vector3(0.0, -0.03, 0.05), Vector3(0.09, 0.07, 0.25), 0.0)


## Dash, steering wheel, front and back seats seen through the glass. [param seats] = head centres (0 = driver).
static func interior(kit: VehicleKit, shape: VehicleShape, seats: PackedVector3Array, rows_z: Array[float],
		bench_rear: bool = true, cage: bool = false) -> void:
	if kit.far or seats.is_empty():
		return
	var belt: float = shape.deck_at(shape.glass_z.x)
	var w: float = shape.glass_half_base * 0.93
	kit.use(VehicleKit.Part.FIXED, shape.interior_color * 0.6, VehicleKit.Finish.INSIDE)
	kit.slab(Vector3(0.0, belt + 0.0, shape.glass_z.x - 0.32), Vector3(w * 2.0, 0.09, 0.42), 0.03)
	var driver: Vector3 = seats[0]
	var hub: Vector3 = Vector3(driver.x, driver.y - 0.27, driver.z + 0.44)
	kit.use(VehicleKit.Part.FIXED, Color(0.03, 0.03, 0.032), VehicleKit.Finish.INSIDE)
	kit.ring(Transform3D(Basis(Vector3.RIGHT, 0.45), hub), 0.18, 0.016, 14, 5)
	kit.bar(hub + Vector3(-0.16, 0, 0), hub + Vector3(0.16, 0, 0), 0.02, 0.05)
	kit.use(VehicleKit.Part.FIXED, shape.interior_color, VehicleKit.Finish.CLOTH)
	for row: int in rows_z.size():
		var z: float = rows_z[row]
		var x_list: Array[float] = [driver.x, -driver.x]
		if row > 0 and bench_rear:
			kit.slab(Vector3(0.0, belt + 0.1, z), Vector3(w * 1.8, 0.34, 0.14), 0.05, Basis(Vector3.RIGHT, -0.2))
		else:
			for x: float in x_list:
				kit.use(VehicleKit.Part.FIXED, shape.interior_color, VehicleKit.Finish.INSIDE if row == 0 and x == driver.x else VehicleKit.Finish.CLOTH)
				var head_y: float = seats[0].y
				var back_h: float = maxf(head_y - 0.12 - (belt - 0.06), 0.1)
				kit.slab(Vector3(x, belt - 0.06 + back_h * 0.5, z), Vector3(0.46, back_h, 0.13), 0.05, Basis(Vector3.RIGHT, -0.2))
				kit.slab(Vector3(x, head_y - 0.03, z - 0.05), Vector3(0.23, 0.14, 0.09), 0.035, Basis(Vector3.RIGHT, -0.15))
	if cage:
		# Prisoner screen between the front and back seats.
		kit.use(VehicleKit.Part.FIXED, Color(0.14, 0.145, 0.15), VehicleKit.Finish.METAL)
		var cz: float = rows_z[0] - 0.22
		for i: int in 9:
			var x: float = lerpf(-w * 0.8, w * 0.8, float(i) / 8.0)
			kit.bar(Vector3(x, belt, cz), Vector3(x * 0.85, shape.roof_y - 0.05, cz - 0.02), 0.012)
		for y: float in [0.12, 0.27, 0.4]:
			kit.bar(Vector3(-w * 0.8, belt + y, cz), Vector3(w * 0.8, belt + y, cz), 0.012)

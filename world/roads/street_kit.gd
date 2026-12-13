class_name StreetKit
extends RefCounted
## Straight streets for a grid: asphalt, curbs, sidewalks, double yellow centre line, white edge lines,
## zebra crosswalks and stop lines around a 4-way intersection. Streets are cut into chunks so every
## mesh stays small (good culling, and each piece gets its own nearby lights in Compatibility).
## Axis 0 = the street runs along X, axis 1 = along Z. "along" is the coordinate on the street axis,
## "side" the coordinate across it.

const AXIS_X: int = 0
const AXIS_Z: int = 1
const CURB_HEIGHT: float = 0.15
const CURB_WIDTH: float = 0.25
const LINE_WIDTH: float = 0.12
const PAINT_LIFT: float = 0.012
const CROSSWALK_FROM: float = 0.6
const CROSSWALK_LENGTH: float = 3.2
const STRIPE_WIDTH: float = 0.55
const STRIPE_GAP: float = 0.55
const STOP_LINE_WIDTH: float = 0.45
const DASH_LENGTH: float = 3.0
const DASH_GAP: float = 6.0


## Settings shared by every street piece.
class Layout:
	var half_road: float = 6.0
	var sidewalk_width: float = 4.0
	var lane_half_offset: float = 1.75
	var parking_line: float = 3.6
	var chunk_length: float = 40.0


static func pos(axis: int, along: float, side: float, y: float) -> Vector3:
	if axis == AXIS_X:
		return Vector3(along, y, side)
	return Vector3(side, y, along)


## Builds street chunks from [param from_along] to [param to_along] (centre line at [param center_side]).
static func build_street(holder: Node3D, axis: int, from_along: float, to_along: float, center_side: float,
		layout: Layout, base_name: String) -> void:
	var length: float = to_along - from_along
	var chunks: int = maxi(1, ceili(length / layout.chunk_length))
	for k: int in chunks:
		var a: float = from_along + length * float(k) / float(chunks)
		var b: float = from_along + length * float(k + 1) / float(chunks)
		var mb: WorldMeshBuilder = WorldMeshBuilder.new()
		_road_piece(mb, axis, a, b, center_side, layout)
		var mi: MeshInstance3D = mb.commit_instance("%s_%d" % [base_name, k], false)
		holder.add_child(mi)


static func _quad_flat(mb: WorldMeshBuilder, key: StringName, axis: int, a0: float, a1: float, s0: float,
		s1: float, y: float) -> void:
	mb.add_quad_auto(key, pos(axis, a0, s0, y), pos(axis, a1, s0, y), pos(axis, a1, s1, y), pos(axis, a0, s1, y),
			Vector3.UP)


static func _road_piece(mb: WorldMeshBuilder, axis: int, a: float, b: float, c: float, layout: Layout) -> void:
	var hr: float = layout.half_road
	_quad_flat(mb, &"asphalt", axis, a, b, c - hr, c + hr, 0.0)
	# Double yellow centre line.
	for off: float in [-0.12, 0.12]:
		_quad_flat(mb, &"paint_yellow", axis, a, b, c + off - LINE_WIDTH * 0.5, c + off + LINE_WIDTH * 0.5, PAINT_LIFT)
	# Parking lane lines (white, dashed).
	for sgn: float in [-1.0, 1.0]:
		var s: float = c + sgn * layout.parking_line
		var t: float = a
		while t < b:
			var t1: float = minf(t + DASH_LENGTH, b)
			_quad_flat(mb, &"paint_white", axis, t, t1, s - LINE_WIDTH * 0.5, s + LINE_WIDTH * 0.5, PAINT_LIFT)
			t += DASH_LENGTH + DASH_GAP
	for sgn: float in [-1.0, 1.0]:
		_curb_and_sidewalk(mb, axis, a, b, c + sgn * hr, sgn, layout)


static func _curb_and_sidewalk(mb: WorldMeshBuilder, axis: int, a: float, b: float, edge: float, sgn: float,
		layout: Layout) -> void:
	var s0: float = edge
	var s1: float = edge + sgn * CURB_WIDTH
	var s2: float = edge + sgn * layout.sidewalk_width
	# Curb: top and the face toward the road.
	_quad_flat(mb, &"curb", axis, a, b, s0, s1, CURB_HEIGHT)
	var n: Vector3 = pos(axis, 0.0, -sgn, 0.0)
	mb.add_quad_auto(&"curb", pos(axis, a, s0, 0.0), pos(axis, b, s0, 0.0), pos(axis, b, s0, CURB_HEIGHT),
			pos(axis, a, s0, CURB_HEIGHT), n)
	_quad_flat(mb, &"sidewalk", axis, a, b, s1, s2, CURB_HEIGHT)


## The intersection square, its corner sidewalks, crosswalks on all four arms and stop lines.
static func build_intersection(holder: Node3D, center: Vector3, layout: Layout) -> void:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var hr: float = layout.half_road
	var sw: float = layout.sidewalk_width
	var cx: float = center.x
	var cz: float = center.z
	mb.add_quad_auto(&"asphalt", Vector3(cx - hr, 0.0, cz - hr), Vector3(cx + hr, 0.0, cz - hr),
			Vector3(cx + hr, 0.0, cz + hr), Vector3(cx - hr, 0.0, cz + hr), Vector3.UP)
	# Corner sidewalks (with curb faces on both road sides).
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var x0: float = cx + sx * hr
			var x1: float = cx + sx * (hr + sw)
			var z0: float = cz + sz * hr
			var z1: float = cz + sz * (hr + sw)
			mb.add_quad_auto(&"sidewalk", Vector3(x0, CURB_HEIGHT, z0), Vector3(x1, CURB_HEIGHT, z0),
					Vector3(x1, CURB_HEIGHT, z1), Vector3(x0, CURB_HEIGHT, z1), Vector3.UP)
			mb.add_quad_auto(&"curb", Vector3(x0, 0.0, z0), Vector3(x0, 0.0, z1), Vector3(x0, CURB_HEIGHT, z1),
					Vector3(x0, CURB_HEIGHT, z0), Vector3(-sx, 0.0, 0.0))
			mb.add_quad_auto(&"curb", Vector3(x0, 0.0, z0), Vector3(x1, 0.0, z0), Vector3(x1, CURB_HEIGHT, z0),
					Vector3(x0, CURB_HEIGHT, z0), Vector3(0.0, 0.0, -sz))
	# Crosswalks and stop lines on the four arms.
	for axis: int in [AXIS_X, AXIS_Z]:
		var c_side: float = cz if axis == AXIS_X else cx
		var c_along: float = cx if axis == AXIS_X else cz
		for sgn: float in [-1.0, 1.0]:
			var a0: float = c_along + sgn * (hr + CROSSWALK_FROM)
			var a1: float = c_along + sgn * (hr + CROSSWALK_FROM + CROSSWALK_LENGTH)
			var s: float = c_side - hr + 0.4
			while s + STRIPE_WIDTH < c_side + hr - 0.3:
				_quad_flat(mb, &"paint_white", axis, minf(a0, a1), maxf(a0, a1), s, s + STRIPE_WIDTH, PAINT_LIFT)
				s += STRIPE_WIDTH + STRIPE_GAP
			# Stop line across the lanes that drive toward the intersection on this arm.
			var stop_a: float = c_along + sgn * (hr + CROSSWALK_FROM + CROSSWALK_LENGTH + 1.0)
			var lane_sign: float = _approach_side_sign(axis, sgn)
			var sa: float = minf(stop_a, stop_a + sgn * STOP_LINE_WIDTH)
			var sb: float = maxf(stop_a, stop_a + sgn * STOP_LINE_WIDTH)
			var ss0: float = c_side + (0.25 if lane_sign > 0.0 else -hr + 0.3)
			var ss1: float = c_side + (hr - 0.3 if lane_sign > 0.0 else -0.25)
			_quad_flat(mb, &"paint_white", axis, sa, sb, ss0, ss1, PAINT_LIFT)
	var mi: MeshInstance3D = mb.commit_instance("Intersection", false)
	holder.add_child(mi)


## Which side of the centre line carries the traffic that drives toward the centre on an arm.
## Right-hand traffic: on the arm at -X (sgn -1) cars drive +X, they keep right = +Z side.
static func _approach_side_sign(axis: int, sgn: float) -> float:
	if axis == AXIS_X:
		return -sgn
	return sgn


## Stop-line position (along the axis, signed distance from the centre) for an arm.
static func stop_line_distance(layout: Layout) -> float:
	return layout.half_road + CROSSWALK_FROM + CROSSWALK_LENGTH + 1.0


## A ground plane under the whole area (behind the buildings).
## Collision for a street piece: the two raised sidewalks (the road itself lies on the ground box).
static func add_street_collision(col: WorldCollision, axis: int, from_along: float, to_along: float,
		layout: Layout) -> void:
	var hr: float = layout.half_road
	var sw: float = layout.sidewalk_width
	for s: float in [-1.0, 1.0]:
		col.add_box_between(pos(axis, from_along, s * hr, 0.0), pos(axis, to_along, s * (hr + sw), CURB_HEIGHT))


## Collision for the four raised corner sidewalks of an intersection.
static func add_intersection_collision(col: WorldCollision, center: Vector3, layout: Layout) -> void:
	var hr: float = layout.half_road
	var sw: float = layout.sidewalk_width
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			col.add_box_between(center + Vector3(sx * hr, 0.0, sz * hr),
					center + Vector3(sx * (hr + sw), CURB_HEIGHT, sz * (hr + sw)))


## Collision for the ground: one box whose top is at y = 0.
static func add_ground_collision(col: WorldCollision, half_size: Vector2) -> void:
	col.add_box(Vector3(0.0, -0.5, 0.0), Vector3(half_size.x * 2.0, 1.0, half_size.y * 2.0))


static func build_ground(holder: Node3D, half_size: Vector2) -> void:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	mb.add_quad_auto(&"ground", Vector3(-half_size.x, -0.02, -half_size.y), Vector3(half_size.x, -0.02, -half_size.y),
			Vector3(half_size.x, -0.02, half_size.y), Vector3(-half_size.x, -0.02, half_size.y), Vector3.UP)
	var mi: MeshInstance3D = mb.commit_instance("Ground", false)
	holder.add_child(mi)

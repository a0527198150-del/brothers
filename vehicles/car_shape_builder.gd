class_name CarShapeBuilder
extends RefCounted
## Rounded car parts for the procedural cars (no model kits can be downloaded, so the shapes are built in code):
## a side outline smoothed by corner cutting and extruded across X with rounded edges (no hard box edges),
## rounded boxes, and lathe-turned tires, hubcaps and alloy rims. Every part is an indexed mesh with smooth
## normals that is appended to a VehicleMeshKit surface, so a whole car still costs one draw call per material.
## Car convention: forward = +Z, up = +Y, origin on the ground under the middle of the car.

enum RimStyle { HUBCAP, ALLOY }

const MIN_LENGTH: float = 0.0001
const HALF_PI: float = PI * 0.5
## Tire cross-section rounding passes and the rim lip proportions.
const TIRE_SMOOTH_PASSES: int = 1
const RIM_LIP_DEPTH: float = 0.022
const RIM_LIP_HEIGHT: float = 0.028
const RIM_DISH_DEPTH: float = 0.05
const RIM_HUB_RADIUS: float = 0.055
const ALLOY_SPOKES: int = 5
const ALLOY_SPOKE_WIDTH: float = 0.042
const ALLOY_SPOKE_DEPTH: float = 0.03
const HUB_SEGMENTS: int = 8
## The wheel-well liner covers the arch from straight up to this angle on each side (a bit past horizontal).
const ARCH_LINER_HALF_ANGLE: float = 1.85
## Points per rounded corner of a rounded box outline, and bevel steps of its edges (kept low: a traffic car
## carries a dozen of these).
const ROUND_RECT_CORNER_STEPS: int = 1
const ROUNDED_BOX_EDGE_STEPS: int = 1
## Mesh LODs for car meshes (degrees), as for people: far cars cost a fraction of the near ones.
const LOD_NORMAL_MERGE_DEG: float = 25.0
const LOD_NORMAL_SPLIT_DEG: float = 60.0


## Smooths a closed outline by corner cutting: every pass replaces each corner by two points (1/4 and 3/4
## along each edge), so sharp corners become round and the outline keeps its overall shape.
static func chaikin(points: PackedVector2Array, passes: int) -> PackedVector2Array:
	var result: PackedVector2Array = points
	for pass_index: int in passes:
		var next: PackedVector2Array = PackedVector2Array()
		var count: int = result.size()
		for i: int in count:
			var a: Vector2 = result[i]
			var b: Vector2 = result[(i + 1) % count]
			next.append(a.lerp(b, 0.25))
			next.append(a.lerp(b, 0.75))
		result = next
	return result


## Twice the signed area of a closed outline (positive = counter-clockwise).
static func signed_area2(points: PackedVector2Array) -> float:
	var area2: float = 0.0
	var count: int = points.size()
	for i: int in count:
		var p: Vector2 = points[i]
		var q: Vector2 = points[(i + 1) % count]
		area2 += p.x * q.y - q.x * p.y
	return area2


## Outward unit normals of a closed counter-clockwise outline (average of the two edge normals per point).
static func outline_normals(points: PackedVector2Array) -> PackedVector2Array:
	var normals: PackedVector2Array = PackedVector2Array()
	var count: int = points.size()
	for i: int in count:
		var prev: Vector2 = points[(i - 1 + count) % count]
		var next: Vector2 = points[(i + 1) % count]
		var p: Vector2 = points[i]
		var e0: Vector2 = (p - prev).normalized()
		var e1: Vector2 = (next - p).normalized()
		var n: Vector2 = Vector2(e0.y, -e0.x) + Vector2(e1.y, -e1.x)
		if n.length() < MIN_LENGTH:
			n = Vector2(e1.y, -e1.x)
		normals.append(n.normalized())
	return normals


## Extrudes a closed side outline (points = (z, y), any winding) across X with rounded edges of
## [param radius]. The half width goes from [param half_bottom] at the lowest point to [param half_top]
## at the highest (tumblehome). [param smooth_passes] rounds the outline's corners first.
static func rounded_extrusion(outline: PackedVector2Array, half_bottom: float, half_top: float, radius: float,
		steps: int = 2, smooth_passes: int = 1) -> ArrayMesh:
	var pts: PackedVector2Array = chaikin(outline, smooth_passes)
	if signed_area2(pts) < 0.0:
		pts.reverse()
	var normals2: PackedVector2Array = outline_normals(pts)
	var count: int = pts.size()
	var y_min: float = INF
	var y_max: float = -INF
	for p: Vector2 in pts:
		y_min = minf(y_min, p.y)
		y_max = maxf(y_max, p.y)
	var height: float = maxf(y_max - y_min, MIN_LENGTH)
	var slope: float = (half_bottom - half_top) / height
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	# One cross-section per outline point: the -X side face edge (rounded) -> the band -> the +X side face edge.
	var ring: int = 2 * (steps + 1)
	for i: int in count:
		var p: Vector2 = pts[i]
		var n: Vector2 = normals2[i]
		var w: float = lerpf(half_bottom, half_top, (p.y - y_min) / height)
		var r: float = minf(radius, w * 0.5)
		for k: int in ring:
			var side: float = -1.0 if k <= steps else 1.0
			var j: int = steps - k if k <= steps else k - steps - 1
			var theta: float = HALF_PI * float(j) / float(steps)
			var zy: Vector2 = p - n * r * (1.0 - cos(theta))
			var x: float = side * (w - r + r * sin(theta))
			var side_normal: Vector3 = Vector3(side, slope, 0.0).normalized()
			var band_normal: Vector3 = Vector3(0.0, n.y, n.x)
			verts.append(Vector3(x, zy.y, zy.x))
			normals.append((side_normal * sin(theta) + band_normal * cos(theta)).normalized())
			uvs.append(Vector2(zy.x, zy.y))
	for i: int in count:
		var i2: int = (i + 1) % count
		for k: int in ring - 1:
			var a: int = i * ring + k
			var b: int = i * ring + k + 1
			var c: int = i2 * ring + k + 1
			var d: int = i2 * ring + k
			_tri(indices, verts, normals, a, b, c)
			_tri(indices, verts, normals, a, c, d)
	# Side faces: the inset outline (the outermost ring points of the rounded edges).
	var inset: PackedVector2Array = PackedVector2Array()
	for i: int in count:
		var v: Vector3 = verts[i * ring]
		inset.append(Vector2(v.z, v.y))
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(inset)
	for t: int in range(0, tris.size(), 3):
		_tri(indices, verts, normals, tris[t] * ring, tris[t + 1] * ring, tris[t + 2] * ring)
		_tri(indices, verts, normals, tris[t] * ring + ring - 1, tris[t + 1] * ring + ring - 1,
				tris[t + 2] * ring + ring - 1)
	return _commit(verts, normals, uvs, indices)


## A box with rounded edges ([param size] = full size, rounded by [param radius]), centred on the origin.
static func rounded_box(size: Vector3, radius: float) -> ArrayMesh:
	var hz: float = size.z * 0.5
	var hy: float = size.y * 0.5
	var outline: PackedVector2Array = PackedVector2Array([Vector2(hz, -hy), Vector2(hz, hy), Vector2(-hz, hy),
			Vector2(-hz, -hy)])
	var r: float = minf(radius, minf(hz, hy) * 0.9)
	return rounded_extrusion(_round_rect(outline, r), size.x * 0.5, size.x * 0.5, r, ROUNDED_BOX_EDGE_STEPS, 0)


## Dark wheel-well liner: the upper part of a thin ring of [param radius] around a wheel axle (axis X),
## [param half_width] to each side, facing the wheel, so the inside of the wheel arch is not body paint.
static func arch_liner(radius: float, half_width: float, segments: int = 12) -> ArrayMesh:
	var section: PackedVector2Array = PackedVector2Array([Vector2(half_width, radius), Vector2(half_width, radius + 0.012),
			Vector2(-half_width, radius + 0.012), Vector2(-half_width, radius)])
	return lathe(section, segments, -ARCH_LINER_HALF_ANGLE, ARCH_LINER_HALF_ANGLE)


## Turns the closed cross-section [param section] (points = (x along the axle, radius)) around the X axis,
## from angle [param phi_from] to [param phi_to] (0 = straight up, +PI/2 = forward).
static func lathe(section: PackedVector2Array, segments: int, phi_from: float = 0.0, phi_to: float = TAU) -> ArrayMesh:
	var pts: PackedVector2Array = section
	if signed_area2(pts) < 0.0:
		pts.reverse()
	var normals2: PackedVector2Array = outline_normals(pts)
	var count: int = pts.size()
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for s: int in segments + 1:
		var phi: float = lerpf(phi_from, phi_to, float(s) / float(segments))
		var c: float = cos(phi)
		var sn: float = sin(phi)
		for i: int in count:
			var p: Vector2 = pts[i]
			var n: Vector2 = normals2[i]
			verts.append(Vector3(p.x, p.y * c, p.y * sn))
			normals.append(Vector3(n.x, n.y * c, n.y * sn).normalized())
			uvs.append(Vector2(float(s) / float(segments), float(i) / float(count)))
	for s: int in segments:
		for i: int in count:
			var i2: int = (i + 1) % count
			var a: int = s * count + i
			var b: int = s * count + i2
			var c2: int = (s + 1) * count + i2
			var d: int = (s + 1) * count + i
			_tri(indices, verts, normals, a, b, c2)
			_tri(indices, verts, normals, a, c2, d)
	return _commit(verts, normals, uvs, indices)


## Adds a whole wheel (tire on [param tire_id], rim on [param rim_id], dark rim parts on [param tire_id])
## centred at [param centre] with its axle along X; the rim face looks to [param outward] (+1 = +X).
## [param symmetric] puts the rim face on both sides (for wheels that are shared by both sides of a car).
static func add_wheel(kit: VehicleMeshKit, tire_id: StringName, rim_id: StringName, centre: Vector3, outward: float,
		radius: float, width: float, rim_ratio: float, style: RimStyle, symmetric: bool, segments: int = 18,
		tire_smooth: int = TIRE_SMOOTH_PASSES) -> void:
	var basis: Basis = Basis.IDENTITY if outward > 0.0 else Basis(Vector3.UP, PI)
	var xform: Transform3D = Transform3D(basis, centre)
	var hw: float = width * 0.5
	var rim_r: float = radius * rim_ratio
	var tire_key: String = "tire_%.3f_%.3f_%.3f_%d_%d" % [radius, width, rim_r, segments, tire_smooth]
	var tire: ArrayMesh = _cached(tire_key)
	if tire == null:
		tire = _store(tire_key, _tire_mesh(radius, hw, rim_r, segments, tire_smooth))
	kit.append_mesh(tire_id, tire, xform)
	if style == RimStyle.HUBCAP:
		var cap_key: String = "hubcap_%.3f_%.3f_%s_%d" % [hw, rim_r, symmetric, segments]
		var cap: ArrayMesh = _cached(cap_key)
		if cap == null:
			cap = _store(cap_key, _hubcap_mesh(hw, rim_r, symmetric, segments))
		kit.append_mesh(rim_id, cap, xform)
		return
	# Alloy: chrome lip ring, dark recessed disc, chrome spokes and hub.
	var lip_key: String = "alloy_lip_%.3f_%.3f_%s_%d" % [hw, rim_r, symmetric, segments]
	var lip: ArrayMesh = _cached(lip_key)
	if lip == null:
		lip = _store(lip_key, _alloy_lip_mesh(hw, rim_r, symmetric, segments))
	kit.append_mesh(rim_id, lip, xform)
	var axis_x: Basis = Basis(Vector3.BACK, HALF_PI)
	var spoke_len: float = rim_r - RIM_LIP_HEIGHT - RIM_HUB_RADIUS * 0.6
	var spoke_size: Vector3 = Vector3(ALLOY_SPOKE_DEPTH, spoke_len, ALLOY_SPOKE_WIDTH)
	var faces: Array[float] = [1.0]
	if symmetric:
		faces.append(-1.0)
	for face: float in faces:
		var disc_x: float = face * (hw - RIM_DISH_DEPTH)
		kit.add_cylinder(tire_id, rim_r - RIM_LIP_HEIGHT * 0.5, 0.008,
				xform * Transform3D(axis_x, Vector3(disc_x, 0.0, 0.0)), segments)
		var spoke_x: float = face * (hw - RIM_DISH_DEPTH * 0.55)
		var mid: float = RIM_HUB_RADIUS * 0.6 + spoke_len * 0.5
		for i: int in ALLOY_SPOKES:
			var spoke_basis: Basis = Basis(Vector3.RIGHT, TAU * float(i) / float(ALLOY_SPOKES))
			var offset: Vector3 = Vector3(spoke_x, 0.0, 0.0) + spoke_basis * Vector3(0.0, mid, 0.0)
			kit.add_box(rim_id, spoke_size, xform * Transform3D(spoke_basis, offset))
		kit.add_cylinder(rim_id, RIM_HUB_RADIUS, ALLOY_SPOKE_DEPTH + 0.01,
				xform * Transform3D(axis_x, Vector3(spoke_x, 0.0, 0.0)), HUB_SEGMENTS)


## Copy of [param mesh] with mesh LODs (ImporterMesh.generate_lods): same surfaces, materials and names.
static func with_lods(mesh: ArrayMesh) -> ArrayMesh:
	var importer: ImporterMesh = ImporterMesh.new()
	for i: int in mesh.get_surface_count():
		importer.add_surface(mesh.surface_get_primitive_type(i), mesh.surface_get_arrays(i), [], {},
				mesh.surface_get_material(i), mesh.surface_get_name(i))
	importer.generate_lods(LOD_NORMAL_MERGE_DEG, LOD_NORMAL_SPLIT_DEG, [])
	return importer.get_mesh()


## A closed outline with every corner of [param corners] rounded by [param radius] (a few points per corner).
static func _round_rect(corners: PackedVector2Array, radius: float) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	var count: int = corners.size()
	var corner_steps: int = ROUND_RECT_CORNER_STEPS
	for i: int in count:
		var prev: Vector2 = corners[(i - 1 + count) % count]
		var p: Vector2 = corners[i]
		var next: Vector2 = corners[(i + 1) % count]
		var a: Vector2 = p + (prev - p).normalized() * radius
		var b: Vector2 = p + (next - p).normalized() * radius
		for s: int in corner_steps + 1:
			var t: float = float(s) / float(corner_steps)
			# Quadratic Bezier through the corner: a round-ish fillet.
			result.append(a.lerp(p, t).lerp(p.lerp(b, t), t))
	return result


static func _tire_mesh(radius: float, hw: float, rim_r: float, segments: int, smooth_passes: int) -> ArrayMesh:
	var inner: float = rim_r - 0.005
	var section: PackedVector2Array = PackedVector2Array([Vector2(hw, inner), Vector2(hw * 1.04, lerpf(inner, radius,
			0.55)), Vector2(hw * 0.9, radius), Vector2(-hw * 0.9, radius), Vector2(-hw * 1.04, lerpf(inner, radius, 0.55)),
			Vector2(-hw, inner)])
	return lathe(chaikin(section, smooth_passes), segments)


static func _hubcap_mesh(hw: float, rim_r: float, symmetric: bool, segments: int) -> ArrayMesh:
	var back: float = -hw + 0.01 if symmetric else 0.0
	var section: PackedVector2Array = PackedVector2Array([
		Vector2(hw - 0.008, rim_r), Vector2(hw - RIM_LIP_DEPTH, rim_r - RIM_LIP_HEIGHT),
		Vector2(hw - RIM_DISH_DEPTH, rim_r * 0.55), Vector2(hw - RIM_DISH_DEPTH * 0.45, RIM_HUB_RADIUS * 1.3),
		Vector2(hw - 0.004, RIM_HUB_RADIUS * 0.6), Vector2(hw - 0.002, 0.0)])
	if symmetric:
		for i: int in range(section.size() - 1, -1, -1):
			section.append(Vector2(-section[i].x, section[i].y))
	else:
		section.append(Vector2(back, 0.0))
		section.append(Vector2(back, rim_r))
	return lathe(chaikin(section, 1), segments)


static func _alloy_lip_mesh(hw: float, rim_r: float, symmetric: bool, segments: int) -> ArrayMesh:
	var lip: PackedVector2Array = PackedVector2Array([
		Vector2(hw - 0.006, rim_r), Vector2(hw - RIM_LIP_DEPTH, rim_r - RIM_LIP_HEIGHT),
		Vector2(hw - RIM_DISH_DEPTH, rim_r - RIM_LIP_HEIGHT * 1.2)])
	if symmetric:
		lip.append(Vector2(-hw + RIM_DISH_DEPTH, rim_r - RIM_LIP_HEIGHT * 1.2))
		lip.append(Vector2(-hw + RIM_LIP_DEPTH, rim_r - RIM_LIP_HEIGHT))
		lip.append(Vector2(-hw + 0.006, rim_r))
	else:
		lip.append(Vector2(hw - RIM_DISH_DEPTH, rim_r))
	return lathe(lip, segments)


static func _cached(key: String) -> ArrayMesh:
	return VehicleCache.get_value(StringName("car_shape_" + key)) as ArrayMesh


static func _store(key: String, mesh: ArrayMesh) -> ArrayMesh:
	VehicleCache.set_value(StringName("car_shape_" + key), mesh)
	return mesh


## Adds triangle (a, b, c) wound so that it faces along its vertex normals (Godot front faces are clockwise:
## the outward normal of (a, b, c) is (c - a) x (b - a)). Degenerate triangles are skipped.
static func _tri(indices: PackedInt32Array, verts: PackedVector3Array, normals: PackedVector3Array, a: int, b: int,
		c: int) -> void:
	var face: Vector3 = (verts[c] - verts[a]).cross(verts[b] - verts[a])
	if face.length_squared() < MIN_LENGTH * MIN_LENGTH * MIN_LENGTH:
		return
	indices.append(a)
	if face.dot(normals[a] + normals[b] + normals[c]) >= 0.0:
		indices.append(b)
		indices.append(c)
	else:
		indices.append(c)
		indices.append(b)


static func _commit(verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array,
		indices: PackedInt32Array) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

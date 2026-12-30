class_name SpecialMeshKit
extends VehicleMeshKit
## VehicleMeshKit plus smooth lofts (hulls, fuselages, tanks), tubes (rails, masts, skids) and flat panels: what
## boats, trains and aircraft are made of. One surface per material id, so a whole vehicle costs few draw calls.


## Boxes, cylinders and balls are one unit mesh stretched by the transform: a train has hundreds of parts, and a mesh
## of its own for each costs time and a server resource.
var _unit_box: BoxMesh = null
var _unit_round: Dictionary[int, Mesh] = {}


func add_box(id: StringName, size: Vector3, xform: Transform3D) -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
	append_mesh(id, _unit_box, xform * Transform3D(Basis.from_scale(size), Vector3.ZERO))


func add_cylinder(id: StringName, radius: float, height: float, xform: Transform3D, segments: int = 16) -> void:
	var unit: CylinderMesh = _unit_round.get(segments) as CylinderMesh
	if unit == null:
		unit = CylinderMesh.new()
		unit.top_radius = 1.0
		unit.bottom_radius = 1.0
		unit.height = 1.0
		unit.radial_segments = segments
		unit.rings = 1
		_unit_round[segments] = unit
	append_mesh(id, unit, xform * Transform3D(Basis.from_scale(Vector3(radius, height, radius)), Vector3.ZERO))


## Skins a row of cross-sections ([param rings]: same number of points each) with smooth normals. A ring point is
## shared by its neighbours; [param closed] joins the last point of a ring to the first. [param cap_start] /
## [param cap_end] close the ends with flat fans. [param sharp] = ring point indexes that stay a hard edge (chines).
func add_loft(id: StringName, rings: Array[PackedVector3Array], closed: bool, cap_start: bool = false,
		cap_end: bool = false, sharp: Array[int] = [], flip: bool = false) -> void:
	if rings.size() < 2:
		return
	var points: int = rings[0].size()
	var segments: int = points if closed else points - 1
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var group: int = 0
	var groups: Array[int] = []
	for s: int in segments:
		if sharp.has(s) and s > 0:
			group += 1
		groups.append(group)
	var along: float = 0.0
	for r: int in rings.size() - 1:
		var a: PackedVector3Array = rings[r]
		var b: PackedVector3Array = rings[r + 1]
		var step: float = a[0].distance_to(b[0])
		var around: float = 0.0
		for s: int in segments:
			var j: int = (s + 1) % points
			var w: float = a[s].distance_to(a[j])
			st.set_smooth_group(groups[s])
			_quad(st, a[s], a[j], b[j], b[s], Vector2(around, along), Vector2(around + w, along + step), flip)
			around += w
		along += step
	st.generate_normals()
	st.index()
	append_mesh(id, st.commit(), Transform3D.IDENTITY)
	if cap_start:
		_fan(id, rings[0], rings[1])
	if cap_end:
		_fan(id, rings[rings.size() - 1], rings[rings.size() - 2])


## Like [method add_loft], but finds by itself which side is out (away from the middle of each ring): fuselages, wings,
## window patches. [param inward] = seen from inside (cabin lining).
func add_skin(id: StringName, rings: Array[PackedVector3Array], closed: bool, cap_start: bool = false,
		cap_end: bool = false, inward: bool = false) -> void:
	var vote: float = 0.0
	for r: int in rings.size() - 1:
		var a: PackedVector3Array = rings[r]
		var b: PackedVector3Array = rings[r + 1]
		var mid: Vector3 = (_middle(a) + _middle(b)) * 0.5
		var n: int = a.size()
		for s: int in (n if closed else n - 1):
			var j: int = (s + 1) % n
			var cross: Vector3 = (a[j] - a[s]).cross(b[s] - a[s])
			vote += cross.dot((a[s] + a[j] + b[s] + b[j]) * 0.25 - mid)
	# _quad's front face is the one its cross product points away from (Godot: clockwise = front).
	add_loft(id, rings, closed, cap_start, cap_end, [], (vote > 0.0) != inward)


## A round tube through [param path] (rails, masts, davits, skids).
func add_tube(id: StringName, path: PackedVector3Array, radius: float, segments: int = 6) -> void:
	for i: int in path.size() - 1:
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var d: Vector3 = b - a
		if d.length() < 0.001:
			continue
		var up: Vector3 = d.normalized()
		var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var basis: Basis = Basis(side, up, side.cross(up))
		add_cylinder(id, radius, d.length() + radius * 0.6, Transform3D(basis, (a + b) * 0.5), segments)


## A flat rectangle [param a]-[param b]-[param c]-[param d] seen from the side [param facing] points to.
func add_panel(id: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, facing: Vector3) -> void:
	if (b - a).cross(c - a).length() + (c - a).cross(d - a).length() < 0.00001:
		return
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tri(st, a, b, c, facing)
	_add_tri(st, a, c, d, facing)
	st.index()
	append_mesh(id, st.commit(), Transform3D.IDENTITY)


## A box given by two opposite corners.
func add_box_between(id: StringName, a: Vector3, b: Vector3) -> void:
	add_box(id, (b - a).abs(), Transform3D(Basis.IDENTITY, (a + b) * 0.5))


## An ellipsoid (floats, domes, rotor hubs).
func add_ellipsoid(id: StringName, center: Vector3, radius: Vector3, segments: int = 14, rings: int = 8) -> void:
	var key: int = -(segments * 1000 + rings)
	var sphere: SphereMesh = _unit_round.get(key) as SphereMesh
	if sphere == null:
		sphere = SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = segments
		sphere.rings = rings
		_unit_round[key] = sphere
	append_mesh(id, sphere, Transform3D(Basis.from_scale(radius), center))


## Ring of an ellipse in the plane z = [param z] (fuselages, tanks): [param count] points, clockwise seen from +Z.
static func ellipse_ring(z: float, cx: float, cy: float, rx: float, ry: float, count: int, power: float = 1.0) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in count:
		var a: float = TAU * float(i) / float(count)
		var c: float = cos(a)
		var s: float = sin(a)
		out.append(Vector3(cx + signf(c) * pow(absf(c), power) * rx, cy + signf(s) * pow(absf(s), power) * ry, z))
	return out


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv0: Vector2, uv1: Vector2, flip: bool) -> void:
	var tri: Array = [[a, uv0], [b, Vector2(uv1.x, uv0.y)], [c, uv1], [a, uv0], [c, uv1], [d, Vector2(uv0.x, uv1.y)]]
	if flip:
		tri = [[a, uv0], [c, uv1], [b, Vector2(uv1.x, uv0.y)], [a, uv0], [d, Vector2(uv0.x, uv1.y)], [c, uv1]]
	for k: int in [0, 3]:
		var p0: Vector3 = tri[k][0]
		var p1: Vector3 = tri[k + 1][0]
		var p2: Vector3 = tri[k + 2][0]
		if (p1 - p0).cross(p2 - p0).length_squared() < 0.0000000001:
			continue
		for i: int in 3:
			st.set_uv(tri[k + i][1])
			st.add_vertex(tri[k + i][0])


## Flat end of a loft, facing away from the ring next to it.
func _fan(id: StringName, ring: PackedVector3Array, inner: PackedVector3Array) -> void:
	var center: Vector3 = _middle(ring)
	var normal: Vector3 = Vector3.ZERO
	for i: int in ring.size():
		normal += (ring[i] - center).cross(ring[(i + 1) % ring.size()] - center)
	normal = normal.normalized()
	if normal.dot(center - _middle(inner)) < 0.0:
		normal = -normal
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in ring.size():
		_add_tri(st, center, ring[i], ring[(i + 1) % ring.size()], normal)
	st.index()
	append_mesh(id, st.commit(), Transform3D.IDENTITY)


static func _middle(ring: PackedVector3Array) -> Vector3:
	var center: Vector3 = Vector3.ZERO
	for p: Vector3 in ring:
		center += p
	return center / float(ring.size())


func is_empty() -> bool:
	return _order.is_empty()

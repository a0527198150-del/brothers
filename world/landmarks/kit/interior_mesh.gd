class_name InteriorMesh
extends WorldMeshBuilder
## WorldMeshBuilder for interiors: quads of "in_*" materials carry their light zone and height above the floor
## in UV2 (shaders/interior.gdshader), boxes are appended in one go (many hundreds per landmark), and
## [method prepare] / [method pending_instance] make no server objects, so they can run on a worker thread. The surfaces
## are named by material key; InteriorMaterials.apply_to() dresses them on the main thread.

## Zone (room) of the quads added from now on, and the floor height their "height above the floor" counts from.
var zone: int = 0
var floor_y: float = 0.0

const PARTS_META: StringName = &"mesh_parts"
const _BOX_INDICES: Array[int] = [
	0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7, 8, 9, 10, 8, 10, 11,
	12, 13, 14, 12, 14, 15, 16, 17, 18, 16, 18, 19, 20, 21, 22, 20, 22, 23,
]


func add_quad(mat_key: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3,
		uvs: PackedVector2Array, uv2s: PackedVector2Array, color: Color = DEFAULT_COLOR) -> void:
	if not InteriorMaterials.is_interior_key(mat_key):
		super(mat_key, a, b, c, d, normal, uvs, uv2s, color)
		return
	var z: float = float(zone)
	super(mat_key, a, b, c, d, normal, uvs, PackedVector2Array([Vector2(z, a.y - floor_y), Vector2(z, b.y - floor_y),
			Vector2(z, c.y - floor_y), Vector2(z, d.y - floor_y)]), color)


## Quad with one ambient-occlusion value per corner (COLOR.a), for walls, floors and ceilings.
func add_quad_ao(mat_key: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3,
		ao: Vector4, color: Color = DEFAULT_COLOR) -> void:
	var s: SurfaceData = _surface(mat_key)
	var base: int = s.v.size()
	add_quad_auto(mat_key, a, b, c, d, normal, color)
	for k: int in 4:
		s.c[base + k] = Color(color.r, color.g, color.b, ao[k])


## Box in the frame of [param xform]; textures run along the box's own sides (grain follows a turned table).
func add_box(mat_key: StringName, xform: Transform3D, size: Vector3, color: Color = DEFAULT_COLOR,
		skip_bottom: bool = true) -> void:
	var s: SurfaceData = _surface(mat_key)
	var base: int = s.v.size()
	var o: Vector3 = xform.origin
	var x: Vector3 = xform.basis.x * (size.x * 0.5)
	var y: Vector3 = xform.basis.y * (size.y * 0.5)
	var z: Vector3 = xform.basis.z * (size.z * 0.5)
	var p000: Vector3 = o - x - y - z
	var p100: Vector3 = o + x - y - z
	var p010: Vector3 = o - x + y - z
	var p110: Vector3 = o + x + y - z
	var p001: Vector3 = o - x - y + z
	var p101: Vector3 = o + x - y + z
	var p011: Vector3 = o - x + y + z
	var p111: Vector3 = o + x + y + z
	var nx: Vector3 = xform.basis.x.normalized()
	var ny: Vector3 = xform.basis.y.normalized()
	var nz: Vector3 = xform.basis.z.normalized()
	# Faces +z, -z, +x, -x, +y (and -y): corners clockwise as seen from outside.
	var verts: PackedVector3Array = PackedVector3Array([
		p001, p011, p111, p101, p100, p110, p010, p000, p101, p111, p110, p100,
		p000, p010, p011, p001, p011, p010, p110, p111])
	var normals: PackedVector3Array = PackedVector3Array([nz, nz, nz, nz, -nz, -nz, -nz, -nz, nx, nx, nx, nx,
		-nx, -nx, -nx, -nx, ny, ny, ny, ny])
	var u: Vector2 = Vector2(o.x * 0.7 + o.z, o.y)
	var a: Vector2 = Vector2(size.x, size.y)
	var b: Vector2 = Vector2(size.z, size.y)
	var c: Vector2 = Vector2(size.x, size.z)
	var uv: PackedVector2Array = PackedVector2Array([
		u, u + Vector2(0.0, a.y), u + a, u + Vector2(a.x, 0.0), u, u + Vector2(0.0, a.y), u + a, u + Vector2(a.x, 0.0),
		u, u + Vector2(0.0, b.y), u + b, u + Vector2(b.x, 0.0), u, u + Vector2(0.0, b.y), u + b, u + Vector2(b.x, 0.0),
		u, u + Vector2(0.0, c.y), u + c, u + Vector2(c.x, 0.0)])
	var n: int = 20
	if not skip_bottom:
		n = 24
		verts.append_array(PackedVector3Array([p000, p001, p101, p100]))
		normals.append_array(PackedVector3Array([-ny, -ny, -ny, -ny]))
		uv.append_array(PackedVector2Array([u, u + Vector2(0.0, c.y), u + c, u + Vector2(c.x, 0.0)]))
	s.v.append_array(verts)
	s.n.append_array(normals)
	s.uv.append_array(uv)
	if InteriorMaterials.is_interior_key(mat_key):
		var zf: float = float(zone)
		var uv2: PackedVector2Array = PackedVector2Array()
		uv2.resize(n)
		for k: int in n:
			uv2[k] = Vector2(zf, verts[k].y - floor_y)
		s.uv2.append_array(uv2)
	else:
		s.uv2.append_array(uv)
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(n)
	colors.fill(color)
	s.c.append_array(colors)
	var idx: PackedInt32Array = PackedInt32Array()
	var ni: int = n / 4 * 6
	idx.resize(ni)
	for k: int in ni:
		idx[k] = base + _BOX_INDICES[k]
	s.i.append_array(idx)


## Box with its edges cut by [param bevel] metres (upholstery, counters, car parts).
func add_bevel_box(mat_key: StringName, xform: Transform3D, size: Vector3, bevel: float, color: Color = DEFAULT_COLOR) -> void:
	var h: Vector3 = size * 0.5
	var b: float = minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.95)
	var i: Vector3 = h - Vector3(b, b, b)
	for axis: int in 3:
		var ax1: int = (axis + 1) % 3
		var ax2: int = (axis + 2) % 3
		for sgn: float in [-1.0, 1.0]:
			# The flat face.
			var pts: Array[Vector3] = []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = Vector3.ZERO
				p[axis] = sgn * h[axis]
				p[ax1] = q.x * i[ax1]
				p[ax2] = q.y * i[ax2]
				pts.append(xform * p)
			var n: Vector3 = Vector3.ZERO
			n[axis] = sgn
			add_quad_auto(mat_key, pts[0], pts[1], pts[2], pts[3], (xform.basis * n).normalized(), color)
			# The bevel between this face and the +/- face of the next axis.
			for sgn2: float in [-1.0, 1.0]:
				var e: Array[Vector3] = []
				for q2: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(1, -1)]:
					var p2: Vector3 = Vector3.ZERO
					p2[axis] = sgn * (h[axis] if q2.x < 0.5 else i[axis])
					p2[ax1] = sgn2 * (i[ax1] if q2.x < 0.5 else h[ax1])
					p2[ax2] = q2.y * i[ax2]
					e.append(xform * p2)
				var n2: Vector3 = Vector3.ZERO
				n2[axis] = sgn
				n2[ax1] = sgn2
				add_quad_auto(mat_key, e[0], e[1], e[2], e[3], (xform.basis * n2).normalized(), color)
	# Corners.
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var pa: Vector3 = xform * Vector3(sx * h.x, sy * i.y, sz * i.z)
				var pb: Vector3 = xform * Vector3(sx * i.x, sy * h.y, sz * i.z)
				var pc: Vector3 = xform * Vector3(sx * i.x, sy * i.y, sz * h.z)
				add_quad_auto(mat_key, pa, pb, pc, pa, (xform.basis * Vector3(sx, sy, sz)).normalized(), color)


## Moves the faces that look along [param dir] to another light zone (the outside of a front door is in daylight).
func set_zone_of_faces(dir: Vector3, new_zone: int) -> void:
	for key: StringName in _order:
		if not InteriorMaterials.is_interior_key(key):
			continue
		var s: SurfaceData = _surfaces[key]
		for k: int in s.n.size():
			if s.n[k].dot(dir) > 0.5:
				s.uv2[k].x = float(new_zone)


## The surfaces as [{key, arrays}], without touching the RenderingServer: a worker thread may do this part.
func prepare() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: StringName in _order:
		var s: SurfaceData = _surfaces[key]
		if s.i.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s.v
		arrays[Mesh.ARRAY_NORMAL] = s.n
		arrays[Mesh.ARRAY_TEX_UV] = s.uv
		arrays[Mesh.ARRAY_TEX_UV2] = s.uv2
		arrays[Mesh.ARRAY_COLOR] = s.c
		arrays[Mesh.ARRAY_INDEX] = s.i
		out.append({"key": key, "arrays": arrays})
	return out


## Adds one prepared surface to [param mesh] (main thread).
static func upload(mesh: ArrayMesh, part: Dictionary) -> void:
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part["arrays"] as Array)
	mesh.surface_set_name(mesh.get_surface_count() - 1, String(part["key"]))


## A mesh instance whose surfaces are still arrays (no server call: safe on a worker thread); [method fill] makes them.
func pending_instance() -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.set_meta(PARTS_META, prepare())
	return mi


## Makes the mesh of a [method pending_instance] (main thread).
static func fill(mi: MeshInstance3D) -> void:
	if not mi.has_meta(PARTS_META):
		return
	var mesh: ArrayMesh = ArrayMesh.new()
	for part: Dictionary in mi.get_meta(PARTS_META) as Array:
		upload(mesh, part)
	mi.remove_meta(PARTS_META)
	mi.mesh = mesh


## The whole mesh at once, surfaces named by material key (main thread).
func build_bare() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	for part: Dictionary in prepare():
		upload(mesh, part)
	return mesh


## Triangles collected so far (budget checks).
func get_triangle_count() -> int:
	var n: int = 0
	for key: StringName in _order:
		n += (_surfaces[key] as SurfaceData).i.size() / 3
	return n

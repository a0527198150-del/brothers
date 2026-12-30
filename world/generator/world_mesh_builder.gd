class_name WorldMeshBuilder
extends RefCounted
## Collects boxes, quads and cylinders per material key and commits them into ONE ArrayMesh
## (one surface per material), so a whole building or street piece costs a few draw calls.
## Every vertex carries normal, UV, UV2 and COLOR, so all surfaces share one format.
## Godot front faces are clockwise as seen by the viewer; add_quad() fixes the winding itself.

const DEFAULT_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)

## Detail cylinders thinner than this go to the "<key>~" surface while capturing (ends sooner with distance).
const CAPTURE_THIN_M: float = 0.2

## While true (the chunk generator is running a kit), boxes of flat-coloured keys are kept as boxes instead of
## vertices and commit_instance() hands the builder over (meta "builder") instead of making a mesh; ChunkContext
## turns both into the chunk's merged meshes and box MultiMeshes.
static var capture: bool = false

var _surfaces: Dictionary = {}  # StringName -> SurfaceData
var _order: Array[StringName] = []
## Captured boxes: [kit index, Transform3D, size, brightness].
var captured_boxes: Array[Array] = []


## Packed arrays of one surface. Appends happen inside this class so they change the members in place.
class SurfaceData:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var c: PackedColorArray = PackedColorArray()
	var i: PackedInt32Array = PackedInt32Array()

	func push(p: Vector3, normal: Vector3, tex: Vector2, tex2: Vector2, color: Color) -> void:
		v.append(p)
		n.append(normal)
		uv.append(tex)
		uv2.append(tex2)
		c.append(color)

	func push_indices(arr: PackedInt32Array) -> void:
		i.append_array(arr)


func _surface(mat_key: StringName) -> SurfaceData:
	if not _surfaces.has(mat_key):
		_surfaces[mat_key] = SurfaceData.new()
		_order.append(mat_key)
	return _surfaces[mat_key]


## Adds a quad a-b-c-d (any winding) that faces [param normal]. uvs/uv2s: 4 values each.
func add_quad(mat_key: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3,
		uvs: PackedVector2Array, uv2s: PackedVector2Array, color: Color = DEFAULT_COLOR) -> void:
	var s: SurfaceData = _surface(mat_key)
	var base: int = s.v.size()
	s.push(a, normal, uvs[0], uv2s[0], color)
	s.push(b, normal, uvs[1], uv2s[1], color)
	s.push(c, normal, uvs[2], uv2s[2], color)
	s.push(d, normal, uvs[3], uv2s[3], color)
	var tri_normal: Vector3 = (b - a).cross(c - a)
	if tri_normal.dot(normal) < 0.0:
		s.push_indices(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	else:
		s.push_indices(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))


## Quad with UV and UV2 in meters taken from world-ish coordinates (good for tiling materials).
func add_quad_auto(mat_key: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3,
		color: Color = DEFAULT_COLOR) -> void:
	var uvs: PackedVector2Array = PackedVector2Array()
	for p: Vector3 in [a, b, c, d]:
		uvs.append(_planar_uv(p, normal))
	add_quad(mat_key, a, b, c, d, normal, uvs, uvs, color)


## Axis-aligned box in the local frame of [param xform] (size = full extents, centred on the origin).
func add_box(mat_key: StringName, xform: Transform3D, size: Vector3, color: Color = DEFAULT_COLOR,
		skip_bottom: bool = true) -> void:
	if capture:
		var kit: int = MaterialPalette.kit_index(mat_key)
		if kit >= 0:
			captured_boxes.append([kit, xform, size, (color.r + color.g + color.b) / 3.0])
			return
	var h: Vector3 = size * 0.5
	var corners: Array[Vector3] = []
	for k: int in 8:
		var lx: float = h.x if (k & 1) != 0 else -h.x
		var ly: float = h.y if (k & 2) != 0 else -h.y
		var lz: float = h.z if (k & 4) != 0 else -h.z
		corners.append(xform * Vector3(lx, ly, lz))
	add_hexahedron(mat_key, corners, color, skip_bottom)


## Eight corners indexed by bits (x = 1, y = 2, z = 4), like add_box. Faces are flat shaded.
func add_hexahedron(mat_key: StringName, c: Array[Vector3], color: Color = DEFAULT_COLOR,
		skip_bottom: bool = true) -> void:
	var faces: Array = [
		[0, 2, 6, 4],  # -x
		[1, 5, 7, 3],  # +x
		[2, 3, 7, 6],  # +y
		[0, 4, 5, 1],  # -y
		[0, 1, 3, 2],  # -z
		[4, 6, 7, 5],  # +z
	]
	var center: Vector3 = Vector3.ZERO
	for p: Vector3 in c:
		center += p
	center /= 8.0
	for fi: int in faces.size():
		if skip_bottom and fi == 3:
			continue
		var f: Array = faces[fi]
		var a: Vector3 = c[f[0]]
		var b: Vector3 = c[f[1]]
		var cc: Vector3 = c[f[2]]
		var d: Vector3 = c[f[3]]
		var n: Vector3 = (b - a).cross(d - a)
		if n.length_squared() < 0.0000001:
			n = (cc - b).cross(d - b)
		n = n.normalized()
		var face_center: Vector3 = (a + b + cc + d) * 0.25
		if n.dot(face_center - center) < 0.0:
			n = -n
		add_quad_auto(mat_key, a, b, cc, d, n, color)


## Cylinder (or cone with radius_top = 0) standing on [param base] along +Y of [param basis].
func add_cylinder(mat_key: StringName, base: Vector3, radius_bottom: float, radius_top: float,
		height: float, segments: int, basis: Basis = Basis.IDENTITY, color: Color = DEFAULT_COLOR,
		cap_top: bool = true) -> void:
	if capture and maxf(radius_bottom, radius_top) < CAPTURE_THIN_M and not String(mat_key).ends_with("~"):
		mat_key = StringName(String(mat_key) + "~")
	var up: Vector3 = basis.y.normalized()
	for k: int in segments:
		var a0: float = TAU * float(k) / float(segments)
		var a1: float = TAU * float(k + 1) / float(segments)
		var d0: Vector3 = basis * Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = basis * Vector3(cos(a1), 0.0, sin(a1))
		var p0: Vector3 = base + d0 * radius_bottom
		var p1: Vector3 = base + d1 * radius_bottom
		var p2: Vector3 = base + basis.y * height + d1 * radius_top
		var p3: Vector3 = base + basis.y * height + d0 * radius_top
		var n: Vector3 = ((d0 + d1) * 0.5).normalized()
		var u0: float = float(k) / float(segments) * TAU * radius_bottom
		var u1: float = float(k + 1) / float(segments) * TAU * radius_bottom
		var uvs: PackedVector2Array = PackedVector2Array([Vector2(u0, 0.0), Vector2(u1, 0.0),
				Vector2(u1, height), Vector2(u0, height)])
		add_quad(mat_key, p0, p1, p2, p3, n, uvs, uvs, color)
		if cap_top and radius_top > 0.0:
			var top: Vector3 = base + basis.y * height
			var tuv: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			add_quad(mat_key, top, p3, p2, top, up, tuv, tuv, color)


## Low-poly sphere (for heads, lamp globes).
func add_sphere(mat_key: StringName, center: Vector3, radius: Vector3, rings: int, segments: int,
		color: Color = DEFAULT_COLOR) -> void:
	for r: int in rings:
		var t0: float = PI * float(r) / float(rings)
		var t1: float = PI * float(r + 1) / float(rings)
		for k: int in segments:
			var a0: float = TAU * float(k) / float(segments)
			var a1: float = TAU * float(k + 1) / float(segments)
			var n00: Vector3 = Vector3(sin(t0) * cos(a0), cos(t0), sin(t0) * sin(a0))
			var n01: Vector3 = Vector3(sin(t0) * cos(a1), cos(t0), sin(t0) * sin(a1))
			var n11: Vector3 = Vector3(sin(t1) * cos(a1), cos(t1), sin(t1) * sin(a1))
			var n10: Vector3 = Vector3(sin(t1) * cos(a0), cos(t1), sin(t1) * sin(a0))
			var n: Vector3 = (n00 + n01 + n11 + n10).normalized()
			var uvs: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			add_quad(mat_key, center + n00 * radius, center + n01 * radius, center + n11 * radius,
					center + n10 * radius, n, uvs, uvs, color)


func is_empty() -> bool:
	return _order.is_empty() and captured_boxes.is_empty()


## Builds the ArrayMesh; each surface gets WorldMaterials.get_material(key).
func commit() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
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
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var idx: int = mesh.get_surface_count() - 1
		mesh.surface_set_material(idx, WorldMaterials.get_material(key))
		mesh.surface_set_name(idx, String(key))
	return mesh


## Convenience: commit into a MeshInstance3D (no shadow casting for flat pieces if asked).
func commit_instance(node_name: String, cast_shadows: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	if capture:
		mi.set_meta(&"builder", self)
		return mi
	mi.mesh = commit()
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _planar_uv(p: Vector3, n: Vector3) -> Vector2:
	var an: Vector3 = n.abs()
	if an.y >= an.x and an.y >= an.z:
		return Vector2(p.x, p.z)
	if an.x >= an.z:
		return Vector2(p.z * signf(n.x), p.y)
	return Vector2(-p.x * signf(n.z), p.y)

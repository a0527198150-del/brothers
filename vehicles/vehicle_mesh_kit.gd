class_name VehicleMeshKit
extends RefCounted
## Merges primitive parts into one ArrayMesh with one surface per material id, so a whole car body
## costs one draw call per material. Every appended part is indexed (primitive meshes and profiles).

## Godot front faces are clockwise; a triangle whose cross product points to n is flipped.
const MIN_EXTENT: float = 0.001

var _tools: Dictionary[StringName, SurfaceTool] = {}
var _order: Array[StringName] = []


## Adds a box of [param size] centred at [param xform] to the surface [param id].
func add_box(id: StringName, size: Vector3, xform: Transform3D) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	append_mesh(id, box, xform)


## Adds a cylinder along the local Y axis of [param xform].
func add_cylinder(id: StringName, radius: float, height: float, xform: Transform3D, segments: int = 16) -> void:
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = segments
	cyl.rings = 1
	append_mesh(id, cyl, xform)


## Appends surface 0 of [param mesh] (must be indexed) to the surface [param id].
func append_mesh(id: StringName, mesh: Mesh, xform: Transform3D) -> void:
	_tool(id).append_from(mesh, 0, xform)


## Extrudes a side profile (points = (z, y), any winding) across X. The half width goes from
## [param half_bottom] at the lowest point to [param half_top] at the highest (tumblehome).
func add_profile(id: StringName, profile: PackedVector2Array, half_bottom: float, half_top: float) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y_min: float = INF
	var y_max: float = -INF
	var area2: float = 0.0
	var count: int = profile.size()
	for i: int in count:
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[(i + 1) % count]
		y_min = minf(y_min, p.y)
		y_max = maxf(y_max, p.y)
		area2 += p.x * q.y - q.x * p.y
	var left: PackedVector3Array = PackedVector3Array()
	var right: PackedVector3Array = PackedVector3Array()
	for p: Vector2 in profile:
		var t: float = (p.y - y_min) / maxf(y_max - y_min, MIN_EXTENT)
		var half: float = lerpf(half_bottom, half_top, t)
		left.append(Vector3(half, p.y, p.x))
		right.append(Vector3(-half, p.y, p.x))
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(profile)
	for i: int in range(0, tris.size(), 3):
		_add_tri(st, left[tris[i]], left[tris[i + 1]], left[tris[i + 2]], Vector3.RIGHT)
		_add_tri(st, right[tris[i]], right[tris[i + 1]], right[tris[i + 2]], Vector3.LEFT)
	var ccw: bool = area2 > 0.0
	for i: int in count:
		var j: int = (i + 1) % count
		var d: Vector2 = profile[j] - profile[i]
		var outward: Vector3 = Vector3(0.0, -d.x, d.y) if ccw else Vector3(0.0, d.x, -d.y)
		_add_tri(st, left[i], left[j], right[j], outward)
		_add_tri(st, left[i], right[j], right[i], outward)
	st.index()
	append_mesh(id, st.commit(), Transform3D.IDENTITY)


## Builds the mesh. [param materials] maps id -> Material. Returns the mesh; [param surface_ids] gets
## the id of every surface in order (empty surfaces are skipped).
func build(materials: Dictionary[StringName, Material], surface_ids: Array[StringName]) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	for id: StringName in _order:
		var st: SurfaceTool = _tools[id]
		st.commit(mesh)
		var index: int = mesh.get_surface_count() - 1
		if materials.has(id):
			mesh.surface_set_material(index, materials[id])
		mesh.surface_set_name(index, String(id))
		surface_ids.append(id)
	return mesh


func _tool(id: StringName) -> SurfaceTool:
	if not _tools.has(id):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[id] = st
		_order.append(id)
	return _tools[id]


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, facing: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < MIN_EXTENT * MIN_EXTENT * MIN_EXTENT:
		return
	if n.dot(facing) > 0.0:
		var tmp: Vector3 = b
		b = c
		c = tmp
	var normal: Vector3 = n.normalized()
	if normal.dot(facing) < 0.0:
		normal = -normal
	for v: Vector3 in [a, b, c]:
		st.set_normal(normal)
		st.set_uv(Vector2(v.z, v.y))
		st.add_vertex(v)

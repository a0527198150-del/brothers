class_name ParkedCarKit
extends RefCounted
## Meshes of parked cars for MultiMeshes: the bodies of TrafficCar, thinned out and merged into one kit-coloured
## surface (one draw call per body per square), and one very simple car for the distance. The instance colour is
## the paint: white parts of the vertex colours take it.

const BODY_COUNT: int = 4
const PAINT: Color = Color(1.0, 1.0, 1.0)
const LOD_ERROR: Dictionary[StringName, float] = {&"paint": 0.02, &"glass": 0.02, &"trim": 0.08, &"head": 0.05, &"tail": 0.05}
const PART_KEYS: Dictionary[StringName, StringName] = {&"glass": &"window_dark", &"trim": &"car_tire", &"head": &"barrier_white", &"tail": &"paint_red"}
const PAINTS: Array[Color] = [Color(0.62, 0.62, 0.63), Color(0.1, 0.1, 0.11), Color(0.82, 0.82, 0.8), Color(0.32, 0.05, 0.05), Color(0.08, 0.13, 0.25),
		Color(0.22, 0.24, 0.26), Color(0.36, 0.33, 0.26), Color(0.12, 0.2, 0.15), Color(0.45, 0.12, 0.07), Color(0.24, 0.35, 0.45), Color(0.5, 0.46, 0.36), Color(0.05, 0.05, 0.055)]

static var _near: Array[ArrayMesh] = []
static var _far: ArrayMesh = null


## Paint of a baked colour index.
static func paint(index: int) -> Color:
	return PAINTS[posmod(index, PAINTS.size())]


## Detailed mesh of body 0..3 (sedan, hatchback, van, pickup).
static func near_mesh(body: int) -> ArrayMesh:
	if _near.is_empty():
		for k: int in BODY_COUNT:
			var m: ArrayMesh = load(path_of(k)) as ArrayMesh if ResourceLoader.exists(path_of(k)) else far_mesh()
			m.surface_set_material(0, WorldMaterials.get_material(&"kit"))
			_near.append(m)
	return _near[clampi(body, 0, BODY_COUNT - 1)]


static func _thin(body: int) -> ArrayMesh:
	var ids: Array[StringName] = []
	var src: ArrayMesh = TrafficCar.build_body_mesh(body, false, ids)
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	for s: int in src.get_surface_count():
		var id: StringName = ids[s]
		if not LOD_ERROR.has(id):
			continue
		var a: Array = src.surface_get_arrays(s)
		var sv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var sn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var si: PackedInt32Array = _simplify(src, s, LOD_ERROR[id])
		var col: Color = Color(PAINT.r, PAINT.g, PAINT.b, float(MaterialPalette.KIT_CLASS_GLOSS) / MaterialPalette.KIT_CLASS_SCALE)
		if PART_KEYS.has(id):
			col = MaterialPalette.kit_color(MaterialPalette.kit_index(PART_KEYS[id]))
		var remap: Dictionary[int, int] = {}
		for i: int in si:
			if not remap.has(i):
				remap[i] = v.size()
				v.append(sv[i])
				n.append(sn[i])
				c.append(col)
			idx.append(remap[i])
	_hubs(src.get_aabb(), v, n, c, idx)
	return _commit(v, n, c, idx)


## Fewer triangles within [param error_m] of the shape. Only runs in the generator (bake_meshes).
static func _simplify(mesh: ArrayMesh, surface: int, error_m: float) -> PackedInt32Array:
	var st: SurfaceTool = SurfaceTool.new()
	st.create_from(mesh, surface)
	return st.generate_lod(error_m, 3)


## Path of the baked near mesh of a body.
static func path_of(body: int) -> String:
	return "res://world/props/meshes/parked_car_%d.res" % body


## Rebuilds the near meshes from TrafficCar's bodies (district_build.gd -- --props).
static func bake_meshes() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://world/props/meshes"))
	var k: int = 0
	for b: int in [TrafficCar.Variant.SEDAN, TrafficCar.Variant.HATCHBACK, TrafficCar.Variant.VAN, TrafficCar.Variant.PICKUP]:
		var m: ArrayMesh = _thin(b)
		m.surface_set_material(0, null)
		ResourceSaver.save(m, path_of(k), ResourceSaver.FLAG_COMPRESS)
		k += 1


## Four grey hub caps, so the wheels read as wheels.
static func _hubs(box: AABB, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array) -> void:
	var col: Color = MaterialPalette.kit_color(MaterialPalette.kit_index(&"metal_grey"))
	var x: float = box.end.x - 0.09
	for sx: float in [-1.0, 1.0]:
		for t: float in [0.19, 0.8]:
			var z: float = box.position.z + box.size.z * t
			var base: int = v.size()
			for k: int in 8:
				var a: float = TAU * float(k) / 8.0
				v.append(Vector3(sx * x, 0.34 + sin(a) * 0.19, z + cos(a) * 0.19))
				n.append(Vector3(sx, 0.0, 0.0))
				c.append(col)
			for k2: int in range(1, 7):
				idx.append_array(PackedInt32Array([base, base + k2 + 1, base + k2] if sx < 0.0 else [base, base + k2, base + k2 + 1]))


## One simple car for all bodies far away (about 70 triangles).
static func far_mesh() -> ArrayMesh:
	if _far != null:
		return _far
	var before: bool = WorldMeshBuilder.capture
	WorldMeshBuilder.capture = false
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	mb.add_hexahedron(&"barrier_white", _hexa(0.88, 0.3, -2.3, 2.3, 0.84, 0.86, -2.25, 2.25))
	mb.add_hexahedron(&"window_dark", _hexa(0.8, 0.86, -1.75, 1.0, 0.66, 1.36, -1.25, 0.4))
	mb.add_box(&"barrier_white", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.37, -0.42)), Vector3(1.3, 0.06, 1.6))
	for sx: float in [-0.82, 0.82]:
		for z: float in [-1.4, 1.45]:
			mb.add_box(&"car_tire", Transform3D(Basis.IDENTITY, Vector3(sx, 0.32, z)), Vector3(0.2, 0.62, 0.62))
	mb.add_box(&"paint_red", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.68, -2.31)), Vector3(1.6, 0.12, 0.04))
	WorldMeshBuilder.capture = before
	_far = KitMesh.merge(mb)
	return _far


static func _hexa(hx0: float, y0: float, z0a: float, z0b: float, hx1: float, y1: float, z1a: float, z1b: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k: int in 8:
		var top: bool = (k & 2) != 0
		var hx: float = hx1 if top else hx0
		var za: float = z1a if top else z0a
		var zb: float = z1b if top else z0b
		out.append(Vector3(hx if (k & 1) != 0 else -hx, y1 if top else y0, zb if (k & 4) != 0 else za))
	return out


static func _commit(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, KitMesh._arrays(v, n, c, idx))
	m.surface_set_material(0, WorldMaterials.get_material(&"kit"))
	return m

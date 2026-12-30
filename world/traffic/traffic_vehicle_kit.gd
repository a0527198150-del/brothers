class_name TrafficVehicleKit
extends RefCounted
## Simple shapes of everything that drives in traffic, seen from farther away: one baked mesh with one surface per kind
## (world/traffic/meshes/*.res), made from the far meshes of the real vehicles (VehicleBodies). Forward = +Z, right = -X,
## origin on the ground. TrafficRenderer draws them as MultiMeshes with shaders/traffic_vehicle.gdshader.
## Rebuild: godot --headless --path . -s res://world/generator/district_build.gd -- --props

const SEDAN: StringName = &"sedan"
const HATCHBACK: StringName = &"hatchback"
const VAN: StringName = &"van"
const PICKUP: StringName = &"pickup"
const TAXI: StringName = &"taxi"
const BUS: StringName = &"bus"
const TRUCK: StringName = &"truck"
const DELIVERY: StringName = &"delivery"
const GARBAGE: StringName = &"garbage"
const TOW: StringName = &"tow"
const AMBULANCE: StringName = &"ambulance"
const FIRE: StringName = &"fire"
const MODELS: Array[StringName] = [SEDAN, HATCHBACK, VAN, PICKUP, TAXI, BUS, TRUCK, DELIVERY, GARBAGE, TOW, AMBULANCE, FIRE]
## The vehicle type (VehicleCatalog) each simple shape is made from.
const TYPE_OF: Dictionary[StringName, StringName] = {
	SEDAN: &"sedan", HATCHBACK: &"hatchback", VAN: &"small_van", PICKUP: &"pickup", TAXI: &"taxi", BUS: &"city_bus", TRUCK: &"long_hood_truck",
	DELIVERY: &"box_truck", GARBAGE: &"garbage_truck", TOW: &"tow_truck", AMBULANCE: &"ambulance", FIRE: &"fire_engine"}
const DIR: String = "res://world/traffic/meshes"
const SHADER_PATH: String = "res://shaders/traffic_vehicle.gdshader"
const CLASS_SCALE: float = 32.0
## Part id -> [colour, class of the shader].
const PARTS: Dictionary[StringName, Array] = {
	&"trim": [Color(0.12, 0.12, 0.125), 0], &"paint": [Color(1.0, 1.0, 1.0), 2], &"chrome": [Color(0.72, 0.73, 0.75), 3],
	&"glass": [Color(0.08, 0.1, 0.12), 4], &"head": [Color(1.0, 0.95, 0.84), 5], &"tail": [Color(0.75, 0.05, 0.04), 6],
	&"window": [Color(0.09, 0.11, 0.13), 7], &"beacon": [Color(1.0, 0.55, 0.08), 8], &"lit": [Color(1.0, 0.72, 0.25), 9],
	&"yellow": [Color(0.96, 0.7, 0.07), 1], &"white": [Color(0.88, 0.88, 0.86), 1], &"red": [Color(0.72, 0.07, 0.06), 1],
	&"green": [Color(0.13, 0.36, 0.2), 1], &"grey": [Color(0.42, 0.43, 0.44), 1], &"dark": [Color(0.07, 0.07, 0.075), 0], &"tyre": [Color(0.055, 0.055, 0.058), 0],
	&"orange": [Color(0.9, 0.4, 0.06), 1], &"steel": [Color(0.55, 0.57, 0.6), 3], &"blue": [Color(0.08, 0.2, 0.55), 1]}
const LOD_ERROR: Dictionary[StringName, float] = {&"paint": 0.03, &"glass": 0.03, &"window": 0.03, &"trim": 0.07, &"dark": 0.05, &"white": 0.03,
	&"red": 0.03, &"steel": 0.04, &"head": 0.04, &"tail": 0.04, &"chrome": 0.03}

static var _meshes: Dictionary[StringName, ArrayMesh] = {}
static var _material: ShaderMaterial = null


## The shared material of every model.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load(SHADER_PATH) as Shader
	return _material


## Mesh of [param model] (a MODELS name; unknown names give the sedan).
static func mesh_of(model: StringName) -> ArrayMesh:
	var key: StringName = model if TYPE_OF.has(model) else SEDAN
	if not _meshes.has(key):
		var m: ArrayMesh = load(path_of(key)) as ArrayMesh if ResourceLoader.exists(path_of(key)) else build(key)
		m.surface_set_material(0, material())
		_meshes[key] = m
	return _meshes[key]


static func path_of(model: StringName) -> String:
	return "%s/%s.res" % [DIR, model]


## Frees the shared meshes (tests, end of the game).
static func clear_cache() -> void:
	_meshes.clear()
	_material = null


static func size_of(model: StringName) -> Vector3:
	var spec: VehicleSpec = VehicleCatalog.get_spec(TYPE_OF.get(model, &"sedan"))
	return Vector3(spec.width, spec.height, spec.length)


## Builds and saves every mesh.
static func bake_meshes() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for m: StringName in MODELS:
		var mesh: ArrayMesh = build(m)
		ResourceSaver.save(mesh, path_of(m), ResourceSaver.FLAG_COMPRESS)
		print("  %s: %d triangles" % [m, (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3])


## Builds the one-surface mesh of [param model]: the far mesh of the real vehicle (VehicleBodies), thinned out.
static func build(model: StringName) -> ArrayMesh:
	var ids: Array[StringName] = []
	return _merge(build_parts(TYPE_OF.get(model, &"sedan"), ids), ids, LOD_ERROR)


## The far mesh of a vehicle type with one surface per part id (PARTS; written to [param ids]), without people and plates.
static func build_parts(type: StringName, ids: Array[StringName]) -> ArrayMesh:
	var spec: VehicleSpec = VehicleCatalog.get_spec(type)
	var src: ArrayMesh = VehicleBodies.build(spec, true)
	var tools: Dictionary[StringName, SurfaceTool] = {}
	for s: int in src.get_surface_count():
		var a: Array = src.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t: int in range(0, idx.size(), 3):
			var i: int = idx[t]
			var id: StringName = _part_id(roundi(uv2[i].x), roundi(uv2[i].y), c[i], spec)
			if id == &"":
				continue
			if not tools.has(id):
				tools[id] = SurfaceTool.new()
				tools[id].begin(Mesh.PRIMITIVE_TRIANGLES)
				ids.append(id)
			for k: int in 3:
				tools[id].set_normal(n[idx[t + k]])
				tools[id].add_vertex(v[idx[t + k]])
	var out: ArrayMesh = ArrayMesh.new()
	for id: StringName in ids:
		tools[id].index()
		tools[id].commit(out)
	return out


## Which of PARTS a vertex of the vehicle mesh belongs to ("" = left out).
static func _part_id(part: int, finish: int, tint: Color, spec: VehicleSpec) -> StringName:
	match part:
		VehicleKit.Part.PAINT_A, VehicleKit.Part.DECAL, VehicleKit.Part.TINT_DECAL, VehicleKit.Part.NUMBER:
			return &"paint"
		VehicleKit.Part.PAINT_B:
			return _plain(spec.paint_b)
		VehicleKit.Part.CHROME:
			return &"chrome"
		VehicleKit.Part.HEAD:
			return &"head"
		VehicleKit.Part.TAIL:
			return &"tail"
		VehicleKit.Part.BAR:
			return &"beacon"
		VehicleKit.Part.GLASS:
			return &"window" if spec.kind == VehicleSpec.KIND_BUS else &"glass"
		VehicleKit.Part.PERSON, VehicleKit.Part.PLATE, VehicleKit.Part.REVERSE, VehicleKit.Part.TURN:
			return &""
	return &"steel" if finish == VehicleKit.Finish.METAL else _plain(tint)


static func _plain(c: Color) -> StringName:
	if c.r > 0.35 and c.g < c.r * 0.45:
		return &"red"
	return &"white" if c.get_luminance() > 0.45 else &"dark"


static func _merge(src: ArrayMesh, ids: Array[StringName], errors: Dictionary[StringName, float]) -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	for s: int in src.get_surface_count():
		var a: Array = src.surface_get_arrays(s)
		var sv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var sn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var si: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if errors.has(ids[s]):
			si = ParkedCarKit._simplify(src, s, errors[ids[s]])
		var part: Array = PARTS.get(ids[s], PARTS[&"trim"])
		var col: Color = part[0]
		col.a = float(int(part[1])) / CLASS_SCALE
		var remap: Dictionary[int, int] = {}
		for i: int in si:
			if not remap.has(i):
				remap[i] = v.size()
				v.append(sv[i])
				n.append(sn[i])
				c.append(col)
			idx.append(remap[i])
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, KitMesh._arrays(v, n, c, idx))
	return m

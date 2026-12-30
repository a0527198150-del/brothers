class_name TrafficVehicleKit
extends RefCounted
## Models of everything that drives in traffic, each one baked mesh with one surface (world/traffic/meshes/*.res):
## the bodies of TrafficCar thinned out (sedan, hatchback, van, pickup, taxi) and the vehicles that exist only here:
## the yellow city bus, lorry, delivery van, garbage truck, tow truck, ambulance and fire engine. Forward = +Z, right =
## -X, origin on the ground. TrafficRenderer draws them as MultiMeshes with shaders/traffic_vehicle.gdshader.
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
## Models that TrafficCar can also show as a detailed node close to the camera.
const DETAILED: Array[StringName] = [SEDAN, HATCHBACK, VAN, PICKUP, TAXI]
## Size (width, height, length) and distance between the axles.
const SIZES: Dictionary[StringName, Vector3] = {
	SEDAN: Vector3(1.9, 1.42, 4.9), HATCHBACK: Vector3(1.88, 1.45, 4.2), VAN: Vector3(1.96, 1.95, 4.96),
	PICKUP: Vector3(1.96, 1.63, 5.1), TAXI: Vector3(1.9, 1.6, 4.9), BUS: Vector3(2.5, 3.15, 11.6),
	TRUCK: Vector3(2.45, 3.45, 8.6), DELIVERY: Vector3(2.15, 2.85, 6.4), GARBAGE: Vector3(2.45, 3.3, 8.2),
	TOW: Vector3(2.2, 2.4, 6.9), AMBULANCE: Vector3(2.1, 2.7, 6.0), FIRE: Vector3(2.45, 3.2, 9.0)}
const WHEELBASES: Dictionary[StringName, float] = {
	SEDAN: 2.73, HATCHBACK: 2.53, VAN: 3.12, PICKUP: 3.24, TAXI: 2.73, BUS: 6.4, TRUCK: 5.0, DELIVERY: 3.7,
	GARBAGE: 4.8, TOW: 4.0, AMBULANCE: 3.6, FIRE: 5.1}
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
const LOD_ERROR: Dictionary[StringName, float] = {&"paint": 0.02, &"glass": 0.02, &"trim": 0.07, &"head": 0.04, &"tail": 0.04, &"chrome": 0.03}
## Bodies of the lorries, the bus and so on.
const BIG_LOD_ERROR: Dictionary[StringName, float] = {&"yellow": 0.012, &"white": 0.012, &"red": 0.012, &"green": 0.012, &"paint": 0.012,
	&"orange": 0.012, &"steel": 0.03}
const WHEEL_SEGMENTS: int = 14
const TRUCK_WHEEL_R: float = 0.48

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
	var key: StringName = model if SIZES.has(model) else SEDAN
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
	return SIZES.get(model, SIZES[SEDAN])


static func wheelbase_of(model: StringName) -> float:
	return WHEELBASES.get(model, WHEELBASES[SEDAN])


## Builds and saves every mesh.
static func bake_meshes() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for m: StringName in MODELS:
		var mesh: ArrayMesh = build(m)
		ResourceSaver.save(mesh, path_of(m), ResourceSaver.FLAG_COMPRESS)
		print("  %s: %d triangles" % [m, (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3])


## Builds the one-surface mesh of [param model].
static func build(model: StringName) -> ArrayMesh:
	var ids: Array[StringName] = []
	match model:
		SEDAN:
			return _merge(TrafficCar.build_body_mesh(TrafficCar.Variant.SEDAN, false, ids), ids, LOD_ERROR)
		TAXI:
			return _merge(TrafficCar.build_body_mesh(TrafficCar.Variant.SEDAN, true, ids), ids, LOD_ERROR)
		HATCHBACK:
			return _merge(TrafficCar.build_body_mesh(TrafficCar.Variant.HATCHBACK, false, ids), ids, LOD_ERROR)
		VAN:
			return _merge(TrafficCar.build_body_mesh(TrafficCar.Variant.VAN, false, ids), ids, LOD_ERROR)
		PICKUP:
			return _merge(TrafficCar.build_body_mesh(TrafficCar.Variant.PICKUP, false, ids), ids, LOD_ERROR)
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	match model:
		BUS:
			_bus(kit)
		TRUCK:
			_truck(kit)
		DELIVERY:
			_delivery(kit)
		GARBAGE:
			_garbage(kit)
		TOW:
			_tow(kit)
		AMBULANCE:
			_ambulance(kit)
		_:
			_fire(kit)
	return _merge(kit.build({}, ids), ids, BIG_LOD_ERROR)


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


# --- Parts ----------------------------------------------------------------------------------------------------------------

static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _rbox(kit: VehicleMeshKit, id: StringName, size: Vector3, at: Vector3, radius: float = 0.06) -> void:
	kit.append_mesh(id, CarShapeBuilder.rounded_box(size, radius), _at(at.x, at.y, at.z))


## Side outline (z, y) with round wheel arches at [param axles].
static func _outline(top: PackedVector2Array, floor_y: float, axles: Array[float], arch_r: float) -> PackedVector2Array:
	# `top` runs from the front bottom corner over the roof to the rear bottom corner; the floor goes back to the front.
	var pts: PackedVector2Array = top.duplicate()
	var order: Array[float] = axles.duplicate()
	order.sort()
	for z: float in order:
		var sink: float = asin(clampf((TRUCK_WHEEL_R - floor_y) / arch_r, -0.9, 0.9))
		for k: int in 9:
			var a: float = PI + sink - (PI + 2.0 * sink) * float(k) / 8.0
			pts.append(Vector2(z + cos(a) * arch_r, TRUCK_WHEEL_R + sin(a) * arch_r))
	return pts


static func _wheels(kit: VehicleMeshKit, axles: Array[float], half_w: float, dual_from: int = 1, rim: StringName = &"chrome") -> void:
	for k: int in axles.size():
		var width: float = 0.3 if k < dual_from else 0.5
		for side: float in [1.0, -1.0]:
			var turn: Basis = Basis(Vector3.BACK, PI * 0.5)
			var at: Vector3 = Vector3((half_w - width * 0.5) * side, TRUCK_WHEEL_R, axles[k])
			kit.add_cylinder(&"tyre", TRUCK_WHEEL_R, width, Transform3D(turn, at), WHEEL_SEGMENTS)
			kit.add_cylinder(rim, TRUCK_WHEEL_R * 0.56, 0.03, Transform3D(turn, at + Vector3(width * 0.5 * side, 0.0, 0.0)), WHEEL_SEGMENTS)
			kit.add_cylinder(&"tyre", TRUCK_WHEEL_R * 0.2, 0.09, Transform3D(turn, at + Vector3(width * 0.5 * side, 0.0, 0.0)), 6)


static func _lamps(kit: VehicleMeshKit, nose_z: float, tail_z: float, half_w: float, y: float, tail_y: float) -> void:
	for side: float in [1.0, -1.0]:
		_rbox(kit, &"head", Vector3(0.34, 0.2, 0.08), Vector3((half_w - 0.3) * side, y, nose_z), 0.03)
		_rbox(kit, &"tail", Vector3(0.16, 0.34, 0.06), Vector3((half_w - 0.16) * side, tail_y, tail_z), 0.03)
		# Mirror on an arm.
		kit.add_box(&"dark", Vector3(0.05, 0.42, 0.18), _at((half_w + 0.17) * side, 2.05, nose_z - 0.55))
		kit.add_box(&"dark", Vector3(0.22, 0.04, 0.04), _at((half_w + 0.06) * side, 2.2, nose_z - 0.55))
	kit.add_box(&"chrome", Vector3(0.5, 0.13, 0.02), _at(0.0, 0.52, tail_z - 0.03))
	kit.add_box(&"chrome", Vector3(0.5, 0.13, 0.02), _at(0.0, 0.5, nose_z + 0.05))


## A lorry cab: nose from z = [param z1] back to [param z0].
static func _cab(kit: VehicleMeshKit, paint: StringName, z0: float, z1: float, half_w: float, top_y: float, axle_z: float) -> void:
	var outline: PackedVector2Array = _outline(PackedVector2Array([Vector2(z1, 0.5), Vector2(z1 + 0.03, 1.25), Vector2(z1 - 0.12, 1.5),
			Vector2(z1 - 0.42, top_y - 0.12), Vector2(z1 - 0.7, top_y), Vector2(z0, top_y), Vector2(z0, 0.5)]), 0.5, [axle_z], 0.6)
	kit.append_mesh(paint, CarShapeBuilder.rounded_extrusion(outline, half_w, half_w - 0.05, 0.08, 2, 0), Transform3D.IDENTITY)
	# Windscreen: a sloped pane on the nose, and the side windows.
	var slope: float = atan2(0.3, top_y - 0.12 - 1.5)
	var len: float = Vector2(0.3, top_y - 0.12 - 1.5).length()
	kit.append_mesh(&"glass", CarShapeBuilder.rounded_box(Vector3(half_w * 2.0 - 0.3, len - 0.08, 0.05), 0.02),
			Transform3D(Basis(Vector3.RIGHT, -slope), Vector3(0.0, (1.5 + top_y - 0.12) * 0.5, z1 - 0.265)))
	for side: float in [1.0, -1.0]:
		_rbox(kit, &"glass", Vector3(0.03, 0.62, 0.86), Vector3((half_w - 0.03) * side, top_y - 0.62, z1 - 0.98), 0.02)
		kit.add_box(&"trim", Vector3(0.012, 1.5, 0.02), _at((half_w + 0.003) * side, 1.25, z1 - 0.5))
		kit.add_box(&"trim", Vector3(0.012, 1.5, 0.02), _at((half_w + 0.003) * side, 1.25, z0 + 0.12))
		kit.add_box(&"chrome", Vector3(0.03, 0.035, 0.18), _at((half_w + 0.01) * side, 1.28, z0 + 0.35))
		_rbox(kit, &"dark", Vector3(0.3, 0.1, 0.5), Vector3((half_w - 0.16) * side, 0.5, z1 - 0.9 if absf(axle_z - z1 + 0.9) > 0.9 else z0 + 0.15), 0.03)
	_rbox(kit, &"trim", Vector3(half_w * 2.0 - 0.02, 0.3, 0.22), Vector3(0.0, 0.52, z1 + 0.02), 0.06)
	_rbox(kit, &"trim", Vector3(half_w * 2.0 - 0.95, 0.5, 0.05), Vector3(0.0, 1.06, z1 + 0.03), 0.02)
	for k: int in 3:
		kit.add_box(&"chrome", Vector3(half_w * 2.0 - 1.0, 0.025, 0.03), _at(0.0, 0.92 + 0.14 * float(k), z1 + 0.06))


## The frame under a lorry's body, with fuel tank and mud flaps.
static func _chassis(kit: VehicleMeshKit, z0: float, z1: float, rear_axle: float) -> void:
	kit.add_box(&"dark", Vector3(0.9, 0.22, z1 - z0), _at(0.0, 0.66, (z0 + z1) * 0.5))
	kit.append_mesh(&"steel", CarShapeBuilder.rounded_box(Vector3(0.5, 0.5, 1.0), 0.16), _at(0.9, 0.62, (z1 + rear_axle) * 0.5 + 0.2))
	for side: float in [1.0, -1.0]:
		kit.add_box(&"dark", Vector3(0.52, 0.5, 0.02), _at(0.92 * side, 0.4, rear_axle - 0.62))


static func _bus(kit: VehicleMeshKit) -> void:
	var axles: Array[float] = [3.25, -3.15]
	var outline: PackedVector2Array = _outline(PackedVector2Array([Vector2(5.7, 0.36), Vector2(5.8, 0.9), Vector2(5.78, 1.3), Vector2(5.55, 2.95),
			Vector2(5.3, 3.12), Vector2(-5.5, 3.12), Vector2(-5.74, 2.95), Vector2(-5.78, 0.9), Vector2(-5.7, 0.36)]), 0.36, axles, 0.62)
	kit.append_mesh(&"yellow", CarShapeBuilder.rounded_extrusion(outline, 1.25, 1.2, 0.1, 2, 0), Transform3D.IDENTITY)
	_wheels(kit, axles, 1.22)
	# Black window band with pillars between lit panes, thin stripe under it.
	for side: float in [1.0, -1.0]:
		_rbox(kit, &"dark", Vector3(0.03, 1.02, 10.7), Vector3(1.225 * side, 2.2, -0.05), 0.02)
		var z: float = 4.55
		while z > -5.2:
			if side < 0.0 and (absf(z - 4.55) < 0.2 or absf(z + 0.2) < 0.75):
				z -= 1.16
				continue
			_rbox(kit, &"window", Vector3(0.03, 0.86, 1.02), Vector3(1.24 * side, 2.22, z), 0.02)
			z -= 1.16
		kit.add_box(&"dark", Vector3(0.012, 0.1, 10.6), _at(1.248 * side, 1.32, -0.05))
		kit.add_box(&"white", Vector3(0.012, 0.06, 10.6), _at(1.249 * side, 1.2, -0.05))
	# Doors on the right side (-X): front and middle.
	for dz: float in [4.6, -0.2]:
		_rbox(kit, &"dark", Vector3(0.04, 2.25, 1.24), Vector3(-1.23, 1.6, dz), 0.02)
		for k: float in [-0.3, 0.3]:
			_rbox(kit, &"window", Vector3(0.04, 1.95, 0.5), Vector3(-1.245, 1.62, dz + k), 0.02)
	# Windscreen in the sloped nose, destination sign above it, rear window.
	kit.append_mesh(&"window", CarShapeBuilder.rounded_box(Vector3(2.2, 1.15, 0.05), 0.02), Transform3D(Basis(Vector3.RIGHT, -0.137), Vector3(0.0, 1.95, 5.71)))
	kit.add_box(&"dark", Vector3(0.05, 1.12, 0.06), Transform3D(Basis(Vector3.RIGHT, -0.137), Vector3(0.0, 1.95, 5.725)))
	kit.append_mesh(&"dark", CarShapeBuilder.rounded_box(Vector3(1.9, 0.32, 0.06), 0.02), Transform3D(Basis(Vector3.RIGHT, -0.137), Vector3(0.0, 2.74, 5.6)))
	kit.append_mesh(&"lit", CarShapeBuilder.rounded_box(Vector3(1.2, 0.2, 0.06), 0.02), Transform3D(Basis(Vector3.RIGHT, -0.137), Vector3(0.2, 2.74, 5.62)))
	_rbox(kit, &"window", Vector3(1.9, 0.7, 0.04), Vector3(0.0, 2.3, -5.76), 0.02)
	_rbox(kit, &"trim", Vector3(2.44, 0.26, 0.16), Vector3(0.0, 0.5, 5.78), 0.05)
	_rbox(kit, &"trim", Vector3(2.44, 0.26, 0.16), Vector3(0.0, 0.5, -5.76), 0.05)
	_rbox(kit, &"grey", Vector3(1.7, 0.24, 2.4), Vector3(0.0, 3.2, 1.6), 0.08)
	_rbox(kit, &"grey", Vector3(1.5, 0.2, 1.4), Vector3(0.0, 3.18, -3.4), 0.08)
	for k2: int in 4:
		kit.add_box(&"dark", Vector3(1.4, 0.03, 0.03), _at(0.0, 1.0 + 0.12 * float(k2), -5.79))
	_lamps(kit, 5.76, -5.77, 1.25, 0.86, 1.35)


static func _truck(kit: VehicleMeshKit) -> void:
	_cab(kit, &"paint", 2.35, 4.2, 1.2, 2.55, 3.2)
	_chassis(kit, -4.2, 2.4, -1.8)
	_rbox(kit, &"white", Vector3(2.44, 2.5, 6.3), Vector3(0.0, 2.15, -1.05), 0.05)
	for side: float in [1.0, -1.0]:
		for k: int in 6:
			kit.add_box(&"grey", Vector3(0.02, 2.4, 0.04), _at(1.222 * side, 2.15, -3.7 + 1.06 * float(k)))
		kit.add_box(&"grey", Vector3(0.03, 0.12, 6.32), _at(1.215 * side, 0.94, -1.05))
	kit.add_box(&"grey", Vector3(0.03, 2.3, 0.03), _at(0.0, 2.12, -4.21))
	for x: float in [-0.4, 0.4]:
		kit.add_box(&"steel", Vector3(0.04, 2.3, 0.05), _at(x, 2.12, -4.22))
	_rbox(kit, &"dark", Vector3(2.3, 0.14, 0.12), Vector3(0.0, 0.55, -4.2), 0.03)
	# Wind deflector above the cab.
	_rbox(kit, &"paint", Vector3(2.1, 0.5, 0.9), Vector3(0.0, 2.75, 2.95), 0.16)
	_wheels(kit, [3.2, -1.8], 1.18)
	_lamps(kit, 4.22, -4.22, 1.2, 0.86, 0.75)


static func _delivery(kit: VehicleMeshKit) -> void:
	_cab(kit, &"white", 1.5, 3.1, 1.02, 2.2, 2.2)
	_chassis(kit, -3.1, 1.6, -1.5)
	_rbox(kit, &"paint", Vector3(2.12, 2.1, 4.7), Vector3(0.0, 1.78, -0.78), 0.06)
	for side: float in [1.0, -1.0]:
		kit.add_box(&"white", Vector3(0.012, 0.5, 4.3), _at(1.062 * side, 2.05, -0.78))
	kit.add_box(&"grey", Vector3(1.8, 1.8, 0.03), _at(0.0, 1.75, -3.14))
	for k: int in 7:
		kit.add_box(&"trim", Vector3(1.8, 0.015, 0.02), _at(0.0, 0.95 + 0.26 * float(k), -3.16))
	_wheels(kit, [2.2, -1.5], 1.0)
	_lamps(kit, 3.12, -3.14, 1.02, 0.86, 0.8)


static func _garbage(kit: VehicleMeshKit) -> void:
	_cab(kit, &"white", 2.2, 4.0, 1.2, 2.5, 3.1)
	_chassis(kit, -3.9, 2.3, -1.7)
	var body: PackedVector2Array = PackedVector2Array([Vector2(2.0, 0.95), Vector2(2.0, 3.05), Vector2(1.7, 3.28), Vector2(-2.2, 3.28), Vector2(-3.4, 2.9), Vector2(-4.05, 2.0),
			Vector2(-4.0, 1.35), Vector2(-3.2, 0.95)])
	kit.append_mesh(&"green", CarShapeBuilder.rounded_extrusion(body, 1.2, 1.2, 0.08, 2, 0), Transform3D.IDENTITY)
	for side: float in [1.0, -1.0]:
		for k: int in 5:
			kit.add_box(&"green", Vector3(0.05, 2.0, 0.1), _at(1.21 * side, 2.1, 1.6 - 0.9 * float(k)))
		kit.add_box(&"white", Vector3(0.012, 0.25, 3.6), _at(1.24 * side, 1.35, 0.0))
		kit.add_box(&"steel", Vector3(0.05, 1.5, 0.05), _at(1.1 * side, 1.8, -4.02))
	_rbox(kit, &"dark", Vector3(2.0, 0.9, 0.5), Vector3(0.0, 1.55, -3.85), 0.05)
	kit.add_box(&"steel", Vector3(2.2, 0.06, 0.5), _at(0.0, 0.62, -4.0))
	_rbox(kit, &"beacon", Vector3(0.3, 0.14, 0.2), Vector3(0.0, 2.58, 3.0), 0.04)
	_wheels(kit, [3.1, -1.7], 1.18)
	_lamps(kit, 4.02, -4.06, 1.2, 0.86, 1.05)


static func _tow(kit: VehicleMeshKit) -> void:
	_cab(kit, &"orange", 1.55, 3.4, 1.08, 2.25, 2.4)
	_chassis(kit, -3.4, 1.7, -1.6)
	_rbox(kit, &"orange", Vector3(2.14, 0.6, 4.2), Vector3(0.0, 1.05, -0.95), 0.06)
	kit.add_box(&"steel", Vector3(1.9, 0.03, 4.0), _at(0.0, 1.365, -0.95))
	# Crane boom, winch and the lifting fork at the back.
	kit.append_mesh(&"dark", CarShapeBuilder.rounded_box(Vector3(0.24, 0.24, 3.3), 0.04), Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0.0, 1.95, -1.9)))
	_rbox(kit, &"dark", Vector3(0.5, 0.7, 0.6), Vector3(0.0, 1.6, -0.5), 0.05)
	kit.add_cylinder(&"steel", 0.03, 1.5, _at(0.0, 1.9, -3.38), 6)
	kit.add_box(&"dark", Vector3(1.7, 0.12, 0.12), _at(0.0, 0.42, -3.75))
	kit.add_box(&"dark", Vector3(0.18, 0.14, 0.7), _at(0.0, 0.5, -3.45))
	for side: float in [1.0, -1.0]:
		kit.add_box(&"white", Vector3(0.012, 0.12, 3.9), _at(1.075 * side, 1.12, -0.95))
	_rbox(kit, &"beacon", Vector3(1.2, 0.14, 0.24), Vector3(0.0, 2.33, 2.1), 0.05)
	_wheels(kit, [2.4, -1.6], 1.06)
	_lamps(kit, 3.42, -3.08, 1.08, 0.86, 0.95)


static func _ambulance(kit: VehicleMeshKit) -> void:
	_cab(kit, &"white", 1.2, 2.92, 1.02, 2.1, 2.05)
	_chassis(kit, -2.95, 1.3, -1.55)
	_rbox(kit, &"white", Vector3(2.1, 1.95, 4.2), Vector3(0.0, 1.68, -0.86), 0.08)
	for side: float in [1.0, -1.0]:
		kit.add_box(&"red", Vector3(0.012, 0.3, 4.05), _at(1.052 * side, 1.35, -0.86))
		kit.add_box(&"red", Vector3(0.012, 0.3, 1.5), _at(1.025 * side, 1.2, 1.95))
		# A plain red star of life is a mark of its own; two crossed bars would be a protected sign, so: chevrons.
		for k: int in 4:
			kit.add_box(&"red", Vector3(0.3, 0.1, 0.012), Transform3D(Basis(Vector3.BACK, 0.7 * side), Vector3(0.55 * side, 0.95 + 0.4 * float(k), -2.965)))
		_rbox(kit, &"window", Vector3(0.03, 0.5, 0.9), Vector3(1.05 * side, 2.1, 0.3), 0.02)
		_rbox(kit, &"window", Vector3(0.6, 0.45, 0.03), Vector3(0.5 * side, 2.15, -2.965), 0.02)
	_rbox(kit, &"red", Vector3(1.7, 0.16, 0.26), Vector3(0.0, 2.72, 1.0), 0.05)
	_rbox(kit, &"blue", Vector3(0.6, 0.17, 0.27), Vector3(0.0, 2.72, 1.0), 0.05)
	_wheels(kit, [2.05, -1.55], 1.0)
	_lamps(kit, 2.94, -2.96, 1.02, 0.86, 0.8)


static func _fire(kit: VehicleMeshKit) -> void:
	_cab(kit, &"red", 1.6, 4.4, 1.2, 2.6, 3.3)
	for side: float in [1.0, -1.0]:
		_rbox(kit, &"glass", Vector3(0.03, 0.62, 0.8), Vector3(1.18 * side, 1.98, 2.3), 0.02)
	_chassis(kit, -4.4, 1.7, -1.9)
	_rbox(kit, &"red", Vector3(2.44, 1.75, 5.9), Vector3(0.0, 1.72, -1.4), 0.06)
	for side: float in [1.0, -1.0]:
		for k: int in 4:
			kit.add_box(&"steel", Vector3(0.02, 1.05, 1.2), _at(1.222 * side, 1.85, 0.7 - 1.32 * float(k)))
			for r: int in 4:
				kit.add_box(&"grey", Vector3(0.025, 0.015, 1.18), _at(1.226 * side, 1.5 + 0.22 * float(r), 0.7 - 1.32 * float(k)))
		kit.add_box(&"white", Vector3(0.014, 0.14, 8.4), _at(1.228 * side, 1.18, 0.1))
		# Ladder on the roof.
		kit.add_box(&"steel", Vector3(0.07, 0.1, 5.6), _at(0.3 * side, 2.85, -1.3))
	for r2: int in 12:
		kit.add_box(&"steel", Vector3(0.6, 0.04, 0.05), _at(0.0, 2.87, 1.2 - 0.46 * float(r2)))
	_rbox(kit, &"red", Vector3(1.9, 0.18, 0.3), Vector3(0.0, 2.7, 3.4), 0.05)
	_rbox(kit, &"blue", Vector3(0.7, 0.19, 0.31), Vector3(0.0, 2.7, 3.4), 0.05)
	_wheels(kit, [3.3, -1.9], 1.18)
	_lamps(kit, 4.42, -4.38, 1.2, 0.86, 1.0)

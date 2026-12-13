class_name TrafficCar
extends Node3D
## Lightweight non-physics traffic car for the world agent (drop-in): sedan, hatchback, van or pickup
## (any colour), or a yellow taxi. Rounded body panels, alloy wheels, glass, emissive lamps, no brand badges.
## One MeshInstance3D, 6 surfaces = 6 draw calls (paint, glass, trim + tires, chrome, head, tail).
## Meshes are shared per body type; lamps brighten at night by themselves (shaders/vehicle_light.gdshader).
## Car forward = +Z, origin on the ground. Move it yourself (path follower, AI); wheels do not spin.
## A plain SEDAN picks its body shape (sedan, hatchback, van or pickup) from its node name, so a street of
## traffic shows a mix without any change in the traffic code; set_body_type() fixes the shape.

enum Variant { SEDAN, TAXI, HATCHBACK, VAN, PICKUP }

const LIGHT_SHADER_PATH: String = "res://shaders/vehicle_light.gdshader"
const TAXI_COLOR: Color = Color(0.98, 0.74, 0.04)
const SEDAN_COLORS: Array[Color] = [
	Color(0.12, 0.2, 0.42), Color(0.55, 0.06, 0.06), Color(0.75, 0.76, 0.78), Color(0.1, 0.3, 0.16),
	Color(0.06, 0.06, 0.07), Color(0.85, 0.84, 0.8), Color(0.35, 0.25, 0.18)]
const HEAD_COLOR: Color = Color(1.0, 0.95, 0.82)
const TAIL_COLOR: Color = Color(0.8, 0.03, 0.02)
const WHEEL_X: float = 0.78
const WHEEL_FRONT_Z: float = 1.35
const WHEEL_REAR_Z: float = -1.38
const WHEEL_RADIUS: float = 0.34
const WHEEL_WIDTH: float = 0.23
## Segments around a traffic wheel (tire, rim lip and disc), smoothing passes of the tire's cross-section
## and segments of the dark wheel-arch liners: a traffic car stays near 3,000 triangles (LOD 0).
const WHEEL_SEGMENTS: int = 12
const TIRE_SMOOTH_PASSES: int = 0
const ARCH_LINER_SEGMENTS: int = 8
## Traffic cars switch to their simpler mesh LODs twice as early as the default (an error of a pixel or two
## on a car 20 m away is not visible; the near cars keep the full mesh).
const LOD_BIAS: float = 0.5
const RIM_RATIO: float = 0.6
const ARCH_RADIUS: float = 0.41
const ARCH_STEPS: int = 9
## The arch dips a little below the axle so the sill sits lower than the wheel centre.
const ARCH_EXTRA_RAD: float = 0.22
const BODY_EDGE_RADIUS: float = 0.08
const GLASS_EDGE_RADIUS: float = 0.05
const ROOF_EDGE_RADIUS: float = 0.035
## Body shapes chosen for a plain SEDAN by its node name (sedans are the most common).
const AUTO_BODIES: Array[int] = [Variant.SEDAN, Variant.SEDAN, Variant.HATCHBACK, Variant.VAN, Variant.SEDAN,
		Variant.PICKUP, Variant.HATCHBACK]
const BODY_AUTO: int = -1

@export var variant: int = Variant.SEDAN
@export var paint_color: Color = SEDAN_COLORS[0]
## Body shape: BODY_AUTO (-1) = from the variant (a plain SEDAN picks one by its node name).
@export var body_type: int = BODY_AUTO

var mesh_instance: MeshInstance3D = null
var _paint_material: StandardMaterial3D = null
var _tail_material: ShaderMaterial = null
var _surface_ids: Array[StringName] = []



func _ready() -> void:
	mesh_instance = MeshInstance3D.new()
	mesh_instance.lod_bias = LOD_BIAS
	mesh_instance.name = "Body"
	add_child(mesh_instance)
	_apply_variant()


## 0 = sedan (uses paint_color; body shape by name), 1 = yellow taxi with a roof sign,
## 2 = hatchback, 3 = van, 4 = pickup.
func set_variant(value: int) -> void:
	variant = clampi(value, Variant.SEDAN, Variant.PICKUP)
	if mesh_instance != null:
		_apply_variant()


## Fixes the body shape (a Variant other than TAXI) or BODY_AUTO.
func set_body_type(value: int) -> void:
	body_type = value if value == BODY_AUTO else clampi(value, Variant.SEDAN, Variant.PICKUP)
	if mesh_instance != null:
		_apply_variant()


## The body shape in use (SEDAN, HATCHBACK, VAN or PICKUP; a taxi is a SEDAN body).
func get_body_type() -> int:
	return resolve_body(variant, body_type, String(name))


## Body shape for [param car_variant] with [param fixed_body] (BODY_AUTO = pick by [param node_name]).
static func resolve_body(car_variant: int, fixed_body: int, node_name: String) -> int:
	if car_variant == Variant.TAXI:
		return Variant.SEDAN
	if fixed_body != BODY_AUTO and fixed_body != Variant.TAXI:
		return fixed_body
	if car_variant != Variant.SEDAN:
		return car_variant
	return AUTO_BODIES[absi(node_name.hash()) % AUTO_BODIES.size()]


## Paint colour (ignored by the taxi).
func set_paint_color(color: Color) -> void:
	paint_color = color
	if _paint_material != null and variant != Variant.TAXI:
		_paint_material.albedo_color = color


func set_brake_lights(on: bool) -> void:
	if _tail_material != null:
		_tail_material.set_shader_parameter(&"brake_on", 1.0 if on else 0.0)


## Number of draw calls of this car (surfaces of its one mesh).
func get_draw_call_count() -> int:
	return mesh_instance.mesh.get_surface_count() if mesh_instance != null and mesh_instance.mesh != null else 0


func _apply_variant() -> void:
	var body: int = get_body_type()
	var taxi: bool = variant == Variant.TAXI
	var mesh_key: StringName = StringName("traffic_mesh_%d_%d" % [body, 1 if taxi else 0])
	var ids_key: StringName = StringName("traffic_ids_%d_%d" % [body, 1 if taxi else 0])
	var mesh: ArrayMesh = VehicleCache.get_value(mesh_key)
	if mesh == null:
		var ids: Array[StringName] = []
		mesh = build_body_mesh(body, taxi, ids)
		VehicleCache.set_value(mesh_key, mesh)
		VehicleCache.set_value(ids_key, ids)
	mesh_instance.mesh = mesh
	var cached_ids: Array = VehicleCache.get_value(ids_key)
	_surface_ids.assign(cached_ids)
	_paint_material = StandardMaterial3D.new()
	_paint_material.albedo_color = TAXI_COLOR if taxi else paint_color
	_paint_material.metallic = 0.35
	_paint_material.roughness = 0.26
	_tail_material = (_shared_material(&"tail") as ShaderMaterial).duplicate() as ShaderMaterial
	for i: int in _surface_ids.size():
		var id: StringName = _surface_ids[i]
		var mat: Material = _paint_material if id == &"paint" else (_tail_material if id == &"tail" else _shared_material(id))
		mesh_instance.set_surface_override_material(i, mat)


static func _shared_material(id: StringName) -> Material:
	var key: StringName = StringName("traffic_mat_%s" % id)
	var cached: Material = VehicleCache.get_value(key)
	if cached != null:
		return cached
	var mat: Material = null
	match id:
		&"glass":
			# Dielectric glass: dark tint, strong Fresnel reflections of the sky at grazing angles.
			var glass: StandardMaterial3D = _standard(Color(0.03, 0.045, 0.06), 0.0, 0.05)
			glass.metallic_specular = 1.0
			mat = glass
		&"trim":
			mat = _standard(Color(0.02, 0.02, 0.022), 0.0, 0.75)
		&"chrome":
			mat = _standard(Color(0.7, 0.71, 0.73), 0.85, 0.22)
		&"head":
			mat = _lamp(HEAD_COLOR, 0.7, 2.4, 0.0)
		&"tail":
			mat = _lamp(TAIL_COLOR, 0.45, 1.3, 2.6)
		_:
			mat = _standard(Color(0.5, 0.5, 0.5), 0.0, 0.5)
	VehicleCache.set_value(key, mat)
	return mat


static func _standard(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


static func _lamp(color: Color, day: float, night: float, brake_level: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(LIGHT_SHADER_PATH) as Shader
	m.set_shader_parameter(&"lamp_color", color)
	m.set_shader_parameter(&"day_level", day)
	m.set_shader_parameter(&"night_level", night)
	m.set_shader_parameter(&"brake_level", brake_level)
	return m


## Builds the shared body mesh of [param body] (a Variant other than TAXI); [param taxi] adds the roof sign.
## [param ids] receives the material id of every surface.
static func build_body_mesh(body: int, taxi: bool, ids: Array[StringName]) -> ArrayMesh:
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	match body:
		Variant.HATCHBACK:
			_build_hatchback(kit)
		Variant.VAN:
			_build_van(kit)
		Variant.PICKUP:
			_build_pickup(kit)
		_:
			_build_sedan(kit)
	if taxi:
		kit.append_mesh(&"head", CarShapeBuilder.rounded_box(Vector3(0.72, 0.2, 0.26), 0.05),
				Transform3D(Basis.IDENTITY, Vector3(0.0, 1.52, -0.35)))
		kit.add_box(&"trim", Vector3(0.74, 0.03, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.415, -0.35)))
	return CarShapeBuilder.with_lods(kit.build({}, ids))


static func _build_sedan(kit: VehicleMeshKit) -> void:
	var front: float = 1.35
	var rear: float = -1.38
	var lower: PackedVector2Array = PackedVector2Array([
		Vector2(2.38, 0.3), Vector2(2.47, 0.48), Vector2(2.46, 0.72), Vector2(2.3, 0.84),
		Vector2(1.0, 0.95), Vector2(-1.45, 0.965), Vector2(-2.3, 0.935), Vector2(-2.46, 0.78),
		Vector2(-2.45, 0.5), Vector2(-2.36, 0.32)])
	_arch(lower, rear)
	_arch(lower, front)
	_shell(kit, lower, Vector2(0.94, 0.88), PackedVector2Array([Vector2(1.04, 0.9), Vector2(0.2, 1.36),
			Vector2(-0.9, 1.37), Vector2(-1.52, 0.9)]), Vector2(0.86, 0.7),
			PackedVector2Array([Vector2(0.28, 1.33), Vector2(0.18, 1.405), Vector2(-0.92, 1.415),
			Vector2(-1.02, 1.35)]), Vector2(0.74, 0.72))
	_common(kit, front, rear, 2.46, -2.45, 0.68, 0.8, Vector2(0.36, 0.13), Vector2(0.42, 0.14), 0.94, true)
	_door_details(kit, [0.98, -0.2, -1.0], 0.88, 0.94)
	_pillar(kit, -0.24, 0.9, 1.37, 0.86, 0.7)


static func _build_hatchback(kit: VehicleMeshKit) -> void:
	var front: float = 1.28
	var rear: float = -1.25
	var lower: PackedVector2Array = PackedVector2Array([
		Vector2(2.02, 0.3), Vector2(2.1, 0.46), Vector2(2.09, 0.7), Vector2(1.92, 0.84),
		Vector2(0.9, 0.95), Vector2(-1.72, 0.98), Vector2(-2.0, 0.96), Vector2(-2.1, 0.82),
		Vector2(-2.09, 0.48), Vector2(-2.01, 0.32)])
	_arch(lower, rear)
	_arch(lower, front)
	_shell(kit, lower, Vector2(0.93, 0.88), PackedVector2Array([Vector2(0.94, 0.9), Vector2(0.12, 1.38),
			Vector2(-1.5, 1.41), Vector2(-1.98, 0.9)]), Vector2(0.85, 0.7),
			PackedVector2Array([Vector2(0.2, 1.35), Vector2(0.1, 1.425), Vector2(-1.52, 1.445),
			Vector2(-1.7, 1.38)]), Vector2(0.73, 0.71))
	_common(kit, front, rear, 2.09, -2.09, 0.7, 0.9, Vector2(0.34, 0.14), Vector2(0.2, 0.26), 0.93, true)
	_door_details(kit, [0.86, -0.38], 0.88, 0.93)
	_pillar(kit, -0.4, 0.9, 1.4, 0.85, 0.7)


static func _build_van(kit: VehicleMeshKit) -> void:
	var front: float = 1.62
	var rear: float = -1.5
	var lower: PackedVector2Array = PackedVector2Array([
		Vector2(2.42, 0.3), Vector2(2.5, 0.5), Vector2(2.48, 0.85), Vector2(2.3, 1.02),
		Vector2(1.74, 1.1), Vector2(-2.3, 1.12), Vector2(-2.44, 1.05), Vector2(-2.46, 0.5),
		Vector2(-2.38, 0.32)])
	_arch(lower, rear)
	_arch(lower, front)
	kit.append_mesh(&"paint", CarShapeBuilder.rounded_extrusion(lower, 0.97, 0.94, BODY_EDGE_RADIUS), Transform3D.IDENTITY)
	kit.append_mesh(&"glass", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(1.8, 1.05),
			Vector2(1.06, 1.84), Vector2(0.42, 1.86), Vector2(0.42, 1.05)]), 0.91, 0.85, GLASS_EDGE_RADIUS, 3, 1),
			Transform3D.IDENTITY)
	kit.append_mesh(&"paint", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(1.1, 1.79),
			Vector2(1.0, 1.9), Vector2(0.4, 1.92), Vector2(0.4, 1.8)]), 0.87, 0.85, ROOF_EDGE_RADIUS, 2, 1),
			Transform3D.IDENTITY)
	# Cargo box behind the cab.
	kit.append_mesh(&"paint", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(0.44, 1.04),
			Vector2(0.44, 1.92), Vector2(-2.3, 1.94), Vector2(-2.43, 1.86), Vector2(-2.43, 1.04)]), 0.95, 0.91,
			0.07, 3, 1), Transform3D.IDENTITY)
	_common(kit, front, rear, 2.49, -2.46, 0.76, 0.95, Vector2(0.34, 0.15), Vector2(0.12, 0.42), 0.97, false)
	_door_details(kit, [1.7, 0.44, 0.3, -0.75], 0.97, 0.94)
	# Rear door windows and the split of the rear doors.
	for side: float in [1.0, -1.0]:
		kit.append_mesh(&"glass", CarShapeBuilder.rounded_box(Vector3(0.6, 0.38, 0.03), 0.03),
				Transform3D(Basis.IDENTITY, Vector3(0.42 * side, 1.55, -2.44)))
	kit.add_box(&"trim", Vector3(0.012, 1.3, 0.02), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, -2.445)))


static func _build_pickup(kit: VehicleMeshKit) -> void:
	var front: float = 1.62
	var rear: float = -1.62
	var lower: PackedVector2Array = PackedVector2Array([
		Vector2(2.45, 0.32), Vector2(2.53, 0.5), Vector2(2.52, 0.8), Vector2(2.36, 0.98),
		Vector2(1.25, 1.06), Vector2(-2.48, 1.08), Vector2(-2.56, 1.0), Vector2(-2.56, 0.5),
		Vector2(-2.48, 0.36)])
	_arch(lower, rear)
	_arch(lower, front)
	_shell(kit, lower, Vector2(0.97, 0.93), PackedVector2Array([Vector2(1.24, 1.02), Vector2(0.55, 1.56),
			Vector2(-0.55, 1.58), Vector2(-0.7, 1.02)]), Vector2(0.88, 0.75),
			PackedVector2Array([Vector2(0.58, 1.52), Vector2(0.48, 1.605), Vector2(-0.56, 1.625),
			Vector2(-0.66, 1.56)]), Vector2(0.77, 0.75))
	_common(kit, front, rear, 2.53, -2.56, 0.76, 0.86, Vector2(0.36, 0.15), Vector2(0.1, 0.32), 0.97, false)
	_door_details(kit, [1.18, -0.74], 0.97, 0.93)
	# Open bed: dark floor between the bed walls, and the tailgate line.
	kit.add_box(&"trim", Vector3(1.62, 0.02, 1.66), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.082, -1.62)))
	kit.add_box(&"trim", Vector3(1.6, 0.012, 0.02), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, -2.565)))
	kit.add_box(&"chrome", Vector3(0.22, 0.04, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.94, -2.57)))


## Lower body, greenhouse (glass) and roof: rounded extrusions of side outlines.
static func _shell(kit: VehicleMeshKit, lower: PackedVector2Array, lower_w: Vector2, glass: PackedVector2Array,
		glass_w: Vector2, roof: PackedVector2Array, roof_w: Vector2) -> void:
	kit.append_mesh(&"paint", CarShapeBuilder.rounded_extrusion(lower, lower_w.x, lower_w.y, BODY_EDGE_RADIUS),
			Transform3D.IDENTITY)
	kit.append_mesh(&"glass", CarShapeBuilder.rounded_extrusion(glass, glass_w.x, glass_w.y, GLASS_EDGE_RADIUS, 3, 1),
			Transform3D.IDENTITY)
	kit.append_mesh(&"paint", CarShapeBuilder.rounded_extrusion(roof, roof_w.x, roof_w.y, ROOF_EDGE_RADIUS, 2, 1),
			Transform3D.IDENTITY)


## Wheels, lamps, bumpers, grille, plates, mirrors and an exhaust (shared by every body).
static func _common(kit: VehicleMeshKit, front: float, rear: float, nose_z: float, tail_z: float, head_y: float,
		tail_y: float, head_size: Vector2, tail_size: Vector2, side_x: float, wide_tail: bool) -> void:
	var liner: ArrayMesh = CarShapeBuilder.arch_liner(ARCH_RADIUS - 0.02, side_x - 0.06, ARCH_LINER_SEGMENTS)
	for z: float in [front, rear]:
		kit.append_mesh(&"trim", liner, Transform3D(Basis.IDENTITY, Vector3(0.0, WHEEL_RADIUS, z)))
		for side: float in [1.0, -1.0]:
			CarShapeBuilder.add_wheel(kit, &"trim", &"chrome", Vector3(WHEEL_X * side, WHEEL_RADIUS, z), side,
					WHEEL_RADIUS, WHEEL_WIDTH, RIM_RATIO, CarShapeBuilder.RimStyle.ALLOY, false, WHEEL_SEGMENTS,
					TIRE_SMOOTH_PASSES)
	var lamp_round: float = 0.03
	for side: float in [1.0, -1.0]:
		var head_x: float = side_x - 0.08 - head_size.x * 0.5
		kit.append_mesh(&"head", CarShapeBuilder.rounded_box(Vector3(head_size.x, head_size.y, 0.06), lamp_round),
				Transform3D(Basis.IDENTITY, Vector3(head_x * side, head_y, nose_z - 0.02)))
		kit.append_mesh(&"chrome", CarShapeBuilder.rounded_box(Vector3(head_size.x + 0.03, head_size.y + 0.03, 0.04),
				lamp_round), Transform3D(Basis.IDENTITY, Vector3(head_x * side, head_y, nose_z - 0.04)))
		var tail_x: float = side_x - 0.06 - tail_size.x * 0.5 if wide_tail else side_x - 0.05
		kit.append_mesh(&"tail", CarShapeBuilder.rounded_box(Vector3(tail_size.x, tail_size.y, 0.06), lamp_round),
				Transform3D(Basis.IDENTITY, Vector3(tail_x * side, tail_y, tail_z + 0.02)))
		# Side mirror on a short stalk.
		kit.append_mesh(&"paint", CarShapeBuilder.rounded_box(Vector3(0.06, 0.1, 0.16), 0.03),
				Transform3D(Basis.IDENTITY, Vector3((side_x + 0.05) * side, head_y + 0.34, front - 0.5)))
		kit.add_box(&"trim", Vector3(0.12, 0.035, 0.06), Transform3D(Basis.IDENTITY,
				Vector3((side_x - 0.03) * side, head_y + 0.31, front - 0.47)))
	# Bumpers (dark plastic), grille with a chrome strip, plates.
	var bumper: ArrayMesh = CarShapeBuilder.rounded_box(Vector3(side_x * 2.0 - 0.02, 0.2, 0.16), 0.06)
	kit.append_mesh(&"trim", bumper, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, nose_z - 0.02)))
	kit.append_mesh(&"trim", bumper, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, tail_z + 0.02)))
	var grille_w: float = (side_x - 0.08 - head_size.x) * 2.0 - 0.06
	kit.append_mesh(&"trim", CarShapeBuilder.rounded_box(Vector3(grille_w, head_size.y + 0.02, 0.05), 0.02),
			Transform3D(Basis.IDENTITY, Vector3(0.0, head_y - 0.01, nose_z - 0.01)))
	kit.add_box(&"chrome", Vector3(grille_w + 0.02, 0.018, 0.05), Transform3D(Basis.IDENTITY,
			Vector3(0.0, head_y + head_size.y * 0.5 + 0.012, nose_z - 0.012)))
	kit.add_box(&"chrome", Vector3(0.52, 0.12, 0.012), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.43, nose_z + 0.065)))
	kit.add_box(&"chrome", Vector3(0.52, 0.12, 0.012), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, tail_z - 0.012)))
	kit.add_cylinder(&"trim", 0.035, 0.16, Transform3D(Basis(Vector3.RIGHT, PI * 0.5),
			Vector3(-0.5, 0.27, tail_z + 0.05)), 8)


## Door seams (thin dark lines on both sides at [param seams_z]) and chrome handles.
static func _door_details(kit: VehicleMeshKit, seams_z: Array, belt_y: float, side_x: float) -> void:
	for side: float in [1.0, -1.0]:
		for z: Variant in seams_z:
			kit.add_box(&"trim", Vector3(0.008, belt_y - 0.36, 0.012), Transform3D(Basis.IDENTITY,
					Vector3((side_x - 0.005) * side, 0.36 + (belt_y - 0.36) * 0.5, float(z))))
		for i: int in seams_z.size() - 1:
			var z0: float = float(seams_z[i])
			var z1: float = float(seams_z[i + 1])
			if z0 - z1 < 0.5:
				continue
			kit.add_box(&"chrome", Vector3(0.025, 0.028, 0.14),
					Transform3D(Basis.IDENTITY, Vector3((side_x - 0.01) * side, belt_y - 0.1, z0 - 0.25)))


## B-pillar: a dark strip on the side glass at [param z] (glass from [param y0] to [param y1], half width
## [param w0] at the bottom to [param w1] at the top).
static func _pillar(kit: VehicleMeshKit, z: float, y0: float, y1: float, w0: float, w1: float) -> void:
	var tilt: float = atan((w0 - w1) / (y1 - y0))
	for side: float in [1.0, -1.0]:
		var y: float = (y0 + y1) * 0.5 + 0.02
		var x: float = lerpf(w0, w1, (y - y0) / (y1 - y0)) + 0.004
		kit.add_box(&"trim", Vector3(0.012, y1 - y0 - 0.06, 0.09), Transform3D(Basis(Vector3.BACK, tilt * side),
				Vector3(x * side, y, z)))


static func _arch(points: PackedVector2Array, centre_z: float) -> void:
	for i: int in ARCH_STEPS + 1:
		var a: float = PI + ARCH_EXTRA_RAD - (PI + 2.0 * ARCH_EXTRA_RAD) * float(i) / float(ARCH_STEPS)
		points.append(Vector2(centre_z + ARCH_RADIUS * cos(a), WHEEL_RADIUS + ARCH_RADIUS * sin(a)))

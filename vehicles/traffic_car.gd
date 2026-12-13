class_name TrafficCar
extends Node3D
## Lightweight non-physics traffic car for the world agent (drop-in): sedan (any colour) or yellow taxi.
## One MeshInstance3D, 6 surfaces = 6 draw calls (paint, glass, trim + tires, chrome, head, tail).
## Meshes are shared per variant; lamps brighten at night by themselves (shaders/vehicle_light.gdshader).
## Car forward = +Z, origin on the ground. Move it yourself (path follower, AI); wheels do not spin.

enum Variant { SEDAN, TAXI }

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
const WHEEL_WIDTH: float = 0.24
const ARCH_RADIUS: float = 0.41
const ARCH_STEPS: int = 7

@export var variant: int = Variant.SEDAN
@export var paint_color: Color = SEDAN_COLORS[0]

var mesh_instance: MeshInstance3D = null
var _paint_material: StandardMaterial3D = null
var _tail_material: ShaderMaterial = null
var _surface_ids: Array[StringName] = []



func _ready() -> void:
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "Body"
	add_child(mesh_instance)
	_apply_variant()


## 0 = sedan (uses paint_color), 1 = yellow taxi with a roof sign.
func set_variant(value: int) -> void:
	variant = clampi(value, Variant.SEDAN, Variant.TAXI)
	if mesh_instance != null:
		_apply_variant()


## Sedan paint colour (ignored by the taxi).
func set_paint_color(color: Color) -> void:
	paint_color = color
	if _paint_material != null and variant == Variant.SEDAN:
		_paint_material.albedo_color = color


func set_brake_lights(on: bool) -> void:
	if _tail_material != null:
		_tail_material.set_shader_parameter(&"brake_on", 1.0 if on else 0.0)


## Number of draw calls of this car (surfaces of its one mesh).
func get_draw_call_count() -> int:
	return mesh_instance.mesh.get_surface_count() if mesh_instance != null and mesh_instance.mesh != null else 0


func _apply_variant() -> void:
	var mesh_key: StringName = StringName("traffic_mesh_%d" % variant)
	var ids_key: StringName = StringName("traffic_ids_%d" % variant)
	var mesh: ArrayMesh = VehicleCache.get_value(mesh_key)
	if mesh == null:
		var ids: Array[StringName] = []
		mesh = _build_mesh(variant == Variant.TAXI, ids)
		VehicleCache.set_value(mesh_key, mesh)
		VehicleCache.set_value(ids_key, ids)
	mesh_instance.mesh = mesh
	var cached_ids: Array = VehicleCache.get_value(ids_key)
	_surface_ids.assign(cached_ids)
	_paint_material = StandardMaterial3D.new()
	_paint_material.albedo_color = TAXI_COLOR if variant == Variant.TAXI else paint_color
	_paint_material.metallic = 0.3
	_paint_material.roughness = 0.3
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
			mat = _standard(Color(0.05, 0.07, 0.09), 0.7, 0.08)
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


static func _build_mesh(taxi: bool, ids: Array[StringName]) -> ArrayMesh:
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	var lower: PackedVector2Array = PackedVector2Array([
		Vector2(2.38, 0.34), Vector2(2.46, 0.5), Vector2(2.45, 0.72), Vector2(2.3, 0.84),
		Vector2(1.0, 0.95), Vector2(-1.45, 0.96), Vector2(-2.3, 0.93), Vector2(-2.45, 0.78),
		Vector2(-2.44, 0.5), Vector2(-2.36, 0.36)])
	_arch(lower, WHEEL_REAR_Z)
	_arch(lower, WHEEL_FRONT_Z)
	kit.add_profile(&"paint", lower, 0.93, 0.88)
	var glass: PackedVector2Array = PackedVector2Array([
		Vector2(1.02, 0.94), Vector2(0.2, 1.36), Vector2(-0.9, 1.37), Vector2(-1.5, 0.94)])
	kit.add_profile(&"glass", glass, 0.85, 0.7)
	var roof: PackedVector2Array = PackedVector2Array([
		Vector2(0.28, 1.33), Vector2(0.18, 1.4), Vector2(-0.92, 1.41), Vector2(-1.02, 1.35)])
	kit.add_profile(&"paint", roof, 0.73, 0.71)
	var axis_x: Basis = Basis(Vector3.BACK, PI * 0.5)
	for z: float in [WHEEL_FRONT_Z, WHEEL_REAR_Z]:
		for side: float in [1.0, -1.0]:
			var centre: Vector3 = Vector3(WHEEL_X * side, WHEEL_RADIUS, z)
			kit.add_cylinder(&"trim", WHEEL_RADIUS, WHEEL_WIDTH, Transform3D(axis_x, centre), 14)
			kit.add_cylinder(&"chrome", WHEEL_RADIUS * 0.62, WHEEL_WIDTH + 0.01, Transform3D(axis_x, centre), 10)
	for side: float in [1.0, -1.0]:
		kit.add_box(&"head", Vector3(0.36, 0.13, 0.04), Transform3D(Basis.IDENTITY, Vector3(0.6 * side, 0.68, 2.455)))
		kit.add_box(&"tail", Vector3(0.4, 0.14, 0.04), Transform3D(Basis.IDENTITY, Vector3(0.6 * side, 0.78, -2.44)))
		kit.add_box(&"trim", Vector3(0.05, 0.1, 0.16), Transform3D(Basis.IDENTITY, Vector3(0.95 * side, 1.02, 0.88)))
	kit.add_box(&"trim", Vector3(1.86, 0.18, 0.1), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 2.45)))
	kit.add_box(&"trim", Vector3(1.86, 0.18, 0.1), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, -2.42)))
	kit.add_box(&"chrome", Vector3(0.6, 0.12, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.68, 2.455)))
	if taxi:
		kit.add_box(&"head", Vector3(0.7, 0.2, 0.26), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.51, -0.35)))
		kit.add_box(&"trim", Vector3(0.74, 0.03, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.41, -0.35)))
	return kit.build({}, ids)


static func _arch(points: PackedVector2Array, centre_z: float) -> void:
	for i: int in ARCH_STEPS + 1:
		var a: float = PI - PI * float(i) / float(ARCH_STEPS)
		points.append(Vector2(centre_z + ARCH_RADIUS * cos(a), WHEEL_RADIUS + ARCH_RADIUS * sin(a)))

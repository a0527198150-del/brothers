class_name BoatWake
extends Node3D
## Foam behind a boat (a ribbon on the water with two spreading arms), spray at the bow when it planes, and smoke
## from a hit engine. One mesh rebuilt ten times a second, only near the camera.

const SHADER_PATH: String = "res://shaders/boat_wake.gdshader"
const POINTS: int = 26
const STEP_S: float = 0.1
const MIN_KMH: float = 5.0
const VIEW_M: float = 220.0
const LIFT_M: float = 0.05
const SPRAY_KMH: float = 16.0

var boat: Boat = null
var _view: MeshInstance3D = null
var _mesh: ArrayMesh = null
var _trail: Array[Vector4] = []  # x, z, heading, strength
var _timer_s: float = 0.0
var _spray: CPUParticles3D = null
var _smoke: CPUParticles3D = null
var _empty: bool = true


func setup(owner_boat: Boat) -> void:
	boat = owner_boat
	_mesh = ArrayMesh.new()
	_view = MeshInstance3D.new()
	_view.name = "Foam"
	_view.top_level = true
	_view.mesh = _mesh
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.material_override = _foam_material()
	_view.custom_aabb = AABB(Vector3(-4000.0, -20.0, -4000.0), Vector3(8000.0, 40.0, 8000.0))
	add_child(_view)
	_spray = _particles("Spray", 46, 0.75, Color(0.92, 0.96, 1.0, 0.5), 0.22)
	_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_spray.emission_box_extents = Vector3(boat.spec.beam_m * 0.42, 0.05, 0.5)
	_spray.position = Vector3(0.0, 0.1, boat.spec.length_m * 0.24)
	_spray.direction = Vector3(0.0, 0.8, -0.4)
	_spray.spread = 70.0
	_spray.initial_velocity_min = 1.8
	_spray.initial_velocity_max = 4.6
	_spray.gravity = Vector3(0.0, -9.0, 0.0)
	_smoke = _particles("Smoke", 24, 2.6, Color(0.12, 0.12, 0.13, 0.45), 0.7)
	_smoke.position = boat.spec.engine_position + Vector3.UP * 0.5
	_smoke.direction = Vector3.UP
	_smoke.spread = 16.0
	_smoke.initial_velocity_min = 0.9
	_smoke.initial_velocity_max = 1.7
	_smoke.gravity = Vector3(0.4, 0.5, 0.1)


static func _foam_material() -> ShaderMaterial:
	var cached: Variant = VehicleCache.get_value(&"boat_foam_material")
	if cached is ShaderMaterial:
		return cached
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(SHADER_PATH) as Shader
	mat.set_shader_parameter(&"noise_tex", WorldMaterials.get_noise_texture())
	VehicleCache.set_value(&"boat_foam_material", mat)
	return mat


func _particles(node_name: String, amount: int, lifetime: float, color: Color, size: float) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.emitting = false
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.albedo_texture = _puff_texture()
	quad.material = m
	p.mesh = quad
	p.visibility_range_end = VIEW_M
	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0.0, 0.35))
	curve.add_point(Vector2(0.5, 1.0))
	curve.add_point(Vector2(1.0, 0.5 if node_name == "Spray" else 1.6))
	p.scale_amount_curve = curve
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Soft round puff, shared.
static func _puff_texture() -> Texture2D:
	var cached: Variant = VehicleCache.get_value(&"puff_texture")
	if cached is Texture2D:
		return cached
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	VehicleCache.set_value(&"puff_texture", tex)
	return tex


func set_smoke(on: bool) -> void:
	if _smoke != null:
		_smoke.emitting = on


## Strength 0..1 of the foam the boat leaves now (missions: a silent boat leaves only a faint line).
func get_strength() -> float:
	var kmh: float = absf(boat.get_speed_kmh())
	if kmh < MIN_KMH:
		return 0.0
	return clampf(kmh / 45.0, 0.12, 1.0) * (0.35 if boat.silent else 1.0)


func _process(delta: float) -> void:
	if boat == null:
		return
	_timer_s += delta
	if _timer_s < STEP_S:
		return
	_timer_s = 0.0
	var camera: Camera3D = get_viewport().get_camera_3d()
	var near: bool = camera != null and camera.global_position.distance_to(boat.global_position) < VIEW_M
	var strength: float = get_strength() if near else 0.0
	_spray.emitting = near and strength > 0.0 and absf(boat.get_speed_kmh()) > SPRAY_KMH and not boat.silent
	if _spray.emitting:
		_spray.initial_velocity_max = 2.5 + 5.0 * strength
	var stern: Vector3 = boat.to_global(Vector3(0.0, 0.0, -boat.spec.length_m * 0.44))
	if strength > 0.0 or not _trail.is_empty():
		_trail.push_front(Vector4(stern.x, stern.z, boat.global_rotation.y, strength))
		if _trail.size() > POINTS:
			_trail.pop_back()
	if strength == 0.0 and not _trail.is_empty() and _all_quiet():
		_trail.clear()
	_rebuild()


func _all_quiet() -> bool:
	for p: Vector4 in _trail:
		if p.w > 0.0:
			return false
	return true


func _rebuild() -> void:
	if _trail.size() < 3:
		if not _empty:
			_mesh.clear_surfaces()
			_empty = true
		return
	var v: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var c: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	var half: float = boat.spec.beam_m * 0.42
	var spread: float = 0.55 * boat.spec.wake_size + 0.2
	for i: int in _trail.size():
		var p: Vector4 = _trail[i]
		var age: float = float(i) * STEP_S
		var fade: float = clampf(1.0 - float(i) / float(POINTS - 1), 0.0, 1.0)
		var side: Vector3 = Vector3(cos(p.z), 0.0, -sin(p.z))
		var w: float = half + spread * age * 2.2 * lerpf(0.4, 1.0, p.w)
		# Five columns: outer arm, inner, middle, inner, outer arm.
		for k: int in 5:
			var u: float = (float(k) - 2.0) * 0.5
			var x: float = p.x + side.x * u * w
			var z: float = p.y + side.z * u * w
			v.append(Vector3(x, WaterProbe.get_height(x, z) + LIFT_M, z))
			uv.append(Vector2(u, float(i) * 0.35))
			var arm: float = 1.0 if k == 0 or k == 4 else (0.25 if k != 2 else 0.9 * exp(-age * 1.1))
			c.append(Color(1.0, 1.0, 1.0, p.w * fade * arm))
		if i > 0:
			for k: int in 4:
				var a: int = (i - 1) * 5 + k
				var b: int = i * 5 + k
				idx.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = idx
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_view.global_transform = Transform3D.IDENTITY
	_empty = false

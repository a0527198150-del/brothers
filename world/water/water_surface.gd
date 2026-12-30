class_name WaterSurface
extends Node3D
## The sea and the river: a grid of small waves that follows the camera, a flat plane further out, and the wave
## heights for boats and swimmers. The waves are the same sines in GDScript and in shaders/water.gdshader; they grow
## with TimeWeather's storm. Boats: `WaterSurface.get_height(x, z, WaterSurface.now())` gives the world height of the
## surface, `get_normal()` its slope, `is_water()` says where water is at all.

## Direction x, direction z, speed, share of the height (keep in step with the shader's WAVE_1..5).
const WAVES: Array[Vector4] = [Vector4(0.052, 0.021, 0.85, 0.42), Vector4(-0.034, 0.071, 1.05, 0.27), Vector4(0.13, -0.05, 1.45, 0.16),
		Vector4(-0.09, -0.17, 1.75, 0.1), Vector4(0.27, 0.19, 2.4, 0.05)]
## Wave height factor (m): river calm / storm, sea calm / storm.
const RIVER_AMPLITUDE: Vector2 = Vector2(0.1, 0.32)
const SEA_AMPLITUDE: Vector2 = Vector2(0.22, 1.35)
const SEA_BLEND_X: Vector2 = Vector2(190.0, 60.0)
const PATCH_HALF_M: float = 150.0
const PATCH_CELL_M: float = 5.0
const PATCH_FADE_M: float = 45.0
const SHOW_MARGIN_M: float = 160.0
const FAR_CELL_M: float = 550.0
const WATER_SHADER: Shader = preload("res://shaders/water.gdshader")
const UPDATE_S: float = 0.1

static var wave_time: float = 0.0
static var storm: float = 0.0

var _patch: MeshInstance3D
var _far: MeshInstance3D
var _patch_mat: ShaderMaterial
var _far_mat: ShaderMaterial
var _timer: float = 0.0


## World height of the water at (x, z) at wave time [param t] (use now() for "now").
static func get_height(x: float, z: float, t: float) -> float:
	var h: float = 0.0
	for w: Vector4 in WAVES:
		h += w.w * sin(w.x * x + w.y * z + w.z * t)
	return CityPlan.WATER_Y + h * _amplitude(x)


static func _amplitude(x: float) -> float:
	var sea: float = smoothstep(SEA_BLEND_X.x, SEA_BLEND_X.y, x)
	return lerpf(lerpf(RIVER_AMPLITUDE.x, RIVER_AMPLITUDE.y, storm), lerpf(SEA_AMPLITUDE.x, SEA_AMPLITUDE.y, storm), sea)


## The wave clock the shader shows right now.
static func now() -> float:
	return wave_time


## Upward normal of the water at (x, z) now.
static func get_normal(x: float, z: float) -> Vector3:
	var e: float = 0.6
	var h: float = get_height(x, z, wave_time)
	return Vector3(h - get_height(x + e, z, wave_time), e, h - get_height(x, z + e, wave_time)).normalized()


## True where the sea or the river is.
static func is_water(p: Vector3) -> bool:
	return CityFrame.is_water(p.x, p.z)


func _ready() -> void:
	name = "Water"
	_patch_mat = _material(true)
	_far_mat = _material(false)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE * PATCH_HALF_M * 2.0
	plane.subdivide_width = roundi(PATCH_HALF_M * 2.0 / PATCH_CELL_M) - 1
	plane.subdivide_depth = plane.subdivide_width
	_patch = MeshInstance3D.new()
	_patch.name = "Waves"
	_patch.mesh = plane
	_patch.material_override = _patch_mat
	_patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_patch.extra_cull_margin = 4.0
	add_child(_patch)
	_far = MeshInstance3D.new()
	_far.name = "FarWater"
	_far.mesh = _far_mesh()
	_far.material_override = _far_mat
	_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_far)
	_update()


func _material(patch: bool) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = WATER_SHADER
	var s: Rect2 = CityFrame.SEA_RECT
	var r: Rect2 = CityFrame.RIVER_RECT
	m.set_shader_parameter(&"sea_rect", Vector4(s.position.x, s.position.y, s.end.x, s.end.y))
	m.set_shader_parameter(&"river_rect", Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	m.set_shader_parameter(&"is_patch", 1.0 if patch else 0.0)
	m.set_shader_parameter(&"noise_tex", WorldMaterials.get_noise_texture())
	return m


## Sea and river as flat quads (cut so that fog and culling behave).
static func _far_mesh() -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for r: Rect2 in CityFrame.water_rects():
		var nx: int = maxi(1, ceili(r.size.x / FAR_CELL_M))
		var nz: int = maxi(1, ceili(r.size.y / FAR_CELL_M))
		for j: int in nz:
			for i: int in nx:
				var a: Vector2 = r.position + Vector2(r.size.x * float(i) / float(nx), r.size.y * float(j) / float(nz))
				var b: Vector2 = r.position + Vector2(r.size.x * float(i + 1) / float(nx), r.size.y * float(j + 1) / float(nz))
				var base: int = v.size()
				v.append_array(PackedVector3Array([Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), Vector3(a.x, 0.0, b.y)]))
				n.append_array(PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]))
				idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = idx
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _process(delta: float) -> void:
	wave_time += delta
	_patch_mat.set_shader_parameter(&"wave_time", wave_time)
	_far_mat.set_shader_parameter(&"wave_time", wave_time)
	_timer -= delta
	if _timer <= 0.0:
		_timer = UPDATE_S
		_update()


func _update() -> void:
	var tw: Node = get_node_or_null(^"/root/TimeWeather")
	if tw != null and &"storm_amount" in tw:
		storm = float(tw.get(&"storm_amount"))
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye: Vector3 = cam.global_position if cam != null else Vector3(CityPlan.LIBERTY_X, 0.0, 1440.0)
	var cell: float = PATCH_CELL_M * 2.0
	var at: Vector2 = Vector2(snappedf(eye.x, cell), snappedf(eye.z, cell))
	var near: bool = false
	for r: Rect2 in CityFrame.water_rects():
		if r.grow(SHOW_MARGIN_M).has_point(Vector2(eye.x, eye.z)):
			near = true
	# High up (aerial views) the flat plane is enough.
	near = near and eye.y < 120.0
	_patch.visible = near
	_patch.position = Vector3(at.x, CityPlan.WATER_Y, at.y)
	_far.position = Vector3(0.0, CityPlan.WATER_Y, 0.0)
	var area: Vector4 = Vector4(at.x, at.y, PATCH_HALF_M if near else -1.0, PATCH_FADE_M)
	for m: ShaderMaterial in [_patch_mat, _far_mat]:
		m.set_shader_parameter(&"patch_area", area)
		m.set_shader_parameter(&"storm", storm)


## The sky's colour near the horizon, for the reflection (WorldEnvironmentRig sets it).
func set_sky_color(c: Color) -> void:
	for m: ShaderMaterial in [_patch_mat, _far_mat]:
		if m != null:
			m.set_shader_parameter(&"sky_color", c)

class_name TestWater
extends MeshInstance3D
## Visible water of the test basin (same waves as WaterProbe's default).

@export var size_m: float = 420.0
@export var subdivisions: int = 180
var follow: Node3D = null


func _ready() -> void:
	name = "Water"
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(size_m, size_m)
	plane.subdivide_width = subdivisions
	plane.subdivide_depth = subdivisions
	mesh = plane
	custom_aabb = AABB(Vector3(-size_m, -8.0, -size_m), Vector3(size_m * 2.0, 16.0, size_m * 2.0))
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/test_water.gdshader") as Shader
	mat.set_shader_parameter(&"noise_tex", WorldMaterials.get_noise_texture())
	mat.set_shader_parameter(&"level", CityPlan.WATER_Y)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	var mat: ShaderMaterial = material_override as ShaderMaterial
	mat.set_shader_parameter(&"clock", WaterProbe.now())
	mat.set_shader_parameter(&"wave_height", WaterProbe.get_wave_height())
	if follow != null and is_instance_valid(follow):
		global_position = Vector3(follow.global_position.x, CityPlan.WATER_Y, follow.global_position.z)

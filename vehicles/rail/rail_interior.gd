class_name RailInterior
extends RefCounted
## Materials for the insides of the red line (shader rail_interior): the colours of SpecialMaterials.PAINTS with the
## lamps' light built in. Tunnel and halls share theirs; every metro car has its own set, because its lamps flicker
## and daylight comes and goes with the car.

const SHADER: Shader = preload("res://shaders/rail_interior.gdshader")
## Kinds: lamp level, daylight, distance of the light pools.
const KINDS: Dictionary[StringName, Array] = {
	&"tunnel": [0.95, 0.0, 12.0],
	&"hall": [0.8, 0.0, 0.0],
	&"room": [0.66, 0.0, 0.0],
}
const TILES: Dictionary[StringName, float] = {&"brick_tile": 0.075}
const WARM: Color = Color(1.0, 0.9, 0.74)
const COOL: Color = Color(0.94, 0.97, 1.0)


static func make(id: StringName, lamp: float, daylight: float, pools: float = 0.0) -> ShaderMaterial:
	var p: Array = SpecialMaterials.PAINTS[id]
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"albedo_color", p[0])
	m.set_shader_parameter(&"roughness_value", p[1])
	m.set_shader_parameter(&"metallic_value", minf(float(p[2]), 0.4))
	m.set_shader_parameter(&"dirt_tex", SpecialMaterials.get_dirt_texture(float(p[3]) > 0.65))
	m.set_shader_parameter(&"dirt_scale", lerpf(0.1, 0.32, float(p[3])))
	m.set_shader_parameter(&"dirt_amount", clampf(float(p[3]), 0.0, 1.0))
	m.set_shader_parameter(&"lamp_color", COOL if pools == 0.0 else WARM)
	m.set_shader_parameter(&"lamp_level", lamp)
	m.set_shader_parameter(&"daylight", daylight)
	m.set_shader_parameter(&"lamp_step_m", pools)
	m.set_shader_parameter(&"tile_m", float(TILES.get(id, 0.0)))
	return m


static func get_material(id: StringName, kind: StringName) -> Material:
	if not SpecialMaterials.PAINTS.has(id):
		return SpecialMaterials.get_material(id)
	var key: StringName = StringName("rail_in_%s_%s" % [kind, id])
	var cached: Variant = VehicleCache.get_value(key)
	if cached is Material:
		return cached
	var k: Array = KINDS[kind]
	var m: ShaderMaterial = make(id, k[0], k[1], k[2])
	VehicleCache.set_value(key, m)
	return m


## Commits a kit with the materials of [param kind]. Tunnels cast their shadow on both sides (no sun leaks in).
static func commit(kit: SpecialMeshKit, node_name: String, kind: StringName) -> MeshInstance3D:
	var ids: Array[StringName] = []
	var mesh: ArrayMesh = kit.build({}, ids)
	for i: int in ids.size():
		mesh.surface_set_material(i, get_material(ids[i], kind))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

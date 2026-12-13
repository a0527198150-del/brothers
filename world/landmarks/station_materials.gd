class_name StationMaterials
extends RefCounted
## Materials of the station interior (keys "st_*", cached) and a commit helper that gives a WorldMeshBuilder's
## surfaces these materials ("st_*" keys) or the world's (any other key). Walls and floors use two small
## spatial shaders (code below, Compatibility-safe): paint with a dark lower band, peeling patches and stains
## that fade with [method set_wear] (1 = run-down chapter 0, 0 = restored); linoleum tiles with wear.

const KEY_PREFIX: String = "st_"
## Wear of the run-down station (chapter 0) and of a restored one.
const WEAR_RUN_DOWN: float = 1.0
const WEAR_RESTORED: float = 0.12
## Interior floor height above the building origin (top of the entrance steps, PoliceStationBuilder.STEP_TOP).
const FLOOR_Y: float = 0.48

const WALL_SHADER_CODE: String = """
shader_type spatial;
render_mode cull_back;
uniform vec3 paint_color : source_color = vec3(0.6, 0.64, 0.55);
uniform vec3 lower_color : source_color = vec3(0.28, 0.34, 0.3);
uniform vec3 plaster_color : source_color = vec3(0.62, 0.57, 0.5);
uniform vec3 stain_color : source_color = vec3(0.33, 0.3, 0.24);
uniform float wear : hint_range(0.0, 1.0) = 1.0;
uniform float floor_y = 0.48;
uniform float band_height = 1.15;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	float n = texture(noise_tex, UV * 0.23).r;
	float n2 = texture(noise_tex, UV * 0.9 + vec2(0.31, 0.77)).r;
	float h = UV2.y - floor_y;
	vec3 col = h < band_height ? lower_color : paint_color;
	col = mix(col, col * 0.7, step(abs(h - band_height), 0.04));
	float peel = smoothstep(0.7, 0.73, n * 0.85 + n2 * 0.15) * wear;
	col = mix(col, plaster_color, peel);
	float stain = smoothstep(0.55, 0.9, n) * wear * 0.3 + (1.0 - smoothstep(0.0, 0.45, h)) * wear * 0.22;
	col = mix(col, stain_color, clamp(stain, 0.0, 1.0));
	ALBEDO = col * COLOR.rgb;
	ROUGHNESS = 0.88;
}
"""

const FLOOR_SHADER_CODE: String = """
shader_type spatial;
render_mode cull_back;
uniform vec3 tile_a : source_color = vec3(0.42, 0.4, 0.36);
uniform vec3 tile_b : source_color = vec3(0.2, 0.22, 0.22);
uniform vec3 dirt_color : source_color = vec3(0.17, 0.15, 0.12);
uniform float tile_size = 0.5;
uniform float wear : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 cell = floor(UV / tile_size);
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 col = mix(tile_a, tile_b, checker);
	vec2 f = fract(UV / tile_size);
	float grout = step(f.x, 0.02) + step(f.y, 0.02);
	col = mix(col, col * 0.75, clamp(grout, 0.0, 1.0));
	float n = texture(noise_tex, UV * 0.17).r;
	col = mix(col, dirt_color, smoothstep(0.45, 0.85, n) * wear * 0.55);
	ALBEDO = col * COLOR.rgb;
	ROUGHNESS = mix(0.35, 0.8, wear * n);
}
"""

static var _cache: Dictionary = {}
static var _wall_shader: Shader = null
static var _floor_shader: Shader = null


## Material for [param key] ("st_*" keys here, anything else from WorldMaterials).
static func get_material(key: StringName) -> Material:
	if not is_station_key(key):
		return WorldMaterials.get_material(key)
	if _cache.has(key):
		return _cache[key]
	var mat: Material = _create(key)
	_cache[key] = mat
	return mat


static func is_station_key(key: StringName) -> bool:
	return String(key).begins_with(KEY_PREFIX)


## Wear of the painted walls, the floors and the garage concrete (1 = run-down, 0 = like new).
static func set_wear(wear: float) -> void:
	for key: StringName in [&"st_wall", &"st_wall_white", &"st_floor", &"st_floor_office"]:
		var sm: ShaderMaterial = get_material(key) as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter(&"wear", wear)


## Like WorldMeshBuilder.commit_instance(), with station materials for the "st_*" surfaces.
static func commit(mb: WorldMeshBuilder, node_name: String, cast_shadows: bool = true) -> MeshInstance3D:
	var mesh: ArrayMesh = ArrayMesh.new()
	for key: StringName in mb._order:
		var s: WorldMeshBuilder.SurfaceData = mb._surfaces[key]
		if s.i.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s.v
		arrays[Mesh.ARRAY_NORMAL] = s.n
		arrays[Mesh.ARRAY_TEX_UV] = s.uv
		arrays[Mesh.ARRAY_TEX_UV2] = s.uv2
		arrays[Mesh.ARRAY_COLOR] = s.c
		arrays[Mesh.ARRAY_INDEX] = s.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var idx: int = mesh.get_surface_count() - 1
		mesh.surface_set_material(idx, get_material(key))
		mesh.surface_set_name(idx, String(key))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _std(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.vertex_color_use_as_albedo = true
	return m


static func _glow(color: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = _std(color, 0.4)
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m


static func _shader(code: String, is_floor: bool) -> ShaderMaterial:
	if is_floor and _floor_shader == null:
		_floor_shader = Shader.new()
		_floor_shader.code = code
	elif not is_floor and _wall_shader == null:
		_wall_shader = Shader.new()
		_wall_shader.code = code
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _floor_shader if is_floor else _wall_shader
	sm.set_shader_parameter(&"noise_tex", WorldMaterials.get_noise_texture())
	sm.set_shader_parameter(&"wear", WEAR_RUN_DOWN)
	if not is_floor:
		sm.set_shader_parameter(&"floor_y", FLOOR_Y)
	return sm


static func _create(key: StringName) -> Material:
	match key:
		&"st_wall":
			return _shader(WALL_SHADER_CODE, false)
		&"st_wall_white":
			var w: ShaderMaterial = _shader(WALL_SHADER_CODE, false)
			w.set_shader_parameter(&"paint_color", Color(0.66, 0.65, 0.6))
			w.set_shader_parameter(&"lower_color", Color(0.44, 0.43, 0.4))
			return w
		&"st_floor":
			return _shader(FLOOR_SHADER_CODE, true)
		&"st_floor_office":
			var f: ShaderMaterial = _shader(FLOOR_SHADER_CODE, true)
			f.set_shader_parameter(&"tile_a", Color(0.36, 0.3, 0.24))
			f.set_shader_parameter(&"tile_b", Color(0.3, 0.25, 0.2))
			return f
		&"st_concrete":
			var c: StandardMaterial3D = _std(Color(0.46, 0.45, 0.43), 0.92)
			c.albedo_texture = WorldMaterials.get_noise_texture()
			c.uv1_scale = Vector3(0.25, 0.25, 0.25)
			return c
		&"st_ceiling":
			return _std(Color(0.66, 0.65, 0.6), 0.95)
		&"st_wood":
			return _std(Color(0.3, 0.19, 0.11), 0.62)
		&"st_wood_top":
			return _std(Color(0.42, 0.3, 0.19), 0.5)
		&"st_locker":
			return _std(Color(0.3, 0.37, 0.34), 0.5, 0.45)
		&"st_steel":
			return _std(Color(0.42, 0.43, 0.44), 0.45, 0.6)
		&"st_bars":
			return _std(Color(0.1, 0.1, 0.11), 0.5, 0.6)
		&"st_box":
			return _std(Color(0.52, 0.38, 0.23), 0.95)
		&"st_board":
			return _std(Color(0.86, 0.87, 0.85), 0.3)
		&"st_chair":
			return _std(Color(0.14, 0.18, 0.26), 0.7)
		&"st_fabric":
			return _std(Color(0.18, 0.2, 0.22), 0.95)
		&"st_screen_off":
			return _std(Color(0.025, 0.03, 0.035), 0.2, 0.1)
		&"st_screen_on":
			return _glow(Color(0.04, 0.06, 0.07), Color(0.16, 0.27, 0.3), 1.0)
		&"st_tube":
			return _glow(Color(0.9, 0.92, 0.9), Color(0.92, 0.95, 1.0), 2.2)
		&"st_tube_dead", &"st_tube_slot":
			return _std(Color(0.45, 0.46, 0.46), 0.4)
		&"st_radio":
			return _std(Color(0.17, 0.19, 0.16), 0.5, 0.35)
		&"st_led":
			return _glow(Color(0.1, 0.4, 0.15), Color(0.2, 1.0, 0.35), 2.0)
		&"st_led_red":
			return _glow(Color(0.4, 0.08, 0.06), Color(1.0, 0.2, 0.12), 1.8)
		&"st_rubber":
			return _std(Color(0.05, 0.05, 0.05), 0.9)
		&"st_paper":
			return _std(Color(0.8, 0.78, 0.7), 0.9)
		&"st_flag_blue":
			return _std(Color(0.12, 0.2, 0.42), 0.9)
		&"st_yellow":
			return _std(Color(0.75, 0.6, 0.12), 0.7)
	push_warning("StationMaterials: unknown key %s" % key)
	return _std(Color(0.5, 0.5, 0.5), 0.8)

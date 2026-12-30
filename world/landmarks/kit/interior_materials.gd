class_name InteriorMaterials
extends RefCounted
## Materials of landmark interiors: keys "in_*". [method create] makes the material of a key (also reached
## through WorldMaterials.get_material(), which shares one always-lit copy per key); an instance of this class
## is the set of ONE landmark: its own copies, whose light zones (rooms) LandmarkLights sets. "in_solid",
## "in_gloss", "in_metal", "in_wood", "in_fabric" are white: tint them per box with the colour argument, so a room
## full of furniture is a few draw calls.

const PREFIX: String = "in_"
const MAX_ZONES: int = 32
const SHADER: Shader = preload("res://shaders/interior.gdshader")
const GLASS_SHADER: Shader = preload("res://shaders/interior_glass.gdshader")
const CONTACT_SHADER: Shader = preload("res://shaders/interior_contact.gdshader")
const KEY_GLASS: StringName = &"in_glass"
const KEY_GLASS_CLEAR: StringName = &"in_glass_clear"
const KEY_CONTACT: StringName = &"in_contact"
## Light of a zone nobody set (previews, the shared copies): a lit room with some daylight.
const DEFAULT_ZONE: Vector4 = Vector4(0.62, 0.6, 0.55, 0.25)

const P_PLAIN: int = 0
const P_TILES: int = 1
const P_PLANKS: int = 2
const P_BRICKS: int = 3
const P_CORRUGATED: int = 4
const P_CARPET: int = 5
const P_TERRAZZO: int = 6
const P_DADO: int = 7
const P_WALLPAPER: int = 8
const P_CONCRETE: int = 9
const P_RIBS: int = 10
const P_CEILING_GRID: int = 11
const P_WOOD_PANEL: int = 12
const P_STRANDS: int = 13
const P_GRATING: int = 14
const P_ROOF: int = 15

## key -> [pattern, colour a, colour b, colour c, size (m), roughness, metallic, wear, lamp glow, self glow, sky glow].
const DEFS: Dictionary = {
	# Walls.
	&"in_plaster_white": [P_PLAIN, Color(0.8, 0.79, 0.75), Color.WHITE, Color.WHITE, 1.0, 0.9, 0.0, 0.15],
	&"in_plaster_cream": [P_PLAIN, Color(0.76, 0.69, 0.55), Color.WHITE, Color.WHITE, 1.0, 0.9, 0.0, 0.25],
	&"in_plaster_grey": [P_PLAIN, Color(0.55, 0.56, 0.56), Color.WHITE, Color.WHITE, 1.0, 0.9, 0.0, 0.3],
	&"in_plaster_blue": [P_PLAIN, Color(0.5, 0.6, 0.68), Color.WHITE, Color.WHITE, 1.0, 0.9, 0.0, 0.2],
	&"in_plaster_old": [P_PLAIN, Color(0.62, 0.57, 0.47), Color.WHITE, Color.WHITE, 1.0, 0.95, 0.0, 0.95],
	&"in_wall_dado_green": [P_DADO, Color(0.68, 0.71, 0.61), Color(0.27, 0.37, 0.31), Color(0.17, 0.2, 0.17), 1.15, 0.85, 0.0, 0.3],
	&"in_wall_dado_blue": [P_DADO, Color(0.77, 0.77, 0.72), Color(0.2, 0.33, 0.47), Color(0.13, 0.2, 0.3), 1.2, 0.8, 0.0, 0.2],
	&"in_wall_dado_brown": [P_DADO, Color(0.72, 0.65, 0.52), Color(0.32, 0.2, 0.12), Color(0.2, 0.12, 0.07), 1.0, 0.85, 0.0, 0.35],
	&"in_wallpaper_warm": [P_WALLPAPER, Color(0.66, 0.55, 0.4), Color(0.56, 0.43, 0.3), Color(0.3, 0.19, 0.11), 0.24, 0.92, 0.0, 0.3],
	&"in_wallpaper_green": [P_WALLPAPER, Color(0.5, 0.55, 0.43), Color(0.41, 0.47, 0.36), Color(0.3, 0.2, 0.12), 0.2, 0.92, 0.0, 0.35],
	&"in_wallpaper_blue": [P_WALLPAPER, Color(0.46, 0.53, 0.62), Color(0.38, 0.45, 0.55), Color(0.75, 0.73, 0.68), 0.3, 0.92, 0.0, 0.15],
	&"in_brick": [P_BRICKS, Color(0.42, 0.19, 0.13), Color(0.31, 0.14, 0.1), Color(0.46, 0.43, 0.39), 0.08, 0.92, 0.0, 0.4],
	&"in_brick_white": [P_BRICKS, Color(0.72, 0.71, 0.67), Color(0.66, 0.65, 0.61), Color(0.55, 0.54, 0.5), 0.08, 0.88, 0.0, 0.45],
	&"in_block": [P_BRICKS, Color(0.52, 0.52, 0.5), Color(0.46, 0.46, 0.44), Color(0.36, 0.36, 0.34), 0.2, 0.95, 0.0, 0.4],
	&"in_block_painted": [P_BRICKS, Color(0.6, 0.63, 0.57), Color(0.57, 0.6, 0.54), Color(0.45, 0.48, 0.42), 0.2, 0.8, 0.0, 0.35],
	&"in_concrete": [P_CONCRETE, Color(0.5, 0.49, 0.47), Color(0.4, 0.395, 0.38), Color(0.24, 0.235, 0.22), 1.0, 0.93, 0.0, 0.4],
	&"in_concrete_dark": [P_CONCRETE, Color(0.33, 0.33, 0.32), Color(0.25, 0.25, 0.245), Color(0.14, 0.14, 0.14), 1.0, 0.95, 0.0, 0.6],
	&"in_wood_panel": [P_WOOD_PANEL, Color(0.48, 0.31, 0.17), Color(0.36, 0.22, 0.12), Color(0.15, 0.09, 0.05), 0.6, 0.55, 0.0, 0.12],
	&"in_wood_panel_dark": [P_WOOD_PANEL, Color(0.27, 0.15, 0.08), Color(0.19, 0.1, 0.055), Color(0.07, 0.04, 0.02), 0.7, 0.45, 0.0, 0.1],
	&"in_tile_white": [P_TILES, Color(0.8, 0.81, 0.79), Color(0.77, 0.785, 0.765), Color(0.5, 0.5, 0.48), 0.15, 0.3, 0.0, 0.2],
	&"in_tile_green": [P_TILES, Color(0.42, 0.56, 0.48), Color(0.39, 0.53, 0.45), Color(0.66, 0.66, 0.62), 0.15, 0.3, 0.0, 0.25],
	&"in_marble_wall": [P_TERRAZZO, Color(0.74, 0.7, 0.62), Color(0.68, 0.63, 0.55), Color(0.55, 0.49, 0.41), 1.2, 0.25, 0.0, 0.05],
	# Floors.
	&"in_floor_tile": [P_TILES, Color(0.52, 0.5, 0.45), Color(0.47, 0.45, 0.41), Color(0.27, 0.26, 0.24), 0.33, 0.45, 0.0, 0.4],
	&"in_floor_checker": [P_TILES, Color(0.68, 0.66, 0.6), Color(0.14, 0.14, 0.14), Color(0.35, 0.34, 0.31), 0.4, 0.35, 0.0, 0.3],
	&"in_floor_red_tile": [P_TILES, Color(0.42, 0.2, 0.13), Color(0.37, 0.17, 0.11), Color(0.5, 0.46, 0.4), 0.2, 0.55, 0.0, 0.4],
	&"in_floor_lino": [P_TERRAZZO, Color(0.46, 0.45, 0.4), Color(0.38, 0.37, 0.33), Color(0.6, 0.58, 0.52), 1.0, 0.45, 0.0, 0.4],
	&"in_floor_lino_green": [P_TERRAZZO, Color(0.3, 0.38, 0.33), Color(0.24, 0.31, 0.27), Color(0.45, 0.5, 0.44), 1.0, 0.45, 0.0, 0.4],
	&"in_floor_wood": [P_PLANKS, Color(0.4, 0.26, 0.15), Color(0.29, 0.18, 0.1), Color(0.09, 0.055, 0.03), 0.12, 0.5, 0.0, 0.3],
	&"in_floor_wood_old": [P_PLANKS, Color(0.36, 0.28, 0.2), Color(0.25, 0.19, 0.13), Color(0.08, 0.06, 0.04), 0.16, 0.8, 0.0, 0.85],
	&"in_floor_sport": [P_PLANKS, Color(0.66, 0.46, 0.25), Color(0.57, 0.38, 0.2), Color(0.3, 0.18, 0.08), 0.08, 0.3, 0.0, 0.12],
	&"in_floor_concrete": [P_CONCRETE, Color(0.42, 0.41, 0.395), Color(0.33, 0.325, 0.31), Color(0.19, 0.185, 0.175), 0.6, 0.85, 0.0, 0.75],
	&"in_floor_marble": [P_TILES, Color(0.72, 0.68, 0.6), Color(0.5, 0.44, 0.36), Color(0.36, 0.31, 0.26), 0.8, 0.15, 0.0, 0.08],
	&"in_carpet_red": [P_CARPET, Color(0.36, 0.07, 0.07), Color(0.27, 0.05, 0.05), Color.WHITE, 1.0, 1.0, 0.0, 0.15],
	&"in_carpet_blue": [P_CARPET, Color(0.13, 0.19, 0.3), Color(0.09, 0.14, 0.23), Color.WHITE, 1.0, 1.0, 0.0, 0.2],
	&"in_carpet_grey": [P_CARPET, Color(0.31, 0.32, 0.33), Color(0.23, 0.24, 0.25), Color.WHITE, 1.0, 1.0, 0.0, 0.25],
	&"in_grass": [P_CARPET, Color(0.2, 0.27, 0.1), Color(0.12, 0.17, 0.065), Color.WHITE, 1.0, 1.0, 0.0, 0.55],
	&"in_earth": [P_CONCRETE, Color(0.3, 0.23, 0.16), Color(0.21, 0.16, 0.11), Color(0.12, 0.09, 0.06), 0.0, 1.0, 0.0, 0.6],
	# Ceilings and roofs from inside.
	&"in_ceiling": [P_PLAIN, Color(0.76, 0.75, 0.71), Color.WHITE, Color.WHITE, 1.0, 0.95, 0.0, 0.2],
	&"in_ceiling_old": [P_PLAIN, Color(0.6, 0.57, 0.5), Color.WHITE, Color.WHITE, 1.0, 0.95, 0.0, 0.95],
	&"in_ceiling_tile": [P_CEILING_GRID, Color(0.8, 0.8, 0.77), Color(0.6, 0.52, 0.38), Color(0.45, 0.45, 0.43), 0.6, 0.95, 0.0, 0.5],
	&"in_corrugated": [P_CORRUGATED, Color(0.5, 0.52, 0.53), Color.WHITE, Color.WHITE, 0.16, 0.5, 0.3, 0.6],
	&"in_shutter": [P_RIBS, Color(0.58, 0.59, 0.6), Color.WHITE, Color.WHITE, 0.11, 0.5, 0.3, 0.5],
	&"in_grating": [P_GRATING, Color(0.4, 0.41, 0.42), Color(0.04, 0.04, 0.045), Color.WHITE, 0.05, 0.6, 0.3, 0.3],
	&"in_roof": [P_ROOF, Color(0.27, 0.275, 0.285), Color(0.215, 0.22, 0.23), Color(0.1, 0.1, 0.105), 1.0, 0.95, 0.0, 0.3],
	# Furniture: white, tinted by the box colour.
	&"in_solid": [P_PLAIN, Color.WHITE, Color.WHITE, Color.WHITE, 1.0, 0.75, 0.0, 0.12],
	&"in_gloss": [P_PLAIN, Color.WHITE, Color.WHITE, Color.WHITE, 1.0, 0.25, 0.05, 0.05],
	&"in_mirror": [P_PLAIN, Color(0.2, 0.225, 0.235), Color.WHITE, Color.WHITE, 1.0, 0.08, 0.25, 0.0, 0.18],
	&"in_metal": [P_PLAIN, Color.WHITE, Color.WHITE, Color.WHITE, 1.0, 0.42, 0.35, 0.3],
	&"in_rust": [P_PLAIN, Color.WHITE, Color.WHITE, Color.WHITE, 1.0, 0.85, 0.15, 1.0],
	&"in_wood": [P_WOOD_PANEL, Color.WHITE, Color(0.72, 0.66, 0.6), Color(0.6, 0.55, 0.5), 3.0, 0.5, 0.0, 0.15],
	&"in_crate": [P_WOOD_PANEL, Color(0.62, 0.46, 0.28), Color(0.47, 0.33, 0.19), Color(0.14, 0.09, 0.05), 0.125, 0.9, 0.0, 0.45],
	&"in_board": [P_STRANDS, Color(0.66, 0.5, 0.31), Color(0.52, 0.37, 0.21), Color(0.38, 0.26, 0.14), 1.0, 0.9, 0.0, 0.3],
	&"in_fabric": [P_CARPET, Color.WHITE, Color(0.78, 0.78, 0.78), Color.WHITE, 1.0, 1.0, 0.0, 0.1],
	&"in_lamp": [P_PLAIN, Color(0.9, 0.9, 0.86), Color.WHITE, Color.WHITE, 1.0, 0.4, 0.0, 0.0, 2.6, 0.0],
	&"in_glow": [P_PLAIN, Color.WHITE, Color.WHITE, Color.WHITE, 1.0, 0.4, 0.0, 0.0, 0.0, 1.4],
	&"in_sky": [P_PLAIN, Color(0.1, 0.12, 0.14), Color.WHITE, Color.WHITE, 1.0, 0.3, 0.0, 0.0, 0.0, 0.0, 1.0],
}

static var _shared_noise: Texture2D = null

var _materials: Dictionary[StringName, ShaderMaterial] = {}
var _zones: PackedVector4Array = PackedVector4Array()


func _init() -> void:
	_zones.resize(MAX_ZONES)
	_zones.fill(DEFAULT_ZONE)


static func is_interior_key(key: StringName) -> bool:
	return String(key).begins_with(PREFIX)


## New material for [param key] (every zone lit). Unknown keys give a plain grey and a warning.
static func create(key: StringName) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	var zones: PackedVector4Array = PackedVector4Array()
	zones.resize(MAX_ZONES)
	zones.fill(DEFAULT_ZONE)
	match key:
		KEY_CONTACT:
			m.shader = CONTACT_SHADER
			m.render_priority = -1
			return m
		KEY_GLASS, KEY_GLASS_CLEAR:
			m.shader = GLASS_SHADER
			m.set_shader_parameter(&"zone_light", zones)
			m.set_shader_parameter(&"noise_tex", WorldMaterials.get_noise_texture())
			if key == KEY_GLASS_CLEAR:
				m.set_shader_parameter(&"near_alpha", 0.1)
				m.set_shader_parameter(&"dirt", 0.05)
				m.set_shader_parameter(&"near_m", 60.0)
				m.set_shader_parameter(&"far_m", 90.0)
			return m
	m.shader = SHADER
	var def: Array = DEFS.get(key, [])
	if def.is_empty():
		push_warning("InteriorMaterials: unknown key %s" % key)
		def = DEFS[&"in_solid"]
	m.set_shader_parameter(&"pattern", int(def[0]))
	m.set_shader_parameter(&"color_a", def[1] as Color)
	m.set_shader_parameter(&"color_b", def[2] as Color)
	m.set_shader_parameter(&"color_c", def[3] as Color)
	m.set_shader_parameter(&"pattern_size", float(def[4]))
	m.set_shader_parameter(&"roughness_base", float(def[5]))
	m.set_shader_parameter(&"metallic_base", float(def[6]))
	m.set_shader_parameter(&"wear", float(def[7]))
	m.set_shader_parameter(&"lamp_glow", float(def[8]) if def.size() > 8 else 0.0)
	m.set_shader_parameter(&"self_glow", float(def[9]) if def.size() > 9 else 0.0)
	m.set_shader_parameter(&"sky_glow", float(def[10]) if def.size() > 10 else 0.0)
	m.set_shader_parameter(&"noise_tex", WorldMaterials.get_noise_texture())
	m.set_shader_parameter(&"zone_light", zones)
	return m


## This landmark's material for [param key] ("in_*": its own copy, others: the shared world material).
func get_material(key: StringName) -> Material:
	if not is_interior_key(key):
		return WorldMaterials.get_material(key)
	if _materials.has(key):
		return _materials[key]
	var m: ShaderMaterial = create(key)
	if key != KEY_CONTACT:
		m.set_shader_parameter(&"zone_light", _zones)
	_materials[key] = m
	return m


## Light of every zone (index = zone): rgb = lamps, w = daylight share. Applies to all of the landmark's materials.
func set_zones(zones: PackedVector4Array) -> void:
	for k: int in mini(zones.size(), MAX_ZONES):
		_zones[k] = zones[k]
	for key: StringName in _materials.keys():
		if key != KEY_CONTACT:
			_materials[key].set_shader_parameter(&"zone_light", _zones)


## Changes a uniform of one key (e.g. wear after a clean-up).
func set_parameter(key: StringName, parameter: StringName, value: Variant) -> void:
	var m: ShaderMaterial = get_material(key) as ShaderMaterial
	if m != null:
		m.set_shader_parameter(parameter, value)


## Puts this set's materials on a mesh instance whose surfaces are named by key.
func apply_to(mi: MeshInstance3D) -> void:
	var mesh: ArrayMesh = mi.mesh as ArrayMesh
	if mesh == null:
		return
	for s: int in mesh.get_surface_count():
		mi.set_surface_override_material(s, get_material(StringName(mesh.surface_get_name(s))))

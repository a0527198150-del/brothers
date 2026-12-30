class_name SpecialMaterials
extends RefCounted
## Materials of boats, trains and aircraft, shared and cached (freed with the tree through VehicleCache). Painted
## metal gets a soft procedural dirt / wear map so big plain surfaces don't look like plastic. Works in both
## graphics levels (StandardMaterial3D and the small world_glow shader only).

const DIRT_SIZE: int = 256
const CACHE_PREFIX: String = "special_mat_"

## id -> [colour, roughness, metallic, wear 0..1]
const PAINTS: Dictionary[StringName, Array] = {
	&"hull_white": [Color(0.86, 0.87, 0.87), 0.35, 0.05, 0.35],
	&"hull_police": [Color(0.05, 0.09, 0.2), 0.32, 0.15, 0.3],
	&"hull_black": [Color(0.018, 0.02, 0.024), 0.24, 0.2, 0.25],
	&"hull_grey": [Color(0.33, 0.35, 0.37), 0.55, 0.15, 0.7],
	&"hull_blue_old": [Color(0.13, 0.27, 0.4), 0.6, 0.05, 0.85],
	&"hull_green_old": [Color(0.14, 0.3, 0.22), 0.6, 0.05, 0.85],
	&"hull_red_ship": [Color(0.38, 0.09, 0.06), 0.65, 0.1, 0.85],
	&"hull_ship_dark": [Color(0.09, 0.12, 0.17), 0.6, 0.15, 0.75],
	&"antifoul": [Color(0.32, 0.07, 0.05), 0.75, 0.0, 0.7],
	&"antifoul_dark": [Color(0.05, 0.055, 0.07), 0.7, 0.0, 0.6],
	&"stripe_blue": [Color(0.08, 0.22, 0.6), 0.35, 0.1, 0.2],
	&"stripe_red": [Color(0.62, 0.07, 0.06), 0.35, 0.1, 0.2],
	&"stripe_silver": [Color(0.72, 0.74, 0.77), 0.3, 0.55, 0.2],
	&"cabin_white": [Color(0.82, 0.83, 0.82), 0.42, 0.05, 0.4],
	&"cabin_cream": [Color(0.74, 0.7, 0.6), 0.5, 0.0, 0.6],
	&"deck_grey": [Color(0.4, 0.42, 0.44), 0.88, 0.0, 0.7],
	&"deck_green": [Color(0.09, 0.19, 0.14), 0.9, 0.0, 0.8],
	&"deck_teak": [Color(0.44, 0.3, 0.17), 0.65, 0.0, 0.6],
	&"wood_dark": [Color(0.2, 0.12, 0.07), 0.5, 0.0, 0.5],
	&"rubber_grey": [Color(0.24, 0.25, 0.26), 0.8, 0.0, 0.5],
	&"rubber_black": [Color(0.03, 0.03, 0.032), 0.85, 0.0, 0.4],
	&"steel": [Color(0.55, 0.57, 0.59), 0.35, 0.8, 0.3],
	&"steel_dark": [Color(0.1, 0.105, 0.11), 0.5, 0.6, 0.5],
	&"chrome": [Color(0.75, 0.76, 0.78), 0.15, 1.0, 0.0],
	&"net_green": [Color(0.09, 0.2, 0.16), 0.95, 0.0, 0.6],
	&"canvas": [Color(0.5, 0.48, 0.42), 0.95, 0.0, 0.6],
	&"orange_life": [Color(0.85, 0.27, 0.05), 0.7, 0.0, 0.2],
	&"white_life": [Color(0.9, 0.9, 0.88), 0.7, 0.0, 0.2],
	&"rope": [Color(0.62, 0.55, 0.4), 0.95, 0.0, 0.3],
	&"sand": [Color(0.5, 0.42, 0.28), 1.0, 0.0, 0.8],
	&"seat_blue": [Color(0.1, 0.16, 0.32), 0.75, 0.0, 0.4],
	&"seat_beige": [Color(0.66, 0.58, 0.46), 0.65, 0.0, 0.3],
	&"loco_red": [Color(0.42, 0.075, 0.05), 0.5, 0.15, 0.75],
	&"loco_cream": [Color(0.7, 0.62, 0.42), 0.5, 0.05, 0.7],
	&"box_brown": [Color(0.3, 0.13, 0.08), 0.75, 0.1, 0.95],
	&"box_green": [Color(0.12, 0.22, 0.16), 0.75, 0.1, 0.95],
	&"box_yellow": [Color(0.55, 0.4, 0.1), 0.75, 0.1, 0.95],
	&"box_grey": [Color(0.3, 0.31, 0.32), 0.75, 0.15, 0.95],
	&"tank_black": [Color(0.035, 0.036, 0.04), 0.5, 0.3, 0.8],
	&"tank_white": [Color(0.62, 0.62, 0.6), 0.55, 0.15, 0.95],
	&"gondola": [Color(0.17, 0.17, 0.18), 0.8, 0.2, 1.0],
	&"coal": [Color(0.022, 0.022, 0.024), 0.95, 0.0, 0.5],
	&"roof_grass": [Color(0.075, 0.115, 0.03), 1.0, 0.0, 0.7],
	&"gravel": [Color(0.3, 0.28, 0.26), 1.0, 0.0, 0.6],
	&"wagon_deck": [Color(0.23, 0.17, 0.11), 0.95, 0.0, 0.9],
	&"wagon_roof": [Color(0.26, 0.25, 0.24), 0.8, 0.3, 0.95],
	&"bogie": [Color(0.06, 0.055, 0.05), 0.75, 0.35, 0.9],
	&"wheel_rim": [Color(0.5, 0.48, 0.45), 0.3, 0.85, 0.3],
	&"metro_red": [Color(0.56, 0.05, 0.045), 0.3, 0.3, 0.35],
	&"metro_silver": [Color(0.62, 0.64, 0.66), 0.28, 0.75, 0.35],
	&"metro_wall": [Color(0.77, 0.77, 0.73), 0.45, 0.0, 0.35],
	&"metro_floor": [Color(0.17, 0.18, 0.2), 0.7, 0.0, 0.6],
	&"metro_seat": [Color(0.72, 0.31, 0.07), 0.45, 0.0, 0.3],
	&"pole_steel": [Color(0.75, 0.77, 0.79), 0.2, 0.9, 0.0],
	&"concrete": [Color(0.44, 0.43, 0.41), 0.92, 0.0, 0.6],
	&"concrete_dark": [Color(0.19, 0.19, 0.19), 0.95, 0.0, 1.0],
	&"cable": [Color(0.025, 0.025, 0.027), 0.8, 0.0, 0.2],
	&"heli_navy": [Color(0.035, 0.065, 0.16), 0.28, 0.2, 0.2],
	&"heli_white": [Color(0.85, 0.86, 0.87), 0.28, 0.05, 0.25],
	&"heli_black": [Color(0.014, 0.015, 0.018), 0.16, 0.3, 0.1],
	&"heli_gold": [Color(0.62, 0.45, 0.16), 0.3, 0.75, 0.1],
	&"blade": [Color(0.05, 0.052, 0.055), 0.6, 0.1, 0.2],
	&"plane_white": [Color(0.82, 0.82, 0.8), 0.35, 0.05, 0.5],
	&"plane_yellow": [Color(0.78, 0.55, 0.07), 0.4, 0.05, 0.5],
	&"plane_blue": [Color(0.1, 0.2, 0.42), 0.35, 0.05, 0.4],
	&"plane_dark": [Color(0.11, 0.12, 0.13), 0.45, 0.1, 0.4],
	&"drone_shell": [Color(0.12, 0.13, 0.15), 0.4, 0.2, 0.1],
	&"paint_white": [Color(0.8, 0.8, 0.78), 0.85, 0.0, 0.9],
	&"paint_yellow": [Color(0.78, 0.6, 0.12), 0.85, 0.0, 0.8],
	&"warn_red": [Color(0.66, 0.06, 0.05), 0.6, 0.0, 0.5],
	&"warn_white": [Color(0.85, 0.85, 0.83), 0.6, 0.0, 0.5],
	&"brick_tile": [Color(0.66, 0.65, 0.6), 0.3, 0.0, 0.5],
	&"steel_green": [Color(0.1, 0.23, 0.15), 0.6, 0.3, 0.5],
	&"wood_plank": [Color(0.32, 0.26, 0.19), 0.95, 0.0, 0.9],
}

## Emissive lamps: id -> [albedo, glow colour, day energy, night energy].
const LAMPS: Dictionary[StringName, Array] = {
	&"nav_red": [Color(0.4, 0.02, 0.02), Color(1.0, 0.06, 0.04), 0.4, 5.0],
	&"nav_green": [Color(0.02, 0.35, 0.1), Color(0.1, 1.0, 0.35), 0.4, 5.0],
	&"nav_white": [Color(0.8, 0.8, 0.78), Color(1.0, 0.97, 0.88), 0.4, 5.0],
	&"lamp_warm": [Color(0.8, 0.75, 0.6), Color(1.0, 0.85, 0.58), 0.2, 3.5],
	&"window_warm": [Color(0.05, 0.05, 0.055), Color(1.0, 0.82, 0.52), 0.0, 1.5],
	&"head_lamp": [Color(0.85, 0.85, 0.82), Color(1.0, 0.95, 0.82), 1.0, 7.0],
	&"tail_lamp": [Color(0.4, 0.02, 0.02), Color(1.0, 0.05, 0.03), 0.5, 3.5],
	&"strip_light": [Color(0.9, 0.92, 0.95), Color(0.93, 0.97, 1.0), 1.3, 1.6],
	&"screen": [Color(0.02, 0.05, 0.06), Color(0.3, 0.95, 0.8), 0.7, 1.2],
}


## Shared material [param id]. Glass: &"glass" (dark, shiny), &"glass_clear" (see-through).
static func get_material(id: StringName) -> Material:
	var key: StringName = StringName(CACHE_PREFIX + String(id))
	var cached: Variant = VehicleCache.get_value(key)
	if cached is Material:
		return cached
	var mat: Material = _create(id)
	VehicleCache.set_value(key, mat)
	return mat


## Id -> Material map for VehicleMeshKit.build().
static func get_materials(ids: Array[StringName]) -> Dictionary[StringName, Material]:
	var out: Dictionary[StringName, Material] = {}
	for id: StringName in ids:
		out[id] = get_material(id)
	return out


## Commits [param kit] into a MeshInstance3D with the shared materials.
static func commit(kit: SpecialMeshKit, node_name: String, shadows: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = commit_mesh(kit)
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func commit_mesh(kit: SpecialMeshKit) -> ArrayMesh:
	var ids: Array[StringName] = []
	var mesh: ArrayMesh = kit.build({}, ids)
	for i: int in ids.size():
		mesh.surface_set_material(i, get_material(ids[i]))
	return mesh


## Soft blotches multiplied into the paint (salt, soot, rust runs); [param heavy] = old wagons and work boats.
static func get_dirt_texture(heavy: bool = false) -> Texture2D:
	var key: StringName = &"special_dirt_heavy" if heavy else &"special_dirt_light"
	var cached: Variant = VehicleCache.get_value(key)
	if cached is Texture2D:
		return cached
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.016
	noise.fractal_octaves = 6
	noise.fractal_gain = 0.62
	noise.seed = 71
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color(0.78, 0.745, 0.7) if heavy else Color(0.86, 0.85, 0.83))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	ramp.set_offset(0, 0.18)
	ramp.set_offset(1, 0.7)
	var tex: NoiseTexture2D = NoiseTexture2D.new()
	tex.width = DIRT_SIZE
	tex.height = DIRT_SIZE
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.color_ramp = ramp
	tex.noise = noise
	VehicleCache.set_value(key, tex)
	return tex


static func _create(id: StringName) -> Material:
	if LAMPS.has(id):
		var l: Array = LAMPS[id]
		return WorldMaterials.make_glow(l[0], l[1], l[2], l[3])
	var m: StandardMaterial3D = StandardMaterial3D.new()
	match id:
		&"glass":
			m.albedo_color = Color(0.035, 0.05, 0.06)
			m.roughness = 0.06
			m.metallic = 0.4
			return m
		&"glass_clear":
			m.albedo_color = Color(0.45, 0.58, 0.62, 0.22)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.05
			m.metallic = 0.3
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			return m
		&"rotor_blur":
			m.albedo_color = Color(0.06, 0.065, 0.07, 0.1)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			return m
	if not PAINTS.has(id):
		push_warning("SpecialMaterials: unknown material %s" % id)
		m.albedo_color = Color(0.5, 0.5, 0.5)
		return m
	var p: Array = PAINTS[id]
	m.albedo_color = p[0]
	m.roughness = p[1]
	m.metallic = p[2]
	var wear: float = p[3]
	if wear > 0.0:
		# Triplanar in object space: no UV work on lofts, and the pattern moves with the vehicle.
		m.albedo_texture = get_dirt_texture(wear > 0.65)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * lerpf(0.1, 0.32, wear)
		m.albedo_color = m.albedo_color.lightened(wear * 0.12)
	return m

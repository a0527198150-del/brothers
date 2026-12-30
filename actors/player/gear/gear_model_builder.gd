class_name GearModelBuilder
extends RefCounted
## Procedural models of weapons and gear, one mesh (one draw call) each, cached. Own frame: the grip is at the
## origin, the barrel points to -Z, up is +Y. Real models may replace them later: only get_mesh() and
## get_muzzle() are used from outside.

const STEEL: Color = Color(0.17, 0.175, 0.19)
const DARK: Color = Color(0.075, 0.078, 0.085)
const POLYMER: Color = Color(0.105, 0.108, 0.115)
const WOOD: Color = Color(0.33, 0.2, 0.11)
const YELLOW: Color = Color(0.86, 0.68, 0.1)
const ORANGE: Color = Color(0.85, 0.36, 0.08)
const SILVER: Color = Color(0.62, 0.64, 0.67)
const GLASS: Color = Color(0.2, 0.34, 0.46)
const RED: Color = Color(0.7, 0.1, 0.09)
const GREEN: Color = Color(0.24, 0.3, 0.2)
const WHITE: Color = Color(0.86, 0.87, 0.88)
const NAVY: Color = Color(0.06, 0.09, 0.17)
const CYLINDER_SEGMENTS: int = 12

## Muzzle point in the model's frame.
const MUZZLES: Dictionary[StringName, Vector3] = {
	&"pistol": Vector3(0.0, 0.074, -0.165),
	&"pistol_light": Vector3(0.0, 0.074, -0.165),
	&"pistol_dot": Vector3(0.0, 0.074, -0.165),
	&"pistol_full": Vector3(0.0, 0.074, -0.165),
	&"taser": Vector3(0.0, 0.07, -0.15),
	&"spray": Vector3(0.0, 0.07, -0.03),
	&"shotgun": Vector3(0.0, 0.085, -0.68),
	&"rubber_rifle": Vector3(0.0, 0.085, -0.6),
	&"rifle": Vector3(0.0, 0.085, -0.58),
}

static var _meshes: Dictionary = {}
static var _material: StandardMaterial3D = null
static var _glass_material: StandardMaterial3D = null


## The mesh of [param model_id] (null for unknown ids).
static func get_mesh(model_id: StringName) -> ArrayMesh:
	if _meshes.has(model_id):
		return _meshes[model_id] as ArrayMesh
	var mesh: ArrayMesh = _build(model_id)
	_meshes[model_id] = mesh
	return mesh


static func get_muzzle(model_id: StringName) -> Vector3:
	return MUZZLES.get(model_id, Vector3(0.0, 0.05, -0.12))


static func get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.48
		_material.metallic = 0.25
		_material.metallic_specular = 0.5
	return _material


static func _glass() -> StandardMaterial3D:
	if _glass_material == null:
		_glass_material = StandardMaterial3D.new()
		_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_material.albedo_color = Color(0.72, 0.82, 0.9, 0.22)
		_glass_material.roughness = 0.12
		_glass_material.metallic_specular = 0.8
		_glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass_material


static func _build(model_id: StringName) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match model_id:
		&"pistol", &"pistol_light", &"pistol_dot", &"pistol_full":
			_pistol(st, model_id == &"pistol_light" or model_id == &"pistol_full",
					model_id == &"pistol_dot" or model_id == &"pistol_full")
		&"taser":
			_box(st, Vector3(0.0, 0.07, -0.05), Vector3(0.04, 0.05, 0.17), YELLOW)
			_box(st, Vector3(0.0, 0.07, -0.142), Vector3(0.044, 0.054, 0.03), DARK)
			_box(st, Vector3(0.0, 0.1, -0.04), Vector3(0.018, 0.012, 0.09), DARK)
			_box(st, Vector3(0.0, 0.0, 0.012), Vector3(0.034, 0.11, 0.048), DARK, Vector3(-14.0, 0.0, 0.0))
			_guard(st, DARK)
		&"spray":
			_cylinder(st, Vector3(0.0, -0.05, 0.0), Vector3(0.0, 0.055, 0.0), 0.019, 0.019, DARK)
			_cylinder(st, Vector3(0.0, 0.055, 0.0), Vector3(0.0, 0.078, 0.0), 0.017, 0.013, RED)
			_box(st, Vector3(0.0, 0.07, -0.02), Vector3(0.01, 0.01, 0.02), DARK)
			_cylinder(st, Vector3(0.0, -0.02, 0.0), Vector3(0.0, 0.02, 0.0), 0.0195, 0.0195, WHITE)
		&"baton":
			_cylinder(st, Vector3(0.0, 0.0, 0.09), Vector3(0.0, 0.0, -0.08), 0.018, 0.017, DARK)
			_cylinder(st, Vector3(0.0, 0.0, -0.08), Vector3(0.0, 0.0, -0.26), 0.0125, 0.0125, STEEL)
			_cylinder(st, Vector3(0.0, 0.0, -0.26), Vector3(0.0, 0.0, -0.44), 0.009, 0.009, STEEL)
			_cylinder(st, Vector3(0.0, 0.0, -0.44), Vector3(0.0, 0.0, -0.46), 0.012, 0.012, DARK)
		&"club":
			_cylinder(st, Vector3(0.0, 0.0, 0.1), Vector3(0.0, 0.0, -0.1), 0.017, 0.019, WOOD.darkened(0.2))
			_cylinder(st, Vector3(0.0, 0.0, -0.1), Vector3(0.0, 0.0, -0.6), 0.02, 0.034, WOOD)
		&"shotgun":
			_long_gun(st, DARK, WOOD, 0.68, 0.47, false)
		&"rubber_rifle":
			_long_gun(st, DARK, ORANGE, 0.6, 0.4, false)
			_box(st, Vector3(0.0, 0.085, -0.52), Vector3(0.05, 0.05, 0.05), ORANGE)
		&"rifle":
			_long_gun(st, POLYMER, POLYMER, 0.58, 0.36, true)
		&"smoke", &"stun":
			var body: Color = GREEN if model_id == &"smoke" else STEEL
			_cylinder(st, Vector3(0.0, -0.05, 0.0), Vector3(0.0, 0.06, 0.0), 0.028, 0.028, body)
			_cylinder(st, Vector3(0.0, 0.01, 0.0), Vector3(0.0, 0.03, 0.0), 0.0286, 0.0286, WHITE if model_id == &"smoke" else YELLOW)
			_cylinder(st, Vector3(0.0, 0.06, 0.0), Vector3(0.0, 0.085, 0.0), 0.014, 0.012, DARK)
			_box(st, Vector3(0.0, 0.05, 0.03), Vector3(0.012, 0.09, 0.006), SILVER)
		&"can":
			_cylinder(st, Vector3(0.0, -0.05, 0.0), Vector3(0.0, 0.05, 0.0), 0.03, 0.03, SILVER)
			_cylinder(st, Vector3(0.0, -0.03, 0.0), Vector3(0.0, 0.03, 0.0), 0.0305, 0.0305, Color(0.2, 0.42, 0.6))
		&"ram":
			_cylinder(st, Vector3(0.0, 0.03, 0.26), Vector3(0.0, 0.03, -0.42), 0.062, 0.062, DARK)
			_cylinder(st, Vector3(0.0, 0.03, -0.42), Vector3(0.0, 0.03, -0.46), 0.085, 0.085, STEEL)
			_box(st, Vector3(0.0, 0.13, -0.18), Vector3(0.025, 0.02, 0.18), STEEL)
			_box(st, Vector3(0.0, 0.1, -0.26), Vector3(0.025, 0.07, 0.02), STEEL)
			_box(st, Vector3(0.0, 0.1, -0.1), Vector3(0.025, 0.07, 0.02), STEEL)
			_box(st, Vector3(0.0, -0.02, 0.16), Vector3(0.03, 0.06, 0.05), STEEL)
		&"binoculars":
			for side: float in [-1.0, 1.0]:
				_cylinder(st, Vector3(side * 0.034, 0.03, 0.05), Vector3(side * 0.034, 0.03, -0.03), 0.02, 0.024, DARK)
				_cylinder(st, Vector3(side * 0.04, 0.03, -0.03), Vector3(side * 0.042, 0.03, -0.11), 0.03, 0.034, POLYMER)
				_cylinder(st, Vector3(side * 0.042, 0.03, -0.108), Vector3(side * 0.042, 0.03, -0.112), 0.03, 0.03, GLASS)
			_box(st, Vector3(0.0, 0.03, -0.02), Vector3(0.05, 0.018, 0.07), DARK)
		&"camera":
			_box(st, Vector3(0.0, 0.03, 0.0), Vector3(0.14, 0.09, 0.055), DARK)
			_box(st, Vector3(0.0, 0.088, 0.0), Vector3(0.05, 0.03, 0.045), DARK)
			_cylinder(st, Vector3(0.0, 0.028, -0.026), Vector3(0.0, 0.028, -0.115), 0.036, 0.032, POLYMER)
			_cylinder(st, Vector3(0.0, 0.028, -0.113), Vector3(0.0, 0.028, -0.118), 0.027, 0.027, GLASS)
			_box(st, Vector3(0.048, 0.082, 0.0), Vector3(0.018, 0.012, 0.018), RED)
		&"flashlight":
			_cylinder(st, Vector3(0.0, 0.0, 0.09), Vector3(0.0, 0.0, -0.07), 0.015, 0.015, DARK)
			_cylinder(st, Vector3(0.0, 0.0, -0.07), Vector3(0.0, 0.0, -0.115), 0.017, 0.024, DARK)
			_cylinder(st, Vector3(0.0, 0.0, -0.114), Vector3(0.0, 0.0, -0.118), 0.021, 0.021, WHITE)
		&"medkit":
			_box(st, Vector3(0.0, -0.06, 0.0), Vector3(0.26, 0.17, 0.11), WHITE)
			_box(st, Vector3(0.0, 0.035, 0.0), Vector3(0.1, 0.02, 0.03), DARK)
			_box(st, Vector3(0.0, -0.06, -0.056), Vector3(0.264, 0.05, 0.004), ORANGE)
			_box(st, Vector3(0.0, -0.06, -0.059), Vector3(0.15, 0.042, 0.004), Color(0.93, 0.8, 0.66), Vector3(0.0, 0.0, 28.0))
			_box(st, Vector3(0.0, -0.06, -0.062), Vector3(0.045, 0.038, 0.004), WHITE, Vector3(0.0, 0.0, 28.0))
		&"ammo_box":
			_box(st, Vector3(0.0, 0.1, 0.0), Vector3(0.34, 0.2, 0.18), GREEN)
			_box(st, Vector3(0.0, 0.212, 0.0), Vector3(0.36, 0.03, 0.2), GREEN.darkened(0.25))
			_box(st, Vector3(0.0, 0.245, 0.0), Vector3(0.14, 0.012, 0.025), DARK)
			_box(st, Vector3(-0.065, 0.235, 0.0), Vector3(0.012, 0.03, 0.025), DARK)
			_box(st, Vector3(0.065, 0.235, 0.0), Vector3(0.012, 0.03, 0.025), DARK)
			_box(st, Vector3(0.0, 0.1, -0.0915), Vector3(0.2, 0.05, 0.004), YELLOW)
			_box(st, Vector3(0.0, 0.18, -0.094), Vector3(0.05, 0.07, 0.01), SILVER)
		&"spikes":
			_cylinder(st, Vector3(-0.2, 0.0, 0.0), Vector3(0.2, 0.0, 0.0), 0.055, 0.055, DARK)
			for i: int in 9:
				_box(st, Vector3(-0.16 + float(i) * 0.04, 0.06, 0.0), Vector3(0.006, 0.03, 0.006), SILVER)
		&"drone":
			_box(st, Vector3(0.0, 0.0, 0.0), Vector3(0.12, 0.05, 0.18), DARK)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					_box(st, Vector3(sx * 0.12, 0.01, sz * 0.1), Vector3(0.14, 0.012, 0.018), POLYMER, Vector3(0.0, sx * sz * 35.0, 0.0))
					_cylinder(st, Vector3(sx * 0.18, 0.02, sz * 0.14), Vector3(sx * 0.18, 0.026, sz * 0.14), 0.085, 0.085, STEEL)
		&"magazine", &"big_magazine":
			var tall: float = 0.115 if model_id == &"magazine" else 0.165
			_box(st, Vector3(0.0, 0.0, 0.0), Vector3(0.024, tall, 0.036), STEEL, Vector3(-12.0, 0.0, 0.0))
			_box(st, Vector3(0.0, -tall * 0.5, tall * 0.11), Vector3(0.028, 0.012, 0.044), DARK, Vector3(-12.0, 0.0, 0.0))
			for i: int in 5:
				_box(st, Vector3(0.0125, tall * (0.3 - 0.14 * float(i)), -tall * (0.3 - 0.14 * float(i)) * 0.2 + 0.004), Vector3(0.001, 0.006, 0.006), ORANGE)
			_cylinder(st, Vector3(0.0, tall * 0.5 + 0.006, 0.008), Vector3(0.0, tall * 0.5 + 0.009, -0.022), 0.0065, 0.005, Color(0.8, 0.62, 0.3))
		&"vest", &"vest_heavy", &"vest_helmet":
			_vest(st, model_id)
		&"cuffs":
			for side: float in [-1.0, 1.0]:
				for i: int in 14:
					var a: float = TAU * float(i) / 14.0
					_box(st, Vector3(side * 0.062 + cos(a) * 0.042, sin(a) * 0.042, 0.0), Vector3(0.014, 0.021, 0.012), SILVER, Vector3(0.0, 0.0, rad_to_deg(a)))
				_box(st, Vector3(side * 0.028, 0.03, 0.0), Vector3(0.026, 0.022, 0.015), STEEL)
			for i: int in 3:
				_box(st, Vector3(-0.01 + 0.01 * float(i), 0.036 - 0.004 * float(i % 2), 0.0), Vector3(0.009, 0.006, 0.006), SILVER)
		&"ties":
			for side: float in [-1.0, 1.0]:
				for i: int in 14:
					var a: float = TAU * float(i) / 14.0
					_box(st, Vector3(side * 0.05 + cos(a) * 0.045, sin(a) * 0.045, 0.0), Vector3(0.006, 0.022, 0.014), WHITE, Vector3(0.0, 0.0, rad_to_deg(a)))
			_box(st, Vector3(0.0, 0.0, 0.0), Vector3(0.022, 0.024, 0.022), WHITE)
			_box(st, Vector3(0.03, -0.07, 0.0), Vector3(0.006, 0.07, 0.013), WHITE, Vector3(0.0, 0.0, 24.0))
		&"lockpick":
			_box(st, Vector3(0.0, -0.02, 0.0), Vector3(0.15, 0.1, 0.014), WOOD.darkened(0.25))
			for i: int in 5:
				_box(st, Vector3(-0.056 + 0.028 * float(i), 0.03, 0.01), Vector3(0.006, 0.12 - 0.008 * float(i % 3), 0.003), SILVER)
				_box(st, Vector3(-0.053 + 0.028 * float(i), 0.088 - 0.004 * float(i % 3), 0.01), Vector3(0.012, 0.005, 0.003), SILVER, Vector3(0.0, 0.0, 30.0 * float(i % 2)))
		&"kit", &"kit_uv":
			_box(st, Vector3(0.0, 0.0, 0.0), Vector3(0.28, 0.17, 0.1), DARK if model_id == &"kit" else NAVY)
			_box(st, Vector3(0.0, 0.0, 0.0), Vector3(0.284, 0.012, 0.104), SILVER)
			_box(st, Vector3(0.0, 0.1, 0.0), Vector3(0.09, 0.02, 0.025), STEEL)
			for side: float in [-1.0, 1.0]:
				_box(st, Vector3(side * 0.09, 0.012, 0.053), Vector3(0.022, 0.03, 0.006), SILVER)
			# A fingerprint of thin rings on the lid.
			for i: int in 4:
				for k: int in 9:
					var a: float = PI * (0.1 + 0.8 * float(k) / 8.0)
					var r: float = 0.012 + 0.0095 * float(i)
					_box(st, Vector3(cos(a) * r, -0.052 + sin(a) * r, 0.0515), Vector3(0.0035, r * 0.36, 0.003), WHITE if model_id == &"kit" else Color(0.65, 0.5, 1.0), Vector3(0.0, 0.0, rad_to_deg(a)))
		&"weapon_light":
			_box(st, Vector3(0.0, 0.0, 0.0), Vector3(0.03, 0.03, 0.05), DARK)
			_cylinder(st, Vector3(0.0, 0.0, -0.025), Vector3(0.0, 0.0, -0.055), 0.014, 0.017, STEEL)
			_cylinder(st, Vector3(0.0, 0.0, -0.054), Vector3(0.0, 0.0, -0.058), 0.014, 0.014, WHITE)
			_box(st, Vector3(0.0, 0.019, 0.0), Vector3(0.02, 0.008, 0.045), STEEL)
		&"dot":
			_box(st, Vector3(0.0, 0.0, 0.0), Vector3(0.032, 0.014, 0.06), DARK)
			_box(st, Vector3(0.0, 0.026, -0.018), Vector3(0.036, 0.038, 0.006), DARK)
			_box(st, Vector3(0.0, 0.026, -0.0215), Vector3(0.028, 0.03, 0.002), GLASS)
			_box(st, Vector3(0.0, 0.026, -0.0235), Vector3(0.004, 0.004, 0.002), RED)
		&"radio":
			_box(st, Vector3(0.0, 0.0, 0.0), Vector3(0.06, 0.12, 0.034), DARK)
			_cylinder(st, Vector3(-0.018, 0.06, 0.0), Vector3(-0.018, 0.16, 0.0), 0.006, 0.004, DARK)
			_cylinder(st, Vector3(0.016, 0.06, 0.0), Vector3(0.016, 0.076, 0.0), 0.009, 0.009, STEEL)
			_box(st, Vector3(0.0, 0.03, 0.018), Vector3(0.044, 0.024, 0.003), GREEN)
			for i: int in 4:
				_box(st, Vector3(0.0, -0.008 - 0.012 * float(i), 0.018), Vector3(0.036, 0.004, 0.003), STEEL)
		&"shield":
			return _shield(st)
		_:
			return null
	st.generate_normals()
	st.set_material(get_material())
	return st.commit()


static func _pistol(st: SurfaceTool, light: bool, dot: bool) -> void:
	_box(st, Vector3(0.0, 0.074, -0.055), Vector3(0.027, 0.032, 0.205), STEEL)
	_box(st, Vector3(0.0, 0.05, -0.05), Vector3(0.025, 0.022, 0.185), POLYMER)
	_cylinder(st, Vector3(0.0, 0.074, -0.157), Vector3(0.0, 0.074, -0.164), 0.008, 0.008, DARK)
	_box(st, Vector3(0.0, 0.0, 0.016), Vector3(0.029, 0.115, 0.045), POLYMER, Vector3(-15.0, 0.0, 0.0))
	_box(st, Vector3(0.0, -0.056, 0.031), Vector3(0.032, 0.012, 0.05), DARK, Vector3(-15.0, 0.0, 0.0))
	_guard(st, POLYMER)
	_box(st, Vector3(0.0, 0.094, -0.15), Vector3(0.004, 0.008, 0.006), WHITE)
	_box(st, Vector3(-0.008, 0.094, 0.04), Vector3(0.005, 0.008, 0.006), DARK)
	_box(st, Vector3(0.008, 0.094, 0.04), Vector3(0.005, 0.008, 0.006), DARK)
	for i: int in 5:
		_box(st, Vector3(0.0, 0.076, 0.014 + float(i) * 0.007), Vector3(0.0285, 0.022, 0.002), DARK)
	if light:
		_box(st, Vector3(0.0, 0.03, -0.11), Vector3(0.028, 0.026, 0.06), DARK)
		_cylinder(st, Vector3(0.0, 0.03, -0.139), Vector3(0.0, 0.03, -0.142), 0.011, 0.011, WHITE)
	if dot:
		_box(st, Vector3(0.0, 0.096, 0.02), Vector3(0.026, 0.01, 0.045), DARK)
		_box(st, Vector3(0.0, 0.114, 0.004), Vector3(0.028, 0.026, 0.004), GLASS)
		_box(st, Vector3(0.0, 0.129, 0.004), Vector3(0.03, 0.004, 0.006), DARK)


static func _vest(st: SurfaceTool, model_id: StringName) -> void:
	var cloth: Color = NAVY.lightened(0.12)
	_box(st, Vector3(0.0, 0.0, 0.0), Vector3(0.36, 0.42, 0.1), cloth)
	for side: float in [-1.0, 1.0]:
		_box(st, Vector3(side * 0.115, 0.25, 0.0), Vector3(0.09, 0.12, 0.09), cloth, Vector3(0.0, 0.0, side * 8.0))
		_box(st, Vector3(side * 0.2, -0.06, 0.0), Vector3(0.05, 0.22, 0.11), DARK)
	_box(st, Vector3(0.0, 0.09, 0.053), Vector3(0.27, 0.07, 0.008), WHITE)
	if model_id != &"vest":
		for i: int in 3:
			_box(st, Vector3(-0.11 + 0.11 * float(i), -0.09, 0.066), Vector3(0.088, 0.13, 0.04), NAVY)
			_box(st, Vector3(-0.11 + 0.11 * float(i), -0.04, 0.088), Vector3(0.09, 0.03, 0.006), DARK)
	if model_id == &"vest_helmet":
		for i: int in 5:
			var r: float = [0.135, 0.13, 0.112, 0.082, 0.04][i]
			_cylinder(st, Vector3(0.0, 0.36 + 0.032 * float(i), 0.0), Vector3(0.0, 0.392 + 0.032 * float(i), 0.0), r, [0.13, 0.112, 0.082, 0.04, 0.005][i], NAVY.lightened(0.06))
		_box(st, Vector3(0.0, 0.4, 0.12), Vector3(0.2, 0.07, 0.02), GLASS)


static func _guard(st: SurfaceTool, color: Color) -> void:
	_box(st, Vector3(0.0, 0.02, -0.055), Vector3(0.008, 0.004, 0.05), color)
	_box(st, Vector3(0.0, 0.03, -0.079), Vector3(0.008, 0.026, 0.004), color)
	_box(st, Vector3(0.0, 0.034, -0.044), Vector3(0.006, 0.02, 0.005), DARK)


static func _long_gun(st: SurfaceTool, metal: Color, furniture: Color, barrel_z: float, pump_z: float, modern: bool) -> void:
	_box(st, Vector3(0.0, 0.075, -0.06), Vector3(0.044, 0.07, 0.24), metal)
	_cylinder(st, Vector3(0.0, 0.085, -0.17), Vector3(0.0, 0.085, -barrel_z), 0.0125, 0.0115, STEEL)
	if modern:
		_box(st, Vector3(0.0, 0.078, -pump_z + 0.05), Vector3(0.05, 0.056, 0.24), furniture)
		_box(st, Vector3(0.0, 0.0, -0.1), Vector3(0.028, 0.14, 0.06), DARK, Vector3(12.0, 0.0, 0.0))
		_box(st, Vector3(0.0, 0.075, 0.13), Vector3(0.026, 0.03, 0.14), metal)
		_box(st, Vector3(0.0, 0.05, 0.23), Vector3(0.036, 0.11, 0.1), furniture)
		_cylinder(st, Vector3(0.0, 0.142, 0.0), Vector3(0.0, 0.142, -0.12), 0.02, 0.02, DARK)
		_cylinder(st, Vector3(0.0, 0.142, -0.119), Vector3(0.0, 0.142, -0.122), 0.017, 0.017, GLASS)
		_box(st, Vector3(0.0, 0.118, -0.06), Vector3(0.016, 0.02, 0.06), DARK)
	else:
		_cylinder(st, Vector3(0.0, 0.052, -0.17), Vector3(0.0, 0.052, -barrel_z + 0.1), 0.013, 0.013, metal)
		_cylinder(st, Vector3(0.0, 0.055, -pump_z + 0.09), Vector3(0.0, 0.055, -pump_z - 0.08), 0.024, 0.024, furniture)
		_box(st, Vector3(0.0, 0.035, 0.14), Vector3(0.034, 0.055, 0.2), furniture, Vector3(9.0, 0.0, 0.0))
		_box(st, Vector3(0.0, 0.01, 0.28), Vector3(0.036, 0.115, 0.12), furniture, Vector3(5.0, 0.0, 0.0))
		_box(st, Vector3(0.0, 0.004, 0.345), Vector3(0.037, 0.118, 0.014), DARK, Vector3(5.0, 0.0, 0.0))
		_box(st, Vector3(0.0, 0.102, -barrel_z + 0.01), Vector3(0.005, 0.012, 0.01), WHITE)
	_box(st, Vector3(0.0, 0.0, 0.03), Vector3(0.03, 0.1, 0.04), furniture, Vector3(-22.0, 0.0, 0.0))
	_guard(st, metal)


static func _shield(frame: SurfaceTool) -> ArrayMesh:
	var w: float = 0.56
	var h: float = 0.98
	_box(frame, Vector3(0.0, h * 0.5, 0.0), Vector3(w, 0.025, 0.02), DARK)
	_box(frame, Vector3(0.0, -h * 0.5, 0.0), Vector3(w, 0.025, 0.02), DARK)
	for side: float in [-1.0, 1.0]:
		_box(frame, Vector3(side * w * 0.5, 0.0, 0.0), Vector3(0.025, h, 0.02), DARK)
	_box(frame, Vector3(0.0, 0.12, -0.004), Vector3(w * 0.86, 0.13, 0.01), NAVY)
	_box(frame, Vector3(0.0, -0.06, 0.035), Vector3(0.22, 0.05, 0.05), DARK)
	frame.generate_normals()
	frame.set_material(get_material())
	var mesh: ArrayMesh = frame.commit()
	var glass: SurfaceTool = SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(glass, Vector3.ZERO, Vector3(w, h, 0.008), Color.WHITE)
	glass.generate_normals()
	glass.set_material(_glass())
	return glass.commit(mesh)


## An axis-aligned box, turned by [param turn_deg] round its centre.
static func _box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color, turn_deg: Vector3 = Vector3.ZERO) -> void:
	var basis: Basis = Basis.from_euler(turn_deg * (PI / 180.0))
	var h: Vector3 = size * 0.5
	var corners: Array[Vector3] = []
	for i: int in 8:
		corners.append(center + basis * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for face: Array in [[0, 2, 3, 1], [5, 7, 6, 4], [4, 6, 2, 0], [1, 3, 7, 5], [2, 6, 7, 3], [4, 0, 1, 5]]:
		_quad(st, corners[face[0]], corners[face[1]], corners[face[2]], corners[face[3]], color)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	for p: Vector3 in [a, c, b, a, d, c]:
		st.set_color(color)
		st.set_smooth_group(-1)
		st.add_vertex(p)


static func _cylinder(st: SurfaceTool, from: Vector3, to: Vector3, r0: float, r1: float, color: Color) -> void:
	var axis: Vector3 = (to - from).normalized()
	var side: Vector3 = axis.cross(Vector3.UP)
	if side.length() < 0.01:
		side = axis.cross(Vector3.RIGHT)
	side = side.normalized()
	var up: Vector3 = side.cross(axis).normalized()
	for i: int in CYLINDER_SEGMENTS:
		var a0: float = TAU * float(i) / float(CYLINDER_SEGMENTS)
		var a1: float = TAU * float(i + 1) / float(CYLINDER_SEGMENTS)
		var d0: Vector3 = side * cos(a0) + up * sin(a0)
		var d1: Vector3 = side * cos(a1) + up * sin(a1)
		st.set_smooth_group(1)
		for p: Vector3 in [from + d0 * r0, to + d1 * r1, to + d0 * r1, from + d0 * r0, from + d1 * r0, to + d1 * r1]:
			st.set_color(color)
			st.add_vertex(p)
		st.set_smooth_group(-1)
		for p: Vector3 in [from, from + d1 * r0, from + d0 * r0, to, to + d0 * r1, to + d1 * r1]:
			st.set_color(color)
			st.add_vertex(p)

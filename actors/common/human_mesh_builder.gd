class_name HumanMeshBuilder
extends RefCounted
## Builds the mesh of a procedural person (HumanLook) as ONE skinned ArrayMesh with rigid weights:
## surface 0 = cloth / skin / hair (vertex colours, matte), surface 1 = silver metal (badge, buckle...).
## So a person costs 1–2 draw calls (plus shadow). Geometry is made of ellipsoids, tapered limbs and boxes.
## Vertex colours are written in linear space (converted from the sRGB look colours).
## Front faces are clockwise (Godot convention). Model faces -Z, right hand is +X, feet at y = 0.

enum Bone { HIPS, SPINE, CHEST, NECK, HEAD, UPPER_ARM_L, FOREARM_L, HAND_L, UPPER_ARM_R, FOREARM_R, HAND_R,
		THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R }

const BONE_NAMES: Array[String] = ["hips", "spine", "chest", "neck", "head", "upper_arm_l", "forearm_l",
		"hand_l", "upper_arm_r", "forearm_r", "hand_r", "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r",
		"foot_r"]
const BONE_PARENTS: Array[int] = [-1, 0, 1, 2, 3, 2, 5, 6, 2, 8, 9, 0, 11, 12, 0, 14, 15]
const BONE_COUNT: int = 17
## Proportions are written for a man of this height and scaled.
const REFERENCE_HEIGHT_M: float = 1.78
const BOY_HEAD_SCALE: float = 1.16
const SURFACE_MATTE: int = 0
const SURFACE_METAL: int = 1

const BELT_COLOR: Color = Color(0.035, 0.035, 0.04)
const GEAR_COLOR: Color = Color(0.06, 0.06, 0.065)
const PATCH_COLOR: Color = Color(0.22, 0.42, 0.78)
const SILVER_COLOR: Color = Color(0.86, 0.88, 0.92)
const EYE_WHITE: Color = Color(0.93, 0.93, 0.9)
const EYE_DARK: Color = Color(0.1, 0.07, 0.05)
const LIP_TINT: Color = Color(0.62, 0.32, 0.29)

const LIMB_SEGMENTS: int = 10
const SPHERE_SEGMENTS: int = 10
const SPHERE_RINGS: int = 7

static var _matte_material: StandardMaterial3D = null
static var _metal_material: StandardMaterial3D = null
static var _mesh_cache: Dictionary = {}

## Growing vertex data of one surface (rigid skinning: one bone per vertex, weight 1).
class SurfaceData:
	extends RefCounted
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var bones: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = PackedFloat32Array()
	var indices: PackedInt32Array = PackedInt32Array()

	func push(pos: Vector3, normal: Vector3, color: Color, bone: int) -> int:
		var index: int = verts.size()
		verts.append(pos)
		normals.append(normal.normalized())
		colors.append(color.srgb_to_linear())
		bones.append(bone)
		bones.append(0)
		bones.append(0)
		bones.append(0)
		weights.append(1.0)
		weights.append(0.0)
		weights.append(0.0)
		weights.append(0.0)
		return index

	func tri(a: int, b: int, c: int) -> void:
		indices.append(a)
		indices.append(b)
		indices.append(c)

	func to_arrays() -> Array:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = indices
		return arrays


var _look: HumanLook
var _s: float = 1.0
var _wx: float = 1.0
var _wz: float = 1.0
var _lr: float = 1.0
var _kh: float = 1.0
var _joints: PackedVector3Array = PackedVector3Array()
var _surfaces: Array[SurfaceData] = []


## Model-space rest positions of the BONE_COUNT joints for [param look].
static func compute_joints(look: HumanLook) -> PackedVector3Array:
	var builder: HumanMeshBuilder = HumanMeshBuilder.new()
	builder._setup(look)
	return builder._joints


## Mesh for [param look] (cached by HumanLook.get_signature(), so crowds share meshes).
static func build_mesh(look: HumanLook) -> ArrayMesh:
	var key: String = look.get_signature()
	if _mesh_cache.has(key):
		var cached: ArrayMesh = _mesh_cache[key]
		return cached
	var builder: HumanMeshBuilder = HumanMeshBuilder.new()
	builder._setup(look)
	var mesh: ArrayMesh = builder._build()
	_mesh_cache[key] = mesh
	return mesh


## Shared matte material (vertex colours).
static func get_matte_material() -> StandardMaterial3D:
	if _matte_material == null:
		_matte_material = StandardMaterial3D.new()
		_matte_material.vertex_color_use_as_albedo = true
		_matte_material.vertex_color_is_srgb = false
		_matte_material.roughness = 0.82
		_matte_material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return _matte_material


## Shared silver material (badge, buckle, name tag, cap badge, rank stripes).
static func get_metal_material() -> StandardMaterial3D:
	if _metal_material == null:
		_metal_material = StandardMaterial3D.new()
		_metal_material.vertex_color_use_as_albedo = true
		_metal_material.vertex_color_is_srgb = false
		_metal_material.metallic = 0.55
		_metal_material.roughness = 0.28
		_metal_material.emission_enabled = true
		_metal_material.emission = Color(0.16, 0.17, 0.19)
	return _metal_material


func _setup(look: HumanLook) -> void:
	_look = look
	_s = look.height_m / REFERENCE_HEIGHT_M
	_wx = lerpf(0.88, 1.2, look.build)
	_wz = lerpf(0.9, 1.32, look.build)
	_lr = lerpf(0.88, 1.18, look.build)
	_kh = 1.0
	if look.age == HumanLook.Age.BOY:
		_kh = BOY_HEAD_SCALE
		_wx *= 0.9
		_lr *= 0.86
	_joints.resize(BONE_COUNT)
	_joints[Bone.HIPS] = _p(0.0, 0.97, 0.0)
	_joints[Bone.SPINE] = _p(0.0, 1.1, 0.0)
	_joints[Bone.CHEST] = _p(0.0, 1.3, 0.0)
	_joints[Bone.NECK] = _p(0.0, 1.47, 0.0)
	_joints[Bone.HEAD] = _p(0.0, 1.56, 0.0)
	for side: int in 2:
		var sx: float = -1.0 if side == 0 else 1.0
		var arm: int = Bone.UPPER_ARM_L if side == 0 else Bone.UPPER_ARM_R
		var leg: int = Bone.THIGH_L if side == 0 else Bone.THIGH_R
		_joints[arm] = _p(sx * 0.205, 1.45, 0.0)
		_joints[arm + 1] = _joints[arm] + Vector3(0.0, -0.29, 0.0) * _s
		_joints[arm + 2] = _joints[arm + 1] + Vector3(0.0, -0.26, 0.0) * _s
		_joints[leg] = _p(sx * 0.094, 0.93, 0.0)
		_joints[leg + 1] = _joints[leg] + Vector3(0.0, -0.43, 0.0) * _s
		_joints[leg + 2] = _joints[leg + 1] + Vector3(0.0, -0.415, 0.0) * _s


func _p(x: float, y: float, z: float) -> Vector3:
	return Vector3(x * _wx, y, z * _wz) * _s


## Head-space point: written in reference units around the head joint, scaled up for boys.
func _hp(x: float, y: float, z: float) -> Vector3:
	return _joints[Bone.HEAD] + Vector3(x, y - 1.56, z) * _kh * _s


func _build() -> ArrayMesh:
	_surfaces = [SurfaceData.new(), SurfaceData.new()]
	var look: HumanLook = _look
	var police: bool = look.is_police()
	var coat: bool = look.outfit == HumanLook.Outfit.LEATHER_COAT
	var jacket: bool = look.has_jacket or look.outfit == HumanLook.Outfit.DETECTIVE or coat
	var top: Color = look.jacket_color if jacket else look.shirt_color
	var sleeves_long: bool = look.long_sleeves or police or jacket
	var skin: Color = look.skin_tone
	_build_torso(top, police, jacket, coat)
	_build_head(skin)
	_build_hair_and_hat(skin)
	_build_arms(top, sleeves_long, skin, police and not coat and look.outfit != HumanLook.Outfit.DETECTIVE)
	_build_legs()
	if police:
		_build_police_gear(top, jacket, coat)
	var mesh: ArrayMesh = ArrayMesh.new()
	for index: int in _surfaces.size():
		var surf: SurfaceData = _surfaces[index]
		if surf.verts.is_empty():
			continue
		var arrays: Array = surf.to_arrays()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1,
				get_metal_material() if index == SURFACE_METAL else get_matte_material())
	return mesh


func _build_torso(top: Color, police: bool, jacket: bool, coat: bool) -> void:
	var pants: Color = _look.pants_color
	_ellipsoid(_p(0.0, 0.96, 0.0), Vector3(0.165 * _wx, 0.115, 0.118 * _wz) * _s, pants, Bone.HIPS)
	_limb(_p(0.0, 0.98, 0.0), _p(0.0, 1.21, 0.0), 0.152 * _wx * _s, 0.163 * _wx * _s, top, Bone.SPINE,
			0.72 * _wz / _wx)
	_limb(_p(0.0, 1.19, 0.0), _p(0.0, 1.42, 0.0), 0.162 * _wx * _s, 0.19 * _wx * _s, top, Bone.CHEST,
			0.64 * _wz / _wx)
	_ellipsoid(_p(0.0, 1.418, 0.0), Vector3(0.215 * _wx, 0.06, 0.122 * _wz) * _s, top, Bone.CHEST)
	_limb(_p(0.0, 1.43, 0.0), _p(0.0, 1.6, 0.0), 0.05 * _lr * _s, 0.047 * _lr * _s, _look.skin_tone,
			Bone.NECK)
	var collar: Color = top.lightened(0.08) if police else top
	_limb(_p(0.0, 1.425, 0.0), _p(0.0, 1.48, 0.0), 0.072 * _s, 0.066 * _s, collar, Bone.CHEST)
	if jacket:
		# Shirt showing between the open jacket fronts.
		_box(Vector3(0.0, 1.31 * _s, _chest_front_z(1.31) - 0.002 * _s), Vector3(0.07, 0.24, 0.006) * _s,
				_look.shirt_color, Bone.CHEST)
		_box(Vector3(0.0, 1.1 * _s, _waist_front_z() - 0.002 * _s), Vector3(0.06, 0.2, 0.006) * _s,
				_look.shirt_color, Bone.SPINE)
	if coat:
		_limb(_p(0.0, 1.0, 0.0), _p(0.0, 0.7, 0.0), 0.175 * _wx * _s, 0.2 * _wx * _s, top, Bone.HIPS,
				0.8 * _wz / _wx)
	if not police:
		return
	# Shirt front: placket and pocket flaps.
	var dark: Color = top.darkened(0.25)
	if not jacket:
		_box(Vector3(0.0, 1.3 * _s, _chest_front_z(1.3) - 0.002 * _s), Vector3(0.016, 0.22, 0.006) * _s, dark,
				Bone.CHEST)
		for sx: float in [-1.0, 1.0]:
			_box(Vector3(sx * 0.085 * _wx * _s, 1.312 * _s, _chest_front_z(1.312) - 0.003 * _s),
					Vector3(0.075, 0.03, 0.007) * _s, dark, Bone.CHEST)


func _chest_front_z(y: float) -> float:
	var t: float = clampf((y - 1.19) / 0.23, 0.0, 1.0)
	return -lerpf(0.162, 0.19, t) * 0.64 * _wz * _s


func _waist_front_z() -> float:
	return -0.157 * 0.72 * _wz * _s


func _build_head(skin: Color) -> void:
	var k: float = _kh * _s
	_ellipsoid(_hp(0.0, 1.655, -0.004), Vector3(0.094, 0.116, 0.104) * k, skin, Bone.HEAD, false, 12, 9)
	_ellipsoid(_hp(0.0, 1.598, -0.03), Vector3(0.074, 0.058, 0.074) * k, skin, Bone.HEAD)
	for sx: float in [-1.0, 1.0]:
		_ellipsoid(_hp(sx * 0.093, 1.65, 0.01), Vector3(0.016, 0.03, 0.021) * k, skin.darkened(0.06), Bone.HEAD,
				false, 6, 4)
		_ellipsoid(_hp(sx * 0.036, 1.672, -0.088), Vector3(0.017, 0.011, 0.01) * k, EYE_WHITE, Bone.HEAD, false,
				6, 4)
		_ellipsoid(_hp(sx * 0.036, 1.672, -0.096), Vector3(0.0085, 0.0085, 0.005) * k, EYE_DARK, Bone.HEAD,
				false, 6, 4)
		var brow_color: Color = _look.hair_color if _look.hair_style != HumanLook.Hair.BALD \
				else skin.darkened(0.35)
		_box(_hp(sx * 0.037, 1.697, -0.097), Vector3(0.036, 0.009, 0.012) * k, brow_color, Bone.HEAD,
				false, Vector3(0.0, 0.0, -sx * 6.0))
	_ellipsoid(_hp(0.0, 1.637, -0.104), Vector3(0.016, 0.027, 0.02) * k, skin.darkened(0.05), Bone.HEAD, false,
			6, 4)
	_box(_hp(0.0, 1.604, -0.1), Vector3(0.036, 0.007, 0.012) * k, skin.lerp(LIP_TINT, 0.5), Bone.HEAD)
	match _look.beard:
		HumanLook.Beard.STUBBLE:
			_ellipsoid(_hp(0.0, 1.594, -0.022), Vector3(0.089, 0.058, 0.084) * k,
					skin.lerp(_look.hair_color, 0.35), Bone.HEAD)
			_box(_hp(0.0, 1.604, -0.106), Vector3(0.036, 0.007, 0.01) * k, skin.lerp(LIP_TINT, 0.5), Bone.HEAD)
		HumanLook.Beard.SHORT:
			_ellipsoid(_hp(0.0, 1.592, -0.024), Vector3(0.093, 0.064, 0.089) * k, _look.hair_color, Bone.HEAD)
			_box(_hp(0.0, 1.606, -0.113), Vector3(0.034, 0.008, 0.01) * k, skin.lerp(LIP_TINT, 0.5), Bone.HEAD)
		HumanLook.Beard.MUSTACHE:
			_box(_hp(0.0, 1.617, -0.104), Vector3(0.05, 0.012, 0.014) * k, _look.hair_color, Bone.HEAD)


func _build_hair_and_hat(skin: Color) -> void:
	var k: float = _kh * _s
	var hair: Color = _look.hair_color
	var hat: HumanLook.Hat = _look.hat
	var style: HumanLook.Hair = _look.hair_style
	if style == HumanLook.Hair.BUZZ:
		hair = skin.lerp(hair, 0.55)
	if style != HumanLook.Hair.BALD and hat != HumanLook.Hat.KNIT_CAP:
		_ellipsoid(_hp(0.0, 1.695, 0.012), Vector3(0.1, 0.081, 0.108) * k, hair, Bone.HEAD, false, 12, 8)
		if style == HumanLook.Hair.CURLY and hat == HumanLook.Hat.NONE:
			for i: int in 5:
				var angle: float = TAU * float(i) / 5.0
				_ellipsoid(_hp(cos(angle) * 0.055, 1.755, sin(angle) * 0.055 + 0.01), Vector3(0.045, 0.035, 0.045) * k,
						hair.darkened(0.08), Bone.HEAD, false, 6, 4)
	match hat:
		HumanLook.Hat.POLICE_CAP:
			var cap: Color = _look.hat_color
			_limb(_hp(0.0, 1.722, 0.008), _hp(0.0, 1.758, 0.008), 0.104 * k, 0.106 * k, BELT_COLOR, Bone.HEAD)
			_limb(_hp(0.0, 1.754, 0.008), _hp(0.0, 1.81, 0.005), 0.106 * k, 0.124 * k, cap, Bone.HEAD, 1.04)
			_ellipsoid(_hp(0.0, 1.731, -0.09), Vector3(0.088, 0.011, 0.058) * k, Color(0.02, 0.02, 0.025),
					Bone.HEAD, false, 10, 4, Vector3(-12.0, 0.0, 0.0))
			_disc(_hp(0.0, 1.772, -0.113), 0.02 * k, 0.006 * k, Vector3.BACK, SILVER_COLOR, Bone.HEAD, true, 6)
			_box(_hp(0.0, 1.74, -0.109), Vector3(0.11, 0.006, 0.006) * k, SILVER_COLOR, Bone.HEAD, true)
		HumanLook.Hat.FLAT_CAP:
			_ellipsoid(_hp(0.0, 1.748, 0.0), Vector3(0.113, 0.045, 0.122) * k, _look.hat_color, Bone.HEAD)
			_ellipsoid(_hp(0.0, 1.735, -0.097), Vector3(0.07, 0.012, 0.045) * k, _look.hat_color.darkened(0.15),
					Bone.HEAD, false, 8, 4)
		HumanLook.Hat.KNIT_CAP:
			_ellipsoid(_hp(0.0, 1.735, 0.008), Vector3(0.108, 0.088, 0.116) * k, _look.hat_color, Bone.HEAD,
					false, 12, 8)
			_limb(_hp(0.0, 1.69, 0.008), _hp(0.0, 1.715, 0.008), 0.103 * k, 0.106 * k,
					_look.hat_color.lightened(0.08), Bone.HEAD, 1.1)
		HumanLook.Hat.BALL_CAP:
			_ellipsoid(_hp(0.0, 1.73, 0.006), Vector3(0.106, 0.075, 0.113) * k, _look.hat_color, Bone.HEAD)
			_ellipsoid(_hp(0.0, 1.724, -0.112), Vector3(0.076, 0.009, 0.072) * k, _look.hat_color.darkened(0.12),
					Bone.HEAD, false, 8, 4)


func _build_arms(top: Color, sleeves_long: bool, skin: Color, patches: bool) -> void:
	for side: int in 2:
		var sx: float = -1.0 if side == 0 else 1.0
		var upper: int = Bone.UPPER_ARM_L if side == 0 else Bone.UPPER_ARM_R
		var shoulder: Vector3 = _joints[upper]
		var elbow: Vector3 = _joints[upper + 1]
		var wrist: Vector3 = _joints[upper + 2]
		_ellipsoid(shoulder + Vector3(-sx * 0.012, -0.022, 0.0) * _s, Vector3(0.052, 0.07, 0.056) * _lr * _s, top,
				upper)
		if sleeves_long:
			_limb(shoulder, elbow, 0.054 * _lr * _s, 0.046 * _lr * _s, top, upper)
			_ellipsoid(elbow, Vector3.ONE * 0.047 * _lr * _s, top, upper + 1)
			_limb(elbow, wrist, 0.046 * _lr * _s, 0.037 * _lr * _s, top, upper + 1)
			_limb(wrist + Vector3(0.0, 0.035, 0.0) * _s, wrist, 0.039 * _lr * _s, 0.039 * _lr * _s,
					top.darkened(0.12), upper + 1)
		else:
			var sleeve_end: Vector3 = shoulder.lerp(elbow, 0.45)
			_limb(shoulder, sleeve_end, 0.058 * _lr * _s, 0.055 * _lr * _s, top, upper)
			_limb(sleeve_end, elbow, 0.046 * _lr * _s, 0.042 * _lr * _s, skin, upper)
			_ellipsoid(elbow, Vector3.ONE * 0.042 * _lr * _s, skin, upper + 1)
			_limb(elbow, wrist, 0.042 * _lr * _s, 0.033 * _lr * _s, skin, upper + 1)
		_ellipsoid(wrist + Vector3(0.0, -0.072, -0.004) * _s, Vector3(0.027, 0.074, 0.045) * _s * _lr, skin,
				upper + 2)
		_ellipsoid(wrist + Vector3(-sx * 0.012, -0.045, -0.034) * _s, Vector3(0.014, 0.034, 0.014) * _s * _lr,
				skin, upper + 2, false, 6, 4)
		if patches:
			var patch_center: Vector3 = shoulder + Vector3(sx * 0.056 * _lr, -0.09, 0.0) * _s
			var out: Vector3 = Vector3(sx, 0.0, 0.0)
			_disc(patch_center, 0.036 * _s, 0.006 * _s, out, SILVER_COLOR, upper, true, 10)
			_disc(patch_center + out * 0.004 * _s, 0.029 * _s, 0.005 * _s, out, PATCH_COLOR, upper, false, 10)


func _build_legs() -> void:
	var pants: Color = _look.pants_color
	var shoes: Color = _look.shoes_color
	for side: int in 2:
		var thigh: int = Bone.THIGH_L if side == 0 else Bone.THIGH_R
		var hip: Vector3 = _joints[thigh]
		var knee: Vector3 = _joints[thigh + 1]
		var ankle: Vector3 = _joints[thigh + 2]
		_limb(hip + Vector3(0.0, 0.03, 0.0) * _s, knee, 0.087 * _lr * _s, 0.061 * _lr * _s, pants, thigh)
		_ellipsoid(knee, Vector3.ONE * 0.059 * _lr * _s, pants, thigh + 1)
		_limb(knee, ankle + Vector3(0.0, 0.03, 0.0) * _s, 0.058 * _lr * _s, 0.047 * _lr * _s, pants, thigh + 1)
		_ellipsoid(ankle + Vector3(0.0, -0.025, -0.045) * _s, Vector3(0.05, 0.05, 0.125) * _s, shoes, thigh + 2)
		_box(Vector3(ankle.x, 0.013 * _s, ankle.z - 0.045 * _s), Vector3(0.1, 0.026, 0.25) * _s,
				shoes.darkened(0.4), thigh + 2)


func _build_police_gear(top: Color, jacket: bool, coat: bool) -> void:
	var badge_z: float = _chest_front_z(1.355) - 0.004 * _s
	# Silver badge (shield) on the left chest, name tag on the right, radio on the left shoulder strap.
	_disc(Vector3(-0.085 * _wx * _s, 1.355 * _s, badge_z), 0.031 * _s, 0.008 * _s, Vector3.BACK, SILVER_COLOR,
			Bone.CHEST, true, 6, Vector3(1.0, 1.22, 1.0))
	_disc(Vector3(-0.085 * _wx * _s, 1.392 * _s, badge_z + 0.001 * _s), 0.012 * _s, 0.006 * _s, Vector3.BACK,
			SILVER_COLOR, Bone.CHEST, true, 6)
	_box(Vector3(0.085 * _wx * _s, 1.36 * _s, _chest_front_z(1.36) - 0.003 * _s), Vector3(0.066, 0.017, 0.006) * _s,
			SILVER_COLOR, Bone.CHEST, true)
	if not coat:
		_box(Vector3(-0.115 * _wx * _s, 1.41 * _s, _chest_front_z(1.41) - 0.012 * _s),
				Vector3(0.04, 0.07, 0.028) * _s, GEAR_COLOR, Bone.CHEST)
	# Shoulder boards with silver rank stripes.
	if not jacket:
		for sx: float in [-1.0, 1.0]:
			var board: Vector3 = Vector3(sx * 0.135 * _wx * _s, 1.462 * _s, 0.0)
			_box(board, Vector3(0.105 * _wx, 0.014, 0.058) * _s, top.darkened(0.3), Bone.CHEST)
			for stripe: int in _look.rank_stripes:
				var offset: float = (float(stripe) - float(_look.rank_stripes - 1) * 0.5) * 0.02
				_box(board + Vector3(sx * (0.02 + offset), 0.008, 0.0) * _s, Vector3(0.008, 0.004, 0.05) * _s,
						SILVER_COLOR, Bone.CHEST, true)
	if coat:
		return
	# Duty belt with buckle, holster and pouches.
	var belt_dz: float = 0.74 * _wz / _wx
	_limb(_p(0.0, 0.995, 0.0), _p(0.0, 1.055, 0.0), 0.171 * _wx * _s, 0.17 * _wx * _s, BELT_COLOR, Bone.HIPS,
			belt_dz)
	var belt_front: float = -0.171 * _wx * belt_dz * _s
	_box(Vector3(0.0, 1.025 * _s, belt_front - 0.004 * _s), Vector3(0.05, 0.034, 0.01) * _s, SILVER_COLOR,
			Bone.HIPS, true)
	_box(_p(0.178, 0.955, 0.02), Vector3(0.05, 0.17, 0.085) * _s, GEAR_COLOR, Bone.HIPS)
	_box(_p(0.178, 1.05, 0.035), Vector3(0.035, 0.05, 0.05) * _s, BELT_COLOR, Bone.HIPS)
	_box(Vector3(-0.115 * _wx * _s, 1.02 * _s, belt_front * 0.8), Vector3(0.05, 0.055, 0.04) * _s, GEAR_COLOR,
			Bone.HIPS, false, Vector3(0.0, -30.0, 0.0))
	if jacket:
		_disc(Vector3(-0.07 * _wx * _s, 1.025 * _s, belt_front - 0.006 * _s), 0.024 * _s, 0.007 * _s,
				Vector3.BACK, SILVER_COLOR, Bone.HIPS, true, 6, Vector3(1.0, 1.2, 1.0))


# --- primitives -------------------------------------------------------------------------------

func _push(surface: int, pos: Vector3, normal: Vector3, color: Color, bone: int) -> int:
	return _surfaces[surface].push(pos, normal, color, bone)


func _tri(surface: int, a: int, b: int, c: int) -> void:
	_surfaces[surface].tri(a, b, c)


func _ellipsoid(center: Vector3, radii: Vector3, color: Color, bone: int, metal: bool = false,
		segments: int = SPHERE_SEGMENTS, rings: int = SPHERE_RINGS, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var surface: int = SURFACE_METAL if metal else SURFACE_MATTE
	var basis: Basis = Basis.from_euler(rot_deg * (PI / 180.0))
	var first: int = -1
	for r: int in rings + 1:
		var theta: float = PI * float(r) / float(rings)
		var y: float = cos(theta)
		var ring_radius: float = sin(theta)
		for s: int in segments + 1:
			var phi: float = TAU * float(s) / float(segments)
			var unit: Vector3 = Vector3(ring_radius * cos(phi), y, ring_radius * sin(phi))
			var pos: Vector3 = center + basis * (unit * radii)
			var normal: Vector3 = basis * Vector3(unit.x / radii.x, unit.y / radii.y, unit.z / radii.z)
			var index: int = _push(surface, pos, normal, color, bone)
			if first < 0:
				first = index
	var row: int = segments + 1
	for r: int in rings:
		for s: int in segments:
			var i0: int = first + r * row + s
			var i1: int = i0 + 1
			var i2: int = i0 + row
			var i3: int = i2 + 1
			_tri(surface, i0, i2, i3)
			_tri(surface, i0, i3, i1)


## Tapered tube from [param a] (radius ra) to [param b] (radius rb) with flat caps; [param depth] squashes
## the cross-section front-to-back.
func _limb(a: Vector3, b: Vector3, ra: float, rb: float, color: Color, bone: int, depth: float = 1.0,
		metal: bool = false, segments: int = LIMB_SEGMENTS) -> void:
	var surface: int = SURFACE_METAL if metal else SURFACE_MATTE
	var axis: Vector3 = b - a
	var length: float = axis.length()
	if length < 0.0001:
		return
	var up: Vector3 = axis / length
	var side: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
	var x_axis: Vector3 = side - up * side.dot(up)
	x_axis = x_axis.normalized()
	# (x_axis, up, z_axis) is right-handed: x cross y = z.
	var z_axis: Vector3 = x_axis.cross(up)
	var slope: float = (ra - rb) / length
	var row: int = segments + 1
	var first: int = -1
	for ring: int in 2:
		var radius: float = ra if ring == 0 else rb
		var origin: Vector3 = a if ring == 0 else b
		for s: int in segments + 1:
			var phi: float = TAU * float(s) / float(segments)
			var cx: float = cos(phi)
			var cz: float = sin(phi)
			var pos: Vector3 = origin + x_axis * (cx * radius) + z_axis * (cz * radius * depth)
			var normal: Vector3 = x_axis * cx + z_axis * (cz / maxf(depth, 0.01)) + up * slope
			var index: int = _push(surface, pos, normal, color, bone)
			if first < 0:
				first = index
	for s: int in segments:
		var i0: int = first + s
		var i1: int = i0 + 1
		var i2: int = i0 + row
		var i3: int = i2 + 1
		_tri(surface, i2, i0, i1)
		_tri(surface, i2, i1, i3)
	# Caps.
	for cap: int in 2:
		var radius: float = ra if cap == 0 else rb
		var origin: Vector3 = a if cap == 0 else b
		var normal: Vector3 = -up if cap == 0 else up
		var center_index: int = _push(surface, origin, normal, color, bone)
		var ring_first: int = -1
		for s: int in segments + 1:
			var phi: float = TAU * float(s) / float(segments)
			var pos: Vector3 = origin + x_axis * (cos(phi) * radius) + z_axis * (sin(phi) * radius * depth)
			var index: int = _push(surface, pos, normal, color, bone)
			if ring_first < 0:
				ring_first = index
		for s: int in segments:
			if cap == 1:
				_tri(surface, center_index, ring_first + s, ring_first + s + 1)
			else:
				_tri(surface, center_index, ring_first + s + 1, ring_first + s)


## Flat disc (a short tube) facing [param normal]; [param shape_scale] stretches it in its own plane.
func _disc(center: Vector3, radius: float, thickness: float, normal: Vector3, color: Color, bone: int,
		metal: bool = false, segments: int = 8, shape_scale: Vector3 = Vector3.ONE) -> void:
	var n: Vector3 = normal.normalized()
	if shape_scale == Vector3.ONE:
		_limb(center - n * thickness * 0.5, center + n * thickness * 0.5, radius, radius, color, bone, 1.0, metal,
				segments)
		return
	# Stretched disc (badge shield): squash with the depth factor along the second axis.
	_limb(center - n * thickness * 0.5, center + n * thickness * 0.5, radius * shape_scale.x,
			radius * shape_scale.x, color, bone, shape_scale.y, metal, segments)


func _box(center: Vector3, size: Vector3, color: Color, bone: int, metal: bool = false,
		rot_deg: Vector3 = Vector3.ZERO) -> void:
	var surface: int = SURFACE_METAL if metal else SURFACE_MATTE
	var basis: Basis = Basis.from_euler(rot_deg * (PI / 180.0))
	var h: Vector3 = size * 0.5
	var faces: Array[Array] = [
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK]]
	for face: Array in faces:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var corners: Array[Vector3] = [n - u + v, n + u + v, n + u - v, n - u - v]
		var first: int = -1
		for corner: Vector3 in corners:
			var index: int = _push(surface, center + basis * (corner * h), basis * n, color, bone)
			if first < 0:
				first = index
		_tri(surface, first, first + 1, first + 2)
		_tri(surface, first, first + 2, first + 3)

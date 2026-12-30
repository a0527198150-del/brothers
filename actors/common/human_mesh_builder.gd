class_name HumanMeshBuilder
extends RefCounted
## Builds the mesh of a procedural person (HumanLook) as ONE skinned ArrayMesh:
## surface 0 = cloth / skin / hair (vertex colours, matte), surface 1 = "detail": silver metal and the police
## emblem (shoulder patches, chest and cap badge) - vertex colour times a small atlas drawn in code
## (HumanEmblemAtlas, metalness in its alpha). So a person costs 1-2 draw calls (plus shadow).
## Geometry: a lofted torso (smooth cross-sections, blended spine weights), capsule limbs with muscle bulges and
## rounded ends, a shaped head (jaw, chin, flat face) with eyes, brows, nose, lips and ears, hair shells with a
## hairline, hands with a finger block and a thumb, shoes with soles, seams (collar, cuffs, belt, hems).
## Normals are smooth per part (welded seams). Mesh LODs (far = cheap) come from ImporterMesh.generate_lods().
## Vertex colours are written in linear space (from the sRGB look colours) with a little baked ambient
## occlusion (darker underneath). Front faces are clockwise (Godot convention).
## Model faces -Z, right hand is +X, feet at y = 0.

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
const SILVER_COLOR: Color = Color(0.68, 0.7, 0.74)
const EYE_WHITE: Color = Color(0.9, 0.89, 0.86)
const EYE_IRIS: Color = Color(0.22, 0.14, 0.08)
const EYE_DARK: Color = Color(0.03, 0.025, 0.02)
const LIP_TINT: Color = Color(0.62, 0.32, 0.29)
const TEXTURE_WHITE: Color = Color(1.0, 1.0, 1.0)
const CIVILIAN_BELT: Color = Color(0.12, 0.09, 0.07)
const BUCKLE_GREY: Color = Color(0.55, 0.55, 0.52)

const LIMB_SEGMENTS: int = 12
const SPHERE_SEGMENTS: int = 12
const SPHERE_RINGS: int = 8
const TORSO_SEGMENTS: int = 20
const HEAD_SEGMENTS: int = 20
const HEAD_RINGS: int = 14
## Baked ambient occlusion: brightness of a face pointing straight down (1 = none).
const AO_MATTE_DOWN: float = 0.72
const AO_DETAIL_DOWN: float = 0.88
## Centre of the upper arm's rounded top (deltoid) from the shoulder joint, x towards the body: low and
## inward enough that the top sits on the shoulder slope instead of standing up like a pad.
const DELTOID_OFFSET: Vector3 = Vector3(0.028, -0.054, 0.0)
## Upper arm muscle bulge (fraction of the radius) and where along the arm it peaks (0 = shoulder).
const UPPER_ARM_BULGE: float = 0.04
const UPPER_ARM_BULGE_POS: float = 0.35
## Forearm muscle bulge and its peak (0 = elbow).
const FOREARM_BULGE: float = 0.06
const FOREARM_BULGE_POS: float = 0.3
## Thigh and calf bulge (fraction of the radius) and where each peaks (0 = hip / knee).
const LEG_BULGE: float = 0.04
const THIGH_BULGE_POS: float = 0.5
const SHIN_BULGE_POS: float = 0.3
## Half length of the elbow (and knee) zone where a limb's rings blend from the upper bone to the lower one.
const ELBOW_BLEND_HALF_M: float = 0.05
## Rings along the upper arm and along the forearm of a continuous limb tube.
const LIMB_RINGS_UPPER: int = 5
const LIMB_RINGS_LOWER: int = 4
const LIMB_CAP_RINGS: int = 3
## Pieces of the shirt strip seen between the fronts of an open jacket.
const JACKET_SHIRT_PIECES: int = 6
## Rings of a limb tube closer than this (fraction of the segment) are merged.
const LIMB_RING_MIN_STEP: float = 0.04
## Shoulder patch: centre below the shoulder joint, and its lift off the sleeve (metres at reference height).
const PATCH_DROP_M: float = 0.115
const PATCH_LIFT_M: float = 0.003
## Mesh LOD generation (degrees).
const LOD_NORMAL_MERGE_DEG: float = 25.0
const LOD_NORMAL_SPLIT_DEG: float = 60.0
const WELD_SCALE: float = 20000.0

static var _matte_material: StandardMaterial3D = null
static var _metal_material: StandardMaterial3D = null
static var _mesh_cache: Dictionary = {}

## Growing vertex data of one surface (one or two bones per vertex).
class SurfaceData:
	extends RefCounted
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uvs: PackedVector2Array = PackedVector2Array()
	var bones: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = PackedFloat32Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var with_uv: bool = false
	var ao_down: float = 1.0

	func push(pos: Vector3, normal: Vector3, color: Color, bone: int, uv: Vector2 = Vector2.ZERO,
			bone2: int = -1, weight2: float = 0.0) -> int:
		var index: int = verts.size()
		verts.append(pos)
		normals.append(normal)
		colors.append(color)
		uvs.append(uv)
		bones.append(bone)
		var second: bool = bone2 >= 0 and weight2 > 0.0
		bones.append(bone2 if second else 0)
		bones.append(0)
		bones.append(0)
		weights.append(1.0 - weight2 if second else 1.0)
		weights.append(weight2 if second else 0.0)
		weights.append(0.0)
		weights.append(0.0)
		return index

	func tri(a: int, b: int, c: int) -> void:
		indices.append(a)
		indices.append(b)
		indices.append(c)

	## Quads of a (rows + 1) x (cols + 1) vertex grid that starts at [param first]; row 0 is the top, columns
	## turn from the local +X towards +Z (same winding as a sphere).
	func grid(first: int, rows: int, cols: int) -> void:
		var row: int = cols + 1
		for r: int in rows:
			for s: int in cols:
				var i0: int = first + r * row + s
				var i2: int = i0 + row
				tri(i0, i2, i2 + 1)
				tri(i0, i2 + 1, i0 + 1)

	## Smooth normals for the vertices from [param v0] on, from the triangles from [param i0] on. Vertices at
	## the same position share one normal (closes the seams and poles of the grids).
	func smooth(v0: int, i0: int) -> void:
		var count: int = verts.size() - v0
		if count <= 0:
			return
		var acc: PackedVector3Array = PackedVector3Array()
		acc.resize(count)
		for t: int in range(i0, indices.size(), 3):
			var a: int = indices[t]
			var b: int = indices[t + 1]
			var c: int = indices[t + 2]
			var n: Vector3 = (verts[c] - verts[a]).cross(verts[b] - verts[a])
			acc[a - v0] += n
			acc[b - v0] += n
			acc[c - v0] += n
		var welded: Dictionary = {}
		var keys: Array[Vector3i] = []
		keys.resize(count)
		for i: int in count:
			var key: Vector3i = Vector3i((verts[v0 + i] * WELD_SCALE).round())
			keys[i] = key
			var sum: Vector3 = welded.get(key, Vector3.ZERO)
			welded[key] = sum + acc[i]
		for i: int in count:
			var n: Vector3 = welded[keys[i]]
			normals[v0 + i] = n.normalized() if n.length_squared() > 1e-24 else Vector3.UP

	func to_arrays() -> Array:
		var lin: PackedColorArray = PackedColorArray()
		lin.resize(colors.size())
		for i: int in colors.size():
			var up: float = clampf(normals[i].y * 0.5 + 0.5, 0.0, 1.0)
			var ao: float = lerpf(ao_down, 1.0, up)
			var c: Color = colors[i]
			lin[i] = Color(c.r * ao, c.g * ao, c.b * ao, 1.0).srgb_to_linear()
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = lin
		if with_uv:
			arrays[Mesh.ARRAY_TEX_UV] = uvs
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
var _boy: bool = false
var _joints: PackedVector3Array = PackedVector3Array()
var _surfaces: Array[SurfaceData] = []
var _head_center: Vector3 = Vector3.ZERO
var _head_radii: Vector3 = Vector3.ONE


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
		_matte_material.roughness = 0.8
		_matte_material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		_matte_material.rim_enabled = true
		_matte_material.rim = 0.18
		_matte_material.rim_tint = 0.6
	return _matte_material


## Shared detail material: silver metal and the emblem atlas (badge, patches), metalness from the atlas alpha.
static func get_metal_material() -> StandardMaterial3D:
	if _metal_material == null:
		var atlas: Texture2D = HumanEmblemAtlas.get_texture()
		_metal_material = StandardMaterial3D.new()
		_metal_material.vertex_color_use_as_albedo = true
		_metal_material.vertex_color_is_srgb = false
		_metal_material.albedo_texture = atlas
		_metal_material.metallic = 1.0
		_metal_material.metallic_texture = atlas
		_metal_material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
		_metal_material.roughness = 0.34
		_metal_material.emission_enabled = true
		_metal_material.emission = Color(0.15, 0.16, 0.18)
		_metal_material.emission_texture = atlas
		_metal_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return _metal_material


func _setup(look: HumanLook) -> void:
	_look = look
	_s = look.height_m / REFERENCE_HEIGHT_M
	_wx = lerpf(0.9, 1.18, look.build)
	_wz = lerpf(0.9, 1.3, look.build)
	_lr = lerpf(0.88, 1.18, look.build)
	_kh = 1.0
	_boy = look.age == HumanLook.Age.BOY
	if _boy:
		_kh = BOY_HEAD_SCALE
		_wx *= 0.88
		_wz *= 0.92
		_lr *= 0.84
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
	var k: float = _kh * _s
	_head_center = _hp(0.0, 1.655, -0.004)
	_head_radii = Vector3(0.09, 0.117, 0.104) * k


func _p(x: float, y: float, z: float) -> Vector3:
	return Vector3(x * _wx, y, z * _wz) * _s


## Head-space point: written in reference units around the head joint, scaled up for boys.
func _hp(x: float, y: float, z: float) -> Vector3:
	return _joints[Bone.HEAD] + Vector3(x, y - 1.56, z) * _kh * _s


func _build() -> ArrayMesh:
	var matte: SurfaceData = SurfaceData.new()
	matte.ao_down = AO_MATTE_DOWN
	var detail: SurfaceData = SurfaceData.new()
	detail.with_uv = true
	detail.ao_down = AO_DETAIL_DOWN
	_surfaces = [matte, detail]
	var look: HumanLook = _look
	var police: bool = look.is_police()
	var coat: bool = look.outfit == HumanLook.Outfit.LEATHER_COAT
	var jacket: bool = look.has_jacket or look.outfit == HumanLook.Outfit.DETECTIVE or coat
	var top: Color = look.jacket_color if jacket else look.shirt_color
	var sleeves_long: bool = look.long_sleeves or police or jacket
	var skin: Color = look.skin_tone
	_build_torso(top, police, jacket, coat, sleeves_long)
	_build_head(skin)
	_build_hair_and_hat(skin)
	var patches: bool = police and not coat and look.outfit != HumanLook.Outfit.DETECTIVE
	_build_arms(top, sleeves_long, skin, patches)
	_build_legs()
	if police:
		_build_police_gear(top, jacket, coat)
	_build_dress_details(police, jacket)
	var importer: ImporterMesh = ImporterMesh.new()
	for index: int in _surfaces.size():
		var surf: SurfaceData = _surfaces[index]
		if surf.verts.is_empty():
			continue
		var material: Material = get_metal_material() if index == SURFACE_METAL else get_matte_material()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, surf.to_arrays(), [], {}, material)
	importer.generate_lods(LOD_NORMAL_MERGE_DEG, LOD_NORMAL_SPLIT_DEG, [])
	return importer.get_mesh()


# --- torso -------------------------------------------------------------------------------------

func _build_torso(top: Color, police: bool, jacket: bool, coat: bool, sleeves_long: bool) -> void:
	var pants: Color = _look.pants_color
	var belly: float = 0.026 * clampf((_look.build - 0.45) / 0.55, 0.0, 1.0)
	if _boy:
		belly = 0.0
	var shirt_tucked: bool = police or sleeves_long
	var hem_y: float = 0.9 if jacket else (1.005 if shirt_tucked else 0.965)
	var grow: float = 1.035 if jacket else 1.0
	# Rings: y, half width, half depth, z offset (front is -Z).
	var ys: PackedFloat32Array = PackedFloat32Array([1.5, 1.476, 1.446, 1.418, 1.375, 1.31, 1.235, 1.16, 1.09,
			1.03, 0.975, 0.92, 0.875, 0.845])
	var hx: PackedFloat32Array = PackedFloat32Array([0.056, 0.114, 0.178, 0.2, 0.19, 0.178, 0.164, 0.153,
			0.152, 0.158, 0.166, 0.165, 0.145, 0.04])
	var hz: PackedFloat32Array = PackedFloat32Array([0.05, 0.074, 0.095, 0.107, 0.117, 0.12, 0.114, 0.107,
			0.106, 0.11, 0.115, 0.113, 0.1, 0.03])
	var zo: PackedFloat32Array = PackedFloat32Array([0.012, 0.012, 0.007, 0.002, -0.004, -0.007, -0.005, -0.002,
			0.0, 0.002, 0.004, 0.006, 0.006, 0.006])
	var rings_y: PackedFloat32Array = PackedFloat32Array()
	var rings_hx: PackedFloat32Array = PackedFloat32Array()
	var rings_hz: PackedFloat32Array = PackedFloat32Array()
	var rings_zo: PackedFloat32Array = PackedFloat32Array()
	var rings_col: PackedColorArray = PackedColorArray()
	for i: int in ys.size():
		var y: float = ys[i]
		var b: float = belly * clampf(1.0 - absf(y - 1.13) / 0.12, 0.0, 1.0)
		var g: float = grow if y > hem_y - 0.001 and y < 1.43 else 1.0
		var color: Color = top if y > hem_y else pants
		# A sharp colour seam where the shirt / jacket meets the trousers: two rings at the same height.
		if i > 0 and ys[i - 1] > hem_y and y <= hem_y:
			var t: float = (ys[i - 1] - hem_y) / (ys[i - 1] - y)
			var sx: float = lerpf(hx[i - 1], hx[i], t)
			var sz: float = lerpf(hz[i - 1], hz[i], t)
			var so: float = lerpf(zo[i - 1], zo[i], t)
			for pass_index: int in 2:
				rings_y.append(hem_y)
				rings_hx.append(sx * (grow if pass_index == 0 else 1.0))
				rings_hz.append(sz * (grow if pass_index == 0 else 1.0))
				rings_zo.append(so)
				rings_col.append(top if pass_index == 0 else pants)
		rings_y.append(y)
		rings_hx.append(hx[i] * g)
		rings_hz.append((hz[i] + b) * g)
		rings_zo.append(zo[i] - b * 0.8)
		rings_col.append(color)
	_loft(rings_y, rings_hx, rings_hz, rings_zo, rings_col)
	# Neck.
	_capsule(_p(0.0, 1.43, 0.008), _p(0.0, 1.6, 0.006), 0.05 * _lr * _s, 0.046 * _lr * _s, _look.skin_tone,
			Bone.NECK, 0.0, 0.92)
	# Collar.
	var collar: Color = top.lightened(0.07) if police else top.lightened(0.04)
	if jacket:
		collar = _look.shirt_color
	if police or sleeves_long or jacket:
		_band(_p(0.0, 1.452, 0.006), _p(0.0, 1.505, 0.008), 0.066 * _s, 0.06 * _s, collar, Bone.CHEST, 0.9)
		for sx: float in [-1.0, 1.0]:
			_box(Vector3(sx * 0.028 * _s, 1.462 * _s, -0.058 * _s), Vector3(0.045, 0.03, 0.006) * _s, collar,
					Bone.CHEST, false, Vector3(-18.0, 0.0, sx * 32.0))
	else:
		_band(_p(0.0, 1.462, 0.008), _p(0.0, 1.49, 0.008), 0.064 * _s, 0.06 * _s, top.darkened(0.12),
				Bone.CHEST, 0.92)
	if jacket:
		# Shirt showing between the open jacket fronts, the lapels and the pocket slits.
		var shirt_c: Color = _look.shirt_color
		# The shirt strip follows the chest and belly in short pieces (one flat box would sink into the curve).
		for i: int in JACKET_SHIRT_PIECES:
			var t: float = (float(i) + 0.5) / float(JACKET_SHIRT_PIECES)
			var py: float = lerpf(1.43, 0.97, t)
			var piece_h: float = (1.43 - 0.97) / float(JACKET_SHIRT_PIECES) + 0.004
			var pw: float = lerpf(0.075, 0.06, t)
			_box(Vector3(0.0, py * _s, _front_z(py) - 0.004 * _s), Vector3(pw, piece_h, 0.006) * _s, shirt_c,
					Bone.CHEST if py > 1.17 else Bone.SPINE)
		for sx: float in [-1.0, 1.0]:
			_box(Vector3(sx * 0.058 * _s, 1.33 * _s, _front_z(1.33) - 0.007 * _s), Vector3(0.045, 0.2, 0.008) * _s,
					top.darkened(0.18), Bone.CHEST, false, Vector3(0.0, 0.0, -sx * 14.0))
			_box(Vector3(sx * 0.1 * _wx * _s, 0.99 * _s, _front_z(0.99) - 0.006 * _s), Vector3(0.07, 0.008, 0.006) * _s,
					top.darkened(0.3), Bone.HIPS)
	elif sleeves_long and not police:
		# Shirt placket with buttons.
		_box(Vector3(0.0, 1.24 * _s, _front_z(1.24) - 0.003 * _s), Vector3(0.022, 0.42, 0.005) * _s,
				top.darkened(0.08), Bone.CHEST)
		for i: int in 4:
			var by: float = 1.4 - 0.095 * float(i)
			_disc(Vector3(0.0, by * _s, _front_z(by) - 0.006 * _s), 0.0055 * _s, 0.003 * _s, Vector3.BACK,
					top.darkened(0.35), Bone.CHEST, false, 6)
	if not police and shirt_tucked and not jacket:
		# Belt with a buckle.
		_band(_p(0.0, 0.99, 0.002), _p(0.0, 1.03, 0.002), 0.163 * _wx * _s, 0.161 * _wx * _s, CIVILIAN_BELT,
				Bone.HIPS, 0.112 / 0.163 * _wz / _wx, 1.012)
		_box(Vector3(0.0, 1.01 * _s, _front_z(1.01) - 0.008 * _s), Vector3(0.042, 0.03, 0.008) * _s, BUCKLE_GREY,
				Bone.HIPS)
	if coat or (_look.long_coat and jacket):
		_band(_p(0.0, 1.0, 0.004), _p(0.0, 0.62, 0.004), 0.178 * _wx * _s, 0.205 * _wx * _s, top, Bone.HIPS,
				0.8 * _wz / _wx)
	if police and not jacket:
		# Shirt front: placket and pocket flaps over the pockets.
		var dark: Color = top.darkened(0.25)
		_box(Vector3(0.0, 1.26 * _s, _front_z(1.26) - 0.003 * _s), Vector3(0.018, 0.36, 0.005) * _s, dark,
				Bone.CHEST)
		for sx: float in [-1.0, 1.0]:
			var px: float = sx * 0.088 * _wx * _s
			_box(Vector3(px, 1.318 * _s, _front_z(1.318) - 0.004 * _s), Vector3(0.078, 0.032, 0.007) * _s, dark,
					Bone.CHEST)
			_box(Vector3(px, 1.27 * _s, _front_z(1.27) - 0.002 * _s), Vector3(0.07, 0.07, 0.004) * _s,
					top.darkened(0.08), Bone.CHEST)


## Front surface z of the torso at height [param y] (reference units), for things stuck on the chest.
func _front_z(y: float) -> float:
	var t: float = clampf((y - 0.92) / (1.375 - 0.92), 0.0, 1.0)
	var depth: float = lerpf(0.113, 0.117, t) + 0.004 * sin(t * PI)
	return -(depth * _wz + 0.004) * _s


## Lofted torso: superellipse cross-sections from the top ring to the bottom ring. Bones blend from the hips
## through the spine to the chest by height.
func _loft(ys: PackedFloat32Array, hxs: PackedFloat32Array, hzs: PackedFloat32Array, zos: PackedFloat32Array,
		cols: PackedColorArray) -> void:
	var surf: SurfaceData = _surfaces[SURFACE_MATTE]
	var v0: int = surf.verts.size()
	var i0: int = surf.indices.size()
	var segs: int = TORSO_SEGMENTS
	var exponent: float = 0.82
	for r: int in ys.size():
		var y: float = ys[r]
		var bone_pair: Vector3 = _torso_bones(y)
		for s: int in segs + 1:
			var phi: float = TAU * float(s) / float(segs)
			var cx: float = _sgnpow(cos(phi), exponent)
			var cz: float = _sgnpow(sin(phi), exponent)
			var pos: Vector3 = Vector3(cx * hxs[r] * _wx, y, zos[r] * _wz + cz * hzs[r] * _wz) * _s
			surf.push(pos, Vector3.UP, cols[r], int(bone_pair.x), Vector2.ZERO, int(bone_pair.y), bone_pair.z)
	surf.grid(v0, ys.size() - 1, segs)
	surf.smooth(v0, i0)


## (bone, second bone, weight of the second) for a torso vertex at height [param y] (reference units).
func _torso_bones(y: float) -> Vector3:
	if y >= 1.27:
		return Vector3(Bone.CHEST, -1, 0.0)
	if y >= 1.17:
		return Vector3(Bone.SPINE, Bone.CHEST, clampf((y - 1.17) / 0.1, 0.0, 1.0) * 0.5)
	if y >= 1.08:
		return Vector3(Bone.SPINE, -1, 0.0)
	if y >= 0.99:
		return Vector3(Bone.HIPS, Bone.SPINE, clampf((y - 0.99) / 0.09, 0.0, 1.0))
	return Vector3(Bone.HIPS, -1, 0.0)


# --- head --------------------------------------------------------------------------------------

## Shape of the head for a unit direction [param u] (y up, -z = face): the offset from the head centre.
func _head_offset(u: Vector3) -> Vector3:
	var p: Vector3 = u * _head_radii
	var lower: float = clampf((0.05 - u.y) / 0.9, 0.0, 1.0)
	# Jaw narrows towards the chin, the face is flatter, the back of the neck goes in.
	p.x *= lerpf(1.0, 0.7, lower * lower)
	if u.z < 0.0:
		var front: float = clampf(-u.z, 0.0, 1.0)
		p.z *= lerpf(1.0, 0.93, front * front) + 0.05 * lower * front
		# Cheekbones.
		p.x *= 1.0 + 0.04 * clampf(1.0 - absf(u.y + 0.05) / 0.3, 0.0, 1.0) * front
	else:
		p.z *= lerpf(1.0, 0.82, lower)
	# Slightly flat crown.
	if u.y > 0.6:
		p.y *= lerpf(1.0, 0.96, (u.y - 0.6) / 0.4)
	return p


func _build_head(skin: Color) -> void:
	var surf: SurfaceData = _surfaces[SURFACE_MATTE]
	var v0: int = surf.verts.size()
	var i0: int = surf.indices.size()
	var stubble: bool = _look.beard == HumanLook.Beard.STUBBLE or _look.beard == HumanLook.Beard.SHORT
	var stubble_color: Color = skin.lerp(_look.hair_color, 0.42)
	for r: int in HEAD_RINGS + 1:
		var theta: float = PI * float(r) / float(HEAD_RINGS)
		for s: int in HEAD_SEGMENTS + 1:
			var phi: float = TAU * float(s) / float(HEAD_SEGMENTS)
			var u: Vector3 = Vector3(sin(theta) * cos(phi), cos(theta), sin(theta) * sin(phi))
			var color: Color = skin
			if stubble and u.y < -0.12 and u.z < 0.25:
				var lip_zone: bool = absf(u.x) < 0.3 and u.y > -0.42 and u.z < -0.6
				if not lip_zone:
					color = stubble_color
			surf.push(_head_center + _head_offset(u), Vector3.UP, color, Bone.HEAD)
	surf.grid(v0, HEAD_RINGS, HEAD_SEGMENTS)
	surf.smooth(v0, i0)
	var k: float = _kh * _s
	var hair: Color = _look.hair_color
	var brow_color: Color = hair if _look.hair_style != HumanLook.Hair.BALD else hair.lerp(skin, 0.35)
	for sx: float in [-1.0, 1.0]:
		var eye: Vector3 = _hp(sx * 0.034, 1.668, -0.081)
		# Socket shade, white, iris, pupil, upper lid.
		_ellipsoid(eye + Vector3(0.0, 0.002, 0.004) * k, Vector3(0.022, 0.014, 0.01) * k, skin.darkened(0.12),
				Bone.HEAD, false, 8, 5)
		_ellipsoid(eye, Vector3(0.0175, 0.0118, 0.0098) * k, EYE_WHITE, Bone.HEAD, false, 8, 5)
		_ellipsoid(eye + Vector3(0.0, 0.0, -0.007) * k, Vector3(0.0075, 0.0078, 0.004) * k, EYE_IRIS, Bone.HEAD,
				false, 8, 4)
		_ellipsoid(eye + Vector3(0.0, 0.0, -0.0095) * k, Vector3(0.0035, 0.0035, 0.002) * k, EYE_DARK, Bone.HEAD,
				false, 6, 3)
		_ellipsoid(eye + Vector3(0.0, 0.0075, -0.002) * k, Vector3(0.018, 0.005, 0.009) * k, skin.darkened(0.05),
				Bone.HEAD, false, 8, 4)
		# Brow.
		_blob(_hp(sx * 0.036, 1.693, -0.094), Vector3(0.022, 0.0055, 0.008) * k, brow_color, Bone.HEAD, 0.8,
				Vector3(0.0, sx * 8.0, -sx * 7.0), 8, 4)
		# Ear with an inner fold.
		var ear: Vector3 = _hp(sx * 0.087, 1.652, 0.008)
		_ellipsoid(ear, Vector3(0.012, 0.03, 0.02) * k, skin.darkened(0.04), Bone.HEAD, false, 8, 6,
				Vector3(-8.0, 0.0, sx * 6.0))
		_ellipsoid(ear + Vector3(sx * 0.005, 0.0, 0.002) * k, Vector3(0.006, 0.019, 0.011) * k, skin.darkened(0.2),
				Bone.HEAD, false, 6, 4, Vector3(-8.0, 0.0, sx * 6.0))
	# Nose: bridge, tip and wings.
	_capsule(_hp(0.0, 1.676, -0.093), _hp(0.0, 1.628, -0.108), 0.0085 * k, 0.012 * k, skin, Bone.HEAD, 0.0, 0.9,
			8, 2, 2)
	_ellipsoid(_hp(0.0, 1.627, -0.11), Vector3(0.0125, 0.011, 0.011) * k, skin.darkened(0.03), Bone.HEAD, false, 8, 5)
	for sx: float in [-1.0, 1.0]:
		_ellipsoid(_hp(sx * 0.012, 1.624, -0.102), Vector3(0.008, 0.007, 0.008) * k, skin.darkened(0.06), Bone.HEAD,
				false, 6, 4)
	# Lips and the mouth line.
	var lip: Color = skin.lerp(LIP_TINT, 0.45)
	_ellipsoid(_hp(0.0, 1.6045, -0.0985), Vector3(0.022, 0.0055, 0.008) * k, lip, Bone.HEAD, false, 10, 4)
	_ellipsoid(_hp(0.0, 1.5955, -0.0965), Vector3(0.019, 0.0065, 0.0085) * k, lip.lightened(0.04), Bone.HEAD, false,
			10, 4)
	_box(_hp(0.0, 1.6, -0.1045), Vector3(0.034, 0.0022, 0.004) * k, skin.darkened(0.5), Bone.HEAD)
	match _look.beard:
		HumanLook.Beard.SHORT:
			_shell_lower_face(_look.hair_color.lerp(skin, 0.22), 1.03)
			_blob(_hp(0.0, 1.614, -0.103), Vector3(0.026, 0.0065, 0.009) * k, _look.hair_color, Bone.HEAD, 0.8,
					Vector3.ZERO, 8, 4)
		HumanLook.Beard.MUSTACHE:
			_blob(_hp(0.0, 1.614, -0.103), Vector3(0.027, 0.0075, 0.01) * k, _look.hair_color, Bone.HEAD, 0.75,
					Vector3.ZERO, 8, 4)


## A beard: a shell over the lower face (jaw and chin), cut around the mouth.
func _shell_lower_face(color: Color, thickness: float) -> void:
	var surf: SurfaceData = _surfaces[SURFACE_MATTE]
	var v0: int = surf.verts.size()
	var i0: int = surf.indices.size()
	var rows: int = 6
	var cols: int = 14
	# Columns sweep from the right ear (+x) around the face (-z) to the left ear (-x).
	for r: int in rows + 1:
		var v: float = float(r) / float(rows)
		for c: int in cols + 1:
			var a: float = lerpf(0.0, -PI, float(c) / float(cols))
			# Sideburns start at the ear; on the cheeks the beard starts lower (below the cheekbones).
			var front: float = maxf(-sin(a), 0.0)
			var y: float = lerpf(lerpf(-0.05, -0.34, front * front), -0.97, v)
			var ring: float = sqrt(maxf(1.0 - y * y, 0.0))
			var u: Vector3 = Vector3(cos(a) * ring, y, sin(a) * ring)
			var t: float = thickness
			# The mouth stays clear: the shell dips under the skin there.
			if absf(u.x) < 0.3 and y > -0.52 and u.z < -0.55:
				t = 0.97
			if r == 0:
				t = lerpf(1.0, thickness, 0.3)
			surf.push(_head_center + _head_offset(u) * t, Vector3.UP, color, Bone.HEAD)
	# Columns run from +x to -x through -z: reversed winding against the sphere convention.
	var row: int = cols + 1
	for r: int in rows:
		for c: int in cols:
			var a0: int = v0 + r * row + c
			var a2: int = a0 + row
			surf.tri(a0, a2 + 1, a2)
			surf.tri(a0, a0 + 1, a2 + 1)
	surf.smooth(v0, i0)


## Hair: a shell over the skull that ends at a hairline (high on the forehead, above the ears, low at the back).
## [param bald_ring] = only the sides and the back (a bald man's fringe).
func _hair_shell(color: Color, thickness: float, bald_ring: bool, curly: bool) -> void:
	var surf: SurfaceData = _surfaces[SURFACE_MATTE]
	var v0: int = surf.verts.size()
	var i0: int = surf.indices.size()
	var rows: int = 9
	var cols: int = HEAD_SEGMENTS
	for r: int in rows + 1:
		var v: float = float(r) / float(rows)
		for c: int in cols + 1:
			var phi: float = TAU * float(c) / float(cols)
			var dx: float = cos(phi)
			var dz: float = sin(phi)
			var w_front: float = maxf(-dz, 0.0)
			var w_back: float = maxf(dz, 0.0)
			var w_side: float = absf(dx)
			var w_sum: float = w_front + w_back + w_side
			var line_y: float = (w_front * 0.5 + w_back * -0.5 + w_side * 0.08) / w_sum
			var top_theta: float = 0.0
			if bald_ring:
				top_theta = acos(clampf((w_front * 0.9 + w_back * 0.25 + w_side * 0.42) / w_sum, -0.99, 0.99))
			var end_theta: float = acos(clampf(line_y, -0.97, 0.97))
			var theta: float = lerpf(top_theta, end_theta, v)
			var u: Vector3 = Vector3(sin(theta) * dx, cos(theta), sin(theta) * dz)
			var t: float = thickness
			if curly:
				t += 0.03 * (sin(phi * 7.0) * sin(theta * 9.0))
			# Thin edges so the hairline and the fringe blend into the scalp.
			var edge: float = minf(v, 1.0 - v) if bald_ring else (1.0 - v)
			t = lerpf(1.004, t, clampf(edge * 4.0, 0.0, 1.0))
			surf.push(_head_center + _head_offset(u) * t, Vector3.UP, color, Bone.HEAD)
	surf.grid(v0, rows, cols)
	surf.smooth(v0, i0)


func _build_hair_and_hat(skin: Color) -> void:
	var k: float = _kh * _s
	var hair: Color = _look.hair_color
	var hat: HumanLook.Hat = _look.hat
	var style: HumanLook.Hair = _look.hair_style
	if hat != HumanLook.Hat.KNIT_CAP:
		match style:
			HumanLook.Hair.SHORT:
				_hair_shell(hair, 1.085 if _boy else 1.075, false, false)
			HumanLook.Hair.BUZZ:
				_hair_shell(skin.lerp(hair, 0.6), 1.025, false, false)
			HumanLook.Hair.CURLY:
				_hair_shell(hair, 1.11, false, true)
			HumanLook.Hair.BALD:
				_hair_shell(skin.lerp(hair, 0.7), 1.035, true, false)
	match hat:
		HumanLook.Hat.POLICE_CAP:
			var cap: Color = _look.hat_color
			_band(_hp(0.0, 1.716, 0.008), _hp(0.0, 1.758, 0.008), 0.104 * k, 0.107 * k, BELT_COLOR, Bone.HEAD, 1.04)
			_band(_hp(0.0, 1.754, 0.008), _hp(0.0, 1.806, 0.002), 0.107 * k, 0.126 * k, cap, Bone.HEAD, 1.05)
			_blob(_hp(0.0, 1.808, 0.002), Vector3(0.127, 0.016, 0.132) * k, cap.lightened(0.04), Bone.HEAD, 0.9,
					Vector3.ZERO, 16, 6)
			_blob(_hp(0.0, 1.729, -0.095), Vector3(0.09, 0.008, 0.058) * k, Color(0.015, 0.015, 0.02), Bone.HEAD,
					0.9, Vector3(-14.0, 0.0, 0.0), 12, 4)
			_box(_hp(0.0, 1.745, -0.111), Vector3(0.12, 0.0055, 0.005) * k, SILVER_COLOR, Bone.HEAD, true)
			_emblem_card(_hp(0.0, 1.781, -0.123), Vector3(0.0, 0.18, -1.0).normalized(), Vector3.UP,
					Vector2(0.044, 0.048) * k, HumanEmblemAtlas.Region.BADGE, Bone.HEAD, 0.0)
		HumanLook.Hat.FLAT_CAP:
			_blob(_hp(0.0, 1.744, -0.004), Vector3(0.115, 0.05, 0.125) * k, _look.hat_color, Bone.HEAD, 0.85,
					Vector3(-6.0, 0.0, 0.0), 14, 7)
			_blob(_hp(0.0, 1.728, -0.104), Vector3(0.074, 0.01, 0.045) * k, _look.hat_color.darkened(0.15),
					Bone.HEAD, 0.9, Vector3(-10.0, 0.0, 0.0), 10, 4)
		HumanLook.Hat.KNIT_CAP:
			_ellipsoid(_hp(0.0, 1.732, 0.008), Vector3(0.106, 0.09, 0.116) * k, _look.hat_color, Bone.HEAD,
					false, 14, 8)
			_band(_hp(0.0, 1.686, 0.008), _hp(0.0, 1.716, 0.008), 0.101 * k, 0.106 * k,
					_look.hat_color.lightened(0.08), Bone.HEAD, 1.1)
		HumanLook.Hat.BALL_CAP:
			_ellipsoid(_hp(0.0, 1.73, 0.006), Vector3(0.105, 0.078, 0.113) * k, _look.hat_color, Bone.HEAD, false,
					14, 8)
			_blob(_hp(0.0, 1.722, -0.118), Vector3(0.078, 0.008, 0.074) * k, _look.hat_color.darkened(0.12),
					Bone.HEAD, 0.9, Vector3(-8.0, 0.0, 0.0), 12, 4)
			_ellipsoid(_hp(0.0, 1.806, 0.006), Vector3(0.012, 0.006, 0.012) * k, _look.hat_color.darkened(0.2),
					Bone.HEAD, false, 6, 3)


# --- arms and legs -----------------------------------------------------------------------------

func _build_arms(top: Color, sleeves_long: bool, skin: Color, patches: bool) -> void:
	for side: int in 2:
		var sx: float = -1.0 if side == 0 else 1.0
		var upper: int = Bone.UPPER_ARM_L if side == 0 else Bone.UPPER_ARM_R
		var shoulder: Vector3 = _joints[upper]
		var elbow: Vector3 = _joints[upper + 1]
		var wrist: Vector3 = _joints[upper + 2]
		var r_sh: float = 0.056 * _lr * _s
		var r_el: float = 0.044 * _lr * _s
		var r_wr: float = 0.034 * _lr * _s
		# The upper arm's rounded top end is the shoulder (deltoid), no separate ball (no seam ring).
		var deltoid: Vector3 = shoulder + DELTOID_OFFSET * Vector3(-sx, 1.0, 1.0) * _s
		if sleeves_long:
			# One continuous sleeve over shoulder, elbow and wrist: the elbow rings are shared by both bones,
			# so a bent arm shades smoothly instead of showing two separate tubes.
			_limb(deltoid, elbow, wrist + Vector3(0.0, 0.02, 0.0) * _s, r_sh * 1.05, r_el * 1.01, r_wr * 1.05, top,
					upper, upper + 1)
			_band(wrist + Vector3(0.0, 0.052, 0.0) * _s, wrist + Vector3(0.0, 0.006, 0.0) * _s, r_wr * 1.16,
					r_wr * 1.16, top.darkened(0.14), upper + 1, 1.0)
		else:
			var sleeve_end: Vector3 = shoulder.lerp(elbow, 0.5)
			_limb(deltoid, elbow, wrist, r_sh, r_el, r_wr, skin, upper, upper + 1)
			# The sleeve is closed over the shoulder, so no gap shows between it and the shirt.
			_ellipsoid(deltoid, Vector3(r_sh * 1.1, r_sh * 1.12, r_sh * 1.1), top, upper, false, 12, 8)
			_band(deltoid, sleeve_end, r_sh * 1.1, r_sh * 1.06, top, upper, 1.0)
			_band(sleeve_end + Vector3(0.0, 0.012, 0.0) * _s, sleeve_end, r_sh * 1.08, r_sh * 1.08, top.darkened(0.1),
					upper, 1.0)
		_build_hand(wrist, sx, skin, upper + 2)
		if patches:
			# Police emblem patch high on the outside of the sleeve, sitting on the sleeve's real surface
			# (axis and radius of the sleeve at the patch height, tilted with the arm).
			var arm_top: Vector3 = deltoid
			var arm_bottom: Vector3 = elbow
			var r_top: float = r_sh * 1.05
			var r_bottom: float = r_el
			if not sleeves_long:
				arm_top = deltoid + Vector3(0.0, r_sh * 0.55, 0.0)
				arm_bottom = shoulder.lerp(elbow, 0.5)
				r_top = r_sh * 1.1
				r_bottom = r_sh * 1.06
			var patch_y: float = shoulder.y - PATCH_DROP_M * _s
			var t: float = clampf((arm_top.y - patch_y) / maxf(arm_top.y - arm_bottom.y, 0.001), 0.0, 1.0)
			var arm_r: float = lerpf(r_top, r_bottom, t)
			if sleeves_long:
				arm_r *= 1.0 + UPPER_ARM_BULGE * _bulge_shape(t, UPPER_ARM_BULGE_POS)
			arm_r += PATCH_LIFT_M * _s
			var arm_up: Vector3 = (arm_top - arm_bottom).normalized()
			var out: Vector3 = Vector3(sx, 0.0, 0.0)
			out = (out - arm_up * arm_up.dot(out)).normalized()
			var center: Vector3 = arm_top.lerp(arm_bottom, t) + out * arm_r
			_emblem_card(center, out, arm_up, Vector2(0.098, 0.106) * _s, HumanEmblemAtlas.Region.PATCH, upper,
					arm_r)


func _build_hand(wrist: Vector3, sx: float, skin: Color, bone: int) -> void:
	var k: float = _s * _lr
	_blob(wrist + Vector3(-sx * 0.002, -0.052, -0.004) * _s, Vector3(0.017, 0.05, 0.04) * k, skin, bone, 0.68,
			Vector3.ZERO, 10, 6)
	_blob(wrist + Vector3(-sx * 0.008, -0.118, -0.003) * _s, Vector3(0.0135, 0.044, 0.037) * k, skin, bone, 0.72,
			Vector3(0.0, 0.0, -sx * 12.0), 10, 6)
	# Finger grooves: thin darker strips on the back of the finger block.
	for i: int in 3:
		var fz: float = (-0.018 + 0.018 * float(i)) * k
		_box(wrist + Vector3(sx * 0.004 * _s, -0.122 * _s, fz - 0.003 * _s), Vector3(0.004, 0.05, 0.0018) * k,
				skin.darkened(0.22), bone, false, Vector3(0.0, 0.0, -sx * 12.0))
	_capsule(wrist + Vector3(-sx * 0.008, -0.03, -0.03) * _s, wrist + Vector3(-sx * 0.018, -0.088, -0.045) * _s,
			0.0135 * k, 0.0105 * k, skin, bone, 0.0, 1.0, 8, 2, 2)


func _build_legs() -> void:
	var pants: Color = _look.pants_color
	var shoes: Color = _look.shoes_color
	var light_shoes: bool = shoes.get_luminance() > 0.5
	var sole: Color = Color(0.92, 0.92, 0.9) if light_shoes else Color(0.03, 0.03, 0.03)
	for side: int in 2:
		var thigh: int = Bone.THIGH_L if side == 0 else Bone.THIGH_R
		var hip: Vector3 = _joints[thigh]
		var knee: Vector3 = _joints[thigh + 1]
		var ankle: Vector3 = _joints[thigh + 2]
		# One continuous trouser leg over hip, knee and ankle (the knee rings blend thigh and shin).
		_limb(hip + Vector3(0.0, 0.03, 0.0) * _s, knee, ankle + Vector3(0.0, 0.05, 0.0) * _s, 0.095 * _lr * _s,
				0.066 * _lr * _s, 0.058 * _lr * _s, pants, thigh, thigh + 1, LEG_BULGE, THIGH_BULGE_POS, LEG_BULGE,
				SHIN_BULGE_POS)
		# Trouser hem over the shoe.
		_band(ankle + Vector3(0.0, 0.09, 0.0) * _s, ankle + Vector3(0.0, 0.012, 0.0) * _s, 0.059 * _lr * _s,
				0.062 * _lr * _s, pants.darkened(0.06), thigh + 1, 1.0)
		# Shoe: upper, toe cap, sole, laces.
		var foot: int = thigh + 2
		_blob(Vector3(ankle.x, 0.052 * _s, ankle.z - 0.035 * _s), Vector3(0.047, 0.045, 0.118) * _s, shoes, foot,
				0.7, Vector3(4.0, 0.0, 0.0), 12, 7)
		_blob(Vector3(ankle.x, 0.04 * _s, ankle.z - 0.105 * _s), Vector3(0.045, 0.034, 0.055) * _s,
				shoes.lightened(0.05), foot, 0.8, Vector3.ZERO, 10, 6)
		_blob(Vector3(ankle.x, 0.011 * _s, ankle.z - 0.045 * _s), Vector3(0.051, 0.012, 0.135) * _s, sole, foot,
				0.45, Vector3.ZERO, 12, 5)
		if not light_shoes:
			_box(Vector3(ankle.x, 0.082 * _s, ankle.z - 0.075 * _s), Vector3(0.03, 0.006, 0.06) * _s,
					shoes.lightened(0.12), foot, false, Vector3(-28.0, 0.0, 0.0))


func _build_police_gear(top: Color, jacket: bool, coat: bool) -> void:
	# Silver badge (with the emblem) on the left chest, name tag on the right, radio on the left strap.
	var badge_y: float = 1.352
	_emblem_card(Vector3(-0.088 * _wx * _s, badge_y * _s, _front_z(badge_y) - 0.006 * _s), Vector3.FORWARD,
			Vector3.UP, Vector2(0.066, 0.074) * _s, HumanEmblemAtlas.Region.BADGE, Bone.CHEST, 0.0)
	_box(Vector3(0.088 * _wx * _s, 1.36 * _s, _front_z(1.36) - 0.005 * _s), Vector3(0.066, 0.016, 0.006) * _s,
			SILVER_COLOR, Bone.CHEST, true)
	if not coat:
		var radio: Vector3 = Vector3(-0.118 * _wx * _s, 1.415 * _s, _front_z(1.415) - 0.016 * _s)
		_blob(radio, Vector3(0.02, 0.036, 0.013) * _s, GEAR_COLOR, Bone.CHEST, 0.6, Vector3.ZERO, 8, 5)
		_capsule(radio + Vector3(0.008, 0.03, 0.0) * _s, radio + Vector3(0.008, 0.075, 0.0) * _s, 0.004 * _s,
				0.003 * _s, GEAR_COLOR, Bone.CHEST, 0.0, 1.0, 6, 1, 1)
	# Shoulder boards with silver rank stripes (or the full insignia of the player's rank).
	if _look.insignia_rank > 0:
		_build_insignia(top, jacket)
	elif not jacket:
		for sx: float in [-1.0, 1.0]:
			var board: Vector3 = Vector3(sx * 0.14 * _wx * _s, 1.444 * _s, 0.0)
			_box(board, Vector3(0.1 * _wx, 0.012, 0.056) * _s, top.darkened(0.3), Bone.CHEST, false,
					Vector3(0.0, 0.0, -sx * 14.0))
			for stripe: int in _look.rank_stripes:
				var offset: float = (float(stripe) - float(_look.rank_stripes - 1) * 0.5) * 0.02
				_box(board + Vector3(sx * (0.022 + offset), 0.004 + (0.022 + offset) * 0.25, 0.0) * _s,
						Vector3(0.008, 0.004, 0.05) * _s, SILVER_COLOR, Bone.CHEST, true, Vector3(0.0, 0.0, -sx * 14.0))
	if coat:
		return
	# Duty belt with buckle, holster, cuff case and pouches.
	var belt_dz: float = 0.118 / 0.166 * _wz / _wx
	_band(_p(0.0, 0.99, 0.004), _p(0.0, 1.05, 0.004), 0.171 * _wx * _s, 0.168 * _wx * _s, BELT_COLOR, Bone.HIPS,
			belt_dz)
	var belt_front: float = -0.171 * _wx * belt_dz * _s + 0.004 * _wz * _s
	_box(Vector3(0.0, 1.02 * _s, belt_front - 0.005 * _s), Vector3(0.05, 0.034, 0.01) * _s, SILVER_COLOR,
			Bone.HIPS, true)
	_blob(_p(0.182, 0.955, 0.025), Vector3(0.028, 0.085, 0.045) * _s, GEAR_COLOR, Bone.HIPS, 0.6, Vector3.ZERO, 8, 6)
	_blob(_p(0.18, 1.045, 0.035), Vector3(0.02, 0.026, 0.028) * _s, BELT_COLOR, Bone.HIPS, 0.6, Vector3.ZERO, 8, 4)
	_blob(Vector3(-0.118 * _wx * _s, 1.02 * _s, belt_front * 0.82), Vector3(0.026, 0.03, 0.02) * _s, GEAR_COLOR,
			Bone.HIPS, 0.55, Vector3(0.0, -30.0, 0.0), 8, 4)
	_blob(_p(-0.165, 1.02, 0.06), Vector3(0.022, 0.03, 0.03) * _s, GEAR_COLOR, Bone.HIPS, 0.55, Vector3.ZERO, 8, 4)
	if jacket:
		_emblem_card(Vector3(-0.07 * _wx * _s, 1.02 * _s, belt_front - 0.008 * _s), Vector3.FORWARD, Vector3.UP,
				Vector2(0.05, 0.055) * _s, HumanEmblemAtlas.Region.BADGE, Bone.HIPS, 0.0)


## The shoulder boards of the player's rank (HumanInsignia).
func _build_insignia(top: Color, jacket: bool) -> void:
	var pieces: Array = HumanInsignia.get_pieces(_look.insignia_rank)
	var lift: float = 1.452 if jacket else 1.446
	for sx: float in [-1.0, 1.0]:
		var tilt: Vector3 = Vector3(0.0, 0.0, -sx * 14.0)
		var board: Vector3 = Vector3(sx * 0.142 * _wx * _s, lift * _s, 0.0)
		_box(board, Vector3(0.112 * _wx, 0.014, 0.062) * _s, top.darkened(0.45), Bone.CHEST, false, tilt)
		if _look.gold_trim:
			_box(board, Vector3(0.118 * _wx, 0.011, 0.068) * _s, HumanInsignia.GOLD, Bone.CHEST, true, tilt)
		for index: int in pieces.size():
			var along: float = (float(index) - float(pieces.size() - 1) * 0.5) * 0.026
			var at: Vector3 = board + Vector3(sx * along, 0.009 - along * 0.25, 0.0) * _s
			var color: Color = HumanInsignia.GOLD if bool((pieces[index] as Array)[1]) else HumanInsignia.SILVER
			match (pieces[index] as Array)[0] as StringName:
				HumanInsignia.PIECE_STRIPE:
					_box(at, Vector3(0.011, 0.005, 0.054) * _s, color, Bone.CHEST, true, tilt)
				HumanInsignia.PIECE_STAR:
					for turn: float in [0.0, 45.0]:
						_box(at, Vector3(0.017, 0.006, 0.017) * _s, color, Bone.CHEST, true, Vector3(0.0, turn, -sx * 14.0))
				HumanInsignia.PIECE_LEAF:
					_blob(at, Vector3(0.008, 0.004, 0.02) * _s, color, Bone.CHEST, 1.0, tilt, 8, 4)
					for side: float in [-1.0, 1.0]:
						_blob(at + Vector3(side * 0.006, 0.0, 0.004) * _s, Vector3(0.005, 0.0035, 0.013) * _s, color, Bone.CHEST, 1.0, Vector3(0.0, side * 35.0, -sx * 14.0), 6, 3)
				HumanInsignia.PIECE_CROWN:
					_box(at + Vector3(0.0, 0.0, 0.01) * _s, Vector3(0.026, 0.008, 0.008) * _s, color, Bone.CHEST, true, tilt)
					for spike: float in [-1.0, 0.0, 1.0]:
						_box(at + Vector3(spike * 0.0095, 0.0, -0.004) * _s, Vector3(0.006, 0.008, 0.024) * _s, color, Bone.CHEST, true, tilt)


## Clothes from the wardrobe: gold cuffs and hat band, reflective stripes, medals, glasses and a watch.
func _build_dress_details(police: bool, jacket: bool) -> void:
	var k: float = _kh * _s
	if _look.gold_hat and _look.hat == HumanLook.Hat.POLICE_CAP:
		_band(_hp(0.0, 1.728, 0.008), _hp(0.0, 1.752, 0.008), 0.1065 * k, 0.109 * k, HumanInsignia.GOLD, Bone.HEAD, 1.045)
		_box(_hp(0.0, 1.735, -0.137), Vector3(0.11, 0.006, 0.02) * k, HumanInsignia.GOLD, Bone.HEAD, true, Vector3(-14.0, 0.0, 0.0))
	if _look.glasses_color.a > 0.0:
		var lens: Color = Color(0.02, 0.02, 0.025) if _look.sunglasses else Color(0.75, 0.82, 0.88)
		for sx: float in [-1.0, 1.0]:
			_box(_hp(sx * 0.031, 1.668, -0.101), Vector3(0.044, 0.03, 0.004) * k, _look.glasses_color, Bone.HEAD)
			_box(_hp(sx * 0.031, 1.668, -0.1035), Vector3(0.037, 0.023, 0.003) * k, lens, Bone.HEAD)
			_box(_hp(sx * 0.073, 1.672, -0.05), Vector3(0.004, 0.006, 0.1) * k, _look.glasses_color, Bone.HEAD)
		_box(_hp(0.0, 1.672, -0.103), Vector3(0.02, 0.005, 0.004) * k, _look.glasses_color, Bone.HEAD)
	for side: int in 2:
		var hand: int = Bone.HAND_L if side == 0 else Bone.HAND_R
		var wrist: Vector3 = _joints[hand]
		if side == 0 and _look.watch_color.a > 0.0:
			_band(wrist + Vector3(0.0, 0.012, 0.0) * _s, wrist + Vector3(0.0, -0.004, 0.0) * _s, 0.041 * _s, 0.041 * _s, Color(0.05, 0.05, 0.06), hand - 1, 1.0)
			_disc(wrist + Vector3(-0.043, 0.004, 0.0) * _s, 0.02 * _s, 0.008 * _s, Vector3.LEFT, _look.watch_color, hand - 1, true, 10)
		if _look.gold_trim:
			_band(wrist + Vector3(0.0, 0.055, 0.0) * _s, wrist + Vector3(0.0, 0.043, 0.0) * _s, 0.052 * _s, 0.052 * _s, HumanInsignia.GOLD, hand - 1, 1.0)
	if _look.reflective:
		var shine: Color = Color(0.86, 0.9, 0.82)
		for y: float in [1.2, 1.12]:
			_band(_p(0.0, y, 0.0), _p(0.0, y + 0.028, 0.0), 0.166 * _wx * _s, 0.168 * _wx * _s, shine, Bone.SPINE, 0.122 / 0.166 * _wz / _wx)
	if not police:
		return
	if _look.gold_trim:
		for i: int in 4:
			var by: float = 1.38 - 0.085 * float(i)
			_disc(Vector3(0.0, by * _s, _front_z(by) - 0.013 * _s), 0.009 * _s, 0.004 * _s, Vector3.BACK, HumanInsignia.GOLD, Bone.CHEST, true, 8)
	for index: int in _look.medals.size():
		var column: float = float(index % 3)
		var row: float = floorf(float(index) / 3.0)
		var y: float = 1.318 - row * 0.034
		var z: float = _front_z(y) - (0.016 if jacket else 0.008) * _s
		_box(Vector3((0.062 + column * 0.026) * _wx * _s, y * _s, z), Vector3(0.022, 0.012, 0.005) * _s, _look.medals[index], Bone.CHEST)
		_disc(Vector3((0.062 + column * 0.026) * _wx * _s, (y - 0.014) * _s, z), 0.008 * _s, 0.004 * _s, Vector3.BACK, HumanInsignia.GOLD, Bone.CHEST, true, 8)


# --- primitives -------------------------------------------------------------------------------

static func _sgnpow(v: float, e: float) -> float:
	return signf(v) * pow(absf(v), e)


func _ellipsoid(center: Vector3, radii: Vector3, color: Color, bone: int, metal: bool = false,
		segments: int = SPHERE_SEGMENTS, rings: int = SPHERE_RINGS, rot_deg: Vector3 = Vector3.ZERO) -> void:
	_blob(center, radii, color, bone, 1.0, rot_deg, segments, rings, metal)


## Superellipsoid (exponent 1 = ellipsoid, smaller = boxier) with smooth normals.
func _blob(center: Vector3, radii: Vector3, color: Color, bone: int, exponent: float = 1.0,
		rot_deg: Vector3 = Vector3.ZERO, segments: int = SPHERE_SEGMENTS, rings: int = SPHERE_RINGS,
		metal: bool = false) -> void:
	var surf: SurfaceData = _surfaces[SURFACE_METAL if metal else SURFACE_MATTE]
	var basis: Basis = Basis.from_euler(rot_deg * (PI / 180.0))
	var v0: int = surf.verts.size()
	var i0: int = surf.indices.size()
	var uv: Vector2 = HumanEmblemAtlas.UV_PLAIN
	for r: int in rings + 1:
		var theta: float = PI * float(r) / float(rings)
		var st: float = _sgnpow(sin(theta), exponent)
		var ct: float = _sgnpow(cos(theta), exponent)
		for s: int in segments + 1:
			var phi: float = TAU * float(s) / float(segments)
			var unit: Vector3 = Vector3(st * _sgnpow(cos(phi), exponent), ct, st * _sgnpow(sin(phi), exponent))
			surf.push(center + basis * (unit * radii), Vector3.UP, color, bone, uv)
	surf.grid(v0, rings, segments)
	surf.smooth(v0, i0)


## Tapered capsule from [param a] (radius ra) to [param b] (radius rb) with rounded ends and a muscle bulge
## ([param bulge] of the radius, peaking at [param bulge_pos] along a -> b); [param depth] squashes front-to-back.
## Continuous tube over two bones: rounded top at [param p0] (upper arm, [param bone_a]), elbow rings at
## [param p1] blended between both bones, rounded end at [param p2] ([param bone_b]). Same ring layout and
## winding as [method _capsule] (rows from the [param p2] end to the [param p0] end).
func _limb(p0: Vector3, p1: Vector3, p2: Vector3, r0: float, r1: float, r2: float, color: Color, bone_a: int,
		bone_b: int, bulge_a: float = UPPER_ARM_BULGE, pos_a: float = UPPER_ARM_BULGE_POS,
		bulge_b: float = FOREARM_BULGE, pos_b: float = FOREARM_BULGE_POS) -> void:
	var surf: SurfaceData = _surfaces[SURFACE_MATTE]
	var len_a: float = p0.distance_to(p1)
	var len_b: float = p1.distance_to(p2)
	if len_a < 0.0001 or len_b < 0.0001:
		return
	var dir_a: Vector3 = (p1 - p0) / len_a
	var dir_b: Vector3 = (p2 - p1) / len_b
	var blend: float = ELBOW_BLEND_HALF_M * _s
	var cap_len: float = 0.75
	var centers: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var dirs: PackedVector3Array = PackedVector3Array()
	var forearm_w: PackedFloat32Array = PackedFloat32Array()
	# Bottom cap beyond p2 (forearm bone only).
	for r: int in LIMB_CAP_RINGS:
		var ang: float = float(r) / float(LIMB_CAP_RINGS) * PI * 0.5
		centers.append(p2 + dir_b * r2 * cap_len * cos(ang))
		radii.append(r2 * sin(ang))
		dirs.append(dir_b)
		forearm_w.append(1.0)
	# Forearm rings from p2 up to the elbow, then the upper arm from the elbow up to p0 (arm length positions
	# measured from the elbow: negative above it).
	var ts_b: Array[float] = [minf(blend / len_b, 0.5)]
	for k: int in LIMB_RINGS_LOWER + 1:
		ts_b.append(float(k) / float(LIMB_RINGS_LOWER))
	for t: float in _descending_unique(ts_b):
		centers.append(p1.lerp(p2, t))
		radii.append(lerpf(r1, r2, t) * (1.0 + bulge_b * _bulge_shape(t, pos_b)))
		dirs.append(dir_b if t > 0.0 else (dir_a + dir_b).normalized())
		forearm_w.append(smoothstep(-blend, blend, t * len_b))
	var ts_a: Array[float] = [maxf(1.0 - blend / len_a, 0.5)]
	for k: int in LIMB_RINGS_UPPER:
		ts_a.append(float(k) / float(LIMB_RINGS_UPPER))
	for t: float in _descending_unique(ts_a):
		centers.append(p0.lerp(p1, t))
		radii.append(lerpf(r0, r1, t) * (1.0 + bulge_a * _bulge_shape(t, pos_a)))
		dirs.append(dir_a)
		forearm_w.append(smoothstep(-blend, blend, -(1.0 - t) * len_a))
	# Rounded top beyond p0 (upper arm bone only).
	for r: int in range(1, LIMB_CAP_RINGS + 1):
		var ang: float = float(r) / float(LIMB_CAP_RINGS) * PI * 0.5
		centers.append(p0 - dir_a * r0 * cap_len * sin(ang))
		radii.append(r0 * cos(ang))
		dirs.append(dir_a)
		forearm_w.append(0.0)
	var v0: int = surf.verts.size()
	var i0: int = surf.indices.size()
	var uv: Vector2 = HumanEmblemAtlas.UV_PLAIN
	for r: int in centers.size():
		var up: Vector3 = dirs[r]
		var side: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
		var x_axis: Vector3 = (side - up * side.dot(up)).normalized()
		var z_axis: Vector3 = x_axis.cross(up)
		var w: float = forearm_w[r]
		var main_bone: int = bone_b if w >= 0.5 else bone_a
		var other_bone: int = bone_a if w >= 0.5 else bone_b
		var other_w: float = 1.0 - w if w >= 0.5 else w
		for seg: int in LIMB_SEGMENTS + 1:
			var phi: float = TAU * float(seg) / float(LIMB_SEGMENTS)
			var pos: Vector3 = centers[r] + x_axis * (cos(phi) * radii[r]) + z_axis * (sin(phi) * radii[r])
			surf.push(pos, Vector3.UP, color, main_bone, uv, other_bone, other_w)
	surf.grid(v0, centers.size() - 1, LIMB_SEGMENTS)
	surf.smooth(v0, i0)


## [param values] sorted from the largest to the smallest, without values closer than a few percent.
static func _descending_unique(values: Array[float]) -> Array[float]:
	var sorted_values: Array[float] = values.duplicate()
	sorted_values.sort()
	sorted_values.reverse()
	var out: Array[float] = []
	for v: float in sorted_values:
		if out.is_empty() or out[out.size() - 1] - v > LIMB_RING_MIN_STEP:
			out.append(v)
	return out


## Bulge profile of [method _capsule] at [param t] (0 at the start, 1 at the end): 0 at both ends, 1 at
## [param bulge_pos].
static func _bulge_shape(t: float, bulge_pos: float) -> float:
	if t >= bulge_pos:
		return cos(clampf((t - bulge_pos) / maxf(1.0 - bulge_pos, 0.001), 0.0, 1.0) * PI * 0.5)
	return sin(clampf(t / maxf(bulge_pos, 0.001), 0.0, 1.0) * PI * 0.5)


func _capsule(a: Vector3, b: Vector3, ra: float, rb: float, color: Color, bone: int, bulge: float = 0.0,
		depth: float = 1.0, segments: int = LIMB_SEGMENTS, body_rings: int = 4, cap_rings: int = 3,
		bulge_pos: float = 0.5, metal: bool = false) -> void:
	var surf: SurfaceData = _surfaces[SURFACE_METAL if metal else SURFACE_MATTE]
	var axis: Vector3 = b - a
	var length: float = axis.length()
	if length < 0.0001:
		return
	var up: Vector3 = axis / length
	var side: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
	var x_axis: Vector3 = (side - up * side.dot(up)).normalized()
	var z_axis: Vector3 = x_axis.cross(up)
	var v0: int = surf.verts.size()
	var i0: int = surf.indices.size()
	var uv: Vector2 = HumanEmblemAtlas.UV_PLAIN
	var cap_len: float = 0.75
	# Rows from the top (b) to the bottom (a): top cap, body, bottom cap.
	var row_centers: PackedVector3Array = PackedVector3Array()
	var row_radii: PackedFloat32Array = PackedFloat32Array()
	for r: int in cap_rings:
		var ang: float = float(r) / float(cap_rings) * PI * 0.5
		row_centers.append(b + up * rb * cap_len * cos(ang))
		row_radii.append(rb * sin(ang))
	for r: int in body_rings + 1:
		var t: float = 1.0 - float(r) / float(body_rings)
		var radius: float = lerpf(ra, rb, t)
		var shape: float = _bulge_shape(t, bulge_pos)
		row_centers.append(a.lerp(b, t))
		row_radii.append(radius * (1.0 + bulge * shape))
	for r: int in range(1, cap_rings + 1):
		var ang: float = float(r) / float(cap_rings) * PI * 0.5
		row_centers.append(a - up * ra * cap_len * sin(ang))
		row_radii.append(ra * cos(ang))
	for r: int in row_centers.size():
		var origin: Vector3 = row_centers[r]
		var radius: float = row_radii[r]
		for s: int in segments + 1:
			var phi: float = TAU * float(s) / float(segments)
			var pos: Vector3 = origin + x_axis * (cos(phi) * radius) + z_axis * (sin(phi) * radius * depth)
			surf.push(pos, Vector3.UP, color, bone, uv)
	surf.grid(v0, row_centers.size() - 1, segments)
	surf.smooth(v0, i0)


## Open tube (a cloth band: collar, cuff, belt, hem, cap band) from [param a] to [param b]; [param depth]
## squashes front-to-back, [param flare] widens it a little (so it sits on top of what it wraps).
func _band(a: Vector3, b: Vector3, ra: float, rb: float, color: Color, bone: int, depth: float = 1.0,
		flare: float = 1.0) -> void:
	var surf: SurfaceData = _surfaces[SURFACE_MATTE]
	var axis: Vector3 = b - a
	var length: float = axis.length()
	if length < 0.0001:
		return
	var up: Vector3 = axis / length
	var side: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
	var x_axis: Vector3 = (side - up * side.dot(up)).normalized()
	var z_axis: Vector3 = x_axis.cross(up)
	var v0: int = surf.verts.size()
	var i0: int = surf.indices.size()
	var segs: int = LIMB_SEGMENTS + 4
	# Rows: top lip (b, slightly inside), b, a, bottom lip (a, slightly inside) - rounded edges.
	var centers: Array[Vector3] = [b, b, a, a]
	var radii: PackedFloat32Array = PackedFloat32Array([rb * 0.94 * flare, rb * flare, ra * flare, ra * 0.94 * flare])
	for r: int in 4:
		for s: int in segs + 1:
			var phi: float = TAU * float(s) / float(segs)
			var pos: Vector3 = centers[r] + x_axis * (cos(phi) * radii[r]) + z_axis * (sin(phi) * radii[r] * depth)
			surf.push(pos, Vector3.UP, color, bone)
	surf.grid(v0, 3, segs)
	surf.smooth(v0, i0)


## Emblem card on the detail surface (shoulder patch / badge), cut to the shape's outline: [param size] metres
## (the whole atlas region), facing [param normal]; [param bend_radius] > 0 wraps it around a vertical cylinder
## (a sleeve). A dark back face keeps it solid from behind.
func _emblem_card(center: Vector3, normal: Vector3, up: Vector3, size: Vector2, region: HumanEmblemAtlas.Region,
		bone: int, bend_radius: float) -> void:
	var surf: SurfaceData = _surfaces[SURFACE_METAL]
	var n: Vector3 = normal.normalized()
	var right: Vector3 = up.cross(n).normalized()
	var true_up: Vector3 = n.cross(right).normalized()
	var rect: Rect2 = HumanEmblemAtlas.UV_PATCH if region == HumanEmblemAtlas.Region.PATCH \
			else HumanEmblemAtlas.UV_BADGE
	var outline: PackedVector2Array = HumanEmblemAtlas.get_outline(region)
	var points: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
	points.append_array(outline)
	var count: int = outline.size()
	for layer: int in 2:
		var back: bool = layer == 1
		var first: int = surf.verts.size()
		for q: Vector2 in points:
			var x: float = q.x * size.x
			var offset: Vector3 = right * x
			var vn: Vector3 = n
			if bend_radius > 0.0:
				var ang: float = x / bend_radius
				offset = right * (bend_radius * sin(ang)) + n * (bend_radius * cos(ang) - bend_radius)
				vn = (n * cos(ang) + right * sin(ang)).normalized()
			var pos: Vector3 = center + offset + true_up * (q.y * size.y)
			if back:
				surf.push(pos - vn * 0.0015, -vn, GEAR_COLOR, bone, HumanEmblemAtlas.UV_PLAIN)
			else:
				var uv: Vector2 = rect.position + Vector2(q.x + 0.5, 0.5 - q.y) * rect.size
				surf.push(pos, vn, TEXTURE_WHITE, bone, uv)
		var face_n: Vector3 = -n if back else n
		for i: int in count:
			var a: int = first
			var b: int = first + 1 + i
			var c: int = first + 1 + (i + 1) % count
			# Outward = (c - a) x (b - a) must point along the face normal (clockwise front faces).
			var tri_n: Vector3 = (surf.verts[c] - surf.verts[a]).cross(surf.verts[b] - surf.verts[a])
			if tri_n.dot(face_n) >= 0.0:
				surf.tri(a, b, c)
			else:
				surf.tri(a, c, b)


## Flat disc (a short tube) facing [param normal].
func _disc(center: Vector3, radius: float, thickness: float, normal: Vector3, color: Color, bone: int,
		metal: bool = false, segments: int = 8) -> void:
	var n: Vector3 = normal.normalized()
	_capsule(center - n * thickness * 0.5, center + n * thickness * 0.5, radius, radius, color, bone, 0.0, 1.0,
			segments, 1, 1, 0.5, metal)


func _box(center: Vector3, size: Vector3, color: Color, bone: int, metal: bool = false,
		rot_deg: Vector3 = Vector3.ZERO) -> void:
	var surf: SurfaceData = _surfaces[SURFACE_METAL if metal else SURFACE_MATTE]
	var basis: Basis = Basis.from_euler(rot_deg * (PI / 180.0))
	var h: Vector3 = size * 0.5
	var uv: Vector2 = HumanEmblemAtlas.UV_PLAIN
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
			var index: int = surf.push(center + basis * (corner * h), basis * n, color, bone, uv)
			if first < 0:
				first = index
		surf.tri(first, first + 1, first + 2)
		surf.tri(first, first + 2, first + 3)

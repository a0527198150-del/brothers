class_name PropCatalog
extends RefCounted
## Every small thing that stands in the streets, by kind: its mesh (made in code once, one surface), how far it is
## drawn, and its collision. Chunks store only kind + place; ChunkCooker merges the small props of each 62.5 m
## square into one mesh and gives trees a MultiMesh per kind.
## New kind: one entry in DEFS + one branch in _build().

const GROUP_SMALL: int = 0   # merged per sub tile, ends at the small-detail distance
const GROUP_LARGE: int = 1   # merged per sub tile, visible as far as the lamps
const GROUP_TREE: int = 2    # MultiMesh per kind, foliage material, simple mesh far away

## kind -> [group, collision ([] none, [radius, height] pole, [x, y, z] box)]
const DEFS: Dictionary[StringName, Array] = {
	&"hydrant": [0, [0.2, 0.7]], &"trash_can": [0, [0.33, 0.95]], &"mailbox": [0, [0.55, 1.3, 0.6]],
	&"news_box": [0, [0.5, 1.1, 0.45]], &"meter": [0, []], &"bench": [0, [1.8, 0.5, 0.6]],
	&"planter": [0, [1.4, 0.7, 1.4]], &"bollard": [0, [0.12, 0.9]], &"cone": [0, []],
	&"stop_sign": [1, [0.05, 2.6]], &"bus_stop": [1, [3.6, 2.5, 0.25]], &"barrier": [1, [3.0, 0.85, 0.5]],
	&"dumpster": [1, [2.2, 1.4, 1.3]], &"power_pole": [1, [0.18, 9.0]], &"flagpole": [1, [0.08, 9.0]],
	&"crates": [0, [1.5, 1.2, 1.2]], &"pallets": [0, [1.2, 0.9, 1.0]], &"barrel": [0, [0.32, 0.9]],
	&"tires": [0, [0.45, 0.9]], &"table_umbrella": [0, [0.5, 1.0]], &"picnic_table": [0, [1.8, 0.75, 1.5]],
	&"hay_bale": [1, [0.9, 1.4]], &"no_parking": [0, []], &"road_work": [1, [2.4, 1.6, 0.4]],
	&"kiosk": [1, [2.4, 2.6, 2.0]], &"cable_drum": [1, [1.5, 1.5, 1.0]], &"sign_post": [0, []],
	&"clothes_line": [1, []], &"fountain_small": [1, [1.6, 0.8]], &"gate_post": [1, [0.7, 2.4, 0.7]],
	&"tree_round": [2, [0.25, 3.0]], &"tree_street": [2, [0.18, 3.0]], &"tree_tall": [2, [0.3, 4.0]],
	&"cypress": [2, [0.3, 4.0]], &"pine": [2, [0.3, 5.0]], &"bush": [2, []], &"hedge": [2, [2.0, 1.2, 0.8]],
	&"palm": [2, [0.22, 5.0]], &"tree_bare": [2, [0.25, 3.0]],
}

static var _meshes: Dictionary = {}


static func has_kind(kind: StringName) -> bool:
	return DEFS.has(kind)


static func group_of(kind: StringName) -> int:
	return int(DEFS[kind][0]) if DEFS.has(kind) else GROUP_SMALL


## [] = none, [radius, height] = pole, [x, y, z] = box standing on the ground.
static func collision_of(kind: StringName) -> Array:
	return DEFS[kind][1] if DEFS.has(kind) else []


static func is_tree(kind: StringName) -> bool:
	return group_of(kind) == GROUP_TREE


## Shared mesh of [param kind]; [param far] = the simple version (trees only).
static func mesh_of(kind: StringName, far: bool = false) -> ArrayMesh:
	var key: StringName = StringName(String(kind) + ("_far" if far else ""))
	if _meshes.has(key):
		return _meshes[key]
	var m: ArrayMesh = _tree(kind, far) if is_tree(kind) else _build(kind)
	_meshes[key] = m
	return m


## An open umbrella (origin = the hand that holds it); white canopy, so the instance colour dyes it.
static func umbrella_mesh() -> ArrayMesh:
	if not _meshes.has(&"umbrella"):
		var before: bool = WorldMeshBuilder.capture
		WorldMeshBuilder.capture = false
		var mb: WorldMeshBuilder = WorldMeshBuilder.new()
		mb.add_cylinder(&"wire", Vector3(0.0, -0.12, 0.0), 0.012, 0.012, 0.86, 5)
		mb.add_cylinder(&"barrier_white", Vector3(0.0, 0.5, 0.0), 0.56, 0.3, 0.12, 9)
		mb.add_cylinder(&"barrier_white", Vector3(0.0, 0.62, 0.0), 0.3, 0.02, 0.07, 9)
		WorldMeshBuilder.capture = before
		_meshes[&"umbrella"] = KitMesh.merge(mb)
	return _meshes[&"umbrella"]


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _build(kind: StringName) -> ArrayMesh:
	var before: bool = WorldMeshBuilder.capture
	WorldMeshBuilder.capture = false
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	match kind:
		&"hydrant":
			mb.add_cylinder(&"hydrant", Vector3.ZERO, 0.17, 0.17, 0.08, 8)
			mb.add_cylinder(&"hydrant", Vector3(0.0, 0.08, 0.0), 0.13, 0.12, 0.5, 8)
			mb.add_cylinder(&"hydrant", Vector3(0.0, 0.58, 0.0), 0.15, 0.06, 0.16, 8)
			mb.add_box(&"hydrant", _at(0.0, 0.42, 0.0), Vector3(0.42, 0.1, 0.1))
			mb.add_box(&"hydrant", _at(0.0, 0.42, 0.12), Vector3(0.12, 0.12, 0.12))
		&"trash_can":
			mb.add_cylinder(&"trash_can", Vector3.ZERO, 0.3, 0.33, 0.95, 10)
			mb.add_cylinder(&"metal_grey", Vector3(0.0, 0.95, 0.0), 0.35, 0.3, 0.06, 10)
		&"mailbox":
			for lx: float in [-0.2, 0.2]:
				for lz: float in [-0.2, 0.2]:
					mb.add_box(&"metal_dark", _at(lx, 0.15, lz), Vector3(0.05, 0.3, 0.05))
			mb.add_box(&"mailbox", _at(0.0, 0.72, 0.0), Vector3(0.5, 0.85, 0.52), Color.WHITE, false)
			mb.add_cylinder(&"mailbox", Vector3(0.0, 1.145, -0.26), 0.25, 0.25, 0.52, 10, Basis(Vector3.RIGHT, PI * 0.5))
		&"news_box":
			mb.add_box(&"metal_dark", _at(0.0, 0.2, 0.0), Vector3(0.05, 0.4, 0.05))
			mb.add_box(&"news_box", _at(0.0, 0.75, 0.0), Vector3(0.45, 0.7, 0.4), Color.WHITE, false)
			mb.add_box(&"car_glass", _at(0.0, 0.85, 0.205), Vector3(0.34, 0.3, 0.01))
		&"meter":
			mb.add_cylinder(&"metal_grey", Vector3.ZERO, 0.04, 0.04, 1.1, 6)
			mb.add_box(&"metal_grey", _at(0.0, 1.25, 0.0), Vector3(0.2, 0.32, 0.14))
			mb.add_box(&"car_glass", _at(0.0, 1.3, 0.071), Vector3(0.12, 0.1, 0.01))
		&"bench":
			for z: float in [-0.16, 0.0, 0.16]:
				mb.add_box(&"wood_light", _at(0.0, 0.45, z), Vector3(1.8, 0.05, 0.13), Color.WHITE, false)
			for y: float in [0.62, 0.8]:
				mb.add_box(&"wood_light", Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0.0, y, -0.27)), Vector3(1.8, 0.13, 0.04))
			for x: float in [-0.75, 0.75]:
				mb.add_box(&"iron_black", _at(x, 0.22, 0.0), Vector3(0.06, 0.44, 0.44))
				mb.add_box(&"iron_black", Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(x, 0.66, -0.25)), Vector3(0.06, 0.5, 0.05))
		&"planter":
			mb.add_box(&"concrete_light", _at(0.0, 0.3, 0.0), Vector3(1.4, 0.6, 1.4))
			mb.add_box(&"door_wood", _at(0.0, 0.59, 0.0), Vector3(1.2, 0.04, 1.2))
			mb.add_sphere(&"hedge", Vector3(0.0, 0.85, 0.0), Vector3(0.62, 0.42, 0.62), 4, 7)
		&"bollard":
			mb.add_cylinder(&"iron_black", Vector3.ZERO, 0.1, 0.09, 0.85, 8)
			mb.add_cylinder(&"barrier_white", Vector3(0.0, 0.68, 0.0), 0.097, 0.097, 0.08, 8)
		&"cone":
			mb.add_box(&"container_orange", _at(0.0, 0.02, 0.0), Vector3(0.36, 0.04, 0.36))
			mb.add_cylinder(&"container_orange", Vector3(0.0, 0.04, 0.0), 0.14, 0.03, 0.62, 8)
			mb.add_cylinder(&"barrier_white", Vector3(0.0, 0.28, 0.0), 0.103, 0.08, 0.14, 8, Basis.IDENTITY, Color.WHITE, false)
		&"stop_sign":
			mb.add_cylinder(&"metal_grey", Vector3.ZERO, 0.035, 0.035, 2.75, 6)
			mb.add_cylinder(&"barrier_white", Vector3(0.0, 2.3, 0.035), 0.4, 0.4, 0.02, 8, Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.BACK, PI / 8.0))
			mb.add_cylinder(&"paint_red", Vector3(0.0, 2.3, 0.045), 0.36, 0.36, 0.02, 8, Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.BACK, PI / 8.0))
		&"bus_stop":
			for x: float in [-1.7, 1.7]:
				mb.add_box(&"steel_grey", _at(x, 1.2, -0.55), Vector3(0.08, 2.4, 0.08))
				mb.add_box(&"steel_grey", _at(x, 1.2, 0.55), Vector3(0.08, 2.4, 0.08))
			mb.add_box(&"steel_grey", _at(0.0, 2.45, 0.0), Vector3(3.8, 0.1, 1.5))
			mb.add_box(&"window_dark", _at(0.0, 1.35, -0.58), Vector3(3.3, 1.6, 0.03), Color(2.2, 2.4, 2.6))
			mb.add_box(&"wood_light", _at(-0.3, 0.48, -0.3), Vector3(2.2, 0.06, 0.4), Color.WHITE, false)
			mb.add_box(&"steel_grey", _at(-0.3, 0.24, -0.3), Vector3(0.1, 0.46, 0.3))
			mb.add_cylinder(&"steel_yellow", Vector3(2.2, 0.0, 0.6), 0.05, 0.05, 2.9, 6)
			mb.add_box(&"steel_yellow", _at(2.2, 2.65, 0.6), Vector3(0.6, 0.6, 0.05))
		&"barrier":
			mb.add_box(&"concrete_light", _at(0.0, 0.14, 0.0), Vector3(3.0, 0.28, 0.6))
			mb.add_box(&"concrete_light", _at(0.0, 0.55, 0.0), Vector3(3.0, 0.62, 0.24))
			for x: float in [-1.0, 0.0, 1.0]:
				mb.add_box(&"paint_red", _at(x, 0.62, 0.0), Vector3(0.5, 0.22, 0.26))
		&"dumpster":
			mb.add_box(&"container_green", _at(0.0, 0.7, 0.0), Vector3(2.2, 1.1, 1.2), Color.WHITE, false)
			mb.add_box(&"iron_black", Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0.0, 1.3, 0.0)), Vector3(2.24, 0.08, 1.26))
			for x: float in [-0.8, 0.0, 0.8]:
				mb.add_box(&"container_green", _at(x, 0.7, 0.62), Vector3(0.1, 1.0, 0.06), Color(0.8, 0.8, 0.8))
		&"power_pole":
			mb.add_cylinder(&"wood_dark", Vector3.ZERO, 0.17, 0.12, 9.6, 8)
			mb.add_box(&"wood_dark", _at(0.0, 8.9, 0.0), Vector3(2.4, 0.14, 0.12))
			mb.add_box(&"wood_dark", _at(0.0, 8.2, 0.0), Vector3(1.6, 0.12, 0.1))
			for x: float in [-1.1, -0.45, 0.45, 1.1]:
				mb.add_cylinder(&"barrier_white", Vector3(x, 8.97, 0.0), 0.05, 0.04, 0.16, 6)
			mb.add_cylinder(&"steel_grey", Vector3(0.28, 7.1, 0.0), 0.2, 0.2, 0.7, 8)
		&"flagpole":
			mb.add_cylinder(&"steel_grey", Vector3.ZERO, 0.07, 0.04, 9.0, 8)
			mb.add_sphere(&"brass", Vector3(0.0, 9.05, 0.0), Vector3(0.09, 0.09, 0.09), 4, 6)
			mb.add_box(&"steel_blue", _at(0.85, 8.2, 0.0), Vector3(1.6, 1.0, 0.03), Color.WHITE, false)
			mb.add_box(&"barrier_white", _at(0.85, 8.2, 0.0), Vector3(1.6, 0.3, 0.04), Color.WHITE, false)
		&"crates":
			mb.add_box(&"wood_light", _at(-0.3, 0.32, 0.0), Vector3(0.8, 0.62, 0.9))
			mb.add_box(&"wood_light", Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.48, 0.25, 0.1)), Vector3(0.6, 0.5, 0.6), Color(0.85, 0.85, 0.85))
			mb.add_box(&"wood_light", Transform3D(Basis(Vector3.UP, -0.2), Vector3(-0.25, 0.86, 0.0)), Vector3(0.6, 0.44, 0.6), Color(1.1, 1.05, 0.95))
		&"pallets":
			for k: int in 6:
				mb.add_box(&"wood_light", Transform3D(Basis(Vector3.UP, 0.05 * float(k % 3)), Vector3(0.0, 0.07 + 0.15 * float(k), 0.0)),
						Vector3(1.2, 0.09, 1.0), Color(0.85, 0.85, 0.85), false)
		&"barrel":
			mb.add_cylinder(&"steel_blue", Vector3.ZERO, 0.29, 0.29, 0.88, 10)
			for y: float in [0.28, 0.58]:
				mb.add_cylinder(&"steel_blue", Vector3(0.0, y, 0.0), 0.305, 0.305, 0.03, 10)
		&"tires":
			for k: int in 4:
				mb.add_cylinder(&"car_tire", Vector3(0.02 * float(k % 2), 0.22 * float(k), 0.0), 0.33, 0.33, 0.2, 10)
		&"table_umbrella":
			mb.add_cylinder(&"steel_grey", Vector3.ZERO, 0.03, 0.03, 2.4, 6)
			mb.add_cylinder(&"barrier_white", Vector3(0.0, 0.72, 0.0), 0.45, 0.45, 0.04, 10)
			mb.add_cylinder(&"awning_red", Vector3(0.0, 2.05, 0.0), 1.3, 0.05, 0.45, 8, Basis.IDENTITY, Color.WHITE, false)
			for a: int in 3:
				var d: Vector3 = Vector3(cos(TAU * float(a) / 3.0), 0.0, sin(TAU * float(a) / 3.0)) * 0.8
				mb.add_box(&"steel_grey", _at(d.x, 0.45, d.z), Vector3(0.4, 0.04, 0.4), Color.WHITE, false)
				mb.add_box(&"steel_grey", _at(d.x, 0.22, d.z), Vector3(0.06, 0.44, 0.06))
		&"picnic_table":
			mb.add_box(&"wood_light", _at(0.0, 0.74, 0.0), Vector3(1.8, 0.06, 0.75), Color.WHITE, false)
			for z: float in [-0.65, 0.65]:
				mb.add_box(&"wood_light", _at(0.0, 0.44, z), Vector3(1.8, 0.05, 0.28), Color.WHITE, false)
			for x: float in [-0.65, 0.65]:
				mb.add_box(&"wood_dark", _at(x, 0.4, 0.0), Vector3(0.08, 0.1, 1.5), Color.WHITE, false)
				mb.add_box(&"wood_dark", _at(x, 0.37, 0.0), Vector3(0.08, 0.74, 0.1))
		&"hay_bale":
			mb.add_cylinder(&"wood_light", Vector3(0.0, 0.75, -0.6), 0.75, 0.75, 1.2, 12, Basis(Vector3.RIGHT, PI * 0.5), Color(1.4, 1.3, 0.8))
			mb.add_cylinder(&"wood_light", Vector3(0.0, 0.75, 0.6), 0.75, 0.75, 0.01, 12, Basis(Vector3.RIGHT, -PI * 0.5), Color(1.2, 1.1, 0.7))
		&"no_parking":
			mb.add_cylinder(&"metal_grey", Vector3.ZERO, 0.03, 0.03, 2.5, 6)
			mb.add_box(&"barrier_white", _at(0.0, 2.2, 0.03), Vector3(0.36, 0.5, 0.02))
			mb.add_cylinder(&"paint_red", Vector3(0.0, 2.28, 0.045), 0.14, 0.14, 0.01, 12, Basis(Vector3.RIGHT, PI * 0.5))
			mb.add_cylinder(&"barrier_white", Vector3(0.0, 2.28, 0.05), 0.1, 0.1, 0.01, 12, Basis(Vector3.RIGHT, PI * 0.5))
			mb.add_box(&"paint_red", Transform3D(Basis(Vector3.BACK, 0.785), Vector3(0.0, 2.28, 0.062)), Vector3(0.24, 0.04, 0.01))
		&"road_work":
			for x: float in [-0.95, 0.95]:
				mb.add_box(&"steel_grey", _at(x, 0.75, 0.0), Vector3(0.07, 1.5, 0.07))
				mb.add_box(&"steel_grey", _at(x, 0.05, 0.0), Vector3(0.1, 0.1, 0.9))
				mb.add_sphere(&"light_orange", Vector3(x, 1.6, 0.0), Vector3(0.09, 0.11, 0.09), 4, 6)
			for y: float in [0.65, 1.2]:
				mb.add_box(&"barrier_white", _at(0.0, y, 0.0), Vector3(2.4, 0.26, 0.05))
				for k: int in 5:
					mb.add_box(&"container_orange", _at(-0.96 + 0.48 * float(k), y, 0.0), Vector3(0.24, 0.265, 0.055))
		&"kiosk":
			mb.add_box(&"steel_green", _at(0.0, 0.55, 0.0), Vector3(2.4, 1.1, 2.0))
			mb.add_box(&"steel_green", _at(0.0, 1.75, -0.95), Vector3(2.4, 1.3, 0.1))
			for x: float in [-1.15, 1.15]:
				mb.add_box(&"steel_green", _at(x, 1.75, 0.0), Vector3(0.1, 1.3, 2.0))
			mb.add_box(&"iron_black", _at(0.0, 2.5, 0.1), Vector3(2.8, 0.16, 2.6))
			mb.add_box(&"light_warm", _at(0.0, 2.38, 0.2), Vector3(1.6, 0.05, 0.3))
			for k: int in 6:
				mb.add_box([&"news_box", &"steel_red", &"steel_blue"][k % 3], _at(-0.95 + 0.38 * float(k), 1.18, 0.75), Vector3(0.3, 0.1, 0.4))
		&"cable_drum":
			for z: float in [-0.42, 0.36]:
				mb.add_cylinder(&"wood_light", Vector3(0.0, 0.75, z), 0.75, 0.75, 0.07, 12, Basis(Vector3.RIGHT, PI * 0.5))
			mb.add_cylinder(&"iron_black", Vector3(0.0, 0.75, -0.4), 0.45, 0.45, 0.8, 10, Basis(Vector3.RIGHT, PI * 0.5))
		&"sign_post":
			mb.add_cylinder(&"lamp_pole", Vector3.ZERO, 0.05, 0.05, 3.4, 8)
			mb.add_sphere(&"lamp_pole", Vector3(0.0, 3.42, 0.0), Vector3(0.07, 0.07, 0.07), 4, 6)
		&"clothes_line":
			for x: float in [-3.0, 3.0]:
				mb.add_cylinder(&"steel_grey", Vector3(x, 0.0, 0.0), 0.05, 0.05, 2.2, 6)
				mb.add_box(&"steel_grey", _at(x, 2.15, 0.0), Vector3(0.06, 0.06, 1.2))
			for z: float in [-0.5, 0.5]:
				mb.add_box(&"wire", _at(0.0, 2.12, z), Vector3(6.0, 0.015, 0.015))
			var cloth: Array[StringName] = [&"barrier_white", &"steel_blue", &"container_grey", &"steel_red", &"barrier_white"]
			for k: int in cloth.size():
				# Shirts and trousers.
				mb.add_box(cloth[k], _at(-2.2 + 1.05 * float(k), 1.75, -0.5), Vector3(0.6, 0.7, 0.02), Color.WHITE, false)
		&"fountain_small":
			mb.add_cylinder(&"stone_wall", Vector3.ZERO, 1.6, 1.5, 0.5, 16)
			mb.add_cylinder(&"steel_blue", Vector3(0.0, 0.42, 0.0), 1.35, 1.35, 0.1, 16)
			mb.add_cylinder(&"stone_wall", Vector3(0.0, 0.4, 0.0), 0.18, 0.12, 1.0, 8)
			mb.add_cylinder(&"stone_wall", Vector3(0.0, 1.35, 0.0), 0.2, 0.6, 0.16, 12)
		&"gate_post":
			mb.add_box(&"stone_wall", _at(0.0, 1.15, 0.0), Vector3(0.6, 2.3, 0.6))
			mb.add_box(&"concrete_light", _at(0.0, 2.36, 0.0), Vector3(0.76, 0.12, 0.76))
			mb.add_sphere(&"light_warm", Vector3(0.0, 2.56, 0.0), Vector3(0.16, 0.16, 0.16), 5, 8)
		_:
			mb.add_box(&"metal_grey", _at(0.0, 0.5, 0.0), Vector3(0.5, 1.0, 0.5))
	WorldMeshBuilder.capture = before
	return KitMesh.merge(mb)


static func _tree(kind: StringName, far: bool) -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var i: PackedInt32Array = PackedInt32Array()
	var bark: Color = Color(0.3, 0.23, 0.17, 0.0)
	var rings: int = 3 if far else 5
	var segs: int = 5 if far else 8
	match kind:
		&"tree_round":
			_trunk(v, n, c, i, 0.2, 0.13, 2.8, bark, 4 if far else 6)
			var leaf: Color = Color(0.3, 0.42, 0.16, 1.0)
			KitMesh.add_blob(v, n, c, i, Vector3(0.0, 4.5, 0.0), Vector3(2.3, 2.0, 2.3), leaf, 11, rings, segs)
			if not far:
				KitMesh.add_blob(v, n, c, i, Vector3(1.2, 4.0, 0.5), Vector3(1.4, 1.2, 1.4), leaf.darkened(0.1), 12, 4, 7)
				KitMesh.add_blob(v, n, c, i, Vector3(-1.1, 4.3, -0.6), Vector3(1.4, 1.3, 1.4), leaf.lightened(0.05), 13, 4, 7)
		&"tree_street":
			_trunk(v, n, c, i, 0.13, 0.09, 2.6, bark, 4 if far else 6)
			var leaf2: Color = Color(0.34, 0.44, 0.17, 1.0)
			KitMesh.add_blob(v, n, c, i, Vector3(0.0, 4.0, 0.0), Vector3(1.5, 1.7, 1.5), leaf2, 21, rings, segs)
			if not far:
				KitMesh.add_blob(v, n, c, i, Vector3(0.5, 3.4, 0.4), Vector3(1.0, 0.9, 1.0), leaf2.darkened(0.12), 22, 4, 6)
		&"tree_tall":
			_trunk(v, n, c, i, 0.26, 0.14, 4.0, bark, 4 if far else 7)
			var leaf3: Color = Color(0.25, 0.37, 0.14, 1.0)
			KitMesh.add_blob(v, n, c, i, Vector3(0.0, 7.0, 0.0), Vector3(2.6, 3.4, 2.6), leaf3, 31, rings, segs)
			if not far:
				KitMesh.add_blob(v, n, c, i, Vector3(1.4, 5.4, 0.8), Vector3(1.7, 1.5, 1.7), leaf3.darkened(0.12), 32, 4, 7)
				KitMesh.add_blob(v, n, c, i, Vector3(-1.2, 6.0, -1.0), Vector3(1.8, 1.7, 1.8), leaf3.lightened(0.06), 33, 4, 7)
		&"cypress":
			_trunk(v, n, c, i, 0.16, 0.12, 1.0, bark, 4)
			KitMesh.add_blob(v, n, c, i, Vector3(0.0, 4.9, 0.0), Vector3(0.95, 4.3, 0.95), Color(0.13, 0.24, 0.11, 0.6), 41, 4 if far else 7, segs)
		&"pine":
			_trunk(v, n, c, i, 0.24, 0.1, 5.5, Color(0.34, 0.22, 0.14, 0.0), 4 if far else 6)
			var tiers: int = 2 if far else 4
			for t: int in tiers:
				var f: float = float(t) / float(tiers)
				_cone(v, n, c, i, Vector3(0.0, 2.6 + 6.4 * f, 0.0), lerpf(2.5, 1.1, f), 3.2 if not far else 5.0,
						Color(0.14, 0.26, 0.13, 0.7).lightened(0.05 * float(t)), segs)
		&"bush":
			KitMesh.add_blob(v, n, c, i, Vector3(0.0, 0.5, 0.0), Vector3(0.8, 0.6, 0.8), Color(0.2, 0.34, 0.13, 0.4), 51, 3 if far else 4, segs)
		&"hedge":
			_box(v, n, c, i, Vector3(0.0, 0.6, 0.0), Vector3(2.0, 1.2, 0.8), Color(0.17, 0.3, 0.12, 0.1))
		&"palm":
			_trunk(v, n, c, i, 0.18, 0.13, 6.4, Color(0.42, 0.34, 0.24, 0.0), 4 if far else 6)
			for k: int in 7:
				var a: float = TAU * float(k) / 7.0
				var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
				KitMesh.add_blob(v, n, c, i, Vector3(0.0, 6.5, 0.0) + d * 1.3 + Vector3(0.0, -0.1, 0.0),
						Vector3(0.35, 0.16, 0.35) + (d * d) * 1.2, Color(0.24, 0.4, 0.15, 1.0), 60 + k, 3, 5)
		_:
			_trunk(v, n, c, i, 0.2, 0.05, 5.0, bark, 5)
			for k2: int in 5:
				var a2: float = TAU * float(k2) / 5.0
				_limb(v, n, c, i, Vector3(0.0, 2.4 + 0.4 * float(k2), 0.0), Vector3(cos(a2) * 1.4, 4.0 + 0.4 * float(k2), sin(a2) * 1.4), 0.06, bark)
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, KitMesh._arrays(v, n, c, i))
	mesh.surface_set_material(0, WorldMaterials.get_material(&"foliage"))
	mesh.surface_set_name(0, "foliage")
	return mesh


static func _trunk(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, i: PackedInt32Array, r0: float,
		r1: float, h: float, color: Color, segs: int) -> void:
	var base: int = v.size()
	for k: int in segs + 1:
		var a: float = TAU * float(k) / float(segs)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		v.append(d * r0)
		v.append(d * r1 + Vector3(0.0, h, 0.0))
		n.append(d)
		n.append(d)
		c.append(color)
		c.append(color)
	for k2: int in segs:
		var o: int = base + k2 * 2
		i.append_array(PackedInt32Array([o, o + 2, o + 1, o + 1, o + 2, o + 3]))


static func _cone(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, i: PackedInt32Array, base_at: Vector3,
		r: float, h: float, color: Color, segs: int) -> void:
	var base: int = v.size()
	for k: int in segs:
		var a0: float = TAU * float(k) / float(segs)
		var a1: float = TAU * float(k + 1) / float(segs)
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var o: int = v.size()
		v.append_array(PackedVector3Array([base_at + d0 * r, base_at + d1 * r, base_at + Vector3(0.0, h, 0.0)]))
		n.append_array(PackedVector3Array([(d0 + Vector3(0, 0.4, 0)).normalized(), (d1 + Vector3(0, 0.4, 0)).normalized(), ((d0 + d1) * 0.5 + Vector3(0, 0.4, 0)).normalized()]))
		c.append_array(PackedColorArray([Color(color.r * 0.7, color.g * 0.7, color.b * 0.7, color.a), Color(color.r * 0.7, color.g * 0.7, color.b * 0.7, color.a), color]))
		i.append_array(PackedInt32Array([o, o + 1, o + 2]))
		# Underside.
		v.append_array(PackedVector3Array([base_at + d0 * r, base_at + d1 * r, base_at + Vector3(0.0, h * 0.25, 0.0)]))
		for q: int in 3:
			n.append(Vector3.DOWN)
			c.append(Color(color.r * 0.4, color.g * 0.4, color.b * 0.4, color.a))
		i.append_array(PackedInt32Array([o + 3, o + 5, o + 4]))
	if base < 0:
		return


static func _limb(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, i: PackedInt32Array, a: Vector3,
		b: Vector3, r: float, color: Color) -> void:
	var d: Vector3 = (b - a).normalized()
	var s: Vector3 = d.cross(Vector3.UP).normalized()
	var t: Vector3 = d.cross(s)
	var base: int = v.size()
	for k: int in 4:
		var ang: float = TAU * float(k) / 4.0
		var o: Vector3 = s * cos(ang) + t * sin(ang)
		v.append(a + o * r)
		v.append(b + o * r * 0.3)
		n.append(o)
		n.append(o)
		c.append(color)
		c.append(color)
	for k2: int in 4:
		var p: int = base + k2 * 2
		var q: int = base + ((k2 + 1) % 4) * 2
		i.append_array(PackedInt32Array([p, p + 1, q, q, p + 1, q + 1]))


static func _box(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, i: PackedInt32Array, center: Vector3,
		size: Vector3, color: Color) -> void:
	var mesh: ArrayMesh = KitMesh.unit_box()
	var a: Array = mesh.surface_get_arrays(0)
	var base: int = v.size()
	for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
		v.append(center + p * size)
	for m: Vector3 in a[Mesh.ARRAY_NORMAL]:
		n.append(m)
		c.append(color)
	for k: int in a[Mesh.ARRAY_INDEX]:
		i.append(base + k)

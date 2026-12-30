class_name StreetProps
extends RefCounted
## Meshes of the things that come and go with the crime level of a district: a sofa on the pavement, trash bags and
## wrecks where nobody cares; flower boxes, benches, a food stall, a mural, strings of light where people came back.
## One mesh for each, coloured by vertex colours, so every kind in a chunk is one MultiMesh. Origin on the ground, front
## towards +Z (wall things: origin on the wall, front +Z).

const SOLID: StringName = &"person"
const GLOW: StringName = &"lamp_glow"
const WOOD: Color = Color(0.42, 0.28, 0.17)
const DARK_WOOD: Color = Color(0.27, 0.18, 0.12)
const IRON: Color = Color(0.16, 0.17, 0.19)
const STONE: Color = Color(0.62, 0.6, 0.56)
const LEAF: Color = Color(0.2, 0.42, 0.17)
const RUST: Color = Color(0.4, 0.21, 0.12)
const FLOWERS: Array[Color] = [Color(0.86, 0.22, 0.24), Color(0.95, 0.78, 0.2), Color(0.86, 0.45, 0.72), Color(0.96, 0.96, 0.92)]
const FLAG_BLUE: Color = Color(0.13, 0.26, 0.55)
const CANVAS: Color = Color(0.9, 0.87, 0.78)
## Things a man bumps into: size of the box.
const SOLID_SIZES: Dictionary[StringName, Vector3] = {
	&"sofa": Vector3(1.9, 0.8, 0.85), &"barrel": Vector3(0.6, 0.9, 0.6), &"bench": Vector3(1.7, 0.85, 0.6), &"planter": Vector3(1.1, 0.7, 0.6),
	&"food_stall": Vector3(2.4, 2.3, 1.4), &"market_stall": Vector3(2.2, 2.2, 1.2), &"wreck": Vector3(1.8, 1.3, 4.2), &"carton_stack": Vector3(1.4, 1.3, 1.0),
	&"barrier": Vector3(2.2, 1.0, 0.4), &"fish_crates": Vector3(1.3, 0.8, 0.8), &"news_screen": Vector3(0.7, 2.3, 0.3), &"telescope": Vector3(0.5, 1.5, 0.5),
}

static var _cache: Dictionary[StringName, ArrayMesh] = {}


static func get_mesh(prop: StringName) -> ArrayMesh:
	if not _cache.has(prop):
		var mb: WorldMeshBuilder = WorldMeshBuilder.new()
		_build(mb, prop)
		var instance: MeshInstance3D = mb.commit_instance(String(prop), false)
		var mesh: ArrayMesh = instance.mesh as ArrayMesh
		for surface: int in mesh.get_surface_count():
			mesh.surface_set_material(surface, WorldMaterials.get_material(StringName(mesh.surface_get_name(surface))))
		instance.free()
		_cache[prop] = mesh
	return _cache[prop]


static func _box(mb: WorldMeshBuilder, at: Vector3, size: Vector3, color: Color, turn: Vector3 = Vector3.ZERO, key: StringName = SOLID) -> void:
	mb.add_box(key, Transform3D(Basis.from_euler(turn), at), size, color)


static func _tube(mb: WorldMeshBuilder, from: Vector3, to: Vector3, radius: float, color: Color, sides: int = 6) -> void:
	var way: Vector3 = to - from
	var up: Vector3 = way.normalized()
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	mb.add_cylinder(SOLID, from, radius, radius, way.length(), sides, Basis(side, up, side.cross(up)), color)


static func _build(mb: WorldMeshBuilder, prop: StringName) -> void:
	match prop:
		&"sofa":
			var cloth: Color = Color(0.36, 0.3, 0.2)
			_box(mb, Vector3(0.0, 0.3, 0.0), Vector3(1.9, 0.28, 0.82), cloth)
			_box(mb, Vector3(0.0, 0.62, -0.34), Vector3(1.9, 0.5, 0.2), cloth.darkened(0.12), Vector3(-0.12, 0.0, 0.0))
			for side: float in [-1.0, 1.0]:
				_box(mb, Vector3(side * 0.86, 0.45, 0.0), Vector3(0.2, 0.42, 0.82), cloth.darkened(0.06))
				_box(mb, Vector3(side * 0.38, 0.49, 0.06), Vector3(0.7, 0.14, 0.6), cloth.lightened(0.07), Vector3(0.0, 0.05 * side, 0.03 * side))
			_box(mb, Vector3(0.5, 0.585, 0.12), Vector3(0.24, 0.02, 0.2), Color(0.75, 0.68, 0.5))
		&"barrel":
			mb.add_cylinder(SOLID, Vector3.ZERO, 0.29, 0.29, 0.88, 14, Basis.IDENTITY, RUST)
			for ring: float in [0.05, 0.3, 0.58, 0.84]:
				mb.add_cylinder(SOLID, Vector3(0.0, ring, 0.0), 0.305, 0.305, 0.035, 14, Basis.IDENTITY, RUST.darkened(0.3))
			_box(mb, Vector3(0.05, 0.92, 0.0), Vector3(0.34, 0.07, 0.07), DARK_WOOD, Vector3(0.0, 0.5, 0.2))
			_box(mb, Vector3(-0.03, 0.9, 0.04), Vector3(0.07, 0.07, 0.36), Color(0.1, 0.08, 0.07), Vector3(0.24, 0.2, 0.0))
		&"trash_bags":
			var spots: Array[Vector3] = [Vector3(-0.3, 0.22, 0.05), Vector3(0.24, 0.26, -0.08), Vector3(0.02, 0.2, 0.36), Vector3(0.62, 0.17, 0.2)]
			for index: int in spots.size():
				var bag: Color = Color(0.055, 0.06, 0.065) if index != 2 else Color(0.13, 0.16, 0.13)
				mb.add_sphere(SOLID, spots[index], Vector3(0.3, spots[index].y + 0.02, 0.27), 5, 9, bag)
				mb.add_cylinder(SOLID, spots[index] + Vector3(0.02, spots[index].y - 0.02, 0.0), 0.05, 0.09, 0.11, 6, Basis.IDENTITY, bag.lightened(0.05))
			_box(mb, Vector3(-0.62, 0.16, -0.12), Vector3(0.42, 0.32, 0.36), Color(0.55, 0.42, 0.27), Vector3(0.0, 0.4, 0.0))
			_box(mb, Vector3(0.3, 0.012, 0.6), Vector3(0.3, 0.01, 0.21), Color(0.75, 0.74, 0.7), Vector3(0.0, 0.7, 0.0))
		&"flower_box":
			_box(mb, Vector3(0.0, 0.17, 0.22), Vector3(1.1, 0.32, 0.34), DARK_WOOD)
			_box(mb, Vector3(0.0, 0.33, 0.22), Vector3(1.16, 0.05, 0.4), WOOD)
			_flowers(mb, Vector3(0.0, 0.36, 0.22), Vector2(1.0, 0.26), 11)
		&"planter":
			_box(mb, Vector3(0.0, 0.24, 0.0), Vector3(1.05, 0.48, 0.55), STONE)
			_box(mb, Vector3(0.0, 0.48, 0.0), Vector3(1.13, 0.07, 0.63), STONE.lightened(0.1))
			mb.add_sphere(SOLID, Vector3(0.0, 0.72, 0.0), Vector3(0.46, 0.28, 0.27), 6, 10, LEAF)
			_flowers(mb, Vector3(0.0, 0.54, 0.0), Vector2(0.96, 0.46), 12)
		&"bench":
			for side: float in [-1.0, 1.0]:
				_box(mb, Vector3(side * 0.68, 0.22, 0.0), Vector3(0.06, 0.44, 0.46), IRON)
				_box(mb, Vector3(side * 0.68, 0.62, -0.23), Vector3(0.06, 0.46, 0.06), IRON, Vector3(-0.16, 0.0, 0.0))
				_box(mb, Vector3(side * 0.68, 0.64, 0.02), Vector3(0.06, 0.05, 0.44), IRON)
			for slat: int in 4:
				_box(mb, Vector3(0.0, 0.455, -0.16 + float(slat) * 0.115), Vector3(1.6, 0.035, 0.095), WOOD)
			for slat: int in 3:
				_box(mb, Vector3(0.0, 0.58 + float(slat) * 0.125, -0.225 - float(slat) * 0.02), Vector3(1.6, 0.095, 0.035), WOOD, Vector3(-0.16, 0.0, 0.0))
		&"food_stall":
			_box(mb, Vector3(0.0, 0.5, 0.1), Vector3(2.2, 0.8, 0.95), Color(0.72, 0.17, 0.13))
			_box(mb, Vector3(0.0, 0.94, 0.12), Vector3(2.35, 0.07, 1.1), Color(0.78, 0.79, 0.8))
			_box(mb, Vector3(0.0, 0.52, 0.585), Vector3(1.5, 0.4, 0.02), CANVAS)
			_box(mb, Vector3(-0.55, 1.09, 0.05), Vector3(0.7, 0.24, 0.55), Color(0.55, 0.57, 0.6))
			_box(mb, Vector3(0.6, 1.06, 0.2), Vector3(0.46, 0.18, 0.4), Color(0.86, 0.72, 0.42))
			for bun: int in 4:
				mb.add_sphere(SOLID, Vector3(0.45 + float(bun % 2) * 0.22, 1.18, 0.12 + float(bun / 2) * 0.18), Vector3(0.09, 0.06, 0.09), 4, 8, Color(0.78, 0.5, 0.24))
			for wheel: float in [-0.8, 0.8]:
				_tube(mb, Vector3(wheel, 0.16, -0.36), Vector3(wheel, 0.16, -0.26), 0.16, IRON, 10)
			_tube(mb, Vector3(0.0, 0.9, -0.25), Vector3(0.0, 2.25, -0.25), 0.03, IRON)
			_canopy(mb, Vector3(0.0, 2.25, 0.05), 1.35, [Color(0.8, 0.16, 0.13), CANVAS])
		&"market_stall":
			for corner: Vector2 in [Vector2(-1.0, -0.5), Vector2(1.0, -0.5), Vector2(-1.0, 0.5), Vector2(1.0, 0.5)]:
				_box(mb, Vector3(corner.x, 1.05 if corner.y < 0.0 else 0.95, corner.y), Vector3(0.06, 2.1 if corner.y < 0.0 else 1.9, 0.06), DARK_WOOD)
			for stripe: int in 8:
				_box(mb, Vector3(-0.98 + float(stripe) * 0.28, 2.03, 0.05), Vector3(0.28, 0.035, 1.45), Color(0.16, 0.36, 0.24) if stripe % 2 == 0 else CANVAS, Vector3(0.14, 0.0, 0.0))
			_box(mb, Vector3(0.0, 0.42, 0.0), Vector3(2.0, 0.84, 0.92), WOOD.darkened(0.15))
			var goods: Array[Color] = [Color(0.83, 0.2, 0.13), Color(0.93, 0.62, 0.12), Color(0.45, 0.62, 0.2), Color(0.62, 0.18, 0.3)]
			for crate: int in 4:
				var x: float = -0.74 + float(crate) * 0.49
				_box(mb, Vector3(x, 0.92, 0.12), Vector3(0.45, 0.16, 0.62), WOOD.lightened(0.12), Vector3(0.22, 0.0, 0.0))
				for fruit: int in 9:
					mb.add_sphere(SOLID, Vector3(x - 0.13 + float(fruit % 3) * 0.13, 1.03 - float(fruit / 3 - 1) * 0.04, -0.06 + float(fruit / 3) * 0.18), Vector3.ONE * 0.068, 3, 5, goods[crate].lightened(0.06 * float(fruit % 2)))
		&"court_net":
			for side: float in [-1.0, 1.0]:
				_tube(mb, Vector3(0.0, 0.0, side * 7.0), Vector3(0.0, 3.0, side * 7.0), 0.05, Color(0.2, 0.32, 0.24), 8)
			_tube(mb, Vector3(0.0, 2.95, -7.0), Vector3(0.0, 2.95, 7.0), 0.035, Color(0.2, 0.32, 0.24))
			for line: int in 25:
				var z: float = -6.9 + float(line) * 0.575
				_tube(mb, Vector3(0.0, 0.05, z), Vector3(0.0, 2.95, z + 0.55 if line < 24 else z), 0.006, Color(0.82, 0.84, 0.86), 3)
				_tube(mb, Vector3(0.0, 2.95, z), Vector3(0.0, 0.05, z + 0.55 if line < 24 else z), 0.006, Color(0.82, 0.84, 0.86), 3)
		&"mural":
			_mural(mb)
		&"bunting":
			var colors: Array[Color] = [Color(0.85, 0.2, 0.18), Color(0.95, 0.76, 0.2), Color(0.2, 0.45, 0.78), Color(0.25, 0.6, 0.3)]
			for side: float in [-1.0, 1.0]:
				_tube(mb, Vector3(-8.0, 0.0, side * 5.0), Vector3(-8.0, 3.8, side * 5.0), 0.04, IRON)
				_tube(mb, Vector3(8.0, 0.0, side * 5.0), Vector3(8.0, 3.8, side * 5.0), 0.04, IRON)
				for flag: int in 26:
					var t: float = (float(flag) + 0.5) / 26.0
					var at: Vector3 = Vector3(-8.0 + 16.0 * t, 3.75 - sin(PI * t) * 0.6, side * 5.0)
					mb.add_quad_auto(SOLID, at + Vector3(-0.16, -0.02, 0.0), at + Vector3(0.16, -0.02, 0.0), at + Vector3(0.01, -0.42, 0.0), at + Vector3(-0.01, -0.42, 0.0), Vector3.BACK, colors[flag % 4])
					mb.add_quad_auto(SOLID, at + Vector3(0.16, -0.02, 0.0), at + Vector3(-0.16, -0.02, 0.0), at + Vector3(-0.01, -0.42, 0.0), at + Vector3(0.01, -0.42, 0.0), Vector3.FORWARD, colors[flag % 4])
		&"wall_lantern":
			_box(mb, Vector3(0.0, 0.0, 0.05), Vector3(0.12, 0.26, 0.05), IRON)
			_tube(mb, Vector3(0.0, 0.08, 0.05), Vector3(0.0, 0.16, 0.34), 0.018, IRON)
			_box(mb, Vector3(0.0, 0.0, 0.34), Vector3(0.15, 0.24, 0.15), Color(1.0, 0.86, 0.6), Vector3.ZERO, GLOW)
			_box(mb, Vector3(0.0, 0.145, 0.34), Vector3(0.21, 0.05, 0.21), IRON)
			_box(mb, Vector3(0.0, -0.135, 0.34), Vector3(0.17, 0.03, 0.17), IRON)
		&"string_lights":
			for bulb: int in 21:
				var t: float = float(bulb) / 20.0
				var at: Vector3 = Vector3(-1.0 + t * 13.0, 6.1 - sin(PI * t) * 1.1, 0.0)
				if bulb < 20:
					var u: float = float(bulb + 1) / 20.0
					_tube(mb, at, Vector3(-1.0 + u * 13.0, 6.1 - sin(PI * u) * 1.1, 0.0), 0.012, IRON, 3)
				mb.add_sphere(GLOW, at - Vector3(0.0, 0.1, 0.0), Vector3.ONE * 0.065, 3, 4, Color(1.0, 0.84, 0.55))
		&"wreck":
			var paint: Color = Color(0.36, 0.3, 0.26)
			_box(mb, Vector3(0.0, 0.55, 0.0), Vector3(1.72, 0.5, 4.1), paint)
			_box(mb, Vector3(0.0, 1.0, 0.25), Vector3(1.5, 0.48, 1.9), paint.darkened(0.2))
			_box(mb, Vector3(0.0, 1.02, 0.25), Vector3(1.53, 0.34, 1.6), Color(0.02, 0.02, 0.025))
			_box(mb, Vector3(0.0, 0.95, -1.75), Vector3(1.5, 0.05, 1.0), RUST, Vector3(-0.7, 0.0, 0.06))
			_box(mb, Vector3(0.0, 0.78, -1.45), Vector3(1.3, 0.1, 0.9), Color(0.08, 0.08, 0.08))
			for wheel: Vector2 in [Vector2(-0.8, -1.3), Vector2(0.8, 1.3), Vector2(-0.8, 1.3)]:
				_tube(mb, Vector3(wheel.x - 0.1, 0.27, wheel.y), Vector3(wheel.x + 0.1, 0.27, wheel.y), 0.27, RUST.darkened(0.4), 10)
			_box(mb, Vector3(0.78, 0.1, -1.3), Vector3(0.4, 0.2, 0.4), Color(0.45, 0.45, 0.43))
			_box(mb, Vector3(0.0, 0.42, 2.07), Vector3(1.6, 0.14, 0.08), Color(0.5, 0.5, 0.5), Vector3(0.0, 0.0, 0.1))
		&"carton_stack":
			var card_: Color = Color(0.62, 0.47, 0.3)
			_box(mb, Vector3(0.0, 0.08, 0.0), Vector3(1.4, 0.14, 1.0), WOOD)
			for index: int in 7:
				var level: float = 0.15 if index < 4 else 0.6
				_box(mb, Vector3(-0.35 + float(index % 2) * 0.68, level + 0.22, (-0.23 if index % 4 < 2 else 0.23) if index < 4 else (0.0 if index != 6 else 0.05)), Vector3(0.64, 0.44, 0.44), card_.lightened(0.05 * float(index % 3)), Vector3(0.0, 0.04 * float(index % 3 - 1), 0.0))
			_box(mb, Vector3(-0.05, 1.06, 0.0), Vector3(0.6, 0.04, 0.06), Color(0.8, 0.75, 0.6))
		&"barrier":
			for bar: int in 2:
				_box(mb, Vector3(0.0, 0.5 + float(bar) * 0.36, 0.0), Vector3(2.2, 0.2, 0.05), Color(0.93, 0.93, 0.92))
				for stripe: int in 4:
					_box(mb, Vector3(-0.82 + float(stripe) * 0.55, 0.5 + float(bar) * 0.36, 0.0), Vector3(0.24, 0.202, 0.056), Color(0.82, 0.14, 0.1), Vector3.ZERO)
			for side: float in [-0.9, 0.9]:
				_box(mb, Vector3(side, 0.5, 0.0), Vector3(0.07, 1.0, 0.07), IRON)
				_box(mb, Vector3(side, 0.04, 0.0), Vector3(0.08, 0.06, 0.6), IRON)
		&"fish_crates":
			for index: int in 5:
				var at: Vector3 = Vector3(-0.35 + float(index % 2) * 0.7, 0.14 + float(index / 2) * 0.27, 0.0)
				_box(mb, at, Vector3(0.64, 0.25, 0.46), Color(0.2, 0.42, 0.6) if index % 2 == 0 else Color(0.78, 0.8, 0.8))
				_box(mb, at + Vector3(0.0, 0.126, 0.0), Vector3(0.58, 0.02, 0.4), Color(0.86, 0.9, 0.93))
				for fish: int in 3:
					mb.add_sphere(SOLID, at + Vector3(-0.17 + float(fish) * 0.17, 0.14, 0.0), Vector3(0.05, 0.03, 0.16), 4, 6, Color(0.52, 0.58, 0.64))
		&"news_screen":
			_box(mb, Vector3(0.0, 0.05, 0.0), Vector3(0.7, 0.1, 0.4), IRON)
			_box(mb, Vector3(0.0, 1.2, 0.0), Vector3(0.62, 2.2, 0.14), IRON)
			_box(mb, Vector3(0.0, 1.45, 0.075), Vector3(0.52, 1.5, 0.02), Color(0.35, 0.55, 0.85), Vector3.ZERO, GLOW)
			_box(mb, Vector3(0.0, 1.02, 0.09), Vector3(0.52, 0.2, 0.01), Color(0.95, 0.95, 0.96))
			_box(mb, Vector3(0.0, 1.6, 0.09), Vector3(0.22, 0.26, 0.01), Color(0.85, 0.87, 0.9), Vector3(0.0, 0.0, PI * 0.25))
		&"city_flag":
			_tube(mb, Vector3(0.0, 4.35, 0.0), Vector3(0.0, 5.2, 1.0), 0.025, Color(0.8, 0.8, 0.82))
			for back: float in [0.0, PI]:
				var turn: Vector3 = Vector3(0.0, back + PI * 0.5, 0.0)
				_box(mb, Vector3(0.0, 4.18, 0.62), Vector3(0.78, 1.15, 0.012), FLAG_BLUE, turn)
				_box(mb, Vector3(0.007 if back == 0.0 else -0.007, 4.2, 0.62), Vector3(0.26, 0.26, 0.012), Color(0.88, 0.9, 0.93), turn + Vector3(0.0, 0.0, PI * 0.25))
				_box(mb, Vector3(0.007 if back == 0.0 else -0.007, 3.72, 0.62), Vector3(0.78, 0.1, 0.012), Color(0.92, 0.76, 0.3), turn)
		&"closed_sign":
			_box(mb, Vector3(0.0, 1.6, 0.04), Vector3(1.5, 0.12, 0.05), WOOD, Vector3(0.0, 0.0, 0.5))
			_box(mb, Vector3(0.0, 1.6, 0.05), Vector3(1.5, 0.12, 0.05), WOOD.darkened(0.1), Vector3(0.0, 0.0, -0.5))
			_box(mb, Vector3(0.0, 1.6, 0.09), Vector3(0.6, 0.36, 0.02), Color(0.78, 0.14, 0.12))
			_box(mb, Vector3(0.0, 1.6, 0.102), Vector3(0.44, 0.07, 0.01), Color(0.95, 0.95, 0.95))
		&"bike":
			var frame: Color = Color(0.75, 0.16, 0.14)
			for wheel: float in [-0.5, 0.5]:
				for part: int in 14:
					var a: float = TAU * float(part) / 14.0
					var b: float = TAU * float(part + 1) / 14.0
					_tube(mb, Vector3(0.0, 0.3 + sin(a) * 0.28, wheel + cos(a) * 0.28), Vector3(0.0, 0.3 + sin(b) * 0.28, wheel + cos(b) * 0.28), 0.018, IRON, 4)
			_tube(mb, Vector3(0.0, 0.3, -0.5), Vector3(0.0, 0.66, -0.12), 0.018, frame)
			_tube(mb, Vector3(0.0, 0.66, -0.12), Vector3(0.0, 0.7, 0.36), 0.018, frame)
			_tube(mb, Vector3(0.0, 0.3, -0.02), Vector3(0.0, 0.7, 0.36), 0.018, frame)
			_tube(mb, Vector3(0.0, 0.3, -0.02), Vector3(0.0, 0.72, -0.16), 0.018, frame)
			_tube(mb, Vector3(0.0, 0.3, 0.5), Vector3(0.0, 0.88, 0.32), 0.018, frame)
			_tube(mb, Vector3(-0.22, 0.88, 0.3), Vector3(0.22, 0.88, 0.3), 0.016, IRON)
			_box(mb, Vector3(0.0, 0.75, -0.17), Vector3(0.12, 0.05, 0.24), IRON)
			_tube(mb, Vector3(0.0, 0.28, 0.0), Vector3(0.26, 0.0, 0.05), 0.012, IRON, 4)
		&"telescope":
			_tube(mb, Vector3.ZERO, Vector3(0.0, 1.15, 0.0), 0.07, FLAG_BLUE, 10)
			mb.add_cylinder(SOLID, Vector3.ZERO, 0.24, 0.2, 0.08, 12, Basis.IDENTITY, IRON)
			_tube(mb, Vector3(0.0, 1.3, -0.3), Vector3(0.0, 1.42, 0.42), 0.1, Color(0.75, 0.77, 0.8), 12)
			_box(mb, Vector3(0.0, 1.24, 0.0), Vector3(0.18, 0.2, 0.2), IRON)


static func _flowers(mb: WorldMeshBuilder, at: Vector3, area: Vector2, count: int) -> void:
	for index: int in count:
		var x: float = (fposmod(float(index) * 0.618, 1.0) - 0.5) * area.x
		var z: float = (fposmod(float(index) * 0.382 + 0.3, 1.0) - 0.5) * area.y
		var high: float = 0.1 + 0.09 * fposmod(float(index) * 0.27, 1.0)
		mb.add_sphere(SOLID, at + Vector3(x, high * 0.4, z), Vector3(0.09, high * 0.7, 0.09), 3, 5, LEAF.lightened(0.05 * float(index % 3)))
		mb.add_sphere(SOLID, at + Vector3(x, high + 0.03, z), Vector3(0.055, 0.045, 0.055), 2, 5, FLOWERS[index % FLOWERS.size()])


static func _canopy(mb: WorldMeshBuilder, top: Vector3, radius: float, colors: Array[Color]) -> void:
	var tip: Vector3 = top + Vector3(0.0, 0.28, 0.0)
	for part: int in 8:
		var a: float = TAU * float(part) / 8.0
		var b: float = TAU * float(part + 1) / 8.0
		var pa: Vector3 = top + Vector3(cos(a), 0.0, sin(a)) * radius
		var pb: Vector3 = top + Vector3(cos(b), 0.0, sin(b)) * radius
		var out: Vector3 = (pa + pb - top * 2.0).normalized() * 0.4 + Vector3.UP
		mb.add_quad_auto(SOLID, pa, pb, tip, tip, out.normalized(), colors[part % colors.size()])
		mb.add_quad_auto(SOLID, pb - Vector3(0, 0.02, 0), pa - Vector3(0, 0.02, 0), tip - Vector3(0, 0.02, 0), tip - Vector3(0, 0.02, 0), -out.normalized(), colors[part % colors.size()].darkened(0.4))


## A painted wall, 7 x 4.4 metres: morning over the river, the bridge, the houses, boys with a ball, the police shield.
static func _mural(mb: WorldMeshBuilder) -> void:
	var w: float = 7.0
	var h: float = 4.4
	for band: int in 11:
		var t: float = float(band) / 10.0
		_patch(mb, Rect2(-w * 0.5, h * 0.36 + t * h * 0.58, w, h * 0.06), Color(0.98, 0.72, 0.42).lerp(Color(0.32, 0.58, 0.82), t), 0.02)
	for ray: int in 9:
		var a: float = PI * (float(ray) + 0.5) / 9.0
		var from: Vector3 = Vector3(1.2, h * 0.38, 0.026)
		var dir: Vector3 = Vector3(cos(a), sin(a), 0.0)
		var side: Vector3 = Vector3(-dir.y, dir.x, 0.0) * 0.1
		mb.add_quad_auto(SOLID, from - side * 0.3, from + side * 0.3, from + dir * 2.1 + side * 2.0, from + dir * 2.1 - side * 2.0, Vector3.BACK, Color(1.0, 0.86, 0.5))
	for part: int in 16:
		var a: float = PI * float(part) / 16.0
		var b: float = PI * float(part + 1) / 16.0
		var middle: Vector3 = Vector3(1.2, h * 0.38, 0.03)
		mb.add_quad_auto(SOLID, middle + Vector3(cos(a), sin(a), 0.0) * 0.75, middle + Vector3(cos(b), sin(b), 0.0) * 0.75, middle, middle, Vector3.BACK, Color(1.0, 0.93, 0.66))
	_patch(mb, Rect2(-w * 0.5, h * 0.2, w, h * 0.18), Color(0.16, 0.4, 0.62), 0.034)
	for wave: int in 14:
		_patch(mb, Rect2(-3.3 + float(wave) * 0.48, h * (0.22 + 0.035 * float(wave % 4)), 0.34, 0.035), Color(0.65, 0.84, 0.94), 0.036)
	var tops: Array[float] = [1.3, 1.9, 1.05, 2.3, 1.5, 0.95, 1.7]
	for house: int in tops.size():
		var x: float = -w * 0.5 + float(house) * 0.62
		var paint: Color = [Color(0.72, 0.3, 0.2), Color(0.85, 0.62, 0.34), Color(0.36, 0.4, 0.55), Color(0.6, 0.24, 0.22)][house % 4]
		_patch(mb, Rect2(x, h * 0.36, 0.58, tops[house]), paint, 0.04)
		for window: int in floori(tops[house] / 0.36) * 2:
			_patch(mb, Rect2(x + 0.1 + float(window % 2) * 0.24, h * 0.36 + 0.12 + float(window / 2) * 0.36, 0.14, 0.19), Color(1.0, 0.9, 0.55), 0.044)
	for pier: float in [0.9, 2.7]:
		_patch(mb, Rect2(pier, h * 0.2, 0.16, 1.75), Color(0.52, 0.2, 0.17), 0.046)
	_patch(mb, Rect2(0.3, h * 0.4, 3.2, 0.12), Color(0.52, 0.2, 0.17), 0.047)
	for cable: int in 12:
		var x: float = 0.4 + float(cable) * 0.27
		var top: float = h * 0.4 + 0.12 + absf(fposmod(x - 0.98, 1.8) / 1.8 - 0.5) * 1.6
		_patch(mb, Rect2(x, h * 0.42, 0.025, maxf(top - h * 0.42, 0.05)), Color(0.45, 0.17, 0.15), 0.046)
	_patch(mb, Rect2(-w * 0.5, 0.0, w, h * 0.2), Color(0.28, 0.5, 0.25), 0.036)
	for boy: int in 4:
		var x: float = -2.7 + float(boy) * 0.82
		var shirt: Color = [Color(0.85, 0.2, 0.18), Color(0.16, 0.34, 0.68), Color(0.95, 0.75, 0.2), Color(0.95, 0.95, 0.93)][boy]
		_patch(mb, Rect2(x, 0.5, 0.26, 0.4), shirt, 0.045)
		_patch(mb, Rect2(x + 0.02, 0.14, 0.09, 0.36), Color(0.14, 0.15, 0.2), 0.045)
		_patch(mb, Rect2(x + 0.15, 0.14, 0.09, 0.36), Color(0.14, 0.15, 0.2), 0.045)
		mb.add_sphere(SOLID, Vector3(x + 0.13, 1.02, 0.05), Vector3(0.12, 0.13, 0.01), 5, 10, Color(0.82, 0.62, 0.48))
		_patch(mb, Rect2(x + 0.02, 1.07, 0.22, 0.08), Color(0.15, 0.1, 0.08), 0.062)
	mb.add_sphere(SOLID, Vector3(0.75, 0.35, 0.05), Vector3(0.14, 0.14, 0.01), 6, 12, Color(0.9, 0.45, 0.15))
	var shield: Vector3 = Vector3(2.55, 0.62, 0.05)
	mb.add_quad_auto(SOLID, shield + Vector3(-0.36, 0.4, 0.0), shield + Vector3(-0.36, -0.1, 0.0), shield + Vector3(0.36, -0.1, 0.0), shield + Vector3(0.36, 0.4, 0.0), Vector3.BACK, Color(0.85, 0.87, 0.9))
	mb.add_quad_auto(SOLID, shield + Vector3(-0.36, -0.1, 0.0), shield + Vector3(0.36, -0.1, 0.0), shield + Vector3(0.0, -0.5, 0.0), shield + Vector3(0.0, -0.5, 0.0), Vector3.BACK, Color(0.85, 0.87, 0.9))
	_patch(mb, Rect2(shield.x - 0.24, shield.y - 0.02, 0.48, 0.3), FLAG_BLUE, 0.056)
	for edge: Rect2 in [Rect2(-w * 0.5, 0.0, w, 0.07), Rect2(-w * 0.5, h * 0.93, w, 0.07), Rect2(-w * 0.5, 0.0, 0.07, h * 0.95), Rect2(w * 0.5 - 0.07, 0.0, 0.07, h * 0.95)]:
		_patch(mb, edge, Color(0.96, 0.95, 0.9), 0.06)


static func _patch(mb: WorldMeshBuilder, rect: Rect2, color: Color, z: float) -> void:
	mb.add_quad_auto(SOLID, Vector3(rect.position.x, rect.position.y, z), Vector3(rect.end.x, rect.position.y, z), Vector3(rect.end.x, rect.end.y, z), Vector3(rect.position.x, rect.end.y, z), Vector3.BACK, color)

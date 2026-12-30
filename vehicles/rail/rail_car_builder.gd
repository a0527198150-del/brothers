class_name RailCarBuilder
extends RefCounted
## Looks and walkable collision of the freight cars and the diesel engine. Car frame: +Z = front, y 0 = rail head,
## origin in the middle. One mesh per kind and colour (cached); the bogies are separate so they turn in curves.

const LOCO: StringName = &"loco"
const BOX: StringName = &"box"
const FLAT: StringName = &"flat"
const CONTAINER: StringName = &"container"
const TANK: StringName = &"tank"
const GONDOLA: StringName = &"gondola"
const KINDS: Array[StringName] = [LOCO, BOX, FLAT, CONTAINER, TANK, GONDOLA]

## kind -> {length, bogie (distance of the bogie centres from the middle), roof (walking height), half (walkable
## half width), mass}.
const SPECS: Dictionary[StringName, Dictionary] = {
	LOCO: {"length": 16.0, "bogie": 5.2, "roof": 4.25, "half": 1.2, "mass": 110000.0},
	BOX: {"length": 12.6, "bogie": 4.3, "roof": 4.18, "half": 1.4, "mass": 42000.0},
	FLAT: {"length": 12.6, "bogie": 4.3, "roof": 1.28, "half": 1.4, "mass": 26000.0},
	CONTAINER: {"length": 12.6, "bogie": 4.3, "roof": 3.92, "half": 1.2, "mass": 38000.0},
	TANK: {"length": 12.6, "bogie": 4.3, "roof": 3.98, "half": 0.62, "mass": 52000.0},
	GONDOLA: {"length": 12.6, "bogie": 4.3, "roof": 2.2, "half": 1.35, "mass": 60000.0},
}
const BOX_PAINTS: Array[StringName] = [&"box_brown", &"box_green", &"box_yellow", &"box_grey"]
const WHEEL_R: float = 0.46
const GAUGE_HALF: float = 0.72
const FLOOR_Y: float = 1.12


static func get_length(kind: StringName) -> float:
	return float(SPECS[kind]["length"])


static func get_roof(kind: StringName) -> float:
	return float(SPECS[kind]["roof"])


static func get_mesh(kind: StringName, variant: int) -> ArrayMesh:
	var key: StringName = StringName("rail_%s_%d" % [kind, variant])
	var cached: Variant = VehicleCache.get_value(key)
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	match kind:
		LOCO:
			_loco(kit)
		BOX:
			_box(kit, BOX_PAINTS[variant % BOX_PAINTS.size()])
		FLAT:
			_flat(kit, variant)
		CONTAINER:
			_container(kit, [&"hull_blue_old", &"box_brown", &"hull_green_old", &"box_yellow"][variant % 4])
		TANK:
			_tank(kit, &"tank_black" if variant % 2 == 0 else &"tank_white")
		GONDOLA:
			_gondola(kit, &"coal" if variant % 2 == 0 else &"gravel")
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(key, mesh)
	return mesh


## Two axles, side frames, springs. Origin on the rail head, +Z along the track.
static func get_bogie_mesh() -> ArrayMesh:
	var cached: Variant = VehicleCache.get_value(&"rail_bogie")
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var across: Basis = Basis(Vector3.BACK, PI * 0.5)
	for z: float in [-0.9, 0.9]:
		kit.add_cylinder(&"bogie", 0.08, 1.9, Transform3D(across, Vector3(0.0, WHEEL_R, z)), 8)
		for x: float in [-1.0, 1.0]:
			kit.add_cylinder(&"bogie", WHEEL_R, 0.1, Transform3D(across, Vector3(x * GAUGE_HALF, WHEEL_R, z)), 18)
			kit.add_cylinder(&"wheel_rim", WHEEL_R + 0.02, 0.05, Transform3D(across, Vector3(x * (GAUGE_HALF - 0.03), WHEEL_R, z)), 18)
			kit.add_box(&"bogie", Vector3(0.16, 0.3, 0.36), _at(x * 1.0, WHEEL_R + 0.02, z))
	for x: float in [-1.0, 1.0]:
		kit.add_box(&"bogie", Vector3(0.12, 0.2, 2.3), _at(x * 1.0, WHEEL_R + 0.2, 0.0))
		kit.add_box(&"bogie", Vector3(0.12, 0.16, 1.1), _at(x * 1.0, WHEEL_R - 0.12, 0.0))
		for z: float in [-0.16, 0.16]:
			kit.add_cylinder(&"steel_dark", 0.08, 0.26, _at(x * 1.0, WHEEL_R + 0.04, z), 8)
	kit.add_box(&"bogie", Vector3(2.0, 0.22, 0.4), _at(0.0, WHEEL_R + 0.24, 0.0))
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(&"rail_bogie", mesh)
	return mesh


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## Underframe with sills, couplers, brake pipe and steps.
static func _frame(kit: SpecialMeshKit, length: float) -> void:
	var h: float = length * 0.5
	kit.add_box(&"bogie", Vector3(0.5, 0.36, length - 0.2), _at(0.0, FLOOR_Y - 0.26, 0.0))
	for x: float in [-1.0, 1.0]:
		kit.add_box(&"bogie", Vector3(0.12, 0.26, length), _at(x * 1.38, FLOOR_Y - 0.14, 0.0))
	for z: float in [-1.0, 1.0]:
		kit.add_box(&"bogie", Vector3(2.8, 0.26, 0.14), _at(0.0, FLOOR_Y - 0.14, z * (h - 0.07)))
		# Knuckle coupler.
		kit.add_box(&"steel_dark", Vector3(0.18, 0.2, 0.62), _at(0.0, 0.86, z * (h + 0.26)))
		kit.add_box(&"steel_dark", Vector3(0.34, 0.28, 0.2), _at(0.0, 0.86, z * (h + 0.5)))
		kit.add_tube(&"cable", PackedVector3Array([Vector3(0.35, 0.9, z * h), Vector3(0.4, 0.62, z * (h + 0.3)), Vector3(0.3, 0.7, z * (h + 0.56))]), 0.025, 5)
	kit.add_cylinder(&"bogie", 0.2, 1.5, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.7, 0.62, 0.4)), 10)
	kit.add_box(&"bogie", Vector3(0.4, 0.34, 0.5), _at(-0.7, 0.62, -0.3))


## A ladder from [param y0] to [param y1] standing in the plane x or z.
static func _ladder(kit: SpecialMeshKit, base: Vector3, y0: float, y1: float, across: Vector3) -> void:
	for s: float in [-0.21, 0.21]:
		kit.add_tube(&"steel_dark", PackedVector3Array([base + across * s + Vector3.UP * y0, base + across * s + Vector3.UP * y1]), 0.02, 5)
	var rungs: int = int((y1 - y0) / 0.34)
	for i: int in rungs:
		var y: float = y0 + 0.2 + 0.34 * float(i)
		kit.add_tube(&"steel_dark", PackedVector3Array([base + across * -0.21 + Vector3.UP * y, base + across * 0.21 + Vector3.UP * y]), 0.016, 5)


## Where people climb up and down: [foot (outside, local), top (on the roof, local), facing yaw (local)].
static func ladders(kind: StringName) -> Array[Array]:
	var h: float = get_length(kind) * 0.5
	var roof: float = get_roof(kind)
	var half: float = float(SPECS[kind]["half"])
	var out: Array[Array] = []
	if kind == LOCO:
		return [[Vector3(1.85, 0.0, -6.9), Vector3(1.1, 1.75, -6.9), PI * 0.5], [Vector3(-1.85, 0.0, -6.9), Vector3(-1.1, 1.75, -6.9), -PI * 0.5],
				[Vector3(0.0, 1.75, -6.3), Vector3(0.0, roof, -5.0), PI]]
	# Side ladders at two corners, end ladders on both ends (from a lower car or the coupler).
	out.append([Vector3(1.85, 0.0, h - 0.75), Vector3(minf(half, 1.0), roof, h - 0.95), PI * 0.5])
	out.append([Vector3(-1.85, 0.0, -h + 0.75), Vector3(-minf(half, 1.0), roof, -h + 0.95), -PI * 0.5])
	return out


static func _box(kit: SpecialMeshKit, paint: StringName) -> void:
	var l: float = 12.6
	var h: float = l * 0.5
	_frame(kit, l)
	kit.add_box(paint, Vector3(2.86, 2.9, l), _at(0.0, FLOOR_Y + 1.45, 0.0))
	# Vertical ribs and sliding doors.
	for side: float in [-1.0, 1.0]:
		for i: int in 11:
			var z: float = -h + 0.3 + (l - 0.6) * float(i) / 10.0
			if absf(z) > 1.6:
				kit.add_box(paint, Vector3(0.07, 2.74, 0.09), _at(side * 1.455, FLOOR_Y + 1.45, z))
		kit.add_box(paint, Vector3(0.09, 2.6, 2.5), _at(side * 1.47, FLOOR_Y + 1.36, 0.0))
		kit.add_box(&"steel_dark", Vector3(0.05, 0.08, 5.4), _at(side * 1.5, FLOOR_Y + 2.72, 0.6))
		kit.add_box(&"steel_dark", Vector3(0.05, 0.08, 5.4), _at(side * 1.5, FLOOR_Y + 0.05, 0.6))
		kit.add_box(&"steel_dark", Vector3(0.05, 0.5, 0.06), _at(side * 1.53, FLOOR_Y + 1.2, -1.0))
		for z2: float in [-0.7, 0.0, 0.7]:
			kit.add_box(paint, Vector3(0.05, 2.5, 0.06), _at(side * 1.52, FLOOR_Y + 1.36, z2))
	# Roof: low ridge, seams, running board.
	kit.add_panel(&"wagon_roof", Vector3(1.5, 4.0, -h), Vector3(1.5, 4.0, h), Vector3(0.0, 4.14, h), Vector3(0.0, 4.14, -h), Vector3.UP)
	kit.add_panel(&"wagon_roof", Vector3(-1.5, 4.0, -h), Vector3(-1.5, 4.0, h), Vector3(0.0, 4.14, h), Vector3(0.0, 4.14, -h), Vector3.UP)
	for z3: float in [-1.0, 1.0]:
		kit.add_panel(paint, Vector3(1.5, 4.0, z3 * h), Vector3(-1.5, 4.0, z3 * h), Vector3(0.0, 4.14, z3 * h), Vector3(0.0, 4.14, z3 * h), Vector3(0.0, 0.0, z3))
	for i: int in 10:
		kit.add_box(&"wagon_roof", Vector3(2.9, 0.05, 0.05), _at(0.0, 4.08, -h + 0.7 + (l - 1.4) * float(i) / 9.0))
	kit.add_box(&"wood_plank", Vector3(0.62, 0.05, l - 0.1), _at(0.0, 4.16, 0.0))
	_ladder(kit, Vector3(1.5, 0.0, h - 0.75), 0.5, 4.3, Vector3.BACK)
	_ladder(kit, Vector3(-1.5, 0.0, -h + 0.75), 0.5, 4.3, Vector3.BACK)
	# Hand-brake wheel at one end.
	kit.add_cylinder(&"steel_dark", 0.27, 0.05, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.7, 3.3, h + 0.12)), 14)


static func _deck(kit: SpecialMeshKit, l: float) -> void:
	kit.add_box(&"wagon_deck", Vector3(2.86, 0.16, l), _at(0.0, FLOOR_Y + 0.08, 0.0))
	for i: int in 8:
		for x: float in [-1.0, 1.0]:
			kit.add_box(&"bogie", Vector3(0.08, 0.2, 0.12), _at(x * 1.46, FLOOR_Y + 0.02, -l * 0.5 + 0.9 + (l - 1.8) * float(i) / 7.0))


static func _flat(kit: SpecialMeshKit, variant: int) -> void:
	var l: float = 12.6
	_frame(kit, l)
	_deck(kit, l)
	match variant % 3:
		0:
			# Pipes in stakes.
			for row: int in 2:
				for i: int in 4 - row:
					kit.add_cylinder(&"tank_black", 0.28, 8.6, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.87 + 0.58 * float(i) + 0.29 * float(row), 1.58 + 0.5 * float(row), 0.0)), 14)
			for z: float in [-3.4, 0.0, 3.4]:
				for x: float in [-1.0, 1.0]:
					kit.add_box(&"steel_dark", Vector3(0.08, 1.2, 0.1), _at(x * 1.26, 1.88, z))
				kit.add_box(&"canvas", Vector3(2.4, 0.03, 0.06), _at(0.0, 2.4, z))
		1:
			# Crates with a gap to run through.
			for c: Array in [[-0.6, 4.2, 1.5], [0.65, 3.9, 1.0], [-0.5, -3.7, 1.2], [0.7, -4.3, 1.6]]:
				kit.add_box(&"wood_plank", Vector3(1.15, float(c[2]), 1.5), _at(float(c[0]), 1.28 + float(c[2]) * 0.5, float(c[1])))
				kit.add_box(&"wood_dark", Vector3(1.19, 0.08, 1.54), _at(float(c[0]), 1.28 + float(c[2]) * 0.8, float(c[1])))
				kit.add_box(&"wood_dark", Vector3(1.19, 0.08, 1.54), _at(float(c[0]), 1.28 + float(c[2]) * 0.2, float(c[1])))
		_:
			pass


static func _container(kit: SpecialMeshKit, paint: StringName) -> void:
	var l: float = 12.6
	_frame(kit, l)
	_deck(kit, l)
	var w: float = 2.44
	var top: float = 3.88
	var h: float = 6.05
	kit.add_box(paint, Vector3(w, 2.6, h * 2.0), _at(0.0, 2.58, 0.0))
	for side: float in [-1.0, 1.0]:
		for i: int in 38:
			kit.add_box(paint, Vector3(0.05, 2.36, 0.14), _at(side * (w * 0.5 + 0.012), 2.58, -h + 0.22 + (h * 2.0 - 0.44) * float(i) / 37.0))
		for y: float in [1.36, top - 0.06]:
			kit.add_box(paint, Vector3(0.12, 0.14, h * 2.0), _at(side * (w * 0.5 + 0.02), y, 0.0))
	for z: float in [-1.0, 1.0]:
		for x: float in [-1.0, 1.0]:
			kit.add_box(paint, Vector3(0.16, 2.6, 0.16), _at(x * (w * 0.5 - 0.02), 2.58, z * h))
	for x: float in [-0.75, -0.3, 0.3, 0.75]:
		kit.add_tube(&"steel", PackedVector3Array([Vector3(x, 1.4, h + 0.05), Vector3(x, top - 0.1, h + 0.05)]), 0.022, 5)
	for i: int in 12:
		kit.add_box(paint, Vector3(w - 0.1, 0.035, 0.5), _at(0.0, top + 0.02, -h + 0.55 + (h * 2.0 - 1.1) * float(i) / 11.0))
	_ladder(kit, Vector3(1.36, 0.0, l * 0.5 - 0.75), 0.5, 4.0, Vector3.BACK)
	_ladder(kit, Vector3(-1.36, 0.0, -l * 0.5 + 0.75), 0.5, 4.0, Vector3.BACK)


static func _tank(kit: SpecialMeshKit, paint: StringName) -> void:
	var l: float = 12.6
	_frame(kit, l)
	kit.add_box(&"bogie", Vector3(2.6, 0.1, l - 0.2), _at(0.0, FLOOR_Y + 0.02, 0.0))
	var rings: Array[PackedVector3Array] = []
	for row: Array in [[-5.75, 0.55], [-5.6, 0.95], [-5.3, 1.22], [-4.95, 1.3], [4.95, 1.3], [5.3, 1.22], [5.6, 0.95], [5.75, 0.55]]:
		rings.append(SpecialMeshKit.ellipse_ring(float(row[0]), 0.0, 2.55, float(row[1]), float(row[1]), 22))
	kit.add_loft(paint, rings, true, true, true, [], true)
	for z: float in [-3.6, -1.2, 1.2, 3.6]:
		for i: int in 11:
			var a0: float = PI * float(i) / 11.0
			var a1: float = PI * float(i + 1) / 11.0
			kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(cos(a0) * 1.32, 2.55 + sin(a0) * 1.32, z), Vector3(cos(a1) * 1.32, 2.55 + sin(a1) * 1.32, z)]), 0.03, 4)
		for x: float in [-0.8, 0.8]:
			kit.add_box(&"bogie", Vector3(0.3, 0.7, 0.3), _at(x, 1.42, z))
	# Dome, walkway with grating and rails at the dome.
	kit.add_cylinder(paint, 0.55, 0.5, _at(0.0, 4.0, 0.0), 18)
	kit.add_cylinder(&"steel_dark", 0.42, 0.12, _at(0.0, 4.3, 0.0), 16)
	for x: float in [-1.0, 1.0]:
		kit.add_box(&"steel_dark", Vector3(0.5, 0.05, l - 1.6), _at(x * 0.38, 3.95, 0.0))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.1, 1.1]:
			kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(x * 0.66, 3.9, z), Vector3(x * 0.66, 4.9, z)]), 0.02, 5)
		kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(x * 0.66, 4.9, -1.1), Vector3(x * 0.66, 4.9, 1.1)]), 0.02, 5)
	_ladder(kit, Vector3(1.4, 0.0, l * 0.5 - 0.75), 0.5, 4.1, Vector3.BACK)
	_ladder(kit, Vector3(-1.4, 0.0, -l * 0.5 + 0.75), 0.5, 4.1, Vector3.BACK)


static func _gondola(kit: SpecialMeshKit, load: StringName) -> void:
	var l: float = 12.6
	var h: float = l * 0.5
	_frame(kit, l)
	for side: float in [-1.0, 1.0]:
		kit.add_box(&"gondola", Vector3(0.1, 1.5, l), _at(side * 1.4, FLOOR_Y + 0.75, 0.0))
		kit.add_box(&"gondola", Vector3(0.2, 0.12, l), _at(side * 1.4, FLOOR_Y + 1.5, 0.0))
		for i: int in 9:
			kit.add_box(&"gondola", Vector3(0.14, 1.44, 0.14), _at(side * 1.48, FLOOR_Y + 0.74, -h + 0.5 + (l - 1.0) * float(i) / 8.0))
	for z: float in [-1.0, 1.0]:
		kit.add_box(&"gondola", Vector3(2.9, 1.5, 0.1), _at(0.0, FLOOR_Y + 0.75, z * (h - 0.05)))
	# The load: a low heap, walkable.
	var rings: Array[PackedVector3Array] = []
	for i: int in 9:
		var z2: float = lerpf(-h + 0.12, h - 0.12, float(i) / 8.0)
		var bump: float = 2.16 + 0.1 * sin(float(i) * 2.3)
		rings.append(PackedVector3Array([Vector3(1.34, 2.02, z2), Vector3(0.6, bump, z2), Vector3(-0.6, bump + 0.04, z2), Vector3(-1.34, 2.02, z2)]))
	kit.add_loft(load, rings, false, false, false, [], false)
	_ladder(kit, Vector3(1.56, 0.0, h - 0.75), 0.5, 2.7, Vector3.BACK)
	_ladder(kit, Vector3(-1.56, 0.0, -h + 0.75), 0.5, 2.7, Vector3.BACK)


## Road-switcher diesel: low nose, cab, long hood with grilles, walkways with railings, lamps and horns.
static func _loco(kit: SpecialMeshKit) -> void:
	var l: float = 16.0
	var h: float = l * 0.5
	kit.add_box(&"bogie", Vector3(2.7, 0.34, l), _at(0.0, 1.42, 0.0))
	kit.add_box(&"loco_red", Vector3(2.86, 0.14, l), _at(0.0, 1.66, 0.0))
	kit.add_box(&"bogie", Vector3(2.3, 0.75, 4.2), _at(0.0, 0.92, 0.0))
	for z: float in [-1.0, 1.0]:
		kit.add_box(&"loco_red", Vector3(2.86, 0.9, 0.16), _at(0.0, 1.28, z * (h - 0.02)))
		kit.add_box(&"steel_dark", Vector3(0.34, 0.3, 0.5), _at(0.0, 0.86, z * (h + 0.3)))
		# Snow-plough shaped pilot with white stripes.
		kit.add_box(&"steel_dark", Vector3(2.5, 0.5, 0.12), Transform3D(Basis(Vector3.RIGHT, z * 0.35), Vector3(0.0, 0.52, z * (h + 0.05))))
		for x: float in [-1.2, 1.2]:
			for step: int in 3:
				kit.add_box(&"steel_dark", Vector3(0.5, 0.04, 0.26), _at(x * 1.02, 0.5 + 0.38 * float(step), z * (h - 0.55)))
	# Nose, cab, hood.
	kit.add_box(&"loco_red", Vector3(1.9, 1.35, 1.9), _at(0.0, 2.4, 6.3))
	kit.add_box(&"loco_cream", Vector3(1.94, 0.22, 1.94), _at(0.0, 2.35, 6.3))
	kit.add_box(&"loco_red", Vector3(2.8, 2.5, 2.3), _at(0.0, 2.98, 4.2))
	kit.add_box(&"loco_cream", Vector3(2.84, 0.26, 2.34), _at(0.0, 2.5, 4.2))
	kit.add_box(&"window_warm", Vector3(2.84, 0.72, 1.5), _at(0.0, 3.5, 4.25))
	kit.add_box(&"window_warm", Vector3(2.3, 0.7, 2.36), _at(0.0, 3.5, 4.2))
	kit.add_box(&"loco_red", Vector3(0.12, 0.9, 2.38), _at(0.0, 3.5, 4.2))
	kit.add_box(&"wagon_roof", Vector3(2.9, 0.12, 2.5), _at(0.0, 4.28, 4.2))
	kit.add_box(&"loco_red", Vector3(1.9, 2.45, 10.0), _at(0.0, 2.95, -2.0))
	kit.add_box(&"loco_cream", Vector3(1.94, 0.26, 10.04), _at(0.0, 2.5, -2.0))
	kit.add_box(&"wagon_roof", Vector3(1.8, 0.08, 9.9), _at(0.0, 4.2, -2.0))
	for side: float in [-1.0, 1.0]:
		for z: float in [-6.2, -4.9, -0.4, 1.0]:
			kit.add_box(&"steel_dark", Vector3(0.05, 1.0, 1.1), _at(side * 0.96, 3.4, z))
		for i: int in 6:
			kit.add_box(&"loco_red", Vector3(0.04, 1.9, 0.05), _at(side * 0.965, 2.95, -4.0 + 0.62 * float(i)))
		# Walkway railing.
		for i: int in 9:
			var z2: float = -7.6 + 1.25 * float(i)
			kit.add_tube(&"loco_cream", PackedVector3Array([Vector3(side * 1.38, 1.7, z2), Vector3(side * 1.38, 2.7, z2)]), 0.02, 5)
		kit.add_tube(&"loco_cream", PackedVector3Array([Vector3(side * 1.38, 2.7, -7.6), Vector3(side * 1.38, 2.7, 2.4)]), 0.022, 5)
		kit.add_tube(&"loco_cream", PackedVector3Array([Vector3(side * 1.38, 2.7, 5.5), Vector3(side * 1.38, 2.7, 7.6), Vector3(side * 0.4, 2.7, 7.75)]), 0.022, 5)
		# Number boards and lamps.
		kit.add_box(&"head_lamp", Vector3(0.2, 0.2, 0.06), _at(side * 0.14, 4.02, 5.38))
		kit.add_box(&"nav_white", Vector3(0.14, 0.14, 0.06), _at(side * 1.0, 1.95, 8.04))
		kit.add_box(&"tail_lamp", Vector3(0.14, 0.14, 0.06), _at(side * 0.7, 3.8, -7.04))
	for z: float in [-5.4, -3.6]:
		kit.add_cylinder(&"steel_dark", 0.62, 0.16, _at(0.0, 4.28, z), 18)
	kit.add_box(&"steel_dark", Vector3(0.36, 0.34, 0.7), _at(0.0, 4.36, -0.9))
	for x: float in [-0.25, 0.0, 0.25]:
		kit.add_cylinder(&"steel", 0.05, 0.4, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 4.5, 3.9)), 8)
	kit.add_cylinder(&"stripe_red", 0.09, 0.14, _at(0.6, 4.42, 4.4), 10)


## Walkable collision (floors, roofs, walls) for [param body].
static func add_collision(body: CollisionObject3D, kind: StringName, variant: int) -> void:
	var l: float = get_length(kind)
	match kind:
		LOCO:
			BoatHull.add_box(body, Vector3(0.0, 1.35, 0.0), Vector3(2.8, 0.76, l), "Frame")
			BoatHull.add_box(body, Vector3(0.0, 2.4, 6.3), Vector3(1.9, 1.4, 1.9), "Nose")
			BoatHull.add_box(body, Vector3(0.0, 3.03, 4.2), Vector3(2.8, 2.62, 2.35), "Cab")
			BoatHull.add_box(body, Vector3(0.0, 2.98, -2.0), Vector3(1.9, 2.52, 10.0), "Hood")
		BOX:
			BoatHull.add_box(body, Vector3(0.0, (FLOOR_Y + 4.18) * 0.5, 0.0), Vector3(2.9, 4.18 - FLOOR_Y, l), "Box")
		FLAT, CONTAINER:
			BoatHull.add_box(body, Vector3(0.0, FLOOR_Y, 0.0), Vector3(2.86, 0.32, l), "Deck")
			if kind == CONTAINER:
				BoatHull.add_box(body, Vector3(0.0, 2.6, 0.0), Vector3(2.44, 2.64, 12.1), "Container")
			elif variant % 3 == 0:
				BoatHull.add_box(body, Vector3(0.0, 1.8, 0.0), Vector3(2.5, 1.05, 8.6), "Pipes")
			elif variant % 3 == 1:
				for c: Array in [[-0.6, 4.2, 1.5], [0.65, 3.9, 1.0], [-0.5, -3.7, 1.2], [0.7, -4.3, 1.6]]:
					BoatHull.add_box(body, Vector3(float(c[0]), 1.28 + float(c[2]) * 0.5, float(c[1])), Vector3(1.15, float(c[2]), 1.5), "Crate")
		TANK:
			BoatHull.add_box(body, Vector3(0.0, 2.55, 0.0), Vector3(1.9, 2.4, 10.6), "Tank")
			BoatHull.add_box(body, Vector3(0.0, 3.93, 0.0), Vector3(1.3, 0.1, l - 1.2), "Walk")
			BoatHull.add_box(body, Vector3(0.0, FLOOR_Y, 0.0), Vector3(2.6, 0.2, l), "Deck")
		GONDOLA:
			BoatHull.add_box(body, Vector3(0.0, 1.6, 0.0), Vector3(2.7, 1.14, l - 0.2), "Load")
			for side: float in [-1.0, 1.0]:
				BoatHull.add_box(body, Vector3(side * 1.4, FLOOR_Y + 0.78, 0.0), Vector3(0.14, 1.56, l), "Side")
				BoatHull.add_box(body, Vector3(0.0, FLOOR_Y + 0.78, side * (l * 0.5 - 0.05)), Vector3(2.9, 1.56, 0.12), "End")


## Which cars run: [kind, variant] behind the engine. Night = closed box cars only; "chase" = roofs one can run and
## jump along (mission 2.5), low cars at the very end.
static func consist(preset: StringName, seed_value: int) -> Array[Array]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array[Array] = []
	match preset:
		&"night":
			for i: int in RailNumbers.FREIGHT_CARS:
				out.append([BOX, rng.randi() % 4])
		&"chase":
			for kind: StringName in [BOX, BOX, TANK, BOX, CONTAINER, BOX, CONTAINER, TANK, BOX, BOX, GONDOLA, FLAT]:
				out.append([kind, 2 if kind == FLAT else rng.randi() % 4])
		_:
			var pool: Array[StringName] = [BOX, BOX, CONTAINER, CONTAINER, TANK, GONDOLA, FLAT, BOX, GONDOLA, TANK, FLAT, CONTAINER]
			for i: int in RailNumbers.FREIGHT_CARS:
				var k: int = rng.randi() % pool.size()
				out.append([pool[k], rng.randi() % 4])
				pool.remove_at(k)
	return out

class_name VehicleBodiesOpen
extends RefCounted
## Vehicles whose driver sits in the open: police and civil motorcycles, the dirt bike, the bicycle, the tractor
## and the forklift. The rider is part of the mesh (full body) and leans with it.

const P: int = VehicleKit.Part.PAINT_A
const P2: int = VehicleKit.Part.PAINT_B
const FIXED: int = VehicleKit.Part.FIXED
const CHROME: int = VehicleKit.Part.CHROME
const MATTE: int = VehicleKit.Finish.MATTE
const SATIN: int = VehicleKit.Finish.SATIN
const METAL: int = VehicleKit.Finish.METAL
const DARK: Color = Color(0.03, 0.03, 0.033)
const STEEL: Color = Color(0.5, 0.51, 0.53)


static func build(kit: VehicleKit, spec: VehicleSpec) -> void:
	match spec.body:
		&"bicycle":
			_bicycle(kit, spec)
		&"tractor":
			_tractor(kit, spec)
		&"forklift":
			_forklift(kit, spec)
		_:
			_motorcycle(kit, spec)


## A narrow wheel in the middle of a two-wheeler (number 1 = front, 3 = back).
static func _bike_wheel(kit: VehicleKit, number: int, z: float, r: float, w: float, spokes: int, thin: bool) -> void:
	var c: Vector3 = Vector3(0.0, r, z)
	kit.begin_wheel(number, c)
	kit.use(FIXED, VehicleKit.RUBBER, MATTE)
	kit.ring(Transform3D(Basis(Vector3.UP, PI * 0.5), c), r - w * 0.5, w * 0.5, 12 if kit.far else 22, 4 if kit.far else 6)
	kit.use(FIXED, Color(0.6, 0.61, 0.63) if not thin else Color(0.7, 0.71, 0.73), METAL)
	if not kit.far:
		kit.ring(Transform3D(Basis(Vector3.UP, PI * 0.5), c), r - w * 1.05, w * 0.16, 20, 4)
	for i: int in spokes:
		var a: float = TAU * float(i) / float(spokes)
		kit.bar(c, c + Vector3(0.0, cos(a), sin(a)) * (r - w), 0.008 if thin else 0.03, 0.008 if thin else 0.022)
	kit.rod(c - Vector3(w * 0.5, 0, 0), c + Vector3(w * 0.5, 0, 0), 0.035 if thin else 0.06, -1.0, 8)
	if not thin and not kit.far:
		kit.use(FIXED, Color(0.45, 0.46, 0.48), METAL)
		kit.rod(c + Vector3(w * 0.55, 0, 0), c + Vector3(w * 0.6, 0, 0), r * 0.45, r * 0.45, 14)
	kit.end_wheel()


static func _motorcycle(kit: VehicleKit, spec: VehicleSpec) -> void:
	var fz: float = spec.axle_z[0]
	var rz: float = spec.axle_z[1]
	var r: float = spec.wheel_radius
	var police: bool = spec.id == &"motorcycle"
	var dirt: bool = spec.body == &"dirt_bike"
	_bike_wheel(kit, 1, fz, r, spec.wheel_width, 5 if not dirt else 12, dirt)
	_bike_wheel(kit, 3, rz, r, spec.wheel_width * 1.15, 5 if not dirt else 12, dirt)
	var up: float = 0.12 if dirt else 0.0
	var head: Vector3 = Vector3(0.0, 0.93 + up, fz - 0.36)
	# Fork, headstock, handlebar.
	for side: float in [1.0, -1.0]:
		kit.use(CHROME)
		kit.rod(Vector3(0.085 * side, r, fz), Vector3(0.085 * side, 0.92 + up, fz - 0.33), 0.028, 0.024, 8)
		kit.use(FIXED, DARK, SATIN)
		kit.rod(Vector3(0.0, 1.0 + up, fz - 0.4), Vector3(0.33 * side, 1.04 + up, fz - 0.52), 0.014, 0.014, 6)
		kit.use(FIXED, VehicleKit.RUBBER, MATTE)
		kit.rod(Vector3(0.3 * side, 1.036 + up, fz - 0.51), Vector3(0.4 * side, 1.045 + up, fz - 0.55), 0.022, 0.022, 8)
		if not kit.far:
			kit.use(CHROME if not dirt else FIXED, DARK, SATIN)
			kit.rod(Vector3(0.26 * side, 1.05 + up, fz - 0.48), Vector3(0.32 * side, 1.22 + up, fz - 0.46), 0.008, 0.008, 5)
			kit.slab(Vector3(0.33 * side, 1.25 + up, fz - 0.46), Vector3(0.14, 0.09, 0.03), 0.02)
	# Tank and seat as one flowing body.
	var rows: Array[PackedVector3Array] = []
	var line: Array[Vector4] = [Vector4(head.z + 0.02, 0.9, 0.06, 0.05), Vector4(head.z - 0.12, 0.95, 0.14, 0.11), Vector4(head.z - 0.36, 0.95, 0.165,
			0.12), Vector4(head.z - 0.58, 0.88, 0.12, 0.09), Vector4(head.z - 0.66, 0.85, 0.1, 0.06)]
	for q: Vector4 in line:
		var row: PackedVector3Array = PackedVector3Array()
		for k: int in 11:
			var a: float = TAU * float(k) / 10.0
			row.append(Vector3(cos(a) * q.z, q.y + up + sin(a) * q.w, q.x))
		rows.append(row)
	kit.use(P)
	kit.grid_surface(rows, Vector3(0.0, 0.9 + up, head.z - 0.3))
	kit.use(FIXED, Color(0.035, 0.03, 0.03), VehicleKit.Finish.CLOTH)
	kit.slab(Vector3(0.0, 0.83 + up, head.z - 0.82), Vector3(0.3 if not dirt else 0.2, 0.11, 0.42), 0.045)
	kit.slab(Vector3(0.0, 0.88 + up, head.z - 1.14), Vector3(0.24 if not dirt else 0.18, 0.1, 0.32), 0.04)
	# Engine, frame, exhaust.
	kit.use(FIXED, Color(0.16, 0.16, 0.17), METAL)
	kit.slab(Vector3(0.0, 0.42 + up * 0.6, head.z - 0.42), Vector3(0.36, 0.3, 0.4), 0.05)
	kit.use(FIXED, STEEL, METAL)
	for lean: float in [0.35, -0.35]:
		var base: Vector3 = Vector3(0.0, 0.52 + up * 0.6, head.z - 0.42)
		kit.rod(base, base + Vector3(0.0, 0.24, lean * 0.62), 0.1, 0.1, 10)
	kit.use(FIXED, DARK, SATIN)
	kit.bar(Vector3(0.0, 0.88 + up, head.z), Vector3(0.0, 0.34 + up * 0.5, head.z - 0.2), 0.05)
	kit.bar(Vector3(0.0, 0.3 + up * 0.5, head.z - 0.2), Vector3(0.0, 0.32, rz + 0.2), 0.05)
	for side: float in [1.0, -1.0]:
		kit.bar(Vector3(0.1 * side, 0.36, head.z - 0.62), Vector3(0.1 * side, r, rz), 0.045)
		kit.use(FIXED, Color(0.12, 0.12, 0.13), METAL)
		kit.rod(Vector3(0.1 * side, r + 0.02, rz + 0.02), Vector3(0.14 * side, 0.78 + up, rz + 0.12), 0.028, 0.028, 8)
		kit.use(FIXED, DARK, SATIN)
		kit.slab(Vector3(0.24 * side, 0.31 + up * 0.3, head.z - 0.45), Vector3(0.14, 0.03, 0.09), 0.0)
	kit.use(CHROME if not dirt else FIXED, DARK, METAL)
	kit.rod(Vector3(-0.17, 0.36, head.z - 0.3), Vector3(-0.17, 0.3, head.z - 0.6), 0.03, 0.03, 8)
	kit.rod(Vector3(-0.17, 0.3 + up, head.z - 0.6), Vector3(-0.17, 0.36 + up * 2.0, rz - 0.22), 0.05, 0.055, 10)
	# Fenders.
	kit.use(P)
	for wheel: int in 2:
		var z: float = fz if wheel == 0 else rz
		var fr: float = r + (0.045 if not dirt else 0.16)
		var arc: Array[PackedVector3Array] = []
		for k: int in 8:
			var a: float = lerpf(0.35 if wheel == 0 else 0.9, PI - (0.55 if wheel == 0 else 0.15), float(k) / 7.0)
			var cy: float = r + sin(a) * fr
			var cz: float = z + cos(a) * fr
			var half: float = spec.wheel_width * 0.62
			arc.append(PackedVector3Array([Vector3(half, cy - 0.035, cz), Vector3(half * 0.7, cy, cz), Vector3(-half * 0.7, cy, cz), Vector3(-half,
					cy - 0.035, cz)]))
		kit.grid_facing(arc, Vector3.UP)
		kit.grid_facing(arc, Vector3.DOWN)
	# Head lamp, tail lamp, indicators.
	kit.use(CHROME if not dirt else P)
	kit.rod(Vector3(0.0, 0.94 + up, fz - 0.32), Vector3(0.0, 0.94 + up, fz - 0.16), 0.07, 0.1, 12)
	kit.use(VehicleKit.Part.HEAD, VehicleKit.WHITE, 0.0)
	kit.rod(Vector3(0.0, 0.94 + up, fz - 0.17), Vector3(0.0, 0.94 + up, fz - 0.15), 0.088, 0.08, 12)
	kit.use(VehicleKit.Part.TAIL, VehicleKit.WHITE, 0.0)
	kit.slab(Vector3(0.0, 0.8 + up, rz - 0.2), Vector3(0.13, 0.08, 0.05), 0.02)
	for side: float in [1.0, -1.0]:
		if dirt or kit.far:
			break
		VehicleBodies.lamp(kit, VehicleKit.Part.TURN, Vector3(0.17 * side, 0.9, fz - 0.24), Vector3(0.07, 0.045, 0.05), side > 0.0)
		VehicleBodies.lamp(kit, VehicleKit.Part.TURN, Vector3(0.17 * side, 0.78, rz - 0.16), Vector3(0.07, 0.045, 0.05), side > 0.0)
	kit.use(VehicleKit.Part.PLATE)
	kit.decal(Vector3(0.0, 0.62 + up, rz - 0.36 - up), Vector3.LEFT * 0.12, Vector3.UP * 0.06, Rect2(0, 0, 1, 1))
	if police:
		# Windscreen, fairing, panniers with the badge, blue and red lights, radio mast.
		kit.use(P)
		kit.slab(Vector3(0.0, 0.98, fz - 0.24), Vector3(0.46, 0.26, 0.1), 0.05, Basis(Vector3.RIGHT, -0.45))
		kit.use(VehicleKit.Part.GLASS)
		var screen: Array[PackedVector3Array] = []
		for i: int in 5:
			var t: float = float(i) / 4.0
			var x: float = lerpf(-0.2, 0.2, t)
			var back: float = absf(t - 0.5) * 0.16
			screen.append(PackedVector3Array([Vector3(x * 1.1, 1.08, fz - 0.28 - back), Vector3(x, 1.42, fz - 0.44 - back)]))
		kit.grid_facing(screen, Vector3(0, 0.3, 1))
		kit.grid_facing(screen, Vector3(0, -0.3, -1))
		for side: float in [1.0, -1.0]:
			kit.use(P2)
			kit.slab(Vector3(0.31 * side, 0.6, rz + 0.02), Vector3(0.2, 0.36, 0.5), 0.05)
			kit.use(VehicleKit.Part.DECAL, VehicleKit.WHITE, 1.0)
			kit.decal(Vector3(0.415 * side, 0.6, rz + 0.02), Vector3(0, 0, -side) * 0.14, Vector3.UP * 0.14, VehicleDecals.uv(&"badge"))
			VehicleBodies.bar_lamps(kit, [Vector3(0.2 * side, 0.86, fz - 0.17)], Vector3(0.09, 0.06, 0.05), [0 if side > 0.0 else 2])
			VehicleBodies.bar_lamps(kit, [Vector3(0.12 * side, 0.98, rz - 0.22)], Vector3(0.1, 0.07, 0.07), [1 if side > 0.0 else 3])
		kit.use(P2)
		kit.slab(Vector3(0.0, 0.92, rz - 0.12), Vector3(0.36, 0.14, 0.26), 0.04)
		kit.use(FIXED, DARK, SATIN)
		kit.rod(Vector3(-0.14, 0.95, rz - 0.2), Vector3(-0.14, 1.7, rz - 0.32), 0.006, 0.003, 4)
		kit.use(VehicleKit.Part.TINT_DECAL, Color(0.9, 0.92, 0.96), 0.0)
		for side: float in [1.0, -1.0]:
			kit.decal(Vector3(0.168 * side, 0.955, head.z - 0.34), Vector3(0, 0, -side) * 0.17, Vector3.UP * 0.021, VehicleDecals.uv(&"police"))
	var seat: Vector3 = spec.seats[0]
	for i: int in spec.seats.size():
		var at: Vector3 = spec.seats[i]
		var hands: Array[Vector3] = [Vector3(0.36, 1.05 + up, fz - 0.53), Vector3(-0.36, 1.05 + up, fz - 0.53)]
		if i > 0:
			hands = [seat + Vector3(0.2, -0.55, -0.1), seat + Vector3(-0.2, -0.55, -0.1)]
		var feet: Array[Vector3] = [Vector3(0.24, 0.36 + up * 0.3, at.z - 0.02 - 0.12 * float(i)), Vector3(-0.24, 0.36 + up * 0.3, at.z - 0.02 - 0.12
				* float(i))]
		VehicleLoft.person(kit, i, at, hands, true, true, feet, Vector3(0.0, 0.93 + up, at.z - 0.2))


static func _bicycle(kit: VehicleKit, spec: VehicleSpec) -> void:
	var fz: float = spec.axle_z[0]
	var rz: float = spec.axle_z[1]
	var r: float = spec.wheel_radius
	_bike_wheel(kit, 1, fz, r, 0.035, 10 if not kit.far else 0, true)
	_bike_wheel(kit, 3, rz, r, 0.035, 10 if not kit.far else 0, true)
	var crank: Vector3 = Vector3(0.0, 0.3, rz + 0.44)
	var saddle: Vector3 = Vector3(0.0, 0.92, rz + 0.28)
	var stem: Vector3 = Vector3(0.0, 0.86, fz - 0.24)
	kit.use(P)
	for pair: Array in [[crank, saddle + Vector3(0, -0.12, 0)], [crank, stem + Vector3(0, -0.12, 0.03)], [saddle + Vector3(0, -0.16, 0), stem]]:
		kit.rod(pair[0], pair[1], 0.018, 0.018, 6)
	for side: float in [1.0, -1.0]:
		kit.rod(crank, Vector3(0.05 * side, r, rz), 0.01, 0.01, 5)
		kit.rod(saddle + Vector3(0, -0.14, 0), Vector3(0.05 * side, r, rz), 0.009, 0.009, 5)
		kit.rod(stem + Vector3(0, -0.12, 0.03), Vector3(0.05 * side, r, fz), 0.014, 0.01, 5)
	kit.use(FIXED, DARK, SATIN)
	kit.rod(stem, stem + Vector3(0, 0.12, -0.03), 0.014, 0.014, 6)
	kit.rod(stem + Vector3(-0.27, 0.13, -0.06), stem + Vector3(0.27, 0.13, -0.06), 0.012, 0.012, 6)
	kit.slab(saddle, Vector3(0.15, 0.05, 0.26), 0.02)
	kit.rod(crank - Vector3(0.05, 0, 0), crank + Vector3(0.05, 0, 0), 0.09, 0.09, 12)
	kit.use(VehicleKit.Part.TAIL, VehicleKit.WHITE, 0.0)
	kit.slab(Vector3(0.0, 0.76, rz + 0.12), Vector3(0.05, 0.05, 0.03), 0.0)
	kit.use(VehicleKit.Part.HEAD, VehicleKit.WHITE, 0.0)
	kit.slab(stem + Vector3(0.0, 0.06, 0.06), Vector3(0.06, 0.06, 0.05), 0.0)
	var at: Vector3 = spec.seats[0]
	VehicleLoft.person(kit, 0, at, [stem + Vector3(0.25, 0.14, -0.06), stem + Vector3(-0.25, 0.14, -0.06)], true, false, [crank + Vector3(0.11, -0.12,
			0.04), crank + Vector3(-0.11, 0.17, 0.02)], saddle + Vector3(0.0, 0.08, 0.0))


static func _tractor(kit: VehicleKit, spec: VehicleSpec) -> void:
	var fz: float = spec.axle_z[0]
	var rz: float = spec.axle_z[1]
	# Small steered front wheels, big ribbed rear wheels.
	for side: int in 2:
		var sx: float = 1.0 if side == 0 else -1.0
		VehicleLoft.wheel(kit, 1 + side, Vector3(0.66 * sx, 0.42, fz), 0.42, 0.24, 2)
		var c: Vector3 = Vector3(0.78 * sx, spec.wheel_radius, rz)
		VehicleLoft.wheel(kit, 3 + side, c, spec.wheel_radius, 0.42, 2)
		if not kit.far:
			kit.begin_wheel(3 + side, c)
			kit.use(FIXED, VehicleKit.RUBBER * 1.3, MATTE)
			for i: int in 18:
				var a: float = TAU * float(i) / 18.0
				kit.box(Vector3(0.36, 0.05, 0.06), Transform3D(Basis(Vector3.RIGHT, -a), c + Vector3(0.0, cos(a), sin(a)) * (spec.wheel_radius + 0.01)))
			kit.end_wheel()
	kit.use(P)
	kit.slab(Vector3(0.0, 1.05, fz - 0.42), Vector3(0.62, 0.62, 1.5), 0.09)
	kit.use(FIXED, DARK, MATTE)
	kit.slab(Vector3(0.0, 1.02, fz + 0.34), Vector3(0.5, 0.5, 0.03), 0.02)
	kit.slab(Vector3(0.0, 0.66, fz - 0.3), Vector3(0.42, 0.3, 1.7), 0.03)
	for side: float in [1.0, -1.0]:
		VehicleBodies.lamp(kit, VehicleKit.Part.HEAD, Vector3(0.2 * side, 1.24, fz + 0.345), Vector3(0.14, 0.1, 0.03), side > 0.0)
		kit.use(P)
		var arc: Array[PackedVector3Array] = []
		for k: int in 9:
			var a: float = lerpf(0.5, PI - 0.25, float(k) / 8.0)
			var rr: float = spec.wheel_radius + 0.1
			arc.append(PackedVector3Array([Vector3(1.0 * side, spec.wheel_radius + sin(a) * rr, rz + cos(a) * rr), Vector3(0.52 * side, spec.wheel_radius
					+ sin(a) * rr, rz + cos(a) * rr)]))
		kit.grid_facing(arc, Vector3.UP)
		kit.grid_facing(arc, Vector3.DOWN)
		VehicleBodies.lamp(kit, VehicleKit.Part.TAIL, Vector3(0.8 * side, 1.2, rz - 0.78), Vector3(0.16, 0.1, 0.05), side > 0.0)
		kit.use(FIXED, DARK, SATIN)
		kit.bar(Vector3(0.5 * side, 1.1, rz + 0.62), Vector3(0.48 * side, 2.45, rz + 0.5), 0.05)
		kit.bar(Vector3(0.5 * side, 1.5, rz - 0.55), Vector3(0.48 * side, 2.45, rz - 0.5), 0.05)
	kit.use(P)
	kit.slab(Vector3(0.0, 2.48, rz), Vector3(1.24, 0.06, 1.35), 0.03)
	kit.use(FIXED, DARK, MATTE)
	kit.slab(Vector3(0.0, 0.82, rz + 0.2), Vector3(1.0, 0.1, 1.3), 0.0)
	kit.slab(Vector3(0.0, 1.12, rz - 0.05), Vector3(0.46, 0.1, 0.42), 0.03)
	kit.slab(Vector3(0.0, 1.36, rz - 0.28), Vector3(0.46, 0.42, 0.08), 0.03)
	kit.ring(Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0.0, 1.42, rz + 0.48)), 0.18, 0.015, 12, 4)
	kit.use(FIXED, Color(0.2, 0.2, 0.21), METAL)
	kit.rod(Vector3(0.2, 1.36, fz - 0.2), Vector3(0.2, 1.95, fz - 0.2), 0.03, 0.03, 8)
	kit.slab(Vector3(0.0, 0.5, rz - 0.75), Vector3(0.8, 0.08, 0.3), 0.0)
	var at: Vector3 = spec.seats[0]
	VehicleLoft.person(kit, 0, at, [Vector3(0.16, 1.48, rz + 0.44), Vector3(-0.16, 1.48, rz + 0.44)], true, false, [Vector3(0.24, 0.92, rz + 0.52),
			Vector3(-0.24, 0.92, rz + 0.52)], Vector3(0.0, 1.2, rz - 0.08))


static func _forklift(kit: VehicleKit, spec: VehicleSpec) -> void:
	var fz: float = spec.axle_z[0]
	var rz: float = spec.axle_z[1]
	VehicleBodies._wheels(kit, spec, 2)
	kit.use(P)
	kit.slab(Vector3(0.0, 0.62, (fz + rz) * 0.5 - 0.1), Vector3(1.04, 0.56, 1.5), 0.08)
	kit.use(FIXED, Color(0.07, 0.07, 0.075), SATIN)
	kit.slab(Vector3(0.0, 0.7, rz - 0.34), Vector3(1.06, 0.72, 0.36), 0.1)
	kit.slab(Vector3(0.0, 0.98, rz + 0.36), Vector3(0.5, 0.12, 0.46), 0.04)
	kit.slab(Vector3(0.0, 1.22, rz + 0.12), Vector3(0.48, 0.42, 0.09), 0.03)
	for side: float in [1.0, -1.0]:
		kit.bar(Vector3(0.46 * side, 0.88, fz - 0.12), Vector3(0.42 * side, 2.08, fz - 0.42), 0.06)
		kit.bar(Vector3(0.46 * side, 1.0, rz - 0.2), Vector3(0.42 * side, 2.08, rz + 0.05), 0.06)
		# Mast rails and forks.
		kit.use(FIXED, Color(0.12, 0.12, 0.13), METAL)
		kit.bar(Vector3(0.32 * side, 0.12, fz + 0.36), Vector3(0.32 * side, 2.15, fz + 0.36), 0.07, 0.09)
		kit.bar(Vector3(0.24 * side, 0.09, fz + 0.45), Vector3(0.24 * side, 0.07, fz + 1.4), 0.035, 0.11)
		kit.bar(Vector3(0.24 * side, 0.08, fz + 0.46), Vector3(0.24 * side, 0.62, fz + 0.46), 0.1, 0.04)
		VehicleBodies.lamp(kit, VehicleKit.Part.HEAD, Vector3(0.4 * side, 1.92, fz - 0.34), Vector3(0.1, 0.1, 0.06), side > 0.0)
		VehicleBodies.lamp(kit, VehicleKit.Part.TAIL, Vector3(0.42 * side, 1.95, rz - 0.02), Vector3(0.09, 0.09, 0.05), side > 0.0)
		kit.use(FIXED, Color(0.07, 0.07, 0.075), SATIN)
	for i: int in 6:
		kit.bar(Vector3(-0.42, 2.09, lerpf(fz - 0.42, rz + 0.05, float(i) / 5.0)), Vector3(0.42, 2.09, lerpf(fz - 0.42, rz + 0.05, float(i) / 5.0)), 0.04)
	kit.use(FIXED, Color(0.12, 0.12, 0.13), METAL)
	for y: float in [0.45, 0.66, 1.2, 2.1]:
		kit.bar(Vector3(-0.36, y, fz + 0.4), Vector3(0.36, y, fz + 0.4), 0.07)
	kit.ring(Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(0.0, 1.18, fz - 0.24)), 0.15, 0.014, 12, 4)
	VehicleBodies.bar_lamps(kit, [Vector3(0.0, 2.17, rz + 0.12)], Vector3(0.12, 0.12, 0.12), [0], [Color(1.0, 0.5, 0.03)])
	var at: Vector3 = spec.seats[0]
	VehicleLoft.person(kit, 0, at, [Vector3(0.12, 1.24, fz - 0.28), Vector3(-0.12, 1.24, fz - 0.28)], true, false, [Vector3(0.18, 0.62, fz - 0.12), Vector3(
			-0.18, 0.62, fz - 0.12)], Vector3(0.0, 1.08, rz + 0.34))

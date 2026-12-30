class_name HelicopterBuilder
extends RefCounted
## The two helicopters, lofted: the police one (navy and white, emblem, searchlight, camera ball, strobes) and the Fox's
## private one (black with a gold line). See-through canopy with seats and panel behind it. Frame: +Z = nose, origin
## on the ground between the skids.

## z, centre height, half width, half height.
const BODY: Array[Array] = [
	[3.35, 1.16, 0.1, 0.1], [3.2, 1.18, 0.4, 0.34], [2.9, 1.24, 0.64, 0.56], [2.4, 1.36, 0.8, 0.76], [1.7, 1.48, 0.9, 0.93],
	[0.9, 1.56, 0.94, 1.02], [0.0, 1.58, 0.94, 1.03], [-0.9, 1.6, 0.92, 1.0], [-1.6, 1.7, 0.8, 0.84], [-2.3, 1.86, 0.55, 0.58],
	[-3.0, 2.0, 0.33, 0.37], [-3.8, 2.07, 0.24, 0.27], [-6.3, 2.2, 0.15, 0.18],
]
const RING: int = 28
const POWER: float = 0.86
const ROTOR_Y: float = 3.42
const ROTOR_Z: float = 0.05
const ROTOR_R: float = 5.1
const TAIL_ROTOR: Vector3 = Vector3(0.3, 2.75, -6.35)
const SEAT_PILOT: Vector3 = Vector3(-0.42, 0.72, 1.35)
const SEAT_LEFT: Vector3 = Vector3(0.42, 0.72, 1.35)
const SEATS_BACK: Array[Vector3] = [Vector3(-0.5, 0.72, -0.35), Vector3(0.5, 0.72, -0.35)]
const SEAT_TOP: float = 0.36
const LAMP: Vector3 = Vector3(0.0, 0.5, 2.3)
const CAMERA_BALL: Vector3 = Vector3(0.0, 0.62, 2.75)


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## Body section at [param z]: x = centre height, y = half width, z = half height.
static func section(z: float) -> Vector3:
	for i: int in BODY.size() - 1:
		var a: Array = BODY[i]
		var b: Array = BODY[i + 1]
		if z <= float(a[0]) and z >= float(b[0]):
			var u: float = (float(a[0]) - z) / (float(a[0]) - float(b[0]))
			return Vector3(lerpf(a[1], b[1], u), lerpf(a[2], b[2], u), lerpf(a[3], b[3], u))
	var last: Array = BODY[BODY.size() - 1] if z < 0.0 else BODY[0]
	return Vector3(last[1], last[2], last[3])


## Part of the body's skin: z0 > z1, angles in degrees (0 = left side +X, 90 = top), [param grow] metres outward.
static func patch(kit: SpecialMeshKit, id: StringName, z0: float, z1: float, a0: float, a1: float, grow: float = 0.0,
		inward: bool = false, cap_start: bool = false, cap_end: bool = false) -> void:
	var zs: Array[float] = [z0]
	for row: Array in BODY:
		if float(row[0]) < z0 - 0.02 and float(row[0]) > z1 + 0.02:
			zs.append(row[0])
	zs.append(z1)
	var full: bool = a1 - a0 >= 359.0
	var n: int = RING if full else maxi(3, int((a1 - a0) / 360.0 * float(RING)) + 1)
	var rings: Array[PackedVector3Array] = []
	for z: float in zs:
		var s: Vector3 = section(z)
		var ring: PackedVector3Array = PackedVector3Array()
		for i: int in n:
			var a: float = deg_to_rad(a0 + (a1 - a0) * float(i) / float(n if full else n - 1))
			var c: float = cos(a)
			var q: float = sin(a)
			ring.append(Vector3(signf(c) * pow(absf(c), POWER) * (s.y + grow), s.x + signf(q) * pow(absf(q), POWER) * (s.z + grow), z))
		rings.append(ring)
	kit.add_skin(id, rings, full, cap_start, cap_end, inward)


static func body_mesh(police: bool) -> ArrayMesh:
	var key: StringName = &"heli_police" if police else &"heli_private"
	var cached: Variant = VehicleCache.get_value(key)
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var main: StringName = &"heli_navy" if police else &"heli_black"
	var line: StringName = &"heli_white" if police else &"heli_gold"
	# Skin with openings for the glass: nose bubble, front and back doors.
	patch(kit, main, 3.35, 2.95, 0.0, 360.0, 0.0, false, true)
	patch(kit, main, 2.95, 1.75, 158.0, 382.0)
	patch(kit, main, 1.75, -1.0, 176.0, 364.0)
	patch(kit, main, 1.75, -1.0, 48.0, 132.0)
	patch(kit, main, 1.75, 1.66, 0.0, 50.0)
	patch(kit, main, 1.75, 1.66, 130.0, 180.0)
	for z: float in [0.38, -1.0]:
		patch(kit, main, z + 0.12, z, 2.0, 50.0)
		patch(kit, main, z + 0.12, z, 130.0, 178.0)
	patch(kit, main, -1.0, -6.3, 0.0, 360.0, 0.0, false, false, true)
	# Lining seen through the glass.
	patch(kit, &"plane_dark", 3.0, -1.0, 170.0, 370.0, -0.04, true)
	patch(kit, &"plane_dark", 1.75, -1.0, 46.0, 134.0, -0.04, true)
	kit.add_box(&"plane_dark", Vector3(1.6, 1.7, 0.05), _at(0.0, 1.55, -0.96))
	# Glass and its frames.
	patch(kit, &"glass_clear", 2.95, 1.75, 22.0, 158.0, 0.004)
	patch(kit, &"glass_clear", 1.68, 0.5, 2.0, 50.0, 0.004)
	patch(kit, &"glass_clear", 1.68, 0.5, 130.0, 178.0, 0.004)
	patch(kit, &"glass_clear", 0.38, -0.88, 2.0, 50.0, 0.004)
	patch(kit, &"glass_clear", 0.38, -0.88, 130.0, 178.0, 0.004)
	patch(kit, main, 2.97, 1.72, 87.5, 92.5, 0.012)
	for a: float in [20.0, 156.0]:
		patch(kit, &"rubber_black", 2.95, 1.75, a, a + 4.0, 0.01)
	patch(kit, &"rubber_black", 2.98, 2.94, 20.0, 160.0, 0.012)
	# Stripe along the side, narrower toward the tail; door lines.
	for side: int in 2:
		var mirror: bool = side == 1
		var ang: Callable = func(a: float, b: float) -> Vector2: return Vector2(180.0 - b, 180.0 - a) if mirror else Vector2(a, b)
		var w: Vector2 = ang.call(-26.0, -8.0)
		patch(kit, line, 2.85, -2.2, w.x, w.y, 0.008)
		w = ang.call(-26.0, 0.0)
		patch(kit, line, -2.2, -5.6, w.x, w.y, 0.008)
		for z: float in [1.72, 0.46, -0.98]:
			w = ang.call(-62.0, 52.0)
			patch(kit, &"rubber_black", z, z - 0.018, w.x, w.y, 0.011)
		w = ang.call(-63.0, -61.5)
		patch(kit, &"rubber_black", 1.72, -0.98, w.x, w.y, 0.011)
		for z: float in [0.62, -0.72]:
			var s: Vector3 = section(z)
			kit.add_box(&"chrome", Vector3(0.03, 0.03, 0.16), _at((-1.0 if mirror else 1.0) * (s.y + 0.02), 1.42, z))
	# Engine deck, intakes, exhausts, mast.
	var cowl: Array[PackedVector3Array] = []
	for row: Array in [[1.35, 2.5, 0.2, 0.06], [1.05, 2.62, 0.46, 0.2], [0.5, 2.72, 0.56, 0.3], [-0.6, 2.72, 0.58, 0.32], [-1.5, 2.6, 0.5, 0.3], [-2.4, 2.36, 0.24, 0.16]]:
		cowl.append(SpecialMeshKit.ellipse_ring(row[0], 0.0, row[1], row[2], row[3], 18, 0.8))
	# White back on the police machine: the pilot's chase view sees it against dark streets.
	kit.add_skin(line if police else main, cowl, true, true, true)
	if police:
		patch(kit, line, -2.3, -5.9, 58.0, 122.0, 0.008)
	for x: float in [-1.0, 1.0]:
		kit.add_box(&"steel_dark", Vector3(0.06, 0.2, 0.42), _at(x * 0.54, 2.74, 0.45))
		kit.add_cylinder(&"steel_dark", 0.13, 0.5, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, x * 0.35), Vector3(x * 0.42, 2.72, -1.65)), 14)
	kit.add_cylinder(&"steel_dark", 0.11, 0.62, _at(0.0, 3.14, ROTOR_Z), 12)
	kit.add_cylinder(&"steel", 0.24, 0.08, _at(0.0, 3.06, ROTOR_Z), 14)
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0
		kit.add_tube(&"steel", PackedVector3Array([Vector3(cos(a) * 0.22, 2.95, ROTOR_Z + sin(a) * 0.22), Vector3(cos(a) * 0.2, 3.38, ROTOR_Z + sin(a) * 0.2)]), 0.018, 6)
	# Tail: fin, stabiliser with end plates, guard.
	_blade_surface(kit, main, Vector3(0.0, 1.55, -6.05), Vector3(0.0, 3.35, -6.75), 0.75, 0.5, 0.09)
	_blade_surface(kit, line, Vector3(0.0, 2.75, -6.52), Vector3(0.0, 3.36, -6.76), 0.56, 0.5, 0.1)
	_blade_surface(kit, line if police else main, Vector3(-1.25, 2.12, -5.1), Vector3(1.25, 2.12, -5.1), 0.42, 0.42, 0.06)
	for x: float in [-1.25, 1.25]:
		_blade_surface(kit, line, Vector3(x, 1.85, -5.12), Vector3(x, 2.5, -5.2), 0.5, 0.38, 0.04)
	kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(0.0, 1.95, -5.9), Vector3(0.0, 1.4, -6.5), Vector3(0.0, 1.42, -6.9)]), 0.025, 6)
	kit.add_cylinder(&"steel_dark", 0.07, 0.34, Transform3D(Basis(Vector3.BACK, PI * 0.5), TAIL_ROTOR - Vector3(0.14, 0.0, 0.0)), 10)
	# Skids.
	for x: float in [-1.0, 1.0]:
		kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(x * 1.12, 0.3, 2.35), Vector3(x * 1.12, 0.1, 2.1), Vector3(x * 1.12, 0.05, 1.8), Vector3(x * 1.12, 0.05, -1.75), Vector3(x * 1.12, 0.09, -1.95)]), 0.045, 8)
		for z: float in [1.15, -0.95]:
			kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(x * 1.12, 0.05, z), Vector3(x * 0.98, 0.34, z), Vector3(x * 0.6, 0.58, z), Vector3(0.0, 0.64, z)]), 0.04, 8)
		kit.add_box(&"steel", Vector3(0.2, 0.03, 1.5), _at(x * 1.03, 0.34, 0.6))
		for z: float in [0.0, 1.2]:
			kit.add_box(&"steel", Vector3(0.06, 0.05, 0.05), _at(x * 0.98, 0.3, z))
	_cabin(kit)
	if police:
		# Searchlight on its fork, camera ball, loudspeaker, antennas.
		kit.add_cylinder(&"steel_dark", 0.06, 0.2, _at(LAMP.x, LAMP.y + 0.16, LAMP.z), 10)
		kit.add_ellipsoid(&"plane_dark", CAMERA_BALL, Vector3(0.17, 0.17, 0.17), 14, 10)
		kit.add_box(&"glass", Vector3(0.14, 0.12, 0.04), _at(CAMERA_BALL.x, CAMERA_BALL.y - 0.01, CAMERA_BALL.z + 0.15))
		kit.add_cylinder(&"plane_dark", 0.05, 0.12, _at(CAMERA_BALL.x, CAMERA_BALL.y + 0.18, CAMERA_BALL.z), 10)
		kit.add_box(&"plane_dark", Vector3(0.3, 0.2, 0.36), _at(0.62, 0.62, 0.3))
	for z: float in [-2.8, -4.2]:
		kit.add_box(&"plane_dark", Vector3(0.02, 0.36, 0.1), _at(0.0, section(z).x + section(z).z + 0.15, z))
	kit.add_box(&"nav_red", Vector3(0.05, 0.05, 0.1), _at(0.97, 1.05, 1.75))
	kit.add_box(&"nav_green", Vector3(0.05, 0.05, 0.1), _at(-0.97, 1.05, 1.75))
	kit.add_box(&"nav_white", Vector3(0.06, 0.06, 0.06), _at(0.0, 3.4, -6.86))
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(key, mesh)
	return mesh


## A thin tapered surface (fin, stabiliser, blade) from [param a] to [param b]; chord along Z, thickness across.
static func _blade_surface(kit: SpecialMeshKit, id: StringName, a: Vector3, b: Vector3, chord_a: float, chord_b: float, thick: float) -> void:
	var span: Vector3 = (b - a).normalized()
	var across: Vector3 = Vector3(0.0, 0.0, 1.0).cross(span).normalized()
	var rings: Array[PackedVector3Array] = []
	for k: int in 2:
		var p: Vector3 = a if k == 0 else b
		var c: float = chord_a if k == 0 else chord_b
		var ring: PackedVector3Array = PackedVector3Array()
		for q: Vector2 in [Vector2(0.5, 0.0), Vector2(0.32, 0.42), Vector2(0.0, 0.5), Vector2(-0.5, 0.06), Vector2(-0.5, -0.06), Vector2(0.0, -0.5), Vector2(0.32, -0.42)]:
			ring.append(p + Vector3(0.0, 0.0, q.x * c) + across * q.y * thick)
		rings.append(ring)
	kit.add_skin(id, rings, true, true, true)


static func _cabin(kit: SpecialMeshKit) -> void:
	kit.add_box(&"metro_floor", Vector3(1.6, 0.05, 3.6), _at(0.0, 0.7, 0.9))
	for s: Vector3 in [SEAT_PILOT, SEAT_LEFT] + SEATS_BACK:
		kit.add_box(&"seat_blue", Vector3(0.48, 0.12, 0.46), _at(s.x, s.y + SEAT_TOP - 0.05, s.z))
		kit.add_box(&"seat_blue", Vector3(0.46, 0.68, 0.1), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(s.x, s.y + SEAT_TOP + 0.32, s.z - 0.27)))
		kit.add_box(&"plane_dark", Vector3(0.4, 0.3, 0.36), _at(s.x, s.y + 0.14, s.z))
	kit.add_box(&"plane_dark", Vector3(1.05, 0.34, 0.3), Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.0, 1.34, 2.2)))
	kit.add_box(&"screen", Vector3(0.36, 0.22, 0.02), Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(-0.28, 1.39, 2.04)))
	kit.add_box(&"screen", Vector3(0.36, 0.22, 0.02), Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.28, 1.39, 2.04)))
	kit.add_box(&"plane_dark", Vector3(0.28, 0.5, 0.5), _at(0.0, 0.95, 1.95))
	kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(-0.42, 0.75, 1.78), Vector3(-0.42, 1.2, 1.68)]), 0.018, 6)


## Turning blades; [param tail] = the small rotor (turns about X).
static func rotor_mesh(tail: bool) -> ArrayMesh:
	var key: StringName = &"heli_rotor_tail" if tail else &"heli_rotor"
	var cached: Variant = VehicleCache.get_value(key)
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	if tail:
		for i: int in 4:
			var b: Basis = Basis(Vector3.RIGHT, TAU * float(i) / 4.0)
			kit.add_box(&"blade", Vector3(0.025, 0.78, 0.12), Transform3D(b * Basis(Vector3.UP, 0.25), b * Vector3(0.0, 0.46, 0.0)))
			kit.add_box(&"warn_red", Vector3(0.027, 0.12, 0.122), Transform3D(b * Basis(Vector3.UP, 0.25), b * Vector3(0.0, 0.78, 0.0)))
		kit.add_cylinder(&"steel", 0.08, 0.08, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), 12)
	else:
		for i: int in 4:
			var b: Basis = Basis(Vector3.UP, TAU * float(i) / 4.0)
			kit.add_box(&"steel_dark", Vector3(0.7, 0.06, 0.1), Transform3D(b, b * Vector3(0.45, 0.0, 0.0)))
			kit.add_box(&"blade", Vector3(ROTOR_R - 0.75, 0.022, 0.27), Transform3D(b * Basis(Vector3.BACK, -0.012) * Basis(Vector3.RIGHT, 0.07), b * Vector3(0.75 + (ROTOR_R - 0.75) * 0.5, -0.02, 0.0)))
			kit.add_box(&"paint_yellow", Vector3(0.18, 0.024, 0.272), Transform3D(b * Basis(Vector3.BACK, -0.012) * Basis(Vector3.RIGHT, 0.07), b * Vector3(ROTOR_R - 0.1, -0.045, 0.0)))
		kit.add_cylinder(&"steel", 0.17, 0.12, Transform3D.IDENTITY, 14)
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(key, mesh)
	return mesh


## The blurred disc of a fast rotor.
static func blur_mesh(radius: float) -> ArrayMesh:
	var key: StringName = StringName("heli_blur_%d" % int(radius * 100.0))
	var cached: Variant = VehicleCache.get_value(key)
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	kit.add_cylinder(&"rotor_blur", radius, 0.004, Transform3D.IDENTITY, 48)
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(key, mesh)
	return mesh


## Two swivelling lamp housing meshes would be two draw calls: one small one for the searchlight head.
static func lamp_mesh() -> ArrayMesh:
	var cached: Variant = VehicleCache.get_value(&"heli_lamp")
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	kit.add_cylinder(&"plane_dark", 0.17, 0.3, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 18)
	kit.add_cylinder(&"head_lamp", 0.145, 0.02, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, 0.155)), 18)
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(&"heli_lamp", mesh)
	return mesh


static func add_collision(body: CollisionObject3D) -> void:
	BoatHull.add_box(body, Vector3(0.0, 1.5, 0.75), Vector3(1.85, 2.0, 4.6), "Cabin")
	BoatHull.add_box(body, Vector3(0.0, 2.0, -4.0), Vector3(0.5, 0.7, 5.0), "Boom")
	BoatHull.add_box(body, Vector3(0.0, 0.25, 0.1), Vector3(2.3, 0.5, 3.6), "Skids")

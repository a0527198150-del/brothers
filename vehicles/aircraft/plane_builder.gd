class_name PlaneBuilder
extends RefCounted
## Small propeller planes, lofted: a high-wing four-seater (white and blue; Graves's one dark) and a yellow crop duster
## with spray bars. Frame: +Z = nose, origin on the ground under the wing, sitting level on its wheels.

const LIGHT: StringName = &"light_plane"
const DARK: StringName = &"dark_plane"
const DUSTER: StringName = &"crop_duster"
const KINDS: Array[StringName] = [LIGHT, DARK, DUSTER]

const SPAN_HALF: float = 5.3
const NOSE_Z: float = 2.75
const PROP_Y: float = 1.42
const PROP_R: float = 0.98
const SEAT: Vector3 = Vector3(0.26, 0.92, 0.35)
const SEAT_TOP: float = 0.3
## The crop duster sits on its tail wheel: nose up by this angle about its main wheels.
const DUSTER_SIT: float = 0.16
const DUSTER_AXLE_Z: float = 0.75
## z, centre height, half width, half height.
const BODY: Array[Array] = [
	[2.62, 1.4, 0.3, 0.3], [2.5, 1.4, 0.4, 0.38], [2.0, 1.4, 0.48, 0.46], [1.3, 1.42, 0.54, 0.54], [0.7, 1.56, 0.58, 0.68],
	[-0.3, 1.6, 0.58, 0.7], [-1.1, 1.56, 0.5, 0.6], [-2.2, 1.52, 0.33, 0.4], [-3.6, 1.56, 0.17, 0.23], [-4.7, 1.62, 0.06, 0.14],
]
const BODY_DUSTER: Array[Array] = [
	[2.62, 1.35, 0.42, 0.42], [2.45, 1.35, 0.52, 0.52], [1.7, 1.36, 0.54, 0.56], [0.9, 1.42, 0.54, 0.66], [0.2, 1.5, 0.52, 0.76],
	[-0.5, 1.5, 0.48, 0.74], [-1.2, 1.42, 0.4, 0.56], [-2.4, 1.38, 0.28, 0.4], [-3.8, 1.42, 0.15, 0.24], [-4.7, 1.5, 0.06, 0.15],
]
const RING: int = 22
const POWER: float = 0.78


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _table(kind: StringName) -> Array[Array]:
	return BODY_DUSTER if kind == DUSTER else BODY


static func section(kind: StringName, z: float) -> Vector3:
	var t: Array[Array] = _table(kind)
	for i: int in t.size() - 1:
		if z <= float(t[i][0]) and z >= float(t[i + 1][0]):
			var u: float = (float(t[i][0]) - z) / (float(t[i][0]) - float(t[i + 1][0]))
			return Vector3(lerpf(t[i][1], t[i + 1][1], u), lerpf(t[i][2], t[i + 1][2], u), lerpf(t[i][3], t[i + 1][3], u))
	var last: Array = t[t.size() - 1] if z < 0.0 else t[0]
	return Vector3(last[1], last[2], last[3])


static func _patch(kit: SpecialMeshKit, kind: StringName, id: StringName, z0: float, z1: float, a0: float, a1: float, grow: float = 0.0,
		inward: bool = false, cap_a: bool = false, cap_b: bool = false) -> void:
	var zs: Array[float] = [z0]
	for row: Array in _table(kind):
		if float(row[0]) < z0 - 0.02 and float(row[0]) > z1 + 0.02:
			zs.append(row[0])
	zs.append(z1)
	var full: bool = a1 - a0 >= 359.0
	var n: int = RING if full else maxi(3, int((a1 - a0) / 360.0 * float(RING)) + 2)
	var rings: Array[PackedVector3Array] = []
	for z: float in zs:
		var s: Vector3 = section(kind, z)
		var ring: PackedVector3Array = PackedVector3Array()
		for i: int in n:
			var a: float = deg_to_rad(a0 + (a1 - a0) * float(i) / float(n if full else n - 1))
			ring.append(Vector3(signf(cos(a)) * pow(absf(cos(a)), POWER) * (s.y + grow), s.x + signf(sin(a)) * pow(absf(sin(a)), POWER) * (s.z + grow), z))
		rings.append(ring)
	kit.add_skin(id, rings, full, cap_a, cap_b, inward)


static func body_mesh(kind: StringName) -> ArrayMesh:
	var key: StringName = StringName("plane_%s" % kind)
	var cached: Variant = VehicleCache.get_value(key)
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var main: StringName = {LIGHT: &"plane_white", DARK: &"plane_dark", DUSTER: &"plane_yellow"}[kind]
	var trim: StringName = {LIGHT: &"plane_blue", DARK: &"stripe_silver", DUSTER: &"plane_blue"}[kind]
	var duster: bool = kind == DUSTER
	var glass_front: float = 0.55 if duster else 1.28
	var glass_back: float = -0.75 if duster else -0.95
	_patch(kit, kind, main, 2.62, glass_front, 0.0, 360.0, 0.0, false, true)
	_patch(kit, kind, main, glass_back, -4.7, 0.0, 360.0, 0.0, false, false, true)
	if duster:
		# One-man cockpit high behind the tank.
		_patch(kit, kind, main, glass_front, glass_back, 140.0, 400.0)
		_patch(kit, kind, &"glass_clear", glass_front, glass_back, 38.0, 142.0, 0.004)
		_patch(kit, kind, &"plane_dark", glass_front, glass_back, 150.0, 390.0, -0.03, true)
		for z: float in [glass_front, -0.1, glass_back + 0.03]:
			_patch(kit, kind, main, z, z - 0.05, 38.0, 142.0, 0.012)
	else:
		_patch(kit, kind, main, glass_front, glass_back, 172.0, 368.0)
		_patch(kit, kind, main, 0.62, glass_back, 58.0, 122.0)
		_patch(kit, kind, &"plane_dark", 1.2, glass_back, 170.0, 370.0, -0.03, true)
		_patch(kit, kind, &"plane_dark", 0.62, glass_back, 56.0, 124.0, -0.03, true)
		_patch(kit, kind, &"glass_clear", glass_front, 0.66, 8.0, 172.0, 0.003)
		for a: Vector2 in [Vector2(10.0, 58.0), Vector2(122.0, 170.0)]:
			_patch(kit, kind, &"glass_clear", 0.62, glass_back, a.x, a.y, 0.003)
			for z: float in [0.66, -0.22, glass_back + 0.06]:
				_patch(kit, kind, main, z, z - 0.07, a.x - 6.0, a.y + 2.0, 0.008)
		_patch(kit, kind, main, glass_front, 0.6, 88.0, 92.0, 0.01)
	# Trim stripe, exhaust, intakes, spinner.
	for side: int in 2:
		var w: Vector2 = Vector2(-16.0, -2.0) if side == 0 else Vector2(182.0, 196.0)
		_patch(kit, kind, trim, 2.3, -4.2, w.x, w.y, 0.006)
	for x: float in [-1.0, 1.0]:
		kit.add_box(&"steel_dark", Vector3(0.2, 0.13, 0.05), _at(x * 0.22, 1.52, NOSE_Z - 0.1))
	kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(-0.3, 0.98, 1.9), Vector3(-0.34, 0.86, 1.7)]), 0.04, 8)
	_wings(kit, main, trim, duster)
	_tail(kit, main, trim)
	_gear(kit, main, duster)
	_cabin(kit, duster)
	kit.add_box(&"nav_red", Vector3(0.06, 0.05, 0.14), _at(SPAN_HALF + 0.02, 1.21 if duster else 2.34, 0.3))
	kit.add_box(&"nav_green", Vector3(0.06, 0.05, 0.14), _at(-SPAN_HALF - 0.02, 1.21 if duster else 2.34, 0.3))
	kit.add_box(&"head_lamp", Vector3(0.2, 0.12, 0.03), _at(0.0, 1.12, NOSE_Z - 0.12))
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(key, mesh)
	return mesh


## Airfoil ring at span position [param x].
static func _foil(x: float, y: float, z: float, chord: float, thick: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for p: Vector2 in [Vector2(0.5, 0.0), Vector2(0.44, 0.42), Vector2(0.28, 0.62), Vector2(0.0, 0.52), Vector2(-0.5, 0.03), Vector2(-0.5, -0.03), Vector2(0.0, -0.3), Vector2(0.3, -0.36), Vector2(0.45, -0.26)]:
		out.append(Vector3(x, y + p.y * thick, z + p.x * chord))
	return out


static func _wings(kit: SpecialMeshKit, main: StringName, trim: StringName, duster: bool) -> void:
	var y: float = 0.86 if duster else 2.24
	var rise: float = 0.35 if duster else 0.1
	var z: float = 0.25
	for side: float in [-1.0, 1.0]:
		var root: float = 0.4 if duster else 0.0
		var rings: Array[PackedVector3Array] = []
		for s: Array in [[root, 0.0, 1.62], [3.2, 0.55, 1.56], [SPAN_HALF - 0.2, 0.95, 1.1], [SPAN_HALF, 1.0, 0.7]]:
			rings.append(_foil(side * float(s[0]), y + rise * float(s[1]), z, s[2], 0.17))
		kit.add_skin(main, rings, true, false, true)
		var tip: Array[PackedVector3Array] = [_foil(side * (SPAN_HALF - 0.75), y + rise * 0.85, z, 1.28, 0.19), _foil(side * (SPAN_HALF - 0.45), y + rise * 0.92, z, 1.22, 0.185)]
		kit.add_skin(trim, tip, true)
		# Flap and aileron gaps.
		for g: Vector2 in [Vector2(0.75, 2.7), Vector2(2.85, 4.6)]:
			kit.add_box(&"steel_dark", Vector3(g.y - g.x, 0.02, 0.02), Transform3D(Basis(Vector3.BACK, side * rise / SPAN_HALF), Vector3(side * (g.x + g.y) * 0.5, y + rise * (g.x + g.y) * 0.5 / SPAN_HALF + 0.045, z - 0.45)))
		if duster:
			kit.add_tube(&"steel", PackedVector3Array([Vector3(side * 0.6, y - 0.22, z - 0.75), Vector3(side * 4.4, y + 0.06, z - 0.75)]), 0.022, 6)
			for i: int in 10:
				kit.add_box(&"steel", Vector3(0.03, 0.09, 0.03), _at(side * (0.8 + 0.4 * float(i)), y - 0.26 + 0.028 * float(i), z - 0.75))
		else:
			kit.add_tube(main, PackedVector3Array([Vector3(side * 0.52, 1.0, 0.3), Vector3(side * 2.5, y + 0.02, 0.35)]), 0.035, 8)


static func _tail(kit: SpecialMeshKit, main: StringName, trim: StringName) -> void:
	for side: float in [-1.0, 1.0]:
		var rings: Array[PackedVector3Array] = [_foil(0.0, 1.68, -4.25, 0.95, 0.1), _foil(side * 1.7, 1.7, -4.4, 0.62, 0.07)]
		kit.add_skin(main, rings, true, false, true)
	var fin: Array[PackedVector3Array] = []
	for s: Array in [[1.55, -3.95, 1.5, 0.11], [2.0, -4.25, 0.98, 0.1], [2.9, -4.62, 0.58, 0.06]]:
		var ring: PackedVector3Array = PackedVector3Array()
		for p: Vector2 in [Vector2(0.5, 0.0), Vector2(0.3, 0.45), Vector2(0.0, 0.5), Vector2(-0.5, 0.05), Vector2(-0.5, -0.05), Vector2(0.0, -0.5), Vector2(0.3, -0.45)]:
			ring.append(Vector3(p.y * float(s[3]), float(s[0]), float(s[1]) + p.x * float(s[2])))
		fin.append(ring)
	kit.add_skin(trim, fin, true, false, true)


static func _gear(kit: SpecialMeshKit, main: StringName, duster: bool) -> void:
	var across: Basis = Basis(Vector3.BACK, PI * 0.5)
	for side: float in [-1.0, 1.0]:
		var z: float = 0.75 if duster else -0.25
		kit.add_tube(&"steel", PackedVector3Array([Vector3(side * 0.35, 0.92, z), Vector3(side * 1.12, 0.3, z)]), 0.04, 8)
		kit.add_cylinder(&"rubber_black", 0.26, 0.15, Transform3D(across, Vector3(side * 1.18, 0.26, z)), 18)
		kit.add_cylinder(&"steel", 0.12, 0.16, Transform3D(across, Vector3(side * 1.18, 0.26, z)), 12)
		if not duster:
			kit.add_ellipsoid(main, Vector3(side * 1.18, 0.36, z - 0.05), Vector3(0.12, 0.2, 0.46), 12, 8)
	if duster:
		kit.add_tube(&"steel", PackedVector3Array([Vector3(0.0, 1.34, -4.25), Vector3(0.0, 1.02, -4.52)]), 0.03, 6)
		kit.add_cylinder(&"rubber_black", 0.13, 0.08, Transform3D(across, Vector3(0.0, 0.98, -4.56)), 12)
	else:
		kit.add_tube(&"steel", PackedVector3Array([Vector3(0.0, 1.0, 1.95), Vector3(0.0, 0.3, 2.02)]), 0.035, 8)
		kit.add_cylinder(&"rubber_black", 0.21, 0.12, Transform3D(across, Vector3(0.0, 0.21, 2.02)), 16)
		kit.add_ellipsoid(main, Vector3(0.0, 0.32, 1.98), Vector3(0.1, 0.17, 0.36), 12, 8)


static func _cabin(kit: SpecialMeshKit, duster: bool) -> void:
	for x: float in ([0.0] if duster else [-SEAT.x, SEAT.x]):
		kit.add_box(&"seat_beige", Vector3(0.42, 0.1, 0.42), _at(x, SEAT.y + SEAT_TOP - 0.05, SEAT.z - (0.35 if duster else 0.0)))
		kit.add_box(&"seat_beige", Vector3(0.4, 0.6, 0.09), _at(x, SEAT.y + SEAT_TOP + 0.28, SEAT.z - 0.24 - (0.35 if duster else 0.0)))
	if not duster:
		kit.add_box(&"plane_dark", Vector3(0.98, 0.26, 0.14), _at(0.0, 1.5, 1.08))
		kit.add_box(&"screen", Vector3(0.6, 0.12, 0.02), _at(0.1, 1.52, 1.0))
		# Sacks and crates behind the seats (the smuggled load; the mission takes them out).
		kit.add_box(&"canvas", Vector3(0.8, 0.4, 0.5), _at(0.0, 1.3, -0.65))


static func get_seat(kind: StringName) -> Vector3:
	return Vector3(0.0, SEAT.y, SEAT.z - 0.35) if kind == DUSTER else SEAT


static func prop_mesh() -> ArrayMesh:
	var cached: Variant = VehicleCache.get_value(&"plane_prop")
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	for i: int in 2:
		var b: Basis = Basis(Vector3.BACK, PI * float(i))
		kit.add_box(&"blade", Vector3(0.13, PROP_R - 0.1, 0.03), Transform3D(b * Basis(Vector3.UP, 0.42), b * Vector3(0.0, 0.1 + (PROP_R - 0.1) * 0.5, 0.0)))
		kit.add_box(&"paint_yellow", Vector3(0.132, 0.1, 0.032), Transform3D(b * Basis(Vector3.UP, 0.42), b * Vector3(0.0, PROP_R - 0.05, 0.0)))
	var rings: Array[PackedVector3Array] = []
	for s: Vector2 in [Vector2(-0.1, 0.2), Vector2(0.05, 0.18), Vector2(0.2, 0.11), Vector2(0.28, 0.02)]:
		rings.append(SpecialMeshKit.ellipse_ring(s.x, 0.0, 0.0, s.y, s.y, 14))
	kit.add_skin(&"stripe_silver", rings, true, true, true)
	var m: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(&"plane_prop", m)
	return m


static func add_collision(body: CollisionObject3D, kind: StringName) -> void:
	BoatHull.add_box(body, Vector3(0.0, 1.45, 0.4), Vector3(1.1, 1.2, 4.3), "Body")
	BoatHull.add_box(body, Vector3(0.0, 1.5, -3.1), Vector3(0.4, 0.6, 3.2), "Tail")
	BoatHull.add_box(body, Vector3(0.0, 0.95 if kind == DUSTER else 2.26, 0.25), Vector3(SPAN_HALF * 2.0, 0.2, 1.5), "Wing")
	BoatHull.add_box(body, Vector3(0.0, 2.2, -4.3), Vector3(0.12, 1.2, 0.8), "Fin")
	for x: float in [-1.18, 1.18]:
		BoatHull.add_box(body, Vector3(x, 0.35, -0.2), Vector3(0.24, 0.7, 0.7), "Wheel")

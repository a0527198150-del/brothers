class_name VehicleBodiesHeavy
extends RefCounted
## Trucks, the bus, the fire engine and the armoured police truck: a cab lofted from a VehicleShape, a frame, and
## the working part behind it (box, tank, crane, hopper, ladder).

const P: int = VehicleKit.Part.PAINT_A
const P2: int = VehicleKit.Part.PAINT_B
const FIXED: int = VehicleKit.Part.FIXED
const CHROME: int = VehicleKit.Part.CHROME
const MATTE: int = VehicleKit.Finish.MATTE
const SATIN: int = VehicleKit.Finish.SATIN
const METAL: int = VehicleKit.Finish.METAL
const DARK: Color = Color(0.03, 0.03, 0.033)
const FRAME: Color = Color(0.045, 0.045, 0.05)
const RED: Color = Color(1.0, 0.06, 0.05)
const AMBER: Color = Color(1.0, 0.5, 0.03)


static func build(kit: VehicleKit, spec: VehicleSpec) -> void:
	match spec.body:
		&"bus":
			_bus(kit, spec)
		&"long_hood":
			_long_hood(kit, spec)
		&"armored_truck":
			_armored_truck(kit, spec)
		&"fire_engine":
			_fire_engine(kit, spec)
		&"garbage_truck":
			_garbage_truck(kit, spec)
		_:
			_short_hood(kit, spec)


## Cab with a short sloped hood (delivery, tow, money and command trucks). Returns the z of its back wall.
static func _short_cab(kit: VehicleKit, spec: VehicleSpec, second_doors: bool = false) -> VehicleShape:
	var n: float = spec.length * 0.5
	var s: VehicleShape = VehicleBodies.base_shape(spec)
	s.axles = PackedFloat32Array([spec.axle_z[0]])
	s.deck = VehicleBodies.curve([n, 1.06, n - 0.1, 1.2, n - 0.55, 1.32, n - 0.95, 1.4, n - 2.3, 1.42])
	s.half = VehicleBodies.curve([n, 0.88, n - 0.15, 0.97, n - 0.6, 1.02, n - 1.1, 1.03, n - 2.3, 1.03])
	s.bottom = VehicleBodies.curve([n, 0.52, n - 0.3, 0.46, n - 2.3, 0.48])
	s.crown = 0.05
	s.glass_z = Vector4(n - 0.82, n - 1.42, n - 2.2, n - 2.26)
	s.roof_y = 2.3
	s.glass_half_base = 0.99
	s.glass_half_top = 0.88
	s.closed_rear = true
	s.posts = [Vector3(0.0, 0.07, 0), Vector3(0.78, 1.0, 0)]
	if second_doors:
		s.second_paint = [Vector2(n - 0.98, n - 2.05)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [n - 0.99, n - 2.05])
	VehicleLoft.handles(kit, s, [n - 1.9], 1.22, false)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2])
	VehicleBodies._people(kit, spec)
	VehicleBodies._wheels(kit, spec, 2)
	VehicleBodies._slim_lamps(kit, s, 0.26, 0.93, 1.2)
	VehicleBodies._grille(kit, n + 0.01, 0.86, 1.1, 0.3, 5, true)
	VehicleBodies._bumper(kit, n + 0.06, 0.6, 2.06, FIXED, 0.26)
	_big_mirrors(kit, s, n - 0.98)
	VehicleLoft.plate(kit, Vector3(0.0, 0.6, n + 0.16), true)
	return s


static func _big_mirrors(kit: VehicleKit, s: VehicleShape, z: float) -> void:
	for side: float in [1.0, -1.0]:
		var x: float = s.half_at(z) + 0.2
		var y: float = s.deck_at(z) + 0.42
		kit.use(FIXED, DARK, SATIN)
		kit.slab(Vector3(x * side, y, z), Vector3(0.2, 0.36, 0.08), 0.03)
		if kit.far:
			continue
		kit.bar(Vector3((x - 0.24) * side, y - 0.16, z - 0.05), Vector3(x * side, y - 0.14, z), 0.025)
		kit.bar(Vector3((x - 0.28) * side, y + 0.16, z - 0.12), Vector3(x * side, y + 0.14, z), 0.025)
		kit.use(CHROME)
		kit.slab(Vector3(x * side, y, z - 0.042), Vector3(0.16, 0.31, 0.006), 0.0)


## Frame rails, rear axle and fuel tank between z0 (front) and z1 (back).
static func _frame(kit: VehicleKit, spec: VehicleSpec, z0: float, z1: float, y: float = 0.72) -> void:
	kit.use(FIXED, FRAME, MATTE)
	for side: float in [1.0, -1.0]:
		kit.slab(Vector3(0.4 * side, y, (z0 + z1) * 0.5), Vector3(0.1, 0.22, z0 - z1), 0.0)
	for i: int in range(1, spec.axle_z.size()):
		kit.rod(Vector3(spec.track * 0.8, spec.wheel_radius, spec.axle_z[i]), Vector3(-spec.track * 0.8, spec.wheel_radius,
				spec.axle_z[i]), 0.09, 0.09, 8)
	if not kit.far:
		kit.use(CHROME)
		kit.rod(Vector3(0.72, 0.66, z0 - 0.25), Vector3(0.72, 0.66, z0 - 0.95), 0.2, 0.2, 12)
		kit.use(FIXED, FRAME, MATTE)
		kit.slab(Vector3(-0.74, 0.66, z0 - 0.5), Vector3(0.36, 0.34, 0.6), 0.02)


static func _mudguards(kit: VehicleKit, spec: VehicleSpec) -> void:
	kit.use(FIXED, DARK, SATIN)
	for i: int in range(1, spec.axle_z.size()):
		for side: float in [1.0, -1.0]:
			var rows: Array[PackedVector3Array] = []
			var r: float = spec.wheel_radius + 0.08
			for k: int in (4 if kit.far else 8) + 1:
				var a: float = lerpf(0.25, PI - 0.25, float(k) / (4.0 if kit.far else 8.0))
				var y: float = spec.wheel_radius + sin(a) * r
				var z: float = spec.axle_z[i] + cos(a) * r
				rows.append(PackedVector3Array([Vector3((spec.track + 0.2) * side, y, z), Vector3((spec.track - 0.42) * side, y, z)]))
			kit.grid_facing(rows, Vector3.UP)
			if kit.far:
				continue
			kit.slab(Vector3(spec.track * side, 0.5, spec.axle_z[spec.axle_z.size() - 1] - r - 0.06), Vector3(0.5, 0.55, 0.02), 0.0)


static func _rear_lamps(kit: VehicleKit, z: float, y: float, x: float) -> void:
	kit.use(FIXED, FRAME, MATTE)
	kit.slab(Vector3(0.0, y - 0.02, z + 0.03), Vector3(x * 2.2, 0.2, 0.08), 0.0)
	for side: float in [1.0, -1.0]:
		VehicleBodies.lamp(kit, VehicleKit.Part.TAIL, Vector3(x * side, y, z - 0.02), Vector3(0.2, 0.13, 0.04), side > 0.0)
		VehicleBodies.lamp(kit, VehicleKit.Part.TURN, Vector3((x - 0.2) * side, y, z - 0.02), Vector3(0.14, 0.12, 0.04), side > 0.0)
		VehicleBodies.lamp(kit, VehicleKit.Part.REVERSE, Vector3((x - 0.36) * side, y, z - 0.02), Vector3(0.12, 0.12, 0.04), side > 0.0)
	VehicleLoft.plate(kit, Vector3(0.0, y - 0.02, z - 0.03), false)


## A cargo box with edge rails; paint B on its walls.
static func _cargo_box(kit: VehicleKit, z0: float, z1: float, y0: float, y1: float, half: float, part: int = P2) -> void:
	kit.use(part)
	kit.slab(Vector3(0.0, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(half * 2.0, y1 - y0, z0 - z1), 0.04)
	if kit.far:
		return
	kit.use(FIXED, Color(0.62, 0.63, 0.65), METAL)
	for side: float in [1.0, -1.0]:
		for y: float in [y0 + 0.03, y1 - 0.03]:
			kit.slab(Vector3(half * side, y, (z0 + z1) * 0.5), Vector3(0.03, 0.07, z0 - z1 + 0.01), 0.0)
		for z: float in [z0 - 0.03, z1 + 0.03]:
			kit.slab(Vector3(half * side, (y0 + y1) * 0.5, z), Vector3(0.03, y1 - y0, 0.07), 0.0)
	# Rear doors with lock bars.
	kit.slab(Vector3(0.0, (y0 + y1) * 0.5, z1 - 0.004), Vector3(0.02, y1 - y0 - 0.1, 0.012), 0.0)
	for x: float in [0.32, -0.32]:
		kit.rod(Vector3(x, y0 + 0.08, z1 - 0.025), Vector3(x, y1 - 0.08, z1 - 0.025), 0.014, 0.014, 6)


## A text on both sides of a box wall.
static func _wall_text(kit: VehicleKit, text: StringName, center: Vector3, width: float, color: Color, under: float) -> void:
	kit.use(VehicleKit.Part.TINT_DECAL, color, under)
	for side: float in [1.0, -1.0]:
		kit.decal(Vector3((center.x + 0.012) * side, center.y, center.z), Vector3(0, 0, -side) * width * 0.5, Vector3.UP * width * 0.5
				/ VehicleDecals.aspect(text), VehicleDecals.uv(text))


static func _wall_badge(kit: VehicleKit, center: Vector3, size: float, under: float) -> void:
	kit.use(VehicleKit.Part.DECAL, VehicleKit.WHITE, under)
	for side: float in [1.0, -1.0]:
		kit.decal(Vector3((center.x + 0.012) * side, center.y, center.z), Vector3(0, 0, -side) * size * 0.5, Vector3.UP * size * 0.5,
				VehicleDecals.uv(&"badge"))


static func _short_hood(kit: VehicleKit, spec: VehicleSpec) -> void:
	var n: float = spec.length * 0.5
	var command: bool = spec.body == &"command_truck"
	_short_cab(kit, spec, command)
	var cab_back: float = n - 2.3
	_frame(kit, spec, cab_back, -n + 0.1)
	_mudguards(kit, spec)
	match spec.body:
		&"tow_truck":
			_tow_bed(kit, spec, cab_back)
			return
		&"money_truck":
			_cargo_box(kit, cab_back - 0.02, -n, 0.95, 2.42, 1.08, P)
			kit.use(FIXED, Color(0.6, 0.61, 0.63), METAL)
			for side: float in [1.0, -1.0]:
				for i: int in 4:
					var z: float = lerpf(cab_back - 0.3, -n + 0.3, float(i) / 3.0)
					kit.slab(Vector3(1.09 * side, 1.68, z), Vector3(0.03, 1.36, 0.06), 0.0)
				kit.use(FIXED, Color(0.02, 0.025, 0.03), VehicleKit.Finish.GLOSS)
				kit.slab(Vector3(1.09 * side, 1.95, cab_back - 0.75), Vector3(0.02, 0.2, 0.36), 0.0)
				kit.use(FIXED, Color(0.6, 0.61, 0.63), METAL)
			_wall_text(kit, &"money", Vector3(1.095, 1.45, -n * 0.42), 1.7, Color(0.9, 0.78, 0.3), 0.0)
			VehicleBodies.bar_lamps(kit, [Vector3(0.0, 2.42, cab_back - 0.3)], Vector3(0.3, 0.1, 0.2), [0], [AMBER])
			_rear_lamps(kit, -n, 0.82, 0.86)
			return
	_cargo_box(kit, cab_back - 0.06, -n, 0.98, 3.05 if not command else 2.95, 1.16)
	_rear_lamps(kit, -n, 0.84, 0.92)
	var mid: float = (cab_back - n) * 0.5
	match spec.id:
		&"refrigerated_truck":
			# Cooling unit over the cab.
			kit.use(FIXED, Color(0.8, 0.82, 0.84), SATIN)
			kit.slab(Vector3(0.0, 2.72, cab_back + 0.16), Vector3(1.5, 0.52, 0.42), 0.05)
			kit.use(FIXED, DARK, MATTE)
			for i: int in 6:
				kit.slab(Vector3(0.0, 2.55 + float(i) * 0.065, cab_back + 0.375), Vector3(1.2, 0.03, 0.02), 0.0)
			_wall_text(kit, &"fish", Vector3(1.16, 2.1, mid), 2.5, Color(0.04, 0.2, 0.5), 1.0)
			kit.use(FIXED, Color(0.1, 0.4, 0.72), SATIN)
			for side: float in [1.0, -1.0]:
				kit.slab(Vector3(1.165 * side, 1.36, mid), Vector3(0.012, 0.16, cab_back + n - 0.3), 0.0)
		&"flour_truck":
			_wall_text(kit, &"flour", Vector3(1.16, 2.1, mid), 2.7, Color(0.42, 0.2, 0.05), 1.0)
			kit.use(FIXED, Color(0.86, 0.62, 0.22), SATIN)
			for side: float in [1.0, -1.0]:
				kit.slab(Vector3(1.165 * side, 1.36, mid), Vector3(0.012, 0.2, cab_back + n - 0.3), 0.0)
		&"command_vehicle":
			_command_dress(kit, spec, cab_back, mid)
		_:
			_wall_text(kit, &"movers", Vector3(1.16, 2.1, mid), 2.6, Color(0.55, 0.1, 0.06), 1.0)


static func _command_dress(kit: VehicleKit, spec: VehicleSpec, cab_back: float, mid: float) -> void:
	var n: float = spec.length * 0.5
	_wall_badge(kit, Vector3(1.16, 2.25, mid + 1.3), 0.85, 1.0)
	_wall_text(kit, &"command", Vector3(1.16, 2.4, mid - 0.5), 2.2, Color(0.04, 0.07, 0.2), 1.0)
	_wall_text(kit, &"force", Vector3(1.16, 1.95, mid - 0.5), 1.8, Color(0.04, 0.07, 0.2), 1.0)
	kit.use(FIXED, Color(0.06, 0.12, 0.42), SATIN)
	for side: float in [1.0, -1.0]:
		kit.slab(Vector3(1.165 * side, 1.3, mid), Vector3(0.012, 0.3, cab_back + n - 0.3), 0.0)
	# Side door with steps, windows, roof rack with antennas and a dish.
	kit.use(FIXED, DARK, SATIN)
	kit.slab(Vector3(-1.17, 1.85, -n + 0.9), Vector3(0.02, 1.7, 0.72), 0.0)
	kit.slab(Vector3(-1.2, 0.72, -n + 0.9), Vector3(0.3, 0.05, 0.7), 0.0)
	kit.use(FIXED, Color(0.75, 0.77, 0.8), SATIN)
	kit.slab(Vector3(-1.175, 1.85, -n + 0.9), Vector3(0.02, 1.62, 0.64), 0.0)
	kit.use(FIXED, Color(0.02, 0.025, 0.03), VehicleKit.Finish.GLOSS)
	kit.slab(Vector3(-1.18, 2.3, -n + 0.9), Vector3(0.02, 0.45, 0.42), 0.0)
	VehicleBodies.slim_light_bar(kit, 2.42, n - 1.8)
	VehicleBodies.bar_lamps(kit, [Vector3(0.95, 2.86, -n - 0.01), Vector3(-0.95, 2.86, -n - 0.01)], Vector3(0.24, 0.09, 0.04), [1, 3])
	if kit.far:
		return
	kit.use(FIXED, Color(0.7, 0.71, 0.73), METAL)
	kit.rod(Vector3(0.5, 2.95, mid + 0.9), Vector3(0.5, 4.3, mid + 0.9), 0.04, 0.02, 8)
	kit.rod(Vector3(-0.6, 2.95, mid - 0.6), Vector3(-0.6, 4.0, mid - 0.6), 0.02, 0.01, 6)
	kit.rod(Vector3(-0.2, 2.95, mid - 1.2), Vector3(-0.2, 3.25, mid - 1.2), 0.05, 0.05, 8)
	var dish: Array[PackedVector3Array] = []
	for r: int in 4:
		var row: PackedVector3Array = PackedVector3Array()
		var rad: float = 0.13 * float(r)
		for a: int in 13:
			var ang: float = TAU * float(a) / 12.0
			row.append(Vector3(-0.2, 3.38, mid - 1.2) + Basis(Vector3.RIGHT, 0.7) * Vector3(cos(ang) * rad, rad * rad * 0.8, sin(ang) * rad))
		dish.append(row)
	kit.use(FIXED, Color(0.88, 0.89, 0.9), SATIN)
	kit.grid_facing(dish, Vector3(0, 1, 0.8))
	kit.grid_facing(dish, Vector3(0, -1, -0.8))
	kit.use(VehicleKit.Part.NUMBER, Color(0.03, 0.03, 0.04), 1.0)
	kit.decal(Vector3(0.0, 2.957, mid + 0.2), Vector3.LEFT * 0.6, Vector3.BACK * 0.4, Rect2(0, 0, 1, 1))


## Tow truck: a flat tilting bed, winch, boom with a hook and lamps. The car on it is a second vehicle
## (DrivableVehicle.load_onto), so any car can lie there.
static func _tow_bed(kit: VehicleKit, spec: VehicleSpec, cab_back: float) -> void:
	var n: float = spec.length * 0.5
	kit.use(FIXED, Color(0.32, 0.33, 0.35), METAL)
	kit.slab(Vector3(0.0, 1.02, (cab_back - 0.12 - n) * 0.5), Vector3(2.16, 0.12, cab_back - 0.12 + n), 0.0)
	for side: float in [1.0, -1.0]:
		kit.use(P)
		kit.slab(Vector3(1.05 * side, 1.09, (cab_back - 0.12 - n) * 0.5), Vector3(0.09, 0.14, cab_back - 0.12 + n), 0.02)
		_side_lockers(kit, side, cab_back - 0.3, spec.axle_z[1] + spec.wheel_radius + 0.2)
	if not kit.far:
		kit.use(FIXED, Color(0.2, 0.2, 0.22), METAL)
		for i: int in 14:
			kit.slab(Vector3(0.0, 1.085, lerpf(cab_back - 0.7, -n + 0.2, float(i) / 13.0)), Vector3(1.9, 0.015, 0.03), 0.0)
	# Head rack, winch, boom and hook.
	kit.use(P)
	for side: float in [1.0, -1.0]:
		kit.bar(Vector3(0.9 * side, 1.08, cab_back - 0.2), Vector3(0.9 * side, 2.2, cab_back - 0.2), 0.08)
	kit.bar(Vector3(-0.94, 2.2, cab_back - 0.2), Vector3(0.94, 2.2, cab_back - 0.2), 0.08)
	kit.bar(Vector3(0.0, 1.35, cab_back - 0.35), Vector3(0.0, 2.45, cab_back - 1.5), 0.14)
	kit.use(FIXED, Color(0.28, 0.28, 0.3), METAL)
	kit.rod(Vector3(-0.3, 1.25, cab_back - 0.42), Vector3(0.3, 1.25, cab_back - 0.42), 0.13, 0.13, 10)
	kit.rod(Vector3(0.0, 2.43, cab_back - 1.48), Vector3(0.0, 1.75, cab_back - 1.5), 0.012, 0.012, 4)
	if not kit.far:
		kit.ring(Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.0, 1.69, cab_back - 1.5)), 0.06, 0.016, 8, 4)
	VehicleBodies.bar_lamps(kit, [Vector3(0.42, 2.36, spec.length * 0.5 - 1.85), Vector3(-0.42, 2.36, spec.length * 0.5 - 1.85)], Vector3(
			0.5, 0.11, 0.2), [0, 1], [AMBER, AMBER])
	kit.use(VehicleKit.Part.TINT_DECAL, Color(0.95, 0.95, 0.96), 0.0)
	for side: float in [1.0, -1.0]:
		kit.decal(Vector3(1.045 * side, 1.12, n - 1.5), Vector3(0, 0, -side) * 0.46, Vector3.UP * 0.0575, VehicleDecals.uv(&"tow"))
	_rear_lamps(kit, -n, 0.86, 0.92)


static func _side_lockers(kit: VehicleKit, side: float, z0: float, z1: float) -> void:
	if z0 - z1 < 0.4:
		return
	kit.use(P)
	kit.slab(Vector3(0.93 * side, 0.74, (z0 + z1) * 0.5), Vector3(0.24, 0.42, z0 - z1), 0.02)


static func _garbage_truck(kit: VehicleKit, spec: VehicleSpec) -> void:
	var n: float = spec.length * 0.5
	_short_cab(kit, spec)
	var back: float = n - 2.3
	_frame(kit, spec, back, -n + 0.6)
	_mudguards(kit, spec)
	# Body with ribs, rounded top, and the loading hopper behind.
	var rows: Array[PackedVector3Array] = []
	for z: float in [back - 0.1, -n + 1.35]:
		rows.append(PackedVector3Array([Vector3(1.18, 0.98, z), Vector3(1.2, 1.7, z), Vector3(1.16, 2.5, z), Vector3(0.85, 2.95, z), Vector3(
				0.0, 3.05, z), Vector3(-0.85, 2.95, z), Vector3(-1.16, 2.5, z), Vector3(-1.2, 1.7, z), Vector3(-1.18, 0.98, z)]))
	kit.use(P2)
	kit.grid_surface(rows, Vector3(0.0, 1.2, 0.0))
	kit.slab(Vector3(0.0, 1.95, back - 0.12), Vector3(2.2, 1.9, 0.05), 0.0)
	if not kit.far:
		for i: int in 6:
			var z: float = lerpf(back - 0.3, -n + 1.5, float(i) / 5.0)
			for side: float in [1.0, -1.0]:
				kit.bar(Vector3(1.21 * side, 0.98, z), Vector3(1.19 * side, 2.5, z), 0.07)
	var hopper: Array[PackedVector3Array] = []
	for side: float in [1.17, -1.17]:
		hopper.append(PackedVector3Array([Vector3(side, 0.75, -n + 1.35), Vector3(side, 0.7, -n + 0.35), Vector3(side, 1.15, -n), Vector3(side,
				1.4, -n + 0.02), Vector3(side, 2.75, -n + 0.6), Vector3(side, 2.98, -n + 1.35)]))
	kit.use(P)
	kit.grid_surface(hopper, Vector3(0.0, 1.6, -n + 1.2))
	for side: float in [1.17, -1.17]:
		var cap: Array[PackedVector3Array] = [PackedVector3Array([Vector3(side, 0.75, -n + 1.35), Vector3(side, 0.7, -n + 0.35), Vector3(side, 1.15,
				-n)]), PackedVector3Array([Vector3(side, 2.98, -n + 1.35), Vector3(side, 2.75, -n + 0.6), Vector3(side, 1.4, -n + 0.02)])]
		kit.grid_facing(cap, Vector3(side, 0.0, 0.0))
	kit.use(FIXED, Color(0.05, 0.05, 0.05), MATTE)
	kit.slab(Vector3(0.0, 1.5, -n + 0.05), Vector3(2.0, 0.62, 0.2), 0.0)
	_wall_text(kit, &"garbage", Vector3(1.21, 1.95, 0.0), 2.4, Color(0.95, 0.96, 0.95), 1.0)
	VehicleBodies.bar_lamps(kit, [Vector3(0.0, 2.38, n - 1.9)], Vector3(0.4, 0.1, 0.18), [0], [AMBER])
	_rear_lamps(kit, -n + 0.2, 0.66, 0.92)


static func _armored_truck(kit: VehicleKit, spec: VehicleSpec) -> void:
	# Faceted armour, small thick windows, ram bumper: the special unit's truck.
	var n: float = spec.length * 0.5
	var s: VehicleShape = VehicleBodies.base_shape(spec)
	s.arch_radius = spec.wheel_radius + 0.1
	s.deck = VehicleBodies.curve([n, 1.22, n - 0.06, 1.34, n - 0.9, 1.46, n - 1.05, 1.5, -n + 0.06, 1.52, -n, 1.48])
	s.half = VehicleBodies.curve([n, 0.98, n - 0.12, 1.06, n - 0.6, 1.12, -n + 0.1, 1.12, -n, 1.08])
	s.bottom = VehicleBodies.curve([n, 0.66, n - 0.4, 0.58, -n + 0.3, 0.58, -n, 0.66])
	s.crown = 0.02
	s.shoulder = 0.04
	s.tuck = 0.1
	s.glass_z = Vector4(n - 1.0, n - 1.55, -n + 0.4, -n + 0.04)
	s.roof_y = 2.42
	s.roof_crown = 0.01
	s.glass_half_base = 1.08
	s.glass_half_top = 0.86
	s.windshield_bulge = 0.02
	s.closed_rear = true
	s.posts = [Vector3(0.0, 0.055, 0), Vector3(0.17, 0.3, 0), Vector3(0.4, 0.5, 0), Vector3(0.6, 1.0, 0)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [n - 1.1, n - 2.05])
	VehicleLoft.handles(kit, s, [n - 1.9], 1.34, false)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2])
	VehicleBodies._people(kit, spec)
	VehicleBodies._wheels(kit, spec, 2)
	# Heavy frames narrow the windshield and the side windows.
	kit.use(P)
	kit.bar(VehicleLoft.screen_point(s, 0, 0.0, 0.0, 0.02), VehicleLoft.screen_point(s, 0, 0.0, 1.0, 0.02), 0.09, 0.09)
	for side: float in [1.0, -1.0]:
		if kit.far:
			break
		for u: Vector2 in [Vector2(0.055, 0.17), Vector2(0.3, 0.4), Vector2(0.5, 0.6)]:
			for v: float in [0.1, 0.88]:
				kit.bar(VehicleLoft.glass_point(s, u.x, v, side, 0.01), VehicleLoft.glass_point(s, u.y, v, side, 0.01), 0.14, 0.05)
	VehicleBodies._box_lamps(kit, n + 0.01, 1.02, 0.74, 0.26, 0.18)
	VehicleBodies._grille(kit, n + 0.02, 1.0, 0.86, 0.3, 6, false)
	kit.use(FIXED, Color(0.05, 0.05, 0.055), SATIN)
	kit.slab(Vector3(0.0, 0.72, n + 0.16), Vector3(2.16, 0.34, 0.22), 0.03)
	for side: float in [1.0, -1.0]:
		kit.bar(Vector3(0.5 * side, 0.72, n + 0.3), Vector3(0.5 * side, 1.3, n + 0.24), 0.09)
		kit.slab(Vector3(1.08 * side, 0.56, 0.1), Vector3(0.24, 0.07, 1.7), 0.02)
		kit.use(VehicleKit.Part.TAIL, VehicleKit.WHITE, 0.0 if side > 0.0 else 1.0)
		kit.slab(Vector3(0.88 * side, 1.12, -n - 0.02), Vector3(0.22, 0.13, 0.05), 0.02)
		kit.use(FIXED, Color(0.05, 0.05, 0.055), SATIN)
	kit.bar(Vector3(-0.54, 1.28, n + 0.24), Vector3(0.54, 1.28, n + 0.24), 0.08)
	kit.slab(Vector3(0.0, 0.62, -n - 0.12), Vector3(1.7, 0.08, 0.3), 0.0)
	VehicleBodies._rear_door_split(kit, -n - 0.006, 0.72, 1.5, 2.3)
	_big_mirrors(kit, s, n - 1.08)
	# Roof hatch and light bar.
	kit.use(FIXED, Color(0.06, 0.065, 0.07), SATIN)
	kit.rod(Vector3(0.0, 2.42, -0.5), Vector3(0.0, 2.52, -0.5), 0.42, 0.4, 12)
	VehicleBodies.slim_light_bar(kit, 2.5, n - 1.85, 0.7)
	kit.use(VehicleKit.Part.DECAL, VehicleKit.WHITE, 0.0)
	VehicleLoft.side_decal(kit, s, VehicleDecals.uv(&"badge"), n - 1.6, 1.08, Vector2(0.4, 0.4))
	kit.use(VehicleKit.Part.TINT_DECAL, Color(0.92, 0.93, 0.95), 0.0)
	VehicleLoft.side_decal(kit, s, VehicleDecals.uv(&"special"), -0.35, 1.22, Vector2(1.5, 0.1875))
	VehicleLoft.side_decal(kit, s, VehicleDecals.uv(&"force"), -0.35, 1.0, Vector2(1.2, 0.15))
	kit.use(VehicleKit.Part.NUMBER, Color(0.92, 0.93, 0.95), 0.0)
	kit.decal(Vector3(0.0, 2.437, 0.5), Vector3.LEFT * 0.5, Vector3.BACK * 0.33, Rect2(0, 0, 1, 1))
	VehicleLoft.plate(kit, Vector3(0.0, 0.72, n + 0.285), true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.84, -n - 0.02), false)


static func _bus(kit: VehicleKit, spec: VehicleSpec) -> void:
	var n: float = spec.length * 0.5
	var s: VehicleShape = VehicleBodies.base_shape(spec)
	s.arch_radius = spec.wheel_radius + 0.09
	s.deck = VehicleBodies.curve([n, 1.2, n - 0.1, 1.24, n - 0.6, 1.26, -n + 0.1, 1.26, -n, 1.22])
	s.half = VehicleBodies.curve([n, 1.12, n - 0.12, 1.21, n - 0.5, 1.25, -n + 0.3, 1.25, -n, 1.17])
	s.bottom = VehicleBodies.curve([n, 0.42, n - 0.3, 0.34, -n + 0.3, 0.36, -n, 0.46])
	s.crown = 0.0
	s.shoulder = 0.03
	s.tuck = 0.03
	s.glass_z = Vector4(n - 0.06, n - 0.22, -n + 0.12, -n + 0.05)
	s.roof_y = 3.02
	s.roof_crown = 0.06
	s.glass_half_base = 1.215
	s.glass_half_top = 1.13
	s.windshield_bulge = 0.12
	s.posts = [Vector3(0.0, 0.012, 2)]
	var windows: int = 7
	for i: int in windows + 1:
		var u: float = lerpf(0.1, 0.94, float(i) / float(windows))
		s.posts.append(Vector3(u - 0.006, u + 0.006, 2))
	s.posts.append(Vector3(0.97, 1.0, 0))
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleBodies._people(kit, spec)
	VehicleBodies._wheels(kit, spec, 2)
	# Letter board over the windshield: a painted band all around above the windows.
	kit.use(P)
	for side: float in [1.0, -1.0]:
		var rows: Array[PackedVector3Array] = []
		for i: int in 9:
			var u: float = float(i) / 8.0
			rows.append(PackedVector3Array([VehicleLoft.glass_point(s, u, 0.76, side, 0.012), VehicleLoft.glass_point(s, u, 0.88, side, 0.012),
					VehicleLoft.glass_point(s, u, 1.0, side, 0.006)]))
		kit.grid_facing(rows, Vector3(side, 0.2, 0.0))
	kit.use(FIXED, Color(0.02, 0.02, 0.022), VehicleKit.Finish.GLOSS)
	var top_a: Vector3 = VehicleLoft.screen_point(s, 0, 0.0, 0.88, 0.02)
	kit.slab(top_a, Vector3(1.9, 0.26, 0.05), 0.02)
	kit.use(VehicleKit.Part.HEAD, Color(1.0, 0.62, 0.1), 6.0)
	kit.slab(top_a + Vector3(0.72, 0.0, 0.03), Vector3(0.28, 0.17, 0.01), 0.0)
	kit.use(VehicleKit.Part.TINT_DECAL, Color(1.0, 0.7, 0.2), 2.0)
	kit.decal(top_a + Vector3(-0.14, 0.0, 0.034), Vector3.RIGHT * 0.68, Vector3.UP * 0.085, VehicleDecals.uv(&"bus"))
	kit.use(VehicleKit.Part.NUMBER, Color(0.04, 0.03, 0.01), 0.0)
	kit.decal(top_a + Vector3(0.72, 0.0, 0.037), Vector3.RIGHT * 0.13, Vector3.UP * 0.08, Rect2(0, 0, 1, 1))
	# Doors on the right (kerb) side, seats, lamps, bumpers.
	kit.use(FIXED, Color(0.03, 0.035, 0.04), VehicleKit.Finish.GLOSS)
	for z: float in [n - 0.95, -0.4]:
		for k: float in [0.28, -0.28]:
			kit.slab(VehicleLoft.side_point(s, z + k, 0.84, -1.0, 0.006), Vector3(0.02, 0.78, 0.5), 0.0)
	if not kit.far:
		kit.use(FIXED, Color(0.12, 0.2, 0.42), VehicleKit.Finish.CLOTH)
		for i: int in 9:
			var z: float = lerpf(n - 2.4, -n + 0.9, float(i) / 8.0)
			for x: float in [0.75, -0.75]:
				if x < 0.0 and absf(z + 0.4) < 0.7:
					continue
				kit.slab(Vector3(x, 1.52, z), Vector3(0.86, 0.56, 0.1), 0.0)
		kit.use(FIXED, Color(0.05, 0.05, 0.055), SATIN)
		kit.slab(Vector3(0.0, 1.27, 0.0), Vector3(2.3, 0.02, spec.length - 0.4), 0.0)
		kit.ring(Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(spec.seats[0].x, 1.42, spec.seats[0].z + 0.5)), 0.22, 0.018, 14, 5)
	VehicleBodies._box_lamps(kit, n + 0.005, 0.72, 0.86, 0.3, 0.17)
	VehicleBodies._grille(kit, n + 0.005, 0.62, 1.1, 0.12, 2, false)
	VehicleBodies._bumper(kit, n + 0.05, 0.44, 2.4, FIXED, 0.18)
	VehicleBodies._bumper(kit, -n - 0.03, 0.5, 2.4, FIXED, 0.18)
	VehicleBodies._upright_tails(kit, s, -n + 0.02, 0.98, Vector2(0.16, 0.3))
	kit.use(FIXED, Color(0.03, 0.03, 0.033), MATTE)
	kit.slab(Vector3(0.0, 0.92, -n - 0.005), Vector3(1.4, 0.4, 0.03), 0.0)
	VehicleBodies._stripe(kit, s, 1.12, Color(0.05, 0.05, 0.06), n - 0.3, -n + 0.3, 0.05)
	_big_mirrors(kit, s, n - 0.02)
	VehicleLoft.plate(kit, Vector3(0.0, 0.46, n + 0.15), true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.62, -n - 0.13), false)


static func _long_hood(kit: VehicleKit, spec: VehicleSpec) -> void:
	# American long-nose truck: narrow tall hood, round fenders, stacks, chrome grille; a box behind.
	var n: float = spec.length * 0.5
	var s: VehicleShape = VehicleBodies.base_shape(spec)
	s.axles = PackedFloat32Array()
	s.deck = VehicleBodies.curve([n, 1.52, n - 0.06, 1.6, n - 1.2, 1.72, n - 1.9, 1.78, n - 2.0, 1.8, n - 3.35, 1.8])
	s.half = VehicleBodies.curve([n, 0.5, n - 0.1, 0.55, n - 1.6, 0.72, n - 1.95, 0.98, n - 2.1, 1.06, n - 3.35, 1.06])
	s.bottom = VehicleBodies.curve([n, 0.86, n - 1.7, 0.86, n - 2.0, 0.62, n - 3.35, 0.62])
	s.crown = 0.06
	s.glass_z = Vector4(n - 1.94, n - 2.2, n - 3.2, n - 3.3)
	s.roof_y = 2.66
	s.glass_half_base = 1.0
	s.glass_half_top = 0.92
	s.windshield_bulge = 0.1
	s.closed_rear = true
	s.posts = [Vector3(0.0, 0.06, 0), Vector3(0.66, 1.0, 0)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [n - 2.12, n - 3.0])
	VehicleLoft.handles(kit, s, [n - 2.86], 1.5, true)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2])
	VehicleBodies._people(kit, spec)
	VehicleBodies._wheels(kit, spec, 2)
	# Round front fenders.
	for side: float in [1.0, -1.0]:
		var r: float = spec.wheel_radius + 0.1
		var az: float = spec.axle_z[0]
		var rows: Array[PackedVector3Array] = []
		var steps: int = 5 if kit.far else 10
		for k: int in steps + 1:
			var a: float = lerpf(-0.1, PI - 0.05, float(k) / float(steps))
			var cy: float = spec.wheel_radius + sin(a) * r
			var cz: float = az + cos(a) * r
			var lift: float = 0.05 * sin(clampf(a, 0.0, PI))
			rows.append(PackedVector3Array([Vector3(1.2 * side, cy - 0.12, cz), Vector3(1.19 * side, cy, cz), Vector3(1.05 * side, cy + lift, cz),
					Vector3(0.7 * side, cy + lift + 0.03, cz), Vector3(0.5 * side, cy + 0.02, cz)]))
		kit.use(P)
		kit.grid_facing(rows, Vector3(0.3 * side, 1.0, 0.0))
		kit.use(CHROME)
		kit.rod(Vector3(1.0 * side, 1.3, n - 1.98), Vector3(1.12 * side, 3.25, n - 3.42), 0.0, 0.0, 4)
		kit.rod(Vector3(0.98 * side, 0.9, n - 3.44), Vector3(0.98 * side, 3.3, n - 3.44), 0.075, 0.075, 10)
		kit.rod(Vector3(0.94 * side, 0.68, n - 2.15), Vector3(0.94 * side, 0.68, n - 3.25), 0.24, 0.24, 14)
		# Lamps on the fenders.
		kit.slab(Vector3(0.84 * side, 1.12, n - 0.28), Vector3(0.36, 0.22, 0.12), 0.05)
		VehicleBodies.lamp(kit, VehicleKit.Part.HEAD, Vector3(0.84 * side, 1.12, n - 0.21), Vector3(0.31, 0.17, 0.02), side > 0.0)
		VehicleBodies.lamp(kit, VehicleKit.Part.TURN, Vector3(1.06 * side, 1.1, n - 0.26), Vector3(0.07, 0.13, 0.08), side > 0.0)
	kit.use(CHROME)
	kit.slab(Vector3(0.0, 1.22, n + 0.02), Vector3(0.98, 0.76, 0.08), 0.05)
	kit.use(FIXED, Color(0.03, 0.03, 0.033), MATTE)
	kit.slab(Vector3(0.0, 1.22, n + 0.05), Vector3(0.84, 0.64, 0.05), 0.0)
	kit.use(CHROME)
	for i: int in 9:
		if kit.far and i % 3 != 0:
			continue
		kit.slab(Vector3(lerpf(-0.38, 0.38, float(i) / 8.0), 1.22, n + 0.07), Vector3(0.025, 0.63, 0.04), 0.0)
	VehicleBodies._bumper(kit, n + 0.1, 0.62, 2.3, CHROME, 0.36)
	kit.use(VehicleKit.Part.HEAD, Color(1.0, 0.62, 0.15), 6.0)
	for i: int in 5:
		kit.slab(Vector3(lerpf(-0.66, 0.66, float(i) / 4.0), 2.72, n - 2.42), Vector3(0.09, 0.05, 0.05), 0.0)
	_big_mirrors(kit, s, n - 2.1)
	var back: float = n - 3.6
	_frame(kit, spec, n - 1.9, -n + 0.1, 0.82)
	_mudguards(kit, spec)
	_cargo_box(kit, back - 0.1, -n, 1.14, 3.35, 1.2)
	_wall_text(kit, &"cartons", Vector3(1.2, 2.3, (back - n) * 0.5), 3.2, Color(0.36, 0.2, 0.08), 1.0)
	_rear_lamps(kit, -n, 0.94, 0.96)
	VehicleLoft.plate(kit, Vector3(0.0, 0.62, n + 0.2), true)


static func _fire_engine(kit: VehicleKit, spec: VehicleSpec) -> void:
	var n: float = spec.length * 0.5
	# Flat-nosed crew cab.
	var s: VehicleShape = VehicleBodies.base_shape(spec)
	s.axles = PackedFloat32Array([spec.axle_z[0]])
	s.arch_radius = spec.wheel_radius + 0.09
	s.deck = VehicleBodies.curve([n, 1.42, n - 0.08, 1.46, n - 2.9, 1.48])
	s.half = VehicleBodies.curve([n, 1.08, n - 0.12, 1.17, n - 0.4, 1.2, n - 2.9, 1.2])
	s.bottom = VehicleBodies.curve([n, 0.6, n - 0.3, 0.52, n - 2.9, 0.52])
	s.crown = 0.0
	s.shoulder = 0.03
	s.tuck = 0.03
	s.glass_z = Vector4(n - 0.05, n - 0.22, n - 2.8, n - 2.86)
	s.roof_y = 2.62
	s.glass_half_base = 1.17
	s.glass_half_top = 1.08
	s.windshield_bulge = 0.09
	s.closed_rear = true
	s.roof_part = P2
	s.posts = [Vector3(0.0, 0.035, 0), Vector3(0.38, 0.5, 0), Vector3(0.86, 1.0, 0)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [n - 0.35, n - 1.4, n - 1.55, n - 2.55])
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2, n - 2.35])
	VehicleBodies._people(kit, spec)
	VehicleBodies._wheels(kit, spec, 2)
	VehicleBodies._box_lamps(kit, n + 0.01, 0.98, 0.86, 0.32, 0.2)
	kit.use(CHROME)
	kit.slab(Vector3(0.0, 1.0, n + 0.02), Vector3(1.1, 0.44, 0.06), 0.03)
	kit.use(FIXED, DARK, MATTE)
	for i: int in 5:
		kit.slab(Vector3(0.0, 0.85 + float(i) * 0.075, n + 0.05), Vector3(1.0, 0.035, 0.02), 0.0)
	VehicleBodies._bumper(kit, n + 0.16, 0.6, 2.36, CHROME, 0.3)
	_big_mirrors(kit, s, n - 0.12)
	_frame(kit, spec, n - 2.9, -n + 0.1, 0.8)
	_mudguards(kit, spec)
	# Body with roller shutters, hose bed, ladder on top.
	var back: float = n - 3.0
	kit.use(P)
	kit.slab(Vector3(0.0, 1.62, (back - n) * 0.5), Vector3(2.4, 1.6, back + n), 0.03)
	kit.use(FIXED, Color(0.62, 0.63, 0.65), METAL)
	for side: float in [1.0, -1.0]:
		var count: int = 4
		for i: int in count:
			var z: float = lerpf(back - 0.55, -n + 0.6, float(i) / float(count - 1))
			kit.slab(Vector3(1.205 * side, 1.62, z), Vector3(0.02, 1.2, 0.92), 0.0)
			if kit.far:
				continue
			kit.use(FIXED, Color(0.42, 0.43, 0.45), METAL)
			for k: int in 9:
				kit.slab(Vector3(1.217 * side, 1.1 + float(k) * 0.13, z), Vector3(0.006, 0.02, 0.88), 0.0)
			kit.use(FIXED, Color(0.62, 0.63, 0.65), METAL)
		kit.use(P2)
		kit.slab(Vector3(1.21 * side, 2.33, (back - n) * 0.5), Vector3(0.02, 0.12, back + n - 0.05), 0.0)
		kit.use(FIXED, Color(0.62, 0.63, 0.65), METAL)
	for side: float in [0.36, -0.36]:
		kit.bar(Vector3(side, 2.72, n - 0.9), Vector3(side, 2.66, -n - 0.1), 0.06)
	for i: int in 18:
		if kit.far and i % 4 != 0:
			continue
		var z: float = lerpf(n - 1.1, -n + 0.1, float(i) / 17.0)
		kit.bar(Vector3(-0.36, 2.69, z), Vector3(0.36, 2.69, z), 0.03)
	for z: float in [back - 0.3, -n + 0.5]:
		kit.slab(Vector3(0.0, 2.52, z), Vector3(1.0, 0.24, 0.08), 0.0)
	_wall_text(kit, &"fire", Vector3(1.2, 1.16, n - 1.9), 1.35, Color(0.95, 0.93, 0.85), 0.0)
	VehicleBodies.service_light_bar(kit, 2.72, n - 0.55, 1.9)
	VehicleBodies.bar_lamps(kit, [Vector3(0.95, 2.5, -n - 0.01), Vector3(-0.95, 2.5, -n - 0.01)], Vector3(0.22, 0.12, 0.05), [0, 1], [RED, RED])
	_rear_lamps(kit, -n, 0.84, 0.94)
	VehicleLoft.plate(kit, Vector3(0.0, 0.6, n + 0.255), true)

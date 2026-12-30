class_name MetroCarBuilder
extends RefCounted
## The red line's cars: red body with a silver band, big windows one can see through, three double doors a side,
## benches along the walls, poles and grab rails, line map over the doors, driver's cab with a slanted windscreen at
## the ends of the train, open gangways between the cars. Frame: +Z = forward, origin on the rail head, floor 1.1 m.

const LENGTH: float = 15.0
const GAP: float = 0.7
const HALF_W: float = 1.38
const FLOOR_Y: float = 1.1
const CEILING_Y: float = 3.24
const ROOF_Y: float = 3.62
const DOORS_Z: Array[float] = [-4.7, 0.0, 4.7]
const DOOR_HALF: float = 0.68
const DOOR_TOP: float = 3.12
const SILL_Y: float = 2.0
const LINTEL_Y: float = 2.86
const GANGWAY_HALF: float = 0.55
const GANGWAY_TOP: float = 3.02
const CAB_Z: float = 6.15
const BOGIE_Z: float = 5.1
const END: float = LENGTH * 0.5
const SEAT_Y: float = 0.45
const SEAT_DEPTH: float = 0.48
const WALL: float = 0.07
## Benches: [from z, to z] on both sides (the ends with a cab have no bench beyond it).
const BENCHES: Array[Vector2] = [Vector2(-3.85, -0.85), Vector2(0.85, 3.85), Vector2(5.55, 7.2), Vector2(-7.2, -5.55)]
const HAS_CAB_FRONT: int = 1
const HAS_CAB_REAR: int = 2


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func benches(cabs: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for b: Vector2 in BENCHES:
		if (b.x > 5.0 and cabs & HAS_CAB_FRONT) or (b.y < -5.0 and cabs & HAS_CAB_REAR):
			continue
		out.append(b)
	return out


## Seats as places (car frame, floor height; the sitter looks across the car): [position, yaw].
static func seats(cabs: int) -> Array[Array]:
	var out: Array[Array] = []
	for b: Vector2 in benches(cabs):
		var n: int = maxi(1, int((b.y - b.x) / 0.56))
		for i: int in n:
			var z: float = b.x + (b.y - b.x) * (float(i) + 0.5) / float(n)
			for side: float in [-1.0, 1.0]:
				# HumanModel looks along -Z: turned to the middle of the car.
				out.append([Vector3(side * (HALF_W - WALL - 0.24), FLOOR_Y, z), PI * 0.5 if side > 0.0 else -PI * 0.5])
	return out


static func shell_mesh(cabs: int) -> ArrayMesh:
	var key: StringName = StringName("metro_shell_%d" % cabs)
	var cached: Variant = VehicleCache.get_value(key)
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	_body(kit, cabs)
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(key, mesh)
	return mesh


## Interior: [mesh, material ids by surface]; MetroCar gives each car its own materials.
static func interior_mesh(cabs: int) -> Array:
	var key: StringName = StringName("metro_inside_%d" % cabs)
	var cached: Variant = VehicleCache.get_value(key)
	if cached is Array:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	_inside(kit, cabs)
	var ids: Array[StringName] = []
	var mesh: ArrayMesh = kit.build({}, ids)
	var out: Array = [mesh, ids]
	VehicleCache.set_value(key, out)
	return out


## Wall segments between door openings: [from z, to z].
static func wall_parts() -> Array[Vector2]:
	return [Vector2(-END, -4.7 - DOOR_HALF), Vector2(-4.7 + DOOR_HALF, -DOOR_HALF), Vector2(DOOR_HALF, 4.7 - DOOR_HALF), Vector2(4.7 + DOOR_HALF, END)]


## Windows of a wall segment: [from z, to z].
static func window_parts(part: Vector2, cabs: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var a: float = part.x + 0.22
	var b: float = part.y - 0.22
	if part.y >= END:
		b = 6.0 if cabs & HAS_CAB_FRONT else END - 0.35
	if part.x <= -END:
		a = -6.0 if cabs & HAS_CAB_REAR else -END + 0.35
	var n: int = maxi(1, roundi((b - a) / 1.55))
	for i: int in n:
		out.append(Vector2(lerpf(a, b, float(i) / float(n)) + 0.05, lerpf(a, b, float(i + 1) / float(n)) - 0.05))
	return out


static func _body(kit: SpecialMeshKit, cabs: int) -> void:
	for side: float in [-1.0, 1.0]:
		var x: float = side * (HALF_W - 0.025)
		for part: Vector2 in wall_parts():
			var l: float = part.y - part.x
			var c: float = (part.x + part.y) * 0.5
			kit.add_box(&"metro_red", Vector3(0.05, SILL_Y - 0.82, l), _at(x, (SILL_Y + 0.82) * 0.5, c))
			kit.add_box(&"metro_silver", Vector3(0.056, 0.16, l), _at(x, 1.28, c))
			kit.add_box(&"metro_silver", Vector3(0.056, 0.04, l), _at(x, 1.02, c))
			kit.add_box(&"metro_red", Vector3(0.05, 3.34 - LINTEL_Y, l), _at(x, (3.34 + LINTEL_Y) * 0.5, c))
			var last: float = part.x
			for w: Vector2 in window_parts(part, cabs):
				if w.x - last > 0.01:
					kit.add_box(&"metro_red", Vector3(0.05, LINTEL_Y - SILL_Y, w.x - last), _at(x, (LINTEL_Y + SILL_Y) * 0.5, (w.x + last) * 0.5))
				kit.add_box(&"glass_clear", Vector3(0.012, LINTEL_Y - SILL_Y, w.y - w.x), _at(x, (LINTEL_Y + SILL_Y) * 0.5, (w.x + w.y) * 0.5))
				for y: float in [SILL_Y, LINTEL_Y]:
					kit.add_box(&"rubber_black", Vector3(0.062, 0.035, w.y - w.x + 0.04), _at(x, y, (w.x + w.y) * 0.5))
				for z: float in [w.x, w.y]:
					kit.add_box(&"rubber_black", Vector3(0.062, LINTEL_Y - SILL_Y, 0.035), _at(x, (LINTEL_Y + SILL_Y) * 0.5, z))
				last = w.y
			if part.y - last > 0.01:
				kit.add_box(&"metro_red", Vector3(0.05, LINTEL_Y - SILL_Y, part.y - last), _at(x, (LINTEL_Y + SILL_Y) * 0.5, (part.y + last) * 0.5))
		for d: float in DOORS_Z:
			kit.add_box(&"metro_red", Vector3(0.05, 3.34 - DOOR_TOP, DOOR_HALF * 2.0), _at(x, (3.34 + DOOR_TOP) * 0.5, d))
			kit.add_box(&"metro_silver", Vector3(0.14, 0.05, DOOR_HALF * 2.0 + 0.1), _at(side * (HALF_W + 0.01), FLOOR_Y - 0.03, d))
			# Little orange lamp over each door.
			kit.add_box(&"lamp_warm", Vector3(0.03, 0.05, 0.12), _at(side * (HALF_W + 0.01), 3.22, d))
		# Side sill and door tracks.
		kit.add_box(&"steel_dark", Vector3(0.08, 0.2, LENGTH), _at(side * (HALF_W - 0.06), 0.8, 0.0))
	# Roof: a flat arch.
	var rings: Array[PackedVector3Array] = []
	for z: float in [-END, END]:
		var ring: PackedVector3Array = PackedVector3Array()
		for i: int in 11:
			var a: float = PI * float(i) / 10.0
			ring.append(Vector3(cos(a) * HALF_W, 3.3 + pow(sin(a), 0.7) * 0.32, z))
		rings.append(ring)
	kit.add_loft(&"metro_silver", rings, false, false, false, [], true)
	for z: float in [-4.2, 4.2]:
		kit.add_box(&"box_grey", Vector3(1.5, 0.24, 2.4), _at(0.0, ROOF_Y + 0.08, z))
		for k: int in 5:
			kit.add_box(&"steel_dark", Vector3(1.3, 0.02, 0.12), _at(0.0, ROOF_Y + 0.21, z - 0.9 + 0.45 * float(k)))
	kit.add_box(&"box_grey", Vector3(0.7, 0.14, 1.4), _at(0.0, ROOF_Y + 0.04, 0.0))
	# Under the floor.
	kit.add_box(&"steel_dark", Vector3(2.5, 0.12, LENGTH - 0.1), _at(0.0, 0.98, 0.0))
	for z: float in [-2.2, 0.2, 2.3]:
		kit.add_box(&"bogie", Vector3(2.2, 0.46, 1.7), _at(0.0, 0.64, z))
	kit.add_cylinder(&"steel_dark", 0.18, 2.0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.95, 0.55, -2.0)), 10)
	for e: float in [-1.0, 1.0]:
		var cab: bool = (cabs & (HAS_CAB_FRONT if e > 0.0 else HAS_CAB_REAR)) != 0
		if cab:
			_front(kit, e)
		else:
			_gangway(kit, e)
			kit.add_box(&"steel_dark", Vector3(0.2, 0.22, 0.5), _at(0.0, 0.75, e * (END + 0.1)))


## End wall of the train: driver's windscreen, door in the middle, lamps, apron.
static func _front(kit: SpecialMeshKit, e: float) -> void:
	var z: float = e * END
	kit.add_box(&"metro_red", Vector3(HALF_W * 2.0, 1.32, 0.06), _at(0.0, 1.46, z))
	kit.add_box(&"metro_silver", Vector3(HALF_W * 2.0 + 0.01, 0.16, 0.075), _at(0.0, 1.28, z))
	kit.add_box(&"metro_red", Vector3(HALF_W * 2.0, 0.34, 0.06), _at(0.0, 3.2, z))
	for x: float in [-1.0, 1.0]:
		kit.add_box(&"metro_red", Vector3(0.12, 0.95, 0.06), _at(x * (HALF_W - 0.06), 2.57, z))
		kit.add_box(&"metro_red", Vector3(0.1, 0.95, 0.06), _at(x * 0.46, 2.57, z))
		kit.add_box(&"glass", Vector3(0.78, 0.92, 0.03), _at(x * 0.89, 2.58, z))
		kit.add_box(&"steel_dark", Vector3(0.03, 0.62, 0.02), Transform3D(Basis(Vector3.BACK, x * 0.5), Vector3(x * 0.95, 2.42, z + e * 0.045)))
		# Head lamps low, tail lamps above them (the train lights the right ones).
		kit.add_cylinder(&"chrome", 0.15, 0.06, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x * 0.98, 1.05, z + e * 0.03)), 16)
		kit.add_cylinder(&"chrome", 0.09, 0.06, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x * 0.98, 1.62, z + e * 0.03)), 14)
	kit.add_box(&"glass", Vector3(0.72, 0.92, 0.03), _at(0.0, 2.58, z))
	kit.add_box(&"rubber_black", Vector3(0.02, 1.7, 0.08), _at(-0.42, 1.98, z))
	kit.add_box(&"rubber_black", Vector3(0.02, 1.7, 0.08), _at(0.42, 1.98, z))
	# Destination board (text by MetroCar), anti-climber, coupler.
	kit.add_box(&"steel_dark", Vector3(1.5, 0.24, 0.05), _at(0.0, 3.2, z + e * 0.02))
	kit.add_box(&"steel_dark", Vector3(2.5, 0.22, 0.3), _at(0.0, 0.78, z + e * 0.05))
	kit.add_box(&"steel", Vector3(0.28, 0.24, 0.5), _at(0.0, 0.66, z + e * 0.3))


## Half of the bellows between two cars (outside view and the frame).
static func _gangway(kit: SpecialMeshKit, e: float) -> void:
	var z: float = e * END
	for x: float in [-1.0, 1.0]:
		var w: float = HALF_W - GANGWAY_HALF - 0.12
		kit.add_box(&"metro_red", Vector3(w, 2.5, 0.05), _at(x * (GANGWAY_HALF + 0.12 + w * 0.5), 2.1, z - e * 0.03))
	kit.add_box(&"metro_red", Vector3(HALF_W * 2.0, 3.36 - GANGWAY_TOP - 0.1, 0.05), _at(0.0, (3.36 + GANGWAY_TOP + 0.1) * 0.5, z - e * 0.03))
	for i: int in 4:
		var zz: float = z + e * (0.05 + 0.1 * float(i))
		var o: float = GANGWAY_HALF + (0.16 if i % 2 == 0 else 0.1)
		for x: float in [-1.0, 1.0]:
			kit.add_box(&"rubber_black", Vector3(0.08, GANGWAY_TOP - FLOOR_Y + 0.25, 0.1), _at(x * o, (GANGWAY_TOP + FLOOR_Y) * 0.5, zz))
		kit.add_box(&"rubber_black", Vector3(o * 2.0, 0.08, 0.1), _at(0.0, GANGWAY_TOP + (0.12 if i % 2 == 0 else 0.06), zz))


static func _inside(kit: SpecialMeshKit, cabs: int) -> void:
	var xi: float = HALF_W - WALL
	kit.add_box(&"metro_floor", Vector3(xi * 2.0, 0.05, LENGTH), _at(0.0, FLOOR_Y - 0.02, 0.0))
	# Ceiling: middle panel with two rows of lamps, lower sides.
	kit.add_box(&"metro_wall", Vector3(xi * 2.0, 0.04, LENGTH), _at(0.0, CEILING_Y + 0.02, 0.0))
	for x: float in [-1.0, 1.0]:
		kit.add_box(&"strip_light", Vector3(0.16, 0.03, LENGTH - 1.6), _at(x * 0.52, CEILING_Y - 0.015, 0.0))
		kit.add_box(&"metro_wall", Vector3(0.3, 0.12, LENGTH), _at(x * (xi - 0.14), CEILING_Y - 0.05, 0.0))
	for side: float in [-1.0, 1.0]:
		var x: float = side * (xi + 0.012)
		for part: Vector2 in wall_parts():
			var l: float = part.y - part.x
			var c: float = (part.x + part.y) * 0.5
			kit.add_box(&"metro_wall", Vector3(0.024, SILL_Y - FLOOR_Y, l), _at(x, (SILL_Y + FLOOR_Y) * 0.5, c))
			kit.add_box(&"metro_wall", Vector3(0.024, CEILING_Y - LINTEL_Y, l), _at(x, (CEILING_Y + LINTEL_Y) * 0.5, c))
			var last: float = part.x
			for w: Vector2 in window_parts(part, cabs):
				if w.x - last > 0.01:
					kit.add_box(&"metro_wall", Vector3(0.024, LINTEL_Y - SILL_Y, w.x - last), _at(x, (LINTEL_Y + SILL_Y) * 0.5, (w.x + last) * 0.5))
				last = w.y
			if part.y - last > 0.01:
				kit.add_box(&"metro_wall", Vector3(0.024, LINTEL_Y - SILL_Y, part.y - last), _at(x, (LINTEL_Y + SILL_Y) * 0.5, (part.y + last) * 0.5))
		for d: float in DOORS_Z:
			kit.add_box(&"metro_wall", Vector3(0.05, CEILING_Y - DOOR_TOP, DOOR_HALF * 2.0), _at(side * (xi - 0.005), (CEILING_Y + DOOR_TOP) * 0.5, d))
			kit.add_box(&"paint_yellow", Vector3(0.12, 0.012, DOOR_HALF * 2.0), _at(side * (xi - 0.06), FLOOR_Y + 0.008, d))
			# Glass screens beside the doors with a grab pole.
			for k: float in [-1.0, 1.0]:
				if absf(d + k * 0.8) > 6.3 and _is_cab_side(d, cabs):
					continue
				kit.add_tube(&"pole_steel", PackedVector3Array([Vector3(side * (xi - SEAT_DEPTH - 0.04), FLOOR_Y, d + k * (DOOR_HALF + 0.12)), Vector3(side * (xi - SEAT_DEPTH - 0.04), CEILING_Y, d + k * (DOOR_HALF + 0.12))]), 0.018, 8)
				kit.add_box(&"metro_wall", Vector3(SEAT_DEPTH - 0.02, 0.75, 0.03), _at(side * (xi - SEAT_DEPTH * 0.5), FLOOR_Y + 0.55, d + k * (DOOR_HALF + 0.12)))
		# Benches: shells side by side, back, heater box.
		for b: Vector2 in benches(cabs):
			var len: float = b.y - b.x
			kit.add_box(&"metro_floor", Vector3(SEAT_DEPTH - 0.12, SEAT_Y - 0.06, len), _at(side * (xi - (SEAT_DEPTH - 0.12) * 0.5), FLOOR_Y + (SEAT_Y - 0.06) * 0.5, (b.x + b.y) * 0.5))
			var n: int = maxi(1, int(len / 0.56))
			for i: int in n:
				var z: float = b.x + len * (float(i) + 0.5) / float(n)
				kit.add_box(&"metro_seat", Vector3(SEAT_DEPTH, 0.05, 0.5), _at(side * (xi - SEAT_DEPTH * 0.5), FLOOR_Y + SEAT_Y - 0.02, z))
				kit.add_box(&"metro_seat", Vector3(0.05, 0.42, 0.5), Transform3D(Basis(Vector3.BACK, -side * 0.14), Vector3(side * (xi - 0.05), FLOOR_Y + SEAT_Y + 0.22, z)))
			# Grab rail over the bench with hangers and hand loops.
			var rail_x: float = side * (xi - SEAT_DEPTH - 0.02)
			kit.add_tube(&"pole_steel", PackedVector3Array([Vector3(rail_x, 2.98, b.x - 0.05), Vector3(rail_x, 2.98, b.y + 0.05)]), 0.016, 8)
			for i: int in int(len / 0.75):
				var z: float = b.x + 0.4 + float(i) * 0.75
				kit.add_box(&"rubber_black", Vector3(0.012, 0.16, 0.03), _at(rail_x, 2.9, z))
				kit.add_box(&"metro_seat", Vector3(0.02, 0.025, 0.14), _at(rail_x, 2.72, z))
				for q: float in [-0.06, 0.06]:
					kit.add_box(&"metro_seat", Vector3(0.02, 0.12, 0.02), _at(rail_x, 2.78, z + q))
	# Poles in the middle beside the doors.
	for d: float in DOORS_Z:
		kit.add_tube(&"pole_steel", PackedVector3Array([Vector3(0.0, FLOOR_Y, d), Vector3(0.0, CEILING_Y, d)]), 0.02, 10)
	# Line map: white board, red line, six stops.
	for side: float in [-1.0, 1.0]:
		for z: float in [-2.35, 2.35]:
			var x: float = side * (xi - 0.02)
			kit.add_box(&"white_life", Vector3(0.02, 0.24, 1.9), _at(x, 3.02, z))
			kit.add_box(&"warn_red", Vector3(0.026, 0.035, 1.6), _at(x, 3.02, z))
			for i: int in 6:
				kit.add_box(&"steel_dark", Vector3(0.03, 0.075, 0.075), _at(x, 3.02, z - 0.8 + 0.32 * float(i)))
				kit.add_box(&"white_life", Vector3(0.034, 0.045, 0.045), _at(x, 3.02, z - 0.8 + 0.32 * float(i)))
	for e: float in [-1.0, 1.0]:
		var cab: bool = (cabs & (HAS_CAB_FRONT if e > 0.0 else HAS_CAB_REAR)) != 0
		if cab:
			# Partition with the driver's door and a small dark window.
			kit.add_box(&"metro_wall", Vector3(xi * 2.0, CEILING_Y - FLOOR_Y, 0.05), _at(0.0, (CEILING_Y + FLOOR_Y) * 0.5, e * CAB_Z))
			kit.add_box(&"metro_silver", Vector3(0.74, 1.95, 0.02), _at(0.0, FLOOR_Y + 0.98, e * (CAB_Z - 0.03)))
			kit.add_box(&"glass", Vector3(0.44, 0.5, 0.03), _at(0.0, FLOOR_Y + 1.5, e * (CAB_Z - 0.035)))
			kit.add_box(&"steel", Vector3(0.03, 0.16, 0.05), _at(0.28, FLOOR_Y + 1.0, e * (CAB_Z - 0.06)))
			kit.add_box(&"stripe_red", Vector3(0.14, 0.2, 0.05), _at(-0.75, FLOOR_Y + 1.4, e * (CAB_Z - 0.05)))
			# The driver's desk and the back of the cab, seen through the windscreen.
			kit.add_box(&"steel_dark", Vector3(xi * 2.0, 0.9, 0.5), _at(0.0, FLOOR_Y + 0.45, e * (END - 0.32)))
		else:
			for x: float in [-1.0, 1.0]:
				var w: float = xi - GANGWAY_HALF
				kit.add_box(&"metro_wall", Vector3(w, CEILING_Y - FLOOR_Y, 0.04), _at(x * (GANGWAY_HALF + w * 0.5), (CEILING_Y + FLOOR_Y) * 0.5, e * (END - 0.06)))
				kit.add_box(&"rubber_black", Vector3(0.05, GANGWAY_TOP - FLOOR_Y, 0.42), _at(x * (GANGWAY_HALF + 0.02), (GANGWAY_TOP + FLOOR_Y) * 0.5, e * (END + 0.17)))
			kit.add_box(&"metro_wall", Vector3(GANGWAY_HALF * 2.0, CEILING_Y - GANGWAY_TOP, 0.04), _at(0.0, (CEILING_Y + GANGWAY_TOP) * 0.5, e * (END - 0.06)))
			kit.add_box(&"rubber_black", Vector3(GANGWAY_HALF * 2.0, 0.05, 0.42), _at(0.0, GANGWAY_TOP, e * (END + 0.17)))
			kit.add_box(&"steel", Vector3(GANGWAY_HALF * 2.0, 0.03, 0.62), _at(0.0, FLOOR_Y + 0.0 - (0.012 if e > 0.0 else 0.0), e * (END + 0.1)))


static func _is_cab_side(d: float, cabs: int) -> bool:
	return (d > 3.0 and cabs & HAS_CAB_FRONT) or (d < -3.0 and cabs & HAS_CAB_REAR)


## One door leaf set of a side: the three leaves that slide the same way ([param way] +1 / -1 along z).
static func door_mesh(way: float) -> ArrayMesh:
	var key: StringName = &"metro_door_a" if way > 0.0 else &"metro_door_b"
	var cached: Variant = VehicleCache.get_value(key)
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var h: float = DOOR_TOP - FLOOR_Y
	var w: float = DOOR_HALF
	for d: float in DOORS_Z:
		var z: float = d + way * w * 0.5
		var y0: float = FLOOR_Y
		kit.add_box(&"metro_red", Vector3(0.04, 0.95, w - 0.01), _at(0.0, y0 + 0.475, z))
		kit.add_box(&"metro_silver", Vector3(0.046, 0.16, w - 0.01), _at(0.0, 1.28, z))
		kit.add_box(&"metro_red", Vector3(0.04, 0.2, w - 0.01), _at(0.0, y0 + h - 0.1, z))
		for q: float in [-1.0, 1.0]:
			kit.add_box(&"metro_red", Vector3(0.04, h, 0.09), _at(0.0, y0 + h * 0.5, z + q * (w * 0.5 - 0.05)))
		kit.add_box(&"glass_clear", Vector3(0.012, h - 1.12, w - 0.18), _at(0.0, y0 + 0.95 + (h - 1.15) * 0.5, z))
		kit.add_box(&"rubber_black", Vector3(0.05, h, 0.025), _at(0.0, y0 + h * 0.5, d + way * 0.012))
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(key, mesh)
	return mesh


# ------------------------------------------------------------------------------------------------- collision
## Floor, walls with door gaps, ends, roof, benches; walls are thick outward so nobody is squeezed through.
static func add_collision(body: StaticBody3D, cabs: int) -> void:
	var xi: float = HALF_W - WALL
	var hgt: float = CEILING_Y - FLOOR_Y
	BoatHull.add_box(body, Vector3(0.0, FLOOR_Y - 0.15, 0.0), Vector3(HALF_W * 2.0, 0.3, LENGTH), "Floor")
	BoatHull.add_box(body, Vector3(0.0, (CEILING_Y + ROOF_Y) * 0.5, 0.0), Vector3(HALF_W * 2.0, ROOF_Y - CEILING_Y, LENGTH), "Roof")
	BoatHull.add_box(body, Vector3(0.0, 0.6, 0.0), Vector3(2.4, 0.7, LENGTH - 1.0), "Under")
	for side: float in [-1.0, 1.0]:
		for part: Vector2 in wall_parts():
			BoatHull.add_box(body, Vector3(side * (xi + WALL * 0.5), FLOOR_Y + hgt * 0.5, (part.x + part.y) * 0.5), Vector3(WALL, hgt, part.y - part.x), "Wall")
		for b: Vector2 in benches(cabs):
			BoatHull.add_box(body, Vector3(side * (xi - SEAT_DEPTH * 0.5), FLOOR_Y + SEAT_Y * 0.5, (b.x + b.y) * 0.5), Vector3(SEAT_DEPTH, SEAT_Y, b.y - b.x), "Bench")
	for e: float in [-1.0, 1.0]:
		var cab: bool = (cabs & (HAS_CAB_FRONT if e > 0.0 else HAS_CAB_REAR)) != 0
		if cab:
			BoatHull.add_box(body, Vector3(0.0, FLOOR_Y + hgt * 0.5, e * (CAB_Z + (END - CAB_Z) * 0.5)), Vector3(HALF_W * 2.0, hgt, END - CAB_Z), "Cab")
		else:
			var w: float = HALF_W - GANGWAY_HALF
			for x: float in [-1.0, 1.0]:
				BoatHull.add_box(body, Vector3(x * (GANGWAY_HALF + w * 0.5), FLOOR_Y + hgt * 0.5, e * (END + GAP * 0.25 - 0.06)), Vector3(w, hgt, GAP * 0.5 + 0.12), "End")
			BoatHull.add_box(body, Vector3(0.0, FLOOR_Y - 0.15, e * (END + GAP * 0.35)), Vector3(GANGWAY_HALF * 2.0 + 0.2, 0.3, GAP * 0.75), "Plate")
			BoatHull.add_box(body, Vector3(0.0, GANGWAY_TOP + 0.1, e * (END + GAP * 0.25)), Vector3(GANGWAY_HALF * 2.0 + 0.2, 0.2, GAP * 0.5), "Hood")


## Collision of the closed doors of one side.
static func door_boxes(body: StaticBody3D, side: float) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for d: float in DOORS_Z:
		out.append(BoatHull.add_box(body, Vector3(side * (HALF_W - WALL * 0.5), (FLOOR_Y + DOOR_TOP) * 0.5, d), Vector3(WALL, DOOR_TOP - FLOOR_Y, DOOR_HALF * 2.0), "Door"))
	return out

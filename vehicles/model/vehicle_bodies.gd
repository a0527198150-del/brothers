class_name VehicleBodies
extends RefCounted
## One function per body shape: build(spec, far) gives the finished mesh of a vehicle type. Cars and vans are
## lofted from a VehicleShape; trucks, buses and open vehicles are put together in VehicleBodiesHeavy and
## VehicleBodiesOpen. A real model can replace any of them here later (same axles, seats and size in the spec).

const P: int = VehicleKit.Part.PAINT_A
const P2: int = VehicleKit.Part.PAINT_B
const FIXED: int = VehicleKit.Part.FIXED
const CHROME: int = VehicleKit.Part.CHROME
const MATTE: int = VehicleKit.Finish.MATTE
const SATIN: int = VehicleKit.Finish.SATIN
const METAL: int = VehicleKit.Finish.METAL
const DARK: Color = Color(0.03, 0.03, 0.033)
const RED: Color = Color(1.0, 0.06, 0.05)
const BLUE: Color = Color(0.1, 0.3, 1.0)
const AMBER: Color = Color(1.0, 0.5, 0.03)
const NAVY_TEXT: Color = Color(0.03, 0.05, 0.16)


## The mesh of [param spec] (near: two surfaces, body and glass; far: one simple surface).
static func build(spec: VehicleSpec, far: bool) -> ArrayMesh:
	return build_kit(spec, far).build_mesh()


static func build_kit(spec: VehicleSpec, far: bool) -> VehicleKit:
	var kit: VehicleKit = VehicleKit.new()
	kit.far = far
	kit.body_half = Vector3(spec.width, spec.height, spec.length) * 0.5
	kit.body_center = Vector3(0.0, spec.height * 0.5, 0.0)
	match spec.body:
		&"old_sedan":
			_old_sedan(kit, spec)
		&"hatchback":
			_hatchback(kit, spec)
		&"coupe":
			_coupe(kit, spec)
		&"muscle":
			_muscle(kit, spec)
		&"luxury":
			_luxury(kit, spec)
		&"armored_limousine":
			_armored_limousine(kit, spec)
		&"suv":
			_suv(kit, spec)
		&"jeep":
			_jeep(kit, spec)
		&"pickup":
			_pickup(kit, spec)
		&"small_van":
			_small_van(kit, spec)
		&"large_van":
			_large_van(kit, spec)
		&"box_truck", &"tow_truck", &"garbage_truck", &"money_truck", &"command_truck", &"fire_engine", &"long_hood", \
				&"armored_truck", &"bus":
			VehicleBodiesHeavy.build(kit, spec)
		&"motorcycle", &"dirt_bike", &"bicycle", &"tractor", &"forklift":
			VehicleBodiesOpen.build(kit, spec)
		_:
			_sedan(kit, spec)
	return kit


static func base_shape(spec: VehicleSpec) -> VehicleShape:
	var s: VehicleShape = VehicleShape.new()
	s.axles = spec.axle_z
	s.wheel_radius = spec.wheel_radius
	s.wheel_width = spec.wheel_width
	s.track = spec.track
	s.arch_radius = spec.wheel_radius + 0.065
	return s


## Curve from front to back given as z, value, z, value ...
static func curve(values: Array[float]) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, values.size(), 2):
		out.append(Vector2(values[i], values[i + 1]))
	return out


# --- cars -----------------------------------------------------------------------------------------------------

static func _old_sedan(kit: VehicleKit, spec: VehicleSpec) -> void:
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([2.6, 0.80, 2.5, 0.865, 1.9, 0.905, 1.08, 0.965, -1.55, 0.985, -2.4, 0.965, -2.6, 0.9])
	s.half = curve([2.6, 0.87, 2.46, 0.935, 1.6, 0.965, 0.0, 0.975, -1.6, 0.965, -2.44, 0.925, -2.6, 0.87])
	s.bottom = curve([2.6, 0.4, 2.35, 0.29, -2.3, 0.31, -2.6, 0.42])
	s.crown = 0.03
	s.shoulder = 0.07
	s.glass_z = Vector4(1.14, 0.4, -1.02, -1.68)
	s.roof_y = 1.435
	s.glass_half_base = 0.9
	s.glass_half_top = 0.67
	s.windshield_bulge = 0.07
	s.posts = [Vector3(0.0, 0.045, 0), Vector3(0.455, 0.495, 2), Vector3(0.86, 1.0, 0)]
	var police: bool = spec.id == VehicleCatalog.OLD_CRUISER
	if police:
		s.second_paint = [Vector2(0.98, -0.98)]
		s.roof_part = P2
		s.posts = [Vector3(0.0, 0.045, 1), Vector3(0.455, 0.495, 2), Vector3(0.86, 1.0, 1)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [0.99, -0.14, -0.99])
	VehicleLoft.handles(kit, s, [0.02, -0.82], 0.86, true)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2, -1.2], true, police)
	_people(kit, spec)
	_wheels(kit, spec, 0)
	# Square chrome nose of an old sedan: wide grille, twin lamps, thick bumpers.
	_box_lamps(kit, 2.6, 0.7, 0.5, 0.36, 0.15)
	_grille(kit, 2.605, 0.695, 0.62, 0.15, 5, true)
	_tail_bar(kit, -2.6, 0.76, 0.56, 0.42, 0.15)
	_bumper(kit, 2.64, 0.47, 1.86, CHROME if not police else FIXED, 0.17)
	_bumper(kit, -2.64, 0.49, 1.86, CHROME if not police else FIXED, 0.17)
	_side_trim(kit, s, 0.62)
	_mirrors(kit, s, 0.9, police)
	VehicleLoft.plate(kit, Vector3(0.0, 0.47, 2.735), true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.74, -2.622), false)
	_exhaust(kit, -2.62, 0.5)
	if police:
		old_light_bar(kit, 1.505, -0.3)
		push_bar(kit, 2.78, 0.62, 0.62)
		spotlight(kit, Vector3(0.98, 1.1, 0.95))
		_antenna(kit, Vector3(0.0, 1.0, -2.1), 0.75)
		_police_decals(kit, s, Vector2(0.5, 0.735), Vector2(-0.47, 0.6), &"force", 1.0)
		_fleet_numbers(kit, s, Vector2(-1.95, 0.8), Vector3(0.0, 1.474, -0.78), 0)
		_badge_flat(kit, Vector3(0.0, 0.83, -2.612), 0.17, false)


static func _sedan(kit: VehicleKit, spec: VehicleSpec) -> void:
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([2.42, 0.69, 2.32, 0.77, 1.95, 0.855, 1.25, 0.94, 0.9, 0.965, -1.3, 1.01, -2.0, 1.03, -2.34, 1.01,
			-2.43, 0.94])
	s.half = curve([2.42, 0.69, 2.3, 0.8, 1.98, 0.885, 1.4, 0.918, 0.0, 0.925, -1.4, 0.922, -2.05, 0.875, -2.34, 0.79,
			-2.43, 0.72])
	s.bottom = curve([2.42, 0.33, 2.2, 0.215, -2.1, 0.235, -2.43, 0.4])
	s.glass_z = Vector4(1.3, 0.28, -0.95, -1.88)
	s.roof_y = 1.445
	s.glass_half_base = 0.86
	s.glass_half_top = 0.61
	s.posts = [Vector3(0.0, 0.05, 0), Vector3(0.44, 0.475, 2), Vector3(0.83, 1.0, 0)]
	var dressed: StringName = &""
	if spec.id == &"new_cruiser":
		dressed = &"force"
		s.second_paint = [Vector2(1.04, -0.98)]
		s.roof_part = P2
		s.posts = [Vector3(0.0, 0.05, 1), Vector3(0.44, 0.475, 2), Vector3(0.83, 1.0, 1)]
	elif spec.id == &"hq_car":
		dressed = &"hq"
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [1.05, -0.05, -1.0])
	VehicleLoft.handles(kit, s, [0.12, -0.8], 0.87, false)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2, -1.12], true, dressed == &"force")
	_people(kit, spec)
	_wheels(kit, spec, 1 if spec.id != &"taxi" else 0)
	_slim_lamps(kit, s, 0.36, 0.605)
	_grille(kit, 2.43, 0.56, 0.86, 0.16, 4, false)
	_lower_bumper(kit, s, 2.43, 0.36)
	_tail_wrap(kit, s, 0.34, 0.83)
	_lower_bumper(kit, s, -2.43, 0.42)
	_mirrors(kit, s, 0.92, dressed != &"")
	VehicleLoft.plate(kit, Vector3(0.0, 0.42, 2.475), true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.66, -2.447), false)
	_exhaust(kit, -2.42, 0.55)
	match dressed:
		&"force":
			slim_light_bar(kit, 1.51, -0.32)
			_antenna(kit, Vector3(0.0, 1.46, -0.85), 0.35)
			_police_decals(kit, s, Vector2(0.55, 0.74), Vector2(-0.5, 0.6), &"force", 1.0)
			_fleet_numbers(kit, s, Vector2(-1.72, 0.86), Vector3(0.0, 1.482, -0.72), 0)
			_stripe(kit, s, 0.45, Color(0.05, 0.12, 0.42), 2.1, -2.1)
			_badge_flat(kit, Vector3(0.0, 0.88, -2.441), 0.17, false)
		&"hq":
			slim_light_bar(kit, 1.51, -0.32)
			_police_decals(kit, s, Vector2(0.55, 0.72), Vector2(-0.5, 0.6), &"hq", 0.0)
			_stripe(kit, s, 0.88, Color(0.86, 0.66, 0.2), 2.1, -2.2)
			_badge_flat(kit, Vector3(0.0, 0.88, -2.441), 0.17, false)
			# Pennants of the commander on the fenders.
			for side: float in [1.0, -1.0]:
				kit.use(CHROME)
				kit.rod(Vector3(0.7 * side, 0.84, 2.0), Vector3(0.7 * side, 1.16, 2.0), 0.008, 0.006, 5)
				kit.use(FIXED, Color(0.08, 0.16, 0.5), VehicleKit.Finish.CLOTH)
				kit.box(Vector3(0.008, 0.12, 0.2), Transform3D(Basis.IDENTITY, Vector3(0.7 * side, 1.09, 1.89)))
	if spec.id == &"taxi":
		_roof_sign(kit, 1.55, -0.3, &"taxi", Color(1.0, 0.85, 0.35), true)
		kit.use(VehicleKit.Part.TINT_DECAL, DARK, 0.0)
		VehicleLoft.side_decal(kit, s, VehicleDecals.uv(&"taxi"), 0.5, 0.6, Vector2(0.72, 0.09) * 1.5)
		if not kit.far:
			kit.use(FIXED, DARK, SATIN)
			for i: int in 14:
				var z: float = lerpf(1.0, -1.0, float(i) / 13.0)
				for side: float in [1.0, -1.0]:
					VehicleLoft.side_strip(kit, s, Vector2(z + 0.036, 0.83 - 0.03 * float(i % 2)), Vector2(z - 0.036, 0.83 - 0.03
							* float(i % 2)), 0.03, side, 1)
	elif spec.id == &"unmarked_car":
		# Hidden lights behind the grille and the rear window; a short antenna gives it away to a sharp eye.
		bar_lamps(kit, [Vector3(0.24, 0.57, 2.45), Vector3(-0.24, 0.57, 2.45)], Vector3(0.12, 0.05, 0.02), [0, 2])
		bar_lamps(kit, [Vector3(0.3, 1.1, -1.72), Vector3(-0.3, 1.1, -1.72)], Vector3(0.16, 0.04, 0.03), [1, 3])
		_antenna(kit, Vector3(0.0, 1.04, -1.98), 0.3)


static func _hatchback(kit: VehicleKit, spec: VehicleSpec) -> void:
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([2.0, 0.7, 1.92, 0.78, 1.6, 0.87, 1.1, 0.95, 0.8, 0.975, -1.4, 1.03, -1.86, 1.03, -2.0, 0.98])
	s.half = curve([2.0, 0.66, 1.9, 0.77, 1.6, 0.85, 1.0, 0.875, 0.0, 0.88, -1.2, 0.878, -1.8, 0.82, -2.0, 0.74])
	s.bottom = curve([2.0, 0.34, 1.8, 0.22, -1.75, 0.24, -2.0, 0.38])
	s.glass_z = Vector4(1.12, 0.3, -1.42, -1.94)
	s.roof_y = 1.475
	s.glass_half_base = 0.82
	s.glass_half_top = 0.6
	s.posts = [Vector3(0.0, 0.05, 0), Vector3(0.47, 0.51, 2), Vector3(0.84, 1.0, 0)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [0.93, -0.38])
	VehicleLoft.handles(kit, s, [-0.22], 0.88, false)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2, -1.05])
	_people(kit, spec)
	_wheels(kit, spec, 1)
	_slim_lamps(kit, s, 0.32, 0.62)
	_grille(kit, 2.01, 0.56, 0.7, 0.12, 3, false)
	_lower_bumper(kit, s, 2.01, 0.36)
	_upright_tails(kit, s, -1.96, 0.88, Vector2(0.1, 0.24))
	_lower_bumper(kit, s, -2.01, 0.4)
	_mirrors(kit, s, 0.75, false)
	VehicleLoft.plate(kit, Vector3(0.0, 0.42, 2.055), true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.7, -2.02), false)
	_exhaust(kit, -2.0, 0.45)
	kit.use(P)
	kit.slab(Vector3(0.0, 1.475, -1.5), Vector3(1.1, 0.03, 0.2), 0.012)


static func _coupe(kit: VehicleKit, spec: VehicleSpec) -> void:
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([2.24, 0.5, 2.12, 0.6, 1.7, 0.74, 1.05, 0.835, 0.8, 0.86, -1.2, 0.92, -1.9, 0.95, -2.2, 0.93, -2.26,
			0.87])
	s.half = curve([2.24, 0.68, 2.05, 0.84, 1.5, 0.945, 0.9, 0.93, 0.1, 0.915, -0.7, 0.945, -1.35, 0.975, -1.95, 0.93,
			-2.26, 0.8])
	s.bottom = curve([2.24, 0.26, 2.0, 0.15, -1.9, 0.16, -2.26, 0.36])
	s.crown = 0.06
	s.shoulder = 0.12
	s.glass_z = Vector4(1.0, -0.02, -0.62, -1.72)
	s.roof_y = 1.225
	s.glass_half_base = 0.84
	s.glass_half_top = 0.56
	s.posts = [Vector3(0.0, 0.05, 0), Vector3(0.6, 1.0, 0)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [0.85, -0.5])
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2])
	_people(kit, spec)
	_wheels(kit, spec, 3)
	_slim_lamps(kit, s, 0.5, 0.42, 0.8)
	kit.use(FIXED, DARK, MATTE)
	for x: float in [0.0, 0.55, -0.55]:
		kit.slab(Vector3(x, 0.33, 2.23), Vector3(0.4, 0.16, 0.06), 0.03)
	_tail_wrap(kit, s, 0.4, 0.76)
	_mirrors(kit, s, 0.62, false)
	VehicleLoft.plate(kit, Vector3(0.0, 0.38, 2.275), true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.55, -2.285), false)
	# Diffuser, twin pipes, side intakes.
	kit.use(FIXED, DARK, MATTE)
	kit.slab(Vector3(0.0, 0.33, -2.2), Vector3(1.3, 0.16, 0.14), 0.03)
	kit.use(CHROME)
	for x: float in [0.42, -0.42]:
		kit.rod(Vector3(x, 0.35, -2.2), Vector3(x, 0.35, -2.31), 0.05, 0.05, 10)
	kit.use(FIXED, DARK, MATTE)
	for side: float in [1.0, -1.0]:
		VehicleLoft.side_strip(kit, s, Vector2(-0.62, 0.48), Vector2(-0.72, 0.72), 0.16, side, 3)
	if spec.id == &"race_car":
		_race_dress(kit, s, spec)
	else:
		kit.use(P)
		kit.slab(Vector3(0.0, 1.0, -2.08), Vector3(1.4, 0.02, 0.2), 0.0)


static func _muscle(kit: VehicleKit, spec: VehicleSpec) -> void:
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([2.44, 0.76, 2.36, 0.84, 1.7, 0.905, 0.95, 0.95, 0.6, 0.965, -1.3, 1.0, -2.1, 1.01, -2.38, 0.99, -2.44,
			0.94])
	s.half = curve([2.44, 0.83, 2.3, 0.91, 1.5, 0.955, 0.4, 0.935, -0.6, 0.94, -1.35, 0.975, -2.1, 0.94, -2.44, 0.85])
	s.bottom = curve([2.44, 0.36, 2.2, 0.22, -2.2, 0.24, -2.44, 0.42])
	s.crown = 0.05
	s.glass_z = Vector4(0.85, 0.02, -0.75, -1.75)
	s.roof_y = 1.35
	s.glass_half_base = 0.86
	s.glass_half_top = 0.61
	s.posts = [Vector3(0.0, 0.05, 0), Vector3(0.62, 1.0, 0)]
	var police: bool = spec.id == &"pursuit_cruiser"
	if police:
		s.second_paint = [Vector2(0.68, -0.62)]
		s.roof_part = P2
		s.posts = [Vector3(0.0, 0.05, 1), Vector3(0.62, 1.0, 1)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [0.7, -0.63])
	VehicleLoft.handles(kit, s, [-0.45], 0.87, not police)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2, -1.05])
	_people(kit, spec)
	_wheels(kit, spec, 1)
	# Full-width dark nose with round lamps, hood scoop.
	kit.use(FIXED, DARK, MATTE)
	kit.slab(Vector3(0.0, 0.67, 2.44), Vector3(1.62, 0.2, 0.05), 0.03)
	for side: float in [1.0, -1.0]:
		for k: int in 2:
			var x: float = (0.68 - float(k) * 0.21) * side
			kit.use(CHROME)
			kit.rod(Vector3(x, 0.67, 2.44), Vector3(x, 0.67, 2.476), 0.092, 0.092, 12)
			kit.use(VehicleKit.Part.HEAD, VehicleKit.WHITE, 0.0 if side > 0.0 else 1.0)
			kit.rod(Vector3(x, 0.67, 2.46), Vector3(x, 0.67, 2.482), 0.078, 0.07, 12)
	kit.use(P)
	kit.slab(Vector3(0.0, 0.965, 1.35), Vector3(0.56, 0.07, 0.75), 0.03)
	kit.use(FIXED, DARK, MATTE)
	kit.slab(Vector3(0.0, 0.97, 1.735), Vector3(0.48, 0.045, 0.02), 0.0)
	_bumper(kit, 2.47, 0.46, 1.74, FIXED if police else CHROME, 0.12)
	_bumper(kit, -2.47, 0.5, 1.74, FIXED if police else CHROME, 0.12)
	kit.use(FIXED, DARK, MATTE)
	kit.slab(Vector3(0.0, 0.78, -2.44), Vector3(1.56, 0.17, 0.04), 0.02)
	for side: float in [1.0, -1.0]:
		for k: int in 3:
			kit.use(VehicleKit.Part.TAIL, VehicleKit.WHITE, 0.0 if side > 0.0 else 1.0)
			kit.slab(Vector3((0.7 - float(k) * 0.17) * side, 0.78, -2.465), Vector3(0.13, 0.12, 0.03), 0.02)
		kit.use(VehicleKit.Part.REVERSE)
		kit.slab(Vector3(0.18 * side, 0.78, -2.462), Vector3(0.1, 0.07, 0.03), 0.01)
	_mirrors(kit, s, 0.55, police)
	VehicleLoft.plate(kit, Vector3(0.0, 0.46, 2.54), true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.5, -2.542), false)
	for x: float in [0.5, -0.5]:
		kit.use(CHROME)
		kit.rod(Vector3(x, 0.3, -2.3), Vector3(x, 0.3, -2.5), 0.04, 0.04, 8)
	if police:
		slim_light_bar(kit, 1.42, -0.3)
		_police_decals(kit, s, Vector2(0.4, 0.72), Vector2(-0.28, 0.56), &"pursuit", 1.0, 0.62)
		_fleet_numbers(kit, s, Vector2(-1.9, 0.82), Vector3(0.0, 1.39, -0.62), 0)
		_badge_flat(kit, Vector3(0.0, 0.93, -2.45), 0.14, false)
	elif spec.id == &"meir_race_car":
		_race_dress(kit, s, spec)
	else:
		# Twin racing stripes over the hood and the roof.
		kit.use(P2)
		for x: float in [0.2, -0.2]:
			var rows: Array[PackedVector3Array] = []
			for i: int in 7:
				var z: float = lerpf(2.38, 0.98, float(i) / 6.0)
				var y: float = s.deck_at(z) + s.crown * 0.93 + 0.006
				rows.append(PackedVector3Array([Vector3(x - 0.09, y, z), Vector3(x + 0.09, y, z)]))
			kit.grid_facing(rows, Vector3.UP)


static func _luxury(kit: VehicleKit, spec: VehicleSpec) -> void:
	# A limousine is the same body, longer behind the front doors.
	var e: float = (spec.length - 5.2) * 0.5
	var f: float = e
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([2.6 + f, 0.74, 2.5 + f, 0.83, 2.1 + f, 0.905, 1.35 + f, 0.965, 1.0 + f, 0.985, -1.4 - e, 1.02, -2.1 - e, 1.04,
			-2.5 - e, 1.02, -2.6 - e, 0.95])
	s.half = curve([2.6 + f, 0.78, 2.48 + f, 0.87, 2.1 + f, 0.93, 1.4 + f, 0.955, 0.0, 0.96, -1.5 - e, 0.955, -2.15 - e, 0.91,
			-2.5 - e, 0.84, -2.6 - e, 0.78])
	s.bottom = curve([2.6 + f, 0.36, 2.35 + f, 0.235, -2.3 - e, 0.25, -2.6 - e, 0.42])
	s.glass_z = Vector4(1.4 + f, 0.42 + f, -1.05 - e, -1.98 - e)
	s.roof_y = 1.47
	s.glass_half_base = 0.89
	s.glass_half_top = 0.64
	var span: float = s.glass_z.x - s.glass_z.w
	if spec.id == &"limousine":
		s.posts = [Vector3(0.0, 0.035, 0), Vector3(0.27, 0.295, 2), Vector3(0.4, 0.42, 2), Vector3(0.62, 0.645, 2),
				Vector3(0.88, 1.0, 0)]
	else:
		s.posts = [Vector3(0.0, 0.05, 0), Vector3(0.44, 0.475, 2), Vector3(0.84, 1.0, 0)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	var seams_z: Array[float] = [1.12 + f, 0.0 + f, -1.02 - e]
	if spec.id == &"limousine":
		seams_z.append(-0.02 - e)
	VehicleLoft.seams(kit, s, seams_z)
	var handle_z: Array[float] = [0.16 + f, -0.84 - e]
	VehicleLoft.handles(kit, s, handle_z, 0.9, true)
	var rows_z: Array[float] = [spec.seats[0].z - 0.2, -1.2 - e]
	VehicleLoft.interior(kit, s, spec.seats, rows_z)
	_people(kit, spec)
	_wheels(kit, spec, 1)
	_slim_lamps(kit, s, 0.34, 0.655)
	_grille(kit, 2.61 + f, 0.66, 0.62, 0.26, 7, true)
	_lower_bumper(kit, s, 2.61 + f, 0.38)
	_tail_wrap(kit, s, 0.34, 0.84)
	_lower_bumper(kit, s, -2.61 - e, 0.44)
	_mirrors(kit, s, 1.02 + f, false)
	kit.use(CHROME)
	if not kit.far:
		for side: float in [1.0, -1.0]:
			for k: Vector2 in [Vector2(s.axles[0] - s.arch_radius - 0.03, s.axles[1] + s.arch_radius + 0.03)]:
				VehicleLoft.side_strip(kit, s, Vector2(k.x, 0.42), Vector2(k.y, 0.42), 0.022, side, 14, 0.008)
			for i: int in 7:
				var u0: float = lerpf(0.05, 0.84, float(i) / 7.0)
				var u1: float = lerpf(0.05, 0.84, float(i + 1) / 7.0)
				kit.bar(VehicleLoft.glass_point(s, u0, 0.02, side, 0.008), VehicleLoft.glass_point(s, u1, 0.02, side, 0.008), 0.014)
	VehicleLoft.plate(kit, Vector3(0.0, 0.42, 2.66 + f), true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.68, -2.62 - e), false)
	for x: float in [0.55, -0.55]:
		kit.use(CHROME)
		kit.slab(Vector3(x, 0.34, -2.6 - e), Vector3(0.16, 0.06, 0.06), 0.02)
	assert(span > 0.0)


static func _armored_limousine(kit: VehicleKit, spec: VehicleSpec) -> void:
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([2.8, 0.86, 2.72, 0.95, 2.2, 1.0, 1.4, 1.05, 1.1, 1.07, -1.6, 1.1, -2.4, 1.1, -2.7, 1.07, -2.8, 1.0])
	s.half = curve([2.8, 0.88, 2.65, 0.96, 1.8, 1.0, 0.0, 1.01, -1.8, 1.0, -2.6, 0.96, -2.8, 0.88])
	s.bottom = curve([2.8, 0.4, 2.5, 0.3, -2.5, 0.32, -2.8, 0.44])
	s.crown = 0.03
	s.shoulder = 0.06
	s.glass_z = Vector4(1.42, 0.7, -1.3, -2.02)
	s.roof_y = 1.58
	s.glass_half_base = 0.93
	s.glass_half_top = 0.75
	s.windshield_bulge = 0.05
	# Thick plates: small windows, wide posts.
	s.posts = [Vector3(0.0, 0.085, 0), Vector3(0.36, 0.46, 0), Vector3(0.72, 1.0, 0)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [1.2, 0.05, -1.1])
	VehicleLoft.handles(kit, s, [0.22, -0.9], 0.94, true)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2, -1.3])
	_people(kit, spec)
	_wheels(kit, spec, 0)
	_box_lamps(kit, 2.8, 0.74, 0.62, 0.3, 0.17)
	_grille(kit, 2.815, 0.76, 0.66, 0.32, 8, true)
	_tail_bar(kit, -2.8, 0.84, 0.62, 0.34, 0.16)
	_bumper(kit, 2.88, 0.5, 2.0, CHROME, 0.22)
	_bumper(kit, -2.88, 0.5, 2.0, CHROME, 0.22)
	_mirrors(kit, s, 1.05, true)
	kit.use(FIXED, Color(0.09, 0.09, 0.095), METAL)
	for side: float in [1.0, -1.0]:
		# Armour plates bolted on the doors.
		for z: Vector2 in [Vector2(1.12, 0.12), Vector2(-0.02, -1.02)]:
			if kit.far:
				continue
			for k: int in 4:
				kit.slab(VehicleLoft.side_point(s, lerpf(z.x - 0.05, z.y + 0.05, float(k % 2)), 0.5 if k < 2 else 0.86, side, 0.01),
						Vector3(0.02, 0.035, 0.035), 0.0)
			VehicleLoft.side_strip(kit, s, Vector2(z.x, 0.68), Vector2(z.y, 0.68), 0.3, side, 4, 0.011)
	# A small crown on the hood: the Baron's own.
	kit.use(FIXED, Color(0.85, 0.65, 0.2), METAL)
	kit.rod(Vector3(0.0, 1.0, 2.6), Vector3(0.0, 1.05, 2.6), 0.035, 0.045, 8)
	for i: int in 5:
		var a: float = TAU * float(i) / 5.0
		kit.rod(Vector3(cos(a) * 0.035, 1.05, 2.6 + sin(a) * 0.035), Vector3(cos(a) * 0.045, 1.1, 2.6 + sin(a) * 0.045), 0.01, 0.002, 4)
	VehicleLoft.plate(kit, Vector3(0.0, 0.5, 3.0), true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.84, -2.822), false)


static func _suv(kit: VehicleKit, spec: VehicleSpec) -> void:
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([2.45, 0.86, 2.36, 0.98, 1.95, 1.06, 1.25, 1.12, 1.0, 1.135, -1.6, 1.16, -2.36, 1.16, -2.45, 1.1])
	s.half = curve([2.45, 0.8, 2.3, 0.9, 1.9, 0.965, 1.2, 0.985, 0.0, 0.99, -1.6, 0.985, -2.3, 0.93, -2.45, 0.86])
	s.bottom = curve([2.45, 0.44, 2.2, 0.32, -2.2, 0.34, -2.45, 0.5])
	s.glass_z = Vector4(1.3, 0.55, -2.0, -2.38)
	s.roof_y = 1.77
	s.glass_half_base = 0.93
	s.glass_half_top = 0.72
	s.posts = [Vector3(0.0, 0.045, 0), Vector3(0.35, 0.375, 2), Vector3(0.63, 0.66, 2), Vector3(0.92, 1.0, 0)]
	var police: bool = spec.id == &"k9_vehicle"
	if police:
		s.second_paint = [Vector2(1.06, -1.1)]
		s.roof_part = P2
		s.posts = [Vector3(0.0, 0.045, 1), Vector3(0.35, 0.375, 2), Vector3(0.63, 0.66, 1), Vector3(0.92, 1.0, 1)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [1.07, 0.0, -1.11])
	VehicleLoft.handles(kit, s, [0.16, -0.92], 0.99, false)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2, -1.1])
	_people(kit, spec)
	_wheels(kit, spec, 1)
	_slim_lamps(kit, s, 0.3, 0.765)
	_grille(kit, 2.46, 0.76, 0.84, 0.26, 4, not police)
	_lower_bumper(kit, s, 2.46, 0.46)
	_upright_tails(kit, s, -2.41, 1.0, Vector2(0.11, 0.34))
	_lower_bumper(kit, s, -2.46, 0.52)
	_mirrors(kit, s, 0.92, police)
	VehicleLoft.plate(kit, Vector3(0.0, 0.52, 2.505), true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.8, -2.465), false)
	kit.use(FIXED, DARK, SATIN)
	for side: float in [1.0, -1.0]:
		if police:
			break
		kit.bar(Vector3(0.62 * side, 1.83, 0.3), Vector3(0.62 * side, 1.83, -1.85), 0.035)
	if police:
		slim_light_bar(kit, 1.84, 0.1)
		_police_decals(kit, s, Vector2(0.56, 0.86), Vector2(-0.54, 0.68), &"k9", 1.0)
		_fleet_numbers(kit, s, Vector2(-1.85, 0.98), Vector3(0.0, 1.808, -1.0), 0)
		# The dog's box: ventilated panels instead of the rear side windows.
		kit.use(FIXED, Color(0.16, 0.165, 0.17), METAL)
		for side: float in [1.0, -1.0]:
			if kit.far:
				break
			for i: int in 7:
				var v: float = 0.22 + float(i) * 0.09
				kit.bar(VehicleLoft.glass_point(s, 0.68, v, side, 0.012), VehicleLoft.glass_point(s, 0.9, v, side, 0.012), 0.02)


static func _jeep(kit: VehicleKit, spec: VehicleSpec) -> void:
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([1.95, 1.0, 1.9, 1.05, 0.9, 1.08, 0.85, 1.1, -1.95, 1.1, -2.0, 1.08])
	s.half = curve([1.95, 0.62, 1.88, 0.66, 0.95, 0.71, 0.8, 0.8, -1.9, 0.8, -2.0, 0.78])
	s.bottom = curve([1.95, 0.62, 1.7, 0.52, -1.9, 0.52, -2.0, 0.56])
	s.crown = 0.02
	s.shoulder = 0.03
	s.tuck = 0.02
	s.arch_radius = spec.wheel_radius + 0.1
	s.track = spec.track
	s.glass_z = Vector4(0.82, 0.62, -1.86, -1.95)
	s.roof_y = 1.82
	s.roof_crown = 0.02
	s.glass_half_base = 0.77
	s.glass_half_top = 0.7
	s.windshield_bulge = 0.02
	s.second_paint = [Vector2(0.62, -0.38)]
	s.roof_part = P2
	s.posts = [Vector3(0.0, 0.05, 0), Vector3(0.38, 0.43, 0), Vector3(0.7, 0.75, 0), Vector3(0.95, 1.0, 0)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [0.62, -0.38])
	VehicleLoft.handles(kit, s, [-0.24], 0.97, true)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2, -1.2])
	_people(kit, spec)
	_wheels(kit, spec, 1)
	# Flat fenders over the wheels.
	kit.use(FIXED, DARK, SATIN)
	for side: float in [1.0, -1.0]:
		for i: int in spec.axle_z.size():
			var z: float = spec.axle_z[i]
			kit.slab(Vector3(0.79 * side, spec.wheel_radius * 2.0 + 0.1, z), Vector3(0.36, 0.05, 0.86), 0.02)
			for k: float in [1.0, -1.0]:
				kit.bar(Vector3(0.79 * side, spec.wheel_radius * 2.0 + 0.1, z + 0.42 * k), Vector3(0.79 * side, 0.62, z + 0.56 * k), 0.05, 0.34)
		kit.bar(Vector3(0.83 * side, 0.5, 0.45), Vector3(0.83 * side, 0.5, -0.72), 0.07, 0.12)
	# Round lamps in a slotted nose, winch bumper, spare wheel.
	kit.use(P)
	kit.slab(Vector3(0.0, 0.84, 1.96), Vector3(1.24, 0.42, 0.05), 0.02)
	kit.use(FIXED, DARK, MATTE)
	for i: int in 7:
		kit.slab(Vector3(lerpf(-0.27, 0.27, float(i) / 6.0), 0.85, 1.99), Vector3(0.045, 0.3, 0.012), 0.0)
	for side: float in [1.0, -1.0]:
		kit.use(CHROME)
		kit.rod(Vector3(0.45 * side, 0.87, 1.97), Vector3(0.45 * side, 0.87, 2.02), 0.115, 0.115, 12)
		kit.use(VehicleKit.Part.HEAD, VehicleKit.WHITE, 0.0 if side > 0.0 else 1.0)
		kit.rod(Vector3(0.45 * side, 0.87, 2.0), Vector3(0.45 * side, 0.87, 2.03), 0.098, 0.088, 12)
		kit.use(VehicleKit.Part.TAIL, VehicleKit.WHITE, 0.0 if side > 0.0 else 1.0)
		kit.slab(Vector3(0.7 * side, 0.78, -2.02), Vector3(0.13, 0.2, 0.05), 0.02)
		kit.use(VehicleKit.Part.TURN, VehicleKit.WHITE, 0.0 if side > 0.0 else 1.0)
		kit.slab(Vector3(0.79 * side, 0.93, 1.98), Vector3(0.12, 0.05, 0.05), 0.01)
	_bumper(kit, 2.16, 0.58, 1.5, FIXED, 0.16)
	_bumper(kit, -2.1, 0.55, 1.5, FIXED, 0.12)
	kit.use(FIXED, Color(0.3, 0.3, 0.32), METAL)
	kit.rod(Vector3(-0.2, 0.7, 2.14), Vector3(0.2, 0.7, 2.14), 0.07, 0.07, 10)
	var spare: Vector3 = Vector3(0.12, 1.02, -2.17)
	kit.use(FIXED, VehicleKit.RUBBER, MATTE)
	kit.rod(spare + Vector3(0, 0, 0.12), spare - Vector3(0, 0, 0.12), 0.38, 0.37, 16)
	kit.use(FIXED, Color(0.6, 0.61, 0.63), METAL)
	kit.rod(spare - Vector3(0, 0, 0.12), spare - Vector3(0, 0, 0.135), 0.2, 0.17, 12)
	_mirrors(kit, s, 0.72, true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.58, 2.255), true)
	VehicleLoft.plate(kit, Vector3(-0.48, 0.74, -2.03), false)
	slim_light_bar(kit, 1.89, 0.2)
	_police_decals(kit, s, Vector2(0.12, 0.84), Vector2(-0.95, 0.86), &"police", 1.0, 0.72)
	_fleet_numbers(kit, s, Vector2(-1.55, 0.98), Vector3(0.0, 1.85, -0.9), 0)


static func _pickup(kit: VehicleKit, spec: VehicleSpec) -> void:
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([2.72, 0.9, 2.62, 1.0, 2.1, 1.07, 1.45, 1.1, 1.2, 1.11, -0.7, 1.12])
	s.half = curve([2.72, 0.83, 2.6, 0.92, 2.1, 0.975, 1.3, 0.985, -0.7, 0.985])
	s.bottom = curve([2.72, 0.46, 2.45, 0.36, -0.7, 0.36])
	s.axles = PackedFloat32Array([spec.axle_z[0]])
	s.glass_z = Vector4(1.4, 0.7, -0.45, -0.66)
	s.roof_y = 1.79
	s.glass_half_base = 0.92
	s.glass_half_top = 0.7
	s.posts = [Vector3(0.0, 0.05, 0), Vector3(0.6, 0.64, 2), Vector3(0.86, 1.0, 0)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [1.15, -0.02, -0.55])
	VehicleLoft.handles(kit, s, [0.14], 0.98, false)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2])
	_people(kit, spec)
	_wheels(kit, spec, 1)
	bed(kit, spec, -0.74, -2.72, 1.12, 0.97, 0.62)
	_slim_lamps(kit, s, 0.26, 0.8, 1.3)
	_grille(kit, 2.73, 0.8, 0.98, 0.3, 4, true)
	_bumper(kit, 2.8, 0.52, 1.88, CHROME, 0.2)
	_bumper(kit, -2.8, 0.52, 1.8, CHROME, 0.16)
	for side: float in [1.0, -1.0]:
		kit.use(VehicleKit.Part.TAIL, VehicleKit.WHITE, 0.0 if side > 0.0 else 1.0)
		kit.slab(Vector3(0.92 * side, 0.92, -2.73), Vector3(0.1, 0.32, 0.05), 0.02)
	_mirrors(kit, s, 1.0, true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.52, 2.915), true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.52, -2.895), false)


static func _small_van(kit: VehicleKit, spec: VehicleSpec) -> void:
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([2.25, 0.86, 2.18, 0.96, 1.85, 1.08, 1.5, 1.15, -2.15, 1.17, -2.25, 1.12])
	s.half = curve([2.25, 0.74, 2.12, 0.85, 1.75, 0.92, 1.0, 0.935, -2.0, 0.93, -2.25, 0.88])
	s.bottom = curve([2.25, 0.4, 2.0, 0.27, -2.05, 0.29, -2.25, 0.42])
	s.glass_z = Vector4(1.72, 0.95, -2.1, -2.22)
	s.roof_y = 1.9
	s.glass_half_base = 0.885
	s.glass_half_top = 0.77
	s.posts = [Vector3(0.0, 0.05, 0), Vector3(0.33, 1.0, 0)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [1.42, 0.32, -0.8])
	VehicleLoft.handles(kit, s, [0.48, -0.68], 0.99, false)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2])
	_people(kit, spec)
	_wheels(kit, spec, 0)
	_slim_lamps(kit, s, 0.26, 0.765, 1.2)
	_grille(kit, 2.26, 0.72, 0.8, 0.14, 3, false)
	_lower_bumper(kit, s, 2.26, 0.46)
	_upright_tails(kit, s, -2.22, 1.0, Vector2(0.1, 0.4))
	_lower_bumper(kit, s, -2.26, 0.46)
	_rear_door_split(kit, -2.255, 0.5, 1.1, 1.72)
	VehicleLoft.bulkhead(kit, s, 0.2)
	_mirrors(kit, s, 1.42, true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.48, 2.305), true)
	VehicleLoft.plate(kit, Vector3(0.3, 0.76, -2.262), false)
	kit.use(VehicleKit.Part.TINT_DECAL, Color(0.1, 0.16, 0.4), 0.0)
	VehicleLoft.side_decal(kit, s, VehicleDecals.uv(&"parcel"), -0.9, 0.78, Vector2(1.5, 0.3))


static func _large_van(kit: VehicleKit, spec: VehicleSpec) -> void:
	var s: VehicleShape = base_shape(spec)
	s.deck = curve([2.85, 0.98, 2.78, 1.08, 2.45, 1.22, 2.05, 1.3, -2.75, 1.32, -2.85, 1.28])
	s.half = curve([2.85, 0.84, 2.7, 0.93, 2.3, 1.0, 1.4, 1.02, -2.6, 1.02, -2.85, 0.98])
	s.bottom = curve([2.85, 0.46, 2.55, 0.34, -2.6, 0.36, -2.85, 0.46])
	s.glass_z = Vector4(2.28, 1.5, -2.72, -2.82)
	s.roof_y = 2.42
	s.roof_crown = 0.05
	s.glass_half_base = 0.98
	s.glass_half_top = 0.86
	s.posts = [Vector3(0.0, 0.04, 0), Vector3(0.26, 1.0, 0)]
	var police: bool = spec.id == &"prisoner_van"
	if police:
		s.second_paint = [Vector2(1.95, 0.8)]
	VehicleLoft.body(kit, s)
	VehicleLoft.glasshouse(kit, s)
	VehicleLoft.seams(kit, s, [1.96, 0.8, -0.5])
	VehicleLoft.handles(kit, s, [0.95, -0.36], 1.14, false)
	VehicleLoft.interior(kit, s, spec.seats, [spec.seats[0].z - 0.2])
	_people(kit, spec)
	_wheels(kit, spec, 0)
	_slim_lamps(kit, s, 0.28, 0.88, 1.2)
	_grille(kit, 2.86, 0.82, 0.86, 0.2, 4, false)
	_lower_bumper(kit, s, 2.86, 0.54)
	_upright_tails(kit, s, -2.82, 1.15, Vector2(0.11, 0.44))
	_lower_bumper(kit, s, -2.86, 0.5)
	_rear_door_split(kit, -2.855, 0.58, 1.3, 2.2)
	VehicleLoft.bulkhead(kit, s, 0.72)
	_mirrors(kit, s, 1.95, true)
	VehicleLoft.plate(kit, Vector3(0.0, 0.54, 2.905), true)
	VehicleLoft.plate(kit, Vector3(0.36, 0.86, -2.862), false)
	if police:
		slim_light_bar(kit, 2.51, 1.0)
		# Two small barred windows per side.
		for side: float in [1.0, -1.0]:
			for u: Vector2 in [Vector2(0.42, 0.54), Vector2(0.66, 0.78)]:
				kit.use(FIXED, Color(0.02, 0.025, 0.03), VehicleKit.Finish.GLOSS)
				var rows: Array[PackedVector3Array] = []
				for i: int in 3:
					var uu: float = lerpf(u.x, u.y, float(i) / 2.0)
					rows.append(PackedVector3Array([VehicleLoft.glass_point(s, uu, 0.42, side, 0.004), VehicleLoft.glass_point(s, uu, 0.72,
							side, 0.004)]))
				kit.grid_facing(rows, Vector3(side, 0.1, 0.0))
				kit.use(FIXED, Color(0.35, 0.36, 0.38), METAL)
				for i: int in 5:
					if kit.far:
						break
					var ub: float = lerpf(u.x + 0.008, u.y - 0.008, float(i) / 4.0)
					kit.bar(VehicleLoft.glass_point(s, ub, 0.42, side, 0.016), VehicleLoft.glass_point(s, ub, 0.72, side, 0.016), 0.02)
		_police_decals(kit, s, Vector2(1.4, 0.98), Vector2(-0.9, 0.98), &"prisoners", 0.0, 2.1, 1.0)
		_fleet_numbers(kit, s, Vector2(-2.35, 1.0), Vector3(0.0, 2.476, -0.8), 0)
	else:
		# Ambulance: white with red bands, a red light bar, texts on the sides and mirrored nose left out.
		_stripe(kit, s, 0.92, Color(0.78, 0.03, 0.03), 2.6, -2.7, 0.22)
		kit.use(VehicleKit.Part.TINT_DECAL, Color(0.75, 0.02, 0.02), 0.0)
		for side: float in [1.0, -1.0]:
			var a: Vector3 = VehicleLoft.glass_point(s, 0.62, 0.45, side, 0.012)
			var b: Vector3 = VehicleLoft.glass_point(s, 0.62, 0.6, side, 0.012)
			kit.decal((a + b) * 0.5, Vector3(0, 0, -side) * 1.2, (b - a).normalized() * 0.15, VehicleDecals.uv(&"ambulance"))
		service_light_bar(kit, 2.53, 1.0, 1.5)
		bar_lamps(kit, [Vector3(0.7, 2.36, -2.84), Vector3(-0.7, 2.36, -2.84)], Vector3(0.2, 0.09, 0.05), [0, 1], [RED, RED])


# --- shared details ---------------------------------------------------------------------------------------------

## Every seat's man, with his hands where they belong (the driver's on the wheel).
static func _people(kit: VehicleKit, spec: VehicleSpec) -> void:
	for i: int in spec.seats.size():
		var head: Vector3 = spec.seats[i]
		var hands: Array[Vector3] = [head + Vector3(0.12, -0.52, 0.22), head + Vector3(-0.12, -0.52, 0.22)]
		if i == 0:
			hands = [head + Vector3(0.15, -0.2, 0.42), head + Vector3(-0.15, -0.2, 0.42)]
		elif spec.prisoner_seats.has(i):
			hands = [head + Vector3(0.08, -0.5, -0.12), head + Vector3(-0.08, -0.5, -0.12)]
		VehicleLoft.person(kit, i, head, hands)


static func _wheels(kit: VehicleKit, spec: VehicleSpec, style: int) -> void:
	for a: int in spec.axle_z.size():
		for side: int in 2:
			var number: int = a * 2 + 1 + side
			var x: float = spec.track * (1.0 if side == 0 else -1.0)
			VehicleLoft.wheel(kit, number, Vector3(x, spec.wheel_radius, spec.axle_z[a]), spec.wheel_radius, spec.wheel_width,
					style, spec.dual_rear and a > 0)


static func lamp(kit: VehicleKit, part: int, center: Vector3, size: Vector3, left: bool, radius: float = 0.02) -> void:
	kit.use(part, VehicleKit.WHITE, 0.0 if left else 1.0)
	kit.slab(center, size, radius)


## Rectangular lamps of an old car: head lamp, small amber indicator, chrome surround.
static func _box_lamps(kit: VehicleKit, z: float, y: float, x: float, w: float, h: float) -> void:
	for side: float in [1.0, -1.0]:
		var cx: float = (x + 0.04) * side
		if not kit.far:
			kit.use(CHROME)
			kit.slab(Vector3(cx, y, z), Vector3(w + 0.04, h + 0.035, 0.03), 0.015)
		lamp(kit, VehicleKit.Part.HEAD, Vector3(cx, y, z + 0.012), Vector3(w, h, 0.03), side > 0.0)
		lamp(kit, VehicleKit.Part.TURN, Vector3((x + w * 0.5 + 0.09) * side, y, z - 0.03), Vector3(0.09, h * 0.8, 0.05), side > 0.0, 0.015)


## Points along the outline of the nose (front) or tail seen from above, from x0 on the flat face round the corner
## to z1 on the side, pushed out by [param lift]. Each: (x, z) for the left side.
static func corner_line(s: VehicleShape, front: bool, x0: float, z1: float, steps: int, lift: float) -> PackedVector2Array:
	var end_z: float = s.nose() if front else s.tail()
	var raw: PackedVector2Array = PackedVector2Array([Vector2(x0, end_z), Vector2(s.half_at(end_z), end_z)])
	for i: int in range(1, 13):
		var z: float = lerpf(end_z, z1, float(i) / 12.0)
		raw.append(Vector2(s.half_at(z), z))
	var total: float = 0.0
	for i: int in range(1, raw.size()):
		total += raw[i].distance_to(raw[i - 1])
	var out: PackedVector2Array = PackedVector2Array()
	for k: int in steps + 1:
		var want: float = total * float(k) / float(steps)
		var p: Vector2 = raw[raw.size() - 1]
		var walked: float = 0.0
		for i: int in range(1, raw.size()):
			var d: float = raw[i].distance_to(raw[i - 1])
			if walked + d >= want or i == raw.size() - 1:
				p = raw[i - 1].lerp(raw[i], clampf((want - walked) / maxf(d, 0.0001), 0.0, 1.0))
				break
			walked += d
		out.append(p)
	var pushed: PackedVector2Array = PackedVector2Array()
	for k: int in out.size():
		var t: Vector2 = (out[mini(k + 1, out.size() - 1)] - out[maxi(k - 1, 0)]).normalized()
		var n: Vector2 = Vector2(-t.y, t.x) if front else Vector2(t.y, -t.x)
		if n.x < -0.01:
			n = -n
		pushed.append(out[k] + n * lift)
	return pushed


## A band that wraps the corner between the heights low and high (left and right side).
static func _corner_band(kit: VehicleKit, s: VehicleShape, front: bool, line: PackedVector2Array, low0: float, low1: float, high0: float,
		high1: float, part: int, color: Color = VehicleKit.WHITE, finish: float = -1.0) -> void:
	for side: float in [1.0, -1.0]:
		var rows: Array[PackedVector3Array] = []
		for i: int in line.size():
			var t: float = float(i) / float(line.size() - 1)
			var cap: float = s.deck_at(line[i].y) - 0.018
			var low: float = lerpf(low0, low1, t)
			var high: float = minf(lerpf(high0, high1, t), cap)
			var bulge: float = 0.008 if front else -0.008
			rows.append(PackedVector3Array([Vector3(line[i].x * side, low, line[i].y), Vector3((line[i].x + 0.003) * side, (low + high) * 0.5,
					line[i].y + bulge), Vector3(line[i].x * side, high, line[i].y)]))
		kit.use(part, color, (0.0 if side > 0.0 else 1.0) if finish < 0.0 else finish)
		kit.grid_facing(rows, Vector3(0.6 * side, 0.0, 1.0 if front else -1.0))


## Slim modern head lamps that wrap round the corner, with an indicator line under them.
static func _slim_lamps(kit: VehicleKit, s: VehicleShape, reach: float, y: float, slim: float = 1.0) -> void:
	var nose_half: float = s.half_at(s.nose())
	var line: PackedVector2Array = corner_line(s, true, nose_half * 0.6, s.nose() - reach, 4 if kit.far else 9, 0.008)
	if not kit.far:
		_corner_band(kit, s, true, corner_line(s, true, nose_half * 0.57, s.nose() - reach - 0.03, 9, 0.004), y - 0.078 * slim, y - 0.03, y + 0.06 * slim,
				y + 0.1 * slim, FIXED, DARK, float(VehicleKit.Finish.GLOSS))
		_corner_band(kit, s, true, line, y - 0.072 * slim, y - 0.022, y - 0.05 * slim, y - 0.006, VehicleKit.Part.TURN)
	_corner_band(kit, s, true, line, y - 0.045 * slim, y, y + 0.05 * slim, y + 0.09 * slim, VehicleKit.Part.HEAD)


static func _grille(kit: VehicleKit, z: float, y: float, w: float, h: float, bars: int, chrome: bool) -> void:
	kit.use(FIXED, Color(0.015, 0.015, 0.017), MATTE)
	kit.slab(Vector3(0.0, y, z - 0.004), Vector3(w, h, 0.03), 0.02)
	if kit.far:
		return
	if chrome:
		kit.use(CHROME)
		kit.slab(Vector3(0.0, y + h * 0.5, z), Vector3(w + 0.04, 0.022, 0.045), 0.0)
		kit.slab(Vector3(0.0, y - h * 0.5, z), Vector3(w + 0.04, 0.018, 0.045), 0.0)
	else:
		kit.use(FIXED, Color(0.07, 0.07, 0.075), SATIN)
	for i: int in bars:
		if chrome and w < 0.7:
			kit.slab(Vector3(lerpf(-w * 0.44, w * 0.44, float(i) / float(maxi(bars - 1, 1))), y, z + 0.006), Vector3(0.018, h * 0.92,
					0.03), 0.0)
		else:
			kit.slab(Vector3(0.0, y + lerpf(-h * 0.36, h * 0.36, float(i) / float(maxi(bars - 1, 1))), z + 0.006), Vector3(w * 0.97, 0.014,
					0.03), 0.0)


static func _bumper(kit: VehicleKit, z: float, y: float, w: float, part: int, h: float) -> void:
	kit.use(part, Color(0.045, 0.045, 0.05), SATIN)
	kit.slab(Vector3(0.0, y, z), Vector3(w, h, 0.15), 0.05)
	for side: float in [1.0, -1.0]:
		var back: float = -signf(z)
		kit.slab(Vector3((w * 0.5 - 0.03) * side, y, z + back * 0.2), Vector3(0.07, h * 0.9, 0.4), 0.03)
	if not kit.far:
		kit.use(FIXED, VehicleKit.RUBBER, MATTE)
		kit.slab(Vector3(0.0, y, z + signf(z) * 0.07), Vector3(w * 0.98, h * 0.3, 0.03), 0.0)


## Dark lower mouth of a modern painted bumper, with a splitter.
static func _lower_bumper(kit: VehicleKit, s: VehicleShape, z: float, y: float) -> void:
	kit.use(FIXED, Color(0.035, 0.035, 0.038), MATTE)
	var front: float = signf(z)
	var w: float = s.half_at(z) * 2.0
	kit.slab(Vector3(0.0, y, z - front * 0.005), Vector3(w * 0.86, 0.12, 0.05), 0.02)
	kit.slab(Vector3(0.0, y - 0.09, z - front * 0.05), Vector3(w * 1.02, 0.045, 0.14), 0.02)
	if front > 0.0 and not kit.far:
		for side: float in [1.0, -1.0]:
			kit.use(VehicleKit.Part.HEAD, Color(0.6, 0.6, 0.6), 0.0 if side > 0.0 else 1.0)
			kit.slab(Vector3(w * 0.38 * side, y, z + 0.02), Vector3(0.12, 0.045, 0.02), 0.01)


## Wide rear lamps of an old car, with white reverse lamps in the middle.
static func _tail_bar(kit: VehicleKit, z: float, y: float, x: float, w: float, h: float) -> void:
	for side: float in [1.0, -1.0]:
		if not kit.far:
			kit.use(CHROME)
			kit.slab(Vector3(x * side, y, z), Vector3(w + 0.03, h + 0.03, 0.03), 0.015)
		lamp(kit, VehicleKit.Part.TAIL, Vector3(x * side, y, z - 0.012), Vector3(w, h, 0.03), side > 0.0)
		lamp(kit, VehicleKit.Part.REVERSE, Vector3((x - w * 0.5 - 0.09) * side, y, z - 0.008), Vector3(0.11, h * 0.6, 0.03), side > 0.0, 0.01)


## Modern tail lamps wrapped round the rear corner, with an indicator strip and a reverse lamp.
static func _tail_wrap(kit: VehicleKit, s: VehicleShape, reach: float, y: float) -> void:
	var tail_half: float = s.half_at(s.tail())
	var line: PackedVector2Array = corner_line(s, false, tail_half * 0.5, s.tail() + reach, 4 if kit.far else 9, 0.008)
	if not kit.far:
		_corner_band(kit, s, false, corner_line(s, false, tail_half * 0.47, s.tail() + reach + 0.03, 9, 0.004), y - 0.105, y - 0.04, y + 0.075, y + 0.085,
				FIXED, DARK, float(VehicleKit.Finish.GLOSS))
		_corner_band(kit, s, false, line, y - 0.095, y - 0.036, y - 0.055, y - 0.008, VehicleKit.Part.TURN)
		for side: float in [1.0, -1.0]:
			lamp(kit, VehicleKit.Part.REVERSE, Vector3(tail_half * 0.36 * side, y, s.tail() - 0.006), Vector3(0.12, 0.05, 0.02), side > 0.0, 0.0)
	_corner_band(kit, s, false, line, y - 0.05, y, y + 0.065, y + 0.075, VehicleKit.Part.TAIL)


static func _upright_tails(kit: VehicleKit, s: VehicleShape, z: float, y: float, size: Vector2) -> void:
	for side: float in [1.0, -1.0]:
		var x: float = s.half_at(z) * 0.985
		lamp(kit, VehicleKit.Part.TAIL, Vector3((x - size.x * 0.3) * side, y, z), Vector3(size.x, size.y, 0.12), side > 0.0, 0.03)
		if not kit.far:
			lamp(kit, VehicleKit.Part.TURN, Vector3((x - size.x * 0.3) * side, y - size.y * 0.5 - 0.04, z), Vector3(size.x, 0.06, 0.12), side
					> 0.0, 0.02)
			lamp(kit, VehicleKit.Part.REVERSE, Vector3((x - size.x * 0.3) * side, y - size.y * 0.5 - 0.1, z), Vector3(size.x, 0.05, 0.12), side
					> 0.0, 0.02)


static func _side_trim(kit: VehicleKit, s: VehicleShape, y: float) -> void:
	if kit.far:
		return
	for side: float in [1.0, -1.0]:
		kit.use(FIXED, DARK, SATIN)
		VehicleLoft.side_strip(kit, s, Vector2(0.96, y - 0.12), Vector2(-0.96, y - 0.12), 0.045, side, 8, 0.009)


static func _mirrors(kit: VehicleKit, s: VehicleShape, z: float, dark: bool) -> void:
	for side: float in [1.0, -1.0]:
		var x: float = s.half_at(z) * 0.97
		var y: float = s.deck_at(z) + 0.09
		kit.use(FIXED if dark else P, DARK if dark else VehicleKit.WHITE, SATIN if dark else 0)
		kit.slab(Vector3((x + 0.1) * side, y, z), Vector3(0.19, 0.125, 0.09), 0.04)
		if kit.far:
			continue
		kit.use(FIXED, DARK, MATTE)
		kit.bar(Vector3((x - 0.03) * side, y - 0.05, z), Vector3((x + 0.05) * side, y - 0.02, z), 0.04)
		kit.use(CHROME)
		kit.slab(Vector3((x + 0.1) * side, y, z - 0.044), Vector3(0.15, 0.095, 0.008), 0.0)


static func _exhaust(kit: VehicleKit, z: float, x: float) -> void:
	if kit.far:
		return
	kit.use(FIXED, Color(0.3, 0.3, 0.31), METAL)
	kit.rod(Vector3(-x, 0.27, z + 0.25), Vector3(-x, 0.27, z - 0.04), 0.03, 0.03, 8)


static func _antenna(kit: VehicleKit, base: Vector3, height: float) -> void:
	if kit.far:
		return
	kit.use(FIXED, DARK, SATIN)
	kit.rod(base, base + Vector3(0.0, height, -height * 0.12), 0.007, 0.004, 4)


static func _stripe(kit: VehicleKit, s: VehicleShape, y: float, color: Color, z0: float, z1: float, width: float = 0.05) -> void:
	kit.use(FIXED, color, SATIN)
	for side: float in [1.0, -1.0]:
		var cuts: Array[float] = [z0]
		for a: float in s.axles:
			if y - width * 0.5 < s.wheel_radius + s.arch_radius:
				var reach: float = s.arch_radius + 0.03
				cuts.append(a + reach)
				cuts.append(a - reach)
		cuts.append(z1)
		for i: int in range(0, cuts.size() - 1, 2):
			if cuts[i] - cuts[i + 1] > 0.05:
				VehicleLoft.side_strip(kit, s, Vector2(cuts[i], y), Vector2(cuts[i + 1], y), width, side, 4 if kit.far else 10, 0.005)


## Badge on the front doors and the text along the side. [param under] = 0 over paint A, 1 over paint B.
static func _police_decals(kit: VehicleKit, s: VehicleShape, badge_zy: Vector2, text_zy: Vector2, text: StringName, under: float,
		text_width: float = 0.9, badge_under: float = -1.0) -> void:
	kit.use(VehicleKit.Part.DECAL, VehicleKit.WHITE, under if badge_under < 0.0 else badge_under)
	VehicleLoft.side_decal(kit, s, VehicleDecals.uv(&"badge"), badge_zy.x, badge_zy.y, Vector2(0.36, 0.36))
	kit.use(VehicleKit.Part.TINT_DECAL, NAVY_TEXT if under > 0.5 else Color(0.9, 0.92, 0.95), under)
	VehicleLoft.side_decal(kit, s, VehicleDecals.uv(text), text_zy.x, text_zy.y, Vector2(text_width, text_width / VehicleDecals.aspect(
			text)))


## The car's own number on the rear fender and big on the roof (seen from the helicopter).
static func _fleet_numbers(kit: VehicleKit, s: VehicleShape, side_zy: Vector2, roof: Vector3, under: int) -> void:
	kit.use(VehicleKit.Part.NUMBER, Color(0.92, 0.93, 0.95), float(under))
	VehicleLoft.side_decal(kit, s, Rect2(0, 0, 1, 1), side_zy.x, side_zy.y, Vector2(0.27, 0.18))
	kit.use(VehicleKit.Part.NUMBER, Color(0.03, 0.03, 0.04), 1.0 if s.roof_part == P2 else 0.0)
	kit.decal(roof, Vector3.LEFT * 0.42, Vector3.BACK * 0.28, Rect2(0, 0, 1, 1))


static func _badge_flat(kit: VehicleKit, center: Vector3, size: float, front: bool) -> void:
	kit.use(VehicleKit.Part.DECAL, VehicleKit.WHITE, 0.0)
	kit.decal(center, (Vector3.RIGHT if front else Vector3.LEFT) * size * 0.5, Vector3.UP * size * 0.5, VehicleDecals.uv(&"badge"))


static func _roof_sign(kit: VehicleKit, y: float, z: float, text: StringName, color: Color, lit: bool) -> void:
	kit.use(VehicleKit.Part.HEAD if lit else FIXED, color, 5.0 if lit else float(SATIN))
	kit.slab(Vector3(0.0, y, z), Vector3(0.62, 0.17, 0.2), 0.04)
	if kit.far:
		return
	kit.use(FIXED, color, SATIN)
	for front: float in [1.0, -1.0]:
		kit.slab(Vector3(0.0, y, z + 0.101 * front), Vector3(0.56, 0.12, 0.006), 0.0)
		kit.use(VehicleKit.Part.TINT_DECAL, Color(0.06, 0.05, 0.02), 0.0)
		kit.decal(Vector3(0.0, y, z + 0.106 * front), Vector3.RIGHT * front * 0.5, Vector3.UP * 0.0625, VehicleDecals.uv(text))
		kit.use(FIXED, color, SATIN)


static func _rear_door_split(kit: VehicleKit, z: float, y0: float, y_belt: float, y1: float) -> void:
	if kit.far:
		return
	kit.use(FIXED, Color(0.012, 0.012, 0.014), MATTE)
	kit.slab(Vector3(0.0, (y0 + y_belt) * 0.5, z), Vector3(0.012, y_belt - y0, 0.012), 0.0)
	kit.use(FIXED, DARK, SATIN)
	kit.slab(Vector3(0.06, y_belt - 0.18, z - 0.012), Vector3(0.05, 0.16, 0.03), 0.01)
	kit.slab(Vector3(0.0, (y_belt + y1) * 0.5, z + 0.03), Vector3(0.05, y1 - y_belt, 0.02), 0.0)


## The open bed of a pickup: outer walls, rails, floor, wheel boxes and tailgate.
static func bed(kit: VehicleKit, spec: VehicleSpec, z0: float, z1: float, top: float, half: float, floor_y: float) -> void:
	var rear: float = spec.axle_z[spec.axle_z.size() - 1]
	var r: float = spec.wheel_radius + 0.07
	for side: float in [1.0, -1.0]:
		var rows: Array[PackedVector3Array] = []
		var zs: Array[float] = [z0, rear + r + 0.01]
		var steps: int = 5 if kit.far else 10
		for i: int in steps + 1:
			zs.append(rear + r * cos(PI * float(i) / float(steps)))
		zs.append(rear - r - 0.01)
		zs.append(z1)
		for z: float in zs:
			var low: float = 0.38
			var d: float = absf(z - rear)
			if d <= r:
				low = maxf(low, spec.wheel_radius + sqrt(maxf(r * r - d * d, 0.0)))
			rows.append(PackedVector3Array([Vector3(half * 0.96 * side, low, z), Vector3(half * side, maxf(0.62, low), z), Vector3(half
					* 1.01 * side, maxf(0.84, low), z), Vector3(half * 0.99 * side, top - 0.05, z), Vector3(half * 0.97 * side, top, z), Vector3(
					(half - 0.09) * side, top, z), Vector3((half - 0.09) * side, floor_y, z)]))
		kit.use(P)
		kit.grid_surface(rows, Vector3(half * 0.95 * side, (top + floor_y) * 0.5, (z0 + z1) * 0.5))
		kit.use(FIXED, DARK, MATTE)
		kit.slab(Vector3((half - 0.2) * side, floor_y + 0.12, rear), Vector3(0.24, 0.26, 0.86), 0.03)
		kit.slab(Vector3((half - 0.24) * side, 0.62, rear), Vector3(0.02, 0.5, 0.84), 0.0)
	kit.use(FIXED, Color(0.05, 0.05, 0.053), MATTE)
	kit.slab(Vector3(0.0, floor_y, (z0 + z1) * 0.5), Vector3(half * 1.84, 0.05, z0 - z1), 0.0)
	kit.use(P)
	kit.slab(Vector3(0.0, (top + floor_y) * 0.5, z0 - 0.02), Vector3(half * 1.9, top - floor_y, 0.04), 0.0)
	kit.slab(Vector3(0.0, (top + 0.5) * 0.5, z1 + 0.03), Vector3(half * 1.86, top - 0.5, 0.07), 0.02)
	kit.use(FIXED, Color(0.02, 0.02, 0.022), MATTE)
	kit.slab(Vector3(0.0, 0.42, (z0 + z1) * 0.5), Vector3(half * 1.4, 0.1, z0 - z1), 0.0)


static func _race_dress(kit: VehicleKit, s: VehicleShape, _spec: VehicleSpec) -> void:
	# Rear wing on two struts, front splitter, big numbers on the doors.
	var deck: float = s.deck_at(s.tail() + 0.3)
	kit.use(FIXED, DARK, SATIN)
	kit.slab(Vector3(0.0, deck + 0.27, s.tail() + 0.18), Vector3(1.5, 0.03, 0.3), 0.012, Basis(Vector3.RIGHT, 0.12))
	for side: float in [1.0, -1.0]:
		kit.slab(Vector3(0.76 * side, deck + 0.27, s.tail() + 0.18), Vector3(0.02, 0.16, 0.34), 0.0)
		kit.bar(Vector3(0.5 * side, deck, s.tail() + 0.24), Vector3(0.5 * side, deck + 0.26, s.tail() + 0.2), 0.03, 0.05)
	kit.slab(Vector3(0.0, s.bottom_at(s.nose()) - 0.05, s.nose() - 0.02), Vector3(1.66, 0.025, 0.32), 0.0)
	kit.use(VehicleKit.Part.NUMBER, Color(0.95, 0.95, 0.96), 0.0)
	VehicleLoft.side_decal(kit, s, Rect2(0, 0, 1, 1), 0.18, 0.62, Vector2(0.62, 0.36))
	kit.use(VehicleKit.Part.NUMBER, Color(0.95, 0.95, 0.96), 0.0)
	kit.decal(Vector3(0.0, s.roof_y + s.roof_crown + 0.006, (s.glass_z.y + s.glass_z.z) * 0.5), Vector3.LEFT * 0.4, Vector3.BACK * 0.26, Rect2(
			0, 0, 1, 1))


# --- police fittings ----------------------------------------------------------------------------------------------

## Lamps of a light bar: positions, size, which level (0 red a, 1 red b, 2 blue a, 3 blue b) and colour.
static func bar_lamps(kit: VehicleKit, at: Array[Vector3], size: Vector3, levels: Array[int], colors: Array[Color] = []) -> void:
	for i: int in at.size():
		var color: Color = colors[i] if i < colors.size() else (RED if levels[i] < 2 else BLUE)
		kit.use(VehicleKit.Part.BAR, color, float(levels[i]))
		kit.slab(at[i], size, 0.02)


## The old box-shaped bar: six modules on a black base (red on the driver's side).
static func old_light_bar(kit: VehicleKit, y: float, z: float) -> void:
	kit.use(FIXED, DARK, SATIN)
	kit.slab(Vector3(0.0, y, z), Vector3(1.38, 0.06, 0.3), 0.02)
	if not kit.far:
		for side: float in [1.0, -1.0]:
			kit.slab(Vector3(0.56 * side, y - 0.045, z), Vector3(0.06, 0.06, 0.24), 0.0)
			kit.use(CHROME)
			kit.slab(Vector3(0.685 * side, y + 0.075, z), Vector3(0.04, 0.11, 0.28), 0.015)
			kit.use(FIXED, DARK, SATIN)
	var xs: Array[float] = [0.56, 0.34, 0.12, -0.12, -0.34, -0.56]
	var levels: Array[int] = [0, 1, 0, 2, 3, 2]
	for i: int in 6:
		bar_lamps(kit, [Vector3(xs[i], y + 0.08, z)], Vector3(0.2, 0.1, 0.26), [levels[i]])


## The slim modern bar.
static func slim_light_bar(kit: VehicleKit, y: float, z: float, half: float = 0.6) -> void:
	kit.use(FIXED, DARK, SATIN)
	kit.slab(Vector3(0.0, y - 0.01, z), Vector3(half * 2.0 + 0.04, 0.035, 0.24), 0.012)
	for side: float in [1.0, -1.0]:
		if not kit.far:
			kit.slab(Vector3(half * 0.86 * side, y - 0.045, z), Vector3(0.05, 0.05, 0.16), 0.0)
	var count: int = 4
	for i: int in count:
		var x: float = lerpf(half * 0.87, half * 0.17, float(i) / float(count - 1))
		bar_lamps(kit, [Vector3(x, y + 0.028, z), Vector3(-x, y + 0.028, z)], Vector3(half * 0.215, 0.05, 0.2), [i % 2, 2 + i % 2])
	if not kit.far:
		kit.use(VehicleKit.Part.FIXED, Color(0.85, 0.86, 0.88), VehicleKit.Finish.GLOSS)
		kit.slab(Vector3(0.0, y + 0.028, z), Vector3(0.09, 0.048, 0.2), 0.01)


## Red bar of ambulances and fire engines.
static func service_light_bar(kit: VehicleKit, y: float, z: float, width: float) -> void:
	kit.use(FIXED, Color(0.85, 0.86, 0.87), SATIN)
	kit.slab(Vector3(0.0, y - 0.02, z), Vector3(width, 0.05, 0.26), 0.015)
	for i: int in 6:
		var x: float = lerpf(-width * 0.42, width * 0.42, float(i) / 5.0)
		bar_lamps(kit, [Vector3(x, y + 0.045, z)], Vector3(width * 0.15, 0.09, 0.22), [[0, 1, 2, 3, 0, 1][i]], [RED if i % 2 == 0 else Color(1.0,
				0.92, 0.85)])


## Black push bar in front of the grille.
static func push_bar(kit: VehicleKit, z: float, y: float, h: float) -> void:
	kit.use(FIXED, Color(0.04, 0.04, 0.043), SATIN)
	for side: float in [1.0, -1.0]:
		kit.slab(Vector3(0.34 * side, y, z), Vector3(0.07, h, 0.07), 0.02)
		kit.slab(Vector3(0.34 * side, y - h * 0.32, z - 0.09), Vector3(0.05, 0.05, 0.2), 0.0)
	kit.slab(Vector3(0.0, y - 0.1, z + 0.02), Vector3(0.92, 0.07, 0.07), 0.02)
	kit.slab(Vector3(0.0, y + h * 0.42, z + 0.01), Vector3(0.82, 0.055, 0.055), 0.02)


static func spotlight(kit: VehicleKit, at: Vector3) -> void:
	if kit.far:
		return
	kit.use(CHROME)
	kit.rod(at + Vector3(0.0, 0.0, -0.09), at + Vector3(0.0, 0.0, 0.07), 0.05, 0.075, 10)
	kit.use(VehicleKit.Part.FIXED, Color(0.8, 0.82, 0.84), VehicleKit.Finish.GLOSS)
	kit.rod(at + Vector3(0.0, 0.0, 0.07), at + Vector3(0.0, 0.0, 0.078), 0.066, 0.06, 10)


## An accessory fitted in Buddy's garage as its own small mesh: &"push_bar" or &"side_spotlight".
static func build_accessory(spec: VehicleSpec, accessory: StringName) -> ArrayMesh:
	var kit: VehicleKit = VehicleKit.new()
	kit.body_half = Vector3(spec.width, spec.height, spec.length) * 0.5
	kit.body_center = Vector3(0.0, spec.height * 0.5, 0.0)
	match accessory:
		&"push_bar":
			var y: float = clampf(spec.wheel_radius + 0.24, 0.55, 0.95)
			push_bar(kit, spec.length * 0.5 + 0.12, y, 0.55)
		_:
			var seat: Vector3 = spec.seats[0]
			spotlight(kit, Vector3(spec.width * 0.5 + 0.05, seat.y - 0.06, seat.z + 0.75))
	return kit.build_mesh()

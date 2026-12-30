class_name BoatBuilder
extends RefCounted
## What each kind of boat looks like: hull (BoatHull) plus cabin, engines, rails, seats and gear, merged into one
## mesh per kind (cached, one draw call per material) and the few animated parts (light bar, lamps). Real models may
## replace it later: everything a Boat needs is in the Dictionary [method build] returns.

const TEXT_POLICE_KEY: String = "BOAT_TEXT_POLICE"
const TEXT_YACHT_KEY: String = "BOAT_TEXT_YACHT"
const LAMP_IDS: Array[StringName] = [&"bar_red_a", &"bar_red_b", &"bar_blue_a", &"bar_blue_b"]


## Open cockpit of a kind: from / to as shares of the length (0 = stern, 1 = bow).
static func cockpit(kind: StringName) -> Vector2:
	match kind:
		BoatCatalog.POLICE:
			return Vector2(0.0, 0.76)
		BoatCatalog.HARBOR_POLICE:
			return Vector2(0.0, 0.74)
		BoatCatalog.SMUGGLER:
			return Vector2(0.0, 0.5)
		BoatCatalog.ESCORT:
			return Vector2(0.0, 0.82)
		BoatCatalog.FISHING:
			return Vector2(0.0, 0.84)
		BoatCatalog.TOUR:
			return Vector2(0.0, 0.87)
		BoatCatalog.DINGHY:
			return Vector2(0.0, 0.9)
		BoatCatalog.BARGE:
			return Vector2(0.0, 0.0)
		BoatCatalog.YACHT:
			return Vector2(0.0, 0.97)
	return Vector2(0.0, 0.75)


## Builds the visuals of [param spec] under [param parent]. Returns {body: MeshInstance3D, lamps:
## Dictionary[StringName, StandardMaterial3D] (light bar), labels: Array[Label3D], windows: MeshInstance3D or null}.
static func build(parent: Node3D, spec: BoatSpec) -> Dictionary:
	var out: Dictionary = {"lamps": {} as Dictionary[StringName, StandardMaterial3D], "labels": [] as Array[Label3D]}
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "HullMesh"
	body.mesh = get_mesh(spec)
	parent.add_child(body)
	out["body"] = body
	if spec.has_siren:
		var bar: Dictionary = _light_bar(parent, spec)
		out["lamps"] = bar["materials"]
	var labels: Array[Label3D] = out["labels"]
	match spec.id:
		BoatCatalog.POLICE, BoatCatalog.HARBOR_POLICE:
			var z: float = -0.12 * spec.length_m
			var y: float = spec.freeboard_m * 0.46
			for side: float in [1.0, -1.0]:
				labels.append(_side_label(parent, spec, TEXT_POLICE_KEY, side, z, y, 0.42 if spec.id == BoatCatalog.POLICE else 0.34,
						Color(0.92, 0.94, 0.97) if spec.id == BoatCatalog.POLICE else Color(0.06, 0.13, 0.35)))
				_badge(parent, spec, side, 0.12 * spec.length_m, y + 0.06)
		BoatCatalog.YACHT:
			for side: float in [1.0, -1.0]:
				labels.append(_side_label(parent, spec, TEXT_YACHT_KEY, side, -2.2, spec.freeboard_m * 0.5, 0.62, Color(0.82, 0.8, 0.72)))
	return out


## The merged mesh of [param spec] (cached).
static func get_mesh(spec: BoatSpec) -> ArrayMesh:
	var key: StringName = StringName("boat_mesh_%s" % spec.id)
	var cached: Variant = VehicleCache.get_value(key)
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var open: Vector2 = cockpit(spec.id)
	BoatHull.add_hull(kit, spec, open.x, open.y)
	match spec.id:
		BoatCatalog.POLICE:
			_police(kit, spec)
		BoatCatalog.HARBOR_POLICE:
			_harbor(kit, spec)
		BoatCatalog.SMUGGLER:
			_smuggler(kit, spec)
		BoatCatalog.ESCORT:
			_escort(kit, spec)
		BoatCatalog.FISHING:
			_fishing(kit, spec)
		BoatCatalog.TOUR:
			_tour(kit, spec)
		BoatCatalog.DINGHY:
			_dinghy(kit, spec)
		BoatCatalog.BARGE:
			_barge(kit, spec)
		BoatCatalog.YACHT:
			_yacht(kit, spec)
	_nav_lamps(kit, spec)
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(key, mesh)
	return mesh


## Collision of cabins and big fittings (the hull is BoatHull's).
static func add_collision(body: CollisionObject3D, spec: BoatSpec) -> void:
	var open: Vector2 = cockpit(spec.id)
	BoatHull.add_collision(body, spec, open.x, open.y)
	match spec.id:
		BoatCatalog.POLICE:
			_cabin_collision(body, -1.05, 1.7, 1.05, spec.deck_y, 2.42, 0.95)
		BoatCatalog.HARBOR_POLICE:
			_cabin_collision(body, -0.55, 1.55, 0.92, spec.deck_y, 2.2, 0.9)
		BoatCatalog.FISHING:
			_cabin_collision(body, 0.1, 2.5, 1.2, spec.deck_y, 2.75, 1.0)
		BoatCatalog.TOUR:
			# Roof on posts; the wheelhouse in front.
			BoatHull.add_box(body, Vector3(0.0, 2.72, -0.9), Vector3(4.0, 0.14, 11.4), "Roof")
			BoatHull.add_box(body, Vector3(0.0, 1.2, 6.05), Vector3(2.6, 1.5, 0.12), "Wheelhouse")
		BoatCatalog.BARGE:
			BoatHull.add_box(body, Vector3(0.0, 1.9, -13.6), Vector3(5.4, 2.1, 5.0), "House")
			BoatHull.add_box(body, Vector3(0.0, 4.0, -13.9), Vector3(3.2, 2.1, 2.8), "Bridge")
			for z: float in [-7.0, 0.5, 8.0]:
				BoatHull.add_box(body, Vector3(0.0, 1.55, z), Vector3(6.8, 1.3, 6.2), "Hatch")
		BoatCatalog.YACHT:
			_yacht_collision(body, spec)


# --------------------------------------------------------------------------------------------------- parts
static func _xf(p: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, p)


## A cabin with raked windscreen, glazed band on clear glass, pillars, roof slab and an open back.
static func _cabin(kit: SpecialMeshKit, z0: float, z1: float, half: float, floor_y: float, sill_y: float, top_y: float,
		rake: float, wall: StringName, roof: StringName, open_back: bool = true) -> void:
	var th: float = 0.07
	var half_top: float = half - 0.1
	# Lower walls (sides, front) with a small tumblehome in the glass band.
	for side: float in [1.0, -1.0]:
		kit.add_box(wall, Vector3(th, sill_y - floor_y, z1 - z0), _xf(Vector3(side * (half - th * 0.5), (floor_y + sill_y) * 0.5, (z0 + z1) * 0.5)))
		# Side glass and pillars.
		var a: Vector3 = Vector3(side * (half - 0.03), sill_y, z0 + 0.1)
		var b: Vector3 = Vector3(side * (half - 0.03), sill_y, z1 - 0.08)
		var c: Vector3 = Vector3(side * (half_top - 0.03), top_y - 0.1, z1 - rake)
		var d: Vector3 = Vector3(side * (half_top - 0.03), top_y - 0.1, z0 + 0.1)
		kit.add_panel(&"glass_clear", a, b, c, d, Vector3(side, 0.15, 0.0))
		for pillar: Array in [[a, d], [a.lerp(b, 0.52), d.lerp(c, 0.52)], [b, c]]:
			kit.add_tube(wall, PackedVector3Array([pillar[0], pillar[1]]), 0.045, 5)
	kit.add_box(wall, Vector3(half * 2.0, sill_y - floor_y, th), _xf(Vector3(0.0, (floor_y + sill_y) * 0.5, z1 - th * 0.5)))
	kit.add_panel(&"glass_clear", Vector3(half, sill_y, z1), Vector3(-half, sill_y, z1), Vector3(-half_top, top_y - 0.1, z1 - rake),
			Vector3(half_top, top_y - 0.1, z1 - rake), Vector3(0.0, 0.3, 1.0))
	for x: float in [0.0]:
		kit.add_tube(wall, PackedVector3Array([Vector3(x, sill_y, z1), Vector3(x, top_y - 0.1, z1 - rake)]), 0.035, 5)
	# Dashboard behind the windscreen.
	kit.add_box(&"rubber_black", Vector3(half * 1.9, 0.08, 0.42), _xf(Vector3(0.0, sill_y - 0.02, z1 - 0.3)))
	# Roof slab with a visor over the windscreen.
	var r0: float = z0 - 0.12
	var r1: float = z1 - rake + 0.28
	kit.add_box(roof, Vector3(half_top * 2.0 + 0.16, 0.09, r1 - r0), _xf(Vector3(0.0, top_y - 0.05, (r0 + r1) * 0.5)))
	kit.add_box(roof, Vector3(half_top * 2.0 - 0.1, 0.05, r1 - r0 - 0.25), _xf(Vector3(0.0, top_y + 0.02, (r0 + r1) * 0.5)))
	kit.add_box(&"lamp_warm", Vector3(0.5, 0.02, 0.12), _xf(Vector3(0.0, top_y - 0.105, (r0 + r1) * 0.5)))
	if not open_back:
		kit.add_box(wall, Vector3(half * 2.0, sill_y - floor_y, th), _xf(Vector3(0.0, (floor_y + sill_y) * 0.5, z0 + th * 0.5)))
	else:
		for side: float in [1.0, -1.0]:
			kit.add_box(wall, Vector3(half * 0.42, top_y - floor_y - 0.1, th), _xf(Vector3(side * half * 0.78, (floor_y + top_y) * 0.5, z0 + th * 0.5)))


static func _cabin_collision(body: CollisionObject3D, z0: float, z1: float, half: float, floor_y: float, top_y: float, sill: float) -> void:
	for side: float in [1.0, -1.0]:
		BoatHull.add_box(body, Vector3(side * (half - 0.04), (floor_y + top_y) * 0.5, (z0 + z1) * 0.5), Vector3(0.1, top_y - floor_y, z1 - z0), "CabinSide")
		BoatHull.add_box(body, Vector3(side * half * 0.78, (floor_y + top_y) * 0.5, z0), Vector3(half * 0.42, top_y - floor_y, 0.1), "CabinBack")
	BoatHull.add_box(body, Vector3(0.0, floor_y + sill * 0.5, z1), Vector3(half * 2.0, sill, 0.1), "CabinFront")
	BoatHull.add_box(body, Vector3(0.0, top_y - 0.04, (z0 + z1) * 0.5), Vector3(half * 2.0, 0.12, z1 - z0 + 0.3), "CabinRoof")


static func _helm_console(kit: SpecialMeshKit, at: Vector3, height: float) -> void:
	kit.add_box(&"cabin_white", Vector3(0.62, height, 0.34), _xf(at + Vector3(0.0, height * 0.5, 0.0)))
	kit.add_box(&"rubber_black", Vector3(0.6, 0.05, 0.36), Transform3D(Basis(Vector3.RIGHT, 0.5), at + Vector3(0.0, height + 0.06, 0.0)))
	kit.add_box(&"screen", Vector3(0.24, 0.17, 0.02), Transform3D(Basis(Vector3.RIGHT, 0.35), at + Vector3(0.14, height + 0.2, 0.06)))
	# Wheel (a ring of short tubes) and throttle lever.
	var ring: PackedVector3Array = PackedVector3Array()
	var wheel_at: Vector3 = at + Vector3(-0.06, height + 0.02, -0.26)
	for i: int in 13:
		var a: float = TAU * float(i) / 12.0
		ring.append(wheel_at + Basis(Vector3.RIGHT, -0.6) * Vector3(cos(a) * 0.19, sin(a) * 0.19, 0.0))
	kit.add_tube(&"steel_dark", ring, 0.016, 5)
	kit.add_tube(&"chrome", PackedVector3Array([wheel_at, wheel_at + Vector3(0.0, -0.1, 0.24)]), 0.02, 5)
	kit.add_tube(&"chrome", PackedVector3Array([at + Vector3(-0.26, height + 0.04, -0.1), at + Vector3(-0.26, height + 0.2, -0.05)]), 0.014, 5)


static func _seat(kit: SpecialMeshKit, at: Vector3, width: float, paint: StringName, back: bool = true, face: float = 1.0) -> void:
	kit.add_box(&"steel_dark", Vector3(width * 0.8, 0.36, 0.3), _xf(at + Vector3(0.0, 0.18, 0.0)))
	kit.add_box(paint, Vector3(width, 0.1, 0.46), _xf(at + Vector3(0.0, 0.41, 0.0)))
	if back:
		kit.add_box(paint, Vector3(width, 0.52, 0.09), Transform3D(Basis(Vector3.RIGHT, 0.12 * -face), at + Vector3(0.0, 0.72, -0.23 * face)))


static func _outboard(kit: SpecialMeshKit, at: Vector3, scale: float, cowl: StringName, band: StringName) -> void:
	# Cowling (rounded loft), mid section, leg with cavitation plate, propeller hub.
	var rings: Array[PackedVector3Array] = []
	for row: Array in [[0.0, 0.17, 0.25], [0.06, 0.21, 0.3], [0.32, 0.22, 0.31], [0.5, 0.19, 0.27], [0.58, 0.1, 0.16]]:
		var ring: PackedVector3Array = PackedVector3Array()
		for i: int in 12:
			var a: float = TAU * float(i) / 12.0
			ring.append(at + Vector3(signf(cos(a)) * pow(absf(cos(a)), 0.7) * float(row[1]) * scale, (0.12 + float(row[0])) * scale,
					signf(sin(a)) * pow(absf(sin(a)), 0.7) * float(row[2]) * scale - 0.1 * scale))
		rings.append(ring)
	kit.add_loft(cowl, rings, true, true, true)
	kit.add_box(band, Vector3(0.45, 0.05, 0.5) * scale, _xf(at + Vector3(0.0, 0.26, -0.1) * scale))
	kit.add_box(&"steel_dark", Vector3(0.24, 0.4, 0.34) * scale, _xf(at + Vector3(0.0, -0.05, -0.08) * scale))
	kit.add_box(&"steel_dark", Vector3(0.09, 0.75, 0.24) * scale, _xf(at + Vector3(0.0, -0.55, -0.08) * scale))
	kit.add_box(&"steel_dark", Vector3(0.3, 0.025, 0.42) * scale, _xf(at + Vector3(0.0, -0.62, -0.12) * scale))
	kit.add_cylinder(&"steel", 0.07 * scale, 0.34 * scale, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at + Vector3(0.0, -0.9, -0.2) * scale), 10)
	kit.add_box(&"steel_dark", Vector3(0.3, 0.3, 0.12) * scale, _xf(at + Vector3(0.0, 0.05, 0.16) * scale))


static func _outboards(kit: SpecialMeshKit, spec: BoatSpec, scale: float, cowl: StringName, band: StringName) -> void:
	var n: int = spec.engine_count
	for i: int in n:
		var x: float = (float(i) - float(n - 1) * 0.5) * 0.56 * scale
		_outboard(kit, Vector3(x, spec.freeboard_m - 0.12, -spec.length_m * 0.5 - 0.2 * scale), scale, cowl, band)


## Rail of tubes along both sides from [param t0] to [param t1] (shares of the length), [param h] above the rim.
static func _rail(kit: SpecialMeshKit, spec: BoatSpec, t0: float, t1: float, h: float, posts: int, close_bow: bool) -> void:
	var tops: Dictionary[float, PackedVector3Array] = {1.0: PackedVector3Array(), -1.0: PackedVector3Array()}
	for i: int in posts + 1:
		var t: float = lerpf(t0, t1, float(i) / float(posts))
		var y: float = BoatHull.rim_y(spec, t)
		var x: float = maxf(spec.beam_m * 0.5 * BoatHull.width_share(spec, t) - 0.08, 0.04)
		var z: float = (t - 0.5) * spec.length_m - (0.1 if t > 0.97 else 0.0)
		for side: float in [1.0, -1.0]:
			kit.add_tube(&"steel", PackedVector3Array([Vector3(side * x, y, z), Vector3(side * x, y + h, z)]), 0.016, 5)
			tops[side].append(Vector3(side * x, y + h, z))
	for side: float in [1.0, -1.0]:
		kit.add_tube(&"steel", tops[side], 0.02, 5)
	if close_bow:
		kit.add_tube(&"steel", PackedVector3Array([tops[1.0][posts], tops[-1.0][posts]]), 0.02, 5)


static func _life_ring(kit: SpecialMeshKit, at: Vector3, basis: Basis, radius: float = 0.3) -> void:
	var count: int = 16
	for i: int in count:
		var a0: float = TAU * float(i) / float(count)
		var a1: float = TAU * float(i + 1) / float(count)
		var p0: Vector3 = at + basis * Vector3(cos(a0) * radius, sin(a0) * radius, 0.0)
		var p1: Vector3 = at + basis * Vector3(cos(a1) * radius, sin(a1) * radius, 0.0)
		kit.add_tube(&"white_life" if i % 4 == 0 else &"orange_life", PackedVector3Array([p0, p1]), radius * 0.24, 7)


static func _fenders(kit: SpecialMeshKit, spec: BoatSpec, ts: Array[float]) -> void:
	for t: float in ts:
		var x: float = spec.beam_m * 0.5 * BoatHull.width_share(spec, t) + 0.09
		var z: float = (t - 0.5) * spec.length_m
		var y: float = BoatHull.rim_y(spec, t)
		for side: float in [1.0, -1.0]:
			kit.add_cylinder(&"rubber_black", 0.1, 0.46, _xf(Vector3(side * x, y - 0.45, z)), 10)
			kit.add_tube(&"rope", PackedVector3Array([Vector3(side * x, y - 0.22, z), Vector3(side * (x - 0.1), y + 0.02, z)]), 0.012, 4)


static func _cleat(kit: SpecialMeshKit, at: Vector3) -> void:
	kit.add_box(&"steel", Vector3(0.06, 0.07, 0.06), _xf(at + Vector3(0.0, 0.03, 0.0)))
	kit.add_box(&"steel", Vector3(0.05, 0.03, 0.26), _xf(at + Vector3(0.0, 0.08, 0.0)))


static func _nav_lamps(kit: SpecialMeshKit, spec: BoatSpec) -> void:
	if not spec.lights_on:
		return
	var t: float = 0.86 if not spec.box_hull else 0.97
	var x: float = spec.beam_m * 0.5 * BoatHull.width_share(spec, t)
	var y: float = BoatHull.rim_y(spec, t) + 0.08
	var z: float = (t - 0.5) * spec.length_m
	kit.add_box(&"nav_red", Vector3(0.09, 0.1, 0.16), _xf(Vector3(x, y, z)))
	kit.add_box(&"nav_green", Vector3(0.09, 0.1, 0.16), _xf(Vector3(-x, y, z)))
	kit.add_box(&"nav_white", Vector3(0.1, 0.1, 0.1), _xf(Vector3(0.0, BoatHull.rim_y(spec, 0.0) + 0.1, -spec.length_m * 0.5 + 0.08)))


# --------------------------------------------------------------------------------------------- police boats
static func _police(kit: SpecialMeshKit, s: BoatSpec) -> void:
	_cabin(kit, -1.05, 1.7, 1.05, s.deck_y, 1.3, 2.42, 0.55, &"cabin_white", &"cabin_white")
	_helm_console(kit, Vector3(-0.5, s.deck_y, 1.0), 0.92)
	_helm_console(kit, Vector3(0.6, s.deck_y, 1.1), 0.7)
	# Mast arch behind the light bar with radar, antennas and a loud-hailer.
	for side: float in [1.0, -1.0]:
		kit.add_tube(&"cabin_white", PackedVector3Array([Vector3(side * 0.85, 2.4, -0.9), Vector3(side * 0.7, 3.0, -1.1), Vector3(0.0, 3.06, -1.13)]), 0.045, 6)
	kit.add_cylinder(&"cabin_white", 0.27, 0.13, _xf(Vector3(0.0, 3.16, -1.13)), 18)
	kit.add_cylinder(&"steel_dark", 0.05, 0.14, _xf(Vector3(0.0, 3.05, -1.13)), 8)
	for a: Array in [[0.62, 1.5], [-0.62, 1.1]]:
		kit.add_tube(&"cable", PackedVector3Array([Vector3(float(a[0]), 3.0, -1.1), Vector3(float(a[0]), 3.0 + float(a[1]), -1.3)]), 0.012, 4)
	kit.add_cylinder(&"steel_dark", 0.09, 0.2, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.45, 2.55, 0.95)), 10)
	# Aft bench for two arrested people, engine well box, tow post.
	_seat(kit, Vector3(0.95, s.deck_y, -1.95), 0.55, &"seat_blue", false)
	_seat(kit, Vector3(-0.95, s.deck_y, -1.95), 0.55, &"seat_blue", false)
	kit.add_box(&"seat_blue", Vector3(0.12, 0.5, 1.7), _xf(Vector3(1.2, s.deck_y + 0.7, -2.15)))
	kit.add_box(&"seat_blue", Vector3(0.12, 0.5, 1.7), _xf(Vector3(-1.2, s.deck_y + 0.7, -2.15)))
	kit.add_box(&"seat_blue", Vector3(0.5, 0.1, 1.6), _xf(Vector3(0.95, s.deck_y + 0.41, -2.2)))
	kit.add_box(&"seat_blue", Vector3(0.5, 0.1, 1.6), _xf(Vector3(-0.95, s.deck_y + 0.41, -2.2)))
	kit.add_cylinder(&"steel_dark", 0.07, 1.0, _xf(Vector3(0.0, s.deck_y + 0.5, -3.75)), 10)
	kit.add_box(&"steel_dark", Vector3(0.5, 0.07, 0.07), _xf(Vector3(0.0, s.deck_y + 0.85, -3.75)))
	_life_ring(kit, Vector3(1.09, 1.0, -0.45), Basis(Vector3.UP, PI * 0.5))
	_life_ring(kit, Vector3(-1.09, 1.0, -0.45), Basis(Vector3.UP, PI * 0.5))
	_rail(kit, s, 0.76, 1.0, 0.55, 5, true)
	_fenders(kit, s, [0.1, 0.52, 0.74] as Array[float])
	_cleat(kit, Vector3(0.0, BoatHull.rim_y(s, 0.93), 3.95))
	_cleat(kit, Vector3(1.4, s.freeboard_m, -4.2))
	_cleat(kit, Vector3(-1.4, s.freeboard_m, -4.2))
	_outboards(kit, s, 1.25, &"hull_police", &"stripe_silver")


static func _harbor(kit: SpecialMeshKit, s: BoatSpec) -> void:
	_cabin(kit, -0.55, 1.55, 0.92, s.deck_y, 1.15, 2.2, 0.3, &"cabin_cream", &"cabin_white")
	_helm_console(kit, Vector3(-0.4, s.deck_y, 1.02), 0.88)
	kit.add_tube(&"cabin_white", PackedVector3Array([Vector3(0.0, 2.2, -0.35), Vector3(0.0, 3.0, -0.42)]), 0.04, 6)
	kit.add_tube(&"cable", PackedVector3Array([Vector3(0.5, 2.2, -0.3), Vector3(0.5, 3.4, -0.5)]), 0.012, 4)
	kit.add_box(&"seat_blue", Vector3(0.4, 0.1, 1.5), _xf(Vector3(0.85, s.deck_y + 0.41, -1.9)))
	kit.add_box(&"cabin_cream", Vector3(0.36, 0.36, 1.45), _xf(Vector3(0.85, s.deck_y + 0.18, -1.9)))
	kit.add_box(&"seat_blue", Vector3(0.4, 0.1, 1.5), _xf(Vector3(-0.85, s.deck_y + 0.41, -1.9)))
	kit.add_box(&"cabin_cream", Vector3(0.36, 0.36, 1.45), _xf(Vector3(-0.85, s.deck_y + 0.18, -1.9)))
	kit.add_cylinder(&"steel_dark", 0.06, 0.8, _xf(Vector3(0.0, s.deck_y + 0.4, -2.85)), 10)
	_life_ring(kit, Vector3(-0.96, 0.92, 0.3), Basis(Vector3.UP, PI * 0.5), 0.27)
	_rail(kit, s, 0.74, 1.0, 0.45, 4, true)
	_fenders(kit, s, [0.12, 0.52] as Array[float])
	_cleat(kit, Vector3(0.0, BoatHull.rim_y(s, 0.92), 3.0))
	_outboards(kit, s, 1.15, &"hull_grey", &"stripe_blue")


# ------------------------------------------------------------------------------------- smugglers and escorts
static func _smuggler(kit: SpecialMeshKit, s: BoatSpec) -> void:
	# Low raked screen, padded cockpit, crates under a dark tarp.
	kit.add_panel(&"glass", Vector3(0.95, 0.78, 0.0), Vector3(-0.95, 0.78, 0.0), Vector3(-0.75, 1.18, -0.42), Vector3(0.75, 1.18, -0.42), Vector3(0.0, 0.6, 1.0))
	kit.add_panel(&"glass", Vector3(0.95, 0.78, 0.0), Vector3(-0.95, 0.78, 0.0), Vector3(-0.75, 1.18, -0.42), Vector3(0.75, 1.18, -0.42), Vector3(0.0, -0.6, -1.0))
	kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(0.95, 0.78, 0.0), Vector3(0.75, 1.18, -0.42), Vector3(-0.75, 1.18, -0.42), Vector3(-0.95, 0.78, 0.0)]), 0.02, 5)
	_helm_console(kit, Vector3(-0.35, s.deck_y, -0.38), 0.55)
	_seat(kit, Vector3(-0.35, s.deck_y, -1.25), 0.5, &"rubber_black")
	_seat(kit, Vector3(0.45, s.deck_y, -1.25), 0.5, &"rubber_black")
	kit.add_box(&"net_green", Vector3(1.5, 0.5, 1.7), _xf(Vector3(0.0, s.deck_y + 0.25, -3.3)))
	kit.add_box(&"wood_plank", Vector3(0.7, 0.4, 0.6), _xf(Vector3(0.2, s.deck_y + 0.68, -3.4)))
	# Long foredeck spine and hatch.
	kit.add_box(&"hull_grey", Vector3(0.6, 0.04, 0.7), _xf(Vector3(0.0, BoatHull.rim_y(s, 0.68) + 0.02, 1.9)))
	kit.add_box(&"hull_grey", Vector3(0.12, 0.03, 3.4), _xf(Vector3(0.0, BoatHull.rim_y(s, 0.7) + 0.03, 2.5)))
	_outboards(kit, s, 1.12, &"hull_black", &"hull_grey")


static func _escort(kit: SpecialMeshKit, s: BoatSpec) -> void:
	_helm_console(kit, Vector3(-0.3, s.deck_y, 0.25), 0.85)
	kit.add_panel(&"glass", Vector3(0.15, 1.1, 0.32), Vector3(-0.75, 1.1, 0.32), Vector3(-0.68, 1.6, 0.1), Vector3(0.08, 1.6, 0.1), Vector3(0.0, 0.4, 1.0))
	kit.add_panel(&"glass", Vector3(0.15, 1.1, 0.32), Vector3(-0.75, 1.1, 0.32), Vector3(-0.68, 1.6, 0.1), Vector3(0.08, 1.6, 0.1), Vector3(0.0, -0.4, -1.0))
	_seat(kit, Vector3(-0.3, s.deck_y, -0.85), 0.6, &"rubber_black")
	_seat(kit, Vector3(0.45, s.deck_y, -1.75), 0.6, &"rubber_black")
	# Roll bar with two lamps.
	kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(1.05, 0.7, -2.6), Vector3(0.95, 1.75, -2.5), Vector3(-0.95, 1.75, -2.5), Vector3(-1.05, 0.7, -2.6)]), 0.04, 6)
	for x: float in [0.4, -0.4]:
		kit.add_cylinder(&"steel_dark", 0.08, 0.1, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 1.83, -2.46)), 10)
	# Inflated collar round the hull, as on fast service boats.
	_collar(kit, s, &"rubber_grey", 0.17, 0.0, 0.06)
	_outboards(kit, s, 1.05, &"hull_black", &"stripe_red")


## One inflated tube from the stern round the bow and back.
static func _collar(kit: SpecialMeshKit, s: BoatSpec, paint: StringName, radius: float, inset: float, drop: float) -> PackedVector3Array:
	var path: PackedVector3Array = PackedVector3Array()
	var ts: Array[float] = [-0.03, 0.15, 0.35, 0.55, 0.68, 0.78, 0.86, 0.92, 0.96]
	for side: float in [1.0, -1.0]:
		for i: int in ts.size():
			var t: float = ts[i] if side > 0.0 else ts[ts.size() - 1 - i]
			var u: float = clampf(t, 0.0, 1.0)
			path.append(Vector3(side * maxf(s.beam_m * 0.5 * BoatHull.width_share(s, u) - inset, 0.0), BoatHull.rim_y(s, u) - drop, (t - 0.5) * s.length_m))
		if side > 0.0:
			path.append(Vector3(0.0, BoatHull.rim_y(s, 1.0) - drop, 0.485 * s.length_m))
	kit.add_tube(paint, path, radius, 12)
	for i: int in range(1, path.size() - 1):
		kit.add_ellipsoid(paint, path[i], Vector3.ONE * radius, 12, 8)
	return path


static func _dinghy(kit: SpecialMeshKit, s: BoatSpec) -> void:
	var collar: PackedVector3Array = _collar(kit, s, s.hull_paint, 0.22, 0.12, 0.08)
	for side: float in [1.0, -1.0]:
		var path: PackedVector3Array = PackedVector3Array()
		for i: int in 7:
			path.append(collar[i] if side > 0.0 else collar[collar.size() - 1 - i])
		kit.add_tube(&"rope", PackedVector3Array([path[2] + Vector3(side * 0.23, 0.02, 0.0), path[3] + Vector3(side * 0.24, -0.08, 0.0), path[4] + Vector3(side * 0.24, 0.02, 0.0), path[5] + Vector3(side * 0.23, -0.06, 0.0), path[6] + Vector3(side * 0.2, 0.02, 0.0)]), 0.012, 4)
	kit.add_box(&"wood_dark", Vector3(1.5, 0.05, 0.28), _xf(Vector3(0.0, 0.36, 0.45)))
	kit.add_box(&"wood_dark", Vector3(1.5, 0.05, 0.28), _xf(Vector3(0.0, 0.36, -0.65)))
	# Oars along the floor.
	for x: float in [0.42, -0.42]:
		kit.add_tube(&"wood_plank", PackedVector3Array([Vector3(x, 0.16, -1.2), Vector3(x, 0.2, 1.1)]), 0.022, 5)
		kit.add_box(&"wood_plank", Vector3(0.14, 0.02, 0.4), _xf(Vector3(x, 0.2, 1.28)))
	_outboard(kit, Vector3(0.0, 0.42, -2.3), 0.78, &"hull_black", &"stripe_red")
	kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(0.0, 0.62, -2.1), Vector3(0.12, 0.66, -1.62)]), 0.02, 5)


# --------------------------------------------------------------------------------------------------- workboats
static func _fishing(kit: SpecialMeshKit, s: BoatSpec) -> void:
	_cabin(kit, 0.1, 2.5, 1.2, s.deck_y, 1.75, 2.75, 0.12, &"cabin_cream", &"cabin_white")
	_helm_console(kit, Vector3(0.0, s.deck_y, 1.9), 0.95)
	# Mast with boom, stays, lamps and a rolled net.
	kit.add_tube(&"wood_dark", PackedVector3Array([Vector3(0.0, s.deck_y, -0.35), Vector3(0.0, 6.0, -0.35)]), 0.07, 8)
	kit.add_tube(&"wood_dark", PackedVector3Array([Vector3(0.0, 2.6, -0.42), Vector3(0.0, 4.4, -4.2)]), 0.05, 7)
	for side: float in [1.0, -1.0]:
		kit.add_tube(&"cable", PackedVector3Array([Vector3(0.0, 5.7, -0.35), Vector3(side * 1.8, s.freeboard_m, -1.4)]), 0.012, 4)
	kit.add_tube(&"cable", PackedVector3Array([Vector3(0.0, 5.7, -0.35), Vector3(0.0, BoatHull.rim_y(s, 1.0), 5.6)]), 0.012, 4)
	kit.add_tube(&"cable", PackedVector3Array([Vector3(0.0, 5.7, -0.35), Vector3(0.0, 4.4, -4.2)]), 0.012, 4)
	kit.add_ellipsoid(&"nav_white", Vector3(0.0, 6.05, -0.35), Vector3.ONE * 0.09, 8, 6)
	kit.add_box(&"lamp_warm", Vector3(0.3, 0.08, 0.16), _xf(Vector3(0.0, 2.95, 0.0)))
	kit.add_cylinder(&"net_green", 0.36, 2.3, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 1.45, -4.6)), 12)
	for side: float in [1.0, -1.0]:
		kit.add_cylinder(&"steel_dark", 0.46, 0.06, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(side * 1.2, 1.45, -4.6)), 14)
		kit.add_box(&"steel_dark", Vector3(0.08, 0.9, 0.3), _xf(Vector3(side * 1.25, s.deck_y + 0.45, -4.6)))
	# Fish boxes, buoys, coiled rope, engine casing.
	for b: Array in [[-0.95, -1.4, 0], [-0.95, -2.05, 0], [-0.95, -1.7, 1], [1.05, -3.3, 0]]:
		kit.add_box(&"stripe_blue" if int(b[2]) == 0 else &"orange_life", Vector3(0.62, 0.28, 0.42), _xf(Vector3(float(b[0]), s.deck_y + 0.14 + 0.29 * float(b[2]), float(b[1]))))
	for p: Vector3 in [Vector3(1.55, 1.05, -1.0), Vector3(1.6, 1.0, -1.45), Vector3(-1.6, 1.0, -3.6)]:
		kit.add_ellipsoid(&"orange_life", p, Vector3(0.17, 0.2, 0.17), 10, 6)
	kit.add_box(&"cabin_white", Vector3(1.2, 0.6, 1.1), _xf(Vector3(0.0, s.deck_y + 0.3, -0.9)))
	for r: float in [0.22, 0.17, 0.12]:
		var coil: PackedVector3Array = PackedVector3Array()
		for i: int in 11:
			coil.append(Vector3(0.75 + cos(TAU * float(i) / 10.0) * r, s.deck_y + 0.05, -4.0 + sin(TAU * float(i) / 10.0) * r))
		kit.add_tube(&"rope", coil, 0.025, 4)
	for side: float in [1.0, -1.0]:
		for t: float in [0.15, 0.4, 0.62]:
			var x: float = s.beam_m * 0.5 * BoatHull.width_share(s, t) + 0.1
			# Old tyres as fenders.
			kit.add_cylinder(&"rubber_black", 0.3, 0.16, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(side * x, BoatHull.rim_y(s, t) - 0.4, (t - 0.5) * s.length_m)), 14)
	kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(0.62, 1.0, -0.9), Vector3(0.62, 3.3, -0.75)]), 0.06, 8)


static func _tour(kit: SpecialMeshKit, s: BoatSpec) -> void:
	# Canopy on posts over the rows of benches, windscreen and wheel in front, bunting-free, calm look.
	for i: int in 6:
		var z: float = 4.4 - 2.15 * float(i)
		for side: float in [1.0, -1.0]:
			kit.add_tube(&"cabin_white", PackedVector3Array([Vector3(side * 1.95, s.freeboard_m, z), Vector3(side * 1.9, 2.68, z)]), 0.04, 6)
	kit.add_box(&"cabin_white", Vector3(4.1, 0.1, 11.5), _xf(Vector3(0.0, 2.72, -0.95)))
	kit.add_box(&"stripe_red", Vector3(4.16, 0.14, 11.56), _xf(Vector3(0.0, 2.63, -0.95)))
	for row: int in 6:
		var z2: float = 3.0 - 1.35 * float(row)
		for x: float in [0.98, -0.98]:
			kit.add_box(&"seat_beige", Vector3(1.4, 0.09, 0.44), _xf(Vector3(x, s.deck_y + 0.42, z2)))
			kit.add_box(&"seat_beige", Vector3(1.4, 0.5, 0.07), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(x, s.deck_y + 0.74, z2 - 0.24)))
			kit.add_box(&"steel_dark", Vector3(1.2, 0.38, 0.06), _xf(Vector3(x, s.deck_y + 0.19, z2)))
	kit.add_box(&"cabin_white", Vector3(2.6, 0.95, 0.14), _xf(Vector3(0.0, s.deck_y + 0.47, 6.05)))
	kit.add_panel(&"glass_clear", Vector3(1.3, 1.4, 6.05), Vector3(-1.3, 1.4, 6.05), Vector3(-1.2, 2.2, 5.8), Vector3(1.2, 2.2, 5.8), Vector3(0.0, 0.2, 1.0))
	_helm_console(kit, Vector3(0.0, s.deck_y, 5.72), 0.85)
	_life_ring(kit, Vector3(2.05, 1.6, 1.2), Basis(Vector3.UP, PI * 0.5), 0.32)
	_life_ring(kit, Vector3(-2.05, 1.6, 1.2), Basis(Vector3.UP, PI * 0.5), 0.32)
	_life_ring(kit, Vector3(-2.05, 1.6, -3.2), Basis(Vector3.UP, PI * 0.5), 0.32)
	_rail(kit, s, 0.02, 0.98, 0.45, 12, true)
	for i: int in 9:
		kit.add_ellipsoid(&"lamp_warm", Vector3(1.6, 2.6, 4.4 - 1.3 * float(i)), Vector3.ONE * 0.05, 6, 4)
	_fenders(kit, s, [0.2, 0.5, 0.8] as Array[float])


static func _barge(kit: SpecialMeshKit, s: BoatSpec) -> void:
	for z: float in [-7.0, 0.5, 8.0]:
		kit.add_box(&"steel_dark", Vector3(7.0, 0.7, 6.4), _xf(Vector3(0.0, s.freeboard_m + 0.35, z)))
		kit.add_box(&"gravel" if z == 0.5 else (&"sand" if z > 1.0 else &"coal"), Vector3(6.4, 0.5, 5.8), _xf(Vector3(0.0, s.freeboard_m + 0.62, z)))
		# Heap on top.
		var rings: Array[PackedVector3Array] = []
		for k: int in 4:
			var u: float = float(k) / 3.0
			rings.append(SpecialMeshKit.ellipse_ring(0.0, 0.0, 0.0, lerpf(3.1, 0.3, u), lerpf(2.8, 0.3, u), 12, 0.7))
			for i: int in rings[k].size():
				var p: Vector3 = rings[k][i]
				rings[k][i] = Vector3(p.x, s.freeboard_m + 0.86 + 0.75 * sin(u * PI * 0.5), z + p.y)
		kit.add_loft(&"gravel" if z == 0.5 else (&"sand" if z > 1.0 else &"coal"), rings, true, false, true)
	# House and bridge aft.
	kit.add_box(&"cabin_cream", Vector3(5.4, 2.1, 5.0), _xf(Vector3(0.0, s.freeboard_m + 1.0, -13.6)))
	kit.add_box(&"cabin_white", Vector3(3.2, 2.0, 2.8), _xf(Vector3(0.0, s.freeboard_m + 3.0, -13.9)))
	kit.add_box(&"window_warm", Vector3(3.24, 0.7, 2.84), _xf(Vector3(0.0, s.freeboard_m + 3.35, -13.9)))
	kit.add_box(&"cabin_white", Vector3(3.6, 0.12, 3.2), _xf(Vector3(0.0, s.freeboard_m + 4.05, -13.9)))
	for x: float in [2.72, -2.72]:
		for z2: float in [-12.4, -14.6]:
			kit.add_box(&"window_warm", Vector3(0.04, 0.6, 0.8), _xf(Vector3(x, s.freeboard_m + 1.3, z2)))
	kit.add_cylinder(&"steel_dark", 0.22, 1.8, _xf(Vector3(1.9, s.freeboard_m + 2.9, -15.4)), 10)
	kit.add_tube(&"steel_dark", PackedVector3Array([Vector3(0.0, 5.2, -13.9), Vector3(0.0, 6.4, -13.9)]), 0.05, 6)
	_rail(kit, s, 0.02, 0.98, 0.9, 14, true)
	for p: Vector3 in [Vector3(3.6, s.freeboard_m, 14.5), Vector3(-3.6, s.freeboard_m, 14.5), Vector3(3.6, s.freeboard_m, -16.0), Vector3(-3.6, s.freeboard_m, -16.0)]:
		kit.add_cylinder(&"steel_dark", 0.16, 0.5, _xf(p + Vector3(0.0, 0.25, 0.0)), 10)


# ------------------------------------------------------------------------------------------------------ yacht
const YACHT_SALOON_Z0: float = -4.6
const YACHT_SALOON_Z1: float = 6.2
const YACHT_SALOON_HALF: float = 2.05
const YACHT_ROOF_Y: float = 3.65


## "The Black Wave": aft deck with sofas and crates to hide behind, side decks round the saloon, enterable saloon
## and wheelhouse (door aft on the centre line), flybridge look on the roof, long foredeck.
static func _yacht(kit: SpecialMeshKit, s: BoatSpec) -> void:
	var d: float = s.deck_y
	var h: float = YACHT_SALOON_HALF
	var roof: float = YACHT_ROOF_Y
	var z0: float = YACHT_SALOON_Z0
	var z1: float = YACHT_SALOON_Z1
	# Saloon walls: low black sill, dark glass band, black roof line.
	for side: float in [1.0, -1.0]:
		kit.add_box(&"hull_black", Vector3(0.1, 0.75, z1 - z0), _xf(Vector3(side * h, d + 0.375, (z0 + z1) * 0.5)))
		kit.add_panel(&"glass", Vector3(side * (h + 0.02), d + 0.75, z0 + 0.2), Vector3(side * (h + 0.02), d + 0.75, z1), Vector3(side * (h - 0.12), roof - 0.25, z1 - 1.5), Vector3(side * (h - 0.12), roof - 0.25, z0 + 0.2), Vector3(side, 0.1, 0.0))
		kit.add_panel(&"window_warm", Vector3(side * (h - 0.04), d + 0.75, z0 + 0.2), Vector3(side * (h - 0.04), d + 0.75, z1), Vector3(side * (h - 0.16), roof - 0.25, z1 - 1.5), Vector3(side * (h - 0.16), roof - 0.25, z0 + 0.2), Vector3(-side, 0.0, 0.0))
		for z: float in [z0 + 0.1, z0 + 3.2, z0 + 6.4]:
			kit.add_box(&"hull_black", Vector3(0.14, roof - d - 0.9, 0.16), _xf(Vector3(side * (h - 0.03), (d + 0.75 + roof - 0.2) * 0.5, z)))
		# Aft wall beside the door.
		kit.add_box(&"hull_black", Vector3(h - 0.62, roof - d, 0.1), _xf(Vector3(side * (h + 0.62) * 0.5, (d + roof) * 0.5, z0)))
	kit.add_box(&"hull_black", Vector3(1.24, 0.35, 0.1), _xf(Vector3(0.0, roof - 0.17, z0)))
	# Raked windscreen.
	kit.add_box(&"hull_black", Vector3(h * 2.0, 0.75, 0.1), _xf(Vector3(0.0, d + 0.375, z1)))
	kit.add_panel(&"glass", Vector3(h, d + 0.75, z1), Vector3(-h, d + 0.75, z1), Vector3(-h + 0.14, roof - 0.25, z1 - 1.5), Vector3(h - 0.14, roof - 0.25, z1 - 1.5), Vector3(0.0, 0.5, 1.0))
	kit.add_panel(&"glass_clear", Vector3(h - 0.05, d + 0.76, z1 - 0.06), Vector3(-h + 0.05, d + 0.76, z1 - 0.06), Vector3(-h + 0.19, roof - 0.26, z1 - 1.56), Vector3(h - 0.19, roof - 0.26, z1 - 1.56), Vector3(0.0, -0.5, -1.0))
	# Roof with an overhang aft, flybridge screen, radar arch.
	kit.add_box(&"hull_black", Vector3(h * 2.0 + 0.3, 0.22, z1 - z0 - 0.6), _xf(Vector3(0.0, roof - 0.12, (z0 + z1 - 1.8) * 0.5)))
	kit.add_box(&"cabin_white", Vector3(h * 2.0 - 0.1, 0.04, z1 - z0 - 1.4), _xf(Vector3(0.0, roof + 0.01, (z0 + z1 - 2.0) * 0.5)))
	kit.add_box(&"cabin_white", Vector3(h * 2.0 - 0.3, 0.03, z1 - z0 - 2.0), _xf(Vector3(0.0, roof - 0.245, (z0 + z1 - 2.0) * 0.5)))
	kit.add_panel(&"glass", Vector3(1.6, roof, 2.9), Vector3(-1.6, roof, 2.9), Vector3(-1.4, roof + 0.6, 2.3), Vector3(1.4, roof + 0.6, 2.3), Vector3(0.0, 0.4, 1.0))
	kit.add_panel(&"glass", Vector3(1.6, roof, 2.9), Vector3(-1.6, roof, 2.9), Vector3(-1.4, roof + 0.6, 2.3), Vector3(1.4, roof + 0.6, 2.3), Vector3(0.0, -0.4, -1.0))
	for side: float in [1.0, -1.0]:
		kit.add_tube(&"hull_black", PackedVector3Array([Vector3(side * 1.9, roof, -3.4), Vector3(side * 1.6, roof + 1.7, -3.9), Vector3(0.0, roof + 1.8, -3.95)]), 0.11, 8)
	kit.add_box(&"cabin_white", Vector3(1.5, 0.14, 0.24), Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.0, roof + 2.05, -3.95)))
	kit.add_ellipsoid(&"cabin_white", Vector3(0.9, roof + 2.05, -3.95), Vector3(0.28, 0.34, 0.28))
	kit.add_ellipsoid(&"cabin_white", Vector3(-0.9, roof + 2.05, -3.95), Vector3(0.28, 0.34, 0.28))
	kit.add_tube(&"cable", PackedVector3Array([Vector3(1.5, roof + 1.6, -3.9), Vector3(1.5, roof + 3.6, -4.3)]), 0.015, 4)
	# Aft deck: U-shaped sofa, low table, crates of the last delivery (cover), swim platform.
	kit.add_box(&"seat_beige", Vector3(3.6, 0.45, 0.8), _xf(Vector3(0.0, d + 0.22, -11.9)))
	kit.add_box(&"seat_beige", Vector3(3.6, 0.55, 0.2), _xf(Vector3(0.0, d + 0.7, -12.25)))
	for side: float in [1.0, -1.0]:
		kit.add_box(&"seat_beige", Vector3(0.75, 0.45, 1.5), _xf(Vector3(side * 2.05, d + 0.22, -10.8)))
	kit.add_box(&"wood_dark", Vector3(1.5, 0.08, 0.8), _xf(Vector3(0.0, d + 0.5, -10.6)))
	kit.add_box(&"steel", Vector3(0.12, 0.45, 0.12), _xf(Vector3(0.0, d + 0.25, -10.6)))
	for c: Array in yacht_cover():
		kit.add_box(c[2], c[1], _xf(c[0]))
		kit.add_box(&"steel_dark", (c[1] as Vector3) * Vector3(1.02, 0.06, 1.02), _xf((c[0] as Vector3) + Vector3(0.0, (c[1] as Vector3).y * 0.25, 0.0)))
	kit.add_box(&"deck_teak", Vector3(5.2, 0.12, 1.3), _xf(Vector3(0.0, 0.32, -13.55)))
	# Saloon furniture: sofas, table, bar with coffee machine, helm forward to starboard.
	kit.add_box(&"seat_beige", Vector3(0.8, 0.45, 3.0), _xf(Vector3(1.5, d + 0.22, -1.6)))
	kit.add_box(&"seat_beige", Vector3(0.18, 0.5, 3.0), _xf(Vector3(1.9, d + 0.65, -1.6)))
	kit.add_box(&"wood_dark", Vector3(0.7, 0.06, 1.4), _xf(Vector3(0.7, d + 0.48, -1.6)))
	kit.add_box(&"steel", Vector3(0.1, 0.45, 0.1), _xf(Vector3(0.7, d + 0.23, -1.6)))
	kit.add_box(&"wood_dark", Vector3(0.6, 1.0, 2.4), _xf(Vector3(-1.62, d + 0.5, -2.2)))
	kit.add_box(&"cabin_white", Vector3(0.66, 0.05, 2.46), _xf(Vector3(-1.62, d + 1.02, -2.2)))
	kit.add_box(&"steel", Vector3(0.36, 0.4, 0.34), _xf(Vector3(-1.65, d + 1.24, -2.9)))
	kit.add_box(&"wood_dark", Vector3(3.6, 0.85, 0.5), _xf(Vector3(0.0, d + 0.42, 4.3)))
	kit.add_box(&"screen", Vector3(1.5, 0.3, 0.03), Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(-0.6, d + 1.02, 4.25)))
	_helm_console(kit, Vector3(-0.6, d, 3.95), 0.95)
	_seat(kit, Vector3(-0.6, d, 2.9), 0.7, &"seat_beige")
	kit.add_box(&"strip_light", Vector3(0.1, 0.02, 7.0), _xf(Vector3(0.0, roof - 0.27, -0.4)))
	# Foredeck: sun pad, hatch, anchor winch.
	kit.add_box(&"seat_beige", Vector3(1.7, 0.16, 1.5), _xf(Vector3(0.0, d + 0.08, 8.0)))
	kit.add_box(&"steel", Vector3(0.4, 0.25, 0.3), _xf(Vector3(0.0, d + 0.13, 10.6)))
	_rail(kit, s, 0.03, 0.985, 0.45, 18, true)
	for i: int in 7:
		for side: float in [1.0, -1.0]:
			kit.add_box(&"lamp_warm", Vector3(0.05, 0.05, 0.18), _xf(Vector3(side * (BoatHull.half_at(s, 0.115 + 0.1 * float(i), d + 0.12) - 0.16), d + 0.12, -10.0 + 2.6 * float(i))))


## Crates and lockers on the yacht's deck one can hide behind: [centre, size, paint].
static func yacht_cover() -> Array[Array]:
	var d: float = 1.25
	return [
		[Vector3(1.5, d + 0.5, -8.3), Vector3(1.1, 1.0, 0.8), &"wood_plank"],
		[Vector3(-1.5, d + 0.5, -7.4), Vector3(1.1, 1.0, 0.8), &"wood_plank"],
		[Vector3(0.2, d + 0.35, -9.2), Vector3(0.9, 0.7, 0.7), &"hull_grey"],
		[Vector3(0.0, d + 0.45, 7.0), Vector3(1.6, 0.9, 0.35), &"hull_grey"],
	]


static func _yacht_collision(body: CollisionObject3D, s: BoatSpec) -> void:
	var d: float = s.deck_y
	var h: float = YACHT_SALOON_HALF
	var mid_z: float = (YACHT_SALOON_Z0 + YACHT_SALOON_Z1) * 0.5
	var len_z: float = YACHT_SALOON_Z1 - YACHT_SALOON_Z0
	for side: float in [1.0, -1.0]:
		BoatHull.add_box(body, Vector3(side * h, (d + YACHT_ROOF_Y) * 0.5, mid_z), Vector3(0.12, YACHT_ROOF_Y - d, len_z), "SaloonSide")
		BoatHull.add_box(body, Vector3(side * (h + 0.62) * 0.5, (d + YACHT_ROOF_Y) * 0.5, YACHT_SALOON_Z0), Vector3(h - 0.62, YACHT_ROOF_Y - d, 0.12), "SaloonAft")
		BoatHull.add_box(body, Vector3(side * 2.05, d + 0.22, -10.8), Vector3(0.75, 0.45, 1.5), "Sofa")
	BoatHull.add_box(body, Vector3(0.0, (d + YACHT_ROOF_Y) * 0.5, YACHT_SALOON_Z1 - 0.6), Vector3(h * 2.0, YACHT_ROOF_Y - d, 0.12), "Windscreen")
	BoatHull.add_box(body, Vector3(0.0, YACHT_ROOF_Y - 0.1, mid_z - 0.6), Vector3(h * 2.0 + 0.3, 0.24, len_z - 0.6), "SaloonRoof")
	BoatHull.add_box(body, Vector3(0.0, d + 0.45, -12.0), Vector3(3.6, 0.9, 0.9), "Sofa")
	BoatHull.add_box(body, Vector3(-1.62, d + 0.5, -2.2), Vector3(0.62, 1.0, 2.4), "Bar")
	BoatHull.add_box(body, Vector3(1.55, d + 0.3, -1.6), Vector3(0.9, 0.6, 3.0), "SaloonSofa")
	BoatHull.add_box(body, Vector3(0.0, d + 0.45, 4.25), Vector3(3.6, 0.9, 0.6), "Dash")
	for c: Array in yacht_cover():
		BoatHull.add_box(body, c[0], c[1], "Cover")


# ------------------------------------------------------------------------------------------------ light bar
static func _light_bar(parent: Node3D, spec: BoatSpec) -> Dictionary:
	var y: float = 2.5 if spec.id == BoatCatalog.POLICE else 2.28
	var z: float = 0.05 if spec.id == BoatCatalog.POLICE else 0.3
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	kit.add_box(&"base", Vector3(1.3, 0.05, 0.24), _xf(Vector3(0.0, y, z)))
	var ids: Array[StringName] = []
	for row: Array in [[&"bar_red_a", 0.52], [&"bar_red_b", 0.24], [&"bar_blue_a", -0.24], [&"bar_blue_b", -0.52]]:
		kit.add_box(row[0], Vector3(0.25, 0.11, 0.22), _xf(Vector3(float(row[1]), y + 0.08, z)))
	var mats: Dictionary[StringName, StandardMaterial3D] = {}
	for id: StringName in LAMP_IDS:
		var red: bool = String(id).contains("red")
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = Color(0.45, 0.03, 0.03) if red else Color(0.03, 0.07, 0.5)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.05, 0.03) if red else Color(0.08, 0.25, 1.0)
		m.emission_energy_multiplier = 0.0
		m.roughness = 0.25
		mats[id] = m
	var mesh: ArrayMesh = kit.build({}, ids)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "LightBar"
	mi.mesh = mesh
	for i: int in ids.size():
		mi.set_surface_override_material(i, mats[ids[i]] if mats.has(ids[i]) else SpecialMaterials.get_material(&"steel_dark"))
	parent.add_child(mi)
	return {"materials": mats}


static func _side_label(parent: Node3D, spec: BoatSpec, key: String, side: float, z: float, y: float, height: float, color: Color) -> Label3D:
	var x: float = _side_x(spec, z, y)
	var label: Label3D = Label3D.new()
	label.name = "Name%s" % ("P" if side > 0.0 else "S")
	label.text = tr_key(key)
	label.font = UIManager.get_font(&"ui_black")
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.outline_size = 0
	label.modulate = color
	label.shaded = true
	label.double_sided = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.position = Vector3(side * (x + 0.02), y, z)
	label.rotation = Vector3(0.0, side * PI * 0.5, 0.0)
	parent.add_child(label)
	return label


static func _side_x(spec: BoatSpec, z: float, y: float) -> float:
	return BoatHull.half_at(spec, z / spec.length_m + 0.5, y)


static func _badge(parent: Node3D, spec: BoatSpec, side: float, z: float, y: float) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 0.62
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Badge"
	mi.mesh = quad
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = PoliceCarBuilder.get_badge_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.roughness = 0.4
	mi.material_override = mat
	# Lies on the hull side (which leans out toward the rim and in toward the bow).
	var x: float = _side_x(spec, z, y)
	var lean: float = atan2(_side_x(spec, z, y + 0.25) - _side_x(spec, z, y - 0.25), 0.5)
	var turn: float = atan2(_side_x(spec, z - 0.25, y) - _side_x(spec, z + 0.25, y), 0.5)
	mi.position = Vector3(side * (x + 0.025), y, z)
	mi.rotation = Vector3(lean, side * (PI * 0.5 - turn), 0.0)
	mi.rotation_order = EULER_ORDER_YXZ
	parent.add_child(mi)


static func tr_key(key: String) -> String:
	return str(TranslationServer.translate(key))

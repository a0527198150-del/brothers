class_name CargoShip
extends Node3D
## A cargo ship of 104 m: the "North Star" at its berth (outside only: deck to walk on, stairs to the bridge, doors that a
## landmark's inside may take over) and the ships that pass the Harbour Bridge. A moved static body (people on deck
## ride along). Forward = +Z, origin amidships on the waterline.

signal arrived
signal passed_point(index: int)

const GROUP: StringName = &"cargo_ships"
const LENGTH: float = 104.0
const BEAM: float = 16.4
const DECK_Y: float = 5.6
const AIR_DRAFT_M: float = 27.0
const NORTH_STAR: String = "SHIP_NORTH_STAR"
const MAX_MPS: float = 4.5
const ACCEL: float = 0.12
const TURN_RATE: float = 0.05
const HOUSE_Z: float = -36.0
const BOB_M: float = 0.12

@export var name_key: String = NORTH_STAR
@export var hull_paint: StringName = &"hull_ship_dark"
## Containers on deck (rows of stacks); a mission may ask for an empty deck.
@export var loaded: bool = true

var speed: float = 0.0
var body: StaticBody3D = null
var ride: RideFrame = null
var audio: SpecialAudio = null
var lamps: Array[OmniLight3D] = []
var _path: PackedVector3Array = PackedVector3Array()
var _path_i: int = 0
var _wanted: float = 0.0
var _yaw: float = 0.0
var _at: Vector3 = Vector3.ZERO
var _t: float = 0.0
var _foam: MeshInstance3D = null


static func create(new_name_key: String = NORTH_STAR, paint: StringName = &"hull_ship_dark") -> CargoShip:
	var s: CargoShip = CargoShip.new()
	s.name_key = new_name_key
	s.hull_paint = paint
	s.name = "CargoShip"
	return s


static func get_spec(paint: StringName) -> BoatSpec:
	var s: BoatSpec = BoatSpec.new()
	s.id = StringName("ship_%s" % paint)
	s.length_m = LENGTH
	s.beam_m = BEAM
	s.draft_m = 4.5
	s.freeboard_m = DECK_Y
	s.sheer_m = 2.6
	s.deck_y = DECK_Y
	s.bow_start = 0.74
	s.bow_power = 2.1
	s.stem_rake_m = 6.0
	s.stern_share = 0.86
	s.hull_paint = paint
	s.stripe_paint = paint
	s.bottom_paint = &"hull_red_ship"
	s.deck_paint = &"deck_green"
	return s


func _ready() -> void:
	add_to_group(GROUP)
	process_physics_priority = -60
	var spec: BoatSpec = get_spec(hull_paint)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Hull"
	mi.mesh = _mesh(spec)
	add_child(mi)
	if loaded:
		var cargo: MeshInstance3D = MeshInstance3D.new()
		cargo.name = "Cargo"
		cargo.mesh = _cargo_mesh()
		add_child(cargo)
	body = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	body.collision_mask = 0
	add_child(body)
	_collision(spec)
	ride = RideFrame.new()
	ride.name = "Ride"
	ride.body = self
	ride.bounds = AABB(Vector3(-BEAM * 0.5 - 0.5, DECK_Y - 0.4, -LENGTH * 0.5), Vector3(BEAM + 1.0, 24.0, LENGTH))
	add_child(ride)
	for side: float in [1.0, -1.0]:
		_text(tr(name_key), Vector3(side * (BoatHull.half_at(spec, 0.86, 5.0) + 0.1), 5.0, BoatHull.station_z(spec, 0.86, 5.0)), side, 1.5, spec)
	var stern: Label3D = _label(tr(name_key), 1.2)
	stern.position = Vector3(0.0, 4.2, -LENGTH * 0.5 - 0.06)
	stern.rotation.y = PI
	add_child(stern)
	audio = SpecialAudio.new()
	audio.position = Vector3(0.0, 8.0, -36.0)
	add_child(audio)
	audio.add_sound(&"diesel", "boat_diesel_idle", Constants.BUS_VEHICLES, 22.0, 260.0, -2.0)
	audio.add_sound(&"horn", "ship_horn", Constants.BUS_SFX, 90.0, 1500.0, 2.0)
	audio.add_sound(&"creak", "rope_creak", Constants.BUS_AMBIENCE, 8.0, 60.0, -8.0)
	_foam = _bow_foam()
	_at = position
	_yaw = rotation.y


static func _label(text: String, height: float) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font = UIManager.get_font(&"ui_black")
	l.font_size = 96
	l.pixel_size = height / 96.0
	l.outline_size = 0
	l.modulate = Color(0.86, 0.86, 0.82)
	l.shaded = true
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return l


func _text(text: String, at: Vector3, side: float, height: float, spec: BoatSpec) -> void:
	var l: Label3D = _label(text, height)
	var turn: float = atan2(BoatHull.half_at(spec, 0.82, 5.0) - BoatHull.half_at(spec, 0.9, 5.0), 0.08 * LENGTH)
	l.position = at + Vector3(side * 0.12, 0.0, 0.0)
	l.rotation = Vector3(0.12, side * (PI * 0.5 - turn), 0.0)
	l.rotation_order = EULER_ORDER_YXZ
	add_child(l)


static func _b(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _mesh(spec: BoatSpec) -> ArrayMesh:
	var key: StringName = StringName("cargo_%s" % spec.hull_paint)
	var cached: Variant = VehicleCache.get_value(key)
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	BoatHull.add_hull(kit, spec, 0.0, 0.0)
	_fittings(kit, spec)
	_house(kit)
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(key, mesh)
	return mesh


## Bulwarks, rails, hatches, two deck cranes, mast, winches, anchors, bollards.
static func _fittings(kit: SpecialMeshKit, spec: BoatSpec) -> void:
	for side: float in [1.0, -1.0]:
		var last: Vector3 = Vector3.ZERO
		for i: int in 25:
			var t: float = float(i) / 24.0 * 0.985
			var p: Vector3 = Vector3(side * (spec.beam_m * 0.5 * BoatHull.width_share(spec, t) - 0.08), BoatHull.rim_y(spec, t), BoatHull.station_z(spec, t, BoatHull.rim_y(spec, t)))
			kit.add_box(&"steel", Vector3(0.06, 1.1, 0.06), Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.55))
			if i > 0:
				if t > 0.8:
					kit.add_panel(spec.hull_paint, last, last + Vector3.UP * 1.05, p + Vector3.UP * 1.05, p, Vector3(side, 0.0, 0.0))
					kit.add_panel(&"cabin_white", last, last + Vector3.UP * 1.05, p + Vector3.UP * 1.05, p, Vector3(-side, 0.0, 0.0))
				else:
					for y: float in [0.4, 0.75, 1.1]:
						kit.add_tube(&"steel", PackedVector3Array([last + Vector3.UP * y, p + Vector3.UP * y]), 0.022, 4)
			last = p
		# Anchor in its pocket.
		var ax: float = BoatHull.half_at(spec, 0.93, 5.4)
		var az: float = BoatHull.station_z(spec, 0.93, 5.4)
		kit.add_box(&"steel_dark", Vector3(0.2, 1.5, 0.3), _b(side * (ax + 0.1), 4.9, az))
		kit.add_box(&"steel_dark", Vector3(0.22, 0.3, 1.5), _b(side * (ax + 0.1), 4.25, az))
		for t: float in [0.06, 0.3, 0.6, 0.84]:
			var bz: float = (t - 0.5) * LENGTH
			var bx: float = side * (spec.beam_m * 0.5 * BoatHull.width_share(spec, t) - 0.7)
			for q: float in [-0.3, 0.3]:
				kit.add_cylinder(&"steel_dark", 0.16, 0.7, _b(bx, BoatHull.rim_y(spec, t) + 0.35, bz + q), 10)
	for z: float in [-13.0, 7.0, 25.0]:
		kit.add_box(&"box_brown", Vector3(10.2, 1.1, 14.5), _b(0.0, DECK_Y + 0.55, z))
		kit.add_box(&"hull_grey", Vector3(10.5, 0.22, 14.8), _b(0.0, DECK_Y + 1.2, z))
		for k: int in 5:
			kit.add_box(&"steel_dark", Vector3(10.6, 0.08, 0.16), _b(0.0, DECK_Y + 1.33, z - 6.0 + 3.0 * float(k)))
	for z: float in [-3.0, 16.0]:
		# Deck crane: pedestal, cab, jib resting forward.
		kit.add_cylinder(&"box_yellow", 0.95, 9.0, _b(0.0, DECK_Y + 4.5, z), 16)
		kit.add_box(&"box_yellow", Vector3(2.4, 2.6, 2.8), _b(0.0, DECK_Y + 10.2, z))
		kit.add_box(&"glass", Vector3(1.4, 1.0, 0.05), _b(0.0, DECK_Y + 10.4, z + 1.43))
		for side: float in [-0.55, 0.55]:
			kit.add_tube(&"box_yellow", PackedVector3Array([Vector3(side, DECK_Y + 9.4, z + 1.3), Vector3(side * 0.5, DECK_Y + 13.8, z + 15.0)]), 0.16, 8)
			for k: int in 7:
				var u: float = (float(k) + 0.5) / 7.0
				kit.add_box(&"box_yellow", Vector3(1.0 * (1.0 - u * 0.5), 0.1, 0.1), _b(0.0, lerpf(DECK_Y + 9.4, DECK_Y + 13.8, u), lerpf(z + 1.3, z + 15.0, u)))
		kit.add_tube(&"cable", PackedVector3Array([Vector3(0.0, DECK_Y + 13.7, z + 14.9), Vector3(0.0, DECK_Y + 3.0, z + 14.9)]), 0.04, 4)
	kit.add_cylinder(&"cabin_white", 0.35, 12.0, _b(0.0, 13.5, 41.0), 12)
	kit.add_box(&"cabin_white", Vector3(4.0, 0.2, 0.3), _b(0.0, 17.0, 41.0))
	kit.add_box(&"nav_white", Vector3(0.25, 0.25, 0.25), _b(0.0, 19.6, 41.0))
	for x: float in [-2.2, 2.2]:
		kit.add_cylinder(&"hull_grey", 0.7, 1.6, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 8.9, 37.5)), 14)


## The white superstructure aft: five floors, bridge with wings, funnel, lifeboats, outside stairs.
static func _house(kit: SpecialMeshKit) -> void:
	var z: float = HOUSE_Z
	for f: int in 5:
		var y: float = DECK_Y + 2.75 * float(f)
		var w: float = 13.4 - 0.7 * float(f)
		var d: float = 11.5 - 0.9 * float(f)
		if f == 4:
			w = 12.0
			d = 6.2
		var cz: float = z + 5.75 - d * 0.5
		kit.add_box(&"cabin_white", Vector3(w, 2.7, d), _b(0.0, y + 1.35, cz))
		kit.add_box(&"deck_grey", Vector3(w + 1.6, 0.12, d + 1.4), _b(0.0, y + 2.74, cz))
		if f < 4:
			for i: int in 6:
				var x: float = -w * 0.5 + w * (float(i) + 0.5) / 6.0
				kit.add_cylinder(&"window_warm", 0.22, 0.06, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, y + 1.7, cz + d * 0.5)), 14)
				kit.add_cylinder(&"steel", 0.28, 0.04, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, y + 1.7, cz + d * 0.5)), 14)
			for side: float in [-1.0, 1.0]:
				for i: int in 4:
					kit.add_cylinder(&"window_warm", 0.22, 0.06, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(side * w * 0.5, y + 1.7, cz - d * 0.5 + d * (float(i) + 0.5) / 4.0)), 14)
				_rail(kit, Vector3(side * (w * 0.5 + 0.75), y + 2.8, cz - d * 0.5 - 0.6), Vector3(side * (w * 0.5 + 0.75), y + 2.8, cz + d * 0.5 + 0.6))
				# Outside stairs zigzag up the sides.
				var up: float = 1.0 if f % 2 == 0 else -1.0
				for k: int in 11:
					var u: float = (float(k) + 0.5) / 11.0
					kit.add_box(&"steel", Vector3(0.75, 0.05, 0.26), _b(side * (w * 0.5 + 0.42), y + 2.78 * u, cz + up * (-1.9 + 3.8 * u)))
	# Bridge windows all round, wings to the sides of the ship.
	var by: float = DECK_Y + 11.0
	var bz: float = z + 5.75 - 3.1
	kit.add_box(&"glass", Vector3(12.06, 0.95, 6.26), _b(0.0, by + 1.7, bz))
	for i: int in 9:
		kit.add_box(&"cabin_white", Vector3(0.14, 0.97, 6.32), _b(-6.0 + 1.5 * float(i), by + 1.7, bz))
	kit.add_box(&"cabin_white", Vector3(BEAM - 0.2, 0.16, 2.2), _b(0.0, by - 0.05, bz + 1.6))
	for side: float in [-1.0, 1.0]:
		_rail(kit, Vector3(side * (BEAM * 0.5 - 0.15), by, bz + 0.5), Vector3(side * (BEAM * 0.5 - 0.15), by, bz + 2.7))
		_rail(kit, Vector3(side * 6.2, by, bz + 2.7), Vector3(side * (BEAM * 0.5 - 0.15), by, bz + 2.7))
		kit.add_box(&"nav_red" if side > 0.0 else &"nav_green", Vector3(0.2, 0.3, 0.4), _b(side * (BEAM * 0.5 - 0.1), by + 0.6, bz + 1.6))
		# Lifeboat on its davits.
		kit.add_ellipsoid(&"orange_life", Vector3(side * 7.5, DECK_Y + 6.8, z - 2.2), Vector3(1.05, 1.0, 3.2), 14, 8)
		for q: float in [-2.0, 2.0]:
			kit.add_tube(&"cabin_white", PackedVector3Array([Vector3(side * 6.3, DECK_Y + 5.6, z - 2.2 + q), Vector3(side * 6.5, DECK_Y + 8.4, z - 2.2 + q), Vector3(side * 7.5, DECK_Y + 8.7, z - 2.2 + q)]), 0.12, 6)
	kit.add_box(&"cabin_white", Vector3(3.6, 5.6, 3.6), _b(0.0, DECK_Y + 11.0, z - 4.2))
	kit.add_box(&"stripe_blue", Vector3(3.66, 1.6, 3.66), _b(0.0, DECK_Y + 12.4, z - 4.2))
	for x: float in [-0.7, 0.7]:
		kit.add_cylinder(&"steel_dark", 0.35, 1.4, _b(x, DECK_Y + 14.4, z - 4.2), 12)
	kit.add_cylinder(&"cabin_white", 0.22, 7.0, _b(0.0, DECK_Y + 17.0, bz), 10)
	kit.add_box(&"cabin_white", Vector3(4.2, 0.3, 0.35), _b(0.0, DECK_Y + 17.6, bz))
	kit.add_box(&"nav_white", Vector3(0.25, 0.25, 0.25), _b(0.0, DECK_Y + 20.6, bz))
	# Doors on deck level: starboard side toward the quay and to the hold.
	for d: Vector3 in [Vector3(-6.73, DECK_Y, z + 1.5), Vector3(6.73, DECK_Y, z + 1.5)]:
		kit.add_box(&"hull_blue_old", Vector3(0.1, 2.05, 1.05), _b(d.x, d.y + 1.05, d.z))
		kit.add_cylinder(&"window_warm", 0.16, 0.12, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(d.x, d.y + 1.6, d.z)), 12)


static func _rail(kit: SpecialMeshKit, a: Vector3, b: Vector3) -> void:
	var n: int = maxi(1, int(a.distance_to(b) / 1.8))
	for i: int in n + 1:
		kit.add_box(&"steel", Vector3(0.05, 1.05, 0.05), Transform3D(Basis.IDENTITY, a.lerp(b, float(i) / float(n)) + Vector3.UP * 0.52))
	for y: float in [0.55, 1.05]:
		kit.add_tube(&"steel", PackedVector3Array([a + Vector3.UP * y, b + Vector3.UP * y]), 0.022, 4)


## Containers on the hatches: stacks of one to three, colours from the freight cars.
static func _cargo_mesh() -> ArrayMesh:
	var cached: Variant = VehicleCache.get_value(&"cargo_load")
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4471
	var paints: Array[StringName] = [&"hull_blue_old", &"box_brown", &"hull_green_old", &"box_yellow", &"box_grey", &"hull_red_ship"]
	for h: int in 3:
		var hz: float = [-13.0, 7.0, 25.0][h]
		for col: int in 4:
			for row: int in 2:
				for level: int in rng.randi_range(1, 3):
					var at: Vector3 = Vector3(-3.75 + 2.5 * float(col), DECK_Y + 1.3 + 1.3 + 2.6 * float(level), hz - 3.2 + 6.4 * float(row))
					var paint: StringName = paints[rng.randi() % paints.size()]
					kit.add_box(paint, Vector3(2.4, 2.56, 6.1), Transform3D(Basis.IDENTITY, at))
					for side: float in [-1.0, 1.0]:
						for k: int in 9:
							kit.add_box(paint, Vector3(0.06, 2.3, 0.2), Transform3D(Basis.IDENTITY, at + Vector3(side * 1.21, 0.0, -2.7 + 0.675 * float(k))))
	var mesh: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(&"cargo_load", mesh)
	return mesh


func _collision(spec: BoatSpec) -> void:
	BoatHull.add_collision(body, spec, 0.0, 1.0)
	for z: float in [-13.0, 7.0, 25.0]:
		BoatHull.add_box(body, Vector3(0.0, DECK_Y + 0.65, z), Vector3(10.5, 1.35, 14.8), "Hatch")
		if loaded:
			BoatHull.add_box(body, Vector3(0.0, DECK_Y + 3.9, z), Vector3(9.9, 5.2, 12.6), "Containers")
	for z: float in [-3.0, 16.0]:
		BoatHull.add_box(body, Vector3(0.0, DECK_Y + 5.0, z), Vector3(1.9, 10.0, 1.9), "Crane")
	var z0: float = HOUSE_Z
	for f: int in 5:
		var w: float = 13.4 - 0.7 * float(f) if f < 4 else 12.0
		var d: float = 11.5 - 0.9 * float(f) if f < 4 else 6.2
		var cz: float = z0 + 5.75 - d * 0.5
		BoatHull.add_box(body, Vector3(0.0, DECK_Y + 2.75 * float(f) + 1.38, cz), Vector3(w, 2.75, d), "House")
		BoatHull.add_box(body, Vector3(0.0, DECK_Y + 2.75 * float(f) + 2.72, cz), Vector3(w + 1.6, 0.12, d + 1.4), "Walk")
	# The raised bow.
	for k: int in 3:
		var t: float = 0.84 + 0.045 * float(k)
		BoatHull.add_box(body, Vector3(0.0, (DECK_Y + BoatHull.rim_y(spec, t)) * 0.5, (t - 0.5) * LENGTH), Vector3(spec.beam_m * BoatHull.width_share(spec, t), BoatHull.rim_y(spec, t) - DECK_Y, 0.045 * LENGTH), "Bow")


func _bow_foam() -> MeshInstance3D:
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var spec: BoatSpec = get_spec(hull_paint)
	for side: float in [1.0, -1.0]:
		var last: Vector3 = Vector3(0.0, 0.25, BoatHull.station_z(spec, 1.0, 0.0) + 0.4)
		for i: int in 8:
			var t: float = 1.0 - float(i + 1) * 0.045
			var p: Vector3 = Vector3(side * (BoatHull.half_at(spec, t, 0.0) + 0.5), 0.12, BoatHull.station_z(spec, t, 0.0))
			kit.add_panel(&"white_life", last, p, p + Vector3(side * (0.5 + 0.35 * float(i)), -0.3, -1.0), last + Vector3(side * (0.3 + 0.35 * float(i)), -0.3, -1.0), Vector3.UP)
			last = p
	var mi: MeshInstance3D = SpecialMaterials.commit(kit, "Foam", false)
	mi.visible = false
	add_child(mi)
	return mi


# ------------------------------------------------------------------------------------------------- moving
## Lies at a berth: [param at] on the waterline amidships.
func berth(at: Vector3, yaw: float) -> void:
	_path = PackedVector3Array()
	speed = 0.0
	_at = at
	_yaw = yaw
	_move()


## Sails along [param points]; slows down at the last one. Ships need a lot of room.
func sail(points: PackedVector3Array, max_mps: float = MAX_MPS) -> void:
	_path = points
	_path_i = 0
	_wanted = max_mps


func blow_horn() -> void:
	audio.play(&"horn")


func is_moving() -> bool:
	return speed > 0.05


## Some places of the ship (world): gangway (starboard side, deck level), bow, stern, bridge_wing, door, deck.
func get_point(id: StringName) -> Vector3:
	var local: Dictionary[StringName, Vector3] = {
		&"gangway": Vector3(-BEAM * 0.5 + 0.8, DECK_Y + 0.05, -22.0), &"bow": Vector3(0.0, DECK_Y + 2.0, 44.0),
		&"stern": Vector3(0.0, DECK_Y + 0.05, -48.0), &"bridge_wing": Vector3(-7.0, DECK_Y + 11.1, HOUSE_Z + 4.2),
		&"door": Vector3(-7.4, DECK_Y + 0.05, HOUSE_Z + 1.5), &"deck": Vector3(-6.6, DECK_Y + 0.05, 7.0),
	}
	return global_transform * local.get(id, local[&"deck"])


func _physics_process(delta: float) -> void:
	_t += delta
	if _path_i < _path.size():
		var to: Vector3 = _path[_path_i] - _at
		to.y = 0.0
		var last: bool = _path_i == _path.size() - 1
		var want: float = minf(_wanted, sqrt(2.0 * ACCEL * to.length())) if last else _wanted
		speed = move_toward(speed, want, ACCEL * delta)
		var turn: float = wrapf(atan2(to.x, to.z) - _yaw, -PI, PI)
		_yaw += clampf(turn * 0.5, -1.0, 1.0) * TURN_RATE * delta * clampf(speed / 2.0, 0.0, 1.0)
		_at += Vector3(sin(_yaw), 0.0, cos(_yaw)) * speed * delta
		if to.length() < (1.0 if last else 14.0) or (last and speed < 0.06 and to.length() < 5.0):
			passed_point.emit(_path_i)
			_path_i += 1
			if last:
				arrived.emit()
	elif speed > 0.0:
		speed = move_toward(speed, 0.0, ACCEL * delta)
		_at += Vector3(sin(_yaw), 0.0, cos(_yaw)) * speed * delta
	_move()
	audio.set_loop(&"diesel", 0.5 + 0.5 * clampf(speed / MAX_MPS, 0.0, 1.0), 0.5 + 0.1 * speed / MAX_MPS)
	_foam.visible = speed > 1.2


func _move() -> void:
	var bob: float = sin(_t * 0.45) * BOB_M * (1.0 + SpecialWeather.get_wave_height_m())
	var roll: float = sin(_t * 0.31) * 0.004 * (1.0 + SpecialWeather.get_wave_height_m())
	global_transform = Transform3D(Basis(Vector3.UP, _yaw) * Basis(Vector3.BACK, roll), Vector3(_at.x, _at.y + bob, _at.z))

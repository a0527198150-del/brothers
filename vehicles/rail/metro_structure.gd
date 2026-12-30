class_name MetroStructure
extends Node3D
## Everything the red line runs on that no other builder makes: the green viaduct over the market streets and Street 12
## (over Cypress Avenue the district generator draws it), the sloping concrete portal at Street 1, the double-track
## tunnel with its walkways, lamps and the service room, and the stations. Pieces of 50 m near the viewer; from far
## a simple shape of the viaduct. A station hall built by somebody else takes over with [method register_hall].

signal street_door_used(station: StringName, person: Node3D, to_street: bool)

const PIECE_M: float = 50.0
## Length of one straight piece of tube or deck.
const TUBE_M: float = 5.0
const NEAR_M: float = 150.0
## Next piece after this long while some are missing.
const BUSY_S: float = 0.12
const FREE_M: float = 215.0
const NEAR_BELOW_M: float = 130.0
const FAR_PIECES: int = 4
const FAR_VIEW_M: float = 900.0
const COLUMN_STEP_M: float = 15.0
const COLUMN_X: float = 7.55
const DECK_HALF: float = 4.25
const WALL_X: float = 4.75
const ROOF_IN: float = 4.5
const WALK_X: float = 3.55
const WALK_Y: float = 0.95
const LAMP_STEP_M: float = 12.0
const HOOD_FROM_Y: float = 4.6
## The baked deck over Cypress Avenue.
const BAKED_X: float = 1300.0
const BAKED_Z: Vector2 = Vector2(1500.0, 2500.0)

enum Part { BAKED, VIADUCT, RAMP, TUNNEL }

var track: RailTrack = null
var halls: Dictionary[StringName, Node3D] = {}
var stations: Dictionary[StringName, MetroStationNode] = {}
var _pieces: Dictionary[int, Node3D] = {}
var _far: Array[MeshInstance3D] = []
var _timer_s: float = 0.0
var _room_kit: SpecialMeshKit = null
var _baked: Dictionary[int, bool] = {}


func _ready() -> void:
	name = "MetroStructure"
	track = MetroPlan.center_line()
	_build_far()


func _process(delta: float) -> void:
	_timer_s -= delta
	if _timer_s > 0.0:
		return
	_timer_s = 0.4
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		update_view(camera.global_position)


## Builds one missing piece near [param viewer] (or all of them) and frees far ones.
func update_view(viewer: Vector3, all: bool = false) -> void:
	var built: bool = false
	for id: StringName in MetroPlan.STATIONS.keys():
		var at: Vector3 = MetroPlan.get_platform(id, 1).origin
		var dist: float = viewer.distance_to(at)
		if halls.has(id):
			continue
		var wanted: bool = dist < NEAR_M + 25.0
		if wanted and not stations.has(id) and (all or not built):
			stations[id] = MetroStationNode.create(id)
			stations[id].street_door_used.connect(func(person: Node3D, to_street: bool) -> void: street_door_used.emit(id, person, to_street))
			add_child(stations[id])
			built = true
		elif dist > FREE_M + 25.0 and stations.has(id):
			stations[id].queue_free()
			stations.erase(id)
	for i: int in int(ceilf(track.length / PIECE_M)):
		if _is_baked(i):
			continue
		var mid: Vector3 = track.sample((float(i) + 0.5) * PIECE_M)
		var d: float = viewer.distance_to(mid)
		var near: bool = d < (NEAR_M if mid.y > -3.0 else NEAR_BELOW_M) and _sees(viewer, mid, d)
		if near and not _pieces.has(i) and (all or not built):
			_pieces[i] = _build(i)
			add_child(_pieces[i])
			built = true
		elif d > FREE_M and _pieces.has(i):
			_pieces[i].queue_free()
			_pieces.erase(i)
	if built:
		_timer_s = BUSY_S
	_update_caps()
	for f: int in _far.size():
		if _far[f] != null:
			var full: bool = true
			for k: int in FAR_PIECES:
				full = full and (_pieces.has(f * FAR_PIECES + k) or _is_baked(f * FAR_PIECES + k) or (f * FAR_PIECES + k) * PIECE_M >= track.length)
			_far[f].visible = not full


## Pieces that lie on the district's own deck only: nothing to build.
func _is_baked(index: int) -> bool:
	if not _baked.has(index):
		var baked: bool = true
		for k: int in 6:
			baked = baked and part_at(minf((float(index) + float(k) / 5.0) * PIECE_M, track.length)) == Part.BAKED
		_baked[index] = baked
	return _baked[index]


## From the street one doesn't see the tunnel, from the tunnel not the street.
static func _sees(viewer: Vector3, mid: Vector3, d: float) -> bool:
	return d < 45.0 or (viewer.y < -2.0) == (mid.y < -7.5) or (mid.y > -9.0 and mid.y < 2.0)


## Another builder's hall for [param station]: platforms at MetroPlan.get_platform(); the default one goes away.
func register_hall(station: StringName, hall: Node3D) -> void:
	halls[station] = hall
	if stations.has(station):
		stations[station].queue_free()
		stations.erase(station)


func part_at(s: float) -> Part:
	var p: Vector3 = track.sample(s)
	if absf(p.x - BAKED_X) < 0.3 and p.z > BAKED_Z.x and p.z < BAKED_Z.y and p.y > 8.0:
		return Part.BAKED
	if p.y > HOOD_FROM_Y:
		return Part.VIADUCT
	if p.y > -ROOF_IN - 0.5:
		return Part.RAMP
	return Part.TUNNEL


static func _in_station_low(p: Vector3) -> StringName:
	for id: StringName in [MetroPlan.CENTRAL_SQUARE, MetroPlan.CITY_HALL]:
		var at: Vector3 = MetroPlan.STATIONS[id]["at"]
		if absf(p.z - at.z) < MetroPlan.PLATFORM_LENGTH_M * 0.5 and absf(p.x - at.x) < 3.0 and p.y < -5.0:
			return id
	return &""


func _build(index: int) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Piece%d" % index
	var steel: SpecialMeshKit = SpecialMeshKit.new()
	var tube: SpecialMeshKit = SpecialMeshKit.new()
	_room_kit = SpecialMeshKit.new()
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.collision_mask = 0
	root.add_child(body)
	var s: float = float(index) * PIECE_M
	var end: float = minf(s + PIECE_M, track.length)
	while s < end - 0.01:
		var step: float = 2.5 if absf(track.curvature(s + 1.0)) > 0.004 else TUBE_M
		var e: float = minf(s + step, end)
		match part_at((s + e) * 0.5):
			Part.VIADUCT:
				_deck(steel, body, s, e)
			Part.RAMP:
				_tunnel(tube, body, s, e)
				_hood(steel, body, s, e)
			Part.TUNNEL:
				_tunnel(tube, body, s, e)
		s = e
	for k: int in range(int(ceilf(float(index) * PIECE_M / COLUMN_STEP_M)), int(ceilf(end / COLUMN_STEP_M))):
		var at: float = _column_place(float(k) * COLUMN_STEP_M)
		if at >= 0.0 and part_at(at) == Part.VIADUCT:
			_columns(steel, body, at)
	if not steel.is_empty():
		root.add_child(SpecialMaterials.commit(steel, "Outside"))
	if not tube.is_empty():
		root.add_child(RailInterior.commit(tube, "Tunnel", &"tunnel"))
		# Dark end where the next piece isn't built (yet).
		for e: int in 2:
			root.add_child(_cap(float(index) * PIECE_M if e == 0 else end, e))
	if not _room_kit.is_empty():
		root.add_child(RailInterior.commit(_room_kit, "Room", &"room"))
	return root


func _cap(s: float, e: int) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(WALL_X * 2.0 + 8.0, 6.4)
	var mat: Variant = VehicleCache.get_value(&"metro_cap")
	if not mat is StandardMaterial3D:
		mat = StandardMaterial3D.new()
		(mat as StandardMaterial3D).albedo_color = Color(0.012, 0.012, 0.014)
		(mat as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		(mat as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		(mat as StandardMaterial3D).albedo_color = Color(0.02, 0.02, 0.022)
		VehicleCache.set_value(&"metro_cap", mat)
	quad.material = mat
	var cap: MeshInstance3D = MeshInstance3D.new()
	cap.name = "Cap%d" % e
	cap.mesh = quad
	cap.transform = track.get_transform(s) * _at(0.0, 2.1)
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return cap


func _update_caps() -> void:
	for i: int in _pieces.keys():
		for e: int in 2:
			var cap: Node3D = _pieces[i].get_node_or_null("Cap%d" % e) as Node3D
			if cap != null:
				var neighbour: int = i + (1 if e == 1 else -1)
				cap.visible = not _pieces.has(neighbour) and track.sample(float(i + e) * PIECE_M).y < -ROOF_IN


## Moves a column out of a street crossing (-1 = no room: the girders carry over).
func _column_place(s: float) -> float:
	for shift: float in [0.0, 3.0, -3.0, 6.0, -6.0]:
		var p: Vector3 = track.sample(clampf(s + shift, 0.0, track.length))
		var t: Vector3 = track.tangent(clampf(s + shift, 0.0, track.length))
		var free: bool = true
		if absf(track.curvature(clampf(s + shift, 0.0, track.length))) > 0.004:
			free = false
		var streets: Array[float] = MetroPlan.CROSS_STREETS_X if absf(t.x) > 0.7 else MetroPlan.CROSS_STREETS_Z
		for c: float in streets:
			if absf((p.x if absf(t.x) > 0.7 else p.z) - c) < MetroPlan.CROSS_HALF_M and p.z > 1530.0:
				free = false
		if free:
			return clampf(s + shift, 0.0, track.length)
	return -1.0


# ------------------------------------------------------------------------------------------------- viaduct
func _mid(a: float, b: float) -> Transform3D:
	var pa: Vector3 = track.sample(a)
	var pb: Vector3 = track.sample(b)
	var f: Vector3 = (pb - pa).normalized()
	var left: Vector3 = Vector3.UP.cross(f).normalized()
	return Transform3D(Basis(left, f.cross(left), f), (pa + pb) * 0.5)


static func _at(x: float, y: float, z: float = 0.0) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


func _deck(kit: SpecialMeshKit, body: StaticBody3D, a: float, b: float) -> void:
	var m: Transform3D = _mid(a, b)
	var l: float = track.sample(a).distance_to(track.sample(b))
	var over: float = l + (0.5 if absf(track.curvature(a + 0.5)) > 0.004 else 0.02)
	for side: float in [-1.0, 1.0]:
		var x: float = side * 3.8
		kit.add_box(&"steel_green", Vector3(0.1, 1.6, over), m * _at(x, -1.04))
		kit.add_box(&"steel_green", Vector3(0.5, 0.06, over), m * _at(x, -0.24))
		kit.add_box(&"steel_green", Vector3(0.5, 0.06, over), m * _at(x, -1.84))
		for z: float in [-0.25, 0.25]:
			kit.add_box(&"steel_green", Vector3(0.07, 1.5, 0.09), m * _at(x + side * 0.08, -1.04, z * l))
		kit.add_box(&"steel_green", Vector3(0.06, 0.06, over), m * _at(side * DECK_HALF, 0.76))
		kit.add_box(&"steel_green", Vector3(0.04, 0.04, over), m * _at(side * DECK_HALF, 0.3))
		for z: float in [-0.25, 0.25]:
			kit.add_box(&"steel_green", Vector3(0.06, 1.0, 0.06), m * _at(side * DECK_HALF, 0.28, z * l))
	kit.add_box(&"steel_dark", Vector3(DECK_HALF * 2.0, 0.08, over), m * _at(0.0, -0.24))
	_rails(kit, m, l, over)
	BoatHull.add_box(body, Vector3.ZERO, Vector3(DECK_HALF * 2.0 + 0.2, 0.3, over), "Deck").transform = m * _at(0.0, -0.35)
	for side: float in [-1.0, 1.0]:
		BoatHull.add_box(body, Vector3.ZERO, Vector3(0.1, 1.1, over), "Rail").transform = m * _at(side * DECK_HALF, 0.3)


## Two tracks: rails and sleepers.
static func _rails(kit: SpecialMeshKit, m: Transform3D, l: float, over: float) -> void:
	for tx: float in [-RailNumbers.METRO_TRACK_HALF_GAP_M, RailNumbers.METRO_TRACK_HALF_GAP_M]:
		for r: float in [-RailStructure.RAIL_HALF, RailStructure.RAIL_HALF]:
			kit.add_box(&"wheel_rim", Vector3(0.08, 0.12, over), m * _at(tx + r, -0.06))
		var n: int = maxi(1, int(l / 0.85))
		for i: int in n:
			kit.add_box(&"wood_dark", Vector3(2.2, 0.1, 0.22), m * _at(tx, -0.16, l * ((float(i) + 0.5) / float(n) - 0.5)))
	# Third rail with its cover, in the middle.
	kit.add_box(&"canvas", Vector3(0.16, 0.05, over), m * _at(0.0, 0.1))
	kit.add_box(&"steel_dark", Vector3(0.08, 0.2, over), m * _at(0.0, -0.05))


func _columns(kit: SpecialMeshKit, body: StaticBody3D, s: float) -> void:
	var x: Transform3D = track.get_transform(s)
	var yaw: Basis = Basis(Vector3.UP, atan2(x.basis.z.x, x.basis.z.z))
	var foot: Transform3D = Transform3D(yaw, Vector3(x.origin.x, 0.0, x.origin.z))
	var top: float = x.origin.y - 1.86
	# The portal's ramp has no sidewalks: narrow bents there.
	var half: float = COLUMN_X if x.origin.z > 1530.0 else 3.9
	kit.add_box(&"steel_green", Vector3(half * 2.0 + 0.7, 0.7, 0.45), foot * _at(0.0, top - 0.35))
	kit.add_box(&"steel_green", Vector3(half * 2.0 + 0.7, 0.05, 0.62), foot * _at(0.0, top - 0.72))
	for side: float in [-1.0, 1.0]:
		var h: float = top - 0.7
		kit.add_box(&"steel_green", Vector3(0.12, h, 0.44), foot * _at(side * half, h * 0.5))
		for q: float in [-0.21, 0.21]:
			kit.add_box(&"steel_green", Vector3(0.06, h, 0.5), foot * _at(side * half + q, h * 0.5))
		kit.add_box(&"concrete", Vector3(0.85, 0.34, 0.85), foot * _at(side * half, 0.15))
		kit.add_box(&"steel_green", Vector3(1.9, 0.12, 0.1), foot * (_at(side * (half - 0.75), top - 1.45) * Transform3D(Basis(Vector3.BACK, -side * 0.72), Vector3.ZERO)))
		BoatHull.add_box(body, Vector3.ZERO, Vector3(0.6, h, 0.6), "Column").transform = foot * _at(side * half, h * 0.5)


## Seen from far: deck and columns as plain boxes, one mesh for 200 m.
func _build_far() -> void:
	var count: int = int(ceilf(track.length / (PIECE_M * float(FAR_PIECES))))
	for f: int in count:
		var kit: SpecialMeshKit = SpecialMeshKit.new()
		var s: float = float(f * FAR_PIECES) * PIECE_M
		var end: float = minf(s + PIECE_M * float(FAR_PIECES), track.length)
		while s < end - 0.1:
			var e: float = minf(s + 12.5, end)
			var part: Part = part_at((s + e) * 0.5)
			if part == Part.VIADUCT:
				var l: float = track.sample(s).distance_to(track.sample(e))
				kit.add_box(&"steel_green", Vector3(7.9, 1.55, l), _mid(s, e) * _at(0.0, -1.05))
				var p: Vector3 = track.sample(s)
				var c: float = _column_place(s)
				if c >= 0.0 and part_at(c) == Part.VIADUCT:
					p = track.sample(c)
					for side: float in [-1.0, 1.0]:
						var x: Vector3 = track.get_transform(c).basis.x
						var half: float = COLUMN_X if p.z > 1530.0 else 3.9
						kit.add_box(&"steel_green", Vector3(0.45, p.y - 1.9, 0.45), Transform3D(Basis.IDENTITY, Vector3(p.x, (p.y - 1.9) * 0.5, p.z) + x * side * half))
			elif part == Part.RAMP:
				var m: Transform3D = _mid(s, e)
				kit.add_box(&"concrete", Vector3(10.2, 5.4, 12.6), m * _at(0.0, 2.2))
			s = e
		if kit.is_empty():
			_far.append(null)
			continue
		var mi: MeshInstance3D = SpecialMaterials.commit(kit, "Far%d" % f, false)
		mi.visibility_range_end = FAR_VIEW_M
		add_child(mi)
		_far.append(mi)


# ------------------------------------------------------------------------------------------------- portal, tunnel
## Outside of the sloping portal: side walls down to the street, roof, a frame at its mouth.
func _hood(kit: SpecialMeshKit, body: StaticBody3D, a: float, b: float) -> void:
	var m: Transform3D = _mid(a, b)
	var l: float = track.sample(a).distance_to(track.sample(b)) + 0.04
	var y: float = m.origin.y
	for side: float in [-1.0, 1.0]:
		var top: float = y + ROOF_IN + 0.5
		var low: float = -0.3
		if top > low:
			var flat: Transform3D = Transform3D(Basis(m.basis.x, Vector3.UP, m.basis.x.cross(Vector3.UP)), Vector3(m.origin.x, 0.0, m.origin.z))
			kit.add_box(&"concrete", Vector3(0.35, top - low, l), flat * _at(side * (WALL_X + 0.2), (top + low) * 0.5))
			BoatHull.add_box(body, Vector3.ZERO, Vector3(0.4, top - low, l), "HoodWall").transform = flat * _at(side * (WALL_X + 0.2), (top + low) * 0.5)
			# Pilasters every piece, a cornice along the slope.
			kit.add_box(&"concrete_dark", Vector3(0.16, top - low, 0.5), flat * _at(side * (WALL_X + 0.44), (top + low) * 0.5))
		kit.add_box(&"concrete_dark", Vector3(0.6, 0.22, l), m * _at(side * (WALL_X + 0.2), ROOF_IN + 0.6))
	kit.add_box(&"concrete", Vector3(WALL_X * 2.0 + 0.5, 0.3, l), m * _at(0.0, ROOF_IN + 0.35))
	# It lies in the green strip by the river: grass on the roof, a vent now and then.
	kit.add_box(&"roof_grass", Vector3(WALL_X * 2.0 - 0.2, 0.12, l), m * _at(0.0, ROOF_IN + 0.52))
	if int(floorf(a / 18.0)) != int(floorf(b / 18.0)):
		kit.add_box(&"concrete", Vector3(1.9, 0.9, 1.9), m * _at(0.0, ROOF_IN + 0.95))
		kit.add_box(&"steel_dark", Vector3(1.92, 0.3, 1.5), m * _at(0.0, ROOF_IN + 1.1))
		kit.add_box(&"steel", Vector3(2.1, 0.1, 2.1), m * _at(0.0, ROOF_IN + 1.44))
	if part_at(a - 1.0) != Part.RAMP:
		# The mouth: thick frame with a warning stripe and the line's red disc.
		var w: float = WALL_X + 0.75
		for side: float in [-1.0, 1.0]:
			kit.add_box(&"concrete", Vector3(0.95, 10.6, 0.9), m * _at(side * (w - 0.1), 0.3, -l * 0.5 - 0.3))
			kit.add_box(&"paint_yellow", Vector3(0.1, 2.0, 0.92), m * _at(side * (w - 0.62), 1.6, -l * 0.5 - 0.31))
		kit.add_box(&"concrete", Vector3(w * 2.0 + 0.7, 1.3, 0.9), m * _at(0.0, ROOF_IN + 0.75, -l * 0.5 - 0.3))
		kit.add_cylinder(&"metro_red", 0.55, 0.12, m * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, ROOF_IN + 0.75, -l * 0.5 - 0.78)), 24)
		kit.add_box(&"white_life", Vector3(1.5, 0.2, 0.05), m * _at(0.0, ROOF_IN + 0.75, -l * 0.5 - 0.86))


func _tunnel(kit: SpecialMeshKit, body: StaticBody3D, a: float, b: float) -> void:
	var m: Transform3D = _mid(a, b)
	var l: float = track.sample(a).distance_to(track.sample(b))
	var over: float = l + (0.6 if absf(track.curvature(a + 0.5)) > 0.004 else 0.02)
	var station: StringName = _in_station_low(m.origin)
	kit.add_box(&"concrete_dark", Vector3(WALL_X * 2.0, 0.1, over), m * _at(0.0, -0.27))
	_rails(kit, m, l, over)
	BoatHull.add_box(body, Vector3.ZERO, Vector3(WALL_X * 2.0 + 1.0, 0.4, over), "Bed").transform = m * _at(0.0, -0.42)
	if station != &"":
		return
	var z0: float = -over * 0.5
	var z1: float = over * 0.5
	var service: bool = absf(m.origin.z - MetroPlan.SERVICE_ROOM_Z) < 1.3 or (l > 4.0 and absf(m.origin.z - MetroPlan.SERVICE_ROOM_Z) < 2.6)
	for side: float in [-1.0, 1.0]:
		var open: bool = service and side < 0.0
		var x: float = side * WALL_X
		var face: Vector3 = m.basis.x * -side
		if not open:
			kit.add_panel(&"concrete_dark", m * Vector3(x, -0.25, z0), m * Vector3(x, 3.3, z0), m * Vector3(x, 3.3, z1), m * Vector3(x, -0.25, z1), face)
		else:
			_service_room(kit, _room_kit, body, m, l)
		kit.add_panel(&"concrete_dark", m * Vector3(x, 3.3, z0), m * Vector3(side * 3.3, ROOF_IN, z0), m * Vector3(side * 3.3, ROOF_IN, z1), m * Vector3(x, 3.3, z1), face - Vector3.UP)
		# Walkway along the wall: top, face, edge line, hand rail, cables.
		kit.add_box(&"concrete", Vector3(WALL_X - WALK_X, 0.12, over), m * _at(side * (WALL_X + WALK_X) * 0.5, WALK_Y - 0.06))
		kit.add_panel(&"concrete_dark", m * Vector3(side * (WALK_X + 0.05), -0.25, z0), m * Vector3(side * (WALK_X + 0.05), WALK_Y, z0), m * Vector3(side * (WALK_X + 0.05), WALK_Y, z1), m * Vector3(side * (WALK_X + 0.05), -0.25, z1), face)
		kit.add_box(&"paint_yellow", Vector3(0.09, 0.012, over), m * _at(side * (WALK_X + 0.08), WALK_Y + 0.004))
		if not open:
			kit.add_box(&"steel", Vector3(0.035, 0.035, over), m * _at(side * (WALL_X - 0.07), WALK_Y + 1.0))
			for c: int in 4:
				kit.add_box(&"cable", Vector3(0.05, 0.04, over), m * _at(side * (WALL_X - 0.04), 2.35 + 0.09 * float(c)))
			BoatHull.add_box(body, Vector3.ZERO, Vector3(0.6, 5.0, over), "Wall").transform = m * _at(side * (WALL_X + 0.3), 2.2)
		BoatHull.add_box(body, Vector3.ZERO, Vector3(WALL_X - WALK_X, WALK_Y + 0.25, over), "Walk").transform = m * _at(side * (WALL_X + WALK_X) * 0.5, (WALK_Y - 0.25) * 0.5)
	kit.add_panel(&"concrete_dark", m * Vector3(-3.3, ROOF_IN, z0), m * Vector3(3.3, ROOF_IN, z0), m * Vector3(3.3, ROOF_IN, z1), m * Vector3(-3.3, ROOF_IN, z1), Vector3.DOWN)
	BoatHull.add_box(body, Vector3.ZERO, Vector3(WALL_X * 2.0, 0.4, over), "Roof").transform = m * _at(0.0, ROOF_IN + 0.2)
	# A rib of the lining, and steps from the track bed to the walkway now and then.
	for side: float in [-1.0, 1.0]:
		kit.add_box(&"concrete", Vector3(0.14, 2.4, 0.3), m * _at(side * (WALL_X - 0.03), 2.1, z0))
	kit.add_box(&"concrete", Vector3(6.6, 0.14, 0.3), m * _at(0.0, ROOF_IN - 0.05, z0))
	_tunnel_lamps(kit, a, b)
	if int(floorf(a / 40.0)) != int(floorf(b / 40.0)):
		for side: float in [-1.0, 1.0]:
			for i: int in 3:
				kit.add_box(&"concrete", Vector3(0.32, 0.28 * float(i + 1), 1.0), m * _at(side * (WALK_X - 0.75 + 0.3 * float(i)) , -0.25 + 0.14 * float(i + 1)))
				BoatHull.add_box(body, Vector3.ZERO, Vector3(0.32, 0.28 * float(i + 1), 1.0), "Step").transform = m * _at(side * (WALK_X - 0.75 + 0.3 * float(i)), -0.25 + 0.14 * float(i + 1))


## Lamps on both walls where the shader has its pools of light (world x or z divisible by 12).
func _tunnel_lamps(kit: SpecialMeshKit, a: float, b: float) -> void:
	var pa: Vector3 = track.sample(a)
	var pb: Vector3 = track.sample(b)
	var along_x: bool = absf(pb.x - pa.x) > absf(pb.z - pa.z)
	var u: float = pa.x if along_x else pa.z
	var v: float = pb.x if along_x else pb.z
	var first: float = ceilf(minf(u, v) / LAMP_STEP_M) * LAMP_STEP_M
	if first >= maxf(u, v) or absf(v - u) < 0.5:
		return
	var x: Transform3D = track.get_transform(lerpf(a, b, (first - u) / (v - u)))
	for side: float in [-1.0, 1.0]:
		kit.add_box(&"steel_dark", Vector3(0.1, 0.2, 0.85), x * _at(side * (WALL_X - 0.08), 2.98))
		kit.add_box(&"lamp_warm", Vector3(0.06, 0.12, 0.75), x * _at(side * (WALL_X - 0.14), 2.98))


## A room behind the wall: pump, switch boards, lockers, bench; one way in, one ladder shaft up (closed).
func _service_room(tube: SpecialMeshKit, kit: SpecialMeshKit, body: StaticBody3D, m: Transform3D, l: float) -> void:
	var f: Transform3D = m * Transform3D(Basis.IDENTITY, Vector3(-WALL_X, WALK_Y, 0.0))
	# Local: -X = into the room, floor at 0. Door 1.4 m wide.
	var depth: float = 5.5
	var half: float = 4.0
	for side: float in [-1.0, 1.0]:
		var w: float = l * 0.5 - 0.7
		if w > 0.05:
			tube.add_box(&"concrete_dark", Vector3(0.12, 3.6, w), f * _at(-0.06, 0.6, side * (0.7 + w * 0.5)))
			BoatHull.add_box(body, Vector3.ZERO, Vector3(0.4, 4.4, w), "DoorSide").transform = f * _at(-0.2, 1.0, side * (0.7 + w * 0.5))
		kit.add_box(&"paint_yellow", Vector3(0.14, 2.3, 0.1), f * _at(-0.05, 1.15, side * 0.72))
		kit.add_box(&"brick_tile", Vector3(depth, 3.0, 0.1), f * _at(-0.3 - depth * 0.5, 1.5, side * half))
		kit.add_box(&"brick_tile", Vector3(0.1, 3.0, half - 0.7), f * _at(-0.4, 1.5, side * (0.7 + (half - 0.7) * 0.5)))
		BoatHull.add_box(body, Vector3.ZERO, Vector3(depth, 3.4, 0.4), "RoomSide").transform = f * _at(-0.3 - depth * 0.5, 1.5, side * (half + 0.15))
		BoatHull.add_box(body, Vector3.ZERO, Vector3(0.3, 3.4, half - 0.7), "RoomFront").transform = f * _at(-0.35, 1.5, side * (0.7 + (half - 0.7) * 0.5))
	tube.add_box(&"concrete_dark", Vector3(0.12, 1.3, 1.6), f * _at(-0.06, 2.95))
	kit.add_box(&"brick_tile", Vector3(0.1, 0.75, 1.5), f * _at(-0.4, 2.65))
	kit.add_box(&"brick_tile", Vector3(0.1, 3.0, half * 2.0), f * _at(-0.3 - depth, 1.5))
	kit.add_box(&"concrete", Vector3(depth + 0.4, 0.1, half * 2.0), f * _at(-0.1 - depth * 0.5, -0.05))
	kit.add_box(&"concrete", Vector3(depth + 0.2, 0.1, half * 2.0), f * _at(-0.2 - depth * 0.5, 3.05))
	BoatHull.add_box(body, Vector3.ZERO, Vector3(depth + 0.8, 0.4, half * 2.0), "RoomFloor").transform = f * _at(-depth * 0.5, -0.2)
	BoatHull.add_box(body, Vector3.ZERO, Vector3(0.4, 3.4, half * 2.0), "RoomBack").transform = f * _at(-0.45 - depth, 1.5)
	BoatHull.add_box(body, Vector3.ZERO, Vector3(depth + 0.4, 0.4, half * 2.0), "RoomTop").transform = f * _at(-0.2 - depth * 0.5, 3.3)
	kit.add_box(&"strip_light", Vector3(2.4, 0.04, 0.14), f * _at(-3.0, 2.98))
	# Switch boards with little lamps, a pump with its pipes, lockers, a bench.
	for i: int in 3:
		kit.add_box(&"box_grey", Vector3(0.4, 1.9, 0.9), f * _at(-depth - 0.05, 0.95, -2.6 + 1.0 * float(i)))
		kit.add_box(&"nav_green" if i != 1 else &"nav_red", Vector3(0.03, 0.05, 0.05), f * _at(-depth + 0.16, 1.6, -2.75 + 1.0 * float(i)))
		kit.add_box(&"stripe_blue", Vector3(0.5, 1.9, 0.5), f * _at(-1.6 - 0.62 * float(i), 0.95, half - 0.32))
	kit.add_cylinder(&"stripe_blue", 0.42, 1.5, f * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-3.6, 0.6, -half + 1.1)), 16)
	kit.add_tube(&"steel", PackedVector3Array([f * Vector3(-3.6, 1.0, -half + 1.1), f * Vector3(-3.6, 2.6, -half + 1.1), f * Vector3(-0.6, 2.6, -half + 1.1)]), 0.07, 10)
	kit.add_box(&"wood_plank", Vector3(1.8, 0.06, 0.4), f * _at(-4.0, 0.45, half - 1.6))
	for q: float in [-0.7, 0.7]:
		kit.add_box(&"steel_dark", Vector3(0.06, 0.45, 0.34), f * _at(-4.0 + q, 0.22, half - 1.6))
	BoatHull.add_box(body, Vector3.ZERO, Vector3(2.0, 1.0, 1.0), "Pump").transform = f * _at(-3.6, 0.5, -half + 1.1)
	BoatHull.add_box(body, Vector3.ZERO, Vector3(0.5, 1.9, 3.0), "Boards").transform = f * _at(-depth - 0.05, 0.95, -1.6)


## Where the service room is (world): door on the walkway, middle of the room.
static func get_service_room() -> Dictionary:
	var c: RailTrack = MetroPlan.center_line()
	# The room is built in the middle of one straight piece of tube.
	var s: float = c.closest(Vector3(CityPlan.METRO_X, MetroPlan.RAIL_Y_LOW, MetroPlan.SERVICE_ROOM_Z))
	var x: Transform3D = c.get_transform((floorf(s / TUBE_M) + 0.5) * TUBE_M)
	return {"door": x * Vector3(-(WALL_X + WALK_X) * 0.5, WALK_Y + 0.05, 0.0), "inside": x * Vector3(-WALL_X - 3.0, WALK_Y + 0.05, 0.0)}


## A point on the walkway along the tunnel wall, [param side] -1 = right of the way to the City Hall.
static func get_walkway(z: float, side: float = -1.0) -> Vector3:
	var c: RailTrack = MetroPlan.center_line()
	return c.get_transform(c.closest(Vector3(CityPlan.METRO_X, MetroPlan.RAIL_Y_LOW, z))) * Vector3(side * (WALL_X + WALK_X) * 0.5, WALK_Y + 0.05, 0.0)

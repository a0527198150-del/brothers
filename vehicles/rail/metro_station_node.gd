class_name MetroStationNode
extends Node3D
## A default station of the red line. High ones: two wooden-roofed steel platforms beside the viaduct, stairs down to
## the sidewalk, benches, lamps, name boards. Low ones: a tiled hall with two platforms, name boards, stairs to a
## small street entrance with a red globe lamp (E takes you up or down). People wait for the train. A landmark builder
## may replace it (MetroStructure.register_hall).

signal street_door_used(person: Node3D, to_street: bool)

const EDGE: float = MetroPlan.PLATFORM_EDGE_M
const WIDTH: float = MetroPlan.PLATFORM_WIDTH_M
const HALF: float = MetroPlan.PLATFORM_LENGTH_M * 0.5
const STAIR_W: float = 1.7
const HALL_TOP: float = 3.6
const WAITING_MAX: int = 4
const PEOPLE_RANGE_M: float = 55.0

var station_id: StringName = &""
var high: bool = true
var waiting: Array[Array] = [[], []]
var _line: MetroLine = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _timer_s: float = 0.0
var _boarded: Array[int] = [-1, -1]


static func create(id: StringName) -> MetroStationNode:
	var n: MetroStationNode = MetroStationNode.new()
	n.station_id = id
	n.name = String(id)
	n.high = bool(MetroPlan.STATIONS[id]["high"])
	return n


func _ready() -> void:
	_rng.seed = hash(station_id)
	_line = MetroLine.find(get_tree())
	for i: int in 2:
		var side: Node3D = Node3D.new()
		side.name = "Platform%s" % ("Out" if i == 0 else "Back")
		add_child(side)
		side.global_transform = MetroPlan.get_platform(station_id, 1 if i == 0 else -1)
		if high:
			_high_platform(side, i)
		else:
			_low_platform(side, i)
		_names(side)
	if not high:
		_hall_ends()
		_street_entrance()


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


func _body(parent: Node3D) -> StaticBody3D:
	var b: StaticBody3D = StaticBody3D.new()
	b.name = "Body"
	b.collision_layer = Constants.PHYSICS_LAYER_WORLD
	b.collision_mask = 0
	parent.add_child(b)
	return b


# Platform frame: origin on the edge at floor height, -X = into the platform, +Z = the way of the trains.
func _high_platform(side: Node3D, _index: int) -> void:
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var body: StaticBody3D = _body(side)
	var floor_y: float = side.global_position.y
	kit.add_box(&"wood_plank", Vector3(WIDTH, 0.1, HALF * 2.0), _at(-WIDTH * 0.5, -0.05, 0.0))
	for i: int in 25:
		kit.add_box(&"wood_dark", Vector3(WIDTH, 0.012, 0.03), _at(-WIDTH * 0.5, 0.002, -HALF + 2.0 * float(i) + 0.5))
	kit.add_box(&"paint_yellow", Vector3(0.4, 0.014, HALF * 2.0), _at(-0.4, 0.004, 0.0))
	kit.add_box(&"steel_green", Vector3(0.16, 0.5, HALF * 2.0), _at(-0.12, -0.35, 0.0))
	kit.add_box(&"steel_green", Vector3(0.2, 0.6, HALF * 2.0), _at(-WIDTH + 0.1, -0.4, 0.0))
	BoatHull.add_box(body, Vector3(-WIDTH * 0.5, -0.15, 0.0), Vector3(WIDTH, 0.3, HALF * 2.0), "Floor")
	# Columns under the outer edge, cross beams.
	for i: int in 5:
		var z: float = -HALF + 2.5 + (HALF * 2.0 - 5.0) * float(i) / 4.0
		kit.add_box(&"steel_green", Vector3(WIDTH, 0.45, 0.3), _at(-WIDTH * 0.5, -0.6, z))
		kit.add_box(&"steel_green", Vector3(0.34, floor_y - 0.7, 0.34), _at(-WIDTH + 0.17, -0.7 - (floor_y - 0.7) * 0.5, z))
		kit.add_box(&"concrete", Vector3(0.75, 0.3, 0.75), _at(-WIDTH + 0.17, -floor_y + 0.12, z))
		BoatHull.add_box(body, Vector3(-WIDTH + 0.17, -floor_y * 0.5, z), Vector3(0.5, floor_y, 0.5), "Column")
	# Canopy: posts, trusses, roof sloping to the back, gutter, lamps under it.
	for i: int in 9:
		var z: float = -20.0 + 5.0 * float(i)
		kit.add_box(&"steel_green", Vector3(0.12, 2.9, 0.12), _at(-WIDTH + 0.95, 1.45, z))
		kit.add_box(&"steel_green", Vector3(3.6, 0.12, 0.1), Transform3D(Basis(Vector3.BACK, 0.09), Vector3(-WIDTH * 0.5 - 0.15, 3.02, z)))
		kit.add_box(&"steel_green", Vector3(0.9, 0.08, 0.08), Transform3D(Basis(Vector3.BACK, 0.75), Vector3(-WIDTH + 1.25, 2.6, z)))
		BoatHull.add_box(body, Vector3(-WIDTH + 0.95, 1.45, z), Vector3(0.14, 2.9, 0.14), "Post")
		if i % 2 == 0:
			kit.add_box(&"steel_dark", Vector3(0.24, 0.08, 1.3), _at(-WIDTH * 0.5, 2.88, z + 2.5 if i < 8 else z - 2.0))
			kit.add_box(&"lamp_warm", Vector3(0.16, 0.03, 1.2), _at(-WIDTH * 0.5, 2.83, z + 2.5 if i < 8 else z - 2.0))
	kit.add_box(&"wagon_roof", Vector3(3.9, 0.07, 42.0), Transform3D(Basis(Vector3.BACK, 0.09), Vector3(-WIDTH * 0.5 - 0.15, 3.12, 0.0)))
	kit.add_box(&"steel_dark", Vector3(0.14, 0.12, 42.0), _at(-WIDTH - 0.15, 2.93, 0.0))
	# Back railing with an opening at the head of the stairs.
	var gap: Vector2 = Vector2(17.6, 19.6)
	for part: Vector2 in [Vector2(-HALF, gap.x), Vector2(gap.y, HALF)]:
		_railing(kit, body, Vector3(-WIDTH, 0.0, part.x), Vector3(-WIDTH, 0.0, part.y))
	for z: float in [-HALF, HALF]:
		_railing(kit, body, Vector3(-WIDTH, 0.0, z), Vector3(-0.25, 0.0, z))
	_stairs(kit, body, gap, floor_y)
	for z: float in [-15.0, -5.0, 5.0]:
		_bench(kit, body, Vector3(-WIDTH + 0.55, 0.0, z + 2.4))
	kit.add_box(&"stripe_blue", Vector3(0.5, 1.7, 0.7), _at(-WIDTH + 0.5, 0.85, 15.4))
	kit.add_box(&"screen", Vector3(0.03, 0.35, 0.45), _at(-WIDTH + 0.77, 1.3, 15.4))
	var mi: MeshInstance3D = SpecialMaterials.commit(kit, "Platform")
	mi.visibility_range_end = 260.0
	side.add_child(mi)


func _railing(kit: SpecialMeshKit, body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var d: Vector3 = b - a
	var n: int = maxi(1, int(d.length() / 1.6))
	for i: int in n + 1:
		kit.add_box(&"steel_green", Vector3(0.05, 1.08, 0.05), Transform3D(Basis.IDENTITY, a + d * (float(i) / float(n)) + Vector3.UP * 0.54))
	for y: float in [0.35, 0.7, 1.08]:
		kit.add_tube(&"steel_green", PackedVector3Array([a + Vector3.UP * y, b + Vector3.UP * y]), 0.024, 5)
	var mid: Vector3 = (a + b) * 0.5
	BoatHull.add_box(body, mid + Vector3.UP * (0.6 + d.y * 0.0), Vector3(maxf(absf(d.x), 0.08), 1.2 + absf(d.y), maxf(absf(d.z), 0.08)), "Railing")


## Steel stairs along the outer side of the platform, down to the sidewalk (toward -Z).
func _stairs(kit: SpecialMeshKit, body: StaticBody3D, gap: Vector2, height: float) -> void:
	var x: float = -WIDTH - 0.1 - STAIR_W * 0.5
	var run: float = height / 0.68
	var steps: int = int(height / 0.18)
	var top_z: float = gap.x
	kit.add_box(&"steel_dark", Vector3(STAIR_W + 0.1, 0.08, gap.y - gap.x), _at(x, -0.04, (gap.x + gap.y) * 0.5))
	BoatHull.add_box(body, Vector3(x + 0.05, -0.1, (gap.x + gap.y) * 0.5), Vector3(STAIR_W + 0.3, 0.2, gap.y - gap.x), "Landing")
	for i: int in steps:
		var u: float = (float(i) + 0.5) / float(steps)
		kit.add_box(&"steel_dark", Vector3(STAIR_W, 0.04, run / float(steps) + 0.05), _at(x, -height * (float(i) + 1.0) / float(steps) + 0.02, top_z - run * u))
	var slope: float = atan2(height, run)
	var length: float = sqrt(height * height + run * run)
	var mid: Vector3 = Vector3(x, -height * 0.5, top_z - run * 0.5)
	for side: float in [-1.0, 1.0]:
		kit.add_box(&"steel_green", Vector3(0.06, 0.32, length), Transform3D(Basis(Vector3.RIGHT, -slope), mid + Vector3(side * STAIR_W * 0.5, -0.05, 0.0)))
		for y: float in [0.55, 1.0]:
			kit.add_tube(&"steel_green", PackedVector3Array([Vector3(x + side * STAIR_W * 0.5, y, top_z), Vector3(x + side * STAIR_W * 0.5, -height + y, top_z - run)]), 0.024, 5)
		for i: int in 9:
			var u: float = float(i) / 8.0
			kit.add_box(&"steel_green", Vector3(0.05, 1.0, 0.05), _at(x + side * STAIR_W * 0.5, 0.5 - height * u, top_z - run * u))
		var wall: CollisionShape3D = BoatHull.add_box(body, mid + Vector3(side * (STAIR_W * 0.5 + 0.05), 0.6, 0.0), Vector3(0.1, 1.1, length), "StairRail")
		wall.rotation.x = -slope
	# Closed outer side of the landing.
	_railing(kit, body, Vector3(x - STAIR_W * 0.5, 0.0, gap.x), Vector3(x - STAIR_W * 0.5, 0.0, gap.y))
	_railing(kit, body, Vector3(x - STAIR_W * 0.5, 0.0, gap.y), Vector3(x + STAIR_W * 0.5, 0.0, gap.y))
	# One smooth ramp to walk on.
	var ramp: CollisionShape3D = BoatHull.add_box(body, mid + Vector3(0.0, -0.13, 0.0), Vector3(STAIR_W, 0.24, length + 0.1), "Ramp")
	ramp.rotation.x = -slope
	for u: float in [0.45, 0.8]:
		kit.add_box(&"steel_green", Vector3(STAIR_W, 0.14, 0.14), _at(x, -height * u - 0.3, top_z - run * u))
		for side: float in [-1.0, 1.0]:
			kit.add_box(&"steel_green", Vector3(0.12, height * (1.0 - u) - 0.3, 0.12), _at(x + side * STAIR_W * 0.5, -height * u - 0.3 - (height * (1.0 - u) - 0.3) * 0.5, top_z - run * u))
	# A red globe lamp marks the foot of the stairs.
	kit.add_box(&"steel_green", Vector3(0.1, 2.6, 0.1), _at(x - STAIR_W * 0.5, -height + 1.3, top_z - run - 0.3))
	kit.add_ellipsoid(&"tail_lamp", Vector3(x - STAIR_W * 0.5, -height + 2.75, top_z - run - 0.3), Vector3(0.2, 0.2, 0.2), 12, 8)


func _bench(kit: SpecialMeshKit, body: StaticBody3D, at: Vector3) -> void:
	for i: int in 3:
		kit.add_box(&"wood_plank", Vector3(0.11, 0.04, 1.8), Transform3D(Basis.IDENTITY, at + Vector3(-0.13 + 0.14 * float(i), 0.46, 0.0)))
	for i: int in 2:
		kit.add_box(&"wood_plank", Vector3(0.04, 0.12, 1.8), Transform3D(Basis.IDENTITY, at + Vector3(-0.26, 0.64 + 0.17 * float(i), 0.0)))
	for z: float in [-0.75, 0.75]:
		kit.add_box(&"steel_dark", Vector3(0.44, 0.05, 0.05), Transform3D(Basis.IDENTITY, at + Vector3(-0.02, 0.42, z)))
		kit.add_box(&"steel_dark", Vector3(0.05, 0.44, 0.05), Transform3D(Basis.IDENTITY, at + Vector3(0.14, 0.22, z)))
		kit.add_box(&"steel_dark", Vector3(0.05, 0.88, 0.05), Transform3D(Basis.IDENTITY, at + Vector3(-0.23, 0.44, z)))
	BoatHull.add_box(body, at + Vector3(-0.05, 0.25, 0.0), Vector3(0.5, 0.5, 1.8), "Bench")


# ------------------------------------------------------------------------------------------------- underground
func _low_platform(side: Node3D, index: int) -> void:
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var body: StaticBody3D = _body(side)
	kit.add_box(&"concrete", Vector3(WIDTH, 0.14, HALF * 2.0), _at(-WIDTH * 0.5, -0.07, 0.0))
	kit.add_panel(&"concrete_dark", Vector3(-0.08, -1.4, -HALF), Vector3(-0.08, -0.12, -HALF), Vector3(-0.08, -0.12, HALF), Vector3(-0.08, -1.4, HALF), Vector3.RIGHT)
	kit.add_box(&"paint_yellow", Vector3(0.45, 0.014, HALF * 2.0), _at(-0.45, 0.004, 0.0))
	kit.add_box(&"paint_white", Vector3(0.1, 0.02, HALF * 2.0), _at(-0.06, 0.002, 0.0))
	kit.add_box(&"brick_tile", Vector3(0.1, HALL_TOP, HALF * 2.0), _at(-WIDTH - 0.05, HALL_TOP * 0.5, 0.0))
	kit.add_box(&"metro_red", Vector3(0.03, 0.22, HALF * 2.0), _at(-WIDTH + 0.02, 2.55, 0.0))
	kit.add_box(&"metro_floor", Vector3(0.05, 0.25, HALF * 2.0), _at(-WIDTH + 0.02, 0.12, 0.0))
	# Half of the ceiling (each platform brings its own up to the middle of the tracks) with beams.
	var reach: float = WIDTH + EDGE
	kit.add_panel(&"metro_wall", Vector3(-WIDTH, HALL_TOP, -HALF), Vector3(EDGE, HALL_TOP, -HALF), Vector3(EDGE, HALL_TOP, HALF), Vector3(-WIDTH, HALL_TOP, HALF), Vector3.DOWN)
	for i: int in 11:
		kit.add_box(&"metro_wall", Vector3(reach, 0.3, 0.34), _at(-WIDTH + reach * 0.5, HALL_TOP - 0.15, -HALF + 0.17 + (HALF * 2.0 - 0.34) * float(i) / 10.0))
	for x: float in [-0.9, -2.9]:
		kit.add_box(&"strip_light", Vector3(0.18, 0.05, HALF * 2.0 - 3.0), _at(x, HALL_TOP - 0.34, 0.0))
	for i: int in 6:
		var z: float = -HALF + 4.0 + (HALF * 2.0 - 8.0) * float(i) / 5.0
		kit.add_box(&"brick_tile", Vector3(0.5, HALL_TOP, 0.5), _at(-2.0, HALL_TOP * 0.5, z))
		kit.add_box(&"metro_red", Vector3(0.52, 0.22, 0.52), _at(-2.0, 2.55, z))
		BoatHull.add_box(body, Vector3(-2.0, HALL_TOP * 0.5, z), Vector3(0.5, HALL_TOP, 0.5), "Pillar")
	for z: float in [-14.0, -2.5, 9.0]:
		_bench(kit, body, Vector3(-WIDTH + 0.4, 0.0, z))
	BoatHull.add_box(body, Vector3(-WIDTH * 0.5, -0.5, 0.0), Vector3(WIDTH - 0.1, 1.0, HALF * 2.0), "Floor")
	BoatHull.add_box(body, Vector3(-WIDTH - 0.25, HALL_TOP * 0.5, 0.0), Vector3(0.4, HALL_TOP, HALF * 2.0), "Wall")
	BoatHull.add_box(body, Vector3(-WIDTH * 0.5, HALL_TOP + 0.2, 0.0), Vector3(WIDTH + EDGE * 2.0, 0.4, HALF * 2.0), "Top")
	# Way out: a lit doorway with the first steps, at the end of the platform.
	var exit_z: float = 19.0 if index == 0 else -19.0
	kit.add_box(&"steel_dark", Vector3(0.12, 2.5, 2.3), _at(-WIDTH + 0.04, 1.25, exit_z))
	kit.add_box(&"window_warm", Vector3(0.13, 2.2, 1.9), _at(-WIDTH + 0.05, 1.1, exit_z))
	for i: int in 5:
		kit.add_box(&"concrete", Vector3(0.14, 0.05, 1.9), _at(-WIDTH + 0.06, 0.18 + 0.36 * float(i), exit_z))
	kit.add_box(&"nav_green", Vector3(0.06, 0.28, 0.9), _at(-WIDTH + 0.09, 2.75, exit_z))
	_door(side, Vector3(-WIDTH + 0.7, 0.0, exit_z), true)
	side.add_child(RailInterior.commit(kit, "Platform", &"hall"))


## End walls beside the tunnel mouths.
func _hall_ends() -> void:
	var c: Transform3D = MetroPlan.get_platform(station_id, 1)
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var ends: Node3D = Node3D.new()
	ends.name = "Ends"
	add_child(ends)
	ends.global_transform = Transform3D(c.basis, c * Vector3(EDGE, 0.0, 0.0))
	var body: StaticBody3D = _body(ends)
	for z: float in [-HALF, HALF]:
		for side: float in [-1.0, 1.0]:
			var x0: float = MetroStructure.WALL_X
			var x1: float = EDGE + WIDTH
			kit.add_box(&"brick_tile", Vector3(x1 - x0, HALL_TOP, 0.12), _at(side * (x0 + x1) * 0.5, HALL_TOP * 0.5, z))
			BoatHull.add_box(body, Vector3(side * (x0 + x1) * 0.5, HALL_TOP * 0.5, z), Vector3(x1 - x0, HALL_TOP, 0.3), "End")
			# Two steps down from the platform to the tunnel's walkway.
			kit.add_box(&"concrete", Vector3(1.2, 1.3, 0.5), _at(side * 4.15, -0.65, z * 1.01))
		kit.add_box(&"concrete", Vector3(MetroStructure.WALL_X * 2.0, 0.4, 0.3), _at(0.0, HALL_TOP - 0.1, z))
	ends.add_child(RailInterior.commit(kit, "Ends", &"hall"))


## Railing, sign post with the red globe and the stairs' mouth on the sidewalk.
func _street_entrance() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Entrance"
	add_child(root)
	root.global_position = MetroPlan.STREET_EXITS[station_id]
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var body: StaticBody3D = _body(root)
	kit.add_box(&"concrete", Vector3(2.4, 0.16, 4.6), _at(0.0, 0.02, 0.0))
	kit.add_box(&"bogie", Vector3(1.7, 0.02, 3.6), _at(0.0, 0.11, 0.1))
	for i: int in 7:
		kit.add_box(&"concrete_dark", Vector3(1.7, 0.03, 0.12), _at(0.0, 0.125, 1.7 - 0.5 * float(i)))
	_railing(kit, body, Vector3(-1.1, 0.1, -2.1), Vector3(-1.1, 0.1, 2.0))
	_railing(kit, body, Vector3(1.1, 0.1, -2.1), Vector3(1.1, 0.1, 2.0))
	_railing(kit, body, Vector3(-1.1, 0.1, -2.1), Vector3(1.1, 0.1, -2.1))
	for x: float in [-1.1, 1.1]:
		kit.add_box(&"steel_green", Vector3(0.12, 3.0, 0.12), _at(x, 1.5, 2.05))
		kit.add_ellipsoid(&"tail_lamp", Vector3(x, 3.18, 2.05), Vector3(0.22, 0.22, 0.22), 12, 8)
	kit.add_box(&"metro_red", Vector3(2.1, 0.5, 0.08), _at(0.0, 2.7, 2.05))
	root.add_child(SpecialMaterials.commit(kit, "Entrance"))
	var l: Label3D = _label(tr(String(MetroPlan.STATIONS[station_id]["name"])), 0.0042)
	l.position = Vector3(0.0, 2.7, 2.1)
	root.add_child(l)
	_door(root, Vector3(0.0, 0.1, 2.3), false)


func _door(parent: Node3D, at: Vector3, to_street: bool) -> void:
	var i: Interactable = Interactable.new()
	i.name = "StreetDoor"
	i.kind = Interactable.KIND_DOOR
	i.prompt_key = "METRO_PROMPT_UP" if to_street else "METRO_PROMPT_DOWN"
	i.range_m = 1.7
	i.position = at + Vector3.UP * 0.9
	i.interaction_completed.connect(func(actor: Node) -> void:
		var person: Node3D = actor as Node3D
		if person != null:
			street_door_used.emit(person, to_street))
	parent.add_child(i)


## Where somebody who comes down from the street stands (world), on the platform of [param direction].
func get_foot_of_stairs(direction: int = 1) -> Vector3:
	var p: Transform3D = MetroPlan.get_platform(station_id, direction)
	return p * Vector3(-WIDTH + 1.1, 0.05, 19.0 if direction > 0 else -19.0)


# ------------------------------------------------------------------------------------------------- boards, people
static func _label(text: String, pixel: float) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font = UIManager.get_font(&"ui_bold")
	l.font_size = 72
	l.pixel_size = pixel
	l.outline_size = 0
	l.modulate = Color(0.96, 0.96, 0.94)
	l.visibility_range_end = 70.0
	l.shaded = false
	return l


## Name boards: red with white letters, facing the train.
func _names(side: Node3D) -> void:
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var x: float = -WIDTH + (0.98 if high else 0.06)
	var y: float = 2.3 if high else 1.85
	for z: float in [-12.5, 2.5] if high else [-8.5, 4.0]:
		kit.add_box(&"metro_red", Vector3(0.05, 0.62, 3.0), _at(x, y, z))
		kit.add_box(&"white_life", Vector3(0.054, 0.03, 2.86), _at(x, y - 0.25, z))
		var l: Label3D = _label(tr(String(MetroPlan.STATIONS[station_id]["name"])), 0.0052)
		l.position = Vector3(x + 0.035, y + 0.03, z)
		l.rotation.y = PI * 0.5
		l.shaded = false
		side.add_child(l)
	side.add_child(SpecialMaterials.commit(kit, "Boards", false) if high else RailInterior.commit(kit, "Boards", &"hall"))


func _process(delta: float) -> void:
	_timer_s -= delta
	if _timer_s > 0.0:
		return
	_timer_s = 0.5
	var camera: Camera3D = get_viewport().get_camera_3d()
	for i: int in 2:
		var p: Transform3D = MetroPlan.get_platform(station_id, 1 if i == 0 else -1)
		var near: bool = camera != null and camera.global_position.distance_to(p.origin) < PEOPLE_RANGE_M
		if not near:
			for w: MetroPassenger in waiting[i]:
				if is_instance_valid(w):
					w.queue_free()
			waiting[i].clear()
			continue
		_wait_or_board(i)


## People come to wait and walk into the train when its doors open; some get off.
func _wait_or_board(i: int) -> void:
	var direction: int = 1 if i == 0 else -1
	var side: Node3D = get_child(i) as Node3D
	var train: MetroTrain = _line.get_train_at(station_id, direction) if _line != null else null
	if train == null:
		_boarded[i] = -1
		if waiting[i].size() < WAITING_MAX and (_line == null or _line.is_open()) and _rng.randf() < 0.35:
			var z: float = _rng.randf_range(-16.0, 16.0)
			var p: MetroPassenger = MetroPassenger.create(HumanLook.random_civilian(_rng), false, Vector3(_rng.randf_range(-2.9, -1.5) if high else -1.25, 0.0, z), -PI * 0.5, 100 + _rng.randi() % 900)
			p.collision_layer = Constants.PHYSICS_LAYER_WORLD
			side.add_child(p)
			PersonPose.release(p.model)
			waiting[i].append(p)
		return
	if _boarded[i] == train.run.number or not train.cars[0].are_doors_open():
		return
	_boarded[i] = train.run.number
	for w: MetroPassenger in waiting[i]:
		if not is_instance_valid(w):
			continue
		var door: Vector3 = _nearest_door(side, w.position)
		w.walk_path([Vector3(-0.5, 0.0, door.z), Vector3(0.75, 0.0, door.z), Vector3(1.3, 0.0, door.z + 0.8)], PI, w.queue_free)
	waiting[i].clear()
	for k: int in _rng.randi_range(1, 2):
		var door: Vector3 = _nearest_door(side, Vector3(0.0, 0.0, _rng.randf_range(-20.0, 20.0)))
		var out: MetroPassenger = MetroPassenger.create(HumanLook.random_civilian(_rng), false, Vector3(1.0, 0.0, door.z), PI * 0.5, 400 + k)
		out.collision_layer = 0
		side.add_child(out)
		out.walk_path([Vector3(-1.2, 0.0, door.z), Vector3(-1.4, 0.0, 18.5), Vector3(-3.2, 0.0, 18.5)], PI * 0.5, out.queue_free)


static func _nearest_door(_side: Node3D, at: Vector3) -> Vector3:
	var best: Vector3 = Vector3.ZERO
	var best_d: float = INF
	for car: int in 3:
		for d: float in MetroCarBuilder.DOORS_Z:
			var z: float = (1.0 - float(car)) * MetroTrain.CAR_STEP_M + d
			if absf(z - at.z) < best_d:
				best_d = absf(z - at.z)
				best = Vector3(0.0, 0.0, z)
	return best

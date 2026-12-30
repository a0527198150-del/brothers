class_name StationFurniture
extends RefCounted
## The furniture of the terminals that the building itself does not have: a glass trophy case and father's photo in
## the corridor, the camp bed, the evidence table with a microscope, the mission board and the dealer's catalogue.
## One mesh, simple boxes for collision. A station that brings its own (method has_terminal_furniture(id)) skips it.

const F: float = StationBuilding.FLOOR_Y


static func build(station: Node3D) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "TerminalFurniture"
	station.add_child(root)
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.collision_mask = 0
	root.add_child(body)
	if _wants(station, &"trophies"):
		_trophy_case(mb, body)
	if _wants(station, &"rest"):
		_camp_bed(mb, body)
	if _wants(station, &"lab"):
		_lab_table(mb, body)
	if _wants(station, &"briefing"):
		_mission_board(mb)
	if _wants(station, &"dealer"):
		_catalogue_stand(mb, body)
	if _wants(station, &"booking"):
		_booking_things(mb)
	var mesh: MeshInstance3D = StationMaterials.commit(mb, "Terminals")
	mesh.visibility_range_end = 45.0
	root.add_child(mesh)
	return root


static func _wants(station: Node3D, id: StringName) -> bool:
	return not (station.has_method(&"has_terminal_furniture") and bool(station.call(&"has_terminal_furniture", id)))


static func _box(mb: WorldMeshBuilder, key: StringName, center: Vector3, size: Vector3, tint: Color = Color.WHITE) -> void:
	mb.add_box(key, Transform3D(Basis.IDENTITY, center), size, tint, false)


static func _solid(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	body.add_child(shape)


## Against the corridor side of the front wall, between the lobby door and the locker-room door.
static func _trophy_case(mb: WorldMeshBuilder, body: StaticBody3D) -> void:
	var at: Vector3 = Vector3(5.2, F, StationBuilding.FRONT_ROOMS_BACK_Z - 0.28)
	_box(mb, &"st_wood", at + Vector3(0.0, 0.35, 0.0), Vector3(1.3, 0.7, 0.34))
	for x: float in [-0.63, 0.63]:
		_box(mb, &"st_wood", at + Vector3(x, 1.25, 0.0), Vector3(0.05, 1.1, 0.34))
	_box(mb, &"st_wood", at + Vector3(0.0, 1.8, 0.0), Vector3(1.32, 0.06, 0.36))
	_box(mb, &"st_board", at + Vector3(0.0, 1.25, 0.15), Vector3(1.22, 1.08, 0.02))
	_box(mb, &"st_steel", at + Vector3(0.0, 1.2, 0.0), Vector3(1.2, 0.02, 0.3))
	_solid(body, at + Vector3(0.0, 0.95, 0.0), Vector3(1.32, 1.9, 0.36))


## What stands in the case now: one thing for every trophy the player earned, and father's photo above it once it was
## found. Replaces the old node [param before].
static func build_trophies(root: Node3D, before: Node3D = null) -> Node3D:
	if before != null:
		before.queue_free()
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var at: Vector3 = Vector3(5.2, F, StationBuilding.FRONT_ROOMS_BACK_Z - 0.3)
	var place: int = 0
	for trophy: Dictionary in StationOps.get_trophies():
		if not StationData.b(trophy["earned"]):
			continue
		if trophy["id"] == &"father_photo":
			_box(mb, &"st_wood_top", at + Vector3(-0.3, 2.06, 0.16), Vector3(0.46, 0.36, 0.03))
			_box(mb, &"st_paper", at + Vector3(-0.3, 2.06, 0.14), Vector3(0.38, 0.28, 0.02), Color(0.72, 0.68, 0.6))
			_box(mb, &"st_fabric", at + Vector3(-0.3, 2.03, 0.128), Vector3(0.1, 0.18, 0.01), Color(0.4, 0.42, 0.55))
			continue
		var x: float = -0.51 + 0.17 * float(place % 7)
		var y: float = [1.22, 0.71][(place / 7) % 2]
		var z: float = -0.05 if place < 14 else 0.07
		match str(trophy["kind"]):
			"medal":
				_box(mb, &"st_flag_blue", at + Vector3(x, y + 0.1, z), Vector3(0.05, 0.12, 0.01))
				mb.add_cylinder(&"st_yellow", at + Vector3(x, y, z), 0.035, 0.035, 0.045, 12)
			"photo":
				_box(mb, &"st_wood_top", at + Vector3(x, y + 0.09, z), Vector3(0.14, 0.18, 0.015))
				_box(mb, &"st_paper", at + Vector3(x, y + 0.09, z - 0.009), Vector3(0.11, 0.14, 0.005))
			_:
				mb.add_cylinder(&"st_wood", at + Vector3(x, y, z), 0.045, 0.045, 0.03, 10)
				mb.add_cylinder(&"st_yellow", at + Vector3(x, y + 0.03, z), 0.012, 0.012, 0.05, 6)
				mb.add_cylinder(&"st_yellow", at + Vector3(x, y + 0.08, z), 0.02, 0.055, 0.1, 12)
		place += 1
	var node: Node3D = Node3D.new()
	node.name = "Trophies"
	if place > 0 or not mb.is_empty():
		var mesh: MeshInstance3D = StationMaterials.commit(mb, "TrophyMesh", false)
		mesh.visibility_range_end = 18.0
		node.add_child(mesh)
	root.add_child(node)
	return node


## At the west end of the corridor.
static func _camp_bed(mb: WorldMeshBuilder, body: StaticBody3D) -> void:
	var at: Vector3 = Vector3(-12.2, F, -8.8)
	for z: float in [-0.85, 0.0, 0.85]:
		_box(mb, &"st_bars", at + Vector3(0.0, 0.2, z), Vector3(0.74, 0.04, 0.04))
		for x: float in [-0.35, 0.35]:
			_box(mb, &"st_bars", at + Vector3(x, 0.19, z), Vector3(0.035, 0.38, 0.035))
	_box(mb, &"st_flag_blue", at + Vector3(0.0, 0.42, 0.0), Vector3(0.76, 0.08, 1.9), Color(0.62, 0.66, 0.6))
	_box(mb, &"st_fabric", at + Vector3(0.0, 0.5, -0.35), Vector3(0.78, 0.07, 1.15))
	_box(mb, &"st_paper", at + Vector3(0.0, 0.53, 0.72), Vector3(0.52, 0.12, 0.34))
	_solid(body, at + Vector3(0.0, 0.25, 0.0), Vector3(0.78, 0.5, 1.92))


## The evidence corner at the east end of the corridor: a table, a microscope, sealed bags.
static func _lab_table(mb: WorldMeshBuilder, body: StaticBody3D) -> void:
	var at: Vector3 = Vector3(12.25, F, -8.8)
	_box(mb, &"st_steel", at + Vector3(0.0, 0.88, 0.0), Vector3(0.75, 0.05, 1.7))
	for z: float in [-0.8, 0.8]:
		for x: float in [-0.32, 0.32]:
			_box(mb, &"st_bars", at + Vector3(x, 0.44, z), Vector3(0.05, 0.88, 0.05))
	_box(mb, &"st_steel", at + Vector3(0.0, 0.3, 0.0), Vector3(0.7, 0.03, 1.6))
	for index: int in 3:
		_box(mb, &"st_box", at + Vector3(0.0, 0.45, -0.5 + 0.5 * float(index)), Vector3(0.45, 0.27, 0.36))
	# Microscope.
	_box(mb, &"st_bars", at + Vector3(0.05, 0.92, -0.35), Vector3(0.22, 0.04, 0.18))
	_box(mb, &"st_bars", at + Vector3(0.14, 1.06, -0.35), Vector3(0.05, 0.28, 0.06))
	_box(mb, &"st_steel", at + Vector3(0.03, 1.0, -0.35), Vector3(0.16, 0.02, 0.14))
	mb.add_cylinder(&"st_steel", at + Vector3(0.03, 1.04, -0.35), 0.022, 0.03, 0.2, 8)
	# Sealed bags and a lamp.
	for index: int in 3:
		_box(mb, &"st_paper", at + Vector3(-0.08, 0.915, 0.1 + 0.24 * float(index)), Vector3(0.24, 0.015, 0.18), Color(0.86, 0.9, 0.95))
	_box(mb, &"st_led", at + Vector3(0.28, 1.4, 0.0), Vector3(0.06, 0.05, 1.1))
	_solid(body, at + Vector3(0.0, 0.5, 0.0), Vector3(0.75, 1.0, 1.7))


## A wide board beside the briefing-room door with cards and strings.
static func _mission_board(mb: WorldMeshBuilder) -> void:
	var at: Vector3 = Vector3(-5.0, F + 1.6, StationBuilding.BACK_ROOMS_FRONT_Z + 0.13)
	_box(mb, &"st_wood", at, Vector3(1.5, 1.05, 0.04))
	_box(mb, &"st_box", at + Vector3(0.0, 0.0, 0.025), Vector3(1.4, 0.95, 0.02), Color(0.9, 0.75, 0.6))
	for index: int in 8:
		var tint: Color = [Color(0.95, 0.93, 0.86), Color(0.95, 0.87, 0.5), Color(0.72, 0.84, 0.95)][index % 3]
		_box(mb, &"st_paper", at + Vector3(-0.52 + 0.345 * float(index % 4), 0.22 - 0.42 * float(index / 4), 0.04), Vector3(0.26, 0.3, 0.008), tint)
	_box(mb, &"st_led_red", at + Vector3(0.0, 0.05, 0.05), Vector3(1.0, 0.012, 0.004))


## The catalogue of the vehicle dealer in the garage.
static func _catalogue_stand(mb: WorldMeshBuilder, body: StaticBody3D) -> void:
	var at: Vector3 = Vector3(0.5, F, -13.0)
	_box(mb, &"st_wood", at + Vector3(0.0, 0.5, 0.0), Vector3(0.5, 1.0, 0.6))
	_box(mb, &"st_paper", at + Vector3(0.05, 1.03, 0.0), Vector3(0.36, 0.05, 0.5), Color(0.75, 0.85, 1.0))
	_box(mb, &"st_board", Vector3(0.13, F + 1.8, -13.0), Vector3(0.03, 0.9, 1.5))
	for index: int in 3:
		_box(mb, &"st_paper", Vector3(0.16, F + 1.8, -13.48 + 0.48 * float(index)), Vector3(0.01, 0.6, 0.4), [Color(0.7, 0.8, 0.95), Color(0.95, 0.9, 0.7), Color(0.85, 0.85, 0.85)][index])
	_solid(body, at + Vector3(0.0, 0.55, 0.0), Vector3(0.5, 1.1, 0.6))


## On the front counter: the booking camera on its stand, the ink pad and the file tray.
static func _booking_things(mb: WorldMeshBuilder) -> void:
	var at: Vector3 = Vector3(-1.6, F + 1.1, -4.2)
	mb.add_cylinder(&"st_bars", at, 0.02, 0.02, 0.4, 6)
	_box(mb, &"st_radio", at + Vector3(0.0, 0.45, 0.0), Vector3(0.16, 0.12, 0.12))
	mb.add_cylinder(&"st_bars", at + Vector3(0.0, 0.43, 0.06), 0.045, 0.045, 0.05, 10)
	_box(mb, &"st_bars", at + Vector3(0.36, 0.02, 0.05), Vector3(0.2, 0.03, 0.14))
	_box(mb, &"st_paper", at + Vector3(-0.42, 0.02, 0.05), Vector3(0.3, 0.05, 0.22))

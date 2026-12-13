class_name ElevatedTrainBuilder
extends RefCounted
## The elevated "red line" over an avenue: riveted green steel columns, cross girders, two deep
## longitudinal girders, a deck with ties and rails, and (optionally) a parked 3-car red train with
## lit windows. Runs along Z, centred on x = 0 of its node.

const DECK_HEIGHT: float = 8.0
const COLUMN_SPACING: float = 15.0
const TRACK_HALF_WIDTH: float = 4.2
const CAR_LENGTH: float = 15.0
const CAR_GAP: float = 0.8


static func build(length: float, with_train: bool, train_offset: float, node_name: String) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = node_name
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var hl: float = length * 0.5
	var key: StringName = &"steel_green"
	var cols: int = int(length / COLUMN_SPACING)
	for k: int in cols + 1:
		var z: float = -hl + float(k) * COLUMN_SPACING
		for sx: float in [-1.0, 1.0]:
			var x: float = sx * TRACK_HALF_WIDTH
			# I-beam column: web + two flanges, with a base plate.
			mb.add_box(key, _at(Vector3(x, DECK_HEIGHT * 0.5 - 0.4, z)), Vector3(0.12, DECK_HEIGHT - 0.8, 0.5))
			mb.add_box(key, _at(Vector3(x - 0.22, DECK_HEIGHT * 0.5 - 0.4, z)), Vector3(0.06, DECK_HEIGHT - 0.8, 0.55))
			mb.add_box(key, _at(Vector3(x + 0.22, DECK_HEIGHT * 0.5 - 0.4, z)), Vector3(0.06, DECK_HEIGHT - 0.8, 0.55))
			mb.add_box(&"curb", _at(Vector3(x, 0.15, z)), Vector3(0.9, 0.3, 0.9))
			# Knee braces.
			for sz: float in [-1.0, 1.0]:
				var brace: Basis = Basis(Vector3.RIGHT, sz * deg_to_rad(40.0))
				mb.add_box(key, Transform3D(brace, Vector3(x, DECK_HEIGHT - 1.6, z + sz * 0.8)), Vector3(0.1, 2.0, 0.12))
		# Cross girder.
		mb.add_box(key, _at(Vector3(0.0, DECK_HEIGHT - 0.6, z)), Vector3(TRACK_HALF_WIDTH * 2.0 + 0.8, 0.8, 0.45))
	# Longitudinal girders (deep, with top and bottom flanges and stiffeners).
	for sx: float in [-1.0, 1.0]:
		var x2: float = sx * (TRACK_HALF_WIDTH - 0.4)
		mb.add_box(key, _at(Vector3(x2, DECK_HEIGHT - 0.2, 0.0)), Vector3(0.1, 1.6, length))
		mb.add_box(key, _at(Vector3(x2, DECK_HEIGHT + 0.6, 0.0)), Vector3(0.5, 0.06, length))
		mb.add_box(key, _at(Vector3(x2, DECK_HEIGHT - 1.0, 0.0)), Vector3(0.5, 0.06, length))
		var stiff: int = int(length / 2.5)
		for k: int in stiff:
			var z2: float = -hl + (float(k) + 0.5) * 2.5
			mb.add_box(key, _at(Vector3(x2 + sx * 0.08, DECK_HEIGHT - 0.2, z2)), Vector3(0.06, 1.5, 0.08))
		# Railing.
		mb.add_box(key, _at(Vector3(sx * (TRACK_HALF_WIDTH + 0.1), DECK_HEIGHT + 1.6, 0.0)), Vector3(0.06, 0.06, length))
		var posts: int = int(length / 3.0)
		for k: int in posts + 1:
			mb.add_box(key, _at(Vector3(sx * (TRACK_HALF_WIDTH + 0.1), DECK_HEIGHT + 1.1, -hl + float(k) * 3.0)), Vector3(0.06, 1.0, 0.06))
	# Deck, ties and rails (two tracks).
	mb.add_box(&"trim_dark", _at(Vector3(0.0, DECK_HEIGHT + 0.6, 0.0)), Vector3(TRACK_HALF_WIDTH * 2.0, 0.08, length), Color.WHITE, false)
	for track: float in [-1.9, 1.9]:
		for rail: float in [-0.72, 0.72]:
			mb.add_box(&"rail", _at(Vector3(track + rail, DECK_HEIGHT + 0.78, 0.0)), Vector3(0.08, 0.12, length))
		var ties: int = int(length / 0.9)
		for k: int in ties:
			mb.add_box(&"door_wood", _at(Vector3(track, DECK_HEIGHT + 0.68, -hl + (float(k) + 0.5) * 0.9)), Vector3(2.2, 0.1, 0.22))
	root.add_child(mb.commit_instance("Structure"))
	if with_train:
		root.add_child(_train(Vector3(1.9, DECK_HEIGHT + 0.72, train_offset)))
	return root


static func _at(p: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, p)


static func _train(base: Vector3) -> Node3D:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	for car: int in 3:
		var cz: float = base.z + float(car) * (CAR_LENGTH + CAR_GAP)
		var c: Vector3 = Vector3(base.x, base.y, cz)
		mb.add_box(&"train_red", _at(c + Vector3(0.0, 2.0, 0.0)), Vector3(2.8, 2.6, CAR_LENGTH), Color.WHITE, false)
		mb.add_box(&"metal_grey", _at(c + Vector3(0.0, 3.36, 0.0)), Vector3(2.6, 0.14, CAR_LENGTH - 0.3))
		mb.add_box(&"metal_dark", _at(c + Vector3(0.0, 0.45, 0.0)), Vector3(2.4, 0.5, CAR_LENGTH - 1.0))
		for sx: float in [-1.0, 1.0]:
			# Window band (lit at night) and doors.
			mb.add_box(&"train_window", _at(c + Vector3(sx * 1.405, 2.45, 0.0)), Vector3(0.02, 0.85, CAR_LENGTH - 1.6))
			for d: float in [-0.3, 0.0, 0.3]:
				mb.add_box(&"metal_grey", _at(c + Vector3(sx * 1.41, 1.75, d * CAR_LENGTH)), Vector3(0.02, 2.1, 1.2))
		for end: float in [-1.0, 1.0]:
			mb.add_box(&"train_window", _at(c + Vector3(0.0, 2.5, end * (CAR_LENGTH * 0.5 + 0.005))), Vector3(1.6, 0.8, 0.02))
	var mi: MeshInstance3D = mb.commit_instance("Train")
	return mi

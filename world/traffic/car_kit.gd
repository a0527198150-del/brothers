class_name CarKit
extends RefCounted
## Simple boxy American cars from primitives: big sedans, yellow cabs and a black-and-white patrol car
## (prop only: the drivable police car is the vehicles agent's VehicleBody3D). One mesh per variant,
## shared by every car of that variant. Local frame: forward = -Z, up = +Y, origin on the ground.

const LENGTH: float = 5.0
const WIDTH: float = 1.95
const WHEEL_RADIUS: float = 0.36
const BODY_BOTTOM: float = 0.32
const BODY_TOP: float = 1.0

static var _cache: Dictionary = {}


## kind: &"sedan_<paint key>", &"taxi" or &"patrol".
static func get_mesh(kind: StringName) -> ArrayMesh:
	if _cache.has(kind):
		return _cache[kind]
	var mesh: ArrayMesh = _build(kind)
	_cache[kind] = mesh
	return mesh


## Body colour of a CarKit kind ("taxi", "sedan_<paint key>"), for car models that take a paint colour.
static func get_paint_color(kind: StringName) -> Color:
	var key: StringName = &"car_paint_grey"
	if kind == &"taxi":
		key = &"car_paint_taxi"
	elif String(kind).begins_with("sedan_"):
		key = StringName(String(kind).substr(6))
	var mat: StandardMaterial3D = WorldMaterials.get_material(key) as StandardMaterial3D
	return mat.albedo_color if mat != null else Color.GRAY


static func _build(kind: StringName) -> ArrayMesh:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var paint: StringName = &"car_paint_grey"
	var is_taxi: bool = kind == &"taxi"
	var is_patrol: bool = kind == &"patrol"
	if is_taxi:
		paint = &"car_paint_taxi"
	elif is_patrol:
		paint = &"car_paint_black"
	elif String(kind).begins_with("sedan_"):
		paint = StringName(String(kind).substr(6))
	var hl: float = LENGTH * 0.5
	var hw: float = WIDTH * 0.5
	# Lower body.
	mb.add_box(paint, Transform3D(Basis.IDENTITY, Vector3(0.0, (BODY_BOTTOM + BODY_TOP) * 0.5, 0.0)),
			Vector3(WIDTH, BODY_TOP - BODY_BOTTOM, LENGTH), Color.WHITE, false)
	if is_patrol:
		# White doors (middle section) over the black body.
		mb.add_box(&"car_paint_white", Transform3D(Basis.IDENTITY, Vector3(0.0, (BODY_BOTTOM + BODY_TOP) * 0.5 + 0.02, 0.1)),
				Vector3(WIDTH + 0.02, BODY_TOP - BODY_BOTTOM - 0.06, 2.3))
	# Cabin: glass greenhouse with sloped windshields, roof on top.
	var c: Array[Vector3] = []
	var cab_bottom: float = BODY_TOP
	var cab_top: float = BODY_TOP + 0.55
	for k: int in 8:
		var x: float = (hw - 0.08) if (k & 1) != 0 else -(hw - 0.08)
		var top: bool = (k & 2) != 0
		var y: float = cab_top if top else cab_bottom
		var back: bool = (k & 4) != 0
		var z: float
		if back:
			z = 1.25 if top else 1.75
		else:
			z = -0.65 if top else -1.25
		if top:
			x *= 0.93
		c.append(Vector3(x, y, z))
	mb.add_hexahedron(&"car_glass", c, Color.WHITE, true)
	mb.add_box(paint if not is_patrol else &"car_paint_white", Transform3D(Basis.IDENTITY, Vector3(0.0, cab_top + 0.03, 0.3)),
			Vector3((hw - 0.08) * 2.0 * 0.93 + 0.04, 0.06, 1.95))
	# Pillars.
	for sx: float in [-1.0, 1.0]:
		mb.add_box(paint, Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.1), (cab_bottom + cab_top) * 0.5, 0.35)),
				Vector3(0.06, cab_top - cab_bottom, 0.1))
	# Bumpers, grille, lights.
	mb.add_box(&"car_chrome", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, -hl - 0.05)), Vector3(WIDTH, 0.16, 0.12))
	mb.add_box(&"car_chrome", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, hl + 0.05)), Vector3(WIDTH, 0.16, 0.12))
	mb.add_box(&"car_trim", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, -hl - 0.005)), Vector3(0.9, 0.22, 0.02))
	for sx: float in [-1.0, 1.0]:
		mb.add_box(&"car_headlight", Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.3), 0.72, -hl - 0.01)),
				Vector3(0.36, 0.16, 0.03))
		mb.add_box(&"car_taillight", Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.25), 0.78, hl + 0.01)),
				Vector3(0.3, 0.14, 0.03))
	# Wheels.
	var wheel_basis: Basis = Basis(Vector3.BACK, PI * 0.5)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			# The cylinder grows along the basis +Y, which wheel_basis turns to -X.
			var p: Vector3 = Vector3(sx * (hw - 0.12) + 0.13, WHEEL_RADIUS, sz * (hl - 0.95))
			mb.add_cylinder(&"car_tire", p, WHEEL_RADIUS, WHEEL_RADIUS, 0.26, 10, wheel_basis)
	if is_taxi:
		mb.add_box(&"car_headlight", Transform3D(Basis.IDENTITY, Vector3(0.0, cab_top + 0.18, 0.4)), Vector3(0.6, 0.22, 0.25))
	return mb.commit()


## Light bar for the patrol car as separate meshes (red half, blue half) so they can blink.
static func add_patrol_lightbar(car: Node3D) -> void:
	var cab_top: float = BODY_TOP + 0.55
	var base: MeshInstance3D = MeshInstance3D.new()
	var bmb: WorldMeshBuilder = WorldMeshBuilder.new()
	bmb.add_box(&"car_trim", Transform3D(Basis.IDENTITY, Vector3(0.0, cab_top + 0.1, 0.25)), Vector3(1.4, 0.06, 0.3))
	bmb.add_box(&"lightbar_red", Transform3D(Basis.IDENTITY, Vector3(-0.36, cab_top + 0.2, 0.25)), Vector3(0.64, 0.14, 0.26))
	bmb.add_box(&"lightbar_blue", Transform3D(Basis.IDENTITY, Vector3(0.36, cab_top + 0.2, 0.25)), Vector3(0.64, 0.14, 0.26))
	base.mesh = bmb.commit()
	base.name = "LightBar"
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(base)

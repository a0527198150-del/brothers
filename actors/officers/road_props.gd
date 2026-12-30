class_name RoadProps
extends Node3D
## Police street furniture for roadblocks and scenes: traffic cones, barrier boards and tape, one mesh per set. Made by
## code; removes itself when its owner calls clear(). The barriers are solid (vehicles have to stop), cones are not.
## [codeblock]
## var props: RoadProps = RoadProps.make_roadblock(junction_centre, road_yaw, 7.0)
## world_root.add_child(props)
## [/codeblock]

const CONE_ORANGE: Color = Color(0.95, 0.33, 0.04)
const CONE_WHITE: Color = Color(0.93, 0.93, 0.92)
const BARRIER_RED: Color = Color(0.75, 0.06, 0.05)
const TAPE_YELLOW: Color = Color(0.96, 0.8, 0.06)
const VIEW_M: float = 90.0

static var _mats: Dictionary[StringName, Material] = {}


## Cones at [param points] (world positions).
static func make_cones(points: PackedVector3Array) -> RoadProps:
	var props: RoadProps = RoadProps.new()
	props.name = "Cones"
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	for p: Vector3 in points:
		_cone(kit, p)
	props._commit(kit)
	return props


## A road closed by barriers and cones on both sides of the patrol car that stands across it. [param road_yaw]: driving
## direction (+Z of a car), [param half_road]: half of the road's width.
static func make_roadblock(center: Vector3, road_yaw: float, half_road: float) -> RoadProps:
	var props: RoadProps = RoadProps.new()
	props.name = "Roadblock"
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	var basis: Basis = Basis(Vector3.UP, road_yaw)
	var width: float = maxf(half_road - 3.0, 1.2)
	for side: float in [1.0, -1.0]:
		var at: Vector3 = center + basis * Vector3(side * (3.0 + width * 0.5), 0.0, 0.0)
		_barrier(kit, Transform3D(basis, at), width)
		props._add_wall(Transform3D(basis, at + Vector3.UP * 0.55), Vector3(width, 1.1, 0.4))
		for i: int in 3:
			for way: float in [1.0, -1.0]:
				_cone(kit, center + basis * Vector3(side * (1.2 + 2.2 * float(i)), 0.0, way * (3.4 + 0.5 * float(i))))
	props._commit(kit)
	return props


## Yellow tape on posts round a scene of [param half] metres half size (one mesh, not solid).
static func make_tape(center: Vector3, yaw: float, half: Vector2, text: String = "") -> RoadProps:
	var props: RoadProps = RoadProps.new()
	props.name = "Tape"
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	var basis: Basis = Basis(Vector3.UP, yaw)
	var corners: Array[Vector3] = [Vector3(half.x, 0, half.y), Vector3(-half.x, 0, half.y), Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y)]
	for i: int in 4:
		var a: Vector3 = center + basis * corners[i]
		var b: Vector3 = center + basis * corners[(i + 1) % 4]
		kit.add_box(&"dark", Vector3(0.05, 1.05, 0.05), Transform3D(Basis.IDENTITY, a + Vector3.UP * 0.52))
		kit.add_cylinder(&"dark", 0.16, 0.05, Transform3D(Basis.IDENTITY, a + Vector3.UP * 0.03), 10)
		var dir: Vector3 = (b - a).normalized()
		kit.add_box(&"tape", Vector3(0.01, 0.09, a.distance_to(b)), Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), (a + b) * 0.5 + Vector3.UP * 0.98))
	props._commit(kit)
	if not text.is_empty():
		for i: int in 4:
			var side_dir: Vector3 = (corners[(i + 1) % 4] - corners[i]).normalized()
			var out: Vector3 = basis * side_dir.cross(Vector3.UP)
			var mid: Vector3 = center + basis * ((corners[i] + corners[(i + 1) % 4]) * 0.5)
			if out.dot(mid - center) < 0.0:
				out = -out
			var label: Label3D = Label3D.new()
			label.text = text
			label.font = UIManager.get_font(&"ui_black")
			label.font_size = 48
			label.pixel_size = 0.0014
			label.outline_size = 0
			label.modulate = Color(0.04, 0.04, 0.04)
			label.position = mid + Vector3.UP * 0.98 + out * 0.012
			label.rotation.y = atan2(out.x, out.z)
			label.visibility_range_end = 30.0
			props.add_child(label)
	return props


## Fades nothing, just goes.
func clear() -> void:
	queue_free()


static func _cone(kit: VehicleMeshKit, p: Vector3) -> void:
	kit.add_box(&"dark", Vector3(0.36, 0.035, 0.36), Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.02))
	var body: Array[Vector3] = [Vector3(0.14, 0.03, 0.12), Vector3(0.105, 0.27, 0.095), Vector3(0.075, 0.45, 0.06), Vector3(0.045, 0.66, 0.0)]
	var ids: Array[StringName] = [&"orange", &"white", &"orange"]
	for i: int in 3:
		var mesh: CylinderMesh = CylinderMesh.new()
		mesh.bottom_radius = body[i].x
		mesh.top_radius = body[i + 1].x
		mesh.height = body[i + 1].y - body[i].y
		mesh.radial_segments = 12
		mesh.rings = 0
		mesh.cap_bottom = false
		kit.append_mesh(ids[i], mesh, Transform3D(Basis.IDENTITY, p + Vector3.UP * (body[i].y + mesh.height * 0.5)))


static func _barrier(kit: VehicleMeshKit, xform: Transform3D, width: float) -> void:
	for side: float in [1.0, -1.0]:
		for lean: float in [1.0, -1.0]:
			kit.add_box(&"dark", Vector3(0.05, 1.1, 0.05), xform * Transform3D(Basis(Vector3.RIGHT, 0.28 * lean), Vector3((width * 0.5 - 0.15) * side, 0.52, 0.15 * lean)))
	for row: int in 2:
		var count: int = maxi(roundi(width / 0.35), 2)
		for i: int in count:
			var w: float = width / float(count)
			kit.add_box(&"red" if (i + row) % 2 == 0 else &"white", Vector3(w, 0.2, 0.03), xform * Transform3D(Basis.IDENTITY,
					Vector3(-width * 0.5 + w * (float(i) + 0.5), 0.98 - 0.36 * float(row), 0.0)))


func _add_wall(xform: Transform3D, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.collision_mask = 0
	body.transform = xform
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)


func _commit(kit: VehicleMeshKit) -> void:
	if _mats.is_empty():
		_mats = {&"orange": UnitVehicleModel._paint(CONE_ORANGE, 0.6), &"white": UnitVehicleModel._paint(CONE_WHITE, 0.45),
				&"red": UnitVehicleModel._paint(BARRIER_RED, 0.5), &"dark": UnitVehicleModel._paint(Color(0.05, 0.05, 0.055), 0.7),
				&"tape": UnitVehicleModel._paint(TAPE_YELLOW, 0.5)}
	var ids: Array[StringName] = []
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = "Mesh"
	part.mesh = kit.build(_mats, ids)
	part.visibility_range_end = VIEW_M
	add_child(part)

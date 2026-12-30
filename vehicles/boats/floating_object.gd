class_name FloatingObject
extends RigidBody3D
## Something that floats: the smugglers' barrel, the captain's bag with the ledger, a crate, a buoy. A slow boat
## beside it can fish it out (E), or the police dog swims for it.

signal picked_up(object: FloatingObject, by: Node)

const GROUP: StringName = &"floating_objects"
const KIND_BARREL: StringName = &"barrel"
const KIND_BAG: StringName = &"bag"
const KIND_CRATE: StringName = &"crate"
const KIND_BUOY: StringName = &"buoy"
const PICK_RANGE_M: float = 3.2

@export var kind: StringName = KIND_BARREL
@export var object_id: StringName = &""
@export var can_pick_up: bool = true

var _radius: float = 0.3
var _k: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	can_sleep = false
	linear_damp = 0.6
	angular_damp = 1.2
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var shape: Shape3D = null
	match kind:
		KIND_BAG:
			mass = 9.0
			_radius = 0.18
			kit.add_box(&"rubber_black", Vector3(0.52, 0.3, 0.26), Transform3D.IDENTITY)
			kit.add_box(&"steel", Vector3(0.2, 0.04, 0.28), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.06, 0.0)))
			kit.add_tube(&"canvas", PackedVector3Array([Vector3(0.15, 0.15, 0.0), Vector3(0.1, 0.3, 0.0), Vector3(-0.1, 0.3, 0.0), Vector3(-0.15, 0.15, 0.0)]), 0.02, 5)
			var bag: BoxShape3D = BoxShape3D.new()
			bag.size = Vector3(0.52, 0.3, 0.26)
			shape = bag
		KIND_CRATE:
			mass = 40.0
			_radius = 0.35
			kit.add_box(&"wood_plank", Vector3(0.9, 0.7, 0.7), Transform3D.IDENTITY)
			for x: float in [-0.44, 0.44]:
				kit.add_box(&"wood_dark", Vector3(0.05, 0.74, 0.74), Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0)))
			var crate: BoxShape3D = BoxShape3D.new()
			crate.size = Vector3(0.9, 0.7, 0.7)
			shape = crate
		KIND_BUOY:
			mass = 60.0
			_radius = 0.5
			can_pick_up = false
			kit.add_cylinder(&"warn_red", 0.5, 0.5, Transform3D.IDENTITY, 16)
			kit.add_cylinder(&"warn_white", 0.28, 0.9, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, 0.0)), 12)
			kit.add_ellipsoid(&"nav_red", Vector3(0.0, 1.2, 0.0), Vector3.ONE * 0.12, 8, 6)
			var buoy: CylinderShape3D = CylinderShape3D.new()
			buoy.radius = 0.5
			buoy.height = 0.6
			shape = buoy
		_:
			mass = 45.0
			_radius = 0.3
			var lay: Basis = Basis(Vector3.BACK, PI * 0.5)
			kit.add_cylinder(&"stripe_blue", 0.29, 0.88, Transform3D(lay, Vector3.ZERO), 18)
			for x: float in [-0.44, -0.15, 0.15, 0.44]:
				kit.add_cylinder(&"steel_dark", 0.305, 0.035, Transform3D(lay, Vector3(x, 0.0, 0.0)), 18)
			var barrel: CylinderShape3D = CylinderShape3D.new()
			barrel.radius = 0.3
			barrel.height = 0.88
			shape = barrel
	add_child(SpecialMaterials.commit(kit, "Mesh"))
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	if kind == KIND_BARREL:
		cs.rotation.z = PI * 0.5
	add_child(cs)
	_k = mass * 9.8 / (_radius * 1.1)


func _physics_process(_delta: float) -> void:
	WaterProbe.update()
	var level: float = WaterProbe.get_height(global_position.x, global_position.z)
	var depth: float = level + _radius * 0.4 - (global_position.y - _radius * 0.7)
	if depth <= 0.0:
		return
	var rise: float = WaterProbe.get_vertical_speed(global_position.x, global_position.z)
	apply_central_force(Vector3.UP * (_k * minf(depth, _radius * 3.0) + 2.4 * sqrt(_k * mass) * 0.5 * (rise - linear_velocity.y)))
	var flow: Vector3 = WaterProbe.get_flow(global_position.x, global_position.z)
	apply_central_force((flow - Vector3(linear_velocity.x, 0.0, linear_velocity.z)) * mass * 0.9)
	# Lies along the surface.
	var up: Vector3 = WaterProbe.get_normal(global_position.x, global_position.z)
	apply_torque(global_basis.y.cross(up) * mass * _radius * 6.0)


## Takes it out of the water (missions listen to picked_up; the node frees itself).
func pick_up(by: Node) -> bool:
	if not can_pick_up:
		return false
	can_pick_up = false
	picked_up.emit(self, by)
	MissionManager.report_event(&"object_picked_up", object_id if object_id != &"" else kind)
	queue_free()
	return true

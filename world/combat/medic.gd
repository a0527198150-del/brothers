class_name Medic
extends CharacterBody3D
## One of the two medics of an Ambulance: white shirt, orange jacket. Walks to the patient, kneels beside him for a
## few seconds, and walks back carrying his end of the stretcher (the patient lies under a closed blanket).

enum Task { WAIT, TO_PATIENT, TREATING, CARRYING, BACK }

const WALK_MPS: float = 3.3
const CARRY_MPS: float = 1.7
const REACH_M: float = 1.6
const TREAT_S: float = 3.5
const GRAVITY: float = 9.8
const STRETCHER_HALF_M: float = 1.15
const ORANGE: Color = Color(0.93, 0.45, 0.1)

var task: Task = Task.WAIT
var ambulance: Ambulance = null
var index: int = 0
var patient: Node3D = null
var model: HumanModel = null

var _steering: AISteering = AISteering.new()
var _treat_s: float = 0.0
var _facing_yaw: float = 0.0
var _stretcher: MeshInstance3D = null
var _think_s: float = 0.0
var _wanted: Vector3 = Vector3.ZERO


func setup(for_ambulance: Ambulance, medic_index: int) -> void:
	ambulance = for_ambulance
	index = medic_index


func _ready() -> void:
	collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	collision_mask = Constants.PHYSICS_LAYER_WORLD
	add_to_group(LineOfFire.CIVILIANS_GROUP)
	add_to_group(&"medics")
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.76
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.88, 0.0)
	add_child(shape)
	model = HumanModel.new()
	model.look = make_look(index)
	add_child(model)
	if index == 0:
		_stretcher = MeshInstance3D.new()
		_stretcher.name = "Stretcher"
		_stretcher.mesh = make_stretcher_mesh(false)
		_stretcher.material_override = GearModelBuilder.get_material()
		_stretcher.position = Vector3(0.0, 0.78, STRETCHER_HALF_M)
		add_child(_stretcher)


## Look of a medic (men only, like everybody).
static func make_look(medic_index: int) -> HumanLook:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4100 + medic_index * 17
	var look: HumanLook = HumanLook.random_civilian(rng)
	look.shirt_color = Color(0.93, 0.94, 0.95)
	look.long_sleeves = false
	look.has_jacket = true
	look.jacket_color = ORANGE
	look.pants_color = Color(0.13, 0.17, 0.3)
	look.shoes_color = HumanLook.SHOE_BLACK
	look.hat = HumanLook.Hat.NONE
	return look


## Folded frame, or with the patient under a blanket.
static func make_stretcher_mesh(loaded: bool) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var metal: Color = Color(0.72, 0.74, 0.76)
	for side: float in [-1.0, 1.0]:
		GearModelBuilder._cylinder(st, Vector3(side * 0.27, 0.0, -1.1), Vector3(side * 0.27, 0.0, 1.1), 0.018, 0.018, metal)
	GearModelBuilder._box(st, Vector3(0.0, 0.02, 0.0), Vector3(0.52, 0.05, 1.86), Color(0.9, 0.5, 0.12))
	if loaded:
		GearModelBuilder._box(st, Vector3(0.0, 0.12, 0.1), Vector3(0.46, 0.17, 1.5), Color(0.86, 0.88, 0.9))
		GearModelBuilder._box(st, Vector3(0.0, 0.2, 0.05), Vector3(0.3, 0.06, 1.2), Color(0.83, 0.85, 0.88))
		GearModelBuilder._box(st, Vector3(0.0, 0.1, -0.78), Vector3(0.4, 0.09, 0.3), Color(0.95, 0.96, 0.97))
	return st.commit()


func go_to_patient(target: Node3D) -> void:
	patient = target
	task = Task.TO_PATIENT
	_steering.set_goal(self, target.global_position)


func carry_back(loaded: bool = true) -> void:
	task = Task.CARRYING if loaded else Task.BACK
	model.set_pose(HumanModel.Pose.LOCOMOTION)
	if _stretcher != null:
		_stretcher.visible = true
		_stretcher.mesh = make_stretcher_mesh(loaded)
	_steering.set_goal(self, _door())


## Something is in the way for too long: he is there.
func jump_to_patient() -> void:
	if patient != null and is_instance_valid(patient):
		global_position = patient.global_position + Vector3(0.8, 0.05, 0.0)


func is_done_treating() -> bool:
	return task == Task.TREATING and _treat_s >= TREAT_S


func is_at_ambulance() -> bool:
	return _flat(global_position, _door()) < 1.5


func _physics_process(delta: float) -> void:
	if ambulance == null or not ambulance.manual_step:
		step(delta)


func step(delta: float) -> void:
	_think_s -= delta
	if _think_s <= 0.0:
		_think(0.1 - _think_s)
		_think_s = 0.1
	velocity.x = _wanted.x
	velocity.z = _wanted.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	model.move_speed = Vector2(velocity.x, velocity.z).length()
	model.rotation.y = lerp_angle(model.rotation.y, _facing_yaw, 1.0 - exp(-8.0 * delta))
	if _stretcher != null:
		_stretcher.position = Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y)) * STRETCHER_HALF_M + Vector3.UP * 0.78
		_stretcher.rotation.y = model.rotation.y


func _think(delta: float) -> void:
	_wanted = Vector3.ZERO
	match task:
		Task.TO_PATIENT:
			if patient == null or not is_instance_valid(patient):
				task = Task.WAIT
				return
			if _flat(global_position, patient.global_position) <= REACH_M:
				task = Task.TREATING
				_treat_s = 0.0
				_face(patient.global_position)
				model.set_pose(HumanModel.Pose.KNEEL_WORK)
				if _stretcher != null:
					_stretcher.visible = false
				return
			_walk(patient.global_position, WALK_MPS, delta)
		Task.TREATING:
			_treat_s += delta
		Task.CARRYING, Task.BACK:
			if index == 1 and is_instance_valid(ambulance) and not ambulance.medics.is_empty():
				# The second man walks at the other end of the stretcher.
				var lead: Medic = ambulance.medics[0]
				var spot: Vector3 = lead.global_position + Vector3(sin(lead.model.rotation.y), 0.0, cos(lead.model.rotation.y)) * STRETCHER_HALF_M * 2.0
				if _flat(spot, global_position) > 0.25:
					_wanted = (spot - global_position)
					_wanted.y = 0.0
					_wanted = _wanted.limit_length(CARRY_MPS * 1.6)
				_facing_yaw = lead._facing_yaw
				return
			if not is_at_ambulance():
				_walk(_door(), CARRY_MPS if task == Task.CARRYING else WALK_MPS, delta)


func _walk(to: Vector3, speed: float, delta: float) -> void:
	if _steering.waypoints.is_empty():
		_steering.set_goal(self, to)
	_wanted = _steering.desired_velocity(self, speed, delta, [get_rid()])
	if _wanted.length() > 0.1:
		_face(global_position + _wanted)


func _door() -> Vector3:
	return ambulance.to_global(Vector3(0.0, 0.0, -3.4))


func _face(point: Vector3) -> void:
	var direction: Vector3 = point - global_position
	if Vector2(direction.x, direction.z).length() > 0.05:
		_facing_yaw = atan2(-direction.x, -direction.z)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

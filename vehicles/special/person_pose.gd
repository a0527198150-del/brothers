class_name PersonPose
extends RefCounted
## Extra body poses that boats, trains and aircraft need on top of HumanModel's own: sitting on a bench or a
## seat, holding a pole, holding a wheel, swimming / waving in the water, hanging on a life ring. They write the bones
## directly, so the model's own animation is switched off while such a pose is used (release() gives it back).

const DEG: float = PI / 180.0
const HIPS_REST: StringName = &"person_pose_hips"


## The HumanModel of [param person] (himself, his property "model", or a child), or null.
static func model_of(person: Node3D) -> HumanModel:
	if person == null:
		return null
	if person is HumanModel:
		return person as HumanModel
	var m: Variant = person.get(&"model")
	if m is HumanModel:
		return m
	for child: Node in person.get_children():
		if child is HumanModel:
			return child as HumanModel
	return null


## Sits on a seat whose top is [param seat_height] above the floor. [param variant] varies hands and head.
static func sit(person: Node3D, seat_height: float = 0.46, variant: int = 0) -> void:
	var m: HumanModel = _take(person)
	if m == null:
		return
	_reset(m)
	var v: float = float(variant % 5)
	_bone(m, HumanModel.THIGH_L, 88.0, 0.0, -5.0)
	_bone(m, HumanModel.THIGH_R, 88.0, 0.0, 5.0)
	_bone(m, HumanModel.SHIN_L, -86.0, 0.0, 0.0)
	_bone(m, HumanModel.SHIN_R, -86.0 + 6.0 * (v - 2.0), 0.0, 0.0)
	_bone(m, HumanModel.SPINE, 4.0, 0.0, 0.0)
	_bone(m, HumanModel.HEAD, 4.0 + 3.0 * (v - 2.0), (v - 2.0) * 16.0, 0.0)
	_bone(m, HumanModel.ARM_L, 34.0, 0.0, -8.0)
	_bone(m, HumanModel.ARM_R, 34.0, 0.0, 8.0)
	_bone(m, HumanModel.FOREARM_L, 38.0, 0.0, 14.0)
	_bone(m, HumanModel.FOREARM_R, 38.0, 0.0, -14.0)
	_hips_to(m, seat_height + 0.09)


## Stands in a moving car: a hand on the bar overhead or on a pole, or a phone in his hand.
static func hold_pole(person: Node3D, variant: int = 0) -> void:
	var m: HumanModel = _take(person)
	if m == null:
		return
	_reset(m)
	var right: bool = variant % 2 == 0
	var arm: int = HumanModel.ARM_R if right else HumanModel.ARM_L
	var fore: int = HumanModel.FOREARM_R if right else HumanModel.FOREARM_L
	var side: float = 1.0 if right else -1.0
	match variant % 4:
		0, 1: # the bar over his head
			_bone(m, arm, 150.0, 0.0, 7.0 * side)
			_bone(m, fore, 12.0, 0.0, 0.0)
		2: # a pole in front of him
			_bone(m, arm, 52.0, 0.0, 5.0 * side)
			_bone(m, fore, 52.0, 0.0, 0.0)
		_: # just stands, one hand in front of him (a phone, a paper)
			_bone(m, arm, 18.0, 0.0, 7.0 * side)
			_bone(m, fore, 78.0, 0.0, -16.0 * side)
	_bone(m, HumanModel.ARM_L if right else HumanModel.ARM_R, 6.0, 0.0, -9.0 * side)
	_bone(m, HumanModel.THIGH_L, 3.0, 0.0, -5.0)
	_bone(m, HumanModel.THIGH_R, -3.0, 0.0, 5.0)
	_bone(m, HumanModel.HEAD, float(variant % 3) * 5.0, float(variant % 5 - 2) * 14.0, 0.0)


## Both hands forward on a wheel or controls, standing ([param seated] = sitting).
static func hold_wheel(person: Node3D, seated: bool = false, seat_height: float = 0.46) -> void:
	if seated:
		sit(person, seat_height, 2)
	var m: HumanModel = _take(person)
	if m == null:
		return
	if not seated:
		_reset(m)
		_bone(m, HumanModel.THIGH_L, 2.0, 0.0, -6.0)
		_bone(m, HumanModel.THIGH_R, -2.0, 0.0, 6.0)
	_bone(m, HumanModel.ARM_L, 48.0, 0.0, -6.0)
	_bone(m, HumanModel.ARM_R, 48.0, 0.0, 6.0)
	_bone(m, HumanModel.FOREARM_L, 34.0, 0.0, 12.0)
	_bone(m, HumanModel.FOREARM_R, 34.0, 0.0, -12.0)


## In the water, one arm waving for help; [param t] = seconds (call every frame).
static func swim(person: Node3D, t: float, waving: bool = true) -> void:
	var m: HumanModel = _take(person)
	if m == null:
		return
	_reset(m)
	var s: float = sin(t * 3.1)
	var c: float = cos(t * 3.1)
	_bone(m, HumanModel.SPINE, -8.0, 0.0, s * 4.0)
	_bone(m, HumanModel.HEAD, 12.0, s * 9.0, 0.0)
	_bone(m, HumanModel.ARM_L, 62.0 + s * 14.0, 0.0, -52.0 + c * 16.0)
	_bone(m, HumanModel.FOREARM_L, 24.0, 0.0, 0.0)
	if waving:
		_bone(m, HumanModel.ARM_R, 165.0, 0.0, 14.0 + sin(t * 6.5) * 22.0)
		_bone(m, HumanModel.FOREARM_R, 8.0, 0.0, sin(t * 6.5 + 0.6) * 22.0)
	else:
		_bone(m, HumanModel.ARM_R, 62.0 - s * 14.0, 0.0, 52.0 - c * 16.0)
		_bone(m, HumanModel.FOREARM_R, 24.0, 0.0, 0.0)
	_bone(m, HumanModel.THIGH_L, 20.0 + c * 18.0, 0.0, -6.0)
	_bone(m, HumanModel.THIGH_R, 20.0 - c * 18.0, 0.0, 6.0)
	_bone(m, HumanModel.SHIN_L, -30.0, 0.0, 0.0)
	_bone(m, HumanModel.SHIN_R, -30.0, 0.0, 0.0)


## Both arms over a life ring in front of the chest.
static func hold_ring(person: Node3D) -> void:
	var m: HumanModel = _take(person)
	if m == null:
		return
	_reset(m)
	_bone(m, HumanModel.SPINE, -14.0, 0.0, 0.0)
	_bone(m, HumanModel.HEAD, 16.0, 0.0, 0.0)
	_bone(m, HumanModel.ARM_L, 78.0, 0.0, -18.0)
	_bone(m, HumanModel.ARM_R, 78.0, 0.0, 18.0)
	_bone(m, HumanModel.FOREARM_L, 40.0, 0.0, 50.0)
	_bone(m, HumanModel.FOREARM_R, 40.0, 0.0, -50.0)
	_bone(m, HumanModel.THIGH_L, 14.0, 0.0, -4.0)
	_bone(m, HumanModel.THIGH_R, 14.0, 0.0, 4.0)


## Points straight ahead with one arm (the man in the train who shows where the suspect ran).
static func point(person: Node3D) -> void:
	var m: HumanModel = _take(person)
	if m == null:
		return
	_reset(m)
	_bone(m, HumanModel.ARM_R, 88.0, 0.0, 6.0)
	_bone(m, HumanModel.FOREARM_R, 4.0, 0.0, 0.0)
	_bone(m, HumanModel.ARM_L, 4.0, 0.0, -9.0)
	_bone(m, HumanModel.THIGH_L, 3.0, 0.0, -5.0)
	_bone(m, HumanModel.THIGH_R, -3.0, 0.0, 5.0)


## Climbing a ladder: hands and feet alternate, [param t] = rungs climbed.
static func climb(person: Node3D, t: float) -> void:
	var m: HumanModel = _take(person)
	if m == null:
		return
	_reset(m)
	var s: float = sin(t * PI)
	_bone(m, HumanModel.ARM_L, 140.0 + s * 22.0, 0.0, -8.0)
	_bone(m, HumanModel.ARM_R, 140.0 - s * 22.0, 0.0, 8.0)
	_bone(m, HumanModel.FOREARM_L, 24.0 - s * 16.0, 0.0, 0.0)
	_bone(m, HumanModel.FOREARM_R, 24.0 + s * 16.0, 0.0, 0.0)
	_bone(m, HumanModel.THIGH_L, 42.0 - s * 34.0, 0.0, -6.0)
	_bone(m, HumanModel.THIGH_R, 42.0 + s * 34.0, 0.0, 6.0)
	_bone(m, HumanModel.SHIN_L, -58.0 + s * 40.0, 0.0, 0.0)
	_bone(m, HumanModel.SHIN_R, -58.0 - s * 40.0, 0.0, 0.0)


## Gives the model back to its own animation.
static func release(person: Node3D) -> void:
	var m: HumanModel = model_of(person)
	if m == null:
		return
	m.set_process(true)
	m.set_pose(HumanModel.Pose.LOCOMOTION)
	if m.skeleton != null:
		m.snap_pose()


static func _take(person: Node3D) -> HumanModel:
	var m: HumanModel = model_of(person)
	if m == null:
		return null
	if m.skeleton == null:
		m.build()
	m.set_process(false)
	return m


static func _reset(m: HumanModel) -> void:
	for bone: int in m.skeleton.get_bone_count():
		m.skeleton.set_bone_pose_rotation(bone, Quaternion.IDENTITY)
	m.skeleton.set_bone_pose_position(HumanModel.HIPS, m.skeleton.get_bone_rest(HumanModel.HIPS).origin)


static func _bone(m: HumanModel, bone: int, x: float, y: float, z: float) -> void:
	m.skeleton.set_bone_pose_rotation(bone, Quaternion.from_euler(Vector3(x, y, z) * DEG))


## Puts the hips [param height] above the model's origin.
static func _hips_to(m: HumanModel, height: float) -> void:
	var rest: Vector3 = m.skeleton.get_bone_rest(HumanModel.HIPS).origin
	m.skeleton.set_bone_pose_position(HumanModel.HIPS, Vector3(rest.x, height, rest.z))

class_name HumanModel
extends Node3D
## A procedural person (men and boys only): Skeleton3D + one skinned mesh from HumanMeshBuilder
## (1–2 draw calls), animated in code – no imported animations. The owner sets [member move_speed]
## (m/s, negative = backwards), [member crouching] and the [enum Pose]; poses blend smoothly.
## Model faces -Z.

## Emitted when a foot lands while walking or running.
signal footstep(left_foot: bool)

enum Pose { LOCOMOTION, HANDS_UP, KNEEL_HANDS_ON_HEAD, KNEEL_CUFFED, STAND_CUFFED, PRONE, PRONE_CUFFED,
		SIT_WOUNDED, LUNGE, KNEEL_WORK, STAND_WORK, SHOUT, CRAWL,
		SIT_CELL, SIT_TALK,
		SIT_RIDE, DIRECT_TRAFFIC, LEAN, TALK, SIT_BENCH,
		SIT_CHAIR }

const HIPS: int = HumanMeshBuilder.Bone.HIPS
const SPINE: int = HumanMeshBuilder.Bone.SPINE
const CHEST: int = HumanMeshBuilder.Bone.CHEST
const NECK: int = HumanMeshBuilder.Bone.NECK
const HEAD: int = HumanMeshBuilder.Bone.HEAD
const ARM_L: int = HumanMeshBuilder.Bone.UPPER_ARM_L
const FOREARM_L: int = HumanMeshBuilder.Bone.FOREARM_L
const HAND_L: int = HumanMeshBuilder.Bone.HAND_L
const ARM_R: int = HumanMeshBuilder.Bone.UPPER_ARM_R
const FOREARM_R: int = HumanMeshBuilder.Bone.FOREARM_R
const HAND_R: int = HumanMeshBuilder.Bone.HAND_R
const THIGH_L: int = HumanMeshBuilder.Bone.THIGH_L
const SHIN_L: int = HumanMeshBuilder.Bone.SHIN_L
const FOOT_L: int = HumanMeshBuilder.Bone.FOOT_L
const THIGH_R: int = HumanMeshBuilder.Bone.THIGH_R
const SHIN_R: int = HumanMeshBuilder.Bone.SHIN_R
const FOOT_R: int = HumanMeshBuilder.Bone.FOOT_R

## Arms hang slightly away from the body (degrees).
const ARM_REST_OUT_DEG: float = 7.0
const WALK_STRIDE_M: float = 1.35
const RUN_STRIDE_M: float = 2.35
const BREATH_RATE_HZ: float = 0.27
const MIN_STEP_SPEED: float = 0.4

## What this person looks like. Empty = a random civilian.
@export var look: HumanLook
## Speeds (m/s) where the walk and the run cycles are at full strength.
@export var walk_speed_ref: float = 1.6
@export var run_speed_ref: float = 5.6
## Pose blending speed (1/s).
@export var blend_rate: float = 9.0
## Animation update interval for far people (0 = every frame).
@export var anim_interval_s: float = 0.0

## Signed ground speed (m/s), set by the owner every frame.
var move_speed: float = 0.0
## Crouched locomotion.
var crouching: bool = false
## Current pose.
var pose: Pose = Pose.LOCOMOTION
## Upper-body pose laid over the pose (HumanOverlay.Kind: weapons, binoculars, shield ...); 0 = none.
var overlay: int = 0
## Where the overlay aims (degrees, up is positive) and the progress 0..1 of its movement.
var aim_pitch_deg: float = 0.0
var overlay_t: float = 0.0
var skeleton: Skeleton3D
var mesh_instance: MeshInstance3D

var _rest: PackedVector3Array = PackedVector3Array()
var _current: Array[Quaternion] = []
var _target: PackedVector3Array = PackedVector3Array()
var _hips_offset: Vector3 = Vector3.ZERO
var _hips_offset_target: Vector3 = Vector3.ZERO
var _phase: float = 0.0
var _time: float = 0.0
var _last_step_sign: float = 1.0
var _accum_s: float = 0.0
var _scale: float = 1.0


func _ready() -> void:
	# The drone's thermal picture finds everybody by this group.
	add_to_group(&"human_models")
	if skeleton == null:
		build()


func _process(delta: float) -> void:
	if anim_interval_s > 0.0:
		_accum_s += delta
		if _accum_s < anim_interval_s:
			return
		delta = _accum_s
		_accum_s = 0.0
	animate(delta)


## (Re)builds the skeleton and the mesh for [param new_look] (or [member look]).
func build(new_look: HumanLook = null) -> void:
	if new_look != null:
		look = new_look
	if look == null:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.randomize()
		look = HumanLook.random_civilian(rng)
	if skeleton != null:
		skeleton.queue_free()
	_scale = look.height_m / HumanMeshBuilder.REFERENCE_HEIGHT_M
	var joints: PackedVector3Array = HumanMeshBuilder.compute_joints(look)
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	_rest.resize(HumanMeshBuilder.BONE_COUNT)
	for bone: int in HumanMeshBuilder.BONE_COUNT:
		skeleton.add_bone(HumanMeshBuilder.BONE_NAMES[bone])
	for bone: int in HumanMeshBuilder.BONE_COUNT:
		var parent: int = HumanMeshBuilder.BONE_PARENTS[bone]
		skeleton.set_bone_parent(bone, parent)
		var local: Vector3 = joints[bone] if parent < 0 else joints[bone] - joints[parent]
		_rest[bone] = local
		skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, local))
	skeleton.reset_bone_poses()
	add_child(skeleton)
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "Body"
	mesh_instance.mesh = HumanMeshBuilder.build_mesh(look)
	mesh_instance.skin = skeleton.create_skin_from_rest_transforms()
	skeleton.add_child(mesh_instance)
	mesh_instance.skeleton = NodePath("..")
	_current.clear()
	for bone: int in HumanMeshBuilder.BONE_COUNT:
		_current.append(Quaternion.IDENTITY)
	_target.resize(HumanMeshBuilder.BONE_COUNT)
	animate(0.0, true)


## Number of draw calls of this person (mesh surfaces; shadows add the same again).
func get_draw_call_count() -> int:
	if mesh_instance == null or mesh_instance.mesh == null:
		return 0
	return mesh_instance.mesh.get_surface_count()


## Height of this person in metres.
func get_height() -> float:
	return look.height_m if look != null else HumanMeshBuilder.REFERENCE_HEIGHT_M


## Sets the pose; it blends in over a short time.
func set_pose(new_pose: Pose) -> void:
	pose = new_pose


## Jumps to the current pose at once (no blending), e.g. after spawning.
func snap_pose() -> void:
	animate(0.0, true)


## World position of a bone (e.g. hands for a prop, head for a marker).
func get_bone_global_position(bone: int) -> Vector3:
	if skeleton == null or not skeleton.is_inside_tree():
		return position
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin


## Advances the procedural animation by [param delta]. [param snap] skips blending.
func animate(delta: float, snap: bool = false) -> void:
	if skeleton == null:
		return
	_time += delta
	for bone: int in HumanMeshBuilder.BONE_COUNT:
		_target[bone] = Vector3.ZERO
	_hips_offset_target = Vector3.ZERO
	match pose:
		Pose.LOCOMOTION:
			_pose_locomotion(delta)
		Pose.HANDS_UP:
			_pose_stand_idle()
			_arms_hands_up()
		Pose.KNEEL_HANDS_ON_HEAD:
			_legs_kneel()
			_arms_on_head()
		Pose.KNEEL_CUFFED:
			_legs_kneel()
			_arms_cuffed()
		Pose.STAND_CUFFED:
			_pose_stand_idle()
			_arms_cuffed()
		Pose.PRONE:
			_body_prone()
			_rot(ARM_L, 150.0, 0.0, -20.0)
			_rot(ARM_R, 150.0, 0.0, 20.0)
			_rot(FOREARM_L, 20.0, 0.0, 0.0)
			_rot(FOREARM_R, 20.0, 0.0, 0.0)
		Pose.PRONE_CUFFED:
			_body_prone()
			_arms_cuffed()
		Pose.SIT_WOUNDED:
			_pose_sit_wounded()
		Pose.LUNGE:
			_pose_lunge()
		Pose.KNEEL_WORK:
			_pose_kneel_work()
		Pose.STAND_WORK:
			_pose_stand_idle()
			_rot(ARM_L, 55.0, 0.0, -10.0)
			_rot(ARM_R, 55.0, 0.0, 10.0)
			_rot(FOREARM_L, 45.0, 0.0, 0.0)
			_rot(FOREARM_R, 45.0, 0.0, 0.0)
			_rot(SPINE, -12.0, 0.0, 0.0)
		Pose.SHOUT:
			_pose_stand_idle()
			_rot(ARM_R, 80.0, 0.0, 8.0)
			_rot(FOREARM_R, 10.0, 0.0, 0.0)
			_rot(HAND_R, -60.0, 0.0, 0.0)
			_rot(CHEST, -4.0, 0.0, 0.0)
		Pose.CRAWL:
			_pose_crawl(delta)
		Pose.SIT_CELL:
			_pose_sit_indoors(false)
		Pose.SIT_TALK:
			_pose_sit_indoors(true)
		Pose.SIT_RIDE:
			_pose_sit(68.0, 16.0)
			_rot(ARM_L, 48.0, 0.0, -10.0)
			_rot(ARM_R, 48.0, 0.0, 10.0)
			_rot(FOREARM_L, 28.0, 0.0, 0.0)
			_rot(FOREARM_R, 28.0, 0.0, 0.0)
			_rot(SPINE, -10.0, 0.0, 0.0)
		Pose.DIRECT_TRAFFIC:
			# One palm up to stop a lane, the other arm waves the next one through.
			_pose_stand_idle()
			_rot(ARM_L, 88.0, 0.0, -8.0)
			_rot(HAND_L, 65.0, 0.0, 0.0)
			_rot(ARM_R, 10.0, 0.0, 82.0)
			_rot(FOREARM_R, 40.0 + 40.0 * sin(_time * 4.2), 0.0, 0.0)
		Pose.LEAN:
			_pose_stand_idle()
			_rot(SPINE, 7.0, 0.0, 0.0)
			_rot(THIGH_L, 14.0, 0.0, -2.0)
			_rot(SHIN_L, -20.0, 0.0, 0.0)
			_rot(ARM_L, 24.0, 0.0, 14.0)
			_rot(ARM_R, 24.0, 0.0, -14.0)
			_rot(FOREARM_L, 82.0, 0.0, 34.0)
			_rot(FOREARM_R, 82.0, 0.0, -34.0)
		Pose.TALK:
			_pose_stand_idle()
			_rot(ARM_R, 22.0 + 14.0 * sin(_time * 2.6), 0.0, 14.0)
			_rot(FOREARM_R, 62.0 + 18.0 * sin(_time * 2.6 + 0.7), 0.0, 0.0)
			_rot(HEAD, 3.0 * sin(_time * 1.9), 0.0, 0.0)
		Pose.SIT_BENCH:
			_pose_sit(84.0, 6.0)
			_rot(ARM_L, 34.0, 0.0, -4.0)
			_rot(ARM_R, 34.0, 0.0, 4.0)
			_rot(FOREARM_L, 40.0, 0.0, 0.0)
			_rot(FOREARM_R, 40.0, 0.0, 0.0)
		Pose.SIT_CHAIR:
			_pose_sit_chair()
	if overlay != 0:
		_target = HumanOverlay.apply(_target, overlay, aim_pitch_deg, overlay_t)
	_apply(delta, snap)


# --- poses ------------------------------------------------------------------------------------

func _rot(bone: int, x_deg: float, y_deg: float, z_deg: float) -> void:
	_target[bone] = Vector3(x_deg, y_deg, z_deg)


func _add_rot(bone: int, x_deg: float, y_deg: float, z_deg: float) -> void:
	_target[bone] += Vector3(x_deg, y_deg, z_deg)


func _pose_stand_idle() -> void:
	var breath: float = sin(_time * TAU * BREATH_RATE_HZ)
	_rot(CHEST, breath * 1.4, 0.0, 0.0)
	_rot(NECK, -breath * 0.8, 0.0, 0.0)
	_rot(ARM_L, 0.0, 0.0, -ARM_REST_OUT_DEG - breath * 1.0)
	_rot(ARM_R, 0.0, 0.0, ARM_REST_OUT_DEG + breath * 1.0)
	_rot(FOREARM_L, 8.0, 0.0, 0.0)
	_rot(FOREARM_R, 8.0, 0.0, 0.0)
	_hips_offset_target = Vector3(0.0, breath * 0.003 * _scale, 0.0)


## Sitting on something about 0.45 m high: leaning on the knees (cell bench), or the arms on a table.
func _pose_sit_indoors(at_table: bool) -> void:
	var breath: float = sin(_time * TAU * BREATH_RATE_HZ)
	var turn: float = sin(_time * 0.37 + _scale * 40.0)
	_rot(THIGH_L, 84.0, 0.0, -5.0)
	_rot(THIGH_R, 84.0, 0.0, 5.0)
	_rot(SHIN_L, -86.0, 0.0, 0.0)
	_rot(SHIN_R, -86.0, 0.0, 0.0)
	_rot(SPINE, -6.0 if at_table else -16.0, 0.0, 0.0)
	_rot(CHEST, breath * 1.6 - (2.0 if at_table else 8.0), 0.0, 0.0)
	_rot(NECK, 2.0 - breath, turn * 5.0, 0.0)
	_rot(HEAD, 2.0 if at_table else -4.0, turn * 9.0, 0.0)
	var arm: float = 40.0 if at_table else 30.0
	var bend: float = 62.0 if at_table else 44.0
	_rot(ARM_L, arm, 0.0, -9.0)
	_rot(ARM_R, arm, 0.0, 9.0)
	_rot(FOREARM_L, bend, 0.0, 16.0)
	_rot(FOREARM_R, bend, 0.0, -16.0)
	_hips_offset_target = Vector3(0.0, -0.46 * _scale, 0.0)


func _pose_locomotion(delta: float) -> void:
	var speed: float = absf(move_speed)
	var direction: float = 1.0 if move_speed >= 0.0 else -1.0
	var run_t: float = clampf((speed - walk_speed_ref) / maxf(run_speed_ref - walk_speed_ref, 0.01), 0.0, 1.0)
	var move_t: float = clampf(speed / maxf(walk_speed_ref, 0.01), 0.0, 1.0)
	var stride: float = lerpf(WALK_STRIDE_M, RUN_STRIDE_M, run_t) * _scale
	_phase = fposmod(_phase + direction * speed * delta / stride, 1.0)
	var s: float = sin(_phase * TAU)
	var c: float = cos(_phase * TAU) * direction
	_pose_stand_idle()
	if move_t > 0.01:
		var thigh_amp: float = lerpf(26.0, 46.0, run_t) * move_t
		var knee_amp: float = lerpf(38.0, 95.0, run_t) * move_t
		var arm_amp: float = lerpf(18.0, 48.0, run_t) * move_t
		_rot(THIGH_L, s * thigh_amp + run_t * 8.0, 0.0, 0.0)
		_rot(THIGH_R, -s * thigh_amp + run_t * 8.0, 0.0, 0.0)
		_rot(SHIN_L, -maxf(0.0, c) * knee_amp - 6.0 * move_t, 0.0, 0.0)
		_rot(SHIN_R, -maxf(0.0, -c) * knee_amp - 6.0 * move_t, 0.0, 0.0)
		_rot(FOOT_L, maxf(0.0, -s) * 12.0 * move_t, 0.0, 0.0)
		_rot(FOOT_R, maxf(0.0, s) * 12.0 * move_t, 0.0, 0.0)
		_rot(ARM_L, -s * arm_amp, 0.0, -ARM_REST_OUT_DEG - run_t * 4.0)
		_rot(ARM_R, s * arm_amp, 0.0, ARM_REST_OUT_DEG + run_t * 4.0)
		_rot(FOREARM_L, lerpf(14.0, 85.0, run_t) * move_t + 8.0, 0.0, 0.0)
		_rot(FOREARM_R, lerpf(14.0, 85.0, run_t) * move_t + 8.0, 0.0, 0.0)
		_rot(HIPS, 0.0, s * 6.0 * move_t, 0.0)
		_rot(CHEST, -run_t * 6.0, -s * 9.0 * move_t, 0.0)
		_rot(SPINE, -run_t * 9.0 * direction, 0.0, 0.0)
		_rot(HEAD, run_t * 8.0, 0.0, 0.0)
		_hips_offset_target = Vector3(0.0, -absf(s) * lerpf(0.025, 0.06, run_t) * move_t * _scale, 0.0)
		var step_sign: float = signf(s)
		if speed > MIN_STEP_SPEED and step_sign != 0.0 and step_sign != _last_step_sign:
			footstep.emit(step_sign > 0.0)
		if step_sign != 0.0:
			_last_step_sign = step_sign
	if crouching:
		_add_rot(THIGH_L, 70.0, 0.0, -4.0)
		_add_rot(THIGH_R, 70.0, 0.0, 4.0)
		_add_rot(SHIN_L, -105.0, 0.0, 0.0)
		_add_rot(SHIN_R, -105.0, 0.0, 0.0)
		_add_rot(FOOT_L, 32.0, 0.0, 0.0)
		_add_rot(FOOT_R, 32.0, 0.0, 0.0)
		_add_rot(SPINE, -22.0, 0.0, 0.0)
		_add_rot(HEAD, 14.0, 0.0, 0.0)
		_add_rot(ARM_L, 25.0, 0.0, 0.0)
		_add_rot(ARM_R, 25.0, 0.0, 0.0)
		_add_rot(FOREARM_L, 30.0, 0.0, 0.0)
		_add_rot(FOREARM_R, 30.0, 0.0, 0.0)
		_hips_offset_target += Vector3(0.0, -0.33 * _scale, 0.06 * _scale)


func _legs_kneel() -> void:
	_rot(THIGH_L, 4.0, 0.0, -3.0)
	_rot(THIGH_R, 4.0, 0.0, 3.0)
	_rot(SHIN_L, -96.0, 0.0, 0.0)
	_rot(SHIN_R, -96.0, 0.0, 0.0)
	_rot(FOOT_L, -78.0, 0.0, 0.0)
	_rot(FOOT_R, -78.0, 0.0, 0.0)
	var breath: float = sin(_time * TAU * BREATH_RATE_HZ)
	_rot(CHEST, breath * 1.2 - 3.0, 0.0, 0.0)
	_rot(HEAD, 10.0, 0.0, 0.0)
	_hips_offset_target = Vector3(0.0, -0.4 * _scale, 0.0)


func _arms_hands_up() -> void:
	_rot(ARM_L, 8.0, 0.0, -86.0)
	_rot(ARM_R, 8.0, 0.0, 86.0)
	_rot(FOREARM_L, 0.0, 0.0, -84.0)
	_rot(FOREARM_R, 0.0, 0.0, 84.0)
	_rot(HAND_L, 0.0, 0.0, -4.0)
	_rot(HAND_R, 0.0, 0.0, 4.0)


func _arms_on_head() -> void:
	_rot(ARM_L, 12.0, 0.0, -138.0)
	_rot(ARM_R, 12.0, 0.0, 138.0)
	_rot(FOREARM_L, 0.0, 0.0, -112.0)
	_rot(FOREARM_R, 0.0, 0.0, 112.0)


func _arms_cuffed() -> void:
	_rot(ARM_L, -28.0, 0.0, 10.0)
	_rot(ARM_R, -28.0, 0.0, -10.0)
	_rot(FOREARM_L, -10.0, 0.0, 78.0)
	_rot(FOREARM_R, -10.0, 0.0, -78.0)
	_rot(HAND_L, 0.0, 0.0, 0.0)
	_rot(HAND_R, 0.0, 0.0, 0.0)


func _body_prone() -> void:
	_rot(HIPS, -88.0, 0.0, 0.0)
	_rot(HEAD, -25.0, 55.0, 0.0)
	_rot(FOOT_L, -55.0, 0.0, 0.0)
	_rot(FOOT_R, -55.0, 0.0, 0.0)
	_rot(THIGH_L, 0.0, 0.0, -5.0)
	_rot(THIGH_R, 0.0, 0.0, 5.0)
	_hips_offset_target = Vector3(0.0, -0.8 * _scale, 0.0)


## Sitting legs: thighs forward by [param thigh_deg], spread by [param spread_deg] (astride a motorcycle, a bench).
func _pose_sit(thigh_deg: float, spread_deg: float) -> void:
	_rot(THIGH_L, thigh_deg, 0.0, -spread_deg)
	_rot(THIGH_R, thigh_deg, 0.0, spread_deg)
	_rot(SHIN_L, -thigh_deg, 0.0, 0.0)
	_rot(SHIN_R, -thigh_deg, 0.0, 0.0)
	_hips_offset_target = Vector3(0.0, -0.42 * _scale, 0.0)


func _pose_sit_wounded() -> void:
	_rot(SPINE, 8.0, 0.0, 0.0)
	_rot(CHEST, 6.0, 0.0, 0.0)
	_rot(THIGH_L, 84.0, 0.0, -8.0)
	_rot(THIGH_R, 80.0, 0.0, 10.0)
	_rot(SHIN_L, -35.0, 0.0, 0.0)
	_rot(SHIN_R, -70.0, 0.0, 0.0)
	_rot(FOOT_L, 20.0, 0.0, 0.0)
	_rot(FOOT_R, 30.0, 0.0, 0.0)
	_rot(ARM_L, 18.0, 0.0, -14.0)
	_rot(FOREARM_L, 40.0, 0.0, 0.0)
	_rot(ARM_R, 42.0, 0.0, -24.0)
	_rot(FOREARM_R, 95.0, 0.0, 0.0)
	_rot(HEAD, 12.0, 0.0, 0.0)
	_hips_offset_target = Vector3(0.0, -0.8 * _scale, 0.08 * _scale)


func _pose_lunge() -> void:
	_rot(SPINE, -45.0, 0.0, 0.0)
	_rot(CHEST, -15.0, 0.0, 0.0)
	_rot(HEAD, 30.0, 0.0, 0.0)
	_rot(ARM_L, 110.0, 0.0, -12.0)
	_rot(ARM_R, 110.0, 0.0, 12.0)
	_rot(FOREARM_L, 15.0, 0.0, 0.0)
	_rot(FOREARM_R, 15.0, 0.0, 0.0)
	_rot(THIGH_L, 45.0, 0.0, 0.0)
	_rot(SHIN_L, -60.0, 0.0, 0.0)
	_rot(THIGH_R, -35.0, 0.0, 0.0)
	_rot(SHIN_R, -20.0, 0.0, 0.0)
	_hips_offset_target = Vector3(0.0, -0.18 * _scale, 0.0)


func _pose_kneel_work() -> void:
	_rot(THIGH_L, 82.0, 0.0, -6.0)
	_rot(SHIN_L, -84.0, 0.0, 0.0)
	_rot(FOOT_L, 2.0, 0.0, 0.0)
	_rot(THIGH_R, -8.0, 0.0, 6.0)
	_rot(SHIN_R, -92.0, 0.0, 0.0)
	_rot(FOOT_R, -60.0, 0.0, 0.0)
	_rot(SPINE, -22.0, 0.0, 0.0)
	_rot(CHEST, -8.0, 0.0, 0.0)
	_rot(HEAD, 18.0, 0.0, 0.0)
	_rot(ARM_L, 52.0, 0.0, -6.0)
	_rot(ARM_R, 52.0, 0.0, 6.0)
	_rot(FOREARM_L, 38.0, 0.0, 12.0)
	_rot(FOREARM_R, 38.0, 0.0, -12.0)
	var work: float = sin(_time * TAU * 1.6) * 6.0
	_add_rot(ARM_L, work, 0.0, 0.0)
	_add_rot(ARM_R, -work, 0.0, 0.0)
	_hips_offset_target = Vector3(0.0, -0.4 * _scale, 0.0)


## Sits on a chair or a crate (0.45 m), hands on the knees.
func _pose_sit_chair() -> void:
	var breath: float = sin(_time * TAU * BREATH_RATE_HZ)
	_hips_offset_target = Vector3(0.0, -0.44 * _scale, 0.0)
	_rot(THIGH_L, 88.0, 0.0, -5.0)
	_rot(THIGH_R, 88.0, 0.0, 5.0)
	_rot(SHIN_L, -88.0, 0.0, 0.0)
	_rot(SHIN_R, -88.0, 0.0, 0.0)
	_rot(SPINE, -4.0, 0.0, 0.0)
	_rot(CHEST, 2.0 * breath * 0.5, 0.0, 0.0)
	_rot(ARM_L, 38.0, 0.0, -ARM_REST_OUT_DEG)
	_rot(ARM_R, 38.0, 0.0, ARM_REST_OUT_DEG)
	_rot(FOREARM_L, 42.0, 0.0, 0.0)
	_rot(FOREARM_R, 42.0, 0.0, 0.0)


func _pose_crawl(delta: float) -> void:
	var speed: float = absf(move_speed)
	_phase = fposmod(_phase + speed * delta / (0.8 * _scale), 1.0)
	var s: float = sin(_phase * TAU) * clampf(speed / 0.5, 0.0, 1.0)
	_pose_sit_wounded()
	_add_rot(ARM_L, s * 10.0, 0.0, 0.0)
	_add_rot(THIGH_R, -s * 8.0, 0.0, 0.0)


func _apply(delta: float, snap: bool) -> void:
	var weight: float = 1.0 if snap else 1.0 - exp(-blend_rate * delta)
	for bone: int in HumanMeshBuilder.BONE_COUNT:
		var target: Quaternion = Quaternion.from_euler(_target[bone] * (PI / 180.0))
		_current[bone] = _current[bone].slerp(target, weight).normalized()
		skeleton.set_bone_pose_rotation(bone, _current[bone])
	_hips_offset = _hips_offset.lerp(_hips_offset_target, weight)
	skeleton.set_bone_pose_position(HIPS, _rest[HIPS] + _hips_offset)

class_name GearRig
extends Node
## Puts gear models on a HumanModel: what is in the right hand, a shield on the left arm, the pistol in the
## holster, a long gun on the back. Works for the player, partners and suspects. Models: GearModelBuilder.

const HAND_R: int = HumanMeshBuilder.Bone.HAND_R
const FOREARM_L: int = HumanMeshBuilder.Bone.FOREARM_L
const CHEST: int = HumanMeshBuilder.Bone.CHEST
const HIPS: int = HumanMeshBuilder.Bone.HIPS

var model: HumanModel = null
var hand_id: StringName = &""

var _skeleton: Skeleton3D = null
var _hand: MeshInstance3D = null
var _shield: MeshInstance3D = null
var _holster: MeshInstance3D = null
var _back: MeshInstance3D = null
var _shield_on: bool = false
var _holster_on: bool = false
var _back_id: StringName = &""


func setup(human: HumanModel) -> void:
	model = human
	_ensure()


## Shows [param model_id] in the right hand (&"" = empty hand).
func set_hand(model_id: StringName) -> void:
	hand_id = model_id
	if not _ensure():
		return
	_hand.mesh = GearModelBuilder.get_mesh(model_id) if model_id != &"" else null
	_hand.visible = _hand.mesh != null


func set_shield(on: bool) -> void:
	_shield_on = on
	if not _ensure():
		return
	if on and _shield == null:
		_shield = _attach(FOREARM_L, &"shield", Transform3D(Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0))
				* Basis(Vector3.RIGHT, deg_to_rad(-6.0)), Vector3(0.06, -0.2, 0.12)))
	if _shield != null:
		_shield.visible = on


## Pistol grip in the holster on the right hip.
func set_holster(on: bool) -> void:
	_holster_on = on
	if not _ensure():
		return
	if on and _holster == null:
		var down: Basis = Basis(Vector3.RIGHT, deg_to_rad(-84.0))
		_holster = _attach(HIPS, &"pistol", Transform3D(down, Vector3(0.205, 0.02, 0.03)))
	if _holster != null:
		_holster.visible = on


## Long gun slung on the back (&"" = none).
func set_back(model_id: StringName) -> void:
	_back_id = model_id
	if not _ensure():
		return
	if model_id != &"" and _back == null:
		var slung: Basis = Basis(Vector3.BACK, deg_to_rad(28.0)) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
		_back = _attach(CHEST, model_id, Transform3D(slung, Vector3(0.05, -0.02, 0.17)))
	if _back != null:
		_back.mesh = GearModelBuilder.get_mesh(model_id) if model_id != &"" else null
		_back.visible = _back.mesh != null


## World position of the muzzle of what he holds.
func get_muzzle() -> Vector3:
	if not _ensure() or _hand.mesh == null:
		return model.global_position + Vector3.UP * 1.35 if model != null and model.is_inside_tree() else Vector3.ZERO
	return _hand.global_transform * GearModelBuilder.get_muzzle(hand_id)


func get_hand_node() -> MeshInstance3D:
	return _hand


## Hides or shows everything (binocular view, undercover handled by the caller).
func set_visible(on: bool) -> void:
	for part: MeshInstance3D in [_hand, _shield, _holster, _back]:
		if part != null and is_instance_valid(part):
			part.visible = on and part.mesh != null
	if on:
		set_shield(_shield_on)
		set_holster(_holster_on)


# Rebuilds the attachments when the model got a new skeleton (new uniform). False = no model yet.
func _ensure() -> bool:
	if model == null or not is_instance_valid(model) or model.skeleton == null:
		return false
	if _skeleton == model.skeleton and is_instance_valid(_hand):
		return true
	_skeleton = model.skeleton
	_shield = null
	_holster = null
	_back = null
	_hand = _attach(HAND_R, &"", hand_transform())
	if hand_id != &"":
		_hand.mesh = GearModelBuilder.get_mesh(hand_id)
		_hand.visible = _hand.mesh != null
	if _shield_on:
		set_shield(true)
	if _holster_on:
		set_holster(true)
	if _back_id != &"":
		set_back(_back_id)
	return true


## Gun frame (barrel -Z, up +Y) in the hand bone's frame (the arm hangs along -Y, its front is -Z).
static func hand_transform() -> Transform3D:
	return Transform3D(Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0)), Vector3(0.0, -0.075, -0.012))


func _attach(bone: int, model_id: StringName, offset: Transform3D) -> MeshInstance3D:
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	attachment.name = "Gear_%d_%s" % [bone, model_id]
	attachment.bone_idx = bone
	_skeleton.add_child(attachment)
	attachment.bone_name = HumanMeshBuilder.BONE_NAMES[bone]
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.transform = offset
	instance.mesh = GearModelBuilder.get_mesh(model_id) if model_id != &"" else null
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attachment.add_child(instance)
	return instance

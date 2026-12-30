class_name PhotoTarget
extends Node3D
## Something worth a photo: a document on a desk, a number plate, a crate with forged plates, a meeting point.
## People are photo subjects by themselves (suspects by their suspect_id). The evidence camera finds targets in the
## group and scores them; photo_taken(ids, quality) goes out on CombatBus and as mission event "photo" (subject = id)
## when the quality reaches [member min_quality].
##   PhotoTarget.place(parent, &"photo_ledger", position, 0.4)

const GROUP: StringName = &"photo_targets"

@export var target_id: StringName = &"photo_target"
## Height of the thing in metres (how big it is in the picture).
@export var height_m: float = 0.5
@export var min_quality: int = 45
@export var enabled: bool = true
## Must be seen from this side (local -Z), 0 = from everywhere.
@export var facing_cone_deg: float = 0.0


static func place(parent: Node, id: StringName, at: Vector3, height: float = 0.5, quality: int = 45) -> PhotoTarget:
	var target: PhotoTarget = PhotoTarget.new()
	target.name = "Photo_%s" % id
	target.target_id = id
	target.height_m = height
	target.min_quality = quality
	parent.add_child(target)
	target.global_position = at
	return target


func _ready() -> void:
	add_to_group(GROUP)


## True when the camera at [param eye] stands on the right side of it.
func faces(eye: Vector3) -> bool:
	if facing_cone_deg <= 0.0:
		return true
	var to_eye: Vector3 = (eye - global_position).normalized()
	return rad_to_deg((-global_basis.z).angle_to(to_eye)) <= facing_cone_deg * 0.5

class_name HitInfo
extends RefCounted
## One hit on a person: passed to take_weapon_hit(info) of Suspect (and anything else that wants details).

var item_id: StringName = &""
var source: Node3D = null
var point: Vector3 = Vector3.ZERO
## Flight direction of the round (from the shooter to the person).
var direction: Vector3 = Vector3.FORWARD
var zone: StringName = CombatMath.ZONE_BODY
## Falloff, pellets, things in between.
var damage_factor: float = 1.0
## Rubber round: puts him down for stun_s, no wound.
var non_lethal: bool = false
var stun_s: float = 0.0
## Never "badly hurt" (partners aim at arms and legs only).
var never_severe: bool = false


## Hit zone of [param person] at [param at]: by height, and sideways from the middle of his body.
static func zone_for(person: Node3D, at: Vector3, shot_direction: Vector3) -> StringName:
	var height: float = 1.78
	var model: HumanModel = person.get("model") as HumanModel
	if model != null:
		height = model.get_height() * (0.72 if model.crouching else 1.0)
	var local: Vector3 = at - person.global_position
	var flat_direction: Vector3 = Vector3(shot_direction.x, 0.0, shot_direction.z).normalized()
	var side: Vector3 = flat_direction.cross(Vector3.UP)
	return CombatMath.hit_zone(CombatTuning.get_default(), local.y / maxf(height, 0.5), local.dot(side))

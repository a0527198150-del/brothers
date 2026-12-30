class_name DroppedWeapon
extends Interactable
## A suspect's weapon on the ground (thrown away with his hands up, or knocked out of his hand). E = into the
## evidence bag: it goes to the evidence room and adds to the case, never into the officer's own locker (partE §7.3).

const DROP_M: float = 1.1
const FALL_S: float = 0.35

var weapon_model: StringName = &"pistol"
var owner_id: StringName = &""

var _mesh: MeshInstance3D = null
var _fall_s: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO


## Drops [param model_id] from [param from] in front of [param suspect_id]; [param throw] = where it slides to.
static func drop(parent: Node, model_id: StringName, from: Vector3, throw: Vector3, suspect_id: StringName) -> DroppedWeapon:
	var weapon: DroppedWeapon = DroppedWeapon.new()
	weapon.name = "DroppedWeapon"
	weapon.weapon_model = model_id
	weapon.owner_id = suspect_id
	weapon.kind = Interactable.KIND_USE
	weapon.prompt_key = "COMBAT_PROMPT_TAKE_WEAPON"
	weapon.range_m = 1.6
	weapon.priority = -1.0
	parent.add_child(weapon)
	weapon.global_position = from
	weapon._start(from, throw)
	return weapon


func _start(from: Vector3, throw: Vector3) -> void:
	var land: Vector3 = from + throw * DROP_M
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(land + Vector3.UP * 0.2, land + Vector3.DOWN * 3.0,
			Constants.PHYSICS_LAYER_WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query) if is_inside_tree() else {}
	_from = from
	_to = (hit["position"] as Vector3) + Vector3.UP * 0.02 if not hit.is_empty() else land + Vector3.DOWN * 1.2
	_mesh = MeshInstance3D.new()
	_mesh.mesh = GearModelBuilder.get_mesh(weapon_model)
	_mesh.rotation = Vector3(0.0, 0.7, PI * 0.5)
	add_child(_mesh)
	_fall_s = FALL_S
	interaction_completed.connect(_on_taken)


func _process(delta: float) -> void:
	if _fall_s <= 0.0:
		set_process(false)
		return
	_fall_s -= delta
	var t: float = 1.0 - clampf(_fall_s / FALL_S, 0.0, 1.0)
	global_position = _from.lerp(_to, t) + Vector3.UP * (1.0 - t * t) * 0.0
	global_position.y = lerpf(_from.y, _to.y, t * t)
	if _fall_s <= 0.0:
		CombatAudio.play_at(self, &"weapon_drop", global_position)


func _on_taken(_actor: Node) -> void:
	enabled = false
	EvidenceLog.add_item(StringName("weapon_%s" % (owner_id if owner_id != &"" else &"unknown")), &"weapon", "EVIDENCE_WEAPON", global_position)
	CombatAudio.play_ui(self, &"click")
	queue_free()

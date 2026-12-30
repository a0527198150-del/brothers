class_name ThrownItem
extends Node3D
## A smoke or stun grenade, a pebble or an empty can in the air: an arc with a few bounces (ray sweeps, no rigid
## body), then its effect. The can / pebble is the distraction of partE §1.9 ("empty hand"): guards hear it and go
## to look. A stun grenade never goes off next to passers-by: GrenadeRules.why_not() blocks the throw.

signal landed(at: Vector3)
signal went_off(kind: StringName, at: Vector3)

const GRAVITY: float = 9.8
const BOUNCE: float = 0.36
const FUSE_S: float = 1.5
const CAN_NOISE_M: float = 16.0
const REST_SPEED: float = 0.5
const CAN_LIFE_S: float = 8.0

var item: GearItemData = null
var kind: StringName = &"can"
var velocity: Vector3 = Vector3.ZERO
var thrower: Node3D = null

var _age: float = 0.0
var _done: bool = false
var _resting: bool = false
var _noise_sent: bool = false
var _model: MeshInstance3D = null
var _spin: Vector3 = Vector3(7.0, 3.0, 0.0)


## Throws [param gear] (&"smoke_grenade", &"stun_grenade" or &"hands" = a can) with [param start_velocity].
static func launch(parent: Node, gear: GearItemData, from: Vector3, start_velocity: Vector3, by: Node3D) -> ThrownItem:
	var thrown: ThrownItem = ThrownItem.new()
	thrown.name = "Thrown_%s" % gear.item_id
	thrown.item = gear
	match gear.item_id:
		GearCatalog.SMOKE:
			thrown.kind = &"smoke"
		GearCatalog.STUN:
			thrown.kind = &"stun"
		_:
			thrown.kind = &"can"
	thrown.velocity = start_velocity
	thrown.thrower = by
	parent.add_child(thrown)
	thrown.global_position = from
	return thrown


## Points of the arc from [param from] (for the aiming line), stopping at the first thing it hits.
static func predict(space: PhysicsDirectSpaceState3D, from: Vector3, start_velocity: Vector3, step_s: float = 0.06,
		max_steps: int = 40) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array([from])
	var at: Vector3 = from
	var speed: Vector3 = start_velocity
	for i: int in max_steps:
		var next: Vector3 = at + speed * step_s
		speed.y -= GRAVITY * step_s
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at, next, Ballistics.MASK_COVER)
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			points.append(hit["position"] as Vector3)
			return points
		points.append(next)
		at = next
	return points


func _ready() -> void:
	_model = MeshInstance3D.new()
	_model.mesh = GearModelBuilder.get_mesh(kind)
	add_child(_model)


func _physics_process(delta: float) -> void:
	step(delta)


## One step of the flight (tests call it directly).
func step(delta: float) -> void:
	_age += delta
	if not _resting:
		_fly(delta)
	if _done:
		return
	if kind == &"can":
		if _resting and _age > CAN_LIFE_S:
			_done = true
			queue_free()
		return
	if _age >= FUSE_S:
		_go_off()


func _fly(delta: float) -> void:
	velocity.y -= GRAVITY * delta
	var next: Vector3 = global_position + velocity * delta
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position, next, Ballistics.MASK_COVER)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if _model != null:
		_model.rotation += _spin * delta
	if hit.is_empty():
		global_position = next
		return
	var normal: Vector3 = hit["normal"] as Vector3
	global_position = (hit["position"] as Vector3) + normal * 0.05
	CombatAudio.play_at(self, &"can_drop" if kind == &"can" else &"bounce", global_position, -2.0)
	if not _noise_sent:
		_noise_sent = true
		landed.emit(global_position)
		if kind == &"can":
			CombatBus.get_bus().noise_made.emit(global_position, CAN_NOISE_M, thrower)
	velocity = velocity.bounce(normal) * BOUNCE
	_spin *= 0.5
	if velocity.length() < REST_SPEED and normal.y > 0.5:
		velocity = Vector3.ZERO
		_resting = true


func _go_off() -> void:
	_done = true
	var at: Vector3 = global_position
	if kind == &"smoke":
		SmokeCloud.spawn(get_parent(), at, item.radius_m, item.duration_s)
	else:
		CombatAudio.play_at(self, &"stun_bang", at, 2.0)
		var fx: CombatFx = CombatFx.get_fx(self)
		if fx != null:
			fx.muzzle_flash(at + Vector3.UP * 0.2, Vector3.UP, 4.0)
			for i: int in 3:
				fx.puff(at + Vector3.UP * 0.3 * float(i), Vector3.UP, Color(0.85, 0.85, 0.86, 0.7), 0.8)
		CombatBus.get_bus().noise_made.emit(at, item.noise_m, thrower)
	_affect_suspects(at)
	went_off.emit(kind, at)
	queue_free()


func _affect_suspects(at: Vector3) -> void:
	# Smoke a suspect threw to get away does not scare his own friends.
	if is_instance_valid(thrower) and thrower.is_in_group(&"suspects"):
		return
	for node: Node in get_tree().get_nodes_in_group(&"suspects"):
		var suspect: Node3D = node as Node3D
		if suspect == null or suspect.global_position.distance_to(at) > item.radius_m + 0.4:
			continue
		if suspect.has_method("on_grenade"):
			suspect.call("on_grenade", kind, item.stun_s, item.morale)
	if kind == &"stun":
		for node: Node in get_tree().get_nodes_in_group(&"player"):
			var player: Node3D = node as Node3D
			if player != null and player.global_position.distance_to(at) <= item.radius_m and player.has_method("on_flash"):
				player.call("on_flash", 1.0 - player.global_position.distance_to(at) / (item.radius_m * 1.5))

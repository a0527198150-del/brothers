class_name SpikeStrip
extends Node3D
## A spike strip (rank 6): lies folded at the side until it is thrown across (5 m), bursts the tyres that roll over
## it, and is pulled back by itself before the player's own police cars pass (partE §6.4).
##   strip.deploy()          at once (the player laid it with E)
##   strip.wait_for(target)  an officer holds the rope and throws it when the car is close
##   SpikeStrip.place(...)   the officer laid it from the gear wheel; E takes it back
## Every vehicle that rolls over it is announced once: [signal strip_hit], CombatBus.spike_strip_hit. Local X = across the
## street.

signal deployed
signal tire_hit(vehicle: DrivableVehicle, wheel: int)
signal retracted
signal strip_hit(vehicle: Node3D)
signal taken(strip: SpikeStrip)

const GROUP: StringName = &"spike_strips"
const LENGTH_M: float = 5.0
const WIDTH_M: float = 0.42
const UNFOLD_S: float = 0.45
const THROW_AT_M: float = 60.0
const PULL_BACK_AT_M: float = 14.0
const PREY_NEAR_M: float = 30.0
const CHECK_RADIUS_M: float = 22.0
## Groups of vehicles that move without a body of their own (they only count as hit).
const VEHICLE_GROUPS: Array[StringName] = [&"suspect_vehicles", &"police_vehicle"]

var is_out: bool = false
## Burst tyres of police cars too (false = they are pulled back in time).
var spares_police: bool = true
var target: DrivableVehicle = null
## The car it stopped (for the report).
var hits: int = 0
## The officer who laid it (null = police or a mission).
var placed_by: Node3D = null
var _announced: Dictionary[int, bool] = {}
var _last_side: Dictionary[int, float] = {}
var _part: MeshInstance3D = null
var _unfold: float = 0.0
var _last: Dictionary[int, PackedVector3Array] = {}
var _side: float = 1.0


## Lays a strip across [param facing] (the direction the officer looks) with its middle at [param at]; E takes it back.
static func place(parent: Node, at: Vector3, facing: Vector3, by: Node3D) -> SpikeStrip:
	var strip: SpikeStrip = SpikeStrip.new()
	strip.name = "SpikeStrip"
	strip.placed_by = by
	parent.add_child(strip)
	strip.global_position = at + Vector3.UP * 0.02
	strip.rotation.y = atan2(-facing.x, -facing.z)
	strip.deploy()
	var pickup: Interactable = Interactable.new()
	pickup.name = "TakeBack"
	pickup.kind = Interactable.KIND_USE
	pickup.prompt_key = "COMBAT_PROMPT_TAKE_SPIKES"
	pickup.range_m = 3.4
	pickup.position = Vector3(0.0, 0.3, 0.0)
	strip.add_child(pickup)
	pickup.interaction_completed.connect(strip._on_taken)
	CombatBus.get_bus().spike_strip_placed.emit(strip)
	CombatAudio.play_at(strip, &"spikes", at)
	return strip


func _on_taken(actor: Node) -> void:
	var loadout: PlayerLoadout = actor.get("loadout") as PlayerLoadout
	if loadout != null:
		loadout.add_uses(GearCatalog.SPIKES, 1)
	taken.emit(self)
	queue_free()


func _ready() -> void:
	add_to_group(GROUP)
	_part = MeshInstance3D.new()
	_part.name = "Strip"
	_part.mesh = get_mesh()
	_part.visibility_range_end = 90.0
	add_child(_part)
	_show()


## Lays it out now.
func deploy() -> void:
	if is_out:
		return
	is_out = true
	add_to_group(&"traffic_hazards")
	deployed.emit()


## Thrown when [param prey] comes near.
func wait_for(prey: DrivableVehicle) -> void:
	target = prey


## Pulls it back.
func retract() -> void:
	if not is_out:
		return
	is_out = false
	remove_from_group(&"traffic_hazards")
	_last.clear()
	retracted.emit()


func _physics_process(delta: float) -> void:
	var before: float = _unfold
	_unfold = move_toward(_unfold, 1.0 if is_out else 0.0, delta / UNFOLD_S)
	if _unfold != before:
		_show()
	if target != null:
		if not is_instance_valid(target):
			target = null
		elif not is_out and hits == 0 and target.global_position.distance_to(global_position) < THROW_AT_M \
				and (global_position - target.global_position).dot(target.global_basis.z) > 0.0:
			deploy()
	if not is_out:
		return
	check_vehicles()
	for node: Node in get_tree().get_nodes_in_group(DrivableVehicle.GROUP):
		var vehicle: DrivableVehicle = node as DrivableVehicle
		if vehicle == null or vehicle.global_position.distance_to(global_position) > CHECK_RADIUS_M:
			continue
		if spares_police and vehicle.spec.is_police():
			if vehicle.global_position.distance_to(global_position) < PULL_BACK_AT_M and absf(vehicle.get_speed_mps()) > 1.0 and not _prey_is_near():
				retract()
				return
			continue
		_check_wheels(vehicle)


func _prey_is_near() -> bool:
	return target != null and is_instance_valid(target) and target.damage.flat_count() == 0 \
			and target.global_position.distance_to(global_position) < PREY_NEAR_M


## A wheel that crossed the strip since the last step is burst.
func _check_wheels(vehicle: DrivableVehicle) -> void:
	var id: int = vehicle.get_instance_id()
	var now: PackedVector3Array = PackedVector3Array()
	var inverse: Transform3D = global_transform.affine_inverse()
	for number: int in range(1, 5):
		now.append(inverse * (vehicle.global_transform * vehicle.damage.wheel_center(number)))
	if _last.has(id):
		var old: PackedVector3Array = _last[id]
		for i: int in 4:
			if signf(old[i].z) == signf(now[i].z) and absf(now[i].z) > WIDTH_M * 0.5:
				continue
			var t: float = clampf(old[i].z / (old[i].z - now[i].z), 0.0, 1.0) if absf(old[i].z - now[i].z) > 0.001 else 1.0
			if absf(lerpf(old[i].x, now[i].x, t)) <= LENGTH_M * 0.5 + 0.15 and absf(now[i].y) < 1.2:
				if vehicle.damage.burst_tire(i + 1):
					hits += 1
					tire_hit.emit(vehicle, i + 1)
					_announce(vehicle)
	_last[id] = now


## Vehicles without wheels of their own that crossed the strip since the last check.
func check_vehicles() -> void:
	for group: StringName in VEHICLE_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			var vehicle: Node3D = node as Node3D
			if vehicle == null or vehicle is DrivableVehicle:
				continue
			var key: int = vehicle.get_instance_id()
			var local: Vector3 = to_local(vehicle.global_position)
			if absf(local.x) > LENGTH_M * 0.5 + 0.8 or absf(local.y) > 2.0 or absf(local.z) > 8.0:
				_last_side.erase(key)
				continue
			if _last_side.has(key) and local.z != 0.0 and signf(local.z) != _last_side[key]:
				_announce(vehicle)
			_last_side[key] = signf(local.z)


func _announce(vehicle: Node3D) -> void:
	if _announced.has(vehicle.get_instance_id()):
		return
	_announced[vehicle.get_instance_id()] = true
	strip_hit.emit(vehicle)
	CombatBus.get_bus().spike_strip_hit.emit(self, vehicle)
	CombatAudio.play_at(self, &"impact_metal", global_position)


func _show() -> void:
	_part.scale = Vector3(lerpf(0.1, 1.0, _unfold), lerpf(2.2, 1.0, _unfold), 1.0)
	_part.position = Vector3(_side * LENGTH_M * 0.5 * (1.0 - _unfold), 0.0, 0.0)


## The shared mesh of a laid out strip.
static func get_mesh() -> ArrayMesh:
	var cached: ArrayMesh = VehicleCache.get_value(&"spike_strip_mesh") as ArrayMesh
	if cached != null:
		return cached
	var kit: VehicleKit = VehicleKit.new()
	var steps: int = 14
	for i: int in steps:
		var x0: float = -LENGTH_M * 0.5 + LENGTH_M * float(i) / float(steps)
		var x1: float = x0 + LENGTH_M / float(steps)
		var up: float = 1.0 if i % 2 == 0 else -1.0
		kit.use(VehicleKit.Part.FIXED, Color(0.05, 0.05, 0.055), VehicleKit.Finish.SATIN)
		kit.bar(Vector3(x0, 0.018, -0.17 * up), Vector3(x1, 0.018, 0.17 * up), 0.022, 0.05)
		kit.bar(Vector3(x0, 0.018, 0.17 * up), Vector3(x1, 0.018, -0.17 * up), 0.022, 0.05)
		kit.use(VehicleKit.Part.FIXED, Color(0.72, 0.73, 0.75), VehicleKit.Finish.METAL)
		for k: int in 3:
			var x: float = lerpf(x0, x1, 0.2 + 0.3 * float(k))
			var z: float = lerpf(-0.13, 0.13, float((k + i) % 3) / 2.0)
			kit.rod(Vector3(x, 0.02, z), Vector3(x, 0.085, z), 0.009, 0.001, 5, false)
	for side: float in [1.0, -1.0]:
		kit.use(VehicleKit.Part.FIXED, Color(0.95, 0.4, 0.05), VehicleKit.Finish.SATIN)
		kit.slab(Vector3(LENGTH_M * 0.5 * side, 0.03, 0.0), Vector3(0.09, 0.05, 0.42), 0.015)
	var mesh: ArrayMesh = kit.build_mesh()
	mesh.surface_set_material(0, VehicleModel.get_body_material())
	VehicleCache.set_value(&"spike_strip_mesh", mesh)
	return mesh

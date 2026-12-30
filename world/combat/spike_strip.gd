class_name SpikeStrip
extends Node3D
## A strip of spikes across the road (partE §7.2: 2 in the boot, rank 6). The officer lays it with the gear wheel and
## a two-second hold; E takes it back. Every vehicle that rolls over it is announced once:
## [signal strip_hit], CombatBus.spike_strip_hit, and vehicle.on_spike_strip(strip) when it has that method (the
## vehicle area blows its tyres). Works for physics cars (Area3D) and for path-following traffic (position check).

signal strip_hit(vehicle: Node3D)
signal taken(strip: SpikeStrip)

const GROUP: StringName = &"spike_strips"
const LENGTH_M: float = 6.0
const WIDTH_M: float = 0.45
const UNROLL_S: float = 0.6
const CHECK_S: float = 0.05
## Groups of vehicles that move without a body.
const VEHICLE_GROUPS: Array[StringName] = [&"suspect_vehicles", &"police_vehicle", &"traffic_cars"]

var placed_by: Node3D = null
var hits: Array[int] = []

var _mesh: MeshInstance3D = null
var _unroll: float = 0.0
var _check: float = 0.0
var _last_side: Dictionary = {}
var _pickup: Interactable = null

static var _strip_mesh: ArrayMesh = null


## Lays a strip across [param facing] (the direction the officer looks) with its middle at [param at].
static func place(parent: Node, at: Vector3, facing: Vector3, by: Node3D) -> SpikeStrip:
	var strip: SpikeStrip = SpikeStrip.new()
	strip.name = "SpikeStrip"
	strip.placed_by = by
	parent.add_child(strip)
	strip.global_position = at + Vector3.UP * 0.02
	strip.rotation.y = atan2(-facing.x, -facing.z)
	CombatBus.get_bus().spike_strip_placed.emit(strip)
	CombatAudio.play_at(strip, &"spikes", at)
	return strip


func _ready() -> void:
	add_to_group(GROUP)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _get_mesh()
	_mesh.scale = Vector3(0.05, 1.0, 1.0)
	add_child(_mesh)
	var area: Area3D = Area3D.new()
	area.name = "Area"
	area.collision_layer = 0
	area.collision_mask = Constants.PHYSICS_LAYER_VEHICLES
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(LENGTH_M, 0.7, WIDTH_M)
	shape.shape = box
	shape.position = Vector3(0.0, 0.3, 0.0)
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_body)
	_pickup = Interactable.new()
	_pickup.name = "TakeBack"
	_pickup.kind = Interactable.KIND_USE
	_pickup.prompt_key = "COMBAT_PROMPT_TAKE_SPIKES"
	_pickup.range_m = 3.4
	_pickup.position = Vector3(0.0, 0.3, 0.0)
	add_child(_pickup)
	_pickup.interaction_completed.connect(_on_taken)


func _physics_process(delta: float) -> void:
	if _unroll < 1.0:
		_unroll = minf(1.0, _unroll + delta / UNROLL_S)
		_mesh.scale.x = maxf(0.05, _unroll)
	_check -= delta
	if _check <= 0.0:
		_check = CHECK_S
		check_vehicles()


## Looks for vehicles that crossed the strip since the last check (cars that follow a curve have no body).
func check_vehicles() -> void:
	for group: StringName in VEHICLE_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			var vehicle: Node3D = node as Node3D
			if vehicle == null or hits.has(vehicle.get_instance_id()):
				continue
			var local: Vector3 = to_local(vehicle.global_position)
			var key: int = vehicle.get_instance_id()
			if absf(local.x) > LENGTH_M * 0.5 + 0.8 or absf(local.y) > 2.0 or absf(local.z) > 8.0:
				_last_side.erase(key)
				continue
			var side: float = signf(local.z)
			if _last_side.has(key) and side != float(_last_side[key]) and side != 0.0:
				_hit(vehicle)
			_last_side[key] = side


func _on_body(body: Node3D) -> void:
	# The kinematic body of a traffic car sits under the car's own node.
	var vehicle: Node3D = body
	if body is AnimatableBody3D and body.get_parent() is Node3D:
		vehicle = body.get_parent() as Node3D
	_hit(vehicle)


func _hit(vehicle: Node3D) -> void:
	var id: int = vehicle.get_instance_id()
	if hits.has(id):
		return
	hits.append(id)
	strip_hit.emit(vehicle)
	CombatBus.get_bus().spike_strip_hit.emit(self, vehicle)
	CombatAudio.play_at(self, &"impact_metal", global_position)
	if vehicle.has_method("on_spike_strip"):
		vehicle.call("on_spike_strip", self)


func _on_taken(actor: Node) -> void:
	var loadout: PlayerLoadout = actor.get("loadout") as PlayerLoadout
	if loadout != null:
		loadout.add_uses(GearCatalog.SPIKES, 1)
	taken.emit(self)
	queue_free()


static func _get_mesh() -> ArrayMesh:
	if _strip_mesh != null:
		return _strip_mesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	GearModelBuilder._box(st, Vector3(0.0, 0.015, 0.0), Vector3(LENGTH_M, 0.03, WIDTH_M * 0.55), Color(0.09, 0.09, 0.1))
	for i: int in 6:
		GearModelBuilder._box(st, Vector3(-LENGTH_M * 0.5 + 0.5 + float(i), 0.017, 0.0), Vector3(0.12, 0.032, WIDTH_M * 0.56), Color(0.85, 0.65, 0.08))
	for i: int in 40:
		var x: float = -LENGTH_M * 0.5 + 0.08 + float(i) * (LENGTH_M - 0.16) / 39.0
		GearModelBuilder._box(st, Vector3(x, 0.045, 0.07 if i % 2 == 0 else -0.07), Vector3(0.012, 0.05, 0.012), Color(0.65, 0.67, 0.7))
	st.generate_normals()
	st.set_material(GearModelBuilder.get_material())
	_strip_mesh = st.commit()
	return _strip_mesh

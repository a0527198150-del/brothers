class_name SpikeKit
extends Node
## The player's own spike strips (rank 6, partE §6.4): two lie in the boot of every police car. On foot behind the
## car: E takes one, E on the road lays it out across the lane (5 m), E on it picks it up again. It bursts the tyres of
## whoever drives over it and is pulled in when a police car comes. The boot is filled again in the station's yard. Once the
## officer has his gear (after 0.1) the boot opens as a whole (ArmoryScreen, same TrunkStock) and the strips are laid from the
## gear wheel; adopt() looks after those the same way.

signal strip_taken(vehicle: DrivableVehicle)
signal strip_laid(strip: SpikeStrip)
signal strip_picked_up

const ITEM: StringName = &"spike_strip"
const PER_CAR: int = 2
const BOOT_REACH_M: float = 1.7
const LAY_AHEAD_M: float = 1.7
const LAY_REACH_M: float = 2.6
const REFILL_RADIUS_M: float = 45.0
const FORGET_M: float = 320.0
const CHECK_S: float = 0.5
const BUNDLE_AT: Vector3 = Vector3(0.36, 0.78, 0.05)

var player_getter: Callable = Callable()
var world_root: Node3D = null
var station: Node3D = null
## The mission lends strips although the item is not bought yet.
var lent: bool = false
var carrying: bool = false
var laid: Array[SpikeStrip] = []
var _boots: Array[Interactable] = []
var _spot: Interactable = null
var _bundle: MeshInstance3D = null
var _check_s: float = 0.0


## True when the police may use spike strips now.
func is_available() -> bool:
	return lent or EconomySystem.owns(ITEM)


## Strips left in the boot.
static func get_stock(vehicle: DrivableVehicle) -> int:
	return TrunkStock.of(vehicle).get_count(TrunkStock.SPIKES)


## Gives a police car a boot to take strips from (called when the player gets out of it).
func add_boot(vehicle: DrivableVehicle) -> void:
	if not vehicle.spec.is_police() or vehicle.tuning.lean_max_deg > 0.0 or vehicle.get_node_or_null(^"Boot") != null:
		return
	var boot: Interactable = Interactable.new()
	boot.name = "Boot"
	boot.prompt_key = "SPIKES_TAKE"
	boot.range_m = BOOT_REACH_M
	boot.target = vehicle
	boot.enabled = false
	boot.position = Vector3(0.0, 0.8, -vehicle.spec.length * 0.5 - 0.35)
	vehicle.add_child(boot)
	boot.interaction_completed.connect(func(_actor: Node) -> void: take(vehicle))
	_boots.append(boot)
	_refresh()


## Takes a strip out of the boot. False when there is none (or he already carries one).
func take(vehicle: DrivableVehicle) -> bool:
	if carrying or not is_available() or get_stock(vehicle) <= 0:
		return false
	TrunkStock.of(vehicle).set_count(TrunkStock.SPIKES, get_stock(vehicle) - 1)
	_carry(true)
	strip_taken.emit(vehicle)
	return true


## Lays the carried strip across the lane at [param at]; null when he stands off the road or carries none.
func lay(at: Vector3) -> SpikeStrip:
	var place: Transform3D = find_place(at)
	if not carrying or place.origin == Vector3.INF:
		return null
	_carry(false)
	var strip: SpikeStrip = SpikeStrip.new()
	strip.name = "PlayerSpikes%d" % laid.size()
	world_root.add_child(strip)
	strip.global_transform = place
	strip.deploy()
	laid.append(strip)
	var handle: Interactable = Interactable.new()
	handle.name = "Handle"
	handle.prompt_key = "SPIKES_PICK_UP"
	handle.range_m = 2.4
	handle.position = Vector3(0.0, 0.3, 0.0)
	strip.add_child(handle)
	handle.interaction_completed.connect(func(_actor: Node) -> void: pick_up(strip))
	strip_laid.emit(strip)
	return strip


## Looks after a strip somebody else laid for the officer (gear wheel): out again after a police car has passed, gone when
## he is far away.
func adopt(strip: SpikeStrip) -> void:
	if not laid.has(strip):
		laid.append(strip)


## Rolls a strip up; he carries it again.
func pick_up(strip: SpikeStrip) -> void:
	if carrying or not is_instance_valid(strip):
		return
	laid.erase(strip)
	strip.queue_free()
	_carry(true)
	strip_picked_up.emit()


## Where a strip would lie for a man standing at [param at]: across the nearest lane; origin INF = not on a road.
func find_place(at: Vector3) -> Transform3D:
	var network: RoadNetwork = RoadNetwork.get_active()
	var nothing: Transform3D = Transform3D(Basis.IDENTITY, Vector3.INF)
	if network == null:
		return nothing
	var spot: RoadNetwork.Spot = network.nearest_lane(at, Vector3.ZERO, true)
	if spot == null or spot.distance > network.half_road * 0.62:
		return nothing
	var origin: Vector3 = Vector3(spot.position.x, at.y, spot.position.z)
	return Transform3D(Basis.looking_at(spot.direction, Vector3.UP, true), origin)


func _carry(value: bool) -> void:
	carrying = value
	var man: Node3D = _get_man()
	if value:
		if _bundle == null:
			_bundle = MeshInstance3D.new()
			_bundle.name = "SpikeBundle"
			_bundle.mesh = SpikeStrip.get_mesh()
			_bundle.scale = Vector3(0.12, 1.7, 0.85)
		if man != null and _bundle.get_parent() == null:
			man.add_child(_bundle)
			_bundle.position = BUNDLE_AT
			_bundle.rotation = Vector3(0.0, 0.0, PI * 0.5)
	elif _bundle != null:
		_bundle.queue_free()
		_bundle = null
	_refresh()


func _get_man() -> Node3D:
	var man: Node3D = player_getter.call() as Node3D if player_getter.is_valid() else null
	return man if is_instance_valid(man) and not (man is DrivableVehicle) else null


func _physics_process(delta: float) -> void:
	if carrying:
		_follow()
	_check_s -= delta
	if _check_s <= 0.0:
		_check_s = CHECK_S
		_refresh()


## The "lay it here" point walks in front of the man while he carries a strip.
func _follow() -> void:
	var man: Node3D = _get_man()
	if _spot == null:
		_spot = Interactable.new()
		_spot.name = "SpikeSpot"
		_spot.prompt_key = "SPIKES_LAY"
		_spot.range_m = LAY_REACH_M
		world_root.add_child(_spot)
		_spot.interaction_completed.connect(func(_actor: Node) -> void: lay(_spot.global_position - Vector3.UP * 0.6))
	if man == null:
		_spot.enabled = false
		return
	var forward: Vector3 = man.call(&"get_facing") as Vector3 if man.has_method(&"get_facing") else -man.global_basis.z
	_spot.global_position = man.global_position + forward * LAY_AHEAD_M + Vector3.UP * 0.6
	_spot.enabled = find_place(man.global_position + forward * LAY_AHEAD_M).origin != Vector3.INF


func _refresh() -> void:
	if _spot != null and not carrying:
		_spot.enabled = false
	var man: Node3D = _get_man()
	_boots = _boots.filter(func(b: Variant) -> bool: return is_instance_valid(b))
	for boot: Interactable in _boots:
		var vehicle: DrivableVehicle = boot.target as DrivableVehicle
		if station != null and get_stock(vehicle) < PER_CAR and vehicle.global_position.distance_to(station.global_position) < REFILL_RADIUS_M:
			TrunkStock.of(vehicle).set_count(TrunkStock.SPIKES, PER_CAR)
		var gear_boot: Interactable = vehicle.get_node_or_null(^"GearBoot") as Interactable
		boot.enabled = (gear_boot == null or not gear_boot.enabled) and not carrying and man != null and not vehicle.is_controlled() and is_available() and get_stock(vehicle) > 0
	for i: int in range(laid.size() - 1, -1, -1):
		if not is_instance_valid(laid[i]):
			laid.remove_at(i)
		elif not laid[i].is_out:
			# A police car came and it was pulled in: out again when the road is free.
			if _police_near(laid[i]) == false:
				laid[i].deploy()
		elif man != null and laid[i].global_position.distance_to(man.global_position) > FORGET_M:
			laid[i].queue_free()
			laid.remove_at(i)


func _police_near(strip: SpikeStrip) -> bool:
	for node: Node in get_tree().get_nodes_in_group(DrivableVehicle.GROUP):
		var vehicle: DrivableVehicle = node as DrivableVehicle
		if vehicle != null and vehicle.spec.is_police() and vehicle.global_position.distance_to(strip.global_position) < SpikeStrip.PULL_BACK_AT_M + 3.0 \
				and absf(vehicle.get_speed_mps()) > 1.0:
			return true
	return false

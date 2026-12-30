class_name UnitAgent
extends Node3D
## A unit near the player as real things: its vehicle (UnitVehicle) and its officers (UnitOfficer). UnitSim makes it when
## the unit comes near and frees it far away; between the two the unit is only data. Holds the moves every task uses:
## get out / get in, stand round, arrest these men, load the prisoners.

signal officer_down(agent: UnitAgent, officer: UnitOfficer)
signal prisoner_loaded(agent: UnitAgent, suspect: Node3D)

const DOOR_NEAR_M: float = 4.2
const DOOR_THINKS: int = 18
const GET_IN_LIMIT_S: float = 14.0
const RING_M: float = 3.2
const FIGHT_HELP_M: float = 30.0

var unit: PoliceUnit = null
var sim: UnitSim = null
var vehicle: UnitVehicle = null
var officers: Array[UnitOfficer] = []
## Road furniture and other things this unit put down (removed when it leaves).
var props: Array[Node3D] = []
## A K9 unit's dog (null for the others).
var dog: StageDog = null

var _door_waits: int = 0
var _get_in_s: float = 0.0
var _getting_in: bool = false
var _loaded: Array[int] = []


## Builds the car at [param xform] and the crew inside.
func build(of_unit: PoliceUnit, of_sim: UnitSim, xform: Transform3D) -> void:
	unit = of_unit
	sim = of_sim
	name = "Agent_%s" % String(unit.id)
	vehicle = UnitVehicle.create(UnitVehicleModel.kind_of(unit.vehicle) if unit.kind != OfficerConfig.KIND_MOTORCYCLE else UnitVehicleModel.MOTORCYCLE)
	vehicle.unit_id = unit.id
	vehicle.routes = sim.routes
	vehicle.traffic = sim.traffic
	add_child(vehicle)
	vehicle.place(xform)
	var seat: int = 0
	for member: Officer in sim.force.get_crew(unit):
		if not member.is_available():
			continue
		var node: UnitOfficer = UnitOfficer.create(member, unit, seat, vehicle)
		seat += 1
		node.position = xform.origin
		add_child(node)
		node.sit_in(vehicle)
		node.went_down.connect(func(who: UnitOfficer) -> void: officer_down.emit(self, who))
		officers.append(node)
	if unit.kind == OfficerConfig.KIND_K9 and not officers.is_empty():
		# The dog goes where his handler goes, runs ahead of him after somebody on foot, and rides along unseen.
		dog = StageDog.new()
		dog.name = "K9"
		add_child(dog)
		dog.leader = officers[0]
		dog.place_at(Transform3D(xform.basis, xform.origin))
	vehicle.turn_share = UnitOutcomes.turn_share(sim.cfg, sim.force.get_unit_skill(unit, OfficerConfig.DRIVING))
	var door: RearDoorPoint = RearDoorPoint.ensure(vehicle)
	door.capacity = unit.get_free_seats()
	door.prisoner_loaded.connect(_on_prisoner_loaded)
	_show_rider()


func _on_prisoner_loaded(prisoner: Node3D) -> void:
	if prisoner == null or _loaded.has(prisoner.get_instance_id()):
		return
	_loaded.append(prisoner.get_instance_id())
	unit.prisoners += 1
	prisoner_loaded.emit(self, prisoner)


func _show_rider() -> void:
	if vehicle.model.kind != UnitVehicleModel.MOTORCYCLE:
		return
	var riding: bool = not officers.is_empty() and officers[0].vehicle != null
	if riding != (vehicle.model.rider != null):
		vehicle.model.set_rider(officers[0].profile.look if riding else null)


## Every working officer sits in the car.
func is_crew_in() -> bool:
	for node: UnitOfficer in officers:
		if not node.is_down and node.vehicle == null:
			return false
	return true


func is_crew_out() -> bool:
	for node: UnitOfficer in officers:
		if node.vehicle != null:
			return false
	return true


## Officers who can work.
func get_fit() -> Array[UnitOfficer]:
	var out: Array[UnitOfficer] = []
	for node: UnitOfficer in officers:
		if not node.is_down and node.hit_left_s <= 0.0:
			out.append(node)
	return out


func crew_out() -> void:
	_getting_in = false
	for node: UnitOfficer in officers:
		if node.vehicle != null:
			node.step_out()
			node.follows_player = false
		elif node.order == Partner.ORDER_BOARD:
			node.stand_at(node.global_position)
	_show_rider()


## Sends everybody to the car; true when all are in (they get in at once after GET_IN_LIMIT_S).
func crew_in(delta: float) -> bool:
	if is_crew_in():
		_getting_in = false
		_show_rider()
		return true
	if not _getting_in:
		_getting_in = true
		_get_in_s = 0.0
		for node: UnitOfficer in officers:
			node.follows_player = false
			if node.vehicle == null and not node.is_down:
				node.get_in(vehicle)
	_get_in_s += delta
	if _get_in_s > GET_IN_LIMIT_S:
		for node: UnitOfficer in officers:
			if node.vehicle == null and not node.is_down:
				node.sit_in(vehicle)
	return false


## The crew stands round [param at] looking outwards (guard), or near the car.
func stand_round(at: Vector3, outward: bool = true, radius: float = RING_M) -> void:
	var fit: Array[UnitOfficer] = get_fit()
	for i: int in fit.size():
		var angle: float = TAU * float(i) / float(fit.size()) + 0.6
		var dir: Vector3 = Vector3(sin(angle), 0.0, cos(angle))
		var yaw: float = atan2(-dir.x, -dir.z) if outward else INF
		fit[i].stand_at(at + dir * radius, yaw)


## Works on the arrest of [param suspects]. Call every think; &"busy" until nobody is at large, then &"done" (at least
## one arrested) or &"lost".
func arrest(suspects: Array[Node3D]) -> StringName:
	var fit: Array[UnitOfficer] = get_fit()
	var open: Array[Suspect] = []
	var caught: int = 0
	for node: Node3D in suspects:
		var suspect: Suspect = node as Suspect
		if suspect == null or not is_instance_valid(suspect):
			continue
		if suspect.is_at_large():
			open.append(suspect)
		elif suspect.arrestable.is_arrested():
			caught += 1
	if open.is_empty():
		return &"done" if caught > 0 else &"lost"
	if fit.is_empty():
		return &"lost" if caught == 0 else &"done"
	crew_out()
	for i: int in fit.size():
		var man: UnitOfficer = fit[i]
		var target: Suspect = man.order_target as Suspect
		if man.order == Partner.ORDER_ARREST and is_instance_valid(target) and target.is_at_large():
			continue
		var pick: Suspect = open[i % open.size()]
		# One arrests, his mate covers him while the man still fights.
		if open.size() == 1 and i > 0 and pick.mode == Suspect.Mode.FIGHT:
			if man.order != Partner.ORDER_COVER_ME:
				man.give_order(Partner.ORDER_COVER_ME, man.global_position)
			continue
		man.give_order(Partner.ORDER_ARREST, pick.global_position, pick)
	return &"busy"


## Walks arrested [param suspects] to the car, one after the other. True when nobody is left or the car is full.
func load_prisoners(suspects: Array[Node3D]) -> bool:
	var door: RearDoorPoint = RearDoorPoint.ensure(vehicle)
	var fit: Array[UnitOfficer] = get_fit()
	if fit.is_empty():
		return true
	var waiting: Array[Suspect] = []
	for node: Node3D in suspects:
		var suspect: Suspect = node as Suspect
		if suspect == null or not is_instance_valid(suspect) or not suspect.arrestable.is_arrested():
			continue
		if suspect.mode == Suspect.Mode.IN_VEHICLE:
			continue
		if suspect.mode == Suspect.Mode.ESCORTED and not (suspect.escort_officer is UnitOfficer):
			continue
		waiting.append(suspect)
	if waiting.is_empty() or door.get_free_seats() <= 0:
		return true
	for i: int in mini(waiting.size(), fit.size()):
		var man: UnitOfficer = fit[i]
		if man.order == Partner.ORDER_TRANSPORT and is_instance_valid(man.order_target) and man.order_target == waiting[i]:
			_help_to_door(man, waiting[i], door)
			continue
		var taken: bool = false
		for other: UnitOfficer in fit:
			taken = taken or (other != man and other.order == Partner.ORDER_TRANSPORT and other.order_target == waiting[i])
		if not taken:
			man.give_order(Partner.ORDER_TRANSPORT, waiting[i].global_position, waiting[i])
	return false


## Puts arrested [param suspects] in the car from where they are (the walk to it did not work out).
func seat_prisoners(suspects: Array[Node3D]) -> void:
	var door: RearDoorPoint = RearDoorPoint.ensure(vehicle)
	for node: Node3D in suspects:
		var suspect: Suspect = node as Suspect
		if suspect != null and suspect.mode != Suspect.Mode.IN_VEHICLE and door.get_free_seats() > 0:
			suspect.load_into(vehicle)


## An officer with his man right beside the car who can't get round its corner: after a few seconds they are at the door.
func _help_to_door(man: UnitOfficer, prisoner: Suspect, door: RearDoorPoint) -> void:
	var at: Vector3 = vehicle.global_transform * RearDoorPoint.DOOR_OFFSET
	var near: bool = prisoner.mode == Suspect.Mode.ESCORTED and Vector2(at.x - man.global_position.x, at.z - man.global_position.z).length() < DOOR_NEAR_M
	_door_waits = _door_waits + 1 if near else 0
	if _door_waits > DOOR_THINKS and door.get_free_seats() > 0 and prisoner.load_into(vehicle):
		_door_waits = 0
		man.stand_at(man.global_position)


## Suspects at large within [param radius] of [param at].
func suspects_near(at: Vector3, radius: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect != null and suspect.is_at_large() and suspect.global_position.distance_to(at) <= radius:
			out.append(suspect)
	return out


func put_down(prop: Node3D) -> void:
	props.append(prop)
	add_child(prop)
	prop.top_level = true


func clear_props() -> void:
	for prop: Node3D in props:
		if is_instance_valid(prop):
			prop.queue_free()
	props.clear()


## Takes the prisoners out of the world (they are in the cells now). Returns how many.
func deliver_prisoners() -> int:
	var door: RearDoorPoint = RearDoorPoint.ensure(vehicle)
	var count: int = 0
	for prisoner: Node3D in door.prisoners.duplicate():
		if is_instance_valid(prisoner):
			count += 1
			prisoner.queue_free()
	door.prisoners.clear()
	_loaded.clear()
	return count

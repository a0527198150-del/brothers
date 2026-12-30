class_name VehicleFleet
extends Node
## Every vehicle the player may use: the station's own (bought, repaired, upgraded, parked in the yard, saved), and
## borrowed or mission cars. Gives each a door (E), keeps where it stands and how it is, tows it home, and is the
## API behind Buddy's garage terminal (the screen itself is the shop UI's).
## Own vehicles are records; the node of a record that is in the garage is only hidden.

signal fleet_changed
## A vehicle came to the yard (bought, repaired, towed).
signal vehicle_ready(id: StringName, reason: StringName)
signal tow_started(vehicle: DrivableVehicle)
signal towed(id: StringName)

enum Where { STREET, YARD, GARAGE, SHOP, ORDERED, TOW }

const FLAG: StringName = &"vehicle_fleet"
const GROUP: StringName = &"vehicle_fleet"
const MAIN_CAR: StringName = &"police_car"
const POLICE_GROUP: StringName = &"police_vehicle"
const VERSION: int = 1
const HOURS_PER_DAY: float = 24.0
const REASON_BOUGHT: StringName = &"bought"
const REASON_REPAIRED: StringName = &"repaired"
const REASON_TOWED: StringName = &"towed"
const LIFT_M: float = 0.08


## One vehicle of the station.
class Record:
	var id: StringName = &""
	var type: StringName = &""
	var number: int = 0
	var where: int = Where.YARD
	var place: int = -1
	## Absolute game hour when it is ready (SHOP, ORDERED).
	var ready_h: float = 0.0
	var node: DrivableVehicle = null
	var saved: Dictionary = {}
	## Work Buddy does now: repair stages, an upgrade id.
	var job: StringName = &""


var world: Node = null
var world_root: Node3D = null
var station: Node3D = null
var settings: FleetSettings = null
var records: Array[Record] = []
## Vehicles with a door that are not the station's (missions, borrowed).
var guests: Array[DrivableVehicle] = []
var record_state: bool = true
var _state_s: float = 0.0
var _next_number: int = 12
var _tows: Array[Dictionary] = []


func _ready() -> void:
	add_to_group(GROUP)
	if settings == null:
		settings = FleetSettings.get_default()
	EconomySystem.purchase_made.connect(_on_purchase)


static func find(tree: SceneTree) -> VehicleFleet:
	return tree.get_first_node_in_group(GROUP) as VehicleFleet


## Takes over the world's first car and builds the saved fleet.
func setup(game_world: Node, root: Node3D, station_node: Node3D, main_car: DrivableVehicle) -> void:
	world = game_world
	world_root = root
	station = station_node
	if main_car != null:
		main_car.vehicle_id = MAIN_CAR
		var first: Record = Record.new()
		first.id = MAIN_CAR
		first.type = main_car.vehicle_type
		first.number = _next_number
		first.node = main_car
		first.where = Where.STREET
		main_car.set_fleet_number(_next_number)
		records.append(first)
		_give_door(main_car)
		main_car.refresh_upgrades()
	var state: Variant = GameState.get_flag(FLAG, null)
	if state is Dictionary:
		apply_state(state as Dictionary)
	else:
		_add_owned_from_shop()


## Old saves (or a debug purchase) may own vehicles the fleet does not know yet.
func _add_owned_from_shop() -> void:
	for type: StringName in VehicleCatalog.in_group(&"police"):
		var item: StringName = VehicleCatalog.get_spec(type).price_item
		if item == &"" or type == VehicleCatalog.OLD_CRUISER:
			continue
		while count_of(type) < EconomySystem.get_owned_count(item):
			var record: Record = _new_record(type)
			record.where = Where.GARAGE
			bring_out(record.id)


func count_of(type: StringName) -> int:
	var n: int = 0
	for r: Record in records:
		if r.type == type:
			n += 1
	return n


# ------------------------------------------------------------------------------------ vehicles in the world
## Puts a vehicle of [param type] into the world at [param xform]; the player may get in when [param enterable]
## (missions, borrowed cars). It is not the station's.
func spawn_vehicle(type: StringName, xform: Transform3D, id: StringName = &"", enterable: bool = true) -> DrivableVehicle:
	var vehicle: DrivableVehicle = DrivableVehicle.create(type)
	vehicle.vehicle_id = id
	if id != &"":
		vehicle.name = String(id).to_pascal_case()
	world_root.add_child(vehicle)
	vehicle.global_transform = xform.translated(Vector3.UP * LIFT_M)
	vehicle.set_controlled(false)
	register_vehicle(vehicle, enterable)
	return vehicle


## Lets the fleet know a vehicle somebody else made: gives it a door when [param enterable].
func register_vehicle(vehicle: DrivableVehicle, enterable: bool = true) -> void:
	if not guests.has(vehicle) and _record_of(vehicle) == null:
		guests.append(vehicle)
	if vehicle.spec.is_police() and not vehicle.is_in_group(POLICE_GROUP):
		vehicle.add_to_group(POLICE_GROUP)
	if enterable:
		_give_door(vehicle)


## Takes the door away (the car is not the player's any more).
func unregister_vehicle(vehicle: DrivableVehicle) -> void:
	guests.erase(vehicle)
	var door: Node = vehicle.get_node_or_null(^"Door")
	if door != null:
		door.queue_free()


func _give_door(vehicle: DrivableVehicle) -> Interactable:
	var door: Interactable = vehicle.get_node_or_null(^"Door") as Interactable
	if door != null:
		return door
	door = Interactable.new()
	door.name = "Door"
	door.kind = Interactable.KIND_ENTER_VEHICLE
	door.prompt_key = "SLICE_PROMPT_ENTER_CAR" if vehicle.spec.is_police() else "DRIVE_PROMPT_ENTER"
	door.range_m = maxf(settings.enter_range_m + vehicle.spec.width * 0.5, 2.4)
	door.target = vehicle
	door.position = Vector3(minf(vehicle.spec.width * 0.25, 0.5), 1.0, vehicle.spec.seats[0].z)
	vehicle.add_child(door)
	return door


## Every vehicle with a door near [param at].
func nearest_enterable(at: Vector3, reach: float = 8.0) -> DrivableVehicle:
	var best: DrivableVehicle = null
	var best_d: float = reach
	for vehicle: DrivableVehicle in get_world_vehicles():
		var d: float = vehicle.global_position.distance_to(at)
		if d < best_d and vehicle.get_node_or_null(^"Door") != null:
			best_d = d
			best = vehicle
	return best


## Vehicles of the fleet and guests that stand or drive in the world now.
func get_world_vehicles() -> Array[DrivableVehicle]:
	var out: Array[DrivableVehicle] = []
	for r: Record in records:
		if _is_out(r):
			out.append(r.node)
	for g: DrivableVehicle in guests:
		if is_instance_valid(g):
			out.append(g)
	return out


func get_vehicle(id: StringName) -> DrivableVehicle:
	var r: Record = find_record(id)
	if r != null:
		return r.node if _is_out(r) else null
	for g: DrivableVehicle in guests:
		if is_instance_valid(g) and g.vehicle_id == id:
			return g
	return null


func _is_out(r: Record) -> bool:
	return is_instance_valid(r.node) and (r.where == Where.STREET or r.where == Where.YARD or r.where == Where.TOW)


func find_record(id: StringName) -> Record:
	for r: Record in records:
		if r.id == id:
			return r
	return null


func _record_of(vehicle: DrivableVehicle) -> Record:
	for r: Record in records:
		if r.node == vehicle:
			return r
	return null


func is_owned(vehicle: DrivableVehicle) -> bool:
	return _record_of(vehicle) != null


# ---------------------------------------------------------------------------------------- the garage terminal
## All own vehicles for the terminal: [{id, type, name_key, number, where, stage, flats, repair_cost, repair_hours,
## upgrades: Array[StringName], paint, hours_left, job, durability}].
func get_owned_vehicles() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Record in records:
		var spec: VehicleSpec = VehicleCatalog.get_spec(r.type)
		var stage: int = 0
		var flats: int = 0
		var fitted: Array[StringName] = []
		var paint: StringName = &"paint_classic"
		if is_instance_valid(r.node):
			stage = r.node.damage.stage
			flats = r.node.damage.flat_count()
			fitted = r.node.upgrades.installed.duplicate()
			paint = r.node.upgrades.paint
		out.append({"id": r.id, "type": r.type, "name_key": "CAR_NICKNAME_OLD" if r.id == MAIN_CAR and r.type == VehicleCatalog.OLD_CRUISER else spec.name_key,
				"number": r.number, "where": r.where, "stage": stage, "flats": flats, "repair_cost": get_repair_cost(r.id),
				"repair_hours": float(maxi(stage, 1 if flats > 0 else 0)) * settings.repair_hours_per_stage, "upgrades": fitted, "paint": paint,
				"hours_left": maxf(r.ready_h - now_hours(), 0.0) if r.where == Where.SHOP or r.where == Where.ORDERED else 0.0, "job": r.job})
	return out


## Parking places the station has now.
func get_place_count() -> int:
	var count: int = settings.free_places
	for item: StringName in settings.place_items.keys():
		if EconomySystem.owns(item):
			count = maxi(count, settings.place_items[item])
	return mini(count, settings.yard_places.size())


func get_place_transform(place: int) -> Transform3D:
	var frame: Transform3D = station.global_transform if station != null else Transform3D.IDENTITY
	return frame * Transform3D(Basis(Vector3.UP, settings.yard_yaw), settings.yard_places[place])


## First free place (no own vehicle and nothing else stands there), -1 = the yard is full.
func find_free_place() -> int:
	for i: int in get_place_count():
		var taken: bool = false
		var at: Vector3 = get_place_transform(i).origin
		for r: Record in records:
			if _is_out(r) and r.node.global_position.distance_to(at) < 3.2:
				taken = true
				break
		if not taken:
			return i
	return -1


## Brings an own vehicle from the garage to the yard. False when the yard is full or it is away.
func bring_out(id: StringName) -> bool:
	var r: Record = find_record(id)
	if r == null or r.where == Where.SHOP or r.where == Where.ORDERED or r.where == Where.TOW:
		return false
	var place: int = find_free_place()
	if place < 0:
		return false
	_place_at(r, get_place_transform(place))
	r.where = Where.YARD
	r.place = place
	fleet_changed.emit()
	return true


## Puts an own vehicle away into the garage (to free a place). Not the one he sits in.
func put_away(id: StringName) -> bool:
	var r: Record = find_record(id)
	if r == null or not _is_out(r) or _is_in_use(r.node):
		return false
	_hide(r)
	r.where = Where.GARAGE
	fleet_changed.emit()
	return true


func _is_in_use(vehicle: DrivableVehicle) -> bool:
	return vehicle.is_controlled() or RoadDriver.of(vehicle) != null


func _hide(r: Record) -> void:
	if not is_instance_valid(r.node):
		return
	r.node.set_siren(false)
	r.node.visible = false
	r.node.freeze = true
	r.node.collision_layer = 0
	r.node.collision_mask = 0
	r.node.process_mode = Node.PROCESS_MODE_DISABLED
	r.node.remove_from_group(DrivableVehicle.GROUP)
	r.node.remove_from_group(POLICE_GROUP)
	var door: Interactable = r.node.get_node_or_null(^"Door") as Interactable
	if door != null:
		door.enabled = false


func _place_at(r: Record, xform: Transform3D) -> void:
	if not is_instance_valid(r.node):
		_make_node(r)
	var node: DrivableVehicle = r.node
	node.process_mode = Node.PROCESS_MODE_INHERIT
	node.visible = true
	node.collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	node.collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES | Constants.PHYSICS_LAYER_CHARACTERS
	node.freeze = false
	node.simulated = true
	node.linear_velocity = Vector3.ZERO
	node.angular_velocity = Vector3.ZERO
	node.global_transform = xform.translated(Vector3.UP * LIFT_M)
	node.add_to_group(DrivableVehicle.GROUP)
	node.add_to_group(POLICE_GROUP)
	var door: Interactable = _give_door(node)
	door.enabled = not node.is_controlled()


func _make_node(r: Record) -> void:
	var vehicle: DrivableVehicle = DrivableVehicle.create(r.type)
	vehicle.vehicle_id = r.id
	vehicle.name = String(r.id).to_pascal_case()
	world_root.add_child(vehicle)
	r.node = vehicle
	if r.saved.is_empty():
		vehicle.set_fleet_number(r.number)
		vehicle.refresh_upgrades()
	else:
		vehicle.apply_state(r.saved)
		vehicle.vehicle_id = r.id
	vehicle.set_controlled(false)


# --- repairs ---

func get_repair_cost(id: StringName) -> int:
	var r: Record = find_record(id)
	if r == null or not is_instance_valid(r.node):
		return 0
	return EconomySystem.compute_vehicle_repair_cost(r.node.spec.repair_value, r.node.damage.stage) \
			+ r.node.damage.flat_count() * settings.tire_price


## Buddy repairs it: the station pays, it is away for an hour per stage. &"" = started, else the reason why not:
## &"away", &"in_use", &"fine", &"no_money".
func repair(id: StringName) -> StringName:
	var r: Record = find_record(id)
	if r == null or not _is_out(r) and r.where != Where.GARAGE:
		return &"away"
	if _is_in_use(r.node):
		return &"in_use"
	var stages: int = r.node.damage.stage
	if stages == 0 and r.node.damage.flat_count() == 0 and r.node.damage.points_lost < 1.0:
		return &"fine"
	if not EconomySystem.pay_expense(EconomySystem.WALLET_STATION, get_repair_cost(id), &"vehicle_repair"):
		return &"no_money"
	_send_to_shop(r, &"repair", float(maxi(stages, 1)) * settings.repair_hours_per_stage)
	return &""


func _send_to_shop(r: Record, job: StringName, hours: float) -> void:
	_hide(r)
	r.where = Where.SHOP
	r.job = job
	r.ready_h = now_hours() + hours
	fleet_changed.emit()


# --- upgrades ---

## Why [param upgrade_id] cannot be fitted to [param id] now: &"" = it can; &"away", &"owned", &"rank", &"previous",
## &"no_money", &"unknown", &"not_for_this" (sirens and paints are for police cars only).
func get_upgrade_block(id: StringName, upgrade_id: StringName) -> StringName:
	var r: Record = find_record(id)
	var u: GarageUpgrade = GarageCatalog.get_default().find(upgrade_id)
	if r == null or u == null:
		return &"unknown"
	if not is_instance_valid(r.node) or r.where == Where.SHOP or r.where == Where.ORDERED or r.where == Where.TOW or _is_in_use(r.node):
		return &"away"
	if r.node.upgrades.has(upgrade_id):
		return &"owned"
	if RankSystem.rank < u.rank_required:
		return &"rank"
	if u.needs_previous and r.node.upgrades.level(u.slot) < u.level - 1:
		return &"previous"
	if EconomySystem.station_funds < u.price:
		return &"no_money"
	return &""


## Buys an upgrade for an own vehicle: paid now, fitted when Buddy is done (small 1 game hour, big half a day).
func buy_upgrade(id: StringName, upgrade_id: StringName) -> StringName:
	var why_not: StringName = get_upgrade_block(id, upgrade_id)
	if why_not != &"":
		return why_not
	var u: GarageUpgrade = GarageCatalog.get_default().find(upgrade_id)
	if u.price > 0 and not EconomySystem.pay_expense(EconomySystem.WALLET_STATION, u.price, &"vehicle_upgrade"):
		return &"no_money"
	var r: Record = find_record(id)
	if u.hours <= 0.0:
		_fit(r, upgrade_id)
	else:
		_send_to_shop(r, upgrade_id, u.hours)
	return &""


## Changes to a paint he already owns (free, at once).
func use_paint(id: StringName, paint_id: StringName) -> bool:
	var r: Record = find_record(id)
	if r == null or not is_instance_valid(r.node) or not (r.node.upgrades.has(paint_id) or paint_id == &"paint_classic"):
		return false
	r.node.upgrades.paint = paint_id
	r.node.refresh_upgrades()
	fleet_changed.emit()
	return true


func _fit(r: Record, upgrade_id: StringName) -> void:
	r.node.upgrades.install(upgrade_id)
	r.node.refresh_upgrades()
	fleet_changed.emit()


# --- buying ---

func _on_purchase(item_id: StringName, _cost: int) -> void:
	if item_id == &"old_cruiser_repair":
		var main: Record = find_record(MAIN_CAR)
		if main != null and is_instance_valid(main.node):
			main.node.damage.repair()
			fleet_changed.emit()
		return
	var type: StringName = VehicleCatalog.type_for_item(item_id)
	if type != &"" and world_root != null:
		order(type)


## A bought vehicle comes to the yard within a game hour (partD).
func order(type: StringName) -> StringName:
	var r: Record = _new_record(type)
	r.where = Where.ORDERED
	r.ready_h = now_hours() + settings.delivery_hours
	fleet_changed.emit()
	return r.id


func _new_record(type: StringName) -> Record:
	var r: Record = Record.new()
	r.type = type
	_next_number = 11
	for other: Record in records:
		_next_number = maxi(_next_number, other.number)
	_next_number += 1
	r.number = _next_number
	r.id = StringName("%s_%d" % [type, r.number])
	records.append(r)
	return r


# --- towing ---

## Tows a vehicle to the station: $150 from the station's account; a tow truck comes, loads it and drives off (when he
## does not watch it simply takes two minutes). A car that is not the station's is impounded and gone.
## &"" = on its way, else &"no_money", &"in_use", &"unknown".
func tow(vehicle: DrivableVehicle, free: bool = false) -> StringName:
	if vehicle == null or not is_instance_valid(vehicle):
		return &"unknown"
	if vehicle.is_controlled():
		return &"in_use"
	for t: Dictionary in _tows:
		if t["vehicle"] == vehicle:
			return &""
	if not free and not EconomySystem.pay_expense(EconomySystem.WALLET_STATION, EconomySystem.get_price(settings.tow_item), &"tow", true):
		return &"no_money"
	var driver: RoadDriver = RoadDriver.of(vehicle)
	if driver != null:
		driver.leave()
	var r: Record = _record_of(vehicle)
	if r != null:
		r.where = Where.TOW
	var job: Dictionary = {"vehicle": vehicle, "record": r, "left": settings.tow_seconds, "truck": _send_tow_truck(vehicle), "loaded": false}
	_tows.append(job)
	tow_started.emit(vehicle)
	fleet_changed.emit()
	return &""


func _send_tow_truck(vehicle: DrivableVehicle) -> DrivableVehicle:
	var network: RoadNetwork = RoadNetwork.get_active()
	if network == null:
		return null
	var best: RoadNetwork.Lane = null
	var best_d: float = INF
	for lane: RoadNetwork.Lane in network.lanes_near(vehicle.global_position, settings.tow_spawn_max_m):
		var d: float = lane.point(0.0).distance_to(vehicle.global_position)
		if d >= settings.tow_spawn_min_m and d < best_d and not lane.next.is_empty():
			best_d = d
			best = lane
	if best == null:
		return null
	var truck: DrivableVehicle = DrivableVehicle.create(&"tow_truck", true)
	truck.name = "TowTruck%d" % (Time.get_ticks_msec() % 100000)
	world_root.add_child(truck)
	truck.global_transform = Transform3D(Basis.looking_at(best.direction(0.0), Vector3.UP, true), best.point(1.0))
	truck.set_simulated(false)
	var driver: RoadDriver = RoadDriver.hire(truck, DriverProfile.make(DriverProfile.HEAVY))
	driver.go_to(vehicle.global_position, false, 9.0)
	driver.ignored = [vehicle]
	return truck


func _update_tows(delta: float) -> void:
	for i: int in range(_tows.size() - 1, -1, -1):
		var job: Dictionary = _tows[i]
		if not is_instance_valid(job["vehicle"]):
			_free_truck(job)
			_tows.remove_at(i)
			continue
		var vehicle: DrivableVehicle = job["vehicle"]
		job["left"] = float(job["left"]) - delta
		var truck: DrivableVehicle = job["truck"] as DrivableVehicle if is_instance_valid(job["truck"]) else null
		if truck != null and not bool(job["loaded"]):
			var driver: RoadDriver = RoadDriver.of(truck)
			if truck.global_position.distance_to(vehicle.global_position) < 14.0 and absf(truck.get_speed_mps()) < 1.0 \
					or (driver != null and driver.behaviour == null):
				job["loaded"] = true
				vehicle.load_onto(truck)
				if driver != null:
					driver.go_to(get_place_transform(0).origin if station != null else truck.global_position + Vector3(300.0, 0.0, 0.0), false, 20.0)
		var watched: bool = _is_watched(truck if truck != null else vehicle)
		if (bool(job["loaded"]) and not watched) or (float(job["left"]) <= 0.0 and not watched):
			_free_truck(job)
			_tows.remove_at(i)
			_finish_tow(job)


func _free_truck(job: Dictionary) -> void:
	if is_instance_valid(job["truck"]):
		var truck: DrivableVehicle = job["truck"]
		var vehicle: Variant = job["vehicle"]
		if is_instance_valid(vehicle) and (vehicle as DrivableVehicle).carried_by == truck:
			(vehicle as DrivableVehicle).unload(truck.global_transform)
		truck.queue_free()


func _finish_tow(job: Dictionary) -> void:
	var r: Record = job["record"] as Record
	if r == null:
		var stranger: DrivableVehicle = job["vehicle"]
		guests.erase(stranger)
		stranger.queue_free()
		towed.emit(&"")
		return
	r.where = Where.GARAGE
	if not bring_out(r.id):
		_hide(r)
	towed.emit(r.id)
	vehicle_ready.emit(r.id, REASON_TOWED)


## True when the player could see it.
func _is_watched(node: Node3D) -> bool:
	var focus: Node3D = RoadDriver.get_focus()
	if focus == null:
		return false
	var d: float = focus.global_position.distance_to(node.global_position)
	return d < 85.0


# ------------------------------------------------------------------------------------------------------ time
## Game hours since the start of the game.
static func now_hours() -> float:
	return float(TimeWeather.day) * HOURS_PER_DAY + TimeWeather.hour


func _process(delta: float) -> void:
	if world_root == null:
		return
	_update_tows(delta)
	_state_s -= delta
	if _state_s > 0.0:
		return
	_state_s = settings.state_interval_s
	guests = guests.filter(func(g: Variant) -> bool: return is_instance_valid(g))
	for r: Record in records:
		if (r.where == Where.SHOP or r.where == Where.ORDERED) and now_hours() >= r.ready_h:
			_deliver(r)
		elif r.where == Where.YARD and is_instance_valid(r.node) and station != null and r.place >= 0 \
				and r.node.global_position.distance_to(get_place_transform(r.place).origin) > 4.0:
			r.where = Where.STREET
			r.place = -1
	if record_state:
		GameState.flags[FLAG] = get_state()


func _deliver(r: Record) -> void:
	var reason: StringName = REASON_BOUGHT if r.where == Where.ORDERED else REASON_REPAIRED
	if not is_instance_valid(r.node):
		_make_node(r)
		_hide(r)
	if r.job == &"repair":
		r.node.damage.repair()
	elif r.job != &"":
		_fit(r, r.job)
	r.job = &""
	r.where = Where.GARAGE
	bring_out(r.id)
	RadioSystem.say(&"buddy", "GARAGE_READY_" + String(reason).to_upper(), RadioSystem.PRIORITY_NORMAL, {"car": tr(r.node.spec.name_key), "number": r.number})
	vehicle_ready.emit(r.id, reason)
	fleet_changed.emit()


# ---------------------------------------------------------------------------------------------------- saving
## JSON-safe state of the whole fleet.
func get_state() -> Dictionary:
	var list: Array[Dictionary] = []
	for r: Record in records:
		var entry: Dictionary = {"id": String(r.id), "type": String(r.type), "number": r.number, "where": r.where, "ready_h": r.ready_h, "job": String(r.job)}
		if is_instance_valid(r.node):
			entry["vehicle"] = r.node.get_state()
		elif not r.saved.is_empty():
			entry["vehicle"] = r.saved
		list.append(entry)
	var current: String = ""
	if world != null and world.get(&"driving") == true:
		var car: DrivableVehicle = world.call(&"get_player_vehicle") as DrivableVehicle
		current = String(car.vehicle_id) if car != null else ""
	return {"version": VERSION, "vehicles": list, "driving": current}


func apply_state(state: Dictionary) -> void:
	for value: Variant in state.get("vehicles", []):
		var entry: Dictionary = value
		var id: StringName = StringName(str(entry.get("id", "")))
		var type: StringName = StringName(str(entry.get("type", "")))
		if not VehicleCatalog.has(type):
			continue
		var r: Record = find_record(id)
		if r == null:
			r = Record.new()
			r.id = id
			r.type = type
			records.append(r)
		r.number = int(entry.get("number", 12))
		r.where = clampi(int(entry.get("where", Where.YARD)), 0, Where.size() - 1)
		r.ready_h = float(entry.get("ready_h", 0.0))
		r.job = StringName(str(entry.get("job", "")))
		r.saved = entry.get("vehicle", {})
		if r.where == Where.ORDERED:
			continue
		var is_main: bool = is_instance_valid(r.node)
		if not is_main:
			_make_node(r)
		elif not r.saved.is_empty():
			r.node.apply_state(r.saved)
			r.node.vehicle_id = r.id
		if r.where == Where.TOW:
			r.where = Where.GARAGE
			_hide(r)
			bring_out(r.id)
			continue
		if r.where == Where.SHOP or r.where == Where.GARAGE:
			_hide(r)
			continue
		# In the car he drives the world already put it where the save says.
		if r.node.is_controlled():
			continue
		var p: Array = r.saved.get("pos", [])
		if p.size() == 3:
			_place_at(r, Transform3D(Basis(Vector3.UP, float(r.saved.get("yaw", 0.0))), Vector3(float(p[0]), maxf(float(p[1]), 0.0), float(p[2]))))
		else:
			bring_out(r.id)
	fleet_changed.emit()


## Id of the vehicle he sat in when the state was written (&"" = on foot).
static func driven_id(state: Dictionary) -> StringName:
	return StringName(str(state.get("driving", "")))

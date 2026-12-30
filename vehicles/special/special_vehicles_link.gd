class_name SpecialVehiclesLink
extends Node
## GameWorld extension: boats, trains, aircraft in the running world (docs/handoff/marine.md). Creates the freight line,
## the red line and the ship traffic, the police's own boat and helicopter once they are bought or given, lets the
## officer get in and out with E, runs what E does on the water, launches the drone, shows the HUD, and is the one place
## missions ask: SpecialVehiclesLink.find(get_tree()).spawn_boat(...).
## The officer stays a node of the world while he drives (standing at the wheel, sitting in the cockpit), so the
## streaming, the radio and the missions find him where he is.

signal player_entered(vehicle: Node3D)
signal player_exited(vehicle: Node3D)
## Something was done at the helm: BoatActions ids, with whom or what.
signal boat_action_done(action: StringName, boat: Boat, target: Node)
signal drone_launched(drone: Drone)
signal drone_ended(drone: Drone, back_home: bool)
signal helicopter_arrived(heli: Helicopter)
signal helicopter_left

const GROUP: StringName = &"special_vehicles_link"
const FLAG: StringName = &"special_vehicles"
const PLAYER_GROUP: StringName = &"player"
const COOLDOWN_S: float = 0.6
const PROMPT_S: float = 0.15
const STORE_S: float = 2.0
const HOLD_FROM_KMH: float = 4.0
const CREW_BACK_S: float = 4.0
const JUMP_S: float = 0.75
const WET_S: float = 1.4
## The marina's police berth at the south end of the harbour quay, and the pads (partD: no pad = the airfield).
const MARINA: Transform3D = Transform3D(Basis.IDENTITY, Vector3(CityPlan.SHORE_X - 0.2, 0.0, 1100.0))
const AIRFIELD_PAD: Vector3 = Vector3(CityPlan.RUNWAY_X - 52.0, 0.0, CityPlan.RUNWAY_Z1 - 90.0)
const BOAT_ITEM: StringName = &"police_boat"
const HELI_ITEM: StringName = &"helicopter"
const PAD_ITEM: StringName = &"helipad"
const DRONE_ITEM: StringName = &"drone"
const OWN_BOAT: StringName = &"police_boat_own"
const OWN_HELI: StringName = &"police_helicopter_own"
const ENTER_KEYS: Dictionary[StringName, String] = {&"boat": "BOAT_PROMPT_ENTER", &"helm": "BOAT_PROMPT_HELM", &"heli": "AIR_PROMPT_ENTER"}
## 800 m from the shore: the police boat turns back (partA, edge of the map).
const SEA_LIMIT_PUSH: float = 6.0

var world: Node = null
var player: PlayerController = null
var root: Node3D = null
var freight: FreightLine = null
var metro: MetroLine = null
var ships: ShipTraffic = null
var city: SpecialCityHooks = null
var hud: SpecialHud = null
## What the officer drives now (Boat / Helicopter / Drone), or null.
var vehicle: Node3D = null
var drone: Drone = null
## The helicopter that came by radio.
var called_heli: Helicopter = null
var drone_battery: float = 1.0
var _cooldown_s: float = 0.0
var _prompt_s: float = 0.0
var _action: Dictionary = {}
var _riders: Dictionary[Node3D, int] = {}
var _busy: bool = false
var _dry_at: Vector3 = Vector3.INF
var _dry_boat: Boat = null
## The partner who holds a boat's wheel, what steers for him, and who stays on board with him: person -> place (boat frame).
var _helmsman: BoatDriver = null
var _crew_boat: Boat = null
var _crew: Dictionary[Node3D, Vector3] = {}
var _ashore_s: float = 0.0
var _dry_ground: Vector3 = Vector3.INF
var _store_s: float = 0.0
var _wet: bool = false
var _heli_wait_s: float = -1.0
var _heli_goal: Vector3 = Vector3.ZERO
var _heli_stay_s: float = 0.0
var _limit_told: bool = false
var _fade: ColorRect = null


func _init() -> void:
	name = "SpecialVehiclesLink"


static func find(tree: SceneTree) -> SpecialVehiclesLink:
	return tree.get_first_node_in_group(GROUP) as SpecialVehiclesLink


func bind_world(game_world: Node) -> void:
	world = game_world
	add_to_group(GROUP)
	player = world.get(&"player") as PlayerController
	if player != null and not player.is_in_group(PLAYER_GROUP):
		player.add_to_group(PLAYER_GROUP)
	WaterProbe.use_city_surface()
	city = SpecialCityHooks.new()
	add_child(city)
	city.bind_world(world)
	root = Node3D.new()
	root.name = "SpecialVehicles"
	(world.get(&"world_root") as Node3D).add_child(root)
	freight = FreightLine.new()
	var laid: RailTrack = city.get_freight_track()
	if laid != null:
		freight.setup(laid, CityPlan.WATER_JUNCTION)
	root.add_child(freight)
	city.connect_freight(freight)
	freight.train_shown.connect(_on_freight_shown)
	metro = MetroLine.new()
	root.add_child(metro)
	metro.structure.street_door_used.connect(_on_metro_door)
	metro.train_shown.connect(func(t: MetroTrain) -> void: t.way_asked.connect(_on_way_asked))
	metro.player_left.connect(func(_t: MetroTrain, station: StringName) -> void: MissionManager.report_event(&"ride_done", station))
	ships = ShipTraffic.new()
	root.add_child(ships)
	city.connect_ships(ships)
	hud = SpecialHud.new()
	hud.link = self
	(world.get(&"hud_root") as Node).add_child(hud)
	_make_fade()
	if player != null and player.has_signal(&"vehicle_enter_requested"):
		player.connect(&"vehicle_enter_requested", _on_enter_requested)
	EconomySystem.purchase_made.connect(func(_item: StringName, _cost: int) -> void: update_owned())
	_build_moorings()
	update_owned()
	_restore()


func _make_fade() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "Fade"
	layer.layer = 40
	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	add_child(layer)


# ------------------------------------------------------------------------------------------------- owned vehicles
## Berths of the police and two public ones; other places add Mooring nodes of their own (group "moorings").
func _build_moorings() -> void:
	for row: Array in [[&"mooring_police", MARINA.origin, BOAT_ITEM], [&"mooring_harbor_1", MARINA.origin + Vector3(0.0, 0.0, -24.0), &""],
			[&"mooring_harbor_2", MARINA.origin + Vector3(0.0, 0.0, 24.0), &""]]:
		var m: Mooring = Mooring.new()
		m.name = String(row[0])
		m.mooring_id = row[0]
		m.water_side = -1.0
		root.add_child(m)
		m.global_position = row[1]


func get_mooring(id: StringName) -> Mooring:
	for node: Node in get_tree().get_nodes_in_group(Mooring.GROUP):
		if (node as Mooring).mooring_id == id and world.is_ancestor_of(node):
			return node as Mooring
	return null


## Puts what the station owns at its place (after a purchase, a promotion, loading).
func update_owned() -> void:
	if EconomySystem.owns(BOAT_ITEM) and get_vehicle_by_id(OWN_BOAT) == null:
		give_boat(BoatCatalog.POLICE, OWN_BOAT)
	if (EconomySystem.owns(HELI_ITEM) or RankSystem.is_unlocked(HELI_ITEM)) and get_vehicle_by_id(OWN_HELI) == null:
		var pad: Transform3D = get_heli_pad()
		var h: Helicopter = spawn_helicopter(Helicopter.KIND_POLICE, pad.origin, pad.basis.get_euler().y, OWN_HELI)
		h.name = "OwnHelicopter"


## A police boat at the marina: the bought one, or the harbour police's on loan (mission 3.4 until chapter 3 ends:
## give_boat(BoatCatalog.HARBOR_POLICE, &"harbor_loan"); take it back with remove_vehicle()).
func give_boat(kind: StringName, id: StringName) -> Boat:
	var b: Boat = spawn_boat(kind, MARINA.origin + Vector3(-3.0, 0.0, 0.0), 0.0, id)
	var m: Mooring = get_mooring(&"mooring_police")
	if m != null and m.is_free():
		m.place_boat(b)
	return b


## The station's roof with the pad (item "helipad"), else the pad at the airfield.
func get_heli_pad() -> Transform3D:
	if EconomySystem.owns(PAD_ITEM):
		for node: Node in get_tree().get_nodes_in_group(LandingPad.GROUP):
			if (node as LandingPad).pad_id == &"station_roof" and world.is_ancestor_of(node):
				return (node as LandingPad).global_transform.translated(Vector3.UP * 0.15)
		var station: Node3D = world.get(&"station") as Node3D
		if station != null and station.has_method(&"get_roof_pad"):
			return station.call(&"get_roof_pad") as Transform3D
	for node: Node in get_tree().get_nodes_in_group(LandingPad.GROUP):
		if (node as LandingPad).pad_id == &"airfield" and world.is_ancestor_of(node):
			return (node as LandingPad).global_transform.translated(Vector3.UP * 0.15)
	var pad: LandingPad = LandingPad.create(&"airfield")
	root.add_child(pad)
	pad.global_position = AIRFIELD_PAD
	return pad.global_transform.translated(Vector3.UP * 0.15)


# ------------------------------------------------------------------------------------------------- spawning
## A boat on the water at [param at], bow to [param yaw]; the player may take it when [param enterable].
func spawn_boat(kind: StringName, at: Vector3, yaw: float = 0.0, id: StringName = &"", enterable: bool = true) -> Boat:
	var b: Boat = Boat.new()
	b.kind = kind
	b.boat_id = id if id != &"" else StringName("%s_%d" % [kind, root.get_child_count()])
	b.name = String(b.boat_id)
	root.add_child(b)
	b.place(Transform3D(Basis(Vector3.UP, yaw), at))
	if enterable:
		make_enterable(b)
	watch_boat(b)
	return b


## Its events go to the missions (also for boats that somebody else put into the world).
func watch_boat(b: Boat) -> void:
	b.passenger_overboard.connect(_on_overboard.bind(b))
	b.engine_stopped.connect(_on_engine_stopped.bind(b))
	b.docked.connect(_on_docked)


func _on_overboard(_passenger: Node3D, _culprit: Boat, b: Boat) -> void:
	MissionManager.report_event(&"passenger_overboard", b.boat_id)


func _on_engine_stopped(reason: StringName, b: Boat) -> void:
	if reason == &"shot":
		MissionManager.report_event(&"boat_engine_stopped", b.boat_id)


func _on_docked(m: Mooring, perfect: bool) -> void:
	MissionManager.report_event(&"boat_docked_perfect" if perfect else &"boat_docked", m.mooring_id)


func spawn_helicopter(kind: StringName, at: Vector3, yaw: float = 0.0, id: StringName = &"", enterable: bool = true) -> Helicopter:
	var h: Helicopter = Helicopter.create(kind)
	h.set_meta(&"vehicle_id", id if id != &"" else kind)
	h.position = at
	h.rotation.y = yaw
	root.add_child(h)
	if enterable and kind == Helicopter.KIND_POLICE:
		make_enterable(h)
	h.landed.connect(func(on: Node3D) -> void: _on_heli_landed(h, on))
	return h


func spawn_plane(kind: StringName, at: Vector3, yaw: float = 0.0, look_seed: int = 5) -> LightPlane:
	var p: LightPlane = LightPlane.create(kind, look_seed)
	p.position = at
	p.rotation.y = yaw
	root.add_child(p)
	return p


func spawn_ship(at: Vector3, yaw: float, name_key: String = CargoShip.NORTH_STAR) -> CargoShip:
	var s: CargoShip = CargoShip.create(name_key)
	s.position = at
	s.rotation.y = yaw
	root.add_child(s)
	return s


## A person in the water waiting for the life ring (missions: event "collected" with his id when he is on board).
func spawn_swimmer(at: Vector3, id: StringName, look: HumanLook = null) -> Swimmer:
	var s: Swimmer = Swimmer.new()
	s.name = String(id)
	s.swimmer_id = id
	if look != null:
		var m: HumanModel = HumanModel.new()
		m.look = look
		s.person = m
	s.position = at
	root.add_child(s)
	s.rescued.connect(func(_s: Swimmer, _b: Boat) -> void: MissionManager.report_event(&"collected", id))
	return s


func get_vehicle_by_id(id: StringName) -> Node3D:
	if id == &"":
		return null
	for child: Node in root.get_children():
		if (child is Boat and (child as Boat).boat_id == id) or child.get_meta(&"vehicle_id", &"") == id:
			return child as Node3D
	for group: StringName in [Boat.GROUP, &"special_vehicles"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			if world.is_ancestor_of(node) and node is Node3D and get_id(node as Node3D) == id:
				return node as Node3D
	return null


func remove_vehicle(node: Node3D) -> void:
	if node == vehicle:
		leave()
	node.queue_free()


## Lets the officer get in with E.
func make_enterable(node: Node3D, prompt_key: String = "") -> Interactable:
	var i: Interactable = node.get_node_or_null(^"Enter") as Interactable
	if i == null:
		i = Interactable.new()
		i.name = "Enter"
		i.kind = Interactable.KIND_ENTER_VEHICLE
		i.target = node
		node.add_child(i)
	i.enabled = true
	if node is Boat:
		var b: Boat = node as Boat
		i.position = b.spec.helm + Vector3(0.0, 0.9, 0.0)
		i.range_m = b.spec.beam_m * 0.5 + 2.9
		i.prompt_key = prompt_key if prompt_key != "" else ENTER_KEYS[&"boat"]
	else:
		i.position = Vector3(-1.2, 1.0, 1.3)
		i.range_m = 2.6
		i.prompt_key = prompt_key if prompt_key != "" else ENTER_KEYS[&"heli"]
	return i


# ------------------------------------------------------------------------------------------------- in and out
func _on_enter_requested(node: Node) -> void:
	if node is Boat or node is Helicopter:
		enter(node as Node3D)


## The officer takes the wheel of [param node] (a Boat or a police Helicopter). False when he can't now.
func enter(node: Node3D) -> bool:
	if vehicle != null or _busy or _cooldown_s > 0.0 or player == null or world.get(&"driving") == true:
		return false
	var heli: Helicopter = node as Helicopter
	if heli != null:
		var reason: StringName = SpecialWeather.helicopter_block_reason(heli.global_position)
		if reason != &"":
			say_block(reason)
			return false
	take_wheel()
	if _crew_boat != null and node != _crew_boat:
		recall_crew()
	vehicle = node
	_cooldown_s = COOLDOWN_S
	player.release_takedown()
	player.release_interact()
	player.input_enabled = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.collision_layer = 0
	var point: Interactable = node.get_node_or_null(^"Enter") as Interactable
	if point != null:
		point.enabled = false
	_pose_player()
	_take_crew_back()
	_board_partners()
	if node.has_signal(&"exit_requested") and not node.is_connected(&"exit_requested", _on_exit_requested):
		node.connect(&"exit_requested", _on_exit_requested)
	if heli != null and not heli.takeoff_refused.is_connected(say_block):
		heli.takeoff_refused.connect(say_block)
		heli.photo_taken.connect(_on_photo)
	node.call(&"set_controlled", true)
	_tell_world(node)
	MissionManager.report_event(&"vehicle_entered", get_id(node))
	player_entered.emit(node)
	return true


static func get_id(node: Node3D) -> StringName:
	if node is Boat:
		return (node as Boat).boat_id
	return StringName(str(node.get_meta(&"vehicle_id", node.name)))


## He stands at the wheel of a boat, sits in a helicopter.
func _pose_player() -> void:
	if vehicle is Boat:
		var b: Boat = vehicle as Boat
		player.global_transform = b.global_transform * Transform3D(Basis(Vector3.UP, 0.0), b.spec.helm)
		player.set_facing_yaw(PI)
		PersonPose.hold_wheel(player, false)
	elif vehicle is Helicopter:
		player.set_facing_yaw(PI)
		PersonPose.hold_wheel(player, true, HelicopterBuilder.SEAT_TOP)


func _tell_world(focus: Node3D) -> void:
	MissionManager.register_player(focus)
	var life: Object = world.get(&"life") as Object
	if life != null and life.has_method(&"set_player"):
		life.call(&"set_player", focus)
	var streamer: Object = world.get(&"streamer") as Object
	if streamer != null:
		streamer.set(&"target", focus)


## The officer leaves the wheel: to [param at] (world), or to the deck / beside the skids.
func leave(at: Vector3 = Vector3.INF) -> bool:
	if vehicle == null:
		return false
	var node: Node3D = vehicle
	node.call(&"set_controlled", false)
	vehicle = null
	_cooldown_s = COOLDOWN_S
	_action = {}
	var out: Vector3 = at
	var forward: Vector3 = node.global_basis.z
	if _helmsman != null:
		_leave_crew(node as Boat)
	if not out.is_finite():
		if node is Boat:
			var b: Boat = node as Boat
			out = b.to_global(b.spec.helm + Vector3(0.0, 0.06, -0.55))
		else:
			out = (node as Helicopter).get_exit_point()
	PersonPose.release(player)
	player.global_transform = Transform3D(Basis.IDENTITY, out)
	player.velocity = Vector3.ZERO
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	player.set_facing_yaw(atan2(-forward.x, -forward.z))
	player.set_view(atan2(-forward.x, -forward.z), -0.12)
	player.input_enabled = true
	player.camera.current = true
	if node is Boat and not at.is_finite():
		(node as Boat).ride.add_rider(player)
	_leave_partners(node, out)
	var point: Interactable = node.get_node_or_null(^"Enter") as Interactable
	if point != null:
		point.enabled = true
		if node is Boat:
			point.prompt_key = ENTER_KEYS[&"boat"] if at.is_finite() else ENTER_KEYS[&"helm"]
	_tell_world(player)
	_prompt(&"", "")
	player_exited.emit(node)
	return true


## Partners who follow him and stand near sit down on the free seats.
func _board_partners() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"partners"):
		var p: CharacterBody3D = node as CharacterBody3D
		if p == null or p.get(&"following") == false or p.process_mode == Node.PROCESS_MODE_DISABLED \
				or p.global_position.distance_to(vehicle.global_position) > 22.0:
			continue
		var seat: int = _free_seat()
		if seat < 0:
			return
		_riders[p] = seat
		p.process_mode = Node.PROCESS_MODE_DISABLED
		p.set_meta(&"special_layer", p.collision_layer)
		p.collision_layer = 0
		PersonPose.sit(p, 0.46 if vehicle is Boat else HelicopterBuilder.SEAT_TOP, seat)


func _free_seat() -> int:
	var count: int = (vehicle as Boat).spec.seats.size() if vehicle is Boat else 4
	for i: int in range(0 if vehicle is Boat else 1, count):
		var taken: bool = _riders.values().has(i)
		var seated: Dictionary = vehicle.get(&"seated") as Dictionary
		if not taken and (not seated.has(i) or not is_instance_valid(seated[i])):
			return i
	return -1


func _leave_partners(from: Node3D, near: Vector3) -> void:
	var k: int = 0
	for p: Node3D in _riders.keys():
		if not is_instance_valid(p):
			continue
		k += 1
		PersonPose.release(p)
		if from is Boat and (from as Boat).ride.bounds.has_point(from.to_local(near)):
			# On deck: they stay on their seats' places, standing.
			p.global_position = from.to_global((from as Boat).spec.seats[_riders[p]] + Vector3.UP * 0.06)
			(from as Boat).ride.add_rider(p)
		else:
			p.global_position = near + from.global_basis.x * (0.9 * float(k)) + Vector3.UP * 0.05
		(p as CharacterBody3D).velocity = Vector3.ZERO
		(p as CharacterBody3D).collision_layer = int(p.get_meta(&"special_layer", Constants.PHYSICS_LAYER_CHARACTERS))
		p.process_mode = Node.PROCESS_MODE_INHERIT
	_riders.clear()


## "Meir, take the wheel!": the partner on board keeps the boat hull to hull with [param other] (3.10) until the officer
## touches the controls or takes the wheel again. False without a partner, unless [param anybody] (a borrowed crew).
func hand_over_wheel(other: Boat, anybody: bool = false) -> bool:
	var b: Boat = vehicle as Boat
	if b == null or other == null or _helmsman != null or (_riders.is_empty() and not anybody):
		return false
	_helmsman = BoatDriver.attach(b)
	_helmsman.hold_alongside(other, signf(other.to_local(b.global_position).x))
	b.autopilot = true
	for p: Node3D in _riders.keys():
		if is_instance_valid(p):
			PersonPose.release(p)
			PersonPose.hold_wheel(p, false)
			break
	PersonPose.release(player)
	_say("BOAT_SAY_HOLDS_WHEEL")
	return true


## The officer steers himself again.
func take_wheel() -> void:
	if _helmsman == null:
		return
	if is_instance_valid(_helmsman):
		_helmsman.queue_free()
	_helmsman = null
	var b: Boat = vehicle as Boat
	if b == null:
		b = _crew_boat
	if b != null:
		b.autopilot = false
	if vehicle is Boat:
		_pose_player()
		for p: Node3D in _riders.keys():
			if is_instance_valid(p):
				PersonPose.release(p)
				PersonPose.sit(p, 0.46, _riders[p])


## Where the officer is on [param b]: at the wheel, or by the rail when somebody else has it.
func _helm_place(b: Boat) -> Vector3:
	return b.spec.helm if _helmsman == null else b.spec.helm + Vector3(0.0, 0.0, -1.1)


func _rider_place(b: Boat, person: Node3D) -> Vector3:
	if _helmsman != null and _riders.keys()[0] == person:
		return b.spec.helm
	return b.spec.seats[_riders[person]]


## He jumped over: the others stay with the boat and hold it there.
func _leave_crew(b: Boat) -> void:
	_crew_boat = b
	_crew.clear()
	for p: Node3D in _riders.keys():
		if is_instance_valid(p):
			_crew[p] = _rider_place(b, p)
	_riders.clear()
	b.autopilot = false


func _take_crew_back() -> void:
	if _crew_boat == null or vehicle != _crew_boat:
		return
	for p: Node3D in _crew.keys():
		var seat: int = _free_seat()
		if is_instance_valid(p) and seat >= 0:
			_riders[p] = seat
			PersonPose.release(p)
			PersonPose.sit(p, 0.46, seat)
	_crew.clear()
	_crew_boat = null


## The men who stayed on a boat come to the officer (also by itself, when he has been on land for a while).
func recall_crew() -> void:
	if is_instance_valid(_helmsman):
		_helmsman.stop_boat()
	_helmsman = null
	for p: Node3D in _crew.keys():
		if is_instance_valid(p):
			_riders[p] = 0
	if not _riders.is_empty() and player != null:
		_leave_partners(_crew_boat, player.global_position + Vector3.UP * 0.1)
	_crew.clear()
	_crew_boat = null


func _carry_crew(delta: float) -> void:
	if _crew_boat == null:
		return
	if not is_instance_valid(_crew_boat):
		_crew_boat = null
		_helmsman = null
		return
	for p: Node3D in _crew.keys():
		if is_instance_valid(p):
			p.global_transform = Transform3D(_crew_boat.global_basis * Basis(Vector3.UP, PI if _crew[p] != _crew_boat.spec.helm else 0.0), _crew_boat.to_global(_crew[p]))
	_ashore_s = _ashore_s + delta if vehicle == null and player.is_on_floor() and RideFrame.frame_of(player) == null else 0.0
	if _ashore_s > CREW_BACK_S:
		_ashore_s = 0.0
		recall_crew()


func _on_exit_requested() -> void:
	if vehicle == null or world.get(&"gameplay_input_enabled") == false or _busy:
		return
	if vehicle is Boat:
		perform(BoatActions.find(vehicle as Boat))
	elif vehicle is Helicopter and (vehicle as Helicopter).on_ground:
		leave()


# ------------------------------------------------------------------------------------------------- what E does at the helm
## Runs a BoatActions entry. Returns its id when it was done (&"" = nothing happened).
func perform(action: Dictionary) -> StringName:
	var b: Boat = vehicle as Boat
	if b == null:
		return &""
	var id: StringName = action.get("id", BoatActions.NONE)
	var target: Node = action.get("target") as Node
	match id:
		BoatActions.RING:
			LifeRing.throw_from(b, (target as Node3D).global_position)
		BoatActions.PICK_UP:
			(target as FloatingObject).pick_up(b)
		BoatActions.BOARD:
			# A boat that sails: first the partner takes the wheel, then he jumps.
			if absf((target as Boat).get_speed_kmh()) > HOLD_FROM_KMH and hand_over_wheel(target as Boat):
				return &"hold"
			_try_board(b, target as Boat)
		BoatActions.TOW:
			TowRope.tie(b, target as Node3D)
			MissionManager.report_event(&"boat_in_tow", get_id(target as Node3D))
		BoatActions.CAST_OFF:
			b.tow_rope.release()
		BoatActions.MOOR:
			b.moor(target as Mooring)
		BoatActions.ASHORE:
			leave(b.mooring.get_shore_point() if b.mooring != null else action["point"])
		BoatActions.DECK:
			leave()
		_:
			return &""
	boat_action_done.emit(id, b, target)
	return id


## The jump to the boat alongside: only when both rise together; at the wrong moment he lands in the water, and is
## back at his wheel, wet, a moment later.
func _try_board(from: Boat, to: Boat) -> void:
	var result: int = BoatBoarding.check(from, to)
	if result == BoatBoarding.Result.TOO_FAST or result == BoatBoarding.Result.TOO_FAR:
		_say("BOAT_SAY_CLOSER" if result == BoatBoarding.Result.TOO_FAR else "BOAT_SAY_SLOWER")
		return
	if result != BoatBoarding.Result.OK:
		_splash(from)
		return
	jump_to(to)


## He jumps from his boat (or the quay) onto the deck of [param to].
func jump_to(to: Boat) -> void:
	_busy = true
	var start: Vector3 = player.global_position
	if vehicle != null:
		var from: Boat = vehicle as Boat
		start = from.to_global(from.spec.helm + Vector3.UP * 0.1)
		var held: bool = _helmsman != null
		leave(start)
		if not held:
			from.set_drive_input(0.0, 0.0, 0.0)
	player.input_enabled = false
	player.set_physics_process(false)
	PersonPose.climb(player, 0.4)
	var t: Tween = create_tween()
	t.tween_method(func(u: float) -> void:
		var goal: Vector3 = BoatBoarding.landing_point(to, start)
		player.global_position = start.lerp(goal, u) + Vector3.UP * sin(u * PI) * 1.1, 0.0, 1.0, JUMP_S)
	t.tween_callback(func() -> void:
		PersonPose.release(player)
		player.velocity = Vector3.ZERO
		player.set_physics_process(true)
		player.input_enabled = true
		to.ride.add_rider(player)
		to.audio.play(&"creak")
		_busy = false
		MissionManager.report_event(&"boat_boarded", to.boat_id)
		boat_action_done.emit(BoatActions.BOARD, null, to))


func _splash(from: Boat) -> void:
	_busy = true
	from.audio.play(&"splash")
	_say("BOAT_SAY_WET")
	var t: Tween = create_tween()
	t.tween_property(_fade, ^"color:a", 1.0, 0.25)
	t.tween_interval(WET_S * 0.5)
	t.tween_property(_fade, ^"color:a", 0.0, 0.5)
	t.tween_callback(func() -> void: _busy = false)


# ------------------------------------------------------------------------------------------------- the drone
## Out of the hand (or the open trunk of his car): the drone flies, he stands and looks at the tablet. False when it
## may not fly: storm, no drone, one is up already.
func launch_drone(borrowed: bool = false, long_battery: bool = false) -> bool:
	if vehicle != null or drone != null or _busy:
		return false
	if not borrowed and not EconomySystem.owns(DRONE_ITEM):
		return false
	var reason: StringName = SpecialWeather.drone_block_reason()
	if reason != &"":
		say_block(reason)
		return false
	if drone_battery < 0.08:
		_say("AIR_SAY_CHARGING")
		return false
	var facing: Vector3 = player.get_facing()
	var yaw: float = atan2(facing.x, facing.z)
	drone = Drone.launch(root, player.global_position + Vector3.UP * 1.5 + facing * 0.7, player, yaw, long_battery)
	drone.battery_s = drone.battery_max_s * drone_battery
	drone.exit_requested.connect(func() -> void: drone.return_home())
	drone.landed.connect(_on_drone_landed)
	drone.target_marked.connect(_on_target_marked)
	drone.photo_taken.connect(_on_photo)
	drone.spotted.connect(func(who: Node3D) -> void: MissionManager.report_event(&"drone_spotted", StringName(who.name)))
	drone.battery_low.connect(func() -> void: _say("AIR_SAY_BATTERY"))
	player.release_interact()
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	drone.set_controlled(true)
	MissionManager.report_event(&"drone_launched", DRONE_ITEM)
	drone_launched.emit(drone)
	return true


func _on_drone_landed(at: Vector3) -> void:
	var back: bool = at.distance_to(player.global_position) < 8.0
	drone_battery = drone.get_battery()
	drone.set_controlled(false)
	if vehicle == null:
		player.input_enabled = true
		player.camera.current = true
	var d: Drone = drone
	drone = null
	_prompt(&"", "")
	drone_ended.emit(d, back)
	if back:
		d.queue_free()
	else:
		# It lies somewhere: he has to fetch it (E).
		var i: Interactable = Interactable.new()
		i.kind = Interactable.KIND_USE
		i.prompt_key = "AIR_PROMPT_TAKE_DRONE"
		i.range_m = 2.0
		i.interaction_completed.connect(func(_who: Node) -> void: d.queue_free())
		d.add_child(i)


## T from the air: the mark goes to all units (RadioSystem), and follows a man or a car.
func _on_target_marked(target: Node3D, at: Vector3 = Vector3.INF) -> void:
	var place: Vector3 = target.global_position if target != null else at
	if not place.is_finite():
		return
	var id: StringName = &""
	if target != null:
		var own: Variant = target.get(&"vehicle_id")
		if own == null or StringName(str(own)) == &"":
			own = target.get(&"suspect_id")
		id = StringName(str(own)) if own != null and StringName(str(own)) != &"" else StringName(target.name)
	RadioSystem.place_mark(place, id, &"ground" if target == null else (&"person" if target is CharacterBody3D and not target is Helicopter else &"vehicle"))
	if target != null:
		MissionManager.report_event(&"target_marked", id)


func _on_photo(targets: Array[Node3D]) -> void:
	for t: Node3D in targets:
		MissionManager.report_event(&"photo_taken", StringName(t.name))


# ------------------------------------------------------------------------------------------------- the helicopter by radio
## "Dispatch: helicopter": comes to [param at] after one minute with the pad, three without, hangs over the place for up to
## three minutes, light on [param target]. [param borrowed] = the neighbouring district's, with pilot Adams (4.10).
func call_helicopter(at: Vector3, target: Node3D = null, borrowed: bool = false, in_seconds: float = -1.0) -> bool:
	if called_heli != null or _heli_wait_s >= 0.0:
		_heli_goal = at
		if called_heli != null:
			HelicopterPilot.attach(called_heli).hover_at(at + Vector3.UP * 32.0)
		return called_heli != null
	if SpecialWeather.helicopter_block_reason(at) != &"":
		say_block(SpecialWeather.helicopter_block_reason(at))
		return false
	if not borrowed and not (EconomySystem.owns(HELI_ITEM) or RankSystem.is_unlocked(HELI_ITEM)):
		return false
	_heli_goal = at
	_heli_wait_s = in_seconds if in_seconds >= 0.0 else (AircraftNumbers.HELI_ARRIVE_WITH_PAD_S if EconomySystem.owns(PAD_ITEM) else AircraftNumbers.HELI_ARRIVE_WITHOUT_PAD_S)
	_heli_stay_s = AircraftNumbers.HELI_STAY_S
	if target != null:
		set_meta(&"heli_target", target)
	return true


func _update_called_heli(delta: float) -> void:
	if _heli_wait_s >= 0.0:
		_heli_wait_s -= delta
		if _heli_wait_s < 0.0:
			# It appears 450 m away and high, already on its way.
			var from: Vector3 = _heli_goal + Vector3(320.0, 95.0, 320.0)
			called_heli = spawn_helicopter(Helicopter.KIND_POLICE, from, 0.0, &"helicopter_called", false)
			called_heli.set_flying(from, atan2(-320.0, -320.0))
			called_heli.add_crew()
			called_heli.set_siren(true)
			var pilot: HelicopterPilot = HelicopterPilot.attach(called_heli)
			var target: Variant = get_meta(&"heli_target", null)
			if is_instance_valid(target) and target is Helicopter:
				pilot.block(target as Helicopter)
			elif is_instance_valid(target) and target is Node3D:
				pilot.follow(target as Node3D)
			else:
				pilot.hover_at(_heli_goal + Vector3.UP * 32.0)
			remove_meta(&"heli_target")
			pilot.arrived.connect(func() -> void: helicopter_arrived.emit(called_heli), CONNECT_ONE_SHOT)
	elif called_heli != null:
		_heli_stay_s -= delta
		if _heli_stay_s <= 0.0:
			send_helicopter_home()


func send_helicopter_home() -> void:
	if called_heli == null:
		return
	var h: Helicopter = called_heli
	called_heli = null
	var pilot: HelicopterPilot = HelicopterPilot.attach(h)
	pilot.leave(h.global_position + Vector3(700.0, 60.0, 500.0))
	pilot.arrived.connect(h.queue_free)
	helicopter_left.emit()


func _on_heli_landed(h: Helicopter, _on: Node3D) -> void:
	var pad: LandingPad = LandingPad.nearest(get_tree(), h.global_position)
	if pad != null and pad.global_position.distance_to(h.global_position) < 5.0:
		MissionManager.report_event(&"helicopter_landed", pad.pad_id)


## Weather or a helicopter overhead forbids it: he says so.
func say_block(reason: StringName) -> void:
	_say("AIR_SAY_%s" % String(reason).to_upper())


# ------------------------------------------------------------------------------------------------- trains
func _on_freight_shown(train: FreightTrain) -> void:
	train.vehicle_in_danger.connect(_on_vehicle_in_danger)


## He stays on the rails with his car: he is out in time, the empty car is pushed aside (partA).
func _on_vehicle_in_danger(node: Node3D, seconds: float) -> void:
	if seconds < 2.2 and node == world.get(&"car") and world.get(&"driving") == true:
		world.call(&"exit_car")
		var side: Vector3 = node.global_basis.x
		player.global_position = node.global_position + side * 3.4 + Vector3.UP * 0.2


func _on_metro_door(station: StringName, person: Node3D, to_street: bool) -> void:
	if person != player or _busy:
		return
	_busy = true
	var goal: Vector3 = MetroPlan.STREET_EXITS[station] + Vector3(0.0, 0.1, 3.4) if to_street else Vector3.INF
	var t: Tween = create_tween()
	t.tween_property(_fade, ^"color:a", 1.0, 0.35)
	t.tween_callback(func() -> void:
		if not to_street:
			metro.structure.update_view(MetroPlan.get_platform(station, 1).origin, true)
			var node: MetroStationNode = metro.structure.stations.get(station) as MetroStationNode
			goal = node.get_foot_of_stairs(1) if node != null else MetroPlan.get_platform(station, 1) * Vector3(-2.0, 0.1, 0.0)
		player.global_position = goal
		player.velocity = Vector3.ZERO)
	t.tween_interval(0.25)
	t.tween_property(_fade, ^"color:a", 0.0, 0.4)
	t.tween_callback(func() -> void:
		_busy = false
		MissionManager.report_event(&"metro_street" if to_street else &"metro_platform", station))


func _on_way_asked(_car: MetroCar, who: Node3D) -> void:
	if who == player:
		_say("METRO_SAY_EXCUSE_ME")


## A line of the officer himself: subtitle only.
func _say(key: String) -> void:
	var prompts: Object = world.get(&"prompts") as Object
	if prompts != null and prompts.has_method(&"show_subtitle"):
		prompts.call(&"show_subtitle", key)


# ------------------------------------------------------------------------------------------------- every frame
func _prompt(action: StringName, key: String) -> void:
	var prompts: Object = world.get(&"prompts") as Object
	if prompts != null and prompts.has_method(&"show_prompt"):
		prompts.call(&"show_prompt", action, key)


func _input(event: InputEvent) -> void:
	# Driving a boat with a caught mouse: the first Esc already opens the pause menu, as in the car.
	if (vehicle != null or drone != null) and event.is_action_pressed(&"pause") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if world == null:
		return
	_cooldown_s = maxf(0.0, _cooldown_s - delta)
	_store_s -= delta
	if _store_s <= 0.0:
		_store_s = STORE_S
		if world.get(&"record_world_state") == true:
			store_state()
	_carry_seated()
	_carry_crew(delta)
	_update_called_heli(delta)
	if drone == null and drone_battery < 1.0:
		drone_battery = minf(1.0, drone_battery + delta / AircraftNumbers.DRONE_CHARGE_S)
	_watch_water()


func _touches_wheel() -> bool:
	for action: StringName in [&"throttle", &"brake", &"steer_left", &"steer_right"]:
		if Input.get_action_strength(action) > 0.5:
			return true
	return false


## Whoever drives or rides is where his seat is.
func _carry_seated() -> void:
	if vehicle == null:
		return
	var turn: Basis = vehicle.global_basis
	if vehicle is Boat:
		var b: Boat = vehicle as Boat
		player.global_transform = Transform3D(turn, b.to_global(_helm_place(b)))
		for p: Node3D in _riders.keys():
			if is_instance_valid(p):
				var place: Vector3 = _rider_place(b, p)
				p.global_transform = Transform3D(turn * Basis(Vector3.UP, PI if place != b.spec.helm else 0.0), b.to_global(place))
		if _helmsman != null and not b.input_locked and _touches_wheel():
			take_wheel()
		_sea_limit(b)
	elif vehicle is Helicopter:
		var body: Node3D = (vehicle as Helicopter).body_node
		var seats: Array[Vector3] = [HelicopterBuilder.SEAT_PILOT, HelicopterBuilder.SEAT_LEFT]
		seats.append_array(HelicopterBuilder.SEATS_BACK)
		player.global_transform = body.global_transform * Transform3D(Basis.IDENTITY, seats[0])
		for p: Node3D in _riders.keys():
			if is_instance_valid(p):
				p.global_transform = body.global_transform * Transform3D(Basis(Vector3.UP, PI), seats[_riders[p]])


## Beyond 800 m from the shore the current carries the boat back, and the dispatcher says so once.
func _sea_limit(b: Boat) -> void:
	if city.has_sea_limit():
		b.apply_central_force(city.get_sea_push(b.global_position) * b.mass)
		return
	var over: float = CityPlan.SEA_LIMIT_X - b.global_position.x
	if over > 0.0:
		b.apply_central_force(Vector3.RIGHT * b.mass * minf(over * 0.12, SEA_LIMIT_PUSH))
		if not _limit_told:
			_limit_told = true
			RadioSystem.say(&"dispatch", "BOAT_SAY_LIMIT", RadioSystem.PRIORITY_NORMAL)
	elif over < -60.0:
		_limit_told = false


func _process(delta: float) -> void:
	if world == null:
		return
	var locked: bool = world.get(&"gameplay_input_enabled") == false
	var view: Camera3D = get_viewport().get_camera_3d()
	if view != null:
		city.update_streets(view.global_position)
	if vehicle != null:
		vehicle.set(&"input_locked", locked or _busy)
	if drone != null:
		drone.input_locked = locked
	_prompt_s -= delta
	if _prompt_s > 0.0:
		return
	_prompt_s = PROMPT_S
	if locked or _busy:
		return
	if vehicle is Boat:
		_action = BoatActions.find(vehicle as Boat)
		var id: StringName = _action["id"]
		_prompt(&"exit_vehicle" if id != &"" else &"", BoatActions.PROMPTS.get(id, ""))
	elif vehicle is Helicopter:
		var h: Helicopter = vehicle as Helicopter
		if h.on_ground:
			_prompt(&"air_exit", "AIR_PROMPT_EXIT")
		elif h.ground_clearance < 60.0 and not h.auto_landing and h.can_land_here() and h.get_speed_kmh() < 40.0:
			_prompt(&"air_land", "AIR_PROMPT_LAND")
		else:
			_prompt(&"", "")
	elif drone != null:
		_prompt(&"air_exit", "AIR_PROMPT_RECALL")
	if (vehicle is Boat or vehicle is Helicopter) and not locked and Input.is_action_pressed(&"mark"):
		_mark_ahead()


## T from a boat or the helicopter: what is in the middle of the picture.
func _mark_ahead() -> void:
	if not Input.is_action_just_pressed(&"mark") and _prompt_s < PROMPT_S:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var best: Node3D = null
	var best_a: float = 0.12
	for group: StringName in [&"suspects", &"traffic_vehicles", &"vehicles", &"special_vehicles", Boat.GROUP, FloatingObject.GROUP]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var t: Node3D = node as Node3D
			if t == null or t == vehicle:
				continue
			var to: Vector3 = t.global_position + Vector3.UP - camera.global_position
			var a: float = (-camera.global_basis.z).angle_to(to)
			if to.length() < 420.0 and a < best_a:
				best_a = a
				best = t
	var heli: Helicopter = vehicle as Helicopter
	if best != null:
		if heli != null:
			heli.track(null if heli.tracked == best else best)
		_on_target_marked(best)
		return
	if heli != null and heli.tracked != null:
		heli.track(null)
		return
	var from: Vector3 = camera.global_position
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * 420.0, Constants.PHYSICS_LAYER_WORLD))
	if not hit.is_empty():
		_on_target_marked(null, hit["position"])


## He fell into the water on foot: a moment later he is back on the deck or on the quay, wet and unhurt.
func _watch_water() -> void:
	if player == null:
		return
	var at: Vector3 = player.global_position
	var frame: RideFrame = RideFrame.frame_of(player)
	city.guard_player(_wet or vehicle != null or frame != null or is_instance_valid(_dry_boat) or MetroPlan.in_tube(at))
	if _wet or player.process_mode == Node.PROCESS_MODE_DISABLED or MetroPlan.in_tube(at):
		return
	if player.is_on_floor():
		_dry_boat = frame.body as Boat if frame != null else null
		_dry_at = _dry_boat.to_local(at) if _dry_boat != null else at
		if frame == null:
			_dry_ground = at
		return
	if not WaterProbe.is_water(at.x, at.z) or at.y > WaterProbe.get_height(at.x, at.z) - 0.7 or not _dry_at.is_finite():
		return
	_wet = true
	var t: Tween = create_tween()
	t.tween_property(_fade, ^"color:a", 1.0, 0.3)
	t.tween_callback(func() -> void:
		var back: Vector3 = _dry_boat.to_global(_dry_at) if is_instance_valid(_dry_boat) else _dry_at
		player.global_position = back + Vector3.UP * 0.1
		player.velocity = Vector3.ZERO
		_say("BOAT_SAY_WET"))
	t.tween_interval(0.5)
	t.tween_property(_fade, ^"color:a", 0.0, 0.5)
	t.tween_callback(func() -> void: _wet = false)


# ------------------------------------------------------------------------------------------------- save
## Where the station's own boat and helicopter stand, and the timetables. Kept in GameState (flag "special_vehicles").
func capture_state() -> Dictionary:
	var out: Dictionary = {"version": 1, "drone_battery": drone_battery, "freight": freight.get_state(), "metro": metro.get_state()}
	for id: StringName in [OWN_BOAT, OWN_HELI]:
		var node: Node3D = get_vehicle_by_id(id)
		if node != null:
			var p: Vector3 = node.global_position
			out[String(id)] = [p.x, p.y, p.z, node.global_rotation.y]
	# Where the officer continues when he was not on his own feet on the ground.
	if vehicle != null and (get_id(vehicle) == OWN_BOAT or get_id(vehicle) == OWN_HELI):
		out["aboard"] = String(get_id(vehicle))
		out["airborne"] = vehicle is Helicopter and not (vehicle as Helicopter).on_ground
	elif vehicle != null:
		out["place"] = _place_row(MARINA.origin + Vector3(1.6, 0.2, 0.0) if vehicle is Boat else get_heli_pad().origin)
	elif metro.get_player_train() != null or (player != null and MetroPlan.in_tube(player.global_position)):
		out["place"] = _place_row(MetroPlan.get_platform(_nearest_station(player.global_position), 1) * Vector3(-2.0, 0.1, 0.0))
	elif player != null and RideFrame.frame_of(player) != null:
		out["place"] = _place_row(_dry_ground)
	return out


static func _place_row(p: Vector3) -> Array:
	return [p.x, p.y, p.z] if p.is_finite() else []


static func _nearest_station(at: Vector3) -> StringName:
	var best: StringName = &""
	var best_m: float = INF
	for id: StringName in MetroPlan.STATIONS:
		var d: float = MetroPlan.get_platform(id, 1).origin.distance_to(at)
		if d < best_m:
			best_m = d
			best = id
	return best


## Called every few seconds (GameWorld does the same with the officer's place); a save takes the last one.
func store_state() -> void:
	GameState.flags[FLAG] = capture_state()


func _restore() -> void:
	var state: Variant = GameState.get_flag(FLAG, null)
	if not (state is Dictionary):
		return
	apply_state(state as Dictionary)
	if world.has_signal(&"world_ready"):
		world.connect(&"world_ready", _put_aboard.bind(state as Dictionary), CONNECT_ONE_SHOT)


## Back at the helm, in the air, or on the platform, where the game was saved.
func _put_aboard(state: Dictionary) -> void:
	if world.get(&"restored_from_save") != true:
		return
	var row: Variant = state.get("place")
	if row is Array and (row as Array).size() == 3:
		player.global_position = Vector3(float(row[0]), float(row[1]), float(row[2]))
		player.velocity = Vector3.ZERO
		return
	var node: Node3D = get_vehicle_by_id(StringName(str(state.get("aboard", ""))))
	if node == null or not enter(node):
		return
	var h: Helicopter = node as Helicopter
	if h != null and state.get("airborne") == true:
		h.set_flying(h.global_position, h.global_rotation.y)


func apply_state(state: Dictionary) -> void:
	drone_battery = clampf(float(state.get("drone_battery", 1.0)), 0.0, 1.0)
	if state.get("freight") is Dictionary:
		freight.apply_state(state["freight"] as Dictionary)
	if state.get("metro") is Dictionary:
		metro.apply_state(state["metro"] as Dictionary)
	var row: Variant = state.get(String(OWN_BOAT))
	var b: Boat = get_vehicle_by_id(OWN_BOAT) as Boat
	if b != null and row is Array and (row as Array).size() == 4 and WaterProbe.is_water(float(row[0]), float(row[2])):
		if b.mooring != null and b.mooring.global_position.distance_to(Vector3(float(row[0]), 0.0, float(row[2]))) > 9.0:
			b.unmoor()
			b.place(Transform3D(Basis(Vector3.UP, float(row[3])), Vector3(float(row[0]), 0.0, float(row[2]))))
	row = state.get(String(OWN_HELI))
	var h: Helicopter = get_vehicle_by_id(OWN_HELI) as Helicopter
	if h != null and row is Array and (row as Array).size() == 4:
		h.apply_state({"x": row[0], "y": row[1], "z": row[2], "yaw": row[3]})

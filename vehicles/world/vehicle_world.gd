class_name VehicleWorld
extends Node
## GameWorld extension: everything about vehicles in the running world (docs/handoff/cars.md). Builds the road
## network for the drivers, the fleet, car chases, traffic stops, plate checks, the tail meter, the drive HUD, and marks
## vehicles with T from the car. Reach the parts through GameWorld.fleet or VehicleWorld.find(tree).

const GROUP: StringName = &"vehicle_world"
const DRIVER_SPEAKER: StringName = &"driver"
const PREWARM: Array[StringName] = [&"sedan", &"old_sedan", &"hatchback", &"taxi", &"pickup", &"small_van", &"city_bus", &"box_truck",
	&"muscle_car", &"black_suv", &"new_cruiser", &"luxury_sedan", &"sports_car", &"garbage_truck", &"tow_truck", &"flour_truck",
	&"refrigerated_truck", &"motorcycle", &"civil_motorcycle", &"bicycle", &"prisoner_van", &"jeep", &"long_hood_truck"]
const MARK_REACH_M: float = 120.0
const MARK_ANGLE_DEG: float = 7.0
const RUN_OVER_KMH: float = 25.0

var world: Node = null
var fleet: VehicleFleet = null
var chase: ChaseDirector = null
var stops: TrafficStops = null
var plates: PlateChecker = null
var tail: TailTracker = null
var hud: DriveHud = null
var stop_panel: TrafficStopPanel = null
var network: RoadNetwork = null
var _warm: bool = false
var _focus: Node3D = null


func _init() -> void:
	name = "VehicleWorld"


static func find(tree: SceneTree) -> VehicleWorld:
	return tree.get_first_node_in_group(GROUP) as VehicleWorld


func bind_world(game_world: Node) -> void:
	world = game_world
	add_to_group(GROUP)
	_build_network()
	VehicleSurface.set_provider(VehicleSurface.district_default)
	RadioSystem.register_unit(DRIVER_SPEAKER, "", "STOP_DRIVER_NAME", &"civilian")
	var root: Node3D = game_world.get(&"world_root") as Node3D
	fleet = VehicleFleet.new()
	fleet.name = "Fleet"
	fleet.record_state = game_world.get(&"record_world_state") == true
	add_child(fleet)
	chase = ChaseDirector.new()
	chase.name = "Chase"
	chase.world_root = root
	chase.lead_getter = get_lead
	chase.district_getter = get_district
	chase.suspect_spawner = _spawn_suspect
	add_child(chase)
	plates = PlateChecker.new()
	plates.name = "Plates"
	plates.lead_getter = get_lead
	plates.district_getter = get_district
	add_child(plates)
	stops = TrafficStops.new()
	stops.name = "Stops"
	stops.chase = chase
	stops.plates = plates
	stops.lead_getter = get_lead
	stops.district_getter = get_district
	add_child(stops)
	tail = TailTracker.new()
	tail.name = "Tail"
	add_child(tail)
	game_world.set(&"fleet", fleet)
	fleet.setup(game_world, root, game_world.get(&"station") as Node3D, game_world.get(&"car") as DrivableVehicle)
	var hud_root: Node = game_world.get(&"hud_root") as Node
	hud = DriveHud.new()
	hud.name = "DriveHud"
	hud.setup(self)
	hud_root.add_child(hud)
	stop_panel = TrafficStopPanel.new()
	stop_panel.name = "TrafficStopPanel"
	stop_panel.setup(self)
	hud_root.add_child(stop_panel)
	game_world.connect(&"player_entered_vehicle", _on_entered)
	game_world.connect(&"player_exited_vehicle", _on_exited)
	_set_focus()
	_restore_driving()


func _exit_tree() -> void:
	RoadNetwork.set_active(null)
	RoadDriver.set_focus(null)
	VehicleSurface.set_provider(Callable())


## The streets for the drivers: the life's own traffic graph (its lights too), else built from the layout.
func _build_network() -> void:
	var life: DistrictLife = world.get(&"life") as DistrictLife
	var layout: DistrictLayout = world.get(&"layout") as DistrictLayout
	if layout == null:
		return
	var graph: DistrictTrafficGraph = life.traffic_graph if life != null else null
	if graph == null:
		graph = DistrictTrafficGraph.build(layout, 1.75, 11.0, 11.0)
	network = RoadNetwork.from_graph(graph.graph, layout.streets, graph.junctions)
	if life != null:
		network.lights = life.lights
	RoadNetwork.set_active(network)


## A save made in another car than the police car: he sits in it again.
func _restore_driving() -> void:
	if world.get(&"restored_from_save") != true or world.get(&"driving") != true:
		return
	var state: Variant = GameState.get_flag(VehicleFleet.FLAG, null)
	if not (state is Dictionary):
		return
	var id: StringName = VehicleFleet.driven_id(state as Dictionary)
	if id == &"" or id == VehicleFleet.MAIN_CAR:
		return
	var vehicle: DrivableVehicle = fleet.get_vehicle(id)
	if vehicle != null:
		world.call(&"switch_vehicle", vehicle)


## The player's vehicle while he is in one, else the officer.
func get_lead() -> Node3D:
	if world == null:
		return null
	var vehicle: Node3D = world.call(&"get_player_vehicle") as Node3D
	return vehicle if vehicle != null else world.get(&"player") as Node3D


func get_player_car() -> DrivableVehicle:
	return world.call(&"get_player_vehicle") as DrivableVehicle if world != null else null


## District index of the player (CrimeSystem order).
func get_district() -> int:
	var lead: Node3D = get_lead()
	return maxi(CityPlan.district_at(lead.global_position), 0) if lead != null else 0


func _spawn_suspect(config: Dictionary) -> Node3D:
	var suspect: Node3D = world.call(&"spawn_suspect", config) as Node3D
	if suspect != null and not bool(config.get("report_to_mission", false)):
		for node: Node in world.get(&"extension_nodes") as Array[Node]:
			if node is DispatchDirector:
				(node as DispatchDirector).register_open_world_suspect(suspect, StringName(str(config.get("suspect_type", "petty"))), get_district())
	return suspect


func _on_entered(vehicle: Node3D) -> void:
	_set_focus()
	var car: DrivableVehicle = vehicle as DrivableVehicle
	if car == null:
		return
	if not car.horn_used.is_connected(_on_horn):
		car.horn_used.connect(_on_horn)
	if not car.crashed.is_connected(_on_player_crashed):
		car.crashed.connect(_on_player_crashed)
	chase.refresh_lead()


func _on_exited(_vehicle: Node3D) -> void:
	_set_focus()
	chase.refresh_lead()


func _set_focus() -> void:
	RoadDriver.set_focus(get_lead())


func _on_horn(air_horn: bool) -> void:
	var car: DrivableVehicle = get_player_car()
	if not air_horn or car == null:
		return
	for node: Node in get_tree().get_nodes_in_group(TrafficManager.GROUP):
		(node as TrafficManager).notify_air_horn(car.global_position)


## The player hit somebody's car: the owner is not happy (partE "נהג שפגעת בו").
func _on_player_crashed(speed_change: float, other: Node, _local: Vector3) -> void:
	var hit: DrivableVehicle = other as DrivableVehicle
	if hit == null or hit.spec.is_police() or speed_change < 2.5 or hit.has_meta(&"was_hit") or hit == chase.target:
		return
	if StringName(str(hit.get_meta(&"criminal_type", ""))) != &"" or fleet.is_owned(hit):
		return
	hit.set_meta(&"was_hit", true)
	CrimeSystem.apply_trust_event(get_district(), &"civilian_car_hit_chase" if chase.is_active() else &"civilian_car_hit")
	var driver: RoadDriver = RoadDriver.of(hit)
	if driver != null and not hit.is_disabled():
		driver.pull_over().notice_s = 0.2
	RadioSystem.say(DRIVER_SPEAKER, "CAR_HIT_SAY_%d" % randi_range(1, 4), RadioSystem.PRIORITY_CHATTER, {}, RadioSystem.CHANNEL_VOICE)
	AngryDriver.get_out(hit, get_lead())


func _process(_delta: float) -> void:
	if not _warm:
		_warm = VehicleModel.prewarm(PREWARM)
	if world == null:
		return
	var locked: bool = world.get(&"gameplay_input_enabled") == false
	plates.keys_enabled = not locked
	var car: DrivableVehicle = get_player_car()
	if car != null and not locked and Input.is_action_just_pressed(&"mark"):
		mark_ahead()


## T in the car: marks the vehicle in the middle of the view, else the place on the ground there. Returns the mark
## slot (-1 = nothing).
func mark_ahead() -> int:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var car: DrivableVehicle = get_player_car()
	if camera == null or car == null:
		return -1
	var from: Vector3 = camera.global_position
	var direction: Vector3 = -camera.global_basis.z
	var contacts: Array[VehicleRadar.Contact] = VehicleRadar.around(get_tree(), car.global_position, MARK_REACH_M, [car] as Array[Node])
	var contact: VehicleRadar.Contact = VehicleRadar.best_in_cone(contacts, car.global_position, direction, MARK_ANGLE_DEG)
	if contact != null:
		return RadioSystem.place_mark(contact.position, contact.id, &"vehicle")
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + direction * MARK_REACH_M, Constants.PHYSICS_LAYER_WORLD)
	ray.exclude = [car.get_rid()]
	var hit: Dictionary = car.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		var ahead: Vector3 = car.global_position + Vector3(direction.x, 0.0, direction.z).normalized() * MARK_REACH_M * 0.5
		return RadioSystem.place_mark(ahead, &"", &"ground")
	return RadioSystem.place_mark(hit["position"], &"", &"ground")


func _physics_process(_delta: float) -> void:
	# Marks on vehicles follow them.
	for i: int in RadioSystem.MARK_SLOTS:
		var mark: Dictionary = RadioSystem.get_mark(i)
		if mark.is_empty() or StringName(str(mark.get("kind", ""))) != &"vehicle":
			continue
		if Engine.get_physics_frames() % 6 != 0:
			break
		var contact: VehicleRadar.Contact = VehicleRadar.find(get_tree(), StringName(str(mark.get("target_id", ""))))
		if contact != null:
			RadioSystem.update_mark_position(i, contact.position)

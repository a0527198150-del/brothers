class_name OfficerWorld
extends Node
## GameWorld extension that puts the officer force into the world: the unit simulation (UnitSim), the radio wheel for
## units (UnitCommander), city services, drone and helicopter, the units' own reports, the T mark, Rafi and Meir as AI
## partners after mission 0.1, markers of the units on the map, their distance on the wheel, bad reception in tunnels
## and visits in the hospital. Listed in data/world/game_world_extensions.tres after the dispatch director.
## [codeblock]
## var officers: OfficerWorld = OfficerWorld.find(get_tree())
## officers.commander.call_backup(player.global_position)
## officers.squads.create_team(&"A", 2, [entry_a])          # SquadController, missions
## [/codeblock]

signal partners_ready

const GROUP: StringName = &"officer_world"
## Builder of one district's lanes for worlds without street life (gone once the whole city has roads).
const DISTRICT_GRAPH_PATH: String = "res://world/game/district_traffic_graph.gd"
const VEHICLE_WORLD_GROUP: StringName = &"vehicle_world"
const TICK_S: float = 0.4
const FIRST_MISSION: StringName = &"m_0_1"
const MARKER: String = "unit_%s"
const HOSPITAL_PREFIX: String = "loc_hospital"
const HOSPITAL_RANGE_M: float = 22.0
const PARTNER_IDS: Array[StringName] = [PartnerProfile.RAFI, PartnerProfile.MEIR]
const CATCH_UP_M: float = 90.0

var world: Node = null
var force: OfficerForce = null
var bond: PartnerBond = null
var sim: UnitSim = null
var services: ServiceVehicles = null
var air: AirSupport = null
var commander: UnitCommander = null
var reports: UnitReports = null
var marks: MarkTool = null
var squads: SquadController = null
## Raam, talks on the road, words after what happened (PartnerLife).
var life: PartnerLife = null
## Rafi and Meir walk with the player (off while a mission brings its own cast).
var partners_on_duty: bool = true

var _tick_s: float = 0.0
var _known: Dictionary = {}
var _visited_day: int = -1
var _slice_hidden: bool = false


## The extension of the running world, or null.
static func find(tree: SceneTree) -> OfficerWorld:
	return tree.get_first_node_in_group(GROUP) as OfficerWorld if tree != null else null


## Called by GameWorld after it instanced this extension.
func bind_world(game_world: Node) -> void:
	world = game_world
	add_to_group(GROUP)
	force = OfficerForce.shared()
	bond = PartnerBond.shared()
	sim = UnitSim.new()
	sim.name = "UnitSim"
	add_child(sim)
	sim.setup(force, world)
	if world.has_method(&"get_player_position"):
		sim.player_position = Callable(world, &"get_player_position")
	_link_roads()
	services = ServiceVehicles.new()
	services.name = "Services"
	add_child(services)
	services.setup(sim)
	air = AirSupport.new()
	air.name = "AirSupport"
	add_child(air)
	air.setup(sim)
	commander = UnitCommander.new()
	commander.name = "Commander"
	add_child(commander)
	commander.setup(sim, services, air)
	reports = UnitReports.new()
	reports.name = "Reports"
	add_child(reports)
	reports.setup(sim)
	squads = SquadController.new()
	squads.name = "Squads"
	add_child(squads)
	squads.setup(sim)
	commander.squads = squads
	marks = MarkTool.new()
	marks.name = "MarkTool"
	add_child(marks)
	marks.setup(world, sim.traffic)
	life = PartnerLife.new()
	life.name = "PartnerLife"
	add_child(life)
	life.setup(self)
	_link_calls()
	force.units_changed.connect(refresh_units)
	bond.companions_changed.connect(_apply_companions)
	MissionManager.mission_completed.connect(_on_mission_completed)
	MissionManager.mission_started.connect(_on_mission_started)
	CrimeSystem.district_cleaned.connect(func(_district: int) -> void: force.change_all_moods(&"district_cleaned"))
	refresh_units()
	if world.has_signal(&"world_ready"):
		world.connect(&"world_ready", _on_world_ready)


func _exit_tree() -> void:
	if force != null and force.units_changed.is_connected(refresh_units):
		force.units_changed.disconnect(refresh_units)
	if bond != null and bond.companions_changed.is_connected(_apply_companions):
		bond.companions_changed.disconnect(_apply_companions)
	if sim != null:
		sim.hide_all()
	RadioSystem.reception = 1.0
	RadioSystem.aimed_unit = &""
	for id: StringName in _known.keys():
		MapMarkers.remove_marker(StringName(MARKER % id))


func _on_world_ready() -> void:
	_link_roads()
	_link_vehicle_world()
	_update_partners()


## Uses the world's traffic graph; a world without street life gets its own graph from the layout.
func _link_roads() -> void:
	var life: Object = world.get(&"life") as Object
	var lanes: TrafficLaneGraph = _lanes_of(life)
	if lanes != null:
		var lights: Array[TrafficLight] = []
		lights.assign(life.get(&"lights") as Array)
		sim.set_roads(lanes, lights, life.get(&"traffic") as TrafficManager)
		if marks != null:
			marks.traffic = sim.traffic
		return
	var layout: DistrictLayout = world.get(&"layout") as DistrictLayout
	if layout == null or sim.routes.graph != null or not ResourceLoader.exists(DISTRICT_GRAPH_PATH):
		return
	var street: StreetKit.Layout = StreetKit.Layout.new()
	street.half_road = float(layout.streets[0].get("half_road", 7.0)) if not layout.streets.is_empty() else 7.0
	street.sidewalk_width = layout.sidewalk_width
	var built: Object = (load(DISTRICT_GRAPH_PATH) as Script).call(&"build", layout, sim.work.lane_offset(), StreetKit.stop_line_distance(street), 11.0) as Object
	var none: Array[TrafficLight] = []
	sim.set_roads(built.get(&"graph") as TrafficLaneGraph, none, null)


## The lane graph the street traffic drives on: the whole city's (life.graph) or one district's (life.traffic_graph).
static func _lanes_of(life: Object) -> TrafficLaneGraph:
	if life == null:
		return null
	var lanes: TrafficLaneGraph = life.get(&"graph") as TrafficLaneGraph
	if lanes == null and life.get(&"traffic_graph") != null:
		lanes = (life.get(&"traffic_graph") as Object).get(&"graph") as TrafficLaneGraph
	return lanes


## The vehicles area (VehicleWorld, group "vehicle_world") has a chase director with backup cars of its own: orders to
## one unit are carried out by the units here, orders to the dispatcher by the chase director.
func _link_vehicle_world() -> void:
	var vehicles: Node = get_tree().get_first_node_in_group(VEHICLE_WORLD_GROUP) if is_inside_tree() else null
	var chase: Object = vehicles.get(&"chase") as Object if vehicles != null else null
	if chase != null and &"takes_unit_orders" in chase:
		chase.set(&"takes_unit_orders", false)


func _link_calls() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"dispatch_director"):
		link_calls(node)


## Connects the dispatch director (units take its calls).
func link_calls(director: Node) -> void:
	sim.calls = director
	if director.has_method(&"link_officers"):
		director.call(&"link_officers", self)
	if director.has_signal(&"call_closed") and not director.is_connected(&"call_closed", _on_call_closed):
		director.connect(&"call_closed", _on_call_closed)


## The officer's own body rides along in his car (GameWorld leaves it where he got in): suspects, partners and scenes
## that look for the player find him where the car is, so a driver who is followed doesn't "escape".
func _physics_process(_delta: float) -> void:
	if world == null or not world.driving:
		return
	var ride: Node3D = world.get_player_vehicle()
	if ride != null and world.player != null:
		world.player.global_position = ride.global_position


func _process(delta: float) -> void:
	_tick_s -= delta
	if _tick_s > 0.0:
		return
	_tick_s = TICK_S
	_update_units()
	_update_reception()
	_update_hospital()
	_update_partners()


# --- units on radio, map, wheel -------------------------------------------------------------------------------------

## Tells the radio, the cameras and the map about new, changed and closed units.
func refresh_units() -> void:
	var now: Dictionary = {}
	for unit: PoliceUnit in force.units:
		now[unit.id] = true
		if not _known.has(unit.id):
			var crew: Array[Officer] = force.get_crew(unit)
			RadioSystem.register_unit(unit.id, unit.get_sign_key(), unit.get_sign_key(), unit.kind,
					crew[0].get_pitch() if not crew.is_empty() else 1.0, {"n": unit.number})
			if unit.position == Vector3.ZERO:
				unit.position = OfficerForce.get_station_position()
	for id: StringName in _known.keys():
		if not now.has(id):
			RadioSystem.unregister_unit(id)
			RadioSystem.unit_positions.erase(id)
			CameraSystem.unit_positions.erase(id)
			MapMarkers.remove_marker(StringName(MARKER % id))
	_known = now
	_update_units()


func _update_units() -> void:
	if world == null or not is_inside_tree():
		return
	RadioSystem.listener_position = sim.get_player_position()
	for unit: PoliceUnit in force.units:
		var working: bool = force.has_crew(unit)
		RadioSystem.set_unit_status(unit.id, RadioSystem.STATUS_FREE if working and unit.is_free() else RadioSystem.STATUS_BUSY)
		RadioSystem.unit_positions[unit.id] = unit.position
		if working:
			CameraSystem.set_unit_position(unit.id, unit.position)
		else:
			CameraSystem.unit_positions.erase(unit.id)
		var marker: StringName = StringName(MARKER % unit.id)
		if working and unit.state != PoliceUnit.STATE_STATION:
			MapMarkers.add_marker(marker, MapMarkers.KIND_UNIT, unit.position, unit.get_call_sign())
		else:
			MapMarkers.remove_marker(marker)
	for node: Node in get_tree().get_nodes_in_group(Partner.PARTNERS_GROUP):
		var partner: Partner = node as Partner
		if partner != null:
			CameraSystem.set_unit_position(partner.partner_id, partner.global_position)
			RadioSystem.unit_positions[partner.partner_id] = partner.global_position


## Under the river and in the underground the radio crackles, deep down there is no contact at all.
func _update_reception() -> void:
	var y: float = sim.get_player_position().y
	RadioSystem.reception = 1.0 if y > -2.0 else clampf(1.0 + (y + 2.0) * 0.11, 0.12, 1.0)


func _update_hospital() -> void:
	if _visited_day == TimeWeather.day or force.count_status(Officer.STATUS_HOSPITAL) == 0 or not world.has_method(&"get_location_ids"):
		return
	for id: StringName in world.call(&"get_location_ids") as Array[StringName]:
		if not String(id).begins_with(HOSPITAL_PREFIX):
			continue
		if ((world.call(&"get_location", id) as Transform3D).origin).distance_to(sim.get_player_position()) < HOSPITAL_RANGE_M:
			visit_hospital()
			return


## The player stands at the hospital: a word with every officer who lies there (mood +10, once a day).
func visit_hospital() -> int:
	_visited_day = TimeWeather.day
	var count: int = 0
	for officer: Officer in force.officers:
		if officer.status == Officer.STATUS_HOSPITAL and force.visit_hospital(officer):
			count += 1
			RadioSystem.say(RadioSystem.DISPATCH_UNIT if force.get_unit_of(officer) == null else force.get_unit_of(officer).id,
					"OFF_HOSPITAL_VISIT", RadioSystem.PRIORITY_NORMAL, {}, RadioSystem.CHANNEL_VOICE)
	return count


# --- partners ---------------------------------------------------------------------------------------------------------

func get_partner(id: StringName) -> Partner:
	for node: Node in get_tree().get_nodes_in_group(Partner.PARTNERS_GROUP):
		var partner: Partner = node as Partner
		if partner != null and partner.partner_id == id:
			return partner
	return null


## After 0.1 Rafi and Meir are AI partners: they replace the scripted men of that mission. A mission stage that brings its
## own partners sets partners_on_duty = false (or spawns them first: an existing partner is never doubled).
func _update_partners() -> void:
	if not is_inside_tree() or not partners_on_duty or world.get(&"player") == null or world.get(&"world_root") == null:
		return
	if not MissionManager.is_completed(FIRST_MISSION) or MissionManager.active_mission_id == FIRST_MISSION:
		return
	_hide_slice_partners()
	for id: StringName in PARTNER_IDS:
		if get_partner(id) != null:
			continue
		var at: Transform3D = _partner_spot(id)
		var partner: Partner = ActorFactory.spawn_partner(id, world.get(&"world_root") as Node, at.origin, at.basis.get_euler().y)
		var known: Variant = world.get(&"_partners")
		if known is Dictionary:
			(known as Dictionary)[id] = partner
		_apply_companion(partner)
	partners_ready.emit()


func _partner_spot(id: StringName) -> Transform3D:
	var player: Node3D = world.get(&"player") as Node3D
	var ride: Node3D = world.call(&"get_player_vehicle") as Node3D if world.has_method(&"get_player_vehicle") else null
	var base: Transform3D = ride.global_transform if ride != null else player.global_transform
	var side: float = -1.6 if id == PartnerProfile.RAFI else 1.6
	return Transform3D(base.basis, base * Vector3(side, 0.3, 1.9))


func _hide_slice_partners() -> void:
	if _slice_hidden:
		return
	_slice_hidden = true
	var director: Object = world.get(&"director") as Object
	if director == null:
		return
	for field: StringName in PARTNER_IDS:
		_set_slice_partner(director.get(field) as Node3D, false)


func _set_slice_partner(person: Node3D, on: bool) -> void:
	if person == null or not is_instance_valid(person):
		return
	person.visible = on
	person.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if person is CollisionObject3D:
		(person as CollisionObject3D).collision_layer = Constants.PHYSICS_LAYER_CHARACTERS if on else 0
	if not on and person.get(&"following") != null:
		person.set(&"following", false)


func _on_mission_started(mission_id: StringName) -> void:
	if mission_id != FIRST_MISSION or not _slice_hidden:
		return
	_slice_hidden = false
	var director: Object = world.get(&"director") as Object
	for id: StringName in PARTNER_IDS:
		var partner: Partner = get_partner(id)
		if partner != null:
			partner.queue_free()
		if director != null:
			_set_slice_partner(director.get(id) as Node3D, true)


## Who comes with the player (tablet, "my partners"): the others stay at the station.
func _apply_companions() -> void:
	for id: StringName in PARTNER_IDS:
		var partner: Partner = get_partner(id)
		if partner != null:
			_apply_companion(partner)


func _apply_companion(partner: Partner) -> void:
	if bond.comes_along(partner.partner_id):
		if partner.order == Partner.ORDER_RETURN_STATION or partner.order == Partner.ORDER_HOLD:
			var ride: Node3D = world.call(&"get_player_vehicle") as Node3D if world.has_method(&"get_player_vehicle") else null
			if partner.global_position.distance_to(sim.get_player_position()) > CATCH_UP_M:
				partner.global_position = _partner_spot(partner.partner_id).origin
			partner.give_order(Partner.ORDER_FOLLOW)
			if ride != null:
				partner.board_vehicle(ride)
	else:
		if partner.vehicle != null:
			partner.leave_vehicle()
		partner.give_order(Partner.ORDER_RETURN_STATION)


# --- trust and moods from what happens ----------------------------------------------------------------------------------

func _on_call_closed(dispatch_call: Variant) -> void:
	var row: DispatchCall = dispatch_call as DispatchCall
	if row == null:
		return
	if row.outcome == DispatchCall.OUTCOME_RESOLVED or row.outcome == DispatchCall.OUTCOME_ESCAPED:
		reports.night_done += 1
	elif row.outcome == DispatchCall.OUTCOME_EXPIRED:
		reports.night_missed += 1
	if row.unit_id != &"" or row.outcome != DispatchCall.OUTCOME_RESOLVED:
		return
	if row.arrested_count > 0 and row.is_clean():
		bond.add_event(&"partners", &"clean_arrest")
		life.on_good_arrest()
	if row.get_incident_count(&"shot_prevented") > 0 or row.get_incident_count(&"life_saved") > 0:
		bond.add_event(&"partners", &"harm_prevented")
	if row.get_incident_count(&"civilian_hurt") > 0:
		bond.add_event(&"partners", &"civilian_hit")


func _on_mission_completed(_mission_id: StringName, _result: Variant = null) -> void:
	force.change_all_moods(&"mission_success")

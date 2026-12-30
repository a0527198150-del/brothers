class_name UnitSim
extends Node
## Moves every unit of OfficerForce through the city (partD "how they carry out orders"): as data on the road graph far
## from the player, as a real car with real officers (UnitAgent) near him, at most Constants.QUALITY_OFFICER_FULL_SIM_CAP
## officers at once. Runs their tasks (UnitTask: react -> drive -> work -> hold / done); what happens at the place is
## in UnitWork. Made and fed by OfficerWorld.
## [codeblock]
## sim.order(unit, UnitTask.make(UnitTask.ROADBLOCK, junction, true))
## sim.task_done.connect(func(unit, task, ok): ...)
## [/codeblock]

signal unit_arrived(unit: PoliceUnit, task: UnitTask)
signal task_done(unit: PoliceUnit, task: UnitTask, ok: bool)
signal agent_shown(agent: UnitAgent)
signal agent_hidden(unit: PoliceUnit)
signal suspect_caught(unit: PoliceUnit, suspect: Node3D)

const FAR_TICK_S: float = 0.25
const NEAR_THINK_S: float = 0.2
const VISIBILITY_TICK_S: float = 0.5
const FOLLOW_REROUTE_S: float = 4.0
const PARTNERS_ON_STREET: int = 2
const LEAVE_STATION_MIN_M: float = 120.0
const STATION_HIDE_M: float = 110.0
const FOOT_WORK_M: float = Constants.AI_MID_RADIUS_M - 2.0
const POP_IN_M: float = 90.0
const OFF_MAP_M: float = 140.0
## Straight distance to road distance outside the known road graph.
const DETOUR_FACTOR: float = 1.3

var force: OfficerForce = null
var cfg: OfficerConfig = null
var world: Node = null
var world_root: Node3D = null
var routes: RouteProvider = RouteProvider.new()
var traffic: TrafficManager = null
var work: UnitWork = null
## The dispatch director (DispatchDirector, or null without calls).
var calls: Node = null
var agents: Dictionary[StringName, UnitAgent] = {}
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Position of the player (OfficerWorld's callable); INF = nobody (everything stays data).
var player_position: Callable = Callable()
## Tests: no visible agents at all.
var data_only: bool = false

var _far_s: float = 0.0
var _visibility_s: float = 0.0
var _think_s: Dictionary[StringName, float] = {}
var _follow_s: Dictionary[StringName, float] = {}


func setup(officer_force: OfficerForce, game_world: Node = null) -> void:
	force = officer_force
	cfg = force.cfg
	world = game_world
	rng.randomize()
	work = UnitWork.new(self)
	if world != null:
		world_root = world.get(&"world_root") as Node3D
	if not force.units_changed.is_connected(_on_units_changed):
		force.units_changed.connect(_on_units_changed)


func set_roads(graph: TrafficLaneGraph, lights: Array[TrafficLight], traffic_manager: TrafficManager) -> void:
	routes.setup(graph, lights)
	traffic = traffic_manager


func _exit_tree() -> void:
	if force == null:
		return
	if force.units_changed.is_connected(_on_units_changed):
		force.units_changed.disconnect(_on_units_changed)
	for unit: PoliceUnit in force.units:
		unit.route = null


func _on_units_changed() -> void:
	for id: StringName in agents.keys():
		if force.get_unit(id) == null:
			_hide(id)


func get_player_position() -> Vector3:
	return player_position.call() as Vector3 if player_position.is_valid() else Vector3.INF


func get_agent(unit: PoliceUnit) -> UnitAgent:
	return agents.get(unit.id) as UnitAgent


func _physics_process(delta: float) -> void:
	tick(delta)


## Advances every unit by [param delta] seconds.
func tick(delta: float) -> void:
	if force == null:
		return
	_visibility_s -= delta
	if _visibility_s <= 0.0:
		_visibility_s = VISIBILITY_TICK_S
		_update_visibility()
	for id: StringName in agents.keys():
		var unit: PoliceUnit = force.get_unit(id)
		if unit != null:
			_tick_near(unit, agents[id], delta)
	_far_s += delta
	if _far_s >= FAR_TICK_S:
		var far_delta: float = _far_s
		_far_s = 0.0
		for unit: PoliceUnit in force.units.duplicate():
			if not agents.has(unit.id):
				_tick_far(unit, far_delta)


# --- orders ----------------------------------------------------------------------------------------------

## Gives [param unit] a new task (whatever it did stops). It answers and moves after its reaction time.
func order(unit: PoliceUnit, task: UnitTask) -> void:
	var old: UnitTask = unit.task
	if old != null and old != task and not old.is_routine():
		_cancel(unit, old)
	unit.task = task
	unit.route = null
	task.phase = UnitTask.PHASE_REACT
	task.elapsed_s = 0.0
	var instant: bool = task.is_routine() or bool(task.data.get("at_once", false))
	task.wait_s = 0.2 if instant else UnitOutcomes.reaction_time(cfg, force.get_unit_skill(unit, OfficerConfig.DISCIPLINE),
			UnitOutcomes.crew_mood(force.get_crew(unit)))
	unit.resting = task.kind == UnitTask.RETURN_STATION
	var agent: UnitAgent = get_agent(unit)
	if agent != null:
		agent.clear_props()
		agent.vehicle.set_siren(false)
		for man: UnitOfficer in agent.officers:
			man.follows_player = false
	unit.siren = false


func _cancel(unit: PoliceUnit, task: UnitTask) -> void:
	task.phase = UnitTask.PHASE_DONE
	var agent: UnitAgent = get_agent(unit)
	if agent != null:
		agent.clear_props()
	work.on_cancel(unit, task)
	if task.on_done.is_valid():
		task.on_done.call(unit, false)
	task_done.emit(unit, task, false)


## Ends the task of [param unit] and lets it go on with its day.
func finish(unit: PoliceUnit, ok: bool, next: UnitTask = null) -> void:
	var task: UnitTask = unit.task
	unit.task = null
	unit.siren = false
	var agent: UnitAgent = get_agent(unit)
	if agent != null:
		agent.clear_props()
		agent.vehicle.set_siren(false)
	if task != null:
		task.phase = UnitTask.PHASE_DONE
		if task.on_done.is_valid():
			task.on_done.call(unit, ok)
		task_done.emit(unit, task, ok)
	if next != null and unit.task == null:
		order(unit, next)


## Says [param key] on the radio as the unit.
func say(unit: PoliceUnit, key: String, args: Dictionary = {}, priority: int = RadioSystem.PRIORITY_NORMAL) -> void:
	var full: Dictionary = args.duplicate()
	full["unit"] = unit.get_call_sign()
	full["player"] = RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT)
	RadioSystem.say(unit.id, key, priority, full)


# --- routine ---------------------------------------------------------------------------------------------

func _take_routine(unit: PoliceUnit) -> void:
	if not force.has_crew(unit):
		unit.set_state(PoliceUnit.STATE_OUT)
		return
	if unit.resting or unit.home_district == PoliceUnit.NO_DISTRICT:
		if unit.state == PoliceUnit.STATE_STATION:
			return
		order(unit, UnitTask.make(UnitTask.RETURN_STATION, OfficerForce.get_station_position()))
		return
	order(unit, UnitTask.make(UnitTask.PATROL, get_patrol_point(unit)))


## Next point of a patrol in the unit's district: a road point of the district (or of the known road graph near its middle).
func get_patrol_point(unit: PoliceUnit) -> Vector3:
	var rect: Rect2 = CityPlan.DISTRICT_RECTS.get(unit.home_district, Rect2()) as Rect2
	var middle: Vector3 = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	for attempt: int in 12:
		var p: Vector3 = routes.random_point(rng, middle, 0.0, maxf(rect.size.x, rect.size.y) * 0.6)
		if rect.has_point(Vector2(p.x, p.z)):
			return p
	return middle + Vector3(rng.randf_range(-120.0, 120.0), 0.0, rng.randf_range(-120.0, 120.0))


# --- a tick of one unit ------------------------------------------------------------------------------------

func _tick_far(unit: PoliceUnit, delta: float) -> void:
	if unit.stuck_s > 0.0:
		unit.stuck_s = maxf(0.0, unit.stuck_s - delta)
		return
	if unit.kind == OfficerConfig.KIND_AIR or unit.kind == OfficerConfig.KIND_DRONE:
		return
	if unit.task == null:
		_take_routine(unit)
		if unit.task == null:
			return
	var task: UnitTask = unit.task
	task.elapsed_s += delta
	match task.phase:
		UnitTask.PHASE_REACT:
			task.wait_s -= delta
			if task.wait_s <= 0.0:
				_start_drive(unit, task)
		UnitTask.PHASE_DRIVE:
			_drive_far(unit, task, delta)
		UnitTask.PHASE_WORK, UnitTask.PHASE_HOLD:
			work.step_far(unit, task, delta)


func _tick_near(unit: PoliceUnit, agent: UnitAgent, delta: float) -> void:
	unit.position = agent.vehicle.global_position
	unit.heading = agent.vehicle.global_rotation.y
	if unit.stuck_s > 0.0:
		unit.stuck_s = maxf(0.0, unit.stuck_s - delta)
		agent.vehicle.stop()
		return
	if unit.task == null:
		_take_routine(unit)
	var task: UnitTask = unit.task
	if task == null:
		return
	task.elapsed_s += delta
	var think: float = _think_s.get(unit.id, 0.0) + delta
	if think < NEAR_THINK_S:
		_think_s[unit.id] = think
		return
	_think_s[unit.id] = 0.0
	match task.phase:
		UnitTask.PHASE_REACT:
			task.wait_s -= think
			if task.wait_s <= 0.0:
				_start_drive(unit, task)
		UnitTask.PHASE_DRIVE:
			_drive_near(unit, agent, task, think)
		UnitTask.PHASE_WORK, UnitTask.PHASE_HOLD:
			work.step_near(unit, agent, task, think)


## Where the task takes place now (a moving target moves it).
func get_destination(unit: PoliceUnit, task: UnitTask) -> Vector3:
	var target: Node3D = task.get_target()
	if target != null:
		return target.global_position
	match task.kind:
		UnitTask.FOLLOW:
			var p: Vector3 = get_player_position()
			return p if p != Vector3.INF else unit.position
		UnitTask.RETURN_STATION, UnitTask.TRANSPORT:
			if task.kind == UnitTask.TRANSPORT and not bool(task.data.get("loaded", false)):
				return task.position
			return OfficerForce.get_station_position()
		UnitTask.RETURN_PATROL:
			return get_patrol_point(unit)
	return task.position


func _start_drive(unit: PoliceUnit, task: UnitTask) -> void:
	if task.kind == UnitTask.HOLD:
		task.phase = UnitTask.PHASE_HOLD
		unit.set_state(PoliceUnit.STATE_HOLD)
		return
	if unit.state == PoliceUnit.STATE_STATION:
		unit.position = _leave_station_point()
	if work.can_load_from_here(unit, get_agent(unit), task):
		unit.set_state(state_for(task))
		get_agent(unit).vehicle.stop()
		_arrive(unit, task)
		return
	var to: Vector3 = get_destination(unit, task)
	task.phase = UnitTask.PHASE_DRIVE
	unit.siren = task.siren
	if unit.route == null or unit.route.get_end().distance_to(to) > 30.0:
		unit.route = find_route(unit, to)
		unit.route_offset = 0.0
		unit.set_state(state_for(task))
	var agent: UnitAgent = get_agent(unit)
	if agent != null:
		agent.vehicle.stop()


static func state_for(task: UnitTask) -> StringName:
	match task.kind:
		UnitTask.PATROL, UnitTask.RETURN_PATROL:
			return PoliceUnit.STATE_PATROL
		UnitTask.RETURN_STATION:
			return PoliceUnit.STATE_RETURNING
		UnitTask.TRANSPORT:
			return PoliceUnit.STATE_TRANSPORT
		UnitTask.FOLLOW:
			return PoliceUnit.STATE_FOLLOW
	return PoliceUnit.STATE_EN_ROUTE


func find_route(unit: PoliceUnit, to: Vector3) -> UnitRoute:
	return routes.find_route(unit.position, to, Vector3(sin(unit.heading), 0.0, cos(unit.heading)))


## Units leave the station from its street; when the player stands there they come from round the corner instead of
## appearing in front of him.
func _leave_station_point() -> Vector3:
	var station: Vector3 = OfficerForce.get_station_position()
	var player: Vector3 = get_player_position()
	if player != Vector3.INF and player.distance_to(station) < LEAVE_STATION_MIN_M:
		return routes.random_point(rng, player, LEAVE_STATION_MIN_M, LEAVE_STATION_MIN_M * 2.0)
	return routes.snap_to_road(station).origin


## Average speed of the unit now (m/s).
func get_travel_speed(unit: PoliceUnit) -> float:
	var row: Dictionary = cfg.kind_row(unit.kind)
	var factor: float = float(cfg.vehicle_speed.get(unit.vehicle, 1.0)) * float(row.get("speed", 1.0))
	return UnitOutcomes.travel_speed(cfg, force.get_unit_skill(unit, OfficerConfig.DRIVING), unit.siren, factor, TimeWeather.rain_enabled)


## Seconds until [param unit] is at [param to] by road.
func get_eta(unit: PoliceUnit, to: Vector3, siren: bool = true) -> float:
	var was: bool = unit.siren
	unit.siren = siren
	var speed: float = get_travel_speed(unit)
	unit.siren = was
	return find_route(unit, to).length / maxf(speed, 1.0)


func _drive_far(unit: PoliceUnit, task: UnitTask, delta: float) -> void:
	if unit.route == null:
		unit.route = find_route(unit, get_destination(unit, task))
		unit.route_offset = 0.0
	if task.get_target() != null or task.kind == UnitTask.FOLLOW:
		if not _refresh_moving(unit, task, delta):
			return
	var speed: float = get_travel_speed(unit)
	unit.speed = speed
	var before: float = unit.route_offset
	unit.route_offset += speed * delta
	unit.position = unit.route.sample(unit.route_offset)
	var dir: Vector3 = unit.route.direction(unit.route_offset)
	unit.heading = atan2(dir.x, dir.z)
	if _slips(unit, before):
		return
	if unit.route_offset >= unit.route.length - 0.5:
		_arrive(unit, task)


## A moving target: new route from time to time. False when the unit is there already.
func _refresh_moving(unit: PoliceUnit, task: UnitTask, delta: float) -> bool:
	var left: float = _follow_s.get(unit.id, 0.0) - delta
	_follow_s[unit.id] = left
	if left > 0.0:
		return true
	_follow_s[unit.id] = FOLLOW_REROUTE_S
	var to: Vector3 = get_destination(unit, task)
	if unit.route != null and unit.route.get_end().distance_to(to) > 25.0:
		unit.route = find_route(unit, to)
		unit.route_offset = 0.0
	return true


## A weak driver over his limit may slide at a sharp turn (never hurt, the car is stuck for a while).
func _slips(unit: PoliceUnit, before: float) -> bool:
	if not unit.siren:
		return false
	var driving: int = force.get_unit_skill(unit, OfficerConfig.DRIVING)
	var chasing: bool = unit.task != null and unit.task.kind == UnitTask.PURSUE
	for turn: Dictionary in unit.route.turns:
		var at: float = float(turn["offset"])
		if at < before or at >= unit.route_offset or float(turn["radius"]) > 14.0:
			continue
		var chance: float = UnitOutcomes.slip_chance(cfg, UnitOutcomes.over_limit(driving, chasing), driving, TimeWeather.rain_enabled)
		if rng.randf() < chance:
			slip(unit)
			return true
	return false


## The unit slid into a pole: it says so and stands for a while (a tow truck frees it at once).
func slip(unit: PoliceUnit) -> void:
	unit.stuck_s = cfg.crash_delay_s
	unit.damage = mini(unit.damage + 1, 3)
	say(unit, "OFF_SLIPPED", {}, RadioSystem.PRIORITY_URGENT)


func _drive_near(unit: PoliceUnit, agent: UnitAgent, task: UnitTask, delta: float) -> void:
	var car: UnitVehicle = agent.vehicle
	if not agent.crew_in(delta):
		return
	car.set_siren(unit.siren, PoliceCar.SirenTone.YELP if task.kind == UnitTask.PURSUE else PoliceCar.SirenTone.WAIL)
	var speed: float = get_near_speed(unit)
	var target: Node3D = task.get_target()
	if work.drives_itself(unit, agent, task, delta):
		return
	if bool(task.data.get("rolling", false)):
		if car.speed > UnitWork.GET_OUT_MPS:
			return
		task.data.erase("rolling")
		_arrive(unit, task)
		return
	if target != null or task.kind == UnitTask.FOLLOW:
		_refresh_moving(unit, task, delta)
	if car.route != unit.route or not car.driving:
		if unit.route == null or unit.route.length - unit.route_offset < 1.0:
			if car.route == unit.route:
				_arrive(unit, task)
				return
			unit.route = find_route(unit, get_destination(unit, task))
			unit.route_offset = 0.0
			if unit.route.length < 2.0:
				_arrive(unit, task)
				return
		if car.route == unit.route and unit.route != null and car.offset >= unit.route.length - 1.0:
			_arrive(unit, task)
			return
		car.drive(unit.route, speed, unit.route_offset)
		return
	unit.route_offset = car.offset
	unit.speed = car.speed
	car.max_speed = minf(speed, work.get_approach_limit(unit, task, car))
	if work.is_close_enough(unit, task, car):
		car.stop()
		task.data["rolling"] = true


## Top speed of the visible car (the average over ground of get_travel_speed includes lights and turns).
func get_near_speed(unit: PoliceUnit) -> float:
	return get_travel_speed(unit) * (1.12 if unit.siren else 1.08)


func _arrive(unit: PoliceUnit, task: UnitTask) -> void:
	unit.speed = 0.0
	unit.siren = false
	unit.route = null
	unit.route_offset = 0.0
	task.phase = UnitTask.PHASE_WORK
	task.elapsed_s = 0.0
	unit_arrived.emit(unit, task)
	work.begin(unit, get_agent(unit), task)


# --- near / far -------------------------------------------------------------------------------------------

## Officers of agents plus the partners (they count for the cap).
func count_full_sim() -> int:
	var count: int = 0
	for id: StringName in agents.keys():
		count += agents[id].officers.size()
	if is_inside_tree():
		count += get_tree().get_nodes_in_group(Partner.PARTNERS_GROUP).size()
	return count


func get_full_sim_cap() -> int:
	return Constants.QUALITY_OFFICER_FULL_SIM_CAP[clampi(GameState.quality_level, 0, Constants.QUALITY_OFFICER_FULL_SIM_CAP.size() - 1)]


func _update_visibility() -> void:
	var player: Vector3 = get_player_position()
	var near: Array[PoliceUnit] = []
	for unit: PoliceUnit in force.units:
		var distance: float = unit.position.distance_to(player) if player != Vector3.INF else INF
		if agents.has(unit.id):
			var parked: bool = unit.state == PoliceUnit.STATE_STATION or unit.state == PoliceUnit.STATE_OUT
			# Men on foot don't think beyond the AI radius (AILod): their work goes on as data out there.
			var on_foot: bool = distance > FOOT_WORK_M and _works_on_foot(unit)
			if distance > cfg.hide_m or on_foot or data_only or (parked and (distance > STATION_HIDE_M or not is_in_view(unit.position))):
				_hide(unit.id)
			continue
		if not data_only and distance < cfg.show_m and not (distance > FOOT_WORK_M - 15.0 and _works_on_foot(unit)) and can_show(unit) and (distance > POP_IN_M or not is_in_view(unit.position)):
			near.append(unit)
	near.sort_custom(func(a: PoliceUnit, b: PoliceUnit) -> bool:
		return _show_rank(a, player) < _show_rank(b, player))
	for unit: PoliceUnit in near:
		if count_full_sim() + unit.officer_ids.size() > get_full_sim_cap() and not _make_room(unit, player):
			continue
		show_unit(unit)


func _works_on_foot(unit: PoliceUnit) -> bool:
	if unit.task == null or unit.task.phase != UnitTask.PHASE_WORK:
		return false
	var agent: UnitAgent = get_agent(unit)
	return agent == null or (agent.is_crew_out() and not agent.vehicle.driving)


## Whether the active camera looks at [param at] (nothing appears or vanishes in front of the player).
func is_in_view(at: Vector3) -> bool:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return false
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera != null and camera.is_position_in_frustum(at + Vector3.UP)


func _show_rank(unit: PoliceUnit, player: Vector3) -> float:
	return unit.position.distance_to(player) * (0.4 if unit.task != null and not unit.task.is_routine() else 1.0)


## A busy unit pushes a routine patrol that is farther away back into data.
func _make_room(unit: PoliceUnit, player: Vector3) -> bool:
	if unit.task == null or unit.task.is_routine():
		return false
	for id: StringName in agents.keys():
		var other: PoliceUnit = force.get_unit(id)
		if other != null and other.task != null and other.task.is_routine() and other.position.distance_to(player) > 70.0:
			_hide(id)
			return count_full_sim() + unit.officer_ids.size() <= get_full_sim_cap()
	return false


func can_show(unit: PoliceUnit) -> bool:
	return unit.state != PoliceUnit.STATE_STATION and unit.state != PoliceUnit.STATE_OUT and world_root != null \
			and unit.kind not in [OfficerConfig.KIND_AIR, OfficerConfig.KIND_DRONE, OfficerConfig.KIND_SEA] and force.has_crew(unit)


## Builds the real car and crew of [param unit] where it is now.
func show_unit(unit: PoliceUnit) -> UnitAgent:
	if agents.has(unit.id):
		return agents[unit.id]
	var agent: UnitAgent = UnitAgent.new()
	world_root.add_child(agent)
	var on_road: Transform3D = Transform3D(Basis(Vector3.UP, unit.heading), unit.position)
	if unit.route == null:
		on_road = routes.snap_to_road(unit.position)
		if on_road.origin.distance_to(unit.position) > 25.0:
			on_road = Transform3D(Basis(Vector3.UP, unit.heading), unit.position)
	agent.build(unit, self, on_road)
	agents[unit.id] = agent
	agent.officer_down.connect(func(_agent: UnitAgent, who: UnitOfficer) -> void: work.on_officer_down(unit, who))
	if unit.task != null and unit.task.phase in [UnitTask.PHASE_WORK, UnitTask.PHASE_HOLD]:
		work.on_shown(unit, agent, unit.task)
	agent_shown.emit(agent)
	return agent


func _hide(id: StringName) -> void:
	var agent: UnitAgent = agents.get(id) as UnitAgent
	agents.erase(id)
	if agent == null or not is_instance_valid(agent):
		return
	var unit: PoliceUnit = force.get_unit(id)
	if unit != null:
		unit.position = agent.vehicle.global_position
		unit.heading = agent.vehicle.global_rotation.y
		unit.route_offset = agent.vehicle.offset if agent.vehicle.route == unit.route else unit.route_offset
		work.on_hidden(unit, agent)
	agent.queue_free()
	if unit != null:
		agent_hidden.emit(unit)


## Puts every unit back to data (the world is being left).
func hide_all() -> void:
	for id: StringName in agents.keys():
		_hide(id)

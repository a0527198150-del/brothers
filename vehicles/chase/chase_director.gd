class_name ChaseDirector
extends Node
## A car chase from start to end (partA "איך רכבי פושעים מגיבים", partE §6.4): who sees the car, Shalom's calls by
## street name, police units that join, roadblocks and spike strips the player orders, PIT, the loss of sight with
## its search circle, and the end - the people get out and give up or run (from there it is the arrest system).
##   chase.start(vehicle, {"kind": &"stolen_car"})
##   chase.order_roadblock(point); chase.order_spikes(point)
##   signals chase_ended(target, result) with &"stopped", &"escaped" or &"cancelled"

signal chase_started(target: DrivableVehicle)
signal chase_ended(target: DrivableVehicle, result: StringName)
signal sight_changed(seen: bool)
signal search_started(center: Vector3, radius: float)
signal heat_changed(level: int)
signal pit_done(target: DrivableVehicle, by_player: bool)
signal unit_joined(unit: DrivableVehicle)
signal block_ordered(kind: StringName, at: Vector3)
signal block_ready(kind: StringName, unit: DrivableVehicle)
## The people left the car (Suspect nodes, or whatever the spawner makes).
signal suspects_out(people: Array[Node3D], vehicle: DrivableVehicle)

enum State { IDLE, CHASING, SEARCHING }

const GROUP: StringName = &"chase_director"
const STOPPED: StringName = &"stopped"
const ESCAPED: StringName = &"escaped"
const CANCELLED: StringName = &"cancelled"
## He got to his hideout (options.hideout).
const REACHED: StringName = &"reached"
const DISPATCH: StringName = &"dispatch"
const SIGHT_INTERVAL_S: float = 0.25
const EYE_M: float = 1.5
const SPIKES_ITEM: StringName = &"spike_strip"
const MUSIC_SOURCE: StringName = &"car_chase"

var tuning: ChaseTuning = null
## func() -> Node3D: the player's car, or the officer on foot.
var lead_getter: Callable = Callable()
## func(config: Dictionary) -> Node3D: puts a suspect into the world (GameWorld.spawn_suspect).
var suspect_spawner: Callable = Callable()
## func(near: Vector3) -> DrivableVehicle: a free police unit of the station (null = none). Without one, or when it
## gives null, a city patrol car comes.
var unit_provider: Callable = Callable()
## func(unit: DrivableVehicle): the unit is free again.
var unit_release: Callable = Callable()
var district_getter: Callable = Callable()
## Parent of what it puts into the world.
var world_root: Node3D = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var state: State = State.IDLE
var target: DrivableVehicle = null
var flee: FleeBehaviour = null
var options: Dictionary = {}
var time_s: float = 0.0
var distance: float = 0.0
var seen: bool = false
var unseen_s: float = 0.0
var last_seen: Vector3 = Vector3.ZERO
var search_center: Vector3 = Vector3.ZERO
var search_s: float = 0.0
var heat: int = 0
var units: Array[DrivableVehicle] = []
var strips: Array[SpikeStrip] = []
## True when a unit's report counts as eyes on the car (a drone or helicopter sets this too).
var air_support: bool = false
## Orders to one unit (not to the dispatcher) are carried out here too; an officers' system that drives its own
## units sets this to false and calls order_roadblock() / order_spikes() itself.
var takes_unit_orders: bool = true
## Backup joins by itself (missions may switch it off).
var auto_backup: bool = true
var _sight_s: float = 0.0
var _call_s: float = 0.0
var _backup_s: float = 0.0
var _street: StringName = &""
var _city_units: int = 0
var _connected: Array[Array] = []


func _ready() -> void:
	add_to_group(GROUP)
	if tuning == null:
		tuning = ChaseTuning.get_default()
	rng.randomize()
	if not RadioSystem.command_issued.is_connected(_on_command):
		RadioSystem.command_issued.connect(_on_command)


## The chase director of the running world, or null.
static func find(tree: SceneTree) -> ChaseDirector:
	return tree.get_first_node_in_group(GROUP) as ChaseDirector


func is_active() -> bool:
	return state != State.IDLE


## Starts a chase of [param vehicle]. Options (all optional): kind (CriminalCars id: nerves, people, reward),
## rams (bool), hideout (Vector3: where he wants to get), profile (DriverProfile), stress_factor, hesitation,
## pace (0..1 instead of the difficulty's), wrong_turns (chance), area (Rect2: he stays inside), silent (no radio), mission (bool: no open-world rewards),
## suspect (Dictionary: config keys for the people who get out), surrender (0..1), units (bool).
func start(vehicle: DrivableVehicle, chase_options: Dictionary = {}) -> bool:
	if vehicle == null or is_active():
		return false
	target = vehicle
	options = chase_options
	var kind: StringName = StringName(str(options.get("kind", vehicle.get_meta(&"criminal_type", ""))))
	options["kind"] = kind
	if kind != &"":
		vehicle.set_meta(&"criminal_type", kind)
	state = State.CHASING
	time_s = 0.0
	unseen_s = 0.0
	seen = true
	last_seen = target.global_position
	heat = 1
	_street = &""
	_call_s = 0.0
	_backup_s = tuning.backup_after_s
	_city_units = 0
	auto_backup = bool(options.get("units", true))
	var driver: RoadDriver = RoadDriver.of(target)
	var profile: DriverProfile = options.get("profile", null) as DriverProfile
	if driver == null:
		if profile == null:
			profile = DriverProfile.make(CriminalCars.get_type(kind)["driver"] if kind != &"" else DriverProfile.CRIMINAL)
		driver = RoadDriver.hire(target, profile, VehicleModel.Who.CRIMINAL)
	elif profile != null:
		driver.profile = profile
	elif kind != &"":
		driver.profile = DriverProfile.make(CriminalCars.get_type(kind)["driver"])
	flee = driver.flee([])
	flee.stress_factor = float(options.get("stress_factor", CriminalCars.get_type(kind)["stress"] if kind != &"" else 1.0))
	flee.rams = bool(options.get("rams", false))
	flee.hesitation_s = float(options.get("hesitation", rng.randf_range(0.4, 1.1)))
	flee.hideout = options.get("hideout", Vector3.INF)
	flee.area = options.get("area", Rect2())
	flee.wrong_turn_chance = float(options.get("wrong_turns", flee.wrong_turn_chance))
	_listen(flee.turned, _on_turned)
	_listen(flee.saw_roadblock, _on_saw_roadblock)
	_listen(driver.behaviour_done, _on_target_done)
	_listen(target.crashed, _on_target_crashed)
	_listen(target.tire_burst, _on_target_tire)
	_refresh_pursuers()
	RadioSystem.set_context(&"chase")
	AudioDirector.set_music_hint(MUSIC_SOURCE, MusicDirector.INTENSITY_CHASE)
	_say("CHASE_START", {"car": tr(target.spec.name_key), "street": _street_text(target.global_position)}, true)
	MissionManager.report_event(&"chase_started", target.get_vehicle_id())
	chase_started.emit(target)
	heat_changed.emit(heat)
	return true


func _listen(sig: Signal, handler: Callable) -> void:
	sig.connect(handler)
	_connected.append([sig, handler])


## Calls everything off (mission failed, the player gives up).
func cancel() -> void:
	if is_active():
		_finish(CANCELLED)


func get_lead() -> Node3D:
	var lead: Node3D = lead_getter.call() as Node3D if lead_getter.is_valid() else null
	return lead if is_instance_valid(lead) else null


func _physics_process(delta: float) -> void:
	if state == State.IDLE:
		return
	if not is_instance_valid(target):
		_finish(CANCELLED)
		return
	time_s += delta
	_call_s = maxf(_call_s - delta, 0.0)
	_sight_s -= delta
	if _sight_s <= 0.0:
		_update_sight(SIGHT_INTERVAL_S)
		_sight_s = SIGHT_INTERVAL_S
		_update_heat()
	if state == State.CHASING and auto_backup:
		_backup_s -= delta
		if _backup_s <= 0.0:
			_backup_s = tuning.backup_gap_s
			_send_backup()


# ------------------------------------------------------------------------------------------------ sight
func _update_sight(delta: float) -> void:
	var lead: Node3D = get_lead()
	var at: Vector3 = target.global_position
	distance = lead.global_position.distance_to(at) if lead != null else INF
	for unit: DrivableVehicle in units:
		if is_instance_valid(unit) and unit.global_position.distance_to(at) < distance and lead == null:
			distance = unit.global_position.distance_to(at)
	_pace(lead)
	var now: bool = air_support or can_see(at)
	if now:
		last_seen = at
		unseen_s = 0.0
		if not seen or state == State.SEARCHING:
			seen = true
			sight_changed.emit(true)
			if state == State.SEARCHING:
				_resume()
		return
	unseen_s += delta
	if seen and unseen_s > 1.0:
		seen = false
		sight_changed.emit(false)
	if state == State.CHASING:
		if unseen_s >= tuning.lose_after_s and distance > tuning.lose_distance_m:
			_lose()
	else:
		search_s += delta
		if search_s >= tuning.search_time_s and distance > tuning.search_radius_m * 0.5:
			_finish(ESCAPED)


## Keeps the chase a chase: the difficulty sets his pace, and far ahead of the player he lets up a little.
func _pace(lead: Node3D) -> void:
	var level: int = clampi(GameState.difficulty, 0, tuning.pace_by_difficulty.size() - 1)
	var pace: float = float(options.get("pace", tuning.pace_by_difficulty[level]))
	if lead is DrivableVehicle and state == State.CHASING:
		pace *= 1.0 - tuning.let_up_by_difficulty[level] * smoothstep(tuning.let_up_from_m, tuning.let_up_full_m, distance)
	flee.pace = pace


## True when the player or one of the units has the point in view.
func can_see(at: Vector3) -> bool:
	var lead: Node3D = get_lead()
	var reach: float = lerpf(tuning.see_range_m, tuning.see_range_night_m, TimeWeather.night_factor)
	if lead != null and lead.global_position.distance_to(at) <= reach and _clear(lead.global_position, at):
		return true
	for unit: DrivableVehicle in units:
		if is_instance_valid(unit) and unit.global_position.distance_to(at) <= tuning.unit_see_range_m and _clear(unit.global_position, at):
			return true
	return false


func _clear(from: Vector3, to: Vector3) -> bool:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return true
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from + Vector3.UP * EYE_M, to + Vector3.UP * EYE_M,
			Constants.PHYSICS_LAYER_WORLD)
	return target.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _lose() -> void:
	state = State.SEARCHING
	search_center = last_seen
	search_s = 0.0
	flee.calm = true
	AudioDirector.set_music_hint(MUSIC_SOURCE, MusicDirector.INTENSITY_TENSION)
	_say("CHASE_LOST_SIGHT", {"street": _street_text(last_seen)}, true)
	search_started.emit(search_center, tuning.search_radius_m)


func _resume() -> void:
	state = State.CHASING
	flee.calm = false
	AudioDirector.set_music_hint(MUSIC_SOURCE, MusicDirector.INTENSITY_CHASE)
	_say("CHASE_SEEN_AGAIN", {"street": _street_text(target.global_position)}, true)


# ------------------------------------------------------------------------------------------------- radio
func _on_turned(street: StringName, heading: Vector3) -> void:
	var old: StringName = _street
	_street = street
	if old == &"" or old == street or state != State.CHASING or not seen or _call_s > 0.0:
		return
	_call_s = tuning.call_gap_s
	var network: RoadNetwork = RoadNetwork.get_active()
	_say("CHASE_TURN", {"from": network.street_name(old), "to": network.street_name(street), "dir": tr(RoadNetwork.compass_key(heading))})


func _on_saw_roadblock(_at: Vector3) -> void:
	if seen:
		_say("CHASE_SAW_BLOCK", {})


func _say(key: String, args: Dictionary, urgent: bool = false) -> void:
	if bool(options.get("silent", false)):
		return
	RadioSystem.say(DISPATCH, key, RadioSystem.PRIORITY_URGENT if urgent else RadioSystem.PRIORITY_NORMAL, args)


func _street_text(at: Vector3) -> String:
	var network: RoadNetwork = RoadNetwork.get_active()
	if network == null:
		return tr("CHASE_STREET_UNKNOWN")
	var text: String = network.street_name(network.street_at(at))
	return text if not text.is_empty() else tr("CHASE_STREET_UNKNOWN")


func _update_heat() -> void:
	var level: int = clampi(1 + floori(time_s / tuning.heat_step_s), 1, tuning.heat_max)
	if level > heat:
		heat = level
		heat_changed.emit(heat)


# ------------------------------------------------------------------------------------------------- units
## How many police cars may join at the player's rank.
func allowed_units() -> int:
	var count: int = 0
	for i: int in tuning.unit_ranks.size():
		if RankSystem.rank >= tuning.unit_ranks[i]:
			count = tuning.unit_counts[i]
	return count


func _send_backup() -> void:
	units = units.filter(func(u: DrivableVehicle) -> bool: return is_instance_valid(u))
	if units.size() >= mini(allowed_units(), maxi(heat - 1, 1)):
		return
	var unit: DrivableVehicle = add_unit()
	if unit != null:
		_say("CHASE_UNIT_JOINS", {})


## Sends a police car after the target. [param style] = a HuntBehaviour style (&"" = follow, then PIT / box by the
## number of cars).
func add_unit(style: StringName = &"") -> DrivableVehicle:
	if not is_active():
		return null
	var unit: DrivableVehicle = _get_unit(target.global_position)
	if unit == null:
		return null
	units.append(unit)
	var chosen: StringName = style
	if chosen == &"":
		chosen = [&"pit", &"box_front", &"box_side"][(units.size() - 1) % 3]
	RoadDriver.of(unit).hunt(target, chosen)
	_refresh_pursuers()
	unit_joined.emit(unit)
	return unit


func _refresh_pursuers() -> void:
	if flee == null:
		return
	var list: Array[Node3D] = []
	var lead: Node3D = get_lead()
	if lead != null:
		list.append(lead)
	for unit: DrivableVehicle in units:
		if is_instance_valid(unit):
			list.append(unit)
	flee.pursuers = list


## The player got in or out of a car: the fugitive looks at the new one.
func refresh_lead() -> void:
	_refresh_pursuers()


## A police car with an officer at the wheel: the station's own when it has a free one, else a city patrol car that
## comes from the next streets (never appears in the player's view).
func _get_unit(near: Vector3) -> DrivableVehicle:
	var unit: DrivableVehicle = unit_provider.call(near) as DrivableVehicle if unit_provider.is_valid() else null
	if unit == null:
		unit = _spawn_city_unit(near)
	if unit != null and RoadDriver.of(unit) == null:
		RoadDriver.hire(unit, DriverProfile.make_officer(7.0), VehicleModel.Who.POLICE)
	return unit


func _spawn_city_unit(near: Vector3) -> DrivableVehicle:
	var network: RoadNetwork = RoadNetwork.get_active()
	if network == null or world_root == null:
		return null
	var lead: Node3D = get_lead()
	var options_near: Array[RoadNetwork.Lane] = network.lanes_near(near, tuning.unit_spawn_max_m)
	var best: Vector3 = Vector3.INF
	var heading: Vector3 = Vector3.BACK
	var best_score: float = -INF
	for lane: RoadNetwork.Lane in options_near:
		var p: Vector3 = lane.point(lane.length * 0.4)
		var d: float = p.distance_to(near)
		if d < tuning.unit_spawn_min_m or d > tuning.unit_spawn_max_m:
			continue
		var from_player: float = p.distance_to(lead.global_position) if lead != null else 200.0
		if from_player < 90.0 and _clear(lead.global_position, p):
			continue
		var score: float = rng.randf() + (0.6 if lane.direction(0.0).dot((near - p).normalized()) > 0.3 else 0.0)
		if score > best_score:
			best_score = score
			best = p
			heading = lane.direction(0.0)
	if best == Vector3.INF:
		return null
	var unit: DrivableVehicle = DrivableVehicle.create(&"new_cruiser" if RankSystem.rank >= 5 else &"old_cruiser", true)
	_city_units += 1
	unit.name = "CityUnit%d" % (Time.get_ticks_msec() % 100000 + _city_units)
	unit.add_to_group(&"police_vehicle")
	world_root.add_child(unit)
	unit.global_transform = Transform3D(Basis.looking_at(heading, Vector3.UP, true), best)
	unit.set_fleet_number(20 + _city_units)
	unit.set_simulated(false)
	unit.seat_person(null, VehicleModel.Who.POLICE, false, 0)
	unit.set_meta(&"city_unit", true)
	return unit


## The units drive away; the city's own go back to traffic and disappear far off.
func _dismiss_units() -> void:
	for unit: DrivableVehicle in units:
		if not is_instance_valid(unit):
			continue
		unit.set_siren(false)
		if unit_release.is_valid() and not unit.has_meta(&"city_unit"):
			unit_release.call(unit)
			continue
		var driver: RoadDriver = RoadDriver.of(unit)
		if driver != null:
			driver.patrol()
		for node: Node in get_tree().get_nodes_in_group(TrafficManager.GROUP):
			(node as TrafficManager).let_go(unit)
			break
	units.clear()
	for strip: SpikeStrip in strips:
		if is_instance_valid(strip):
			strip.retract()
			get_tree().create_timer(1.0).timeout.connect(strip.queue_free)
	strips.clear()


# ----------------------------------------------------------------------------------- roadblocks and spikes
## "מחסום בצומת": one car stands across the street or junction at [param at]; from rank 4 two cars close it all.
## Works without a chase too (then it waits for one). False when no unit is free.
## [param standing] = it is there already (prepared by a mission).
func order_roadblock(at: Vector3, standing: bool = false) -> bool:
	return _order_block(at, false, standing)


## "פרוס דוקרנים": a unit goes there and throws a spike strip when the car comes (rank 6).
func order_spikes(at: Vector3, standing: bool = false) -> bool:
	return _order_block(at, true, standing)


func _order_block(at: Vector3, with_spikes: bool, standing: bool = false) -> bool:
	var network: RoadNetwork = RoadNetwork.get_active()
	var point: Vector3 = at
	var heading: Vector3 = Vector3.BACK
	if network != null:
		var spot: RoadNetwork.Spot = network.nearest_lane(at, Vector3.ZERO, true)
		if spot == null:
			return false
		heading = spot.direction
		var right: Vector3 = heading.cross(Vector3.UP)
		var middle: Vector3 = spot.position - right * minf(network.half_road * 0.25, 1.75)
		var junction: int = network.nearest_junction(at)
		if junction >= 0 and (network.junctions[junction]["center"] as Vector3).distance_to(at) < 16.0:
			middle = network.junctions[junction]["center"]
		point = middle
	var right_side: Vector3 = heading.cross(Vector3.UP)
	var cars: int = 2 if RankSystem.rank >= tuning.two_car_block_rank and not with_spikes else 1
	var sent: int = 0
	for i: int in cars:
		var unit: DrivableVehicle = _get_unit(point)
		if unit == null:
			break
		units.append(unit)
		var place: Vector3 = point
		if with_spikes:
			place = point - right_side * 3.4
		elif cars == 2:
			place = point + right_side * (2.9 if i == 0 else -2.9) + heading * (0.6 if i == 0 else -0.6)
		var b: BlockBehaviour = RoadDriver.of(unit).block(place, heading)
		b.deadline_s = tuning.block_deadline_s
		b.ready = standing
		RoadDriver.of(unit).behaviour_done.connect(_on_block_done.bind(unit, with_spikes, point + right_side * 1.9, heading), CONNECT_ONE_SHOT)
		sent += 1
	if sent == 0:
		return false
	if flee != null:
		flee.blocks.append(point)
	_refresh_pursuers()
	block_ordered.emit(&"spikes" if with_spikes else &"roadblock", point)
	return true


func _on_block_done(id: StringName, result: StringName, unit: DrivableVehicle, with_spikes: bool, strip_at: Vector3, heading: Vector3) -> void:
	if id != &"block" or result != DriveBehaviour.RESULT_ARRIVED or not is_instance_valid(unit):
		return
	if with_spikes:
		var strip: SpikeStrip = lay_strip(strip_at, heading)
		if is_instance_valid(target):
			strip.wait_for(target)
	if is_active():
		_say("CHASE_SPIKES_READY" if with_spikes else "CHASE_BLOCK_READY", {"street": _street_text(strip_at)})
	block_ready.emit(&"spikes" if with_spikes else &"roadblock", unit)


## Puts a spike strip on the ground across [param heading]; it is removed when the chase ends.
func lay_strip(at: Vector3, heading: Vector3) -> SpikeStrip:
	var strip: SpikeStrip = SpikeStrip.new()
	strip.name = "SpikeStrip"
	world_root.add_child(strip)
	strip.global_transform = Transform3D(Basis.looking_at(heading, Vector3.UP, true), at)
	strip.tire_hit.connect(func(vehicle: DrivableVehicle, _wheel: int) -> void:
		if vehicle == target and strip.hits == 1:
			_say("CHASE_SPIKES_HIT", {}, true))
	strips.append(strip)
	return strip


func _on_command(recipient: StringName, command: StringName, mark_index: int) -> void:
	if command != &"roadblock" and command != &"spikes" and command != &"pursue":
		return
	if recipient != DISPATCH and not takes_unit_orders:
		return
	var mark: Dictionary = RadioSystem.get_mark(mark_index)
	if mark.is_empty():
		return
	var at: Vector3 = mark.get("position", Vector3.ZERO)
	match command:
		&"roadblock":
			order_roadblock(at)
		&"spikes":
			if EconomySystem.owns(SPIKES_ITEM):
				order_spikes(at)
			else:
				_say("CHASE_NO_SPIKES", {})
		&"pursue":
			if is_active() and StringName(str(mark.get("target_id", ""))) == target.get_vehicle_id():
				add_unit()


# --------------------------------------------------------------------------------------- hits on the car
func _on_target_crashed(speed_change: float, other: Node, local: Vector3) -> void:
	var police: DrivableVehicle = other as DrivableVehicle
	if police == null or not police.spec.is_police():
		return
	if units.has(police) and RoadDriver.of(police) != null and RoadDriver.of(police).behaviour is BlockBehaviour:
		if speed_change > tuning.block_crash_min_mps:
			flee.add_stress(1.0)
			_say("CHASE_HIT_BLOCK", {}, true)
		return
	try_pit(police, local)


## The PIT rule: contact at the rear corner, speeds close, not too fast -> the car spins. Above the speed limit it only
## wobbles. Returns true when it worked.
func try_pit(police: DrivableVehicle, local: Vector3) -> bool:
	var length: float = target.spec.length
	if local.z > -length * 0.12 or local.z < -length * 0.62 or absf(local.x) < target.spec.width * 0.22:
		return false
	var v: float = absf(target.get_speed_kmh())
	if v < 15.0 or absf(police.get_speed_kmh() - target.get_speed_kmh()) > tuning.pit_max_difference_kmh:
		return false
	if v > tuning.pit_max_kmh:
		target.angular_velocity *= 0.3
		return false
	target.spin_out(1.0 if local.x > 0.0 else -1.0, tuning.pit_spin_s)
	flee.add_stress(tuning.pit_stress)
	var by_player: bool = police == get_lead()
	if by_player and MissionManager.has_active_mission():
		MissionManager.add_score(tuning.pit_score, "CHASE_SCORE_PIT")
	_say("CHASE_PIT", {}, true)
	pit_done.emit(target, by_player)
	return true


func _on_target_tire(_wheel: int) -> void:
	if target.damage.flat_count() == 1 and strips.is_empty():
		_say("CHASE_TIRE", {})


# ----------------------------------------------------------------------------------------------- the end
func _on_target_done(id: StringName, result: StringName) -> void:
	if id != &"flee" or not is_active():
		return
	if result == DriveBehaviour.RESULT_GAVE_UP:
		_say("CHASE_STOPPED", {"street": _street_text(target.global_position)}, true)
		var vehicle: DrivableVehicle = target
		var opts: Dictionary = options
		var nerve: float = 1.0 - clampf(flee.stress, 0.0, 1.0)
		_finish(STOPPED)
		empty_car(vehicle, opts, nerve)
	elif result == DriveBehaviour.RESULT_ARRIVED:
		# He made it to his gang's place: in a mission that is the mission's business, else they jump out and run.
		var vehicle: DrivableVehicle = target
		var opts: Dictionary = options.duplicate()
		_finish(REACHED)
		if not bool(opts.get("mission", false)):
			opts["surrender"] = 0.0
			empty_car(vehicle, opts, 0.9)


## Everybody leaves [param vehicle]: some raise their hands, some run. Returns the people.
func empty_car(vehicle: DrivableVehicle, opts: Dictionary = {}, nerve: float = 0.4) -> Array[Node3D]:
	var people: Array[Node3D] = []
	if not suspect_spawner.is_valid():
		return people
	var driver: RoadDriver = RoadDriver.of(vehicle)
	if driver != null:
		driver.leave(false)
	vehicle.set_indicator(0)
	# The car of an arrested man goes to the yard at the city's cost.
	vehicle.set_meta(&"evidence", true)
	var kind: StringName = StringName(str(opts.get("kind", "")))
	var type: StringName = CriminalCars.get_type(kind)["suspect"] if kind != &"" else &"petty"
	var surrender: float = float(opts.get("surrender", tuning.surrender_base + (1.0 - nerve) * 0.3))
	var number: int = 0
	for seat: int in vehicle.spec.seat_count():
		if not vehicle.is_seat_taken(seat):
			continue
		number += 1
		var known: Suspect = vehicle.get_person(seat) as Suspect
		if known != null:
			# Somebody we already know drove it (a suspect who ran to his car).
			known.leave_car(vehicle.get_exit_position(seat), rng.randf() < surrender)
			people.append(known)
			continue
		var config: Dictionary = {
			"id": StringName("%s_%d" % [vehicle.get_vehicle_id(), number]), "suspect_type": type,
			"name": "%sMan%d" % [vehicle.name, number], "home_district": _district(), "look_seed": absi(vehicle.plate.hash() + number * 17),
			"report_to_mission": bool(opts.get("mission", false)), "context": &"open_world", "preferred_flight": &"foot",
			"armed": rng.randf() < tuning.armed_chance and kind != &"" and kind != CriminalCars.STOLEN}
		var extra: Dictionary = opts.get("suspect", {})
		for key: Variant in extra.keys():
			config[key] = extra[key]
		if number > 1 and extra.has("id"):
			config["id"] = StringName("%s_%d" % [str(extra["id"]), number])
		config["position"] = vehicle.get_exit_position(seat)
		vehicle.release_person(null, seat)
		var person: Node3D = suspect_spawner.call(config) as Node3D
		if person == null:
			continue
		people.append(person)
		var suspect: Suspect = person as Suspect
		if suspect != null and suspect.arrestable != null:
			suspect.arrestable.force_state(ArrestableComponent.State.SURRENDERED if rng.randf() < surrender else ArrestableComponent.State.FLEEING)
	vehicle.play_door_sound(true)
	suspects_out.emit(people, vehicle)
	return people


func _district() -> int:
	return int(district_getter.call()) if district_getter.is_valid() else 0


func _finish(result: StringName) -> void:
	var vehicle: DrivableVehicle = target if is_instance_valid(target) else null
	state = State.IDLE
	for pair: Array in _connected:
		var sig: Signal = pair[0]
		if is_instance_valid(sig.get_object()) and sig.is_connected(pair[1]):
			sig.disconnect(pair[1])
	_connected.clear()
	_dismiss_units()
	RadioSystem.set_context(&"normal")
	AudioDirector.set_music_hint(MUSIC_SOURCE, &"")
	var kind: StringName = StringName(str(options.get("kind", "")))
	var in_mission: bool = bool(options.get("mission", false))
	if result == ESCAPED:
		_say("CHASE_ESCAPED", {}, true)
		if kind != &"" and not in_mission:
			CrimeSystem.apply_event(_district(), &"criminal_car_escaped")
		if vehicle != null and RoadDriver.of(vehicle) != null:
			RoadDriver.of(vehicle).patrol()
	elif result == STOPPED and kind != &"" and not in_mission:
		CrimeSystem.apply_event(_district(), &"criminal_car_stopped")
	if vehicle != null:
		MissionManager.report_event(StringName("chase_%s" % result), vehicle.get_vehicle_id())
		for node: Node in get_tree().get_nodes_in_group(TrafficManager.GROUP):
			if not in_mission and not vehicle.has_meta(&"keep"):
				(node as TrafficManager).let_go(vehicle)
			break
	target = null
	flee = null
	air_support = false
	chase_ended.emit(vehicle, result)


## How far the fugitive is (the HUD's meter): 0 = next to the player, 1 = lost.
func get_loss_ratio() -> float:
	if state == State.SEARCHING:
		return 1.0
	return clampf(maxf(distance / tuning.lose_distance_m * 0.7, unseen_s / tuning.lose_after_s), 0.0, 1.0)

class_name SquadController
extends Node
## Operations with several teams at once (missions 2.8 warehouses, 3.6 lighthouse, 5.8, 5.9 bunker, 5.10 runway): teams
## A-D of the player's own free units (filled up with units lent by the HQ), sites they are sent to by the radio wheel
## (mark + "search building" / "breach" / "move"), by the tablet map or by the mission, reports from every site, requests
## for help that the player answers, and results by the crew's skills. Near the player the teams are real people.
## [codeblock]
## var squads: SquadController = OfficerWorld.find(get_tree()).squads
## squads.begin(&"m_2_8")
## squads.add_site(&"wh_3", door_3, {"name_key": "M28_WAREHOUSE", "name_args": {"n": 3}})                  # empty
## squads.add_site(&"wh_5", door_5, {"name_key": "M28_WAREHOUSE", "name_args": {"n": 5}, "guards": 4, "armed": true})
## squads.add_site(&"wh_8", door_8, {"name_key": "M28_WAREHOUSE", "name_args": {"n": 8}, "locked": true})  # waits for him
## for letter: StringName in [&"A", &"B", &"C"]: squads.create_team(letter, 4)
## squads.site_resolved.connect(...); squads.help_requested.connect(...)
## squads.send(&"A", &"wh_3")            # or let the player do it: wheel "team A" -> search building at the mark
## squads.end()                          # when the mission is over (also after a failure)
## [/codeblock]

signal team_arrived(letter: StringName, site_id: StringName)
signal team_entered(letter: StringName, site_id: StringName)
signal room_cleared(letter: StringName, site_id: StringName, room: int, rooms: int)
signal contact(letter: StringName, site_id: StringName, guards: int)
## No team is left to send: the player has to come himself (the site is marked on the map).
signal player_needed(letter: StringName, site_id: StringName)
## A team can't break the resistance: answer with reinforce() (the player's Y on the radio sends the nearest team).
signal help_requested(letter: StringName, site_id: StringName)
## result: {state: &"clear"/&"arrested"/&"found", arrested: int, wounded: int, team: StringName, by_player: bool}
signal site_resolved(site_id: StringName, result: Dictionary)
signal all_resolved(results: Dictionary)
signal officer_wounded(letter: StringName, officer: Officer)
signal intercepted(letter: StringName, ok: bool)

const STATE_READY: StringName = &"ready"
const STATE_MOVING: StringName = &"moving"
const STATE_HOLDING: StringName = &"holding"
const STATE_SEARCHING: StringName = &"searching"
const STATE_FIGHTING: StringName = &"fighting"
const STATE_BACK: StringName = &"fell_back"
const SITE_OPEN: StringName = &"open"
const SITE_LOCKED: StringName = &"locked"
const SITE_CLEAR: StringName = &"clear"
const SITE_ARRESTED: StringName = &"arrested"
const SITE_FOUND: StringName = &"found"

const LETTERS: Array[StringName] = [&"A", &"B", &"C", &"D"]
const TEAM_PREFIX: String = "team_"
const TICK_S: float = 0.5
const ROOM_S: float = 9.0
const ROUND_S: float = 4.0
const DEFAULT_ROOMS: int = 3
const SITE_REACH_M: float = 45.0
## Fight: what one fresh guard is worth against one officer of skill 5. [proposal]
const GUARD_POWER: float = 1.0
const ARMED_POWER: float = 1.35
const HELP_RATIO: float = 0.95
const HOLD_WEAR: float = 0.16
const ASK_AGAIN_ROUNDS: int = 6
const HELP_AFTER_ROUNDS: int = 2
## A team that fell back and still has mates with free hands somewhere asks for them again after this time.
const ASK_AGAIN_S: float = 12.0
## Nobody of a team this small goes down any more: they keep their heads low and hold the door.
const LAST_MEN: int = 2
const WIN_PROGRESS: float = 1.0
const PLAYER_HELP_M: float = 26.0
const PLAYER_POWER: float = 2.2
const PARTNER_POWER: float = 1.0
const HELICOPTER_POWER: float = 1.5
const CAR_STEP_M: float = 6.4
const INTERCEPT_S: float = 25.0

## One place of the operation.
class Site:
	var id: StringName = &""
	var position: Vector3 = Vector3.ZERO
	var name_key: String = ""
	var name_args: Dictionary = {}
	var guards: int = 0
	var guards_left: float = 0.0
	var armed: bool = false
	var rooms: int = DEFAULT_ROOMS
	var room: int = 0
	var hidden: StringName = &""
	var state: StringName = SITE_OPEN
	var suspects: Array[Node3D] = []
	var arrested: int = 0
	var wounded: int = 0
	var extra_power: float = 0.0
	var asked_help: bool = false
	var needs_player: bool = false
	var told_locked: bool = false
	var rounds: int = 0

	func is_done() -> bool:
		return state in [SITE_CLEAR, SITE_ARRESTED, SITE_FOUND]


## A team: one or more units under one letter.
class Team:
	var letter: StringName = &"A"
	var units: Array[PoliceUnit] = []
	var state: StringName = STATE_READY
	var site_id: StringName = &""
	## Goes in as soon as it is there (false: waits for "breach" / go()).
	var go_in: bool = true
	var timer_s: float = 0.0
	var wounded: Array[int] = []
	var target: WeakRef = null
	var target_hard: float = 4.0

	func get_radio_id() -> StringName:
		return StringName(TEAM_PREFIX + String(letter).to_lower())


var sim: UnitSim = null
var operation: StringName = &""
var teams: Dictionary[StringName, Team] = {}
var sites: Dictionary[StringName, Site] = {}
## Nobody is wounded in this operation (a mission can switch it off for its story).
var can_be_wounded: bool = true
var _tick: float = 0.0
var _line_nodes: Array[Node3D] = []
var _all_told: bool = false


func setup(unit_sim: UnitSim) -> void:
	sim = unit_sim


func is_active() -> bool:
	return operation != &""


## Starts an operation (ends the last one).
func begin(operation_id: StringName) -> void:
	end()
	operation = operation_id
	can_be_wounded = true
	_all_told = false


## Ends it: own units go back to their patrols, lent units leave, team names disappear from the wheel.
func end() -> void:
	for letter: StringName in teams.keys():
		var team: Team = teams[letter]
		RadioSystem.unregister_unit(team.get_radio_id())
		RadioSystem.unit_positions.erase(team.get_radio_id())
		for unit: PoliceUnit in team.units:
			unit.squad = &""
			if not unit.loaned:
				sim.order(unit, UnitTask.make(UnitTask.RETURN_PATROL))
	teams.clear()
	sites.clear()
	clear_line()
	operation = &""
	if sim != null and sim.force != null:
		sim.force.return_loaned()


# --- teams ---------------------------------------------------------------------------------------------------------

## Makes team [param letter] of about [param size] officers: own free units first (nearest to [param near]), the rest is
## lent by the HQ. [param kinds]: which units (default patrol and special). The team waits at [param at] when given.
func create_team(letter: StringName, size: int = 4, kinds: Array[StringName] = [], at: Vector3 = Vector3.INF, level: int = 6) -> Team:
	var team: Team = Team.new()
	team.letter = letter
	var wanted: Array[StringName] = kinds.duplicate()
	if wanted.is_empty():
		wanted = [OfficerConfig.KIND_SPECIAL, OfficerConfig.KIND_PATROL]
	var count: int = 0
	var near: Vector3 = at if at != Vector3.INF else sim.get_player_position()
	for unit: PoliceUnit in sim.force.get_free_units(near, wanted):
		if count >= size:
			break
		team.units.append(unit)
		count += sim.force.get_crew(unit).size()
	while count < size:
		var part: int = mini(size - count, 4 if wanted[0] == OfficerConfig.KIND_SPECIAL and count == 0 and size >= 4 else 2)
		var lent: PoliceUnit = sim.force.add_loaned_unit(OfficerConfig.KIND_SPECIAL if part > 2 else wanted[wanted.size() - 1], part, level)
		# Lent men come by car from round the corner, not out of the station's front steps.
		lent.position = at if at != Vector3.INF else sim.get_start_point()
		team.units.append(lent)
		count += part
	teams[letter] = team
	for unit: PoliceUnit in team.units:
		unit.squad = StringName(TEAM_PREFIX + String(letter).to_lower())
		if at != Vector3.INF:
			unit.position = sim.routes.snap_to_road(at).origin if unit.loaned else unit.position
			_order_units(team, at, true)
	RadioSystem.register_unit(team.get_radio_id(), "OFF_TEAM_SIGN", "OFF_TEAM_SIGN", OfficerConfig.KIND_SPECIAL,
			sim.force.get_crew(team.units[0])[0].get_pitch() if not sim.force.get_crew(team.units[0]).is_empty() else 1.0,
			{"n": tr("OFF_TEAM_%s" % String(letter))})
	RadioSystem.unit_positions[team.get_radio_id()] = team.units[0].position
	return team


func get_team(letter: StringName) -> Team:
	return teams.get(letter) as Team


## Team of a radio id ("team_a"), or null.
func get_team_by_radio(radio_id: StringName) -> Team:
	for letter: StringName in teams.keys():
		if teams[letter].get_radio_id() == radio_id:
			return teams[letter]
	return null


func get_team_position(team: Team) -> Vector3:
	return team.units[0].position if not team.units.is_empty() else Vector3.ZERO


## Fit officers of a team.
func get_men(team: Team) -> Array[Officer]:
	var out: Array[Officer] = []
	for unit: PoliceUnit in team.units:
		for officer: Officer in sim.force.get_crew(unit):
			if not team.wounded.has(officer.id):
				out.append(officer)
	return out


# --- sites ----------------------------------------------------------------------------------------------------------------

## Adds a place. Options: name_key, name_args, guards (0 = empty), armed, rooms, hidden (&"" or what is found there),
## locked (the team waits for the player), suspects (Array[Node3D] of real Suspects: then the team arrests these).
func add_site(id: StringName, at: Vector3, options: Dictionary = {}) -> Site:
	var site: Site = Site.new()
	site.id = id
	site.position = at
	site.name_key = str(options.get("name_key", ""))
	site.name_args = options.get("name_args", {}) as Dictionary
	site.guards = int(options.get("guards", 0))
	site.armed = bool(options.get("armed", false))
	site.rooms = int(options.get("rooms", DEFAULT_ROOMS))
	site.hidden = StringName(str(options.get("hidden", "")))
	site.state = SITE_LOCKED if bool(options.get("locked", false)) else SITE_OPEN
	for item: Variant in options.get("suspects", []) as Array:
		site.suspects.append(item as Node3D)
	if not site.suspects.is_empty():
		site.guards = site.suspects.size()
	site.guards_left = float(site.guards)
	sites[id] = site
	return site


func get_site(id: StringName) -> Site:
	return sites.get(id) as Site


func get_site_name(site: Site) -> String:
	if site.name_key.is_empty():
		return PlaceNames.describe(sim.world.get(&"layout") as DistrictLayout if sim.world != null else null, site.position)
	return tr(site.name_key).format(site.name_args)


## Site nearest to [param at] within SITE_REACH_M, or null.
func find_site(at: Vector3) -> Site:
	var best: Site = null
	var best_distance: float = SITE_REACH_M
	for id: StringName in sites.keys():
		var distance: float = Vector2(sites[id].position.x - at.x, sites[id].position.z - at.z).length()
		if distance < best_distance:
			best_distance = distance
			best = sites[id]
	return best


## A locked site is open now (the player opened its door): a team that waits there goes in.
func unlock(site_id: StringName) -> void:
	var site: Site = get_site(site_id)
	if site != null and site.state == SITE_LOCKED:
		site.state = SITE_OPEN


## The player (or the mission) settled a site himself.
func resolve_by_player(site_id: StringName, state: StringName = SITE_CLEAR, arrested: int = 0) -> void:
	var site: Site = get_site(site_id)
	if site == null or site.is_done():
		return
	site.arrested = arrested
	_resolve(null, site, state, true)


# --- orders -----------------------------------------------------------------------------------------------------------------

## Sends a team to a site; with [param go_in] it searches it at once, else it waits at the door for go().
func send(letter: StringName, site_id: StringName, go_in: bool = true) -> bool:
	var team: Team = get_team(letter)
	var site: Site = get_site(site_id)
	if team == null or site == null or get_men(team).is_empty():
		return false
	team.site_id = site_id
	team.go_in = go_in
	team.state = STATE_MOVING
	team.timer_s = 0.0
	team.target = null
	_order_units(team, site.position)
	_say(team, "OFF_SQ_MOVING", {"site": get_site_name(site)})
	return true


## "Go": a team that waits at the door of its site enters.
func go(letter: StringName) -> void:
	var team: Team = get_team(letter)
	if team != null:
		team.go_in = true


func go_all() -> void:
	for letter: StringName in teams.keys():
		go(letter)


## The wheel or the map spoke to a team: a mark near a site means that site; elsewhere the team just goes there.
func command(team: Team, command_id: StringName, at: Vector3) -> bool:
	match command_id:
		&"well_done":
			for unit: PoliceUnit in team.units:
				sim.force.praise(unit)
			_say(team, "OFF_THANKS")
			return true
		&"hold", &"wait_signal":
			team.go_in = false
			if team.state == STATE_MOVING:
				_order_units(team, get_team_position(team))
				team.state = STATE_HOLDING
			_say(team, "OFF_ACK_HOLD")
			return true
		&"follow_me", &"cover_me":
			at = sim.get_player_position()
	var site: Site = find_site(at)
	if site != null and not site.is_done():
		if team.site_id == site.id and team.state == STATE_HOLDING:
			go(team.letter)
			return true
		return send(team.letter, site.id, command_id in [&"search_building", &"breach_door", &"arrest_marked", &"move_to", &"flank"])
	team.site_id = &""
	team.state = STATE_MOVING
	_order_units(team, at)
	_say(team, "OFF_ACK_ETA", {"time": OfficerWords.minutes(sim.get_eta(team.units[0], at))})
	return true


## Sends help into a fight: another team's letter, &"partners" or &"helicopter".
func reinforce(site_id: StringName, who: StringName) -> bool:
	var site: Site = get_site(site_id)
	if site == null or site.is_done():
		return false
	if who == &"helicopter":
		site.extra_power += HELICOPTER_POWER
		var office: OfficerWorld = OfficerWorld.find(get_tree())
		if office != null:
			office.air.send_helicopter(site.position, true)
		return true
	if who == &"partners":
		for node: Node in get_tree().get_nodes_in_group(Partner.PARTNERS_GROUP):
			(node as Partner).give_order(Partner.ORDER_GUARD, site.position)
			site.extra_power += PARTNER_POWER
		return true
	return send(who, site_id)


## A team goes after a moving [param target] (boats in 3.6, cars); [param hard] 0..10. Answer: intercepted.
func intercept(letter: StringName, target: Node3D, hard: float = 4.0) -> bool:
	var team: Team = get_team(letter)
	if team == null or target == null:
		return false
	team.target = weakref(target)
	team.target_hard = hard
	team.site_id = &""
	team.state = STATE_MOVING
	team.timer_s = 0.0
	_order_units(team, target.global_position)
	_say(team, "OFF_ACK_ETA", {"time": OfficerWords.minutes(sim.get_eta(team.units[0], target.global_position))})
	return true


func _order_units(team: Team, at: Vector3, silent: bool = true) -> void:
	for i: int in team.units.size():
		var unit: PoliceUnit = team.units[i]
		var task: UnitTask = UnitTask.make(UnitTask.SQUAD, at + Vector3(4.0 * float(i % 2), 0.0, 5.0 * float(i / 2)), true)
		task.data["silent"] = silent
		task.data["team"] = team.letter
		sim.order(unit, task)


# --- everybody (5.8, 5.10) ------------------------------------------------------------------------------------------------------

## Officers who come when the player calls (5.8): the mood decides, sergeants and up always come.
func get_loyal_officers(min_mood: int = 45) -> Array[Officer]:
	var out: Array[Officer] = []
	for officer: Officer in sim.force.officers:
		if officer.is_available() and (officer.mood >= min_mood or officer.rank >= 5):
			out.append(officer)
	return out


## Every working unit drives to [param at] (a convoy, the town hall steps). Returns how many come.
func gather(at: Vector3, siren: bool = false) -> int:
	var count: int = 0
	for unit: PoliceUnit in sim.force.units:
		if not sim.force.has_crew(unit) or unit.kind in [OfficerConfig.KIND_AIR, OfficerConfig.KIND_SEA, OfficerConfig.KIND_DRONE]:
			continue
		var task: UnitTask = UnitTask.make(UnitTask.MOVE_TO, at + Vector3(7.0 * float(count % 4), 0.0, 9.0 * float(count / 4)), siren)
		task.data["silent"] = count > 0
		sim.order(unit, task)
		count += 1
	return count


## A closed line of patrol cars with blue lights and an officer behind each (5.10, across the runway), from [param from]
## to [param to]; [param facing]: where they look. Real cars, solid; removed by clear_line() / end().
func form_line(from: Vector3, to: Vector3, facing: Vector3, count: int = -1) -> Array[Node3D]:
	clear_line()
	var along: Vector3 = to - from
	along.y = 0.0
	var length: float = along.length()
	var number: int = count if count > 0 else maxi(roundi(length / CAR_STEP_M), 1)
	var dir: Vector3 = along.normalized()
	var kinds: Array[StringName] = [UnitVehicleModel.CRUISER, UnitVehicleModel.CRUISER, UnitVehicleModel.JEEP, UnitVehicleModel.CRUISER, UnitVehicleModel.VAN]
	var crew: Array[Officer] = get_loyal_officers(0)
	for i: int in number:
		var at: Vector3 = from + dir * (length * (float(i) + 0.5) / float(number))
		var car: UnitVehicle = UnitVehicle.create(UnitVehicleModel.ARMORED if i == number / 2 else kinds[i % kinds.size()])
		sim.world_root.add_child(car)
		car.place(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), at))
		car.set_scene_lights(true)
		_line_nodes.append(car)
		if _line_nodes.size() + number > sim.get_full_sim_cap() * 3:
			continue
		var look_rng: RandomNumberGenerator = RandomNumberGenerator.new()
		look_rng.seed = i + 7
		var man: SceneActor = SceneActor.create(crew[i].make_look() if i < crew.size() else HumanLook.police_officer(look_rng),
				at - facing.normalized() * 2.2, atan2(-facing.x, -facing.z))
		sim.world_root.add_child(man)
		_line_nodes.append(man)
	if not teams.is_empty():
		_say(teams.values()[0] as Team, "OFF_SQ_LINE")
	else:
		RadioSystem.say(&"meir", "OFF_SQ_LINE")
	return _line_nodes


func clear_line() -> void:
	for node: Node3D in _line_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_line_nodes.clear()


# --- running ----------------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if operation == &"":
		return
	_tick += delta
	if _tick < TICK_S:
		return
	var step: float = _tick
	_tick = 0.0
	for letter: StringName in teams.keys():
		_tick_team(teams[letter], step)
	if not _all_told and not sites.is_empty():
		for id: StringName in sites.keys():
			if not sites[id].is_done():
				return
		_all_told = true
		var results: Dictionary = {}
		for id: StringName in sites.keys():
			results[id] = sites[id].state
		if not teams.is_empty():
			_say(teams.values()[0] as Team, "OFF_SQ_ALL_CLEAR")
		all_resolved.emit(results)


func _is_there(team: Team) -> bool:
	for unit: PoliceUnit in team.units:
		if unit.task == null or unit.task.kind != UnitTask.SQUAD or unit.task.phase != UnitTask.PHASE_HOLD:
			return false
	return true


func _tick_team(team: Team, delta: float) -> void:
	RadioSystem.unit_positions[team.get_radio_id()] = get_team_position(team)
	if get_men(team).is_empty():
		return
	team.timer_s += delta
	if team.target != null:
		_tick_intercept(team)
		return
	var site: Site = get_site(team.site_id)
	match team.state:
		STATE_MOVING:
			if not _is_there(team):
				return
			team.state = STATE_HOLDING
			team.timer_s = 0.0
			if site != null:
				team_arrived.emit(team.letter, site.id)
				if site.is_done():
					team.state = STATE_READY
					return
				if not team.go_in:
					_say(team, "OFF_SQ_IN_PLACE", {"site": get_site_name(site)})
			else:
				_say(team, "OFF_SQ_READY")
		STATE_HOLDING, STATE_BACK:
			if site == null or site.is_done() or not team.go_in:
				return
			if site.state == SITE_LOCKED:
				if not site.told_locked:
					site.told_locked = true
					_say(team, "OFF_SQ_LOCKED", {"site": get_site_name(site)})
				return
			if team.state == STATE_BACK and site.extra_power <= 0.0 and _teams_at(site).size() < 2 and not _player_helps(site):
				if team.timer_s > ASK_AGAIN_S and not RadioSystem.has_active_request() and _nearest_free_team(site, team) != null:
					team.timer_s = 0.0
					_ask_help(team, site)
				return
			team.state = STATE_FIGHTING if site.room > 0 and site.guards_left > 0.0 else STATE_SEARCHING
			team.timer_s = 0.0
			_say(team, "OFF_SQ_ENTERING", {"site": get_site_name(site)})
			team_entered.emit(team.letter, site.id)
			_show_entering(team, site)
		STATE_SEARCHING:
			_tick_search(team, site)
		STATE_FIGHTING:
			_tick_fight(team, site)


func _tick_search(team: Team, site: Site) -> void:
	if site == null or site.is_done():
		team.state = STATE_READY
		return
	if site.guards_left > 0.0 and site.room >= maxi(site.rooms - 2, 0):
		team.state = STATE_FIGHTING
		team.timer_s = 0.0
		site.rounds = 0
		contact.emit(team.letter, site.id, ceili(site.guards_left))
		_say(team, "OFF_SQ_CONTACT", {"site": get_site_name(site), "n": ceili(site.guards_left)}, RadioSystem.PRIORITY_URGENT)
		return
	var skill: int = _best_skill(team, OfficerConfig.INVESTIGATION)
	if team.timer_s < ROOM_S * (1.25 - 0.05 * float(skill)):
		return
	team.timer_s = 0.0
	site.room += 1
	room_cleared.emit(team.letter, site.id, site.room, site.rooms)
	if site.room < site.rooms:
		_say(team, "OFF_SQ_ROOM", {"site": get_site_name(site)}, RadioSystem.PRIORITY_CHATTER)
		return
	_resolve(team, site, SITE_FOUND if site.hidden != &"" else SITE_CLEAR)


## A round of the fight: with real suspects near the player their state decides, else the strength of both sides.
func _tick_fight(team: Team, site: Site) -> void:
	if site == null or site.is_done():
		team.state = STATE_READY
		return
	if not site.suspects.is_empty():
		_tick_real_fight(team, site)
		return
	if team.timer_s < ROUND_S:
		return
	team.timer_s = 0.0
	site.rounds += 1
	var ours: float = get_power(site)
	var theirs: float = site.guards_left * (ARMED_POWER if site.armed else GUARD_POWER)
	if ours / maxf(theirs, 0.1) >= HELP_RATIO:
		site.guards_left -= clampf(ours / maxf(theirs, 0.1), 0.4, 2.0) * WIN_PROGRESS * sim.rng.randf_range(0.6, 1.2)
	else:
		# Outnumbered: they hold them inside and wear them down slowly.
		site.guards_left -= HOLD_WEAR * sim.rng.randf_range(0.5, 1.5)
		if not site.asked_help and site.rounds >= HELP_AFTER_ROUNDS:
			_ask_help(team, site)
		elif site.asked_help and site.rounds % ASK_AGAIN_ROUNDS == 0 and _nearest_free_team(site, team) != null and not RadioSystem.has_active_request():
			_ask_help(team, site)
	_maybe_wound(team, site, theirs / maxf(ours, 0.1))
	if site.guards_left <= 0.0:
		site.arrested = site.guards
		site.guards_left = 0.0
		_resolve(team, site, SITE_ARRESTED if site.hidden == &"" else SITE_FOUND)
	elif site.asked_help and site.rounds > 9 and ours / maxf(theirs, 0.1) < HELP_RATIO:
		team.state = STATE_BACK
		site.rounds = 0
		_say(team, "OFF_SQ_FELL_BACK", {"site": get_site_name(site)}, RadioSystem.PRIORITY_URGENT)
		if not site.needs_player and _nearest_free_team(site, team) == null:
			# Nobody is left to send: the commander himself, and he sees where.
			site.needs_player = true
			_say(team, "OFF_SQ_NEED_YOU", {"site": get_site_name(site)}, RadioSystem.PRIORITY_URGENT)
			RadioSystem.place_mark(site.position, &"", &"building")
			player_needed.emit(team.letter, site.id)


func _tick_real_fight(team: Team, site: Site) -> void:
	var open: int = 0
	var caught: int = 0
	var alive: Array[Node3D] = []
	for node: Node3D in site.suspects:
		if not is_instance_valid(node):
			caught += 1
			continue
		alive.append(node)
		var suspect: Suspect = node as Suspect
		if suspect != null and suspect.is_at_large():
			open += 1
		else:
			caught += 1
	site.guards_left = float(open)
	if open == 0:
		site.arrested = caught
		_resolve(team, site, SITE_ARRESTED if site.hidden == &"" else SITE_FOUND)
		return
	var any_agent: bool = false
	for unit: PoliceUnit in team.units:
		var agent: UnitAgent = sim.get_agent(unit)
		if agent != null:
			any_agent = true
			agent.arrest(alive)
	if not any_agent and team.timer_s > ROUND_S * 3.0:
		# Nobody near enough to see it: the skills decide, one man after the other.
		team.timer_s = 0.0
		for node: Node3D in alive:
			var man: Suspect = node as Suspect
			if man != null and man.is_at_large():
				man.arrestable.force_state(ArrestableComponent.State.CUFFED)
				break


## Strength of everybody of ours at [param site] (1 = one officer of skill 5).
func get_power(site: Site) -> float:
	var power: float = site.extra_power
	for team: Team in _teams_at(site):
		for officer: Officer in get_men(team):
			power += 0.4 + 0.12 * float(officer.get_skill(OfficerConfig.SHOOTING) + officer.get_skill(OfficerConfig.FITNESS)) * 0.5
	if _player_helps(site):
		power += PLAYER_POWER
	return power


func _teams_at(site: Site) -> Array[Team]:
	var out: Array[Team] = []
	for letter: StringName in teams.keys():
		var team: Team = teams[letter]
		if team.site_id == site.id and team.state not in [STATE_MOVING]:
			out.append(team)
	return out


func _player_helps(site: Site) -> bool:
	var player: Vector3 = sim.get_player_position()
	return player != Vector3.INF and player.distance_to(site.position) < PLAYER_HELP_M


func _ask_help(team: Team, site: Site) -> void:
	site.asked_help = true
	help_requested.emit(team.letter, site.id)
	RadioSystem.open_request(team.get_radio_id(), "OFF_SQ_HELP", {"player": RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT),
			"unit": RadioSystem.get_call_sign(team.get_radio_id()), "site": get_site_name(site)}, 15.0, func(_id: int, result: StringName) -> void:
		if result != RadioSystem.RESULT_ACCEPTED:
			_say(team, "OFF_SQ_HELP_WAIT")
			return
		var helper: Team = _nearest_free_team(site, team)
		if helper != null:
			send(helper.letter, site.id)
		else:
			reinforce(site.id, &"partners"), false)


## A team that has nothing to do (or waits), nearest to the site.
func _nearest_free_team(site: Site, not_this: Team) -> Team:
	var best: Team = null
	var best_distance: float = INF
	for letter: StringName in teams.keys():
		var team: Team = teams[letter]
		if team == not_this or team.state not in [STATE_READY, STATE_HOLDING] or get_men(team).is_empty():
			continue
		var distance: float = get_team_position(team).distance_to(site.position)
		if distance < best_distance:
			best_distance = distance
			best = team
	return best


## An outnumbered team may lose a man for some days (never worse than the hospital). Not in the training missions.
func _maybe_wound(team: Team, site: Site, danger: float) -> void:
	if not can_be_wounded or get_men(team).size() <= LAST_MEN:
		return
	for officer: Officer in get_men(team):
		var chance: float = UnitOutcomes.wound_chance(clampf(danger * (0.35 if site.armed else 0.2), 0.0, 1.0), officer.get_skill(OfficerConfig.FITNESS),
				officer.get_skill(OfficerConfig.DISCIPLINE)) * 0.35
		if sim.rng.randf() >= chance:
			continue
		team.wounded.append(officer.id)
		site.wounded += 1
		_say(team, "OFF_SQ_WOUNDED", {"officer": officer.get_last_name()}, RadioSystem.PRIORITY_URGENT)
		if officer.id > 0:
			sim.force.wound_officer(officer, UnitOutcomes.wound_level(sim.cfg, sim.rng.randf()))
		officer_wounded.emit(team.letter, officer)
		return


func _resolve(team: Team, site: Site, state: StringName, by_player: bool = false) -> void:
	site.state = state
	site.guards_left = 0.0
	var key: String = "OFF_SQ_CLEAR"
	if state == SITE_FOUND:
		key = "OFF_SQ_FOUND"
	elif state == SITE_ARRESTED:
		key = "OFF_SQ_ARRESTED"
	if team != null:
		_say(team, key, {"site": get_site_name(site), "n": site.arrested})
	for other: Team in _teams_at(site):
		other.state = STATE_READY
		other.timer_s = 0.0
		for unit: PoliceUnit in other.units:
			if site.arrested > 0 and other == team:
				sim.force.record_arrest(unit, site.arrested, site.wounded == 0, get_site_name(site))
			var agent: UnitAgent = sim.get_agent(unit)
			if agent != null:
				for man: UnitOfficer in agent.officers:
					man.visible = true
				agent.stand_round(site.position, false)
	site_resolved.emit(site.id, {"state": state, "arrested": site.arrested, "wounded": site.wounded,
			"team": team.letter if team != null else &"", "by_player": by_player})


func _tick_intercept(team: Team) -> void:
	var target: Node3D = team.target.get_ref() as Node3D
	if target == null or not is_instance_valid(target):
		team.target = null
		team.state = STATE_READY
		intercepted.emit(team.letter, false)
		return
	var near: float = get_team_position(team).distance_to(target.global_position)
	if near > 60.0 and team.timer_s < INTERCEPT_S * 6.0:
		if team.timer_s > 6.0 and _is_there(team):
			_order_units(team, target.global_position)
		return
	var chance: float = sim.work.get_chance(team.units[0], OfficerConfig.DRIVING, team.target_hard)
	var ok: bool = sim.rng.randf() < chance
	team.target = null
	team.state = STATE_READY
	_say(team, "OFF_SQ_INTERCEPTED" if ok else "OFF_SQ_ESCAPED", {}, RadioSystem.PRIORITY_URGENT)
	intercepted.emit(team.letter, ok)


func _best_skill(team: Team, skill: StringName) -> int:
	var best: int = 1
	for officer: Officer in get_men(team):
		best = maxi(best, officer.get_skill(skill))
	return best


## Near the player the men run to the door and go in (they come out when the site is settled).
func _show_entering(team: Team, site: Site) -> void:
	for unit: PoliceUnit in team.units:
		var agent: UnitAgent = sim.get_agent(unit)
		if agent == null:
			continue
		agent.crew_out()
		var men: Array[UnitOfficer] = agent.get_fit()
		for i: int in men.size():
			men[i].work_at(site.position + Vector3(0.8 * float(i % 2) - 0.4, 0.0, 0.8 * float(i / 2)), ROOM_S * float(site.rooms), HumanModel.Pose.STAND_WORK)


func _say(team: Team, key: String, args: Dictionary = {}, priority: int = RadioSystem.PRIORITY_NORMAL) -> void:
	var full: Dictionary = args.duplicate()
	full["unit"] = RadioSystem.get_call_sign(team.get_radio_id())
	full["player"] = RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT)
	RadioSystem.say(team.get_radio_id(), key, priority, full)

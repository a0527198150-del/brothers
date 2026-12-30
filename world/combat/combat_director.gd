class_name CombatDirector
extends Node
## GameWorld extension (data/world/game_world_extensions.tres): brings fighting and gear into the playable world.
## bind_world(world) makes the HUD, the gear wheel, the locker / boot screen and the hospital, puts no-shooting zones
## on the places of children, sends ambulances along the street lanes, gives and takes points and trust for what
## happens (partE §8.1), tells the radio, the music and the autosave that there is a fight, lets the lab work, and
## links the partners' "breach the door" with the real locks. Missions reach everything through CombatBus,
## CombatState and player.loadout; see docs/handoff/combat.md.

const LAB_CHECK_S: float = 5.0
const HINT_S: float = 1.5
const MAX_CASE_TRACES: int = 5
const BOOT_OFFSET: Vector3 = Vector3(0.0, 0.9, -2.75)
const COURT_ZONE: Vector3 = Vector3(24.0, 9.0, 34.0)
const CLUB_ZONE: Vector3 = Vector3(26.0, 9.0, 26.0)
const FIRST_MISSION: StringName = &"m_0_1"
const HELPER_REACH_M: float = 2.6
const HELPER_WORK_S: float = 2.0
## A partner this close puts his ammunition box down when the officer's spare rounds run out in a fight.
const AMMO_PARTNER_M: float = 14.0
const AMMO_CHECK_S: float = 1.0
const UNITS_AFFAIR_M: float = 90.0
const ROAD_GROUPS: Array[StringName] = [&"suspects", &"partners", &"ambulances", &"medics"]
## Points of partE §8.1 for missions (calls and patrol are paid by DispatchRewards / RankSystem).
const POINTS_ARREST_UNHURT: int = 60
const POINTS_NON_LETHAL: int = 40
const POINTS_BY_SHOUT: int = 80
const POINTS_SHOT_PREVENTED: int = 100
const POINTS_LIFE_SAVED: int = 150
const POINTS_UNJUSTIFIED: int = -100
const POINTS_CIVILIAN: int = -150

var world: Node = null
var player: PlayerController = null
var hud: CombatHud = null
var wheel: GearWheel = null
var armory: ArmoryScreen = null
var hospital: HospitalFlow = null
var ambulances: Array[Ambulance] = []
## What was given for the last events (tests): [id, points].
var score_log: Array[Array] = []

var _lab_s: float = LAB_CHECK_S
var _hint_s: float = 0.0
var _radio_context_before: StringName = &"normal"
var _was_combat: bool = false
var _last_unjustified_s: float = -100.0
var _case_traces: int = 0
var _case_count: int = 0
var _helper_s: float = 0.0
var _boots: Dictionary = {}
var _boot_s: float = 0.0
var _ammo_s: float = AMMO_CHECK_S
var _ammo_box_given: bool = false
var _quiet: bool = false
var _in_mission: bool = false
var _people_on_road: Callable = Callable()


## Called by GameWorld once the world stands.
func bind_world(game_world: Node) -> void:
	world = game_world
	player = game_world.get("player") as PlayerController
	CombatState.reset()
	CombatGroup.reset_all()
	if player == null:
		return
	var hud_parent: Node = game_world.get("hud_root") as Node
	if hud_parent == null:
		hud_parent = self
	hud = CombatHud.new()
	hud_parent.add_child(hud)
	hud.setup(player, world)
	wheel = GearWheel.new()
	hud_parent.add_child(wheel)
	wheel.setup(player)
	wheel.opened.connect(_set_prompts_visible.bind(false))
	wheel.closed.connect(func(_id: StringName) -> void: _set_prompts_visible(not _quiet))
	armory = ArmoryScreen.new()
	hud_parent.add_child(armory)
	armory.setup(player, world)
	hospital = HospitalFlow.new()
	hud_parent.add_child(hospital)
	hospital.setup(player, world)
	_connect_bus()
	_link_locker()
	_make_zones()
	_add_boots()
	_link_traffic()
	if MissionManager.is_completed(FIRST_MISSION):
		player.loadout.refresh()


func _exit_tree() -> void:
	SaveSystem.unblock_autosave(&"shooting")
	AudioDirector.set_music_hint(&"combat", &"")
	var bus: CombatBus = CombatBus.get_bus()
	for connection: Dictionary in _bus_links():
		var bus_signal: Signal = connection["signal"] as Signal
		if bus_signal.is_connected(connection["to"] as Callable):
			bus_signal.disconnect(connection["to"] as Callable)
	if bus != null:
		CombatState.reset()


func _bus_links() -> Array[Dictionary]:
	var bus: CombatBus = CombatBus.get_bus()
	return [
		{"signal": bus.shot_fired, "to": _on_shot_fired}, {"signal": bus.shot_prevented, "to": _on_shot_prevented},
		{"signal": bus.civilian_hit, "to": _on_civilian_hit}, {"signal": bus.suspect_neutralized, "to": _on_neutralized},
		{"signal": bus.suspect_arrested, "to": _on_arrested}, {"signal": bus.life_saved, "to": _on_life_saved},
		{"signal": bus.suspect_not_survived, "to": _on_not_survived}, {"signal": bus.ambulance_called, "to": _on_ambulance_called},
		{"signal": bus.combat_started, "to": _on_combat_started}, {"signal": bus.combat_ended, "to": _on_combat_ended},
		{"signal": bus.lab_result_ready, "to": _on_lab_result},
	]


func _connect_bus() -> void:
	for connection: Dictionary in _bus_links():
		(connection["signal"] as Signal).connect(connection["to"] as Callable)
	RadioSystem.command_issued.connect(_on_command)
	SaveSystem.saved.connect(_on_saved)
	EconomySystem.purchase_made.connect(func(_id: StringName, _cost: int) -> void: player.loadout.refresh())
	MissionManager.mission_completed.connect(_on_mission_completed)
	if player.get_tree() != null:
		player.get_tree().node_added.connect(_on_node_added)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	CombatState.update()
	_lab_s -= delta
	if _lab_s <= 0.0:
		_lab_s = LAB_CHECK_S
		for entry: Dictionary in EvidenceLog.update_lab():
			CombatBus.get_bus().lab_result_ready.emit(StringName(str(entry["id"])), StringName(str(entry["kind"])))
		if is_in_station():
			EvidenceLog.secure_all()
	_hint_s -= delta
	if _hint_s <= 0.0:
		_hint_s = HINT_S
		if CombatState.combat_active:
			AudioDirector.set_music_hint(&"combat", &"chase")
		elif _was_combat:
			AudioDirector.set_music_hint(&"combat", &"")
		_was_combat = CombatState.combat_active
	_boot_s -= delta
	if _boot_s <= 0.0:
		_boot_s = 0.5
		_refresh_boots()
		_watch_abandoned_mission()
		_link_traffic()
	_ammo_s -= delta
	if _ammo_s <= 0.0:
		_ammo_s = AMMO_CHECK_S
		_offer_ammo_box()
	var in_view: bool = player.gear.view_mode != PlayerGear.View.NONE
	if in_view != _quiet:
		_set_quiet(in_view)
	_help_with_station_people(delta)


# A mission that was given up (or ended) takes back what it lent and what it forbade.
func _watch_abandoned_mission() -> void:
	var running: bool = MissionManager.active_mission_id != &""
	if _in_mission and not running:
		player.loadout.clear_temporary()
		player.loadout.set_weapons_allowed(true)
		player.loadout.set_undercover(false)
	_in_mission = running


# Nothing of the everyday HUD over the picture of the binoculars and the camera.
func _set_quiet(on: bool) -> void:
	_quiet = on
	var everyday: CanvasLayer = world.get("hud") as CanvasLayer
	if everyday != null:
		everyday.visible = not on
	for node: Node in world.get("extension_nodes") as Array[Node]:
		if node is CityMap and (node as CityMap).minimap != null:
			(node as CityMap).minimap.modulate.a = 0.0 if on else 1.0
	_set_prompts_visible(not on)


# partE §1.3: a partner brings an ammunition box. Once in a fight, when the last magazine is in the pistol.
func _offer_ammo_box() -> void:
	if _ammo_box_given or not CombatState.combat_active or player.health.is_wounded:
		return
	var item: GearItemData = player.loadout.get_current_item()
	if item == null or item.kind != GearItemData.KIND_FIREARM or player.loadout.get_reserve(item.item_id) > 0:
		return
	for node: Node in get_tree().get_nodes_in_group(Partner.PARTNERS_GROUP):
		var partner: Partner = node as Partner
		if partner == null or not partner.combat.is_armed() or partner.health.is_wounded \
				or partner.global_position.distance_to(player.global_position) > AMMO_PARTNER_M:
			continue
		_ammo_box_given = true
		AmmoBox.place(world.get("world_root") as Node, _floor_under(partner.global_position - partner.global_basis.z * 0.7), AmmoBox.HELPINGS,
				partner.global_rotation.y)
		partner.report("COMBAT_PARTNER_AMMO")
		return


func _set_prompts_visible(on: bool) -> void:
	var prompts: CanvasItem = world.get("prompts") as CanvasItem
	if prompts != null:
		prompts.visible = on


func is_in_station() -> bool:
	return world != null and world.has_method(&"is_player_in_station") and bool(world.call(&"is_player_in_station"))


# --- places -------------------------------------------------------------------------------------------------------------

## No shooting where children are (partE §1.7): the basketball court and the youth club, always.
func _make_zones() -> void:
	var root: Node = world.get("world_root") as Node
	for entry: Array in [[&"loc_court", COURT_ZONE], [&"loc_club", CLUB_ZONE]]:
		if world.has_method(&"has_location") and bool(world.call(&"has_location", entry[0])):
			var at: Vector3 = (world.call(&"get_location", entry[0]) as Transform3D).origin
			NoShootZone.make(root, at + Vector3.UP * 2.0, entry[1] as Vector3)


# Cars stop for the ambulance, its medics and whoever stands or sits in the road after a fight. The
# life of the district sets its own provider whenever its crowd moves to another crossing, so this is looked at again.
func _link_traffic() -> void:
	var life: DistrictLife = world.get("life") as DistrictLife
	if life == null or life.traffic == null or life.traffic.obstacle_provider == get_road_obstacles:
		return
	_people_on_road = life.traffic.obstacle_provider
	life.traffic.obstacle_provider = get_road_obstacles


## People crossing (as before) and the things of a fight, for TrafficManager.obstacle_provider.
func get_road_obstacles() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if _people_on_road.is_valid():
		out = _people_on_road.call() as PackedVector3Array
	for group: StringName in ROAD_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			var thing: Node3D = node as Node3D
			if thing != null and thing.visible and thing.process_mode != Node.PROCESS_MODE_DISABLED:
				out.append(thing.global_position)
	return out


func _link_locker() -> void:
	var station: Node = world.get("station") as Node
	if station == null:
		return
	var locker: Interactable = station.get("weapons_locker") as Interactable
	if locker == null:
		return
	locker.interaction_completed.connect(_on_locker_used)
	if MissionManager.is_completed(FIRST_MISSION):
		locker.enabled = true
		locker.prompt_key = "COMBAT_PROMPT_LOCKER"


# In mission 0.1 the locker belongs to the story (its director shows the broken lock); afterwards it opens.
func _on_locker_used(_actor: Node) -> void:
	if MissionManager.is_completed(FIRST_MISSION):
		armory.open_locker()


func _on_mission_completed(mission_id: StringName) -> void:
	if mission_id == FIRST_MISSION:
		var station: Node = world.get("station") as Node
		var locker: Interactable = station.get("weapons_locker") as Interactable if station != null else null
		if locker != null:
			locker.enabled = true
			locker.prompt_key = "COMBAT_PROMPT_LOCKER"
	EvidenceLog.secure_all()


# The boot of every police car: E behind it.
func _add_boots() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"police_vehicle"):
		_add_boot(node as Node3D)


func _add_boot(car: Node3D) -> void:
	if car == null or _boots.has(car.get_instance_id()):
		return
	var boot: Interactable = Interactable.new()
	boot.name = "GearBoot"
	boot.kind = Interactable.KIND_USE
	boot.prompt_key = "COMBAT_PROMPT_BOOT"
	boot.range_m = 1.5
	boot.position = BOOT_OFFSET
	boot.target = car
	boot.enabled = false
	car.add_child(boot)
	boot.interaction_completed.connect(func(_actor: Node) -> void: armory.open_boot(car))
	_boots[car.get_instance_id()] = boot


# The boot opens once he is an officer with gear (after 0.1), standing still, nobody driving.
func _refresh_boots() -> void:
	var allowed: bool = MissionManager.is_completed(FIRST_MISSION) and not bool(world.get("driving"))
	for key: Variant in _boots.keys():
		if not is_instance_valid(_boots[key]):
			_boots.erase(key)
			continue
		var boot: Interactable = _boots[key] as Interactable
		if not is_instance_valid(boot.target):
			boot.enabled = false
			continue
		var car: Node3D = boot.target as Node3D
		var speed: float = (car as RigidBody3D).linear_velocity.length() if car is RigidBody3D else 0.0
		boot.enabled = allowed and speed < 0.5


func _on_node_added(node: Node) -> void:
	if node.is_in_group(&"police_vehicle"):
		_add_boot.call_deferred(node as Node3D)
	elif node is Partner:
		var partner: Partner = node as Partner
		if not partner.door_opened.is_connected(_on_partner_door):
			partner.door_opened.connect(_on_partner_door)


# "Breach the door" / "pick the lock" of a partner opens the real lock beside him.
func _on_partner_door(partner: Partner, at: Vector3, breached: bool) -> void:
	var door: LockableDoor = LockableDoor.find_near(get_tree(), at, LockableDoor.PARTNER_REACH_M)
	if door != null:
		door.unlock(LockableDoor.HOW_PARTNER if breached else LockableDoor.HOW_PICKED, partner)


# --- points, trust, reports ------------------------------------------------------------------------------------------------

func _dispatch() -> DispatchDirector:
	if world == null or world.get("extension_nodes") == null:
		return null
	for node: Node in world.get("extension_nodes") as Array[Node]:
		if node is DispatchDirector:
			return node as DispatchDirector
	return null


## Gives (or takes) for [param id]: mission points while a mission runs, the call's report while a call runs, else XP
## on patrol (RankSystem.add_bonus_xp).
func give(id: StringName, mission_points: int, incident: StringName, patrol_bonus: StringName) -> void:
	score_log.append([id, mission_points])
	if MissionManager.has_active_mission():
		if mission_points != 0:
			MissionManager.add_score(mission_points, "COMBAT_SCORE_%s" % String(id).to_upper())
		return
	var dispatch: DispatchDirector = _dispatch()
	if dispatch != null and dispatch.active_call != null:
		if incident != &"":
			dispatch.report_incident(incident)
		return
	if patrol_bonus != &"":
		RankSystem.add_bonus_xp(patrol_bonus)


func _district() -> int:
	var index: int = -1
	var dispatch: DispatchDirector = _dispatch()
	if dispatch != null:
		index = dispatch.get_player_district()
	return maxi(index, 0)


func _on_shot_fired(shooter: Node3D, in_danger: bool, _from: Vector3, _to: Vector3, lethal: bool) -> void:
	if lethal and _case_traces < MAX_CASE_TRACES and shooter is Suspect:
		_case_traces += 1
		_case_count += 1
		EvidenceTrace.place(world.get("world_root") as Node, StringName("case_%d_%d" % [TimeWeather.day, _case_count]), EvidenceTrace.SHELL_CASE,
				_floor_under(shooter.global_position + Vector3(randf_range(-0.7, 0.7), 0.0, randf_range(-0.7, 0.7))))
	if shooter != player:
		return
	var dispatch: DispatchDirector = _dispatch()
	if dispatch != null and dispatch.active_call != null:
		dispatch.report_incident(&"shot_fired")
	if in_danger or not lethal:
		return
	# One burst is one mistake.
	var now: float = CombatState.now()
	var again: bool = now - _last_unjustified_s < CombatTuning.get_default().unjustified_group_s
	_last_unjustified_s = now
	if again:
		return
	give(&"unjustified_shot", POINTS_UNJUSTIFIED, &"unjustified_shot", &"unjustified_shot")
	if MissionManager.has_active_mission():
		MissionManager.mark_not_clean("COMBAT_REASON_UNJUSTIFIED")
	CrimeSystem.apply_trust_event(_district(), &"unjustified_shot")
	hud.show_note("COMBAT_NOTE_UNJUSTIFIED")


## True when what happened to [param suspect] is not the player's doing: units solve that call, or he is far away.
func _is_units_affair(suspect: Node3D) -> bool:
	if suspect == null or not is_instance_valid(suspect):
		return false
	if suspect.global_position.distance_to(player.global_position) > UNITS_AFFAIR_M:
		return true
	var dispatch: DispatchDirector = _dispatch()
	return dispatch != null and suspect is Suspect and dispatch.unit_jobs.has(int((suspect as Suspect).config.get("call_id", -1)))


func _on_shot_prevented(suspect: Node3D) -> void:
	if _is_units_affair(suspect):
		return
	# The dispatch director counts armed men who give up in a call by itself.
	give(&"shot_prevented", POINTS_SHOT_PREVENTED, &"", &"shot_prevented")
	CrimeSystem.apply_trust_event(_district(), &"harm_prevented")
	hud.show_note("COMBAT_NOTE_SHOT_PREVENTED")


func _on_civilian_hit(_victim: Node3D) -> void:
	give(&"civilian_hit", POINTS_CIVILIAN, &"civilian_hurt", &"civilian_hurt")
	if MissionManager.has_active_mission():
		MissionManager.mark_not_clean("COMBAT_REASON_CIVILIAN")


func _on_neutralized(suspect: Node3D, cause: StringName, non_lethal: bool) -> void:
	if non_lethal and cause != &"tackle" and _counts_for_mission(suspect):
		give(&"non_lethal", POINTS_NON_LETHAL, &"", &"")


func _on_arrested(node: Node3D) -> void:
	var suspect: Suspect = node as Suspect
	if suspect == null or not MissionManager.has_active_mission() or not _counts_for_mission(suspect):
		return
	if suspect.health.health >= suspect.health.max_health:
		give(&"arrest_unhurt", POINTS_ARREST_UNHURT, &"", &"")
	if suspect.choice == Suspect.CHOICE_SURRENDER:
		give(&"by_shout", POINTS_BY_SHOUT, &"", &"")


static func _counts_for_mission(node: Node3D) -> bool:
	var suspect: Suspect = node as Suspect
	return suspect != null and bool(suspect.config.get("report_to_mission", true))


func _on_life_saved(_suspect: Node3D) -> void:
	give(&"life_saved", POINTS_LIFE_SAVED, &"life_saved", &"life_saved")
	CrimeSystem.apply_trust_event(_district(), &"harm_prevented")
	RadioSystem.say(&"dispatch", "COMBAT_RADIO_SAVED", RadioSystem.PRIORITY_NORMAL)


# The one line the plan allows, on the radio, nothing on the screen.
func _on_not_survived(node: Node3D) -> void:
	give(&"not_survived", 0, &"suspect_not_survived", &"")
	RadioSystem.say(&"dispatch", "COMBAT_RADIO_NOT_SURVIVED", RadioSystem.PRIORITY_NORMAL, {"place": _place_name(node.global_position)})
	GameState.set_flag(&"lives_not_saved", int(GameState.get_flag(&"lives_not_saved", 0)) + 1)


## Name of the street at [param at] for the radio ("the suspect from Street 9 ...").
func _place_name(at: Vector3) -> String:
	var layout: DistrictLayout = world.get("layout") as DistrictLayout
	var best: String = ""
	var best_distance: float = 45.0
	if layout != null:
		for street: Dictionary in layout.streets:
			var rect: Rect2 = layout.street_rect(street)
			var flat: Vector2 = Vector2(at.x, at.z)
			var distance: float = flat.distance_to(flat.clamp(rect.position, rect.end))
			if distance < best_distance and not str(street.get("name_key", "")).is_empty():
				best_distance = distance
				best = tr(str(street["name_key"]))
	return best if not best.is_empty() else tr("COMBAT_PLACE_DISTRICT")


func _on_lab_result(_trace_id: StringName, _kind: StringName) -> void:
	RadioSystem.say(&"dispatch", "COMBAT_RADIO_LAB", RadioSystem.PRIORITY_NORMAL)


# "Evidence that was not saved" (partE §2.4) is what was found since the last save or visit to the station.
func _on_saved(_slot: int) -> void:
	EvidenceLog.secure_all()


# --- fights --------------------------------------------------------------------------------------------------------------

func _on_combat_started(_center: Vector3) -> void:
	SaveSystem.block_autosave(&"shooting")
	if RadioSystem.context != &"combat":
		_radio_context_before = RadioSystem.context
		RadioSystem.set_context(&"combat")
	_hint_s = 0.0
	_case_traces = 0
	_ammo_box_given = false


func _on_combat_ended(_center: Vector3) -> void:
	SaveSystem.unblock_autosave(&"shooting")
	if RadioSystem.context == &"combat":
		RadioSystem.set_context(_radio_context_before)
	_hint_s = 0.0
	# partE §2.2: the wounded are fetched by an ambulance when it is over.
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect != null and suspect.health.is_wounded and suspect.combat.severe == null and not suspect.arrestable.is_arrested() \
				and suspect.global_position.distance_to(player.global_position) < 120.0 and not suspect.is_in_group(PartnerCombat.WAITING_GROUP):
			suspect.add_to_group(PartnerCombat.WAITING_GROUP)
			CombatBus.get_bus().ambulance_called.emit(suspect.global_position)


func _on_ambulance_called(at: Vector3) -> void:
	var lanes: TrafficLaneGraph = null
	var life: DistrictLife = world.get("life") as DistrictLife
	if life != null:
		lanes = life.graph
	var ambulance: Ambulance = Ambulance.send(world.get("world_root") as Node, at, lanes)
	if not ambulances.has(ambulance):
		ambulances = ambulances.filter(func(other: Variant) -> bool: return is_instance_valid(other))
		ambulances.append(ambulance)
		RadioSystem.say(&"dispatch", "COMBAT_RADIO_AMBULANCE", RadioSystem.PRIORITY_URGENT)


## Wheel commands that touch the fight: "don't shoot" gives the other side a chance to give up; "ambulance" for the
## wounded who lie near.
func _on_command(_recipient: StringName, command_id: StringName, _mark: int) -> void:
	if command_id == &"hold_fire":
		for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
			var suspect: Suspect = node as Suspect
			if suspect != null and suspect.global_position.distance_to(player.global_position) < 60.0:
				suspect.combat.on_hold_fire()
	elif command_id == &"call_ambulance":
		for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
			var suspect: Suspect = node as Suspect
			if suspect != null and suspect.health.is_wounded and suspect.combat.severe == null and suspect.visible \
					and suspect.global_position.distance_to(player.global_position) < 60.0:
				suspect.add_to_group(PartnerCombat.WAITING_GROUP)
				CombatBus.get_bus().ambulance_called.emit(suspect.global_position)
				return


# Rafi of the first missions (SlicePartner, no AI) helps the officer up too: he follows on foot, kneels, two seconds.
func _help_with_station_people(delta: float) -> void:
	if not player.gear.injury.is_down():
		_helper_s = 0.0
		return
	for node: Node in get_tree().get_nodes_in_group(LineOfFire.STATION_GROUP):
		var person: SlicePartner = node as SlicePartner
		if person == null or not person.following or not person.visible:
			continue
		if person.global_position.distance_to(player.global_position) > HELPER_REACH_M:
			continue
		person.model.set_pose(HumanModel.Pose.KNEEL_WORK)
		_helper_s += delta
		if _helper_s >= HELPER_WORK_S:
			person.model.set_pose(HumanModel.Pose.LOCOMOTION)
			player.revive()
		return


func _floor_under(at: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN * 3.0, Constants.PHYSICS_LAYER_WORLD))
	return hit["position"] as Vector3 if not hit.is_empty() else at

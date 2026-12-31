class_name MissionStage
extends Node3D
## GameWorld extension that puts missions on stage (docs/build/MISSIONS.md). When MissionManager starts a mission it
## loads the MissionScript, registers its places, brings the cast on stage step by step, turns what happens (talks,
## uses, arrests, marks, photos, areas) into mission events, shows markers, GPS and meters, plays cut-scenes and small
## games, follows suspects who get out of sight, counts the score lines of partE 8.1, handles the wounded player, keeps
## the world part of every checkpoint and cleans everything up at the end. It also holds the helpers of the world
## that work without a mission: WorldPeople (Rafi, Meir, Buddy, Shalom), MissionOffers and PlayerTools (T mark,
## B binoculars, Z evidence camera).

## A step is on stage: cast placed, targets open (the bot and tests wait for it).
signal step_staged(step_id: StringName)
## Everything of a mission is gone.
signal cleaned()

const GROUP: StringName = &"mission_stage"
const SPAWN_LIFT_M: float = 0.12
const ESCAPE_NEVER_M: float = 100000.0
const PLACE_LOCATION_PREFIX: String = "stage_"
const LIT_NEAR_LAMP_M: float = 6.0
const SIGHT_MASK: int = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
const MARKED_FLAG: StringName = &"stage_marked"
const CAR_LIFT_M: float = 0.55
const PARTNER_NOISE_M: float = 16.0
const RESTORE_LIFT_M: float = 0.25
const PARTNER_SPREAD_M: float = 1.3
const HOME_WALK_M: float = 45.0
const ALARM_EVENT: StringName = &"detected"
const LEFTOVER_M: float = 45.0
const LEFTOVER_S: float = 90.0
const OPEN_WORLD_FLAG: StringName = &"unlock_open_world"
const STATE_GONE: StringName = &"gone"
const WITH_ME_M: float = 18.0
const ESCORT_NEAR_M: float = 9.0
const PLAIN_SHIRT: Color = Color(0.86, 0.85, 0.8)
const PLAIN_PANTS: Color = Color(0.21, 0.27, 0.38)
const PLAIN_JACKET: Color = Color(0.33, 0.27, 0.2)

## The game world (GameWorld).
var world: GameWorld = null
## The running mission's script and data (null when none).
var story: MissionScript = null
var data: MissionData = null
var people: WorldPeople = null
var offers: MissionOffers = null
var shortcuts: StageShortcuts = null
var ways: StageWays = null
var landmarks: StageLandmarks = null
var combat: StageCombat = null
var tools: PlayerTools = null
var vehicles: StageVehicles = null
var scoring: StageScoring = null
var chase: ChaseTracker = null
var scenes: ScenePlayer = null
var hud: StageHud = null

## Cast entries of the mission by id.
var entries: Dictionary[StringName, CastEntry] = {}
## Cast that is settled for good: id -> &"arrested", &"neutralized", &"collected", &"used", &"escaped", &"safe",
## &"gone". Saved in checkpoints; settled cast is not brought back.
var resolved: Dictionary[StringName, StringName] = {}
## Ids the player marked with T or found; saved in the game (guards stay marked in the next mission).
var marked: Dictionary[StringName, bool] = {}

var _order: Array[StringName] = []
var _actors: Dictionary[StringName, Node3D] = {}
var _behaviours: Dictionary[StringName, StageBehaviour] = {}
## Calm walks of suspects (send), beside their own behaviour.
var _walks: Dictionary[StringName, WalkBehaviour] = {}
## The player wears plain clothes (plain_clothes).
var _in_plain_clothes: bool = false
var _borrowed: Dictionary[StringName, bool] = {}
var _place_ids: Array[StringName] = []
var _timers: Array[Dictionary] = []
var _meters: Array[StageBehaviour] = []
var _restored: bool = false
var _input_locks: Dictionary[StringName, bool] = {}
var _alarm_ids: Dictionary[StringName, bool] = {}
var _minigame: Minigame = null
var _minigame_step: StringName = &""
var _down_left_s: float = -1.0
var _is_ending: bool = false
var _is_success: bool = false
var _root: Node3D = null
var _step_started_s: float = 0.0
var _talking_to: StringName = &""
## [{ "node": Node3D, "left_s": float }]
var _leftovers: Array[Dictionary] = []
var _world_points: Dictionary[StringName, Interactable] = {}


# --- GameWorld --------------------------------------------------------------------------------------------------------------

func _init() -> void:
	name = "MissionStage"


func _ready() -> void:
	add_to_group(GROUP)


## Called by GameWorld for every extension.
func bind_world(game_world: GameWorld) -> void:
	world = game_world
	_root = Node3D.new()
	_root.name = "Cast"
	add_child(_root)
	people = world.people
	ways = StageWays.new(world)
	landmarks = StageLandmarks.new(get_tree())
	combat = StageCombat.new(self)
	vehicles = StageVehicles.new(self)
	scoring = StageScoring.new(self)
	chase = ChaseTracker.new(self)
	scenes = ScenePlayer.new()
	scenes.name = "ScenePlayer"
	add_child(scenes)
	scenes.setup(self)
	tools = PlayerTools.new()
	tools.name = "PlayerTools"
	add_child(tools)
	tools.setup(self)
	hud = StageHud.new()
	hud.name = "StageHud"
	world.hud_root.add_child(hud)
	hud.setup(self)
	_register_world_points()
	shortcuts = StageShortcuts.new()
	shortcuts.name = "Shortcuts"
	add_child(shortcuts)
	shortcuts.setup(self)
	offers = MissionOffers.new()
	offers.name = "MissionOffers"
	add_child(offers)
	offers.setup(self)
	_load_marked()
	MissionManager.stage_state_provider = capture_state
	MissionManager.escort_check = _is_escort_near
	MissionManager.mission_started.connect(_on_mission_started)
	MissionManager.step_started.connect(_on_step_started)
	MissionManager.step_completed.connect(_on_step_completed)
	MissionManager.event_reported.connect(_on_event)
	MissionManager.mission_finishing.connect(_on_mission_finishing)
	MissionManager.mission_completed.connect(_on_mission_completed)
	MissionManager.mission_failed.connect(_on_mission_failed)
	MissionManager.mission_abandoned.connect(_on_mission_abandoned)
	MissionManager.checkpoint_restoring.connect(_on_checkpoint_restoring)
	MissionManager.checkpoint_saved.connect(_on_checkpoint_saved)
	RadioSystem.target_marked.connect(_on_target_marked)
	RadioSystem.message_started.connect(_on_line_started)
	world.player.interaction_completed.connect(_on_interaction)
	world.player.silent_takedown_done.connect(_on_silent_takedown)
	world.player.wounded.connect(_on_player_down)
	world.player.revived.connect(_on_player_revived)
	world.player_entered_vehicle.connect(_on_vehicle_changed.bind(true))
	world.player_exited_vehicle.connect(_on_vehicle_changed.bind(false))
	world.world_ready.connect(_on_world_ready)
	people.raam.found.connect(_on_dog_found)
	world.monitor_seat.sat_down.connect(func() -> void: report(&"monitor_opened"))
	world.monitor_seat.stood_up.connect(func() -> void: report(&"monitor_closed"))
	for partner: Partner in [people.rafi, people.meir]:
		partner.noise_made.connect(func(_who: Partner, at: Vector3) -> void: noise(at, PARTNER_NOISE_M))


## Use points of the station that missions ask for: use(&"weapons_locker"), use(&"monitor_chair"). Without a use of
## their own (meta "has_use") they are only open while a step wants them.
func _register_world_points() -> void:
	_add_world_point(&"weapons_locker", world.station.weapons_locker)
	_add_world_point(&"monitor_chair", world.station.monitor_seat)
	world.station.monitor_seat.set_meta(&"has_use", true)


func _add_world_point(id: StringName, item: Interactable) -> void:
	if item == null:
		return
	item.set_meta(&"mission_id", id)
	_world_points[id] = item
	item.enabled = item.has_meta(&"has_use")


## A use point of the world by its mission id, null when there is none.
func get_world_point(id: StringName) -> Interactable:
	return _world_points.get(id, null)


func _exit_tree() -> void:
	if story != null:
		# The world goes, the mission stays (it was saved): what it changed in the buildings stays too.
		_is_success = true
		_cleanup()
	if MissionManager.stage_state_provider == Callable(self, &"capture_state"):
		MissionManager.stage_state_provider = Callable()
	MissionManager.escort_check = Callable()
	MissionManager.is_player_driving = false
	if ways != null:
		ways.release()


func _on_world_ready() -> void:
	if bool(GameState.get_flag(OPEN_WORLD_FLAG, false)):
		world.station.set_run_down(false)
	MissionManager.refresh_unlocks()
	if not MissionManager.pending_resume.is_empty():
		MissionManager.resume_pending()
	offers.refresh()


# --- For mission scripts: people, places, events --------------------------------------------------------------------------------

## The node of a cast member (or Rafi, Meir, Buddy, Shalom, &"police_car"), null when he is not on stage.
func actor(id: StringName) -> Node3D:
	if _actors.has(id) and is_instance_valid(_actors[id]):
		return _actors[id]
	if id == GameWorld.CAR_ID and world != null:
		return world.car
	return people.get_person(id) if people != null else null


## The behaviour of a cast member (cast it to its class), null when none.
func behaviour(id: StringName) -> StageBehaviour:
	return _behaviours.get(id, null)


## The cast line of an id, null when unknown.
func get_entry(id: StringName) -> CastEntry:
	return entries.get(id, null)


## Transform of a place, a world location or a cast member. Identity (and an error) when unknown.
func place(id: StringName) -> Transform3D:
	var found: Variant = find_place(id)
	if found == null:
		push_error("MissionStage: %s: unknown place %s" % [MissionManager.active_mission_id, id])
		return Transform3D.IDENTITY
	return found as Transform3D


## Like place(), null when unknown.
func find_place(id: StringName) -> Variant:
	if data != null and data.places.has(id):
		var spot: Variant = (data.places[id] as MissionPlace).resolve(_locate)
		if spot != null:
			return spot
	var node: Node3D = actor(id)
	if node != null:
		return Transform3D(Basis(Vector3.UP, _yaw_of(node)), node.global_position)
	return _locate(id)


func place_position(id: StringName) -> Vector3:
	return place(id).origin


func _locate(location_id: StringName) -> Variant:
	return world.get_location(location_id) if world.has_location(location_id) else null


## Sends an event to the mission.
func report(event_id: StringName, subject_id: StringName = &"") -> void:
	MissionManager.report_event(event_id, subject_id)


## Calls something later; forgotten when the mission ends or goes back to a checkpoint. Real seconds.
func after(seconds: float, callable: Callable) -> void:
	_timers.append({"left": seconds, "call": callable})


## One line on the radio or face to face (text key).
func say(speaker: StringName, text_key: String, on_radio: bool = false) -> void:
	RadioSystem.say(speaker, text_key, RadioSystem.PRIORITY_NORMAL, {}, RadioSystem.CHANNEL_RADIO if on_radio else RadioSystem.CHANNEL_VOICE)


## A whole dialogue.
func dialogue(dialogue_id: StringName, on_radio: bool = false) -> void:
	RadioSystem.play_dialogue(dialogue_id, RadioSystem.CHANNEL_RADIO if on_radio else RadioSystem.CHANNEL_VOICE)


## A short line on the HUD (text key).
func toast(text_key: String) -> void:
	hud.toast(tr(text_key))


## Points with a line in the report.
func score(points: int, report_key: String) -> void:
	MissionManager.add_score(points, report_key)


## Brings a cast member on stage now (his from / to do not matter any more).
func spawn(id: StringName) -> Node3D:
	if _actors.has(id):
		return _actors[id]
	var entry: CastEntry = get_entry(id)
	if entry == null:
		push_error("MissionStage: no cast %s" % id)
		return null
	resolved.erase(id)
	entry.params["forced"] = true
	return _spawn(entry)


## Takes a cast member off the stage for good.
func retire(id: StringName) -> void:
	resolve(id, STATE_GONE)
	_despawn(id)


## Notes that a cast member is settled (see resolved).
func resolve(id: StringName, how: StringName) -> void:
	resolved[id] = how


func is_resolved(id: StringName) -> bool:
	return resolved.has(id)


## How a cast member was settled (&"" = not yet).
func how_resolved(id: StringName) -> StringName:
	return resolved.get(id, &"")


## A calm() suspect starts to react; or any suspect runs / fights now: how = &"react", &"run", &"fight", &"surrender".
func wake(id: StringName, how: StringName = &"react") -> void:
	var suspect: Suspect = actor(id) as Suspect
	if suspect == null or not suspect.is_at_large():
		return
	if not suspect.arrestable.is_in_group(ArrestableComponent.GROUP):
		suspect.arrestable.add_to_group(ArrestableComponent.GROUP)
	var guard: GuardBehaviour = behaviour(id) as GuardBehaviour
	match how:
		&"run":
			combat.set_mode(suspect, Suspect.Mode.FLEE_FOOT)
		&"fight":
			combat.set_mode(suspect, Suspect.Mode.FIGHT)
		&"surrender":
			suspect.arrestable.force_state(ArrestableComponent.State.SURRENDERED)
		_:
			if guard != null:
				guard.raise_alarm()


## He runs now, along this way (instead of the one of his cast line): routes that depend on where he stands.
func run(id: StringName, route: Array[StringName] = []) -> void:
	var way: RunRouteBehaviour = behaviour(id) as RunRouteBehaviour
	if way != null and not route.is_empty():
		way.set_route(route)
	wake(id, &"run")


## Sends a person along places (StagePerson), a suspect who does not know yet that he is watched, or a partner to a
## place. Events: walk_point "<id>:<index>" at every place, walk_done at the last one.
func send(id: StringName, route: Array[StringName], run: bool = false) -> void:
	var node: Node3D = actor(id)
	if node is StagePerson:
		var walk: WalkBehaviour = WalkBehaviour.new()
		_attach(get_entry(id) if get_entry(id) != null else CastEntry.create(id, CastEntry.PERSON, &"", &""), node, walk, true)
		walk.entry.params["run"] = run
		walk.set_route(route)
	elif node is Suspect:
		var own: CastEntry = CastEntry.create(id, CastEntry.SUSPECT, &"", &"")
		own.params = {"walk_route": route, "run": run}
		var calm_walk: WalkBehaviour = WalkBehaviour.new()
		calm_walk.stage = self
		calm_walk.entry = own
		calm_walk.actor = node
		_walks[id] = calm_walk
		calm_walk.begin()
	elif node is Partner and not route.is_empty():
		(node as Partner).give_order(Partner.ORDER_MOVE_TO, place_position(route[-1]))


## Sends a person away along places; at the end he leaves the stage (boys who run home, a witness who goes).
func leave(id: StringName, route: Array[StringName], run: bool = false) -> void:
	send(id, route, run)
	var walk: WalkBehaviour = (_walks[id] if _walks.has(id) else behaviour(id)) as WalkBehaviour
	if walk != null:
		walk.is_leaving = true


## Puts the patrol car (and nobody in it) at a place, the front where the place looks: only behind a cut.
func put_car(at_place: StringName) -> void:
	var where: Transform3D = place(at_place)
	if world.driving:
		world.force_exit_car()
	var car: PoliceCar = world.car
	car.global_transform = Transform3D(where.basis.rotated(Vector3.UP, PI), where.origin + Vector3.UP * CAR_LIFT_M)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO


## Brings the patrol car to the yard of the station when it was left far from there (missions that start with a cut).
func fetch_car(farther_than_m: float = 90.0) -> void:
	if world.driving or world.car.global_position.distance_to(world.station.global_position) < farther_than_m:
		return
	world.car.global_transform = world.get_car_park_transform()
	world.car.linear_velocity = Vector3.ZERO
	world.car.angular_velocity = Vector3.ZERO


## An order to a partner: a Partner.ORDER_* id, with a place and a cast target when it needs them.
func order(id: StringName, order_id: StringName, at_place: StringName = &"", target: StringName = &"") -> void:
	var partner: Partner = actor(id) as Partner
	if partner != null:
		partner.give_order(order_id, place_position(at_place) if at_place != &"" else partner.global_position,
			actor(target) if target != &"" else null)


## Raam, Meir's dog: stage.dog().track(stage.actor(&"guard_hidden")), .guard(...), .take_down(...), .stay().
func dog() -> StageDog:
	return people.raam


## A spot beside Meir (where Raam starts when he comes in with him).
func meir_side() -> Transform3D:
	var meir: Partner = people.meir
	return Transform3D(Basis.IDENTITY, meir.global_position + meir.get_facing() * 1.1)


## Puts somebody at a place at once.
func put(id: StringName, at_place: StringName) -> void:
	var node: Node3D = actor(id)
	if node != null:
		_place_node(node, place(at_place))


## Brings a partner or a person up from behind the player (he comes running into the picture, nobody sees him appear).
func bring(id: StringName, from_m: float = 9.0) -> void:
	var node: Node3D = actor(id)
	if node == null:
		return
	if node is Partner and (node as Partner).order != Partner.ORDER_FOLLOW:
		(node as Partner).give_order(Partner.ORDER_FOLLOW)
	var from: Vector3 = world.get_player_position()
	if node.global_position.distance_to(from) <= from_m:
		return
	var back: Vector3 = Basis(Vector3.UP, world.player.get_view_yaw()) * Vector3.BACK
	var spot: Vector3 = open_point(from, back)
	_place_node(node, Transform3D(Basis(Vector3.UP, world.player.get_view_yaw()), from.move_toward(spot, from_m)))


## Moves the player (out of the car) to a place: only behind a cut or a fade.
func move_player(at_place: StringName) -> void:
	if world.driving:
		world.exit_car()
	var where: Transform3D = place(at_place)
	_place_player(where)
	bring_partners(where.origin)


## Moves the player and everybody who walks with him (partners, an escort) to a place at once: behind a black picture.
func move_group(where: Transform3D) -> void:
	var from: Vector3 = world.get_player_position()
	_place_player(where)
	var side: float = 1.0
	for id: StringName in _behaviours.keys():
		if _behaviours[id] is StageFollowBehaviour and not _behaviours[id].is_done and _behaviours[id].distance_to(from) <= WITH_ME_M:
			_place_node(_actors[id], Transform3D(where.basis, where.origin + where.basis * Vector3(0.9 * side, 0.0, 0.5)))
			side = -side
	bring_partners(where.origin)


## Plain clothes for an undercover beat, or the uniform again (on = false). The mission's end brings the uniform back;
## a checkpoint keeps the clothes.
func plain_clothes(on: bool = true) -> void:
	if on != _in_plain_clothes:
		combat.undercover(on)
	_in_plain_clothes = on
	var look: HumanLook = world.player.look
	if on:
		look = look.duplicate() as HumanLook
		look.outfit = HumanLook.Outfit.CIVILIAN
		look.shirt_color = PLAIN_SHIRT
		look.pants_color = PLAIN_PANTS
		look.has_jacket = true
		look.jacket_color = PLAIN_JACKET
		look.hat = HumanLook.Hat.NONE
	if world.player.model.look.get_signature() != look.get_signature():
		world.player.model.build(look)


func is_in_plain_clothes() -> bool:
	return _in_plain_clothes


## Following partners stand near a point at once (after a climb, a cut or a load).
func bring_partners(point: Vector3) -> void:
	people.gather(point)


## Switches a cast lamp or a light of the station / a landmark (Landmark.set_state).
func set_light(id: StringName, on: bool) -> void:
	var node: Node3D = actor(id)
	if node != null and node.get_node_or_null(^"Light") != null:
		StageBuilder.set_lamp(node, on)


## A built landmark (Landmark), null when it is unknown or still only a block in the distance.
func landmark(id: StringName) -> Node3D:
	return landmarks.get_landmark(id)


## Flips a switch of a landmark: "lights" / "lights:<room>" = "on", "dim", "off", "blackout"; "door:<id>" = "open",
## "closed", "locked"; "set:<id>" = true / false; or a word of its own (Landmark.set_state). Taken back when the mission
## fails, is left or goes back to an earlier checkpoint.
func set_landmark(id: StringName, key: StringName, value: Variant) -> void:
	landmarks.set_state(id, key, value)


## Opens a barrier / door of the cast: it turns aside and nothing blocks any more.
func open_barrier(id: StringName) -> void:
	var node: Node3D = actor(id)
	if node == null:
		return
	resolve(id, &"opened")
	var body: Node = node.get_node_or_null(^"Body")
	if body != null:
		body.queue_free()
	for child: Node in node.get_children():
		if child is MeshInstance3D:
			var door: MeshInstance3D = child as MeshInstance3D
			var tween: Tween = create_tween()
			tween.tween_property(door, ^"rotation:y", door.rotation.y + deg_to_rad(96.0), 0.8).set_trans(Tween.TRANS_SINE)
			tween.parallel().tween_property(door, ^"position", Vector3(-0.5, 0.0, 0.5), 0.8)


## True while everything is being taken off the stage.
func is_ending() -> bool:
	return _is_ending


## Change of the guard: two guards take each other's posts (places).
func swap_guards(a: StringName, a_new_post: StringName, b: StringName, b_new_post: StringName) -> void:
	for pair: Array in [[a, a_new_post], [b, b_new_post]]:
		var guard: GuardBehaviour = behaviour(pair[0] as StringName) as GuardBehaviour
		if guard != null and not is_resolved(pair[0] as StringName):
			guard.take_post(place(pair[1] as StringName))


## Lends the officer a tool or weapon before its rank, for this mission: lend(&"old_binoculars"). Call it in on_step(), so it
## is there after a load too.
func lend(item_id: StringName) -> void:
	combat.lend(item_id)


## Something loud (shot, thrown thing, broken door) from the combat area: the guards of the mission hear it.
func on_combat_noise(at: Vector3, radius_m: float, _source: Node3D) -> void:
	if story != null:
		noise(at, radius_m)


func on_combat_civilian_hit(_victim: Node3D) -> void:
	scoring.civilians_hurt += 1


## A noise (dropped crate, thrown can): guards within radius_m go to look.
func noise(point: Vector3, radius_m: float) -> void:
	for id: StringName in _behaviours.keys():
		var guard: GuardBehaviour = _behaviours[id] as GuardBehaviour
		if guard != null and guard.actor.global_position.distance_to(point) <= radius_m:
			guard.hear(point)
	report(&"noise")


## Plays the pictures of MissionScript.shots(scene_id); done() is called at the end (also when it was skipped).
func play_scene(scene_id: StringName, done: Callable = Callable()) -> void:
	var list: Array[SceneShot] = story.shots(scene_id) if story != null else ([] as Array[SceneShot])
	scenes.play(list, done)


## Opens a small game by id; done(success). False when the game does not exist.
func open_minigame(game_id: StringName, settings: Dictionary, done: Callable) -> bool:
	if _minigame != null:
		return false
	_minigame = Minigame.create(game_id)
	if _minigame == null:
		return false
	lock_input(&"minigame", true)
	scenes.set_hud_shown(false)
	world.player.prompts_hidden = true
	hud.add_child(_minigame)
	_minigame.finished.connect(func(success: bool) -> void:
		_close_minigame()
		done.call(success), CONNECT_ONE_SHOT)
	_minigame.open(settings)
	return true


## The open small game, null when none.
func get_minigame() -> Minigame:
	return _minigame


## Player input off while somebody holds a lock (cut-scene, small game, choice).
func lock_input(reason: StringName, on: bool) -> void:
	if on:
		_input_locks[reason] = true
	else:
		_input_locks.erase(reason)
	_apply_input_lock()


func is_input_locked() -> bool:
	return not _input_locks.is_empty() or world.briefing.visible


func _apply_input_lock() -> void:
	if world.player.health.is_wounded and _input_locks.is_empty():
		world.player.input_enabled = true
		return
	if not world.driving:
		world.player.input_enabled = not is_input_locked()
	world.set_gameplay_input_enabled(_input_locks.is_empty())
	if world.capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _input_locks.has(&"minigame") or _input_locks.has(&"failed") else Input.MOUSE_MODE_CAPTURED


## True when the mission started from a saved or failed checkpoint.
func is_restored() -> bool:
	return _restored


# --- For behaviours ------------------------------------------------------------------------------------------------------------------

func player_speed() -> float:
	if world.driving:
		return world.car.linear_velocity.length()
	var v: Vector3 = world.player.velocity
	return Vector2(v.x, v.z).length()


## False while the player can't be seen as an intruder (cut-scene, driving off, wounded).
func player_can_be_noticed() -> bool:
	return not scenes.is_playing() and not world.player.health.is_wounded


## True in daylight or near a lit lamp.
func is_player_lit() -> bool:
	if TimeWeather.night_factor < 0.5:
		return true
	var at: Vector3 = world.get_player_position()
	for id: StringName in _actors.keys():
		if entries.has(id) and entries[id].kind == CastEntry.LAMP:
			var light: OmniLight3D = _actors[id].get_node_or_null(^"Light") as OmniLight3D
			if light != null and light.visible and light.global_position.distance_to(at) <= light.omni_range * 0.75:
				return true
	return false


func is_flashlight_on() -> bool:
	return tools.flashlight_on or (combat.is_there() and bool(combat.gear.get(&"torch_on")))


func has_line_of_sight(from: Vector3, to: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, SIGHT_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _is_escort_near(who: StringName) -> bool:
	var node: Node3D = actor(who)
	return node == null or node.global_position.distance_to(world.get_player_position()) <= ESCORT_NEAR_M


## A point about 10 m away in a direction that is open to walk to.
func open_point(from: Vector3, direction: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for turn_deg: float in [0.0, 25.0, -25.0, 55.0, -55.0, 90.0, -90.0, 135.0, -135.0]:
		var way: Vector3 = direction.rotated(Vector3.UP, deg_to_rad(turn_deg))
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from + Vector3.UP, from + Vector3.UP + way * 10.0, SIGHT_MASK)
		if space.intersect_ray(query).is_empty():
			return from + way * 10.0
	return from + direction * 6.0


## True while somebody fights or runs from the police near a point (the little spies go home).
func is_action_near(point: Vector3, radius_m: float) -> bool:
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect != null and suspect.mode in [Suspect.Mode.FIGHT, Suspect.Mode.FLEE_FOOT] \
				and suspect.global_position.distance_to(point) <= radius_m:
			return true
	return false


## Where a boy goes home to: param home (a place) or away from the player.
func home_of(entry: CastEntry) -> Vector3:
	if entry.params.has("home"):
		return place_position(entry.params["home"] as StringName)
	var node: Node3D = actor(entry.id)
	var away: Vector3 = node.global_position - world.get_player_position()
	away.y = 0.0
	return node.global_position + (away.normalized() if away.length() > 0.5 else Vector3.BACK) * HOME_WALK_M


## Ids of the bound guards.
func get_bound_guards() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in _behaviours.keys():
		if _behaviours[id] is GuardBehaviour and how_resolved(id) != &"":
			ids.append(id)
	return ids


## A guard raised the alarm: the mission hears "detected" once per guard, the guards near him join.
func guard_alarm(id: StringName, by_sight: bool) -> void:
	if _alarm_ids.has(id):
		return
	_alarm_ids[id] = true
	var guard: GuardBehaviour = behaviour(id) as GuardBehaviour
	if guard == null:
		return
	var at: Vector3 = guard.actor.global_position
	if by_sight:
		guard.raise_alarm()
		RadioSystem.say(&"suspect", "STAGE_GUARD_ALARM", RadioSystem.PRIORITY_URGENT, {}, RadioSystem.CHANNEL_VOICE)
	after(0.8, func() -> void:
		for other_id: StringName in _behaviours.keys():
			var other: GuardBehaviour = _behaviours[other_id] as GuardBehaviour
			if other != null and other_id != id and not is_resolved(other_id) and not other.is_hidden \
					and other.actor.global_position.distance_to(at) <= GuardBehaviour.CALL_OTHERS_M:
				_alarm_ids[other_id] = true
				other.raise_alarm())
	if by_sight:
		report(ALARM_EVENT, id)


## Target id of the running step.
func current_step_target() -> StringName:
	var step: MissionStep = MissionManager.get_current_step()
	return step.target_id if step != null and MissionManager.has_active_mission() else &""


## True when the running step waits for a talk with this person.
func is_talk_target(id: StringName) -> bool:
	var step: MissionStep = MissionManager.get_current_step()
	return step != null and MissionManager.has_active_mission() and step.step_type == &"talk" and step.target_id == id and _talking_to != id


func set_meter(_id: StringName, source: StageBehaviour) -> void:
	if not _meters.has(source):
		_meters.append(source)


func clear_meter(source: StageBehaviour) -> void:
	_meters.erase(source)


## Behaviours with a meter on the HUD now (guards, tails, listening).
func get_meters() -> Array[StageBehaviour]:
	return _meters


## Guards on stage (HUD: suspicion, marks).
func get_guards() -> Array[GuardBehaviour]:
	var list: Array[GuardBehaviour] = []
	for id: StringName in _behaviours.keys():
		var guard: GuardBehaviour = _behaviours[id] as GuardBehaviour
		if guard != null and not is_resolved(id):
			list.append(guard)
	return list


## Every actor of the cast now on stage.
func get_children_actors() -> Array[Node3D]:
	var list: Array[Node3D] = []
	for id: StringName in _actors.keys():
		if is_instance_valid(_actors[id]):
			list.append(_actors[id])
	return list


## Ids of the cast now on stage.
func get_actor_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_actors.keys())
	return ids


# --- Talking ------------------------------------------------------------------------------------------------------------------------------

## Starts the talk with a person: both look at each other; the talk step (or his idle line) runs.
func begin_talk(id: StringName) -> void:
	var node: Node3D = actor(id)
	if node == null:
		return
	_face_each_other(node)
	var step: MissionStep = MissionManager.get_current_step()
	if MissionManager.has_active_mission() and step != null and step.target_id == id and (step.step_type == &"talk" or step.step_type == &"interact"):
		_talking_to = id
		_set_talk_enabled(id, false)
		report(&"interacted", id)
		return
	var entry: CastEntry = get_entry(id)
	if entry != null and entry.params.has("idle_dialogue"):
		dialogue(entry.params["idle_dialogue"] as StringName)
		report(&"talked_idle", id)


func _face_each_other(node: Node3D) -> void:
	var at: Vector3 = world.player.global_position
	if node is StagePerson:
		(node as StagePerson).stop()
		(node as StagePerson).face_point(at)
	elif node is Partner:
		(node as Partner).look_at_point(at)


func _set_talk_enabled(id: StringName, on: bool) -> void:
	var node: Node3D = actor(id)
	if node is StagePerson and (node as StagePerson).talk_point != null:
		(node as StagePerson).talk_point.enabled = on
	elif node is Partner:
		people.set_talk_enabled(id, on)


func _on_line_started(entry: Dictionary) -> void:
	# Whoever speaks face to face turns to the player when he stands near him.
	if entry["channel"] as StringName != RadioSystem.CHANNEL_VOICE:
		return
	var node: StagePerson = actor(entry["speaker_id"] as StringName) as StagePerson
	if node != null and not node.is_walking() and node.global_position.distance_to(world.player.global_position) < 7.0:
		node.face_point(world.player.global_position)


# --- Mission lifecycle -----------------------------------------------------------------------------------------------------------------------

func _on_mission_started(mission_id: StringName) -> void:
	if story != null:
		_cleanup()
	_restored = false
	clear_leftovers()
	_load_script(mission_id)


func _load_script(mission_id: StringName) -> void:
	story = MissionManager.create_script_for(mission_id)
	data = MissionManager.load_mission(mission_id)
	offers.refresh()
	if story == null:
		return
	story.stage = self
	story.world = world
	story.player = world.player
	_bind_conditions(mission_id)
	landmarks.hold(data.landmarks)
	_register_places()
	entries.clear()
	_order.clear()
	resolved.clear()
	for entry: CastEntry in story.cast():
		if entries.has(entry.id):
			push_error("%s: cast id %s twice" % [mission_id, entry.id])
		entries[entry.id] = entry
		_order.append(entry.id)
	scoring.begin()
	chase.reset()
	# MissionManager has just made the first checkpoint without the world part.
	if not MissionManager.is_restoring() and not MissionManager.checkpoint.is_empty():
		MissionManager.checkpoint["stage"] = capture_state()
	if MissionManager.pending_resume.is_empty() and MissionManager.state == &"running":
		story.on_start()


## only_when() functions look at the vars of the script that plays now, not of the one the data came from.
func _bind_conditions(mission_id: StringName) -> void:
	if not data.steps.any(func(step: MissionStep) -> bool: return step.has_condition):
		return
	var own: MissionData = story.define(MissionBuilder.new(mission_id, story))
	for i: int in data.steps.size():
		data.steps[i].condition = own.steps[i].condition


func _register_places() -> void:
	_place_ids.clear()
	if data == null:
		return
	for id: Variant in data.places.keys():
		var place_id: StringName = StringName(str(id))
		var spot: Variant = find_place(place_id)
		if spot == null:
			push_error("%s: place %s: no such location" % [data.id, place_id])
			continue
		if world.has_location(place_id):
			push_error("%s: place %s has the name of a world location" % [data.id, place_id])
			continue
		MissionManager.register_location_position(place_id, (spot as Transform3D).origin)
		_place_ids.append(place_id)


func _on_step_started(_mission_id: StringName, _index: int, _hint: String) -> void:
	if story == null:
		return
	var step: MissionStep = MissionManager.get_current_step()
	_step_started_s = 0.0
	_talking_to = &""
	if scenes.is_playing():
		# The story jumped out of a cut-scene.
		scenes.stop()
	_update_cast()
	_refresh_targets()
	for id: StringName in _behaviours.keys():
		_behaviours[id].on_step(step.id)
	_update_objective()
	story.on_step(step.id)
	# The story may have moved on.
	if MissionManager.get_current_step() != step:
		return
	step_staged.emit(step.id)
	match step.step_type:
		&"interact":
			# A thing that was usable all the time and is used already counts now.
			for id: StringName in resolved.keys():
				if resolved[id] == &"used" and step.target_id != &"" and String(id).begins_with(String(step.target_id)):
					report.call_deferred(&"interacted", id)
		&"scene":
			play_scene.call_deferred(step.target_id, report.bind(&"scene_done", step.target_id))
		&"minigame":
			if not step.params.has("at"):
				_open_step_minigame.call_deferred(step)


func _open_step_minigame(step: MissionStep) -> void:
	if MissionManager.get_current_step() != step or _minigame != null:
		return
	var at: StringName = step.params.get("at", &"") as StringName
	open_minigame(step.target_id, step.params.get("settings", {}) as Dictionary, func(success: bool) -> void:
		if success:
			if at != &"":
				resolve(at, &"used")
				_refresh_targets()
			report(&"minigame_done", step.target_id)
		elif at == &"":
			# Nothing to go back to: the game opens again after a moment.
			after(1.0, _open_step_minigame.bind(step)))


func _close_minigame() -> void:
	if _minigame != null:
		_minigame.queue_free()
		_minigame = null
		scenes.set_hud_shown(true)
		world.player.prompts_hidden = false
	lock_input(&"minigame", false)


func _on_step_completed(_mission_id: StringName, index: int) -> void:
	if story != null and data != null and index < data.steps.size():
		story.on_step_done(data.steps[index].id)


func _on_mission_finishing(_mission_id: StringName) -> void:
	if story != null:
		scoring.finish()


func _on_mission_completed(_mission_id: StringName) -> void:
	_end(true)


func _on_mission_abandoned(_mission_id: StringName) -> void:
	lock_input(&"failed", false)
	_end(false)


func _end(success: bool) -> void:
	if story == null:
		offers.refresh()
		return
	_is_success = success
	story.on_end(success)
	_save_marked()
	if success:
		_keep_leftovers()
	_cleanup()
	offers.refresh()


func _on_mission_failed(_mission_id: StringName, _reason_key: String) -> void:
	if story == null:
		return
	scenes.stop()
	_close_minigame()
	lock_input(&"failed", true)
	_root.process_mode = Node.PROCESS_MODE_DISABLED


## After a mission nobody disappears before the player's eyes: what he sees now (arrested men, crates, a car) stays until
## he looks away or goes, or LEFTOVER_S passed.
func _keep_leftovers() -> void:
	var from: Vector3 = world.get_player_position()
	for id: StringName in _actors.keys():
		var node: Node3D = _actors[id]
		if _borrowed.has(id) or not is_instance_valid(node) or not node.visible or node.global_position.distance_to(from) > LEFTOVER_M:
			continue
		if entries.has(id) and entries[id].kind in [CastEntry.AREA, CastEntry.ZONE, CastEntry.LISTEN, CastEntry.SPOT, CastEntry.PHOTO]:
			continue
		if _behaviours.has(id):
			_behaviours[id].end()
			_behaviours.erase(id)
		var use: Interactable = node.get_node_or_null(^"Use") as Interactable
		if use != null:
			use.enabled = false
		if node is StagePerson and (node as StagePerson).talk_point != null:
			(node as StagePerson).talk_point.enabled = false
		vehicles.ended(id)
		scoring.unwatch(id)
		_actors.erase(id)
		_leftovers.append({"node": node, "left_s": LEFTOVER_S})


## Takes the leftovers away (a new mission starts, tests).
func clear_leftovers() -> void:
	for item: Dictionary in _leftovers:
		if is_instance_valid(item["node"]):
			_free_actor(item["node"] as Node3D)
	_leftovers.clear()


func _tick_leftovers(delta: float) -> void:
	if _leftovers.is_empty():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	for item: Dictionary in _leftovers.duplicate():
		if not is_instance_valid(item["node"]):
			_leftovers.erase(item)
			continue
		var node: Node3D = item["node"] as Node3D
		item["left_s"] = float(item["left_s"]) - delta
		var distance: float = node.global_position.distance_to(world.get_player_position())
		var is_seen: bool = camera != null and distance < LEFTOVER_M * 1.5 and camera.is_position_in_frustum(node.global_position + Vector3.UP)
		if not is_seen or float(item["left_s"]) <= 0.0:
			_free_actor(node)
			_leftovers.erase(item)


## Takes everything off the stage.
func _cleanup() -> void:
	_is_ending = true
	scenes.stop()
	_close_minigame()
	landmarks.release(_is_success)
	_is_success = false
	_despawn_all()
	for place_id: StringName in _place_ids:
		MissionManager.unregister_location(place_id)
	_place_ids.clear()
	entries.clear()
	_order.clear()
	resolved.clear()
	_timers.clear()
	_meters.clear()
	_alarm_ids.clear()
	_input_locks.clear()
	_talking_to = &""
	chase.reset()
	if _in_plain_clothes:
		plain_clothes(false)
	people.release_all()
	tools.close()
	hud.clear()
	_root.process_mode = Node.PROCESS_MODE_INHERIT
	if story != null:
		story.stage = null
		story.world = null
		story.player = null
	story = null
	data = null
	_restored = false
	_is_ending = false
	_refresh_targets()
	if is_inside_tree():
		_apply_input_lock()
	cleaned.emit()


# --- Checkpoints -------------------------------------------------------------------------------------------------------------------------------

## The world part of a checkpoint (JSON-safe).
func capture_state() -> Dictionary:
	if story == null or world == null:
		return {}
	var settled: Dictionary = {}
	for id: StringName in resolved.keys():
		settled[String(id)] = String(resolved[id])
	var marks: Array[String] = []
	for id: StringName in marked.keys():
		marks.append(String(id))
	var state: Dictionary = world.capture_world_state()
	state["vars"] = story.vars.duplicate(true)
	state["resolved"] = settled
	state["marked"] = marks
	state["health"] = world.player.health.health
	state["orders"] = people.capture_orders()
	state["plain_clothes"] = _in_plain_clothes
	state["landmarks"] = landmarks.capture()
	return state


func _on_checkpoint_saved(_mission_id: StringName, _index: int) -> void:
	SaveSystem.request_autosave.call_deferred(&"checkpoint")


## Back to a checkpoint (retry, hospital, load): everything off, the state back, then the step brings its cast.
func _on_checkpoint_restoring(mission_id: StringName, state: Dictionary) -> void:
	if story == null or data == null or data.id != mission_id:
		_load_script(mission_id)
	if story == null:
		return
	lock_input(&"failed", false)
	lock_input(&"choice", false)
	_root.process_mode = Node.PROCESS_MODE_INHERIT
	scenes.stop()
	_close_minigame()
	_despawn_all()
	_timers.clear()
	_meters.clear()
	_alarm_ids.clear()
	_down_left_s = -1.0
	chase.reset()
	scoring.begin()
	for id: StringName in entries.keys():
		entries[id].params.erase("forced")
	resolved.clear()
	_restored = true
	if world.player.health.is_wounded:
		world.player.revive()
	plain_clothes(bool(state.get("plain_clothes", false)))
	landmarks.restore(state.get("landmarks", {}) as Dictionary)
	if state.is_empty():
		story.vars.clear()
		story.on_start()
		return
	var settled: Dictionary = state.get("resolved", {}) as Dictionary
	for id: Variant in settled.keys():
		resolved[StringName(str(id))] = StringName(str(settled[id]))
	for id: Variant in state.get("marked", []) as Array:
		marked[StringName(str(id))] = true
	story.vars = (state.get("vars", {}) as Dictionary).duplicate(true)
	if world.driving and not bool(state.get("in_car", false)):
		world.force_exit_car()
	world.apply_world_state(state)
	world.player.health.revive(maxf(float(state.get("health", 100.0)), 60.0))
	people.apply_orders(state.get("orders", {}) as Dictionary)
	people.gather(world.get_player_position())
	story.on_start()


func _load_marked() -> void:
	marked.clear()
	for id: Variant in GameState.get_flag(MARKED_FLAG, []) as Array:
		marked[StringName(str(id))] = true


func _save_marked() -> void:
	var ids: Array[String] = []
	for id: StringName in marked.keys():
		ids.append(String(id))
	GameState.set_flag(MARKED_FLAG, ids)


# --- Cast --------------------------------------------------------------------------------------------------------------------------------------------

## True when a cast entry has to be on stage in the step with this index.
func is_wanted(entry: CastEntry, index: int) -> bool:
	if resolved.has(entry.id) and not _stays_when_resolved(entry):
		return false
	if not entry.is_condition_met(story.vars, world.has_location):
		return false
	if bool(entry.params.get("forced", false)):
		return true
	if bool(entry.params.get("on_call", false)):
		return false
	if not entry.only_steps.is_empty():
		return entry.only_steps.has(data.steps[index].id)
	var first: int = data.find_step(entry.from_step) if entry.from_step != &"" else 0
	var last: int = data.find_step(entry.to_step) if entry.to_step != &"" else data.steps.size() - 1
	return index >= first and index <= last


## Arrested people, opened doors and used points stay where they are while their range lasts.
func _stays_when_resolved(entry: CastEntry) -> bool:
	var how: StringName = resolved[entry.id]
	if entry.kind == CastEntry.USE:
		return true
	if entry.kind == CastEntry.BARRIER:
		return false
	return (how == &"arrested" or how == &"neutralized") and _actors.has(entry.id)


func _update_cast() -> void:
	var index: int = MissionManager.step_index
	for id: StringName in _order:
		var entry: CastEntry = entries[id]
		var wanted: bool = is_wanted(entry, index)
		if wanted and not _actors.has(id):
			_spawn(entry)
		elif not wanted and _actors.has(id):
			# Bound suspects stay until the player is away or the mission ends.
			if resolved.has(id) and _stays_when_resolved(entry):
				continue
			_despawn(id)


func _spawn(entry: CastEntry) -> Node3D:
	var at: Transform3D = _entry_transform(entry)
	var node: Node3D = null
	match entry.kind:
		CastEntry.PARTNER, CastEntry.DOG:
			node = _borrow_partner(entry, at)
		CastEntry.PERSON, CastEntry.KID:
			node = _spawn_person(entry, at)
		CastEntry.GUARD, CastEntry.SUSPECT:
			node = _spawn_suspect(entry, at)
		CastEntry.VEHICLE, CastEntry.BOAT:
			node = vehicles.build(entry, at)
			_root.add_child(node)
			_actors[entry.id] = node
			vehicles.started(entry, node)
		_:
			node = StageBuilder.build(entry)
			node.transform = at
			_root.add_child(node)
	if node == null:
		return null
	_actors[entry.id] = node
	if entry.kind == CastEntry.SHORTCUT:
		shortcuts.hold(entry.id, true)
	if entry.kind == CastEntry.ZONE:
		MapMarkers.set_circle(entry.id, node.global_position, float(entry.params["radius"]))
	var short_name: StringName = entry.behaviour if entry.behaviour != &"" else StageBuilder.default_behaviour(entry)
	if short_name != &"":
		var act: StageBehaviour = _make_behaviour(short_name)
		if act != null:
			_attach(entry, node, act, false)
	_connect_thing(entry, node)
	return node


func _entry_transform(entry: CastEntry) -> Transform3D:
	var at: Transform3D = Transform3D.IDENTITY
	if entry.kind == CastEntry.SHORTCUT:
		return shortcuts.get_end(entry.id, 0)
	if entry.place == &"":
		at = world.player.global_transform
		at.origin += Basis(Vector3.UP, world.player.get_view_yaw()) * Vector3(1.2, 0.0, 1.6)
	else:
		at = place(entry.place)
	at.basis = at.basis * Basis(Vector3.UP, deg_to_rad(entry.yaw_degrees))
	at.origin += at.basis * entry.offset
	return at


func _make_behaviour(short_name: StringName) -> StageBehaviour:
	var path: String = String(short_name)
	if not path.begins_with("res://"):
		path = "res://missions/stage/behaviours/%s.gd" % path
	var file: GDScript = load(path) as GDScript if ResourceLoader.exists(path) else null
	if file == null:
		push_error("MissionStage: no behaviour %s" % path)
		return null
	return file.new() as StageBehaviour


func _attach(entry: CastEntry, node: Node3D, act: StageBehaviour, replaces: bool) -> void:
	if replaces and _behaviours.has(entry.id):
		_behaviours[entry.id].end()
	act.stage = self
	act.entry = entry
	act.actor = node
	_behaviours[entry.id] = act
	act.begin()


func _borrow_partner(entry: CastEntry, at: Transform3D) -> Node3D:
	var node: Node3D = people.get_person(entry.id)
	if node == null:
		node = world.spawn_partner(entry.id)
	if node == null:
		return null
	_borrowed[entry.id] = true
	if _restored_here(entry):
		# Back at a checkpoint in the middle of his part: he stands and does what the checkpoint says.
		return node
	if entry.place != &"":
		_place_node(node, at)
	var order_id: StringName = entry.params.get("order", Partner.ORDER_FOLLOW) as StringName
	if node is Partner:
		var partner: Partner = node as Partner
		partner.give_order(order_id, at.origin)
		if entry.params.has("look_at"):
			partner.look_at_point(place_position(entry.params["look_at"] as StringName))
	return node


## After a checkpoint a partner whose part began in an earlier step stays where the checkpoint has put him.
func _restored_here(entry: CastEntry) -> bool:
	if not _restored:
		return false
	var first: int = data.find_step(entry.from_step) if entry.from_step != &"" else 0
	return first < MissionManager.step_index


func _spawn_person(entry: CastEntry, at: Transform3D) -> Node3D:
	var character: StringName = entry.model if entry.model != &"" else entry.id
	# Buddy, Shalom: the station's own man plays the part.
	var own: Node3D = people.get_person(entry.id)
	if own is StagePerson:
		_borrowed[entry.id] = true
		(own as StagePerson).place_at(at)
		_dress(entry, own as StagePerson)
		return own
	if CharacterCatalog.is_boy(character) and not TimeWeather.are_kids_outside():
		push_error("%s: boy %s on stage at hour %.1f (only 07:00-19:30)" % [data.id, entry.id, TimeWeather.hour])
		return null
	var person: StagePerson = StagePerson.new()
	person.setup(entry.id, character)
	person.transform = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin + Vector3.UP * SPAWN_LIFT_M)
	_root.add_child(person)
	_dress(entry, person)
	return person


func _dress(entry: CastEntry, person: StagePerson) -> void:
	person.set_stage_pose(entry.params.get("pose", &"stand") as StringName)
	if entry.params.has("look_at"):
		var target: StringName = entry.params["look_at"] as StringName
		person.look_target = world.player if target == &"player" else actor(target)
		if person.look_target == null:
			person.face_point(place_position(target))


func _spawn_suspect(entry: CastEntry, at: Transform3D) -> Node3D:
	var p: Dictionary = entry.params
	var config: Dictionary = {
		"id": entry.id,
		"name": String(entry.id),
		"position": at.origin,
		"yaw": at.basis.get_euler().y,
		"look": CharacterCatalog.make_look(entry.model, String(entry.id)),
		"armed": bool(p.get("armed", false)),
		"may_shoot": bool(p.get("may_shoot", false)),
		"items": p.get("items", []),
		"escape_distance_m": ESCAPE_NEVER_M,
		"left_alone_flee_chance": 0.0,
		"home_district": data.district,
	}
	for key: String in ["choice", "archetype", "courage", "flee_speed", "stamina", "melee_damage", "severe_crime", "professional",
			"choice_after_car", "stamina_drain_per_s"]:
		if p.has(key):
			config[key] = p[key]
	if p.has("choice") and p["choice"] == &"surrender":
		config["may_flee_on_approach"] = false
	# A named man is booked under his own name and stays in custody (partC 5א).
	var known_as: Dictionary = (p.get("arrest_info", {}) as Dictionary).duplicate(true)
	if not CharacterCatalog.get_entry(entry.model).has("base") and CharacterCatalog.has(entry.model):
		known_as.merge({"name_key": CharacterCatalog.get_name_key(entry.model), "important": true})
	if not known_as.is_empty():
		config["arrest_info"] = known_as
	var route: Array[Vector3] = []
	for item: Variant in p.get("car_route", []) as Array:
		route.append(place_position(StringName(str(item))))
	config["route"] = route
	if p.has("vehicle"):
		config["vehicle"] = actor(p["vehicle"] as StringName)
		config["car_search_radius_m"] = 60.0
	var suspect: Suspect = world.spawn_suspect(config) as Suspect
	if suspect.get_parent() != _root:
		suspect.reparent(_root)
	suspect.radio_identity.name_key = CharacterCatalog.get_name_key(entry.model)
	scoring.watch(entry.id, suspect)
	suspect.arrested.connect(_on_suspect_arrested)
	# "Down": brought down with a tackle, or out of breath / talked down onto his knees.
	suspect.arrestable.state_changed.connect(_on_suspect_state.bind(entry.id))
	suspect.escaped.connect(_on_suspect_escaped)
	suspect.searched.connect(_on_suspect_searched)
	suspect.arrestable.slips_tackles = bool(p.get("escape_at_end", false))
	if bool(p.get("calm", false)):
		suspect.arrestable.remove_from_group(ArrestableComponent.GROUP)
	return suspect


## A suspect at the wheel of a cast vehicle (StageVehicles).
func seat_driver(vehicle_entry: CastEntry, car: Node3D) -> void:
	var driver_id: StringName = vehicle_entry.params["driver"] as StringName
	if _actors.has(driver_id) or resolved.has(driver_id):
		return
	var entry: CastEntry = get_entry(driver_id)
	if entry == null:
		entry = CastEntry.create(driver_id, CastEntry.SUSPECT, vehicle_entry.id, vehicle_entry.params.get("driver_model", &"suspect") as StringName)
		entry.params["choice_after_car"] = vehicle_entry.params.get("after_car", &"")
		entry.from_step = vehicle_entry.from_step
		entry.to_step = vehicle_entry.to_step
		entry.only_steps = vehicle_entry.only_steps
		entries[driver_id] = entry
		_order.append(driver_id)
	var suspect: Suspect = _spawn_suspect(entry, Transform3D(car.global_basis, Suspect.get_car_door_point(car))) as Suspect
	_actors[driver_id] = suspect
	suspect.vehicle = car
	suspect.visible = false
	suspect.collision_layer = 0
	suspect.collision_mask = 0
	suspect.config["vehicle"] = car
	suspect.set_physics_process(bool(vehicle_entry.params.get("flee", false)))
	if not bool(vehicle_entry.params.get("flee", false)):
		suspect.arrestable.remove_from_group(ArrestableComponent.GROUP)


## Connects the use point of a thing or a person.
func _connect_thing(entry: CastEntry, node: Node3D) -> void:
	var use: Interactable = node.get_node_or_null(^"Use") as Interactable
	if use != null and entry.kind != CastEntry.CROWD and not use.has_meta(&"cast"):
		use.set_meta(&"cast", entry.id)


func _despawn(id: StringName) -> void:
	if _walks.has(id):
		_walks[id].end()
		_walks.erase(id)
	if _behaviours.has(id):
		_behaviours[id].end()
		_meters.erase(_behaviours[id])
		_behaviours.erase(id)
	if not _actors.has(id):
		return
	var node: Node3D = _actors[id]
	_actors.erase(id)
	if _borrowed.has(id):
		_borrowed.erase(id)
		people.release(id)
		return
	if entries.has(id) and entries[id].kind == CastEntry.ZONE:
		MapMarkers.clear_circle(id)
	if entries.has(id) and entries[id].kind == CastEntry.SHORTCUT:
		shortcuts.hold(id, false)
	vehicles.ended(id)
	scoring.unwatch(id)
	if is_instance_valid(node):
		_free_actor(node)


func _free_actor(node: Node3D) -> void:
	if node is Suspect:
		var suspect: Suspect = node as Suspect
		var driver: GetawayDriver = suspect.get_driver()
		if driver != null:
			driver.queue_free()
		if suspect.mode == Suspect.Mode.IN_VEHICLE and is_instance_valid(suspect.vehicle):
			RearDoorPoint.ensure(suspect.vehicle).remove_prisoner(suspect)
	node.queue_free()


func _despawn_all() -> void:
	for id: StringName in _actors.keys():
		_despawn(id)


# --- Targets, markers -----------------------------------------------------------------------------------------------------------------------------------

## Opens only what the running step needs (and what is always usable).
func _refresh_targets() -> void:
	var step: MissionStep = MissionManager.get_current_step()
	var running: bool = MissionManager.has_active_mission() and step != null
	for id: StringName in _actors.keys():
		if not entries.has(id):
			continue
		var entry: CastEntry = entries[id]
		var is_target: bool = running and step.target_id != &"" and String(id).begins_with(String(step.target_id))
		if entry.kind in CastEntry.PEOPLE:
			var talks: bool = running and is_target and (step.step_type == &"talk" or step.step_type == &"interact") and _talking_to != id
			_set_talk_enabled(id, (talks and entry.behaviour != &"approach") or entry.params.has("idle_dialogue"))
			continue
		var use: Interactable = _actors[id].get_node_or_null(^"Use") as Interactable
		if use == null:
			continue
		var opens_game: bool = running and step.step_type == &"minigame" and (step.params.get("at", &"") as StringName) == id
		var is_free: bool = bool(entry.params.get("always", false)) or entry.kind == CastEntry.FIRE \
				or (entry.kind == CastEntry.ITEM and _is_bonus_item(id))
		use.enabled = not resolved.has(id) and (opens_game or is_free or (is_target and step.step_type in [&"interact", &"collect", &"boat_rescue", &"wait"]))
	for id: StringName in _world_points.keys():
		if is_instance_valid(_world_points[id]):
			_world_points[id].enabled = _world_points[id].has_meta(&"has_use") \
					or (running and step.step_type == &"interact" and String(id).begins_with(String(step.target_id)))
	# Partners who are a talk target without a cast line.
	if running and (step.step_type == &"talk" or step.step_type == &"interact") and not _actors.has(step.target_id):
		_set_talk_enabled(step.target_id, _talking_to != step.target_id)


## Items of an optional objective can be picked up whenever they are on stage.
func _is_bonus_item(id: StringName) -> bool:
	for objective: MissionObjective in data.get_optional_objectives():
		if objective.complete_event == &"collected" and String(id).begins_with(objective.subject_prefix):
			return true
	return false


## The point the running step sends the player to: Vector3, or null when he has to look for it.
func get_objective_point() -> Variant:
	var step: MissionStep = MissionManager.get_current_step()
	if story == null or step == null or not MissionManager.has_active_mission() or step.marker == &"none":
		return null
	if _step_started_s < float(step.params.get("marker_delay_s", 0.0)):
		return null
	if step.marker != &"":
		var shown: Variant = find_place(step.marker)
		return (shown as Transform3D).origin if shown != null else null
	if step.step_type == &"race":
		var runner: MissionStepRunner = MissionManager.get_runner()
		var next: Variant = find_place(runner.call(&"get_next_place") as StringName) if runner != null and runner.has_method(&"get_next_place") else null
		return (next as Transform3D).origin if next != null else null
	if step.location_id != &"":
		return MissionManager.get_location_position(step.location_id) if MissionManager.has_location(step.location_id) else null
	var target: StringName = step.params.get("at", step.target_id) as StringName
	if target == &"" or step.step_type in [&"wait", &"command", &"purchase", &"scene", &"choice"]:
		return null
	if step.step_type in [&"observe", &"drone"]:
		return null
	# The nearest open target.
	var best: Variant = null
	var best_m: float = INF
	var from: Vector3 = world.get_player_position()
	var ids: Array[StringName] = get_actor_ids()
	if not ids.has(target):
		ids.append(target)
	for id: StringName in ids:
		if not String(id).begins_with(String(target)) or resolved.has(id) or (entries.has(id) and entries[id].kind == CastEntry.PROP):
			continue
		var node: Node3D = actor(id)
		if node == null or not node.is_inside_tree():
			continue
		if node is Suspect and (chase.is_lost(id) or (node as Suspect).mode == Suspect.Mode.IN_VEHICLE):
			continue
		var guard: GuardBehaviour = behaviour(id) as GuardBehaviour
		if guard != null and (guard.is_hidden or not marked.has(id)):
			continue
		var distance: float = node.global_position.distance_to(from)
		if distance < best_m:
			best_m = distance
			best = node.global_position
	if best == null and _world_points.has(target):
		return _world_points[target].global_position
	if best == null and step.step_type == &"collect" and carrier_of(target) != &"":
		return actor(carrier_of(target)).global_position
	return best


func _update_objective() -> void:
	MissionManager.set_objective_position(get_objective_point())


# --- Events ----------------------------------------------------------------------------------------------------------------------------------------------------

func _on_interaction(item: Interactable) -> void:
	if item.has_meta(&"cast"):
		_on_thing_used(item.get_meta(&"cast") as StringName)
		return
	if item.kind == Interactable.KIND_TALK and item.target is Node3D:
		var person: Node3D = item.target as Node3D
		var id: StringName = people.id_of(person)
		if id == &"" and person is StagePerson:
			id = (person as StagePerson).person_id
		if id == &"" or offers.take_talk(id, person):
			return
		begin_talk(id)
		return
	if story == null:
		return
	# Use points of the world (weapons locker, monitor chair ...) count by their mission id.
	if item.has_meta(&"mission_id"):
		report(&"interacted", item.get_meta(&"mission_id") as StringName)


func _on_thing_used(id: StringName) -> void:
	var entry: CastEntry = get_entry(id)
	if entry == null:
		return
	if entry.params.has("noise") and _actors.has(id):
		noise(_actors[id].global_position, float(entry.params["noise"]))
	var step: MissionStep = MissionManager.get_current_step()
	if step != null and step.step_type == &"minigame" and (step.params.get("at", &"") as StringName) == id:
		_open_step_minigame(step)
		return
	if entry.kind == CastEntry.ITEM:
		resolve(id, &"collected")
		_despawn(id)
		hud.play_pickup()
		report(&"collected", id)
		return
	if entry.kind == CastEntry.USE and not bool(entry.params.get("again", false)):
		resolve(id, &"used")
		_refresh_targets()
	report(&"interacted", id)


func _on_silent_takedown(target: Node3D) -> void:
	var suspect: Suspect = target as Suspect
	if suspect == null or story == null or not entries.has(suspect.suspect_id):
		return
	resolve(suspect.suspect_id, &"neutralized")
	report(&"neutralized", suspect.suspect_id)


## Raam sits and barks beside somebody hidden: now the officer sees him too.
func _on_dog_found(target: Node3D) -> void:
	var suspect: Suspect = target as Suspect
	if suspect == null or story == null:
		return
	var guard: GuardBehaviour = behaviour(suspect.suspect_id) as GuardBehaviour
	if guard != null:
		guard.reveal(people.raam.global_position)
	else:
		report(&"found", suspect.suspect_id)


func _on_suspect_state(state: int, old_state: int, id: StringName) -> void:
	if state != ArrestableComponent.State.FREE and old_state == ArrestableComponent.State.FREE:
		report(&"alerted", id)
	if state == ArrestableComponent.State.DOWN or state == ArrestableComponent.State.KNEELING:
		report(&"tackled", id)


func _on_suspect_arrested(suspect: Suspect) -> void:
	var id: StringName = suspect.suspect_id
	if how_resolved(id) == &"":
		resolve(id, &"arrested")
	_refresh_after_event()


## What he carried is in the officer's hands (the suspect itself reports one event collected per thing).
func _on_suspect_searched(_suspect: Suspect, items: Array) -> void:
	for item: Variant in items:
		var item_id: StringName = StringName(str(item))
		resolve(item_id, &"collected")
	if not items.is_empty():
		hud.play_pickup()


## The suspect who carries a thing (CastEntry.carries) that nobody took from him yet; &"" when none.
func carrier_of(item_prefix: StringName) -> StringName:
	for id: StringName in entries.keys():
		for item: Variant in entries[id].params.get("items", []) as Array:
			if str(item).begins_with(String(item_prefix)) and not resolved.has(StringName(str(item))) and _actors.has(id):
				return id
	return &""


func _on_suspect_escaped(suspect: Suspect) -> void:
	resolve(suspect.suspect_id, &"escaped")
	_refresh_after_event()


func _refresh_after_event() -> void:
	if story != null and MissionManager.has_active_mission():
		_update_objective()


func _on_target_marked(target_id: StringName, _kind: StringName, _index: int) -> void:
	if target_id != &"":
		marked[target_id] = true


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if story == null:
		return
	scoring.note(event_id)
	for id: StringName in _behaviours.keys():
		if _behaviours.has(id):
			_behaviours[id].on_event(event_id, subject_id)
	story.on_event(event_id, subject_id)


# --- The player is down (partE 2.4) ------------------------------------------------------------------------------------------------------------------------------

func _on_player_down() -> void:
	scoring.on_player_down()
	if combat.is_there():
		# Its own countdown, its own hospital.
		return
	_down_left_s = Partner.revive_time_limit()
	hud.toast(tr("STAGE_PLAYER_DOWN"))


func _on_player_revived() -> void:
	_down_left_s = -1.0


## Nobody came in time: the hospital, the fee of the difficulty, and back to the last checkpoint (or the station door).
func go_to_hospital() -> void:
	_down_left_s = -1.0
	var fee: int = EconomySystem.charge_hospital_fee(_difficulty_id())
	hud.fade(func() -> void:
		if MissionManager.state == &"running" and story != null:
			MissionManager.retry_from_checkpoint()
		else:
			world.player.revive()
			if world.has_location(&"loc_station_door"):
				_place_player(world.get_location(&"loc_station_door"))
			TimeWeather.advance_time(Constants.REAL_SECONDS_PER_GAME_HOUR * 2.0)
		hud.toast(tr("STAGE_HOSPITAL_FEE" if fee > 0 else "STAGE_HOSPITAL_FREE").format({"money": fee})))


static func _difficulty_id() -> StringName:
	return [&"easy", &"normal", &"hard"][clampi(GameState.difficulty, 0, 2)] as StringName


# --- Per frame --------------------------------------------------------------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if world == null:
		return
	ways.tick(delta)
	if _down_left_s >= 0.0:
		_down_left_s -= delta
		if _down_left_s < 0.0 and world.player.health.is_wounded:
			go_to_hospital()
	_tick_leftovers(delta)
	if story == null or _root.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_step_started_s += delta
	for timer: Dictionary in _timers.duplicate():
		timer["left"] = float(timer["left"]) - delta
		if float(timer["left"]) <= 0.0 and _timers.has(timer):
			_timers.erase(timer)
			(timer["call"] as Callable).call()
			if story == null:
				return
	for id: StringName in _behaviours.keys():
		var act: StageBehaviour = _behaviours.get(id, null)
		if act == null or act.is_done or not is_instance_valid(act.actor):
			continue
		act.tick(delta)
		if story == null:
			return
	for walker: StringName in _walks.keys():
		if is_instance_valid(_walks[walker].actor) and not _walks[walker].is_done:
			_walks[walker].tick(delta)
		if story == null:
			return
	vehicles.tick(delta)
	chase.tick(delta)
	if story == null:
		return
	if Engine.get_physics_frames() % 6 == 0:
		_update_objective()
		if MissionManager.has_active_mission():
			_refresh_targets()
	if MissionManager.has_active_mission():
		story.on_tick(delta)


func _on_vehicle_changed(_vehicle: Node3D, entered: bool) -> void:
	MissionManager.is_player_driving = entered
	if story != null:
		report(&"player_in_car" if entered else &"player_on_foot")


# --- Helpers ----------------------------------------------------------------------------------------------------------------------------------------------------------------------

func _place_player(where: Transform3D) -> void:
	var player: PlayerController = world.player
	player.global_position = where.origin + Vector3.UP * RESTORE_LIFT_M
	player.velocity = Vector3.ZERO
	var yaw: float = where.basis.get_euler().y
	player.set_facing_yaw(yaw)
	player.set_view(yaw, -0.1)
	world.streamer.update_now()


func _place_node(node: Node3D, where: Transform3D) -> void:
	if node is StagePerson:
		(node as StagePerson).place_at(where)
	elif node is Partner:
		(node as Partner).place_at(where)
	elif node is StageDog:
		(node as StageDog).place_at(where)
	else:
		node.global_transform = where


static func _yaw_of(node: Node3D) -> float:
	if node.has_method(&"get_facing"):
		var facing: Vector3 = node.call(&"get_facing") as Vector3
		return atan2(-facing.x, -facing.z)
	return node.global_basis.get_euler().y

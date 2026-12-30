class_name StationLink
extends Node
## Puts the station management, the arrests and the investigation into the running game (a GameWorld extension):
## the terminals of the station, the men in the cells and in the lobby, what happens on the street (evidence,
## witnesses, hot spots, Jimmy, camera poles), the ceremony, the player's clothes and car. It opens the screens of
## ui/station/ and holds no data of its own: everything lives in StationOps and CaseFiles.

signal screen_opened(screen_id: StringName, screen: StationScreen)
signal screen_closed(screen_id: StringName)

const GROUP: StringName = &"station_link"
const CEREMONY_DELAY_S: float = 1.2
const BODY_RADIUS: float = 0.34
const BODY_HEIGHT: float = 1.75
const FREE_SPOT_TRIES: int = 28
const GOLDEN_ANGLE: float = 2.39996
const STREET_STEP_M: float = 0.7

## GameWorld (or a test world with player, get_player_position(), get_player_vehicle(), get_location()).
var world: Node = null
var screen: StationScreen = null
var terminals: StationTerminals = null
var people: StationPeople = null
var arrests: ArrestFlow = null
var field: FieldWork = null
var hot_spots: HotSpotField = null
var street: StreetPoints = null
var toasts: StationToasts = null
var vehicles: VehicleLink = null

## Screens that wait for the one on top to close: {"id", "args"}.
var _queue: Array[Dictionary] = []
var _in_station_s: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	CaseFiles.interrogation_requested.connect(_on_interrogation_requested)
	CaseFiles.witness_requested.connect(func(talk: WitnessTalk) -> void: queue_screen(&"witness", {"talk": talk}))
	StationOps.wardrobe.changed.connect(apply_wardrobe)
	StationOps.state_loaded.connect(apply_wardrobe)


## GameWorld calls this once (extension contract).
func bind_world(game_world: Node) -> void:
	world = game_world
	toasts = StationToasts.new()
	_add_part(toasts, "Toasts")
	terminals = StationTerminals.new()
	_add_part(terminals, "Terminals")
	people = StationPeople.new()
	_add_part(people, "People")
	arrests = ArrestFlow.new()
	_add_part(arrests, "Arrests")
	field = FieldWork.new()
	_add_part(field, "Field")
	hot_spots = HotSpotField.new()
	_add_part(hot_spots, "HotSpots")
	street = StreetPoints.new()
	_add_part(street, "Street")
	vehicles = VehicleLink.new()
	_add_part(vehicles, "Vehicles")
	_add_part(MapFeed.new(), "MapFeed")
	_add_part(CityCameraFeed.new(), "CityCameraFeed")
	_add_part(Neighbourhood.new(), "Neighbourhood")
	_add_part(CombatBridge.new(), "CombatBridge")
	_add_part(PlayerCondition.new(), "PlayerCondition")
	CaseFiles.sync_with_missions()
	apply_wardrobe()


func _add_part(part: Node, part_name: String) -> void:
	part.name = part_name
	add_child(part)
	part.call(&"setup", self)


# --- the world, seen by the parts ------------------------------------------------------------------

func get_player() -> Node3D:
	return world.get(&"player") as Node3D if is_instance_valid(world) else null


func get_player_position() -> Vector3:
	if is_instance_valid(world) and world.has_method(&"get_player_position"):
		return world.call(&"get_player_position")
	return get_player().global_position if get_player() != null else Vector3.ZERO


func get_vehicle() -> Node3D:
	return world.call(&"get_player_vehicle") as Node3D if is_instance_valid(world) and world.has_method(&"get_player_vehicle") else null


func get_station() -> Node3D:
	return world.get(&"station") as Node3D if is_instance_valid(world) else null


## Node for people and things of the street.
func get_street_root() -> Node3D:
	var root: Node3D = world.get(&"world_root") as Node3D if is_instance_valid(world) else null
	return root if root != null else world as Node3D


func has_location(id: StringName) -> bool:
	return is_instance_valid(world) and world.has_method(&"has_location") and bool(world.call(&"has_location", id))


func get_location(id: StringName) -> Vector3:
	return (world.call(&"get_location", id) as Transform3D).origin if has_location(id) else Vector3.ZERO


func is_in_station() -> bool:
	return is_instance_valid(world) and world.has_method(&"is_player_in_station") and bool(world.call(&"is_player_in_station"))


## True when a small scene may start: on foot, no screen, no mission, the game is not paused.
func is_calm() -> bool:
	return UIManager.get_top_screen() == &"" and not get_tree().paused and not MissionManager.has_active_mission() and get_vehicle() == null


## Height of the ground at a place (NAN = nothing is loaded there).
func ground_at(at: Vector3, from_above: float = 30.0) -> float:
	var root: Node3D = get_street_root()
	if root == null or not root.is_inside_tree():
		return NAN
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(at.x, at.y + from_above, at.z), Vector3(at.x, at.y - 30.0, at.z), Constants.PHYSICS_LAYER_WORLD)
	var hit: Dictionary = root.get_world_3d().direct_space_state.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else NAN


## A free place for a man near [param at]: solid ground at street height, room for his body. Vector3.INF = none (the
## street is not loaded, or it is full).
func find_free_spot(at: Vector3, radius_m: float = 9.0) -> Vector3:
	var root: Node3D = get_street_root()
	if root == null or not root.is_inside_tree():
		return Vector3.INF
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = BODY_HEIGHT
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES | Constants.PHYSICS_LAYER_CHARACTERS
	var street_y: float = CityPlan.ground_height(at.x, at.z)
	for step: int in FREE_SPOT_TRIES:
		var ring: float = radius_m * sqrt(float(step) / float(FREE_SPOT_TRIES))
		var offset: Vector3 = Vector3(cos(float(step) * GOLDEN_ANGLE), 0.0, sin(float(step) * GOLDEN_ANGLE)) * ring
		var y: float = ground_at(at + offset)
		if is_nan(y) or absf(y - street_y) > STREET_STEP_M:
			continue
		var place: Vector3 = Vector3(at.x + offset.x, y, at.z + offset.z)
		query.transform = Transform3D(Basis.IDENTITY, place + Vector3.UP * (BODY_HEIGHT * 0.5 + 0.12))
		if space.intersect_shape(query, 1).is_empty():
			return place
	return Vector3.INF


# --- screens ---------------------------------------------------------------------------------------

## Opens a station screen now. [param args] are set as properties before it opens. Null = something else is open.
func open_screen(id: StringName, args: Dictionary = {}) -> StationScreen:
	if screen != null:
		return null
	var made: StationScreen = StationScreens.make(id)
	if made == null:
		return null
	made.world = world
	for key: Variant in args:
		made.set(StringName(str(key)), args[key])
	add_child(made)
	if not made.open():
		made.queue_free()
		return null
	screen = made
	made.closed.connect(_on_screen_closed.bind(id, made))
	made.screen_requested.connect(queue_screen)
	made.map_point_requested.connect(show_on_map)
	made.tablet_requested.connect(open_tablet)
	screen_opened.emit(id, made)
	return made


## Opens a screen as soon as nothing else is open.
func queue_screen(id: StringName, args: Dictionary = {}) -> void:
	_queue.append({"id": id, "args": args})


func _on_screen_closed(id: StringName, closed_screen: StationScreen) -> void:
	if screen == closed_screen:
		screen = null
	closed_screen.queue_free()
	screen_closed.emit(id)


func _on_interrogation_requested(talk: Interrogation, record_id: int) -> void:
	queue_screen(&"interrogation", {"talk": talk, "record_id": record_id})


## Sets the waypoint and opens the tablet's map.
func show_on_map(at: Vector3) -> void:
	var tablet: Node = get_tree().get_first_node_in_group(Tablet.GROUP)
	if tablet != null:
		tablet.call(&"show_map_point", at)


## Opens the tablet on a tab (the academy's folder on the office desk opens the officers).
func open_tablet(tab_id: StringName) -> void:
	var tablet: Node = get_tree().get_first_node_in_group(Tablet.GROUP)
	if tablet != null:
		tablet.call(&"open", tab_id)


func _process(delta: float) -> void:
	if not _queue.is_empty() and screen == null and UIManager.get_top_screen() == &"" and not get_tree().paused:
		var next: Dictionary = _queue.pop_front()
		open_screen(next["id"], next["args"])
	_check_ceremony(delta)


## A promotion waits for the player to walk into the station.
func _check_ceremony(delta: float) -> void:
	if not RankSystem.has_pending_ceremony() or not is_in_station() or not is_calm() or screen != null or not _queue.is_empty():
		_in_station_s = 0.0
		return
	_in_station_s += delta
	if _in_station_s >= CEREMONY_DELAY_S:
		_in_station_s = 0.0
		open_ceremony()


## The ceremony of the oldest promotion that was not celebrated yet.
func open_ceremony() -> StationScreen:
	if not RankSystem.has_pending_ceremony():
		return null
	var shown: StationScreen = open_screen(&"ceremony", {"rank": RankSystem.pending_ceremonies[0]})
	if shown != null:
		RankSystem.pop_pending_ceremony()
		StationOps.wardrobe.changed.emit()
	return shown


# --- the player's look -----------------------------------------------------------------------------

## Dresses the player's model in what he wears and gives him his badge of rank. While a ceremony waits he still has the old one.
func apply_wardrobe() -> void:
	var player: Node3D = get_player()
	if player == null or not player.get(&"model") is HumanModel:
		return
	var model: HumanModel = player.get(&"model")
	var look: HumanLook = (player.get(&"look") as HumanLook).duplicate() as HumanLook
	StationOps.wardrobe.apply_to_look(look, get_badge_rank())
	look.medals = WardrobeMedals.get_colors(StationOps.get_medals()) if look.gold_trim else PackedColorArray()
	player.set(&"look", look)
	model.build(look)


## The rank on his shoulders: the last one that was celebrated.
static func get_badge_rank() -> int:
	return RankSystem.pending_ceremonies[0] - 1 if RankSystem.has_pending_ceremony() else RankSystem.rank

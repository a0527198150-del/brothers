class_name WorldPeople
extends Node3D
## The people who are always there: the partners Rafi and Meir (AI Partners), Raam the dog, Buddy in the garage and
## Shalom at his desk (StagePersons). GameWorld builds it; MissionStage borrows them for a mission and gives them back.
## Rafi walks with the player from the first day, Meir and Raam wait in the station until they are called (radio:
## "join me") or a mission brings them. A partner who follows and is left behind appears again behind the player, never
## where the camera looks. In an open fist fight near the player they join by themselves: each takes one man.

const RAFI: StringName = &"rafi"
const MEIR: StringName = &"meir"
const BUDDY: StringName = &"buddy"
const SHALOM: StringName = &"shalom"
const RAAM: StringName = &"raam"
const CATCH_UP_M: float = 20.0
const CATCH_UP_STUCK_M: float = 8.0
const CATCH_UP_STUCK_S: float = 5.0
const CHECK_S: float = 0.5
const HELP_M: float = 14.0
const HELP_ORDERS: Array[StringName] = [Partner.ORDER_FOLLOW, Partner.ORDER_WAIT_SIGNAL]
const BEHIND_M: float = 4.0
const NAME_HEIGHT_M: float = 0.32
const TALK_RANGE_M: float = 2.6
const CHAT_LINES: int = 4
const CHAT_KEY: String = "STAGE_CHAT_%s_%d"

var world: GameWorld = null
var rafi: Partner = null
var meir: Partner = null
var buddy: StagePerson = null
var shalom: StagePerson = null
var raam: StageDog = null

var _talk_points: Dictionary[StringName, Interactable] = {}
var _orders_before: Dictionary[StringName, StringName] = {}
var _far_s: Dictionary[StringName, float] = {}
var _check_s: float = 0.0
var _chat_index: Dictionary[StringName, int] = {}


## Builds everybody at his place in the station.
func setup(game_world: GameWorld) -> void:
	world = game_world
	var station: StationBuilding = world.station
	var start: Vector3 = station.get_player_start().origin
	rafi = _make_partner(RAFI, station.get_spot(StationBuilding.SPOT_RAFI), start, Partner.ORDER_FOLLOW)
	meir = _make_partner(MEIR, station.get_spot(StationBuilding.SPOT_MEIR), station.get_room_point(StationBuilding.ROOM_STAFF), Partner.ORDER_HOLD)
	buddy = _make_person(BUDDY, BUDDY, station.get_spot(StationBuilding.SPOT_BUDDY), station.get_room_point(StationBuilding.ROOM_GARAGE))
	shalom = _make_person(SHALOM, &"dispatch", station.get_spot(StationBuilding.SPOT_SHALOM), station.get_room_point(StationBuilding.ROOM_LOBBY))
	raam = StageDog.new()
	raam.name = "Raam"
	add_child(raam)
	raam.leader = meir
	raam.place_at(Transform3D(Basis.IDENTITY, meir.global_position + Vector3(0.9, 0.0, 0.5)))


func _make_partner(id: StringName, at: Vector3, look_to: Vector3, first_order: StringName) -> Partner:
	var partner: Partner = ActorFactory.spawn_partner(id, self, at + Vector3.UP * 0.2)
	partner.name = String(id).capitalize()
	partner.look_at_point(look_to)
	partner.model.rotation.y = atan2(-(look_to.x - at.x), -(look_to.z - at.z))
	partner.give_order(first_order, at)
	var point: Interactable = Interactable.new()
	point.name = "Talk"
	point.kind = Interactable.KIND_TALK
	point.prompt_key = "STAGE_PROMPT_TALK"
	point.range_m = TALK_RANGE_M
	point.position.y = 1.0
	point.target = partner
	point.enabled = false
	partner.add_child(point)
	_talk_points[id] = point
	partner.add_child(StagePerson.make_name_tag(partner.profile.name_key, partner.profile.look.height_m + NAME_HEIGHT_M))
	return partner


func _make_person(id: StringName, character: StringName, at: Vector3, look_to: Vector3) -> StagePerson:
	var person: StagePerson = StagePerson.new()
	person.setup(id, character)
	person.name = String(id).capitalize()
	person.position = at + Vector3.UP * 0.2
	add_child(person)
	person.face_point(look_to)
	person.model.rotation.y = atan2(-(look_to.x - at.x), -(look_to.z - at.z))
	_talk_points[id] = person.talk_point
	return person


## The node of one of them, null for anybody else. &"dispatch" is Shalom.
func get_person(id: StringName) -> Node3D:
	match id:
		RAFI:
			return rafi
		MEIR:
			return meir
		BUDDY:
			return buddy
		SHALOM, &"dispatch":
			return shalom
		RAAM:
			return raam
	return null


## The id of a node (&"" when it is none of them).
func id_of(node: Node3D) -> StringName:
	for id: StringName in [RAFI, MEIR, BUDDY, SHALOM, RAAM]:
		if get_person(id) == node:
			return id
	return &""


## The point E talks to (null for the dog).
func get_talk_point(id: StringName) -> Interactable:
	return _talk_points.get(id, null)


func set_talk_enabled(id: StringName, on: bool) -> void:
	if id == &"dispatch":
		id = SHALOM
	if _talk_points.has(id):
		_talk_points[id].enabled = on


func is_talk_enabled(id: StringName) -> bool:
	return _talk_points.has(id) and _talk_points[id].enabled


## Everybody can be talked to in free patrol (MissionOffers decides what a talk with them does).
func set_all_talk_enabled(on: bool) -> void:
	for id: StringName in _talk_points.keys():
		_talk_points[id].enabled = on


## A small line of a talk without a mission; another one every time.
func chat(id: StringName) -> void:
	var index: int = int(_chat_index.get(id, 0)) % CHAT_LINES + 1
	_chat_index[id] = index
	RadioSystem.say(&"dispatch" if id == SHALOM else id, CHAT_KEY % [String(id).to_upper(), index], RadioSystem.PRIORITY_CHATTER, {}, RadioSystem.CHANNEL_VOICE)


# --- Missions borrow them ----------------------------------------------------------------------------------------------------

## The mission gives one of them back: partners do what they did before, the station people go to their places.
func release(id: StringName) -> void:
	set_talk_enabled(id, false)
	match id:
		RAFI:
			rafi.give_order(Partner.ORDER_FOLLOW)
		MEIR:
			_send_home(meir)
		RAAM:
			raam.follow(meir)
		BUDDY, SHALOM, &"dispatch":
			var person: StagePerson = get_person(id) as StagePerson
			var is_buddy: bool = id == BUDDY
			var station: StationBuilding = world.station
			var at: Vector3 = station.get_spot(StationBuilding.SPOT_BUDDY if is_buddy else StationBuilding.SPOT_SHALOM)
			var look_to: Vector3 = station.get_room_point(StationBuilding.ROOM_GARAGE if is_buddy else StationBuilding.ROOM_LOBBY)
			if person.global_position.distance_to(at) > 1.0:
				person.place_at(Transform3D(Basis.IDENTITY, at))
			person.look_target = null
			person.set_stage_pose(&"stand")
			person.face_point(look_to)


func release_all() -> void:
	for id: StringName in [RAFI, MEIR, RAAM]:
		if get_person(id) is Partner and (get_person(id) as Partner).order != (Partner.ORDER_FOLLOW if id == RAFI else Partner.ORDER_HOLD):
			release(id)


## Meir stays with the player when he is near him after a mission, else he is back at the station.
func _send_home(partner: Partner) -> void:
	var station: StationBuilding = world.station
	if partner.vehicle != null or partner.global_position.distance_to(world.get_player_position()) < CATCH_UP_M:
		partner.give_order(Partner.ORDER_FOLLOW)
		return
	var at: Vector3 = station.get_spot(StationBuilding.SPOT_MEIR)
	partner.place_at(Transform3D(Basis.IDENTITY, at))
	partner.look_at_point(station.get_room_point(StationBuilding.ROOM_STAFF))
	partner.give_order(Partner.ORDER_HOLD, at)


## Orders and places of the partners for a checkpoint (JSON-safe).
func capture_orders() -> Dictionary:
	var state: Dictionary = {}
	for partner: Partner in [rafi, meir]:
		var p: Vector3 = partner.global_position
		var o: Vector3 = partner.order_position
		state[String(partner.partner_id)] = {"order": String(partner.order), "at": [p.x, p.y, p.z], "to": [o.x, o.y, o.z],
			"facing": atan2(-partner.get_facing().x, -partner.get_facing().z), "riding": partner.vehicle != null}
	var d: Vector3 = raam.global_position
	state[String(RAAM)] = {"stays": raam.mode == StageDog.Mode.STAY, "at": [d.x, d.y, d.z], "with_player": raam.leader == world.player}
	return state


func apply_orders(state: Dictionary) -> void:
	var dog: Dictionary = state.get(String(RAAM), {}) as Dictionary
	if not dog.is_empty():
		raam.follow(world.player if bool(dog.get("with_player", false)) else meir)
		raam.place_at(Transform3D(Basis.IDENTITY, _vector(dog["at"])))
		if bool(dog.get("stays", false)):
			raam.stay()
	for partner: Partner in [rafi, meir]:
		var saved: Dictionary = state.get(String(partner.partner_id), {}) as Dictionary
		if saved.is_empty() or bool(saved.get("riding", false)) and world.driving:
			continue
		var order_id: StringName = StringName(str(saved["order"]))
		if order_id != Partner.ORDER_FOLLOW and order_id != Partner.ORDER_BOARD:
			partner.place_at(Transform3D(Basis(Vector3.UP, float(saved.get("facing", 0.0))), _vector(saved["at"])))
			partner.give_order(order_id if order_id in [Partner.ORDER_HOLD, Partner.ORDER_WAIT_SIGNAL, Partner.ORDER_GUARD] else Partner.ORDER_HOLD,
				_vector(saved["to"]))
		else:
			partner.give_order(Partner.ORDER_FOLLOW)


static func _vector(value: Variant) -> Vector3:
	var list: Array = value as Array
	return Vector3(float(list[0]), float(list[1]), float(list[2])) if list != null and list.size() == 3 else Vector3.ZERO


## Partners (and the dog) who follow the player stand round a point at once.
func gather(point: Vector3) -> void:
	var side: float = -1.0
	for partner: Partner in [rafi, meir]:
		if partner.order == Partner.ORDER_FOLLOW and partner.vehicle == null:
			partner.place_at(Transform3D(Basis(Vector3.UP, world.player.get_view_yaw()), _free_spot(point, side)))
			side = 1.0
	if raam.is_following() and (raam.leader == world.player or raam.leader is Partner and (raam.leader as Partner).order == Partner.ORDER_FOLLOW):
		raam.place_at(Transform3D(Basis.IDENTITY, raam.leader.global_position + Vector3(0.8, 0.0, 0.3) if raam.leader != null else point))


## A free place near a point, on one side of it.
func _free_spot(point: Vector3, side: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var back: Vector3 = Basis(Vector3.UP, world.player.get_view_yaw()) * Vector3(side * 1.0, 0.0, 1.0).normalized()
	for turn_deg: float in [0.0, 40.0, -40.0, 80.0, -80.0, 130.0, -130.0, 180.0]:
		var way: Vector3 = back.rotated(Vector3.UP, deg_to_rad(turn_deg))
		var from: Vector3 = point + Vector3.UP * 0.9
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + way * 1.9, Constants.PHYSICS_LAYER_WORLD)
		if space.intersect_ray(query).is_empty():
			return point + way * 1.4
	return point


# --- Nobody is left behind --------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_check_s -= delta
	if _check_s > 0.0 or world == null or world.driving:
		return
	_check_s = CHECK_S
	_help_in_fights()
	for partner: Partner in [rafi, meir]:
		_check_partner(partner)


## Somebody fights the officer with his hands: partners who are near and have nothing else to do bring him down.
func _help_in_fights() -> void:
	var taken: Array[Node3D] = []
	for partner: Partner in [rafi, meir]:
		if partner.order == Partner.ORDER_ARREST and partner.order_target != null and is_instance_valid(partner.order_target):
			taken.append(partner.order_target)
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		var fighter: Suspect = node as Suspect
		if fighter == null or fighter.mode != Suspect.Mode.FIGHT or not fighter.is_at_large() or bool(fighter.config.get("armed", false)) \
				or taken.has(fighter) or fighter.global_position.distance_to(world.player.global_position) > HELP_M:
			continue
		for partner: Partner in [rafi, meir]:
			if partner.order in HELP_ORDERS and partner.hit_left_s <= 0.0 and partner.vehicle == null \
					and partner.global_position.distance_to(fighter.global_position) < HELP_M * 1.5:
				partner.give_order(Partner.ORDER_ARREST, fighter.global_position, fighter)
				taken.append(fighter)
				break


func _check_partner(partner: Partner) -> void:
	var id: StringName = partner.partner_id
	if partner.order != Partner.ORDER_FOLLOW or partner.vehicle != null or partner.hit_left_s > 0.0:
		_far_s[id] = 0.0
		return
	var distance: float = partner.global_position.distance_to(world.player.global_position)
	_far_s[id] = float(_far_s.get(id, 0.0)) + CHECK_S if distance > CATCH_UP_STUCK_M else 0.0
	if distance < CATCH_UP_M and float(_far_s[id]) < CATCH_UP_STUCK_S:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	var is_seen: bool = camera != null and camera.is_position_in_frustum(partner.global_position + Vector3.UP) \
			and camera.global_position.distance_to(partner.global_position) < 40.0
	if is_seen and distance < CATCH_UP_M * 2.0:
		return
	var back: Vector3 = Basis(Vector3.UP, world.player.get_view_yaw()) * Vector3(partner.profile.follow_side * 0.5, 0.0, 1.0).normalized()
	var from: Vector3 = world.player.global_position + Vector3.UP * 0.9
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + back * BEHIND_M, Constants.PHYSICS_LAYER_WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var room: float = BEHIND_M if hit.is_empty() else maxf(from.distance_to(hit["position"] as Vector3) - 0.5, 0.0)
	if room < 1.0:
		return
	_far_s[id] = 0.0
	partner.place_at(Transform3D(Basis(Vector3.UP, world.player.get_view_yaw()), world.player.global_position + back * room))

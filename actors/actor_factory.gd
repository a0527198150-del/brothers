class_name ActorFactory
extends RefCounted
## Spawns the AI actors for GameWorld and missions (AGENT_BRIEF "game world contract":
## GameWorld.spawn_suspect(config) and GameWorld.spawn_partner(id) call these), and links the player
## and the police car to them (the groups the AI reads, partners getting in and out with the player).

const SUSPECT_SCENE: PackedScene = preload("res://actors/criminals/suspect.tscn")
const PARTNER_SCENE: PackedScene = preload("res://actors/officers/partner.tscn")
const GANG_KID_SCENE: PackedScene = preload("res://actors/kids/gang_kid.tscn")
const PLAYER_GROUP: StringName = &"player"
const POLICE_VEHICLES_GROUP: StringName = &"police_vehicle"


## A suspect from [param config] (SuspectConfig keys: archetype, armed, may_shoot, courage,
## preferred_flight, home_district, position, yaw, items, id …) added under [param parent].
static func spawn_suspect(config: Dictionary, parent: Node) -> Suspect:
	_link_world_if_needed(parent)
	var suspect: Suspect = SUSPECT_SCENE.instantiate() as Suspect
	suspect.setup(config)
	parent.add_child(suspect)
	return suspect


## A partner: &"rafi", &"meir" or a recruited officer id (e.g. &"officer_3"), at [param at].
static func spawn_partner(id: StringName, parent: Node, at: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> Partner:
	_link_world_if_needed(parent)
	var partner: Partner = PARTNER_SCENE.instantiate() as Partner
	partner.setup(id)
	partner.position = at
	partner.rotation.y = yaw
	parent.add_child(partner)
	return partner


## A gang kid at [param at]; after a talk he walks to [param home] (parents or the club).
static func spawn_gang_kid(parent: Node, at: Vector3, district: int = -1, home: Vector3 = Vector3.ZERO, look_seed: int = 7) -> KidBrain:
	_link_world_if_needed(parent)
	var kid: KidBrain = GANG_KID_SCENE.instantiate() as KidBrain
	kid.position = at
	kid.home_district = district
	kid.home_position = home
	kid.look_seed = look_seed
	parent.add_child(kid)
	return kid


## Puts the player in the group the AI looks for (suspects run from him, partners follow him).
static func register_player(player: Node3D) -> void:
	if player != null and not player.is_in_group(PLAYER_GROUP):
		player.add_to_group(PLAYER_GROUP)


## Links a GameWorld-like node (property "player", optional "world_root") to the AI: its player and the
## police cars under it go into the groups the AI reads. Safe to call again.
static func link_world(world: Node) -> void:
	if world == null:
		return
	var player: Variant = world.get(&"player")
	if player is Node3D:
		register_player(player as Node3D)
	var root: Node = world
	var world_root: Variant = world.get(&"world_root")
	if world_root is Node:
		root = world_root as Node
	for node: Node in root.find_children("*", "VehicleBody3D", true, false):
		if node is DrivableVehicle and (node as DrivableVehicle).spec.is_police():
			register_police_car(node as Node3D)


## The nearest node at or above [param node] whose "player" property holds a Node3D (GameWorld), or null.
static func find_world_above(node: Node) -> Node:
	while node != null:
		if node.get(&"player") is Node3D:
			return node
		node = node.get_parent()
	return null


## Before the first actor of a world is added: links that world if nobody did (no player in the group yet),
## so the AI works even when the world does not list the AIWorldLink extension.
static func _link_world_if_needed(parent: Node) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if parent.get_tree().get_first_node_in_group(PLAYER_GROUP) != null:
		return
	link_world(find_world_above(parent))


## Puts a police car in the group the AI uses (rear door, kids' lookout, transport order).
static func register_police_car(car: Node3D) -> void:
	if car != null and not car.is_in_group(POLICE_VEHICLES_GROUP):
		car.add_to_group(POLICE_VEHICLES_GROUP)


## The player got into [param vehicle]: following partners get in too.
static func partners_board(tree: SceneTree, vehicle: Node3D) -> void:
	for node: Node in tree.get_nodes_in_group(Partner.PARTNERS_GROUP):
		var partner: Partner = node as Partner
		if partner != null:
			partner.board_vehicle(vehicle)


## The player got out: riding partners get out and follow.
static func partners_leave(tree: SceneTree) -> void:
	for node: Node in tree.get_nodes_in_group(Partner.PARTNERS_GROUP):
		var partner: Partner = node as Partner
		if partner != null:
			partner.leave_vehicle()

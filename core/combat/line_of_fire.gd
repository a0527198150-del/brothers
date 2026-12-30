class_name LineOfFire
extends RefCounted
## Who stands in the way of a shot (partE §1.7). One check for the player, partners and enemies:
## kids (KidSafety, always, also past the target), adults who are not part of it (group "civilians"), police
## (groups "police_officers", "player", "station_people"), suspects who gave up, and NoShootZones.

const CLEAR: StringName = &""
const KID: StringName = &"kid"
const CIVILIAN: StringName = &"civilian"
const OFFICER: StringName = &"officer"
const SURRENDERED: StringName = &"surrendered"
const ZONE: StringName = &"zone"

const CIVILIANS_GROUP: StringName = &"civilians"
const OFFICERS_GROUP: StringName = &"police_officers"
const PLAYER_GROUP: StringName = &"player"
const STATION_GROUP: StringName = &"station_people"
const SUSPECTS_GROUP: StringName = &"suspects"
const CHEST_M: float = 1.1
## Free space round the line for grown-ups: at the muzzle, per metre, and how far past the hit it is checked.
const ADULT_RADIUS_M: float = 0.45
const ADULT_SPREAD_PER_M: float = 0.012
const ADULT_PAST_M: float = 5.0
## Nobody farther than this from the shooter is looked at.
const CHECK_RANGE_M: float = 90.0


## Why a shot from [param from] to [param to] must not be fired, or CLEAR. [param shooter] and
## [param target] are not in their own way. [param check_civilians] false = only kids and zones.
static func get_blocker(from: Vector3, to: Vector3, shooter: Node3D, target: Node3D = null,
		check_adults: bool = true, tree: SceneTree = null) -> StringName:
	var scene_tree: SceneTree = tree if tree != null else Engine.get_main_loop() as SceneTree
	if scene_tree == null:
		return CLEAR
	if KidSafety.is_kid_in_line(from, to, KidSafety.LINE_RADIUS_M, KidSafety.EXTRA_PAST_TARGET_M, scene_tree):
		return KID
	if NoShootZone.find_on_line(from, to, scene_tree) != null:
		return ZONE
	if not check_adults:
		return CLEAR
	if _group_in_line(scene_tree, CIVILIANS_GROUP, from, to, shooter, target):
		return CIVILIAN
	if _group_in_line(scene_tree, STATION_GROUP, from, to, shooter, target) \
			or _group_in_line(scene_tree, OFFICERS_GROUP, from, to, shooter, target) \
			or _group_in_line(scene_tree, PLAYER_GROUP, from, to, shooter, target):
		return OFFICER
	return CLEAR


## Reasons that hold for a suspect who fires at the police: kids, zones and passers-by (he never fires through
## them), not the officers he aims at.
static func get_enemy_blocker(from: Vector3, to: Vector3, shooter: Node3D, target: Node3D) -> StringName:
	var scene_tree: SceneTree = Engine.get_main_loop() as SceneTree
	if scene_tree == null:
		return CLEAR
	if KidSafety.is_kid_in_line(from, to, KidSafety.LINE_RADIUS_M, KidSafety.EXTRA_PAST_TARGET_M, scene_tree):
		return KID
	if NoShootZone.find_on_line(from, to, scene_tree) != null:
		return ZONE
	if _group_in_line(scene_tree, CIVILIANS_GROUP, from, to, shooter, target):
		return CIVILIAN
	return CLEAR


## Text key of the sign for [param reason].
static func get_reason_key(reason: StringName) -> String:
	match reason:
		KID:
			return "COMBAT_BLOCKED_KID"
		CIVILIAN:
			return "COMBAT_BLOCKED_CIVILIAN"
		OFFICER:
			return "COMBAT_BLOCKED_OFFICER"
		SURRENDERED:
			return "COMBAT_BLOCKED_SURRENDERED"
		ZONE:
			return "COMBAT_BLOCKED_ZONE"
		&"allowed":
			return "COMBAT_BLOCKED_NOT_ALLOWED"
		&"stun_people":
			return "COMBAT_BLOCKED_STUN"
	return ""


static func _group_in_line(tree: SceneTree, group: StringName, from: Vector3, to: Vector3, shooter: Node3D,
		target: Node3D) -> bool:
	for node: Node in tree.get_nodes_in_group(group):
		var person: Node3D = node as Node3D
		if person == null or person == shooter or person == target or not person.is_inside_tree():
			continue
		if person.process_mode == Node.PROCESS_MODE_DISABLED or not person.is_visible_in_tree():
			continue
		var at: Vector3 = person.global_position
		if at.distance_squared_to(from) > CHECK_RANGE_M * CHECK_RANGE_M:
			continue
		if is_near_line(at, from, to):
			return true
	return false


## True when a grown-up standing at [param feet] is inside the tube round the line (his whole height counts).
static func is_near_line(feet: Vector3, from: Vector3, to: Vector3) -> bool:
	var flat: Vector2 = Vector2(to.x - from.x, to.z - from.z)
	var length: float = flat.length()
	if length < 0.001:
		return false
	var direction: Vector2 = flat / length
	var offset: Vector2 = Vector2(feet.x - from.x, feet.z - from.z)
	var along: float = offset.dot(direction)
	if along < 0.2 or along > length + ADULT_PAST_M:
		return false
	var side: float = absf(offset.x * direction.y - offset.y * direction.x)
	if side > ADULT_RADIUS_M + along * ADULT_SPREAD_PER_M:
		return false
	var line_y: float = lerpf(from.y, to.y, along / length)
	return line_y > feet.y - 0.4 and line_y < feet.y + 2.2

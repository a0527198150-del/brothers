class_name GrenadeRules
extends RefCounted
## When a grenade must not be thrown (partE §7.2): a stun grenade never near passers-by, kids, or a place where
## nobody shoots; smoke only not next to kids. &"" = go.

const STUN_PEOPLE_MARGIN_M: float = 3.0


static func why_not(kind: StringName, landing: Vector3, radius: float) -> StringName:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return LineOfFire.CLEAR
	for point: Vector3 in KidSafety.get_kid_points(tree):
		if point.distance_to(landing) <= maxf(radius, 6.0) + STUN_PEOPLE_MARGIN_M * 2.0:
			return LineOfFire.KID
	if kind != GearCatalog.STUN:
		return LineOfFire.CLEAR
	var zone: NoShootZone = NoShootZone.find_at(landing, tree)
	if zone != null:
		return LineOfFire.ZONE
	for group: StringName in [LineOfFire.CIVILIANS_GROUP, LineOfFire.STATION_GROUP]:
		for node: Node in tree.get_nodes_in_group(group):
			var person: Node3D = node as Node3D
			if person != null and person.is_visible_in_tree() and person.global_position.distance_to(landing) <= radius + STUN_PEOPLE_MARGIN_M:
				return &"stun_people"
	return LineOfFire.CLEAR

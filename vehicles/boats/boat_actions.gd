class_name BoatActions
extends RefCounted
## What E does at the helm of a boat right now, best first: throw the life ring to a swimmer, fish a floating thing
## out, jump to the boat alongside, take a boat in tow / cast it off, tie up at a mooring, step on the quay, leave the
## wheel and walk on deck. The link shows the prompt and runs [method perform]; missions and tests may call it too.

const NONE: StringName = &""
const RING: StringName = &"ring"
const PICK_UP: StringName = &"pick_up"
const BOARD: StringName = &"board"
const TOW: StringName = &"tow"
const CAST_OFF: StringName = &"cast_off"
const MOOR: StringName = &"moor"
const ASHORE: StringName = &"ashore"
const DECK: StringName = &"deck"
const PROMPTS: Dictionary[StringName, String] = {
	RING: "BOAT_PROMPT_RING", PICK_UP: "BOAT_PROMPT_PICK_UP", BOARD: "BOAT_PROMPT_BOARD", TOW: "BOAT_PROMPT_TOW",
	CAST_OFF: "BOAT_PROMPT_CAST_OFF", MOOR: "BOAT_PROMPT_MOOR", ASHORE: "BOAT_PROMPT_ASHORE", DECK: "BOAT_PROMPT_DECK",
}
const RING_RANGE_M: float = 15.0
const RING_MAX_KMH: float = 14.0
const PICK_MAX_KMH: float = 10.0
const TOW_RANGE_M: float = 16.0
const TOW_MAX_KMH: float = 7.0
const ASHORE_MAX_KMH: float = 6.0
const ASHORE_REACH_M: float = 2.2
const DECK_MAX_KMH: float = 12.0
const SHORE_UP_M: float = 3.4


## The action E would do on [param boat] now: {id, target}.
static func find(boat: Boat) -> Dictionary:
	var speed: float = absf(boat.get_speed_kmh())
	var tree: SceneTree = boat.get_tree()
	if boat.spec.has_life_ring and speed < RING_MAX_KMH:
		var swimmer: Swimmer = _nearest(tree, Swimmer.GROUP, boat, RING_RANGE_M, func(n: Node) -> bool: return (n as Swimmer).state == Swimmer.State.WAITING) as Swimmer
		if swimmer != null and not _ring_out(boat):
			return {"id": RING, "target": swimmer}
	if speed < PICK_MAX_KMH:
		var thing: FloatingObject = _nearest(tree, FloatingObject.GROUP, boat, FloatingObject.PICK_RANGE_M + boat.spec.beam_m * 0.5, func(n: Node) -> bool: return (n as FloatingObject).can_pick_up) as FloatingObject
		if thing != null:
			return {"id": PICK_UP, "target": thing}
	var other: Boat = BoatBoarding.find_target(boat)
	if other != null and other.tow_rope == null and not other.has_meta(&"tow_wanted"):
		return {"id": BOARD, "target": other}
	if boat.tow_rope != null:
		if speed < TOW_MAX_KMH:
			return {"id": CAST_OFF, "target": boat.tow_rope}
	elif boat.spec.has_tow_bar and speed < TOW_MAX_KMH:
		var drifting: Boat = _nearest(tree, Boat.GROUP, boat, TOW_RANGE_M, func(n: Node) -> bool: return n != boat and needs_tow(n as Boat)) as Boat
		if drifting != null:
			return {"id": TOW, "target": drifting}
	if boat.mooring != null:
		return {"id": ASHORE, "target": boat.mooring}
	var m: Mooring = boat.find_mooring()
	if m != null:
		return {"id": MOOR, "target": m}
	if speed < ASHORE_MAX_KMH:
		var shore: Vector3 = find_shore(boat)
		if shore.is_finite():
			return {"id": ASHORE, "target": null, "point": shore}
	if speed < DECK_MAX_KMH:
		return {"id": DECK, "target": boat}
	return {"id": NONE, "target": null}


## A boat that can't move by itself (dead engine, nobody at the wheel) or that a mission wants towed
## (meta "tow_wanted").
static func needs_tow(b: Boat) -> bool:
	return b != null and b.tow_rope == null and b.mooring == null and (b.engine_dead or b.has_meta(&"tow_wanted"))


## Solid ground beside the boat one can step on (quay, pier, pontoon), or Vector3.INF.
static func find_shore(boat: Boat) -> Vector3:
	var space: PhysicsDirectSpaceState3D = boat.get_world_3d().direct_space_state
	for side: float in [1.0, -1.0]:
		for z: float in [boat.spec.helm.z, 0.0, -boat.spec.length_m * 0.3]:
			var out: Vector3 = boat.to_global(Vector3(side * (boat.spec.beam_m * 0.5 + ASHORE_REACH_M), 0.0, z))
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(out + Vector3.UP * (SHORE_UP_M + 0.6),
					out + Vector3.DOWN * 0.6, Constants.PHYSICS_LAYER_WORLD)
			var hit: Dictionary = space.intersect_ray(query)
			if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.7:
				return hit["position"]
	return Vector3.INF


static func _ring_out(boat: Boat) -> bool:
	for child: Node in boat.get_parent().get_children():
		if child is LifeRing and (child as LifeRing).boat == boat:
			return true
	return false


static func _nearest(tree: SceneTree, group: StringName, boat: Boat, reach: float, ok: Callable) -> Node3D:
	var best: Node3D = null
	var best_d: float = reach
	for node: Node in tree.get_nodes_in_group(group):
		var n: Node3D = node as Node3D
		if n == null or not ok.call(n):
			continue
		var d: float = Vector2(n.global_position.x - boat.global_position.x, n.global_position.z - boat.global_position.z).length()
		if d < best_d:
			best_d = d
			best = n
	return best

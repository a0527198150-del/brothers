class_name StageWays
extends RefCounted
## Ways for the game's people where steering alone gets lost: round shelves, through doors, from room to room. MissionStage
## gives ask() to AISteering.way_finder, so partners, guards, suspects and residents all use it. Only short ways, only when
## something stands on the straight line, and a search is spread over some frames (an old processor): CELLS_PER_TICK cells
## a tick, one search at a time.

const NEAR_M: float = 1.5
const FAR_M: float = 48.0
const MAX_CELLS: int = 2600
const CELLS_PER_TICK: int = 40
const MAX_WAITING: int = 8
const DOORS_S: float = 0.7
const DOORS_GROUP: StringName = &"landmark_doors"
const BODY_HALF_M: float = 0.3
const CHEST_M: float = 0.9
const REACH_M: float = 1.0
const SIGHT_MASK: int = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES

## Searches done so far (tests).
var searches: int = 0

var _world: Node3D = null
var _doors_s: float = 0.0
## {steering: WeakRef, from: Vector3, goal: Vector3}
var _waiting: Array[Dictionary] = []
var _grid: WalkGrid = null


func _init(world: Node3D) -> void:
	_world = world
	AISteering.way_finder = ask


## Gives the hook back (the world goes).
func release() -> void:
	_waiting.clear()
	_grid = null
	# A new world (a loaded game) may have taken the hook over already.
	if AISteering.way_finder.get_object() == self:
		AISteering.way_finder = Callable()
		AISteering.passable = []


func tick(delta: float) -> void:
	_doors_s -= delta
	if _doors_s <= 0.0:
		_doors_s = DOORS_S
		AISteering.passable = get_open_doors(_world.get_tree())
	_search()


## Leaves of the doors that open for people (LandmarkDoor: not locked, opens_for_people). [param for_player]: also those
## that only the officer opens, with E.
static func get_open_doors(tree: SceneTree, for_player: bool = false) -> Array[RID]:
	var leaves: Array[RID] = []
	for door: Node in tree.get_nodes_in_group(DOORS_GROUP):
		if bool(door.get(&"locked")) or not bool(door.get(&"usable")) or not (for_player or bool(door.get(&"opens_for_people"))):
			continue
		for leaf: Node in door.get_children():
			if leaf is AnimatableBody3D:
				leaves.append((leaf as AnimatableBody3D).get_rid())
	return leaves


## AISteering.way_finder: looks for a way when the straight one is not free.
func ask(steering: AISteering, from: Vector3, goal: Vector3) -> void:
	var flat: float = Vector2(goal.x - from.x, goal.z - from.z).length()
	if (flat < NEAR_M and absf(goal.y - from.y) < WalkGrid.SAME_FLOOR_M) or flat > FAR_M or is_straight(from, goal):
		return
	for i: int in range(_waiting.size() - 1, -1, -1):
		if (_waiting[i]["steering"] as WeakRef).get_ref() == steering:
			if i == 0 and _grid != null:
				_grid = null
			_waiting.remove_at(i)
	if _waiting.size() < MAX_WAITING:
		_waiting.append({"steering": weakref(steering), "from": from, "goal": goal})


func _search() -> void:
	if _waiting.is_empty():
		return
	var request: Dictionary = _waiting[0]
	var steering: AISteering = (request["steering"] as WeakRef).get_ref() as AISteering
	if steering == null:
		_waiting.pop_front()
		_grid = null
		return
	if _grid == null:
		_grid = WalkGrid.new(_world.get_world_3d().direct_space_state)
		_grid.max_cells = MAX_CELLS
		_grid.passable = AISteering.passable
		_grid.begin(request["from"], request["goal"], REACH_M)
		searches += 1
	if not _grid.advance(CELLS_PER_TICK):
		return
	steering.take_way(request["goal"], _grid.get_path())
	_grid = null
	_waiting.pop_front()


## Nothing in the way of a man's width.
func is_straight(from: Vector3, goal: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var side: Vector3 = (goal - from).cross(Vector3.UP).normalized() * BODY_HALF_M
	for offset: Vector3 in [Vector3.ZERO, side, -side]:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from + offset + Vector3.UP * CHEST_M, goal + offset + Vector3.UP * CHEST_M, SIGHT_MASK)
		query.exclude = AISteering.passable
		if not space.intersect_ray(query).is_empty():
			return false
	return true

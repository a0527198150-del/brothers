class_name WalkGrid
extends RefCounted
## Finds a walkable way between two points of the built world by looking at its collision only (A* over a grid that is
## tested as it goes, stairs and storeys included): used by MissionBot, by missions/tools/stage_map.gd and, for short ways
## inside buildings, by the game's people (StageWays). Steps up to STEP_UP_M are fine. A search takes 5 ms up to 0.2 s.

const CELL_M: float = 0.5
const BODY: Vector3 = Vector3(0.62, 1.1, 0.62)
const BODY_FROM_M: float = 0.42
const STEP_UP_M: float = 0.55
## A higher step than this between two cells is looked at closer (a railing beside stairs).
const STEP_TEST_M: float = 0.4
const MAX_CELLS: int = 14000
## Heights are told apart in these bands (nobody stands twice within one).
const STOREY_BAND_M: float = 1.2
const TEST_BAND_M: float = 0.2
const SAME_FLOOR_M: float = 1.3
## A cell that is just too near a wall is tried so far beside its middle: doorways and fire escapes off the grid.
const NUDGE_M: float = 0.16
const NUDGES: Array[Vector2] = [Vector2(NUDGE_M, 0.0), Vector2(-NUDGE_M, 0.0), Vector2(0.0, NUDGE_M), Vector2(0.0, -NUDGE_M)]
const DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var cell_m: float = CELL_M
## The search gives up after so many cells.
var max_cells: int = MAX_CELLS
## Bodies that are no obstacle (leaves of unlocked doors).
var passable: Array[RID] = []:
	set(value):
		passable = value
		_box.exclude = value

var _space: PhysicsDirectSpaceState3D = null
var _mask: int = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
var _box: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
## (cell x, height the step came from, cell z) -> ground height, NAN = blocked.
var _tested: Dictionary[Vector3i, float] = {}
## The same key -> how far beside the middle of the cell one stands there.
var _nudged: Dictionary[Vector3i, Vector2] = {}
## Node = (cell x, storey band, cell z) -> ground height: the same spot on two floors is two nodes.
var _ground: Dictionary[Vector3i, float] = {}
var _shift: Dictionary[Vector3i, Vector2] = {}
var _start: Vector3i = Vector3i.ZERO
var _goal: Vector3i = Vector3i.ZERO
var _to: Vector3 = Vector3.ZERO
var _near_m: float = 0.1
var _came: Dictionary[Vector3i, Vector3i] = {}
var _cost: Dictionary[Vector3i, float] = {}
var _heap: Array[Array] = []
var _found: Vector3i = Vector3i.ZERO
var _is_found: bool = false
var _looked_at: int = 0
var _is_ground_there: bool = false


func _init(space: PhysicsDirectSpaceState3D, new_cell_m: float = CELL_M) -> void:
	_space = space
	cell_m = new_cell_m
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = BODY
	_box.shape = shape
	_box.collision_mask = _mask


## Way from one point to another as corner points ([] = none). The first point is the start's neighbour, the last one the
## goal itself (or the nearest free cell to it within reach_m).
func find_path(from: Vector3, to: Vector3, reach_m: float = 1.2) -> PackedVector3Array:
	begin(from, to, reach_m)
	advance(max_cells)
	return get_path()


## The same search in slices: begin(), then advance() until it says true, then get_path().
func begin(from: Vector3, to: Vector3, reach_m: float = 1.2) -> void:
	_tested.clear()
	_nudged.clear()
	_shift.clear()
	_ground.clear()
	_start = _node(from)
	_goal = _node(to)
	_to = to
	_ground[_start] = from.y
	_came = {}
	_cost = {_start: 0.0}
	_heap = [[_guess(_start, _goal), _start]]
	_is_found = false
	_looked_at = 0
	_near_m = 0.1 if not is_nan(_height(_goal.x, _goal.z, to.y)) else reach_m


## Looks at up to [param cells] more cells. True = the search is over (found or not).
func advance(cells: int) -> bool:
	var until: int = _looked_at + cells
	while not _heap.is_empty() and _looked_at < max_cells:
		if _looked_at >= until:
			return false
		_looked_at += 1
		var cell: Vector3i = _pop(_heap)
		var height: float = _ground[cell]
		if absf(height - _to.y) < SAME_FLOOR_M and _flat(cell, _goal) * cell_m <= _near_m:
			_found = cell
			_is_found = true
			return true
		var here: float = _cost[cell]
		for direction: Vector2i in DIRECTIONS:
			var ground: float = _height(cell.x + direction.x, cell.z + direction.y, height)
			if is_nan(ground):
				continue
			if direction.x != 0 and direction.y != 0 and (is_nan(_height(cell.x + direction.x, cell.z, height)) or is_nan(_height(cell.x, cell.z + direction.y, height))):
				continue
			var next: Vector3i = Vector3i(cell.x + direction.x, _band(ground), cell.z + direction.y)
			var new_cost: float = here + (1.414 if direction.x != 0 and direction.y != 0 else 1.0)
			if new_cost < float(_cost.get(next, INF)) - 0.001:
				var beside: Vector2 = _nudged.get(_test_key(next.x, next.z, height), Vector2.ZERO)
				if (beside != Vector2.ZERO or _shift.has(cell) or absf(ground - height) > STEP_TEST_M) and not _can_pass(cell, next, height, ground, beside):
					continue
				_cost[next] = new_cost
				_came[next] = cell
				_ground[next] = ground
				if beside != Vector2.ZERO:
					_shift[next] = beside
				else:
					_shift.erase(next)
				_push(_heap, [new_cost + _guess(next, _goal) * 1.05, next])
	return true


## Corner points of the way that was found ([] = none).
func get_path() -> PackedVector3Array:
	if not _is_found:
		return PackedVector3Array()
	var cells: Array[Vector3i] = [_found]
	while cells[-1] != _start:
		cells.append(_came[cells[-1]])
	cells.reverse()
	return _corners(cells, _to)


## True when a person fits there.
func is_free_at(point: Vector3) -> bool:
	return not is_nan(_test(Vector2(point.x, point.z), point.y))


## Nothing thin (a railing) between two neighbours that don't stand in the middle of their cells or go up a step.
func _can_pass(cell: Vector3i, next: Vector3i, height: float, ground: float, beside: Vector2) -> bool:
	var shift: Vector2 = _shift.get(cell, Vector2.ZERO)
	var y: float = maxf(height, ground) + BODY_FROM_M + BODY.y * 0.5
	var from: Vector3 = Vector3(float(cell.x) * cell_m + shift.x, y, float(cell.z) * cell_m + shift.y)
	_box.transform = Transform3D(Basis.IDENTITY, from)
	_box.motion = Vector3(float(next.x) * cell_m + beside.x, y, float(next.z) * cell_m + beside.y) - from
	var share: PackedFloat32Array = _space.cast_motion(_box)
	_box.motion = Vector3.ZERO
	return share.is_empty() or share[0] > 0.99


func _corners(cells: Array[Vector3i], to: Vector3) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	var i: int = 0
	while i < cells.size() - 1:
		var next: int = i + 1
		for j: int in range(mini(cells.size() - 1, i + 60), i + 1, -1):
			if _is_line_free(cells[i], cells[j]):
				next = j
				break
		points.append(_point(cells[next]))
		i = next
	if points.is_empty() or Vector2(points[-1].x - to.x, points[-1].z - to.z).length() < cell_m * 1.5:
		if not points.is_empty():
			points.remove_at(points.size() - 1)
		points.append(to)
	return points


func _is_line_free(a: Vector3i, b: Vector3i) -> bool:
	var steps: int = maxi(absi(b.x - a.x), absi(b.z - a.z)) * 2
	var height: float = _ground.get(a, 0.0)
	for i: int in steps + 1:
		var at: Vector2 = Vector2(float(a.x), float(a.z)).lerp(Vector2(float(b.x), float(b.z)), float(i) / float(maxi(steps, 1)))
		var ground: float = _height(roundi(at.x), roundi(at.y), height)
		if is_nan(ground) or (_nudged.has(_test_key(roundi(at.x), roundi(at.y), height)) and i > 0 and i < steps):
			return false
		height = ground
	return absf(height - float(_ground.get(b, 0.0))) < STEP_UP_M


func _height(x: int, z: int, from_y: float) -> float:
	var key: Vector3i = _test_key(x, z, from_y)
	if _tested.has(key):
		return _tested[key]
	var middle: Vector2 = Vector2(float(x), float(z)) * cell_m
	var ground: float = _test(middle, from_y)
	if is_nan(ground) and _is_ground_there:
		for nudge: Vector2 in NUDGES:
			ground = _test(middle + nudge, from_y)
			if not is_nan(ground):
				_nudged[key] = nudge
				break
	if absf(ground - from_y) > STEP_UP_M + 0.1:
		ground = NAN
	_tested[key] = ground
	return ground


static func _test_key(x: int, z: int, from_y: float) -> Vector3i:
	return Vector3i(x, roundi(from_y / TEST_BAND_M), z)


## Height of the ground when a person fits there, else NAN.
func _test(at: Vector2, from_y: float) -> float:
	var top: Vector3 = Vector3(at.x, from_y + STEP_UP_M + 0.35, at.y)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * (STEP_UP_M * 2.0 + 0.7), Constants.PHYSICS_LAYER_WORLD)
	ray.exclude = passable
	var hit: Dictionary = _space.intersect_ray(ray)
	_is_ground_there = not hit.is_empty()
	if not _is_ground_there:
		return NAN
	var ground: float = (hit["position"] as Vector3).y
	_box.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, ground + BODY_FROM_M + BODY.y * 0.5, at.y))
	return ground if _space.intersect_shape(_box, 1).is_empty() else NAN


func _node(point: Vector3) -> Vector3i:
	return Vector3i(roundi(point.x / cell_m), _band(point.y), roundi(point.z / cell_m))


static func _band(height: float) -> int:
	return roundi(height / STOREY_BAND_M)


func _point(cell: Vector3i) -> Vector3:
	var shift: Vector2 = _shift.get(cell, Vector2.ZERO)
	return Vector3(float(cell.x) * cell_m + shift.x, _ground.get(cell, 0.0), float(cell.z) * cell_m + shift.y)


static func _flat(a: Vector3i, b: Vector3i) -> float:
	var dx: int = absi(a.x - b.x)
	var dz: int = absi(a.z - b.z)
	return float(maxi(dx, dz)) + 0.414 * float(mini(dx, dz))


## Other storeys cost their stairs: about 1.8 m of way for a metre up.
func _guess(a: Vector3i, b: Vector3i) -> float:
	return maxf(_flat(a, b), absf(float(a.y - b.y)) * STOREY_BAND_M * 1.8 / cell_m)


static func _push(heap: Array[Array], item: Array) -> void:
	heap.append(item)
	var i: int = heap.size() - 1
	while i > 0:
		var parent: int = (i - 1) >> 1
		if float(heap[parent][0]) <= float(item[0]):
			break
		heap[i] = heap[parent]
		i = parent
	heap[i] = item


static func _pop(heap: Array[Array]) -> Vector3i:
	var best: Vector3i = heap[0][1]
	var last: Array = heap.pop_back()
	var size: int = heap.size()
	if size > 0:
		var i: int = 0
		while true:
			var child: int = i * 2 + 1
			if child >= size:
				break
			if child + 1 < size and float(heap[child + 1][0]) < float(heap[child][0]):
				child += 1
			if float(heap[child][0]) >= float(last[0]):
				break
			heap[i] = heap[child]
			i = child
		heap[i] = last
	return best

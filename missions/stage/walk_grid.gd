class_name WalkGrid
extends RefCounted
## Finds a walkable way between two points of the built world by looking at its collision only (A* over a grid that is
## tested as it goes): used by MissionBot, by missions/tools/stage_map.gd and, for short ways inside buildings, by the
## game's people (StageWays). Steps and kerbs up to STEP_UP_M are fine. A search costs a few milliseconds up to 0.1 s.

const CELL_M: float = 0.5
const BODY: Vector3 = Vector3(0.62, 1.1, 0.62)
const BODY_FROM_M: float = 0.42
const STEP_UP_M: float = 0.55
const MAX_CELLS: int = 14000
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
## cell -> ground height, NAN = blocked.
var _ground: Dictionary[Vector2i, float] = {}
var _start: Vector2i = Vector2i.ZERO
var _goal: Vector2i = Vector2i.ZERO
var _to: Vector3 = Vector3.ZERO
var _near_m: float = 0.1
var _came: Dictionary[Vector2i, Vector2i] = {}
var _cost: Dictionary[Vector2i, float] = {}
var _heap: Array[Array] = []
var _found: Vector2i = Vector2i.ZERO
var _is_found: bool = false
var _looked_at: int = 0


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
	_ground.clear()
	_start = _cell(from)
	_goal = _cell(to)
	_to = to
	_ground[_start] = from.y
	_came = {}
	_cost = {_start: 0.0}
	_heap = [[_guess(_start, _goal), _start]]
	_is_found = false
	_looked_at = 0
	_near_m = 0.1 if _is_free(_goal, to.y) else reach_m


## Looks at up to [param cells] more cells. True = the search is over (found or not).
func advance(cells: int) -> bool:
	var until: int = _looked_at + cells
	while not _heap.is_empty() and _looked_at < max_cells:
		if _looked_at >= until:
			return false
		_looked_at += 1
		var cell: Vector2i = _pop(_heap)
		if _guess(cell, _goal) * cell_m <= _near_m:
			_found = cell
			_is_found = true
			return true
		var height: float = _ground[cell]
		var here: float = _cost[cell]
		for direction: Vector2i in DIRECTIONS:
			var next: Vector2i = cell + direction
			var ground: float = _height(next, height)
			if is_nan(ground):
				continue
			if direction.x != 0 and direction.y != 0 and (is_nan(_height(cell + Vector2i(direction.x, 0), height)) or is_nan(_height(cell + Vector2i(0, direction.y), height))):
				continue
			var new_cost: float = here + (1.414 if direction.x != 0 and direction.y != 0 else 1.0)
			if new_cost < float(_cost.get(next, INF)) - 0.001:
				_cost[next] = new_cost
				_came[next] = cell
				_push(_heap, [new_cost + _guess(next, _goal) * 1.05, next])
	return true


## Corner points of the way that was found ([] = none).
func get_path() -> PackedVector3Array:
	if not _is_found:
		return PackedVector3Array()
	var cells: Array[Vector2i] = [_found]
	while cells[-1] != _start:
		cells.append(_came[cells[-1]])
	cells.reverse()
	return _corners(cells, _to)


## True when a person fits there.
func is_free_at(point: Vector3) -> bool:
	return not is_nan(_test(Vector2(point.x, point.z), point.y))


func _is_free(cell: Vector2i, near_y: float) -> bool:
	return not is_nan(_height(cell, near_y))


func _corners(cells: Array[Vector2i], to: Vector3) -> PackedVector3Array:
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


func _is_line_free(a: Vector2i, b: Vector2i) -> bool:
	var steps: int = maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	var height: float = _ground.get(a, 0.0)
	for i: int in steps + 1:
		var at: Vector2 = Vector2(a).lerp(Vector2(b), float(i) / float(steps))
		var ground: float = _height(Vector2i(at.round()), height)
		if is_nan(ground):
			return false
		height = ground
	return true


func _height(cell: Vector2i, from_y: float) -> float:
	if _ground.has(cell):
		var known: float = _ground[cell]
		return known if is_nan(known) or absf(known - from_y) <= STEP_UP_M + 0.1 else NAN
	var ground: float = _test(Vector2(cell) * cell_m, from_y)
	_ground[cell] = ground
	return ground if absf(ground - from_y) <= STEP_UP_M + 0.1 else NAN


func _test(at: Vector2, from_y: float) -> float:
	var top: Vector3 = Vector3(at.x, from_y + STEP_UP_M + 0.35, at.y)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * (STEP_UP_M * 2.0 + 0.7), Constants.PHYSICS_LAYER_WORLD)
	ray.exclude = passable
	var hit: Dictionary = _space.intersect_ray(ray)
	if hit.is_empty():
		return NAN
	var ground: float = (hit["position"] as Vector3).y
	_box.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, ground + BODY_FROM_M + BODY.y * 0.5, at.y))
	return ground if _space.intersect_shape(_box, 1).is_empty() else NAN


func _cell(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x / cell_m), roundi(point.z / cell_m))


func _point(cell: Vector2i) -> Vector3:
	return Vector3(float(cell.x) * cell_m, _ground.get(cell, 0.0), float(cell.y) * cell_m)


func _guess(a: Vector2i, b: Vector2i) -> float:
	var dx: int = absi(a.x - b.x)
	var dy: int = absi(a.y - b.y)
	return float(maxi(dx, dy)) + 0.414 * float(mini(dx, dy))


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


static func _pop(heap: Array[Array]) -> Vector2i:
	var best: Vector2i = heap[0][1]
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

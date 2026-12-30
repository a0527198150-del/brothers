class_name ReachFlood
extends RefCounted
## Proves that the officer can walk from a start point to other points: a flood fill over a 0.4 m grid with his
## real capsule in the real physics world. A neighbour cell counts when its floor is at most [member step_m]
## higher or lower, the floor between the two has no edge over [member edge_m] (he has no step-up: ramps, not
## stairs with bare steps), and the capsule fits. Doors must be open (LandmarkDoor leaves are ignored through
## [member ignore]); ladders, lifts and windows are joined with [method add_link].

const CELL: float = 0.4
const LIFT: float = 0.14
const NEIGHBOURS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const LEVEL_M: float = 0.5

var space: PhysicsDirectSpaceState3D
var radius: float = 0.3
var height: float = 1.8
var step_m: float = 0.32
var edge_m: float = 0.16
var max_cells: int = 140000
## Area to stay in (world): the landmark's lot with a margin.
var bounds: AABB = AABB()
var ignore: Array[RID] = []
## Reached cells: Vector3i(cell x, cell z, level) -> floor height.
var reached: Dictionary[Vector3i, float] = {}

var _links: Array[Dictionary] = []
var _query: PhysicsShapeQueryParameters3D
var _ray: PhysicsRayQueryParameters3D


func _init(space_state: PhysicsDirectSpaceState3D, area: AABB) -> void:
	space = space_state
	bounds = area
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = radius - 0.02
	capsule.height = height - LIFT
	_query = PhysicsShapeQueryParameters3D.new()
	_query.shape = capsule
	_query.collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	_ray.hit_from_inside = false


## Two points joined without walking (both ways).
func add_link(a: Vector3, b: Vector3) -> void:
	_links.append({"a": a, "b": b})


## Fills from [param start]; returns the number of cells reached.
func run(start: Vector3) -> int:
	_query.exclude = ignore
	_ray.exclude = ignore
	var open: Array[Vector3i] = []
	_seed(start, open)
	var head: int = 0
	while head < open.size() and reached.size() < max_cells:
		var key: Vector3i = open[head]
		head += 1
		var y: float = reached[key]
		var here: Vector3 = Vector3(float(key.x) * CELL, y, float(key.y) * CELL)
		for d: Vector2i in NEIGHBOURS:
			var there: Vector3 = here + Vector3(float(d.x) * CELL, 0.0, float(d.y) * CELL)
			var floor_y: float = _floor_at(there, y)
			if is_nan(floor_y) or absf(floor_y - y) > step_m:
				continue
			var next: Vector3i = Vector3i(key.x + d.x, key.y + d.y, floori(floor_y / LEVEL_M))
			if _known(next, floor_y):
				continue
			var mid: float = _floor_at((here + there) * 0.5, maxf(y, floor_y))
			if is_nan(mid) or absf(mid - (y + floor_y) * 0.5) > edge_m:
				continue
			if not _fits(Vector3(there.x, floor_y, there.z)):
				continue
			reached[next] = floor_y
			open.append(next)
		for link: Dictionary in _links:
			for pair: Array in [[link["a"], link["b"]], [link["b"], link["a"]]]:
				var from: Vector3 = pair[0]
				if absf(from.x - here.x) < CELL * 1.6 and absf(from.z - here.z) < CELL * 1.6 and absf(from.y - y) < 0.6:
					_seed(pair[1], open)
	return reached.size()


## Whether some reached cell is within [param within] m of [param point] on its floor.
func is_reached(point: Vector3, within: float = 0.62) -> bool:
	var cx: int = roundi(point.x / CELL)
	var cz: int = roundi(point.z / CELL)
	var r: int = ceili(within / CELL)
	for dx: int in range(-r, r + 1):
		for dz: int in range(-r, r + 1):
			for l: int in range(floori(point.y / LEVEL_M) - 1, floori(point.y / LEVEL_M) + 2):
				var key: Vector3i = Vector3i(cx + dx, cz + dz, l)
				if reached.has(key) and absf(reached[key] - point.y) < 0.6 \
						and Vector2(float(key.x) * CELL - point.x, float(key.y) * CELL - point.z).length() <= within:
					return true
	return false


func _known(key: Vector3i, y: float) -> bool:
	for l: int in range(key.z - 1, key.z + 2):
		var k: Vector3i = Vector3i(key.x, key.y, l)
		if reached.has(k) and absf(reached[k] - y) < 0.35:
			return true
	return false


func _seed(point: Vector3, open: Array[Vector3i]) -> void:
	# The nearest free cell around the point.
	var best: Vector3i = Vector3i.ZERO
	var best_d: float = INF
	var best_y: float = 0.0
	for dx: int in range(-2, 3):
		for dz: int in range(-2, 3):
			var cx: int = roundi(point.x / CELL) + dx
			var cz: int = roundi(point.z / CELL) + dz
			var p: Vector3 = Vector3(float(cx) * CELL, point.y, float(cz) * CELL)
			var d: float = Vector2(p.x - point.x, p.z - point.z).length()
			if d >= best_d or d > 0.9:
				continue
			var y: float = _floor_at(p, point.y)
			if is_nan(y) or absf(y - point.y) > 0.6 or not _fits(Vector3(p.x, y, p.z)):
				continue
			best_d = d
			best_y = y
			best = Vector3i(cx, cz, floori(y / LEVEL_M))
	if best_d < INF and not _known(best, best_y):
		reached[best] = best_y
		open.append(best)


func _floor_at(p: Vector3, near_y: float) -> float:
	if p.x < bounds.position.x or p.z < bounds.position.z or p.x > bounds.end.x or p.z > bounds.end.z:
		return NAN
	_ray.from = Vector3(p.x, near_y + 0.55, p.z)
	_ray.to = Vector3(p.x, near_y - 0.65, p.z)
	var hit: Dictionary = space.intersect_ray(_ray)
	if hit.is_empty():
		# A ray through the very seam of two boxes finds neither.
		_ray.from += Vector3(0.03, 0.0, 0.03)
		_ray.to += Vector3(0.03, 0.0, 0.03)
		hit = space.intersect_ray(_ray)
		if hit.is_empty():
			return NAN
	return (hit["position"] as Vector3).y


func _fits(feet: Vector3) -> bool:
	_query.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0.0, LIFT + (height - LIFT) * 0.5, 0.0))
	return space.intersect_shape(_query, 1).is_empty()


# --- Landmarks ------------------------------------------------------------------------------------------------

## Checks a landmark that stands in the tree (its physics must have run a step): every spot of get_spots() from its
## "door" spot, with doors open and ladders / lifts / other links. Returns {ok, reached (cells), missing (ids),
## ms, spots}.
static func check_landmark(lm: Landmark, margin: float = 6.0) -> Dictionary:
	var t0: int = Time.get_ticks_msec()
	var script: GDScript = lm.get_script() as GDScript
	var size: Vector2 = script.call(&"get_size")
	var spots: Dictionary = script.call(&"get_spots")
	var area: AABB = AABB()
	var first: bool = true
	for corner: Vector3 in [Vector3(-size.x * 0.5 - margin, 0.0, margin), Vector3(size.x * 0.5 + margin, 0.0, -size.y - margin),
			Vector3(size.x * 0.5 + margin, 0.0, margin), Vector3(-size.x * 0.5 - margin, 0.0, -size.y - margin)]:
		var w: Vector3 = lm.global_transform * corner
		area = AABB(w, Vector3.ZERO) if first else area.expand(w)
		first = false
	var flood: ReachFlood = ReachFlood.new(lm.get_world_3d().direct_space_state, area)
	for d: LandmarkDoor in lm.get_doors():
		for leaf: Node in d.get_children():
			if leaf is CollisionObject3D:
				flood.ignore.append((leaf as CollisionObject3D).get_rid())
	for k: InteriorKit in lm._kits:
		for e: LandmarkElevator in k.elevators:
			for node: Node in e.find_children("*", "AnimatableBody3D", true, false):
				flood.ignore.append((node as AnimatableBody3D).get_rid())
	for link: Dictionary in lm.get_links():
		flood.add_link(link["from"], link["to"])
	var cells: int = flood.run(lm.global_transform * (spots.get(&"door", Vector3(0.0, 0.0, 1.5)) as Vector3))
	var missing: Array[StringName] = []
	for id: StringName in spots.keys():
		if not flood.is_reached(lm.global_transform * (spots[id] as Vector3)):
			missing.append(id)
	return {"ok": missing.is_empty(), "reached": cells, "missing": missing, "ms": Time.get_ticks_msec() - t0, "spots": spots.size()}


## Ground plane and sidewalk around a landmark that stands alone (tests, tools): flat ground at y 0 with the
## landmark's ground holes, the raised sidewalk in front.
static func make_ground(lm_script: GDScript, size: Vector2, margin: float = 12.0) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	var holes: Array[Rect2] = lm_script.call(&"get_ground_holes")
	for r: Rect2 in InteriorKit.cut_rect(Rect2(-size.x * 0.5 - margin, -size.y - margin, size.x + margin * 2.0, size.y + margin), holes):
		_ground_box(body, Vector3(r.get_center().x, -0.5, r.get_center().y), Vector3(r.size.x, 1.0, r.size.y))
	_ground_box(body, Vector3(0.0, StreetKit.CURB_HEIGHT - 0.5, 2.0), Vector3(size.x + margin * 2.0, 1.0, 4.0))
	_ground_box(body, Vector3(0.0, -0.5, 10.0), Vector3(size.x + margin * 2.0, 1.0, 12.0))
	return body


static func _ground_box(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	cs.position = center
	body.add_child(cs)

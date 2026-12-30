class_name RouteProvider
extends RefCounted
## Finds driving routes for units over a TrafficLaneGraph (today the district's, later the whole city's): right-hand
## lanes, legal turns, U-turns only where the road leaves no other way. If the project has a class CityRoads with
## find_route(from, to[, heading]), that is used instead (stop lines from find_lane_route() and get_graph()). Result: UnitRoute (points, stop lines with their light, turns).
## [codeblock]
## var routes: RouteProvider = RouteProvider.new()
## routes.setup(lane_graph, life.lights)
## var route: UnitRoute = routes.find_route(unit.position, call.position)
## [/codeblock]

const CITY_ROADS_CLASS: StringName = &"CityRoads"
## Extra metres a wrong-side start (U-turn) and a wrong-side end (cross the street on foot) cost.
const U_TURN_COST_M: float = 22.0
const FAR_SIDE_COST_M: float = 9.0
const OPPOSITE_RANGE_M: float = 14.0
## Pull over to the kerb on the last metres of a route.
const PULL_OVER_M: float = 1.5
const PULL_OVER_FROM_M: float = 12.0
const JOIN_M: float = 5.0
## Connecting lanes this near to each other belong to one crossing.
const JUNCTION_HALF_M: float = 13.0
const JUNCTION_ROUNDS: int = 3
const STOP_LINE_NEAR_M: float = 2.5

var graph: TrafficLaneGraph = null
var lights: Array[TrafficLight] = []

## False: only the graph given to setup() (tests, a place off the map).
var use_city_roads: bool = true

var _astar: AStar3D = AStar3D.new()
var _lengths: PackedFloat32Array = PackedFloat32Array()
var _city: Object = null
## Static functions of CityRoads and their number of arguments.
var _city_calls: Dictionary = {}


## Uses [param lane_graph] with its [param light_nodes] (indexes of lane_light).
func setup(lane_graph: TrafficLaneGraph, light_nodes: Array[TrafficLight] = []) -> void:
	graph = lane_graph
	lights = light_nodes
	_astar.clear()
	_lengths.clear()
	if graph == null:
		graph = TrafficLaneGraph.new()
	for i: int in graph.get_lane_count():
		_astar.add_point(i, graph.lane_points[i][0])
		_lengths.append(graph.get_lane_length(i))
	for i: int in graph.get_lane_count():
		for next: int in graph.lane_next[i]:
			_astar.connect_points(i, next, false)
	_find_city_roads()


func _find_city_roads() -> void:
	_city = null
	for row: Dictionary in ProjectSettings.get_global_class_list():
		if row["class"] != CITY_ROADS_CLASS:
			continue
		var script: Script = load(str(row["path"])) as Script
		if script == null:
			return
		_city_calls.clear()
		for method: Dictionary in script.get_script_method_list():
			if int(method["flags"]) & METHOD_FLAG_STATIC != 0:
				_city_calls[str(method["name"])] = (method["args"] as Array).size()
		if _city_calls.has("find_route"):
			_city = script
		return


## A route by road from [param from] to [param to]; [param heading] (optional) avoids a U-turn when a way straight on is
## not much longer. Never null; an unknown road gives the straight line.
func find_route(from: Vector3, to: Vector3, heading: Vector3 = Vector3.ZERO) -> UnitRoute:
	if _city != null and use_city_roads:
		var by_city: UnitRoute = _city_route(from, to, heading)
		if by_city != null:
			return by_city
	if graph == null or graph.get_lane_count() == 0:
		return UnitRoute.from_points(PackedVector3Array([from, to]))
	var starts: Array[Dictionary] = _lane_options(from, heading, U_TURN_COST_M)
	var ends: Array[Dictionary] = _lane_options(to, Vector3.ZERO, FAR_SIDE_COST_M)
	var best: PackedInt64Array = PackedInt64Array()
	var best_cost: float = INF
	var best_start: Dictionary = {}
	var best_end: Dictionary = {}
	for a: Dictionary in starts:
		for b: Dictionary in ends:
			var path: PackedInt64Array = PackedInt64Array()
			var cost: float = float(a["cost"]) + float(b["cost"])
			var a_lane: int = int(a["lane"])
			var b_lane: int = int(b["lane"])
			if a_lane == b_lane and float(b["offset"]) >= float(a["offset"]) - 1.0:
				path = PackedInt64Array([a_lane])
				cost += float(b["offset"]) - float(a["offset"])
			else:
				path = _lane_path(a_lane, b_lane)
				if path.is_empty():
					continue
				for i: int in path.size():
					cost += _lengths[path[i]]
				cost += float(b["offset"]) - _lengths[b_lane] - float(a["offset"])
			if cost < best_cost:
				best_cost = cost
				best = path
				best_start = a
				best_end = b
	if best.is_empty():
		return UnitRoute.from_points(PackedVector3Array([from, to]))
	return _build_route(best, best_start, best_end, from, to)


## The way of the whole-city roads (CityRoads), with the stop lines of its traffic lights and the kerb at the end.
func _city_route(from: Vector3, to: Vector3, heading: Vector3) -> UnitRoute:
	var points: PackedVector3Array = _city.call(&"find_route", from, to) as PackedVector3Array
	if heading.length_squared() > 0.01 and int(_city_calls["find_route"]) >= 3:
		# Straight on when that is not much longer; a police car may also turn round in the street.
		var ahead: PackedVector3Array = _city.call(&"find_route", from, to, heading) as PackedVector3Array
		if ahead.size() >= 2 and (points.size() < 2 or _length_of(ahead) < _length_of(points) + U_TURN_COST_M):
			points = ahead
		else:
			heading = Vector3.ZERO
	if points.size() < 2:
		return null
	var route: UnitRoute = UnitRoute.new()
	if _flat(from, points[0]) > 1.0:
		route.add_point(from)
	for p: Vector3 in points:
		route.add_point(p)
	if _city_calls.has("find_lane_route") and _city_calls.has("get_graph"):
		_add_city_stops(route, _city.call(&"get_graph") as TrafficLaneGraph, from, to, heading)
	_pull_over(route, to)
	route.find_turns()
	return route


static func _length_of(points: PackedVector3Array) -> float:
	var sum: float = 0.0
	for i: int in range(1, points.size()):
		sum += points[i - 1].distance_to(points[i])
	return sum


func _add_city_stops(route: UnitRoute, roads: TrafficLaneGraph, from: Vector3, to: Vector3, heading: Vector3) -> void:
	if roads == null:
		return
	var searched: float = 0.0
	for lane: int in _city.call(&"find_lane_route", from, to, heading) as PackedInt32Array:
		if roads.lane_light[lane] < 0 or roads.lane_stop_offset[lane] < 0.0:
			continue
		var line: Vector3 = UnitRoute.from_points(roads.lane_points[lane]).sample(roads.lane_stop_offset[lane])
		var offset: float = route.nearest_offset(line, searched)
		if route.sample(offset).distance_to(line) < STOP_LINE_NEAR_M and offset > searched:
			route.stops.append({"offset": offset, "light": roads.lane_light[lane], "axis": roads.lane_axis[lane]})
			searched = offset


## Lanes from [param a] to [param b]; when a == b (the target lies behind) the way round the block.
func _lane_path(a: int, b: int) -> PackedInt64Array:
	if a != b:
		return _astar.get_id_path(a, b)
	var best: PackedInt64Array = PackedInt64Array()
	for next: int in graph.lane_next[a]:
		var path: PackedInt64Array = _astar.get_id_path(next, b)
		if not path.is_empty() and (best.is_empty() or path.size() < best.size()):
			best = path
	if not best.is_empty():
		best.insert(0, a)
	return best


func _build_route(path: PackedInt64Array, start: Dictionary, end: Dictionary, from: Vector3, to: Vector3) -> UnitRoute:
	var route: UnitRoute = UnitRoute.new()
	if _flat(from, start["point"] as Vector3) > 1.0:
		route.add_point(from)
	for k: int in path.size():
		var lane: int = path[k]
		var points: PackedVector3Array = graph.lane_points[lane]
		var from_off: float = 0.0
		var to_off: float = _lengths[lane]
		if k == 0:
			from_off = float(start["offset"])
			if route.points.size() > 0:
				from_off = minf(from_off + JOIN_M, to_off)
		if k == path.size() - 1:
			to_off = float(end["offset"])
			if k == 0:
				from_off = minf(from_off, to_off)
		var base: float = route.length
		var walked: float = 0.0
		var entry_length: float = -1.0
		for i: int in points.size():
			if i > 0:
				walked += points[i - 1].distance_to(points[i])
			if i < points.size() - 1:
				var seg: float = points[i].distance_to(points[i + 1])
				if walked + seg < from_off:
					continue
				if walked < from_off:
					route.add_point(points[i].lerp(points[i + 1], (from_off - walked) / maxf(seg, 0.001)))
					if entry_length < 0.0:
						entry_length = route.length
					continue
			if walked >= from_off and walked <= to_off:
				route.add_point(points[i])
				if entry_length < 0.0:
					entry_length = route.length
		if k == path.size() - 1:
			route.add_point(end["point"] as Vector3)
		if entry_length < 0.0:
			entry_length = base
		var stop: float = graph.lane_stop_offset[lane]
		if stop >= 0.0 and graph.lane_light[lane] >= 0 and stop >= from_off and stop <= to_off - 0.5 + (1.0 if k < path.size() - 1 else 0.0):
			route.stops.append({"offset": entry_length + stop - from_off, "light": graph.lane_light[lane], "axis": graph.lane_axis[lane]})
	_pull_over(route, to)
	route.find_turns()
	return route


## Moves the end of the route to the kerb on the right.
func _pull_over(route: UnitRoute, _to: Vector3) -> void:
	if route.points.size() < 2 or route.length < PULL_OVER_FROM_M * 1.5:
		return
	var last: int = route.points.size() - 1
	var forward: Vector3 = (route.points[last] - route.points[last - 1])
	if forward.length() < PULL_OVER_FROM_M + 2.0:
		return
	forward = forward.normalized()
	var end: Vector3 = route.points[last]
	var right: Vector3 = forward.cross(Vector3.UP)
	var kept: UnitRoute = UnitRoute.new()
	for i: int in last:
		kept.add_point(route.points[i])
	kept.add_point(end - forward * PULL_OVER_FROM_M)
	kept.add_point(end - forward * 3.0 + right * PULL_OVER_M)
	kept.add_point(end + right * PULL_OVER_M)
	route.points = kept.points
	route.distances = kept.distances
	route.length = kept.length


## Middle of the crossing nearest to [param at] (Vector3.INF when no crossing is within [param reach] metres).
func nearest_junction(at: Vector3, reach: float = 400.0) -> Vector3:
	if graph == null:
		return Vector3.INF
	var best: Vector3 = Vector3.INF
	var best_d: float = reach
	var middles: Dictionary[int, Vector3] = {}
	for i: int in graph.get_lane_count():
		if not graph.lane_junction[i] or graph.lane_points[i].is_empty():
			continue
		var points: PackedVector3Array = graph.lane_points[i]
		var middle: Vector3 = (points[0] + points[points.size() - 1]) * 0.5
		middles[i] = middle
		var d: float = _flat(middle, at)
		if d < best_d:
			best_d = d
			best = middle
	if best == Vector3.INF:
		return best
	# The ends of all its connecting lanes stand around the middle; wide roads need a second look from there.
	var center: Vector3 = best
	for round: int in JUNCTION_ROUNDS:
		var box: AABB = AABB(center, Vector3.ZERO)
		for i: int in middles:
			if _flat(middles[i], center) < JUNCTION_HALF_M:
				var points: PackedVector3Array = graph.lane_points[i]
				box = box.expand(points[0]).expand(points[points.size() - 1])
		center = box.get_center()
	return center


## The nearest lane at [param p] and the nearest lane of the other direction: [{lane, offset, point, cost}].
func _lane_options(p: Vector3, heading: Vector3, wrong_cost: float) -> Array[Dictionary]:
	var best: Dictionary = {}
	var best_d: float = INF
	var rows: Array[Dictionary] = []
	for i: int in graph.get_lane_count():
		if graph.lane_junction[i]:
			continue
		var hit: Dictionary = _project(i, p)
		var d: float = _flat(hit["point"] as Vector3, p)
		if d > best_d + OPPOSITE_RANGE_M:
			continue
		hit["d"] = d
		rows.append(hit)
		if d < best_d:
			best_d = d
			best = hit
	if best.is_empty():
		return []
	var out: Array[Dictionary] = []
	for hit: Dictionary in rows:
		if float(hit["d"]) > best_d + OPPOSITE_RANGE_M:
			continue
		var cost: float = float(hit["d"]) - best_d
		if heading.length_squared() > 0.01:
			if (hit["dir"] as Vector3).dot(heading.normalized()) < -0.3:
				cost += wrong_cost
		elif int(hit["lane"]) != int(best["lane"]):
			cost += wrong_cost
		hit["cost"] = cost
		out.append(hit)
	return out


func _project(lane: int, p: Vector3) -> Dictionary:
	var points: PackedVector3Array = graph.lane_points[lane]
	var best: Vector3 = points[0]
	var best_d: float = INF
	var best_off: float = 0.0
	var dir: Vector3 = Vector3.BACK
	var walked: float = 0.0
	for i: int in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(Vector3(p.x, a.y, p.z), a, b)
		var d: float = _flat(q, p)
		if d < best_d:
			best_d = d
			best = q
			best_off = walked + a.distance_to(q)
			dir = (b - a).normalized()
		walked += a.distance_to(b)
	return {"lane": lane, "offset": best_off, "point": best, "dir": dir}


## The point of the nearest lane to [param p] with the driving direction as yaw (cars face +Z).
func snap_to_road(p: Vector3) -> Transform3D:
	if graph == null or graph.get_lane_count() == 0:
		return Transform3D(Basis.IDENTITY, p)
	var options: Array[Dictionary] = _lane_options(p, Vector3.ZERO, 0.0)
	if options.is_empty():
		return Transform3D(Basis.IDENTITY, p)
	var best: Dictionary = options[0]
	for hit: Dictionary in options:
		if float(hit["d"]) < float(best["d"]):
			best = hit
	var dir: Vector3 = best["dir"] as Vector3
	return Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), best["point"] as Vector3)


## A random road point [param min_m]..[param max_m] from [param around] ([param around] itself when none fits).
func random_point(rng: RandomNumberGenerator, around: Vector3, min_m: float, max_m: float) -> Vector3:
	if graph == null or graph.get_lane_count() == 0:
		return around
	if graph is CityLaneGraph:
		# Thousands of lanes: only those near the place are drawn from.
		var on_road: Vector3 = CityRoads.random_point_on_road(around, min_m, max_m, rng)
		if on_road.is_finite():
			return on_road
	for attempt: int in 24:
		var lane: int = rng.randi_range(0, graph.get_lane_count() - 1)
		if graph.lane_junction[lane] or graph.lane_next[lane].is_empty():
			continue
		var points: PackedVector3Array = graph.lane_points[lane]
		var p: Vector3 = points[0].lerp(points[points.size() - 1], rng.randf_range(0.2, 0.8))
		var d: float = _flat(p, around)
		if d >= min_m and d <= max_m:
			return p
	return around


## State of the traffic light of a stop line for its axis (GREEN when there is none).
func get_light_state(stop: Dictionary) -> int:
	var index: int = int(stop.get("light", -1))
	if index < 0 or index >= lights.size() or not is_instance_valid(lights[index]):
		return TrafficLight.LightState.GREEN
	return lights[index].get_state(int(stop.get("axis", 0)))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

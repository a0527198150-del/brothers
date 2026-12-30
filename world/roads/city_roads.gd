class_name CityRoads
extends RefCounted
## Questions about the city's roads, for everybody (chases, officers, taxis, Shalom's radio lines, the map):
##
##     var way := CityRoads.find_route(car.global_position, target)        # lane-accurate waypoints
##     var lane := CityRoads.nearest_lane(pos)                             # {lane, offset, point, direction, distance}
##     var p := CityRoads.random_point_on_road(pos, 200.0, 400.0)
##     var key := CityRoads.get_street_name_key_at(pos)                    # "" = off the roads
##     var next := CityRoads.get_next_junction_name_keys(pos, forward)     # ["DISTRICT_STREET_4", "DISTRICT_AVE_LIBERTY"]
##     var s := CityRoads.get_surface(pos)                                 # &"asphalt", &"cobble", &"gravel", ...
##
## The graph is built once from CityLayout (all districts) at the first call (warm_up() does it early). Heights
## count: under the ring road's viaduct you get the street, on it the ring road.

const SURFACE_ASPHALT: StringName = &"asphalt"
const SURFACE_OLD_ASPHALT: StringName = &"old_asphalt"
const SURFACE_COBBLE: StringName = &"cobble"
const SURFACE_GRAVEL: StringName = &"gravel"
const SURFACE_DIRT: StringName = &"dirt"
const SURFACE_RAIL: StringName = &"rail"
const SURFACE_SIDEWALK: StringName = &"sidewalk"
const SURFACE_GRASS: StringName = &"grass"
const SURFACE_CONCRETE: StringName = &"concrete"

const CELL_M: float = 50.0
const HEIGHT_WEIGHT: float = 3.0
const TRACK_NEAR_M: float = 20.0
const RAIL_HALF_M: float = 1.5
const BALLAST_HALF_M: float = 2.8
const LANE_CHANGE_COST_M: float = 25.0
const CORRIDOR_M: float = 2.0
const DEFAULT_SEARCH_CELLS: int = 12
const ROUTE_STEP_M: float = 14.0
## The lanes of the other direction count as "the same road" up to this much farther away (m).
const OTHER_SIDE_M: float = 16.0

static var _graph: CityLaneGraph = null
static var _net: CityRoadNet = null
static var _cells: Dictionary = {}       # Vector2i -> PackedInt32Array of link * 4096 + segment
static var _lane_cells: Dictionary = {}  # Vector2i -> PackedInt32Array of segment lanes that touch the cell
static var _astar: AStar3D = null
static var _vmax: float = 25.0
static var _crossings: Array[Dictionary] = []
static var _gates: Dictionary = {}       # id -> {center, half, closed}
static var _track: PackedVector3Array = PackedVector3Array()


## Builds the graph now (some hundred milliseconds) instead of at the first question.
static func warm_up() -> void:
	if _graph == null:
		_build(CityLayout.get_city().get_network())


## Uses another network (tests).
static func use_network(net: CityRoadNet) -> void:
	_build(net)


## Forgets everything (after layouts changed; tests).
static func reset() -> void:
	_graph = null
	_net = null
	_cells.clear()
	_lane_cells.clear()
	_astar = null
	_crossings.clear()
	_gates.clear()


## The lane graph (for TrafficManager and special drivers).
static func get_graph() -> CityLaneGraph:
	warm_up()
	return _graph


static func get_network() -> CityRoadNet:
	warm_up()
	return _net


static func _build(net: CityRoadNet) -> void:
	reset()
	_net = net
	_graph = CityLaneGraph.from_network(net)
	for l: CityRoadNet.Link in net.links:
		for i: int in l.pts.size() - 1:
			var r: Rect2 = Rect2(l.pts[i].x, l.pts[i].z, 0.0, 0.0).expand(Vector2(l.pts[i + 1].x, l.pts[i + 1].z)).grow(l.road.half + l.road.sidewalk + CORRIDOR_M)
			_mark(_cells, r, l.pts[i], l.pts[i + 1], l.index * 4096 + i)
	for id: int in _graph.segment_lanes:
		var pts: PackedVector3Array = _graph.lane_points[id]
		for i2: int in pts.size() - 1:
			_mark(_lane_cells, Rect2(pts[i2].x, pts[i2].z, 0.0, 0.0).expand(Vector2(pts[i2 + 1].x, pts[i2 + 1].z)).grow(1.0), pts[i2], pts[i2 + 1], id)
	_crossings = CityFrame.rail_crossings(net)
	add_gate(CityFrame.GATE_HARBOR_BRIDGE, Vector3(CityPlan.HARBOR_BRIDGE_X, CityPlan.BRIDGE_DECK_Y, CityFrame.BASCULE_SEAM_Z), 46.0)
	for c: Dictionary in _crossings:
		add_gate(c["id"], c["position"], 6.5)


static func _mark(cells: Dictionary, r: Rect2, a: Vector3, b: Vector3, value: int) -> void:
	var c0: Vector2i = Vector2i(floori(r.position.x / CELL_M), floori(r.position.y / CELL_M))
	var c1: Vector2i = Vector2i(floori(r.end.x / CELL_M), floori(r.end.y / CELL_M))
	var reach: float = CELL_M * 0.71 + minf(r.size.x, r.size.y) * 0.5 + 20.0
	for cz: int in range(c0.y, c1.y + 1):
		for cx: int in range(c0.x, c1.x + 1):
			# Long diagonal pieces: only the cells near the line.
			var m: Vector3 = Vector3((float(cx) + 0.5) * CELL_M, 0.0, (float(cz) + 0.5) * CELL_M)
			var fa: Vector3 = Vector3(a.x, 0.0, a.z)
			var fb: Vector3 = Vector3(b.x, 0.0, b.z)
			if Geometry3D.get_closest_point_to_segment(m, fa, fb).distance_to(m) > reach:
				continue
			var key: Vector2i = Vector2i(cx, cz)
			var list: PackedInt32Array = cells.get(key, PackedInt32Array())
			if list.is_empty() or list[list.size() - 1] != value:
				list.append(value)
				cells[key] = list


# --- Places ------------------------------------------------------------------------------------------------------------

## Every road that carries traffic: {id, name_key, half_road, lanes, speed (m/s), surface, district}. With
## get_lane_streets() enough for a driver AI that wants its own copy of the graph.
static func get_street_table() -> Array[Dictionary]:
	warm_up()
	var out: Array[Dictionary] = []
	for r: CityRoadNet.Road in _net.roads:
		if r.cars:
			out.append({"id": r.id, "name_key": r.name_key, "half_road": r.half, "lanes": r.lanes, "speed": r.speed_mps,
					"surface": surface_of_material(r.surface), "district": r.district})
	return out


## Road id per lane of the graph (junction connectors: the road they lead into).
static func get_lane_streets() -> Array[StringName]:
	warm_up()
	var out: Array[StringName] = []
	for i: int in _graph.get_lane_count():
		var lane: int = i if _graph.lane_link[i] >= 0 else _graph.lane_next[i][0]
		out.append(_net.links[_graph.lane_link[lane]].road.id if _graph.lane_link[lane] >= 0 else &"")
	return out


## The road piece nearest to [param pos]: {link, distance (from the centre line, on the ground plane), station,
## point, side (+1 right of a->b)}; empty when nothing is within about [param cells] cells.
static func nearest_link(pos: Vector3, cells: int = 3) -> Dictionary:
	warm_up()
	var center: Vector2i = Vector2i(floori(pos.x / CELL_M), floori(pos.z / CELL_M))
	var best: Dictionary = {}
	var best_score: float = INF
	for ring: int in cells + 1:
		for cz: int in range(-ring, ring + 1):
			for cx: int in range(-ring, ring + 1):
				if maxi(absi(cx), absi(cz)) != ring:
					continue
				for v: int in (_cells.get(center + Vector2i(cx, cz), PackedInt32Array()) as PackedInt32Array):
					var l: CityRoadNet.Link = _net.links[v / 4096]
					var i: int = v % 4096
					var a: Vector3 = l.pts[i]
					var b: Vector3 = l.pts[i + 1]
					var ab: Vector2 = Vector2(b.x - a.x, b.z - a.z)
					var t: float = clampf(Vector2(pos.x - a.x, pos.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
					var q: Vector3 = a.lerp(b, t)
					var d: float = Vector2(pos.x - q.x, pos.z - q.z).length()
					var score: float = maxf(d - l.road.half, 0.0) + d * 0.02 + absf(pos.y - q.y) * HEIGHT_WEIGHT
					if score < best_score:
						best_score = score
						var side: float = signf(ab.cross(Vector2(pos.x - a.x, pos.z - a.z)))
						best = {"link": l.index, "distance": d, "station": lerpf(l.cum[i], l.cum[i + 1], t), "point": q, "side": side, "score": score}
		# A hit in this ring can only be beaten by the next one.
		if best_score < float(ring) * CELL_M - 1.0:
			break
	return best


## The traffic lane nearest to [param pos] (junction connectors left out): {lane, offset, point, direction, distance}.
## With [param heading] only lanes that run about that way are taken. Empty when there is none.
static func nearest_lane(pos: Vector3, heading: Vector3 = Vector3.ZERO) -> Dictionary:
	warm_up()
	var center: Vector2i = Vector2i(floori(pos.x / CELL_M), floori(pos.z / CELL_M))
	var best: Dictionary = {}
	var best_score: float = INF
	var flat: Vector3 = Vector3(heading.x, 0.0, heading.z).normalized()
	for ring: int in DEFAULT_SEARCH_CELLS + 1:
		for cz: int in range(-ring, ring + 1):
			for cx: int in range(-ring, ring + 1):
				if maxi(absi(cx), absi(cz)) != ring:
					continue
				for id: int in (_lane_cells.get(center + Vector2i(cx, cz), PackedInt32Array()) as PackedInt32Array):
					var pts: PackedVector3Array = _graph.lane_points[id]
					var acc: float = 0.0
					for i: int in pts.size() - 1:
						var a: Vector3 = pts[i]
						var b: Vector3 = pts[i + 1]
						var len: float = a.distance_to(b)
						var q: Vector3 = Geometry3D.get_closest_point_to_segment(pos, a, b)
						var score: float = Vector2(pos.x - q.x, pos.z - q.z).length() + absf(pos.y - q.y) * HEIGHT_WEIGHT
						if score < best_score:
							var d: Vector3 = (b - a).normalized()
							if flat == Vector3.ZERO or d.dot(flat) > 0.3:
								best_score = score
								best = {"lane": id, "offset": acc + a.distance_to(q), "point": q, "direction": d, "distance": q.distance_to(pos)}
						acc += len
		if best_score < float(ring) * CELL_M - 1.0:
			break
	return best


## Segment lanes that pass within about [param radius] of [param pos] (for spawning).
static func lanes_near(pos: Vector3, radius: float) -> PackedInt32Array:
	warm_up()
	var seen: Dictionary[int, bool] = {}
	var out: PackedInt32Array = PackedInt32Array()
	var c0: Vector2i = Vector2i(floori((pos.x - radius) / CELL_M), floori((pos.z - radius) / CELL_M))
	var c1: Vector2i = Vector2i(floori((pos.x + radius) / CELL_M), floori((pos.z + radius) / CELL_M))
	for cz: int in range(c0.y, c1.y + 1):
		for cx: int in range(c0.x, c1.x + 1):
			for id: int in (_lane_cells.get(Vector2i(cx, cz), PackedInt32Array()) as PackedInt32Array):
				if not seen.has(id):
					seen[id] = true
					out.append(id)
	return out


## A random place on a traffic lane [param min_m]..[param max_m] from [param near] (straight line); Vector3.INF when
## there is none.
static func random_point_on_road(near: Vector3, min_m: float, max_m: float, rng: RandomNumberGenerator = null) -> Vector3:
	var lanes: PackedInt32Array = lanes_near(near, max_m)
	if lanes.is_empty():
		return Vector3.INF
	for attempt: int in 40:
		var id: int = lanes[(rng.randi() if rng != null else randi()) % lanes.size()]
		var p: Vector3 = _graph.sample(id, (rng.randf() if rng != null else randf()) * _graph.lane_length[id])
		var d: float = Vector2(p.x - near.x, p.z - near.z).length()
		if d >= min_m and d <= max_m:
			return p
	return Vector3.INF


## Name key of the street at [param pos] (within the sidewalks and a little more); "" off the roads. Short frame
## pieces without a name answer with the street they lead into.
static func get_street_name_key_at(pos: Vector3) -> String:
	var n: Dictionary = nearest_link(pos, 1)
	if n.is_empty():
		return ""
	var l: CityRoadNet.Link = _net.links[int(n["link"])]
	if float(n["distance"]) > l.road.half + l.road.sidewalk + 12.0 or float(n["score"]) > 24.0:
		return ""
	return _name_of(l)


static func _name_of(l: CityRoadNet.Link) -> String:
	if not l.road.name_key.is_empty():
		return l.road.name_key
	for end: int in [l.a, l.b]:
		for a: CityRoadNet.Arm in _net.nodes[end].arms:
			var other: CityRoadNet.Arm = a
			if other.link != l and not other.link.road.name_key.is_empty() and absf(other.dir.dot(_dir2(l))) > 0.8:
				return other.link.road.name_key
	return ""


static func _dir2(l: CityRoadNet.Link) -> Vector2:
	var d: Vector3 = l.pts[l.pts.size() - 1] - l.pts[0]
	return Vector2(d.x, d.z).normalized()


## Name keys of the streets that meet at the next junction ahead of [param pos] in direction [param dir]: the own
## street first, then the crossing one(s). Empty at a dead end or off the roads.
static func get_next_junction_name_keys(pos: Vector3, dir: Vector3) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var node: int = next_junction(pos, dir)
	if node < 0:
		return out
	var own: String = get_street_name_key_at(pos)
	if not own.is_empty():
		out.append(own)
	for a: CityRoadNet.Arm in _net.nodes[node].arms:
		var key: String = _name_of(a.link)
		if not key.is_empty() and not out.has(key):
			out.append(key)
	return out


## Index of the next real junction (three or more roads) ahead (-1 = none within 12 pieces of road).
static func next_junction(pos: Vector3, dir: Vector3) -> int:
	var n: Dictionary = nearest_link(pos, 2)
	if n.is_empty():
		return -1
	var l: CityRoadNet.Link = _net.links[int(n["link"])]
	var d: Vector3 = l.dir_at(float(n["station"]))
	var fwd: bool = d.dot(dir) >= 0.0
	for hop: int in 12:
		var node: CityRoadNet.RoadNode = _net.nodes[l.b if fwd else l.a]
		if node.car_arms().size() >= 3:
			return node.index
		var next: CityRoadNet.Arm = null
		for a: CityRoadNet.Arm in node.car_arms():
			if a.link != l:
				next = a
		if next == null:
			return -1
		l = next.link
		fwd = next.at_start
	return -1


## Position of junction [param node] (from next_junction()).
static func get_junction_position(node: int) -> Vector3:
	warm_up()
	return _net.nodes[node].pos if node >= 0 and node < _net.nodes.size() else Vector3.INF


## Speed limit at [param pos] (m/s); walking pace off the roads.
static func get_speed_limit(pos: Vector3) -> float:
	var n: Dictionary = nearest_link(pos, 1)
	return _net.links[int(n["link"])].road.speed_mps if not n.is_empty() else 5.0


## What the wheels (or shoes) stand on at [param pos]. TimeWeather.get_grip_factor() takes it.
static func get_surface(pos: Vector3) -> StringName:
	warm_up()
	for c: Dictionary in _crossings:
		var q: Vector3 = c["position"]
		var yaw: float = float(c["yaw"])
		var rel: Vector3 = pos - q
		# Distance across the track.
		if absf(rel.x * cos(yaw) - rel.z * sin(yaw)) < RAIL_HALF_M and Vector2(rel.x, rel.z).length() < 16.0:
			return SURFACE_RAIL
	var n: Dictionary = nearest_link(pos, 1)
	if not n.is_empty():
		var road: CityRoadNet.Road = _net.links[int(n["link"])].road
		var d: float = float(n["distance"])
		if absf(pos.y - (n["point"] as Vector3).y) < 3.0:
			if d <= road.half + 0.4:
				return surface_of_material(road.surface)
			if d <= road.half + road.sidewalk:
				return SURFACE_SIDEWALK
			if d <= road.half + road.shoulder:
				return SURFACE_GRAVEL
	var rail: float = _track_distance(pos)
	if rail < RAIL_HALF_M:
		return SURFACE_RAIL
	if rail < BALLAST_HALF_M:
		return SURFACE_GRAVEL
	var lay: DistrictLayout = CityLayout.get_city().get_layout(CityPlan.district_at(pos))
	return surface_of_material(lay.ground)


## The freight line as it is built (a point every few metres, corners rounded; y = top of the rails): from the rail
## yard over the East Bridge to the container terminal. For trains, the map and the level crossings.
static func get_freight_track() -> PackedVector3Array:
	warm_up()
	if _track.is_empty():
		_track = CityFrame.freight_track(_net)
	return _track


## Distance on the ground plane to the freight track (INF when it is not near).
static func _track_distance(pos: Vector3) -> float:
	var best: float = INF
	var pts: PackedVector3Array = get_freight_track()
	for i: int in pts.size() - 1:
		if absf(pts[i].x - pos.x) > TRACK_NEAR_M or absf(pts[i].z - pos.z) > TRACK_NEAR_M:
			continue
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(pos, pts[i], pts[i + 1])
		if absf(q.y - pos.y) < 3.0:
			best = minf(best, Vector2(q.x - pos.x, q.z - pos.z).length())
	return best


## Surface name of a ground material key.
static func surface_of_material(key: StringName) -> StringName:
	match key:
		&"asphalt", &"asphalt_new":
			return SURFACE_ASPHALT
		&"asphalt_old", &"ground":
			return SURFACE_OLD_ASPHALT
		&"cobble":
			return SURFACE_COBBLE
		&"gravel", &"ballast":
			return SURFACE_GRAVEL
		&"dirt", &"sand", &"rock":
			return SURFACE_DIRT
		&"grass", &"dry_grass", &"wheat", &"corn":
			return SURFACE_GRASS
	return SURFACE_CONCRETE


# --- Routes --------------------------------------------------------------------------------------------------------------

static func _prepare_astar() -> void:
	if _astar != null:
		return
	_astar = AStar3D.new()
	var g: CityLaneGraph = _graph
	_astar.reserve_space(g.get_lane_count())
	for i: int in g.get_lane_count():
		_vmax = maxf(_vmax, g.lane_speed_mps[i])
	for i2: int in g.get_lane_count():
		# Weight = how much slower than the fastest road, so highways win over side streets.
		_astar.add_point(i2, g.sample(i2, g.lane_length[i2] * 0.5), sqrt(_vmax / maxf(g.lane_speed_mps[i2], 1.0)))
	for i3: int in g.get_lane_count():
		for n: int in g.lane_next[i3]:
			_astar.connect_points(i3, n, false)
		for side: int in [g.lane_left[i3], g.lane_right[i3]]:
			if side >= 0:
				_astar.connect_points(i3, side, false)


## Lanes from [param from] to [param to] in driving order (a neighbour lane may follow a lane: a lane change). Empty
## when there is no way (never inside the city). Without [param heading] both directions of the road at [param from] are
## tried, and always both at [param to]; the shorter drive wins. Closed gates count only with [param avoid_closed].
static func find_lane_route(from: Vector3, to: Vector3, heading: Vector3 = Vector3.ZERO, avoid_closed: bool = false) -> PackedInt32Array:
	return _plan(from, to, heading, avoid_closed)["lanes"]


## {lanes, start (offset on the first lane), end (offset on the last lane)}.
static func _plan(from: Vector3, to: Vector3, heading: Vector3, avoid_closed: bool) -> Dictionary:
	warm_up()
	_prepare_astar()
	var out: Dictionary = {"lanes": PackedInt32Array(), "start": 0.0, "end": 0.0}
	var starts: Array[Dictionary] = []
	if heading.length_squared() > 0.0001:
		var one: Dictionary = nearest_lane(from, heading)
		if not one.is_empty():
			starts.append(one)
	if starts.is_empty():
		starts = _both_ways(from)
	var ends: Array[Dictionary] = _both_ways(to)
	if starts.is_empty() or ends.is_empty():
		return out
	if avoid_closed:
		starts = _not_shut_in(starts, true)
		ends = _not_shut_in(ends, false)
	var keep: PackedInt32Array = PackedInt32Array()
	for o: Dictionary in starts + ends:
		keep.append(int(o["lane"]))
	var shut: Array[int] = []
	if avoid_closed:
		for gate: Variant in _gates.values():
			if bool((gate as Dictionary)["closed"]):
				for id: int in (gate as Dictionary)["lanes"]:
					if not keep.has(id) and not _astar.is_point_disabled(id):
						_astar.set_point_disabled(id, true)
						shut.append(id)
	var best: float = INF
	for a: Dictionary in starts:
		for b: Dictionary in ends:
			var lanes: PackedInt32Array = _lanes_between(int(a["lane"]), float(a["offset"]), int(b["lane"]), float(b["offset"]))
			if lanes.is_empty():
				continue
			var cost: float = -float(a["offset"]) * _astar.get_point_weight_scale(lanes[0])
			for k: int in lanes.size() - 1:
				cost += _graph.lane_length[lanes[k]] * _astar.get_point_weight_scale(lanes[k])
			cost += float(b["offset"]) * _astar.get_point_weight_scale(lanes[lanes.size() - 1])
			if cost < best:
				best = cost
				out = {"lanes": lanes, "start": float(a["offset"]), "end": float(b["offset"])}
	for id2: int in shut:
		_astar.set_point_disabled(id2, false)
	return out


## The nearest lane of the road at [param pos] and the nearest one that runs the other way.
static func _both_ways(pos: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var a: Dictionary = nearest_lane(pos)
	if a.is_empty():
		return out
	out.append(a)
	var b: Dictionary = nearest_lane(pos, -(a["direction"] as Vector3))
	if not b.is_empty() and float(b["distance"]) < float(a["distance"]) + OTHER_SIDE_M:
		out.append(b)
	return out


## The places of [param list] without a closed gate ahead ([param ahead]) or behind on their lane; all when none is left.
static func _not_shut_in(list: Array[Dictionary], ahead: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o: Dictionary in list:
		var free: bool = true
		for g: Array in gates_on_lane(int(o["lane"])):
			if is_gate_closed(g[0]) and (float(o["offset"]) <= float(g[1])) == ahead:
				free = false
		if free:
			out.append(o)
	return out if not out.is_empty() else list


static func _lanes_between(la: int, from_off: float, lb: int, to_off: float) -> PackedInt32Array:
	if la != lb:
		return lane_path(la, lb)
	if to_off >= from_off - 1.0:
		return PackedInt32Array([la])
	# Behind us on the same lane: once round the block.
	var best: PackedInt32Array = PackedInt32Array()
	for n: int in _graph.lane_next[la]:
		var p: PackedInt32Array = lane_path(n, lb)
		if not p.is_empty() and (best.is_empty() or p.size() < best.size()):
			best = p
	if best.is_empty():
		return best
	return PackedInt32Array([la]) + best


## Lanes in driving order from lane [param from_lane] to lane [param to_lane], both included (empty = no way).
static func lane_path(from_lane: int, to_lane: int) -> PackedInt32Array:
	warm_up()
	_prepare_astar()
	var out: PackedInt32Array = PackedInt32Array()
	for v: int in _astar.get_id_path(from_lane, to_lane):
		out.append(v)
	return out


## The outermost (right-hand) lane next to [param pos] for traffic that runs towards [param heading]: {lane, offset}.
static func curb_lane(pos: Vector3, heading: Vector3) -> Dictionary:
	var n: Dictionary = nearest_lane(pos, heading)
	if n.is_empty():
		return n
	var lane: int = int(n["lane"])
	while _graph.lane_right[lane] >= 0:
		lane = _graph.lane_right[lane]
	return {"lane": lane, "offset": minf(float(n["offset"]), _graph.lane_length[lane])}


## Waypoints from [param from] to [param to] along the traffic lanes (right-hand side, through the right turn lanes),
## a point about every 14 m, closer in turns. The first point is the lane point next to [param from], the last one the lane
## point next to [param to]. Empty when no road is near. [param heading] = where a car already looks.
static func find_route(from: Vector3, to: Vector3, heading: Vector3 = Vector3.ZERO, avoid_closed: bool = false) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var plan: Dictionary = _plan(from, to, heading, avoid_closed)
	var lanes: PackedInt32Array = plan["lanes"]
	var start: float = plan["start"]
	for i: int in lanes.size():
		var id: int = lanes[i]
		var len: float = _graph.lane_length[id]
		var end: float = len
		if i == lanes.size() - 1:
			end = plan["end"]
		elif _graph.lane_left[id] == lanes[i + 1] or _graph.lane_right[id] == lanes[i + 1]:
			# Lane change: slide over within the next 30 m (or what is left of the lane).
			var from_off: float = start + minf((len - start) * 0.25, 10.0)
			var to_off: float = minf(from_off + 30.0, len - minf(4.0, (len - from_off) * 0.3))
			_append_lane(out, id, start, from_off)
			start = _graph.nearest_offset(lanes[i + 1], _graph.sample(id, to_off))
			continue
		_append_lane(out, id, start, end)
		start = 0.0
	return out


static func _append_lane(out: PackedVector3Array, id: int, from: float, to: float) -> void:
	var pts: PackedVector3Array = _graph.lane_points[id]
	_push(out, _graph.sample(id, from))
	var acc: float = 0.0
	for i: int in pts.size() - 1:
		var d: float = pts[i].distance_to(pts[i + 1])
		var n: int = maxi(1, ceili(d / ROUTE_STEP_M))
		for k: int in range(1, n + 1):
			var s: float = acc + d * float(k) / float(n)
			if s > from + 0.5 and s < to - 0.5:
				_push(out, pts[i].lerp(pts[i + 1], float(k) / float(n)))
		acc += d
	_push(out, _graph.sample(id, to))


static func _push(out: PackedVector3Array, p: Vector3) -> void:
	if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.4:
		out.append(p)


## Length of a waypoint list in metres.
static func route_length(points: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	return total


# --- Gates (bridges that open, level crossings, road blocks) ---------------------------------------------------------------

## A place where traffic can be stopped: cars wait [param half_m] before [param center] while the gate is closed.
static func add_gate(id: StringName, center: Vector3, half_m: float) -> void:
	warm_up()
	var lanes: PackedInt32Array = PackedInt32Array()
	var stops: PackedFloat32Array = PackedFloat32Array()
	for lane: int in lanes_near(center, half_m + CELL_M):
		var pts: PackedVector3Array = _graph.lane_points[lane]
		var acc: float = 0.0
		for i: int in pts.size() - 1:
			var q: Vector3 = Geometry3D.get_closest_point_to_segment(center, pts[i], pts[i + 1])
			if Vector2(q.x - center.x, q.z - center.z).length() < 16.0 and absf(q.y - center.y) < 3.0:
				var at: float = acc + pts[i].distance_to(q) - half_m
				if at > 0.0 or acc + pts[i].distance_to(q) > 1.0:
					lanes.append(lane)
					stops.append(maxf(at, 0.5))
				break
			acc += pts[i].distance_to(pts[i + 1])
	_gates[id] = {"center": center, "half": half_m, "closed": false, "lanes": lanes, "stops": stops}


## Opens or closes a gate; traffic stops before it. Unknown ids are ignored (false).
static func set_gate_closed(id: StringName, closed: bool) -> bool:
	warm_up()
	if not _gates.has(id):
		return false
	(_gates[id] as Dictionary)["closed"] = closed
	return true


static func is_gate_closed(id: StringName) -> bool:
	return _gates.has(id) and bool((_gates[id] as Dictionary)["closed"])


## {center, half, closed, lanes, stops} of a gate ({} = unknown).
static func get_gate(id: StringName) -> Dictionary:
	return _gates.get(id, {})


static func get_gate_ids() -> Array[StringName]:
	warm_up()
	var out: Array[StringName] = []
	for id: Variant in _gates.keys():
		out.append(id)
	return out


## Stops on lane [param lane]: Array of [gate id, offset where cars wait].
static func gates_on_lane(lane: int) -> Array[Array]:
	var out: Array[Array] = []
	for id: Variant in _gates.keys():
		var g: Dictionary = _gates[id]
		var lanes: PackedInt32Array = g["lanes"]
		var k: int = lanes.find(lane)
		if k >= 0:
			out.append([id, (g["stops"] as PackedFloat32Array)[k]])
	return out


## The freight line's level crossings: {id, position, yaw, road_id, link, half}.
static func get_rail_crossings() -> Array[Dictionary]:
	warm_up()
	return _crossings

class_name RoadNetwork
extends RefCounted
## The streets as a driver sees them: lanes with a direction, what they lead into, their traffic lights and street
## names. Everything in vehicles/ asks this class and nothing else, so the source can change: from_city() = every road of
## the city (CityRoads), from_graph() = any lane graph, from_points() = a track.
## The network in use is registered with set_active(); drivers get it with get_active().

const CELL_M: float = 40.0
const SAMPLE_M: float = 12.0
const U_TURN_COST_M: float = 60.0
const TURN_COST_M: float = 6.0
const LANE_CHANGE_COST_M: float = 25.0
## Length over which a driver slides into the next lane.
const LANE_CHANGE_M: float = 32.0
## What a row of parked cars takes from the road.
const PARKED_CAR_M: float = 2.05
## A closed gate (open bridge, train on the crossing) on a lane: only when there is no other way.
const GATE_COST_M: float = 900.0
## Every metre above or below counts as this many aside (bridges, tunnel, ramps).
const HEIGHT_WEIGHT: float = 3.0
const HEIGHT_FREE_M: float = 1.5
## Drivers wait this far before a gate.
const GATE_MARGIN_M: float = 1.0
const _ACTIVE_KEY: StringName = &"road_network"


## One directed lane.
class Lane:
	const USUAL_HALF_ROAD_M: float = 7.0
	var id: int = 0
	var points: PackedVector3Array = PackedVector3Array()
	var length: float = 0.0
	var junction: bool = false
	var next: PackedInt32Array = PackedInt32Array()
	var prev: PackedInt32Array = PackedInt32Array()
	var speed: float = 11.0
	## Index of the junction light at its end (-1 = none), the axis the light uses.
	var light: int = -1
	var axis: int = 0
	var street: StringName = &""
	## Junction index at its end / start (-1 = the street runs out).
	var end_junction: int = -1
	var closed: bool = false
	## A gate on it is shut just now: turn off before it, or wait.
	var gated: bool = false
	## The lanes beside it in the same direction (-1 = none).
	var left: int = -1
	var right: int = -1
	## From the middle of the lane to the curb, or to the parked cars along it.
	var side_room: float = 5.0
	## Alleys, yards and short cuts: only fugitives and their hunters take them.
	var shortcut: bool = false

	## Unit direction on the ground at [param offset].
	func direction(offset: float) -> Vector3:
		var left: float = offset
		for i: int in range(1, points.size()):
			var seg: Vector3 = points[i] - points[i - 1]
			var l: float = seg.length()
			if left <= l or i == points.size() - 1:
				seg.y = 0.0
				return seg.normalized()
			left -= l
		return Vector3.BACK

	func point(offset: float) -> Vector3:
		var left: float = maxf(offset, 0.0)
		for i: int in range(1, points.size()):
			var l: float = points[i - 1].distance_to(points[i])
			if left <= l or i == points.size() - 1:
				return points[i - 1].lerp(points[i], clampf(left / maxf(l, 0.001), 0.0, 1.0))
			left -= l
		return points[0]


## A place on a lane.
class Spot:
	var lane: Lane = null
	var offset: float = 0.0
	## Distance from the asked position to the lane.
	var distance: float = INF
	var position: Vector3 = Vector3.ZERO
	var direction: Vector3 = Vector3.BACK


## A way through the lanes.
class Route:
	var lanes: PackedInt32Array = PackedInt32Array()
	var points: PackedVector3Array = PackedVector3Array()
	var length: float = 0.0
	## Part of every lane that is driven (from, to), the lane changes worked in.
	var spans: PackedVector2Array = PackedVector2Array()

	func is_empty() -> bool:
		return points.size() < 2


var lanes: Array[Lane] = []
## Junction centres {center, x_street, z_street}.
var junctions: Array[Dictionary] = []
## Street id -> {name_key, axis, coord, from, to, half_road}.
var streets: Dictionary[StringName, Dictionary] = {}
## Traffic lights by junction light index (may be empty: drivers then only slow down).
var lights: Array[TrafficLight] = []
var half_road: float = 7.0
## The lanes know their streets themselves (from_graph with lane_streets).
var streets_by_lane: bool = false
## Gates of the city: id -> {center, half, lanes, closed}; the shut ones for the drivers' brakes.
var gates: Dictionary[StringName, Dictionary] = {}
var shut_gates: Array[Dictionary] = []
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}


## Registers the network every driver uses (null removes it).
static func set_active(network: RoadNetwork) -> void:
	VehicleCache.set_value(_ACTIVE_KEY, network)


## The network in use, or null.
static func get_active() -> RoadNetwork:
	return VehicleCache.get_value(_ACTIVE_KEY) as RoadNetwork


## Builds a network from a lane graph, the layout's streets (Array of {id, name_key, axis, coord, from, to,
## half_road}) and its junctions (Array of {center, x_street, z_street, light}). Streets that are not straight lines
## along an axis (the whole city, winding roads): give [param lane_streets], the street id of every lane.
static func from_graph(graph: TrafficLaneGraph, layout_streets: Array[Dictionary] = [], layout_junctions: Array[Dictionary] = [],
		lane_streets: Array[StringName] = []) -> RoadNetwork:
	var net: RoadNetwork = RoadNetwork.new()
	net.junctions = layout_junctions
	for s: Dictionary in layout_streets:
		net.streets[StringName(str(s.get("id", "")))] = s
		net.half_road = float(s.get("half_road", net.half_road))
	for i: int in graph.get_lane_count():
		var lane: Lane = Lane.new()
		lane.id = i
		lane.points = graph.lane_points[i]
		lane.length = graph.get_lane_length(i)
		lane.junction = graph.lane_junction[i]
		lane.next = graph.lane_next[i]
		lane.speed = graph.lane_speed_mps[i]
		lane.light = graph.lane_light[i]
		lane.axis = graph.lane_axis[i]
		lane.end_junction = lane.light
		net.lanes.append(lane)
	for lane: Lane in net.lanes:
		for n: int in lane.next:
			net.lanes[n].prev.append(lane.id)
		if lane.id < lane_streets.size():
			lane.street = lane_streets[lane.id]
			net.streets_by_lane = true
		elif not lane.junction:
			lane.street = net.street_at(lane.point(lane.length * 0.5), lane.direction(0.0))
		net._index_lane(lane)
	return net


## The whole city: every lane of CityRoads with its lane changes, junctions and gates. [param with_lights] = the lights of
## the running traffic (DistrictLife.lights), by the graph's light index.
static func from_city(with_lights: Array[TrafficLight] = []) -> RoadNetwork:
	var graph: CityLaneGraph = CityRoads.get_graph()
	var centers: Array[Dictionary] = []
	for node: CityRoadNet.RoadNode in graph.net.nodes:
		if node.car_arms().size() > 2:
			centers.append({"center": node.pos})
	var net: RoadNetwork = from_graph(graph, CityRoads.get_street_table(), centers, CityRoads.get_lane_streets())
	net.half_road = Lane.USUAL_HALF_ROAD_M
	net.lights = with_lights
	for lane: Lane in net.lanes:
		lane.left = graph.lane_left[lane.id]
		lane.right = graph.lane_right[lane.id]
		var link: int = graph.lane_link[lane.id]
		if link >= 0:
			var road: CityRoadNet.Road = graph.net.links[link].road
			lane.side_room = road.half - road.lane_offset(road.lanes - 1) - (PARKED_CAR_M if road.parking else 0.0)
	for id: StringName in CityRoads.get_gate_ids():
		net._add_gate(id)
	return net


func _add_gate(id: StringName) -> void:
	var g: Dictionary = CityRoads.get_gate(id)
	gates[id] = {"center": g["center"], "half": g["half"], "lanes": g["lanes"], "closed": false}


## Takes over which gates are shut now (VehicleWorld calls it a few times a second).
func refresh_gates() -> void:
	for id: StringName in CityRoads.get_gate_ids():
		if not gates.has(id):
			_add_gate(id)
		var g: Dictionary = gates[id]
		var shut: bool = CityRoads.is_gate_closed(id)
		if shut == bool(g["closed"]):
			continue
		g["closed"] = shut
		for lane: int in g["lanes"] as PackedInt32Array:
			lanes[lane].gated = shut
		if shut:
			shut_gates.append(g)
		else:
			shut_gates.erase(g)


## A closed or open test track from points (missions, race courses, tests): one lane per direction is not made.
static func from_points(points: PackedVector3Array, closed_loop: bool = false, speed: float = 14.0) -> RoadNetwork:
	var graph: TrafficLaneGraph = TrafficLaneGraph.new()
	var id: int = graph.add_lane(points, 0, -1.0, -1, false, speed)
	if closed_loop:
		graph.connect_lanes(id, id)
	return from_graph(graph)


func _index_lane(lane: Lane) -> void:
	var o: float = 0.0
	while true:
		var p: Vector3 = lane.point(o)
		var c: Vector2i = Vector2i(floori(p.x / CELL_M), floori(p.z / CELL_M))
		var list: PackedInt32Array = _cells.get(c, PackedInt32Array())
		if not list.has(lane.id):
			list.append(lane.id)
			_cells[c] = list
		if o >= lane.length:
			break
		o = minf(o + SAMPLE_M, lane.length)


## Adds a way that is not a street (an alley, a parking lot, a gap in a fence) between two lanes. Only fugitives
## and pursuers use it. Returns the lane.
func add_shortcut(points: PackedVector3Array, speed: float = 9.0) -> Lane:
	var lane: Lane = Lane.new()
	lane.id = lanes.size()
	lane.points = points
	for i: int in range(1, points.size()):
		lane.length += points[i - 1].distance_to(points[i])
	lane.speed = speed
	lane.shortcut = true
	var enter: Spot = nearest_lane(points[0], Vector3.ZERO)
	var leave: Spot = nearest_lane(points[points.size() - 1], Vector3.ZERO)
	lanes.append(lane)
	if enter != null:
		enter.lane.next.append(lane.id)
		lane.prev.append(enter.lane.id)
	if leave != null:
		lane.next.append(leave.lane.id)
		leave.lane.prev.append(lane.id)
	_index_lane(lane)
	return lane


## The lane nearest to [param position]. With a [param heading] lanes that run the same way are preferred (an
## opposite one counts 12 m farther). Null when nothing is within 160 m.
func nearest_lane(position: Vector3, heading: Vector3 = Vector3.ZERO, streets_only: bool = false) -> Spot:
	var best: Spot = null
	var best_score: float = INF
	var c: Vector2i = Vector2i(floori(position.x / CELL_M), floori(position.z / CELL_M))
	var flat: Vector3 = heading
	flat.y = 0.0
	flat = flat.normalized()
	for ring: int in 5:
		for dx: int in range(-ring, ring + 1):
			for dz: int in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				for id: int in _cells.get(c + Vector2i(dx, dz), PackedInt32Array()):
					var lane: Lane = lanes[id]
					if lane.closed or (streets_only and (lane.junction or lane.shortcut)):
						continue
					var spot: Spot = project(lane, position)
					var score: float = spot.distance + maxf(absf(position.y - spot.position.y) - HEIGHT_FREE_M, 0.0) * HEIGHT_WEIGHT
					if flat != Vector3.ZERO:
						score += (1.0 - spot.direction.dot(flat)) * 6.0
					if score < best_score:
						best_score = score
						best = spot
		if best != null and best_score < float(ring) * CELL_M:
			break
	return best


## The place on [param lane] nearest to [param position].
func project(lane: Lane, position: Vector3) -> Spot:
	var spot: Spot = Spot.new()
	spot.lane = lane
	var walked: float = 0.0
	for i: int in range(1, lane.points.size()):
		var a: Vector3 = lane.points[i - 1]
		var b: Vector3 = lane.points[i]
		var ab: Vector2 = Vector2(b.x - a.x, b.z - a.z)
		var l2: float = maxf(ab.length_squared(), 0.0001)
		var t: float = clampf(Vector2(position.x - a.x, position.z - a.z).dot(ab) / l2, 0.0, 1.0)
		var p: Vector3 = a.lerp(b, t)
		var d: float = Vector2(p.x - position.x, p.z - position.z).length()
		if d < spot.distance:
			spot.distance = d
			spot.position = p
			spot.offset = walked + a.distance_to(b) * t
			spot.direction = Vector3(ab.x, 0.0, ab.y).normalized()
		walked += a.distance_to(b)
	return spot


## The way from [param from] (driving along [param heading]) to [param to]: the shortest over the lanes.
## [param avoid] = places to stay away from (police cars, roadblocks): lanes near them cost [param avoid_cost_m]
## more. [param shortcuts] = alleys are allowed. An empty Route when there is none.
func find_route(from: Vector3, heading: Vector3, to: Vector3, avoid: Array[Vector3] = [], avoid_cost_m: float = 400.0,
		shortcuts: bool = false) -> Route:
	return _route_from(nearest_lane(from, heading), to, avoid, avoid_cost_m, shortcuts)


## Straight on (or as straight as it goes) at the end of [param lane]; null = the road ends.
func straight_on(lane: Lane) -> Lane:
	var best: Lane = null
	var best_dot: float = -INF
	var ahead: Vector3 = lane.direction(maxf(lane.length - 0.5, 0.0))
	for id: int in lane.next:
		var option: Lane = lanes[id]
		var dot: float = option.direction(maxf(option.length - 0.5, 0.0)).dot(ahead)
		if not option.closed and dot > best_dot:
			best_dot = dot
			best = option
	return best


## The lane to take at the end of [param lane] on the way to [param to] (-1 = none known).
func next_toward(lane: Lane, to: Vector3, avoid: Array[Vector3] = [], shortcuts: bool = false) -> int:
	var start: Spot = Spot.new()
	start.lane = lane
	start.offset = lane.length
	var route: Route = _route_from(start, to, avoid, 400.0, shortcuts)
	return route.lanes[1] if route.lanes.size() > 1 else -1


func _route_from(start: Spot, to: Vector3, avoid: Array[Vector3], avoid_cost_m: float, shortcuts: bool) -> Route:
	var route: Route = Route.new()
	var goal: Spot = nearest_lane(to, Vector3.ZERO, true)
	if start == null or goal == null:
		return route
	# The goal may be on either side of the street: take both lanes there.
	var goals: Dictionary[int, Spot] = {goal.lane.id: goal}
	var across: Spot = nearest_lane(to, -goal.direction, true)
	if across != null and across.distance < goal.distance + half_road * 1.2:
		goals[across.lane.id] = across
	if goals.has(start.lane.id) and goals[start.lane.id].offset >= start.offset:
		route.lanes = PackedInt32Array([start.lane.id])
		_fill_points(route, start.offset, goals[start.lane.id].offset)
		return route
	var room_to_change: bool = start.lane.length - start.offset > LANE_CHANGE_COST_M
	var dist: Dictionary[int, float] = {start.lane.id: 0.0}
	var came: Dictionary[int, int] = {}
	# Lanes to look at, sorted by minus (estimated length in 1/16 m << 20 | lane): the best one is at the end.
	var open: PackedInt64Array = PackedInt64Array([-_open_key(0.0, start.lane, to)])
	var done: Dictionary[int, bool] = {}
	var found: int = -1
	while not open.is_empty():
		var current: int = -open[open.size() - 1] & 0xFFFFF
		open.resize(open.size() - 1)
		if done.has(current):
			continue
		done[current] = true
		if goals.has(current) and current != start.lane.id:
			found = current
			break
		var here: Lane = lanes[current]
		var options: PackedInt32Array = here.next
		var turns: int = options.size()
		if here.left >= 0 or here.right >= 0:
			if current != start.lane.id or room_to_change:
				options = options.duplicate()
				if here.left >= 0:
					options.append(here.left)
				if here.right >= 0:
					options.append(here.right)
		for k: int in options.size():
			var n: int = options[k]
			var to_lane: Lane = lanes[n]
			if to_lane.closed or done.has(n) or (to_lane.shortcut and not shortcuts):
				continue
			# dist = way to the end of the lane; the lane beside ends at about the same place.
			var cost: float = dist[current] + LANE_CHANGE_COST_M
			if k < turns:
				cost = dist[current] + to_lane.length + (TURN_COST_M if to_lane.junction and to_lane.points.size() > 2 else 0.0)
				if to_lane.gated:
					cost += GATE_COST_M
			for a: Vector3 in avoid:
				var near: float = project(to_lane, a).distance
				if near < 25.0:
					cost += avoid_cost_m
			if cost < dist.get(n, INF):
				dist[n] = cost
				came[n] = current
				var key: int = -_open_key(cost, to_lane, to)
				open.insert(open.bsearch(key), key)
		# The start lane itself can be the goal after a trip round the block.
		if goals.has(start.lane.id) and here.next.has(start.lane.id):
			came[-1] = current
			found = -1
			break
	if found < 0 and not came.has(-1):
		return route
	var order: Array[int] = []
	var step: int = found if found >= 0 else start.lane.id
	if found < 0:
		order.append(start.lane.id)
		step = came[-1]
	while step != start.lane.id:
		order.push_front(step)
		step = came[step]
	order.push_front(start.lane.id)
	route.lanes = PackedInt32Array(order)
	_fill_points(route, start.offset, goals[order[order.size() - 1]].offset)
	return route


static func _open_key(cost: float, lane: Lane, to: Vector3) -> int:
	return (int((cost + lane.points[lane.points.size() - 1].distance_to(to)) * 16.0) << 20) | lane.id


func _fill_points(route: Route, from_offset: float, to_offset: float) -> void:
	var count: int = route.lanes.size()
	var start: float = from_offset
	for k: int in count:
		var lane: Lane = lanes[route.lanes[k]]
		var end: float = to_offset if k == count - 1 else lane.length
		var next_start: float = 0.0
		if _is_change(route, k):
			# Lane changes share what is left of the street (the goal may lie on it): a straight piece, then he slides over.
			var changes: int = 1
			while _is_change(route, k + changes):
				changes += 1
			var limit: float = lane.length
			if k + changes == count - 1:
				limit = project(lane, lanes[route.lanes[count - 1]].point(to_offset)).offset
			var share: float = maxf(limit - 3.0 - start, 0.0) / float(changes)
			end = start + minf(share * 0.25, 10.0)
			next_start = project(lanes[route.lanes[k + 1]], lane.point(end + minf(share * 0.7, LANE_CHANGE_M))).offset
		route.spans.append(Vector2(start, maxf(end, start)))
		append_lane_points(route.points, lane, start, end)
		start = next_start
	for i: int in range(1, route.points.size()):
		route.length += route.points[i - 1].distance_to(route.points[i])


func _is_change(route: Route, k: int) -> bool:
	if k >= route.lanes.size() - 1:
		return false
	var lane: Lane = lanes[route.lanes[k]]
	return lane.left == route.lanes[k + 1] or lane.right == route.lanes[k + 1]


## Adds the points of [param lane] between two offsets to [param out], about every 6 m.
func append_lane_points(out: PackedVector3Array, lane: Lane, from_offset: float, to_offset: float) -> void:
	const STEP: float = 6.0
	var marks: Array[float] = [from_offset]
	var walked: float = 0.0
	for i: int in range(1, lane.points.size()):
		var l: float = lane.points[i - 1].distance_to(lane.points[i])
		var pieces: int = maxi(1, ceili(l / STEP))
		for k: int in pieces:
			var o: float = walked + l * float(k + 1) / float(pieces)
			if o > from_offset + 0.5 and o < to_offset - 0.5:
				marks.append(o)
		walked += l
	marks.append(maxf(to_offset, from_offset))
	for o: float in marks:
		var p: Vector3 = lane.point(o)
		if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.4:
			out.append(p)


## The junction nearest to [param position] (index, -1 = none).
func nearest_junction(position: Vector3) -> int:
	var best: int = -1
	var best_d: float = INF
	for i: int in junctions.size():
		var d: float = (junctions[i]["center"] as Vector3).distance_squared_to(position)
		if d < best_d:
			best_d = d
			best = i
	return best


## Id of the street at [param position]; with a [param heading] the one that runs that way (in a junction).
func street_at(position: Vector3, heading: Vector3 = Vector3.ZERO) -> StringName:
	if streets_by_lane:
		var spot: Spot = nearest_lane(position, heading)
		return spot.lane.street if spot != null and spot.distance < half_road * 3.0 else &""
	var best: StringName = &""
	var best_d: float = INF
	for id: StringName in streets.keys():
		var s: Dictionary = streets[id]
		var along_x: bool = int(s["axis"]) == 0
		var along: float = position.x if along_x else position.z
		if along < float(s["from"]) - 5.0 or along > float(s["to"]) + 5.0:
			continue
		var d: float = absf((position.z if along_x else position.x) - float(s["coord"]))
		if heading != Vector3.ZERO:
			var aligned: bool = absf(heading.x) > absf(heading.z)
			if aligned != along_x:
				d += half_road
		if d < best_d:
			best_d = d
			best = id
	return best if best_d < half_road * 3.0 else &""


## Name of a street for the radio, already translated ("" when unknown).
func street_name(id: StringName) -> String:
	if not streets.has(id):
		return ""
	return String(TranslationServer.translate(StringName(str(streets[id].get("name_key", "")))))


## Translation key of the compass direction of [param heading] (north = -Z).
static func compass_key(heading: Vector3) -> String:
	if absf(heading.x) > absf(heading.z):
		return "CHASE_DIR_EAST" if heading.x > 0.0 else "CHASE_DIR_WEST"
	return "CHASE_DIR_SOUTH" if heading.z > 0.0 else "CHASE_DIR_NORTH"


## The light state for a driver on [param lane] (GREEN when there is no light).
func light_state(lane: Lane) -> int:
	if lane.light < 0 or lane.light >= lights.size() or lights[lane.light] == null or not is_instance_valid(lights[lane.light]):
		return TrafficLight.LightState.GREEN
	# A light that only blinks at night holds nobody.
	if lights[lane.light].is_flashing():
		return TrafficLight.LightState.GREEN
	return lights[lane.light].get_state(lane.axis)


## Metres from [param from] (then along [param path] from point [param index]) to the place to wait at before a shut gate; INF = none
## within [param reach].
func gate_distance(from: Vector3, path: PackedVector3Array, index: int, reach: float) -> float:
	var best: float = INF
	for g: Dictionary in shut_gates:
		var center: Vector3 = g["center"]
		if from.distance_to(center) > reach + float(g["half"]) + 20.0:
			continue
		var walked: float = 0.0
		var a: Vector3 = from
		for i: int in range(index, path.size()):
			var b: Vector3 = path[i]
			var q: Vector3 = Geometry3D.get_closest_point_to_segment(center, a, b)
			if Vector2(q.x - center.x, q.z - center.z).length() < Lane.USUAL_HALF_ROAD_M and absf(q.y - center.y) < 6.0:
				var d: float = walked + a.distance_to(q) - float(g["half"]) - GATE_MARGIN_M
				if d > -float(g["half"]):
					best = minf(best, d)
				break
			walked += a.distance_to(b)
			if walked > reach + float(g["half"]):
				break
			a = b
	return best


## Street lanes within [param radius] of [param position].
func lanes_near(position: Vector3, radius: float) -> Array[Lane]:
	var out: Array[Lane] = []
	var seen: Dictionary[int, bool] = {}
	var r: int = ceili(radius / CELL_M)
	var c: Vector2i = Vector2i(floori(position.x / CELL_M), floori(position.z / CELL_M))
	for dx: int in range(-r, r + 1):
		for dz: int in range(-r, r + 1):
			for id: int in _cells.get(c + Vector2i(dx, dz), PackedInt32Array()):
				if seen.has(id) or lanes[id].junction:
					continue
				seen[id] = true
				if project(lanes[id], position).distance <= radius:
					out.append(lanes[id])
	return out

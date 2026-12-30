class_name CityLaneGraph
extends TrafficLaneGraph
## Traffic lanes of the whole city, built from the CityRoadNet (all districts + bridges, tunnel, ring road, highway).
## Every road piece between two junctions has `lanes` lanes per direction on its right-hand side; a lane ends at the
## stop line of the next junction. Inside a junction short connector lanes lead on: straight, right (from the outer
## lane) and left (from the inner lane). At a district border lanes join directly; at a dead end a U-turn leads back,
## so no lane is ever dead. The base arrays (points, next, yield, light, speed) are what TrafficManager drives on.

enum Rule { NONE, LIGHT, STOP, YIELD }
enum Turn { NONE, STRAIGHT, RIGHT, LEFT, U_TURN }

const STRAIGHT_DEG: float = 35.0
const TURN_STEPS: int = 9
## Round of a turning place: points on the half circle, and the car\'s line from its edge.
const ROUND_STEPS: int = 10
const TURN_EDGE_M: float = 2.9
const SIDE_ACCEL_MPS2: float = 2.6
const MIN_TURN_SPEED_MPS: float = 3.2
## Where a road loses or gains a lane, the lane slides over within this length (m).
const MERGE_M: float = 26.0

## Per lane: what stops cars at its end.
@export var lane_rule: PackedInt32Array = PackedInt32Array()
## Neighbour lanes in the same direction (-1 = none).
@export var lane_left: PackedInt32Array = PackedInt32Array()
@export var lane_right: PackedInt32Array = PackedInt32Array()
## CityRoadNet link of the lane (-1 = connector), district, turn of a connector, node of a connector.
@export var lane_link: PackedInt32Array = PackedInt32Array()
@export var lane_district: PackedInt32Array = PackedInt32Array()
@export var lane_turn: PackedInt32Array = PackedInt32Array()
@export var lane_node: PackedInt32Array = PackedInt32Array()
## Length of every lane (m).
@export var lane_length: PackedFloat32Array = PackedFloat32Array()

## Lanes between junctions (not connectors).
var segment_lanes: PackedInt32Array = PackedInt32Array()
## Junctions with a traffic light: node index per light index, and the other way round.
var light_nodes: PackedInt32Array = PackedInt32Array()
var light_of_node: Dictionary[int, int] = {}
## Per light: turn of the junction (rad; its local X / Z axes run along the two streets), half width of the street
## along local Z (x) and along local X (y), and which axis is the main road (StreetKit.AXIS_X / AXIS_Z).
var light_yaw: PackedFloat32Array = PackedFloat32Array()
var light_half: PackedVector2Array = PackedVector2Array()
var light_main_axis: PackedInt32Array = PackedInt32Array()
var net: CityRoadNet = null

## Lane ids per link: "in travel direction a -> b" and "b -> a", from the innermost lane out.
var _forward: Array[PackedInt32Array] = []
var _back: Array[PackedInt32Array] = []


static func from_network(network: CityRoadNet) -> CityLaneGraph:
	var g: CityLaneGraph = CityLaneGraph.new()
	g.net = network
	g._build()
	return g


## Lanes of link [param link] that travel from its node a to b ([param forward]) or back, innermost first.
func lanes_of_link(link: int, forward: bool) -> PackedInt32Array:
	return _forward[link] if forward else _back[link]


func _build() -> void:
	for n: CityRoadNet.RoadNode in net.nodes:
		if n.control == CityRoadNet.Rule.LIGHT:
			light_of_node[n.index] = light_nodes.size()
			light_nodes.append(n.index)
			_measure_light(n)
	for l: CityRoadNet.Link in net.links:
		_forward.append(PackedInt32Array())
		_back.append(PackedInt32Array())
		if l.road.cars:
			_link_lanes(l)
	for n2: CityRoadNet.RoadNode in net.nodes:
		_node_lanes(n2)


## Turn, widths and main road of a junction with a light.
func _measure_light(n: CityRoadNet.RoadNode) -> void:
	var main: CityRoadNet.Arm = null
	for a: CityRoadNet.Arm in n.car_arms():
		if main == null or a.link.road.rank > main.link.road.rank or (a.link.road.rank == main.link.road.rank and a.link.road.half > main.link.road.half + 0.1):
			main = a
	var along_x: bool = absf(main.dir.x) >= absf(main.dir.y)
	# Local X runs along the main road when that road runs east-west, local Z when it runs north-south.
	var x_dir: Vector2 = main.dir * signf(main.dir.x) if along_x else Vector2(main.dir.y, -main.dir.x) * signf(main.dir.y)
	light_yaw.append(atan2(-x_dir.y, x_dir.x))
	light_main_axis.append(StreetKit.AXIS_X if along_x else StreetKit.AXIS_Z)
	var half: Vector2 = Vector2(3.0, 3.0)
	for a2: CityRoadNet.Arm in n.car_arms():
		if _light_axis(light_yaw.size() - 1, a2.dir) == StreetKit.AXIS_X:
			half.y = maxf(half.y, a2.link.road.half)
		else:
			half.x = maxf(half.x, a2.link.road.half)
	light_half.append(half)


## Which of the two phases of light [param light] serves a road that leaves the junction towards [param dir].
func _light_axis(light: int, dir: Vector2) -> int:
	var x_dir: Vector2 = Vector2(cos(light_yaw[light]), -sin(light_yaw[light]))
	return StreetKit.AXIS_X if absf(dir.dot(x_dir)) > 0.7071 else StreetKit.AXIS_Z


func _add(points: PackedVector3Array, axis: int, speed: float, junction: bool) -> int:
	var id: int = add_lane(points, axis, -1.0, -1, junction, speed)
	lane_rule.append(Rule.NONE)
	lane_left.append(-1)
	lane_right.append(-1)
	lane_link.append(-1)
	lane_district.append(0)
	lane_turn.append(Turn.NONE)
	lane_node.append(-1)
	lane_length.append(get_lane_length(id))
	return id


func _link_lanes(l: CityRoadNet.Link) -> void:
	var road: CityRoadNet.Road = l.road
	var d: Vector3 = l.pts[l.pts.size() - 1] - l.pts[0]
	var axis: int = StreetKit.AXIS_X if absf(d.x) >= absf(d.z) else StreetKit.AXIS_Z
	for dir: int in [0, 1]:
		var fwd: bool = dir == 0
		var s0: float = l.stop_a if fwd else l.stop_b
		var s1: float = l.length - (l.stop_b if fwd else l.stop_a)
		var ids: PackedInt32Array = PackedInt32Array()
		for k: int in road.lanes:
			var pts: PackedVector3Array = _offset_points(l, s0, s1, road.lane_offset(k), fwd)
			var id: int = _add(pts, axis, road.speed_mps, false)
			lane_link[id] = l.index
			lane_district[id] = road.district
			segment_lanes.append(id)
			ids.append(id)
			var end_node: CityRoadNet.RoadNode = net.nodes[l.b if fwd else l.a]
			var arm: CityRoadNet.Arm = _arm_of(end_node, l, not fwd)
			if end_node.control == CityRoadNet.Rule.LIGHT:
				lane_rule[id] = Rule.LIGHT
				lane_light[id] = light_of_node[end_node.index]
				lane_axis[id] = _light_axis(lane_light[id], arm.dir)
				lane_stop_offset[id] = lane_length[id]
			elif arm != null and RoadMesher._must_stop(end_node, arm):
				lane_rule[id] = Rule.STOP if end_node.control == CityRoadNet.Rule.STOP else Rule.YIELD
				lane_stop_offset[id] = lane_length[id]
		for k2: int in ids.size():
			if k2 > 0:
				lane_left[ids[k2]] = ids[k2 - 1]
			if k2 < ids.size() - 1:
				lane_right[ids[k2]] = ids[k2 + 1]
		if fwd:
			_forward[l.index] = ids
		else:
			_back[l.index] = ids


static func _arm_of(n: CityRoadNet.RoadNode, l: CityRoadNet.Link, at_start: bool) -> CityRoadNet.Arm:
	for a: CityRoadNet.Arm in n.arms:
		if a.link == l and a.at_start == at_start:
			return a
	return null


## Lane centre points between two stations (distances from node a), [param off] right of the travel direction.
static func _offset_points(l: CityRoadNet.Link, from_a: float, to_a: float, off: float, fwd: bool) -> PackedVector3Array:
	# In travel order: stations measured from node a.
	var a: float = from_a if fwd else l.length - from_a
	var b: float = to_a if fwd else l.length - to_a
	var lo: float = minf(a, b)
	var hi: float = maxf(a, b)
	var st: PackedFloat32Array = PackedFloat32Array([lo])
	for s: float in l.cum:
		if s > lo + 0.5 and s < hi - 0.5:
			st.append(s)
	st.append(hi)
	var out: PackedVector3Array = PackedVector3Array()
	for s2: float in st:
		var f: RoadMesher.Frame = RoadMesher.frame_at(l, s2)
		out.append(f.p + f.r * (off if fwd else -off))
	if not fwd:
		out.reverse()
	return out


# --- Junctions -----------------------------------------------------------------------------------------------------------

func _incoming(n: CityRoadNet.RoadNode, a: CityRoadNet.Arm) -> PackedInt32Array:
	return _back[a.link.index] if a.at_start else _forward[a.link.index]


func _outgoing(n: CityRoadNet.RoadNode, a: CityRoadNet.Arm) -> PackedInt32Array:
	return _forward[a.link.index] if a.at_start else _back[a.link.index]


func _node_lanes(n: CityRoadNet.RoadNode) -> void:
	var arms: Array[CityRoadNet.Arm] = n.car_arms()
	if arms.is_empty():
		return
	if arms.size() == 1:
		_u_turn(n, arms[0])
		return
	if n.control == CityRoadNet.Rule.JOINT:
		var joined: Array[Dictionary] = []
		for i: int in 2:
			var ins: PackedInt32Array = _incoming(n, arms[i])
			var outs: PackedInt32Array = _outgoing(n, arms[1 - i])
			for k: int in mini(ins.size(), outs.size()):
				connect_lanes(ins[k], outs[k])
			# The road loses a lane: it slides over into its neighbour and gives way to it.
			for k3: int in range(outs.size(), ins.size()):
				_trim(ins[k3], false)
				_connector(n, ins[k3], outs[outs.size() - 1], Turn.STRAIGHT, i, 1 - i, joined)
				_yield_once(int(joined[joined.size() - 1]["lane"]), ins[outs.size() - 1])
			# The road gains a lane: the outer lane also leads into the new one.
			for k2: int in range(ins.size(), outs.size()):
				_trim(outs[k2], true)
				_connector(n, ins[ins.size() - 1], outs[k2], Turn.STRAIGHT, i, 1 - i, joined)
		return
	# Connectors of every arm: {turn, lane, from arm, to arm}.
	var made: Array[Dictionary] = []
	for i2: int in arms.size():
		_arm_connectors(n, arms, i2, made)
	for i3: int in arms.size():
		_feed_lanes(n, arms, i3, made)
	_yields(n, arms, made)


## Shortens a lane by MERGE_M at its start or end (at most two fifths of it).
func _trim(lane: int, at_start: bool) -> void:
	var len: float = lane_length[lane]
	var cut: float = minf(MERGE_M, len * 0.4)
	var a: float = cut if at_start else 0.0
	var b: float = len if at_start else len - cut
	var pts: PackedVector3Array = PackedVector3Array([sample(lane, a)])
	var acc: float = 0.0
	for i: int in range(1, lane_points[lane].size()):
		acc += lane_points[lane][i - 1].distance_to(lane_points[lane][i])
		if acc > a + 0.3 and acc < b - 0.3:
			pts.append(lane_points[lane][i])
	pts.append(sample(lane, b))
	lane_points[lane] = pts
	lane_length[lane] = get_lane_length(lane)
	if lane_stop_offset[lane] >= 0.0:
		lane_stop_offset[lane] = lane_length[lane]


## Lanes that lead away and that no connector reached (the middle lane after a T junction, a road that gains lanes)
## get one from the lane that already leads into their neighbour.
func _feed_lanes(n: CityRoadNet.RoadNode, arms: Array[CityRoadNet.Arm], j: int, made: Array[Dictionary]) -> void:
	var outs: PackedInt32Array = _outgoing(n, arms[j])
	for k: int in outs.size():
		var fed: bool = false
		var near: Dictionary = {}
		for c: Dictionary in made:
			if int(c["to"]) == outs[k]:
				fed = true
			elif absi(outs.find(int(c["to"])) - k) == 1 and outs.has(int(c["to"])):
				near = c
		if not fed and not near.is_empty():
			_connector(n, int(near["from"]), outs[k], int(near["turn"]), int(near["i"]), j, made)


func _arm_connectors(n: CityRoadNet.RoadNode, arms: Array[CityRoadNet.Arm], i: int, made: Array[Dictionary]) -> void:
	var a: CityRoadNet.Arm = arms[i]
	var ins: PackedInt32Array = _incoming(n, a)
	if ins.is_empty():
		return
	var heading: Vector2 = -a.dir
	var used: Dictionary[int, bool] = {}
	var choices: Array[Array] = []
	for j: int in arms.size():
		if j == i or _outgoing(n, arms[j]).is_empty():
			continue
		# Screen-like axes (x east, z south): a positive angle turns right.
		var deg: float = rad_to_deg(heading.angle_to(arms[j].dir))
		var turn: int = Turn.STRAIGHT if absf(deg) < STRAIGHT_DEG or arms.size() == 2 else (Turn.RIGHT if deg > 0.0 else Turn.LEFT)
		choices.append([turn, j, deg])
	for c: Array in choices:
		var outs: PackedInt32Array = _outgoing(n, arms[int(c[1])])
		match int(c[0]):
			Turn.STRAIGHT:
				for k: int in ins.size():
					_connector(n, ins[k], outs[mini(k, outs.size() - 1)], Turn.STRAIGHT, i, int(c[1]), made)
					used[k] = true
			Turn.RIGHT:
				_connector(n, ins[ins.size() - 1], outs[outs.size() - 1], Turn.RIGHT, i, int(c[1]), made)
				used[ins.size() - 1] = true
			Turn.LEFT:
				_connector(n, ins[0], outs[0], Turn.LEFT, i, int(c[1]), made)
				used[0] = true
	if choices.is_empty():
		for k2: int in ins.size():
			_connector(n, ins[k2], _outgoing(n, a)[k2], Turn.U_TURN, i, i, made)
		return
	# Lanes left without a way on (the middle lanes at a T junction) share the nearest turn.
	for k3: int in ins.size():
		if used.has(k3):
			continue
		var best: Array = choices[0]
		for c2: Array in choices:
			var want: int = Turn.LEFT if k3 < ins.size() / 2.0 else Turn.RIGHT
			if int(c2[0]) == want:
				best = c2
		var outs2: PackedInt32Array = _outgoing(n, arms[int(best[1])])
		_connector(n, ins[k3], outs2[mini(k3, outs2.size() - 1)], int(best[0]), i, int(best[1]), made)


func _connector(n: CityRoadNet.RoadNode, from: int, to: int, turn: int, i: int, j: int, made: Array[Dictionary]) -> void:
	var fp: PackedVector3Array = lane_points[from]
	var tp: PackedVector3Array = lane_points[to]
	var p0: Vector3 = fp[fp.size() - 1]
	var p3: Vector3 = tp[0]
	var d0: Vector3 = (p0 - fp[fp.size() - 2]).normalized()
	var d3: Vector3 = (tp[1] - p3).normalized()
	var gap: float = p0.distance_to(p3)
	var pts: PackedVector3Array = PackedVector3Array()
	if gap < 0.4:
		pts = PackedVector3Array([p0, p0 + d0 * 0.4])
	elif turn == Turn.STRAIGHT and d0.dot(d3) > 0.999 and absf((p3 - p0).normalized().dot(d0)) > 0.9999:
		pts = PackedVector3Array([p0, p3])
	else:
		var h: float = gap * (0.42 if turn != Turn.U_TURN else 1.1)
		var p1: Vector3 = p0 + d0 * h
		var p2: Vector3 = p3 - d3 * h
		for k: int in TURN_STEPS + 1:
			var t: float = float(k) / float(TURN_STEPS)
			var u: float = 1.0 - t
			var q: Vector3 = p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t
			q.y = lerpf(p0.y, p3.y, t)
			pts.append(q)
	var speed: float = minf(lane_speed_mps[from], lane_speed_mps[to])
	if turn != Turn.STRAIGHT or absf(d0.angle_to(d3)) > 0.25:
		var ang: float = maxf(absf(d0.angle_to(d3)), 0.2)
		var radius: float = gap / (2.0 * sin(minf(ang, PI) * 0.5))
		speed = clampf(sqrt(SIDE_ACCEL_MPS2 * maxf(radius, 1.0)), MIN_TURN_SPEED_MPS, speed)
	var id: int = _add(pts, lane_axis[from], speed, true)
	lane_district[id] = lane_district[from]
	lane_turn[id] = turn
	lane_node[id] = n.index
	connect_lanes(from, id)
	connect_lanes(id, to)
	made.append({"turn": turn, "lane": id, "from": from, "to": to, "i": i, "j": j})


func _u_turn(n: CityRoadNet.RoadNode, a: CityRoadNet.Arm) -> void:
	var made: Array[Dictionary] = []
	var ins: PackedInt32Array = _incoming(n, a)
	var outs: PackedInt32Array = _outgoing(n, a)
	for k: int in ins.size():
		_connector(n, ins[k], outs[k], Turn.U_TURN, 0, 0, made)
		if n.turn_radius > 0.0:
			_round_turn(n, int(made[made.size() - 1]["lane"]))


## Reshapes the U-turn [param lane] into a round of the turning place: out to the right, a half circle, back in.
func _round_turn(n: CityRoadNet.RoadNode, lane: int) -> void:
	var old: PackedVector3Array = lane_points[lane]
	var p0: Vector3 = old[0]
	var p3: Vector3 = old[old.size() - 1]
	var d0: Vector3 = (n.turn_center - (p0 + p3) * 0.5) * Vector3(1.0, 0.0, 1.0)
	d0 = d0.normalized()
	var right: Vector3 = Vector3(-d0.z, 0.0, d0.x)
	var r: float = n.turn_radius - TURN_EDGE_M
	var pts: PackedVector3Array = PackedVector3Array()
	_bezier(pts, p0, d0, n.turn_center + right * r, d0)
	for k: int in range(1, ROUND_STEPS):
		var ang: float = PI * float(k) / float(ROUND_STEPS)
		pts.append(n.turn_center + right * cos(ang) * r + d0 * sin(ang) * r)
	_bezier(pts, n.turn_center - right * r, -d0, p3, -d0)
	lane_points[lane] = pts
	lane_length[lane] = get_lane_length(lane)
	lane_speed_mps[lane] = clampf(sqrt(SIDE_ACCEL_MPS2 * r), MIN_TURN_SPEED_MPS, lane_speed_mps[lane])


static func _bezier(pts: PackedVector3Array, p0: Vector3, d0: Vector3, p3: Vector3, d3: Vector3) -> void:
	var h: float = p0.distance_to(p3) * 0.42
	for k: int in 6:
		var t: float = float(k) / 5.0
		pts.append(p0.bezier_interpolate(p0 + d0 * h, p3 - d3 * h, p3, t))


## Who waits for whom inside a junction.
func _yields(n: CityRoadNet.RoadNode, arms: Array[CityRoadNet.Arm], made: Array[Dictionary]) -> void:
	var minor: Array[bool] = []
	for a: CityRoadNet.Arm in arms:
		minor.append(n.control != CityRoadNet.Rule.LIGHT and RoadMesher._must_stop(n, a))
	var all_minor: bool = not minor.has(false)
	for c: Dictionary in made:
		var i: int = int(c["i"])
		var turn: int = int(c["turn"])
		for o: Dictionary in made:
			var oi: int = int(o["i"])
			if oi == i:
				continue
			var oncoming: bool = arms[i].dir.dot(arms[oi].dir) < -0.6
			var same_exit: bool = int(o["j"]) == int(c["j"])
			var crosses: bool = same_exit or _paths_cross(int(c["lane"]), int(o["lane"]))
			if not crosses:
				continue
			var give: bool = false
			if n.control == CityRoadNet.Rule.LIGHT:
				give = turn == Turn.LEFT and oncoming and int(o["turn"]) != Turn.LEFT
			elif minor[i] and not minor[oi]:
				give = true
			elif minor[i] == minor[oi] and turn == Turn.LEFT and oncoming and int(o["turn"]) != Turn.LEFT:
				give = true
			if give:
				_yield_once(int(c["lane"]), int(o["lane"]))
				_yield_once(int(c["lane"]), int(o["from"]))
			elif all_minor:
				# All-way stop: only what is already inside.
				_yield_once(int(c["lane"]), int(o["lane"]))


func _yield_once(lane: int, other: int) -> void:
	if not lane_yield[lane].has(other):
		add_yield(lane, other)


func _paths_cross(a: int, b: int) -> bool:
	var pa: PackedVector3Array = lane_points[a]
	var pb: PackedVector3Array = lane_points[b]
	for i: int in pa.size() - 1:
		for j: int in pb.size() - 1:
			var h: Vector2 = CityRoadNet._cross(pa[i], pa[i + 1], pb[j], pb[j + 1])
			if h.x >= 0.0 and h.x <= 1.0 and h.y >= 0.0 and h.y <= 1.0:
				return true
	return false


## Point at distance [param off] along a lane.
func sample(lane: int, off: float) -> Vector3:
	var pts: PackedVector3Array = lane_points[lane]
	var left: float = maxf(off, 0.0)
	for i: int in pts.size() - 1:
		var d: float = pts[i].distance_to(pts[i + 1])
		if left <= d and d > 0.0:
			return pts[i].lerp(pts[i + 1], left / d)
		left -= d
	return pts[pts.size() - 1]


## Distance along [param lane] of its point nearest to [param p].
func nearest_offset(lane: int, p: Vector3) -> float:
	return offset_on(lane_points[lane], p)


## Distance along the polyline [param pts] of its point nearest to [param p].
static func offset_on(pts: PackedVector3Array, p: Vector3) -> float:
	var best: float = INF
	var out: float = 0.0
	var acc: float = 0.0
	for i: int in pts.size() - 1:
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
		var d: float = q.distance_squared_to(p)
		if d < best:
			best = d
			out = acc + pts[i].distance_to(q)
		acc += pts[i].distance_to(pts[i + 1])
	return out

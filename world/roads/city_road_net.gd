class_name CityRoadNet
extends RefCounted
## The roads of the whole city as one network: every street and path of every district layout plus the city
## frame (bridges, tunnel, ring road, coast road, highway) becomes a Road; where roads meet, a Node; the piece
## of a road between two nodes, a Link. The chunk generator builds the asphalt, the sidewalks and the crossings
## from it, and CityLaneGraph builds the traffic lanes from it, so geometry and traffic always agree.
##
## Rules for meeting roads: two centre lines that cross (or an end that reaches within `half_road + sidewalk +
## 2 m` of another centre line) at about the same height make a junction; two ends within 1.5 m of each other
## that continue the same way make a joint (a district border: traffic drives straight on, nothing is drawn).

enum Rule { END, JOINT, BEND, LIGHT, STOP, YIELD }

const KIND_HIGHWAY: StringName = &"highway"
const KIND_AVENUE: StringName = &"avenue"
const KIND_STREET: StringName = &"street"
const KIND_LANE: StringName = &"lane"
const KIND_TRACK: StringName = &"track"
const KIND_ALLEY: StringName = &"alley"
## Rank of each kind: at a junction the higher rank has the right of way.
const RANKS: Dictionary[StringName, int] = {
	KIND_HIGHWAY: 5, KIND_AVENUE: 4, KIND_STREET: 3, KIND_LANE: 2, KIND_TRACK: 1, KIND_ALLEY: 0}
const DEFAULT_SPEED_KMH: Dictionary[StringName, float] = {
	KIND_HIGHWAY: 90.0, KIND_AVENUE: 50.0, KIND_STREET: 40.0, KIND_LANE: 30.0, KIND_TRACK: 30.0, KIND_ALLEY: 5.0}

const SAME_SPOT_M: float = 1.5
const LEVEL_M: float = 2.5
const SNAP_EXTRA_M: float = 2.0
const LANE_WIDTH_M: float = 3.4
const PARKED_LANE_CENTRE_M: float = 1.75
const CORNER_RADIUS_M: float = 2.5
const CORNER_RADIUS_HIGHWAY_M: float = 8.0
const CROSSWALK_FROM_M: float = 0.6
const CROSSWALK_LENGTH_M: float = 3.2
const STOP_AFTER_CROSSWALK_M: float = 1.0
const STOP_PLAIN_M: float = 1.6
const PATH_STEP_M: float = 6.0
const LEVEL_BLEND_M: float = 18.0
const MAX_CUT_M: float = 40.0
const FLAT_Y: float = 0.02


## One road as the layouts describe it.
class Road:
	var id: StringName = &""
	var name_key: String = ""
	var district: int = 0
	var kind: StringName = KIND_STREET
	var rank: int = 3
	## The first / last point is also the end of another road.
	var start_joined: bool = false
	var end_joined: bool = false
	var pts: PackedVector3Array = PackedVector3Array()
	var half: float = 7.0
	var sidewalk: float = 4.0
	var lanes: int = 1
	var median: float = 0.0
	var parking: bool = false
	var surface: StringName = &"asphalt"
	var speed_mps: float = 11.0
	var lamps: bool = true
	var trees: bool = false
	var signals: bool = true
	var cars: bool = true
	var guard_rail: StringName = &""
	var shoulder: float = 1.0
	## Traffic gate that can close this road (&"harbor_bridge", a level crossing...), "" = none.
	var gate: StringName = &""
	## Geometry flags: bridge decks and the tunnel are built by their own builders.
	var no_mesh: bool = false
	var tunnel: bool = false
	## What stands at a dead end of this road: &"barrier" (a closed road) or &"open" (a gate, a yard, a look-out).
	var dead_end: StringName = &"barrier"
	## Overrides of the district style's street furniture densities (DistrictStyle "street" keys).
	var furniture: Dictionary = {}
	## AXIS_X / AXIS_Z for a straight flat street, -1 for a path.
	var axis: int = -1

	func length() -> float:
		var total: float = 0.0
		for i: int in range(1, pts.size()):
			total += pts[i - 1].distance_to(pts[i])
		return total

	## Centre of traffic lane [param k] (0 = innermost) from the centre line.
	func lane_offset(k: int) -> float:
		if lanes == 1 and parking:
			return median + PARKED_LANE_CENTRE_M
		var room: float = half - median - (0.0 if not parking else 2.4)
		var w: float = minf(LANE_WIDTH_M, room / float(maxi(lanes, 1)))
		return median + w * (float(k) + 0.5)


## A piece of road between two nodes (a -> b along the road's points).
class Link:
	var index: int = 0
	var road: Road
	var a: int = -1
	var b: int = -1
	var pts: PackedVector3Array = PackedVector3Array()
	var cum: PackedFloat32Array = PackedFloat32Array()
	var length: float = 0.0
	## Where the ordinary road strip starts / ends (the junction covers the rest) and where cars stop.
	var cut_a: float = 0.0
	var cut_b: float = 0.0
	var stop_a: float = 0.0
	var stop_b: float = 0.0
	## Crosswalk at that end (its near edge from the node; < 0 = none).
	var walk_a: float = -1.0
	var walk_b: float = -1.0

	func setup(points: PackedVector3Array) -> void:
		pts = points
		cum = PackedFloat32Array([0.0])
		for i: int in range(1, pts.size()):
			cum.append(cum[i - 1] + pts[i - 1].distance_to(pts[i]))
		length = cum[cum.size() - 1]

	func _seg(s: float) -> int:
		if pts.size() == 2:
			return 0
		return clampi(cum.bsearch(s) - 1, 0, pts.size() - 2)

	## Centre line point at distance [param s] from node a.
	func point_at(s: float) -> Vector3:
		var i: int = _seg(s)
		var l: float = maxf(cum[i + 1] - cum[i], 0.001)
		return pts[i].lerp(pts[i + 1], clampf((s - cum[i]) / l, 0.0, 1.0))

	## Unit direction (a -> b) at distance [param s].
	func dir_at(s: float) -> Vector3:
		var i: int = _seg(s)
		return (pts[i + 1] - pts[i]).normalized()


## A link end at a node.
class Arm:
	var link: Link
	var at_start: bool = true
	## Unit direction on the ground (x, z) that leaves the node along the road.
	var dir: Vector2 = Vector2.RIGHT
	var angle: float = 0.0
	## Distance from the node to the curb corner of the crossing road (0 = nothing crosses).
	var corner: float = 0.0
	var cut: float = 0.0
	var stop: float = 0.0
	## Curb corner points (world x, z) toward the next arm (higher angle) and the previous one.
	var next_corner: Vector2 = Vector2.ZERO
	var next_radius: float = 0.0
	var next_kind: int = 0  # 0 straight, 1 convex corner, 2 outer bend


## A place where links meet.
class RoadNode:
	var index: int = 0
	var pos: Vector3 = Vector3.ZERO
	var arms: Array[Arm] = []
	var control: int = Rule.END
	var district: int = 0
	## Highest road rank here.
	var rank: int = 0
	## Turning place of a dead end (radius 0 = none: a town street's end, cars turn within the road).
	var turn_center: Vector3 = Vector3.ZERO
	var turn_radius: float = 0.0

	func car_arms() -> Array[Arm]:
		var out: Array[Arm] = []
		for a: Arm in arms:
			if a.link.road.cars:
				out.append(a)
		return out


## Radius of the turning place where a country road ends.
const TURN_PLACE_R: float = 10.0

var roads: Array[Road] = []
var links: Array[Link] = []
var nodes: Array[RoadNode] = []


const BUS_STOP_NEAR_M: float = 2.0
const BUS_STOP_ROOM_M: float = 12.0
var _bus: Dictionary[int, PackedFloat32Array] = {}
var _bus_done: bool = false


## Network of [param layouts] (any null entries are skipped) and the extra [param frame_roads].
static func build(layouts: Array[DistrictLayout], frame_roads: Array[Road]) -> CityRoadNet:
	var net: CityRoadNet = CityRoadNet.new()
	for lay: DistrictLayout in layouts:
		if lay == null:
			continue
		for s: Dictionary in lay.streets:
			net.roads.append(road_from_street(lay, s))
		for p: Dictionary in lay.paths:
			net.roads.append(road_from_path(lay, p))
	net.roads.append_array(frame_roads)
	net._connect()
	return net


## A Road from a DistrictLayout street dictionary. A street that lies on sloped ground follows it.
static func road_from_street(lay: DistrictLayout, s: Dictionary) -> Road:
	var r: Road = Road.new()
	var axis: int = int(s.get("axis", DistrictLayout.AXIS_X))
	var c: float = float(s["coord"])
	var from: float = float(s["from"])
	var to: float = float(s["to"])
	_common(r, s, lay.sidewalk_width, lay.district_index)
	var pts: PackedVector3Array = PackedVector3Array()
	var flat: bool = true
	var n: int = maxi(1, ceili((to - from) / PATH_STEP_M))
	for i: int in n + 1:
		var t: float = lerpf(from, to, float(i) / float(n))
		var p: Vector3 = Vector3(t, 0.0, c) if axis == DistrictLayout.AXIS_X else Vector3(c, 0.0, t)
		p.y = CityPlan.ground_height(p.x, p.z)
		if absf(p.y) > FLAT_Y:
			flat = false
		pts.append(p)
	if flat:
		r.axis = axis
		pts = PackedVector3Array([pts[0], pts[pts.size() - 1]])
		pts[0].y = 0.0
		pts[1].y = 0.0
	r.pts = pts
	return r


## A Road from a DistrictLayout path dictionary.
static func road_from_path(lay: DistrictLayout, p: Dictionary) -> Road:
	var r: Road = Road.new()
	_common(r, p, 0.0, lay.district_index if lay != null else CityPlan.OUTSKIRTS)
	r.pts = p["points"]
	return r


static func _common(r: Road, d: Dictionary, sidewalk: float, district: int) -> void:
	r.id = StringName(str(d.get("id", "")))
	r.name_key = str(d.get("name_key", ""))
	r.district = int(d.get("district", district))
	r.kind = StringName(str(d.get("kind", KIND_STREET)))
	r.rank = int(RANKS.get(r.kind, 3))
	r.half = float(d.get("half_road", 7.0))
	r.sidewalk = float(d.get("sidewalk", sidewalk))
	r.lanes = int(d.get("lanes", 1))
	r.median = float(d.get("median", 0.0))
	r.parking = bool(d.get("parking", r.lanes == 1 and r.half >= 6.0 and r.sidewalk > 0.0))
	r.surface = StringName(str(d.get("surface", "asphalt")))
	r.speed_mps = float(d.get("speed_kmh", DEFAULT_SPEED_KMH.get(r.kind, 40.0))) / 3.6
	r.lamps = bool(d.get("lamps", r.sidewalk > 0.0))
	r.trees = bool(d.get("trees", r.median > 0.5))
	r.signals = bool(d.get("signals", true))
	r.cars = bool(d.get("cars", r.kind != KIND_ALLEY))
	r.guard_rail = StringName(str(d.get("guard_rail", "")))
	r.shoulder = float(d.get("shoulder", 0.0 if r.sidewalk > 0.0 else 1.2))
	r.gate = StringName(str(d.get("gate", "")))
	r.no_mesh = bool(d.get("no_mesh", false))
	r.dead_end = StringName(str(d.get("dead_end", "barrier")))
	r.tunnel = bool(d.get("tunnel", false))
	r.furniture = d.get("furniture", {})


# --- Meeting points -------------------------------------------------------------------------------------------

func _connect() -> void:
	# Per road: Array of [station, node index].
	var stations: Array[Array] = []
	var boxes: Array[Rect2] = []
	_mark_joined_ends()
	for r: Road in roads:
		stations.append([])
		boxes.append(_bounds(r).grow(r.half + r.sidewalk + SNAP_EXTRA_M))
	for i: int in roads.size():
		for j: int in range(i + 1, roads.size()):
			if boxes[i].intersects(boxes[j]):
				_meet(i, j, stations)
	# Ends without a junction: joints (another road's end at the same spot) or dead ends.
	for i: int in roads.size():
		var len_i: float = roads[i].length()
		for at: float in [0.0, len_i]:
			var taken: bool = false
			for st: Array in stations[i]:
				if absf(float(st[0]) - at) < SAME_SPOT_M:
					taken = true
			if not taken:
				var p: Vector3 = roads[i].pts[0] if at == 0.0 else roads[i].pts[roads[i].pts.size() - 1]
				stations[i].append([at, _node_at(p)])
	for i: int in roads.size():
		_make_links(roads[i], stations[i])
	for n: RoadNode in nodes:
		_finish_node(n)
	for l: Link in links:
		_level_ends(l)


## Ends that lie on another road's end (streets of two districts at their border) are not stretched any further.
func _mark_joined_ends() -> void:
	for i: int in roads.size():
		for j: int in roads.size():
			if i == j:
				continue
			for q: Vector3 in [roads[j].pts[0], roads[j].pts[roads[j].pts.size() - 1]]:
				if roads[i].pts[0].distance_to(q) < SAME_SPOT_M:
					roads[i].start_joined = true
				if roads[i].pts[roads[i].pts.size() - 1].distance_to(q) < SAME_SPOT_M:
					roads[i].end_joined = true


static func _bounds(r: Road) -> Rect2:
	var b: Rect2 = Rect2(r.pts[0].x, r.pts[0].z, 0.0, 0.0)
	for p: Vector3 in r.pts:
		b = b.expand(Vector2(p.x, p.z))
	return b


func _node_at(p: Vector3) -> int:
	for n: RoadNode in nodes:
		if absf(n.pos.x - p.x) < SAME_SPOT_M and absf(n.pos.z - p.z) < SAME_SPOT_M and absf(n.pos.y - p.y) < LEVEL_M:
			return n.index
	var node: RoadNode = RoadNode.new()
	node.index = nodes.size()
	node.pos = p
	nodes.append(node)
	return node.index


## Finds where roads i and j meet and notes the stations on both.
func _meet(i: int, j: int, stations: Array[Array]) -> void:
	var a: Road = roads[i]
	var b: Road = roads[j]
	var sa: float = 0.0
	for k: int in a.pts.size() - 1:
		var a0: Vector3 = a.pts[k]
		var a1: Vector3 = a.pts[k + 1]
		var la: float = a0.distance_to(a1)
		var sb: float = 0.0
		for m: int in b.pts.size() - 1:
			var b0: Vector3 = b.pts[m]
			var b1: Vector3 = b.pts[m + 1]
			var lb: float = b0.distance_to(b1)
			# Extend free ends so a street that stops at the other's curb still meets its centre line.
			var ext_a0: float = (b.half + b.sidewalk + SNAP_EXTRA_M) if k == 0 and not a.start_joined else 0.05
			var ext_a1: float = (b.half + b.sidewalk + SNAP_EXTRA_M) if k == a.pts.size() - 2 and not a.end_joined else 0.05
			var ext_b0: float = (a.half + a.sidewalk + SNAP_EXTRA_M) if m == 0 and not b.start_joined else 0.05
			var ext_b1: float = (a.half + a.sidewalk + SNAP_EXTRA_M) if m == b.pts.size() - 2 and not b.end_joined else 0.05
			var hit: Vector2 = _cross(a0, a1, b0, b1)
			if hit.x != INF:
				var ta: float = hit.x * la
				var tb: float = hit.y * lb
				if ta >= -ext_a0 and ta <= la + ext_a1 and tb >= -ext_b0 and tb <= lb + ext_b1:
					# Both only near their ends and neither really reaches: not a meeting (two corners apart).
					var inside: bool = (ta >= -0.1 and ta <= la + 0.1) or (tb >= -0.1 and tb <= lb + 0.1)
					var ya: float = lerpf(a0.y, a1.y, clampf(hit.x, 0.0, 1.0))
					var yb: float = lerpf(b0.y, b1.y, clampf(hit.y, 0.0, 1.0))
					if (inside or absf(ta) + absf(tb) < 3.0) and absf(ya - yb) < LEVEL_M:
						_note(i, j, sa + ta, sb + tb, a0.lerp(a1, hit.x), (ya + yb) * 0.5, stations)
			sb += lb
		sa += la


func _note(i: int, j: int, sa: float, sb: float, p: Vector3, y: float, stations: Array[Array]) -> void:
	var node: int = _node_at(Vector3(p.x, y, p.z))
	_add_station(stations[i], sa, node)
	_add_station(stations[j], sb, node)


static func _add_station(list: Array, s: float, node: int) -> void:
	for st: Array in list:
		if int(st[1]) == node or absf(float(st[0]) - s) < 0.5:
			return
	list.append([s, node])


## Line parameters (u on a0-a1, v on b0-b1) of the crossing on the ground plane; INF when parallel.
static func _cross(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> Vector2:
	var r: Vector2 = Vector2(a1.x - a0.x, a1.z - a0.z)
	var s: Vector2 = Vector2(b1.x - b0.x, b1.z - b0.z)
	var den: float = r.cross(s)
	if absf(den) < 0.02 * r.length() * s.length() or is_zero_approx(den):
		return Vector2(INF, INF)
	var q: Vector2 = Vector2(b0.x - a0.x, b0.z - a0.z)
	return Vector2(q.cross(s) / den, q.cross(r) / den)


func _make_links(r: Road, stations: Array) -> void:
	stations.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var total: float = r.length()
	for k: int in stations.size() - 1:
		var s0: float = clampf(float(stations[k][0]), 0.0, total)
		var s1: float = clampf(float(stations[k + 1][0]), 0.0, total)
		var na: int = int(stations[k][1])
		var nb: int = int(stations[k + 1][1])
		if na == nb:
			continue
		var pts: PackedVector3Array = PackedVector3Array([nodes[na].pos])
		var acc: float = 0.0
		for i: int in range(1, r.pts.size()):
			acc += r.pts[i - 1].distance_to(r.pts[i])
			if acc > s0 + 0.5 and acc < s1 - 0.5:
				pts.append(r.pts[i])
		pts.append(nodes[nb].pos)
		if pts[0].distance_to(pts[pts.size() - 1]) < 0.5 and pts.size() < 3:
			continue
		var l: Link = Link.new()
		l.index = links.size()
		l.road = r
		l.a = na
		l.b = nb
		l.setup(pts)
		links.append(l)
		for start: bool in [true, false]:
			var arm: Arm = Arm.new()
			arm.link = l
			arm.at_start = start
			var d: Vector3 = l.dir_at(0.01) if start else -l.dir_at(l.length - 0.01)
			arm.dir = Vector2(d.x, d.z).normalized()
			arm.angle = fposmod(arm.dir.angle(), TAU)
			nodes[na if start else nb].arms.append(arm)


# --- Junction shape ----------------------------------------------------------------------------------------------

func _finish_node(n: RoadNode) -> void:
	n.arms.sort_custom(func(x: Arm, y: Arm) -> bool: return x.angle < y.angle)
	var count: int = n.arms.size()
	var low_district: int = 0
	for arm: Arm in n.arms:
		if arm.link.road.rank > n.rank or n.rank == 0:
			n.rank = arm.link.road.rank
			low_district = arm.link.road.district
	n.district = low_district
	if count <= 1:
		n.control = Rule.END
		if count == 1:
			_turning_place(n, n.arms[0])
		return
	for i: int in count:
		_corner(n, n.arms[i], n.arms[(i + 1) % count])
	for i: int in count:
		var arm2: Arm = n.arms[i]
		var prev: Arm = n.arms[(i + count - 1) % count]
		# Tangent lengths of the curb corners on both sides of this arm.
		var t: float = maxf(_side_cut(arm2, arm2.next_radius, arm2, n.arms[(i + 1) % count]),
				_side_cut(prev, prev.next_radius, n.arms[i], prev))
		arm2.cut = minf(maxf(arm2.corner + t, 0.0), minf(MAX_CUT_M, arm2.link.length * 0.45))
		arm2.corner = minf(arm2.corner, arm2.cut)
	n.control = _control(n)
	var crossing: bool = n.control == Rule.LIGHT or n.control == Rule.STOP
	for arm3: Arm in n.arms:
		var has_walk: bool = crossing and arm3.link.road.sidewalk > 1.0 and arm3.link.road.cars and arm3.corner > 0.5
		arm3.stop = arm3.corner + (CROSSWALK_FROM_M + CROSSWALK_LENGTH_M + STOP_AFTER_CROSSWALK_M if has_walk
				else (STOP_PLAIN_M if arm3.corner > 0.5 else 0.0))
		if n.control == Rule.JOINT:
			arm3.stop = 0.0
			arm3.cut = 0.0
		arm3.stop = minf(arm3.stop, arm3.link.length * 0.45)
		if arm3.at_start:
			arm3.link.cut_a = arm3.cut
			arm3.link.stop_a = arm3.stop
			arm3.link.walk_a = arm3.corner + CROSSWALK_FROM_M if has_walk else -1.0
		else:
			arm3.link.cut_b = arm3.cut
			arm3.link.stop_b = arm3.stop
			arm3.link.walk_b = arm3.corner + CROSSWALK_FROM_M if has_walk else -1.0


## A country road that ends gets a round turning place inside its last metres; cars stop using their lanes before it.
static func _turning_place(n: RoadNode, a: Arm) -> void:
	var road: Road = a.link.road
	if not road.cars or road.no_mesh or road.sidewalk > 0.5:
		return
	var e: float = road.half + road.shoulder
	var r: float = maxf(TURN_PLACE_R, e)
	if a.link.length < r * 4.0:
		return
	n.turn_radius = r
	n.turn_center = a.link.point_at(r if a.at_start else a.link.length - r)
	n.turn_center.y = n.pos.y
	a.cut = r + sqrt(maxf(r * r - e * e, 0.0)) - 0.4
	a.stop = r * 2.0 - 1.0
	if a.at_start:
		a.link.cut_a = a.cut
		a.link.stop_a = a.stop
	else:
		a.link.cut_b = a.cut
		a.link.stop_b = a.stop


## Curb corner between arm [param a] and the next arm [param b] (counted by growing angle).
static func _corner(n: RoadNode, a: Arm, b: Arm) -> void:
	var o: Vector2 = Vector2(n.pos.x, n.pos.z)
	var pa: Vector2 = Vector2(-a.dir.y, a.dir.x) * a.link.road.half
	var pb: Vector2 = -Vector2(-b.dir.y, b.dir.x) * b.link.road.half
	var delta: float = fposmod(b.angle - a.angle, TAU)
	if a == b:
		delta = TAU
	var den: float = a.dir.cross(b.dir)
	if absf(den) < 0.12:
		a.next_kind = 0
		a.next_corner = o + (pa + pb) * 0.5
		a.next_radius = 0.0
		return
	# o + pa + a.dir * s = o + pb + b.dir * t
	var q: Vector2 = pb - pa
	var s: float = q.cross(b.dir) / den
	var t: float = q.cross(a.dir) / den
	a.next_corner = o + pa + a.dir * s
	if delta < PI:
		a.next_kind = 1
		a.corner = maxf(a.corner, s)
		b.corner = maxf(b.corner, t)
		var walk: bool = a.link.road.sidewalk > 0.5 or b.link.road.sidewalk > 0.5
		a.next_radius = CORNER_RADIUS_M if walk else CORNER_RADIUS_HIGHWAY_M
	else:
		a.next_kind = 2
		a.next_radius = 0.0


static func _side_cut(owner: Arm, radius: float, a: Arm, b: Arm) -> float:
	if owner.next_kind != 1 or radius <= 0.0:
		return 0.0
	var ang: float = absf(a.dir.angle_to(b.dir))
	return radius / maxf(tan(ang * 0.5), 0.2)


static func _control(n: RoadNode) -> int:
	var arms: Array[Arm] = n.car_arms()
	if arms.size() == 0:
		return Rule.BEND
	if arms.size() == 1:
		return Rule.END if n.arms.size() == 1 else Rule.BEND
	if arms.size() == 2:
		if n.arms.size() == 2 and arms[0].dir.dot(arms[1].dir) < -0.985 and n.arms[0].corner < 0.5:
			return Rule.JOINT
		return Rule.BEND
	var urban: int = 0
	var lights: bool = true
	var low: int = 99
	var high: int = 0
	for a: Arm in arms:
		if a.link.road.sidewalk > 1.0:
			urban += 1
		if not a.link.road.signals or a.link.road.kind == KIND_LANE or a.link.road.kind == KIND_TRACK \
				or a.link.road.kind == KIND_HIGHWAY:
			lights = false
		low = mini(low, a.link.road.rank)
		high = maxi(high, a.link.road.rank)
	if lights and urban == arms.size():
		return Rule.LIGHT
	return Rule.STOP if urban > 0 and high < 5 else Rule.YIELD


## The end pieces of a sloped link are level inside the junction, then blend back to the road's own height.
func _level_ends(l: Link) -> void:
	if l.road.axis >= 0:
		return
	var ya: float = nodes[l.a].pos.y
	var yb: float = nodes[l.b].pos.y
	var flat_a: float = l.cut_a + 1.0 if l.cut_a > 0.01 else 0.0
	var flat_b: float = l.cut_b + 1.0 if l.cut_b > 0.01 else 0.0
	if flat_a <= 0.0 and flat_b <= 0.0:
		return
	var out: PackedVector3Array = PackedVector3Array()
	var stations: PackedFloat32Array = PackedFloat32Array()
	for s: float in l.cum:
		stations.append(s)
	for extra: float in [flat_a, flat_a + LEVEL_BLEND_M * 0.5, flat_a + LEVEL_BLEND_M, l.length - flat_b,
			l.length - flat_b - LEVEL_BLEND_M * 0.5, l.length - flat_b - LEVEL_BLEND_M]:
		if extra > 0.5 and extra < l.length - 0.5:
			stations.append(extra)
	stations.sort()
	var last: float = -10.0
	for s2: float in stations:
		if s2 - last < 0.4 and s2 < l.length - 0.01:
			continue
		last = s2
		var p: Vector3 = l.point_at(s2)
		if flat_a > 0.0:
			p.y = lerpf(ya, p.y, smoothstep(flat_a, flat_a + LEVEL_BLEND_M, s2))
		if flat_b > 0.0:
			p.y = lerpf(yb, p.y, smoothstep(flat_b, flat_b + LEVEL_BLEND_M, l.length - s2))
		out.append(p)
	l.setup(out)


# --- Queries -----------------------------------------------------------------------------------------------------

## The road with [param id] (null = none).
func get_road(id: StringName) -> Road:
	for r: Road in roads:
		if r.id == id:
			return r
	return null


## Where the bus stops for the stop point [param p] of a line (BusLines): {link, station}. The place is moved along the
## road until shelter and bus have room before and after the junctions. Empty when no road with a pavement is there.
func bus_stop_at(p: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_move: float = INF
	for l: Link in links:
		if not l.road.cars or l.road.sidewalk < 1.5:
			continue
		for i: int in l.pts.size() - 1:
			var a: Vector3 = Vector3(l.pts[i].x, 0.0, l.pts[i].z)
			var b: Vector3 = Vector3(l.pts[i + 1].x, 0.0, l.pts[i + 1].z)
			var q: Vector3 = Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0.0, p.z), a, b)
			if Vector2(q.x - p.x, q.z - p.z).length() > BUS_STOP_NEAR_M:
				continue
			var s: float = l.cum[i] + a.distance_to(q)
			var lo: float = maxf(l.stop_a, l.cut_a) + BUS_STOP_ROOM_M
			var hi: float = l.length - maxf(l.stop_b, l.cut_b) - BUS_STOP_ROOM_M
			if hi < lo:
				continue
			var at: float = clampf(s, lo, hi)
			if absf(at - s) < best_move:
				best_move = absf(at - s)
				best = {"link": l.index, "station": at}
	return best


## Stations of the bus stops on link [param link].
func bus_stations(link: int) -> PackedFloat32Array:
	if not _bus_done:
		_bus_done = true
		for b: Dictionary in BusLines.all_stops():
			var spot: Dictionary = bus_stop_at(b["position"])
			if spot.is_empty():
				continue
			var list: PackedFloat32Array = _bus.get(int(spot["link"]), PackedFloat32Array())
			if not list.has(float(spot["station"])):
				list.append(float(spot["station"]))
			_bus[int(spot["link"])] = list
	return _bus.get(link, PackedFloat32Array())

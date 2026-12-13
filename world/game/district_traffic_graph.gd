class_name DistrictTrafficGraph
extends RefCounted
## Traffic lane graph of a whole district street grid (DistrictLayout): every east-west street crosses every
## north-south avenue that spans it; each crossing is a junction with its own traffic light index. Between
## two junctions one lane runs each way (right-hand traffic, like TrafficLaneGraph.build_cross); a lane that
## ends at a junction stops at its stop line (stop offset = lane length, light = that junction). Inside a
## junction short connectors lead straight on, right and left; left turns give way to the oncoming
## approach, straight and right-turn lanes. Street ends at the district edge are entry lanes (nothing leads
## into them) or dead-end exit lanes (cars leave the map there).

## One junction: {center: Vector3, x_street: StringName, z_street: StringName, light: int}.
var junctions: Array[Dictionary] = []
## The lane graph (world positions).
var graph: TrafficLaneGraph = TrafficLaneGraph.new()
## Lane indexes of the straight lanes between junctions (not connectors).
var segment_lanes: PackedInt32Array = PackedInt32Array()


## Builds the graph of [param layout]. [param lane_offset]: lane centre from the street centre line;
## [param stop_distance]: stop line from the junction centre; [param speed_mps]: straight-lane speed.
static func build(layout: DistrictLayout, lane_offset: float, stop_distance: float, speed_mps: float) -> DistrictTrafficGraph:
	var out: DistrictTrafficGraph = DistrictTrafficGraph.new()
	out._build(layout, lane_offset, stop_distance, speed_mps)
	return out


## Index of the junction nearest to [param p] on the ground plane (-1 when there is none).
func nearest_junction(p: Vector3) -> int:
	var best: int = -1
	var best_d: float = INF
	for i: int in junctions.size():
		var c: Vector3 = junctions[i]["center"]
		var d: float = Vector2(c.x - p.x, c.z - p.z).length_squared()
		if d < best_d:
			best_d = d
			best = i
	return best


func _build(layout: DistrictLayout, lane_offset: float, stop_distance: float, speed_mps: float) -> void:
	var x_streets: Array[Dictionary] = []
	var z_streets: Array[Dictionary] = []
	for s: Dictionary in layout.streets:
		if int(s.get("axis", DistrictLayout.AXIS_X)) == DistrictLayout.AXIS_X:
			x_streets.append(s)
		else:
			z_streets.append(s)
	# Junctions: key "x|z" -> index.
	var index_of: Dictionary = {}
	for xs: Dictionary in x_streets:
		for zs: Dictionary in z_streets:
			var x: float = float(zs["coord"])
			var z: float = float(xs["coord"])
			if x < float(xs["from"]) or x > float(xs["to"]) or z < float(zs["from"]) or z > float(zs["to"]):
				continue
			index_of[_key(x, z)] = junctions.size()
			junctions.append({"center": Vector3(x, 0.0, z), "x_street": xs.get("id", &""), "z_street": zs.get("id", &""),
					"light": junctions.size()})
	# approach[j][dir] / exits[j][dir]: lane ids per junction and travel direction key.
	var approach: Array[Dictionary] = []
	var exits: Array[Dictionary] = []
	for j: int in junctions.size():
		approach.append({})
		exits.append({})
	for xs2: Dictionary in x_streets:
		var cuts: Array[float] = []
		for zs2: Dictionary in z_streets:
			if index_of.has(_key(float(zs2["coord"]), float(xs2["coord"]))):
				cuts.append(float(zs2["coord"]))
		_build_street(xs2, StreetKit.AXIS_X, cuts, index_of, approach, exits, lane_offset, stop_distance, speed_mps)
	for zs3: Dictionary in z_streets:
		var cuts_z: Array[float] = []
		for xs3: Dictionary in x_streets:
			if index_of.has(_key(float(zs3["coord"]), float(xs3["coord"]))):
				cuts_z.append(float(xs3["coord"]))
		_build_street(zs3, StreetKit.AXIS_Z, cuts_z, index_of, approach, exits, lane_offset, stop_distance, speed_mps)
	for j2: int in junctions.size():
		_build_junction(j2, approach[j2], exits[j2], speed_mps)


## Lanes of one street: both directions between its ends and junctions.
func _build_street(s: Dictionary, axis: int, cuts: Array[float], index_of: Dictionary, approach: Array[Dictionary],
		exits: Array[Dictionary], lane_offset: float, stop_distance: float, speed_mps: float) -> void:
	cuts.sort()
	var coord: float = float(s["coord"])
	var stations: Array[float] = [float(s["from"])]
	stations.append_array(cuts)
	stations.append(float(s["to"]))
	for dir_sign: float in [1.0, -1.0]:
		var f: Vector3 = (Vector3.RIGHT if axis == StreetKit.AXIS_X else Vector3.BACK) * dir_sign
		var r: Vector3 = f.cross(Vector3.UP)
		for k: int in stations.size() - 1:
			# Travel order: along +f from station a to station b.
			var a_i: int = k if dir_sign > 0.0 else stations.size() - 1 - k
			var b_i: int = a_i + 1 if dir_sign > 0.0 else a_i - 1
			var a: float = stations[a_i]
			var b: float = stations[b_i]
			var a_is_j: bool = a_i > 0 and a_i < stations.size() - 1
			var b_is_j: bool = b_i > 0 and b_i < stations.size() - 1
			var pa: Vector3 = _point(axis, a, coord)
			var pb: Vector3 = _point(axis, b, coord)
			var start: Vector3 = pa + r * lane_offset + (f * stop_distance if a_is_j else Vector3.ZERO)
			var end: Vector3 = pb + r * lane_offset - (f * stop_distance if b_is_j else Vector3.ZERO)
			if (end - start).dot(f) < 1.0:
				continue
			var light: int = -1
			var stop: float = -1.0
			var jb: int = -1
			if b_is_j:
				jb = int(index_of[_key(pb.x, pb.z)])
				light = jb
				stop = start.distance_to(end)
			var lane: int = graph.add_lane(PackedVector3Array([start, end]), axis, stop, light, false, speed_mps)
			segment_lanes.append(lane)
			if b_is_j:
				approach[jb][_dir_key(f)] = lane
			if a_is_j:
				var ja: int = int(index_of[_key(pa.x, pa.z)])
				exits[ja][_dir_key(f)] = lane


## Connectors inside junction [param j] (straight, right, left) and the left-turn yields.
func _build_junction(j: int, approach: Dictionary, exits: Dictionary, speed_mps: float) -> void:
	var straight: Dictionary = {}
	var right_turn: Dictionary = {}
	var left_turn: Dictionary = {}
	for f: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var fk: int = _dir_key(f)
		if not approach.has(fk):
			continue
		var a_lane: int = approach[fk]
		var start: Vector3 = graph.lane_points[a_lane][1]
		var r: Vector3 = f.cross(Vector3.UP)
		var axis: int = StreetKit.AXIS_X if absf(f.x) > 0.5 else StreetKit.AXIS_Z
		if exits.has(fk):
			var e: int = exits[fk]
			var s_id: int = graph.add_lane(PackedVector3Array([start, graph.lane_points[e][0]]), axis, -1.0, -1, true, speed_mps)
			graph.connect_lanes(a_lane, s_id)
			graph.connect_lanes(s_id, e)
			straight[fk] = s_id
		var rk: int = _dir_key(r)
		if exits.has(rk):
			var e_r: int = exits[rk]
			var rt: int = graph.add_lane(TrafficLaneGraph._turn_points(start, f, graph.lane_points[e_r][0]), axis, -1.0, -1,
					true, speed_mps * 0.55)
			graph.connect_lanes(a_lane, rt)
			graph.connect_lanes(rt, e_r)
			right_turn[fk] = rt
		var lk: int = _dir_key(-r)
		if exits.has(lk):
			var e_l: int = exits[lk]
			var lt: int = graph.add_lane(TrafficLaneGraph._turn_points(start, f, graph.lane_points[e_l][0]), axis, -1.0, -1,
					true, speed_mps * 0.6)
			graph.connect_lanes(a_lane, lt)
			graph.connect_lanes(lt, e_l)
			left_turn[fk] = lt
	for fk2: Variant in left_turn.keys():
		var opp: int = -int(fk2)
		for other: Dictionary in [approach, straight, right_turn]:
			if other.has(opp):
				graph.add_yield(int(left_turn[fk2]), int(other[opp]))


static func _point(axis: int, along: float, coord: float) -> Vector3:
	return Vector3(along, 0.0, coord) if axis == StreetKit.AXIS_X else Vector3(coord, 0.0, along)


static func _key(x: float, z: float) -> String:
	return "%d|%d" % [roundi(x * 10.0), roundi(z * 10.0)]


## Integer key of an axis direction (opposite directions have opposite keys).
static func _dir_key(v: Vector3) -> int:
	return roundi(v.x) * 3 + roundi(v.z)

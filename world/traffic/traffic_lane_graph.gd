class_name TrafficLaneGraph
extends Resource
## Lane graph for traffic (data only, can be saved as .tres): every lane is a polyline in world space
## with its axis (StreetKit.AXIS_X / AXIS_Z, for the traffic light), an optional stop line (distance
## along the lane, -1 = none), an optional light index, the lanes it leads into, and the lanes it must
## yield to before entering. Junction lanes are the short connectors inside an intersection.
## TrafficManager.load_graph() turns it into runtime lanes. Right-hand traffic (American).

@export var lane_points: Array[PackedVector3Array] = []
@export var lane_axis: PackedInt32Array = PackedInt32Array()
@export var lane_stop_offset: PackedFloat32Array = PackedFloat32Array()
@export var lane_light: PackedInt32Array = PackedInt32Array()
@export var lane_next: Array[PackedInt32Array] = []
@export var lane_yield: Array[PackedInt32Array] = []
@export var lane_junction: Array[bool] = []
@export var lane_speed_mps: PackedFloat32Array = PackedFloat32Array()

const TURN_SAMPLES: int = 10


## Adds a lane and returns its index.
func add_lane(points: PackedVector3Array, axis: int, stop_offset: float = -1.0, light_index: int = -1,
		junction: bool = false, speed_mps: float = 11.0) -> int:
	lane_points.append(points)
	lane_axis.append(axis)
	lane_stop_offset.append(stop_offset)
	lane_light.append(light_index)
	lane_next.append(PackedInt32Array())
	lane_yield.append(PackedInt32Array())
	lane_junction.append(junction)
	lane_speed_mps.append(speed_mps)
	return lane_points.size() - 1


## Lane [param from_lane] leads into [param to_lane].
func connect_lanes(from_lane: int, to_lane: int) -> void:
	var arr: PackedInt32Array = lane_next[from_lane]
	arr.append(to_lane)
	lane_next[from_lane] = arr


## A car entering [param lane] first gives way to cars on [param other].
func add_yield(lane: int, other: int) -> void:
	var arr: PackedInt32Array = lane_yield[lane]
	arr.append(other)
	lane_yield[lane] = arr


func get_lane_count() -> int:
	return lane_points.size()


## Lanes nothing leads into (where new cars enter the map).
func get_entry_lanes() -> PackedInt32Array:
	var fed: Dictionary = {}
	for nexts: PackedInt32Array in lane_next:
		for n: int in nexts:
			fed[n] = true
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in get_lane_count():
		if not fed.has(i) and not lane_junction[i]:
			out.append(i)
	return out


## Polyline length of [param lane].
func get_lane_length(lane: int) -> float:
	var pts: PackedVector3Array = lane_points[lane]
	var total: float = 0.0
	for i: int in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	return total


## A 4-way junction at [param center] (two straight streets along X and Z): per travel direction an
## approach lane that ends at the stop line (stop offset = its length, light [param light_index]), an exit
## lane, and connectors inside the junction (straight, right turn, left turn). Left turns yield to the
## oncoming approach, straight and right-turn lanes. [param half_x] / [param half_z]: lane ends from the
## centre; [param lane_offset]: lane centre from the street centre line; [param stop_distance]: stop line
## from the centre.
static func build_cross(center: Vector3, half_x: float, half_z: float, lane_offset: float,
		stop_distance: float, light_index: int, speed_mps: float) -> TrafficLaneGraph:
	var g: TrafficLaneGraph = TrafficLaneGraph.new()
	var dirs: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
	var approach: Dictionary[int, int] = {}
	var exits: Dictionary[int, int] = {}
	for f: Vector3 in dirs:
		var r: Vector3 = f.cross(Vector3.UP)
		var axis: int = StreetKit.AXIS_X if absf(f.x) > 0.5 else StreetKit.AXIS_Z
		var half: float = half_x if axis == StreetKit.AXIS_X else half_z
		var a0: Vector3 = center - f * half + r * lane_offset
		var a1: Vector3 = center - f * stop_distance + r * lane_offset
		var a_id: int = g.add_lane(PackedVector3Array([a0, a1]), axis, a0.distance_to(a1), light_index, false, speed_mps)
		var e0: Vector3 = center + f * stop_distance + r * lane_offset
		var e1: Vector3 = center + f * half + r * lane_offset
		var e_id: int = g.add_lane(PackedVector3Array([e0, e1]), axis, -1.0, -1, false, speed_mps)
		approach[_k(f)] = a_id
		exits[_k(f)] = e_id
	var straight: Dictionary[int, int] = {}
	var right_turn: Dictionary[int, int] = {}
	var left_turn: Dictionary[int, int] = {}
	for f: Vector3 in dirs:
		var r: Vector3 = f.cross(Vector3.UP)
		var axis: int = StreetKit.AXIS_X if absf(f.x) > 0.5 else StreetKit.AXIS_Z
		var start: Vector3 = g.lane_points[approach[_k(f)]][1]
		# straight
		var s_end: Vector3 = g.lane_points[exits[_k(f)]][0]
		var s_id: int = g.add_lane(PackedVector3Array([start, s_end]), axis, -1.0, -1, true, speed_mps)
		g.connect_lanes(approach[_k(f)], s_id)
		g.connect_lanes(s_id, exits[_k(f)])
		straight[_k(f)] = s_id
		# right turn into the street on the right (travel direction r)
		var rt_end: Vector3 = g.lane_points[exits[_k(r)]][0]
		var rt_id: int = g.add_lane(_turn_points(start, f, rt_end), axis, -1.0, -1, true, speed_mps * 0.55)
		g.connect_lanes(approach[_k(f)], rt_id)
		g.connect_lanes(rt_id, exits[_k(r)])
		right_turn[_k(f)] = rt_id
		# left turn (travel direction -r)
		var lt_end: Vector3 = g.lane_points[exits[_k(-r)]][0]
		var lt_id: int = g.add_lane(_turn_points(start, f, lt_end), axis, -1.0, -1, true, speed_mps * 0.6)
		g.connect_lanes(approach[_k(f)], lt_id)
		g.connect_lanes(lt_id, exits[_k(-r)])
		left_turn[_k(f)] = lt_id
	for f: Vector3 in dirs:
		var opp: Vector3 = -f
		g.add_yield(left_turn[_k(f)], approach[_k(opp)])
		g.add_yield(left_turn[_k(f)], straight[_k(opp)])
		g.add_yield(left_turn[_k(f)], right_turn[_k(opp)])
	return g


## Integer key of an axis direction (avoids -0.0 keys).
static func _k(v: Vector3) -> int:
	return roundi(v.x) * 3 + roundi(v.z)


## Quadratic Bezier from [param start] (heading [param heading]) to [param end_pos].
static func _turn_points(start: Vector3, heading: Vector3, end_pos: Vector3) -> PackedVector3Array:
	var control: Vector3 = start + heading * (end_pos - start).dot(heading)
	var pts: PackedVector3Array = PackedVector3Array()
	for i: int in TURN_SAMPLES + 1:
		var t: float = float(i) / float(TURN_SAMPLES)
		var a: Vector3 = start.lerp(control, t)
		var b: Vector3 = control.lerp(end_pos, t)
		pts.append(a.lerp(b, t))
	return pts

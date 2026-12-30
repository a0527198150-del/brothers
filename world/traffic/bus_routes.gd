class_name BusRoutes
extends RefCounted
## The bus lines (BusLines) laid on the city's lanes: a closed chain of lanes per line, there along the outer lanes and
## back again, and where on which lane the bus stops.

## One line.
class Route:
	var line: int = 0
	## Lane ids in driving order; after the last one the first follows.
	var lanes: PackedInt32Array = PackedInt32Array()
	## Lane id -> offsets of the stops on it.
	var stops: Dictionary[int, PackedFloat32Array] = {}

	## Place of [param lane] in the chain at or after [param from] (-1 = not on this line).
	func find(lane: int, from: int = 0) -> int:
		var i: int = lanes.find(lane, from)
		return i if i >= 0 else lanes.find(lane)


## Every line on the current road graph.
static func build_all() -> Array[Route]:
	var out: Array[Route] = []
	for l: Dictionary in BusLines.LINES:
		var r: Route = build(l)
		if r.lanes.size() > 2:
			out.append(r)
	return out


static func build(line: Dictionary) -> Route:
	var r: Route = Route.new()
	r.line = int(line["id"])
	var points: Array[Vector3] = []
	var net: CityRoadNet = CityRoads.get_network()
	for p: Vector3 in line["stops"] as Array:
		# The shelters stand where the generator put them: a little away from the junctions.
		var spot: Dictionary = net.bus_stop_at(p)
		points.append(net.links[int(spot["link"])].point_at(float(spot["station"])) if not spot.is_empty() else p)
	# There (stop order), then back (reverse order): the curb lane for each direction.
	var visits: Array[Dictionary] = []
	for dir: int in [1, -1]:
		for k: int in points.size():
			var i: int = k if dir > 0 else points.size() - 1 - k
			var other: int = i + dir
			var heading: Vector3 = points[other] - points[i] if other >= 0 and other < points.size() else points[i] - points[i - dir]
			var lane: Dictionary = CityRoads.curb_lane(points[i], heading)
			if not lane.is_empty():
				visits.append(lane)
	for k2: int in visits.size():
		var a: Dictionary = visits[k2]
		var b: Dictionary = visits[(k2 + 1) % visits.size()]
		var la: int = int(a["lane"])
		var lb: int = int(b["lane"])
		var offs: PackedFloat32Array = r.stops.get(la, PackedFloat32Array())
		if not offs.has(float(a["offset"])):
			offs.append(float(a["offset"]))
			offs.sort()
			r.stops[la] = offs
		if la == lb:
			if r.lanes.is_empty():
				r.lanes.append(la)
			continue
		var path: PackedInt32Array = CityRoads.lane_path(la, lb)
		for v: int in path:
			if r.lanes.is_empty() or r.lanes[r.lanes.size() - 1] != v:
				r.lanes.append(v)
	if r.lanes.size() > 1 and r.lanes[0] == r.lanes[r.lanes.size() - 1]:
		r.lanes.remove_at(r.lanes.size() - 1)
	return r

class_name CityFrame
extends RefCounted
## The connecting world between the districts, as data (all from CityPlan): the roads of the city frame (coast
## road, ring road, bridges, river tunnel, Highway 9 and its link road, the short connectors from every district
## to the ring road), the water, the holes in the ground, the strips that layout builders must leave free, and
## the freight line's track. The geometry of the pieces is made by FrameBuilder.

const COAST_HALF: float = 8.6
const COAST_SIDEWALK: float = 5.0
const CORNER_R: float = 70.0
const CONNECTOR_HALF: float = 7.0
const LIBERTY_HALF: float = 12.5
const LIBERTY_MEDIAN: float = 1.6
const BRIDGE_LIBERTY_HALF: float = 8.6
const BRIDGE_WALK: float = 3.0
const TUNNEL_HALF: float = 7.4
const TUNNEL_CLEAR_M: float = 5.0
## Open cuts (ramps without a roof): south from Street 2 to the portal, north from the portal up to the surface.
const TUNNEL_RAMP_SOUTH_Z: float = 1617.0
const TUNNEL_RAMP_NORTH_Z: float = 1106.0
const TUNNEL_JOIN_NORTH_Z: float = 1050.0
const TUNNEL_JOIN_SOUTH_Z: float = 1627.0
## Bascule leaves of the Harbor Bridge: hinges (z) and the seam between them.
const BASCULE_SOUTH_Z: float = 1472.0
const BASCULE_NORTH_Z: float = 1408.0
const BASCULE_SEAM_Z: float = 1440.0
const FIRST_STREET_SOUTH_Z: float = 1627.0
const FIRST_STREET_SQ_Z: float = 1545.0
const FIRST_STREET_NORTH_Z: float = 1310.0
const RAIL_CROSS_Z: float = 1350.0
const VIADUCT_Y: float = 6.8
const PROMENADE_SOUTH_M: float = 10.0
const PROMENADE_NORTH_Z: float = 1362.0
const LOWER_WALK_W: float = 3.0
const LOWER_WALK_Y: float = -1.25
const RIVER_RECT: Rect2 = Rect2(150.0, 1380.0, 3850.0, 120.0)
const SEA_RECT: Rect2 = Rect2(-2600.0, -900.0, 2750.0, 5000.0)
const TRACK_CORNER_M: float = 45.0
const TRACK_STEP_M: float = 6.0
const GATE_HARBOR_BRIDGE: StringName = &"harbor_bridge"
const GATE_CROSSING_LIBERTY: StringName = &"crossing_liberty"


## Every road of the frame.
static func roads() -> Array[CityRoadNet.Road]:
	var out: Array[CityRoadNet.Road] = []
	var cx: float = CityPlan.COAST_ROAD_X
	var coast: Dictionary = {"name_key": "CITY_ROAD_COAST", "kind": "avenue", "half_road": COAST_HALF, "lanes": 2,
			"sidewalk": COAST_SIDEWALK, "median": 0.8, "speed_kmh": 60.0, "trees": false}
	out.append(_street(coast, "coast_south", CityPlan.OLD_MARKET, 1, cx, FIRST_STREET_SOUTH_Z,
			CityPlan.RING_SOUTH_Z - CORNER_R))
	out.append(_street(coast, "coast_north", CityPlan.HARBOR, 1, cx, CityPlan.RING_NORTH_Z + CORNER_R,
			FIRST_STREET_NORTH_Z))
	out.append(_road({"id": "harbor_bridge", "name_key": "CITY_BRIDGE_HARBOR", "kind": "avenue",
			"half_road": COAST_HALF, "lanes": 2, "sidewalk": 2.4, "median": 0.8, "speed_kmh": 50.0, "no_mesh": true,
			"gate": GATE_HARBOR_BRIDGE, "lamps": false, "trees": false}, CityPlan.HARBOR,
			_bridge_points(cx, FIRST_STREET_SOUTH_Z, FIRST_STREET_NORTH_Z, false)))
	out.append(_road({"id": "liberty_bridge", "name_key": "CITY_BRIDGE_LIBERTY", "kind": "avenue",
			"half_road": BRIDGE_LIBERTY_HALF, "lanes": 2, "sidewalk": BRIDGE_WALK, "median": 0.8, "speed_kmh": 50.0,
			"no_mesh": true, "gate": GATE_CROSSING_LIBERTY, "lamps": false, "trees": false}, CityPlan.SOUTH_QUARTER,
			_bridge_points(CityPlan.LIBERTY_BRIDGE_X, FIRST_STREET_SQ_Z, FIRST_STREET_NORTH_Z, true)))
	out.append(_road({"id": "east_bridge", "name_key": "CITY_BRIDGE_EAST", "kind": "avenue", "half_road": 7.4,
			"lanes": 2, "sidewalk": 2.0, "median": 0.4, "speed_kmh": 50.0, "no_mesh": true, "lamps": false,
			"trees": false}, CityPlan.INDUSTRIAL,
			_bridge_points(CityPlan.EAST_BRIDGE_X, FIRST_STREET_SOUTH_Z, FIRST_STREET_NORTH_Z, false)))
	out.append(_road({"id": "river_tunnel", "name_key": "CITY_ROAD_TUNNEL", "kind": "avenue",
			"half_road": TUNNEL_HALF, "lanes": 2, "sidewalk": 0.0, "median": 0.3, "speed_kmh": 50.0, "no_mesh": true,
			"tunnel": true, "lamps": false, "shoulder": 0.0, "trees": false}, CityPlan.SOUTH_QUARTER,
			tunnel_points()))
	var ring: Dictionary = {"name_key": "CITY_ROAD_RING", "kind": "highway", "half_road": CityPlan.RING_HALF_ROAD,
			"lanes": 2, "sidewalk": 0.0, "median": 0.8, "guard_rail": "both", "lamps": true, "shoulder": 1.6}
	for part: Array in [["ring_north", ring_north_points()], ["ring_east", ring_east_points()],
			["ring_south", ring_south_points()]]:
		var d: Dictionary = ring.duplicate()
		d["id"] = part[0]
		out.append(_road(d, CityPlan.OUTSKIRTS, part[1]))
	out.append(_street({"name_key": "CITY_ROAD_HIGHWAY_9", "kind": "highway", "half_road": CityPlan.HIGHWAY_9_HALF_ROAD,
			"lanes": 2, "sidewalk": 0.0, "median": 0.4, "shoulder": 2.0, "lamps": false}, "highway_9",
			CityPlan.OUTSKIRTS, 0, CityPlan.HIGHWAY_9_Z, CityPlan.HIGHWAY_9_X0, CityPlan.HIGHWAY_9_X1))
	out.append(_street({"name_key": "CITY_ROAD_LINK_9", "kind": "avenue", "half_road": 7.4, "lanes": 2,
			"sidewalk": 0.0, "median": 0.4, "speed_kmh": 60.0, "shoulder": 1.6, "lamps": true, "trees": false}, "link_9",
			CityPlan.OUTSKIRTS, 1, CityPlan.INTERCHANGE_9_X, CityPlan.RING_SOUTH_Z, CityPlan.HIGHWAY_9_Z))
	# Short pieces between each district's edge and the ring road.
	for x: float in CityPlan.RING_SOUTH_JUNCTIONS_X:
		if x < 300.0:
			continue
		out.append(_connector("conn_s_%d" % int(x), 1, x, 2500.0, CityPlan.RING_SOUTH_Z))
	for x: float in CityPlan.RING_NORTH_JUNCTIONS_X:
		if x < 300.0:
			continue
		out.append(_connector("conn_n_%d" % int(x), 1, x, CityPlan.RING_NORTH_Z, 90.0))
	for z: float in CityPlan.RING_EAST_JUNCTIONS_Z:
		out.append(_connector("conn_e_%d" % int(z), 0, z, 2940.0, CityPlan.RING_EAST_X))
	return out


static func _connector(id: String, axis: int, coord: float, from: float, to: float) -> CityRoadNet.Road:
	var liberty: bool = axis == 1 and is_equal_approx(coord, CityPlan.LIBERTY_X)
	var d: Dictionary = {"name_key": "DISTRICT_AVE_LIBERTY" if liberty else "", "kind": "avenue" if liberty else "street",
			"half_road": LIBERTY_HALF if liberty else CONNECTOR_HALF, "lanes": 3 if liberty else 1,
			"median": LIBERTY_MEDIAN if liberty else 0.0, "sidewalk": 4.0, "parking": false}
	var district: int = CityPlan.district_at(Vector3(coord, 0.0, from + 1.0) if axis == 1 else Vector3(from - 1.0, 0.0, coord))
	return _street(d, id, district, axis, coord, from, to)


static func _street(base: Dictionary, id: String, district: int, axis: int, coord: float, from: float, to: float) \
		-> CityRoadNet.Road:
	var lay: DistrictLayout = DistrictLayout.new()
	lay.district_index = district
	var d: Dictionary = base.duplicate()
	d.merge({"id": id, "axis": axis, "coord": coord, "from": from, "to": to}, true)
	return CityRoadNet.road_from_street(lay, d)


static func _road(d: Dictionary, district: int, points: PackedVector3Array) -> CityRoadNet.Road:
	var lay: DistrictLayout = DistrictLayout.new()
	lay.district_index = district
	var e: Dictionary = d.duplicate()
	e["points"] = points
	return CityRoadNet.road_from_path(lay, e)


# --- Profiles ---------------------------------------------------------------------------------------------------

## Deck height of a bridge road at [param z]; [param south_z] = its junction on the south bank.
static func bridge_y(z: float, south_z: float, rail_crossing: bool) -> float:
	var foot_s: float = south_z - 13.0
	var top: float = CityPlan.BRIDGE_DECK_Y
	if z >= 1440.0:
		var flat: float = 1446.0 if south_z < 1600.0 else 1476.0
		return top * (1.0 - smoothstep(flat, foot_s, z))
	if rail_crossing:
		# Level over the freight track on the north bank, then up to the river.
		if z <= 1345.0:
			return 0.42 * smoothstep(1322.0, 1344.0, z)
		return lerpf(0.42, top, smoothstep(1356.0, 1438.0, z))
	return top * smoothstep(1323.0, 1404.0, z)


static func _bridge_points(x: float, south_z: float, north_z: float, rail_crossing: bool) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var n: int = ceili((south_z - north_z) / 4.0)
	for i: int in n + 1:
		var z: float = lerpf(south_z, north_z, float(i) / float(n))
		out.append(Vector3(x, bridge_y(z, south_z, rail_crossing), z))
	return out


## Road height of the river tunnel at [param z].
static func tunnel_y(z: float) -> float:
	var deep: float = CityPlan.TUNNEL_FLOOR_Y
	if z >= 1440.0:
		# Down from Street 2: under Street 1 (z 1545) with room for its slab, deep before the river.
		if z >= TUNNEL_RAMP_SOUTH_Z:
			return 0.0
		var d: float = TUNNEL_RAMP_SOUTH_Z - z
		return maxf(deep, -_ramp(d, 0.093, 8.0))
	if z <= TUNNEL_RAMP_NORTH_Z:
		return 0.0
	return maxf(deep, -_ramp(z - TUNNEL_RAMP_NORTH_Z, 0.085, 8.0))


## Depth after [param d] metres of a ramp with [param slope] and a soft start of [param ease] metres.
static func _ramp(d: float, slope: float, ease_m: float) -> float:
	if d <= 0.0:
		return 0.0
	if d < ease_m:
		return slope * d * d / (2.0 * ease_m)
	return slope * (d - ease_m * 0.5)


static func tunnel_points() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var z: float = TUNNEL_JOIN_SOUTH_Z
	while z > TUNNEL_JOIN_NORTH_Z + 0.1:
		out.append(Vector3(CityPlan.TUNNEL_X, tunnel_y(z), z))
		z -= 4.0
	out.append(Vector3(CityPlan.TUNNEL_X, 0.0, TUNNEL_JOIN_NORTH_Z))
	return out


static func _arc(center: Vector2, r: float, a0: float, a1: float, y_of: Callable) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var n: int = 12
	for i: int in n + 1:
		var a: float = lerpf(a0, a1, float(i) / float(n))
		var p: Vector2 = center + Vector2(cos(a), sin(a)) * r
		out.append(Vector3(p.x, float(y_of.call(p.x, p.y)), p.y))
	return out


static func _bump(t: float, from: float, up: float, down: float, to: float) -> float:
	return smoothstep(from, up, t) * (1.0 - smoothstep(down, to, t))


## Height of the ring road's north side: the hill's slope, and a viaduct over the north of downtown.
static func ring_north_y(x: float, z: float) -> float:
	return CityPlan.ground_height(x, z) + VIADUCT_Y * _bump(x, 1612.0, 1732.0, 1868.0, 1988.0)


## Height of the ring road's east side: a plain concrete bridge over the river and a viaduct beside the industrial district.
static func ring_east_y(x: float, z: float) -> float:
	return CityPlan.ground_height(x, z) + CityPlan.BRIDGE_DECK_Y * _bump(z, 1180.0, 1350.0, 1530.0, 1700.0) \
			+ VIADUCT_Y * _bump(z, 1836.0, 1956.0, 2118.0, 2238.0)


static func _flat(_x: float, _z: float) -> float:
	return 0.0


static func _line(from: Vector2, to: Vector2, step: float, y_of: Callable) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var n: int = maxi(1, ceili(from.distance_to(to) / step))
	for i: int in n + 1:
		var p: Vector2 = from.lerp(to, float(i) / float(n))
		out.append(Vector3(p.x, float(y_of.call(p.x, p.y)), p.y))
	return out


static func _join(parts: Array[PackedVector3Array]) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for part: PackedVector3Array in parts:
		for p: Vector3 in part:
			if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.5:
				out.append(p)
	return out


static func ring_north_points() -> PackedVector3Array:
	var z: float = CityPlan.RING_NORTH_Z
	var r: float = CORNER_R
	var x0: float = CityPlan.COAST_ROAD_X
	var x1: float = CityPlan.RING_EAST_X
	var y_of: Callable = ring_north_y
	return _join([_arc(Vector2(x0 + r, z + r), r, PI, PI * 1.5, y_of),
			_line(Vector2(x0 + r, z), Vector2(x1 - r, z), 12.0, y_of),
			_arc(Vector2(x1 - r, z + r), r, PI * 1.5, TAU, y_of)])


static func ring_east_points() -> PackedVector3Array:
	var x: float = CityPlan.RING_EAST_X
	return _line(Vector2(x, CityPlan.RING_NORTH_Z + CORNER_R), Vector2(x, CityPlan.RING_SOUTH_Z - CORNER_R), 12.0, ring_east_y)


static func ring_south_points() -> PackedVector3Array:
	var z: float = CityPlan.RING_SOUTH_Z
	var r: float = CORNER_R
	var x0: float = CityPlan.COAST_ROAD_X
	var x1: float = CityPlan.RING_EAST_X
	var y_of: Callable = _flat
	return _join([_arc(Vector2(x1 - r, z - r), r, 0.0, PI * 0.5, y_of),
			_line(Vector2(x1 - r, z), Vector2(x0 + r, z), 50.0, y_of),
			_arc(Vector2(x0 + r, z - r), r, PI * 0.5, PI, y_of)])


# --- Ground, water, reserved strips -----------------------------------------------------------------------------------

## Areas without ground: the sea, the river and the open cuts of the tunnel.
static func ground_holes() -> Array[Rect2]:
	var w: float = TUNNEL_HALF + 0.6
	var x: float = CityPlan.TUNNEL_X
	return [
		Rect2(SEA_RECT.position, SEA_RECT.size), Rect2(RIVER_RECT.position, RIVER_RECT.size),
		# South: from the end of the level piece to where Street 1's slab covers the road again.
		Rect2(x - w, 1556.0, w * 2.0, TUNNEL_RAMP_SOUTH_Z - 1556.0),
		Rect2(x - w, TUNNEL_RAMP_NORTH_Z, w * 2.0, CityPlan.TUNNEL_NORTH_Z - TUNNEL_RAMP_NORTH_Z),
	]


static func water_rects() -> Array[Rect2]:
	return [SEA_RECT, RIVER_RECT]


## True when (x, z) is open water (sea or river).
static func is_water(x: float, z: float) -> bool:
	var p: Vector2 = Vector2(x, z)
	return SEA_RECT.has_point(p) or RIVER_RECT.has_point(p)


## Rectangles that no district lot may touch: frame roads with their sidewalks, bridge ramps, tunnel cuts, the
## freight track, the river promenades.
static func reserved_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r: CityRoadNet.Road in roads():
		var g: float = r.half + r.sidewalk + 1.0
		for i: int in r.pts.size() - 1:
			var a: Vector3 = r.pts[i]
			var b: Vector3 = r.pts[i + 1]
			if r.tunnel and maxf(a.y, b.y) < -5.6:
				continue
			var rect: Rect2 = Rect2(a.x, a.z, 0.0, 0.0).expand(Vector2(b.x, b.z)).grow(g)
			if not out.is_empty() and out[out.size() - 1].encloses(rect):
				continue
			if i > 0 and not out.is_empty() and _same_strip(out[out.size() - 1], rect):
				out[out.size() - 1] = out[out.size() - 1].merge(rect)
			else:
				out.append(rect)
	out.append(RIVER_RECT.grow_individual(0.0, 1380.0 - PROMENADE_NORTH_Z, 0.0, PROMENADE_SOUTH_M))
	var line: Array[Vector3] = CityPlan.FREIGHT_LINE
	for i: int in line.size() - 1:
		out.append(Rect2(line[i].x, line[i].z, 0.0, 0.0).expand(Vector2(line[i + 1].x, line[i + 1].z)).grow(4.0))
	return out


static func _same_strip(a: Rect2, b: Rect2) -> bool:
	return (is_equal_approx(a.position.x, b.position.x) and is_equal_approx(a.size.x, b.size.x)) \
			or (is_equal_approx(a.position.y, b.position.y) and is_equal_approx(a.size.y, b.size.y))


## The freight line as it is really built: CityPlan.FREIGHT_LINE with rounded corners, a point every few metres, and
## lowered to the road at every level crossing. Trains must follow this polyline (y = top of the rails).
static func freight_track(net: CityRoadNet) -> PackedVector3Array:
	var line: Array[Vector3] = CityPlan.FREIGHT_LINE
	var out: PackedVector3Array = PackedVector3Array([line[0]])
	for i: int in range(1, line.size() - 1):
		var a: Vector3 = line[i - 1]
		var p: Vector3 = line[i]
		var b: Vector3 = line[i + 1]
		var r: float = minf(TRACK_CORNER_M, minf(a.distance_to(p), p.distance_to(b)) * 0.45)
		var p0: Vector3 = p + (a - p).normalized() * r
		var p1: Vector3 = p + (b - p).normalized() * r
		_add_straight(out, p0)
		for k: int in range(1, 9):
			var t: float = float(k) / 8.0
			out.append(p0.lerp(p, t).lerp(p.lerp(p1, t), t))
	_add_straight(out, line[line.size() - 1])
	for c: Dictionary in rail_crossings(net):
		var q: Vector3 = c["position"]
		for i2: int in out.size():
			var d: float = Vector2(out[i2].x - q.x, out[i2].z - q.z).length()
			if d < 60.0:
				out[i2].y = lerpf(q.y + 0.03, out[i2].y, smoothstep(12.0, 60.0, d))
	return out


static func _add_straight(out: PackedVector3Array, to: Vector3) -> void:
	var from: Vector3 = out[out.size() - 1]
	var n: int = maxi(1, ceili(from.distance_to(to) / TRACK_STEP_M))
	for k: int in range(1, n + 1):
		out.append(from.lerp(to, float(k) / float(n)))


## Level crossings of the freight line: {id (gate), position, yaw of the track, road_id}. Roads that cross the
## track at about its height; the rail agent puts the barriers there and closes the gate for a train.
static func rail_crossings(net: CityRoadNet) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var line: Array[Vector3] = CityPlan.FREIGHT_LINE
	for i: int in line.size() - 1:
		for l: CityRoadNet.Link in net.links:
			for k: int in l.pts.size() - 1:
				var hit: Vector2 = CityRoadNet._cross(line[i], line[i + 1], l.pts[k], l.pts[k + 1])
				if hit.x < 0.0 or hit.x > 1.0 or hit.y < 0.0 or hit.y > 1.0:
					continue
				var rail: Vector3 = line[i].lerp(line[i + 1], hit.x)
				var road: Vector3 = l.pts[k].lerp(l.pts[k + 1], hit.y)
				if absf(rail.y - road.y) > 1.2:
					continue
				var id: StringName = l.road.gate if l.road.gate != &"" else StringName("crossing_%s" % l.road.id)
				var d: Vector3 = line[i + 1] - line[i]
				var r: Vector3 = l.pts[k + 1] - l.pts[k]
				out.append({"id": id, "position": Vector3(rail.x, road.y, rail.z), "yaw": atan2(d.x, d.z), "road_x": absf(r.x) > absf(r.z),
						"road_id": l.road.id, "link": l.index, "half": l.road.half + l.road.sidewalk + 0.5})
	return out


# --- Terrain -----------------------------------------------------------------------------------------------------

## True when the ground of the rectangle is level street ground (y 0) everywhere.
static func is_flat(rect: Rect2) -> bool:
	for iz: int in 11:
		for ix: int in 11:
			var x: float = rect.position.x + rect.size.x * float(ix) / 10.0
			var z: float = rect.position.y + rect.size.y * float(iz) / 10.0
			if absf(CityPlan.ground_height(x, z)) > 0.01:
				return false
	return true

extends TestCase
## The city's road graph and CityRoads: every lane leads on and is reached, from the station to every district and back,
## lane-accurate waypoints, street and junction names, surfaces, speed limits, gates, traffic lights only where streets
## meet, roads that join at the coordinates of CityPlan.

const STATION: Vector3 = Vector3(1599.0, 0.0, 1789.0)
## One place in every district (on a road the plan fixes, so the district agents' streets do not move it).
const PLACES: Array[Vector3] = [Vector3(1560.0, 0.0, 2119.0), Vector3(700.0, 0.0, 1791.0), Vector3(2300.0, 0.0, 1955.0),
		Vector3(620.0, 0.0, 800.0), Vector3(1400.0, 0.0, 790.0), Vector3(2300.0, 0.0, 790.0), Vector3(1900.0, 0.0, 2680.0)]


func test_no_dead_lanes_and_everything_connected() -> void:
	var g: CityLaneGraph = CityRoads.get_graph()
	var n: int = g.get_lane_count()
	assert_true(n > 1500, "the city has lanes (%d)" % n)
	var fed: PackedInt32Array = PackedInt32Array()
	fed.resize(n)
	var dead: int = 0
	for i: int in n:
		if g.lane_next[i].is_empty():
			dead += 1
		for k: int in g.lane_next[i]:
			fed[k] += 1
	assert_eq(dead, 0, "no lane ends in nothing")
	assert_eq(Array(fed).count(0), 0, "every lane is reached from another one")
	# Everything is one network: all lanes can be reached from the station's lane, and all lead back to it.
	var start: int = int(CityRoads.nearest_lane(STATION)["lane"])
	assert_eq(_reach(g.lane_next, start), n, "all lanes can be reached from the station")
	var back: Array[PackedInt32Array] = []
	back.resize(n)
	for i2: int in n:
		back[i2] = PackedInt32Array()
	for i3: int in n:
		for k2: int in g.lane_next[i3]:
			back[k2].append(i3)
	assert_eq(_reach(back, start), n, "from every lane there is a way back to the station")


static func _reach(next: Array[PackedInt32Array], start: int) -> int:
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(next.size())
	seen[start] = 1
	var open: PackedInt32Array = PackedInt32Array([start])
	var count: int = 1
	while not open.is_empty():
		var i: int = open[open.size() - 1]
		open.remove_at(open.size() - 1)
		for k: int in next[i]:
			if seen[k] == 0:
				seen[k] = 1
				count += 1
				open.append(k)
	return count


func test_no_road_piece_twice() -> void:
	var seen: Dictionary = {}
	for l: CityRoadNet.Link in CityRoads.get_network().links:
		var key: String = "%d/%d/%d" % [mini(l.a, l.b), maxi(l.a, l.b), roundi(l.length)]
		assert_false(seen.has(key), "%s and %s lie on each other at %s" % [l.road.id, seen.get(key, ""), l.pts[0]])
		seen[key] = l.road.id


func test_lanes_join_without_gaps_and_keep_right() -> void:
	var g: CityLaneGraph = CityRoads.get_graph()
	var gaps: int = 0
	for i: int in g.get_lane_count():
		var pts: PackedVector3Array = g.lane_points[i]
		var end: Vector3 = pts[pts.size() - 1]
		for k: int in g.lane_next[i]:
			if g.lane_points[k][0].distance_to(end) > 0.6:
				gaps += 1
				if gaps < 4:
					fail("gap of %.1f m after lane %d at %s" % [g.lane_points[k][0].distance_to(end), i, end])
	assert_eq(gaps, 0, "lanes join")
	var wrong: int = 0
	for i2: int in g.segment_lanes:
		var near: Dictionary = CityRoads.nearest_link(g.sample(i2, g.lane_length[i2] * 0.5))
		var l: CityRoadNet.Link = g.net.links[g.lane_link[i2]]
		if int(near["link"]) != g.lane_link[i2]:
			continue
		var forward: bool = g.lanes_of_link(g.lane_link[i2], true).has(i2)
		if (float(near["side"]) > 0.0) != forward and l.road.cars:
			wrong += 1
	assert_eq(wrong, 0, "traffic keeps to the right")


func test_routes_from_the_station_to_every_district_and_back() -> void:
	for d: int in PLACES.size():
		var to: Vector3 = PLACES[d]
		assert_eq(CityPlan.district_at(to), d, "the place is in district %d" % d)
		for dir: int in 2:
			var a: Vector3 = STATION if dir == 0 else to
			var b: Vector3 = to if dir == 0 else STATION
			var way: PackedVector3Array = CityRoads.find_route(a, b)
			if not assert_true(way.size() > 3, "a way from %s to %s" % [a, b]):
				continue
			assert_true(way[0].distance_to(a) < 16.0, "starts next to the start")
			assert_true(way[way.size() - 1].distance_to(b) < 16.0, "ends next to the target (%.1f m)" % way[way.size() - 1].distance_to(b))
			var far: float = 0.0
			var off: float = 0.0
			for i: int in way.size() - 1:
				far = maxf(far, way[i].distance_to(way[i + 1]))
				off = maxf(off, float(CityRoads.nearest_link(way[i])["distance"]))
			assert_true(far < 32.0, "a waypoint every few metres (%.1f)" % far)
			assert_true(off < 24.0, "waypoints on the roads (%.1f)" % off)
			var direct: float = a.distance_to(b)
			# The highway can only be reached at its ends, everything else over a street or two.
			var most: float = 5200.0 if d == CityPlan.OUTSKIRTS else direct * 1.9 + 500.0
			assert_true(CityRoads.route_length(way) < most, "no silly detour: %.0f m for %.0f m" % [CityRoads.route_length(way), direct])


func test_route_starts_the_way_the_car_looks() -> void:
	var at: Vector3 = Vector3(1800.0, 0.0, 1789.0)
	for look: Vector3 in [Vector3.RIGHT, Vector3.LEFT]:
		var way: PackedVector3Array = CityRoads.find_route(at, PLACES[1], look)
		assert_true((way[1] - way[0]).normalized().dot(look) > 0.8, "starts towards %s" % look)


func test_bridge_and_tunnel_carry_routes() -> void:
	# Over each crossing the shortest way between its two ends goes straight through it.
	for x: float in [CityPlan.HARBOR_BRIDGE_X, CityPlan.LIBERTY_BRIDGE_X, CityPlan.EAST_BRIDGE_X, CityPlan.TUNNEL_X]:
		var a: Vector3 = Vector3(x, 0.0, 1610.0)
		var b: Vector3 = Vector3(x, 0.0, 1180.0 if x != CityPlan.TUNNEL_X else 1110.0)
		var way: PackedVector3Array = CityRoads.find_route(a, b)
		var wide: float = 0.0
		var top: float = -INF
		var low: float = INF
		for p: Vector3 in way:
			if p.z > CityPlan.RIVER_Z0 and p.z < CityPlan.RIVER_Z1:
				wide = maxf(wide, absf(p.x - x))
				top = maxf(top, p.y)
				low = minf(low, p.y)
		assert_true(wide < 12.0, "straight over the crossing at x %d (%.0f m off)" % [x, wide])
		if x == CityPlan.TUNNEL_X:
			assert_near(low, CityPlan.TUNNEL_FLOOR_Y, 0.6, "the tunnel runs under the river")
		else:
			assert_true(top > 4.0, "the bridge runs over the river (%.1f)" % top)


func test_roads_meet_at_the_plan_coordinates() -> void:
	var net: CityRoadNet = CityRoads.get_network()
	var spots: Array[Vector3] = []
	for z: float in CityPlan.CONNECT_X1000_SOUTH:
		spots.append(Vector3(1000.0, 0.0, z))
	for z2: float in CityPlan.CONNECT_X2000_SOUTH:
		spots.append(Vector3(2000.0, 0.0, z2))
	for z3: float in CityPlan.CONNECT_X1000_NORTH:
		spots.append(Vector3(1000.0, 0.0, z3))
	for z4: float in CityPlan.CONNECT_X2000_NORTH:
		spots.append(Vector3(2000.0, 0.0, z4))
	for p: Vector3 in spots:
		var west: Dictionary = CityRoads.nearest_link(p + Vector3(-12.0, 0.0, 0.0))
		var east: Dictionary = CityRoads.nearest_link(p + Vector3(12.0, 0.0, 0.0))
		assert_true(float(west["distance"]) < 1.0 and float(east["distance"]) < 1.0, "a street on both sides of the border at %s" % p)
	# At x 230 the ring road turns into the coast road in a wide bend, so there is no junction there.
	for x: float in CityPlan.RING_SOUTH_JUNCTIONS_X.slice(1):
		assert_true(_junction_near(net, Vector3(x, 0.0, CityPlan.RING_SOUTH_Z)), "south ring road junction at x %d" % x)
	for x2: float in CityPlan.RING_NORTH_JUNCTIONS_X.slice(1):
		assert_true(_junction_near(net, Vector3(x2, 0.0, CityPlan.RING_NORTH_Z)), "north ring road junction at x %d" % x2)
	for z5: float in CityPlan.RING_EAST_JUNCTIONS_Z:
		assert_true(_junction_near(net, Vector3(CityPlan.RING_EAST_X, 0.0, z5)), "east ring road junction at z %d" % z5)


static func _junction_near(net: CityRoadNet, p: Vector3) -> bool:
	for n: CityRoadNet.RoadNode in net.nodes:
		if n.arms.size() >= 3 and Vector2(n.pos.x - p.x, n.pos.z - p.z).length() < 30.0:
			return true
	return false


func test_lights_only_where_streets_meet() -> void:
	var g: CityLaneGraph = CityRoads.get_graph()
	assert_true(g.light_nodes.size() > 60, "signal junctions (%d)" % g.light_nodes.size())
	for ni: int in g.light_nodes:
		var node: CityRoadNet.RoadNode = g.net.nodes[ni]
		assert_true(node.car_arms().size() >= 3, "a light only at a junction: %s" % node.pos)
	var rules: Dictionary = {}
	for i: int in g.segment_lanes:
		rules[g.lane_rule[i]] = int(rules.get(g.lane_rule[i], 0)) + 1
		assert_eq(g.lane_light[i] >= 0, g.lane_rule[i] == CityLaneGraph.Rule.LIGHT, "a lane with a light stops at it")
	assert_true(int(rules.get(CityLaneGraph.Rule.STOP, 0)) > 0, "stop signs")
	assert_true(int(rules.get(CityLaneGraph.Rule.YIELD, 0)) > 0, "give-way signs")


func test_street_and_junction_names() -> void:
	assert_eq(CityRoads.get_street_name_key_at(STATION), "DISTRICT_STREET_4", "the station's street")
	assert_eq(CityRoads.get_street_name_key_at(Vector3(1562.0, 0.0, 1850.0)), "DISTRICT_AVE_LIBERTY")
	assert_eq(CityRoads.get_street_name_key_at(Vector3(1620.0, 0.0, 1740.0)), "", "inside a block")
	var next: PackedStringArray = CityRoads.get_next_junction_name_keys(Vector3(1700.0, 0.0, 1789.0), Vector3.LEFT)
	assert_eq(next.size(), 2, "own street and the crossing one: %s" % next)
	assert_eq(next[0], "DISTRICT_STREET_4", "own street first")
	assert_eq(next[1], "DISTRICT_AVE_LIBERTY", "then the avenue ahead")
	# Every road that can be asked for has a Hebrew name.
	for r: CityRoadNet.Road in CityRoads.get_network().roads:
		if r.name_key != "":
			assert_true(TranslationServer.translate(r.name_key) != r.name_key, "%s has a name" % r.name_key)


func test_surfaces_and_speed() -> void:
	assert_eq(CityRoads.get_surface(Vector3(1562.0, 0.0, 1850.0)), &"asphalt", "Liberty Avenue")
	assert_eq(CityRoads.get_surface(Vector3(1800.0, 0.0, 1350.0)), &"rail", "on the freight track")
	assert_true(CityRoads.get_surface(Vector3(1574.6, 0.0, 1850.0)) in [&"sidewalk", &"concrete"], "pavement")
	var kinds: Dictionary = {}
	for l: CityRoadNet.Link in CityRoads.get_network().links:
		if l.road.cars:
			kinds[CityRoads.get_surface(_mid(l))] = true
	for want: StringName in [&"asphalt", &"cobble", &"gravel"]:
		assert_true(kinds.has(want), "some road is %s (%s)" % [want, kinds.keys()])
	assert_true(CityRoads.get_speed_limit(Vector3(2970.0, 0.0, 1300.0)) > 20.0, "90 km/h on the ring road")
	assert_true(CityRoads.get_speed_limit(STATION) < 16.0, "city speed on Street 4")


static func _mid(l: CityRoadNet.Link) -> Vector3:
	return (l.pts[0] + l.pts[1]) * 0.5


func test_random_points_and_lanes_near() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for k: int in 20:
		var p: Vector3 = CityRoads.random_point_on_road(STATION, 200.0, 400.0, rng)
		var d: float = p.distance_to(STATION)
		assert_true(d > 195.0 and d < 405.0, "a road point %.0f m away" % d)
		assert_true(float(CityRoads.nearest_lane(p)["distance"]) < 0.5, "in a lane")
	assert_eq(CityRoads.random_point_on_road(Vector3(9000.0, 0.0, 9000.0), 10.0, 50.0, rng), Vector3.INF, "no road there")
	assert_true(CityRoads.nearest_lane(Vector3(9000.0, 0.0, 9000.0)).is_empty(), "no lane far outside")


func test_gates_stop_lanes() -> void:
	var ids: Array[StringName] = CityRoads.get_gate_ids()
	assert_true(ids.has(CityFrame.GATE_HARBOR_BRIDGE), "the Harbor Bridge has a gate")
	assert_true(ids.has(CityFrame.GATE_CROSSING_LIBERTY), "level crossing on Liberty Avenue")
	assert_true(CityRoads.get_rail_crossings().size() >= 3, "level crossings of the freight line")
	assert_false(CityRoads.is_gate_closed(CityFrame.GATE_HARBOR_BRIDGE), "open at first")
	var lane: int = int(CityRoads.nearest_lane(Vector3(233.0, 6.0, 1440.0), Vector3.FORWARD)["lane"])
	var stops: Array[Array] = CityRoads.gates_on_lane(lane)
	assert_true(stops.size() == 1 and stops[0][0] == CityFrame.GATE_HARBOR_BRIDGE, "the bridge lane knows its gate: %s" % [stops])
	assert_true(CityRoads.set_gate_closed(CityFrame.GATE_HARBOR_BRIDGE, true))
	assert_true(CityRoads.is_gate_closed(CityFrame.GATE_HARBOR_BRIDGE), "closed")
	# A chase that must not wait can ask for a way round.
	var a: Vector3 = Vector3(230.0, 0.0, 1600.0)
	var b: Vector3 = Vector3(230.0, 0.0, 1200.0)
	var short: float = CityRoads.route_length(CityRoads.find_route(a, b))
	var round_trip: float = CityRoads.route_length(CityRoads.find_route(a, b, Vector3.ZERO, true))
	assert_true(round_trip > short + 800.0, "round the closed bridge: %.0f m instead of %.0f" % [round_trip, short])
	CityRoads.set_gate_closed(CityFrame.GATE_HARBOR_BRIDGE, false)
	assert_false(CityRoads.set_gate_closed(&"no_such_gate", true), "unknown gate")


func test_street_table_for_other_drivers() -> void:
	var ids: Dictionary = {}
	for row: Dictionary in CityRoads.get_street_table():
		assert_false(ids.has(row["id"]), "%s only once" % row["id"])
		ids[row["id"]] = row
	assert_eq(String(ids[&"street_4"]["name_key"]), "DISTRICT_STREET_4")
	var lanes: Array[StringName] = CityRoads.get_lane_streets()
	assert_eq(lanes.size(), CityRoads.get_graph().get_lane_count(), "one id per lane")
	for id: StringName in lanes:
		if not ids.has(id):
			fail("lane on unknown road '%s'" % id)
			return


func test_district_lookup() -> void:
	for d: int in PLACES.size():
		assert_eq(CityLayout.get_city().district_at(PLACES[d]), d)
	assert_eq(CityPlan.district_at(Vector3(1560.0, 6.0, 1440.0)), CityPlan.SOUTH_QUARTER, "Liberty Bridge: the southern neighbour")
	assert_eq(CityPlan.district_at(Vector3(-300.0, 0.0, 700.0)), CityPlan.HARBOR, "the sea before the harbour")
	assert_eq(CityPlan.district_at(Vector3(3200.0, 0.0, 700.0)), CityPlan.OUTSKIRTS, "the east wing")
	for c: Vector2i in CityPlan.all_chunks():
		assert_true(CityPlan.district_of_chunk(c) >= 0)
	assert_eq(CityPlan.district_of_chunk(Vector2i(9, 9)), -1, "no chunk there")

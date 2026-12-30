extends TestCase
## The connecting world: waves (one height for the shader and the boats), what is water, the sea's current that turns
## boats round, the tunnel, thick fog in the harbour, the opening Harbor Bridge (schedule, bells and barriers, gate for the
## traffic, API for missions), the freight track, the edges of the map.

var _hour: float = 12.0
var _bridge: HarborBridge = null


func before_each() -> void:
	_hour = TimeWeather.hour


func after_each() -> void:
	TimeWeather.hour = _hour
	WaterSurface.storm = 0.0
	if _bridge != null:
		remove_child(_bridge)
		_bridge.queue_free()
		_bridge = null
	CityRoads.set_gate_closed(CityFrame.GATE_HARBOR_BRIDGE, false)


func test_water_height() -> void:
	WaterSurface.storm = 0.0
	var calm_sea: float = 0.0
	var calm_river: float = 0.0
	for k: int in 60:
		var t: float = float(k) * 0.7
		calm_sea = maxf(calm_sea, absf(WaterSurface.get_height(-200.0, 1000.0, t) - CityPlan.WATER_Y))
		calm_river = maxf(calm_river, absf(WaterSurface.get_height(1500.0, 1440.0, t) - CityPlan.WATER_Y))
	assert_true(calm_sea > 0.05 and calm_sea < 0.4, "small waves on the calm sea (%.2f m)" % calm_sea)
	assert_true(calm_river > 0.01 and calm_river < calm_sea, "smaller ones on the river (%.2f m)" % calm_river)
	WaterSurface.storm = 1.0
	var storm: float = 0.0
	for k2: int in 60:
		storm = maxf(storm, absf(WaterSurface.get_height(-200.0, 1000.0, float(k2) * 0.7) - CityPlan.WATER_Y))
	assert_true(storm > calm_sea * 3.0, "high waves in a storm (%.2f m)" % storm)
	assert_true(WaterSurface.get_normal(-200.0, 1000.0).y > 0.7, "the surface looks up")
	assert_near(WaterSurface.get_height(-200.0, 1000.0, 3.0), WaterSurface.get_height(-200.0, 1000.0, 3.0), 0.0001, "same place and time, same height")


func test_what_is_water() -> void:
	for p: Vector3 in [Vector3(-200.0, 0.0, 700.0), Vector3(1500.0, 0.0, 1440.0), Vector3(100.0, 0.0, 2000.0), Vector3(3300.0, 0.0, 1440.0)]:
		assert_true(WaterSurface.is_water(p), "water at %s" % p)
	for p2: Vector3 in [Vector3(1500.0, 0.0, 1360.0), Vector3(1500.0, 0.0, 1520.0), Vector3(230.0, 0.0, 2000.0), Vector3(1960.0, 0.0, 2860.0)]:
		assert_false(WaterSurface.is_water(p2), "land at %s" % p2)


func test_sea_turns_boats_round() -> void:
	assert_eq(CityFrameRuntime.sea_push(Vector3(-400.0, 0.0, 800.0)), Vector3.ZERO, "free sea")
	var far: Vector3 = CityFrameRuntime.sea_push(Vector3(CityPlan.SEA_LIMIT_X - 60.0, 0.0, 800.0))
	assert_true(far.x > 4.0 and absf(far.z) < 0.01, "pushed back to the shore 800 m out")
	assert_true(CityFrameRuntime.sea_push(Vector3(-100.0, 0.0, -50.0)).z > 0.0, "back from the north")
	assert_true(CityFrameRuntime.sea_push(Vector3(-100.0, 0.0, 3040.0)).z < 0.0, "back from the south")
	assert_true(CityFrameRuntime.sea_push(Vector3(3480.0, 0.0, 1440.0)).x < 0.0, "back from the river's east end")
	assert_eq(CityFrameRuntime.sea_push(Vector3(1500.0, 0.0, 800.0)), Vector3.ZERO, "nothing on land")


func test_tunnel_depth() -> void:
	var mid: Vector3 = Vector3(CityPlan.TUNNEL_X, CityPlan.TUNNEL_FLOOR_Y + 1.0, 1400.0)
	assert_true(CityFrameRuntime.tunnel_depth(mid) > 150.0, "deep inside in the middle")
	assert_eq(CityFrameRuntime.tunnel_depth(Vector3(CityPlan.TUNNEL_X, 1.0, 1400.0)), 0.0, "not above it")
	assert_eq(CityFrameRuntime.tunnel_depth(Vector3(CityPlan.TUNNEL_X + 40.0, -8.0, 1400.0)), 0.0, "not beside it")
	assert_eq(CityFrameRuntime.tunnel_depth(Vector3(CityPlan.TUNNEL_X, 1.0, 1700.0)), 0.0, "not on the street before it")
	var covered: float = TunnelBuilder.PORTAL_SOUTH_Z - TunnelBuilder.PORTAL_NORTH_Z
	var with_ramps: float = CityFrame.TUNNEL_RAMP_SOUTH_Z - CityFrame.TUNNEL_RAMP_NORTH_Z
	assert_true(covered > 370.0 and with_ramps < 530.0, "about 450 m long (%.0f m covered, %.0f m with the ramps)" % [covered, with_ramps])


func test_harbor_fog_area() -> void:
	assert_near(CityFrameRuntime.harbor_factor(Vector3(400.0, 0.0, 700.0)), 1.0, 0.001, "in the harbour")
	assert_near(CityFrameRuntime.harbor_factor(Vector3(1500.0, 0.0, 1440.0)), 1.0, 0.001, "over the river")
	assert_near(CityFrameRuntime.harbor_factor(Vector3(1500.0, 0.0, 2300.0)), 0.0, 0.001, "not in the South Quarter")


func _make_bridge() -> HarborBridge:
	TimeWeather.hour = 12.0
	_bridge = HarborBridge.new()
	add_child(_bridge)
	_bridge.set_physics_process(false)
	return _bridge


func _run(seconds: float) -> void:
	for k: int in ceili(seconds / 0.1):
		_bridge.step(0.1)
		for n: Node in _bridge.find_children("*", "BarrierGate", true, false):
			n._process(0.1)


func test_bridge_opens_on_request_and_stops_the_traffic() -> void:
	var b: HarborBridge = _make_bridge()
	assert_true(b.is_passable(), "down at first")
	var events: Array[String] = []
	b.opened.connect(func() -> void: events.append("open"))
	b.reopened_to_traffic.connect(func() -> void: events.append("cars"))
	assert_true(b.request_open(), "a ship asks")
	assert_false(b.request_open(), "already busy")
	assert_true(CityRoads.is_gate_closed(CityFrame.GATE_HARBOR_BRIDGE), "traffic stops at the first bell")
	_run(HarborBridge.WARNING_S - 0.5)
	assert_eq(b.lift, 0.0, "first the warning, then it lifts")
	_run(HarborBridge.RAISE_S + 1.5)
	assert_true(b.is_open, "open: a ship may pass")
	assert_near(b.lift, 1.0, 0.001)
	var tip: Vector3 = (b.get_node(^"LeafSouth") as Node3D).global_transform * Vector3(0.0, 0.0, -HarborBridge.LEAF_M)
	assert_true(tip.y > CityPlan.BRIDGE_DECK_Y + 20.0, "the leaf's tip is high up (%.1f m)" % tip.y)
	_run(HarborBridge.UP_S + HarborBridge.RAISE_S + 1.0)
	assert_true(b.is_passable(), "down again")
	assert_false(CityRoads.is_gate_closed(CityFrame.GATE_HARBOR_BRIDGE), "traffic goes on")
	assert_eq(events, ["open", "cars"] as Array[String])
	var stopped: float = HarborBridge.WARNING_S + HarborBridge.UP_S + HarborBridge.RAISE_S * 2.0
	assert_near(stopped, 90.0, 10.0, "traffic waits about 90 real seconds (partA)")


func test_bridge_waits_for_everybody_and_missions_can_hold_it() -> void:
	var b: HarborBridge = _make_bridge()
	var man: Node3D = Node3D.new()
	add_child(man)
	man.position = Vector3(CityPlan.HARBOR_BRIDGE_X, CityPlan.BRIDGE_DECK_Y, CityFrame.BASCULE_SEAM_Z + 10.0)
	b.player = man
	b.request_open()
	_run(HarborBridge.WARNING_S + 10.0)
	assert_eq(b.lift, 0.0, "nobody is lifted with the leaf")
	man.position.z = CityFrame.BASCULE_SOUTH_Z + 30.0
	b.hold_open = true
	_run(HarborBridge.RAISE_S + HarborBridge.UP_S + 30.0)
	assert_true(b.is_open, "held open")
	b.close_now()
	_run(HarborBridge.RAISE_S + 0.5)
	assert_true(b.is_passable(), "closed on demand")
	b.force(true)
	assert_true(b.is_open and CityRoads.is_gate_closed(CityFrame.GATE_HARBOR_BRIDGE), "put up at once")
	b.force(false)
	assert_true(b.is_passable())
	man.queue_free()


func test_bridge_schedule() -> void:
	var b: HarborBridge = _make_bridge()
	var openings: int = 0
	for m: int in range(12 * 60, 36 * 60, 2):
		TimeWeather.hour = fposmod(float(m) / 60.0, 24.0)
		b.step(0.02)
		if b.state != HarborBridge.State.DOWN:
			openings += 1
			b.force(false)
	assert_eq(openings, 6, "every four hours")
	TimeWeather.hour = 13.0
	b.step(0.02)
	assert_near(b.seconds_to_next_opening(), 120.0, 1.0, "next at 14:00")
	TimeWeather.hour = 19.0
	b.step(0.02)
	assert_eq(b.state, HarborBridge.State.DOWN, "a jump of the clock opens nothing")
	b.schedule_enabled = false
	TimeWeather.hour = 22.05
	b.step(0.02)
	assert_eq(b.state, HarborBridge.State.DOWN, "no timetable while a mission has it off")


func test_barrier_gate() -> void:
	var g: BarrierGate = BarrierGate.new()
	g.arm_length = 5.0
	g.has_bell = false
	add_child(g)
	assert_false(g.is_down())
	g.set_closed(true)
	for k: int in 50:
		g._process(0.1)
	assert_true(g.is_down(), "arm down after a few seconds")
	g.set_closed(false, true)
	assert_false(g.is_down(), "up at once")
	g.queue_free()


func test_freight_track_follows_the_plan() -> void:
	var pts: PackedVector3Array = CityRoads.get_freight_track()
	assert_true(pts.size() > 100, "a fine polyline")
	for want: Vector3 in [CityPlan.FREIGHT_LINE[0], CityPlan.FREIGHT_LINE[CityPlan.FREIGHT_LINE.size() - 1], CityPlan.WATER_JUNCTION,
			Vector3(2412.0, 13.0, 1440.0)]:
		var best: float = INF
		for i: int in pts.size() - 1:
			best = minf(best, Geometry3D.get_closest_point_to_segment(want, pts[i], pts[i + 1]).distance_to(want))
		assert_true(best < 3.0, "the track passes %s (%.1f m)" % [want, best])
	var steep: float = 0.0
	for i2: int in pts.size() - 1:
		var flat: float = Vector2(pts[i2 + 1].x - pts[i2].x, pts[i2 + 1].z - pts[i2].z).length()
		steep = maxf(steep, absf(pts[i2 + 1].y - pts[i2].y) / maxf(flat, 0.01))
	assert_true(steep < 0.12, "a train can climb it (%.2f)" % steep)


func test_map_edges() -> void:
	for p: Vector2 in [Vector2(1500.0, 60.0), Vector2(3400.0, 700.0), Vector2(1990.0, 3300.0), Vector2(100.0, 2900.0), Vector2(-600.0, 1200.0)]:
		assert_true(MapEdge.is_inside(p.x, p.y), "%s is playable" % p)
	for p2: Vector2 in [Vector2(1500.0, -40.0), Vector2(3560.0, 700.0), Vector2(3000.0, 3200.0), Vector2(1200.0, 3100.0)]:
		assert_false(MapEdge.is_inside(p2.x, p2.y), "%s is behind the hills" % p2)
	# Every road of the city ends inside.
	for l: CityRoadNet.Link in CityRoads.get_network().links:
		for q: Vector3 in l.pts:
			if not MapEdge.is_inside(q.x, q.z):
				fail("road %s leaves the map at %s" % [l.road.id, q])
				return

extends Node
## Drives the police car through the city for tests/play/city_drive.gd (see there).

## name -> [places the way must pass (on a bridge: its middle), the last one is where the leg ends].
const LEGS: Dictionary[String, Array] = {
	"tunnel": [Vector3(1760.0, -9.0, 1400.0), Vector3(1760.0, 0.0, 1085.0)],
	"downtown": [Vector3(1400.0, 0.0, 790.0)],
	"hill": [Vector3(2300.0, 0.0, 790.0)],
	"hill_top": [Vector3(2470.0, 45.0, 470.0)],
	"east_bridge": [Vector3(2400.0, 6.0, 1440.0), Vector3(2300.0, 0.0, 1955.0)],
	"outskirts": [Vector3(2400.0, 0.0, 2520.0), Vector3(1900.0, 0.0, 2680.0)],
	"market": [Vector3(700.0, 0.0, 1791.0)],
	"harbor_bridge": [Vector3(230.0, 6.0, 1440.0), Vector3(400.0, 0.0, 1310.0)],
	"harbor": [Vector3(620.0, 0.0, 800.0)],
	"liberty_bridge": [Vector3(1560.0, 0.0, 1200.0), Vector3(1560.0, 6.0, 1440.0), Vector3(1700.0, 0.0, 1789.0)],
	"ring": [Vector3(1560.0, 0.0, 2525.0), Vector3(2970.0, 0.0, 2000.0), Vector3(2970.0, 0.0, 600.0), Vector3(2000.0, 0.0, 60.0), Vector3(620.0, 0.0, 200.0)],
}
const TOP_KMH: float = 72.0
const SIDE_ACCEL: float = 3.6
const BRAKE_MPS2: float = 4.2
const LOOK_MIN_M: float = 5.5
const LOOK_PER_MPS: float = 0.62
const STUCK_S: float = 14.0
const OFF_ROAD_M: float = 7.0
const FALL_M: float = 2.0
const LEG_LIMIT_S: float = 900.0
const ARRIVE_M: float = 12.0

var _world: GameWorld = null
var _log: bool = false
var _failed: Array[String] = []
var _network: RoadNetwork = null


## Plays the legs named in [param args]; returns how many failed.
func run(args: PackedStringArray) -> int:
	var tree: SceneTree = get_tree()
	var root: Window = tree.root
	var legs: Array[String] = []
	var traffic: bool = false
	var rain: bool = false
	for a: String in args:
		if LEGS.has(a):
			legs.append(a)
		traffic = traffic or a == "--traffic"
		rain = rain or a == "--rain"
		_log = _log or a == "--log"
		if a.begins_with("--quality="):
			GameState.quality_level = int(a.get_slice("=", 1))
	if legs.is_empty():
		legs.assign(LEGS.keys())
	MissionManager.reset()
	_world = (load("res://world/game/game_world.tscn") as PackedScene).instantiate() as GameWorld
	_world.show_briefing = false
	_world.enable_autosave = false
	_world.capture_mouse = false
	_world.with_life = traffic
	_world.restore_saved_state = false
	_world.record_world_state = false
	root.add_child(_world)
	await tree.process_frame
	TimeWeather.auto_weather = false
	if rain:
		TimeWeather.set_weather(TimeWeather.Weather.RAIN, 0.0)
		TimeWeather.set_wetness_immediate(1.0)
	_world.frame.bridge.schedule_enabled = false
	_world.player.global_position = _world.car.global_transform * Vector3(2.0, 0.3, 0.0)
	for k: int in 10:
		await get_tree().physics_frame
	_world.enter_car()
	_network = RoadNetwork.get_active()
	var start: Dictionary = CityRoads.nearest_lane(Vector3(1650.0, 0.0, 1789.0), Vector3.RIGHT)
	if legs[0] != "tunnel":
		start = _start_of(legs[0])
	_put_car(start)
	for k2: int in 30:
		await get_tree().physics_frame
	print("== City drive: %s ==" % ", ".join(legs))
	(_world.car as DrivableVehicle).crashed.connect(func(speed_change: float, other: Node, _at: Vector3) -> void:
		if speed_change > 4.0:
			print("CRASH %.0f km/h with %s (%s) at %s" % [speed_change * 3.6, other.name if other != null else &"?", other.get_parent().name if other != null else &"?",
					_world.car.global_position.round()]))
	var t0: int = Time.get_ticks_msec()
	for leg: String in legs:
		await _drive_leg(leg)
	print("== %d of %d legs passed (%.0f s) ==" % [legs.size() - _failed.size(), legs.size(), float(Time.get_ticks_msec() - t0) / 1000.0])
	for f: String in _failed:
		print("   FAILED: ", f)
	root.remove_child(_world)
	_world.free()
	return _failed.size()


## Where a leg starts when it runs alone: the end of the leg before it.
func _start_of(leg: String) -> Dictionary:
	var keys: Array = LEGS.keys()
	var i: int = keys.find(leg)
	var before: Array = LEGS[keys[i - 1]]
	return CityRoads.nearest_lane(before[before.size() - 1])


func _put_car(lane: Dictionary) -> void:
	var at: Vector3 = lane["point"]
	_world.streamer.load_around_now(at)
	_world.car.global_transform = Transform3D(Basis.looking_at(-(lane["direction"] as Vector3), Vector3.UP), at + Vector3.UP * 0.7)
	_world.car.linear_velocity = Vector3.ZERO
	_world.car.angular_velocity = Vector3.ZERO


## The way of a leg: through all its places.
func _way(leg: String) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var at: Vector3 = _world.car.global_position
	var look: Vector3 = _world.car.global_basis.z
	for to: Vector3 in LEGS[leg]:
		var part: PackedVector3Array = CityRoads.find_route(at, to, look)
		if part.size() < 2:
			return PackedVector3Array()
		out.append_array(part if out.is_empty() else part.slice(1))
		at = part[part.size() - 1]
		look = (part[part.size() - 1] - part[part.size() - 2]).normalized()
	return out


func _drive_leg(leg: String) -> void:
	var way: PackedVector3Array = _way(leg)
	if way.is_empty():
		_fail(leg, "no way from %s" % _world.car.global_position)
		return
	var car: Node3D = _world.car
	var length: float = CityRoads.route_length(way)
	var i: int = 0
	var time: float = 0.0
	var still: float = 0.0
	var last: Vector3 = car.global_position
	var worst_off: float = 0.0
	var worst_low: float = 0.0
	var top: float = 0.0
	var log_s: float = 0.0
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	while true:
		await get_tree().physics_frame
		time += dt
		var pos: Vector3 = car.global_position
		var kmh: float = float(car.call(&"get_speed_kmh"))
		var mps: float = maxf(kmh / 3.6, 0.0)
		top = maxf(top, kmh)
		# The piece of the way he is on.
		var best: float = INF
		var here: Vector3 = pos
		for k: int in range(i, mini(i + 8, way.size() - 1)):
			var q: Vector3 = Geometry3D.get_closest_point_to_segment(pos, way[k], way[k + 1])
			var d: float = q.distance_to(pos)
			if d < best - 0.01:
				best = d
				i = k
				here = q
		var off: float = Vector2(pos.x - here.x, pos.z - here.z).length()
		worst_off = maxf(worst_off, off)
		worst_low = maxf(worst_low, here.y - pos.y)
		if off > OFF_ROAD_M:
			_fail(leg, "left the road by %.1f m at %s" % [off, pos])
			break
		if here.y - pos.y > FALL_M:
			_fail(leg, "fell at %s (road at %.1f)" % [pos, here.y])
			break
		still = 0.0 if pos.distance_to(last) > 1.5 or not (_network == null or _network.shut_gates.is_empty()) else still + dt
		if still == 0.0:
			last = pos
		if still > (STUCK_S if not _world.with_life else STUCK_S * 5.0):
			_fail(leg, "stuck at %s, %d m of %d m" % [pos, roundi(CityRoads.route_length(way.slice(0, i + 1))), roundi(length)])
			break
		if time > LEG_LIMIT_S:
			_fail(leg, "too slow")
			break
		if pos.distance_to(way[way.size() - 1]) < ARRIVE_M and i >= way.size() - 5:
			print("PASS  %s: %d m in %.0f s, top %.0f km/h, at most %.1f m from the lane line, draw %.1f m low" % [leg, roundi(length), time, top, worst_off, worst_low])
			break
		_steer(car, way, i, here, mps)
		log_s -= dt
		if _log and log_s <= 0.0:
			log_s = 5.0
			print("   %s %.0f s %s %.0f km/h off %.1f" % [leg, time, pos.round(), kmh, off])
	car.call(&"set_drive_input", 0.0, 1.0, 0.0, false)
	for k2: int in 40:
		await get_tree().physics_frame


## Pure pursuit along the way, slow before bends.
func _steer(car: Node3D, way: PackedVector3Array, i: int, here: Vector3, mps: float) -> void:
	var look: float = LOOK_MIN_M + mps * LOOK_PER_MPS
	var target: Vector3 = way[way.size() - 1]
	var left: float = look
	var at: Vector3 = here
	for k: int in range(i + 1, way.size()):
		var d: float = at.distance_to(way[k])
		if d >= left:
			target = at.lerp(way[k], left / maxf(d, 0.001))
			break
		left -= d
		at = way[k]
	var local: Vector3 = car.global_transform.affine_inverse() * target
	var dist: float = maxf(Vector2(local.x, local.z).length(), 1.0)
	var steer_rad: float = atan2(2.0 * 2.9 * local.x / dist, dist)
	var full: float = VehicleDrivetrain.max_steer_for_speed(car.get(&"tuning") as VehicleTuning, mps * 3.6)
	# Speed for the bends in the next stretch.
	var limit: float = minf(TOP_KMH / 3.6, CityRoads.get_speed_limit(here) * 1.15)
	var ahead: float = 0.0
	var p: Vector3 = here
	var reach: float = mps * mps / (2.0 * BRAKE_MPS2) + 12.0
	for k2: int in range(i + 1, way.size() - 1):
		var a: Vector3 = way[k2] - p
		var b: Vector3 = way[k2 + 1] - way[k2]
		ahead += a.length()
		if ahead > reach:
			break
		var turn: float = absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)))
		if turn > 0.02 and a.length() > 0.2:
			var radius: float = maxf((a.length() + b.length()) * 0.5 / turn, 4.5)
			var v: float = sqrt(SIDE_ACCEL * radius)
			limit = minf(limit, sqrt(v * v + 2.0 * BRAKE_MPS2 * maxf(ahead - 3.0, 0.0)))
		p = way[k2]
	var to_end: float = here.distance_to(way[way.size() - 1])
	if to_end < 60.0:
		limit = minf(limit, maxf(sqrt(2.0 * BRAKE_MPS2 * to_end), 2.5))
	var gas: float = clampf((limit - mps) * 0.6, 0.0, 1.0)
	var brake: float = clampf((mps - limit - 0.6) * 0.45, 0.0, 1.0)
	# Level crossings and the harbour bridge: like every driver he waits at the barrier.
	var gate: float = _network.gate_distance(here, way, i + 1, 60.0) if _network != null else INF
	if gate < INF:
		limit = minf(limit, sqrt(2.0 * BRAKE_MPS2 * maxf(gate - 0.5, 0.0)))
		gas = clampf((limit - mps) * 0.6, 0.0, 1.0)
		brake = clampf((mps - limit) * 0.45, 0.0, 1.0)
	if _world.with_life and _blocked(car, mps):
		gas = 0.0
		brake = 0.8
	car.call(&"set_drive_input", gas, brake, clampf(steer_rad / maxf(full, 0.01), -1.0, 1.0), false)


## Somebody in front (with traffic on).
func _blocked(car: Node3D, mps: float) -> bool:
	var f: Vector3 = car.global_basis.z
	var reach: float = 7.0 + mps * mps / (2.0 * BRAKE_MPS2) + mps * 0.4
	for c: TrafficManager.Car in _world.life.traffic.cars:
		var rel: Vector3 = c.node.global_position - car.global_position
		var along: float = rel.dot(f)
		if along > 1.0 and along < reach + c.half_length and absf(rel.dot(f.cross(Vector3.UP))) < 1.9 and absf(rel.y) < 3.0:
			return true
	# Street cars that became real ones (TrafficManager.take_over) and everything else with wheels.
	for n: Node in get_tree().get_nodes_in_group(DrivableVehicle.GROUP):
		var v: DrivableVehicle = n as DrivableVehicle
		if v == null or v == car:
			continue
		var rel2: Vector3 = v.global_position - car.global_position
		var along2: float = rel2.dot(f)
		if along2 > 1.0 and along2 < reach + v.spec.length * 0.5 and absf(rel2.dot(f.cross(Vector3.UP))) < 1.9 and absf(rel2.y) < 3.0:
			return true
	return false


func _fail(leg: String, why: String) -> void:
	var damage: VehicleDamage = (_world.car as DrivableVehicle).damage
	why += " (damage stage %d, %.0f points)" % [damage.stage, damage.points_lost]
	_failed.append("%s: %s" % [leg, why])
	print("FAIL  %s: %s" % [leg, why])
	damage.repair()
	# The next leg starts where this one should have ended.
	_put_car(CityRoads.nearest_lane((LEGS[leg] as Array)[(LEGS[leg] as Array).size() - 1]))

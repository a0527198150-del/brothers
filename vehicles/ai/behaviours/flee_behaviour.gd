class_name FleeBehaviour
extends DriveBehaviour
## A driver who runs from the police (partA "איך רכב פושעים מגיב", partE §6.4). He hesitates a moment, then flat out:
## at every junction he picks the street away from the police he knows about, now and then a short cut or a wrong
## turn into a dead end; he weaves in front of a car on his tail, his nerves wear down with every second of siren,
## every hit and every roadblock, and then he makes mistakes. He gives up when he is boxed in, spun round, on his
## rims or out of nerve: the driver stops, and result is &"gave_up" - what happens then (hands up or on foot) is
## the ChaseDirector's.

signal turned(street: StringName, heading: Vector3)
signal hesitating
signal saw_roadblock(position: Vector3)

const AHEAD_M: float = 130.0
const NEAR_POLICE_M: float = 45.0
const BLOCK_SIGHT_M: float = 75.0
const BOXED_RADIUS_M: float = 13.0
const BOXED_S: float = 2.6
const STRESS_PER_S: float = 0.0035
const STRESS_NEAR_PER_S: float = 0.009
const STRESS_HIT: float = 0.14
const STRESS_BLOCK: float = 0.12
const STRESS_FLAT: float = 0.22
const RAM_TIME_S: float = 2.2
const PANIC_AT: float = 0.72
const HIDEOUT_NEAR_M: float = 45.0
const HIDEOUT_BRAKE: float = 4.5
## Out of nerve: from here on he only looks for a place to stop, and at the second mark he pulls up wherever he is.
const BROKEN_AT: float = 1.0
const BEATEN_AT: float = 1.4

## Police cars that chase him.
var pursuers: Array[Node3D] = []
## Known roadblocks and spike strips.
var blocks: Array[Vector3] = []
## 0..1; at 1 he gives up.
var stress: float = 0.0
## Stress grows with this factor (criminal types).
var stress_factor: float = 1.0
var hesitation_s: float = 0.6
## Chance that he takes a dead end by mistake at a junction.
var wrong_turn_chance: float = 0.06
## Wants to get there (his gang's place), Vector3.INF = just away.
var hideout: Vector3 = Vector3.INF
## Rams the first police car in front of him.
var rams: bool = false
## Lost his pursuers: drives normally so nobody looks at him.
var calm: bool = false
## Keeps him inside (the loaded world); empty = everywhere.
var area: Rect2 = Rect2()
## Speed of ordinary fleeing as a share of his top speed.
var pace: float = 1.0
var _boxed_s: float = 0.0
var _seen_blocks: Dictionary[int, bool] = {}
var _street: StringName = &""
var _weave_t: float = 0.0
var _ram_s: float = 0.0
var _spin_s: float = 0.0
var _known_flats: int = 0
var _connected: bool = false


func get_id() -> StringName:
	return &"flee"


func begin(driver: RoadDriver) -> void:
	hesitating.emit()
	driver.clear_path()
	if not _connected:
		_connected = true
		driver.vehicle.crashed.connect(_on_crashed)
		driver.stuck.connect(_on_stuck.bind(driver))


func end(driver: RoadDriver) -> void:
	if _connected and is_instance_valid(driver.vehicle):
		_connected = false
		driver.vehicle.crashed.disconnect(_on_crashed)
		for c: Dictionary in driver.stuck.get_connections():
			if (c["callable"] as Callable).get_object() == self:
				driver.stuck.disconnect(c["callable"])


func plan(driver: RoadDriver, delta: float) -> void:
	var car: DrivableVehicle = driver.vehicle
	if hesitation_s > 0.0:
		hesitation_s -= delta
		driver.stop_distance = INF
		driver.speed_cap = maxf(car.get_speed_mps() - 1.0, 0.0)
		driver.extend_path(60.0, _choose.bind(driver))
		return
	var near: Node3D = nearest_pursuer(car.global_position)
	var police_m: float = near.global_position.distance_to(car.global_position) if near != null else INF
	if _feel(driver, delta, police_m):
		return
	driver.stop_distance = INF
	driver.hurry = not calm
	driver.obey_lights = calm
	driver.ignore_limits = not calm
	driver.speed_cap = driver.profile.top_kmh / 3.6 * pace if not calm else 12.0
	driver.corner_boost = 1.0
	if stress > PANIC_AT:
		# Panic: too fast into corners, more mistakes.
		driver.corner_boost = 1.18
		if driver.rng.randf() < delta * 0.18:
			driver.make_mistake(&"late_brake" if driver.rng.randf() < 0.5 else &"swerve")
	if not driver.extend_path(AHEAD_M, _choose.bind(driver)) and driver.at_path_end(6.0):
		_dead_end(driver)
	_look_for_blocks(driver)
	_choose_line(driver, near, police_m, delta)
	if hideout != Vector3.INF:
		_make_for_hideout(driver)
	_tell_turns(driver)


## The closest living pursuer.
func nearest_pursuer(from: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d: float = INF
	for p: Node3D in pursuers:
		if not is_instance_valid(p) or not p.is_inside_tree():
			continue
		var d: float = p.global_position.distance_squared_to(from)
		if d < best_d:
			best_d = d
			best = p
	return best


## His nerves and hopes for this moment. True = it is over for him: he only brakes now.
func _feel(driver: RoadDriver, delta: float, police_m: float) -> bool:
	var car: DrivableVehicle = driver.vehicle
	if calm:
		stress = maxf(stress - delta * 0.02, 0.0)
	else:
		var hold: float = lerpf(1.6, 0.6, driver.profile.nerve) * stress_factor
		stress += delta * STRESS_PER_S * hold
		if police_m < NEAR_POLICE_M:
			stress += delta * STRESS_NEAR_PER_S * hold
	var flats: int = car.damage.flat_count()
	if flats > _known_flats:
		stress += STRESS_FLAT * float(flats - _known_flats)
		_known_flats = flats
	var slow: bool = absf(car.get_speed_mps()) < 2.2
	# Boxed in: standing still with police round him.
	if slow and police_m < BOXED_RADIUS_M:
		_boxed_s += delta * (1.0 + stress)
	else:
		_boxed_s = maxf(_boxed_s - delta * 0.7, 0.0)
	# Spun round: standing across or backwards.
	if absf(car.angular_velocity.y) > 2.0 and car.simulated:
		_spin_s = 1.6
	_spin_s = maxf(_spin_s - delta, 0.0)
	var hopeless: bool = car.is_disabled() or (flats >= 2 and _on_rims(car)) or _boxed_s > BOXED_S or (stress >= BROKEN_AT and car.get_speed_mps() < 16.0) or stress >= BEATEN_AT
	if hopeless or (_spin_s > 0.0 and slow and police_m < 25.0 and stress > 0.3):
		driver.stop_distance = 0.0
		driver.speed_cap = 0.0
		if absf(car.get_speed_mps()) < 2.0:
			finish(RESULT_GAVE_UP)
		return true
	return done


func _on_rims(car: DrivableVehicle) -> bool:
	for s: float in car.damage.flat_s:
		if s >= VehicleDamage.RIM_AFTER_S * 0.5:
			return true
	return false


func _on_crashed(speed_change: float, other: Node, _local: Vector3) -> void:
	if speed_change > 2.0:
		stress += STRESS_HIT * clampf(speed_change / 6.0, 0.4, 1.6) * stress_factor * (1.4 if other is DrivableVehicle else 1.0)


func _on_stuck(times: int, driver: RoadDriver) -> void:
	stress += 0.08
	if times >= 4:
		var near: Node3D = nearest_pursuer(driver.vehicle.global_position)
		if near != null and near.global_position.distance_to(driver.vehicle.global_position) < 40.0:
			finish(RESULT_GAVE_UP)
		else:
			_dead_end(driver)


func add_stress(amount: float) -> void:
	stress += amount


# --- where to -------------------------------------------------------------------------------------------------

## The next street: away from the police, away from roadblocks he knows, toward his hideout, long streets first.
func _choose(lane: RoadNetwork.Lane, driver: RoadDriver) -> RoadNetwork.Lane:
	var best: RoadNetwork.Lane = null
	var best_score: float = -INF
	var wrong: bool = driver.rng.randf() < wrong_turn_chance * (2.0 if stress > PANIC_AT else 1.0) and not calm
	# He knows the way to his hideout, over the bridges too.
	var way_home: int = driver.network.next_toward(lane, hideout, blocks, true) if hideout != Vector3.INF else -1
	for id: int in lane.next:
		var option: RoadNetwork.Lane = driver.network.lanes[id]
		if option.closed:
			continue
		var after: RoadNetwork.Lane = option
		if option.junction and not option.next.is_empty():
			after = driver.network.lanes[option.next[0]]
		var end: Vector3 = after.points[after.points.size() - 1]
		var score: float = driver.rng.randf() * 0.7
		if after.next.is_empty():
			score += 0.4 if wrong else -9.0
		if after.gated:
			score -= 8.0
		if area.has_area() and not area.has_point(Vector2(end.x, end.z)):
			score -= 8.0
		if option.junction and option.points.size() <= 2:
			score += 0.35
		if option.shortcut:
			score += 0.6 if not calm else -4.0
		for p: Node3D in pursuers:
			if not is_instance_valid(p) or not p.is_inside_tree():
				continue
			var d: float = driver.network.project(after, p.global_position).distance
			score -= clampf(1.0 - d / 90.0, 0.0, 1.0) * 1.6
			score += clampf(end.distance_to(p.global_position) / 400.0, 0.0, 0.8)
		for b: Vector3 in blocks:
			if driver.network.project(after, b).distance < 12.0 or driver.network.project(option, b).distance < 12.0:
				score -= 6.0
		if id == way_home:
			score += 2.4 if calm else 1.5
		if score > best_score:
			best_score = score
			best = option
	return best


## Nowhere to go on: turn round (or give up in front of the police).
func _dead_end(driver: RoadDriver) -> void:
	stress += 0.1
	var back: RoadNetwork.Spot = driver.network.nearest_lane(driver.vehicle.global_position, -driver.vehicle.global_basis.z, true)
	if back == null:
		finish(RESULT_GAVE_UP)
		return
	driver.clear_path()
	driver.append_lane(back.lane, back.offset)


## A roadblock on his way comes into view: he turns off when he still can, else goes for the gap.
func _look_for_blocks(driver: RoadDriver) -> void:
	for i: int in blocks.size():
		if _seen_blocks.has(i):
			continue
		var d: float = driver.vehicle.global_position.distance_to(blocks[i])
		if d > BLOCK_SIGHT_M:
			continue
		_seen_blocks[i] = true
		stress += STRESS_BLOCK
		saw_roadblock.emit(blocks[i])
		# Choose the way again from the lane he is on.
		var spot: RoadNetwork.Spot = driver.network.nearest_lane(driver.vehicle.global_position, driver.vehicle.global_basis.z)
		if spot != null and driver.network.project(spot.lane, blocks[i]).distance > 12.0:
			driver.clear_path()
			driver.append_lane(spot.lane, spot.offset)
			driver.extend_path(AHEAD_M, _choose.bind(driver))


## The last metres to his gate or yard: straight in, stands, done (&"arrived").
func _make_for_hideout(driver: RoadDriver) -> void:
	var to: Vector3 = hideout - driver.vehicle.global_position
	to.y = 0.0
	var d: float = to.length()
	if d > HIDEOUT_NEAR_M:
		return
	driver.direct_point = hideout
	driver.direct_speed = sqrt(2.0 * HIDEOUT_BRAKE * maxf(d - 3.0, 0.0))
	driver.stop_distance = maxf(d - 3.0, 0.0)
	if d < 9.0 and driver.vehicle.get_speed_mps() < 1.5:
		finish(RESULT_ARRIVED)


## Weaves in front of a car on his tail; rams the police in front of him when he is that kind.
func _choose_line(driver: RoadDriver, near: Node3D, police_m: float, delta: float) -> void:
	driver.want_lateral = 0.0
	driver.direct_point = Vector3.INF
	driver.ignored.clear()
	if near == null or calm:
		return
	var local: Vector3 = driver.vehicle.global_transform.affine_inverse() * near.global_position
	if rams and _ram_s < RAM_TIME_S and local.z > 0.0 and police_m < 26.0 and near is DrivableVehicle:
		_ram_s += delta
		driver.ignored = [near]
		driver.direct_point = near.global_position + near.global_basis.z * -1.0
		driver.direct_speed = 14.0
		return
	if local.z < 0.0 and police_m < 22.0 and driver.vehicle.get_speed_mps() > 9.0:
		_weave_t += delta
		# Block the side the police car tries to pass on, swinging a little.
		driver.want_lateral = clampf(-local.x * 0.8 + sin(_weave_t * 2.1) * 1.1, -3.4, 1.8)
	else:
		# The middle of the road is the fastest line.
		driver.want_lateral = -1.0


func _tell_turns(driver: RoadDriver) -> void:
	var heading: Vector3 = driver.vehicle.global_basis.z
	var street: StringName = driver.network.street_at(driver.vehicle.global_position, heading)
	if street != &"" and street != _street:
		var spot: RoadNetwork.Spot = driver.network.nearest_lane(driver.vehicle.global_position, heading)
		if spot == null or spot.lane.junction:
			return
		_street = street
		turned.emit(street, heading)

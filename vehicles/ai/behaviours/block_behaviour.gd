class_name BlockBehaviour
extends DriveBehaviour
## Drives to a point with the siren and parks across the street there (a roadblock). Done (&"arrived") once it
## stands across; the car stays with its lights on.

const TURN_IN_M: float = 27.0
const TURN_RADIUS_M: float = 4.6
const EXIT_M: float = 1.3
const SWING_DEG: float = 78.0
const ARC_STEPS: int = 6
const TURN_LIMIT_S: float = 9.0

var point: Vector3 = Vector3.ZERO
var street_heading: Vector3 = Vector3.BACK
## Seconds until it stands there at the latest (0 = as long as it takes): far units appear in time (partE: 40 s).
var deadline_s: float = 40.0
var in_place: bool = false
## Stands there from the start (a roadblock a mission prepared).
var ready: bool = false
var _turning: bool = false
var _time: float = 0.0
var _turn_s: float = 0.0
var _go: GoToBehaviour = null


func get_id() -> StringName:
	return &"block"


func begin(driver: RoadDriver) -> void:
	street_heading.y = 0.0
	street_heading = street_heading.normalized()
	_go = GoToBehaviour.new()
	_go.goal = point
	_go.siren = true
	_go.arrive_radius = 1.5
	_go.begin(driver)


func plan(driver: RoadDriver, delta: float) -> void:
	_time += delta
	var car: DrivableVehicle = driver.vehicle
	var d: float = car.global_position.distance_to(point)
	driver.hurry = true
	driver.obey_lights = false
	driver.ignore_limits = true
	if in_place:
		driver.stop_distance = 0.0
		return
	var cross: Vector3 = _across(car)
	if ready or (not car.simulated and (d < TURN_IN_M or (deadline_s > 0.0 and _time > deadline_s))):
		# Out of the player's sight (or set up beforehand): it simply stands there.
		var place: Transform3D = Transform3D(Basis.looking_at(cross, Vector3.UP, true), point)
		if car.simulated:
			car.global_transform = place
			car.linear_velocity = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO
		else:
			car.rail_to(place, 0.0, delta)
		_arrive(driver)
		return
	if not _turning:
		_go.plan(driver, delta)
		driver.stop_distance = maxf(driver.path_left() - 2.0, 0.0) if d < 40.0 else INF
		_go.done = false
		if d < TURN_IN_M:
			_turning = true
			driver.set_path_points(_swing(car), 7.0)
		return
	_turn_s += delta
	driver.tight_look_m = 2.4
	driver.stop_distance = maxf(driver.path_left() - 0.4, 0.0) if _turn_s < TURN_LIMIT_S else 0.0
	driver.speed_cap = 7.0 if driver.path_left() > 9.0 else 4.0
	if car.get_speed_mps() < 0.6 and (driver.path_left() < 1.6 or _turn_s > TURN_LIMIT_S):
		_arrive(driver)


## The swing: along the right side of the street, then a tight left turn that ends across it.
func _swing(car: DrivableVehicle) -> PackedVector3Array:
	var h: Vector3 = street_heading if street_heading.dot(car.global_basis.z) >= 0.0 else -street_heading
	var right: Vector3 = h.cross(Vector3.UP)
	var radius: float = maxf(TURN_RADIUS_M, car.spec.wheelbase() * 1.58)
	var arc: float = deg_to_rad(SWING_DEG)
	var last: Vector3 = h * cos(arc) - right * sin(arc)
	var start: Vector3 = point - h * radius * sin(arc) + right * radius * (1.0 - cos(arc)) - last * EXIT_M
	var out: PackedVector3Array = PackedVector3Array([car.global_position])
	var lead_in: Vector3 = start - h * 3.0
	if (lead_in - car.global_position).dot(h) > 3.0:
		out.append(car.global_position.lerp(lead_in, 0.5))
		out.append(lead_in)
	for i: int in ARC_STEPS + 1:
		var a: float = arc * float(i) / float(ARC_STEPS)
		out.append(start + h * radius * sin(a) - right * radius * (1.0 - cos(a)))
	out.append(out[out.size() - 1] + last * EXIT_M)
	return out


func _across(car: DrivableVehicle) -> Vector3:
	var h: Vector3 = street_heading if street_heading.dot(car.global_basis.z) >= 0.0 else -street_heading
	return -h.cross(Vector3.UP).normalized()


func _arrive(driver: RoadDriver) -> void:
	in_place = true
	driver.stop_distance = 0.0
	driver.vehicle.set_siren(true)
	driver.vehicle.set_siren_tone(DrivableVehicle.SirenTone.LIGHTS_ONLY)
	driver.behaviour_done.emit(get_id(), RESULT_ARRIVED)

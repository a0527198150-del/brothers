class_name BlockBehaviour
extends DriveBehaviour
## Drives to a point with the siren and parks across the street there (a roadblock). Done (&"arrived") once it
## stands across; the car stays with its lights on.

const TURN_IN_M: float = 13.0

var point: Vector3 = Vector3.ZERO
var street_heading: Vector3 = Vector3.BACK
## Seconds until it stands there at the latest (0 = as long as it takes): far units appear in time (partE: 40 s).
var deadline_s: float = 40.0
var in_place: bool = false
var _turning: bool = false
var _time: float = 0.0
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
	if not car.simulated and (d < TURN_IN_M or (deadline_s > 0.0 and _time > deadline_s)):
		# Out of the player's sight: it simply stands there.
		car.rail_to(Transform3D(Basis.looking_at(cross, Vector3.UP, true), point), 0.0, delta)
		_arrive(driver)
		return
	if not _turning:
		_go.plan(driver, delta)
		driver.stop_distance = maxf(driver.path_left() - 2.0, 0.0) if d < 40.0 else INF
		_go.done = false
		if d < TURN_IN_M:
			_turning = true
			var from: Vector3 = car.global_position
			var fwd: Vector3 = car.global_basis.z
			var curve: PackedVector3Array = PackedVector3Array()
			var end: Vector3 = point + cross * 0.8
			for i: int in 8:
				var t: float = float(i) / 7.0
				var a: Vector3 = from.lerp(from + fwd * d * 0.7, t)
				var b: Vector3 = (point - cross * 3.0).lerp(end, t)
				curve.append(a.lerp(b, t))
			driver.set_path_points(curve, 7.0)
		return
	driver.stop_distance = maxf(driver.path_left() - 0.4, 0.0)
	driver.speed_cap = 6.0
	if car.get_speed_mps() < 0.6 and (driver.path_left() < 1.6 or _time > deadline_s + 12.0):
		_arrive(driver)


func _across(car: DrivableVehicle) -> Vector3:
	var cross: Vector3 = street_heading.cross(Vector3.UP).normalized()
	return cross if cross.dot(car.global_basis.z) >= 0.0 else -cross


func _arrive(driver: RoadDriver) -> void:
	in_place = true
	driver.stop_distance = 0.0
	driver.vehicle.set_siren(true)
	driver.vehicle.set_siren_tone(DrivableVehicle.SirenTone.LIGHTS_ONLY)
	driver.behaviour_done.emit(get_id(), RESULT_ARRIVED)

class_name GoToBehaviour
extends DriveBehaviour
## Drives to a point over the streets (fast with the siren), stops there and is done (&"arrived"). When the point
## is off the streets the last stretch is driven straight at it.

const REROUTE_S: float = 3.0
const DIRECT_M: float = 45.0

var goal: Vector3 = Vector3.ZERO
var siren: bool = false
var arrive_radius: float = 6.0
## Drive the last metres off the street to the exact point (a yard, a parking place).
var exact: bool = false
## Places to stay away from (roadblocks).
var avoid: Array[Vector3] = []
var speed_kmh: float = 0.0
var _reroute_s: float = 0.0


func get_id() -> StringName:
	return &"go_to"


func begin(driver: RoadDriver) -> void:
	if siren:
		driver.vehicle.set_siren(true)
	_route(driver)


func plan(driver: RoadDriver, delta: float) -> void:
	driver.hurry = siren
	driver.obey_lights = not siren and driver.profile.obeys_lights
	driver.ignore_limits = siren
	driver.speed_cap = speed_kmh / 3.6 if speed_kmh > 0.0 else INF
	var car: Vector3 = driver.vehicle.global_position
	var d: float = Vector2(car.x - goal.x, car.z - goal.z).length()
	if d <= arrive_radius and driver.vehicle.get_speed_mps() < (9.0 if arrive_radius > 12.0 else 2.5):
		driver.stop_distance = 0.0
		finish(RESULT_ARRIVED)
		return
	driver.stop_distance = INF
	if d < arrive_radius * 0.8:
		driver.stop_distance = 0.0
		return
	var left: float = driver.path_left()
	driver.stop_distance = maxf(left - arrive_radius * 0.3, 0.0)
	_reroute_s -= delta
	if left < 2.5 or driver.path.size() < 2:
		if exact or d < DIRECT_M:
			driver.set_path_points(PackedVector3Array([car, car.lerp(goal, 0.5), goal]), 7.0)
			if not exact and driver.vehicle.get_speed_mps() < 1.0 and d < maxf(arrive_radius, 14.0):
				finish(RESULT_ARRIVED)
		elif _reroute_s <= 0.0:
			_route(driver)


func _route(driver: RoadDriver) -> void:
	_reroute_s = REROUTE_S
	var car: Vector3 = driver.vehicle.global_position
	var route: RoadNetwork.Route = null
	if driver.network != null:
		route = driver.network.find_route(car, driver.vehicle.global_basis.z, goal, avoid)
	if route == null or route.is_empty():
		driver.set_path_points(PackedVector3Array([car, car.lerp(goal, 0.5), goal]), 14.0)
	else:
		driver.set_route(route)


## Drives on from here (after traffic was blocked, a new goal...).
func set_goal(point: Vector3, driver: RoadDriver) -> void:
	goal = point
	done = false
	_route(driver)

class_name FollowBehaviour
extends DriveBehaviour
## Follows a vehicle (or a man) over exactly the way it took: the leader leaves crumbs, the follower drives them.
## tailing = keeps far behind and behaves like ordinary traffic. Loses the leader (&"lost") beyond lose_m.

const CRUMB_M: float = 3.0
const REROUTE_S: float = 3.0
const DETOUR_FACTOR: float = 2.2

var target: Node3D = null
var gap_m: float = 10.0
var tailing: bool = false
var siren: bool = false
## Beyond this the leader is lost (0 = never).
var lose_m: float = 0.0
## Extra speed over the leader when he falls behind (m/s).
var catch_up_mps: float = 7.0
var _last_crumb: Vector3 = Vector3.INF
var _reroute_s: float = 0.0
var _lost_s: float = 0.0


func get_id() -> StringName:
	return &"tail" if tailing else &"follow"


func begin(driver: RoadDriver) -> void:
	if siren:
		driver.vehicle.set_siren(true)
	_connect_path(driver)


func plan(driver: RoadDriver, delta: float) -> void:
	if not is_instance_valid(target):
		finish(RESULT_LOST)
		return
	driver.ignored = [target]
	driver.hurry = siren
	driver.obey_lights = tailing and driver.profile.obeys_lights
	driver.ignore_limits = true
	var at: Vector3 = target.global_position
	var direct: float = at.distance_to(driver.vehicle.global_position)
	if lose_m > 0.0 and direct > lose_m:
		finish(RESULT_LOST)
		return
	drop_crumb(driver, at)
	var along: float = driver.path_left()
	_reroute_s -= delta
	if _reroute_s <= 0.0 and (along > direct * DETOUR_FACTOR + 40.0 or along < 1.0 and direct > gap_m + 8.0):
		_connect_path(driver)
		along = driver.path_left()
	var target_length: float = (target as DrivableVehicle).spec.length * 0.5 if target is DrivableVehicle else 1.0
	var gap: float = along - driver.vehicle.spec.length * 0.5 - target_length
	var leader: float = maxf(target_speed(target), 0.0)
	var wanted_gap: float = gap_m + leader * (0.25 if tailing else 0.45)
	var error: float = gap - wanted_gap
	driver.speed_cap = maxf(leader + clampf(error * 0.45, -leader, catch_up_mps if error < 60.0 else catch_up_mps * 2.5), 0.0)
	if gap < 2.5 or (leader < 0.5 and gap < gap_m + 1.0):
		driver.stop_distance = 0.0
	else:
		driver.stop_distance = maxf(gap - (gap_m if leader < 1.0 else 2.0), 0.0) + leader * leader / 8.0


## Speed of any node along its own front (m/s).
static func target_speed(node: Node3D) -> float:
	if node is DrivableVehicle:
		return (node as DrivableVehicle).get_speed_mps()
	if node is CharacterBody3D:
		return (node as CharacterBody3D).velocity.length()
	return 0.0


## Adds the leader's place to the end of the path.
func drop_crumb(driver: RoadDriver, at: Vector3) -> void:
	if _last_crumb == Vector3.INF or at.distance_to(_last_crumb) > CRUMB_M:
		if _last_crumb != Vector3.INF and at.distance_to(_last_crumb) > 60.0:
			_connect_path(driver)
			return
		_last_crumb = at
		driver._append_point(at, 60.0)
		driver._rate_corners(driver.path.size() - 3)


## A new way over the streets to where the leader is now.
func _connect_path(driver: RoadDriver) -> void:
	_reroute_s = REROUTE_S
	if not is_instance_valid(target):
		return
	var car: Vector3 = driver.vehicle.global_position
	var at: Vector3 = target.global_position
	_last_crumb = at
	var ahead: bool = (at - car).normalized().dot(driver.vehicle.global_basis.z) > 0.75
	if driver.network == null or (car.distance_to(at) < 30.0 and ahead):
		driver.set_path_points(PackedVector3Array([car, at]), 60.0)
		return
	var route: RoadNetwork.Route = driver.network.find_route(car, driver.vehicle.global_basis.z, at)
	if route.is_empty():
		driver.set_path_points(PackedVector3Array([car, at]), 60.0)
	else:
		driver.set_route(route)
		driver._append_point(at, 60.0)

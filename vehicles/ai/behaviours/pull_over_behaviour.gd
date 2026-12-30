class_name PullOverBehaviour
extends DriveBehaviour
## The obedient driver (partA): sees the lights behind him, signals, pulls to the right curb, stops, hazard lights on,
## engine off, hands on the wheel. in_place turns true when he stands; release() lets him drive on.

const SIDE_M: float = 2.9
const DECEL: float = 2.6
## Air between him and the curb or the parked cars.
const CURB_GAP_M: float = 0.25

var in_place: bool = false
## Seconds before he notices the lights.
var notice_s: float = 0.7
var side_m: float = SIDE_M
var _released: bool = false


func get_id() -> StringName:
	return &"pull_over"


func plan(driver: RoadDriver, delta: float) -> void:
	var car: DrivableVehicle = driver.vehicle
	driver.hurry = false
	notice_s -= delta
	if not in_place and driver.path_left() < 45.0:
		driver.extend_path(60.0, driver.network.straight_on)
	if notice_s > 0.0:
		driver.speed_cap = maxf(car.get_speed_mps(), 5.0)
		return
	car.set_indicator(3 if in_place else 2)
	var spot: RoadNetwork.Spot = null
	if not in_place and driver.network != null:
		spot = driver.network.nearest_lane(car.global_position, car.global_basis.z)
		if not spot.lane.junction:
			side_m = clampf(spot.lane.side_room - car.spec.width * 0.5 - CURB_GAP_M, 0.0, SIDE_M)
	driver.want_lateral = side_m
	if in_place:
		driver.stop_distance = 0.0
		return
	# Not inside a junction.
	var clear: bool = spot == null or (not spot.lane.junction and spot.lane.length - spot.offset > 14.0 or spot.lane.light < 0)
	if clear and spot != null and spot.lane.junction:
		clear = false
	if not clear:
		driver.speed_cap = 7.0
		return
	var side_left: float = side_m - driver.actual_lateral()
	driver.speed_cap = 5.0 if side_left > 0.7 else 0.0
	driver.stop_distance = INF if side_left > 0.7 else 0.0
	if car.get_speed_mps() < 0.3 and side_left <= 0.7:
		in_place = true
		car.set_indicator(3)
		driver.behaviour_done.emit(get_id(), RESULT_ARRIVED)


## He may go: the lights go off and he drives on.
func release(driver: RoadDriver) -> void:
	if _released:
		return
	_released = true
	driver.vehicle.set_indicator(0)
	driver.patrol()

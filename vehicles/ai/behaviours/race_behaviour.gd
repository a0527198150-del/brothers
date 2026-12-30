class_name RaceBehaviour
extends DriveBehaviour
## A race driver on a RaceCourse: the racing line of the course, corners by his skill, passes others, and the
## "rubber band": a little faster behind the player and a little slower in front, so that it stays a race.

const LOOK_M: float = 150.0
const ROLL_OUT_M: float = 70.0
const ROLL_OUT_MPS: float = 9.0

var course: RaceCourse = null
var slot: int = 0
## Share of the speed the rubber band may add or take.
var rubber: float = 0.1
## 0.8 = a beginner, 1.0 = as good as the profile.
var pace: float = 1.0
var _next_point: int = 0
var _rolling: bool = false


func get_id() -> StringName:
	return &"race"


func begin(driver: RoadDriver) -> void:
	driver.clear_path()
	_next_point = course.nearest_line_point(driver.vehicle.global_position)
	driver._append_point(driver.vehicle.global_position, 90.0)


func plan(driver: RoadDriver, _delta: float) -> void:
	if not is_instance_valid(course) or course.is_finished(driver.vehicle):
		_roll_out(driver)
		return
	driver.hurry = true
	driver.obey_lights = false
	driver.ignore_limits = true
	if not course.running:
		driver.stop_distance = 0.0
		return
	driver.stop_distance = INF
	var line: PackedVector3Array = course.line
	var guard: int = 0
	while driver.path_left() < LOOK_M and guard < 40:
		guard += 1
		if _next_point >= line.size():
			if not course.is_loop():
				break
			_next_point = 0
		driver._append_point(line[_next_point], 90.0)
		_next_point += 1
	driver._rate_corners(maxi(driver.path.size() - guard - 2, 1))
	var gap: float = course.get_gap_to_player(driver.vehicle)
	var help: float = clampf(-gap / 90.0, -1.0, 1.0) * rubber
	driver.speed_cap = minf(driver.vehicle.tuning.max_speed_kmh, driver.profile.top_kmh) / 3.6 * (0.94 + help) * pace
	driver.corner_boost = (1.0 + help * 0.8) * lerpf(0.9, 1.0, pace)
	# His side of the road as on the grid, closer to the line the longer the race lasts.
	driver.want_lateral = (1.2 if slot % 2 == 0 else -1.5) * lerpf(1.0, 0.35, clampf(course.time_s / 12.0, 0.0, 1.0))


## Behind the finish: slowly on along the street, then he stands at the side.
func _roll_out(driver: RoadDriver) -> void:
	driver.speed_cap = ROLL_OUT_MPS
	driver.want_lateral = 1.0
	if not _rolling:
		_rolling = true
		var spot: RoadNetwork.Spot = driver.network.nearest_lane(driver.vehicle.global_position, driver.vehicle.global_basis.z) if driver.network != null else null
		if spot != null and spot.distance < driver.network.half_road:
			driver.clear_path()
			driver.append_lane(spot.lane, spot.offset)
			driver.extend_path(ROLL_OUT_M, func(lane: RoadNetwork.Lane) -> RoadNetwork.Lane:
				return driver.network.lanes[lane.next[0]] if not lane.next.is_empty() else null)
	driver.stop_distance = maxf(minf(driver.path_left(), ROLL_OUT_M) - 4.0, 0.0)
	if absf(driver.vehicle.get_speed_mps()) < 0.5:
		finish(RESULT_FINISHED)

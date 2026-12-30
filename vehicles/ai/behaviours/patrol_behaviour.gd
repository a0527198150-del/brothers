class_name PatrolBehaviour
extends DriveBehaviour
## Drives around the streets at ordinary speed, choosing a street at every junction, never into a dead end when there
## is another way, and back toward [member area] when it leaves it.

const AHEAD_M: float = 110.0

var area: Rect2 = Rect2()
## Slower or faster than the traffic.
var speed_factor: float = 1.0
var _last_street: StringName = &""


func get_id() -> StringName:
	return &"patrol"


func plan(driver: RoadDriver, _delta: float) -> void:
	driver.speed_cap = INF if is_equal_approx(speed_factor, 1.0) else driver.profile.top_kmh / 3.6 * speed_factor
	driver.want_lateral = 0.0
	if not driver.extend_path(AHEAD_M, _choose.bind(driver)) and driver.at_path_end(4.0):
		_turn_back(driver)


func _choose(lane: RoadNetwork.Lane, driver: RoadDriver) -> RoadNetwork.Lane:
	var best: RoadNetwork.Lane = null
	var best_score: float = -INF
	for id: int in lane.next:
		var option: RoadNetwork.Lane = driver.network.lanes[id]
		if option.closed or option.shortcut:
			continue
		var after: RoadNetwork.Lane = option
		if option.junction and not option.next.is_empty():
			after = driver.network.lanes[option.next[0]]
		var score: float = driver.rng.randf()
		if after.next.is_empty():
			score -= 10.0
		if after.gated:
			score -= 8.0
		if area.has_area():
			var end: Vector3 = after.points[after.points.size() - 1]
			if not area.has_point(Vector2(end.x, end.z)):
				score -= 5.0
		if score > best_score:
			best_score = score
			best = option
	return best


## The street ran out: turn round into the other lane.
func _turn_back(driver: RoadDriver) -> void:
	var back: RoadNetwork.Spot = driver.network.nearest_lane(driver.vehicle.global_position, -driver.vehicle.global_basis.z, true)
	if back == null:
		return
	driver.clear_path()
	driver.append_lane(back.lane, back.offset)

class_name EscortBehaviour
extends FollowBehaviour
## Rides with a vehicle and protects it: behind it (side 0), beside it (+1 left, -1 right), and between it and a
## threat that comes near - pushing the threat away when it must.

const THREAT_M: float = 38.0

var side: float = 0.0
var threats: Array[Node3D] = []
## The threat he is dealing with now (null = none).
var engaged: Node3D = null


func get_id() -> StringName:
	return &"escort"


func begin(driver: RoadDriver) -> void:
	gap_m = 8.0
	super.begin(driver)


func plan(driver: RoadDriver, delta: float) -> void:
	super.plan(driver, delta)
	if done or not is_instance_valid(target):
		return
	driver.obey_lights = false
	driver.direct_point = Vector3.INF
	engaged = null
	var best: float = THREAT_M
	for t: Node3D in threats:
		if is_instance_valid(t):
			var d: float = t.global_position.distance_to(target.global_position)
			if d < best:
				best = d
				engaged = t
	if engaged != null and driver.vehicle.simulated:
		driver.ignored = [target, engaged]
		driver.hurry = true
		var threat: DrivableVehicle = engaged as DrivableVehicle
		var speed: float = threat.get_speed_mps() if threat != null else 0.0
		var between: Vector3 = engaged.global_position.lerp(target.global_position, 0.35)
		if threat != null:
			between += threat.get_velocity() * 0.4
		driver.direct_point = between
		var gap: float = (between - driver.vehicle.global_position).dot(driver.vehicle.global_basis.z)
		driver.direct_speed = maxf(speed + clampf(gap * 0.7, -6.0, 9.0), 0.0)
		return
	if side != 0.0 and target is DrivableVehicle and driver.path_left() < 30.0:
		driver.want_lateral = -3.3 * side
		var local: Vector3 = target.global_transform.affine_inverse() * driver.vehicle.global_position
		driver.stop_distance = INF
		driver.speed_cap = maxf(target_speed(target) + clampf((-1.0 - local.z) * 0.6, -4.0, 6.0), 0.0)

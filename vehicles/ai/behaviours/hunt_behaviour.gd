class_name HuntBehaviour
extends FollowBehaviour
## A police car that chases a vehicle: over its trail with the siren, and close up it does its job:
##   &"follow"    stays on the tail and reports
##   &"pit"       pushes the rear corner sideways (only up to 110 km/h and with little speed difference, partE §6.4)
##   &"ram"       bumps it from behind
##   &"box_front" gets in front and brakes; &"box_side" closes the side: two or more cars box it in.

const CLOSE_M: float = 24.0
const PIT_MAX_KMH: float = 105.0
const PIT_MAX_DIFF: float = 7.5

var style: StringName = &"follow"
## Side he works on (+1 = the target's left).
var side: float = 1.0
var _phase_s: float = 0.0
var _rest_s: float = 0.0


func get_id() -> StringName:
	return &"hunt"


func begin(driver: RoadDriver) -> void:
	siren = true
	gap_m = 7.0
	catch_up_mps = 11.0
	super.begin(driver)


func plan(driver: RoadDriver, delta: float) -> void:
	super.plan(driver, delta)
	if done or not is_instance_valid(target):
		return
	driver.direct_point = Vector3.INF
	_rest_s = maxf(_rest_s - delta, 0.0)
	var prey: DrivableVehicle = target as DrivableVehicle
	if prey == null or style == &"follow" or not driver.vehicle.simulated:
		return
	var car: DrivableVehicle = driver.vehicle
	var local: Vector3 = prey.global_transform.affine_inverse() * car.global_position
	var far: float = Vector2(local.x, local.z).length()
	if far > CLOSE_M or _rest_s > 0.0:
		_phase_s = 0.0
		return
	var v: float = maxf(prey.get_speed_mps(), 0.0)
	var reach: float = (prey.spec.length + car.spec.length) * 0.5
	var width: float = (prey.spec.width + car.spec.width) * 0.5
	match style:
		&"pit":
			if v * 3.6 > PIT_MAX_KMH or v < 4.0:
				return
			side = 1.0 if local.x >= 0.0 else -1.0
			var ready: Vector3 = Vector3((width + 0.55) * side, 0.0, -reach * 0.62)
			if absf(local.x - ready.x) < 0.75 and local.z > ready.z - 1.6 and local.z < ready.z + 2.2 and absf(car.get_speed_mps() - v) < PIT_MAX_DIFF:
				_phase_s += delta
			if _phase_s > 0.25:
				# Steer into the rear corner.
				driver.direct_point = prey.global_transform * Vector3(-0.8 * side, 0.0, reach * 0.35) + prey.get_velocity() * 0.35
				driver.direct_speed = v + 2.5
				_phase_s += delta
				if _phase_s > 2.2:
					_phase_s = 0.0
					_rest_s = 2.5
			else:
				driver.direct_point = prey.global_transform * (ready + Vector3(0.0, 0.0, 6.0)) + prey.get_velocity() * 0.3
				driver.direct_speed = v + clampf((ready.z - local.z) * 0.9, -6.0, 9.0)
		&"ram":
			driver.direct_point = prey.global_transform * Vector3(0.0, 0.0, 2.0) + prey.get_velocity() * 0.25
			driver.direct_speed = v + 5.0
			_phase_s += delta
			if _phase_s > 4.0:
				_phase_s = 0.0
				_rest_s = 2.0
		&"box_front":
			var in_front: bool = local.z > reach * 0.9
			if in_front:
				driver.direct_point = prey.global_transform * Vector3(0.0, 0.0, local.z + 14.0)
				driver.direct_speed = maxf(v - 3.2, 0.0) if local.z < reach + 7.0 else v
			else:
				var lane_x: float = (width + 0.9) * (1.0 if local.x >= 0.0 else -1.0)
				driver.direct_point = prey.global_transform * Vector3(lane_x, 0.0, local.z + 14.0)
				driver.direct_speed = v + 8.0
		&"box_side":
			side = 1.0 if local.x >= 0.0 else -1.0
			driver.direct_point = prey.global_transform * Vector3((width + 0.35) * side, 0.0, local.z + 13.0)
			driver.direct_speed = v + clampf(-local.z * 0.8, -5.0, 7.0)

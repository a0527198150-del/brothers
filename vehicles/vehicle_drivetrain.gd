class_name VehicleDrivetrain
extends RefCounted
## Engine, automatic gearbox and drive force of one car (pure logic, no nodes; unit-tested).
## Gear: -1 = reverse, 1..n = forward gears. The rpm also drives the engine sound.

signal gear_changed(gear: int)

const KMH_PER_MPS: float = 3.6
const SECONDS_PER_MINUTE: float = 60.0

var tuning: VehicleTuning = null
var gear: int = 1
var rpm: float = 0.0
## Seconds left in the current gear shift (drive force is cut while > 0).
var shift_timer: float = 0.0
## True while the engine is pulling (throttle pressed), used for the on/off-load sound.
var on_load: bool = false


func _init(p_tuning: VehicleTuning) -> void:
	tuning = p_tuning
	rpm = tuning.idle_rpm


## Engine torque in N·m at [param at_rpm] (linear interpolation of the tuning curve).
func torque_at(at_rpm: float) -> float:
	var xs: PackedFloat32Array = tuning.torque_curve_rpm
	var ys: PackedFloat32Array = tuning.torque_curve_nm
	if xs.is_empty():
		return 0.0
	if at_rpm <= xs[0]:
		return ys[0]
	for i: int in range(1, xs.size()):
		if at_rpm <= xs[i]:
			var t: float = (at_rpm - xs[i - 1]) / maxf(xs[i] - xs[i - 1], 1.0)
			return lerpf(ys[i - 1], ys[i], t)
	return ys[ys.size() - 1]


## Ratio of the current gear (reverse included), without the final drive.
func get_gear_ratio() -> float:
	if gear < 0:
		return tuning.reverse_ratio
	var index: int = clampi(gear - 1, 0, tuning.gear_ratios.size() - 1)
	return tuning.gear_ratios[index]


## Engine rpm that the wheels impose at [param wheel_speed_mps] in the current gear.
func wheel_rpm_to_engine(wheel_speed_mps: float) -> float:
	var wheel_rps: float = absf(wheel_speed_mps) / (TAU * tuning.wheel_radius_m)
	return wheel_rps * SECONDS_PER_MINUTE * get_gear_ratio() * tuning.final_drive


## Selects reverse (true) or first gear (false).
func set_reverse(reverse: bool) -> void:
	var new_gear: int = -1 if reverse else 1
	if new_gear != gear:
		gear = new_gear
		shift_timer = 0.0
		gear_changed.emit(gear)


## Advances rpm and the automatic gearbox. [param wheel_speed_mps] = driven-wheel surface speed,
## [param throttle] 0..1, [param grounded] = driven wheels touch the ground.
func update(delta: float, wheel_speed_mps: float, throttle: float, grounded: bool) -> void:
	on_load = throttle > 0.05
	shift_timer = maxf(0.0, shift_timer - delta)
	var from_wheels: float = wheel_rpm_to_engine(wheel_speed_mps)
	var target: float = from_wheels
	if gear == 1 or gear == -1:
		# Torque converter: the engine may run above the wheel speed at low speed.
		target = maxf(target, lerpf(tuning.idle_rpm, tuning.stall_rpm, throttle))
	if not grounded:
		target = maxf(target, rpm + tuning.free_rev_rpm_per_s * throttle * delta)
	target = clampf(target, tuning.idle_rpm, tuning.redline_rpm)
	rpm = lerpf(rpm, target, 1.0 - exp(-tuning.rpm_response * delta))
	if gear > 0 and shift_timer <= 0.0 and grounded:
		var top: int = tuning.gear_ratios.size()
		if from_wheels > tuning.upshift_rpm and gear < top:
			_shift(gear + 1)
		elif from_wheels < tuning.downshift_rpm and gear > 1:
			var lower_rpm: float = from_wheels * tuning.gear_ratios[gear - 2] / get_gear_ratio()
			if lower_rpm < tuning.upshift_rpm * 0.9:
				_shift(gear - 1)


## Total drive force at the driven wheels in newtons for [param throttle] 0..1 (sign: + forward,
## - in reverse). The speed governor is applied by the caller.
func get_drive_force(throttle: float) -> float:
	var force: float = torque_at(rpm) * get_gear_ratio() * tuning.final_drive * tuning.drivetrain_efficiency
	force = force / tuning.wheel_radius_m * clampf(throttle, 0.0, 1.0)
	if shift_timer > 0.0:
		force *= tuning.shift_torque_factor
	return -force if gear < 0 else force


## Max steering angle (radians) at [param speed_kmh] (speed-sensitive steering).
static func max_steer_for_speed(p_tuning: VehicleTuning, speed_kmh: float) -> float:
	var t: float = clampf(absf(speed_kmh) / p_tuning.steer_falloff_kmh, 0.0, 1.0)
	return lerpf(p_tuning.max_steer_low_speed_rad, p_tuning.max_steer_high_speed_rad, sqrt(t))


## Speed-governor factor 0..1 for the drive force at [param speed_kmh].
static func governor_factor(p_tuning: VehicleTuning, speed_kmh: float, reverse: bool) -> float:
	var limit: float = p_tuning.max_reverse_kmh if reverse else p_tuning.max_speed_kmh
	var band: float = maxf(p_tuning.governor_band_kmh, 0.1)
	return clampf((limit - absf(speed_kmh)) / band, 0.0, 1.0)


func _shift(new_gear: int) -> void:
	gear = new_gear
	shift_timer = tuning.shift_time_s
	gear_changed.emit(gear)

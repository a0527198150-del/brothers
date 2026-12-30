class_name VehicleTuning
extends Resource
## Driving numbers of one car (defaults = the black-and-white police sedan). All values are [proposal]
## (partE §6.1) and meant to be tuned in playtests. Distances in metres, forces in newtons.

@export_group("Body")
@export var mass_kg: float = 1750.0
## Centre of mass in body space (origin = ground under the middle of the car). Low = stable.
@export var center_of_mass: Vector3 = Vector3(0.0, 0.45, -0.05)

@export_group("Engine and gearbox")
@export var idle_rpm: float = 800.0
@export var redline_rpm: float = 6000.0
## Torque-converter stall: engine rpm in 1st gear at full throttle from a standstill.
@export var stall_rpm: float = 2600.0
@export var torque_curve_rpm: PackedFloat32Array = PackedFloat32Array([800.0, 2000.0, 3500.0, 4800.0, 6000.0])
@export var torque_curve_nm: PackedFloat32Array = PackedFloat32Array([300.0, 375.0, 400.0, 385.0, 320.0])
@export var gear_ratios: PackedFloat32Array = PackedFloat32Array([3.1, 2.0, 1.45, 1.1])
@export var reverse_ratio: float = 3.0
@export var final_drive: float = 3.55
@export var drivetrain_efficiency: float = 0.85
@export var upshift_rpm: float = 5400.0
@export var downshift_rpm: float = 2300.0
@export var shift_time_s: float = 0.28
## Share of the drive force kept while a shift is in progress.
@export var shift_torque_factor: float = 0.25
## How fast the engine rpm follows its target (1/s).
@export var rpm_response: float = 9.0
## Engine rpm rise per second when the driven wheels are in the air or slipping without load.
@export var free_rev_rpm_per_s: float = 9000.0

@export_group("Speed")
@export var max_speed_kmh: float = 170.0
## The governor starts cutting the drive force this many km/h below max_speed_kmh.
@export var governor_band_kmh: float = 8.0
@export var max_reverse_kmh: float = 35.0
## Air drag F = drag_coefficient * v^2.
@export var drag_coefficient: float = 0.42
## Rolling resistance F = rolling_resistance * v.
@export var rolling_resistance: float = 14.0
## Downforce F = downforce_coefficient * v^2 (only with wheels on the ground).
@export var downforce_coefficient: float = 1.3

@export_group("Brakes")
@export var brake_force_n: float = 15000.0
@export var brake_front_share: float = 0.62
@export var handbrake_force_n: float = 9000.0
## Rear grip multiplier while the handbrake is held (lets the rear slide out).
@export var handbrake_rear_grip: float = 0.45
## Light brake that holds the car when no pedal is pressed and it is almost stopped.
@export var hold_brake_force_n: float = 3000.0
## Below this speed (km/h) the brake pedal selects reverse.
@export var reverse_select_kmh: float = 2.0

@export_group("Steering")
@export var max_steer_low_speed_rad: float = 0.6
@export var max_steer_high_speed_rad: float = 0.1
## Speed (km/h) where the steering lock reaches max_steer_high_speed_rad.
@export var steer_falloff_kmh: float = 140.0
@export var steer_speed_rad_s: float = 2.2
@export var steer_return_rad_s: float = 3.5

@export_group("Wheels and suspension")
@export var wheel_radius_m: float = 0.36
@export var suspension_rest_m: float = 0.2
@export var suspension_travel_m: float = 0.22
@export var suspension_stiffness: float = 42.0
@export var damping_compression: float = 0.45
@export var damping_relaxation: float = 0.65
@export var max_suspension_force_n: float = 16000.0
@export var front_grip: float = 2.5
@export var rear_grip: float = 2.35
## Grip multiplier on a fully wet road (partE §6.1: rain = 80 %).
@export var wet_grip_factor: float = 0.8
## How much the body leans in corners (VehicleWheel3D.wheel_roll_influence).
@export var roll_influence: float = 0.14

@export_group("Stability")
## Anti-roll torque per kg for the body tilt (sin of the roll angle).
@export var anti_roll_angle_nm_per_kg: float = 6.0
## Anti-roll torque per kg for the roll rate (rad/s).
@export var anti_roll_rate_nm_per_kg: float = 1.2
## Yaw damping per kg while sliding hard (light stability help; 0 = off).
@export var stability_yaw_nm_per_kg: float = 0.35

@export_group("Layout")
## Which axle drives: 0 = rear, 1 = front, 2 = all.
@export_enum("Rear", "Front", "All") var driven: int = 0
## Without ABS the wheels lock under hard braking and the car slides straight on (old cars).
@export var has_abs: bool = true
## Two-wheelers: how far they lean into a corner (degrees; 0 = does not lean).
@export var lean_max_deg: float = 0.0
## Two-wheelers stand on four narrow physics wheels this far from the middle (m; 0 = the real track).
@export var physics_track_m: float = 0.0
## Brakes fade when they are used for long (heavy trucks): share of the force that can be lost.
@export var brake_fade: float = 0.0
## Grip left on dirt, gravel and grass is multiplied by this (off-roaders > 1).
@export var offroad_factor: float = 1.0

@export_group("Feel")
@export var camera_fov_still_deg: float = 70.0
@export var camera_fov_fast_deg: float = 85.0
@export var camera_fov_full_kmh: float = 150.0
@export var camera_shake_from_kmh: float = 100.0

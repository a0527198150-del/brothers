class_name LifeTuning
extends Resource
## Every number of street life (traffic, criminal cars, pedestrians, kids). All values are [proposal]
## defaults from CLAUDE.md §7.2 / §7.3 / §9 and partA / partE; the caps themselves come from Constants.

# --- traffic ---------------------------------------------------------------------------------------
@export var car_max_speed_mps: float = 11.0
@export var car_accel_mps2: float = 2.4
@export var car_brake_mps2: float = 5.5
## Bumper-to-bumper target gap is this minus nothing: distance between car centres when stopped.
@export var car_min_gap_m: float = 7.5
## Car centre stops this far before the stop line (half a car + 1 m).
@export var stop_margin_m: float = 3.3
@export var yellow_commit_m: float = 9.0
## A car about to enter a yielding lane waits while a car on a lane it yields to is this close to the
## conflict and moving.
@export var yield_window_m: float = 28.0
@export var yield_check_m: float = 12.0
## Obstacles (player car, pedestrians on the road) inside this cone in front of a car make it brake.
@export var obstacle_look_ahead_m: float = 30.0
@export var obstacle_half_width_m: float = 2.0
@export var obstacle_gap_m: float = 5.5
@export var pedestrian_gap_m: float = 4.0
## Real vehicles (roadblocks, stopped cars): the gap kept behind them, how far to the left a driver may go to pass one
## that stands at the side, how fast he creeps past, and after how long somebody stuck out of sight is gone.
@export var real_gap_m: float = 3.2
@export var pass_left_m: float = 1.35
@export var pass_clearance_m: float = 0.35
@export var pass_speed_mps: float = 4.5
@export var stuck_gone_s: float = 14.0
## Siren: cars this close to a police car with the siren on pull over to the right and stop.
@export var siren_react_range_m: float = 80.0
@export var siren_release_margin_m: float = 15.0
## The hi-lo carries farther, the yelp clears the road faster (partD sirens).
@export var siren_hilo_range_factor: float = 1.2
@export var siren_yelp_factor: float = 1.3
## Drivers need this long to notice; one in ten notices only when it is this close (or the air horn sounds).
@export var siren_notice_s: float = 0.6
@export var siren_unaware_chance: float = 0.1
@export var siren_unaware_range_m: float = 12.0
@export var pull_over_offset_m: float = 1.7
@export var pull_over_rate_mps: float = 1.2
## Honk after being blocked this long by the player car (not with the siren on).
@export var honk_after_blocked_s: float = 1.5
@export var honk_length_s: float = 0.45
@export var honk_cooldown_s: float = 8.0
@export var honk_block_distance_m: float = 9.0
## Spawn / despawn ring around the player (CLAUDE.md §7.2: 400 m).
@export var spawn_min_distance_m: float = 60.0
@export var spawn_interval_s: float = 0.4
@export var spawn_clear_m: float = 14.0
## Cars nearer than this get a kinematic collision body (CLAUDE.md §7.2: 60 m).
@export var physics_radius_m: float = 60.0
@export var camera_feed_interval_s: float = 0.2
## Ordinary cars that still drive late at night, seconds at a bus stop, bus line per district.
@export var night_civil_cars: int = 3
@export var bus_stop_s: float = 15.0
@export var bus_lines: Array[int] = [1, 2, 3, 4, 5, 6, 7]
## Outside the rush hour cars farther than this leave the streets.
@export var thin_out_distance_m: float = 140.0

# --- criminal cars ---------------------------------------------------------------------------------
@export var criminal_refresh_s: float = 2.0
@export var criminal_gap_factor: float = 0.6
@export var criminal_wanted_plate_chance: float = 0.35
## Speeding = faster than the lane limit times this.
@export var speeding_factor: float = 1.15
@export var crime_witness_range_m: float = 70.0
@export var crime_report_cooldown_s: float = 10.0
@export var criminal_paints: Array[Color] = [
	Color(0.05, 0.05, 0.06), Color(0.09, 0.09, 0.1), Color(0.16, 0.05, 0.06), Color(0.06, 0.08, 0.12)]

# --- pedestrians -----------------------------------------------------------------------------------
@export var walk_speed_min_mps: float = 1.15
@export var walk_speed_max_mps: float = 1.55
@export var cross_chance: float = 0.5
@export var curb_wait_margin_m: float = 0.5
@export var sidewalk_height_m: float = 0.15
## AI LOD (CLAUDE.md §9): near = think every 0.1 s, mid = every 0.5 s, beyond = abstract (no model).
@export var ai_near_m: float = 40.0
@export var ai_mid_m: float = 120.0
@export var ai_near_interval_s: float = 0.1
@export var ai_mid_interval_s: float = 0.5
@export var mid_anim_interval_s: float = 0.1
@export var step_aside_s: float = 2.5
@export var step_aside_siren_range_m: float = 25.0
@export var shout_range_m: float = 20.0
## Every n-th man walks with a boy by day.
@export var boy_companion_every: int = 4
@export var boy_side_offset_m: float = 0.75
@export var walk_home_s: float = 6.0

# --- kids ------------------------------------------------------------------------------------------
## Boys play at the court from this hour until Constants.KIDS_CURFEW_HOUR (19:30).
@export var court_open_hour: float = 8.0
@export var court_boy_count: int = 5
@export var court_walk_home_max_s: float = 25.0
@export var boy_jog_speed_mps: float = 2.6
@export var boy_walk_speed_mps: float = 1.3
@export var lookout_alert_range_m: float = 35.0
@export var lookout_run_speed_mps: float = 5.0
@export var lookout_run_distance_m: float = 40.0
@export var lookout_return_s: float = 60.0
@export var lookout_check_s: float = 0.25

## A new instance with the default values (no shared static instance: it would outlive the scripts).
static func get_default() -> LifeTuning:
	return LifeTuning.new()

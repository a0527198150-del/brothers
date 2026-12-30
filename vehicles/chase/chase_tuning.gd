class_name ChaseTuning
extends Resource
## Every number of car chases and traffic stops (partA, partE §6.4). data/vehicles/chase_tuning.tres.

@export_group("Sight")
@export var see_range_m: float = 250.0
@export var see_range_night_m: float = 170.0
@export var unit_see_range_m: float = 120.0
## Lost: unseen this long and farther than this.
@export var lose_after_s: float = 20.0
@export var lose_distance_m: float = 250.0
@export var search_radius_m: float = 300.0
@export var search_time_s: float = 75.0

@export_group("Calls")
@export var call_gap_s: float = 6.0

@export_group("PIT and ramming")
@export var pit_max_kmh: float = 110.0
@export var pit_max_difference_kmh: float = 25.0
@export var pit_spin_s: float = 1.3
@export var pit_score: int = 100
@export var pit_stress: float = 0.45
@export var block_crash_min_mps: float = 3.5

@export_group("Fair play")
## How much of his best speed the fugitive uses by difficulty (easy, normal, hard), and how much he lets up when he is far
## ahead of the player (a chase one cannot see is no chase).
@export var pace_by_difficulty: PackedFloat32Array = PackedFloat32Array([0.68, 0.82, 0.96])
@export var let_up_by_difficulty: PackedFloat32Array = PackedFloat32Array([0.36, 0.26, 0.1])
@export var let_up_from_m: float = 45.0
@export var let_up_full_m: float = 130.0

@export_group("Units")
@export var heat_step_s: float = 30.0
@export var heat_max: int = 5
## Rank -> how many police cars may join (first number whose rank he has, from the end).
@export var unit_ranks: PackedInt32Array = PackedInt32Array([1, 4, 9, 16])
@export var unit_counts: PackedInt32Array = PackedInt32Array([0, 1, 2, 3])
@export var backup_after_s: float = 25.0
@export var backup_gap_s: float = 40.0
@export var unit_spawn_min_m: float = 130.0
@export var unit_spawn_max_m: float = 260.0
@export var block_deadline_s: float = 40.0
@export var two_car_block_rank: int = 4
@export var spikes_rank: int = 6

@export_group("The people in the car")
@export var surrender_base: float = 0.45
@export var armed_chance: float = 0.1
@export var stop_bail_chance: float = 0.15

@export_group("Traffic stop")
@export var stop_reach_m: float = 25.0
@export var stop_lock_s: float = 1.6
@export var stop_leave_m: float = 80.0
@export var violation_chance: float = 0.35
@export var plate_reach_m: float = 25.0
@export var plate_time_s: float = 1.0
@export var plate_auto_s: float = 2.0
@export var plate_radio_s: float = 3.0
@export var plate_radio_fast_s: float = 2.0
@export var ticket_trust_right: float = 0.5
@export var ticket_trust_wrong: float = -1.0
@export var arrest_trust_wrong: float = -2.0

const PATH: String = "res://data/vehicles/chase_tuning.tres"


static func get_default() -> ChaseTuning:
	return load(PATH) as ChaseTuning if ResourceLoader.exists(PATH) else ChaseTuning.new()

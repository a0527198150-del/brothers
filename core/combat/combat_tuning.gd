class_name CombatTuning
extends Resource
## Numbers of shooting, injuries, morale and stealth (docs/plan/partE-systems.md §1-§2). One shared
## instance: CombatTuning.get_default() (res://data/combat/combat_tuning.tres).

const PATH: String = "res://data/combat/combat_tuning.tres"

@export_group("Weapon sway (degrees, partE 1.2)")
@export var sway_stand_deg: float = 0.6
@export var sway_crouch_deg: float = 0.3
@export var sway_move_deg: float = 1.5
@export var sway_after_run_deg: float = 2.5
@export var after_run_s: float = 3.0
@export var sway_speed_hz: float = 0.35
@export var hold_breath_s: float = 4.0
@export var hold_breath_factor: float = 0.08
@export var breath_debt_s: float = 1.0
@export var breath_debt_factor: float = 1.8
@export var suppressed_sway_factor: float = 1.5
@export_group("Spread")
## Every quick shot after the first widens the spread by this share.
@export var spread_per_shot: float = 0.15
@export var spread_reset_s: float = 0.45
@export var spread_max_factor: float = 3.0
@export var spread_move_deg: float = 1.4
@export var spread_hip_deg: float = 2.2
@export var blind_fire_factor: float = 4.0
@export var blind_fire_base_deg: float = 1.6
@export_group("Hit zones (partE 2.1)")
@export var damage_arm: float = 35.0
@export var damage_leg: float = 40.0
@export var damage_body_vest: float = 20.0
@export var damage_body: float = 55.0
## Share of the body height below which a hit is a leg hit.
@export var leg_height_ratio: float = 0.47
## Sideways distance from the body axis beyond which a chest-height hit is an arm hit (m).
@export var arm_offset_m: float = 0.17
@export var vest_stagger_s: float = 1.5
@export var body_down_s: float = 3.0
@export var leg_kneel_s: float = 2.0
@export var leg_speed_factor: float = 0.35
@export_group("Severe injury (partE 2.3)")
@export var severe_chance: float = 0.08
@export var severe_time_s: float = 90.0
@export var severe_time_with_aid_s: float = 180.0
@export var partner_calls_ambulance_after_s: float = 6.0
@export var partner_first_aid_after_s: float = 5.0
@export var ambulance_min_s: float = 40.0
@export var ambulance_max_s: float = 75.0
@export_group("Danger (scoring)")
## A shot is justified this long after a suspect fired at the police.
@export var danger_after_shot_s: float = 10.0
@export var danger_radius_m: float = 60.0
@export var unjustified_group_s: float = 3.0
@export var combat_over_s: float = 8.0
@export var kids_clear_radius_m: float = 80.0
@export_group("Suppression (partE 1.5)")
@export var near_miss_m: float = 1.5
@export var suppression_duck: float = 50.0
@export var suppression_pinned: float = 80.0
@export var pinned_s: float = 3.0
@export var suppression_decay_per_s: float = 14.0
@export var player_suppression_per_shot: float = 30.0
@export var player_suppression_decay_per_s: float = 22.0
@export_group("Morale (partE 1.6)")
@export var morale_per_extra_officer: int = -8
@export var morale_officer_radius_m: float = 30.0
@export var morale_self_hurt: int = -30
@export var morale_friend_down: int = -12
@export var morale_dog: int = -25
@export var morale_shouts: Array[int] = [-15, -10, -5]
@export var morale_partner_shout: int = -5
@export var morale_no_ammo: int = -20
@export var morale_grenade: int = -15
@export var morale_boss_lost: int = -30
@export var morale_helicopter: int = -15
@export var morale_friends_arrive: int = 10
@export var morale_boss_near: int = 15
@export var morale_breach: int = -10
@export var morale_surrender: int = 25
@export var morale_flee: int = 40
@export_group("Enemy fire")
@export var enemy_aim_delay_s: float = 0.7
@export var enemy_burst_pause_s: float = 1.6
@export var enemy_peek_s: float = 2.0
@export var enemy_hide_min_s: float = 1.0
@export var enemy_hide_max_s: float = 2.4
@export var enemy_cover_search_m: float = 12.0
@export var enemy_flank_every_s: float = 9.0
@export var enemy_smoke_chance: float = 0.35
@export var hit_chance_near_m: float = 6.0
@export var hit_chance_far_m: float = 30.0
@export var hit_chance_moving: float = 0.65
@export var hit_chance_running: float = 0.45
@export var hit_chance_crouched: float = 0.8
@export var hit_chance_suppressed: float = 0.5
@export var hit_chance_smoke: float = 0.12
@export_group("Stealth (partE 1.9)")
@export var noise_crouch_m: float = 0.0
@export var noise_walk_m: float = 5.0
@export var noise_run_m: float = 15.0
@export var noise_loud_surface_factor: float = 2.0
@export var view_cone_deg: float = 90.0
@export var view_dark_m: float = 8.0
@export var view_light_m: float = 25.0
@export var view_flashlight_m: float = 40.0
@export var suspicion_fill_s: float = 2.4
@export var suspicion_edge_factor: float = 0.45
@export var suspicion_decay_s: float = 7.0
@export var silent_range_m: float = 1.5
@export var silent_hold_s: float = 1.5
@export var silent_behind_dot: float = 0.15
@export_group("Player help (partE 2.4)")
@export var rescues_per_mission: int = 2
@export var partner_comes_within_m: float = 60.0
@export var hospital_hours: float = 4.0
@export var medkit_heal: float = 50.0

static var _default: CombatTuning = null


## The shared numbers.
static func get_default() -> CombatTuning:
	if _default == null:
		_default = load(PATH) as CombatTuning
		if _default == null:
			_default = CombatTuning.new()
	return _default

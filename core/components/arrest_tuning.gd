class_name ArrestTuning
extends Resource
## Arrest numbers (docs/plan/partE-systems.md §3.1–3.4 and CLAUDE.md §7.7; proposals for balancing).
## One shared default instance: ArrestTuning.get_default(). A mission may pass its own copy.

## Shout "Police! Don't move!" reaches suspects up to this distance (partE §3.1).
@export var shout_radius_m: float = 20.0
## Minimum time between two shouts.
@export var shout_cooldown_s: float = 1.0
## Tackle reaches a suspect up to this distance (partE §3.4).
@export var tackle_range_m: float = 2.5
## The suspect must be inside this cone in front of the officer (full angle, degrees).
@export var tackle_cone_deg: float = 80.0
## Success chance by distance (partE §3.4): up to tackle_near_m / tackle_mid_m / tackle_range_m.
@export var tackle_near_m: float = 1.5
@export var tackle_chance_near: float = 0.95
@export var tackle_mid_m: float = 2.0
@export var tackle_chance_mid: float = 0.75
@export var tackle_chance_far: float = 0.5
## A tackled suspect stays down this long (partE §3.4).
@export var tackle_down_s: float = 4.0
## A missed tackle puts the officer on the ground this long (partE §3.4).
@export var tackle_fail_recover_s: float = 1.5
## Lunge time of a tackle, and the time the officer stays down after a good tackle.
@export var tackle_lunge_s: float = 0.35
@export var tackle_success_recover_s: float = 0.8
## Hold F this long to cuff (CLAUDE.md §7.7: 1.5 s; one second right after a tackle).
@export var cuff_hold_s: float = Constants.HOLD_CUFF_S
@export var cuff_hold_after_tackle_s: float = 1.0
## The officer must be this close to cuff.
@export var cuff_range_m: float = 1.6
## A surrendered suspect who was not told to kneel may run when the officer comes this close (partE §3.3).
@export var flee_on_approach_chance: float = 0.15
@export var flee_on_approach_m: float = 4.0
## Kids: never tackled or cuffed. A running kid stops when the officer is this close (CLAUDE.md §7.7 item 7).
@export var kid_stop_distance_m: float = 3.0
## A shout near a kid only makes him step back this far.
@export var kid_step_back_m: float = 1.5

static var _default: ArrestTuning = null


## The shared default tuning (created on first use).
static func get_default() -> ArrestTuning:
	if _default == null:
		_default = ArrestTuning.new()
	return _default


## Tackle success chance for a suspect at [param distance_m]; 0.0 when out of range.
func get_tackle_chance(distance_m: float) -> float:
	if distance_m < 0.0 or distance_m > tackle_range_m:
		return 0.0
	if distance_m <= tackle_near_m:
		return tackle_chance_near
	if distance_m <= tackle_mid_m:
		return tackle_chance_mid
	return tackle_chance_far

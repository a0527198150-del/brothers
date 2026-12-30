class_name DispatchCallType
extends Resource
## One kind of dispatch call (CLAUDE.md §7.6, partD dispatch calls, partE §8.2): what Shalom announces, how
## many suspects, how often it comes by time of day and by the district's crime tier, and its fixed reward.
## Every number is data (res://data/dispatch/<id>.tres); the director never hard-codes one.

## Time-of-day periods used by [member time_weights] (partA day cycle).
const PERIOD_DAY: int = 0
const PERIOD_DUSK: int = 1
const PERIOD_NIGHT: int = 2
const PERIOD_DAWN: int = 3

## Stable id (also the file name).
@export var id: StringName = &""
## Short name on the call card (e.g. "Shoplifting").
@export var name_key: String = ""
## Shalom's fixed announcement on the radio (voiced; no placeholders).
@export var announce_key: String = ""
## What the camera "sees" when the call comes from a security camera (CAM_WHAT_* style key).
@export var camera_what_key: String = ""
## One line about the call on the card (what was reported), may be empty.
@export var detail_key: String = ""
## XP range of the whole call, arrests included (partD: 50-250).
@export var xp_min: int = 0
@export var xp_max: int = 0
## Fixed station money range (partD: $100-$400, never multiplied).
@export var money_min: int = 0
@export var money_max: int = 0
## Number of suspects (0 = a call without suspects, solved on arrival).
@export var suspects_min: int = 1
@export var suspects_max: int = 1
## Suspect type for the crime meter and the look (&"petty", &"gang_member", &"armed_soldier").
@export var suspect_type: StringName = &"petty"
## Chance (0..1) that a suspect surrenders at the first shout.
@export var surrender_chance: float = 0.5
## Chance (0..1) that the call is armed (only from [member armed_min_rank]).
@export var armed_chance: float = 0.0
## The armed variant appears only from this rank (the player has a pistol and taser from rank 3).
@export var armed_min_rank: int = 3
## Lowest player rank that gets this call at all.
@export var min_rank: int = 1
## A gang boy (graffiti): never tackled, never cuffed; E = talk, then home or to the club.
@export var kid_call: bool = false
## Suspects start running when the player arrives (thief leaving a shop, car thief).
@export var flee_on_arrival: bool = false
## Relative weight of this type among all types.
@export var base_weight: float = 1.0
## Weight by time of day: [day, dusk, night, dawn] (see PERIOD_*).
@export var time_weights: Array[float] = [1.0, 1.0, 1.0, 1.0]
## Weight by the district's crime tier: [controlled, dangerous, recovering, almost clean, clean].
@export var tier_weights: Array[float] = [1.0, 1.0, 1.0, 1.0, 0.0]
## Real seconds to reach the scene after accepting before the call is lost.
@export var time_limit_s: float = 240.0
## Layout lot kinds where this call happens (data/districts/layout: building, grocery, court...).
@export var place_kinds: Array[StringName] = [&"building"]
## Partner lines (strings.csv keys) said on arrival; one is picked.
@export var partner_line_keys: Array[String] = []
## Speaker of each partner line (&"rafi" or &"meir"), same order as partner_line_keys.
@export var partner_speakers: Array[StringName] = []


## Number in the plan's table of 24 call types (partC); 0 = an extra kind.
@export var number: int = 0
## 1 (three beeps, red) .. 3 (one beep, yellow).
@export_range(1, 3) var priority: int = 3
## False for calls that also come in a clean district (lost child, accident, fire, traffic light).
@export var is_crime: bool = true
## Weight by district (CrimeSystem index 0..6); empty = the same everywhere, 0 = never there.
@export var district_weights: Array[float] = []
## Weight factor in rain, and in fog or a storm.
@export var rain_factor: float = 1.0
@export var fog_factor: float = 1.0
## Where it happens: &"lot" (in front of a building of place_kinds), &"street" (on the road), &"junction", &"water" (a quay).
@export var place_mode: StringName = &"lot"
## Scene of the call (CallScenes id); &"" = the suspects alone.
@export var scene: StringName = &""
## What happens when nobody comes: {crime: +n, trust: -n, spawn: a call type that may follow, wound: 1 = an officer is hurt}.
@export var ignored: Dictionary = {}
## How a patrol unit does it: the skill that decides, how hard it is (0..10), seconds of work.
@export var unit_skill: StringName = &"discipline"
@export var unit_difficulty: float = 4.0
@export var unit_work_s: float = 30.0


## Weight of this type for [param tier] (0..4), [param hour] (0..24) and the player's [param rank];
## 0 when the rank is too low.
func get_weight(tier: int, hour: float, rank: int) -> float:
	if rank < min_rank:
		return 0.0
	var tier_w: float = tier_weights[clampi(tier, 0, tier_weights.size() - 1)] if not tier_weights.is_empty() else 1.0
	var period: int = DispatchCallType.period_of_hour(hour)
	var time_w: float = time_weights[clampi(period, 0, time_weights.size() - 1)] if not time_weights.is_empty() else 1.0
	return maxf(base_weight * tier_w * time_w, 0.0)


## True when an armed variant may come for a player of [param rank].
func can_be_armed(rank: int) -> bool:
	return armed_chance > 0.0 and rank >= armed_min_rank


## Time-of-day period of [param hour]: PERIOD_DAWN 05:30-07:00, PERIOD_DAY 07:00-18:30,
## PERIOD_DUSK 18:30-20:00, PERIOD_NIGHT 20:00-05:30.
static func period_of_hour(hour: float) -> int:
	var h: float = fposmod(hour, Constants.HOURS_PER_DAY)
	if h >= Constants.DAWN_START_HOUR and h < Constants.DAWN_END_HOUR:
		return PERIOD_DAWN
	if h >= Constants.DAWN_END_HOUR and h < Constants.DUSK_START_HOUR:
		return PERIOD_DAY
	if h >= Constants.DUSK_START_HOUR and h < Constants.DUSK_END_HOUR:
		return PERIOD_DUSK
	return PERIOD_NIGHT


## Weight with the place and the weather: [param district] (CrimeSystem index), rain, fog or storm.
func get_place_factor(district: int, rain: bool, fog: bool) -> float:
	var factor: float = 1.0
	if not district_weights.is_empty() and district >= 0:
		factor *= district_weights[clampi(district, 0, district_weights.size() - 1)]
	if rain:
		factor *= rain_factor
	if fog:
		factor *= fog_factor
	return factor

class_name CrimeConfig
extends Resource
## Crime and trust rules (CLAUDE.md §7.3, partA crime meter, trust meter, criminal cars).
## The numbers live in res://data/districts/crime_config.tres.

## Paths of the seven DistrictData resources, by index.
@export var district_paths: Array[String] = []
## Highest value of both meters.
@export var meter_max: float = 0.0
## Crime never drops below this while the district's mafia head is free.
@export var crime_floor: float = 0.0
## A cleaned district never rises above this.
@export var cleaned_crime_cap: float = 0.0
## Lowest crime of each tier, worst first: controlled, dangerous, recovering, almost clean, clean.
@export var tier_min_crime: Array[float] = []
## Tier ids, same order.
@export var tier_ids: Array[StringName] = []
## Tier name keys, same order.
@export var tier_name_keys: Array[String] = []
## Tier colors (red, orange, yellow, green, green), same order.
@export var tier_colors: Array[Color] = []
## Crime change of each event id (partA). Variable events (dispatch arrest, missions) take the
## amount from the caller, inside the range in event_ranges.
@export var event_deltas: Dictionary = {}
## Allowed range [most negative, least negative] for events whose size the caller chooses.
@export var event_ranges: Dictionary = {}
## Most crime the player's own patrol removes in one district in one game day (positive number).
@export var player_patrol_daily_max: float = 0.0
## Daily crime change of a unit posted on patrol in a district, by unit type.
@export var patrol_unit_daily_deltas: Dictionary = {}
## From this many units in one district on, each further unit counts half.
@export var patrol_units_full_count: int = 0
## Share of a unit's effect beyond patrol_units_full_count.
@export var patrol_unit_extra_share: float = 0.0
## Crime reduction multiplier of a clean arrest in a dispatch call or the open world.
@export var clean_arrest_crime_multiplier: float = 0.0
## Arrest contexts in which the clean-arrest multiplier applies.
@export var clean_bonus_contexts: Array[StringName] = []
## Criminal cars per crime point by day and by night (max count = ceil(crime * factor)).
@export var criminal_cars_day_factor: float = 0.0
@export var criminal_cars_night_factor: float = 0.0
## Game hour of the morning step that clears districts whose mafia head was arrested.
@export var morning_hour: int = 0
## Trust change of each trust event id (partA trust meter).
@export var trust_event_deltas: Dictionary = {}
## Allowed range for trust events whose size the caller chooses.
@export var trust_event_ranges: Dictionary = {}
## Lowest trust of each trust tier, worst first: suspicious, careful, cooperative, with you.
@export var trust_tier_min: Array[float] = []
## Trust tier ids, same order.
@export var trust_tier_ids: Array[StringName] = []
## Trust tier name keys, same order.
@export var trust_tier_name_keys: Array[String] = []

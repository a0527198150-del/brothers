class_name OfficerConfig
extends Resource
## Every number of the officers system (partD "recruiting and training" .. "how they carry out orders",
## CLAUDE.md §7.4-§7.8). Values live in res://data/officers/officer_config.tres (defaults here). What the plan
## does not give is marked [proposal]. Times in game hours / days unless the name says real seconds (_s).

const PATH: String = "res://data/officers/officer_config.tres"

const DRIVING: StringName = &"driving"
const SHOOTING: StringName = &"shooting"
const FITNESS: StringName = &"fitness"
const INVESTIGATION: StringName = &"investigation"
const DISCIPLINE: StringName = &"discipline"
const SKILLS: Array[StringName] = [DRIVING, SHOOTING, FITNESS, INVESTIGATION, DISCIPLINE]

const KIND_PATROL: StringName = &"patrol"
const KIND_MOTORCYCLE: StringName = &"motorcycle"
const KIND_K9: StringName = &"k9"
const KIND_DETECTIVE: StringName = &"detective"
const KIND_SPECIAL: StringName = &"special"
const KIND_SEA: StringName = &"sea"
const KIND_AIR: StringName = &"air"
const KIND_DRONE: StringName = &"drone"
const UNIT_KINDS: Array[StringName] = [KIND_PATROL, KIND_MOTORCYCLE, KIND_K9, KIND_DETECTIVE, KIND_SPECIAL, KIND_SEA,
		KIND_AIR, KIND_DRONE]

const TRAITS: Array[StringName] = [&"careful", &"brave", &"funny", &"quiet", &"strict", &"warm", &"stubborn"]
## Vehicle id of a patrol unit without a bought cruiser: an old car lent by the district HQ.
const VEHICLE_LOANER: StringName = &"loaner_cruiser"

@export_group("Academy list")
## Candidates on the weekly list by player rank: [from rank, count].
@export var list_sizes: Array[Vector2i] = [Vector2i(1, 6), Vector2i(12, 8), Vector2i(16, 10)]
@export var list_period_days: int = 7
## Sum of the five skills of an ordinary candidate.
@export var skill_sum: Vector2i = Vector2i(18, 28)
## Each clean district raises the average sum by this.
@export var skill_sum_per_clean_district: int = 2
@export var skill_max: int = 10
## A candidate never starts above this in one skill (a star may). [proposal]
@export var candidate_skill_cap: int = 8
@export var star_chance: float = 0.12
@export var star_bonus_sum: int = 6
@export var star_days: int = 2
@export var age: Vector2i = Vector2i(22, 55)
## A free officer nobody picked for this many days is sent by the academy itself. [proposal]
@export var free_pick_auto_days: int = 3

@export_group("Ranks of officers")
@export var rank_xp: Array[int] = [0, 300, 800, 1500, 2500, 4000, 6000, 8500]
## Skill points a new rank gives (index = rank - 1).
@export var rank_skill_points: Array[int] = [0, 1, 1, 1, 1, 1, 1, 2]
## From this rank on the basic mood is higher (sergeant).
@export var mood_base_rank: int = 5
@export var mood_base_bonus: int = 5
@export var xp_arrest: int = 50
@export var xp_chase: int = 80
@export var xp_mission: Vector2i = Vector2i(100, 300)
@export var xp_training_shift: int = 20
@export var xp_quiet_patrol_day: int = 30

@export_group("Mood and energy")
@export var mood_start: int = 65
@export var mood_base: int = 55
## The mood moves this much a day towards its base. [proposal]
@export var mood_drift_per_day: int = 2
@export var mood_events: Dictionary = {
	&"praise": 5, &"mission_success": 5, &"district_cleaned": 10, &"treat": 4, &"rank_up": 10,
	&"partner_wounded": -10, &"long_shift_hour": -2, &"order_failed": -3, &"station_debt_day": -1,
	&"hospital_visit": 10, &"hospital_call": 5, &"birthday": 5, &"day_off": 8, &"day_off_refused": -5,
	&"persuaded": 25,
}
@export var mood_high: int = 70
@export var mood_low: int = 30
@export var energy_per_hour: float = 8.0
## Energy cost per hour in a chase or a fight. [proposal]
@export var energy_per_hour_action: float = 24.0
@export var energy_rest_per_hour: float = 12.0
@export var energy_gym_factor: float = 1.5
@export var energy_low: float = 25.0
## A resting unit goes back out at this energy. [proposal]
@export var energy_ready: float = 85.0
@export var shift_max_hours: float = 12.0
@export var transfer_after_zero_days: int = 3

@export_group("Training")
@export var training_shift_hours: int = 6
@export var training_step: float = 0.25
## Above this skill a point takes twice as many shifts.
@export var training_slow_from: int = 7
@export var training_boost: float = 1.25
@export var training_energy_per_hour: float = 5.0
## Station room of each skill's training place.
@export var training_rooms: Dictionary = {
	DRIVING: &"driving_track", SHOOTING: &"shooting_range", FITNESS: &"gym", INVESTIGATION: &"interrogation_room",
	DISCIPLINE: &"briefing_room",
}
## Item that makes a training 25% faster.
@export var training_boost_items: Dictionary = {DRIVING: &"pursuit_cruiser", INVESTIGATION: &"forensic_lab_room"}
@export var course_price: int = 1500
@export var course_days: int = 3
@export var course_points: int = 2
## Specialty course. [proposal]
@export var specialty_price: int = 1000
@export var specialty_days: int = 2

@export_group("Units")
## kind -> {crew, min_crew, rank, items (any owned vehicle), room, numbers [first, last, overflow], crime_type (CrimeSystem patrol type),
## skill (the kind's main skill), min_skill, seats, speed, sign_key}.
@export var unit_kinds: Dictionary = {
	KIND_PATROL: {"crew": 2, "min_crew": 1, "rank": 4, "items": [&"pursuit_cruiser", &"new_cruiser", &"jeep", &"prisoner_van"],
			"room": &"", "numbers": [11, 19, 111], "crime_type": &"cruiser", "skill": DISCIPLINE, "min_skill": 0, "seats": 1,
			"speed": 1.0, "sign_key": "OFF_SIGN_PATROL"},
	KIND_MOTORCYCLE: {"crew": 1, "min_crew": 1, "rank": 7, "items": [&"motorcycle"], "room": &"", "numbers": [21, 29, 121],
			"crime_type": &"motorcycle", "skill": DRIVING, "min_skill": 5, "seats": 0, "speed": 1.2, "sign_key": "OFF_SIGN_MOTORCYCLE"},
	KIND_K9: {"crew": 1, "min_crew": 1, "rank": 8, "items": [&"k9_vehicle"], "room": &"kennel", "numbers": [31, 39, 131],
			"crime_type": &"k9", "skill": FITNESS, "min_skill": 5, "seats": 1, "speed": 1.0, "sign_key": "OFF_SIGN_K9"},
	KIND_DETECTIVE: {"crew": 2, "min_crew": 1, "rank": 11, "items": [&"unmarked_car"], "room": &"", "numbers": [41, 49, 141],
			"crime_type": &"detectives", "skill": INVESTIGATION, "min_skill": 5, "seats": 1, "speed": 1.0, "sign_key": "OFF_SIGN_DETECTIVE"},
	KIND_SPECIAL: {"crew": 4, "min_crew": 2, "rank": 16, "items": [&"armored_cruiser", &"command_vehicle"], "room": &"",
			"numbers": [51, 59, 151], "crime_type": &"", "skill": SHOOTING, "min_skill": 5, "seats": 4, "speed": 0.9, "sign_key": "OFF_SIGN_SPECIAL"},
	KIND_SEA: {"crew": 2, "min_crew": 1, "rank": 14, "items": [&"police_boat"], "room": &"", "numbers": [61, 69, 161],
			"crime_type": &"", "skill": DRIVING, "min_skill": 4, "seats": 2, "speed": 1.1, "sign_key": "OFF_SIGN_SEA"},
	KIND_AIR: {"crew": 2, "min_crew": 0, "rank": 17, "items": [&"helicopter"], "room": &"", "numbers": [71, 79, 171],
			"crime_type": &"", "skill": DRIVING, "min_skill": 6, "seats": 0, "speed": 4.0, "sign_key": "OFF_SIGN_AIR"},
	KIND_DRONE: {"crew": 1, "min_crew": 1, "rank": 10, "items": [&"drone"], "room": &"drone_room", "numbers": [81, 89, 181],
			"crime_type": &"", "skill": INVESTIGATION, "min_skill": 4, "seats": 0, "speed": 1.5, "sign_key": "OFF_SIGN_DRONE"},
}
## Speed factor and seats of the patrol vehicles.
@export var vehicle_speed: Dictionary = {VEHICLE_LOANER: 0.88, &"new_cruiser": 1.0, &"pursuit_cruiser": 1.12, &"jeep": 0.95,
		&"prisoner_van": 0.85}
@export var vehicle_seats: Dictionary = {&"prisoner_van": 6}
## Shifts two officers ride together before they are an "experienced pair" (+1 to every skill together).
@export var veteran_pair_shifts: int = 10
@export var veteran_bonus: int = 1
@export var pair_shift_hours: int = 8

@export_group("Driving and orders")
## Average speed over ground (m/s) with traffic rules / with the siren, before skill. [proposal]
@export var cruise_mps: float = 10.5
@export var siren_mps: float = 19.0
@export var walk_mps: float = 1.7
## Share of a turn's safe limit taken at driving 3 and 9.
@export var turn_share: Vector2 = Vector2(0.70, 0.95)
@export var reaction_s: Vector2 = Vector2(1.0, 4.0)
@export var mood_reaction_bonus: float = 0.15
@export var crash_scale: float = 0.02
@export var crash_rain_factor: float = 1.5
@export var crash_delay_s: float = 45.0
## A unit nearer than show_m is built as real nodes, beyond hide_m it is data again.
@export var show_m: float = 170.0
@export var hide_m: float = 230.0
@export var backup_units: int = 2
@export var chase_catch_m: float = 14.0

@export_group("Wounded")
## Days off by level.
@export var wound_days: Dictionary = {&"light": 1, &"hurt": 3, &"bad": 7}
## Factor by GameState.difficulty (easy, normal, hard). [proposal]
@export var wound_difficulty: Array[float] = [0.5, 1.0, 1.3]
@export var clinic_factor: float = 0.7
## Chance that a wound is light / hurt (the rest is bad). [proposal]
@export var wound_level_weights: Vector2 = Vector2(0.65, 0.28)

@export_group("Reports")
## Mean real seconds between two own reports of patrol units, and between two chatter lines. [proposal]
@export var report_interval_s: float = 150.0
@export var chatter_interval_s: float = 75.0
@export var request_timeout_s: float = 10.0
@export var briefing_hour: int = 8

@export_group("Partners")
@export var trust_start: int = 50
@export var trust_events: Dictionary = {
	&"clean_arrest": 3, &"harm_prevented": 5, &"saved": 6, &"personal_mission": 10, &"good_advice": 2, &"praise": 1,
	&"left_alone": -5, &"civilian_hit": -4, &"hurt_surrendered": -8, &"ignored_help": -3,
}
@export var trust_tiers: Array[int] = [0, 30, 60, 85]
## Station equipment a unit can carry (kit_slots pieces at most; the station must own the item) and what it does:
## safety = share of the danger it takes away, arrest / evidence = added to the chance of such jobs, search = share of the
## search time it saves. [proposal]
@export var kit_slots: int = 3
@export var kit_effects: Dictionary = {
	&"taser": {&"arrest": 0.05}, &"rubber_rifle": {&"arrest": 0.04, &"safety": 0.05}, &"shotgun": {&"arrest": 0.04, &"safety": 0.05},
	&"vest_2": {&"safety": 0.2}, &"vest_3_helmet": {&"safety": 0.4}, &"riot_shield": {&"safety": 0.15, &"arrest": 0.02},
	&"battering_ram": {&"search": 0.25}, &"forensic_kit_basic": {&"evidence": 0.05}, &"forensic_kit_advanced": {&"evidence": 0.1},
}


static var _shared: OfficerConfig = null


## The game's numbers (loaded once).
static func shared() -> OfficerConfig:
	if _shared == null:
		if ResourceLoader.exists(PATH):
			_shared = load(PATH) as OfficerConfig
		if _shared == null:
			_shared = OfficerConfig.new()
	return _shared


## Row of a unit kind ({} when unknown).
func kind_row(kind: StringName) -> Dictionary:
	return unit_kinds.get(kind, {}) as Dictionary


## Candidates on the list for a player of [param rank].
func list_size(rank: int) -> int:
	var size: int = 0
	for row: Vector2i in list_sizes:
		if rank >= row.x:
			size = row.y
	return size


## Officer rank (1..8) for [param xp].
func officer_rank_for_xp(xp: int) -> int:
	var rank: int = 1
	for i: int in rank_xp.size():
		if xp >= rank_xp[i]:
			rank = i + 1
	return rank


static func skill_name_key(skill: StringName) -> String:
	return "OFF_SKILL_" + String(skill).to_upper()


static func trait_name_key(trait_id: StringName) -> String:
	return "OFF_TRAIT_" + String(trait_id).to_upper()


static func kind_name_key(kind: StringName) -> String:
	return "OFF_KIND_" + String(kind).to_upper()

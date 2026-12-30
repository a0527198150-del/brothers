class_name UnitOutcomes
extends RefCounted
## Formulas of what a unit can do (partD "how they carry out orders"): skills of a crew, reaction time, driving speed,
## share of a turn, slips, obedience, chance to solve a call, wounds and how long they last. Pure functions of an
## OfficerConfig, the crew and the facts, so tests can check them.

const OBEY_EXACT: StringName = &"exact"
const OBEY_ADAPT: StringName = &"adapt"
const OBEY_OWN_WAY: StringName = &"own_way"
const LEVEL_LIGHT: StringName = &"light"
const LEVEL_HURT: StringName = &"hurt"
const LEVEL_BAD: StringName = &"bad"
## Chance curve of a job: base + skill * step - difficulty. [proposal]
const JOB_BASE: float = 0.34
const JOB_SKILL_STEP: float = 0.055
const JOB_DISCIPLINE_STEP: float = 0.012
const JOB_RANK_STEP: float = 0.015
const JOB_CREW_BONUS: float = 0.06
const JOB_MIN: float = 0.1
## What one point of a job's difficulty (0-10) takes off the chance.
const DIFFICULTY_STEP: float = 0.04
const JOB_MAX: float = 0.97


## Skill of a crew: the best driver drives, for the rest the average (rounded up) counts; an experienced pair gets
## the bonus. 5 for a unit without its own men (the helicopter crew).
static func crew_skill(cfg: OfficerConfig, crew: Array[Officer], skill: StringName, veteran: bool = false) -> int:
	if crew.is_empty():
		return 7
	var best: int = 0
	var total: int = 0
	for officer: Officer in crew:
		best = maxi(best, officer.get_skill(skill))
		total += officer.get_skill(skill)
	var value: int = best if skill == OfficerConfig.DRIVING else ceili(float(total) / float(crew.size()))
	return clampi(value + (cfg.veteran_bonus if veteran else 0), 1, cfg.skill_max)


static func crew_mood(crew: Array[Officer]) -> int:
	if crew.is_empty():
		return 60
	var total: int = 0
	for officer: Officer in crew:
		total += officer.mood
	return roundi(float(total) / float(crew.size()))


static func crew_energy(crew: Array[Officer]) -> float:
	if crew.is_empty():
		return 100.0
	var low: float = 100.0
	for officer: Officer in crew:
		low = minf(low, officer.energy)
	return low


## Real seconds before a unit starts to move after an order (1 at discipline 10, 4 at discipline 1; a good mood is
## 15% faster, a bad mood slower).
static func reaction_time(cfg: OfficerConfig, discipline: int, mood: int) -> float:
	var t: float = float(clampi(discipline, 1, 10) - 1) / 9.0
	var seconds: float = lerpf(cfg.reaction_s.y, cfg.reaction_s.x, t)
	if mood > cfg.mood_high:
		seconds *= 1.0 - cfg.mood_reaction_bonus
	elif mood < cfg.mood_low:
		seconds *= 1.0 + cfg.mood_reaction_bonus * 2.0
	return seconds


## Share (0..1) of the safe limit he takes a turn at (driving 3 = 70%, 9 = 95%).
static func turn_share(cfg: OfficerConfig, driving: int) -> float:
	var t: float = (float(driving) - 3.0) / 6.0
	return clampf(lerpf(cfg.turn_share.x, cfg.turn_share.y, t), 0.55, 1.0)


## Speed over ground (m/s) for data-only driving.
static func travel_speed(cfg: OfficerConfig, driving: int, siren: bool, vehicle_factor: float, rain: bool) -> float:
	var base: float = cfg.siren_mps if siren else cfg.cruise_mps
	var skill_factor: float = 0.8 + 0.035 * float(driving)
	return base * skill_factor * vehicle_factor * (0.88 if rain else 1.0)


static func eta_seconds(cfg: OfficerConfig, distance_m: float, driving: int, siren: bool, vehicle_factor: float, rain: bool) -> float:
	return distance_m / maxf(travel_speed(cfg, driving, siren, vehicle_factor, rain), 0.5)


## Chance to slip at one sharp turn when the order pushes the driver [param over_limit] (0..1) past his limit.
static func slip_chance(cfg: OfficerConfig, over_limit: float, driving: int, rain: bool) -> float:
	if over_limit <= 0.0:
		return 0.0
	return clampf(over_limit * float(11 - driving) * (cfg.crash_rain_factor if rain else 1.0) * cfg.crash_scale, 0.0, 0.5)


## How far a chase pushes the driver over his limit: weak drivers more.
static func over_limit(driving: int, chasing: bool) -> float:
	return clampf((9.0 - float(driving)) / 6.0, 0.0, 1.0) * (1.0 if chasing else 0.25)


## How he takes an order (discipline 7-10 exact, 4-6 adapts, 1-3 his own way).
static func obedience(discipline: int) -> StringName:
	if discipline >= 7:
		return OBEY_EXACT
	return OBEY_ADAPT if discipline >= 4 else OBEY_OWN_WAY


## Chance that he hesitates and asks again before a dangerous order.
static func hesitation_chance(discipline: int, mood: int) -> float:
	var chance: float = 0.03 * float(maxi(6 - discipline, 0))
	if mood < OfficerConfig.shared().mood_low:
		chance += 0.2
	return clampf(chance, 0.0, 0.5)


## Chance (0..1) to do a job of [param difficulty] (0 easy .. 0.4 hard) well.
static func success_chance(skill: int, discipline: int, officer_rank: int, crew_size: int, mood: int, energy: float, difficulty: float) -> float:
	var chance: float = JOB_BASE + JOB_SKILL_STEP * float(skill) + JOB_DISCIPLINE_STEP * float(discipline)
	chance += JOB_RANK_STEP * float(officer_rank - 1)
	chance += JOB_CREW_BONUS * float(clampi(crew_size - 1, 0, 3))
	chance += (float(mood) - 50.0) * 0.0015
	if energy < 25.0:
		chance -= 0.12
	return clampf(chance - difficulty, JOB_MIN, JOB_MAX)


## Chance that one of the men is wounded in a job of [param danger] (0 none .. 0.3 a shoot-out).
static func wound_chance(danger: float, fitness: int, discipline: int) -> float:
	return clampf(danger * (1.35 - 0.05 * float(fitness) - 0.03 * float(discipline)), 0.0, 0.5)


## Level of a wound for [param roll] (0..1).
static func wound_level(cfg: OfficerConfig, roll: float) -> StringName:
	if roll < cfg.wound_level_weights.x:
		return LEVEL_LIGHT
	return LEVEL_HURT if roll < cfg.wound_level_weights.x + cfg.wound_level_weights.y else LEVEL_BAD


## Days off for a wound: 1 / 3 / 7, by difficulty, 30% less with the station clinic (a light wound with the clinic =
## back the same day).
static func wound_days(cfg: OfficerConfig, level: StringName, difficulty: int, has_clinic: bool) -> int:
	var days: float = float(int(cfg.wound_days.get(level, 1)))
	days *= cfg.wound_difficulty[clampi(difficulty, 0, cfg.wound_difficulty.size() - 1)]
	if has_clinic:
		days *= cfg.clinic_factor
	if level == LEVEL_LIGHT:
		return 0 if has_clinic or difficulty == 0 else 1
	return maxi(roundi(days), 1)


## True when a skill point needs twice as many shifts.
static func training_step(cfg: OfficerConfig, skill_now: int, boosted: bool) -> float:
	var step: float = cfg.training_step
	if skill_now >= cfg.training_slow_from:
		step *= 0.5
	return step * (cfg.training_boost if boosted else 1.0)

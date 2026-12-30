class_name DriverProfile
extends Resource
## How a man drives: skill, speed, nerves, faults. make(id) gives the ready ones (PRESETS); every number may be
## changed afterwards. Officers' numbers come from their driving skill (partD "נהיגה": 9 = 95 % of the safe corner
## speed, 3 = 70 %).

const CIVILIAN: StringName = &"civilian"
const CAREFUL: StringName = &"careful"
const HEAVY: StringName = &"heavy"
const OFFICER: StringName = &"officer"
const NERVOUS: StringName = &"nervous"
const CRIMINAL: StringName = &"criminal"
const GETAWAY: StringName = &"getaway"
const TAIL: StringName = &"tail"
const CONVOY: StringName = &"convoy"
const RACER: StringName = &"racer"
const SLEEPY: StringName = &"sleepy"

const PRESETS: Dictionary[StringName, Dictionary] = {
	CIVILIAN: {&"skill": 4.0, &"speed_factor": 0.95, &"top_kmh": 60.0},
	CAREFUL: {&"skill": 5.0, &"speed_factor": 0.75, &"top_kmh": 45.0},
	HEAVY: {&"skill": 5.0, &"speed_factor": 0.85, &"top_kmh": 60.0, &"corner_share": 0.55},
	OFFICER: {&"skill": 7.0, &"speed_factor": 1.0, &"top_kmh": 130.0},
	NERVOUS: {&"skill": 3.0, &"speed_factor": 1.1, &"top_kmh": 95.0, &"mistakes_per_min": 3.0, &"nerve": 0.35},
	CRIMINAL: {&"skill": 5.0, &"speed_factor": 1.2, &"top_kmh": 110.0, &"mistakes_per_min": 1.6, &"nerve": 0.6, &"obeys_lights": false},
	GETAWAY: {&"skill": 8.0, &"speed_factor": 1.3, &"top_kmh": 135.0, &"mistakes_per_min": 0.7, &"nerve": 0.85, &"obeys_lights": false},
	TAIL: {&"skill": 7.0, &"speed_factor": 1.0, &"top_kmh": 100.0, &"nerve": 0.7},
	CONVOY: {&"skill": 6.0, &"speed_factor": 1.0, &"top_kmh": 80.0, &"obeys_lights": false},
	RACER: {&"skill": 7.0, &"speed_factor": 1.6, &"top_kmh": 190.0, &"mistakes_per_min": 1.0, &"nerve": 0.8, &"obeys_lights": false},
	SLEEPY: {&"skill": 3.0, &"speed_factor": 0.75, &"top_kmh": 50.0, &"drift_m": 1.5},
}
const SKILL_LOW: float = 3.0
const SKILL_HIGH: float = 9.0
const CORNER_LOW: float = 0.7
const CORNER_HIGH: float = 0.95

@export var id: StringName = CIVILIAN
## 1..10
@export var skill: float = 4.0
## Of the lane's speed limit in ordinary driving.
@export var speed_factor: float = 1.0
@export var top_kmh: float = 60.0
@export var obeys_lights: bool = true
## Share of the possible corner speed he dares (0 = from the skill).
@export var corner_share: float = 0.0
@export var mistakes_per_min: float = 0.0
## 0..1: how long he holds out before he panics or gives up.
@export var nerve: float = 0.5
@export var reaction_s: float = 0.35
## Drivers falling asleep, a loose wheel, worn brakes (missions ת5, 1.1, ת1 / ג2).
@export var drift_m: float = 0.0
@export var wobble_deg: float = 0.0
@export var brake_share: float = 1.0


## A ready profile (unknown ids give the civilian).
static func make(preset: StringName) -> DriverProfile:
	var p: DriverProfile = DriverProfile.new()
	p.id = preset
	var values: Dictionary = PRESETS.get(preset, PRESETS[CIVILIAN])
	for key: StringName in values.keys():
		p.set(key, values[key])
	return p


## An officer with driving skill [param driving_skill] 1..10.
static func make_officer(driving_skill: float) -> DriverProfile:
	var p: DriverProfile = make(OFFICER)
	p.skill = driving_skill
	p.mistakes_per_min = maxf(0.0, (7.0 - driving_skill) * 0.25)
	return p


## Share of the physically possible corner speed he uses.
func get_corner_share() -> float:
	if corner_share > 0.0:
		return corner_share
	return clampf(remap(skill, SKILL_LOW, SKILL_HIGH, CORNER_LOW, CORNER_HIGH), 0.6, 0.98)

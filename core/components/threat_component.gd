class_name ThreatComponent
extends Node
## How a suspect answers "Police! Don't move!" (partE §3.2 surrender score, proposal).
## Score = base + modifiers. 70+ surrender; 40–69 flee if he can, else surrender;
## below 40: fight when armed, otherwise flee. (Stage 1 has no fighting: callers treat FIGHT like FLEE.)

enum Response { SURRENDER, FLEE, FIGHT }

## Facts about this suspect.
@export var has_weapon: bool = false
@export var severe_crime: bool = false
@export var professional: bool = false
@export var vehicle_nearby: bool = false
@export var is_hurt: bool = false

@export_group("Score")
@export var base_score: int = 50
@export var aimed_at_bonus: int = 20
@export var per_officer_bonus: int = 10
@export var dog_bonus: int = 25
@export var hurt_bonus: int = 15
@export var cornered_bonus: int = 15
@export var weapon_penalty: int = 20
@export var severe_crime_penalty: int = 15
@export var professional_penalty: int = 25
@export var vehicle_penalty: int = 15
@export var dark_alley_penalty: int = 10
@export var surrender_threshold: int = 70
@export var flee_threshold: int = 40

## Surrender score for this moment: [param aimed_at] = an officer aims at him (taser too),
## [param extra_officers] = other officers within 15 m, [param dog_near] = police dog within 10 m,
## [param cornered] = no way out within 20 m, [param dark_alley] = night in a dark alley.
func compute_surrender_score(aimed_at: bool = false, extra_officers: int = 0, dog_near: bool = false,
		cornered: bool = false, dark_alley: bool = false) -> int:
	var score: int = base_score
	if aimed_at:
		score += aimed_at_bonus
	score += per_officer_bonus * maxi(extra_officers, 0)
	if dog_near:
		score += dog_bonus
	if is_hurt:
		score += hurt_bonus
	if cornered:
		score += cornered_bonus
	if has_weapon:
		score -= weapon_penalty
	if severe_crime:
		score -= severe_crime_penalty
	if professional:
		score -= professional_penalty
	if vehicle_nearby:
		score -= vehicle_penalty
	if dark_alley:
		score -= dark_alley_penalty
	return score


## Response for [param score]. [param can_flee] = false when there is nowhere to run.
func choose_response(score: int, can_flee: bool) -> Response:
	if score >= surrender_threshold:
		return Response.SURRENDER
	if score >= flee_threshold:
		return Response.FLEE if can_flee else Response.SURRENDER
	if has_weapon:
		return Response.FIGHT
	return Response.FLEE if can_flee else Response.SURRENDER

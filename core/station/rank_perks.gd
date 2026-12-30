class_name RankPerks
extends RefCounted
## The small lasting bonus of every rank (partD, the rank list). get_factor() multiplies every step reached.

const FACTORS: Dictionary = {
	&"stamina": {2: 1.10}, &"reload": {3: 1.10}, &"car_damage": {6: 0.90}, &"motorcycle_stability": {7: 1.15}, &"k9_search": {8: 1.20},
	&"evidence_speed": {11: 1.25}, &"boat_handling": {13: 1.10}, &"toughness": {15: 1.15}, &"special_response": {16: 0.75},
}


## Combined factor of [param perk] at [param rank] (1.0 = nothing yet).
static func get_factor(perk: StringName, rank: int = RankSystem.rank) -> float:
	var factor: float = 1.0
	var steps: Dictionary = FACTORS.get(perk, {})
	for from_rank: Variant in steps:
		if rank >= StationData.i(from_rank):
			factor *= StationData.f(steps[from_rank])
	return factor

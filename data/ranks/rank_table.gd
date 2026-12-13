class_name RankTable
extends Resource
## The rank ladder and the XP rules (CLAUDE.md §7.4, partD how XP is earned, partE §8.2).

## All ranks, ordered by rank number (index 0 = rank 1).
@export var ranks: Array[RankData] = []
## XP sources whose amount is fixed: no clean-arrest bonus, no other multiplier (canon §3).
@export var fixed_sources: Array[StringName] = []
## XP sources that get the clean-arrest and self-transport bonuses (dispatch calls, open-world arrests).
@export var bonus_sources: Array[StringName] = []
## Extra share of XP for a clean arrest (+50%), only for bonus_sources.
@export var clean_arrest_bonus: float = 0.0
## Extra share of XP for driving the suspect to the station yourself (+25%), only for bonus_sources.
@export var self_transport_bonus: float = 0.0
## Flat XP bonuses and penalties of dispatch calls and the open world, by id.
@export var flat_bonuses: Dictionary = {}
## One-time XP when a district reaches crime 0.
@export var district_cleaned_xp: int = 0
## Minimum rank to start the last mission of each chapter (soft gate), by mission id.
@export var mission_rank_gates: Dictionary = {}
## Minimum total XP for the final mission (5.10).
@export var mission_xp_gates: Dictionary = {}


## Number of ranks in the table.
func get_rank_count() -> int:
	return ranks.size()


## Row of [param rank_number], or null when out of range.
func get_rank(rank_number: int) -> RankData:
	if rank_number < 1 or rank_number > ranks.size():
		return null
	return ranks[rank_number - 1]

extends Node
## RankSystem (autoload, stub for stage 0): XP, rank, what is unlocked, officer quota.

@warning_ignore_start("unused_signal")
signal xp_gained(amount: int, total: int)
signal rank_up(new_rank: int)
signal unlock_granted(unlock_id: StringName)
@warning_ignore_restore("unused_signal")

const FIRST_RANK: int = 1

## Total experience points.
var xp: int = 0
## Current rank, starting at FIRST_RANK.
var rank: int = FIRST_RANK
## Ids of everything unlocked so far.
var unlocks: Array[StringName] = []


## True when the unlock id was granted.
func is_unlocked(unlock_id: StringName) -> bool:
	return unlocks.has(unlock_id)

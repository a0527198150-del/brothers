class_name HumanInsignia
extends RefCounted
## What the shoulder boards show at each rank (partB §1, the uniform table): silver and gold stripes, leaves,
## stars and crowns, from the plain cadet board to the gold crown of the commander.

const SILVER: Color = Color(0.78, 0.8, 0.84)
const GOLD: Color = Color(0.93, 0.7, 0.2)
const PIECE_STRIPE: StringName = &"stripe"
const PIECE_STAR: StringName = &"star"
const PIECE_LEAF: StringName = &"leaf"
const PIECE_CROWN: StringName = &"crown"
## rank -> pieces from the neck outwards: [kind, is gold].
const RANKS: Dictionary = {
	1: [], 2: [[PIECE_STRIPE, false]], 3: [[PIECE_STRIPE, false], [PIECE_STRIPE, false]], 4: [[PIECE_STRIPE, false], [PIECE_STRIPE, false], [PIECE_STRIPE, false]],
	5: [[PIECE_STRIPE, true]], 6: [[PIECE_STRIPE, true], [PIECE_STRIPE, true]], 7: [[PIECE_STRIPE, true], [PIECE_STRIPE, true], [PIECE_STRIPE, true]],
	8: [[PIECE_STRIPE, true], [PIECE_STRIPE, true], [PIECE_STRIPE, true], [PIECE_STAR, true]], 9: [[PIECE_LEAF, true]], 10: [[PIECE_LEAF, true], [PIECE_STRIPE, true]],
	11: [[PIECE_LEAF, true], [PIECE_LEAF, true]], 12: [[PIECE_STAR, true]], 13: [[PIECE_STAR, true], [PIECE_STRIPE, true]], 14: [[PIECE_STAR, true], [PIECE_STAR, true]],
	15: [[PIECE_STAR, true], [PIECE_STAR, true], [PIECE_STRIPE, true]], 16: [[PIECE_STAR, true], [PIECE_STAR, true], [PIECE_STAR, true]], 17: [[PIECE_CROWN, false]],
	18: [[PIECE_CROWN, false], [PIECE_STAR, true]], 19: [[PIECE_CROWN, true]], 20: [[PIECE_CROWN, true], [PIECE_STAR, false], [PIECE_STAR, false]],
}


## The pieces of [param rank] ([] = plain board).
static func get_pieces(rank: int) -> Array:
	return RANKS.get(clampi(rank, 1, RANKS.size()), [])

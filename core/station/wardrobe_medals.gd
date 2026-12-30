class_name WardrobeMedals
extends RefCounted
## Ribbon colours of the medals on the player's chest (partB: one for every mafia head, and for saved lives).

const COLORS: Dictionary = {
	&"snake_chain": Color(0.2, 0.62, 0.32), &"baron_cane": Color(0.55, 0.57, 0.6), &"captain_cap": Color(0.16, 0.38, 0.78), &"fox_pin": Color(0.82, 0.84, 0.88),
	&"black_rook": Color(0.06, 0.06, 0.07), &"life_keeper": Color(0.95, 0.95, 0.92),
}


## Colours of [param medal_ids] in the order they were given.
static func get_colors(medal_ids: Array[StringName]) -> PackedColorArray:
	var result: PackedColorArray = PackedColorArray()
	for id: StringName in medal_ids:
		result.append(COLORS.get(id, Color(0.8, 0.8, 0.8)) as Color)
	return result

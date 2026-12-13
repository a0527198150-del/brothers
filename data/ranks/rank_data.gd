class_name RankData
extends Resource
## One row of the rank ladder (CLAUDE.md §7.4, partD full rank table). The numbers live in
## res://data/ranks/rank_table.tres, never in code.

## Rank number, 1 .. 20.
@export var rank: int = 1
## Translation key of the rank name (RANK_NAME_<n>).
@export var name_key: String = ""
## Total XP needed to reach this rank.
@export var xp_required: int = 0
## Story flag that must also be set (rank 20: the Shadow arrested). Empty = none.
@export var required_flag: StringName = &""
## Ids of what this rank opens (each has the translation key UNLOCK_<ID upper case>).
@export var unlocks: Array[StringName] = []
## How many recruited officers the player may have at this rank (on top of the two partners).
@export var officer_cap: int = 0
## Officers that join for free when this rank is reached (no recruit fee).
@export var free_officers: int = 0
## Ceremony size: &"small", &"large" or &"huge" (partD rank ceremony).
@export var ceremony: StringName = &"small"

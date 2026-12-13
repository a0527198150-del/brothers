class_name DistrictData
extends Resource
## One of the seven districts (CLAUDE.md §7.3, partA district summary table). Values in data/districts/*.tres.

## Index 0 .. Constants.DISTRICT_COUNT - 1 (used by every system and the save file).
@export var index: int = 0
## Stable id, e.g. &"south_quarter".
@export var district_id: StringName = &""
## Translation key of the name.
@export var name_key: String = ""
## Crime at the start of a new game (0..100). Crime never rises above it.
@export var start_crime: float = 0.0
## Trust at the start of a new game (0..100).
@export var start_trust: float = 0.0
## Id of the mafia head whose arrest removes the crime floor here.
@export var boss_id: StringName = &""
## Chapter in which the district's story missions start.
@export var opens_in_chapter: int = 0

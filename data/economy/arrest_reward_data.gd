class_name ArrestRewardData
extends Resource
## Reward for one kind of suspect arrested in the open world (partE §4.3). XP and money apply only to
## open-world arrests; the crime change applies to every arrest of this kind.

## Suspect kind, e.g. &"petty", &"gang_member", &"armed_soldier".
@export var suspect_type: StringName = &""
## XP for an open-world arrest (before the clean / self-transport bonus).
@export var xp: int = 0
## Station money for an open-world arrest (fixed, never multiplied).
@export var money: int = 0
## Crime change in the district (negative), before the clean-arrest x1.5.
@export var crime_delta: float = 0.0

class_name MissionObjective
extends Resource
## One objective of a mission (partC): mandatory (a square, finished by steps) or optional
## (a circle, +100 points each, finished by events). Optional objectives work in two ways:
## - complete_event set: done when the event arrives count times (distinct subjects), unless fail_event came first;
## - complete_event empty and fail_event set ("keep" objective): done at the end unless fail_event arrived.

## Unique id inside the mission (steps point to it with objective_id).
@export var id: StringName = &""
## Text in the briefing and on the HUD (strings.csv key).
@export var text_key: String = ""
## True = mandatory (square), false = optional (circle).
@export var mandatory: bool = true
## Hidden optional objective: shown only once it makes progress (partC).
@export var hidden: bool = false
## Event that completes an optional objective (MissionManager.report_event).
@export var complete_event: StringName = &""
## Event that breaks an optional objective (it can no longer be done).
@export var fail_event: StringName = &""
## How many distinct subjects of complete_event are needed.
@export var count: int = 1
## Only subjects starting with this text count (empty = any subject).
@export var subject_prefix: String = ""
## Score points of an optional objective (partE 8.1: +100).
@export var score_points: int = 100

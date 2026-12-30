class_name DifficultyTable
extends Resource
## Every number that changes with the difficulty (docs/plan/partF-ui-sound.md §8, partE §2.4). Arrays are
## easy / normal / hard. XP and money are the same on every level. File: res://data/combat/difficulty.tres.

## Damage the player takes.
@export var player_damage: Array[float] = [0.6, 1.0, 1.4]
## Hit chance multiplier of suspects who shoot (low / medium / high).
@export var enemy_accuracy: Array[float] = [0.6, 1.0, 1.35]
## Pause between bursts and before the first shot (longer = kinder).
@export var enemy_reaction: Array[float] = [1.5, 1.0, 0.75]
## Suspects who may shoot at the same moment.
@export var enemy_shooters: Array[int] = [1, 2, 3]
## Guards in a raid: -30 % / as planned / +20 %.
@export var guard_count: Array[float] = [0.7, 1.0, 1.2]
## Runners: speed and stamina.
@export var runner_speed: Array[float] = [0.92, 1.0, 1.08]
@export var runner_stamina: Array[float] = [0.65, 1.0, 1.3]
@export var runner_shortcuts: Array[bool] = [false, false, true]
## Time limits of missions.
@export var mission_time: Array[float] = [1.5, 1.0, 0.8]
## Seconds a partner has to reach the wounded player, and the health he gets up with.
@export var rescue_time_s: Array[float] = [60.0, 30.0, 15.0]
@export var rescue_health: Array[float] = [60.0, 40.0, 25.0]
## Gamepad aim help: 0 = off .. 1 = strong.
@export var aim_assist: Array[float] = [1.0, 0.45, 0.0]
## Evidence sparkles from this far (m); 0 = not marked.
@export var evidence_hint_m: Array[float] = [22.0, 9.0, 0.0]
## Ids of EconomySystem.get_hospital_fee ($0 / $300 / $800).
@export var hospital_fee_id: Array[StringName] = [&"easy", &"normal", &"hard"]
## How fast crime comes back in a district nobody looks after.
@export var crime_return: Array[float] = [0.5, 1.0, 1.5]
## Mission checkpoints used: every one / the normal ones / only the main ones (every n-th).
@export var checkpoint_every: Array[int] = [1, 1, 2]
## Question mark above a suspicious guard (partE §1.6: easy and normal only).
@export var suspicion_icon: Array[bool] = [true, true, false]
## Game speed while the gear wheel is open (partE §7.3).
@export var gear_wheel_speed: Array[float] = [0.3, 0.3, 1.0]
## Unsaved evidence is lost after a hospital stay; share of the fired ammunition lost.
@export var hospital_loses_evidence: Array[bool] = [false, true, true]
@export var hospital_ammo_loss: Array[float] = [0.0, 0.0, 0.5]

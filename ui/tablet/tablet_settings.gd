class_name TabletSettings
extends Resource
## Tunable numbers of the police tablet (partF §2). Values in ui/tablet/data/tablet_settings.tres.

## Game speed while the tablet is open (partF: the world does not stop, it runs at 25%).
@export var open_time_scale: float = 0.25
## In a vehicle the tablet works only when it stands still or drives at most this fast (km/h).
@export var speed_lock_kmh: float = 20.0
## What the speed lock covers: &"all" = the whole tablet (the task's wording), &"cameras" = only the
## cameras tab (partD / partE / CLAUDE.md §7.11 wording).
@export var speed_lock_scope: StringName = &"all"
## How many radio-log lines the radio tab lists (newest first).
@export var radio_log_lines: int = 40
## Real seconds between two refreshes of the open tab (money, crime, clock).
@export var refresh_interval_s: float = 0.5
## Real seconds a notice (e.g. "the car is too fast") stays on screen.
@export var notice_seconds: float = 3.0

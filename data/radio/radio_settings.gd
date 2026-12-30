class_name RadioSettings
extends Resource
## Radio numbers (partD).
## Change the values in res://data/radio/radio_settings.tres, not in code.

## Seconds a yes / no request waits for Y / N (partD: a 10 second ring).
@export var request_timeout_s: float = 10.0
## Lines kept in the radio log (J).
@export var log_max_entries: int = 200
## Lines of the short feed in the bottom corner (partF: the last 4 lines).
@export var feed_lines: int = 4
## Seconds a feed line stays before it fades (partF: 8 seconds).
@export var feed_line_life_s: float = 8.0
## Game speed while the radio wheel is open (partD: 25%).
@export var wheel_time_scale: float = 0.25
## Shortest time a subtitle stays on screen.
@export var line_min_s: float = 1.8
## Extra subtitle time per character of text.
@export var line_seconds_per_char: float = 0.06
## Pause between two radio lines.
@export var line_gap_s: float = 0.35
## Longest extra wait for a voice line that is still playing.
@export var radio_busy_max_wait_s: float = 12.0
## Holding T this long clears the mark under the crosshair (partD: hold T = delete).
@export var mark_hold_clear_s: float = 0.6
## Most units on the outer ring of the wheel (the nearest ones).
@export var wheel_max_units: int = 7

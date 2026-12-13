class_name HoldTimer
extends RefCounted
## Counts how long a button has been held for a hold action (cuffing, search, first aid, camera work).
## Plain object (no node): the owner calls advance(delta) while the button is held.

## Small tolerance so a hold that sums many frame deltas finishes on the expected frame.
const FINISH_EPSILON_S: float = 0.0001

## Seconds the button must be held.
var duration_s: float = 1.0
## Seconds held so far.
var elapsed_s: float = 0.0
## True while a hold is running (between start() and completion or cancel()).
var active: bool = false


func _init(duration: float = 1.0) -> void:
	duration_s = maxf(duration, 0.0)


## Starts (or restarts) the hold from zero. A negative [param duration] keeps the current duration.
func start(duration: float = -1.0) -> void:
	if duration >= 0.0:
		duration_s = duration
	elapsed_s = 0.0
	active = true


## Adds [param delta] seconds of holding. Returns true on the call that completes the hold.
func advance(delta: float) -> bool:
	if not active:
		return false
	elapsed_s += maxf(delta, 0.0)
	if elapsed_s + FINISH_EPSILON_S >= duration_s:
		elapsed_s = duration_s
		active = false
		return true
	return false


## Stops the hold and resets the progress (releasing the button means starting over).
func cancel() -> void:
	active = false
	elapsed_s = 0.0


## Progress 0..1.
func get_ratio() -> float:
	if duration_s <= 0.0:
		return 1.0
	return clampf(elapsed_s / duration_s, 0.0, 1.0)

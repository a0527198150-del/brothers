class_name TailMeter
extends RefCounted
## Following somebody without being seen (partE §5.8): the suspicion meter of a tail by car or on foot. Too close,
## right behind him in every turn, or lights on an empty road raise it; distance and cars between lower it. The
## first full meter makes him drive around, the second one ends the tail.

signal suspicion_changed(value: float)
## The first time the meter filled: he changes his route.
signal noticed
## &"lost" (too far for 20 s) or &"exposed" (the meter filled twice).
signal failed(reason: StringName)

const NEAR_M: float = 30.0
const GOOD_FROM_M: float = 50.0
const GOOD_TO_M: float = 150.0
const FAR_M: float = 200.0
const LOST_AFTER_S: float = 20.0
const RISE_PER_S: float = 0.14
const LIGHTS_RISE_PER_S: float = 0.04
const TURN_RISE: float = 0.1
const FALL_PER_S: float = 0.07
const COVER_FALL_PER_S: float = 0.05
const AFTER_NOTICED: float = 0.45

var suspicion: float = 0.0
var far_s: float = 0.0
var noticed_once: bool = false
var is_over: bool = false
## Factor on everything that raises suspicion: 0.5 in an unmarked car or plain clothes, 0 with the drone.
var stealth_factor: float = 1.0


## One step. [param distance_m] to the man, [param cover] = somebody or something is between, [param lights] = lights
## on at night on an empty road.
func update(delta: float, distance_m: float, cover: bool = false, lights: bool = false) -> void:
	if is_over:
		return
	if distance_m > FAR_M:
		far_s += delta
		if far_s >= LOST_AFTER_S:
			is_over = true
			failed.emit(&"lost")
			return
	else:
		far_s = 0.0
	var change: float = 0.0
	if distance_m < NEAR_M:
		change += RISE_PER_S * (1.0 + (NEAR_M - distance_m) / NEAR_M)
	elif distance_m >= GOOD_FROM_M and distance_m <= GOOD_TO_M:
		change -= FALL_PER_S
	if lights and distance_m < GOOD_TO_M:
		change += LIGHTS_RISE_PER_S
	if change > 0.0:
		change *= stealth_factor
	if cover:
		change -= COVER_FALL_PER_S
	_add(change * delta)


## The follower took the same turn right behind him.
func note_turn(distance_m: float) -> void:
	if not is_over and distance_m < GOOD_FROM_M:
		_add(TURN_RISE * stealth_factor)


## Looking into a shop window (E on foot).
func calm(amount: float = 0.2) -> void:
	_add(-amount)


func _add(amount: float) -> void:
	if is_zero_approx(amount):
		return
	suspicion = clampf(suspicion + amount, 0.0, 1.0)
	suspicion_changed.emit(suspicion)
	if suspicion < 1.0:
		return
	if noticed_once:
		is_over = true
		failed.emit(&"exposed")
		return
	noticed_once = true
	suspicion = AFTER_NOTICED
	noticed.emit()

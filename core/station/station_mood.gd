class_name StationMood
extends RefCounted
## How the station feels, 0-100: treats, the gym, a night off, debt, ranks (partD "מצב רוח"). The officer system
## listens to mood_shifted and moves every officer's own mood by the same amount.

signal mood_changed(value: float)
## [param reason] is part of a text key: MOOD_REASON_<UPPER>.
signal mood_shifted(delta: float, reason: StringName)

const START: float = 60.0
const TREATS: Dictionary = {&"team_pizza": 5.0, &"team_pastries": 4.0}
const RANK_BONUS: Dictionary = {14: 5.0, 20: 10.0}
const ROOM_BONUS: Dictionary = {&"gym": 3.0}
const DEBT_PER_DAY: float = -1.0
## Below this the station shows it: officers complain on the radio.
const LOW: float = 35.0
const HIGH: float = 75.0
const KEEP_REASONS: int = 8

var value: float = START
## Newest first: {"delta", "reason", "day"}.
var reasons: Array[Dictionary] = []
## Treat id -> last day it was bought.
var treat_days: Dictionary = {}


func shift(delta: float, reason: StringName) -> void:
	if is_zero_approx(delta):
		return
	value = clampf(value + delta, 0.0, 100.0)
	reasons.push_front({"delta": delta, "reason": String(reason), "day": TimeWeather.day})
	if reasons.size() > KEEP_REASONS:
		reasons.resize(KEEP_REASONS)
	mood_shifted.emit(delta, reason)
	mood_changed.emit(value)


## True when the treat was already bought today.
func had_treat_today(item_id: StringName) -> bool:
	return StationData.i(treat_days.get(String(item_id), 0)) == TimeWeather.day


## Serves a bought treat.
func serve(item_id: StringName) -> void:
	if not TREATS.has(item_id) or had_treat_today(item_id):
		return
	treat_days[String(item_id)] = TimeWeather.day
	shift(StationData.f(TREATS[item_id]), item_id)


## Text key of the mood step: MOOD_LOW, MOOD_OK or MOOD_HIGH.
func get_step_key() -> String:
	if value < LOW:
		return "MOOD_LOW"
	return "MOOD_HIGH" if value >= HIGH else "MOOD_OK"


func get_state() -> Dictionary:
	return {"value": value, "reasons": reasons.duplicate(true), "treat_days": treat_days.duplicate()}


func apply_state(state: Dictionary) -> void:
	value = StationData.f(state.get("value", START))
	reasons.clear()
	for row: Variant in StationData.list(state.get("reasons", [])):
		reasons.append(StationData.dict(row).duplicate())
	treat_days = StationData.dict(state.get("treat_days", {})).duplicate()
	mood_changed.emit(value)

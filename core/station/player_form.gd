class_name PlayerForm
extends RefCounted
## How the player's body is: energy (sleep, a working day, the station's kitchen and gym) and training. Together with his
## rank they give the stamina he has for a chase on foot (partE 3.5, partD housing and gym). Data: player_form.json.

signal changed

const DATA_PATH: String = "res://data/station/player_form.json"
const FULL: float = 100.0
const MOST: float = 110.0

var energy: float = FULL
## Day of the last training (0 = never).
var trained_day: int = 0
## Set by the world link: he is inside the station, where energy comes back.
var at_station: bool = false

var _data: Dictionary = {}
var _last_h: float = -1.0


func _init() -> void:
	_data = StationData.read(DATA_PATH)


func get_value(key: String) -> float:
	return StationData.f(_data[key])


## Time went by. Outside the energy goes down slowly, in the station it comes back.
func tick(now_h: float) -> void:
	var hours: float = now_h - _last_h
	if _last_h >= 0.0 and hours > 0.0:
		var rate: float = get_value("energy_station_per_hour") * StationOps.rooms.get_energy_factor() if at_station else get_value("energy_per_hour")
		if rate < 0.0 or energy < get_sleep_energy():
			energy = clampf(energy + rate * hours, 0.0, MOST if rate < 0.0 else get_sleep_energy())
	_last_h = now_h


## How far a night's sleep fills the energy: 70 on the camp bed, 100 in a flat of his own, a little more in the good homes.
func get_sleep_energy() -> float:
	var home: Dictionary = StationOps.wardrobe.get_home_effects()
	return FULL * StationData.f(home.get("energy", 1.0)) + StationData.f(home.get("mood", 0.0))


func sleep() -> void:
	energy = maxf(energy, get_sleep_energy())
	changed.emit()


func has_trained_today() -> bool:
	return trained_day == TimeWeather.day


## Training needs the gym, once a day.
func can_train() -> bool:
	return StationOps.rooms.is_built(&"gym") and not has_trained_today()


## An hour in the gym. False when he cannot.
func train() -> bool:
	if not can_train():
		return false
	trained_day = TimeWeather.day
	changed.emit()
	return true


## The stamina he starts a chase with.
func get_max_stamina() -> float:
	var share: float = lerpf(get_value("least_share"), 1.0, energy / FULL)
	return get_value("stamina") * RankPerks.get_factor(&"stamina") * (get_value("training_factor") if has_trained_today() else 1.0) * share


func get_state() -> Dictionary:
	return {"energy": energy, "trained_day": trained_day}


func apply_state(state: Dictionary) -> void:
	energy = clampf(StationData.f(state.get("energy", FULL)), 0.0, MOST)
	trained_day = StationData.i(state.get("trained_day", 0))
	_last_h = -1.0
	changed.emit()

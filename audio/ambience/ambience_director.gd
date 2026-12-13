class_name AmbienceDirector
extends Node
## City ambience loops on the Ambience bus (AudioDirector owns one as its child "AmbienceDirector").
## Layers (AudioTuning.AMB_LAYER_PATHS): street_day, street_night, traffic, rain, wind, station. Their levels
## come from compute_layer_levels(facts) – time of day (TimeWeather.night_factor), rain, wind/fog, inside
## the station (street through the walls + a low-pass on the bus) or in a car. Levels fade; a layer that
## stays silent is stopped. Nothing plays outside the game world (menus, tests).

signal layers_changed(levels: Dictionary)

const USEC_PER_SECOND: float = 1000000.0

## Callable() -> Dictionary of facts (see compute_layer_levels). Empty = silence.
var facts_provider: Callable = Callable()

var _players: Dictionary = {}
var _level: Dictionary = {}
var _target: Dictionary = {}
var _silent_for: Dictionary = {}
var _update_left_s: float = 0.0
var _last_usec: int = 0
var _indoor_filter_on: bool = false


func _ready() -> void:
	for layer: StringName in AudioTuning.AMB_LAYER_PATHS.keys():
		_level[layer] = 0.0
		_target[layer] = 0.0
		_silent_for[layer] = 0.0
	_last_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var real_delta: float = float(now - _last_usec) / USEC_PER_SECOND
	_last_usec = now
	step(real_delta)


## One update of [param seconds] (called by _process; tests call it directly).
func step(seconds: float) -> void:
	_update_left_s -= seconds
	if _update_left_s <= 0.0:
		_update_left_s = AudioTuning.UPDATE_INTERVAL_S
		var facts: Dictionary = facts_provider.call() if facts_provider.is_valid() else {}
		var levels: Dictionary = compute_layer_levels(facts)
		if levels != _target:
			_target = levels
			layers_changed.emit(levels)
		_set_indoor_filter(bool(facts.get("in_station", false)) and bool(facts.get("in_world", false)))
	for layer: StringName in _target.keys():
		_level[layer] = move_toward(float(_level.get(layer, 0.0)), float(_target[layer]), AudioTuning.AMB_FADE_PER_S * seconds)
		_apply_layer(layer, seconds)


## Current level (0..1) of one layer.
func get_level(layer: StringName) -> float:
	return float(_level.get(layer, 0.0))


## True while a layer's player is playing.
func is_layer_playing(layer: StringName) -> bool:
	var player: AudioStreamPlayer = _players.get(layer) as AudioStreamPlayer
	return player != null and player.playing


## Layer levels 0..1 for facts {"in_world": bool, "night_factor": 0..1, "rain": 0..1, "wind": 0..1,
## "fog": 0..1, "in_station": bool, "in_vehicle": bool}.
static func compute_layer_levels(facts: Dictionary) -> Dictionary:
	var levels: Dictionary = {}
	for layer: StringName in AudioTuning.AMB_LAYER_PATHS.keys():
		levels[layer] = 0.0
	if not bool(facts.get("in_world", false)):
		return levels
	var night: float = clampf(float(facts.get("night_factor", 0.0)), 0.0, 1.0)
	var rain: float = clampf(float(facts.get("rain", 0.0)), 0.0, 1.0)
	var fog: float = clampf(float(facts.get("fog", 0.0)), 0.0, 1.0)
	var wind: float = clampf(float(facts.get("wind", 0.0)), 0.0, 1.0)
	var inside: bool = bool(facts.get("in_station", false))
	var outdoor: float = AudioTuning.AMB_INDOOR_OUTDOOR_FACTOR if inside else 1.0
	if bool(facts.get("in_vehicle", false)) and not inside:
		outdoor *= AudioTuning.AMB_VEHICLE_FACTOR
	var street: float = outdoor * (1.0 - AudioTuning.AMB_RAIN_MASKS_STREET * rain)
	levels[&"street_day"] = street * (1.0 - night)
	levels[&"street_night"] = street * night
	levels[&"traffic"] = outdoor * lerpf(1.0, AudioTuning.AMB_TRAFFIC_NIGHT_LEVEL, night)
	levels[&"rain"] = rain * (AudioTuning.AMB_RAIN_INDOOR_FACTOR if inside else 1.0)
	var storm: float = maxf(wind, maxf(rain * AudioTuning.AMB_WIND_FROM_RAIN, fog * AudioTuning.AMB_WIND_FROM_FOG))
	levels[&"wind"] = storm * outdoor
	levels[&"station"] = 1.0 if inside else 0.0
	return levels


func _apply_layer(layer: StringName, seconds: float) -> void:
	var level: float = float(_level[layer])
	var player: AudioStreamPlayer = _players.get(layer) as AudioStreamPlayer
	if level <= 0.0:
		if player != null and player.playing:
			_silent_for[layer] = float(_silent_for[layer]) + seconds
			if float(_silent_for[layer]) >= AudioTuning.STOP_SILENT_AFTER_S:
				player.stop()
		return
	_silent_for[layer] = 0.0
	if player == null:
		player = _make_player(layer)
		if player == null:
			return
	player.volume_db = linear_to_db(level) + float(AudioTuning.AMB_LAYER_GAIN_DB.get(layer, 0.0))
	if not player.playing:
		var length: float = player.stream.get_length()
		player.play(randf() * length if length > 0.0 else 0.0)


func _make_player(layer: StringName) -> AudioStreamPlayer:
	var path: String = str(AudioTuning.AMB_LAYER_PATHS[layer])
	if not ResourceLoader.exists(path):
		push_warning("AmbienceDirector: missing %s" % path)
		_level[layer] = 0.0
		_target[layer] = 0.0
		return null
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = "Amb_%s" % layer
	player.bus = Constants.BUS_AMBIENCE
	player.stream = load(path) as AudioStream
	add_child(player)
	_players[layer] = player
	return player


func _set_indoor_filter(on: bool) -> void:
	if on == _indoor_filter_on:
		return
	_indoor_filter_on = on
	var bus: int = AudioServer.get_bus_index(Constants.BUS_AMBIENCE)
	if bus < 0:
		return
	for i: int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectLowPassFilter:
			AudioServer.set_bus_effect_enabled(bus, i, on)

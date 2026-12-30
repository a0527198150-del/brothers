class_name VehicleAudio
extends Node3D
## Sounds of one car: V8 engine (4 rpm-band loops cross-faded and pitched by rpm), siren tones,
## horn / air horn, tire skid and doors. 3D players without doppler, on the Vehicles / Sirens buses.
## All WAVs are synthesized by tools/audio_synth/synth_vehicle_audio.py (original).

const ENGINE_PATHS: Array[String] = [
	"res://audio/sfx/engine_idle.wav", "res://audio/sfx/engine_low.wav",
	"res://audio/sfx/engine_mid.wav", "res://audio/sfx/engine_high.wav"]
## RPM each engine loop was rendered at (see the synth script).
const ENGINE_BAND_RPM: Array[float] = [800.0, 1800.0, 3200.0, 5200.0]
## Siren tone -> loop (index 0 = lights only: no sound).
const SIREN_PATHS: Array[String] = [
	"", "res://audio/sfx/siren_wail.wav", "res://audio/sfx/siren_yelp.wav",
	"res://audio/sfx/siren_hilo.wav", "res://audio/sfx/siren_rumbler.wav"]
const HORN_PATH: String = "res://audio/sfx/horn.wav"
const AIR_HORN_PATH: String = "res://audio/sfx/air_horn.wav"
const SKID_PATH: String = "res://audio/sfx/tire_skid.wav"
const DOOR_OPEN_PATH: String = "res://audio/sfx/car_door_open.wav"
const DOOR_CLOSE_PATH: String = "res://audio/sfx/car_door_close.wav"
const CRASH_PATH: String = "res://audio/sfx/car_crash.wav"
const BURST_PATH: String = "res://audio/sfx/tire_burst.wav"
const CRASH_UNIT_SIZE: float = 12.0
const SHORT_HORN_S: float = 0.45
const SILENT_DB: float = -80.0
const ENGINE_UNIT_SIZE: float = 7.0
const ENGINE_MAX_DISTANCE_M: float = 140.0
const ENGINE_BASE_DB: float = -4.0
const ENGINE_OFF_LOAD_DB: float = -5.0
const ENGINE_PITCH_MIN: float = 0.6
const ENGINE_PITCH_MAX: float = 1.7
const SIREN_UNIT_SIZE: float = 30.0
const SIREN_MAX_DISTANCE_M: float = 450.0
const SIREN_DB: float = -3.0
const HORN_UNIT_SIZE: float = 16.0
const HORN_MAX_DISTANCE_M: float = 250.0
const SKID_UNIT_SIZE: float = 10.0
const SKID_MAX_DISTANCE_M: float = 160.0
const SKID_MAX_DB: float = -3.0
const DOOR_UNIT_SIZE: float = 4.0
const VOLUME_SMOOTH: float = 12.0
## With this driver nothing is audible (headless runs): players keep a logical state only, so no
## playback is left in the AudioServer when a scripted run quits.
const SILENT_DRIVER: String = "Dummy"

var _engine: Array[AudioStreamPlayer3D] = []
var _engine_gain: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _siren: AudioStreamPlayer3D = null
var _siren_streams: Array[AudioStream] = []
var _horn: AudioStreamPlayer3D = null
var _air_horn: AudioStreamPlayer3D = null
var _skid: AudioStreamPlayer3D = null
var _door: AudioStreamPlayer3D = null
var _crash: AudioStreamPlayer3D = null
var _crash_stream: AudioStream = null
var _burst_stream: AudioStream = null
var _short_horn_s: float = 0.0
var _door_open: AudioStream = null
var _door_close: AudioStream = null
var _skid_level: float = 0.0
var _engine_running: bool = true
var _silent: bool = false
## Players that are "playing" while _silent.
var _logical: Dictionary = {}


func _ready() -> void:
	_silent = AudioServer.get_driver_name() == SILENT_DRIVER
	for path: String in ENGINE_PATHS:
		var player: AudioStreamPlayer3D = _make_player(path, Constants.BUS_VEHICLES, ENGINE_UNIT_SIZE, ENGINE_MAX_DISTANCE_M)
		player.volume_db = SILENT_DB
		_engine.append(player)
	for path: String in SIREN_PATHS:
		_siren_streams.append(_load(path) if not path.is_empty() else null)
	_siren = _make_player("", Constants.BUS_SIRENS, SIREN_UNIT_SIZE, SIREN_MAX_DISTANCE_M)
	_siren.volume_db = SIREN_DB
	_horn = _make_player(HORN_PATH, Constants.BUS_VEHICLES, HORN_UNIT_SIZE, HORN_MAX_DISTANCE_M)
	_air_horn = _make_player(AIR_HORN_PATH, Constants.BUS_SIRENS, HORN_UNIT_SIZE, HORN_MAX_DISTANCE_M)
	_skid = _make_player(SKID_PATH, Constants.BUS_VEHICLES, SKID_UNIT_SIZE, SKID_MAX_DISTANCE_M)
	_skid.volume_db = SILENT_DB
	_door = _make_player("", Constants.BUS_VEHICLES, DOOR_UNIT_SIZE, ENGINE_MAX_DISTANCE_M)
	_crash = _make_player("", Constants.BUS_VEHICLES, CRASH_UNIT_SIZE, HORN_MAX_DISTANCE_M)
	_crash_stream = _load(CRASH_PATH)
	_burst_stream = _load(BURST_PATH)
	_door_open = _load(DOOR_OPEN_PATH)
	_door_close = _load(DOOR_CLOSE_PATH)
	set_engine_running(true)


func _exit_tree() -> void:
	# Stop every playback while the tree still exists, so none is left in the AudioServer at exit.
	for child: Node in get_children():
		var player: AudioStreamPlayer3D = child as AudioStreamPlayer3D
		if player != null:
			_stop(player)


## Starts or stops the engine loops.
func set_engine_running(running: bool) -> void:
	_engine_running = running
	for player: AudioStreamPlayer3D in _engine:
		if player.stream == null:
			continue
		if running and not _is_playing(player):
			_play(player)
		elif not running:
			_stop(player)


## Cross-fades the rpm bands. [param on_load] = throttle pressed (louder, fuller).
func update_engine(rpm: float, on_load: bool, delta: float) -> void:
	if not _engine_running:
		return
	var weights: Array[float] = band_weights(rpm)
	var load_db: float = 0.0 if on_load else ENGINE_OFF_LOAD_DB
	var k: float = 1.0 - exp(-VOLUME_SMOOTH * delta)
	for i: int in _engine.size():
		_engine_gain[i] = lerpf(_engine_gain[i], weights[i], k)
		var player: AudioStreamPlayer3D = _engine[i]
		player.volume_db = SILENT_DB if _engine_gain[i] < 0.001 else linear_to_db(_engine_gain[i]) + ENGINE_BASE_DB + load_db
		player.pitch_scale = clampf(rpm / ENGINE_BAND_RPM[i], ENGINE_PITCH_MIN, ENGINE_PITCH_MAX)


## Equal-power weights of the four bands for [param rpm] (interpolated in log rpm).
static func band_weights(rpm: float) -> Array[float]:
	var w: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var count: int = ENGINE_BAND_RPM.size()
	if rpm <= ENGINE_BAND_RPM[0]:
		w[0] = 1.0
		return w
	if rpm >= ENGINE_BAND_RPM[count - 1]:
		w[count - 1] = 1.0
		return w
	for i: int in range(1, count):
		if rpm <= ENGINE_BAND_RPM[i]:
			var a: float = log(ENGINE_BAND_RPM[i - 1])
			var b: float = log(ENGINE_BAND_RPM[i])
			var t: float = (log(rpm) - a) / (b - a)
			w[i - 1] = cos(t * PI * 0.5)
			w[i] = sin(t * PI * 0.5)
			break
	return w


## Siren loop on/off with [param tone] (0 = lights only, silent).
func set_siren(on: bool, tone: int) -> void:
	var stream: AudioStream = null
	if on and tone > 0 and tone < _siren_streams.size():
		stream = _siren_streams[tone]
	if stream == null:
		_stop(_siren)
		return
	if _siren.stream != stream or not _is_playing(_siren):
		_siren.stream = stream
		_play(_siren)


func is_siren_playing() -> bool:
	return _is_playing(_siren)


## Stream of the siren player (null when silent / lights only).
func get_siren_stream() -> AudioStream:
	return _siren.stream if _is_playing(_siren) else null


func is_engine_playing() -> bool:
	return not _engine.is_empty() and _is_playing(_engine[0])


func set_horn(on: bool) -> void:
	if on and not _is_playing(_horn):
		_play(_horn)
	elif not on and _is_playing(_horn):
		_stop(_horn)


func is_horn_playing() -> bool:
	return _is_playing(_horn)


func play_air_horn() -> void:
	_play(_air_horn)


## One short honk of an AI driver.
func play_short_horn() -> void:
	_play(_horn)
	_short_horn_s = SHORT_HORN_S


func _process(delta: float) -> void:
	if _short_horn_s > 0.0:
		_short_horn_s -= delta
		if _short_horn_s <= 0.0:
			_stop(_horn)


## Crash sound; [param strength] 0..1.
func play_crash(strength: float) -> void:
	_crash.stream = _crash_stream
	_crash.volume_db = linear_to_db(clampf(strength, 0.05, 1.0))
	_crash.pitch_scale = lerpf(1.25, 0.85, clampf(strength, 0.0, 1.0))
	_play(_crash)


## A tyre goes.
func play_tire_burst() -> void:
	_crash.stream = _burst_stream
	_crash.volume_db = 0.0
	_crash.pitch_scale = 1.0
	_play(_crash)


## Tire squeal level 0..1 and speed factor (pitch).
func set_skid(amount: float, speed_kmh: float, delta: float) -> void:
	_skid_level = lerpf(_skid_level, clampf(amount, 0.0, 1.0), 1.0 - exp(-VOLUME_SMOOTH * delta))
	if _skid.stream == null:
		return
	if _skid_level < 0.02:
		if _is_playing(_skid):
			_stop(_skid)
		return
	if not _is_playing(_skid):
		_play(_skid)
	_skid.volume_db = linear_to_db(_skid_level) + SKID_MAX_DB
	_skid.pitch_scale = clampf(0.85 + speed_kmh / 300.0, 0.85, 1.2)


func play_door(opening: bool) -> void:
	_door.stream = _door_open if opening else _door_close
	if _door.stream != null:
		_play(_door)


func _play(player: AudioStreamPlayer3D) -> void:
	if player.stream == null:
		return
	if _silent:
		_logical[player] = true
	else:
		player.play()


func _stop(player: AudioStreamPlayer3D) -> void:
	_logical.erase(player)
	if player.playing:
		player.stop()


func _is_playing(player: AudioStreamPlayer3D) -> bool:
	return _logical.has(player) if _silent else player.playing


func _make_player(path: String, bus: StringName, unit_size: float, max_distance: float) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	if not path.is_empty():
		player.stream = _load(path)
	player.bus = bus
	player.unit_size = unit_size
	player.max_distance = max_distance
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(player)
	return player


func _load(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		push_warning("VehicleAudio: missing %s" % path)
		return null
	return load(path) as AudioStream

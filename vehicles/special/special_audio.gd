class_name SpecialAudio
extends Node3D
## Loops and one-shots of a boat, train, helicopter, drone or plane. Loops fade to a wanted level and pitch;
## nothing plays when it is silent. With the Dummy driver (headless) it keeps a logical state only, like
## VehicleAudio. Files: audio/special/ (tools/audio_synth/synth_marine_audio.py) and audio/sfx/.

const DIR: String = "res://audio/special/"
const SFX_DIR: String = "res://audio/sfx/"
const SILENT_DB: float = -80.0
const FADE_RATE: float = 6.0
const SILENT_DRIVER: String = "Dummy"
const QUIET: float = 0.004

var _players: Dictionary[StringName, AudioStreamPlayer3D] = {}
var _wanted: Dictionary[StringName, float] = {}
var _level: Dictionary[StringName, float] = {}
var _base_db: Dictionary[StringName, float] = {}
var _logical: Dictionary[StringName, bool] = {}
var _played: Dictionary[StringName, int] = {}
var _silent: bool = false


func _init() -> void:
	name = "Audio"


func _ready() -> void:
	_silent = AudioServer.get_driver_name() == SILENT_DRIVER


func _exit_tree() -> void:
	for p: AudioStreamPlayer3D in _players.values():
		if p.playing:
			p.stop()


## Declares a sound. [param file] = name in audio/special/ (or a full path).
func add_sound(id: StringName, file: String, bus: StringName, unit_size: float, max_distance: float, base_db: float = 0.0) -> void:
	var path: String = file if file.begins_with("res://") else DIR + file + ".wav"
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.name = String(id)
	if ResourceLoader.exists(path):
		p.stream = load(path) as AudioStream
	else:
		push_warning("SpecialAudio: missing %s" % path)
	p.bus = bus
	p.unit_size = unit_size
	p.max_distance = max_distance
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	p.volume_db = SILENT_DB
	add_child(p)
	_players[id] = p
	_wanted[id] = 0.0
	_level[id] = 0.0
	_base_db[id] = base_db


## Wanted level (0..1) and pitch of a loop.
func set_loop(id: StringName, level: float, pitch: float = 1.0) -> void:
	if not _players.has(id):
		return
	_wanted[id] = clampf(level, 0.0, 1.0)
	_players[id].pitch_scale = clampf(pitch, 0.3, 3.0)


## Plays a one-shot.
func play(id: StringName, pitch: float = 1.0, volume: float = 1.0) -> void:
	if not _players.has(id):
		return
	_played[id] = int(_played.get(id, 0)) + 1
	var p: AudioStreamPlayer3D = _players[id]
	p.pitch_scale = clampf(pitch, 0.3, 3.0)
	p.volume_db = _base_db[id] + linear_to_db(clampf(volume, 0.001, 1.0))
	if not _silent and p.stream != null and p.is_inside_tree():
		p.play()


func set_position_of(id: StringName, at: Vector3) -> void:
	if _players.has(id):
		_players[id].position = at


func is_on(id: StringName) -> bool:
	return _logical.get(id, false)


## How often a one-shot was played (tests).
func get_play_count(id: StringName) -> int:
	return int(_played.get(id, 0))


func get_level(id: StringName) -> float:
	return float(_level.get(id, 0.0))


func _process(delta: float) -> void:
	var k: float = 1.0 - exp(-FADE_RATE * delta)
	for id: StringName in _wanted.keys():
		var wanted: float = _wanted[id]
		var level: float = _level[id]
		if wanted == 0.0 and level == 0.0:
			continue
		level = lerpf(level, wanted, k)
		if wanted == 0.0 and level < QUIET:
			level = 0.0
		_level[id] = level
		var p: AudioStreamPlayer3D = _players[id]
		if level <= 0.0:
			_logical[id] = false
			if p.playing:
				p.stop()
			continue
		p.volume_db = _base_db[id] + linear_to_db(level)
		_logical[id] = true
		if not _silent and not p.playing and p.stream != null:
			p.play()

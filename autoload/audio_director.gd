extends Node
## AudioDirector (autoload): audio buses, radio playback, music ducking and the VoiceBank hook.
##
## Buses (created at startup if missing, all sending to Master – names in Constants.AUDIO_BUS_NAMES):
##   Master (hard limiter), Music, SFX, Vehicles, Sirens, Ambience,
##   Radio (high-pass ~300 Hz, low-pass ~3000 Hz, light overdrive, compressor),
##   Phone (narrower band-pass, compressor, no static), Voice, Monitors, UI.
## Ducking: while anything plays on Radio, Phone or Voice, the Music bus drops by Constants.MUSIC_DUCK_DB.
##
## Radio playback: play_radio_wav(path) loads a WAV from disk at runtime (AudioStreamWAV.load_from_file,
## verified in Godot 4.7.2) and plays it on the Radio bus. Lines are queued, never on top of each other.
## If res://audio/radio/radio_open.wav and radio_close.wav exist, each line is wrapped in click ... kshhh.
##
## VoiceBank hook (the voice agent writes it; NOT part of this file): if Constants.VOICE_BANK_SCRIPT_PATH
## exists it is instanced as child "VoiceBank" at startup (or call attach_voice_bank(node)). Expected API:
##   func get_wav_path(line_id: StringName) -> String   # "" if no file yet
##   signal progress_changed(done: int, total: int)     # optional, re-emitted as voice_progress
##   signal status_changed(status: StringName)          # optional, re-emitted as voice_status_changed
## Status values used so far: &"unknown", &"no_bank", &"preparing", &"ready", &"no_hebrew_voice",
## &"failed", &"not_windows".

signal radio_playback_started(path: String)
signal radio_playback_finished(path: String)
signal voice_progress(done: int, total: int)
signal voice_status_changed(status: StringName)
signal voice_bank_attached

## Volume of one settings group changed (0..1 linear).
signal volume_changed(group: StringName, linear: float)

var voice_bank: Node = null
var voice_status: StringName = &"unknown"
## Current Music ducking offset in dB (0 = no ducking).
var duck_db: float = 0.0

var _radio_player: AudioStreamPlayer = null
## Queue entries: {"stream": AudioStream, "pitch": float, "path": String} ("path" empty for click/kshhh).
var _radio_queue: Array[Dictionary] = []
var _current_radio_path: String = ""
var _speech_hold: float = 0.0
## Bus name -> linear volume chosen in the settings.
var _user_volume: Dictionary = {}
## Bus name -> AudioStreamPlayer for play_wav_on_bus().
var _bus_players: Dictionary = {}


func _ready() -> void:
	ensure_buses()
	_radio_player = AudioStreamPlayer.new()
	_radio_player.name = "RadioPlayer"
	_radio_player.bus = Constants.BUS_RADIO
	add_child(_radio_player)
	_radio_player.finished.connect(_on_radio_player_finished)
	_try_attach_voice_bank()


func _process(delta: float) -> void:
	_update_ducking(delta)


## Creates every bus of Constants.AUDIO_BUS_NAMES that does not exist yet (with its effects).
## Returns the number of buses created.
func ensure_buses() -> int:
	var created: int = 0
	for bus_name: StringName in Constants.AUDIO_BUS_NAMES:
		var index: int = AudioServer.get_bus_index(bus_name)
		if index == -1:
			AudioServer.add_bus()
			index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, Constants.BUS_MASTER)
			created += 1
		if AudioServer.get_bus_effect_count(index) == 0:
			_add_default_effects(bus_name, index)
	return created


## Plays a WAV file from disk (user://, res:// raw file or absolute path) on the Radio bus.
## Queued after any line already playing. Returns false if the file is missing or not a valid WAV.
func play_radio_wav(path: String, pitch_scale: float = 1.0) -> bool:
	var stream: AudioStreamWAV = load_wav(path)
	if stream == null:
		return false
	var open_sfx: AudioStream = _load_optional_sfx(Constants.RADIO_OPEN_SFX_PATH)
	if open_sfx != null:
		_radio_queue.append({"stream": open_sfx, "pitch": 1.0, "path": ""})
	_radio_queue.append({"stream": stream, "pitch": pitch_scale, "path": path})
	var close_sfx: AudioStream = _load_optional_sfx(Constants.RADIO_CLOSE_SFX_PATH)
	if close_sfx != null:
		_radio_queue.append({"stream": close_sfx, "pitch": 1.0, "path": ""})
	if not _radio_player.playing:
		_play_next_radio()
	return true


## Plays an already loaded stream on the Radio bus (no click/kshhh), queued like play_radio_wav.
func play_radio_stream(stream: AudioStream, pitch_scale: float = 1.0) -> void:
	if stream == null:
		return
	_radio_queue.append({"stream": stream, "pitch": pitch_scale, "path": ""})
	if not _radio_player.playing:
		_play_next_radio()


## Plays a WAV file from disk on another bus (Phone, Voice, Monitors...). Not queued: replaces what that
## bus player was playing. Returns false if the file is missing or not a valid WAV.
func play_wav_on_bus(path: String, bus: StringName, pitch_scale: float = 1.0) -> bool:
	if bus == Constants.BUS_RADIO:
		return play_radio_wav(path, pitch_scale)
	var stream: AudioStreamWAV = load_wav(path)
	if stream == null:
		return false
	var player: AudioStreamPlayer = _get_bus_player(bus)
	player.stream = stream
	player.pitch_scale = pitch_scale
	player.play()
	return true


## Plays a voice line from the VoiceBank (subtitles are the caller's job). Returns false when there is no
## VoiceBank or no WAV for this line yet – then show the subtitle with radio sounds only.
func play_voice_line(line_id: StringName, bus: StringName = Constants.BUS_RADIO, pitch_scale: float = 1.0) -> bool:
	if voice_bank == null or not voice_bank.has_method(&"get_wav_path"):
		return false
	var path: String = str(voice_bank.call(&"get_wav_path", line_id))
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	return play_wav_on_bus(path, bus, pitch_scale)


## Stops the radio line that is playing and clears the queue.
func stop_radio() -> void:
	_radio_queue.clear()
	_current_radio_path = ""
	if _radio_player != null:
		_radio_player.stop()


## True while a radio line (or its click/kshhh) is playing or queued.
func is_radio_busy() -> bool:
	return _radio_player.playing or not _radio_queue.is_empty()


## Loads a WAV from disk at runtime. Returns null (with a warning) if it is missing or invalid.
func load_wav(path: String) -> AudioStreamWAV:
	if path.is_empty() or not FileAccess.file_exists(path):
		push_warning("AudioDirector: WAV not found: %s" % path)
		return null
	var stream: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
	if stream == null or stream.get_length() <= 0.0:
		push_warning("AudioDirector: not a valid WAV: %s" % path)
		return null
	return stream


## Sets the volume (0..1 linear) of one bus as chosen in the settings. Music keeps its ducking on top.
func set_bus_volume_linear(bus: StringName, linear: float) -> void:
	_user_volume[bus] = clampf(linear, 0.0, 1.0)
	_apply_bus_volume(bus)


## Returns the settings volume (0..1 linear) of one bus.
func get_bus_volume_linear(bus: StringName) -> float:
	var linear: float = _user_volume.get(bus, 1.0)
	return linear


## Sets a settings volume group (see Constants.VOLUME_GROUP_BUSES: master, music, effects, sirens,
## radio_voice, ambience) to [param linear] 0..1.
func set_volume_group(group: StringName, linear: float) -> void:
	var buses: Array = Constants.VOLUME_GROUP_BUSES.get(group, [])
	for bus: StringName in buses:
		set_bus_volume_linear(bus, linear)
	volume_changed.emit(group, clampf(linear, 0.0, 1.0))


## Attaches a VoiceBank node (adds it as child "VoiceBank" if it has no parent) and connects its signals.
func attach_voice_bank(bank: Node) -> void:
	if bank == null:
		return
	if voice_bank != null and voice_bank != bank:
		voice_bank.queue_free()
	voice_bank = bank
	if bank.get_parent() == null:
		bank.name = "VoiceBank"
		add_child(bank)
	if bank.has_signal(&"progress_changed") and not bank.is_connected(&"progress_changed", _on_voice_bank_progress):
		bank.connect(&"progress_changed", _on_voice_bank_progress)
	if bank.has_signal(&"status_changed") and not bank.is_connected(&"status_changed", _on_voice_bank_status):
		bank.connect(&"status_changed", _on_voice_bank_status)
	voice_bank_attached.emit()


## Sets voice_status and emits voice_status_changed (also used by the VoiceBank through its signal).
func set_voice_status(status: StringName) -> void:
	if status == voice_status:
		return
	voice_status = status
	voice_status_changed.emit(status)


func _try_attach_voice_bank() -> void:
	if voice_bank != null:
		return
	if not ResourceLoader.exists(Constants.VOICE_BANK_SCRIPT_PATH):
		set_voice_status(&"no_bank")
		return
	var bank_script: GDScript = load(Constants.VOICE_BANK_SCRIPT_PATH) as GDScript
	if bank_script == null or not bank_script.can_instantiate():
		push_warning("AudioDirector: VoiceBank script cannot be instanced: %s" % Constants.VOICE_BANK_SCRIPT_PATH)
		set_voice_status(&"no_bank")
		return
	var instance: Object = bank_script.new()
	var bank: Node = instance as Node
	if bank == null:
		push_warning("AudioDirector: VoiceBank script must extend Node: %s" % Constants.VOICE_BANK_SCRIPT_PATH)
		set_voice_status(&"no_bank")
		return
	attach_voice_bank(bank)


func _add_default_effects(bus_name: StringName, index: int) -> void:
	match bus_name:
		Constants.BUS_MASTER:
			var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
			limiter.ceiling_db = Constants.MASTER_LIMITER_CEILING_DB
			AudioServer.add_bus_effect(index, limiter)
		Constants.BUS_RADIO:
			AudioServer.add_bus_effect(index, _make_filter(AudioEffectHighPassFilter.new(), Constants.RADIO_HIGHPASS_HZ))
			AudioServer.add_bus_effect(index, _make_filter(AudioEffectLowPassFilter.new(), Constants.RADIO_LOWPASS_HZ))
			var distortion: AudioEffectDistortion = AudioEffectDistortion.new()
			distortion.mode = AudioEffectDistortion.MODE_OVERDRIVE
			distortion.drive = Constants.RADIO_DISTORTION_DRIVE
			distortion.post_gain = Constants.RADIO_DISTORTION_POST_GAIN_DB
			AudioServer.add_bus_effect(index, distortion)
			AudioServer.add_bus_effect(index, _make_compressor())
		Constants.BUS_PHONE:
			AudioServer.add_bus_effect(index, _make_filter(AudioEffectHighPassFilter.new(), Constants.PHONE_HIGHPASS_HZ))
			AudioServer.add_bus_effect(index, _make_filter(AudioEffectLowPassFilter.new(), Constants.PHONE_LOWPASS_HZ))
			AudioServer.add_bus_effect(index, _make_compressor())


func _make_filter(filter: AudioEffectFilter, cutoff_hz: float) -> AudioEffectFilter:
	filter.cutoff_hz = cutoff_hz
	filter.db = AudioEffectFilter.FILTER_12DB
	return filter


func _make_compressor() -> AudioEffectCompressor:
	var compressor: AudioEffectCompressor = AudioEffectCompressor.new()
	compressor.threshold = Constants.RADIO_COMPRESSOR_THRESHOLD_DB
	compressor.ratio = Constants.RADIO_COMPRESSOR_RATIO
	compressor.gain = Constants.RADIO_COMPRESSOR_GAIN_DB
	return compressor


func _load_optional_sfx(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


func _play_next_radio() -> void:
	if _radio_queue.is_empty():
		_current_radio_path = ""
		return
	var entry: Dictionary = _radio_queue.pop_front()
	_current_radio_path = entry["path"]
	_radio_player.stream = entry["stream"]
	_radio_player.pitch_scale = entry["pitch"]
	_radio_player.play()
	if not _current_radio_path.is_empty():
		radio_playback_started.emit(_current_radio_path)


func _on_radio_player_finished() -> void:
	if not _current_radio_path.is_empty():
		radio_playback_finished.emit(_current_radio_path)
	_play_next_radio()


func _get_bus_player(bus: StringName) -> AudioStreamPlayer:
	if _bus_players.has(bus):
		return _bus_players[bus]
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = "Player_%s" % bus
	player.bus = bus
	add_child(player)
	_bus_players[bus] = player
	return player


func _is_speech_active() -> bool:
	if _radio_player != null and _radio_player.playing:
		return true
	for bus: StringName in Constants.SPEECH_BUSES:
		var index: int = AudioServer.get_bus_index(bus)
		if index == -1:
			continue
		var peak: float = maxf(AudioServer.get_bus_peak_volume_left_db(index, 0),
				AudioServer.get_bus_peak_volume_right_db(index, 0))
		if peak > Constants.SPEECH_DETECT_THRESHOLD_DB:
			return true
	return false


func _update_ducking(delta: float) -> void:
	if _is_speech_active():
		_speech_hold = Constants.MUSIC_DUCK_HOLD_S
	else:
		_speech_hold = maxf(_speech_hold - delta, 0.0)
	var target: float = Constants.MUSIC_DUCK_DB if _speech_hold > 0.0 else 0.0
	if is_equal_approx(duck_db, target):
		return
	var seconds: float = Constants.MUSIC_DUCK_ATTACK_S if target < duck_db else Constants.MUSIC_DUCK_RELEASE_S
	duck_db = move_toward(duck_db, target, absf(Constants.MUSIC_DUCK_DB) * delta / seconds)
	_apply_bus_volume(Constants.BUS_MUSIC)


func _apply_bus_volume(bus: StringName) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index == -1:
		return
	var linear: float = get_bus_volume_linear(bus)
	AudioServer.set_bus_mute(index, linear <= 0.0)
	if linear <= 0.0:
		return
	var volume_db: float = linear_to_db(linear)
	if bus == Constants.BUS_MUSIC:
		volume_db += duck_db
	AudioServer.set_bus_volume_db(index, volume_db)


func _on_voice_bank_progress(done: int, total: int) -> void:
	voice_progress.emit(done, total)


func _on_voice_bank_status(status: StringName) -> void:
	set_voice_status(status)

extends Node
## AudioDirector (autoload): audio buses, radio playback, music ducking, the VoiceBank, the music and the
## ambience.
##
## Buses (created at startup if missing, all sending to Master – names in Constants.AUDIO_BUS_NAMES):
##   Master (hard limiter), Music, SFX, Vehicles, Sirens, Ambience (+ a low-pass used inside the station),
##   Radio (high-pass ~300 Hz, low-pass ~3000 Hz, light overdrive, compressor),
##   Phone (narrower band-pass, compressor, no static), Voice, Monitors, UI.
## Ducking: while anything plays on Radio, Phone or Voice, the Music bus drops by Constants.MUSIC_DUCK_DB.
##
## Radio playback: play_radio_wav(path) loads a WAV from disk at runtime (AudioStreamWAV.load_from_file,
## verified in Godot 4.7.2) and plays it on the Radio bus, wrapped in click (radio_open.wav) ... kshhh
## (radio_close.wav). Lines are queued, never on top of each other. Phone and Voice lines have their own
## queues (play_voice_line); play_wav_on_bus stays a direct "replace" player.
##
## VoiceBank (CLAUDE.md §7.10, tools/voice/voice_bank.gd, child "VoiceBank"): play_voice_line(line_id) plays
## the WAV made on this computer with the speaker's pitch (voice_profiles.json); spy lines play a short
## wordless beep until the spy voice passed the ear test. The production job starts after the automatic
## setup (notify_auto_setup_finished), when the game world is ready (notify_game_world_ready) or, on the
## first run, VOICE_FIRST_RUN_GRACE_S seconds after boot; at boot if voices were made before. It stops while
## the benchmark or the voice test is open (VOICE_HOLD_SCENES) and goes on afterwards; it runs again in
## the background when the speech speed changes; never when the voices are switched off (settings
## "audio/voices"). One retry per session after a failure.
## Status values: &"unknown", &"no_bank", &"preparing", &"ready", &"no_hebrew_voice", &"failed",
## &"not_windows", &"disabled".
##
## Music (audio/music/music_director.gd, child "MusicDirector") and ambience
## (audio/ambience/ambience_director.gd, child "AmbienceDirector") read collect_music_facts() /
## collect_ambience_facts(): TimeWeather, MissionManager, RadioSystem and the facts the game world link
## (audio/world/audio_world_link.tscn, a GameWorld extension) pushes with set_world_fact().

signal radio_playback_started(path: String)
signal radio_playback_finished(path: String)
signal voice_progress(done: int, total: int)
signal voice_status_changed(status: StringName)
signal voice_bank_attached

## Volume of one settings group changed (0..1 linear).
signal volume_changed(group: StringName, linear: float)
## The music moved to another state (MusicDirector.STATE_*).
signal music_state_changed(state: StringName)

const STATUS_DISABLED: StringName = &"disabled"
## Failed production jobs after which the VoiceBank is not started again this session.
const VOICE_GENERATION_MAX_FAILURES: int = 2
const SETTINGS_KEY_VOICES: String = "voices"
const SETTINGS_KEY_MUSIC_MODE: String = "music_mode"
const SETTINGS_KEY_SPEECH_SPEED: String = "speech_speed"
const MSEC_PER_SECOND: float = 1000.0
## Scenes that need the computer (or the VoiceBank) for themselves: a running production job stops when one
## opens and goes on when it closes.
const VOICE_HOLD_SCENES: Array[String] = [Constants.BENCHMARK_SCENE_PATH, Constants.VOICE_TEST_SCENE_PATH]
## How often the voice job is checked (pending requests, hold scenes), seconds.
const VOICE_CHECK_INTERVAL_S: float = 1.0
## First run while the automatic setup does not exist yet: the voice job may start after this many seconds
## outside the hold scenes, even if the game world was not opened (notify_* start it sooner).
const VOICE_FIRST_RUN_GRACE_S: float = 20.0
## The game world's group (docs/AGENT_BRIEF.md, "The game world contract") and the audio extension.
const WORLD_GROUP: StringName = &"game_world"
const WORLD_LINK_GROUP: StringName = &"audio_world_link"
const WORLD_LINK_SCENE_PATH: String = "res://audio/world/audio_world_link.tscn"
## Checks in a row that must see a world without the audio extension before the fallback adds one.
const WORLD_LINK_WAIT_CHECKS: int = 2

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
## The music and the ambience (children, created in _ready).
var music: MusicDirector = null
var ambience: AmbienceDirector = null
## Settings "audio/voices": false = subtitles only, nothing is made.
var voices_enabled: bool = true
## Settings "audio/music_mode" (AudioTuning.MUSIC_MODE_*).
var music_mode: int = AudioTuning.MUSIC_MODE_ALL
## Facts pushed by the game world link: in_world, in_station, in_vehicle, siren_on, speed_kmh.
var world_facts: Dictionary = {}
## source -> {"level": MusicDirector.INTENSITY_*, "until_ms": int} (set_music_hint).
var _music_hints: Dictionary = {}
var _voice_generation_allowed: bool = false
var _voice_generation_pending: bool = false
var _voice_failures: int = 0
var _voice_no_hebrew: bool = false
var _voice_check_left_s: float = VOICE_CHECK_INTERVAL_S
var _first_run_grace_left_s: float = VOICE_FIRST_RUN_GRACE_S
var _world_without_link_checks: int = 0
## Bus name -> AudioStreamPlayer / queue for Phone and Voice lines.
var _speech_players: Dictionary = {}
var _speech_queues: Dictionary = {}
var _settings_connected: bool = false


func _ready() -> void:
	ensure_buses()
	_radio_player = AudioStreamPlayer.new()
	_radio_player.name = "RadioPlayer"
	_radio_player.bus = Constants.BUS_RADIO
	add_child(_radio_player)
	_radio_player.finished.connect(_on_radio_player_finished)
	_try_attach_voice_bank()
	_create_directors()
	_connect_settings.call_deferred()
	_connect_game_signals.call_deferred()
	get_tree().node_added.connect(_on_node_added)


func _process(delta: float) -> void:
	_update_ducking(delta)
	_voice_check_left_s -= delta
	if _voice_check_left_s <= 0.0:
		_voice_check_left_s = VOICE_CHECK_INTERVAL_S
		check_voice_generation(VOICE_CHECK_INTERVAL_S, _is_voice_hold_scene())
		check_world_link()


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
## VoiceBank, the voices are off or there is no WAV for this line yet – then show the subtitle with radio
## sounds only. A spy line whose voice did not pass the ear test plays a short wordless beep (true).
## [param pitch_scale] 1.0 means "the speaker's own pitch" (voice_profiles.json); another value wins.
## Radio lines go through the radio queue (click ... kshhh); Phone and Voice lines have their own queues.
## A subtitle recorded once per speaker (the partners' reports) plays the line of the unit whose radio
## message this is (RadioSystem.current_message), since RadioSystem picks lines by subtitle key only.
func play_voice_line(line_id: StringName, bus: StringName = Constants.BUS_RADIO, pitch_scale: float = 1.0) -> bool:
	var bank: VoiceBank = voice_bank as VoiceBank
	var message: Dictionary = _radio_message_playing(line_id)
	if bank != null and not message.is_empty() and bank.has_speaker_lines(str(message.get("text_key", ""))):
		line_id = bank.get_line_id_for_key(str(message["text_key"]), StringName(str(message.get("speaker_id", ""))))
	return _play_line(line_id, bus, pitch_scale)


## Plays what [param speaker] says for a subtitle key: his own line when the subtitle is recorded once per
## speaker, else the line for every other unit or the key's line (see play_voice_line). False if none.
func play_voice_for_speaker(text_key: String, speaker: StringName, bus: StringName = Constants.BUS_RADIO, pitch_scale: float = 1.0) -> bool:
	var bank: VoiceBank = voice_bank as VoiceBank
	if bank == null:
		return false
	return _play_line(bank.get_line_id_for_key(text_key, speaker), bus, pitch_scale)


func _play_line(line_id: StringName, bus: StringName, pitch_scale: float) -> bool:
	if line_id == &"" or voice_bank == null or not voice_bank.has_method(&"get_wav_path") or not voices_enabled:
		return false
	var bank: VoiceBank = voice_bank as VoiceBank
	if bank != null and bank.is_spy_line(line_id) and not bank.is_spy_voice_approved():
		return play_spy_beep(bus)
	var path: String = str(voice_bank.call(&"get_wav_path", line_id))
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var pitch: float = pitch_scale
	if bank != null and is_equal_approx(pitch_scale, 1.0):
		pitch = bank.get_line_pitch(line_id)
	if bus == Constants.BUS_RADIO:
		return play_radio_wav(path, pitch)
	return queue_speech_wav(path, bus, pitch)


## Plays the voice line of a subtitle key (see play_voice_line). False if the key has no voice line.
func play_voice_for_key(text_key: String, bus: StringName = Constants.BUS_VOICE, pitch_scale: float = 1.0) -> bool:
	var bank: VoiceBank = voice_bank as VoiceBank
	if bank == null:
		return false
	return _play_line(bank.get_line_id_for_key(text_key), bus, pitch_scale)


## RadioSystem's message that is playing [param line_id] right now, {} if none.
func _radio_message_playing(line_id: StringName) -> Dictionary:
	if not is_instance_valid(RadioSystem):
		return {}
	var message: Dictionary = RadioSystem.current_message
	if message.is_empty() or StringName(str(message.get("line_id", ""))) != line_id:
		return {}
	return message


## The short wordless radio beep that stands in for a spy's voice (§7.10). Queued on [param bus].
func play_spy_beep(bus: StringName = Constants.BUS_RADIO) -> bool:
	var beep: AudioStream = _load_optional_sfx(AudioTuning.RADIO_BEEP_PATH)
	if beep == null:
		return false
	if bus == Constants.BUS_RADIO:
		play_radio_stream(beep)
		return true
	_enqueue_speech(bus, {"stream": beep, "pitch": 1.0, "path": ""})
	return true


## Queues a WAV from disk on the Phone or Voice bus (one after the other, like the radio). Returns false if
## the file is missing or invalid.
func queue_speech_wav(path: String, bus: StringName, pitch_scale: float = 1.0) -> bool:
	if bus == Constants.BUS_RADIO:
		return play_radio_wav(path, pitch_scale)
	var stream: AudioStreamWAV = load_wav(path)
	if stream == null:
		return false
	_enqueue_speech(bus, {"stream": stream, "pitch": pitch_scale, "path": path})
	return true


## True while a line plays or waits on [param bus] (Radio, Phone or Voice).
func is_speech_busy(bus: StringName) -> bool:
	if bus == Constants.BUS_RADIO:
		return is_radio_busy()
	var player: AudioStreamPlayer = _speech_players.get(bus) as AudioStreamPlayer
	var queue: Array = _speech_queues.get(bus, [])
	return (player != null and player.playing) or not queue.is_empty()


## Stops the Phone and Voice queues (the radio has stop_radio).
func stop_speech() -> void:
	for bus: Variant in _speech_queues.keys():
		(_speech_queues[bus] as Array).clear()
	for bus: Variant in _speech_players.keys():
		(_speech_players[bus] as AudioStreamPlayer).stop()


# --- voice generation -------------------------------------------------------------------------------------

## The automatic setup (first-run benchmark) finished: the voice lines may be made now (§7.10).
func notify_auto_setup_finished() -> void:
	_voice_generation_allowed = true
	request_voice_generation()


## The game world is running (the world link calls it): first-run generation may start.
func notify_game_world_ready() -> void:
	_voice_generation_allowed = true
	request_voice_generation()


## Starts the VoiceBank production job for missing or changed lines, if allowed now. Returns true if a job
## started. While a job runs (or the benchmark runs) the request waits and runs when it can.
func request_voice_generation() -> bool:
	var bank: VoiceBank = voice_bank as VoiceBank
	if bank == null or not voices_enabled or not _voice_generation_allowed or _voice_no_hebrew:
		return false
	if not bank.is_supported() or _voice_failures >= VOICE_GENERATION_MAX_FAILURES:
		return false
	if bank.is_busy() or _is_voice_hold_scene():
		_voice_generation_pending = true
		return false
	_voice_generation_pending = false
	return bank.start_generation()


## The periodic voice-job check (every VOICE_CHECK_INTERVAL_S; tests call it directly). [param hold]: a hold
## scene (benchmark, voice test) is open – a running production job stops and waits. Otherwise a waiting
## request starts, and on the first run the grace period counts down (VOICE_FIRST_RUN_GRACE_S).
func check_voice_generation(seconds: float, hold: bool) -> void:
	var bank: VoiceBank = voice_bank as VoiceBank
	if bank == null or not bank.is_supported():
		return
	if hold:
		pause_voice_generation()
		return
	if not _voice_generation_allowed and voices_enabled:
		_first_run_grace_left_s -= seconds
		if _first_run_grace_left_s <= 0.0:
			_voice_generation_allowed = true
			_voice_generation_pending = true
	if _voice_generation_pending and not bank.is_busy():
		request_voice_generation()


## Fallback for the game world contract: when a world (group "game_world") runs without the audio extension
## (data/world/game_world_extensions.tres does not list audio_world_link.tscn) for WORLD_LINK_WAIT_CHECKS
## checks in a row, the extension is added to it. Returns the link it added, or null.
func check_world_link() -> Node:
	var world: Node = get_tree().get_first_node_in_group(WORLD_GROUP) if is_inside_tree() else null
	if world == null or get_tree().get_first_node_in_group(WORLD_LINK_GROUP) != null:
		_world_without_link_checks = 0
		return null
	_world_without_link_checks += 1
	if _world_without_link_checks < WORLD_LINK_WAIT_CHECKS:
		return null
	_world_without_link_checks = 0
	return attach_world_link(world)


## Adds the audio extension (AudioWorldLink) to [param world] and binds it. Returns it (null on error).
func attach_world_link(world: Node) -> Node:
	var packed: PackedScene = load(WORLD_LINK_SCENE_PATH) as PackedScene
	if packed == null or world == null:
		return null
	var link: Node = packed.instantiate()
	world.add_child(link)
	link.call(&"bind_world", world)
	return link


## Stops a running production job until the next check outside a hold scene (lines made so far stay).
## Returns true if a job was stopped.
func pause_voice_generation() -> bool:
	var bank: VoiceBank = voice_bank as VoiceBank
	if bank == null or bank.get_job_kind() != VoiceBank.JOB_GENERATE:
		return false
	_voice_generation_pending = true
	return bank.stop_generation()


## Regenerates every voice line from scratch in the background (settings button). False if it cannot.
func regenerate_voices() -> bool:
	var bank: VoiceBank = voice_bank as VoiceBank
	if bank == null or bank.is_busy():
		return false
	bank.forget_all()
	_voice_failures = 0
	_voice_no_hebrew = false
	_voice_generation_allowed = true
	return request_voice_generation()


## Voice lines made so far: Vector2i(done, total); (0, 0) when there is no VoiceBank or not on Windows.
func get_voice_progress() -> Vector2i:
	var bank: VoiceBank = voice_bank as VoiceBank
	if bank == null or not bank.is_supported():
		return Vector2i.ZERO
	var counts: Dictionary = bank.count_ready_lines()
	return Vector2i(int(counts["done"]), int(counts["total"]))


## Applies the settings "audio/voices" (true = voices on).
func set_voices_enabled(enabled: bool) -> void:
	voices_enabled = enabled
	var bank: VoiceBank = voice_bank as VoiceBank
	if not enabled:
		set_voice_status(STATUS_DISABLED)
		return
	if bank != null:
		set_voice_status(bank.refresh_status())
		request_voice_generation()


## Applies a speech-speed factor (GameSettings.SPEECH_SPEED_FACTORS): changed lines are made again.
func set_speech_speed_factor(factor: float) -> void:
	var bank: VoiceBank = voice_bank as VoiceBank
	if bank == null or is_equal_approx(bank.speech_speed_factor, factor):
		return
	bank.speech_speed_factor = factor
	request_voice_generation()


# --- music and ambience -----------------------------------------------------------------------------------

## A fact about the game world (the world link pushes them): in_world, in_station, in_vehicle, siren_on,
## speed_kmh.
func set_world_fact(key: StringName, value: Variant) -> void:
	world_facts[key] = value


## Another system asks for musical intensity: [param level] MusicDirector.INTENSITY_TENSION / _CHASE, or
## &"" / INTENSITY_NONE to clear. Lasts until cleared, at most AudioTuning.HINT_TIMEOUT_S.
func set_music_hint(source: StringName, level: StringName) -> void:
	if level == &"" or level == MusicDirector.INTENSITY_NONE:
		_music_hints.erase(source)
		return
	_music_hints[source] = {"level": level, "until_ms": Time.get_ticks_msec() + roundi(AudioTuning.HINT_TIMEOUT_S * MSEC_PER_SECOND)}


## Plays the success sting (mission completed, arrest). False if too soon after the last one or music off.
func play_music_sting() -> bool:
	return music != null and music.play_sting()


## Sets the music mode (AudioTuning.MUSIC_MODE_ALL / _ACTION_ONLY / _OFF).
func set_music_mode(mode: int) -> void:
	music_mode = clampi(mode, AudioTuning.MUSIC_MODE_ALL, AudioTuning.MUSIC_MODE_OFF)


## What the music director needs (see MusicDirector.resolve_state).
func collect_music_facts() -> Dictionary:
	var in_world: bool = bool(world_facts.get("in_world", false))
	return {
		"mode": music_mode,
		"in_world": in_world,
		"in_menu": not in_world and _is_menu_scene(),
		"in_station": bool(world_facts.get("in_station", false)),
		"night": TimeWeather.night_factor > AudioTuning.NIGHT_FACTOR_THRESHOLD,
		"intensity": MusicDirector.intensity_from(_collect_intensity_inputs()) if in_world else MusicDirector.INTENSITY_NONE,
	}


## What the ambience director needs (see AmbienceDirector.compute_layer_levels).
func collect_ambience_facts() -> Dictionary:
	return {
		"in_world": bool(world_facts.get("in_world", false)),
		"in_station": bool(world_facts.get("in_station", false)),
		"in_vehicle": bool(world_facts.get("in_vehicle", false)),
		"night_factor": TimeWeather.night_factor,
		"rain": TimeWeather.rain_intensity,
		"fog": TimeWeather.fog_amount,
		"wind": TimeWeather.wind_strength,
	}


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
		Constants.BUS_AMBIENCE:
			AudioServer.add_bus_effect(index, _make_filter(AudioEffectLowPassFilter.new(), AudioTuning.AMB_INDOOR_LOWPASS_HZ))
			AudioServer.set_bus_effect_enabled(index, 0, false)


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


func _create_directors() -> void:
	music = MusicDirector.new()
	music.name = "MusicDirector"
	music.facts_provider = collect_music_facts
	add_child(music)
	music.state_changed.connect(func(state: StringName) -> void: music_state_changed.emit(state))
	ambience = AmbienceDirector.new()
	ambience.name = "AmbienceDirector"
	ambience.facts_provider = collect_ambience_facts
	add_child(ambience)


func _connect_settings() -> void:
	if _settings_connected:
		return
	_settings_connected = true
	var settings: GameSettings = GameSettings.get_current()
	if not settings.changed.is_connected(_on_setting_changed):
		settings.changed.connect(_on_setting_changed)
	voices_enabled = _setting_bool(settings, SETTINGS_KEY_VOICES, true)
	music_mode = _setting_int(settings, SETTINGS_KEY_MUSIC_MODE, AudioTuning.MUSIC_MODE_ALL)
	var bank: VoiceBank = voice_bank as VoiceBank
	if bank == null:
		return
	bank.speech_speed_factor = settings.get_speech_speed_factor()
	if not voices_enabled:
		set_voice_status(STATUS_DISABLED)
		return
	if not bank.is_supported():
		return
	set_voice_status(bank.refresh_status())
	if bank.has_manifest() or _auto_setup_done(settings):
		_voice_generation_allowed = true
		request_voice_generation()


func _connect_game_signals() -> void:
	if not MissionManager.mission_completed.is_connected(_on_mission_completed):
		MissionManager.mission_completed.connect(_on_mission_completed)
	var bank: VoiceBank = voice_bank as VoiceBank
	if bank != null and not bank.job_finished.is_connected(_on_voice_job_finished):
		bank.job_finished.connect(_on_voice_job_finished)


func _on_setting_changed(section: String, key: String, value: Variant) -> void:
	if section != GameSettings.SECTION_AUDIO:
		return
	match key:
		SETTINGS_KEY_VOICES:
			set_voices_enabled(type_convert(value, TYPE_BOOL))
		SETTINGS_KEY_MUSIC_MODE:
			set_music_mode(type_convert(value, TYPE_INT))
		SETTINGS_KEY_SPEECH_SPEED:
			set_speech_speed_factor(GameSettings.get_current().get_speech_speed_factor())


func _on_voice_job_finished(result: Dictionary) -> void:
	if StringName(str(result.get("job", ""))) != VoiceBank.JOB_GENERATE:
		return
	var job_status: StringName = StringName(str(result.get("status", "")))
	if job_status == VoiceBank.STATUS_FAILED:
		_voice_failures += 1
		_voice_generation_pending = true
	elif job_status == VoiceBank.STATUS_NO_HEBREW_VOICE:
		_voice_no_hebrew = true
	if not voices_enabled:
		set_voice_status(STATUS_DISABLED)
	if _voice_generation_pending:
		request_voice_generation.call_deferred()


func _on_mission_completed(_mission_id: StringName) -> void:
	play_music_sting()


func _collect_intensity_inputs() -> Dictionary:
	var step: MissionStep = MissionManager.get_current_step() if MissionManager.has_active_mission() else null
	var now: int = Time.get_ticks_msec()
	var hints: Array[StringName] = []
	for source: Variant in _music_hints.keys():
		var hint: Dictionary = _music_hints[source]
		if int(hint["until_ms"]) < now:
			_music_hints.erase(source)
			continue
		hints.append(StringName(str(hint["level"])))
	return {
		"radio_context": RadioSystem.context,
		"step_type": step.step_type if step != null else &"",
		"siren_on": bool(world_facts.get("siren_on", false)),
		"speed_kmh": float(world_facts.get("speed_kmh", 0.0)),
		"hints": hints,
	}


func _is_menu_scene() -> bool:
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	return scene != null and scene.scene_file_path.begins_with(AudioTuning.MENU_SCENE_PREFIX)


func _is_voice_hold_scene() -> bool:
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	return scene != null and VOICE_HOLD_SCENES.has(scene.scene_file_path)


## A hold scene stops the voice job before its own _ready runs (node_added comes first).
func _on_node_added(node: Node) -> void:
	if node.get_parent() != get_tree().root or node.scene_file_path.is_empty():
		return
	if VOICE_HOLD_SCENES.has(node.scene_file_path):
		pause_voice_generation()


func _auto_setup_done(settings: GameSettings) -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	return cfg.load(settings.path) == OK and cfg.has_section_key(GameSettings.SECTION_GRAPHICS, GameSettings.KEY_AUTO_LEVEL)


func _setting_bool(settings: GameSettings, key: String, default_value: bool) -> bool:
	var value: Variant = settings.get_value(GameSettings.SECTION_AUDIO, key)
	return default_value if value == null else type_convert(value, TYPE_BOOL)


func _setting_int(settings: GameSettings, key: String, default_value: int) -> int:
	var value: Variant = settings.get_value(GameSettings.SECTION_AUDIO, key)
	return default_value if value == null else type_convert(value, TYPE_INT)


func _enqueue_speech(bus: StringName, entry: Dictionary) -> void:
	if not _speech_queues.has(bus):
		_speech_queues[bus] = []
	var queue: Array = _speech_queues[bus]
	queue.append(entry)
	var player: AudioStreamPlayer = _get_speech_player(bus)
	if not player.playing:
		_play_next_speech(bus)


func _get_speech_player(bus: StringName) -> AudioStreamPlayer:
	if _speech_players.has(bus):
		return _speech_players[bus]
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = "Speech_%s" % bus
	player.bus = bus
	add_child(player)
	player.finished.connect(_play_next_speech.bind(bus))
	_speech_players[bus] = player
	return player


func _play_next_speech(bus: StringName) -> void:
	var queue: Array = _speech_queues.get(bus, [])
	if queue.is_empty():
		return
	var entry: Dictionary = queue.pop_front()
	var player: AudioStreamPlayer = _get_speech_player(bus)
	player.stream = entry["stream"]
	player.pitch_scale = entry["pitch"]
	player.play()

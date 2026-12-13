extends TestCase
## Audio area: music states and layers (MusicDirector), ambience levels (AmbienceDirector), the world link,
## AudioDirector voice playback (profile pitch, spy beep, Phone/Voice queues, voices off) and the shipped
## synthesized files (present, looping, patrol layers in sync).

const TEST_DIR: String = "user://test_tmp/audio_music"
const VOICE_DIR: String = "user://test_tmp/audio_music/voice"
const CSV_PATH: String = "user://test_tmp/audio_music/voice_lines.csv"
const WAV_SAMPLES: int = 1600
const FAKE_PID: int = 424242
const DEMO_SCENE_PATH: String = "res://audio/test/audio_demo.tscn"
const LOOPING_PATHS: Array[String] = [
	AudioTuning.MUSIC_PATROL_DAY_PATH, AudioTuning.MUSIC_PATROL_NIGHT_PATH, AudioTuning.MUSIC_PATROL_TENSION_PATH,
	AudioTuning.MUSIC_PATROL_CHASE_PATH, AudioTuning.MUSIC_STATION_PATH, AudioTuning.MUSIC_MENU_PATH,
	AudioTuning.AMB_STREET_DAY_PATH, AudioTuning.AMB_STREET_NIGHT_PATH, AudioTuning.AMB_TRAFFIC_PATH,
	AudioTuning.AMB_RAIN_PATH, AudioTuning.AMB_WIND_PATH, AudioTuning.AMB_STATION_PATH,
]
const ONE_SHOT_PATHS: Array[String] = [
	AudioTuning.MUSIC_SUCCESS_STING_PATH, AudioTuning.RADIO_BEEP_PATH, Constants.RADIO_OPEN_SFX_PATH,
	Constants.RADIO_CLOSE_SFX_PATH,
]

var _facts: Dictionary = {}
var _saved_bank: Node = null
var _saved_voices: bool = true
var _saved_world: Dictionary = {}


func before_each() -> void:
	_facts = {}
	_saved_bank = AudioDirector.voice_bank
	_saved_voices = AudioDirector.voices_enabled
	_saved_world = AudioDirector.world_facts.duplicate()
	var absolute: String = ProjectSettings.globalize_path(VOICE_DIR)
	DirAccess.make_dir_recursive_absolute(absolute)
	for file_name: String in DirAccess.get_files_at(VOICE_DIR):
		DirAccess.remove_absolute(absolute.path_join(file_name))


func after_each() -> void:
	AudioDirector.voice_bank = _saved_bank
	AudioDirector.voices_enabled = _saved_voices
	AudioDirector.world_facts = _saved_world
	AudioDirector.stop_radio()
	AudioDirector.stop_speech()
	AudioDirector.set_music_hint(&"test", &"")


func test_resolve_state() -> void:
	var all: int = AudioTuning.MUSIC_MODE_ALL
	var action: int = AudioTuning.MUSIC_MODE_ACTION_ONLY
	var cases: Array[Array] = [
		[{"mode": AudioTuning.MUSIC_MODE_OFF, "in_menu": true}, MusicDirector.STATE_OFF],
		[{"mode": all, "in_menu": true}, MusicDirector.STATE_MENU],
		[{"mode": all}, MusicDirector.STATE_OFF],
		[{"mode": all, "in_world": true}, MusicDirector.STATE_CALM_DAY],
		[{"mode": all, "in_world": true, "night": true}, MusicDirector.STATE_CALM_NIGHT],
		[{"mode": all, "in_world": true, "in_station": true}, MusicDirector.STATE_STATION],
		[{"mode": all, "in_world": true, "in_station": true, "intensity": MusicDirector.INTENSITY_TENSION}, MusicDirector.STATE_TENSION],
		[{"mode": all, "in_world": true, "intensity": MusicDirector.INTENSITY_CHASE}, MusicDirector.STATE_CHASE],
		[{"mode": action, "in_world": true}, MusicDirector.STATE_OFF],
		[{"mode": action, "in_world": true, "intensity": MusicDirector.INTENSITY_CHASE}, MusicDirector.STATE_CHASE],
		[{"mode": action, "in_menu": true}, MusicDirector.STATE_MENU],
	]
	for case: Array in cases:
		assert_eq(MusicDirector.resolve_state(case[0]), case[1], str(case[0]))


func test_intensity_from_game_facts() -> void:
	assert_eq(MusicDirector.intensity_from({}), MusicDirector.INTENSITY_NONE, "nothing")
	assert_eq(MusicDirector.intensity_from({"radio_context": &"chase"}), MusicDirector.INTENSITY_CHASE)
	assert_eq(MusicDirector.intensity_from({"radio_context": &"stealth"}), MusicDirector.INTENSITY_TENSION)
	assert_eq(MusicDirector.intensity_from({"step_type": &"chase_foot"}), MusicDirector.INTENSITY_CHASE)
	assert_eq(MusicDirector.intensity_from({"step_type": &"observe"}), MusicDirector.INTENSITY_TENSION)
	assert_eq(MusicDirector.intensity_from({"step_type": &"go_to"}), MusicDirector.INTENSITY_NONE)
	assert_eq(MusicDirector.intensity_from({"siren_on": true, "speed_kmh": 20.0}), MusicDirector.INTENSITY_TENSION)
	assert_eq(MusicDirector.intensity_from({"siren_on": true, "speed_kmh": 90.0}), MusicDirector.INTENSITY_CHASE)
	assert_eq(MusicDirector.intensity_from({"radio_context": &"stealth", "hints": [&"chase"]}), MusicDirector.INTENSITY_CHASE, "chase wins")


func test_layer_targets_and_boundaries() -> void:
	var day: Array[float] = MusicDirector.layer_targets_db(MusicDirector.STATE_CALM_DAY, false)
	assert_near(day[AudioTuning.PATROL_LAYER_DAY], 0.0, 0.001, "day layer on")
	assert_near(day[AudioTuning.PATROL_LAYER_CHASE], AudioTuning.SILENT_DB, 0.001, "chase layer off")
	var tension_night: Array[float] = MusicDirector.layer_targets_db(MusicDirector.STATE_TENSION, true)
	assert_true(tension_night[AudioTuning.PATROL_LAYER_NIGHT] > AudioTuning.SILENT_DB, "night bed under tension")
	assert_near(tension_night[AudioTuning.PATROL_LAYER_DAY], AudioTuning.SILENT_DB, 0.001, "no day bed at night")
	var chase: Array[float] = MusicDirector.layer_targets_db(MusicDirector.STATE_CHASE, false)
	assert_near(chase[AudioTuning.PATROL_LAYER_CHASE], 0.0, 0.001, "chase layer full")
	var station: Array[float] = MusicDirector.layer_targets_db(MusicDirector.STATE_STATION, false)
	assert_near(station.max(), AudioTuning.SILENT_DB, 0.001, "patrol silent in the station")
	assert_near(MusicDirector.time_to_next_boundary(0.2, 0.5), 0.3, 0.0001, "next beat")
	assert_near(MusicDirector.time_to_next_boundary(1.0, 0.5), 0.0, 0.0001, "on a beat")
	assert_near(MusicDirector.time_to_next_boundary(2.1, 2.0), 1.9, 0.0001, "next bar")
	assert_eq(MusicDirector.group_of(MusicDirector.STATE_TENSION), MusicDirector.GROUP_PATROL)
	assert_eq(MusicDirector.group_of(MusicDirector.STATE_OFF), MusicDirector.GROUP_NONE)


func test_director_plays_switches_and_stops() -> void:
	var director: MusicDirector = _make_director()
	_facts = {"mode": AudioTuning.MUSIC_MODE_ALL, "in_world": true}
	director.step(0.3)
	assert_eq(director.state, MusicDirector.STATE_CALM_DAY)
	assert_true(director.is_group_playing(MusicDirector.GROUP_PATROL), "patrol plays")
	_steps(director, 2.0)
	assert_near(director.get_group_gain(MusicDirector.GROUP_PATROL), 1.0, 0.001, "faded in")
	_facts["intensity"] = MusicDirector.INTENSITY_CHASE
	_steps(director, 3.0)
	assert_eq(director.state, MusicDirector.STATE_CHASE)
	assert_near(director.get_layer_db(AudioTuning.PATROL_LAYER_CHASE), 0.0, 0.001, "chase layer up")
	_facts["intensity"] = MusicDirector.INTENSITY_NONE
	_facts["in_station"] = true
	_steps(director, 8.0)
	assert_eq(director.state, MusicDirector.STATE_STATION)
	assert_true(director.is_group_playing(MusicDirector.GROUP_STATION), "station music plays")
	assert_false(director.is_group_playing(MusicDirector.GROUP_PATROL), "patrol stopped after the crossfade")
	_facts["mode"] = AudioTuning.MUSIC_MODE_OFF
	_steps(director, 8.0)
	assert_eq(director.state, MusicDirector.STATE_OFF)
	assert_false(director.is_group_playing(MusicDirector.GROUP_STATION), "music off")
	director.queue_free()


func test_sting_ducks_and_waits() -> void:
	var director: MusicDirector = _make_director()
	_facts = {"mode": AudioTuning.MUSIC_MODE_ALL, "in_world": true}
	_steps(director, 2.0)
	assert_true(director.play_sting(), "sting plays")
	assert_false(director.play_sting(), "not twice in a row")
	_steps(director, 1.0)
	var player: AudioStreamPlayer = director.get_node("Music_patrol") as AudioStreamPlayer
	assert_true(player.volume_db < AudioTuning.PATROL_TRIM_DB - 6.0, "music ducks under the sting")
	_steps(director, AudioTuning.STING_MIN_GAP_S)
	assert_true(director.play_sting(), "again after the gap")
	director.queue_free()


func test_ambience_levels() -> void:
	var off: Dictionary = AmbienceDirector.compute_layer_levels({})
	assert_near(float(off[&"street_day"]), 0.0, 0.001, "nothing outside the world")
	var day: Dictionary = AmbienceDirector.compute_layer_levels({"in_world": true})
	assert_near(float(day[&"street_day"]), 1.0, 0.001, "day street")
	assert_near(float(day[&"street_night"]), 0.0, 0.001)
	assert_near(float(day[&"station"]), 0.0, 0.001)
	var night_rain: Dictionary = AmbienceDirector.compute_layer_levels({"in_world": true, "night_factor": 1.0, "rain": 1.0})
	assert_near(float(night_rain[&"street_night"]), 1.0 - AudioTuning.AMB_RAIN_MASKS_STREET, 0.001, "rain masks the street")
	assert_near(float(night_rain[&"rain"]), 1.0, 0.001)
	assert_near(float(night_rain[&"wind"]), AudioTuning.AMB_WIND_FROM_RAIN, 0.001, "storm wind")
	assert_near(float(night_rain[&"traffic"]), AudioTuning.AMB_TRAFFIC_NIGHT_LEVEL, 0.001, "quiet traffic at night")
	var inside: Dictionary = AmbienceDirector.compute_layer_levels({"in_world": true, "in_station": true, "rain": 1.0})
	assert_near(float(inside[&"station"]), 1.0, 0.001, "room tone")
	assert_near(float(inside[&"traffic"]), AudioTuning.AMB_INDOOR_OUTDOOR_FACTOR, 0.001, "street through the walls")
	assert_near(float(inside[&"rain"]), AudioTuning.AMB_RAIN_INDOOR_FACTOR, 0.001, "rain on the roof")
	var car: Dictionary = AmbienceDirector.compute_layer_levels({"in_world": true, "in_vehicle": true})
	assert_near(float(car[&"street_day"]), AudioTuning.AMB_VEHICLE_FACTOR, 0.001, "in the car")


func test_ambience_director_players_and_indoor_filter() -> void:
	var director: AmbienceDirector = AmbienceDirector.new()
	director.facts_provider = func() -> Dictionary: return _facts
	add_child(director)
	_facts = {"in_world": true}
	_steps_amb(director, 3.0)
	assert_true(director.is_layer_playing(&"street_day"), "street plays")
	assert_true(director.is_layer_playing(&"traffic"), "traffic plays")
	assert_false(director.is_layer_playing(&"rain"), "no rain")
	_facts = {"in_world": true, "in_station": true}
	_steps_amb(director, 0.5)
	assert_true(_ambience_lowpass_enabled(), "low-pass inside the station")
	_facts = {"in_world": true}
	_steps_amb(director, 0.5)
	assert_false(_ambience_lowpass_enabled(), "low-pass off outside")
	director.queue_free()


func test_world_link_station_check() -> void:
	var rects: Array[Rect2] = [Rect2(10.0, 20.0, 8.0, 6.0)]
	assert_true(AudioWorldLink.is_inside_any(Vector3(14.0, 0.0, 23.0), rects), "inside")
	assert_true(AudioWorldLink.is_inside_any(Vector3(18.3, 0.0, 23.0), rects), "in the doorway margin")
	assert_false(AudioWorldLink.is_inside_any(Vector3(30.0, 0.0, 23.0), rects), "outside")
	assert_false(AudioWorldLink.is_inside_any(Vector3.ZERO, []), "no station")


func test_voice_playback_pitch_spy_and_queues() -> void:
	var bank: VoiceBank = _make_bank_with_lines()
	AudioDirector.voice_bank = bank
	AudioDirector.voices_enabled = true
	AudioDirector.stop_radio()
	assert_true(AudioDirector.play_voice_line(&"line_meir"), "radio line plays")
	assert_true(AudioDirector.is_radio_busy())
	var queued: Array[Dictionary] = AudioDirector._radio_queue
	assert_near(float(queued[0]["pitch"]), 0.89, 0.001, "Meir's profile pitch")
	AudioDirector.stop_radio()
	assert_true(AudioDirector.play_voice_line(&"line_meir", Constants.BUS_RADIO, 1.05), "caller pitch")
	queued = AudioDirector._radio_queue
	assert_near(float(queued[0]["pitch"]), 1.05, 0.001, "a unit's own pitch wins")
	AudioDirector.stop_radio()
	assert_true(AudioDirector.play_voice_line(&"line_spy"), "spy line: beep instead of a voice")
	var radio_player: AudioStreamPlayer = AudioDirector.get_node("RadioPlayer") as AudioStreamPlayer
	assert_eq(radio_player.stream.resource_path, AudioTuning.RADIO_BEEP_PATH, "the wordless beep")
	AudioDirector.stop_radio()
	assert_true(AudioDirector.play_voice_line(&"line_meir", Constants.BUS_VOICE), "voice bus line")
	assert_true(AudioDirector.play_voice_for_key("KEY_DISPATCH", Constants.BUS_VOICE), "by subtitle key")
	assert_true(AudioDirector.is_speech_busy(Constants.BUS_VOICE), "voice queue busy")
	var queue: Array = AudioDirector._speech_queues[Constants.BUS_VOICE]
	assert_eq(queue.size(), 1, "second line waits")
	AudioDirector.stop_speech()
	assert_false(AudioDirector.is_speech_busy(Constants.BUS_VOICE), "stopped")
	assert_false(AudioDirector.play_voice_line(&"line_missing"), "no WAV")
	AudioDirector.voices_enabled = false
	assert_false(AudioDirector.play_voice_line(&"line_meir"), "voices off: subtitles only")
	bank.queue_free()


func test_music_facts_and_hints() -> void:
	AudioDirector.world_facts = {"in_world": true, "in_station": false}
	AudioDirector.set_music_hint(&"test", MusicDirector.INTENSITY_CHASE)
	assert_eq(AudioDirector.collect_music_facts()["intensity"], MusicDirector.INTENSITY_CHASE, "hint counts")
	AudioDirector.set_music_hint(&"test", &"")
	assert_eq(AudioDirector.collect_music_facts()["intensity"], MusicDirector.INTENSITY_NONE, "hint cleared")
	AudioDirector.world_facts = {"in_world": true, "siren_on": true, "speed_kmh": 100.0}
	assert_eq(AudioDirector.collect_music_facts()["intensity"], MusicDirector.INTENSITY_CHASE, "siren at speed")
	AudioDirector.world_facts = {}
	assert_false(bool(AudioDirector.collect_music_facts()["in_world"]), "no world")
	var ambience: Dictionary = AudioDirector.collect_ambience_facts()
	assert_true(ambience.has("night_factor") and ambience.has("rain"), "weather facts")


func test_shipped_sound_files() -> void:
	var patrol_length: float = -1.0
	for path: String in LOOPING_PATHS:
		var stream: AudioStreamWAV = load(path) as AudioStreamWAV
		if not assert_not_null(stream, "loads: %s" % path):
			continue
		assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD, "loops: %s" % path)
		if path.contains("/music/patrol_"):
			if patrol_length < 0.0:
				patrol_length = stream.get_length()
			assert_near(stream.get_length(), patrol_length, 0.0001, "patrol layers in sync: %s" % path)
	for path: String in ONE_SHOT_PATHS:
		var shot: AudioStreamWAV = load(path) as AudioStreamWAV
		if assert_not_null(shot, "loads: %s" % path):
			assert_eq(shot.loop_mode, AudioStreamWAV.LOOP_DISABLED, "one shot: %s" % path)


func test_demo_scene_drives_the_directors() -> void:
	var packed: PackedScene = load(DEMO_SCENE_PATH) as PackedScene
	if not assert_not_null(packed, "demo scene loads"):
		return
	var demo: Node = packed.instantiate()
	add_child(demo)
	assert_true(demo.get_child_count() > 0, "demo builds its screen")
	var facts: Dictionary = AudioDirector.music.facts_provider.call()
	assert_eq(MusicDirector.resolve_state(facts), MusicDirector.STATE_CALM_DAY, "demo starts on calm day")
	demo.set(&"wanted_state", MusicDirector.STATE_CHASE)
	_steps(AudioDirector.music, 3.0)
	assert_eq(AudioDirector.music.state, MusicDirector.STATE_CHASE, "chase button reaches the director")
	demo.set(&"rain", true)
	demo.set(&"inside", true)
	var levels: Dictionary = AmbienceDirector.compute_layer_levels(AudioDirector.ambience.facts_provider.call())
	assert_true(float(levels.get(&"station", 0.0)) > 0.0, "inside the station: station room tone")
	remove_child(demo)
	demo.free()
	assert_true(AudioDirector.music.facts_provider == AudioDirector.collect_music_facts, "music facts restored")
	assert_true(AudioDirector.ambience.facts_provider == AudioDirector.collect_ambience_facts, "ambience restored")
	_steps(AudioDirector.music, 8.0)
	assert_eq(AudioDirector.music.state, MusicDirector.resolve_state(AudioDirector.collect_music_facts()), "back to game facts")


func test_world_link_fallback_attaches_once() -> void:
	var saved_allowed: bool = AudioDirector._voice_generation_allowed
	var world: Node3D = Node3D.new()
	world.add_to_group(AudioDirector.WORLD_GROUP)
	add_child(world)
	assert_true(AudioDirector.check_world_link() == null, "waits one check")
	var link: Node = AudioDirector.check_world_link()
	if assert_not_null(link, "the fallback adds the audio extension"):
		assert_true(link.get_parent() == world, "under the world, not the autoload")
		assert_true(bool(link.call(&"is_bound")))
	assert_true(bool(AudioDirector.world_facts.get(&"in_world", false)), "in_world pushed")
	assert_true(AudioDirector.check_world_link() == null, "a link exists: nothing more")
	var second: Node = AudioDirector.attach_world_link(world)
	assert_true(second.is_queued_for_deletion(), "a second link removes itself")
	assert_false(bool(second.call(&"is_bound")))
	remove_child(world)
	world.free()
	assert_false(bool(AudioDirector.world_facts.get(&"in_world", true)), "leaving the world resets the facts")
	AudioDirector._voice_generation_allowed = saved_allowed


# --- helpers ----------------------------------------------------------------------------------------------

func _make_director() -> MusicDirector:
	var director: MusicDirector = MusicDirector.new()
	director.facts_provider = func() -> Dictionary: return _facts
	add_child(director)
	return director


func _steps(director: MusicDirector, seconds: float) -> void:
	var step_s: float = 0.05
	var left: float = seconds
	while left > 0.0:
		director.step(step_s)
		left -= step_s


func _steps_amb(director: AmbienceDirector, seconds: float) -> void:
	var step_s: float = 0.05
	var left: float = seconds
	while left > 0.0:
		director.step(step_s)
		left -= step_s


func _ambience_lowpass_enabled() -> bool:
	var bus: int = AudioServer.get_bus_index(Constants.BUS_AMBIENCE)
	for i: int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectLowPassFilter:
			return AudioServer.is_bus_effect_enabled(bus, i)
	return false


func _make_bank_with_lines() -> VoiceBank:
	var file: FileAccess = FileAccess.open(CSV_PATH, FileAccess.WRITE)
	file.store_string("line_id,text_key,speak_text,speaker,speak_override\nline_meir,KEY_MEIR,meir line,meir,\nline_dispatch,KEY_DISPATCH,dispatch line,dispatch,\nline_spy,KEY_SPY,spy line,noam,\n")
	file.close()
	var bank: VoiceBank = VoiceBank.new()
	bank.platform_name = "Windows"
	bank.voice_dir = VOICE_DIR
	bank.lines_csv_path = CSV_PATH
	bank.process_starter = func(_exe: String, _args: PackedStringArray) -> int: return FAKE_PID
	bank.process_checker = func(_pid: int) -> bool: return false
	bank.process_killer = func(_pid: int) -> void: pass
	add_child(bank)
	bank.start_generation()
	for line_id: String in ["line_meir", "line_dispatch"]:
		_write_wav(VOICE_DIR.path_join(line_id + ".wav"))
	var done: FileAccess = FileAccess.open(VOICE_DIR.path_join(VoiceCommands.DONE_FILE), FileAccess.WRITE)
	done.store_string("OK\tsystem_speech\t0")
	done.close()
	bank.poll_job()
	return bank


func _write_wav(path: String) -> void:
	var data_size: int = WAV_SAMPLES * 2
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + data_size)
	file.store_buffer("WAVEfmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(1)
	file.store_16(1)
	file.store_32(Constants.VOICE_SAMPLE_RATE_HZ)
	file.store_32(Constants.VOICE_SAMPLE_RATE_HZ * 2)
	file.store_16(2)
	file.store_16(16)
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(data_size)
	for i: int in WAV_SAMPLES:
		file.store_16(int(sin(float(i) * 0.3) * 8000.0))
	file.close()

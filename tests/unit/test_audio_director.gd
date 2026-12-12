extends TestCase
## AudioDirector: buses, radio effects, WAV loaded from disk at runtime, volume groups.

const TEST_WAV_DIR: String = "user://test_tmp"
const TEST_WAV_PATH: String = "user://test_tmp/tone.wav"
const TEST_SAMPLE_RATE: int = 16000
const TEST_SECONDS: float = 0.25
const TEST_TONE_HZ: float = 440.0
const TEST_AMPLITUDE: float = 8000.0


func test_all_buses_exist() -> void:
	for bus: StringName in Constants.AUDIO_BUS_NAMES:
		assert_true(AudioServer.get_bus_index(bus) != -1, "bus %s" % bus)
	assert_eq(AudioDirector.ensure_buses(), 0, "second ensure_buses adds nothing")


func test_radio_bus_has_radio_filter() -> void:
	var index: int = AudioServer.get_bus_index(Constants.BUS_RADIO)
	var found: Dictionary = {}
	for i: int in AudioServer.get_bus_effect_count(index):
		var effect: AudioEffect = AudioServer.get_bus_effect(index, i)
		if effect is AudioEffectHighPassFilter:
			found["high"] = (effect as AudioEffectFilter).cutoff_hz
		elif effect is AudioEffectLowPassFilter:
			found["low"] = (effect as AudioEffectFilter).cutoff_hz
		elif effect is AudioEffectDistortion:
			found["distortion"] = true
		elif effect is AudioEffectCompressor:
			found["compressor"] = true
	var high_cut: float = found.get("high", 0.0)
	var low_cut: float = found.get("low", 0.0)
	assert_near(high_cut, Constants.RADIO_HIGHPASS_HZ, 0.5, "high-pass")
	assert_near(low_cut, Constants.RADIO_LOWPASS_HZ, 0.5, "low-pass")
	assert_true(found.has("distortion"), "distortion")
	assert_true(found.has("compressor"), "compressor")


func test_wav_from_disk_plays_on_radio() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_WAV_DIR)
	assert_true(_write_test_wav(TEST_WAV_PATH), "test WAV written")
	var stream: AudioStreamWAV = AudioDirector.load_wav(TEST_WAV_PATH)
	if assert_not_null(stream, "load_wav returned null"):
		assert_near(stream.get_length(), TEST_SECONDS, 0.01, "WAV length")
	assert_true(AudioDirector.play_radio_wav(TEST_WAV_PATH), "play_radio_wav")
	assert_true(AudioDirector.is_radio_busy(), "radio busy while playing")
	AudioDirector.stop_radio()
	assert_false(AudioDirector.is_radio_busy(), "radio idle after stop")
	assert_false(AudioDirector.play_radio_wav("user://test_tmp/missing.wav"), "missing file is refused")
	DirAccess.remove_absolute(TEST_WAV_PATH)
	DirAccess.remove_absolute(TEST_WAV_DIR)


func test_volume_groups() -> void:
	AudioDirector.set_volume_group(&"music", 0.5)
	assert_near(AudioDirector.get_bus_volume_linear(Constants.BUS_MUSIC), 0.5, 0.001, "music volume")
	AudioDirector.set_volume_group(&"music", 0.0)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(Constants.BUS_MUSIC)), "zero mutes")
	AudioDirector.set_volume_group(&"music", 1.0)
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index(Constants.BUS_MUSIC)), "unmuted again")


## Writes a mono 16-bit PCM WAV with a sine tone.
func _write_test_wav(path: String) -> bool:
	var frames: int = int(TEST_SAMPLE_RATE * TEST_SECONDS)
	var data: PackedByteArray = PackedByteArray()
	data.resize(frames * 2)
	for i: int in frames:
		var sample: int = int(sin(TAU * TEST_TONE_HZ * float(i) / TEST_SAMPLE_RATE) * TEST_AMPLITUDE)
		data.encode_s16(i * 2, sample)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + data.size())
	file.store_buffer("WAVEfmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(1)
	file.store_16(1)
	file.store_32(TEST_SAMPLE_RATE)
	file.store_32(TEST_SAMPLE_RATE * 2)
	file.store_16(2)
	file.store_16(16)
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(data.size())
	file.store_buffer(data)
	file.close()
	return true

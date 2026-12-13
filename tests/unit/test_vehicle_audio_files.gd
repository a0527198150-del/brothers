extends TestCase
## Synthesized vehicle / ambience sounds exist, import as WAV and the loops loop (forward, whole file).

const LOOPS: Array[String] = [
	"res://audio/sfx/siren_wail.wav", "res://audio/sfx/siren_yelp.wav", "res://audio/sfx/siren_hilo.wav",
	"res://audio/sfx/siren_rumbler.wav", "res://audio/sfx/horn.wav", "res://audio/sfx/tire_skid.wav",
	"res://audio/sfx/engine_idle.wav", "res://audio/sfx/engine_low.wav", "res://audio/sfx/engine_mid.wav",
	"res://audio/sfx/engine_high.wav", "res://audio/ambience/rain_loop.wav",
	"res://audio/ambience/city_night_loop.wav"]
const ONE_SHOTS: Array[String] = [
	"res://audio/sfx/air_horn.wav", "res://audio/sfx/radio_click_on.wav", "res://audio/sfx/radio_click_off.wav",
	"res://audio/sfx/radio_static.wav", "res://audio/sfx/car_door_open.wav", "res://audio/sfx/car_door_close.wav"]
const SAMPLE_RATE: int = 22050


func test_loops_are_forward_loops_over_the_whole_file() -> void:
	for path: String in LOOPS:
		var stream: AudioStreamWAV = load(path) as AudioStreamWAV
		if not assert_not_null(stream, "loads %s" % path):
			continue
		assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD, "%s loops" % path.get_file())
		assert_eq(stream.loop_begin, 0, "%s loop start" % path.get_file())
		assert_eq(stream.loop_end, roundi(stream.get_length() * SAMPLE_RATE), "%s loop end" % path.get_file())
		assert_eq(stream.mix_rate, SAMPLE_RATE, "%s rate" % path.get_file())


func test_one_shots_do_not_loop() -> void:
	for path: String in ONE_SHOTS:
		var stream: AudioStreamWAV = load(path) as AudioStreamWAV
		if not assert_not_null(stream, "loads %s" % path):
			continue
		assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_DISABLED, "%s is a one-shot" % path.get_file())
		assert_true(stream.get_length() > 0.05, "%s has sound" % path.get_file())

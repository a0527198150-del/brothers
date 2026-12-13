extends TestCase
## Tools area (stage 0): VoiceCommands / VoiceBank (mocked PowerShell, never runs a process), benchmark
## statistics and report, and that the tools scenes load.

const TEST_DIR: String = "user://test_tmp/tools"
const VOICE_TEST_DIR: String = "user://test_tmp/tools/voice"
const WAV_HEADER_SIZE: int = 44
const WAV_SAMPLES: int = 1600
const FAKE_PID: int = 4242
const TOOLS_SCENES: Array[String] = [
	"res://world/test/stage0_main.tscn",
	"res://tools/benchmark/benchmark.tscn",
	"res://tools/voice/voice_test.tscn",
	"res://ui/menus/stage0_menu.tscn",
]

var _started: Array[Dictionary] = []


func before_each() -> void:
	_started.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_TEST_DIR))
	for file_name: String in DirAccess.get_files_at(VOICE_TEST_DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(VOICE_TEST_DIR.path_join(file_name)))


func test_lines_file_is_utf8_without_bom_and_tab_separated() -> void:
	var text: String = TranslationServer.translate(StringName(Constants.VOICE_TEST_LINE_KEY))
	assert_true(has_hebrew_letter(text), "test sentence is Hebrew")
	var lines: Array[Dictionary] = [{"id": "stage0_dispatch_test", "rate": 0, "text": text}]
	assert_eq(VoiceCommands.write_lines_file(VOICE_TEST_DIR, lines), OK, "lines.txt written")
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(VOICE_TEST_DIR.path_join(VoiceCommands.LINES_FILE))
	assert_true(bytes.size() > 3, "lines.txt not empty")
	var has_bom: bool = bytes.size() >= 3 and bytes[0] == 0xEF and bytes[1] == 0xBB and bytes[2] == 0xBF
	assert_false(has_bom, "no UTF-8 BOM")
	var decoded: String = bytes.get_string_from_utf8()
	assert_eq(decoded, "stage0_dispatch_test\t0\t" + text + "\n", "exact UTF-8 content")
	var fields: PackedStringArray = decoded.strip_edges().split("\t")
	assert_eq(fields.size(), 3, "id, rate, text")
	assert_eq(fields[2], text, "Hebrew text survives the round trip")


func test_lines_text_is_cleaned_and_rate_clamped() -> void:
	var lines: Array[Dictionary] = [{"id": "a", "rate": 99, "text": "x\ty\nz"}, {"id": "b", "rate": -40, "text": " w "}]
	assert_eq(VoiceCommands.format_lines(lines), "a\t10\tx y z\nb\t-10\tw\n")


func test_powershell_commands_are_plain_commands() -> void:
	var commands: Array[String] = [
		VoiceCommands.build_list_voices_command(),
		VoiceCommands.build_system_speech_command(),
		VoiceCommands.build_winrt_command(),
	]
	for command: String in commands:
		var args: PackedStringArray = VoiceCommands.build_args(command)
		assert_eq(Array(args.slice(0, 5)), ["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-Command"])
		assert_eq(args[5], command, "command text is the last argument")
		for arg: String in args:
			assert_false(arg.to_lower().contains("encodedcommand"), "never -EncodedCommand")
			assert_false(arg.to_lower().begins_with("-enc"), "never an -enc abbreviation")
		var lower: String = command.to_lower()
		for banned: String in ["hklm", "hkcu", "registry::", "reg add", "set-itemproperty", "\""]:
			assert_false(lower.contains(banned), "command must not contain %s" % banned)
		assert_false(command.contains("\n"), "one line")
		assert_true(command.contains("$env:" + VoiceCommands.ENV_VOICE_DIR), "folder from the environment")
		assert_true(command.contains("-LiteralPath") or command.contains("WriteAllLines"), "literal paths")
		for i: int in command.length():
			if command.unicode_at(i) > 127:
				fail("command must be ASCII (char %d)" % i)
				break
	assert_true(commands[1].contains("he-IL") and commands[1].contains(str(Constants.VOICE_SAMPLE_RATE_HZ)))
	assert_true(commands[1].contains("SetOutputToWaveFile") and commands[1].contains("done.txt"))
	assert_true(commands[2].contains("Windows.Media.SpeechSynthesis.SpeechSynthesizer,Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime"))
	assert_true(commands[0].contains("GetInstalledVoices") and commands[0].contains("AllVoices"))


func test_voice_bank_mocked_windows_success_and_no_hebrew() -> void:
	var bank: VoiceBank = _make_bank("Windows")
	var finished: Array[Dictionary] = []
	bank.job_finished.connect(func(result: Dictionary) -> void: finished.append(result))
	assert_true(bank.start_job(VoiceBank.JOB_SYSTEM_SPEECH), "job starts with the mocked process")
	assert_eq(_started.size(), 1, "one process")
	var request: Dictionary = bank.last_request
	assert_eq(str(request["exe"]), "powershell.exe")
	var env: Dictionary = request["env"]
	assert_eq(str(env[VoiceCommands.ENV_VOICE_DIR]), ProjectSettings.globalize_path(VOICE_TEST_DIR))
	assert_true(FileAccess.file_exists(VOICE_TEST_DIR.path_join(VoiceCommands.LINES_FILE)), "lines.txt written")
	assert_eq(bank.status, VoiceBank.STATUS_PREPARING)
	_write_text(VOICE_TEST_DIR.path_join(VoiceCommands.DONE_FILE), "OK\r\n")
	_write_wav(VOICE_TEST_DIR.path_join(String(Constants.VOICE_TEST_LINE_ID) + ".wav"))
	bank.poll_job()
	assert_eq(bank.status, VoiceBank.STATUS_READY, "status ready after OK + WAV")
	assert_eq(finished.size(), 1, "job_finished once")
	assert_true(BenchmarkReport.flag(finished[0], "ok"), "result ok")
	assert_false(bank.get_wav_path(Constants.VOICE_TEST_LINE_ID).is_empty(), "WAV path known")
	assert_not_null(AudioDirector.load_wav(bank.get_wav_path(Constants.VOICE_TEST_LINE_ID)), "WAV loads")
	assert_true(bank.start_job(VoiceBank.JOB_WINRT), "alternative job starts")
	var alt_args: PackedStringArray = _started[1]["args"]
	assert_true(alt_args[5].contains("done_alt.txt"), "alternative command")
	_write_text(VOICE_TEST_DIR.path_join(VoiceCommands.DONE_ALT_FILE), "NO_HEBREW_VOICE")
	bank.poll_job()
	assert_eq(bank.status, VoiceBank.STATUS_NO_HEBREW_VOICE)
	bank.queue_free()


func test_voice_bank_not_windows() -> void:
	var bank: VoiceBank = _make_bank("Linux")
	assert_false(bank.start_job(VoiceBank.JOB_SYSTEM_SPEECH), "no job off Windows")
	assert_eq(bank.status, VoiceBank.STATUS_NOT_WINDOWS)
	assert_eq(_started.size(), 0, "no process started")
	bank.queue_free()


func test_parse_voices() -> void:
	var text: String = "OLD\tMicrosoft David\ten-US\tMale\tTrue\nNEW\tMicrosoft Asaf\the-IL\tMale\tTrue\nERR_OLD\tboom\nEND\n"
	var parsed: Dictionary = VoiceCommands.parse_voices(text)
	var old_voices: Array = parsed["old"]
	var new_voices: Array = parsed["new"]
	var errors: PackedStringArray = parsed["errors"]
	assert_eq(old_voices.size(), 1)
	assert_eq(new_voices.size(), 1)
	var new_first: Dictionary = new_voices[0]
	var old_first: Dictionary = old_voices[0]
	assert_true(BenchmarkReport.flag(new_first, "hebrew"), "he-IL marked Hebrew")
	assert_false(BenchmarkReport.flag(old_first, "hebrew"))
	assert_eq(errors.size(), 1)
	assert_true(BenchmarkReport.flag(parsed, "complete"))


func test_benchmark_stats() -> void:
	var times: PackedFloat32Array = []
	for i: int in 99:
		times.append(0.01)
	times.append(0.1)
	var stats: Dictionary = BenchmarkReport.compute_run_stats(times)
	assert_eq(BenchmarkReport.whole(stats, "frames"), 100)
	assert_near(BenchmarkReport.num(stats, "avg_fps"), 100.0 / 1.09, 0.01, "avg fps")
	assert_near(BenchmarkReport.num(stats, "low_1_fps"), 10.0, 0.01, "1% low = slowest frame")
	assert_near(BenchmarkReport.num(stats, "max_frame_ms"), 100.0, 0.01, "max frame time")
	assert_eq(BenchmarkReport.whole(BenchmarkReport.compute_run_stats(PackedFloat32Array()), "frames"), 0, "empty run")


func test_recommendation_and_report() -> void:
	var results: Array[Dictionary] = [
		{"level": Constants.QUALITY_LOW, "avg_fps": 60.0, "low_1_fps": 45.0, "seconds": 5.0},
		{"level": Constants.QUALITY_MEDIUM, "avg_fps": 35.0, "low_1_fps": 25.0, "seconds": 5.0},
		{"level": Constants.QUALITY_HIGH, "avg_fps": 20.0, "low_1_fps": 12.0, "seconds": 5.0},
	]
	assert_eq(BenchmarkReport.recommend_level(results), Constants.QUALITY_MEDIUM)
	assert_false(BenchmarkReport.is_weak_machine(results))
	var weak: Array[Dictionary] = [{"level": Constants.QUALITY_LOW, "avg_fps": 20.0, "low_1_fps": 10.0}]
	assert_eq(BenchmarkReport.recommend_level(weak), Constants.QUALITY_LOW)
	assert_true(BenchmarkReport.is_weak_machine(weak))
	var report: String = BenchmarkReport.build_report(results, BenchmarkReport.collect_system_info(), "")
	assert_true(has_hebrew_letter(report), "Hebrew labels")
	assert_true(report.contains("60.0") and report.contains("35.0"), "numbers in the report")
	var recommended: String = TranslationServer.translate(&"BENCH_RECOMMENDED").format(
			{"level": BenchmarkReport.level_name(Constants.QUALITY_MEDIUM)})
	assert_true(report.contains(recommended), "recommendation line")
	var path: String = TEST_DIR.path_join("benchmark.txt")
	assert_eq(BenchmarkReport.save_report(report, path), OK)
	assert_eq(FileAccess.get_file_as_string(path), report, "saved report reads back")


func test_tools_scenes_load() -> void:
	for path: String in TOOLS_SCENES:
		var packed: PackedScene = load(path) as PackedScene
		if not assert_not_null(packed, "cannot load %s" % path):
			continue
		var node: Node = packed.instantiate()
		assert_not_null(node, "cannot instantiate %s" % path)
		if node != null:
			node.free()


func test_menu_has_voice_button() -> void:
	var menu: Control = (load(Constants.MAIN_MENU_SCENE_PATH) as PackedScene).instantiate() as Control
	UIManager.get_tree().root.add_child(menu)
	await UIManager.get_tree().process_frame
	var button: Button = menu.find_child("VoiceButton", true, false) as Button
	assert_not_null(button, "voice button")
	if button != null:
		assert_true(has_hebrew_letter(button.text), "voice button text is Hebrew")
	menu.queue_free()
	await UIManager.get_tree().process_frame


func _make_bank(platform: String) -> VoiceBank:
	var bank: VoiceBank = VoiceBank.new()
	bank.platform_name = platform
	bank.voice_dir = VOICE_TEST_DIR
	bank.process_starter = func(exe: String, args: PackedStringArray) -> int:
		_started.append({"exe": exe, "args": args})
		return FAKE_PID
	bank.process_checker = func(_pid: int) -> bool: return false
	add_child(bank)
	return bank


func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _write_wav(path: String) -> void:
	var data_size: int = WAV_SAMPLES * 2
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(WAV_HEADER_SIZE - 8 + data_size)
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
		file.store_16(0)
	file.close()

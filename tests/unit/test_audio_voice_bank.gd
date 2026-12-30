extends TestCase
## Audio area: the production VoiceBank (§7.10) with a mocked PowerShell (no process ever runs): catalog and
## override column, speaker profiles and rates, spy lines, lines.txt, the generation command, progress by
## WAV files, manifest and hash diff, the speech-speed regeneration, done.txt results, and the real data
## files (voice_lines.csv complete, profiles match the radio units), and the lines recorded once per speaker
## (each partner at his own speed, one line for every other unit; the director plays the speaker's line).

const TEST_DIR: String = "user://test_tmp/audio_voice"
const VOICE_DIR: String = "user://test_tmp/audio_voice/voice"
const CSV_PATH: String = "user://test_tmp/audio_voice/voice_lines.csv"
const PROFILES_APPROVED_PATH: String = "user://test_tmp/audio_voice/profiles_approved.json"
const FAKE_PID: int = 777
const WAV_SAMPLES: int = 800
const CSV_HEADER: String = "line_id,text_key,speak_text,speaker,speak_override\n"
const CSV_ROWS: String = "line_a,KEY_A,dispatch here,dispatch,\nline_b,KEY_B,copy that,meir,\nline_spy,KEY_SPY,spy here,noam,\nline_c,KEY_C,plain text,rafi,special text\n"
const PARTNER_ROWS: String = "line_p__meir,KEY_P,in position,meir,\nline_p__rafi,KEY_P,in position,rafi,\nline_p,KEY_P,in position,officer,\nline_q__meir,KEY_Q,here three,meir,\nline_q__rafi,KEY_Q,here two,rafi,\n"

var _started: Array[Dictionary] = []
var _running: bool = true
var _killed: Array[int] = []
var _saved_director: Dictionary = {}


func before_each() -> void:
	_started.clear()
	_killed.clear()
	_running = true
	_saved_director = {
		"bank": AudioDirector.voice_bank, "enabled": AudioDirector.voices_enabled,
		"allowed": AudioDirector._voice_generation_allowed, "pending": AudioDirector._voice_generation_pending,
		"failures": AudioDirector._voice_failures, "no_hebrew": AudioDirector._voice_no_hebrew,
		"grace": AudioDirector._first_run_grace_left_s, "status": AudioDirector.voice_status,
	}
	_clean_dir(VOICE_DIR)
	_clean_dir(TEST_DIR)
	_write_text(CSV_PATH, CSV_HEADER + CSV_ROWS)


func after_each() -> void:
	AudioDirector.voice_bank = _saved_director["bank"]
	AudioDirector.voices_enabled = _saved_director["enabled"]
	AudioDirector._voice_generation_allowed = _saved_director["allowed"]
	AudioDirector._voice_generation_pending = _saved_director["pending"]
	AudioDirector._voice_failures = _saved_director["failures"]
	AudioDirector._voice_no_hebrew = _saved_director["no_hebrew"]
	AudioDirector._first_run_grace_left_s = _saved_director["grace"]
	AudioDirector.voice_status = _saved_director["status"]
	_clean_dir(VOICE_DIR)
	_clean_dir(TEST_DIR)


func test_rate_formula() -> void:
	assert_eq(VoiceCommands.rate_for_speed(1.0), 0, "normal speed = rate 0")
	assert_eq(VoiceCommands.rate_for_speed(3.0), 10, "3x = rate 10")
	assert_eq(VoiceCommands.rate_for_speed(1.0 / 3.0), -10, "1/3 = rate -10")
	assert_eq(VoiceCommands.rate_for_speed(100.0), 10, "clamped high")
	assert_eq(VoiceCommands.rate_for_speed(0.0), 0, "invalid speed = 0")
	assert_near(VoiceCommands.speed_for_rate(10), 3.0, 0.001, "inverse")
	assert_eq(VoiceBank.rate_for(1.1, 0.89, 1.0), 2, "Meir: 1.1 heard / 0.89 pitch = 1.236 -> rate 2")
	assert_eq(VoiceBank.rate_for(0.9, 1.0, 1.0), -1, "Rafi: slower")
	assert_eq(VoiceBank.rate_for(1.0, 1.0, 1.15), 1, "fast speech setting")
	assert_eq(VoiceBank.rate_for(1.0, 1.0, 0.85), -1, "slow speech setting")


func test_catalog_override_and_key_lookup() -> void:
	var bank: VoiceBank = _make_bank()
	assert_eq(bank.reload_catalog(), 4, "4 lines")
	assert_eq(str(bank.get_catalog_line(&"line_c")["speak_text"]), "special text", "override wins")
	assert_eq(str(bank.get_catalog_line(&"line_a")["speak_text"]), "dispatch here")
	assert_eq(bank.get_line_id_for_key("KEY_B"), &"line_b")
	assert_eq(bank.get_line_id_for_key("NO_KEY"), &"")
	assert_near(bank.get_line_pitch(&"line_b"), 0.89, 0.001, "Meir's pitch")
	assert_near(bank.get_line_pitch(&"unknown"), 1.0, 0.001, "unknown line")
	assert_true(bank.is_spy_line(&"line_spy"), "noam is a spy")
	assert_false(bank.is_spy_line(&"line_a"))


func test_spy_lines_wait_for_the_ear_test() -> void:
	var bank: VoiceBank = _make_bank()
	assert_false(bank.is_spy_voice_approved(), "not approved in the shipped profiles")
	assert_eq(_ids(bank.get_production_lines()), ["line_a", "line_b", "line_c"], "spy line left out")
	var approved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(VoiceBank.PROFILES_PATH))
	approved["spy_voice_approved"] = true
	_write_text(PROFILES_APPROVED_PATH, JSON.stringify(approved))
	var bank_approved: VoiceBank = _make_bank(PROFILES_APPROVED_PATH)
	assert_eq(_ids(bank_approved.get_production_lines()), ["line_a", "line_b", "line_spy", "line_c"], "approved")


func test_generation_request_and_lines_file() -> void:
	var bank: VoiceBank = _make_bank()
	assert_true(bank.start_generation(), "job starts")
	assert_eq(_started.size(), 1, "one process")
	assert_eq(bank.status, VoiceBank.STATUS_PREPARING)
	var args: PackedStringArray = bank.last_request["args"]
	assert_eq(str(bank.last_request["exe"]), "powershell.exe")
	assert_eq(Array(args).slice(0, 5), ["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-Command"])
	assert_true(args[5].contains("System.Speech") and args[5].contains("Windows.Media.SpeechSynthesis"), "both lists")
	var env: Dictionary = bank.last_request["env"]
	assert_eq(str(env[VoiceCommands.ENV_VOICE_DIR]), ProjectSettings.globalize_path(VOICE_DIR))
	var lines: PackedStringArray = FileAccess.get_file_as_string(VOICE_DIR.path_join(VoiceCommands.LINES_FILE)).strip_edges().split("\n")
	assert_eq(lines.size(), 3, "3 lines (no spy)")
	assert_eq(lines[0], "line_a\t0\tdispatch here", "dispatch: rate 0")
	assert_eq(lines[1], "line_b\t2\tcopy that", "meir: rate 2")
	assert_eq(lines[2], "line_c\t-1\tspecial text", "rafi: rate -1, override text")
	assert_false(bank.start_generation(), "busy: no second job")


func test_progress_manifest_and_ready() -> void:
	var bank: VoiceBank = _make_bank()
	var progress: Array[Vector2i] = []
	var finished: Array[Dictionary] = []
	bank.progress_changed.connect(func(done: int, total: int) -> void: progress.append(Vector2i(done, total)))
	bank.job_finished.connect(func(result: Dictionary) -> void: finished.append(result))
	assert_true(bank.start_generation())
	_write_wav(VOICE_DIR.path_join("line_a.wav"))
	_write_wav(VOICE_DIR.path_join("line_b.wav"))
	bank.poll_job()
	assert_eq(progress[progress.size() - 1], Vector2i(2, 3), "2 of 3 made")
	assert_false(bank.get_wav_path(&"line_a").is_empty(), "a made line plays at once")
	assert_true(bank.get_wav_path(&"line_c").is_empty(), "not made yet")
	_write_wav(VOICE_DIR.path_join("line_c.wav"))
	_write_text(VOICE_DIR.path_join(VoiceCommands.DONE_FILE), "OK\tsystem_speech\t0\r\n")
	_running = false
	bank.poll_job()
	assert_eq(bank.status, VoiceBank.STATUS_READY, "ready")
	assert_eq(finished.size(), 1, "job_finished once")
	assert_eq(int(finished[0]["made"]), 3, "3 made")
	assert_eq(str(finished[0]["method"]), "system_speech")
	assert_true(FileAccess.file_exists(VOICE_DIR.path_join(VoiceBank.MANIFEST_FILE)), "manifest saved")
	var fresh: VoiceBank = _make_bank()
	assert_true(fresh.has_manifest())
	assert_true(fresh.is_up_to_date(), "a new session sees every line made")
	assert_false(fresh.start_generation(), "nothing to make")
	assert_eq(fresh.status, VoiceBank.STATUS_READY)
	assert_eq(_started.size(), 1, "no second process")


func test_changed_text_remakes_only_that_line() -> void:
	var bank: VoiceBank = _make_finished_bank()
	_write_text(CSV_PATH, CSV_HEADER + CSV_ROWS.replace("copy that", "copy that, on my way"))
	var fresh: VoiceBank = _make_bank()
	assert_eq(_ids(fresh.get_stale_lines()), ["line_b"], "only the changed line")
	assert_true(fresh.get_wav_path(&"line_b").is_empty(), "old words are not played")
	assert_false(fresh.get_wav_path(&"line_a").is_empty(), "other lines still play")
	assert_true(fresh.start_generation())
	var lines: PackedStringArray = FileAccess.get_file_as_string(VOICE_DIR.path_join(VoiceCommands.LINES_FILE)).strip_edges().split("\n")
	assert_eq(lines.size(), 1, "lines.txt has one line")
	assert_false(FileAccess.file_exists(VOICE_DIR.path_join("line_b.wav")), "old WAV removed")
	bank.queue_free()


func test_speech_speed_change_keeps_old_wavs_until_remade() -> void:
	var bank: VoiceBank = _make_finished_bank()
	bank.speech_speed_factor = 1.15
	var stale: Array[Dictionary] = bank.get_stale_lines()
	assert_true(stale.size() > 0, "rates changed")
	assert_false(bank.get_wav_path(&"line_a").is_empty(), "the old WAV still plays (same words)")
	bank.forget_all()
	assert_eq(bank.get_stale_lines().size(), 3, "forget_all: every line again")
	assert_false(bank.get_wav_path(&"line_b").is_empty(), "still playable until remade")


func test_no_hebrew_voice_and_failure() -> void:
	var bank: VoiceBank = _make_bank()
	assert_true(bank.start_generation())
	_write_text(VOICE_DIR.path_join(VoiceCommands.DONE_FILE), "NO_HEBREW_VOICE")
	_running = false
	bank.poll_job()
	assert_eq(bank.status, VoiceBank.STATUS_NO_HEBREW_VOICE)
	_running = true
	assert_true(bank.start_generation())
	_write_text(VOICE_DIR.path_join(VoiceCommands.DONE_FILE), "FAILED")
	_write_text(VOICE_DIR.path_join(VoiceCommands.LOG_FILE), "setup\tboom")
	_running = false
	bank.poll_job()
	assert_eq(bank.status, VoiceBank.STATUS_FAILED)
	assert_true(str(bank.last_result["error"]).contains("boom"), "log text in the result")


func test_not_windows_never_starts() -> void:
	var bank: VoiceBank = _make_bank("", "Linux")
	assert_false(bank.start_generation())
	assert_eq(bank.status, VoiceBank.STATUS_NOT_WINDOWS)
	assert_eq(_started.size(), 0)


func test_generate_command_rules() -> void:
	var command: String = VoiceCommands.build_generate_command()
	assert_false(command.contains("\n"), "one line")
	assert_false(command.contains("\""), "no double quotes")
	assert_false(command.to_lower().contains("-encodedcommand"), "never -EncodedCommand")
	for word: String in ["hklm", "hkcu", "registry::", "reg add", "set-itemproperty"]:
		assert_false(command.to_lower().contains(word), "no registry: %s" % word)
	for i: int in command.length():
		if command.unicode_at(i) > 127:
			fail("not ASCII at %d" % i)
			break
	for part: String in ["$env:TRUMDOR_VOICE_DIR", "he-IL", ".part", "NO_HEBREW_VOICE", "16000", "lines.txt", "done.txt"]:
		assert_true(command.contains(part), "contains %s" % part)


func test_parse_done() -> void:
	var stage0: Dictionary = VoiceCommands.parse_done("OK\r\n")
	assert_eq(str(stage0["result"]), "OK")
	var full: Dictionary = VoiceCommands.parse_done("OK\twinrt\t3\r\n")
	assert_eq(str(full["method"]), "winrt")
	assert_eq(int(full["failed"]), 3)
	assert_eq(str(VoiceCommands.parse_done("NO_HEBREW_VOICE")["result"]), "NO_HEBREW_VOICE")
	assert_eq(str(VoiceCommands.parse_done("what")["result"]), "", "unknown text")
	assert_eq(str(VoiceCommands.parse_done("")["result"]), "", "empty")


func test_profiles_match_radio_units() -> void:
	var bank: VoiceBank = _make_bank()
	var units: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/radio/units.json"))
	var checked: int = 0
	for unit: Variant in units.get("units", []):
		var row: Dictionary = unit
		var profile: Dictionary = bank.get_profile(str(row["id"]))
		if bool(profile["spy"]):
			continue
		assert_near(float(profile["pitch"]), float(row.get("pitch", 1.0)), 0.001, "pitch of %s" % row["id"])
		checked += 1
	assert_true(checked >= 10, "most units checked (%d)" % checked)


func test_shipped_voice_lines_are_complete() -> void:
	var bank: VoiceBank = VoiceBank.new()
	add_child(bank)
	var rows: Array[PackedStringArray] = DialogueDB.read_csv(VoiceBank.LINES_CSV_PATH)
	assert_true(rows.size() > 100, "voice lines exist")
	var keys: Dictionary = {}
	for row: PackedStringArray in rows:
		assert_eq(row.size(), 5, "5 columns: %s" % row[0])
		keys[row[1]] = true
		assert_false(row[2].contains("{"), "no placeholder in speak_text: %s" % row[0])
		var speakers: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(VoiceBank.PROFILES_PATH)) as Dictionary)["speakers"]
		assert_true(speakers.has(row[3]), "speaker %s has a profile" % row[3])
	var dialogue_files: Array[String] = ["res://data/dialogues.csv"]
	for file_name: String in DirAccess.get_files_at("res://data/dialogues"):
		if file_name.ends_with(".csv"):
			dialogue_files.append("res://data/dialogues/" + file_name)
	assert_true(dialogue_files.size() > 1, "the mission areas' dialogue files are read too")
	for path: String in dialogue_files:
		for row: PackedStringArray in DialogueDB.read_csv(path):
			assert_true(keys.has(row[3]), "dialogue line has a voice line: %s" % row[3])
	for key: String in ["RADIO_NO_UNITS", "RADIO_ACK_ONWAY", "RADIO_ACK_EXECUTING", "PLAYER_SHOUT_POLICE"]:
		assert_true(keys.has(key), "voice line for %s" % key)
	bank.queue_free()


func test_stop_generation_keeps_made_lines() -> void:
	var bank: VoiceBank = _make_bank()
	var finished: Array[Dictionary] = []
	bank.job_finished.connect(func(result: Dictionary) -> void: finished.append(result))
	assert_false(bank.stop_generation(), "nothing to stop")
	assert_true(bank.start_generation())
	_write_wav(VOICE_DIR.path_join("line_a.wav"))
	assert_true(bank.stop_generation(), "stopped")
	assert_false(bank.is_busy())
	assert_eq(_killed, [FAKE_PID], "the PowerShell process was stopped")
	assert_eq(bank.status, VoiceBank.STATUS_PREPARING, "still preparing (goes on later)")
	assert_true(bool(finished[0].get("stopped", false)), "result says stopped")
	assert_eq(int(finished[0]["made"]), 1)
	assert_false(bank.get_wav_path(&"line_a").is_empty(), "the made line plays")
	var fresh: VoiceBank = _make_bank()
	assert_eq(_ids(fresh.get_stale_lines()), ["line_b", "line_c"], "the manifest kept line_a")


func test_director_waits_holds_and_resumes() -> void:
	var bank: VoiceBank = _make_bank()
	AudioDirector.voice_bank = bank
	AudioDirector.voices_enabled = true
	AudioDirector._voice_generation_allowed = false
	AudioDirector._voice_generation_pending = false
	AudioDirector._voice_failures = 0
	AudioDirector._voice_no_hebrew = false
	AudioDirector._first_run_grace_left_s = AudioDirector.VOICE_FIRST_RUN_GRACE_S
	AudioDirector.check_voice_generation(AudioDirector.VOICE_FIRST_RUN_GRACE_S - 1.0, false)
	assert_false(bank.is_busy(), "first run: waits for the grace period")
	AudioDirector.check_voice_generation(5.0, true)
	assert_false(bank.is_busy(), "time in the benchmark does not count")
	AudioDirector.check_voice_generation(1.0, false)
	assert_true(bank.is_busy(), "starts after the grace period")
	_write_wav(VOICE_DIR.path_join("line_a.wav"))
	AudioDirector.check_voice_generation(1.0, true)
	assert_false(bank.is_busy(), "the benchmark stops the job")
	assert_eq(_killed, [FAKE_PID])
	AudioDirector.check_voice_generation(1.0, false)
	assert_true(bank.is_busy(), "goes on after the benchmark")
	var lines: PackedStringArray = FileAccess.get_file_as_string(VOICE_DIR.path_join(VoiceCommands.LINES_FILE)).strip_edges().split("\n")
	assert_eq(lines.size(), 2, "only the lines not made yet")
	var holder: Node = Node.new()
	holder.scene_file_path = Constants.VOICE_TEST_SCENE_PATH
	get_tree().root.add_child(holder)
	assert_false(bank.is_busy(), "the voice test screen stops the job before its own start")
	holder.free()
	AudioDirector.voices_enabled = false
	AudioDirector.check_voice_generation(1.0, false)
	assert_false(bank.is_busy(), "voices off: nothing starts")


func test_partner_lines_follow_the_speaker() -> void:
	_write_text(CSV_PATH, CSV_HEADER + CSV_ROWS + PARTNER_ROWS)
	var bank: VoiceBank = _make_bank()
	assert_eq(bank.get_line_id_for_key("KEY_P"), &"line_p", "by key alone: the last row")
	assert_eq(bank.get_line_id_for_key("KEY_P", &"meir"), &"line_p__meir", "Meir's own line")
	assert_eq(bank.get_line_id_for_key("KEY_P", &"rafi"), &"line_p__rafi", "Rafi's own line")
	assert_eq(bank.get_line_id_for_key("KEY_P", &"officer_7"), &"line_p", "another unit: the line for every other unit")
	assert_eq(bank.get_line_id_for_key("KEY_Q", &"officer_7"), &"", "a call sign line has none for other units")
	assert_eq(bank.get_line_id_for_key("KEY_Q"), &"line_q__rafi", "by key alone: the last row")
	assert_eq(bank.get_line_id_for_key("KEY_B", &"rafi"), &"line_b", "one line for every speaker")
	assert_true(bank.has_speaker_lines("KEY_P"))
	assert_false(bank.has_speaker_lines("KEY_B"))
	assert_eq(_ids(bank.get_production_lines()).size(), 8, "every partner line is made")
	assert_true(bank.get_line_rate(bank.get_catalog_line(&"line_p__meir")) != bank.get_line_rate(bank.get_catalog_line(&"line_p__rafi")),
			"each partner's line is made at his own speed")
	assert_true(bank.start_generation())
	_write_wav(VOICE_DIR.path_join("line_p__meir.wav"))
	_write_wav(VOICE_DIR.path_join("line_p.wav"))
	assert_true(bank.stop_generation())
	AudioDirector.voice_bank = bank
	AudioDirector.voices_enabled = true
	var played: Dictionary = {}
	for speaker: StringName in [&"meir", &"rafi", &"officer_7"]:
		played[speaker] = AudioDirector.play_voice_for_speaker("KEY_P", speaker, Constants.BUS_VOICE)
	AudioDirector.stop_speech()
	assert_true(bool(played[&"meir"]), "Meir's line")
	assert_false(bool(played[&"rafi"]), "Rafi's own line is not made yet: subtitle only")
	assert_true(bool(played[&"officer_7"]), "an officer gets the line for every other unit")


func test_radio_message_plays_the_speakers_own_line() -> void:
	var rows: String = "ai_partner_cuffed__meir,AI_PARTNER_CUFFED,cuffed,meir,\nai_partner_cuffed__rafi,AI_PARTNER_CUFFED,cuffed,rafi,\n"
	_write_text(CSV_PATH, CSV_HEADER + rows + "ai_partner_cuffed,AI_PARTNER_CUFFED,cuffed,officer,\n")
	var bank: VoiceBank = _make_bank()
	assert_true(bank.start_generation())
	_write_wav(VOICE_DIR.path_join("ai_partner_cuffed__meir.wav"))
	assert_true(bank.stop_generation())
	AudioDirector.voice_bank = bank
	AudioDirector.voices_enabled = true
	var voiced: Dictionary = {}
	for speaker: StringName in [&"meir", &"rafi", &"officer_7"]:
		RadioSystem.reset()
		RadioSystem.say(speaker, "AI_PARTNER_CUFFED", RadioSystem.PRIORITY_URGENT, {"player": ""})
		RadioSystem._tick_messages(0.0)
		voiced[speaker] = bool(RadioSystem.current_message.get("voiced", false))
	RadioSystem.reset()
	AudioDirector.stop_radio()
	assert_true(bool(voiced[&"meir"]), "Meir's report plays Meir's recording")
	assert_false(bool(voiced[&"rafi"]), "Rafi's recording is not made yet: subtitle and radio click only")
	assert_false(bool(voiced[&"officer_7"]), "the line for other units is not made yet either")


func test_shipped_partner_lines_per_speaker() -> void:
	var bank: VoiceBank = VoiceBank.new()
	add_child(bank)
	var units: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/radio/units.json"))
	var partners: Array[String] = []
	for unit: Variant in units["units"]:
		if str((unit as Dictionary)["kind"]) == "partner":
			partners.append(str((unit as Dictionary)["id"]))
	assert_eq(partners.size(), 2, "two partners")
	var last_by_key: Dictionary = {}
	for row: PackedStringArray in DialogueDB.read_csv(VoiceBank.LINES_CSV_PATH):
		last_by_key[row[1]] = row[0]
	for key: String in ["AI_PARTNER_CUFFED", "AI_PARTNER_REVIVING", "AI_PARTNER_CHASING_ALONE", "AI_REQ_CHASE", "AI_KID_TAKEN_TO_CLUB"]:
		assert_true(bank.has_speaker_lines(key), "%s is recorded per speaker" % key)
		var rates: Dictionary = {}
		for partner: String in partners:
			var own: StringName = bank.get_line_id_for_key(key, StringName(partner))
			assert_eq(own, StringName(key.to_lower() + VoiceBank.SPEAKER_LINE_SEPARATOR + partner), "%s: %s's own line" % [key, partner])
			rates[bank.get_line_rate(bank.get_catalog_line(own))] = true
		var shared: StringName = bank.get_line_id_for_key(key, &"officer_1")
		assert_eq(shared, StringName(key.to_lower()), "%s: the line for every other unit" % key)
		assert_eq(str(bank.get_catalog_line(shared)["speaker"]), "officer")
		rates[bank.get_line_rate(bank.get_catalog_line(shared))] = true
		assert_eq(rates.size(), 3, "%s: made at three speeds" % key)
		assert_eq(str(last_by_key.get(key, "")), key.to_lower(), "RadioSystem's lookup by key gets the shared line")
	bank.queue_free()


# --- helpers ----------------------------------------------------------------------------------------------

func _make_bank(profiles_path: String = "", platform: String = "Windows") -> VoiceBank:
	var bank: VoiceBank = VoiceBank.new()
	bank.platform_name = platform
	bank.voice_dir = VOICE_DIR
	bank.lines_csv_path = CSV_PATH
	if not profiles_path.is_empty():
		bank.profiles_path = profiles_path
	bank.process_starter = func(exe: String, args: PackedStringArray) -> int:
		_started.append({"exe": exe, "args": args})
		return FAKE_PID
	bank.process_checker = func(_pid: int) -> bool: return _running
	bank.process_killer = func(pid: int) -> void: _killed.append(pid)
	add_child(bank)
	return bank


func _make_finished_bank() -> VoiceBank:
	var bank: VoiceBank = _make_bank()
	bank.start_generation()
	for line_id: String in ["line_a", "line_b", "line_c"]:
		_write_wav(VOICE_DIR.path_join(line_id + ".wav"))
	_write_text(VOICE_DIR.path_join(VoiceCommands.DONE_FILE), "OK\tsystem_speech\t0")
	_running = false
	bank.poll_job()
	_running = true
	return bank


func _ids(lines: Array[Dictionary]) -> Array[String]:
	var ids: Array[String] = []
	for line: Dictionary in lines:
		ids.append(str(line["id"]))
	return ids


func _clean_dir(path: String) -> void:
	var absolute: String = ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(absolute)
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(absolute.path_join(file_name))


func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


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
		file.store_16(0)
	file.close()

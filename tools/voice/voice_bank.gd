class_name VoiceBank
extends Node
## VoiceBank (CLAUDE.md §7.10): makes the radio voice lines on the player's own Windows computer with the
## built-in Hebrew voice, through PowerShell (see VoiceCommands), and hands their WAV paths to
## AudioDirector. AudioDirector instances this script as its child "VoiceBank" at startup
## (Constants.VOICE_BANK_SCRIPT_PATH), re-emits progress_changed / status_changed and decides WHEN the
## production job starts (after the automatic setup, never during the benchmark).
##
## Jobs (one at a time, PowerShell runs in the background through OS.create_process and is polled; the
## game never waits for it):
##   JOB_LIST_VOICES / JOB_SYSTEM_SPEECH / JOB_WINRT – the stage-0 voice test screen (one test sentence).
##   JOB_GENERATE – production: every line of res://data/voice/voice_lines.csv that is missing or changed.
##     lines.txt = "id TAB rate TAB text" (UTF-8, CSV order = priority order). System.Speech he-IL first,
##     the WinRT list as fallback, from the same command. Each sentence is written as <id>.part and renamed
##     to <id>.wav when complete. Progress = WAV files of this job written since it started (counted by
##     their modification time), re-emitted as AudioDirector.voice_progress(done, total) over all lines.
## manifest.json (next to the WAVs) remembers per line the hash of its spoken text and the rate it was
## made with: only lines whose text or rate changed are made again (text change: the old WAV is no longer
## played; rate change only, e.g. the speech-speed setting: the old WAV plays until the new one is ready).
## Speaker profiles (pitch, speed, spy) come from res://data/voice/voice_profiles.json. Spy lines are made
## only when spy_voice_approved is true there (family ear test); until then they are subtitles + a beep.
## For tests: platform_name, process_starter, process_checker, voice_dir, lines_csv_path and profiles_path
## can be replaced before the node enters the tree.

signal progress_changed(done: int, total: int)
signal status_changed(status: StringName)
## A job ended. result: {"job", "ok", "status", "seconds", "error", "started"} (+ "method", "made",
## "failed" for JOB_GENERATE).
signal job_finished(result: Dictionary)

const JOB_LIST_VOICES: StringName = &"list_voices"
const JOB_SYSTEM_SPEECH: StringName = &"system_speech"
const JOB_WINRT: StringName = &"winrt"
const JOB_GENERATE: StringName = &"generate"
const STATUS_UNKNOWN: StringName = &"unknown"
const STATUS_PREPARING: StringName = &"preparing"
const STATUS_READY: StringName = &"ready"
const STATUS_NO_HEBREW_VOICE: StringName = &"no_hebrew_voice"
const STATUS_FAILED: StringName = &"failed"
const STATUS_NOT_WINDOWS: StringName = &"not_windows"
## The player switched the voices off in the settings (AudioDirector sets it).
const STATUS_DISABLED: StringName = &"disabled"
const WINDOWS_PLATFORM: String = "Windows"
const WAV_EXTENSION: String = ".wav"
const LINES_CSV_PATH: String = "res://data/voice/voice_lines.csv"
const PROFILES_PATH: String = "res://data/voice/voice_profiles.json"
const MANIFEST_FILE: String = "manifest.json"
const MANIFEST_VERSION: int = 1
## Raise when the generation command changes the sound of every line (forces a full remake).
const GENERATOR_VERSION: int = 1
const POLL_INTERVAL_S: float = 0.25
const LIST_TIMEOUT_S: float = 45.0
const SPEECH_TIMEOUT_S: float = 90.0
## JOB_GENERATE: whole-job limit = base + per line; killed earlier if no new WAV appears for STALL_S.
const GENERATE_TIMEOUT_BASE_S: float = 120.0
const GENERATE_TIMEOUT_PER_LINE_S: float = 8.0
const GENERATE_STALL_S: float = 120.0
## While JOB_GENERATE runs, the manifest is saved at most this often (lines made survive a crash).
const MANIFEST_SAVE_INTERVAL_S: float = 10.0
const MSEC_PER_SECOND: float = 1000.0
## The stage-0 sentence is spoken at normal speed (System.Speech rate 0).
const TEST_LINE_RATE: int = 0
const CSV_MIN_COLUMNS: int = 4
const COLUMN_ID: int = 0
const COLUMN_TEXT_KEY: int = 1
const COLUMN_SPEAK_TEXT: int = 2
const COLUMN_SPEAKER: int = 3
const COLUMN_OVERRIDE: int = 4
## A rate no line can have (outside VoiceCommands.RATE_MIN..RATE_MAX): marks an entry for remaking.
const FORCE_REMAKE_RATE: int = 99
## A line made once per speaker has the id <key>__<speaker> (tools/voice/build_voice_lines.py).
const SPEAKER_LINE_SEPARATOR: String = "__"

var platform_name: String = OS.get_name()
## Callable(exe: String, args: PackedStringArray) -> int (pid, or -1). Default: OS.create_process.
var process_starter: Callable = Callable()
## Callable(pid: int) -> bool (still running). Default: OS.is_process_running.
var process_checker: Callable = Callable()
## Callable(pid: int) -> void (stop the process). Default: OS.kill. Tests set it so no real pid is touched.
var process_killer: Callable = Callable()
var voice_dir: String = Constants.VOICE_DIR
var lines_csv_path: String = LINES_CSV_PATH
var profiles_path: String = PROFILES_PATH
var status: StringName = STATUS_UNKNOWN
var last_result: Dictionary = {}
## The last request given to the process starter: {"exe", "args", "env"} (shown in tests and the report).
var last_request: Dictionary = {}
## Speech-speed setting factor (GameSettings.SPEECH_SPEED_FACTORS); part of every line's rate.
var speech_speed_factor: float = 1.0

var _job_active: bool = false
var _job_kind: StringName = &""
var _job_pid: int = -1
var _job_started_ms: int = 0
var _job_started_unix: int = 0
var _job_timeout_ms: int = 0
var _job_last_progress_ms: int = 0
var _job_lines: Array[Dictionary] = []
var _job_made: Dictionary = {}
var _poll_timer: float = 0.0
var _manifest_saved_ms: int = 0
var _catalog_loaded: bool = false
## [{"id", "text_key", "speak_text", "speaker"}] in CSV order.
var _catalog: Array[Dictionary] = []
## line id (String) -> index in _catalog.
var _catalog_index: Dictionary = {}
## text key (String) -> line id (StringName).
var _key_index: Dictionary = {}
## text key (String) -> {speaker (String): line id (StringName)} for subtitles recorded once per speaker.
var _speaker_index: Dictionary = {}
## text key (String) -> line id (StringName) of the last line that is not one speaker's own (any other unit).
var _shared_index: Dictionary = {}
var _profiles: Dictionary = {}
var _profiles_loaded: bool = false
## {"version", "generator", "method", "lines": {id: {"hash", "rate"}}}.
var _manifest: Dictionary = {}
var _manifest_loaded: bool = false


func _ready() -> void:
	set_process(false)
	if not is_supported():
		status = STATUS_NOT_WINDOWS
	elif _all_lines_have_wav():
		status = STATUS_READY
	_announce.call_deferred()


func _process(delta: float) -> void:
	_poll_timer += delta
	if _poll_timer < POLL_INTERVAL_S:
		return
	_poll_timer = 0.0
	poll_job()


func _exit_tree() -> void:
	if _job_active and _job_kind == JOB_GENERATE:
		_collect_made_lines()
		save_manifest()
		if _is_running(_job_pid):
			_kill_process(_job_pid)
		_job_active = false


## True on Windows (PowerShell and the Windows voices exist only there).
func is_supported() -> bool:
	return platform_name == WINDOWS_PLATFORM


## The stage-0 test lines: [{"id", "rate", "text"}] (the dispatch test sentence of the voice test screen).
func get_lines() -> Array[Dictionary]:
	return [{"id": String(Constants.VOICE_TEST_LINE_ID), "rate": TEST_LINE_RATE, "text": tr(Constants.VOICE_TEST_LINE_KEY)}]


# --- catalog and profiles ---------------------------------------------------------------------------------

## Reloads voice_lines.csv (line_id, text_key, speak_text, speaker[, speak_override]). Returns the line count.
func reload_catalog() -> int:
	_catalog.clear()
	_catalog_index.clear()
	_key_index.clear()
	_speaker_index.clear()
	_shared_index.clear()
	_catalog_loaded = true
	for row: PackedStringArray in DialogueDB.read_csv(lines_csv_path):
		if row.size() < CSV_MIN_COLUMNS:
			continue
		var line_id: String = row[COLUMN_ID].strip_edges()
		if line_id.is_empty() or _catalog_index.has(line_id):
			continue
		var speak_text: String = row[COLUMN_SPEAK_TEXT].strip_edges()
		if row.size() > COLUMN_OVERRIDE and not row[COLUMN_OVERRIDE].strip_edges().is_empty():
			speak_text = row[COLUMN_OVERRIDE].strip_edges()
		if speak_text.is_empty():
			continue
		var text_key: String = row[COLUMN_TEXT_KEY].strip_edges()
		var speaker: String = row[COLUMN_SPEAKER].strip_edges()
		_catalog_index[line_id] = _catalog.size()
		_key_index[text_key] = StringName(line_id)
		if not speaker.is_empty() and line_id.ends_with(SPEAKER_LINE_SEPARATOR + speaker):
			if not _speaker_index.has(text_key):
				_speaker_index[text_key] = {}
			(_speaker_index[text_key] as Dictionary)[speaker] = StringName(line_id)
		else:
			_shared_index[text_key] = StringName(line_id)
		_catalog.append({"id": line_id, "text_key": text_key, "speak_text": speak_text, "speaker": speaker})
	return _catalog.size()


## Every line of the catalog (loaded on first use).
func get_catalog() -> Array[Dictionary]:
	_ensure_catalog()
	return _catalog


## One catalog line by id, {} if unknown.
func get_catalog_line(line_id: StringName) -> Dictionary:
	_ensure_catalog()
	var key: String = String(line_id)
	if not _catalog_index.has(key):
		return {}
	var index: int = _catalog_index[key]
	return _catalog[index]


## The voice line that speaks a subtitle key (&"" if none). With [param speaker], a subtitle recorded once per
## speaker gives his own line, else the line for every other unit, else &"" (a subtitle that names the
## speaker's call sign has no line for other units: no voice rather than another unit's call sign).
func get_line_id_for_key(text_key: String, speaker: StringName = &"") -> StringName:
	_ensure_catalog()
	if speaker != &"" and _speaker_index.has(text_key):
		var own: Dictionary = _speaker_index[text_key]
		if own.has(String(speaker)):
			return own[String(speaker)] as StringName
		return _shared_index.get(text_key, &"") as StringName
	return _key_index.get(text_key, &"")


## True if the subtitle is recorded once per speaker (the AI partners' reports with their own call sign).
func has_speaker_lines(text_key: String) -> bool:
	_ensure_catalog()
	return _speaker_index.has(text_key)


## Speaker profile {"pitch", "speed", "spy"} (the "default" profile for unknown speakers).
func get_profile(speaker: String) -> Dictionary:
	_ensure_profiles()
	var speakers: Dictionary = _profiles.get("speakers", {})
	var default_profile: Dictionary = _profiles.get("default", {})
	var profile: Dictionary = speakers.get(speaker, default_profile)
	return {
		"pitch": float(profile.get("pitch", 1.0)),
		"speed": float(profile.get("speed", 1.0)),
		"spy": bool(profile.get("spy", false)),
	}


## True once the high spy voice passed the family's ear test (voice_profiles.json spy_voice_approved).
func is_spy_voice_approved() -> bool:
	_ensure_profiles()
	return bool(_profiles.get("spy_voice_approved", false))


## True if [param line_id] is spoken by a spy (subtitles + beep while the spy voice is not approved).
func is_spy_line(line_id: StringName) -> bool:
	var line: Dictionary = get_catalog_line(line_id)
	if line.is_empty():
		return false
	return bool(get_profile(str(line["speaker"]))["spy"])


## Playback pitch_scale of a line (its speaker's profile; 1.0 for unknown lines).
func get_line_pitch(line_id: StringName) -> float:
	var line: Dictionary = get_catalog_line(line_id)
	if line.is_empty():
		return 1.0
	return float(get_profile(str(line["speaker"]))["pitch"])


## System.Speech rate for a speaker: generation speed = heard speed x speech-speed factor / pitch,
## because pitch_scale also speeds the playback up (§7.10).
static func rate_for(heard_speed: float, pitch: float, speed_factor: float) -> int:
	if pitch <= 0.0:
		return 0
	return VoiceCommands.rate_for_speed(heard_speed * speed_factor / pitch)


## Rate of one catalog line with the current speech-speed factor.
func get_line_rate(line: Dictionary) -> int:
	var profile: Dictionary = get_profile(str(line.get("speaker", "")))
	return rate_for(float(profile["speed"]), float(profile["pitch"]), speech_speed_factor)


## Hash of a spoken text (with the generator version): a changed hash means the WAV says other words.
static func text_hash(speak_text: String) -> String:
	return ("%d|%s" % [GENERATOR_VERSION, speak_text]).md5_text()


## The lines the production job makes: [{"id", "rate", "text", "hash"}], CSV order. Spy lines only when
## the spy voice is approved.
func get_production_lines() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var spies_ok: bool = is_spy_voice_approved()
	for line: Dictionary in get_catalog():
		if not spies_ok and bool(get_profile(str(line["speaker"]))["spy"]):
			continue
		var text: String = str(line["speak_text"])
		result.append({"id": str(line["id"]), "rate": get_line_rate(line), "text": text, "hash": text_hash(text)})
	return result


## Production lines that are missing, whose text changed or whose rate changed.
func get_stale_lines() -> Array[Dictionary]:
	_ensure_manifest()
	var entries: Dictionary = _manifest.get("lines", {})
	var stale: Array[Dictionary] = []
	for line: Dictionary in get_production_lines():
		var line_id: String = str(line["id"])
		var entry: Dictionary = entries.get(line_id, {})
		var has_wav: bool = FileAccess.file_exists(_wav_path(line_id))
		if not has_wav or str(entry.get("hash", "")) != str(line["hash"]) or int(entry.get("rate", 0)) != int(line["rate"]):
			stale.append(line)
	return stale


## True when every production line has an up-to-date WAV.
func is_up_to_date() -> bool:
	return get_stale_lines().is_empty()


## {"done", "total"}: production lines whose WAV says the current text, out of all production lines.
func count_ready_lines() -> Dictionary:
	var total: int = 0
	var done: int = 0
	for line: Dictionary in get_production_lines():
		total += 1
		if _has_current_wav(str(line["id"]), str(line["hash"])):
			done += 1
	return {"done": done, "total": total}


# --- manifest ---------------------------------------------------------------------------------------------

## Loads manifest.json from the voice folder (a fresh one if missing, unreadable or of another version).
func load_manifest() -> void:
	_manifest_loaded = true
	_manifest = {"version": MANIFEST_VERSION, "generator": GENERATOR_VERSION, "method": "", "lines": {}}
	var text: String = _read_text(voice_dir.path_join(MANIFEST_FILE))
	if text.is_empty():
		return
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return
	var data: Dictionary = parsed
	if int(data.get("version", 0)) != MANIFEST_VERSION or not data.get("lines") is Dictionary:
		return
	_manifest = data


## True when a manifest.json exists (voices were made before: not the first run).
func has_manifest() -> bool:
	return FileAccess.file_exists(voice_dir.path_join(MANIFEST_FILE))


## Sets status READY when every production line is current (idle only). Returns the status.
func refresh_status() -> StringName:
	if not is_supported():
		if status != STATUS_NOT_WINDOWS:
			_set_status(STATUS_NOT_WINDOWS)
	elif not is_busy() and is_up_to_date() and status != STATUS_READY:
		_set_status(STATUS_READY)
	return status


## Saves manifest.json atomically (.tmp, then rename). Returns the error.
func save_manifest() -> Error:
	_ensure_manifest()
	var absolute_dir: String = get_voice_dir_absolute()
	if not DirAccess.dir_exists_absolute(absolute_dir):
		var make_error: Error = DirAccess.make_dir_recursive_absolute(absolute_dir)
		if make_error != OK:
			return make_error
	var path: String = voice_dir.path_join(MANIFEST_FILE)
	var tmp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(_manifest, "\t"))
	file.close()
	_manifest_saved_ms = Time.get_ticks_msec()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(path))


## Forgets every made line (the WAVs stay and play until remade): the next job makes all lines again.
func forget_all() -> void:
	_ensure_manifest()
	var entries: Dictionary = _manifest.get("lines", {})
	for line_id: Variant in entries.keys():
		var entry: Dictionary = entries[line_id]
		entry["rate"] = FORCE_REMAKE_RATE
	save_manifest()


## The manifest entry of one line ({} if none): {"hash", "rate"}.
func get_manifest_entry(line_id: StringName) -> Dictionary:
	_ensure_manifest()
	var entries: Dictionary = _manifest.get("lines", {})
	return entries.get(String(line_id), {})


# --- playback contract ------------------------------------------------------------------------------------

## AudioDirector contract: path of the WAV of [param line_id], "" if there is none or it says an old text.
func get_wav_path(line_id: StringName) -> String:
	var key: String = String(line_id)
	var path: String = _wav_path(key)
	if not FileAccess.file_exists(path):
		return ""
	var line: Dictionary = get_catalog_line(line_id)
	if line.is_empty():
		return path
	return path if _has_current_wav(key, text_hash(str(line["speak_text"]))) else ""


## Absolute folder of the voice files (what PowerShell gets through the environment variable).
func get_voice_dir_absolute() -> String:
	return ProjectSettings.globalize_path(voice_dir)


## True while a PowerShell job runs.
func is_busy() -> bool:
	return _job_active


## Kind of the running job (&"" when idle).
func get_job_kind() -> StringName:
	return _job_kind if _job_active else &""


## The process request for a job: {"exe", "args", "env"} (no side effects; used by start_job and tests).
func build_request(job: StringName) -> Dictionary:
	var command: String = VoiceCommands.build_list_voices_command()
	if job == JOB_SYSTEM_SPEECH:
		command = VoiceCommands.build_system_speech_command()
	elif job == JOB_WINRT:
		command = VoiceCommands.build_winrt_command()
	elif job == JOB_GENERATE:
		command = VoiceCommands.build_generate_command()
	return {
		"exe": VoiceCommands.POWERSHELL_EXE,
		"args": VoiceCommands.build_args(command),
		"env": {VoiceCommands.ENV_VOICE_DIR: get_voice_dir_absolute()},
	}


## Starts the production job for every stale line. Returns false if nothing is stale (status READY) or it
## cannot start (see start_job).
func start_generation() -> bool:
	return start_job(JOB_GENERATE)


## Stops a running production job (the benchmark or the voice test needs the computer). Lines made so far
## stay in the manifest and play; the rest are made by the next start_generation(). job_finished carries
## {"status": STATUS_PREPARING, "stopped": true}. Returns true if a job was stopped.
func stop_generation() -> bool:
	if not _job_active or _job_kind != JOB_GENERATE:
		return false
	_collect_made_lines()
	save_manifest()
	if _is_running(_job_pid):
		_kill_process(_job_pid)
	_job_active = false
	set_process(false)
	_finish(JOB_GENERATE, false, STATUS_PREPARING, "stopped", _job_started_ms, {
		"method": "", "made": _job_made.size(), "failed": 0, "stopped": true,
	})
	return true


## Starts a job (JOB_LIST_VOICES, JOB_SYSTEM_SPEECH, JOB_WINRT or JOB_GENERATE). Returns false if it
## cannot start (not Windows, busy, nothing to make, folder or process error); job_finished then carries
## the reason (not when busy or when there was nothing to make).
func start_job(job: StringName) -> bool:
	if not is_supported():
		_finish(job, false, STATUS_NOT_WINDOWS, "not_windows", Time.get_ticks_msec())
		return false
	if is_busy():
		return false
	var started: int = Time.get_ticks_msec()
	var job_lines: Array[Dictionary] = []
	if job == JOB_GENERATE:
		job_lines = get_stale_lines()
		if job_lines.is_empty():
			_set_status(STATUS_READY)
			_emit_progress()
			return false
	var make_error: Error = DirAccess.make_dir_recursive_absolute(get_voice_dir_absolute())
	if make_error != OK:
		_finish(job, false, STATUS_FAILED, "voice folder: %s" % error_string(make_error), started)
		return false
	if job == JOB_GENERATE:
		var write_error: Error = VoiceCommands.write_lines_file(voice_dir, job_lines)
		if write_error != OK:
			_finish(job, false, STATUS_FAILED, "lines.txt: %s" % error_string(write_error), started)
			return false
		_remove_file(_done_file(job))
		_remove_file(_log_file(job))
		_drop_changed_texts(job_lines)
	elif job != JOB_LIST_VOICES:
		var write_test_error: Error = VoiceCommands.write_lines_file(voice_dir, get_lines())
		if write_test_error != OK:
			_finish(job, false, STATUS_FAILED, "lines.txt: %s" % error_string(write_test_error), started)
			return false
		_remove_file(_done_file(job))
		_remove_file(_log_file(job))
		for line: Dictionary in get_lines():
			_remove_file(_wav_path(str(line["id"])))
	else:
		_remove_file(voice_dir.path_join(VoiceCommands.VOICES_FILE))
	var request: Dictionary = build_request(job)
	last_request = request
	var env: Dictionary = request["env"]
	for key: String in env.keys():
		OS.set_environment(key, str(env[key]))
	var args: PackedStringArray = request["args"]
	var pid: int = _start_process(str(request["exe"]), args)
	if pid < 0:
		_finish(job, false, STATUS_FAILED, "powershell.exe did not start", started)
		return false
	_job_active = true
	_job_kind = job
	_job_pid = pid
	_job_started_ms = started
	_job_started_unix = int(Time.get_unix_time_from_system())
	_job_last_progress_ms = started
	_job_lines = job_lines
	_job_made.clear()
	var timeout_s: float = LIST_TIMEOUT_S if job == JOB_LIST_VOICES else SPEECH_TIMEOUT_S
	if job == JOB_GENERATE:
		timeout_s = GENERATE_TIMEOUT_BASE_S + GENERATE_TIMEOUT_PER_LINE_S * float(job_lines.size())
	_job_timeout_ms = roundi(timeout_s * MSEC_PER_SECOND)
	_poll_timer = 0.0
	if job != JOB_LIST_VOICES:
		_set_status(STATUS_PREPARING)
		_emit_progress()
	set_process(true)
	return true


## Checks the running job once (called every POLL_INTERVAL_S; tests call it directly).
func poll_job() -> void:
	if not _job_active:
		set_process(false)
		return
	var job: StringName = _job_kind
	var started: int = _job_started_ms
	var running: bool = _is_running(_job_pid)
	var now: int = Time.get_ticks_msec()
	if job == JOB_GENERATE:
		if _collect_made_lines() > 0:
			_job_last_progress_ms = now
			_emit_progress()
			if now - _manifest_saved_ms > roundi(MANIFEST_SAVE_INTERVAL_S * MSEC_PER_SECOND):
				save_manifest()
	elif job != JOB_LIST_VOICES:
		_emit_progress()
	var timed_out: bool = now - started > _job_timeout_ms
	if job == JOB_GENERATE and now - _job_last_progress_ms > roundi(GENERATE_STALL_S * MSEC_PER_SECOND):
		timed_out = true
	if running and not timed_out:
		return
	if running and timed_out:
		_kill_process(_job_pid)
	_job_active = false
	set_process(false)
	if job == JOB_LIST_VOICES:
		var listed: bool = FileAccess.file_exists(voice_dir.path_join(VoiceCommands.VOICES_FILE))
		_finish(job, listed, status, "" if listed else ("timeout" if timed_out else "voices.txt missing"), started)
		return
	var done: Dictionary = VoiceCommands.parse_done(_read_text(_done_file(job)))
	if job == JOB_GENERATE:
		_finish_generate(done, timed_out, started)
		return
	var result: String = str(done["result"])
	var has_wav: bool = _all_lines_have_wav()
	if result == VoiceCommands.RESULT_OK and has_wav:
		_finish(job, true, STATUS_READY, "", started)
	elif result == VoiceCommands.RESULT_NO_HEBREW_VOICE:
		_finish(job, false, STATUS_NO_HEBREW_VOICE, VoiceCommands.RESULT_NO_HEBREW_VOICE, started)
	else:
		var error_text: String = _read_text(_log_file(job)).strip_edges()
		if error_text.is_empty():
			error_text = "timeout" if timed_out else ("done=%s wav=%s" % [result, has_wav])
		_finish(job, false, STATUS_FAILED, error_text, started)


## Parsed voices.txt of the last listing (see VoiceCommands.parse_voices), empty lists if none.
func read_voices() -> Dictionary:
	return VoiceCommands.parse_voices(_read_text(voice_dir.path_join(VoiceCommands.VOICES_FILE)))


## log.txt of the last production job (per-line errors, "id TAB message"), "" if none.
func read_generation_log() -> String:
	return _read_text(_log_file(JOB_GENERATE)).strip_edges()


func _finish_generate(done: Dictionary, timed_out: bool, started: int) -> void:
	_collect_made_lines()
	var result: String = str(done["result"])
	var method: String = str(done["method"])
	if result == VoiceCommands.RESULT_OK and not method.is_empty():
		_manifest["method"] = method
	save_manifest()
	var made: int = _job_made.size()
	var new_status: StringName = STATUS_FAILED
	var error_text: String = ""
	if result == VoiceCommands.RESULT_NO_HEBREW_VOICE:
		new_status = STATUS_NO_HEBREW_VOICE
		error_text = VoiceCommands.RESULT_NO_HEBREW_VOICE
	elif made > 0:
		new_status = STATUS_READY
		if result != VoiceCommands.RESULT_OK:
			error_text = "timeout" if timed_out else "stopped early"
	else:
		error_text = read_generation_log()
		if error_text.is_empty():
			error_text = "timeout" if timed_out else "done=%s" % result
	_finish(JOB_GENERATE, new_status == STATUS_READY, new_status, error_text, started, {
		"method": method, "made": made, "failed": maxi(_job_lines.size() - made, 0),
	})


## Marks every job line whose WAV was written since the job started as made (manifest updated).
## Returns how many new lines were found.
func _collect_made_lines() -> int:
	_ensure_manifest()
	var entries: Dictionary = _manifest.get("lines", {})
	var found: int = 0
	for line: Dictionary in _job_lines:
		var line_id: String = str(line["id"])
		if _job_made.has(line_id):
			continue
		var path: String = _wav_path(line_id)
		if not FileAccess.file_exists(path):
			continue
		if FileAccess.get_modified_time(path) < _job_started_unix:
			continue
		_job_made[line_id] = true
		entries[line_id] = {"hash": str(line["hash"]), "rate": int(line["rate"])}
		found += 1
	_manifest["lines"] = entries
	return found


## Lines whose TEXT changed lose their manifest entry and old WAV (they must not say old words); lines
## whose rate changed keep playing the old WAV until the new one is ready.
func _drop_changed_texts(job_lines: Array[Dictionary]) -> void:
	_ensure_manifest()
	var entries: Dictionary = _manifest.get("lines", {})
	for line: Dictionary in job_lines:
		var line_id: String = str(line["id"])
		var entry: Dictionary = entries.get(line_id, {})
		if entry.is_empty() or str(entry.get("hash", "")) == str(line["hash"]):
			continue
		entries.erase(line_id)
		_remove_file(_wav_path(line_id))
	_manifest["lines"] = entries


func _has_current_wav(line_id: String, expected_hash: String) -> bool:
	if not FileAccess.file_exists(_wav_path(line_id)):
		return false
	var entry: Dictionary = get_manifest_entry(StringName(line_id))
	return str(entry.get("hash", "")) == expected_hash


func _emit_progress() -> void:
	if _job_kind == JOB_GENERATE or (not _job_active and _catalog_loaded):
		var counts: Dictionary = count_ready_lines()
		progress_changed.emit(int(counts["done"]), int(counts["total"]))
	else:
		progress_changed.emit(_count_wavs(), get_lines().size())


func _finish(job: StringName, ok: bool, new_status: StringName, error: String, started: int,
		extra: Dictionary = {}) -> void:
	last_result = {
		"job": job, "ok": ok, "status": new_status, "error": error,
		"seconds": float(Time.get_ticks_msec() - started) / MSEC_PER_SECOND, "started": started,
	}
	last_result.merge(extra, true)
	if job != JOB_LIST_VOICES or new_status == STATUS_NOT_WINDOWS:
		_set_status(new_status)
		_emit_progress()
	job_finished.emit(last_result)


func _set_status(new_status: StringName) -> void:
	status = new_status
	status_changed.emit(new_status)


func _announce() -> void:
	status_changed.emit(status)


func _ensure_catalog() -> void:
	if not _catalog_loaded:
		reload_catalog()


func _ensure_profiles() -> void:
	if _profiles_loaded:
		return
	_profiles_loaded = true
	var parsed: Variant = JSON.parse_string(_read_text(profiles_path))
	_profiles = parsed if parsed is Dictionary else {}


func _ensure_manifest() -> void:
	if not _manifest_loaded:
		load_manifest()


func _start_process(exe: String, args: PackedStringArray) -> int:
	if process_starter.is_valid():
		var pid: int = type_convert(process_starter.call(exe, args), TYPE_INT)
		return pid
	return OS.create_process(exe, args, false)


func _is_running(pid: int) -> bool:
	if process_checker.is_valid():
		var running: bool = type_convert(process_checker.call(pid), TYPE_BOOL)
		return running
	return OS.is_process_running(pid)


func _kill_process(pid: int) -> void:
	if pid <= 0:
		return
	if process_killer.is_valid():
		process_killer.call(pid)
		return
	OS.kill(pid)


func _wav_path(line_id: String) -> String:
	return voice_dir.path_join(line_id + WAV_EXTENSION)


func _done_file(job: StringName) -> String:
	var file_name: String = VoiceCommands.DONE_ALT_FILE if job == JOB_WINRT else VoiceCommands.DONE_FILE
	return voice_dir.path_join(file_name)


func _log_file(job: StringName) -> String:
	var file_name: String = VoiceCommands.LOG_ALT_FILE if job == JOB_WINRT else VoiceCommands.LOG_FILE
	return voice_dir.path_join(file_name)


func _count_wavs() -> int:
	var count: int = 0
	for line: Dictionary in get_lines():
		if FileAccess.file_exists(_wav_path(str(line["id"]))):
			count += 1
	return count


func _all_lines_have_wav() -> bool:
	return _count_wavs() == get_lines().size()


func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

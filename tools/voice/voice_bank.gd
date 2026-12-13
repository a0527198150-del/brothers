class_name VoiceBank
extends Node
## VoiceBank (CLAUDE.md §7.10): makes the radio voice lines on the player's own Windows computer with the
## built-in Hebrew voice, through PowerShell (see VoiceCommands), and hands their WAV paths to
## AudioDirector. AudioDirector instances this script as its child "VoiceBank" at startup
## (Constants.VOICE_BANK_SCRIPT_PATH) and re-emits progress_changed / status_changed.
## Stage 0 has one line (Constants.VOICE_TEST_LINE_ID). Nothing runs by itself at startup: the voice test
## screen starts the jobs (list voices, System.Speech, the WinRT alternative). The process runs in the
## background (OS.create_process) and is polled; the game never waits for it.
## For tests: platform_name, process_starter, process_checker and voice_dir can be replaced.

signal progress_changed(done: int, total: int)
signal status_changed(status: StringName)
## A job ended. result: {"job", "ok", "status", "seconds", "error", "started"}.
signal job_finished(result: Dictionary)

const JOB_LIST_VOICES: StringName = &"list_voices"
const JOB_SYSTEM_SPEECH: StringName = &"system_speech"
const JOB_WINRT: StringName = &"winrt"
const STATUS_UNKNOWN: StringName = &"unknown"
const STATUS_PREPARING: StringName = &"preparing"
const STATUS_READY: StringName = &"ready"
const STATUS_NO_HEBREW_VOICE: StringName = &"no_hebrew_voice"
const STATUS_FAILED: StringName = &"failed"
const STATUS_NOT_WINDOWS: StringName = &"not_windows"
const WINDOWS_PLATFORM: String = "Windows"
const WAV_EXTENSION: String = ".wav"
const POLL_INTERVAL_S: float = 0.25
const LIST_TIMEOUT_S: float = 45.0
const SPEECH_TIMEOUT_S: float = 90.0
const MSEC_PER_SECOND: float = 1000.0
## The stage-0 sentence is spoken at normal speed (System.Speech rate 0).
const TEST_LINE_RATE: int = 0

var platform_name: String = OS.get_name()
## Callable(exe: String, args: PackedStringArray) -> int (pid, or -1). Default: OS.create_process.
var process_starter: Callable = Callable()
## Callable(pid: int) -> bool (still running). Default: OS.is_process_running.
var process_checker: Callable = Callable()
var voice_dir: String = Constants.VOICE_DIR
var status: StringName = STATUS_UNKNOWN
var last_result: Dictionary = {}
## The last request given to the process starter: {"exe", "args", "env"} (shown in tests and the report).
var last_request: Dictionary = {}

var _job_active: bool = false
var _job_kind: StringName = &""
var _job_pid: int = -1
var _job_started_ms: int = 0
var _job_timeout_ms: int = 0
var _poll_timer: float = 0.0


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


## True on Windows (PowerShell and the Windows voices exist only there).
func is_supported() -> bool:
	return platform_name == WINDOWS_PLATFORM


## The lines this bank makes: [{"id", "rate", "text"}]. Stage 0: the dispatch test sentence.
func get_lines() -> Array[Dictionary]:
	return [{"id": String(Constants.VOICE_TEST_LINE_ID), "rate": TEST_LINE_RATE, "text": tr(Constants.VOICE_TEST_LINE_KEY)}]


## AudioDirector contract: path of the WAV of [param line_id], "" if it was not made yet.
func get_wav_path(line_id: StringName) -> String:
	var path: String = voice_dir.path_join(String(line_id) + WAV_EXTENSION)
	return path if FileAccess.file_exists(path) else ""


## Absolute folder of the voice files (what PowerShell gets through the environment variable).
func get_voice_dir_absolute() -> String:
	return ProjectSettings.globalize_path(voice_dir)


## True while a PowerShell job runs.
func is_busy() -> bool:
	return _job_active


## The process request for a job: {"exe", "args", "env"} (no side effects; used by start_job and tests).
func build_request(job: StringName) -> Dictionary:
	var command: String = VoiceCommands.build_list_voices_command()
	if job == JOB_SYSTEM_SPEECH:
		command = VoiceCommands.build_system_speech_command()
	elif job == JOB_WINRT:
		command = VoiceCommands.build_winrt_command()
	return {
		"exe": VoiceCommands.POWERSHELL_EXE,
		"args": VoiceCommands.build_args(command),
		"env": {VoiceCommands.ENV_VOICE_DIR: get_voice_dir_absolute()},
	}


## Starts a job (JOB_LIST_VOICES, JOB_SYSTEM_SPEECH or JOB_WINRT). Returns false if it cannot start
## (not Windows, busy, folder or process error); job_finished then carries the reason.
func start_job(job: StringName) -> bool:
	if not is_supported():
		_finish(job, false, STATUS_NOT_WINDOWS, "not_windows", Time.get_ticks_msec())
		return false
	if is_busy():
		return false
	var started: int = Time.get_ticks_msec()
	var make_error: Error = DirAccess.make_dir_recursive_absolute(get_voice_dir_absolute())
	if make_error != OK:
		_finish(job, false, STATUS_FAILED, "voice folder: %s" % error_string(make_error), started)
		return false
	if job != JOB_LIST_VOICES:
		var write_error: Error = VoiceCommands.write_lines_file(voice_dir, get_lines())
		if write_error != OK:
			_finish(job, false, STATUS_FAILED, "lines.txt: %s" % error_string(write_error), started)
			return false
		_remove_file(_done_file(job))
		_remove_file(_log_file(job))
		for line: Dictionary in get_lines():
			_remove_file(voice_dir.path_join(str(line["id"]) + WAV_EXTENSION))
		_set_status(STATUS_PREPARING)
		progress_changed.emit(0, get_lines().size())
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
	_job_timeout_ms = roundi((LIST_TIMEOUT_S if job == JOB_LIST_VOICES else SPEECH_TIMEOUT_S) * MSEC_PER_SECOND)
	_poll_timer = 0.0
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
	if job != JOB_LIST_VOICES:
		progress_changed.emit(_count_wavs(), get_lines().size())
	var timed_out: bool = Time.get_ticks_msec() - started > _job_timeout_ms
	if running and not timed_out:
		return
	if running and timed_out:
		OS.kill(_job_pid)
	_job_active = false
	set_process(false)
	if job == JOB_LIST_VOICES:
		var listed: bool = FileAccess.file_exists(voice_dir.path_join(VoiceCommands.VOICES_FILE))
		_finish(job, listed, status, "" if listed else ("timeout" if timed_out else "voices.txt missing"), started)
		return
	var done_text: String = _read_text(_done_file(job)).strip_edges()
	var has_wav: bool = _all_lines_have_wav()
	if done_text == VoiceCommands.RESULT_OK and has_wav:
		_finish(job, true, STATUS_READY, "", started)
	elif done_text == VoiceCommands.RESULT_NO_HEBREW_VOICE:
		_finish(job, false, STATUS_NO_HEBREW_VOICE, VoiceCommands.RESULT_NO_HEBREW_VOICE, started)
	else:
		var error_text: String = _read_text(_log_file(job)).strip_edges()
		if error_text.is_empty():
			error_text = "timeout" if timed_out else ("done=%s wav=%s" % [done_text, has_wav])
		_finish(job, false, STATUS_FAILED, error_text, started)


## Parsed voices.txt of the last listing (see VoiceCommands.parse_voices), empty lists if none.
func read_voices() -> Dictionary:
	return VoiceCommands.parse_voices(_read_text(voice_dir.path_join(VoiceCommands.VOICES_FILE)))


func _finish(job: StringName, ok: bool, new_status: StringName, error: String, started: int) -> void:
	last_result = {
		"job": job, "ok": ok, "status": new_status, "error": error,
		"seconds": float(Time.get_ticks_msec() - started) / MSEC_PER_SECOND, "started": started,
	}
	if job != JOB_LIST_VOICES or new_status == STATUS_NOT_WINDOWS:
		_set_status(new_status)
		progress_changed.emit(_count_wavs(), get_lines().size())
	job_finished.emit(last_result)


func _set_status(new_status: StringName) -> void:
	status = new_status
	status_changed.emit(new_status)


func _announce() -> void:
	status_changed.emit(status)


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


func _done_file(job: StringName) -> String:
	var file_name: String = VoiceCommands.DONE_ALT_FILE if job == JOB_WINRT else VoiceCommands.DONE_FILE
	return voice_dir.path_join(file_name)


func _log_file(job: StringName) -> String:
	var file_name: String = VoiceCommands.LOG_ALT_FILE if job == JOB_WINRT else VoiceCommands.LOG_FILE
	return voice_dir.path_join(file_name)


func _count_wavs() -> int:
	var count: int = 0
	for line: Dictionary in get_lines():
		if FileAccess.file_exists(voice_dir.path_join(str(line["id"]) + WAV_EXTENSION)):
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

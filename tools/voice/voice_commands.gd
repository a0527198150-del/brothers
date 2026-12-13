class_name VoiceCommands
extends RefCounted
## PowerShell command texts for the VoiceBank (CLAUDE.md §7.10, partG "radio voices"). They run as
##   powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -Command <text>
## – a command, never a .ps1 file (Execution Policy) and never -EncodedCommand (antivirus); no registry.
## The command texts are one line, ASCII only, with single quotes only (no double quotes, so the Windows
## command-line quoting cannot break them). Paths never appear in the command: the voice folder comes from
## the environment variable ENV_VOICE_DIR (Unicode-safe for a Hebrew user name), the sentences from
## lines.txt (UTF-8, one line per sentence: id TAB rate TAB text). Files are read and written with .NET
## (UTF-8 without BOM); PowerShell cmdlets that take a path use -LiteralPath.
## The Windows.Media.SpeechSynthesis (WinRT) parts are written for PowerShell 5.1 but are UNTESTED: this
## build machine is Linux. Stage 0 exists to try them on the family's computer.

const POWERSHELL_EXE: String = "powershell.exe"
const ENV_VOICE_DIR: String = "TRUMDOR_VOICE_DIR"
const LINES_FILE: String = "lines.txt"
const VOICES_FILE: String = "voices.txt"
const DONE_FILE: String = "done.txt"
const DONE_ALT_FILE: String = "done_alt.txt"
const LOG_FILE: String = "log.txt"
const LOG_ALT_FILE: String = "log_alt.txt"
const RESULT_OK: String = "OK"
const RESULT_NO_HEBREW_VOICE: String = "NO_HEBREW_VOICE"
const RESULT_FAILED: String = "FAILED"
const HEBREW_CULTURE: String = "he-IL"
const FIELD_SEPARATOR: String = "\t"
## Rate range of System.Speech (SpeechSynthesizer.Rate).
const RATE_MIN: int = -10
const RATE_MAX: int = 10
## Speed of System.Speech per rate step: speed = RATE_SPEED_BASE ^ (rate / RATE_MAX), so about 3x at +10
## and 1/3 at -10 (Microsoft's documented range). To be checked by ear on the family's computer (§7.10).
const RATE_SPEED_BASE: float = 3.0
## WinRT SpeakingRate limits (1.0 = normal).
const WINRT_RATE_MIN: float = 0.5
const WINRT_RATE_MAX: float = 6.0
## A sentence is written to <id>.part and renamed to <id>.wav only when it is complete, so the game never
## loads a half-written file.
const PART_EXTENSION: String = ".part"
const METHOD_SYSTEM_SPEECH: String = "system_speech"
const METHOD_WINRT: String = "winrt"

const _PREAMBLE: String = "$ErrorActionPreference = 'Stop'; $d = $env:%s; $enc = New-Object System.Text.UTF8Encoding($false); "

const _LIST_BODY: String = "$out = [System.IO.Path]::Combine($d, '%s'); $lines = New-Object System.Collections.Generic.List[string]; try { Add-Type -AssemblyName System.Speech; $s = New-Object System.Speech.Synthesis.SpeechSynthesizer; foreach ($v in $s.GetInstalledVoices()) { $i = $v.VoiceInfo; $lines.Add(('OLD' + [char]9 + $i.Name + [char]9 + $i.Culture.Name + [char]9 + $i.Gender + [char]9 + $v.Enabled)) }; $s.Dispose() } catch { $lines.Add(('ERR_OLD' + [char]9 + ($_.Exception.Message -replace '\\s+', ' '))) }; try { [void][Windows.Media.SpeechSynthesis.SpeechSynthesizer,Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime]; foreach ($v in [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices) { $lines.Add(('NEW' + [char]9 + $v.DisplayName + [char]9 + $v.Language + [char]9 + $v.Gender + [char]9 + 'True')) } } catch { $lines.Add(('ERR_NEW' + [char]9 + ($_.Exception.Message -replace '\\s+', ' '))) }; $lines.Add('END'); [System.IO.File]::WriteAllLines($out, $lines.ToArray(), $enc)"

const _SPEECH_BODY: String = "$done = [System.IO.Path]::Combine($d, '%s'); $log = [System.IO.Path]::Combine($d, '%s'); try { if (-not (Test-Path -LiteralPath $d)) { throw 'voice folder missing' }; Add-Type -AssemblyName System.Speech; $s = New-Object System.Speech.Synthesis.SpeechSynthesizer; $v = $s.GetInstalledVoices() | Where-Object { $_.Enabled -and $_.VoiceInfo.Culture.Name -eq '%s' } | Select-Object -First 1; if (-not $v) { [System.IO.File]::WriteAllText($done, '%s', $enc); exit 2 }; $s.SelectVoice($v.VoiceInfo.Name); $fmt = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(%d, [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen, [System.Speech.AudioFormat.AudioChannel]::Mono); foreach ($line in [System.IO.File]::ReadAllLines([System.IO.Path]::Combine($d, '%s'), [System.Text.Encoding]::UTF8)) { $parts = $line.Split([char[]]@([char]9), 3); if ($parts.Count -lt 3) { continue }; $s.Rate = [Math]::Max(%d, [Math]::Min(%d, [int]$parts[1])); $s.SetOutputToWaveFile([System.IO.Path]::Combine($d, $parts[0] + '.wav'), $fmt); $s.Speak($parts[2]) }; $s.SetOutputToNull(); $s.Dispose(); [System.IO.File]::WriteAllText($done, '%s', $enc) } catch { [System.IO.File]::WriteAllText($log, ($_.Exception.Message), $enc); [System.IO.File]::WriteAllText($done, '%s', $enc); exit 1 }"

const _WINRT_BODY: String = "$done = [System.IO.Path]::Combine($d, '%s'); $log = [System.IO.Path]::Combine($d, '%s'); try { if (-not (Test-Path -LiteralPath $d)) { throw 'voice folder missing' }; Add-Type -AssemblyName System.Runtime.WindowsRuntime; $asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]; [void][Windows.Media.SpeechSynthesis.SpeechSynthesizer,Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime]; [void][Windows.Storage.Streams.DataReader,Windows.Storage.Streams,ContentType=WindowsRuntime]; $voice = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices | Where-Object { $_.Language -eq '%s' } | Select-Object -First 1; if (-not $voice) { [System.IO.File]::WriteAllText($done, '%s', $enc); exit 2 }; $synth = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::new(); $synth.Voice = $voice; foreach ($line in [System.IO.File]::ReadAllLines([System.IO.Path]::Combine($d, '%s'), [System.Text.Encoding]::UTF8)) { $parts = $line.Split([char[]]@([char]9), 3); if ($parts.Count -lt 3) { continue }; try { $synth.Options.SpeakingRate = [Math]::Max(0.5, [Math]::Min(6.0, [Math]::Pow(3.0, [int]$parts[1] / 10.0))) } catch { }; $task = $asTask.MakeGenericMethod([Windows.Media.SpeechSynthesis.SpeechSynthesisStream]).Invoke($null, @($synth.SynthesizeTextToStreamAsync($parts[2]))); [void]$task.Wait(-1); $stream = $task.Result; $size = [uint32]$stream.Size; $reader = [Windows.Storage.Streams.DataReader]::new($stream.GetInputStreamAt(0)); $load = $asTask.MakeGenericMethod([uint32]).Invoke($null, @($reader.LoadAsync($size))); [void]$load.Wait(-1); $bytes = New-Object byte[] $size; $reader.ReadBytes($bytes); [System.IO.File]::WriteAllBytes([System.IO.Path]::Combine($d, $parts[0] + '.wav'), $bytes); $reader.Dispose(); $stream.Dispose() }; $synth.Dispose(); [System.IO.File]::WriteAllText($done, '%s', $enc) } catch { [System.IO.File]::WriteAllText($log, ($_.Exception.Message), $enc); [System.IO.File]::WriteAllText($done, '%s', $enc); exit 1 }"


## The production command (JOB_GENERATE): System.Speech with the he-IL voice first; if it has no Hebrew voice
## (or every sentence failed), the WinRT list from the same command. Per sentence: <id>.part -> <id>.wav,
## errors appended to log.txt ("id TAB message") and counted. done.txt: "OK TAB method TAB failed_count",
## "NO_HEBREW_VOICE" (a list was read and had no Hebrew voice) or "FAILED" (neither list could be read).
const _GENERATE_SETUP: String = "try { $done = [System.IO.Path]::Combine($d, '%s'); $log = [System.IO.Path]::Combine($d, '%s'); $method = ''; $checked = 0; $failed = 0; $ok = 0; $lines = [System.IO.File]::ReadAllLines([System.IO.Path]::Combine($d, '%s'), [System.Text.Encoding]::UTF8); "
const _GENERATE_SAPI: String = "try { Add-Type -AssemblyName System.Speech; $s = New-Object System.Speech.Synthesis.SpeechSynthesizer; $v = $s.GetInstalledVoices() | Where-Object { $_.Enabled -and $_.VoiceInfo.Culture.Name -eq '%s' } | Select-Object -First 1; $checked++; if ($v) { $method = '%s'; $s.SelectVoice($v.VoiceInfo.Name); $fmt = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(%d, [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen, [System.Speech.AudioFormat.AudioChannel]::Mono); foreach ($line in $lines) { $p = $line.Split([char[]]@([char]9), 3); if ($p.Count -lt 3) { continue }; try { $tmp = [System.IO.Path]::Combine($d, $p[0] + '%s'); $wav = [System.IO.Path]::Combine($d, $p[0] + '.wav'); $s.Rate = [Math]::Max(%d, [Math]::Min(%d, [int]$p[1])); $s.SetOutputToWaveFile($tmp, $fmt); $s.Speak($p[2]); $s.SetOutputToNull(); if ([System.IO.File]::Exists($wav)) { [System.IO.File]::Delete($wav) }; [System.IO.File]::Move($tmp, $wav); $ok++ } catch { $failed++; try { $s.SetOutputToNull() } catch { }; [System.IO.File]::AppendAllText($log, ($p[0] + [char]9 + ($_.Exception.Message -replace '\\s+', ' ') + [char]10), $enc) } }; if ($ok -eq 0) { $method = ''; $failed = 0 } }; $s.Dispose() } catch { [System.IO.File]::AppendAllText($log, ('%s' + [char]9 + ($_.Exception.Message -replace '\\s+', ' ') + [char]10), $enc) }; "
const _GENERATE_WINRT: String = "if ($method -eq '') { try { Add-Type -AssemblyName System.Runtime.WindowsRuntime; $asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]; [void][Windows.Media.SpeechSynthesis.SpeechSynthesizer,Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime]; [void][Windows.Storage.Streams.DataReader,Windows.Storage.Streams,ContentType=WindowsRuntime]; $voice = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices | Where-Object { $_.Language -eq '%s' } | Select-Object -First 1; $checked++; if ($voice) { $method = '%s'; $synth = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::new(); $synth.Voice = $voice; foreach ($line in $lines) { $p = $line.Split([char[]]@([char]9), 3); if ($p.Count -lt 3) { continue }; try { $tmp = [System.IO.Path]::Combine($d, $p[0] + '%s'); $wav = [System.IO.Path]::Combine($d, $p[0] + '.wav'); try { $synth.Options.SpeakingRate = [Math]::Max(%s, [Math]::Min(%s, [Math]::Pow(%s, [int]$p[1] / %s))) } catch { }; $task = $asTask.MakeGenericMethod([Windows.Media.SpeechSynthesis.SpeechSynthesisStream]).Invoke($null, @($synth.SynthesizeTextToStreamAsync($p[2]))); [void]$task.Wait(-1); $stream = $task.Result; $size = [uint32]$stream.Size; $reader = [Windows.Storage.Streams.DataReader]::new($stream.GetInputStreamAt(0)); $load = $asTask.MakeGenericMethod([uint32]).Invoke($null, @($reader.LoadAsync($size))); [void]$load.Wait(-1); $bytes = New-Object byte[] $size; $reader.ReadBytes($bytes); $reader.Dispose(); $stream.Dispose(); [System.IO.File]::WriteAllBytes($tmp, $bytes); if ([System.IO.File]::Exists($wav)) { [System.IO.File]::Delete($wav) }; [System.IO.File]::Move($tmp, $wav); $ok++ } catch { $failed++; [System.IO.File]::AppendAllText($log, ($p[0] + [char]9 + ($_.Exception.Message -replace '\\s+', ' ') + [char]10), $enc) } }; $synth.Dispose() } } catch { [System.IO.File]::AppendAllText($log, ('%s' + [char]9 + ($_.Exception.Message -replace '\\s+', ' ') + [char]10), $enc) } }; "
const _GENERATE_RESULT: String = "if ($method -eq '') { if ($checked -gt 0) { [System.IO.File]::WriteAllText($done, '%s', $enc); exit 2 }; [System.IO.File]::WriteAllText($done, '%s', $enc); exit 1 }; [System.IO.File]::WriteAllText($done, ('%s' + [char]9 + $method + [char]9 + $failed), $enc) } catch { try { [System.IO.File]::AppendAllText($log, ('setup' + [char]9 + ($_.Exception.Message -replace '\\s+', ' ') + [char]10), $enc) } catch { }; try { [System.IO.File]::WriteAllText($done, '%s', $enc) } catch { }; exit 1 }"

## Arguments for powershell.exe around one command text.
static func build_args(command: String) -> PackedStringArray:
	return PackedStringArray(["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-Command", command])


## Lists the voices of both Windows lists into voices.txt: "OLD|NEW <tab> name <tab> culture <tab> gender
## <tab> enabled", "ERR_OLD|ERR_NEW <tab> message", and a last line "END".
static func build_list_voices_command() -> String:
	return (_PREAMBLE % ENV_VOICE_DIR) + (_LIST_BODY % VOICES_FILE)


## System.Speech, he-IL voice: one WAV per line of lines.txt (Constants.VOICE_SAMPLE_RATE_HZ, mono,
## 16 bit), then done.txt = OK / NO_HEBREW_VOICE / FAILED (error text in log.txt).
static func build_system_speech_command() -> String:
	return (_PREAMBLE % ENV_VOICE_DIR) + (_SPEECH_BODY % [DONE_FILE, LOG_FILE, HEBREW_CULTURE,
			RESULT_NO_HEBREW_VOICE, Constants.VOICE_SAMPLE_RATE_HZ, LINES_FILE, RATE_MIN, RATE_MAX, RESULT_OK,
			RESULT_FAILED])


## The alternative path (UNTESTED): Windows.Media.SpeechSynthesis (WinRT, the newer voice list),
## SynthesizeTextToStreamAsync → bytes → <id>.wav (the stream is already a WAV file; its sample rate is
## the voice's own), then done_alt.txt = OK / NO_HEBREW_VOICE / FAILED (error text in log_alt.txt).
static func build_winrt_command() -> String:
	return (_PREAMBLE % ENV_VOICE_DIR) + (_WINRT_BODY % [DONE_ALT_FILE, LOG_ALT_FILE, HEBREW_CULTURE,
			RESULT_NO_HEBREW_VOICE, LINES_FILE, RESULT_OK, RESULT_FAILED])


## The production command (see _GENERATE_SETUP): every line of lines.txt, System.Speech first, then WinRT.
static func build_generate_command() -> String:
	var setup: String = _GENERATE_SETUP % [DONE_FILE, LOG_FILE, LINES_FILE]
	var sapi: String = _GENERATE_SAPI % [HEBREW_CULTURE, METHOD_SYSTEM_SPEECH, Constants.VOICE_SAMPLE_RATE_HZ,
			PART_EXTENSION, RATE_MIN, RATE_MAX, METHOD_SYSTEM_SPEECH]
	var winrt: String = _GENERATE_WINRT % [HEBREW_CULTURE, METHOD_WINRT, PART_EXTENSION, _ps_number(WINRT_RATE_MIN),
			_ps_number(WINRT_RATE_MAX), _ps_number(RATE_SPEED_BASE), _ps_number(float(RATE_MAX)), METHOD_WINRT]
	var result: String = _GENERATE_RESULT % [RESULT_NO_HEBREW_VOICE, RESULT_FAILED, RESULT_OK, RESULT_FAILED]
	return (_PREAMBLE % ENV_VOICE_DIR) + setup + sapi + winrt + result


## Parses done.txt / done_alt.txt: {"result": "OK" | "NO_HEBREW_VOICE" | "FAILED" | "", "method": String,
## "failed": int}. Accepts the stage-0 form ("OK" alone) and the production form ("OK TAB method TAB n").
static func parse_done(text: String) -> Dictionary:
	var first_line: String = text.strip_edges().get_slice("\n", 0).strip_edges()
	var fields: PackedStringArray = first_line.split(FIELD_SEPARATOR)
	var result: String = fields[0].strip_edges() if fields.size() > 0 else ""
	if not [RESULT_OK, RESULT_NO_HEBREW_VOICE, RESULT_FAILED].has(result):
		result = ""
	var method: String = fields[1].strip_edges() if fields.size() > 1 else ""
	var failed: int = fields[2].strip_edges().to_int() if fields.size() > 2 else 0
	return {"result": result, "method": method, "failed": maxi(failed, 0)}


## System.Speech rate (RATE_MIN..RATE_MAX) for a generation speed (1.0 = normal): the nearest whole step of
## speed = RATE_SPEED_BASE ^ (rate / RATE_MAX).
static func rate_for_speed(speed: float) -> int:
	if speed <= 0.0:
		return 0
	var rate: float = float(RATE_MAX) * log(speed) / log(RATE_SPEED_BASE)
	return clampi(roundi(rate), RATE_MIN, RATE_MAX)


## Generation speed of a System.Speech rate (the inverse of rate_for_speed).
static func speed_for_rate(rate: int) -> float:
	return pow(RATE_SPEED_BASE, float(clampi(rate, RATE_MIN, RATE_MAX)) / float(RATE_MAX))


## A number written for PowerShell (always with a dot, never a locale comma).
static func _ps_number(value: float) -> String:
	return String.num(value, 3)

## lines.txt text: one "id TAB rate TAB text" line per entry ({id, rate, text}). Tabs and line breaks
## inside the text become spaces; the rate is clamped to RATE_MIN..RATE_MAX.
static func format_lines(lines: Array[Dictionary]) -> String:
	var rows: PackedStringArray = []
	for entry: Dictionary in lines:
		var text: String = str(entry.get("text", "")).replace("\t", " ").replace("\r", " ").replace("\n", " ")
		var rate_value: int = type_convert(entry.get("rate", 0), TYPE_INT)
		var rate: int = clampi(rate_value, RATE_MIN, RATE_MAX)
		rows.append(FIELD_SEPARATOR.join([str(entry.get("id", "")), str(rate), text.strip_edges()]))
	return "\n".join(rows) + "\n"


## Writes lines.txt (UTF-8 without BOM) into [param folder]. Returns OK or the error.
static func write_lines_file(folder: String, lines: Array[Dictionary]) -> Error:
	var file: FileAccess = FileAccess.open(folder.path_join(LINES_FILE), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(format_lines(lines))
	file.close()
	return OK


## Parses voices.txt into {"old": [...], "new": [...], "errors": [...], "complete": bool}; each voice is
## {"name", "culture", "gender", "enabled", "hebrew"}.
static func parse_voices(text: String) -> Dictionary:
	var old_voices: Array[Dictionary] = []
	var new_voices: Array[Dictionary] = []
	var errors: PackedStringArray = []
	var complete: bool = false
	for raw_line: String in text.split("\n", false):
		var line: String = raw_line.strip_edges(false, true)
		var fields: PackedStringArray = line.split(FIELD_SEPARATOR)
		var kind: String = fields[0].strip_edges()
		if kind == "END":
			complete = true
		elif kind.begins_with("ERR") and fields.size() > 1:
			errors.append("%s: %s" % [kind, fields[1]])
		elif (kind == "OLD" or kind == "NEW") and fields.size() >= 3:
			var voice: Dictionary = {
				"name": fields[1],
				"culture": fields[2],
				"gender": fields[3] if fields.size() > 3 else "",
				"enabled": fields[4] if fields.size() > 4 else "",
				"hebrew": fields[2].strip_edges().to_lower() == HEBREW_CULTURE.to_lower(),
			}
			if kind == "OLD":
				old_voices.append(voice)
			else:
				new_voices.append(voice)
	return {"old": old_voices, "new": new_voices, "errors": errors, "complete": complete}

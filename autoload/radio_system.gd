extends Node
## RadioSystem (autoload): call signs and units, the radio message queue (subtitles + voice lines),
## yes / no requests (Y / N) with a timeout, the radio log (J), wheel commands to units and the marks (T).
## Holds ids, text keys and positions only, never world Nodes (CLAUDE.md §7.6, partD radio
## log). Playback of recorded lines goes through AudioDirector.play_voice_line; without a WAV the
## line is a subtitle with the radio click only. The UI (ui/dialogs/radio_hud.gd) listens to the signals.

@warning_ignore_start("unused_signal")
signal radio_message(speaker_id: StringName, text_key: String)
signal unit_status_changed(unit_id: StringName, status: StringName)
signal request_opened(request_id: int)
signal request_answered(request_id: int, accepted: bool)
signal mark_placed(mark_index: int, world_position: Vector3)
@warning_ignore_restore("unused_signal")

## A line starts (subtitle on). entry: see _make_entry().
signal message_started(entry: Dictionary)
## A line ended (subtitle off).
signal message_finished(entry: Dictionary)
## A line was added to the radio log.
signal log_added(entry: Dictionary)
## A request left the screen: result is &"accepted", &"declined" or &"timeout".
signal request_closed(request_id: int, result: StringName)
## A request ran out of time without Y / N.
signal request_timed_out(request_id: int)
## The ring of the active request moved (for the UI). left_s counts down to 0.
signal request_timer_changed(request_id: int, left_s: float, total_s: float)
## A wheel command was accepted and sent. mark_index is -1 when the command needs no mark.
signal command_issued(recipient_id: StringName, command_id: StringName, mark_index: int)
## A wheel command could not be sent (reason_key is a strings.csv key, for example RADIO_NEED_MARK).
signal command_rejected(recipient_id: StringName, command_id: StringName, reason_key: String)
## A mark (T) was removed.
signal mark_cleared(mark_index: int)
## A mark was put on a known target (suspect, guard, vehicle...). kind: ground, building, vehicle, person.
signal target_marked(target_id: StringName, kind: StringName, mark_index: int)
## The dispatcher's beeps (1..3) before an announcement; RadioHud plays them.
signal beeps_requested(count: int)
## Every line of a dialogue started by play_dialogue() was shown.
signal dialogue_finished(dialogue_id: StringName)
## The command context changed (&"normal", &"stealth", &"chase", &"combat").
signal context_changed(context: StringName)

## How many marks (T) can exist at the same time.
const WAIT_FOR_MARK_S: float = 20.0
const MARK_SLOTS: int = 3
## Letters shown on the marks (partD: A, B, C).
const MARK_LETTERS: Array[String] = ["A", "B", "C"]

const SETTINGS_PATH: String = "res://data/radio/radio_settings.tres"
const UNITS_PATH: String = "res://data/radio/units.json"
const COMMANDS_PATH: String = "res://data/radio/commands.json"
const DIALOGUE_DB_SCRIPT: GDScript = preload("res://missions/dialogue_db.gd")

## Queue priorities: lower plays first.
const PRIORITY_URGENT: int = 0
const PRIORITY_NORMAL: int = 1
const PRIORITY_CHATTER: int = 2

## Channels: &"radio" (Radio bus, click + kshhh) or &"voice" (face to face, Voice bus).
const CHANNEL_RADIO: StringName = &"radio"
const CHANNEL_VOICE: StringName = &"voice"
## A phone or video call.
const CHANNEL_PHONE: StringName = &"phone"

const PLAYER_UNIT: StringName = &"nesher_1"
const DISPATCH_UNIT: StringName = &"dispatch"
## Other ids that mean a known unit (RadioIdentity of the player controller uses &"player").
const UNIT_ALIASES: Dictionary = {&"player": &"nesher_1"}
const STATUS_FREE: StringName = &"free"
const STATUS_BUSY: StringName = &"busy"

const RESULT_ACCEPTED: StringName = &"accepted"
const RESULT_DECLINED: StringName = &"declined"
const RESULT_TIMEOUT: StringName = &"timeout"
## Taken back by whoever asked (withdraw_request).
const RESULT_WITHDRAWN: StringName = &"withdrawn"

## Unit kinds that are patrol units (outer ring after the groups, "call backup" counts them).
const FIELD_UNIT_KINDS: Array[StringName] = [&"patrol", &"motorcycle", &"k9", &"detective", &"special", &"sea", &"air", &"drone"]
## Below this reception (0..1) words of a line get lost in the static; below NO_CONTACT orders don't get through.
const POOR_RECEPTION: float = 0.6
const NO_CONTACT: float = 0.25
## Chatter is dropped while this many lines wait (urgent and normal lines never are).
const CHATTER_QUEUE_LIMIT: int = 2

## unit_id -> status id (for example &"free", &"busy").
var units: Dictionary = {}
## Waiting messages, each a Dictionary from _make_entry() (sorted by priority, then order).
var message_queue: Array[Dictionary] = []
## Positions of the marks in use (rebuilt from mark_slots on every change), at most MARK_SLOTS.
var marks: Array[Vector3] = []

## speaker or unit id -> { call_sign_key, name_key, kind, pitch, radio_unit }.
var unit_info: Dictionary = {}
## kind (String) -> Color of the log line.
var kind_colors: Dictionary = {}
## Outer ring of the wheel: Array of { id: StringName, label_key: String }.
var wheel_groups: Array[Dictionary] = []
## command id -> command Dictionary from commands.json (ids as StringName).
var commands: Dictionary = {}
## Command ids in data order.
var command_order: Array[StringName] = []
## Radio log, oldest first: { time_text, speaker_id, text_key, args, kind }.
var log_entries: Array[Dictionary] = []
## The line on screen now, or {} when none.
var current_message: Dictionary = {}
## The request on screen now, or {}.
var active_request: Dictionary = {}
## Requests waiting for the screen.
var pending_requests: Array[Dictionary] = []
## The order that waits for a mark ({recipient_id, command_id, until_ms}); empty = none.
var waiting_command: Dictionary = {}
var _mark_count: int = 0
## Each slot: {} when free, else { position: Vector3, target_id: StringName, kind: StringName }.
var mark_slots: Array[Dictionary] = []
## Command context for the wheel filter.
var context: StringName = &"normal"
## Last command sent from the wheel: { recipient_id, command_id } (short press of Q repeats it).
var last_command: Dictionary = {}
## Settings resource (data/radio/radio_settings.tres).
var settings: RadioSettings = null
## The CSV tables (dialogues + voice lines).
var dialogue_db: DialogueDB = null
## Radio reception of the player, 1 = clear (OfficerWorld lowers it in the tunnel and far outside the city).
var reception: float = 1.0
## The officers system answers the orders to units and the requests to dispatch itself:
## Callable(recipient_id: StringName, command_id: StringName, mark_index: int) -> bool (true = it speaks the answer).
var command_handler: Callable = Callable()
## unit id -> position (OfficerWorld keeps it up to date): order and distances of the wheel, places in the log.
var unit_positions: Dictionary = {}
var listener_position: Vector3 = Vector3.ZERO
## Unit the player aims at: the wheel opens on it (&"" = none).
var aimed_unit: StringName = &""

var _next_message_id: int = 1
var _next_request_id: int = 1
var _message_left_s: float = 0.0
var _gap_left_s: float = 0.0
var _busy_wait_left_s: float = 0.0
var _next_mark_slot: int = 0
var _dialogue_left: Dictionary = {}
var _click_stream: AudioStream = null


func _ready() -> void:
	load_data()


## Loads settings, units, commands and the CSV tables. Safe to call again (tests).
func load_data() -> void:
	settings = load(SETTINGS_PATH) as RadioSettings
	if settings == null:
		settings = RadioSettings.new()
	_load_units()
	_load_commands()
	dialogue_db = DIALOGUE_DB_SCRIPT.new() as DialogueDB
	dialogue_db.load_all()
	if mark_slots.size() != MARK_SLOTS:
		mark_slots.clear()
		for i: int in MARK_SLOTS:
			mark_slots.append({})
	if ResourceLoader.exists(Constants.RADIO_OPEN_SFX_PATH):
		_click_stream = load(Constants.RADIO_OPEN_SFX_PATH) as AudioStream


## Clears queue, log, requests and marks (new game, tests). Units keep their info, statuses become free.
func reset() -> void:
	if settings == null:
		load_data()
	message_queue.clear()
	log_entries.clear()
	current_message = {}
	active_request = {}
	pending_requests.clear()
	_dialogue_left.clear()
	_message_left_s = 0.0
	_gap_left_s = 0.0
	_busy_wait_left_s = 0.0
	last_command = {}
	waiting_command = {}
	context = &"normal"
	reception = 1.0
	aimed_unit = &""
	for i: int in MARK_SLOTS:
		mark_slots[i] = {}
	_next_mark_slot = 0
	_rebuild_marks()
	for unit_id: Variant in units.keys():
		units[unit_id] = STATUS_FREE


func _process(delta: float) -> void:
	var real_delta: float = delta / maxf(Engine.time_scale, 0.01)
	tick(real_delta)


## Advances the queue and the request timer by real seconds (called by _process; tests call it directly).
func tick(real_delta: float) -> void:
	_tick_messages(real_delta)
	_tick_request(real_delta)


# --- Units -----------------------------------------------------------------------------------------

## Adds or updates a unit (an officer patrol car later on). call_sign_key / name_key are strings.csv keys.
## [param sign_args] fills the call sign ("patrol {n}"); the name is the call sign when name_key is empty.
func register_unit(unit_id: StringName, call_sign_key: String, name_key: String, kind: StringName, pitch: float = 1.0, sign_args: Dictionary = {}) -> void:
	unit_info[unit_id] = {"call_sign_key": call_sign_key, "name_key": name_key, "kind": kind, "pitch": pitch, "radio_unit": true,
			"sign_args": sign_args}
	if not units.has(unit_id):
		units[unit_id] = STATUS_FREE


## Removes a unit from the registry.
func unregister_unit(unit_id: StringName) -> void:
	units.erase(unit_id)
	unit_info.erase(unit_id)
	unit_positions.erase(unit_id)


## Sets a unit status and tells the UI.
func set_unit_status(unit_id: StringName, status: StringName) -> void:
	if units.get(unit_id, &"") == status:
		return
	units[unit_id] = status
	unit_status_changed.emit(unit_id, status)


## Status of a unit, &"" if unknown.
func get_unit_status(unit_id: StringName) -> StringName:
	return units.get(unit_id, &"") as StringName


## Call sign text, or the speaker name for people without a call sign.
func get_call_sign(unit_id: StringName) -> String:
	unit_id = resolve_unit(unit_id)
	var info: Dictionary = unit_info.get(unit_id, {}) as Dictionary
	var key: String = str(info.get("call_sign_key", ""))
	if key.is_empty():
		return get_speaker_name(unit_id)
	return tr(key).format(info.get("sign_args", {}) as Dictionary)


## Display name of a speaker for subtitles.
func get_speaker_name(speaker_id: StringName) -> String:
	speaker_id = resolve_unit(speaker_id)
	var info: Dictionary = unit_info.get(speaker_id, {}) as Dictionary
	var key: String = str(info.get("name_key", ""))
	if key.is_empty():
		key = str(info.get("call_sign_key", ""))
	return tr(key).format(info.get("sign_args", {}) as Dictionary) if not key.is_empty() else str(speaker_id)


## Colour of a speaker in subtitles and the log (partD: dispatcher white, partners gold...).
func get_speaker_color(speaker_id: StringName) -> Color:
	var kind: String = String(get_speaker_kind(speaker_id))
	return kind_colors.get(kind, Color.WHITE) as Color


## Kind of a speaker (&"dispatch", &"partner", &"patrol"...).
func get_speaker_kind(speaker_id: StringName) -> StringName:
	speaker_id = resolve_unit(speaker_id)
	var info: Dictionary = unit_info.get(speaker_id, {}) as Dictionary
	return StringName(str(info.get("kind", "civilian")))


## The registry id for an alias (&"player" -> &"nesher_1"); other ids unchanged.
func resolve_unit(unit_id: StringName) -> StringName:
	return UNIT_ALIASES.get(unit_id, unit_id) as StringName


## Free patrol units, used by "call backup" (none exist before the officers system).
func count_free_units() -> int:
	var count: int = 0
	for unit_id: Variant in units.keys():
		if FIELD_UNIT_KINDS.has(get_speaker_kind(unit_id as StringName)) and units[unit_id] == STATUS_FREE:
			count += 1
	return count


# --- Messages ---------------------------------------------------------------------------------------

## Queues one line: subtitle always, voice line if a WAV exists. Returns the message id.
## args fills {placeholders} of the text. channel: CHANNEL_RADIO or CHANNEL_VOICE.
func say(speaker_id: StringName, text_key: String, priority: int = PRIORITY_NORMAL, args: Dictionary = {}, channel: StringName = CHANNEL_RADIO) -> int:
	if priority >= PRIORITY_CHATTER and message_queue.size() >= CHATTER_QUEUE_LIMIT:
		return -1
	var entry: Dictionary = _make_entry(speaker_id, text_key, priority, args, channel, &"")
	_enqueue(entry)
	return int(entry["id"])


## Plays the dispatcher's beeps before an announcement (partC: three for priority 1, two for 2, one for 3).
func play_priority_beeps(call_priority: int) -> int:
	var count: int = clampi(4 - call_priority, 1, 3)
	beeps_requested.emit(count)
	return count


## Queues every line of a dialogue from data/dialogues.csv. dialogue_finished fires after the last one.
## Returns the number of lines queued (0 if the dialogue is unknown: dialogue_finished fires at once).
func play_dialogue(dialogue_id: StringName, channel: StringName = CHANNEL_VOICE, priority: int = PRIORITY_NORMAL) -> int:
	var lines: Array = dialogue_db.get_dialogue(dialogue_id) if dialogue_db != null else []
	if lines.is_empty():
		push_warning("RadioSystem: unknown dialogue %s" % dialogue_id)
		dialogue_finished.emit(dialogue_id)
		return 0
	_dialogue_left[dialogue_id] = lines.size()
	for line: Variant in lines:
		var row: Dictionary = line as Dictionary
		var speaker: StringName = row["speaker"] as StringName
		var line_channel: StringName = CHANNEL_RADIO if speaker == DISPATCH_UNIT else channel
		_enqueue(_make_entry(speaker, str(row["text_key"]), priority, {}, line_channel, dialogue_id))
	return lines.size()


## True while a line is on screen or waiting.
func is_busy() -> bool:
	return not current_message.is_empty() or not message_queue.is_empty()


## Ends the line on screen now (skip key, tests).
func skip_current() -> void:
	if not current_message.is_empty():
		_message_left_s = 0.0
		_busy_wait_left_s = 0.0
		_finish_current()


## Drops the queued lines of dialogues and ends the one on screen, without finishing them (back to a checkpoint: the
## lines of the failed try must not go on). Radio chatter that is no dialogue stays.
func drop_dialogues() -> void:
	_dialogue_left.clear()
	var kept: Array[Dictionary] = []
	for entry: Dictionary in message_queue:
		if entry.get("dialogue_id", &"") as StringName == &"":
			kept.append(entry)
	message_queue = kept
	if not current_message.is_empty() and (current_message.get("dialogue_id", &"") as StringName) != &"":
		skip_current()


## Shows and ends every queued line at once (each still reaches the log and finishes its dialogue).
func skip_all() -> void:
	var guard: int = 0
	while is_busy() and guard < 10000:
		guard += 1
		if current_message.is_empty():
			_start_next()
		skip_current()
	_gap_left_s = 0.0


## Text of an entry with its placeholders filled in.
func get_entry_text(entry: Dictionary) -> String:
	var text: String = tr(str(entry.get("text_key", "")))
	var args: Dictionary = entry.get("args", {}) as Dictionary
	if not args.is_empty():
		text = text.format(args)
	var clear: float = float(entry.get("reception", 1.0))
	if clear < POOR_RECEPTION and entry.get("channel", CHANNEL_RADIO) == CHANNEL_RADIO:
		text = garble(text, clear, int(entry.get("id", 0)))
	return text


## Text through static: some words are lost ("...") - the same words every time for the same line, never the first
## one, and at least half of the line stays.
static func garble(text: String, clear: float, line_seed: int) -> String:
	var words: PackedStringArray = text.split(" ")
	var lost: int = 0
	for i: int in range(1, words.size()):
		var roll: float = float(absi(hash([line_seed, i])) % 1000) / 1000.0
		if roll > clear + 0.25 and lost * 2 < words.size() - 1:
			words[i] = "..."
			lost += 1
	return " ".join(words)


func _make_entry(speaker_id: StringName, text_key: String, priority: int, args: Dictionary, channel: StringName, dialogue_id: StringName) -> Dictionary:
	var entry: Dictionary = {
		"id": _next_message_id,
		"speaker_id": resolve_unit(speaker_id),
		"text_key": text_key,
		"args": args,
		"priority": priority,
		"channel": channel,
		"dialogue_id": dialogue_id,
		"line_id": dialogue_db.get_voice_line_id(text_key) if dialogue_db != null else &"",
		"reception": reception,
	}
	_next_message_id += 1
	return entry


func _enqueue(entry: Dictionary) -> void:
	var insert_at: int = message_queue.size()
	for i: int in message_queue.size():
		if int(message_queue[i]["priority"]) > int(entry["priority"]):
			insert_at = i
			break
	message_queue.insert(insert_at, entry)


func _tick_messages(real_delta: float) -> void:
	if not current_message.is_empty():
		_message_left_s -= real_delta
		if _message_left_s <= 0.0:
			if _is_audio_still_playing() and _busy_wait_left_s > 0.0:
				_busy_wait_left_s -= real_delta
				return
			_finish_current()
		return
	if _gap_left_s > 0.0:
		_gap_left_s -= real_delta
		return
	if not message_queue.is_empty():
		_start_next()


func _start_next() -> void:
	if message_queue.is_empty():
		return
	current_message = message_queue.pop_front()
	var text: String = get_entry_text(current_message)
	_message_left_s = maxf(settings.line_min_s, float(text.length()) * settings.line_seconds_per_char)
	_busy_wait_left_s = settings.radio_busy_max_wait_s
	current_message["duration"] = _message_left_s
	current_message["time_text"] = _game_time_text()
	_play_audio(current_message)
	_add_log(current_message)
	radio_message.emit(current_message["speaker_id"] as StringName, str(current_message["text_key"]))
	message_started.emit(current_message)


func _finish_current() -> void:
	var done: Dictionary = current_message
	current_message = {}
	_gap_left_s = settings.line_gap_s
	message_finished.emit(done)
	var dialogue_id: StringName = done.get("dialogue_id", &"") as StringName
	if dialogue_id != &"" and _dialogue_left.has(dialogue_id):
		_dialogue_left[dialogue_id] = int(_dialogue_left[dialogue_id]) - 1
		if int(_dialogue_left[dialogue_id]) <= 0:
			_dialogue_left.erase(dialogue_id)
			dialogue_finished.emit(dialogue_id)


func _play_audio(entry: Dictionary) -> void:
	entry["voiced"] = false
	if not is_instance_valid(AudioDirector):
		return
	var speaker: StringName = entry["speaker_id"] as StringName
	var info: Dictionary = unit_info.get(speaker, {}) as Dictionary
	var pitch: float = float(info.get("pitch", 1.0))
	var channel: StringName = entry["channel"] as StringName
	var bus: StringName = Constants.BUS_RADIO if channel == CHANNEL_RADIO else Constants.BUS_PHONE if channel == CHANNEL_PHONE else Constants.BUS_VOICE
	var line_id: StringName = entry["line_id"] as StringName
	var played: bool = false
	if line_id != &"" and AudioDirector.has_method("play_voice_line"):
		played = AudioDirector.play_voice_line(line_id, bus, pitch)
	entry["voiced"] = played
	if not played and channel == CHANNEL_RADIO and _click_stream != null:
		AudioDirector.play_radio_stream(_click_stream)


func _is_audio_still_playing() -> bool:
	if current_message.is_empty() or not bool(current_message.get("voiced", false)):
		return false
	if current_message["channel"] == CHANNEL_RADIO and is_instance_valid(AudioDirector):
		return AudioDirector.is_radio_busy()
	return false


func _add_log(entry: Dictionary) -> void:
	var log_entry: Dictionary = {
		"time_text": str(entry.get("time_text", "")),
		"speaker_id": entry["speaker_id"],
		"text_key": entry["text_key"],
		"args": entry["args"],
		"kind": get_speaker_kind(entry["speaker_id"] as StringName),
		"position": unit_positions.get(entry["speaker_id"], null),
		"day": TimeWeather.day if is_instance_valid(TimeWeather) else 1,
	}
	log_entries.append(log_entry)
	while log_entries.size() > settings.log_max_entries:
		log_entries.pop_front()
	log_added.emit(log_entry)


func _game_time_text() -> String:
	if is_instance_valid(TimeWeather) and TimeWeather.has_method("get_time_string"):
		return TimeWeather.get_time_string()
	return ""


## Log lines of one speaker or of a group (filter of the J panel): a speaker id, a kind ("kind:patrol"...), "kind:units"
## (every field unit). &"" = all.
func get_log(filter_speaker: StringName = &"") -> Array[Dictionary]:
	if filter_speaker == &"":
		return log_entries.duplicate()
	var result: Array[Dictionary] = []
	var kind: StringName = StringName(String(filter_speaker).trim_prefix("kind:")) if String(filter_speaker).begins_with("kind:") else &""
	for entry: Dictionary in log_entries:
		if kind != &"":
			if entry["kind"] == kind or (kind == &"units" and FIELD_UNIT_KINDS.has(entry["kind"])):
				result.append(entry)
		elif entry["speaker_id"] == filter_speaker:
			result.append(entry)
	return result


# --- Yes / no requests --------------------------------------------------------------------------------

## Opens a yes / no request from a unit (partD). Only one is on screen; others wait.
## timeout_s < 0 uses the settings. ask_again: on timeout the unit asks once more before giving up.
## callback (optional) is called with (request_id: int, result: StringName). A request that is not urgent waits
## while the player is in a chase or a fight (partD: only urgent ones come then).
func open_request(unit_id: StringName, text_key: String, args: Dictionary = {}, timeout_s: float = -1.0, callback: Callable = Callable(), ask_again: bool = false, ack: bool = true, urgent: bool = true) -> int:
	var request: Dictionary = {
		"id": _next_request_id,
		"unit_id": unit_id,
		"text_key": text_key,
		"args": args,
		"timeout_s": settings.request_timeout_s if timeout_s < 0.0 else timeout_s,
		"left_s": 0.0,
		"callback": callback,
		"ask_again": ask_again,
		"asked_twice": false,
		"ack": ack,
		"urgent": urgent,
	}
	_next_request_id += 1
	pending_requests.append(request)
	if active_request.is_empty():
		_open_next_request()
	return int(request["id"])


## Answers the request on screen (Y = true, N = false). Returns false if none is open.
func answer_request(accepted: bool) -> bool:
	if active_request.is_empty():
		return false
	var request: Dictionary = active_request
	request_answered.emit(int(request["id"]), accepted)
	if bool(request["ack"]):
		say(request["unit_id"] as StringName, "RADIO_ACK_EXECUTING" if accepted else "RADIO_ACK_CONTINUE_PATROL", PRIORITY_URGENT)
	_close_request(request, RESULT_ACCEPTED if accepted else RESULT_DECLINED)
	return true


## Takes a Y / N request back without an answer (somebody else took the call). Its request_closed carries
## RESULT_WITHDRAWN. False when it is not open.
func withdraw_request(request_id: int) -> bool:
	if not active_request.is_empty() and int(active_request["id"]) == request_id:
		var request: Dictionary = active_request
		active_request = {}
		request_closed.emit(request_id, RESULT_WITHDRAWN)
		request.clear()
		_open_next_request()
		return true
	for i: int in pending_requests.size():
		if int(pending_requests[i]["id"]) == request_id:
			pending_requests.remove_at(i)
			return true
	return false


## Takes a request off the screen (or out of the queue) without an answer; its callback is not called.
func cancel_request(request_id: int) -> void:
	for i: int in range(pending_requests.size() - 1, -1, -1):
		if int(pending_requests[i]["id"]) == request_id:
			pending_requests.remove_at(i)
	if active_request.is_empty() or int(active_request["id"]) != request_id:
		return
	active_request = {}
	request_closed.emit(request_id, RESULT_TIMEOUT)
	_open_next_request()


## True while a request waits for Y / N.
func has_active_request() -> bool:
	return not active_request.is_empty()


## Text of a request, with the unit call sign filled in.
func get_request_text(request: Dictionary) -> String:
	var text: String = tr(str(request.get("text_key", "")))
	var args: Dictionary = (request.get("args", {}) as Dictionary).duplicate()
	args["unit"] = get_call_sign(request.get("unit_id", &"") as StringName)
	return text.format(args)


func _open_next_request() -> void:
	active_request = {}
	var calm: bool = context != &"chase" and context != &"combat"
	var index: int = -1
	for i: int in pending_requests.size():
		if calm or bool(pending_requests[i].get("urgent", true)):
			index = i
			break
	if index < 0:
		return
	active_request = pending_requests[index]
	pending_requests.remove_at(index)
	active_request["left_s"] = float(active_request["timeout_s"])
	request_opened.emit(int(active_request["id"]))


func _tick_request(real_delta: float) -> void:
	if active_request.is_empty():
		return
	active_request["left_s"] = float(active_request["left_s"]) - real_delta
	request_timer_changed.emit(int(active_request["id"]), maxf(float(active_request["left_s"]), 0.0), float(active_request["timeout_s"]))
	if float(active_request["left_s"]) > 0.0:
		return
	var request: Dictionary = active_request
	if bool(request["ask_again"]) and not bool(request["asked_twice"]):
		request["asked_twice"] = true
		request["left_s"] = float(request["timeout_s"])
		say(request["unit_id"] as StringName, str(request["text_key"]), PRIORITY_URGENT, request["args"] as Dictionary)
		return
	request_timed_out.emit(int(request["id"]))
	_close_request(request, RESULT_TIMEOUT)


func _close_request(request: Dictionary, result: StringName) -> void:
	active_request = {}
	request_closed.emit(int(request["id"]), result)
	var callback: Callable = request["callback"] as Callable
	if callback.is_valid():
		callback.call(int(request["id"]), result)
	if active_request.is_empty():
		_open_next_request()


# --- Marks (T) ----------------------------------------------------------------------------------------------

## Puts a mark (A, B, C). A target that is already marked keeps its slot. When all slots are used the
## oldest is replaced. kind: &"ground", &"building", &"vehicle", &"person". Returns the slot index.
func place_mark(world_position: Vector3, target_id: StringName = &"", kind: StringName = &"ground") -> int:
	var index: int = -1
	if target_id != &"":
		index = find_mark_of_target(target_id)
	if index < 0:
		for i: int in MARK_SLOTS:
			if (mark_slots[i] as Dictionary).is_empty():
				index = i
				break
	if index < 0:
		index = _next_mark_slot
		_next_mark_slot = (_next_mark_slot + 1) % MARK_SLOTS
		mark_cleared.emit(index)
	_mark_count += 1
	mark_slots[index] = {"position": world_position, "target_id": target_id, "kind": kind, "n": _mark_count}
	_rebuild_marks()
	mark_placed.emit(index, world_position)
	if target_id != &"":
		target_marked.emit(target_id, kind, index)
	if not waiting_command.is_empty():
		_send_waiting_command.call_deferred(kind)
	return index


## An order that waited for its mark goes out as soon as a mark of the right kind stands (partD: "the game asks for a
## mark and waits").
func _send_waiting_command(kind: StringName) -> void:
	if waiting_command.is_empty():
		return
	var kinds: Array = (commands[waiting_command["command_id"]] as Dictionary)["mark_kinds"] as Array
	if not kinds.is_empty() and not kinds.has(String(kind)):
		return
	var waiting: Dictionary = waiting_command
	waiting_command = {}
	if Time.get_ticks_msec() <= int(waiting["until_ms"]):
		send_command(waiting["recipient_id"] as StringName, waiting["command_id"] as StringName)


## Moves a mark that follows a moving target.
func update_mark_position(index: int, world_position: Vector3) -> void:
	if index < 0 or index >= MARK_SLOTS or (mark_slots[index] as Dictionary).is_empty():
		return
	(mark_slots[index] as Dictionary)["position"] = world_position
	_rebuild_marks()


## Removes one mark (hold T on it).
func clear_mark(index: int) -> void:
	if index < 0 or index >= MARK_SLOTS or (mark_slots[index] as Dictionary).is_empty():
		return
	mark_slots[index] = {}
	_rebuild_marks()
	mark_cleared.emit(index)


## Removes every mark.
func clear_all_marks() -> void:
	for i: int in MARK_SLOTS:
		clear_mark(i)


## Slot of the mark on a target, -1 if it is not marked.
func find_mark_of_target(target_id: StringName) -> int:
	for i: int in MARK_SLOTS:
		var slot: Dictionary = mark_slots[i] as Dictionary
		if not slot.is_empty() and slot["target_id"] == target_id:
			return i
	return -1


## True if the target has a mark.
func is_target_marked(target_id: StringName) -> bool:
	return find_mark_of_target(target_id) >= 0


## The mark data of a slot ({} if free).
func get_mark(index: int) -> Dictionary:
	if index < 0 or index >= MARK_SLOTS:
		return {}
	return mark_slots[index] as Dictionary


## First used slot whose kind fits (any kind if kinds is empty), -1 if none.
func find_mark_for_kinds(kinds: Array) -> int:
	var best: int = -1
	var newest: int = -1
	for i: int in MARK_SLOTS:
		var slot: Dictionary = mark_slots[i] as Dictionary
		if slot.is_empty() or not (kinds.is_empty() or kinds.has(String(slot["kind"]))):
			continue
		if int(slot.get("n", 0)) > newest:
			newest = int(slot.get("n", 0))
			best = i
	return best


func _rebuild_marks() -> void:
	marks.clear()
	for slot: Dictionary in mark_slots:
		if not slot.is_empty():
			marks.append(slot["position"] as Vector3)


# --- Wheel commands --------------------------------------------------------------------------------------

## Sets the command context (&"normal", &"stealth", &"chase", &"combat"); the wheel shows matching commands.
func set_context(new_context: StringName) -> void:
	if context == new_context:
		return
	context = new_context
	context_changed.emit(context)
	if active_request.is_empty():
		_open_next_request()


## Commands the wheel shows for a recipient (outer ring id), filtered by rank, context and flags; those that fit the
## context ("first_in") or the newest mark ("first_marks") come first.
func get_commands_for(recipient_id: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var rank: int = _player_rank()
	var recipient_kind: String = _recipient_kind(recipient_id)
	for command_id: StringName in command_order:
		var command: Dictionary = commands[command_id] as Dictionary
		if not (command["recipients"] as Array).has(recipient_kind):
			continue
		if int(command["min_rank"]) > rank:
			continue
		var contexts: Array = command["contexts"] as Array
		if not contexts.is_empty() and not contexts.has(String(context)):
			continue
		if recipient_kind == "unit" and command.has("unit_kinds") and not (command["unit_kinds"] as Array).has(String(get_speaker_kind(recipient_id))):
			continue
		var item: String = str(command.get("requires_item", ""))
		if not item.is_empty() and is_instance_valid(EconomySystem) and not EconomySystem.owns(StringName(item)):
			continue
		var flag: String = str(command.get("requires_flag", ""))
		if not flag.is_empty() and not _flag_is_true(StringName(flag)):
			continue
		result.append(command)
	var newest: int = find_mark_for_kinds([])
	var mark_kind: String = String((mark_slots[newest] as Dictionary)["kind"]) if newest >= 0 else ""
	var first: Array[Dictionary] = []
	for command: Dictionary in result:
		if (command.get("first_in", []) as Array).has(String(context)) or (command.get("first_marks", []) as Array).has(mark_kind):
			first.append(command)
	for command: Dictionary in result:
		if not first.has(command):
			first.append(command)
	return first


## Outer ring entries: groups from units.json, then the registered units, the nearest first ({id, label_key, label,
## distance}); at most settings.wheel_max_units of them, the one the player aims at always among them.
func get_wheel_recipients() -> Array[Dictionary]:
	var result: Array[Dictionary] = wheel_groups.duplicate()
	var field: Array[Dictionary] = []
	for unit_id: Variant in units.keys():
		if not FIELD_UNIT_KINDS.has(get_speaker_kind(unit_id as StringName)):
			continue
		var distance: float = -1.0
		if unit_positions.has(unit_id):
			distance = (unit_positions[unit_id] as Vector3).distance_to(listener_position)
		field.append({"id": unit_id, "label_key": str((unit_info[unit_id] as Dictionary)["call_sign_key"]),
			"label": get_call_sign(unit_id as StringName), "distance": distance})
	field.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a["id"] == aimed_unit) != (b["id"] == aimed_unit):
			return a["id"] == aimed_unit
		return float(a["distance"]) < float(b["distance"]))
	for i: int in mini(field.size(), settings.wheel_max_units):
		result.append(field[i])
	return result


## Sends a wheel command (release of Q). Checks rank, context and the mark; partners and the dispatcher
## answer on the radio. Returns true when the command went out (command_issued), false when rejected.
func send_command(recipient_id: StringName, command_id: StringName) -> bool:
	if not commands.has(command_id):
		command_rejected.emit(recipient_id, command_id, "RADIO_UNKNOWN_COMMAND")
		return false
	waiting_command = {}
	var allowed: bool = false
	for command: Dictionary in get_commands_for(recipient_id):
		if command["id"] == command_id:
			allowed = true
			break
	if not allowed:
		command_rejected.emit(recipient_id, command_id, "RADIO_COMMAND_LOCKED")
		return false
	var command_data: Dictionary = commands[command_id] as Dictionary
	var mark_index: int = -1
	if bool(command_data["needs_mark"]):
		mark_index = find_mark_for_kinds(command_data["mark_kinds"] as Array)
		if mark_index < 0:
			waiting_command = {"recipient_id": recipient_id, "command_id": command_id, "until_ms": Time.get_ticks_msec() + int(WAIT_FOR_MARK_S * 1000.0)}
			command_rejected.emit(recipient_id, command_id, "RADIO_NEED_MARK")
			return false
	last_command = {"recipient_id": recipient_id, "command_id": command_id}
	if reception < NO_CONTACT and recipient_id not in [&"partners", &"rafi", &"meir"]:
		say(DISPATCH_UNIT, "RADIO_NO_CONTACT", PRIORITY_URGENT, {"player": get_call_sign(PLAYER_UNIT)})
		command_rejected.emit(recipient_id, command_id, "RADIO_NO_CONTACT_NOTICE")
		return false
	if command_handler.is_valid():
		command_issued.emit(recipient_id, command_id, mark_index)
		if bool(command_handler.call(recipient_id, command_id, mark_index)):
			return true
		_say_ack(recipient_id, command_data)
		return true
	if bool(command_data.get("needs_units", false)) and count_free_units() == 0:
		say(DISPATCH_UNIT, "RADIO_NO_UNITS", PRIORITY_URGENT, {"player": get_call_sign(PLAYER_UNIT)})
		command_rejected.emit(recipient_id, command_id, "RADIO_NO_UNITS")
		return false
	command_issued.emit(recipient_id, command_id, mark_index)
	_say_ack(recipient_id, command_data)
	return true


func _say_ack(recipient_id: StringName, command_data: Dictionary) -> void:
	var responder: StringName = _responder_for(recipient_id, command_data)
	var ack_key: String = str(command_data.get("ack_key", ""))
	if not ack_key.is_empty() and responder != &"":
		say(responder, _partner_ack(responder, ack_key), PRIORITY_URGENT, {"player": get_call_sign(PLAYER_UNIT), "unit": get_call_sign(responder)})


## Rafi and Meir answer in their own words (partB's table), colder or warmer by their trust: <ACK>_<RAFI|MEIR>,
## RADIO_ACK_COLD_<..> below 30, <ACK>_<..>_WARM from 85. Falls back to the plain answer.
func _partner_ack(responder: StringName, ack_key: String) -> String:
	if not PartnerBond.PARTNERS.has(responder):
		return ack_key
	var who: String = String(responder).to_upper()
	var own: String = "%s_%s" % [ack_key, who]
	var tier: int = PartnerBond.shared().get_tier(responder)
	if tier == PartnerBond.TIER_COLD and tr("RADIO_ACK_COLD_" + who) != "RADIO_ACK_COLD_" + who:
		return "RADIO_ACK_COLD_" + who
	if tier == PartnerBond.TIER_BROTHERS and tr(own + "_WARM") != own + "_WARM":
		return own + "_WARM"
	return own if tr(own) != own else ack_key


## Repeats the last command (short press of Q). False if there is none.
func repeat_last_command() -> bool:
	if last_command.is_empty():
		return false
	return send_command(last_command["recipient_id"] as StringName, last_command["command_id"] as StringName)


func _responder_for(recipient_id: StringName, command_data: Dictionary) -> StringName:
	var reply_from: String = str(command_data.get("reply_from", ""))
	if not reply_from.is_empty():
		return StringName(reply_from)
	match recipient_id:
		&"all", &"partners":
			return &"rafi"
		_:
			return recipient_id


func _recipient_kind(recipient_id: StringName) -> String:
	if recipient_id in [&"all", &"partners", &"rafi", &"meir", &"dispatch"]:
		return String(recipient_id)
	return "unit"


func _player_rank() -> int:
	if is_instance_valid(RankSystem):
		return int(RankSystem.get("rank"))
	return 1


func _flag_is_true(flag: StringName) -> bool:
	if is_instance_valid(GameState) and GameState.has_method("get_flag"):
		return bool(GameState.get_flag(flag, false))
	return false


# --- Data --------------------------------------------------------------------------------------------------

func _load_units() -> void:
	unit_info.clear()
	kind_colors.clear()
	wheel_groups.clear()
	var data: Dictionary = _read_json(UNITS_PATH)
	var colors: Dictionary = data.get("kind_colors", {}) as Dictionary
	for kind: Variant in colors.keys():
		kind_colors[str(kind)] = Color.html(str(colors[kind]))
	for item: Variant in data.get("units", []) as Array:
		var row: Dictionary = item as Dictionary
		var unit_id: StringName = StringName(str(row["id"]))
		unit_info[unit_id] = {
			"call_sign_key": str(row.get("call_sign_key", "")),
			"name_key": str(row.get("name_key", "")),
			"kind": StringName(str(row.get("kind", "civilian"))),
			"pitch": float(row.get("pitch", 1.0)),
			"radio_unit": bool(row.get("radio_unit", false)),
		}
		if bool(row.get("radio_unit", false)) and not units.has(unit_id):
			units[unit_id] = STATUS_FREE
	CharacterCatalog.add_speakers(unit_info)
	for item: Variant in data.get("groups", []) as Array:
		var group: Dictionary = item as Dictionary
		wheel_groups.append({"id": StringName(str(group["id"])), "label_key": str(group["label_key"])})


func _load_commands() -> void:
	commands.clear()
	command_order.clear()
	var data: Dictionary = _read_json(COMMANDS_PATH)
	for item: Variant in data.get("commands", []) as Array:
		var row: Dictionary = (item as Dictionary).duplicate(true)
		var command_id: StringName = StringName(str(row["id"]))
		row["id"] = command_id
		row["min_rank"] = int(row.get("min_rank", 1))
		row["needs_mark"] = bool(row.get("needs_mark", false))
		if not row.has("mark_kinds"):
			row["mark_kinds"] = []
		if not row.has("contexts"):
			row["contexts"] = []
		commands[command_id] = row
		command_order.append(command_id)


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("RadioSystem: missing %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed as Dictionary
	push_warning("RadioSystem: bad JSON in %s" % path)
	return {}

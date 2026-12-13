extends TestCase
## RadioSystem (partD): message queue with priorities, the radio log (J), marks (T) and the
## wheel commands (Q). The queue is driven by tick() here, with RadioSystem._process switched off.

var _saved_rank: int = 1
var _saved_log_max: int = 0


func before_each() -> void:
	RadioSystem.set_process(false)
	RadioSystem.reset()
	_saved_rank = RankSystem.rank
	_saved_log_max = RadioSystem.settings.log_max_entries


func after_each() -> void:
	RankSystem.rank = _saved_rank
	RadioSystem.settings.log_max_entries = _saved_log_max
	RadioSystem.reset()
	RadioSystem.set_process(true)


func test_data_is_loaded() -> void:
	assert_not_null(RadioSystem.settings, "radio settings")
	assert_true(RadioSystem.commands.size() >= 30, "commands from data/radio/commands.json: %d" % RadioSystem.commands.size())
	for unit_id: StringName in [&"nesher_1", &"rafi", &"meir", &"dispatch"]:
		assert_true(RadioSystem.unit_info.has(unit_id), "unit %s" % unit_id)
	assert_eq(RadioSystem.get_speaker_kind(&"rafi"), &"partner", "rafi is a partner")
	assert_eq(RadioSystem.get_speaker_kind(&"dispatch"), &"dispatch", "dispatch kind")
	assert_eq(RadioSystem.get_call_sign(&"nesher_1"), tr("RADIO_CALLSIGN_NESHER_1"), "player call sign key")
	assert_eq(RadioSystem.get_call_sign(&"player"), tr("RADIO_CALLSIGN_NESHER_1"), "RadioIdentity id of the player")


func test_urgent_line_goes_before_waiting_lines() -> void:
	RadioSystem.say(&"rafi", "LINE_CHATTER", RadioSystem.PRIORITY_CHATTER)
	RadioSystem.say(&"meir", "LINE_NORMAL", RadioSystem.PRIORITY_NORMAL)
	RadioSystem.say(&"dispatch", "LINE_URGENT", RadioSystem.PRIORITY_URGENT)
	RadioSystem.tick(0.0)
	assert_eq(str(RadioSystem.current_message.get("text_key", "")), "LINE_URGENT", "urgent first")
	RadioSystem.skip_all()
	var keys: Array[String] = []
	for entry: Dictionary in RadioSystem.get_log():
		keys.append(str(entry["text_key"]))
	assert_eq(keys, ["LINE_URGENT", "LINE_NORMAL", "LINE_CHATTER"] as Array[String], "log order")
	assert_false(RadioSystem.is_busy(), "queue empty after skip_all")


func test_line_stays_on_screen_for_its_time() -> void:
	var finished: Array[int] = []
	var on_finished: Callable = func(entry: Dictionary) -> void: finished.append(int(entry["id"]))
	RadioSystem.message_finished.connect(on_finished)
	RadioSystem.say(&"dispatch", "LINE_ONE")
	RadioSystem.tick(0.0)
	assert_true(RadioSystem.is_busy(), "line on screen")
	RadioSystem.tick(RadioSystem.settings.line_min_s * 0.5)
	assert_true(finished.is_empty(), "not finished before the minimum time")
	RadioSystem.tick(RadioSystem.settings.line_min_s)
	assert_eq(finished.size(), 1, "finished after its time")
	RadioSystem.message_finished.disconnect(on_finished)


func test_log_filter_and_cap() -> void:
	RadioSystem.settings.log_max_entries = 3
	RadioSystem.say(&"dispatch", "LINE_A")
	RadioSystem.say(&"rafi", "LINE_B")
	RadioSystem.say(&"rafi", "LINE_C")
	RadioSystem.say(&"meir", "LINE_D")
	RadioSystem.skip_all()
	assert_eq(RadioSystem.get_log().size(), 3, "log capped")
	assert_eq(str(RadioSystem.get_log()[0]["text_key"]), "LINE_B", "oldest line dropped")
	var rafi_lines: Array[Dictionary] = RadioSystem.get_log(&"rafi")
	assert_eq(rafi_lines.size(), 2, "filter by speaker")
	assert_eq(rafi_lines[0]["kind"], &"partner", "log entry keeps the speaker kind")


func test_dialogue_plays_every_line_then_finishes() -> void:
	var done: Array[StringName] = []
	var on_done: Callable = func(dialogue_id: StringName) -> void: done.append(dialogue_id)
	RadioSystem.dialogue_finished.connect(on_done)
	var count: int = RadioSystem.play_dialogue(&"m01_call")
	assert_true(count >= 2, "m01_call has lines: %d" % count)
	RadioSystem.skip_all()
	assert_eq(done, [&"m01_call"] as Array[StringName], "dialogue_finished once")
	assert_eq(RadioSystem.get_log().size(), count, "every line in the log")
	RadioSystem.play_dialogue(&"no_such_dialogue")
	assert_eq(done.size(), 2, "unknown dialogue finishes at once")
	RadioSystem.dialogue_finished.disconnect(on_done)


func test_voice_line_ids_come_from_csv() -> void:
	assert_eq(RadioSystem.dialogue_db.get_voice_line_id("DLG_M01_CALL_1"), &"dlg_m01_call_1", "voice line id")
	assert_eq(RadioSystem.dialogue_db.get_voice_line_id("RADIO_NO_UNITS"), &"radio_no_units", "no units line")


func test_marks_reuse_target_slot_and_replace_oldest() -> void:
	var a: int = RadioSystem.place_mark(Vector3(1.0, 0.0, 0.0), &"thief", &"person")
	var again: int = RadioSystem.place_mark(Vector3(2.0, 0.0, 0.0), &"thief", &"person")
	assert_eq(again, a, "same target keeps its slot")
	assert_eq(RadioSystem.marks.size(), 1, "one mark")
	RadioSystem.place_mark(Vector3(3.0, 0.0, 0.0), &"car", &"vehicle")
	RadioSystem.place_mark(Vector3(4.0, 0.0, 0.0))
	assert_eq(RadioSystem.marks.size(), RadioSystem.MARK_SLOTS, "all slots used")
	var replaced: int = RadioSystem.place_mark(Vector3(5.0, 0.0, 0.0), &"other", &"person")
	assert_eq(replaced, 0, "oldest slot replaced")
	assert_false(RadioSystem.is_target_marked(&"thief"), "old target lost its mark")
	assert_eq(RadioSystem.find_mark_for_kinds(["vehicle"]), 1, "find by kind")
	RadioSystem.clear_all_marks()
	assert_eq(RadioSystem.marks.size(), 0, "cleared")


func test_commands_follow_rank_context_and_marks() -> void:
	RankSystem.rank = 1
	var ids: Array[StringName] = []
	for command: Dictionary in RadioSystem.get_commands_for(&"rafi"):
		ids.append(StringName(str(command["id"])))
	assert_true(ids.has(&"follow_me"), "follow me at rank 1")
	assert_true(ids.has(&"hold"), "hold at rank 1")
	assert_true(ids.has(&"move_to"), "move to mark at rank 1")
	assert_true(ids.has(&"arrest_marked"), "arrest marked at rank 1")
	assert_false(ids.has(&"pick_lock"), "pick lock only in stealth")
	RadioSystem.set_context(&"stealth")
	var stealth_ids: Array[StringName] = []
	for command: Dictionary in RadioSystem.get_commands_for(&"rafi"):
		stealth_ids.append(StringName(str(command["id"])))
	assert_true(stealth_ids.has(&"pick_lock"), "pick lock in stealth")
	assert_false(stealth_ids.has(&"arrest_marked"), "no plain arrest in stealth")
	RadioSystem.set_context(&"normal")
	assert_false(RadioSystem.send_command(&"rafi", &"move_to"), "move to needs a mark")
	RadioSystem.place_mark(Vector3(1.0, 0.0, 1.0))
	var issued: Array[StringName] = []
	var on_issued: Callable = func(recipient: StringName, command_id: StringName, _mark: int) -> void: issued.append(StringName("%s:%s" % [recipient, command_id]))
	RadioSystem.command_issued.connect(on_issued)
	assert_true(RadioSystem.send_command(&"rafi", &"move_to"), "move to with a mark")
	assert_true(RadioSystem.send_command(&"partners", &"follow_me"), "follow me")
	assert_false(RadioSystem.send_command(&"meir", &"arrest_marked"), "arrest needs a person mark")
	RadioSystem.place_mark(Vector3(2.0, 0.0, 2.0), &"thief", &"person")
	assert_true(RadioSystem.send_command(&"meir", &"arrest_marked"), "arrest the marked person")
	assert_eq(issued, [&"rafi:move_to", &"partners:follow_me", &"meir:arrest_marked"] as Array[StringName], "issued")
	assert_true(RadioSystem.repeat_last_command(), "short press repeats the last command")
	RadioSystem.command_issued.disconnect(on_issued)
	RadioSystem.skip_all()
	var speakers: Array[StringName] = []
	for entry: Dictionary in RadioSystem.get_log():
		speakers.append(entry["speaker_id"] as StringName)
	assert_true(speakers.has(&"rafi") and speakers.has(&"meir"), "partners answer on the radio")


func test_backup_with_no_free_units_says_no_units() -> void:
	RankSystem.rank = 1
	var rejected: Array[String] = []
	var on_rejected: Callable = func(_r: StringName, _c: StringName, reason: String) -> void: rejected.append(reason)
	RadioSystem.command_rejected.connect(on_rejected)
	assert_false(RadioSystem.send_command(&"dispatch", &"call_backup"), "backup locked below its rank")
	RankSystem.rank = 4
	assert_eq(RadioSystem.count_free_units(), 0, "no patrol units in stage 1")
	assert_false(RadioSystem.send_command(&"dispatch", &"call_backup"), "no units")
	assert_eq(rejected, ["RADIO_COMMAND_LOCKED", "RADIO_NO_UNITS"] as Array[String], "reasons")
	RadioSystem.skip_all()
	var log: Array[Dictionary] = RadioSystem.get_log()
	assert_eq(log.size(), 1, "dispatcher answers once")
	assert_eq(str(log[0]["text_key"]), "RADIO_NO_UNITS", "no units line")
	assert_eq(log[0]["speaker_id"], &"dispatch", "the dispatcher answers")
	RadioSystem.register_unit(&"patrol_13", "RADIO_CALLSIGN_DISPATCH", "RADIO_NAME_DISPATCH", &"patrol")
	assert_eq(RadioSystem.count_free_units(), 1, "a registered patrol is free")
	assert_true(RadioSystem.send_command(&"dispatch", &"call_backup"), "backup with a free unit")
	RadioSystem.unregister_unit(&"patrol_13")
	RadioSystem.command_rejected.disconnect(on_rejected)


func test_flag_locked_command() -> void:
	RankSystem.rank = 1
	var had_flag: Variant = GameState.get_flag(&"unlock_monitor_corner", null)
	GameState.set_flag(&"unlock_monitor_corner", false)
	RadioSystem.register_unit(&"patrol_13", "RADIO_CALLSIGN_DISPATCH", "RADIO_NAME_DISPATCH", &"patrol")
	var ids: Array[StringName] = []
	for command: Dictionary in RadioSystem.get_commands_for(&"patrol_13"):
		ids.append(StringName(str(command["id"])))
	assert_false(ids.has(&"install_camera"), "install camera waits for the monitor corner (0.4)")
	GameState.set_flag(&"unlock_monitor_corner", true)
	ids.clear()
	for command: Dictionary in RadioSystem.get_commands_for(&"patrol_13"):
		ids.append(StringName(str(command["id"])))
	assert_true(ids.has(&"install_camera"), "install camera after 0.4")
	RadioSystem.unregister_unit(&"patrol_13")
	if had_flag == null:
		GameState.flags.erase(&"unlock_monitor_corner")
	else:
		GameState.set_flag(&"unlock_monitor_corner", had_flag)

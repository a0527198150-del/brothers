extends Control
## Stage-0 voice test (CLAUDE.md §8.1 "voice" screen): lists the voices of both Windows lists (marks the
## Hebrew ones), "create a sentence" (System.Speech), "try the alternative path" (WinRT), plays the WAV on
## the Radio bus with its filter, and shows which path worked, the time and the errors. Everything also
## goes into user://voice/voice_report.txt, which the benchmark report includes. On other systems it
## shows a clear message that the test runs only on Windows.

const SCREEN_NAME: StringName = &"voice_test"
const BACKGROUND: Color = Color(0.106, 0.165, 0.29, 1.0)
const CARD: Color = Color(0.06, 0.09, 0.17, 0.95)
const SILVER: Color = Color(0.753, 0.776, 0.808)
const GOLD: Color = Color(0.831, 0.655, 0.173)
const GOOD: Color = Color(0.247, 0.639, 0.302)
const BAD: Color = Color(0.784, 0.063, 0.18)
const SIREN_BLUE: Color = Color(0.122, 0.373, 0.839)
const MARGIN_PX: int = 28
const GAP_PX: int = 14
const BAR_HEIGHT_PX: float = 6.0
const LIST_HEIGHT_PX: float = 190.0
const BUTTON_HEIGHT_PX: float = 58.0
const NOT_WINDOWS_FONT_SIZE: int = 40

var bank: VoiceBank = null
var attempts: Array[Dictionary] = []

var _status_label: Label = null
var _detail_label: Label = null
var _old_list: VBoxContainer = null
var _new_list: VBoxContainer = null
var _create_button: Button = null
var _alt_button: Button = null
var _play_button: Button = null
var _copy_button: Button = null
var _back_button: Button = null
var _stick_state: Dictionary = {}
var _own_bank: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIManager.push_screen(SCREEN_NAME)
	_find_bank()
	_build()
	bank.job_finished.connect(_on_job_finished)
	if not bank.is_supported():
		_show_not_windows()
		return
	_set_status(tr(&"VOICE_SCANNING"), Constants.UI_COLOR_TEXT)
	bank.start_job(VoiceBank.JOB_LIST_VOICES)


func _exit_tree() -> void:
	if UIManager.get_top_screen() == SCREEN_NAME:
		UIManager.pop_screen()


func _unhandled_input(event: InputEvent) -> void:
	if MenuFocus.handle_stick(event, get_viewport(), _stick_state):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _find_bank() -> void:
	var shared: VoiceBank = AudioDirector.voice_bank as VoiceBank
	if shared != null:
		bank = shared
		return
	bank = VoiceBank.new()
	_own_bank = true
	add_child(bank)


func _build() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var bar: HBoxContainer = HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.custom_minimum_size = Vector2(0.0, BAR_HEIGHT_PX)
	bar.add_theme_constant_override(&"separation", 0)
	for colour: Color in [BAD, SIREN_BLUE]:
		var half: ColorRect = ColorRect.new()
		half.color = colour
		half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(half)
	add_child(bar)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, MARGIN_PX)
	add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", GAP_PX)
	margin.add_child(column)
	var title: Label = Label.new()
	title.text = tr(&"VOICE_TITLE")
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_HEADER + 8)
	column.add_child(title)
	var sentence: Label = Label.new()
	sentence.text = tr(&"TOOLS_VOICE_SENTENCE").format({"text": tr(Constants.VOICE_TEST_LINE_KEY)})
	sentence.add_theme_color_override(&"font_color", SILVER)
	column.add_child(sentence)
	var lists: HBoxContainer = HBoxContainer.new()
	lists.add_theme_constant_override(&"separation", GAP_PX)
	column.add_child(lists)
	_old_list = _list_card(lists, tr(&"VOICE_LIST_OLD"))
	_new_list = _list_card(lists, tr(&"VOICE_LIST_NEW"))
	var status_card: PanelContainer = _card()
	column.add_child(status_card)
	var status_column: VBoxContainer = VBoxContainer.new()
	status_card.add_child(status_column)
	_status_label = Label.new()
	_status_label.add_theme_font_override(&"font", UIManager.get_font(&"ui_black"))
	_status_label.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_LARGE)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_column.add_child(_status_label)
	_detail_label = Label.new()
	_detail_label.theme_type_variation = &"SmallLabel"
	_detail_label.add_theme_color_override(&"font_color", Constants.UI_COLOR_TEXT)
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_column.add_child(_detail_label)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", GAP_PX)
	column.add_child(buttons)
	_create_button = _button(buttons, tr(&"VOICE_CREATE_LINE"), _on_create_pressed)
	_alt_button = _button(buttons, tr(&"VOICE_TRY_ALT"), _on_alt_pressed)
	_play_button = _button(buttons, tr(&"VOICE_PLAY_AGAIN"), _on_play_pressed)
	_copy_button = _button(buttons, tr(&"REPORT_COPY"), _on_copy_pressed)
	_back_button = _button(buttons, tr(&"MENU_BACK_TO_MENU"), _on_back_pressed)
	_play_button.disabled = bank.get_wav_path(Constants.VOICE_TEST_LINE_ID).is_empty()
	_create_button.grab_focus.call_deferred()


func _list_card(parent: Container, heading: String) -> VBoxContainer:
	var card: PanelContainer = _card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var column: VBoxContainer = VBoxContainer.new()
	card.add_child(column)
	var label: Label = Label.new()
	label.text = heading
	label.add_theme_font_override(&"font", UIManager.get_font(&"ui_bold"))
	label.add_theme_color_override(&"font_color", SILVER)
	column.add_child(label)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0.0, LIST_HEIGHT_PX)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var items: VBoxContainer = VBoxContainer.new()
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(items)
	return items


func _card() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = CARD
	box.border_color = SILVER.darkened(0.4)
	box.set_border_width_all(1)
	box.set_corner_radius_all(Constants.UI_CORNER_RADIUS)
	box.set_content_margin_all(GAP_PX)
	panel.add_theme_stylebox_override(&"panel", box)
	return panel


func _button(parent: Container, text: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, BUTTON_HEIGHT_PX)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(handler)
	parent.add_child(button)
	return button


func _show_not_windows() -> void:
	for button: Button in [_create_button, _alt_button, _play_button]:
		button.disabled = true
	_set_status(tr(&"VOICE_NOT_WINDOWS"), GOLD)
	_status_label.add_theme_font_size_override(&"font_size", NOT_WINDOWS_FONT_SIZE)
	_detail_label.text = tr(&"TOOLS_VOICE_NOT_WINDOWS_DETAIL").format({"os": BenchmarkReport.ltr(OS.get_name())})
	for list: VBoxContainer in [_old_list, _new_list]:
		_add_item(list, tr(&"TOOLS_VOICE_WINDOWS_ONLY"), Constants.UI_COLOR_TEXT_DIM)
	attempts.append({"job": &"none", "ok": false, "status": &"not_windows", "error": "not_windows", "seconds": 0.0})
	_write_report()
	_back_button.grab_focus.call_deferred()


func _on_create_pressed() -> void:
	_start(&"system_speech")


func _on_alt_pressed() -> void:
	_start(&"winrt")


func _start(job: StringName) -> void:
	if bank.is_busy():
		return
	_set_status(tr(&"VOICE_STATUS_WORKING"), Constants.UI_COLOR_TEXT)
	_detail_label.text = ""
	bank.start_job(job)


func _on_play_pressed() -> void:
	_play()


func _play() -> void:
	var path: String = bank.get_wav_path(Constants.VOICE_TEST_LINE_ID)
	if path.is_empty():
		return
	if AudioDirector.play_radio_wav(path):
		_detail_label.text = tr(&"VOICE_PLAYING") + "\n" + _detail_label.text


func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(_build_report())
	_detail_label.text = tr(&"REPORT_COPIED") + "\n" + _detail_label.text


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(Constants.MAIN_MENU_SCENE_PATH)


func _on_job_finished(result: Dictionary) -> void:
	var job: StringName = result.get("job", &"")
	if job == &"list_voices":
		_fill_lists()
		_set_status(tr(&"TOOLS_VOICE_READY_TO_CREATE"), Constants.UI_COLOR_TEXT)
		_write_report()
		return
	attempts.append(result)
	var seconds_text: String = tr(&"VOICE_TIME_TAKEN").format({"seconds": "%.1f" % BenchmarkReport.num(result, "seconds", 0.0)})
	var method_key: String = "VOICE_METHOD_NEW" if job == &"winrt" else "VOICE_METHOD_OLD"
	if BenchmarkReport.flag(result, "ok"):
		_set_status(tr(&"VOICE_STATUS_SUCCESS"), GOOD)
		_detail_label.text = tr(&"VOICE_METHOD_USED").format({"method": tr(method_key)}) + "\n" + seconds_text
		_play_button.disabled = false
		_play()
	else:
		var status_value: StringName = result.get("status", &"failed")
		var headline: String = tr(&"VOICE_NO_HEBREW") if status_value == &"no_hebrew_voice" else tr(&"VOICE_STATUS_FAILED")
		_set_status(headline, BAD)
		_detail_label.text = tr(method_key) + "\n" + seconds_text + "\n" \
				+ tr(&"VOICE_ERROR").format({"error": str(result.get("error", ""))})
		if job == &"system_speech":
			_detail_label.text += "\n" + tr(&"TOOLS_VOICE_TRY_ALT_HINT")
			_alt_button.grab_focus()
	_write_report()


func _fill_lists() -> void:
	var voices: Dictionary = bank.read_voices()
	var old_voices: Array = voices.get("old", [])
	var new_voices: Array = voices.get("new", [])
	_fill_list(_old_list, old_voices)
	_fill_list(_new_list, new_voices)
	var errors: PackedStringArray = voices.get("errors", PackedStringArray())
	if not errors.is_empty():
		_detail_label.text = tr(&"VOICE_ERROR").format({"error": " | ".join(errors)})


func _fill_list(list: VBoxContainer, voices: Array) -> void:
	for child: Node in list.get_children():
		child.queue_free()
	if voices.is_empty():
		_add_item(list, tr(&"VOICE_LIST_EMPTY"), Constants.UI_COLOR_TEXT_DIM)
		return
	for voice: Dictionary in voices:
		var hebrew: bool = BenchmarkReport.flag(voice, "hebrew")
		var text: String = BenchmarkReport.ltr("%s · %s · %s" % [voice.get("name", ""), voice.get("culture", ""),
				voice.get("gender", "")])
		if hebrew:
			text = tr(&"VOICE_HEBREW_MARK") + " ✓  " + text
		_add_item(list, text, GOLD if hebrew else Constants.UI_COLOR_TEXT)


func _add_item(list: VBoxContainer, text: String, colour: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_SMALL + 2)
	label.add_theme_color_override(&"font_color", colour)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(label)


func _set_status(text: String, colour: Color) -> void:
	_status_label.text = text
	_status_label.add_theme_color_override(&"font_color", colour)


## Report section (Hebrew labels + values) for the clipboard and for the benchmark report.
func _build_report() -> String:
	var lines: PackedStringArray = []
	lines.append(BenchmarkReport.report_line("BENCH_OS", OS.get_name()))
	if not bank.is_supported():
		lines.append(tr(&"VOICE_NOT_WINDOWS"))
		return "\n".join(lines)
	lines.append(BenchmarkReport.report_line("TOOLS_REPORT_VOICE_DIR", bank.get_voice_dir_absolute()))
	var voices: Dictionary = bank.read_voices()
	for list_key: String in ["old", "new"]:
		var heading: String = "VOICE_LIST_OLD" if list_key == "old" else "VOICE_LIST_NEW"
		var names: PackedStringArray = []
		for voice: Dictionary in voices.get(list_key, []):
			var mark: String = " [" + tr(&"VOICE_HEBREW_MARK") + "]" if BenchmarkReport.flag(voice, "hebrew") else ""
			names.append("%s (%s)%s" % [voice.get("name", ""), voice.get("culture", ""), mark])
		lines.append(BenchmarkReport.report_line(heading, ", ".join(names) if not names.is_empty() else tr(&"VOICE_LIST_EMPTY")))
	for error: String in voices.get("errors", PackedStringArray()):
		lines.append(tr(&"VOICE_ERROR").format({"error": error}))
	for attempt: Dictionary in attempts:
		var method_key: String = "VOICE_METHOD_NEW" if attempt.get("job", &"") == &"winrt" else "VOICE_METHOD_OLD"
		var outcome: String = tr(&"VOICE_STATUS_SUCCESS") if BenchmarkReport.flag(attempt, "ok") else tr(&"VOICE_STATUS_FAILED")
		lines.append("%s: %s · %s · %s" % [tr(method_key), outcome,
				tr(&"VOICE_TIME_TAKEN").format({"seconds": "%.1f" % BenchmarkReport.num(attempt, "seconds", 0.0)}),
				str(attempt.get("error", ""))])
	return "\n".join(lines)


func _write_report() -> void:
	var folder: String = ProjectSettings.globalize_path(Constants.VOICE_DIR)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return
	BenchmarkReport.save_report(_build_report(), BenchmarkReport.VOICE_REPORT_PATH)

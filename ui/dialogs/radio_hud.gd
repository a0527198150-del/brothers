class_name RadioHud
extends CanvasLayer
## Radio on the screen (partF HUD table, partD): subtitles at the bottom centre with the
## speaker name in colour, the 4-line feed in the bottom left (fades after 8 s), the yes / no request window
## on the right with a 10 s ring, the full radio log (J) with a unit filter, the radio wheel (hold Q / LB)
## and short notices (a command that needs a mark). Add one instance to the game scene; it only listens to
## RadioSystem and calls RadioSystem back.

const WHEEL_SCRIPT: GDScript = preload("res://ui/radio_wheel/radio_wheel.gd")
const RING_SCRIPT: GDScript = preload("res://ui/dialogs/timer_ring.gd")
const HUD_LAYER: int = 20
const SUBTITLE_WIDTH: float = 900.0
const SUBTITLE_BOTTOM_MARGIN: float = 96.0
const FEED_WIDTH: float = 520.0
const FEED_MARGIN: float = 24.0
const REQUEST_WIDTH: float = 400.0
const LOG_SIZE: Vector2 = Vector2(940.0, 560.0)
const NOTICE_SECONDS: float = 2.5
const PANEL_ALPHA: float = 0.78
const BEEP_GAP_S: float = 0.28
const BEEP_PATH: String = "res://audio/radio/radio_beep.wav"
const STATIC_PATH: String = "res://audio/sfx/radio_static.wav"

var wheel: RadioWheel = null
var subtitle_panel: PanelContainer = null
var subtitle_label: RichTextLabel = null
var feed_box: VBoxContainer = null
var request_panel: PanelContainer = null
var request_text: Label = null
var request_keys: Label = null
var request_ring: Control = null
var log_panel: PanelContainer = null
var log_rows: VBoxContainer = null
var log_scroll: ScrollContainer = null
var log_filter: OptionButton = null
var notice_label: Label = null
static var _space_before_number: RegEx = null
static var _number_then_mark: RegEx = null

var _feed_lines: Array[Dictionary] = []
var _wheel_pressed_s: float = -1.0
var _saved_time_scale: float = 1.0
var _notice_left_s: float = 0.0
var _filter_ids: Array[StringName] = []
var _beeps_left: int = 0
var _beep_wait_s: float = 0.0
var _beep: AudioStreamPlayer = null
var _static: AudioStreamPlayer = null


func _ready() -> void:
	layer = HUD_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_subtitles()
	_build_feed()
	_build_request()
	_build_log()
	_build_notice()
	wheel = WHEEL_SCRIPT.new() as RadioWheel
	wheel.name = "RadioWheel"
	add_child(wheel)
	wheel.command_chosen.connect(_on_wheel_command)
	RadioSystem.message_started.connect(_on_message_started)
	RadioSystem.message_finished.connect(_on_message_finished)
	RadioSystem.request_opened.connect(_on_request_opened)
	RadioSystem.request_closed.connect(_on_request_closed)
	RadioSystem.request_timer_changed.connect(_on_request_timer)
	RadioSystem.command_rejected.connect(_on_command_rejected)
	RadioSystem.log_added.connect(_on_log_added)
	RadioSystem.beeps_requested.connect(func(count: int) -> void:
		_beeps_left = count
		_beep_wait_s = 0.0)
	_beep = _make_player(BEEP_PATH, -8.0)
	_static = _make_player(STATIC_PATH, -14.0)


func _make_player(path: String, volume_db: float) -> AudioStreamPlayer:
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.bus = Constants.BUS_RADIO
	sound.volume_db = volume_db
	if ResourceLoader.exists(path):
		sound.stream = load(path) as AudioStream
	add_child(sound)
	return sound


## The dispatcher's beeps, one after the other, and static under a line with poor reception.
func _update_radio_sounds(real_delta: float) -> void:
	if _beeps_left > 0:
		_beep_wait_s -= real_delta
		if _beep_wait_s <= 0.0:
			_beeps_left -= 1
			_beep_wait_s = BEEP_GAP_S
			_beep.play()
	var noisy: bool = subtitle_panel.visible and float(RadioSystem.current_message.get("reception", 1.0)) < RadioSystem.POOR_RECEPTION
	if noisy != _static.playing:
		if noisy:
			_static.play()
		else:
			_static.stop()


func _process(delta: float) -> void:
	var real_delta: float = delta / maxf(Engine.time_scale, 0.01)
	_update_radio_sounds(real_delta)
	if _wheel_pressed_s >= 0.0 and not wheel.is_open:
		_wheel_pressed_s += real_delta
		if _wheel_pressed_s >= Constants.INPUT_HOLD_THRESHOLD_S:
			open_wheel()
	for line: Dictionary in _feed_lines:
		line["age"] = float(line["age"]) + real_delta
		var label: Control = line["node"] as Control
		var life: float = RadioSystem.settings.feed_line_life_s
		label.modulate.a = clampf((life - float(line["age"])) / 1.0, 0.0, 1.0)
	while not _feed_lines.is_empty() and float(_feed_lines[0]["age"]) >= RadioSystem.settings.feed_line_life_s:
		(_feed_lines.pop_front()["node"] as Node).queue_free()
	if _notice_left_s > 0.0:
		_notice_left_s -= real_delta
		notice_label.visible = _notice_left_s > 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"radio_wheel") and not event.is_echo():
		_wheel_pressed_s = 0.0
		get_viewport().set_input_as_handled()
	elif event.is_action_released(&"radio_wheel"):
		if wheel.is_open:
			close_wheel(true)
		elif _wheel_pressed_s >= 0.0:
			RadioSystem.repeat_last_command()
		_wheel_pressed_s = -1.0
		get_viewport().set_input_as_handled()
	elif wheel.is_open and event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		close_wheel(false)
		_wheel_pressed_s = -1.0
		get_viewport().set_input_as_handled()
	elif wheel.is_open and event.is_action_pressed(&"radio_no"):
		close_wheel(false)
		_wheel_pressed_s = -1.0
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"radio_yes") and RadioSystem.has_active_request():
		RadioSystem.answer_request(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"radio_no") and RadioSystem.has_active_request():
		RadioSystem.answer_request(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"radio_log"):
		toggle_log()
		get_viewport().set_input_as_handled()
	elif log_panel.visible and event.is_action_pressed(&"pause"):
		toggle_log()
		get_viewport().set_input_as_handled()


## Opens the wheel and slows the game (partD: 25%).
func open_wheel() -> void:
	if wheel.is_open:
		return
	_saved_time_scale = Engine.time_scale
	Engine.time_scale = RadioSystem.settings.wheel_time_scale
	wheel.open()


## Closes the wheel; send = true sends the hovered command.
func close_wheel(send: bool) -> void:
	if not wheel.is_open:
		return
	Engine.time_scale = _saved_time_scale
	wheel.close(send)


## Shows or hides the full radio log (J).
func toggle_log() -> void:
	log_panel.visible = not log_panel.visible
	if log_panel.visible:
		_rebuild_filter()
		_rebuild_log()


# --- Building ------------------------------------------------------------------------------------------

func _panel_style(alpha: float, border: Color = Color(0.0, 0.0, 0.0, 0.0)) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(Constants.UI_COLOR_PANEL.r, Constants.UI_COLOR_PANEL.g, Constants.UI_COLOR_PANEL.b, alpha)
	style.set_corner_radius_all(Constants.UI_CORNER_RADIUS)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(0)
		style.border_width_right = 4
	return style


func _build_subtitles() -> void:
	subtitle_panel = PanelContainer.new()
	subtitle_panel.name = "Subtitles"
	subtitle_panel.add_theme_stylebox_override(&"panel", _panel_style(PANEL_ALPHA))
	subtitle_panel.anchor_left = 0.5
	subtitle_panel.anchor_right = 0.5
	subtitle_panel.anchor_top = 1.0
	subtitle_panel.anchor_bottom = 1.0
	subtitle_panel.offset_left = -SUBTITLE_WIDTH * 0.5
	subtitle_panel.offset_right = SUBTITLE_WIDTH * 0.5
	subtitle_panel.offset_top = -SUBTITLE_BOTTOM_MARGIN - 60.0
	subtitle_panel.offset_bottom = -SUBTITLE_BOTTOM_MARGIN
	subtitle_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_panel.visible = false
	add_child(subtitle_panel)
	subtitle_label = _make_rich(Constants.UI_FONT_SIZE_DEFAULT)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_panel.add_child(subtitle_label)


func _build_feed() -> void:
	var holder: Control = Control.new()
	holder.name = "RadioFeed"
	holder.layout_direction = Control.LAYOUT_DIRECTION_LTR
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	feed_box = VBoxContainer.new()
	feed_box.anchor_left = 0.0
	feed_box.anchor_right = 0.0
	feed_box.anchor_top = 1.0
	feed_box.anchor_bottom = 1.0
	feed_box.offset_left = FEED_MARGIN
	feed_box.offset_right = FEED_MARGIN + FEED_WIDTH
	feed_box.offset_bottom = -FEED_MARGIN
	feed_box.offset_top = -FEED_MARGIN - 10.0
	feed_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	feed_box.alignment = BoxContainer.ALIGNMENT_END
	feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed_box.add_theme_constant_override(&"separation", 4)
	holder.add_child(feed_box)


func _build_request() -> void:
	request_panel = PanelContainer.new()
	request_panel.name = "RequestPrompt"
	request_panel.add_theme_stylebox_override(&"panel", _panel_style(0.92, Constants.UI_COLOR_ACCENT))
	request_panel.anchor_left = 0.0
	request_panel.anchor_right = 0.0
	request_panel.anchor_top = 0.5
	request_panel.anchor_bottom = 0.5
	request_panel.offset_left = FEED_MARGIN
	request_panel.offset_right = FEED_MARGIN + REQUEST_WIDTH
	request_panel.offset_top = -80.0
	request_panel.offset_bottom = 80.0
	request_panel.visible = false
	add_child(request_panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	request_panel.add_child(row)
	request_ring = RING_SCRIPT.new() as Control
	request_ring.custom_minimum_size = Vector2(54.0, 54.0)
	request_ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	row.add_child(request_ring)
	var title: Label = Label.new()
	title.text = tr("RADIO_REQUEST_TITLE")
	title.add_theme_font_override(&"font", UIManager.get_font(&"ui_bold"))
	title.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_SMALL)
	title.modulate = Constants.UI_COLOR_ACCENT
	column.add_child(title)
	request_text = Label.new()
	request_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	request_text.custom_minimum_size = Vector2(REQUEST_WIDTH - 110.0, 0.0)
	request_text.add_theme_font_size_override(&"font_size", 21)
	column.add_child(request_text)
	request_keys = Label.new()
	request_keys.add_theme_font_override(&"font", UIManager.get_font(&"ui_bold"))
	request_keys.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_SMALL)
	column.add_child(request_keys)


func _build_log() -> void:
	log_panel = PanelContainer.new()
	log_panel.name = "RadioLog"
	log_panel.add_theme_stylebox_override(&"panel", _panel_style(0.95))
	log_panel.anchor_left = 0.5
	log_panel.anchor_right = 0.5
	log_panel.anchor_top = 0.5
	log_panel.anchor_bottom = 0.5
	log_panel.offset_left = -LOG_SIZE.x * 0.5
	log_panel.offset_right = LOG_SIZE.x * 0.5
	log_panel.offset_top = -LOG_SIZE.y * 0.5
	log_panel.offset_bottom = LOG_SIZE.y * 0.5
	log_panel.visible = false
	add_child(log_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	log_panel.add_child(column)
	var header: HBoxContainer = HBoxContainer.new()
	column.add_child(header)
	var title: Label = Label.new()
	title.text = tr("RADIO_LOG_TITLE")
	title.add_theme_font_override(&"font", UIManager.get_font(&"title"))
	title.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_LARGE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var filter_label: Label = Label.new()
	filter_label.text = tr("RADIO_LOG_FILTER")
	header.add_child(filter_label)
	log_filter = OptionButton.new()
	log_filter.custom_minimum_size = Vector2(220.0, 0.0)
	log_filter.item_selected.connect(func(_index: int) -> void: _rebuild_log())
	header.add_child(log_filter)
	log_scroll = ScrollContainer.new()
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(log_scroll)
	log_rows = VBoxContainer.new()
	log_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_rows.add_theme_constant_override(&"separation", 6)
	log_scroll.add_child(log_rows)
	var close_hint: Label = Label.new()
	close_hint.text = tr("RADIO_LOG_CLOSE").format({"key": GameState.get_action_prompt(&"radio_log")})
	close_hint.theme_type_variation = &"SmallLabel"
	column.add_child(close_hint)


func _build_notice() -> void:
	notice_label = Label.new()
	notice_label.name = "RadioNotice"
	notice_label.anchor_left = 0.5
	notice_label.anchor_right = 0.5
	notice_label.anchor_top = 0.5
	notice_label.anchor_bottom = 0.5
	notice_label.offset_left = -300.0
	notice_label.offset_right = 300.0
	notice_label.offset_top = 120.0
	notice_label.offset_bottom = 160.0
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.add_theme_font_override(&"font", UIManager.get_font(&"ui_bold"))
	notice_label.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_DEFAULT)
	notice_label.add_theme_constant_override(&"outline_size", 6)
	notice_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	notice_label.visible = false
	add_child(notice_label)


func _make_rich(font_size: int) -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text_direction = Control.TEXT_DIRECTION_RTL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"normal_font_size", font_size)
	label.add_theme_font_size_override(&"bold_font_size", font_size)
	label.add_theme_font_override(&"bold_font", UIManager.get_font(&"ui_bold"))
	label.add_theme_constant_override(&"outline_size", 3)
	label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	return label


## "[b][color]Name:[/color][/b] text" for a radio entry.
func format_line(speaker_id: StringName, text: String, time_text: String = "") -> String:
	var color: Color = RadioSystem.get_speaker_color(speaker_id)
	var prefix: String = ""
	if not time_text.is_empty():
		prefix = "[color=#%s]%s[/color]  " % [Constants.UI_COLOR_TEXT_DIM.to_html(false), time_text]
	return "%s[b][color=#%s]%s:[/color][/b] %s" % [prefix, color.to_html(false), RadioSystem.get_speaker_name(speaker_id), _escape(text)]


func _escape(text: String) -> String:
	return bidi_safe(text).replace("[", "[lb]")


## Keeps numbers in a Hebrew (RTL) line in place (brief: "Hebrew with numbers"): the space before a number
## becomes a no-break space, so a wrapped line never starts with the number ("Street 3!" stays together),
## and a right-to-left mark (U+200F) goes between a number and the punctuation mark that ends its phrase,
## so the mark stays on the number's left. Times and amounts inside the text ("12:01", "5,000") are left alone.
static func bidi_safe(text: String) -> String:
	if _space_before_number == null:
		_space_before_number = RegEx.create_from_string("(?<=\\S) (?=\\d)")
		_number_then_mark = RegEx.create_from_string("(\\d)([!?.,;:])(?=\\s|$)")
	var result: String = _space_before_number.sub(text, char(0x00A0), true)
	return _number_then_mark.sub(result, "$1" + char(0x200F) + "$2", true)


# --- RadioSystem events ------------------------------------------------------------------------------------

func _on_message_started(entry: Dictionary) -> void:
	subtitle_label.text = format_line(entry["speaker_id"] as StringName, RadioSystem.get_entry_text(entry))
	subtitle_panel.visible = true


## A line that ended moves to the feed in the corner (partD: the last lines, fading), so the feed never
## repeats the subtitle that is on screen.
func _on_message_finished(entry: Dictionary) -> void:
	if RadioSystem.current_message.is_empty():
		subtitle_panel.visible = false
	_add_feed_line(entry)


func _on_log_added(_entry: Dictionary) -> void:
	if log_panel.visible:
		_rebuild_log()


func _add_feed_line(entry: Dictionary) -> void:
	var label: RichTextLabel = _make_rich(Constants.UI_FONT_SIZE_SMALL)
	var text: String = RadioSystem.get_entry_text(entry)
	label.text = format_line(entry["speaker_id"] as StringName, text, str(entry.get("time_text", "")))
	label.custom_minimum_size = Vector2(FEED_WIDTH, 0.0)
	feed_box.add_child(label)
	_feed_lines.append({"node": label, "age": 0.0})
	while _feed_lines.size() > RadioSystem.settings.feed_lines:
		(_feed_lines.pop_front()["node"] as Node).queue_free()


func _on_request_opened(_request_id: int) -> void:
	request_text.text = RadioSystem.get_request_text(RadioSystem.active_request)
	request_keys.text = "%s     %s" % [
		tr("RADIO_REQUEST_ACCEPT").format({"key": GameState.get_action_prompt(&"radio_yes")}),
		tr("RADIO_REQUEST_DECLINE").format({"key": GameState.get_action_prompt(&"radio_no")}),
	]
	request_ring.set("fraction", 1.0)
	request_panel.visible = true


func _on_request_closed(_request_id: int, _result: StringName) -> void:
	request_panel.visible = RadioSystem.has_active_request()


func _on_request_timer(_request_id: int, left_s: float, total_s: float) -> void:
	request_ring.set("fraction", left_s / maxf(total_s, 0.01))
	request_ring.set("seconds_left", int(ceil(left_s)))


func _on_command_rejected(_recipient_id: StringName, _command_id: StringName, reason_key: String) -> void:
	show_notice(tr(reason_key).format({"key": GameState.get_action_prompt(&"mark")}))


func _on_wheel_command(recipient_id: StringName, command_id: StringName) -> void:
	RadioSystem.send_command(recipient_id, command_id)


## Short centred notice (2.5 s).
func show_notice(text: String) -> void:
	notice_label.text = text
	notice_label.visible = true
	_notice_left_s = NOTICE_SECONDS


func _rebuild_filter() -> void:
	log_filter.clear()
	_filter_ids.clear()
	log_filter.add_item(tr("RADIO_LOG_FILTER_ALL"))
	_filter_ids.append(&"")
	log_filter.add_item(tr("RADIO_LOG_FILTER_UNITS"))
	_filter_ids.append(&"kind:units")
	for entry: Dictionary in RadioSystem.log_entries:
		var speaker: StringName = entry["speaker_id"] as StringName
		if not _filter_ids.has(speaker):
			_filter_ids.append(speaker)
			log_filter.add_item(RadioSystem.get_speaker_name(speaker))


func _rebuild_log() -> void:
	for child: Node in log_rows.get_children():
		child.queue_free()
	var selected: int = maxi(log_filter.selected, 0)
	var filter_id: StringName = _filter_ids[selected] if selected < _filter_ids.size() else &""
	var entries: Array[Dictionary] = RadioSystem.get_log(filter_id)
	if entries.is_empty():
		var empty: Label = Label.new()
		empty.text = tr("RADIO_LOG_EMPTY")
		empty.theme_type_variation = &"SmallLabel"
		log_rows.add_child(empty)
		return
	for entry: Dictionary in entries:
		var label: RichTextLabel = _make_rich(20)
		var text: String = tr(str(entry["text_key"]))
		var args: Dictionary = entry["args"] as Dictionary
		if not args.is_empty():
			text = text.format(args)
		label.text = format_line(entry["speaker_id"] as StringName, text, str(entry["time_text"]))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		log_rows.add_child(label)
		if entry.get("position") is Vector3:
			_make_row_clickable(label, entry["position"] as Vector3)
	log_scroll.call_deferred(&"set_v_scroll", 1000000)


## A log line of a unit shows on the map where it was at that moment (partD): click it.
func _make_row_clickable(label: RichTextLabel, at: Vector3) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.tooltip_text = tr("RADIO_LOG_SHOW_PLACE")
	label.gui_input.connect(func(event: InputEvent) -> void:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			show_place_on_map(at))


## Closes the log and opens the tablet's map at [param at].
func show_place_on_map(at: Vector3) -> void:
	if log_panel.visible:
		toggle_log()
	var tablet: Node = get_tree().get_first_node_in_group(&"police_tablet")
	if tablet != null and tablet.has_method(&"show_map_point"):
		tablet.call(&"show_map_point", at)

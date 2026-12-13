class_name TabRadio
extends TabletTab
## Radio log tab: the latest radio lines (newest first) with time, speaker in his colour and the text,
## and a button that closes the tablet and opens the full log (J).

const TIME_WIDTH: float = 70.0
const SPEAKER_WIDTH: float = 140.0

var _shown_count: int = -1


func refresh() -> void:
	TabletKit.clear_children(self)
	var head: HBoxContainer = TabletKit.add_row(self, 12)
	TabletKit.add_header(head, tr("TABLET_RADIO_TITLE"))
	TabletKit.add_spacer(head)
	var button: Button = TabletKit.add_button(head, tr("TABLET_RADIO_OPEN_FULL").format({
		"key": GameState.get_action_prompt(&"radio_log")}))
	button.pressed.connect(_on_open_full)
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 4)
	var entries: Array[Dictionary] = RadioSystem.get_log()
	_shown_count = RadioSystem.log_entries.size()
	if entries.is_empty():
		TabletKit.add_paragraph(column, tr("TABLET_RADIO_EMPTY"))
		return
	var first: int = maxi(entries.size() - context.settings.radio_log_lines, 0)
	for i: int in range(entries.size() - 1, first - 1, -1):
		_add_entry(column, entries[i])


## Rebuilds when new radio lines arrived.
func live_update() -> void:
	if RadioSystem.log_entries.size() != _shown_count:
		refresh()


func _add_entry(parent: Control, entry: Dictionary) -> void:
	var card: PanelContainer = TabletKit.add_card(parent, TabletKit.CARD.darkened(0.15))
	var row: HBoxContainer = TabletKit.add_row(card, 12)
	var time_label: Label = TabletKit.add_value(row, str(entry.get("time_text", "")), TabletKit.SMALL_SIZE, TabletKit.DIM,
		&"ui")
	time_label.custom_minimum_size = Vector2(TIME_WIDTH, 0.0)
	var speaker: StringName = entry.get("speaker_id", &"") as StringName
	var name_label: Label = TabletKit.add_text(row, RadioSystem.get_speaker_name(speaker), TabletKit.SMALL_SIZE,
		RadioSystem.get_speaker_color(speaker), &"ui_bold")
	name_label.custom_minimum_size = Vector2(SPEAKER_WIDTH, 0.0)
	TabletKit.add_paragraph(row, RadioSystem.get_entry_text(entry), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)


func _on_open_full() -> void:
	close_requested.emit()
	# The full log (J panel) belongs to the radio HUD; ask it the same way the J key does.
	var press: InputEventAction = InputEventAction.new()
	press.action = &"radio_log"
	press.pressed = true
	Input.parse_input_event(press)
	var release: InputEventAction = InputEventAction.new()
	release.action = &"radio_log"
	release.pressed = false
	Input.parse_input_event(release)

class_name TabGuide
extends TabletTab
## Guide tab (partF "guide"): one page for every system - a few sentences and the keys as they are set now.

## Topic -> the actions whose keys are shown under it.
const TOPICS: Dictionary[StringName, Array] = {
	&"controls": [&"sprint", &"jump", &"crouch", &"cover", &"interact", &"tablet", &"map"],
	&"arrest": [&"shout", &"takedown_cuff", &"interact"],
	&"booking": [&"interact"],
	&"meters": [&"map"],
	&"radio": [&"radio_wheel", &"mark", &"radio_yes", &"radio_no", &"radio_log"],
	&"evidence": [&"evidence_camera", &"forensic", &"interact"],
	&"board": [&"tablet"],
	&"interrogation": [&"interact"],
	&"spies": [&"interact"],
	&"cameras": [&"interact", &"wall_save_clip", &"wall_rewind", &"wall_forward", &"mark"],
	&"money": [&"tablet"],
	&"station": [&"interact"],
	&"ranks": [&"tablet"],
	&"wounded": [&"radio_wheel"],
	&"driving": [&"siren_toggle", &"siren_tone", &"horn", &"plate_check", &"handbrake"],
}

var topic: StringName = &"controls"
var _page: VBoxContainer = null


func refresh() -> void:
	TabletKit.clear_children(self)
	var row: HBoxContainer = TabletKit.add_row(self, 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: VBoxContainer = TabletKit.add_column(row, 0)
	side.custom_minimum_size = Vector2(230.0, 0.0)
	var list: VBoxContainer = TabletKit.add_scroll_column(side, 4)
	for id: StringName in TOPICS:
		var button: Button = TabletKit.add_button(list, tr("GUIDE_%s_TITLE" % String(id).to_upper()))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.button_pressed = id == topic
		button.set_meta(&"topic", id)
		button.pressed.connect(func() -> void: show_topic(id))
	var card: PanelContainer = TabletKit.add_card(row, TabletKit.CARD, 18)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page = TabletKit.add_scroll_column(card, 10)
	_fill()


func show_topic(id: StringName) -> void:
	topic = id
	TabletKit.clear_children(_page)
	_fill()


func _fill() -> void:
	var up: String = String(topic).to_upper()
	TabletKit.add_text(_page, tr("GUIDE_%s_TITLE" % up), TabletKit.TITLE_SIZE, TabletKit.GOLD, &"title")
	TabletKit.add_paragraph(_page, tr("GUIDE_%s_TEXT" % up), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	TabletKit.add_text(_page, tr("GUIDE_KEYS"), TabletKit.SMALL_SIZE, TabletKit.SILVER, &"ui_bold")
	for action: StringName in TOPICS[topic]:
		var row: HBoxContainer = TabletKit.add_row(_page, 12)
		var key: PanelContainer = TabletKit.add_card(row, Color(0.93, 0.93, 0.95), 6)
		key.custom_minimum_size = Vector2(64.0, 0.0)
		TabletKit.add_value(key, GameState.get_action_prompt(action), TabletKit.SMALL_SIZE, StationScreen.INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		TabletKit.add_text(row, tr("GUIDE_ACTION_" + String(action).to_upper()), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE).size_flags_vertical = Control.SIZE_SHRINK_CENTER

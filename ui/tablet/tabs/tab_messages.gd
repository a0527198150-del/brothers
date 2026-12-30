class_name TabMessages
extends TabletTab
## Messages tab: father Shimon, the Mayor, Graves, prosecutor Davies, the lab, the weekly report. The list on the
## right, the letter on the left.

const LIST_WIDTH: float = 330.0
const FACE: Vector2i = Vector2i(96, 112)
const PAPER: Color = Color(0.95, 0.93, 0.87)

var selected: int = 0
var _list: VBoxContainer = null
var _letter: VBoxContainer = null
var _count: int = -1


func refresh() -> void:
	TabletKit.clear_children(self)
	_count = StationOps.inbox.messages.size()
	if StationOps.inbox.messages.is_empty():
		TabletKit.add_paragraph(self, tr("TABLET_MESSAGES_EMPTY"), TabletKit.TEXT_SIZE)
		return
	if StationOps.inbox.get_message(selected).is_empty():
		selected = StationData.i(StationOps.inbox.messages[0]["id"])
	var row: HBoxContainer = TabletKit.add_row(self, 12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: VBoxContainer = TabletKit.add_column(row, 0)
	side.custom_minimum_size = Vector2(LIST_WIDTH, 0.0)
	_list = TabletKit.add_scroll_column(side, 5)
	for message: Dictionary in StationOps.inbox.messages:
		_add_row(message)
	var paper: PanelContainer = TabletKit.add_card(row, PAPER, 18)
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_letter = TabletKit.add_scroll_column(paper, 10)
	_fill_letter()


func live_update() -> void:
	if StationOps.inbox.messages.size() != _count:
		refresh()


func _add_row(message: Dictionary) -> void:
	var id: int = StationData.i(message["id"])
	var read: bool = StationData.b(message["read"])
	var button: Button = TabletKit.add_button(_list, "", TabletKit.SMALL_SIZE)
	button.custom_minimum_size = Vector2(LIST_WIDTH - 24.0, 58.0)
	button.toggle_mode = true
	button.button_pressed = id == selected
	button.set_meta(&"message", id)
	var column: VBoxContainer = TabletKit.add_column(button, 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	var top: HBoxContainer = TabletKit.add_row(column, 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not read:
		TabletKit.add_text(top, "●", TabletKit.TINY_SIZE, TabletKit.GOLD)
	TabletKit.add_text(top, tr("SENDER_" + str(message["from"]).to_upper()), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE if not read else TabletKit.SILVER, &"ui_bold")
	TabletKit.add_spacer(top).mouse_filter = Control.MOUSE_FILTER_IGNORE
	TabletKit.add_text(top, tr("TABLET_DAY").format({"day": TabletText.number_ltr(StationData.i(message["day"]))}), TabletKit.TINY_SIZE, TabletKit.DIM)
	var subject: Label = TabletKit.add_text(column, _subject(message), TabletKit.TINY_SIZE, TabletKit.DIM)
	subject.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	subject.clip_text = true
	button.pressed.connect(func() -> void: open_message(id))


static func _subject(message: Dictionary) -> String:
	return StationData.text(str(message["subject_key"])).format(StationInbox._translate_args(StationData.dict(message.get("args", {}))))


func open_message(id: int) -> void:
	selected = id
	StationOps.inbox.mark_read(id)
	refresh()
	for node: Node in _list.get_children():
		if node is Button and StationData.i(node.get_meta(&"message", 0)) == id:
			(node as Button).grab_focus.call_deferred()


func _fill_letter() -> void:
	var message: Dictionary = StationOps.inbox.get_message(selected)
	if message.is_empty():
		return
	StationOps.inbox.mark_read(selected)
	var head: HBoxContainer = TabletKit.add_row(_letter, 14)
	var look: HumanLook = PeopleLooks.for_sender(StringName(str(message["from"])))
	if look != null:
		var face: PortraitView = PortraitView.create(PortraitView.SCENE_PHOTO, FACE)
		head.add_child(face)
		face.show_look(look)
	var names: VBoxContainer = TabletKit.add_column(head, 2)
	TabletKit.add_text(names, _subject(message), TabletKit.TITLE_SIZE, StationScreen.INK, &"title")
	TabletKit.add_text(names, tr("SENDER_" + str(message["from"]).to_upper()), TabletKit.SMALL_SIZE, Color(0.3, 0.3, 0.34), &"ui_bold")
	TabletKit.add_text(names, tr("EVIDENCE_WHEN").format({"day": TabletText.number_ltr(StationData.i(message["day"])), "time": TabletText.ltr(StationData.clock_text(StationData.f(message["hour"])))}), TabletKit.TINY_SIZE, Color(0.42, 0.42, 0.46))
	for line: String in StationInbox.get_body_text(message).split("\n"):
		TabletKit.add_paragraph(_letter, line, TabletKit.TEXT_SIZE, StationScreen.INK)


func first_focus() -> Control:
	return super() if _list == null else _find_focusable(_list)

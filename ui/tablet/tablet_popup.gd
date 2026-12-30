class_name TabletPopup
extends Control
## A small question on top of a tablet tab (what connects the two cards, are you sure). One at a time; B / Backspace
## or the "no" button closes it. The tab adds it to its overlay root with TabletPopup.open_on(tab).

signal closed

const WIDTH: float = 520.0

static var _open: TabletPopup = null

var column: VBoxContainer = null
var _back: Control = null


## Opens an empty popup over [param host]; fill [member column] and call focus_first().
static func open_on(host: Control, title: String) -> TabletPopup:
	close_open()
	var popup: TabletPopup = TabletPopup.new()
	_open = popup
	popup._back = host.get_viewport().gui_get_focus_owner() if host.is_inside_tree() else null
	popup.top_level = true
	host.add_child(popup)
	popup.global_position = Vector2.ZERO
	popup.size = host.get_viewport_rect().size
	popup._build(title)
	return popup


func _build(title: String) -> void:
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card: PanelContainer = TabletKit.add_card(center, TabletKit.CARD.lightened(0.03), 20)
	column = TabletKit.add_column(card, 12)
	column.custom_minimum_size = Vector2(WIDTH, 0.0)
	TabletKit.add_header(column, title, TabletKit.GOLD)


## True while a question is on the screen.
static func is_showing() -> bool:
	return is_instance_valid(_open) and not _open.is_queued_for_deletion()


static func close_open() -> void:
	if is_showing():
		_open.close()


## Yes / no with a text.
static func ask(host: Control, title: String, text: String, accept_text: String, on_accept: Callable) -> TabletPopup:
	var popup: TabletPopup = open_on(host, title)
	TabletKit.add_paragraph(popup.column, text, TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	var row: HBoxContainer = TabletKit.add_row(popup.column, 12)
	var accept: Button = TabletKit.add_button(row, accept_text, TabletKit.TEXT_SIZE)
	accept.pressed.connect(func() -> void:
		popup.close()
		on_accept.call())
	popup.add_cancel(row)
	popup.focus_first()
	return popup


func add_cancel(parent: Control) -> Button:
	var cancel: Button = TabletKit.add_button(parent, tr("STATION_CANCEL"), TabletKit.TEXT_SIZE)
	cancel.pressed.connect(close)
	return cancel


func focus_first() -> void:
	var control: Control = StationScreen.find_focusable(column)
	if control != null:
		control.grab_focus.call_deferred()


func close() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(_back) and _back.is_inside_tree() and _back.is_visible_in_tree():
		_back.grab_focus()
	closed.emit()
	queue_free()

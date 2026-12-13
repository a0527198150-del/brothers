class_name DispatchCallsPanel
extends PanelContainer
## The "calls" list of the radio log (J): the offered and running call and the last closed ones, each
## with its time, type, place and how it ended. DispatchHud puts it inside RadioHud's log panel when
## there is one; it only reads DispatchDirector.

const MAX_ROWS: int = 6
const PANEL_HEIGHT: float = 150.0
const ROW_FONT_SIZE: int = 17
const STATUS_COLORS: Dictionary = {
	&"active": Color(0.36, 0.72, 1.0),
	&"good": Color(0.45, 0.85, 0.5),
	&"bad": Color(0.95, 0.6, 0.35),
	&"neutral": Color(0.7, 0.74, 0.78),
}

var director: DispatchDirector = null
var title_label: Label = null
var rows_box: VBoxContainer = null


func _init() -> void:
	name = "DispatchCallsPanel"
	custom_minimum_size = Vector2(0.0, PANEL_HEIGHT)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(1.0, 1.0, 1.0, 0.04)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8.0)
	add_theme_stylebox_override(&"panel", style)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	add_child(column)
	title_label = Label.new()
	title_label.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_SMALL)
	title_label.modulate = Constants.UI_COLOR_ACCENT
	column.add_child(title_label)
	rows_box = VBoxContainer.new()
	rows_box.add_theme_constant_override(&"separation", 2)
	column.add_child(rows_box)


func _ready() -> void:
	title_label.text = tr("DISPATCH_CALLS_TITLE")
	title_label.add_theme_font_override(&"font", UIManager.get_font(&"ui_bold"))
	refresh()


## Shows the calls of [param dispatch_director] and follows its changes.
func bind_director(dispatch_director: DispatchDirector) -> void:
	director = dispatch_director
	if not director.calls_changed.is_connected(refresh):
		director.calls_changed.connect(refresh)
	refresh()


## Rebuilds the rows.
func refresh() -> void:
	if rows_box == null:
		return
	for child: Node in rows_box.get_children():
		child.queue_free()
	var calls: Array[DispatchCall] = get_rows()
	if calls.is_empty():
		_add_row(tr("DISPATCH_CALLS_EMPTY"), STATUS_COLORS[&"neutral"] as Color)
		return
	for dispatch_call: DispatchCall in calls:
		var status: Array = get_status(dispatch_call)
		_add_row(format_row(dispatch_call, tr(str(status[0]))), STATUS_COLORS[status[1]] as Color)


## The calls to list, newest first: the offered one, the running one, then the history.
func get_rows() -> Array[DispatchCall]:
	var calls: Array[DispatchCall] = []
	if director == null or not is_instance_valid(director):
		return calls
	if director.offered_call != null:
		calls.append(director.offered_call)
	if director.active_call != null:
		calls.append(director.active_call)
	for dispatch_call: DispatchCall in director.history:
		if calls.size() >= MAX_ROWS:
			break
		calls.append(dispatch_call)
	return calls


## [text key, colour id] of a call's state.
static func get_status(dispatch_call: DispatchCall) -> Array:
	match dispatch_call.state:
		DispatchCall.STATE_OFFERED:
			return ["DISPATCH_STATUS_OFFERED", &"active"]
		DispatchCall.STATE_EN_ROUTE, DispatchCall.STATE_ON_SCENE, DispatchCall.STATE_TRANSPORT:
			return ["DISPATCH_STATUS_ACTIVE", &"active"]
	match dispatch_call.outcome:
		DispatchCall.OUTCOME_DECLINED:
			return ["DISPATCH_STATUS_DECLINED", &"neutral"]
		DispatchCall.OUTCOME_EXPIRED:
			return ["DISPATCH_STATUS_EXPIRED", &"bad"]
		DispatchCall.OUTCOME_ESCAPED:
			return ["DISPATCH_STATUS_ESCAPED", &"bad"]
		DispatchCall.OUTCOME_CANCELLED:
			return ["DISPATCH_STATUS_CANCELLED", &"neutral"]
	if bool(dispatch_call.result.get("clean", false)):
		return ["DISPATCH_STATUS_CLEAN", &"good"]
	return ["DISPATCH_STATUS_RESOLVED", &"good"]


## One row: "12:05  Shoplifting – Street 6 corner of Liberty Ave – clean arrest".
func format_row(dispatch_call: DispatchCall, status_text: String) -> String:
	var time_text: String = "%02d:%02d" % [int(float(dispatch_call.minute) / 60.0) % 24, dispatch_call.minute % 60]
	var place: String = director.get_place_text(dispatch_call) if director != null else ""
	return tr("DISPATCH_CALLS_ROW").format({"time": time_text, "type": tr(dispatch_call.get_name_key()), "place": place, "status": status_text})


func _add_row(text: String, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", ROW_FONT_SIZE)
	label.modulate = color
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	rows_box.add_child(label)

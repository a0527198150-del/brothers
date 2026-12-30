class_name CallsBoard
extends VBoxContainer
## The open calls with what the commander can do about each: take it himself, give it to a unit (nearest first, with its
## time), or look at the place. Below them the last calls. Used by the officers tab (page "calls") and usable in any tab:
## [code]var board := CallsBoard.new(); board.setup(director, notice, show_point); parent.add_child(board)[/code]

signal changed

const HISTORY: int = 8
const UNITS_SHOWN: int = 4
const PRIORITY_COLORS: Array[Color] = [Color(0.93, 0.28, 0.22), Color(0.98, 0.6, 0.2), Color(0.95, 0.85, 0.35)]

var director: DispatchDirector = null
## Callable(text: String) for a short notice; Callable(at: Vector3) that shows a place on the map.
var notice: Callable = Callable()
var show_point: Callable = Callable()
## The call whose units are listed now (-1 = none).
var giving_id: int = -1


func setup(dispatch: DispatchDirector, on_notice: Callable, on_point: Callable) -> void:
	director = dispatch
	notice = on_notice
	show_point = on_point
	add_theme_constant_override(&"separation", 8)
	rebuild()


## Text that changes when the board has to be built again.
func get_stamp() -> String:
	if director == null:
		return "-"
	var parts: PackedStringArray = PackedStringArray([str(giving_id), str(director.history.size())])
	for row: DispatchCall in director.get_open_calls():
		parts.append("%d%s%s%d" % [row.id, row.state, row.unit_id, int(_time_left(row) / 15.0)])
	return "|".join(parts)


func rebuild() -> void:
	TabletKit.clear_children(self)
	if director == null or not bool(GameState.get_flag(director.settings.feature_flag, false)):
		TabletKit.add_paragraph(self, tr("OFF_CALLS_CLOSED"), TabletKit.TEXT_SIZE, TabletKit.SILVER)
		return
	var open: Array[DispatchCall] = director.get_open_calls()
	open.sort_custom(func(a: DispatchCall, b: DispatchCall) -> bool: return a.get_priority() < b.get_priority())
	TabletKit.add_text(self, tr("OFF_CALLS_OPEN").format({"n": TabletText.number_ltr(open.size()), "max": TabletText.number_ltr(director.settings.max_open_calls)}),
			TabletKit.TEXT_SIZE, TabletKit.SILVER, &"ui_bold")
	if open.is_empty():
		TabletKit.add_paragraph(self, tr("OFF_CALLS_NONE"), TabletKit.SMALL_SIZE)
	for row: DispatchCall in open:
		_add_open(row)
	TabletKit.add_text(self, tr("OFF_CALLS_LAST"), TabletKit.TEXT_SIZE, TabletKit.SILVER, &"ui_bold")
	var count: int = 0
	for row: DispatchCall in director.history:
		if count >= HISTORY:
			break
		count += 1
		_add_past(row)
	if count == 0:
		TabletKit.add_paragraph(self, tr("OFF_CALLS_NO_HISTORY"), TabletKit.SMALL_SIZE)


func _time_left(row: DispatchCall) -> float:
	return row.wait_left_s if row.state == DispatchCall.STATE_WAITING else row.time_left_s


func _add_open(row: DispatchCall) -> void:
	var card: PanelContainer = TabletKit.add_card(self)
	var column: VBoxContainer = TabletKit.add_column(card, 6)
	var head: HBoxContainer = TabletKit.add_row(column, 10)
	var dot: ColorRect = ColorRect.new()
	dot.color = PRIORITY_COLORS[clampi(row.get_priority() - 1, 0, 2)]
	dot.custom_minimum_size = Vector2(8.0, 30.0)
	head.add_child(dot)
	TabletKit.add_text(head, tr(row.get_name_key()), TabletKit.TITLE_SIZE, TabletKit.OFF_WHITE, &"title")
	TabletKit.add_text(head, director.get_place_text(row), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	TabletKit.add_spacer(head)
	TabletKit.add_text(head, _state_text(row), TabletKit.SMALL_SIZE, TabletKit.GOLD, &"ui_bold")
	var buttons: HFlowContainer = HFlowContainer.new()
	buttons.add_theme_constant_override(&"h_separation", 8)
	column.add_child(buttons)
	if row.state == DispatchCall.STATE_WAITING or row.state == DispatchCall.STATE_OFFERED:
		_button(buttons, "Take_%d" % row.id, tr("OFF_CALLS_TAKE"), director.active_call == null and not MissionManager.has_active_mission(), take.bind(row.id))
	if row.state in [DispatchCall.STATE_WAITING, DispatchCall.STATE_OFFERED, DispatchCall.STATE_EN_ROUTE]:
		_button(buttons, "Give_%d" % row.id, tr("OFF_CALLS_GIVE"), true, func() -> void:
			giving_id = row.id if giving_id != row.id else -1
			rebuild()
			changed.emit())
	_button(buttons, "Where_%d" % row.id, tr("OFF_SHOW_ON_MAP"), show_point.is_valid(), func() -> void: show_point.call(row.position))
	if giving_id == row.id:
		_add_units(column, row)


func _add_units(parent: Control, row: DispatchCall) -> void:
	var units: Array[PoliceUnit] = director.get_units_for(row)
	if units.is_empty():
		TabletKit.add_paragraph(parent, tr("OFF_CALLS_NO_UNITS"), TabletKit.SMALL_SIZE, TabletKit.WARN)
		return
	for i: int in mini(units.size(), UNITS_SHOWN):
		var unit: PoliceUnit = units[i]
		var eta: float = director.office.sim.get_eta(unit, row.position, row.get_priority() <= 2)
		var chance: float = director.get_unit_chance(unit, row.type)
		var text: String = "%s · %s · %s · %s" % [unit.get_call_sign(), OfficerText.crew_names(unit), OfficerWords.minutes(eta),
				tr("OFF_CALLS_CHANCE_%d" % (0 if chance < 0.5 else (1 if chance < 0.75 else 2)))]
		_button(parent, "Unit_%s_%d" % [unit.id, row.id], text, true, give.bind(row.id, unit.id))


func _button(parent: Control, node_name: String, text: String, on: bool, action: Callable) -> void:
	var button: Button = TabletKit.add_button(parent, text, TabletKit.SMALL_SIZE)
	button.name = node_name
	button.disabled = not on
	button.pressed.connect(action)


func _state_text(row: DispatchCall) -> String:
	match row.state:
		DispatchCall.STATE_OFFERED:
			return tr("OFF_CALLS_STATE_OFFERED")
		DispatchCall.STATE_WAITING:
			return tr("OFF_CALLS_STATE_WAITING").format({"time": TabletText.ltr("%d:%02d" % [int(row.wait_left_s / 60.0), int(row.wait_left_s) % 60])})
		DispatchCall.STATE_UNIT:
			var unit: PoliceUnit = OfficerForce.shared().get_unit(row.unit_id)
			return tr("OFF_CALLS_STATE_UNIT").format({"unit": unit.get_call_sign() if unit != null else ""})
	return tr("OFF_CALLS_STATE_YOURS")


func _add_past(row: DispatchCall) -> void:
	var line: HBoxContainer = TabletKit.add_row(self, 12)
	TabletKit.add_text(line, TabletText.ltr("%02d:%02d" % [int(float(row.minute) / 60.0) % 24, row.minute % 60]), TabletKit.SMALL_SIZE, TabletKit.DIM)
	TabletKit.add_text(line, tr(row.get_name_key()), TabletKit.SMALL_SIZE)
	TabletKit.add_text(line, director.get_place_text(row), TabletKit.TINY_SIZE, TabletKit.DIM)
	TabletKit.add_spacer(line)
	var good: bool = row.outcome == DispatchCall.OUTCOME_RESOLVED
	var unit: PoliceUnit = OfficerForce.shared().get_unit(row.unit_id) if row.unit_id != &"" else null
	if unit != null:
		TabletKit.add_text(line, unit.get_call_sign(), TabletKit.TINY_SIZE, TabletKit.SILVER)
	TabletKit.add_text(line, tr("OFF_CALLS_END_GOOD" if good else ("OFF_CALLS_END_CANCELLED" if row.outcome == DispatchCall.OUTCOME_CANCELLED else "OFF_CALLS_END_BAD")),
			TabletKit.SMALL_SIZE, TabletKit.GOOD if good else TabletKit.WARN, &"ui_bold")


# --- actions --------------------------------------------------------------------------------------------------------------------

func take(call_id: int) -> bool:
	var row: DispatchCall = director.find_call(call_id)
	var ok: bool = false
	if row != null:
		if row == director.offered_call:
			ok = RadioSystem.answer_request(true) if row.request_id >= 0 and int(RadioSystem.active_request.get("id", -1)) == row.request_id else director.accept_offered()
		else:
			ok = director.take_waiting(row)
	_tell("OFF_CALLS_TAKEN" if ok else "OFF_CALLS_CANT", {})
	rebuild()
	changed.emit()
	return ok


func give(call_id: int, unit_id: StringName) -> bool:
	var row: DispatchCall = director.find_call(call_id)
	var unit: PoliceUnit = OfficerForce.shared().get_unit(unit_id)
	var ok: bool = row != null and unit != null and director.assign_unit(row, unit)
	giving_id = -1
	_tell("OFF_CALLS_GIVEN" if ok else "OFF_CALLS_CANT", {"unit": unit.get_call_sign() if unit != null else ""})
	rebuild()
	changed.emit()
	return ok


func _tell(key: String, args: Dictionary) -> void:
	if notice.is_valid():
		notice.call(tr(key).format(args))

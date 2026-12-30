class_name TabCalls
extends TabletTab
## Calls tab: the call that waits for an answer, the one that runs now with its place, and the last calls with what
## came out of them.

const HISTORY: int = 20
const NAME_WIDTH: float = 230.0

var _stamp: String = ""


func refresh() -> void:
	TabletKit.clear_children(self)
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 8)
	var dispatch: DispatchDirector = get_dispatch()
	_stamp = _make_stamp()
	if dispatch == null or not GameState.get_flag(&"unlock_dispatch_calls", false):
		TabletKit.add_paragraph(column, tr("TABLET_CALLS_CLOSED"), TabletKit.TEXT_SIZE)
		return
	if dispatch.offered_call != null:
		TabletKit.add_header(column, tr("TABLET_CALLS_OFFER"), TabletKit.GOLD)
		_add_offer(column, dispatch)
	TabletKit.add_header(column, tr("TABLET_CALLS_NOW"))
	if dispatch.active_call == null:
		TabletKit.add_paragraph(column, tr("TABLET_CALLS_NONE"))
	else:
		_add_active(column, dispatch)
	TabletKit.add_header(column, tr("TABLET_CALLS_HISTORY"))
	if dispatch.history.is_empty():
		TabletKit.add_paragraph(column, tr("TABLET_CALLS_EMPTY"))
	for index: int in range(dispatch.history.size() - 1, maxi(dispatch.history.size() - HISTORY, 0) - 1, -1):
		_add_past(column, dispatch.history[index])


## The dispatcher of the world (null in a menu or a test without one).
func get_dispatch() -> DispatchDirector:
	var world: Node = context.probe.world if context.probe != null else null
	if not is_instance_valid(world) or not world.get(&"extension_nodes") is Array:
		return null
	for node: Variant in world.get(&"extension_nodes"):
		if node is DispatchDirector:
			return node
	return null


func live_update() -> void:
	if _make_stamp() != _stamp:
		refresh()


func _make_stamp() -> String:
	var dispatch: DispatchDirector = get_dispatch()
	if dispatch == null:
		return "-"
	return "%s|%s|%d" % [dispatch.offered_call.id if dispatch.offered_call != null else 0,
		"%d%s" % [dispatch.active_call.id, dispatch.active_call.state] if dispatch.active_call != null else "0", dispatch.history.size()]


func _add_title(parent: Control, dispatch: DispatchDirector, dispatch_call: DispatchCall) -> VBoxContainer:
	var row: HBoxContainer = TabletKit.add_row(parent, 14)
	var column: VBoxContainer = TabletKit.add_column(row, 2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TabletKit.add_text(column, tr(dispatch_call.get_name_key()), TabletKit.TITLE_SIZE, TabletKit.OFF_WHITE, &"title")
	TabletKit.add_text(column, dispatch.get_place_text(dispatch_call), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	TabletKit.add_text(column, tr(CrimeSystem.get_district_name_key(dispatch_call.district)), TabletKit.SMALL_SIZE, TabletKit.DIM)
	var buttons: VBoxContainer = TabletKit.add_column(row, 6)
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return buttons


func _add_offer(parent: Control, dispatch: DispatchDirector) -> void:
	var buttons: VBoxContainer = _add_title(TabletKit.add_card(parent), dispatch, dispatch.offered_call)
	var yes: Button = TabletKit.add_button(buttons, tr("TABLET_CALLS_ACCEPT"), TabletKit.TEXT_SIZE)
	yes.pressed.connect(func() -> void:
		dispatch.accept_offered()
		refresh())
	var no: Button = TabletKit.add_button(buttons, tr("TABLET_CALLS_DECLINE"))
	no.pressed.connect(func() -> void:
		dispatch.decline_offered()
		refresh())


func _add_active(parent: Control, dispatch: DispatchDirector) -> void:
	var active: DispatchCall = dispatch.active_call
	var card: PanelContainer = TabletKit.add_card(parent)
	var buttons: VBoxContainer = _add_title(card, dispatch, active)
	TabletKit.add_text(buttons, tr("TABLET_CALL_STATE_" + String(active.state).to_upper()), TabletKit.SMALL_SIZE, TabletKit.GOLD, &"ui_bold")
	var at: Vector3 = active.position
	var show: Button = TabletKit.add_button(buttons, tr("TABLET_MISSION_MARK_ON_MAP"))
	show.pressed.connect(func() -> void: map_point_requested.emit(at))


func _add_past(parent: Control, past: DispatchCall) -> void:
	var card: PanelContainer = TabletKit.add_card(parent, TabletKit.CARD.darkened(0.15), TabletKit.ROW_PADDING)
	var row: HBoxContainer = TabletKit.add_row(card, 14)
	var name: Label = TabletKit.add_text(row, tr(past.get_name_key()), TabletKit.TEXT_SIZE)
	name.custom_minimum_size = Vector2(NAME_WIDTH, 0.0)
	TabletKit.add_text(row, tr(CrimeSystem.get_district_name_key(past.district)), TabletKit.SMALL_SIZE, TabletKit.DIM)
	TabletKit.add_spacer(row)
	var good: bool = past.outcome == DispatchCall.OUTCOME_RESOLVED
	if good and past.arrested_count > 0 and past.is_clean():
		TabletKit.add_text(row, tr("TABLET_CALLS_CLEAN"), TabletKit.TINY_SIZE, TabletKit.GOLD, &"ui_bold")
	var xp: int = StationData.i(past.result.get("xp", 0))
	if xp > 0:
		TabletKit.add_text(row, tr("TABLET_MISSION_REWARD_XP").format({"xp": TabletText.number_ltr(xp)}), TabletKit.SMALL_SIZE, TabletKit.TRUST_BLUE)
	var money: int = StationData.i(past.result.get("money", 0))
	if money > 0:
		TabletKit.add_value(row, TabletText.money(money), TabletKit.SMALL_SIZE, TabletKit.GOOD)
	TabletKit.add_text(row, tr("TABLET_CALL_END_" + String(past.outcome).to_upper()), TabletKit.SMALL_SIZE, TabletKit.GOOD if good else TabletKit.WARN if past.outcome == DispatchCall.OUTCOME_ESCAPED else TabletKit.DIM, &"ui_bold")

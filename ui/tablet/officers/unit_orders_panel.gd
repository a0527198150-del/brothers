class_name UnitOrdersPanel
extends PanelContainer
## Orders on the map tab (partD "from the tablet": choose a unit, choose what, tap the map): the list of the partners and
## the units with what they do now, the orders that fit the chosen one (the radio wheel's own list, by rank and kind),
## and the tap that gives the place. The order goes out over the radio like one from the wheel, so the unit answers,
## is busy or asks again in the same way. Added to the map tab by attach().

signal order_sent(unit_id: StringName, command_id: StringName, at: Vector3)

const WIDTH: float = 236.0
const LIST_HEIGHT: float = 104.0
const ROW_PAD: float = 4.0
const PARTNER_IDS: Array[StringName] = [&"rafi", &"meir"]
## Orders that make sense on a map (no person to aim at).
const MAP_ORDERS: Array[StringName] = [&"move_to", &"guard", &"roadblock", &"spikes", &"search_building", &"install_camera", &"repair_camera",
		&"take_call", &"follow_me", &"hold", &"return_patrol", &"return_station"]
const LINE_COLOR: Color = Color(1.0, 0.82, 0.35, 0.9)

var tab: TabletTab = null
var view: CityMapView = null
var selected: StringName = &""
## The order that waits for a tap on the map (&"" = none).
var pending: StringName = &""

var _list: VBoxContainer = null
var _orders: GridContainer = null
var _hint: Label = null
var _stamp: String = ""


## Puts [param map_view] and a new panel side by side into [param map_tab].
static func attach(map_tab: TabletTab, map_view: CityMapView) -> UnitOrdersPanel:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "MapRow"
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override(&"separation", 10)
	map_tab.add_child(row)
	map_tab.move_child(row, map_view.get_index())
	map_view.reparent(row)
	var panel: UnitOrdersPanel = UnitOrdersPanel.new()
	panel.name = "UnitOrders"
	panel.tab = map_tab
	panel.view = map_view
	row.add_child(panel)
	map_view.point_clicked.connect(panel.on_point)
	map_view.draw.connect(panel._draw_on_map)
	return panel


func _ready() -> void:
	custom_minimum_size = Vector2(WIDTH, 0.0)
	add_theme_stylebox_override(&"panel", TabletKit.box(TabletKit.CARD.darkened(0.2), 8, 10))
	var column: VBoxContainer = TabletKit.add_column(self, 8)
	TabletKit.add_text(column, tr("OFF_MAP_UNITS"), TabletKit.TEXT_SIZE, TabletKit.SILVER, &"ui_bold")
	var holder: VBoxContainer = VBoxContainer.new()
	holder.custom_minimum_size = Vector2(0.0, LIST_HEIGHT)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(holder)
	_list = TabletKit.add_scroll_column(holder, 5)
	_hint = TabletKit.add_paragraph(column, "", TabletKit.TINY_SIZE, TabletKit.GOLD)
	_orders = GridContainer.new()
	_orders.columns = 2
	_orders.add_theme_constant_override(&"h_separation", 5)
	_orders.add_theme_constant_override(&"v_separation", 5)
	column.add_child(_orders)
	rebuild()


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _make_stamp() != _stamp:
		rebuild()


## Units and partners the player can order now, the nearest first.
func get_recipients() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in PARTNER_IDS:
		if RadioSystem.unit_positions.has(id):
			out.append(id)
	var units: Array[PoliceUnit] = OfficerForce.shared().units.duplicate()
	units = units.filter(func(u: PoliceUnit) -> bool: return RadioSystem.unit_info.has(u.id))
	var here: Vector3 = tab.context.probe.get_player_position() if tab != null and tab.context.probe != null and tab.context.probe.has_world() else Vector3.ZERO
	units.sort_custom(func(a: PoliceUnit, b: PoliceUnit) -> bool:
		return a.position.distance_squared_to(here) < b.position.distance_squared_to(here))
	for unit: PoliceUnit in units:
		out.append(unit.id)
	return out


## Orders for [param unit_id] on the map (the wheel's list for him).
func get_orders(unit_id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for command: Dictionary in RadioSystem.get_commands_for(unit_id):
		if MAP_ORDERS.has(StringName(str(command["id"]))):
			out.append(command)
	return out


func select(unit_id: StringName, center: bool = false) -> void:
	selected = unit_id
	pending = &""
	view.pick_mode = false
	if center and RadioSystem.unit_positions.has(unit_id):
		view.center_on(RadioSystem.unit_positions[unit_id] as Vector3)
	rebuild()


## An order button: with a place it waits for the tap, else it goes out at once.
func choose(command_id: StringName) -> bool:
	var command: Dictionary = RadioSystem.commands.get(command_id, {}) as Dictionary
	if selected == &"" or command.is_empty():
		return false
	if bool(command.get("needs_mark", false)):
		pending = command_id
		view.pick_mode = true
		view.grab_focus()
		_update_hint()
		return true
	return _send(command_id, Vector3.INF)


func on_point(at: Vector3) -> void:
	if pending == &"":
		# A tap on a unit chooses it.
		for id: StringName in get_recipients():
			var where: Vector3 = RadioSystem.unit_positions.get(id, Vector3.INF) as Vector3
			if where != Vector3.INF and view.projection.world_to_map(Vector2(where.x, where.z)).distance_to(
					view.projection.world_to_map(Vector2(at.x, at.z))) < CityMapView.PICK_RADIUS_PX:
				select(id)
				return
		return
	_send(pending, at)


func _send(command_id: StringName, at: Vector3) -> bool:
	pending = &""
	view.pick_mode = false
	if at != Vector3.INF:
		var kinds: Array = (RadioSystem.commands[command_id] as Dictionary).get("mark_kinds", []) as Array
		RadioSystem.place_mark(at, &"", StringName(str(kinds[0])) if not kinds.is_empty() else &"ground")
	var sent: bool = RadioSystem.send_command(selected, command_id)
	if tab != null:
		tab.notice_requested.emit(tr("OFF_MAP_SENT" if sent else "OFF_MAP_NOT_SENT").format({"unit": RadioSystem.get_call_sign(selected),
				"what": tr("RADIO_CMD_" + String(command_id).to_upper())}))
	if sent:
		order_sent.emit(selected, command_id, at)
	rebuild()
	return sent


# --- view -----------------------------------------------------------------------------------------------------------------------

func _make_stamp() -> String:
	var parts: PackedStringArray = PackedStringArray([String(selected), String(pending), str(RankSystem.rank), str(GameState.get_flag(&"dispatch_call_to_give", false))])
	for id: StringName in get_recipients():
		parts.append(String(id) + _state_text(id))
	return "|".join(parts)


## Less air above and below: everything has to stand beside the map.
func _make_low(button: Button) -> void:
	for style: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var box: StyleBox = button.get_theme_stylebox(style)
		box.content_margin_top = ROW_PAD
		box.content_margin_bottom = ROW_PAD


## Call sign; the partners with their name before it.
func _name_of(id: StringName) -> String:
	if PARTNER_IDS.has(id):
		return "%s · %s" % [tr("RADIO_NAME_" + String(id).to_upper()), RadioSystem.get_call_sign(id)]
	return RadioSystem.get_call_sign(id)


func _state_text(id: StringName) -> String:
	var unit: PoliceUnit = OfficerForce.shared().get_unit(id)
	if unit != null:
		return OfficerText.unit_state(unit)
	var office: OfficerWorld = OfficerWorld.find(get_tree())
	var partner: Partner = office.get_partner(id) if office != null else null
	if partner == null:
		return ""
	if partner.order == Partner.ORDER_FOLLOW:
		return tr("OFF_MAP_WITH_YOU")
	return tr("RADIO_CMD_" + String(partner.order).to_upper())


func rebuild() -> void:
	if _list == null:
		return
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var focus_name: String = String(focused.name) if focused != null and is_ancestor_of(focused) else ""
	_stamp = _make_stamp()
	TabletKit.clear_children(_list)
	TabletKit.clear_children(_orders)
	var ids: Array[StringName] = get_recipients()
	if not ids.has(selected):
		selected = ids[0] if not ids.is_empty() else &""
	if ids.is_empty():
		TabletKit.add_paragraph(_list, tr("OFF_MAP_NO_UNITS"), TabletKit.SMALL_SIZE, TabletKit.DIM)
	for id: StringName in ids:
		var button: Button = TabletKit.add_button(_list, "%s – %s" % [_name_of(id), _state_text(id)], TabletKit.TINY_SIZE)
		button.name = "Unit_" + String(id)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.custom_minimum_size = Vector2(WIDTH - 34.0, 0.0)
		_make_low(button)
		button.toggle_mode = true
		button.button_pressed = id == selected
		button.pressed.connect(select.bind(id, true))
	if selected != &"":
		for command: Dictionary in get_orders(selected):
			var command_id: StringName = StringName(str(command["id"]))
			var order: Button = TabletKit.add_button(_orders, tr(str(command["label_key"])), TabletKit.TINY_SIZE)
			order.name = "Order_" + String(command_id)
			order.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			order.clip_text = true
			_make_low(order)
			order.toggle_mode = true
			order.button_pressed = command_id == pending
			order.pressed.connect(choose.bind(command_id))
	_update_hint()
	if not focus_name.is_empty():
		var again: Control = find_child(focus_name, true, false) as Control
		if again != null:
			again.grab_focus.call_deferred()


func _update_hint() -> void:
	if _hint == null:
		return
	if pending != &"":
		_hint.text = tr("OFF_MAP_TAP").format({"what": tr("RADIO_CMD_" + String(pending).to_upper())})
	else:
		_hint.text = tr("OFF_MAP_CHOOSE") if selected != &"" else ""


## On the map: a ring round the chosen unit and a line to where it is going.
func _draw_on_map() -> void:
	if selected == &"" or not RadioSystem.unit_positions.has(selected):
		return
	var at: Vector3 = RadioSystem.unit_positions[selected] as Vector3
	var from: Vector2 = view.projection.world_to_map(Vector2(at.x, at.z))
	view.draw_arc(from, 15.0, 0.0, TAU, 28, LINE_COLOR, 2.5)
	var unit: PoliceUnit = OfficerForce.shared().get_unit(selected)
	if unit == null or unit.route == null:
		return
	var last: Vector2 = from
	var left: float = unit.route.length - unit.route_offset
	var step: float = maxf(left / 24.0, 8.0)
	var offset: float = unit.route_offset
	while offset < unit.route.length:
		offset = minf(offset + step, unit.route.length)
		var p: Vector3 = unit.route.sample(offset)
		var next: Vector2 = view.projection.world_to_map(Vector2(p.x, p.z))
		view.draw_line(last, next, LINE_COLOR, 2.0)
		last = next
	view.draw_circle(last, 4.0, LINE_COLOR)

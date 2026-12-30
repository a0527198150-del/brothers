class_name ScreenCounter
extends StationScreen
## A counter that sells: the armory (equipment, ammunition, weapon upgrades) or the vehicle dealer's desk. Both
## show the same rows as the tablet, with the armory / yard state on the side.

const KIND_ARMORY: StringName = &"armory"
const KIND_DEALER: StringName = &"dealer"
const SIDE_WIDTH: float = 300.0

var kind: StringName = KIND_ARMORY
var list: ShopList = null
var _side: VBoxContainer = null
var _section: int = 0
var _sections: Array[Button] = []


func get_screen_id() -> StringName:
	return StringName("station_" + kind)


func get_title_key() -> String:
	return "COUNTER_ARMORY" if kind == KIND_ARMORY else "COUNTER_DEALER"


func get_subtitle_key() -> String:
	return "COUNTER_ARMORY_SUB" if kind == KIND_ARMORY else "COUNTER_DEALER_SUB"


func _get_sections() -> Array[Dictionary]:
	if kind == KIND_DEALER:
		return [{"key": "COUNTER_POLICE_CARS", "categories": [&"vehicle"]}, {"key": "COUNTER_PRIVATE_CARS", "categories": [&"private_car"]}]
	return [{"key": "COUNTER_GEAR", "categories": [&"equipment"]}, {"key": "COUNTER_AMMO", "categories": [&"ammo"]}, {"key": "COUNTER_WEAPON_UPGRADES", "categories": [&"weapon_upgrade"]}]


func _build_body() -> void:
	_sections.clear()
	var tabs: HBoxContainer = TabletKit.add_row(body, 8)
	var group: ButtonGroup = ButtonGroup.new()
	var sections: Array[Dictionary] = _get_sections()
	_section = mini(_section, sections.size() - 1)
	for index: int in sections.size():
		var button: Button = TabletKit.add_button(tabs, tr(str(sections[index]["key"])))
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == _section
		button.pressed.connect(_show_section.bind(index))
		_sections.append(button)
	var row: HBoxContainer = TabletKit.add_row(body, 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = TabletKit.add_scroll_column(row, 6)
	list = ShopList.new()
	list.buy_requested.connect(func(item_id: StringName) -> void: ask_purchase(item_id))
	column.add_child(list)
	var side_card: PanelContainer = TabletKit.add_card(row)
	side_card.custom_minimum_size = Vector2(SIDE_WIDTH, 0.0)
	_side = TabletKit.add_column(side_card, 8)


func refresh() -> void:
	list.fill(_get_sections()[_section]["categories"] as Array)
	TabletKit.clear_children(_side)
	if kind == KIND_DEALER:
		_fill_yard()
	else:
		_fill_armory()


func _show_section(index: int) -> void:
	_section = index
	refresh()


func _fill_armory() -> void:
	TabletKit.add_text(_side, tr("COUNTER_WITH_YOU"), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
	var any: bool = false
	for category: StringName in [&"equipment", &"ammo", &"weapon_upgrade"]:
		for item: ShopItemData in EconomySystem.get_items_in_category(category):
			var count: int = EconomySystem.get_owned_count(item.item_id)
			if count <= 0:
				continue
			any = true
			var row: HBoxContainer = TabletKit.add_row(_side, 6)
			TabletKit.add_text(row, tr(item.name_key), TabletKit.SMALL_SIZE)
			TabletKit.add_spacer(row)
			if count > 1:
				TabletKit.add_value(row, "×%d" % count, TabletKit.SMALL_SIZE, TabletKit.SILVER)
	if not any:
		TabletKit.add_paragraph(_side, tr("COUNTER_NOTHING_YET"))
	if not StationOps.rooms.is_built(&"armory"):
		TabletKit.add_paragraph(_side, tr("COUNTER_NO_ARMORY"), TabletKit.SMALL_SIZE, TabletKit.WARN)
		var armory: Button = TabletKit.add_button(_side, "%s  %s" % [tr("SHOP_ARMORY"), TabletText.money_ltr(EconomySystem.get_price(&"armory"))])
		armory.pressed.connect(func() -> void: ask_purchase(&"armory"))


func _fill_yard() -> void:
	TabletKit.add_text(_side, tr("COUNTER_YARD"), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
	var row: HBoxContainer = TabletKit.add_row(_side, 6)
	TabletKit.add_text(row, tr("COUNTER_PARKING"), TabletKit.SMALL_SIZE, TabletKit.DIM)
	TabletKit.add_spacer(row)
	TabletKit.add_value(row, "%d / %d" % [StationOps.fleet.count_parked(), StationOps.rooms.get_parking_capacity()], TabletKit.SMALL_SIZE)
	for vehicle: Dictionary in StationOps.fleet.vehicles:
		var line: HBoxContainer = TabletKit.add_row(_side, 6)
		TabletKit.add_text(line, StationFleet.get_type_name(StringName(str(vehicle["type"]))), TabletKit.SMALL_SIZE)
		TabletKit.add_spacer(line)
		if not StationData.dict(vehicle["job"]).is_empty():
			TabletKit.add_text(line, tr("FLEET_ON_THE_WAY" if str((vehicle["job"] as Dictionary)["kind"]) == "delivery" else "FLEET_IN_WORKSHOP"), TabletKit.TINY_SIZE, TabletKit.GOLD)
		elif StationData.i(vehicle["side"]) > 0:
			TabletKit.add_value(line, str(StationData.i(vehicle["side"])), TabletKit.SMALL_SIZE, TabletKit.SILVER)

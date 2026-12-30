class_name ShopList
extends VBoxContainer
## The rows of a shop: name, what it does, price, and either a button or the reason it cannot be bought. Used by
## the counters in the station and by the tablet's shop tab, so they always say the same.

signal buy_requested(item_id: StringName)
## The row of an owned piece of clothing: put on / take off.
signal wear_requested(item_id: StringName)

const PRICE_WIDTH: float = 100.0
const STATUS_WIDTH: float = 220.0
const NOTE_PREFIXES: Array[String] = ["ROOM_NOTE_", "GARAGE_NOTE_", "PERSONAL_NOTE_", "GEAR_NOTE_", "FLEET_NOTE_"]

var with_notes: bool = true


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 6)


## Shows the items of [param categories]: what can be bought first, what is already here at the end.
func fill(categories: Array) -> void:
	TabletKit.clear_children(self)
	var later: Array[Dictionary] = []
	for category: Variant in categories:
		for item: ShopItemData in EconomySystem.get_items_in_category(StringName(str(category))):
			if String(item.item_id).begins_with("hq_") and not StationOps.rooms.headquarters_open:
				continue
			var state: Dictionary = TabletModel.shop_item_state(item)
			if TabletModel.is_shop_row_done(state):
				later.append(state)
			else:
				_add_row(state)
	for state: Dictionary in later:
		_add_row(state)


## What an item gives, in one line ("" = no text).
static func get_note(item_id: StringName) -> String:
	for prefix: String in NOTE_PREFIXES:
		var key: String = prefix + String(item_id).to_upper()
		var text: String = StationData.text(key)
		if text != key:
			return text
	return ""


func _add_row(state: Dictionary) -> void:
	var item_id: StringName = state["item_id"]
	var locked: bool = bool(state["rank_locked"])
	var card: PanelContainer = TabletKit.add_card(self, TabletKit.CARD_LOCKED if locked else TabletKit.CARD, TabletKit.ROW_PADDING)
	var row: HBoxContainer = TabletKit.add_row(card, 12)
	var names: VBoxContainer = TabletKit.add_column(row, 1)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TabletKit.add_text(names, tr(str(state["name_key"])), TabletKit.TEXT_SIZE, TabletKit.DIM if locked else TabletKit.OFF_WHITE, &"ui_bold")
	var note: String = get_note(item_id) if with_notes else ""
	if note != "":
		TabletKit.add_paragraph(names, note, TabletKit.TINY_SIZE, TabletKit.DIM)
	var price: Label = TabletKit.add_value(row, TabletText.money(int(state["price"])) if int(state["price"]) > 0 else "", TabletKit.TEXT_SIZE, TabletKit.GOLD)
	price.custom_minimum_size = Vector2(PRICE_WIDTH, 0.0)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var status: VBoxContainer = TabletKit.add_column(row, 2)
	status.custom_minimum_size = Vector2(STATUS_WIDTH, 0.0)
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fill_status(status, state)


func _fill_status(status: VBoxContainer, state: Dictionary) -> void:
	var item_id: StringName = state["item_id"]
	var reason: StringName = state["reason"]
	var owned: int = int(state["owned"])
	if StationOps.rooms.is_building(item_id):
		TabletKit.add_text(status, tr("SHOP_BUILDING").format({"hours": TabletText.number_ltr(ceili(StationOps.rooms.get_hours_left(item_id)))}), TabletKit.SMALL_SIZE, TabletKit.GOLD)
		return
	if StationOps.wardrobe.get_slot(item_id) != PlayerWardrobe.NONE and StationOps.wardrobe.has_item(item_id):
		var worn: bool = StationOps.wardrobe.is_worn(item_id)
		var wear: Button = TabletKit.add_button(status, tr("SHOP_TAKE_OFF" if worn else "SHOP_WEAR"))
		wear.disabled = worn and StationOps.wardrobe.get_slot(item_id) == PlayerWardrobe.SLOT_UNIFORM
		if wear.disabled:
			wear.text = tr("SHOP_WORN")
		wear.pressed.connect(func() -> void: wear_requested.emit(item_id))
		return
	if owned > 0 and (not bool(state["repeatable"]) or reason == &"already_owned"):
		TabletKit.add_text(status, tr("TABLET_SHOP_OWNED"), TabletKit.SMALL_SIZE, TabletKit.GOOD)
		return
	if owned > 0:
		TabletKit.add_text(status, tr("TABLET_SHOP_OWNED_COUNT").format({"count": TabletText.number_ltr(owned)}), TabletKit.TINY_SIZE, TabletKit.GOOD)
	if reason == &"":
		var button: Button = TabletKit.add_button(status, tr("TABLET_SHOP_TAKE" if int(state["price"]) == 0 else "TABLET_SHOP_BUY"))
		button.set_meta(&"item_id", item_id)
		button.pressed.connect(func() -> void: buy_requested.emit(item_id))
	else:
		TabletKit.add_paragraph(status, TabletModel.shop_lock_text(state), TabletKit.TINY_SIZE, TabletKit.WARN if reason in [&"not_enough_money", &"station_frozen", &"no_parking"] else TabletKit.DIM)


## The buy button of [param item_id] (null = none), for focus and tests.
func find_button(item_id: StringName) -> Button:
	for node: Node in find_children("*", "Button", true, false):
		if node.has_meta(&"item_id") and node.get_meta(&"item_id") == item_id:
			return node as Button
	return null

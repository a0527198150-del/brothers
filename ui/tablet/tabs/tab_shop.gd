class_name TabShop
extends TabletTab
## Fund and shop tab: both wallets, the debt rule, daily wages, the shop by section (equipment and
## weapons, vehicles, station rooms, personal) from EconomySystem items with rank locks and prices, and
## donations from the personal money to the station (never the other way).

const PRICE_WIDTH: float = 110.0
const STATUS_WIDTH: float = 210.0

var _section: StringName = &"equipment"
var _list: VBoxContainer = null
var _section_buttons: Dictionary = {}


func refresh() -> void:
	TabletKit.clear_children(self)
	_section_buttons.clear()
	_add_wallets()
	if TabletModel.is_station_in_debt():
		var debt: PanelContainer = TabletKit.add_card(self, TabletKit.SIREN_RED.darkened(0.55))
		TabletKit.add_paragraph(debt, tr("TABLET_SHOP_DEBT").format({
			"limit": TabletText.money_ltr(EconomySystem.config.station_debt_limit)}), TabletKit.SMALL_SIZE,
			TabletKit.OFF_WHITE)
	var sections: HBoxContainer = TabletKit.add_row(self, 8)
	for section: Dictionary in TabletModel.SHOP_SECTIONS:
		var section_id: StringName = section["id"] as StringName
		var button: Button = TabletKit.add_button(sections, tr(str(section["key"])))
		button.toggle_mode = true
		button.button_pressed = section_id == _section
		button.pressed.connect(_on_section.bind(section_id))
		_section_buttons[section_id] = button
	_list = TabletKit.add_scroll_column(self, 6)
	_fill_list()


func _add_wallets() -> void:
	var row: HBoxContainer = TabletKit.add_row(self, 12)
	for wallet: StringName in [EconomySystem.WALLET_STATION, EconomySystem.WALLET_PERSONAL]:
		var card: PanelContainer = TabletKit.add_card(row)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var inner: HBoxContainer = TabletKit.add_row(card, 12)
		TabletKit.add_text(inner, tr(EconomySystem.get_wallet_name_key(wallet)), TabletKit.TEXT_SIZE, TabletKit.SILVER)
		TabletKit.add_spacer(inner)
		var amount: int = EconomySystem.get_funds(wallet)
		TabletKit.add_value(inner, TabletText.money(amount), TabletKit.TITLE_SIZE,
			TabletKit.SIREN_RED.lightened(0.2) if amount < 0 else TabletKit.OFF_WHITE)
	var wages: int = TabletModel.daily_wages(context.roster.count_paid() if context.roster != null else 0)
	var note_row: HBoxContainer = TabletKit.add_row(self, 12)
	TabletKit.add_text(note_row, tr("TABLET_SHOP_WAGES").format({"money": TabletText.money_ltr(wages)}),
		TabletKit.SMALL_SIZE, TabletKit.DIM)


func _fill_list() -> void:
	TabletKit.clear_children(_list)
	if _section == &"personal":
		_add_donation_card()
	for state: Dictionary in TabletModel.shop_rows(_section):
		_add_item_row(state)


func _add_item_row(state: Dictionary) -> void:
	var card: PanelContainer = TabletKit.add_card(_list, TabletKit.CARD_LOCKED if bool(state["rank_locked"]) else TabletKit.CARD,
		TabletKit.ROW_PADDING)
	var row: HBoxContainer = TabletKit.add_row(card, 12)
	var name_column: VBoxContainer = TabletKit.add_column(row, 2)
	name_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_color: Color = TabletKit.DIM if bool(state["rank_locked"]) else TabletKit.OFF_WHITE
	TabletKit.add_text(name_column, tr(str(state["name_key"])), TabletKit.TEXT_SIZE, name_color)
	var wallet_key: String = "TABLET_SHOP_FROM_STATION" if state["wallet"] == EconomySystem.WALLET_STATION else "TABLET_SHOP_FROM_PERSONAL"
	var lock_text: String = TabletModel.shop_lock_text(state)
	var owned: int = int(state["owned"])
	if bool(state["given"]) and int(state["price"]) == 0:
		TabletKit.add_text(name_column, tr("TABLET_SHOP_GIVEN"), TabletKit.TINY_SIZE, TabletKit.DIM)
	else:
		TabletKit.add_text(name_column, tr(wallet_key), TabletKit.TINY_SIZE, TabletKit.DIM)
	var price: Label = TabletKit.add_value(row, TabletText.money(int(state["price"])) if int(state["price"]) > 0 else "",
		TabletKit.TEXT_SIZE, TabletKit.GOLD)
	price.custom_minimum_size = Vector2(PRICE_WIDTH, 0.0)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var status: VBoxContainer = TabletKit.add_column(row, 2)
	status.custom_minimum_size = Vector2(STATUS_WIDTH, 0.0)
	var reason: StringName = state["reason"] as StringName
	if owned > 0 and (not bool(state["repeatable"]) or reason == &"already_owned"):
		TabletKit.add_text(status, tr("TABLET_SHOP_OWNED"), TabletKit.SMALL_SIZE, TabletKit.GOOD)
		return
	if owned > 0:
		TabletKit.add_text(status, tr("TABLET_SHOP_OWNED_COUNT").format({"count": TabletText.number_ltr(owned)}),
			TabletKit.TINY_SIZE, TabletKit.GOOD)
	if reason == &"":
		var label_key: String = "TABLET_SHOP_TAKE" if int(state["price"]) == 0 else "TABLET_SHOP_BUY"
		var button: Button = TabletKit.add_button(status, tr(label_key))
		button.pressed.connect(_on_buy.bind(state["item_id"] as StringName, str(state["name_key"])))
	else:
		TabletKit.add_paragraph(status, lock_text, TabletKit.TINY_SIZE,
			TabletKit.WARN if reason == &"not_enough_money" or reason == &"station_frozen" else TabletKit.DIM)


func _add_donation_card() -> void:
	var card: PanelContainer = TabletKit.add_card(_list)
	var column: VBoxContainer = TabletKit.add_column(card, 6)
	TabletKit.add_text(column, tr("TABLET_SHOP_DONATE_TITLE"), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
	TabletKit.add_paragraph(column, tr("TABLET_SHOP_DONATE_NOTE"))
	var row: HBoxContainer = TabletKit.add_row(column, 8)
	for amount: int in TabletModel.DONATION_STEPS:
		var button: Button = TabletKit.add_button(row, tr("TABLET_SHOP_DONATE_BUTTON").format({
			"money": TabletText.money_ltr(amount)}))
		button.disabled = amount > EconomySystem.personal_funds
		button.pressed.connect(_on_donate.bind(amount))


func _on_section(section_id: StringName) -> void:
	_section = section_id
	for id: StringName in _section_buttons:
		(_section_buttons[id] as Button).set_pressed_no_signal(id == section_id)
	_fill_list()


func _on_buy(item_id: StringName, name_key: String) -> void:
	if EconomySystem.purchase(item_id):
		notice_requested.emit(tr("TABLET_SHOP_BOUGHT").format({"name": tr(name_key)}))
	else:
		var reason: StringName = EconomySystem.get_purchase_block_reason(item_id)
		notice_requested.emit(tr("TABLET_SHOP_FAILED").format({"reason": tr(EconomySystem.get_purchase_fail_key(reason))}))
	refresh()


func _on_donate(amount: int) -> void:
	if EconomySystem.donate_to_station(amount):
		notice_requested.emit(tr("TABLET_SHOP_DONATED").format({"money": TabletText.money_ltr(amount)}))
	refresh()

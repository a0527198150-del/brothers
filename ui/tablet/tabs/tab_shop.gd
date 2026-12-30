class_name TabShop
extends TabletTab
## Shop tab: everything the station and the player can buy, by section, with rank locks and reasons, a question before
## the money moves and a receipt after it. The same rows as on the counters in the station (ShopList).

const SECTIONS: Array[Dictionary] = [
	{"id": &"equipment", "key": "TABLET_SHOP_SECTION_EQUIPMENT", "categories": [&"equipment", &"ammo", &"weapon_upgrade"]},
	{"id": &"vehicles", "key": "TABLET_SHOP_SECTION_VEHICLES", "categories": [&"vehicle"]},
	{"id": &"rooms", "key": "TABLET_SHOP_SECTION_ROOMS", "categories": [&"room"]},
	{"id": &"personal", "key": "TABLET_SHOP_SECTION_PERSONAL", "categories": [&"uniform", &"accessory", &"housing", &"private_car"]},
	{"id": &"team", "key": "TABLET_SHOP_SECTION_TEAM", "categories": [&"treat"]},
]

var _section: StringName = &"equipment"
var _list: ShopList = null


func refresh() -> void:
	TabletKit.clear_children(self)
	var wallets: HBoxContainer = TabletKit.add_row(self, 12)
	for wallet: StringName in [EconomySystem.WALLET_STATION, EconomySystem.WALLET_PERSONAL]:
		_add_wallet(wallets, wallet)
	if TabletModel.is_station_in_debt():
		var debt: PanelContainer = TabletKit.add_card(self, TabletKit.SIREN_RED.darkened(0.55), 8)
		TabletKit.add_paragraph(debt, tr("TABLET_SHOP_DEBT").format({"limit": TabletText.money_ltr(EconomySystem.config.station_debt_limit)}), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)
	var sections: HBoxContainer = TabletKit.add_row(self, 8)
	for section: Dictionary in SECTIONS:
		var section_id: StringName = section["id"]
		var button: Button = TabletKit.add_button(sections, tr(str(section["key"])))
		button.toggle_mode = true
		button.button_pressed = section_id == _section
		button.set_meta(&"section", section_id)
		button.pressed.connect(show_section.bind(section_id))
	var holder: VBoxContainer = TabletKit.add_scroll_column(self, 6)
	_list = ShopList.new()
	holder.add_child(_list)
	for section: Dictionary in SECTIONS:
		if section["id"] == _section:
			_list.fill(section["categories"])
	_list.buy_requested.connect(func(item_id: StringName) -> void: ask_to_buy(self, item_id))
	_list.wear_requested.connect(func(item_id: StringName) -> void:
		StationOps.wardrobe.wear(item_id)
		refresh())


func show_section(section_id: StringName) -> void:
	_section = section_id
	refresh()
	focus_by_meta(&"section", section_id)


func _add_wallet(parent: Control, wallet: StringName) -> void:
	var card: PanelContainer = TabletKit.add_card(parent, TabletKit.CARD, 10)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inner: HBoxContainer = TabletKit.add_row(card, 12)
	TabletKit.add_text(inner, tr(EconomySystem.get_wallet_name_key(wallet)), TabletKit.TEXT_SIZE, TabletKit.SILVER)
	TabletKit.add_spacer(inner)
	var amount: int = EconomySystem.get_funds(wallet)
	TabletKit.add_value(inner, TabletText.money(amount), TabletKit.TITLE_SIZE, TabletKit.SIREN_RED.lightened(0.2) if amount < 0 else TabletKit.OFF_WHITE)


## Asks, buys, and shows the receipt. Used by every tab with a shop list.
static func ask_to_buy(tab: TabletTab, item_id: StringName) -> void:
	var item: ShopItemData = EconomySystem.get_item(item_id)
	if item == null:
		return
	var name: String = StationData.text(item.name_key)
	if item.price <= 0:
		_buy(tab, item_id, name)
		return
	TabletPopup.ask(tab, name, StationData.text("TABLET_SHOP_ASK").format({"money": TabletText.money_ltr(item.price), "wallet": StationData.text(EconomySystem.get_wallet_name_key(item.wallet))}),
		StationData.text("TABLET_SHOP_BUY"), func() -> void: _buy(tab, item_id, name))


static func _buy(tab: TabletTab, item_id: StringName, name: String) -> void:
	var reason: StringName = StationOps.buy(item_id)
	if reason == &"":
		StationSounds.play(tab, StationSounds.CASH)
		tab.notice_requested.emit(StationData.text("TABLET_SHOP_BOUGHT").format({"name": name}))
	else:
		tab.notice_requested.emit(StationData.text("TABLET_SHOP_FAILED").format({"reason": StationData.text(EconomySystem.get_purchase_fail_key(reason))}))
	tab.refresh()

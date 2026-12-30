class_name ScreenOffice
extends StationScreen
## The commander's office desk: the rooms of the station (what each gives, building time, price), the books (week,
## 28 days, forecast, receipts), the mood with what moved it, and the academy's folder of candidates. The same data as the tablet's station tab.

const PAGE_ROOMS: int = 0
const PAGE_BOOKS: int = 1
const PAGE_MOOD: int = 2
const PAGE_KEYS: Array[String] = ["OFFICE_ROOMS", "OFFICE_BOOKS", "OFFICE_MOOD"]

var page: int = PAGE_ROOMS
var _holder: VBoxContainer = null


func get_screen_id() -> StringName:
	return &"station_office"


func get_title_key() -> String:
	return "OFFICE_TITLE"


func get_subtitle_key() -> String:
	return "OFFICE_SUB"


func _build_body() -> void:
	var tabs: HBoxContainer = TabletKit.add_row(body, 8)
	var group: ButtonGroup = ButtonGroup.new()
	for index: int in PAGE_KEYS.size():
		var button: Button = TabletKit.add_button(tabs, tr(PAGE_KEYS[index]))
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == page
		button.pressed.connect(_show_page.bind(index))
	TabletKit.add_button(tabs, tr("OFFICE_ACADEMY")).pressed.connect(open_academy)
	_holder = TabletKit.add_scroll_column(body, 10)


## The folder of the academy's candidates: the officers tab of the tablet.
func open_academy() -> void:
	close()
	tablet_requested.emit(TabletModel.TAB_OFFICERS)


func _show_page(index: int) -> void:
	page = index
	refresh()


func refresh() -> void:
	TabletKit.clear_children(_holder)
	match page:
		PAGE_BOOKS:
			StationPages.add_books(_holder)
			StationPages.add_donation(_holder, _on_donate)
		PAGE_MOOD:
			StationPages.add_mood(_holder)
		_:
			StationPages.add_capacity(_holder)
			StationPages.add_substation_choice(_holder, refresh)
			var list: ShopList = ShopList.new()
			_holder.add_child(list)
			list.fill([&"room"])
			list.buy_requested.connect(func(item_id: StringName) -> void: ask_purchase(item_id))


func _on_donate(amount: int) -> void:
	ask(tr("TABLET_SHOP_DONATE_TITLE"), tr("OFFICE_ASK_DONATE").format({"amount": TabletText.money_ltr(amount)}), tr("OFFICE_DONATE"), func() -> void:
		if StationOps.donate(amount):
			show_notice(tr("TABLET_SHOP_DONATED").format({"money": TabletText.money_ltr(amount)}))
		refresh())

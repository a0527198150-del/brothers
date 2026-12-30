class_name TabStation
extends TabletTab
## Station tab: places in the cells and the yard, the books of the week and the month, the rooms, the mood, and the
## cameras of every district (buy one and send a unit to mount it, or to repair it).

const PAGES: Array[StringName] = [&"books", &"rooms", &"mood", &"cameras"]

var page: StringName = &"books"
var _holder: VBoxContainer = null


func refresh() -> void:
	TabletKit.clear_children(self)
	StationPages.add_capacity(self)
	var row: HBoxContainer = TabletKit.add_row(self, 8)
	for id: StringName in PAGES:
		var button: Button = TabletKit.add_button(row, tr("TABLET_STATION_" + String(id).to_upper()))
		button.toggle_mode = true
		button.button_pressed = id == page
		button.set_meta(&"page", id)
		button.pressed.connect(func() -> void:
			page = id
			refresh()
			focus_by_meta(&"page", id))
	_holder = TabletKit.add_scroll_column(self, 8)
	match page:
		&"rooms":
			StationPages.add_substation_choice(_holder, refresh)
			_add_shop([&"room"])
		&"mood":
			StationPages.add_mood(_holder)
			_add_shop([&"treat"])
		&"cameras":
			_add_cameras()
		_:
			if EconomySystem.station_funds < 0:
				var debt: PanelContainer = TabletKit.add_card(_holder, TabletKit.SIREN_RED.darkened(0.55))
				TabletKit.add_paragraph(debt, tr("TABLET_SHOP_DEBT").format({"limit": TabletText.money_ltr(EconomySystem.config.station_debt_limit)}), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)
			StationPages.add_books(_holder)
			StationPages.add_donation(_holder, _donate)


func _add_shop(categories: Array) -> void:
	var list: ShopList = ShopList.new()
	_holder.add_child(list)
	list.fill(categories)
	list.buy_requested.connect(func(item_id: StringName) -> void: TabShop.ask_to_buy(self, item_id))


func _donate(amount: int) -> void:
	if StationOps.donate(amount):
		notice_requested.emit(tr("TABLET_SHOP_DONATED").format({"money": TabletText.money_ltr(amount)}))
	refresh()


func _add_cameras() -> void:
	for d: int in Constants.DISTRICT_COUNT:
		if not CameraSystem.is_district_open(d):
			continue
		var counts: Dictionary = TabletModel.camera_counts(d)
		var head: HBoxContainer = TabletKit.add_row(_holder, 10)
		TabletKit.add_text(head, tr(CrimeSystem.get_district_name_key(d)), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
		TabletKit.add_value(head, "%d / %d" % [counts["installed"], counts["points"]], TabletKit.TEXT_SIZE)
		for camera_id: StringName in CameraSystem.get_district_point_ids(d):
			_add_camera(camera_id)


func _add_camera(camera_id: StringName) -> void:
	var card: PanelContainer = TabletKit.add_card(_holder, TabletKit.CARD, TabletKit.ROW_PADDING)
	var row: HBoxContainer = TabletKit.add_row(card, 12)
	var name: Label = TabletKit.add_text(row, CameraSystem.get_screen_name(camera_id), TabletKit.SMALL_SIZE)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var state: StringName = CameraSystem.get_state(camera_id)
	if state == CameraSystem.STATE_INSTALLED:
		TabletKit.add_text(row, tr("TABLET_CAMERA_WORKS"), TabletKit.SMALL_SIZE, TabletKit.GOOD)
		return
	var broken: bool = state == CameraSystem.STATE_BROKEN
	if CameraCrew.get_job(camera_id) > 0.0:
		TabletKit.add_text(row, tr("TABLET_CAMERA_ON_THE_WAY"), TabletKit.SMALL_SIZE, TabletKit.GOLD)
		return
	TabletKit.add_value(row, TabletText.money(CameraSystem.get_repair_price() if broken else CameraSystem.get_install_price()), TabletKit.SMALL_SIZE, TabletKit.GOLD)
	var reason: StringName = CameraSystem.get_repair_block_reason(camera_id) if broken else CameraSystem.get_install_block_reason(camera_id)
	var button: Button = TabletKit.add_button(row, tr("TABLET_CAMERA_SEND_REPAIR" if broken else "TABLET_CAMERA_SEND"))
	button.disabled = reason != &""
	button.tooltip_text = tr(CameraSystem.get_block_reason_key(reason)) if reason != &"" else ""
	button.set_meta(&"camera", camera_id)
	button.pressed.connect(func() -> void:
		CameraCrew.send(camera_id)
		notice_requested.emit(tr("TABLET_CAMERA_CREW_SENT"))
		refresh())

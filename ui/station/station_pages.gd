class_name StationPages
extends RefCounted
## Blocks that both the office desk and the tablet's station tab show: the books, places in cells and yard, the
## mood, donations and the substation's district.

const FORECAST_ROWS: Array[String] = ["budget", "wages", "helicopter"]


## Places: cells, yard, cars away, home.
static func add_capacity(parent: Control) -> void:
	var row: HBoxContainer = TabletKit.add_row(parent, 10)
	_tile(row, "OFFICE_CELLS", "%d / %d" % [StationOps.booking.get_in_stage(BookingOffice.STAGE_CELL).size(), StationOps.rooms.get_cell_capacity()])
	_tile(row, "OFFICE_PARKING", "%d / %d" % [StationOps.fleet.count_parked(), StationOps.rooms.get_parking_capacity()])
	_tile(row, "OFFICE_AWAY", str(StationOps.booking.get_cars_away()))
	_tile(row, "OFFICE_MOOD", "%d" % roundi(StationOps.mood.value))


static func _tile(parent: Control, name_key: String, value: String) -> void:
	var card: PanelContainer = TabletKit.add_card(parent, TabletKit.CARD, 10)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = TabletKit.add_column(card, 0)
	TabletKit.add_text(column, StationData.text(name_key), TabletKit.TINY_SIZE, TabletKit.DIM)
	var label: Label = TabletKit.add_value(column, value, TabletKit.TITLE_SIZE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## The books: last 7 days, forecast, 28 days and the receipts.
static func add_books(parent: Control) -> void:
	var row: HBoxContainer = TabletKit.add_row(parent, 12)
	var today: int = TimeWeather.day
	_report_card(row, "OFFICE_WEEK", StationOps.ledger.make_report(maxi(today - StationLedger.WEEK_DAYS + 1, 1), today))
	_report_card(row, "OFFICE_MONTH", StationOps.ledger.month_report())
	var side: VBoxContainer = TabletKit.add_column(row, 12)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var forecast: Dictionary = StationOps.ledger.forecast_week()
	var card: PanelContainer = TabletKit.add_card(side)
	var column: VBoxContainer = TabletKit.add_column(card, 4)
	TabletKit.add_text(column, StationData.text("OFFICE_NEXT_WEEK"), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
	for name: String in FORECAST_ROWS:
		var amount: int = StationData.i(forecast[name]) * (1 if name == "budget" else -1)
		if amount != 0 or name != "helicopter":
			_money_row(column, StationData.text("OFFICE_FORECAST_" + name.to_upper()), amount)
	_money_row(column, StationData.text("LEDGER_TOTAL"), StationData.i(forecast["net"]), true)
	var receipts: PanelContainer = TabletKit.add_card(side)
	var list: VBoxContainer = TabletKit.add_column(receipts, 4)
	TabletKit.add_text(list, StationData.text("OFFICE_RECEIPTS"), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
	if StationOps.ledger.receipts.is_empty():
		TabletKit.add_paragraph(list, StationData.text("OFFICE_NO_RECEIPTS"))
	for receipt: Dictionary in StationOps.ledger.receipts.slice(0, 6):
		_money_row(list, StationData.text(str(receipt["name_key"])), -StationData.i(receipt["amount"]))


static func _report_card(parent: Control, title_key: String, report: Dictionary) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = TabletKit.add_column(card, 4)
	TabletKit.add_text(column, StationData.text(title_key), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
	TabletKit.add_text(column, StationData.text("OFFICE_DAYS").format({"from": TabletText.number_ltr(StationData.i(report["from"])), "to": TabletText.number_ltr(StationData.i(report["to"]))}), TabletKit.TINY_SIZE, TabletKit.DIM)
	for part: String in ["income", "expense"]:
		TabletKit.add_text(column, StationData.text("LEDGER_HEAD_" + part.to_upper()), TabletKit.SMALL_SIZE, TabletKit.SILVER, &"ui_bold")
		var rows: Dictionary = report[part]
		if rows.is_empty():
			TabletKit.add_text(column, StationData.text("OFFICE_NOTHING"), TabletKit.SMALL_SIZE, TabletKit.DIM)
		for source: Variant in rows:
			_money_row(column, StationData.text(StationOps.get_source_key(StringName(str(source)))), StationData.i(rows[source]) * (1 if part == "income" else -1))
	_money_row(column, StationData.text("LEDGER_TOTAL"), StationData.i(report["net"]), true)


static func _money_row(parent: Control, name: String, amount: int, strong: bool = false) -> void:
	var row: HBoxContainer = TabletKit.add_row(parent, 8)
	var label: Label = TabletKit.add_text(row, name, TabletKit.TEXT_SIZE if strong else TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE, &"ui_bold" if strong else &"ui")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.custom_minimum_size = Vector2(40.0, 0.0)
	TabletKit.add_value(row, TabletText.money(amount), TabletKit.TEXT_SIZE if strong else TabletKit.SMALL_SIZE, TabletKit.GOOD if amount > 0 else TabletKit.WARN if amount < 0 else TabletKit.DIM)


## Donation buttons (personal -> station only).
static func add_donation(parent: Control, on_donate: Callable) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	var column: VBoxContainer = TabletKit.add_column(card, 6)
	TabletKit.add_text(column, StationData.text("TABLET_SHOP_DONATE_TITLE"), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
	TabletKit.add_paragraph(column, StationData.text("TABLET_SHOP_DONATE_NOTE"))
	var row: HBoxContainer = TabletKit.add_row(column, 8)
	for amount: int in TabletModel.DONATION_STEPS:
		var button: Button = TabletKit.add_button(row, StationData.text("TABLET_SHOP_DONATE_BUTTON").format({"money": TabletText.money_ltr(amount)}))
		button.disabled = amount > EconomySystem.personal_funds
		button.pressed.connect(on_donate.bind(amount))


## The mood and what moved it.
static func add_mood(parent: Control) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	var column: VBoxContainer = TabletKit.add_column(card, 10)
	var value: float = StationOps.mood.value
	var row: HBoxContainer = TabletKit.add_row(column, 12)
	TabletKit.add_text(row, StationData.text("OFFICE_MOOD"), TabletKit.TITLE_SIZE, TabletKit.OFF_WHITE, &"title")
	TabletKit.add_text(row, StationData.text(StationOps.mood.get_step_key()), TabletKit.TITLE_SIZE, TabletKit.GOLD, &"title")
	TabletKit.add_bar(row, value / 100.0, TabletKit.GOOD if value >= StationMood.HIGH else TabletKit.SIREN_RED if value < StationMood.LOW else TabletKit.GOLD, 320.0)
	TabletKit.add_paragraph(column, StationData.text("OFFICE_MOOD_NOTE"))
	for reason: Dictionary in StationOps.mood.reasons:
		var line: HBoxContainer = TabletKit.add_row(column, 8)
		var delta: float = StationData.f(reason["delta"])
		TabletKit.add_value(line, "%+d" % roundi(delta), TabletKit.SMALL_SIZE, TabletKit.GOOD if delta > 0.0 else TabletKit.WARN)
		TabletKit.add_text(line, StationData.text("MOOD_REASON_" + str(reason["reason"]).to_upper()), TabletKit.SMALL_SIZE)
		TabletKit.add_text(line, StationData.text("TABLET_DAY").format({"day": TabletText.number_ltr(StationData.i(reason["day"]))}), TabletKit.TINY_SIZE, TabletKit.DIM)


## District of the substation, once it is built.
static func add_substation_choice(parent: Control, on_changed: Callable) -> void:
	if not StationOps.rooms.is_built(&"district_substation"):
		return
	var card: PanelContainer = TabletKit.add_card(parent)
	var column: VBoxContainer = TabletKit.add_column(card, 6)
	TabletKit.add_text(column, StationData.text("OFFICE_SUBSTATION"), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 8)
	flow.add_theme_constant_override(&"v_separation", 6)
	column.add_child(flow)
	for d: int in Constants.DISTRICT_COUNT:
		if not TabletModel.is_district_open(d):
			continue
		var button: Button = TabletKit.add_button(flow, StationData.text(CrimeSystem.get_district_name_key(d)))
		button.toggle_mode = true
		button.button_pressed = StationOps.rooms.substation_district == d
		button.pressed.connect(func() -> void:
			StationOps.rooms.choose_substation(d)
			on_changed.call())

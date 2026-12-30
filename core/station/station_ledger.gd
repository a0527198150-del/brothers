class_name StationLedger
extends RefCounted
## The books of the station and of the player: every income and expense with its day, receipts, the weekly
## report and the 28-day overview. It listens to EconomySystem and never moves money itself.

signal weekly_report_ready(report: Dictionary)
signal receipt_added(receipt: Dictionary)

const WEEK_DAYS: int = 7
const MONTH_DAYS: int = 28
## Rows kept per day bucket are merged by source, so a long game stays small in the save file.
const KEEP_DAYS: int = 60
const KEEP_RECEIPTS: int = 40

## day (int) -> {"station": {source: amount}, "personal": {source: amount}} (expenses are negative).
var days: Dictionary = {}
## Newest first: {"number", "day", "hour", "wallet", "item", "name_key", "amount"}.
var receipts: Array[Dictionary] = []
var next_receipt: int = 1
## Last day whose weekly report was made.
var last_report_day: int = 0


## Adds one movement of money (negative = expense).
func add(wallet: StringName, amount: int, source: StringName) -> void:
	if amount == 0:
		return
	var day: int = TimeWeather.day
	if not days.has(day):
		days[day] = {"station": {}, "personal": {}}
		for old: Variant in days.keys():
			if StationData.i(old) <= day - KEEP_DAYS:
				days.erase(old)
	var bucket: Dictionary = (days[day] as Dictionary)[String(wallet)]
	bucket[String(source)] = StationData.i(bucket.get(String(source), 0)) + amount


## Books a purchase and prints its receipt.
func add_purchase(item: ShopItemData, cost: int) -> Dictionary:
	add(item.wallet, -cost, _purchase_source(item))
	var receipt: Dictionary = {"number": next_receipt, "day": TimeWeather.day, "hour": TimeWeather.hour, "wallet": String(item.wallet),
		"item": String(item.item_id), "name_key": item.name_key, "amount": cost}
	next_receipt += 1
	receipts.push_front(receipt)
	if receipts.size() > KEEP_RECEIPTS:
		receipts.resize(KEEP_RECEIPTS)
	receipt_added.emit(receipt)
	return receipt


## Money in or out of [param wallet] by source over days [param from_day]..[param to_day].
func sum_by_source(wallet: StringName, from_day: int, to_day: int) -> Dictionary:
	var total: Dictionary = {}
	for day: Variant in days:
		var d: int = StationData.i(day)
		if d < from_day or d > to_day:
			continue
		var bucket: Dictionary = (days[day] as Dictionary)[String(wallet)]
		for source: Variant in bucket:
			total[source] = StationData.i(total.get(source, 0)) + StationData.i(bucket[source])
	return total


## Report of days [param from_day]..[param to_day]: {"from", "to", "income": {source: $}, "expense": {source: $},
## "income_total", "expense_total", "net", "personal_income", "personal_expense"}.
func make_report(from_day: int, to_day: int) -> Dictionary:
	var income: Dictionary = {}
	var expense: Dictionary = {}
	var income_total: int = 0
	var expense_total: int = 0
	var station: Dictionary = sum_by_source(EconomySystem.WALLET_STATION, from_day, to_day)
	for source: Variant in station:
		var amount: int = StationData.i(station[source])
		if amount >= 0:
			income[source] = amount
			income_total += amount
		else:
			expense[source] = -amount
			expense_total -= amount
	var personal_in: int = 0
	var personal_out: int = 0
	for amount: Variant in sum_by_source(EconomySystem.WALLET_PERSONAL, from_day, to_day).values():
		if StationData.i(amount) >= 0:
			personal_in += StationData.i(amount)
		else:
			personal_out -= StationData.i(amount)
	return {"from": from_day, "to": to_day, "income": income, "expense": expense, "income_total": income_total, "expense_total": expense_total,
		"net": income_total - expense_total, "personal_income": personal_in, "personal_expense": personal_out}


## Last 28 days.
func month_report() -> Dictionary:
	return make_report(maxi(TimeWeather.day - MONTH_DAYS + 1, 1), TimeWeather.day)


## The fixed money of the next week: {"budget", "wages", "helicopter", "net"}.
func forecast_week() -> Dictionary:
	var budget: int = 0
	if MissionManager.is_completed(EconomySystem.config.weekly_budget_after_mission):
		budget = EconomySystem.compute_weekly_budget(RankSystem.rank)
	var wages: int = EconomySystem.paid_officers * EconomySystem.config.officer_daily_wage * WEEK_DAYS
	var helicopter: int = EconomySystem.get_price(&"helicopter_maintenance") if EconomySystem.owns(&"helicopter") else 0
	return {"budget": budget, "wages": wages, "helicopter": helicopter, "net": budget - wages - helicopter}


## Makes the report of a finished week (day 7, 14, ... after the pay hour). Safe to call every hour.
func process_day(day: int, hour: float) -> void:
	var week_end: int = floori(float(day) / float(WEEK_DAYS)) * WEEK_DAYS
	if week_end <= 0 or week_end <= last_report_day or (day == week_end and hour < EconomySystem.config.pay_hour):
		return
	last_report_day = week_end
	weekly_report_ready.emit(make_report(week_end - WEEK_DAYS + 1, week_end))


func get_state() -> Dictionary:
	var saved: Dictionary = {}
	for day: Variant in days:
		saved[str(day)] = (days[day] as Dictionary).duplicate(true)
	return {"days": saved, "receipts": receipts.duplicate(true), "next_receipt": next_receipt, "last_report_day": last_report_day}


func apply_state(state: Dictionary) -> void:
	days.clear()
	receipts.clear()
	var saved: Dictionary = StationData.dict(state.get("days", {}))
	for day: Variant in saved:
		var row: Dictionary = StationData.dict(saved[day])
		days[int(str(day))] = {"station": StationData.dict(row.get("station", {})).duplicate(), "personal": StationData.dict(row.get("personal", {})).duplicate()}
	for row: Variant in StationData.list(state.get("receipts", [])):
		receipts.append(StationData.dict(row).duplicate())
	next_receipt = StationData.i(state.get("next_receipt", receipts.size() + 1))
	last_report_day = StationData.i(state.get("last_report_day", 0))


## Report line of a purchase: rooms, vehicles, equipment... (LEDGER_<ID upper>).
static func _purchase_source(item: ShopItemData) -> StringName:
	match item.category:
		&"room":
			return &"buy_room"
		&"vehicle":
			return &"buy_vehicle"
		&"vehicle_upgrade":
			return &"buy_upgrade"
		&"service":
			return &"buy_service"
		&"housing", &"private_car", &"uniform", &"accessory", &"treat":
			return &"buy_personal"
	return &"buy_equipment"

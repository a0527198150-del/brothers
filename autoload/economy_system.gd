extends Node
## EconomySystem (autoload): the two wallets (station fund, personal money), salary, budgets and wages
## by the game clock, mission rewards, bounties, grants, hospital fees and purchases.
## Amounts are whole dollars. Rules and prices are data: res://data/economy/*.tres (CLAUDE.md §7.5).
## There is no way to move money from the station to the personal wallet; personal -> station is a
## "donation". With the station fund below zero nothing can be bought, but wages are still paid.

@warning_ignore_start("unused_signal")
signal funds_changed(station_funds: int, personal_funds: int)
signal purchase_made(item_id: StringName, cost: int)
@warning_ignore_restore("unused_signal")
## A purchase was refused. [param reason]: &"unknown_item", &"rank_too_low", &"mission_required",
## &"item_required", &"already_owned", &"max_count", &"not_enough_money", &"station_frozen", or what a guard
## (see purchase_guards) says: &"item_building", &"no_parking", &"once_a_day", &"club_points".
signal purchase_failed(item_id: StringName, reason: StringName)
## Money came in. [param wallet] is &"station" or &"personal"; [param source] says from what.
signal income_received(wallet: StringName, amount: int, source: StringName)
## Money went out (purchases excluded: see purchase_made).
signal expense_paid(wallet: StringName, amount: int, source: StringName)
## The salary was paid (personal wallet).
signal salary_paid(amount: int, day: int)
## The station is deeper in debt than the limit after paying wages (officers' mood drops).
signal station_debt_over_limit(debt: int)

const WALLET_STATION: StringName = &"station"
const WALLET_PERSONAL: StringName = &"personal"
## Format of this system's section in the save file.
const STATE_VERSION: int = 1

## Money of the police station.
var station_funds: int = 0
## The player's own money.
var personal_funds: int = 0
## Owned items: item id (String) -> count.
var owned_items: Dictionary = {}
## Mafia heads whose bounty was paid.
var bounties_paid: Array[StringName] = []
## District indexes whose city grant was paid.
var grants_paid: Array[int] = []
## Recruited officers on the payroll (set by the officer system; the partners are not counted).
var paid_officers: int = 0
## True while the station fund is frozen (suspension, missions 5.7-5.8): no station purchases.
var station_frozen: bool = false
## Game day of the next salary and of the next weekly city budget.
var next_salary_day: int = 0
var next_budget_day: int = 0
## Last game day on which the daily wages were paid.
var last_wage_day: int = 0
## Rules and prices.
var config: EconomyConfig = null
var price_tables: Array[PriceTable] = []

## Rules of other systems: each is func(item_id: StringName) -> StringName, &"" = no objection. Asked before the
## money check, so the shop can name what is missing (StationOps: a room still being built, no parking place...).
var purchase_guards: Array[Callable] = []

var _items_by_id: Dictionary = {}


func _init() -> void:
	config = load(EconomyTables.CONFIG_PATH) as EconomyConfig
	for path: String in EconomyTables.PRICE_TABLE_PATHS:
		var price_table: PriceTable = load(path) as PriceTable
		if price_table == null:
			push_error("EconomySystem: missing price table %s" % path)
			continue
		price_tables.append(price_table)
		for item: ShopItemData in price_table.items:
			if _items_by_id.has(item.item_id):
				push_error("EconomySystem: duplicate item id %s" % item.item_id)
			_items_by_id[item.item_id] = item
	reset_state()


func _ready() -> void:
	var time_weather: Node = get_node_or_null(^"/root/TimeWeather")
	if time_weather != null and time_weather.has_signal(&"hour_changed"):
		time_weather.connect(&"hour_changed", _on_hour_changed)
	var crime_system: Node = get_node_or_null(^"/root/CrimeSystem")
	if crime_system != null and crime_system.has_signal(&"district_cleaned"):
		crime_system.connect(&"district_cleaned", _on_district_cleaned)


## Back to a new game: opening grant, empty wallet, nothing owned. No signals.
func reset_state() -> void:
	station_funds = config.start_station_funds if config != null else 0
	personal_funds = config.start_personal_funds if config != null else 0
	owned_items.clear()
	bounties_paid.clear()
	grants_paid.clear()
	paid_officers = 0
	station_frozen = false
	next_salary_day = get_salary_first_day()
	next_budget_day = config.salary_first_day if config != null else 0
	last_wage_day = 0


# --- queries -------------------------------------------------------------------------------------

## Money in [param wallet] (&"station" or &"personal").
func get_funds(wallet: StringName) -> int:
	return station_funds if wallet == WALLET_STATION else personal_funds


## The shop item with [param item_id], or null.
func get_item(item_id: StringName) -> ShopItemData:
	var item: ShopItemData = _items_by_id.get(item_id, null)
	return item


## Price of [param item_id] (-1 when unknown).
func get_price(item_id: StringName) -> int:
	var item: ShopItemData = get_item(item_id)
	return item.price if item != null else -1


## How many of [param item_id] are owned.
func get_owned_count(item_id: StringName) -> int:
	return _to_int(owned_items.get(String(item_id), 0))


## True when at least one [param item_id] is owned.
func owns(item_id: StringName) -> bool:
	return get_owned_count(item_id) > 0


## Items of one category (e.g. &"equipment"), in table order.
func get_items_in_category(category: StringName) -> Array[ShopItemData]:
	var result: Array[ShopItemData] = []
	for price_table: PriceTable in price_tables:
		for item: ShopItemData in price_table.items:
			if item.category == category:
				result.append(item)
	return result


## Salary for [param rank_number]: salary_base + salary_per_rank * rank (500 + 150 x rank).
func compute_salary(rank_number: int) -> int:
	return config.salary_base + config.salary_per_rank * rank_number


## True when the salary is paid every day (EconomyConfig.salary_mode == &"daily"); the plan says weekly.
func is_salary_daily() -> bool:
	return config != null and config.salary_mode == &"daily"


## Game days between two salary payments: 1 when daily, else salary_period_days (7).
func get_salary_period_days() -> int:
	if config == null:
		return 1
	return 1 if is_salary_daily() else maxi(config.salary_period_days, 1)


## Game day of the first salary: day 1 when daily, else salary_first_day (7).
func get_salary_first_day() -> int:
	if config == null:
		return 0
	return 1 if is_salary_daily() else config.salary_first_day


## One salary payment for [param rank_number]: the weekly salary, or (daily) the weekly salary split over
## the salary_period_days days of the week, rounded to whole dollars.
func compute_salary_payment(rank_number: int) -> int:
	var weekly: int = compute_salary(rank_number)
	if not is_salary_daily():
		return weekly
	return roundi(float(weekly) / float(maxi(config.salary_period_days, 1)))


## Weekly city budget for [param rank_number] (500 x rank).
func compute_weekly_budget(rank_number: int) -> int:
	return config.weekly_budget_per_rank * rank_number


## Grade id of a mission score: &"excellent" (1400+), &"very_good" (1150-1399), &"good" (900-1149),
## &"pass" (below 900).
func get_grade(score: int) -> StringName:
	for i: int in config.grade_min_scores.size():
		if score >= config.grade_min_scores[i]:
			return config.grade_ids[i]
	return config.grade_ids[config.grade_ids.size() - 1]


## Money multiplier of a mission score (x1.25 / x1.1 / x1 / x0.9).
func get_grade_multiplier(score: int) -> float:
	for i: int in config.grade_min_scores.size():
		if score >= config.grade_min_scores[i]:
			return config.grade_multipliers[i]
	return config.grade_multipliers[config.grade_multipliers.size() - 1]


## Mission money = base x grade multiplier x 2 when the arrest was clean (rounded to whole dollars).
## XP is not affected (RankSystem gives mission XP unchanged).
func compute_mission_reward(base_reward: int, score: int, clean_arrest: bool) -> int:
	var value: float = _to_float(base_reward) * get_grade_multiplier(score)
	if clean_arrest:
		value *= config.clean_arrest_money_multiplier
	return roundi(value)


## Repair cost of a vehicle: 10% of its price for each damage stage.
func compute_vehicle_repair_cost(vehicle_price: int, damage_stages: int) -> int:
	return roundi(_to_float(vehicle_price) * config.repair_share_per_damage_stage * _to_float(maxi(damage_stages, 0)))


## Hospital fee of [param difficulty] (&"easy", &"normal", &"hard"); 0 when unknown.
func get_hospital_fee(difficulty: StringName) -> int:
	return _to_int(config.hospital_fees.get(difficulty, 0))


## Why [param item_id] cannot be bought now (&"" when it can). See purchase_failed for the ids.
func get_purchase_block_reason(item_id: StringName) -> StringName:
	var item: ShopItemData = get_item(item_id)
	if item == null:
		return &"unknown_item"
	if _current_rank() < item.rank_required:
		return &"rank_too_low"
	if item.required_mission != &"" and not _is_mission_done(item.required_mission):
		return &"mission_required"
	if item.required_item != &"" and not owns(item.required_item):
		return &"item_required"
	var count: int = get_owned_count(item_id)
	if not item.repeatable and count > 0:
		return &"already_owned"
	if item.repeatable and item.max_count > 0 and count >= item.max_count:
		return &"max_count"
	if item.wallet == WALLET_STATION and station_frozen and item.price > 0:
		return &"station_frozen"
	for guard: Callable in purchase_guards:
		var objection: StringName = guard.call(item_id)
		if objection != &"":
			return objection
	if item.price > 0 and get_funds(item.wallet) < item.price:
		return &"not_enough_money"
	return &""


## Translation key of a purchase_failed reason (PURCHASE_FAIL_<REASON>).
static func get_purchase_fail_key(reason: StringName) -> String:
	return "PURCHASE_FAIL_" + String(reason).to_upper()


## Translation key of a grade id from get_grade() (GRADE_<ID>).
static func get_grade_name_key(grade: StringName) -> String:
	return "GRADE_" + String(grade).to_upper()


## Translation key of a wallet (&"station" -> WALLET_STATION, &"personal" -> WALLET_PERSONAL).
static func get_wallet_name_key(wallet: StringName) -> String:
	return "WALLET_" + String(wallet).to_upper()


## True when [param item_id] can be bought now.
func can_purchase(item_id: StringName) -> bool:
	return get_purchase_block_reason(item_id) == &""


# --- changes -------------------------------------------------------------------------------------

## Buys [param item_id] from its wallet after every check. Emits purchase_made and funds_changed,
## or purchase_failed. Free (handed-out) items are taken the same way, at cost 0.
func purchase(item_id: StringName) -> bool:
	var reason: StringName = get_purchase_block_reason(item_id)
	if reason != &"":
		purchase_failed.emit(item_id, reason)
		return false
	var item: ShopItemData = get_item(item_id)
	if item.wallet == WALLET_STATION:
		station_funds -= item.price
	else:
		personal_funds -= item.price
	owned_items[String(item_id)] = get_owned_count(item_id) + 1
	purchase_made.emit(item_id, item.price)
	_emit_funds()
	return true


## A mission hands an item out for free, whatever its shop rules say (the monitor corner in 0.4). False when owned.
func give_item(item_id: StringName) -> bool:
	if owns(item_id) or get_item(item_id) == null:
		return false
	owned_items[String(item_id)] = get_owned_count(item_id) + 1
	purchase_made.emit(item_id, 0)
	return true


## Adds [param amount] (> 0) to [param wallet] from [param source]. Returns false for a bad amount.
func add_income(wallet: StringName, amount: int, source: StringName) -> bool:
	if amount <= 0 or not _is_wallet(wallet):
		return false
	if wallet == WALLET_STATION:
		station_funds += amount
	else:
		personal_funds += amount
	income_received.emit(wallet, amount, source)
	_emit_funds()
	return true


## Pays [param amount] (> 0) from [param wallet] for [param source] (tow, damage...). The station may go
## into debt only when [param allow_debt]; the personal wallet never goes below 0 (returns false).
func pay_expense(wallet: StringName, amount: int, source: StringName, allow_debt: bool = false) -> bool:
	if amount <= 0 or not _is_wallet(wallet):
		return false
	if wallet == WALLET_PERSONAL:
		if personal_funds < amount:
			return false
		personal_funds -= amount
	else:
		if not allow_debt and station_funds < amount:
			return false
		station_funds -= amount
	expense_paid.emit(wallet, amount, source)
	_emit_funds()
	return true


## Moves [param amount] from the personal wallet to the station ("donation"). The other way does
## not exist.
func donate_to_station(amount: int) -> bool:
	if amount <= 0 or personal_funds < amount:
		return false
	personal_funds -= amount
	station_funds += amount
	expense_paid.emit(WALLET_PERSONAL, amount, &"donation")
	income_received.emit(WALLET_STATION, amount, &"donation")
	_emit_funds()
	return true


## Pays a mission's money to the station: base x grade x2 when clean. Returns the amount paid.
func award_mission_reward(mission_id: StringName, base_reward: int, score: int, clean_arrest: bool) -> int:
	var amount: int = compute_mission_reward(base_reward, score, clean_arrest)
	add_income(WALLET_STATION, amount, mission_id)
	return amount


## Fixed money of a dispatch call or other fixed station income (never multiplied).
func award_fixed_station_income(amount: int, source: StringName) -> int:
	return amount if add_income(WALLET_STATION, amount, source) else 0


## Fixed station money for an open-world arrest of [param suspect_type] (partE §4.3).
func award_open_world_arrest(suspect_type: StringName) -> int:
	var rewards: ArrestRewardTable = load(EconomyTables.ARREST_REWARDS_PATH) as ArrestRewardTable
	var row: ArrestRewardData = rewards.find(suspect_type) if rewards != null else null
	if row == null:
		push_warning("EconomySystem: unknown suspect type %s" % suspect_type)
		return 0
	return award_fixed_station_income(row.money, &"open_world_arrest")


## Personal bounty for a mafia head (&"snake", &"baron", &"captain", &"fox", &"shadow"), once each.
## Returns the amount paid (0 when unknown or already paid).
func award_bounty(boss_id: StringName) -> int:
	if bounties_paid.has(boss_id) or not config.bounties.has(boss_id):
		return 0
	var amount: int = _to_int(config.bounties[boss_id])
	bounties_paid.append(boss_id)
	add_income(WALLET_PERSONAL, amount, &"bounty")
	return amount


## City grant for a cleaned district, once per district. Returns the amount paid.
func award_district_grant(district: int) -> int:
	if grants_paid.has(district):
		return 0
	grants_paid.append(district)
	add_income(WALLET_STATION, config.district_cleaned_grant, &"district_cleaned")
	return config.district_cleaned_grant


## Hospital fee after the player was hurt and no partner came: from the personal wallet, as much as
## there is (the wallet never goes below 0). Returns the amount charged.
func charge_hospital_fee(difficulty: StringName) -> int:
	var amount: int = mini(get_hospital_fee(difficulty), personal_funds)
	if amount <= 0:
		return 0
	pay_expense(WALLET_PERSONAL, amount, &"hospital")
	return amount


## Pays every salary, weekly budget and daily wage that is due at game [param day] and [param hour]
## (catches up when the clock jumped). Called on every game hour; safe to call again.
func process_clock(day: int, hour: float) -> void:
	if config == null or hour < config.pay_hour:
		return
	var rank_number: int = _current_rank()
	while next_salary_day > 0 and day >= next_salary_day:
		var salary: int = compute_salary_payment(rank_number)
		add_income(WALLET_PERSONAL, salary, &"salary")
		salary_paid.emit(salary, next_salary_day)
		next_salary_day += get_salary_period_days()
	while next_budget_day > 0 and day >= next_budget_day:
		if _is_mission_done(config.weekly_budget_after_mission):
			add_income(WALLET_STATION, compute_weekly_budget(rank_number), &"weekly_budget")
		next_budget_day += maxi(config.salary_period_days, 1)
	if day > last_wage_day:
		var days: int = day - last_wage_day if last_wage_day > 0 else 1
		last_wage_day = day
		var wages: int = paid_officers * config.officer_daily_wage * days
		if wages > 0:
			pay_expense(WALLET_STATION, wages, &"officer_wages", true)
		if station_funds < -config.station_debt_limit:
			station_debt_over_limit.emit(-station_funds)


## Save contract: this system's section of the save file (JSON-safe values only).
func get_save_state() -> Dictionary:
	var bounty_list: Array[String] = []
	for boss_id: StringName in bounties_paid:
		bounty_list.append(String(boss_id))
	return {
		"state_version": STATE_VERSION,
		"station": station_funds,
		"personal": personal_funds,
		"owned_items": owned_items.duplicate(),
		"bounties_paid": bounty_list,
		"grants_paid": grants_paid.duplicate(),
		"paid_officers": paid_officers,
		"station_frozen": station_frozen,
		"next_salary_day": next_salary_day,
		"next_budget_day": next_budget_day,
		"last_wage_day": last_wage_day,
	}


## Save contract: restores what get_save_state() returned. Emits funds_changed once.
func apply_save_state(state: Dictionary) -> void:
	reset_state()
	station_funds = _to_int(state.get("station", station_funds))
	personal_funds = _to_int(state.get("personal", personal_funds))
	var items_value: Variant = state.get("owned_items", {})
	if items_value is Dictionary:
		var items: Dictionary = items_value
		for key: Variant in items:
			owned_items[str(key)] = _to_int(items[key])
	for value: Variant in state.get("bounties_paid", []):
		bounties_paid.append(StringName(str(value)))
	for value: Variant in state.get("grants_paid", []):
		grants_paid.append(_to_int(value))
	paid_officers = _to_int(state.get("paid_officers", 0))
	station_frozen = _to_bool(state.get("station_frozen", false))
	next_salary_day = _to_int(state.get("next_salary_day", next_salary_day))
	next_budget_day = _to_int(state.get("next_budget_day", next_budget_day))
	last_wage_day = _to_int(state.get("last_wage_day", 0))
	_emit_funds()


func _emit_funds() -> void:
	funds_changed.emit(station_funds, personal_funds)


func _is_wallet(wallet: StringName) -> bool:
	return wallet == WALLET_STATION or wallet == WALLET_PERSONAL


func _current_rank() -> int:
	var rank_system: Node = get_node_or_null(^"/root/RankSystem")
	if rank_system == null:
		return 1
	return _to_int(rank_system.get(&"rank"))


func _is_mission_done(mission_id: StringName) -> bool:
	if mission_id == &"":
		return true
	var mission_manager: Node = get_node_or_null(^"/root/MissionManager")
	if mission_manager == null:
		return false
	var done_value: Variant = mission_manager.get(&"completed_missions")
	if not done_value is Array:
		return false
	var done: Array = done_value
	return done.has(mission_id)


func _on_hour_changed(_hour: int) -> void:
	var time_weather: Node = get_node_or_null(^"/root/TimeWeather")
	if time_weather == null:
		return
	process_clock(_to_int(time_weather.get(&"day")), _to_float(time_weather.get(&"hour")))


func _on_district_cleaned(district: int) -> void:
	award_district_grant(district)


## Converts a Variant (e.g. a JSON number) to int without an unsafe call.
static func _to_int(value: Variant) -> int:
	return type_convert(value, TYPE_INT)


## Converts a Variant to float without an unsafe call.
static func _to_float(value: Variant) -> float:
	return type_convert(value, TYPE_FLOAT)


## Converts a Variant to bool without an unsafe call.
static func _to_bool(value: Variant) -> bool:
	return type_convert(value, TYPE_BOOL)

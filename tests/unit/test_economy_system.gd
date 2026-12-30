extends TestCase
## EconomySystem: wallets, salary, mission money, bounties, grants, hospital fees, purchases, tables.

const ECONOMY_SCRIPT: GDScript = preload("res://autoload/economy_system.gd")

var econ: Node = null
var _missions_before: Array[StringName] = []


func before_each() -> void:
	RankSystem.reset_state()
	_missions_before = MissionManager.completed_missions.duplicate()
	econ = ECONOMY_SCRIPT.new()
	add_child(econ)


func after_each() -> void:
	econ.free()
	econ = null
	RankSystem.reset_state()
	MissionManager.completed_missions = _missions_before


func test_new_game_wallets() -> void:
	assert_eq(econ.station_funds, 5000, "city opening grant")
	assert_eq(econ.personal_funds, 0)


func test_salary_formula() -> void:
	assert_eq(econ.compute_salary(1), 650)
	assert_eq(econ.compute_salary(10), 2000)
	assert_eq(econ.compute_salary(20), 3500)


func test_salary_paid_once_at_pay_hour_on_pay_day() -> void:
	var paid: Array[int] = []
	econ.salary_paid.connect(func(amount: int, _day: int) -> void: paid.append(amount))
	econ.process_clock(6, 23.0)
	assert_eq(econ.personal_funds, 0, "day 6: no salary")
	econ.process_clock(7, 7.9)
	assert_eq(econ.personal_funds, 0, "before the pay hour")
	econ.process_clock(7, 8.0)
	assert_eq(econ.personal_funds, 650, "day 7, 08:00, rank 1")
	econ.process_clock(7, 9.0)
	assert_eq(econ.personal_funds, 650, "not twice")
	RankSystem.add_xp(&"debug", 2500)
	econ.process_clock(14, 8.5)
	assert_eq(econ.personal_funds, 650 + 950, "rank 3 on day 14")
	econ.process_clock(30, 12.0)
	assert_eq(econ.personal_funds, 650 + 950 * 3, "catch-up for days 21 and 28")
	assert_eq(paid.size(), 4)


func test_mission_reward_grades_and_clean_multiplier() -> void:
	assert_eq(econ.compute_mission_reward(1100, 1824, true), 2750, "partE example, excellent and clean")
	assert_eq(econ.compute_mission_reward(1100, 850, false), 990, "pass, not clean")
	assert_eq(econ.compute_mission_reward(1000, 1000, true), 2000, "good x1, clean x2")
	assert_eq(econ.compute_mission_reward(1100, 1200, false), 1210, "very good x1.1")
	assert_eq(econ.get_grade(1400), &"excellent")
	assert_eq(econ.get_grade(1399), &"very_good")
	assert_eq(econ.get_grade(1150), &"very_good")
	assert_eq(econ.get_grade(1149), &"good")
	assert_eq(econ.get_grade(900), &"good")
	assert_eq(econ.get_grade(899), &"pass")
	assert_eq(econ.award_mission_reward(&"m_1_7", 1100, 1824, true), 2750)
	assert_eq(econ.station_funds, 5000 + 2750, "to the station fund")
	assert_eq(econ.personal_funds, 0, "never personal")


func test_fixed_incomes_are_not_multiplied() -> void:
	assert_eq(econ.award_open_world_arrest(&"gang_member"), 250)
	assert_eq(econ.award_fixed_station_income(400, &"dispatch_call"), 400)
	assert_eq(econ.station_funds, 5650)


func test_bounties_once_each() -> void:
	assert_eq(econ.award_bounty(&"snake"), 10000)
	assert_eq(econ.award_bounty(&"snake"), 0, "only once")
	assert_eq(econ.award_bounty(&"baron"), 15000)
	assert_eq(econ.award_bounty(&"captain"), 20000)
	assert_eq(econ.award_bounty(&"fox"), 30000)
	assert_eq(econ.award_bounty(&"shadow"), 50000)
	assert_eq(econ.award_bounty(&"nobody"), 0)
	assert_eq(econ.personal_funds, 125000, "plan total")
	assert_eq(econ.station_funds, 5000, "bounties are personal")


func test_district_grant_once() -> void:
	econ._on_district_cleaned(0)
	econ._on_district_cleaned(0)
	econ._on_district_cleaned(1)
	assert_eq(econ.station_funds, 5000 + 40000)


func test_hospital_fees() -> void:
	assert_eq(econ.get_hospital_fee(&"easy"), 0)
	assert_eq(econ.get_hospital_fee(&"normal"), 300)
	assert_eq(econ.get_hospital_fee(&"hard"), 800)
	econ.add_income(&"personal", 500, &"test")
	assert_eq(econ.charge_hospital_fee(&"normal"), 300)
	assert_eq(econ.charge_hospital_fee(&"hard"), 200, "only what is left")
	assert_eq(econ.personal_funds, 0, "never below 0")
	assert_eq(econ.charge_hospital_fee(&"easy"), 0)


func test_purchase_checks_and_signals() -> void:
	var made: Array[StringName] = []
	var failed: Array[StringName] = []
	econ.purchase_made.connect(func(item_id: StringName, _cost: int) -> void: made.append(item_id))
	econ.purchase_failed.connect(func(_item_id: StringName, reason: StringName) -> void: failed.append(reason))
	assert_false(econ.purchase(&"taser"), "rank 1")
	assert_eq(failed.back(), &"rank_too_low")
	assert_false(econ.purchase(&"no_such_thing"))
	assert_eq(failed.back(), &"unknown_item")
	RankSystem.add_xp(&"debug", 2500)
	assert_false(econ.purchase(&"taser"), "no armory yet")
	assert_eq(failed.back(), &"item_required")
	assert_true(econ.purchase(&"armory"), "armory $5,000")
	assert_eq(econ.station_funds, 0)
	econ.add_income(&"station", 5000, &"test")
	assert_true(econ.purchase(&"taser"), "rank 3 and an armory")
	assert_eq(econ.station_funds, 4400)
	assert_eq(made, [&"armory", &"taser"] as Array[StringName])
	assert_false(econ.purchase(&"taser"))
	assert_eq(failed.back(), &"already_owned")
	assert_false(econ.purchase(&"security_camera"), "needs the monitor corner")
	assert_eq(failed.back(), &"item_required")
	assert_false(econ.purchase(&"monitor_corner"), "after mission 0.4")
	assert_eq(failed.back(), &"mission_required")
	MissionManager.completed_missions.append(&"m_0_4")
	assert_true(econ.purchase(&"monitor_corner"), "free room")
	assert_eq(econ.station_funds, 4400, "free")
	for i: int in 4:
		assert_true(econ.purchase(&"security_camera"), "camera %d" % i)
	assert_eq(econ.station_funds, 400)
	assert_eq(econ.get_owned_count(&"security_camera"), 4)
	assert_true(econ.purchase(&"camera_repair"), "repair $200")
	assert_eq(econ.station_funds, 200)
	assert_true(econ.purchase(&"pepper_spray"), "$150 of $200")
	assert_false(econ.purchase(&"security_camera"))
	assert_eq(failed.back(), &"not_enough_money")
	econ.add_income(&"station", 10000, &"test")
	econ.station_frozen = true
	assert_false(econ.purchase(&"security_camera"))
	assert_eq(failed.back(), &"station_frozen")
	assert_false(econ.purchase(&"raincoat"), "personal wallet empty")
	assert_eq(failed.back(), &"not_enough_money")


func test_room_chain_and_max_count() -> void:
	RankSystem.add_xp(&"debug", 72500)
	econ.add_income(&"station", 500000, &"test")
	assert_false(econ.purchase(&"cells_2"), "needs cells_1")
	assert_true(econ.purchase(&"cells_1"))
	assert_true(econ.purchase(&"cells_2"))
	for i: int in 3:
		assert_true(econ.purchase(&"district_substation"), "substation %d" % i)
	assert_false(econ.purchase(&"district_substation"), "only 3")
	assert_eq(econ.get_purchase_block_reason(&"district_substation"), &"max_count")


func test_prices_from_tables() -> void:
	var expected: Dictionary = {
		&"handcuffs": 0, &"flashlight": 0, &"vest_1": 0, &"service_pistol": 0, &"taser": 600, &"pepper_spray": 150,
		&"security_camera": 1000, &"camera_repair": 200, &"old_cruiser_repair": 1500, &"monitor_corner": 0,
		&"armory": 5000, &"new_cruiser": 8000, &"prisoner_van": 10000, &"camera_room": 30000, &"officer_recruit": 2000,
		&"tow": 150, &"spike_strip": 800, &"binoculars": 500, &"vest_2": 2000, &"special_rifle": 6000, &"helipad": 60000,
	}
	for item_id: StringName in expected:
		assert_eq(econ.get_price(item_id), int(expected[item_id]), "price of %s" % item_id)
	assert_eq(econ.get_item(&"taser").rank_required, 3)
	assert_eq(econ.get_item(&"handcuffs").rank_required, 2)
	assert_true(econ.get_item(&"handcuffs").given)
	assert_eq(econ.get_item(&"old_cruiser_repair").rank_required, 2)
	assert_eq(econ.get_item(&"old_cruiser_repair").required_item, &"garage", "restored in the station garage")
	assert_eq(econ.get_item(&"taser").required_item, &"armory", "bought in the armory")
	assert_eq(econ.get_item(&"camera_room").rank_required, 12)
	assert_eq(econ.get_item(&"hill_house").wallet, &"personal")


func test_item_ids_unique_and_named() -> void:
	var keys: Dictionary = _csv_keys("res://localization/strings.csv")
	keys.merge(_csv_keys("res://localization/parts/systems.csv"))
	var seen: Dictionary = {}
	for price_table: PriceTable in econ.price_tables:
		for item: ShopItemData in price_table.items:
			assert_false(seen.has(item.item_id), "duplicate %s" % item.item_id)
			seen[item.item_id] = true
			assert_true(keys.has(item.name_key), "%s has a string" % item.name_key)
			assert_true(item.wallet == &"station" or item.wallet == &"personal", "%s wallet" % item.item_id)
			assert_true(item.price >= 0)
	assert_eq(seen.size(), 127, "all eight tables loaded")


func test_donation_only_personal_to_station() -> void:
	assert_false(econ.donate_to_station(100), "empty wallet")
	econ.add_income(&"personal", 500, &"test")
	assert_true(econ.donate_to_station(200))
	assert_eq(econ.personal_funds, 300)
	assert_eq(econ.station_funds, 5200)
	assert_false(econ.has_method(&"withdraw_from_station"), "no station -> personal")


func test_wages_debt_and_budget() -> void:
	var debts: Array[int] = []
	econ.station_debt_over_limit.connect(func(debt: int) -> void: debts.append(debt))
	econ.paid_officers = 3
	econ.process_clock(1, 8.0)
	assert_eq(econ.station_funds, 4700, "3 x $100 for day 1")
	econ.process_clock(1, 20.0)
	assert_eq(econ.station_funds, 4700, "once a day")
	econ.station_funds = 100
	econ.process_clock(2, 8.0)
	assert_eq(econ.station_funds, -200, "wages are paid into debt")
	assert_false(econ.can_purchase(&"armory"), "no purchases in debt")
	econ.paid_officers = 60
	econ.process_clock(3, 8.0)
	assert_eq(econ.station_funds, -6200)
	assert_eq(debts, [6200] as Array[int], "over the $5,000 limit")
	econ.paid_officers = 0
	econ.station_funds = 0
	econ.process_clock(7, 8.0)
	assert_eq(econ.station_funds, 0, "no city budget before mission 0.4")
	MissionManager.completed_missions.append(&"m_0_4")
	econ.process_clock(14, 8.0)
	assert_eq(econ.station_funds, 500, "500 x rank 1")


func test_vehicle_repair_cost() -> void:
	assert_eq(econ.compute_vehicle_repair_cost(8000, 2), 1600)
	assert_eq(econ.compute_vehicle_repair_cost(40000, 4), 16000)
	assert_eq(econ.compute_vehicle_repair_cost(8000, 0), 0)


func test_save_state_round_trip() -> void:
	RankSystem.add_xp(&"debug", 2500)
	assert_true(econ.purchase(&"armory"))
	econ.award_bounty(&"snake")
	econ._on_district_cleaned(3)
	econ.paid_officers = 2
	econ.process_clock(7, 9.0)
	var text: String = JSON.stringify(econ.get_save_state())
	var other: Node = ECONOMY_SCRIPT.new()
	add_child(other)
	other.apply_save_state(JSON.parse_string(text))
	assert_eq(other.station_funds, econ.station_funds)
	assert_eq(other.personal_funds, econ.personal_funds)
	assert_true(other.owns(&"armory"))
	assert_eq(other.award_bounty(&"snake"), 0, "bounty stays paid")
	assert_eq(other.award_district_grant(3), 0, "grant stays paid")
	assert_eq(other.paid_officers, 2)
	assert_eq(other.next_salary_day, 14)
	other.free()


func test_salary_follows_the_game_clock() -> void:
	var saved_time: Dictionary = TimeWeather.get_state()
	TimeWeather.apply_state({"day": 7, "minute_of_day": 450})
	EconomySystem.reset_state()
	TimeWeather.set_hour(8.0)
	assert_eq(EconomySystem.personal_funds, 650, "paid by the clock at 08:00 on day 7")
	TimeWeather.set_hour(9.0)
	assert_eq(EconomySystem.personal_funds, 650, "once")
	TimeWeather.apply_state(saved_time)
	EconomySystem.reset_state()

func test_ui_keys_exist() -> void:
	var keys: Dictionary = _csv_keys("res://localization/strings.csv")
	keys.merge(_csv_keys("res://localization/parts/systems.csv"))
	for reason: StringName in [&"unknown_item", &"rank_too_low", &"mission_required", &"item_required", &"already_owned", &"max_count", &"not_enough_money", &"station_frozen"]:
		assert_true(keys.has(econ.get_purchase_fail_key(reason)), "key for %s" % reason)
	for grade: StringName in econ.config.grade_ids:
		assert_true(keys.has(econ.get_grade_name_key(grade)), "key for %s" % grade)
	assert_true(keys.has(econ.get_wallet_name_key(&"station")))
	assert_true(keys.has(econ.get_wallet_name_key(&"personal")))

func _csv_keys(path: String) -> Dictionary:
	var keys: Dictionary = {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return keys
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() >= 2:
			keys[row[0]] = true
	return keys

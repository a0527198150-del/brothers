extends StationTestCase
## StationOps: rooms and build times, effects, the yard, Buddy's upgrades and repairs, clothes, treats, the week in
## the books, messages, resting, trophies, and save / load through JSON.


func test_new_game_has_the_station_car_and_base_places() -> void:
	assert_eq(StationOps.fleet.vehicles.size(), 1)
	assert_eq(StationOps.rooms.get_cell_capacity(), 4)
	assert_eq(StationOps.rooms.get_parking_capacity(), 4)
	assert_eq(StationOps.fleet.count_parked(), 0, "the station's own car takes no place")


func test_every_room_of_the_shop_has_data_and_a_note() -> void:
	for item: ShopItemData in EconomySystem.get_items_in_category(&"room"):
		assert_true(StationOps.rooms.has_room(item.item_id) or String(item.item_id).begins_with("club_") or String(item.item_id).begins_with("hq_"), "room data of %s" % item.item_id)
	for room_id: StringName in StationOps.rooms.get_ids():
		var key: String = "ROOM_NOTE_" + String(room_id).to_upper()
		assert_true(tr(key) != key, key)
		assert_not_null(EconomySystem.get_item(room_id), "price of %s" % room_id)


func test_a_room_is_built_after_its_time_and_only_then_works() -> void:
	complete(&"m_0_4")
	set_rank(9)
	give_money(200000)
	assert_eq(StationOps.buy(&"clinic"), &"")
	assert_true(StationOps.rooms.is_building(&"clinic"))
	assert_near(StationOps.rooms.get_injury_factor(), 1.0, 0.001, "builders are still there")
	pass_hours(StationOps.rooms.get_build_hours(&"clinic") - 1.0)
	assert_false(StationOps.rooms.is_built(&"clinic"))
	pass_hours(1.5)
	assert_true(StationOps.rooms.is_built(&"clinic"))
	assert_near(StationOps.rooms.get_injury_factor(), 0.7, 0.001, "30% shorter")


func test_second_cells_wait_for_the_first() -> void:
	complete(&"m_0_4")
	set_rank(9)
	give_money(100000)
	assert_eq(StationOps.buy(&"cells_1"), &"")
	assert_eq(EconomySystem.get_purchase_block_reason(&"cells_2"), &"item_building", "the first extension is being built")
	pass_hours(13.0)
	assert_eq(StationOps.rooms.get_cell_capacity(), 8 + 2 + 4, "8 places and the bonuses of ranks 5 and 9")
	assert_eq(StationOps.buy(&"cells_2"), &"")
	pass_hours(25.0)
	assert_eq(StationOps.rooms.get_cell_capacity(), 16 + 6)


func test_vehicle_arrives_after_an_hour_with_a_side_number() -> void:
	complete(&"m_0_4")
	set_rank(5)
	give_money(50000)
	StationOps.buy(&"armory")
	StationOps.buy(&"garage")
	pass_hours(7.0)
	assert_eq(StationOps.buy(&"new_cruiser"), &"")
	var vehicle: Dictionary = StationOps.fleet.vehicles[1]
	assert_eq(int(vehicle["side"]), 11)
	assert_false(StationOps.fleet.is_ready(int(vehicle["id"])))
	assert_false(StationOps.fleet.set_active(int(vehicle["id"])), "not here yet")
	pass_hours(1.5)
	assert_true(StationOps.fleet.set_active(int(vehicle["id"])))


func test_the_yard_has_four_places() -> void:
	complete(&"m_0_4")
	set_rank(6)
	give_money(200000)
	StationOps.buy(&"garage")
	pass_hours(7.0)
	for _n: int in 4:
		assert_eq(StationOps.buy(&"new_cruiser"), &"")
	assert_eq(StationOps.buy(&"new_cruiser"), &"no_parking")
	assert_true(tr("PURCHASE_FAIL_NO_PARKING") != "PURCHASE_FAIL_NO_PARKING")


func _garage_ready(rank_number: int) -> void:
	complete(&"m_0_4")
	set_rank(rank_number)
	give_money(200000)
	StationOps.buy(&"garage")
	pass_hours(7.0)


func test_upgrades_follow_their_levels_and_change_the_car() -> void:
	_garage_ready(9)
	var car: int = StationOps.fleet.active_id
	assert_eq(StationOps.fleet.get_upgrade_block(car, &"upg_engine_2"), StationFleet.REASON_LEVEL_ORDER)
	var before: int = EconomySystem.station_funds
	assert_eq(StationOps.fleet.buy_upgrade(car, &"upg_engine_1"), &"")
	assert_eq(EconomySystem.station_funds, before - 1500)
	assert_eq(StationOps.fleet.get_upgrade_block(car, &"upg_tires_street"), StationFleet.REASON_IN_WORKSHOP)
	assert_near(float(StationOps.fleet.get_modifiers(car)["accel"]), 1.0, 0.001, "still on the lift")
	pass_hours(1.5)
	assert_near(float(StationOps.fleet.get_modifiers(car)["accel"]), 1.08, 0.001)
	StationOps.fleet.buy_upgrade(car, &"upg_engine_2")
	pass_hours(13.0)
	assert_near(float(StationOps.fleet.get_modifiers(car)["accel"]), 1.15, 0.001, "level 2 replaces level 1")
	assert_near(float(StationOps.fleet.get_modifiers(car)["top_speed"]), 1.08, 0.001)
	assert_eq(StationOps.fleet.get_upgrade_block(car, &"upg_engine_1"), StationFleet.REASON_INSTALLED)


func test_paint_and_sirens() -> void:
	_garage_ready(9)
	var car: int = StationOps.fleet.active_id
	assert_eq(StationOps.fleet.get_paint(car), &"paint_classic")
	StationOps.fleet.buy_upgrade(car, &"paint_city_blue")
	pass_hours(13.0)
	assert_eq(StationOps.fleet.get_paint(car), &"paint_city_blue")
	StationOps.fleet.buy_upgrade(car, &"siren_hilo")
	pass_hours(2.0)
	assert_eq(StationOps.fleet.get_siren_tones(car), [0, 1, 3] as Array[int])


func test_repair_costs_ten_percent_a_stage() -> void:
	_garage_ready(5)
	StationOps.buy(&"new_cruiser")
	pass_hours(1.5)
	var car: int = int(StationOps.fleet.vehicles[1]["id"])
	assert_eq(StationOps.fleet.repair(car), StationFleet.REASON_NOT_DAMAGED)
	StationOps.fleet.report_damage(car, 2)
	assert_eq(StationOps.fleet.get_repair_cost(car), 1600, "10% of $8,000 for each of 2 stages")
	var before: int = EconomySystem.station_funds
	assert_eq(StationOps.fleet.repair(car), &"")
	assert_eq(EconomySystem.station_funds, before - 1600)
	pass_hours(2.5)
	assert_eq(int(StationOps.fleet.get_vehicle(car)["damage"]), 0)


func test_private_cars_are_paid_by_the_player() -> void:
	_garage_ready(5)
	give_money(0, 60000)
	assert_eq(StationOps.buy(&"old_sedan"), &"")
	assert_eq(StationOps.buy(&"work_pickup"), &"no_parking", "one place until he has a home with more")
	pass_hours(1.5)
	var car: int = int(StationOps.fleet.vehicles[1]["id"])
	assert_eq(StationOps.fleet.get_upgrade_block(car, &"siren_yelp"), StationFleet.REASON_WRONG_VEHICLE)
	var station: int = EconomySystem.station_funds
	var personal: int = EconomySystem.personal_funds
	assert_eq(StationOps.fleet.buy_upgrade(car, &"upg_brakes_1"), &"")
	assert_eq(EconomySystem.station_funds, station)
	assert_eq(EconomySystem.personal_funds, personal - 1000)


func test_clothes_change_the_look() -> void:
	set_rank(5)
	give_money(0, 5000)
	var look: HumanLook = HumanLook.police_officer()
	StationOps.wardrobe.apply_to_look(look, 5)
	var plain: String = look.get_signature()
	assert_eq(look.insignia_rank, 5)
	assert_false(StationOps.wardrobe.wear(&"raincoat"), "not bought")
	assert_eq(StationOps.buy(&"raincoat"), &"")
	assert_true(StationOps.wardrobe.is_worn(&"raincoat"), "put on at once")
	assert_true(StationOps.wardrobe.is_rain_proof())
	StationOps.wardrobe.apply_to_look(look, 5)
	assert_true(look.get_signature() != plain, "another mesh")
	StationOps.buy(&"sunglasses")
	assert_true(StationOps.wardrobe.is_worn(&"sunglasses"))
	StationOps.wardrobe.wear(&"sunglasses")
	assert_false(StationOps.wardrobe.is_worn(&"sunglasses"), "off again")
	StationOps.wardrobe.wear(&"day_uniform")
	assert_false(StationOps.wardrobe.wear(&"day_uniform"), "he always wears something")


func test_treats_once_a_day() -> void:
	give_money(0, 1000)
	var before: float = StationOps.mood.value
	assert_eq(StationOps.buy(&"team_pizza"), &"")
	assert_near(StationOps.mood.value, before + 5.0, 0.01)
	assert_eq(StationOps.buy(&"team_pizza"), &"once_a_day")
	pass_hours(24.0)
	assert_eq(StationOps.buy(&"team_pizza"), &"")


func test_a_whole_week_in_the_books() -> void:
	complete(&"m_0_4")
	set_rank(5)
	# Three men on the roster (the payroll is the officers' own list): the quota of rank 5 is full.
	fill_roster(3)
	assert_eq(EconomySystem.paid_officers, 3)
	EconomySystem.last_wage_day = TimeWeather.day
	var station_before: int = EconomySystem.station_funds
	var personal_before: int = EconomySystem.personal_funds
	EconomySystem.award_fixed_station_income(300, &"dispatch_call")
	StationOps.donate(0)
	pass_hours(24.0 * 7.0)
	assert_eq(TimeWeather.day, 8)
	# Seven days of wages for 3 officers, one budget and one salary (day 7), one call.
	assert_eq(EconomySystem.station_funds, station_before + 300 + 500 * 5 - 3 * 100 * 7)
	assert_eq(EconomySystem.personal_funds, personal_before + 500 + 150 * 5)
	var report: Dictionary = StationOps.ledger.make_report(1, 8)
	assert_eq(int(report["net"]), 300 + 2500 - 2100)
	assert_eq(int((report["expense"] as Dictionary)["officer_wages"]), 2100)
	assert_eq(int(report["personal_income"]), 1250)
	var weekly: Array[Dictionary] = StationOps.inbox.messages.filter(func(m: Dictionary) -> bool: return str(m["subject_key"]) == "MSG_WEEKLY")
	assert_eq(weekly.size(), 1, "one weekly report")
	var text: String = StationInbox.get_body_text(weekly[0])
	assert_false(text.contains("{"), "all fields filled: " + text)
	assert_false(text.contains("LEDGER_"), "all lines translated: " + text)
	var forecast: Dictionary = StationOps.ledger.forecast_week()
	assert_eq(int(forecast["net"]), 2500 - 2100)
	OfficerForce.shared().reset_state()


func test_debt_lowers_the_mood_every_day() -> void:
	EconomySystem.pay_expense(&"station", 7000, &"tow", true)
	EconomySystem.last_wage_day = TimeWeather.day
	var before: float = StationOps.mood.value
	pass_hours(24.0)
	assert_true(StationOps.mood.value < before)
	assert_eq(EconomySystem.get_purchase_block_reason(&"armory") != &"", true, "nothing can be bought")


func test_donation_goes_one_way_and_is_counted() -> void:
	give_money(0, 800)
	var before: int = EconomySystem.station_funds
	assert_true(StationOps.donate(500))
	assert_false(StationOps.donate(500), "only 300 left")
	assert_eq(EconomySystem.station_funds, before + 500)
	assert_eq(StationOps.stats.get_value(&"donated"), 500)


func test_story_messages_come_with_their_delay() -> void:
	complete(&"m_0_4")
	var ids: Array[StringName] = StationOps.inbox.sent
	assert_true(ids.has(&"mayor_opening"), "the Mayor writes at once")
	assert_false(ids.has(&"father_lights"), "father writes the next day")
	pass_hours(24.0)
	assert_true(StationOps.inbox.sent.has(&"father_lights"))
	var count: int = StationOps.inbox.messages.size()
	pass_hours(24.0)
	assert_eq(StationOps.inbox.messages.filter(func(m: Dictionary) -> bool: return str(m["subject_key"]) == "MSG_FATHER_LIGHTS").size(), 1, "once only")
	assert_true(StationOps.inbox.messages.size() >= count)
	assert_true(StationOps.inbox.get_unread_count() > 0)
	StationOps.inbox.mark_read(int(StationOps.inbox.messages[0]["id"]))
	assert_true(bool(StationOps.inbox.messages[0]["read"]))


func test_rest_runs_every_hour_and_not_in_a_mission() -> void:
	TimeWeather.set_hour(22.0)
	var hours: Array[int] = []
	var note: Callable = func(h: int) -> void: hours.append(h)
	TimeWeather.hour_changed.connect(note)
	var slept: float = StationOps.rest_until(7.0)
	TimeWeather.hour_changed.disconnect(note)
	assert_near(slept, 9.0, 0.01)
	assert_near(TimeWeather.hour, 7.0, 0.05)
	assert_eq(TimeWeather.day, 2)
	assert_eq(hours.size(), 9, "every hour passed: %s" % str(hours))


func test_trophies_and_the_photo_grow_with_the_story() -> void:
	assert_true(StationOps.get_photo_story().is_empty())
	complete(&"m_0_1")
	assert_eq(StationOps.get_photo_story().size(), 1)
	var earned: Array[Dictionary] = StationOps.get_trophies().filter(func(t: Dictionary) -> bool: return bool(t["earned"]))
	assert_eq(earned.size(), 2, "the photo and the first cuffs")
	for trophy: Dictionary in StationOps.get_trophies():
		var key: String = "TROPHY_" + String(trophy["id"]).to_upper()
		assert_true(tr(key) != key and tr("TROPHY_NOTE_" + String(trophy["id"]).to_upper()) != "TROPHY_NOTE_" + String(trophy["id"]).to_upper(), key)


func test_visitors_leave_notes_that_fit_the_trust() -> void:
	TimeWeather.set_hour(8.0)
	StationOps.visitors.last_day = 0
	StationOps.visitors.plan_day(TimeWeather.day)
	pass_hours(11.0)
	assert_true(StationOps.visitors.notes.size() >= 2 and StationOps.visitors.notes.size() <= 4, "2-4 a day")
	for note: Dictionary in StationOps.visitors.notes:
		assert_true(tr(str(note["text_key"])) != str(note["text_key"]))


func test_hot_spot_lowers_crime_once() -> void:
	var before: float = CrimeSystem.get_crime(0)
	assert_true(StationOps.city.clean_spot(&"hs_0_1"))
	assert_near(CrimeSystem.get_crime(0), before - 4.0, 0.01)
	assert_false(StationOps.city.clean_spot(&"hs_0_1"))
	assert_near(CrimeSystem.get_crime(0), before - 4.0, 0.01)
	var counts: Array[int] = [4, 4, 5, 4, 4, 4, 5]
	for d: int in Constants.DISTRICT_COUNT:
		assert_eq(StationOps.city.get_spot_ids(d).size(), counts[d], "hot spots of district %d" % d)
		for id: StringName in StationOps.city.get_spot_ids(d):
			var at: Vector3 = StationOps.city.get_spot_position(id)
			if not CityPlan.DISTRICT_RECTS.has(d):
				continue
			assert_true(CityPlan.DISTRICT_RECTS[d].grow(1.0).has_point(Vector2(at.x, at.z)), "%s is in its district" % id)


func test_save_and_load_everything() -> void:
	_garage_ready(9)
	StationOps.buy(&"clinic")
	StationOps.buy(&"new_cruiser")
	StationOps.fleet.buy_upgrade(StationOps.fleet.active_id, &"upg_engine_1")
	give_money(0, 1000)
	StationOps.buy(&"raincoat")
	StationOps.booking.add_arrest({"call": "shoplifting", "look_seed": 77})
	StationOps.city.clean_spot(&"hs_0_2")
	var saved: Dictionary = through_json(StationOps.get_save_state())
	var economy: Dictionary = through_json(EconomySystem.get_save_state())
	StationOps.reset_state()
	EconomySystem.reset_state()
	assert_eq(StationOps.fleet.vehicles.size(), 1)
	EconomySystem.apply_save_state(economy)
	StationOps.apply_save_state(saved)
	assert_eq(str(through_json(StationOps.get_save_state())), str(saved), "the same after a round trip")
	assert_true(StationOps.rooms.is_building(&"clinic"))
	assert_true(StationOps.wardrobe.is_worn(&"raincoat"))
	assert_true(StationOps.city.is_spot_cleaned(&"hs_0_2"))
	pass_hours(13.0)
	assert_true(StationOps.fleet.has_upgrade(StationOps.fleet.active_id, &"upg_engine_1"), "the job went on after loading")


func test_autoload_is_in_the_save_file() -> void:
	var sections: Array[String] = []
	for pair: Array in SaveSystem.SECTIONS:
		sections.append(str(pair[1]))
	assert_true(sections.has("StationOps") and sections.has("CaseFiles"))


## The combat bus outlives every world: a bridge that is gone must not count for the next one.
func test_a_closed_world_no_longer_counts_lives_saved() -> void:
	var bus: CombatBus = CombatBus.get_bus()
	for i: int in 3:
		var bridge: CombatBridge = CombatBridge.new()
		bridge.setup(null)
		if i < 2:
			bridge.free()
		else:
			bus.life_saved.emit(null)
			bus.shot_prevented.emit(null)
			bridge.free()
	bus.life_saved.emit(null)
	assert_eq(StationOps.stats.get_value(&"lives_saved"), 1)
	assert_eq(StationOps.stats.get_value(&"shootings_prevented"), 1)

extends TestCase
## Tablet data: officer quota by rank, free officers, recruit ($2,000, arrives next morning, wages, quota full),
## roster save round trip, shop rows and lock texts, debt, district tier names / colours / floor, rank info,
## mission lists, cameras tab lock, speed lock.

const LIMIT: float = 20.0


func before_each() -> void:
	RankSystem.reset_state()
	EconomySystem.reset_state()
	CrimeSystem.reset_state()
	CameraSystem.reset_state()
	GameState.chapter = 0
	OfficerForce.shared().reset_state()


func after_each() -> void:
	before_each()


func _set_rank(rank_number: int) -> void:
	RankSystem.add_xp(&"debug", RankSystem.get_xp_required(rank_number) - RankSystem.xp)


func test_quota_by_rank_follows_partd() -> void:
	var expected: Dictionary = {1: 0, 3: 0, 4: 1, 5: 3, 8: 3, 9: 7, 13: 7, 14: 13, 16: 20, 19: 20, 20: 30}
	for r: int in expected:
		assert_eq(TabletModel.officer_quota(r, 0)["cap"], expected[r], "cap at rank %d" % r)
	assert_eq(TabletModel.free_officers_through(5), 3, "1 at rank 4 + 2 at rank 5")
	assert_eq(TabletModel.free_officers_through(16), 17)
	assert_eq(TabletModel.officer_quota(16, 17)["open"], 3, "from rank 16 the difference is recruited with money")
	assert_eq(TabletModel.first_rank_with_quota(), 4)



func test_shop_rows_rank_lock_and_given_items() -> void:
	var equipment: Array[ShopItemData] = TabletModel.shop_items(&"equipment")
	assert_true(equipment.size() >= 25)
	var taser: Dictionary = {}
	for item: ShopItemData in equipment:
		if item.item_id == &"taser":
			taser = TabletModel.shop_item_state(item)
	assert_false(taser.is_empty(), "taser listed")
	assert_eq(taser["price"], 600)
	assert_eq(taser["rank_required"], 3)
	assert_true(taser["rank_locked"], "locked at rank 1")
	var text: String = TabletModel.shop_lock_text(taser)
	assert_true(text.contains("3"), "lock text names the rank: %s" % text)
	assert_true(text.contains(tr("RANK_NAME_3")), "and its name")
	# At rank 3 the taser waits for the armory: the line names the armory.
	_set_rank(3)
	for item: ShopItemData in equipment:
		if item.item_id == &"taser":
			taser = TabletModel.shop_item_state(item)
	assert_eq(taser["reason"], &"item_required", "the taser needs the armory first")
	var armory: ShopItemData = EconomySystem.get_item(taser["required_item"])
	assert_not_null(armory, "required item known")
	if armory != null:
		assert_true(TabletModel.shop_lock_text(taser).contains(tr(armory.name_key)), "lock line names it")
	assert_eq(TabletModel.shop_items(&"vehicles").size(), 12)
	assert_eq(TabletModel.shop_items(&"rooms").size(), 23)
	for item: ShopItemData in TabletModel.shop_items(&"personal"):
		assert_eq(item.wallet, &"personal", "%s from the personal wallet" % item.item_id)


func test_shop_rows_put_finished_items_last() -> void:
	var before: Array[Dictionary] = TabletModel.shop_rows(&"equipment")
	assert_eq(before.size(), TabletModel.shop_items(&"equipment").size(), "every item has a row")
	var first_id: StringName = before[0]["item_id"]
	assert_false(TabletModel.is_shop_row_done(before[0]), "nothing owned at the start")
	# As a save that already holds the item (bought, or handed out by a mission).
	EconomySystem.owned_items[String(first_id)] = 1
	var after: Array[Dictionary] = TabletModel.shop_rows(&"equipment")
	assert_eq(after.size(), before.size(), "same rows")
	assert_eq(after[after.size() - 1]["item_id"], first_id, "a taken item moves to the end")
	assert_true(TabletModel.is_shop_row_done(after[after.size() - 1]), "and counts as done")
	var seen_done: bool = false
	for row: Dictionary in after:
		var done: bool = TabletModel.is_shop_row_done(row)
		assert_false(seen_done and not done, "nothing open after the finished rows")
		seen_done = seen_done or done


func test_debt_and_donations() -> void:
	assert_false(TabletModel.is_station_in_debt())
	EconomySystem.pay_expense(&"station", EconomySystem.station_funds + 300, &"debug", true)
	assert_true(TabletModel.is_station_in_debt())
	var room: Dictionary = {}
	for item: ShopItemData in TabletModel.shop_items(&"rooms"):
		if item.item_id == &"armory":
			room = TabletModel.shop_item_state(item)
	assert_ne_reason(room)
	assert_eq(TabletModel.donation_options(), [] as Array[int], "no personal money, no donation")
	EconomySystem.add_income(&"personal", 600, &"debug")
	assert_eq(TabletModel.donation_options(), [100, 500] as Array[int])


func assert_ne_reason(state: Dictionary) -> void:
	assert_false(state.is_empty())
	assert_true(state["reason"] != &"", "a room cannot be bought while the fund is in debt")


func test_district_rows_tier_names_colours_and_floor() -> void:
	var rows: Array[Dictionary] = TabletModel.district_rows()
	assert_eq(rows.size(), 7)
	assert_eq(rows[0]["name_key"], "DISTRICT_SOUTH_QUARTER")
	assert_eq(rows[0]["crime"], 85.0)
	assert_eq(rows[0]["tier_key"], "CRIME_TIER_CONTROLLED")
	assert_true(tr(rows[0]["tier_key"]) != rows[0]["tier_key"], "tier name translated")
	assert_true(rows[0]["open"], "South Quarter open in chapter 0")
	assert_false(rows[1]["open"], "Old Market opens in chapter 1")
	assert_eq(rows[0]["floor"], 35.0, "floor 35 while the Snake is free")
	var cases: Dictionary = {75.0: "CRIME_TIER_CONTROLLED", 74.0: "CRIME_TIER_DANGEROUS", 50.0: "CRIME_TIER_DANGEROUS",
		49.0: "CRIME_TIER_RECOVERING", 25.0: "CRIME_TIER_RECOVERING", 24.0: "CRIME_TIER_ALMOST_CLEAN", 1.0: "CRIME_TIER_ALMOST_CLEAN",
		0.0: "CRIME_TIER_CLEAN"}
	for value: float in cases:
		assert_eq(CrimeSystem.get_tier_name_key(CrimeSystem.get_tier_for_value(value)), cases[value], "tier of %s" % value)
	CrimeSystem.set_crime(0, 60.0)
	var row: Dictionary = TabletModel.district_row(0)
	assert_eq(row["tier_key"], "CRIME_TIER_DANGEROUS")
	assert_eq(row["tier_color"], CrimeSystem.get_tier_color(CrimeSystem.TIER_DANGEROUS))
	assert_eq(TabletModel.crime_display_value(0.5), 1, "0.5 never shows as clean")
	assert_eq(TabletModel.crime_display_value(0.0), 0)
	GameState.chapter = 4
	assert_true(TabletModel.district_row(5)["open"], "the hill opens in chapter 4")


func test_rank_info_next_rank_and_unlocks() -> void:
	var info: Dictionary = TabletModel.rank_info()
	assert_eq(info["rank"], 1)
	assert_eq(info["next_rank"], 2)
	assert_eq(info["next_xp"], 1000)
	assert_eq(info["xp_to_next"], 1000)
	assert_false(info["is_max"])
	var unlock_keys: Array[String] = info["next_unlock_keys"]
	assert_true(unlock_keys.size() > 0, "rank 2 opens something")
	for key: String in unlock_keys:
		assert_true(tr(key) != key, "unlock %s has Hebrew text" % key)
	RankSystem.add_xp(&"debug", 1750)
	info = TabletModel.rank_info()
	assert_eq(info["rank"], 2)
	assert_near(float(info["progress"]), 0.5, 0.001, "1,750 of 1,000..2,500")


func test_mission_lists_follow_mission_manager() -> void:
	MissionManager.reset_progress()
	var lists: Dictionary = TabletModel.mission_lists()
	assert_eq(lists["active"], &"")
	assert_true((lists["available"] as Array[StringName]).has(&"m_0_1"), "0.1 open at the start")
	assert_eq((lists["completed"] as Array[StringName]).size(), 0)
	MissionManager.completed_missions.append(&"m_0_1")
	MissionManager.best_grades[&"m_0_1"] = &"very_good"
	lists = TabletModel.mission_lists()
	assert_true((lists["completed"] as Array[StringName]).has(&"m_0_1"))
	assert_eq(TabletModel.mission_grade_key(&"m_0_1"), "GRADE_VERY_GOOD")
	assert_eq(TabletModel.mission_grade_key(&"m_0_2"), "")
	MissionManager.reset_progress()


func test_cameras_tab_lock_and_speed_lock() -> void:
	assert_eq(TabletModel.cameras_lock(false, 0.0, LIMIT), TabletModel.CAMERAS_LOCK_NO_ROOM)
	var terms: Dictionary = TabletModel.camera_room_terms()
	assert_eq(terms["rank"], 12)
	assert_eq(terms["price"], 30000)
	EconomySystem.owned_items["camera_room"] = 1
	assert_eq(TabletModel.cameras_lock(false, 80.0, LIMIT), &"", "on foot the speed does not matter")
	assert_eq(TabletModel.cameras_lock(true, 20.0, LIMIT), &"", "20 km/h is allowed")
	assert_eq(TabletModel.cameras_lock(true, 21.0, LIMIT), TabletModel.CAMERAS_LOCK_SPEED)
	assert_false(TabletSpeedLock.is_tab_locked(&"missions", TabletSpeedLock.SCOPE_CAMERAS, true, 60.0, LIMIT))
	assert_true(TabletSpeedLock.is_tab_locked(&"cameras", TabletSpeedLock.SCOPE_CAMERAS, true, 60.0, LIMIT))
	assert_true(TabletSpeedLock.is_tab_locked(&"missions", TabletSpeedLock.SCOPE_ALL, true, 60.0, LIMIT))
	assert_false(TabletSpeedLock.is_tab_locked(&"missions", TabletSpeedLock.SCOPE_ALL, false, 60.0, LIMIT))
	assert_true(TabletSpeedLock.blocks_opening(TabletSpeedLock.SCOPE_ALL, true, 35.0, LIMIT))
	assert_false(TabletSpeedLock.blocks_opening(TabletSpeedLock.SCOPE_CAMERAS, true, 35.0, LIMIT))
	assert_false(TabletSpeedLock.blocks_opening(TabletSpeedLock.SCOPE_ALL, true, 0.0, LIMIT), "standing car")
	var counts: Dictionary = TabletModel.camera_counts(0)
	assert_eq(counts["points"], 6)
	EconomySystem.owned_items.erase("camera_room")


func test_vehicle_speed_from_a_body() -> void:
	var body: RigidBody3D = RigidBody3D.new()
	body.linear_velocity = Vector3(0.0, 0.0, 5.0)
	assert_near(TabletSpeedLock.vehicle_speed_kmh(body), 18.0, 0.001, "5 m/s = 18 km/h")
	body.linear_velocity = Vector3(10.0, 0.0, 0.0)
	assert_near(TabletSpeedLock.vehicle_speed_kmh(body), 36.0, 0.001)
	assert_eq(TabletSpeedLock.vehicle_speed_kmh(null), 0.0)
	body.free()
